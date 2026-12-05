// PET engine: every band boundary from content/<exam>/info.json (checked 2026-11-28).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/format.dart' show fmtEventValue;

const m = PetGender.male, f = PetGender.female;

int? marksOf(PetExam e, PetGender g, PetEvent ev, num v, {PetRegion region = PetRegion.general}) {
  final r = PetEngine.rules(e, g, region: region).rule(ev)!;
  final s = PetEngine.scoreEvent(r, v);
  return s.passed ? s.marks : null; // null = fail
}

bool passes(PetExam e, PetGender g, PetEvent ev, num v, {PetRegion region = PetRegion.general}) =>
    PetEngine.scoreEvent(PetEngine.rules(e, g, region: region).rule(ev)!, v).passed;

Map<String, dynamic>? info(String exam) {
  final file = File('/home/claude/oprep/content/$exam/info.json');
  if (!file.existsSync()) return null;
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

void main() {
  group('Sipahi (CSBC 01/2025) — run', () {
    test('male 1 mile: <5:00=50, 5:00–5:20=40, ≤5:40=30, ≤6:00=20, >6:00 fail', () {
      expect(marksOf(PetExam.sipahi, m, PetEvent.run, 299), 50);
      expect(marksOf(PetExam.sipahi, m, PetEvent.run, 299.9), 50);
      expect(marksOf(PetExam.sipahi, m, PetEvent.run, 300), 40); // "5 मिनट से 5:20 तक"
      expect(marksOf(PetExam.sipahi, m, PetEvent.run, 320), 40);
      expect(marksOf(PetExam.sipahi, m, PetEvent.run, 320.1), 30);
      expect(marksOf(PetExam.sipahi, m, PetEvent.run, 340), 30);
      expect(marksOf(PetExam.sipahi, m, PetEvent.run, 341), 20);
      expect(marksOf(PetExam.sipahi, m, PetEvent.run, 360), 20);
      expect(marksOf(PetExam.sipahi, m, PetEvent.run, 360.1), isNull);
      expect(PetEngine.rules(PetExam.sipahi, m).run!.distanceMeters, closeTo(1609.3, 0.1));
    });
    test('female 1 km: <4:00=50, ≤4:20=40, ≤4:40=30, ≤5:00=20, >5:00 fail', () {
      expect(marksOf(PetExam.sipahi, f, PetEvent.run, 239), 50);
      expect(marksOf(PetExam.sipahi, f, PetEvent.run, 240), 40);
      expect(marksOf(PetExam.sipahi, f, PetEvent.run, 260), 40);
      expect(marksOf(PetExam.sipahi, f, PetEvent.run, 261), 30);
      expect(marksOf(PetExam.sipahi, f, PetEvent.run, 280), 30);
      expect(marksOf(PetExam.sipahi, f, PetEvent.run, 281), 20);
      expect(marksOf(PetExam.sipahi, f, PetEvent.run, 300), 20);
      expect(marksOf(PetExam.sipahi, f, PetEvent.run, 301), isNull);
      expect(PetEngine.rules(PetExam.sipahi, f).run!.distanceMeters, 1000);
    });
  });

  group('Sipahi — high jump (reached height)', () {
    test('male 4\'=13, 4\'4"=17, 4\'8"=21, 5\'=25, below 4\' fail', () {
      expect(marksOf(PetExam.sipahi, m, PetEvent.highJump, 47), isNull);
      expect(marksOf(PetExam.sipahi, m, PetEvent.highJump, 48), 13);
      expect(marksOf(PetExam.sipahi, m, PetEvent.highJump, 51), 13);
      expect(marksOf(PetExam.sipahi, m, PetEvent.highJump, 52), 17);
      expect(marksOf(PetExam.sipahi, m, PetEvent.highJump, 55), 17);
      expect(marksOf(PetExam.sipahi, m, PetEvent.highJump, 56), 21);
      expect(marksOf(PetExam.sipahi, m, PetEvent.highJump, 59), 21);
      expect(marksOf(PetExam.sipahi, m, PetEvent.highJump, 60), 25);
      expect(marksOf(PetExam.sipahi, m, PetEvent.highJump, 66), 25);
    });
    test('female 3\'=13, 3\'4"=17, 3\'8"=21, 4\'=25, below 3\' fail', () {
      expect(marksOf(PetExam.sipahi, f, PetEvent.highJump, 35), isNull);
      expect(marksOf(PetExam.sipahi, f, PetEvent.highJump, 36), 13);
      expect(marksOf(PetExam.sipahi, f, PetEvent.highJump, 39), 13);
      expect(marksOf(PetExam.sipahi, f, PetEvent.highJump, 40), 17);
      expect(marksOf(PetExam.sipahi, f, PetEvent.highJump, 44), 21);
      expect(marksOf(PetExam.sipahi, f, PetEvent.highJump, 47), 21);
      expect(marksOf(PetExam.sipahi, f, PetEvent.highJump, 48), 25);
    });
  });

  group('Sipahi — shot put (WHOLE FEET only, director\'s decision)', () {
    test('male 16 lb: <16 fail, 16–17=9, 18=13, 19=17, 20=21, 21+=25', () {
      expect(marksOf(PetExam.sipahi, m, PetEvent.shotPut, ftIn(15)), isNull);
      expect(marksOf(PetExam.sipahi, m, PetEvent.shotPut, ftIn(15, 11)), isNull);
      expect(marksOf(PetExam.sipahi, m, PetEvent.shotPut, ftIn(16)), 9);
      expect(marksOf(PetExam.sipahi, m, PetEvent.shotPut, ftIn(17)), 9);
      expect(marksOf(PetExam.sipahi, m, PetEvent.shotPut, ftIn(17, 11)), 9); // inches ignored
      expect(marksOf(PetExam.sipahi, m, PetEvent.shotPut, ftIn(18)), 13);
      expect(marksOf(PetExam.sipahi, m, PetEvent.shotPut, ftIn(18, 6)), 13);
      expect(marksOf(PetExam.sipahi, m, PetEvent.shotPut, ftIn(19)), 17);
      expect(marksOf(PetExam.sipahi, m, PetEvent.shotPut, ftIn(20)), 21);
      expect(marksOf(PetExam.sipahi, m, PetEvent.shotPut, ftIn(20, 11)), 21);
      expect(marksOf(PetExam.sipahi, m, PetEvent.shotPut, ftIn(21)), 25);
      expect(marksOf(PetExam.sipahi, m, PetEvent.shotPut, ftIn(24)), 25);
    });
    test('female 12 lb: <12 fail, 12–13=9, 14=13, 15=17, 16=21, 17+=25', () {
      expect(marksOf(PetExam.sipahi, f, PetEvent.shotPut, ftIn(11)), isNull);
      expect(marksOf(PetExam.sipahi, f, PetEvent.shotPut, ftIn(11, 11)), isNull);
      expect(marksOf(PetExam.sipahi, f, PetEvent.shotPut, ftIn(12)), 9);
      expect(marksOf(PetExam.sipahi, f, PetEvent.shotPut, ftIn(13)), 9);
      expect(marksOf(PetExam.sipahi, f, PetEvent.shotPut, ftIn(13, 9)), 9);
      expect(marksOf(PetExam.sipahi, f, PetEvent.shotPut, ftIn(14)), 13);
      expect(marksOf(PetExam.sipahi, f, PetEvent.shotPut, ftIn(15)), 17);
      expect(marksOf(PetExam.sipahi, f, PetEvent.shotPut, ftIn(16)), 21);
      expect(marksOf(PetExam.sipahi, f, PetEvent.shotPut, ftIn(16, 11)), 21);
      expect(marksOf(PetExam.sipahi, f, PetEvent.shotPut, ftIn(17)), 25);
      expect(marksOf(PetExam.sipahi, f, PetEvent.shotPut, ftIn(19)), 25);
    });
    test('alfaacademy.in calculator slabs', () {
      List<(int, int)> slabs(PetGender g) =>
          [for (final b in PetEngine.rules(PetExam.sipahi, g).rule(PetEvent.shotPut)!.bands.reversed) ((b.limit / 12).round(), b.marks)];
      expect(slabs(m), [(16, 9), (18, 13), (19, 17), (20, 21), (21, 25)]);
      expect(slabs(f), [(12, 9), (14, 13), (15, 17), (16, 21), (17, 25)]);
    });
    test('old saved entries with inches are floored (score and display)', () {
      final old = PetTestEntry.fromJson({
        'date': '2026-11-16',
        'exam': 'sipahi',
        'gender': 'male',
        'results': {'run_s': 330, 'hj_in': 52, 'sp_in': ftIn(17, 6)},
      });
      expect(old.results.shotPutFeet, 17);
      final sc = PetEngine.score(old.exam, old.gender, old.results);
      final sp = sc.events.firstWhere((e) => e.event == PetEvent.shotPut);
      expect(sp.value, ftIn(17));
      expect(sp.marks, 9);
      expect(fmtEventValue(const PStrings('hi'), PetEvent.shotPut, ftIn(17, 6)), '17 फ़ीट');
      expect(fmtEventValue(const PStrings('en'), PetEvent.shotPut, ftIn(17, 6)), '17 ft');
      // JSON stays backward-compatible ('sp_in')
      expect(old.toJson()['results'], {'run_s': 330.0, 'hj_in': 52, 'sp_in': 210});
    });
    test('rules-screen band text in whole feet', () {
      final r = PetEngine.rules(PetExam.sipahi, m).rule(PetEvent.shotPut)!;
      const hi = PStrings('hi');
      expect([for (final b in r.bands) bandText(hi, r, b)], ['21 फ़ीट या ज़्यादा', '20 फ़ीट', '19 फ़ीट', '18 फ़ीट', '16–17 फ़ीट']);
      final fr = PetEngine.rules(PetExam.sipahi, f).rule(PetEvent.shotPut)!;
      expect(bandText(const PStrings('en'), fr, fr.bands.last), '12–13 ft');
      expect(r.noteKey, 'note_shot_whole_feet');
    });
  });

  group('Sipahi — totals and tips', () {
    test('max 100, merit by PET, no long jump', () {
      for (final g in PetGender.values) {
        final r = PetEngine.rules(PetExam.sipahi, g);
        expect(r.maxTotal, 100);
        expect(r.meritByPet, isTrue);
        expect(r.rule(PetEvent.longJump), isNull);
        expect(r.run!.maxMarks, 50);
        expect(r.rule(PetEvent.highJump)!.maxMarks, 25);
        expect(r.rule(PetEvent.shotPut)!.maxMarks, 25);
      }
    });
    test('total, qualified, weakest', () {
      final s = PetEngine.score(PetExam.sipahi, m, PetResults(runSeconds: 298, highJumpInches: 50, shotPutInches: ftIn(19, 6)));
      expect(s.total, 50 + 13 + 17); // shot 19'6" counts as 19 ft = 17
      expect(s.qualified, isTrue);
      expect(s.weakest, PetEvent.highJump);
    });
    test('failed event → not qualified, listed first in tips', () {
      final s = PetEngine.score(PetExam.sipahi, m, PetResults(runSeconds: 365, highJumpInches: 60, shotPutInches: ftIn(20, 6)));
      expect(s.qualified, isFalse);
      expect(s.failed.map((e) => e.event), [PetEvent.run]);
      expect(s.tips.first.kind, TipKind.toPass);
      expect(s.tips.first.delta, 5);
      expect(s.tips.first.gainMarks, 20);
      expect(s.weakest, PetEvent.run);
    });
    test('incomplete entry is not qualified', () {
      final s = PetEngine.score(PetExam.sipahi, m, const PetResults(runSeconds: 290));
      expect(s.complete, isFalse);
      expect(s.qualified, isFalse);
      expect(s.total, 50);
    });
    test('next-band tips', () {
      PetTip tip(PetGender g, PetEvent ev, num v) => PetEngine.scoreEvent(PetEngine.rules(PetExam.sipahi, g).rule(ev)!, v).tip!;
      // "दौड़ में 18 सेकंड कम = +10 अंक"
      final t1 = tip(m, PetEvent.run, 338);
      expect((t1.kind, t1.delta, t1.gainMarks), (TipKind.nextBand, 18, 10));
      // 5:10 → 40; 50 needs under 5:00 → 4:59
      final t2 = tip(m, PetEvent.run, 310);
      expect((t2.delta, t2.gainMarks), (11, 10));
      // fractional times round up
      expect(tip(m, PetEvent.run, 330.4).delta, 11);
      // female shot 13 ft → 9; next band 14 ft → +1 ft (12 in) → +4
      final t3 = tip(f, PetEvent.shotPut, ftIn(13, 8));
      expect((t3.delta, t3.gainMarks), (12, 4));
      // male shot 16'6" (=16 ft) → 9; 18 ft needed → +2 ft → +4
      final t3b = tip(m, PetEvent.shotPut, ftIn(16, 6));
      expect((t3b.delta, t3b.gainMarks), (24, 4));
      // male HJ 4'2" → 13; 4'4" → +2 in → +4
      final t4 = tip(m, PetEvent.highJump, 50);
      expect((t4.delta, t4.gainMarks), (2, 4));
      // top band: no tip
      expect(PetEngine.scoreEvent(PetEngine.rules(PetExam.sipahi, m).run!, 290).tip, isNull);
      // shot put fail: 15'9" counts as 15 ft → need 1 more foot for 9 marks
      final t5 = tip(m, PetEvent.shotPut, ftIn(15, 9));
      expect((t5.kind, t5.delta, t5.gainMarks), (TipKind.toPass, 12, 9));
    });
    test('tip text (hi/en)', () {
      final t = PetEngine.scoreEvent(PetEngine.rules(PetExam.sipahi, m).run!, 338).tip!;
      expect(tipText(const PStrings('hi'), t), 'दौड़ में 18 सेकंड कम = +10 अंक');
      expect(tipText(const PStrings('en'), t), '18 s faster in the run = +10 marks');
      final s = PetEngine.scoreEvent(PetEngine.rules(PetExam.sipahi, f).rule(PetEvent.shotPut)!, ftIn(13, 6)).tip!;
      expect(tipText(const PStrings('hi'), s), 'गोला फेंक में 1 फ़ीट ज़्यादा = +4 अंक');
      expect(tipText(const PStrings('en'), s), '1 ft more in Shot put = +4 marks');
      final p = PetEngine.scoreEvent(PetEngine.rules(PetExam.sipahi, m).rule(PetEvent.shotPut)!, ftIn(15, 9)).tip!;
      expect(tipText(const PStrings('hi'), p), 'पास होने के लिए गोला फेंक में 1 फ़ीट और चाहिए');
      expect(tipText(const PStrings('hi'), p), isNot(contains('इंच')));
    });
  });

  group('Daroga (BPSSC 05/2025) — pass/fail', () {
    test('male: run 1 mile ≤6:30, HJ ≥4ft, LJ ≥12ft, shot 16lb ≥16ft', () {
      expect(passes(PetExam.daroga, m, PetEvent.run, 390), isTrue);
      expect(passes(PetExam.daroga, m, PetEvent.run, 390.5), isFalse);
      expect(passes(PetExam.daroga, m, PetEvent.highJump, 48), isTrue);
      expect(passes(PetExam.daroga, m, PetEvent.highJump, 47), isFalse);
      expect(passes(PetExam.daroga, m, PetEvent.longJump, 144), isTrue);
      expect(passes(PetExam.daroga, m, PetEvent.longJump, 143), isFalse);
      expect(passes(PetExam.daroga, m, PetEvent.shotPut, ftIn(16)), isTrue);
      expect(passes(PetExam.daroga, m, PetEvent.shotPut, ftIn(15, 11)), isFalse); // whole feet: 15 ft
    });
    test('female: run 1 km ≤6:00, HJ ≥3ft, LJ ≥9ft, shot 12lb ≥10ft', () {
      expect(passes(PetExam.daroga, f, PetEvent.run, 360), isTrue);
      expect(passes(PetExam.daroga, f, PetEvent.run, 361), isFalse);
      expect(passes(PetExam.daroga, f, PetEvent.highJump, 36), isTrue);
      expect(passes(PetExam.daroga, f, PetEvent.highJump, 35), isFalse);
      expect(passes(PetExam.daroga, f, PetEvent.longJump, 108), isTrue);
      expect(passes(PetExam.daroga, f, PetEvent.longJump, 107), isFalse);
      expect(passes(PetExam.daroga, f, PetEvent.shotPut, ftIn(10)), isTrue);
      expect(passes(PetExam.daroga, f, PetEvent.shotPut, ftIn(9, 11)), isFalse);
      // margin in whole feet
      final t = PetEngine.scoreEvent(PetEngine.rules(PetExam.daroga, f).rule(PetEvent.shotPut)!, ftIn(12, 7)).tip!;
      expect((t.kind, t.delta), (TipKind.margin, 24));
      expect(tipText(const PStrings('hi'), t), 'न्यूनतम से 2 फ़ीट ज़्यादा');
    });
    test('no marks, margin tip, 4 events', () {
      final r = PetEngine.rules(PetExam.daroga, m);
      expect(r.scored, isFalse);
      expect(r.maxTotal, 0);
      expect(r.events.length, 4);
      final t = PetEngine.scoreEvent(r.run!, 380).tip!;
      expect((t.kind, t.delta), (TipKind.margin, 10));
      final s = PetEngine.score(PetExam.daroga, m, const PetResults(runSeconds: 380, highJumpInches: 50, longJumpInches: 150, shotPutInches: 200));
      expect(s.qualified, isTrue);
      expect(s.tips, isEmpty); // margins are not "improve" tips
    });
  });

  group('SSC GD 2026 — race only, qualifying', () {
    test('outside Ladakh (incl. Bihar): male 5 km ≤24 min, female 1.6 km ≤8½ min', () {
      expect(PetEngine.rules(PetExam.sscgd, m).run!.distanceMeters, 5000);
      expect(passes(PetExam.sscgd, m, PetEvent.run, 1440), isTrue);
      expect(passes(PetExam.sscgd, m, PetEvent.run, 1441), isFalse);
      expect(PetEngine.rules(PetExam.sscgd, f).run!.distanceMeters, 1600);
      expect(passes(PetExam.sscgd, f, PetEvent.run, 510), isTrue);
      expect(passes(PetExam.sscgd, f, PetEvent.run, 511), isFalse);
      expect(PetEngine.rules(PetExam.sscgd, m).events.length, 1);
    });
    test('Ladakh: male 1.6 km ≤7 min, female 800 m ≤5 min', () {
      const l = PetRegion.ladakh;
      expect(PetEngine.rules(PetExam.sscgd, m, region: l).run!.distanceMeters, 1600);
      expect(passes(PetExam.sscgd, m, PetEvent.run, 420, region: l), isTrue);
      expect(passes(PetExam.sscgd, m, PetEvent.run, 421, region: l), isFalse);
      expect(PetEngine.rules(PetExam.sscgd, f, region: l).run!.distanceMeters, 800);
      expect(passes(PetExam.sscgd, f, PetEvent.run, 300, region: l), isTrue);
      expect(passes(PetExam.sscgd, f, PetEvent.run, 301, region: l), isFalse);
    });
  });

  group('Agniveer GD (ARO 2027 notification)', () {
    test('1.6 km: ≤5:30=60, 5:31–5:45=48, 5:46–6:00=36, 6:01–6:15=24, beyond fail', () {
      expect(marksOf(PetExam.agniveer, m, PetEvent.run, 330), 60);
      expect(marksOf(PetExam.agniveer, m, PetEvent.run, 331), 48);
      expect(marksOf(PetExam.agniveer, m, PetEvent.run, 345), 48);
      expect(marksOf(PetExam.agniveer, m, PetEvent.run, 346), 36);
      expect(marksOf(PetExam.agniveer, m, PetEvent.run, 360), 36);
      expect(marksOf(PetExam.agniveer, m, PetEvent.run, 361), 24);
      expect(marksOf(PetExam.agniveer, m, PetEvent.run, 375), 24);
      expect(marksOf(PetExam.agniveer, m, PetEvent.run, 376), isNull);
    });
    test('pull-ups: 10=40, 9=33, 8=27, 7=21, 6=16, fewer not in table', () {
      expect(marksOf(PetExam.agniveer, m, PetEvent.pullUps, 12), 40);
      expect(marksOf(PetExam.agniveer, m, PetEvent.pullUps, 10), 40);
      expect(marksOf(PetExam.agniveer, m, PetEvent.pullUps, 9), 33);
      expect(marksOf(PetExam.agniveer, m, PetEvent.pullUps, 8), 27);
      expect(marksOf(PetExam.agniveer, m, PetEvent.pullUps, 7), 21);
      expect(marksOf(PetExam.agniveer, m, PetEvent.pullUps, 6), 16);
      expect(marksOf(PetExam.agniveer, m, PetEvent.pullUps, 5), isNull);
    });
    test('ditch & zig-zag are qualify-only; total 100', () {
      final r = PetEngine.rules(PetExam.agniveer, m);
      expect(r.maxTotal, 100);
      final s = PetEngine.score(PetExam.agniveer, m, const PetResults(runSeconds: 340, pullUps: 8, ditchPassed: true, zigzagPassed: false));
      expect(s.total, 48 + 27);
      expect(s.qualified, isFalse);
      expect(s.failed.single.event, PetEvent.zigzag);
      expect(s.tips.first.kind, TipKind.toPass);
      expect(tipText(const PStrings('hi'), s.tips.first), 'ज़िग-ज़ैग संतुलन पास करना ज़रूरी है');
    });
    test('female (Women MP, Bihar–Jharkhand 2027): official PFT', () {
      final r = PetEngine.rules(PetExam.agniveer, f);
      expect(r.available, isTrue);
      expect(r.maxTotal, 100);
      expect(marksOf(PetExam.agniveer, f, PetEvent.run, 450), 60);
      expect(marksOf(PetExam.agniveer, f, PetEvent.run, 451), 48);
      expect(marksOf(PetExam.agniveer, f, PetEvent.run, 480), 48);
      expect(marksOf(PetExam.agniveer, f, PetEvent.run, 481), isNull);
      expect(marksOf(PetExam.agniveer, f, PetEvent.pullUps, 6), 40);
      expect(marksOf(PetExam.agniveer, f, PetEvent.pullUps, 5), 40);
      expect(marksOf(PetExam.agniveer, f, PetEvent.pullUps, 1), 16);
      expect(marksOf(PetExam.agniveer, f, PetEvent.pullUps, 0), isNull);
      expect(r.rule(PetEvent.ditch)!.implementKey, 'impl_7ft');
      expect(PetEngine.rules(PetExam.agniveer, m).rule(PetEvent.ditch)!.implementKey, 'impl_9ft');
    });
  });

  test('NTPC has no PET', () {
    for (final g in PetGender.values) {
      final r = PetEngine.rules(PetExam.ntpc, g);
      expect(r.available, isFalse);
      expect(r.secondary, isTrue);
    }
  });

  group('cross-check against info.json', () {
    test('Sipahi marks lists match info.json bands', () {
      final j = info('sipahi');
      if (j == null) return markTestSkipped('info.json not present');
      final pet = (j['sections'] as Map)['pet'] as Map;
      List<int> marks(String key) => [
            for (final b in ((pet[key] as Map)['value'] as Map)['bands'] as List)
              if ((b as Map)['marks'] is int) b['marks'] as int
          ];
      List<int> engine(PetGender g, PetEvent e) => [for (final b in PetEngine.rules(PetExam.sipahi, g).rule(e)!.bands) b.marks];
      expect(engine(m, PetEvent.run), marks('run_male'));
      expect(engine(f, PetEvent.run), marks('run_female'));
      expect(engine(m, PetEvent.shotPut), marks('shot_put_male').reversed.toList());
      expect(engine(f, PetEvent.shotPut), marks('shot_put_female').reversed.toList());
      expect(engine(m, PetEvent.highJump), marks('high_jump_male').reversed.toList());
      expect(engine(f, PetEvent.highJump), marks('high_jump_female').reversed.toList());
      expect(((pet['total_marks'] as Map)['value'] as String), contains('100'));
      expect(((pet['long_jump'] as Map)['value'] as String), contains('लंबी कूद नहीं'));
      expect(PetEngine.rules(PetExam.sipahi, m).sources.single, (pet['run_male'] as Map)['source_url']);
    });
    test('Agniveer run & pull-up marks match info.json', () {
      final j = info('agniveer');
      if (j == null) return markTestSkipped('info.json not present');
      final pft = (((j['sections'] as Map)['pet'] as Map)['pft'] as Map)['value'] as Map;
      final runMarks = [for (final b in pft['run_1_6_km'] as List) (b as Map)['marks'] as int];
      final pulls = [for (final b in pft['pull_ups'] as List) ((b as Map)['count'] as int, b['marks'] as int)];
      final r = PetEngine.rules(PetExam.agniveer, m);
      expect([for (final b in r.run!.bands) b.marks], runMarks);
      expect([for (final b in r.rule(PetEvent.pullUps)!.bands) (b.limit.toInt(), b.marks)], pulls);
    });
    test('Daroga event list and SSC GD race strings mention the engine limits', () {
      final d = info('daroga');
      final g = info('sscgd');
      if (d == null || g == null) return markTestSkipped('info.json not present');
      final events = (((d['sections'] as Map)['pet'] as Map)['events'] as Map)['value'] as List;
      expect(events.length, PetEngine.rules(PetExam.daroga, m).events.length);
      final run = events.first as Map;
      expect(run['male'], contains('6 मिनट 30 सेकंड'));
      expect(run['female'], contains('6 मिनट'));
      final race = ((((g['sections'] as Map)['pet'] as Map)['race'] as Map)['value'] as List).first as Map;
      expect(race['male'], '5 कि.मी. — 24 मिनट');
      expect(race['female'], '1.6 कि.मी. — 8½ मिनट');
    });
  });
}
