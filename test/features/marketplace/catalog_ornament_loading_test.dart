import 'package:beshkashtan_customer/core/ui/widgets/ornament_loading.dart';
import 'package:beshkashtan_customer/features/catalog/presentation/widgets/product_image.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('page ornament fills remaining space below header', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(height: 100, child: Text('Toolbar')),
              ),
              OrnamentLoadingSliver(),
            ],
          ),
        ),
      ),
    );
    final loader = find.byType(OrnamentLoading);
    expect(loader, findsOneWidget);
    expect(
      tester.getRect(loader).top,
      tester.getRect(find.byType(CustomScrollView)).top + 100,
    );
    expect(
      tester.getRect(loader).bottom,
      tester.getRect(find.byType(CustomScrollView)).bottom,
    );
    expect(find.byType(SliverGrid), findsNothing);
  });

  testWidgets('pagination ornament does not replace already loaded items', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: Text('Tayyor mahsulot')),
              OrnamentLoadingSliver(compact: true),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Tayyor mahsulot'), findsOneWidget);
    final loader = find.byType(OrnamentLoading);
    expect(tester.widget<OrnamentLoading>(loader).compact, isTrue);
    expect(tester.getSize(loader).height, lessThan(80));
  });

  testWidgets(
    'only pending images use ornament; missing or failed images keep fallback',
    (tester) async {
      const url = 'https://example.test/dish.jpg';
      Future<void> show(WidgetBuilder image) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SizedBox.square(dimension: 98, child: Builder(builder: image)),
                const Text('Osh · 50 000 so‘m'),
              ],
            ),
          ),
        ),
      );
      late CachedNetworkImage image;
      await show((context) {
        image =
            const ProductImageView(imageUrl: url).build(context)
                as CachedNetworkImage;
        return const SizedBox.shrink();
      });
      await show((context) => image.placeholder!(context, url));
      expect(find.text('Osh · 50 000 so‘m'), findsOneWidget);
      expect(
        tester.widget<OrnamentLoading>(find.byType(OrnamentLoading)).decorative,
        isTrue,
      );

      await show(
        (context) =>
            image.errorWidget!(context, url, StateError('image failed')),
      );
      expect(find.byType(OrnamentLoading), findsNothing);
      expect(find.byIcon(Icons.image_outlined), findsOneWidget);

      await show((_) => const ProductImageView(imageUrl: null));
      expect(find.byType(OrnamentLoading), findsNothing);
      expect(find.byIcon(Icons.image_outlined), findsOneWidget);
    },
  );
}
