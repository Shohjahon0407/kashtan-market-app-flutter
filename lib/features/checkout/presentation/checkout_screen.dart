import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MaxLengthEnforcement;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/formatters/uzs.dart';
import '../../../core/ui/theme/app_colors.dart';
import '../../../core/ui/theme/xozmak_theme.dart';
import '../../../core/ui/widgets/marketplace_background.dart';
import '../../../core/ui/widgets/ornament_loading.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../auth/domain/uzbek_phone.dart';
import '../../cart/data/cart_models.dart';
import '../../cart/domain/cart_controller.dart';
import '../../catalog/presentation/widgets/product_image.dart';
import '../../payments/data/payment_models.dart';
import '../../payments/domain/payment_availability.dart';
import '../data/checkout_models.dart';
import '../domain/addresses_controller.dart';
import '../domain/checkout_controller.dart';
import '../domain/checkout_rules.dart';
import '../domain/order_draft_controller.dart';
import 'address_display.dart';
import 'checkout_blocked_reporter.dart';
import 'checkout_flow.dart';
import 'widgets/checkout_receipt_paper.dart';
import 'widgets/delivery_minimum_progress.dart';
import 'widgets/free_delivery.dart';
import 'widgets/payment_method_selector.dart';

export 'widgets/recipient_sheet.dart';

/// Rasmiylashtirish (2-bosqich, Uzum uslubi): olish usuli (kuryer standart),
/// manzil/filial, oluvchi, yetkazish vaqti, to'lov turi va xulosa — hammasi
/// shu ekranda tanlanadi; savatga faqat bo'sh savat yoki minimal summa uchun
/// qaytiladi.
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({required this.storeType, super.key});
  final StoreType storeType;

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen>
    with
        WidgetsBindingObserver,
        CheckoutFlow<CheckoutScreen>,
        CheckoutBlockedReporter<CheckoutScreen> {
  @override
  StoreType get checkoutStoreType => widget.storeType;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    listenForCreatedOrder();
    final view = watchCheckoutView();
    final addressesAsync = view.addressesAsync;
    final draft = view.draft;
    final checkout = view.checkout;
    final cartState = view.cartState;
    final cart = view.cart;
    final quote = view.quote;
    final storeIds = view.storeIds;
    final pickup = view.pickup;
    final branches = view.branches;
    final eligible = view.eligible;
    final showPickup = view.showPickup;
    final branch = view.branch;
    final selected = view.selected;
    final total = view.total;
    final pending = view.pending;
    final failure = view.failure;

    if (!pending &&
        failure == null &&
        !orderHandoffActive &&
        cartState?.hasPendingMutation != true &&
        cartState?.unconfirmedKeys.isNotEmpty != true) {
      if (cart == null || cart.items.isEmpty) {
        scheduleCartRedirect('cart_empty', 'products');
      } else if (!pickup &&
          quote != null &&
          !cart.meetsDeliveryMinimumIncluding(quote.minimumFee)) {
        scheduleCartRedirect('minimum_not_met', 'recommendations');
      }
    }

    final ready = view.ready;
    final submitting = checkout.isSubmitting || checkoutSubmittingPreflight;
    final paymeSelected = draft.paymentMethod == PaymentMethod.payme;
    final paymentReady =
        !paymeSelected || ref.watch(paymeAvailableProvider(widget.storeType));
    final canResolve =
        ref.read(checkoutIdempotencyStoreProvider).pending(widget.storeType) !=
        null;
    if (cart != null &&
        cart.items.isNotEmpty &&
        !pending &&
        !submitting &&
        failure == null &&
        !orderHandoffActive) {
      final reason = CheckoutRules.blockedReason(
        cart: cart,
        fulfillment: draft.fulfillment,
        estimate: draft.quoteInvalidated ? null : draft.estimate,
      );
      reportCheckoutBlocked(
        widget.storeType,
        ready && !paymentReady
            ? 'payme_unavailable'
            // Eng kam summada savatga qaytariladi — sababni savat yozadi.
            : reason == 'minimum_delivery_order_not_met'
            ? null
            : reason,
      );
    }

    if (widget.storeType == StoreType.shashlik ||
        widget.storeType == StoreType.meat) {
      // Tarmoq xatosi (sekin internetda narx so'rovi kechikdi) — savatga
      // qaytarib yubormaymiz: shu yerda "Qayta urinish" ko'rsatiladi.
      if (!pending &&
          !ready &&
          failure == null &&
          !checkout.isSubmitting &&
          !orderHandoffActive) {
        scheduleCartRedirect(
          OrderDraftNotice.cartNotReady,
          !pickup && selected == null ? 'address' : 'products',
        );
      }
      return _shashlikCheckout(
        l10n,
        cart: cart,
        draft: draft,
        quote: quote,
        pending: pending,
        failure: failure,
        ready: ready,
        selected: selected,
        branch: branch,
        total: total,
      );
    }

    final household = widget.storeType == StoreType.household;
    final page = ScaffoldMessenger(
      key: checkoutMessengerKey,
      child: Scaffold(
        backgroundColor: MarketplaceSurface.canvas,
        appBar: _checkoutAppBar(l10n, cart: cart),
        body:
            (pending && cart == null
                    ? const OrnamentLoading()
                    : ListView(
                        key: const ValueKey('checkout-content'),
                        padding: household
                            ? const EdgeInsets.fromLTRB(6, 10, 6, 24)
                            : const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        children: [
                          if (pending) ...[
                            const LinearProgressIndicator(
                              key: ValueKey('checkout-revalidating'),
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (failure != null ||
                              addressesAsync.hasError ||
                              (pickup && branches.hasError)) ...[
                            _CheckoutPanel(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    failure?.localize(l10n) ??
                                        l10n.errorUnknown,
                                  ),
                                  const SizedBox(height: 8),
                                  TextButton.icon(
                                    key: const ValueKey('checkout-retry'),
                                    onPressed: pending
                                        ? null
                                        : () {
                                            if (pickup &&
                                                storeIds.length == 1) {
                                              ref.invalidate(
                                                storeBranchesProvider(
                                                  storeIds.single,
                                                ),
                                              );
                                            }
                                            unawaited(prepareCheckout());
                                          },
                                    icon: const Icon(Icons.refresh),
                                    label: Text(l10n.commonRetry),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          _ReceiveMethodPanel(
                            fulfillment: draft.fulfillment,
                            pickupAllowed:
                                cart != null &&
                                CheckoutRules.pickupAllowed(cart),
                            pickupVisible: showPickup,
                            deliveryFee:
                                (quote ??
                                        (cart == null
                                            ? null
                                            : draft.deliveryPreviewFor(
                                                cart,
                                                addressesAsync.value ??
                                                    const [],
                                              )))
                                    ?.deliveryPrice,
                            enabled: !checkout.isSubmitting,
                            onChanged: (value) {
                              ref
                                  .read(
                                    orderDraftProvider(
                                      widget.storeType,
                                    ).notifier,
                                  )
                                  .setFulfillment(value);
                              if (value == FulfillmentType.delivery) {
                                unawaited(prepareCheckout());
                              }
                            },
                            location: pickup
                                ? _LocationRow(
                                    key: const ValueKey('checkout-location'),
                                    icon: Icons.storefront_rounded,
                                    caption: l10n.checkoutPickupStoreLabel,
                                    title:
                                        branch?.name ??
                                        l10n.checkoutSelectBranch,
                                    subtitle: branch?.address,
                                    status: branches.isLoading
                                        ? l10n.checkoutQuoteCalculating
                                        : null,
                                  )
                                : _LocationRow(
                                    key: const ValueKey('checkout-location'),
                                    icon: Icons.local_shipping_rounded,
                                    caption: l10n.checkoutDeliveryAddressLabel,
                                    title: _addressLines(
                                      l10n,
                                      selected,
                                      quote,
                                    ).title,
                                    subtitle: _addressLines(
                                      l10n,
                                      selected,
                                      quote,
                                    ).subtitle,
                                    status: draft.estimating
                                        ? l10n.checkoutQuoteCalculating
                                        : null,
                                    error:
                                        selected != null &&
                                            !draft.estimating &&
                                            !pending &&
                                            quote == null
                                        ? quoteError(draft.estimate, l10n)
                                        : null,
                                  ),
                            // Hali tanlanmagan bo'lsa "Boshqasini tanlash"
                            // emas — "Filialni tanlang" / "Manzil tanlash".
                            actionLabel: pickup
                                ? (branch == null
                                      ? l10n.checkoutSelectBranch
                                      : l10n.checkoutChangeOther)
                                : selected != null
                                ? l10n.checkoutChangeOther
                                : l10n.checkoutChooseAddressAction,
                            onAction: checkout.isSubmitting
                                ? null
                                : pickup
                                ? () => choosePickupBranch(
                                    eligible,
                                    branches.hasError,
                                  )
                                : () => unawaited(chooseAddress()),
                            mixedStoreHint:
                                cart != null &&
                                    !CheckoutRules.pickupAllowed(cart)
                                ? l10n.checkoutMixedStorePickup
                                : null,
                          ),
                          const SizedBox(height: 14),
                          _RecipientPanel(
                            name: draft.recipientName ?? profileName(),
                            phone: draft.recipientPhone ?? profilePhone(),
                            onTap: checkout.isSubmitting ? null : editRecipient,
                          ),
                          const SizedBox(height: 14),
                          if (cart != null && cart.items.isNotEmpty) ...[
                            _DeliveryTimePanel(
                              cart: cart,
                              pickup: pickup,
                              onOpen: () => _showReceipt(cart),
                            ),
                            const SizedBox(height: 14),
                          ],
                          _CheckoutPanel(
                            key: const ValueKey('checkout-payment-panel'),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _SectionTitle(text: l10n.checkoutPaymentType),
                                const SizedBox(height: 12),
                                PaymentMethodSelector(
                                  storeType: widget.storeType,
                                  selected: draft.paymentMethod,
                                  fulfillment: draft.fulfillment,
                                  onChanged: submitting
                                      ? null
                                      : (method) => ref
                                            .read(
                                              orderDraftProvider(
                                                widget.storeType,
                                              ).notifier,
                                            )
                                            .setPaymentMethod(method),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          _CheckoutNoteCard(
                            controller: checkoutNoteController,
                            maxLength: CheckoutFlow.noteMaxLength,
                            storeType: widget.storeType,
                            pickup: pickup,
                          ),
                          if (cart != null) ...[
                            const SizedBox(height: 14),
                            _SummaryCard(
                              cart: cart,
                              estimate: quote,
                              fulfillment: draft.fulfillment,
                              total: total,
                            ),
                          ],
                        ],
                      ))
                .withMarketplaceBackground(
                  storeType: widget.storeType,
                  canvasColor: household
                      ? XozmakTheme.canvas
                      : MarketplaceSurface.canvas,
                ),
        bottomNavigationBar: _CheckoutBottomBar(
          minimum: cart == null || pickup
              ? null
              : DeliveryMinimumProgress(
                  cart: cart,
                  deliveryFee: quote?.minimumFee,
                  isConfirmed:
                      !pending &&
                      !checkout.isSubmitting &&
                      failure == null &&
                      cartState?.hasPendingMutation == false &&
                      cartState?.unconfirmedKeys.isEmpty == true,
                  onAddProducts: () => returnToCart('recommendations'),
                ),
          total: total,
          // Yuborishdan oldingi tekshiruv (savat/manzil/narx) ham davom
          // etayotgan bo'lsa tugmada spinner — sekin internetda "qotdi"
          // degan taassurot qolmasin.
          submitting: submitting,
          label: paymeSelected
              ? l10n.checkoutPayWithPayme
              : l10n.checkoutSubmit,
          onSubmit: !submitting && ((ready && paymentReady) || canResolve)
              ? () => submitCheckout(branch?.id)
              : null,
        ),
      ),
    );
    return household ? XozmakTheme.wrap(context, page) : page;
  }

  Widget _shashlikCheckout(
    AppLocalizations l10n, {
    required CartData? cart,
    required OrderDraftState draft,
    required DeliveryEstimate? quote,
    required bool pending,
    required ApiFailure? failure,
    required bool ready,
    required UserAddress? selected,
    required StoreBranch? branch,
    required String? total,
  }) {
    final pickup = draft.fulfillment == FulfillmentType.pickup;
    final checkout = ref.watch(checkoutControllerProvider(widget.storeType));
    final locked = checkout.isSubmitting || checkoutSubmittingPreflight;
    final paymeAvailable = ref.watch(paymeAvailableProvider(widget.storeType));
    final paymeSelected = draft.paymentMethod == PaymentMethod.payme;
    final canResolve =
        ref.read(checkoutIdempotencyStoreProvider).pending(widget.storeType) !=
        null;
    return ScaffoldMessenger(
      key: checkoutMessengerKey,
      child: Scaffold(
        backgroundColor: MarketplaceSurface.canvas,
        appBar: _checkoutAppBar(l10n, cart: cart),
        body: ListView(
          key: ValueKey('${widget.storeType.wire}-checkout-content'),
          padding: const EdgeInsets.all(16),
          children: [
            if (pending) const LinearProgressIndicator(),
            if (failure != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        failure.localize(l10n),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                    TextButton(
                      key: ValueKey('${widget.storeType.wire}-checkout-retry'),
                      onPressed: pending || locked
                          ? null
                          : () {
                              ref
                                  .read(
                                    orderDraftProvider(
                                      widget.storeType,
                                    ).notifier,
                                  )
                                  .invalidatePrepared();
                              unawaited(prepareCheckout());
                            },
                      child: Text(l10n.commonRetry),
                    ),
                  ],
                ),
              ),
            _CheckoutPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SectionTitle(
                    text: pickup ? l10n.checkoutPickup : l10n.checkoutDelivery,
                  ),
                  const SizedBox(height: 12),
                  if (pickup)
                    _LocationRow(
                      icon: Icons.storefront_rounded,
                      caption: l10n.checkoutPickupStoreLabel,
                      title: branch?.name ?? l10n.checkoutSelectBranch,
                      subtitle: branch?.address,
                    )
                  else
                    _LocationRow(
                      icon: Icons.local_shipping_rounded,
                      caption: l10n.checkoutDeliveryAddressLabel,
                      title: _addressLines(l10n, selected, quote).title,
                      subtitle: _addressLines(l10n, selected, quote).subtitle,
                    ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      key: ValueKey(
                        '${widget.storeType.wire}-checkout-edit-address',
                      ),
                      onPressed: locked ? null : () => returnToCart('address'),
                      child: Text(l10n.commonEdit),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (cart != null)
              _CheckoutPanel(
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        l10n.checkoutCartCount(cart.items.length),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        Uzs.formatWithFraction(cart.subtotal),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: locked ? null : () => _showReceipt(cart),
                    ),
                    TextButton(
                      key: ValueKey(
                        '${widget.storeType.wire}-checkout-edit-cart',
                      ),
                      onPressed: locked ? null : () => returnToCart('products'),
                      child: Text(l10n.checkoutEditCart),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            _CheckoutPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SectionTitle(text: l10n.checkoutPaymentType),
                  const SizedBox(height: 12),
                  if (paymeAvailable ||
                      paymeSelected ||
                      ref.watch(paymeStatusProvider(widget.storeType)) !=
                          PaymeAvailability.disabled)
                    PaymentMethodSelector(
                      storeType: widget.storeType,
                      selected: draft.paymentMethod,
                      fulfillment: draft.fulfillment,
                      onChanged: locked
                          ? null
                          : (method) => ref
                                .read(
                                  orderDraftProvider(widget.storeType).notifier,
                                )
                                .setPaymentMethod(method),
                    )
                  else
                    Text(
                      pickup
                          ? l10n.checkoutPayCashStore
                          : l10n.checkoutPayCashCourier,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _RecipientPanel(
              name: draft.recipientName ?? profileName(),
              phone: draft.recipientPhone ?? profilePhone(),
              onTap: locked ? null : editRecipient,
            ),
            const SizedBox(height: 12),
            _CheckoutPanel(
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                maintainState: true,
                title: Text(
                  l10n.checkoutNote,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                subtitle: Text(
                  l10n.checkoutOptional,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                children: [
                  TextField(
                    controller: checkoutNoteController,
                    enabled: !locked,
                    maxLength: CheckoutFlow.noteMaxLength,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: pickup
                          ? l10n.checkoutNotePickupPlaceholder
                          : l10n.checkoutNotePlaceholder,
                    ),
                  ),
                ],
              ),
            ),
            if (cart != null) ...[
              const SizedBox(height: 12),
              _SummaryCard(
                cart: cart,
                estimate: quote,
                fulfillment: draft.fulfillment,
                total: total,
              ),
            ],
          ],
        ).withMarketplaceBackground(storeType: widget.storeType),
        bottomNavigationBar: _CheckoutBottomBar(
          minimum: cart == null || pickup
              ? null
              : DeliveryMinimumProgress(
                  cart: cart,
                  deliveryFee: quote?.minimumFee,
                  isConfirmed:
                      !pending &&
                      !locked &&
                      failure == null &&
                      ref
                              .watch(cartControllerProvider(widget.storeType))
                              .value
                              ?.hasPendingMutation ==
                          false &&
                      ref
                              .watch(cartControllerProvider(widget.storeType))
                              .value
                              ?.unconfirmedKeys
                              .isEmpty ==
                          true,
                  onAddProducts: () => returnToCart('recommendations'),
                ),
          total: total,
          submitting: locked,
          label: paymeSelected
              ? l10n.checkoutPayWithPayme
              : l10n.checkoutSubmit,
          onSubmit:
              !locked &&
                  ((ready && (!paymeSelected || paymeAvailable)) || canResolve)
              ? () => submitCheckout(branch?.id)
              : null,
        ),
      ),
    );
  }

  /// Manzil sarlavhasi ("Uy") va qatori ("Yangibozor · do'kondan 3,9 km").
  /// Nomsiz manzilda joy nomi sarlavhaga chiqadi.
  ({String title, String? subtitle}) _addressLines(
    AppLocalizations l10n,
    UserAddress? selected,
    DeliveryEstimate? quote,
  ) {
    if (selected == null) {
      return (title: l10n.checkoutSelectAddress, subtitle: null);
    }
    final place = selected.placeLabel(ref, l10n).trim();
    final distance = distanceFromStoreLabel(l10n, quote?.distanceKm);
    final named = selected.title.trim();
    final title = named.isNotEmpty
        ? named
        : place.isNotEmpty
        ? place
        : selected.displayTitle(l10n);
    final rest = [if (place.isNotEmpty && place != title) place, ?distance];
    return (title: title, subtitle: rest.isEmpty ? null : rest.join(' · '));
  }

  Future<void> _showReceipt(CartData cart) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: .85,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: AppLocalizations.of(context).commonClose,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ),
              CheckoutReceipt(cart: cart),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _checkoutAppBar(AppLocalizations l10n, {CartData? cart}) {
    final theme = Theme.of(context);
    final titleStyle = theme.textTheme.titleMedium!.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w800,
    );
    final painter =
        TextPainter(
          text: TextSpan(text: l10n.checkoutTitle, style: titleStyle),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(
          maxWidth: (MediaQuery.sizeOf(context).width - 144).clamp(100, 800),
        );
    final height =
        (painter.height +
                (cart == null
                    ? 0
                    : MediaQuery.textScalerOf(context).scale(14)) +
                20)
            .clamp(68.0, 220.0);
    painter.dispose();
    return AppBar(
      backgroundColor: MarketplaceSurface.canvas,
      toolbarHeight: height,
      centerTitle: true,
      leading: IconButton(
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: () => appBack(context),
        icon: const Icon(Icons.arrow_back),
      ),
      title: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.checkoutTitle,
            softWrap: true,
            overflow: TextOverflow.visible,
            textAlign: TextAlign.center,
            style: titleStyle,
          ),
          if (cart != null)
            Text(
              l10n.checkoutCartCount(cart.items.length),
              style: theme.textTheme.bodySmall?.copyWith(
                color: widget.storeType == StoreType.household
                    ? XozmakTheme.primary
                    : AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
      actions: [
        IconButton(
          key: const ValueKey('checkout-help'),
          tooltip: l10n.checkoutHelpTitle,
          icon: const Icon(Icons.help_outline),
          onPressed: () => showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(l10n.checkoutHelpTitle),
              content: Text(l10n.checkoutHelpBody),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l10n.commonClose),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// To'lov usuli — yonma-yon ikkita rangli karta.
///
/// Rang formulasi ilovadagi mavjud uslub: tanlanmaganda yumshoq tint fon,
/// tanlanganda to'liq brend rangi + oq matn va ✓ belgisi.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(
      context,
    ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
  );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.cart,
    required this.estimate,
    required this.fulfillment,
    required this.total,
  });

  final CartData cart;
  final DeliveryEstimate? estimate;
  final FulfillmentType fulfillment;
  final String? total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final pickup = fulfillment == FulfillmentType.pickup;
    final deliveryValue = pickup
        ? l10n.checkoutDeliveryFree
        : estimate?.available == true && estimate?.deliveryPrice != null
        ? ((double.tryParse(estimate!.deliveryPrice!) ?? 0) <= 0
              ? l10n.checkoutDeliveryFree
              : Uzs.formatWithFraction(estimate!.deliveryPrice))
        : '—';
    return _CheckoutPanel(
      key: const ValueKey('checkout-summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(text: l10n.checkoutOrderSummary),
          const SizedBox(height: 12),
          _SummaryRow(
            label: l10n.cartSubtotal,
            value: Uzs.formatWithFraction(cart.originalSubtotal),
          ),
          if (cart.hasDiscount) ...[
            const SizedBox(height: 8),
            _SummaryRow(
              label: l10n.cartDiscount,
              value: '−${Uzs.formatWithFraction(cart.discountTotal)}',
              color: XozmakTheme.active(context)
                  ? XozmakTheme.deal
                  : AppColors.danger,
            ),
          ],
          // Olib ketishda «Yetkazib berish: Bepul» qatori chalg'itardi —
          // yetkazish umuman yo'q (buyurtma sahifasida ham shunday).
          if (!pickup) ...[
            const SizedBox(height: 8),
            _SummaryRow(
              label: l10n.cartDeliveryFee,
              value: estimate?.discounted == true
                  ? Uzs.formatWithFraction(estimate!.originalFee)
                  : deliveryValue,
            ),
            if (estimate?.discounted == true) DeliverySavings(estimate!),
          ],
          const Divider(height: 26),
          _SummaryRow(
            label: l10n.checkoutTotal,
            value: total == null ? '—' : Uzs.formatWithFraction(total),
            prominent: true,
          ),
          const SizedBox(height: 12),
          Text(
            pickup ? l10n.checkoutReviewHintPickup : l10n.checkoutReviewHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.prominent = false,
    this.color,
  });

  final String label;
  final String value;
  final bool prominent;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            fontSize: prominent ? 18 : 14,
            fontWeight: prominent ? FontWeight.w900 : FontWeight.w400,
          ),
        ),
      ),
      const SizedBox(width: 12),
      Flexible(
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: prominent ? 18 : 14,
              color: color ?? (prominent ? XozmakTheme.accent(context) : null),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    ],
  );
}

/// Read-only order contents: use server line subtotals (including chosen
/// variants/addons), not product.price * quantity.
class CheckoutReceipt extends StatelessWidget {
  const CheckoutReceipt({required this.cart, super.key});
  final CartData cart;

  String _quantity(AppLocalizations l10n, CartItem item) {
    final variant = item.variant;
    final variantUnit = variant?.unitCode.trim().isNotEmpty == true
        ? variant!.unitCode
        : variant?.unit;
    final code =
        (variantUnit?.trim().isNotEmpty == true
                ? variantUnit!
                : item.product.unitCode.trim().isNotEmpty
                ? item.product.unitCode
                : item.product.unit)
            .trim()
            .toLowerCase();
    if (code == 'kg') return l10n.shashlikKilogramQuantity(item.quantity);
    if (code == 'dona') return l10n.shashlikPieceQuantity(item.quantity);
    final display = variant?.unit.trim().isNotEmpty == true
        ? variant!.unit
        : item.product.unit;
    return display.trim().isEmpty
        ? l10n.cartItemsCount(item.quantity)
        : '${item.quantity} ${display.trim()}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return CheckoutReceiptPaper(
      key: const ValueKey('checkout-receipt'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.receipt_long_outlined,
                color: theme.colorScheme.onSurfaceVariant,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(child: _SectionTitle(text: l10n.checkoutReceiptTitle)),
            ],
          ),
          for (final item in cart.items) ...[
            const ReceiptDashedDivider(),
            Row(
              key: ValueKey('checkout-receipt-item-${item.id}'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox.square(
                    dimension: 52,
                    child: ExcludeSemantics(
                      child: ProductImageView(
                        key: ValueKey('checkout-receipt-image-${item.id}'),
                        imageUrl: item.product.imageUrl,
                        iconSize: 24,
                        memCacheWidth: 160,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.product.name,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.35,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (item.variant?.name.trim().isNotEmpty == true)
                        Text(
                          item.variant!.name,
                          style: theme.textTheme.bodySmall,
                        ),
                      for (final addon in item.selectedAddons.where(
                        (addon) => addon.name.trim().isNotEmpty,
                      ))
                        Text(
                          '+ ${addon.name}',
                          style: theme.textTheme.bodySmall,
                        ),
                      if (item.note.trim().isNotEmpty)
                        Text(
                          item.note.trim(),
                          style: theme.textTheme.bodySmall,
                        ),
                      const SizedBox(height: 8),
                      _ReceiptQuantityPrice(
                        quantity: _quantity(l10n, item),
                        price: Uzs.formatWithFraction(item.subtotal),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          const ReceiptDashedDivider(),
          _ReceiptQuantityPrice(
            quantity: l10n.cartSubtotal,
            price: Uzs.formatWithFraction(cart.subtotal),
            emphasized: true,
          ),
        ],
      ),
    );
  }
}

class _ReceiptQuantityPrice extends StatelessWidget {
  const _ReceiptQuantityPrice({
    required this.quantity,
    required this.price,
    this.emphasized = false,
  });
  final String quantity;
  final String price;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quantityStyle = emphasized
        ? theme.textTheme.bodyMedium!.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          )
        : theme.textTheme.bodySmall!;
    final priceStyle = theme.textTheme.bodyMedium!.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w800,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        double width(String text, TextStyle style) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final result = painter.width;
          painter.dispose();
          return result;
        }

        final quantityText = Text(quantity, style: quantityStyle);
        final priceText = Text(
          price,
          textAlign: TextAlign.end,
          style: priceStyle,
        );
        if (width(quantity, quantityStyle) + width(price, priceStyle) + 12 >
            constraints.maxWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [quantityText, const SizedBox(height: 4), priceText],
          );
        }
        return Row(
          children: [
            Expanded(child: quantityText),
            const SizedBox(width: 12),
            priceText,
          ],
        );
      },
    );
  }
}

class _CheckoutPanel extends StatelessWidget {
  const _CheckoutPanel({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(
        XozmakTheme.active(context) ? 22 : 12,
      ),
      border: XozmakTheme.active(context)
          ? null
          : Border.all(
              color: Theme.of(
                context,
              ).colorScheme.outlineVariant.withValues(alpha: .6),
            ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x040B1B32),
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class _PanelHeading extends StatelessWidget {
  const _PanelHeading({required this.title, required this.caption});
  final String title;
  final String caption;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(flex: 3, child: _SectionTitle(text: title)),
      const SizedBox(width: 10),
      // Align — matn o'ng chetga yopishsin (Flexible bo'sh joyni o'rtada
      // qoldirmasin).
      Flexible(
        flex: 2,
        child: Align(
          alignment: AlignmentDirectional.topEnd,
          child: Text(
            caption,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    ],
  );
}

class _CheckoutNoteCard extends StatelessWidget {
  const _CheckoutNoteCard({
    required this.controller,
    required this.maxLength,
    required this.storeType,
    this.pickup = false,
  });
  final TextEditingController controller;
  final int maxLength;
  final StoreType storeType;

  /// Olib ketishda eshik/kuryer haqidagi tayyor izohlar ma'nosiz edi
  /// («Eshik qo'ng'irog'ini chalmang» do'kondan olishda).
  final bool pickup;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final food =
        storeType == StoreType.restaurant || storeType == StoreType.shashlik;
    final suggestions = pickup
        ? [l10n.checkoutNoteCallWhenReady, if (food) l10n.checkoutNoteNoOnion]
        : [
            l10n.checkoutNoteNoBell,
            if (food) l10n.checkoutNoteNoOnion else l10n.checkoutNoteCall,
          ];
    return _CheckoutPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PanelHeading(
            title: l10n.checkoutNote,
            caption: l10n.checkoutOptional,
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('checkout-note'),
            controller: controller,
            minLines: 2,
            maxLines: 4,
            maxLength: maxLength,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            decoration: InputDecoration(
              hintText: pickup
                  ? l10n.checkoutNotePickupPlaceholder
                  : l10n.checkoutNotePlaceholder,
              filled: true,
              fillColor: Theme.of(context).scaffoldBackgroundColor,
              contentPadding: const EdgeInsets.all(12),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) => Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final suggestion in suggestions)
                  Builder(
                    builder: (context) {
                      final parts = value.text
                          .split(';')
                          .map((s) => s.trim())
                          .where((s) => s.isNotEmpty)
                          .toList();
                      final selected = parts.contains(suggestion);
                      final next = selected
                          ? parts.where((s) => s != suggestion).join('; ')
                          : [...parts, suggestion].join('; ');
                      return FilterChip(
                        label: Text(
                          suggestion,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        selected: selected,
                        onSelected: next.characters.length > maxLength
                            ? null
                            : (_) {
                                controller.value = TextEditingValue(
                                  text: next,
                                  selection: TextSelection.collapsed(
                                    offset: next.length,
                                  ),
                                );
                              },
                        visualDensity: VisualDensity.compact,
                        backgroundColor: Theme.of(
                          context,
                        ).scaffoldBackgroundColor,
                        selectedColor: Colors.white,
                        checkmarkColor: XozmakTheme.accent(context),
                        side: BorderSide(
                          color: selected
                              ? XozmakTheme.accent(context)
                              : Theme.of(context).colorScheme.outlineVariant,
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Olish usuli": Kuryer | Olib ketish + tanlangan manzil/filial va
/// "Boshqasini tanlash".
class _ReceiveMethodPanel extends StatelessWidget {
  const _ReceiveMethodPanel({
    required this.fulfillment,
    required this.pickupAllowed,
    required this.pickupVisible,
    required this.deliveryFee,
    required this.enabled,
    required this.onChanged,
    required this.location,
    required this.actionLabel,
    required this.onAction,
    this.mixedStoreHint,
  });

  final FulfillmentType fulfillment;
  final bool pickupAllowed;

  /// False when the store has no pickup branch: only courier is offered.
  final bool pickupVisible;
  final String? deliveryFee;
  final bool enabled;
  final ValueChanged<FulfillmentType> onChanged;
  final Widget location;
  final String actionLabel;
  final VoidCallback? onAction;
  final String? mixedStoreHint;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    Widget segment(String title, String caption, FulfillmentType value) =>
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: fulfillment == value
                    ? Colors.white
                    : theme.colorScheme.onSurface,
              ),
            ),
            Text(
              caption,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: fulfillment == value
                    ? Colors.white
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        );
    final fee = deliveryFee;
    final feeText = fee == null
        ? l10n.checkoutChooseAddressHint
        : (double.tryParse(fee) ?? 0) <= 0
        ? l10n.checkoutPickupFree
        : Uzs.formatWithFraction(fee);
    return _CheckoutPanel(
      key: const ValueKey('checkout-address-panel'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionTitle(text: l10n.checkoutReceiveMethod),
          const SizedBox(height: 12),
          SegmentedButton<FulfillmentType>(
            key: const ValueKey('checkout-fulfillment'),
            showSelectedIcon: true,
            selectedIcon: const Icon(Icons.check_circle_rounded, size: 18),
            expandedInsets: EdgeInsets.zero,
            segments: [
              ButtonSegment(
                value: FulfillmentType.delivery,
                label: segment(
                  l10n.checkoutCourier,
                  feeText,
                  FulfillmentType.delivery,
                ),
              ),
              if (pickupVisible)
                ButtonSegment(
                  value: FulfillmentType.pickup,
                  enabled: pickupAllowed,
                  label: segment(
                    l10n.checkoutPickup,
                    l10n.checkoutPickupFree,
                    FulfillmentType.pickup,
                  ),
                ),
            ],
            selected: {fulfillment},
            onSelectionChanged: enabled
                ? (values) => onChanged(values.single)
                : null,
            style:
                SegmentedButton.styleFrom(
                  backgroundColor: theme.colorScheme.surface,
                  selectedBackgroundColor: XozmakTheme.accent(context),
                  selectedForegroundColor: Colors.white,
                  foregroundColor: theme.colorScheme.onSurface,
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 10,
                  ),
                ).copyWith(
                  // Loading must not erase which method was selected.
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? XozmakTheme.accent(context)
                        : theme.colorScheme.surface,
                  ),
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? Colors.white
                        : theme.colorScheme.onSurface,
                  ),
                ),
          ),
          if (mixedStoreHint != null) ...[
            const SizedBox(height: 8),
            Text(mixedStoreHint!, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: 16),
          location,
          const SizedBox(height: 12),
          OutlinedButton(
            key: const ValueKey('checkout-change-location'),
            onPressed: onAction,
            style: OutlinedButton.styleFrom(
              foregroundColor: XozmakTheme.accent(context),
              backgroundColor: XozmakTheme.active(context)
                  ? XozmakTheme.soft
                  : theme.colorScheme.surface,
              side: XozmakTheme.active(context)
                  ? BorderSide.none
                  : const BorderSide(color: AppColors.primary),
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

class _LocationRow extends StatelessWidget {
  const _LocationRow({
    required this.icon,
    required this.caption,
    required this.title,
    this.subtitle,
    this.status,
    this.error,
    super.key,
  });

  final IconData icon;
  final String caption;
  final String title;
  final String? subtitle;
  final String? status;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _RoundIcon(icon: icon),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                caption,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                key: const ValueKey('checkout-location-summary'),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle?.trim().isNotEmpty == true)
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              if (status != null) ...[
                const SizedBox(height: 6),
                Text(status!, style: theme.textTheme.bodySmall),
              ],
              if (error != null) ...[
                const SizedBox(height: 6),
                Text(
                  error!,
                  key: const ValueKey('checkout-location-error'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      color: XozmakTheme.active(context)
          ? XozmakTheme.soft
          : XozmakTheme.accent(context),
      borderRadius: BorderRadius.circular(
        XozmakTheme.active(context) ? 22 : 10,
      ),
    ),
    child: Icon(
      icon,
      color: XozmakTheme.active(context) ? XozmakTheme.ink : Colors.white,
      size: 22,
    ),
  );
}

class _RecipientPanel extends StatelessWidget {
  const _RecipientPanel({
    required this.name,
    required this.phone,
    required this.onTap,
  });

  final String name;
  final String phone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final formatted = UzbekPhone.isNormalized(phone)
        ? UzbekPhone.formatFull(phone)
        : phone;
    return _CheckoutPanel(
      key: const ValueKey('checkout-recipient'),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Row(
          children: [
            const _RoundIcon(icon: Icons.person_rounded),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.checkoutRecipient,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (name.trim().isNotEmpty)
                    Text(
                      name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  Text(formatted, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}

/// Yetkazish vaqti + mahsulot rasmchalari (bosilsa to'liq chek).
class _DeliveryTimePanel extends StatelessWidget {
  const _DeliveryTimePanel({
    required this.cart,
    required this.pickup,
    required this.onOpen,
  });

  final CartData cart;
  final bool pickup;
  final VoidCallback onOpen;

  static const _maxThumbs = 6;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final items = cart.items;
    final extra = items.length - _maxThumbs;
    return _CheckoutPanel(
      key: const ValueKey('checkout-delivery-time'),
      child: InkWell(
        key: const ValueKey('checkout-open-receipt'),
        borderRadius: BorderRadius.circular(14),
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: _SectionTitle(
                    text: pickup
                        ? l10n.checkoutPickupReadyHint
                        : l10n.deliveryEstimateTitle,
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
            if (!pickup) ...[
              const SizedBox(height: 4),
              Text(
                l10n.deliveryEstimateAvailabilityHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in items.take(_maxThumbs))
                  ClipRRect(
                    key: ValueKey('checkout-thumb-${item.id}'),
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox.square(
                      dimension: 64,
                      child: ExcludeSemantics(
                        child: ProductImageView(
                          imageUrl: item.product.imageUrl,
                          iconSize: 24,
                          memCacheWidth: 192,
                        ),
                      ),
                    ),
                  ),
                if (extra > 0)
                  Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.lightSunken,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '+$extra',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            // Panel bosilsa nima bo'lishi ko'rinib tursin.
            Text(
              l10n.checkoutReceiptOpen,
              style: theme.textTheme.labelLarge?.copyWith(
                color: XozmakTheme.accent(context),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckoutBottomBar extends StatelessWidget {
  const _CheckoutBottomBar({
    required this.total,
    required this.submitting,
    required this.label,
    required this.onSubmit,
    this.minimum,
  });

  final String? total;
  final bool submitting;
  final String label;
  final VoidCallback? onSubmit;
  final Widget? minimum;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: .5),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?minimum,
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.checkoutTotal,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        total == null ? '—' : Uzs.formatWithFraction(total),
                        key: const ValueKey('checkout-submit-total'),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: XozmakTheme.accent(context),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FilledButton(
                key: const ValueKey('checkout-submit'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 56),
                  backgroundColor: XozmakTheme.active(context)
                      ? XozmakTheme.primary
                      : null,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      XozmakTheme.active(context) ? 15 : 10,
                    ),
                  ),
                ),
                onPressed: onSubmit,
                child: submitting
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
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
