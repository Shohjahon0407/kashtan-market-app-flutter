import '../../catalog/data/product_models.dart';
import 'dish_search.dart';

/// Taom o'lchamlari (0.7 / 1 porsiya / 1 kg) — backend `size_group`.
///
/// Har o'lcham alohida mahsulot bo'lib keladi (savatga aynan o'sha qo'shiladi);
/// menyuda esa bir guruh BITTA karta bo'lib ko'rinadi. Karta ko'rsatadigan
/// mahsulot — "vakil" (qarang [collapseSizes]).

/// Kartadagi nom: guruh nomi ("Achchiq osh"), guruhsiz taomda o'z nomi.
String dishTitle(ProductSummary dish) => dish.sizeGroup?.name ?? dish.name;

/// Savat qatoridagi nom: "Achchiq osh · 0.7 porsiya".
String dishLineName(ProductSummary dish) {
  final group = dish.sizeGroup;
  if (group == null) return dish.name;
  final label = group.label.trim();
  return label.isEmpty ? group.name : '${group.name} · $label';
}

/// Bir guruh ro'yxatlarda bir marta chiqishi uchun kalit.
String dishGroupKey(ProductSummary dish) => dish.sizeGroup?.id ?? dish.id;

/// Qidiruv: taom nomi, guruh nomi yoki o'lcham nomi bo'yicha.
bool dishMatchesQuery(ProductSummary dish, String query) {
  if (dishMatches(dish.name, query)) return true;
  final group = dish.sizeGroup;
  if (group == null) return false;
  if (dishMatches(group.name, query)) return true;
  return dishMatches('${group.name} ${group.label}', query);
}

bool _orderable(ProductSummary dish) =>
    dish.isPurchasable && !dish.isSoldOut && !dish.inReview;

/// Bir guruh a'zolarini bitta elementga yig'adi; tartib saqlanadi (guruh
/// birinchi uchragan joyida qoladi), guruhsiz taomlar o'zgarmaydi.
///
/// Vakil — shu ro'yxatdagi a'zolardan: asosiy o'lcham (sotuvda bo'lsa) →
/// `sizes` tartibida birinchi sotuvdagisi → asosiy o'lcham → birinchisi.
/// Shuning uchun karta faqat HAMMA o'lchami tugaganda "Tugadi" bo'ladi.
List<ProductSummary> collapseSizes(List<ProductSummary> dishes) {
  final members = <String, List<ProductSummary>>{};
  for (final dish in dishes) {
    final group = dish.sizeGroup;
    if (group != null) (members[group.id] ??= []).add(dish);
  }
  if (members.isEmpty) return dishes;

  final emitted = <String>{};
  final result = <ProductSummary>[];
  for (final dish in dishes) {
    final group = dish.sizeGroup;
    if (group == null) {
      result.add(dish);
    } else if (emitted.add(group.id)) {
      result.add(_representative(group, members[group.id]!));
    }
  }
  return result;
}

ProductSummary _representative(SizeGroup group, List<ProductSummary> present) {
  if (present.length == 1) return present.single;
  final byId = {for (final dish in present) dish.id: dish};
  final ordered = [
    for (final size in group.sizes) ?byId[size.productId],
    // `sizes` da yo'q a'zo (eski kesh) — oxirida.
    for (final dish in present)
      if (!group.sizes.any((size) => size.productId == dish.id)) dish,
  ];
  final main = byId[group.defaultProductId];
  if (main != null && _orderable(main)) return main;
  return ordered.where(_orderable).firstOrNull ?? main ?? ordered.first;
}
