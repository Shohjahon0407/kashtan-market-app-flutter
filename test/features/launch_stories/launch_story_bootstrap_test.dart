import 'dart:async';
import 'dart:typed_data';

import 'package:beshkashtan_customer/core/routing/app_router.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/features/app_update/presentation/update_navigation_gate.dart';
import 'package:beshkashtan_customer/features/launch_stories/data/launch_story.dart';
import 'package:beshkashtan_customer/features/launch_stories/domain/launch_story_schedule.dart';
import 'package:beshkashtan_customer/features/launch_stories/presentation/launch_story_bootstrap.dart';
import 'package:beshkashtan_customer/features/launch_stories/presentation/launch_story_viewer.dart';
import 'package:beshkashtan_customer/features/recommendations/domain/interaction_tracker.dart';
import 'package:beshkashtan_customer/features/splash/presentation/startup_intro.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApi implements LaunchStoryApi {
  _FakeApi(this.stories, {this.failFirst = false});
  final List<LaunchStory> stories;
  bool failFirst;
  int calls = 0;
  @override
  Future<List<LaunchStory>> list() async {
    calls++;
    if (failFirst) {
      failFirst = false;
      throw StateError('cancelled: account changed');
    }
    return stories;
  }
}

final _image = MemoryImage(Uint8List.fromList(const [0]));

LaunchStory story(
  String id, {
  LaunchStoryFrequency frequency = LaunchStoryFrequency.daily,
  String? product,
}) => LaunchStory(
  id: id,
  imageUrl: 'https://example.com/$id.jpg',
  storeTypeWire: 'household',
  frequency: frequency,
  duration: const Duration(seconds: 5),
  productId: product,
  categoryId: product == null ? null : 'c1',
);

/// Yuklash, kadrlar va qayta urinish taymeri (400 ms) uchun bir necha kadr.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  late PrefsStore prefs;
  late List<Map<String, Object?>> events;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await PrefsStore.load();
    events = [];
  });

  Future<(GoRouter, ProviderContainer)> mount(
    WidgetTester tester,
    List<LaunchStory> stories, {
    String initial = '/',
    bool imageLoads = true,
    bool introFinished = true,
    _FakeApi? api,
    ValueNotifier<bool>? ready,
  }) async {
    final key = GlobalKey<NavigatorState>();
    final gate = UpdateNavigationGate();
    final router = GoRouter(
      initialLocation: initial,
      navigatorKey: key,
      observers: [gate.observer()],
      routes: [
        for (final path in ['/', '/checkout'])
          GoRoute(
            path: path,
            builder: (_, _) => Scaffold(body: Text('page $path')),
          ),
        GoRoute(
          path: '/store/:type/catalog',
          builder: (_, _) => const Scaffold(body: Text('catalog')),
          routes: [
            GoRoute(
              path: 'product/:id',
              builder: (_, state) =>
                  Scaffold(body: Text('product ${state.pathParameters['id']}')),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    addTearDown(gate.dispose);
    final container = ProviderContainer(
      overrides: [
        appRouterProvider.overrideWithValue(router),
        appRootNavigatorKeyProvider.overrideWithValue(key),
        updateNavigationGateProvider.overrideWithValue(gate),
        launchStoryApiProvider.overrideWithValue(api ?? _FakeApi(stories)),
        launchStoryImageProvider.overrideWithValue((_) => _image),
        launchStoryPrecacheProvider.overrideWithValue(
          (_, _) async => imageLoads,
        ),
        launchStoryScheduleProvider.overrideWithValue(
          LaunchStorySchedule(prefs),
        ),
        interactionTrackerProvider.overrideWithValue(
          InteractionTracker(send: (batch) async => events.addAll(batch)),
        ),
      ],
    );
    addTearDown(container.dispose);
    if (introFinished) {
      container.read(startupIntroFinishedProvider.notifier).markFinished();
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('uz'),
          builder: (_, child) => ValueListenableBuilder<bool>(
            valueListenable: ready ?? ValueNotifier(true),
            builder: (_, isReady, _) =>
                LaunchStoryBootstrap(isAppReady: isReady, child: child!),
          ),
        ),
      ),
    );
    await settle(tester);
    return (router, container);
  }

  List<String> actions(ProviderContainer container) => [
    for (final e in container.read(interactionTrackerProvider).pending)
      if (e['type'] == 'action')
        '${e['name']}:${(e['props'] as Map?)?['story_id']}',
  ];

  testWidgets(
    'bosh sahifada chiqadi, ko‘rilgani saqlanadi va keyingi ochilishda chiqmaydi',
    (tester) async {
      final (_, container) = await mount(tester, [story('a'), story('b')]);

      expect(find.byType(LaunchStoryViewer), findsOneWidget);
      expect(actions(container), ['launch_story_view:a']);
      await tester.tap(find.byKey(const ValueKey('launch-story-close')));
      await tester.pumpAndSettle();
      expect(find.byType(LaunchStoryViewer), findsNothing);
      expect(actions(container), [
        'launch_story_view:a',
        'launch_story_close:a',
      ]);
      // `b` ko'rilmadi — keyingi safar faqat u chiqadi.
      expect(
        LaunchStorySchedule(
          prefs,
        ).due([story('a'), story('b')]).map((s) => s.id),
        ['b'],
      );
    },
  );

  testWidgets('«Xaridlarga» — katalog, keyin tovar', (tester) async {
    final (router, container) = await mount(tester, [
      story('a', product: 'p1'),
    ]);
    await tester.tap(find.byKey(const ValueKey('launch-story-cta')));
    await tester.pumpAndSettle();
    expect(find.text('product p1'), findsOneWidget);
    expect(actions(container).last, 'launch_story_click:a');
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('catalog'), findsOneWidget);
  });

  testWidgets('forma sahifasida chiqmaydi, xavfsiz sahifaga o‘tganda chiqadi', (
    tester,
  ) async {
    final (router, _) = await mount(tester, [story('a')], initial: '/checkout');
    expect(find.byType(LaunchStoryViewer), findsNothing);
    router.go('/');
    await settle(tester);
    expect(find.byType(LaunchStoryViewer), findsOneWidget);
  });

  testWidgets(
    'boshqa oyna yopilguncha kutadi, uzoq tursa ham o‘tkazib yubormaydi',
    (tester) async {
      final (router, _) = await mount(tester, [
        story('a'),
      ], introFinished: false);
      final context = router.routerDelegate.navigatorKey.currentContext!;
      // Ishga tushishdagi boshqa taklif oynasi.
      unawaited(
        showModalBottomSheet<void>(
          context: context,
          builder: (_) => const Text('promo sheet'),
        ),
      );
      await settle(tester);
      ProviderScope.containerOf(
        context,
      ).read(startupIntroFinishedProvider.notifier).markFinished();
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 250)); // 15 soniya
      }
      expect(find.byType(LaunchStoryViewer), findsNothing);
      Navigator.of(context).pop();
      await settle(tester);
      expect(find.byType(LaunchStoryViewer), findsOneWidget);
    },
  );

  testWidgets(
    'sessiya tiklanguncha so‘ramaydi; bekor qilingan so‘rov qayta yuboriladi',
    (tester) async {
      final ready = ValueNotifier(false);
      final api = _FakeApi([story('a')], failFirst: true);
      await mount(tester, [story('a')], api: api, ready: ready);
      expect(api.calls, 0);
      ready.value = true;
      await settle(tester);
      await settle(tester);
      expect(api.calls, 2);
      expect(find.byType(LaunchStoryViewer), findsOneWidget);
    },
  );

  testWidgets(
    'sessiya tiklanishi uzoq cho‘zilsa ham karta o‘tkazib yuborilmaydi',
    (tester) async {
      final ready = ValueNotifier(false);
      await mount(tester, [story('a')], ready: ready);
      // Intro tugagan, lekin sessiya 12 soniya tiklanmoqda.
      for (var i = 0; i < 48; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      ready.value = true;
      await settle(tester);
      expect(find.byType(LaunchStoryViewer), findsOneWidget);
    },
  );

  testWidgets('intro tugamaguncha chiqmaydi', (tester) async {
    final (_, container) = await mount(tester, [
      story('a'),
    ], introFinished: false);
    expect(find.byType(LaunchStoryViewer), findsNothing);
    container.read(startupIntroFinishedProvider.notifier).markFinished();
    await settle(tester);
    expect(find.byType(LaunchStoryViewer), findsOneWidget);
  });

  testWidgets(
    'rasm yuklanmasa yoki ko‘rsatiladigan karta bo‘lmasa — chiqmaydi',
    (tester) async {
      await mount(tester, [story('a')], imageLoads: false);
      expect(find.byType(LaunchStoryViewer), findsNothing);

      await LaunchStorySchedule(prefs).markShown('b');
      await mount(tester, [story('b', frequency: LaunchStoryFrequency.once)]);
      expect(find.byType(LaunchStoryViewer), findsNothing);
    },
  );
}
