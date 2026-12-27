import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/routes.dart';
import '../../../core/routing/store_navigation.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/formatters/uzs.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../core/ui/widgets/marketplace_background.dart';
import '../../../core/ui/widgets/ornament_loading.dart';
import '../../../core/utils/async_value_x.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../cart/domain/cart_controller.dart';
import '../../cart/domain/main_cart_overview_provider.dart';
import '../../catalog/presentation/widgets/product_image.dart';
import '../../home/data/home_models.dart';
import '../../home/domain/home_controller.dart';
import '../../home/presentation/home_palette.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../../store/presentation/widgets/store_state_views.dart';
import '../data/order_models.dart';
import '../domain/orders_controller.dart';
import 'widgets/order_status_badge.dart';
import 'widgets/reorder_button.dart';

/// [storeType] `null` — barcha do'konlardan buyurtmalar (Home'dagi
/// Buyurtmalar tabi); har kartada do'kon nomi ko'rsatiladi.
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({this.storeType, super.key});

  final StoreType? storeType;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DefaultTabController(
      length: OrdersPeriod.values.length,
      child: Scaffold(
        backgroundColor: MarketplaceSurface.canvas,
        appBar: AppBar(
          backgroundColor: MarketplaceSurface.canvas,
          leading: const AppBackButton(),
          title: Text(l10n.ordersTitle),
          bottom: TabBar(
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            indicator: BoxDecoration(
              color: HomePalette.sage,
              borderRadius: BorderRadius.circular(15),
            ),
            labelColor: HomePalette.deepGreen,
            unselectedLabelColor: HomePalette.subtitle,
            labelStyle: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
            tabs: [
              Tab(text: l10n.ordersToday),
              Tab(text: l10n.ordersHistory),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _OrdersPeriodView(storeType: storeType, period: OrdersPeriod.today),
            _OrdersPeriodView(
              storeType: storeType,
              period: OrdersPeriod.history,
            ),
          ],
        ).withMarketplaceBackground(storeType: storeType),
      ),
    );
  }
}

class _OrdersPeriodView extends ConsumerStatefulWidget {
  const _OrdersPeriodView({required this.storeType, required this.period});

  final StoreType? storeType;
  final OrdersPeriod period;

  @override
  ConsumerState<_OrdersPeriodView> createState() => _OrdersPeriodViewState();
}

class _OrdersPeriodViewState extends ConsumerState<_OrdersPeriodView>
    with AutomaticKeepAliveClientMixin {
  final _scroll = ScrollController();

  OrdersQuery get _query =>
      (storeType: widget.storeType, period: widget.period);

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadMore);
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_loadMore)
      ..dispose();
    super.dispose();
  }

  void _loadMore() {
    if (!_scroll.hasClients || _scroll.position.extentAfter >= 400) return;
    final orders = ref.read(ordersControllerProvider(_query)).value;
    // Xatodan keyin har scroll'da qayta so'ralmaydi — "Qayta urinish" bor.
    if (orders != null && orders.hasMore && orders.loadMoreFailure == null) {
      ref.read(ordersControllerProvider(_query).notifier).loadMore();
    }
  }

  Widget _orderCard(
    BuildContext context,
    OrderData order,
    Map<String, String> storeLabels,
  ) => OrderSummaryCard(
    order: order,
    storeLabel: widget.storeType == null
        ? (storeLabels[order.storeTypeWire] ??
              StoreType.fromWire(order.storeTypeWire)?.wire ??
              order.storeTypeWire)
        : null,
    onTap: () => context.push(
      Routes.orderDetail(
        widget.storeType?.wire ?? order.storeTypeWire,
        order.id,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    // Fon yangilanishida ro'yxat spinner bilan almashmaydi.
    final orders = ref
        .watch(ordersControllerProvider(_query))
        .keepingShownValue;
    final items = orders.value?.items ?? const <OrderData>[];
    final display =
        widget.storeType == null || widget.storeType == StoreType.restaurant
        ? [
            ...items.where(isActiveCustomerOrder),
            ...items.where((item) => !isActiveCustomerOrder(item)),
          ]
        : items;
    // Barcha-do'kon ro'yxatida kartaga do'kon nomi (hub label) qo'shiladi.
    final storeLabels = widget.storeType == null
        ? {
            for (final item
                in ref.watch(homeControllerProvider).value?.storeHub ??
                    const <StoreHubItem>[])
              item.storeTypeWire: item.label,
          }
        : const <String, String>{};
    return RefreshIndicator(
      onRefresh: () =>
          ref.read(ordersControllerProvider(_query).notifier).refresh(),
      child: switch (orders) {
        AsyncData(:final value) when value.items.isEmpty && !value.stale =>
          _NoOrders(storeType: widget.storeType, period: widget.period),
        AsyncData(:final value) => ListView.separated(
          key: PageStorageKey(
            'orders-${widget.storeType?.wire ?? 'all'}-${widget.period.wire}',
          ),
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.screenH),
          itemCount:
              (value.stale ? 1 : 0) +
              value.items.length +
              (value.isLoadingMore || value.loadMoreFailure != null ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (context, index) {
            if (value.stale) {
              if (index == 0) {
                final date = value.updatedAt?.toLocal();
                final local = MaterialLocalizations.of(context);
                return ListTile(
                  leading: const Icon(Icons.cloud_off_outlined),
                  title: Text(l10n.orderStale),
                  subtitle: date == null
                      ? null
                      : Text(
                          '${l10n.orderLastSync}: ${local.formatShortDate(date)} · ${local.formatTimeOfDay(TimeOfDay.fromDateTime(date))}',
                        ),
                  trailing: IconButton(
                    tooltip: l10n.commonRetry,
                    onPressed: () => ref
                        .read(ordersControllerProvider(_query).notifier)
                        .refresh(),
                    icon: const Icon(Icons.refresh),
                  ),
                );
              }
              index--;
            }
            if (index >= value.items.length) {
              if (value.isLoadingMore) {
                return const _OrderLoadingPlaceholder();
              }
              return Center(
                child: TextButton(
                  onPressed: () => ref
                      .read(ordersControllerProvider(_query).notifier)
                      .loadMore(),
                  child: Text(l10n.ordersLoadMore),
                ),
              );
            }
            return _orderCard(context, display[index], storeLabels);
          },
        ),
        AsyncError(:final error) => StoreErrorView(
          message: error is ApiFailure
              ? error.localize(l10n)
              : l10n.errorUnknown,
          onRetry: () =>
              ref.read(ordersControllerProvider(_query).notifier).refresh(),
        ),
        _ => const OrnamentLoading(),
      },
    );
  }
}

/// Buyurtma yo'q. Savatda mahsulot turgan bo'lsa shuni aytadi: savatga
/// solishni buyurtma deb o'ylab, shu sahifada kutib o'tirganlar bor edi.
class _NoOrders extends ConsumerWidget {
  const _NoOrders({required this.storeType, required this.period});

  final StoreType? storeType;
  final OrdersPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final store = storeType;
    final lines = store == null
        ? ref.watch(homeCartLineCountProvider)
        : ref.watch(
            cartControllerProvider(
              store,
            ).select((cart) => cart.value?.cart.items.length ?? 0),
          );
    final today = period == OrdersPeriod.today;
    return StoreEmptyView(
      icon: today ? Icons.receipt_long_outlined : Icons.history_rounded,
      title: today ? l10n.ordersTodayEmpty : l10n.ordersHistoryEmpty,
      subtitle: lines == 0 ? null : l10n.ordersCartWaiting(lines),
      action: lines == 0
          ? null
          : FilledButton.icon(
              key: const ValueKey('orders-open-cart'),
              onPressed: () {
                ref
                    .read(interactionTrackerProvider)
                    .recordTap('orders_cart', storeType: store);
                if (store == null) {
                  AppBackCoordinator.of(GoRouter.of(context)).go(Routes.cart);
                } else {
                  goToStoreTab(context, store, StoreTab.cart);
                }
              },
              icon: const Icon(Icons.shopping_bag_outlined),
              label: Text(l10n.productGoToCart),
            ),
    );
  }
}

class _OrderLoadingPlaceholder extends StatelessWidget {
  const _OrderLoadingPlaceholder();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(AppRadius.lg),
    ),
    child: const SizedBox(height: 88),
  );
}

@visibleForTesting
class OrderSummaryCard extends StatelessWidget {
  const OrderSummaryCard({
    required this.order,
    required this.onTap,
    this.storeLabel,
    super.key,
  });

  final OrderData order;
  final VoidCallback onTap;

  /// Barcha-do'kon ro'yxatida do'kon nomi; bitta do'kon ekranida `null`.
  final String? storeLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final firstItem = order.items.firstOrNull;
    final store = StoreType.fromWire(order.storeTypeWire);
    final remaining = order.items.length > 1 ? order.items.length - 1 : 0;
    final active = storeLabel != null && isActiveCustomerOrder(order);
    return Card(
      shape: HomePalette.cardShape,
      elevation: active ? 2 : 0,
      shadowColor: active ? MarketplaceSurface.shadow : null,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: SizedBox(
                      width: 76,
                      height: 84,
                      child:
                          storeLabel != null &&
                              store != null &&
                              (firstItem?.imageUrl ?? '').isEmpty
                          ? Image.asset(
                              'assets/stores/${store.wire}.webp',
                              fit: BoxFit.cover,
                              cacheWidth: 260,
                              excludeFromSemantics: true,
                              errorBuilder: (_, _, _) =>
                                  const Icon(Icons.storefront_outlined),
                            )
                          : ProductImageView(
                              imageUrl: firstItem?.imageUrl,
                              iconSize: 28,
                              memCacheWidth: 260,
                            ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (storeLabel case final label?) ...[
                          Text(
                            label.toUpperCase(),
                            key: ValueKey('order-store-label-${order.id}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w900,
                              letterSpacing: .8,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                        ],
                        Text(
                          firstItem == null
                              ? l10n.orderItems
                              : '${firstItem.productName} × ${firstItem.amount}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (remaining > 0) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            l10n.ordersMoreProducts(remaining),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          _formatDate(order.createdAt),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              const Divider(height: 24, color: HomePalette.outline),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 8,
                spacing: 8,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OrderStatusBadge(stage: order.customerStage),
                      if (order.isOverdue) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          l10n.orderOverdueTitle,
                          key: ValueKey('order-overdue-${order.id}'),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.error,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                      if (order.isDelayedDelivery) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          order.deliveryOption == 'one_day'
                              ? AppLocalizations.of(
                                  context,
                                ).orderDeliveryWithinOneDay
                              : AppLocalizations.of(
                                  context,
                                ).orderDeliveryWithinTwoDays,
                          style: Theme.of(context).textTheme.labelSmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                  Text(
                    Uzs.formatWithFraction(order.total),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              if (order.showsReorder && store != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: SizedBox(
                    width: double.infinity,
                    child: ReorderButton(key: ValueKey(order.id), order: order),
                  ),
                ),
              if (active) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: HomePalette.sage,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.route_outlined,
                        size: 20,
                        color: HomePalette.deepGreen,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.homeTrackOrder,
                          style: const TextStyle(
                            color: HomePalette.deepGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: HomePalette.deepGreen,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String _formatDate(String raw) {
  final date = DateTime.tryParse(raw)?.toLocal();
  return date == null ? raw : DateFormat('dd.MM.yyyy HH:mm').format(date);
}
