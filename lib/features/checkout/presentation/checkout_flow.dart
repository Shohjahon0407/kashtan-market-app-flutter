import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/routes.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/lifecycle/background_resume.dart';
import '../../../core/ui/offline/offline_banner.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../auth/domain/auth_controller.dart';
import '../../cart/data/cart_models.dart';
import '../../cart/domain/cart_controller.dart';
import '../../orders/data/order_models.dart';
import '../../orders/domain/orders_controller.dart'
    show createdOrderSeedProvider;
import '../../payments/data/payment_models.dart';
import '../../payments/domain/payment_availability.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../data/checkout_models.dart';
import '../domain/addresses_controller.dart';
import '../domain/checkout_controller.dart';
import '../domain/checkout_rules.dart';
import '../domain/order_draft_controller.dart';
import 'delivery_address_navigation.dart';
import 'delivery_estimate_message.dart';
import 'widgets/recipient_sheet.dart';

/// Buyurtmani rasmiylashtirish mantig'i — UI'siz.
///
/// Rasmiylashtirish ekrani ([CheckoutScreen]) va restoranning bitta sahifali
/// savati bir xil mantiqni ishlatadi: tayyorlash (manzil, narx, filiallar),
/// yuborish (idempotency, javobi kelmagan urinishni tiklash, server
/// xatolarini qayta ishlash) va tayyor buyurtmani ochish. Mantiq bir joyda —
/// ikki ekran bir-biridan ajralib ketmaydi.
mixin CheckoutFlow<T extends ConsumerStatefulWidget>
    on ConsumerState<T>, WidgetsBindingObserver {
  static const noteMaxLength = 500;

  /// Qaysi do'kon turi savati rasmiylashtiriladi.
  StoreType get checkoutStoreType;

  /// `false` bo'lsa (masalan, mehmon) tarmoqqa chiqilmaydi: manzillar
  /// so'ralmaydi, tayyorlov o'tkazib yuboriladi.
  bool get mayPrepareCheckout => true;

  final checkoutNoteController = TextEditingController();
  final checkoutMessengerKey = GlobalKey<ScaffoldMessengerState>();
  bool _entryCheckComplete = false;
  bool _redirectScheduled = false;
  bool _preparing = false;
  bool _submittingPreflight = false;
  bool _orderOpened = false;
  bool _choosingAddress = false;
  final _backgroundResume = BackgroundResume();

  bool get checkoutEntryCheckComplete => _entryCheckComplete;
  bool get checkoutPreparing => _preparing;
  bool get checkoutSubmittingPreflight => _submittingPreflight;

  @override
  void initState() {
    super.initState();
    checkoutNoteController.text = ref
        .read(orderDraftProvider(checkoutStoreType))
        .note;
    checkoutNoteController.addListener(_saveNote);
    WidgetsBinding.instance.addObserver(this);
    // Savatdagi "Davom etish" hozirgina xuddi shu tekshiruvni qilgan —
    // hech narsa o'zgarmagan bo'lsa qayta yuborilmaydi.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => prepareCheckout(maxAge: OrderDraftController.preparedReuseWindow),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    checkoutNoteController.removeListener(_saveNote);
    checkoutNoteController.dispose();
    super.dispose();
  }

  void _saveNote() => ref
      .read(orderDraftProvider(checkoutStoreType).notifier)
      .setNote(checkoutNoteController.text);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Faqat ilova haqiqatan fonda bo'lgan bo'lsa (ruxsat/GPS oynasidan
    // keyin emas) — aks holda manzil tanlash ochilayotganda butun checkout
    // qayta yuklanardi.
    if (_backgroundResume.shouldRefresh(state) &&
        mounted &&
        ModalRoute.of(context)?.isCurrent == true &&
        // Yashirin shell tabida (masalan, buyurtma ochilgach Payme'dan
        // qaytilganda) checkout qayta tayyorlanmaydi.
        TickerMode.valuesOf(context).enabled &&
        !ref.read(checkoutControllerProvider(checkoutStoreType)).isSubmitting) {
      if (!mayPrepareCheckout) {
        unawaited(
          ref
              .read(cartControllerProvider(checkoutStoreType).notifier)
              .refresh(),
        );
        return;
      }
      // Fonda narx/manzil o'zgargan bo'lishi mumkin — albatta server bilan.
      ref
          .read(orderDraftProvider(checkoutStoreType).notifier)
          .invalidatePrepared();
      unawaited(prepareCheckout());
    }
  }

  ScaffoldMessengerState get checkoutMessenger =>
      checkoutMessengerKey.currentState ?? ScaffoldMessenger.of(context);

  /// [maxAge] berilsa va oxirgi tayyorlov hali yangi bo'lsa (savat, manzil,
  /// usul va narx o'zgarmagan), tarmoqqa chiqilmaydi.
  Future<void> prepareCheckout({Duration? maxAge}) async {
    if (!mounted || _preparing) return;
    if (!mayPrepareCheckout) {
      if (!_entryCheckComplete) setState(() => _entryCheckComplete = true);
      return;
    }
    if (maxAge != null && _preparedRecently(maxAge)) {
      if (!_entryCheckComplete) setState(() => _entryCheckComplete = true);
      return;
    }
    ref.invalidate(paymentCapabilitiesProvider);
    setState(() {
      _preparing = true;
      _entryCheckComplete = false;
    });
    try {
      // Kuryer standart: manzil tanlanmagan bo'lsa saqlangan standart manzil
      // olinadi (GPS so'ralmaydi).
      await ref
          .read(orderDraftProvider(checkoutStoreType).notifier)
          .prepare(revalidateQuote: true, useSavedAddress: true);
      if (!mounted) return;
      final draft = ref.read(orderDraftProvider(checkoutStoreType));
      final cart = ref
          .read(cartControllerProvider(checkoutStoreType))
          .value
          ?.cart;
      if (draft.fulfillment == FulfillmentType.pickup && cart != null) {
        final stores = CheckoutRules.physicalStoreIds(cart);
        if (stores.length == 1) {
          ref.invalidate(storeBranchesProvider(stores.single));
          try {
            await ref.read(storeBranchesProvider(stores.single).future);
          } on Object {
            // The branch provider retains the error for the inline retry UI.
          }
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _preparing = false;
          _entryCheckComplete = true;
        });
      }
    }
  }

  bool _preparedRecently(Duration maxAge) {
    if (!ref
        .read(orderDraftProvider(checkoutStoreType).notifier)
        .isPrepared(maxAge: maxAge)) {
      return false;
    }
    final draft = ref.read(orderDraftProvider(checkoutStoreType));
    if (draft.fulfillment != FulfillmentType.pickup) return true;
    final cart = ref
        .read(cartControllerProvider(checkoutStoreType))
        .value
        ?.cart;
    if (cart == null) return false;
    final stores = CheckoutRules.physicalStoreIds(cart);
    // Olib ketishda filiallar ro'yxati ham yuklangan bo'lishi kerak.
    return stores.length != 1 ||
        ref.read(storeBranchesProvider(stores.single)).hasValue;
  }

  /// A legacy nested address URL can sit above checkout. Wait until checkout
  /// itself is visible before redirecting an incomplete direct-link entry.
  void scheduleCartRedirect(String notice, String focus) {
    if (_redirectScheduled ||
        orderHandoffActive ||
        !_entryCheckComplete ||
        ModalRoute.of(context)?.isCurrent != true ||
        !TickerMode.valuesOf(context).enabled ||
        GoRouter.maybeOf(context) == null) {
      return;
    }
    _redirectScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          orderHandoffActive ||
          ModalRoute.of(context)?.isCurrent != true) {
        _redirectScheduled = false;
        return;
      }
      returnToCart(focus, notice: notice);
    });
  }

  bool get orderHandoffActive {
    final submission = ref.read(checkoutControllerProvider(checkoutStoreType));
    return _submittingPreflight ||
        _orderOpened ||
        submission.isSubmitting ||
        submission.lastOrder != null ||
        ref.read(checkoutIdempotencyStoreProvider).pending(checkoutStoreType) !=
            null;
  }

  void openCreatedOrder(OrderData order, PaymentMethod method) {
    if (!mounted || _orderOpened) return;
    _orderOpened = true;
    // POST javobi detail bilan bir xil — buyurtma ekrani uni darhol ko'rsatadi.
    ref.read(createdOrderSeedProvider).put(order);
    final router = GoRouter.maybeOf(context);
    final autoPay =
        order.paymentMethod == 'payme' && method == PaymentMethod.payme;
    // Izoh keyingi buyurtmaga o'tib ketmasin (ekran tabda tirik qoladi).
    checkoutNoteController.clear();
    ref.read(orderDraftProvider(checkoutStoreType).notifier).clear();
    if (router != null) {
      AppBackCoordinator.of(router).discardCheckout();
      router.go(
        Routes.orderDetail(checkoutStoreType.wire, order.id, autoPay: autoPay),
      );
      unawaited(
        ref
            .read(checkoutIdempotencyStoreProvider)
            .acknowledge(checkoutStoreType),
      );
      ref.invalidate(pendingCheckoutProvider);
    }
  }

  /// Savatga qaytish (bo'sh savat, minimal summa, qoldiq yetmasligi).
  /// Savat va rasmiylashtirish bitta sahifa bo'lgan ekran buni o'zicha
  /// (shu sahifada) bajaradi.
  void returnToCart(String focus, {String? notice}) {
    final controller = ref.read(orderDraftProvider(checkoutStoreType).notifier);
    if (notice != null) controller.setNotice(notice);
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      AppBackCoordinator.of(
        router,
      ).go(Routes.storeCartFor(checkoutStoreType.wire, focus: focus));
    } else {
      Navigator.of(context).maybePop();
    }
  }

  bool canSubmitCheckout(
    CartState cartState,
    List<UserAddress> addresses,
    String? pickupBranchId, {
    bool branchesReady = true,
  }) {
    final draft = ref.read(orderDraftProvider(checkoutStoreType));
    final cart = cartState.cart;
    if (!_entryCheckComplete ||
        _preparing ||
        draft.preparing ||
        draft.estimating ||
        draft.failure != null ||
        cart.items.isEmpty ||
        cartState.hasPendingMutation ||
        cartState.unconfirmedKeys.isNotEmpty ||
        cartState.mutationFailure != null ||
        !branchesReady) {
      return false;
    }
    return CheckoutRules.canSubmit(
      fulfillmentType: draft.fulfillment,
      addressId: draft.addressId,
      estimate: draft.quoteFor(cart, addresses),
      isEstimating: draft.estimating,
      pickupBranchId: pickupBranchId,
      pickupAllowed: CheckoutRules.pickupAllowed(cart),
      cart: cart,
    );
  }

  /// `build` boshida chaqiriladi: yaratilgan buyurtma kelishi bilan uni ochadi.
  void listenForCreatedOrder() {
    // Savat ekrani tab ildizi bo'lsa (restoran) buyurtmadan keyin ham tirik
    // qoladi. Savat bo'shab, qayta to'ldirilganda oldingi buyurtma holati
    // tozalanadi — aks holda ikkinchi buyurtma tugmasi abadiy o'chiq qolardi.
    ref.listen(cartControllerProvider(checkoutStoreType), (previous, next) {
      if (!next.isLoading &&
          !next.hasError &&
          next.value?.cart.items.isEmpty == true &&
          // Kirgandan keyin akkaunt savati mehmon savati qo'shilguncha bo'sh
          // keladi — bu hali "savat bo'shadi" degani emas (pastga qarang).
          !ref.read(orderDraftProvider(checkoutStoreType)).preparing &&
          !orderHandoffActive &&
          checkoutNoteController.text.isNotEmpty) {
        checkoutNoteController.clear();
      }
      if (!_orderOpened) return;
      final before = previous?.value?.cart.items.length ?? 0;
      final now = next.value?.cart.items.length ?? 0;
      if (before == 0 && now > 0) {
        _orderOpened = false;
        _redirectScheduled = false;
        ref.invalidate(checkoutControllerProvider(checkoutStoreType));
      }
    });
    ref.listen(
      orderDraftProvider(checkoutStoreType).select((draft) => draft.preparing),
      (before, preparing) {
        if (before != true || preparing || orderHandoffActive) return;
        final draft = ref.read(orderDraftProvider(checkoutStoreType));
        final cart = ref.read(cartControllerProvider(checkoutStoreType));
        if (cart.isLoading || cart.hasError || draft.failure != null) return;
        if (cart.value?.cart.items.isEmpty == true) {
          checkoutNoteController.clear();
        } else if (draft.note != checkoutNoteController.text) {
          // Kirganda qoralama yangidan boshlanadi: mehmon yozgan izoh unda yo'q.
          _saveNote();
        }
      },
    );
    ref.listen(checkoutControllerProvider(checkoutStoreType), (previous, next) {
      final order = next.lastOrder;
      if (order == null || previous?.lastOrder?.id == order.id) return;
      final method = ref
          .read(orderDraftProvider(checkoutStoreType))
          .paymentMethod;
      // Success is terminal: cart refresh/draft reset must never win a redirect
      // to the empty cart while submit's async cleanup is still unwinding.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) openCreatedOrder(order, method);
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    });
  }

  /// Ekran uchun hisoblangan holat (savat, manzil, narx, filial, tayyorlik).
  /// Ikki post-frame effekti bor: filialsiz do'konda olib ketishdan
  /// yetkazishga o'tish va yagona filialni avtomatik tanlash.
  CheckoutView watchCheckoutView() {
    final cartAsync = ref.watch(cartControllerProvider(checkoutStoreType));
    final addressesAsync = mayPrepareCheckout
        ? ref.watch(addressesControllerProvider)
        : const AsyncData<List<UserAddress>>([]);
    // Izoh (note) har harfda o'zgaradi — u bo'yicha qayta qurilmaydi.
    ref.watch(
      orderDraftProvider(checkoutStoreType).select(orderDraftLayoutSignature),
    );
    final draft = ref.read(orderDraftProvider(checkoutStoreType));
    final checkout = ref.watch(checkoutControllerProvider(checkoutStoreType));
    final cartState = cartAsync.value;
    final cart = cartState?.cart;
    final addresses = addressesAsync.value ?? const <UserAddress>[];
    final quote = cart == null ? null : draft.quoteFor(cart, addresses);
    final storeIds = cart == null
        ? const <String>{}
        : CheckoutRules.physicalStoreIds(cart);
    final pickup = draft.fulfillment == FulfillmentType.pickup;
    // Watched in delivery mode too: whether the pickup option exists at all
    // depends on the store having a pickup (cashier-mode) branch.
    final branches = storeIds.length == 1
        ? ref.watch(storeBranchesProvider(storeIds.single))
        : const AsyncData<List<StoreBranch>>([]);
    final eligible = CheckoutRules.pickupBranches(
      branches.value ?? const <StoreBranch>[],
    );
    final branchesKnown =
        branches.hasValue && !branches.isLoading && !branches.hasError;
    final showPickup =
        cart != null &&
        CheckoutRules.showPickupOption(
          cart: cart,
          branches: branchesKnown ? branches.value : null,
          pickupSelected: pickup,
        );
    if (pickup && cart != null && !showPickup && !checkout.isSubmitting) {
      // The store has no pickup branch (e.g. no cashier mode): fall back to
      // courier delivery instead of offering an empty branch list.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            ref.read(orderDraftProvider(checkoutStoreType)).fulfillment ==
                FulfillmentType.pickup) {
          switchToDelivery();
        }
      });
    }
    final branch =
        eligible
            .where((branch) => branch.id == draft.pickupBranchId)
            .firstOrNull ??
        (eligible.length == 1 ? eligible.single : null);
    if (pickup && branch != null && branch.id != draft.pickupBranchId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref
              .read(orderDraftProvider(checkoutStoreType).notifier)
              .setPickupBranch(branch.id);
        }
      });
    }
    final selected = addresses
        .where((address) => address.id == draft.addressId)
        .firstOrNull;
    final total = cart == null
        ? null
        : CheckoutRules.displayTotal(
            subtotal: cart.subtotal,
            fulfillment: draft.fulfillment,
            estimate: quote,
            estimating: draft.estimating,
          );
    final pending =
        !_entryCheckComplete ||
        _preparing ||
        draft.preparing ||
        draft.estimating ||
        cartAsync.isLoading;
    final failure =
        draft.failure ??
        cartState?.mutationFailure ??
        (cartAsync.error is ApiFailure ? cartAsync.error as ApiFailure : null);
    final ready =
        !orderHandoffActive &&
        cartState != null &&
        !pending &&
        (pickup || (!addressesAsync.hasError && !addressesAsync.isLoading)) &&
        canSubmitCheckout(
          cartState,
          addresses,
          branch?.id,
          branchesReady: !pickup || (!branches.isLoading && !branches.hasError),
        );
    return CheckoutView(
      cartAsync: cartAsync,
      addressesAsync: addressesAsync,
      draft: draft,
      checkout: checkout,
      addresses: addresses,
      quote: quote,
      storeIds: storeIds,
      branches: branches,
      eligible: eligible,
      showPickup: showPickup,
      branch: branch,
      selected: selected,
      total: total,
      pending: pending,
      failure: failure,
      ready: ready,
    );
  }

  String profileName() => ref.read(authControllerProvider).user?.fullName ?? '';

  String profilePhone() =>
      ref.read(authControllerProvider).user?.phoneNumber ?? '';

  String quoteError(DeliveryEstimate? quote, AppLocalizations l10n) =>
      deliveryEstimateMessage(
        quote,
        l10n,
        fallback: l10n.checkoutEstimateUnavailable,
      );

  void switchToDelivery() {
    ref
        .read(orderDraftProvider(checkoutStoreType).notifier)
        .setFulfillment(FulfillmentType.delivery);
    unawaited(prepareCheckout());
  }

  /// "Boshqasini tanlash" — manzil xaritasi/ro'yxati; tanlangach narx shu
  /// ekranda qayta hisoblanadi.
  Future<void> chooseAddress() async {
    // Ruxsat tekshiruvi tugaguncha sahifa ochilmaydi — sekin telefonda
    // ikkinchi bosish ikkita manzil oynasini ochib yuborardi.
    if (_choosingAddress) return;
    _choosingAddress = true;
    try {
      final controller = ref.read(
        orderDraftProvider(checkoutStoreType).notifier,
      );
      final result = await pickCartDeliveryAddress(
        context,
        ref,
        checkoutStoreType,
        initialAddressId: ref
            .read(orderDraftProvider(checkoutStoreType))
            .addressId,
      );
      if (!mounted || result == null) return;
      await controller.acceptAddress(result);
    } finally {
      _choosingAddress = false;
    }
  }

  Future<void> choosePickupBranch(
    List<StoreBranch> branches,
    bool failed,
  ) async {
    if (failed) {
      final cart = ref
          .read(cartControllerProvider(checkoutStoreType))
          .value
          ?.cart;
      final id = cart == null
          ? null
          : CheckoutRules.physicalStoreIds(cart).firstOrNull;
      if (id != null) ref.invalidate(storeBranchesProvider(id));
      return;
    }
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text(
            AppLocalizations.of(context).cartChoosePickup,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          if (branches.isEmpty)
            Text(AppLocalizations.of(context).checkoutEstimateUnavailable),
          for (final branch in branches)
            ListTile(
              key: ValueKey('checkout-pickup-option-${branch.id}'),
              leading: const Icon(Icons.storefront_outlined),
              title: Text(branch.name),
              // Manzili kiritilmagan filialda bo'sh qator qoldirmaymiz.
              subtitle: branch.address.trim().isEmpty
                  ? null
                  : Text(branch.address),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(context, branch.id),
            ),
        ],
      ),
    );
    if (mounted && selected != null) {
      ref
          .read(orderDraftProvider(checkoutStoreType).notifier)
          .setPickupBranch(selected);
    }
  }

  Future<void> editRecipient() async {
    final draft = ref.read(orderDraftProvider(checkoutStoreType));
    final result = await showModalBottomSheet<({String name, String phone})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => RecipientSheet(
        initialName: draft.recipientName ?? profileName(),
        initialPhone: draft.recipientPhone ?? profilePhone(),
        profileName: profileName(),
        profilePhone: profilePhone(),
      ),
    );
    if (!mounted || result == null) return;
    final sameAsProfile =
        result.name == profileName() && result.phone == profilePhone();
    ref
        .read(orderDraftProvider(checkoutStoreType).notifier)
        .setRecipient(
          name: sameAsProfile ? null : result.name,
          phone: sameAsProfile ? null : result.phone,
        );
  }

  /// 400 `pickup_requires_cashier`: the store no longer offers pickup. Show
  /// the server's explanation, refresh the branch list (which then hides the
  /// pickup option) and continue with courier delivery.
  void _handlePickupUnavailable(ValidationFailure failure) {
    final l10n = AppLocalizations.of(context);
    final serverMessage =
        (failure.forField('pickup_branch_id') ??
                failure.forField('pickup_branch') ??
                '')
            .trim();
    final cart = ref
        .read(cartControllerProvider(checkoutStoreType))
        .value
        ?.cart;
    final stores = cart == null
        ? const <String>{}
        : CheckoutRules.physicalStoreIds(cart);
    if (stores.length == 1) {
      ref.invalidate(storeBranchesProvider(stores.single));
    }
    switchToDelivery();
    checkoutMessenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('checkout-pickup-unavailable'),
          behavior: SnackBarBehavior.floating,
          content: Text(
            serverMessage.isNotEmpty ? serverMessage : failure.localize(l10n),
          ),
        ),
      );
  }

  Future<void> submitCheckout(String? pickupBranchId) async {
    if (_preparing || _submittingPreflight) return;
    final payme =
        ref.read(orderDraftProvider(checkoutStoreType)).paymentMethod ==
        PaymentMethod.payme;
    ref
        .read(interactionTrackerProvider)
        .recordTap(
          payme ? 'order_submit_payme' : 'order_submit',
          storeType: checkoutStoreType,
        );
    if (!OfflineGate.check(ref)) return;
    final keys = ref.read(checkoutIdempotencyStoreProvider);
    if (keys.isDamaged(checkoutStoreType)) {
      final l = AppLocalizations.of(context);
      final reset = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Text(l.orderDamaged),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.commonCancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.orderChecked),
            ),
          ],
        ),
      );
      if (reset == true && mounted) await keys.acknowledge(checkoutStoreType);
      return;
    }
    // setState — tugma darhol spinner ko'rsatsin va qayta bosilmasin.
    setState(() => _submittingPreflight = true);
    try {
      if (ref
              .read(checkoutIdempotencyStoreProvider)
              .pending(checkoutStoreType) !=
          null) {
        final controller = ref.read(
          checkoutControllerProvider(checkoutStoreType).notifier,
        );
        final draft = ref.read(orderDraftProvider(checkoutStoreType));
        if (controller.pendingMatches(
          fulfillmentType: draft.fulfillment,
          paymentMethod: draft.paymentMethod,
          addressId: draft.addressId,
          pickupBranchId: draft.pickupBranchId,
          note: checkoutNoteController.text,
          recipientName: draft.recipientName,
          recipientPhone: draft.recipientPhone,
        )) {
          final order = await controller.retryPending();
          if (mounted && order != null) {
            openCreatedOrder(order, _paymentOf(order));
          }
          return;
        }
        // Javobi kelmagan urinishdan keyin manzil/izoh/oluvchi o'zgardi:
        // eski payload yuborilmaydi. Server uni yaratgan bo'lsa — o'shani
        // ochamiz, aks holda yangi tanlov bilan odatdagidek davom etamiz.
        final recovered = await controller.resolvePending();
        if (!mounted) return;
        if (recovered != null) {
          openCreatedOrder(recovered, _paymentOf(recovered));
          return;
        }
      }
      await prepareCheckout(maxAge: OrderDraftController.preparedReuseWindow);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final draft = ref.read(orderDraftProvider(checkoutStoreType));
      final cart = ref.read(cartControllerProvider(checkoutStoreType)).value;
      final addresses = ref.read(addressesControllerProvider).value;
      if (draft.fulfillment == FulfillmentType.pickup && cart != null) {
        final stores = CheckoutRules.physicalStoreIds(cart.cart);
        final eligible = stores.length == 1
            ? (ref.read(storeBranchesProvider(stores.single)).value ??
                      const <StoreBranch>[])
                  .where(
                    (branch) => branch.isActive && branch.isPickupAvailable,
                  )
                  .toList()
            : const <StoreBranch>[];
        pickupBranchId =
            eligible
                .where((branch) => branch.id == draft.pickupBranchId)
                .firstOrNull
                ?.id ??
            (eligible.length == 1 ? eligible.single.id : null);
      }
      if (cart == null ||
          (draft.fulfillment == FulfillmentType.delivery &&
              addresses == null) ||
          !canSubmitCheckout(cart, addresses ?? const [], pickupBranchId)) {
        return;
      }
      final order = await ref
          .read(checkoutControllerProvider(checkoutStoreType).notifier)
          .submit(
            expectedDeliveryFee: draft.fulfillment == FulfillmentType.delivery
                ? draft
                      .quoteFor(cart.cart, addresses ?? const [])
                      ?.deliveryPrice
                : null,
            fulfillmentType: draft.fulfillment,
            paymentMethod: draft.paymentMethod,
            addressId: draft.addressId,
            pickupBranchId: pickupBranchId,
            note: checkoutNoteController.text,
            recipientName: draft.recipientName,
            recipientPhone: draft.recipientPhone,
          );
      if (!mounted || order == null) return;
      openCreatedOrder(order, draft.paymentMethod);
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      if (failure is ValidationFailure) {
        final reason = failure.forField('reason_code') ?? '';
        if (reason == pickupRequiresCashierReason) {
          _handlePickupUnavailable(failure);
          return;
        }
        if (reason == 'stock_unavailable') {
          // Qoldiq yetmaydi: miqdorni faqat savatda o'zgartirish mumkin.
          unawaited(
            ref
                .read(cartControllerProvider(checkoutStoreType).notifier)
                .refresh(),
          );
          returnToCart('products', notice: 'stock_unavailable');
          return;
        }
        if (reason == 'pickup_branch_unavailable') {
          final cart = ref
              .read(cartControllerProvider(checkoutStoreType))
              .value
              ?.cart;
          final stores = cart == null
              ? const <String>{}
              : CheckoutRules.physicalStoreIds(cart);
          if (stores.length == 1) {
            ref.invalidate(storeBranchesProvider(stores.single));
          }
        }
        final structural =
            reason == 'minimum_delivery_order_not_met' ||
            reason.contains('delivery') ||
            reason.contains('radius') ||
            reason.startsWith('address_') ||
            reason == 'pickup_branch_unavailable' ||
            failure.forField('address') != null ||
            failure.forField('address_id') != null ||
            failure.forField('pickup_branch') != null ||
            failure.forField('pickup_branch_id') != null;
        if (structural) {
          await ref
              .read(orderDraftProvider(checkoutStoreType).notifier)
              .prepare(revalidateQuote: true);
          if (!mounted) return;
          if (reason == 'minimum_delivery_order_not_met') {
            returnToCart('recommendations', notice: 'minimum_not_met');
            return;
          }
          // Manzil/hudud muammosi — shu ekranda kartada ko'rinadi.
          checkoutMessenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                content: Text(failure.localize(AppLocalizations.of(context))),
              ),
            );
          return;
        }
      }
      // Unknown/network failures keep the draft and controller idempotency key.
      checkoutMessenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(failure.localize(AppLocalizations.of(context))),
          ),
        );
    } finally {
      if (mounted) setState(() => _submittingPreflight = false);
    }
  }
}

/// Tiklangan buyurtma o'z to'lov usuli bilan ochiladi (Payme → avto-to'lov).
PaymentMethod _paymentOf(OrderData order) =>
    order.paymentMethod == 'payme' ? PaymentMethod.payme : PaymentMethod.cash;

/// [CheckoutFlow.watchCheckoutView] natijasi.
class CheckoutView {
  const CheckoutView({
    required this.cartAsync,
    required this.addressesAsync,
    required this.draft,
    required this.checkout,
    required this.addresses,
    required this.quote,
    required this.storeIds,
    required this.branches,
    required this.eligible,
    required this.showPickup,
    required this.branch,
    required this.selected,
    required this.total,
    required this.pending,
    required this.failure,
    required this.ready,
  });

  final AsyncValue<CartState> cartAsync;
  final AsyncValue<List<UserAddress>> addressesAsync;
  final OrderDraftState draft;
  final CheckoutSubmissionState checkout;
  final List<UserAddress> addresses;
  final DeliveryEstimate? quote;
  final Set<String> storeIds;
  final AsyncValue<List<StoreBranch>> branches;
  final List<StoreBranch> eligible;
  final bool showPickup;
  final StoreBranch? branch;
  final UserAddress? selected;
  final String? total;
  final bool pending;
  final ApiFailure? failure;
  final bool ready;

  CartState? get cartState => cartAsync.value;
  CartData? get cart => cartAsync.value?.cart;
  bool get pickup => draft.fulfillment == FulfillmentType.pickup;
}
