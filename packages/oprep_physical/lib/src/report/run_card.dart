// एक दौड़ का नतीजा एक चित्र में (1080×1920): प्रगति रिपोर्ट वाले पोस्टर का ही रूप-रंग। सब आँकड़े सहेजी दौड़ से; जो नहीं है, वह लिखा नहीं जाता।

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../physical_log.dart' show sameRunDistance;
import '../run_target.dart';
import '../run_tracker.dart' show splitDurations;
import '../screens/band_boxes.dart' show runBandIndex, runBands;
import '../screens/run_live_view.dart' show runTargetLine;
import '../screens/run_watch_screen.dart' show bestExamTimeMs;
import '../strings.dart';
import '../widgets/route_map.dart';
import 'report_data.dart' show gradeOf;
import 'report_paint.dart';
import 'report_poster.dart' show reportPosterHeight, reportPosterWidth;

/// [run] के नतीजे का चित्र। [history] से केवल इससे पहले की दौड़ें गिनी जाती हैं ("पिछली सबसे अच्छी से…")।
/// [showGender] false = "पुरुष/महिला" न लिखें। बनाने वाला image को dispose करे।
Future<ui.Image> buildRunCard({
  required RunSession run,
  List<RunSession> history = const [],
  String studentName = '',
  String lang = 'hi',
  bool showGender = true,
}) =>
    drawReport(reportPosterWidth, reportPosterHeight, (c, size) => _RunCard(c, size, _RunFacts(run, history, studentName, lang, showGender)).paint());

/// लैप-तालिका की एक पंक्ति।
class _Lap {
  const _Lap(this.name, this.meters, this.ms, {this.full = true});
  final String name;
  final double meters;
  final int ms;

  /// false = आख़िरी अधूरा टुकड़ा
  final bool full;
}

/// चित्र में लिखी जाने वाली हर बात, दौड़ के आँकड़ों से।
class _RunFacts {
  _RunFacts(this.run, List<RunSession> history, String name, String lang, this.showGender)
      : s = PStrings(lang),
        name = name.replaceAll(RegExp(r'\s+'), ' ').trim() {
    // दौड़ में क्षेत्र सहेजा नहीं जाता; दूरी से पता चलता है (SSC GD लद्दाख की दूरी अलग है)
    if (run.kind == RunKind.test) for (final r in PetRegion.values) {
      final x = PetEngine.rules(run.exam, run.gender, region: r).run;
      if (rule == null && sameRunDistance(run.targetMeters, x?.distanceMeters)) {
        rule = x;
        region = r;
      }
    }
    final rl = rule;
    if (rl != null) {
      target = RunTarget.pick(run.exam, run.gender, rl, run.targetSec);
      if (finished) score = PetEngine.scoreEvent(rl, run.targetTimeMs! / 1000);
    }
    final mine = [for (final x in {...history, run}) if (x.counts && x.exam == run.exam && x.gender == run.gender && x.reachedTarget && !x.startedAt.isAfter(run.startedAt)) x];
    final best = bestExamTimeMs(mine, run.exam, run.gender, run.targetMeters);
    if (best != null) record = s.f('rc_record', {'n': {for (final x in mine) x.startedAt}.length, 't': fmtClock(best ~/ 1000)});
    if (finished) {
      final before = [for (final x in history) if (x.startedAt.isBefore(run.startedAt)) x];
      previousBest = bestExamTimeMs(before, run.exam, run.gender, run.targetMeters);
    }
  }

  final RunSession run;
  final PStrings s;
  final String name;
  final bool showGender;
  EventRule? rule;
  PetRegion region = PetRegion.general;
  RunTarget? target;

  /// null = परीक्षा की दूरी पूरी नहीं हुई (तब अंक भी नहीं)
  EventScore? score;
  int? previousBest;

  /// All runs of this exam up to this one.
  String? record;

  bool get finished => run.reachedTarget && run.targetTimeMs != null;
  int get timeMs => finished ? run.targetTimeMs! : run.elapsedMs;

  /// "1 मील"
  String get distanceName => rule?.implementKey == null ? fmtDistance(s, run.targetMeters) : s.t(rule!.implementKey!).split(' (').first;

  String get who => [
        if (showGender) s.t('gender_${run.gender.id}'),
        if (region != PetRegion.general) s.t('region_short_${region.id}'),
        distanceName,
      ].join(' · ');

  String get when {
    final d = run.startedAt, h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '${fmtDate(s, d)} ${d.year} · $h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
  }

  /// पुरानी सहेजी दौड़ों में 400 मीटर के लैप नहीं हैं, केवल कि.मी. के
  late final bool byKm = run.lapsMs.isEmpty && run.splitsMs.isNotEmpty;

  late final List<_Lap> laps = () {
    final at = byKm ? run.splitsMs : run.lapsMs, m = byKm ? run.splitMeters : RunTarget.lapMeters;
    final rest = run.distanceMeters - at.length * m;
    return [
      for (final (i, ms) in splitDurations(at).indexed) _Lap(s.f(byKm ? 'split_n' : 'rw_lap_n', {'n': i + 1}), m, ms),
      if (rest > 20) _Lap('+${fmtDistance(s, rest)}', rest, run.elapsedMs - (at.isEmpty ? 0 : at.last), full: false),
    ];
  }();

  /// 100 मीटर से छोटा टुकड़ा परखने लायक नहीं (GPS की चूक ज़्यादा)
  PaceZone? zone(_Lap x) => target == null || x.meters < 100 ? null : target!.zone(x.ms, x.meters);

  /// "72 से" (लक्ष्य की पट्टी भी सेकंड में है); लंबे टुकड़े 6:15
  String lapTime(_Lap x, {bool short = false}) =>
      x.meters > RunTarget.lapMeters || x.ms >= 600000 ? fmtClock(x.ms / 1000) : (short ? '${x.ms ~/ 1000}' : s.f('rw_t_sec', {'x': x.ms ~/ 1000}));

  /// (नाम, मान, रंग)
  List<(String, String, Color)> stats(ReportLook look) {
    final full = [for (final x in laps) if (x.full) x];
    final out = [(s.t('pace_avg'), fmtPace(s, run.paceSecPerKm), look.text)];
    if (full.length > 1) {
      final fast = full.reduce((a, b) => b.ms < a.ms ? b : a), slow = full.reduce((a, b) => b.ms > a.ms ? b : a);
      String at(_Lap x) => '${lapTime(x)} · ${x.name}';
      out
        ..add((s.t(byKm ? 'rc_fast_km' : 'rc_fast_lap'), at(fast), look.good))
        ..add((s.t(byKm ? 'rc_slow_km' : 'rc_slow_lap'), at(slow), look.text));
    } else {
      out.add((s.t('rc_dist'), fmtDistance(s, run.distanceMeters), look.text));
    }
    if (previousBest case final p?) {
      final d = p - timeMs, x = (d.abs() / 1000).round();
      out.add((s.t('rc_vs_best'), x == 0 ? s.t('rc_same') : s.f(d > 0 ? 'rc_faster' : 'rc_slower', {'x': x}), d > 0 ? look.gold : look.muted));
    }
    return out;
  }
}

class _RunCard {
  _RunCard(this.c, this.size, this.d);
  final Canvas c;
  final Size size;
  final _RunFacts d;

  static const look = ReportLook.poster;
  static const _l = posterLeft, _r = posterRight, _w = _r - _l;
  PStrings get s => d.s;

  void paint() {
    posterHead(c, size, s.t('pc_title'));
    _names();
    _hero(const Rect.fromLTRB(_l, 430, _r, 684));
    final rule = d.rule;
    if (rule != null) _bands(rule, 704);

    const top = 850.0, bottom = 1574.0;
    final shape = RouteShape.of(d.run.route, meters: d.run.routeMeters);
    final stats = d.stats(look);
    if (shape.drawable && d.laps.isNotEmpty) {
      final y = _lapTable(top) + 26;
      _route(Rect.fromLTRB(_l, y, 664, bottom), shape);
      _tiles(const Rect.fromLTRB(684, 0, _r, 0).translate(0, y), bottom - y, stats, across: false);
    } else {
      const tiles = 118.0;
      _lapChart(const Rect.fromLTRB(_l, top, _r, bottom - tiles - 20));
      _tiles(const Rect.fromLTRB(_l, bottom - tiles, _r, bottom - tiles), tiles, stats, across: true);
    }

    watermark(c, size, look.water);
    if (d.record case final x?) goldInk(c, x, size.width / 2, 1626, 40, max: _w);
    ink(c, '${s.t('rc_note_1')} · ${s.t('rc_note_2')}', size.width / 2, 1674, 27, look.muted, weight: FontWeight.w600, at: At.center, max: _w);
    posterFoot(c, size, cta: s.t('rp_cta'), date: '');
  }

  void _names() {
    ink(c, s.t('rc_title'), _l, 254, 40, look.accent, max: 440);
    ink(c, d.when, _r, 254, 34, look.muted, num: true, at: At.right, max: 500);
    final exam = examName(s, d.run.exam);
    if (d.name.isEmpty) {
      ink(c, exam, _l, 337, 78, look.text, max: _w);
      ink(c, d.who, _l, 400, 44, ReportLook.goldText, max: _w);
    } else {
      ink(c, d.name, _l, 337, 78, look.text, max: _w);
      ink(c, '$exam · ${d.who}', _l, 400, 44, ReportLook.goldText, max: _w);
    }
  }

  void _hero(Rect r) {
    c.drawRect(r, grad(r, ReportLook.heroBg));
    c.drawRect(Rect.fromLTWH(r.left, r.top, 9, r.height), fill(look.gold));
    const split = 688.0;
    c.drawLine(Offset(split + 12, r.top + 34), Offset(split - 12, r.bottom - 34), stroke(look.line, 3));

    // समय: सबसे बड़ा
    final x = r.left + 40, base = r.bottom - 46;
    ink(c, d.finished ? s.f('finish_time', {'dist': d.distanceName}) : s.t('rc_time'), x, r.top + 52, 34, look.muted, weight: FontWeight.w600, max: 540);
    final clock = fmtClock(d.timeMs ~/ 1000), millis = fmtMillis(d.timeMs);
    const big = 196.0, small = 88.0;
    final k = math.min(1.0, 556 / (inkWidth(clock, big) + inkWidth(millis, small) + 4));
    final w = ink(c, clock, x, base, big * k, look.text, num: true);
    ink(c, millis, x + w + 4, base, small * k, look.muted, num: true);

    // नतीजा: दूसरा सबसे बड़ा
    const left = split + 34, right = _r - 30, room = right - left;
    void side(String label, String value, String? sub, Color color, {Color? labelColor}) {
      ink(c, label, right, r.top + 52, 34, labelColor ?? look.muted, weight: FontWeight.w600, at: At.right, max: room);
      ink(c, value, right, r.top + 154, 104, color, num: true, at: At.right, max: room);
      if (sub != null) ink(c, sub, right, base, 32, look.muted, weight: FontWeight.w600, at: At.right, max: room);
    }

    final sc = d.score;
    if (!d.finished) {
      side(s.t('rc_short'), fmtDistance(s, d.run.distanceMeters), s.f('rc_of_dist', {'d': d.distanceName}), look.text, labelColor: look.refPass);
    } else if (sc == null) {
      side(s.t('rc_dist'), fmtDistance(s, d.run.distanceMeters), null, look.text);
    } else if (!sc.passed) {
      side(s.t('rc_result'), s.f('rc_late', {'x': sc.tip!.delta}), s.f('rc_limit', {'t': fmtClock(sc.rule.passBand.limit)}), look.fail);
    } else if (sc.rule.scored) {
      ink(c, s.t('rc_result'), right, r.top + 52, 34, look.muted, weight: FontWeight.w600, at: At.right, max: room);
      final of = s.f('rp_of_marks', {'max': sc.maxMarks}), marks = '${sc.marks}';
      const m = 150.0, o = 50.0;
      final f = math.min(1.0, room / (inkWidth(marks, m) + inkWidth(of, o) + 8));
      final w = ink(c, of, right, base, o * f, look.text, num: true, at: At.right);
      ink(c, marks, right - w - 8, base, m * f, look.grade(gradeOf(sc)), num: true, at: At.right);
    } else {
      side(s.t('rc_result'), s.t('pass'), sc.tip == null ? null : s.f('tip_run_margin', {'d': sc.tip!.delta}), look.good);
    }
  }

  Path _cut(Rect r, double k) => Path()
    ..addPolygon([Offset(r.left + k, r.top), r.topRight, Offset(r.right, r.bottom - k), Offset(r.right - k, r.bottom), r.bottomLeft, Offset(r.left, r.top + k)], true);

  /// परीक्षा के समय → अंक के डिब्बे, मिला हुआ जलता है (RunBandBoxes जैसा)।
  void _bands(EventRule rule, double top) {
    final bands = runBands(s, rule), lit = d.score == null ? null : runBandIndex(d.score!);
    const gap = 12.0, h = 118.0;
    final w = (_w - gap * (bands.length - 1)) / bands.length;
    for (final (i, b) in bands.indexed) {
      final r = Rect.fromLTWH(_l + i * (w + gap), top, w, h), on = i == lit;
      final path = _cut(r, 14);
      c.drawPath(path, !on ? fill(look.panel) : (b.fail ? fill(const Color(0xFFC62828)) : grad(r, ReportLook.goldBand)));
      if (!on) c.drawPath(path, stroke(look.line, 2.5));
      final fg = !on ? look.muted : (b.fail ? ReportLook.white : ReportLook.onGold);
      ink(c, b.limitText, r.center.dx, top + 47, 31, fg, num: true, at: At.center, max: w - 20);
      ink(c, b.result, r.center.dx, top + 95, 41, on ? fg : (lit == null ? look.text : look.muted), num: true, at: At.center, max: w - 20);
    }
  }

  Color _zoneColor(PaceZone? z) => switch (z) { PaceZone.inside => look.good, PaceZone.faster => look.gold, PaceZone.slower => look.fail, null => look.muted };
  String _zoneWord(PaceZone? z) => switch (z) { PaceZone.inside => s.t('rw_lap_in'), PaceZone.faster => s.t('rw_lap_fast'), PaceZone.slower => s.t('rw_lap_slow'), null => '' };

  /// लक्ष्य की पट्टी का निशान: डंडी पर हल्का खाना, दोनों सिरों पर रेखा।
  void _mark(Rect r, {required bool upright}) {
    c.drawRect(r, fill(look.accent.withValues(alpha: .28)));
    final p = stroke(look.accent, 3);
    if (upright) {
      c
        ..drawLine(r.topLeft, r.bottomLeft, p)
        ..drawLine(r.topRight, r.bottomRight, p);
    } else {
      c
        ..drawLine(r.topLeft, r.topRight, p)
        ..drawLine(r.bottomLeft, r.bottomRight, p);
    }
  }

  void _lapHead(double base, {double inset = 0}) {
    ink(c, s.t(d.byKm ? 'rc_kms' : 'rc_laps'), _l + inset, base, 36, look.text, max: 420);
    if (d.target case final t? when d.laps.isNotEmpty) {
      final w = ink(c, runTargetLine(s, t), _r - inset, base, 32, look.accent, weight: FontWeight.w600, at: At.right, max: 440);
      _mark(Rect.fromLTWH(_r - inset - w - 40, base - 24, 22, 26), upright: true);
    }
  }

  /// सबसे लंबी डंडी कितने ms की: लैप और लक्ष्य की पट्टी, दोनों समाएँ।
  double get _longest => [
        for (final x in d.laps) x.ms.toDouble(),
        for (final x in d.laps) if (d.zone(x) != null) d.target!.evenSec(x.meters) * 1000,
      ].reduce(math.max);

  /// 6 से ज़्यादा लैप दो खानों में। नीचे का किनारा लौटाता है।
  double _lapTable(double top) {
    _lapHead(top + 34);
    final laps = d.laps, cols = laps.length > 6 ? 2 : 1, rows = (laps.length / cols).ceil();
    final h = switch (rows) { <= 2 => 76.0, <= 4 => 62.0, 5 => 54.0, _ => 46.0 };
    const gutter = 44.0;
    final w = (_w - gutter * (cols - 1)) / cols, longest = _longest;
    final y0 = top + 56;
    final fs = math.min(38.0, h * .66);
    for (final (i, x) in laps.indexed) {
      final left = _l + (i ~/ rows) * (w + gutter), y = y0 + (i % rows) * h, mid = y + h / 2, base = mid + fs * .34;
      if (i % rows > 0) c.drawLine(Offset(left, y), Offset(left + w, y), stroke(look.line, 1.5));
      final z = d.zone(x), color = _zoneColor(z);
      final nameW = cols == 1 ? 150.0 : 92.0, timeW = cols == 1 ? 140.0 : 114.0, wordW = cols == 1 ? 110.0 : 72.0;
      ink(c, x.name, left, base, fs * .92, look.text, max: nameW - 10);
      ink(c, _zoneWord(z), left + w, base, fs * .84, color, weight: FontWeight.w600, at: At.right, max: wordW - 8);
      ink(c, d.lapTime(x), left + w - wordW - 10, base, fs, look.text, num: true, at: At.right, max: timeW - 16);
      final bar = Rect.fromLTRB(left + nameW, mid - h * .24, left + w - wordW - timeW, mid + h * .24);
      double at(double ms) => bar.width * ms / longest;
      c.drawRect(bar, fill(look.line.withValues(alpha: .45)));
      c.drawRect(Rect.fromLTWH(bar.left, bar.top, at(x.ms.toDouble()), bar.height), fill(color));
      if (z != null) {
        final t = d.target!;
        _mark(Rect.fromLTRB(bar.left + at(t.coachSec(x.meters) * 1000), bar.top - 5, bar.left + at(t.evenSec(x.meters) * 1000), bar.bottom + 5), upright: true);
      }
    }
    return y0 + rows * h;
  }

  /// रास्ता न हो तो लैप का बड़ा ग्राफ़: हर लैप एक खड़ी डंडी।
  void _lapChart(Rect r) {
    c.drawRect(r, fill(look.panel));
    c.drawRect(r, stroke(look.line, 2));
    _lapHead(r.top + 58, inset: 30);
    if (d.laps.isEmpty) {
      ink(c, s.t('rc_no_lap'), r.center.dx, r.center.dy + 14, 42, look.muted, at: At.center, max: r.width - 80);
      return;
    }
    final area = Rect.fromLTRB(r.left + 30, r.top + 142, r.right - 30, r.bottom - 100);
    final laps = d.laps, slot = area.width / laps.length, longest = _longest, tight = slot < 110;
    final w = math.min(120.0, slot * .62);
    double y(double ms) => area.bottom - area.height * ms / longest;
    for (final (i, x) in laps.indexed) {
      final cx = area.left + slot * (i + .5), z = d.zone(x), color = _zoneColor(z), top = y(x.ms.toDouble());
      c.drawRect(Rect.fromLTRB(cx - w / 2, top, cx + w / 2, area.bottom), fill(color));
      var above = top;
      if (z != null) {
        final t = d.target!, band = Rect.fromLTRB(cx - w / 2 - slot * .08, y(t.evenSec(x.meters) * 1000), cx + w / 2 + slot * .08, y(t.coachSec(x.meters) * 1000));
        _mark(band, upright: false);
        above = math.min(above, band.top);
      }
      ink(c, d.lapTime(x, short: tight), cx, above - 16, tight ? 32 : 46, look.text, num: true, at: At.center, max: slot - 6);
      ink(c, tight && x.full ? '${i + 1}' : x.name, cx, area.bottom + 40, 32, look.text, at: At.center, max: slot - 6);
      ink(c, _zoneWord(z), cx, area.bottom + 78, 28, color, weight: FontWeight.w600, at: At.center, max: slot - 6);
    }
    c.drawLine(area.bottomLeft, area.bottomRight, stroke(look.muted, 2.5));
  }

  void _route(Rect r, RouteShape shape) {
    const k = 1.6, head = 60.0;
    c.drawRect(r, fill(look.panel));
    final drawing = RouteDrawing(
      shape,
      look: RouteLook(
        page: look.panel,
        grid: look.line.withValues(alpha: .38),
        skipped: look.muted.withValues(alpha: .5),
        glow: look.gold,
        edge: ReportLook.goldBand.last,
        line: ReportLook.goldBand.first,
        text: look.text,
        start: look.good,
        arrow: look.gold,
      ),
      top: head / k,
      lapsOnly: true,
      north: s.t('rm_north'),
      scaleLabel: (m) => m < 1000 ? '${m.round()} ${s.t('m')}' : '${(m / 1000).round()} ${s.t('km')}',
    );
    final size = r.size / k;
    c
      ..save()
      ..clipRect(r)
      ..translate(r.left, r.top)
      ..scale(k);
    drawing.paint(c, size);
    final end = drawing.end(size);
    c
      ..drawCircle(end, 9, fill(look.panel))
      ..drawCircle(end, 7, fill(look.accent))
      ..drawCircle(end, 3, fill(look.panel))
      ..restore();
    c.drawRect(r, stroke(look.line, 2));
    // शीर्षक और निशानों का मतलब
    final base = r.top + 42;
    ink(c, s.t('rm_label'), r.left + 24, base, 32, look.text, max: 300);
    var x = r.right - 24;
    for (final (key, color) in [('rc_end', look.accent), ('rc_start', look.good)]) {
      x -= ink(c, s.t(key), x, base, 28, look.muted, weight: FontWeight.w600, at: At.right, max: 90) + 16;
      c.drawCircle(Offset(x, base - 10), 8, fill(color));
      x -= 28;
    }
  }

  /// औसत रफ़्तार, सबसे तेज़/धीमा लैप, पिछली सबसे अच्छी से फ़र्क़। [across] = एक पंक्ति में, नहीं तो एक के नीचे एक।
  void _tiles(Rect at, double height, List<(String, String, Color)> items, {required bool across}) {
    const gap = 14.0;
    final n = items.length;
    final w = across ? (at.width - gap * (n - 1)) / n : at.width, h = across ? height : (height - gap * (n - 1)) / n;
    for (final (i, (label, value, color)) in items.indexed) {
      final r = Rect.fromLTWH(at.left + (across ? i * (w + gap) : 0), at.top + (across ? 0 : i * (h + gap)), w, h);
      c.drawRect(r, fill(look.panel));
      c.drawRect(r, stroke(look.line, 2));
      c.drawRect(Rect.fromLTWH(r.left, r.top, 5, r.height), fill(color));
      final fs = math.min(44.0, h * .4), mid = r.center.dy;
      ink(c, label, r.left + 24, mid - fs * .2, math.min(29, h * .29), look.muted, weight: FontWeight.w600, max: w - 40);
      ink(c, value, r.left + 24, mid + fs * .88, fs, color, num: true, max: w - 40);
    }
  }
}
