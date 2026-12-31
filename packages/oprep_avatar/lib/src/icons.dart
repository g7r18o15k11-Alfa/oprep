import 'package:oprep_style/plain.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show Duo, G;

import 'catalog.dart';
import 'colors.dart';
import 'levels.dart';
import 'strings.dart';

const _ink = Duo(0xFF141821, 0xFF141821, 0xFFFFFFFF);

Path _starPath(Offset o, double r, {double inner = 0.45, int points = 5}) {
  final path = Path();
  for (var k = 0; k < points * 2; k++) {
    final rr = k.isEven ? r : r * inner;
    final a = -math.pi / 2 + k * math.pi / points;
    final pt = Offset(o.dx + rr * math.cos(a), o.dy + rr * math.sin(a));
    k == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
  }
  return path..close();
}

// =====================================================================  coin

/// A gold OPrep coin, drawn in code.
class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 18});
  final double size;

  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: size, child: CustomPaint(painter: CoinPainter()));
}

/// Paints one coin filling the canvas. [spin] (0..1) squashes it horizontally for a flip effect.
class CoinPainter extends CustomPainter {
  CoinPainter({this.spin = 1.0});
  final double spin;

  @override
  void paint(Canvas c, Size s) {
    final r = math.min(s.width, s.height) / 2;
    final o = s.center(Offset.zero);
    c.save();
    c.translate(o.dx, o.dy);
    c.scale(spin.clamp(0.08, 1.0), 1);
    final rect = Rect.fromCircle(center: Offset.zero, radius: r * 0.96);
    c.drawOval(rect.shift(Offset(0, r * 0.06)), Paint()..color = const Duo(0xFF7A5208, 0xFF7A5208, 0xFF1457B8));
    c.drawOval(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(Offset(-r * 0.35, -r * 0.4), r * 1.5, const [
          Duo(0xFFFFF0A8, 0xFFFFF0A8, 0xFF1457B8),
          Duo(0xFFF5C542, 0xFFF5C542, 0xFF1457B8),
          Duo(0xFFC08A12, 0xFFC08A12, 0xFF1457B8),
        ], const [
          0,
          0.5,
          1
        ]),
    );
    c.drawOval(
      rect.deflate(r * 0.2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.09
        ..color = const Duo(0xFFB07D12, 0xFFB07D12, 0xFF1457B8),
    );
    c.drawPath(_starPath(Offset(0, r * 0.03), r * 0.42), Paint()..color = const Duo(0xFFB07D12, 0xFFB07D12, 0xFF1457B8));
    c.drawPath(_starPath(Offset(-r * 0.03, 0), r * 0.42), Paint()..color = const Duo(0xFFFFE27A, 0xFFFFE27A, 0xFFFFFFFF));
    c.drawOval(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, r * 0.08)
        ..color = const Duo(0xFF6B4706, 0xFF6B4706, 0xFF1457B8),
    );
    c.restore();
  }

  @override
  bool shouldRepaint(CoinPainter old) => old.spin != spin;
}

// =====================================================================  level badge

/// Tier badge (shield emblem) for a level. Use [showName] for "badge + name" in a row.
class LevelBadge extends StatelessWidget {
  const LevelBadge({
    super.key,
    required this.level,
    this.size = 40,
    this.showName = false,
    this.lang = 'hi',
    this.legendStars = 0,
  });

  final WarriorLevel level;
  final double size;
  final bool showName;
  final String lang;

  /// Shown as "★2" next to the name at OP Legend.
  final int legendStars;

  @override
  Widget build(BuildContext context) {
    final info = LevelSystem.info(level);
    final badge = Semantics(
      label: '${AvatarStrings(lang).t('level')}: ${info.name(lang)}',
      child: SizedBox.square(dimension: size, child: CustomPaint(painter: LevelBadgePainter(level))),
    );
    if (!showName) return badge;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        badge,
        SizedBox(width: size * 0.18),
        Text(info.name(lang), style: AvatarText.t(size * 0.42, weight: FontWeight.w800, color: info.color)),
        if (level == WarriorLevel.opLegend && legendStars > 0) ...[
          SizedBox(width: size * 0.12),
          Icon(Icons.star_rounded, size: size * 0.42, color: AvatarColors.gold),
          Text('$legendStars', style: AvatarText.num(size * 0.36, color: AvatarColors.gold)),
        ],
      ],
    );
  }
}

class LevelBadgePainter extends CustomPainter {
  LevelBadgePainter(this.level);
  final WarriorLevel level;

  @override
  void paint(Canvas c, Size s) {
    final info = LevelSystem.info(level);
    // लाइट के सादे रूप में बिल्ला भी नीला/धूसर
    final hue = Plain.on ? info.color : info.bright;
    final w = s.width, h = s.height;
    final i = level.index;
    Offset p(double x, double y) => Offset(x * w, y * h);

    // Glow for the top tiers.
    if (i >= 5 && !Plain.on) {
      c.drawCircle(p(0.5, 0.5), w * 0.42,
          Paint()
            ..color = hue.withValues(alpha: 0.35)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.12));
    }
    // Wings (Master and above) — shield shrinks a little to make room.
    if (i >= 5) {
      for (final m in [1.0, -1.0]) {
        c.save();
        c.translate(w / 2, 0);
        c.scale(m, 1);
        c.translate(-w / 2, 0);
        for (var k = 2; k >= 0; k--) {
          final rootY = 0.36 + k * 0.11;
          final tip = Offset(w * (0.01 + k * 0.05), h * (0.16 + k * 0.17));
          final wing = Path()
            ..moveTo(w * 0.3, h * (rootY - 0.05))
            ..quadraticBezierTo(w * 0.14, h * (rootY - 0.12), tip.dx, tip.dy)
            ..quadraticBezierTo(w * 0.12, h * (rootY + 0.06), w * 0.3, h * (rootY + 0.05))
            ..close();
          c.drawPath(wing, Paint()..color = opShade(hue, Colors.white, 0.35 - k * 0.12));
          c.drawPath(wing, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(0.8, w * 0.022)
            ..strokeJoin = StrokeJoin.round
            ..color = _ink);
        }
        c.restore();
      }
      c.save();
      c.translate(w * 0.5, h * 0.52);
      c.scale(0.8, 0.8);
      c.translate(-w * 0.5, -h * 0.52);
    }
    // Shield.
    final shield = Path()
      ..moveTo(w * 0.5, h * 0.05)
      ..lineTo(w * 0.86, h * 0.19)
      ..lineTo(w * 0.86, h * 0.52)
      ..quadraticBezierTo(w * 0.84, h * 0.8, w * 0.5, h * 0.96)
      ..quadraticBezierTo(w * 0.16, h * 0.8, w * 0.14, h * 0.52)
      ..lineTo(w * 0.14, h * 0.19)
      ..close();
    c.drawPath(
      shield,
      Paint()
        ..shader = ui.Gradient.linear(p(0.3, 0.05), p(0.7, 0.96), [
          G.lift(hue, 0.45),
          hue,
          info.colorDark,
        ], const [
          0,
          0.45,
          1
        ]),
    );
    final inner = shield.transform(
      (Matrix4.identity()
            ..translateByDouble(w * 0.5, h * 0.5, 0, 1)
            ..scaleByDouble(0.78, 0.78, 1, 1)
            ..translateByDouble(-w * 0.5, -h * 0.5, 0, 1))
          .storage,
    );
    c.drawPath(inner, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.03
      ..color = G.hi.withValues(alpha: 0.45));
    c.drawPath(shield, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, w * 0.045)
      ..strokeJoin = StrokeJoin.round
      ..color = _ink);
    // Emblem.
    final emblem = G.hi;
    final ew = math.max(1.2, w * 0.075);
    void chevron(double y, double half) {
      final path = Path()
        ..moveTo(w * (0.5 - half), h * (y + half * 0.75))
        ..lineTo(w * 0.5, h * y)
        ..lineTo(w * (0.5 + half), h * (y + half * 0.75));
      c.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ew + w * 0.05
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = info.colorDark);
      c.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ew
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = emblem);
    }

    void star(Offset o, double r) {
      c.drawPath(_starPath(o, r), Paint()..color = info.colorDark);
      c.drawPath(_starPath(o.translate(0, -w * 0.015), r * 0.86), Paint()..color = emblem);
    }

    void gem(Offset o, double r) {
      final g = Path()
        ..moveTo(o.dx, o.dy - r)
        ..lineTo(o.dx + r * 0.8, o.dy)
        ..lineTo(o.dx, o.dy + r)
        ..lineTo(o.dx - r * 0.8, o.dy)
        ..close();
      c.drawPath(g, Paint()..color = emblem);
      c.drawPath(g, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.035
        ..color = info.colorDark);
      c.drawLine(Offset(o.dx - r * 0.8, o.dy), Offset(o.dx + r * 0.8, o.dy), Paint()
        ..strokeWidth = w * 0.02
        ..color = info.colorDark);
    }

    switch (level) {
      case WarriorLevel.bronze:
        chevron(0.42, 0.2);
      case WarriorLevel.silver:
        chevron(0.34, 0.2);
        chevron(0.52, 0.2);
      case WarriorLevel.gold:
        chevron(0.28, 0.19);
        chevron(0.44, 0.19);
        chevron(0.6, 0.19);
      case WarriorLevel.platinum:
        star(p(0.5, 0.48), w * 0.22);
      case WarriorLevel.diamond:
        gem(p(0.5, 0.48), w * 0.22);
      case WarriorLevel.master:
        gem(p(0.5, 0.4), w * 0.16);
        chevron(0.62, 0.17);
      case WarriorLevel.grandmaster:
        star(p(0.5, 0.38), w * 0.17);
        chevron(0.57, 0.16);
        chevron(0.7, 0.13);
      case WarriorLevel.opLegend:
        final y = 0.3;
        final crown = Path()
          ..moveTo(w * 0.3, h * (y + 0.26))
          ..lineTo(w * 0.28, h * (y + 0.06))
          ..lineTo(w * 0.39, h * (y + 0.15))
          ..lineTo(w * 0.5, h * (y - 0.02))
          ..lineTo(w * 0.61, h * (y + 0.15))
          ..lineTo(w * 0.72, h * (y + 0.06))
          ..lineTo(w * 0.7, h * (y + 0.26))
          ..close();
        c.drawPath(crown, Paint()..color = AvatarColors.gold);
        c.drawPath(crown, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.035
          ..strokeJoin = StrokeJoin.round
          ..color = _ink);
        chevron(0.64, 0.16);
    }
    if (i >= 5) c.restore();
  }

  @override
  bool shouldRepaint(LevelBadgePainter old) => old.level != level;
}

// =====================================================================  power-up icons

/// Icon tile for a power-up id from [ShopCatalog.powerUps].
class PowerUpIcon extends StatelessWidget {
  const PowerUpIcon({super.key, required this.id, this.size = 48});
  final String id;
  final double size;

  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: size, child: CustomPaint(painter: PowerUpIconPainter(id)));
}

class PowerUpIconPainter extends CustomPainter {
  PowerUpIconPainter(this.id);
  final String id;

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    Offset p(double x, double y) => Offset(x * w, y * h);
    final (Color a, Color b) = switch (id) {
      ShopCatalog.hint => (const Duo(0xFF3B3410, 0xFF3B3410, 0xFFFFFFFF), const Duo(0xFF1B180A, 0xFF1B180A, 0xFFFFFFFF)),
      ShopCatalog.fiftyFifty => (const Duo(0xFF1E2A44, 0xFF1E2A44, 0xFFFFFFFF), const Duo(0xFF111827, 0xFF111827, 0xFFFFFFFF)),
      ShopCatalog.streakShield => (const Duo(0xFF3A1E12, 0xFF3A1E12, 0xFFFFFFFF), const Duo(0xFF1C0F0A, 0xFF1C0F0A, 0xFFFFFFFF)),
      ShopCatalog.timeFreeze => (const Duo(0xFF123247, 0xFF123247, 0xFFFFFFFF), const Duo(0xFF0A1724, 0xFF0A1724, 0xFFFFFFFF)),
      ShopCatalog.comboShield => (const Duo(0xFF3A1238, 0xFF3A1238, 0xFFFFFFFF), const Duo(0xFF1A0A1A, 0xFF1A0A1A, 0xFFFFFFFF)),
      _ => (const Duo(0xFF2A3410, 0xFF2A3410, 0xFFFFFFFF), const Duo(0xFF141A08, 0xFF141A08, 0xFFFFFFFF)),
    };
    final tile = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(w * 0.26));
    c.drawRRect(tile, Paint()..shader = ui.Gradient.linear(p(0, 0), p(1, 1), [a, b]));
    c.drawRRect(tile.deflate(w * 0.015), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.03
      ..color = G.hi.withValues(alpha: 0.1));
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.045
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = _ink;

    switch (id) {
      case ShopCatalog.hint:
        // Light bulb.
        if (!Plain.on) c.drawCircle(p(0.5, 0.42), w * 0.3, Paint()
          ..color = const Duo(0xFFFFE066, 0xFFFFE066, 0xFF1457B8).withValues(alpha: 0.35)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.08));
        final bulb = Path()
          ..addOval(Rect.fromCircle(center: p(0.5, 0.4), radius: w * 0.2));
        c.drawPath(bulb, Paint()..shader = ui.Gradient.radial(p(0.44, 0.33), w * 0.25, const [Duo(0xFFFFF7C2, 0xFFFFF7C2, 0xFFFFFFFF), Duo(0xFFFFD43B, 0xFFFFD43B, 0xFF1457B8)]));
        c.drawPath(bulb, stroke);
        final base = RRect.fromRectAndRadius(Rect.fromCenter(center: p(0.5, 0.68), width: w * 0.2, height: h * 0.14), Radius.circular(w * 0.04));
        c.drawRRect(base, Paint()..color = const Duo(0xFF9AA4B5, 0xFF9AA4B5, 0xFFB9C4D3));
        c.drawRRect(base, stroke);
        c.drawLine(p(0.42, 0.66), p(0.58, 0.66), stroke..strokeWidth = w * 0.025);
        final fil = Path()
          ..moveTo(w * 0.45, h * 0.52)
          ..lineTo(w * 0.45, h * 0.42)
          ..quadraticBezierTo(w * 0.5, h * 0.34, w * 0.55, h * 0.42)
          ..lineTo(w * 0.55, h * 0.52);
        c.drawPath(fil, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.03
          ..strokeJoin = StrokeJoin.round
          ..color = const Duo(0xFFB7791F, 0xFFB7791F, 0xFF1457B8));
      case ShopCatalog.fiftyFifty:
        // Four options: two struck out, two kept.
        for (var k = 0; k < 4; k++) {
          final y = 0.2 + k * 0.165;
          final keep = k == 0 || k == 2;
          final r = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.2, h * y, w * 0.6, h * 0.12), Radius.circular(w * 0.06));
          c.drawRRect(r, Paint()..color = keep ? AvatarColors.lime : const Duo(0xFF3A4252, 0xFF3A4252, 0xFF56657A));
          c.drawRRect(r, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.025
            ..color = _ink);
          if (!keep) {
            c.drawLine(Offset(w * 0.16, h * (y + 0.06)), Offset(w * 0.84, h * (y + 0.06)), Paint()
              ..strokeWidth = w * 0.05
              ..strokeCap = StrokeCap.round
              ..color = const Duo(0xFFFF6B6B, 0xFFFF6B6B, 0xFFC62828));
          }
        }
      case ShopCatalog.streakShield:
        final sh = Path()
          ..moveTo(w * 0.5, h * 0.14)
          ..lineTo(w * 0.8, h * 0.25)
          ..quadraticBezierTo(w * 0.8, h * 0.66, w * 0.5, h * 0.88)
          ..quadraticBezierTo(w * 0.2, h * 0.66, w * 0.2, h * 0.25)
          ..close();
        c.drawPath(sh, Paint()..shader = ui.Gradient.linear(p(0.5, 0.14), p(0.5, 0.88), const [Duo(0xFF9AD2FF, 0xFF9AD2FF, 0xFF1457B8), Duo(0xFF2B6CB0, 0xFF2B6CB0, 0xFF1457B8)]));
        c.drawPath(sh, stroke);
        final flame = Path()
          ..moveTo(w * 0.5, h * 0.3)
          ..quadraticBezierTo(w * 0.66, h * 0.48, w * 0.6, h * 0.62)
          ..quadraticBezierTo(w * 0.56, h * 0.72, w * 0.5, h * 0.72)
          ..quadraticBezierTo(w * 0.42, h * 0.72, w * 0.4, h * 0.62)
          ..quadraticBezierTo(w * 0.38, h * 0.5, w * 0.47, h * 0.44)
          ..quadraticBezierTo(w * 0.47, h * 0.52, w * 0.52, h * 0.54)
          ..quadraticBezierTo(w * 0.55, h * 0.42, w * 0.5, h * 0.3)
          ..close();
        c.drawPath(flame, Paint()..shader = ui.Gradient.linear(p(0.5, 0.3), p(0.5, 0.72), const [Duo(0xFFFFD166, 0xFFFFD166, 0xFF1457B8), Duo(0xFFFF7A2F, 0xFFFF7A2F, 0xFF1457B8)]));
        c.drawPath(flame, stroke..strokeWidth = w * 0.03);
      case ShopCatalog.timeFreeze:
        // Stopwatch with an ice-blue face and a frozen hand.
        if (!Plain.on) c.drawCircle(p(0.5, 0.56), w * 0.3, Paint()
          ..color = const Duo(0xFF8FE3FF, 0xFF8FE3FF, 0xFF1457B8).withValues(alpha: 0.25)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.06));
        c.drawCircle(p(0.5, 0.56), w * 0.27, Paint()..shader = ui.Gradient.radial(p(0.42, 0.46), w * 0.32, const [Duo(0xFFE6FAFF, 0xFFE6FAFF, 0xFFFFFFFF), Duo(0xFF5BC0EB, 0xFF5BC0EB, 0xFF1457B8)]));
        c.drawCircle(p(0.5, 0.56), w * 0.27, stroke);
        final knob = RRect.fromRectAndRadius(Rect.fromCenter(center: p(0.5, 0.22), width: w * 0.16, height: h * 0.08), Radius.circular(w * 0.03));
        c.drawRRect(knob, Paint()..color = const Duo(0xFF9AA4B5, 0xFF9AA4B5, 0xFFB9C4D3));
        c.drawRRect(knob, stroke);
        c.drawLine(p(0.5, 0.56), p(0.5, 0.38), stroke);
        c.drawLine(p(0.5, 0.56), p(0.63, 0.63), stroke);
        // snowflake sparkle
        final ice = Paint()
          ..strokeWidth = w * 0.025
          ..strokeCap = StrokeCap.round
          ..color = G.hi;
        for (var k = 0; k < 3; k++) {
          final a = k * math.pi / 3;
          c.drawLine(Offset(w * 0.78 + math.cos(a) * w * 0.07, h * 0.28 + math.sin(a) * w * 0.07), Offset(w * 0.78 - math.cos(a) * w * 0.07, h * 0.28 - math.sin(a) * w * 0.07), ice);
        }
      case ShopCatalog.comboShield:
        // Small shield with a lightning bolt (the streak keeps going).
        final sh = Path()
          ..moveTo(w * 0.5, h * 0.16)
          ..lineTo(w * 0.78, h * 0.26)
          ..quadraticBezierTo(w * 0.78, h * 0.64, w * 0.5, h * 0.86)
          ..quadraticBezierTo(w * 0.22, h * 0.64, w * 0.22, h * 0.26)
          ..close();
        c.drawPath(sh, Paint()..shader = ui.Gradient.linear(p(0.5, 0.16), p(0.5, 0.86), const [Duo(0xFFFF9BE8, 0xFFFF9BE8, 0xFF1457B8), Duo(0xFFB03AA0, 0xFFB03AA0, 0xFF1457B8)]));
        c.drawPath(sh, stroke);
        final bolt = Path()
          ..moveTo(w * 0.55, h * 0.28)
          ..lineTo(w * 0.38, h * 0.54)
          ..lineTo(w * 0.5, h * 0.54)
          ..lineTo(w * 0.44, h * 0.74)
          ..lineTo(w * 0.63, h * 0.46)
          ..lineTo(w * 0.51, h * 0.46)
          ..close();
        c.drawPath(bolt, Paint()..color = const Duo(0xFFFFE066, 0xFFFFE066, 0xFF1457B8));
        c.drawPath(bolt, stroke..strokeWidth = w * 0.03);
      default:
        // 2x coins: two coins + "2x".
        for (final (o, r) in [(p(0.4, 0.42), w * 0.22), (p(0.58, 0.54), w * 0.22)]) {
          c.save();
          c.translate(o.dx - r, o.dy - r);
          CoinPainter().paint(c, Size(r * 2, r * 2));
          c.restore();
        }
        final tp = TextPainter(
          text: TextSpan(text: '2x', style: AvatarText.num(w * 0.3, color: AvatarColors.lime).copyWith(
            shadows: [OpTextGlow(color: Colors.black, blurRadius: w * 0.04, offset: Offset(0, w * 0.02))],
          )),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(c, Offset(w * 0.94 - tp.width, h * 0.94 - tp.height));
    }
  }

  @override
  bool shouldRepaint(PowerUpIconPainter old) => old.id != id;
}
