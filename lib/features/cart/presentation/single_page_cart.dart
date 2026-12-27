import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/routing/auth_gate.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/route_visibility.dart';
import '../../../core/routing/store_navigation.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/formatters/uzs.dart';
import '../../../core/ui/theme/app_buttons.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../core/ui/theme/meat_theme.dart';
import '../../../core/ui/theme/ofiyat_theme.dart';
import '../../../core/ui/widgets/ofiyat_background.dart';
import '../../../core/ui/widgets/ornament_loading.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../auth/domain/auth_controller.dart';
import '../../auth/domain/uzbek_phone.dart';
import '../../checkout/data/checkout_models.dart';
import '../../checkout/domain/addresses_controller.dart';
import '../../checkout/domain/checkout_controller.dart';
import '../../checkout/domain/checkout_rules.dart';
import '../../checkout/domain/order_draft_controller.dart';
import '../../checkout/presentation/address_display.dart';
import '../../checkout/presentation/checkout_blocked_reporter.dart';
import '../../checkout/presentation/checkout_flow.dart';
import '../../checkout/presentation/delivery_estimate_message.dart';
import '../../checkout/presentation/widgets/delivery_minimum_progress.dart';
import '../../checkout/presentation/widgets/free_delivery.dart';
import '../../checkout/presentation/widgets/payment_method_selector.dart';
import '../../home/presentation/widgets/store_hours_line.dart';
import '../../payments/data/payment_models.dart';
import '../../payments/domain/payment_availability.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../../store/presentation/widgets/store_state_views.dart';
import '../data/cart_models.dart';
import '../domain/cart_controller.dart';
import 'widgets/empty_cart_view.dart';

typedef WidgetBuilderForCart = Widget Function(CartData cart);

/// Shared cart and checkout; the store supplies its own lines and suggestions.
class SinglePageCart extends ConsumerStatefulWidget {
  const SinglePageCart({
    required this.storeType,
    required this.lineBuilder,
    this.itemsFooter,
    this.suggestionsBuilder,
    required this.heading,
    required this.countLabel,
    this.initialFocus,
    super.key,
  });
  final StoreType storeType;
  final Widget Function(CartItem, bool) lineBuilder;
  final WidgetBuilderForCart? itemsFooter;
  final WidgetBuilderForCart? suggestionsBuilder;
  final String heading;
  final String Function(CartData) countLabel;

  /// `?focus=` — ochilganda shu qismga suriladi.
  final String? initialFocus;

  @override
  ConsumerState<SinglePageCart> createState() => _SinglePageCartState();
}

class _SinglePageCartState extends ConsumerState<SinglePageCart>
    with
        WidgetsBindingObserver,
        CheckoutFlow<SinglePageCart>,
        CheckoutBlockedReporter<SinglePageCart> {
  final _itemsKey = GlobalKey();
  final _summaryKey = GlobalKey();

  @override
  StoreType get checkoutStoreType => widget.storeType;
  final _addressKey = GlobalKey();
  bool get _ofiyat => widget.storeType == StoreType.restaurant;

  /// Mehmon savatni ko'radi va o'zgartiradi; manzil va narx login'dan keyin.
  @override
  bool get mayPrepareCheckout =>
      ref.read(authControllerProvider).isAuthenticated;

  String? _pendingFocus;
  @override
  void initState() {
    super.initState();
    _pendingFocus = widget.initialFocus;
  }

  @override
  void didUpdateWidget(SinglePageCart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFocus != widget.initialFocus) {
      _pendingFocus = widget.initialFocus;
    }
  }

  /// Savat shu sahifaning o'zi: qaytish o'rniga kerakli qismga suriladi.
  @override
  void returnToCart(String focus, {String? notice}) {
    if (notice != null) {
      ref
          .read(orderDraftProvider(checkoutStoreType).notifier)
          .setNotice(notice);
    }
    _reveal(focus);
  }

  void _reveal(String focus) {
    final key = focus == 'products'
        ? _itemsKey
        : focus == 'address'
        ? _addressKey
        : _summaryKey;
    final target = key.currentContext;
    if (target == null) return;
    unawaited(
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 280),
        alignment: .05,
      ),
    );
  }

  bool _checking = false;
  Future<void> _checkPending() async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      final order = await ref
          .read(checkoutControllerProvider(checkoutStoreType).notifier)
          .resolvePending();
      if (mounted && order == null) await _refresh();
    } on Object {
      if (mounted) {
        checkoutMessenger.showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).checkoutResumePending),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _refresh() async {
    if (mayPrepareCheckout) {
      ref
          .read(orderDraftProvider(checkoutStoreType).notifier)
          .invalidatePrepared();
      await prepareCheckout();
    } else {
      await ref
          .read(cartControllerProvider(checkoutStoreType).notifier)
          .refresh();
    }
  }

  Future<void> _confirmClear() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.cartClear),
        content: Text(l10n.cartClearConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: ValueKey('${checkoutStoreType.wire}-cart-clear-confirm'),
            style: AppButtons.dialogAction,
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref
          .read(cartControllerProvider(checkoutStoreType).notifier)
          .clear();
    }
  }

  void _openMenu() =>
      goToStoreTab(context, checkoutStoreType, StoreTab.catalog);

  void _tap(String button) => ref
      .read(interactionTrackerProvider)
      .recordTap(button, storeType: checkoutStoreType);

  /// Mehmon «Buyurtma berish uchun kiring»ni bosdi. Kirgach manzil tanlash
  /// o'zi ochiladi (saqlangan manzil narxi bilan tayyor bo'lsa — kerak emas).
  /// Buyurtmaning o'zi hech qachon avtomatik yuborilmaydi.
  bool _addressOpened = false;
  Future<void> _loginToOrder() async {
    _tap('cart_login');
    if (!await requireAuthentication(context, ref, reason: 'order') ||
        !mounted) {
      return;
    }
    final draftProvider = orderDraftProvider(checkoutStoreType);
    _addressOpened = false;
    await ref.read(draftProvider.notifier).prepare(useSavedAddress: true);
    // Tayyorlash paytida boshqa sahifa yoki tabga o'tgan, yoki manzil
    // sahifasini o'zi ochib yopgan odamni to'xtatmaymiz.
    if (!mounted ||
        _addressOpened ||
        !isRouteStackCurrent(context) ||
        !TickerMode.valuesOf(context).enabled) {
      return;
    }
    final draft = ref.read(draftProvider);
    final cart = ref.read(cartControllerProvider(checkoutStoreType)).value;
    if (cart == null ||
        cart.cart.items.isEmpty ||
        draft.failure != null ||
        draft.fulfillment != FulfillmentType.delivery ||
        // Saqlangan manzil bor, narxi hali so'ralmoqda (savat o'zgardi).
        (draft.addressId != null && draft.quoteInvalidated) ||
        draft.quoteFor(
              cart.cart,
              ref.read(addressesControllerProvider).value ?? const [],
            ) !=
            null) {
      return;
    }
    await chooseAddress();
  }

  void _chooseAddress() {
    _tap('cart_address');
    _addressOpened = true;
    unawaited(chooseAddress());
  }

  void _chooseBranch(CheckoutView view) {
    _tap('cart_branch');
    unawaited(choosePickupBranch(view.eligible, view.branches.hasError));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    listenForCreatedOrder();
    // Mehmon tizimga kirdi — manzil va narx endi tayyorlanadi.
    ref.listen(authControllerProvider.select((auth) => auth.isAuthenticated), (
      previous,
      next,
    ) {
      if (previous == false && next) unawaited(prepareCheckout());
    });
    final authenticated = ref.watch(
      authControllerProvider.select((auth) => auth.isAuthenticated),
    );
    final view = watchCheckoutView();
    final cartAsync = view.cartAsync;
    final cart = view.cart;
    final busy =
        _checking || view.checkout.isSubmitting || checkoutSubmittingPreflight;
    final paymeAvailable =
        authenticated &&
        cart?.items.isNotEmpty == true &&
        ref.watch(paymeAvailableProvider(checkoutStoreType));

    if (_pendingFocus != null &&
        cart?.items.isNotEmpty == true &&
        !view.pending) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _pendingFocus == null) return;
        _reveal(_pendingFocus!);
        _pendingFocus = null;
      });
    }
    final Widget body;
    if (cart == null) {
      final error = cartAsync.error;
      body = error != null
          ? StoreErrorView(
              message: error is ApiFailure
                  ? error.localize(l10n)
                  : l10n.errorUnknown,
              onRetry: () => unawaited(_refresh()),
            )
          : const OrnamentLoading();
    } else if (cart.items.isEmpty) {
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.screenH),
          children: [
            if (authenticated &&
                ref
                        .read(checkoutIdempotencyStoreProvider)
                        .pending(checkoutStoreType) !=
                    null) ...[
              Text(l10n.checkoutResumePending),
              FilledButton.icon(
                icon: const Icon(Icons.refresh),
                label: Text(l10n.orderCheckPending),
                onPressed: busy ? null : _checkPending,
              ),
            ],
            EmptyCartView(onBrowse: _openMenu),
          ],
        ),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: SingleChildScrollView(
          key: ValueKey('${checkoutStoreType.wire}-cart-content'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            AppSpacing.sm,
            AppSpacing.screenH,
            AppSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _content(
              context,
              view,
              cart,
              authenticated,
              busy,
              paymeAvailable,
            ),
          ),
        ),
      );
    }

    return ScaffoldMessenger(
      key: checkoutMessengerKey,
      child: Scaffold(
        backgroundColor: OfiyatBackground.canvas,
        appBar: AppBar(
          backgroundColor: OfiyatBackground.canvas,
          leading: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => appBack(context),
            icon: const Icon(Icons.arrow_back),
          ),
          title: Text(l10n.cartTitle, key: const ValueKey('cart-title')),
          actions: [
            if (cart?.items.isNotEmpty == true)
              IconButton(
                key: ValueKey('${checkoutStoreType.wire}-cart-clear'),
                tooltip: l10n.cartClear,
                onPressed: busy ? null : () => unawaited(_confirmClear()),
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
        body: !_ofiyat
            ? ColoredBox(
                color: checkoutStoreType == StoreType.meat
                    ? MeatTheme.sand
                    : const Color(0xffF6F6F8),
                child: body,
              )
            : OfiyatBackground(background: OfiyatTheme.canvas, child: body),
        bottomNavigationBar: cart == null || cart.items.isEmpty
            ? null
            : _bottomBar(
                context,
                view,
                cart,
                authenticated,
                busy,
                paymeAvailable,
              ),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    CheckoutView view,
    CartData cart,
    bool authenticated,
    bool busy,
    bool paymeAvailable,
  ) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final draft = view.draft;
    final pickup = view.pickup;
    final notice = draft.notice;
    final failure = authenticated
        ? view.failure
        : view.cartState?.mutationFailure;
    final showError =
        failure != null ||
        (authenticated &&
            (view.addressesAsync.hasError ||
                (pickup && view.branches.hasError)));

    return [
      if (authenticated && view.pending)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: LinearProgressIndicator(
            key: ValueKey('${checkoutStoreType.wire}-cart-progress'),
          ),
        ),
      if (notice != null && notice != 'minimum_not_met')
        _Notice(
          text: notice == 'stock_unavailable'
              ? l10n.cartStockUnavailable
              : l10n.cartOrderChanged,
          onClose: () => ref
              .read(orderDraftProvider(checkoutStoreType).notifier)
              .setNotice(null),
        ),
      if (showError)
        _Panel(
          key: ValueKey('${checkoutStoreType.wire}-cart-error'),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  failure?.localize(l10n) ?? l10n.errorUnknown,
                  style: TextStyle(color: colors.error),
                ),
              ),
              TextButton(
                key: ValueKey('${checkoutStoreType.wire}-cart-retry'),
                onPressed: view.pending ? null : () => unawaited(_refresh()),
                child: Text(l10n.commonRetry),
              ),
            ],
          ),
        ),
      StoreHoursLine(
        storeType: checkoutStoreType,
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      ),
      _Panel(
        key: _itemsKey,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xs,
        ),
        child: Column(
          children: [
            _SectionTitle(
              title: widget.heading,
              trailing: widget.countLabel(cart),
            ),
            for (var i = 0; i < cart.items.length; i++) ...[
              const Divider(height: 1),
              widget.lineBuilder(cart.items[i], !busy),
            ],
            if (widget.itemsFooter case final footer?) footer(cart),
          ],
        ),
      ),
      if (!busy && widget.suggestionsBuilder != null)
        widget.suggestionsBuilder!(cart),
      if (authenticated)
        _Panel(
          key: _addressKey,
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (view.showPickup)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  child: _FulfillmentToggle(
                    storeType: checkoutStoreType,
                    key: ValueKey('${checkoutStoreType.wire}-cart-fulfillment'),
                    selected: draft.fulfillment,
                    onChanged: busy
                        ? null
                        : (mode) {
                            ref
                                .read(
                                  orderDraftProvider(
                                    checkoutStoreType,
                                  ).notifier,
                                )
                                .setFulfillment(mode);
                            if (mode == FulfillmentType.delivery) {
                              unawaited(prepareCheckout());
                            }
                          },
                  ),
                ),
              _locationTile(context, view, busy),
              const Divider(height: 1, indent: _InfoRow.textIndent),
              _InfoRow(
                key: ValueKey('${checkoutStoreType.wire}-cart-recipient'),
                icon: Icons.person_outline,
                label: l10n.checkoutRecipient,
                value: _recipient(draft),
                onTap: busy ? null : () => unawaited(editRecipient()),
              ),
            ],
          ),
        ),
      if (authenticated)
        _Panel(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (paymeAvailable ||
                  draft.paymentMethod == PaymentMethod.payme ||
                  ref.watch(paymeStatusProvider(checkoutStoreType)) !=
                      PaymeAvailability.disabled)
                Padding(
                  key: ValueKey('${checkoutStoreType.wire}-cart-payment'),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.checkoutPaymentType,
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      PaymentMethodSelector(
                        storeType: checkoutStoreType,
                        selected: draft.paymentMethod,
                        fulfillment: draft.fulfillment,
                        onChanged: busy
                            ? null
                            : (method) => ref
                                  .read(
                                    orderDraftProvider(
                                      checkoutStoreType,
                                    ).notifier,
                                  )
                                  .setPaymentMethod(method),
                      ),
                    ],
                  ),
                )
              else
                _InfoRow(
                  key: ValueKey('${checkoutStoreType.wire}-cart-payment'),
                  icon: Icons.payments_outlined,
                  label: l10n.checkoutPaymentType,
                  value: pickup
                      ? l10n.checkoutPayCashStore
                      : l10n.checkoutPayCashCourier,
                  chevron: false,
                ),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: TextField(
          key: ValueKey('${checkoutStoreType.wire}-cart-note'),
          controller: checkoutNoteController,
          enabled: !busy,
          maxLength: CheckoutFlow.noteMaxLength,
          minLines: 1,
          maxLines: 3,
          style: const TextStyle(fontSize: 16, height: 1.35),
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: l10n.checkoutNote,
            hintStyle: TextStyle(fontSize: 16, color: colors.onSurfaceVariant),
            prefixIcon: const Icon(Icons.edit_note_outlined),
            // 500 belgi chegarasi qoladi, hisoblagich joy egallamaydi.
            counterText: '',
            filled: true,
            fillColor: colors.surface,
          ),
        ),
      ),
      _Panel(
        key: _summaryKey,
        child: _Summary(
          heading: widget.heading,
          cart: cart,
          view: view,
          authenticated: authenticated,
        ),
      ),
    ];
  }

  Widget _locationTile(BuildContext context, CheckoutView view, bool busy) {
    final l10n = AppLocalizations.of(context);
    final draft = view.draft;
    if (view.pickup) {
      final branch = view.branch;
      final address = branch?.address.trim() ?? '';
      return _InfoRow(
        key: ValueKey('${checkoutStoreType.wire}-cart-location'),
        icon: Icons.storefront_outlined,
        label: l10n.checkoutBranch,
        value: branch?.name ?? l10n.checkoutSelectBranch,
        details: [
          if (view.branches.isLoading)
            l10n.checkoutQuoteCalculating
          else if (address.isNotEmpty)
            address,
        ],
        onTap: busy ? null : () => _chooseBranch(view),
      );
    }
    final selected = view.selected;
    final quote = view.quote;
    final String? status;
    var error = false;
    if (selected == null) {
      status = l10n.cartDeliveryUnknown;
    } else if (draft.estimating) {
      status = l10n.checkoutQuoteCalculating;
    } else if (quote != null) {
      status =
          '${l10n.cartDeliveryFee}: ${deliveryPriceLabel(l10n, quote.deliveryPrice)}';
    } else if (!view.pending) {
      status = quoteError(draft.estimate, l10n);
      error = true;
    } else {
      status = null;
    }
    final address = selected?.placeLabel(ref, l10n).trim() ?? '';
    return _InfoRow(
      key: ValueKey('${checkoutStoreType.wire}-cart-location'),
      icon: Icons.location_on_outlined,
      label: l10n.checkoutAddress,
      value: selected?.displayTitle(l10n) ?? l10n.checkoutChooseAddressAction,
      details: [
        [
          if (address.isNotEmpty && address != selected?.displayTitle(l10n))
            address,
          ?distanceFromStoreLabel(l10n, quote?.distanceKm),
        ].join(' · '),
      ].where((line) => line.isNotEmpty).toList(),
      status: status,
      statusIsError: error,
      onTap: busy ? null : _chooseAddress,
    );
  }

  String _recipient(OrderDraftState draft) {
    final name = (draft.recipientName ?? profileName()).trim();
    final phone = draft.recipientPhone ?? profilePhone();
    final formatted = UzbekPhone.isNormalized(phone)
        ? UzbekPhone.formatFull(phone)
        : phone;
    return [name, formatted].where((part) => part.isNotEmpty).join(' · ');
  }

  Widget _bottomBar(
    BuildContext context,
    CheckoutView view,
    CartData cart,
    bool authenticated,
    bool busy,
    bool paymeAvailable,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final pickup = view.pickup;
    final cartState = view.cartState;
    final hasPendingKey =
        ref.read(checkoutIdempotencyStoreProvider).pending(checkoutStoreType) !=
        null;

    final paymeSelected = view.draft.paymentMethod == PaymentMethod.payme;
    String label = paymeSelected
        ? l10n.checkoutPayWithPayme
        : l10n.cartCheckout;
    String? totalText;
    VoidCallback? onPressed;
    if (!authenticated) {
      label = l10n.restaurantLoginToOrder;
      onPressed = () => unawaited(_loginToOrder());
    } else if (busy) {
      onPressed = null;
    } else if (hasPendingKey) {
      onPressed = () => unawaited(submitCheckout(view.branch?.id));
    } else if (view.failure != null) {
      label = l10n.commonRetry;
      onPressed = view.pending
          ? null
          : () {
              _tap('cart_retry');
              unawaited(_refresh());
            };
    } else if (view.pending) {
      onPressed = null;
    } else if (!pickup && (view.selected == null || view.quote == null)) {
      label = l10n.checkoutChooseAddressAction;
      onPressed = _chooseAddress;
    } else if (pickup && view.branch == null) {
      label = l10n.checkoutSelectBranch;
      onPressed = () => _chooseBranch(view);
    } else if (view.ready) {
      final total = view.total;
      if (total != null) totalText = Uzs.formatWithFraction(total);
      if (!paymeSelected || paymeAvailable) {
        onPressed = () => unawaited(submitCheckout(view.branch?.id));
      }
    }
    if (authenticated &&
        !busy &&
        !hasPendingKey &&
        !view.pending &&
        view.failure == null) {
      reportCheckoutBlocked(
        checkoutStoreType,
        view.ready && paymeSelected && !paymeAvailable
            ? 'payme_unavailable'
            : CheckoutRules.blockedReason(
                cart: cart,
                fulfillment: view.draft.fulfillment,
                estimate: view.draft.quoteInvalidated
                    ? null
                    : view.draft.estimate,
              ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            AppSpacing.sm,
            AppSpacing.screenH,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (authenticated && !pickup)
                DeliveryMinimumProgress(
                  cart: cart,
                  deliveryFee: view.quote?.minimumFee,
                  isConfirmed:
                      !view.pending &&
                      !busy &&
                      view.failure == null &&
                      cartState?.hasPendingMutation == false &&
                      cartState?.unconfirmedKeys.isEmpty == true,
                  onAddProducts: _openMenu,
                ),
              SizedBox(
                height: 56,
                child: FilledButton(
                  key: ValueKey(
                    _ofiyat ? 'restaurant-cart-submit' : 'cart-primary-action',
                  ),
                  onPressed: onPressed,
                  child: busy
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: totalText == null
                              ? Text(
                                  label,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 17,
                                  ),
                                )
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      label,
                                      maxLines: 1,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        height: 1.15,
                                      ),
                                    ),
                                    Text(
                                      totalText,
                                      maxLines: 1,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        height: 1.15,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Yetkazib berish / olib ketish: tanlangani asosiy rangli fonda oq yozuv,
/// ikkinchisi oq fonda chegara bilan (och pastel ranglar ishlatilmaydi).
class _FulfillmentToggle extends StatelessWidget {
  const _FulfillmentToggle({
    required this.storeType,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final StoreType storeType;
  final FulfillmentType selected;
  final ValueChanged<FulfillmentType>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget option(FulfillmentType mode, IconData icon, String label) {
      final active = mode == selected;
      final colors = Theme.of(context).colorScheme;
      final change = onChanged;
      return Expanded(
        child: SizedBox(
          height: 48,
          child: FilledButton.icon(
            key: ValueKey('${storeType.wire}-cart-${mode.name}'),
            onPressed: change == null || active ? null : () => change(mode),
            style: FilledButton.styleFrom(
              backgroundColor: active ? colors.primary : colors.surface,
              foregroundColor: active ? colors.onPrimary : colors.onSurface,
              disabledBackgroundColor: active ? colors.primary : colors.surface,
              disabledForegroundColor: active
                  ? colors.onPrimary
                  : colors.onSurfaceVariant,
              side: BorderSide(
                color: active ? colors.primary : colors.outlineVariant,
              ),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
            ),
            icon: Icon(icon, size: 20),
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        option(
          FulfillmentType.delivery,
          Icons.delivery_dining_outlined,
          l10n.checkoutDelivery,
        ),
        const SizedBox(width: AppSpacing.sm),
        option(
          FulfillmentType.pickup,
          Icons.storefront_outlined,
          l10n.checkoutPickup,
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.heading,
    required this.cart,
    required this.view,
    required this.authenticated,
  });

  final String heading;
  final CartData cart;
  final CheckoutView view;
  final bool authenticated;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final pickup = view.pickup;
    final quote = view.quote;
    final String fee;
    // Mehmon yoki manzil tanlanmagan: narx hali noma'lum, taxmin yozilmaydi.
    final noAddress = !authenticated || view.selected == null;
    if (noAddress) {
      fee = l10n.cartDeliveryFeePending;
    } else if (view.draft.estimating) {
      fee = '…';
    } else {
      fee = quote == null ? '—' : deliveryPriceLabel(l10n, quote.minimumFee);
    }
    final total = noAddress && !pickup
        ? cart.subtotal
        : authenticated
        ? view.total
        : null;
    final minimum = cart.minimumDeliveryOrderAmount;
    final showMinimum =
        !pickup &&
        !authenticated &&
        minimum != null &&
        cart.hasDeliveryMinimum &&
        !cart.meetsDeliveryMinimum;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Row(label: heading, value: Uzs.formatWithFraction(cart.subtotal)),
        // Olib ketishda yetkazish qatori yo'q («Yetkazib berish: bepul»
        // chalg'itardi) — checkout va buyurtma sahifasi bilan bir xil.
        if (!pickup) _Row(label: l10n.cartDeliveryFee, value: fee),
        if (!pickup && noAddress) const FreeDeliveryNote(),
        if (!pickup && !view.draft.estimating && quote?.discounted == true)
          DeliverySavings(quote!),
        const Divider(height: AppSpacing.xl),
        _Row(
          key: ValueKey('${cart.storeTypeWire}-cart-total'),
          label: l10n.checkoutTotal,
          value: total == null ? '—' : Uzs.formatWithFraction(total),
          strong: true,
        ),
        if (showMinimum)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              l10n.restaurantMinimumOrder(Uzs.formatWithFraction(minimum)),
              key: ValueKey('${cart.storeTypeWire}-cart-minimum'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.value,
    this.strong = false,
    super.key,
  });

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final labelStyle = strong
        ? const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)
        : TextStyle(fontSize: 16, color: colors.onSurfaceVariant);
    final valueStyle = strong
        ? const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)
        : const TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.xs,
        children: [
          Text(label, style: labelStyle.copyWith(height: 1.25)),
          Text(value, style: valueStyle.copyWith(height: 1.25)),
        ],
      ),
    );
  }
}

/// Panel sarlavhasi: "Taomlar" · "3 ta".
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final trailing = this.trailing;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                height: 1.25,
              ),
            ),
          ),
          if (trailing != null)
            Expanded(
              child: Text(
                trailing,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Buyurtma ma'lumoti qatori: belgi, kichik sarlavha, qiymat (qalin),
/// qo'shimcha qatorlar va holat (yetkazish narxi yoki xato).
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.details = const [],
    this.status,
    this.statusIsError = false,
    this.onTap,
    this.chevron = true,
    super.key,
  });

  /// Ajratgich chizig'i matn boshidan boshlanadi.
  static const textIndent = AppSpacing.lg + 24 + AppSpacing.md;

  final IconData icon;
  final String label;
  final String value;
  final List<String> details;
  final String? status;
  final bool statusIsError;
  final VoidCallback? onTap;

  /// O'ngdagi `>` — tanlanadigan qatorda (yuborilayotganda ham joyida).
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final status = this.status;
    final detailStyle = TextStyle(
      fontSize: 15,
      height: 1.3,
      color: colors.onSurfaceVariant,
    );
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icon, size: 24, color: colors.primary),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.3,
                      fontWeight: FontWeight.w500,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  for (final detail in details)
                    Text(detail, style: detailStyle),
                  if (status != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        status,
                        style: statusIsError
                            ? detailStyle.copyWith(
                                color: colors.error,
                                fontWeight: FontWeight.w600,
                              )
                            : detailStyle,
                      ),
                    ),
                ],
              ),
            ),
            if (chevron)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Icon(
                  Icons.chevron_right,
                  color: colors.onSurfaceVariant,
                ),
              )
            else
              const SizedBox(width: 24),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: AppSpacing.md),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: padding, child: child),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.onClose});

  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      key: const ValueKey('restaurant-cart-notice'),
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.xs,
            AppSpacing.xs,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(color: colors.onErrorContainer),
                ),
              ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: onClose,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
