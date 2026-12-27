import 'dart:ui' as ui;

import 'package:beshkashtan_customer/core/ui/widgets/ofiyat_background.dart';
import 'package:beshkashtan_customer/core/ui/widgets/ornament_canvas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('local ornament decodes and paints an open line-art motif', (
    tester,
  ) async {
    final paintedPixels = await tester.runAsync(() async {
      final info = await vg.loadPicture(
        const SvgAssetLoader(OrnamentCanvas.assetPath),
        null,
      );
      final image = await info.picture.toImage(480, 480);
      info.picture.dispose();
      final pixels = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      var painted = 0;
      for (var i = 3; i < pixels!.lengthInBytes; i += 4) {
        if (pixels.getUint8(i) > 128) painted++;
      }
      return painted;
    });
    expect(paintedPixels, inInclusiveRange(4000, 50000));
  });

  for (final size in [
    const Size(320, 640),
    const Size(430, 800),
    const Size(720, 320),
  ]) {
    testWidgets(
      'home ornament stays at the lower right on a white canvas at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        var taps = 0;
        final controller = ScrollController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              body: OrnamentCanvas(
                child: ListView(
                  controller: controller,
                  padding: EdgeInsets.zero,
                  children: [
                    SizedBox(
                      height: size.height * .7,
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton(
                          onPressed: () => taps++,
                          child: const Text('Savat'),
                        ),
                      ),
                    ),
                    SizedBox(height: size.height),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final background = find.byType(OrnamentCanvas);
        final ornament = find.byType(SvgPicture);
        final viewport = tester.getRect(background);
        final placement = tester.getRect(ornament);
        expect(viewport.size, size);
        final canvas = tester.widget<ColoredBox>(
          find
              .descendant(of: background, matching: find.byType(ColoredBox))
              .first,
        );
        expect(canvas.color, Colors.white);
        expect(placement.width, closeTo(placement.height, 0.01));
        expect(placement.left, greaterThan(viewport.left));
        expect(placement.right, greaterThan(viewport.right));
        expect(placement.center.dy, greaterThan(viewport.height * .70));
        expect(placement.bottom, greaterThan(viewport.bottom));
        expect(
          find.ancestor(of: ornament, matching: find.byType(ExcludeSemantics)),
          findsWidgets,
        );
        expect(
          tester.semantics.simulatedAccessibilityTraversal().any(
            (node) => node.label == 'Savat',
          ),
          isTrue,
        );

        await tester.tap(find.text('Savat'));
        expect(taps, 1);
        await tester.dragFrom(
          Offset(size.width - 20, placement.center.dy),
          const Offset(0, -120),
        );
        await tester.pumpAndSettle();
        expect(controller.offset, greaterThan(0));
        expect(tester.getRect(ornament), placement);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Ofiyat screens: white canvas without ornament, cards keep style',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OfiyatBackground(
              child: Center(child: Card(child: Text('Osh'))),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SvgPicture), findsNothing);
      expect(find.byType(OrnamentCanvas), findsNothing);
      final canvas = tester.widget<ColoredBox>(
        find
            .descendant(
              of: find.byType(OfiyatBackground),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(canvas.color, Colors.white);
      final cardTheme = CardTheme.of(tester.element(find.text('Osh')));
      expect(cardTheme.elevation, OfiyatBackground.cardElevation);
      expect(cardTheme.shadowColor, OfiyatBackground.cardShadow);
    },
  );
}
