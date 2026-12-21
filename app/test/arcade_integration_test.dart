// v0.3.1 integration: अभ्यास → खेल (oprep_arcade), परिणाम एक ही बार, परीक्षा-गति, TTS hook, mute switch,
// खेलों की 1/3/7 दोहराई, संस्करण, Home हेडर, लीडरबोर्ड की टिकी पट्टी + goldens (MCQ टैब → खेल, प्रश्न-बारिश,
// आर्केड hub)।
// चलाएँ: flutter test test/arcade_integration_test.dart   (goldens: --update-goldens)
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/sync_logic.dart';
import 'package:oprep/content/essentials.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/coins.dart';
import 'package:oprep/core/feedback.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/core/version.dart';
import 'package:oprep/main.dart';
import 'package:oprep/screens/arcade.dart';
import 'package:oprep/screens/cloud_ui.dart';
import 'package:oprep/screens/essentials.dart';
import 'package:oprep/screens/game_practice.dart';
import 'package:oprep/screens/qa.dart' show usePhotoPicker;
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/study.dart';
import 'package:oprep/screens/study_finder.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/common.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
// ignore: implementation_imports
import 'package:oprep_arcade/src/games/drill_play.dart' show DrillDebug;

import 'screens_test.dart' show seeded, app, settle, teardown, testNow;
import 'ui_v031_test.dart' show phone;

/// नक़ली खेल: हर प्रश्न का उत्तर भेजता है (हर तीसरा ग़लत), फिर "फिर खेलें" + "ग़लतियाँ सुधारें" जैसा दोबारा
/// वही उत्तर — गिनती फिर भी एक ही बार होनी चाहिए।
class FakeGame {
  final calls = <(PracticeRequest, ArcadeConfig)>[];
  bool zoneWasOpen = false;
  int replay = 2;

  Future<PracticeOutcome?> open(BuildContext context, {required ArcadeConfig config, required PracticeRequest request, Future<void> Function()? openExamRunner}) async {
    calls.add((request, config));
    zoneWasOpen = AppScope.read(context).tracker.inZone;
    final h = config.hooks;
    final results = <DrillQuestionResult>[];
    for (var round = 0; round < replay; round++) {
      for (final (i, q) in request.questions.indexed) {
        final ok = i % 3 != 2 || round > 0; // दूसरे राउंड में सब सही — पर पहला उत्तर ही गिना जाए
        final it = q.toDrillItem(config.lang)!;
        final chosen = ok ? it.correctIndex : (it.correctIndex + 1) % it.options.length;
        final r = DrillQuestionResult(itemId: it.id, ref: it.ref, correct: ok, chosenIndex: chosen, ms: 4000, allottedMs: 72000);
        results.add(r);
        if (!ok) {
          h.onMistake?.call(ArcadeMistake(gameId: ArcadeGames.fastFire, itemId: it.id, ref: it.ref, prompt: it.prompt, answer: it.answer, subject: it.subject, options: it.options));
        }
        h.onQuestionResult?.call(r);
      }
    }
    return PracticeOutcome(results: results, rounds: replay, bestScore: 4200, seconds: 95);
  }
}

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
}

Future<List<Question>> _qs(WidgetTester t, AppState st, int n) async {
  late List<Question> qs;
  await t.runAsync(() async {
    final m = await st.repo.manifest('sipahi');
    qs = (await st.repo.topicQuestions('sipahi', m.topicById['history-1-1']!)).take(n).toList();
  });
  return qs;
}

/// एक बटन जो startTest(spec) बुलाता है
Widget _launcher(AppState st, TestSpec spec) =>
    app(st, Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => startTest(c, () async => spec), child: const Text('go'))))));

Future<void> _go(WidgetTester t) async {
  await t.tap(find.text('go'));
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeGame game;
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });
  setUp(() {
    game = FakeGame();
    GamePractice.opener = game.open;
    Speaker.instance = FakeSpeaker();
  });
  tearDown(() {
    GamePractice.opener = ArcadePractice.open;
    Speaker.instance = FakeSpeaker();
  });

  group('practice → game routing (हर kind)', () {
    for (final kind in gameKinds) {
      testWidgets('$kind → खेल (प्रश्न-बारिश)', (t) async {
        phone(t);
        final st = await seeded(t);
        final qs = await _qs(t, st, 6);
        await t.pumpWidget(_launcher(st, TestSpec(kind: kind, exam: 'sipahi', title: kind, questions: qs, ref: kind == 'topic' ? 'history-1-1' : null, track: kind != 'ca_quiz')));
        await _go(t);
        expect(game.calls, hasLength(1), reason: kind);
        expect(find.byType(TestScreen), findsNothing);
        final req = game.calls.single.$1;
        expect(req.mode, PracticeMode.game);
        expect(req.questions.map((q) => q.id).toSet(), qs.map((q) => q.id).toSet());
        await teardown(t);
      });
    }
    for (final kind in examRunnerKinds) {
      testWidgets('$kind → परीक्षा-runner (timer, palette, negative marking)', (t) async {
        phone(t);
        final st = await seeded(t);
        final qs = await _qs(t, st, 4);
        await t.pumpWidget(_launcher(st, TestSpec(kind: kind, exam: 'sipahi', title: kind, questions: qs, examMode: kind != 'boss', durationSec: kind == 'boss' ? null : 600, ref: 'history-1')));
        await _go(t);
        expect(game.calls, isEmpty, reason: kind);
        expect(find.byType(TestScreen), findsOneWidget);
        await teardown(t);
      });
    }
    testWidgets('exam mode always runner, even for a practice kind', (t) async {
      phone(t);
      final st = await seeded(t);
      final qs = await _qs(t, st, 3);
      await t.pumpWidget(_launcher(st, TestSpec(kind: 'topic', exam: 'sipahi', title: 'x', questions: qs, examMode: true, durationSec: 300)));
      await _go(t);
      expect(game.calls, isEmpty);
      expect(find.byType(TestScreen), findsOneWidget);
      await teardown(t);
    });
    test('placement stays static (no game, no startTest)', () {
      final src = File('lib/screens/placement.dart').readAsStringSync();
      expect(src.contains('ArcadePractice'), isFalse);
      expect(src.contains('openGamePractice'), isFalse);
      expect(src.contains('startTest('), isFalse);
    });
    test('the mapper keeps qtype, ml/mle, explanation and the shown option order', () {
      final q = Question.fromJson({
        'id': 'q-m', 's': 'geography', 'qt': 'match', 'q': 'सुमेलित कीजिए', 'qe': 'Match', 'o': ['a', 'b', 'c', 'd'], 'oe': ['A', 'B', 'C', 'D'], 'a': 2,
        'x': 'व्याख्या', 'xe': 'Why', 'ml': {'l1': [], 'l2': []}, 'mle': {'l1': [], 'l2': []},
      });
      final p = practiceQuestion(q);
      expect((p.id, p.qtype, p.answer, p.textEn, p.explanationHi), ('q-m', 'match', 2, 'Match', 'व्याख्या'));
      expect(p.ml, isNotNull);
      expect(p.mle, isNotNull);
      expect(p.body, same(q));
      expect(p.recall, isFalse);
    });
    testWidgets('Essentials quick test → खेल (याद-कार्ड: recall timer, परीक्षा-गति नहीं)', (t) async {
      phone(t);
      final st = await seeded(t);
      late EssDeck d;
      await t.runAsync(() async => d = (await st.repo.essentials('sipahi')).decks.values.firstWhere((x) => x.cards.length >= 10));
      await t.pumpWidget(app(st, Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => openEssQuickGame(c, d, seed: 3), child: const Text('go'))))));
      await _go(t);
      expect(game.calls, hasLength(1));
      final (req, cfg) = game.calls.single;
      expect(req.questions.length, 10);
      expect(req.questions.every((q) => q.recall), isTrue);
      // साझा MCQ-सेटअप का "किस तरह के प्रश्न?" खंड (पहले typeIds null → खंड ग़ायब)
      expect(req.typeIds, kCommissionQTypes);
      expect(req.hideEmptyTypes, isTrue, reason: 'Essential Kit: जो प्रश्न-रूप लागू नहीं (कथन/सुमेलन…) वे "जल्द" के साथ नहीं दिखते');
      expect(req.questions.first.toDrillItem('hi')!.kind, DrillKind.fact);
      expect(game.zoneWasOpen, isTrue, reason: 'पढ़ाई-समय StudyZone जैसा गिना जाए');
      expect(st.tracker.inZone, isFalse);
      // हर उत्तर Essentials की Leitner स्थिति में (तेज़-परीक्षा जैसा)
      expect(req.questions.where((q) => st.ess.state(q.id) != null).length, 10);
      expect(cfg.hooks.examPace, isNotNull); // परीक्षा-प्रश्नों के लिए उपलब्ध, पर याद-कार्ड इसे नहीं लेते
      await teardown(t);
    });
  });

  group('result recording exactly once', () {
    testWidgets('daily quiz: एक TestRecord, quiz-सिक्के एक बार, मिशन-काम, महारत एक बार; पढ़ाई-समय दोहरा नहीं', (t) async {
      phone(t);
      final st = await seeded(t);
      st.progress.doneByDay.remove(dayKey(testNow)); // आज का "quiz" मिशन-काम फिर से
      final qs = await _qs(t, st, 9);
      final testsBefore = st.progress.tests.length;
      final quizBefore = st.coins.byReason['quiz'] ?? 0;
      final missionBefore = st.coins.byReason['mission'] ?? 0;
      final secBefore = st.tracker.secondsByDay[dayKey(testNow)] ?? 0;
      final attemptsBefore = {for (final q in qs) q.id: st.progress.qa[q.id]?.n ?? 0};
      await t.pumpWidget(_launcher(st, TestSpec(kind: 'daily_quiz', exam: 'sipahi', title: 'quiz', questions: qs)));
      await _go(t);
      final s = GamePractice.last!;
      expect(s.recordCount, 1);
      s.finish(null); // दूसरी बार बुलाना = कुछ नहीं
      expect(s.recordCount, 1);
      expect(st.progress.tests.length, testsBefore + 1);
      final rec = st.progress.tests.first;
      expect((rec.kind, rec.n, rec.correct, rec.wrong, rec.durationSec), ('daily_quiz', 9, 6, 3, 95));
      expect((st.coins.byReason['quiz'] ?? 0) - quizBefore, 6 * CoinRules.quizCorrect);
      expect(st.progress.doneToday('quiz'), isTrue);
      expect((st.coins.byReason['mission'] ?? 0) - missionBefore, lessThanOrEqualTo(CoinRules.missionTask));
      for (final q in qs) {
        expect((st.progress.qa[q.id]?.n ?? 0) - attemptsBefore[q.id]!, 1, reason: 'प्रश्न ${q.id} एक ही बार');
      }
      // ग़लत (हर तीसरा) गलती-डायरी में; खेल-दोहराई में दोबारा नहीं
      expect([for (var i = 2; i < 9; i += 3) st.progress.isMistake(qs[i].id)], everyElement(isTrue));
      expect(st.arcade.reviews, isEmpty);
      // पढ़ाई-समय: सिर्फ़ StudyTracker की zone (TestScreen जैसा) — creditStudy नहीं
      expect(game.zoneWasOpen, isTrue);
      expect(st.tracker.inZone, isFalse);
      expect(st.tracker.secondsByDay[dayKey(testNow)] ?? 0, secBefore);
      await teardown(t);
    });

    testWidgets('topic: टॉपिक-रिकॉर्ड + लड़ी-बोनस (बोनस खाता) एक बार; ca_quiz (track false) डायरी/महारत में नहीं', (t) async {
      phone(t);
      final st = await seeded(t);
      final qs = await _qs(t, st, 6);
      final bonusBefore = st.coins.byReason[CoinLedger.bonusReason] ?? 0;
      game.replay = 1;
      // सब सही: 6 लगातार → लड़ी-पड़ाव 3 (+5) और 5 (+10)
      GamePractice.opener = (c, {required config, required request, openExamRunner}) async {
        for (final q in request.questions) {
          final it = q.toDrillItem(config.lang)!;
          config.hooks.onQuestionResult?.call(DrillQuestionResult(itemId: it.id, ref: it.ref, correct: true, chosenIndex: it.correctIndex, ms: 3000, allottedMs: 72000));
        }
        return const PracticeOutcome(results: [], rounds: 1, bestScore: 0, seconds: 40);
      };
      await t.pumpWidget(_launcher(st, TestSpec(kind: 'topic', exam: 'sipahi', title: 'x', questions: qs, ref: 'history-1-1')));
      await _go(t);
      expect(st.progress.quizBest['sipahi|history-1-1'], 100);
      expect((st.coins.byReason[CoinLedger.bonusReason] ?? 0) - bonusBefore, CoinRules.comboBonus(3) + CoinRules.comboBonus(5));
      // करंट-अफ़ेयर्स (पैक के बाहर): कोई महारत/डायरी नहीं, कोई लड़ी-बोनस नहीं
      final before = {for (final q in qs) q.id: st.progress.qa[q.id]?.n ?? 0};
      final bonus2 = st.coins.byReason[CoinLedger.bonusReason] ?? 0;
      await t.pumpWidget(_launcher(st, TestSpec(kind: 'ca_quiz', exam: 'sipahi', title: 'PRAHAR', questions: qs, track: false)));
      await _go(t);
      for (final q in qs) {
        expect(st.progress.qa[q.id]?.n ?? 0, before[q.id]);
      }
      expect(st.coins.byReason[CoinLedger.bonusReason] ?? 0, bonus2);
      expect(st.progress.tests.first.kind, 'ca_quiz');
      await teardown(t);
    });

    testWidgets('खेल छोड़ा बिना उत्तर = कोई रिकॉर्ड/सिक्का नहीं', (t) async {
      phone(t);
      final st = await seeded(t);
      final qs = await _qs(t, st, 4);
      GamePractice.opener = (c, {required config, required request, openExamRunner}) async => null;
      final n = st.progress.tests.length;
      final coins = st.coins.earned;
      await t.pumpWidget(_launcher(st, TestSpec(kind: 'weak', exam: 'sipahi', title: 'x', questions: qs)));
      await _go(t);
      expect(st.progress.tests.length, n);
      expect(st.coins.earned, coins);
      await teardown(t);
    });
  });

  group('exam pace (info.json) × प्रश्न-प्रकार गुणक', () {
    testWidgets('निदेशक की तालिका: sipahi 72 · daroga 72 · ntpc 54 · sscgd 45 · agniveer 72', (t) async {
      final st = await seeded(t);
      await t.runAsync(() async {
        for (final e in allExams) {
          await st.repo.info(e);
        }
      });
      const table = {'sipahi': 72.0, 'daroga': 72.0, 'ntpc': 54.0, 'sscgd': 45.0, 'agniveer': 72.0};
      const mult = {'simple': 1.0, 'negative': 1.0, 'numeric': 1.25, 'statement': 1.5, 'assertion': 1.5, 'sequence': 1.5, 'match': 1.75};
      for (final e in table.entries) {
        final p = examPaceFor(st, e.key)!;
        expect(p.secondsPerQuestion, closeTo(e.value, 1e-9), reason: e.key);
        expect(p.examId, e.key);
        for (final m in mult.entries) {
          expect(DrillTiming.examSeconds(p, qtype: m.key), closeTo(e.value * m.value, 1e-9), reason: '${e.key} × ${m.key}');
          expect(DrillTiming.examSeconds(p, qtype: m.key, speed: SpeedLevel.fast), closeTo(e.value * m.value * .75, 1e-9));
          expect(DrillTiming.examSeconds(p, qtype: m.key, speed: SpeedLevel.topper), closeTo(e.value * m.value * .5, 1e-9));
        }
      }
      // दरोगा में सुमेलन ≈ 2 मि 6 से
      expect(DrillTiming.format(DrillTiming.examSeconds(examPaceFor(st, 'daroga')!, qtype: 'match'), 'hi'), '2 मि 6 से');
      // hooks: चुनी परीक्षा की गति; खेल-अभ्यास में उस सेट की परीक्षा की
      st.currentExam = 'ntpc';
      expect(arcadeHooks(st).examPace!.secondsPerQuestion, 54);
      expect(examPaceFor(st, 'nope'), isNull);
    });
  });

  group('TTS hook + mute switch', () {
    testWidgets('speak → ऐप का Speaker (en-IN → en, hi-IN → hi); आवाज़ बंद = चुप', (t) async {
      final st = await seeded(t);
      final fake = FakeSpeaker();
      Speaker.instance = fake;
      final h = arcadeHooks(st);
      await h.speak!('She goes to school.', 'en-IN');
      await h.speak!('वह स्कूल जाती है।', 'hi-IN');
      expect(fake.said, [('She goes to school.', 'en'), ('वह स्कूल जाती है।', 'hi')]);
      st.setSound(false);
      await arcadeHooks(st).speak!('muted', 'en-IN');
      expect(fake.said.length, 2);
    });

    testWidgets('Settings की आवाज़/कंपन: ऐप-cues और आर्केड (config + hub) दोनों पर', (t) async {
      phone(t);
      final st = await seeded(t);
      final played = <Cue>[];
      final fb = CueFeedback(soundOn: () => st.soundOn, hapticOn: () => st.hapticOn, player: _RecPlayer(played));
      final loud = _LoudSound();
      late BuildContext ctx;
      await t.pumpWidget(app(st, Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      })));
      fb.combo();
      expect(played, [Cue.combo]);
      expect(arcadeConfig(ctx, st, sound: loud).sound, same(loud));
      expect(arcadeConfig(ctx, st).haptics, isTrue);
      st.setSound(false);
      st.setHaptic(false);
      fb.levelUp();
      expect(played, [Cue.combo], reason: 'mute = ऐप की आवाज़ बंद');
      final cfg = arcadeConfig(ctx, st, sound: loud);
      expect(cfg.sound, isA<SilentArcadeSound>(), reason: 'mute = खेल भी चुप');
      expect(cfg.haptics, isFalse);
      await t.pumpWidget(app(st, ArcadeScreen(sound: loud)));
      await settle(t);
      final home = t.widget<ArcadeHome>(find.byType(ArcadeHome));
      expect(home.sound, isA<SilentArcadeSound>());
      expect(home.haptics, isFalse);
      expect(home.hooks.speak, isNotNull);
      await teardown(t);
    });

    test('ऐप के combo/लेवल-अप/सिक्के की आवाज़ = package की synthesized SFX', () {
      // v0.3.4 (निदेशक): सही = achievement-धुन, ग़लत = "अफ़सोस", combo = बड़ी धुन, जीत/लेवल-अप = fanfare
      expect(CueSynth.sfxFor(Cue.combo), Sfx.jingleBig);
      expect(CueSynth.sfxFor(Cue.levelUp), Sfx.fanfare);
      expect(CueSynth.sfxFor(Cue.coin), Sfx.correct);
      expect(CueSynth.sfxFor(Cue.correct), Sfx.jingle0);
      expect(CueSynth.sfxFor(Cue.wrong), Sfx.afsos);
      for (final c in Cue.values) {
        expect(CueSynth.wav(c), SfxSynth.wav(CueSynth.sfxFor(c)));
      }
    });
  });

  group('arcade hooks: power-ups, decks, mistakes, mastery', () {
    testWidgets('power-ups सिर्फ़ दुकान के (पढ़ाई-सिक्कों से ख़रीदे); इस्तेमाल पर एक घटे', (t) async {
      final st = await seeded(t);
      expect(arcadeHooks(st).powerUps, isEmpty);
      st.coins.powerUps['pu_fifty_fifty'] = 2;
      st.coins.powerUps['pu_time_freeze'] = 1;
      final h = arcadeHooks(st);
      expect(h.powerUps, {PowerUp.fiftyFifty: 2, PowerUp.timeFreeze: 1});
      expect(await h.onUsePowerUp!(PowerUp.timeFreeze), isTrue);
      expect(st.coins.powerUps['pu_time_freeze'], 0);
      expect(await h.onUsePowerUp!(PowerUp.comboShield), isFalse);
    });

    testWidgets('फ़ास्ट-फ़ायर डेक: Essential Kit (CardDeckSource) + वन-लाइनर (ClozeSource); QuestionBody builder', (t) async {
      final st = await seeded(t);
      await t.runAsync(() async {
        await st.repo.essentials('sipahi');
        await warmOneLinerDecks(st);
      });
      final h = arcadeHooks(st);
      expect(h.drillSources.whereType<CardDeckSource>(), isNotEmpty);
      expect(h.drillSources.whereType<ClozeSource>(), isNotEmpty);
      expect(h.drillSources.every((d) => d.id.startsWith('ess:') || d.id.startsWith('ol:') || d.id == 'review'), isTrue);
      final qs = await _qs(t, st, 1);
      final w = h.questionBuilder!(t.binding.rootElement!, practiceQuestion(qs.first).toDrillItem('hi')!, 'hi');
      expect(w.runtimeType.toString(), 'QuestionBody');
    });

    test('वन-लाइनर → भरो-रिक्त: उत्तर छोटा, ★ और कोष्ठक हटे, एक अध्याय में मिलते-जुलते उत्तर नहीं', () {
      OneLiner ol(String id, String x) => OneLiner(id, 'physics', 'physics-1', 'physics-1-1', x, null, 3);
      final lines = [
        ol('1', 'बल का SI मात्रक क्या है? → न्यूटन ★ 2025'),
        ol('2', 'भार का SI मात्रक क्या है? → न्यूटन (भार एक बल है) ★ 2020'),
        ol('3', 'दाब का SI मात्रक? → पास्कल'),
        ol('4', 'ऊर्जा का SI मात्रक? → जूल'),
        ol('5', 'शक्ति का SI मात्रक? → वाट'),
        ol('6', 'आवृत्ति का SI मात्रक? → हर्ट्ज़'),
        ol('7', 'आवेश का SI मात्रक? → कूलॉम'),
        ol('8', 'धारा का SI मात्रक? → ऐम्पियर'),
        ol('9', 'ताप का SI मात्रक? → केल्विन'),
        ol('10', 'बहुत लंबा उत्तर? → यह उत्तर चार शब्दों से कहीं ज़्यादा लंबा है'),
      ];
      final d = oneLinerDecks(lines, lang: 'hi', title: (c) => c).single;
      expect(d.lines.map((l) => l.answer), ['न्यूटन', 'पास्कल', 'जूल', 'वाट', 'हर्ट्ज़', 'कूलॉम', 'ऐम्पियर', 'केल्विन']);
      expect(d.lines.first.text, 'बल का SI मात्रक क्या है? → न्यूटन');
    });

    testWidgets('खेल की ग़लती → 1/3/7-दिन दोहराई; सही (due पर) → अगला क़दम; महारत = पक्का', (t) async {
      final st = await seeded(t);
      final h = arcadeHooks(st);
      const m = ArcadeMistake(gameId: ArcadeGames.wordRain, itemId: 'wr:en.pres.03', prompt: 'She ____ to school.', answer: 'goes', subject: 'english', options: ['go', 'goes', 'going', 'gone']);
      h.onMistake!(m);
      final r = st.arcade.reviews['wr:en.pres.03']!;
      expect(r.due, dayKey(testNow.add(const Duration(days: 1))));
      h.onQuestionResult!(const DrillQuestionResult(itemId: 'wr:en.pres.03', correct: true, ms: 900, allottedMs: 8000));
      expect(r.step, 0, reason: 'आज का सही (redemption) गिना नहीं — दोहराई कल');
      r.due = dayKey(testNow);
      st.arcade.answered('wr:en.pres.03', true);
      expect((r.step, r.due), (1, dayKey(testNow.add(const Duration(days: 3)))));
      expect(st.arcade.dueReviews(), isEmpty);
      r.due = dayKey(testNow);
      expect(st.arcade.dueReviews().single.toItem()!.answer, 'goes');
      h.onMastered!(const ArcadeMastered(gameId: ArcadeGames.wordRain, itemId: 'wr:en.pres.03', prompt: '', answer: 'goes', subject: 'english'));
      expect(st.arcade.reviews, isEmpty);
      expect(st.arcade.mastered, contains('wr:en.pres.03'));
    });

    testWidgets('नए पढ़ाई-खेल: पढ़ाई-समय (एक बार) + "सीखने वाला खेल" मिशन-काम', (t) async {
      final st = await seeded(t);
      st.progress.doneByDay.remove(dayKey(testNow));
      late BuildContext ctx;
      await t.pumpWidget(app(st, Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      })));
      final cfg = arcadeConfig(ctx, st);
      final sec = st.tracker.secondsByDay[dayKey(testNow)] ?? 0;
      cfg.onResult(ArcadeGames.wordRain,
          const ArcadeResult(gameId: ArcadeGames.wordRain, score: 900, correct: 9, wrong: 3, durationSeconds: 240, isBest: false, countsAsStudy: true));
      expect(st.tracker.secondsByDay[dayKey(testNow)], sec + 240);
      expect(st.progress.doneToday('arcade'), isTrue);
      expect(ArcadeHostRules.missionCredit(ArcadeGames.mathRain,
          const ArcadeResult(gameId: ArcadeGames.mathRain, score: 0, correct: 2, wrong: 1, durationSeconds: 60, isBest: false, countsAsStudy: true)), isFalse);
      for (final g in ArcadeHostRules.studyGames) {
        expect(arcadeGame(g).alwaysOpen, isTrue);
        expect(arcadeGame(g).isLearning, isTrue);
      }
      await teardown(t);
    });
  });

  group('Q&A photo picker (कोई storage/camera अनुमति नहीं)', () {
    test('फ़ोटो चुनने से पहले Android Photo Picker चालू (Android 13+; पुराने पर documents UI)', () {
      final android = ImagePickerAndroid();
      ImagePickerPlatform.instance = android;
      expect(android.useAndroidPhotoPicker, isFalse); // plugin का default: GET_CONTENT (Android 16 से नीचे)
      usePhotoPicker();
      expect(android.useAndroidPhotoPicker, isTrue);
    });
    test('manifest: storage/media अनुमतियाँ tools:node="remove"; v0.3.3 — CAMERA/माइक सिर्फ़ खेल-रिकॉर्डिंग के लिए, storage सिर्फ़ Android 9 तक', () {
      final m = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      for (final p in ['READ_EXTERNAL_STORAGE', 'READ_MEDIA_IMAGES', 'READ_MEDIA_VIDEO', 'READ_MEDIA_VISUAL_USER_SELECTED']) {
        expect(RegExp('android.permission.$p" tools:node="remove"').hasMatch(m), isTrue, reason: p);
      }
      // v0.3.3 (निदेशक): खेल-रिकॉर्डिंग — चेहरे का गोला + आवाज़; गैलरी में रखना Android 9 या पुराने पर ही storage से
      expect(m.contains('android.permission.CAMERA" />'), isTrue);
      expect(m.contains('android.permission.RECORD_AUDIO" />'), isTrue);
      expect(m.contains('android.permission.FOREGROUND_SERVICE_MEDIA_PROJECTION" />'), isTrue);
      expect(m.contains('WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="28"'), isTrue);
      expect(m.contains('android:foregroundServiceType="mediaProjection"'), isTrue);
      expect(m.contains('AD_ID" tools:node="remove"'), isTrue);
      expect(m.contains('android.hardware.camera" android:required="false"'), isTrue);
      // FCM: token सिर्फ़ login के बाद; कोई analytics/delivery-metrics नहीं
      expect(m.contains('firebase_messaging_auto_init_enabled" android:value="false"'), isTrue);
      expect(m.contains('delivery_metrics_exported_to_big_query_enabled" android:value="false"'), isTrue);
    });
  });

  group('version, header, leaderboard', () {
    test('About/Settings का संस्करण pubspec से (एक ही स्रोत)', () {
      final m = RegExp(r'^version:\s*(\S+)\+(\d+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!;
      expect(appVersion, m.group(1));
      expect(appBuild, int.parse(m.group(2)!));
      expect((appVersion, appBuild), ('0.5.2', 21));
      for (final f in ['lib/screens/about.dart', 'lib/screens/settings.dart']) {
        final src = File(f).readAsStringSync();
        expect(src.contains('appVersionLabel'), isTrue, reason: f);
        expect(RegExp(r"v0\.\d+\.\d+").hasMatch(src), isFalse, reason: '$f में हाथ से लिखा संस्करण नहीं');
      }
    });

    for (final w in [360.0, 320.0]) {
      testWidgets('English Home header: पूरा नाम पढ़ा जाए (${w.toInt()} dp)', (t) async {
        phone(t, w: w);
        final st = await seeded(t, lang: 'en');
        st.coins.earn('study5', 123456, popup: false); // बड़ा बटुआ भी नाम न दबाए
        await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
        await settle(t);
        final name = find.descendant(of: find.byKey(const ValueKey('home_name')), matching: find.byType(RichText));
        final p = t.renderObject<RenderParagraph>(name.first);
        expect(p.didExceedMaxLines, isFalse);
        expect(p.text.toPlainText(), 'Aarav Kumar');
        expect(t.takeException(), isNull);
        await teardown(t);
      });
    }

    testWidgets('लीडरबोर्ड: अपनी पंक्ति सूची में दिखे तो नीचे की पट्टी में दोबारा नहीं; पट्टी जितना निचला padding', (t) async {
      phone(t);
      late MemoryDocStore db;
      final st = await seeded(t, cloud: (clock) {
        db = MemoryDocStore(now: clock.now);
        return CloudService(store: db, auth: MemoryAuth(nextUid: 'u_me', nextEmail: 'a@b.c'));
      });
      await t.runAsync(() async {
        await st.cloud.signIn();
        await st.cloud.createAccount('aarav_kne', district: 'किशनगंज');
        final week = weekKeyIST(st.now);
        for (var i = 0; i < 13; i++) {
          db.docs['boards/sipahi_$week/entries/x$i'] = {'username': 'user_$i', 'level': 3, 'coins': 2400 - i * 100, 'studyMin': 300, 'at': st.now};
        }
        db.docs['boards/sipahi_$week/entries/u_me'] = {'username': 'aarav_kne', 'level': 3, 'coins': 1100, 'studyMin': 420, 'at': st.now};
      });
      await t.pumpWidget(app(st, const LeaderboardScreen()));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await settle(t);
      Finder meTiles() => find.descendant(of: find.byKey(const ValueKey('lb_me')), matching: find.byType(BoardRowTile));
      expect(meTiles(), findsOneWidget, reason: 'ऊपर: अपनी पंक्ति स्क्रीन पर नहीं — पट्टी में पूरी');
      await t.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await settle(t);
      expect(meTiles(), findsNothing, reason: 'नीचे: सूची में दिख रही — पट्टी में सिर्फ़ अंतर की पंक्ति');
      final fair = t.getRect(find.byKey(const ValueKey('lb_fair')));
      final bar = t.getRect(find.byKey(const ValueKey('lb_me')));
      expect(fair.bottom, lessThanOrEqualTo(bar.top), reason: 'नीचे की पंक्ति पट्टी के पीछे न छिपे');
      await teardown(t);
    });
  });

  // ================================================================== goldens
  for (final lang in ['hi', 'en']) {
    testWidgets('$lang golden: पढ़ाई का MCQ टैब → "10 प्रश्न से परखें" → खेल का शुरुआती पेज', (t) async {
      phone(t);
      GamePractice.opener = ArcadePractice.open; // असली खेल
      final st = await seeded(t, lang: lang);
      await t.runAsync(() async {
        await st.repo.essentials('sipahi');
        final m = await st.repo.manifest('sipahi');
        await st.repo.topicQuestions('sipahi', m.topicById['history-1-1']!);
      });
      st.studyFinder['sipahi'] = FinderSel(sub: 'history', chapter: 'history-1', topic: 'history-1-1', kind: 'mcq').toJson();
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await settle(t);
      t.state<HomeShellState>(find.byType(HomeShell)).setTab(1);
      await settle(t);
      // v0.3.7: क़दम-1 डिब्बे का "MCQ से परखें" → शीट (कठिनाई + कितने प्रश्न, पहले से 10) → खेल का शुरू-पन्ना
      final mcq = find.descendant(of: find.byType(StudyTab), matching: find.byKey(const ValueKey('study_go_mcq')));
      await t.ensureVisible(mcq);
      await settle(t);
      // v0.3.8: सीधे एक ही "MCQ टेस्ट" खिड़की (बीच में शीट/रोकने वाली "तैयार हो रहा है" खिड़की नहीं)
      await t.tap(mcq);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await settle(t);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await settle(t);
      expect(find.byType(PracticeStartPage), findsOneWidget);
      expect(find.byType(TestScreen), findsNothing);
      // v0.3.8: रफ़्तार/परीक्षा-गति के विकल्प नहीं — हर प्रश्न 30 s
      expect(find.textContaining('72 सेकंड'), findsNothing);
      expect(find.byKey(const ValueKey('mcq_title')), findsOneWidget);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/v31/${lang}_21_mcq_tab_game_start.png'));
      expect(st.tracker.inZone, isTrue, reason: 'खेल खुला = पढ़ाई (StudyZone जैसा)');
      Navigator.of(t.element(find.byType(PracticeStartPage))).pop();
      await settle(t);
      expect(st.tracker.inZone, isFalse);
      expect(find.byType(StudyTab), findsOneWidget, reason: 'खेल से लौटकर वहीं');
      await teardown(t);
    });

    for (final (name, pick) in [('22_question_rain', 'rain'), ('22_static_arena', 'statement')]) {
      testWidgets('$lang golden: $name (ऐप का प्रश्न + ऐप के hooks/QuestionBody)', (t) async {
        phone(t);
        t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(); // बारिश दिखे
        final st = await seeded(t, lang: lang);
        late Question q;
        await t.runAsync(() async {
          final m = await st.repo.manifest('sipahi');
          final all = [for (final tp in m.topicById.values.take(60)) ...await st.repo.topicQuestions('sipahi', tp)];
          q = pick == 'rain'
              ? all.firstWhere((x) => x.qt == 'simple' && x.qEn != null && x.options('hi').every((o) => o.length <= 14) && x.text('hi').length < 90)
              : all.firstWhere((x) => x.qt == 'statement' && x.qEn != null && x.text('hi').length < 260);
        });
        late BuildContext ctx;
        await t.pumpWidget(app(st, Builder(builder: (c) {
          ctx = c;
          return const SizedBox();
        })));
        final cfg = arcadeConfig(ctx, st, sound: const SilentArcadeSound());
        final env = ArcadeLauncher.makeEnv(ArcadeGames.fastFire, cfg);
        final item = practiceQuestion(q).toDrillItem(lang)!;
        expect(item.kind, DrillKind.exam);
        await t.pumpWidget(app(
            st,
            DrillPlayPage(
              env: env,
              source: ListDrillSource(id: 'pr.t', titleHi: 'इतिहास', subject: 'history', list: [item]),
              config: DrillPlayConfig(recordKey: 'pr.t', title: lang == 'en' ? 'History · topic practice' : 'इतिहास · टॉपिक अभ्यास', timer: DrillTimerMode.exam),
              debug: DrillDebug(item: item, t: pick == 'rain' ? .35 : .5),
            )));
        await settle(t);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/v31/${lang}_$name.png'));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        env.dispose();
        await t.pump(const Duration(seconds: 2));
      });
    }

    testWidgets('$lang golden: OP आर्केड hub (नए खेल दिखें)', (t) async {
      phone(t);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, const ArcadeScreen(sound: SilentArcadeSound())));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await settle(t);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/v31/${lang}_23_arcade_hub.png'));
      // ऊपर की पट्टी में तीनों नए खेल; hub की सूची में भी (पढ़ाई में गिने, हमेशा खुले)
      for (final g in ArcadeHostRules.studyGames) {
        expect(find.byKey(ValueKey('arc_strip_$g')), findsOneWidget);
      }
      final s = ArcadeStrings(lang);
      final sc = find.descendant(of: find.byType(ArcadeHome), matching: find.byType(Scrollable)).first;
      await t.scrollUntilVisible(find.descendant(of: find.byType(ArcadeHome), matching: find.text(s.t('g.${ArcadeGames.fastFire}'))), 300, scrollable: sc);
      await settle(t);
      await settle(t);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/v31/${lang}_23_arcade_hub_2.png'));
      await teardown(t);
    });
  }
}

class _RecPlayer implements CuePlayer {
  _RecPlayer(this.out);
  final List<Cue> out;
  @override
  Future<void> play(Cue c) async => out.add(c);
}

class _LoudSound implements ArcadeSound {
  @override
  Future<void> play(Sfx s) async {}
  @override
  Future<void> dispose() async {}
}

