import '../../catalog/data/product_models.dart';
import 'dish_search.dart';
import 'dish_sizes.dart';
import 'restaurant_menu.dart';
import 'restaurant_menu_view.dart';

/// Stable public menu keys, independent of CRM titles and display language.
enum RestaurantCategory {
  osh('oshlar'),
  soup('shorvalar'),
  mains('asosiy-taomlar'),
  grill('shashliklar'),
  salad('salatlar'),
  bread('non-va-somsa'),
  drinks('ichimliklar'),
  desserts('shirinliklar'),
  other('boshqa-taomlar');

  const RestaurantCategory(this.path);
  final String path;
}

enum RestaurantDishGroup { halim, beshbarmoq }

class RestaurantBrowseSection {
  const RestaurantBrowseSection({
    required this.category,
    required this.dishes,
    required this.imageUrl,
    required this.extraGroups,
  });

  final RestaurantCategory category;
  final List<ProductSummary> dishes;
  final String? imageUrl;
  final Map<RestaurantDishGroup, List<ProductSummary>> extraGroups;
}

class RestaurantBrowse {
  RestaurantBrowse._(this.sections, this._legacy);

  factory RestaurantBrowse.fromMenu(RestaurantMenu menu) {
    final sources = {for (final item in menu.sourceCategories) item.id: item};
    final legacy = <String, RestaurantCategory>{};
    final dishes = <RestaurantCategory, List<ProductSummary>>{};
    final extraGroups = <RestaurantDishGroup, List<ProductSummary>>{};
    final covers = <RestaurantCategory, String>{};

    for (final source in menu.sourceCategories) {
      final kind = _kind(source, sources);
      final image = source.imageUrl?.trim();
      if (kind != _other && image != null && image.isNotEmpty) {
        covers.putIfAbsent(kind.category, () => image);
      }
    }

    final seen = <String>{};
    for (final dish in menu.dishes) {
      final source = dish.category;
      final kind = source == null ? _other : _kind(source, sources);
      if (source != null && source.id.isNotEmpty) {
        legacy[source.id] = kind.category;
        final parent = source.parentId;
        if (parent != null && parent.isNotEmpty) {
          legacy.putIfAbsent(parent, () => kind.category);
        }
      }
      if (!seen.add(dish.id)) continue;
      final subgroup = kind.subgroup;
      if (subgroup == null) {
        (dishes[kind.category] ??= []).add(dish);
      } else {
        (extraGroups[subgroup] ??= []).add(dish);
      }
    }

    final sections = <RestaurantBrowseSection>[];
    for (final category in RestaurantCategory.values) {
      final primary = dishes[category] ?? const <ProductSummary>[];
      final groups = category == RestaurantCategory.mains
          ? {
              for (final key in RestaurantDishGroup.values)
                key: ?extraGroups[key],
            }
          : const <RestaurantDishGroup, List<ProductSummary>>{};
      if (primary.isEmpty && groups.isEmpty) continue;
      final items = [...primary, for (final group in groups.values) ...group];
      sections.add(
        RestaurantBrowseSection(
          category: category,
          // O'lchamlar ("Oshlar" + "Osh kg" ham shu bo'limda) — bitta karta.
          dishes: _availableFirst(collapseSizes(primary)),
          imageUrl:
              covers[category] ??
              _availableFirst(items)
                  .map((item) => item.imageUrl?.trim())
                  .whereType<String>()
                  .where((url) => url.isNotEmpty)
                  .firstOrNull,
          extraGroups: {
            for (final entry in groups.entries)
              entry.key: _availableFirst(collapseSizes(entry.value)),
          },
        ),
      );
    }
    return RestaurantBrowse._(sections, legacy);
  }

  List<ProductSummary> pairings(Iterable<ProductSummary> cart) {
    final inCart = {for (final dish in cart) dishGroupKey(dish)};
    final ids = {for (final dish in cart) dish.id};
    final wanted = <RestaurantCategory>{};
    for (final section in sections) {
      bool matches(ProductSummary dish) =>
          inCart.contains(dishGroupKey(dish)) ||
          ids.contains(dish.id) ||
          (dish.sizeGroup?.sizes.any((size) => ids.contains(size.productId)) ??
              false);
      if (section.dishes.any(matches) &&
          const {
            RestaurantCategory.osh,
            RestaurantCategory.grill,
            RestaurantCategory.mains,
          }.contains(section.category)) {
        wanted.addAll([
          RestaurantCategory.salad,
          RestaurantCategory.bread,
          RestaurantCategory.drinks,
        ]);
      }
      if ((section.category == RestaurantCategory.soup &&
              section.dishes.any(matches)) ||
          section.extraGroups.values.any((list) => list.any(matches))) {
        wanted.addAll([RestaurantCategory.bread, RestaurantCategory.drinks]);
      }
    }
    final suggestions = <ProductSummary>[];
    for (final category in wanted) {
      final section = sections.where((s) => s.category == category).firstOrNull;
      final item = section?.dishes
          .where(
            (d) =>
                canOrderDish(d) &&
                !ids.contains(d.id) &&
                !inCart.contains(dishGroupKey(d)) &&
                !(d.sizeGroup?.sizes.any((s) => ids.contains(s.productId)) ??
                    false),
          )
          .firstOrNull;
      if (item != null && inCart.add(dishGroupKey(item))) suggestions.add(item);
    }
    return suggestions;
  }

  final List<RestaurantBrowseSection> sections;
  final Map<String, RestaurantCategory> _legacy;

  RestaurantBrowseSection? resolve(String? id) => sections
      .where(
        (section) =>
            section.category.path == id || section.category == _legacy[id],
      )
      .firstOrNull;
}

List<ProductSummary> _availableFirst(List<ProductSummary> dishes) => [
  ...dishes.where(_available),
  ...dishes.where((dish) => !_available(dish)),
];

bool _available(ProductSummary dish) =>
    dish.isPurchasable && !dish.isSoldOut && !dish.inReview;

typedef _Kind = ({RestaurantCategory category, RestaurantDishGroup? subgroup});

const _osh = (category: RestaurantCategory.osh, subgroup: null);
const _soup = (category: RestaurantCategory.soup, subgroup: null);
const _mains = (category: RestaurantCategory.mains, subgroup: null);
const _grill = (category: RestaurantCategory.grill, subgroup: null);
const _salad = (category: RestaurantCategory.salad, subgroup: null);
const _bread = (category: RestaurantCategory.bread, subgroup: null);
const _drinks = (category: RestaurantCategory.drinks, subgroup: null);
const _desserts = (category: RestaurantCategory.desserts, subgroup: null);
const _other = (category: RestaurantCategory.other, subgroup: null);
const _halim = (
  category: RestaurantCategory.mains,
  subgroup: RestaurantDishGroup.halim,
);
const _beshbarmoq = (
  category: RestaurantCategory.mains,
  subgroup: RestaurantDishGroup.beshbarmoq,
);

// Ofiyat's stable CRM IDs also work when landing or its translations fail.
const _ofiyatCategoryIds = <String, _Kind>{
  '78b3e1c7-45b7-4710-bdb4-028e2f72cd48': _osh,
  '7663af68-ac53-4ab0-a8ba-a34e3e59ccea': _soup,
  'eccca839-ea66-4cb6-a9b5-8fa29fc39a7a': _mains,
  '31d35522-bba8-4e71-ac8c-5aba627771a9': _mains,
  '5c40b138-e9ba-4488-87f5-1bc1bb82717c': _halim,
  '70799498-ee8f-44d3-85fc-699937d2eb8f': _beshbarmoq,
  '1899cbc5-8c97-4719-9d51-37ce047bef0e': _grill,
  '351fd442-43a5-4c0f-b34f-a57fc62fad23': _salad,
  'd8e1f93f-e7e4-48d2-9509-16a84f36655b': _bread,
  '9e7eb3fd-760a-4f5d-852f-47d5aa45acf2': _bread,
  'e7a9e854-157f-4a39-843a-c0fd2762a47e': _drinks,
  '6e50a743-2c9d-4b31-86e5-b8c9263b31fb': _drinks,
  '8d500331-58ff-4a49-bb31-347d60c3d308': _drinks,
  '84e38e39-f870-4a39-843a-c0fd2762a47e': _desserts,
  '5527ecc7-3f0c-436a-8825-881840d62b7b': _desserts,
  'e381877b-8c9e-4b22-8c12-2d87607bf6c1': _desserts,
};

_Kind _kind(ProductCategory source, Map<String, ProductCategory> sources) {
  final parentId = source.parentId;
  final parent = sources[parentId];
  return _ofiyatCategoryIds[source.id] ??
      _ofiyatCategoryIds[parentId] ??
      _named(sources[source.id] ?? source) ??
      (parent == null ? null : _named(parent)) ??
      _other;
}

// For staging/newly imported categories, use exact known names, not dish names.
_Kind? _named(ProductCategory source) => switch (normalizeDishText(
  source.canonicalName ?? source.name,
).replaceAll(RegExp(r'[^a-z0-9]'), '')) {
  'oshlar' || 'oshkg' || 'komplektosh' || 'plov' => _osh,
  '1taomlar' || 'shorvalar' || 'shorva' || 'supy' => _soup,
  '2taomlar' || 'asosiytaomlar' || 'baliq' || 'ryba' => _mains,
  'xalim' || 'halim' || 'xalm' => _halim,
  'beshbarmoq' || 'beshbarmak' => _beshbarmoq,
  'shashlik' || 'shashliklar' || 'shashlyki' => _grill,
  'salatlar' || 'salaty' => _salad,
  'choynon' || 'non' || 'somsa' || 'samsa' || 'khleb' => _bread,
  'ichimliklar' ||
  'salqinichimliklar' ||
  'choy' ||
  'kampot' ||
  'kompot' ||
  'qoshimchabar' ||
  'napitki' => _drinks,
  'shirinliklar' || 'muzqaymoq' || 'meva' || 'deserty' => _desserts,
  _ => null,
};
