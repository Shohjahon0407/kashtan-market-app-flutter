import 'dart:async';

import '../../../core/config/api_endpoints.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/network/json_read.dart';
import '../../../core/network/paginated.dart';
import '../../../core/storage/json_disk_cache.dart';
import '../../checkout/data/checkout_models.dart';
import 'order_models.dart';

class OrdersApi {
  const OrdersApi(this._client, {this.cache, this.cacheKeySuffix});

  final ApiClient _client;

  /// Buyurtmalar ro'yxatining oxirgi muvaffaqiyatli sahifasi — oflayn uchun.
  final JsonDiskCache? cache;
  final String Function()? cacheKeySuffix;

  /// [storeType] `null` — BARCHA do'konlar (server `store_type`ni ixtiyoriy
  /// qabul qiladi va har qatorda `store_type` qaytaradi).
  Future<OffsetPage<OrderData>> fetch({
    String? storeType,
    String? period,
    String? nextUrl,
  }) async {
    final data = nextUrl == null
        ? await _client.get(
            period == 'active' ? '${Api.orders}active/' : Api.orders,
            query: {
              'store_type': ?storeType,
              'page_size': 20,
              if (period != null && period.isNotEmpty && period != 'active')
                'period': period,
            },
          )
        : await _client.getUrl(nextUrl);
    if (nextUrl == null && data is Map<String, dynamic>) {
      _cacheOrders(storeType ?? 'all', period, data);
    }
    return PageDecoder.offset(data, OrderData.fromJson);
  }

  String _periodKey(String? period) {
    if (period == null) return 'all';
    final date = DateTime.now()
        .toUtc()
        .add(const Duration(hours: 5))
        .toIso8601String()
        .substring(0, 10);
    return '$period.$date';
  }

  void _cacheOrders(String storeType, String? period, Object data) {
    try {
      final suffix = cacheKeySuffix?.call();
      if (cache == null || suffix == null) return;
      unawaited(
        cache!.writeJson(
          ordersCacheKey(storeType, _periodKey(period), suffix),
          data,
        ),
      );
    } on Object {
      // Kesh majburiy emas.
    }
  }

  /// Oflaynda ko'rsatiladigan oxirgi ro'yxat.
  Future<({OffsetPage<OrderData> page, DateTime cachedAt})?> cachedOrders({
    String? storeType,
    String? period,
  }) async {
    try {
      final suffix = cacheKeySuffix?.call();
      if (cache == null || suffix == null) return null;
      final raw = await cache!.readEntry(
        ordersCacheKey(storeType ?? 'all', _periodKey(period), suffix),
      );
      if (raw == null) return null;
      return (
        page: PageDecoder.offset(raw.payload, OrderData.fromJson),
        cachedAt: raw.cachedAt,
      );
    } on Object {
      return null;
    }
  }

  Future<OrderData> detail(String id) async {
    final data = await _client.get(Api.order(id));
    return _order(data);
  }

  Future<OrderData> create({
    required String storeType,
    required FulfillmentType fulfillmentType,
    String? addressId,
    String? pickupBranchId,
    required String paymentMethod,
    String note = '',
    String? recipientName,
    String? recipientPhone,
    String? idempotencyKey,
    String? expectedDeliveryFee,
    int? expectedCartRevision,
  }) async {
    final data = await _client.post(
      Api.orders,
      body: {
        'store_type': storeType,
        'expected_cart_revision': ?expectedCartRevision,
        'expected_delivery_fee': ?expectedDeliveryFee,
        'fulfillment_type': fulfillmentType.wire,
        if (fulfillmentType == FulfillmentType.delivery)
          'address_id': addressId,
        if (fulfillmentType == FulfillmentType.pickup)
          'pickup_branch_id': pickupBranchId,
        // Payme is explicit; absent/legacy cash keeps fulfillment semantics.
        'payment_method': paymentMethod,
        if (note.trim().isNotEmpty) 'customer_note': note.trim(),
        if (recipientName?.trim().isNotEmpty == true)
          'recipient_name': recipientName!.trim(),
        if (recipientPhone?.isNotEmpty == true)
          'recipient_phone': recipientPhone,
      },
      headers: idempotencyKey == null || idempotencyKey.isEmpty
          ? null
          : {'Idempotency-Key': idempotencyKey},
      receiveTimeout: AppConfig.orderCreateReceiveTimeout,
    );
    return _order(data);
  }

  Future<OrderData?> byCheckoutKey(String key) async {
    try {
      return _order(await _client.get('${Api.orders}by-checkout-key/$key/'));
    } on NotFoundFailure {
      return null;
    }
  }

  Future<Map<String, dynamic>> reorderPreview(String id) async {
    final raw = await _client.get('${Api.order(id)}reorder-preview/');
    final data = JsonRead.map(raw);
    if (data == null || data['revision'] is! int || data['items'] is! List) {
      throw const UnknownFailure.malformed('reorder preview');
    }
    return data;
  }

  Future<void> reorder(
    String id,
    Map<String, dynamic> selection,
    String key,
  ) async {
    await _client.post(
      '${Api.order(id)}reorder/',
      body: selection,
      headers: {'Idempotency-Key': key},
    );
  }

  Future<OrderData> cancel(String id) async {
    final data = await _client.post(Api.orderCancel(id));
    return _order(data);
  }

  Future<OrderTrackingData> tracking(String id) async {
    final data = await _client.get(Api.orderTracking(id));
    final map = JsonRead.map(data);
    if (map == null) {
      throw const UnknownFailure.malformed('order tracking javobi obyekt emas');
    }
    return OrderTrackingData.fromJson(map);
  }

  OrderData _order(Object? data) {
    final map = JsonRead.map(data);
    if (map == null) {
      throw const UnknownFailure.malformed('order javobi obyekt emas');
    }
    return OrderData.fromJson(map);
  }
}
