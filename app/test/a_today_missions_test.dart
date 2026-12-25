// खंड A (निदेशक की फ़ोन-जाँच, Play v0.5.3, 20 दिसं): "आज" के हर मिशन के पूरा होने पर ✔ हरा + progress बढ़े।
// निदेशक: "50 वन-लाइनर दोहराए, पुष्टि भी आई, पर आज पर ✔ नहीं आया"।
//
// जड़-कारण (वन-लाइनर): OneLinerPager.next() पन्ना "असली पढ़ाई" (हर पंक्ति ≥ 2.5 s) न लगे तो गिनती 0 भेजता था —
// यानी मिशन की गिनती भी सिक्कों वाले कड़े नियम से बँधी थी — पर आख़िर में पुष्टि हमेशा "50 वन-लाइनर दोहराए" दिखती थी,
// और जल्दी पलटे पन्ने पर toast सिर्फ़ "सिक्के तभी मिलते हैं…" कहता था। अब: मिशन-गिनती का अपना हल्का नियम
// (CoinRules.olCountSecPerLine), सिक्के पुराने नियम से; पुष्टि में सच्ची गिनती; न गिने पन्ने पर साफ़ बात।
//
// हर टेस्ट असली रास्ते से: आज पन्ना → मिशन-पट्टी छूना → असली स्क्रीन (वन-लाइनर पन्ना, नोट्स, करंट अफ़ेयर्स, MCQ खेल का
// GamePractice, परीक्षा-runner, आर्केड मिशन-सत्र, सेल्फ़ स्टडी घड़ी…) → लौटकर आज पन्ने पर ✔ (हरा ✓ बटन), "N/8" और
// प्रगति-पट्टी बढ़ी। जहाँ package का खेल-UI है (MCQ-बारिश, आर्केड, PET) वहाँ केवल खेल का अपना हिस्सा नक़ली: उत्तर वही
// hook (config.hooks.onQuestionResult / env.checkMission + पीछे जाना / PhysicalHome.onPetTestSaved) से जाते हैं जो असली खेल बुलाता है।
//
// golden (पहले/बाद): flutter test --update-goldens test/a_today_missions_test.dart → test/goldens/a_today/
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/engine/qfilter.dart' show StudentLevel;
import 'package:oprep/engine/schedule.dart';
import 'package:oprep/screens/current_affairs.dart';
import 'package:oprep/screens/essentials.dart';
import 'package:oprep/screens/game_practice.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/common.dart' show navigatorKey;
import 'package:oprep/widgets/today/today_tasks.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:oprep_physical/oprep_physical.dart';

import 'screens_test.dart' show seeded, app, settle, teardown, testNow;
import 'support/test_fonts.dart';

/// testNow (2 दिसं) बुधवार; इसी हफ़्ते का रविवार (मॉक-खिड़की) और सोमवार (PET)
final sunday = DateTime(2026, 12, 6, 10);
final monday = DateTime(2026, 12, 7, 10);

void _phone(WidgetTester t, {double w = 360, double h = 1600}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

/// नया दिन: आज के मिशन-रिकॉर्ड साफ़ (seeded में आज 25 वन-लाइनर और MCQ ✓ पहले से हैं)
Future<AppState> _fresh(WidgetTester t, {DateTime? now, String lang = 'hi', String exam = 'sipahi'}) async {
  final st = await seeded(t, lang: lang);
  st.currentExam = exam;
  if (now != null) st.clock.set(now);
  final d = dayKey(st.now);
  st.progress.doneByDay.remove(d);
  st.progress.olByDay.remove(d);
  st.progress.readByDay.remove(d);
  st.profile.createdAt = dayKey(st.now); // कोई छूटा रविवार नहीं — आठवीं पट्टी इसी हफ़्ते का मॉक
  return st;
}

Future<void> _home(WidgetTester t, AppState st) async {
  await t.pumpWidget(app(st, const HomeShell()));
  await settle(t);
}

/// असली फ़ाइलें पढ़ने/future पूरे होने तक
Future<void> _until(WidgetTester t, Finder f, {int tries = 40}) async {
  for (var i = 0; i < tries; i++) {
    if (f.evaluate().isNotEmpty) return;
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 100));
  }
  expect(f, findsWidgets, reason: 'नहीं खुला: $f');
}

Future<void> _tapStrip(WidgetTester t, String id) async {
  final f = find.byKey(ValueKey('mission_bar_$id'));
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pump();
}

/// आज पन्ने पर लौटें (पीछे-बटन जैसा, हर खुला पन्ना/डायलॉग बंद)
Future<void> _backHome(WidgetTester t) async {
  navigatorKey.currentState!.popUntil((r) => r.isFirst);
  await settle(t);
  HomeShellState.current?.setTab(0);
  await settle(t);
}

AajMissionStrip _strip(WidgetTester t, String id) => t.widget<AajMissionStrip>(find.byKey(ValueKey('mission_bar_$id')));

/// आज पन्ने पर: पट्टी पूरी (हरा ✓ बटन), और ऊपर की गिनती/प्रगति-पट्टी
bool _ticked(WidgetTester t, String id) =>
    _strip(t, id).task.done &&
    find.descendant(of: find.byKey(ValueKey('mission_bar_$id')), matching: find.byIcon(Icons.check_rounded)).evaluate().isNotEmpty;

int _count(WidgetTester t) => int.parse(t.widget<Text>(find.byKey(const ValueKey('home_mission_count'))).data!.split('/').first);
double _bar(WidgetTester t) => t.widget<SlantHud>(find.byKey(const ValueKey('home_mission_bar'))).value;

/// एक मिशन: पहले ✔ नहीं → [run] (असली रास्ता) → लौटकर ✔, गिनती +1, पट्टी बढ़ी
Future<void> _mission(WidgetTester t, AppState st, String id, Future<void> Function() run) async {
  expect(_ticked(t, id), isFalse, reason: '$id: शुरू में ✔ नहीं');
  final c0 = _count(t), b0 = _bar(t);
  await run();
  await _backHome(t);
  expect(_ticked(t, id), isTrue, reason: '$id: पूरा करने के बाद आज पन्ने पर ✔ हरा');
  expect(_count(t), c0 + 1, reason: '$id: "आज के मिशन N/8" बढ़ा');
  expect(_bar(t), greaterThan(b0), reason: '$id: प्रगति-पट्टी बढ़ी');
}

// ------------------------------------------------------------------ हर मिशन का असली रास्ता

/// 1. नोट्स: पट्टी → अगले न-पढ़े टॉपिक के नोट्स → आख़िरी पन्ना + पढ़ने का समय → फिर दूसरा टॉपिक
Future<void> doNotes(WidgetTester t, AppState st) async {
  for (var k = 0; k < 2; k++) {
    await _tapStrip(t, 'notes');
    await _until(t, find.byType(NotesScreen));
    final s = t.state<NotesScreenState>(find.byType(NotesScreen));
    await _until(t, find.byWidgetPredicate((_) => s.words > 0), tries: 60);
    s.activeSec = 100000; // पढ़ने का समय (StudyTracker की जगह)
    s.onPage(1, 2); // आख़िरी पन्ने तक
    await settle(t);
    await _backHome(t);
  }
}

/// 2. वन-लाइनर: पट्टी → आज के 50 → "अगले" ×5 → पुष्टि; [secPerPage] = हर पन्ने पर बिताया समय
Future<void> doOneLiners(WidgetTester t, AppState st, {Duration secPerPage = const Duration(seconds: 12)}) async {
  await _tapStrip(t, 'ol');
  await _until(t, find.byType(OneLinerPager));
  final pager = t.state<OneLinerPagerState>(find.byType(OneLinerPager));
  pager.dwellOverride = () => secPerPage;
  for (var i = 0; i < 10 && find.byKey(const ValueKey('rw_next')).evaluate().isEmpty; i++) {
    await t.tap(find.byKey(const ValueKey('ol_next')));
    await settle(t);
  }
  expect(find.byKey(const ValueKey('rw_set_done')), findsOneWidget, reason: 'पुष्टि आई');
  await t.tap(find.byKey(const ValueKey('rw_next'))); // "ठीक है" → वन-लाइनर पन्ना अपने-आप बंद
  await settle(t);
}

/// 3. करंट अफ़ेयर्स: पट्टी → समाचार-कार्ड 10वें तक
Future<void> doCa(WidgetTester t, AppState st) async {
  await _tapStrip(t, 'ca');
  await _until(t, find.byType(CurrentAffairsScreen));
  await settle(t);
  final list = find.descendant(of: find.byType(TabBarView), matching: find.byType(Scrollable)).first;
  for (var i = 0; i < 12; i++) {
    await t.drag(list, const Offset(0, -600));
    await settle(t);
  }
}

/// MCQ खेल (package की बारिश) की जगह: हर प्रश्न का उत्तर उसी hook से जो असली खेल बुलाता है
Future<PracticeOutcome?> _playAll(BuildContext c, {required ArcadeConfig config, required PracticeRequest request, Future<void> Function()? openExamRunner}) async {
  final n = request.initialCount ?? request.questions.length;
  final results = <DrillQuestionResult>[];
  for (final q in request.questions.take(n)) {
    final r = DrillQuestionResult(itemId: q.id, correct: true, ms: 4000, allottedMs: 30000, chosenIndex: q.answer);
    config.hooks.onQuestionResult?.call(r);
    results.add(r);
  }
  return PracticeOutcome(results: results, rounds: 1, bestScore: n, seconds: n * 4);
}

/// 4. MCQ 20: पट्टी → startTest → GamePractice (खेल) → 20 उत्तर → recordRun
Future<void> doQuiz(WidgetTester t, AppState st) async {
  GamePractice.opener = _playAll;
  addTearDown(() => GamePractice.opener = ArcadePractice.open);
  GamePractice.last = null;
  await _tapStrip(t, 'quiz');
  await _until(t, find.byWidgetPredicate((_) => GamePractice.last?.recordCount == 1), tries: 80);
  expect(GamePractice.last!.first.length, 20);
}

/// 5. सीखने वाला खेल: पट्टी → आर्केड मिशन-सत्र → मिशन-नियम पूरा (लेवल-टेस्ट) → पीछे (खेल नतीजा भेजता है)
Future<void> doArcade(WidgetTester t, AppState st) async {
  await _tapStrip(t, 'arcade');
  // package का GameShell (export नहीं) — उसी का env: लेवल-टेस्ट पूरा = मिशन-नियम पूरा
  final shell = find.byWidgetPredicate((w) => w.runtimeType.toString() == 'GameShell');
  await _until(t, shell);
  final dynamic env = (t.widget(shell) as dynamic).env;
  env.checkMission(testFinished: true);
  await t.pump();
  await navigatorKey.currentState!.maybePop();
  await settle(t);
}

/// परीक्षा-runner (पूरा पेपर / मॉक): कुछ उत्तर देकर "जमा करें"
Future<void> _examRun(WidgetTester t) async {
  await _until(t, find.byType(TestScreen), tries: 80);
  final s = t.state<TestScreenState>(find.byType(TestScreen));
  for (var i = 0; i < 10; i++) {
    s.goTo(i);
    s.select(0);
  }
  s.submit();
  await settle(t);
  await _until(t, find.byType(ResultScreen));
}

/// 6. पूरा पेपर: पट्टी → परीक्षा-runner → जमा
Future<void> doPaper(WidgetTester t, AppState st) async {
  await _tapStrip(t, 'paper');
  await _examRun(t);
}

/// 7. सेल्फ़ स्टडी: पट्टी → सेल्फ़ स्टडी टैब → घड़ी शुरू → लक्ष्य जितना समय → घड़ी का अगला सेकंड
Future<void> doRoom(WidgetTester t, AppState st) async {
  await _tapStrip(t, 'room');
  await settle(t);
  await _until(t, find.byKey(const ValueKey('room_start')));
  await t.ensureVisible(find.byKey(const ValueKey('room_start')));
  await t.tap(find.byKey(const ValueKey('room_start')));
  await settle(t);
  expect(st.room.active, isTrue);
  st.clock.advance(Duration(seconds: st.room.goalSec + 5));
  await t.pump(const Duration(seconds: 1));
  await t.pump(const Duration(seconds: 1));
  await settle(t);
}

/// 8. साप्ताहिक मॉक (रविवार): पट्टी → मॉक → जमा
Future<void> doMock(WidgetTester t, AppState st) async {
  await _tapStrip(t, 'mock');
  await _examRun(t);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
  });
  setUp(() => RecordingController.instance = RecordingController(port: FakeRecorderPort()));

  testWidgets('1 नोट्स: 2 टॉपिक पढ़े → ✔', (t) async {
    _phone(t);
    final st = await _fresh(t);
    await _home(t, st);
    await _mission(t, st, 'notes', () => doNotes(t, st));
    await teardown(t);
  });

  testWidgets('2 वन-लाइनर (निदेशक का बग): 50 सामान्य गति से (12 s/10 पंक्ति) → ✔ + पुष्टि में सच्ची गिनती', (t) async {
    _phone(t);
    final st = await _fresh(t);
    await _home(t, st);
    await _mission(t, st, 'ol', () => doOneLiners(t, st));
    expect(st.progress.olToday, 50);
    await teardown(t);
  });

  testWidgets('2b वन-लाइनर बहुत तेज़ पलटे (2 s/पन्ना): ✔ नहीं, और पुष्टि झूठी "50 दोहराए" नहीं कहती', (t) async {
    _phone(t);
    final st = await _fresh(t);
    await _home(t, st);
    await _tapStrip(t, 'ol');
    await _until(t, find.byType(OneLinerPager));
    t.state<OneLinerPagerState>(find.byType(OneLinerPager)).dwellOverride = () => const Duration(seconds: 2);
    for (var i = 0; i < 10 && find.byKey(const ValueKey('rw_next')).evaluate().isEmpty; i++) {
      await t.tap(find.byKey(const ValueKey('ol_next')));
      await settle(t);
    }
    expect(find.text(st.s.f('rw_set_done_s', {'n': 50})), findsNothing, reason: 'गिने 0 थे — "50 वन-लाइनर दोहराए" झूठ होता');
    expect(find.byKey(const ValueKey('rw_ol_uncounted')), findsOneWidget, reason: 'साफ़ बताया कि कितने नहीं गिने');
    await t.tap(find.byKey(const ValueKey('rw_next')));
    await settle(t);
    await _backHome(t);
    expect(_ticked(t, 'ol'), isFalse);
    expect(_strip(t, 'ol').task.count, '0/50');
    await teardown(t);
  });

  testWidgets('3 करंट अफ़ेयर्स: 10 समाचार-कार्ड → ✔', (t) async {
    _phone(t);
    final st = await _fresh(t);
    expect(st.feeds.ca, isNotNull);
    await _home(t, st);
    await _mission(t, st, 'ca', () => doCa(t, st));
    await teardown(t);
  });

  testWidgets('4 MCQ 20: खेल में 20 उत्तर → ✔', (t) async {
    _phone(t);
    final st = await _fresh(t);
    await _home(t, st);
    await _mission(t, st, 'quiz', () => doQuiz(t, st));
    await teardown(t);
  });

  testWidgets('5 सीखने वाला खेल: आर्केड मिशन-सत्र पूरा → ✔', (t) async {
    _phone(t);
    final st = await _fresh(t);
    await _home(t, st);
    await _mission(t, st, 'arcade', () => doArcade(t, st));
    await teardown(t);
  });

  testWidgets('6 पूरा पेपर: जमा → ✔', (t) async {
    _phone(t);
    final st = await _fresh(t);
    await _home(t, st);
    await _mission(t, st, 'paper', () => doPaper(t, st));
    await teardown(t);
  });

  testWidgets('7 सेल्फ़ स्टडी: घड़ी का लक्ष्य पूरा → ✔', (t) async {
    _phone(t);
    final st = await _fresh(t);
    await _home(t, st);
    await _mission(t, st, 'room', () => doRoom(t, st));
    await teardown(t);
  });

  testWidgets('7b सेल्फ़ स्टडी: लक्ष्य-समय बीतने के बाद सीधे "समाप्त" (घड़ी का सेकंड-टिक आने से पहले) → भी ✔', (t) async {
    _phone(t);
    final st = await _fresh(t);
    await _home(t, st);
    st.room.start(25 * 60);
    st.clock.advance(const Duration(minutes: 26));
    expect(st.room.goalReached, isTrue);
    st.finishRoom(); // "समाप्त" बटन यही बुलाता है
    st.room.dismissSummary();
    await settle(t);
    expect(_ticked(t, 'room'), isTrue);
    await teardown(t);
  });

  testWidgets('8 साप्ताहिक मॉक (रविवार): जमा → ✔', (t) async {
    _phone(t);
    final st = await _fresh(t, now: sunday);
    await _home(t, st);
    await _mission(t, st, 'mock', () => doMock(t, st));
    await teardown(t);
  });

  testWidgets('8b छूटा मॉक (बुधवार) बाद में दिया → आज की आठवीं पट्टी ✔ (पहले 🔒 रवि बन जाती थी)', (t) async {
    _phone(t);
    final st = await _fresh(t);
    st.profile.createdAt = '2026-11-28'; // 29 नवं का रविवार छूटा
    await _home(t, st);
    expect(find.byKey(const ValueKey('mission_bar_missed')), findsOneWidget);
    final c0 = _count(t);
    await _tapStrip(t, 'missed');
    await settle(t);
    // छूटे मॉक की सूची → पहला
    await t.tap(find.byIcon(Icons.play_arrow_rounded).hitTestable().first);
    await t.pump();
    await _examRun(t);
    await _backHome(t);
    expect(find.byKey(const ValueKey('mission_bar_mock')), findsOneWidget);
    expect(_ticked(t, 'mock'), isTrue);
    expect(_count(t), c0 + 1);
    await teardown(t);
  });

  testWidgets('Essential (शुरुआत-स्तर): 20 कार्ड दोहराए → ✔', (t) async {
    _phone(t);
    final st = await _fresh(t);
    st.setLevel(StudentLevel.beginner);
    await t.runAsync(() => st.repo.essentials(st.exam));
    await _home(t, st);
    await _mission(t, st, 'ess', () async {
      await _tapStrip(t, 'ess');
      await _until(t, find.byType(EssentialsScreen));
      final cat = st.repo.essentialsIfLoaded(st.exam);
      for (final d in cat.decks.values) {
        if (st.ess.reviewedToday >= 20) break;
        navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => FlashcardScreen(exam: st.exam, deckId: d.id)));
        await settle(t);
        for (var k = 0; k < 20 && st.ess.reviewedToday < 20; k++) {
          if (find.byKey(const ValueKey('ess_show')).evaluate().isEmpty) break;
          await t.tap(find.byKey(const ValueKey('ess_show')));
          await settle(t);
          await t.tap(find.byKey(const ValueKey('ess_remembered')));
          await settle(t);
        }
        navigatorKey.currentState!.pop();
        await settle(t);
      }
    });
    await teardown(t);
  });

  testWidgets('PET (सोमवार): PET टेस्ट दर्ज → ✔', (t) async {
    _phone(t);
    final st = await _fresh(t, now: monday);
    await _home(t, st);
    await _mission(t, st, 'pet', () async {
      await _tapStrip(t, 'pet');
      await _until(t, find.byType(PhysicalHome));
      final home = t.widget<PhysicalHome>(find.byType(PhysicalHome));
      home.onPetTestSaved!(PetTestEntry(date: st.now, exam: home.exam, gender: home.gender, results: const PetResults(runSeconds: 360)));
      await settle(t);
    });
    await teardown(t);
  });

  testWidgets('दोबारा-लोड: ऐप फिर खुलने पर भी ✔ (फ़ोन में सहेजा)', (t) async {
    _phone(t);
    final st = await _fresh(t);
    await _home(t, st);
    await doOneLiners(t, st);
    await _backHome(t);
    expect(_ticked(t, 'ol'), isTrue);
    // ऐप पीछे गया (main.dart: lifecycle ≠ resumed → store.flush) → फिर फ़ोन की फ़ाइल से पढ़ा
    st.store.flush();
    await t.runAsync(() => st.reloadLocal());
    await settle(t);
    expect(_ticked(t, 'ol'), isTrue);
    expect(st.progress.olToday, 50);
    await teardown(t);
  });

  // ------------------------------------------------------------------ पहले/बाद golden (रविवार: आठों मिशन खुले)
  for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
    testWidgets('golden $lang${w.toInt()}: आठों मिशन असली रास्ते से — पहले 0/8, बाद 8/8', (t) async {
      _phone(t, w: w, h: 640);
      final st = await _fresh(t, now: sunday, lang: lang);
      await _home(t, st);
      Future<void> shot(String n) async {
        await t.ensureVisible(find.byKey(const ValueKey('home_mission_head')));
        await t.pump();
        await settle(t);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/a_today/$lang${w.toInt()}_$n.png'));
      }

      expect(_count(t), 0);
      await shot('before');
      for (final (id, run) in [
        ('notes', () => doNotes(t, st)),
        ('ol', () => doOneLiners(t, st)),
        ('ca', () => doCa(t, st)),
        ('quiz', () => doQuiz(t, st)),
        ('arcade', () => doArcade(t, st)),
        ('paper', () => doPaper(t, st)),
        ('room', () => doRoom(t, st)),
        ('mock', () => doMock(t, st)),
      ]) {
        await run();
        await _backHome(t);
        if (id == 'ol') await shot('after_ol'); // निदेशक वाली हालत: 50 वन-लाइनर के ठीक बाद
        expect(_ticked(t, id), isTrue, reason: id);
      }
      expect(_count(t), 8);
      expect(_bar(t), 1.0);
      await shot('after');
      await t.ensureVisible(find.byKey(const ValueKey('mission_bar_mock')));
      await settle(t);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/a_today/$lang${w.toInt()}_after_list.png'));
      await teardown(t);
    });
  }

  // वन-लाइनर की पुष्टि-खिड़की: सामान्य गति (सब गिने, "आज का मिशन: 50/50 ✔") / बहुत तेज़ (सच्ची गिनती + "न गिने")
  for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
    for (final (tag, dwell) in [('ok', const Duration(seconds: 12)), ('fast', const Duration(seconds: 2))]) {
      testWidgets('golden $lang${w.toInt()} वन-लाइनर पुष्टि ($tag)', (t) async {
        _phone(t, w: w, h: 640);
        final st = await _fresh(t, lang: lang);
        await _home(t, st);
        await _tapStrip(t, 'ol');
        await _until(t, find.byType(OneLinerPager));
        t.state<OneLinerPagerState>(find.byType(OneLinerPager)).dwellOverride = () => dwell;
        for (var i = 0; i < 10 && find.byKey(const ValueKey('rw_next')).evaluate().isEmpty; i++) {
          await t.tap(find.byKey(const ValueKey('ol_next')));
          await settle(t);
        }
        await t.pump(const Duration(seconds: 5)); // toast हटे
        await settle(t);
        expect(find.byKey(const ValueKey('rw_ol_today')), findsOneWidget);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/a_today/$lang${w.toInt()}_ol_dialog_$tag.png'));
        await t.tap(find.byKey(const ValueKey('rw_next')));
        await settle(t);
        await teardown(t);
      });
    }
  }

  test('स्थिर: testNow बुधवार', () => expect(testNow.weekday, DateTime.wednesday));
  test('स्थिर: मॉक-खिड़की रविवार', () => expect(Schedule.mockWindowOpen(sunday), isTrue));
}
