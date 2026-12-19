// साइड पैनल की हर पंक्ति → उसका पन्ना/sheet/सूचना — screenshot (golden PNG), निदेशक-जाँच के लिए।
// 360×640 + 320×640 हिंदी, 360×640 English (हर पंक्ति); लंबे पन्ने का नीचे वाला हिस्सा भी; ख़ाली/भरी हालत।
// चलाएँ: flutter test --update-goldens test/drawer_pages_shots_test.dart
//   (ROW=dr_x,dr_y = सिर्फ़ ये पंक्तियाँ; सिर्फ़ एक हिस्सा: SHOTS=hi360|hi320|en360|en320|empty flutter test --update-goldens …; INNER=0 = "अंदर" वाले नहीं)
// PNG: test/goldens/drawer/ (gitignored)
// दौर 3: हर पन्ने का "अंदर" — मुख्य बटन / पहला टैब / पहला item दबाकर जो खुलता है: NN_<नाम>_अंदर*.png
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/l10n.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/screens/progress.dart' show ProgressTab;
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/common.dart' show navigatorKey;
import 'package:oprep_arcade/oprep_arcade.dart' show ArcadeStrings;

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
  // दौर 7 (निदेशक): "प्रश्न-बारिश" पंक्ति हटी — क्रमांक 24 ख़ाली रखा, ताकि आगे की फ़ाइलों के नाम/क्रमांक न बदलें
  ('-', '=प्रश्न-बारिश_हटाया'),
  ('dr_game_math_grid', 'dr2_gs_math_grid'),
  ('dr_game_math_dash', 'dr2_gs_math_dash'),
  ('dr_game_monster_battle', 'dr2_gs_monster_battle'),
  ('dr_challenges', 'ch_title'),
  ('dr_loot', 'coinloot_t'),
  ('dr_ai_teacher', 'dr2_ai'),
  ('dr_hub', 'coin_hub_title'),
  ('dr_shop', 'dr_shop'),
  ('dr_video', 'dr_video'),
  ('dr_settings', 'dr_settings'),
  ('dr_privacy', 'dr_privacy'),
  ('dr_help', 'dr_help'),
  ('dr_tour', 'tour_again'),
  ('dr_about', 'about'),
];

/// दौर 5 (समीक्षा 09): English (en360) में अब हर पंक्ति — पहले केवल 18 चुनी हुई थीं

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

Finder _k(String k) => find.byKey(ValueKey(k));
Finder _kp(String p) => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith(p));
Finder _path(String glyph) =>
    find.descendant(of: find.byWidgetPredicate((w) => w.runtimeType.toString() == 'WindingPath'), matching: find.text(glyph));

/// हर पन्ने का "अंदर": क्या दबाएँ (पहला मिलने वाला)
final inner = <String, List<Finder Function(AppState st)>>{
  'drawer_profile_head': [(_) => _k('privacy_note_compact')],
  'drawer_exam': [(_) => _k('exam_sheet_all')],
  'dr_ess': [(_) => _kp('kit_')],
  'dr_master': [(_) => _kp('master_subject_')],
  'dr_ca': [(_) => _kp('ca_tab_').at(1)],
  'dr_papers': [(_) => _kp('paper_free_')],
  'dr_mistakes': [(st) => find.text(st.s.t('qf_start'))],
  'dr_jobs': [(_) => _kp('job_')],
  'dr_jobinfo': [(_) => _kp('ji_sec_'), (_) => _k('ji_more')],
  'dr_physical': [(_) => find.textContaining('BMI')],
  'dr_syllabus': [(_) => _kp('sy_subj_')],
  'dr_arcade': [(_) => _kp('arc_strip_')],
  'dr_game_math_gym': [(st) => find.text(ArcadeStrings(st.lang).t('gym.track.add'))],
  'dr_game_math_rain': [(_) => _path('1')],
  'dr_game_word_rain': [(_) => _path('1')],
  'dr_game_sentence_builder': [(st) => find.text(ArcadeStrings(st.lang).t('sb.learn'))],
  'dr_game_vocab_builder': [(_) => find.textContaining('Synonyms')],
  'dr_game_fast_fire': [(_) => find.textContaining('2–20')],
  'dr_game_math_grid': [(st) => find.text(ArcadeStrings(st.lang).t('grid.size4'))],
  'dr_challenges': [(_) => _k('ch_out_arcade')],
  'dr_loot': [(_) => _k('lt_create')],
  'dr_ai_teacher': [(_) => _k('ait_switch')],
  'dr_hub': [(_) => _k('hub_powerups')],
  'dr_shop': [(st) => find.text(st.lang == 'en' ? 'Power-ups' : 'पावर-अप'), (_) => find.textContaining('पावर')],
  'dr_video': [(_) => _k('rs_who_name')],
  'dr_settings': [(st) => find.text(st.s.t('my_level'))],
};

Future<void> _shootInner(WidgetTester t, AppState st, String key, String base, String suffix) async {
  final picks = inner[key];
  if (picks == null) return;
  // "नीचे" वाले shot के बाद ऊपर लौटें (lazy सूची के पहले item फिर बनें) — पर जो नीचे ही है (प्रोफ़ाइल की निजता-पट्टी) वह पहले
  if (!picks.any((p) => p(st).evaluate().isNotEmpty)) {
    final top = _mainScroll(t);
    if (top != null && top.position.pixels > 0) {
      top.position.jumpTo(0);
      await _wait(t, rounds: 1);
    }
  }
  for (final pick in picks) {
    final f = pick(st).hitTestable(at: Alignment.center);
    var all = pick(st);
    if (all.evaluate().isEmpty) continue;
    if (f.evaluate().isEmpty) {
      try {
        final c = Scrollable.ensureVisible(t.element(all.first), alignment: .5);
        await t.pump();
        await c;
        await _wait(t, rounds: 1);
      } catch (_) {}
    }
    all = pick(st).hitTestable();
    if (all.evaluate().isEmpty) continue;
    await t.tap(all.first, warnIfMissed: false);
    await _wait(t);
    final gotIt = find.text(st.lang == 'en' ? 'Got it, start!' : 'समझ गया, शुरू करें!');
    if (gotIt.evaluate().isNotEmpty) {
      await t.tap(gotIt.first);
      await _wait(t, rounds: 2);
    }
    await _shot(t, '${base}_अंदर$suffix');
    return;
  }
  // ignore: avoid_print
  print('अंदर: $key — दबाने लायक कुछ नहीं मिला (${[for (final p in picks) p(st).evaluate().length]})');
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
  if (Platform.environment['INNER'] != '0') await _shootInner(t, st, key, base, suffix);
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
  setUp(() {
    RecordingController.instance = RecordingController(port: FakeRecorderPort());
    // नक़ली आवाज़ (सर/मैम दोनों की आवाज़ "फ़ोन में है") — वरना टेस्ट में असली TTS न होने से AI टीचर "आवाज़ नहीं मिली" दिखाता
    Speaker.instance = FakeSpeaker();
  });

  for (final (set, lang, w, suffix) in [('hi360', 'hi', 360.0, ''), ('hi320', 'hi', 320.0, '_320'), ('en360', 'en', 360.0, '_en'), ('en320', 'en', 320.0, '_en_320')]) {
    // en320 केवल माँगने पर (SHOTS=en320) — दौर 5 की जाँच: English 320 पर भी कुछ न कटे
    if (set == 'en320' ? only?.split(',').contains(set) != true : !want(set)) continue;
    group(set, () {
      for (var i = 0; i < rows.length; i++) {
        final (key, nameKey) = rows[i];
        if (key == '-') continue;
        final onlyRow = Platform.environment['ROW'];
        if (onlyRow != null && onlyRow.isNotEmpty && !onlyRow.split(',').contains(key)) continue;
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
