import 'dart:async';

import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/network/api_failure.dart';
import 'package:beshkashtan_customer/core/storage/account_scope.dart';
import 'package:beshkashtan_customer/core/storage/json_disk_cache.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/features/catalog/data/catalog_api.dart';
import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/catalog/domain/catalog_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockCatalogApi extends Mock implements CatalogApi {}

class _MockCache extends Mock implements JsonDiskCache {}

Map<String, dynamic> _json(String name) => {
  'id': 'p1',
  'name': name,
  'price': '10000.00',
  'store_type': 'household',
};

void main() {
  late PrefsStore prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await PrefsStore.load();
  });

  ProviderContainer containerFor(
    CatalogApi api,
    JsonDiskCache cache, {
    String? owner,
  }) {
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        prefsStoreProvider.overrideWithValue(prefs),
        catalogApiProvider.overrideWithValue(api),
        jsonDiskCacheProvider.overrideWithValue(cache),
        if (owner != null) accountScopeProvider.overrideWithValue(owner),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test(
    'sekin tarmoqda keshdagi mahsulot darhol, yangisi keyin keladi',
    () async {
      final api = _MockCatalogApi();
      final cache = _MockCache();
      final network = Completer<ProductDetail>();
      when(() => api.fetchDetail('p1')).thenAnswer((_) => network.future);
      when(() => cache.read(any())).thenAnswer((_) async => _json('Eski'));
      final container = containerFor(api, cache);
      final provider = productDetailProvider('p1');
      container.listen(provider, (_, _) {});

      final shown = await container.read(provider.future);
      expect(shown.product.name, 'Eski');

      network.complete(ProductDetail.fromJson(_json('Yangi')));
      await Future<void>.delayed(Duration.zero);
      final refreshed = await container.read(provider.future);
      expect(refreshed.product.name, 'Yangi');
      // Yangilash tarmoqqa ikkinchi marta chiqmaydi.
      verify(() => api.fetchDetail('p1')).called(1);
    },
  );

  for (final failure in [const NotFoundFailure(), const ForbiddenFailure()]) {
    test('cached product never overrides ${failure.runtimeType}', () async {
      final api = _MockCatalogApi();
      final cache = _MockCache();
      when(() => api.fetchDetail('p1')).thenAnswer((_) async => throw failure);
      when(() => cache.read(any())).thenAnswer((_) async => _json('Eski'));
      final container = containerFor(api, cache);
      final provider = productDetailProvider('p1');
      container.listen(provider, (_, _) {});
      await expectLater(
        container.read(provider.future),
        throwsA(same(failure)),
      );
    });
  }

  test('offline product review metadata is scoped by account', () async {
    final api = _MockCatalogApi();
    final cache = _MockCache();
    when(
      () => api.fetchDetail('p1'),
    ).thenAnswer((_) async => throw const NetworkFailure());
    when(() => cache.read(any())).thenAnswer((_) async => _json('offline'));
    for (final owner in ['user_one', 'user_two']) {
      final container = containerFor(api, cache, owner: owner);
      final provider = productDetailProvider('p1');
      container.listen(provider, (_, _) {});
      await container.read(provider.future);
      verify(() => cache.read(any(that: contains(owner)))).called(1);
    }
  });

  test('tez tarmoqda kesh emas, tarmoq javobi ko\'rsatiladi', () async {
    final api = _MockCatalogApi();
    final cache = _MockCache();
    when(
      () => api.fetchDetail('p1'),
    ).thenAnswer((_) async => ProductDetail.fromJson(_json('Yangi')));
    when(() => cache.read(any())).thenAnswer((_) async => _json('Eski'));
    final container = containerFor(api, cache);
    final provider = productDetailProvider('p1');
    container.listen(provider, (_, _) {});
    final detail = await container.read(provider.future);
    expect(detail.product.name, 'Yangi');
  });

  test('kesh yo\'q va tarmoq xato — xato qaytadi', () async {
    final api = _MockCatalogApi();
    final cache = _MockCache();
    when(
      () => api.fetchDetail('p1'),
    ).thenAnswer((_) async => throw const NetworkFailure());
    when(() => cache.read(any())).thenAnswer((_) async => null);
    final container = containerFor(api, cache);
    final provider = productDetailProvider('p1');
    container.listen(provider, (_, _) {});
    await expectLater(
      container.read(provider.future),
      throwsA(isA<NetworkFailure>()),
    );
  });

  test('tarmoq xato bo\'lsa keshdagi mahsulot ko\'rsatiladi', () async {
    final api = _MockCatalogApi();
    final cache = _MockCache();
    when(
      () => api.fetchDetail('p1'),
    ).thenAnswer((_) async => throw const NetworkFailure());
    when(() => cache.read(any())).thenAnswer((_) async => _json('Eski'));
    final container = containerFor(api, cache);
    final provider = productDetailProvider('p1');
    container.listen(provider, (_, _) {});
    final detail = await container.read(provider.future);
    expect(detail.product.name, 'Eski');
  });
}
