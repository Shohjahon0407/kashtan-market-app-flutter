import 'package:beshkashtan_customer/features/restaurant/presentation/widgets/restaurant_menu_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final textTheme = ThemeData.light().textTheme;

  RestaurantMenuLayout layout(double width, double scale) =>
      RestaurantMenuLayout.compute(
        width: width,
        textTheme: textTheme,
        textScaler: TextScaler.linear(scale),
      );

  test('karta kengligi 2 ustun va oraliqlardan hisoblanadi', () {
    final value = layout(360, 1);
    expect(value.cardWidth, (360 - 32 - 12) / 2);
    // Rasm 1:1 (kvadrat): bo‘yi eniga teng.
    expect(value.imageHeight, value.cardWidth.floorToDouble());
    expect(
      value.cardExtent(2),
      greaterThanOrEqualTo(
        value.imageHeight + value.nameHeight + value.priceHeight,
      ),
    );
    expect(value.maxCardExtent, value.cardExtent(2));
    // Bitta qatorli nomda karta bir qator matnga pastroq.
    expect(
      value.cardExtent(2) - value.cardExtent(1),
      closeTo(value.nameHeight - value.nameLineHeight, 1),
    );
  });

  test('katta matnda karta va sarlavha balandroq', () {
    final normal = layout(360, 1);
    final large = layout(360, 2);
    expect(large.cardExtent(2), greaterThan(normal.cardExtent(2)));
    expect(large.headerExtent, greaterThan(normal.headerExtent));
    expect(large.nameHeight, greaterThan(normal.nameHeight));
  });

  test('qator balandligi qatordagi eng uzun nom bo\'yicha', () {
    final value = layout(360, 1);
    const long = 'Qazi shurva go‘shtli katta porsiya';
    expect(value.nameLines('Osh'), 1);
    expect(value.nameLines(long), 2);
    expect(value.nameLines(''), 1);
    expect(value.rowLines(['Osh', 'Lagmon', 'Somsa', long, 'Choy']), [1, 2, 1]);
    expect(value.rowLines(const []), isEmpty);
    // Katta matnda qisqa nom ham 2 qatorga tushishi mumkin.
    expect(layout(320, 2).nameLines('Lagmon katta'), 2);
  });

  test('bo\'lim offsetlari sarlavha, qatorlar va oraliqlardan yig\'iladi', () {
    final value = layout(360, 1);
    final offsets = value.sectionOffsets([
      [1, 2],
      [1],
      [2, 2],
    ]);
    expect(offsets.first, 0);
    final firstSection =
        value.headerExtent +
        value.cardExtent(1) +
        value.cardExtent(2) +
        RestaurantMenuLayout.spacing +
        RestaurantMenuLayout.sectionGap;
    expect(offsets[1], closeTo(firstSection, .001));
    final secondSection =
        value.headerExtent +
        value.cardExtent(1) +
        RestaurantMenuLayout.sectionGap;
    expect(offsets[2], closeTo(firstSection + secondSection, .001));
    expect(value.gridHeight(const []), 0);
  });

  test('banner bo\'limlardan oldin: offsetlar uning balandligiga suriladi', () {
    final value = layout(360, 1);
    final sections = [
      [1, 2],
      [1],
    ];
    final plain = value.sectionOffsets(sections);
    final extent = value.bannerExtent(3);
    final shifted = value.sectionOffsets(sections, leading: extent);
    expect(shifted.first, extent);
    expect(shifted[1] - shifted[0], closeTo(plain[1] - plain[0], .001));

    expect(value.bannerExtent(0), 0);
    // Bitta taomda indikator nuqtalari yo'q.
    expect(
      value.bannerExtent(2) - value.bannerExtent(1),
      RestaurantMenuLayout.bannerIndicatorTop +
          RestaurantMenuLayout.bannerIndicatorHeight,
    );
    expect(value.bannerExtent(5), value.bannerExtent(2));
  });

  test('banner kartasi katta matnda ham sig\'adi va tugmaga joy bor', () {
    final normal = layout(360, 1);
    final large = layout(360, 2);
    expect(
      normal.bannerCardHeight,
      greaterThanOrEqualTo(RestaurantMenuLayout.bannerMinHeight),
    );
    expect(large.bannerCardHeight, greaterThan(normal.bannerCardHeight));
    expect(
      large.bannerCardHeight,
      greaterThan(large.controlHeight + RestaurantMenuLayout.bannerPadding * 2),
    );
  });

  test('faol bo\'lim — sarlavhasi tepadan o\'tgan oxirgisi', () {
    const offsets = [0.0, 500.0, 900.0];
    int active(double pixels) => RestaurantMenuLayout.activeSection(
      offsets,
      pixels: pixels,
      maxScrollExtent: 2000,
    );
    expect(active(0), 0);
    expect(active(450), 0);
    expect(active(500), 1);
    expect(active(950), 2);
    // Ro'yxat oxirida qisqa oxirgi bo'lim ham faol bo'ladi.
    expect(
      RestaurantMenuLayout.activeSection(
        offsets,
        pixels: 700,
        maxScrollExtent: 700,
      ),
      2,
    );
    expect(
      RestaurantMenuLayout.activeSection(
        const [],
        pixels: 10,
        maxScrollExtent: 10,
      ),
      0,
    );
  });
}
