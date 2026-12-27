import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/store_scope/store_type.dart';
import '../../../../core/ui/theme/app_colors.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../data/working_hours.dart';
import '../../domain/home_controller.dart';

/// «Ochiq · 22:00 gacha» yoki «Yopiq · 09:00 da ochiladi».
/// Ish vaqti kiritilmagan bo'lsa [fallback] (odatda hech narsa).
class StoreHoursLine extends ConsumerWidget {
  const StoreHoursLine({
    required this.storeType,
    this.fallback = const SizedBox.shrink(),
    this.padding = EdgeInsets.zero,
    super.key,
  });

  final StoreType storeType;
  final Widget fallback;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = ref.watch(
      homeControllerProvider.select(
        (home) => home.value?.storeHub
            .where((item) => item.storeType == storeType)
            .firstOrNull
            ?.workingHours,
      ),
    );
    final state = hours?.stateAt(DateTime.now());
    if (state == null) return fallback;
    final l10n = AppLocalizations.of(context);
    final text = switch (state) {
      StoreOpen(:final until?) => l10n.storeOpenUntil(until),
      StoreOpen() => l10n.storeOpenNow,
      StoreClosed(:final opensAt?, tomorrow: true) =>
        l10n.storeClosedOpensTomorrow(opensAt),
      StoreClosed(:final opensAt?) => l10n.storeClosedOpensAt(opensAt),
      StoreClosed() => l10n.storeClosedNow,
    };
    return Padding(
      padding: padding,
      child: Text(
        text,
        key: ValueKey('store-hours-${storeType.wire}'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: state is StoreOpen
              ? AppColors.success
              : Theme.of(context).colorScheme.error,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
      ),
    );
  }
}

/// AppBar sarlavhasi: do'kon nomi va ostida ish vaqti.
class StoreTitleWithHours extends StatelessWidget {
  const StoreTitleWithHours({
    required this.title,
    required this.storeType,
    super.key,
  });

  final Widget title;
  final StoreType storeType;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      title,
      StoreHoursLine(storeType: storeType),
    ],
  );
}
