import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/storage/account_scope.dart';
import '../../../core/storage/prefs_store.dart';
import '../../../core/store_scope/store_type.dart';
import '../../cart/domain/cart_controller.dart';
import '../../orders/data/order_models.dart';
import '../../orders/domain/orders_controller.dart';
import '../../payments/data/payment_models.dart';
import '../../payments/domain/payment_availability.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../data/checkout_models.dart';
import 'free_delivery.dart';

class CheckoutSubmissionState {
  const CheckoutSubmissionState({this.isSubmitting = false, this.lastOrder});

  final bool isSubmitting;
  final OrderData? lastOrder;
}

/// Pending checkout is persisted before POST and scoped to the account/store.
/// An uncertain attempt retains its original payload/revision across restarts.
/// Only a definitive rejection or handoff to the resulting order clears it.
final Provider<CheckoutIdempotencyStore> checkoutIdempotencyStoreProvider =
    Provider<CheckoutIdempotencyStore>((ref) {
      return CheckoutIdempotencyStore(
        ref.watch(prefsStoreProvider),
        ref.watch(accountScopeProvider),
        () {
          if (ref.mounted) ref.invalidate(pendingCheckoutProvider);
        },
      );
    });

class CheckoutIdempotencyStore {
  CheckoutIdempotencyStore([this.prefs, this.owner = 'test', this.onChange]);
  final void Function()? onChange;
  final PrefsStore? prefs;
  final String owner;
  String _diskKey(StoreType store) =>
      'checkout.pending.v1.$owner.${store.wire}';
  Map<String, dynamic>? pending(StoreType store) {
    final raw = prefs?.getString(_diskKey(store));
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw);
      if (data is Map<String, dynamic> &&
          data['key'] is String &&
          (data['key'] as String).isNotEmpty &&
          _validPayload(data['payload'])) {
        return data;
      }
    } on FormatException {
      /* Never replay unreadable data. */
    }
    return null;
  }

  // A valid JSON envelope can still contain a truncated or incompatible
  // payload. Never cast/replay it, especially as a different payment method.
  bool _validPayload(Object? value) {
    if (value is! Map<String, dynamic> || value['note'] is! String) {
      return false;
    }
    if (value['revision'] != null && value['revision'] is! int) return false;
    for (final field in const [
      'address',
      'branch',
      'recipient_name',
      'recipient_phone',
      'delivery_fee',
    ]) {
      if (value[field] != null && value[field] is! String) return false;
    }
    final fulfillment = FulfillmentType.values
        .where((type) => type.wire == value['fulfillment'])
        .firstOrNull;
    return fulfillment != null &&
        PaymentMethod.values.any(
          (method) => method.wireFor(fulfillment) == value['payment'],
        );
  }

  bool isDamaged(StoreType store) =>
      prefs?.getString(_diskKey(store)) != null && pending(store) == null;

  void _changed() {
    onChange?.call();
  }

  Future<Map<String, dynamic>> prepare(
    StoreType store,
    Map<String, dynamic> payload,
  ) async {
    final existing = pending(store);
    if (existing != null) return existing;
    if (isDamaged(store) || !_validPayload(payload)) {
      throw const UnknownFailure();
    }
    final entry = {
      'key': keyFor(store, jsonEncode(payload)),
      'payload': payload,
    };
    try {
      await prefs?.setString(_diskKey(store), jsonEncode(entry));
    } on Object {
      // SharedPreferences may already expose the failed write in memory.
      // No POST was sent, so this must not become a recoverable attempt.
      try {
        await prefs?.remove(_diskKey(store));
      } on Object {
        // A storage outage still blocks this submission.
      }
      throw const UnknownFailure();
    }
    _changed();
    return entry;
  }

  Future<void> acknowledge(StoreType store) async {
    await prefs?.remove(_diskKey(store));
    clear(store);
    _changed();
  }

  final _entries = <StoreType, ({String signature, String key})>{};

  /// Ayni imzo uchun mavjud kalitni qaytaradi, aks holda yangisini yaratadi.
  String keyFor(StoreType storeType, String signature) {
    final existing = _entries[storeType];
    if (existing != null && existing.signature == signature) {
      return existing.key;
    }
    final key = newIdempotencyKey();
    _entries[storeType] = (signature: signature, key: key);
    return key;
  }

  void clear(StoreType storeType) => _entries.remove(storeType);

  static String newIdempotencyKey() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    // RFC 4122 version 4 + variant bits.
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }
}

final checkoutControllerProvider = NotifierProvider.autoDispose
    .family<CheckoutController, CheckoutSubmissionState, StoreType>(
      (storeType) => CheckoutController(storeType),
    );

class CheckoutController extends Notifier<CheckoutSubmissionState> {
  CheckoutController(this.storeType);

  final StoreType storeType;

  @override
  CheckoutSubmissionState build() {
    ref.watch(accountScopeProvider);
    final pending = ref
        .read(checkoutIdempotencyStoreProvider)
        .pending(storeType);
    if (pending != null) Future.microtask(_recover);
    return CheckoutSubmissionState(isSubmitting: pending != null);
  }

  Future<void> _recover() async {
    if (!ref.mounted) return;
    final owner = ref.read(accountScopeProvider);
    final entry = ref.read(checkoutIdempotencyStoreProvider).pending(storeType);
    if (entry == null) return;
    try {
      final order = await ref
          .read(ordersApiProvider)
          .byCheckoutKey(entry['key'] as String);
      if (ref.mounted && ref.read(accountScopeProvider) == owner) {
        state = CheckoutSubmissionState(lastOrder: order);
      }
    } on Object {
      // Har qanday xato (tarmoq, javobni o'qib bo'lmadi...) — spinner abadiy
      // qolmasin: tugma qaytadi.
      if (ref.mounted && ref.read(accountScopeProvider) == owner) {
        state = const CheckoutSubmissionState();
      }
      // Keep the intent. Submit retries the original payload and revision.
    }
  }

  /// Javobi kelmagan urinishning payload'i hozirgi tanlov bilan bir xilmi.
  ///
  /// Farq qilsa ([resolvePending]) eski urinish yuborilmaydi — aks holda
  /// foydalanuvchi o'zgartirgan manzil/izoh/oluvchi jimgina e'tiborsiz
  /// qolib, buyurtma ESKI manzilga yaratilardi.
  bool pendingMatches({
    required FulfillmentType fulfillmentType,
    required PaymentMethod paymentMethod,
    String? addressId,
    String? pickupBranchId,
    String note = '',
    String? recipientName,
    String? recipientPhone,
  }) {
    final entry = ref.read(checkoutIdempotencyStoreProvider).pending(storeType);
    if (entry == null) return false;
    final payload = Map<String, dynamic>.from(entry['payload'] as Map);
    final pickup = fulfillmentType == FulfillmentType.pickup;
    return payload['fulfillment'] == fulfillmentType.wire &&
        payload['payment'] == paymentMethod.wireFor(fulfillmentType) &&
        (pickup
            ? payload['branch'] == pickupBranchId
            : payload['address'] == addressId) &&
        payload['note'] == note &&
        payload['recipient_name'] == recipientName &&
        payload['recipient_phone'] == recipientPhone &&
        // Savat o'zgargan bo'lsa (miqdor tahrirlangan) eski urinish eski
        // revision bilan qayta yuborilib, har safar 409 olardi. Farq
        // [resolvePending] orqali xavfsiz hal qilinadi.
        payload['revision'] ==
            ref.read(cartControllerProvider(storeType)).value?.cart.revision;
  }

  /// Kutilayotgan (javobi kelmagan) urinishni hal qiladi: server uni
  /// yaratgan bo'lsa — o'sha buyurtma, aks holda kalit tashlanadi va `null`
  /// (keyingi [submit] yangi tanlov va yangi kalit bilan ketadi).
  ///
  /// Server eski so'rovni hali ishlayotgan bo'lsa ham takror buyurtma
  /// bo'lmaydi: yangi urinish `expected_cart_revision` bilan ketadi, eski
  /// buyurtma esa savatni bo'shatib revision'ni o'zgartiradi (409).
  Future<OrderData?> resolvePending() async {
    final keys = ref.read(checkoutIdempotencyStoreProvider);
    final entry = keys.pending(storeType);
    if (entry == null) return null;
    final owner = ref.read(accountScopeProvider);
    final order = await ref
        .read(ordersApiProvider)
        .byCheckoutKey(entry['key'] as String);
    if (!ref.mounted || ref.read(accountScopeProvider) != owner) return null;
    if (order != null) {
      state = CheckoutSubmissionState(lastOrder: order);
      return order;
    }
    await keys.acknowledge(storeType);
    if (ref.mounted && ref.read(accountScopeProvider) == owner) {
      state = const CheckoutSubmissionState();
    }
    return null;
  }

  Future<OrderData?> retryPending() {
    final entry = ref.read(checkoutIdempotencyStoreProvider).pending(storeType);
    if (entry == null) return Future.value(null);
    final payload = Map<String, dynamic>.from(entry['payload'] as Map);
    return submit(
      fulfillmentType: payload['fulfillment'] == 'pickup'
          ? FulfillmentType.pickup
          : FulfillmentType.delivery,
      // Payme urinishi tiklanganda ham Payme bo'lib qoladi (avto-to'lov).
      paymentMethod: payload['payment'] == 'payme'
          ? PaymentMethod.payme
          : PaymentMethod.cash,
      addressId: payload['address'] as String?,
      pickupBranchId: payload['branch'] as String?,
      note: payload['note'] as String,
      recipientName: payload['recipient_name'] as String?,
      recipientPhone: payload['recipient_phone'] as String?,
    );
  }

  Future<OrderData?> submit({
    String? expectedDeliveryFee,
    required FulfillmentType fulfillmentType,
    required PaymentMethod paymentMethod,
    String? addressId,
    String? pickupBranchId,
    String note = '',
    String? recipientName,
    String? recipientPhone,
  }) async {
    if (state.isSubmitting) return null;
    final paymentWire = paymentMethod.wireFor(fulfillmentType);
    final keys = ref.read(checkoutIdempotencyStoreProvider);
    final api = ref.read(ordersApiProvider);
    final owner = ref.read(accountScopeProvider);
    state = const CheckoutSubmissionState(isSubmitting: true);
    var creating = false;
    try {
      final cart = ref.read(cartControllerProvider(storeType)).value?.cart;
      if (keys.pending(storeType) == null && cart?.isOrderable == false) {
        throw const ValidationFailure('', {
          'reason_code': ['product_unavailable'],
        });
      }
      final recovering = keys.pending(storeType) != null;
      if (paymentMethod == PaymentMethod.payme && !recovering) {
        final enabled = ref.read(paymeEnabledProvider);
        if (enabled) ref.invalidate(paymentCapabilitiesProvider);
        final capabilities = enabled
            ? await ref.read(paymentCapabilitiesProvider.future)
            : const <String, bool>{};
        if (!ref.mounted || ref.read(accountScopeProvider) != owner) {
          return null;
        }
        if (capabilities[storeType.wire] != true) {
          throw const ValidationFailure('Payme hozircha mavjud emas.', {
            'reason_code': ['payme_unavailable'],
          });
        }
      }
      final entry = await keys.prepare(storeType, {
        'fulfillment': fulfillmentType.wire,
        'payment': paymentWire,
        'address': addressId,
        'branch': pickupBranchId,
        'note': note,
        'revision': cart?.revision,
        'delivery_fee': ?expectedDeliveryFee,
        'recipient_name': ?recipientName,
        'recipient_phone': ?recipientPhone,
      });
      if (!ref.mounted || ref.read(accountScopeProvider) != owner) return null;
      final key = entry['key'] as String;
      final payload = Map<String, dynamic>.from(entry['payload'] as Map);
      final recovered = recovering ? await api.byCheckoutKey(key) : null;
      if (!ref.mounted || ref.read(accountScopeProvider) != owner) return null;
      creating = recovered == null;
      final order =
          recovered ??
          await api.create(
            storeType: storeType.wire,
            fulfillmentType: payload['fulfillment'] == 'pickup'
                ? FulfillmentType.pickup
                : FulfillmentType.delivery,
            paymentMethod: payload['payment'] as String,
            addressId: payload['address'] as String?,
            pickupBranchId: payload['branch'] as String?,
            note: payload['note'] as String,
            recipientName: payload['recipient_name'] as String?,
            recipientPhone: payload['recipient_phone'] as String?,
            idempotencyKey: key,
            expectedDeliveryFee: payload['delivery_fee'] as String?,
            expectedCartRevision: payload['revision'] as int?,
          );
      // Ekran yopilgan bo'lsa provider dispose bo'lgan: `ref`/`state` ga
      // tegib bo'lmaydi, buyurtma esa baribir mavjud.
      if (!ref.mounted) return order;
      if (ref.read(accountScopeProvider) != owner) return null;
      for (final query in orderQueriesAffectedBy(storeType)) {
        ref.invalidate(ordersControllerProvider(query));
      }
      ref.invalidate(allowanceProvider);
      // Creating an order is the terminal result. Let the UI open tracking
      // before cart reconciliation empties the draft or waits on the network.
      state = CheckoutSubmissionState(isSubmitting: true, lastOrder: order);
      // Analitika: buyurtma shu sessiyada berildi (ekranlar yo'li oxiri).
      ref
          .read(interactionTrackerProvider)
          .recordAction(
            'order_placed',
            props: {
              'order_id': order.id,
              'store_type': storeType.wire,
              'total': order.total,
            },
          );
      try {
        await ref.read(cartControllerProvider(storeType).notifier).refresh();
      } on Object {
        // A failed cleanup cannot turn an already-created order into a failed
        // submission and invite another POST. Cart keeps its own retry state.
      }
      if (!ref.mounted || ref.read(accountScopeProvider) != owner) return null;
      state = CheckoutSubmissionState(lastOrder: order);
      return order;
    } on ApiFailure catch (failure) {
      // A lookup failure is NOT a rejection of the original POST.
      if (creating && _isDefinitive(failure)) {
        // Yakuniy rad javobi (400/409, 404 — manzil yoki filial yo'q, 403):
        // shu payload qayta yuborilganda yangi checkout urinish hisoblanadi.
        // Kalit qolib ketsa, har bosishda AYNAN shu payload yuborilib,
        // do'kon turi bo'yicha buyurtma berib bo'lmay qolardi.
        try {
          await keys.acknowledge(storeType);
        } on Object {
          // Keep the original API error and unlock the UI even if local
          // storage failed. Any remaining key is checked before replay.
        }
      }
      // Network/timeout/5xx uchun esa ayni UUID saqlanadi.
      if (ref.mounted && ref.read(accountScopeProvider) == owner) {
        state = const CheckoutSubmissionState();
      }
      rethrow;
    } on Object {
      if (ref.mounted && ref.read(accountScopeProvider) == owner) {
        state = const CheckoutSubmissionState();
      }
      rethrow;
    }
  }
}

/// Server so'rovni ko'rib chiqib aniq rad etdi — qayta yuborish natijani
/// o'zgartirmaydi.
bool _isDefinitive(ApiFailure failure) =>
    failure is ValidationFailure ||
    failure is NotFoundFailure ||
    failure is ForbiddenFailure;

final pendingCheckoutProvider = FutureProvider.autoDispose<StoreType?>((
  ref,
) async {
  final keys = ref.watch(checkoutIdempotencyStoreProvider);
  for (final type in StoreType.values) {
    final entry = keys.pending(type);
    if (entry == null) continue;
    // Only checkout resolves this key. Home must not issue a duplicate GET.
    return type;
  }
  return null;
});
