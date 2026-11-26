import '../../../generated/l10n/app_localizations.dart';
import '../data/checkout_models.dart';
import 'widgets/checkout_delivery_map.dart';

const outsideDeliveryRadiusReason = 'outside_delivery_radius';
const deliveryTariffUnavailableReason = 'delivery_tariff_unavailable';

/// Customer text for a rejected delivery estimate. The delivery boundary is
/// the serving branch radius, so `outside_delivery_radius` names it in km;
/// without a usable radius the server's own message is shown. Other reasons
/// keep the caller's screen-specific [fallback].
String deliveryEstimateMessage(
  DeliveryEstimate? estimate,
  AppLocalizations l10n, {
  required String fallback,
}) {
  switch (estimate?.reasonCode) {
    case outsideDeliveryRadiusReason:
      final radius = estimate!.coverageRadiusKm;
      if (radius != null && radius.isFinite && radius > 0) {
        return l10n.checkoutOutsideRadius(deliveryRadiusLabel(radius));
      }
      final detail = estimate.detail.trim();
      return detail.isNotEmpty ? detail : l10n.cartDeliveryNotAvailable;
    case deliveryTariffUnavailableReason:
      return l10n.checkoutTariffUnavailable;
    default:
      return fallback;
  }
}
