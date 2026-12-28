import 'package:oprep_style/plain.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show Duo, G;

import '../ui/theme.dart';

/// Rain sky: deep gradient, soft clouds, light rain streaks (moving with [t] unless [still]).
class RainSkyPainter extends CustomPainter {
  RainSkyPainter({required this.t, this.accent = AC.lime, this.still = false, this.lite = false});
  final double t;
  final Color accent;
  final bool still;
  final bool lite;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size); // दृश्य अपने डिब्बे से बाहर न निकले (घड़ी, प्रश्न न ढकें)
    final r = Offset.zero & size;
    if (Plain.on) {
      // सादा: कोरा मैदान और नीचे एक रेखा (जहाँ शब्द गिरते हैं)
      canvas
        ..drawRect(r, Paint()..color = Plain.white)
        ..drawRect(Rect.fromLTWH(0, size.height - 2, size.width, 2), Paint()..color = Plain.edge);
      return;
    }
    canvas.drawRect(
      r,
      Paint()
        ..shader = const OpLinear(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Duo(0xFF16223F, 0xFF16223F, 0xFFF3F6FA), Duo(0xFF101828, 0xFF101828, 0xFFFFFFFF), Duo(0xFF0B0E14, 0xFF0B0E14, 0xFFFFFFFF)],
        ).createShader(r),
    );
    // soft clouds
    final cloud = Paint()..color = const Duo(0x1FB8C7FF, 0x1FB8C7FF, 0x1F56657A);
    for (final (x, y, w) in const [(0.12, 0.05, 120.0), (0.55, 0.02, 150.0), (0.9, 0.08, 110.0)]) {
      final c = Offset(size.width * x, size.height * y);
      canvas.drawOval(Rect.fromCenter(center: c, width: w, height: w * 0.34), cloud);
      canvas.drawOval(Rect.fromCenter(center: c + Offset(w * 0.22, -w * 0.08), width: w * 0.6, height: w * 0.3), cloud);
    }
    if (!lite) {
      final rnd = math.Random(5);
      final p = Paint()
        ..color = const Duo(0x22B8D4FF, 0x22B8D4FF, 0x2256657A)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 26; i++) {
        final x = rnd.nextDouble() * size.width;
        final y0 = rnd.nextDouble() * size.height;
        final y = still ? y0 : (y0 + t * size.height * 1.6) % size.height;
        canvas.drawLine(Offset(x, y), Offset(x - 3, y + 12), p);
      }
    }
    // moon
    canvas.drawCircle(Offset(size.width * 0.84, size.height * 0.16), 16, Paint()..color = const Duo(0x33FFF1B8, 0x33FFF1B8, 0x331457B8));
    canvas.drawCircle(Offset(size.width * 0.84, size.height * 0.16), 11, Paint()..color = const Duo(0x88FFF1B8, 0x88FFF1B8, 0x881457B8));
    // town skyline the words fall onto
    final sky = Path()..moveTo(0, size.height);
    final rnd2 = math.Random(17);
    var x = 0.0;
    while (x < size.width) {
      final w = 18 + rnd2.nextDouble() * 26;
      final h = 14 + rnd2.nextDouble() * 30;
      sky
        ..lineTo(x, size.height - h)
        ..lineTo(x + w, size.height - h);
      x += w;
    }
    sky
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(sky, Paint()..color = const Duo(0xFF141C2E, 0xFF141C2E, 0xFFFFFFFF));
    final win = Paint()..color = const Duo(0x55F5C451, 0x55F5C451, 0x551457B8);
    final rnd3 = math.Random(4);
    for (var i = 0; i < 14; i++) {
      canvas.drawRect(Rect.fromLTWH(rnd3.nextDouble() * size.width, size.height - 6 - rnd3.nextDouble() * 22, 3, 4), win);
    }
    // ground glow where words land
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - 6, size.width, 6),
      Paint()
        ..shader = OpLinear(colors: [accent.withValues(alpha: 0), accent.withValues(alpha: 0.55), accent.withValues(alpha: 0)])
            .createShader(Rect.fromLTWH(0, size.height - 6, size.width, 6)),
    );
  }

  @override
  bool shouldRepaint(RainSkyPainter o) => o.t != t || o.still != still;
}

/// Monster-wave ground: a dusky field with a glowing path from the right edge to the warrior.
class WaveGroundPainter extends CustomPainter {
  WaveGroundPainter({required this.danger});

  /// 0..1 — how close the front monster is (the sky warms up).
  final double danger;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size); // दृश्य अपने डिब्बे से बाहर न निकले (घड़ी, प्रश्न न ढकें)
    final r = Offset.zero & size;
    final top = Color.lerp(const Duo(0xFF1B2440, 0xFF1B2440, 0xFFF3F6FA), const Duo(0xFF3A1E2E, 0xFF3A1E2E, 0xFFE6EEFA), danger * 0.7)!;
    canvas.drawRect(
      r,
      Paint()..shader = OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, const Duo(0xFF0F1420, 0xFF0F1420, 0xFFFFFFFF)]).createShader(r),
    );
    // distant hills
    final hills = Path()..moveTo(0, size.height * 0.62);
    for (var i = 0; i <= 6; i++) {
      hills.quadraticBezierTo(size.width * (i + 0.5) / 6, size.height * (0.5 + (i.isEven ? 0.02 : 0.08)), size.width * (i + 1) / 6, size.height * 0.62);
    }
    hills
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(hills, Paint()..color = const Duo(0xFF17203A, 0xFF17203A, 0xFFF3F6FA));
    // ground + path
    final g = Rect.fromLTWH(0, size.height * 0.78, size.width, size.height * 0.22);
    canvas.drawRect(g, Paint()..color = const Duo(0xFF141C2B, 0xFF141C2B, 0xFFFFFFFF));
    canvas.drawLine(
      Offset(size.width * 0.22, size.height * 0.84),
      Offset(size.width, size.height * 0.84),
      Paint()
        ..color = const Duo(0x33C9F24D, 0x33C9F24D, 0x331457B8)
        ..strokeWidth = 3,
    );
    // a few stars
    final rnd = math.Random(9);
    for (var i = 0; i < 18; i++) {
      canvas.drawCircle(
        Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height * 0.45),
        rnd.nextDouble() * 1.2 + 0.4,
        Paint()..color = const Duo(0x66FFFFFF, 0x66FFFFFF, 0x6617212F),
      );
    }
  }

  @override
  bool shouldRepaint(WaveGroundPainter o) => o.danger != danger;
}

/// The power orb (non-violent "knowledge orb") between [from] and [to] at progress [t].
class OrbPainter extends CustomPainter {
  OrbPainter({required this.from, required this.to, required this.t});
  final Offset from;
  final Offset to;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final e = Curves.easeIn.transform(t);
    final p = Offset.lerp(from, to, e)! + Offset(0, -math.sin(t * math.pi) * 24);
    for (var k = 1; k <= 5; k++) {
      final q = Offset.lerp(from, to, math.max(0, e - k * 0.05))! + Offset(0, -math.sin(math.max(0, t - k * 0.05) * math.pi) * 24);
      canvas.drawCircle(q, 9.0 - k, Paint()..color = AC.lime.withValues(alpha: 0.35 - k * 0.05));
    }
    canvas.drawCircle(p, 16, Paint()..color = AC.lime.withValues(alpha: 0.25));
    canvas.drawCircle(p, 10, Paint()..color = AC.lime);
    canvas.drawCircle(p + const Offset(-3, -3), 3.5, Paint()..color = G.hi);
  }

  @override
  bool shouldRepaint(OrbPainter o) => o.t != t;
}

/// Rocket race: sky colour follows the altitude (blue → dusk → space with stars), clouds
/// scroll down as the rocket climbs; the rocket sits in the middle with a flame while boosting.
class RocketScenePainter extends CustomPainter {
  RocketScenePainter({required this.km, required this.boost, required this.wobble, this.lite = false});
  final double km;

  /// 0..1 flame strength.
  final double boost;

  /// −1..1 sideways wobble after a wrong answer.
  final double wobble;
  final bool lite;

  static const _spaceKm = 100.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size); // दृश्य अपने डिब्बे से बाहर न निकले (घड़ी, प्रश्न न ढकें)
    final r = Offset.zero & size;
    final k = (km / _spaceKm).clamp(0.0, 1.0);
    final top = Color.lerp(const Duo(0xFF2B6CB0, 0xFF2B6CB0, 0xFF1457B8), const Duo(0xFF05060F, 0xFF05060F, 0xFFF3F6FA), k)!;
    final bottom = Color.lerp(const Duo(0xFF7FB6E8, 0xFF7FB6E8, 0xFF1457B8), const Duo(0xFF1B1440, 0xFF1B1440, 0xFFF3F6FA), k)!;
    canvas.drawRect(r, Paint()..shader = OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bottom]).createShader(r));
    // stars fade in with altitude
    if (k > 0.3) {
      final rnd = math.Random(3);
      for (var i = 0; i < 40; i++) {
        final y = (rnd.nextDouble() * size.height + km * 3) % size.height;
        canvas.drawCircle(
          Offset(rnd.nextDouble() * size.width, y),
          rnd.nextDouble() * 1.4 + 0.3,
          Paint()..color = const Duo(0xFFFFFFFF, 0xFFFFFFFF, 0xFF17212F).withValues(alpha: (k - 0.3) * 1.2 * rnd.nextDouble()),
        );
      }
    }
    // clouds below 60 km, scrolling down as we climb
    if (k < 0.7) {
      final cp = Paint()..color = const Duo(0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF).withValues(alpha: 0.55 * (1 - k / 0.7));
      for (var i = 0; i < (lite ? 3 : 5); i++) {
        final y = ((i * 0.27 + km * 0.045) % 1.2 - 0.1) * size.height;
        final x = size.width * ((i * 0.37) % 1.0);
        canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: 120, height: 38), cp);
        canvas.drawOval(Rect.fromCenter(center: Offset(x + 34, y - 12), width: 70, height: 34), cp);
      }
    }
    // planet glow near space
    if (k > 0.6) {
      canvas.drawCircle(Offset(size.width * 0.82, size.height * 0.18), 26, Paint()..color = const Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8).withValues(alpha: (k - 0.6) * 2));
    }
    _rocket(canvas, Offset(size.width / 2 + wobble * 14, size.height * 0.56), math.min(size.width, size.height) / 260);
  }

  void _rocket(Canvas c, Offset at, double s) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(wobble * 0.18);
    c.scale(s);
    // flame
    if (boost > 0) {
      final fl = Path()
        ..moveTo(-14, 46)
        ..quadraticBezierTo(0, 46 + 70 * boost, 14, 46)
        ..close();
      c.drawPath(fl, Paint()..color = AC.orange);
      final inner = Path()
        ..moveTo(-7, 46)
        ..quadraticBezierTo(0, 46 + 42 * boost, 7, 46)
        ..close();
      c.drawPath(inner, Paint()..color = AC.yellow);
    }
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Duo(0xFF141821, 0xFF141821, 0xFFFFFFFF);
    // fins
    final fin = Path()
      ..moveTo(-20, 18)
      ..lineTo(-36, 48)
      ..lineTo(-16, 44)
      ..close();
    final fin2 = Path()
      ..moveTo(20, 18)
      ..lineTo(36, 48)
      ..lineTo(16, 44)
      ..close();
    for (final f in [fin, fin2]) {
      c.drawPath(f, Paint()..color = AC.purple);
      c.drawPath(f, ink);
    }
    // body
    final body = Path()
      ..moveTo(0, -62)
      ..cubicTo(26, -40, 24, 20, 18, 48)
      ..lineTo(-18, 48)
      ..cubicTo(-24, 20, -26, -40, 0, -62)
      ..close();
    c.drawPath(body, Paint()..color = const Duo(0xFFF2F4F7, 0xFFF2F4F7, 0xFF56657A));
    c.drawPath(body, ink);
    // nose band
    final nose = Path()
      ..moveTo(0, -62)
      ..cubicTo(14, -50, 18, -38, 19, -30)
      ..lineTo(-19, -30)
      ..cubicTo(-18, -38, -14, -50, 0, -62)
      ..close();
    c.drawPath(nose, Paint()..color = AC.lime);
    c.drawPath(nose, ink);
    // window
    c.drawCircle(const Offset(0, -6), 11, Paint()..color = const Duo(0xFF5EEAD4, 0xFF5EEAD4, 0xFF1457B8));
    c.drawCircle(const Offset(0, -6), 11, ink);
    c.drawCircle(const Offset(-3, -9), 3.5, Paint()..color = const Duo(0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF).withValues(alpha: 0.8));
    c.restore();
  }

  @override
  bool shouldRepaint(RocketScenePainter o) => o.km != km || o.boost != boost || o.wobble != wobble;
}

/// v0.3.8 (निदेशक): MCQ के पीछे हल्की, चलती पृष्ठभूमि — गहरा नीला आधार + 3 धीरे तैरते रोशनी के गोले।
/// [t] 0…1 (16 s में एक चक्कर); स्थिर रूप में t = 0।
class LiveBackdropPainter extends CustomPainter {
  LiveBackdropPainter({required this.t, required this.accent});
  final double t;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size); // दृश्य अपने डिब्बे से बाहर न निकले (घड़ी, प्रश्न न ढकें)
    final rect = Offset.zero & size;
    if (Plain.on) {
      canvas.drawRect(rect, Paint()..color = Plain.white);
      return;
    }
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const OpRadial(center: Alignment(0, -0.6), radius: 1.2, colors: [Duo(0xFF1A2442, 0xFF1A2442, 0xFFF3F6FA), AC.page]).createShader(rect),
    );
    final a = t * 2 * math.pi;
    final orbs = [
      (Offset(size.width * (0.22 + 0.10 * math.sin(a)), size.height * (0.25 + 0.08 * math.cos(a * 2))), size.shortestSide * 0.55, accent),
      (Offset(size.width * (0.80 + 0.08 * math.cos(a)), size.height * (0.55 + 0.10 * math.sin(a))), size.shortestSide * 0.50, AC.purple),
      (Offset(size.width * (0.45 + 0.12 * math.sin(a + 2)), size.height * (0.88 + 0.05 * math.cos(a))), size.shortestSide * 0.45, AC.gold),
    ];
    for (final (c, r, col) in orbs) {
      canvas.drawCircle(c, r, Paint()..shader = OpRadial(colors: [col.pg.withValues(alpha: 0.22), col.pg.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r)));
    }
    // v0.3.9 (निदेशक: "पृष्ठभूमि चलती दिखे"): तिरछी रफ़्तार-रेखाएँ ऊपर-दाएँ से नीचे-बाएँ बहती हैं + ऊपर उठते छोटे कण।
    // t = 0 पर (स्थिर/हल्का मोड) भी एक जमा हुआ फ्रेम दिखता है — हलचल सिर्फ़ चलते controller से।
    final line = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6;
    for (var k = 0; k < 9; k++) {
      final speed = 1 + (k % 3);
      final p = (t * speed + k * 0.137) % 1.0;
      final x = size.width * (1.15 - 1.3 * p) + (k * 47 % 90) - 45;
      final y = size.height * ((k * 0.113 + 0.05) % 1.0) + size.height * 0.35 * p;
      final len = 26.0 + 14 * (k % 4);
      final col = k.isEven ? accent : AC.gold;
      line.color = col.pg.withValues(alpha: 0.16 + 0.06 * (k % 3));
      canvas.drawLine(Offset(x, y), Offset(x + len * 0.94, y - len * 0.34), line);
    }
    final dot = Paint();
    for (var k = 0; k < 14; k++) {
      final p = (t * (1.5 + (k % 4) * 0.5) + k * 0.071) % 1.0;
      final x = size.width * ((k * 0.173 + 0.04) % 1.0) + 10 * math.sin(a * 2 + k);
      final y = size.height * (1.02 - 1.05 * p);
      dot.color = (k % 3 == 0 ? AC.gold : accent).withValues(alpha: 0.28 * math.sin(math.pi * p));
      canvas.drawCircle(Offset(x, y), 1.4 + (k % 3) * 0.7, dot);
    }
  }

  @override
  bool shouldRepaint(LiveBackdropPainter o) => o.t != t || o.accent != accent;
}
