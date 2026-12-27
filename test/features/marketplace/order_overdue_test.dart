import 'package:beshkashtan_customer/features/orders/data/order_models.dart';
import 'package:beshkashtan_customer/features/orders/presentation/orders_screen.dart';
import 'package:beshkashtan_customer/features/orders/presentation/widgets/delivery_window_header.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.now();

OrderData _order({
  String status = 'pending',
  String fulfillment = 'delivery',
  Duration age = const Duration(minutes: 5),
  Duration? pastDeadline,
  String payment = 'cash_to_courier',
  String reason = '',
}) => OrderData.fromJson({
  'id': 'o1',
  'order_number': 'BK-1',
  'store_type': 'restaurant',
  'fulfillment_type': fulfillment,
  'status': status,
  'payment_method': payment,
  'payment_status': 'unpaid',
  'total': '20000',
  'can_reorder': true,
  'cancel_reason': reason,
  'created_at': _now.subtract(age).toUtc().toIso8601String(),
  if (pastDeadline != null)
    'delivery_deadline_at': _now
        .subtract(pastDeadline)
        .toUtc()
        .toIso8601String(),
  'items': [
    {'id': 'i1', 'product_name': 'Osh', 'quantity': '1', 'total': '20000'},
  ],
});

Widget _app(Locale locale, Widget child) => ProviderScope(
  child: MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

void main() {
  test('kechikish faqat va’da o‘tib, tugamagan yetkazishda', () {
    const m10 = Duration(minutes: 10);
    const m20 = Duration(minutes: 20);
    const h2 = Duration(hours: 2);
    expect(_order().isOverdue, isFalse);
    expect(_order(age: h2).isOverdue, isTrue);
    expect(_order(age: h2, payment: 'payme').isOverdue, isFalse);
    expect(_order(age: h2, fulfillment: 'pickup').isOverdue, isFalse);
    expect(_order(status: 'accepted', age: h2).isOverdue, isFalse);
    expect(_order(status: 'accepted', pastDeadline: m10).isOverdue, isFalse);
    expect(_order(status: 'accepted', pastDeadline: m20).isOverdue, isTrue);
    expect(
      _order(status: 'out_for_delivery', pastDeadline: m20).isOverdue,
      isTrue,
    );
    for (final done in ['delivered', 'cancelled']) {
      expect(
        _order(status: done, age: h2, pastDeadline: h2).isOverdue,
        isFalse,
      );
    }
  });

  test('bekor sababi nusxalashda yo‘qolmaydi', () {
    final order = _order(status: 'cancelled', reason: ' Mahsulot tugagan ');
    expect(order.cancelReason, 'Mahsulot tugagan');
    expect(order.copyWith().cancelReason, 'Mahsulot tugagan');
  });

  for (final (locale, text) in [
    (const Locale('uz'), 'Buyurtma kechikyapti'),
    (const Locale('ru'), 'Заказ задерживается'),
    (
      const Locale.fromSubtags(languageCode: 'uz', scriptCode: 'Cyrl'),
      'Буюртма кечикяпти',
    ),
  ]) {
    testWidgets('kechikkan buyurtma eski vaqtni ko‘rsatmaydi: $locale', (
      tester,
    ) async {
      final order = _order(
        status: 'accepted',
        pastDeadline: const Duration(hours: 3),
      );
      await tester.pumpWidget(_app(locale, DeliveryWindowHeader(order: order)));
      await tester.pump();
      expect(find.text(text), findsOneWidget);
      expect(find.byKey(const ValueKey('order-delivery-window')), findsNothing);
      await tester.pumpWidget(
        _app(
          locale,
          OrderSummaryCard(order: order, onTap: () {}, storeLabel: 'Ofiyat'),
        ),
      );
      await tester.pump();
      expect(find.text(text), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  test('qayta buyurtma bekor qilinganda ham bor, faolida yo‘q', () {
    expect(_order(status: 'cancelled').showsReorder, isTrue);
    expect(_order(status: 'delivered').showsReorder, isTrue);
    expect(_order(status: 'accepted').showsReorder, isFalse);
  });
}
