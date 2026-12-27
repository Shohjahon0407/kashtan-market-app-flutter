import 'package:beshkashtan_customer/features/home/data/working_hours.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 2026-12-21 — dushanba. Toshkent vaqti UTC'dan 5 soat oldinda.
  DateTime tashkent(int day, int hour, [int minute = 0]) =>
      DateTime.utc(2026, 12, day, hour - 5, minute);

  String describe(WorkingHours hours, DateTime now) =>
      switch (hours.stateAt(now)) {
        null => 'yashirin',
        StoreOpen(:final until) => 'ochiq $until',
        StoreClosed(:final opensAt, :final tomorrow) =>
          'yopiq $opensAt${tomorrow ? ' ertaga' : ''}',
      };

  test('kiritilmagan yoki buzuq vaqt ko‘rsatilmaydi', () {
    for (final json in [
      null,
      <String, dynamic>{},
      <Object>[],
      {
        'mon': ['9', '22:00'],
      },
      {'mon': '09:00'},
    ]) {
      expect(
        describe(WorkingHours.fromJson(json), tashkent(21, 12)),
        'yashirin',
      );
    }
  });

  test('ochilish, yopilish va dam olish kuni', () {
    final hours = WorkingHours.fromJson({
      'mon': ['09:00', '22:00'],
      'tue': ['10:00', '22:00'],
    });
    expect(describe(hours, tashkent(21, 8, 59)), 'yopiq 09:00');
    expect(describe(hours, tashkent(21, 9)), 'ochiq 22:00');
    expect(describe(hours, tashkent(21, 22)), 'yopiq 10:00 ertaga');
    expect(describe(hours, tashkent(22, 23)), 'yopiq null');
  });

  test('yarim tundan o‘tuvchi smena va kecha-kunduz', () {
    final night = WorkingHours.fromJson({
      'mon': ['18:00', '02:00'],
    });
    expect(describe(night, tashkent(21, 23)), 'ochiq 02:00');
    expect(describe(night, tashkent(22, 5 - 4)), 'ochiq 02:00');
    expect(describe(night, tashkent(22, 2)), 'yopiq null');
    final always = WorkingHours.fromJson({
      'mon': ['00:00', '00:00'],
    });
    expect(describe(always, tashkent(21, 15)), 'ochiq null');
  });
}
