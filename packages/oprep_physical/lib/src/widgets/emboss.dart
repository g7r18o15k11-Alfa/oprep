import 'package:flutter/widgets.dart';
import 'package:oprep_style/oprep_style.dart';

/// Light on the upper edge, shade on the lower one and a gloss: makes a flat shape look pressed out of the screen.
/// Paint it over the background and under the content.
class Emboss extends CustomPainter {
  const Emboss(this.shape, {this.depth = 3, this.light = .5, this.dark = .34, this.gloss = .16});
  final OutlinedBorder shape;
  final double depth, light, dark, gloss;

  @override
  void paint(Canvas c, Size z) {
    final r = Offset.zero & z, p = shape.getOuterPath(r), k = Plain.on ? .45 : 1.0;
    void edge(double dy, Color col) => c.drawPath(Path.combine(PathOperation.difference, p, p.shift(Offset(0, dy))), Paint()..color = col);
    c.save();
    c.clipPath(p);
    if (gloss > 0) {
      final top = Rect.fromLTWH(0, 0, z.width, z.height * .48);
      c.drawRect(
          top,
          Paint()
            ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.fromRGBO(255, 255, 255, gloss * k), Color.fromRGBO(255, 255, 255, gloss * .25 * k)]).createShader(top)); // plain-ok: उभार
    }
    edge(depth * .5, Color.fromRGBO(255, 255, 255, light * k));
    edge(-depth, Color.fromRGBO(0, 0, 0, dark * k * .6));
    edge(-depth * .5, Color.fromRGBO(0, 0, 0, dark * k * .6));
    c.restore();
  }

  @override
  bool shouldRepaint(Emboss o) => o.shape != shape || o.depth != depth || o.light != light || o.dark != dark || o.gloss != gloss;
}

/// One bar of a graph with a front, a side and a top.
class Bar3D extends CustomPainter {
  const Bar3D({required this.on, required this.next});

  /// Reached; [next] = the step the runner is working for.
  final bool on, next;

  @override
  void paint(Canvas c, Size z) {
    const d = 5.0;
    final w = z.width - d, h = z.height;
    final (List<Color> front, Color side, Color top) = on
        ? (const [Color(0xFFFFE27A), Color(0xFFFFB300), Color(0xFFD87400)], const Color(0xFF9A4F00), const Color(0xFFFFF3C4))
        : (const [Color(0xFF515A80), Color(0xFF353C5C), Color(0xFF272D48)], const Color(0xFF1A1F35), const Color(0xFF747EA8));
    final f = Rect.fromLTWH(0, d, w, h - d);
    c.drawRect(
        f,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: front).createShader(f)); // plain-ok: ग्राफ़ का चित्र
    c.drawRect(
        f,
        Paint()
          ..shader = const LinearGradient(colors: [Color(0x59FFFFFF), Color(0x00FFFFFF), Color(0x33000000)], stops: [0, .35, 1]).createShader(f)); // plain-ok: ग्राफ़ का चित्र
    c.drawPath(Path()..addPolygon([Offset(w, d), Offset(w + d, 0), Offset(w + d, h - d), Offset(w, h)], true), Paint()..color = side);
    c.drawPath(Path()..addPolygon([const Offset(0, d), const Offset(d, 0), Offset(w + d, 0), Offset(w, d)], true), Paint()..color = top);
    if (next) {
      c.drawRect(
          f.deflate(1),
          Paint()
            ..color = const Color(0xFFFFE27A)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
  }

  @override
  bool shouldRepaint(Bar3D o) => o.on != on || o.next != next;
}
