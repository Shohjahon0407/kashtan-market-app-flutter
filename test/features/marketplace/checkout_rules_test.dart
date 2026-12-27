import 'package:beshkashtan_customer/features/cart/data/cart_models.dart';
import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/checkout/data/checkout_models.dart';
import 'package:beshkashtan_customer/features/checkout/domain/checkout_rules.dart';
import 'package:flutter_test/flutter_test.dart';

ProductSummary product(String id, String storeId) => ProductSummary.fromJson({
  'id': id,
  'name': id,
  'price': '1000.00',
  'is_purchasable': true,
  'store_type': 'household',
  'store': {'id': storeId, 'name': storeId, 'store_type': 'household'},
  'variants': <Map<String, dynamic>>[],
});

CartData cart(List<ProductSummary> products) => CartData(
  id: 'cart-1',
  storeTypeWire: 'household',
  items: [
    for (var i = 0; i < products.length; i++)
      CartItem(
        id: 'item-$i',
        product: products[i],
        quantity: 1,
        selectedAddons: const [],
        note: '',
        subtotal: '1000.00',
      ),
  ],
  totalItems: products.length,
  totalQuantity: products.length,
  subtotal: '${products.length * 1000}.00',
);

void main() {
  test(
    'free delivery counts original fee for minimum but not payable total',
    () {
      final quote = DeliveryEstimate.fromJson({
        'available': true,
        'delivery_price': '0.00',
        'original_delivery_fee': '5000.00',
        'delivery_discount': '5000.00',
        'free_deliveries_remaining': 2,
      });
      expect(quote.minimumFee, '5000.00');
      expect(quote.remaining, 2);
      expect(quote.discounted, isTrue);
      expect(
        CheckoutRules.displayTotal(
          subtotal: '17000',
          fulfillment: FulfillmentType.delivery,
          estimate: quote,
        ),
        '17000.00',
      );
    },
  );
  test('display total uses exact money and only a resolved delivery fee', () {
    expect(
      CheckoutRules.displayTotal(
        subtotal: '180000',
        fulfillment: FulfillmentType.delivery,
        estimate: const DeliveryEstimate(
          available: true,
          detail: '',
          deliveryPrice: '5000',
        ),
      ),
      '185000.00',
    );
    expect(
      CheckoutRules.displayTotal(
        subtotal: '0.10',
        fulfillment: FulfillmentType.delivery,
        estimate: const DeliveryEstimate(
          available: true,
          detail: '',
          deliveryPrice: '0.20',
        ),
      ),
      '0.30',
    );
    expect(
      CheckoutRules.displayTotal(
        subtotal: '180000.01',
        fulfillment: FulfillmentType.pickup,
      ),
      '180000.01',
    );
    expect(
      CheckoutRules.displayTotal(
        subtotal: '180000',
        fulfillment: FulfillmentType.delivery,
      ),
      isNull,
    );
    expect(
      CheckoutRules.displayTotal(
        subtotal: '180000',
        fulfillment: FulfillmentType.delivery,
        estimate: const DeliveryEstimate(
          available: false,
          detail: '',
          deliveryPrice: '5000',
        ),
      ),
      isNull,
    );
    expect(
      CheckoutRules.displayTotal(
        subtotal: '180000',
        fulfillment: FulfillmentType.delivery,
        estimating: true,
        estimate: const DeliveryEstimate(
          available: true,
          detail: '',
          deliveryPrice: '5000',
        ),
      ),
      isNull,
    );
    expect(
      CheckoutRules.displayTotal(
        subtotal: 'bad',
        fulfillment: FulfillmentType.pickup,
      ),
      isNull,
    );
    expect(
      CheckoutRules.displayTotal(
        subtotal: '-100',
        fulfillment: FulfillmentType.pickup,
      ),
      isNull,
    );
  });
  const available = DeliveryEstimate(
    available: true,
    detail: '',
    deliveryPrice: '5000',
  );
  const unavailable = DeliveryEstimate(available: false, detail: 'uzoq');

  test('delivery address va available estimate bo‘lmasa submit bloklanadi', () {
    expect(
      CheckoutRules.canSubmit(
        fulfillmentType: FulfillmentType.delivery,
        addressId: null,
        estimate: available,
        isEstimating: false,
        pickupBranchId: null,
        pickupAllowed: true,
      ),
      isFalse,
    );
    expect(
      CheckoutRules.canSubmit(
        fulfillmentType: FulfillmentType.delivery,
        addressId: 'address-1',
        estimate: unavailable,
        isEstimating: false,
        pickupBranchId: null,
        pickupAllowed: true,
      ),
      isFalse,
    );
    expect(
      CheckoutRules.canSubmit(
        fulfillmentType: FulfillmentType.delivery,
        addressId: 'address-1',
        estimate: available,
        isEstimating: false,
        pickupBranchId: null,
        pickupAllowed: true,
      ),
      isTrue,
    );
  });

  test('pickup faqat bitta physical store va tanlangan filial bilan', () {
    final singleStore = cart([
      product('p-1', 'store-1'),
      product('p-2', 'store-1'),
    ]);
    final mixedStore = cart([
      product('p-1', 'store-1'),
      product('p-2', 'store-2'),
    ]);
    expect(CheckoutRules.pickupAllowed(singleStore), isTrue);
    expect(CheckoutRules.pickupAllowed(mixedStore), isFalse);
    expect(
      CheckoutRules.canSubmit(
        fulfillmentType: FulfillmentType.pickup,
        addressId: null,
        estimate: null,
        isEstimating: false,
        pickupBranchId: null,
        pickupAllowed: true,
      ),
      isFalse,
    );
    expect(
      CheckoutRules.canSubmit(
        fulfillmentType: FulfillmentType.pickup,
        addressId: null,
        estimate: null,
        isEstimating: false,
        pickupBranchId: 'branch-1',
        pickupAllowed: true,
      ),
      isTrue,
    );
    expect(
      CheckoutRules.canSubmit(
        fulfillmentType: FulfillmentType.pickup,
        addressId: null,
        estimate: null,
        isEstimating: false,
        pickupBranchId: 'branch-1',
        pickupAllowed: false,
      ),
      isFalse,
    );
  });

  StoreBranch branch(String id, {bool pickup = true, bool active = true}) =>
      StoreBranch.fromJson({
        'id': id,
        'name': id,
        'is_active': active,
        'is_pickup_available': pickup,
      });

  test('pickup branches require an active pickup (cashier) branch', () {
    expect(
      CheckoutRules.pickupBranches([
        branch('ok'),
        branch('no-cashier', pickup: false),
        branch('inactive', active: false),
      ]).map((b) => b.id),
      ['ok'],
    );
  });

  test('pickup option is hidden when the store has no pickup branch', () {
    final single = cart([product('p1', 's1')]);
    final mixed = cart([product('p1', 's1'), product('p2', 's2')]);
    bool show(
      CartData value,
      List<StoreBranch>? branches, {
      bool sel = false,
    }) => CheckoutRules.showPickupOption(
      cart: value,
      branches: branches,
      pickupSelected: sel,
    );

    expect(show(single, [branch('a')]), isTrue);
    expect(show(single, [branch('a', pickup: false)]), isFalse);
    expect(show(single, const []), isFalse);
    expect(show(single, [branch('a', pickup: false)], sel: true), isFalse);
    // Unknown (loading/failed): keep a chosen pickup visible for its retry UI.
    expect(show(single, null), isFalse);
    expect(show(single, null, sel: true), isTrue);
    // Mixed-store carts keep the disabled option with its explanation.
    expect(show(mixed, const []), isTrue);
  });

  group('buyurtma tugmasi nega yopiq', () {
    CartData withMinimum(
      String subtotal, {
      bool orderable = true,
      String? code,
    }) => CartData(
      id: 'cart-1',
      storeTypeWire: 'household',
      items: [
        CartItem(
          id: 'item-1',
          product: product('p1', 's1'),
          quantity: 1,
          selectedAddons: const [],
          note: '',
          subtotal: subtotal,
          isOrderable: orderable,
          unavailableReasonCode: code,
        ),
      ],
      totalItems: 1,
      totalQuantity: 1,
      subtotal: subtotal,
      minimumDeliveryOrderAmount: '20000',
    );
    DeliveryEstimate quote({
      bool available = true,
      String price = '5000',
      String? original,
      String reason = '',
    }) => DeliveryEstimate(
      available: available,
      detail: '',
      deliveryPrice: available ? price : null,
      originalFee: original,
      reasonCode: reason,
    );
    String? reason(
      CartData cart,
      DeliveryEstimate? estimate, {
      FulfillmentType fulfillment = FulfillmentType.delivery,
    }) => CheckoutRules.blockedReason(
      cart: cart,
      fulfillment: fulfillment,
      estimate: estimate,
    );

    test('to‘siq bo‘lmasa yoki narx hali noma’lum bo‘lsa — null', () {
      expect(reason(withMinimum('15000'), quote()), isNull);
      expect(reason(withMinimum('1000'), null), isNull);
    });

    test('minimal summa server hisoblaganidek: yetkazish narxi bilan', () {
      expect(
        reason(withMinimum('14999'), quote()),
        'minimum_delivery_order_not_met',
      );
      // Bepul yetkazishda ham asl narx hisobga olinadi.
      expect(
        reason(withMinimum('15000'), quote(price: '0', original: '5000')),
        isNull,
      );
    });

    test('manzilga yetkazib bo‘lmasa server sababi yoziladi', () {
      expect(
        reason(
          withMinimum('50000'),
          quote(available: false, reason: 'outside_delivery_radius'),
        ),
        'outside_delivery_radius',
      );
      expect(
        reason(withMinimum('50000'), quote(available: false)),
        'delivery_unavailable',
      );
    });

    test('sotuvda yo‘q mahsulot hamma sababdan oldin', () {
      final far = quote(available: false, reason: 'outside_delivery_radius');
      expect(
        reason(
          withMinimum('1000', orderable: false, code: 'out_of_stock'),
          far,
        ),
        'out_of_stock',
      );
      expect(
        reason(withMinimum('1000', orderable: false), null),
        'product_unavailable',
      );
    });

    test('olib ketishda manzil va minimal summa so‘ralmaydi', () {
      expect(
        reason(
          withMinimum('1000'),
          quote(available: false, reason: 'outside_delivery_radius'),
          fulfillment: FulfillmentType.pickup,
        ),
        isNull,
      );
    });
  });
}
