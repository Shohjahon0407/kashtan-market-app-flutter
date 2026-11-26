import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/failure_l10n.dart';
import '../../../../core/store_scope/store_type.dart';
import '../../../../core/ui/theme/app_dimens.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../cart/data/cart_models.dart';
import '../../../cart/domain/cart_controller.dart';
import '../../../catalog/data/product_models.dart';
import 'restaurant_menu_layout.dart';

/// Kartaning o'ngidagi ixcham "+" tugmasi.
///
/// Oddiy taom bir bosishda savatga tushadi va tugma `− n +` ga aylanadi
/// (narx yuqorida alohida qatorda — tugma uni siqib qo'ymaydi). Variant yoki
/// majburiy qo'shimchasi bor taomda [onConfigure] (taom oynasi) ochiladi.
/// Balandligini ota widget beradi.
class RestaurantAddButton extends ConsumerWidget {
  const RestaurantAddButton({
    required this.dish,
    required this.onConfigure,
    super.key,
  });

  final ProductSummary dish;
  final VoidCallback onConfigure;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = cartControllerProvider(StoreType.restaurant);
    // Faqat shu taomga tegishli holat — savatdagi boshqa o'zgarishlar
    // menyudagi hamma kartani qayta qurmasin.
    final view = ref.watch(
      provider.select((async) {
        final value = async.value;
        return (
          line: _simpleLine(value?.cart.items ?? const []),
          ready: value != null,
        );
      }),
    );
    final controller = ref.read(provider.notifier);
    final line = view.line;
    if (line != null && !dish.requiresConfiguration) {
      return _Stepper(
        key: ValueKey('restaurant-stepper-${dish.id}'),
        quantity: line.quantity,
        onDecrement: () => _run(context, ref, () => controller.decrement(line)),
        onIncrement: () => _run(context, ref, () => controller.increment(line)),
      );
    }
    final VoidCallback? onPressed = !view.ready
        ? null
        : dish.requiresConfiguration
        ? onConfigure
        : () => unawaited(_add(context, ref, controller));
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: _AddButton(
        key: ValueKey('restaurant-add-${dish.id}'),
        label: AppLocalizations.of(context).productAddShort,
        onPressed: onPressed,
      ),
    );
  }

  CartItem? _simpleLine(List<CartItem> items) {
    for (final item in items) {
      if (item.product.id == dish.id &&
          item.variant == null &&
          item.selectedAddons.isEmpty &&
          item.note.trim().isEmpty) {
        return item;
      }
    }
    return null;
  }

  Future<void> _add(
    BuildContext context,
    WidgetRef ref,
    CartController controller,
  ) async {
    final added = await controller.addProduct(dish);
    if (!context.mounted) return;
    if (added) {
      unawaited(HapticFeedback.selectionClick());
      return;
    }
    _showFailure(context, ref);
  }

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() mutation,
  ) async {
    await mutation();
    if (context.mounted) _showFailure(context, ref);
  }

  void _showFailure(BuildContext context, WidgetRef ref) {
    final failure = ref
        .read(cartControllerProvider(StoreType.restaurant))
        .value
        ?.mutationFailure;
    if (failure == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(failure.localize(AppLocalizations.of(context)))),
      );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.label, required this.onPressed, super.key});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: AppSizes.touchTarget,
      child: IconButton(
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        tooltip: label,
        icon: DecoratedBox(
          decoration: BoxDecoration(
            color: onPressed == null
                ? colors.surfaceContainerHighest
                : colors.primary,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(
              Icons.add,
              size: 20,
              color: onPressed == null
                  ? colors.onSurfaceVariant
                  : colors.onPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Ixcham `− n +` kapsulasi, 48 dp bosish maydonlari bilan.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.quantity,
    required this.onDecrement,
    required this.onIncrement,
    super.key,
  });

  final int quantity;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  static const _width = 120.0;
  static const _pillHeight = 34.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: SizedBox(
        width: _width,
        height: AppSizes.touchTarget,
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                key: const ValueKey('restaurant-stepper-surface'),
                width: double.infinity,
                height: _pillHeight,
                child: Ink(
                  decoration: ShapeDecoration(
                    color: theme.colorScheme.surface,
                    shape: StadiumBorder(
                      side: BorderSide(
                        color: theme.colorScheme.primary.withValues(alpha: .35),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  _StepButton(
                    key: const ValueKey('restaurant-stepper-decrease'),
                    icon: Icons.remove,
                    tooltip: l10n.cartDecreaseQuantity,
                    onPressed: onDecrement,
                  ),
                  Expanded(
                    child: SizedBox(
                      height: _pillHeight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '$quantity',
                          maxLines: 1,
                          style: RestaurantMenuLayout.buttonLabelStyle(
                            theme.textTheme,
                          ).copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
                  _StepButton(
                    key: const ValueKey('restaurant-stepper-increase'),
                    icon: Icons.add,
                    tooltip: l10n.cartIncreaseQuantity,
                    onPressed: onIncrement,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onPressed,
    child: SizedBox(
      width: AppSizes.touchTarget,
      height: double.infinity,
      child: Icon(
        icon,
        size: 16,
        color: Theme.of(context).colorScheme.primary,
        semanticLabel: tooltip,
      ),
    ),
  );
}
