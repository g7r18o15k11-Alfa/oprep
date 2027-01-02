// ALFA PET कोच का नतीजा, "आज का टेस्ट", फ़्री/PRO का ताला और My Progress; चित्र run_flow_test जैसे।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/screens/coach_report_screen.dart';
import 'package:oprep_physical/src/screens/lap_mode_screen.dart';
import 'package:oprep_physical/src/screens/level_screen.dart';
import 'package:oprep_physical/src/screens/start_choices.dart';
import 'package:oprep_physical/src/screens/technique_screen.dart';
import 'package:oprep_physical/src/screens/warmup_screen.dart';
import 'package:oprep_physical/src/widgets/game.dart' show nextTestGoal;
import 'package:oprep_physical/src/screens/measure_screen.dart';
import 'package:oprep_physical/src/screens/pain_check_screen.dart';
import 'package:oprep_physical/src/screens/practice_screen.dart';
import 'package:oprep_physical/src/screens/test_board.dart';

import 'run_flow_test.dart' hide main;
import 'support.dart';

Finder key(String k) => find.byKey(ValueKey(k));

PetTestEntry day(int d, PetResults r) => PetTestEntry(date: DateTime(2026, 12, d), exam: PetExam.sipahi, gender: PetGender.male, results: r);
final log = [
  day(12, const PetResults(runSeconds: 352, highJumpInches: 48, shotPutInches: 204)),
  day(16, const PetResults(runSeconds: 341, highJumpInches: 48, shotPutInches: 204)),
  day(20, const PetResults(runSeconds: 333, highJumpInches: 50, shotPutInches: 216)),
  day(24, const PetResults(runSeconds: 326, highJumpInches: 52, shotPutInches: 216)),
  day(28, const PetResults(runSeconds: 318, highJumpInches: 52, shotPutInches: 216)),
];

void main() {
  setUpAll(loadFonts);
  tearDown(() => theme('dark'));

  Future<Host> host(WidgetTester t, {bool locked = false, int? left, double w = 360, double h = 800, double scale = 1, String lang = 'hi', RunPhone phone = const RunPhone()}) async {
    final x = Host(t, w: w, h: h, scale: scale, lang: lang)
      ..phone = phone
      ..board = true
      ..player = lang == 'hi' ? 'मनोज कुमार' : 'Manoj Kumar'
      ..pet = [...log]
      ..pro = ProGate(locked: locked, freeLeft: left, onPro: () => pros++);
    pros = 0;
    await x.open();
    await art(t);
    return x;
  }

  for (final (id, look, w, h, scale) in [('dark', 'dark', 360.0, 800.0, 1.0), ('light', 'light', 360.0, 800.0, 1.0), ('white', 'white', 360.0, 800.0, 1.0), ('small', 'dark', 320.0, 640.0, 1.3)]) {
    testWidgets('दौड़ → नतीजा → ऊँची कूद → कार्ड → प्रगति ($id)', (t) async {
      theme(look);
      final x = await host(t, left: 2, w: w, h: h, scale: scale);
      neat(t, 'घड़ी');
      expect(key('rd_free'), findsOneWidget);
      await shot('${id}_1_watch');
      await x.start();
      await x.go(700, 5.2);
      neat(t, 'दौड़');
      expect(t.widget<ActionBtn>(key('rw_finish')).onTap, isNull, reason: 'आख़िरी चौथाई से पहले फ़िनिश बंद');
      expect(key('rw_pause'), findsNothing, reason: 'स्क्रीन लॉक');
      await shot('${id}_2_live');
      await x.go(1620, 5.2);
      neat(t, 'जॉगिंग');
      await x.jog();
      expect(x.runs, hasLength(1), reason: 'पूरी दौड़ अपने-आप सहेजी');
      expect(key('tb_board'), findsOneWidget);
      neat(t, 'नतीजा');
      await shot('${id}_3_result');
      expect(key('tb_next'), findsOneWidget);
      await x.tap(key('tb_next'));
      expect(find.byType(TestBoard), findsOneWidget);
      neat(t, 'अगली स्पर्धा');
      await t.tapAt(const Offset(10, 10));
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      await t.scrollUntilVisible(key('rw_progress'), 80, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(key('rw_progress'));
      await t.pump();
      await x.tap(key('rw_progress'));
      expect(key('pr_level'), findsOneWidget);
      neat(t, 'प्रगति');
      await shot('${id}_4_progress');
      await x.end();
    });
  }

  testWidgets('ख़ुद फ़िनिश: समय छात्र का, GPS का फ़र्क़ साथ; स्लाइड से ही रुकता है', (t) async {
    final x = await host(t, left: 2);
    await x.start();
    await x.go(700, 5.2);
    await t.drag(key('rw_slide'), const Offset(60, 0), warnIfMissed: false);
    await t.pump();
    expect(key('rw_pause'), findsNothing, reason: 'छोटी स्लाइड से नहीं खुलता');
    final knob = t.getTopLeft(key('rw_slide')) + const Offset(30, 24);
    await t.dragFrom(knob, const Offset(320, 0));
    await t.pump();
    expect(key('rw_pause'), findsOneWidget);
    await t.pump(const Duration(seconds: 9));
    expect(key('rw_pause'), findsNothing, reason: 'अपने-आप फिर लॉक');
    await x.go(1556, 5.2);
    await shot('hand_1_live');
    final ms = x.tracker.elapsedMs;
    await x.tap(key('rw_finish'));
    expect(x.runs.single.targetTimeMs, ms);
    await x.jog();
    expect(key('rw_pick'), findsOneWidget);
    neat(t, 'चुनाव');
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
    await shot('hand_2_result_clean');
    await x.tap(key('fp_gps'));
    neat(t, 'GPS से');
    await x.end();
  });

  test('पहले से चुनी आवाज़: लड़के को महिला, लड़की को पुरुष', () => expect(PetGender.values.map(defaultVoice), [for (final g in PetGender.values) g == PetGender.male ? PetGender.female : PetGender.male]));

  test('दर्द में सलाह कभी टेस्ट की नहीं', () => expect(PainStage.values.map(planFor), [RunPlan.tempo, RunPlan.easy, RunPlan.rest, RunPlan.doctor]));

  test('सेकंड बचाओ: Boss के 80-80-80, और छात्र के बस से तेज़ नहीं', () {
    expect(bankLaps(limit: 360, lap: 80, ability: 320), (lap: 80, last: 120));
    expect(bankLaps(limit: 360, lap: 80, ability: 331), (lap: 80, last: 120));
    expect(bankLaps(limit: 360, lap: 80, ability: 345), (lap: 82, last: 114));
    expect(bankLaps(limit: 360, lap: 80, ability: 360), (lap: 85, last: 105));
    expect(bankLaps(limit: 360, lap: 80, ability: 320, mile: true).last, 118);
  });

  test('अगले टेस्ट का लक्ष्य 5 से 10 सेकंड बेहतर; सीमा उतनी ही पास हो तो वही', () {
    final r = PetEngine.rules(PetExam.sipahi, PetGender.male).run!;
    expect(nextTestGoal(r, 309), 299); // 5:00 से कम = 50 अंक
    expect(nextTestGoal(r, 327.4), 320);
    for (var x = 240.0; x < 520; x += 1.3) {
      expect(x.ceil() - nextTestGoal(r, x), inInclusiveRange(5, 10), reason: '$x');
    }
  });

  testWidgets('अभ्यास-दौड़ और ट्रैक नापना', (t) async {
    for (final (id, w, h, k) in [('', 360.0, 800.0, 1.0), ('small_', 320.0, 640.0, 1.3)]) {
      t.view.physicalSize = Size(w * 3, h * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final s = PStrings('hi'), rule = PetEngine.rules(PetExam.sipahi, PetGender.male).run!;
      for (final (n, page) in [
        ('practice', PracticeScreen(s: s, exam: PetExam.sipahi, rule: rule, target: RunTarget.choices(PetExam.sipahi, PetGender.male, rule).first)),
        ('measure_1', MeasureScreen(s: s, accuracy: 4, tracks: const [(name: 'गाँव की सड़क', meters: 1600), (name: 'स्कूल का मैदान', meters: 400)])),
        (
          'report',
          CoachReportScreen(
            s: s,
            onMentor: (_, _) {},
            picked: const {'tired'},
            runs: [
              for (final (d, l) in [(12, [74, 79, 88, 80]), (18, [73, 78, 86, 79]), (24, [72, 78, 87, 78]), (30, [72, 77, 85, 76])])
                RunSession(startedAt: DateTime(2026, 12, d), exam: PetExam.sipahi, gender: PetGender.male, targetMeters: 1609.344, distanceMeters: 1609.344, elapsedMs: 330000, reachedTarget: true, targetTimeMs: 330000, lapsMs: [for (var i = 1; i <= l.length; i++) l.take(i).fold(0, (a, b) => a + b) * 1000]),
            ],
            advise: (p) => [if (p.contains('tired')) (icon: Icons.favorite_rounded, title: 'एरोबिक बेस बढ़ाइए', text: 'हफ़्ते में छोटी दौड़ के साथ लंबी, आराम वाली दौड़ भी कीजिए।')],
          )
        ),
        ('pain_1', PainCheckScreen(s: s, onGo: (_, _) {})),
        ('pain_1b', PainCheckScreen(key: const ValueKey(1), s: s, onGo: (_, _) {}, startPlace: 'shin')),
        for (final x in PainStage.values) ('pain_${x.name}', PainCheckScreen(key: ValueKey(x), s: s, onGo: (_, _) {}, start: (place: 'shin', stage: x))),
        ('talk', TalkModeScreen(s: s, onDone: (_, _) {})),
        ('friend', FriendScreen(s: s, exam: PetExam.sipahi, name: 'रोहन', onStart: (_) {})),
        ('warmup', WarmupScreen(s: s, onReady: (_) {})),
        ('cool', themed(Scaffold(body: CooldownView(s: s, ms: 309600, left: 32, onResult: () {})))),
        ('rhythm', PracticeScreen(key: const ValueKey(3), s: s, exam: PetExam.sipahi, rule: rule, target: null, rhythm: true, onMentor: (_, _) {})),
        ('tech_m', TechniqueScreen(s: s, girl: false, onTest: () {})),
        ('tech_f', TechniqueScreen(key: const ValueKey(1), s: s, girl: true, onTest: () {})),
        ('tech_hg', TechniqueScreen(key: const ValueKey(2), s: s, girl: true, saveLegs: true, shin: true, onTest: () {})),
        ('level', LevelScreen(s: s, onDone: (_) {})),
        ('lapmode', LapModeScreen(s: s, even: const [78, 77, 79, 79], goal: 313, bank: bankLaps(limit: 360, lap: 80, ability: 320, mile: true), limit: 360, advised: LapMode.bank, onDone: (_) {})),
        ('measure_2', MeasureScreen(s: s, accuracy: 4, walked: 1040, onEnd: () {})),
      ]) {
        await t.pumpWidget(MaterialApp(
            key: UniqueKey(), debugShowCheckedModeBanner: false, theme: physicalTheme(), builder: (c, x) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(k), disableAnimations: true), child: x!), home: page));
        await art(t);
        neat(t, n);
        await shot('$id$n');
      }
    }
  });

  testWidgets('कोच कब बोले: 100 / 200 / 400, चुनाव याद', (t) async {
    theme('dark');
    final x = await host(t, left: 2);
    await x.tap(key('rd_gear'));
    expect(x.settings.every, 200);
    neat(t, 'सेटिंग');
    await shot('set_200');
    await x.tap(key('fe_100'));
    expect(x.settings.every, 100);
    expect(RunSettings.fromJson(x.settings.toJson()).every, 100);
    await shot('set_100');
  });

  // laps of 400 m at these seconds; the card under the laps table
  for (final (id, laps, card) in [
    ('base', [86, 88, 100, 125], 'mentor'),
    ('small', [88, 88, 90, 92], 'mentor'),
    ('fast', [62, 78, 86, 96], 'fast_start'),
    ('good', [76, 78, 80, 84], ''),
  ]) {
    testWidgets('आख़िरी चक्कर टूटा तो एक ही कार्ड ($id)', (t) async {
      theme('dark');
      final x = await host(t, left: 2);
      await x.start();
      for (final (i, l) in laps.indexed) {
        await x.go(i == 3 ? 1625 : (i + 1) * 400, 400 / l);
      }
      await x.jog();
      final list = find.byType(Scrollable).first;
      await t.scrollUntilVisible(key('rw_laps'), 120, scrollable: list);
      for (final k in ['mentor', 'fast_start']) {
        if (k != card) expect(key(k), findsNothing);
      }
      if (card.isNotEmpty) {
        await t.scrollUntilVisible(key(card), 120, scrollable: list);
        Scrollable.ensureVisible(t.element(key(card)), alignment: .12);
        await t.pump();
        neat(t, card);
        await shot('why_$id');
      }
      if (id == 'base') {
        expect(find.descendant(of: key('mentor'), matching: find.textContaining('एरोबिक बेस')), findsWidgets);
        await x.tap(key('mn_call'));
        expect(x.mentor, [(MentorWay.call, MentorTopic.base)]);
      }
    });
  }

  testWidgets('पूरी दौड़ की आवाज़: लय, पकड़, खिंचाव, जॉगिंग, नतीजा', (t) async {
    final x = await host(t, left: 2);
    x.settings = x.settings.copyWith(talk: TalkMode.friend);
    await x.end();
    await x.open();
    await x.start();
    x.voice.said.clear();
    for (final (i, l) in const [74, 75, 75, 74].indexed) {
      await x.go(i == 3 ? 1620 : (i + 1) * 400, 400 / l);
    }
    expect(x.voice.said.last, contains('रुक मत'));
    x.voice.said.add('---');
    await x.jog();
    printOnFailure(x.voice.said.join('\n'));
    String said(String part) => x.voice.said.firstWhere((y) => y.contains(part), orElse: () => '');
    expect(said('शरीर सीधा'), x.voice.said.first);
    expect(said('आगे वाला'), isNotEmpty, reason: 'लैप 3');
    expect(said('आख़िरी चक्कर'), isNotEmpty);
    expect(said('आख़िरी दो सौ'), isNotEmpty);
    expect(x.voice.said.last, allOf(contains('पैदल चल'), contains('4 मिनट 5'), contains('50 अंक')));
    expect(x.voice.said, hasLength(18));
    await x.end();
  });

  testWidgets('जेब में: बैटरी एक बार पूछे, Volume दो बार = फ़िनिश, चलती दौड़ की प्रति', (t) async {
    final phone = Pocket();
    final x = await host(t, left: 2, phone: phone);
    await x.tap(key('rd_start'));
    expect(key('rn_battery'), findsOneWidget);
    neat(t, 'बैटरी');
    await shot('battery');
    await x.tap(key('ask_yes'));
    expect(phone.asked, 1);
    await x.tap(key('rw_count'));
    await x.go(700, 5);
    await t.pump(const Duration(seconds: 1));
    expect(phone.press, isNull, reason: 'आख़िरी चौथाई से पहले Volume से दौड़ ख़त्म न हो');
    await t.pump(const Duration(seconds: 12));
    expect(phone.kept?.distanceMeters, closeTo(700, 12));
    await x.go(1590, 5);
    await t.pump(const Duration(seconds: 1));
    expect(find.textContaining('Volume'), findsOneWidget);
    neat(t, 'Volume');
    final ms = x.tracker.elapsedMs;
    phone.press!();
    await t.pump();
    await t.pump(const Duration(milliseconds: 20));
    expect(x.runs.single.targetTimeMs, ms);
    expect((phone.press, phone.kept), (null, null));
    await x.jog();
    await x.end();
  });

  testWidgets('भूली हुई दौड़ 5 मिनट बिना हलचल अपने-आप बंद, बिना बोले; रुकी हुई 10 मिनट पर', (t) async {
    final x = await host(t, left: 2);
    await x.start();
    await x.go(500, 5);
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    x.voice.said.clear();
    for (var i = 0; i < 270; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(x.tracker.state, RunState.running);
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(x.tracker.state, RunState.finished);
    expect(find.text('दौड़ अपने-आप बंद हुई'), findsOneWidget);
    expect(x.voice.said, isEmpty);
    await x.end();
  });

  testWidgets('फ़्री मोड: घड़ी चलती है, कोच चुप, केवल समय; ताले पर PRO', (t) async {
    final x = await host(t, locked: true);
    neat(t, 'घड़ी');
    await shot('free_1_watch');
    await x.start();
    x.voice.said.clear();
    await x.go(700, 5.2);
    expect(x.voice.said, isEmpty);
    expect(key('rw_marks'), findsNothing);
    expect(key('rw_locked'), findsOneWidget);
    neat(t, 'दौड़');
    await shot('free_2_live');
    await x.go(1620, 5.2);
    await x.jog();
    expect(x.runs, hasLength(1), reason: 'डेटा बनता रहे');
    expect(key('rw_done_marks'), findsNothing);
    neat(t, 'नतीजा');
    await shot('free_3_result');
    expect(pros, 0);
    await x.tap(key('tb_high_jump'));
    expect(pros, 1);
    await x.tap(key('rw_progress'));
    expect(key('pro_lock'), findsOneWidget);
    neat(t, 'प्रगति');
    await shot('free_4_progress');
    await t.tapAt(const Offset(180, 600));
    expect(pros, 2);
    await x.end();
  });
}

int pros = 0;

class Pocket extends RunPhone {
  int asked = 0;
  VoidCallback? press;
  RunSession? kept;
  @override
  bool get volumeFinish => true;
  @override
  void armFinish(VoidCallback? onPress) => press = onPress;
  @override
  Future<bool> batteryFree() async => asked > 0;
  @override
  Future<void> askBattery() async => asked++;
  @override
  void keep(RunSession? run) => kept = run;
}
