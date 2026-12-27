import 'package:material_ui/material_ui.dart';

import '../core/exam_analysis.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/page_kit.dart';

/// परीक्षा का विश्लेषण: विषय-वार और सबसे ज़्यादा पूछे टॉपिक, ताज़ा बनाम पहले। पढ़ाई टैब के "परीक्षा का विश्लेषण" बटन से।
class ExamAnalysisScreen extends StatelessWidget {
  const ExamAnalysisScreen({super.key, required this.exam});
  final String exam;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final lang = st.lang;
    return Scaffold(
      appBar: GoldTitleBar(title: s.t('ean_title')),
      body: AsyncBody<ExamAnalysis?>(
        id: 'exam_analysis',
        load: () => ExamAnalysis.load(exam),
        isEmpty: (a) => a == null,
        builder: (context, a) {
          a!;
          final note = a.note(lang);
          return ListView(key: const ValueKey('exam_analysis'), padding: const EdgeInsets.fromLTRB(12, 4, 12, 28), children: [
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 2),
              child: Text(st.examName(exam), textAlign: TextAlign.center, style: ts(18, w: FontWeight.w900, c: Plain.title(G.gold1), h: 1.2).pg),
            ),
            Text(s.f('ean_basis', {'p': a.recent.papers + a.before.papers, 'n': grouped(a.recent.questions + a.before.questions)}),
                textAlign: TextAlign.center, style: ts(12.5, c: G.muted, h: 1.3).pg),
            const SizedBox(height: 8),
            if (a.before.papers > 0) _Legend(recent: a.recent.years, before: a.before.years),
            KitHead(s.f('ean_subjects', {'n': a.size})),
            _Bars(a.subjects, lang: lang, compare: a.before.papers > 0),
            if (note != null) KitNote(note),
            // एक से ज़्यादा प्रश्न का फ़र्क हो तभी; आधे अंक तक का फ़र्क केवल पूर्णांकन है
            if (a.size - a.total > 1) KitNote(s.f('ean_gap', {'t': a.total.toStringAsFixed(1), 'n': a.size})),
            KitHead(s.t('ean_topics'), color: G.cyan),
            _Bars(a.topics, lang: lang, ranked: true, compare: a.before.papers > 0),
            if (a.before.papers > 0) KitNote(s.f('ean_how', {'r': a.recent.years, 'rp': a.recent.papers, 'b': a.before.years, 'bp': a.before.papers})),
          ]);
        },
      ),
    );
  }
}

/// 6607 → 6,607
String grouped(int v) => '$v'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

String _num(double v) => v < .05 ? '0' : (v - v.round()).abs() < .05 ? '${v.round()}' : v.toStringAsFixed(1);

Color _tone(int trend) => trend > 0 ? G.green : (trend < 0 ? G.red : G.gold2);

/// रंगों का मतलब: मोटी पट्टी = ताज़ा (हरी बढ़ा, लाल घटा, सुनहरी लगभग वही), पतली धूसर = पहले
class _Legend extends StatelessWidget {
  const _Legend({required this.recent, required this.before});
  final String recent, before;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    Widget item(Color c, String t, {double h = 8}) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 18, height: h, color: c),
          const SizedBox(width: 5),
          Text(t, style: ts(12, w: FontWeight.w700, c: C.text, h: 1.2).pg),
        ]);
    return Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 5, children: [
      item(G.gold2, s.f('ean_now', {'y': recent})),
      item(G.muted, s.f('ean_before', {'y': before}), h: 3),
      item(G.green, s.t('ean_up')),
      item(G.red, s.t('ean_down')),
    ]);
  }
}

class _Bars extends StatelessWidget {
  const _Bars(this.rows, {required this.lang, required this.compare, this.ranked = false});
  final List<AnalysisRow> rows;
  final String lang;
  final bool ranked;

  /// false = परीक्षा एक ही बार हुई (AEDO): पहले वाला आँकड़ा और पट्टी नहीं
  final bool compare;

  @override
  Widget build(BuildContext context) {
    final max = rows.fold<double>(0, (m, r) => [m, r.now, r.before].reduce((a, b) => a > b ? a : b));
    return Column(children: [
      for (final (i, r) in rows.indexed)
        KitPanel(
          pad: const EdgeInsets.fromLTRB(10, 6, 10, 7),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text.rich(TextSpan(children: [
                  if (ranked) TextSpan(text: '${i + 1}. ', style: ts(14, w: FontWeight.w800, c: G.gold2)),
                  TextSpan(text: r.name(lang), style: ts(14, w: FontWeight.w700, c: C.text, h: 1.2)),
                  if (ranked) TextSpan(text: '  ${r.subject(lang)}', style: ts(11.5, c: G.muted)),
                ])),
              ),
              const SizedBox(width: 8),
              if (r.trend != 0) Icon(r.trend > 0 ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded, color: _tone(r.trend), size: 24),
              Text(_num(r.now), style: ts(17, w: FontWeight.w900, c: _tone(r.trend), h: 1.1)),
              // पहले का आँकड़ा सीधी तुलना के लिए, उसी पंक्ति में
              if (compare) SizedBox(width: 34, child: Text(_num(r.before), textAlign: TextAlign.right, style: ts(12.5, w: FontWeight.w600, c: G.muted, h: 1.1))),
            ]),
            const SizedBox(height: 5),
            _bar(r.now / max, 7, _tone(r.trend)),
            if (compare) ...[const SizedBox(height: 2), _bar(r.before / max, 3, G.muted)],
          ]),
        ),
    ]);
  }

  Widget _bar(double f, double h, Color c) => Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(widthFactor: f.clamp(.004, 1), child: Container(height: h, color: c)),
      );
}
