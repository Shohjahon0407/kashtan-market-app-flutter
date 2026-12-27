import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/network/api_failure.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/core/ui/widgets/ofiyat_background.dart';
import 'package:beshkashtan_customer/features/orders/data/order_models.dart';
import 'package:beshkashtan_customer/features/orders/data/orders_api.dart';
import 'package:beshkashtan_customer/features/orders/domain/order_realtime_controller.dart';
import 'package:beshkashtan_customer/features/orders/domain/orders_controller.dart';
import 'package:beshkashtan_customer/features/orders/presentation/order_detail_screen.dart';
import 'package:beshkashtan_customer/features/orders/presentation/widgets/order_tracking_panel.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'rejected stale cancel refreshes detail and switches to courier call',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await PrefsStore.load();
      final api = _DepartingOrdersApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            prefsStoreProvider.overrideWithValue(prefs),
            ordersApiProvider.overrideWithValue(api),
            orderRealtimeProvider.overrideWith(_NoopRealtimeController.new),
          ],
          child: const MaterialApp(
            locale: Locale('uz'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: OrderDetailScreen(
              storeType: StoreType.grocery,
              orderId: 'order-1',
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.scrollUntilVisible(
        find.text('Buyurtmani bekor qilish'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Buyurtmani bekor qilish'));
      await tester.pump(const Duration(milliseconds: 300));
      final yes = AppLocalizations.of(
        tester.element(find.byType(AlertDialog)),
      ).commonYes;
      await tester.tap(find.text(yes));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final call = find.byKey(const ValueKey('order-cancel-call-courier'));
      await tester.scrollUntilVisible(
        call,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Buyurtmani bekor qilish'), findsNothing);
      expect(api.cancelCalls, 1);
      expect(api.detailCalls, greaterThanOrEqualTo(2));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('detail minimal: delivered hero bor, QR/timeline/confirm yo‘q', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PrefsStore.load();
    final api = _DeliveredOrdersApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          prefsStoreProvider.overrideWithValue(prefs),
          ordersApiProvider.overrideWithValue(api),
          orderRealtimeProvider.overrideWith(_NoopRealtimeController.new),
        ],
        child: const MaterialApp(
          locale: Locale('uz'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: OrderDetailScreen(
            storeType: StoreType.grocery,
            orderId: 'order-1',
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(OfiyatBackground), findsNothing);
    expect(find.byKey(const ValueKey('order-delivered-hero')), findsOneWidget);
    expect(find.text('Yetkazildi'), findsOneWidget);
    // Stepper: barcha bosqichlar o'tilgan, yakuniy "yetkazildi" joriy.
    expect(
      find.byKey(const ValueKey('order-stage-current-delivered')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('order-stage-pulse')), findsNothing);
    // Mahsulotlar alohida "Buyurtma tafsilotlari" ekranida — bu yerda
    // faqat kirish qatori (soni + jami).
    expect(find.byKey(const ValueKey('order-summary-entry')), findsOneWidget);
    expect(find.text('Buyurtma tafsilotlari'), findsOneWidget);
    expect(find.text('1 ta mahsulot · 17\u00A0000 so‘m'), findsOneWidget);
    expect(find.text('Olma × 2'), findsNothing);
    expect(find.textContaining('BK-SECRET'), findsNothing);
    expect(find.text('1234'), findsNothing);
    expect(find.text('Qabul qildim'), findsNothing);
    expect(find.text('Buyurtma tarixi'), findsNothing);
    expect(find.text('To‘lov'), findsNothing);
  });

  for (final hasMap in [false, true]) {
    testWidgets('Ofiyat tracking themes the panel (map: $hasMap)', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await PrefsStore.load();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            prefsStoreProvider.overrideWithValue(prefs),
            ordersApiProvider.overrideWithValue(
              _DeliveredOrdersApi(
                storeType: StoreType.restaurant,
                hasMap: hasMap,
              ),
            ),
            orderRealtimeProvider.overrideWith(_NoopRealtimeController.new),
          ],
          child: const MaterialApp(
            locale: Locale('uz'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: OrderDetailScreen(
              storeType: StoreType.restaurant,
              orderId: 'order-1',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final canvas = find.byType(OfiyatBackground);
      final map = find.byKey(const ValueKey('order-map'));
      expect(canvas, findsOneWidget);
      expect(
        find.descendant(of: canvas, matching: find.byType(OrderTrackingPanel)),
        findsOneWidget,
      );
      expect(map, hasMap ? findsOneWidget : findsNothing);
      expect(find.descendant(of: canvas, matching: map), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  test('uch locale yangi order statuslarini beradi', () async {
    final uz = await AppLocalizations.delegate.load(const Locale('uz'));
    final cyrl = await AppLocalizations.delegate.load(
      const Locale.fromSubtags(languageCode: 'uz', scriptCode: 'Cyrl'),
    );
    final ru = await AppLocalizations.delegate.load(const Locale('ru'));

    expect(uz.orderStatusDelivering, 'Kuryer yo‘lda');
    expect(cyrl.orderStatusDelivering, 'Курьер йўлда');
    expect(ru.orderStatusDelivering, 'Курьер в пути');
    expect(uz.orderStatusAwaiting, 'Tasdiqlanishi kutilmoqda');
    expect(uz.orderStatusPreparing, 'Tayyorlanmoqda');
  });
}

class _NoopRealtimeController extends OrderRealtimeController {
  @override
  OrderRealtimeState build() =>
      const OrderRealtimeState(status: OrderSocketStatus.disconnected);
}

class _DepartingOrdersApi extends Fake implements OrdersApi {
  bool departed = false;
  int cancelCalls = 0;
  int detailCalls = 0;
  Map<String, dynamic> get data => {
    'id': 'order-1',
    'store_type': 'grocery',
    'fulfillment_type': 'delivery',
    'status': departed ? 'out_for_delivery' : 'ready_for_pickup',
    'user_status': departed ? 'on_way' : 'accepted',
    'can_cancel': !departed,
    'courier_phone': '+998901234567',
  };
  @override
  Future<OrderData> detail(String id) async {
    detailCalls++;
    return OrderData.fromJson(data);
  }

  @override
  Future<OrderTrackingData> tracking(String id) async =>
      OrderTrackingData.fromJson(data);
  @override
  Future<OrderData> cancel(String id) async {
    cancelCalls++;
    departed = true;
    throw const ValidationFailure('This order can no longer be cancelled.', {});
  }
}

class _DeliveredOrdersApi extends Fake implements OrdersApi {
  _DeliveredOrdersApi({
    this.storeType = StoreType.grocery,
    this.hasMap = false,
  });

  final StoreType storeType;
  final bool hasMap;

  OrderData get order => OrderData.fromJson({
    'id': 'order-1',
    'order_number': 'BK-SECRET',
    'store_type': storeType.wire,
    'fulfillment_type': 'delivery',
    if (hasMap) 'address': {'latitude': 41.2, 'longitude': 69.25},
    'status': 'delivered',
    'user_status': 'delivered',
    'subtotal': '12000',
    'delivery_fee': '5000',
    'total': '17000',
    'payment_method': 'cash_to_courier',
    'payment_status': 'pending',
    'delivery_confirmation': {
      'code': '1234',
      'qr_token': 'legacy-token',
      'qr_payload': 'marketplace://order-confirm?token=legacy-token',
    },
    'simplified_timeline': [
      {'key': 'delivered', 'label': 'Yetkazildi', 'state': 'current'},
    ],
    'items': [
      {
        'id': 'item-1',
        'product_id': 'product-1',
        'product_name': 'Olma',
        'quantity': 2,
        'price': '6000',
        'total_price': '12000',
        'addons': <Map<String, dynamic>>[],
      },
    ],
    'created_at': '2026-08-09T08:00:00Z',
  });

  @override
  Future<OrderData> detail(String id) async => order;

  @override
  Future<OrderTrackingData> tracking(String id) async =>
      OrderTrackingData.fromJson({
        'status': 'delivered',
        'user_status': 'delivered',
        'store_type': storeType.wire,
        'fulfillment_type': 'delivery',
      });
}
