import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../format.dart';
import '../pet_engine.dart';
import 'report_data.dart';
import 'report_paint.dart';

const reportPageWidth = 1240, reportPageHeight = 1754;

/// A4 PDF के पन्ने (हर एक 1240×1754 का चित्र): पहला = सार और ग्राफ़, दूसरा (अभ्यास हो तो) = तारीख़वार सूची।
/// बनाने वाला हर image को dispose करे।
Future<List<ui.Image>> renderReportPages(ReportInput d) async {
  final of = d.log.hasData ? 2 : 1;
  final out = <ui.Image>[];
  for (var n = 1; n <= of; n++) {
    out.add(await drawReport(reportPageWidth, reportPageHeight, (c, size) {
      c.drawRect(Offset.zero & size, fill(ReportLook.white));
      final top = _frame(c, size, d, n, of);
      n == 1 ? _summary(c, d, top) : _sessions(c, d, top);
      watermark(c, size, _look.water);
    }));
  }
  return out;
}

const _look = ReportLook.paper;
const _l = 68.0, _r = 1172.0, _w = _r - _l;

/// मुख्य भाग यहाँ तक; इसके नीचे अनुमान की सूचना और पाद-पट्टी।
const _bottom = 1610.0;

/// शीर्ष और पाद; मुख्य भाग की शुरुआत लौटाता है।
double _frame(Canvas c, Size size, ReportInput d, int page, int of) {
  final s = d.s;
  c.drawRect(Rect.fromLTWH(0, 0, size.width, 132), fill(ReportLook.night));
  c.drawRect(Rect.fromLTWH(0, 132, size.width, 9), fill(ReportLook.goldBand[1]));
  ink(c, 'ALFA ACADEMY', _l, 86, 54, ReportLook.poster.gold, num: true, spacing: 1);
  ink(c, s.t('rp_app'), _r, 84, 34, ReportLook.white, at: At.right);

  final exam = examName(s, d.exam);
  if (d.studentName.isEmpty) {
    ink(c, exam, _l, 218, 46, _look.text, max: _w);
  } else {
    ink(c, d.studentName, _l, 218, 46, _look.text, max: 560);
    ink(c, exam, _r, 218, 42, _look.gold, at: At.right, max: 510);
  }
  ink(c, d.who, _l, 262, 26, _look.muted, weight: FontWeight.w600, max: 400);
  ink(c, '${s.t('rp_title')} · ${d.dateText}', _r, 262, 26, _look.muted, weight: FontWeight.w600, at: At.right, max: 660);
  c.drawLine(const Offset(_l, 288), const Offset(_r, 288), stroke(_look.line, 2));

  ink(c, s.t('rp_disclaimer'), size.width / 2, 1650, 27, _look.text, at: At.center, max: _w);
  c.drawRect(const Rect.fromLTWH(_l, 1674, _w, 3), fill(ReportLook.goldBand[1]));
  final w = ink(c, '${s.t('rp_cta')} · ', _l, 1716, 26, _look.muted, weight: FontWeight.w600);
  ink(c, 'alfaacademy.in', _l + w, 1716, 26, _look.accent, num: true);
  ink(c, s.f('rp_page', {'n': page, 'of': of}), _r, 1716, 26, _look.muted, weight: FontWeight.w600, at: At.right);
  return 288;
}

// ------------------------------------------------------------ पेज 1

void _summary(Canvas c, ReportInput d, double top) {
  final s = d.s, st = d.status, events = d.log.standing.events;
  ink(c, s.t('rp_now'), _l, top + 42, 27, _look.text, max: _w);

  // सार के डिब्बे
  const gap = 14.0, tileH = 172.0;
  final tileTop = top + 62, n = events.length + 1, tw = (_w - gap * (n - 1)) / n;
  void tile(int i, String name, String big, Color color, String a, String b, Color bColor) {
    final r = Rect.fromLTWH(_l + i * (tw + gap), tileTop, tw, tileH);
    c.drawRect(r, stroke(_look.line, 2));
    c.drawRect(Rect.fromLTWH(r.left - 1, r.top - 1, r.width + 2, 7), fill(ReportLook.goldBand[1]));
    final x = r.left + 18, max = r.width - 32;
    ink(c, name, x, r.top + 40, 25, _look.muted, weight: FontWeight.w600, max: max);
    ink(c, big, x, r.top + 88, 42, color, num: true, max: max);
    ink(c, a, x, r.top + 122, 23, _look.muted, weight: FontWeight.w600, max: max);
    ink(c, b, x, r.top + 153, 24, bColor, max: max);
  }

  final best = d.bestTotal;
  tile(
    0,
    s.t(d.log.rules.scored ? 'rp_total_est' : 'rp_result_est'),
    d.hasTotal ? '${st.text}/${d.log.rules.maxTotal}' : st.text,
    _look.grade(st.grade),
    best == null ? '${s.t('rp_days')}: ${d.practiceDays}' : s.f('rp_best_v', {'v': '$best'}),
    st.note ?? '',
    st.grade == Grade.fail ? _look.fail : _look.gold,
  );
  for (final (i, e) in events.indexed) {
    final b = e.rule.boolean ? null : d.log.best(e.event);
    final verdict = !e.entered
        ? s.t('not_set')
        : e.passed && e.rule.scored
            ? '${e.marks}/${s.f('marks_d', {'d': e.maxMarks})}'
            : d.verdict(e);
    tile(
      i + 1,
      eventName(s, e.event),
      e.rule.boolean ? d.verdict(e) : d.value(e.event, e.value),
      e.entered ? _look.text : _look.muted,
      b == null ? '' : s.f('rp_best_v', {'v': d.value(e.event, b)}),
      e.rule.boolean && e.entered ? '' : verdict,
      _look.grade(gradeOf(e)),
    );
  }

  // ग्राफ़: एक पंक्ति में दो; अकेला बचा हुआ पूरी चौड़ाई में
  final metrics = d.metrics, rows = (metrics.length / 2).ceil();
  const g = 18.0;
  final start = tileTop + tileH + 22;
  final h = math.min((_bottom - start - g * (rows - 1)) / rows, 620.0);
  for (final (i, m) in metrics.indexed) {
    final alone = i.isEven && i == metrics.length - 1;
    final w = alone ? _w : (_w - g) / 2;
    final r = Rect.fromLTWH(_l + (i.isOdd ? w + g : 0), start + (i ~/ 2) * (h + g), w, h);
    final x = d.series(m, max: alone ? 16 : 8);
    c.drawRect(r, fill(_look.panel));
    c.drawRect(r, stroke(_look.line, 2));
    final hint = chartHint(d, x);
    ink(c, d.metricName(m), r.left + 20, r.top + 40, 27, _look.text, max: r.width - (hint == null ? 40 : 220));
    if (hint != null) ink(c, hint, r.right - 20, r.top + 40, 22, _look.muted, weight: FontWeight.w600, at: At.right, max: 170);
    paintChart(c, Rect.fromLTRB(r.left + 20, r.top + 54, r.right - 8, r.bottom - 54), d, x, _look, bars: m == null, k: .84);
    if (x.change case (final line, final dir)) {
      ink(c, line, r.left + 20, r.bottom - 22, 26, switch (dir) { 1 => _look.good, 0 => _look.text, _ => _look.fail }, max: r.width - 40);
    }
  }
}

// ------------------------------------------------------------ पेज 2

void _sessions(Canvas c, ReportInput d, double top) {
  final s = d.s, rules = d.log.rules, events = rules.events, all = d.rows;
  const rowH = 46.0, leftRow = 42.0;
  final headBase = top + 104, tableTop = headBase + 20;
  // नीचे "कहाँ कितना बाकी" की जगह पहले से अलग; बची जगह में जितनी पंक्तियाँ आएँ
  final leftH = 62 + leftRow * events.length;
  final cap = ((_bottom - leftH - 34 - tableTop) / rowH).floor();
  final rows = all.take(cap).toList();
  ink(c, all.length > cap ? s.f('rp_last_n', {'n': rows.length}) : s.t('rp_sessions'), _l, top + 46, 32, _look.text, max: 700);
  ink(c, s.t(rules.scored ? 'rp_table_note' : 'rp_table_note_pf'), _r, top + 46, 24, _look.muted, weight: FontWeight.w600, at: At.right, max: 380);

  const dateW = 140.0;
  final totalW = rules.scored ? 120.0 : 0.0;
  final colW = (_w - dateW - totalW) / events.length;
  double colX(int i) => _l + dateW + colW * (i + .5);
  c.drawRect(Rect.fromLTRB(_l, headBase - 32, _r, tableTop), fill(ReportLook.night));
  ink(c, s.t('rp_date'), _l + 14, headBase, 24, ReportLook.white);
  for (final (i, r) in events.indexed) {
    ink(c, eventName(s, r.event), colX(i), headBase, 24, ReportLook.white, at: At.center, max: colW - 14);
  }
  if (rules.scored) ink(c, s.t('g_total'), _r - 14, headBase, 24, ReportLook.goldText, at: At.right, max: totalW - 20);
  for (final (n, row) in rows.indexed) {
    final y = tableTop + n * rowH, base = y + 32;
    if (n.isOdd) c.drawRect(Rect.fromLTWH(_l, y, _w, rowH), fill(ReportLook.rowBand));
    ink(c, row.day.year == d.date.year ? fmtDate(s, row.day) : '${fmtDate(s, row.day)} ${row.day.year}', _l + 14, base, 25, _look.text, num: true, max: dateW - 20);
    for (final (i, r) in events.indexed) {
      final v = row.values[r.event];
      if (v == null) {
        ink(c, '–', colX(i), base, 25, _look.muted, at: At.center);
        continue;
      }
      final sc = PetEngine.scoreEvent(r, v), color = _look.grade(gradeOf(sc));
      final verdict = sc.passed && r.scored ? '${sc.marks}' : d.verdict(sc);
      if (r.boolean) {
        ink(c, verdict, colX(i), base, 25, color, at: At.center, max: colW - 14);
        continue;
      }
      // नाप दाएँ सिरे से, अंक बाएँ सिरे से: बिंदु सब पंक्तियों में सीध में
      final mid = colX(i) + colW * .06;
      ink(c, d.value(r.event, v), mid - 12, base, 26, _look.text, num: true, at: At.right, max: colW * .5);
      ink(c, '·', mid, base, 26, _look.muted, at: At.center);
      ink(c, verdict, mid + 12, base, 25, color, num: true, max: colW * .36);
    }
    if (rules.scored) {
      ink(c, row.total == null ? '–' : '${row.total}', _r - 14, base, 27, row.total == null ? _look.muted : (row.failed ? _look.fail : _look.text), num: true, at: At.right);
    }
  }
  final end = tableTop + rows.length * rowH;
  c.drawRect(Rect.fromLTRB(_l, headBase - 32, _r, end), stroke(_look.line, 2));

  final y0 = end + 34;
  ink(c, s.t('rp_left'), _l, y0 + 28, 32, _look.text, max: _w);
  for (final (i, e) in d.log.standing.events.indexed) {
    final base = y0 + 62 + leftRow * i + 22;
    c.drawRect(Rect.fromLTWH(_l, base - 19, 7, 23), fill(_look.grade(gradeOf(e))));
    ink(c, eventName(s, e.event), _l + 22, base, 27, _look.text, max: 270);
    ink(c, d.goal(e), _l + 310, base, 27, _look.muted, weight: FontWeight.w600, max: _w - 310);
  }
}
