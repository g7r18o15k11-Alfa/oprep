// फ़िज़िकल का पहला पन्ना: परीक्षा बदलना, एक ही नाप से हर परीक्षा के अंक, ग्राफ़, झटपट entry, और छोटे फ़ोन पर कोई overflow नहीं।
// नीचे के आँकड़े केवल टेस्ट के लिए हैं।
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/screens/home_widgets.dart' show ProgressGraph, graphLine;
import 'package:oprep_style/oprep_style.dart' show Duo;

import 'support.dart';

const m = PetGender.male, f = PetGender.female;
const hi = PStrings('hi');
final now = DateTime(2026, 11, 23, 18);

PetTestEntry entry(int day, PetExam e, PetGender g, PetResults r, {int month = 11}) =>
    PetTestEntry(date: DateTime(2026, month, day), exam: e, gender: g, results: r);

RunSession run(DateTime at, double meters, double sec, {PetExam exam = PetExam.sipahi, PetGender g = m, bool reached = true}) => RunSession(
    startedAt: at,
    exam: exam,
    gender: g,
    targetMeters: meters,
    distanceMeters: meters,
    elapsedMs: (sec * 1000).round(),
    targetTimeMs: reached ? (sec * 1000).round() : null,
    reachedTarget: reached);

Widget app(Widget home, {double scale = 1}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: physicalTheme(),
      builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true), child: w!),
      home: home,
    );

void size(WidgetTester t, double w, double h) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

Finder tile(PetEvent e) => find.byKey(ValueKey('ph_tile_${e.id}'));
Finder within(Finder a, String text) => find.descendant(of: a, matching: find.textContaining(text));
final total = find.byKey(const ValueKey('ph_total'));

/// नमूना: चार हफ़्ते। कूद/गोला सिपाही में दर्ज (हर परीक्षा में दिखें); दौड़ हर दूरी की अलग।
List<PetTestEntry> sample(PetGender g) {
  final male = g == m;
  final hj = male ? [48, 50, 52, 56] : [34, 36, 38, 42];
  final sp = male ? [16, 17, 18, 20] : [12, 13, 14, 16];
  final lj = male ? [138, 143, 147, 152] : [98, 103, 106, 110];
  final pull = male ? [5, 7, 8, 9] : [1, 2, 3, 4];
  final mile = male ? [352.0, 341.0, 333.0, 326.0] : [292.0, 281.0, 273.0, 266.0];
  final ssc = male ? [1530.0, 1490.0, 1462.0, 1445.0] : [540.0, 522.0, 512.0, 498.0];
  final agni = male ? [366.0, 352.0, 343.0, 334.0] : [490.0, 474.0, 462.0, 455.0];
  return [
    for (final (i, d) in [2, 9, 16, 21].indexed) ...[
      entry(d, PetExam.sipahi, g, PetResults(runSeconds: mile[i], highJumpInches: hj[i], longJumpInches: lj[i], shotPutInches: sp[i] * 12)),
      entry(d, PetExam.sscgd, g, PetResults(runSeconds: ssc[i])),
      entry(d, PetExam.agniveer, g, PetResults(runSeconds: agni[i], pullUps: pull[i], ditchPassed: true, zigzagPassed: true)),
    ],
  ];
}

void main() {
  setUpAll(loadFonts);

  group('PhysicalLog', () {
    test('वही नाप, हर परीक्षा के अपने अंक', () {
      final e = [entry(9, PetExam.daroga, m, PetResults(highJumpInches: 52, shotPutInches: ftIn(18)))];
      final sip = PhysicalLog(exam: PetExam.sipahi, gender: m, entries: e).standing;
      expect([for (final x in sip.events) x.marks], [0, 17, 13]);
      final dar = PhysicalLog(exam: PetExam.daroga, gender: m, entries: e).standing;
      expect([for (final x in dar.events) x.passed], [false, true, false, true]);
      expect(PhysicalLog(exam: PetExam.sipahi, gender: f, entries: e).standing.events.any((x) => x.entered), isFalse);
    });

    test('अलग दूरी की दौड़ नहीं मिलती (1 मील ≠ 1.6 कि.मी. ≠ 5 कि.मी.); अधूरी दौड़ नहीं गिनती', () {
      final runs = [
        run(DateTime(2026, 11, 20, 6), oneMileMeters, 330),
        run(DateTime(2026, 11, 21, 6), 1600, 325, exam: PetExam.agniveer),
        run(DateTime(2026, 11, 22, 6), 5000, 1400, exam: PetExam.sscgd),
        run(DateTime(2026, 11, 22, 7), oneMileMeters, 100, reached: false),
        run(DateTime(2026, 11, 22, 8), oneMileMeters, 280, g: f),
      ];
      final entries = [
        entry(9, PetExam.daroga, m, const PetResults(runSeconds: 350)), // 1 मील
        entry(10, PetExam.agniveer, m, const PetResults(runSeconds: 360)), // 1.6 कि.मी.
      ];
      List<num> v(PetExam e) => [for (final x in PhysicalLog(exam: e, gender: m, entries: entries, runs: runs).samples(PetEvent.run)) x.value];
      expect(v(PetExam.sipahi), [350, 330]);
      expect(v(PetExam.daroga), [350, 330]);
      expect(v(PetExam.agniveer), [360, 325]);
      expect(v(PetExam.sscgd), [1400]);
      expect(bestExamTimeMs(runs, PetExam.daroga, m, oneMileMeters), 330000);
    });

    test('कुल की कड़ी: सब स्पर्धाएँ आने के दिन से, हर दिन सबसे नई नापों से', () {
      final log = PhysicalLog(exam: PetExam.sipahi, gender: m, entries: [
        entry(2, PetExam.sipahi, m, const PetResults(highJumpInches: 48)),
        entry(3, PetExam.daroga, m, PetResults(shotPutInches: ftIn(18))),
        entry(6, PetExam.sipahi, m, const PetResults(highJumpInches: 60)),
      ], runs: [
        run(DateTime(2026, 11, 4, 6), oneMileMeters, 330),
      ]);
      expect([for (final x in log.totals) (x.day.day, x.value)], [(4, 30 + 13 + 13), (6, 30 + 25 + 13)]);
      expect(log.standing.total, 68);
    });

    test('उसी दिन: हाथ से भरा समय GPS के बाद का हो तो वही ताज़ा', () {
      final e = PetTestEntry(
          date: DateTime(2026, 11, 20), exam: PetExam.sipahi, gender: m, results: const PetResults(runSeconds: 340), runAt: DateTime(2026, 11, 20, 18));
      final back = PetTestEntry.fromJson(e.toJson());
      expect(back.runAt, e.runAt);
      final log = PhysicalLog(exam: PetExam.sipahi, gender: m, entries: [back], runs: [run(DateTime(2026, 11, 20, 6), oneMileMeters, 330)]);
      expect(log.latest(PetEvent.run), 340);
      expect(log.bestRun, 330);
    });

    test('mergePetEntry: बाकी स्पर्धाएँ बनी रहती हैं; दूसरी परीक्षा की उसी दिन की नाप भी वही; पुराने दिन अछूते', () {
      final all = [
        entry(16, PetExam.sipahi, m, const PetResults(highJumpInches: 40)),
        entry(23, PetExam.sipahi, m, const PetResults(runSeconds: 330, highJumpInches: 50)),
        entry(23, PetExam.agniveer, m, const PetResults(runSeconds: 320, highJumpInches: 50, pullUps: 8)),
      ];
      final r = mergePetEntry(all, entry(23, PetExam.sipahi, m, const PetResults(highJumpInches: 52)));
      expect(r.entries.length, 3);
      expect(r.entries[0].results.highJumpInches, 40);
      expect((r.entries[1].results.runSeconds, r.entries[1].results.highJumpInches), (330, 52));
      expect((r.entries[2].results.runSeconds, r.entries[2].results.highJumpInches, r.entries[2].results.pullUps), (320, 52, 8));
      expect(r.changed.length, 2);
      expect(r.changed.first.exam, PetExam.sipahi);
    });
  });

  group('graphLine', () {
    final sip = PetEngine.rules(PetExam.sipahi, m), dar = PetEngine.rules(PetExam.daroga, m);
    List<PetSample> pts(List<(int, num)> v) => [for (final x in v) PetSample(DateTime(2026, 11, x.$1), x.$2)];
    test('दिशा के शब्द सही', () {
      expect(graphLine(hi, sip, PetEvent.run, pts([(9, 324), (16, 318), (23, 310)])), '2 हफ़्ते में 14 सेकंड तेज़; पूरे अंक के लिए 11 सेकंड और।');
      expect(graphLine(hi, sip, PetEvent.run, pts([(20, 310), (21, 318), (23, 324)])), '3 दिन में 14 सेकंड धीमे; पूरे अंक के लिए 25 सेकंड और।');
      expect(graphLine(hi, sip, PetEvent.highJump, pts([(9, 56), (16, 58), (23, 60)])), '2 हफ़्ते में 4 इंच ज़्यादा; पूरे अंक मिल रहे हैं।');
      expect(graphLine(hi, sip, PetEvent.highJump, pts([(9, 56), (16, 50), (23, 46)])), '2 हफ़्ते में 10 इंच कम; पास के लिए 2 इंच और।');
      expect(graphLine(hi, sip, null, pts([(9, 60), (16, 60), (23, 60)])), '2 हफ़्ते में कोई बदलाव नहीं; पूरे अंक के लिए 40 अंक और।');
      expect(graphLine(hi, dar, PetEvent.run, pts([(9, 400), (16, 390), (23, 380)])), '2 हफ़्ते में 20 सेकंड तेज़; पास सीमा से 10 सेकंड आगे।');
      expect(graphLine(const PStrings('en'), sip, PetEvent.run, pts([(16, 324), (20, 318), (23, 310)])),
          '14 sec faster in 1 week; 11 sec to go for full marks.');
    });
  });

  group('पन्ना', () {
    testWidgets('परीक्षा बदलो → उसी नाप के नए अंक, onExamChanged, और host के दोबारा बनाने पर भी चुनाव बना रहे', (t) async {
      size(t, 360, 1400);
      final picked = <PetExam>[];
      Widget page() => app(PhysicalHome(
            exam: PetExam.sipahi,
            gender: m,
            lang: 'hi',
            now: now,
            showAppBar: true,
            petHistory: [entry(16, PetExam.sipahi, m, const PetResults(highJumpInches: 52))],
            onExamChanged: picked.add,
          ));
      await t.pumpWidget(page());
      expect(within(tile(PetEvent.highJump), '17/25'), findsOneWidget);
      expect(tile(PetEvent.longJump), findsNothing);
      await t.tap(find.byKey(const ValueKey('ph_exam')));
      await t.pumpAndSettle();
      await t.tap(find.text('बिहार पुलिस दारोगा (SI)'));
      await t.pumpAndSettle();
      expect(picked, [PetExam.daroga]);
      expect(within(tile(PetEvent.highJump), 'पास · 4 इंच ज़्यादा'), findsOneWidget);
      expect(within(tile(PetEvent.highJump), '17/25'), findsNothing);
      expect(tile(PetEvent.longJump), findsOneWidget);
      await t.pumpWidget(page());
      expect(tile(PetEvent.longJump), findsOneWidget);
    });

    testWidgets('अधूरा कुल: बाकी स्पर्धा का नाम; सब हों तो कुल/100', (t) async {
      size(t, 360, 1400);
      Widget page(Key k, PetResults r) => app(PhysicalHome(
          key: k, exam: PetExam.sipahi, gender: m, lang: 'hi', now: now, showAppBar: true, petHistory: [entry(16, PetExam.sipahi, m, r)]));
      await t.pumpWidget(page(const ValueKey(1), PetResults(runSeconds: 310, shotPutInches: ftIn(19))));
      expect(within(total, 'ऊँची कूद बाकी'), findsOneWidget);
      expect(within(total, '/100'), findsNothing);
      await t.pumpWidget(page(const ValueKey(2), PetResults(runSeconds: 310, highJumpInches: 48, shotPutInches: ftIn(19))));
      expect(within(total, 'कुल 70/100'), findsOneWidget);
      expect(within(total, 'अनुमान'), findsOneWidget);
    });

    testWidgets('3 से कम अभ्यास: सच्ची सूचना, ग्राफ़ नहीं; 3 पर ग्राफ़', (t) async {
      size(t, 360, 1600);
      Widget page(Key k, List<PetTestEntry> h) =>
          app(PhysicalHome(key: k, exam: PetExam.daroga, gender: m, lang: 'hi', now: now, showAppBar: true, petHistory: h));
      final h = [for (final d in [9, 16, 23]) entry(d, PetExam.daroga, m, PetResults(runSeconds: 400.0 - d))];
      await t.pumpWidget(page(const ValueKey(1), h.sublist(0, 2)));
      expect(find.text('अभी डेटा कम है (2 अभ्यास) — 3 अभ्यास के बाद ग्राफ़ बनेगा'), findsOneWidget);
      expect(find.text('6:31'), findsOneWidget); // अब तक की नापें दिखती हैं
      expect(find.byKey(const ValueKey('ph_graph_line')), findsNothing);
      await t.pumpWidget(page(const ValueKey(2), h));
      expect(find.byKey(const ValueKey('ph_graph_line')), findsOneWidget);
      await t.tap(find.text('पिछला हफ़्ता'));
      await t.pump();
      expect(find.textContaining('(1 अभ्यास)'), findsOneWidget);
    });

    testWidgets('केवल-पास वाली परीक्षा: पास/फ़ेल, अंक नहीं, "कुल" चिप नहीं', (t) async {
      size(t, 360, 1600);
      Widget page(Key k, int lj) => app(PhysicalHome(
              key: k, exam: PetExam.daroga, gender: f, lang: 'hi', now: now, showAppBar: true, petHistory: [
            entry(16, PetExam.daroga, f, PetResults(runSeconds: 350, highJumpInches: 38, longJumpInches: lj, shotPutInches: ftIn(11)))
          ]));
      await t.pumpWidget(page(const ValueKey(1), 110));
      expect(within(total, 'पास'), findsOneWidget);
      expect(find.textContaining('/100'), findsNothing);
      expect(find.text('कुल'), findsNothing);
      await t.pumpWidget(page(const ValueKey(2), 104));
      expect(within(total, 'फ़ेल: लंबी कूद 4 इंच और'), findsOneWidget);
    });

    testWidgets('झटपट entry: सोमवार न हो तब भी; आज की entry में मिलती है; सिक्का केवल टेस्ट-दिवस पर', (t) async {
      size(t, 360, 1400);
      final saved = <PetTestEntry>[];
      final coins = <String>[];
      await t.pumpWidget(app(PhysicalHome(
        exam: PetExam.sipahi,
        gender: m,
        lang: 'hi',
        now: now,
        showAppBar: true,
        petTestOpen: false,
        petHistory: [entry(23, PetExam.sipahi, m, PetResults(runSeconds: 330, shotPutInches: ftIn(18)))],
        onPetTestSaved: saved.add,
        onCoins: (c, r) => coins.add(r),
      )));
      await t.tap(tile(PetEvent.highJump));
      await t.pumpAndSettle();
      await t.tap(find.text('सहेजें')); // ख़ाली
      await t.pump();
      expect(find.text('कृपया सही संख्या भरें'), findsOneWidget);
      await t.enterText(find.byType(TextField).at(0), '4');
      await t.enterText(find.byType(TextField).at(1), '8');
      await t.pump();
      expect(find.text('21/25'), findsOneWidget);
      await t.tap(find.text('सहेजें'));
      await t.pumpAndSettle();
      expect(saved.single.date, DateTime(2026, 11, 23));
      final r = saved.single.results;
      expect((r.runSeconds, r.highJumpInches, r.shotPutInches), (330, 56, ftIn(18)));
      expect(coins, isEmpty);
      expect(within(total, 'कुल 64/100'), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('टेस्ट-दिवस: दिन की पहली entry पर एक ही बार pet_test सिक्का', (t) async {
      size(t, 360, 1400);
      final coins = <String>[];
      await t.pumpWidget(app(PhysicalHome(exam: PetExam.sipahi, gender: m, lang: 'hi', now: now, showAppBar: true, onCoins: (c, r) => coins.add(r))));
      for (final (ev, v) in [(PetEvent.highJump, '4'), (PetEvent.shotPut, '18')]) {
        await t.tap(tile(ev));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField).first, v);
        await t.tap(find.text('सहेजें'));
        await t.pumpAndSettle();
      }
      expect(coins, ['pet_test']);
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('दौड़ का इतिहास: दूसरी परीक्षा की दौड़ छिपती नहीं; अंक केवल इसी दूरी पर', (t) async {
      size(t, 360, 800);
      await t.pumpWidget(app(RunHistoryScreen(exam: PetExam.sipahi, gender: m, lang: 'hi', runs: [
        run(DateTime(2026, 11, 20, 6), oneMileMeters, 350, exam: PetExam.daroga),
        run(DateTime(2026, 11, 21, 6), 1600, 325, exam: PetExam.agniveer),
      ])));
      expect(find.text('5:25.0'), findsOneWidget);
      expect(find.text('20 अंक'), findsOneWidget);
      expect(find.textContaining('अंक'), findsOneWidget);
    });
  });

  for (final lang in ['hi', 'en']) {
    for (final g in PetGender.values) {
      for (final e in PetExam.values) {
        testWidgets('320×640, अक्षर 1.3, ${e.id} ${g.id} $lang: पूरा पन्ना, कोई overflow नहीं', (t) async {
          size(t, 320, 640);
          for (final (k, h) in [('full', sample(g)), ('few', sample(g).take(6).toList()), ('empty', <PetTestEntry>[])]) {
            await t.pumpWidget(app(
                PhysicalHome(
                    key: ValueKey(k),
                    exam: e,
                    gender: g,
                    lang: lang,
                    now: now,
                    showAppBar: true,
                    petHistory: h,
                    runHistory: k == 'full' ? [run(DateTime(2026, 11, 22, 6), PetEngine.rules(e, g).run?.distanceMeters ?? 1600, 320.4, g: g)] : const []),
                scale: 1.3));
            await t.pumpAndSettle();
            final list = find.byType(ListView);
            for (var i = 0; i < 8; i++) {
              await t.drag(list, const Offset(0, -250));
              await t.pump();
            }
            // कोई अक्षर "…" से कटा नहीं
            for (final p in t.renderObjectList<RenderParagraph>(find.byType(RichText))) {
              expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
            }
            expect(t.takeException(), isNull);
          }
          // चुनने वाली शीट और झटपट entry (keyboard के साथ) भी
          await t.drag(find.byType(ListView), const Offset(0, 4000));
          await t.pumpAndSettle();
          await t.tap(find.byKey(const ValueKey('ph_exam')));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('320×640 अक्षर 1.3: झटपट entry शीट keyboard के ऊपर', (t) async {
    size(t, 320, 640);
    await t.pumpWidget(app(PhysicalHome(exam: PetExam.daroga, gender: f, lang: 'hi', now: now, showAppBar: true, petHistory: sample(f)), scale: 1.3));
    await t.scrollUntilVisible(tile(PetEvent.shotPut), 100, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(tile(PetEvent.shotPut));
    await t.pumpAndSettle();
    await t.tap(tile(PetEvent.shotPut));
    t.view.viewInsets = const FakeViewPadding(bottom: 280 * 3);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await golden(find.byType(MaterialApp), 'phys_sheet_320');
  });

  for (final (name, e, g) in [('sipahi_male', PetExam.sipahi, m), ('daroga_female', PetExam.daroga, f), ('sscgd_male', PetExam.sscgd, m), ('agniveer_male', PetExam.agniveer, m)]) {
    for (final (w, h) in [(360.0, 800.0), (320.0, 640.0)]) {
      testWidgets('चित्र $name $w', (t) async {
        size(t, w, h);
        final scale = w == 320 ? 1.3 : 1.0;
        final page = app(
            PhysicalHome(
              exam: e,
              gender: g,
              lang: 'hi',
              now: now,
              showAppBar: true,
              petHistory: sample(g),
              runHistory: [run(DateTime(2026, 11, 22, 6), PetEngine.rules(e, g).run!.distanceMeters!, e == PetExam.sscgd ? 1432 : (g == m ? 318 : 262.4), g: g)],
            ),
            scale: scale);
        await t.pumpWidget(page);
        await t.pumpAndSettle();
        await golden(find.byType(MaterialApp), 'phys_${name}_${w.toInt()}x${h.toInt()}_1');
        await t.drag(find.byType(ListView), const Offset(0, -4000));
        await t.pumpAndSettle();
        await golden(find.byType(MaterialApp), 'phys_${name}_${w.toInt()}x${h.toInt()}_2');
        final chip = find.descendant(of: find.byType(ProgressGraph), matching: find.text(e == PetExam.agniveer ? 'पुल-अप (बीम)' : (e == PetExam.daroga ? 'लंबी कूद' : 'दौड़')));
        await t.ensureVisible(chip);
        await t.pumpAndSettle();
        await t.tap(chip);
        await t.pumpAndSettle();
        await golden(find.byType(MaterialApp), 'phys_${name}_${w.toInt()}x${h.toInt()}_3');
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('चित्र: लाइट थीम, कुछ स्पर्धाएँ बाकी', (t) async {
    size(t, 360, 800);
    Duo.light = true;
    addTearDown(() => Duo.light = false);
    await t.pumpWidget(app(PhysicalHome(exam: PetExam.daroga, gender: m, lang: 'hi', now: now, showAppBar: true, petHistory: [
      entry(16, PetExam.sipahi, m, PetResults(runSeconds: 402, highJumpInches: 50)),
      entry(21, PetExam.sipahi, m, PetResults(highJumpInches: 46, shotPutInches: ftIn(17))),
    ])));
    await t.pumpAndSettle();
    await golden(find.byType(MaterialApp), 'phys_light_partial');
    await t.tap(find.byKey(const ValueKey('ph_exam')));
    await t.pumpAndSettle();
    await golden(find.byType(MaterialApp), 'phys_light_exams');
  });
}
