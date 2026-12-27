import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../core/ui/widgets/marketplace_background.dart';
import '../../../core/ui/widgets/ornament_loading.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../domain/home_controller.dart';
import 'widgets/stores_section.dart';

/// Do'kon almashtirgich va eski /stores havolasi uchun alohida ro'yxat.
class StoresScreen extends ConsumerWidget {
  const StoresScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final home = ref.watch(homeControllerProvider);
    return Scaffold(
      backgroundColor: MarketplaceSurface.canvas,
      appBar: AppBar(
        backgroundColor: MarketplaceSurface.canvas,
        leading: const AppBackButton(),
        title: Text(l10n.homeStoresTitle),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(homeControllerProvider.notifier).refresh(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (home is! AsyncData && home is! AsyncError)
              const OrnamentLoadingSliver()
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenH,
                  AppSpacing.md,
                  AppSpacing.screenH,
                  AppSpacing.xxl,
                ),
                sliver: SliverToBoxAdapter(
                  child: switch (home) {
                    AsyncData(:final value) => StoresSection(
                      items: value.storeHub,
                    ),
                    AsyncError(:final error) => HomeErrorView(
                      message: error is ApiFailure
                          ? error.localize(l10n)
                          : l10n.errorUnknown,
                      onRetry: () =>
                          ref.read(homeControllerProvider.notifier).refresh(),
                    ),
                    _ => const SizedBox.shrink(),
                  },
                ),
              ),
          ],
        ),
      ).withMarketplaceBackground(),
    );
  }
}
