import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/routing/auth_gate.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/route_visibility.dart';
import '../../../core/routing/routes.dart';
import '../../../core/routing/store_navigation.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/formatters/uzs.dart';
import '../../../core/ui/lifecycle/background_resume.dart';
import '../../../core/ui/theme/app_buttons.dart';
import '../../../core/ui/theme/app_colors.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../core/ui/theme/xozmak_theme.dart';
import '../../../core/ui/widgets/marketplace_background.dart';
import '../../../core/ui/widgets/ornament_loading.dart';
import '../../../core/ui/widgets/smooth_press.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../auth/domain/auth_controller.dart';
import '../../catalog/data/product_models.dart';
import '../../catalog/domain/catalog_controller.dart';
import '../../catalog/presentation/widgets/meat_product_image.dart';
import '../../catalog/presentation/widgets/product_card.dart';
import '../../catalog/presentation/widgets/product_image.dart';
import '../../catalog/presentation/widgets/shashlik_catalog.dart';
import '../../checkout/data/checkout_models.dart';
import '../../checkout/domain/addresses_controller.dart';
import '../../checkout/domain/checkout_rules.dart';
import '../../checkout/domain/order_draft_controller.dart';
import '../../checkout/presentation/address_display.dart';
import '../../checkout/presentation/checkout_blocked_reporter.dart';
import '../../checkout/presentation/delivery_address_navigation.dart';
import '../../checkout/presentation/delivery_estimate_message.dart';
import '../../checkout/presentation/widgets/delivery_minimum_progress.dart';
import '../../checkout/presentation/widgets/free_delivery.dart';
import '../../favorites/domain/favorites_controller.dart';
import '../../home/data/home_models.dart';
import '../../home/domain/home_controller.dart';
import '../../home/presentation/home_palette.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../data/cart_models.dart';
import '../domain/cart_controller.dart';
import '../domain/cart_recommendations_provider.dart';
import '../domain/main_cart_overview_provider.dart';
import 'single_page_cart.dart';
import 'widgets/cart_recommendations.dart';
import 'widgets/empty_cart_view.dart';
import 'widgets/meat_weight.dart';

part 'widgets/shashlik_cart_flow.dart';

class MainCartScreen extends ConsumerWidget {
  const MainCartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final stores = _orderedStores(
      ref.watch(homeControllerProvider).value,
      l10n,
    );
    final overview = ref.watch(mainCartOverviewProvider);
    final allEmpty = overview.isSettled && !overview.hasAnyItem;
    final visibleStores = [
      for (final store in stores)
        if (overview.carts[store.type]?.value?.cart.items.isNotEmpty ?? true)
          store,
    ];
    return Scaffold(
      backgroundColor: MarketplaceSurface.canvas,
      appBar: AppBar(
        backgroundColor: MarketplaceSurface.canvas,
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => appBack(context),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Text(l10n.cartTitle),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            ref.read(homeControllerProvider.notifier).refresh(),
            for (final type in StoreType.values)
              ref.read(cartControllerProvider(type).notifier).refresh(),
          ]);
        },
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              key: const PageStorageKey('main-cart'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                // Hamma savat bo'sh: beshta "savat bo'sh" kartasi o'rniga
                // bitta aniq bo'sh holat. Aks holda faqat mahsulotli
                // do'konlar ko'rsatiladi.
                if (allEmpty)
                  EmptyCartView(
                    onBrowse: () {
                      AppBackCoordinator.of(GoRouter.of(context)).clear();
                      context.go(Routes.home);
                    },
                  )
                else ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: HomePalette.sage,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.local_shipping_outlined,
                          color: HomePalette.deepGreen,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.cartMainSubtitle,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: HomePalette.deepGreen,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (final store in visibleStores) ...[
                    _StoreCartOverview(
                      key: ValueKey('main-cart-section-${store.type.wire}'),
                      store: store,
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ],
            ),
          ),
        ),
      ).withMarketplaceBackground(),
    );
  }
}

class _StoreCartOverview extends ConsumerWidget {
  const _StoreCartOverview({required this.store, super.key});
  final _CartStore store;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartControllerProvider(store.type));
    final data = cart.value?.cart;
    final l10n = AppLocalizations.of(context);
    void open() {
      ref
          .read(interactionTrackerProvider)
          .recordTap('cart_store', storeType: store.type);
      unawaited(context.push<void>(Routes.storeCart(store.type.wire)));
    }

    return Material(
      color: Colors.white,
      elevation: 2,
      shadowColor: MarketplaceSurface.shadow,
      surfaceTintColor: Colors.transparent,
      shape: HomePalette.cardShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('open-store-cart-${store.type.wire}'),
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  // Bosh sahifadagidek do'kon rasmi (avval hamma do'konda bir xil
                  // umumiy ikonka edi).
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      'assets/stores/${store.type.wire}.webp',
                      width: 52,
                      height: 52,
                      fit: BoxFit.cover,
                      cacheWidth: (52 * MediaQuery.devicePixelRatioOf(context))
                          .round(),
                      errorBuilder: (_, _, _) => Container(
                        width: 52,
                        height: 52,
                        color: AppColors.lightSunken,
                        child: const Icon(Icons.storefront_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          store.label,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 5),
                        if (data != null)
                          Text(
                            data.items.isEmpty
                                ? l10n.cartEmptyStore
                                : store.type == StoreType.meat
                                ? meatCartSummary(l10n, data)
                                : store.type == StoreType.shashlik
                                ? shashlikCartSummary(l10n, data)
                                : l10n.cartItemsCount(data.totalQuantity),
                            style: Theme.of(context).textTheme.bodySmall,
                          )
                        else if (cart.hasError)
                          TextButton(
                            onPressed: () => ref
                                .read(
                                  cartControllerProvider(store.type).notifier,
                                )
                                .refresh(),
                            child: Text(l10n.commonRetry),
                          )
                        else
                          const OrnamentLoading(compact: true),
                        if (data != null && data.items.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: [
                              for (final line in data.items.take(3))
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: SizedBox.square(
                                    dimension: 36,
                                    child: ProductImageView(
                                      imageUrl: line.product.imageUrl,
                                      memCacheWidth: 108,
                                      iconSize: 18,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            Uzs.formatWithFraction(data.subtotal),
                            style: const TextStyle(
                              color: HomePalette.deepGreen,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              // Matn ustunida emas, karta bo'ylab: katta harfda ruscha yozuv
              // tor ustunda so'z o'rtasidan bo'linardi.
              if (data != null && data.items.isNotEmpty) ...[
                const SizedBox(height: 12),
                FilledButton(
                  key: ValueKey('main-cart-order-${store.type.wire}'),
                  onPressed: open,
                  child: Text(l10n.cartCheckout, textAlign: TextAlign.center),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class CartScreen extends StatelessWidget {
  const CartScreen({required this.storeType, this.initialFocus, super.key});
  final StoreType storeType;
  final String? initialFocus;
  @override
  Widget build(BuildContext context) {
    final meat = storeType == StoreType.meat;
    if (!meat && storeType != StoreType.shashlik) {
      return _PreparedCart(storeType: storeType, initialFocus: initialFocus);
    }
    final l = AppLocalizations.of(context);
    return SinglePageCart(
      storeType: storeType,
      initialFocus: initialFocus,
      heading: l.navProducts,
      countLabel: (cart) =>
          meat ? meatCartSummary(l, cart) : shashlikCartSummary(l, cart),
      lineBuilder: (item, enabled) => AbsorbPointer(
        absorbing: !enabled,
        child: _CartItemRow(item: item, storeType: storeType),
      ),
      itemsFooter: meat ? (cart) => MeatWeightMeter(cart: cart) : null,
      suggestionsBuilder: meat
          ? null
          : (cart) => _CharcoalSuggestion(cart: cart),
    );
  }
}

class _CharcoalSuggestion extends ConsumerWidget {
  const _CharcoalSuggestion({required this.cart});
  final CartData cart;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!cart.items.any((i) => i.isOrderable && isShashlikKebab(i.product)) ||
        cart.items.any((i) => isShashlikCharcoal(i.product))) {
      return const SizedBox.shrink();
    }
    final products = ref.watch(
      catalogControllerProvider(
        StoreType.shashlik,
      ).select((s) => s.value?.items),
    );
    if (products == null) return const SizedBox.shrink();
    final available = ShashlikCatalogGroups.fromProducts(
      products,
    ).charcoal.where(canOrderShashlik).toList();
    if (available.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('shashlik-coal-offer'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.local_fire_department_rounded, color: colors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l.shashlikCharcoalNudgeTitle,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final p in available)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: TextButton.icon(
                      key: ValueKey('shashlik-coal-${p.id}'),
                      onPressed: () => chooseShashlik(context, p),
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.white,
                        minimumSize: const Size(48, 44),
                      ),
                      icon: const Icon(Icons.add_rounded),
                      label: Text(
                        '${p.name} · ${Uzs.formatWithFraction(p.price)} / ${shashlikUnitLabel(l, shashlikUnit(p))}',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Store-local preparation: fulfillment, address, products and recommendations.
/// Only a ready, confirmed cart may continue to the final checkout.
class _PreparedCart extends ConsumerStatefulWidget {
  const _PreparedCart({required this.storeType, this.initialFocus});
  final StoreType storeType;
  final String? initialFocus;

  @override
  ConsumerState<_PreparedCart> createState() => _PreparedCartState();
}

class _PreparedCartState extends ConsumerState<_PreparedCart>
    with WidgetsBindingObserver {
  final _backgroundResume = BackgroundResume();
  final _scroll = ScrollController();
  final _productsKey = GlobalKey();
  final _recommendationsKey = GlobalKey();
  bool _working = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Rasmiylashtirishga o'tganda manzil va narx tayyor tursin.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !ref.read(authControllerProvider).isAuthenticated) return;
      final draft = ref.read(orderDraftProvider(widget.storeType));
      if (draft.selection == null &&
          draft.fulfillment == FulfillmentType.delivery) {
        unawaited(
          ref
              .read(orderDraftProvider(widget.storeType).notifier)
              .prepare(useSavedAddress: true),
        );
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Tizim oynalaridan (ruxsat, GPS) keyin emas — faqat fondan qaytganda.
    if (_backgroundResume.shouldRefresh(state) &&
        mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      unawaited(_refresh());
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(cartRecommendationsProvider(widget.storeType));
    if (ref.read(authControllerProvider).isAuthenticated) {
      await ref
          .read(orderDraftProvider(widget.storeType).notifier)
          .prepare(useSavedAddress: true);
    } else {
      await ref
          .read(cartControllerProvider(widget.storeType).notifier)
          .refresh();
    }
  }

  /// "Rasmiylashtirish": login → manzil/narx tayyorlash → checkout.
  Future<void> _continue() async {
    if (_working) return;
    if (!await requireAuthentication(context, ref, reason: 'order') ||
        !mounted) {
      return;
    }
    setState(() => _working = true);
    try {
      // Savat ochilganda (yoki manzil tanlanganda) hozirgina tekshirilgan
      // bo'lsa va hech narsa o'zgarmagan bo'lsa — tarmoqsiz davom etadi.
      final prepared = await ref
          .read(orderDraftProvider(widget.storeType).notifier)
          .prepare(
            useSavedAddress: true,
            maxAge: OrderDraftController.preparedReuseWindow,
          );
      if (!prepared || !mounted || !isRouteStackCurrent(context)) return;
      final latest = ref.read(cartControllerProvider(widget.storeType)).value;
      if (latest == null || !_canContinue(latest)) return;
      {
        final draft = ref.read(orderDraftProvider(widget.storeType));
        final addresses =
            ref.read(addressesControllerProvider).value ??
            const <UserAddress>[];
        final ids = CheckoutRules.physicalStoreIds(latest.cart);
        final branches =
            draft.fulfillment == FulfillmentType.pickup && ids.length == 1
            ? ref.read(storeBranchesProvider(ids.single)).value ??
                  const <StoreBranch>[]
            : const <StoreBranch>[];
        if (!CheckoutRules.canSubmit(
          fulfillmentType: draft.fulfillment,
          addressId: draft.addressId,
          estimate: draft.quoteFor(latest.cart, addresses),
          isEstimating: draft.estimating,
          pickupBranchId:
              branches.any(
                (b) =>
                    b.id == draft.pickupBranchId &&
                    b.isActive &&
                    b.isPickupAvailable,
              )
              ? draft.pickupBranchId
              : null,
          pickupAllowed: CheckoutRules.pickupAllowed(latest.cart),
          cart: latest.cart,
        )) {
          return;
        }
      }
      // Push future kutilmaydi: checkout savatga go(...) bilan qaytishi mumkin.
      unawaited(context.push<void>(Routes.checkout(widget.storeType.wire)));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  bool _canContinue(CartState cart) =>
      cart.cart.items.isNotEmpty &&
      cart.cart.isOrderable &&
      !cart.hasPendingMutation &&
      cart.unconfirmedKeys.isEmpty &&
      cart.mutationFailure == null;

  void _focus(String focus) {
    final key = focus == 'recommendations' ? _recommendationsKey : _productsKey;
    final target = key.currentContext;
    if (target != null) {
      unawaited(
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 280),
          alignment: .05,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final flow = _ShashlikCartFlow(
      storeType: widget.storeType,
      scroll: _scroll,
      productsKey: _productsKey,
      recommendationsKey: _recommendationsKey,
      working: _working,
      onRefresh: _refresh,
      onContinue: _continue,
      onFocus: _focus,
      initialFocus: widget.initialFocus,
    );
    return widget.storeType == StoreType.household &&
            !XozmakTheme.active(context)
        ? XozmakTheme.wrap(context, flow)
        : flow;
  }
}

class _CartCard extends StatelessWidget {
  const _CartCard({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    elevation: XozmakTheme.active(context) ? 0 : MarketplaceSurface.elevation,
    shadowColor: MarketplaceSurface.shadow,
    shape: XozmakTheme.active(context)
        ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(21))
        : MarketplaceSurface.cardShape(),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.onClose});

  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('cart-flow-notice'),
    padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
    decoration: BoxDecoration(
      color: AppColors.warningSoft,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Expanded(child: Text(text)),
        IconButton(
          tooltip: AppLocalizations.of(context).commonClose,
          onPressed: onClose,
          icon: const Icon(Icons.close, size: 18),
        ),
      ],
    ),
  );
}

/// Checkout does not provide an ETA yet; never promise a same-day delivery.
class _CartItemRow extends ConsumerWidget {
  const _CartItemRow({required this.item, required this.storeType});

  final CartItem item;
  final StoreType storeType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    // Qator o'z [item]'ini ota'dan oladi — butun savatni kuzatish har bir
    // o'zgarishda HAMMA qatorlarni qayta qurardi.
    final controller = ref.read(cartControllerProvider(storeType).notifier);
    final meat = storeType == StoreType.meat;
    final unit = meat
        ? MeatUnit.of(
            item.product,
            item.variant,
          ).label(l10n, item.product, item.variant)
        : storeType == StoreType.shashlik
        ? shashlikUnitLabel(l10n, shashlikUnit(item.product, item.variant))
        : null;
    final quantityText = unit == null ? null : '${item.quantity} $unit'.trim();
    final needsAddonNames = item.selectedAddons.any(
      (addon) => addon.name.isEmpty,
    );
    final detail = needsAddonNames
        ? ref.watch(productDetailProvider(item.product.id)).value
        : null;
    final addonNames = [
      for (final selected in item.selectedAddons)
        if (selected.name.isNotEmpty)
          selected.name
        else
          for (final group in detail?.addonGroups ?? const <AddonGroup>[])
            for (final option in group.options)
              if (option.id == selected.id) option.name,
    ];
    final configuration = [
      if (item.variant != null) item.variant!.name,
      ...addonNames,
      if (item.note.trim().isNotEmpty) item.note.trim(),
    ].join(' · ');
    final isFavorite = ref.watch(
      favoritesControllerProvider.select(
        (value) => value.value?.contains(item.product.id) == true,
      ),
    );
    final favoriteBusy = ref.watch(
      favoritesControllerProvider.select(
        (value) => value.value?.busyProductIds.isNotEmpty ?? false,
      ),
    );
    final original = item.originalSubtotal;
    void open() => openStoreProduct(context, storeType, item.product.id);
    // Faqat "+" holati kuzatiladi (999 / ombor qoldig'i / go'sht og'irligi):
    // boshqa qator o'zgarsa ham shu qator faqat chegara o'zgarganda quriladi.
    final canIncrease = ref.watch(
      cartControllerProvider(storeType).select((async) {
        final cart = async.value?.cart;
        if (cart == null) return true;
        final line =
            cart.items
                .where(
                  (i) => i.configurationIdentity == item.configurationIdentity,
                )
                .firstOrNull ??
            item;
        return cart.canIncrease(
          line.product,
          variant: line.variant,
          line: line,
        );
      }),
    );
    final stockLeft = item.product.stockLeft;
    // Qoldiqdan oshib qolgan qator o'chirilmaydi — mijoz miqdorni
    // kamaytirib to'g'rilay oladi ("+" esa o'chiq).
    final reducible =
        item.unavailableReasonCode == 'stock_unavailable' &&
        (stockLeft ?? 0) > 0;

    final stepper = !item.isOrderable && !reducible
        ? TextButton.icon(
            key: ValueKey('remove-unavailable-${item.id}'),
            onPressed: () => controller.remove(item),
            icon: const Icon(Icons.delete_outline),
            label: Text(l10n.commonDelete),
          )
        : CartQuantityStepper(
            quantity: item.quantity,
            quantityText: quantityText,
            onDecrement: () => controller.decrement(item),
            onIncrement: canIncrease && item.isOrderable
                ? () => controller.increment(item)
                : null,
            semanticLabel: quantityText ?? l10n.cartItemsCount(item.quantity),
            onEdit: storeType == StoreType.shashlik
                ? () => showShashlikCartQuantityEditor(context, item)
                : storeType == StoreType.meat
                ? () => showMeatQuantityEditor(
                    context,
                    item.product,
                    exactItem: item,
                  )
                : null,
          );

    final household = storeType == StoreType.household;
    final photo = InkWell(
      onTap: open,
      borderRadius: BorderRadius.circular(14),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: household ? 96 : 88,
          height: household ? 96 : 104,
          child: meat
              ? MeatProductImage(product: item.product)
              : ProductImageView(
                  imageUrl: item.product.imageUrl,
                  memCacheWidth: 300,
                  fit: household ? BoxFit.contain : BoxFit.cover,
                ),
        ),
      ),
    );
    final action = IconButton(
      key: ValueKey('cart-item-favorite-${item.id}'),
      tooltip: storeType == StoreType.shashlik || storeType == StoreType.meat
          ? l10n.commonDelete
          : l10n.favoritesTitle,
      visualDensity: household ? VisualDensity.standard : VisualDensity.compact,
      style: household
          ? IconButton.styleFrom(
              backgroundColor: XozmakTheme.canvas,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            )
          : null,
      onPressed: storeType == StoreType.shashlik || storeType == StoreType.meat
          ? () => controller.remove(item)
          : favoriteBusy
          ? null
          : () async {
              if (!await requireAuthentication(
                context,
                ref,
                reason: 'favorites',
              )) {
                return;
              }
              if (!context.mounted) return;
              await ref
                  .read(favoritesControllerProvider.notifier)
                  .toggle(item.product);
            },
      icon: Icon(
        storeType == StoreType.shashlik || storeType == StoreType.meat
            ? Icons.delete_outline
            : isFavorite
            ? Icons.favorite
            : Icons.favorite_border,
        color: isFavorite
            ? theme.colorScheme.error
            : theme.colorScheme.onSurfaceVariant,
      ),
    );
    final name = Text(
      item.product.name,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodyLarge?.copyWith(
        fontWeight: household ? FontWeight.w500 : FontWeight.w600,
      ),
    );
    final description = InkWell(
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!household) ...[name, const SizedBox(height: 4)],
          // The server line total includes quantity, variants and extras.
          Text(
            item.subtotal.isEmpty ? '—' : Uzs.formatWithFraction(item.subtotal),
            key: ValueKey('cart-item-price-${item.id}'),
            style:
                (household
                        ? theme.textTheme.titleLarge
                        : theme.textTheme.titleMedium)
                    ?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: household
                          ? (original == null
                                ? AppColors.lightTextPrimary
                                : XozmakTheme.ink)
                          : theme.colorScheme.primary,
                    ),
          ),
          if (original != null)
            Text(
              Uzs.formatWithFraction(original),
              style: theme.textTheme.bodySmall?.copyWith(
                decoration: TextDecoration.lineThrough,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          if (household) ...[const SizedBox(height: 6), name],
        ],
      ),
    );
    return Padding(
      key: ValueKey('cart-item-${item.id}'),
      padding: EdgeInsets.fromLTRB(
        unit != null
            ? 0
            : household
            ? 12
            : 16,
        14,
        unit != null
            ? 0
            : household
            ? 12
            : 8,
        14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              photo,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (household)
                      description
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: description),
                          action,
                        ],
                      ),
                    if (!item.isOrderable)
                      Text(
                        ValidationFailure('', {
                          'reason_code': [
                            item.unavailableReasonCode ?? 'product_unavailable',
                          ],
                          // "Omborda faqat N ta qoldi" — server xatosi bilan bir xil.
                          if (stockLeft != null)
                            'available_quantity': ['$stockLeft'],
                        }).localize(l10n),
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    if (configuration.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        configuration,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if ((unit != null || item.quantity > 1) &&
                        item.subtotal.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        unit != null && unit.isNotEmpty
                            ? '${Uzs.formatWithFraction(item.unitPrice)} / $unit'
                            : l10n.cartPerUnit(
                                Uzs.formatWithFraction(item.unitPrice),
                              ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    // Xozmak: kam qolganda mijoz jami nechta olishi mumkinligi.
                    if (ProductStockLeftLine.isLowStock(stockLeft)) ...[
                      const SizedBox(height: 4),
                      Text(
                        l10n.productStockLeft(stockLeft!),
                        key: ValueKey('cart-item-stock-${item.id}'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],

                    if (!household && unit == null) ...[
                      const SizedBox(height: 10),
                      Align(alignment: Alignment.centerLeft, child: stepper),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (unit != null)
            Align(alignment: Alignment.centerRight, child: stepper),
          if (household) ...[
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (item.isOrderable || reducible) ...[
                      IconButton(
                        key: ValueKey('cart-item-delete-${item.id}'),
                        tooltip: l10n.commonDelete,
                        onPressed: () => controller.remove(item),
                        style: IconButton.styleFrom(
                          backgroundColor: XozmakTheme.canvas,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                      const SizedBox(width: 8),
                    ],
                    action,
                  ],
                ),
                stepper,
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class CartQuantityStepper extends StatelessWidget {
  const CartQuantityStepper({
    required this.quantity,
    required this.onDecrement,
    required this.onIncrement,
    required this.semanticLabel,
    this.quantityText,
    this.onEdit,
    super.key,
  });

  final int quantity;
  final VoidCallback onDecrement;

  /// `null` — chegarada (999 / ombor qoldig'i / go'sht og'irligi) "+" o'chiq.
  final VoidCallback? onIncrement;
  final String semanticLabel;
  final String? quantityText;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border.all(
            color: XozmakTheme.active(context)
                ? XozmakTheme.soft
                : Theme.of(context).colorScheme.primary,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _StepperButton(icon: Icons.remove, onPressed: onDecrement),
            Flexible(
              fit: FlexFit.loose,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: 48,
                  minHeight: 48,
                  maxWidth: quantityText == null ? 64 : 180,
                ),
                child: InkWell(
                  onTap: onEdit,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 6,
                    ),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Text(
                        quantityText ?? '$quantity',
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _StepperButton(icon: Icons.add, onPressed: onIncrement),
          ],
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SmoothPress(
    enabled: onPressed != null,
    child: IconButton(
      color: XozmakTheme.accent(context),
      visualDensity: VisualDensity.standard,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      tooltip: icon == Icons.add
          ? AppLocalizations.of(context).cartIncreaseQuantity
          : AppLocalizations.of(context).cartDecreaseQuantity,
      icon: Icon(icon, size: 20),
    ),
  );
}

class _StoreCartHeader extends StatelessWidget {
  const _StoreCartHeader({required this.label, required this.number});

  final String label;
  final int? number;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.xs,
          AppSpacing.xs,
          AppSpacing.xs,
        ),
        child: Row(
          children: [
            _StoreNumber(number: number),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.25,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoreNumber extends StatelessWidget {
  const _StoreNumber({required this.number});

  final int? number;

  @override
  Widget build(BuildContext context) {
    final value = number;
    if (value == null) {
      return Icon(
        Icons.storefront_outlined,
        size: 18,
        color: Theme.of(context).colorScheme.primary,
      );
    }
    return ColoredBox(
      color: Theme.of(context).colorScheme.primary,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Text(
          value.toString().padLeft(2, '0'),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onPrimary,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class _CartError extends StatelessWidget {
  const _CartError({
    required this.label,
    required this.number,
    required this.message,
    required this.onRetry,
  });

  final String label;
  final int? number;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.xs),
      side: BorderSide(color: Theme.of(context).colorScheme.errorContainer),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StoreCartHeader(label: label, number: number),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              TextButton(
                onPressed: onRetry,
                child: Text(AppLocalizations.of(context).commonRetry),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Future<void> _confirmClear(
  BuildContext context,
  WidgetRef ref,
  StoreType storeType,
) async {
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
          style: AppButtons.dialogAction,
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(l10n.commonDelete),
        ),
      ],
    ),
  );
  if (confirmed == true) {
    await ref.read(cartControllerProvider(storeType).notifier).clear();
  }
}

class _CartStore {
  const _CartStore(this.type, this.label);

  final StoreType type;
  final String label;
}

List<_CartStore> _orderedStores(HomeData? home, AppLocalizations l10n) {
  final result = <_CartStore>[];
  final seen = <StoreType>{};
  for (final item in home?.storeHub ?? const <StoreHubItem>[]) {
    final type = item.storeType;
    if (type == null || !seen.add(type)) continue;
    result.add(
      _CartStore(
        type,
        // Restoran bosh sahifada "Ofiyat restorani" — savatda ham shunday.
        type == StoreType.restaurant || item.label.trim().isEmpty
            ? _fallbackStoreLabel(l10n, type)
            : item.label.trim(),
      ),
    );
  }
  for (final type in StoreType.values) {
    if (seen.add(type)) {
      result.add(_CartStore(type, _fallbackStoreLabel(l10n, type)));
    }
  }
  return result;
}

String _fallbackStoreLabel(AppLocalizations l10n, StoreType type) =>
    switch (type) {
      StoreType.grocery => l10n.storeGrocery,
      StoreType.household => l10n.storeHousehold,
      StoreType.restaurant => l10n.homeOfiyatTitle,
      StoreType.shashlik => l10n.storeShashlik,
      StoreType.meat => l10n.storeMeat,
    };
