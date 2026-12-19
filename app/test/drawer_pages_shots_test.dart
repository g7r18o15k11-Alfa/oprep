// साइड पैनल की हर पंक्ति → उसका पन्ना/sheet/सूचना — screenshot (golden PNG), निदेशक-जाँच के लिए।
// 360×640 + 320×640 हिंदी, कुछ English; लंबे पन्ने का नीचे वाला हिस्सा भी; ख़ाली/भरी हालत।
// चलाएँ: flutter test --update-goldens test/drawer_pages_shots_test.dart
//   (सिर्फ़ एक हिस्सा: SHOTS=hi360|hi320|en360|empty flutter test --update-goldens …)
// PNG: test/goldens/drawer/ (gitignored)
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/l10n.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/screens/progress.dart' show ProgressTab;
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/common.dart' show navigatorKey;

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

void _phone(WidgetTester t, double w, {double h = 640}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

/// मेनू की हर पंक्ति (key) — मेनू के क्रम से, और फ़ाइल-नाम के लिए हिंदी नाम की string-key
const rows = <(String, String)>[
  ('drawer_profile_head', '=प्रोफ़ाइल-शीर्ष'),
  ('drawer_exam', '=परीक्षा-बिल्ला'),
  ('dr_ess', 'ess_title'),
  ('dr_notes', 't7_dr_notes'),
  ('dr_ol', 't7_dr_ol'),
  ('dr_mcq', 't7_dr_mcq'),
  ('dr_master', 'mb_entry_title'),
  ('dr_ca', 'dr_ca_all'),
  ('dr_papers', 'dr_papers'),
  ('dr_pyq', 'pyq_practice'),
  ('dr_mistakes', 'mistake_diary'),
  ('dr_jobs', 'c8_dr_jobs'),
  ('dr_jobinfo', 'c8_dr_jobinfo'),
  ('dr_elig', 'c8_dr_elig'),
  ('dr_physical', 'c8_dr_pet'),
  ('dr_syllabus', 'c8_dr_syllabus'),
  ('dr_arcade', 'dr_arcade'),
  ('dr_game_math_gym', 'dr2_gs_math_gym'),
  ('dr_game_math_rain', 'dr2_gs_math_rain'),
  ('dr_game_word_rain', 'dr2_gs_word_rain'),
  ('dr_game_sentence_builder', 'dr2_gs_sentence_builder'),
  ('dr_game_vocab_builder', 'dr2_gs_vocab_builder'),
  ('dr_game_fast_fire', 'dr2_gs_fast_fire'),
  ('dr_game_mcq', 'dr2_gs_mcq'),
  ('dr_game_math_grid', 'dr2_gs_math_grid'),
  ('dr_game_math_dash', 'dr2_gs_math_dash'),
  ('dr_game_monster_battle', 'dr2_gs_monster_battle'),
  ('dr_challenges', 'ch_title'),
  ('dr_loot', 'coinloot_t'),
  ('dr_ai_teacher', 'dr2_ai'),
  ('dr_hub', 'coin_hub_title'),
  ('dr_shop', 'dr_shop'),
  ('dr_video', 'dr_video'),
  ('dr_profile', 'dr_profile'),
  ('dr_change_exam', 'dr_change_exam'),
  ('dr_settings', 'dr_settings'),
  ('dr_privacy', 'dr_privacy'),
  ('dr_help', 'dr_help'),
  ('dr_tour', 'tour_again'),
  ('dr_about', 'about'),
];

/// English में भी खींचे जाने वाले पन्ने
const enRows = {
  'dr_settings', 'dr_profile', 'dr_mistakes', 'dr_jobs', 'dr_hub', 'dr_shop', 'dr_papers', 'dr_elig', 'dr_jobinfo', 'dr_syllabus',
  'dr_arcade', 'dr_ess', 'dr_ca', 'dr_challenges', 'dr_about', 'dr_master', 'dr_ai_teacher', 'dr_physical',
};

String fileBase(int i, String nameKey) {
  final raw = nameKey.startsWith('=') ? nameKey.substring(1) : const S('hi').t(nameKey);
  final clean = raw.replaceAll(RegExp(r'[()/—·:]'), ' ').trim().replaceAll(RegExp(r'\s+'), '_');
  return '${(i + 1).toString().padLeft(2, '0')}_$clean';
}

Finder _drawerScroll() => find.descendant(of: find.byKey(const ValueKey('drawer_list')), matching: find.byType(Scrollable)).first;

Future<void> _wait(WidgetTester t, {int rounds = 4}) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    for (var k = 0; k < 4; k++) {
      await t.pump(const Duration(milliseconds: 120));
    }
  }
}

Future<void> _shot(WidgetTester t, String name) async {
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/drawer/$name.png'));
}

/// सबसे बड़ा दिख रहा (hit-testable) खड़ा scroll — लंबे पन्ने का "नीचे" shot
ScrollableState? _mainScroll(WidgetTester t) {
  ScrollableState? best;
  var area = 0.0;
  for (final e in find.byType(Scrollable).hitTestable().evaluate()) {
    final s = (e as StatefulElement).state as ScrollableState;
    if (s.position.axis != Axis.vertical) continue;
    final box = e.renderObject as RenderBox?;
    if (box == null || !box.hasSize) continue;
    final a = box.size.width * box.size.height;
    if (a > area) {
      area = a;
      best = s;
    }
  }
  return best;
}

Future<void> openRow(WidgetTester t, AppState st, String key) async {
  await t.pumpWidget(app(st, const HomeShell()));
  await settle(t);
  t.state<HomeShellState>(find.byType(HomeShell)).openMenu();
  await settle(t);
  final f = find.byKey(ValueKey(key));
  await t.scrollUntilVisible(f, 150, scrollable: _drawerScroll());
  await t.pump();
  final c = Scrollable.ensureVisible(t.element(f), alignment: .5);
  await t.pump();
  await c;
  await settle(t);
  await t.tap(f);
  await _wait(t);
}

Future<void> shootRow(WidgetTester t, AppState st, int i, String key, String nameKey, String suffix) async {
  await openRow(t, st, key);
  final base = fileBase(i, nameKey);
  // खेल का पहली-बार "कैसे खेलें" कार्ड: उसका अलग shot, फिर "समझ गया" दबाकर असली पन्ना
  final gotIt = find.text(st.lang == 'en' ? 'Got it, start!' : 'समझ गया, शुरू करें!');
  if (gotIt.evaluate().isNotEmpty) {
    await _shot(t, '${base}_परिचय$suffix');
    await t.tap(gotIt.first);
    await _wait(t, rounds: 2);
  }
  await _shot(t, '$base$suffix');
  // sheet/पन्ना ऊपर खुला हो तभी (सूचना/टैब बदलने पर घर का scroll नहीं)
  final pushed = navigatorKey.currentState?.canPop() ?? false;
  final sc = pushed ? _mainScroll(t) : null;
  if (sc != null && sc.position.maxScrollExtent > 60) {
    sc.position.jumpTo(sc.position.maxScrollExtent);
    await _wait(t, rounds: 2);
    await _shot(t, '${base}_नीचे$suffix');
  }
  final e = t.takeException();
  expect(e, isNull, reason: '$key: $e');
  navigatorKey.currentState?.popUntil((r) => r.isFirst);
  await settle(t);
  await teardown(t);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final only = Platform.environment['SHOTS'];
  bool want(String set) => only == null || only.isEmpty || only.split(',').contains(set);
  setUpAll(() async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), (call) async => false);
    await _fonts();
  });
  setUp(() => RecordingController.instance = RecordingController(port: FakeRecorderPort()));

  for (final (set, lang, w, suffix) in [('hi360', 'hi', 360.0, ''), ('hi320', 'hi', 320.0, '_320'), ('en360', 'en', 360.0, '_en')]) {
    if (!want(set)) continue;
    group(set, () {
      for (var i = 0; i < rows.length; i++) {
        final (key, nameKey) = rows[i];
        if (lang == 'en' && !enRows.contains(key)) continue;
        testWidgets('$set $key', (t) async {
          _phone(t, w);
          AppDrawer.openAll();
          final st = await seeded(t, lang: lang);
          await shootRow(t, st, i, key, nameKey, suffix);
        });
      }
    });
  }

  if (want('extra')) {
    // "मेरी प्रगति" (टैब, साइड पैनल में पंक्ति नहीं) — निदेशक ने English में भी माँगा
    for (final (lang, w, suffix) in [('hi', 360.0, ''), ('hi', 320.0, '_320'), ('en', 360.0, '_en')]) {
      testWidgets('extra progress $lang ${w.toInt()}', (t) async {
        _phone(t, w);
        final st = await seeded(t, lang: lang);
        await t.pumpWidget(app(st, const HomeShell()));
        await settle(t);
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(4);
        await _wait(t);
        await _shot(t, '00_मेरी_प्रगति_टैब$suffix');
        final sc = t.state<ScrollableState>(find.descendant(of: find.byType(ProgressTab), matching: find.byType(Scrollable)).first);
        if (sc.position.maxScrollExtent > 60) {
          sc.position.jumpTo(sc.position.maxScrollExtent);
          await _wait(t, rounds: 2);
          await _shot(t, '00_मेरी_प्रगति_टैब_नीचे$suffix');
        }
        expect(t.takeException(), isNull);
        await teardown(t);
      });
    }
  }

  if (want('empty')) {
    // ख़ाली हालत: नया छात्र — कोई प्रश्न/ग़लती/टेस्ट/सिक्के नहीं
    const emptyRows = {'dr_mistakes', 'dr_papers', 'dr_hub', 'dr_shop', 'dr_challenges', 'dr_loot', 'dr_arcade', 'dr_ess'};
    for (final (set, lang, w, suffix) in [('empty', 'hi', 360.0, '_ख़ाली'), ('empty', 'hi', 320.0, '_ख़ाली_320'), ('empty', 'en', 360.0, '_ख़ाली_en')]) {
      for (var i = 0; i < rows.length; i++) {
        final (key, nameKey) = rows[i];
        if (!emptyRows.contains(key)) continue;
        testWidgets('empty $lang ${w.toInt()} $key', (t) async {
          _phone(t, w);
          AppDrawer.openAll();
          // seed का "onboarded: false" रास्ता प्रगति/सिक्के नहीं भरता — फिर onboarded मानकर pack गरम
          final st = await seeded(t, lang: lang, onboarded: false);
          st.onboarded = true;
          await t.runAsync(() async {
            await st.repo.manifest('sipahi');
            await st.repo.manifest('daroga');
          });
          await shootRow(t, st, i, key, nameKey, suffix);
        });
      }
      if (set != 'empty') break;
    }
  }
}
