import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/store_scope/store_type.dart';
import 'cart_controller.dart';

final homeCartLineCountProvider = Provider.autoDispose<int>((ref) {
  final overview = ref.watch(cartCountsProvider);
  final counts = overview.value;
  if (counts == null) {
    return overview.hasValue
        ? ref.watch(mainCartOverviewProvider).lineCount
        : 0;
  }
  return counts.values.fold(0, (a, b) => a + b);
});

/// Do'kon savatlarini bitta UI snapshotida ko'rsatadi.
///
/// Backenddagi savatlar baribir `store_type` bo'yicha mustaqil. Bu provider
/// faqat mavjud family providerlarni agregatsiya qiladi va yangi API kontrakt
/// yaratmaydi.
class MainCartOverviewState {
  const MainCartOverviewState(this.carts);

  final Map<StoreType, AsyncValue<CartState>> carts;

  int get totalQuantity => carts.values.fold<int>(
    0,
    (total, cart) => total + (cart.value?.cart.totalQuantity ?? 0),
  );

  // Grams, kilograms and pieces must not be summed for the global badge.
  int get lineCount => carts.values.fold<int>(
    0,
    (sum, state) => sum + (state.value?.cart.items.length ?? 0),
  );

  bool get hasAnyItem => totalQuantity > 0;

  bool get isSettled => carts.values.every((cart) => cart is AsyncData);
}

final mainCartOverviewProvider = Provider.autoDispose<MainCartOverviewState>((
  ref,
) {
  return MainCartOverviewState({
    for (final storeType in StoreType.values)
      storeType: ref.watch(cartControllerProvider(storeType)),
  });
});
