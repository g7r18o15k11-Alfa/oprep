import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../strings.dart';
import '../theme.dart';

/// Score summary: total (scored exams) or pass/fail, per-event rows, improvement tips.
class PetScoreCard extends StatelessWidget {
  const PetScoreCard({super.key, required this.score, required this.s, this.header, this.showTips = true});
  final PetScore score;
  final PStrings s;
  final String? header;
  final bool showTips;

  @override
  Widget build(BuildContext context) {
    final sc = score;
    final failed = sc.failed;
    final Widget headline;
    if (sc.scored) {
      headline = Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('${sc.total}', style: numStyle(44, color: failed.isEmpty ? PC.lime : PC.redText)),
        Padding(padding: const EdgeInsets.only(bottom: 6, left: 4), child: Text('/ ${sc.maxTotal}', style: numStyle(20, color: PC.muted))),
        const SizedBox(width: 8),
        Expanded(child: Align(alignment: Alignment.centerRight, child: _status(sc))),
      ]);
    } else {
      headline = Row(children: [Expanded(child: Text(s.t('qualifying_only'), style: pSmall)), const SizedBox(width: 8), _status(sc)]);
    }
    return PBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (header != null) ...[Text(header!, style: pSmall), const SizedBox(height: 4)],
        headline,
        if (sc.scored && sc.rules.meritByPet) Text(s.t('merit_by_pet'), style: pSmall),
        if (!sc.complete && sc.failed.isEmpty) Text(s.t('incomplete_note'), style: pSmall.copyWith(color: PC.yellowText)),
        if (failed.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(s.f('failed_in', {'events': failed.map((e) => eventName(s, e.event)).join(', ')}),
              style: const TextStyle(fontFamily: 'Mukta', fontSize: 14, fontWeight: FontWeight.w700, color: PC.redText)),
          if (sc.scored) Text(s.f('other_marks', {'n': sc.total}), style: pSmall),
        ],
        const SizedBox(height: 10),
        for (final e in sc.events) _EventRow(e: e, s: s),
        if (showTips && sc.tips.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(s.t('tips_title'), style: const TextStyle(fontFamily: 'Mukta', fontSize: 14, fontWeight: FontWeight.w800, color: PC.lime)),
          const SizedBox(height: 4),
          for (final t in sc.tips.take(3))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(t.kind == TipKind.toPass ? Icons.priority_high : Icons.trending_up,
                    size: 18, color: t.kind == TipKind.toPass ? PC.redText : PC.lime),
                const SizedBox(width: 6),
                Expanded(child: Text(tipText(s, t), style: pBody.copyWith(fontSize: 15))),
              ]),
            ),
        ],
      ]),
    );
  }

  Widget _status(PetScore sc) {
    if (!sc.complete && sc.failed.isEmpty) return PTag(s.t('incomplete'), fg: PC.yellowText, bg: PC.yellowBg);
    return sc.failed.isEmpty
        ? PTag(s.t('qualified'), fg: PC.greenText, bg: PC.greenBg)
        : PTag(s.t('not_qualified'), fg: PC.redText, bg: PC.redBg);
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.e, required this.s});
  final EventScore e;
  final PStrings s;

  @override
  Widget build(BuildContext context) {
    final color = !e.entered ? PC.faint : (e.passed ? PC.text : PC.redText);
    String right;
    if (!e.entered) {
      right = '–';
    } else if (e.rule.scored) {
      right = e.passed ? '${e.marks}/${e.maxMarks}' : s.t('fail');
    } else {
      right = e.passed ? s.t('pass') : s.t('fail');
    }
    final marginTip = e.tip != null && e.tip!.kind == TipKind.margin ? tipText(s, e.tip!) : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(eventName(s, e.event), style: pBody.copyWith(color: color)),
            Text(fmtEventValue(s, e.event, e.value, wholeFeet: e.rule.wholeFeet) + (marginTip != null ? ' · $marginTip' : ''), style: pSmall),
          ]),
        ),
        Text(right, style: numStyle(18, color: !e.entered ? PC.faint : (e.passed ? PC.lime : PC.redText))),
      ]),
    );
  }
}

/// असंभव जैसी नाप पर सहेजने से पहले का सवाल: "क्या यह सही है?"
class SanityQuestion extends StatelessWidget {
  const SanityQuestion({super.key, required this.s, required this.values, required this.onYes, required this.onFix});
  final PStrings s;
  final List<(EventRule, num)> values;
  final VoidCallback onYes, onFix;

  @override
  Widget build(BuildContext context) => PBox(
        key: const ValueKey('ph_sanity'),
        border: PC.yellow,
        color: PC.yellowBg,
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.t('q_right'), style: pH2.copyWith(color: PC.yellowText), textAlign: TextAlign.center),
          for (final (r, v) in values)
            Text('${eventName(s, r.event)} ${fmtEventValue(s, r.event, v, wholeFeet: r.wholeFeet)}', style: pBody.copyWith(fontWeight: FontWeight.w800), textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(child: PButton(label: s.t('q_fix'), outline: true, onPressed: onFix)),
            const SizedBox(width: 10),
            Expanded(child: PButton(label: s.t('done'), onPressed: onYes)),
          ]),
        ]),
      );
}
