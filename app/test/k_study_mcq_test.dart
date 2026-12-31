// दौर 2 (निदेशक, 19–20 दिसं, APK v0.5.1+20) — पढ़ाई टैब (स्टडी एरिया) + पूरे ऐप का एक साझा MCQ-सेटअप/खेल-प्रवाह।
//
// बग (दरोगा/NTPC/SSC GD पर पढ़ाई टैब में केवल घूमता चक्र): असली कारण — study.dart का `FutureBuilder` केवल
// `if (!snap.hasData) return Loading()` करता था; manifest न खुले (v0.5.0 APK में उस परीक्षा की फ़ाइल ही नहीं थी, या टूटी/देरी)
// तो त्रुटि की कोई शाखा नहीं → चक्र अनंत। ऊपर से NTPC/SSC GD (0 अध्याय) में भाग/टॉपिक बटन बनते ही नहीं थे, दरोगा (1 अध्याय) में
// "भाग" छिपता था, अग्निवीर में पूरा ढाँचा ही नहीं। ये टेस्ट पुराने कोड पर fail होते: (1) टूटी फ़ाइल पर `study_error` नहीं मिलता
// (अनंत Loading), (2) NTPC/SSC GD/अग्निवीर में finder_part/finder_topic/study_go_* नहीं मिलते।
//
// PNG: flutter test --update-goldens test/k_study_mcq_test.dart → test/goldens/k/
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/engine/qfilter.dart' show countFor;
import 'package:oprep/engine/study_pick.dart';
import 'package:oprep/main.dart';
import 'package:oprep/screens/alfa_soon.dart';
import 'package:oprep/screens/mcq_setup.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/study.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/topic_picker.dart' show openStudyKind, ActionStrip;
import 'package:oprep/screens/study_finder.dart' show FinderSel;
import 'package:oprep/screens/notes.dart' show NotesScreen;
import 'package:oprep/screens/oneliners.dart' show OneLinersScreen;
import 'package:oprep_arcade/oprep_arcade.dart' show PracticeStartPage, McqCountdown, DrillPlayPage;
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show seeded, app, settle, teardown;
import 'support/test_fonts.dart';

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
  await loadAppFonts(); // समीक्षा 13: सारे ऐप-फ़ॉन्ट (□ न आए)
}

void _phone(WidgetTester t, {double w = 360, double h = 640}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _wait(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await settle(t);
  }
}

Future<void> _shot(WidgetTester t, String name) async {
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/k/$name.png'));
}

/// खेल/सेटअप-पन्ना बंद → सत्र दर्ज (टाइमर ख़त्म)
Future<void> _end(WidgetTester t) async {
  navigatorKey.currentState?.popUntil((r) => r.isFirst);
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 500));
  }
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
}

/// पहली बार manifest माँगने पर फेल (पुराने APK जैसा: फ़ाइल नहीं) — फिर ठीक
class _FlakySource implements ContentSource {
  _FlakySource(this.failPath);
  final String failPath;
  bool fail = true;
  @override
  bool get isLocal => true;
  @override
  Future<Uint8List> load(String path) {
    if (fail && path == failPath) throw FlutterError('Unable to load asset: $path');
    return const AssetContentSource().load(path);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });

  // ---- (1) हर परीक्षा × hi360/hi320/en360: वही पूरा लेआउट
  for (final (lang, w, tag) in [('hi', 360.0, 'hi360'), ('hi', 320.0, 'hi320'), ('en', 360.0, 'en360')]) {
    for (final exam in allExams) {
      testWidgets('पढ़ाई टैब पूरा लेआउट: $exam $tag', (t) async {
        _phone(t, w: w, h: 800);
        final st = await seeded(t, lang: lang);
        st.profile.exams = [...allExams];
        st.currentExam = exam;
        if (st.examAvailable(exam)) await t.runAsync(() => st.repo.manifest(exam));
        await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
        await settle(t);
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(1);
        await _wait(t);
        expect(find.byKey(const ValueKey('study_loading')), findsNothing, reason: 'चक्र अनंत न घूमे');
        expect(find.byKey(const ValueKey('study_error')), findsNothing);
        for (final k in ['finder_subject', 'finder_part', 'finder_topic', 'study_go_notes', 'study_go_ol', 'study_go_mcq', 'study_papers', 'study_pyq', 'study_diary']) {
          expect(find.byKey(ValueKey(k)), findsOneWidget, reason: '$exam: $k ग़ायब');
        }
        // खंड K: पट्टी केवल तब, जब चुने टॉपिक के लिए सच में कोई नोट्स नहीं (अपना/मास्टर NCERT/पास वाला) — हर परीक्षा के
        // पहले टॉपिक में अब NCERT मास्टर नोट्स हैं, इसलिए पट्टी नहीं और "नोट्स पढ़ें" चालू
        final m = st.repo.manifestIfLoaded(exam)!;
        final p = FinderSel.fromJson(st.studyFinder[exam]).resolve(m);
        final hasNotes = enabledTabs(p).contains(0) || fallbackTabs(p).containsKey(0);
        expect(find.byKey(const ValueKey('alfa_soon_strip')), hasNotes ? findsNothing : findsOneWidget, reason: '$exam: "ALFA नोट्स जल्द" पट्टी');
        // वन-लाइनर और MCQ हमेशा चालू; नोट्स धुँधला केवल अपवाद में (जैसे SSC GD का पहला विषय तर्कशक्ति — NCERT नहीं) और तब
        // ऊपर साफ़ कारण-पंक्ति
        expect(t.widget<ActionStrip>(find.byKey(const ValueKey('study_go_notes'))).enabled, hasNotes, reason: '$exam: नोट्स');
        for (final k in ['study_go_ol', 'study_go_mcq']) {
          expect(t.widget<ActionStrip>(find.byKey(ValueKey(k))).enabled, isTrue, reason: '$exam: $k धुँधला');
        }
        if (!hasNotes) expect(find.text(st.s.t(alfaSoonKey(m, 0, pick: p))), findsOneWidget, reason: '$exam: कारण-पंक्ति');
        await _shot(t, 'study_${exam}_$tag');
        expect(t.takeException(), isNull, reason: 'overflow नहीं');
        await teardown(t);
      });
    }
  }

  // ---- (2) तीन स्थितियाँ: टूटी फ़ाइल → त्रुटि + "दोबारा कोशिश" → ठीक
  testWidgets('पढ़ाई टैब: manifest न खुले → त्रुटि + दोबारा कोशिश (अनंत चक्र नहीं)', (t) async {
    _phone(t, h: 800);
    late AppState st;
    final src = _FlakySource('daroga/manifest.json.gz');
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      st = await AppState.create(repo: ContentRepo(src, decoder: syncDecoder));
      st.onboarded = true;
      st.lang = 'hi';
      st.profile.name = 'आरव';
      st.profile.exams = ['daroga'];
      st.currentExam = 'daroga';
      st.streakCelebrated = 1000;
    });
    await t.pumpWidget(app(st, Scaffold(body: ListView(children: [StudyBody(exam: 'daroga')]))));
    await _wait(t);
    expect(find.byKey(const ValueKey('study_loading')), findsNothing);
    expect(find.byKey(const ValueKey('study_error')), findsOneWidget);
    expect(find.text(st.s.t('kq_load_err_t')), findsOneWidget);
    await _shot(t, 'study_error_hi360');
    src.fail = false;
    await t.tap(find.byKey(const ValueKey('study_retry_load')));
    await _wait(t);
    expect(find.byKey(const ValueKey('study_error')), findsNothing);
    expect(find.byKey(const ValueKey('finder_topic')), findsOneWidget);
    await teardown(t);
  });

  // ---- (3) NTPC: साइड-पैनल/मिशन का "स्टडी नोट्स" / "वन-लाइनर" — खंड K से सीधे NCERT नोट्स-रीडर / वन-लाइनर (पहले "जल्द" पन्ना)
  testWidgets('NTPC: स्टडी नोट्स / वन-लाइनर → सीधे नोट्स (NCERT) और वन-लाइनर', (t) async {
    _phone(t, h: 800);
    final st = await seeded(t);
    st.profile.exams = [...allExams];
    st.currentExam = 'ntpc';
    await t.runAsync(() => st.repo.manifest('ntpc'));
    await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
    await settle(t);
    final shell = t.state<HomeShellState>(find.byType(HomeShell));
    openStudyKind(shell.context, 0);
    await _wait(t);
    expect(find.byType(AlfaSoonScreen), findsNothing);
    expect(find.byType(NotesScreen), findsOneWidget);
    navigatorKey.currentState!.pop();
    await _wait(t);
    openStudyKind(shell.context, 1);
    await _wait(t);
    expect(find.byType(AlfaSoonScreen), findsNothing);
    expect(find.byType(OneLinersScreen), findsOneWidget);
    await teardown(t);
  });

  // ---- (4) साझा MCQ-सेटअप: विषय/टॉपिक → प्रकार → गिनती → स्टार्ट → 3-2-1 → रेन (प्रश्न नीचे)
  for (final (lang, w, tag) in [('hi', 360.0, 'hi360'), ('hi', 320.0, 'hi320'), ('en', 360.0, 'en360')]) {
    testWidgets('साझा MCQ-सेटअप (दरोगा, इतिहास) $tag', (t) async {
      _phone(t, w: w, h: 800);
      final st = await seeded(t, lang: lang);
      st.currentExam = 'daroga';
      late Manifest m;
      await t.runAsync(() async => m = await st.repo.manifest('daroga'));
      final pick = StudyPick(subject: m.subject('history')!, scope: PickScope.subject, tab: 2);
      await t.pumpWidget(app(st, Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => openMcqSetup(c, McqSetup.scope('daroga', pick)), child: const Text('go')))))));
      await t.tap(find.text('go'));
      await _wait(t, 10);
      expect(find.byType(PracticeStartPage), findsOneWidget);
      // (1) विषय + टॉपिक बटन
      expect(find.byKey(const ValueKey('mcq_scope_subject')), findsOneWidget);
      expect(find.byKey(const ValueKey('mcq_scope_topic')), findsOneWidget);
      // (2) सब मिक्स + 8 प्रकार, हर एक अपनी पंक्ति; चित्र-आधारित (कोई प्रश्न नहीं) फीका "जल्द", ग़ायब नहीं
      expect(find.byKey(const ValueKey('mcq_type_mix')), findsOneWidget);
      for (final q in kCommissionQTypes) {
        await t.scrollUntilVisible(find.byKey(ValueKey('mcq_type_$q')), 80, scrollable: find.descendant(of: find.byKey(const ValueKey('mcq_setup_list')), matching: find.byType(Scrollable)).first);
        expect(find.byKey(ValueKey('mcq_type_$q')), findsOneWidget, reason: q);
      }
      expect(find.descendant(of: find.byKey(const ValueKey('mcq_type_picture')), matching: find.text(lang == 'hi' ? 'जल्द' : 'Soon')), findsOneWidget);
      // कठिनाई कहीं नहीं
      expect(find.byKey(const ValueKey('mcq_level_box')), findsNothing);
      await t.scrollUntilVisible(find.byKey(const ValueKey('mcq_scope_subject')), -200, scrollable: find.descendant(of: find.byKey(const ValueKey('mcq_setup_list')), matching: find.byType(Scrollable)).first);
      await _shot(t, 'mcq_setup_$tag');
      // प्रकार चुनें → गिनती उसी प्रकार की
      final avail0 = (t.widget<Text>(find.byKey(const ValueKey('pr_count_avail')))).data;
      await t.scrollUntilVisible(find.byKey(const ValueKey('mcq_type_sequence')), 80, scrollable: find.descendant(of: find.byKey(const ValueKey('mcq_setup_list')), matching: find.byType(Scrollable)).first);
      await t.tap(find.byKey(const ValueKey('mcq_type_sequence')));
      await settle(t);
      final avail1 = (t.widget<Text>(find.byKey(const ValueKey('pr_count_avail')))).data;
      expect(avail1, isNot(avail0), reason: 'प्रकार बदलते ही उपलब्ध गिनती बदले');
      if (tag == 'hi360') {
        // स्टार्ट → पूरी स्क्रीन 3-2-1 → खेल (प्रश्न नीचे, विकल्प ऊपर से)
        await t.tap(find.byKey(const ValueKey('mcq_type_sequence')));
        await settle(t);
        await t.tap(find.byKey(const ValueKey('pr_start')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 200));
        expect(find.byType(McqCountdown), findsOneWidget);
        expect(find.byKey(const ValueKey('mcq_countdown_3')), findsOneWidget);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/k/mcq_countdown_hi360.png'));
        await t.pump(const Duration(milliseconds: 800));
        expect(find.byKey(const ValueKey('mcq_countdown_2')), findsOneWidget);
        await t.pump(const Duration(milliseconds: 1600));
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.byType(DrillPlayPage), findsOneWidget);
        expect(find.byType(McqCountdown), findsNothing);
        final rain = t.getRect(find.byKey(const ValueKey('rain_area')));
        final q = t.getRect(find.byKey(const ValueKey('dq_strip')));
        expect(q.top, greaterThan(rain.top + rain.height / 2), reason: 'प्रश्न नीचे, विकल्प ऊपर');
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/k/mcq_game_hi360.png'));
        navigatorKey.currentState!.popUntil((r) => r.isFirst);
        await t.pump(const Duration(milliseconds: 300));
      }
      await _end(t);
    });
  }

  // ---- (5) ग़लतियाँ-रूप: जिस प्रकार में ग़लती नहीं की वह फीका "इसमें आपने ग़लती नहीं की"
  testWidgets('MCQ-सेटअप ग़लतियाँ-रूप: बिना ग़लती वाले प्रकार फीके', (t) async {
    _phone(t, h: 800);
    final st = await seeded(t);
    // seed: सिपाही में कुछ ग़लतियाँ (bio/history — अधिकतर सीधे प्रश्न)
    expect(st.progress.openMistakes('sipahi'), isNotEmpty);
    await t.pumpWidget(app(st, Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => openMcqSetup(c, McqSetup.mistakes('sipahi'), pageTitle: st.s.t('mk_page_title')), child: const Text('go')))))));
    await t.tap(find.text('go'));
    await _wait(t, 10);
    expect(find.byKey(const ValueKey('mcq_types_box')), findsOneWidget);
    expect(find.byKey(const ValueKey('mcq_scope')), findsNothing, reason: 'ग़लतियाँ-रूप में विषय/टॉपिक नहीं');
    expect(find.text(st.s.t('mk_page_title')), findsWidgets);
    expect(find.text('इसमें आपने ग़लती नहीं की'), findsWidgets);
    await _shot(t, 'mcq_setup_mistakes_hi360');
    await _end(t);
  });

  // ---- (6) PYQ (समीक्षा 13 🟠9): बीच की शीट नहीं — PYQ छूते ही सीधे साझा सेटअप ("सब विषयों से मिला-जुला" चुना);
  // दूसरा विकल्प उसी पन्ने का "विषय ▾" (सूची: मिला-जुला + PYQ वाले विषय) → उसी विषय का सेटअप। पुराने कोड पर fail:
  // पहले नीचे से शीट (kq_pyq_chooser) उठती थी और PracticeStartPage नहीं खुलता था।
  for (final (lang, tag) in [('hi', 'hi360'), ('en', 'en360')]) {
    testWidgets('PYQ → सीधे साझा सेटअप (शीट नहीं), विषय ▾ से एक विषय $tag', (t) async {
      _phone(t, h: 800);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => showPyqPicker(c, 'daroga'), child: const Text('go')))))));
      await t.runAsync(() => st.repo.manifest('daroga'));
      await t.tap(find.text('go'));
      await _wait(t, 10);
      expect(find.byKey(const ValueKey('kq_pyq_chooser')), findsNothing, reason: 'बीच की शीट नहीं');
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(PracticeStartPage), findsOneWidget);
      expect(find.byKey(const ValueKey('mcq_scope_subject')), findsOneWidget);
      expect(find.byKey(const ValueKey('mcq_scope_topic')), findsNothing);
      expect(find.text(st.s.t('pyq_mix')), findsWidgets, reason: 'पहले से "सब विषयों से मिला-जुला"');
      await _shot(t, 'pyq_setup_$tag');
      // दूसरा विकल्प: विषय ▾ → सूची (मिला-जुला + विषय)
      await t.tap(find.byKey(const ValueKey('mcq_scope_subject')));
      await _wait(t);
      expect(find.byKey(const ValueKey('kq_subj_mix')), findsOneWidget);
      final m = st.repo.manifestIfLoaded('daroga')!;
      final sub = m.subjects.firstWhere((x) => countFor(x.pyc) > 0);
      await _shot(t, 'pyq_subjects_$tag');
      await t.tap(find.byKey(ValueKey('kq_subj_${sub.id}')));
      await _wait(t, 10);
      expect(find.byType(PracticeStartPage), findsOneWidget);
      expect(find.text(sub.name(lang)), findsWidgets);
      await _shot(t, 'pyq_setup_subject_$tag');
      await _end(t);
    });
  }
}
