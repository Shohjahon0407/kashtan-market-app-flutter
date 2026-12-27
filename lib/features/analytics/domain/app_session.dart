import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/storage/device_id.dart';
import '../../../core/storage/prefs_store.dart';
import '../../recommendations/domain/interaction_tracker.dart';

/// Ilovaning bir marta ishlatilishi (sessiya).
///
/// Yangi sessiya: ilova ochilganda yoki fonda [timeout]dan ko'p turib
/// qaytganda. Fonda qisqa turib qaytish (boshqa ilovaga o'tib kelish, tizim
/// jarayonni o'ldirib qayta ochishi) — o'sha sessiyaning davomi.
///
/// Sessiya akkauntga bog'liq emas: login/logout uni uzmaydi. Hodisalarni
/// yuborishni [emit] bajaradi (`InteractionTracker`), bu sinf faqat vaqtni
/// hisoblaydi — taymer ishlatmaydi.
class AppSessionController {
  AppSessionController({
    required void Function(String type, Map<String, Object?> props) emit,
    PrefsStore? prefs,
    DateTime Function()? clock,
    String Function()? newId,
  }) : _emit = emit,
       _prefs = prefs,
       _clock = clock ?? DateTime.now,
       _newId = newId ?? (() => generateUuidV4(Random.secure()));

  static const timeout = Duration(minutes: 30);
  static const prefsKey = 'analytics.session.v1';

  final void Function(String type, Map<String, Object?> props) _emit;
  final PrefsStore? _prefs;
  final DateTime Function() _clock;
  final String Function() _newId;

  String? _id;
  int _activeMs = 0;
  DateTime? _foregroundSince;
  DateTime? _backgroundAt;

  /// Joriy sessiya ID'si; [start] chaqirilmaguncha `null`.
  String? get id => _id;

  /// Ilova ishga tushganda bir marta.
  void start() {
    if (_id != null) return;
    final now = _clock();
    final saved = _restore();
    if (saved != null) {
      final away = now.difference(saved.backgroundAt);
      if (!away.isNegative && away <= timeout) {
        // Tizim fondagi jarayonni o'ldirgan — foydalanuvchi uchun bu davom.
        _id = saved.id;
        _activeMs = saved.activeMs;
        _foregroundSince = now;
        _emit('app_foreground', {'launch': 'cold'});
        return;
      }
    }
    _begin('cold', now);
  }

  /// Ilova fonga ketdi (`paused`/`hidden` — ikkalasi ketma-ket kelishi mumkin).
  void onBackground() {
    final since = _foregroundSince;
    if (_id == null || since == null) return;
    final now = _clock();
    final spent = now.difference(since).inMilliseconds;
    if (spent > 0) _activeMs += spent;
    _foregroundSince = null;
    _backgroundAt = now;
    _emit('app_background', {'active_ms': _activeMs});
    _persist();
  }

  /// Ilova ekranga qaytdi.
  void onForeground() {
    if (_id == null) return start();
    if (_foregroundSince != null) return; // fonga ketmagan (tizim oynasi)
    final now = _clock();
    final left = _backgroundAt;
    if (left != null && now.difference(left) > timeout) {
      _begin('resume', now);
      return;
    }
    _foregroundSince = now;
    _emit('app_foreground', const {});
  }

  void _begin(String launch, DateTime now) {
    _id = _newId();
    _activeMs = 0;
    _foregroundSince = now;
    _backgroundAt = null;
    _emit('session_start', {'launch': launch});
  }

  void _persist() {
    final prefs = _prefs;
    final id = _id;
    final left = _backgroundAt;
    if (prefs == null || id == null || left == null) return;
    try {
      unawaited(
        prefs.setString(
          prefsKey,
          jsonEncode({
            'id': id,
            'active_ms': _activeMs,
            'background_at': left.toUtc().toIso8601String(),
          }),
        ),
      );
    } on Object {
      // Saqlanmasa — keyingi ochilish yangi sessiya bo'ladi, xolos.
    }
  }

  _SavedSession? _restore() {
    final raw = _prefs?.getString(prefsKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final id = decoded['id'];
      final activeMs = decoded['active_ms'];
      final left = DateTime.tryParse('${decoded['background_at']}');
      if (id is! String || !isValidUuid(id) || left == null) return null;
      return _SavedSession(
        id,
        activeMs is int && activeMs > 0 ? activeMs : 0,
        left,
      );
    } on Object {
      return null;
    }
  }
}

class _SavedSession {
  const _SavedSession(this.id, this.activeMs, this.backgroundAt);

  final String id;
  final int activeMs;
  final DateTime backgroundAt;
}

final Provider<AppSessionController> appSessionProvider = Provider((ref) {
  PrefsStore? prefs;
  try {
    prefs = ref.watch(prefsStoreProvider);
  } on Object {
    prefs = null; // ba'zi testlar prefs ulamaydi
  }
  return AppSessionController(
    prefs: prefs,
    // Tracker akkaunt almashganda qayta quriladi — har safar joriysi olinadi.
    emit: (type, props) {
      if (!ref.mounted) return;
      ref.read(interactionTrackerProvider).recordLifecycle(type, props: props);
    },
  );
});
