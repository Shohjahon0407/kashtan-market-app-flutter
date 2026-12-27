import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../generated/l10n/app_localizations.dart';
import '../data/checkout_models.dart';
import '../domain/address_place_name.dart';

extension UserAddressDisplay on UserAddress {
  int get addressKind => switch (title.trim().toLowerCase()) {
    'uy' || 'уй' || 'дом' => 0,
    'ishxona' || 'ишхона' || 'работа' => 1,
    _ => 2,
  };
  IconData get addressIcon => switch (addressKind) {
    0 => Icons.home_rounded,
    1 => Icons.work_rounded,
    _ => Icons.location_on_rounded,
  };

  /// Ekranda ko'rsatiladigan nom.
  ///
  /// Manzil nomi IXTIYORIY — foydalanuvchi faqat xaritadan nuqta tanlashi
  /// yetarli. Bo'sh nom o'rniga umumiy yozuv ko'rsatiladi (bazaga yozilmaydi).
  String displayTitle(AppLocalizations l10n) =>
      title.trim().isEmpty ? l10n.addressUnnamed : title.trim();

  /// Kiritilgan ko'cha/uy matni (bo'lmasa bo'sh).
  String get typedAddress => [
    district,
    neighborhood,
    street,
    house,
    if (apartment.isNotEmpty) apartment,
  ].where((part) => part.trim().isNotEmpty).join(', ');

  /// Faqat xaritadan nuqta tanlangan manzil (ko'cha matni yo'q).
  PlacePoint? get mapOnlyPoint =>
      typedAddress.isEmpty && latitude != null && longitude != null
      ? placePoint(latitude!, longitude!)
      : null;
}

/// Manzil qatori: kiritilgan ko'cha matni, bo'lmasa xaritadan aniqlangan joy
/// nomi ("Karakalpak, Parkent"), u ham bo'lmasa "Xaritada belgilangan joy".
/// Foydalanuvchiga hech qachon xom koordinata ko'rsatilmaydi.
///
/// [trailing] — qator oxiriga qo'shiladigan qismlar (masalan masofa).
class AddressLineText extends ConsumerWidget {
  const AddressLineText(
    this.address, {
    this.trailing = const [],
    this.style,
    this.maxLines,
    this.overflow,
    super.key,
  });

  final UserAddress address;
  final List<String> trailing;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Text(
    [
      addressLine(context, ref, address),
      ...trailing,
    ].where((part) => part.trim().isNotEmpty).join(' · '),
    style: style,
    maxLines: maxLines,
    overflow: overflow,
  );
}

/// [AddressLineText] matni (Text bo'lmagan joylar uchun).
String addressLine(BuildContext context, WidgetRef ref, UserAddress address) =>
    address.placeLabel(ref, AppLocalizations.of(context));

extension UserAddressPlaceLabel on UserAddress {
  /// Ko'cha matni → xaritadan aniqlangan joy nomi → "Xaritada belgilangan
  /// joy". Build ichida chaqiriladi (joy nomi kelganda qayta chiziladi).
  String placeLabel(WidgetRef ref, AppLocalizations l10n) {
    final typed = typedAddress;
    if (typed.isNotEmpty) return typed;
    final point = mapOnlyPoint;
    if (point == null) return title.trim();
    return ref.watch(addressPlaceNameProvider(point)).value ??
        l10n.addressPinnedOnMap;
  }
}

/// "Do'kondan 4,2 km" — server hisoblagan yetkazish masofasi.
String? distanceFromStoreLabel(AppLocalizations l10n, String? distanceKm) {
  final distance = distanceLabel(l10n, distanceKm);
  return distance == null ? null : l10n.addressDistanceFromStore(distance);
}

/// Masofa matni: 1 km dan kam bo'lsa metrda ("120 m" — "0,0 km" emas),
/// 10 km gacha bir xona kasr ("4,2 km"), undan ko'pi butun ("13 km").
String? distanceLabel(AppLocalizations l10n, String? distanceKm) {
  final km = double.tryParse(distanceKm?.trim() ?? '');
  if (km == null || !km.isFinite || km < 0) return null;
  if (km < 1) {
    // 10 m ga yaxlitlanadi; juda yaqin nuqta ham "10 m" (0 m emas).
    final meters = ((km * 1000) / 10).round() * 10;
    return l10n.distanceMeters(meters < 10 ? 10 : meters);
  }
  return l10n.distanceKm(
    km < 10
        ? km.toStringAsFixed(1).replaceAll('.', ',')
        : km.round().toString(),
  );
}
