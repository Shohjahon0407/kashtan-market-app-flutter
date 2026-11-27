import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/routing/auth_gate.dart';
import '../../../core/routing/routes.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../core/ui/widgets/badged_icon_button.dart';
import '../../../core/ui/widgets/marketplace_background.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../auth/domain/auth_controller.dart';
import '../../cart/domain/main_cart_overview_provider.dart';
import '../../checkout/data/checkout_models.dart';
import '../../checkout/domain/addresses_controller.dart';
import '../../checkout/presentation/address_display.dart';
import '../../notifications/presentation/notification_bell_button.dart';
import '../../recommendations/domain/recommendations_controller.dart';
import '../../recommendations/presentation/for_you_section.dart';
import '../../videos/domain/video_feed_controller.dart';
import '../../videos/presentation/widgets/video_feed_section.dart';
import '../data/home_models.dart';
import '../domain/home_controller.dart';
import 'home_reels_physics.dart';
import 'widgets/language_picker.dart';
import 'widgets/stores_section.dart';

/// Ixcham marketplace bosh sahifasi:
/// header -> do'konlar -> yo'q tovar murojaati -> video lenta.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _scrollController = ScrollController();
  final _reelsStartKey = GlobalKey(debugLabel: 'home-reels-start');
  final _activeReelIndex = ValueNotifier<int>(-1);
  var _settledReelIndex = -1;
  double? _viewportExtent;

  /// Reels hududi boshining scroll offset'i — KESH.
  ///
  /// Physics buni `createBallisticSimulation` ichida o'qiydi, u esa layout
  /// PAYTIDA ham chaqiriladi (`applyContentDimensions` → `goBallistic`).
  /// O'sha paytda `getOffsetToReveal` hali o'lchanmagan box'ga tegib
  /// assertion beradi — shuning uchun o'lchash faqat kadr tugagach qilinadi.
  double? _reelsStart;

  @override
  void dispose() {
    _activeReelIndex.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final home = ref.watch(homeControllerProvider);
    final authenticated = ref.watch(
      authControllerProvider.select((auth) => auth.isAuthenticated),
    );
    final addresses = authenticated
        ? ref.watch(addressesControllerProvider)
        : const AsyncValue<List<UserAddress>>.data([]);
    // Faqat soni — har like/komment yangilanishida butun Home rebuild bo'lmasin.
    final reelCount = ref.watch(
      videoFeedControllerProvider.select(
        (value) => value.value?.items.length ?? 0,
      ),
    );

    return Scaffold(
      backgroundColor: MarketplaceSurface.canvas,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            _handleViewportResize(constraints.maxHeight, reelCount);
            // Har build'dan keyin (header/do'konlar balandligi o'zgargan
            // bo'lishi mumkin) reels boshi qayta o'lchanadi.
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _measureReelsStart(),
            );
            return NotificationListener<ScrollNotification>(
              onNotification: _handleScrollNotification,
              child: RefreshIndicator(
                onRefresh: () async {
                  await Future.wait([
                    ref.read(homeControllerProvider.notifier).refresh(),
                    if (authenticated)
                      ref.read(addressesControllerProvider.notifier).refresh(),
                    ref.read(videoFeedControllerProvider.notifier).refresh(),
                    ref.read(forYouControllerProvider.notifier).refresh(),
                  ]);
                },
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: _HomeList(
                      controller: _scrollController,
                      // Snap physics ichida: fling bitta sahifada tugaydi.
                      // Getter'lar — Scrollable birinchi physics instansiyasini
                      // saqlab qoladi, qiymatlar esa jonli bo'lishi shart.
                      physics: HomeReelsScrollPhysics(
                        reelsStart: () => _reelsStart,
                        pageExtent: () => _viewportExtent ?? 0,
                        reelCount: _reelCount,
                        parent: const AlwaysScrollableScrollPhysics(),
                      ),
                      home: home,
                      addresses: addresses,
                      reelPageExtent: constraints.maxHeight,
                      reelsStartKey: _reelsStartKey,
                      activeReelIndex: _activeReelIndex,
                      onRetry: () =>
                          ref.read(homeControllerProvider.notifier).refresh(),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ).withMarketplaceBackground(),
    );
  }

  int _reelCount() =>
      ref.read(videoFeedControllerProvider).value?.items.length ?? 0;

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical || notification.depth != 0) {
      return false;
    }
    // Physics fling'ni sahifa chegarasida tugatadi — ScrollEnd endi aynan
    // o'sha joyda bir marta keladi; faol reel shundan hisoblanadi.
    if (notification is ScrollEndNotification) {
      // Gesture/animatsiya callback'i — layout tashqarisi, o'lchash xavfsiz.
      _measureReelsStart();
      _syncSettledReelFromPosition();
    }
    return false;
  }

  void _measureReelsStart() {
    if (!mounted) return;
    _reelsStart = _reelsStartOffset();
  }

  void _syncSettledReelFromPosition() {
    if (!mounted || !_scrollController.hasClients) return;
    final reelsStart = _reelsStart;
    final extent = _viewportExtent;
    final reelCount = _reelCount();
    if (reelsStart == null || extent == null || extent <= 0 || reelCount <= 0) {
      _setSettledReel(-1);
      return;
    }
    final page = ((_scrollController.position.pixels - reelsStart) / extent)
        .round();
    _setSettledReel(page < 0 ? -1 : page.clamp(0, reelCount - 1));
  }

  void _setSettledReel(int index) {
    _settledReelIndex = index;
    if (_activeReelIndex.value != index) _activeReelIndex.value = index;
  }

  double? _reelsStartOffset() {
    final renderObject = _reelsStartKey.currentContext?.findRenderObject();
    if (renderObject == null || !renderObject.attached) return null;
    final viewport = RenderAbstractViewport.maybeOf(renderObject);
    return viewport?.getOffsetToReveal(renderObject, 0).offset;
  }

  void _handleViewportResize(double extent, int reelCount) {
    final previous = _viewportExtent;
    _viewportExtent = extent;
    if (previous == null || (previous - extent).abs() < 1) return;
    if (_settledReelIndex < 0 || reelCount <= 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _measureReelsStart();
      final reelsStart = _reelsStart;
      if (reelsStart == null) return;
      final target = (reelsStart + _settledReelIndex * extent).clamp(
        _scrollController.position.minScrollExtent,
        _scrollController.position.maxScrollExtent,
      );
      _scrollController.jumpTo(target);
    });
  }
}

class _HomeList extends ConsumerWidget {
  const _HomeList({
    required this.controller,
    required this.physics,
    required this.home,
    required this.addresses,
    required this.reelPageExtent,
    required this.reelsStartKey,
    required this.activeReelIndex,
    required this.onRetry,
  });

  final ScrollController controller;
  final ScrollPhysics physics;
  final AsyncValue<HomeData> home;
  final AsyncValue<List<UserAddress>> addresses;
  final double reelPageExtent;
  final GlobalKey reelsStartKey;
  final ValueListenable<int> activeReelIndex;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return CustomScrollView(
      key: const PageStorageKey('home-scroll'),
      controller: controller,
      physics: physics,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenH,
                  ),
                  child: _HomeHeader(addresses: addresses),
                ),
                const SizedBox(height: AppSpacing.md),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenH,
                  ),
                  child: switch (home) {
                    AsyncData(:final value) => StoresSection(
                      items: value.storeHub,
                      homeLayout: true,
                      onMissingProductTap: () => pushAuthenticated(
                        context,
                        ref,
                        Routes.requestsFor(kind: 'missing_product'),
                      ),
                    ),
                    AsyncError(:final error) => HomeErrorView(
                      homeLayout: true,
                      message: error is ApiFailure
                          ? error.localize(l10n)
                          : l10n.errorUnknown,
                      onRetry: onRetry,
                    ),
                    _ => const StoresSkeleton(homeLayout: true),
                  },
                ),
              ],
            ),
          ),
        ),
        // Shaxsiy tavsiyalar — do'konlar va reels orasida. Bo'sh bo'lsa
        // 0 balandlik; reels boshi baribir kadrdan keyin o'lchanadi.
        const SliverToBoxAdapter(child: ForYouSection()),
        // Sliver: reel sahifalari lazy quriladi (ilgari hammasi Column'da).
        VideoFeedSection(
          pageExtent: reelPageExtent,
          reelsStartKey: reelsStartKey,
          activeIndexListenable: activeReelIndex,
        ),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxxl)),
      ],
    );
  }
}

class _HomeHeader extends ConsumerWidget {
  const _HomeHeader({required this.addresses});

  final AsyncValue<List<UserAddress>> addresses;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final cartQuantity = ref.watch(mainCartOverviewProvider).totalQuantity;
    final selectAddress = l10n.checkoutSelectAddress;
    final addressTitle = switch (addresses) {
      AsyncData(:final value) =>
        _defaultAddress(value)?.displayTitle(l10n) ?? selectAddress,
      AsyncLoading() => l10n.commonLoading,
      _ => selectAddress,
    };

    final titleStyle = theme.textTheme.titleMedium?.copyWith(
      fontSize: 18,
      fontWeight: FontWeight.w800,
    );
    final title = Semantics(
      header: true,
      child: Text(l10n.appName, style: titleStyle),
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        NotificationBellButton(
          key: const ValueKey('home-notifications-button'),
          onPressed: () =>
              pushAuthenticated(context, ref, Routes.notifications),
        ),
        BadgedIconButton(
          key: const ValueKey('home-main-cart-button'),
          label: l10n.cartTitle,
          icon: Icons.shopping_bag_outlined,
          count: cartQuantity,
          onPressed: () => context.push(Routes.cart),
        ),
        BadgedIconButton(
          key: const ValueKey('home-profile-button'),
          label: l10n.profileTitle,
          icon: Icons.person_outline,
          onPressed: () => pushAuthenticated(context, ref, Routes.profile),
        ),
      ],
    );
    final addressRow = Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: l10n.profileAddresses,
            child: Material(
              color: colors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                side: BorderSide(color: colors.outline),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('home-address-button'),
                onTap: () => pushAuthenticated(context, ref, Routes.addresses),
                focusColor: colors.primary.withValues(alpha: 0.12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSizes.touchTarget,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 18,
                          color: colors.primary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            addressTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Icon(
                          Icons.keyboard_arrow_down,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final titlePainter = TextPainter(
            text: TextSpan(text: l10n.appName, style: titleStyle),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final fitsInToolbar =
              titlePainter.width + AppSpacing.sm + AppSizes.touchTarget * 3 <=
              constraints.maxWidth;
          titlePainter.dispose();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (fitsInToolbar)
                Row(
                  children: [
                    Expanded(child: title),
                    const SizedBox(width: AppSpacing.sm),
                    actions,
                  ],
                )
              else ...[
                title,
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: actions,
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              addressRow,
            ],
          );
        },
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
