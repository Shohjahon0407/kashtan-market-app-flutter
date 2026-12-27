import '../../generated/l10n/app_localizations.dart';
import '../network/api_failure.dart';
import '../network/json_read.dart';
import '../ui/formatters/weight.dart';

/// [ApiFailure] → foydalanuvchiga ko'rsatiladigan matn.
///
/// Texnik sabablar va xom javoblar hech qaysi build'da customer UI'ga
/// chiqarilmaydi. Ular [ApiFailure.message] va diagnostika loglarida qoladi.
/// Ma'lum sabablar tarjima qilinadi, noma'lumlari xavfsiz umumiy matn oladi.
extension ApiFailureL10n on ApiFailure {
  /// Foydalanuvchiga ko'rsatiladigan matn.
  ///
  /// Debug hamda release'da bir xil, faqat foydalanuvchi uchun matn.
  String localize(AppLocalizations l10n) => _localize(l10n);

  String _localize(AppLocalizations l10n) => switch (this) {
    NetworkFailure(isTimeout: true) => l10n.errorNetworkSlow,
    NetworkFailure() => l10n.errorNetwork,
    CancelledFailure() => '',
    UnauthorizedFailure() => l10n.errorSessionExpired,
    ForbiddenFailure() => l10n.errorForbidden,
    NotFoundFailure() => l10n.errorNotFound,
    ServerFailure() => l10n.errorServer,
    ThrottledFailure(:final retryAfter) =>
      retryAfter == null
          ? l10n.errorThrottled
          : l10n.errorThrottledSeconds(retryAfter.inSeconds),
    AuthCodeFailure(:final code) => switch (code) {
      AuthErrorCode.otpCooldown => l10n.authErrorOtpCooldown,
      AuthErrorCode.otpHourLimit => l10n.authErrorOtpHourLimit,
      AuthErrorCode.otpInvalid => l10n.authErrorOtpInvalid,
      AuthErrorCode.otpExpired => l10n.authErrorOtpExpired,
      AuthErrorCode.otpAttemptsExhausted => l10n.authErrorOtpAttempts,
      AuthErrorCode.smsFailed => l10n.authErrorSmsFailed,
      AuthErrorCode.telegramUnavailable => l10n.authErrorTelegramUnavailable,
      AuthErrorCode.telegramLoginExpired => l10n.authErrorTelegramLoginExpired,
      AuthErrorCode.telegramLoginFailed => l10n.authErrorTelegramLoginFailed,
      AuthErrorCode.telegramPhoneRequired =>
        l10n.authErrorTelegramPhoneRequired,
      AuthErrorCode.telegramPhoneNotUz => l10n.authErrorTelegramPhoneNotUz,
      AuthErrorCode.accountBlocked => l10n.authErrorAccountBlocked,
      AuthErrorCode.invalidRefresh => l10n.errorSessionExpired,
      AuthErrorCode.notCourier => _fallback(l10n),
      AuthErrorCode.unknown => _fallback(l10n),
    },
    ValidationFailure(:final fields) => _localizeValidation(l10n, fields),
    UnknownFailure(:final isDiagnostic) =>
      isDiagnostic ? l10n.errorUnknown : _fallback(l10n),
  };

  String _localizeValidation(
    AppLocalizations l10n,
    Map<String, List<String>> fields,
  ) {
    // Ma'lum sabablar tarjima qilinadi, qolganlari xavfsiz umumiy matn oladi.
    if (fields.containsKey('phone_number')) return l10n.authErrorInvalidPhone;
    if (fields.containsKey('otp_code')) return l10n.authErrorOtpInvalid;
    final codes = fields['reason_code'] ?? const <String>[];
    return switch (codes.isEmpty ? '' : codes.first) {
      'store_unavailable' || 'product_unavailable' => l10n.cartUnavailable,
      'variant_unavailable' ||
      'variant_required' => l10n.cartVariantUnavailable,
      'addons_unavailable' => l10n.cartAddonsUnavailable,
      'delivery_price_changed' => l10n.promoChanged,
      'cart_changed' => l10n.checkoutCartChanged,
      'cart_empty' => l10n.checkoutAddProducts,
      'invalid_address' ||
      'address_not_found' ||
      'address_not_ready' => l10n.checkoutSelectAddress,
      'outside_delivery_radius' ||
      'delivery_unavailable' ||
      'delivery_branch_unavailable' => l10n.cartDeliveryNotAvailable,
      'delivery_tariff_unavailable' => l10n.checkoutTariffUnavailable,
      'stock_unavailable' => _stockUnavailable(l10n, fields),
      'weight_limit_exceeded' => _weightLimit(l10n, fields),
      'quantity_limit' => _quantityLimit(l10n, fields),
      'product_in_review' => l10n.productInReviewDetail,
      'order_cannot_cancel' => l10n.orderCancellationUnavailable,
      'payme_unavailable' => l10n.paymeUnavailable,
      // Bitta turdagi savatda faqat bitta do‘kon mahsuloti bo‘ladi.
      'cart_store_conflict' => l10n.cartStoreConflict,
      'pickup_requires_cashier' ||
      'pickup_branch_unavailable' => l10n.checkoutPickupUnavailable,
      _ => l10n.errorValidation,
    };
  }

  /// `available_quantity` — mijoz jami olishi mumkin bo'lgan qoldiq.
  String _stockUnavailable(
    AppLocalizations l10n,
    Map<String, List<String>> fields,
  ) {
    final available = JsonRead.nullableFloorInt(
      _first(fields, 'available_quantity'),
    );
    if (available == null) return l10n.cartStockUnavailable;
    return available > 0
        ? l10n.cartStockAvailableOnly(available)
        : l10n.productOutOfStockDetail;
  }

  String _weightLimit(AppLocalizations l10n, Map<String, List<String>> fields) {
    final kg = JsonRead.nullableDouble(_first(fields, 'max_weight_kg'));
    return kg != null && kg.isFinite && kg > 0
        ? l10n.cartWeightLimit(formatWeightKg(kg))
        : l10n.errorValidation;
  }

  String _quantityLimit(
    AppLocalizations l10n,
    Map<String, List<String>> fields,
  ) {
    final max = JsonRead.nullableFloorInt(_first(fields, 'max_quantity'));
    return max != null && max > 0
        ? l10n.cartQuantityLimit(max)
        : l10n.errorValidation;
  }

  static String? _first(Map<String, List<String>> fields, String key) {
    final values = fields[key];
    return values == null || values.isEmpty ? null : values.first;
  }

  String _fallback(AppLocalizations l10n) => l10n.errorUnknown;
}
