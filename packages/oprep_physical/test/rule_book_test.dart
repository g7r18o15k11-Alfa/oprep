import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/bmi.dart';
import 'package:oprep_physical/src/run_target.dart';

void main() {
  setUpAll(() => expect(RuleBook.load(File('../../physical_app/assets/rules/pet_rules.json').readAsStringSync()), isTrue));
  PetExam e(String id) => PetExam.fromId(id);
  const m = PetGender.male, f = PetGender.female;
  List<String> bands(PetExam e, PetGender g, PetEvent v) => [for (final b in PetEngine.rules(e, g).rule(v)!.bands) '${b.inclusive ? '' : '<'}${b.limit.toInt()}=${b.marks}'];

  test('the file agrees with the rules that are built in', () {
    // the prohibition constable's advert has the same table as Sipahi: read once by hand, once from the file
    for (final g in PetGender.values) {
      for (final v in [PetEvent.run, PetEvent.highJump, PetEvent.shotPut]) {
        expect(bands(e('br_prohibition'), g, v), bands(PetExam.sipahi, g, v), reason: '$g $v');
      }
    }
    expect(PetEngine.rules(e('br_prohibition'), m).maxTotal, 100);
  });

  test('tests from the file: pass only, their own limits; 1:1 from the advert', () {
    final r = PetEngine.rules(e('br_driver_constable'), f);
    expect((r.available, r.scored, r.run!.passBand.limit, r.run!.distanceMeters), (true, false, 420, 1000));
    expect(PetEngine.score(e('br_operator_constable'), m, const PetResults(runSeconds: 360, highJumpInches: 42, shotPutInches: 180)).qualified, isTrue);
    expect(PetEngine.score(e('br_operator_constable'), m, const PetResults(runSeconds: 361, highJumpInches: 42, shotPutInches: 180)).qualified, isFalse);
    final t = RunTarget.choices(e('br_prohibition'), m, PetEngine.rules(e('br_prohibition'), m).run!);
    expect([for (final x in t) x.coachLapSec], [67, 75, 80, 80]);
  });

  test('what the app cannot time is only shown, with every number', () {
    final r = PetEngine.rules(e('upsc_cds'), m);
    expect(r.available, isFalse);
    final s = PStrings('hi');
    expect([for (final k in r.noteKeys) s.t(k)], containsAll(['दौड़ (2.4 कि.मी.): 10:30 तक', 'पुश-अप: कम से कम 40 बार']));
    expect([for (final k in PetEngine.rules(e('br_forest_guard'), f).noteKeys) s.t(k)], contains('पैदल चाल (14 कि.मी. पैदल): 4 घंटे तक'));
    expect([for (final k in PetEngine.rules(e('upsc_capf_ac'), m).noteKeys) PStrings('en').t(k)], containsAll(['Long Jump: 3.5 m or more, not on the line', '100 m Sprint (100 m): 16 seconds or less']));
  });

  test('nothing that is not checked gets in; names, heights, states', () {
    expect(PetExam.values.map((x) => x.id), isNot(contains('rpf_constable')));
    final s = PStrings('hi');
    for (final x in PetExam.values) {
      expect(s.t('exam_${x.id}'), isNot(startsWith('exam_')));
      for (final g in PetGender.values) {
        for (final row in BodyStandards.forExam(x, g)?.rows ?? const <BodyStandardRow>[]) {
          expect(s.t(row.groupKey), isNot(startsWith('grp_')));
        }
      }
    }
    expect({for (final x in PetExam.values) s.t('exam_short_${x.id}')}.length, PetExam.values.length, reason: 'दो परीक्षाओं का एक ही छोटा नाम नहीं');
    expect(BodyStandards.forExam(e('br_fireman'), m)!.rows.first.heightCm, 165);
    expect(RuleBook.states.first.ready, isTrue);
    expect(RuleBook.of(PetExam.sipahi)!.region, 'bihar');
    expect([for (final x in RuleBook.exams) if (x.testable) x.exam.id].length, 12);
  });

  test('a broken or older file changes nothing', () {
    final n = RuleBook.exams.length;
    expect(RuleBook.load('<html>'), isFalse);
    expect(RuleBook.load('{"schema":1,"data_version":0,"exams":[],"states":[]}'), isFalse);
    expect(RuleBook.exams.length, n);
  });
}
