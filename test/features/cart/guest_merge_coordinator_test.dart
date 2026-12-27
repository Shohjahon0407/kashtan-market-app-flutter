import 'package:beshkashtan_customer/core/network/api_failure.dart';
import 'package:beshkashtan_customer/core/network/connectivity_controller.dart';
import 'package:beshkashtan_customer/core/storage/account_scope.dart';
import 'package:beshkashtan_customer/features/cart/data/cart_api.dart';
import 'package:beshkashtan_customer/features/cart/domain/cart_controller.dart';
import 'package:beshkashtan_customer/features/cart/domain/offline_cart_queue.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCartApi extends Mock implements CartApi {}

class _MockQueue extends Mock implements OfflineCartQueue {}

class _Recovery extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final _recovery = NotifierProvider<_Recovery, int>(_Recovery.new);

({ProviderContainer container, _MockCartApi api, _MockQueue queue}) _setup() {
  final api = _MockCartApi();
  final queue = _MockQueue();
  when(() => api.completeGuestMerge()).thenAnswer((_) async {});
  when(() => queue.adoptMergedGuestQueue()).thenAnswer((_) async {});
  when(() => queue.flush()).thenAnswer((_) async {});
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      accountScopeProvider.overrideWith((ref) => 'user_one'),
      cartApiProvider.overrideWithValue(api),
      offlineCartQueueProvider.overrideWithValue(queue),
      connectivityRecoveryProvider.overrideWith((ref) => ref.watch(_recovery)),
    ],
  );
  addTearDown(container.dispose);
  return (container: container, api: api, queue: queue);
}

void main() {
  for (final failure in <ApiFailure>[
    const UnauthorizedFailure('Guest savat tokeni yaroqsiz.'),
    const ValidationFailure('', {
      'reason_code': ['guest_cart_merged_elsewhere'],
    }),
  ]) {
    test(
      'rejected guest token (${failure.runtimeType}) is cleared, not retried '
      'on every checkout preflight',
      () async {
        final f = _setup();
        when(() => f.api.mergeGuestCart()).thenThrow(failure);
        await f.container.read(guestCartCoordinatorProvider).mergeIfNeeded();
        verify(() => f.api.completeGuestMerge()).called(1);
        verify(() => f.queue.adoptMergedGuestQueue()).called(1);
      },
    );
  }

  test('cart count asked before the merge is asked again after it', () async {
    final f = _setup();
    var merged = false;
    when(
      () => f.api.overview(),
    ).thenAnswer((_) async => merged ? {'household': 3} : <String, int>{});
    when(() => f.api.mergeGuestCart()).thenAnswer((_) async => merged = true);
    f.container.listen(cartCountsProvider, (_, _) {});
    expect(await f.container.read(cartCountsProvider.future), isEmpty);
    await f.container.read(guestCartCoordinatorProvider).mergeIfNeeded();
    expect(await f.container.read(cartCountsProvider.future), {'household': 3});
  });

  test('failed cart count is asked again when the network returns', () async {
    final f = _setup();
    when(() => f.api.overview()).thenThrow(const NetworkFailure());
    f.container.listen(cartCountsProvider, (_, _) {});
    await expectLater(
      f.container.read(cartCountsProvider.future),
      throwsA(isA<NetworkFailure>()),
    );
    when(() => f.api.overview()).thenAnswer((_) async => {'household': 1});
    f.container.read(_recovery.notifier).bump();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(await f.container.read(cartCountsProvider.future), {'household': 1});
  });

  test('transient merge failure keeps the token for a later retry', () async {
    final f = _setup();
    when(() => f.api.mergeGuestCart()).thenThrow(const NetworkFailure());
    await expectLater(
      f.container.read(guestCartCoordinatorProvider).mergeIfNeeded(),
      throwsA(isA<NetworkFailure>()),
    );
    verifyNever(() => f.api.completeGuestMerge());
  });
}
