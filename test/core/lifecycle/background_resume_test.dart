import 'package:beshkashtan_customer/core/ui/lifecycle/background_resume.dart';
import 'package:beshkashtan_customer/core/utils/async_value_x.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tizim oynasidan (inactive → resumed) keyin yangilanmaydi', () {
    final resume = BackgroundResume();
    expect(resume.shouldRefresh(AppLifecycleState.inactive), isFalse);
    expect(resume.shouldRefresh(AppLifecycleState.resumed), isFalse);
  });

  test('haqiqiy fondan qaytishda bir marta yangilanadi', () {
    final resume = BackgroundResume();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
    ]) {
      expect(resume.shouldRefresh(state), isFalse);
    }
    expect(resume.shouldRefresh(AppLifecycleState.resumed), isTrue);
    // Keyingi ruxsat oynasi yana yangilamaydi.
    resume.shouldRefresh(AppLifecycleState.inactive);
    expect(resume.shouldRefresh(AppLifecycleState.resumed), isFalse);
  });

  test('qayta yuklashda ekrandagi qiymat saqlanadi', () async {
    var fail = false;
    final provider = FutureProvider<int>((ref) async {
      if (fail) throw StateError('tarmoq');
      return 7;
    }, retry: (_, _) => null);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.listen(provider, (_, _) {});

    // Birinchi yuklash — qiymat yo'q, o'zgarishsiz.
    expect(container.read(provider).keepingShownValue.isLoading, isTrue);
    await container.read(provider.future);

    container.invalidate(provider);
    final reloading = container.read(provider);
    expect(reloading.isLoading, isTrue);
    expect(reloading.keepingShownValue, isA<AsyncData<int>>());
    expect(reloading.keepingShownValue.value, 7);

    fail = true;
    container.invalidate(provider);
    await expectLater(container.read(provider.future), throwsStateError);
    final failed = container.read(provider);
    expect(failed.hasError, isTrue);
    expect(failed.keepingShownValue.hasError, isFalse);
    expect(failed.keepingShownValue.value, 7);
  });
}
