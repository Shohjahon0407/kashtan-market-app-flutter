/// Do'konning hozirgi holati — faqat ma'lumot, buyurtmani to'smaydi.
sealed class StoreOpenState {
  const StoreOpenState();
}

/// Ochiq; [until] `null` — kecha-kunduz ishlaydi.
class StoreOpen extends StoreOpenState {
  const StoreOpen(this.until);
  final String? until;
}

/// Yopiq; [opensAt] bugun yoki ertaga bo'lsa beriladi, uzoqroq bo'lsa `null`.
class StoreClosed extends StoreOpenState {
  const StoreClosed({this.opensAt, this.tomorrow = false});
  final String? opensAt;
  final bool tomorrow;
}

/// `{"mon": ["09:00", "22:00"], ...}` — backend filialdan beradi.
///
/// "Ochiq/yopiq" shu yerda hisoblanadi: bosh sahifa javobi serverda ham,
/// diskda ham keshlanadi va tayyor holat eskirib qolardi. Vaqt telefon
/// mintaqasiga emas, Toshkentga (UTC+5, yozgi vaqtsiz) qarab olinadi.
class WorkingHours {
  const WorkingHours(this._days);

  factory WorkingHours.fromJson(Object? json) {
    final days = <int, (String, String)>{};
    if (json is Map) {
      for (var i = 0; i < _keys.length; i++) {
        final value = json[_keys[i]];
        if (value is List &&
            value.length == 2 &&
            _minutes(value[0]) != null &&
            _minutes(value[1]) != null) {
          days[i] = (value[0] as String, value[1] as String);
        }
      }
    }
    return WorkingHours(days);
  }

  static const empty = WorkingHours({});
  static const _keys = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
  static final _time = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$');

  /// 0 — dushanba … 6 — yakshanba.
  final Map<int, (String, String)> _days;

  static int? _minutes(Object? value) {
    final match = value is String ? _time.firstMatch(value) : null;
    return match == null
        ? null
        : int.parse(match[1]!) * 60 + int.parse(match[2]!);
  }

  /// `null` — ish vaqti kiritilmagan, hech narsa ko'rsatilmaydi.
  StoreOpenState? stateAt(DateTime now) {
    if (_days.isEmpty) return null;
    final local = now.toUtc().add(const Duration(hours: 5));
    final day = local.weekday - 1;
    final minute = local.hour * 60 + local.minute;

    // Kechagi smena yarim tundan keyin ham davom etayotgan bo'lishi mumkin.
    final yesterday = _days[(day + 6) % 7];
    if (yesterday != null) {
      final open = _minutes(yesterday.$1)!;
      final close = _minutes(yesterday.$2)!;
      if (close < open && minute < close) return StoreOpen(yesterday.$2);
    }
    final today = _days[day];
    if (today != null) {
      final open = _minutes(today.$1)!;
      final close = _minutes(today.$2)!;
      if (open == close) return const StoreOpen(null);
      if (minute < open) return StoreClosed(opensAt: today.$1);
      if (close < open || minute < close) return StoreOpen(today.$2);
    }
    final tomorrow = _days[(day + 1) % 7];
    return StoreClosed(opensAt: tomorrow?.$1, tomorrow: tomorrow != null);
  }
}
