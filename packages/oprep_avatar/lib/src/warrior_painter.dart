import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show setEquals;

import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'levels.dart';

// Original OPrep warrior, drawn only with vector shapes.
// Design space: 100 x 120 units (character stands on y ≈ 112). The painter scales a
// "view" rectangle of this space into the widget, so the same drawing serves the
// 48 px top bar (bust view), the 240 px profile/shop (full view) and item thumbnails.

const _ink = Color(0xFF141821);
const _ow = 1.05; // outline width (units)

class _Pal {
  static const skin = Color(0xFFC88A5C);
  static const skinLight = Color(0xFFE2AD82);
  static const skinShade = Color(0xFFA2663F);
  static const hair = Color(0xFF261D1B);
  static const hairHi = Color(0xFF54423A);
  static const shirt = Color(0xFF30425E);
  static const shirtShade = Color(0xFF223049);
  static const pants = Color(0xFF3B4356);
  static const pantsShade = Color(0xFF2A3040);
  static const boot = Color(0xFF2A303C);
  static const bootShade = Color(0xFF1A1E27);
  static const sole = Color(0xFF0E1117);
  static const lime = Color(0xFFC9F24D);
  static const limeDeep = Color(0xFF7FA01C);
  static const gold = Color(0xFFF5C542);
  static const goldLight = Color(0xFFFFE89A);
  static const goldDeep = Color(0xFFA9740C);
  static const steelDark = Color(0xFF4F5869);
  static const plat = Color(0xFFE8EEF5);
  static const platShade = Color(0xFFA4B0C1);
  static const under = Color(0xFF3A4252);
  static const dark = Color(0xFF1C2638);
  static const darkShade = Color(0xFF101828);
  static const cyan = Color(0xFF5CE1FF);
  static const purple = Color(0xFF8B5CF6);
  static const purpleLight = Color(0xFFC4B5FD);
  static const purpleDeep = Color(0xFF4C1D95);
  static const olive = Color(0xFF55653F);
  static const oliveShade = Color(0xFF3E4A2D);
  static const red = Color(0xFFFF6B6B);
}

/// Framing of the drawing.
enum AvatarFraming {
  /// Bust (head + shoulders) below 96 px, full body above.
  auto,

  /// Whole warrior.
  full,

  /// Head and shoulders — best for small sizes such as a 48 px top bar.
  bust,
}

/// View rectangles in design units.
class WarriorViews {
  WarriorViews._();
  static const full = Rect.fromLTWH(-10, 0, 120, 120);
  static const bust = Rect.fromLTWH(11, 1.5, 78, 78);
  static const bustCrown = Rect.fromLTWH(11, -1, 78, 78);

  /// Close-up used for the shop thumbnail of each item.
  static Rect forItem(String id) {
    switch (id) {
      case ShopCatalog.headband:
        return const Rect.fromLTWH(22, 6, 62, 50);
      case ShopCatalog.helmet:
        return const Rect.fromLTWH(22, 4, 56, 52);
      case ShopCatalog.crown:
        return const Rect.fromLTWH(22, -2, 56, 48);
      case ShopCatalog.toyBlaster:
      case ShopCatalog.goldBlaster:
      case ShopCatalog.crystalBlaster:
        return const Rect.fromLTWH(-1, 68, 46, 34);
      case ShopCatalog.gloves:
        return const Rect.fromLTWH(10, 64, 48, 32);
      case ShopCatalog.shield:
        return const Rect.fromLTWH(52, 62, 50, 48);
      case ShopCatalog.shoulderGlow:
        return const Rect.fromLTWH(16, 36, 68, 44);
      case ShopCatalog.medals:
        return const Rect.fromLTWH(30, 50, 48, 34);
      case ShopCatalog.tacticalJacket:
      case ShopCatalog.lightArmour:
        return const Rect.fromLTWH(14, 42, 72, 50);
      case ShopCatalog.fullArmour:
      case ShopCatalog.glowArmour:
        return const Rect.fromLTWH(10, 40, 80, 64);
      default:
        return const Rect.fromLTWH(0, 2, 100, 112);
    }
  }
}

/// Paints the universal OPrep warrior with the given level and equipped items.
class WarriorPainter extends CustomPainter {
  WarriorPainter({
    required this.level,
    required this.equipped,
    this.medals = 1,
    this.view = WarriorViews.full,
    this.animation,
    this.staticT = 0.12,
    this.backdrop = false,
  }) : super(repaint: animation);

  final WarriorLevel level;
  final Set<String> equipped;

  /// Number of chest medals (1..5) when the medal item is worn.
  final int medals;
  final Rect view;

  /// 0..1 looping animation (breathing, glow, blink). Null = still image at [staticT].
  final Animation<double>? animation;
  final double staticT;

  /// Draw a round dark disc with a tier-coloured ring behind (for the top bar).
  final bool backdrop;

  bool _has(String id) => equipped.contains(id);

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation?.value ?? staticT;
    final tier = LevelSystem.info(level);
    final sc = math.min(size.width / view.width, size.height / view.height);

    if (backdrop) _backdrop(canvas, size, tier);

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (backdrop) {
      final r = math.min(size.width, size.height) / 2;
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: size.center(Offset.zero), radius: r * 0.94)));
    }
    canvas.translate((size.width - view.width * sc) / 2, (size.height - view.height * sc) / 2);
    canvas.scale(sc);
    canvas.translate(-view.left, -view.top);
    _Warrior(canvas, this, t, tier).draw();
    canvas.restore();
  }

  void _backdrop(Canvas c, Size size, LevelInfo tier) {
    final center = size.center(Offset.zero);
    final r = math.min(size.width, size.height) / 2;
    c.drawCircle(
      center,
      r,
      Paint()
        ..shader = ui.Gradient.radial(center.translate(0, -r * 0.3), r * 1.2, [
          Color.lerp(tier.colorDark, const Color(0xFF1A2130), 0.55)!,
          const Color(0xFF0F131A),
        ]),
    );
    c.drawCircle(
      center,
      r - r * 0.04,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, r * 0.08)
        ..shader = ui.Gradient.linear(center.translate(0, -r), center.translate(0, r), [tier.bright, tier.colorDark]),
    );
  }

  @override
  bool shouldRepaint(WarriorPainter old) =>
      old.level != level ||
      !setEquals(old.equipped, equipped) ||
      old.medals != medals ||
      old.view != view ||
      old.staticT != staticT ||
      old.backdrop != backdrop ||
      old.animation != animation;
}

class _Warrior {
  _Warrior(this.c, this.p, this.t, this.tier);
  final Canvas c;
  final WarriorPainter p;
  final double t;
  final LevelInfo tier;

  double get _wave => math.sin(2 * math.pi * t);
  double get _pulse => 0.5 + 0.5 * math.sin(2 * math.pi * t * 2);
  double get _bodyDy => -0.55 * (0.5 + 0.5 * _wave);
  bool get _blink => t > 0.905 && t < 0.945;

  bool has(String id) => p._has(id);

  String? get body {
    for (final id in [ShopCatalog.glowArmour, ShopCatalog.fullArmour, ShopCatalog.lightArmour, ShopCatalog.tacticalJacket]) {
      if (has(id)) return id;
    }
    return null;
  }

  String? get weapon {
    for (final id in [ShopCatalog.crystalBlaster, ShopCatalog.goldBlaster, ShopCatalog.toyBlaster]) {
      if (has(id)) return id;
    }
    return null;
  }

  bool get heavyArmour => body == ShopCatalog.fullArmour || body == ShopCatalog.glowArmour;

  // ---------------------------------------------------------------- helpers
  Paint _fill(Color col) => Paint()
    ..color = col
    ..isAntiAlias = true;

  static List<double>? _stops(List<Color> cols, List<double>? stops) =>
      stops ?? (cols.length == 2 ? null : [for (var i = 0; i < cols.length; i++) i / (cols.length - 1)]);

  Paint _lin(Offset a, Offset b, List<Color> cols, [List<double>? stops]) =>
      Paint()..shader = ui.Gradient.linear(a, b, cols, _stops(cols, stops));

  Paint _rad(Offset center, double r, List<Color> cols, [List<double>? stops]) =>
      Paint()..shader = ui.Gradient.radial(center, r, cols, _stops(cols, stops));

  void _outline(Path path, {double w = _ow, Color color = _ink}) => c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..color = color,
      );

  void _fs(Path path, Paint fill, {double w = _ow}) {
    c.drawPath(path, fill);
    _outline(path, w: w);
  }

  void _line(Offset a, Offset b, Color col, double w, {StrokeCap cap = StrokeCap.round}) => c.drawLine(
        a,
        b,
        Paint()
          ..color = col
          ..strokeWidth = w
          ..strokeCap = cap,
      );

  void _strokePath(Path path, Color col, double w, {double blur = 0}) {
    final pt = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = col;
    if (blur > 0) pt.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
    c.drawPath(path, pt);
  }

  /// Glowing line: soft blurred halo + bright core.
  void _glow(Path path, Color col, double w, {double strength = 1}) {
    _strokePath(path, col.withValues(alpha: 0.55 * strength), w * 2.6, blur: w * 1.4);
    _strokePath(path, col, w);
    _strokePath(path, Colors.white.withValues(alpha: 0.7 * strength), w * 0.35);
  }

  void _softGlow(Offset center, double r, Color col, double alpha) => c.drawCircle(
        center,
        r,
        Paint()
          ..color = col.withValues(alpha: alpha)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.55),
      );

  /// Side shading to give round volume.
  void _sideShade(Path path, double left, double right, {double a = 0.22}) {
    c.drawPath(
      path,
      _lin(Offset(left, 0), Offset(right, 0), [
        Colors.black.withValues(alpha: a),
        Colors.black.withValues(alpha: 0),
        Colors.black.withValues(alpha: 0),
        Colors.black.withValues(alpha: a * 1.2),
      ], const [0, 0.32, 0.62, 1]),
    );
  }

  /// Capsule limb with outline.
  void _limb(Offset a, Offset b, double w, Color col, {Color? shade}) {
    _line(a, b, _ink, w + _ow * 2);
    _line(a, b, col, w);
    if (shade != null) {
      final d = (b - a);
      final n = Offset(d.dy, -d.dx) / d.distance;
      _line(a + n * (w * 0.28), b + n * (w * 0.28), shade, w * 0.38);
    }
  }

  Path _mirror(Path path) => path.transform(Float64List.fromList([-1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 100, 0, 0, 1]));

  // ---------------------------------------------------------------- main
  void draw() {
    if (has(ShopCatalog.aura)) _auraBack();
    _groundShadow();
    if (has(ShopCatalog.cape)) _cape();
    if (has(ShopCatalog.jetpackWings)) _jetpackWings();
    _legs();
    _boots();

    c.save();
    c.translate(0, _bodyDy);
    _neck();
    _torso();
    switch (body) {
      case ShopCatalog.tacticalJacket:
        _jacket();
      case ShopCatalog.lightArmour:
        _lightArmour();
      case ShopCatalog.fullArmour:
        _plateArmour(glow: false);
      case ShopCatalog.glowArmour:
        _plateArmour(glow: true);
    }
    _belt();
    if (has(ShopCatalog.cape)) _capeClasps();
    if (has(ShopCatalog.medals)) _medals();
    _arms();
    if (has(ShopCatalog.shoulderGlow)) _shoulderGlow();
    c.save();
    c.translate(0, _bodyDy * 0.35);
    _head();
    if (has(ShopCatalog.helmet)) {
      _helmet();
    } else if (has(ShopCatalog.headband)) {
      _headband();
    }
    if (has(ShopCatalog.crown)) _crown();
    c.restore();
    c.restore();
    if (has(ShopCatalog.aura)) _auraFront();
  }

  // ---------------------------------------------------------------- aura
  void _auraBack() {
    final pulse = _pulse;
    final center = const Offset(50, 66);
    c.save();
    c.translate(center.dx, center.dy);
    c.scale(1.0 + 0.04 * pulse, 1.0 + 0.04 * pulse);
    c.translate(-center.dx, -center.dy);
    final r = const Rect.fromLTWH(4, 6, 92, 112);
    c.drawOval(
      r,
      Paint()
        ..shader = ui.Gradient.radial(center, 52, [
          _Pal.lime.withValues(alpha: 0.55 + 0.15 * pulse),
          _Pal.gold.withValues(alpha: 0.28),
          _Pal.gold.withValues(alpha: 0.0),
        ], const [0.0, 0.55, 1.0])
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    c.restore();
    // Ground ring.
    c.drawOval(
      const Rect.fromLTWH(18, 107, 64, 11),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = _Pal.lime.withValues(alpha: 0.5 + 0.4 * pulse)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
    );
  }

  void _auraFront() {
    // Rising sparkles (4-point stars).
    const n = 9;
    for (var i = 0; i < n; i++) {
      final ph = (t + i / n) % 1.0;
      final x = 50 + 40 * math.sin(i * 2.4 + ph * 2.2) * (0.55 + 0.45 * (i % 3) / 2);
      final y = 110 - ph * 96;
      final a = math.sin(math.pi * ph);
      final s = 1.2 + (i % 3) * 0.55;
      if (x > 29 && x < 71 && y > 12 && y < 57) continue; // keep the face clear
      _sparkle(Offset(x, y), s, i.isEven ? _Pal.lime : _Pal.goldLight, a);
    }
  }

  void _sparkle(Offset o, double s, Color col, double alpha) {
    final path = Path()
      ..moveTo(o.dx, o.dy - s * 2)
      ..quadraticBezierTo(o.dx, o.dy, o.dx + s * 2, o.dy)
      ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + s * 2)
      ..quadraticBezierTo(o.dx, o.dy, o.dx - s * 2, o.dy)
      ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - s * 2)
      ..close();
    c.drawPath(path, Paint()..color = col.withValues(alpha: alpha.clamp(0, 1)));
  }

  void _groundShadow() {
    c.drawOval(
      const Rect.fromLTWH(26, 108.5, 48, 7),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );
  }

  // ---------------------------------------------------------------- back gear
  void _cape() {
    final sway = 1.6 * _wave;
    final path = Path()
      ..moveTo(34, 58)
      ..lineTo(66, 58)
      ..cubicTo(73, 70, 78, 88, 81 + sway, 108)
      ..quadraticBezierTo(73.5 + sway * 0.6, 104.5, 65.5, 109)
      ..quadraticBezierTo(57.5, 105, 50, 109.5)
      ..quadraticBezierTo(42.5, 105, 34.5, 109)
      ..quadraticBezierTo(26.5 - sway * 0.6, 104.5, 19 - sway, 108)
      ..cubicTo(22, 88, 27, 70, 34, 58)
      ..close();
    _fs(path, _lin(const Offset(0, 58), const Offset(0, 110), [const Color(0xFF7C3AED), _Pal.purpleDeep]));
    _sideShade(path, 19, 81, a: 0.3);
    // Folds.
    for (final x in [30.0, 70.0]) {
      final f = Path()
        ..moveTo(x + (x < 50 ? 2 : -2), 66)
        ..quadraticBezierTo(x + (x < 50 ? -3 : 3), 88, x + (x < 50 ? -6 : 6) + sway * 0.5, 106);
      _strokePath(f, Colors.black.withValues(alpha: 0.25), 1.4);
    }
    // Gold edge.
    final edge = Path()
      ..moveTo(66, 58)
      ..cubicTo(73, 70, 78, 88, 81 + sway, 108)
      ..quadraticBezierTo(73.5 + sway * 0.6, 104.5, 65.5, 109)
      ..quadraticBezierTo(57.5, 105, 50, 109.5)
      ..quadraticBezierTo(42.5, 105, 34.5, 109)
      ..quadraticBezierTo(26.5 - sway * 0.6, 104.5, 19 - sway, 108)
      ..cubicTo(22, 88, 27, 70, 34, 58);
    _strokePath(edge, _Pal.gold, 1.3);
  }

  void _capeClasps() {
    for (final x in [37.0, 63.0]) {
      final o = Offset(x, 59.5);
      c.drawCircle(o, 2.1, _rad(o.translate(-0.6, -0.6), 2.4, [_Pal.goldLight, _Pal.gold, _Pal.goldDeep]));
      c.drawCircle(o, 2.1, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = _ink);
    }
  }

  void _jetpackWings() {
    final flap = 3.0 * _wave;
    // Wings (left drawn, right mirrored).
    for (final mirror in [false, true]) {
      c.save();
      if (mirror) {
        c.translate(100, 0);
        c.scale(-1, 1);
      }
      c.translate(35, 61);
      c.rotate((-flap) * math.pi / 180);
      c.translate(-35, -61);
      const blades = [
        (tip: Offset(9, 60), w: 4.6),
        (tip: Offset(3.5, 46), w: 5.0),
        (tip: Offset(8, 31), w: 5.4),
      ];
      for (final b in blades) {
        final tip = b.tip;
        final path = Path()
          ..moveTo(35, 58.5)
          ..quadraticBezierTo((35 + tip.dx) / 2, (58.5 + tip.dy) / 2 - b.w, tip.dx, tip.dy)
          ..quadraticBezierTo((35 + tip.dx) / 2 + 1, (63.5 + tip.dy) / 2 + b.w * 0.6, 35, 63.5)
          ..close();
        _fs(path, _lin(tip, const Offset(35, 61), [const Color(0xFFB8C2D1), const Color(0xFF5B6576)]));
        final edge = Path()
          ..moveTo(35, 58.5)
          ..quadraticBezierTo((35 + tip.dx) / 2, (58.5 + tip.dy) / 2 - b.w, tip.dx, tip.dy);
        _glow(edge, _Pal.red, 0.8, strength: 0.6 + 0.4 * _pulse);
      }
      // Thruster pod.
      final pod = RRect.fromRectAndRadius(const Rect.fromLTWH(17.4, 67, 6.2, 12), const Radius.circular(3.0));
      final podPath = Path()..addRRect(pod);
      _fs(podPath, _lin(const Offset(17, 0), const Offset(24, 0), [const Color(0xFF6B7587), const Color(0xFF394151)]));
      _line(const Offset(17.8, 71.6), const Offset(23.2, 71.6), _Pal.red, 1.2, cap: StrokeCap.butt);
      final nozzle = Path()
        ..moveTo(18, 79)
        ..lineTo(23, 79)
        ..lineTo(23.8, 82)
        ..lineTo(17.2, 82)
        ..close();
      _fs(nozzle, _fill(const Color(0xFF2B313D)), w: 0.8);
      // Flame (gentle flicker).
      final fl = 6.5 + 1.6 * math.sin(2 * math.pi * t * 6);
      final flame = Path()
        ..moveTo(17.6, 82)
        ..quadraticBezierTo(20.5, 82 + fl * 1.4, 23.4, 82)
        ..close();
      c.drawPath(flame, Paint()
        ..color = const Color(0xFFFF9F43).withValues(alpha: 0.85)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.8));
      final core = Path()
        ..moveTo(18.8, 82)
        ..quadraticBezierTo(20.5, 82 + fl * 0.8, 22.2, 82)
        ..close();
      c.drawPath(core, Paint()..color = const Color(0xFFFFF1A8));
      c.restore();
    }
  }

  // ---------------------------------------------------------------- legs
  void _legs() {
    final pants = heavyArmour ? _Pal.under : _Pal.pants;
    final pantsShade = heavyArmour ? const Color(0xFF2A303C) : _Pal.pantsShade;
    final path = Path()
      ..moveTo(35.2, 81)
      ..lineTo(64.8, 81)
      ..lineTo(63.6, 103.5)
      ..lineTo(51.4, 103.5)
      ..lineTo(50.6, 90.5)
      ..lineTo(49.4, 90.5)
      ..lineTo(48.6, 103.5)
      ..lineTo(36.4, 103.5)
      ..close();
    _fs(path, _lin(const Offset(0, 81), const Offset(0, 104), [pants, pantsShade]));
    _sideShade(path, 35, 65, a: 0.25);
    if (body == null || body == ShopCatalog.tacticalJacket || body == ShopCatalog.lightArmour) {
      // Cargo pockets.
      for (final x in [37.4, 57.4]) {
        final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, 89.5, 5.2, 6.2), const Radius.circular(1));
        c.drawRRect(r, _fill(Colors.black.withValues(alpha: 0.18)));
        c.drawRRect(r, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6
          ..color = Colors.black.withValues(alpha: 0.45));
        _line(Offset(x, 91.3), Offset(x + 5.2, 91.3), Colors.black.withValues(alpha: 0.45), 0.6);
      }
    }
    if (heavyArmour) {
      final glow = body == ShopCatalog.glowArmour;
      for (final x in [42.5, 57.5]) {
        final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, 95.5), width: 8.6, height: 7.4), const Radius.circular(2.6));
        final path = Path()..addRRect(r);
        _fs(path, glow
            ? _lin(Offset(x, 92), Offset(x, 99), [_Pal.dark, _Pal.darkShade])
            : _lin(Offset(x, 92), Offset(x, 99), [_Pal.plat, _Pal.platShade]));
        if (glow) {
          _glow(Path()
            ..moveTo(x - 2.6, 95.5)
            ..lineTo(x + 2.6, 95.5), _Pal.cyan, 0.7, strength: 0.6 + 0.4 * _pulse);
        } else {
          _line(Offset(x - 2.4, 94), Offset(x + 2.4, 94), Colors.white.withValues(alpha: 0.7), 0.7);
        }
      }
    }
  }

  void _boots() {
    final left = Path()
      ..moveTo(36.4, 101)
      ..lineTo(48.8, 101)
      ..lineTo(49.4, 111.6)
      ..lineTo(35.4, 111.6)
      ..quadraticBezierTo(31.6, 111.6, 32.4, 108.8)
      ..quadraticBezierTo(33.4, 106, 36.4, 105.4)
      ..close();
    for (final path in [left, _mirror(left)]) {
      _fs(path, _lin(const Offset(0, 101), const Offset(0, 112), [_Pal.boot, _Pal.bootShade]));
    }
    // Soles.
    for (final r in [const Rect.fromLTWH(32.6, 110.2, 17, 2), const Rect.fromLTWH(50.4, 110.2, 17, 2)]) {
      final rr = RRect.fromRectAndRadius(r, const Radius.circular(1));
      c.drawRRect(rr, _fill(_Pal.sole));
    }
    // Tier-coloured strap = your level, even with no gear.
    for (final x in [36.6, 51.4]) {
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, 103, 12, 2.2), const Radius.circular(0.8));
      c.drawRRect(r, _fill(tier.bright));
      c.drawRRect(r, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5
        ..color = _ink);
    }
  }

  // ---------------------------------------------------------------- torso
  Path _torsoPath([double w = 0]) => Path()
    ..moveTo(36 - w, 57.4 - w * 0.3)
    ..quadraticBezierTo(50, 55.4 - w * 0.3, 64 + w, 57.4 - w * 0.3)
    ..quadraticBezierTo(69.6 + w, 58.4, 69.6 + w, 64)
    ..lineTo(65.4 + w * 0.6, 84)
    ..lineTo(34.6 - w * 0.6, 84)
    ..lineTo(30.4 - w, 64)
    ..quadraticBezierTo(30.4 - w, 58.4, 36 - w, 57.4 - w * 0.3)
    ..close();

  void _neck() {
    final r = RRect.fromRectAndRadius(const Rect.fromLTWH(44.8, 48, 10.4, 12), const Radius.circular(3));
    final path = Path()..addRRect(r);
    _fs(path, _fill(_Pal.skinShade));
    c.drawRect(const Rect.fromLTWH(44.8, 49, 10.4, 3.5), _fill(Colors.black.withValues(alpha: 0.18)));
  }

  void _torso() {
    final path = _torsoPath();
    _fs(path, _lin(const Offset(0, 56), const Offset(0, 84), [_Pal.shirt, _Pal.shirtShade]));
    _sideShade(path, 30, 70);
    // Collar trim in tier colour.
    final collar = Path()
      ..moveTo(43.6, 57)
      ..quadraticBezierTo(50, 62.4, 56.4, 57);
    _strokePath(collar, tier.bright, 1.5);
    // OPrep chevrons on the chest.
    final ch1 = Path()
      ..moveTo(45, 70.5)
      ..lineTo(50, 66)
      ..lineTo(55, 70.5);
    final ch2 = Path()
      ..moveTo(46.4, 74.5)
      ..lineTo(50, 71.3)
      ..lineTo(53.6, 74.5);
    _strokePath(ch1, _Pal.lime, 2.1);
    _strokePath(ch2, _Pal.lime.withValues(alpha: 0.6), 1.7);
  }

  void _belt() {
    final r = RRect.fromRectAndRadius(const Rect.fromLTWH(34.2, 80.6, 31.6, 4.6), const Radius.circular(1.2));
    final path = Path()..addRRect(r);
    _fs(path, _fill(heavyArmour ? const Color(0xFF2B3240) : const Color(0xFF1E232D)), w: 0.9);
    final buckle = RRect.fromRectAndRadius(const Rect.fromLTWH(46.2, 80, 7.6, 5.8), const Radius.circular(1.4));
    final bp = Path()..addRRect(buckle);
    _fs(bp, _lin(const Offset(0, 80), const Offset(0, 86), [Color.lerp(tier.bright, Colors.white, 0.35)!, tier.colorDark]), w: 0.8);
    c.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(48.2, 81.8, 3.6, 2.2), const Radius.circular(0.6)),
      _fill(tier.colorDark.withValues(alpha: 0.8)),
    );
  }

  // ---------------------------------------------------------------- body gear
  void _jacket() {
    final path = _torsoPath(1.0);
    _fs(path, _lin(const Offset(0, 56), const Offset(0, 84), [_Pal.olive, _Pal.oliveShade]));
    _sideShade(path, 29, 71);
    // Open V showing the tee + chevron.
    final v = Path()
      ..moveTo(44.2, 57)
      ..lineTo(50, 69.5)
      ..lineTo(55.8, 57)
      ..close();
    c.drawPath(v, _fill(_Pal.shirt));
    _strokePath(Path()
      ..moveTo(46.6, 65)
      ..lineTo(50, 62)
      ..lineTo(53.4, 65), _Pal.lime, 1.6);
    // Collar flaps.
    for (final m in [false, true]) {
      var flap = Path()
        ..moveTo(43.2, 56.4)
        ..lineTo(50, 69.8)
        ..lineTo(41.6, 62.8)
        ..lineTo(39.6, 57.6)
        ..close();
      if (m) flap = _mirror(flap);
      _fs(flap, _fill(const Color(0xFF66784C)), w: 0.9);
    }
    // Zip.
    _line(const Offset(50, 69.8), const Offset(50, 83.6), Colors.black.withValues(alpha: 0.5), 0.9);
    // Chest pockets.
    for (final x in [37.0, 55.4]) {
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, 70.2, 7.6, 7.2), const Radius.circular(1.2));
      final p = Path()..addRRect(r);
      _fs(p, _fill(const Color(0xFF4A5836)), w: 0.8);
      _line(Offset(x, 72.4), Offset(x + 7.6, 72.4), _ink.withValues(alpha: 0.8), 0.7);
      c.drawCircle(Offset(x + 3.8, 71.4), 0.6, _fill(tier.bright));
    }
  }

  void _lightArmour() {
    final plate = Path()
      ..moveTo(35, 59.6)
      ..lineTo(43.4, 57.6)
      ..quadraticBezierTo(50, 63.4, 56.6, 57.6)
      ..lineTo(65, 59.6)
      ..lineTo(67.2, 64.4)
      ..lineTo(64.6, 82.6)
      ..lineTo(35.4, 82.6)
      ..lineTo(32.8, 64.4)
      ..close();
    _fs(plate, _lin(const Offset(0, 58), const Offset(0, 83), [const Color(0xFF8792A5), const Color(0xFF4C5466)]));
    _sideShade(plate, 33, 67, a: 0.25);
    // Gold stripes.
    for (final x in [40.6, 59.4]) {
      final s = Path()
        ..moveTo(x, 60.6)
        ..lineTo(x, 82);
      _strokePath(s, _Pal.goldDeep, 3.0);
      _strokePath(s, _Pal.gold, 2.0);
      _strokePath(Path()
        ..moveTo(x - 0.4, 61)
        ..lineTo(x - 0.4, 81.6), _Pal.goldLight.withValues(alpha: 0.8), 0.5);
    }
    // Gold chevron emblem.
    final em = Path()
      ..moveTo(45.2, 72)
      ..lineTo(50, 67.4)
      ..lineTo(54.8, 72)
      ..lineTo(54.8, 74.6)
      ..lineTo(50, 70.2)
      ..lineTo(45.2, 74.6)
      ..close();
    _fs(em, _lin(const Offset(0, 67), const Offset(0, 75), [_Pal.goldLight, _Pal.goldDeep]), w: 0.6);
    // Top highlight.
    _strokePath(Path()
      ..moveTo(36.4, 61.2)
      ..lineTo(43, 59.6), Colors.white.withValues(alpha: 0.45), 0.8);
    _strokePath(Path()
      ..moveTo(57, 59.6)
      ..lineTo(63.6, 61.2), Colors.white.withValues(alpha: 0.45), 0.8);
    // Rivets.
    for (final o in const [Offset(36.6, 79.6), Offset(63.4, 79.6), Offset(36, 66), Offset(64, 66)]) {
      c.drawCircle(o, 0.7, _fill(_Pal.goldLight));
    }
  }

  void _plateArmour({required bool glow}) {
    final hi = glow ? _Pal.dark : _Pal.plat;
    final lo = glow ? _Pal.darkShade : _Pal.platShade;
    final line = glow ? _Pal.cyan : tier.bright;
    final strength = 0.6 + 0.4 * _pulse;
    // Chest plate.
    final chest = Path()
      ..moveTo(34.4, 59)
      ..lineTo(43, 57)
      ..quadraticBezierTo(50, 62.6, 57, 57)
      ..lineTo(65.6, 59)
      ..quadraticBezierTo(69.2, 61, 68.4, 66)
      ..lineTo(65.8, 73.4)
      ..lineTo(34.2, 73.4)
      ..lineTo(31.6, 66)
      ..quadraticBezierTo(30.8, 61, 34.4, 59)
      ..close();
    _fs(chest, _lin(const Offset(0, 57), const Offset(0, 74), [hi, lo]));
    _sideShade(chest, 31, 69, a: glow ? 0.15 : 0.22);
    // Pectoral division + ridge.
    final pec = Path()
      ..moveTo(35.6, 70.4)
      ..quadraticBezierTo(43, 73.6, 50, 69.2)
      ..quadraticBezierTo(57, 73.6, 64.4, 70.4);
    final ridge = Path()
      ..moveTo(50, 62.2)
      ..lineTo(50, 69.2);
    if (glow) {
      _glow(pec, line, 0.8, strength: strength);
      _glow(ridge, line, 0.8, strength: strength);
    } else {
      _strokePath(pec, _Pal.steelDark.withValues(alpha: 0.8), 0.9);
      _strokePath(ridge, _Pal.steelDark.withValues(alpha: 0.6), 0.9);
      _strokePath(Path()
        ..moveTo(36, 61.4)
        ..quadraticBezierTo(40, 59.6, 43.4, 59.4), Colors.white, 1.0);
    }
    // Abdomen bands.
    for (var i = 0; i < 3; i++) {
      final y = 73.4 + i * 2.6;
      final inset = 1.2 + i * 0.7;
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(34.2 + inset, y, 31.6 - inset * 2, 2.8), const Radius.circular(1.1));
      final p = Path()..addRRect(r);
      _fs(p, _lin(Offset(0, y), Offset(0, y + 2.8), [hi, lo]), w: 0.8);
    }
    // Core.
    final core = Path()
      ..moveTo(50, 63.6)
      ..lineTo(53, 66.6)
      ..lineTo(50, 69.6)
      ..lineTo(47, 66.6)
      ..close();
    if (glow) {
      _softGlow(const Offset(50, 66.6), 4.5, _Pal.cyan, 0.5 * strength + 0.2);
      c.drawPath(core, _rad(const Offset(49.4, 65.8), 4, [Colors.white, _Pal.cyan, const Color(0xFF1D7FBF)]));
      _outline(core, w: 0.7);
    } else {
      _fs(core, _lin(const Offset(0, 63.6), const Offset(0, 69.6), [Color.lerp(line, Colors.white, 0.5)!, tier.colorDark]), w: 0.7);
    }
    // Gorget (collar ring).
    final gorget = Path()
      ..moveTo(43.2, 56.6)
      ..quadraticBezierTo(50, 62.6, 56.8, 56.6);
    _strokePath(gorget, _ink, 2.8);
    _strokePath(gorget, glow ? const Color(0xFF2B3A52) : const Color(0xFFCBD4DF), 1.8);
  }

  // ---------------------------------------------------------------- arms
  void _arms() {
    final b = body;
    Color upper = _Pal.shirt;
    Color fore = _Pal.skin;
    Color? bracer;
    Color? bracerShade;
    Color? bracerGlow;
    if (b == ShopCatalog.tacticalJacket) {
      upper = _Pal.olive;
      fore = _Pal.olive;
    } else if (b == ShopCatalog.lightArmour) {
      bracer = _Pal.gold;
      bracerShade = _Pal.goldDeep;
    } else if (b == ShopCatalog.fullArmour) {
      upper = _Pal.under;
      fore = _Pal.under;
      bracer = _Pal.plat;
      bracerShade = _Pal.platShade;
    } else if (b == ShopCatalog.glowArmour) {
      upper = const Color(0xFF253047);
      fore = const Color(0xFF253047);
      bracer = _Pal.dark;
      bracerShade = _Pal.darkShade;
      bracerGlow = _Pal.cyan;
    }
    for (final right in [false, true]) {
      final sx = right ? -1.0 : 1.0;
      Offset m(double x, double y) => Offset(right ? 100 - x : x, y);
      final shoulder = m(33.4, 61);
      final elbow = m(30.2, 72.4);
      final wrist = m(28.4, 81.2);
      // Whole arm as one smooth stroke (no doll-like joint line).
      final armCol = fore == _Pal.skin ? _Pal.skin : upper;
      final arm = Path()
        ..moveTo(shoulder.dx, shoulder.dy)
        ..lineTo(elbow.dx, elbow.dy)
        ..lineTo(wrist.dx, wrist.dy);
      _strokePath(arm, _ink, 7.8 + _ow * 2);
      _strokePath(arm, armCol, 7.8);
      if (fore != upper && fore != _Pal.skin) {
        _strokePath(Path()
          ..moveTo(elbow.dx, elbow.dy)
          ..lineTo(wrist.dx, wrist.dy), fore, 7.8);
      }
      final shadeCol = fore == _Pal.skin ? _Pal.skinShade.withValues(alpha: 0.55) : Colors.black.withValues(alpha: 0.18);
      _strokePath(arm.shift(const Offset(1.9, 0.2)), shadeCol, 2.2);
      // Short sleeve over upper arm.
      if (fore == _Pal.skin) {
        final sleeve = Path()
          ..moveTo(m(29.2, 60).dx, 60)
          ..quadraticBezierTo(m(33.6, 56.6).dx, 56.6, m(38.2, 60.6).dx, 60.6)
          ..lineTo(m(35.4, 69).dx, 69)
          ..lineTo(m(27.2, 67.6).dx, 67.6)
          ..close();
        _fs(sleeve, _lin(const Offset(0, 57), const Offset(0, 69), [upper, Color.lerp(upper, Colors.black, 0.25)!]));
        _line(m(27.6, 66.8), m(35.2, 68.2), tier.bright.withValues(alpha: 0.9), 0.9);
      } else if (b == ShopCatalog.tacticalJacket) {
        // Shoulder patch + cuff.
        final patch = RRect.fromRectAndRadius(Rect.fromCenter(center: m(31.6, 64.6), width: 3.6, height: 3.2), const Radius.circular(0.8));
        c.drawRRect(patch, _fill(_Pal.lime));
        _line(m(26.0, 79.6), m(31.0, 80.6), const Color(0xFF2E3722), 2.4, cap: StrokeCap.butt);
      }
      // Bracer / vambrace.
      if (bracer != null) {
        final heavy = b == ShopCatalog.fullArmour || b == ShopCatalog.glowArmour;
        final a = heavy ? m(29.9, 73.6) : m(28.9, 77.6);
        final z = m(28.5, 81.0);
        _limb(a, z, heavy ? 8.2 : 7.6, bracer, shade: bracerShade?.withValues(alpha: 0.6));
        if (bracerGlow != null) {
          _glow(Path()
            ..moveTo(a.dx, a.dy + 0.8)
            ..lineTo(z.dx, z.dy - 0.6), bracerGlow, 0.7, strength: 0.6 + 0.4 * _pulse);
        } else if (heavy) {
          _line(Offset(a.dx + sx * 1.6, a.dy + 0.6), Offset(z.dx + sx * 1.4, z.dy - 0.8), Colors.white.withValues(alpha: 0.7), 0.7);
        }
      }
      // Pauldron for heavy armour.
      if (b == ShopCatalog.fullArmour || b == ShopCatalog.glowArmour) {
        final glow = b == ShopCatalog.glowArmour;
        final pa = Path()
          ..moveTo(m(26.6, 65.6).dx, 65.6)
          ..quadraticBezierTo(m(25.6, 57).dx, 57, m(34.4, 56.2).dx, 56.2)
          ..quadraticBezierTo(m(40, 56.8).dx, 56.8, m(39.6, 60.6).dx, 60.6)
          ..quadraticBezierTo(m(33, 61).dx, 61, m(26.6, 65.6).dx, 65.6)
          ..close();
        _fs(pa, glow
            ? _lin(const Offset(0, 56), const Offset(0, 66), [const Color(0xFF2B3A52), _Pal.darkShade])
            : _lin(const Offset(0, 56), const Offset(0, 66), [_Pal.plat, _Pal.platShade]));
        final rim = Path()
          ..moveTo(m(27.4, 63.6).dx, 63.6)
          ..quadraticBezierTo(m(32.6, 59.8).dx, 59.8, m(38.6, 59.6).dx, 59.6);
        if (glow) {
          _glow(rim, _Pal.cyan, 0.7, strength: 0.6 + 0.4 * _pulse);
        } else {
          _strokePath(rim, tier.bright, 0.9);
        }
      }
      // Weapon sits under the holding hand.
      if (!right && weapon != null) _blaster(weapon!);
      _hand(m(27.8, 84.4), right: right);
      if (right && has(ShopCatalog.shield)) _shield();
    }
  }

  void _hand(Offset o, {required bool right}) {
    final gloves = has(ShopCatalog.gloves);
    final holding = !right && weapon != null;
    final base = gloves ? const Color(0xFF232A36) : _Pal.skin;
    final shade = gloves ? const Color(0xFF151A22) : _Pal.skinShade;
    final path = Path()..addOval(Rect.fromCenter(center: o, width: 9.2, height: 8.6));
    _fs(path, _rad(o.translate(-1.4, -1.6), 6, [Color.lerp(base, Colors.white, gloves ? 0.12 : 0.2)!, base, shade]));
    // Thumb.
    final tx = right ? o.dx - 3.4 : o.dx + 3.4;
    final thumb = Path()..addOval(Rect.fromCenter(center: Offset(tx, o.dy - 1.2), width: 3.4, height: 4.2));
    _fs(thumb, _fill(base), w: 0.8);
    // Finger creases (a closed, friendly fist).
    for (var i = 0; i < 3; i++) {
      final y = o.dy - 1.6 + i * 1.6;
      final x0 = right ? o.dx + 0.4 : o.dx - 3.4;
      _line(Offset(x0, y), Offset(x0 + 3.0, y), shade.withValues(alpha: 0.9), 0.6);
    }
    if (gloves) {
      // Knuckle pad + cuff.
      final pad = Path()
        ..moveTo(o.dx - 3.2, o.dy - 2.6)
        ..quadraticBezierTo(o.dx, o.dy - 4.2, o.dx + 3.2, o.dy - 2.6);
      _strokePath(pad, _Pal.lime, 1.3);
      final cuff = RRect.fromRectAndRadius(Rect.fromCenter(center: o.translate(right ? -0.3 : 0.3, -4.4), width: 8.2, height: 2.4), const Radius.circular(1));
      final cp = Path()..addRRect(cuff);
      _fs(cp, _fill(const Color(0xFF111620)), w: 0.6);
    }
    if (holding) {
      // Small highlight to show the grip is held.
      c.drawCircle(o.translate(-1.6, -1.8), 0.9, _fill(Colors.white.withValues(alpha: 0.25)));
    }
  }

  // ---------------------------------------------------------------- weapon
  /// A chunky, toy-like cartoon blaster held at rest: muzzle angled down to the
  /// ground beside the warrior — never pointed at anyone.
  void _blaster(String kind) {
    c.save();
    c.translate(27.8, 84.4);
    c.rotate(142 * math.pi / 180);
    late Color body, bodyShade, barrel, tip, cell, stripe;
    switch (kind) {
      case ShopCatalog.goldBlaster:
        body = _Pal.gold;
        bodyShade = _Pal.goldDeep;
        barrel = const Color(0xFF3A4150);
        tip = _Pal.lime;
        cell = _Pal.lime;
        stripe = const Color(0xFF2E3442);
      case ShopCatalog.crystalBlaster:
        body = const Color(0xFF9AD2FF);
        bodyShade = const Color(0xFF6D4FD8);
        barrel = const Color(0xFFDDEBFF);
        tip = _Pal.cyan;
        cell = const Color(0xFFE9D5FF);
        stripe = Colors.white;
      default:
        body = const Color(0xFF2FD0BC);
        bodyShade = const Color(0xFF14897A);
        barrel = const Color(0xFF1C9E8E);
        tip = const Color(0xFFFF8A3D); // orange toy tip
        cell = const Color(0xFFFFD447);
        stripe = const Color(0xFFFFD447);
    }
    final glowy = kind != ShopCatalog.toyBlaster;
    // Tank / energy cell on top.
    if (glowy) _softGlow(const Offset(4, 12.6), 5, cell, 0.35 + 0.25 * _pulse);
    final neck = RRect.fromRectAndRadius(const Rect.fromLTWH(2.2, 9.2, 3.6, 2.4), const Radius.circular(0.8));
    _fs(Path()..addRRect(neck), _fill(bodyShade), w: 0.7);
    final tank = RRect.fromRectAndRadius(const Rect.fromLTWH(-1.8, 10.6, 11.6, 5.6), const Radius.circular(2.8));
    _fs(Path()..addRRect(tank), _lin(const Offset(0, 16.2), const Offset(0, 10.6), [Color.lerp(cell, Colors.white, 0.5)!, cell, Color.lerp(cell, Colors.black, 0.15)!]), w: 0.9);
    _line(const Offset(0.4, 14.6), const Offset(7.4, 14.6), Colors.white.withValues(alpha: 0.75), 0.8);
    // Stock.
    final stock = RRect.fromRectAndRadius(const Rect.fromLTWH(-11.4, 3.0, 6.4, 6.8), const Radius.circular(2.8));
    _fs(Path()..addRRect(stock), _lin(const Offset(0, 9.8), const Offset(0, 3), [Color.lerp(bodyShade, Colors.white, 0.15)!, bodyShade]), w: 0.9);
    // Barrel with rings.
    final barrelR = RRect.fromRectAndRadius(const Rect.fromLTWH(12, 3.4, 9.6, 5.6), const Radius.circular(2.6));
    _fs(Path()..addRRect(barrelR), _lin(const Offset(0, 9), const Offset(0, 3.4), [Color.lerp(barrel, Colors.white, 0.3)!, barrel]), w: 0.9);
    for (final x in [14.8, 17.6]) {
      _line(Offset(x, 3.8), Offset(x, 8.6), Colors.black.withValues(alpha: 0.28), 0.9);
    }
    // Big rounded muzzle (orange on the toy).
    if (glowy) _softGlow(const Offset(23.4, 6.2), 4, tip, 0.5 + 0.3 * _pulse);
    final muzzle = RRect.fromRectAndRadius(const Rect.fromLTWH(20.6, 2.0, 5.4, 8.4), const Radius.circular(2.7));
    _fs(Path()..addRRect(muzzle), _lin(const Offset(0, 10.4), const Offset(0, 2), [Color.lerp(tip, Colors.white, 0.4)!, tip]), w: 0.9);
    c.drawOval(Rect.fromCenter(center: const Offset(25.0, 6.2), width: 1.6, height: 4.0), _fill(Color.lerp(tip, Colors.black, 0.35)!));
    // Body.
    final bodyR = RRect.fromRectAndRadius(const Rect.fromLTWH(-7.4, 1.4, 20.6, 9.6), const Radius.circular(4.4));
    _fs(Path()..addRRect(bodyR), _lin(const Offset(0, 11), const Offset(0, 1.4), [Color.lerp(body, Colors.white, 0.3)!, body, bodyShade], const [0, 0.45, 1]));
    if (kind == ShopCatalog.crystalBlaster) {
      final f = Path()
        ..moveTo(-4, 10.6)
        ..lineTo(0.6, 1.8)
        ..moveTo(4.4, 10.6)
        ..lineTo(8.8, 1.8);
      _strokePath(f, Colors.white.withValues(alpha: 0.55), 0.6);
      final gem = Path()
        ..moveTo(4.6, 3.4)
        ..lineTo(7.2, 6.2)
        ..lineTo(4.6, 9.0)
        ..lineTo(2.0, 6.2)
        ..close();
      _softGlow(const Offset(4.6, 6.2), 3, _Pal.cyan, 0.6 * _pulse + 0.25);
      c.drawPath(gem, _fill(Colors.white));
    } else {
      _line(const Offset(3.6, 1.9), const Offset(3.6, 10.5), stripe, 2.0, cap: StrokeCap.butt);
      c.drawCircle(const Offset(8.8, 6.2), 1.4, _fill(stripe));
      c.drawCircle(const Offset(8.8, 6.2), 1.4, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5
        ..color = _ink);
    }
    // Shine.
    _line(const Offset(-4.6, 9.4), const Offset(10.4, 9.4), Colors.white.withValues(alpha: 0.55), 0.9);
    // Trigger guard + grip (the hand covers the grip).
    final guard = Path()
      ..moveTo(3.4, 1.6)
      ..quadraticBezierTo(6.0, -2.4, 8.4, 1.6);
    _strokePath(guard, _ink, 1.8);
    _strokePath(guard, bodyShade, 0.9);
    final grip = RRect.fromRectAndRadius(const Rect.fromLTWH(-3.0, -4.6, 6.0, 7.6), const Radius.circular(2.2));
    _fs(Path()..addRRect(grip), _fill(bodyShade), w: 0.9);
    c.restore();
  }

  void _shield() {
    final pulse = _pulse;
    final outer = Path()
      ..moveTo(76.5, 71.6)
      ..lineTo(86, 75.4)
      ..quadraticBezierTo(86.6, 90, 76.5, 102.6)
      ..quadraticBezierTo(66.4, 90, 67, 75.4)
      ..close();
    _softGlow(const Offset(76.5, 87), 11, _Pal.cyan, 0.18 + 0.14 * pulse);
    _fs(outer, _lin(const Offset(67, 0), const Offset(86, 0), [const Color(0xFF4A5A75), const Color(0xFF1F2A3D)]));
    final inner = Path()
      ..moveTo(76.5, 75)
      ..lineTo(83.2, 77.6)
      ..quadraticBezierTo(83.6, 89, 76.5, 98.6)
      ..quadraticBezierTo(69.4, 89, 69.8, 77.6)
      ..close();
    c.drawPath(inner, _lin(const Offset(0, 75), const Offset(0, 99), [
      const Color(0xFF7FE9FF).withValues(alpha: 0.95),
      const Color(0xFF2A8BD8).withValues(alpha: 0.95),
    ]));
    // Hex energy pattern.
    c.save();
    c.clipPath(inner);
    final hexPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.45
      ..color = Colors.white.withValues(alpha: 0.35 + 0.2 * pulse);
    for (var row = 0; row < 7; row++) {
      for (var col = 0; col < 4; col++) {
        final cx = 70.0 + col * 4.2 + (row.isOdd ? 2.1 : 0);
        final cy = 76.0 + row * 3.6;
        final hex = Path();
        for (var k = 0; k < 6; k++) {
          final a = math.pi / 6 + k * math.pi / 3;
          final pt = Offset(cx + 2.1 * math.cos(a), cy + 2.1 * math.sin(a));
          k == 0 ? hex.moveTo(pt.dx, pt.dy) : hex.lineTo(pt.dx, pt.dy);
        }
        hex.close();
        c.drawPath(hex, hexPaint);
      }
    }
    c.restore();
    _outline(inner, w: 0.7);
    // Lime chevron emblem.
    _strokePath(Path()
      ..moveTo(73.4, 88.6)
      ..lineTo(76.5, 85.4)
      ..lineTo(79.6, 88.6), _ink, 2.6);
    _strokePath(Path()
      ..moveTo(73.4, 88.6)
      ..lineTo(76.5, 85.4)
      ..lineTo(79.6, 88.6), _Pal.lime, 1.6);
    // Rim highlight.
    _strokePath(Path()
      ..moveTo(68, 76)
      ..lineTo(76.5, 72.6), Colors.white.withValues(alpha: 0.5), 0.7);
  }

  void _shoulderGlow() {
    final pulse = _pulse;
    for (final right in [false, true]) {
      final o = Offset(right ? 67.2 : 32.8, 60);
      _softGlow(o, 7.5, _Pal.purpleLight, 0.35 + 0.35 * pulse);
      var pa = Path()
        ..moveTo(25.4, 66.4)
        ..quadraticBezierTo(23.6, 56.4, 33.4, 54.8)
        ..quadraticBezierTo(40.6, 55, 40.8, 59.6)
        ..quadraticBezierTo(32.6, 60, 25.4, 66.4)
        ..close();
      if (right) pa = _mirror(pa);
      _fs(pa, _lin(Offset(o.dx, 54), Offset(o.dx, 66), [_Pal.purpleLight, _Pal.purple, _Pal.purpleDeep], const [0, 0.4, 1]));
      var rim = Path()
        ..moveTo(26.4, 64.2)
        ..quadraticBezierTo(31.6, 59.2, 39.6, 58.8);
      if (right) rim = _mirror(rim);
      _strokePath(rim, _Pal.gold, 1.0);
      var spike = Path()
        ..moveTo(29.4, 57.6)
        ..lineTo(27.2, 53.4)
        ..lineTo(32.4, 55.8)
        ..close();
      if (right) spike = _mirror(spike);
      _fs(spike, _lin(const Offset(0, 53), const Offset(0, 58), [_Pal.goldLight, _Pal.goldDeep]), w: 0.6);
      c.drawCircle(Offset(right ? 66.4 : 33.6, 58.2), 1.1, _fill(Colors.white.withValues(alpha: 0.85)));
    }
  }

  void _medals() {
    final n = p.medals.clamp(1, LevelSystem.maxMedals);
    const ribbons = [
      [Color(0xFFC9F24D), Color(0xFF1C2410)],
      [Color(0xFFFF6B6B), Color(0xFFF5F5F5)],
      [Color(0xFF6CB6FF), Color(0xFFF5C542)],
      [Color(0xFFB394FF), Color(0xFFF5F5F5)],
      [Color(0xFFFF9F43), Color(0xFF1E3A8A)],
    ];
    const gap = 4.1;
    final startX = math.max(52.4, 59.6 - (n - 1) * gap / 2);
    for (var i = 0; i < n; i++) {
      final x = startX + i * gap;
      final rib = Rect.fromLTWH(x - 1.7, 60.6, 3.4, 4.4);
      c.drawRect(rib, _fill(ribbons[i][0]));
      c.drawRect(Rect.fromLTWH(x - 0.55, 60.6, 1.1, 4.4), _fill(ribbons[i][1]));
      c.drawRect(rib, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.4
        ..color = _ink);
      final o = Offset(x, 67.0);
      c.drawCircle(o, 2.3, _rad(o.translate(-0.7, -0.7), 2.9, [_Pal.goldLight, _Pal.gold, _Pal.goldDeep]));
      c.drawCircle(o, 2.3, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5
        ..color = _ink);
      _star(o, 1.3, _Pal.goldDeep);
    }
  }

  void _star(Offset o, double r, Color col) {
    final path = Path();
    for (var k = 0; k < 10; k++) {
      final rr = k.isEven ? r : r * 0.45;
      final a = -math.pi / 2 + k * math.pi / 5;
      final pt = Offset(o.dx + rr * math.cos(a), o.dy + rr * math.sin(a));
      k == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    c.drawPath(path, _fill(col));
  }

  // ---------------------------------------------------------------- head
  void _head() {
    final helmet = has(ShopCatalog.helmet);
    // Ears.
    for (final right in [false, true]) {
      final o = Offset(right ? 68.4 : 31.6, 38.4);
      final ear = Path()..addOval(Rect.fromCenter(center: o, width: 6.6, height: 9));
      _fs(ear, _fill(_Pal.skin));
      final inner = Path()
        ..moveTo(o.dx + (right ? -0.6 : 0.6), o.dy - 2.2)
        ..quadraticBezierTo(o.dx + (right ? 1.4 : -1.4), o.dy, o.dx + (right ? -0.4 : 0.4), o.dy + 2.2);
      _strokePath(inner, _Pal.skinShade, 0.9);
    }
    // Face.
    final face = Path()
      ..moveTo(50, 16.2)
      ..cubicTo(61.6, 16.2, 68.8, 24, 68.8, 35.6)
      ..cubicTo(68.8, 46.4, 61, 54.6, 50, 54.6)
      ..cubicTo(39, 54.6, 31.2, 46.4, 31.2, 35.6)
      ..cubicTo(31.2, 24, 38.4, 16.2, 50, 16.2)
      ..close();
    _fs(face, _rad(const Offset(44, 29), 30, [_Pal.skinLight, _Pal.skin, _Pal.skinShade], const [0, 0.55, 1]));
    if (!helmet) _hair();
    _face();
  }

  void _hair() {
    final hair = Path()
      ..moveTo(30.6, 41.4)
      ..cubicTo(28.2, 30.4, 30.4, 20.6, 37, 15.6)
      ..lineTo(38.2, 9.6)
      ..lineTo(43.8, 13)
      ..lineTo(49, 7.4)
      ..lineTo(53.6, 12.4)
      ..lineTo(60.2, 9.4)
      ..lineTo(61.6, 15.2)
      ..cubicTo(67.6, 18.6, 71, 26.2, 69.6, 41.4)
      ..lineTo(67.6, 41.4)
      ..cubicTo(67.4, 35.4, 66, 31.2, 63.4, 28.6)
      ..lineTo(61, 31.6)
      ..lineTo(58.4, 25.6)
      ..lineTo(54.6, 30.6)
      ..lineTo(50.6, 24.6)
      ..lineTo(46.6, 29.6)
      ..lineTo(42.6, 25.2)
      ..lineTo(39.2, 31)
      ..cubicTo(35.6, 32, 33.2, 36, 32.6, 41.4)
      ..close();
    _fs(hair, _lin(const Offset(0, 8), const Offset(0, 40), [_Pal.hairHi, _Pal.hair]));
    // Shine.
    _strokePath(Path()
      ..moveTo(36.6, 21.6)
      ..quadraticBezierTo(41, 16.4, 47.4, 15.6), _Pal.hairHi.withValues(alpha: 0.9), 1.4);
    _strokePath(Path()
      ..moveTo(55.4, 15.8)
      ..quadraticBezierTo(59.6, 16.6, 62.4, 19.4), _Pal.hairHi.withValues(alpha: 0.6), 1.0);
  }

  void _face() {
    // Eyebrows (determined).
    final brow = Path()
      ..moveTo(36.4, 33.0)
      ..quadraticBezierTo(41, 30.4, 46.4, 33.2)
      ..lineTo(46.2, 34.9)
      ..quadraticBezierTo(41.2, 32.6, 36.8, 34.6)
      ..close();
    c.drawPath(brow, _fill(_Pal.hair));
    c.drawPath(_mirror(brow), _fill(_Pal.hair));
    // Eyes.
    for (final right in [false, true]) {
      final cx = right ? 57.6 : 42.4;
      const cy = 39.8;
      if (_blink) {
        _strokePath(Path()
          ..moveTo(cx - 4, cy + 0.4)
          ..quadraticBezierTo(cx, cy + 2.6, cx + 4, cy + 0.4), _ink, 1.4);
        continue;
      }
      final white = Path()..addOval(Rect.fromCenter(center: Offset(cx, cy), width: 8.4, height: 9.6));
      c.drawPath(white, _fill(Colors.white));
      _outline(white, w: 0.8);
      final ix = cx;
      final iy = cy + 0.7;
      c.drawCircle(Offset(ix, iy), 3.1, _rad(Offset(ix, iy - 1), 3.4, [const Color(0xFF6B4226), const Color(0xFF2E1B10)]));
      c.drawCircle(Offset(ix, iy), 1.5, _fill(const Color(0xFF0B0706)));
      c.drawCircle(Offset(ix + 1.0, iy - 1.3), 1.05, _fill(Colors.white));
      c.drawCircle(Offset(ix - 1.0, iy + 1.2), 0.45, _fill(Colors.white.withValues(alpha: 0.8)));
      // Upper lid.
      _strokePath(Path()
        ..moveTo(cx - 4.4, cy - 0.6)
        ..quadraticBezierTo(cx, cy - 6.4, cx + 4.4, cy - 0.6), _ink, 1.6);
    }
    // Blush.
    for (final x in [37.4, 62.6]) {
      c.drawOval(Rect.fromCenter(center: Offset(x, 46.2), width: 5.2, height: 2.6),
          Paint()
            ..color = const Color(0xFFE86E55).withValues(alpha: 0.32)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.6));
    }
    // Nose.
    _strokePath(Path()
      ..moveTo(49.2, 43.6)
      ..quadraticBezierTo(50.2, 44.9, 51.5, 44.0), _Pal.skinShade, 1.0);
    // Confident smile.
    final mouth = Path()
      ..moveTo(45.4, 47.6)
      ..quadraticBezierTo(50, 52.8, 54.8, 47.4)
      ..quadraticBezierTo(50, 49.2, 45.4, 47.6)
      ..close();
    c.drawPath(mouth, _fill(const Color(0xFF5E2318)));
    c.save();
    c.clipPath(mouth);
    c.drawRect(const Rect.fromLTWH(44, 47, 12, 1.9), _fill(Colors.white));
    c.drawOval(Rect.fromCenter(center: const Offset(50.6, 51), width: 4.6, height: 2.6), _fill(const Color(0xFFD9645A)));
    c.restore();
    _outline(mouth, w: 0.6);
  }

  // ---------------------------------------------------------------- head gear
  void _headband() {
    final flutter = 1.2 * math.sin(2 * math.pi * t * 2);
    // Tails (behind band knot).
    for (final (i, end) in [(0, const Offset(79.6, 34.6)), (1, const Offset(78.2, 40.6))]) {
      final e = end.translate(flutter * (i == 0 ? 1 : -0.6), flutter * 0.6);
      final tail = Path()
        ..moveTo(68.4, 28.6)
        ..quadraticBezierTo(74, 29 + i * 3.0, e.dx, e.dy - 1.2)
        ..lineTo(e.dx - 0.4, e.dy + 1.2)
        ..quadraticBezierTo(73, 32 + i * 3.0, 68.4, 31.6)
        ..close();
      _fs(tail, _lin(const Offset(68, 0), Offset(e.dx, 0), [_Pal.lime, _Pal.limeDeep]), w: 0.8);
    }
    final band = Path()
      ..moveTo(30.6, 27.6)
      ..quadraticBezierTo(50, 18.6, 69.6, 27.6)
      ..lineTo(69.4, 32.2)
      ..quadraticBezierTo(50, 23.6, 30.8, 32.2)
      ..close();
    _fs(band, _lin(const Offset(0, 20), const Offset(0, 32), [const Color(0xFFE2FF8A), _Pal.lime, _Pal.limeDeep], const [0, 0.45, 1]));
    // Emblem plate.
    final plate = RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(50, 24.6), width: 7.4, height: 4.2), const Radius.circular(1.2));
    _fs(Path()..addRRect(plate), _fill(const Color(0xFF1C2410)), w: 0.6);
    _strokePath(Path()
      ..moveTo(48, 25.6)
      ..lineTo(50, 23.6)
      ..lineTo(52, 25.6), tier.bright, 0.8);
    // Knot.
    final knot = Path()..addOval(Rect.fromCenter(center: const Offset(68.8, 30), width: 3.6, height: 4.4));
    _fs(knot, _fill(_Pal.limeDeep), w: 0.7);
  }

  void _helmet() {
    // Sideburns under the helmet.
    for (final x in [32.6, 67.4]) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, 36), width: 2.6, height: 7), const Radius.circular(1.2)), _fill(_Pal.hair));
    }
    final shell = Path()
      ..moveTo(29.4, 39.6)
      ..cubicTo(27.6, 22, 36.6, 11.4, 50, 11.4)
      ..cubicTo(63.4, 11.4, 72.4, 22, 70.6, 39.6)
      ..lineTo(66.8, 39.6)
      ..cubicTo(66.4, 34.4, 64.6, 32, 61, 31.4)
      ..lineTo(39, 31.4)
      ..cubicTo(35.4, 32, 33.6, 34.4, 33.2, 39.6)
      ..close();
    _fs(shell, _lin(const Offset(0, 11), const Offset(0, 40), [const Color(0xFFDCE3EC), const Color(0xFF7D8899)]));
    _sideShade(shell, 28, 72, a: 0.25);
    // Top stripe in tier colour.
    final stripe = Path()
      ..moveTo(50, 11.8)
      ..lineTo(50, 24);
    _strokePath(stripe, _ink, 3.6);
    _strokePath(stripe, tier.bright, 2.4);
    // Visor (raised, face visible).
    final visor = Path()
      ..moveTo(34.4, 31.8)
      ..quadraticBezierTo(35, 24.2, 41, 23.6)
      ..lineTo(59, 23.6)
      ..quadraticBezierTo(65, 24.2, 65.6, 31.8)
      ..close();
    c.drawPath(visor, _lin(const Offset(0, 23.6), const Offset(0, 31.8), [const Color(0xFF9BF0FF), const Color(0xFF2B7FB8)]));
    _outline(visor, w: 0.9);
    _strokePath(Path()
      ..moveTo(37.4, 27.6)
      ..quadraticBezierTo(39, 25.2, 44, 25.2), Colors.white.withValues(alpha: 0.85), 1.0);
    // Ear guards.
    for (final right in [false, true]) {
      final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(right ? 69 : 31, 37.6), width: 6, height: 10.4), const Radius.circular(2.6));
      _fs(Path()..addRRect(r), _lin(const Offset(0, 32), const Offset(0, 43), [const Color(0xFFB8C2CF), const Color(0xFF5D6778)]));
      c.drawCircle(Offset(right ? 69 : 31, 37.6), 1.2, _fill(tier.bright));
    }
    // Highlight.
    _strokePath(Path()
      ..moveTo(35, 22)
      ..quadraticBezierTo(39, 15, 46, 13.6), Colors.white.withValues(alpha: 0.8), 1.1);
  }

  void _crown() {
    final helmet = has(ShopCatalog.helmet);
    final float = 0.6 * math.sin(2 * math.pi * t);
    final y0 = (helmet ? 4.2 : 6.2) + float;
    _softGlow(Offset(50, y0 + 5), 9, _Pal.gold, 0.35 + 0.2 * _pulse);
    final crown = Path()
      ..moveTo(40.4, y0 + 10)
      ..lineTo(39.4, y0 + 2.4)
      ..lineTo(44.6, y0 + 6)
      ..lineTo(50, y0 - 1.4)
      ..lineTo(55.4, y0 + 6)
      ..lineTo(60.6, y0 + 2.4)
      ..lineTo(59.6, y0 + 10)
      ..close();
    _fs(crown, _lin(Offset(0, y0 - 1), Offset(0, y0 + 10), [_Pal.goldLight, _Pal.gold, _Pal.goldDeep], const [0, 0.5, 1]), w: 0.9);
    // Band.
    final band = RRect.fromRectAndRadius(Rect.fromLTWH(40.2, y0 + 7.6, 19.6, 2.8), const Radius.circular(0.8));
    _fs(Path()..addRRect(band), _lin(Offset(0, y0 + 7.6), Offset(0, y0 + 10.4), [_Pal.gold, _Pal.goldDeep]), w: 0.7);
    // Gems.
    c.drawCircle(Offset(50, y0 + 9), 1.3, _fill(_Pal.lime));
    c.drawCircle(Offset(44.6, y0 + 9), 0.9, _fill(const Color(0xFFFF6B6B)));
    c.drawCircle(Offset(55.4, y0 + 9), 0.9, _fill(const Color(0xFF6CB6FF)));
    for (final o in [Offset(39.4, y0 + 2.4), Offset(50, y0 - 1.4), Offset(60.6, y0 + 2.4)]) {
      c.drawCircle(o, 1.0, _fill(_Pal.goldLight));
      c.drawCircle(o, 1.0, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5
        ..color = _ink);
    }
    _sparkle(Offset(57.6, y0 + 0.2), 0.9 + 0.5 * _pulse, Colors.white, 0.9);
  }
}
