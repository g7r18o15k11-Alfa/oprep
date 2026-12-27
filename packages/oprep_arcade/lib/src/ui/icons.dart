import 'package:oprep_style/plain.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show Duo;

import '../core/catalog.dart';
import 'theme.dart';

/// Game icon drawn in code (original art).
class GameIcon extends StatelessWidget {
  const GameIcon(this.gameId, {super.key, this.size = 56, this.locked = false});
  final String gameId;
  final double size;
  final bool locked;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: GameIconPainter(gameId, locked: locked)),
  );
}

Color gameColor(String id) => switch (id) {
  ArcadeGames.mathGym => AC.lime,
  ArcadeGames.sentenceBuilder => AC.blue,
  ArcadeGames.vocabBuilder => AC.pink,
  ArcadeGames.mathDash => AC.orange,
  ArcadeGames.mathGrid => AC.teal,
  ArcadeGames.wordRain => const Duo(0xFF7DD3FC, 0xFF046390, 0xFF1457B8),
  ArcadeGames.mathRain => AC.yellow,
  ArcadeGames.fastFire => const Duo(0xFFFF7A59, 0xFFB32705, 0xFFC02020),
  _ => AC.purple,
};

class GameIconPainter extends CustomPainter {
  GameIconPainter(this.id, {this.locked = false});
  final String id;
  final bool locked;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.scale(s / 100);
    final c = gameColor(id);
    final bg = Paint()
      ..shader = OpLinear(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(c, AC.bg, 0.55)!, Color.lerp(c, AC.bg, 0.82)!],
      ).createShader(const Rect.fromLTWH(0, 0, 100, 100));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 100, 100), Radius.circular(Plain.on ? 12 : 26)), bg);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(1, 1, 98, 98), Radius.circular(Plain.on ? 11 : 25)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = c.withValues(alpha: 0.6),
    );
    switch (id) {
      case ArcadeGames.mathGym:
        _gym(canvas, c);
      case ArcadeGames.sentenceBuilder:
        _tiles(canvas, c);
      case ArcadeGames.vocabBuilder:
        _book(canvas, c);
      case ArcadeGames.mathDash:
        _dash(canvas, c);
      case ArcadeGames.mathGrid:
        _grid(canvas, c);
      case ArcadeGames.wordRain:
        _rain(canvas, c, const ['go', 'went', 'gone']);
      case ArcadeGames.mathRain:
        _rain(canvas, c, const ['56', '48', '63']);
      case ArcadeGames.fastFire:
        _bolt(canvas, c);
      default:
        _monster(canvas, c);
    }
    if (locked) {
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 100, 100), Radius.circular(Plain.on ? 12 : 26)), Paint()..color = const Duo(0x990B0E14, 0x99FFFDF6, 0x99FFFFFF));
      final lp = Paint()..color = AC.text;
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(36, 48, 28, 22), const Radius.circular(5)), lp);
      canvas.drawArc(
        const Rect.fromLTWH(40, 34, 20, 26),
        math.pi,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = AC.text,
      );
      canvas.drawCircle(const Offset(50, 58), 3.5, Paint()..color = AC.bg);
    }
  }

  void _text(Canvas canvas, String t, Offset center, double size, Color color, {String font = 'SpaceGrotesk'}) {
    final tp = TextPainter(
      text: TextSpan(
        text: t,
        style: TextStyle(fontFamily: font, fontFamilyFallback: const ['Mukta'], fontSize: size, fontWeight: FontWeight.w800, color: color, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  void _gym(Canvas canvas, Color c) {
    // dumbbell made of a bar and two "+" / "×" plates
    final bar = Paint()..color = AC.text;
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(22, 46, 56, 8), const Radius.circular(4)), bar);
    for (final x in [14.0, 64.0]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, 28, 22, 44), const Radius.circular(8)), Paint()..color = c); // plain-ok: चिह्न की छोटी आकृति
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, 28, 22, 44), const Radius.circular(8)), // plain-ok: चिह्न की छोटी आकृति
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = AC.bg,
      );
    }
    _text(canvas, '+', const Offset(25, 50), 26, AC.bg);
    _text(canvas, '×', const Offset(75, 50), 24, AC.bg);
    _text(canvas, '÷', const Offset(50, 22), 18, AC.text);
  }

  void _tiles(Canvas canvas, Color c) {
    final cols = [c, AC.lime, AC.yellow];
    final words = ['I', 'am', 'here'];
    for (var i = 0; i < 3; i++) {
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(12 + i * 4.0, 18 + i * 22.0, 60 - i * 4.0, 18), const Radius.circular(6));
      canvas.drawRRect(r.shift(const Offset(0, 3)), Paint()..color = const Color(0x55000000));
      canvas.drawRRect(r, Paint()..color = cols[i]);
      _text(canvas, words[i], r.center, 13, AC.bg);
    }
    // check mark
    final p = Path()
      ..moveTo(70, 74)
      ..lineTo(78, 82)
      ..lineTo(92, 64);
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = AC.green,
    );
  }

  void _book(Canvas canvas, Color c) {
    final left = Path()
      ..moveTo(50, 32)
      ..quadraticBezierTo(34, 24, 14, 28)
      ..lineTo(14, 76)
      ..quadraticBezierTo(34, 72, 50, 80)
      ..close();
    final right = Path()
      ..moveTo(50, 32)
      ..quadraticBezierTo(66, 24, 86, 28)
      ..lineTo(86, 76)
      ..quadraticBezierTo(66, 72, 50, 80)
      ..close();
    canvas.drawPath(left, Paint()..color = AC.text);
    canvas.drawPath(right, Paint()..color = const Duo(0xFFE3E7EE, 0xFF3A425E, 0xFF56657A));
    canvas.drawLine(
      const Offset(50, 32),
      const Offset(50, 80),
      Paint()
        ..color = c
        ..strokeWidth = 3,
    );
    _text(canvas, 'अ', const Offset(32, 52), 22, AC.bg, font: 'Mukta');
    _text(canvas, 'A', const Offset(68, 52), 22, AC.bg);
    canvas.drawCircle(const Offset(80, 20), 7, Paint()..color = c);
  }

  /// Three word/number drops falling onto a gap bar.
  void _rain(Canvas canvas, Color c, List<String> words) {
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = const Duo(0xFF141821, 0xFFFFFDF6, 0xFFFFFFFF);
    for (var i = 0; i < 3; i++) {
      final x = 18.0 + i * 23, y = 14.0 + (i == 1 ? 16 : 4) + i * 3;
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, y, 26, 20), const Radius.circular(10)); // plain-ok: चिह्न की छोटी आकृति
      canvas.drawRRect(r, Paint()..color = i == 1 ? AC.lime : c);
      canvas.drawRRect(r, ink);
      final tp = TextPainter(
        text: TextSpan(
          text: words[i],
          style: const TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 9, fontWeight: FontWeight.w800, color: Duo(0xFF141821, 0xFFFFFDF6, 0xFFFFFFFF)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x + 13 - tp.width / 2, y + 10 - tp.height / 2));
      // drip trail
      canvas.drawLine(
        Offset(x + 13, y - 8),
        Offset(x + 13, y - 2),
        Paint()
          ..color = c.withValues(alpha: 0.6)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
    // the sentence bar with a glowing gap
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(14, 66, 72, 18), const Radius.circular(6)), Paint()..color = const Duo(0xFF233054, 0xFFCDBF95, 0xFFD5DCE6));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(38, 69, 24, 12), const Radius.circular(4)), Paint()..color = AC.lime.withValues(alpha: 0.85));
    canvas.drawLine(
      const Offset(20, 75),
      const Offset(33, 75),
      Paint()
        ..color = AC.text
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      const Offset(67, 75),
      const Offset(80, 75),
      Paint()
        ..color = AC.text
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  /// A lightning bolt over a speed ring.
  void _bolt(Canvas canvas, Color c) {
    canvas.drawArc(
      const Rect.fromLTWH(18, 18, 64, 64),
      math.pi * 0.75,
      math.pi * 1.5,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..color = c.withValues(alpha: 0.5),
    );
    final p = Path()
      ..moveTo(56, 14)
      ..lineTo(32, 54)
      ..lineTo(48, 54)
      ..lineTo(42, 86)
      ..lineTo(70, 42)
      ..lineTo(53, 42)
      ..close();
    canvas.drawPath(p, Paint()..color = AC.yellow);
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..color = const Duo(0xFF141821, 0xFFFFFDF6, 0xFFFFFFFF),
    );
  }

  void _dash(Canvas canvas, Color c) {
    // track + hurdle + speed lines + "?" flag
    canvas.drawRect(const Rect.fromLTWH(8, 76, 84, 5), Paint()..color = AC.text.withValues(alpha: 0.5));
    final h = Paint()..color = c;
    canvas.drawRect(const Rect.fromLTWH(56, 50, 5, 27), h);
    canvas.drawRect(const Rect.fromLTWH(80, 50, 5, 27), h);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(52, 46, 37, 9), const Radius.circular(3)), Paint()..color = AC.text);
    _text(canvas, '?', const Offset(70, 31), 22, AC.lime);
    final sl = Paint()
      ..color = AC.lime
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      canvas.drawLine(Offset(12, 40 + i * 12.0), Offset(36 - i * 6.0, 40 + i * 12.0), sl);
    }
    // runner blob
    canvas.drawCircle(const Offset(40, 50), 9, Paint()..color = AC.lime);
  }

  void _grid(Canvas canvas, Color c) {
    final r = const Rect.fromLTWH(16, 16, 68, 68);
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), Paint()..color = AC.card); // plain-ok: चिह्न की छोटी आकृति
    final thin = Paint()
      ..color = AC.line
      ..strokeWidth = 1.5;
    for (var i = 1; i < 3; i++) {
      canvas.drawLine(Offset(16 + i * 22.67, 16), Offset(16 + i * 22.67, 84), thin);
      canvas.drawLine(Offset(16, 16 + i * 22.67), Offset(84, 16 + i * 22.67), thin);
    }
    final thick = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..color = c;
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), thick); // plain-ok: चिह्न की छोटी आकृति
    canvas.drawLine(const Offset(38.7, 16), const Offset(38.7, 61.3), thick);
    canvas.drawLine(const Offset(38.7, 61.3), const Offset(84, 61.3), thick);
    _text(canvas, '6×', const Offset(27, 25), 10, c);
    _text(canvas, '2', const Offset(27, 50), 15, AC.text);
    _text(canvas, '3', const Offset(50, 50), 15, AC.text);
    _text(canvas, '1', const Offset(73, 73), 15, AC.lime);
  }

  void _monster(Canvas canvas, Color c) {
    // cute round monster with one horn, dizzy stars, lime beam
    canvas.drawCircle(const Offset(58, 58), 26, Paint()..color = c);
    final horn = Path()
      ..moveTo(50, 34)
      ..lineTo(56, 18)
      ..lineTo(62, 33)
      ..close();
    canvas.drawPath(horn, Paint()..color = AC.yellow);
    canvas.drawCircle(const Offset(50, 54), 7, Paint()..color = AC.text);
    canvas.drawCircle(const Offset(66, 54), 7, Paint()..color = AC.text);
    canvas.drawCircle(const Offset(51, 55), 3, Paint()..color = AC.bg);
    canvas.drawCircle(const Offset(65, 55), 3, Paint()..color = AC.bg);
    canvas.drawArc(
      const Rect.fromLTWH(48, 60, 20, 12),
      0,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = AC.bg,
    );
    final beam = Paint()
      ..color = AC.lime
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(10, 86), const Offset(36, 66), beam);
    canvas.drawCircle(const Offset(36, 66), 6, Paint()..color = AC.lime.withValues(alpha: 0.5));
  }

  @override
  bool shouldRepaint(GameIconPainter old) => old.id != id || old.locked != locked;
}
