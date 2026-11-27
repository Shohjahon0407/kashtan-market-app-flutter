import 'dart:ui' as ui;

import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/core/ui/widgets/marketplace_background.dart';
import 'package:beshkashtan_customer/core/ui/widgets/ofiyat_background.dart';
import 'package:beshkashtan_customer/core/ui/widgets/ornament_canvas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const themes = <StoreType?>[null, ...StoreType.values];

  testWidgets('each local marketplace ornament decodes as distinct line art', (
    tester,
  ) async {
    final assets = themes.map(MarketplaceBackground.ornamentFor).toSet();
    expect(assets, hasLength(themes.length));
    final coverage = await tester.runAsync(() async {
      final counts = <String, int>{};
      for (final asset in assets) {
        final info = await vg.loadPicture(SvgAssetLoader(asset), null);
        final image = await info.picture.toImage(360, 360);
        info.picture.dispose();
        final rgba = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        image.dispose();
        counts[asset] = [
          for (var i = 3; i < rgba.lengthInBytes; i += 4)
            if (rgba.getUint8(i) > 128) i,
        ].length;
      }
      return counts;
    });
    for (final asset in assets) {
      expect(coverage?[asset], inInclusiveRange(1000, 34000), reason: asset);
    }
  });

  for (final store in themes) {
    testWidgets('$store preserves white action cards in quiet views', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MarketplaceBackground(
              storeType: store,
              quiet: true,
              child: const Center(child: Card(child: Text('Jami'))),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final canvas = tester.widget<OrnamentCanvas>(find.byType(OrnamentCanvas));
      expect(canvas.asset, MarketplaceBackground.ornamentFor(store));
      expect(canvas.opacity, store == StoreType.restaurant ? 1 : .55);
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
