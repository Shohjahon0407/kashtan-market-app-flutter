import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

enum _RotationLane { ofiyat, household, shashlik }

/// One clock for the home cards: a transition must finish before the next
/// store's 1.5-second pause begins.
class HomePhotoRotationSequence extends StatefulWidget {
  const HomePhotoRotationSequence({required this.child, super.key});

  final Widget child;

  @override
  State<HomePhotoRotationSequence> createState() => _HomeRotationState();
}

class _HomeRotationState extends State<HomePhotoRotationSequence>
    with WidgetsBindingObserver {
  static const _pause = Duration(milliseconds: 1500);
  final _cards = <_RotationLane, _StorePhotoRotationState>{};
  Timer? _timer;
  _StorePhotoRotationState? _animating;
  var _next = 0;
  var _foreground = true;
  var _visible = true;
  var _reduceMotion = false;
  var _disposed = false;

  bool get _enabled => !_disposed && _foreground && _visible && !_reduceMotion;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    final state = binding.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    binding.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    if (!_enabled) {
      _timer?.cancel();
      _timer = null;
      // A transition may stop ticking when the app or route is hidden.
      _animating = null;
      return;
    }
    if (_animating == null) _timer ??= Timer(_pause, _tick);
  }

  void _tick() {
    _timer = null;
    if (!_enabled) return;
    const order = _RotationLane.values;
    for (var offset = 0; offset < order.length; offset++) {
      final candidate = (_next + offset) % order.length;
      final card = _cards[order[candidate]];
      if (card != null && card._advance()) {
        _next = (candidate + 1) % order.length;
        _animating = card;
        return;
      }
    }
    // A scrolled-out, absent or not-yet-decoded card may not stall the chain.
    _sync();
  }

  void _register(_StorePhotoRotationState card) =>
      _cards[card.widget.lane] = card;

  void _unregister(_StorePhotoRotationState card) {
    if (_cards[card.widget.lane] == card) _cards.remove(card.widget.lane);
    _finished(card);
  }

  void _finished(_StorePhotoRotationState card) {
    if (!identical(_animating, card)) return;
    _animating = null;
    _sync();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _HomeRotationScope(sequence: this, child: widget.child);
}

class _HomeRotationScope extends InheritedWidget {
  const _HomeRotationScope({required this.sequence, required super.child});

  final _HomeRotationState sequence;

  @override
  bool updateShouldNotify(_HomeRotationScope oldWidget) =>
      !identical(sequence, oldWidget.sequence);
}

/// Decorative dish photos rotate in place without moving the card or its CTA.
class OfiyatDishRotation extends StatelessWidget {
  const OfiyatDishRotation({super.key});

  @override
  Widget build(BuildContext context) => const _StorePhotoRotation(
    assetPrefix: 'ofiyat-home',
    keyPrefix: 'home-ofiyat-dish',
    lane: _RotationLane.ofiyat,
    photos: [
      'palov',
      'halim',
      'salad',
      'qaynatma-shorva',
      'qiyma-shashlik',
      'jiz',
      'choyxona-osh',
      'tushonka',
      'lavlagi-salat',
      'xasip',
      'qazi-shorva',
      'achchiq-gosht',
    ],
  );
}

class ShashlikPhotoRotation extends StatelessWidget {
  const ShashlikPhotoRotation({required this.fallback, super.key});

  final Widget fallback;

  @override
  Widget build(BuildContext context) => _StorePhotoRotation(
    assetPrefix: 'shashlik-home',
    keyPrefix: 'home-shashlik-photo',
    lane: _RotationLane.shashlik,
    photos: const ['mol-jazz', 'qoy-jazz', 'qiyma', 'qanot', 'jigar'],
    fallback: fallback,
  );
}

/// A small, offline showcase for Xozmak on the home card.
class HouseholdPhotoRotation extends StatelessWidget {
  const HouseholdPhotoRotation({required this.fallback, super.key});

  final Widget fallback;

  @override
  Widget build(BuildContext context) => _StorePhotoRotation(
    assetPrefix: 'xozmak-home',
    keyPrefix: 'home-xozmak-photo',
    lane: _RotationLane.household,
    photos: const [
      'kettle',
      'drill',
      'blender',
      'toolkit',
      'knife-set',
      'flashlight',
      'thermos',
      'spin-mop',
      'dish-set',
      'steamer',
    ],
    slide: true,
    fallback: fallback,
  );
}

class _StorePhotoRotation extends StatefulWidget {
  const _StorePhotoRotation({
    required this.assetPrefix,
    required this.keyPrefix,
    required this.lane,
    required this.photos,
    this.fallback = const SizedBox.shrink(),
    this.slide = false,
  });

  final String assetPrefix;
  final String keyPrefix;
  final _RotationLane lane;
  final List<String> photos;
  final Widget fallback;
  final bool slide;

  @override
  State<_StorePhotoRotation> createState() => _StorePhotoRotationState();
}

class _StorePhotoRotationState extends State<_StorePhotoRotation> {
  final _ready = <int>{};
  final _failed = <int>{};
  final _sources = <int, Future<Uint8List>>{};
  AssetBundle? _bundle;
  _HomeRotationState? _sequence;
  var _index = 0;
  int? _previous;
  int? _pending = 1;
  var _reducedMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bundle = DefaultAssetBundle.of(context);
    if (bundle != _bundle) {
      _bundle = bundle;
      _ready.clear();
      _failed.clear();
      _sources.clear();
      _pending = _nextAfter(_index);
    }
    final sequence = context
        .dependOnInheritedWidgetOfExactType<_HomeRotationScope>()
        ?.sequence;
    if (!identical(_sequence, sequence)) {
      _sequence?._unregister(this);
      _sequence = sequence;
      _sequence?._register(this);
    }
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (_reducedMotion) _ready.retainAll([_index]);
  }

  bool get _inViewport {
    final photo = context.findRenderObject();
    if (photo == null || !photo.attached) return false;
    final viewport = RenderAbstractViewport.maybeOf(photo);
    if (viewport == null) return true;
    final rect = MatrixUtils.transformRect(
      photo.getTransformTo(viewport),
      photo.paintBounds,
    );
    return viewport.paintBounds.overlaps(rect);
  }

  int? _nextAfter(int index) {
    for (var step = 1; step < widget.photos.length; step++) {
      final next = (index + step) % widget.photos.length;
      if (!_failed.contains(next)) return next;
    }
    return null;
  }

  bool _advance() {
    if (!mounted || _reducedMotion || !_inViewport) return false;
    final pending = _pending;
    if (pending == null) return false;
    if (_failed.contains(pending)) {
      setState(() => _pending = _nextAfter(_index));
      return false;
    }
    // Wait for the prefetched frame rather than fading to an empty image.
    if (!_ready.contains(pending)) return false;
    setState(() {
      _previous = _index;
      _index = pending;
      _pending = _nextAfter(_index);
      _ready.retainAll(_mountedFrames);
    });
    return true;
  }

  // Decode only the visible, outgoing, and next image; even a much longer
  // menu does not make the home screen decode the whole rotation at once.
  Set<int> get _mountedFrames => {
    if (!_reducedMotion) ?_previous,
    _index,
    if (!_reducedMotion) ?_pending,
  };

  Future<Uint8List> _source(int index) {
    return _sources.putIfAbsent(
      index,
      () => _bundle!
          .load(
            'assets/stores/${widget.assetPrefix}-${widget.photos[index]}.svg',
          )
          .then(Uint8List.sublistView),
    );
  }

  @override
  void dispose() {
    _sequence?._unregister(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final duration = _reducedMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final frames = Stack(
      fit: StackFit.expand,
      children: [
        // Keep the photo area tappable while decoding a frame.
        const ColoredBox(color: Colors.transparent),
        for (final i in _mountedFrames)
          AnimatedOpacity(
            key: ValueKey('${widget.keyPrefix}-${widget.photos[i]}'),
            opacity: i == _index ? 1 : 0,
            duration: duration,
            curve: Curves.easeInOut,
            onEnd: i == _index ? () => _sequence?._finished(this) : null,
            child: widget.slide
                ? AnimatedSlide(
                    offset: i == _index
                        ? Offset.zero
                        : Offset(i == _previous ? -.18 : .18, 0),
                    duration: duration,
                    curve: Curves.easeInOut,
                    child: widget.lane == _RotationLane.household
                        ? AnimatedScale(
                            scale: i == _index ? 1 : .94,
                            curve: Curves.easeOut,
                            duration: duration,
                            child: _frame(i),
                          )
                        : _frame(i),
                  )
                : _frame(i),
          ),
      ],
    );
    return widget.slide ? ClipRect(child: frames) : frames;
  }

  Widget _frame(int i) => FutureBuilder<Uint8List>(
    future: _source(i),
    builder: (context, snapshot) {
      final placeholder = i == _index
          ? widget.fallback
          : const SizedBox.shrink();
      if (snapshot.hasError) _failed.add(i);
      final bytes = snapshot.data;
      if (bytes == null || snapshot.connectionState != ConnectionState.done) {
        return placeholder;
      }
      return SvgPicture.memory(
        bytes,
        excludeFromSemantics: true,
        placeholderBuilder: (_) => placeholder,
        imageBuilder: (_, image) {
          _ready.add(i);
          // Only the skewer photos need their extra margins compensated.
          if (widget.lane != _RotationLane.shashlik) return image;
          final scale = switch (widget.photos[i]) {
            'mol-jazz' => 1.19,
            'jigar' || 'qiyma' => 1.45,
            _ => 1.6,
          };
          return Transform.scale(scale: scale, child: image);
        },
        errorBuilder: (_, _, _) {
          _failed.add(i);
          return placeholder;
        },
      );
    },
  );
}
