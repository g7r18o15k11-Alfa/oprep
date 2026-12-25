// फ़ोन-जाँच 3 (निदेशक, 20 दिसं), खंड B: हर test-MCQ के बाद नतीजे में scroll होने वाला डिब्बा —
// हर प्रश्न: प्रश्न · सही उत्तर · आपका उत्तर · सही/ग़लत/छोड़ा · व्याख्या (हो तो)। परीक्षा-runner (TestScreen) का ResultScreen।
// (प्रश्न-बारिश वाले खेल का अपना डिब्बा oprep_arcade के drill_play.dart में — वही बातें, वही क्रम।)
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import 'common.dart';
import 'gfx/game.dart' show ChamferShape, SlantBorder;

class McqResultBox extends StatefulWidget {
  const McqResultBox({super.key, required this.questions, required this.answers, required this.lang});

  /// दिखने वाले क्रम के प्रश्न (विकल्प-क्रम बदला हुआ) — [answers] इन्हीं के सूचकांक पर
  final List<Question> questions;
  final Map<int, int> answers;

  /// MCQ की भाषा (हिं/EN स्विच)
  final String lang;

  @override
  State<McqResultBox> createState() => _McqResultBoxState();
}

class _McqResultBoxState extends State<McqResultBox> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final qs = widget.questions;
    final a = widget.answers;
    var right = 0, wrong = 0;
    for (var i = 0; i < qs.length; i++) {
      final x = a[i];
      if (x == null || x < 0) continue;
      x == qs[i].answer ? right++ : wrong++;
    }
    final h = (MediaQuery.sizeOf(context).height * 0.5).clamp(220.0, 440.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // शीर्षक और गिनती — जगह कम हो (320 dp, बड़ी गिनती) तो गिनती अगली पंक्ति में
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 2, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.fact_check_rounded, color: C.gold, size: 20),
          const SizedBox(width: 6),
          Text(s.t('mrv_title'), maxLines: 1, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: C.gold)),
        ]),
        Text(s.f('mrv_sum', {'c': right, 'w': wrong, 'k': qs.length - right - wrong}), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: C.text)),
      ]),
      const SizedBox(height: 6),
      Container(
        key: const ValueKey('mcq_result_box'),
        height: h,
        decoration: ShapeDecoration(color: const Duo(0xFF0E131D, 0xFFFFFDF6), shape: ChamferShape(cut: 10, side: BorderSide(color: C.gold.withValues(alpha: .5)))),
        child: Scrollbar(
          controller: _scroll,
          thumbVisibility: true,
          // डिब्बे का अंत/शुरुआत आने पर उँगली का खिसकना पूरे पन्ने को खिसकाए (डिब्बा पन्ने को "फँसाए" नहीं)
          child: NotificationListener<OverscrollNotification>(
            onNotification: (n) => chainOverscroll(context, n),
            child: ListView.separated(
            physics: const ClampingScrollPhysics(),
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
            itemCount: qs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 7),
            itemBuilder: (context, i) => _row(context, i),
          ),
          ),
        ),
      ),
    ]);
  }

  Widget _row(BuildContext context, int i) {
    final s = AppScope.of(context).s;
    final q = widget.questions[i];
    final show = q.showLang(widget.lang);
    final opts = q.options(show);
    final pick = widget.answers[i];
    final skipped = pick == null || pick < 0;
    final ok = !skipped && pick == q.answer;
    final col = ok ? C.easy : (skipped ? C.muted : C.hard);
    String opt(int k) => '(${String.fromCharCode(65 + k)}) ${k < opts.length ? opts[k] : ''}';
    final exp = q.explanation(show);
    Widget kv(String k, String v, Color c) => Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text.rich(TextSpan(children: [
            TextSpan(text: '$k: ', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: C.muted)),
            TextSpan(text: v, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: c, height: 1.35)),
          ])),
        );
    return Container(
      key: ValueKey('mcq_result_$i'),
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
      decoration: ShapeDecoration(color: C.tint(col, .07), shape: ChamferShape(cut: 7, side: BorderSide(color: col.withValues(alpha: .55)))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(s.f('mrv_q', {'i': i + 1}), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: C.gold)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: ShapeDecoration(color: C.tint(col, .2), shape: SlantBorder(slant: 5, side: BorderSide(color: col))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(ok ? Icons.check_rounded : (skipped ? Icons.remove_rounded : Icons.close_rounded), size: 14, color: col),
              const SizedBox(width: 2),
              Text(s.t(ok ? 'mrv_right' : (skipped ? 'mrv_skip' : 'mrv_wrong')), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: col, height: 1.1)),
            ]),
          ),
        ]),
        const SizedBox(height: 4),
        Text(q.text(show), maxLines: 10, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.4, color: C.text)),
        kv(s.t('mrv_correct'), opt(q.answer), C.greenText),
        kv(s.t('mrv_yours'), skipped ? s.t('mrv_none') : opt(pick), ok ? C.greenText : (skipped ? C.muted : C.redText)),
        if (exp != null && exp.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '${s.t('explanation')} ▸ ', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: C.easy)),
              TextSpan(text: exp, style: const TextStyle(fontSize: 13.5, height: 1.45, color: C.text)),
              if (show == 'en' && !q.hasExplanation('en')) TextSpan(text: '\n${s.t('exp_hi_only')}', style: tiny),
            ])),
          ),
      ]),
    );
  }
}

/// भीतरी scroll-डिब्बे का overscroll बाहरी पन्ने ([context] के ऊपर वाला Scrollable) को दें
bool chainOverscroll(BuildContext context, OverscrollNotification n) {
  if (n.dragDetails == null) return false;
  final outer = Scrollable.maybeOf(context)?.position;
  if (outer == null || !outer.hasContentDimensions) return false;
  final to = (outer.pixels + n.overscroll).clamp(outer.minScrollExtent, outer.maxScrollExtent);
  if (to != outer.pixels) outer.jumpTo(to);
  return true;
}
