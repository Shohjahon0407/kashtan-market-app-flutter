import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/ui/formatters/uzs.dart';
import '../../../../core/ui/theme/app_colors.dart';
import '../../../../core/ui/theme/xozmak_theme.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../data/catalog_api.dart';

String _label(CatalogOrder order, AppLocalizations l10n) => switch (order) {
  CatalogOrder.standard => l10n.catalogStandard,
  CatalogOrder.cheapest => l10n.catalogCheapest,
  CatalogOrder.expensive => l10n.catalogExpensive,
  CatalogOrder.newest => l10n.catalogNew,
  CatalogOrder.rating => l10n.catalogBestRated,
};

class HouseholdFilters extends StatelessWidget {
  const HouseholdFilters({
    required this.options,
    required this.onChanged,
    this.trailing = const [],
    super.key,
  });

  final CatalogOptions options;
  final ValueChanged<CatalogOptions> onChanged;
  final List<Widget> trailing;

  Future<void> _sort(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    var draft = options;
    final picked = await showModalBottomSheet<CatalogOptions>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.catalogFilters,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              for (final order in CatalogOrder.values)
                ListTile(
                  key: ValueKey('sort-${order.name}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(_label(order, l10n)),
                  selected: draft.order == order,
                  trailing: draft.order == order
                      ? const Icon(Icons.check_circle)
                      : null,
                  onTap: () => setState(() => draft = draft.withOrder(order)),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.catalogDiscounted),
                value: draft.discounted,
                onChanged: (value) => setState(
                  () => draft = (
                    order: draft.order,
                    discounted: value,
                    inStock: draft.inStock,
                    minPrice: draft.minPrice,
                    maxPrice: draft.maxPrice,
                  ),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.searchAvailable),
                value: draft.inStock,
                onChanged: (value) => setState(
                  () => draft = (
                    order: draft.order,
                    discounted: draft.discounted,
                    inStock: value,
                    minPrice: draft.minPrice,
                    maxPrice: draft.maxPrice,
                  ),
                ),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, draft),
                child: Text(l10n.catalogApply),
              ),
              if (draft != defaultCatalogOptions)
                TextButton(
                  onPressed: () =>
                      Navigator.pop(context, defaultCatalogOptions),
                  child: Text(l10n.catalogReset),
                ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted || picked == null) return;
    onChanged(picked);
  }

  Future<void> _price(BuildContext context) async {
    final picked = await showModalBottomSheet<CatalogOptions>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _PriceSheet(options: options),
    );
    if (context.mounted && picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cheapest = options.order == CatalogOrder.cheapest;
    final otherFilters =
        options.discounted ||
        options.inStock ||
        (!cheapest && options.order != CatalogOrder.standard);
    final hasPrice = options.minPrice != null || options.maxPrice != null;
    final range =
        '${Uzs.groupDigits(options.minPrice?.toString() ?? "0")} – ${options.maxPrice == null ? "∞" : Uzs.groupDigits(options.maxPrice.toString())}';
    Widget chip(
      String id,
      String label,
      IconData icon,
      bool active,
      VoidCallback action,
    ) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        selected: active,
        child: OutlinedButton.icon(
          key: ValueKey('household-filter-$id'),
          style: OutlinedButton.styleFrom(
            backgroundColor: active ? XozmakTheme.soft : Colors.white,
            foregroundColor: active
                ? XozmakTheme.ink
                : AppColors.lightTextPrimary,
            side: BorderSide(
              color: active ? XozmakTheme.primary : AppColors.lightBorder,
            ),
            shape: const StadiumBorder(),
            minimumSize: const Size(48, 36),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          onPressed: action,
          icon: Icon(icon, size: 17),
          label: Text(label),
        ),
      ),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          chip(
            'cheapest',
            l10n.catalogCheapest,
            Icons.arrow_downward_rounded,
            cheapest,
            () => onChanged(
              options.withOrder(
                cheapest ? CatalogOrder.standard : CatalogOrder.cheapest,
              ),
            ),
          ),
          chip(
            'price',
            hasPrice ? range : l10n.catalogPrice,
            Icons.tune_rounded,
            hasPrice,
            () => _price(context),
          ),
          chip(
            'sort',
            l10n.catalogFilters,
            Icons.tune_rounded,
            otherFilters,
            () => _sort(context),
          ),
          if (options != defaultCatalogOptions)
            IconButton(
              tooltip: l10n.catalogReset,
              onPressed: () => onChanged(defaultCatalogOptions),
              icon: const Icon(Icons.close_rounded),
            ),
          ...trailing,
        ],
      ),
    );
  }
}

class _PriceSheet extends StatefulWidget {
  const _PriceSheet({required this.options});
  final CatalogOptions options;

  @override
  State<_PriceSheet> createState() => _PriceSheetState();
}

class _PriceSheetState extends State<_PriceSheet> {
  late int? min = widget.options.minPrice;
  late int? max = widget.options.maxPrice;
  late final _minInput = TextEditingController(text: min?.toString());
  late final _maxInput = TextEditingController(text: max?.toString());

  @override
  void dispose() {
    _minInput.dispose();
    _maxInput.dispose();
    super.dispose();
  }

  void _setRange(int? low, int? high) {
    setState(() {
      min = low;
      max = high;
      _minInput.text = low?.toString() ?? '';
      _maxInput.text = high?.toString() ?? '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final invalid = min != null && max != null && min! > max!;
    Widget input(
      String label,
      TextEditingController controller,
      ValueChanged<int?> change,
    ) => TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(12),
      ],
      decoration: InputDecoration(labelText: label),
      onChanged: (value) => setState(() => change(int.tryParse(value))),
    );
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${l10n.catalogPrice}, ${Uzs.suffix}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (low, high, label) in [
                (null, 50000, '≤ 50 000'),
                (50000, 100000, '50 000 – 100 000'),
                (100000, 250000, '100 000 – 250 000'),
                (250000, null, '≥ 250 000'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: min == low && max == high,
                  onSelected: (on) =>
                      on ? _setRange(low, high) : _setRange(null, null),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: input(l10n.catalogPriceMin, _minInput, (v) => min = v),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: input(l10n.catalogPriceMax, _maxInput, (v) => max = v),
              ),
            ],
          ),
          if (invalid)
            Text(
              l10n.catalogInvalidRange,
              style: const TextStyle(color: AppColors.danger),
            ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: invalid
                ? null
                : () => Navigator.pop(context, (
                    order: widget.options.order,
                    discounted: widget.options.discounted,
                    inStock: widget.options.inStock,
                    minPrice: min,
                    maxPrice: max,
                  )),
            child: Text(l10n.catalogApply),
          ),
        ],
      ),
    );
  }
}
