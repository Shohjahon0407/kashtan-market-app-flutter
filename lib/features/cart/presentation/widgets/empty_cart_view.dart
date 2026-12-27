import 'package:flutter/material.dart';

import '../../../../core/ui/theme/app_dimens.dart';
import '../../../../generated/l10n/app_localizations.dart';

/// Bo'sh savat: boshqa bo'sh holatlar (StoreEmptyView) bilan bir xil sodda
/// uslub — kichik belgi, bitta sarlavha, izoh va tugma. Do'kon nomi AppBar'da.
class EmptyCartView extends StatelessWidget {
  const EmptyCartView({this.onBrowse, super.key});

  final VoidCallback? onBrowse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      key: const ValueKey('empty-cart-view'),
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.xxl,
        horizontal: AppSpacing.sm,
      ),
      child: Column(
        children: [
          ExcludeSemantics(
            child: Icon(
              Icons.shopping_basket_outlined,
              size: 54,
              color: theme.colorScheme.outlineVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            l10n.cartEmptyNow,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.cartEmptyHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (onBrowse != null) ...[
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton.icon(
              onPressed: onBrowse,
              icon: const Icon(Icons.storefront_outlined, size: 20),
              label: Text(l10n.navProducts),
            ),
          ],
        ],
      ),
    );
  }
}
