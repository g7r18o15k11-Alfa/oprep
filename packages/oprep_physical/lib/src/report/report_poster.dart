import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../format.dart';
import '../pet_engine.dart';
import 'report_data.dart';
import 'report_paint.dart';

const reportPosterWidth = 1080, reportPosterHeight = 1920;

/// WhatsApp-स्टेटस के नाप का पोस्टर (1080×1920)। बनाने वाला image को dispose करे।
Future<ui.Image> renderReportPoster(ReportInput d) => drawReport(reportPosterWidth, reportPosterHeight, (c, size) => _poster(c, size, d));

const _l = 60.0, _r = 1020.0, _w = _r - _l;

void _poster(Canvas c, Size size, ReportInput d) {
  const look = ReportLook.poster;
  final s = d.s;
  final page = Offset.zero & size;
  c.drawRect(page, grad(page, ReportLook.posterBg));
  // बहुत हल्की तिरछी धारियाँ
  for (var x = -700.0; x < size.width; x += 62) {
    c.drawLine(Offset(x, 0), Offset(x + 700, size.height), stroke(const Color(0x0AFFFFFF), 1.5));
  }

  // शीर्ष: सुनहरी तिरछी पट्टी
  const band = Rect.fromLTWH(0, 0, 750, 186);
  c.drawPath(
      Path()
        ..lineTo(750, 0)
        ..lineTo(690, 186)
        ..lineTo(0, 186)
        ..close(),
      grad(band, ReportLook.goldBand));
  ink(c, 'ALFA ACADEMY', _l, 142, 78, ReportLook.onGold, num: true, max: 596);
  ink(c, s.t('rp_app'), _r, 140, 48, ReportLook.goldText, at: At.right, max: 280);

  ink(c, s.t('rp_title'), _l, 266, 42, look.accent, max: _w);
  final exam = examName(s, d.exam);
  if (d.studentName.isEmpty) {
    ink(c, exam, _l, 362, 82, look.text, max: _w);
    ink(c, d.who, _l, 440, 48, ReportLook.goldText, max: _w);
  } else {
    ink(c, d.studentName, _l, 362, 86, look.text, max: _w);
    ink(c, [exam, if (d.who.isNotEmpty) d.who].join(' · '), _l, 440, 48, ReportLook.goldText, max: _w);
  }

  // बड़ा नतीजा
  final st = d.status, color = look.grade(st.grade);
  const heroTop = 482.0;
  final hero = Rect.fromLTRB(_l, heroTop, _r, st.note == null ? 688 : 748);
  c.drawRect(hero, grad(hero, ReportLook.heroBg));
  c.drawRect(Rect.fromLTWH(_l, heroTop, 9, hero.height), fill(look.gold));
  var x = _l + 42;
  if (d.hasTotal) {
    x += ink(c, st.text, x, 646, 184, st.grade == Grade.fail ? look.fail : look.gold, num: true) + 18;
    ink(c, s.t('rp_total_est'), x + 4, 556, 36, look.muted, weight: FontWeight.w600);
    ink(c, s.f('rp_of_marks', {'max': d.log.rules.maxTotal}), x, 644, 62, look.text, num: true, max: 660 - x);
  } else {
    ink(c, s.t('rp_now_est'), x, 540, 36, look.muted, weight: FontWeight.w600, max: 540);
    ink(c, st.text, x, 654, 118, color, max: 540);
  }
  final best = d.bestTotal;
  final (label, value) = d.log.rules.scored && best != null ? (s.t('rp_best_ever'), s.f('marks_d', {'d': best})) : (s.t('rp_days'), '${d.practiceDays}');
  ink(c, label, _r - 34, d.hasTotal ? 556 : 540, 36, look.muted, weight: FontWeight.w600, at: At.right, max: 310);
  ink(c, value, _r - 34, 638, 62, look.good, num: true, at: At.right, max: 310);
  if (st.note != null) ink(c, st.note!, _l + 42, 722, 36, st.grade == Grade.fail ? look.fail : look.gold, max: _w - 76);

  // तालिका
  final events = d.log.standing.events;
  final head = hero.bottom + 58;
  const newX = 520.0, bestX = 730.0;
  ink(c, s.t('rp_from_new'), _l + 10, head, 28, look.muted, weight: FontWeight.w600, max: 300);
  ink(c, s.t('rp_new'), newX, head, 34, look.muted, weight: FontWeight.w600, at: At.center, max: 200);
  ink(c, s.t('rp_best'), bestX, head, 34, look.muted, weight: FontWeight.w600, at: At.center, max: 200);
  ink(c, s.t(d.log.rules.scored ? 'rp_marks_est' : 'rp_result_est'), _r - 10, head, 34, look.muted, weight: FontWeight.w600, at: At.right, max: 180);
  final rowH = switch (events.length) { 1 => 104.0, 2 => 92.0, 3 => 82.0, _ => 74.0 };
  var y = head + 24;
  for (final e in events) {
    c.drawLine(Offset(_l, y), Offset(_r, y), stroke(look.line, 2));
    final base = y + rowH / 2 + 16;
    ink(c, eventName(s, e.event), _l + 10, base, 46, look.text, max: 330);
    if (!e.rule.boolean) {
      final b = d.log.best(e.event);
      ink(c, d.value(e.event, e.value), newX, base, 46, e.entered ? look.text : look.muted, num: true, at: At.center, max: 200);
      ink(c, d.value(e.event, b), bestX, base, 46, look.grade(gradeOf(PetEngine.scoreEvent(e.rule, b))), num: true, at: At.center, max: 200);
    }
    ink(c, d.verdict(e), _r - 10, base, 46, look.grade(gradeOf(e)), num: true, at: At.right, max: 190);
    y += rowH;
  }

  // ग्राफ़
  final series = d.series(d.mainMetric, max: 12);
  final panel = Rect.fromLTRB(_l, y + 22, _r, 1568);
  c.drawRect(panel, fill(look.panel));
  c.drawRect(panel, stroke(look.line, 2));
  final hint = chartHint(d, series);
  final title = s.t(series.metric == null ? 'rp_total_prog' : 'rp_run_prog');
  ink(c, title, panel.left + 30, panel.top + 52, 36, look.muted, max: hint == null ? 880 : 590);
  if (hint != null) ink(c, hint, panel.right - 30, panel.top + 52, 30, look.muted, weight: FontWeight.w600, at: At.right, max: 270);
  paintChart(c, Rect.fromLTRB(panel.left + 30, panel.top + 74, panel.right - 14, panel.bottom - 14), d, series, look, bars: true, k: 1.32);

  watermark(c, size, look.water);

  // एक वाक्य और सीमा
  final (line, dir) = series.change ?? (s.f('rp_n_done', {'n': d.practiceDays}), 1);
  ink(c, line, size.width / 2, 1637, 56, switch (dir) { 1 => look.good, 0 => look.text, _ => look.refPass }, at: At.center, max: _w);
  ink(c, s.t('rp_disclaimer'), size.width / 2, 1698, 36, look.text, weight: FontWeight.w600, at: At.center, max: _w);

  // नीचे की पट्टी
  c.drawRect(Rect.fromLTRB(0, 1732, size.width, size.height), fill(ReportLook.night));
  c.drawRect(Rect.fromLTRB(0, 1732, size.width, 1738), fill(look.gold));
  ink(c, s.t('rp_cta'), _l, 1812, 48, look.text, max: 620);
  ink(c, 'alfaacademy.in', _l, 1874, 50, look.gold, num: true);
  ink(c, d.dateText, _r, 1872, 40, look.muted, num: true, at: At.right, max: 320);
}
