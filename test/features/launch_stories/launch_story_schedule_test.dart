import 'dart:convert';

import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/features/launch_stories/data/launch_story.dart';
import 'package:beshkashtan_customer/features/launch_stories/domain/launch_story_schedule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

LaunchStory story(String id, LaunchStoryFrequency frequency) => LaunchStory(
  id: id,
  imageUrl: 'https://example.com/$id.jpg',
  storeTypeWire: 'household',
  frequency: frequency,
  duration: const Duration(seconds: 6),
);

void main() {
  group('isDue', () {
    final now = DateTime(2026, 12, 17, 10);

    test('hali ko‘rsatilmagan karta doim chiqadi', () {
      for (final frequency in LaunchStoryFrequency.values) {
        expect(
          LaunchStorySchedule.isDue(frequency, null, now),
          isTrue,
          reason: frequency.name,
        );
      }
    });

    test('har ochilishda — doim', () {
      expect(
        LaunchStorySchedule.isDue(LaunchStoryFrequency.everyOpen, now, now),
        isTrue,
      );
    });

    test('kuniga bir — mahalliy sana almashganda', () {
      const daily = LaunchStoryFrequency.daily;
      expect(
        LaunchStorySchedule.isDue(daily, DateTime(2026, 12, 17, 8), now),
        isFalse,
      );
      // 23:50 da ko'rilgan — ertasi kuni 00:10 da yana chiqadi.
      expect(
        LaunchStorySchedule.isDue(
          daily,
          DateTime(2026, 12, 16, 23, 50),
          DateTime(2026, 12, 17, 0, 10),
        ),
        isTrue,
      );
    });

    test('haftasiga bir — 7 kundan keyin', () {
      const weekly = LaunchStoryFrequency.weekly;
      expect(
        LaunchStorySchedule.isDue(
          weekly,
          now.subtract(const Duration(days: 6)),
          now,
        ),
        isFalse,
      );
      expect(
        LaunchStorySchedule.isDue(
          weekly,
          now.subtract(const Duration(days: 7)),
          now,
        ),
        isTrue,
      );
    });

    test('bir marta — qayta chiqmaydi', () {
      expect(
        LaunchStorySchedule.isDue(
          LaunchStoryFrequency.once,
          DateTime(2025, 1, 1),
          now,
        ),
        isFalse,
      );
    });
  });

  test('ko‘rsatilganlar saqlanadi, o‘chirilgan kartalar tozalanadi', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PrefsStore.load();
    var now = DateTime(2026, 12, 17, 9);
    final schedule = LaunchStorySchedule(prefs, clock: () => now);
    final a = story('a', LaunchStoryFrequency.daily);
    final b = story('b', LaunchStoryFrequency.once);
    final c = story('c', LaunchStoryFrequency.everyOpen);

    expect(schedule.due([a, b, c]).map((s) => s.id), ['a', 'b', 'c']);
    await schedule.markShown('a');
    await schedule.markShown('b');
    await schedule.markShown('old');
    expect(schedule.due([a, b, c]).map((s) => s.id), ['c']);

    now = DateTime(2026, 12, 18, 9);
    expect(schedule.due([a, b, c]).map((s) => s.id), ['a', 'c']);

    await schedule.markShown('c', activeIds: ['a', 'b', 'c']);
    final saved =
        jsonDecode(prefs.getString(LaunchStorySchedule.prefsKey)!) as Map;
    expect(saved.keys.toSet(), {'a', 'b', 'c'});
  });

  test('buzilgan saqlangan qiymat — hammasi yangidek', () async {
    SharedPreferences.setMockInitialValues({
      LaunchStorySchedule.prefsKey: 'not json',
    });
    final schedule = LaunchStorySchedule(await PrefsStore.load());
    expect(schedule.due([story('a', LaunchStoryFrequency.once)]), hasLength(1));
  });

  test('JSON: noto‘g‘ri yozuvlar tashlanadi, soniya chegaralanadi', () {
    final parsed = LaunchStory.fromJson({
      'id': 's1',
      'image': 'https://x/1.jpg',
      'store_type': 'household',
      'category_id': 'c1',
      'product_id': null,
      'cta': '',
      'frequency': 'weekly',
      'duration_seconds': 99,
    });
    expect(parsed.duration, const Duration(seconds: 15));
    expect(parsed.frequency, LaunchStoryFrequency.weekly);
    expect(parsed.categoryId, 'c1');
    expect(parsed.productId, isNull);
    expect(LaunchStory.fromJson({'id': 's2', 'image': ''}).isValid, isFalse);
    expect(
      LaunchStory.fromJson({'frequency': '???'}).frequency,
      LaunchStoryFrequency.daily,
    );
  });
}
