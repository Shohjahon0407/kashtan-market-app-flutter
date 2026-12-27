import '../../../core/network/api_failure.dart';
import '../../../core/network/json_read.dart';
import '../../../core/store_scope/store_type.dart';
import '../../checkout/data/checkout_models.dart';

class PaymentCapabilities {
  const PaymentCapabilities({
    this.stores = const {},
    this.productionReady = false,
    this.productionReadyByStore,
  });

  factory PaymentCapabilities.fromJson(Map<String, dynamic> json) {
    final values = JsonRead.map(json['payme']) ?? const <String, dynamic>{};
    final ready = JsonRead.map(json['payme_production_ready_by_store']);
    return PaymentCapabilities(
      stores: {
        for (final entry in values.entries) entry.key: entry.value == true,
      },
      productionReady: json['payme_production_ready'] == true,
      productionReadyByStore:
          json.containsKey('payme_production_ready_by_store')
          ? {
              for (final entry in (ready ?? {}).entries)
                entry.key: entry.value == true,
            }
          : null,
    );
  }

  final Map<String, bool> stores;
  final bool productionReady;
  final Map<String, bool>? productionReadyByStore;

  bool allowsPayme(StoreType store, {required bool allowSandbox}) {
    if (stores[store.wire] != true) return false;
    if (allowSandbox) return true;
    final ready = productionReadyByStore;
    // Older backends reported production readiness only for Xozmak.
    return ready == null
        ? store == StoreType.household && productionReady
        : ready[store.wire] == true;
  }
}

/// To'lov provayderi. Hozircha faqat Payme; kelajakda `click` qo'shiladi.
enum PaymentProvider {
  payme('payme');

  const PaymentProvider(this.wire);

  final String wire;
}

/// Checkout'da tanlanadigan to'lov usuli.
///
/// Wire qiymati fulfillment'ga bog'liq: naqd yo'lida backend hozir o'zi
/// hisoblaydigan qiymatning AYNAN o'zi yuboriladi, shuning uchun bu yo'lda
/// hech qanday farq yuzaga kelmaydi.
enum PaymentMethod {
  payme,
  cash;

  String wireFor(FulfillmentType fulfillmentType) => switch (this) {
    PaymentMethod.payme => 'payme',
    PaymentMethod.cash =>
      fulfillmentType == FulfillmentType.delivery
          ? 'cash_to_courier'
          : 'pay_at_store',
  };
}

/// Buyurtmaning to'lov holati (backend `payment_status` qiymatlari).
enum PaymentStatus {
  pending('pending'),
  paid('paid'),
  failed('failed'),
  cancelled('cancelled'),
  refundPending('refund_pending'),
  refunded('refunded'),
  unknown('');

  const PaymentStatus(this.wire);

  final String wire;

  static PaymentStatus fromWire(String? value) {
    if (value == 'unpaid') return PaymentStatus.pending;
    for (final status in PaymentStatus.values) {
      if (status != PaymentStatus.unknown && status.wire == value) {
        return status;
      }
    }
    return PaymentStatus.unknown;
  }
}

/// `POST /payments/payme/create/` javobi.
class PaymePaymentCreateResult {
  const PaymePaymentCreateResult({
    required this.paymentId,
    required this.paymentUrl,
    required this.status,
  });

  factory PaymePaymentCreateResult.fromJson(Map<String, dynamic> json) {
    final paymentUrl = JsonRead.string(json['payment_url']);
    final status = PaymentStatus.fromWire(JsonRead.string(json['status']));
    if (paymentUrl.isEmpty &&
        !const {
          PaymentStatus.paid,
          PaymentStatus.cancelled,
          PaymentStatus.refundPending,
          PaymentStatus.refunded,
        }.contains(status)) {
      throw const UnknownFailure.malformed("Payme javobida payment_url yo'q");
    }
    return PaymePaymentCreateResult(
      paymentId: JsonRead.string(json['payment_id']),
      paymentUrl: paymentUrl,
      status: status,
    );
  }

  final String paymentId;
  final String paymentUrl;
  final PaymentStatus status;
}
