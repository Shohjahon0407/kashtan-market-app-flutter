part of '../restaurant_menu_screen.dart';

extension on DishOrder {
  String label(AppLocalizations l10n) => switch (this) {
    DishOrder.standard => l10n.catalogStandard,
    DishOrder.cheapest => l10n.catalogCheapest,
    DishOrder.expensive => l10n.catalogExpensive,
  };
}

final _compactProvider = NotifierProvider<_CompactMode, bool>(_CompactMode.new);

class _CompactMode extends Notifier<bool> {
  static const _key = 'ofiyat.compact';
  @override
  bool build() => ref.watch(prefsStoreProvider).getString(_key) == '1';

  Future<void> toggle() async {
    state = !state;
    try {
      await ref.read(prefsStoreProvider).setString(_key, state ? '1' : '0');
    } on Object {
      // The setting still applies for the current session.
    }
  }
}

final _historyProvider = NotifierProvider<_SearchHistory, List<String>>(
  _SearchHistory.new,
);

class _SearchHistory extends Notifier<List<String>> {
  @override
  List<String> build() {
    ref.watch(accountScopeProvider);
    return const [];
  }

  void remember(String value) {
    final text = value.trim();
    if (text.isEmpty) return;
    state = [
      text,
      ...state.where((old) => old.toLowerCase() != text.toLowerCase()).take(4),
    ];
  }

  void clear() => state = const [];
}

class _PriceRow extends StatefulWidget {
  const _PriceRow({
    super.key,
    required this.dish,
    required this.exact,
    required this.onOpen,
  });
  final ProductSummary dish;
  final bool exact;
  final ValueChanged<ProductSummary> onOpen;
  @override
  State<_PriceRow> createState() => _PriceRowState();
}

class _PriceRowState extends State<_PriceRow> {
  bool expanded = false;

  @override
  Widget build(BuildContext context) {
    final dish = widget.dish;
    final l10n = AppLocalizations.of(context);
    final sizes = dish.sizeGroup?.sizes ?? const <SizeOption>[];
    final ordered = [
      if (widget.exact) ...sizes.where((s) => s.productId == dish.id),
      ...sizes.where((s) => !widget.exact || s.productId != dish.id),
    ];
    final available = canOrderDish(dish);
    final text = Theme.of(context).textTheme;
    void open() => widget.onOpen(dish);
    if (sizes.isEmpty) {
      final stacked =
          MediaQuery.textScalerOf(context).scale(16) >= 22 ||
          MediaQuery.sizeOf(context).width < 340;
      final info = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            dishTitle(dish),
            style: text.titleSmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            Uzs.format(dish.price),
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      );
      final action = available
          ? SizedBox(
              width: 128,
              height: 48,
              child: RestaurantAddButton(dish: dish, onConfigure: open),
            )
          : Text(
              dish.isSoldOut ? l10n.productSoldOut : l10n.productUnavailable,
              textAlign: TextAlign.end,
            );
      return Material(
        color: Colors.white,
        child: InkWell(
          onTap: open,
          child: Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: OfiyatTheme.canvas)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [info, const SizedBox(height: 6), action],
                  )
                : Row(
                    children: [
                      Expanded(child: info),
                      const SizedBox(width: 10),
                      Flexible(fit: FlexFit.loose, child: action),
                    ],
                  ),
          ),
        ),
      );
    }
    return Material(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: open,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      dishTitle(dish),
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: OfiyatTheme.muted,
                  ),
                ],
              ),
            ),
          ),
          ...[
            for (final size in expanded ? ordered : ordered.take(3))
              InkWell(
                key: ValueKey('restaurant-price-size-${size.productId}'),
                onTap: size.isOrderable
                    ? () => widget.onOpen(dish.forSize(size))
                    : null,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(child: Text(size.label, style: text.bodyMedium)),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          size.isOrderable
                              ? Uzs.format(size.price)
                              : l10n.productSoldOut,
                          style: text.titleSmall?.copyWith(
                            color: size.isOrderable
                                ? OfiyatTheme.ink
                                : OfiyatTheme.muted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        size.isOrderable
                            ? Icons.add_circle_outline
                            : Icons.block,
                        size: 20,
                        color: size.isOrderable
                            ? OfiyatTheme.primary
                            : OfiyatTheme.muted,
                      ),
                    ],
                  ),
                ),
              ),
            if (sizes.length > 3)
              TextButton(
                onPressed: () => setState(() => expanded = !expanded),
                child: Text(
                  expanded
                      ? l10n.restaurantLess
                      : '${l10n.restaurantMore} ${sizes.length - 3}',
                ),
              ),
          ],
          const Divider(height: 1, indent: 16, endIndent: 16),
        ],
      ),
    );
  }
}

class _DelayedLoading extends StatefulWidget {
  const _DelayedLoading();
  @override
  State<_DelayedLoading> createState() => _DelayedLoadingState();
}

class _DelayedLoadingState extends State<_DelayedLoading> {
  late final Timer _delay;
  bool visible = false;
  @override
  void initState() {
    super.initState();
    _delay = Timer(
      const Duration(milliseconds: 150),
      () => setState(() => visible = true),
    );
  }

  @override
  void dispose() {
    _delay.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => visible
      ? const OrnamentLoading(key: ValueKey('restaurant-menu-loading'))
      : const SizedBox.shrink();
}
