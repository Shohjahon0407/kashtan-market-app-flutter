import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/store_scope/store_type.dart';
import '../../../../core/ui/theme/app_colors.dart';
import '../../../../core/ui/theme/app_dimens.dart';
import '../../../../core/ui/theme/xozmak_theme.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../payments/data/payment_models.dart';
import '../../../payments/domain/payment_availability.dart';
import '../../data/checkout_models.dart';

class PaymentMethodSelector extends ConsumerWidget {
  const PaymentMethodSelector({
    required this.storeType,
    required this.selected,
    required this.fulfillment,
    required this.onChanged,
    super.key,
  });

  static const _paymeColor = Color(0xFF33CCCC);

  final StoreType storeType;

  final PaymentMethod selected;
  final FulfillmentType fulfillment;
  final ValueChanged<PaymentMethod>? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final paymeAvailable = ref.watch(paymeAvailableProvider(storeType));
    final status = ref.watch(paymeStatusProvider(storeType));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (status == PaymeAvailability.loading)
          const LinearProgressIndicator()
        else if (status == PaymeAvailability.temporarilyUnavailable)
          TextButton.icon(
            onPressed: () => ref.invalidate(paymentCapabilitiesProvider),
            icon: const Icon(Icons.refresh),
            label: Text('${l10n.paymeCheckFailed}. ${l10n.commonRetry}'),
          )
        else if (selected == PaymentMethod.payme &&
            !paymeAvailable &&
            ref.watch(paymentCapabilitiesProvider).hasValue)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(l10n.paymeUnavailable),
          ),
        if (paymeAvailable) ...[
          _PaymentMethodCard(
            key: const ValueKey('checkout-payment-payme'),
            label: l10n.checkoutPayPayme,
            caption: l10n.checkoutPayOnlineCaption,
            icon: Icons.credit_card_rounded,
            accent: _paymeColor,
            selected: selected == PaymentMethod.payme,
            onTap: onChanged == null
                ? null
                : () => onChanged!(PaymentMethod.payme),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        _PaymentMethodCard(
          key: const ValueKey('checkout-payment-cash'),
          label: fulfillment == FulfillmentType.delivery
              ? l10n.checkoutPayCashCourier
              : l10n.checkoutPayCashStore,
          caption: fulfillment == FulfillmentType.delivery
              ? l10n.checkoutPayOnReceipt
              : l10n.checkoutPayOnPickup,
          icon: Icons.account_balance_wallet_rounded,
          accent: AppColors.success,
          selected: selected == PaymentMethod.cash,
          onTap: onChanged == null
              ? null
              : () => onChanged!(PaymentMethod.cash),
        ),
      ],
    );
  }
}

class _PaymentMethodCard extends StatelessWidget {
  const _PaymentMethodCard({
    required this.label,
    required this.caption,
    required this.icon,
    required this.accent,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final String caption;
  final IconData icon;
  final Color accent;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected && XozmakTheme.active(context)
            ? XozmakTheme.soft.withValues(alpha: .5)
            : theme.colorScheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected
                ? XozmakTheme.accent(context)
                : theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  // Och fon (Payme #33CCCC) ustida oq ikonka 1,97:1 — to'q.
                  child: Icon(
                    icon,
                    color: accent.computeLuminance() > 0.4
                        ? const Color(0xFF0F172A)
                        : Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        caption,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  // `outline` (#E4E7EC) oq fonda 1,24:1 — tanlanmagan radio
                  // ko'rinmasdi; Material standarti onSurfaceVariant.
                  color: selected
                      ? XozmakTheme.accent(context)
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
