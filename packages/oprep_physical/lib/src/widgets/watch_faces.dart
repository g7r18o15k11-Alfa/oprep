import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show ChamferShape;

import '../run_cue.dart';
import '../run_settings.dart';
import '../run_target.dart';

// The four stopwatches. What does not move (case, dial, scale, glass) is painted once into an image; each tick paints only
// the hands, the digits and the runner over it. No blur anywhere: it is slow on cheap phones.

/// The colours of the pace cue on a dark screen. Amber = faster, green = on pace, sky = slower.
const cueUp = Color(0xFFFFA726), cueOk = Color(0xFF4ADE80), cueDown = Color(0xFF38C6F4);
Color cueColor(RunCue c) => switch (c) { RunCue.faster => cueUp, RunCue.onPace => cueOk, RunCue.slower => cueDown, RunCue.none => const Color(0xFF5B7BE8) };

const _goldA = Color(0xFFFFE27A), _goldB = Color(0xFFFFB300), _goldC = Color(0xFFE07B00), _onGold = Color(0xFF2A1700);
const _white = Color(0xFFFFFFFF), _night = Color(0xFF14192E);

/// The race the watch is made for.
class WatchRace {
  const WatchRace({required this.meters, required this.goalSec, required this.fastSec});
  WatchRace.of(RunTarget t) : this(meters: t.meters, goalSec: t.seconds.toDouble(), fastSec: t.coachLapSec * t.meters / RunTarget.lapMeters);
  final double meters;

  /// The target finish time, and the finish at the coach's (faster) lap.
  final double goalSec, fastSec;

  /// The green part of the gauge: the same limits as the cue (2 % for GPS below, 5 % above).
  double get goKmh => meters / goalSec * 3.6 / 1.02;
  double get fastKmh => meters / fastSec * 3.6 / .95;
  int get loKmh => (goKmh * .86).floor();
  int get hiKmh => (fastKmh * 1.1).ceil();
  int get laps => lapCount(meters);

  @override
  bool operator ==(Object other) => other is WatchRace && other.meters == meters && other.goalSec == goalSec && other.fastSec == fastSec;
  @override
  int get hashCode => Object.hash(meters, goalSec, fastSec);
}

/// One moment on the watch.
class WatchNow {
  const WatchNow({this.sec = 0, this.meters = 0, this.kmh, this.cue = RunCue.none, this.count, this.part = 0});
  final double sec, meters;

  /// Speed for the gauge; null = not measured yet.
  final double? kmh;
  final RunCue cue;

  /// Countdown number over the dial (3, 2, 1; 0 = go), and how much of its second is over.
  final int? count;
  final double part;
}

// ---------------------------------------------------------------- the clock, as angles and digits (tested)

/// Clockwise from 12 o'clock.
double secondAngle(double sec) => (sec % 60) / 60 * 2 * math.pi;

/// Sub-dial: 15 minutes once round.
double minuteAngle(double sec) => (sec / 60 % 15) / 15 * 2 * math.pi;

/// "2:31.1". Cut off like a real watch, never rounded up.
String watchDigits(double sec, {bool tenth = true}) {
  final x = (sec * 10 + 1e-6).floor(), r = x % 600;
  return '${x ~/ 600}:${(r ~/ 10).toString().padLeft(2, '0')}${tenth ? '.${r % 10}' : ''}';
}

double gaugeAngle(WatchRace r, double kmh) => ((kmh.clamp(r.loKmh, r.hiKmh) - r.loKmh) / (r.hiKmh - r.loKmh) - .5) * 1.5 * math.pi;

// ---------------------------------------------------------------- painting helpers

const _mid = Offset(164, 194);
Paint _fill(Color c) => Paint()..color = c;
Paint _grad(Gradient g, Rect r) => Paint()..shader = g.createShader(r);
Paint _line(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w;
Offset _pol(double r, double a) => _mid + Offset(math.sin(a), -math.cos(a)) * r;
Rect _round(Offset o, double r) => Rect.fromCircle(center: o, radius: r);

// real metal and glass: the same in all three themes
Gradient _diag(List<Color> c) => LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c); // plain-ok: घड़ी का चित्र
Gradient _down(List<Color> c) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c); // plain-ok: घड़ी का चित्र
Gradient _side(List<Color> c, [List<double>? s]) => LinearGradient(colors: c, stops: s); // plain-ok: घड़ी का चित्र
Gradient _ball(List<Color> c, {Alignment at = Alignment.center, List<double>? s}) => RadialGradient(center: at, colors: c, stops: s); // plain-ok: घड़ी का चित्र
Gradient _sweep(List<Color> c, [double turn = 0]) => SweepGradient(colors: c, transform: GradientRotation(turn)); // plain-ok: घड़ी का चित्र

TextStyle _num(double z, Color c, {int w = 600}) => TextStyle(
    fontFamily: 'SpaceGrotesk', fontFamilyFallback: const ['Mukta'], fontSize: z, color: c, height: 1.2, fontWeight: w == 700 ? FontWeight.w700 : FontWeight.w600,
    fontVariations: [FontVariation('wght', w.toDouble())], fontFeatures: const [FontFeature.tabularFigures()], leadingDistribution: TextLeadingDistribution.even);
TextStyle _txt(double z, Color c, {bool b = false}) =>
    TextStyle(fontFamily: 'Mukta', fontSize: z, color: c, height: 1.5, fontWeight: b ? FontWeight.w600 : FontWeight.w400, leadingDistribution: TextLeadingDistribution.even);

void _word(Canvas c, String t, Offset o, TextStyle st) {
  final q = TextPainter(text: TextSpan(text: t, style: st), textDirection: TextDirection.ltr)..layout();
  q.paint(c, o - Offset(q.width / 2, q.height / 2));
  q.dispose();
}

void _glyph(Canvas c, IconData i, Offset o, double z, Color col) => _word(c, String.fromCharCode(i.codePoint), o, TextStyle(fontFamily: i.fontFamily, fontSize: z, color: col));

/// A soft ring of shade without blur: strokes that fade out.
void _shadeRing(void Function(Paint p) draw, double width, double alpha) {
  for (var i = 0; i < 5; i++) {
    draw(_line(Color.fromRGBO(0, 0, 0, alpha / 5), width * (i + 1) / 5));
  }
}

const _steel = [Color(0xFFF4F6FA), Color(0xFF9AA3B2), Color(0xFFE6EAF0), Color(0xFF6D7685), Color(0xFFC9CFD9), Color(0xFF858E9D), Color(0xFFF4F6FA)];

/// Words on the dials.
class WatchWords {
  const WatchWords({required this.meter, required this.kmh, required this.lap, required this.go});

  /// "मी.", "कि.मी./घं."
  final String meter, kmh;
  final String Function(int now, int all) lap;
  final String go;
}

abstract class WatchFace {
  WatchFace(this.race, this.words);
  factory WatchFace.of(WatchLook look, WatchRace race, WatchWords words, {bool read = true}) => switch (look) {
        WatchLook.classic => ClassicFace(race, words, read: read),
        WatchLook.digital => DigitalFace(race, words),
        WatchLook.track => TrackFace(race, words),
        WatchLook.racing => RacingFace(race, words),
      };
  final WatchRace race;
  final WatchWords words;

  /// The part of the 328 wide drawing that is shown.
  Rect get view;

  /// The middle of the dial (for the countdown) and its size.
  Offset get heart => _mid;
  double get heartR => 118;

  /// Never changes: painted once.
  void back(Canvas c);

  /// Every tick.
  void live(Canvas c, WatchNow n);

  /// Glass over the hands: painted once.
  void glass(Canvas c) {}

  void count(Canvas c, WatchNow n) {
    final k = n.count;
    if (k == null) return;
    c.drawCircle(heart, heartR, _fill(const Color(0xDB0A0E1C)));
    final q = _round(heart, heartR - 10);
    c.drawCircle(heart, heartR - 10, _line(const Color(0x40FFB300), 14));
    c.drawArc(q, -math.pi / 2, 2 * math.pi * (k == 0 ? 1 : n.part.clamp(0.0, 1.0)), false, _line(_goldB, 14));
    if (k > 0) {
      _word(c, '$k', heart + const Offset(0, 2), _num(150, _white, w: 700));
    } else {
      _word(c, words.go, heart, _num(56, _goldA, w: 700));
    }
  }
}

/// A: mechanical stopwatch with a sweeping hand and a minute sub-dial.
class ClassicFace extends WatchFace {
  ClassicFace(super.race, super.words, {this.read = true});

  /// With the digital readout below the case.
  final bool read;
  static const _big = 146.0, _dial = _big - 19, _dark = Color(0xFF1B1E26);
  static final _sub = _mid - const Offset(0, 43);

  @override
  Rect get view => read ? const Rect.fromLTWH(0, 6, 328, 402) : const Rect.fromLTWH(0, 4, 328, 346);

  void _button(Canvas c, double a, double w, double h, {bool crown = false}) {
    c.save();
    c.translate(_mid.dx, _mid.dy);
    c.rotate(a);
    final neck = Rect.fromLTWH(-w * .27, -_big - 14, w * .54, 18);
    c.drawRect(neck, _grad(_side(const [Color(0xFF4A515E), Color(0xFFDDE2EA), Color(0xFF59616E)]), neck));
    final cap = Rect.fromLTWH(-w / 2, -_big - 12 - h, w, h);
    c.drawRRect(RRect.fromRectAndRadius(cap, const Radius.circular(5)),
        _grad(_side(const [Color(0xFF4F5765), Color(0xFFC4CBD6), _white, Color(0xFFA2ABBA), Color(0xFF434A57)], const [0, .22, .4, .7, 1]), cap));
    if (crown) {
      for (var x = -w / 2 + 4; x < w / 2 - 2; x += 4) {
        c.drawLine(Offset(x, cap.top + 4), Offset(x, cap.bottom - 3), _line(const Color(0x8C262C37), 1.3));
      }
    }
    c.drawLine(Offset(-w / 2 + 4, cap.top + 1.5), Offset(w / 2 - 4, cap.top + 1.5), _line(const Color(0xCCFFFFFF), 1.2));
    c.restore();
  }

  static Path _hand(double len, double tail, double w, {bool bob = false}) {
    final p = Path()..addPolygon([Offset(-w / 2, 0), Offset(-w * .16, -len), Offset(w * .16, -len), Offset(w / 2, 0), Offset(w * .4, tail), Offset(-w * .4, tail)], true);
    if (bob) p.addOval(_round(Offset(0, tail), w * 1.25));
    return p;
  }

  static final _second = _hand(_dial - 7, 26, 6, bob: true), _minute = _hand(25, 6, 4);

  static void _turn(Canvas c, Offset o, double a, Path p, Color col, double w) {
    for (final (k, tone) in [(1.0, const Color(0x24000000)), (.6, const Color(0x33000000)), (0.0, col)]) {
      c.save();
      c.translate(o.dx + w * .6 * k, o.dy + w * .9 * k);
      c.rotate(a);
      c.drawPath(p, _fill(tone));
      c.restore();
    }
  }

  @override
  void back(Canvas c) {
    c.drawShadow(Path()..addOval(_round(_mid + const Offset(2, 3), _big - 2)), const Color(0xFF000000), 9, false);
    _button(c, -.62, 24, 13);
    _button(c, .62, 24, 13);
    _button(c, 0, 40, 26, crown: true);
    final whole = _round(_mid, _big);
    c.drawCircle(_mid, _big, _grad(_sweep(_steel, .7), whole));
    c.drawCircle(_mid, _big - .8, _line(const Color(0xFF3B424E), 1.4));
    c.drawCircle(_mid, _big - 7, _line(const Color(0x73FFFFFF), 1.6));
    c.drawCircle(_mid, _big - 9, _line(const Color(0x66222833), 1.4));
    c.drawCircle(_mid, _big - 14, _grad(_diag(const [Color(0xFF39404C), Color(0xFFF4F6FA), Color(0xFF7B8494)]), whole));
    c.drawCircle(_mid, _dial + 1.5, _fill(const Color(0xFF20252F)));
    c.drawCircle(_mid, _dial, _grad(_ball(const [Color(0xFFFFFDF4), Color(0xFFF7F0DC), Color(0xFFE2D7BA)], at: const Alignment(-.2, -.3), s: const [0, .65, 1]), _round(_mid, _dial)));
    // 1/5 second scale
    for (var i = 0; i < 300; i++) {
      final a = i * math.pi / 150, five = i % 25 == 0, one = i % 5 == 0;
      c.drawLine(_pol(_dial - 4, a), _pol(_dial - (five ? 17 : one ? 12 : 8), a), _line(_dark, five ? 2.6 : one ? 1.3 : .6));
    }
    c.drawCircle(_mid, _dial - 4, _line(_dark, 1));
    for (var i = 5; i <= 60; i += 5) {
      _word(c, '$i', _pol(_dial - 29, i * math.pi / 30), _num(16, i == 60 ? const Color(0xFFB3121D) : _dark, w: 700));
    }
    c.drawCircle(_sub, 33, _grad(_diag(const [Color(0xFFCFC4A6), Color(0xFFFFFDF4)]), _round(_sub, 33)));
    c.drawCircle(_sub, 31, _fill(const Color(0xFFF4ECD6)));
    c.drawCircle(_sub, 31, _line(const Color(0xFF6A6250), .9));
    for (var i = 0; i < 15; i++) {
      final a = i * 2 * math.pi / 15, v = Offset(math.sin(a), -math.cos(a));
      c.drawLine(_sub + v * 30, _sub + v * (i % 5 == 0 ? 24 : 26.5), _line(_dark, i % 5 == 0 ? 1.8 : 1));
      if (i % 5 == 0) _word(c, '${i == 0 ? 15 : i}', _sub + v * 16.5, _num(12, _dark));
    }
    if (!read) return;
    final w = Rect.fromCenter(center: const Offset(164, 377), width: 214, height: 60);
    c.drawPath(const ChamferShape(cut: 9, fixed: true).getOuterPath(w), _grad(_diag(_steel), w));
    c.drawPath(const ChamferShape(cut: 8, fixed: true).getOuterPath(w.deflate(3.5)), _fill(const Color(0xFF07090D)));
    // liquid crystal: grey-green, darker under the frame, with the unlit segments
    final lcd = RRect.fromRectAndRadius(w.deflate(7), const Radius.circular(3));
    c.drawRRect(lcd, _grad(_diag(const [Color(0xFFC9D4BA), Color(0xFFA9B799)]), w));
    c.save();
    c.clipRRect(lcd);
    _shadeRing((p) => c.drawRRect(lcd.shift(const Offset(1, 2)).inflate(2), p), 9, .4);
    _lcd(c, null);
    c.restore();
  }

  @override
  void live(Canvas c, WatchNow n) {
    _turn(c, _sub, minuteAngle(n.sec), _minute, _dark, 4);
    c.drawCircle(_sub, 3.2, _fill(_dark));
    _turn(c, _mid, secondAngle(n.sec), _second, const Color(0xFFD3121F), 6);
    if (read) _lcd(c, n.sec);
  }

  /// "12:34.5" in seven segments; null = the unlit ones.
  static void _lcd(Canvas c, double? sec) {
    const on = Color(0xFF161C12), y = 356.0, h = 42.0, w = 25.0;
    final x = ((sec ?? 0) * 10 + 1e-6).floor(), m = x ~/ 600, s = (x % 600) ~/ 10;
    for (final (e, k) in sec == null ? const [(Offset.zero, Color(0x14202A18))] : const [(Offset(1.2, 1.6), Color(0x30161C12)), (Offset.zero, on)]) {
      void put(double dx, int? d, [double ww = w, double hh = h]) => _seg(c, Offset(dx, y + h - hh) + e, ww, hh, d, on: k, off: sec == null ? k : null);
      if (sec == null || m > 9) put(69, sec == null ? null : m ~/ 10 % 10);
      put(99, sec == null ? null : m % 10);
      put(142, sec == null ? null : s ~/ 10);
      put(172, sec == null ? null : s % 10);
      put(214, sec == null ? null : x % 10, 18, 29);
      if (sec == null) continue;
      for (final yy in [13.0, 29.0]) {
        c.drawRect(Rect.fromCenter(center: Offset(134.5 - yy * .08, y + yy) + e, width: 5, height: 5), _fill(k));
      }
      c.drawRect(Rect.fromCenter(center: const Offset(207, y + h - 3) + e, width: 5, height: 5), _fill(k));
    }
  }

  @override
  void glass(Canvas c) {
    c.drawCircle(_mid, 9, _grad(_ball(const [_white, Color(0xFF98A1B0), Color(0xFF4A515E)], at: const Alignment(-.4, -.5)), _round(_mid, 9)));
    c.drawCircle(_mid, 2.4, _fill(const Color(0xFF343A46)));
    // under the glass: the rim throws a shadow, the light leaves a crescent
    c.save();
    c.clipPath(Path()..addOval(_round(_mid, _dial)));
    _shadeRing((p) => c.drawCircle(_mid + const Offset(2, 4), _dial + 5, p), 26, .5);
    final cres = Path.combine(PathOperation.difference, Path()..addOval(_round(_mid, _dial - 3)), Path()..addOval(_round(_mid + const Offset(20, 34), _dial + 6)));
    c.drawPath(cres, _grad(LinearGradient(begin: Alignment.topLeft, end: Alignment.center, colors: const [Color(0x73FFFFFF), Color(0x14FFFFFF)]), _round(_mid, _big))); // plain-ok: घड़ी का चित्र
    c.restore();
  }
}

/// Seven segments: a b c d e f g.
const _segs = ['1111110', '0110000', '1101101', '1111001', '0110011', '1011011', '1011111', '1110000', '1111111', '1111011'];

void _seg(Canvas c, Offset o, double w, double h, int? d, {Color on = const Color(0xFF161C12), Color? off = const Color(0x14202A18)}) {
  final t = h * .125, g = t * .14, m = h / 2;
  Path hz(double y) => Path()
    ..addPolygon([Offset(t / 2 + g, y), Offset(t + g, y - t / 2), Offset(w - t - g, y - t / 2), Offset(w - t / 2 - g, y), Offset(w - t - g, y + t / 2), Offset(t + g, y + t / 2)], true);
  Path vt(double x, double a, double b) => Path()
    ..addPolygon([
      Offset(x, a + g), Offset(x + t / 2, a + t / 2 + g), Offset(x + t / 2, b - t / 2 - g), Offset(x, b - g), Offset(x - t / 2, b - t / 2 - g), Offset(x - t / 2, a + t / 2 + g), //
    ], true);
  final l = t / 2, r = w - t / 2, y0 = t / 2, y1 = h - t / 2;
  final all = [hz(y0), vt(r, y0, m), vt(r, m, y1), hz(y1), vt(l, m, y1), vt(l, y0, m), hz(m)];
  c.save();
  c.translate(o.dx + h * .08, o.dy);
  c.skew(-.08, 0);
  for (var i = 0; i < 7; i++) {
    final lit = d != null && _segs[d][i] == '1';
    if (lit || off != null) c.drawPath(all[i], _fill(lit ? on : off!));
  }
  c.restore();
}

/// "5:21.3" in seven segments, as big as the box allows.
class LcdDigits extends StatelessWidget {
  const LcdDigits({super.key, required this.ms, this.tenths = true});
  final int ms;
  final bool tenths;
  @override
  Widget build(BuildContext context) => Semantics(label: watchDigits(ms / 1000), child: CustomPaint(painter: _LcdDigits(ms, tenths), child: const SizedBox.expand()));
}

class _LcdDigits extends CustomPainter {
  const _LcdDigits(this.ms, this.tenths);
  final int ms;
  final bool tenths;
  @override
  void paint(Canvas c, Size size) {
    final x = (ms / 100 - 1e-5).ceil(), m = x ~/ 600, s = (x % 600) ~/ 10, two = m > 9; // tenths upwards, like fmtFinish
    // drawn on a 100-high board, then fitted
    final wide = (two ? 366.0 : 296.0) - (tenths ? 0 : 66);
    final k = math.min(size.width / wide, size.height / 104);
    c.save();
    c.translate((size.width - wide * k) / 2, (size.height - 100 * k) / 2);
    c.scale(k);
    for (final (e, color) in const [(Offset(2.5, 3.5), Color(0x30161C12)), (Offset.zero, Color(0xFF161C12))]) {
      final ghost = e == Offset.zero ? const Color(0x14202A18) : null;
      var at = 0.0;
      void put(int d, [double w = 58, double h = 100]) {
        _seg(c, Offset(at, 100 - h) + e, w, h, d, on: color, off: ghost);
        at += w + 12;
      }

      if (two) put(m ~/ 10 % 10);
      put(m % 10);
      for (final y in const [32.0, 68.0]) {
        c.drawRect(Rect.fromCenter(center: Offset(at + 7 - y * .06, y) + e, width: 11, height: 11), _fill(color));
      }
      at += 22;
      put(s ~/ 10);
      put(s % 10);
      if (!tenths) continue;
      c.drawRect(Rect.fromCenter(center: Offset(at + 2, 94) + e, width: 11, height: 11), _fill(color));
      at += 14;
      put(x % 10, 42, 70);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_LcdDigits old) => old.ms != ms || old.tenths != tenths;
}

/// B: sports stopwatch with a liquid crystal display.
class DigitalFace extends WatchFace {
  DigitalFace(super.race, super.words);
  static const _on = Color(0xFF161C12), _top = 118.0, _h = 88.0, _w = 47.0;
  static final _glass = RRect.fromLTRBR(42, 102, 286, 278, const Radius.circular(6));

  @override
  Rect get view => const Rect.fromLTWH(0, 0, 328, 400);
  @override
  Offset get heart => const Offset(164, 200);

  static Path _body(double k) => (Path()
        ..moveTo(164, 34)
        ..cubicTo(250, 34, 312, 78, 316, 150)
        ..cubicTo(320, 230, 300, 310, 268, 360)
        ..cubicTo(250, 394, 78, 394, 60, 360)
        ..cubicTo(28, 310, 8, 230, 12, 150)
        ..cubicTo(16, 78, 78, 34, 164, 34)
        ..close())
      .transform((Matrix4.identity()
            ..translateByDouble(164, 210, 0, 1)
            ..scaleByDouble(1 - k / 152, 1 - k / 176, 1, 1)
            ..translateByDouble(-164, -210, 0, 1))
          .storage);

  @override
  void back(Canvas c) {
    void key(double a, double w, double h, Color x, Color y) {
      c.save();
      c.translate(164, 206);
      c.rotate(a);
      final k = Rect.fromLTWH(-w / 2, -188 - h + 14, w, h + 12);
      c.drawRRect(RRect.fromRectAndRadius(k, const Radius.circular(6)), _grad(_side([y, x, x, y], const [0, .3, .6, 1]), k));
      c.drawLine(Offset(-w / 2 + 6, k.top + 3), Offset(w / 2 - 6, k.top + 3), _line(const Color(0x99FFFFFF), 1.6));
      c.restore();
    }

    key(0, 48, 18, const Color(0xFF7F8898), const Color(0xFF3A414E));
    key(-.56, 54, 16, const Color(0xFFFFC83A), const Color(0xFFB87900));
    key(.56, 54, 16, const Color(0xFFE8453C), const Color(0xFF8E1720));
    const r = Rect.fromLTWH(0, 0, 328, 408);
    c.drawShadow(_body(1).shift(const Offset(1, 2)), const Color(0xFF000000), 9, false);
    // rubber grip, then the hard shell
    c.drawPath(_body(0), _grad(_diag(const [Color(0xFFFFD04A), Color(0xFFF2A300), Color(0xFFA86400)]), r));
    c.save();
    c.clipPath(_body(0));
    for (var y = 236.0; y < 350; y += 10) {
      for (final x in [0.0, 284.0]) {
        c.drawLine(Offset(x, y), Offset(x + 44, y), _line(const Color(0x66623800), 3));
        c.drawLine(Offset(x, y + 2.4), Offset(x + 44, y + 2.4), _line(const Color(0x59FFF0B8), 1));
      }
    }
    c.restore();
    c.drawPath(_body(13), _grad(_diag(const [Color(0xFF4A5162), Color(0xFF232833), Color(0xFF12151C)]), r));
    c.drawPath(_body(14), _line(const Color(0x4DFFFFFF), 1.4));
    final f = RRect.fromLTRBR(32, 92, 296, 288, const Radius.circular(14)); // plain-ok: घड़ी का चित्र
    c.drawRRect(f, _fill(const Color(0xFF07090D)));
    c.drawRRect(f, _line(const Color(0x40FFFFFF), 1.2));
    c.drawRRect(_glass, _grad(_diag(const [Color(0xFFC3CFB4), Color(0xFFA9B799)]), _glass.outerRect));
    c.save();
    c.clipRRect(_glass);
    _shadeRing((p) => c.drawRRect(_glass.shift(const Offset(2, 3)).inflate(3), p), 14, .38);
    // unlit segments shine through
    for (final x in [55.0, 126.0, 180.0]) {
      _seg(c, Offset(x, _top), _w, _h, null);
    }
    _seg(c, const Offset(244, _top + 40), 28, 48, null);
    c.drawLine(const Offset(52, 220), const Offset(276, 220), _line(const Color(0x99161C12), 1.4));
    final wide = race.laps > 9;
    _glyph(c, Icons.loop_rounded, Offset(wide ? 57 : 66, 250), wide ? 18 : 22, _on);
    c.drawLine(Offset(wide ? 105 : 115, 236), Offset(wide ? 97 : 107, 266), _line(_on, wide ? 2.4 : 3));
    final all = '${race.laps}';
    for (var i = 0; i < all.length; i++) {
      _seg(c, Offset(wide ? 107 + i * 19 : 119, 234), wide ? 15 : 18, 32, int.parse(all[i]));
    }
    c.drawLine(const Offset(150, 228), const Offset(150, 270), _line(const Color(0x66161C12), 1.2));
    _word(c, words.meter, const Offset(269, 253), _txt(16, _on, b: true));
    c.restore();
    for (var i = 0; i < 7; i++) {
      for (var j = 0; j < 3; j++) {
        final o = Offset(134 + i * 10, 312 + j * 11);
        c.drawCircle(o, 3, _fill(const Color(0xFF05070A)));
        c.drawCircle(o + const Offset(0, .8), 3, _line(const Color(0x33FFFFFF), .7));
      }
    }
  }

  @override
  void live(Canvas c, WatchNow n) {
    final x = (n.sec * 10 + 1e-6).floor(), m = x ~/ 600, s = (x % 600) ~/ 10;
    for (final (e, k) in [(const Offset(2, 2.4), const Color(0x26161C12)), (Offset.zero, _on)]) {
      // 5 km takes more than ten minutes: the second digit stands small before the first
      if (m > 9) _seg(c, const Offset(44, _top + 46) + e, 12, 42, m ~/ 10, on: k, off: null);
      _seg(c, const Offset(55, _top) + e, _w, _h, m % 10, on: k, off: null);
      for (final y in [30.0, 58.0]) {
        c.drawRect(Rect.fromCenter(center: Offset(119 - y * .08, _top + y) + e, width: 9, height: 9), _fill(k));
      }
      _seg(c, const Offset(126, _top) + e, _w, _h, s ~/ 10, on: k, off: null);
      _seg(c, const Offset(180, _top) + e, _w, _h, s % 10, on: k, off: null);
      c.drawRect(Rect.fromCenter(center: const Offset(236, _top + _h - 5) + e, width: 8, height: 8), _fill(k));
      _seg(c, const Offset(244, _top + 40) + e, 28, 48, x % 10, on: k, off: null);
    }
    final wide = race.laps > 9, lap = '${math.min((n.meters / 400).floor(), race.laps)}'.padLeft(wide ? 2 : 1);
    for (var i = 0; i < lap.length; i++) {
      if (lap[i] != ' ') _seg(c, Offset(wide ? 65 + i * 17 : 82, 234), wide ? 14 : 18, 32, int.parse(lap[i]));
    }
    final d = '${n.meters.floor()}'.padLeft(4);
    for (var i = 0; i < 4; i++) {
      _seg(c, Offset(158 + i * 23, 234), 18, 32, d[i] == ' ' ? null : int.parse(d[i]));
    }
  }

  @override
  void glass(Canvas c) => c.drawPath(Path()..addPolygon(const [Offset(42, 102), Offset(130, 102), Offset(70, 278), Offset(42, 278)], true), _fill(const Color(0x1FFFFFFF)));
}

/// C: a 400 m track with a lane for each lap; the target pace runs along as a ghost.
class TrackFace extends WatchFace {
  TrackFace(super.race, super.words);
  static const _lane = 16.0;

  /// Lanes shown; a longer race (5 km) uses them again.
  late final int _lanes = math.min(race.laps, 4);
  double get _w => 64;
  double get _step => _w / _lanes;
  static const _rect = Rect.fromLTRB(34, 70, 294, 340);

  @override
  Rect get view => const Rect.fromLTWH(0, 34, 328, 346);
  @override
  Offset get heart => _rect.center;
  @override
  double get heartR => 90;

  static RRect _ring(double d) => RRect.fromRectAndRadius(_rect.inflate(d), Radius.circular(_rect.width / 2 - 14 + d));

  /// From the bottom centre, anticlockwise like every race.
  static ui.PathMetric _path(double d) {
    final q = _rect.inflate(d), kk = _rect.width / 2 - 14 + d, k = Radius.circular(kk);
    return (Path()
          ..moveTo(q.center.dx, q.bottom)
          ..lineTo(q.right - kk, q.bottom)
          ..arcToPoint(Offset(q.right, q.bottom - kk), radius: k, clockwise: false)
          ..lineTo(q.right, q.top + kk)
          ..arcToPoint(Offset(q.right - kk, q.top), radius: k, clockwise: false)
          ..lineTo(q.left + kk, q.top)
          ..arcToPoint(Offset(q.left, q.top + kk), radius: k, clockwise: false)
          ..lineTo(q.left, q.bottom - kk)
          ..arcToPoint(Offset(q.left + kk, q.bottom), radius: k, clockwise: false)
          ..close())
        .computeMetrics()
        .first;
  }

  late final _paths = [for (var i = 0; i < _lanes; i++) _path(_w / 2 - _step / 2 - i * _step)];
  static final _gold = _diag(const [_goldA, _goldB, _goldC]).createShader(_rect);

  @override
  void back(Canvas c) {
    c.drawShadow(Path()..addRRect(_ring(_w / 2 - 1).shift(const Offset(1, 2))), const Color(0xFF000000), 9, false);
    c.drawRRect(_ring(-_w / 2), _grad(_down(const [Color(0xFF14503A), Color(0xFF0B2A26)]), _rect));
    c.drawRRect(_ring(0), _grad(_diag(const [Color(0xFFC4573A), Color(0xFF8E3325)]), _rect.inflate(_w / 2))
      ..style = PaintingStyle.stroke
      ..strokeWidth = _w);
    for (var i = 0; i <= _lanes; i++) {
      final edge = i % _lanes == 0;
      c.drawRRect(_ring(_w / 2 - i * _step), _line(edge ? const Color(0xF2FFFFFF) : const Color(0x99FFFFFF), edge ? 1.8 : 1));
    }
    final inner = _path(-_w / 2);
    for (final d in [100, 200, 300]) {
      final a = inner.getTangentForOffset(inner.length * d / 400)!.position, v = (_rect.center - a) / (_rect.center - a).distance;
      _word(c, '$d', a + v * 15, _num(12, const Color(0xFFD7E8DC)));
    }
    for (var i = 0; i < 16; i++) {
      for (var j = 0; j < 2; j++) {
        c.drawRect(Rect.fromLTWH(_rect.center.dx - 4 + j * 4, _rect.bottom - _w / 2 + i * _w / 16, 4, _w / 16), _fill((i + j).isEven ? _white : _night));
      }
    }
  }

  @override
  void live(Canvas c, WatchNow n) {
    final lap = math.min((n.meters / 400).floor(), race.laps - 1), from = lap - lap % _lanes;
    for (var i = 0; i < _lanes; i++) {
      final f = ((n.meters - (from + i) * 400) / 400).clamp(0.0, 1.0);
      if (f > 0) {
        c.drawPath(_paths[i].extractPath(0, _paths[i].length * f), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.min(_step, _lane) - 5
          ..shader = _gold);
      }
    }
    final o = _rect.center, many = race.laps > 4;
    _word(c, watchDigits(n.sec), o - Offset(0, many ? 14 : 8), _num(n.sec < 600 ? 40 : 35, _white, w: 700));
    _word(c, '${n.meters.floor()} ${words.meter}', o + Offset(0, many ? 21 : 30), _txt(16, _white, b: true));
    if (many) _word(c, words.lap(lap + 1, race.laps), o + const Offset(0, 45), _txt(14, const Color(0xFFD7E8DC), b: true));
    if (n.sec == 0) return;
    final path = _paths[lap % _lanes];
    Offset at(double d) => path.getTangentForOffset(path.length * ((d / 400) % 1))!.position;
    void man(Offset o, double r, Color bg, Color fg) {
      c.drawCircle(o + const Offset(1, 2.5), r + 1.5, _fill(const Color(0x4D000000)));
      c.drawCircle(o, r, _fill(bg));
      c.drawCircle(o, r, _line(_white, 2));
      _glyph(c, Icons.directions_run_rounded, o, r * 1.5, fg);
    }

    final ghost = race.meters / race.goalSec * n.sec;
    if (ghost <= race.meters && (ghost - n.meters).abs() < 395) man(at(ghost), 10.5, const Color(0xE62B3350), _white);
    man(at(n.meters), 12.5, _goldB, _onGold);
  }
}

/// D: gauge of the pace. Its green part is the target's own band.
class RacingFace extends WatchFace {
  RacingFace(super.race, super.words);
  static const _big = 158.0;

  @override
  Rect get view => const Rect.fromLTWH(0, 24, 328, 346);
  @override
  double get heartR => 112;

  void _zone(Canvas c, double a, double b, Color col, {required bool lit}) {
    final q = _round(_mid, _big - 40), from = gaugeAngle(race, a), to = gaugeAngle(race, b);
    final s = from - math.pi / 2 + .012, e = to - from - .024;
    if (lit) {
      c.drawArc(q, s, e, false, _line(col.withValues(alpha: .22), 30));
      c.drawArc(q, s, e, false, _line(col.withValues(alpha: .35), 23));
    }
    c.drawArc(q, s, e, false, _line(lit ? col : Color.lerp(col, const Color(0xFF0A0C12), .35)!, 16));
  }

  static const _green = Color(0xFF22C55E);

  @override
  void back(Canvas c) {
    final r = _round(_mid, _big);
    c.drawShadow(Path()..addOval(_round(_mid + const Offset(1, 2), _big - 2)), const Color(0xFF000000), 9, false);
    c.drawCircle(_mid, _big, _grad(_sweep(const [Color(0xFF59616F), Color(0xFF1C2028), Color(0xFF8C95A5), Color(0xFF1C2028), Color(0xFF59616F)]), r));
    c.drawCircle(_mid, _big - 6, _grad(_ball(const [Color(0xFF1A1E29), Color(0xFF0A0C12)]), r));
    // carbon weave
    c.save();
    c.clipPath(Path()..addOval(_round(_mid, _big - 7)));
    for (var y = 0; y < 60; y++) {
      for (var x = y % 2; x < 60; x += 2) {
        c.drawRect(Rect.fromLTWH(x * 6.0, y * 6.0, 6, 6), _fill(const Color(0x0DFFFFFF)));
      }
    }
    c.restore();
    _zone(c, race.loKmh.toDouble(), race.goKmh, cueUp, lit: false);
    _zone(c, race.fastKmh, race.hiKmh.toDouble(), cueDown, lit: false);
    _zone(c, race.goKmh, race.fastKmh, _green, lit: false);
    for (var i = race.loKmh * 4; i <= race.hiKmh * 4; i++) {
      final a = gaugeAngle(race, i / 4), one = i % 4 == 0;
      c.drawLine(_pol(_big - 50, a), _pol(_big - (one ? 62 : 56), a), _line(_white, one ? 2.6 : 1.2));
      if (one) _word(c, '${i ~/ 4}', _pol(_big - 20, a), _num(16, _white));
    }
    _word(c, words.kmh, _mid + const Offset(0, 108), _txt(14, const Color(0xFFD5DBEA)));
    c.drawCircle(_mid, 74, _grad(_diag(const [Color(0xFF9AA3B2), Color(0xFF2A303B), Color(0xFF6D7685)]), _round(_mid, 74)));
    c.drawCircle(_mid, 70, _grad(_ball(const [Color(0xFF151B2C), Color(0xFF05070C)]), _round(_mid, 74)));
  }

  @override
  void live(Canvas c, WatchNow n) {
    switch (n.cue) {
      case RunCue.faster:
        _zone(c, race.loKmh.toDouble(), race.goKmh, cueUp, lit: true);
      case RunCue.slower:
        _zone(c, race.fastKmh, race.hiKmh.toDouble(), cueDown, lit: true);
      case RunCue.onPace:
        _zone(c, race.goKmh, race.fastKmh, _green, lit: true);
      case RunCue.none:
    }
    final a = gaugeAngle(race, n.kmh ?? 0), v = Offset(math.sin(a), -math.cos(a)), p = Offset(v.dy, -v.dx);
    final ne = Path()..addPolygon([_mid + v * 62 + p * 7, _mid + v * (_big - 33) + p * 1.2, _mid + v * (_big - 33) - p * 1.2, _mid + v * 62 - p * 7], true);
    c.drawPath(ne, _line(const Color(0x33FF3B30), 9));
    c.drawPath(ne, _line(const Color(0x66FF3B30), 4));
    c.drawPath(ne, _fill(_white));
    c.drawPath(ne, _line(const Color(0xFF10131C), 1.4));
    _word(c, watchDigits(n.sec), _mid, _num(n.sec < 600 ? 40 : 35, _white, w: 700));
  }
}

// ---------------------------------------------------------------- the widget

/// Draws a [WatchFace] as large as its box allows. [now] repaints only the moving parts.
class WatchView extends StatefulWidget {
  const WatchView({super.key, required this.look, required this.race, required this.words, this.now, this.read = true});
  final WatchLook look;
  final WatchRace race;
  final WatchWords words;

  /// null = stands still at 0:00.
  final ValueNotifier<WatchNow>? now;

  /// The classic watch with its digital readout.
  final bool read;

  @override
  State<WatchView> createState() => WatchViewState();
}

class WatchViewState extends State<WatchView> {
  late WatchFace _face = _make();
  ui.Image? _back, _glass;
  int _pixels = 0;

  /// How often the still parts were painted (tests).
  @visibleForTesting
  int dials = 0;

  WatchFace _make() => WatchFace.of(widget.look, widget.race, widget.words, read: widget.read);

  void _drop() {
    _back?.dispose();
    _glass?.dispose();
    _back = _glass = null;
    _pixels = 0;
  }

  @override
  void didUpdateWidget(WatchView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget;
    if (old.look != widget.look || old.race != widget.race || old.read != widget.read || old.words.meter != widget.words.meter) {
      _drop();
      _face = _make();
    }
  }

  @override
  void dispose() {
    _drop();
    super.dispose();
  }

  ui.Image _shot(void Function(Canvas c) draw, double k) {
    final rec = ui.PictureRecorder(), v = _face.view;
    draw(Canvas(rec)
      ..scale(k)
      ..translate(-v.left, -v.top));
    final pic = rec.endRecording();
    final img = pic.toImageSync((v.width * k).ceil(), (v.height * k).ceil());
    pic.dispose();
    return img;
  }

  void _dials(double k) {
    final px = (_face.view.width * k).ceil();
    if (px == _pixels) return;
    _drop();
    _pixels = px;
    dials++;
    _back = _shot(_face.back, k);
    _glass = _shot(_face.glass, k);
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _WatchPainter(this, _face, widget.now, MediaQuery.devicePixelRatioOf(context)))),
      );
}

class _WatchPainter extends CustomPainter {
  _WatchPainter(this.state, this.face, this.now, this.ratio) : super(repaint: now);
  final WatchViewState state;
  final WatchFace face;
  final ValueNotifier<WatchNow>? now;
  final double ratio;

  @override
  void paint(Canvas c, Size z) {
    if (z.isEmpty) return;
    final v = face.view, k = math.min(z.width / v.width, z.height / v.height);
    state._dials(k * ratio);
    c.translate((z.width - v.width * k) / 2, (z.height - v.height * k) / 2);
    final n = now?.value ?? const WatchNow(), paint = Paint()..filterQuality = FilterQuality.medium;
    void image(ui.Image i) => c.drawImageRect(i, Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble()), Rect.fromLTWH(0, 0, i.width / ratio, i.height / ratio), paint);
    image(state._back!);
    c.save();
    c.scale(k);
    c.translate(-v.left, -v.top);
    face.live(c, n);
    c.restore();
    image(state._glass!);
    if (n.count == null) return;
    c.scale(k);
    c.translate(-v.left, -v.top);
    face.count(c, n);
  }

  @override
  bool shouldRepaint(_WatchPainter o) => o.face != face || o.now != now || o.ratio != ratio;
}
