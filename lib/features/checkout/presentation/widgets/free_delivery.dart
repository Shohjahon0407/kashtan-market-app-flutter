import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/routing/auth_gate.dart';
import '../../../../core/ui/formatters/uzs.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../home/presentation/home_palette.dart';
import '../../../recommendations/domain/interaction_tracker.dart';
import '../../data/checkout_models.dart';
import '../../domain/free_delivery.dart';

class FreeDeliveryCard extends ConsumerWidget {
  const FreeDeliveryCard({this.profile = false, super.key});
  final bool profile;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(allowanceProvider).asData?.value;
    if (value == null || (!profile && value.left == 0)) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    final title = value.guest
        ? l.promoGuest(value.limit)
        : l.promoLeft(value.limit, value.left);
    return Padding(
      padding: profile
          ? const EdgeInsets.only(top: 12)
          : const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Material(
        color: HomePalette.sage,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            ref.read(interactionTrackerProvider).recordTap('free_delivery');
            if (value.guest) {
              requireAuthentication(context, ref, reason: 'free_delivery');
              return;
            }
            showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (_) => SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.promoTitle,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(l.promoRules),
                    ],
                  ),
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(
                  Icons.card_giftcard_rounded,
                  color: HomePalette.deepGreen,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (profile)
                        Text(
                          l.promoTitle,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: HomePalette.deepGreen,
                          fontSize: 15,
                        ),
                      ),
                      if (!value.guest) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: value.left / value.limit,
                            minHeight: 5,
                            color: HomePalette.accent,
                            backgroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: HomePalette.deepGreen,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Savatda manzil tanlanmaguncha: bepul yetkazish huquqi borligi eslatiladi.
class FreeDeliveryNote extends ConsumerWidget {
  const FreeDeliveryNote({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(allowanceProvider).asData?.value;
    if (value == null || value.left == 0) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        value.guest
            ? l.promoGuest(value.limit)
            : l.promoLeft(value.limit, value.left),
        key: const ValueKey('cart-free-delivery-note'),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: HomePalette.deepGreen,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class DeliverySavings extends StatelessWidget {
  const DeliverySavings(this.quote, {super.key});
  final DeliveryEstimate quote;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final amount = Uzs.formatWithFraction(quote.discount);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              Text(l.promoDiscount),
              Text(
                '−$amount',
                style: const TextStyle(
                  color: HomePalette.deepGreen,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            l.promoSaved(amount, quote.remaining > 0 ? quote.remaining - 1 : 0),
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: HomePalette.deepGreen),
          ),
        ],
      ),
    );
  }
}
