// रिपोर्ट के चित्र बनाने के औज़ार: तय रंग, अक्षर, वॉटरमार्क, ग्राफ़। सब सीधे Canvas पर, इसलिए स्क्रीन पर कुछ दिखाए बिना बनता है।

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../format.dart';
import 'report_data.dart';

/// दस्तावेज़ के अपने तय रंग (थीम से नहीं बदलते): गहरा पोस्टर और सफ़ेद काग़ज़।
class ReportLook {
  const ReportLook({
    required this.text,
    required this.muted,
    required this.line,
    required this.panel,
    required this.gold,
    required this.accent,
    required this.water,
    required this.fail,
    required this.pass,
    required this.good,
    required this.full,
    required this.refFull,
    required this.refPass,
    required this.area,
  });
  final Color text, muted, line, panel, gold, accent, water, fail, pass, good, full, refFull, refPass, area;

  Color grade(Grade g) => switch (g) { Grade.none => muted, Grade.fail => fail, Grade.pass => pass, Grade.good => good, Grade.full => full };

  static const poster = ReportLook(
    text: Color(0xFFFFFFFF),
    muted: Color(0xFFAEB8DA),
    line: Color(0xFF2C365E),
    panel: Color(0xFF0B1022),
    gold: Color(0xFFFFCB3D),
    accent: Color(0xFF62CCFF),
    water: Color(0x0FFFFFFF),
    fail: Color(0xFFFF7B7B),
    pass: Color(0xFF62CCFF),
    good: Color(0xFFA8F04A),
    full: Color(0xFFFFCB3D),
    refFull: Color(0xFFFFCB3D),
    refPass: Color(0xFFFF8A8A),
    area: Color(0x1FA8F04A),
  );
  static const paper = ReportLook(
    text: Color(0xFF131A33),
    muted: Color(0xFF515B7B),
    line: Color(0xFFCBD2E3),
    panel: Color(0xFFFFFFFF),
    gold: Color(0xFF7A5200),
    accent: Color(0xFF0B63A8),
    water: Color(0x0E131A33),
    fail: Color(0xFFC62828),
    pass: Color(0xFF1B7CBB),
    good: Color(0xFF3F8410),
    full: Color(0xFF9A6A00),
    refFull: Color(0xFF9A6A00),
    refPass: Color(0xFFC62828),
    area: Color(0x1F4C9412),
  );

  // दोनों के शीर्ष की पट्टी
  static const night = Color(0xFF101935), white = Color(0xFFFFFFFF), onGold = Color(0xFF1C1300), goldText = Color(0xFFFFE08A);
  static const goldBand = [Color(0xFFFFE27A), Color(0xFFF0A517)];
  static const posterBg = [Color(0xFF18234A), Color(0xFF0C1126), Color(0xFF05070D)];
  static const heroBg = [Color(0xFF2B2A33), Color(0xFF15192C)];
  static const rowBand = Color(0xFFF3F5FA);
}

enum At { left, center, right }

/// एक पंक्ति: [base] = अक्षरों की आधार-रेखा; [max] से चौड़ी हो तो छोटी होती है, कटती कभी नहीं। चौड़ाई लौटाता है।
/// [num] = अंकों वाला फ़ॉन्ट (देवनागरी अपने-आप Mukta से), [halo] = पीछे की रेखाओं से अलग दिखाने वाला घेरा।
double ink(Canvas c, String s, double x, double base, double size, Color color,
    {bool num = false, FontWeight weight = FontWeight.w800, At at = At.left, double? max, Color? halo, double spacing = 0}) {
  TextPainter make(double size, {Paint? stroke}) => TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontFamily: num ? 'SpaceGrotesk' : 'Mukta',
            fontFamilyFallback: num ? const ['Mukta'] : const ['SpaceGrotesk'],
            fontVariations: num ? const [FontVariation('wght', 700)] : null,
            fontWeight: weight,
            fontSize: size,
            letterSpacing: spacing == 0 ? null : spacing,
            color: stroke == null ? color : null,
            foreground: stroke,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
  var tp = make(size);
  if (max != null && tp.width > max) {
    size *= max / tp.width * .995;
    tp.dispose();
    tp = make(size);
  }
  final w = tp.width;
  final o = Offset(switch (at) { At.left => x, At.center => x - w / 2, At.right => x - w }, base - tp.computeDistanceToActualBaseline(TextBaseline.alphabetic));
  if (halo != null) {
    final h = make(size,
        stroke: Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size * .28
          ..strokeJoin = StrokeJoin.round
          ..color = halo);
    h.paint(c, o);
    h.dispose();
  }
  tp.paint(c, o);
  tp.dispose();
  return w;
}

/// [ink] की चौड़ाई, बिना लिखे (अंकों वाला फ़ॉन्ट)।
double inkWidth(String s, double size) {
  final tp = TextPainter(
    text: TextSpan(text: s, style: TextStyle(fontFamily: 'SpaceGrotesk', fontFamilyFallback: const ['Mukta'], fontVariations: const [FontVariation('wght', 700)], fontWeight: FontWeight.w800, fontSize: size)),
    textDirection: TextDirection.ltr,
  )..layout();
  final w = tp.width;
  tp.dispose();
  return w;
}

Paint fill(Color c) => Paint()..color = c;
Paint stroke(Color c, double w) => Paint()
  ..color = c
  ..strokeWidth = w
  ..style = PaintingStyle.stroke;
Paint grad(Rect r, List<Color> colors) =>
    Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors).createShader(r); // plain-ok: रिपोर्ट का काग़ज़

void dashed(Canvas c, double y, double x0, double x1, Color color, double w) {
  final p = stroke(color, w);
  for (var x = x0; x < x1; x += w * 7) {
    c.drawLine(Offset(x, y), Offset(math.min(x + w * 4.4, x1), y), p);
  }
}

/// पन्ने के आर-पार तिरछा हल्का "ALFA ACADEMY"।
void watermark(Canvas c, Size page, Color color) {
  c.save();
  c.translate(page.width / 2, page.height * .53);
  c.rotate(-math.atan2(page.height * .5, page.width));
  ink(c, 'ALFA ACADEMY', 0, page.width * .06, page.width * .165, color, num: true, at: At.center);
  c.restore();
}

/// दोनों पोस्टर (प्रगति रिपोर्ट, दौड़ का नतीजा) के बाएँ और दाएँ हाशिए।
const posterLeft = 60.0, posterRight = 1020.0;

/// पोस्टर का काग़ज़ और ऊपर की सुनहरी तिरछी पट्टी (186 तक)।
void posterHead(Canvas c, Size size, String app) {
  final page = Offset.zero & size;
  c.drawRect(page, grad(page, ReportLook.posterBg));
  // बहुत हल्की तिरछी धारियाँ
  for (var x = -700.0; x < size.width; x += 62) {
    c.drawLine(Offset(x, 0), Offset(x + 700, size.height), stroke(const Color(0x0AFFFFFF), 1.5));
  }
  const band = Rect.fromLTWH(0, 0, 750, 186);
  c.drawPath(
      Path()
        ..lineTo(750, 0)
        ..lineTo(690, 186)
        ..lineTo(0, 186)
        ..close(),
      grad(band, ReportLook.goldBand));
  ink(c, 'ALFA ACADEMY', posterLeft, 142, 78, ReportLook.onGold, num: true, max: 596);
  ink(c, app, posterRight, 140, 48, ReportLook.goldText, at: At.right, max: 280);
}

/// पोस्टर के नीचे की पट्टी (1732 से)।
void posterFoot(Canvas c, Size size, {required String cta, required String date}) {
  const look = ReportLook.poster;
  c.drawRect(Rect.fromLTRB(0, 1732, size.width, size.height), fill(ReportLook.night));
  c.drawRect(Rect.fromLTRB(0, 1732, size.width, 1738), fill(look.gold));
  ink(c, cta, posterLeft, 1812, 48, look.text, max: 620);
  ink(c, 'alfaacademy.in', posterLeft, 1874, 50, look.gold, num: true);
  ink(c, date, posterRight, 1872, 40, look.muted, num: true, at: At.right, max: 320);
}

/// [paint] से [w]×[h] का चित्र।
Future<ui.Image> drawReport(int w, int h, void Function(Canvas c, Size size) paint) async {
  final rec = ui.PictureRecorder();
  final size = Size(w.toDouble(), h.toDouble());
  paint(Canvas(rec, Offset.zero & size), size);
  final pic = rec.endRecording();
  try {
    return await pic.toImage(w, h);
  } finally {
    pic.dispose();
  }
}

/// ग्राफ़ (या "अभी डेटा कम है")। [k] = अक्षरों का नाप; दाईं ओर सीमाओं के नाम का अलग खाना, ताकि वे डंडियों को न ढकें।
void paintChart(Canvas c, Rect r, ReportInput d, ReportSeries x, ReportLook look, {required bool bars, double k = 1}) {
  if (!x.enough) {
    final n = x.points.length;
    // ख़ाली ढाँचा: साफ़ दिखे कि यहाँ आगे क्या बनेगा, पर कोई झूठी चढ़ान नहीं
    final y = r.center.dy;
    ink(c, d.s.t('rp_few'), r.center.dx, y - 6 * k, 40 * k, look.text, at: At.center, max: r.width);
    ink(c, d.s.t('rp_few_sub'), r.center.dx, y + 38 * k, 27 * k, look.muted, weight: FontWeight.w600, at: At.center, max: r.width);
    const gap = 14.0;
    final w = 54 * k;
    for (var i = 0; i < ReportInput.minPoints; i++) {
      final left = r.center.dx - (w * 3 + gap * 2) / 2 + i * (w + gap);
      final box = Rect.fromLTWH(left, y + 66 * k, w, 12 * k);
      c.drawRect(box, i < n ? fill(look.good) : stroke(look.muted, 1.5 * k));
    }
    return;
  }
  final fs = 26 * k, labelH = fs * 1.35;
  final gutter = 118 * k;
  final left = r.left, right = r.right - gutter;
  final top = r.top + labelH + 4 * k, floor = r.bottom - fs * 1.75;
  final values = [for (final p in x.points) p.value.toDouble(), for (final f in x.refs) f.value.toDouble()];
  final lo = values.reduce(math.min), hi = values.reduce(math.max), range = math.max(hi - lo, 1.0);
  // base = नीचे का मान, tip = ऊपर का; समय में कम = ऊपर
  final double base, tip;
  if (x.metric == null) {
    base = 0;
    tip = math.max(hi, 1);
  } else if (x.lowerIsBetter) {
    base = hi + range * .2;
    tip = lo - range * .04;
  } else {
    base = math.max(0, lo - range * .2);
    tip = hi + range * .04;
  }
  double yOf(num v) => floor - (v - base) / (tip - base) * (floor - top);
  final slot = (right - left) / x.points.length;
  double xOf(int i) => left + slot * (i + .5);

  void refLines() {
    for (final f in x.refs) {
      dashed(c, yOf(f.value), left, right, f.full ? look.refFull : look.refPass, 2.6 * k);
    }
  }

  if (bars) {
    final w = math.min(88 * k, slot * .66);
    for (var i = 0; i < x.points.length; i++) {
      final cx = xOf(i), y = math.min(yOf(x.points[i].value), floor - 4 * k), cut = math.min(w * .2, floor - y);
      c.drawPath(
          Path()
            ..moveTo(cx - w / 2 + cut, y)
            ..lineTo(cx + w / 2, y)
            ..lineTo(cx + w / 2, floor)
            ..lineTo(cx - w / 2, floor)
            ..lineTo(cx - w / 2, y + cut)
            ..close(),
          fill(look.grade(x.grades[i])));
    }
    refLines();
  } else {
    refLines();
    final path = Path();
    for (var i = 0; i < x.points.length; i++) {
      final o = Offset(xOf(i), yOf(x.points[i].value));
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    c.drawPath(
        Path.from(path)
          ..lineTo(xOf(x.points.length - 1), floor)
          ..lineTo(xOf(0), floor)
          ..close(),
        fill(look.area));
    c.drawPath(path, stroke(look.good, 5 * k)..strokeJoin = StrokeJoin.round);
    for (var i = 0; i < x.points.length; i++) {
      final o = Offset(xOf(i), yOf(x.points[i].value));
      Path diamond(double r) => Path()
        ..moveTo(o.dx, o.dy - r)
        ..lineTo(o.dx + r, o.dy)
        ..lineTo(o.dx, o.dy + r)
        ..lineTo(o.dx - r, o.dy)
        ..close();
      c.drawPath(diamond(12 * k), fill(look.panel));
      c.drawPath(diamond(9 * k), fill(look.grade(x.grades[i])));
    }
  }
  c.drawLine(Offset(left, floor), Offset(right, floor), stroke(look.muted, 2 * k));

  // मान और तारीख़: सब न आएँ तो बराबर अंतर से, सबसे नई हमेशा
  int stride(Iterable<String> texts, double size, double gap) {
    final widest = texts.fold(0.0, (m, t) => math.max(m, inkWidth(t, size)));
    return math.max(1, ((widest + gap * k) / slot).ceil());
  }

  final every = stride([for (final p in x.points) d.short(x.metric, p.value)], fs, 3);
  final everyDate = stride([for (final p in x.points) fmtDate(d.s, p.at)], fs * .86, 11);
  String? prev;
  for (var i = x.points.length - 1; i >= 0; i--) {
    final p = x.points[i], text = d.short(x.metric, p.value), y = yOf(p.value);
    if ((x.points.length - 1 - i) % every == 0) {
      // गड्ढे वाला बिंदु: मान नीचे, ताकि रेखा उसे न काटे
      bool above(int j) => j < 0 || j >= x.points.length || yOf(x.points[j].value) < y - 1;
      final dip = !bars && above(i - 1) && above(i + 1) && y + labelH + 8 * k < floor;
      ink(c, text, xOf(i), dip ? y + labelH + 2 * k : math.min(y, floor - 4 * k) - (bars ? 9 : 19) * k, fs, look.text, num: true, at: At.center, halo: look.panel);
    }
    final date = fmtDate(d.s, p.at);
    if (date == prev || (x.points.length - 1 - i) % everyDate != 0) continue;
    ink(c, date, xOf(i), floor + fs * 1.25, fs * .86, look.muted, num: true, at: At.center);
    prev = date;
  }

  // सीमाओं के नाम दाएँ खाने में; पास-पास हों तो ऊपर-नीचे सरकते हैं
  final block = fs * 2.25;
  final order = [...x.refs]..sort((a, b) => yOf(a.value).compareTo(yOf(b.value)));
  final ys = [for (final f in order) (yOf(f.value) - block / 2).clamp(r.top, floor - block + fs * .4)];
  for (var i = 1; i < ys.length; i++) {
    ys[i] = math.max(ys[i], ys[i - 1] + block);
  }
  if (ys.length > 1 && ys.last > floor - block + fs * .4) {
    ys.last = floor - block + fs * .4;
    for (var i = ys.length - 2; i >= 0; i--) {
      ys[i] = math.min(ys[i], ys[i + 1] - block);
    }
  }
  for (final (i, f) in order.indexed) {
    final color = f.full ? look.refFull : look.refPass;
    ink(c, f.name, right + 14 * k, ys[i] + fs * .85, fs * .86, color, max: gutter - 14 * k);
    ink(c, f.label, right + 14 * k, ys[i] + fs * 1.95, fs, color, num: true, max: gutter - 14 * k);
  }
}

/// ग्राफ़ के शीर्षक के दाईं ओर की छोटी कुंजी।
String? chartHint(ReportInput d, ReportSeries x) => !x.enough
    ? null
    : x.lowerIsBetter
        ? d.s.t('rp_up_better')
        : (x.metric == null && x.grades.contains(Grade.fail) ? d.s.t('rp_red_fail') : null);
