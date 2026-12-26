// प्रश्न का पाठ बनावट के साथ: सुमेलन = आमने-सामने दो स्तंभ, कथन/क्रम = अलग पंक्तियाँ (लटकता हाशिया),
// अभिकथन–कारण = लेबल वाली दो पंक्तियाँ; विकल्प-कूट ("A-2, B-1 …") = बराबर चौड़ाई के छोटे खाने।
// बनावट साफ़ न मिले तो मूल पाठ (पंक्ति-विराम सहित) — कभी आधी-अधूरी तालिका नहीं।

import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../content/qlayout.dart';
import '../core/l10n.dart';
import 'common.dart';

/// प्रश्न-वाक्य की शैली (पहले जैसी)
const questionStyle = TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700, height: 1.4, color: C.text);

final _cache = <String, Object?>{};
final _matchHint = RegExp(r'(सुमेलित|सुमेल|मिलान|मिलाइए|मिलाएं|मिलाएँ|\bmatch\b|सूची\s*[-–]?\s*I|list\s*[-–]?\s*I\b|column\s*[-–]?\s*I\b)', caseSensitive: false);

/// [q] का पाठ [lang] (दिखने वाली भाषा) में किस बनावट में दिखे: MatchLayout | ListLayout | AssertionLayout | null (सादा पाठ)
Object? questionLayout(Question q, String lang) {
  final text = q.text(lang);
  final key = '${q.id}|$lang|${text.hashCode}|${q.qt}';
  if (_cache.containsKey(key)) return _cache[key];
  if (_cache.length > 400) _cache.clear();
  return _cache[key] = _layout(q, lang, text);
}

Object? _layout(Question q, String lang, String text) {
  if (text.trim().isEmpty) return null;
  final match = q.qt == 'match' || (q.qt == 'simple' && _matchHint.hasMatch(text));
  if (match) {
    // text(lang) जिस field से आता है, उसी का pack-लेआउट
    final useEn = lang == 'en' ? q.qEn != null : q.qHi == null;
    final stored = MatchLayout.fromJson(useEn ? q.mle : q.ml);
    if (stored != null) return stored;
    final p = parseMatch(text, q.options(lang));
    if (p.status == ParseStatus.ok) return p.layout;
    if (q.qt == 'match') return null;
  }
  if (q.qt == 'assertion') return parseAssertion(text);
  if (q.qt == 'statement' || q.qt == 'sequence') return parseList(text);
  return parseList(text, newlineOnly: true);
}

/// प्रश्न का पाठ (विकल्प नहीं)
class QuestionBody extends StatelessWidget {
  const QuestionBody({super.key, required this.q, required this.lang});
  final Question q;

  /// दिखने वाली भाषा (q.showLang के बाद)
  final String lang;

  @override
  Widget build(BuildContext context) {
    final lay = questionLayout(q, lang);
    final text = q.text(lang);
    return switch (lay) {
      MatchLayout m => _MatchView(m: m, lang: lang),
      ListLayout l => _ListView(l: l),
      AssertionLayout a => _AssertionView(a: a),
      _ => Text(text, style: questionStyle),
    };
  }
}

Widget _stem(String s) => Text(s, style: questionStyle);
Widget _tail(String s) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(s, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.45, color: C.text)),
    );

// ---------------------------------------------------------------- सुमेलन

class _MatchView extends StatelessWidget {
  const _MatchView({required this.m, required this.lang});
  final MatchLayout m;
  final String lang;
  @override
  Widget build(BuildContext context) {
    final s = S(lang);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (m.stem.isNotEmpty) ...[_stem(m.stem), const SizedBox(height: 12)],
      MatchTable(h1: m.h1 ?? s.t('match_l1'), h2: m.h2 ?? s.t('match_l2'), l1: m.l1, l2: m.l2),
      if (m.tail.isNotEmpty) _tail(m.tail),
    ]);
  }
}

/// दो बराबर स्तंभ: ऊपर शीर्षक, फिर हर पंक्ति में बायाँ (A, B …) और दायाँ (1, 2 …) आइटम
class MatchTable extends StatelessWidget {
  const MatchTable({super.key, required this.h1, required this.h2, required this.l1, required this.l2});
  final String h1, h2;
  final List<LItem> l1, l2;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // ≤340 dp की स्क्रीन (पाठ-चौड़ाई ~300 से कम): छोटा अक्षर, कम हाशिया — फिर भी दोनों स्तंभ साथ
      final narrow = c.maxWidth < 300;
      final fs = narrow ? 13.5 : 15.0;
      // v0.3.1: पंक्ति ~32 dp (खड़ा 5, आड़ा 10) — REPORT §12.2
      final pad = narrow ? const EdgeInsets.fromLTRB(6, 5, 6, 5) : const EdgeInsets.fromLTRB(10, 5, 10, 5);
      final labelW = _labelWidth([...l1, ...l2], narrow);
      Widget cell(LItem? it, {Color? color}) => Padding(
            padding: pad,
            child: it == null
                ? const SizedBox()
                : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _Label(it.label, width: labelW, narrow: narrow, color: color),
                    SizedBox(width: narrow ? 5 : 7),
                    Expanded(child: Text(it.text, style: TextStyle(fontSize: fs, fontWeight: FontWeight.w600, height: 1.35, color: C.text))),
                  ]),
          );
      Widget head(String h) => Padding(
            padding: pad,
            child: Text(h, style: TextStyle(fontSize: narrow ? 12 : 13, fontWeight: FontWeight.w800, height: 1.3, color: C.gold)),
          );
      final rows = l2.length > l1.length ? l2.length : l1.length;
      return Table(
        columnWidths: const {0: FlexColumnWidth(), 1: FlexColumnWidth()},
        defaultVerticalAlignment: TableCellVerticalAlignment.top,
        border: TableBorder.all(color: C.line, borderRadius: BorderRadius.circular(12)),
        children: [
          TableRow(decoration: BoxDecoration(color: C.tint(C.gold, .12), borderRadius: const BorderRadius.vertical(top: Radius.circular(12))), children: [head(h1), head(h2)]),
          for (var i = 0; i < rows; i++)
            TableRow(
              decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: i == rows - 1 ? const BorderRadius.vertical(bottom: Radius.circular(12)) : null),
              children: [cell(i < l1.length ? l1[i] : null, color: i < l1.length ? pairColor(l1[i].label, i) : null), cell(i < l2.length ? l2[i] : null)],
            ),
        ],
      );
    });
  }
}

double _labelWidth(List<LItem> items, bool narrow) {
  var n = 1;
  for (final it in items) {
    if (it.label.length > n) n = it.label.length;
  }
  return (narrow ? 18.0 : 21.0) + (n - 1) * (narrow ? 5.5 : 6.5);
}

/// गोल किनारे वाला छोटा लेबल (A / 1 / ii)
class _Label extends StatelessWidget {
  const _Label(this.text, {required this.width, required this.narrow, this.color});
  final String text;
  final double width;
  final bool narrow;

  /// सूची-I का अक्षर: अपनी जोड़ी के रंग में (विकल्पों के जोड़ी-chips से मेल); सूची-II सादा
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: narrow ? 20 : 22,
        margin: const EdgeInsets.only(top: 1),
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: color == null ? C.card2 : C.tint(color!, .28), borderRadius: BorderRadius.circular(6), border: Border.all(color: color?.withValues(alpha: .6) ?? C.line)),
        child: Text(text, style: numStyle(narrow ? 11 : 12.5, color: color ?? C.muted).copyWith(height: 1.1, fontWeight: FontWeight.w700)),
      );
}

/// जोड़ी का रंग (सूची-I के अक्षर से): A नीला · B फ़िरोज़ी · C बैंगनी · D गुलाबी · E नारंगी · F सुनहरा
const pairColors = [C.notes, C.ol, C.mcq, C.mock, C.physical, C.gold];
Color pairColor(String label, [int fallback = 0]) {
  final t = label.replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();
  final i = t.length == 1 ? 'ABCDEF'.indexOf(t) : -1;
  return pairColors[(i >= 0 ? i : fallback) % pairColors.length];
}

/// उत्तर के बाद सही जोड़ियाँ शब्दों में: "A कालीबंगा → 3 जुते हुए खेत" (REPORT E1, m8)
class MatchAnswerWords extends StatelessWidget {
  const MatchAnswerWords({super.key, required this.q, required this.lang});
  final Question q;
  final String lang;
  @override
  Widget build(BuildContext context) {
    final lay = questionLayout(q, lang);
    final codes = codeOptions(q, lang);
    if (lay is! MatchLayout || codes == null || q.answer >= codes.length || codes[q.answer].pairs == null) return const SizedBox.shrink();
    LItem? find(List<LItem> l, String label) {
      for (final it in l) {
        if (it.label.toUpperCase() == label.toUpperCase()) return it;
      }
      return null;
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (i, (a, b)) in codes[q.answer].pairs!.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '$a ', style: numStyle(14, color: pairColor(a, i))),
              TextSpan(text: find(lay.l1, a)?.text ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
              const TextSpan(text: '  →  ', style: TextStyle(color: C.muted)),
              TextSpan(text: '$b ', style: numStyle(14, color: C.muted)),
              TextSpan(text: find(lay.l2, b)?.text ?? ''),
            ]),
            style: const TextStyle(fontSize: 14.5, height: 1.4, color: C.text),
          ),
        ),
    ]);
  }
}

// ---------------------------------------------------------------- कथन / क्रम

class _ListView extends StatelessWidget {
  const _ListView({required this.l});
  final ListLayout l;
  @override
  Widget build(BuildContext context) {
    const item = TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.45, color: C.text);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (l.stem.isNotEmpty) ...[_stem(l.stem), const SizedBox(height: 10)],
      // लटकता हाशिया: क्रमांक का स्तंभ, पाठ उसके दाएँ लिपटे
      Table(
        columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
        children: [
          for (final it in l.items)
            TableRow(children: [
              Padding(
                padding: const EdgeInsets.only(right: 10, bottom: 8),
                child: Text(it.label, style: numStyle(16, color: C.mcq).copyWith(height: 1.55, fontWeight: FontWeight.w700)),
              ),
              Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(it.text, style: item)),
            ]),
        ],
      ),
      if (l.tail.isNotEmpty) _tail(l.tail),
    ]);
  }
}

// ---------------------------------------------------------------- अभिकथन–कारण

class _AssertionView extends StatelessWidget {
  const _AssertionView({required this.a});
  final AssertionLayout a;
  @override
  Widget build(BuildContext context) {
    Widget block(String label, String text) => Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: const BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.horizontal(right: Radius.circular(12)),
            border: Border(left: BorderSide(color: C.mcq, width: 3)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: C.mcq, height: 1.3)),
            const SizedBox(height: 3),
            Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.45, color: C.text)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (a.stem.isNotEmpty) ...[_stem(a.stem), const SizedBox(height: 10)],
      block(a.aLabel, a.a),
      block(a.rLabel, a.r),
      if (a.tail.isNotEmpty) _tail(a.tail),
    ]);
  }
}

// ---------------------------------------------------------------- विकल्प-कूट

/// इस प्रश्न के विकल्प कूट हैं? हाँ = हर विकल्प का CodeOption (सब विकल्प कूट हों तभी)
List<CodeOption>? codeOptions(Question q, String lang) {
  final lay = questionLayout(q, lang);
  final isMatch = q.qt == 'match' || lay is MatchLayout;
  if (!isMatch && q.qt != 'sequence') return null;
  final opts = q.options(lang);
  if (opts.length < 2) return null;
  final out = <CodeOption>[];
  for (final o in opts) {
    var c = parseCodeOption(o);
    if (c == null) return null;
    // सुमेलन के सादे कूट "4 3 2 1": सूची-I के लेबल क्रम से (A→4, B→3 …) — गिनती बराबर हो तभी
    if (isMatch && c.tokens != null && lay is MatchLayout && c.tokens!.length == lay.l1.length) {
      c = CodeOption.pairs([for (var i = 0; i < lay.l1.length; i++) (lay.l1[i].label, c.tokens![i])]);
    }
    out.add(c);
  }
  return out;
}

/// कूट-खाने के पाठ की शैली (सब जगह एक)
TextStyle codeTextStyle(Color color) =>
    numStyle(15.5, color: color).copyWith(fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()], height: 1.2);

double _textW(String s) {
  final tp = TextPainter(text: TextSpan(text: s, style: codeTextStyle(C.text)), textDirection: TextDirection.ltr, maxLines: 1)..layout();
  final w = tp.width;
  tp.dispose();
  return w;
}

/// कूट वाले विकल्पों के खाने की चौड़ाई — असली पाठ नापकर, सभी विकल्पों में एक जैसी, ताकि ऊपर-नीचे मिलान आसान हो
typedef CodeWidths = ({double left, double right});

CodeWidths codeCellWidth(List<CodeOption> all) {
  var l = 0.0, r = 0.0;
  var pairs = false;
  for (final c in all) {
    for (final p in c.pairs ?? const <(String, String)>[]) {
      pairs = true;
      l = l < _textW(p.$1) ? _textW(p.$1) : l;
      r = r < _textW(p.$2) ? _textW(p.$2) : r;
    }
    for (final t in c.tokens ?? const <String>[]) {
      l = l < _textW(t) ? _textW(t) : l;
    }
  }
  return pairs ? (left: l.ceilToDouble() + 1, right: r.ceilToDouble() + 1) : (left: l.ceilToDouble() + 6, right: 0.0);
}

/// एक कूट-विकल्प: "A→2  B→1  C→4  D→3" बराबर खानों में; क्रम ("2 → 4 → 3 → 1") तीर से
class CodeOptionView extends StatelessWidget {
  const CodeOptionView({super.key, required this.code, required this.cellWidth, required this.color, this.arrows = false, this.pairChips = false});
  final CodeOption code;
  final CodeWidths cellWidth;
  final Color color;

  /// v0.3.1: हर जोड़ी अपने रंग के chip में ("A→3"), सूची-I के रंग से मेल (अक्षर-गोले की जगह)
  final bool pairChips;

  /// क्रम-प्रश्न: टोकनों के बीच तीर
  final bool arrows;

  @override
  Widget build(BuildContext context) {
    final st = codeTextStyle(color);
    final arrow = Icon(Icons.arrow_forward_rounded, size: 13, color: color.withValues(alpha: Duo.light ? .9 : .65));
    final cells = <Widget>[
      if (code.pairs != null && pairChips)
        for (final (i, (a, b)) in code.pairs!.indexed)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(color: C.tint(pairColor(a, i), .24), borderRadius: BorderRadius.circular(8)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(width: cellWidth.left, child: Text(a, style: codeTextStyle(pairColor(a, i)), textAlign: TextAlign.right)),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: Icon(Icons.arrow_forward_rounded, size: 13, color: pairColor(a, i).withValues(alpha: Duo.light ? 1 : .8))),
              SizedBox(width: cellWidth.right, child: Text(b, style: codeTextStyle(pairColor(a, i)))),
            ]),
          )
      else if (code.pairs != null)
        for (final (a, b) in code.pairs!)
          // बायाँ लेबल दाएँ सटा, तीर हर विकल्प में एक ही जगह
          Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: cellWidth.left, child: Text(a, style: st, textAlign: TextAlign.right)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: arrow),
            SizedBox(width: cellWidth.right, child: Text(b, style: st)),
          ])
      else
        for (var i = 0; i < code.tokens!.length; i++)
          Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: cellWidth.left, child: Text(code.tokens![i], style: st, textAlign: TextAlign.center)),
            if (arrows && i < code.tokens!.length - 1) arrow,
          ]),
    ];
    final pairs = code.pairs != null;
    final n = cells.length;
    // एक पंक्ति की चौड़ाई (खाने + बीच की जगह); तीर ~17
    final one = pairs ? n * (cellWidth.left + cellWidth.right + 17 + (pairChips ? 12 : 0)) : n * cellWidth.left + (arrows ? (n - 1) * 13.0 : 0);
    return LayoutBuilder(builder: (context, c) {
      for (final gap in pairs ? (pairChips ? const [6.0, 4.0] : const [10.0, 5.0]) : const [2.0]) {
        final need = one + (n - 1) * gap;
        // थोड़ा छोटा करके (≥ 80%) एक पंक्ति में आ जाए तो सब विकल्प एक जैसे दिखें
        if (need <= c.maxWidth || need * .8 <= c.maxWidth) {
          return Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < n; i++) ...[if (i > 0) SizedBox(width: gap), cells[i]],
              ]),
            ),
          );
        }
      }
      return Wrap(spacing: pairs ? (pairChips ? 6 : 10) : 2, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: cells);
    });
  }
}
