import 'package:flutter/material.dart';

import '../../../../core/store_scope/store_type.dart';

class MarketplaceStoreIcon extends StatelessWidget {
  const MarketplaceStoreIcon({required this.storeType, this.color, super.key});

  final StoreType storeType;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink =
        color ??
        IconTheme.of(context).color ??
        Theme.of(context).colorScheme.onSurface;
    if (storeType == StoreType.grocery) {
      return ExcludeSemantics(
        child: Icon(Icons.shopping_basket_outlined, color: ink, size: 24),
      );
    }
    return ExcludeSemantics(
      child: CustomPaint(
        size: const Size.square(24),
        painter: _StoreGlyph(storeType, ink),
      ),
    );
  }
}

class _StoreGlyph extends CustomPainter {
  const _StoreGlyph(this.storeType, this.color);

  final StoreType storeType;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (storeType) {
      case StoreType.household:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(3, 8, 21, 20),
            const Radius.circular(2),
          ),
          line,
        );
        canvas.drawPath(
          Path()
            ..moveTo(8, 8)
            ..lineTo(8, 5)
            ..quadraticBezierTo(8, 4, 9, 4)
            ..lineTo(15, 4)
            ..quadraticBezierTo(16, 4, 16, 5)
            ..lineTo(16, 8)
            ..moveTo(3, 13)
            ..lineTo(21, 13),
          line,
        );
        for (final x in [8.0, 16.0]) {
          canvas.drawLine(Offset(x, 12), Offset(x, 15), line);
        }
      case StoreType.shashlik:
        canvas.drawLine(const Offset(3.5, 20.5), const Offset(20.5, 3.5), line);
        canvas.save();
        canvas.translate(12, 12);
        canvas.rotate(-0.7853981633974483); // 45° along the skewer.
        for (final x in [-5.0, 0.0, 5.0]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(x, 0), width: 4.2, height: 6.7),
              const Radius.circular(1.3),
            ),
            line,
          );
        }
        canvas.restore();
      case StoreType.meat:
        canvas.drawPath(
          Path()
            ..moveTo(4, 15)
            ..cubicTo(3, 11, 6, 6, 10, 5)
            ..cubicTo(14, 4, 15, 7, 18, 7)
            ..cubicTo(22, 8, 22, 13, 19, 16)
            ..cubicTo(15, 20, 6, 22, 4, 15)
            ..close(),
          line,
        );
        canvas.drawPath(
          Path()
            ..moveTo(7, 13)
            ..cubicTo(8, 10, 11, 8, 14, 10)
            ..cubicTo(16, 11, 19, 10, 18, 13)
            ..cubicTo(15, 17, 8, 18, 7, 13)
            ..close(),
          line,
        );
      case StoreType.grocery:
      case StoreType.restaurant:
        break;
    }
  }

  @override
  bool shouldRepaint(_StoreGlyph oldDelegate) =>
      storeType != oldDelegate.storeType || color != oldDelegate.color;
}
