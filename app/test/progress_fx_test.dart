// My Progress (गेम-जैसा): बिल्लों के नियम, गिनतियाँ, ख़ाली अवस्थाएँ, हलचल, और goldens (hi/en × नया/बीच/आगे)।
// goldens: flutter test --update-goldens test/progress_fx_test.dart  → test/goldens/progress/
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/engine/progress.dart';
import 'package:oprep/screens/coins_hub.dart';
import 'package:oprep/screens/progress.dart';
import 'package:oprep/screens/subject.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/fx/reveal.dart';
import 'package:oprep/widgets/progress/achievements.dart';
import 'package:oprep/widgets/progress/badges.dart';
import 'package:oprep/widgets/progress/compact.dart';
import 'package:oprep/widgets/progress/stats.dart';
import 'package:oprep_physical/oprep_physical.dart' show PetTestEntry, PetExam, PetGender, PetResults;
import 'package:shared_preferences/shared_preferences.dart';

/// बुधवार 2 दिसंबर 2026, सुबह 10 बजे (screens_test जैसा)
final testNow = DateTime(2026, 12, 2, 10);
String dk(int daysAgo) => dayKey(testNow.subtract(Duration(days: daysAgo)));

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  final mukta = FontLoader('Mukta')
    ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf'));
  await mukta.load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
}

// ------------------------------------------------------------------ fixtures
enum Level { fresh, mid, adv }

Future<AppState> makeState(WidgetTester t, {String lang = 'hi', Level level = Level.mid, bool celebrated = true, CloudService Function(Clock)? cloud}) async {
  late AppState st;
  await t.runAsync(() async {
    SharedPreferences.setMockInitialValues({});
    final clock = Clock(testNow);
    st = await AppState.create(repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400), clock: clock, cloud: cloud?.call(clock));
    st.lang = lang;
    st.onboarded = true;
    st.profile = Profile()
      ..name = lang == 'hi' ? 'आरव कुमार' : 'Aarav Kumar'
      ..dob = '2005-06-15'
      ..gender = 'M'
      ..category = 'BC'
      ..domicile = 'BR'
      ..education = '12'
      ..heightCm = 168
      ..exams = ['sipahi', 'daroga']
      ..createdAt = '2026-11-28';
    st.currentExam = 'sipahi';
    final m = await st.repo.manifest('sipahi');
    if (level == Level.fresh) return;
    final p = st.progress;
    if (level == Level.mid) {
      // screens_test के seeded() जैसा मध्यम छात्र
      final t11 = m.topicById['bio-1-1']!;
      final qs = await st.repo.topicQuestions('sipahi', t11);
      for (var i = 0; i < 8; i++) {
        p.answer('sipahi', qs[i], i < 3, save: false);
      }
      final hist = await st.repo.topicQuestions('sipahi', m.topicById['history-1-1']!);
      for (var i = 0; i < 10; i++) {
        p.answer('sipahi', hist[i], i != 4, save: false);
      }
      p.markNoteRead('sipahi', t11);
      p.markOneLiners(25, exam: 'sipahi', topic: t11, highWater: 25);
      p.markNoteRead('sipahi', m.topicById['history-1-1']!);
      p.markTask('quiz');
      st.tracker.secondsByDay[dk(0)] = 5400;
      st.tracker.secondsByDay[dk(1)] = 9000;
      st.tracker.secondsByDay[dk(2)] = 14400;
      st.tracker.secondsByDay[dk(4)] = 2700;
      st.tracker.totalSeconds = 31500;
      for (var i = 0; i < 4; i++) {
        p.addTest(TestRecord(
            id: 't$i', kind: 'daily_paper', exam: 'sipahi', title: 'पेपर', ts: testNow.subtract(Duration(days: 7 * (4 - i))).millisecondsSinceEpoch,
            n: 100, correct: 52 + i * 6, wrong: 20, score: 52.0 + i * 6, max: 100, durationSec: 5400 + i * 60));
      }
      st.coins.earn('study', 1500, popup: false);
      st.coins.earn('quiz', 280, popup: false);
      st.coins.earn('quiz', 46, popup: false);
      // सिक्के दिन-वार बँटे (fixture: earn() सब "आज" में लिखता है)
      st.coins.byDay
        ..clear()
        ..addAll({dk(0): 226, dk(1): 640, dk(2): 794, dk(4): 166});
    } else {
      // आगे वाला छात्र: 30 दिन, 12 दिन की स्ट्रीक, 300+ सवाल ~84% सही, मॉक, बॉस, PET
      var total = 0;
      for (var d = 29; d >= 0; d--) {
        if (d > 12 && d.isOdd) continue;
        if (d == 12) continue;
        final sec = d == 0 ? 15600 : 3600 + (d * 1337) % 9000;
        st.tracker.secondsByDay[dk(d)] = sec;
        total += sec;
      }
      st.tracker.totalSeconds = total + 40 * 3600; // पहले के महीनों का
      var n = 0;
      for (final sub in m.subjects.take(8)) {
        for (final topic in sub.topics.take(3)) {
          if (topic.q == 0) continue;
          final qs = await st.repo.topicQuestions('sipahi', topic);
          for (var i = 0; i < qs.length && i < 16; i++) {
            p.answer('sipahi', qs[i], n % 7 != 0, save: false);
            n++;
          }
          if (topic.notes) p.markNoteRead('sipahi', topic);
          if (topic.ol > 0) p.markOneLiners(topic.ol, exam: 'sipahi', topic: topic, highWater: topic.ol);
          p.recordTopicQuiz('sipahi', topic, 85);
        }
      }
      // एक कमज़ोर टॉपिक
      for (final weakT in m.subjects.expand((x) => x.topics.skip(3)).where((x) => x.q >= 8)) {
        final wq = await st.repo.topicQuestions('sipahi', weakT);
        if (wq.length < 6 || wq.any((q) => p.qa.containsKey(q.id))) continue;
        for (var i = 0; i < 6; i++) {
          p.answer('sipahi', wq[i], i == 0, save: false);
        }
        break;
      }
      for (var i = 0; i < 7; i++) {
        p.mistakes['pk$i'] = Mistake('pk$i', 'sipahi', 'history', null, dk(20), dk(10), pakka: true);
      }
      for (var i = 0; i < 6; i++) {
        p.addTest(TestRecord(
            id: 'm$i', kind: 'weekly_mock', exam: 'sipahi', title: 'मॉक', ts: testNow.subtract(Duration(days: 7 * (6 - i))).millisecondsSinceEpoch,
            n: 100, correct: 48 + i * 5, wrong: 18, score: 48.0 + i * 5 - (i == 3 ? 8 : 0), max: 100, durationSec: 4800 - i * 120));
      }
      p.recordBoss('sipahi', m.subjects.first.chapters.first.id, 86);
      for (final d in [3, 5, 9]) {
        p.doneByDay[dk(d)] = {'mission_all', 'quiz'};
      }
      st.ess.decksDone.addAll(['d1', 'd2']);
      st.physical.pet.add(PetTestEntry(
          date: DateTime(2026, 11, 30), exam: PetExam.sipahi, gender: PetGender.male, results: const PetResults(runSeconds: 310, highJumpInches: 56, shotPutInches: 228)));
      st.coins.earn('study', 5200, popup: false);
      st.coins.earn('quiz', 340, popup: false);
      st.coins.byDay
        ..clear()
        ..addAll({dk(0): 612, for (var d = 1; d < 30; d++) dk(d): 180});
      p.dfByDay[dk(0)] = [16, 15, 14, 11, 4, 3]; // आज 34 सवाल
      // कुछ बिल्लों की असली (पहले की) तारीख़ें
      st.store.write(BadgeBook.key, {
        'd': {'first_step': dk(28), 'first_test': dk(27), 'streak_3': dk(25), 'mcq_100': dk(20), 'mock_1': dk(14), 'hours_10': dk(12)},
        'c': celebrated ? [for (final b in kBadges) b.id] : <String>[],
        'l': 3,
      });
    }
    p.commit();
    if (celebrated && level == Level.mid) {
      st.store.write(BadgeBook.key, {
        'd': {'first_test': dk(28), 'first_step': dk(4), 'goal_day': dk(2), 'streak_3': dk(0)},
        'c': [for (final b in kBadges) b.id],
        'l': st.coins.levelIndex,
      });
    }
  });
  return st;
}

Widget host(AppState st, {Widget? child}) => AppScope(
      notifier: st,
      child: Builder(builder: (context) {
        AppScope.of(context);
        return MaterialApp(
          theme: buildTheme(),
          debugShowCheckedModeBanner: false,
          navigatorKey: navigatorKey,
          home: Scaffold(body: SafeArea(bottom: false, child: child ?? const ProgressTab())),
        );
      }),
    );

void phone(WidgetTester t, {double w = 393, double h = 852, double dpr = 3, bool reduce = true}) {
  t.view.physicalSize = Size(w * dpr, h * dpr);
  t.view.devicePixelRatio = dpr;
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: reduce);
}

Future<void> frames(WidgetTester t, [int n = 6, int ms = 120]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(Duration(milliseconds: ms));
  }
}

Future<void> teardown(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 3));
}

/// पूरा पन्ना एक लंबी तस्वीर में: पहले लंबा viewport, फिर सामग्री की असली ऊँचाई पर
Future<void> fullPage(WidgetTester t, {double w = 393, bool reduce = true}) async {
  phone(t, w: w, h: 852, dpr: 2, reduce: reduce);
  await t.pump();
  await frames(t, 3);
  final pos = t.state<ScrollableState>(find.byType(Scrollable).first).position;
  // अंत तक कूदें ताकि सारे हिस्से बनें और लंबाई ठीक पता चले
  for (var i = 0; i < 8; i++) {
    pos.jumpTo(pos.maxScrollExtent);
    await t.pump();
  }
  final total = pos.maxScrollExtent + pos.viewportDimension + 10; // SafeArea/padding
  pos.jumpTo(0);
  phone(t, w: w, h: total + 4, dpr: 2, reduce: reduce);
  await t.pump();
  await frames(t);
}

String s(AppState st, String k) => st.s.t(k);

// ------------------------------------------------------------------ tests
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('बिल्लों के नियम (हर एक)', () {
    // (id, ठीक पहले वाला input, ठीक शर्त वाला input)
    final cases = <(String, AchInput, AchInput)>[
      ('first_step', const AchInput(studySec: 599), const AchInput(studySec: 600)),
      ('hours_10', const AchInput(studySec: 10 * 3600 - 1), const AchInput(studySec: 10 * 3600)),
      ('hours_50', const AchInput(studySec: 50 * 3600 - 1), const AchInput(studySec: 50 * 3600)),
      ('hours_200', const AchInput(studySec: 200 * 3600 - 1), const AchInput(studySec: 200 * 3600)),
      ('goal_day', const AchInput(bestDaySec: 4 * 3600 - 60), const AchInput(bestDaySec: 4 * 3600)),
      ('streak_3', const AchInput(bestStreak: 2), const AchInput(bestStreak: 3)),
      ('streak_7', const AchInput(bestStreak: 6), const AchInput(bestStreak: 7)),
      ('streak_30', const AchInput(bestStreak: 29), const AchInput(bestStreak: 30)),
      ('notes_10', const AchInput(notesRead: 9), const AchInput(notesRead: 10)),
      ('notes_50', const AchInput(notesRead: 49), const AchInput(notesRead: 50)),
      ('stars_30', const AchInput(stars: 29), const AchInput(stars: 30)),
      ('mcq_100', const AchInput(questions: 99), const AchInput(questions: 100)),
      ('mcq_1000', const AchInput(questions: 999), const AchInput(questions: 1000)),
      ('sharp_80', const AchInput(questions: 199, lastCorrect: 199), const AchInput(questions: 200, lastCorrect: 160)),
      ('pakka_10', const AchInput(pakka: 9), const AchInput(pakka: 10)),
      ('first_test', const AchInput(tests: 0), const AchInput(tests: 1)),
      ('mock_1', const AchInput(tests: 5, mocks: 0), const AchInput(mocks: 1)),
      ('mock_10', const AchInput(mocks: 9), const AchInput(mocks: 10)),
      ('boss', const AchInput(bossWins: 0), const AchInput(bossWins: 1)),
      ('mission_1', const AchInput(missionDays: 0), const AchInput(missionDays: 1)),
      ('ess_deck_1', const AchInput(essDecks: 0), const AchInput(essDecks: 1)),
      ('ess_deck_10', const AchInput(essDecks: 9), const AchInput(essDecks: 10)),
      ('pet_1', const AchInput(petTests: 0), const AchInput(petTests: 1)),
      ('pet_pass', const AchInput(petTests: 3, petQualified: 0), const AchInput(petTests: 1, petQualified: 1)),
    ];
    test('सूची में 24 बिल्ले, सबके नियम-test, id अलग', () {
      expect(kBadges.length, 24);
      expect({for (final c in cases) c.$1}, {for (final b in kBadges) b.id});
      expect({for (final b in kBadges) b.id}.length, kBadges.length);
    });
    for (final (id, before, at) in cases) {
      test(id, () {
        BadgeStatus of(AchInput i) => evaluateBadges(i).firstWhere((b) => b.def.id == id);
        expect(of(before).earned, isFalse, reason: 'शर्त से ठीक पहले नहीं');
        expect(of(at).earned, isTrue, reason: 'शर्त पूरी होते ही');
        expect(of(at).state, BadgeState.earned);
        expect(of(const AchInput()).state, BadgeState.locked, reason: 'नया छात्र: बंद (पर दिखता है)');
      });
    }
    test('sharp_80: 200 से कम प्रश्न = गिनती प्रश्नों की; फिर % की; 79% पर नहीं', () {
      BadgeStatus of(AchInput i) => evaluateBadges(i).firstWhere((b) => b.def.id == 'sharp_80');
      expect(of(const AchInput(questions: 120, lastCorrect: 120)).countLabel, '120/200');
      expect(of(const AchInput(questions: 120, lastCorrect: 120)).state, BadgeState.progress);
      final p79 = of(const AchInput(questions: 300, lastCorrect: 237));
      expect(p79.earned, isFalse);
      expect(p79.countLabel, '79/80');
    });
    test('अधूरा = progress, "3/7"; मिला बिल्ला गिनती घटने पर भी (तारीख़ दर्ज) बना रहता है', () {
      final b = evaluateBadges(const AchInput(bestStreak: 3, anyData: true)).firstWhere((x) => x.def.id == 'streak_7');
      expect(b.state, BadgeState.progress);
      expect(b.countLabel, '3/7');
      expect(b.fraction, closeTo(3 / 7, 1e-9));
      final sticky = evaluateBadges(const AchInput(bestStreak: 1, anyData: true), dates: {'streak_7': '2026-11-01'}).firstWhere((x) => x.def.id == 'streak_7');
      expect(sticky.earned, isTrue);
      expect(sticky.date, '2026-11-01');
      // सारा डेटा मिटा: पुरानी तारीख़ से बिल्ला नहीं
      final wiped = evaluateBadges(const AchInput(), dates: {'streak_7': '2026-11-01'}).firstWhere((x) => x.def.id == 'streak_7');
      expect(wiped.earned, isFalse);
    });
    test('longestStreak: सबसे लंबी लगातार कड़ी (महीने की सीमा पार)', () {
      expect(longestStreak({}), 0);
      expect(longestStreak({'2026-11-29', '2026-11-30', '2026-12-01', '2026-12-03'}), 3);
      expect(longestStreak({'2026-01-05', '2026-01-07'}), 1);
    });
    test('गैलरी का क्रम: मिले (नए पहले) → अधूरे (पास वाले पहले) → बंद (आसान tier पहले); nextBadge', () {
      final all = evaluateBadges(const AchInput(studySec: 700, bestStreak: 6, questions: 30, tests: 1, anyData: true),
          dates: {'first_step': '2026-11-20', 'first_test': '2026-11-25'});
      final o = galleryOrder(all);
      expect(o.take(3).map((b) => b.def.id), ['first_test', 'first_step', 'streak_3']); // बिना तारीख़ वाला मिला बिल्ला बाद में
      expect(o[3].def.id, 'streak_7'); // 6/7 सबसे पास
      final firstLocked = o.indexWhere((b) => b.state == BadgeState.locked);
      expect(o.skip(firstLocked).every((b) => b.state == BadgeState.locked), isTrue);
      expect(o[firstLocked].def.tier, BadgeTier.bronze);
      expect(nextBadge(all)!.def.id, 'streak_7');
    });
  });

  group('BadgeBook', () {
    test('तारीख़ दर्ज, जश्न एक बार, सारा डेटा मिटा तो साफ़', () async {
      SharedPreferences.setMockInitialValues({});
      final store = Store(await SharedPreferences.getInstance());
      final book = BadgeBook(store);
      var all = evaluateBadges(const AchInput(studySec: 600, anyData: true));
      expect(book.sync(all, '2026-12-01', anyData: true), ['first_step']);
      expect(book.dates['first_step'], '2026-12-01');
      book.markCelebrated(['first_step']);
      expect(book.sync(all, '2026-12-02', anyData: true), isEmpty);
      expect(book.dates['first_step'], '2026-12-01', reason: 'पहली तारीख़ नहीं बदलती');
      // फ़ोन में सहेजा
      final again = BadgeBook(store)..load();
      expect(again.dates['first_step'], '2026-12-01');
      expect(again.celebrated, contains('first_step'));
      all = evaluateBadges(const AchInput());
      book.sync(all, '2026-12-03', anyData: false);
      expect(book.dates, isEmpty);
      expect(book.celebrated, isEmpty);
    });
  });

  group('गिनतियाँ', () {
    final now = DateTime(2026, 12, 2, 10); // बुधवार
    test('dayBuckets / weekBuckets (सोमवार से)', () {
      final m = {'2026-12-02': 100, '2026-12-01': 50, '2026-11-26': 7, '2026-11-30': 3, '2026-11-29': 9};
      expect(dayBuckets(m, now, 3), [3, 50, 100]);
      final w = weekBuckets(m, now, 2);
      expect(w.last.$1, DateTime(2026, 11, 30));
      expect(w.last.$2, 153);
      expect(w.first.$1, DateTime(2026, 11, 23));
      expect(w.first.$2, 16);
    });
    test('nextMilestone', () {
      expect(nextMilestone(0, 20), (25, 5));
      expect(nextMilestone(8, 20), (50, 2));
      expect(nextMilestone(20, 20), isNull);
      expect(nextMilestone(0, 0), isNull);
    });
    test('सूचना: नया रिकॉर्ड सिर्फ़ असली पिछले दिन से बड़ा हो तब', () {
      final f = computeFacts(FactInput(secondsByDay: {'2026-12-02': 7800, '2026-11-30': 6000}, now: now));
      expect(f.first.kind, 'record');
      expect(f.first.args['t'], 7800);
      expect(computeFacts(FactInput(secondsByDay: {'2026-12-02': 7800}, now: now)).where((x) => x.kind == 'record'), isEmpty, reason: 'पहला दिन: तुलना नहीं');
      expect(computeFacts(FactInput(secondsByDay: {'2026-12-02': 5000, '2026-12-01': 6000}, now: now)).where((x) => x.kind == 'record'), isEmpty);
    });
    test('सूचना: पिछले हफ़्ते से % ज़्यादा, लक्ष्य, विषय-पड़ाव, लेवल, बिल्ला, स्ट्रीक', () {
      final m = <String, int>{};
      for (var i = 0; i < 7; i++) {
        m[dayKey(now.subtract(Duration(days: i)))] = 3000; // पिछले 7 दिन 21000
        m[dayKey(now.subtract(Duration(days: 7 + i)))] = 2500; // उससे पहले 17500
      }
      m[dayKey(now)] = 4 * 3600;
      final f = computeFacts(FactInput(
        secondsByDay: m,
        now: now,
        subjects: [('इतिहास', 12, 30), ('भूगोल', 0, 20)],
        streak: 5,
        coinsToNext: 80,
        nextLevelName: 'गोल्ड',
        nearBadge: ('सप्ताह-वीर', 5, 7),
      ));
      final kinds = [for (final x in f) x.kind];
      expect(kinds, containsAllInOrder(['goal', 'week', 'subject', 'badge', 'level', 'streak']));
      final week = f.firstWhere((x) => x.kind == 'week');
      expect(week.args['p'], ((21000 - 3000 + 4 * 3600 - 17500) * 100 / 17500).round());
      final sub = f.firstWhere((x) => x.kind == 'subject');
      expect(sub.args, {'n': 3, 's': 'इतिहास', 'p': 50});
    });
    test('सूचना: नया छात्र (कोई डेटा नहीं) = कोई सूचना नहीं', () {
      expect(computeFacts(FactInput(secondsByDay: const {}, now: now)), isEmpty);
    });
  });

  group('My Progress स्क्रीन', () {
    // v0.3.7 का सुझाव-popup अपने टेस्ट (v037_test.dart) में — यहाँ बीच में न आए
    setUp(() {
      ProgressTab.tipsEnabled = false;
      ProgressTab.debugOpenAll = true; // दौर 2: खंड ढहने वाले — यहाँ सब खुले जाँचें
    });
    tearDown(() {
      ProgressTab.tipsEnabled = true;
      ProgressTab.debugOpenAll = false;
    });
    setUpAll(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
      await _fonts();
    });

    testWidgets('नया छात्र: ख़ाली अवस्थाएँ प्रोत्साहन वाली; बिल्ले (v0.3.8) पन्ने पर नहीं', (t) async {
      phone(t);
      final st = await makeState(t, level: Level.fresh);
      await t.pumpWidget(host(st));
      await frames(t);
      expect(find.text(s(st, 'pg_empty_chart')), findsOneWidget);
      // 25 दिसं (निदेशक): मिस्टेक्स और कमज़ोर टॉपिक सबसे ऊपर
      await t.scrollUntilVisible(find.text(s(st, 'pg_empty_weak')), 300);
      expect(find.text(s(st, 'pg_empty_weak')), findsOneWidget);
      await t.scrollUntilVisible(find.text(s(st, 'pg_empty_mock')), 300);
      expect(find.text(s(st, 'pg_empty_mock')), findsOneWidget);
      expect(find.text(s(st, 'pg_badges_intro0')), findsNothing);
      final input = AchInput.fromApp(st);
      expect(input.anyData, isFalse);
      expect(evaluateBadges(input).every((b) => b.state == BadgeState.locked), isTrue);
      await teardown(t);
    });

    testWidgets('पट्टियाँ: दिखते ही 0 से भरती हैं, फिर स्थिर; स्क्रॉल-हिलने पर फिर नहीं', (t) async {
      phone(t, reduce: false);
      final st = await makeState(t);
      await t.pumpWidget(host(st));
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      RevealState xp() => t.state<RevealState>(find.byWidgetPredicate((w) => w is Reveal && w.id == 'hero_xp'));
      await t.pump(const Duration(milliseconds: 300));
      expect(xp().debugValue, inExclusiveRange(0, 1), reason: 'भर रही है');
      await t.pump(const Duration(milliseconds: 1400));
      expect(xp().debugValue, 1);
      // नीचे-ऊपर स्क्रॉल — हीरो फिर से नहीं चलता
      await t.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await t.pump(const Duration(milliseconds: 50));
      await t.drag(find.byType(Scrollable).first, const Offset(0, 500));
      await t.pump(const Duration(milliseconds: 50));
      expect(xp().debugValue, 1);
      await teardown(t);
    });

    testWidgets('टैब फिर खोलने पर (नई visit) पट्टियाँ फिर से चलती हैं', (t) async {
      phone(t, reduce: false);
      final st = await makeState(t);
      final idx = ValueNotifier(0);
      await t.pumpWidget(host(st, child: ValueListenableBuilder<int>(valueListenable: idx, builder: (c, i, _) => IndexedStack(index: i, children: const [ProgressTab(), SizedBox()]))));
      await frames(t, 16);
      RevealState xp() => t.state<RevealState>(find.byWidgetPredicate((w) => w is Reveal && w.id == 'hero_xp', skipOffstage: false));
      expect(xp().debugValue, 1);
      idx.value = 1;
      await t.pump(const Duration(milliseconds: 100));
      idx.value = 0;
      await t.pump();
      await t.pump(const Duration(milliseconds: 16)); // ticker का पहला tick
      await t.pump(const Duration(milliseconds: 200));
      expect(xp().debugValue, inExclusiveRange(0, 1));
      await frames(t, 16);
      await teardown(t);
    });

    testWidgets('ग्राफ़: 7 दिन ↔ हफ़्ते; छूने पर मान', (t) async {
      phone(t);
      final st = await makeState(t);
      await t.pumpWidget(host(st));
      await frames(t);
      await t.tap(find.text(s(st, 'pg_weeks')));
      await frames(t, 2);
      expect(find.byWidgetPredicate((w) => w is Reveal && w.id == 'chart_w'), findsOneWidget);
      await t.tap(find.text(s(st, 'pg_7days')));
      await frames(t, 2);
      expect(find.byWidgetPredicate((w) => w is Reveal && w.id == 'chart_d'), findsOneWidget);
      await teardown(t);
    });

    testWidgets('v0.3.8: बिल्लों का popup अब भी अलग से खुलता है (डेटा-कोड बाकी जगहों के लिए), पर पन्ने पर कोई बिल्ला नहीं', (t) async {
      phone(t);
      final st = await makeState(t);
      await t.pumpWidget(host(st));
      await frames(t);
      final name = s(st, 'pg_b_streak_7');
      expect(find.text(name), findsNothing);
      expect(find.byType(BadgeGallery), findsNothing);
      await teardown(t);
    });

    testWidgets('सूचनाएँ: असली तथ्य, एक visit में ज़्यादा-से-ज़्यादा 2; बिल्लों की सूचना नहीं (v0.3.8)', (t) async {
      phone(t);
      final st = await makeState(t, level: Level.adv, celebrated: false);
      await t.pumpWidget(host(st));
      await frames(t, 2);
      final state = t.state<ProgressTabState>(find.byType(ProgressTab));
      await t.pump(ProgressTab.factDelay + const Duration(milliseconds: 100));
      expect(state.toastsShown, lessThanOrEqualTo(1));
      expect(find.textContaining(RegExp(st.lang == 'hi' ? 'नए बिल्ले' : 'new badges')), findsNothing);
      await t.pump(ProgressTab.factGap);
      await t.pump(const Duration(seconds: 10));
      expect(state.toastsShown, lessThanOrEqualTo(2), reason: 'दो से ज़्यादा नहीं');
      final book = BadgeBook(st.store)..load();
      expect(book.celebrated, containsAll(['first_step', 'streak_7', 'sharp_80']));
      await teardown(t);
    });

    testWidgets('हल्के इफ़ेक्ट: एक ही स्रोत — सेटिंग का switch (GfxScope), टैब में अलग बटन नहीं', (t) async {
      phone(t);
      final st = await makeState(t);
      st.setLiteFx(true);
      expect(st.liteEffects, isTrue);
      await t.pumpWidget(host(st, child: GfxScope(liteMode: st.liteEffects, child: const ProgressTab())));
      await frames(t);
      expect(t.state<ProgressTabState>(find.byType(ProgressTab)).lite, isTrue);
      expect(find.byTooltip(s(st, 'pg_fx_lite')), findsNothing);
      await teardown(t);
    });

    testWidgets('AchInput.fromApp: आगे वाले छात्र के असली आँकड़े', (t) async {
      phone(t);
      final st = await makeState(t, level: Level.adv);
      final i = AchInput.fromApp(st);
      expect(i.bestStreak, 12);
      expect(i.questions, greaterThanOrEqualTo(sharpMinQ));
      expect(i.accuracyPct, greaterThanOrEqualTo(80));
      expect(i.mocks, 6);
      expect(i.bossWins, 1);
      expect(i.missionDays, 3);
      expect(i.pakka, 7);
      expect(i.petTests, 1);
      expect(i.petQualified, 1);
      expect(i.essDecks, 2);
      final earned = {for (final b in evaluateBadges(i)) if (b.earned) b.def.id};
      expect(earned, containsAll(['first_step', 'hours_10', 'hours_50', 'goal_day', 'streak_3', 'streak_7', 'sharp_80', 'mock_1', 'boss', 'pet_pass']));
      expect(earned, isNot(contains('streak_30')));
      await teardown(t);
    });

    // ---------------------------------------------------------------- goldens
    for (final lang in ['hi', 'en']) {
      for (final lv in Level.values) {
        testWidgets('golden $lang ${lv.name}', (t) async {
          final st = await makeState(t, lang: lang, level: lv);
          await t.pumpWidget(host(st));
          await fullPage(t);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/progress/${lang}_pg_${lv.name}.png'));
          await teardown(t);
        });
      }

      testWidgets('golden $lang mid-animation', (t) async {
        final st = await makeState(t, lang: lang, level: Level.adv);
        phone(t, reduce: false);
        await t.pumpWidget(host(st));
        await t.pump();
        await t.pump(const Duration(milliseconds: 16));
        await t.pump(const Duration(milliseconds: 420));
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/progress/${lang}_pg_anim_mid.png'));
        await t.pump(const Duration(milliseconds: 1300));
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/progress/${lang}_pg_anim_end.png'));
        await teardown(t);
      });

      testWidgets('golden $lang badge popup', (t) async {
        final st = await makeState(t, lang: lang, level: Level.adv);
        phone(t);
        await t.pumpWidget(host(st));
        await frames(t);
        final input = AchInput.fromApp(st);
        final all = evaluateBadges(input, dates: (BadgeBook(st.store)..load()).dates);
        for (final (id, tag) in [('sharp_80', 'earned'), ('streak_30', 'progress')]) {
          final ctx = t.element(find.byType(ProgressTab));
          showBadgePopup(ctx, all.firstWhere((b) => b.def.id == id), st.s);
          await frames(t, 4);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/progress/${lang}_pg_popup_$tag.png'));
          Navigator.of(ctx).pop();
          await frames(t, 4);
        }
        await teardown(t);
      });
    }

    testWidgets('golden hi locked popup (नया छात्र)', (t) async {
      final st = await makeState(t, level: Level.fresh);
      phone(t);
      await t.pumpWidget(host(st));
      await frames(t);
      final all = evaluateBadges(AchInput.fromApp(st));
      showBadgePopup(t.element(find.byType(ProgressTab)), all.firstWhere((b) => b.def.id == 'streak_7'), st.s);
      await frames(t, 4);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/progress/hi_pg_popup_locked.png'));
      await teardown(t);
    });

    testWidgets('golden hi 320 dp', (t) async {
      final st = await makeState(t, level: Level.mid);
      await t.pumpWidget(host(st));
      await fullPage(t, w: 320);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/progress/hi_pg_mid_320.png'));
      await teardown(t);
    });

    testWidgets('golden hi सूचना (नया रिकॉर्ड)', (t) async {
      final st = await makeState(t, level: Level.adv);
      phone(t);
      await t.pumpWidget(host(st));
      await frames(t, 2);
      await t.pump(ProgressTab.factDelay + const Duration(milliseconds: 500));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/progress/hi_pg_toast.png'));
      await teardown(t);
    });
  });

  // ================================================================== क्षेत्र ङ (19 दिसं, APK v0.5.0)
  group('प्रगति-टैब नया रूप: पतले चिप, छूने के रास्ते, पहला पर्दा', () {
    setUp(() {
      ProgressTab.tipsEnabled = false;
      ProgressTab.debugOpenAll = true;
      ProgressTab.lastRoute = null;
    });
    tearDown(() {
      ProgressTab.tipsEnabled = true;
      ProgressTab.debugOpenAll = false;
    });
    setUpAll(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
      await _fonts();
    });
    const tiles = ['tile_today', 'tile_week', 'tile_q', 'tile_coins', 'tile_mistakes', 'tile_tests'];

    for (final w in [360.0, 320.0]) {
      testWidgets('${w.toInt()} dp: हर चिप/विषय-खाना ≤ 64 dp, सब पहले पर्दे (640) में; कुछ कटा नहीं', (t) async {
        final st = await makeState(t, level: Level.mid);
        phone(t, w: w, h: 640);
        await t.pumpWidget(host(st));
        await frames(t);
        expect(find.byKey(const ValueKey('pg_hero')), findsOneWidget);
        expect(t.getRect(find.byKey(const ValueKey('pg_hero'))).height, lessThanOrEqualTo(140));
        for (final k in tiles) {
          final r = t.getRect(find.byKey(ValueKey(k)));
          expect(r.height, lessThanOrEqualTo(64), reason: k);
          // मिस्टेक्स/कमज़ोर की पट्टी ऊपर आने से (निदेशक, 25 दिसं) आख़िरी पंक्ति 640 dp से थोड़ी नीचे; 720 वाले फ़ोन में पूरी दिखती है
          expect(r.bottom, lessThanOrEqualTo(700), reason: '$k पहले पर्दे में');
          expect(r.right, lessThanOrEqualTo(w), reason: k);
        }
        await t.scrollUntilVisible(find.byKey(const ValueKey('pg_subjects')), 300);
        for (final e in find.byType(SubjectTile).evaluate()) {
          expect(t.getSize(find.byWidget(e.widget)).height, lessThanOrEqualTo(64));
        }
        await teardown(t);
      });
    }

    testWidgets('छूने के रास्ते: हर खाना अपना पन्ना खोलता है', (t) async {
      final st = await makeState(t, level: Level.mid);
      phone(t, w: 360, h: 1400);
      await t.pumpWidget(host(st));
      await frames(t);
      Future<void> tapKey(String k) async {
        await t.tap(find.byKey(ValueKey(k)));
        await frames(t, 3);
      }

      Future<void> back() async {
        navigatorKey.currentState!.pop();
        await frames(t, 4);
      }

      // पढ़ाई टैब (HomeShell का goTab) · स्ट्रीक → स्टडी रूम · रैंक/आज का क्विज़ रास्ते के नाम से
      await tapKey('tile_today');
      expect(ProgressTab.lastRoute, 'study');
      await tapKey('pg_streak');
      expect(ProgressTab.lastRoute, 'room');
      // सिक्के → सिक्का-हब (चिप, बटुआ, हेडर — तीनों)
      for (final k in ['tile_coins', 'pg_wallet']) {
        await tapKey(k);
        expect(ProgressTab.lastRoute, 'coins');
        expect(find.byType(CoinsHubScreen), findsOneWidget, reason: k);
        await back();
      }
      // हफ़्ता → इसी पन्ने का हफ़्ते-वार ग्राफ़
      expect(find.text(s(st, 'pg_total_6w')), findsNothing);
      await tapKey('tile_week');
      expect(ProgressTab.lastRoute, 'weekly');
      expect(find.text(s(st, 'pg_total_6w')), findsOneWidget);
      // टेस्ट → पेपर; ग़लतियाँ → ग़लती-डायरी
      await tapKey('tile_tests');
      expect(ProgressTab.lastRoute, 'papers');
      await back();
      await t.tap(find.byKey(const ValueKey('tile_mistakes')));
      await t.pump();
      expect(ProgressTab.lastRoute, 'mistakes');
      await t.pump(const Duration(seconds: 1));
      // विषय → उस विषय का पन्ना
      navigatorKey.currentState!.popUntil((r) => r.isFirst);
      await frames(t, 4);
      final sub = find.byType(SubjectTile).first;
      await t.ensureVisible(sub);
      await t.tap(sub);
      await frames(t, 4);
      expect(ProgressTab.lastRoute, 'subject');
      expect(find.byType(SubjectScreen), findsOneWidget);
      await teardown(t);
    });

    testWidgets('स्ट्रीक की सूचना (toast) कभी नहीं — 12 दिन की स्ट्रीक पर भी', (t) async {
      final st = await makeState(t, level: Level.adv);
      expect(st.streak, greaterThanOrEqualTo(2));
      phone(t);
      await t.pumpWidget(host(st));
      await frames(t, 2);
      final streakText = st.s.f('pg_f_streak', {'n': st.streak});
      for (var i = 0; i < 3; i++) {
        await t.pump(ProgressTab.factDelay);
        expect(find.text(streakText), findsNothing);
      }
      await teardown(t);
    });

    // proof: hi360 / hi320 / en360 — पहला पर्दा (640) और पूरा पन्ना, भरी (mid/adv) और ख़ाली (fresh) हालत
    for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
      for (final lv in [Level.mid, Level.adv, Level.fresh]) {
        testWidgets('golden ङ $lang${w.toInt()} ${lv.name}', (t) async {
          final st = await makeState(t, lang: lang, level: lv);
          phone(t, w: w, h: 640, dpr: 2);
          await t.pumpWidget(host(st));
          await frames(t);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/progress_e/$lang${w.toInt()}_${lv.name}_screen.png'));
          await fullPage(t, w: w);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/progress_e/$lang${w.toInt()}_${lv.name}_full.png'));
          await teardown(t);
        });
      }
    }
  });
}
