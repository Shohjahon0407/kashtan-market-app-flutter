import '../../catalog/data/product_models.dart';

enum DishOrder { standard, cheapest, expensive }

bool canOrderDish(ProductSummary dish) =>
    dish.isPurchasable && !dish.isSoldOut && !dish.inReview;

// Price sort and the label must always refer to the same purchasable SKU.
({String price, bool from}) menuPrice(
  ProductSummary dish, {
  bool exact = false,
}) {
  final sizes = dish.sizeGroup?.sizes;
  if (exact || sizes == null) return (price: dish.price, from: false);
  final prices = sizes.where((s) => s.isOrderable).map((s) => s.price).toList();
  if (prices.isEmpty) return (price: dish.price, from: false);
  prices.sort((a, b) => _amount(a).compareTo(_amount(b)));
  return (
    price: prices.first,
    from: _amount(prices.first) != _amount(prices.last),
  );
}

num _amount(String raw) => num.tryParse(raw) ?? 0;

List<ProductSummary> orderDishes(
  List<ProductSummary> dishes,
  DishOrder order, {
  required bool onlyAvailable,
  bool exact = false,
}) {
  final visible = onlyAvailable ? dishes.where(canOrderDish).toList() : dishes;
  if (order == DishOrder.standard) return visible;
  final rows = [
    for (final (index, dish) in visible.indexed)
      (
        index: index,
        dish: dish,
        available: canOrderDish(dish),
        price: _amount(menuPrice(dish, exact: exact).price),
      ),
  ];
  rows.sort((a, b) {
    if (a.available != b.available) return a.available ? -1 : 1;
    final byPrice = a.price.compareTo(b.price);
    if (byPrice == 0) return a.index.compareTo(b.index);
    return order == DishOrder.cheapest ? byPrice : -byPrice;
  });
  return [for (final row in rows) row.dish];
}
