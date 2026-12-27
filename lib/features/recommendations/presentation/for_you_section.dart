import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/routes.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../catalog/presentation/widgets/product_rail.dart';
import '../domain/recommendations_controller.dart';

/// Home'dagi "Siz uchun" qatori — faqat Ofiyat taomlari.
/// Yuklanayotganda/bo'sh/xato bo'lsa umuman chizilmaydi
/// (Home tartibi sakramasin).
class ForYouSection extends ConsumerWidget {
  const ForYouSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(homeForYouControllerProvider).value;
    final items = feed?.items ?? const [];
    if (items.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return Padding(
      key: const ValueKey('home-for-you'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        AppSpacing.lg,
        AppSpacing.screenH,
        0,
      ),
      child: ProductRail(
        title: l10n.homeForYou,
        visibleCards: MediaQuery.sizeOf(context).width >= 520 ? 3 : 2,
        cardHeight: 274 + (scale - 1).clamp(0, 3) * 92,
        showReport: false,
        headingAction: TextButton(
          key: const ValueKey('home-for-you-all'),
          onPressed: () =>
              context.push(Routes.storeCatalog(StoreType.restaurant.wire)),
          child: Text(l10n.commonAll),
        ),
        titleStyle: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
        wrapHeading: true,
        products: items,
        maxItems: items.length,
        keyPrefix: 'home-for-you',
        storageKey: const PageStorageKey('home-for-you-rail'),
        loadingMore: feed?.isLoadingMore ?? false,
        onReachEnd: (feed?.hasMore ?? false)
            ? () => ref.read(homeForYouControllerProvider.notifier).loadMore()
            : null,
      ),
    );
  }
}
