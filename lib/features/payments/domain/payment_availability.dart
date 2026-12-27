import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/storage/account_scope.dart';
import '../../../core/store_scope/store_type.dart';
import '../data/payments_api.dart';

/// One switch for checkout, order actions and payment initiation.
/// Existing order payment/status data remains unchanged.
final paymeEnabledProvider = Provider<bool>((_) => AppConfig.paymeEnabled);
final paymeAllowsSandboxProvider = Provider<bool>(
  (_) => AppConfig.paymeAllowSandbox,
);

/// No network request when the build gate is off; old/offline backends fail
/// closed. This endpoint contains capabilities only, never merchant secrets.
final paymentCapabilitiesProvider = FutureProvider<Map<String, bool>>((
  ref,
) async {
  if (!ref.watch(paymeEnabledProvider)) return const {};
  ref.watch(accountScopeProvider);
  final allowSandbox = ref.watch(paymeAllowsSandboxProvider);
  try {
    final capabilities = await ref.watch(paymentsApiProvider).availability();
    _capabilityFailures = 0;
    return {
      for (final store in StoreType.values)
        store.wire: capabilities.allowsPayme(store, allowSandbox: allowSandbox),
    };
  } on NotFoundFailure {
    // Eski backend: endpoint yo'q — qayta so'rash foydasiz.
    return const {};
  } on Object {
    // Sekin/uzilgan tarmoqda xato butun sessiya davomida "Payme yo'q" bo'lib
    // keshlanib qolmasin: biroz keyin qayta so'raladi (20 s, 40 s, ... 5 daq;
    // checkout ochilganda baribir darhol qayta tekshiriladi).
    final delay = Duration(
      seconds: (20 << _capabilityFailures.clamp(0, 4)).clamp(20, 300),
    );
    _capabilityFailures++;
    final retry = Timer(delay, ref.invalidateSelf);
    ref.onDispose(retry.cancel);
    return const {_temporary: true};
  }
});

const _temporary = '_temporary_error';

enum PaymeAvailability { loading, available, disabled, temporarilyUnavailable }

final paymeStatusProvider = Provider.family<PaymeAvailability, StoreType>((
  ref,
  store,
) {
  if (!ref.watch(paymeEnabledProvider)) return PaymeAvailability.disabled;
  final caps = ref.watch(paymentCapabilitiesProvider);
  if (caps.isLoading && !caps.hasValue) return PaymeAvailability.loading;
  if (caps.hasError || caps.value?[_temporary] == true) {
    return PaymeAvailability.temporarilyUnavailable;
  }
  return caps.value?[store.wire] == true
      ? PaymeAvailability.available
      : PaymeAvailability.disabled;
});

var _capabilityFailures = 0;

final paymeAvailableProvider = Provider.family<bool, StoreType>((ref, store) {
  return ref.watch(paymeEnabledProvider) &&
      ref.watch(paymentCapabilitiesProvider).value?[store.wire] == true;
});
