// v0.3.2 निदेशक-सूची (G H I L M N O P Q): तर्क के unit tests + असली स्क्रीनों पर widget tests + goldens
// (हिंदी/English × 360/320)। goldens: test/goldens/v32/।
// चलाएँ: flutter test test/v032_test.dart   (goldens बदलें: --update-goldens)
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/pro_access.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/engine/paper_access.dart';
import 'package:oprep/engine/study_first.dart';
import 'package:oprep/engine/study_pick.dart';
import 'package:oprep/screens/current_affairs.dart';
import 'package:oprep/screens/home.dart';
import 'package:oprep/screens/launchers.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/onboarding.dart';
import 'package:oprep/screens/papers.dart';
import 'package:oprep/screens/person_sheet.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/study.dart';
import 'package:oprep/screens/study_finder.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show seeded, app, settle, teardown, testNow;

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

void phone(WidgetTester t, {double w = 360, double h = 800}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> pumpN(WidgetTester t, int n, [int ms = 100]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump(Duration(milliseconds: ms));
  }
}

Future<void> shot(WidgetTester t, String name) async {
  await settle(t);
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump();
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/v32/$name.png'));
}

Future<void> tapKey(WidgetTester t, String key, {int pumps = 6}) async {
  final f = find.byKey(ValueKey(key));
  expect(f, findsOneWidget, reason: key);
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await pumpN(t, pumps);
}

/// "खाता" वाला छात्र (username, MemoryDocStore)
Future<AppState> signedUser(WidgetTester t, MemoryDocStore db, {String lang = 'hi'}) async {
  final st = await seeded(t, lang: lang, cloud: (c) => CloudService(store: db, auth: MemoryAuth(nextUid: 'u_me')));
  await t.runAsync(() async {
    expect(await st.cloud.signIn(), isNull);
    expect(await st.cloud.createAccount('aarav_kne'), isNull);
  });
  return st;
}

void main() {
  // गेम-रूप: मेनू के हिस्से खुलते-बंद होते हैं — इन टेस्टों में सारे खुले (हर पंक्ति ढूँढी जा सके)
  setUp(AppDrawer.openAll);
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });

  // ================================================================== तर्क (unit)
  group('G — पहले ये याद कर लें (StudyFirst)', () {
    const avail = {'maths-tables-1-10', 'maths-squares-1-25', 'maths-cubes-1-15', 'maths-frac-pct-basic'};
    test('स्रोत → डेक: ess: स्रोत, item के deckId, गणित-जनरेटर; जो डेक नहीं है वह नहीं', () {
      expect(studyDeckFor('ess:maths-squares-1-25', const {}, avail), 'maths-squares-1-25');
      expect(studyDeckFor('ess:not-here', const {}, avail), isNull);
      expect(studyDeckFor('mix', const {'ess:maths-cubes-1-15'}, avail), 'maths-cubes-1-15');
      expect(studyDeckFor('gym.mul', const {}, avail), 'maths-tables-1-10');
      expect(studyDeckFor('squares.2', const {}, avail), 'maths-squares-1-25');
      expect(studyDeckFor('gym.pct', const {}, avail), 'maths-frac-pct-basic');
      expect(studyDeckFor('roots', const {}, avail), isNull); // maths-sqrt-perfect उपलब्ध नहीं
      expect(studyDeckFor('word_rain', const {}, avail), isNull);
    });
    test('कमज़ोर राउंड: <70% या 3+ timeout; डेक: पिछले 2 दोनों <70%', () {
      expect(StudyFirstRule.weakRound(.69, 0, 10), isTrue);
      expect(StudyFirstRule.weakRound(.7, 0, 10), isFalse);
      expect(StudyFirstRule.weakRound(.9, 3, 10), isTrue);
      expect(StudyFirstRule.weakRound(0, 0, 0), isFalse);
      expect(StudyFirstRule.weakDeck([.5]), isFalse);
      expect(StudyFirstRule.weakDeck([.9, .6, .5]), isTrue);
      expect(StudyFirstRule.weakDeck([.5, .6, .8]), isFalse);
    });
    testWidgets('ArcadeStore: डेक-राउंड याद → weakDecks (और फिर सुधरे तो हटे)', (t) async {
      final st = await seeded(t);
      st.arcade.recordDeckRound('maths-squares-1-25', .5);
      expect(st.arcade.weakDecks, isEmpty);
      st.arcade.recordDeckRound('maths-squares-1-25', .6);
      expect(st.arcade.weakDecks, ['maths-squares-1-25']);
      st.arcade.recordDeckRound('maths-squares-1-25', .9);
      expect(st.arcade.weakDecks, isEmpty);
    });
  });

  group('H — टॉपिक में MCQ/नोट्स न हों', () {
    testWidgets('बिना MCQ वाला टॉपिक: पूरे भाग के ≥10 प्रश्न का रास्ता; बिना नोट्स: पास का टॉपिक', (t) async {
      final st = await seeded(t);
      final m = st.repo.manifestIfLoaded('sipahi')!;
      var noQ = 0, noNotes = 0;
      for (final topic in m.topicById.values) {
        final p = StudyPick(subject: topic.chapter.subject, chapter: topic.chapter, topic: topic, scope: PickScope.topic, tab: 0);
        final fb = fallbackTabs(p);
        if (topic.q == 0) {
          final chQ = topic.chapter.q;
          if (chQ >= minFallbackQ) {
            expect(fb[2]?.chapterQ, chQ, reason: topic.id);
            noQ++;
          } else {
            expect(fb.containsKey(2), isFalse, reason: topic.id);
          }
        } else {
          expect(fb.containsKey(2), isFalse);
        }
        if (!topic.notes) {
          final near = fb[0]?.nearTopic;
          if (near != null) {
            expect(near.notes, isTrue);
            expect(near.chapter, topic.chapter);
            noNotes++;
          }
        } else {
          expect(fb.containsKey(0), isFalse);
        }
      }
      // ईमानदार गिनती (कोई सामग्री गढ़ी नहीं जाती) — रिपोर्ट के लिए
      // ignore: avoid_print
      print('H fallback: sipahi topics without MCQ→chapter $noQ, without notes→nearest $noNotes');
    });
  });

  group('I — पढ़ने का आकार (A− / A+)', () {
    test('सीमाएँ: 10 … 25 (चरण A: 3 और छोटे), डिफ़ॉल्ट 13.5 (v0.3.8: नोट्स 2 नाप छोटे; वन-लाइनर पहले जैसे 17)', () {
      expect(ReadSize.steps.first, 10);
      expect(ReadSize.steps.last, 25);
      expect(ReadSize.steps[ReadSize.defaultIndex], 13.5);
      expect(ReadSize.defaultIndex, 3);
      expect(ReadSize.steps[ReadSize.defaultIndex + ReadSize.oneLinerOffset], 17);
      expect(ReadSize.canSmaller(0), isFalse);
      expect(ReadSize.canBigger(ReadSize.steps.length - 1), isFalse);
      expect(ReadSize.clamp(-5), 0);
      expect(ReadSize.clamp(99), ReadSize.steps.length - 1);
    });
    testWidgets('पहली बार खुलते ही A− काम करे; सीमा पर रुके; सहेजा रहे (फिर खोलने पर वही)', (t) async {
      final st = await seeded(t);
      expect(st.readSize, ReadSize.defaultIndex);
      expect(st.stepReadSize(-1), isTrue);
      expect(st.readScale, closeTo(12 / 17, 1e-9));
      expect(st.oneLinerScale, closeTo(15 / 17, 1e-9));
      for (var i = 0; i < 10; i++) {
        st.stepReadSize(-1);
      }
      expect(st.readSize, 0);
      expect(st.stepReadSize(-1), isFalse);
      for (var i = 0; i < 20; i++) {
        st.stepReadSize(1);
      }
      expect(st.readSize, ReadSize.steps.length - 1);
      st.stepReadSize(-2);
      await t.runAsync(() async {
        st.save();
        await Future<void>.delayed(const Duration(milliseconds: 50));
        final prefs = await SharedPreferences.getInstance();
        final st2 = await AppState.create(repo: st.repo, clock: Clock(testNow), prefs: prefs);
        expect(st2.readSize, ReadSize.steps.length - 3);
      });
    });
  });

  group('M — पेपर: पहले 3 मुफ़्त, बाकी Pro (एक switch)', () {
    test('PaperAccess', () {
      for (var i = 0; i < 3; i++) {
        expect(PaperAccess.alwaysFree(i), isTrue);
        expect(PaperAccess.canOpen(i, trial: false), isTrue);
      }
      expect(PaperAccess.alwaysFree(3), isFalse);
      expect(PaperAccess.canOpen(3, trial: false), isFalse);
      expect(PaperAccess.canOpen(3, trial: false, isPro: true), isTrue);
      expect(PaperAccess.canOpen(9), PaperAccess.trialAllFree);
      expect(PaperAccess.trialAllFree, isTrue, reason: 'अभी ट्रायल: सब खुले');
    });
    testWidgets('पेपर-सूची: हर प्रकार के पहले 3 "मुफ़्त", बाकी "Pro · ट्रायल"; switch बंद → 4था पेपर "Pro में खोलें"', (t) async {
      phone(t);
      final st = await seeded(t);
      late List<MockMeta> all;
      await t.runAsync(() async => all = await st.repo.mocks('sipahi'));
      await t.pumpWidget(app(st, const PapersScreen(exam: 'sipahi')));
      for (var i = 0; i < 40 && find.byType(ListView).evaluate().isEmpty; i++) {
        await pumpN(t, 1);
      }
      Future<void> seek(Finder f) async {
        if (f.evaluate().isNotEmpty) return t.ensureVisible(f);
        final sc = find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first;
        t.state<ScrollableState>(sc).position.jumpTo(0);
        await t.pump();
        await t.scrollUntilVisible(f, 250, scrollable: sc, maxScrolls: 400);
      }

      // मुफ़्त/ट्रायल के निशान केवल Direct में (Play में: test/play_words_test.dart)
      Flavor.debugOverride = Flavor.direct;
      ProAccess.debugEnforce = false; // यहाँ केवल PaperAccess का switch परखा जाता है
      addTearDown(() {
        Flavor.debugOverride = null;
        ProAccess.debugEnforce = null;
      });
      // PR 13: मॉक/PYQ अब खुलने वाली पंक्तियाँ हैं; sipahi के मॉक जनरेटर से आते हैं (सूची में नहीं)
      for (final k in const ['mt_mock_row', 'mt_pyq_row']) {
        final row = find.byKey(ValueKey(k));
        if (row.evaluate().isEmpty) continue;
        await t.ensureVisible(row);
        await t.tap(row);
        await pumpN(t, 3);
      }
      for (final type in [false, true]) { // सूची में पहले PRAHAR, फिर PYQ
        if (!type) continue; // sipahi में मॉक-पंक्ति जनरेटर की है, PRAHAR-सूची की नहीं
        final list = all.where((m) => m.isPyq == type).toList();
        for (var i = 0; i < list.length && i < 5; i++) {
          final k = i < 3 ? 'paper_free_${list[i].id}' : 'paper_pro_${list[i].id}';
          await seek(find.byKey(ValueKey(k)));
          expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
        }
      }
      final fourth = all.where((m) => m.isPyq).elementAt(3);
      expect(find.descendant(of: find.byKey(ValueKey('paper_pro_${fourth.id}')), matching: find.text(st.s.t('paper_pro_trial'))), findsOneWidget);
      PaperAccess.trialAllFree = false;
      try {
        final tile = find.text(fourth.title(st.lang));
        await seek(tile);
        await Scrollable.ensureVisible(t.element(tile), alignment: 0.4);
        await pumpN(t, 3);
        await t.tap(tile);
        await pumpN(t, 6);
        expect(find.text(st.s.t('paper_locked_t')), findsOneWidget);
        expect(find.text(st.s.t('start_paper')), findsNothing);
      } finally {
        PaperAccess.trialAllFree = true;
      }
      await teardown(t);
    });
  });

  group('N — करंट अफ़ेयर्स विषय-filter (feed का अपना tag)', () {
    testWidgets('गिनती, filter, "सभी विषय"; हर वन-लाइनर/MCQ ठीक एक विषय में', (t) async {
      final st = await seeded(t);
      final b = st.feeds.ca;
      expect(b, isNotNull);
      final tags = caTags(b!);
      expect(tags, isNotEmpty);
      expect(tags.fold(0, (a, x) => a + x.$2), b.cards.where((c) => c.tag.isNotEmpty).length);
      for (var i = 1; i < tags.length; i++) {
        expect(tags[i - 1].$2, greaterThanOrEqualTo(tags[i].$2));
      }
      final (top, n) = tags.first;
      expect(caCounts(b, top).cards, n);
      expect(caCounts(b, null).cards, b.cards.length);
      // हर पंक्ति ठीक एक विषय में
      expect(caAllTags(st).fold(0, (a, x) => a + caOneLiners(b, x).length), caOneLiners(b, null).length);
      expect(caAllTags(st).fold(0, (a, x) => a + caQuestions(b, tag: x).length), caQuestions(b).length);
    });
  });

  group('L — परीक्षा-runner (असली CBT जैसा)', () {
    testWidgets('कभी भी "टेस्ट जमा करें" + सार; खंड-टैब; बाद में देखें; पट्टी के रंग; नीचे के बटन', (t) async {
      phone(t);
      final st = await seeded(t);
      late TestSpec spec;
      await t.runAsync(() async {
        final mocks = await st.repo.mocks('sipahi');
        spec = (await Launch.mock(st, 'sipahi', mocks.firstWhere((m) => !m.isPyq)))!;
      });
      expect(spec.examMode, isTrue);
      await t.pumpWidget(app(st, TestScreen(spec: spec)));
      await pumpN(t, 4);
      final ts = t.state<TestScreenState>(find.byType(TestScreen));
      final n = ts.qs.length;
      expect(ts.sections.length, greaterThan(1));
      expect(find.byKey(const ValueKey('palette_strip')), findsOneWidget);
      expect(find.byKey(const ValueKey('palette_btn')), findsOneWidget);
      expect(find.text(st.s.t('next_unanswered')), findsOneWidget);
      // शुरुआत में ही जमा: सार दिखे, "रद्द" से वापस
      await t.tap(find.byKey(const ValueKey('exam_submit')));
      await pumpN(t, 4);
      expect(find.text(st.s.f('submit_summary', {'a': 0, 'u': n, 'r': 0})), findsOneWidget);
      await t.tap(find.text(st.s.t('cancel')));
      await pumpN(t, 4);
      expect(find.byType(TestScreen), findsOneWidget);
      // उत्तर + बाद में देखें
      ts.select(1);
      await t.pump();
      expect(find.text(st.s.t('save_next')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('mark_review')));
      await t.pump();
      expect(ts.stateOf(0), 3);
      await t.tap(find.byKey(const ValueKey('q_next')));
      await t.pump();
      expect(ts.index, 1);
      await t.tap(find.byKey(const ValueKey('mark_review')));
      await t.pump();
      expect(ts.stateOf(1), 2);
      await t.tap(find.byKey(const ValueKey('q_prev')));
      await t.pump();
      expect(ts.index, 0);
      // खंड 2 → उसका पहला बिना-उत्तर प्रश्न
      final sec2 = ts.sections[1].$2;
      ts.goTo(sec2.first);
      ts.select(0);
      await t.pump();
      // 19 दिसं 2026: विषय अब ड्रॉप-डाउन (sec_dd) → नीचे से सूची में sec_i
      await t.tap(find.byKey(const ValueKey('sec_dd')));
      await pumpN(t, 4);
      await t.tap(find.byKey(const ValueKey('sec_0')));
      await pumpN(t, 4);
      expect(ts.index, ts.sections[0].$2[1], reason: 'खंड 1 का पहला बिना-उत्तर (0 का उत्तर दिया जा चुका)');
      await t.tap(find.byKey(const ValueKey('sec_dd')));
      await pumpN(t, 4);
      await t.tap(find.byKey(const ValueKey('sec_1')));
      await pumpN(t, 4);
      expect(ts.index, sec2[1]);
      expect(find.textContaining('1/${sec2.length}'), findsWidgets);
      // पूरी प्रश्न-सूची: खंड-वार, legend
      await t.tap(find.byKey(const ValueKey('palette_btn')));
      await pumpN(t, 6);
      expect(find.byType(PaletteLegend), findsOneWidget);
      Navigator.of(t.element(find.byType(PaletteLegend))).pop();
      await pumpN(t, 4);
      // जमा → परिणाम (negative marking वही)
      await t.tap(find.byKey(const ValueKey('exam_submit')));
      await pumpN(t, 4);
      expect(find.text(st.s.f('submit_summary', {'a': 2, 'u': n - 2, 'r': 2})), findsOneWidget);
      await t.tap(find.text(st.s.t('submit')).last);
      await pumpN(t, 8);
      expect(find.byType(ResultScreen), findsOneWidget);
      await teardown(t);
    });
  });

  group('P — परीक्षा बदलें · मेरी प्रोफ़ाइल · हर टैब पर भाषा', () {
    testWidgets('परीक्षा-बिल्ला: Home, पढ़ाई टैब, मेनू का बिल्ला और मेनू-पंक्ति — चारों से शीट; बदलना + नई जोड़ना', (t) async {
      phone(t);
      final st = await seeded(t);
      st.profile.exams = ['sipahi']; // एक ही परीक्षा हो तब भी बिल्ला दबे (पहले नहीं दबता था)
      await t.pumpWidget(app(st, const HomeShell()));
      await pumpN(t, 6);
      final s = st.s;
      Future<void> openAndPick(String exam) async {
        expect(find.text(s.t('exam_sheet_title')), findsOneWidget);
        expect(find.byKey(const ValueKey('exam_sheet_note')), findsOneWidget);
        for (final e in ['sipahi', 'daroga', 'ntpc', 'sscgd', 'agniveer', 'bssc', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', 'rrb_groupd', 'ntpc_cbt2', 'ssc_mts', 'ssc_cpo', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court', 'nda', 'cds', 'upsc_prelims', 'vidhan_parishad', 'patna_high_court', 'bihar_fireman_homeguard', 'bssc_office_attendant', 'bssc_field_assistant', 'bssc_ldc_welfare', 'ssc_matric', 'ssc_steno']) {
          expect(find.byKey(ValueKey('exam_pick_$e')), findsOneWidget, reason: e);
        }
        await t.ensureVisible(find.byKey(ValueKey('exam_pick_$exam')));
        await t.tap(find.byKey(ValueKey('exam_pick_$exam')));
        await pumpN(t, 6);
        expect(st.exam, exam);
        expect(st.profile.exams, contains(exam));
      }

      // 1) पढ़ाई टैब (v0.3.6: "आज" पर परीक्षा-बिल्ला नहीं — सिर्फ़ काम; बिल्ला पढ़ाई टैब और मेनू में)
      expect(find.byKey(const ValueKey('home_exam_badge')), findsNothing);
      t.state<HomeShellState>(find.byType(HomeShell)).setTab(1);
      await pumpN(t, 6);
      expect(find.byKey(const ValueKey('study_exam_badge')), findsOneWidget);
      await tapKey(t, 'study_exam_badge');
      await openAndPick('daroga');
      expect(find.text(s.f('exam_switched', {'c': st.examName('daroga')})), findsOneWidget);
      await pumpN(t, 30);
      // 2) फिर से पढ़ाई टैब
      await tapKey(t, 'study_exam_badge');
      await openAndPick('ntpc');
      await pumpN(t, 30);
      // 3) मेनू का बिल्ला
      t.state<HomeShellState>(find.byType(HomeShell)).openMenu();
      await pumpN(t, 6);
      await tapKey(t, 'drawer_exam');
      await openAndPick('sipahi');
      await pumpN(t, 30);
      // 4) नीचे की दोहराई पंक्तियाँ ("अपनी परीक्षा बदलें", "मेरी प्रोफ़ाइल") हटीं (समीक्षा 06) — ऊपर का बिल्ला ही रास्ता
      t.state<HomeShellState>(find.byType(HomeShell)).openMenu();
      await pumpN(t, 6);
      // मेनू खुला (ऊपर अब "ग़लतियाँ और सुधार" पंक्ति — पुराना "ग़लतियों की डायरी" शब्द नहीं)
      expect(find.byKey(const ValueKey('drawer_list')), findsOneWidget);
      final drawerScroll = find.descendant(of: find.byKey(const ValueKey('drawer_list')), matching: find.byType(Scrollable)).first;
      await t.scrollUntilVisible(find.text(s.t('dr_settings')), 200, scrollable: drawerScroll);
      expect(find.text(s.t('dr_change_exam')), findsNothing);
      expect(find.text(s.t('dr_profile')), findsNothing);
      expect(s.t('mistake_diary'), 'आपकी ग़लतियों की डायरी');
      await t.scrollUntilVisible(find.byKey(const ValueKey('drawer_exam')), -300, scrollable: drawerScroll);
      await tapKey(t, 'drawer_exam');
      await openAndPick('daroga');
      expect(st.profile.exams.toSet(), {'sipahi', 'daroga', 'ntpc'});
      await teardown(t);
    });

    testWidgets('हिं/EN हर टैब के ऊपर-दाएँ (आज, पढ़ाई, स्टडी रूम, साथी, प्रगति) — 320 पर भी', (t) async {
      phone(t, w: 320);
      final st = await seeded(t);
      await t.pumpWidget(app(st, const HomeShell()));
      await pumpN(t, 6);
      for (var i = 0; i < 5; i++) {
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(i);
        await pumpN(t, 4);
        // 27 दिसं (निदेशक): हर जगह एक ही बटन "हिंदी | English"
        final pill = find.byType(LangDropChip);
        expect(pill, findsOneWidget, reason: 'tab $i');
        final r = t.getRect(pill);
        expect(r.right, lessThanOrEqualTo(320), reason: 'tab $i');
        expect(r.top, lessThan(120), reason: 'tab $i: ऊपर');
        final before = st.lang;
        await t.tap(find.descendant(of: pill, matching: find.byKey(ValueKey('lang_seg_${before == 'hi' ? 'en' : 'hi'}'))));
        await pumpN(t, 3);
        expect(st.lang, before == 'hi' ? 'en' : 'hi', reason: 'tab $i');
        final e = t.takeException();
        expect(e, isNull, reason: 'tab $i (${st.lang}): ${e is FlutterError ? e.diagnostics.map((d) => d.toString()).where((l) => l.contains('file:///')).join(' | ') : e}');
      }
      await teardown(t);
    });

    testWidgets('मेरी प्रोफ़ाइल: अवतार/नाम से खुले; नाम + ज़िला सहेजें; ग़लत लंबाई रोके; username बदले (लिया हुआ नहीं)', (t) async {
      phone(t);
      final db = MemoryDocStore(now: () => testNow);
      db.docs['usernames/rahul_bpsc'] = {'uid': 'u_other'};
      final st = await signedUser(t, db);
      await t.pumpWidget(app(st, const HomeShell()));
      await pumpN(t, 6);
      await tapKey(t, 'home_avatar');
      expect(find.byType(ProfileEditScreen), findsOneWidget);
      expect(find.text(st.s.t('gp_title')), findsOneWidget); // खंड G: बीच में बड़ा "MY PROFILE"
      // खंड G: ऊपर सज्जा की झलक/पट्टियाँ — username और फ़ॉर्म नीचे (scroll)
      await t.scrollUntilVisible(find.byKey(const ValueKey('prof_username')), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text(st.s.t('why_username')), findsOneWidget);
      // लिया हुआ username
      await t.enterText(find.byKey(const ValueKey('prof_username')), 'rahul_bpsc');
      await tapKey(t, 'prof_save');
      expect(find.byType(ProfileEditScreen), findsOneWidget);
      expect(st.cloud.username, 'aarav_kne');
      // नया username + नाम + ज़िला
      await t.enterText(find.byKey(const ValueKey('prof_username')), 'aarav_2026');
      await t.scrollUntilVisible(find.byKey(const ValueKey('pf_name')), 300, scrollable: find.byType(Scrollable).first);
      await t.enterText(find.byKey(const ValueKey('pf_name')), 'आरव सिंह');
      await t.scrollUntilVisible(find.byKey(const ValueKey('pf_district')), 300, scrollable: find.byType(Scrollable).first);
      // v0.3.6: कारण "यह क्यों पूछा?" के पीछे; लेबल पूरे वाक्य में
      expect(find.text(st.s.t('fq_district')), findsOneWidget);
      expect(find.text(st.s.t('why_district')), findsNothing);
      await t.enterText(find.byKey(const ValueKey('pf_district')), 'पूर्णिया');
      await t.runAsync(() async {
        await t.tap(find.byKey(const ValueKey('prof_save')));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await pumpN(t, 8);
      expect(find.byType(ProfileEditScreen), findsNothing);
      expect(st.profile.name, 'आरव सिंह');
      expect(st.profile.district, 'पूर्णिया');
      expect(st.cloud.username, 'aarav_2026');
      expect(db.docs['usernames/aarav_2026']?['uid'], 'u_me');
      expect(db.docs['usernames/aarav_kne'], isNull);
      expect(db.docs['users/u_me']?['username'], 'aarav_2026');
      expect(find.textContaining('आरव सिंह', findRichText: true), findsWidgets); // v0.3.6: "नाम · @username" एक Text.rich
      // मेनू के ऊपर का अवतार/नाम → प्रोफ़ाइल; ग़लत लंबाई
      t.state<HomeShellState>(find.byType(HomeShell)).openMenu();
      await pumpN(t, 6);
      await tapKey(t, 'drawer_profile_head');
      expect(find.byType(ProfileEditScreen), findsOneWidget);
      final h = find.descendant(of: find.byType(ProfileForm), matching: find.byType(TextField)).at(1);
      await t.scrollUntilVisible(find.text(st.s.t('fq_height')), 300, scrollable: find.byType(Scrollable).first);
      await t.enterText(h.evaluate().isEmpty ? find.byType(TextField).at(2) : h, '');
      final hField = find.ancestor(of: find.text(st.s.t('cm')).first, matching: find.byType(TextField));
      await t.enterText(hField.first, '30');
      await t.tap(find.byKey(const ValueKey('prof_save')));
      await pumpN(t, 4);
      expect(find.byType(ProfileEditScreen), findsOneWidget);
      expect(find.text(st.s.t('ob_bad_height')), findsWidgets); // toast + उसी खाने पर (v0.3.6)
      await teardown(t);
    });
  });

  group('Q — करंट अफ़ेयर्स एक विषय (पढ़ाई टैब)', () {
    testWidgets('विषय-सूची में सबसे ऊपर; अंक = भाग, विषय = टॉपिक; खाने → CA स्क्रीन का सही टैब', (t) async {
      phone(t);
      final st = await seeded(t);
      await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: StudyTab()))));
      await pumpN(t, 6);
      // v0.3.6: अलग CA-कार्ड नहीं — विषय-सूची ही रास्ता
      expect(find.byKey(const ValueKey('ca_shortcut')), findsNothing);
      await tapKey(t, 'finder_subject');
      final caRow = find.byKey(const ValueKey('subj_row_ca'));
      expect(caRow, findsOneWidget);
      // सबसे ऊपर
      final rows = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('subj_row_'));
      expect(t.getTopLeft(caRow).dy, lessThanOrEqualTo(rows.evaluate().map((e) => t.getTopLeft(find.byWidget(e.widget)).dy).reduce((a, b) => a < b ? a : b)));
      await t.tap(caRow);
      await pumpN(t, 6);
      expect(FinderSel.fromJson(st.studyFinder['sipahi']).sub, caSubjectId);
      expect(find.byType(CaFinder), findsOneWidget);
      expect(find.text('2. ${st.s.t('pk_ca_issue_l')}'), findsOneWidget);
      expect(find.text('3. ${st.s.t('pk_ca_tag_l')}'), findsOneWidget);
      final b = st.feeds.ca!;
      final (tag, n) = caTags(b).first;
      await tapKey(t, 'finder_topic');
      await tapKey(t, 'ca_tag_$tag');
      expect(st.caTag, tag);
      expect(find.text('$tag ($n)'), findsOneWidget);
      // v0.3.7: MCQ बटन सीधे → CA स्क्रीन का MCQ टैब (चुनाव याद)
      await t.ensureVisible(find.byKey(const ValueKey('ca_tabs')));
      await tapKey(t, 'ca_go_2', pumps: 8);
      expect(FinderSel.fromJson(st.studyFinder['sipahi']).kind, 'mcq');
      expect(find.byType(CurrentAffairsScreen), findsOneWidget);
      expect(t.widget<TabBarView>(find.byType(TabBarView)).controller!.index, 2);
      // वापस: दूसरा विषय चुनें तो सामान्य picker
      Navigator.of(t.element(find.byType(CurrentAffairsScreen))).pop();
      await pumpN(t, 6);
      await tapKey(t, 'finder_subject');
      await tapKey(t, 'subj_row_history');
      expect(find.byType(CaFinder), findsNothing);
      expect(find.byKey(const ValueKey('study_actions')), findsOneWidget);
      // गिनती 1-2-3 दोहराई नहीं
      expect(find.textContaining('1. 1.'), findsNothing);
      expect(find.text(st.s.t('pk_f_subject')), findsOneWidget);
      await teardown(t);
    });
  });

  group('O — लीडरबोर्ड प्रोफ़ाइल-कार्ड (सिर्फ़ सार्वजनिक फ़ील्ड)', () {
    test('PublicProfile सिर्फ़ नियमों वाले फ़ील्ड पढ़ता है', () {
      final p = PublicProfile.from('u_x', {
        'username': 'neha_2026', 'district': 'गया', 'state': 'BR', 'exams': ['sipahi'], 'level': 3, 'earnedCoins': 1200,
        'achievements': ['first_step', 'streak_7', 'not_a_badge'], 'streak': 9, 'email': 'x@y', 'dob': '2006-01-01', 'name': 'Neha',
      });
      expect(p.username, 'neha_2026');
      expect(p.streak, 9);
      expect(p.badges, ['first_step', 'streak_7']);
      expect([p.username, p.district, p.state, ...p.exams, ...p.badges].join(' '), isNot(anyOf(contains('x@y'), contains('Neha'), contains('2006'))));
    });
  });

  // ================================================================== goldens
  group('goldens v0.3.2', () {
    for (final lang in ['hi', 'en']) {
      for (final w in [360.0, 320.0]) {
        final tag = '${lang}_${w.toInt()}';

        testWidgets('$tag exam sheet + profile', (t) async {
          phone(t, w: w);
          final st = await seeded(t, lang: lang);
          await t.pumpWidget(app(st, const HomeShell()));
          await pumpN(t, 6);
          t.state<HomeShellState>(find.byType(HomeShell)).setTab(1);
          await pumpN(t, 6);
          await tapKey(t, 'study_exam_badge');
          await shot(t, '${tag}_exam_sheet');
          Navigator.of(navigatorKey.currentContext!).pop();
          await pumpN(t, 8);
          await teardown(t);
          await t.pumpWidget(app(st, const ProfileEditScreen()));
          await pumpN(t, 6);
          await shot(t, '${tag}_profile');
          await teardown(t);
        });

        testWidgets('$tag tab headers', (t) async {
          phone(t, w: w);
          final st = await seeded(t, lang: lang);
          await t.pumpWidget(app(st, const HomeShell()));
          await pumpN(t, 6);
          const names = ['today', 'study', 'room', 'friends', 'progress'];
          for (var i = 0; i < 5; i++) {
            if (w == 360 && i != 1) continue; // 360 पर पढ़ाई टैब; 320 पर पाँचों
            t.state<HomeShellState>(find.byType(HomeShell)).setTab(i);
            await pumpN(t, 6);
            await shot(t, '${tag}_tab_${names[i]}');
          }
          await teardown(t);
        });

        testWidgets('$tag study tab — topic card notes / MCQ, CA subject', (t) async {
          phone(t, w: w);
          final st = await seeded(t, lang: lang);
          st.setStudyFinder('sipahi', const FinderSel(sub: 'bio', chapter: 'bio-1', topic: 'bio-1-1', kind: 'notes').toJson());
          await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: StudyTab()))));
          await pumpN(t, 6);
          await t.ensureVisible(find.byKey(const ValueKey('study_actions')));
          await t.pump();
          await shot(t, '${tag}_study_notes');
          // v0.3.8: MCQ सीधे खेल की "MCQ टेस्ट" खिड़की खोलता है (उसके goldens oprep_arcade में)
          st.setStudyFinder('sipahi', const FinderSel(sub: caSubjectId).toJson());
          await pumpN(t, 4);
          await t.ensureVisible(find.byKey(const ValueKey('ca_tabs')));
          await t.pump();
          await shot(t, '${tag}_study_ca');
          await teardown(t);
        });

        testWidgets('$tag exam runner (CBT)', (t) async {
          phone(t, w: w);
          final st = await seeded(t, lang: lang);
          late TestSpec spec;
          await t.runAsync(() async {
            final mocks = await st.repo.mocks('sipahi');
            spec = (await Launch.mock(st, 'sipahi', mocks.firstWhere((m) => !m.isPyq)))!;
          });
          await t.pumpWidget(app(st, TestScreen(spec: TestSpec(
              kind: spec.kind, exam: spec.exam, title: spec.title, questions: spec.questions, examMode: true, durationSec: spec.durationSec,
              perCorrect: spec.perCorrect, perWrong: spec.perWrong, ref: spec.ref, attemptId: 'golden'))));
          await pumpN(t, 4);
          final ts = t.state<TestScreenState>(find.byType(TestScreen));
          for (final i in [0, 1, 2, 4, 5]) {
            ts.goTo(i);
            ts.select(i % 4);
          }
          ts.goTo(3);
          ts.toggleReview();
          ts.goTo(2);
          ts.toggleReview();
          ts.goTo(3);
          await pumpN(t, 3);
          await shot(t, '${tag}_exam_runner');
          if (w == 360) {
            await t.tap(find.byKey(const ValueKey('exam_submit')));
            await pumpN(t, 4);
            await shot(t, '${tag}_exam_submit');
            await t.tap(find.text(st.s.t('cancel')));
            await pumpN(t, 4);
            await t.tap(find.byKey(const ValueKey('palette_btn')));
            await pumpN(t, 6);
            await shot(t, '${tag}_exam_palette');
          }
          await teardown(t);
        });

        testWidgets('$tag current affairs (subject dropdown)', (t) async {
          phone(t, w: w);
          final st = await seeded(t, lang: lang);
          st.setCaTag(caTags(st.feeds.ca!).first.$1);
          await t.pumpWidget(app(st, const CurrentAffairsScreen()));
          await pumpN(t, 6);
          await shot(t, '${tag}_ca');
          await teardown(t);
        });

        testWidgets('$tag notes A− / A+', (t) async {
          phone(t, w: w);
          final st = await seeded(t, lang: lang);
          final topic = st.repo.manifestIfLoaded('sipahi')!.topicById['bio-1-1']!;
          await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: topic)));
          await pumpN(t, 8);
          await t.tap(find.byKey(const ValueKey('read_smaller')));
          await pumpN(t, 20);
          expect(st.readSize, ReadSize.defaultIndex - 1, reason: 'एक नाप छोटा');
          await shot(t, '${tag}_notes_small');
          for (var i = 0; i < 5; i++) {
            await t.tap(find.byKey(const ValueKey('read_bigger')));
            await pumpN(t, 2);
          }
          await pumpN(t, 20);
          await shot(t, '${tag}_notes_big');
          await teardown(t);
        });

        testWidgets('$tag person card: top-3, ordinary, me', (t) async {
          phone(t, w: w);
          final db = MemoryDocStore(now: () => testNow);
          final st = await signedUser(t, db, lang: lang);
          await t.pumpWidget(app(st, const Scaffold(body: SizedBox())));
          await pumpN(t, 2);
          final kinds = <String, PersonData>{
            'top3': PersonData(
              profile: PublicProfile(uid: 'u_top', username: 'priya_sipahi', district: lang == 'hi' ? 'गया' : 'Gaya', state: 'BR', exams: const ['sipahi'], level: 6, earned: 8420, streak: 21,
                  badges: const ['first_step', 'hours_10', 'hours_50', 'streak_3', 'streak_7', 'notes_10', 'mcq_100']),
              rank: 1, weekCoins: 1260, myRank: 14, myWeekCoins: 1000),
            'ordinary': PersonData(
              profile: PublicProfile(uid: 'u_ord', username: 'rohit_x', district: lang == 'hi' ? 'दरभंगा' : 'Darbhanga', state: 'BR', exams: const ['sipahi', 'daroga'], level: 2, earned: 940, streak: 3,
                  badges: const ['first_step', 'streak_3']),
              rank: 22, weekCoins: 960, myRank: 14, myWeekCoins: 1000),
            'me': PersonData(
              profile: PublicProfile(uid: 'u_me', username: 'aarav_kne', district: lang == 'hi' ? 'किशनगंज' : 'Kishanganj', state: 'BR', exams: const ['sipahi'], level: 3, earned: 2100, streak: 5,
                  badges: const ['first_step', 'hours_10', 'streak_3']),
              rank: 14, weekCoins: 1000, myRank: 14, myWeekCoins: 1000),
          };
          for (final e in kinds.entries) {
            showPersonSheet(navigatorKey.currentContext!, uid: e.value.profile.uid, data: e.value);
            await pumpN(t, 8);
            if (e.key == 'me') expect(find.byKey(const ValueKey('ps_me')), findsOneWidget);
            if (e.key == 'top3') expect(find.byKey(const ValueKey('ps_rank')), findsOneWidget);
            if (e.key == 'ordinary') {
              expect(find.text(st.s.f('ps_cmp_ahead', {'n': 40})), findsOneWidget);
            }
            await shot(t, '${tag}_person_${e.key}');
            Navigator.of(navigatorKey.currentContext!).pop();
            await pumpN(t, 6);
          }
          await teardown(t);
        });
      }
    }
  });
}

