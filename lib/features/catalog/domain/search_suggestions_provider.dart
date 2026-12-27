import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/network/json_read.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/store_scope/store_type.dart';

/// Qidiruv ochilganda (hali yozilmasdan) ko'rsatiladigan tavsiyalar.
class SearchSuggestions {
  const SearchSuggestions({
    this.popular = const [],
    this.collections = const [],
  });

  /// Boshqa mijozlar ko'p qidirgan so'zlar.
  final List<String> popular;

  /// Faol mavsumiy vitrina bo'limlari: (id, sarlavha).
  final List<({String id, String title})> collections;

  bool get isEmpty => popular.isEmpty && collections.isEmpty;

  static SearchSuggestions fromJson(Object? raw) {
    final map = JsonRead.map(raw);
    if (map == null) return const SearchSuggestions();
    final collections = <({String id, String title})>[];
    final rawCollections = map['collections'];
    final rawPopular = map['popular'];
    for (final item in rawCollections is List ? rawCollections : const []) {
      if (item is! Map<String, dynamic>) continue;
      final id = JsonRead.string(item['id']);
      final title = JsonRead.string(item['title']);
      if (id.isNotEmpty && title.isNotEmpty) {
        collections.add((id: id, title: title));
      }
    }
    return SearchSuggestions(
      popular: [
        for (final item in rawPopular is List ? rawPopular : const [])
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ],
      collections: collections,
    );
  }
}

/// `GET /catalog/search/suggestions/?store_type=…`. Xato yoki eski backend —
/// bo'sh: qidiruv ekrani tavsiyasiz ham ishlaydi.
final searchSuggestionsProvider = FutureProvider.autoDispose
    .family<SearchSuggestions, StoreType?>((ref, storeType) async {
      ref.watch(apiLangProvider);
      try {
        final raw = await ref
            .watch(apiClientProvider)
            .get(
              Api.searchSuggestions,
              query: {'store_type': ?storeType?.wire},
            );
        return SearchSuggestions.fromJson(raw);
      } on Object {
        return const SearchSuggestions();
      }
    }, retry: (_, _) => null);
