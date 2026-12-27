import 'package:beshkashtan_customer/features/checkout/domain/free_delivery.dart';
import 'package:beshkashtan_customer/features/checkout/presentation/widgets/free_delivery.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> show(WidgetTester tester, int left) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          allowanceProvider.overrideWith(
            (_) async => (limit: 3, left: left, guest: false),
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
    await tester.tap(progress);
    await tester.pumpAndSettle();
    expect(find.textContaining('Bir qurilmada'), findsOneWidget);
  });

  testWidgets('Home hides exhausted allowance', (tester) async {
    await show(tester, 0);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });
}
