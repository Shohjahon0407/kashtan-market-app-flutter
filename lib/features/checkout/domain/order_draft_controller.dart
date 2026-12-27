import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_failure.dart';
import '../../../core/storage/account_scope.dart';
import '../../../core/store_scope/store_type.dart';
import '../../cart/data/cart_models.dart';
import '../../cart/domain/cart_controller.dart';
import '../../cart/domain/offline_cart_queue.dart';
import '../../payments/data/payment_models.dart';
import '../data/checkout_models.dart';
import 'addresses_controller.dart';
import 'checkout_rules.dart';
import 'delivery_address_selection.dart';

/// Machine-readable UI notices. Translations belong to the presentation layer.
abstract final class OrderDraftNotice {
  static const cartNotReady = 'cart_not_ready';
  static const cartEmpty = 'cart_empty';
  static const addressMissing = 'address_missing';
  static const addressChanged = 'address_changed';
  static const deliveryUnavailable = 'delivery_unavailable';
}

class OrderDraftState {
  const OrderDraftState({
    this.fulfillment = FulfillmentType.delivery,
    this.selection,
    this.pickupBranchId,
    this.note = '',
    this.paymentMethod = PaymentMethod.cash,
    this.preparing = false,
    this.estimating = false,
    this.quoteInvalidated = false,
    this.failure,
    this.notice,
    this.recipientName,
    this.recipientPhone,
  });

  final FulfillmentType fulfillment;

  /// Oluvchi (boshqa odamga buyurtma). `null` — profildagi ism/raqam.
  final String? recipientName;

  /// `+998XXXXXXXXX`; `null` — profildagi raqam.
  final String? recipientPhone;
  final DeliveryAddressSelection? selection;
  final String? pickupBranchId;
  final String note;
  final PaymentMethod paymentMethod;
  final bool preparing;
  final bool estimating;
  final bool quoteInvalidated;
  final ApiFailure? failure;
  final String? notice;

  String? get addressId => selection?.address.id;

  /// May be unavailable: use this only to explain a server coverage response.
  /// Totals and eligibility must use [quoteFor] instead.
  DeliveryEstimate? get estimate =>
      fulfillment == FulfillmentType.delivery ? selection?.estimate : null;

  DeliveryEstimate? quoteFor(CartData cart, List<UserAddress> addresses) {
    if (fulfillment != FulfillmentType.delivery ||
        estimating ||
        quoteInvalidated ||
        failure != null) {
      return null;
    }
    final chosen = selection;
    final current = addresses.where((a) => a.id == addressId).firstOrNull;
    if (chosen == null ||
        current == null ||
        !hasDeliveryCoordinates(current) ||
        !chosen.matches(current, cart) ||
        CheckoutRules.displayTotal(
              subtotal: cart.subtotal,
              fulfillment: fulfillment,
              estimate: chosen.estimate,
            ) ==
            null) {
      return null;
    }
    return chosen.estimate;
  }

  /// Olib ketish tanlangan bo'lsa ham saqlangan manzil uchun oxirgi yetkazish
  /// narxi — "Kuryer" tugmasida "manzil tanlang" deb chalg'itmaslik uchun.
  DeliveryEstimate? deliveryPreviewFor(
    CartData cart,
    List<UserAddress> addresses,
  ) =>
      copyWith(fulfillment: FulfillmentType.delivery).quoteFor(cart, addresses);

  OrderDraftState copyWith({
    FulfillmentType? fulfillment,
    DeliveryAddressSelection? Function()? selection,
    String? Function()? pickupBranchId,
    String? note,
    PaymentMethod? paymentMethod,
    bool? preparing,
    bool? estimating,
    bool? quoteInvalidated,
    ApiFailure? Function()? failure,
    String? Function()? notice,
    String? Function()? recipientName,
    String? Function()? recipientPhone,
  }) => OrderDraftState(
    fulfillment: fulfillment ?? this.fulfillment,
    selection: selection == null ? this.selection : selection(),
    pickupBranchId: pickupBranchId == null
        ? this.pickupBranchId
        : pickupBranchId(),
    note: note ?? this.note,
    paymentMethod: paymentMethod ?? this.paymentMethod,
    preparing: preparing ?? this.preparing,
    estimating: estimating ?? this.estimating,
    quoteInvalidated: quoteInvalidated ?? this.quoteInvalidated,
    failure: failure == null ? this.failure : failure(),
    notice: notice == null ? this.notice : notice(),
    recipientName: recipientName == null ? this.recipientName : recipientName(),
    recipientPhone: recipientPhone == null
        ? this.recipientPhone
        : recipientPhone(),
  );
}

/// Draft'ning izohdan (note) tashqari ko'rinishga ta'sir qiluvchi maydonlari.
///
/// Izoh har harfda draft'ga yoziladi; savat va checkout ekranlari butun
/// draft'ni kuzatsa, har bosishda ikkala og'ir ekran ham qayta qurilardi.
/// Ular shu imzo bo'yicha `select` qiladi (izoh matni TextField'ning o'zida).
Object orderDraftLayoutSignature(OrderDraftState d) => (
  d.fulfillment,
  d.selection,
  d.pickupBranchId,
  d.paymentMethod,
  d.preparing,
  d.estimating,
  d.quoteInvalidated,
  d.failure,
  d.notice,
  d.recipientName,
  d.recipientPhone,
);

/// Deliberately not autoDispose: going to a catalog/detail route must not lose
/// the order-local choice. Nothing here is persisted to disk or the account.
final orderDraftProvider =
    NotifierProvider.family<OrderDraftController, OrderDraftState, StoreType>(
      OrderDraftController.new,
    );

class OrderDraftController extends Notifier<OrderDraftState> {
  OrderDraftController(this.storeType);

  final StoreType storeType;
  int _epoch = 0;
  int _quoteRevision = 0;
  String? _requestedKey;
  String? _pickupStoreScope;
  bool _refreshScheduled = false;
  Future<bool>? _prepareInFlight;
  _PreparedSnapshot? _lastPrepared;

  /// "Davom etish" → checkout ochilishi → "Buyurtma berish". Foydalanuvchi
  /// checkout'da odatda 30 soniyadan ko'proq turadi (manzil, izoh, oluvchi).
  /// Shu muddat ichida va hech narsa o'zgarmagan bo'lsa (savat revision'i,
  /// manzil, usul, narx) tekshiruv zanjirini (savat + manzillar + narx — sekin
  /// internetda o'nlab soniya) qayta yubormaymiz: server baribir
  /// `expected_cart_revision`ni tekshiradi va narxni o'zi qayta hisoblaydi.
  static const preparedReuseWindow = Duration(minutes: 3);

  @override
  OrderDraftState build() {
    final owner = ref.watch(accountScopeProvider);
    _epoch++;
    _quoteRevision++;
    _requestedKey = null;
    _pickupStoreScope = null;
    _refreshScheduled = false;
    _prepareInFlight = null;
    _lastPrepared = null;
    ref.listen(cartControllerProvider(storeType), (_, next) {
      if (next.isLoading || next.hasError) return;
      final cart = next.value;
      if (cart == null || !_stable(cart)) return;
      if (cart.cart.items.isEmpty) {
        // Kirgandan keyin akkaunt savati mehmon savati qo'shilguncha bo'sh
        // keladi. Tayyorlash ketayotgan bo'lsa bo'sh savatni uning o'zi
        // tekshiradi — bu yerda tozalansa u yarim yo'lda uzilib qolardi.
        if (!state.preparing) clear();
        return;
      }
      if (state.pickupBranchId != null &&
          _pickupStoreScope != deliveryStoreScope(cart.cart)) {
        setPickupBranch(null);
      }
      if (state.fulfillment == FulfillmentType.pickup &&
          !CheckoutRules.pickupAllowed(cart.cart)) {
        setFulfillment(FulfillmentType.delivery);
      }
      _synchronizeSelection();
    });
    if (owner != 'guest') {
      ref.listen(addressesControllerProvider, (_, next) {
        if (!next.isLoading && !next.hasError) _synchronizeSelection();
      });
    }
    return const OrderDraftState();
  }

  bool _current(int epoch) => ref.mounted && epoch == _epoch;

  static bool _stable(CartState cart) =>
      !cart.hasPendingMutation &&
      cart.unconfirmedKeys.isEmpty &&
      cart.mutationFailure == null;

  String _key(UserAddress address, CartData cart) =>
      '${address.id}|${address.latitude}|${address.longitude}|'
      '${deliveryStoreScope(cart)}';

  void _synchronizeSelection() {
    if (state.preparing || state.selection == null) return;
    final cartValue = ref.read(cartControllerProvider(storeType));
    final addressValue = ref.read(addressesControllerProvider);
    final cart = cartValue.value;
    final addresses = addressValue.value;
    if (cartValue.isLoading ||
        cartValue.hasError ||
        addressValue.isLoading ||
        addressValue.hasError ||
        cart == null ||
        addresses == null ||
        !_stable(cart)) {
      return;
    }
    final addressFailure = ref
        .read(addressesControllerProvider.notifier)
        .refreshFailure;
    if (addressFailure != null) {
      _quoteRevision++;
      state = state.copyWith(
        quoteInvalidated: true,
        estimating: false,
        failure: () => addressFailure,
      );
      return;
    }
    final address = addresses.where((a) => a.id == state.addressId).firstOrNull;
    if (address == null || !hasDeliveryCoordinates(address)) {
      _quoteRevision++;
      _requestedKey = null;
      state = state.copyWith(
        selection: () => null,
        estimating: false,
        failure: () => null,
        notice: () => OrderDraftNotice.addressChanged,
      );
      return;
    }
    if (state.fulfillment != FulfillmentType.delivery ||
        _key(address, cart.cart) == _requestedKey) {
      return;
    }
    _quoteRevision++;
    state = state.copyWith(estimating: true, failure: () => null);
    if (_refreshScheduled) return;
    _refreshScheduled = true;
    final epoch = _epoch;
    scheduleMicrotask(() {
      if (!_current(epoch)) return;
      _refreshScheduled = false;
      unawaited(refreshQuote());
    });
  }

  /// Oxirgi muvaffaqiyatli [prepare] [maxAge] ichida bo'lib, savat, manzil,
  /// qabul usuli va narx o'zgarmagan bo'lsa `true` — tarmoqqa chiqmasdan
  /// davom etsa bo'ladi.
  bool isPrepared({Duration maxAge = preparedReuseWindow}) {
    final last = _lastPrepared;
    if (last == null || last.epoch != _epoch) return false;
    if (DateTime.now().difference(last.at) > maxAge) return false;
    if (_prepareInFlight != null ||
        state.preparing ||
        state.estimating ||
        state.failure != null ||
        state.fulfillment != last.fulfillment) {
      return false;
    }
    final cart = ref.read(cartControllerProvider(storeType)).value;
    if (cart == null ||
        !_stable(cart) ||
        cart.cart.items.isEmpty ||
        cart.cart.revision != last.cartRevision ||
        !ref.read(offlineCartQueueProvider).isEmpty) {
      return false;
    }
    if (last.fulfillment == FulfillmentType.pickup) {
      return CheckoutRules.pickupAllowed(cart.cart);
    }
    final addresses = ref.read(addressesControllerProvider).value;
    if (addresses == null ||
        state.addressId == null ||
        state.addressId != last.addressId ||
        ref.read(addressesControllerProvider.notifier).refreshFailure != null) {
      return false;
    }
    return state.quoteFor(cart.cart, addresses) != null;
  }

  void _rememberPrepared() {
    final cart = ref.read(cartControllerProvider(storeType)).value?.cart;
    _lastPrepared = cart == null
        ? null
        : _PreparedSnapshot(
            epoch: _epoch,
            at: DateTime.now(),
            fulfillment: state.fulfillment,
            cartRevision: cart.revision,
            addressId: state.addressId,
          );
  }

  /// Merge and reconcile before opening the address selector or checkout.
  /// A successful synchronization does not imply that the minimum is met.
  ///
  /// [maxAge] berilsa va oxirgi tayyorlov hali yangi bo'lsa ([isPrepared]),
  /// tarmoqqa chiqmasdan `true` qaytadi.
  Future<bool> prepare({
    bool revalidateQuote = true,
    bool useSavedAddress = false,
    Duration? maxAge,
  }) {
    final active = _prepareInFlight;
    if (active != null) return active;
    if (maxAge != null && revalidateQuote && isPrepared(maxAge: maxAge)) {
      return Future.value(true);
    }
    final future = _prepare(
      revalidateQuote: revalidateQuote,
      useSavedAddress: useSavedAddress,
    );
    _prepareInFlight = future;
    unawaited(
      future.whenComplete(() {
        if (identical(_prepareInFlight, future)) _prepareInFlight = null;
      }),
    );
    return future;
  }

  /// Savatni server bilan solishtiradi — BITTA GET. Provider hali yuklanayotgan
  /// bo'lsa o'sha yuklanishni kutadi (ilgari `.future` dan keyin yana
  /// `refresh()` chaqirilib, bir xil savat ikki marta so'ralardi).
  Future<void> _syncCart() async {
    final provider = cartControllerProvider(storeType);
    final value = ref.read(provider);
    if (value.isLoading) {
      await ref.read(provider.future);
      return;
    }
    if (!value.hasValue) {
      ref.invalidate(provider);
      await ref.read(provider.future);
      return;
    }
    await ref.read(provider.notifier).refresh();
  }

  /// Manzillarni server bilan solishtiradi — BITTA GET (yuqoridagidek).
  /// Xato qaytariladi, tashlanmaydi: savat bilan parallel ketadi va savat
  /// tekshiruvi erta chiqib ketsa ham ishlov berilmagan xato qolmasin.
  Future<Object?> _syncAddresses() async {
    try {
      final value = ref.read(addressesControllerProvider);
      if (value.isLoading) {
        await ref.read(addressesControllerProvider.future);
      } else {
        await ref.read(addressesControllerProvider.notifier).refresh();
      }
      return null;
    } on Object catch (error) {
      return error;
    }
  }

  Future<bool> _prepare({
    required bool revalidateQuote,
    required bool useSavedAddress,
  }) async {
    final epoch = _epoch;
    final hadItems = _cartIs(empty: false);
    // Mehmon savati akkauntga qo'shildi va savat serverdan keldi.
    var synced = false;
    _lastPrepared = null;
    state = state.copyWith(
      preparing: true,
      failure: () => null,
      notice: () => null,
    );
    try {
      final before = ref.read(cartControllerProvider(storeType)).value;
      if (before != null &&
          (before.hasPendingMutation || before.unconfirmedKeys.isNotEmpty)) {
        state = state.copyWith(
          failure: () => before.mutationFailure,
          notice: () => OrderDraftNotice.cartNotReady,
        );
        return false;
      }
      final queue = ref.read(offlineCartQueueProvider);
      await queue.flush();
      if (!_current(epoch)) return false;
      if (!queue.isEmpty) {
        state = state.copyWith(
          failure: () => const NetworkFailure(),
          notice: () => OrderDraftNotice.cartNotReady,
        );
        return false;
      }
      await ref.read(guestCartCoordinatorProvider).mergeIfNeeded();
      if (!_current(epoch)) return false;
      bool needsAddresses() =>
          state.fulfillment == FulfillmentType.delivery &&
          (state.selection != null || useSavedAddress);
      // Savat va manzillar bir-biriga bog'liq emas — parallel so'raladi;
      // faqat narx (estimate) ikkalasining natijasini kutadi.
      final cartSync = _syncCart();
      Future<Object?>? addressSync = needsAddresses() ? _syncAddresses() : null;
      await cartSync;
      if (!_current(epoch)) return false;
      final cartValue = ref.read(cartControllerProvider(storeType));
      final cart = cartValue.value;
      if (cartValue.isLoading || cartValue.hasError || cart == null) {
        state = state.copyWith(
          failure: () => _asFailure(cartValue.error),
          notice: () => OrderDraftNotice.cartNotReady,
        );
        return false;
      }
      if (!_stable(cart)) {
        state = state.copyWith(
          failure: () => cart.mutationFailure,
          notice: () => OrderDraftNotice.cartNotReady,
        );
        return false;
      }
      synced = true;
      if (cart.cart.items.isEmpty) return false; // `finally` tozalaydi
      if (state.fulfillment == FulfillmentType.pickup) {
        if (CheckoutRules.pickupAllowed(cart.cart)) {
          _rememberPrepared();
          return true;
        }
        setFulfillment(FulfillmentType.delivery);
      }
      if (state.selection == null && !useSavedAddress) return true;
      addressSync ??= _syncAddresses();
      final addressError = await addressSync;
      if (!_current(epoch) || _cartIs(empty: true)) return false;
      if (addressError != null) {
        state = state.copyWith(failure: () => _asFailure(addressError));
        return false;
      }
      final addressController = ref.read(addressesControllerProvider.notifier);
      // Cached addresses remain useful in the selector. They are not proof
      // that the server still has these coordinates when confirming an order.
      final addressFailure = addressController.refreshFailure;
      if (addressFailure != null) {
        state = state.copyWith(
          quoteInvalidated: true,
          failure: () => addressFailure,
        );
        return !revalidateQuote;
      }
      if (state.selection == null && useSavedAddress) {
        final addresses =
            ref.read(addressesControllerProvider).value ??
            const <UserAddress>[];
        final usable = addresses.where(hasDeliveryCoordinates);
        final saved =
            usable.where((address) => address.isDefault).firstOrNull ??
            usable.firstOrNull;
        if (saved == null) return true;
        // This is only a pending server quote, never a zero-price assumption.
        state = state.copyWith(
          selection: () => DeliveryAddressSelection(
            address: saved,
            estimate: const DeliveryEstimate(available: false, detail: ''),
            storeScope: deliveryStoreScope(cart.cart),
          ),
          quoteInvalidated: true,
        );
      }
      // Opening the selector must not require the previous quote to be valid:
      // choosing a different address is how unavailable delivery is resolved.
      if (!revalidateQuote) return true;
      await refreshQuote();
      if (!_current(epoch)) return false;
      final addresses = ref.read(addressesControllerProvider).value ?? const [];
      final latestCart = ref.read(cartControllerProvider(storeType)).value;
      if (_cartIs(empty: true)) return false;
      final ready =
          latestCart != null &&
          _stable(latestCart) &&
          state.quoteFor(latestCart.cart, addresses) != null;
      if (ready) _rememberPrepared();
      return ready;
    } on Object catch (error) {
      if (_current(epoch)) {
        state = state.copyWith(failure: () => _asFailure(error));
      }
      return false;
    } finally {
      if (_current(epoch)) {
        // Tayyorlash davomida savat bo'shagan: oluvchi, to'lov turi va xato
        // keyingi savatga o'tmasin. Mehmon savati hali qo'shilmagan bo'lsa
        // (merge xatosi) bo'sh savat vaqtinchalik — qoralama saqlanadi.
        if ((synced || hadItems) && _cartIs(empty: true)) {
          clear();
        } else {
          state = state.copyWith(preparing: false);
        }
      }
    }
  }

  /// Server tasdiqlagan savat bo'shmi (yoki aksincha to'lami). Yuklanayotgan,
  /// xato bergan yoki o'zgarishi saqlanmagan savatga ikkalasi ham `false`.
  bool _cartIs({required bool empty}) {
    final value = ref.read(cartControllerProvider(storeType));
    final cart = value.value;
    return !value.isLoading &&
        !value.hasError &&
        cart != null &&
        _stable(cart) &&
        cart.cart.items.isEmpty == empty;
  }

  Future<void> acceptAddress(DeliveryAddressSelection selection) async {
    final epoch = _epoch;
    final revision = ++_quoteRevision;
    try {
      final cart = await ref.read(cartControllerProvider(storeType).future);
      final addresses = await ref.read(addressesControllerProvider.future);
      if (!_current(epoch) || revision != _quoteRevision) return;
      final current = addresses
          .where((a) => a.id == selection.address.id)
          .firstOrNull;
      if (current == null || !hasDeliveryCoordinates(current)) {
        state = state.copyWith(
          selection: () => null,
          failure: () => null,
          notice: () => OrderDraftNotice.addressMissing,
        );
        return;
      }
      state = state.copyWith(
        selection: () => selection,
        fulfillment: FulfillmentType.delivery,
        estimating: false,
        quoteInvalidated: false,
        failure: () => null,
        notice: () => null,
      );
      if (selection.matches(current, cart.cart) && _stable(cart)) {
        _requestedKey = _key(current, cart.cart);
        if (state.quoteFor(cart.cart, addresses) == null) {
          state = state.copyWith(
            notice: () => OrderDraftNotice.deliveryUnavailable,
          );
        }
        return;
      }
      await refreshQuote();
    } on Object catch (error) {
      if (_current(epoch) && revision == _quoteRevision) {
        state = state.copyWith(failure: () => _asFailure(error));
      }
    }
  }

  Future<void> refreshQuote() async {
    final epoch = _epoch;
    final revision = ++_quoteRevision;
    final cartValue = ref.read(cartControllerProvider(storeType));
    final addressValue = ref.read(addressesControllerProvider);
    final cart = cartValue.value;
    final address = addressValue.value
        ?.where((a) => a.id == state.addressId)
        .firstOrNull;
    if (state.fulfillment != FulfillmentType.delivery) {
      state = state.copyWith(estimating: false);
      return;
    }
    // Keep the server response for error explanations without ever reviving an
    // old fee merely because a different operation clears the failure field.
    state = state.copyWith(quoteInvalidated: true);
    if (cartValue.isLoading ||
        cartValue.hasError ||
        cart == null ||
        !_stable(cart)) {
      state = state.copyWith(
        estimating: false,
        failure: () => cart?.mutationFailure,
        notice: () => OrderDraftNotice.cartNotReady,
      );
      return;
    }
    if (addressValue.isLoading || addressValue.hasError) {
      state = state.copyWith(
        estimating: false,
        failure: () => _asFailure(addressValue.error),
      );
      return;
    }
    final addressFailure = ref
        .read(addressesControllerProvider.notifier)
        .refreshFailure;
    if (addressFailure != null) {
      state = state.copyWith(estimating: false, failure: () => addressFailure);
      return;
    }
    if (address == null || !hasDeliveryCoordinates(address)) {
      state = state.copyWith(
        estimating: false,
        selection: () => null,
        failure: () => null,
        notice: () => OrderDraftNotice.addressMissing,
      );
      return;
    }
    final key = _key(address, cart.cart);
    _requestedKey = key;
    state = state.copyWith(
      estimating: true,
      failure: () => null,
      notice: () => null,
    );
    try {
      final quote = await ref
          .read(checkoutApiProvider)
          .estimate(
            storeType: storeType.wire,
            latitude: address.latitude!,
            longitude: address.longitude!,
          );
      if (!_quoteIsCurrent(epoch, revision, key)) {
        _dropQuote(epoch, revision);
        return;
      }
      state = state.copyWith(
        selection: () => DeliveryAddressSelection(
          address: address,
          estimate: quote,
          storeScope: deliveryStoreScope(cart.cart),
        ),
        estimating: false,
        quoteInvalidated: false,
        failure: () => null,
        notice: () =>
            CheckoutRules.displayTotal(
                  subtotal: cart.cart.subtotal,
                  fulfillment: FulfillmentType.delivery,
                  estimate: quote,
                ) ==
                null
            ? OrderDraftNotice.deliveryUnavailable
            : null,
      );
    } on Object catch (error) {
      if (!_quoteIsCurrent(epoch, revision, key)) {
        _dropQuote(epoch, revision);
        return;
      }
      state = state.copyWith(
        estimating: false,
        failure: () => _asFailure(error),
      );
    }
  }

  /// Javob kelguncha savat o'zgargan (saqlanmagan o'chirish), yangi so'rov esa
  /// yo'q: "hisoblanmoqda" holati osilib qolmasin, savatning keyingi javobi
  /// narxni qayta so'rasin.
  void _dropQuote(int epoch, int revision) {
    if (!_current(epoch) || revision != _quoteRevision) return;
    _requestedKey = null;
    state = state.copyWith(estimating: false);
  }

  bool _quoteIsCurrent(int epoch, int revision, String key) {
    if (!_current(epoch) || revision != _quoteRevision) return false;
    final cart = ref.read(cartControllerProvider(storeType)).value;
    final address = ref
        .read(addressesControllerProvider)
        .value
        ?.where((a) => a.id == state.addressId)
        .firstOrNull;
    return state.fulfillment == FulfillmentType.delivery &&
        cart != null &&
        address != null &&
        _key(address, cart.cart) == key;
  }

  void setFulfillment(FulfillmentType fulfillment) {
    final cart = ref.read(cartControllerProvider(storeType)).value?.cart;
    if (fulfillment == FulfillmentType.pickup &&
        cart != null &&
        !CheckoutRules.pickupAllowed(cart)) {
      fulfillment = FulfillmentType.delivery;
    }
    if (fulfillment == state.fulfillment) return;
    _quoteRevision++;
    _requestedKey = null;
    _pickupStoreScope = null;
    _lastPrepared = null;
    state = state.copyWith(
      fulfillment: fulfillment,
      pickupBranchId: () => null,
      estimating: false,
      failure: () => null,
      notice: () => null,
    );
    if (fulfillment == FulfillmentType.delivery) _synchronizeSelection();
  }

  void setPickupBranch(String? id) {
    final cart = ref.read(cartControllerProvider(storeType)).value?.cart;
    _pickupStoreScope = id != null && cart != null
        ? deliveryStoreScope(cart)
        : null;
    state = state.copyWith(
      pickupBranchId: () => id,
      failure: () => null,
      notice: () => null,
    );
  }

  void setNote(String note) => state = state.copyWith(note: note);

  /// Bo'sh qiymat — profildagi ma'lumotga qaytadi.
  void setRecipient({String? name, String? phone}) => state = state.copyWith(
    recipientName: () =>
        name == null || name.trim().isEmpty ? null : name.trim(),
    recipientPhone: () => phone == null || phone.isEmpty ? null : phone,
  );

  void setPaymentMethod(PaymentMethod method) =>
      state = state.copyWith(paymentMethod: method);

  void setNotice(String? notice) =>
      state = state.copyWith(notice: () => notice);

  void clear() {
    _epoch++;
    _quoteRevision++;
    _requestedKey = null;
    _pickupStoreScope = null;
    _refreshScheduled = false;
    _prepareInFlight = null;
    _lastPrepared = null;
    state = const OrderDraftState();
  }

  /// Keyingi [prepare] albatta server bilan solishtirsin (resume, xato).
  void invalidatePrepared() => _lastPrepared = null;

  static ApiFailure _asFailure(Object? error) =>
      error is ApiFailure ? error : const UnknownFailure();
}

/// Oxirgi muvaffaqiyatli tayyorlovning "barmoq izi" ([OrderDraftController.isPrepared]).
class _PreparedSnapshot {
  const _PreparedSnapshot({
    required this.epoch,
    required this.at,
    required this.fulfillment,
    required this.cartRevision,
    required this.addressId,
  });

  final int epoch;
  final DateTime at;
  final FulfillmentType fulfillment;
  final int? cartRevision;
  final String? addressId;
}
