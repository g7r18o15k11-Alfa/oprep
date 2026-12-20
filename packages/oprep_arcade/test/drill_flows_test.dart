import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:oprep_arcade/src/ui/env.dart';
import 'package:oprep_arcade/src/ui/fx.dart';

import 'helpers.dart';

class Log {
  final results = <DrillQuestionResult>[];
  final mistakes = <ArcadeMistake>[];
  final spoken = <(String, String)>[];
  final minutes = <int>[];
  final mastered = <ArcadeMastered>[];
  int hushes = 0;
  ArcadeStudyHooks hooks({ExamPace? pace}) => ArcadeStudyHooks(
    onQuestionResult: results.add,
    onMistake: mistakes.add,
    onMastered: mastered.add,
    speak: (text, lang) async => spoken.add((text, lang)),
    stopSpeech: () async => hushes++,
    onActiveMinute: (_, m) => minutes.add(m),
    examPace: pace,
  );
}

DrillItem fact(String id, String prompt, List<String> opts, {String? speak, String? rule}) =>
    DrillItem(id: id, prompt: prompt, options: opts, correctIndex: 0, subject: 'math', speak: speak, speakLang: speak == null ? null : 'en-IN', rule: rule);

final items = [
  fact('a', '2 + 3 = ?', ['5', '6', '4', '7']),
  fact('b', '4 + 4 = ?', ['8', '9', '7', '6']),
  fact('c', '9 − 3 = ?', ['6', '5', '3', '12']),
];

Future<void> open(WidgetTester t, ArcadeEnv env, DrillSource src, DrillPlayConfig cfg) async {
  phone(t, size: const Size(360, 800));
  await show(t, DrillPlayPage(env: env, source: src, config: cfg));
  await t.pump(const Duration(milliseconds: 100));
}

Finder opt(String text) => find.descendant(of: find.byType(PressButton), matching: find.text(text));

ListDrillSource list(List<DrillItem> l) => ListDrillSource(id: 'test', titleHi: 'टेस्ट', subject: 'math', list: l, kind: DrillKind.fact, shuffle: false);

void main() {
  setUpAll(loadFonts);

  testWidgets('right answers: points, streak banner, live result callbacks; round ends with stats', (t) async {
    final log = Log();
    final env = makeEnv(ArcadeGames.fastFire, 'hi', hooks: log.hooks());
    await open(t, env, list(items), const DrillPlayConfig(recordKey: 'test', title: 'टेस्ट', roundSize: 3));
    expect(find.text('2 + 3 = ?'), findsOneWidget);
    await t.tap(opt('5'));
    await t.pump(const Duration(milliseconds: 900));
    expect(log.results.single.correct, isTrue);
    await t.tap(opt('8'));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.textContaining('2 लगातार! +100'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 900));
    await t.tap(opt('6'));
    await t.pump(const Duration(milliseconds: 1000));
    expect(find.text('राउंड पूरा!'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(log.mistakes, isEmpty);
    expect(env.progress.best['ff.test'], greaterThan(1500));
    expect(find.text('ग़लतियाँ सुधारें (0)'), findsNothing, reason: 'no redemption without mistakes');
    await teardownWidget(t);
  });

  testWidgets('wrong answer → buzz, right option + rule; mistake reported; redemption round fixes it', (t) async {
    final log = Log();
    final sound = _Sound();
    final env = ArcadeEnv(
      gameId: ArcadeGames.fastFire,
      lang: 'hi',
      progress: sampleProgress(),
      sound: sound,
      haptics: false,
      reduceMotion: true,
      now: testNow,
      seed: 1,
      hooks: log.hooks(),
    );
    final l = [
      fact('a', '2 + 3 = ?', ['5', '6', '4', '7'], rule: 'जोड़: 2 + 3 = 5'),
      items[1],
    ];
    await open(t, env, list(l), const DrillPlayConfig(recordKey: 'test', title: 'टेस्ट', roundSize: 2));
    await t.tap(opt('6'));
    await t.pump(const Duration(milliseconds: 50));
    expect(sound.played, contains(Sfx.afsos));
    expect(find.text('सही उत्तर: 5'), findsOneWidget);
    expect(find.textContaining('जोड़: 2 + 3 = 5', findRichText: true), findsOneWidget);
    expect(log.mistakes.single.chosen, '6');
    expect(log.mistakes.single.itemId, 'a');
    await t.pump(const Duration(milliseconds: 2000));
    await t.tap(opt('8'));
    await t.pump(const Duration(milliseconds: 1000));
    final redeem = find.text('ग़लतियाँ सुधारें (1)');
    expect(redeem, findsOneWidget, reason: 'the redemption button is shown first');
    await t.tap(redeem);
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('2 + 3 = ?'), findsOneWidget);
    expect(find.textContaining('नियम: जोड़'), findsOneWidget, reason: 'redemption shows the rule up front');
    await t.tap(opt('5'));
    await t.pump(const Duration(milliseconds: 1000));
    expect(find.text('सारी ग़लतियाँ सुधर गईं!'), findsOneWidget);
    expect(log.mistakes.length, 1, reason: 'redemption answers are not re-reported as mistakes');
    expect(log.results.length, 3);
    await teardownWidget(t);
  });

  testWidgets('three shields: the round ends; replay is immediate and free', (t) async {
    final env = makeEnv(ArcadeGames.fastFire, 'en');
    final l = [
      for (var i = 0; i < 6; i++) fact('x$i', '$i + 1 = ?', ['${i + 1}', '${i + 2}', '${i + 3}', '${i + 4}']),
    ];
    await open(t, env, list(l), const DrillPlayConfig(recordKey: 'test', title: 'Test', roundSize: 6));
    for (var i = 0; i < 3; i++) {
      await t.tap(opt('${i + 2}'));
      await t.pump(const Duration(milliseconds: 2000));
    }
    expect(find.text('Shields gone — replay now, free!'), findsOneWidget);
    await t.tap(find.text('Play again (free)'));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byIcon(Icons.shield_rounded), findsNWidgets(3));
    await teardownWidget(t);
  });

  testWidgets('timeout counts as a wrong answer with chosen = null', (t) async {
    final log = Log();
    final env = makeEnv(ArcadeGames.fastFire, 'hi', hooks: log.hooks());
    await open(t, env, list(items), const DrillPlayConfig(recordKey: 'test', title: 'टेस्ट'));
    await t.pump(const Duration(seconds: 9));
    expect(log.mistakes.single.timedOut, isTrue);
    expect(log.results.single.chosenIndex, isNull);
    expect(find.textContaining('समय ख़त्म'), findsOneWidget);
    await teardownWidget(t);
  });

  testWidgets('number pad: typing the answer is accepted at once', (t) async {
    final log = Log();
    final env = makeEnv(ArcadeGames.mathRain, 'hi', hooks: log.hooks());
    final l = [
      fact('m', '7 × 8 = ?', ['56', '54', '63', '48']),
    ];
    await open(t, env, list(l), const DrillPlayConfig(recordKey: 'pad', title: 'गुणा', numpad: true, roundSize: 1));
    expect(find.text('7 × 8'), findsOneWidget, reason: 'the problem bubble falls');
    await t.tap(opt('5'));
    await t.pump();
    expect(log.results, isEmpty);
    await t.tap(opt('6'));
    await t.pump(const Duration(milliseconds: 50));
    expect(log.results.single.correct, isTrue);
    await teardownWidget(t);
  });

  testWidgets('word rain: the full sentence is spoken (en-IN), then सही! (hi-IN)', (t) async {
    final log = Log();
    final env = makeEnv(ArcadeGames.wordRain, 'hi', hooks: log.hooks());
    final it = rainItems('en').firstWhere((i) => i.id == 'en.pres.01');
    final d = DrillItem(
      id: 'wr:${it.id}',
      prompt: it.text.replaceFirst('_', '____'),
      options: it.options.take(3).toList(),
      correctIndex: 0,
      speak: it.full,
      speakLang: 'en-IN',
    );
    await open(t, env, list([d]), const DrillPlayConfig(recordKey: 'wr', title: 'wr', speakOnCorrect: true, timer: DrillTimerMode.fall, roundSize: 1));
    await t.tap(opt('goes'));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('सही!'), findsOneWidget, reason: 'subtitle always visible');
    await t.pump(const Duration(milliseconds: 900));
    expect(log.spoken, [('Nowadays my sister goes to school by bus.', 'en-IN'), ('सही!', 'hi-IN')]);
    await teardownWidget(t);
  });

  testWidgets('v0.3.4: speech stops when the next question appears and when the game closes', (t) async {
    final log = Log();
    final env = makeEnv(ArcadeGames.wordRain, 'hi', hooks: log.hooks());
    await open(
      t,
      env,
      list([
        fact('a', '2 + 2 = ____', ['4', '5'], speak: 'two plus two is four'),
        fact('b', '3 + 3 = ____', ['6', '7'], speak: 'three plus three is six'),
      ]),
      const DrillPlayConfig(recordKey: 'wr', title: 'wr', speakOnCorrect: true, roundSize: 2),
    );
    final first = log.hushes;
    expect(first, greaterThanOrEqualTo(1), reason: 'first question also clears any older speech');
    await t.tap(opt('4'));
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(seconds: 3));
    expect(find.textContaining('3 + 3'), findsWidgets, reason: 'moved to the next question');
    expect(log.hushes, greaterThan(first), reason: 'next question → previous speech stopped');
    final beforeClose = log.hushes;
    await teardownWidget(t);
    expect(log.hushes, greaterThan(beforeClose), reason: 'game closed → speech stopped');
  });

  testWidgets('mute silences speech', (t) async {
    final log = Log();
    final p = sampleProgress()..soundOn = false;
    final env = makeEnv(ArcadeGames.wordRain, 'hi', hooks: log.hooks(), progress: p);
    await open(
      t,
      env,
      list([
        fact('s', 'x ____', ['a', 'b'], speak: 'x a'),
      ]),
      const DrillPlayConfig(recordKey: 'wr', title: 'wr', speakOnCorrect: true, roundSize: 1),
    );
    await t.tap(opt('a'));
    await t.pump(const Duration(milliseconds: 900));
    expect(log.spoken, isEmpty);
    await teardownWidget(t);
  });

  testWidgets('match board: tap two cards to swap, check → pairs scored; all right = correct', (t) async {
    final log = Log();
    final env = makeEnv(
      ArcadeGames.fastFire,
      'en',
      hooks: log.hooks(pace: const ExamPace(secondsPerQuestion: 72, examNameHi: 'दरोगा')),
    );
    final spec = MatchSpec(l1: const [('A', 'Sambhar'), ('B', 'Lonar')], l2: const [('1', 'Rajasthan'), ('2', 'Maharashtra')], answerCode: 'A-1, B-2');
    final it = DrillItem(
      id: 'mq',
      prompt: 'Match',
      options: const ['A-1, B-2', 'A-2, B-1'],
      correctIndex: 0,
      kind: DrillKind.exam,
      qtype: 'match',
      match: spec,
    );
    await open(t, env, list([it]), const DrillPlayConfig(recordKey: 'm', title: 'M', roundSize: 1, timer: DrillTimerMode.exam));
    expect(find.text('Match the pairs'), findsOneWidget);
    expect(find.text('Match: 2 min 6 s'), findsOneWidget, reason: '72 s × 1.75 for match');
    // the board never starts solved: with 2 rows it starts swapped → one swap solves it
    await t.tap(find.text('Rajasthan'));
    await t.pump();
    await t.tap(find.text('Maharashtra'));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('Check'));
    await t.pump(const Duration(milliseconds: 50));
    final r = log.results.single;
    expect(r.correct, isTrue);
    expect((r.matchPairsRight, r.matchPairsTotal), (2, 2));
    expect(r.skin, 'match');
    await teardownWidget(t);
  });

  testWidgets('exam items: timer = pace × speed level; static arena for statements', (t) async {
    final env = makeEnv(
      ArcadeGames.fastFire,
      'hi',
      hooks: Log().hooks(pace: const ExamPace(secondsPerQuestion: 72, examNameHi: 'दरोगा')),
    );
    final q = const PracticeQuestion(
      id: 'st',
      textHi: 'कथनों पर विचार कीजिए:\n1. क\n2. ख',
      optionsHi: ['केवल 1', 'केवल 2', 'दोनों', 'कोई नहीं'],
      answer: 2,
      qtype: 'statement',
    ).toDrillItem('hi')!;
    await open(t, env, list([q]), const DrillPlayConfig(recordKey: 'p', title: 'P', timer: DrillTimerMode.exam, speed: SpeedLevel.fast, roundSize: 1));
    expect(find.text('कथन: 81 से'), findsOneWidget, reason: '72 × 1.5 × 0.75');
    expect(find.text('A'), findsOneWidget, reason: 'arena cards with letters');
    await teardownWidget(t);
  });

  testWidgets('active minutes reach the host while playing a study game', (t) async {
    final log = Log();
    final env = makeEnv(ArcadeGames.wordRain, 'hi', hooks: log.hooks());
    env.clock.start();
    env.clock.add(const Duration(seconds: 61));
    env.tickMinutes();
    env.tickMinutes();
    expect(log.minutes, [1]);
  });

  testWidgets('practice: exam mode goes to the app runner; game mode opens the start page', (t) async {
    phone(t, size: const Size(360, 800));
    var exam = 0;
    PracticeOutcome? out;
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
      hooks: const ArcadeStudyHooks(examPace: ExamPace(secondsPerQuestion: 72, examNameHi: 'दरोगा')),
    );
    const qs = [
      PracticeQuestion(id: 'q1', textHi: '2 + 2 = ?', optionsHi: ['4', '5', '3', '6'], answer: 0),
    ];
    await show(
      t,
      Builder(
        builder: (ctx) => Material(
          child: Column(
            children: [
              TextButton(
                onPressed: () async => await ArcadePractice.open(
                  ctx,
                  config: cfg,
                  request: const PracticeRequest(id: 'x', titleHi: 'मॉक', questions: qs, mode: PracticeMode.exam),
                  openExamRunner: () async => exam++,
                ),
                child: const Text('exam'),
              ),
              TextButton(
                onPressed: () async => out = await ArcadePractice.open(
                  ctx,
                  config: cfg,
                  request: const PracticeRequest(id: 'x', titleHi: 'अभ्यास', questions: qs),
                ),
                child: const Text('game'),
              ),
            ],
          ),
        ),
      ),
    );
    await t.tap(find.text('exam'));
    await t.pump();
    expect(exam, 1);
    await t.tap(find.text('game'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    // v0.3.8: एक ही "MCQ टेस्ट" खिड़की — परीक्षा-गति/रफ़्तार नहीं; दौर 2: "हर प्रश्न 30 सेकंड…" पंक्ति भी नहीं
    expect(find.text('MCQ टेस्ट'), findsOneWidget);
    expect(find.textContaining('72 सेकंड'), findsNothing);
    expect(find.textContaining('हर प्रश्न के लिए 30 सेकंड'), findsNothing);
    // v0.3.7: "कितने प्रश्न करने हैं?" — 1 ही उपलब्ध (दौर 2: "1 उपलब्ध" हेडिंग की पंक्ति में)
    expect(find.text('1 उपलब्ध'), findsOneWidget);
    await t.ensureVisible(find.byKey(const ValueKey('pr_start')));
    await t.tap(find.text('स्टार्ट MCQ'));
    await t.pump();
    await t.pump();
    await t.pump(McqCountdown.total); // दौर 2: पूरी स्क्रीन 3-2-1
    await t.pump(const Duration(milliseconds: 100));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('2 + 2 = ?'), findsOneWidget);
    await t.tap(opt('4'));
    await t.pump(const Duration(milliseconds: 1200));
    expect(find.text('राउंड पूरा!'), findsOneWidget);
    await t.tap(find.text('आर्केड पर लौटें'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byIcon(Icons.arrow_back_rounded));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(out, isNotNull);
    expect(out!.correct, 1);
    expect(out!.results.single.itemId, 'q1');
    await teardownWidget(t);
  });

  testWidgets('hub lists the study drills as always free and opens them without a charge', (t) async {
    phone(t, size: const Size(360, 2400));
    final starts = <(String, int)>[];
    await show(
      t,
      ArcadeHome(
        lang: 'hi',
        level: WarriorLevel.bronze,
        spendableCoins: 0,
        unlocked: const {},
        playMinutesToday: 0,
        progress: sampleProgress(),
        onUnlock: (_, _) {},
        onStartPlay: (id, c) async {
          starts.add((id, c));
          return true;
        },
        onPlayEnded: (_, _) {},
        sound: const SilentArcadeSound(),
        now: testNow,
        haptics: false,
      ),
    );
    for (final g in [ArcadeGames.wordRain, ArcadeGames.mathRain, ArcadeGames.fastFire]) {
      expect(find.text(ArcadeStrings('hi').t('g.$g')), findsOneWidget);
    }
    expect(find.text('हमेशा मुफ़्त'), findsNWidgets(3));
    await t.tap(find.text('शब्द-बारिश'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('हिंदी व्याकरण'), findsWidgets);
    expect(starts, isEmpty);
    await teardownWidget(t);
  });

  testWidgets('sentence builder: 3-second hint, then tap words in order (undo by tapping a slot) → spoken', (t) async {
    final log = Log();
    final env = makeEnv(ArcadeGames.wordRain, 'hi', hooks: log.hooks());
    final it = builderItems(const ['sp'], ui: 'hi', tier: 3).first;
    await open(t, env, list([it]), const DrillPlayConfig(recordKey: 'wb', title: 'wb', speakOnCorrect: true, roundSize: 1, timer: DrillTimerMode.fall));
    expect(find.text('समझ गया, शुरू करें!'), findsOneWidget, reason: 'hint card before the type-b round');
    await t.pump(const Duration(milliseconds: 3100));
    expect(find.text('समझ गया, शुरू करें!'), findsNothing);
    final tiles = it.order!.tiles;
    // place the first word, take it back, then build the sentence
    await t.tap(opt(tiles.first).first);
    await t.pump();
    await t.tap(find.text(tiles.first[0].toUpperCase() + tiles.first.substring(1)).first);
    await t.pump();
    expect(log.results, isEmpty);
    for (final w in tiles) {
      await t.tap(opt(w).first);
      await t.pump();
    }
    expect(log.results.single.correct, isTrue);
    await t.pump(const Duration(milliseconds: 900));
    expect(log.spoken.first, (it.order!.answerText, 'en-IN'));
    await teardownWidget(t);
  });

  testWidgets('sentence builder: a wrong order is judged wrong and reported with the built sentence', (t) async {
    final log = Log();
    final env = makeEnv(ArcadeGames.wordRain, 'en', hooks: log.hooks());
    final it = builderItems(const ['sp'], ui: 'en', tier: 3).first;
    await open(t, env, list([it]), const DrillPlayConfig(recordKey: 'wb', title: 'wb', roundSize: 1));
    await t.tap(find.text('Got it, start!'));
    await t.pump();
    for (final w in it.order!.tiles.reversed) {
      await t.tap(opt(w).first);
      await t.pump();
    }
    expect(log.results.single.correct, isFalse);
    expect(log.mistakes.single.chosen, isNot(it.order!.answerText));
    expect(find.textContaining('Your order'), findsOneWidget);
    await teardownWidget(t);
  });
}

class _Sound implements ArcadeSound {
  final played = <Sfx>[];
  @override
  Future<void> play(Sfx s) async => played.add(s);
  @override
  Future<void> dispose() async {}
}
