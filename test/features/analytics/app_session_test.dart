import 'dart:convert';

import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/features/analytics/domain/app_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sessiya: qachon yangisi boshlanadi, ekrandagi vaqt qanday hisoblanadi.
void main() {
  late DateTime now;
  late List<(String, Map<String, Object?>)> events;
  late PrefsStore prefs;
  var counter = 0;

  String nextId() {
    counter++;
    return '00000000-0000-4000-8000-${counter.toString().padLeft(12, '0')}';
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await PrefsStore.load();
    now = DateTime(2026, 12, 16, 10);
    events = [];
    counter = 0;
  });

  AppSessionController session() => AppSessionController(
    emit: (type, props) => events.add((type, Map.of(props))),
    prefs: prefs,
    clock: () => now,
    newId: nextId,
  );

  test('ilova ochilganda sessiya boshlanadi', () {
    final s = session();
    expect(s.id, isNull);

    s.start();
    s.start(); // ikkinchi chaqiruv hech narsa qilmaydi

    expect(s.id, '00000000-0000-4000-8000-000000000001');
    expect(events.single.$1, 'session_start');
    expect(events.single.$2, {'launch': 'cold'});
  });

  test('fonga ketganda ekrandagi vaqt yuboriladi, qisqa tanaffus — davom', () {
    final s = session()..start();
    now = now.add(const Duration(minutes: 2));
    s.onBackground();
    s.onBackground(); // `hidden` dan keyin `paused` — takror yozilmaydi

    now = now.add(const Duration(minutes: 10));
    s.onForeground();
    s.onForeground(); // tizim oynasidan qaytish — fonga ketmagan

    now = now.add(const Duration(minutes: 1));
    s.onBackground();

    expect(s.id, '00000000-0000-4000-8000-000000000001');
    expect(events.map((e) => e.$1), [
      'session_start',
      'app_background',
      'app_foreground',
      'app_background',
    ]);
    // Fondagi 10 daqiqa ekrandagi vaqtga qo'shilmaydi.
    expect(events[1].$2, {'active_ms': 120000});
    expect(events[3].$2, {'active_ms': 180000});
  });

  test('fonda 30 daqiqadan ko‘p tursa — yangi sessiya', () {
    final s = session()..start();
    now = now.add(const Duration(minutes: 1));
    s.onBackground();
    now = now.add(const Duration(minutes: 31));
    s.onForeground();

    expect(s.id, '00000000-0000-4000-8000-000000000002');
    expect(events.last.$1, 'session_start');
    expect(events.last.$2, {'launch': 'resume'});

    now = now.add(const Duration(seconds: 30));
    s.onBackground();
    expect(events.last.$2, {'active_ms': 30000});
  });

  test('tizim jarayonni o‘ldirsa ham 30 daqiqa ichida o‘sha sessiya', () async {
    final first = session()..start();
    now = now.add(const Duration(minutes: 3));
    first.onBackground();
    await Future<void>.delayed(Duration.zero);
    expect(
      (jsonDecode(prefs.getString(AppSessionController.prefsKey)!)
          as Map)['id'],
      first.id,
    );

    // Jarayon qayta ishga tushdi.
    events.clear();
    now = now.add(const Duration(minutes: 5));
    final second = session()..start();

    expect(second.id, first.id);
    expect(events.single.$1, 'app_foreground');
    expect(events.single.$2, {'launch': 'cold'});
    now = now.add(const Duration(minutes: 1));
    second.onBackground();
    expect(events.last.$2, {'active_ms': 240000});
  });

  test('uzoq vaqtdan keyin qayta ochilsa — yangi sessiya', () async {
    final first = session()..start();
    first.onBackground();
    await Future<void>.delayed(Duration.zero);

    events.clear();
    now = now.add(const Duration(hours: 2));
    final second = session()..start();

    expect(second.id, isNot(first.id));
    expect(events.single.$1, 'session_start');
  });

  test('buzilgan saqlangan holat — yangi sessiya', () async {
    await prefs.setString(AppSessionController.prefsKey, '{"id": 5}');
    final s = session()..start();
    expect(events.single.$1, 'session_start');
    expect(s.id, isNotNull);
  });
}
