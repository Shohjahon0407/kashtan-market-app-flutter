import 'package:beshkashtan_customer/core/ui/widgets/ornament_canvas.dart';
import 'package:beshkashtan_customer/core/ui/widgets/ornament_loading.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host({
  bool reducedMotion = false,
  OrnamentLoading loader = const OrnamentLoading(),
}) => MaterialApp(
  locale: const Locale('uz'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      disableAnimations: reducedMotion,
      textScaler: TextScaler.linear(reducedMotion ? 2 : 1),
    ),
    child: child!,
  ),
  home: Scaffold(body: loader),
);

void main() {
  testWidgets('reuses the background SVG and animates the highlight', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    expect(find.byType(SvgPicture), findsNothing);
    await tester.pump(const Duration(milliseconds: 140));
    final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(
      (svg.bytesLoader as SvgAssetLoader).assetName,
      OrnamentCanvas.assetPath,
    );
    final node = tester.getSemantics(find.byType(OrnamentLoading));
    expect(node.label, 'Yuklanmoqda...');

    final animation =
        tester
                .widget<AnimatedBuilder>(
                  find.descendant(
                    of: find.byType(OrnamentLoading),
                    matching: find.byType(AnimatedBuilder),
                  ),
                )
                .animation
            as Animation<double>;
    final initial = animation.value;
    await tester.pump(const Duration(milliseconds: 450));
    expect(animation.value, greaterThan(initial));

    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets(
    'reduced motion uses a static ornament and keeps the label at 200%',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 225));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_host(reducedMotion: true));
      await tester.pump(const Duration(milliseconds: 140));
      await tester.pumpAndSettle();
      expect(find.byType(ShaderMask), findsNothing);
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(find.text('Yuklanmoqda...').hitTestable(), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('image ornament stops scheduling frames after one sweep', (
    tester,
  ) async {
    await tester.pumpWidget(_host(loader: const OrnamentLoading.image()));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.byType(OrnamentLoading), findsOneWidget);
    expect(find.text('Yuklanmoqda...'), findsNothing);
  });

  testWidgets('short waits leave no indicator; long waits stop moving', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SvgPicture), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(_host());
    await tester.pump(const Duration(milliseconds: 140));
    expect(find.byType(ShaderMask), findsOneWidget);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.byType(ShaderMask), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Biroz ko‘proq vaqt ketyapti…'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
