import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/features/recommendations/domain/interaction_tracker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ilova faolligi hodisalari: sessiya ID, ekran, harakat va navbat chegarasi.
void main() {
  late DateTime now;
  late List<List<Map<String, Object?>>> sent;
  late PrefsStore prefs;
  String? session;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await PrefsStore.load();
    now = DateTime(2026, 12, 16, 12);
    sent = [];
    session = 'sess-1';
  });

  InteractionTracker tracker() => InteractionTracker(
    send: (events) async => sent.add(List.of(events)),
    sessionId: () => session,
    prefs: prefs,
    clock: () => now,
  );

  test('har hodisaga joriy sessiya ID qo‘shiladi', () {
    final t = tracker()
      ..recordLifecycle('session_start', props: {'launch': 'cold'})
      ..recordScreen('home')
      ..recordScreen(
        'product_detail',
        props: {'product_id': 'p1', 'from': 'home'},
      )
      ..recordAction('banner_click', props: {'banner_id': '7'})
      ..recordSearch('termos')
      ..recordCartAdd('p1');
    session = 'sess-2';
    t.recordScreen('cart');

    final at = now.toUtc().toIso8601String();
    expect(t.pending[0], {
      'type': 'session_start',
      'props': {'launch': 'cold'},
      'at': at,
      'session_id': 'sess-1',
    });
    expect(t.pending[1], {
      'type': 'screen_view',
      'name': 'home',
      'at': at,
      'session_id': 'sess-1',
    });
    expect(t.pending[2]['props'], {'product_id': 'p1', 'from': 'home'});
    expect(t.pending[3], {
      'type': 'action',
      'name': 'banner_click',
      'props': {'banner_id': '7'},
      'at': at,
      'session_id': 'sess-1',
    });
    expect(t.pending[4]['session_id'], 'sess-1'); // qidiruv
    expect(t.pending[5]['session_id'], 'sess-1'); // savat
    expect(t.pending[6]['session_id'], 'sess-2');
  });

  test('sessiya boshlanmagan bo‘lsa hodisa ID’siz ketadi', () {
    session = null;
    final t = tracker()..recordScreen('home');
    expect(t.pending.single.containsKey('session_id'), isFalse);
  });

  test('bo‘sh nom yozilmaydi', () {
    final t = tracker()
      ..recordScreen('')
      ..recordAction('');
    expect(t.pending, isEmpty);
  });

  test(
    'ekranlar alohida navbatda: muhim hodisalarni siqib chiqarmaydi',
    () async {
      final t = InteractionTracker(
        send: (_) async => throw StateError('oflayn'),
        sessionId: () => session,
        prefs: prefs,
        clock: () => now,
      );
      t.recordCartAdd('p1');
      for (var i = 0; i < InteractionTracker.maxActivity + 50; i++) {
        t.recordScreen('s$i');
      }
      await Future<void>.delayed(Duration.zero);

      final screens = t.pending
          .where((e) => e['type'] == 'screen_view')
          .toList();
      expect(screens, hasLength(InteractionTracker.maxActivity));
      expect(screens.first['name'], 's50'); // eng eskilari tashlanadi
      expect(t.pending.where((e) => e['type'] == 'add_to_cart'), hasLength(1));
    },
  );

  test(
    'sessiya boshlanishi darhol yuboriladi, ekranlar yig‘ilib ketadi',
    () async {
      final t = tracker();
      now = now.add(const Duration(seconds: 20));
      t.recordLifecycle('session_start', props: {'launch': 'cold'});
      await Future<void>.delayed(Duration.zero);
      expect(sent.single.single['type'], 'session_start');

      for (var i = 0; i < 10; i++) {
        t.recordScreen('s$i');
      }
      await Future<void>.delayed(Duration.zero);
      expect(sent, hasLength(1)); // 40 taga yetmagan, 15 soniya o'tmagan

      await t.flush(); // ilova fonga ketdi
      expect(sent.last, hasLength(10));
    },
  );

  test('yuborish ketayotganda fonga ketsa — qolganlari ham ketadi', () async {
    final t = tracker();
    now = now.add(const Duration(seconds: 20));
    t.recordScreen('home'); // 15 soniya o'tgan — yuborish boshlanadi
    t.recordLifecycle('app_background', props: {'active_ms': 5000});
    await t.flush(); // ilova fonga ketdi: yuborish hali tugamagan
    await Future<void>.delayed(Duration.zero);

    expect(sent.expand((batch) => batch).map((e) => e['type']), [
      'screen_view',
      'app_background',
    ]);
    expect(t.pending, isEmpty);
  });

  test('faollik hodisalari ilova yopilsa ham saqlanadi', () async {
    tracker()
      ..recordScreen('home')
      ..recordAction('store_switch', props: {'to': 'grocery'});
    await Future<void>.delayed(Duration.zero);

    final restored = tracker();
    expect(restored.pending.map((e) => e['type']), ['screen_view', 'action']);
  });
}
