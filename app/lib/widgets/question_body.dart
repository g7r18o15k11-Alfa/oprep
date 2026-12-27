// प्रश्न का पाठ बनावट के साथ: सुमेलन = आमने-सामने दो स्तंभ, कथन/क्रम = अलग पंक्तियाँ (लटकता हाशिया),
// अभिकथन–कारण = लेबल वाली दो पंक्तियाँ; विकल्प-कूट ("A-2, B-1 …") = बराबर चौड़ाई के छोटे खाने।
// बनावट साफ़ न मिले तो मूल पाठ (पंक्ति-विराम सहित) — कभी आधी-अधूरी तालिका नहीं।

import 'package:material_ui/material_ui.dart';

import 'package:oprep_style/oprep_style.dart' show codeText, isReasoning;

import '../content/models.dart';
import '../content/qlayout.dart';
import '../content/repo.dart' show Diagram;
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
  final lay = _layout(q, lang, text);
  return _cache[key] = lay is MatchLayout ? _tidy(lay) : lay;
}

final _letter = RegExp(r'^[a-hp-uw-z]$');

/// सूची का अक्षर हर जगह एक जैसा बड़ा ("a" → "A"), ताकि तालिका और विकल्प में वही दिखे; i, ii, 1, 2 जैसे हैं वैसे
String pairLabel(String s) => _letter.hasMatch(s) ? s.toUpperCase() : s;

/// "कूट: A B C D" जैसी ख़ाली पंक्ति: विकल्प ख़ुद बता देते हैं कि A किससे जुड़ा है
final _codeTail = RegExp(r'^(?:कूट|codes?)\s*[:ः：]?[\sA-Ea-e1-5ivx,()]*$', caseSensitive: false);

MatchLayout _tidy(MatchLayout m) {
  List<LItem> up(List<LItem> l) => [for (final x in l) LItem(pairLabel(x.label), x.text)];
  return MatchLayout(stem: m.stem, h1: m.h1, h2: m.h2, l1: up(m.l1), l2: up(m.l2), tail: _codeTail.hasMatch(m.tail.trim()) ? '' : m.tail);
}

Object? _layout(Question q, String lang, String text) {
  if (text.trim().isEmpty) return null;
  // qt कुछ और लिखा हो (क्रम/कथन), पर pack में दो सूचियाँ बनी हों, तो भी तालिका
  final match = q.qt == 'match' || q.ml != null || q.mle != null || (q.qt == 'simple' && _matchHint.hasMatch(text));
  if (match) {
    // text(lang) जिस field से आता है, उसी का pack-लेआउट
    final useEn = lang == 'en' ? q.qEn != null : q.qHi == null;
    final stored = MatchLayout.fromJson(useEn ? q.mle : q.ml);
    if (stored != null) return stored;
    final p = parseMatch(text, q.options(lang));
    if (p.status == ParseStatus.ok) return p.layout;
    // दो सूचियाँ नहीं, "1. चम्बल – नर्मदा 2. …" जैसे जोड़े: एक पंक्ति में एक
    if (q.qt == 'match') return parseList(text);
  }
  if (q.qt == 'assertion') return parseAssertion(text);
  if (q.qt == 'statement' || q.qt == 'sequence') return parseList(text);
  return parseList(text, newlineOnly: true);
}

/// प्रश्न का पाठ (विकल्प नहीं)
class QuestionBody extends StatelessWidget {
  const QuestionBody({super.key, required this.q, required this.lang, this.dense = false, this.table = true});
  final Question q;

  /// नतीजे की सूची में: वही बनावट, छोटे अक्षर
  final bool dense;

  /// false: मिलान-प्रश्न का केवल वाक्य (ठीक नीचे [MatchAnswerTable] हो तो वही सूचियाँ दो बार न दिखें)
  final bool table;

  /// दिखने वाली भाषा (q.showLang के बाद)
  final String lang;

  @override
  Widget build(BuildContext context) {
    final lay = questionLayout(q, lang);
    final text = q.text(lang);
    final body = switch (lay) {
      MatchLayout m when !table => _stem([m.stem, m.tail].where((x) => x.isNotEmpty).join('\n'), dense),
      MatchLayout m => _MatchView(m: m, lang: lang, dense: dense),
      ListLayout l => _ListView(l: l, dense: dense, reasoning: isReasoning(q.subject)),
      AssertionLayout a => _AssertionView(a: a, dense: dense),
      _ => _stem(breakLines(text), dense, isReasoning(q.subject)),
    };
    final fig = q.img == null ? null : AppScope.of(context).repo.diagram(q.img!);
    if (fig == null || !fig.inQuestion) return body;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [body, SizedBox(height: dense ? 6 : 10), QuestionFigure(fig, lang: lang, dense: dense)]);
  }
}

/// प्रश्न के साथ का चित्र (सफ़ेद काग़ज़ पर, ताकि काली रेखाएँ दोनों रूपों में दिखें); छूने पर बड़ा
class QuestionFigure extends StatelessWidget {
  const QuestionFigure(this.fig, {super.key, required this.lang, this.dense = false});
  final Diagram fig;
  final String lang;
  final bool dense;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: fig.caption(lang),
        excludeSemantics: true,
        child: GestureDetector(
          onTap: () => Navigator.push(context, page(DiagramZoom(diagram: fig, lang: lang))),
          child: Container(
            height: dense ? 130 : 170,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
            child: Stack(children: [
              Center(child: Image(image: fig.image, fit: BoxFit.contain, errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, color: Colors.black54))),
              const Align(alignment: Alignment.bottomRight, child: Icon(Icons.zoom_in_rounded, color: Colors.black54, size: 20)),
            ]),
          ),
        ),
      );
}

class DiagramZoom extends StatelessWidget {
  const DiagramZoom({super.key, required this.diagram, required this.lang});
  final Diagram diagram;
  final String lang;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: BarTitle(diagram.caption(lang))),
        body: Column(children: [
          Expanded(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 6,
              child: Center(child: Container(color: C.bg, child: Image(image: diagram.image, fit: BoxFit.contain))),
            ),
          ),
          if (diagram.credit != null) Padding(padding: const EdgeInsets.all(12), child: Text(diagram.credit!, style: tiny, textAlign: TextAlign.center)),
        ]),
      );
}


Widget _stem(String s, bool dense, [bool r = false]) => codeText(s, reasoning: r, style: dense ? questionStyle.copyWith(fontSize: 14.5) : questionStyle);
Widget _tail(String s, bool dense, [bool r = false]) => Padding(
      padding: EdgeInsets.only(top: dense ? 5 : 10),
      child: codeText(s, reasoning: r, style: TextStyle(fontSize: dense ? 14.5 : 17, fontWeight: FontWeight.w700, height: 1.45, color: C.text)),
    );

// ---------------------------------------------------------------- सुमेलन

class _MatchView extends StatelessWidget {
  const _MatchView({required this.m, required this.lang, required this.dense});
  final MatchLayout m;
  final bool dense;
  final String lang;
  @override
  Widget build(BuildContext context) {
    final s = S(lang);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (m.stem.isNotEmpty) ...[_stem(m.stem, dense), SizedBox(height: dense ? 6 : 10)],
      MatchTable(h1: m.h1 ?? s.t('match_l1'), h2: m.h2 ?? s.t('match_l2'), l1: m.l1, l2: m.l2, dense: dense),
      if (m.tail.isNotEmpty) _tail(m.tail, dense),
    ]);
  }
}

/// दो बराबर स्तंभ: ऊपर शीर्षक, फिर हर पंक्ति में बायाँ (A, B …) और दायाँ (1, 2 …) आइटम
class MatchTable extends StatelessWidget {
  const MatchTable({super.key, required this.h1, required this.h2, required this.l1, required this.l2, this.dense = false});
  final String h1, h2;
  final List<LItem> l1, l2;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // ≤340 dp की स्क्रीन (पाठ-चौड़ाई ~300 से कम): छोटा अक्षर, कम हाशिया — फिर भी दोनों स्तंभ साथ
      final narrow = dense || c.maxWidth < 300;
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
                    Expanded(child: codeText(it.text, style: TextStyle(fontSize: fs, fontWeight: FontWeight.w600, height: 1.35, color: C.text))),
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

/// उत्तर के बाद: सही जोड़ियाँ आमने-सामने, सूची-I के क्रम में (कालीबंगा | राजस्थान); छात्र की ग़लत जोड़ी उसी पंक्ति में लाल।
/// [options]/[answer] न दें तो [q] के अपने (खेल में विकल्प-क्रम बदला हो तो वही दें)। सही विकल्प कूट न हो ("इनमें से कोई नहीं") तो कुछ नहीं।
class MatchAnswerTable extends StatelessWidget {
  const MatchAnswerTable({super.key, required this.q, required this.lang, this.options, this.answer, this.chosen, this.dense = false});
  final Question q;
  final String lang;
  final List<String>? options;
  final int? answer;

  /// छात्र का चुना विकल्प (न चुना हो तो null या −1)
  final int? chosen;
  final bool dense;

  /// इस प्रश्न की सही जोड़ियाँ तालिका में दिख सकती हैं?
  static bool canShow(Question q, String lang, {List<String>? options, int? answer}) {
    final codes = codeOptions(q, lang, options: options);
    final a = answer ?? q.answer;
    return questionLayout(q, lang) is MatchLayout && codes != null && a >= 0 && a < codes.length && codes[a]?.pairs != null;
  }

  @override
  Widget build(BuildContext context) {
    final lay = questionLayout(q, lang);
    if (lay is! MatchLayout || !canShow(q, lang, options: options, answer: answer)) return const SizedBox.shrink();
    final codes = codeOptions(q, lang, options: options)!;
    final right = {for (final (a, b) in codes[answer ?? q.answer]!.pairs!) a: b};
    final pick = chosen;
    final mine = pick == null || pick < 0 || pick >= codes.length ? null : codes[pick]?.pairs;
    final yours = {for (final (a, b) in mine ?? const <(String, String)>[]) a: b};
    final wrongAny = right.entries.any((e) => yours[e.key] != null && yours[e.key] != e.value);
    LItem? second(String? label) => lay.l2.where((x) => x.label.toLowerCase() == label?.toLowerCase()).firstOrNull;
    final s = S(lang);
    return LayoutBuilder(builder: (context, c) {
      final narrow = dense || c.maxWidth < 300;
      final fs = narrow ? 13.5 : 15.0;
      final pad = narrow ? const EdgeInsets.fromLTRB(6, 4, 6, 4) : const EdgeInsets.fromLTRB(10, 5, 10, 5);
      final w = _labelWidth([...lay.l1, ...lay.l2], narrow);
      Widget line(LItem it, Color label, Color text, {FontWeight weight = FontWeight.w600}) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _Label(it.label, width: w, narrow: narrow, color: label),
            SizedBox(width: narrow ? 5 : 7),
            Expanded(
              child: codeText(it.text, style: TextStyle(fontSize: fs, fontWeight: weight, height: 1.35, color: text)),
            ),
          ]);
      Widget head(String h) => Padding(
            padding: pad,
            child: Text(h, style: TextStyle(fontSize: narrow ? 12 : 13, fontWeight: FontWeight.w800, height: 1.3, color: C.gold)),
          );
      final n = lay.l1.length;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 12, runSpacing: 2, children: [
          Text(s.t('match_right'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: C.greenText, height: 1.3)),
          if (wrongAny) Text(s.t('match_yours_red'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: C.redText, height: 1.3)),
        ]),
        const SizedBox(height: 4),
        Table(
          key: const ValueKey('match_answer_table'),
          defaultVerticalAlignment: TableCellVerticalAlignment.top,
          border: TableBorder.all(color: C.line, borderRadius: BorderRadius.circular(8)),
          children: [
            TableRow(
              decoration: BoxDecoration(color: C.tint(C.gold, .12), borderRadius: const BorderRadius.vertical(top: Radius.circular(8))),
              children: [head(lay.h1 ?? s.t('match_l1')), head(lay.h2 ?? s.t('match_l2'))],
            ),
            for (final (i, a) in lay.l1.indexed)
              () {
                final ok = second(right[a.label]);
                final bad = yours[a.label] == null || yours[a.label] == right[a.label] ? null : second(yours[a.label]);
                return TableRow(
                  decoration: BoxDecoration(
                    color: bad == null ? C.card : C.tint(C.hard, .10),
                    borderRadius: i == n - 1 ? const BorderRadius.vertical(bottom: Radius.circular(8)) : null,
                  ),
                  children: [
                    Padding(padding: pad, child: line(a, pairColor(a.label, i), C.text)),
                    Padding(
                      padding: pad,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (ok != null) line(ok, C.easy, C.greenText, weight: FontWeight.w800),
                        if (bad != null) ...[const SizedBox(height: 3), line(bad, C.hard, C.redText)],
                      ]),
                    ),
                  ],
                );
              }(),
          ],
        ),
      ]);
    });
  }
}

// ---------------------------------------------------------------- कथन / क्रम

class _ListView extends StatelessWidget {
  const _ListView({required this.l, required this.dense, this.reasoning = false});
  final bool dense, reasoning;
  final ListLayout l;
  @override
  Widget build(BuildContext context) {
    final item = TextStyle(fontSize: dense ? 14 : 17, fontWeight: FontWeight.w600, height: dense ? 1.38 : 1.45, color: C.text);
    final gap = dense ? 4.0 : 8.0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (l.stem.isNotEmpty) ...[_stem(l.stem, dense, reasoning), SizedBox(height: dense ? 5 : 10)],
      // लटकता हाशिया: क्रमांक का स्तंभ, पाठ उसके दाएँ लिपटे
      Table(
        columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
        children: [
          for (final it in l.items)
            TableRow(children: [
              Padding(
                padding: EdgeInsets.only(right: dense ? 7 : 10, bottom: gap),
                child: Text(it.label, style: numStyle(dense ? 13.5 : 16, color: C.mcq).copyWith(height: dense ? 1.43 : 1.55, fontWeight: FontWeight.w700)),
              ),
              Padding(padding: EdgeInsets.only(bottom: gap), child: codeText(it.text, reasoning: reasoning, style: item)),
            ]),
        ],
      ),
      if (l.tail.isNotEmpty) _tail(l.tail, dense, reasoning),
    ]);
  }
}

// ---------------------------------------------------------------- अभिकथन–कारण

class _AssertionView extends StatelessWidget {
  const _AssertionView({required this.a, required this.dense});
  final bool dense;
  final AssertionLayout a;
  @override
  Widget build(BuildContext context) {
    Widget block(String label, String text) => Container(
          width: double.infinity,
          margin: EdgeInsets.only(bottom: dense ? 5 : 10),
          padding: dense ? const EdgeInsets.fromLTRB(9, 4, 8, 5) : const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: const BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.horizontal(right: Radius.circular(12)),
            border: Border(left: BorderSide(color: C.mcq, width: 3)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: dense ? 12.5 : 13.5, fontWeight: FontWeight.w800, color: C.mcq, height: 1.3)),
            const SizedBox(height: 3),
            Text(text, style: TextStyle(fontSize: dense ? 14 : 17, fontWeight: FontWeight.w600, height: dense ? 1.38 : 1.45, color: C.text)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (a.stem.isNotEmpty) ...[_stem(a.stem, dense), SizedBox(height: dense ? 5 : 10)],
      block(a.aLabel, a.a),
      block(a.rLabel, a.r),
      if (a.tail.isNotEmpty) _tail(a.tail, dense),
    ]);
  }
}

// ---------------------------------------------------------------- विकल्प-कूट

/// इस प्रश्न के विकल्प कूट हैं? हाँ = हर विकल्प का CodeOption, सूची-I के क्रम में। "इनमें से कोई नहीं" जैसा सादा विकल्प = null
/// (कम से कम दो विकल्प कूट हों, और जो कूट नहीं उसमें कोई जोड़ी न लिखी हो)। [options]: बदले क्रम वाले विकल्प (खेल)
List<CodeOption?>? codeOptions(Question q, String lang, {List<String>? options}) {
  final lay = questionLayout(q, lang);
  final isMatch = q.qt == 'match' || lay is MatchLayout;
  if (!isMatch && q.qt != 'sequence') return null;
  final opts = options ?? q.options(lang);
  if (opts.length < 2) return null;
  final out = <CodeOption?>[];
  for (final o in opts) {
    final c = parseCodeOption(o);
    if (c == null) {
      if (RegExp(r'\d|[-–—→]').hasMatch(o)) return null;
      out.add(null);
    } else {
      out.add(lay is MatchLayout ? _onList(c, lay) : c);
    }
  }
  return out.nonNulls.length < 2 ? null : out;
}

/// कूट को सूची-I के अक्षर और क्रम पर बैठाएँ: "4 3 2 1" → A-4 …, "c-1, a-2" → A-2, C-1, "1-B" (सूची-I A, B हो) → B-1
CodeOption _onList(CodeOption c, MatchLayout lay) {
  String? at(List<LItem> l, String x) => l.where((it) => it.label.toLowerCase() == x.toLowerCase()).firstOrNull?.label;
  final t = c.tokens;
  if (t != null) {
    if (t.length != lay.l1.length) return c;
    return CodeOption.pairs([for (final (i, x) in t.indexed) (lay.l1[i].label, at(lay.l2, x) ?? x)]);
  }
  final by = <String, String>{};
  for (final (a, b) in c.pairs!) {
    final l = at(lay.l1, a), r = at(lay.l2, b);
    if (l != null && r != null) {
      by[l] = r;
    } else {
      final l2 = at(lay.l1, b), r2 = at(lay.l2, a);
      if (l2 == null || r2 == null) return c;
      by[l2] = r2;
    }
  }
  if (by.length != c.pairs!.length) return c;
  return CodeOption.pairs([for (final it in lay.l1) if (by[it.label] case final b?) (it.label, b)]);
}

/// कूट एक पंक्ति के पाठ में, हर जगह एक जैसा: "A-3 · B-1 · C-2 · D-4"; कूट न हो तो विकल्प का अपना पाठ
String optionLine(Question q, String lang, int i, {List<String>? options}) {
  final opts = options ?? q.options(lang);
  if (i < 0 || i >= opts.length) return '';
  final p = codeOptions(q, lang, options: opts)?[i]?.pairs;
  return p == null ? opts[i] : [for (final (a, b) in p) '$a-$b'].join(' · ');
}

/// कूट-खाने के पाठ की शैली (सब जगह एक)
TextStyle codeTextStyle(Color color, [double size = 16]) =>
    numStyle(size, color: color).copyWith(fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()], height: 1.2);

/// एक कूट-विकल्प: बराबर चौड़े खाने [A–3 │ B–1 │ C–2 │ D–4], हर विकल्प में वही खाना उसी जगह, इसलिए ऊपर-नीचे मिलान आसान।
/// अक्षर सूची-I के रंग में। क्रम-प्रश्न ("2 → 4 → 3 → 1") भी बराबर खानों में, बीच में तीर।
class CodeOptionView extends StatelessWidget {
  const CodeOptionView({super.key, required this.code, required this.color, this.arrows = false, this.size = 16});
  final CodeOption code;
  final Color color;
  final double size;

  /// क्रम-प्रश्न: टोकनों के बीच तीर
  final bool arrows;

  @override
  Widget build(BuildContext context) {
    final p = code.pairs;
    final n = p?.length ?? code.tokens!.length;
    Widget fit(Widget w) => Expanded(child: Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: FittedBox(fit: BoxFit.scaleDown, child: w))));
    return SizedBox(
      height: size * 1.55 * (MediaQuery.textScalerOf(context).scale(10) / 10).clamp(1.0, 1.6),
      child: Row(children: [
        for (var i = 0; i < n; i++) ...[
          if (i > 0)
            p == null && arrows
                ? Icon(Icons.arrow_forward_rounded, size: 13, color: color.withValues(alpha: Duo.light ? .9 : .65))
                : Container(width: 1, height: size, color: color.withValues(alpha: .28)),
          if (p != null)
            fit(Text.rich(
              TextSpan(children: [
                TextSpan(text: p[i].$1, style: codeTextStyle(pairColor(p[i].$1, i), size)),
                TextSpan(text: ' – ', style: codeTextStyle(color.withValues(alpha: .75), size)),
                TextSpan(text: p[i].$2, style: codeTextStyle(color, size)),
              ]),
              maxLines: 1,
            ))
          else
            fit(Text(code.tokens![i], maxLines: 1, style: codeTextStyle(color, size))),
        ],
      ]),
    );
  }
}
