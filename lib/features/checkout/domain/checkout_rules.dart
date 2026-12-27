import '../../cart/data/cart_models.dart';
import '../data/checkout_models.dart';

/// Checkout 400 `reason_code` when pickup is chosen in a store without
/// cashier mode.
const pickupRequiresCashierReason = 'pickup_requires_cashier';

abstract final class CheckoutRules {
  static Set<String> physicalStoreIds(CartData cart) => cart.items
      .map((item) => item.product.store?.id)
      .whereType<String>()
      .where((id) => id.isNotEmpty)
      .toSet();

  static bool pickupAllowed(CartData cart) =>
      physicalStoreIds(cart).length == 1;

  /// Branches the customer may pick up from. The backend reports
  /// `is_pickup_available=false` for every branch of a store without cashier
  /// mode, so such a store yields an empty list.
  static List<StoreBranch> pickupBranches(Iterable<StoreBranch> branches) =>
      branches
          .where((branch) => branch.isActive && branch.isPickupAvailable)
          .toList();

  /// Whether the pickup option is shown at all. A multi-store cart keeps the
  /// (disabled) option with its explanation; a single-store cart whose store
  /// has no pickup branch hides it. While the branches are unknown
  /// (`branches == null`: loading or failed) an already chosen pickup stays
  /// visible so its retry UI is shown instead of the choice disappearing.
  static bool showPickupOption({
    required CartData cart,
    required List<StoreBranch>? branches,
    required bool pickupSelected,
  }) {
    if (!pickupAllowed(cart)) return true;
    if (branches == null) return pickupSelected;
    return pickupBranches(branches).isNotEmpty;
  }

  /// Presentation-only total. Never invent a zero delivery fee while the
  /// address/estimate is unresolved, and never use floating-point money.
  static String? displayTotal({
    required String subtotal,
    required FulfillmentType fulfillment,
    DeliveryEstimate? estimate,
    bool estimating = false,
  }) {
    BigInt? minor(String raw) {
      final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(raw.trim());
      if (match == null) return null;
      return BigInt.parse(match[1]!) * BigInt.from(100) +
          BigInt.parse((match[2] ?? '').padRight(2, '0'));
    }

    final products = minor(subtotal);
    if (products == null) return null;
    var shipping = BigInt.zero;
    if (fulfillment == FulfillmentType.delivery) {
      if (estimating ||
          estimate?.available != true ||
          estimate?.deliveryPrice == null) {
        return null;
      }
      final parsed = minor(estimate!.deliveryPrice!);
      if (parsed == null) return null;
      shipping = parsed;
    }
    final total = products + shipping;
    return '${total ~/ BigInt.from(100)}.${(total % BigInt.from(100)).toString().padLeft(2, '0')}';
  }

  /// Buyurtma tugmasi nega yopiq — «Faollik» hisoboti uchun. Nomlar
  /// serverning `reason_code`lari bilan bir xil. `null` — to'siq yo'q yoki
  /// narx hali noma'lum.
  static String? blockedReason({
    required CartData cart,
    required FulfillmentType fulfillment,
    required DeliveryEstimate? estimate,
  }) {
    final unavailable = cart.items.where((i) => !i.isOrderable).firstOrNull;
    if (unavailable != null) {
      return unavailable.unavailableReasonCode ?? 'product_unavailable';
    }
    if (fulfillment != FulfillmentType.delivery || estimate == null) {
      return null;
    }
    if (!estimate.available) {
      return estimate.reasonCode.isEmpty
          ? 'delivery_unavailable'
          : estimate.reasonCode;
    }
    return cart.meetsDeliveryMinimumIncluding(estimate.minimumFee)
        ? null
        : 'minimum_delivery_order_not_met';
  }

  static bool canSubmit({
    required FulfillmentType fulfillmentType,
    required String? addressId,
    required DeliveryEstimate? estimate,
    required bool isEstimating,
    required String? pickupBranchId,
    required bool pickupAllowed,
    CartData? cart,
  }) =>
      (cart?.isOrderable ?? true) &&
      switch (fulfillmentType) {
        FulfillmentType.delivery =>
          (cart?.meetsDeliveryMinimumIncluding(
                    !isEstimating && estimate?.available == true
                        ? estimate?.minimumFee
                        : null,
                  ) ??
                  true) &&
              addressId != null &&
              addressId.isNotEmpty &&
              estimate?.available == true &&
              estimate?.deliveryPrice != null &&
              displayTotal(
                    subtotal: cart?.subtotal ?? '0',
                    fulfillment: fulfillmentType,
                    estimate: estimate,
                    estimating: isEstimating,
                  ) !=
                  null &&
              !isEstimating,
        FulfillmentType.pickup =>
          pickupAllowed && pickupBranchId != null && pickupBranchId.isNotEmpty,
      };
}
