import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_controller.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_state.dart';
import 'package:beshkashtan_customer/features/auth/presentation/screens/phone_screen.dart';
import 'package:beshkashtan_customer/features/checkout/domain/free_delivery.dart';
import 'package:beshkashtan_customer/features/recommendations/domain/interaction_tracker.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_recommendations_api.dart';

class _FakeAuthController extends AuthController {
  @override
  AuthState build() => const AuthState.unauthenticated();
}

/// Play/huquqiy talab: kirish ekranida foydalanish shartlari va maxfiylik
/// siyosatiga rozilik matni ko'rinishi shart.
void main() {
  testWidgets('kirish ekranida rozilik matni va havolalar bor', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await PrefsStore.load();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          prefsStoreProvider.overrideWithValue(prefs),
          authControllerProvider.overrideWith(_FakeAuthController.new),
        ],
        child: const MaterialApp(
          locale: Locale('uz'),
          supportedLocales: [Locale('uz')],
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: PhoneScreen(isModalPrompt: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final consent = find.byKey(const ValueKey('auth-consent-text'));
    expect(consent, findsOneWidget);

    final rich = tester.widget<Text>(consent);
    final plain = rich.textSpan!.toPlainText();
    expect(plain, contains('Foydalanish shartlari'));
    expect(plain, contains('Maxfiylik siyosati'));
    expect(plain, contains('rozilik bildirasiz'));
  });

  group('kirish nega kerakligi', () {
    Future<void> pump(
      WidgetTester tester,
      DeliveryAllowance? promo, {
      double scale = 1.3,
      Size size = const Size(320, 568),
    }) async {
      // Kichik ekran va yirik shrift: qo'shilgan qatorlar sig'ishi kerak.
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await PrefsStore.load();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            prefsStoreProvider.overrideWithValue(prefs),
            authControllerProvider.overrideWith(_FakeAuthController.new),
            allowanceProvider.overrideWith((_) async => promo),
            recommendationsApiProvider.overrideWithValue(
              FakeRecommendationsApi(),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('uz'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: const PhoneScreen(isModalPrompt: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.text(
          'Raqamingiz buyurtmani yetkazish va siz bilan bog‘lanish uchun kerak.',
        ),
        findsOneWidget,
      );
    }

    final promoLine = find.byKey(const ValueKey('auth-free-delivery'));

    testWidgets('kirish usuli tanlangani yoziladi, raqam yozilmaydi', (
      tester,
    ) async {
      await pump(tester, null);
      final tracker = ProviderScope.containerOf(
        tester.element(find.byType(PhoneScreen)),
      ).read(interactionTrackerProvider);
      final phone = find.byKey(const ValueKey('auth-by-phone'));
      await tester.ensureVisible(phone);
      await tester.tap(phone);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '901234567');
      await tester.pumpAndSettle();
      final event = tracker.pending.single;
      expect(event['name'], 'tap');
      expect(event['props'], {'button': 'login_phone'});
      expect(event['props'].toString(), isNot(contains('90')));
    });

    testWidgets('aksiya yoqilgan: bepul yetkazish ham aytiladi', (
      tester,
    ) async {
      await pump(tester, (limit: 3, left: 3, guest: true));
      expect(promoLine, findsOneWidget);
      expect(find.text('Ilk 3 ta buyurtmada yetkazish bepul'), findsOneWidget);
    });

    testWidgets('klaviatura ochiq: «Davom etish» tugmasi to‘liq ko‘rinadi', (
      tester,
    ) async {
      await pump(
        tester,
        (limit: 3, left: 3, guest: true),
        scale: 1,
        size: const Size(412, 915),
      );
      await tester.tap(find.byKey(const ValueKey('auth-by-phone')));
      const keyboard = 337.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();
      final submit = find.byKey(const ValueKey('auth-prompt-continue'));
      final card = tester.getRect(
        find
            .ancestor(of: submit, matching: find.byType(SingleChildScrollView))
            .first,
      );
      expect(tester.getRect(submit).bottom, lessThanOrEqualTo(card.bottom));
      expect(card.bottom, lessThanOrEqualTo(915 - keyboard));
    });

    testWidgets('katta harfda izoh kirish tugmalarini pastga surmaydi', (
      tester,
    ) async {
      double top(Finder finder) => tester.getTopLeft(finder).dy;
      final button = find.byKey(const ValueKey('auth-by-phone'));
      final why = find.byKey(const ValueKey('auth-why'));
      await pump(tester, null, scale: 1);
      expect(top(why), lessThan(top(button)));
      await tester.pumpWidget(const SizedBox.shrink());
      await pump(tester, null);
      expect(top(why), greaterThan(top(button)));
    });

    testWidgets('shu qurilmada tugagan yoki o‘chirilgan: va’da berilmaydi', (
      tester,
    ) async {
      await pump(tester, (limit: 3, left: 0, guest: true));
      expect(promoLine, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await pump(tester, null);
      expect(promoLine, findsNothing);
    });
  });
}
