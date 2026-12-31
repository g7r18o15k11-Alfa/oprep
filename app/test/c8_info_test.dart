// v0.3.8 (c8): मेनू का नया क्रम (Essential Kit सबसे ऊपर सुनहरा; नौकरी खंड: सूचना → पूरी जानकारी → योग्यता जाँच →
// फ़िज़िकल टेस्ट → सिलेबस; खेल खंड में सारे खेल), "नौकरी की पूरी जानकारी" और "सिलेबस" पन्ने (assets/info/*.json)।
// goldens: goldens/v38/c8/ — हिं/EN × 360/320। चलाएँ: flutter test test/c8_info_test.dart  (goldens बदलें: --update-goldens)
import 'dart:convert';
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/strings_en.dart';
import 'package:oprep/core/strings_hi.dart';
import 'package:oprep/data/job_info_data.dart';
import 'package:oprep/screens/eligibility.dart';
import 'package:oprep/screens/exam_info.dart';
import 'package:oprep/screens/job_info.dart';
import 'package:oprep/screens/syllabus.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show kArcadeCatalog;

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

void phone(WidgetTester t, {double w = 360, double h = 800}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> shot(WidgetTester t, String name) async {
  await settle(t);
  expect(t.takeException(), isNull, reason: 'no overflow in $name');
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/v38/c8/$name.png'));
}

InfoData _data() => InfoData.parse(File('assets/info/jobs.json').readAsStringSync(), File('assets/info/syllabus.json').readAsStringSync());

Future<void> _load(WidgetTester t) async => t.runAsync(() => InfoData.load());

Finder _drawerScroll() => find.descendant(of: find.byKey(const ValueKey('drawer_list')), matching: find.byType(Scrollable)).first;

Future<void> _drawer(WidgetTester t, AppState st, double w) async {
  final dw = w * .8 > 320 ? 320.0 : w * .8;
  await t.pumpWidget(app(st, Scaffold(drawer: SizedBox(width: dw, child: const AppDrawer()), body: const SizedBox())));
  await settle(t);
  t.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
  await settle(t);
}

/// मेनू में key वाली पंक्ति को ऊपर से थोड़ा नीचे लाएँ (उसके ऊपर की सुनहरी पट्टी भी दिखे)
Future<void> _scrollTo(WidgetTester t, String key) async {
  await t.scrollUntilVisible(find.byKey(ValueKey(key)), 200, scrollable: _drawerScroll());
  await t.runAsync(() async {});
  final ctx = t.element(find.byKey(ValueKey(key)));
  final f = Scrollable.ensureVisible(ctx, alignment: .1);
  await t.pump();
  await f;
  await settle(t);
}

double _top(WidgetTester t, String key) => t.getTopLeft(find.byKey(ValueKey(key), skipOffstage: false)).dy;

void main() {
  // गेम-रूप: मेनू के हिस्से खुलते-बंद होते हैं — इन टेस्टों में सारे खुले (हर पंक्ति ढूँढी जा सके)
  setUp(AppDrawer.openAll);
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });

  // ================================================================== डेटा
  const noCard = {'bssc', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', 'rrb_groupd', 'ntpc_cbt2', 'ssc_mts', 'ssc_cpo', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court', 'nda', 'cds', 'upsc_prelims', 'vidhan_parishad', 'patna_high_court', 'bihar_fireman_homeguard', 'bssc_office_attendant', 'bssc_field_assistant', 'bssc_ldc_welfare', 'ssc_matric', 'ssc_steno'};
  group('assets/info: हर नौकरी के खंड, स्रोत, दूसरा स्रोत', () {
    test('सारी परीक्षाएँ — सिपाही, दरोगा, NTPC (स्नातक + 12वीं), SSC GD, अग्निवीर', () {
      final d = _data();
      expect(d.jobs.map((e) => e.id), ['sipahi', 'daroga', 'ntpc_grad', 'ntpc_ug', 'sscgd', 'agniveer']);
      expect(d.syllabus.map((e) => e.id), ['sipahi', 'daroga', 'ntpc_grad', 'ntpc_ug', 'sscgd', 'agniveer', 'agniveer_clk', 'agniveer_tech']);
      for (final e in [...d.jobs.map((j) => j.exam), ...d.syllabus.map((j) => j.exam)]) {
        expect(allExams, contains(e));
      }
      // हर परीक्षा की नौकरी मिलती है (मेनू से खोलने पर छात्र की परीक्षा पहले से चुनी)
      // BSSC, CHSL, CAPF की आधिकारिक सूचना यहाँ से नहीं खुली: कार्ड नहीं, पन्ने पर साफ़ सूचना (NotCheckedNote)
      for (final e in allExams) {
        expect(d.hasJob(e), !noCard.contains(e), reason: e);
        expect(d.hasSyllabus(e), !noCard.contains(e), reason: e);
        if (noCard.contains(e)) continue;
        expect(d.job(d.jobFor(e)).exam, e);
        expect(d.syl(d.syllabusFor(e)).exam, e);
      }
    });

    test('हर नौकरी में निदेशक के माँगे सारे खंड; हर हिस्से का स्रोत; जाँच की तिथि', () {
      final d = _data();
      const need = ['posts', 'age', 'education', 'domicile', 'physical', 'selection', 'written', 'pet', 'status', 'fee', 'apply'];
      for (final j in d.jobs) {
        final ids = j.parts.map((p) => p.id).toSet();
        for (final n in need) {
          expect(ids, contains(n), reason: '${j.id} में $n');
        }
        for (final p in j.parts) {
          expect(p.src, isNotNull, reason: '${j.id}/${p.id} का स्रोत');
          expect(p.src!.startsWith('https://'), isTrue);
          expect(p.rows, isNotEmpty);
          for (final r in p.rows) {
            expect(r.value.hi.trim(), isNotEmpty);
            expect(r.value.en.trim(), isNotEmpty, reason: '${j.id}/${p.id}: English भी');
          }
        }
        expect(j.checked, j.id == 'agniveer' ? '2026-12-05' : '2026-12-01');
        expect(j.pdf.startsWith('https://'), isTrue);
        expect(j.site.startsWith('https://'), isTrue);
      }
      // RRB की वेबसाइटें नहीं खुलीं — NTPC पूरा दूसरा स्रोत, हर हिस्सा चिह्नित
      for (final id in ['ntpc_grad', 'ntpc_ug']) {
        final j = d.job(id);
        expect(j.secondary, isTrue);
        expect(j.parts.every((p) => p.secondary), isTrue);
      }
      // आधिकारिक PDF से मिलाए (सिपाही, दरोगा): कोई हिस्सा दूसरा स्रोत नहीं
      for (final id in ['sipahi', 'daroga']) {
        expect(d.job(id).parts.where((p) => p.secondary), isEmpty, reason: id);
        expect(d.job(id).secondary, isFalse);
      }
      // अग्निवीर (5 दिसंबर 2026, आधिकारिक अधिसूचनाएँ + ई-बुक): केवल पंजीकरण-तिथि बढ़ने की ख़बर दूसरा स्रोत
      final ag = d.job('agniveer');
      expect(ag.parts.where((p) => p.secondary).map((p) => p.id).toSet(), {'status'});
    });

    test('तथ्य ऐप के योग्यता/PET नियमों (info.json rules) से मेल खाते हैं', () {
      final d = _data();
      String all(String id, String part) => d.job(id).parts.where((p) => p.id == part).expand((p) => p.rows).map((r) => r.value.hi).join(' ');
      expect(all('sipahi', 'age'), allOf(contains('18 से 25'), contains('18 से 27'), contains('18 से 28'), contains('18 से 30')));
      expect(all('sipahi', 'physical'), allOf(contains('165'), contains('160'), contains('155'), contains('48')));
      expect(all('sipahi', 'fee'), allOf(contains('180'), contains('675')));
      expect(all('daroga', 'age'), allOf(contains('20 से 37'), contains('20 से 40'), contains('20 से 42')));
      expect(all('daroga', 'pet'), allOf(contains('6 मिनट 30 सेकंड'), contains('12 फ़ीट'), contains('10 फ़ीट')));
      expect(all('daroga', 'written'), contains('0.2'));
      expect(all('sscgd', 'written'), allOf(contains('80 प्रश्न'), contains('0.25')));
      expect(all('sscgd', 'physical'), allOf(contains('170'), contains('157')));
      expect(all('agniveer', 'age'), contains('01.07.2005'));
      expect(all('agniveer', 'physical'), contains('169'));
    });

    test('सिलेबस: हर विषय में टॉपिक (हिं + EN, बराबर गिनती)', () {
      for (final e in _data().syllabus) {
        expect(e.subjects, isNotEmpty);
        expect(e.src.startsWith('https://'), isTrue);
        for (final s in e.subjects) {
          expect(s.topicsHi, isNotEmpty, reason: '${e.id}/${s.name.hi}');
          expect(s.topicsEn.length, s.topicsHi.length, reason: '${e.id}/${s.name.hi}');
        }
      }
      final d = _data();
      expect(d.syl('agniveer').secondary, isFalse);
      expect(d.syl('sipahi').secondary, isFalse);
    });

    test('नए हिंदी पाठ में उर्दू के मना शब्द नहीं; "ALFA" बड़े अक्षर; सारी c8_ keys दोनों भाषाओं में', () {
      final hi = jsonEncode([jsonDecode(File('assets/info/jobs.json').readAsStringSync()), jsonDecode(File('assets/info/syllabus.json').readAsStringSync())]);
      for (final w in ['इनाम', 'शाबाश', 'ख़बर', 'ताज़ा', 'बाकी', 'सिर्फ़', 'उम्र', 'तारीख़']) {
        expect(hi.contains(w), isFalse, reason: w);
      }
      final keys = stringsHi.keys.where((k) => k.startsWith('c8_')).toSet();
      expect(keys.length, greaterThan(40));
      expect(stringsEn.keys.where((k) => k.startsWith('c8_')).toSet(), keys);
      for (final k in keys) {
        expect(RegExp(r'\b[Aa]lfa\b').hasMatch('${stringsHi[k]} ${stringsEn[k]}'), isFalse, reason: k);
      }
    });
  });

  // ================================================================== मेनू
  group('मेनू: नया क्रम', () {
    for (final lang in ['hi', 'en']) {
      for (final w in [360.0, 320.0]) {
        testWidgets('$lang ${w.toInt()} पढ़ाई का सामान · नौकरी और फ़िज़िकल · खेल और सिक्के', (t) async {
          phone(t, w: w);
          final st = await seeded(t, lang: lang);
          await _drawer(t, st, w);
          final s = st.s;
          // 1. Essential Kit सबसे ऊपर (स्टडी नोट्स से ऊपर), सुनहरी, दूसरी पंक्ति के साथ
          expect(_top(t, 'dr_ess'), lessThanOrEqualTo(_top(t, 'dr_notes')));
          expect(find.text(s.t('exam_info'), skipOffstage: false), findsNothing, reason: 'परीक्षा की पूरी जानकारी अब नौकरी खंड में');
          await shot(t, '${lang}_${w.toInt()}_drawer_material');
          // 2. नौकरी और फ़िज़िकल: सूचना → पूरी जानकारी → योग्यता जाँच → फ़िज़िकल टेस्ट (PET) → सिलेबस
          await _scrollTo(t, 'dr_syllabus');
          await _scrollTo(t, 'dr_jobs');
          final order = ['dr_jobs', 'dr_jobinfo', 'dr_elig', 'dr_physical', 'dr_syllabus'];
          for (var i = 1; i < order.length; i++) {
            expect(_top(t, order[i - 1]), lessThanOrEqualTo(_top(t, order[i])), reason: '${order[i - 1]} < ${order[i]}');
          }
          for (final k in ['c8_dr_jobs', 'c8_dr_jobinfo', 'c8_dr_elig', 'c8_dr_pet', 'c8_dr_syllabus']) {
            // दो पंक्ति में बैठाने पर नाम के बीच पंक्ति टूटती है
            expect(find.byWidgetPredicate((w) => w is Text && w.data?.replaceAll('\n', ' ') == s.t(k), skipOffstage: false), findsWidgets, reason: k);
          }
          await shot(t, '${lang}_${w.toInt()}_drawer_jobs');
          // 3. खेल और सिक्के: हर खेल अलग पंक्ति, उप-पट्टियों में (सूची lazy है — हर हिस्सा दिखाकर जाँचें)
          void has(List<String> keys) {
            for (final k in keys) {
              expect(find.byKey(ValueKey(k), skipOffstage: false), findsOneWidget, reason: k);
            }
          }
          const learn = ['math_gym', 'math_rain', 'word_rain', 'sentence_builder', 'vocab_builder', 'fast_fire'];
          const fun = ['math_grid', 'math_dash', 'monster_battle'];
          expect({...learn, ...fun}, kArcadeCatalog.map((g) => g.id).toSet(), reason: 'package के सारे खेल मेनू में');
          await _scrollTo(t, 'dr_arcade');
          has(['dr_arcade', 'dr_sub_learn', for (final g in learn) 'dr_game_$g']);
          // दौर 7 (निदेशक): "प्रश्न-बारिश" पंक्ति हटी — वही MCQ "MCQ अभ्यास" में
          expect(find.byKey(const ValueKey('dr_game_mcq'), skipOffstage: false), findsNothing);
          expect(_top(t, 'dr_sub_learn'), lessThan(_top(t, 'dr_game_math_gym')));
          await shot(t, '${lang}_${w.toInt()}_drawer_games');
          await _scrollTo(t, 'dr_shop');
          await _scrollTo(t, 'dr_game_math_grid');
          has(['dr_sub_fun', for (final g in fun) 'dr_game_$g', 'dr_sub_friends', 'dr_challenges', 'dr_loot', 'dr_hub', 'dr_shop']);
          expect(_top(t, 'dr_sub_fun'), lessThan(_top(t, 'dr_game_math_grid')));
          expect(_top(t, 'dr_sub_friends'), lessThan(_top(t, 'dr_challenges')));
          expect(_top(t, 'dr_loot'), lessThan(_top(t, 'dr_hub')), reason: 'सिक्के अब अपने हिस्से में, खेलों के बाद');
          await shot(t, '${lang}_${w.toInt()}_drawer_games_2');
          await teardown(t);
        });
      }
    }

    for (final lang in ['hi', 'en']) {
      testWidgets('$lang BSSC: आधिकारिक सूचना न जाँची हो तो साफ़ लिखा; योग्यता जाँच भी सिपाही के नियम न दिखाए', (t) async {
        phone(t);
        final st = await seeded(t, lang: lang);
        await _load(t);
        st.setExam('bssc');
        await t.runAsync(() => st.repo.manifest('bssc'));
        for (final (name, page) in [('job', const JobInfoScreen()), ('syllabus', const SyllabusScreen()), ('elig', const EligibilityScreen()), ('exam', const ExamInfoScreen(exam: 'bssc'))]) {
          await t.pumpWidget(app(st, page));
          await settle(t);
          if (name == 'job' || name == 'syllabus') {
            // पहले उसी परीक्षा का पन्ना, सिपाही का नहीं; दूसरी नौकरी बटन से, तब ऊपर साफ़ सूचना
            expect(find.byKey(const ValueKey('exam_info_head')), findsOneWidget, reason: name);
            expect(find.byKey(const ValueKey('info_not_checked')), findsNothing, reason: name);
            await shot(t, '${lang}_360_bssc_${name}_own');
            await t.tap(find.byKey(const ValueKey('exam_info_other')));
            await settle(t);
            expect(find.byKey(const ValueKey('info_not_checked')), findsOneWidget, reason: name);
          }
          await shot(t, '${lang}_360_bssc_$name');
          await t.pumpWidget(const SizedBox());
        }
        await teardown(t);
      });
    }

    testWidgets('मेनू से "नौकरी की पूरी जानकारी" और "सिलेबस" खुलते हैं', (t) async {
      phone(t);
      final st = await seeded(t);
      await _load(t);
      await _drawer(t, st, 360);
      await _scrollTo(t, 'dr_jobinfo');
      await t.tap(find.byKey(const ValueKey('dr_jobinfo')));
      await settle(t);
      expect(find.byType(JobInfoScreen), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await _drawer(t, st, 360);
      await _scrollTo(t, 'dr_syllabus');
      await t.tap(find.byKey(const ValueKey('dr_syllabus')));
      await settle(t);
      expect(find.byType(SyllabusScreen), findsOneWidget);
      await teardown(t);
    });
  });

  // ================================================================== नौकरी की पूरी जानकारी
  group('नौकरी की पूरी जानकारी', () {
    for (final lang in ['hi', 'en']) {
      for (final w in [360.0, 320.0]) {
        testWidgets('$lang ${w.toInt()} सिपाही: dropdown, डिब्बे, स्रोत, अंतिम जाँच; NTPC पर दूसरा स्रोत', (t) async {
          phone(t, w: w);
          final st = await seeded(t, lang: lang);
          await _load(t);
          await t.pumpWidget(app(st, const JobInfoScreen()));
          await settle(t);
          final s = st.s;
          expect(find.byKey(const ValueKey('ji_drop')), findsOneWidget);
          expect(find.text(InfoData.cached!.job('sipahi').name.of(lang)), findsWidgets);
          expect(find.byKey(const ValueKey('ji_sec_warn')), findsNothing);
          await shot(t, '${lang}_${w.toInt()}_jobinfo_1');
          final list = find.descendant(of: find.byKey(const ValueKey('ji_list')), matching: find.byType(Scrollable)).first;
          Future<void> top(String key) async {
            await t.scrollUntilVisible(find.byKey(ValueKey(key)), 300, scrollable: list);
            final f = Scrollable.ensureVisible(t.element(find.byKey(ValueKey(key))), alignment: .02);
            await t.pump();
            await f;
            await settle(t);
          }
          await top('ji_sec_physical');
          await shot(t, '${lang}_${w.toInt()}_jobinfo_2');
          await top('ji_sec_written');
          await shot(t, '${lang}_${w.toInt()}_jobinfo_3');
          await top('ji_sec_status');
          await shot(t, '${lang}_${w.toInt()}_jobinfo_4');
          await t.scrollUntilVisible(find.byKey(const ValueKey('ji_more')), 300, scrollable: list);
          await settle(t);
          expect(find.text(s.f('c8_checked', {'d': infoDate('2026-12-01', s.t)})), findsOneWidget);
          expect(find.textContaining('csbc.bihar.gov.in'), findsWidgets);
          await shot(t, '${lang}_${w.toInt()}_jobinfo_5');
          // dropdown से NTPC (स्नातक) — दूसरे स्रोत की चेतावनी
          await t.scrollUntilVisible(find.byKey(const ValueKey('ji_drop')), -400, scrollable: list);
          await t.tap(find.byKey(const ValueKey('ji_drop')));
          await settle(t);
          await t.tap(find.text(InfoData.cached!.job('ntpc_grad').name.of(lang)).last);
          await settle(t);
          expect(find.byKey(const ValueKey('ji_sec_warn')), findsOneWidget);
          expect(find.text(s.t('c8_sec2')), findsWidgets);
          await shot(t, '${lang}_${w.toInt()}_jobinfo_ntpc');
          await teardown(t);
        });
      }
    }
  });

  testWidgets('नौकरी की पूरी जानकारी: डिब्बों का क्रम (निदेशक का) — हर नौकरी में', (t) async {
    phone(t, w: 360, h: 14000);
    final st = await seeded(t);
    await _load(t);
    for (final j in InfoData.cached!.jobs) {
      await t.pumpWidget(app(st, JobInfoScreen(key: ValueKey(j.id), jobId: j.id)));
      await settle(t);
      const order = ['posts', 'body', 'age', 'education', 'domicile', 'physical', 'selection', 'written', 'pet', 'status', 'fee', 'apply', 'links'];
      var last = -1.0;
      for (final id in order) {
        final y = t.getTopLeft(find.byKey(ValueKey('ji_sec_$id'))).dy;
        expect(y, greaterThan(last), reason: '${j.id}: $id');
        last = y;
      }
      expect(t.getTopLeft(find.byKey(const ValueKey('ji_checked'))).dy, greaterThan(last));
      expect(find.byKey(const ValueKey('ji_sec_warn')), j.secondary ? findsOneWidget : findsNothing);
      expect(t.takeException(), isNull);
    }
    await teardown(t);
  });

  // ================================================================== सिलेबस
  group('सिलेबस', () {
    for (final lang in ['hi', 'en']) {
      for (final w in [360.0, 320.0]) {
        testWidgets('$lang ${w.toInt()} सिपाही के विषय; SSC GD पर बदलें', (t) async {
          phone(t, w: w);
          final st = await seeded(t, lang: lang);
          await _load(t);
          await t.pumpWidget(app(st, const SyllabusScreen()));
          await settle(t);
          final syl = InfoData.cached!.syl('sipahi');
          expect(find.byKey(const ValueKey('sy_basis')), findsOneWidget);
          expect(find.byKey(const ValueKey('sy_src')), findsOneWidget);
          expect(find.byKey(const ValueKey('sy_subj_0')), findsOneWidget);
          expect(find.text(syl.subjects.first.name.of(lang)), findsOneWidget);
          await shot(t, '${lang}_${w.toInt()}_syllabus_1');
          final list = find.descendant(of: find.byKey(const ValueKey('sy_list')), matching: find.byType(Scrollable)).first;
          await t.scrollUntilVisible(find.byKey(ValueKey('sy_subj_${syl.subjects.length - 1}')), 300, scrollable: list);
          await settle(t);
          await shot(t, '${lang}_${w.toInt()}_syllabus_2');
          await t.scrollUntilVisible(find.byKey(const ValueKey('sy_drop')), -400, scrollable: list);
          await t.tap(find.byKey(const ValueKey('sy_drop')));
          await settle(t);
          await t.tap(find.text(InfoData.cached!.syl('sscgd').name.of(lang)).last);
          await settle(t);
          expect(find.text(InfoData.cached!.syl('sscgd').subjects.first.name.of(lang)), findsOneWidget);
          await shot(t, '${lang}_${w.toInt()}_syllabus_gd');
          await teardown(t);
        });
      }
    }
  });
}
