// हर मुख्य स्क्रीन का screenshot (golden), हिंदी और English दोनों में।
// चलाएँ: flutter test --update-goldens test/screens_test.dart
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/engine/paper.dart';
import 'package:oprep/engine/progress.dart';
import 'package:oprep/integrations.dart';
import 'package:oprep/main.dart';
import 'package:oprep/engine/qfilter.dart';
import 'package:oprep/content/essentials.dart';
import 'package:oprep/engine/leitner.dart';
import 'package:oprep/screens/essentials.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/sync_logic.dart';
import 'package:oprep/screens/cloud_ui.dart';
import 'package:oprep/screens/community.dart';
import 'package:oprep/screens/about.dart';
import 'package:oprep/screens/arcade.dart';
import 'package:oprep/screens/qfilter_sheet.dart';
import 'package:oprep/screens/study_finder.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show SilentArcadeSound;
import 'package:oprep/screens/coins_hub.dart';
import 'package:oprep/screens/study_suggest.dart';
import 'package:oprep/screens/current_affairs.dart';
import 'package:oprep/screens/jobs.dart';
import 'package:oprep/screens/eligibility.dart';
import 'package:oprep/screens/exam_info.dart';
import 'package:oprep/screens/launchers.dart';
import 'package:oprep/widgets/paged_reader.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/onboarding.dart';
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/screens/papers.dart';
import 'package:oprep/screens/settings.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/splash.dart';
import 'package:oprep/screens/subject.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/screens/topic.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/today/job_alerts.dart';
import 'package:oprep/widgets/today/today_tasks.dart' show MovedHint;
import 'package:oprep/widgets/question_body.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

/// बुधवार 2 दिसंबर 2026, सुबह 10 बजे (रविवार/सोमवार वाले कार्ड नहीं)
final testNow = DateTime(2026, 12, 2, 10);

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2400); // 360 x 800 (सस्ते फ़ोन का नाप — v0.3.1)
  t.view.devicePixelRatio = 3.0;
  // अवतार का idle animation बंद (pumpAndSettle के लिए) — package reduced-motion मानता है
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

/// भरा-पूरा ट्रायल छात्र (सिर्फ़ टेस्ट fixture — ऐप में नहीं जाता)
Future<AppState> seeded(WidgetTester t, {String lang = 'hi', bool onboarded = true, Profile? profile, CloudService Function(Clock)? cloud}) async {
  late AppState st;
  await t.runAsync(() async {
    SharedPreferences.setMockInitialValues({});
    final clock = Clock(testNow);
    st = await AppState.create(
      repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400),
      clock: clock,
      cloud: cloud?.call(clock),
    );
    st.lang = lang;
    st.onboarded = onboarded;
    st.profile = profile ??
        (Profile()
          ..name = lang == 'hi' ? 'आरव कुमार' : 'Aarav Kumar'
          ..dob = '2005-06-15'
          ..gender = 'M'
          ..category = 'BC'
          ..domicile = 'BR'
          ..education = '12'
          ..heightCm = 168
          ..chestCm = 82
          ..weightKg = 60
          ..exams = ['sipahi', 'daroga']
          ..createdAt = '2026-11-28');
    st.currentExam = 'sipahi';
    st.streakCelebrated = 1000; // लगातार-दिन का जश्न golden को न ढके (अलग टेस्ट में देखा जाता है)
    // v0.3.6: नई-भर्ती popup और "बाकी सब मेनू में" की एक-बार वाली पंक्ति golden को न ढकें (v036_simplify_test में अलग से)
    final jobIds = [for (final j in st.feeds.jobs?.items ?? const []) j.id];
    st.store.write(JobAlerts.storeKey, {'new': jobIds, 'soon': jobIds});
    st.store.write(MovedHint.storeKey, {'n': MovedHint.maxShows, 'closed': true});
    if (!onboarded) return;
    final m = await st.repo.manifest('sipahi');
    await st.repo.manifest('daroga');
    // थोड़ी प्रगति: कुछ प्रश्न, एक कमज़ोर टॉपिक, नोट्स, पढ़ाई-समय, सिक्के
    final bio = m.subject('bio')!;
    final t11 = m.topicById['bio-1-1']!;
    final qs = await st.repo.topicQuestions('sipahi', t11);
    for (var i = 0; i < 8; i++) {
      st.progress.answer('sipahi', qs[i], i < 3, save: false);
    }
    final hist = await st.repo.topicQuestions('sipahi', m.topicById['history-1-1']!);
    for (var i = 0; i < 10; i++) {
      st.progress.answer('sipahi', hist[i], i != 4, save: false);
    }
    st.progress.markNoteRead('sipahi', t11);
    st.progress.markOneLiners(25, exam: 'sipahi', topic: t11, highWater: 25);
    st.progress.markTask('quiz');
    st.tracker.secondsByDay[dayKey(testNow)] = 5400;
    st.tracker.secondsByDay[dayKey(testNow.subtract(const Duration(days: 1)))] = 9000;
    st.tracker.secondsByDay[dayKey(testNow.subtract(const Duration(days: 2)))] = 14400;
    st.tracker.totalSeconds = 28800;
    for (var i = 0; i < 4; i++) {
      st.progress.addTest(TestRecord(
          id: 't$i', kind: 'daily_paper', exam: 'sipahi', title: 'पेपर', ts: testNow.subtract(Duration(days: 7 * (4 - i))).millisecondsSinceEpoch,
          n: 100, correct: 52 + i * 6, wrong: 20, score: 52.0 + i * 6, max: 100, durationSec: 5400 + i * 60));
    }
    st.coins.earn('study5', 1400, popup: false);
    st.coins.earn('quiz', 380, popup: false);
    // कैश गरम (FutureBuilder तुरंत भरें)
    for (final e in allExams) {
      await st.repo.info(e);
    }
    await st.repo.note('sipahi', 'bio-1-1');
    await st.repo.oneliners('sipahi', 'bio');
    await st.repo.mocks('sipahi');
    await st.repo.subjectQuestions('sipahi', bio);
    await eligibilityFor(st, st.profile);
  });
  return st;
}

Widget app(AppState st, Widget home) => AppScope(
      notifier: st,
      child: Builder(builder: (context) {
        AppScope.of(context);
        return MaterialApp(theme: buildTheme(), debugShowCheckedModeBanner: false, navigatorKey: navigatorKey, home: home);
      }),
    );

/// asset चित्र (diagram) सच में decode हों — golden में दिखें
Future<void> loadImages(WidgetTester t) async {
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump();
}

/// pack का पहला ऐसा प्रश्न (bio) जिसमें [img] और ≥[facts] तथ्य हों
Future<Question> bioWith(WidgetTester t, AppState st, {bool img = true, int facts = 3, bool en = false}) async {
  late Question q;
  await t.runAsync(() async {
    final m = st.repo.manifestIfLoaded('sipahi')!;
    final all = await st.repo.subjectQuestions('sipahi', m.subject('bio')!);
    q = all.firstWhere((x) => (!img || x.img != null) && x.facts.length >= facts && (!en || (x.hasText('en') && x.oEn != null && x.hasExplanation('en'))));
  });
  return q;
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> shot(WidgetTester t, String name) async {
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/$name.png'));
}

/// टेस्ट के अंत में widgets हटाएँ ताकि timers बंद हों
Future<void> teardown(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 2));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });

  for (final lang in ['hi', 'en']) {
    String n(int i, String s) => '${lang}_${i.toString().padLeft(2, '0')}_$s';

    testWidgets('$lang splash', (t) async {
      _phone(t);
      await t.pumpWidget(const MaterialApp(debugShowCheckedModeBanner: false, home: SplashView()));
      await t.pump(const Duration(milliseconds: 100));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${n(1, 'splash')}.png'));
      await teardown(t);
    });

    for (final (step, name) in [(0, 'onboarding_exam'), (1, 'onboarding_details'), (2, 'onboarding_consent'), (3, 'onboarding_result')]) {
      testWidgets('$lang $name', (t) async {
        _phone(t);
        final minor = Profile()
          ..name = lang == 'hi' ? 'रिया' : 'Riya'
          ..dob = '2010-02-01'
          ..gender = 'F'
          ..exams = ['sipahi', 'sscgd'];
        final adult = Profile()
          ..name = lang == 'hi' ? 'आरव कुमार' : 'Aarav Kumar'
          ..dob = '2005-06-15'
          ..exams = ['sipahi', 'daroga', 'ntpc']
          ..heightCm = 168
          ..chestCm = 82;
        final st = await seeded(t, lang: lang, onboarded: false, profile: step == 2 ? minor : (step == 0 ? (Profile()..exams = ['sipahi']) : adult));
        if (step == 3) await t.runAsync(() => eligibilityFor(st, st.profile));
        await t.pumpWidget(app(st, OnboardingFlow(startStep: step)));
        await shot(t, n(2 + step, name));
        await teardown(t);
      });
    }

    for (final (i, tab) in [(0, 'home'), (1, 'study'), (2, 'room'), (3, 'community'), (4, 'progress')]) {
      testWidgets('$lang $tab', (t) async {
        _phone(t);
        final st = await seeded(t, lang: lang);
        await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
        await settle(t);
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(i);
        // v0.3.6: स्टडी रूम में ब्रेक-ज़ोन का चित्र अब पहली स्क्रीन पर — decode पक्का (golden स्थिर रहे)
        if (tab == 'room') {
          await settle(t);
          await loadImages(t);
        }
        await shot(t, n(6 + i, tab));
        if (tab == 'home' || tab == 'progress') {
          await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
          await shot(t, n(6 + i, '${tab}_2'));
        }
        await teardown(t);
      });
    }

    testWidgets('$lang room running', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      st.room.start(2 * 3600);
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await settle(t);
      t.state<HomeShellState>(find.byType(HomeShell)).setTab(2);
      await shot(t, n(11, 'room_running'));
      await teardown(t);
    });

    testWidgets('$lang subject map', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      final m = st.repo.manifestIfLoaded('sipahi')!;
      await t.pumpWidget(app(st, SubjectScreen(exam: 'sipahi', subject: m.subject('bio')!)));
      await shot(t, n(12, 'subject_map'));
      await teardown(t);
    });

    testWidgets('$lang topic', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      final m = st.repo.manifestIfLoaded('sipahi')!;
      await t.pumpWidget(app(st, TopicScreen(exam: 'sipahi', topic: m.topicById['bio-1-1']!)));
      await shot(t, n(13, 'topic'));
      await teardown(t);
    });

    testWidgets('$lang notes', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      final m = st.repo.manifestIfLoaded('sipahi')!;
      await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: m.topicById['bio-1-1']!)));
      await shot(t, n(14, 'notes'));
      // किताब जैसे पन्ने: तालिका वाला पन्ना
      final rd = t.state<PagedReaderState>(find.byType(PagedReader));
      rd.goTo(1, animate: false);
      await shot(t, n(14, 'notes_table'));
      await teardown(t);
    });

    testWidgets('$lang oneliners', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      final m = st.repo.manifestIfLoaded('sipahi')!;
      await t.pumpWidget(app(st, OneLinersScreen(exam: 'sipahi', subject: m.subject('bio')!, topic: m.topicById['bio-1-1']!)));
      await shot(t, n(15, 'oneliners'));
      await teardown(t);
    });

    testWidgets('$lang quiz practice answered + result + review', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      final m = st.repo.manifestIfLoaded('sipahi')!;
      late List<Question> qs;
      await t.runAsync(() async => qs = (await st.repo.topicQuestions('sipahi', m.topicById['bio-1-1']!)).sublist(0, 10));
      final spec = TestSpec(kind: 'topic', exam: 'sipahi', title: m.topicById['bio-1-1']!.name(lang), questions: qs, ref: 'bio-1-1');
      await t.pumpWidget(app(st, TestScreen(spec: spec)));
      await settle(t);
      // विकल्प-क्रम attempt के हिसाब से बदला है — दिखाए गए प्रश्न का उत्तर लें
      final ts = t.state<TestScreenState>(find.byType(TestScreen));
      ts.select((ts.qs[0].answer + 1) % ts.qs[0].options(lang).length);
      await shot(t, n(16, 'quiz_answered'));
      final answers = {for (var i = 0; i < 10; i++) i: i < 6 ? qs[i].answer : (qs[i].answer + 1) % 4};
      answers.remove(9);
      final res = scoreTest(qs, answers, perCorrect: 1, perWrong: .25);
      final rec = TestRecord(id: 'r', kind: 'topic', exam: 'sipahi', title: spec.title, ts: testNow.millisecondsSinceEpoch, n: 10, correct: res.correct,
          wrong: res.wrong, score: res.score, max: res.max, durationSec: 412, bySubject: bySubject(qs, answers));
      final paperSpec = TestSpec(kind: 'full_paper', exam: 'sipahi', title: 'PRAHAR A-1002', questions: qs, examMode: true, perCorrect: 1, perWrong: .25,
          markingNote: st.s.f('marking_mock', {'c': 1, 'w': 0.25}));
      await t.pumpWidget(app(st, ResultScreen(spec: paperSpec, result: res, answers: answers, record: rec)));
      await shot(t, n(17, 'result'));
      await t.pumpWidget(app(st, ReviewScreen(spec: paperSpec, answers: answers, onlyWrong: true)));
      await shot(t, n(18, 'review'));
      await teardown(t);
    });

    testWidgets('$lang daily paper exam mode', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      TestSpec? spec;
      await t.runAsync(() async => spec = await Launch.dailyPaper(st, 'sipahi'));
      expect(spec!.questions.length, 100);
      expect(spec!.durationSec, 120 * 60);
      await t.pumpWidget(app(st, TestScreen(spec: spec!)));
      await settle(t);
      t.state<TestScreenState>(find.byType(TestScreen)).select(1);
      await shot(t, n(19, 'paper_exam_mode'));
      await teardown(t);
    });

    testWidgets('$lang papers list', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, const PapersScreen(exam: 'sipahi')));
      await shot(t, n(20, 'papers'));
      await teardown(t);
    });

    testWidgets('$lang exam info', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, const ExamInfoScreen(exam: 'sipahi')));
      await settle(t);
      await t.tap(find.text(st.s.t('sec_pet')));
      await shot(t, n(21, 'exam_info'));
      await teardown(t);
    });

    testWidgets('$lang eligibility', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, const EligibilityScreen()));
      await shot(t, n(22, 'eligibility'));
      await teardown(t);
    });

    testWidgets('$lang settings + about', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, const SettingsScreen()));
      await shot(t, n(23, 'settings'));
      await t.pumpWidget(app(st, const AboutScreen()));
      await shot(t, n(24, 'about'));
      await teardown(t);
    });

    testWidgets('$lang current affairs', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, const CurrentAffairsScreen()));
      await shot(t, n(27, 'ca_cards'));
      await t.tap(find.byKey(const ValueKey('ca_tab_2')));
      await shot(t, n(27, 'ca_mcq'));
      await t.tap(find.byKey(const ValueKey('ca_tab_1')));
      await shot(t, n(27, 'ca_oneliners'));
      await teardown(t);
    });

    testWidgets('$lang jobs', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, const JobsScreen()));
      await shot(t, n(28, 'jobs'));
      final job = st.feeds.jobs!.items.firstWhere((j) => j.id == 'csir-npl-mts-2026');
      await t.pumpWidget(app(st, JobDetailScreen(job: job)));
      await shot(t, n(29, 'job_detail'));
      await teardown(t);
    });

    testWidgets('$lang facts + diagram after answering', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      final q = await bioWith(t, st);
      await t.pumpWidget(app(st, TestScreen(spec: TestSpec(kind: 'topic', exam: 'sipahi', title: 'जीव विज्ञान', questions: [q], ref: q.topic))));
      await settle(t);
      final ts = t.state<TestScreenState>(find.byType(TestScreen));
      ts.select(ts.qs[0].answer);
      await settle(t);
      await loadImages(t);
      await shot(t, n(30, 'facts_image'));
      await t.drag(find.byType(Scrollable).first, const Offset(0, -700));
      await loadImages(t);
      await shot(t, n(30, 'facts_image_2'));
      await teardown(t);
    });

    testWidgets('$lang MCQ language toggle (other language)', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      // ऐप की भाषा के उलट भाषा में प्रश्न
      st.setMcqLang('sipahi', lang == 'hi' ? 'en' : 'hi');
      final q = await bioWith(t, st, img: false, facts: 2, en: true);
      await t.pumpWidget(app(st, TestScreen(spec: TestSpec(kind: 'topic', exam: 'sipahi', title: 'Biology', questions: [q], ref: q.topic))));
      await settle(t);
      final ts = t.state<TestScreenState>(find.byType(TestScreen));
      ts.select((ts.qs[0].answer + 1) % ts.qs[0].options('en').length);
      await shot(t, n(31, 'mcq_toggled'));
      expect(st.lang, lang); // ऐप की भाषा नहीं बदली
      await teardown(t);
    });

    testWidgets('$lang coins hub with suggestions', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      await t.runAsync(() async {
        final m = st.repo.manifestIfLoaded('sipahi')!;
        final maths = await st.repo.subjectQuestions('sipahi', m.subject('maths')!);
        final pct = maths.where((q) => (m.topicById[q.topic]?.name('hi') ?? '').contains('प्रतिशत')).toList();
        final mq = [...pct.take(12), ...maths.where((q) => !pct.contains(q)).take(12 - pct.take(12).length)];
        for (var i = 0; i < mq.length; i++) {
          st.progress.answer('sipahi', mq[i], i % 12 < 5, save: false); // 5/12 = 42%
        }
        final eng = await st.repo.subjectQuestions('sipahi', m.subject('english')!);
        for (var i = 0; i < 12; i++) {
          st.progress.answer('sipahi', eng[i], i < 6, save: false); // 50%
        }
        st.progress.addTest(TestRecord(id: 'mx', kind: 'subject', exam: 'sipahi', title: 'गणित', ts: testNow.millisecondsSinceEpoch, n: 20, correct: 8, wrong: 10,
            score: 8, max: 20, durationSec: 18 * 75, bySubject: {'maths': [20, 8]}));
      });
      await t.pumpWidget(app(st, const CoinsHubScreen()));
      await shot(t, n(32, 'coins_hub'));
      final adv = adviceFor(st);
      expect(adv.first.subject, 'maths');
      await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await shot(t, n(32, 'coins_hub_2'));
      await teardown(t);
    });

    testWidgets('$lang study suggestion popup (time cap)', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, Scaffold(body: Builder(builder: (c) => Center(child: FilledButton(onPressed: () => showStudySuggestions(c, timeCap: true), child: const Text('go')))))));
      await settle(t);
      await t.tap(find.text('go'));
      await shot(t, n(33, 'study_popup'));
      expect(find.text(st.s.t('sg_title')), findsOneWidget);
      await teardown(t);
    });

    testWidgets('$lang home 360px long name + big coins', (t) async {
      _phone(t);
      t.view.physicalSize = const Size(1080, 2340); // 360 x 780
      final st = await seeded(t, lang: lang);
      st.profile.name = lang == 'hi' ? 'आरव कुमार सिंह राठौर चौहान' : 'Aaravkumar Singh Rathore Chauhan';
      st.coins.earn('study5', 1234500, popup: false);
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await shot(t, n(34, 'home_360'));
      expect(t.takeException(), isNull); // overflow नहीं
      await teardown(t);
    });

    testWidgets('$lang filter sheet', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      final m = st.repo.manifestIfLoaded('sipahi')!;
      await t.pumpWidget(app(
          st,
          Scaffold(
              body: Builder(
                  builder: (c) => Center(
                      child: FilledButton(
                          onPressed: () => showQFilterSheet(c,
                              exam: 'sipahi', counts: Future.value(m.subject('history')!.qtc), initial: const QFilter(level: 3, types: {'sequence'})),
                          child: const Text('go')))))));
      await settle(t);
      await t.tap(find.text('go'));
      await shot(t, n(35, 'filter_sheet'));
      // 0 वाले chips बंद (इतिहास में कथन-कारण नहीं)
      expect(countFor(m.subject('history')!.qtc, types: {'assertion'}), 0);
      await teardown(t);
    });

    testWidgets('$lang onboarding level step', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang, onboarded: false, profile: Profile()
        ..name = lang == 'hi' ? 'आरव कुमार' : 'Aarav Kumar'
        ..dob = '2005-06-15'
        ..exams = ['sipahi']
        ..level = 'intermediate');
      await t.pumpWidget(app(st, const OnboardingFlow(startStep: 4)));
      await shot(t, n(36, 'onboarding_level'));
      await teardown(t);
    });

    testWidgets('$lang statement question with type badge', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      late Question q;
      await t.runAsync(() async {
        final m = st.repo.manifestIfLoaded('sipahi')!;
        final all = await st.repo.subjectQuestions('sipahi', m.subject('polity')!);
        q = all.firstWhere((x) => x.qt == 'statement' && x.df == 3 && x.qHi != null && x.qHi!.length < 260);
      });
      await t.pumpWidget(app(st, TestScreen(spec: TestSpec(kind: 'topic', exam: 'sipahi', title: lang == 'hi' ? 'राजव्यवस्था' : 'Polity', questions: [q]))));
      await settle(t);
      final ts = t.state<TestScreenState>(find.byType(TestScreen));
      ts.select(ts.qs[0].answer);
      await shot(t, n(37, 'statement_badge'));
      await teardown(t);
    });

    for (final (kind, sel) in [
      ('notes', const FinderSel(sub: 'history', kind: 'notes', mode: 'rec')),
      ('ol', const FinderSel(sub: 'polity', kind: 'ol')),
      ('mcq', const FinderSel(kind: 'mcq', lvl: 3, mode: 'rec')),
    ]) {
      testWidgets('$lang study finder $kind (360px)', (t) async {
        _phone(t);
        t.view.physicalSize = const Size(1080, 2340); // 360 x 780
        final st = await seeded(t, lang: lang);
        st.studyFinder['sipahi'] = sel.toJson();
        await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
        await settle(t);
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(1);
        await shot(t, n(38, 'study_$kind'));
        expect(t.takeException(), isNull);
        await teardown(t);
      });
    }

    testWidgets('$lang arcade (hub entry)', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, const ArcadeScreen(sound: SilentArcadeSound())));
      await shot(t, n(39, 'arcade'));
      await teardown(t);
    });

    Future<AppState> essSeeded(WidgetTester t, {StudentLevel level = StudentLevel.intermediate}) async {
      final st = await seeded(t, lang: lang);
      st.profile.level = level.name;
      await t.runAsync(() => st.repo.essentials('sipahi'));
      // प्रगति: गणित के शुरुआती डेक पक्के (बैज "पक्का"), विज्ञान आधा
      final cat = st.repo.essentialsIfLoaded('sipahi');
      for (final d in cat.decksOf('maths').where((d) => d.level == KitLevel.beginner)) {
        for (final c in d.cards) {
          st.ess.cards[c.id] = const CardState(box: 2, streak: 2, due: 0, pakka: true, coined: true, seen: 2);
        }
      }
      final sci = cat.decksOf('science');
      for (final c in sci.expand((d) => d.cards).take(80)) {
        st.ess.cards[c.id] = const CardState(box: 2, streak: 2, due: 0, pakka: true, coined: true, seen: 2);
      }
      return st;
    }

    testWidgets('$lang essentials kit grid + badge', (t) async {
      _phone(t);
      final st = await essSeeded(t);
      await t.pumpWidget(app(st, const EssentialsScreen(exam: 'sipahi')));
      await shot(t, n(40, 'ess_kits'));
      await t.pumpWidget(app(st, const KitScreen(exam: 'sipahi', kitId: 'maths')));
      await shot(t, n(41, 'ess_kit_badge'));
      expect(kitBadge(st.repo.essentialsIfLoaded('sipahi').decksOf('maths'), st.ess.state), KitBadge.pakka);
      await teardown(t);
    });

    testWidgets('$lang essentials start plan (beginner)', (t) async {
      _phone(t);
      final st = await essSeeded(t, level: StudentLevel.beginner);
      await t.pumpWidget(app(st, const EssentialsScreen(exam: 'sipahi')));
      await shot(t, n(40, 'ess_start_plan'));
      await teardown(t);
    });

    testWidgets('$lang essentials maths table + deck info', (t) async {
      _phone(t);
      final st = await essSeeded(t);
      await t.pumpWidget(app(st, const LearnScreen(exam: 'sipahi', deckId: 'maths-tables-1-10')));
      await shot(t, n(42, 'ess_table'));
      await t.pumpWidget(app(st, const DeckScreen(exam: 'sipahi', deckId: 'polity-numbers')));
      await shot(t, n(43, 'ess_deck_info'));
      await teardown(t);
    });

    testWidgets('$lang essentials flashcard + quick test', (t) async {
      _phone(t);
      final st = await essSeeded(t);
      await t.pumpWidget(app(st, const FlashcardScreen(exam: 'sipahi', deckId: 'science-vitamins')));
      await shot(t, n(44, 'ess_flash'));
      t.state<FlashcardScreenState>(find.byType(FlashcardScreen)).flip();
      await shot(t, n(44, 'ess_flash_back'));
      await t.pumpWidget(app(st, const QuickTestScreen(exam: 'sipahi', deckId: 'maths-squares-1-25', seed: 7)));
      await settle(t);
      t.state<QuickTestScreenState>(find.byType(QuickTestScreen)).pick(0);
      await shot(t, n(45, 'ess_test'));
      await teardown(t);
    });

    // ---------------------------------------------------------------- v0.3.0 Firebase (MemoryDocStore)
    Future<(AppState, MemoryDocStore)> cloudSeeded(WidgetTester t, {bool signIn = true}) async {
      late MemoryDocStore db;
      final st = await seeded(t, lang: lang, cloud: (clock) {
        db = MemoryDocStore(now: clock.now);
        return CloudService(store: db, auth: MemoryAuth(nextUid: 'u_me', nextEmail: 'aarav.k@gmail.com'));
      });
      if (!signIn) return (st, db);
      await t.runAsync(() async {
        await st.cloud.signIn();
        await st.cloud.createAccount('aarav_kne', district: lang == 'hi' ? 'किशनगंज' : 'Kishanganj');
        final week = weekKeyIST(st.now);
        const names = ['priya_sipahi', 'rohit_bpsc', 'neha_2026', 'amit_kne', 'sana_patna', 'vikas_gaya', 'pooja_ara', 'raj_purnia'];
        const dist = ['पटना', 'गया', 'दरभंगा', 'किशनगंज', 'पटना', 'गया', 'भोजपुर', 'पूर्णिया'];
        const dEn = ['Patna', 'Gaya', 'Darbhanga', 'Kishanganj', 'Patna', 'Gaya', 'Bhojpur', 'Purnia'];
        for (var i = 0; i < names.length; i++) {
          final e = {'username': names[i], 'district': lang == 'hi' ? dist[i] : dEn[i], 'level': 5 - i ~/ 2, 'coins': 2400 - i * 230, 'studyMin': 600 - i * 40, 'at': st.now};
          db.docs['boards/sipahi_$week/entries/x$i'] = e;
          db.docs['boards/sipahi_all/entries/x$i'] = {...e, 'coins': 9000 - i * 700};
        }
        db.docs['boards/sipahi_$week/entries/u_me'] = {'username': 'aarav_kne', 'level': 3, 'coins': 1100, 'studyMin': 420, 'at': st.now};
        db.docs['boards/sipahi_${previousWeekKey(week)}/entries/u_me'] = {'username': 'aarav_kne', 'level': 3, 'coins': 900, 'studyMin': 300, 'at': st.now};
        db.docs['boards/sipahi_${previousWeekKey(week)}/entries/zz'] = {'username': 'old', 'coins': 2000, 'studyMin': 1, 'at': st.now};
        for (var i = 0; i < 5; i++) {
          db.docs['boards/sipahi_${previousWeekKey(week)}/entries/p$i'] = {'username': 'p$i', 'coins': 950 + i, 'studyMin': 1, 'at': st.now};
        }
        for (var i = 0; i < 23; i++) {
          db.docs['presence/p$i'] = {'lastActive': st.now.subtract(Duration(seconds: 20 + i * 5)), 'studying': true, 'exam': 'sipahi'};
        }
      });
      return (st, db);
    }

    testWidgets('$lang login card (signed out) + username sheet', (t) async {
      _phone(t);
      final (st, _) = await cloudSeeded(t, signIn: false);
      await t.pumpWidget(app(st, const Scaffold(body: CommunityTab())));
      await shot(t, n(50, 'login_card'));
      await t.pumpWidget(app(st, const Scaffold(body: UsernameSheet())));
      await t.enterText(find.byKey(const ValueKey('un_field')), 'aarav_kne');
      await shot(t, n(51, 'username_sheet'));
      await teardown(t);
    });

    testWidgets('$lang leaderboard', (t) async {
      _phone(t);
      final (st, _) = await cloudSeeded(t);
      await t.pumpWidget(app(st, const LeaderboardScreen()));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await shot(t, n(52, 'leaderboard'));
      await t.pumpWidget(app(st, const Scaffold(body: SingleChildScrollView(padding: EdgeInsets.all(20), child: LeaderboardCard()))));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await shot(t, n(53, 'leaderboard_home'));
      await teardown(t);
    });

    testWidgets('$lang group chat', (t) async {
      _phone(t);
      final (st, _) = await cloudSeeded(t);
      final g = GroupInfo(id: 'g1', name: lang == 'hi' ? 'सिपाही 2026 — रात की पढ़ाई' : 'Sipahi 2026 — night study', host: 'x1', exam: 'sipahi', members: const ['x1', 'u_me', 'x2', 'x3'], topic: '', code: 'K7Q2ZP');
      final at = st.now;
      final msgs = [
        ChatMsg(id: 'm5', uid: 'x1', name: 'priya_sipahi', text: lang == 'hi' ? 'आज रात 9 बजे राजव्यवस्था के 50 प्रश्न साथ करें?' : 'Shall we do 50 polity questions together at 9 tonight?', at: at),
        ChatMsg(id: 'm4', uid: 'u_me', name: 'aarav_kne', text: lang == 'hi' ? 'हाँ, अनुच्छेद 12–35 पहले दोहरा लेते हैं' : 'Yes, let us revise Articles 12–35 first', at: at.subtract(const Duration(minutes: 3))),
        ChatMsg(id: 'm3', uid: 'x2', name: 'rohit_bpsc', text: lang == 'hi' ? 'मेरा नंबर •••••••••• पर बात करो' : 'call me on ••••••••••', at: at.subtract(const Duration(minutes: 7))),
        ChatMsg(id: 'm2', uid: 'deleted', name: '', text: lang == 'hi' ? 'कल का मॉक कितना कठिन था!' : 'Yesterday\'s mock was tough!', at: at.subtract(const Duration(minutes: 20))),
      ];
      await t.pumpWidget(app(st, GroupChatScreen(group: g, initial: msgs)));
      await shot(t, n(54, 'group_chat'));
      await teardown(t);
    });

    testWidgets('$lang delete account flow', (t) async {
      _phone(t);
      final (st, _) = await cloudSeeded(t);
      await t.pumpWidget(app(st, const DeleteAccountScreen()));
      await shot(t, n(55, 'delete_account'));
      await t.tap(find.byKey(const ValueKey('del_understand')));
      await settle(t);
      await t.tap(find.byKey(const ValueKey('del_go')));
      await shot(t, n(55, 'delete_confirm'));
      await teardown(t);
    });

    // ---- प्रश्न-पाठ की बनावट: सुमेलन (दो स्तंभ), कथन (अलग पंक्तियाँ), अभिकथन–कारण; कूट-विकल्प खानों में
    Future<Question> byId(WidgetTester t, AppState st, String exam, String id) async {
      late Question q;
      await t.runAsync(() async {
        final m = await st.repo.manifest(exam);
        for (final sub in m.subjects) {
          final all = await st.repo.subjectQuestions(exam, sub);
          final hit = all.where((x) => x.id == id);
          if (hit.isNotEmpty) {
            q = hit.first;
            return;
          }
        }
        throw StateError('$id नहीं मिला');
      });
      return q;
    }

    Future<void> showQ(WidgetTester t, AppState st, String exam, Question q, {int? pick}) async {
      st.setMcqLang(exam, lang);
      await t.pumpWidget(app(st, TestScreen(key: ValueKey('${q.id}-${t.view.physicalSize.width}'), spec: TestSpec(kind: 'topic', exam: exam, title: lang == 'hi' ? 'अभ्यास' : 'Practice', questions: [q]))));
      await settle(t);
      if (pick != null) {
        final ts = t.state<TestScreenState>(find.byType(TestScreen));
        ts.select(pick == -1 ? (ts.qs[0].answer + 1) % ts.qs[0].options(lang).length : ts.qs[0].answer);
        await settle(t);
      }
    }

    testWidgets('$lang match question: two facing columns + code options', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      final q = await byId(t, st, 'sipahi', 'sipahi-q-007259');
      await showQ(t, st, 'sipahi', q, pick: -1);
      expect(find.byType(MatchTable), findsOneWidget);
      expect(find.text(lang == 'hi' ? 'सूची-I (मेला)' : 'List-I (Fair)'), findsOneWidget);
      expect(find.text(lang == 'hi' ? 'सौराठ सभा' : 'Saurath Sabha'), findsOneWidget);
      expect(find.byType(CodeOptionView), findsNWidgets(4));
      await shot(t, n(56, 'match'));
      expect(t.takeException(), isNull);
      await teardown(t);
    });

    for (final w in [360.0, 320.0]) {
      testWidgets('$lang match + statement + assertion at ${w.toInt()} dp: no overflow', (t) async {
        _phone(t);
        t.view.physicalSize = Size(w * 3, 760 * 3);
        final st = await seeded(t, lang: lang);
        // लंबे आइटम वाला सुमेलन (daroga, (a)/(i) + "कूट:"), कथन, अभिकथन — ऊपर-नीचे स्क्रॉल करके
        for (final (exam, id) in [('daroga', 'daroga-q-003920'), ('sipahi', 'sipahi-q-007259'), ('sipahi', 'sipahi-q-007727'), ('daroga', 'daroga-q-003359')]) {
          final q = await byId(t, st, exam, id);
          await showQ(t, st, exam, q, pick: -1);
          expect(t.state<TestScreenState>(find.byType(TestScreen)).qs.single.id, id);
          expect(t.takeException(), isNull, reason: id);
          await t.drag(find.byType(Scrollable).first, const Offset(0, -600));
          await settle(t);
          expect(t.takeException(), isNull, reason: id);
          final table = find.byType(MatchTable);
          if (table.evaluate().isNotEmpty) {
            // दोनों स्तंभ साथ-साथ, स्क्रीन के भीतर
            expect(t.getSize(table.first).width, lessThanOrEqualTo(w - 32 + .5));
          }
        }
        if (w == 320) {
          final q = await byId(t, st, 'sipahi', 'sipahi-q-007259');
          await showQ(t, st, 'sipahi', q, pick: -1);
          await shot(t, n(56, 'match_320'));
        }
        await teardown(t);
      });
    }

    testWidgets('$lang statement question: one line per statement', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      final q = await byId(t, st, 'sipahi', 'sipahi-q-007727');
      await showQ(t, st, 'sipahi', q);
      expect(find.text(lang == 'hi' ? 'थोरियम मोनाज़ाइट रेत से मिलता है।' : 'Thorium is obtained from monazite sand.'), findsOneWidget);
      expect(find.text('4.'), findsOneWidget);
      await shot(t, n(57, 'statement_layout'));
      await teardown(t);
    });

    testWidgets('$lang assertion–reason: labelled lines', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      final q = await byId(t, st, 'daroga', 'daroga-q-003359');
      await showQ(t, st, 'daroga', q);
      expect(find.text(lang == 'hi' ? 'कथन (A)' : 'Assertion (A)'), findsOneWidget);
      expect(find.text(lang == 'hi' ? 'कारण (R)' : 'Reason (R)'), findsOneWidget);
      await shot(t, n(58, 'assertion'));
      await teardown(t);
    });

    testWidgets('$lang back on Home asks before closing; other tabs go Home; test keeps its own guard', (t) async {
      _phone(t);
      final calls = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        calls.add(c.method);
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await settle(t);
      final s = st.s;
      final shell = t.state<HomeShellState>(find.byType(HomeShell));

      // दूसरे टैब पर back → "आज", कोई संवाद नहीं
      shell.setTab(2);
      await settle(t);
      await t.binding.handlePopRoute();
      await settle(t);
      expect(find.text(s.t('exit_q')), findsNothing);
      expect(shell.index, 0);

      // "आज" पर back → पुष्टि; [रुकें] = ऐप चलता रहे
      await t.binding.handlePopRoute();
      await settle(t);
      expect(find.text(s.t('exit_q')), findsOneWidget);
      await shot(t, n(59, 'exit_dialog'));
      await t.tap(find.text(s.t('exit_stay')));
      await settle(t);
      expect(find.text(s.t('exit_q')), findsNothing);
      expect(calls, isNot(contains('SystemNavigator.pop')));

      // फिर back → [बंद करें] = SystemNavigator.pop
      await t.binding.handlePopRoute();
      await settle(t);
      await t.tap(find.text(s.t('exit_close')));
      await settle(t);
      expect(calls, contains('SystemNavigator.pop'));
      calls.clear();

      // टेस्ट चलते हुए back → सिर्फ़ टेस्ट वाला "टेस्ट छोड़ें?" (दोहरा संवाद नहीं)
      late List<Question> qs;
      await t.runAsync(() async => qs = (await st.repo.topicQuestions('sipahi', st.repo.manifestIfLoaded('sipahi')!.topicById['bio-1-1']!)).sublist(0, 3));
      navigatorKey.currentState!.push(page(TestScreen(spec: TestSpec(kind: 'topic', exam: 'sipahi', title: 'x', questions: qs))));
      await settle(t);
      await t.binding.handlePopRoute();
      await settle(t);
      expect(find.text(s.t('leave_test_q')), findsOneWidget);
      expect(find.text(s.t('exit_q')), findsNothing);
      await t.tap(find.text(s.t('leave')));
      await settle(t);
      expect(find.byType(TestScreen), findsNothing);
      expect(find.text(s.t('exit_q')), findsNothing);
      expect(calls, isNot(contains('SystemNavigator.pop')));
      await teardown(t);
    });

    testWidgets('$lang physical + shop (packages)', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, const PhysicalScreen()));
      await shot(t, n(25, 'physical'));
      await t.pumpWidget(app(st, const ShopRoute()));
      await shot(t, n(26, 'shop'));
      await teardown(t);
    });
  }
}
