import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show G;
import 'package:oprep_style/plain.dart';

import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../strings.dart';
import '../theme.dart';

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
        if (exam == PetExam.sscgd) Text(s.t('region_${region.id}'), style: pSmall.copyWith(color: PC.muted.pg)),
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
      ]),
    ));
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
