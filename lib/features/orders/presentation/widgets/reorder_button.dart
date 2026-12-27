import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/localization/failure_l10n.dart';
import '../../../../core/network/api_failure.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/storage/account_scope.dart';
import '../../../../core/store_scope/store_type.dart';
import '../../../../core/ui/formatters/uzs.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../cart/domain/cart_controller.dart';
import '../../../checkout/domain/checkout_controller.dart';
import '../../data/order_models.dart';
import '../../domain/orders_controller.dart';

class ReorderButton extends ConsumerStatefulWidget {
  const ReorderButton({required this.order, super.key});
  final OrderData order;
  @override
  ConsumerState<ReorderButton> createState() => _ReorderButtonState();
}

class _ReorderButtonState extends ConsumerState<ReorderButton> {
  bool busy = false;
  bool unsupported = false;

  Future<void> _start(StoreType store) async {
    if (busy) return;
    final order = widget.order;
    final l = AppLocalizations.of(context);
    final owner = ref.read(accountScopeProvider);
    bool current() =>
        mounted &&
        owner == ref.read(accountScopeProvider) &&
        order.id == widget.order.id;
    final api = ref.read(ordersApiProvider);
    setState(() => busy = true);
    try {
      final preview = await api.reorderPreview(order.id);
      if (!mounted || !current()) return;
      final rows = {
        for (final row
            in (preview['items'] as List).whereType<Map<String, dynamic>>())
          if (row['total'] is String) row['id']: row,
      };
      final selected = order.items
          .map((i) => i.id)
          .where(rows.containsKey)
          .toSet();
      // The modal owns input during confirmation. Don't animate behind it.
      setState(() => busy = false);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (context, update) => AlertDialog(
            title: Text(l.orderAgain),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final line in order.items)
                  if (rows[line.id] case final row?)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        [
                          line.productName,
                          if (line.variantName.isNotEmpty) line.variantName,
                          '× ${line.amount}',
                        ].join(' '),
                      ),
                      subtitle: Text(
                        '${Uzs.formatWithFraction(line.totalPrice)} → ${Uzs.formatWithFraction(row["total"] as String)}',
                      ),
                      value: selected.contains(line.id),
                      onChanged: (value) => update(() {
                        if (value == true) {
                          selected.add(line.id);
                        } else {
                          selected.remove(line.id);
                        }
                      }),
                    )
                  else
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(line.productName),
                      subtitle: Text(
                        line.productId.isEmpty
                            ? l.productUnavailable
                            : l.orderReselect,
                      ),
                      onTap: line.productId.isEmpty
                          ? null
                          : () {
                              Navigator.pop(dialog, false);
                              if (current()) {
                                this.context.push(
                                  Routes.productDetail(
                                    store.wire,
                                    line.productId,
                                  ),
                                );
                              }
                            },
                    ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(l.commonCancel),
              ),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: selected.isEmpty
                    ? null
                    : () => Navigator.pop(dialog, true),
                child: Text(l.orderAddAvailable),
              ),
            ],
          ),
        ),
      );
      if (confirmed != true || !current()) return;
      setState(() => busy = true);
      final key = CheckoutIdempotencyStore.newIdempotencyKey();
      try {
        await api.reorder(order.id, {
          'revision': preview['revision'],
          'items': [for (final id in selected) rows[id]],
        }, key);
      } finally {
        if (current()) {
          ref.invalidate(cartCountsProvider);
          if (ref.exists(cartControllerProvider(store))) {
            await ref.read(cartControllerProvider(store).notifier).refresh();
          }
        }
      }
      if (mounted && current()) {
        unawaited(context.push<void>(Routes.storeCart(store.wire)));
      }
    } on ApiFailure catch (error) {
      if (!mounted || !current()) return;
      if (error is NotFoundFailure) unsupported = true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is NetworkFailure ? error.localize(l) : l.orderRecheck,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreType.fromWire(widget.order.storeTypeWire);
    if (unsupported || store == null) return const SizedBox.shrink();
    return OutlinedButton.icon(
      onPressed: busy ? null : () => _start(store),
      icon: busy
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.replay_rounded),
      label: Text(AppLocalizations.of(context).orderAgain),
    );
  }
}
