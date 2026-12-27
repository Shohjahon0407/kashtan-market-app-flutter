import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/store_scope/store_type.dart';
import '../../recommendations/domain/interaction_tracker.dart';

/// Buyurtma tugmasi yopiq turgan sababni «Faollik»ka yozadi.
///
/// Savat ekrani tez-tez qayta quriladi va yashirin tabda ham tirik turadi:
/// sabab faqat ekran ko'rinib turganda va o'zgarganda (bir marta) yoziladi.
mixin CheckoutBlockedReporter<T extends ConsumerStatefulWidget>
    on ConsumerState<T> {
  String? _reported;

  /// `build` ichida, holat aniq bo'lganda (yuklanish/xato yo'q) chaqiriladi.
  void reportCheckoutBlocked(StoreType storeType, String? reason) {
    final shown = TickerMode.valuesOf(context).enabled ? reason : null;
    if (shown == _reported) return;
    _reported = shown;
    if (shown == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(interactionTrackerProvider)
          .recordAction(
            'checkout_blocked',
            props: {'reason': shown, 'store_type': storeType.wire},
          );
    });
  }
}
