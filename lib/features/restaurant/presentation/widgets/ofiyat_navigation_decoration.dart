import 'dart:math' as math;

import 'package:flutter/material.dart';

class OfiyatNavIcon extends StatelessWidget {
  const OfiyatNavIcon.lagan({this.color, super.key}) : _glyph = _Glyph.lagan;
  const OfiyatNavIcon.basket({this.color, super.key}) : _glyph = _Glyph.basket;

  final Color? color;
  final _Glyph _glyph;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size.square(24),
      painter: _GlyphPainter(
        _glyph,
        color ??
            IconTheme.of(context).color ??
            Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );
}

enum _Glyph { lagan, basket }

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color);

  final _Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (glyph) {
      case _Glyph.lagan:
        const center = Offset(12, 12);
        canvas.drawCircle(center, 9.4, line);
        canvas.drawCircle(center, 5.1, line);
        // Short petal marks on the rim of the patterned platter.
        final mark = Path()
          ..moveTo(-1.5, -7)
          ..quadraticBezierTo(0, -8.2, 1.5, -7);
        line.strokeWidth = 1.05;
        for (var quarter = 0; quarter < 4; quarter++) {
          canvas.save();
          canvas.translate(center.dx, center.dy);
          canvas.rotate(quarter * math.pi / 2);
          canvas.drawPath(mark, line);
          canvas.restore();
        }
      case _Glyph.basket:
        final frame = Path()
          ..moveTo(3, 10)
          ..lineTo(21, 10)
          ..lineTo(19.3, 18.8)
          ..quadraticBezierTo(19, 20.5, 17.5, 20.5)
          ..lineTo(6.5, 20.5)
          ..quadraticBezierTo(5, 20.5, 4.7, 18.8)
          ..close()
          ..moveTo(7, 10)
          ..cubicTo(7, 2, 17, 2, 17, 10)
          ..moveTo(4.2, 15.2)
          ..lineTo(19.8, 15.2)
          ..moveTo(9, 10)
          ..lineTo(9.6, 20.5)
          ..moveTo(15, 10)
          ..lineTo(14.4, 20.5);
        canvas.drawPath(frame, line);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) =>
      glyph != oldDelegate.glyph || color != oldDelegate.color;
}

/// The built-in selection animation also fades these edge ornaments.
class OfiyatNavIndicator extends StadiumBorder {
  const OfiyatNavIndicator();

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final line = Paint()
      ..color = const Color(0x240B7C5C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    final sprig = Path()
      ..moveTo(1, 5.5)
      ..cubicTo(1, 2, 7, 3, 7, 0)
      ..cubicTo(7, -3, 1, -2, 1, -5.5)
      ..moveTo(4, 5)
      ..quadraticBezierTo(8, 4, 9, 2)
      ..moveTo(4, -5)
      ..quadraticBezierTo(8, -4, 9, -2);

    for (final mirrored in const [false, true]) {
      canvas.save();
      canvas.translate(
        mirrored ? rect.right - 7 : rect.left + 7,
        rect.center.dy,
      );
      if (mirrored) canvas.scale(-1, 1);
      canvas.drawPath(sprig, line);
      canvas.restore();
    }
  }
}
