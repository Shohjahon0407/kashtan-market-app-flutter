import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

enum DeviceLocationFailure {
  denied,
  deniedForever,
  serviceDisabled,
  timeout,
  stale,
  unavailable,
}

class DeviceLocationException implements Exception {
  const DeviceLocationException(this.reason);
  final DeviceLocationFailure reason;
}

typedef LocationAccessResolver = Future<void> Function();
typedef LocationSettingsOpener = Future<bool> Function({required bool gps});

final deviceLocationServiceProvider = Provider((_) => DeviceLocationService());
final addressLocationAccessProvider = Provider<LocationAccessResolver>(
  (ref) => ref.read(deviceLocationServiceProvider).prepare,
);

/// Re-check existing access after resume without opening another OS dialog.
final addressLocationStatusProvider = Provider<LocationAccessResolver>(
  (ref) => ref.read(deviceLocationServiceProvider).checkAccess,
);
final locationSettingsOpenerProvider = Provider<LocationSettingsOpener>(
  (_) =>
      ({required bool gps}) => gps
      ? Geolocator.openLocationSettings()
      : Geolocator.openAppSettings(),
);

/// One-shot requests only. Sharing the in-flight fix prevents checkout and
/// its address form from starting concurrent native location requests.
class DeviceLocationService {
  DeviceLocationService({
    Future<LocationPermission> Function()? checkPermission,
    Future<LocationPermission> Function()? requestPermission,
    Future<bool> Function()? serviceEnabled,
    Future<Position> Function()? currentPosition,
    Future<Position?> Function()? lastKnownPosition,
    Future<LocationAccuracyStatus> Function()? locationAccuracy,
    Future<void> Function()? requestFullAccuracy,
    bool? android,
    DateTime Function()? now,
  }) : _locationAccuracy = locationAccuracy ?? Geolocator.getLocationAccuracy,
       _requestFullAccuracy = requestFullAccuracy,
       _android = android ?? defaultTargetPlatform == TargetPlatform.android,
       _now = now ?? DateTime.now,
       _checkPermission = checkPermission ?? Geolocator.checkPermission,
       _requestPermission = requestPermission ?? Geolocator.requestPermission,
       _serviceEnabled = serviceEnabled ?? Geolocator.isLocationServiceEnabled,
       // `currentPosition` almashtirilgan (test) bo'lsa — oxirgi ma'lum joy
       // ham faqat aniq berilganda ishlatiladi.
       _lastKnownPosition =
           lastKnownPosition ??
           (currentPosition == null
               ? Geolocator.getLastKnownPosition
               : () async => null),
       _injectedCurrentPosition = currentPosition;

  final Future<LocationPermission> Function() _checkPermission;
  final Future<LocationPermission> Function() _requestPermission;
  final Future<bool> Function() _serviceEnabled;
  final Future<Position> Function()? _injectedCurrentPosition;

  /// Native `timeLimit` "Joylashuvni yoqish" oynasi ochiq turgan vaqtni HAM
  /// hisoblaydi — shuning uchun u har safar kutish chegarasiga teng beriladi
  /// (ilgari doim 15 s edi va 45 s'lik kutish hech qachon ishlamasdi).
  Future<Position> _currentPosition(Duration limit) =>
      _injectedCurrentPosition?.call() ??
      Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: limit,
        ),
      );
  final Future<Position?> Function() _lastKnownPosition;
  final Future<LocationAccuracyStatus> Function() _locationAccuracy;
  final Future<void> Function()? _requestFullAccuracy;
  final bool _android;
  final DateTime Function() _now;
  DateTime? _preciseAskedAt;

  /// Oxirgi [_prepare] da joylashuv xizmati o'chiq edi (Android): GPS
  /// so'rovi tizimning "Joylashuvni yoqish" oynasini ochadi — foydalanuvchi
  /// o'qib bosishiga vaqt kerak.
  bool _serviceWasOff = false;
  Future<void>? _access;
  Future<Position>? _request;

  Future<void> prepare() =>
      _access ??= _prepare().whenComplete(() => _access = null);

  Future<void> checkAccess() => _prepare(requestPermission: false);

  Future<void> _prepare({bool requestPermission = true}) async {
    var permission = await _checkPermission();
    if (permission == LocationPermission.denied && requestPermission) {
      permission = await _requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const DeviceLocationException(DeviceLocationFailure.deniedForever);
    }
    if (permission != LocationPermission.always &&
        permission != LocationPermission.whileInUse) {
      throw const DeviceLocationException(DeviceLocationFailure.denied);
    }
    if (requestPermission) await _askPrecise();
    _serviceWasOff = false;
    if (!await _serviceEnabled()) {
      _serviceWasOff = true;
      // Android: joylashuv o'chiq bo'lsa ham davom etamiz — joylashuvni
      // so'rash tizimning "Joylashuvni yoqish" oynasini o'zi chiqaradi
      // (Google Play xizmatlari). Rad etilsa `serviceDisabled` bo'ladi.
      // Faqat jim tekshiruvda (ilovaga qaytganda) oyna ochilmaydi.
      if (!(_android && requestPermission)) {
        throw const DeviceLocationException(
          DeviceLocationFailure.serviceDisabled,
        );
      }
    }
  }

  /// Faqat "Taxminiy joylashuv" ruxsati berilgan bo'lsa — aniq joylashuvni
  /// so'raydi (Android: tizimning "Aniq joylashuvga o'tish" oynasi; iOS:
  /// vaqtinchalik to'liq aniqlik). Rad etilsa har safar qayta
  /// bezovta qilmaslik uchun 10 daqiqada bir martadan ko'p emas. Xato
  /// bo'lsa — taxminiy bilan davom.
  Future<void> _askPrecise() async {
    final askedAt = _preciseAskedAt;
    if (askedAt != null && _now().difference(askedAt) < preciseAskInterval) {
      return;
    }
    try {
      if (await _locationAccuracy() != LocationAccuracyStatus.reduced) return;
      _preciseAskedAt = _now();
      final request = _requestFullAccuracy;
      if (request != null) {
        await request();
      } else if (_android) {
        await _requestPermission();
      } else {
        await Geolocator.requestTemporaryFullAccuracy(
          purposeKey: 'DeliveryAddress',
        );
      }
    } on Object {
      // Aniqlikni so'rab bo'lmadi — taxminiy joylashuv bilan davom etiladi.
    }
  }

  static const preciseAskInterval = Duration(minutes: 10);

  /// GPS javobini kutish. Joylashuv o'chiq bo'lsa (Android) shu vaqt ichida
  /// "Joylashuvni yoqish" oynasi ham ko'rsatiladi — ko'proq kutiladi.
  static const fixTimeout = Duration(seconds: 15);
  static const fixTimeoutWithEnableDialog = Duration(seconds: 45);

  Future<Position>? _explicit;
  Future<Position> resolve() =>
      _explicit ??= _prepareAndResolve().whenComplete(() => _explicit = null);
  Future<Position> _prepareAndResolve() async {
    await prepare();
    return resolvePrepared();
  }

  /// After checkAccess or prepare. Never escalate permissions here.
  Future<Position> resolvePrepared() =>
      _request ??= _resolve().whenComplete(() => _request = null);

  Future<Position> _resolve() async {
    // Telefon hozirgina aniq joylashuvni bilgan bo'lsa (xarita/navigator
    // ishlatilgan) — GPS'ni kutmasdan darhol shuni beramiz. Bino ichida
    // yangi fix 15 soniyagacha cho'zilardi.
    if (!_serviceWasOff) {
      final recent = await _recentLastKnown();
      if (recent != null) return recent;
    }
    final limit = _serviceWasOff ? fixTimeoutWithEnableDialog : fixTimeout;
    try {
      final fix = await _currentPosition(
        limit,
      ).timeout(limit + const Duration(seconds: 2));
      validateFreshLocation(fix);
      return fix;
    } on TimeoutException {
      throw const DeviceLocationException(DeviceLocationFailure.timeout);
    }
  }

  /// Oxirgi ma'lum joylashuv: 20 soniyadan yangi va 50 m dan aniq bo'lsa.
  Future<Position?> _recentLastKnown() async {
    try {
      final last = await _lastKnownPosition().timeout(
        const Duration(seconds: 2),
      );
      if (last == null ||
          !last.accuracy.isFinite ||
          last.accuracy <= 0 ||
          last.accuracy > 50) {
        return null;
      }
      final age = _now().difference(last.timestamp);
      if (age.isNegative || age > const Duration(seconds: 20)) return null;
      validateFreshLocation(last, now: _now());
      return last;
    } on Object {
      return null;
    }
  }
}

void validateFreshLocation(Position fix, {DateTime? now}) {
  if (!fix.latitude.isFinite ||
      !fix.longitude.isFinite ||
      fix.latitude.abs() > 90 ||
      fix.longitude.abs() > 180) {
    throw const DeviceLocationException(DeviceLocationFailure.unavailable);
  }
  final age = (now ?? DateTime.now()).difference(fix.timestamp);
  if (age > const Duration(seconds: 60) || age < const Duration(seconds: -60)) {
    throw const DeviceLocationException(DeviceLocationFailure.stale);
  }
}

DeviceLocationFailure locationFailureOf(Object error) {
  if (error is DeviceLocationException) return error.reason;
  if (error is TimeoutException) return DeviceLocationFailure.timeout;
  if (error is LocationServiceDisabledException) {
    return DeviceLocationFailure.serviceDisabled;
  }
  if (error is PermissionDeniedException) return DeviceLocationFailure.denied;
  if (error is StateError && error.message == 'location_permission_denied') {
    return DeviceLocationFailure.denied;
  }
  return DeviceLocationFailure.unavailable;
}
