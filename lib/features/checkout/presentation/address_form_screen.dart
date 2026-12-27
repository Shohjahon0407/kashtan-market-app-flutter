import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/config/app_config.dart';
import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/maps/neutral_map_widgets.dart';
import '../../../core/ui/widgets/ornament_loading.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../../store/presentation/widgets/store_state_views.dart';
import '../data/checkout_models.dart';
import '../domain/address_place_name.dart';
import '../domain/addresses_controller.dart';
import '../domain/device_location.dart';
import 'address_display.dart';
import 'widgets/checkout_delivery_map.dart';

export '../domain/device_location.dart' show addressLocationAccessProvider;

typedef AddressLocationResolver = Future<Position> Function();
final addressLocationResolverProvider = Provider<AddressLocationResolver>(
  (ref) => ref.read(deviceLocationServiceProvider).resolvePrepared,
);

class AddressFormScreen extends ConsumerStatefulWidget {
  const AddressFormScreen({
    this.addressId,
    this.storeType,
    this.saveForSelection = false,
    super.key,
  });
  final String? addressId;
  final StoreType? storeType;
  final bool saveForSelection;

  @override
  ConsumerState<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends ConsumerState<AddressFormScreen> {
  static const _green = Color(0xFF007A59);
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final _mapController = MapController();
  final _note = TextEditingController();
  bool _details = false;
  String? _initializedId;
  UserAddress? _original;
  LatLng? _point;

  /// Xarita surilayotganda pin shu yerda yuradi — har kadrda butun forma
  /// qayta qurilmasin (sekin telefonda xarita qotardi). Barmoq qo'yib
  /// yuborilganda [_commitDrag] uni [_point] ga yozadi.
  final _dragPoint = ValueNotifier<LatLng?>(null);
  String? _placeLabel;
  bool _saving = false, _locating = false;
  bool _pointChanged = false;
  bool _tileFailed = false;
  int _tileRevision = 0, _locationRevision = 0;
  DeviceLocationFailure? _locationFailure;
  double? _accuracy;
  AsyncValue<List<DeliveryCoverageBranch>> _coverage = const AsyncLoading();
  FutureProvider<List<DeliveryCoverageBranch>> get _coverageSource =>
      widget.storeType == null
      ? addressCoverageProvider
      : deliveryCoverageProvider(widget.storeType!.wire);
  bool _validPoint(LatLng point) =>
      point.latitude.isFinite &&
      point.longitude.isFinite &&
      point.latitude.abs() <= 90 &&
      point.longitude.abs() <= 180;

  bool get _canConfirm => _point != null && _validPoint(_point!);

  ScaffoldMessengerState get _messenger =>
      _messengerKey.currentState ?? ScaffoldMessenger.of(context);

  void _showSaveError(String message) {
    final messenger = _messenger;
    messenger
      ..hideCurrentMaterialBanner()
      ..showMaterialBanner(
        MaterialBanner(
          backgroundColor: Colors.white,
          leading: Icon(
            Icons.error_outline,
            color: Theme.of(context).colorScheme.error,
          ),
          content: Semantics(
            liveRegion: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 64),
              child: SingleChildScrollView(child: Text(message)),
            ),
          ),
          actions: [
            IconButton(
              tooltip: AppLocalizations.of(context).commonClose,
              onPressed: messenger.hideCurrentMaterialBanner,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      );
  }

  @override
  void initState() {
    super.initState();
    if (widget.addressId == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_useCurrentLocation(automatic: true));
      });
    }
  }

  @override
  void dispose() {
    _note.dispose();
    _dragPoint.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _initialize(UserAddress? address) {
    final key = address?.id ?? 'new';
    if (_initializedId == key) return;
    _initializedId = key;
    _original = address;
    if (address == null) return;
    _note.text = address.landmark;
    if (address.latitude != null && address.longitude != null) {
      final point = LatLng(address.latitude!, address.longitude!);
      if (_validPoint(point)) _point = point;
    }
    if ([
      address.street,
      address.neighborhood,
      address.district,
    ].any((s) => s.isNotEmpty)) {
      // Koordinata matn sifatida ko'rsatilmaydi (pastda joy nomi chiqadi).
      _placeLabel = address.typedAddress.isEmpty ? null : address.typedAddress;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final addresses = ref.watch(addressesControllerProvider);
    final existing = addresses.value
        ?.where((a) => a.id == widget.addressId)
        .firstOrNull;
    if (widget.addressId == null || existing != null) _initialize(existing);
    if (widget.addressId != null && existing == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.checkoutAddress)),
        body: addresses.isLoading
            ? const OrnamentLoading()
            : addresses.hasError
            ? StoreErrorView(
                message: addresses.error is ApiFailure
                    ? (addresses.error as ApiFailure).localize(l10n)
                    : l10n.errorUnknown,
                onRetry: () =>
                    ref.read(addressesControllerProvider.notifier).refresh(),
              )
            : StoreEmptyView(
                icon: Icons.location_off_outlined,
                title: l10n.errorNotFound,
              ),
      );
    }
    _coverage = ref.watch(_coverageSource);
    final branch = selectCoveragePreview(_coverage.value ?? const [], _point);
    return PopScope<String>(
      canPop: !_details && !_saving,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _details && !_saving) _editPoint();
      },
      child: ScaffoldMessenger(
        key: _messengerKey,
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          backgroundColor: Colors.white,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, bounds) {
                final wide =
                    bounds.maxWidth >= 600 &&
                    bounds.maxWidth > bounds.maxHeight;
                final map = _mapArea(l10n, branch);
                final summary = _summary(l10n);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    ExcludeSemantics(
                      excluding: _details,
                      child: Column(
                        children: [
                          _header(l10n),
                          Expanded(
                            child: wide
                                ? Row(
                                    children: [
                                      Expanded(child: map),
                                      SizedBox(
                                        width: bounds.maxWidth * .43,
                                        child: summary,
                                      ),
                                    ],
                                  )
                                : Column(
                                    children: [
                                      Expanded(child: map),
                                      ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxHeight: bounds.maxHeight * .44,
                                        ),
                                        child: summary,
                                      ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ),
                    if (_details) ...[
                      const ModalBarrier(
                        dismissible: false,
                        color: Colors.black38,
                      ),
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: MediaQuery.viewInsetsOf(context).bottom,
                        ),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: 560,
                              maxHeight: bounds.maxHeight * .92,
                            ),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 1, end: 0),
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              builder: (_, v, child) => FractionalTranslation(
                                translation: Offset(0, v),
                                child: child,
                              ),
                              child: AbsorbPointer(
                                absorbing: _saving,
                                child: _addressPanel(l10n),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  void _editPoint() {
    FocusScope.of(context).unfocus();
    _messenger.hideCurrentMaterialBanner();
    setState(() => _details = false);
  }

  void _choose() {
    _commitDrag();
    if (!_canConfirm) return;
    _locationRevision++;
    setState(() => _details = true);
  }

  String _place(AppLocalizations l10n) {
    final point = _point;
    if (point == null) return l10n.addressSelectPoint;
    return _placeLabel ??
        ref
            .watch(
              addressPlaceNameProvider(
                placePoint(point.latitude, point.longitude),
              ),
            )
            .value ??
        l10n.addressPinnedOnMap;
  }

  Widget _summary(AppLocalizations l10n) {
    final failure = _locationFailure;
    final settings =
        failure == DeviceLocationFailure.deniedForever ||
        failure == DeviceLocationFailure.serviceDisabled;
    final error = switch (failure) {
      DeviceLocationFailure.denied => l10n.checkoutGpsDenied,
      DeviceLocationFailure.deniedForever => l10n.checkoutGpsDeniedForever,
      DeviceLocationFailure.serviceDisabled => l10n.checkoutGpsDisabled,
      DeviceLocationFailure.timeout => l10n.checkoutGpsTimeout,
      DeviceLocationFailure.stale => l10n.checkoutGpsStale,
      DeviceLocationFailure.unavailable => l10n.addressLocationUnavailable,
      null => (_accuracy ?? 0) > 100 ? l10n.checkoutGpsApproximate : null,
    };
    return Material(
      color: Colors.white,
      elevation: 6,
      shadowColor: Colors.black26,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.location_on_rounded, color: _green),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _place(l10n),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Color(0xff17231f),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      error ?? l10n.mapMoveHint,
                      style: TextStyle(
                        fontSize: 14,
                        color: error == null
                            ? const Color(0xff40544b)
                            : Theme.of(context).colorScheme.error,
                      ),
                    ),
                    if (settings)
                      TextButton(
                        onPressed: () =>
                            ref.read(locationSettingsOpenerProvider)(
                              gps:
                                  failure ==
                                  DeviceLocationFailure.serviceDisabled,
                            ),
                        child: Text(l10n.checkoutGpsSettings),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              key: const ValueKey('address-choose'),
              style: FilledButton.styleFrom(
                backgroundColor: _green,
                minimumSize: const Size(0, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: _canConfirm ? _choose : null,
              child: Text(l10n.mapChooseHere, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(AppLocalizations l10n) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
    child: Material(
      color: Colors.white.withValues(alpha: .96),
      borderRadius: BorderRadius.circular(20),
      child: Row(
        children: [
          BackButton(onPressed: () => Navigator.of(context).maybePop()),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                children: [
                  Text(
                    widget.addressId == null
                        ? l10n.addressAddTitle
                        : l10n.addressEditTitle,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.addressMapHelp,
            icon: const Icon(Icons.help_outline_rounded, size: 22),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              isScrollControlled: true,
              builder: (context) => SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.touch_app_outlined,
                        color: _green,
                        size: 36,
                      ),
                      const SizedBox(height: 12),
                      Text(l10n.addressMapHelpBody),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(l10n.commonClose),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _mapArea(AppLocalizations l10n, DeliveryCoverageBranch? branch) {
    final center =
        _point ??
        (branch == null ? null : LatLng(branch.latitude!, branch.longitude!)) ??
        const LatLng(AppConfig.defaultLatitude, AppConfig.defaultLongitude);
    return LayoutBuilder(
      builder: (context, bounds) {
        return Stack(
          children: [
            Positioned.fill(
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: center,
                  initialZoom: 14,
                  minZoom: 3,
                  maxZoom: 19,
                  cameraConstraint: const CameraConstraint.unconstrained(),
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                  onTap: (_, point) => _selectPoint(point),
                  onPositionChanged: (camera, hasGesture) {
                    if (hasGesture && _validPoint(camera.center)) {
                      if (_dragPoint.value == null) _locationRevision++;
                      _dragPoint.value = camera.center;
                    }
                  },
                  onMapEvent: (event) {
                    if (event is MapEventMoveEnd ||
                        event is MapEventFlingAnimationEnd ||
                        event is MapEventFlingAnimationNotStarted ||
                        event is MapEventDoubleTapZoomEnd ||
                        event is MapEventScrollWheelZoom) {
                      _commitDrag();
                    }
                  },
                ),
                children: [
                  NeutralMapTiles(
                    key: ValueKey(_tileRevision),
                    urlTemplate: AppConfig.addressTileUrl,
                    userAgentPackageName: 'uz.beshkashtan.customer',
                    maxZoom: 19,
                    onTileError: () {
                      if (mounted && !_tileFailed) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted && !_tileFailed) {
                            setState(() => _tileFailed = true);
                          }
                        });
                      }
                    },
                  ),
                  // Surish paytida faqat shu marker qatlami qayta quriladi.
                  ValueListenableBuilder<LatLng?>(
                    valueListenable: _dragPoint,
                    builder: (context, dragging, _) {
                      final pin = dragging ?? _point;
                      if (pin == null && branch == null) {
                        return const SizedBox.shrink();
                      }
                      return MarkerLayer(
                        markers: [
                          if (branch != null)
                            Marker(
                              point: LatLng(
                                branch.latitude!,
                                branch.longitude!,
                              ),
                              width: 42,
                              height: 42,
                              child: Tooltip(
                                message:
                                    '${l10n.checkoutMapStore}: ${branch.name}',
                                child: _marker(
                                  Icons.storefront_rounded,
                                  const Color(0xFF006346),
                                  38,
                                ),
                              ),
                            ),
                          if (pin != null)
                            Marker(
                              point: pin,
                              width: 52,
                              height: 64,
                              alignment: Alignment.topCenter,
                              child: Semantics(
                                label: l10n.checkoutMapAddress,
                                child: AnimatedSlide(
                                  offset: dragging == null
                                      ? Offset.zero
                                      : const Offset(0, -.14),
                                  duration:
                                      MediaQuery.disableAnimationsOf(context)
                                      ? Duration.zero
                                      : const Duration(milliseconds: 130),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      _marker(
                                        Icons.location_on_rounded,
                                        _green,
                                        46,
                                      ),
                                      Container(
                                        width: 3,
                                        height: 10,
                                        color: _green,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            Positioned(
              right: 12,
              bottom: bounds.maxHeight < 200 ? 24 : 32,
              child: ElevatedButton.icon(
                key: const ValueKey('map-locate'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _green,
                  disabledBackgroundColor: Colors.white,
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: _locating ? null : _useCurrentLocation,
                icon: _locating
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location_rounded, size: 21),
                label: Text(l10n.mapLocateMe),
              ),
            ),
            if (_tileFailed)
              Positioned(
                left: 12,
                top: 6,
                right: 12,
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: () => setState(() {
                      _tileFailed = false;
                      _tileRevision++;
                    }),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(l10n.addressMapRetry),
                    ),
                  ),
                ),
              ),
            const Positioned(left: 12, bottom: 8, child: MapTileAttribution()),
          ],
        );
      },
    );
  }

  Widget _marker(IconData icon, Color color, double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 3),
      boxShadow: const [
        BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3)),
      ],
    ),
    child: Icon(icon, color: Colors.white, size: size * .55),
  );

  Widget _addressPanel(AppLocalizations l10n) {
    return Material(
      key: const ValueKey('address-details-panel'),
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                key: const ValueKey('address-details-scroll'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.mapAddressDetails,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.commonClose,
                          onPressed: _editPoint,
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    Material(
                      color: const Color(0xffe1f7ef),
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: _editPoint,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                color: _green,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _place(l10n),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.edit_location_alt_outlined,
                                color: _green,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.addressCourierNote,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF40544B),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      key: const ValueKey('address-courier-note'),
                      controller: _note,
                      minLines: 2,
                      maxLines: 3,
                      maxLength: 255,
                      decoration: InputDecoration(
                        hintText: l10n.addressCourierNoteHint,
                        filled: true,
                        fillColor: const Color(0xFFF7F9FC),
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('address-confirm'),
                style: FilledButton.styleFrom(
                  backgroundColor: _green,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _saving || !_canConfirm ? null : _save,
                child: _saving
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check_rounded, size: 20),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              l10n.deliveryAddressSave,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Surish tugadi — pin turgan nuqta tanlanadi (bitta setState).
  void _commitDrag() {
    final point = _dragPoint.value;
    if (point == null) return;
    _dragPoint.value = null;
    _selectPoint(point, move: false);
  }

  void _recordPoint(LatLng point) {
    if (_point == point) return;
    _point = point;
    _placeLabel = null;
    _pointChanged = true;
  }

  void _selectPoint(LatLng point, {bool move = true}) {
    _dragPoint.value = null;
    if (!_validPoint(point)) return;
    _locationRevision++;
    setState(() {
      _recordPoint(point);
      _locationFailure = null;
      _accuracy = null;
    });
    if (move) _mapController.move(point, _mapController.camera.zoom);
  }

  /// Faqat tugma nomi: manzil matni va nuqta analitikaga yuborilmaydi.
  void _tap(String button) => ref
      .read(interactionTrackerProvider)
      .recordTap(button, storeType: widget.storeType);

  Future<void> _useCurrentLocation({bool automatic = false}) async {
    if (_locating) return;
    if (!automatic) _tap('address_locate');
    final revision = ++_locationRevision;
    setState(() {
      _locating = true;
      _locationFailure = null;
    });
    try {
      await ref.read(
        automatic
            ? addressLocationStatusProvider
            : addressLocationAccessProvider,
      )();
      if (!mounted || revision != _locationRevision) return;
      // Ichki GPS kutishi o'zi cheklangan (15 s, "Joylashuvni yoqish" oynasi
      // bilan 45 s). Bu faqat zaxira chegara: u ruxsat oynasini o'qish
      // vaqtini ham o'z ichiga oladi, shuning uchun 15 s emas.
      final position = await ref
          .read(addressLocationResolverProvider)()
          .timeout(const Duration(seconds: 60));
      if (!mounted || revision != _locationRevision) return;
      final point = LatLng(position.latitude, position.longitude);
      if (!_validPoint(point)) {
        throw const DeviceLocationException(DeviceLocationFailure.unavailable);
      }
      setState(() {
        _recordPoint(point);
        _accuracy = position.accuracy;
      });
      _mapController.move(_point!, 16);
    } on Object catch (error) {
      if (!mounted || revision != _locationRevision) return;
      if (!automatic ||
          locationFailureOf(error) != DeviceLocationFailure.denied) {
        setState(() => _locationFailure = locationFailureOf(error));
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _save() async {
    _commitDrag();
    if (_saving || !_canConfirm) return;
    _tap('address_save');
    FocusScope.of(context).unfocus();
    final l10n = AppLocalizations.of(context);
    _messenger.hideCurrentMaterialBanner();
    setState(() => _saving = true);
    try {
      final old = _original;

      final saved = await ref
          .read(addressesControllerProvider.notifier)
          .save(
            UserAddress(
              id: widget.addressId ?? '',
              title: old?.title ?? '',
              latitude: _point!.latitude,
              longitude: _point!.longitude,
              isDefault: old?.isDefault ?? false,
              landmark: _note.text.trim(),
              district: _pointChanged ? '' : old?.district ?? '',
              neighborhood: _pointChanged ? '' : old?.neighborhood ?? '',
              street: _pointChanged ? '' : old?.street ?? '',
              house: _pointChanged ? '' : old?.house ?? '',
              apartment: _pointChanged ? '' : old?.apartment ?? '',
            ),
          );
      if (mounted) {
        Navigator.pop(context, saved.id);
      }
    } on ApiFailure catch (failure) {
      if (mounted) {
        _showSaveError(failure.localize(l10n));
      }
    } on Object {
      if (mounted) {
        _showSaveError(l10n.errorUnknown);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
