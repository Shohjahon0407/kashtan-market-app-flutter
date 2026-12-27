import 'dart:typed_data';

import 'package:beshkashtan_customer/features/launch_stories/data/launch_story.dart';
import 'package:beshkashtan_customer/features/launch_stories/presentation/launch_story_bootstrap.dart';
import 'package:beshkashtan_customer/features/launch_stories/presentation/launch_story_viewer.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

// 1×1 shaffof PNG.
final _png = Uint8List.fromList(const [
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);
final _image = MemoryImage(_png);

LaunchStory story(
  String id, {
  int seconds = 5,
  String cta = '',
  String? product,
  String? category,
}) => LaunchStory(
  id: id,
  imageUrl: 'https://example.com/$id.jpg',
  storeTypeWire: 'household',
  frequency: LaunchStoryFrequency.daily,
  duration: Duration(seconds: seconds),
  cta: cta,
  productId: product,
  categoryId: category,
);

void main() {
  late List<String> shown;
  late LaunchStoryResult? result;

  Future<void> open(WidgetTester tester, List<LaunchStory> stories) async {
    shown = [];
    result = null;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('uz'),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showGeneralDialog<LaunchStoryResult>(
                  context: context,
                  pageBuilder: (_, _, _) => LaunchStoryViewer(
                    stories: stories,
                    imageProvider: (_) => _image,
                    onShown: (s) => shown.add(s.id),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  double progressOf(WidgetTester tester, int index) => tester
      .widget<LinearProgressIndicator>(
        find.byKey(ValueKey('launch-story-progress-$index')),
      )
      .value!;

  testWidgets('kartalar o‘z vaqtida almashadi va oxirida yopiladi', (
    tester,
  ) async {
    await open(tester, [story('a', seconds: 3), story('b', seconds: 4)]);

    expect(shown, ['a']);
    expect(find.text('Xaridlarga'), findsOneWidget);
    // Ochilish animatsiyasi (300 ms) ham karta vaqtiga kiradi: 1,8 / 3 s.
    await tester.pump(const Duration(milliseconds: 1500));
    expect(progressOf(tester, 0), closeTo(0.6, 0.05));
    expect(progressOf(tester, 1), 0);

    await tester.pump(const Duration(milliseconds: 1600));
    expect(shown, ['a', 'b']);
    expect(progressOf(tester, 0), 1);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(result?.exit, LaunchStoryExit.finished);
    expect(result?.story.id, 'b');
  });

  testWidgets('o‘ngga bosish — keyingisi, chapga — oldingisi', (tester) async {
    await open(tester, [story('a'), story('b'), story('c')]);
    final size = tester.getSize(find.byType(LaunchStoryViewer));

    await tester.tapAt(Offset(size.width * 0.8, size.height / 2));
    await tester.pump();
    expect(shown.last, 'b');
    await tester.tapAt(Offset(size.width * 0.1, size.height / 2));
    await tester.pump();
    expect(shown, ['a', 'b', 'a']);
  });

  testWidgets('X va tugma natijasi', (tester) async {
    await open(tester, [story('a', cta: 'Ko‘rish'), story('b')]);
    expect(find.text('Ko‘rish'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('launch-story-close')));
    await tester.pumpAndSettle();
    expect(result?.exit, LaunchStoryExit.close);
    expect(result?.story.id, 'a');

    await open(tester, [story('a', cta: 'Ko‘rish')]);
    await tester.tap(find.byKey(const ValueKey('launch-story-cta')));
    await tester.pumpAndSettle();
    expect(result?.exit, LaunchStoryExit.open);
  });

  testWidgets('bosib turish vaqtni to‘xtatadi', (tester) async {
    await open(tester, [story('a', seconds: 3), story('b')]);
    final center = tester.getCenter(find.byType(LaunchStoryViewer));
    final gesture = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 600)); // uzun bosish
    final paused = progressOf(tester, 0);
    await tester.pump(const Duration(seconds: 5));
    expect(progressOf(tester, 0), closeTo(paused, 0.01));
    expect(shown, ['a']);
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(shown, ['a', 'b']);
  });

  testWidgets('pastga surish yopadi', (tester) async {
    await open(tester, [story('a')]);
    await tester.fling(
      find.byType(LaunchStoryViewer),
      const Offset(0, 300),
      1500,
    );
    await tester.pumpAndSettle();
    expect(result?.exit, LaunchStoryExit.close);
  });

  group('«Xaridlarga» yo‘li', () {
    late List<String> pushed;

    Future<GoRouter> router(WidgetTester tester) async {
      pushed = [];
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (_, _) => const Text('home')),
          GoRoute(
            path: '/store/:type/catalog',
            builder: (_, state) {
              pushed.add(state.uri.toString());
              return const Text('catalog');
            },
            routes: [
              GoRoute(
                path: 'product/:id',
                builder: (_, state) {
                  pushed.add(state.uri.toString());
                  return const Text('product');
                },
              ),
              GoRoute(
                path: 'category/:id',
                builder: (_, state) {
                  pushed.add(state.uri.toString());
                  return const Text('category');
                },
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      return router;
    }

    testWidgets('tovar: katalog kategoriya bilan, ustida tovar', (
      tester,
    ) async {
      final r = await router(tester);
      openLaunchStoryTarget(r, story('a', product: 'p1', category: 'c1'));
      await tester.pumpAndSettle();
      expect(find.text('product'), findsOneWidget);
      expect(pushed.first, '/store/household/catalog?category=c1');
      expect(pushed, contains('/store/household/catalog/product/p1'));
      r.pop();
      await tester.pumpAndSettle();
      expect(find.text('catalog'), findsOneWidget);
    });

    testWidgets('faqat kategoriya va faqat do‘kon', (tester) async {
      final r = await router(tester);
      openLaunchStoryTarget(r, story('a', category: 'c1'));
      await tester.pumpAndSettle();
      expect(find.text('category'), findsOneWidget);
      r.pop();
      await tester.pumpAndSettle();
      openLaunchStoryTarget(r, story('b'));
      await tester.pumpAndSettle();
      expect(find.text('catalog'), findsOneWidget);
    });
  });
}
