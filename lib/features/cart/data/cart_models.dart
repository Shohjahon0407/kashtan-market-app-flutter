import 'dart:math' as math;

import '../../../core/network/json_read.dart';
import '../../catalog/data/product_models.dart';

/// Bitta savat qatoridagi eng katta miqdor (server `max_value=999`).
const maxCartLineQuantity = 999;

// Server (`apps/cart/limits.py`) bilan bir xil: shu birliklar grammda,
// qolgan hamma birlik kilogramm deb hisoblanadi.
const _gramUnitCodes = {'gr', 'g', 'gramm', 'gram', 'г', 'гр'};

/// Qator og'irligi grammda — chegarani kasr xatosisiz taqqoslash uchun.
int cartLineWeightGrams(String unitCode, int quantity) =>
    _gramUnitCodes.contains(unitCode.trim().toLowerCase())
    ? quantity
    : quantity * 1000;

/// Qator og'irligi kg da: `gr` birligi 1000 ga bo'linadi, qolgani kg.
double cartLineWeightKg(String unitCode, int quantity) =>
    cartLineWeightGrams(unitCode, quantity) / 1000;

/// Qator birligi: variant tanlangan bo'lsa uning birligi, aks holda
/// mahsulotniki (server `unit_symbol` qoidasi).
String cartLineUnitCode(ProductSummary product, ProductVariant? variant) {
  final variantUnit = variant?.unitCode.trim() ?? '';
  return variantUnit.isNotEmpty ? variantUnit : product.unitCode;
}

class SelectedAddon {
  const SelectedAddon({required this.id, this.name = '', this.price = '0'});

  factory SelectedAddon.fromJson(Map<String, dynamic> json) => SelectedAddon(
    id: JsonRead.string(json['id'] ?? json['option_id']),
    name: JsonRead.string(json['name']),
    price: JsonRead.string(json['price'], '0'),
  );

  final String id;
  final String name;
  final String price;

  Map<String, dynamic> toRequestJson() => {'id': id};
}

class CartConfiguration {
  const CartConfiguration({
    required this.productId,
    this.variantId,
    this.addons = const [],
    this.note = '',
  });

  final String productId;
  final String? variantId;
  final List<SelectedAddon> addons;
  final String note;

  String get identity {
    final addonIds = addons.map((addon) => addon.id).toList()..sort();
    return '$productId|${variantId ?? ''}|${addonIds.join(',')}|${note.trim()}';
  }
}

class CartItem {
  const CartItem({
    required this.id,
    required this.product,
    required this.quantity,
    required this.selectedAddons,
    required this.note,
    required this.subtotal,
    this.variant,
    this.isOrderable = true,
    this.unavailableReasonCode,
  });

  factory CartItem.fromJson(Map<String, dynamic> json) {
    final productJson =
        JsonRead.map(json['product']) ?? const <String, dynamic>{};
    final variantJson = JsonRead.map(json['variant']);
    return CartItem(
      isOrderable: json['is_orderable'] != false,
      unavailableReasonCode: json['unavailable_reason_code'] as String?,
      id: JsonRead.string(json['id']),
      product: ProductSummary.fromJson(productJson),
      variant: variantJson == null
          ? null
          : ProductVariant.fromJson(variantJson),
      quantity: JsonRead.integer(json['quantity'], 1),
      selectedAddons: JsonRead.list(
        json['selected_addons'],
        SelectedAddon.fromJson,
      ),
      note: JsonRead.string(json['note']),
      subtotal: json.containsKey('subtotal') && json['subtotal'] == null
          ? ''
          : JsonRead.string(json['subtotal'], '0'),
    );
  }

  final String id;
  final ProductSummary product;
  final ProductVariant? variant;
  final bool isOrderable;
  final String? unavailableReasonCode;
  final int quantity;
  final List<SelectedAddon> selectedAddons;
  final String note;
  final String subtotal;

  /// Bitta dona narxi (server qator jamidan, variant/qo'shimchalar bilan).
  String get unitPrice {
    final total = _parseMoneyMinor(subtotal);
    if (subtotal.isEmpty || quantity <= 0) return subtotal;
    return _formatMoneyMinor(total ~/ quantity);
  }

  /// Chegirmagacha qator jami (eski narx bo'yicha); chegirma bo'lmasa `null`.
  String? get originalSubtotal {
    final price = variant?.price ?? product.price;
    final old = variant != null ? variant!.oldPrice : product.oldPrice;
    if (old == null || subtotal.isEmpty) return null;
    final saving = _parseMoneyMinor(old) - _parseMoneyMinor(price);
    if (saving <= 0) return null;
    return _formatMoneyMinor(_parseMoneyMinor(subtotal) + saving * quantity);
  }

  String get configurationIdentity => CartConfiguration(
    productId: product.id,
    variantId: variant?.id,
    addons: selectedAddons,
    note: note,
  ).identity;

  CartItem copyWith({int? quantity, String? subtotal}) => CartItem(
    id: id,
    product: product,
    variant: variant,
    isOrderable: isOrderable,
    unavailableReasonCode: unavailableReasonCode,
    quantity: quantity ?? this.quantity,
    selectedAddons: selectedAddons,
    note: note,
    subtotal: subtotal ?? this.subtotal,
  );
}

class CartData {
  const CartData({
    required this.id,
    required this.storeTypeWire,
    required this.items,
    required this.totalItems,
    required this.totalQuantity,
    required this.subtotal,
    this.minimumDeliveryOrderAmount,
    this.revision,
    this.maxWeightKg,
    this.totalWeightKg = 0,
  });

  factory CartData.fromJson(Map<String, dynamic> json) => CartData(
    id: JsonRead.string(json['id']),
    storeTypeWire: JsonRead.string(json['store_type']),
    revision: (json['revision'] as num?)?.toInt(),
    items: JsonRead.list(json['items'], CartItem.fromJson),
    totalItems: JsonRead.integer(json['total_items']),
    totalQuantity: JsonRead.integer(json['total_quantity']),
    subtotal: json.containsKey('subtotal') && json['subtotal'] == null
        ? ''
        : JsonRead.string(json['subtotal'], '0'),
    minimumDeliveryOrderAmount: JsonRead.nullableString(
      json['minimum_delivery_order_amount'],
    ),
    maxWeightKg: _positiveKg(json['max_weight_kg']),
    totalWeightKg: _positiveKg(json['total_weight_kg']) ?? 0,
  );

  /// [maxWeightKg] — tozalangan savat ham do'kon chegarasini yo'qotmasin.
  factory CartData.empty(String storeTypeWire, {double? maxWeightKg}) =>
      CartData(
        id: '',
        storeTypeWire: storeTypeWire,
        items: const [],
        totalItems: 0,
        totalQuantity: 0,
        subtotal: '0',
        maxWeightKg: maxWeightKg,
      );

  final String id;
  final String storeTypeWire;
  final int? revision;
  bool get isOrderable => items.every((item) => item.isOrderable);
  final List<CartItem> items;
  final int totalItems;
  final int totalQuantity;
  final String subtotal;

  /// Null for older servers: do not invent a store-specific policy.
  final String? minimumDeliveryOrderAmount;

  /// Bir buyurtmadagi og'irlik chegarasi (go'sht do'koni: 10 kg);
  /// `null` — cheklov yo'q.
  final double? maxWeightKg;

  /// Oxirgi GET bo'yicha server hisoblagan jami og'irlik. Optimistik
  /// o'zgarishlar ham ko'rinsin deb chegaralar [items] dan hisoblanadi.
  final double totalWeightKg;

  /// Chegirmagacha mahsulotlar jami (Uzum'dagi "N tovar" qatori).
  String get originalSubtotal => _formatMoneyMinor(
    items.fold<int>(
      0,
      (sum, item) =>
          sum + _parseMoneyMinor(item.originalSubtotal ?? item.subtotal),
    ),
  );

  /// Eski narxlar bo'yicha jami chegirma (0 bo'lishi mumkin).
  String get discountTotal {
    final saving =
        _parseMoneyMinor(originalSubtotal) - _parseMoneyMinor(subtotal);
    return _formatMoneyMinor(saving > 0 ? saving : 0);
  }

  bool get hasDiscount => _parseMoneyMinor(discountTotal) > 0;

  bool get hasDeliveryMinimum =>
      _parseMoneyMinor(minimumDeliveryOrderAmount ?? '0') > 0;

  String get remainingForDelivery => deliveryMinimumRemaining();

  /// Only a confirmed server quote should be passed as deliveryFee. Without
  /// one, this is the conservative products-only remainder, not a guessed fee.
  String deliveryMinimumRemaining({String? deliveryFee}) {
    final remaining =
        _parseMoneyMinor(minimumDeliveryOrderAmount ?? '0') -
        _parseMoneyMinor(subtotal) -
        _parseMoneyMinor(deliveryFee ?? '0');
    return _formatMoneyMinor(remaining > 0 ? remaining : 0);
  }

  bool get meetsDeliveryMinimum => _parseMoneyMinor(remainingForDelivery) == 0;

  bool meetsDeliveryMinimumIncluding(String? deliveryFee) =>
      _parseMoneyMinor(deliveryMinimumRemaining(deliveryFee: deliveryFee)) == 0;

  int quantityForProduct(String productId) => items
      .where((item) => item.product.id == productId)
      .fold(0, (total, item) => total + item.quantity);

  /// Mahsulot uchun ma'lum eng kichik qoldiq. Katalog va savat nusxalari
  /// turli vaqtda olingan bo'lishi mumkin — ehtiyot uchun kichigi olinadi.
  /// `null` — do'kon qoldiqni hisobga olmaydi.
  int? stockLimitFor(ProductSummary product) {
    var limit = product.stockLeft;
    for (final item in items) {
      final left = item.product.stockLeft;
      if (item.product.id != product.id || left == null) continue;
      limit = limit == null ? left : math.min(limit, left);
    }
    return limit;
  }

  /// [line] dan tashqari qatorlarning jami og'irligi (kg).
  double weightKgExcluding(CartItem? line) =>
      _weightGramsExcluding(line) / 1000;

  int _weightGramsExcluding(CartItem? line) {
    final identity = line?.configurationIdentity;
    var grams = 0;
    for (final item in items) {
      if (item.configurationIdentity == identity) continue;
      grams += cartLineWeightGrams(
        cartLineUnitCode(item.product, item.variant),
        item.quantity,
      );
    }
    return grams;
  }

  /// Og'irlik chegarasi bo'yicha [line] (yoki yangi qator) uchun eng katta
  /// miqdor mahsulot birligida; `null` — savatda og'irlik chegarasi yo'q.
  int? maxQuantityByWeight(
    ProductSummary product, {
    ProductVariant? variant,
    CartItem? line,
  }) {
    final limitKg = maxWeightKg;
    if (limitKg == null) return null;
    final remaining = (limitKg * 1000).round() - _weightGramsExcluding(line);
    if (remaining <= 0) return 0;
    final unit = cartLineUnitCode(product, variant ?? line?.variant);
    return remaining ~/ cartLineWeightGrams(unit, 1);
  }

  /// Qatorga ruxsat etilgan eng katta miqdor: [maxCartLineQuantity], ombor
  /// qoldig'i (mahsulotning BARCHA qatorlari jami) va og'irlik chegarasi.
  /// [line] — o'zgarayotgan qator ("boshqa qatorlar"ga kirmaydi); yangi
  /// qatorda `null`. Kamaytirish bu chegaradan qat'i nazar har doim mumkin.
  int maxQuantityFor(
    ProductSummary product, {
    ProductVariant? variant,
    CartItem? line,
  }) {
    if (!product.isAvailableForBrowsing ||
        line?.isOrderable == false ||
        line?.product.isAvailableForBrowsing == false) {
      return 0;
    }
    var result = maxCartLineQuantity;
    final stock = stockLimitFor(product);
    if (stock != null) {
      final identity = line?.configurationIdentity;
      final others = items
          .where(
            (item) =>
                item.product.id == product.id &&
                item.configurationIdentity != identity,
          )
          .fold<int>(0, (total, item) => total + item.quantity);
      result = math.min(result, stock - others);
    }
    final byWeight = maxQuantityByWeight(product, variant: variant, line: line);
    if (byWeight != null) result = math.min(result, byWeight);
    return math.max(0, result);
  }

  /// [line] ni (yoki yangi qatorni) yana [by] taga oshirish mumkinmi.
  bool canIncrease(
    ProductSummary product, {
    ProductVariant? variant,
    CartItem? line,
    int by = 1,
  }) =>
      (line?.quantity ?? 0) + by <=
      maxQuantityFor(product, variant: variant, line: line);

  CartData replaceItem(CartItem replacement) {
    final updated = <CartItem>[
      for (final item in items) item.id == replacement.id ? replacement : item,
    ];
    return _withItems(updated);
  }

  CartData upsertItem(CartItem replacement) {
    final exists = items.any((item) => item.id == replacement.id);
    final updated = exists
        ? [
            for (final item in items)
              item.id == replacement.id ? replacement : item,
          ]
        : [...items, replacement];
    return _withItems(updated);
  }

  CartData removeItem(String itemId) {
    final updated = items.where((item) => item.id != itemId).toList();
    return _withItems(updated);
  }

  CartData _withItems(List<CartItem> updated) => copyWith(
    items: updated,
    totalItems: updated.length,
    totalQuantity: updated.fold<int>(0, (total, item) => total + item.quantity),
    subtotal: _formatMoneyMinor(
      updated.fold<int>(
        0,
        (total, item) => total + _parseMoneyMinor(item.subtotal),
      ),
    ),
  );

  CartData copyWith({
    List<CartItem>? items,
    int? totalItems,
    int? totalQuantity,
    String? subtotal,
  }) => CartData(
    id: id,
    storeTypeWire: storeTypeWire,
    items: items ?? this.items,
    totalItems: totalItems ?? this.totalItems,
    totalQuantity: totalQuantity ?? this.totalQuantity,
    subtotal: subtotal ?? this.subtotal,
    minimumDeliveryOrderAmount: minimumDeliveryOrderAmount,
    revision: revision,
    maxWeightKg: maxWeightKg,
    totalWeightKg: totalWeightKg,
  );
}

/// Musbat kg yoki `null` (yo'q, buzuq yoki ≤ 0 — server ham cheklov qo'ymaydi).
double? _positiveKg(Object? value) {
  final kg = JsonRead.nullableDouble(value);
  return kg != null && kg.isFinite && kg > 0 ? kg : null;
}

int _parseMoneyMinor(String raw) {
  final normalized = raw.trim().replaceAll(' ', '');
  if (normalized.isEmpty) return 0;
  final negative = normalized.startsWith('-');
  final unsigned = negative ? normalized.substring(1) : normalized;
  final parts = unsigned.split('.');
  final whole = int.tryParse(parts.first) ?? 0;
  final fractionRaw = parts.length > 1 ? parts[1] : '';
  final fraction = int.tryParse('${fractionRaw}00'.substring(0, 2)) ?? 0;
  final value = whole * 100 + fraction;
  return negative ? -value : value;
}

String _formatMoneyMinor(int value) {
  final negative = value < 0;
  final absolute = value.abs();
  final result =
      '${absolute ~/ 100}.${(absolute % 100).toString().padLeft(2, '0')}';
  return negative ? '-$result' : result;
}
