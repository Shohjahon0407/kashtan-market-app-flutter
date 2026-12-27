import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/features/recommendations/domain/interaction_tracker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ro'yxatdagi harakatlar: ko'rsatildi, bosildi, savat, sevimli, kategoriya,
/// vitrina bo'limi va qidiruv natijasi.
void main() {
  late DateTime now;
  late List<List<Map<String, Object?>>> sent;
  late List<ProductViewSignal?> signals;
  late PrefsStore prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await PrefsStore.load();
    now = DateTime(2026, 12, 14, 12);
    sent = [];
    signals = [];
  });

  InteractionTracker tracker() => InteractionTracker(
    send: (events) async => sent.add(List.of(events)),
    prefs: prefs,
    clock: () => now,
    onActivity: signals.add,
  );

  const shelf = ProductTrack(source: 'shelf', position: 2, collectionId: '12');

  test('ko‘rsatilish sessiyada bir joyda bir marta yoziladi', () {
    final t = tracker();
    t
      ..recordImpression('p1', shelf, storeType: StoreType.household)
      ..recordImpression('p1', shelf, storeType: StoreType.household)
      // Boshqa joyda (asosiy ro'yxat) — alohida ko'rsatilish.
      ..recordImpression('p1', const ProductTrack(source: 'grid', position: 0));

    expect(t.pending, hasLength(2));
    expect(t.pending.first, {
      'type': 'impression',
      'product_id': 'p1',
      'source': 'shelf',
      'position': 2,
      'collection_id': 12,
      'store_type': 'household',
      'at': now.toUtc().toIso8601String(),
    });
    expect(t.pending.last.containsKey('collection_id'), isFalse);
    // Ko'rsatilish "faollik" emas: «Siz uchun» qayta yuklanmaydi.
    expect(signals, isEmpty);
  });

  test('ko‘rsatilishlar 40 taga yetguncha yuborilmaydi', () async {
    final t = tracker();
    for (var i = 0; i < 39; i++) {
      t.recordImpression('p$i', const ProductTrack(source: 'grid'));
    }
    await Future<void>.delayed(Duration.zero);
    expect(sent, isEmpty);

    t.recordImpression('p39', const ProductTrack(source: 'grid'));
    await Future<void>.delayed(Duration.zero);
    expect(sent.single, hasLength(40));
    expect(t.pending, isEmpty);
  });

  test('bosish va niyat hodisalari', () {
    final t = tracker();
    t
      ..recordClick('p1', shelf, storeType: StoreType.household)
      ..recordCartAdd('p1', storeType: StoreType.household)
      ..recordFavorite('p2')
      ..recordCategoryView('cat-1', storeType: StoreType.household)
      ..recordCategoryView('cat-1')
      ..recordCollectionView('12')
      ..recordCollectionView('12')
      ..recordCollectionView('not-a-number');

    expect(t.pending.map((e) => e['type']), [
      'click',
      'add_to_cart',
      'favorite',
      'category_view',
      'collection_view',
    ]);
    expect(t.pending.first['collection_id'], 12);
    expect(t.pending[3]['category_id'], 'cat-1');
    expect(t.pending[4]['collection_id'], 12);
    // Savat va sevimli — faollik (tavsiyalar yangilanadi); bosish emas.
    expect(signals, hasLength(2));
  });

  test('qidiruv natijasi bosilsa: search_click va qidiruv yakuniy', () {
    final t = tracker();
    t
      ..recordSearch('ter', storeType: StoreType.household, resultCount: 9)
      ..recordSearch('termos', storeType: StoreType.household, resultCount: 4)
      ..recordClick(
        'p7',
        const ProductTrack(source: 'search', position: 1, query: ' Termos '),
        storeType: StoreType.household,
      );

    // "ter" → "termos" bitta qidiruvga birlashadi.
    expect(t.pending.map((e) => e['type']), ['search', 'search_click']);
    expect(t.pending.first['query'], 'termos');
    expect(t.pending.first['result_count'], 4);
    expect(t.pending.first['final'], isTrue);
    expect(t.pending.last['query'], 'Termos');
    expect(t.pending.last['position'], 1);
  });

  test('natijasiz qidiruv result_count=0 bilan yoziladi', () {
    final t = tracker()..recordSearch('epoksi', resultCount: 0);
    expect(t.pending.single['result_count'], 0);
    expect(t.pending.single.containsKey('final'), isFalse);
  });
}
