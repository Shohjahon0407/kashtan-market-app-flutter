import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/features/checkout/domain/free_delivery.dart';
import 'package:beshkashtan_customer/features/home/presentation/widgets/free_delivery_intro.dart';
import 'package:beshkashtan_customer/features/splash/presentation/startup_intro.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const headline = 'Ilk 3 ta buyurtmada yetkazish bepul';

  Future<ProviderContainer> openHome(
    WidgetTester tester,
    PrefsStore prefs,
    DeliveryAllowance? allowance,
  ) async {
    final container = ProviderContainer(
      overrides: [
        prefsStoreProvider.overrideWithValue(prefs),
        allowanceProvider.overrideWith((_) async => allowance),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData(
            bottomSheetTheme: const BottomSheetThemeData(showDragHandle: true),
          ),
          locale: const Locale('uz'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: FreeDeliveryIntro()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('waits for intro and does not repeat after a fresh launch', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PrefsStore.load();
    const allowance = (limit: 3, left: 3, guest: true);
    final first = await openHome(tester, prefs, allowance);
    expect(find.text(headline), findsNothing);
    first.read(startupIntroFinishedProvider.notifier).markFinished();
    await tester.pumpAndSettle();
    expect(find.text(headline), findsOneWidget);
    expect(
      tester.widget<BottomSheet>(find.byType(BottomSheet)).showDragHandle,
      isFalse,
    );
    final artwork = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.image is AssetImage &&
          (widget.image as AssetImage).assetName.endsWith(
            'free-delivery-campaign.webp',
          ),
    );
    expect(artwork, findsOneWidget);
    await tester.tap(find.text('Davom etish'));
    await tester.pumpAndSettle();
    expect(find.text(headline), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    final second = await openHome(tester, prefs, allowance);
    second.read(startupIntroFinishedProvider.notifier).markFinished();
    await tester.pumpAndSettle();
    expect(find.text(headline), findsNothing);
  });

  testWidgets('premium sheet closes on a 320dp screen with 2x text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() async {
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      await tester.binding.setSurfaceSize(null);
    });
    SharedPreferences.setMockInitialValues({});
    final prefs = await PrefsStore.load();
    final app = await openHome(tester, prefs, (limit: 3, left: 3, guest: true));
    app.read(startupIntroFinishedProvider.notifier).markFinished();
    await tester.pumpAndSettle();
    expect(find.text(headline), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Yopish'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  for (final allowance in <DeliveryAllowance?>[
    null,
    (limit: 3, left: 0, guest: false),
  ]) {
    testWidgets('no popup for $allowance', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await PrefsStore.load();
      final app = await openHome(tester, prefs, allowance);
      app.read(startupIntroFinishedProvider.notifier).markFinished();
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(prefs.getString(FreeDeliveryIntro.seenKey), isNull);
    });
  }
}
