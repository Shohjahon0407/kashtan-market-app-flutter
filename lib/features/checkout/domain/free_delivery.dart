import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json_read.dart';
import '../../../core/network/network_providers.dart';
import '../../auth/domain/auth_controller.dart';

typedef DeliveryAllowance = ({int limit, int left, bool guest});

final allowanceProvider = FutureProvider.autoDispose<DeliveryAllowance?>((
  ref,
) async {
  final (authenticated, _) = ref.watch(
    authControllerProvider.select((s) => (s.isAuthenticated, s.user?.id)),
  );
  final guest = !authenticated;
  if (await DeviceIdInterceptor.promotionDevice() == null || !ref.mounted) {
    return null;
  }
  final data = JsonRead.map(
    await ref.read(apiClientProvider).post(Api.promotion),
  );
  if (data == null) return null;
  final limit = JsonRead.integer(data['limit']);
  final left = JsonRead.integer(data['remaining']);
  if (limit <= 0 || left < 0 || left > limit) return null;
  return (limit: limit, left: left, guest: guest);
}, retry: (_, _) => null);
