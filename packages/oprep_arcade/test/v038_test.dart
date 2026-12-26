// v0.3.8 (निदेशक): MCQ की एक खिड़की (स्तर + गिनती + "रिकॉर्ड करके खेलें"), रफ़्तार-विकल्प नहीं, हर प्रश्न 30 s,
// MCQ में "जान/कवच" नहीं (राउंड चुनी गिनती पूरी होने पर ही ख़त्म), नई खेल-धुन।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:oprep_arcade/src/ui/fx.dart';

import 'helpers.dart';

PracticeQuestion q(int i, {int? level}) => PracticeQuestion(
  id: 'q$i',
  textHi: 'प्रश्न संख्या $i क्या है?',
  textEn: 'What is question number $i?',
  optionsHi: ['$i', '${i + 100}', '${i + 200}', '${i + 300}'],
  optionsEn: ['$i', '${i + 100}', '${i + 200}', '${i + 300}'],
  answer: 0,
  level: level,
);

Future<void> openPractice(WidgetTester t, PracticeRequest r, {ArcadeRecordHooks record = const ArcadeRecordHooks()}) async {
  final cfg = ArcadeConfig(
    lang: 'hi',
    level: WarriorLevel.bronze,
    spendableCoins: 0,
    progress: sampleProgress(),
    onStartPlay: (_, _) async => true,
    onResult: (_, _) {},
    sound: const SilentArcadeSound(),
    haptics: false,
    now: testNow,
    hooks: ArcadeStudyHooks(record: record, examPace: const ExamPace(secondsPerQuestion: 72, examNameHi: 'दरोगा')),
  );
  await show(
    t,
    Builder(
      builder: (ctx) => Material(child: TextButton(onPressed: () => ArcadePractice.open(ctx, config: cfg, request: r), child: const Text('go'))),
    ),
  );
  await t.tap(find.text('go'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

Finder opt(String text) => find.descendant(of: find.byType(PressButton), matching: find.text(text));

void main() {
  setUpAll(loadFonts);

  testWidgets('दौर 2 — एक खिड़की: "MCQ टेस्ट" पट्टी, टॉपिक-डिब्बा, कठिनाई नहीं, "N उपलब्ध" हेडिंग में, − N + , 10·20·सभी, "स्टार्ट MCQ"', (t) async {
    phone(t, size: const Size(360, 1600));
    await openPractice(
      t,
      PracticeRequest(id: 'x', titleHi: 'नदियाँ', subtitle: 'भूगोल · भारत', questions: [for (var i = 1; i <= 30; i++) q(i, level: i <= 20 ? 1 : 3)], initialLevel: 3),
    );
    const a = ArcadeStrings('hi');
    expect(find.byKey(const ValueKey('mcq_title')), findsOneWidget);
    expect(find.text('भूगोल · भारत'), findsOneWidget);
    for (final k in ['pace.exam', 'pace.fast', 'pace.topper']) {
      expect(find.textContaining(a.t(k)), findsNothing, reason: k);
    }
    expect(find.textContaining('72'), findsNothing);
    // कठिनाई का डिब्बा नहीं; पहले से चुना स्तर (3) बेअसर — सारे 30
    expect(find.byKey(const ValueKey('mcq_level_box')), findsNothing);
    expect(find.text(a.t('mcq.level')), findsNothing);
    expect(find.text('30 उपलब्ध'), findsOneWidget);
    expect(find.byKey(const ValueKey('count_avail')), findsNothing, reason: 'नीचे की "उपलब्ध: N" पंक्ति नहीं');
    expect(find.text(a.t('cnt.hint')), findsNothing);
    expect(find.byKey(const ValueKey('mcq_time_line')), findsNothing, reason: '"हर प्रश्न 30 सेकंड…" पंक्ति नहीं');
    expect(find.textContaining('सेकंड'), findsNothing);
    // "N उपलब्ध" उसी पंक्ति में जिसमें "कितने प्रश्न करने हैं?"
    final head = t.getRect(find.text(a.t('cnt.title')));
    final avail = t.getRect(find.byKey(const ValueKey('pr_count_avail')));
    expect((head.center.dy - avail.center.dy).abs(), lessThan(12));
    // − [10] + और त्वरित 10 · 20 · सभी (30)
    expect(find.byKey(const ValueKey('count_minus')), findsOneWidget);
    expect(find.byKey(const ValueKey('count_plus')), findsOneWidget);
    expect(find.byKey(const ValueKey('pr_quick_10')), findsOneWidget);
    expect(find.byKey(const ValueKey('pr_quick_20')), findsOneWidget);
    expect(find.byKey(const ValueKey('pr_quick_30')), findsNothing, reason: '30 = सभी');
    expect(find.text('सभी (30)'), findsOneWidget);
    expect(t.widget<TextField>(find.byKey(const ValueKey('count_field'))).controller!.text, '10');
    await t.tap(find.byKey(const ValueKey('pr_quick_all')));
    await t.pump();
    expect(t.widget<TextField>(find.byKey(const ValueKey('count_field'))).controller!.text, '30');
    await t.tap(find.byKey(const ValueKey('pr_quick_20')));
    await t.pump();
    expect(t.widget<TextField>(find.byKey(const ValueKey('count_field'))).controller!.text, '20');
    await t.tap(find.byKey(const ValueKey('count_plus')));
    await t.pump();
    expect(t.widget<TextField>(find.byKey(const ValueKey('count_field'))).controller!.text, '21');
    // बटन पर केवल "स्टार्ट MCQ" (गिनती नहीं)
    expect(find.descendant(of: find.byKey(const ValueKey('pr_start')), matching: find.text('स्टार्ट MCQ')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('pr_start')), matching: find.textContaining('21')), findsNothing);
    expect(find.byKey(const ValueKey('mcq_record')), findsNothing, reason: 'host ने prepare नहीं दिया');
    // चुनी गिनती से खेल: 21 प्रश्न, सारे स्तर
    await t.tap(find.byKey(const ValueKey('pr_start')));
    await t.pump();
    await t.pump();
    await t.pump(McqCountdown.total); // दौर 2: पूरी स्क्रीन 3-2-1
    await t.pump(const Duration(milliseconds: 100));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('प्रश्न 1 / 21'), findsOneWidget);
    await teardownWidget(t);
  });

  testWidgets('MCQ में जान/कवच नहीं: 4 ग़लत के बाद भी राउंड चलता है; हर प्रश्न 30 s', (t) async {
    phone(t, size: const Size(360, 1600));
    await openPractice(t, PracticeRequest(id: 'x', titleHi: 'अभ्यास', questions: [for (var i = 1; i <= 8; i++) q(i)], initialCount: 6));
    await t.tap(find.byKey(const ValueKey('pr_start')));
    await t.pump();
    await t.pump();
    await t.pump(McqCountdown.total); // दौर 2: पूरी स्क्रीन 3-2-1
    await t.pump(const Duration(milliseconds: 100));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byIcon(Icons.shield_rounded), findsNothing);
    // समय-पट्टी 30 से शुरू
    final bar = t.widget<TimerBar>(find.byType(TimerBar));
    expect(bar.secondsLeft, 30);
    for (var k = 1; k <= 4; k++) {
      expect(find.text('प्रश्न $k / 6'), findsOneWidget);
      await t.tap(opt('${k + 100}'));
      await t.pump(const Duration(milliseconds: 3500));
    }
    expect(find.text('प्रश्न 5 / 6'), findsOneWidget, reason: 'ग़लतियों से राउंड ख़त्म नहीं होता');
    await teardownWidget(t);
  });

  testWidgets('"रिकॉर्ड करके खेलें": ऐप की सेटिंग (prepare) → हाँ = खेल तुरंत शुरू', (t) async {
    phone(t, size: const Size(360, 1600));
    ArcadePlayInfo? asked;
    await openPractice(
      t,
      PracticeRequest(id: 'x', titleHi: 'अभ्यास', questions: [for (var i = 1; i <= 12; i++) q(i)]),
      record: ArcadeRecordHooks(prepare: (c, info) async {
        asked = info;
        return true;
      }),
    );
    expect(find.text('रिकॉर्ड करके खेलें'), findsOneWidget);
    await t.ensureVisible(find.byKey(const ValueKey('mcq_record')));
    await t.tap(find.byKey(const ValueKey('mcq_record')));
    await t.pump();
    await t.pump();
    await t.pump(McqCountdown.total); // दौर 2: पूरी स्क्रीन 3-2-1
    await t.pump(const Duration(milliseconds: 100));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(asked?.gameId, 'practice');
    expect(find.text('प्रश्न 1 / 10'), findsOneWidget, reason: 'कोई और खिड़की नहीं — सीधे खेल');
    await teardownWidget(t);
  });

  test('खेल-धुन: तीनों परतें अलग-अलग, घंटी-धुन वाली drive परत bar 1 और 2 में अलग (सवाल/जवाब)', () {
    for (final st in MusicStyle.values) {
      final l = MusicSynth.render(st);
      final n = l[1].length;
      final quarter = n ~/ 4;
      var diff = 0.0;
      for (var i = 0; i < quarter; i++) {
        diff += (l[1][i] - l[1][i + quarter]).abs();
      }
      expect(diff / quarter, greaterThan(0.001), reason: '${st.name}: सवाल और जवाब की धुन अलग');
    }
  });
}
