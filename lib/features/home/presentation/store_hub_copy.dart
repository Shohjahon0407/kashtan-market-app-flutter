import '../../../core/store_scope/store_type.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../data/home_models.dart';

/// The meat shop does not stock chicken. Local copy avoids advertising the
/// old assortment even when a cached hub response still mentions it.
String storeHubSubtitle(StoreHubItem item, AppLocalizations l10n) =>
    item.storeType == StoreType.meat
    ? l10n.storeMeatAssortment
    : item.subtitle.trim();
