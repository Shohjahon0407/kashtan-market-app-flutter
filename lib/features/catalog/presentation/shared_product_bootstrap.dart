import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/platform/product_link_bridge.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/routing/routes.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../auth/domain/auth_controller.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../domain/catalog_controller.dart';
import '../domain/product_share.dart';

/// Ulashilgan mahsulot havolasini ilova ichida ochadi.
///
/// Ikki manba: ilova o'rnatilgan telefonda bosilgan havola (App Link) va
/// havola orqali Play'dan o'rnatilgandan keyingi birinchi ochilish (Install
/// Referrer). Ikkalasi ham faqat mahsulot id'sini beradi — do'kon turi
/// serverdan olinadi, so'ng mahsulot sahifasi joriy ekran USTIGA ochiladi
/// (mijozning turgan joyi yo'qolmaydi, «orqaga» o'sha yerga qaytaradi).
///
/// `MaterialApp.builder` ichida turadi; ko'rinadigan UI'si yo'q. Login talab
/// qilinmaydi — mahsulotni mehmon ham ko'ra oladi.
class SharedProductBootstrap extends ConsumerStatefulWidget {
  const SharedProductBootstrap({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<SharedProductBootstrap> createState() =>
      _SharedProductBootstrapState();
}

class _SharedProductBootstrapState
    extends ConsumerState<SharedProductBootstrap> {
  StreamSubscription<String>? _links;
  ProviderSubscription<bool>? _readySubscription;

  /// Mahsulot id'si → havola qayerdan keldi (`app_link` yoki `install`).
  final _pending = <String, String>{};
  var _ready = false;

  @override
  void initState() {
    super.initState();
    final bridge = ref.read(productLinkBridgeProvider);
    _links = bridge.productIds.listen((id) => _enqueue(id, 'app_link'));
    // Sessiya tekshirilayotganda router splash'da turadi va har qanday
    // manzilni splash'ga qaytaradi — havola shu tugaguncha kutadi.
    _readySubscription = ref.listenManual<bool>(
      authControllerProvider.select((auth) => !auth.isCheckingSession),
      (_, ready) {
        _ready = ready;
        if (ready) _flush();
      },
      fireImmediately: true,
    );
    unawaited(_checkInstallReferrer(bridge));
  }

  @override
  void dispose() {
    unawaited(_links?.cancel());
    _readySubscription?.close();
    super.dispose();
  }

  Future<void> _checkInstallReferrer(ProductLinkBridge bridge) async {
    final referrer = await bridge.takeInstallReferrer();
    if (!mounted) return;
    final id = ProductShareLink.idFromInstallReferrer(referrer);
    if (id != null) _enqueue(id, 'install');
  }

  void _enqueue(String raw, String via) {
    final id = ProductShareLink.normalizeId(raw);
    if (id == null || _pending.containsKey(id)) return;
    _pending[id] = via;
    _flush();
  }

  void _flush() {
    if (!mounted || !_ready || _pending.isEmpty) return;
    final links = Map.of(_pending);
    _pending.clear();
    for (final MapEntry(key: id, value: via) in links.entries) {
      unawaited(_open(id, via));
    }
  }

  Future<void> _open(String id, String via) async {
    String? storeWire;
    String Function(AppLocalizations l10n) problem = (l10n) =>
        l10n.productShareNotFound;
    try {
      final detail = await ref.read(catalogApiProvider).fetchDetail(id);
      storeWire = detail.product.storeType?.wire;
    } on NotFoundFailure {
      // Mahsulot o'chirilgan — standart xabar.
    } on ApiFailure catch (failure) {
      problem = failure.localize;
    } on Object {
      problem = (l10n) => l10n.errorUnknown;
    }
    if (!mounted) return;
    // Mahsulot topilmasa ham yoziladi: odam havoladan kirgani muhim. Aynan
    // javobdan KEYIN: fondagi ilovaga havola `resumed`dan oldin keladi va
    // yozuv yangi tashrif o'rniga oldingisiga tushib qolardi.
    ref
        .read(interactionTrackerProvider)
        .recordAction('link_open', props: {'product_id': id, 'via': via});
    if (storeWire == null) {
      _notify(problem);
      return;
    }
    final router = ref.read(appRouterProvider);
    // Sessiya hozirgina tekshirildi: splash'dan bosh sahifaga redirect
    // tugashini kutamiz, aks holda mahsulot splash ustiga ochilib qolardi.
    for (var frame = 0; frame < 120; frame++) {
      if (router.routeInformationProvider.value.uri.path != Routes.splash) {
        break;
      }
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    final target = Routes.productDetail(storeWire, id);
    if (router.routeInformationProvider.value.uri.path != target) {
      await router.push(target);
    }
  }

  void _notify(String Function(AppLocalizations l10n) message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    if (messenger == null || l10n == null) return;
    messenger.showSnackBar(SnackBar(content: Text(message(l10n))));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
