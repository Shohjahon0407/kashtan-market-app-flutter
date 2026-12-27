import 'dart:convert';

import '../../../core/storage/prefs_store.dart';
import '../data/launch_story.dart';

/// Qaysi karta shu ochilishda ko'rsatiladi — qurilmada saqlangan «oxirgi
/// ko'rsatilgan vaqt» va kartaning chastotasi bo'yicha. Akkauntga bog'liq emas.
class LaunchStorySchedule {
  LaunchStorySchedule(this._prefs, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const prefsKey = 'launch_story.shown.v1';

  final PrefsStore? _prefs;
  final DateTime Function() _clock;

  Map<String, DateTime> _read() {
    final raw = _prefs?.getString(prefsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return {
        for (final entry in decoded.entries)
          if (DateTime.tryParse('${entry.value}') case final DateTime at)
            '${entry.key}': at.toLocal(),
      };
    } on Object {
      return {};
    }
  }

  /// Shu safar ko'rsatiladigan kartalar (server tartibida).
  List<LaunchStory> due(List<LaunchStory> stories) {
    final shown = _read();
    final now = _clock();
    return [
      for (final story in stories)
        if (isDue(story.frequency, shown[story.id], now)) story,
    ];
  }

  static bool isDue(
    LaunchStoryFrequency frequency,
    DateTime? lastShown,
    DateTime now,
  ) {
    if (lastShown == null) return true;
    return switch (frequency) {
      LaunchStoryFrequency.everyOpen => true,
      // Kunning birinchi ochilishida (mahalliy sana bo'yicha).
      LaunchStoryFrequency.daily => DateTime(
        now.year,
        now.month,
        now.day,
      ).isAfter(DateTime(lastShown.year, lastShown.month, lastShown.day)),
      LaunchStoryFrequency.weekly =>
        now.difference(lastShown) >= const Duration(days: 7),
      LaunchStoryFrequency.once => false,
    };
  }

  /// Karta ekranda ko'rindi. [activeIds] — serverdagi kartalar: o'chirilgan
  /// kartalarning yozuvlari tozalanadi.
  Future<void> markShown(
    String storyId, {
    Iterable<String> activeIds = const [],
  }) async {
    final prefs = _prefs;
    if (prefs == null) return;
    final shown = _read();
    if (activeIds.isNotEmpty) {
      final keep = {...activeIds, storyId};
      shown.removeWhere((id, _) => !keep.contains(id));
    }
    shown[storyId] = _clock();
    try {
      await prefs.setString(
        prefsKey,
        jsonEncode({
          for (final entry in shown.entries)
            entry.key: entry.value.toUtc().toIso8601String(),
        }),
      );
    } on Object {
      // Saqlanmasa — karta keyingi ochilishda yana chiqadi, xolos.
    }
  }
}
