// गेम-रूप चरण A: साइड पैनल की हर पंक्ति की जाँच — छूने पर नया पन्ना/sheet/टैब/सूचना आए, कोई exception नहीं।
// साथ में: हिस्से खुलते-बंद होते हैं; ग़लती-डायरी खाली हो तो साफ़ खाली-पन्ना; टैब-हेडर 360/320 पर बिना overflow।
// चलाएँ: flutter test test/drawer_audit_test.dart
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/widgets/common.dart' show navigatorKey;
import 'package:oprep/screens/ai_teacher.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/app_drawer.dart';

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

String _why(Object? e) => e is FlutterError ? '${e.message} @ ${e.diagnostics.map((d) => d.toString()).where((l) => l.contains('file:///')).take(2).join(' | ')}' : '$e';

void _phone(WidgetTester t, {double w = 360, double h = 800}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Finder _drawerScroll() => find.descendant(of: find.byKey(const ValueKey('drawer_list')), matching: find.byType(Scrollable)).first;

Future<HomeShellState> _openMenu(WidgetTester t, AppState st) async {
  await t.pumpWidget(app(st, const HomeShell()));
  await settle(t);
  final shell = t.state<HomeShellState>(find.byType(HomeShell));
  shell.openMenu();
  await settle(t);
  return shell;
}

/// मेनू की हर पंक्ति (key) — क्रम से
const _items = [
  'drawer_profile_head', 'drawer_exam',
  'dr_ess', 'dr_notes', 'dr_ol', 'dr_mcq', 'dr_master', 'dr_ca',
  'dr_papers', 'dr_pyq', 'dr_mistakes',
  'dr_jobs', 'dr_jobinfo', 'dr_elig', 'dr_physical', 'dr_syllabus',
  'dr_arcade', 'dr_game_math_gym', 'dr_game_math_rain', 'dr_game_word_rain', 'dr_game_sentence_builder', 'dr_game_vocab_builder',
  'dr_game_fast_fire', 'dr_game_math_grid', 'dr_game_math_dash', 'dr_game_monster_battle', 'dr_challenges', 'dr_loot',
  'dr_ai_teacher', 'dr_hub', 'dr_shop', 'dr_video',
  'dr_settings', 'dr_privacy', 'dr_help', 'dr_tour', 'dr_about',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    // बाहर का लिंक (Telegram) टेस्ट में नहीं खुलता → "लिंक नहीं खुला" सूचना दिखे
    m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), (call) async => false);
    await _fonts();
  });
  setUp(() => RecordingController.instance = RecordingController(port: FakeRecorderPort()));

  group('साइड पैनल: हर पंक्ति कुछ खोलती है', () {
    for (final key in _items) {
      testWidgets(key, (t) async {
        _phone(t);
        AppDrawer.openAll();
        final st = await seeded(t);
        final shell = await _openMenu(t, st);
        final f = find.byKey(ValueKey(key));
        await t.scrollUntilVisible(f, 150, scrollable: _drawerScroll());
        await t.pump();
        final c = Scrollable.ensureVisible(t.element(f), alignment: .5);
        await t.pump();
        await c;
        await settle(t);
        final tabBefore = shell.index;
        await t.tap(f);
        for (var i = 0; i < 12; i++) {
          await t.pump(const Duration(milliseconds: 150));
        }
        final e = t.takeException();
        expect(e, isNull, reason: '$key: ${_why(e)}');
        expect(shell.menuOpen, isFalse, reason: '$key: मेनू बंद हो');
        final routeOnTop = !(ModalRoute.of(shell.context)?.isCurrent ?? true);
        final snack = find.byType(SnackBar).evaluate().isNotEmpty;
        final tabChanged = shell.index != tabBefore;
        expect(routeOnTop || snack || tabChanged, isTrue, reason: '$key: छूने पर कुछ नहीं हुआ');
        // खुले पन्ने बंद (पढ़ाई-समय का timer रुके)
        navigatorKey.currentState?.popUntil((r) => r.isFirst);
        await settle(t);
        await teardown(t);
      });
    }
  });

  testWidgets('एक समय में एक हिस्सा: "पढ़ाई का सामान" पहले से खुला; दूसरा खोलो तो पहला बंद; हालत याद रहती है', (t) async {
    _phone(t);
    AppDrawer.resetSections();
    final st = await seeded(t);
    await _openMenu(t, st);
    expect(find.byKey(const ValueKey('dr_notes')), findsOneWidget);
    expect(find.byKey(const ValueKey('dr_jobs'), skipOffstage: false), findsNothing);
    // "नौकरी" खोलो → "पढ़ाई का सामान" अपने-आप बंद (खंड SB: Study Bot पंक्ति जुड़ने से शीर्षक 800 dp से नीचे — पहले दिखाओ)
    await t.ensureVisible(find.byKey(const ValueKey('dr_sec_jobs')));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('dr_sec_jobs')));
    await settle(t);
    expect(find.byKey(const ValueKey('dr_jobs')), findsOneWidget);
    expect(find.byKey(const ValueKey('dr_notes'), skipOffstage: false), findsNothing);
    expect(t.takeException(), isNull);
    // बंद करके फिर खोलें: वही हालत
    t.state<HomeShellState>(find.byType(HomeShell)).scaffoldKey.currentState!.closeDrawer();
    await settle(t);
    t.state<HomeShellState>(find.byType(HomeShell)).openMenu();
    await settle(t);
    expect(find.byKey(const ValueKey('dr_jobs')), findsOneWidget);
    expect(find.byKey(const ValueKey('dr_notes'), skipOffstage: false), findsNothing);
    // "पढ़ाई का सामान" फिर खोलो → "नौकरी" बंद
    await t.tap(find.byKey(const ValueKey('dr_sec_material')));
    await settle(t);
    expect(find.byKey(const ValueKey('dr_notes')), findsOneWidget);
    expect(find.byKey(const ValueKey('dr_jobs'), skipOffstage: false), findsNothing);
    // खुला हिस्सा दोबारा छूने पर बंद (कोई भी खुला न रहे, यह भी ठीक)
    await t.tap(find.byKey(const ValueKey('dr_sec_material')));
    await settle(t);
    expect(find.byKey(const ValueKey('dr_notes'), skipOffstage: false), findsNothing);
    expect(t.takeException(), isNull);
    AppDrawer.resetSections();
    await teardown(t);
  });

  testWidgets('ग़लती-डायरी खाली: toast नहीं, "अभी कोई ग़लती नहीं" + MCQ खेलें', (t) async {
    _phone(t);
    AppDrawer.openAll();
    final st = await seeded(t);
    st.progress.mistakes.clear();
    expect(st.progress.openMistakes(st.exam), isEmpty);
    await _openMenu(t, st);
    final f = find.byKey(const ValueKey('dr_mistakes'));
    await t.scrollUntilVisible(f, 150, scrollable: _drawerScroll());
    await settle(t);
    await t.tap(f);
    await settle(t);
    expect(find.byKey(const ValueKey('mistakes_empty')), findsOneWidget);
    expect(find.text(st.s.t('mk_empty_t')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('mistakes_empty_mcq')));
    await settle(t);
    expect(find.byKey(const ValueKey('mistakes_empty')), findsNothing);
    expect(HomeShellState.current?.index, 1, reason: 'पढ़ाई टैब (और वहाँ से MCQ)');
    expect(t.takeException(), isNull);
    navigatorKey.currentState?.popUntil((r) => r.isFirst);
    await settle(t);
    await teardown(t);
  });

  testWidgets('ग़लती-डायरी (ग़लतियाँ हैं): filter चुनकर "शुरू करें" → सच में खेल खुले (पहले मेनू का context जाने से कुछ नहीं होता था)', (t) async {
    _phone(t);
    AppDrawer.openAll();
    final st = await seeded(t);
    if (st.progress.openMistakes(st.exam).isEmpty) {
      markTestSkipped('seed में ग़लतियाँ नहीं');
      return;
    }
    final shell = await _openMenu(t, st);
    final f = find.byKey(const ValueKey('dr_mistakes'));
    await t.scrollUntilVisible(f, 150, scrollable: _drawerScroll());
    await settle(t);
    await t.tap(f);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(t);
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await settle(t);
    }
    // दौर 2 (निदेशक, 20 दिसं): बीच की "प्रश्न कैसे चाहिए?" शीट नहीं — सीधे साझा MCQ-सेटअप का ग़लतियाँ-रूप
    expect(find.byKey(const ValueKey('mcq_types_box')), findsOneWidget);
    expect(find.byKey(const ValueKey('pr_start')), findsOneWidget);
    expect(ModalRoute.of(shell.context)?.isCurrent, isFalse, reason: 'अभ्यास/खेल का पन्ना ऊपर खुला');
    expect(t.takeException(), isNull);
    navigatorKey.currentState?.popUntil((r) => r.isFirst);
    await settle(t);
    await teardown(t);
  });

  testWidgets('AI टीचर: असली डाउट-पन्ना खुलता है (टेस्ट में रिले नहीं → "जवाब-सेवा जल्द चालू")', (t) async {
    _phone(t);
    AppDrawer.openAll();
    final st = await seeded(t);
    await _openMenu(t, st);
    final f = find.byKey(const ValueKey('dr_ai_teacher'));
    await t.scrollUntilVisible(f, 150, scrollable: _drawerScroll());
    await settle(t);
    await t.tap(f);
    await settle(t);
    expect(find.byType(AiTeacherScreen), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await settle(t);
    }
    expect(find.byKey(const ValueKey('ait_hud')), findsOneWidget);
    expect(find.byKey(const ValueKey('ait_soon')), findsOneWidget);
    expect(find.byKey(const ValueKey('ai_soon_mcq')), findsOneWidget);
    await teardown(t);
  });

  for (final lang in ['hi', 'en']) {
    for (final w in [360.0, 320.0]) {
      // निदेशक (दूसरा फ़ीडबैक भाग 2): ☰ ऊपर PlayerBar में; 🔔 और भाषा शीर्षक के नीचे की एक ही पंक्ति (PageToolsRow) में
      testWidgets('$lang ${w.toInt()}: टैब-हेडर (PlayerBar · शीर्षक · औज़ार-पंक्ति), overflow नहीं (पढ़ाई · रूम · साथी · रैंक · प्रगति)', (t) async {
        _phone(t, w: w);
        final st = await seeded(t, lang: lang);
        await t.pumpWidget(app(st, const HomeShell()));
        await settle(t);
        for (final i in [1, 2, 3, 5, 4]) {
          t.state<HomeShellState>(find.byType(HomeShell)).setTab(i);
          await settle(t);
          final e = t.takeException();
          expect(e, isNull, reason: 'tab $i: ${_why(e)}');
          final menu = find.byKey(const ValueKey('menu_button')).hitTestable();
          expect(menu, findsOneWidget, reason: 'tab $i');
          final bell = find.byKey(const ValueKey('notify_bell')).hitTestable();
          final chip = find.byKey(const ValueKey('lang_chip')).hitTestable();
          expect(bell, findsOneWidget, reason: 'tab $i');
          expect(chip, findsOneWidget, reason: 'tab $i');
          // घंटी और भाषा एक ही पंक्ति में (ऊर्ध्व केंद्र लगभग बराबर), शीर्षक के नीचे; ☰ शीर्षक के ऊपर
          final cy = t.getCenter(bell).dy;
          expect((t.getCenter(chip).dy - cy).abs(), lessThan(3), reason: 'tab $i chip');
          final title = t.getRect(find.byKey(const ValueKey('page_title')));
          expect(cy, greaterThan(title.bottom), reason: 'tab $i: औज़ार शीर्षक के नीचे');
          expect(t.getCenter(menu).dy, lessThan(title.top), reason: 'tab $i: ☰ ऊपर PlayerBar में');
          expect(t.getRect(chip).right, lessThanOrEqualTo(w), reason: 'tab $i');
        }
        await teardown(t);
      });
    }
  }
}
