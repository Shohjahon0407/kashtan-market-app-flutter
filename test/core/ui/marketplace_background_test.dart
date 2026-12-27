import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/core/ui/widgets/marketplace_background.dart';
import 'package:beshkashtan_customer/core/ui/widgets/ofiyat_background.dart';
import 'package:beshkashtan_customer/core/ui/widgets/ornament_canvas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, Widget body) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: body)));
  await tester.pumpAndSettle();
}

void main() {
  for (final store in <StoreType?>[null, ...StoreType.values]) {
    testWidgets('$store screens have a plain canvas and flat white cards', (
      tester,
    ) async {
      await _pump(
        tester,
        MarketplaceBackground(
          storeType: store,
          child: const Center(child: Card(child: Text('Jami'))),
        ),
      );
      // Naqsh faqat bosh sahifada — do'kon ekranlarida yo'q.
      expect(find.byType(OrnamentCanvas), findsNothing);
      expect(find.byType(SvgPicture), findsNothing);
      expect(
        find.byType(OfiyatBackground),
        store == StoreType.restaurant ? findsOneWidget : findsNothing,
      );
      final cardTheme = CardTheme.of(tester.element(find.text('Jami')));
      expect(cardTheme.color, Colors.white);
      if (store != StoreType.restaurant) {
        // Soyasiz, chegarali kartochka.
        expect(cardTheme.elevation, 0);
        expect(
          (cardTheme.shape! as RoundedRectangleBorder).side.color,
          MarketplaceSurface.outline,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('home ornament is blurred and sits at the lower right', (
    tester,
  ) async {
    await _pump(
      tester,
      const MarketplaceBackground(
        ornament: true,
        child: Center(child: Card(child: Text('Jami'))),
      ),
    );
    final canvas = find.byType(OrnamentCanvas);
    expect(canvas, findsOneWidget);
    final ornament = find.descendant(
      of: canvas,
      matching: find.byType(SvgPicture),
    );
    final loader = tester.widget<SvgPicture>(ornament).bytesLoader;
    expect((loader as SvgAssetLoader).assetName, OrnamentCanvas.assetPath);
    expect(
      find.ancestor(of: ornament, matching: find.byType(ImageFiltered)),
      findsOneWidget,
    );
    final viewport = tester.getRect(canvas);
    final artwork = tester.getRect(ornament);
    expect(artwork.center.dy, greaterThan(viewport.center.dy));
    expect(artwork.right, greaterThan(viewport.right));
    expect(CardTheme.of(tester.element(find.text('Jami'))).elevation, 0);
    expect(tester.takeException(), isNull);
  });
}
