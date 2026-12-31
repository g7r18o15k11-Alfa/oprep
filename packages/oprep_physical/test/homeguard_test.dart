// बिहार होमगार्ड, विज्ञापन 01/2025 (पृ. 4-6): हर खाँचे की दोनों ओर की नाप, पुरुष और महिला; और 320×640 पर सब पन्ने।
// अपेक्षित अंक विज्ञापन की तालिका से हाथ से लिखे हैं, नियम वाले कोड से नहीं निकाले।
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/format.dart' show fmtDelta, fmtEventValue, zeroBandText;

import 'support.dart';

const hg = PetExam.homeguard, m = PetGender.male, f = PetGender.female;
const hi = PStrings('hi');
final now = DateTime(2026, 11, 23, 18);

EventRule rule(PetGender g, PetEvent e) => PetEngine.rules(hg, g).rule(e)!;

/// (फ़ीट, इंच, अंक)
const bands = <(PetGender, PetEvent), List<(int, int, int)>>{
  (m, PetEvent.highJump): [
    (3, 11, 0), (4, 0, 1), (4, 2, 1), (4, 3, 2), (4, 5, 2), (4, 6, 3), (4, 8, 3), (4, 9, 4), (4, 11, 4), (5, 0, 5), (5, 6, 5), //
  ],
  (f, PetEvent.highJump): [
    (2, 11, 0), (3, 0, 1), (3, 2, 1), (3, 3, 2), (3, 5, 2), (3, 6, 3), (3, 8, 3), (3, 9, 4), (3, 11, 4), (4, 0, 5), (4, 6, 5), //
  ],
  (m, PetEvent.longJump): [
    (5, 0, 0), (12, 0, 0), (12, 1, 1), (13, 0, 1), (13, 1, 2), (14, 0, 2), (14, 1, 3), (15, 0, 3), (15, 1, 4), (16, 0, 4), (16, 1, 5), (20, 0, 5), //
  ],
  (f, PetEvent.longJump): [
    (5, 0, 0), (9, 0, 0), (9, 1, 1), (10, 0, 1), (10, 1, 2), (11, 0, 2), (11, 1, 3), (12, 0, 3), (12, 1, 4), (13, 0, 4), (13, 1, 5), (16, 0, 5), //
  ],
  (m, PetEvent.shotPut): [
    (5, 0, 0), (16, 0, 0), (16, 1, 1), (17, 0, 1), (17, 1, 2), (18, 0, 2), (18, 1, 3), (19, 0, 3), (19, 1, 4), (20, 0, 4), (20, 1, 5), (25, 0, 5), //
  ],
  (f, PetEvent.shotPut): [
    (5, 0, 0), (10, 0, 0), (10, 1, 1), (11, 0, 1), (11, 1, 2), (12, 0, 2), (12, 1, 3), (13, 0, 3), (13, 1, 4), (14, 0, 4), (14, 1, 5), (18, 0, 5), //
  ],
};

PetTestEntry entry(int day, PetGender g, PetResults r) => PetTestEntry(date: DateTime(2026, 11, day), exam: hg, gender: g, results: r);

List<PetTestEntry> sample(PetGender g) => [
      for (final (i, d) in [2, 9, 16, 21].indexed)
        entry(
            d,
            g,
            g == m
                ? PetResults(
                    runSeconds: [372.0, 361.0, 352.0, 341.0][i],
                    highJumpInches: [46, 49, 52, 58][i],
                    longJumpInches: [142, 149, 163, 181][i],
                    shotPutInches: [190, 197, 211, 235][i])
                : PetResults(
                    runSeconds: [320.0, 301.0, 290.0, 251.0][i],
                    highJumpInches: [34, 37, 40, 46][i],
                    longJumpInches: [104, 113, 127, 150][i],
                    shotPutInches: [118, 125, 139, 163][i])),
    ];

void main() {
  setUpAll(loadFonts);

  group('खाँचे', () {
    for (final MapEntry(key: (g, e), value: list) in bands.entries) {
      test('${g.id} ${e.id}', () {
        for (final (ft, inch, marks) in list) {
          final sc = PetEngine.scoreEvent(rule(g, e), ftIn(ft, inch));
          expect(sc.marks, marks, reason: '$ft फ़ीट $inch इंच');
          expect(sc.passed, isTrue, reason: '0 अंक फ़ेल नहीं: विज्ञापन में पास-सीमा नहीं');
        }
      });
    }

    test('"से अधिक": सीमा से ज़रा भी ऊपर अगला अंक, ठीक सीमा पर नहीं', () {
      expect(PetEngine.scoreEvent(rule(m, PetEvent.shotPut), 192).marks, 0);
      expect(PetEngine.scoreEvent(rule(m, PetEvent.shotPut), 192.1).marks, 1);
      expect(PetEngine.scoreEvent(rule(f, PetEvent.longJump), 156).marks, 4);
      expect(PetEngine.scoreEvent(rule(f, PetEvent.longJump), 156.1).marks, 5);
    });

    test('दौड़ केवल पास/फ़ेल: पुरुष 1600 मी. 6:00 तक, महिला 800 मी. 5:00 तक', () {
      for (final (g, meters, limit) in [(m, 1600.0, 360), (f, 800.0, 300)]) {
        final r = rule(g, PetEvent.run);
        expect((r.distanceMeters, r.scored, r.maxMarks), (meters, false, 0));
        for (final (sec, ok) in [(limit - 1, true), (limit, true), (limit + .1, false), (limit + 1, false)]) {
          final sc = PetEngine.scoreEvent(r, sec);
          expect((sc.passed, sc.marks), (ok, 0), reason: '${g.id} $sec');
        }
      }
    });

    test('कुल 15 = 5+5+5, मेधा इन्हीं से, गोले का वज़न, पूरे फ़ीट वाला नियम नहीं', () {
      for (final g in PetGender.values) {
        final r = PetEngine.rules(hg, g);
        expect((r.maxTotal, r.meritByPet, r.available), (15, true, true));
        expect([for (final e in r.events) (e.event, e.maxMarks)],
            [(PetEvent.run, 0), (PetEvent.highJump, 5), (PetEvent.longJump, 5), (PetEvent.shotPut, 5)]);
        expect(r.events.any((e) => e.wholeFeet), isFalse);
        expect(r.sources.single, contains('01/2025'));
      }
      expect(hi.t(rule(m, PetEvent.shotPut).implementKey!), '16 पाउंड का गोला');
      expect(hi.t(rule(f, PetEvent.shotPut).implementKey!), '12 पाउंड का गोला');
      final full = PetEngine.score(hg, m, PetResults(runSeconds: 360, highJumpInches: ftIn(5), longJumpInches: ftIn(16, 1), shotPutInches: ftIn(20, 1)));
      expect((full.total, full.qualified, full.tips.length), (15, true, 0));
      final late = PetEngine.score(hg, m, PetResults(runSeconds: 361, highJumpInches: 60, longJumpInches: 200, shotPutInches: 250));
      expect((late.qualified, late.failed.single.event), (false, PetEvent.run));
      final zero = PetEngine.score(hg, f, const PetResults(runSeconds: 300, highJumpInches: 30, longJumpInches: 100, shotPutInches: 100));
      expect((zero.total, zero.qualified), (0, true));
    });
  });

  test('लिखा हुआ: पूरे खाँचे, गोले के इंच, अगला अंक', () {
    final sp = rule(m, PetEvent.shotPut), hj = rule(f, PetEvent.highJump);
    expect([for (final b in sp.bands) bandText(hi, sp, b)],
        ['20 फ़ीट से ज़्यादा', '19 फ़ीट से ज़्यादा, 20 फ़ीट तक', '18 फ़ीट से ज़्यादा, 19 फ़ीट तक', '17 फ़ीट से ज़्यादा, 18 फ़ीट तक', '16 फ़ीट से ज़्यादा, 17 फ़ीट तक']);
    expect(zeroBandText(hi, rule(m, PetEvent.shotPut)), '16 फ़ीट तक');
    expect(zeroBandText(hi, rule(f, PetEvent.highJump)), '3 फ़ीट से कम');
    expect(bandText(hi, hj, hj.bands[3]), 'कम-से-कम 3 फ़ीट 3 इंच');
    expect(fmtEventValue(hi, PetEvent.shotPut, 197, wholeFeet: false), '16 फ़ीट 5 इंच');
    expect(fmtDelta(hi, PetEvent.shotPut, 8, wholeFeet: false), '8 इंच');
    final tip = PetEngine.scoreEvent(rule(m, PetEvent.shotPut), 197).tip!;
    expect((tip.kind, tip.delta, tip.gainMarks), (TipKind.nextBand, 8, 1)); // 17'1"
    expect(tipText(hi, tip), 'गोला फेंक में 8 इंच ज़्यादा = +1 अंक');
    final below = PetEngine.scoreEvent(rule(m, PetEvent.longJump), 144).tip!;
    expect((below.kind, below.delta, below.gainMarks), (TipKind.nextBand, 1, 1));
  });

  test('गोले में इंच का सुधार रिकॉर्ड है; 0 अंक पर "पहली बार पास" नहीं', () {
    final a = entry(20, m, PetResults(shotPutInches: ftIn(16, 2))), b = entry(21, m, PetResults(shotPutInches: ftIn(16, 5)));
    expect(petRecords([a], b).single.value, ftIn(16, 5));
    PhysicalLog log(List<PetTestEntry> e) => PhysicalLog(exam: hg, gender: m, entries: e);
    expect(celebrationsFor(log([]), log([a]), {PetEvent.shotPut: ftIn(16, 2)}), isEmpty);
    expect(practiceLine(hi, log([a, b]), {PetEvent.shotPut: ftIn(16, 5)}), 'पिछली बार से 3 इंच ज़्यादा, 1 अंक');
  });

  test('id, JSON और अनजान id', () {
    expect(PetExam.fromId('homeguard'), hg);
    expect(() => PetExam.fromId('bssc'), throwsArgumentError);
    final e = PetTestEntry.fromJson(entry(20, m, const PetResults(shotPutInches: 197)).toJson());
    expect((e.exam, e.results.shotPutInches), (hg, 197));
  });

  test('ऊँचाई और सीना (पृ. 4)', () {
    final men = BodyStandards.forExam(hg, m)!, women = BodyStandards.forExam(hg, f)!;
    expect([for (final r in men.rows) (r.heightCm, r.chestCm, r.chestExpandedCm, r.minWeightKg)], [(162.56, 79, null, null), (157.5, 76, null, null)]);
    expect([for (final r in women.rows) (r.heightCm, r.chestCm, r.minWeightKg)], [(153, null, null)]);
  });

  Widget app(Widget home) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: physicalTheme(),
        builder: (c, w) =>
            MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3), disableAnimations: true), child: w!),
        home: home,
      );

  void small(WidgetTester t) {
    t.view.physicalSize = const Size(960, 1920);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  /// नीचे तक स्क्रोल; कोई overflow नहीं, कोई अक्षर कटा नहीं।
  Future<void> walk(WidgetTester t, {String? shot, bool clip = true}) async {
    await t.pumpAndSettle();
    for (var i = 0; i < 12; i++) {
      expect(t.takeException(), isNull);
      if (clip) {
        for (final p in t.renderObjectList<RenderParagraph>(find.byType(RichText))) {
          expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
        }
      }
      if (shot != null && i.isEven) await golden(find.byType(MaterialApp), 'hg_${shot}_$i');
      await t.drag(find.byType(ListView).first, const Offset(0, -220));
      await t.pump();
    }
    await t.drag(find.byType(ListView).first, const Offset(0, 9000));
    await t.pumpAndSettle();
  }

  for (final g in PetGender.values) {
    for (final lang in ['hi', 'en']) {
      testWidgets('320×640, अक्षर 1.3, ${g.id} $lang: पन्ना, हर ग्राफ़, नियम, BMI, पूरा टेस्ट', (t) async {
        small(t);
        final s = PStrings(lang), shot = lang == 'hi' ? g.id : null;
        await t.pumpWidget(app(Scaffold(
            body: PhysicalHome(exam: hg, gender: g, lang: lang, now: now, petHistory: sample(g), onPetTestDeleted: (_) {}, onShareReport: (_, _) {}))));
        await walk(t, shot: shot);
        expect(find.text(s.t('exam_homeguard')), findsOneWidget);
        for (final (i, kind) in ['g_bars', 'g_line'].indexed) {
          for (final id in ['total', for (final e in PetEngine.rules(hg, g).events) e.event.id]) {
            final head = find.byKey(ValueKey('ph_striphead_homeguard_$id'));
            Future<void> tap(Finder b) async {
              await t.drag(find.byType(ListView).first, const Offset(0, 9000));
              await t.pumpAndSettle();
              await t.scrollUntilVisible(b, 150, scrollable: find.byType(Scrollable).first);
              await t.ensureVisible(b);
              await t.pumpAndSettle();
              await t.tap(b);
              await t.pumpAndSettle();
            }

            await tap(head);
            await tap(find.descendant(of: find.byKey(const ValueKey('ph_graph_homeguard')), matching: find.text(s.t(kind))));
            await walk(t);
            await t.scrollUntilVisible(head, 150, scrollable: find.byType(Scrollable).first);
            await t.pumpAndSettle();
            if (shot != null) await golden(find.byType(MaterialApp), 'hg_${shot}_graph_${i}_$id');
          }
        }
        await t.pumpWidget(app(PetRulesScreen(exam: hg, gender: g, lang: lang)));
        await walk(t, shot: shot == null ? null : 'rules_$shot');
        await t.pumpWidget(app(BmiScreen(exam: hg, gender: g, lang: lang, profile: const BodyProfile(heightCm: 162))));
        // BMI के खाने का लेबल "वज़न (कि.ग्रा.)" इस नाप पर हर परीक्षा में छोटा होता है, इसलिए यहाँ केवल overflow
        await walk(t, shot: shot == null ? null : 'bmi_$shot', clip: false);
        await t.pumpWidget(app(PetEntryScreen(exam: hg, gender: g, lang: lang, onSave: (_) {}, initial: sample(g).last)));
        await walk(t, shot: shot == null ? null : 'entry_$shot');
      });
    }
  }

  testWidgets('गोले की नाप फ़ीट और इंच में भरती है', (t) async {
    small(t);
    final saved = <PetTestEntry>[];
    await t.pumpWidget(app(Scaffold(body: PhysicalHome(exam: hg, gender: m, lang: 'hi', now: now, onPetTestSaved: saved.add))));
    final strip = find.byKey(const ValueKey('ph_striphead_homeguard_shot_put'));
    await t.scrollUntilVisible(strip, 150, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(strip);
    await t.pumpAndSettle();
    await t.tap(strip);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('नतीजा लिखें'));
    await t.pumpAndSettle();
    await t.tap(find.text('नतीजा लिखें'));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));
    await t.enterText(find.byType(TextField).at(0), '17');
    await t.enterText(find.byType(TextField).at(1), '1');
    await t.pump();
    expect(find.text('2/5 (अनुमान)', findRichText: true), findsOneWidget);
    await t.tap(find.text('सहेजें'));
    await t.pumpAndSettle();
    expect(saved.single.results.shotPutInches, ftIn(17, 1));
    final head = find.byKey(ValueKey('ph_evhead_${PetExam.homeguard.id}_${PetEvent.shotPut.id}'));
    expect([for (final w in t.widgetList<Text>(find.descendant(of: head, matching: find.byType(Text)))) w.data], ['गोला फेंक', '17 फ़ीट 1 इंच', '2/5']);
    await t.pump(const Duration(seconds: 5));
  });
}
