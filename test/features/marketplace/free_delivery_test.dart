import 'package:beshkashtan_customer/features/checkout/domain/free_delivery.dart';
import 'package:beshkashtan_customer/features/checkout/presentation/delivery_estimate_message.dart';
import 'package:beshkashtan_customer/features/checkout/presentation/widgets/free_delivery.dart';
import 'package:beshkashtan_customer/features/recommendations/domain/interaction_tracker.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_recommendations_api.dart';

void main() {
  Future<void> show(WidgetTester tester, int left) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          allowanceProvider.overrideWith(
            (_) async => (limit: 3, left: left, guest: false),
          ),
          recommendationsApiProvider.overrideWithValue(
            FakeRecommendationsApi(),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('uz'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: FreeDeliveryCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Home shows remaining deliveries and explains device rule', (
    tester,
  ) async {
    await show(tester, 2);
    final progress = find.byType(LinearProgressIndicator);
    expect(tester.widget<LinearProgressIndicator>(progress).value, 2 / 3);
    final tracker = ProviderScope.containerOf(
      tester.element(find.byType(FreeDeliveryCard)),
    ).read(interactionTrackerProvider);
    await tester.tap(progress);
    await tester.pumpAndSettle();
    expect(find.textContaining('Bir qurilmada'), findsOneWidget);
    expect(tracker.pending.single['props'], {'button': 'free_delivery'});
  });

  testWidgets('Home hides exhausted allowance', (tester) async {
    await show(tester, 0);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  test('nol narx — «Bepul», qolgani so‘mda', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('uz'));
    expect(deliveryPriceLabel(l10n, '0.00'), 'Bepul');
    expect(deliveryPriceLabel(l10n, '0'), 'Bepul');
    expect(deliveryPriceLabel(l10n, '5000.00'), '5\u00a0000 so‘m');
    // Narx kelmagan bo'lsa «Bepul» deb va'da qilinmaydi.
    expect(deliveryPriceLabel(l10n, null), isNot('Bepul'));
    expect(deliveryPriceLabel(l10n, 'xato'), isNot('Bepul'));
  });
}
