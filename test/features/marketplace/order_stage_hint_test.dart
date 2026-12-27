import 'package:beshkashtan_customer/features/orders/data/order_models.dart';
import 'package:beshkashtan_customer/features/orders/presentation/widgets/order_stage_stepper.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'kuryer biriktirilmagan bo\'lsa "Kuryer do\'konga yo\'l oldi" yo\'q',
    () {
      final l10n = lookupAppLocalizations(const Locale('uz'));
      expect(
        OrderStageStepper.stageHint(
          l10n,
          CustomerOrderStage.accepted,
          courierAssigned: false,
        ),
        l10n.orderStageStorePreparingHint,
      );
      expect(
        OrderStageStepper.stageHint(l10n, CustomerOrderStage.accepted),
        l10n.orderStagePreparingHint,
      );
    },
  );
}
