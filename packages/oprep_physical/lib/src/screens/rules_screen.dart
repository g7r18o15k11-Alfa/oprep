import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show G;
import 'package:oprep_style/plain.dart';

import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/game.dart';
import '../widgets/watch_ui.dart';

/// PET rules and mark bands for one exam & gender, with sources from info.json.
class PetRulesScreen extends StatelessWidget {
  const PetRulesScreen({super.key, required this.exam, required this.gender, required this.lang, this.region = PetRegion.general});
  final PetExam exam;
  final PetGender gender;
  final PetRegion region;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final s = PStrings(lang);
    final r = PetEngine.rules(exam, gender, region: region);
    return themed(Scaffold(
      appBar: pAppBar(context, s.t('rules_title')),
      body: ListView(padding: PS.page, children: [
        Text('${examName(s, exam)} · ${s.t('gender_${gender.id}')}', style: pH2.copyWith(color: Plain.title(PC.text.pg))),
        _ExamRules(rules: r, s: s),
      ]),
    ));
  }
}

/// Every exam's rules on one page, one strip each; the chosen exam is open.
class AllRulesScreen extends StatefulWidget {
  const AllRulesScreen({super.key, required this.exam, required this.exams, required this.gender, required this.lang, this.region = PetRegion.general});
  final PetExam exam;
  final List<PetExam> exams;
  final PetGender gender;
  final PetRegion region;
  final String lang;
  @override
  State<AllRulesScreen> createState() => _AllRulesScreenState();
}

class _AllRulesScreenState extends State<AllRulesScreen> {
  late final _open = {widget.exam};

  @override
  Widget build(BuildContext context) {
    final s = PStrings(widget.lang);
    // every exam there is, the student's own first
    final all = {widget.exam, ...widget.exams, ...PetExam.values};
    return themed(Scaffold(
      appBar: pAppBar(context, s.t('pn_rules')),
      body: PageBack(
        child: ListView(padding: PS.page, children: [
          GoldHead('${s.t('rules_all')} · ${s.t('gender_${widget.gender.id}')}'),
          const SizedBox(height: 8),
          for (final (i, e) in all.indexed) ...[
            LineRow(
              key: ValueKey('rules_${e.id}'),
              icon: Icons.menu_book_rounded,
              color: WC.badges[i % WC.badges.length],
              label: examName(s, e),
              height: 44,
              line: true,
              end: LineRow.fold(_open.contains(e)),
              onTap: () => setState(() => _open.contains(e) ? _open.remove(e) : _open.add(e)),
            ),
            if (_open.contains(e))
              Padding(padding: const EdgeInsets.fromLTRB(4, 6, 4, 4), child: _ExamRules(rules: PetEngine.rules(e, widget.gender, region: widget.region), s: s)),
            const SizedBox(height: 8),
          ],
        ]),
      ),
    ));
  }
}

class _ExamRules extends StatelessWidget {
  const _ExamRules({required this.rules, required this.s});
  final ExamPetRules rules;
  final PStrings s;
  @override
  Widget build(BuildContext context) {
    final r = rules;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (r.exam == PetExam.sscgd) Text(s.t('region_${r.region.id}'), style: pSmall.copyWith(color: PC.muted.pg)),
      if (!r.available)
        PNote(s.t(r.unavailableKey!) + (r.secondary ? ' (${s.t('secondary_src')})' : ''))
      else ...[
        if (r.scored) Text(s.f('total_max', {'n': r.maxTotal}), style: numStyle(17, color: Plain.title(PC.lime.pg))),
        if (r.scored && r.meritByPet) Text(s.t('merit_by_pet'), style: pSmall.copyWith(color: PC.muted.pg)) else if (!r.scored) Text(s.t('qualifying_only'), style: pSmall.copyWith(color: PC.muted.pg)),
        const SizedBox(height: 6),
        for (final e in r.events) ...[_EventRules(rule: e, s: s), SizedBox(height: PS.gap)],
        for (final k in r.noteKeys) ...[PNote(s.t(k)), SizedBox(height: PS.gap)],
      ],
      Text('${s.t('source')}:', style: pSmall.copyWith(color: PC.muted.pg)),
      for (final u in r.sources) SelectableText(u, style: pSmall.copyWith(color: PC.faint.pg, fontSize: 12)),
    ]);
  }
}

class _EventRules extends StatelessWidget {
  const _EventRules({required this.rule, required this.s});
  final EventRule rule;
  final PStrings s;

  @override
  Widget build(BuildContext context) {
    return PBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(eventName(s, rule.event), style: pH2.copyWith(color: Plain.title(PC.text)))),
          if (rule.scored) PTag(s.f('max_marks', {'n': rule.maxMarks}), fg: PC.lime, bg: PC.limeDark) else PTag(s.t('must_qualify')),
        ]),
        if (rule.implementKey != null) Text(s.t(rule.implementKey!), style: pSmall),
        // गड्ढा/ज़िग-ज़ैग: "पास करना ज़रूरी" ऊपर के निशान पर ही लिखा है
        if (!rule.boolean) ...[
          const SizedBox(height: 4),
          for (final (i, b) in rule.bands.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Expanded(child: Text(bandText(s, rule, b), style: pBody)),
                Text(rule.scored ? s.f('marks_n', {'n': b.marks}) : s.t('pass'), style: numStyle(nRow, color: !rule.scored ? PC.greenText : (i == 0 ? G.cyan : (b.marks / rule.maxMarks >= .6 ? PC.greenText : PC.yellowText)))),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [
              Expanded(child: Text(rule.zeroBelow ? zeroBandText(s, rule) : s.t('else_fail'), style: pBody.copyWith(color: PC.muted))),
              Text(rule.zeroBelow ? s.f('marks_n', {'n': 0}) : s.t('fail'), style: numStyle(nRow, color: rule.zeroBelow ? PC.yellowText : PC.redText)),
            ]),
          ),
        ],
        if (rule.noteKey != null) ...[const SizedBox(height: 6), Text(s.t(rule.noteKey!), style: pSmall.copyWith(color: PC.yellowText))],
      ]),
    );
  }
}
