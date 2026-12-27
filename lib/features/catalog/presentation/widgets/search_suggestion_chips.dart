import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/store_scope/store_type.dart';
import '../../domain/search_suggestions_provider.dart';

/// Qidiruv maydoni ostidagi tavsiyalar: mavsumiy bo'limlar va ko'p
/// qidirilgan so'zlar. Mijoz hali hech narsa yozmagan paytda ko'rinadi.
class SearchSuggestionChips extends ConsumerWidget {
  const SearchSuggestionChips({
    required this.storeType,
    required this.onQuery,
    required this.onCollection,
    super.key,
  });

  final StoreType storeType;
  final ValueChanged<String> onQuery;
  final void Function(String id, String title) onCollection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestions =
        ref.watch(searchSuggestionsProvider(storeType)).value ??
        const SearchSuggestions();
    if (suggestions.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      key: const ValueKey('search-suggestions'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final collection in suggestions.collections)
            ActionChip(
              key: ValueKey('search-suggestion-collection-${collection.id}'),
              avatar: Icon(Icons.ac_unit, size: 16, color: scheme.primary),
              label: Text(collection.title),
              onPressed: () => onCollection(collection.id, collection.title),
            ),
          for (final query in suggestions.popular)
            ActionChip(
              key: ValueKey('search-suggestion-$query'),
              avatar: const Icon(Icons.trending_up, size: 16),
              label: Text(query),
              onPressed: () => onQuery(query),
            ),
        ],
      ),
    );
  }
}
