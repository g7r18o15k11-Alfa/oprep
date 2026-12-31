// नतीजे की सूची: हर प्रश्न का प्रश्न · सही उत्तर · आपका उत्तर · सही/ग़लत/छोड़ा · व्याख्या (हो तो)। परीक्षा-runner (TestScreen) का ResultScreen।
// निदेशक (27 दिसं): सूची को पन्ने का कम से कम आधा हिस्सा, फ़िल्टर "सब / केवल ग़लत / छोड़े", और पूरे पन्ने में खोलने का बटन।
// (प्रश्न-बारिश वाले खेल की अपनी सूची oprep_arcade के drill_play.dart में — वही बातें, वही क्रम।)
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show codeSpans, isReasoning;

import '../content/models.dart';
import 'common.dart';
import 'gfx/game.dart' show ChamferShape, SlantBorder;
import 'question_body.dart';

/// नतीजे/समीक्षा की सूची में क्या दिखे
enum McqFilter { all, wrong, skipped }

/// [f] में आने वाले प्रश्नों के सूचकांक
List<int> mcqFilterIdx(List<Question> qs, Map<int, int> answers, McqFilter f) => [
      for (var i = 0; i < qs.length; i++)
        if (switch (f) {
          McqFilter.all => true,
          McqFilter.wrong => (answers[i] ?? -1) >= 0 && answers[i] != qs[i].answer,
          McqFilter.skipped => (answers[i] ?? -1) < 0,
        })
          i,
    ];

/// तिरछा पतला बटन: दिखने में 38 ([small]: 32), छूने का क्षेत्र 44; [bar] = पढ़ाई के पन्नों की ऊपर वाली सटी पंक्ति (30, अपनी
/// ऊँचाई से ज़्यादा जगह नहीं; छूने में 44 TouchReach से); सुनहरा = मुख्य काम या चुना हुआ
class SlimBtn extends StatelessWidget {
  const SlimBtn(this.label, {super.key, this.icon, this.gold = false, this.small = false, this.bar = false, this.fill, this.tone = C.gold, required this.onTap});
  final String label;
  final IconData? icon;
  final bool gold, small, bar;

  /// भरा हुआ रंग (सफ़ेद अक्षर), जैसे सुनने का बटन
  final Color? fill;
  final Color tone;
  final VoidCallback onTap;

  static const barHeight = 30.0;

  @override
  Widget build(BuildContext context) {
    final fg = fill != null ? Colors.white : gold ? const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF) : C.text;
    return Semantics(
      button: true,
      selected: icon == null ? gold : null,
      label: label,
      excludeSemantics: true,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: bar ? barHeight : Plain.h(44),
          child: Center(
            widthFactor: small ? 1 : null,
            child: Container(
              height: bar ? barHeight : Plain.b(small ? 32 : 38),
              padding: EdgeInsets.symmetric(horizontal: bar ? 6 : 9),
              decoration: ShapeDecoration(
                gradient: gold ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFFFFE08A, 0xFFFFE08A, 0xFF1457B8), Duo(0xFFFFB300, 0xFFFFB300, 0xFF1457B8)]) : null,
                color: fill ?? (gold ? null : const Duo(0xFF16233A, 0xFFF4EBD3, 0xFFF3F6FA)),
                shape: SlantBorder(slant: 7, side: gold || fill != null ? BorderSide.none : BorderSide(color: tone.withValues(alpha: .75), width: 1.3)),
                shadows: gold && !small && !bar ? const [OpGlow(color: Duo(0xFF6B4A0C, 0xFF6B4A0C, 0xFF1457B8), offset: Offset(0, 2.5))] : null,
              ),
              child: Center(
                widthFactor: small ? 1 : null,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (icon != null) ...[Icon(icon, size: 17, color: fg), const SizedBox(width: 4)],
                    Text(label, maxLines: 1, style: TextStyle(fontSize: small || bar ? 13 : 14, color: fg, fontWeight: FontWeight.w900, height: 1.1)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "सब 10 · केवल ग़लत 4 · छोड़े 1" और दाईं ओर [trailing]
class McqFilterBar extends StatelessWidget {
  const McqFilterBar({super.key, required this.questions, required this.answers, required this.value, required this.onChanged, this.trailing});
  final List<Question> questions;
  final Map<int, int> answers;
  final McqFilter value;
  final ValueChanged<McqFilter> onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Row(children: [
      Expanded(
        // जगह कम हो तो तीनों एक बराबर छोटे हों, कोई छिपे नहीं
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final (f, label) in [(McqFilter.all, 'mrv_f_all'), (McqFilter.wrong, 'mrv_f_wrong'), (McqFilter.skipped, 'mrv_f_skip')])
              if (mcqFilterIdx(questions, answers, f) case final idx when f != McqFilter.skipped || idx.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: SlimBtn(s.f(label, {'n': idx.length}), key: ValueKey('mcq_filter_${f.name}'), small: true, gold: f == value, onTap: () => onChanged(f)),
                ),
          ]),
        ),
      ),
      if (trailing != null) ...[const SizedBox(width: 4), trailing!],
    ]);
  }
}

/// बची हुई पूरी ऊँचाई घेरता है (ऊपर से बँधी ऊँचाई चाहिए)
class McqResultBox extends StatefulWidget {
  const McqResultBox({super.key, required this.questions, required this.answers, required this.lang, required this.onExpand, this.lead, this.leadFirst = false, this.times = const {}, this.onOpen});

  /// हर प्रश्न पर लगे सेकंड (सूचकांक से); न पता हो तो नहीं दिखता
  final Map<int, int> times;

  /// पंक्ति छूने पर वही प्रश्न पूरे रूप में (सब विकल्प, व्याख्या, तथ्य, AI टीचर)
  final ValueChanged<int>? onOpen;

  /// दिखने वाले क्रम के प्रश्न (विकल्प-क्रम बदला हुआ) — [answers] इन्हीं के सूचकांक पर
  final List<Question> questions;
  final Map<int, int> answers;

  /// MCQ की भाषा (हिं/EN स्विच)
  final String lang;

  /// "पूरा पन्ना": अभी चुने फ़िल्टर के साथ
  final ValueChanged<McqFilter> onExpand;

  /// सूची के अंत में ("सब" पर), जैसे विषय-वार नतीजा
  final Widget? lead;

  /// [lead] सूची के ऊपर (साप्ताहिक टेस्ट का टॉपिक-वार नतीजा); वरना आख़िर में
  final bool leadFirst;

  @override
  State<McqResultBox> createState() => _McqResultBoxState();
}

class _McqResultBoxState extends State<McqResultBox> {
  final _scroll = ScrollController();
  McqFilter _f = McqFilter.all;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final idx = mcqFilterIdx(widget.questions, widget.answers, _f);
    final lead = _f == McqFilter.all ? widget.lead : null;
    return Container(
      key: const ValueKey('mcq_result_box'),
      decoration: BoxDecoration(color: const Duo(0xFF0E131D, 0xFFFFFDF6, 0xFFFFFFFF), border: Border(top: BorderSide(color: C.gold.withValues(alpha: .5)))),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: McqFilterBar(
            questions: widget.questions,
            answers: widget.answers,
            value: _f,
            onChanged: (f) => setState(() => _f = f),
            trailing: SlimBtn(s.t('mrv_full'), key: const ValueKey('review_all'), icon: Icons.open_in_full_rounded, small: true, tone: C.mcq, onTap: () => widget.onExpand(_f)),
          ),
        ),
        Expanded(
          child: Scrollbar(
            controller: _scroll,
            thumbVisibility: true,
            child: ListView.separated(
              key: ValueKey(_f),
              controller: _scroll,
              padding: EdgeInsets.fromLTRB(10, 0, 12, 12 + MediaQuery.paddingOf(context).bottom),
              itemCount: idx.isEmpty ? 1 : idx.length + (lead == null ? 0 : 1),
              separatorBuilder: (_, _) => const SizedBox(height: 7),
              itemBuilder: (context, k) => idx.isEmpty ? const McqNoWrong() : switch (lead != null && widget.leadFirst ? k - 1 : k) {
                -1 => lead!,
                final i when i < idx.length => _row(context, idx[i]),
                _ => lead!,
              },
            ),
          ),
        ),
      ]),
    );
  }

  Widget _row(BuildContext context, int i) {
    final s = AppScope.of(context).s;
    final q = widget.questions[i];
    final show = q.showLang(widget.lang);
    final pick = widget.answers[i];
    final skipped = pick == null || pick < 0;
    final ok = !skipped && pick == q.answer;
    final col = ok ? C.easy : (skipped ? C.muted : C.hard);
    String opt(int k) => '(${String.fromCharCode(65 + k)}) ${optionLine(q, show, k)}';
    final exp = q.explanation(show);
    TextSpan code(String v, TextStyle st) {
      final l = codeSpans(v, reasoning: isReasoning(q.subject));
      return l == null ? TextSpan(text: v, style: st) : TextSpan(children: l, style: st);
    }

    Widget kv(String k, String v, Color c) => Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text.rich(TextSpan(children: [
            TextSpan(text: '$k: ', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: C.muted)),
            code(v, TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: c, height: 1.35)),
          ])),
        );
    final sec = widget.times[i];
    return OpGesture(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onOpen == null ? null : () => widget.onOpen!(i),
      child: Container(
      key: ValueKey('mcq_result_$i'),
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
      decoration: ShapeDecoration(color: C.tint(col, .07), shape: ChamferShape(cut: 7, side: BorderSide(color: col.withValues(alpha: .55)))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(s.f('mrv_q', {'i': i + 1}), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: Plain.title(C.gold))),
          if (sec != null && sec > 0) ...[const SizedBox(width: 10), QTimeTag(sec, key: ValueKey('mcq_sec_$i'))],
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
        QuestionBody(q: q, lang: show, dense: true, table: !MatchAnswerTable.canShow(q, show)),
        if (MatchAnswerTable.canShow(q, show)) ...[const SizedBox(height: 6), MatchAnswerTable(q: q, lang: show, chosen: pick, dense: true)],
        kv(s.t('mrv_correct'), opt(q.answer), C.greenText),
        kv(s.t('mrv_yours'), skipped ? s.t('mrv_none') : opt(pick), ok ? C.greenText : (skipped ? C.muted : C.redText)),
        if (exp != null && exp.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '${s.t('explanation')} ▸ ', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: C.easy)),
              code(exp, const TextStyle(fontSize: 13.5, height: 1.45, color: C.text)),
              if (show == 'en' && !q.hasExplanation('en')) TextSpan(text: '\n${s.t('exp_hi_only')}', style: tiny),
            ])),
          ),
      ]),
      ),
    );
  }
}

/// "⏱ 42 से": इस प्रश्न पर लगा समय
class QTimeTag extends StatelessWidget {
  const QTimeTag(this.seconds, {super.key, this.onPage = false});
  final int seconds;

  /// सीधे पन्ने की पृष्ठभूमि पर (लाइट थीम में वह गहरी है)
  final bool onPage;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.timer_outlined, size: 14, color: onPage ? C.muted.pg : C.muted),
        const SizedBox(width: 3),
        Text(seconds < 60 ? AppScope.of(context).s.f('mrv_sec', {'n': seconds}) : fmtClock(seconds), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: onPage ? C.muted.pg : C.muted)),
      ]);
}

/// "केवल ग़लत" पर कोई प्रश्न न हो
class McqNoWrong extends StatelessWidget {
  const McqNoWrong({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Text(AppScope.of(context).s.t('mrv_no_wrong'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: C.greenText)),
      );
}
