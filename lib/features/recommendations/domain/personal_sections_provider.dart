import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/network/json_read.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/storage/account_scope.dart';
import '../../../core/store_scope/store_type.dart';
import '../../catalog/data/product_models.dart';
import '../../store/data/store_models.dart';

/// Do'kon sahifasidagi shaxsiy bo'limlar: «Siz uchun», «… ga o'xshashlar»,
/// «Yaqinda ko'rganlaringiz», «Savatingiz bilan birga olinadi».
///
/// `GET /recommendations/sections/?store_type=…` — server har mijoz uchun
/// alohida hisoblaydi (keshlanmaydi). Xato yoki eski backend — bo'sh ro'yxat:
/// shaxsiy bo'limlar sahifani hech qachon to'sib qo'ymaydi.
final personalSectionsProvider = FutureProvider.autoDispose
    .family<List<ProductSection>, StoreType>((ref, storeType) async {
      // Til yoki akkaunt almashsa — qayta so'raladi.
      ref
        ..watch(apiLangProvider)
        ..watch(accountScopeProvider);
      try {
        final raw = await ref
            .watch(apiClientProvider)
            .get(Api.recoSections, query: {'store_type': storeType.wire});
        return parsePersonalSections(raw);
      } on Object {
        return const [];
      }
    }, retry: (_, _) => null);

List<ProductSection> parsePersonalSections(Object? raw) {
  final sections = <ProductSection>[];
  final list = JsonRead.map(raw)?['sections'];
  if (list is! List) return sections;
  for (final item in list) {
    if (item is! Map<String, dynamic>) continue;
    final products = JsonRead.list(
      item['products'],
      ProductSummary.fromJson,
    ).where((product) => product.isAvailableForBrowsing).toList();
    final title = JsonRead.string(item['title']);
    final kind = JsonRead.string(item['kind']);
    if (products.length < 2 || title.isEmpty || kind.isEmpty) continue;
    sections.add(
      ProductSection(
        id: '${ProductSection.personalPrefix}$kind',
        title: title,
        subtitle: JsonRead.string(item['subtitle']),
        products: products,
      ),
    );
  }
  return sections;
}

/// Shaxsiy va vitrina bo'limlarini bitta tartibga keltiradi: birinchi shaxsiy
/// bo'lim («Siz uchun») eng tepada, keyin ikkita vitrina bo'limi (mavsum),
/// so'ng qolgan shaxsiy va qolgan vitrina bo'limlari.
List<ProductSection> mergeStoreSections(
  List<ProductSection> personal,
  List<ProductSection> landing,
) {
  if (personal.isEmpty) return landing;
  return [
    personal.first,
    ...landing.take(2),
    ...personal.skip(1),
    ...landing.skip(2),
  ];
}
