import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/routing/auth_gate.dart';
import '../../../core/routing/routes.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../core/ui/widgets/badged_icon_button.dart';
import '../../../core/ui/widgets/marketplace_background.dart';
import '../../../core/ui/widgets/ornament_loading.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../auth/domain/auth_controller.dart';
import '../../cart/domain/cart_controller.dart';
import '../../checkout/data/checkout_models.dart';
import '../../checkout/domain/addresses_controller.dart';
import '../../checkout/domain/free_delivery.dart';
import '../../checkout/presentation/address_display.dart';
import '../../checkout/presentation/widgets/free_delivery.dart';
import '../../notifications/presentation/notification_bell_button.dart';
import '../../orders/data/order_models.dart';
import '../../orders/domain/orders_controller.dart';
import '../../orders/presentation/widgets/order_stage_stepper.dart';
import '../../recommendations/domain/recommendations_controller.dart';
import '../../recommendations/presentation/for_you_section.dart';
import '../domain/home_controller.dart';
import 'home_palette.dart';
import 'widgets/free_delivery_intro.dart';
import 'widgets/language_picker.dart';
import 'widgets/stores_section.dart';

/// Bosh sahifa: qotirilgan header, do'konlar va shaxsiy tavsiyalar.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final home = ref.watch(homeControllerProvider);
    final hasRestaurant =
        home.value?.storeHub.any(
          (item) => item.isEnabled && item.storeType == StoreType.restaurant,
        ) ??
        false;
    final authenticated = ref.watch(
      authControllerProvider.select((auth) => auth.isAuthenticated),
    );
    final addresses = authenticated
        ? ref.watch(addressesControllerProvider)
        : const AsyncValue<List<UserAddress>>.data([]);

    Future<void> refreshHome() =>
        ref.read(homeControllerProvider.notifier).refresh();

    return Scaffold(
      backgroundColor: HomePalette.canvas,
      body:
          SafeArea(
            bottom: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const FreeDeliveryIntro(),
                    Padding(
                      key: const ValueKey('home-fixed-header'),
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screenH,
                        AppSpacing.xs,
                        AppSpacing.screenH,
                        AppSpacing.md,
                      ),
                      child: _HomeHeader(addresses: addresses),
                    ),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: () async {
                          ref.invalidate(cartCountsProvider);
                          ref.invalidate(allowanceProvider);
                          await Future.wait([
                            for (final store in StoreType.values)
                              if (ref.exists(cartControllerProvider(store)))
                                ref
                                    .read(
                                      cartControllerProvider(store).notifier,
                                    )
                                    .refresh(),
                            if (authenticated)
                              ref
                                  .read(
                                    ordersControllerProvider((
                                      storeType: null,
                                      period: OrdersPeriod.today,
                                    )).notifier,
                                  )
                                  .refresh(),
                            refreshHome(),
                            if (authenticated)
                              ref
                                  .read(addressesControllerProvider.notifier)
                                  .refresh(),
                            if (hasRestaurant)
                              ref
                                  .read(homeForYouControllerProvider.notifier)
                                  .refresh(),
                          ]);
                        },
                        child: CustomScrollView(
                          key: const PageStorageKey('home-scroll'),
                          physics: const AlwaysScrollableScrollPhysics(),
                          slivers: [
                            const SliverToBoxAdapter(child: FreeDeliveryCard()),
                            if (authenticated)
                              const SliverToBoxAdapter(
                                child: _ActiveOrderStrip(),
                              ),
                            if (home is! AsyncData && home is! AsyncError)
                              const OrnamentLoadingSliver()
                            else
                              SliverPadding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.screenH,
                                ),
                                sliver: SliverToBoxAdapter(
                                  child: switch (home) {
                                    AsyncData(:final value) => StoresSection(
                                      items: value.storeHub,
                                      prioritizeOfiyat: true,
                                    ),
                                    AsyncError(:final error) => HomeErrorView(
                                      message: error is ApiFailure
                                          ? error.localize(l10n)
                                          : l10n.errorUnknown,
                                      onRetry: refreshHome,
                                    ),
                                    _ => const SizedBox.shrink(),
                                  },
                                ),
                              ),
                            if (home is AsyncData || home is AsyncError) ...[
                              if (hasRestaurant)
                                const SliverToBoxAdapter(
                                  child: ForYouSection(),
                                ),
                              const SliverToBoxAdapter(
                                child: SizedBox(height: AppSpacing.xxxl),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ).withMarketplaceBackground(
            canvasColor: HomePalette.canvas,
            ornament: true,
          ),
    );
  }
}

/// Guests can change language before signing in.
class _HomeHeader extends ConsumerWidget {
  const _HomeHeader({required this.addresses});

  final AsyncValue<List<UserAddress>> addresses;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final authenticated = ref.watch(
      authControllerProvider.select((auth) => auth.isAuthenticated),
    );
    final selectAddress = l10n.checkoutSelectAddress;
    final addressTitle = switch (addresses) {
      AsyncData(:final value) =>
        _defaultAddress(value)?.displayTitle(l10n) ?? selectAddress,
      AsyncLoading() => l10n.commonLoading,
      _ => selectAddress,
    };

    final address = Semantics(
      button: true,
      label: l10n.profileAddresses,
      child: InkWell(
        key: const ValueKey('home-address-button'),
        onTap: () => pushAuthenticated(
          context,
          ref,
          Routes.addresses,
          reason: 'address',
        ),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        focusColor: HomePalette.accent.withValues(alpha: 0.12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.touchTarget),
          child: Row(
            children: [
              Image.asset(
                'web/icons/Icon-192.png',
                key: const ValueKey('home-brand'),
                width: 36,
                height: 36,
                semanticLabel: 'Besh Kashtan',
              ),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  addressTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: HomePalette.title,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down,
                size: 20,
                color: HomePalette.subtitle,
              ),
            ],
          ),
        ),
      ),
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (authenticated)
          NotificationBellButton(
            key: const ValueKey('home-notifications-button'),
            onPressed: () =>
                pushAuthenticated(context, ref, Routes.notifications),
          )
        else
          BadgedIconButton(
            key: const ValueKey('home-language-button'),
            label: l10n.profileLanguage,
            icon: Icons.translate_rounded,
            onPressed: () => showAppLanguagePicker(context, ref),
          ),
      ],
    );
    final iconStyle = IconButtonTheme.of(context).style ?? const ButtonStyle();
    return IconButtonTheme(
      data: IconButtonThemeData(
        style: iconStyle.copyWith(
          iconSize: const WidgetStatePropertyAll<double>(20),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: address),
              const SizedBox(width: AppSpacing.xs),
              actions,
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          const _HomeSearchField(),
        ],
      ),
    );
  }

  static UserAddress? _defaultAddress(List<UserAddress> addresses) {
    for (final address in addresses) {
      if (address.isDefault) return address;
    }
    return addresses.isEmpty ? null : addresses.first;
  }
}

/// Barcha do'konlar bo'yicha qidiruvga kirish. Maydonning o'zi emas —
/// bosilganda qidiruv ekrani ochiladi (u yerda klaviatura o'zi chiqadi).
class _ActiveOrderStrip extends ConsumerWidget {
  const _ActiveOrderStrip();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(activeHomeOrdersProvider);
    if (orders.isEmpty) return const SizedBox.shrink();
    if (orders.length == 1) return _card(context, orders.first, true);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final order in orders)
              SizedBox(
                width: constraints.maxWidth * .91,
                child: _card(context, order, order == orders.first),
              ),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, OrderData order, bool first) {
    final l = AppLocalizations.of(context);
    final status = order.isOverdue
        ? l.orderOverdueTitle
        : OrderStageStepper.stageTitle(l, order.customerStage);
    final number = order.orderNumber;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Semantics(
        button: true,
        label: l.homeTrackOrder,
        child: Material(
          borderRadius: BorderRadius.circular(16),
          color: HomePalette.sage,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: first
                ? const ValueKey('home-active-order')
                : ValueKey('home-active-order-${order.id}'),
            onTap: () =>
                context.push(Routes.orderDetail(order.storeTypeWire, order.id)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: HomePalette.gold,
                    child: Icon(
                      OrderStageStepper.iconOf(order.customerStage),
                      size: 19,
                      color: HomePalette.title,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      [if (number.isNotEmpty) number, status].join(' · '),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: HomePalette.deepGreen,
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
          ),
        ),
      ),
    );
  }
}

class _HomeSearchField extends StatelessWidget {
  const _HomeSearchField();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      child: Material(
        color: HomePalette.muted,
        shape: const StadiumBorder(
          side: BorderSide(color: HomePalette.outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('home-search-field'),
          onTap: () => context.push(Routes.search),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSizes.touchTarget),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  const Icon(
                    Icons.search_rounded,
                    size: 22,
                    color: HomePalette.deepGreen,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.homeSearchHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: HomePalette.subtitle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
