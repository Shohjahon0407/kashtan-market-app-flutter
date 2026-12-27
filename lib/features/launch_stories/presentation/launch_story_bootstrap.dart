import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/routes.dart';
import '../../../core/store_scope/store_type.dart';
import '../../app_update/presentation/app_update_bootstrap.dart'
    show isSafeUpdateLocation;
import '../../app_update/presentation/update_navigation_gate.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../../splash/presentation/startup_intro.dart';
import '../data/launch_story.dart';
import '../domain/launch_story_schedule.dart';
import 'launch_story_viewer.dart';

final launchStoryApiProvider = Provider<LaunchStoryApi>(
  (ref) => LaunchStoryApi(ref.watch(apiClientProvider)),
);

/// Rasm manbai (testlarda xotiradagi rasm bilan almashtiriladi).
final launchStoryImageProvider = Provider<ImageProvider Function(String url)>(
  (ref) => launchStoryNetworkImage,
);

/// Rasmni oldindan yuklash (diskdagi keshga). `false` — yuklanmadi.
final launchStoryPrecacheProvider =
    Provider<Future<bool> Function(String url, BuildContext context)>((ref) {
      final image = ref.watch(launchStoryImageProvider);
      return (url, context) async {
        var failed = false;
        await precacheImage(
          image(url),
          context,
          onError: (_, _) => failed = true,
        );
        return !failed;
      };
    });

final launchStoryScheduleProvider = Provider<LaunchStorySchedule>((ref) {
  try {
    return LaunchStorySchedule(ref.watch(prefsStoreProvider));
  } on Object {
    return LaunchStorySchedule(null); // ba'zi testlar prefs ulamaydi
  }
});

/// Ilova sovuq ochilganda chiqadigan kartalar (story).
///
/// Yangilanish oynasi qoidalari bilan: intro tugagan, sessiya tekshirilgan,
/// ilova old planda, xavfsiz sahifada (bosh sahifa / do'kon katalogi),
/// boshqa oyna ochiq emas va klaviatura yopiq. Birinchi rasm [imageTimeout]
/// ichida yuklanmasa yoki intro tugaganidan keyin [showWindow] o'tib ketsa —
/// shu safar chiqmaydi (rasm keshda qoladi, keyingi ochilishda darhol chiqadi).
class LaunchStoryBootstrap extends ConsumerStatefulWidget {
  const LaunchStoryBootstrap({
    required this.isAppReady,
    required this.child,
    super.key,
  });

  static const imageTimeout = Duration(milliseconds: 2500);
  static const showWindow = Duration(seconds: 8);

  /// Sessiya tekshiruvi tugaganmi (`AuthState.isCheckingSession` emas).
  final bool isAppReady;
  final Widget child;

  @override
  ConsumerState<LaunchStoryBootstrap> createState() =>
      _LaunchStoryBootstrapState();
}

class _LaunchStoryBootstrapState extends ConsumerState<LaunchStoryBootstrap>
    with WidgetsBindingObserver {
  late final GoRouter _router;
  late final UpdateNavigationGate _gate;
  List<LaunchStory> _active = const [];
  List<LaunchStory>? _ready;
  bool _handled = false;
  DateTime? _introFinishedAt;

  /// Kartalar va birinchi rasm tayyor bo'lgan payt. Kutish oynasi intro
  /// tugashi va shu paytning kechrog'idan boshlanadi: sessiya tiklanishi va
  /// yuklash sekin bo'lsa, karta shu sababli o'tkazib yuborilmasin.
  DateTime? _readyAt;
  Timer? _retry;

  /// Kartalarni yuklash xatosidan keyingi yagona qayta urinish.
  Timer? _reload;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _router = ref.read(appRouterProvider);
    _gate = ref.read(updateNavigationGateProvider);
    _router.routerDelegate.addListener(_schedule);
    _gate.addListener(_schedule);
    _maybeLoad();
  }

  bool _loadStarted = false;

  /// Sessiya tiklanib bo'lgach yuklanadi: tiklanish paytida (mehmon → mijoz)
  /// boshlangan so'rovni `ApiClient` eski egasiniki deb bekor qiladi.
  void _maybeLoad() {
    if (_loadStarted || !widget.isAppReady) return;
    _loadStarted = true;
    unawaited(_load());
  }

  @override
  void dispose() {
    _retry?.cancel();
    _reload?.cancel();
    _gate.removeListener(_schedule);
    _router.routerDelegate.removeListener(_schedule);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _schedule();
  }

  Future<void> _load({bool retried = false}) async {
    try {
      final stories = await ref.read(launchStoryApiProvider).list();
      if (!mounted) return;
      _active = stories;
      final due = ref.read(launchStoryScheduleProvider).due(stories);
      if (due.isEmpty) {
        _handled = true;
        return;
      }
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      // Birinchi rasm kutiladi, qolganlari fonda yuklanadi.
      final first = await _precache(
        due.first.imageUrl,
      ).timeout(LaunchStoryBootstrap.imageTimeout, onTimeout: () => false);
      for (final story in due.skip(1)) {
        unawaited(_precache(story.imageUrl));
      }
      if (!mounted) return;
      if (!first) {
        _handled = true;
        return;
      }
      _ready = due;
      _readyAt = DateTime.now();
      _schedule();
    } on Object {
      // Akkaunt almashishi so'rovni bekor qilgan bo'lishi mumkin — bir marta
      // qayta urinamiz; baribir bo'lmasa shu safar karta yo'q.
      if (!retried && mounted) {
        // Bekor qilinadigan taymer: ekran yopilgach kutilayotgan qayta
        // urinish osilib qolmasin (dispose'da to'xtatiladi).
        _reload = Timer(const Duration(milliseconds: 600), () {
          _reload = null;
          if (mounted) unawaited(_load(retried: true));
        });
        return;
      }
      _handled = true;
    }
  }

  Future<bool> _precache(String url) {
    final context =
        ref.read(appRootNavigatorKeyProvider).currentContext ?? this.context;
    return ref.read(launchStoryPrecacheProvider)(url, context);
  }

  void _schedule() {
    if (!mounted || _handled || _ready == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryShow());
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _tryShow() {
    final stories = _ready;
    if (!mounted || _handled || stories == null) return;
    if (!ref.read(startupIntroFinishedProvider)) return;
    if (!widget.isAppReady) return;
    final now = DateTime.now();
    // Ishga tushishdagi boshqa oyna (masalan, «bepul yetkazish» taklifi)
    // ochiq turgan vaqt hisobga olinmaydi: u yopilgach karta chiqadi.
    // Oyna mijozni boshqa sahifaga olib ketsa — odatdagi qoida.
    if (_gate.hasPopup || _gate.transitioning) _introFinishedAt = now;
    final introAt = _introFinishedAt ??= now;
    final readyAt = _readyAt ?? now;
    final windowStart = readyAt.isAfter(introAt) ? readyAt : introAt;
    if (now.difference(windowStart) > LaunchStoryBootstrap.showWindow) {
      // Mijoz allaqachon ilova bilan ishlayapti — o'rtada to'xtatmaymiz.
      _handled = true;
      return;
    }
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    final location = Uri.parse(AppBackCoordinator.of(_router).location);
    if (!isSafeUpdateLocation(location.path) ||
        _gate.hasPopup ||
        _gate.transitioning) {
      _retry ??= Timer(const Duration(milliseconds: 400), () {
        _retry = null;
        _schedule();
      });
      return;
    }
    final navigator = ref.read(appRootNavigatorKeyProvider).currentState;
    final dialogContext = navigator?.overlay?.context;
    if (dialogContext == null) return;
    if (MediaQuery.viewInsetsOf(dialogContext).bottom > 0) return;
    _handled = true;
    unawaited(_present(dialogContext, stories));
  }

  Future<void> _present(
    BuildContext dialogContext,
    List<LaunchStory> stories,
  ) async {
    final tracker = ref.read(interactionTrackerProvider);
    final schedule = ref.read(launchStoryScheduleProvider);
    final activeIds = [for (final story in _active) story.id];
    final result = await showGeneralDialog<LaunchStoryResult>(
      context: dialogContext,
      useRootNavigator: true,
      barrierDismissible: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (context, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
      pageBuilder: (context, _, _) => LaunchStoryViewer(
        stories: stories,
        imageProvider: ref.read(launchStoryImageProvider),
        onShown: (story) {
          unawaited(schedule.markShown(story.id, activeIds: activeIds));
          tracker.recordAction(
            'launch_story_view',
            props: {'story_id': story.id},
          );
        },
      ),
    );
    if (!mounted || result == null) return;
    final story = result.story;
    switch (result.exit) {
      case LaunchStoryExit.open:
        tracker.recordAction(
          'launch_story_click',
          props: {
            'story_id': story.id,
            'product_id': ?story.productId,
            'category_id': ?story.categoryId,
          },
        );
        openLaunchStoryTarget(_router, story);
      case LaunchStoryExit.close:
        tracker.recordAction(
          'launch_story_close',
          props: {'story_id': story.id},
        );
      case LaunchStoryExit.finished:
        break;
    }
  }

  @override
  void didUpdateWidget(covariant LaunchStoryBootstrap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isAppReady != oldWidget.isAppReady) {
      _maybeLoad();
      _schedule();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Intro tugashi bilan qayta urinish (sessiya — `didUpdateWidget`da).
    ref.listen(startupIntroFinishedProvider, (_, finished) {
      if (finished) _introFinishedAt ??= DateTime.now();
      _schedule();
    });
    return widget.child;
  }
}

/// «Xaridlarga»: do'kon → kategoriya → tovar.
///
/// Tovar bo'lsa do'kon katalogi kategoriya bilan ochiladi va ustiga tovar
/// sahifasi (orqaga — katalog, keyin bosh sahifa); faqat kategoriya bo'lsa —
/// kategoriya sahifasi; hech biri bo'lmasa — do'kon katalogi.
void openLaunchStoryTarget(GoRouter router, LaunchStory story) {
  final storeType = StoreType.fromWire(story.storeTypeWire);
  if (storeType == null) return;
  final wire = storeType.wire;
  final productId = story.productId;
  final categoryId = story.categoryId;
  if (productId != null) {
    unawaited(
      router.push<void>(Routes.storeCatalog(wire, categoryId: categoryId)),
    );
    WidgetsBinding.instance.addPostFrameCallback(
      (_) =>
          unawaited(router.push<void>(Routes.productDetail(wire, productId))),
    );
  } else if (categoryId != null) {
    unawaited(
      router.push<void>(Routes.storeCategoryProducts(wire, categoryId)),
    );
  } else {
    unawaited(router.push<void>(Routes.storeCatalog(wire)));
  }
}
