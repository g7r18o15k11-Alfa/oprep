// फ़िज़िकल का पहला पन्ना: हर परीक्षा का अलग डिब्बा (डेटा कभी नहीं मिलता), ग्राफ़, entry/सुधार/हटाना, जश्न, और छोटे फ़ोन पर कोई overflow नहीं।
// नीचे के आँकड़े केवल टेस्ट के लिए हैं।
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/screens/home_widgets.dart' show EventTile, ProgressGraph, graphLine;
import 'package:oprep_physical/src/widgets/celebration.dart' show CelebrationBurst;
import 'package:oprep_physical/src/widgets/charts.dart' show BarChartView, LineChartView;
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

Widget app(Widget home, {double scale = 1, bool still = true}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: physicalTheme(),
      builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: still), child: w!),
      // टैब में शेल का Scaffold होता है
      home: home is PhysicalHome && !home.showAppBar ? Scaffold(body: home) : home,
    );

void size(WidgetTester t, double w, double h) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

Finder tile(PetEvent e, [PetExam x = PetExam.sipahi]) => find.byKey(ValueKey('ph_tile_${x.id}_${e.id}'));
Finder box(PetExam x) => find.byKey(ValueKey('ph_exambox_${x.id}'));
Finder header(PetExam x) => find.byKey(ValueKey('ph_box_${x.id}'));
String headText(WidgetTester t, PetExam x) => t.widget<Text>(find.byKey(ValueKey('ph_head_${x.id}'))).textSpan!.toPlainText();
final burst = find.byType(CelebrationBurst);
Finder within(Finder a, String text) => find.descendant(of: a, matching: find.textContaining(text));
Finder total([PetExam x = PetExam.sipahi]) => find.byKey(ValueKey('ph_total_${x.id}'));

/// नमूना: चार हफ़्ते, चारों परीक्षाओं का अपना-अपना अभ्यास।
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
      entry(d, PetExam.sipahi, g, PetResults(runSeconds: mile[i], highJumpInches: hj[i], shotPutInches: sp[i] * 12)),
      entry(d - 1, PetExam.daroga, g, PetResults(runSeconds: mile[i] + 30, highJumpInches: hj[i] - 1, longJumpInches: lj[i], shotPutInches: sp[i] * 12)),
      entry(d, PetExam.sscgd, g, PetResults(runSeconds: ssc[i])),
      entry(d, PetExam.agniveer, g, PetResults(runSeconds: agni[i], pullUps: pull[i], ditchPassed: true, zigzagPassed: true)),
    ],
  ];
}

void main() {
  setUpAll(loadFonts);

  group('PhysicalLog', () {
    test('दो परीक्षाओं का डेटा कभी नहीं मिलता: नाप, GPS दौड़, कुल', () {
      final entries = [
        entry(9, PetExam.sipahi, m, PetResults(runSeconds: 340, highJumpInches: 48, shotPutInches: ftIn(16))),
        entry(10, PetExam.daroga, m, PetResults(runSeconds: 300, highJumpInches: 60, shotPutInches: ftIn(21))),
        entry(11, PetExam.sipahi, f, const PetResults(highJumpInches: 47)),
        PetTestEntry(date: DateTime(2026, 11, 12), exam: PetExam.sscgd, gender: m, region: PetRegion.ladakh, results: const PetResults(runSeconds: 400)),
      ];
      final runs = [
        run(DateTime(2026, 11, 20, 6), oneMileMeters, 330),
        run(DateTime(2026, 11, 21, 6), oneMileMeters, 310, exam: PetExam.daroga), // वही दूरी, दूसरी परीक्षा
        run(DateTime(2026, 11, 22, 6), 5000, 1400, exam: PetExam.sscgd),
        run(DateTime(2026, 11, 22, 7), oneMileMeters, 100, reached: false),
        run(DateTime(2026, 11, 22, 8), oneMileMeters, 280, g: f),
      ];
      PhysicalLog log(PetExam e) => PhysicalLog(exam: e, gender: m, entries: entries, runs: runs);
      List<num> v(PetExam e, PetEvent ev) => [for (final x in log(e).samples(ev)) x.value];
      expect(v(PetExam.sipahi, PetEvent.run), [340, 330]);
      expect(v(PetExam.daroga, PetEvent.run), [300, 310]);
      expect(v(PetExam.sscgd, PetEvent.run), [1400]);
      expect(v(PetExam.sipahi, PetEvent.highJump), [48]);
      expect(v(PetExam.daroga, PetEvent.highJump), [60]);
      expect([for (final x in log(PetExam.sipahi).totals) x.value], [20 + 10 + 13 + 9, 30 + 13 + 9]);
      expect(log(PetExam.agniveer).hasData, isFalse);
      expect(bestExamTimeMs(runs, PetExam.sipahi, m, oneMileMeters), 330000);
      expect(bestExamTimeMs(runs, PetExam.daroga, m, oneMileMeters), 310000);
    });

    test('कुल की कड़ी: सब स्पर्धाएँ आने के दिन से, हर दिन सबसे नई नापों से', () {
      final log = PhysicalLog(exam: PetExam.sipahi, gender: m, entries: [
        entry(2, PetExam.sipahi, m, const PetResults(highJumpInches: 48)),
        entry(3, PetExam.sipahi, m, PetResults(shotPutInches: ftIn(18))),
        entry(6, PetExam.sipahi, m, const PetResults(highJumpInches: 60)),
      ], runs: [
        run(DateTime(2026, 11, 4, 6), oneMileMeters, 330),
      ]);
      expect([for (final x in log.totals) (x.day.day, x.value)], [(4, 30 + 13 + 13), (6, 30 + 25 + 13)]);
      expect(log.standing.total, 68);
      expect(log.trend, 1);
    });

    test('पिछले अभ्यास से दिशा: बेहतर, कमज़ोर, बराबर, पहला अभ्यास', () {
      int? trend(List<double> v) => PhysicalLog(exam: PetExam.sscgd, gender: m, entries: [
            for (final (i, x) in v.indexed) entry(9 + i, PetExam.sscgd, m, PetResults(runSeconds: x)),
          ]).trend;
      expect(trend([1450, 1430]), 1);
      expect(trend([1430, 1450]), -1);
      expect(trend([1430, 1430]), 0);
      expect(trend([1430]), isNull);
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

    test('mergePetEntry: बाकी स्पर्धाएँ बनी रहती हैं; दूसरी परीक्षा और पुराने दिन अछूते; removePetEntry केवल वही', () {
      final all = [
        entry(16, PetExam.sipahi, m, const PetResults(highJumpInches: 40)),
        entry(23, PetExam.sipahi, m, const PetResults(runSeconds: 330, highJumpInches: 50)),
        entry(23, PetExam.daroga, m, const PetResults(runSeconds: 320, highJumpInches: 50)),
      ];
      final e = entry(23, PetExam.sipahi, m, const PetResults(highJumpInches: 52));
      final r = mergePetEntry(all, e);
      expect(r.entries.length, 3);
      expect(r.entries[0].results.highJumpInches, 40);
      expect((r.entries[1].results.runSeconds, r.entries[1].results.highJumpInches), (330, 52));
      expect((r.entries[2].results.runSeconds, r.entries[2].results.highJumpInches), (320, 50));
      expect(r.merged.exam, PetExam.sipahi);
      expect(removePetEntry(all, e), [all[0], all[2]]);
    });
  });

  group('नतीजा और जश्न', () {
    PhysicalLog log(List<PetTestEntry> e) => PhysicalLog(exam: PetExam.sipahi, gender: m, entries: e);
    PetTestEntry e(int day, PetResults r) => entry(day, PetExam.sipahi, m, r);
    (String, String) save(List<PetTestEntry> old, PetResults r) {
      final v = {for (final ev in PetEvent.values) ev: ?r.valueOf(ev)};
      final after = log([...old, e(23, r)]);
      return (celebrationsFor(log(old), after, v).map((c) => c.name).join(' '), practiceLine(hi, after, v));
    }

    test('केवल रिकॉर्ड, पहली बार पास या पूरे अंक पर; हर entry पर नहीं', () {
      final old = [e(9, const PetResults(runSeconds: 330)), e(16, const PetResults(runSeconds: 326))];
      expect(save(old, const PetResults(runSeconds: 320)), ('record', 'पिछली बार से 6 सेकंड तेज़, 40 अंक'));
      expect(save(old, const PetResults(runSeconds: 326)), ('', 'पिछली बार जितना ही, 30 अंक'));
      expect(save(old, const PetResults(runSeconds: 328)), ('', 'पिछली बार से 2 सेकंड धीमे, 30 अंक'));
      expect(save(old, const PetResults(runSeconds: 299)).$1, 'record fullMarks');
      expect(save(old, const PetResults(runSeconds: 368)), ('', 'पिछली बार से 42 सेकंड धीमे, फ़ेल, पास के लिए 8 सेकंड और'));
      // पूरे अंक पहले से मिल रहे थे: दोबारा जश्न नहीं
      expect(save([e(16, const PetResults(highJumpInches: 60))], const PetResults(highJumpInches: 60)).$1, isEmpty);
      // पहली नाप: पास हो तो "पहली बार पास", फ़ेल हो तो कुछ नहीं
      expect(save(const [], const PetResults(highJumpInches: 50)), ('firstPass', 'ऊँची कूद 4 फ़ीट 2 इंच, 13 अंक'));
      expect(save(const [], const PetResults(highJumpInches: 40)).$1, isEmpty);
      expect(save(const [], const PetResults(runSeconds: 326)).$2, 'दौड़ 5 मिनट 26 सेकंड, 30 अंक');
    });

    test('पूरा टेस्ट पहली बार पास; कुल में पूरे अंक; गोले के इंच रिकॉर्ड नहीं', () {
      final two = [e(16, PetResults(runSeconds: 340, highJumpInches: 48))];
      expect(save(two, PetResults(shotPutInches: ftIn(16))).$1, 'testPass firstPass');
      final almost = [e(16, PetResults(runSeconds: 290, highJumpInches: 60, shotPutInches: ftIn(20)))];
      expect(save(almost, PetResults(shotPutInches: ftIn(21))).$1, 'totalFull record fullMarks');
      expect(save(almost, PetResults(shotPutInches: ftIn(20, 6))).$1, isEmpty);
      expect(save(almost, PetResults(runSeconds: 290, highJumpInches: 60, shotPutInches: ftIn(21))).$2, 'कुल 100/100, पिछली बार से 4 अंक ज़्यादा');
    });

    test('असंभव जैसी नाप की सीमाएँ', () {
      final sip = PetEngine.rules(PetExam.sipahi, m), dar = PetEngine.rules(PetExam.daroga, m);
      bool run(PetExam x, PetGender g, num v) => looksWrong(PetEngine.rules(x, g).run!, v);
      expect((run(PetExam.sipahi, m, 209), run(PetExam.sipahi, m, 210)), (true, false));
      expect((run(PetExam.sipahi, f, 134), run(PetExam.sipahi, f, 135)), (true, false));
      expect((run(PetExam.sscgd, m, 719), run(PetExam.sscgd, m, 720)), (true, false));
      expect((looksWrong(sip.rule(PetEvent.highJump)!, 97), looksWrong(sip.rule(PetEvent.highJump)!, 96)), (true, false));
      expect((looksWrong(dar.rule(PetEvent.longJump)!, 361), looksWrong(dar.rule(PetEvent.longJump)!, 360)), (true, false));
      expect((looksWrong(sip.rule(PetEvent.shotPut)!, ftIn(76)), looksWrong(sip.rule(PetEvent.shotPut)!, ftIn(75))), (true, false));
      final pull = PetEngine.rules(PetExam.agniveer, m).rule(PetEvent.pullUps)!;
      expect((looksWrong(pull, 61), looksWrong(pull, 60)), (true, false));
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
    testWidgets('परीक्षा बदलो → उसी परीक्षा का अपना डेटा, onExamChanged, और host के दोबारा बनाने पर भी चुनाव बना रहे', (t) async {
      size(t, 360, 1600);
      final picked = <PetExam>[];
      Widget page() => app(PhysicalHome(
            exam: PetExam.sipahi,
            gender: m,
            lang: 'hi',
            now: now,
            petHistory: [entry(16, PetExam.sipahi, m, const PetResults(highJumpInches: 52))],
            onExamChanged: picked.add,
          ));
      await t.pumpWidget(page());
      expect(within(tile(PetEvent.highJump), '17/25'), findsOneWidget);
      expect(box(PetExam.daroga), findsNothing); // बिना डेटा वाली परीक्षा का डिब्बा नहीं
      await t.tap(find.byKey(const ValueKey('ph_exam')));
      await t.pumpAndSettle();
      await t.tap(find.text('बिहार पुलिस दारोगा (SI)'));
      await t.pumpAndSettle();
      expect(picked, [PetExam.daroga]);
      // सिपाही की कूद दारोगा में नहीं आती
      expect(within(tile(PetEvent.highJump, PetExam.daroga), 'दर्ज करें'), findsOneWidget);
      expect(tile(PetEvent.longJump, PetExam.daroga), findsOneWidget);
      // सिपाही का डिब्बा नीचे, बंद, पर उसका डेटा वहीं
      expect(t.getTopLeft(box(PetExam.daroga)).dy, lessThan(t.getTopLeft(box(PetExam.sipahi)).dy));
      expect(tile(PetEvent.highJump), findsNothing);
      expect(headText(t, PetExam.sipahi), 'बिहार पुलिस सिपाही · 16 नव · अधूरा');
      await t.pumpWidget(page());
      expect(tile(PetEvent.longJump, PetExam.daroga), findsOneWidget);
    });

    testWidgets('टैब में: अंदर कोई "फ़िज़िकल" शीर्षक या पीछे-तीर नहीं; अलग पन्ने पर शीर्षक', (t) async {
      size(t, 360, 800);
      await t.pumpWidget(app(PhysicalHome(exam: PetExam.sipahi, gender: m, lang: 'hi', now: now)));
      expect(find.byType(AppBar), findsNothing);
      expect(find.text('फ़िज़िकल'), findsNothing);
      expect(find.byType(BackButton), findsNothing);
      expect(t.getTopLeft(find.byKey(const ValueKey('ph_exam'))).dy, lessThan(16));
      await t.pumpWidget(app(PhysicalHome(exam: PetExam.sipahi, gender: m, lang: 'hi', now: now, showAppBar: true)));
      expect(find.text('फ़िज़िकल'), findsOneWidget);
    });

    testWidgets('डिब्बे: बंद पंक्ति में पूरी कहानी; खोलने से चुनी परीक्षा नहीं बदलती; बटन से बदलती है', (t) async {
      size(t, 360, 3000);
      final picked = <PetExam>[];
      await t.pumpWidget(app(PhysicalHome(
        exam: PetExam.sipahi,
        gender: m,
        lang: 'hi',
        now: now,
        onExamChanged: picked.add,
        petHistory: [
          entry(16, PetExam.sipahi, m, PetResults(runSeconds: 326, highJumpInches: 56, shotPutInches: ftIn(20))),
          entry(20, PetExam.sipahi, m, PetResults(runSeconds: 318)),
          entry(18, PetExam.sscgd, m, const PetResults(runSeconds: 1430)),
          entry(21, PetExam.sscgd, m, const PetResults(runSeconds: 1460)),
          entry(12, PetExam.daroga, m, PetResults(runSeconds: 380, highJumpInches: 50, longJumpInches: 150, shotPutInches: ftIn(17))),
          entry(10, PetExam.agniveer, m, const PetResults(pullUps: 8)),
        ],
      )));
      expect(headText(t, PetExam.sipahi), 'बिहार पुलिस सिपाही · 20 नव · 82/100');
      expect(headText(t, PetExam.sscgd), 'SSC GD · 21 नव · फ़ेल');
      expect(headText(t, PetExam.daroga), 'बिहार पुलिस दारोगा · 12 नव · पास');
      expect(headText(t, PetExam.agniveer), 'अग्निवीर GD · 10 नव · अधूरा');
      expect(find.byKey(const ValueKey('ph_trend_sipahi_1')), findsOneWidget);
      expect(find.byKey(const ValueKey('ph_trend_sscgd_-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('ph_trend_daroga_1')), findsNothing); // एक ही अभ्यास: तीर नहीं
      expect(t.getSize(header(PetExam.sscgd)).height, 44);
      // केवल चुनी परीक्षा खुली
      expect(find.byType(ProgressGraph), findsOneWidget);
      await t.tap(header(PetExam.sscgd));
      await t.pumpAndSettle();
      expect(picked, isEmpty);
      expect(find.byType(ProgressGraph), findsNWidgets(2));
      expect(within(tile(PetEvent.run, PetExam.sscgd), '24:20'), findsOneWidget);
      expect(find.descendant(of: box(PetExam.sscgd), matching: find.textContaining('5:26')), findsNothing);
      // दूसरी परीक्षा की टाइल केवल दिखाने के लिए
      expect(t.widget<EventTile>(tile(PetEvent.run, PetExam.sscgd)).onTap, isNull);
      expect(t.widget<EventTile>(tile(PetEvent.run)).onTap, isNotNull);
      await t.tap(header(PetExam.sipahi));
      await t.pumpAndSettle();
      expect(tile(PetEvent.run), findsNothing);
      await t.tap(find.descendant(of: box(PetExam.sscgd), matching: find.text('इस परीक्षा की तैयारी चुनें')));
      await t.pumpAndSettle();
      expect(picked, [PetExam.sscgd]);
      expect(t.widget<EventTile>(tile(PetEvent.run, PetExam.sscgd)).onTap, isNotNull);
      expect(t.getTopLeft(box(PetExam.sscgd)).dy, lessThan(t.getTopLeft(box(PetExam.sipahi)).dy));
    });

    testWidgets('डंडी | रेखा: दोनों ग्राफ़ उसी परीक्षा की नापों से; हर अभ्यास की एक डंडी', (t) async {
      size(t, 360, 1800);
      await t.pumpWidget(app(PhysicalHome(exam: PetExam.sipahi, gender: m, lang: 'hi', now: now, petHistory: sample(m))));
      final bars = t.widget<BarChartView>(find.byType(BarChartView));
      final want = [for (final x in PhysicalLog(exam: PetExam.sipahi, gender: m, entries: sample(m)).totals) x.value.toDouble()];
      expect([for (final p in bars.points) p.y], want);
      expect(want.length, 4);
      expect(bars.refs.map((r) => r.label), ['न्यूनतम 42', 'पूरे अंक 100']);
      await t.tap(find.text('रेखा'));
      await t.pump();
      expect(find.byType(BarChartView), findsNothing);
      expect([for (final p in t.widget<LineChartView>(find.byType(LineChartView)).points) p.y], want);
      await t.tap(find.descendant(of: find.byType(ProgressGraph), matching: find.text('दौड़')));
      await t.pump();
      final line = t.widget<LineChartView>(find.byType(LineChartView));
      expect([for (final p in line.points) p.y], [352, 341, 333, 326]);
      expect(line.lowerIsBetter, isTrue);
      await t.tap(find.text('डंडी'));
      await t.pump();
      final run = t.widget<BarChartView>(find.byType(BarChartView));
      expect(run.lowerIsBetter, isTrue);
      expect(run.refs.map((r) => r.label), ['पास 6:00', 'पूरे अंक 5:00']);
    });

    testWidgets('अधूरा कुल: बाकी स्पर्धा का नाम; सब हों तो कुल/100', (t) async {
      size(t, 360, 1400);
      Widget page(Key k, PetResults r) => app(PhysicalHome(
          key: k, exam: PetExam.sipahi, gender: m, lang: 'hi', now: now, showAppBar: true, petHistory: [entry(16, PetExam.sipahi, m, r)]));
      await t.pumpWidget(page(const ValueKey(1), PetResults(runSeconds: 310, shotPutInches: ftIn(19))));
      expect(within(total(), 'ऊँची कूद बाकी'), findsOneWidget);
      expect(within(total(), '/100'), findsNothing);
      await t.pumpWidget(page(const ValueKey(2), PetResults(runSeconds: 310, highJumpInches: 48, shotPutInches: ftIn(19))));
      expect(within(total(), 'कुल 70/100'), findsOneWidget);
      expect(within(total(), 'अनुमान'), findsOneWidget);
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
      expect(within(total(PetExam.daroga), 'पास'), findsOneWidget);
      expect(find.textContaining('/100'), findsNothing);
      expect(find.text('कुल'), findsNothing);
      await t.pumpWidget(page(const ValueKey(2), 104));
      expect(within(total(PetExam.daroga), 'फ़ेल: लंबी कूद 4 इंच और'), findsOneWidget);
    });

    testWidgets('सूची: सुधारना और हटाना केवल उसी परीक्षा का दिन; हटाने से पहले पूछता है; 5 से ज़्यादा पर "सब देखें"', (t) async {
      size(t, 360, 2400);
      final log = <String>[];
      String d(PetTestEntry e) => '${e.exam.id} ${e.date.day} ${e.results.toJson()}';
      Widget page(List<PetTestEntry> h, {bool deletable = true}) => app(PhysicalHome(
            key: ValueKey('${h.length}$deletable'),
            exam: PetExam.sipahi,
            gender: m,
            lang: 'hi',
            now: now,
            petHistory: h,
            runHistory: [run(DateTime(2026, 11, 19, 6), oneMileMeters, 330)],
            onPetTestSaved: (e) => log.add('save ${d(e)}'),
            onPetTestDeleted: deletable ? (e) => log.add('del ${d(e)}') : null,
            onRunDeleted: deletable ? (r) => log.add('run ${r.startedAt.day}') : null,
            onAnnounce: (x) => log.add('say'),
            onCoins: (c, r) => log.add('coin'),
          ));
      final list = find.byKey(const ValueKey('ph_list_sipahi'));
      Finder inList(Finder f) => find.descendant(of: list, matching: f);
      final edit = inList(find.byTooltip('सुधारें')), del = inList(find.byTooltip('हटाएँ'));
      await t.pumpWidget(page([
        entry(16, PetExam.sipahi, m, const PetResults(runSeconds: 340, highJumpInches: 50)),
        entry(18, PetExam.sipahi, m, const PetResults(highJumpInches: 52)),
        entry(18, PetExam.daroga, m, const PetResults(highJumpInches: 55)),
      ]));
      expect(edit, findsNWidgets(2)); // GPS दौड़ नापी हुई है, सुधरती नहीं
      expect(del, findsNWidgets(3));
      expect(inList(find.textContaining('GPS दौड़ 5:30.0', findRichText: true)), findsWidgets);
      // एक स्पर्धा वाली: शीट, भरी हुई
      await t.tap(edit.first);
      await t.pumpAndSettle();
      expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('4')), findsNWidgets(2)); // 4 फ़ीट 4 इंच
      await t.enterText(find.byType(TextField).at(1), '5');
      await t.tap(find.text('सहेजें'));
      await t.pumpAndSettle();
      expect(log, ['save sipahi 18 {hj_in: 53}']);
      expect(burst, findsNothing);
      expect(within(tile(PetEvent.highJump), '4 फ़ीट 5 इंच'), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
      // कई स्पर्धाओं वाली: पूरा पन्ना; एक खाना ख़ाली करना भी सुधार है
      log.clear();
      await t.tap(edit.last);
      await t.pumpAndSettle();
      expect(find.byType(PetEntryScreen), findsOneWidget);
      expect(find.text('तारीख़: 16 नव'), findsOneWidget);
      await t.enterText(find.byType(TextField).at(2), '');
      await t.enterText(find.byType(TextField).at(3), '');
      await t.tap(find.text('सहेजें'));
      await t.pumpAndSettle();
      expect(log, ['del sipahi 16 {run_s: 340.0, hj_in: 50}', 'save sipahi 16 {run_s: 340.0}']);
      await t.pump(const Duration(seconds: 5));
      // हटाना: पहले "रहने दें", फिर सच में
      log.clear();
      await t.tap(del.last);
      await t.pumpAndSettle();
      expect(find.text('16 नव का अभ्यास हटाएँ?'), findsOneWidget);
      await t.tap(find.text('रहने दें'));
      await t.pumpAndSettle();
      expect(log, isEmpty);
      await t.tap(del.last);
      await t.pumpAndSettle();
      await t.tap(find.text('हटाएँ'));
      await t.pumpAndSettle();
      expect(log, ['del sipahi 16 {run_s: 340.0}']);
      expect(del, findsNWidgets(2));
      await t.tap(del.first); // 19 नव की GPS दौड़ सबसे ऊपर
      await t.pumpAndSettle();
      await t.tap(find.text('हटाएँ'));
      await t.pumpAndSettle();
      expect(log.last, 'run 19');
      expect(del, findsOneWidget);
      expect(headText(t, PetExam.daroga), contains('18 नव'));
      await t.pump(const Duration(seconds: 5));

      final many = [for (var i = 1; i <= 7; i++) entry(i, PetExam.sipahi, m, PetResults(highJumpInches: 48 + i))];
      await t.pumpWidget(page(many, deletable: false));
      expect(edit, findsNWidgets(4)); // 5 पंक्तियाँ, एक GPS
      expect(del, findsNothing);
      await t.tap(find.text('सब देखें (8)'));
      await t.pump();
      expect(edit, findsNWidgets(7));
    });

    testWidgets('"क्या यह सही है?": सुधारें → नहीं सहेजता; ठीक है → सहेजता है (शीट और पूरा टेस्ट)', (t) async {
      size(t, 360, 1800);
      final saved = <PetTestEntry>[];
      await t.pumpWidget(app(PhysicalHome(exam: PetExam.sipahi, gender: m, lang: 'hi', now: now, onPetTestSaved: saved.add)));
      final q = find.text('क्या यह सही है?');
      await t.tap(tile(PetEvent.run));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).at(0), '3');
      await t.enterText(find.byType(TextField).at(1), '10');
      await t.pump();
      await t.tap(find.text('सहेजें'));
      await t.pump();
      expect(q, findsOneWidget);
      expect(find.text('दौड़ 3:10'), findsOneWidget);
      await t.tap(find.text('सुधारें'));
      await t.pump();
      expect(q, findsNothing);
      expect(saved, isEmpty);
      await t.tap(find.text('सहेजें'));
      await t.pump();
      await t.enterText(find.byType(TextField).at(0), '5'); // नाप बदली तो सवाल हटे
      await t.pump();
      expect(q, findsNothing);
      await t.enterText(find.byType(TextField).at(0), '3');
      await t.pump();
      await t.tap(find.text('सहेजें'));
      await t.pump();
      await t.tap(find.text('ठीक है'));
      await t.pumpAndSettle();
      expect(saved.single.results.runSeconds, 190);
      await t.pump(const Duration(seconds: 5));

      await t.ensureVisible(find.text('पूरा टेस्ट दर्ज करें'));
      await t.tap(find.text('पूरा टेस्ट दर्ज करें'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).at(4), '80'); // गोला
      await t.pump();
      await t.ensureVisible(find.text('सहेजें'));
      await t.tap(find.text('सहेजें'));
      await t.pump();
      expect(q, findsOneWidget);
      expect(saved.length, 1);
      await t.ensureVisible(find.text('ठीक है'));
      await t.tap(find.text('ठीक है'));
      await t.pumpAndSettle();
      expect(saved.last.results.shotPutFeet, 80);
      await t.pump(const Duration(seconds: 5));
    });

    for (final still in [false, true]) {
      testWidgets('जश्न: रिकॉर्ड पर ${still ? 'स्थिर सुनहरी पट्टी (animation बंद)' : 'धमाका'}, साधारण नाप पर नहीं; वाक्य host को भी', (t) async {
        size(t, 360, 1800);
        final said = <String>[];
        await t.pumpWidget(app(
            still: still,
            PhysicalHome(
                exam: PetExam.sipahi,
                gender: m,
                lang: 'hi',
                now: now,
                petHistory: [entry(16, PetExam.sipahi, m, const PetResults(runSeconds: 326))],
                onAnnounce: said.add)));
        Future<void> pumps() async {
          for (var i = 0; i < 6; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
        }

        Future<void> save(String sec) async {
          await t.tap(tile(PetEvent.run));
          await pumps();
          await t.enterText(find.byType(TextField).at(0), '5');
          await t.enterText(find.byType(TextField).at(1), sec);
          await t.pump();
          await t.tap(find.text('सहेजें'));
          await t.pump();
          await t.pump(const Duration(milliseconds: 300));
        }

        await save('30');
        expect(burst, findsNothing);
        await t.pump(const Duration(seconds: 5));
        await save('20');
        expect(said, ['पिछली बार से 4 सेकंड धीमे, 30 अंक', 'पिछली बार से 6 सेकंड तेज़, 40 अंक']);
        expect(find.text(said.last), findsOneWidget); // toast
        expect(burst, findsOneWidget);
        expect(find.text('नया रिकॉर्ड!'), findsOneWidget);
        expect(find.byKey(const ValueKey('ph_burst')), still ? findsNothing : findsOneWidget);
        await t.pump(const Duration(milliseconds: 1000));
        await t.pump(const Duration(milliseconds: 600));
        expect(burst, findsNothing);
        await t.pump(const Duration(seconds: 5));
      });
    }

    testWidgets('अग्निवीर: गड्ढा और ज़िग-ज़ैग एक छूने में; कुल पूरा हो जाता है', (t) async {
      size(t, 360, 2000);
      final saved = <PetTestEntry>[];
      await t.pumpWidget(app(PhysicalHome(
          exam: PetExam.agniveer,
          gender: m,
          lang: 'hi',
          now: now,
          petHistory: [entry(16, PetExam.agniveer, m, const PetResults(runSeconds: 340, pullUps: 9))],
          onPetTestSaved: saved.add)));
      expect(within(total(PetExam.agniveer), 'गड्ढा पार करना, ज़िग-ज़ैग संतुलन बाकी'), findsOneWidget);
      Finder pick(PetEvent e, String l) => find.descendant(of: find.byKey(ValueKey('ph_bool_agniveer_${e.id}')), matching: find.text(l));
      await t.tap(pick(PetEvent.ditch, 'पास'));
      await t.pump(const Duration(seconds: 6));
      await t.tap(pick(PetEvent.ditch, 'पास')); // वही जवाब दोबारा: कुछ नहीं सहेजता
      await t.pump(const Duration(seconds: 6));
      expect(saved.length, 1);
      await t.tap(pick(PetEvent.zigzag, 'पास'));
      await t.pump();
      expect(find.text('पूरा टेस्ट पास!'), findsOneWidget);
      await t.pump(const Duration(seconds: 6));
      expect(within(total(PetExam.agniveer), 'कुल 81/100'), findsOneWidget);
      await t.tap(pick(PetEvent.zigzag, 'फ़ेल'));
      await t.pump(const Duration(seconds: 6));
      expect(within(total(PetExam.agniveer), 'फ़ेल: ज़िग-ज़ैग संतुलन'), findsOneWidget);
      expect(saved.last.results.toJson(), {'ditch': true, 'zigzag': false});
    });

    testWidgets('शेयर: callback हो तभी बटन, उसी परीक्षा के साथ', (t) async {
      size(t, 360, 2400);
      final shared = <PetExam>[];
      Widget page(ValueChanged<PetExam>? f) =>
          app(PhysicalHome(key: ValueKey(f == null), exam: PetExam.sipahi, gender: m, lang: 'hi', now: now, petHistory: sample(m), onShareReport: f));
      await t.pumpWidget(page(null));
      expect(find.text('शेयर'), findsNothing);
      await t.pumpWidget(page(shared.add));
      await t.ensureVisible(find.text('शेयर'));
      await t.tap(find.text('शेयर'));
      expect(shared, [PetExam.sipahi]);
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
      expect(within(total(), 'कुल 64/100'), findsOneWidget);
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

    testWidgets('दौड़ का इतिहास: खुलते ही केवल चुनी परीक्षा की दौड़; दूसरी परीक्षा की अलग चिप में', (t) async {
      size(t, 360, 800);
      await t.pumpWidget(app(RunHistoryScreen(exam: PetExam.sipahi, gender: m, lang: 'hi', runs: [
        run(DateTime(2026, 11, 20, 6), oneMileMeters, 350),
        run(DateTime(2026, 11, 21, 6), 1600, 325, exam: PetExam.agniveer),
      ])));
      expect(find.text('5:50.0'), findsNWidgets(2)); // सबसे अच्छा + सूची
      expect(find.text('20 अंक'), findsOneWidget);
      expect(find.text('5:25.0'), findsNothing);
      await t.tap(find.text('अग्निवीर GD'));
      await t.pump();
      expect(find.text('5:25.0'), findsNWidgets(2));
      expect(find.text('60 अंक'), findsOneWidget);
      expect(find.text('5:50.0'), findsNothing);
    });
  });

  for (final lang in ['hi', 'en']) {
    for (final g in PetGender.values) {
      for (final e in PetExam.values) {
        testWidgets('320×640, अक्षर 1.3, ${e.id} ${g.id} $lang: पूरा पन्ना, कोई overflow नहीं', (t) async {
          size(t, 320, 640);
          for (final (k, h) in [('full', sample(g)), ('few', sample(g).take(8).toList()), ('empty', <PetTestEntry>[])]) {
            await t.pumpWidget(app(
                PhysicalHome(
                    key: ValueKey(k),
                    exam: e,
                    gender: g,
                    lang: lang,
                    now: now,
                    petHistory: h,
                    onPetTestDeleted: (_) {},
                    onRunDeleted: (_) {},
                    onShareReport: (_) {},
                    runHistory: k == 'full' ? [run(DateTime(2026, 11, 22, 6), PetEngine.rules(e, g).run?.distanceMeters ?? 1600, 320.4, exam: e, g: g)] : const []),
                scale: 1.3));
            await t.pumpAndSettle();
            final list = find.byType(ListView);
            Future<void> walk() async {
              for (var i = 0; i < 16; i++) {
                await t.drag(list, const Offset(0, -250));
                await t.pump();
                // कोई अक्षर "…" से कटा नहीं
                for (final p in t.renderObjectList<RenderParagraph>(find.byType(RichText))) {
                  expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
                }
              }
              expect(t.takeException(), isNull);
            }

            await walk();
            if (k == 'empty') continue;
            // दूसरी परीक्षा का डिब्बा भी खुला, दोनों रूप के ग्राफ़
            final other = header(e == PetExam.daroga ? PetExam.sipahi : PetExam.daroga);
            await t.scrollUntilVisible(other, -200, scrollable: find.byType(Scrollable).first);
            await t.ensureVisible(other);
            await t.pumpAndSettle();
            await t.tap(other);
            await t.pumpAndSettle();
            await walk();
            await t.drag(list, const Offset(0, 9000));
            await t.pumpAndSettle();
            final line = find.text(lang == 'hi' ? 'रेखा' : 'Line');
            await t.scrollUntilVisible(line, 200, scrollable: find.byType(Scrollable).first);
            await t.ensureVisible(line.first);
            await t.pumpAndSettle();
            await t.tap(line.first);
            await t.pump();
            await walk();
          }
          // चुनने वाली शीट और झटपट entry (keyboard के साथ) भी
          await t.drag(find.byType(ListView), const Offset(0, 9000));
          await t.pumpAndSettle();
          await t.tap(find.byKey(const ValueKey('ph_exam')));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('320×640 अक्षर 1.3: झटपट entry शीट और सवाल keyboard के ऊपर', (t) async {
    size(t, 320, 640);
    await t.pumpWidget(app(PhysicalHome(exam: PetExam.daroga, gender: f, lang: 'hi', now: now, petHistory: sample(f)), scale: 1.3));
    final x = tile(PetEvent.longJump, PetExam.daroga);
    await t.scrollUntilVisible(x, 100, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(x);
    await t.pumpAndSettle();
    await t.tap(x);
    t.view.viewInsets = const FakeViewPadding(bottom: 280 * 3);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, '35');
    await t.pump();
    await t.ensureVisible(find.text('सहेजें'));
    await t.tap(find.text('सहेजें'));
    await t.pumpAndSettle();
    expect(find.text('क्या यह सही है?'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  // ---- निदेशक के लिए चित्र (केवल --update-goldens पर बनते हैं) ----

  /// ऐप की तरह: ऊपर शेल का शीर्षक, नीचे टैब पट्टी की जगह ख़ाली नहीं छोड़ी।
  Widget shotPage({bool still = true, double scale = 1}) => app(
      still: still,
      scale: scale,
      Scaffold(
        appBar: AppBar(title: const Text('फ़िज़िकल')),
        body: PhysicalHome(
          exam: PetExam.sipahi,
          gender: m,
          lang: 'hi',
          now: now,
          petHistory: [
            for (final x in sample(m))
              if (x.exam != PetExam.agniveer) x,
          ],
          runHistory: [run(DateTime(2026, 11, 22, 6), oneMileMeters, 318), run(DateTime(2026, 11, 19, 6), 5000, 1432, exam: PetExam.sscgd)],
          onPetTestDeleted: (_) {},
          onRunDeleted: (_) {},
          onShareReport: (_) {},
        ),
      ));
  Future<void> show(WidgetTester t, Finder x, double dy) async {
    await t.scrollUntilVisible(x, 150, scrollable: find.byType(Scrollable).first);
    await t.drag(find.byType(ListView), Offset(0, dy - t.getTopLeft(x).dy), touchSlopY: 0);
    await t.pumpAndSettle();
  }

  for (final (w, h, scale, n) in [(360.0, 800.0, 1.0, 'A_top_360'), (320.0, 640.0, 1.3, 'A_top_320')]) {
    testWidgets('चित्र $n', (t) async {
      size(t, w, h);
      await t.pumpWidget(shotPage(scale: scale));
      await t.pumpAndSettle();
      await golden(find.byType(MaterialApp), n);
      await t.drag(find.byType(ListView), const Offset(0, -9000));
      await t.pumpAndSettle();
      await golden(find.byType(MaterialApp), '${n}_bottom');
      await show(t, find.byType(ProgressGraph), 70);
      await golden(find.byType(MaterialApp), '${n}_graph');
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('चित्र पूरा पन्ना', (t) async {
    size(t, 360, 1630);
    await t.pumpWidget(shotPage());
    await t.pumpAndSettle();
    await golden(find.byType(MaterialApp), 'A_full_page_360');
  });

  testWidgets('चित्र B C D F', (t) async {
    size(t, 360, 800);
    await t.pumpWidget(shotPage());
    await t.pumpAndSettle();
    await show(t, find.byType(ProgressGraph), 140);
    await golden(find.byType(MaterialApp), 'B_bars_total');
    await t.tap(find.text('रेखा'));
    await t.tap(find.descendant(of: find.byType(ProgressGraph), matching: find.text('दौड़')));
    await t.pumpAndSettle();
    await golden(find.byType(MaterialApp), 'C_line_run');
    await t.tap(find.text('डंडी'));
    await t.pumpAndSettle();
    await golden(find.byType(MaterialApp), 'C2_bars_run');
    await show(t, find.byKey(const ValueKey('ph_list_sipahi')), 90);
    await golden(find.byType(MaterialApp), 'F_list');
    await t.tap(find.byTooltip('हटाएँ').at(1));
    await t.pumpAndSettle();
    await golden(find.byType(MaterialApp), 'F2_delete');
    await t.tap(find.text('रहने दें'));
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView), const Offset(0, 9000));
    await t.pumpAndSettle();
    await t.tap(tile(PetEvent.run));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), '3');
    await t.enterText(find.byType(TextField).at(1), '10');
    await t.pump();
    await t.tap(find.text('सहेजें'));
    await t.pumpAndSettle();
    await golden(find.byType(MaterialApp), 'D_sanity');
  });

  testWidgets('चित्र E', (t) async {
    size(t, 360, 800);
    for (final still in [false, true]) {
      await t.pumpWidget(KeyedSubtree(key: ValueKey(still), child: shotPage(still: still)));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(tile(PetEvent.run));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.enterText(find.byType(TextField).at(0), '5');
      await t.enterText(find.byType(TextField).at(1), '12');
      await t.pump();
      await t.tap(find.text('सहेजें'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 420));
      await t.pump(const Duration(milliseconds: 60));
      await golden(find.byType(MaterialApp), still ? 'E2_still' : 'E_burst');
      await t.pump(const Duration(seconds: 2));
      await t.pump(const Duration(seconds: 5));
    }
  });

  testWidgets('चित्र: अग्निवीर, लाइट थीम', (t) async {
    size(t, 360, 800);
    Duo.light = true;
    addTearDown(() => Duo.light = false);
    await t.pumpWidget(app(PhysicalHome(exam: PetExam.agniveer, gender: m, lang: 'hi', now: now, petHistory: sample(m))));
    await t.pumpAndSettle();
    await golden(find.byType(MaterialApp), 'G_agniveer_light');
  });
}
