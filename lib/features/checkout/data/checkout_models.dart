import '../../../core/network/json_read.dart';
import '../../store/data/store_models.dart';

class UserAddress {
  const UserAddress({
    required this.id,
    required this.title,
    required this.isDefault,
    this.district = '',
    this.neighborhood = '',
    this.street = '',
    this.house = '',
    this.apartment = '',
    this.landmark = '',
    this.latitude,
    this.longitude,
  });

  factory UserAddress.fromJson(Map<String, dynamic> json) => UserAddress(
    id: JsonRead.string(json['id']),
    title: JsonRead.string(json['title']),
    district: JsonRead.string(json['district']),
    neighborhood: JsonRead.string(json['neighborhood']),
    street: JsonRead.string(json['street']),
    house: JsonRead.string(json['house']),
    apartment: JsonRead.string(json['apartment']),
    landmark: JsonRead.string(json['landmark']),
    latitude: JsonRead.nullableDouble(json['latitude']),
    longitude: JsonRead.nullableDouble(json['longitude']),
    isDefault: JsonRead.boolean(json['is_default']),
  );

  final String id;
  final String title;
  final String district;
  final String neighborhood;
  final String street;
  final String house;
  final String apartment;
  final String landmark;
  final double? latitude;
  final double? longitude;
  final bool isDefault;

  String get formattedAddress {
    final legacyText = [
      district,
      neighborhood,
      street,
      house,
      if (apartment.isNotEmpty) apartment,
    ].where((part) => part.trim().isNotEmpty).join(', ');
    if (legacyText.isNotEmpty) return legacyText;
    if (latitude != null && longitude != null) {
      return '${latitude!.toStringAsFixed(6)}, '
          '${longitude!.toStringAsFixed(6)}';
    }
    return title;
  }

  Map<String, dynamic> toRequestJson() => {
    'title': title.trim(),
    'district': district,
    'neighborhood': neighborhood,
    'street': street,
    'house': house,
    'apartment': apartment,
    'landmark': landmark.trim(),
    'latitude': latitude,
    'longitude': longitude,
    'is_default': isDefault,
  };
}

class StoreBranch {
  const StoreBranch({
    required this.id,
    required this.store,
    required this.name,
    required this.address,
    required this.phone,
    required this.isPickupAvailable,
    required this.isActive,
    this.latitude,
    this.longitude,
  });

  factory StoreBranch.fromJson(Map<String, dynamic> json) {
    final store = JsonRead.map(json['store']) ?? const <String, dynamic>{};
    return StoreBranch(
      id: JsonRead.string(json['id']),
      store: StoreInfo.fromJson(store),
      name: JsonRead.string(json['name']),
      address: JsonRead.string(json['address']),
      phone: JsonRead.string(json['phone']),
      isPickupAvailable: JsonRead.boolean(json['is_pickup_available']),
      isActive: JsonRead.boolean(json['is_active'], fallback: true),
      latitude: JsonRead.nullableDouble(json['latitude']),
      longitude: JsonRead.nullableDouble(json['longitude']),
    );
  }

  final String id;
  final StoreInfo store;
  final String name;
  final String address;
  final String phone;
  final bool isPickupAvailable;
  final bool isActive;
  final double? latitude;
  final double? longitude;
}

class DeliveryCoverageBranch {
  const DeliveryCoverageBranch({
    required this.id,
    required this.name,
    this.latitude,
    this.longitude,
    this.radiusKm,
  });

  factory DeliveryCoverageBranch.fromJson(Map<String, dynamic> json) =>
      DeliveryCoverageBranch(
        id: JsonRead.string(json['id']),
        name: JsonRead.string(json['name']),
        latitude: JsonRead.nullableDouble(json['latitude']),
        longitude: JsonRead.nullableDouble(json['longitude']),
        radiusKm: JsonRead.nullableDouble(json['delivery_radius_km']),
      );
  final String id;
  final String name;
  final double? latitude;
  final double? longitude;
  final double? radiusKm;
  bool get hasCoordinates =>
      latitude != null &&
      longitude != null &&
      latitude!.isFinite &&
      longitude!.isFinite &&
      latitude!.abs() <= 90 &&
      longitude!.abs() <= 180;
  // Legacy radius metadata is still parsed for compatibility, not eligibility.
  bool get hasCoverage =>
      hasCoordinates &&
      radiusKm != null &&
      radiusKm!.isFinite &&
      radiusKm! >= 0.1 &&
      radiusKm! <= 100;
}

class DeliveryEstimate {
  const DeliveryEstimate({
    required this.available,
    required this.detail,
    this.distanceKm,
    this.deliveryPrice,
    this.originalFee,
    this.discount,
    this.remaining = 0,
    this.maxDistanceKm,
    this.branch,
    this.coverageRadiusKm,
    this.reasonCode = '',
  });

  factory DeliveryEstimate.fromJson(Map<String, dynamic> json) =>
      DeliveryEstimate(
        available: JsonRead.boolean(
          json['available'] ?? json['delivery_available'],
        ),
        distanceKm: JsonRead.nullableString(json['distance_km']),
        originalFee: JsonRead.nullableString(json['original_delivery_fee']),
        discount: JsonRead.nullableString(json['delivery_discount']),
        remaining: JsonRead.integer(json['free_deliveries_remaining']),
        deliveryPrice: JsonRead.nullableString(
          json['delivery_price'] ?? json['delivery_fee'],
        ),
        maxDistanceKm: JsonRead.nullableString(json['max_distance_km']),
        detail: JsonRead.string(json['detail'] ?? json['message']),
        branch: switch (JsonRead.map(json['branch'])) {
          final data? => DeliveryCoverageBranch.fromJson(data),
          _ => null,
        },
        coverageRadiusKm: JsonRead.nullableDouble(json['coverage_radius_km']),
        reasonCode: JsonRead.string(json['reason_code']),
      );

  final bool available;
  final String? distanceKm;
  final String? deliveryPrice;
  final String? originalFee, discount;
  final int remaining;
  String? get minimumFee => originalFee ?? deliveryPrice;
  bool get discounted => (double.tryParse(discount ?? '') ?? 0) > 0;
  final String? maxDistanceKm;
  final String detail;
  final DeliveryCoverageBranch? branch;
  final double? coverageRadiusKm;
  final String reasonCode;
}

enum FulfillmentType {
  delivery('delivery'),
  pickup('pickup');

  const FulfillmentType(this.wire);
  final String wire;
}
