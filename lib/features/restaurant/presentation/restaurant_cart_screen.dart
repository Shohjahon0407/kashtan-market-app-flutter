import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/routing/auth_gate.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/store_navigation.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/formatters/uzs.dart';
import '../../../core/ui/theme/app_buttons.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../core/ui/widgets/ofiyat_background.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../auth/domain/auth_controller.dart';
import '../../auth/domain/uzbek_phone.dart';
import '../../cart/data/cart_models.dart';
import '../../cart/domain/cart_controller.dart';
import '../../cart/presentation/widgets/empty_cart_view.dart';
import '../../checkout/data/checkout_models.dart';
import '../../checkout/domain/checkout_controller.dart';
import '../../checkout/domain/order_draft_controller.dart';
import '../../checkout/presentation/address_display.dart';
import '../../checkout/presentation/checkout_flow.dart';
import '../../checkout/presentation/widgets/delivery_minimum_progress.dart';
import '../../store/presentation/widgets/store_state_views.dart';
import 'widgets/restaurant_cart_line.dart';

/// Restoran savati va buyurtma berish — BITTA sahifa.
///
/// Taomlar, yetkazish yoki olib ketish, manzil/filial, oluvchi, izoh, to'lov
/// (naqd) va jami shu yerda; "Buyurtma berish" buyurtmani yaratib, kuzatish
/// sahifasini ochadi. Yuborish mantig'i [CheckoutFlow] da — rasmiylashtirish
/// ekrani bilan umumiy.
class RestaurantCartScreen extends ConsumerStatefulWidget {
  const RestaurantCartScreen({this.initialFocus, super.key});

  /// `?focus=` — ochilganda shu qismga suriladi.
  final String? initialFocus;

  @override
  ConsumerState<RestaurantCartScreen> createState() =>
      _RestaurantCartScreenState();
}

class _RestaurantCartScreenState extends ConsumerState<RestaurantCartScreen>
    with WidgetsBindingObserver, CheckoutFlow<RestaurantCartScreen> {
  final _itemsKey = GlobalKey();
  final _summaryKey = GlobalKey();

  @override
  StoreType get checkoutStoreType => StoreType.restaurant;

  /// Mehmon savatni ko'radi va o'zgartiradi; manzil va narx login'dan keyin.
  @override
  bool get mayPrepareCheckout =>
      ref.read(authControllerProvider).isAuthenticated;

  @override
  void initState() {
    super.initState();
    final focus = widget.initialFocus;
    if (focus != null && focus.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(focus));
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
    final key = focus == 'products' ? _itemsKey : _summaryKey;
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
            key: const ValueKey('restaurant-cart-clear-confirm'),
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
      goToStoreTab(context, StoreType.restaurant, StoreTab.catalog);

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
    final busy = view.checkout.isSubmitting || checkoutSubmittingPreflight;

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
          : const Center(child: CircularProgressIndicator());
    } else if (cart.items.isEmpty) {
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.screenH),
          children: [
            EmptyCartView(
              storeLabel: l10n.storeRestaurant,
              onBrowse: _openMenu,
            ),
          ],
        ),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          key: const ValueKey('restaurant-cart-content'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            AppSpacing.sm,
            AppSpacing.screenH,
            AppSpacing.xxl,
          ),
          children: _content(context, view, cart, authenticated, busy),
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
                key: const ValueKey('restaurant-cart-clear'),
                tooltip: l10n.cartClear,
                onPressed: busy ? null : () => unawaited(_confirmClear()),
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
        body: OfiyatBackground(child: body),
        bottomNavigationBar: cart == null || cart.items.isEmpty
            ? null
            : _bottomBar(context, view, cart, authenticated, busy),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    CheckoutView view,
    CartData cart,
    bool authenticated,
    bool busy,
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
        const Padding(
          padding: EdgeInsets.only(bottom: AppSpacing.sm),
          child: LinearProgressIndicator(
            key: ValueKey('restaurant-cart-progress'),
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
          key: const ValueKey('restaurant-cart-error'),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  failure?.localize(l10n) ?? l10n.errorUnknown,
                  style: TextStyle(color: colors.error),
                ),
              ),
              TextButton(
                key: const ValueKey('restaurant-cart-retry'),
                onPressed: view.pending ? null : () => unawaited(_refresh()),
                child: Text(l10n.commonRetry),
              ),
            ],
          ),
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
              title: l10n.restaurantCartDishes,
              trailing: l10n.cartItemsCount(cart.totalQuantity),
            ),
            for (var i = 0; i < cart.items.length; i++) ...[
              const Divider(height: 1),
              RestaurantCartLine(item: cart.items[i], enabled: !busy),
            ],
          ],
        ),
      ),
      if (authenticated)
        _Panel(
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
                    key: const ValueKey('restaurant-cart-fulfillment'),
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
                key: const ValueKey('restaurant-cart-recipient'),
                icon: Icons.person_outline,
                label: l10n.checkoutRecipient,
                value: _recipient(draft),
                onTap: busy ? null : () => unawaited(editRecipient()),
              ),
              const Divider(height: 1, indent: _InfoRow.textIndent),
              _InfoRow(
                key: const ValueKey('restaurant-cart-payment'),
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
          key: const ValueKey('restaurant-cart-note'),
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
        child: _Summary(cart: cart, view: view, authenticated: authenticated),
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
        key: const ValueKey('restaurant-cart-location'),
        icon: Icons.storefront_outlined,
        label: l10n.checkoutBranch,
        value: branch?.name ?? l10n.checkoutSelectBranch,
        details: [
          if (view.branches.isLoading)
            l10n.checkoutQuoteCalculating
          else if (address.isNotEmpty)
            address,
        ],
        onTap: busy
            ? null
            : () => unawaited(
                choosePickupBranch(view.eligible, view.branches.hasError),
              ),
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
      status = '${l10n.cartDeliveryFee}: ${Uzs.format(quote.deliveryPrice)}';
    } else if (!view.pending) {
      status = quoteError(draft.estimate, l10n);
      error = true;
    } else {
      status = null;
    }
    final address = selected?.formattedAddress.trim() ?? '';
    return _InfoRow(
      key: const ValueKey('restaurant-cart-location'),
      icon: Icons.location_on_outlined,
      label: l10n.checkoutAddress,
      value: selected?.displayTitle(l10n) ?? l10n.checkoutChooseAddressAction,
      details: [if (address.isNotEmpty) address],
      status: status,
      statusIsError: error,
      onTap: busy ? null : () => unawaited(chooseAddress()),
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
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final pickup = view.pickup;
    final cartState = view.cartState;
    final hasPendingKey =
        ref.read(checkoutIdempotencyStoreProvider).pending(checkoutStoreType) !=
        null;

    String label = l10n.cartCheckout;
    String? totalText;
    VoidCallback? onPressed;
    if (!authenticated) {
      onPressed = () async {
        await requireAuthentication(context, ref);
      };
    } else if (busy) {
      onPressed = null;
    } else if (hasPendingKey) {
      onPressed = () => unawaited(submitCheckout(view.branch?.id));
    } else if (view.failure != null) {
      label = l10n.commonRetry;
      onPressed = view.pending ? null : () => unawaited(_refresh());
    } else if (view.pending) {
      onPressed = null;
    } else if (!pickup && (view.selected == null || view.quote == null)) {
      label = l10n.checkoutChooseAddressAction;
      onPressed = () => unawaited(chooseAddress());
    } else if (pickup && view.branch == null) {
      label = l10n.checkoutSelectBranch;
      onPressed = () =>
          unawaited(choosePickupBranch(view.eligible, view.branches.hasError));
    } else if (view.ready) {
      final total = view.total;
      if (total != null) totalText = Uzs.format(total);
      onPressed = () => unawaited(submitCheckout(view.branch?.id));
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
                  deliveryFee: view.quote?.deliveryPrice,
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
                  key: const ValueKey('restaurant-cart-submit'),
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

/// Yetkazib berish / olib ketish: tanlangani to'q yashil fonda oq yozuv,
/// ikkinchisi oq fonda chegara bilan (och pastel ranglar ishlatilmaydi).
class _FulfillmentToggle extends StatelessWidget {
  const _FulfillmentToggle({
    required this.selected,
    required this.onChanged,
    super.key,
  });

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
            key: ValueKey('restaurant-cart-${mode.name}'),
            onPressed: change == null || active ? null : () => change(mode),
            style: FilledButton.styleFrom(
              backgroundColor: active ? colors.primary : colors.surface,
              foregroundColor: active ? colors.onPrimary : colors.onSurface,
              disabledBackgroundColor: active ? colors.primary : colors.surface,
              disabledForegroundColor: active
                  ? colors.onPrimary
                  : colors.onSurfaceVariant,
              side: BorderSide(color: active ? colors.primary : colors.outline),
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
    required this.cart,
    required this.view,
    required this.authenticated,
  });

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
    if (pickup) {
      fee = l10n.checkoutPickupFree;
    } else if (!authenticated || view.selected == null) {
      fee = '—';
    } else if (view.draft.estimating) {
      fee = '…';
    } else {
      fee = quote == null ? '—' : Uzs.format(quote.deliveryPrice);
    }
    final total = authenticated ? view.total : null;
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
        _Row(
          label: l10n.restaurantCartDishes,
          value: Uzs.format(cart.subtotal),
        ),
        _Row(label: l10n.cartDeliveryFee, value: fee),
        const Divider(height: AppSpacing.xl),
        _Row(
          key: const ValueKey('restaurant-cart-total'),
          label: l10n.checkoutTotal,
          value: total == null ? '—' : Uzs.format(total),
          strong: true,
        ),
        if (showMinimum)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              l10n.restaurantMinimumOrder(Uzs.format(minimum)),
              key: const ValueKey('restaurant-cart-minimum'),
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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(label, style: labelStyle.copyWith(height: 1.25)),
          ),
          const SizedBox(width: AppSpacing.md),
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
            Text(
              trailing,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: colors.onSurfaceVariant,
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
    shape: OfiyatBackground.cardShape(AppRadius.md),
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
