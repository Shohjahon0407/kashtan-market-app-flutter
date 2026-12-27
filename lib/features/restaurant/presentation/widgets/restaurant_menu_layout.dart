import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Menyu o'lchamlari — karta va bo'lim balandliklari OLDINDAN hisoblanadi.
///
/// Grid dangasa (lazy) quriladi: ekrandan uzoqdagi bo'lim sarlavhasi hali
/// yaratilmagan bo'ladi, shuning uchun `GlobalKey` + `ensureVisible` u yerga
/// yetib bormaydi. Balandliklar qat'iy bo'lgani uchun har bo'limning scroll
/// offseti aniq hisoblanadi: chip bosilsa o'sha joyga `animateTo`, aylantirilsa
/// faol chip offsetdan topiladi.
///
/// Karta va sarlavha widget'lari aynan shu o'lchamlarni ishlatadi.
@immutable
class RestaurantMenuLayout {
  RestaurantMenuLayout._({
    required this.cardWidth,
    required this.columnCount,
    required this.imageHeight,
    required this.nameLineHeight,
    required this.nameHeight,
    required this.priceHeight,
    required this.controlHeight,
    required this.headerExtent,
    required this.bannerCardHeight,
    required TextStyle nameTextStyle,
    required TextScaler textScaler,
  }) : _nameTextStyle = nameTextStyle,
       _textScaler = textScaler;

  /// [width] — menyu kengligi, [textTheme] va [textScaler] — joriy mavzu.
  factory RestaurantMenuLayout.compute({
    required double width,
    required TextTheme textTheme,
    required TextScaler textScaler,
    int columnCount = columns,
  }) {
    final cardWidth = math.max(
      0.0,
      (width - horizontalPadding * 2 - spacing * (columnCount - 1)) /
          columnCount,
    );
    final imageHeight =
        (cardWidth / (columnCount == 1 ? 1.5 : imageAspectRatio))
            .floorToDouble();
    final name = nameStyle(textTheme);
    final nameLineHeight = _height(name, textScaler).ceilToDouble();
    final nameHeight = _height(name, textScaler, lines: 2).ceilToDouble();
    final priceHeight = _height(
      priceStyle(textTheme),
      textScaler,
    ).ceilToDouble();
    final headerHeight = _height(headerStyle(textTheme), textScaler);
    final controlHeight = math.max(
      controlSize,
      (_height(buttonLabelStyle(textTheme), textScaler) + 12).ceilToDouble(),
    );
    // Banner kartasi: yorliq + 2 qatorli nom + narx + tugma doim joy oladi —
    // slaydlar almashganda balandlik (va menyu offsetlari) o'zgarmaydi.
    final bannerText =
        bannerPadding * 2 +
        _height(bannerBadgeStyle, textScaler) +
        bannerBadgePadding * 2 +
        bannerGap +
        _height(bannerNameStyle, textScaler, lines: 2) +
        bannerGap +
        _height(bannerPriceStyle, textScaler) +
        bannerGap +
        controlHeight;
    return RestaurantMenuLayout._(
      cardWidth: cardWidth,
      columnCount: columnCount,
      imageHeight: imageHeight,
      nameLineHeight: nameLineHeight,
      nameHeight: nameHeight,
      priceHeight: priceHeight,
      // Tugma matni katta shriftda ham sig'sin.
      controlHeight: controlHeight,
      headerExtent: (headerTop + headerHeight + headerBottom).ceilToDouble(),
      bannerCardHeight: math.max(bannerMinHeight, bannerText).ceilToDouble(),
      nameTextStyle: name,
      textScaler: textScaler,
    );
  }

  static const columns = 2;
  static const horizontalPadding = 16.0;
  static const spacing = 12.0;
  static const sectionGap = 8.0;

  static const cardFill = Colors.white;
  static const captionTint = Colors.white;

  /// Rasm eni:bo'yi = 1:1 (kvadrat).
  static const imageAspectRatio = 1.0;

  /// Pastdagi "+ Savatga" / `− n +` tugmasining eng kichik balandligi.
  static const controlSize = 48.0;
  static const cardPadding = 10.0;
  static const cardTopGap = 8.0;
  static const namePriceGap = 4.0;
  static const priceControlGap = 4.0;
  static const cardBottomPadding = 4.0;
  static const headerTop = 18.0;
  static const headerBottom = 10.0;

  /// Menyu tepasidagi "Top taomlar" banneri.
  static const bannerTop = 12.0;
  static const bannerBottom = 4.0;
  static const bannerPadding = 14.0;
  static const bannerGap = 8.0;
  static const bannerBadgePadding = 4.0;
  static const bannerMinHeight = 168.0;
  static const bannerIndicatorTop = 10.0;
  static const bannerIndicatorHeight = 6.0;

  /// Banner almashish oralig'i.
  static const bannerInterval = Duration(milliseconds: 2500);

  static const bannerBadgeStyle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
  static const bannerNameStyle = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w800,
    height: 1.2,
  );
  static const bannerPriceStyle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w800,
    height: 1.2,
  );

  static TextStyle nameStyle(TextTheme theme) =>
      (theme.bodyMedium ?? const TextStyle()).copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.25,
      );

  static TextStyle priceStyle(TextTheme theme) =>
      (theme.titleSmall ?? const TextStyle()).copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        height: 1.2,
      );

  static TextStyle buttonLabelStyle(TextTheme theme) =>
      (theme.labelLarge ?? const TextStyle(fontSize: 15)).copyWith(
        fontWeight: FontWeight.w700,
        height: 1.2,
      );

  static TextStyle headerStyle(TextTheme theme) =>
      (theme.titleLarge ?? const TextStyle(fontSize: 22)).copyWith(
        fontWeight: FontWeight.w800,
        height: 1.2,
      );

  final double cardWidth;
  final int columnCount;
  final double imageHeight;

  /// Nomning bitta qatori.
  final double nameLineHeight;

  /// Nomning 2 qatori.
  final double nameHeight;
  final double priceHeight;

  /// Pastdagi tugma (yoki stepper) balandligi.
  final double controlHeight;
  final double headerExtent;

  /// Banner kartasining balandligi (indikator nuqtalarisiz).
  final double bannerCardHeight;

  final TextStyle _nameTextStyle;
  final TextScaler _textScaler;

  /// Har nom bir marta o'lchanadi: qidiruvdagi har harf yoki savat
  /// o'zgarishi barcha nomlar uchun TextPainter qurmasin.
  final Map<String, int> _nameLinesCache = {};

  /// Nom uchun joy: [lines] = 1 yoki 2.
  double nameHeightFor(int lines) => lines > 1 ? nameHeight : nameLineHeight;

  /// Karta balandligi: rasm (1:1), nom ([lines] qator), narx (alohida
  /// qatorda) va pastda tugma uchun alohida joy.
  double cardExtent(int lines) =>
      (imageHeight +
              cardTopGap +
              nameHeightFor(lines) +
              namePriceGap +
              priceHeight +
              priceControlGap +
              controlHeight +
              cardBottomPadding)
          .ceilToDouble();

  /// Eng baland karta (2 qatorli nom) — skeleton uchun.
  double get maxCardExtent => cardExtent(2);

  /// [name] kartada necha qatorga sig'adi (1 yoki 2). Karta matni ham aynan
  /// shu uslub, kenglik va masshtab bilan chiziladi.
  int nameLines(String name) {
    if (name.isEmpty) return 1;
    return _nameLinesCache[name] ??= _measureNameLines(name);
  }

  int _measureNameLines(String name) {
    final painter = TextPainter(
      text: TextSpan(text: name, style: _nameTextStyle),
      textDirection: TextDirection.ltr,
      textScaler: _textScaler,
      maxLines: 1,
    )..layout(maxWidth: math.max(0, cardWidth - cardPadding * 2));
    final lines = painter.didExceedMaxLines ? 2 : 1;
    painter.dispose();
    return lines;
  }

  /// Har qatordagi nom qatorlari soni — qatordagi eng uzun nom bo'yicha.
  /// Bir qatordagi kartalar bir xil balandlikda (narxlar bir chiziqda), ikkala
  /// nom ham qisqa bo'lsa qator past bo'ladi — nom va narx orasi bo'sh qolmaydi.
  List<int> rowLines(List<String> names) => [
    for (var start = 0; start < names.length; start += columnCount)
      names
          .sublist(start, math.min(start + columnCount, names.length))
          .map(nameLines)
          .fold(1, math.max),
  ];

  /// Banner bloki balandligi: [count] ta taom (0 — banner yo'q).
  /// 1 tadan ko'p bo'lsa ostida indikator nuqtalari bor.
  double bannerExtent(int count) {
    if (count <= 0) return 0;
    return bannerTop +
        bannerCardHeight +
        (count > 1 ? bannerIndicatorTop + bannerIndicatorHeight : 0) +
        bannerBottom;
  }

  /// Grid balandligi — [rows] = [rowLines] natijasi.
  double gridHeight(List<int> rows) {
    if (rows.isEmpty) return 0;
    return rows.map(cardExtent).fold(0.0, (a, b) => a + b) +
        (rows.length - 1) * spacing;
  }

  /// Har bo'lim sarlavhasining scroll offseti ([sections] — har bo'limning
  /// [rowLines] natijasi, menyu tartibida).
  ///
  /// [leading] — bo'limlardan oldingi, surilib ketadigan blok (banner).
  /// Chiplar paneli shundan keyin qotib qoladi va bo'limlar bilan birga
  /// suriladi, shuning uchun uning balandligi offsetga qo'shilmaydi: sarlavha
  /// aynan qotgan chiplar ostiga keladi.
  List<double> sectionOffsets(List<List<int>> sections, {double leading = 0}) {
    final offsets = <double>[];
    var offset = leading;
    for (final rows in sections) {
      offsets.add(offset);
      offset += headerExtent + gridHeight(rows) + sectionGap;
    }
    return offsets;
  }

  /// [pixels] holatida qaysi bo'lim faol — sarlavhasi tepadan o'tgan oxirgisi.
  /// Ro'yxat oxiriga yetilganda oxirgi bo'lim faol bo'ladi.
  static int activeSection(
    List<double> offsets, {
    required double pixels,
    required double maxScrollExtent,
  }) {
    if (offsets.isEmpty) return 0;
    if (maxScrollExtent > 0 && pixels >= maxScrollExtent - 1) {
      return offsets.length - 1;
    }
    var active = 0;
    for (var i = 0; i < offsets.length; i++) {
      if (offsets[i] <= pixels + 1) active = i;
    }
    return active;
  }

  @override
  bool operator ==(Object other) =>
      other is RestaurantMenuLayout &&
      other.cardWidth == cardWidth &&
      other.imageHeight == imageHeight &&
      other.nameHeight == nameHeight &&
      other.controlHeight == controlHeight &&
      other.headerExtent == headerExtent &&
      other.bannerCardHeight == bannerCardHeight &&
      other._nameTextStyle == _nameTextStyle &&
      other._textScaler == _textScaler;

  @override
  int get hashCode => Object.hash(
    cardWidth,
    imageHeight,
    nameHeight,
    controlHeight,
    headerExtent,
    bannerCardHeight,
    _nameTextStyle,
    _textScaler,
  );
}

double _height(TextStyle style, TextScaler scaler, {int lines = 1}) {
  final painter = TextPainter(
    text: TextSpan(text: List.filled(lines, 'Ag').join('\n'), style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: lines,
  )..layout();
  final height = painter.height;
  painter.dispose();
  return height;
}
