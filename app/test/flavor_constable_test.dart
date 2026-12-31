// सिपाही-ऐप (Android flavor "constable", in.oprep.constable — निदेशक 3 दिसंबर 2026): सिर्फ़ बिहार पुलिस सिपाही।
// परीक्षा चुनने/बदलने का कोई विकल्प कहीं नहीं — onboarding में परीक्षा-चरण नहीं (चरण-गिनती घटती है), मेनू/पढ़ाई टैब का
// बिल्ला दबाने लायक़ नहीं, "अपनी परीक्षा बदलें" नहीं, सेटिंग/प्रोफ़ाइल में परीक्षाएँ नहीं, नौकरी-जानकारी/सिलेबस में सिर्फ़ सिपाही।
// (Flavor.debugOverride से; बाकी सारे tests मुख्य ऐप "oprep" पर चलते हैं।)
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/live_logic.dart';
import 'package:oprep/cloud/live_service.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/data/job_info_data.dart';
import 'package:oprep/engine/eligibility.dart';
import 'package:oprep/main.dart';
import 'package:oprep/screens/about.dart';
import 'package:oprep/screens/eligibility.dart';
import 'package:oprep/screens/home.dart';
import 'package:oprep/screens/job_info.dart';
import 'package:oprep/screens/onboarding.dart';
import 'package:oprep/screens/settings.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/splash.dart';
import 'package:oprep/screens/study.dart';
import 'package:oprep/screens/syllabus.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/common.dart';

import 'screens_test.dart' show seeded, app, settle, teardown;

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

void _phone(WidgetTester t, {double w = 360, double h = 800}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _shot(WidgetTester t, String name) async {
  await settle(t);
  expect(t.takeException(), isNull, reason: 'no overflow in $name');
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/constable/$name.png'));
}

Future<void> _drawer(WidgetTester t, AppState st) async {
  await t.pumpWidget(app(st, Scaffold(drawer: const SizedBox(width: 288, child: AppDrawer()), body: const SizedBox())));
  await settle(t);
  t.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
  await settle(t);
}

/// सिपाही-ऐप में भी पुरानी (cloud से लौटी) प्रोफ़ाइल में दूसरी परीक्षाएँ हो सकती हैं — उसी से शुरू करें
Profile _adult() => Profile()
  ..name = 'आरव कुमार'
  ..dob = '2005-06-15'
  ..gender = 'M'
  ..category = 'BC'
  ..domicile = 'BR'
  ..education = '12'
  ..exams = ['sipahi', 'daroga', 'ntpc']
  ..createdAt = '2026-11-28';

void main() {
  // गेम-रूप: मेनू के हिस्से खुलते-बंद होते हैं — इन टेस्टों में सारे खुले (हर पंक्ति ढूँढी जा सके)
  setUp(AppDrawer.openAll);
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });
  setUp(() => Flavor.debugOverride = Flavor.constable);
  tearDown(() => Flavor.debugOverride = null);

  test('रूप: default मुख्य ऐप; override से सिपाही-ऐप', () {
    Flavor.debugOverride = null;
    expect(Flavor.name, Flavor.oprep);
    expect(Flavor.isConstable, isFalse);
    expect(Flavor.lockedExam, isNull);
    expect(appExams, allExams);
    expect(Flavor.packageId, 'in.oprep.app');
    Flavor.debugOverride = Flavor.constable;
    expect(Flavor.isConstable, isTrue);
    expect(Flavor.lockedExam, 'sipahi');
    expect(appExams, ['sipahi']);
    expect(Flavor.packageId, 'in.oprep.constable');
  });

  testWidgets('AppState: परीक्षा हमेशा सिपाही — setExam/updateProfile/दूसरी परीक्षा "उपलब्ध" नहीं', (t) async {
    final st = await seeded(t, onboarded: false, profile: _adult());
    expect(st.exam, 'sipahi');
    st.setExam('daroga');
    expect(st.exam, 'sipahi');
    expect(st.currentExam, isNot('daroga'));
    st.updateProfile(_adult());
    expect(st.profile.exams, ['sipahi']);
    expect(st.currentExam, 'sipahi');
    expect(st.examAvailable('sipahi'), isTrue);
    for (final e in ['daroga', 'ntpc', 'sscgd', 'agniveer', 'bssc', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', 'rrb_groupd', 'ntpc_cbt2', 'ssc_mts', 'ssc_cpo', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court', 'nda', 'cds', 'upsc_prelims', 'vidhan_parishad', 'patna_high_court', 'bihar_fireman_homeguard', 'bssc_office_attendant', 'bssc_field_assistant', 'bssc_ldc_welfare', 'ssc_matric', 'ssc_steno']) {
      expect(st.examAvailable(e), isFalse, reason: e);
    }
    // मुख्य-ऐप वाले मित्र का दरोगा MCQ मैच: "प्रश्न इस फ़ोन में नहीं" (कोई crash नहीं)
    const m = LiveMatch(
        id: 'm1', a: 'u1', b: 'u2', an: 'a', bn: 'b', kind: LiveKind.mcq, title: 'x', exam: 'daroga', ref: 'x', att: 'a1', seed: 1, n: 1, ids: ['history/q1']);
    expect(await t.runAsync(() => loadLiveQuestions(st, m)), isNull);
    // योग्यता सिर्फ़ सिपाही के नियमों से
    final rs = (await t.runAsync(() => eligibilityFor(st, st.profile)))!;
    final sipahi = (await t.runAsync(() => st.repo.info('sipahi')))!;
    expect(rs, isNotEmpty);
    expect([for (final r in rs) r.id], [for (final r in evaluateAll(sipahi.eligibility, st.profile)) r.id]);
    await teardown(t);
  });

  for (final lang in ['hi', 'en']) {
    testWidgets('$lang onboarding: पहले भाषा (1/4), फिर परीक्षा-चरण नहीं, सीधे जानकारी (2/4) + भाषा + सिपाही-बिल्ला', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang, onboarded: false, profile: Profile()..dob = '2005-06-15');
      await t.pumpWidget(app(st, const OnboardingFlow()));
      await settle(t);
      final s = st.s;
      // (4 दिसंबर 2026) सबसे पहले "अपनी भाषा चुनें / Choose your language"
      expect(find.byKey(const ValueKey('ob_lang_box')), findsOneWidget);
      expect(find.text('${s.f('ob_step', {'n': 1, 't': 4})} · ${s.t('ob_sn_5')}'), findsOneWidget);
      await t.tap(find.byKey(ValueKey('ob_lang_$lang')));
      await settle(t);
      expect(find.byKey(const ValueKey('ob_lang_box')), findsNothing);
      expect(find.byKey(const ValueKey('ob_exam_box')), findsNothing);
      expect(find.text(s.t('ob_exam_q')), findsNothing);
      expect(find.text('${s.f('ob_step', {'n': 2, 't': 4})} · ${s.t('ob_sn_1')}'), findsOneWidget);
      expect(find.byKey(const ValueKey('ob_brand_lang')), findsOneWidget);
      expect(find.byKey(const ValueKey('ob_locked_exam')), findsOneWidget);
      expect(find.text(s.t('exam_sipahi')), findsOneWidget);
      for (final e in ['daroga', 'ntpc', 'sscgd', 'agniveer', 'bssc', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', 'rrb_groupd', 'ntpc_cbt2', 'ssc_mts', 'ssc_cpo', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court', 'nda', 'cds', 'upsc_prelims', 'vidhan_parishad', 'patna_high_court', 'bihar_fireman_homeguard', 'bssc_office_attendant', 'bssc_field_assistant', 'bssc_ldc_welfare', 'ssc_matric', 'ssc_steno']) {
        expect(find.text(s.t('exam_$e')), findsNothing);
      }
      // पहले चरण पर पीछे जाने का तीर नहीं (परीक्षा-चरण है ही नहीं)
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
      // भाषा यहीं बदलती है
      await t.tap(find.text(lang == 'hi' ? 'English' : 'हिंदी'));
      await settle(t);
      expect(st.lang, lang == 'hi' ? 'en' : 'hi');
      st.setLang(lang);
      await settle(t);
      await _shot(t, '${lang}_onboarding_first');
      await teardown(t);
    });
  }

  testWidgets('onboarding: 18 से कम = 5 चरण (भाषा 1 · अनुमति 3/5)', (t) async {
    _phone(t);
    final st = await seeded(t, onboarded: false, profile: Profile()
      ..name = 'रिया'
      ..dob = '2010-02-01'
      ..gender = 'F');
    await t.pumpWidget(app(st, const OnboardingFlow(startStep: 2)));
    await settle(t);
    expect(find.text('${st.s.f('ob_step', {'n': 3, 't': 5})} · ${st.s.t('ob_sn_2')}'), findsOneWidget);
    // startStep 0 माँगा जाए तो भी परीक्षा-चरण नहीं
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app(st, const OnboardingFlow(startStep: 0)));
    await settle(t);
    expect(find.byKey(const ValueKey('ob_exam_box')), findsNothing);
    expect(find.byKey(const ValueKey('pf_sec_about')), findsOneWidget);
    await teardown(t);
  });

  testWidgets('onboarding का अंत: परीक्षा = सिर्फ़ सिपाही', (t) async {
    _phone(t);
    final st = await seeded(t, onboarded: false, profile: _adult()..exams = ['daroga']);
    await t.pumpWidget(app(st, const OnboardingFlow(startStep: 4)));
    await settle(t);
    // वयस्क: भाषा 1 · जानकारी 2 · स्तर 3 · परिणाम 4
    expect(find.text('${st.s.f('ob_step', {'n': 3, 't': 4})} · ${st.s.t('ob_sn_4')}'), findsOneWidget);
    final flow = t.state<OnboardingFlowState>(find.byType(OnboardingFlow));
    flow.draft.level = 'beginner';
    flow.go(3);
    await t.runAsync(() => eligibilityFor(st, flow.draft));
    await settle(t);
    expect(find.text('${st.s.f('ob_step', {'n': 4, 't': 4})} · ${st.s.t('ob_sn_3')}'), findsOneWidget);
    await t.tap(find.text(st.s.t('ob_start')));
    await settle(t);
    expect(st.onboarded, isTrue);
    expect(st.profile.exams, ['sipahi']);
    expect(st.exam, 'sipahi');
    await teardown(t);
  });

  testWidgets('मेनू: "अपनी परीक्षा बदलें" नहीं; बिल्ला सिर्फ़ नाम (दबाने पर कुछ नहीं)', (t) async {
    _phone(t, h: 1600);
    final st = await seeded(t);
    st.updateProfile(st.profile);
    await _drawer(t, st);
    final s = st.s;
    final drawerScroll = find.descendant(of: find.byKey(const ValueKey('drawer_list')), matching: find.byType(Scrollable)).first;
    await t.scrollUntilVisible(find.byKey(const ValueKey('dr_settings')), 200, scrollable: drawerScroll);
    expect(find.byKey(const ValueKey('dr_change_exam'), skipOffstage: false), findsNothing);
    expect(find.text(s.t('dr_change_exam'), skipOffstage: false), findsNothing);
    expect(find.byKey(const ValueKey('dr_profile'), skipOffstage: false), findsNothing); // प्रोफ़ाइल सिर्फ़ ऊपर नाम-पट्टी से
    await t.scrollUntilVisible(find.byKey(const ValueKey('drawer_exam')), -300, scrollable: drawerScroll);
    expect(find.descendant(of: find.byKey(const ValueKey('drawer_exam')), matching: find.text(s.t('exam_sipahi'))), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('drawer_exam')), matching: find.text(s.t('exam_change_hint'))), findsNothing);
    expect(find.descendant(of: find.byKey(const ValueKey('drawer_exam')), matching: find.byIcon(Icons.expand_more_rounded)), findsNothing);
    await t.tap(find.byKey(const ValueKey('drawer_exam')), warnIfMissed: false);
    await settle(t);
    expect(find.byType(ExamSwitchSheet), findsNothing);
    await teardown(t);
  });

  testWidgets('पढ़ाई टैब: बिल्ला "बिहार पुलिस सिपाही", "बदलें" नहीं, शीट नहीं खुलती; pickExam कुछ नहीं करता', (t) async {
    _phone(t);
    final st = await seeded(t);
    st.updateProfile(st.profile);
    await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: StudyTab()))));
    await settle(t);
    final badge = find.byKey(const ValueKey('study_exam_badge'));
    expect(badge, findsOneWidget);
    expect(find.descendant(of: badge, matching: find.text('बिहार पुलिस सिपाही')), findsOneWidget);
    expect(find.descendant(of: badge, matching: find.text(st.s.t('exam_change_hint'))), findsNothing);
    await t.tap(badge, warnIfMissed: false);
    await settle(t);
    expect(find.byType(ExamSwitchSheet), findsNothing);
    await pickExam(t.element(badge));
    await settle(t);
    expect(find.byType(ExamSwitchSheet), findsNothing);
    await teardown(t);
  });

  testWidgets('सेटिंग: "मेरी परीक्षाएँ" नहीं; कोई परीक्षा-सूची नहीं (समीक्षा 06: सेटिंग से हटी); पहचान in.oprep.constable', (t) async {
    _phone(t, h: 3000);
    final st = await seeded(t);
    st.updateProfile(st.profile);
    await t.pumpWidget(app(st, const SettingsScreen()));
    await settle(t);
    final s = st.s;
    final list = find.byType(Scrollable).first;
    await t.scrollUntilVisible(find.byKey(const ValueKey('settings_version')), 400, scrollable: list);
    await settle(t);
    expect(find.text(s.t('my_exams'), skipOffstage: false), findsNothing);
    for (final e in ['sipahi', 'daroga', 'ntpc', 'sscgd', 'agniveer', 'bssc', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', 'rrb_groupd', 'ntpc_cbt2', 'ssc_mts', 'ssc_cpo', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court', 'nda', 'cds', 'upsc_prelims', 'vidhan_parishad', 'patna_high_court', 'bihar_fireman_homeguard', 'bssc_office_attendant', 'bssc_field_assistant', 'bssc_ldc_welfare', 'ssc_matric', 'ssc_steno']) {
      expect(find.text(s.t('exam_$e'), skipOffstage: false), findsNothing, reason: e);
    }
    expect(find.textContaining('in.oprep.constable'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('मेरी प्रोफ़ाइल: परीक्षाओं का चुनाव नहीं; सहेजने पर भी सिर्फ़ सिपाही', (t) async {
    _phone(t, h: 2400);
    final st = await seeded(t);
    st.updateProfile(st.profile);
    await t.pumpWidget(app(st, const SizedBox()));
    navigatorKey.currentState!.push(page(const ProfileEditScreen()));
    await settle(t);
    expect(find.text(st.s.t('fq_exams'), skipOffstage: false), findsNothing);
    for (final e in ['daroga', 'ntpc', 'sscgd', 'agniveer', 'bssc', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', 'rrb_groupd', 'ntpc_cbt2', 'ssc_mts', 'ssc_cpo', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court', 'nda', 'cds', 'upsc_prelims', 'vidhan_parishad', 'patna_high_court', 'bihar_fireman_homeguard', 'bssc_office_attendant', 'bssc_field_assistant', 'bssc_ldc_welfare', 'ssc_matric', 'ssc_steno']) {
      expect(find.text(st.s.t('exam_$e'), skipOffstage: false), findsNothing, reason: e);
    }
    await t.tap(find.byKey(const ValueKey('prof_save')));
    await settle(t);
    expect(st.profile.exams, ['sipahi']);
    await t.pump(const Duration(seconds: 5));
    await teardown(t);
  });

  testWidgets('योग्यता पन्ना: सिर्फ़ सिपाही की भर्तियाँ', (t) async {
    _phone(t, h: 2400);
    final st = await seeded(t);
    st.updateProfile(st.profile);
    await t.runAsync(() => eligibilityFor(st, st.profile));
    await t.pumpWidget(app(st, const EligibilityScreen()));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(t);
    final sipahi = (await t.runAsync(() => st.repo.info('sipahi')))!;
    final ids = {for (final r in evaluateAll(sipahi.eligibility, st.profile)) r.id};
    expect(find.byType(EligCard, skipOffstage: false), findsWidgets);
    for (final c in t.widgetList<EligCard>(find.byType(EligCard, skipOffstage: false))) {
      expect(ids, contains(c.r.id));
    }
    await teardown(t);
  });

  for (final lang in ['hi', 'en']) {
    testWidgets('$lang नौकरी की पूरी जानकारी: सिर्फ़ सिपाही, dropdown नहीं', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      await t.runAsync(() => InfoData.load());
      // jobId दिया हो तो भी सिपाही
      await t.pumpWidget(app(st, const JobInfoScreen(jobId: 'daroga')));
      await settle(t);
      expect(find.byKey(const ValueKey('ji_drop')), findsNothing);
      expect(find.text(InfoData.cached!.job('sipahi').name.of(lang)), findsWidgets);
      expect(find.text(InfoData.cached!.job('daroga').name.of(lang)), findsNothing);
      await _shot(t, '${lang}_jobinfo');
      await teardown(t);
    });

    testWidgets('$lang सिलेबस: सिर्फ़ सिपाही, dropdown नहीं', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      await t.runAsync(() => InfoData.load());
      await t.pumpWidget(app(st, const SyllabusScreen(examId: 'ntpc_grad')));
      await settle(t);
      expect(find.byKey(const ValueKey('sy_drop')), findsNothing);
      expect(find.byKey(const ValueKey('sy_exam')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('sy_exam')), matching: find.text(InfoData.cached!.syl('sipahi').name.of(lang))), findsOneWidget);
      await _shot(t, '${lang}_syllabus');
      await teardown(t);
    });
  }

  testWidgets('splash और About: "OPrep · बिहार पुलिस सिपाही" + Powered by ALFA Academy', (t) async {
    _phone(t);
    await t.pumpWidget(const MaterialApp(debugShowCheckedModeBanner: false, home: SplashView()));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('splash_flavor')), findsOneWidget);
    expect(find.text('Powered by ALFA Academy'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/constable/splash.png'));
    await t.pumpWidget(const SizedBox());
    final st = await seeded(t);
    await t.pumpWidget(app(st, const AboutScreen()));
    await settle(t);
    expect(find.byKey(const ValueKey('about_flavor')), findsOneWidget);
    expect(find.textContaining('Powered by ALFA Academy'), findsOneWidget);
    await teardown(t);
  });

  // Play नीति: About में "सरकार से संबद्ध नहीं" + कानूनी लिंक; मेनू की "निजता" में भी लिंक
  for (final constable in [false, true]) {
    for (final lang in ['hi', 'en']) {
      testWidgets('$lang About: ज़रूरी सूचना${constable ? ' + CSBC वेबसाइट' : ''} + निजता/शर्तें/खाता मिटाना', (t) async {
        Flavor.debugOverride = constable ? Flavor.constable : null;
        _phone(t, h: 3200);
        final st = await seeded(t, lang: lang);
        await t.pumpWidget(app(st, const AboutScreen()));
        await settle(t);
        final s = st.s;
        expect(find.byKey(const ValueKey('about_notice')), findsOneWidget);
        expect(find.text(s.t('about_notice_t')), findsOneWidget);
        expect(find.text(s.t(constable ? 'about_notgov_bpc' : 'about_notgov')), findsOneWidget);
        expect(find.text(s.t(constable ? 'about_notgov' : 'about_notgov_bpc')), findsNothing);
        expect(find.byKey(const ValueKey('about_official_site')), constable ? findsOneWidget : findsNothing);
        if (constable) {
          expect(find.text('csbc.bihar.gov.in'), findsOneWidget);
          expect(find.text(s.t('flavor_bpc')), findsOneWidget);
        }
        for (final k in ['legal_privacy', 'legal_terms', 'legal_delete']) {
          expect(find.text(s.t(k)), findsOneWidget, reason: k);
        }
        expect(find.text('www.alfaacademy.in/oprep-privacy.html'), findsOneWidget);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/constable/${lang}_about_${constable ? 'bpc' : 'oprep'}.png'));
        await teardown(t);
      });
    }
  }

  testWidgets('मेनू "निजता": तीनों कानूनी लिंक', (t) async {
    _phone(t, h: 1600);
    final st = await seeded(t);
    await _drawer(t, st);
    final drawerScroll = find.descendant(of: find.byKey(const ValueKey('drawer_list')), matching: find.byType(Scrollable)).first;
    await t.scrollUntilVisible(find.byKey(const ValueKey('dr_privacy')), 200, scrollable: drawerScroll);
    final f = Scrollable.ensureVisible(t.element(find.byKey(const ValueKey('dr_privacy'))), alignment: .5);
    await t.pump();
    await f;
    await settle(t);
    await t.tap(find.byKey(const ValueKey('dr_privacy')));
    await settle(t);
    expect(find.text(st.s.t('privacy_t')), findsOneWidget);
    for (final u in [privacyUrl, termsUrl, deleteAccountUrl]) {
      expect(find.byKey(ValueKey('info_link_$u')), findsOneWidget, reason: u);
    }
    expect(find.text(st.s.t('legal_privacy')), findsOneWidget);
    await teardown(t);
  });

  testWidgets('पूरा ऐप: शीर्षक "OPrep Constable", पढ़ाई टैब सिपाही पर', (t) async {
    _phone(t);
    final st = await seeded(t);
    await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
    await settle(t);
    expect(t.widget<MaterialApp>(find.byType(MaterialApp)).title, 'OPrep Constable');
    t.state<HomeShellState>(find.byType(HomeShell)).setTab(1);
    await settle(t);
    expect(find.descendant(of: find.byKey(const ValueKey('study_exam_badge')), matching: find.text(st.examName('sipahi'))), findsOneWidget);
    await teardown(t);
  });
}
