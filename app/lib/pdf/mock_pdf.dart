// मॉक की PDF (निदेशक, 25 दिसं): प्रश्न-पत्र जनरेटर वाले पास हुए ढाँचे पर A4, दो स्तंभ, हर पन्ने पर ALFA ACADEMY वॉटरमार्क;
// पहले प्रश्न, फिर अलग पन्ने से उत्तर-कुंजी और व्याख्या। फ़ोन पर ही बनती है और ऐप की निजी जगह में रहती है:
// कोई दूसरी ऐप, गैलरी या फ़ाइल-मैनेजर उसे नहीं देख सकता। बाहर भेजने/सहेजने/छापने का कोई रास्ता जानबूझकर नहीं है।
import 'package:oprep_style/plain.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart' show sha1;
import 'package:flutter/foundation.dart' show compute, visibleForTesting;
import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

import '../content/models.dart';
import '../content/qlayout.dart';
import '../engine/shuffle.dart' show displayPaper;
import '../widgets/question_body.dart' show optionLine, questionLayout;
import 'pdf_file.dart';

/// एक मॉक की PDF बनाने लायक़ सब कुछ
class MockPdfDoc {
  MockPdfDoc({required this.exam, required this.examName, required this.title, required this.ref, required this.lang, required List<Question> questions, required this.minutes, required this.mark, required this.neg, required this.subjectName, this.note})
      : questions = displayPaper(questions, 'pdf|$ref');
  final String exam, examName, title, ref, lang;
  final List<Question> questions; // विकल्प-क्रम तय: PDF और उसकी कुंजी में हमेशा वही
  final int minutes;
  final double mark, neg;
  final String Function(String subject) subjectName;
  final String? note;
  bool get en => lang == 'en';

  /// पाठ बदले (ऐप का नया संस्करण) तो नई फ़ाइल बने
  String get fileName {
    final h = sha1.convert(utf8.encode('$_layoutVersion|$title|${[for (final q in questions) '${q.id}${q.text(lang)}${q.options(lang)}${q.explanation(lang)}'].join('|')}'));
    return '${ref.replaceAll(RegExp(r'[^A-Za-z0-9-]+'), '_')}_${lang}_${'$h'.substring(0, 10)}.pdf';
  }
}

const _layoutVersion = 4;
const _navy = Duo(0xFF1F3A70, 0xFF1F3A70, 0xFF1457B8), _red = Duo(0xFFB3152A, 0xFFB3152A, 0xFFC02020), _ink = Duo(0xFF16181D, 0xFF16181D, 0xFFFFFFFF), _grey = Duo(0xFF5D6470, 0xFF5D6470, 0xFF56657A), _blue = Duo(0xFF1F4E9E, 0xFF1F4E9E, 0xFF1457B8), _line = Duo(0xFFC9CED8, 0xFFC9CED8, 0xFFD5DCE6);
const _w = 595.28, _h = 841.89, _m = 26.0, _gap = 16.0, _top = 50.0, _bottom = _h - 34;
const _col = (_w - 2 * _m - _gap) / 2;

/// छपाई की बारीकी: 1488 × 2105 पिक्सल (180 dpi); फ़ोन पर ढाई गुना बड़ा करने पर भी साफ़
const mockPdfScale = 2.5;

typedef _Atom = ({double h, void Function(Canvas c, Offset at) paint});

/// एक इकाई (प्रश्न / व्याख्या): स्तंभ के बीच न टूटे, जब तक पूरे स्तंभ से बड़ी न हो
class _Block {
  _Block(this.atoms, {this.gap = 7, this.keepNext = false});
  final List<_Atom> atoms;
  final double gap;

  /// शीर्षक-पट्टी: अगले प्रश्न के बिना स्तंभ के अंत में अकेली न रहे
  final bool keepNext;
  double get h => atoms.fold(0.0, (a, x) => a + x.h);
}

/// न टूटने वाला हाइफ़न (U+2011) Mukta में नहीं: वही रूप सादे हाइफ़न से
InlineSpan _plain(InlineSpan s) => s is! TextSpan ? s : TextSpan(text: s.text?.replaceAll('\u2011', '-'), style: s.style, children: s.children == null ? null : [for (final c in s.children!) _plain(c)]);

TextPainter _tp(InlineSpan s, double w, {TextAlign align = TextAlign.left, int? lines}) =>
    TextPainter(text: _plain(s), textDirection: TextDirection.ltr, textAlign: align, maxLines: lines, ellipsis: lines == null ? null : '…')..layout(maxWidth: w);

/// अंक और रोमन भी Mukta में; जो चिह्न उसमें नहीं (√, ∠, ⁻) वह फ़ोन के अपने फ़ॉन्ट से
double _k = 1;
TextStyle _s(double size, {FontWeight w = FontWeight.w400, Color c = _ink, double h = 1.32}) => TextStyle(fontFamily: 'Mukta', fontFamilyFallback: const ['SpaceGrotesk', 'OPrepSymbols'], fontSize: size * _k, fontWeight: w, color: c, height: h);

_Atom _text(InlineSpan s, double w, {double left = 0, double after = 0}) {
  final p = _tp(s, w - left);
  return (h: p.height + after, paint: (c, at) => p.paint(c, at + Offset(left, 0)));
}

class _Page {
  final List<void Function(Canvas c)> ops = [];
  bool twoColumns = true;
  double columnsFrom = _top;

  /// दोनों स्तंभ मिलाकर कितना भरा (0..1)
  double fill = 1;
}

class MockPdf {
  MockPdf._();

  /// टेस्ट में अस्थायी फ़ोल्डर
  static Directory? debugDir;

  static Future<Directory> _dir() async {
    final d = debugDir ?? Directory('${(await getApplicationSupportDirectory()).path}/mock_pdf');
    await d.create(recursive: true);
    return d;
  }

  /// फ़ोन में इतनी ही PDF रहें; पुरानी हटती हैं और दोबारा दबाने पर बिना इंटरनेट फिर बन जाती हैं
  static const keep = 20;

  static Future<File> fileFor(MockPdfDoc d) async => File('${(await _dir()).path}/${d.fileName}');

  /// बनी हुई हो तो वही, नहीं तो बनाना। [onPage] (बने, कुल)
  static Future<File> build(MockPdfDoc d, {void Function(int done, int total)? onPage}) async {
    final f = await fileFor(d);
    if (PdfPages.open(f) != null) {
      try {
        f.setLastModifiedSync(DateTime.now());
      } catch (_) {}
      return f;
    }
    final pages = _layout(d);
    onPage?.call(0, pages.length);
    final tmp = File('${f.path}.part');
    final pw = (_w * mockPdfScale).round(), ph = (_h * mockPdfScale).round();
    final w = PdfWriter(tmp, pages: pages.length, w: pw, h: ph);
    for (var i = 0; i < pages.length; i++) {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec)..scale(mockPdfScale);
      c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = const Color(0xFFFFFFFF));
      _watermark(c);
      _frame(c, d, pages[i], i + 1, pages.length);
      for (final op in pages[i].ops) {
        op(c);
      }
      final pic = rec.endRecording();
      final img = await pic.toImage(pw, ph);
      final data = await img.toByteData();
      pic.dispose();
      img.dispose();
      w.addPage(await compute(deflateRgb, data!.buffer.asUint8List()));
      onPage?.call(i + 1, pages.length);
    }
    w.close();
    tmp.renameSync(f.path);
    _prune(f);
    return f;
  }

  static void _prune(File last) {
    final all = last.parent.listSync().whereType<File>().where((x) => x.path != last.path).toList()
      ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    for (final x in all.skip(keep - 1)) {
      x.deleteSync();
    }
    // उसी मॉक की पुरानी प्रति (पाठ बदला) या अधूरी फ़ाइल
    final stem = last.path.substring(0, last.path.lastIndexOf('_') + 1);
    for (final x in all.take(keep - 1)) {
      if (x.path.startsWith(stem) || x.path.endsWith('.part')) x.deleteSync();
    }
  }

  static void _watermark(Canvas c) {
    final p = _tp(TextSpan(text: 'ALFA\nACADEMY', style: _s(104, w: FontWeight.w800, c: _red.withValues(alpha: .075), h: 1.02)), 700, align: TextAlign.center);
    c.save();
    c.translate(_w / 2, _h / 2);
    c.rotate(-math.pi / 6);
    p.paint(c, Offset(-p.width / 2, -p.height / 2));
    c.restore();
  }

  static void _frame(Canvas c, MockPdfDoc d, _Page page, int n, int total) {
    final line = Paint()..color = _navy..strokeWidth = 1.2;
    _tp(TextSpan(text: 'ALFA ACADEMY', style: _s(12.5, w: FontWeight.w800, c: _red)), 200).paint(c, const Offset(_m, 22));
    final r = _tp(TextSpan(text: '${d.examName} · ${d.title}', style: _s(9.5, c: _grey)), 380, lines: 1);
    r.paint(c, Offset(_w - _m - r.width, 24.5));
    c.drawLine(const Offset(_m, 42), const Offset(_w - _m, 42), line);
    c.drawLine(const Offset(_m, _h - 28), const Offset(_w - _m, _h - 28), Paint()..color = _line..strokeWidth = .7);
    _tp(TextSpan(text: d.en ? 'ALFA ACADEMY · Insan School Campus, Kishanganj · 9955150786' : 'ALFA ACADEMY · इंसान स्कूल परिसर, किशनगंज · 9955150786', style: _s(8.5, c: _grey)), 400).paint(c, const Offset(_m, _h - 25));
    final pn = _tp(TextSpan(text: d.en ? 'Page $n / $total' : 'पृष्ठ $n / $total', style: _s(9, w: FontWeight.w600, c: _navy)), 120);
    pn.paint(c, Offset(_w - _m - pn.width, _h - 25));
    if (page.twoColumns) c.drawLine(Offset(_w / 2, page.columnsFrom), const Offset(_w / 2, _bottom), Paint()..color = _line..strokeWidth = .7);
  }

  // ---------------------------------------------------------------- प्रश्न

  static _Atom _band(String t) {
    final p = _tp(TextSpan(text: t, style: _s(10.5, w: FontWeight.w800, c: const Color(0xFFFFFFFF), h: 1.2)), _col - 16);
    return (
      h: p.height + 8,
      paint: (c, at) {
        final r = Path()
          ..moveTo(at.dx, at.dy)
          ..lineTo(at.dx + _col, at.dy)
          ..lineTo(at.dx + _col - 7, at.dy + p.height + 5)
          ..lineTo(at.dx, at.dy + p.height + 5)
          ..close();
        c.drawPath(r, Paint()..color = _navy);
        p.paint(c, at + const Offset(8, 2.5));
      }
    );
  }

  static List<_Atom> _question(int n, Question q, String lang) {
    final num = TextSpan(text: '$n. ', style: _s(10.4, w: FontWeight.w800, c: _red));
    final b = _s(10.2, w: FontWeight.w600);
    InlineSpan stem(String s) => TextSpan(children: [num, TextSpan(text: s, style: b)]);
    final out = <_Atom>[];
    switch (questionLayout(q, lang)) {
      case MatchLayout m:
        out.add(_text(stem(m.stem.isEmpty ? (lang == 'en' ? 'Match the following:' : 'सुमेलित कीजिए:') : m.stem), _col, after: 2));
        const w = (_col - 22) / 2;
        final h1 = m.h1 ?? (lang == 'en' ? 'List-I' : 'सूची-I'), h2 = m.h2 ?? (lang == 'en' ? 'List-II' : 'सूची-II');
        _Atom row(String a, String b, {bool head = false}) {
          final st = head ? _s(9.4, w: FontWeight.w800, c: _navy) : _s(9.6);
          final x = _tp(TextSpan(text: a, style: st), w), y = _tp(TextSpan(text: b, style: st), w);
          return (h: math.max(x.height, y.height) + 1, paint: (c, at) {
            x.paint(c, at + const Offset(14, 0));
            y.paint(c, at + const Offset(18 + w, 0));
          });
        }
        out.add(row(h1, h2, head: true));
        for (var i = 0; i < math.max(m.l1.length, m.l2.length); i++) {
          out.add(row(i < m.l1.length ? '${m.l1[i].label}. ${m.l1[i].text}' : '', i < m.l2.length ? '${m.l2[i].label}. ${m.l2[i].text}' : ''));
        }
        if (m.tail.isNotEmpty) out.add(_text(TextSpan(text: m.tail, style: b), _col, left: 14));
      default:
        out.add(_text(stem(breakLines(q.text(lang).trim())), _col, after: 1.5));
    }
    // विकल्प: छोटे हों तो एक पंक्ति में चार, मझोले दो-दो, लंबे एक-एक
    final o = [for (var i = 0; i < q.options(lang).length; i++) optionLine(q, lang, i)];
    final cells = [
      for (var i = 0; i < o.length; i++)
        (double w) => _tp(TextSpan(children: [TextSpan(text: '(${'abcdefgh'[i]}) ', style: _s(9.8, w: FontWeight.w600, c: _blue)), TextSpan(text: o[i], style: _s(9.8))]), w)
    ];
    const inner = _col - 14;
    final widest = cells.map((f) => f(1e4).width).fold(0.0, math.max);
    final per = widest <= inner / 4 - 5 ? 4 : (widest <= inner / 2 - 6 ? 2 : 1);
    for (var i = 0; i < cells.length; i += per) {
      final row = [for (var k = i; k < math.min(i + per, cells.length); k++) cells[k](per == 1 ? inner : inner / per - 4)];
      out.add((
        h: row.map((x) => x.height).fold(0.0, math.max) + .6,
        paint: (c, at) {
          for (var k = 0; k < row.length; k++) {
            row[k].paint(c, at + Offset(14 + k * inner / per, 0));
          }
        }
      ));
    }
    return out;
  }

  // ---------------------------------------------------------------- पन्ने

  /// खंडों को दो स्तंभों में भरना। आख़िरी पन्ने के दोनों स्तंभ बराबर (आधा पन्ना ख़ाली न दिखे)।
  static List<_Page> _flow(List<_Block> blocks, {required _Page first, required double from}) {
    // हर पन्ने की सूची: (इकाई, स्तंभ)
    List<List<List<_Atom>>> pack(List<_Block> bs, double start, double limit, int maxPages) {
      final pages = <List<List<_Atom>>>[[[], []]];
      var col = 0, y = start;
      void next() {
        if (++col == 2) {
          pages.add([[], []]);
          col = 0;
        }
        y = pages.length == 1 ? start : _top;
      }

      for (var i = 0; i < bs.length && pages.length <= maxPages; i++) {
        final b = bs[i];
        final need = b.h + (b.keepNext && i + 1 < bs.length ? bs[i + 1].h : 0);
        if (y + need > limit && y > (pages.length == 1 ? start : _top) && need <= limit - _top) next();
        for (final a in b.atoms) {
          if (y + a.h > limit && y > (pages.length == 1 ? start : _top)) next();
          pages.last[col].add(a);
          y += a.h;
        }
        if (y > (pages.length == 1 ? start : _top)) {
          pages.last[col].add((h: b.gap, paint: (_, _) {}));
          y += b.gap;
        }
      }
      return pages;
    }

    final all = pack(blocks, from, _bottom, 1 << 20);
    // आख़िरी पन्ने पर शुरू हुई इकाइयाँ ही बराबर बाँटी जाती हैं; पहले वाले पन्ने पूरे भरे रहते हैं
    var fit = 0;
    if (all.length == 1) {
      fit = blocks.length;
    } else {
      while (fit < blocks.length && pack(blocks.sublist(0, blocks.length - fit), from, _bottom, 1 << 20).length == all.length) {
        fit++;
      }
    }
    final lastStart = all.length == 1 ? from : _top;
    final tailBlocks = all.last.fold<int>(0, (a, c) => a + c.length) == 0 ? 0 : fit;
    if (tailBlocks > 0) {
      final head = blocks.sublist(0, blocks.length - tailBlocks);
      final hp = head.isEmpty ? <List<List<_Atom>>>[] : pack(head, from, _bottom, 1 << 20);
      if (hp.length == all.length - 1) {
        final tail = blocks.sublist(blocks.length - tailBlocks);
        // सबसे लंबे प्रश्न से छोटी सीमा नहीं, वरना वह बीच से टूटता
        for (var lim = lastStart + tail.map((b) => b.h).fold(40.0, math.max); lim <= _bottom + 8; lim += 8) {
          final t = pack(tail, lastStart, math.min(lim, _bottom), 1);
          if (t.length == 1) {
            all
              ..clear()
              ..addAll(hp)
              ..addAll(t);
            break;
          }
        }
      }
    }
    final out = <_Page>[];
    for (var i = 0; i < all.length; i++) {
      final p = i == 0 ? first : _Page();
      final y0 = i == 0 ? from : _top;
      p.columnsFrom = y0;
      p.fill = all[i].expand((c) => c).fold(0.0, (a, x) => a + x.h) / (2 * (_bottom - y0));
      for (var c = 0; c < 2; c++) {
        var y = y0;
        final x = _m + c * (_col + _gap);
        for (final a in all[i][c]) {
          final at = Offset(x, y);
          p.ops.add((cv) => a.paint(cv, at));
          y += a.h;
        }
      }
      out.add(p);
    }
    return out;
  }

  /// आख़िरी पन्ना 45% से कम भरे तो अक्षर थोड़े (अधिकतम 9%) छोटे करके वह पन्ना बचाना; न बचे तो पूरे आकार में ही
  static List<_Page> _fit(List<_Block> Function() blocks, {required _Page Function() first, required double from}) {
    final full = _flow(blocks(), first: first(), from: from);
    if (full.length < 2 || full.last.fill >= .45) return full;
    try {
      for (final k in const [.98, .96, .94, .91]) {
        _k = k;
        final t = _flow(blocks(), first: first(), from: from);
        if (t.length < full.length) return t;
      }
    } finally {
      _k = 1;
    }
    return full;
  }

  static List<_Page> _layout(MockPdfDoc d) {
    final en = d.en;
    final qs = d.questions;
    String num(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(2);
    // ---- पहला पन्ना: शीर्षक-डिब्बा + निर्देश
    final first = _Page();
    var y = _top + 2;
    final title = _tp(TextSpan(text: d.title, style: _s(19, w: FontWeight.w800, c: _red, h: 1.15)), _w - 2 * _m - 130, lines: 2);
    final sub = _tp(TextSpan(text: d.examName, style: _s(10.5, w: FontWeight.w600, c: _navy)), 380, lines: 1);
    final cells = [
      (en ? 'Questions' : 'प्रश्न', '${qs.length}'),
      (en ? 'Full marks' : 'पूर्णांक', num(qs.length * d.mark)),
      (en ? 'Time' : 'समय', en ? '${d.minutes} min' : '${d.minutes} मिनट'),
      (en ? 'Wrong answer' : 'ग़लत उत्तर', d.neg == 0 ? (en ? 'No cut' : 'अंक नहीं कटेगा') : '−${num(d.neg)}'),
      (en ? 'My score' : 'मेरे अंक', ''),
    ];
    final boxH = title.height + sub.height + 46;
    final y0 = y;
    first.ops.add((c) {
      final box = RRect.fromRectAndRadius(Rect.fromLTWH(_m, y0, _w - 2 * _m, boxH), const Radius.circular(4));
      c.drawRRect(box, Paint()..color = const Color(0xFFFFFFFF));
      c.drawRRect(box, Paint()..color = _red..style = PaintingStyle.stroke..strokeWidth = 1.4);
      title.paint(c, Offset(_m + 10, y0 + 6));
      sub.paint(c, Offset(_m + 10, y0 + 7 + title.height));
      final tag = _tp(TextSpan(text: en ? 'MOCK TEST' : 'मॉक टेस्ट', style: _s(11, w: FontWeight.w800, c: const Color(0xFFFFFFFF), h: 1.2)), 120);
      final tr = Rect.fromLTWH(_w - _m - tag.width - 30, y0 + 9, tag.width + 20, tag.height + 7);
      c.drawPath(
          Path()
            ..moveTo(tr.left + 7, tr.top)
            ..lineTo(tr.right, tr.top)
            ..lineTo(tr.right - 7, tr.bottom)
            ..lineTo(tr.left, tr.bottom)
            ..close(),
          Paint()..color = _red);
      tag.paint(c, tr.topLeft + const Offset(10, 3.5));
      final cy = y0 + title.height + sub.height + 11, cw = (_w - 2 * _m) / cells.length;
      c.drawLine(Offset(_m, cy), Offset(_w - _m, cy), Paint()..color = _line..strokeWidth = .8);
      for (var i = 0; i < cells.length; i++) {
        if (i > 0) c.drawLine(Offset(_m + i * cw, cy), Offset(_m + i * cw, y0 + boxH), Paint()..color = _line..strokeWidth = .8);
        _tp(TextSpan(text: cells[i].$1, style: _s(8.6, c: _grey)), cw - 12).paint(c, Offset(_m + i * cw + 9, cy + 3));
        _tp(TextSpan(text: cells[i].$2, style: _s(11.5, w: FontWeight.w800, c: _navy)), cw - 12, lines: 1).paint(c, Offset(_m + i * cw + 9, cy + 14));
      }
    });
    y += boxH + 7;
    final rules = _tp(
        TextSpan(
            text: [
              en ? '1. Every question carries ${num(d.mark)} mark(s).' : '1. हर सही उत्तर पर ${num(d.mark)} अंक।',
              if (d.neg == 0) (en ? '2. No marks are cut for a wrong answer, so do not leave any question.' : '2. ग़लत उत्तर पर अंक नहीं कटेगा, इसलिए कोई प्रश्न मत छोड़िए।') else (en ? '2. ${num(d.neg)} mark is cut for every wrong answer.' : '2. हर ग़लत उत्तर पर ${num(d.neg)} अंक कटेगा।'),
              en ? '3. Solve the full paper first; the answer key and explanations start on a separate page at the end.' : '3. पहले पूरा पेपर हल कीजिए; उत्तर-कुंजी और व्याख्या अंत में अलग पन्ने से शुरू होती हैं।',
              if (d.note != null) '4. ${d.note!.replaceAll('\n', ' ')}',
            ].join('\n'),
            style: _s(9.2, h: 1.35)),
        _w - 2 * _m - 20);
    final ry = y;
    first.ops.add((c) {
      final r = Rect.fromLTWH(_m, ry, _w - 2 * _m, rules.height + 9);
      c.drawRect(r, Paint()..color = const Duo(0xFFFFF6E0, 0xFFFFF6E0, 0xFFFFFFFF));
      c.drawRect(Rect.fromLTWH(_m, ry, 3, r.height), Paint()..color = const Duo(0xFFE09A1A, 0xFFE09A1A, 0xFF1457B8));
      rules.paint(c, Offset(_m + 11, ry + 4.5));
    });
    y += rules.height + 17;
    List<_Block> questions() {
      final blocks = <_Block>[];
      String? sub0;
      for (var i = 0; i < qs.length; i++) {
        final sn = d.subjectName(qs[i].subject);
        if (sn != sub0 && sn.isNotEmpty) blocks.add(_Block([_band(sn)], gap: 1, keepNext: true));
        sub0 = sn;
        blocks.add(_Block(_question(i + 1, qs[i], qs[i].showLang(d.lang))));
      }
      return blocks;
    }

    final pages = _fit(questions, first: () => _Page()..ops.addAll(first.ops), from: y);

    // ---- उत्तर-कुंजी + व्याख्या: हमेशा नए पन्ने से
    final key = _Page();
    var ky = _top + 2;
    final kt = _tp(TextSpan(text: en ? 'Answer key and explanations' : 'उत्तर-कुंजी और व्याख्या', style: _s(15, w: FontWeight.w800, c: const Color(0xFFFFFFFF), h: 1.2)), 400);
    final kt0 = ky;
    key.ops.add((c) {
      c.drawPath(
          Path()
            ..moveTo(_m, kt0)
            ..lineTo(_m + kt.width + 30, kt0)
            ..lineTo(_m + kt.width + 20, kt0 + kt.height + 7)
            ..lineTo(_m, kt0 + kt.height + 7)
            ..close(),
          Paint()..color = _red);
      kt.paint(c, Offset(_m + 10, kt0 + 3.5));
    });
    ky += kt.height + 14;
    for (var s = 0; s < qs.length; s += 20) {
      final from = s, ty = ky;
      key.ops.add((c) {
        const cw = (_w - 2 * _m) / 20;
        for (var i = 0; i < 20 && from + i < qs.length; i++) {
          final x = _m + i * cw;
          c.drawRect(Rect.fromLTWH(x, ty, cw, 14), Paint()..color = _navy);
          c.drawRect(Rect.fromLTWH(x, ty, cw, 30), Paint()..color = _line..style = PaintingStyle.stroke..strokeWidth = .7);
          final a = _tp(TextSpan(text: '${from + i + 1}', style: _s(8.6, w: FontWeight.w600, c: const Color(0xFFFFFFFF), h: 1.2)), cw);
          a.paint(c, Offset(x + (cw - a.width) / 2, ty + 1.6));
          final b = _tp(TextSpan(text: 'abcdefgh'[qs[from + i].answer], style: _s(10.5, w: FontWeight.w800, c: _red, h: 1.2)), cw);
          b.paint(c, Offset(x + (cw - b.width) / 2, ty + 15));
        }
      });
      ky += 34;
    }
    ky += 4;
    _Block answer(int i) {
      final q = qs[i], l = q.showLang(d.lang);
      // बहुत-सी व्याख्याएँ "(d) …" से शुरू होती हैं; अक्षर ऊपर लिखा ही है
      final x = q.hasExplanation(l) ? q.explanation(l)!.trim().replaceFirst(RegExp('^\\(${'abcdefgh'[q.answer]}\\)\\s*', caseSensitive: false), '') : null;
      return _Block([
        _text(
            TextSpan(children: [
              TextSpan(text: '${i + 1}. (${'abcdefgh'[q.answer]}) ', style: _s(9.6, w: FontWeight.w800, c: _red)),
              TextSpan(text: optionLine(q, l, q.answer), style: _s(9.4, w: FontWeight.w600, c: _navy)),
              if (x != null) TextSpan(text: '\n$x', style: _s(9.2)),
            ]),
            _col),
      ], gap: 4.5);
    }

    return [...pages, ..._fit(() => [for (var i = 0; i < qs.length; i++) answer(i)], first: () => _Page()..ops.addAll(key.ops), from: ky)];
  }

  @visibleForTesting
  static int pageCount(MockPdfDoc d) => _layout(d).length;
}
