import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_physical/oprep_physical.dart';

void main() {
  group('BMI', () {
    test('value', () {
      expect(Bmi.value(60, 170), closeTo(20.76, 0.01));
    });
    test('adult WHO cut-offs (same for men and women)', () {
      expect(Bmi.adultCategory(18.49), BmiCategory.underweight);
      expect(Bmi.adultCategory(18.5), BmiCategory.normal);
      expect(Bmi.adultCategory(24.99), BmiCategory.normal);
      expect(Bmi.adultCategory(25), BmiCategory.overweight);
      expect(Bmi.adultCategory(29.99), BmiCategory.overweight);
      expect(Bmi.adultCategory(30), BmiCategory.obesity);
    });
    test('WHO BMI-for-age table covers 61–228 months, boys and girls differ', () {
      expect(Bmi.teenRow(PetGender.male, 60), isNull);
      expect(Bmi.teenRow(PetGender.male, 61)![0], 61);
      expect(Bmi.teenRow(PetGender.male, 228)![0], 228);
      expect(Bmi.teenRow(PetGender.male, 229), isNull);
      // values copied from bmi-boys/girls-z-who-2007-exp.xlsx (month 228)
      expect(Bmi.teenRow(PetGender.male, 228)!.sublist(1), [15.855, 17.554, 22.188, 25.449, 29.716]);
      expect(Bmi.teenRow(PetGender.female, 228)!.sublist(1), [14.724, 16.497, 21.427, 24.965, 29.67]);
      expect(Bmi.teenRow(PetGender.male, 61)!.sublist(1), [12.118, 13.031, 15.264, 16.645, 18.259]);
    });
    test('teen categories at the SD boundaries (boy 19 y 0 m)', () {
      final row = Bmi.teenRow(PetGender.male, 228)!;
      expect(Bmi.teenCategory(17.55, row), BmiCategory.thinness);
      expect(Bmi.teenCategory(17.554, row), BmiCategory.normal);
      expect(Bmi.teenCategory(25.449, row), BmiCategory.normal);
      expect(Bmi.teenCategory(25.45, row), BmiCategory.overweight);
      expect(Bmi.teenCategory(29.716, row), BmiCategory.overweight);
      expect(Bmi.teenCategory(29.72, row), BmiCategory.obesity);
    });
    test('classify picks WHO teen chart up to 228 months, adult after', () {
      // 17-year-old girl, 155 cm, 40 kg → BMI 16.65; girls 204 m: SD2neg ≈ 16.0 → normal
      final teen = Bmi.classify(weightKg: 40, heightCm: 155, gender: PetGender.female, ageMonths: 204);
      expect(teen.method, BmiMethod.whoTeen);
      final adult = Bmi.classify(weightKg: 40, heightCm: 155, gender: PetGender.female, ageMonths: 229);
      expect(adult.method, BmiMethod.adult);
      expect(adult.category, BmiCategory.underweight);
      final noAge = Bmi.classify(weightKg: 60, heightCm: 170, gender: PetGender.male);
      expect(noAge.method, BmiMethod.adult);
      // same BMI, same age — boys and girls can differ
      final row = Bmi.teenRow(PetGender.female, 204)!;
      expect(teen.category, teen.bmi < row[2] ? BmiCategory.thinness : BmiCategory.normal);
    });
    test('normal weight range', () {
      final (lo, hi) = Bmi.normalWeightRange(heightCm: 170, gender: PetGender.male);
      expect(lo, closeTo(53.47, 0.01));
      expect(hi, closeTo(72.25, 0.01));
    });
  });

  group('Army (Agniveer) weight-for-height chart, para 3.2', () {
    test('lookups', () {
      final a = ArmyWeightStandard.lookup(170, 19 * 12)!;
      expect((a.minKg, a.maxKg, a.ageBand), (52.0, 63.6, '17-20'));
      final b = ArmyWeightStandard.lookup(170.9, 25 * 12)!;
      expect((b.heightCm, b.minKg, b.maxKg, b.ageBand), (170, 52.0, 66.5, '20-30'));
      expect(ArmyWeightStandard.lookup(155, 17 * 12)!.minKg, 43.2);
      expect(ArmyWeightStandard.lookup(210, 30 * 12 + 11)!.maxKg, 101.4);
      expect(ArmyWeightStandard.lookup(154.9, 20 * 12), isNull);
      expect(ArmyWeightStandard.lookup(211, 20 * 12), isNull);
      expect(ArmyWeightStandard.lookup(170, 16 * 12 + 11), isNull);
      expect(ArmyWeightStandard.lookup(170, 20 * 12)!.ageBand, '17-20');
      expect(ArmyWeightStandard.lookup(170, 20 * 12 + 1)!.ageBand, '20-30');
    });
  });

  test('exam body standards come from info.json', () {
    final sip = BodyStandards.forExam(PetExam.sipahi, PetGender.female)!;
    expect(sip.rows.single.heightCm, 155);
    expect(sip.rows.single.minWeightKg, 48);
    final gd = BodyStandards.forExam(PetExam.sscgd, PetGender.male)!;
    expect(gd.rows.first.heightCm, 170);
    final agni = BodyStandards.forExam(PetExam.agniveer, PetGender.male)!;
    expect(agni.secondary, isFalse);
    expect([for (final r in agni.rows) r.heightCm], [169, 162, 162]);
    expect(agni.rows.first.minWeightKg, isNull); // JIA ऊँचाई-आयु चार्ट, 50 कि.ग्रा. नहीं
    expect(agni.rows.last.minWeightKg, 48);
    expect(BodyStandards.forExam(PetExam.agniveer, PetGender.female)!.rows.single.heightCm, 162);
    expect(BodyStandards.forExam(PetExam.ntpc, PetGender.male), isNull);
  });

  test('monthly weights: latest per month, last 12 months', () {
    final log = [
      WeightEntry(date: DateTime(2025, 10, 5), kg: 70),
      WeightEntry(date: DateTime(2026, 9, 1), kg: 62),
      WeightEntry(date: DateTime(2026, 9, 20), kg: 61.5),
      WeightEntry(date: DateTime(2026, 11, 2), kg: 60),
    ];
    final m = monthlyWeights(log, now: DateTime(2026, 11, 28));
    expect(m.map((e) => (e.$1.month, e.$2)).toList(), [(9, 61.5), (11, 60.0)]);
  });

  group('JSON round-trips', () {
    test('PetTestEntry', () {
      final e = PetTestEntry(
        date: DateTime(2026, 11, 30),
        exam: PetExam.agniveer,
        gender: PetGender.male,
        results: const PetResults(runSeconds: 341.5, pullUps: 8, ditchPassed: true, zigzagPassed: false),
      );
      final back = PetTestEntry.fromJson(e.toJson());
      expect(back.toJson(), e.toJson());
      expect(back.results.runSeconds, 341.5);
      expect(back.date, DateTime(2026, 11, 30));
    });
    test('RunSession', () {
      final r = RunSession(
        startedAt: DateTime(2026, 11, 30, 6, 5),
        exam: PetExam.sipahi,
        gender: PetGender.female,
        targetMeters: 1000,
        distanceMeters: 1000,
        elapsedMs: 251000,
        targetTimeMs: 251000,
        reachedTarget: true,
        splitsMs: const [251000],
        route: const [
          [0, 0],
          [10.25, 20.5]
        ],
        marks: 40,
        passed: true,
      );
      final back = RunSession.fromJson(r.toJson());
      expect(back.toJson(), r.toJson());
      expect(back.paceSecPerKm, 251);
    });
    test('WeightEntry, BodyProfile, PhysicalRecord', () {
      final w = WeightEntry(date: DateTime(2026, 11, 1), kg: 58.4);
      expect(WeightEntry.fromJson(w.toJson()).kg, 58.4);
      const p = BodyProfile(heightCm: 168.5, ageYears: 18, ageMonths: 4);
      expect(BodyProfile.fromJson(p.toJson()).totalMonths, 220);
      final rec = PhysicalRecord(kind: 'pet_total', exam: PetExam.sipahi, value: 84, previous: 76, date: DateTime(2026, 11, 30));
      expect(PhysicalRecord.fromJson(rec.toJson()).toJson(), rec.toJson());
    });
  });

  test('personal-best detection for weekly tests', () {
    final prev = [
      PetTestEntry(
          date: DateTime(2026, 11, 16),
          exam: PetExam.sipahi,
          gender: PetGender.male,
          results: PetResults(runSeconds: 330, highJumpInches: 52, shotPutInches: ftIn(18, 6))),
    ];
    final next = PetTestEntry(
        date: DateTime(2026, 11, 23),
        exam: PetExam.sipahi,
        gender: PetGender.male,
        results: PetResults(runSeconds: 318, highJumpInches: 52, shotPutInches: ftIn(18, 2)));
    final recs = petRecords(prev, next);
    expect(recs.map((r) => r.kind), containsAll(['pet_total', 'run_time']));
    expect(recs.map((r) => r.kind), isNot(contains('shot_put')));
    expect(recs.firstWhere((r) => r.kind == 'pet_total').value, 40 + 17 + 17); // 18'2" is over 18 ft
    // inches count for sipahi: 18'9" is a record over 18'2"
    final better = PetTestEntry(
        date: DateTime(2026, 11, 30),
        exam: PetExam.sipahi,
        gender: PetGender.male,
        results: PetResults(runSeconds: 330, highJumpInches: 52, shotPutInches: ftIn(18, 9)));
    final sp = petRecords([next], better).firstWhere((r) => r.kind == 'shot_put');
    expect((sp.value, sp.previous), (ftIn(18, 9), ftIn(18, 2)));
    // daroga counts whole feet: the same two throws are both 18 ft, no record
    PetTestEntry daroga(int day, int inches) => PetTestEntry(
        date: DateTime(2026, 11, day), exam: PetExam.daroga, gender: PetGender.male, results: PetResults(shotPutInches: inches));
    expect(petRecords([daroga(23, ftIn(18, 2))], daroga(30, ftIn(18, 9))), isEmpty);
  });

  test('every string exists in hi and en', () {
    expect(PStrings.missingKeys(), isEmpty);
  });

  test('workout library is final (no draft text for students) and covers every exam event', () {
    expect(WorkoutLibrary.draft, isFalse);
    for (final e in [PetEvent.run, PetEvent.highJump, PetEvent.shotPut, PetEvent.longJump, PetEvent.pullUps]) {
      final ws = WorkoutLibrary.forEvent(e);
      expect(ws, isNotEmpty, reason: '$e');
      for (final w in ws) {
        expect(w.warmup.length, greaterThanOrEqualTo(WorkoutLibrary.commonWarmup.length));
        expect(w.main, isNotEmpty);
        expect(w.safety.hi, isNotEmpty);
        expect(w.safety.en, isNotEmpty);
      }
    }
    expect(WorkoutLibrary.forEvent(PetEvent.run).length, 3);
    expect(WorkoutLibrary.forEvent(PetEvent.highJump).length, 3);
    expect(WorkoutLibrary.forEvent(PetEvent.shotPut).length, 3);
  });
}
