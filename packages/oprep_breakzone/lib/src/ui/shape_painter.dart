import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../logic/shape_match.dart';
import 'bz_ui.dart';

/// हर आकार का अपना रंग।
Color shapeColor(ShapeKind k) => switch (k) {
      ShapeKind.circle => BzColors.sky,
      ShapeKind.square => BzColors.orange,
      ShapeKind.triangle => BzColors.lime,
      ShapeKind.star => BzColors.yellow,
      ShapeKind.diamond => BzColors.pink,
      ShapeKind.hexagon => BzColors.teal,
      ShapeKind.heart => BzColors.red,
      ShapeKind.pentagon => BzColors.violet,
    };

Path shapePath(ShapeKind kind, Size size) {
  final w = size.width, h = size.height;
  final cx = w / 2, cy = h / 2;
  final r = min(w, h) / 2;
  Path poly(int n, double rot, {double rr = 1}) {
    final p = Path();
    for (var i = 0; i < n; i++) {
      final a = rot + 2 * pi * i / n;
      final x = cx + r * rr * cos(a), y = cy + r * rr * sin(a);
      i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    return p..close();
  }

  switch (kind) {
    case ShapeKind.circle:
      return Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r * 0.92));
    case ShapeKind.square:
      return Path()
        ..addRRect(RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx, cy), width: r * 1.62, height: r * 1.62), Radius.circular(r * 0.16)));
    case ShapeKind.triangle:
      final p = Path()
        ..moveTo(cx, cy - r * 0.95)
        ..lineTo(cx + r * 0.98, cy + r * 0.78)
        ..lineTo(cx - r * 0.98, cy + r * 0.78)
        ..close();
      return p;
    case ShapeKind.star:
      final p = Path();
      for (var i = 0; i < 10; i++) {
        final a = -pi / 2 + pi * i / 5;
        final rr = i.isEven ? r : r * 0.45;
        final x = cx + rr * cos(a), y = cy + rr * sin(a) + r * 0.06;
        i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
      }
      return p..close();
    case ShapeKind.diamond:
      return Path()
        ..moveTo(cx, cy - r)
        ..lineTo(cx + r * 0.72, cy)
        ..lineTo(cx, cy + r)
        ..lineTo(cx - r * 0.72, cy)
        ..close();
    case ShapeKind.hexagon:
      return poly(6, 0, rr: 0.95);
    case ShapeKind.pentagon:
      return poly(5, -pi / 2, rr: 0.97);
    case ShapeKind.heart:
      final s = r * 0.95;
      final top = cy - s * 0.45;
      return Path()
        ..moveTo(cx, cy + s * 0.85)
        ..cubicTo(cx - s * 1.25, cy + s * 0.05, cx - s * 0.85, top - s * 0.75, cx, top)
        ..cubicTo(cx + s * 0.85, top - s * 0.75, cx + s * 1.25, cy + s * 0.05, cx, cy + s * 0.85)
        ..close();
  }
}

/// आकार बनाता है — भरा हुआ (टुकड़ा) या सिर्फ़ रेखा (ख़ाली खाँचा)।
class ShapePainter extends CustomPainter {
  ShapePainter(this.kind, {required this.color, this.filled = true, this.glow = false});
  final ShapeKind kind;
  final Color color;
  final bool filled;
  final bool glow;

  @override
  void paint(Canvas canvas, Size size) {
    final path = shapePath(kind, size);
    if (filled) {
      if (glow) {
        canvas.drawPath(
            path,
            Paint()
              ..color = color.withValues(alpha: 0.45)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      }
      final rect = Offset.zero & size;
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(color, Colors.white, 0.25)!, color],
          ).createShader(rect),
      );
    } else {
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.10)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(ShapePainter old) =>
      old.kind != kind || old.color != color || old.filled != filled || old.glow != glow;
}
