import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../ui/theme.dart';

/// The four study-enemy monsters (original cartoon designs).
enum MonsterKind { alas, neend, mobile, dar }

class MonsterLook {
  const MonsterLook(this.body, this.dark, this.accent);
  final Color body;
  final Color dark;
  final Color accent;
}

const kMonsterLooks = {
  MonsterKind.alas: MonsterLook(Color(0xFF8FB8A8), Color(0xFF4E7568), Color(0xFFF5D06B)),
  MonsterKind.neend: MonsterLook(Color(0xFF6E86D6), Color(0xFF34477F), Color(0xFFFFE89A)),
  MonsterKind.mobile: MonsterLook(Color(0xFF5BD6C9), Color(0xFF1E6F6A), Color(0xFFFF6B8A)),
  MonsterKind.dar: MonsterLook(Color(0xFF9B7BD8), Color(0xFF4F3A86), Color(0xFFFFB36B)),
};

/// Draws a monster in a 100×100 design box. No gore: when beaten it gets dizzy (swirly eyes
/// and circling stars) and then poofs into sparkles.
class MonsterPainter extends CustomPainter {
  MonsterPainter({required this.kind, this.boss = false, this.t = 0, this.hit = 0, this.dizzy = 0, this.poof = 0, this.lunge = 0, super.repaint});
  final MonsterKind kind;
  final bool boss;

  /// Idle phase 0..1 (bobbing).
  final double t;

  /// One soft light-up after being hit (0..1, single fade, never flashing).
  final double hit;
  final double dizzy;
  final double poof;

  /// Attack lunge toward the warrior (0..1).
  final double lunge;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 100;
    canvas.save();
    canvas.translate(size.width / 2 - 50 * s, size.height / 2 - 50 * s);
    canvas.scale(s);
    final look = kMonsterLooks[kind]!;
    final bob = math.sin(t * math.pi * 2) * 2.5;
    final shake = hit > 0 ? math.sin(hit * math.pi * 6) * 3 * hit : 0.0;
    final lx = -lunge * 18;
    final scale = (1 - poof * 0.9);
    // shadow
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 94), width: 64 * scale, height: 10 * scale), Paint()..color = const Color(0x55000000));
    if (poof < 1) {
      canvas.save();
      canvas.translate(50 + shake + lx, 55 + bob);
      canvas.scale(scale);
      canvas.rotate(dizzy > 0 ? math.sin(t * math.pi * 4) * 0.08 * dizzy : 0);
      canvas.translate(-50, -55);
      final body = Color.lerp(look.body, Colors.white, hit * 0.35)!;
      final opacity = (1 - poof).clamp(0.0, 1.0);
      final layer = Paint()..color = Color.fromRGBO(255, 255, 255, opacity);
      canvas.saveLayer(const Rect.fromLTWH(-20, -30, 140, 150), layer);
      switch (kind) {
        case MonsterKind.alas:
          _alas(canvas, body, look);
        case MonsterKind.neend:
          _neend(canvas, body, look);
        case MonsterKind.mobile:
          _mobile(canvas, body, look);
        case MonsterKind.dar:
          _dar(canvas, body, look);
      }
      if (boss) _crown(canvas, look);
      _eyes(canvas, look);
      canvas.restore();
      canvas.restore();
    }
    if (dizzy > 0 && poof == 0) _stars(canvas, dizzy);
    if (poof > 0) _sparkles(canvas, poof);
    canvas.restore();
  }

  static final _ink = Paint()
    ..color = const Color(0xFF141821)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  void _fillInk(Canvas c, Path p, Color fill) {
    c.drawPath(p, Paint()..color = fill);
    c.drawPath(p, _ink);
  }

  // ---- आलस-राक्षस: a melting, slouching blob on a cushion, heavy eyelids, yawning ----
  void _alas(Canvas c, Color body, MonsterLook look) {
    final cushion = RRect.fromRectAndRadius(const Rect.fromLTWH(14, 76, 72, 16), const Radius.circular(8));
    c.drawRRect(cushion, Paint()..color = look.accent);
    c.drawRRect(cushion, _ink);
    final p = Path()
      ..moveTo(20, 82)
      ..cubicTo(14, 60, 22, 30, 50, 28)
      ..cubicTo(78, 30, 88, 60, 82, 82)
      ..cubicTo(76, 88, 70, 80, 64, 86)
      ..cubicTo(58, 90, 52, 82, 46, 87)
      ..cubicTo(38, 90, 32, 82, 26, 87)
      ..close();
    _fillInk(c, p, body);
    // drips
    for (final x in [30.0, 58.0, 74.0]) {
      c.drawOval(Rect.fromCenter(center: Offset(x, 90), width: 6, height: 8), Paint()..color = body);
    }
    // drooping arms
    final arm = Path()
      ..moveTo(22, 58)
      ..quadraticBezierTo(10, 66, 14, 78);
    c.drawPath(
      arm,
      Paint()
        ..color = look.dark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
    final arm2 = Path()
      ..moveTo(78, 58)
      ..quadraticBezierTo(90, 66, 86, 78);
    c.drawPath(
      arm2,
      Paint()
        ..color = look.dark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
    // yawn
    final m = Rect.fromCenter(center: const Offset(50, 66), width: 16, height: 12 + 2 * math.sin(t * math.pi * 2));
    c.drawOval(m, Paint()..color = const Color(0xFF3A1F2B));
    c.drawOval(m, _ink);
  }

  // ---- नींद-राक्षस: a fluffy night-cloud with a striped nightcap, closed crescent eyes ----
  void _neend(Canvas c, Color body, MonsterLook look) {
    var p = Path();
    for (final (x, y, r) in const [(30.0, 62.0, 18.0), (50.0, 50.0, 24.0), (70.0, 62.0, 18.0), (40.0, 74.0, 16.0), (60.0, 74.0, 16.0)]) {
      p = Path.combine(PathOperation.union, p, Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r)));
    }
    c.drawPath(p, Paint()..color = body);
    c.drawPath(p, _ink);
    // cap
    final cap = Path()
      ..moveTo(30, 36)
      ..quadraticBezierTo(50, 18, 72, 34)
      ..quadraticBezierTo(80, 18, 90, 22)
      ..quadraticBezierTo(70, 22, 66, 40)
      ..close();
    _fillInk(c, cap, look.dark);
    for (var i = 0; i < 3; i++) {
      c.drawLine(
        Offset(40 + i * 10.0, 30 - i * 1.0),
        Offset(44 + i * 10.0, 38 - i * 1.0),
        Paint()
          ..color = look.accent
          ..strokeWidth = 3,
      );
    }
    c.drawCircle(const Offset(90, 22), 5, Paint()..color = look.accent);
    // Z z
    final z = TextPainter(
      text: TextSpan(
        text: 'Z',
        style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 14 + 3 * math.sin(t * math.pi * 2), fontWeight: FontWeight.w800, color: look.accent),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    z.paint(c, Offset(78, 38 - 4 * t));
    // sleepy mouth
    c.drawArc(const Rect.fromLTWH(44, 64, 12, 6), 0, math.pi, false, _ink);
  }

  // ---- मोबाइल-राक्षस: a glowing screen-creature with notification bubbles and tiny legs ----
  void _mobile(Canvas c, Color body, MonsterLook look) {
    // legs
    for (final x in [38.0, 62.0]) {
      c.drawLine(
        Offset(x, 82),
        Offset(x, 92),
        Paint()
          ..color = look.dark
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round,
      );
    }
    final r = RRect.fromRectAndRadius(const Rect.fromLTWH(26, 22, 48, 64), const Radius.circular(12));
    c.drawRRect(r, Paint()..color = look.dark);
    c.drawRRect(r, _ink);
    final screen = RRect.fromRectAndRadius(const Rect.fromLTWH(31, 28, 38, 50), const Radius.circular(7));
    c.drawRRect(
      screen,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [body, Color.lerp(body, look.dark, 0.5)!],
        ).createShader(screen.outerRect),
    );
    // antenna bubbles
    for (final (x, y, n) in const [(30.0, 12.0, '9'), (70.0, 10.0, '!')]) {
      c.drawLine(Offset(x + (x < 50 ? 4 : -4), 22), Offset(x, y + 6), _ink);
      c.drawCircle(Offset(x, y), 7, Paint()..color = look.accent);
      c.drawCircle(Offset(x, y), 7, _ink);
      final tp = TextPainter(
        text: TextSpan(
          text: n,
          style: const TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(x - tp.width / 2, y - tp.height / 2));
    }
    // grin
    final g = Path()
      ..moveTo(40, 64)
      ..quadraticBezierTo(50, 72, 60, 64);
    c.drawPath(g, _ink);
  }

  // ---- डर-राक्षस: a wobbly worry-shadow with jagged brows and floating "?" ----
  void _dar(Canvas c, Color body, MonsterLook look) {
    final w = math.sin(t * math.pi * 2) * 2;
    final p = Path()
      ..moveTo(22, 88)
      ..cubicTo(16, 50, 26, 22, 50, 20)
      ..cubicTo(74, 22, 84, 50, 78, 88)
      ..quadraticBezierTo(72, 80 + w, 66, 88)
      ..quadraticBezierTo(58, 80 - w, 50, 88)
      ..quadraticBezierTo(42, 80 + w, 34, 88)
      ..quadraticBezierTo(28, 80 - w, 22, 88)
      ..close();
    _fillInk(c, p, body);
    // brows
    c.drawPath(
      Path()
        ..moveTo(32, 40)
        ..lineTo(38, 36)
        ..lineTo(44, 42),
      _ink,
    );
    c.drawPath(
      Path()
        ..moveTo(56, 42)
        ..lineTo(62, 36)
        ..lineTo(68, 40),
      _ink,
    );
    // zigzag mouth
    final z = Path()..moveTo(38, 68);
    for (var i = 1; i <= 6; i++) {
      z.lineTo(38 + i * 4.0, i.isOdd ? 64 : 68);
    }
    c.drawPath(z, _ink);
    // sweat drop
    c.drawOval(const Rect.fromLTWH(74, 34, 6, 9), Paint()..color = const Color(0xFF9EE6FF));
    // "?" marks
    for (final (x, y) in const [(12.0, 24.0), (86.0, 16.0)]) {
      final tp = TextPainter(
        text: TextSpan(
          text: '?',
          style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 16, fontWeight: FontWeight.w800, color: look.accent),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(x, y + 3 * math.sin((t + x / 100) * math.pi * 2)));
    }
  }

  void _eyes(Canvas c, MonsterLook look) {
    final (y, gap, r) = switch (kind) {
      MonsterKind.alas => (52.0, 13.0, 7.0),
      MonsterKind.neend => (54.0, 12.0, 6.0),
      MonsterKind.mobile => (46.0, 9.0, 6.0),
      MonsterKind.dar => (50.0, 12.0, 8.0),
    };
    for (final dx in [-gap, gap]) {
      final o = Offset(50 + dx, y);
      if (dizzy > 0) {
        // swirl eyes
        final sp = Path()..moveTo(o.dx, o.dy);
        for (var a = 0.0; a < math.pi * 4; a += 0.3) {
          final rr = a / (math.pi * 4) * r;
          sp.lineTo(o.dx + math.cos(a + t * 6) * rr, o.dy + math.sin(a + t * 6) * rr);
        }
        c.drawCircle(o, r, Paint()..color = Colors.white);
        c.drawPath(sp, _ink..strokeWidth = 1.6);
        _ink.strokeWidth = 2.4;
        continue;
      }
      switch (kind) {
        case MonsterKind.neend:
          c.drawArc(Rect.fromCircle(center: o, radius: r), 0.2, math.pi - 0.4, false, _ink);
        case MonsterKind.mobile:
          // spiral "hypno" eyes (static, no flashing)
          c.drawCircle(o, r, Paint()..color = Colors.white);
          c.drawCircle(o, r, _ink);
          c.drawCircle(
            o,
            r * 0.55,
            Paint()
              ..color = look.dark
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6,
          );
          c.drawCircle(o, r * 0.2, Paint()..color = look.dark);
        case MonsterKind.alas:
          c.drawCircle(o, r, Paint()..color = Colors.white);
          c.drawCircle(o.translate(0, 2), r * 0.45, Paint()..color = const Color(0xFF141821));
          // heavy eyelid
          c.drawArc(Rect.fromCircle(center: o, radius: r), math.pi, math.pi, true, Paint()..color = look.dark);
          c.drawCircle(o, r, _ink);
        case MonsterKind.dar:
          c.drawCircle(o, r, Paint()..color = const Color(0xFFFFF4D6));
          c.drawCircle(o, r * 0.42, Paint()..color = const Color(0xFFE2563B));
          c.drawCircle(o, r, _ink);
      }
    }
  }

  void _crown(Canvas c, MonsterLook look) {
    final y = switch (kind) {
      MonsterKind.neend => 14.0,
      MonsterKind.mobile => 4.0,
      _ => 16.0,
    };
    final p = Path()
      ..moveTo(36, y + 12)
      ..lineTo(36, y)
      ..lineTo(43, y + 7)
      ..lineTo(50, y - 3)
      ..lineTo(57, y + 7)
      ..lineTo(64, y)
      ..lineTo(64, y + 12)
      ..close();
    c.drawPath(p, Paint()..color = AC.gold);
    c.drawPath(p, _ink);
    c.drawCircle(Offset(50, y + 7), 2.6, Paint()..color = AC.lime);
  }

  void _stars(Canvas c, double d) {
    for (var i = 0; i < 4; i++) {
      final a = t * math.pi * 2 + i * math.pi / 2;
      final o = Offset(50 + math.cos(a) * 26, 20 + math.sin(a) * 7);
      _star(c, o, 5, AC.yellow.withValues(alpha: d));
    }
  }

  void _sparkles(Canvas c, double p) {
    final rnd = math.Random(kind.index * 7 + 3);
    for (var i = 0; i < 18; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final dist = (14 + rnd.nextDouble() * 34) * Curves.easeOut.transform(p);
      final o = Offset(50 + math.cos(a) * dist, 55 + math.sin(a) * dist - 10 * p);
      final col = [AC.lime, AC.yellow, Colors.white, AC.teal][i % 4].withValues(alpha: (1 - p).clamp(0.0, 1.0));
      _star(c, o, 3 + rnd.nextDouble() * 3, col);
    }
    // soft puff cloud
    c.drawCircle(const Offset(50, 55), 26 * (0.6 + p), Paint()..color = Colors.white.withValues(alpha: 0.18 * (1 - p)));
  }

  void _star(Canvas c, Offset o, double r, Color color) {
    final p = Path();
    for (var i = 0; i < 8; i++) {
      final rr = i.isEven ? r : r * 0.42;
      final a = -math.pi / 2 + i * math.pi / 4;
      final pt = o + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    c.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(MonsterPainter old) =>
      old.t != t || old.hit != hit || old.dizzy != dizzy || old.poof != poof || old.lunge != lunge || old.kind != kind || old.boss != boss;
}
