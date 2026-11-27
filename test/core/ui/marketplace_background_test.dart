import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/core/ui/widgets/marketplace_background.dart';
import 'package:beshkashtan_customer/core/ui/widgets/ofiyat_background.dart';
import 'package:beshkashtan_customer/core/ui/widgets/ornament_canvas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const themes = <StoreType?>[null, ...StoreType.values];

  for (final store in themes) {
    testWidgets('$store uses the same Ofiyat backdrop and keeps white cards', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MarketplaceBackground(
              storeType: store,
              child: const Center(child: Card(child: Text('Jami'))),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final canvas = find.byType(OrnamentCanvas);
      final ornament = find.descendant(
        of: canvas,
        matching: find.byType(SvgPicture),
      );
      final loader = tester.widget<SvgPicture>(ornament).bytesLoader;
      expect(loader, isA<SvgAssetLoader>());
      expect(
        (loader as SvgAssetLoader).assetName,
        OfiyatBackground.ornamentAsset,
      );
      final viewport = tester.getRect(canvas);
      final artwork = tester.getRect(ornament);
      expect(artwork.center.dy, greaterThan(viewport.center.dy));
      expect(artwork.right, greaterThan(viewport.right));
      expect(
        find.descendant(of: canvas, matching: find.byType(Opacity)),
        findsNothing,
      );
      expect(
        find.byType(OfiyatBackground),
        store == StoreType.restaurant ? findsOneWidget : findsNothing,
      );
      expect(
        CardTheme.of(tester.element(find.text('Jami'))).color,
        Colors.white,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
