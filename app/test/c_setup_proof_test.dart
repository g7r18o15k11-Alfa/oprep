// खंड C (निदेशक फ़ोन-जाँच, Play v0.5.3, 20 दिसं) — तीनों MCQ-सेटअप (साझा/स्कोप, PYQ, ग़लतियों का अभ्यास) एक ही साझा
// `PracticeStartPage` से: बहुरंगी 3D प्रकार-पट्टियाँ, पूरा लाल "रिकॉर्ड करके खेलें" (चमक + धड़कन + लाल glow), दोनों बटनों के
// ऊपर "रिकॉर्ड करके खेलें और दोस्तों को सोशल मीडिया पर शेयर करें", गिनती-डिब्बे में नीचे-दाएँ हिं/EN — चुनी भाषा उसी MCQ में।
//
// पुराने कोड पर fail: mcq_share_line / mcq_lang_* नहीं थे; EN चुनकर स्टार्ट करने पर खेल के प्रश्न ऐप की भाषा (हिंदी) में ही रहते।
// PNG: flutter test --update-goldens test/c_setup_proof_test.dart → test/goldens/c_setup/
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/engine/study_pick.dart';
import 'package:oprep/screens/mcq_setup.dart';
import 'package:oprep/screens/study.dart' show showPyqPicker;
import 'package:oprep/widgets/common.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show PracticeStartPage, DrillPlayPage, ListDrillSource;

import 'screens_test.dart' show seeded, app, settle;
import 'support/test_fonts.dart';

void _phone(WidgetTester t, {double w = 360, double h = 800, bool still = true}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: still);
}

Future<void> _wait(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await settle(t);
  }
}

Future<void> _shot(WidgetTester t, String name) async {
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/c_setup/$name.png'));
}

Finder get _list => find.descendant(of: find.byKey(const ValueKey('mcq_setup_list')), matching: find.byType(Scrollable)).first;

Future<void> _end(WidgetTester t) async {
  navigatorKey.currentState?.popUntil((r) => r.isFirst);
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 500));
  }
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
}

/// किस सेटअप को खोलना है
Future<void> _open(WidgetTester t, AppState st, String kind) async {
  Future<void> Function(BuildContext) go;
  switch (kind) {
    case 'mcq':
      late Manifest m;
      await t.runAsync(() async => m = await st.repo.manifest('daroga'));
      final pick = StudyPick(subject: m.subject('history')!, scope: PickScope.subject, tab: 2);
      go = (c) => openMcqSetup(c, McqSetup.scope('daroga', pick));
    case 'pyq':
      await t.runAsync(() => st.repo.manifest('daroga'));
      go = (c) => showPyqPicker(c, 'daroga');
    default:
      go = (c) => openMcqSetup(c, McqSetup.mistakes('sipahi'), pageTitle: st.s.t('mk_page_title'));
  }
  await t.pumpWidget(app(st, Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => go(c), child: const Text('go')))))));
  await t.tap(find.text('go'));
  await _wait(t, 10);
  expect(find.byType(PracticeStartPage), findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
    await loadEmojiFonts();
  });

  for (final kind in ['mcq', 'pyq', 'mistakes']) {
    for (final (lang, w, h, tag) in [('hi', 360.0, 800.0, 'hi360x800'), ('hi', 320.0, 640.0, 'hi320x640'), ('en', 360.0, 800.0, 'en360')]) {
      testWidgets('सेटअप $kind $tag: बहुरंगी पट्टियाँ, लाल रिकॉर्ड, शेयर-पंक्ति, हिं/EN', (t) async {
        _phone(t, w: w, h: h);
        final st = await seeded(t, lang: lang);
        await _open(t, st, kind);
        // शेयर-पंक्ति दोनों बटनों के ऊपर
        final line = find.byKey(const ValueKey('mcq_share_line'));
        expect(line, findsOneWidget);
        expect(find.text(lang == 'hi' ? 'रिकॉर्ड करके खेलें और दोस्तों को सोशल मीडिया पर शेयर करें' : 'Record your game and share it with friends on social media'), findsOneWidget);
        final start = t.getRect(find.byKey(const ValueKey('pr_start')));
        final rec = t.getRect(find.byKey(const ValueKey('mcq_record')));
        expect(t.getRect(line).bottom, lessThanOrEqualTo(start.top));
        expect(t.getRect(line).bottom, lessThanOrEqualTo(rec.top));
        expect(rec.right, lessThanOrEqualTo(w), reason: 'रिकॉर्ड बटन कटे नहीं');
        // सब मिक्स पहले, फिर प्रकार (क्रम: सीधा तथ्य, कथन, नकारात्मक…)
        final mixY = t.getRect(find.byKey(const ValueKey('mcq_type_mix'))).top;
        expect(t.getRect(find.byKey(const ValueKey('mcq_type_simple'))).top, greaterThan(mixY));
        await _shot(t, '${kind}_$tag');
        // नीचे तक: गिनती-डिब्बा + नीचे-दाएँ हिं/EN
        await t.scrollUntilVisible(find.byKey(const ValueKey('mcq_lang_row')), 120, scrollable: _list);
        await settle(t);
        expect(find.byKey(const ValueKey('mcq_lang_hi')), findsOneWidget);
        expect(find.byKey(const ValueKey('mcq_lang_en')), findsOneWidget);
        final box = t.getRect(find.byKey(const ValueKey('pr_count_box')));
        final en = t.getRect(find.byKey(const ValueKey('mcq_lang_en')));
        expect(en.right, greaterThan(box.right - 30), reason: 'भाषा-विकल्प दाएँ कोने में');
        await _shot(t, '${kind}_${tag}_bottom');
        expect(t.takeException(), isNull, reason: 'overflow नहीं');
        await _end(t);
      });
    }
  }

  testWidgets('ग़लतियाँ-रूप: जिन प्रकारों में ग़लती नहीं वे फीके (छूने पर कुछ नहीं)', (t) async {
    _phone(t);
    final st = await seeded(t);
    await _open(t, st, 'mistakes');
    expect(find.text('इसमें आपने ग़लती नहीं की'), findsWidgets);
    final dimmed = find.ancestor(of: find.text('इसमें आपने ग़लती नहीं की').first, matching: find.byType(Opacity)).first;
    expect(t.widget<Opacity>(dimmed).opacity, lessThan(1));
    // "एनिमेशन बंद" (यह टेस्ट-फ़ोन) = रिकॉर्ड बटन स्थिर: चमक-रेखा कभी नहीं
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('mcq_record_shine')), findsNothing, reason: 'एनिमेशन बंद = कोई गति नहीं');
    }
    await _end(t);
  });

  testWidgets('हिं/EN: EN चुनकर स्टार्ट → उसी MCQ के प्रश्न English में (हिंदी ऐप में भी)', (t) async {
    _phone(t);
    final st = await seeded(t, lang: 'hi');
    await _open(t, st, 'mcq');
    await t.scrollUntilVisible(find.byKey(const ValueKey('mcq_lang_row')), 120, scrollable: _list);
    await t.tap(find.byKey(const ValueKey('mcq_lang_en')));
    await settle(t);
    await _shot(t, 'lang_en_selected_hi360');
    await t.tap(find.byKey(const ValueKey('pr_start')));
    await t.pump();
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 400));
    }
    final page = t.widget<DrillPlayPage>(find.byType(DrillPlayPage));
    expect(page.config.questionLang, 'en', reason: 'खेल की भाषा-स्थिति सेटअप से');
    final items = (page.source as ListDrillSource).list;
    expect(items.where((i) => i.lang == 'en'), isNotEmpty);
    expect(items.where((i) => i.alt != null).every((i) => i.lang == 'en'), isTrue, reason: 'जिनका English रूप है वे सब English में');
    await _end(t);
  });

  testWidgets('रिकॉर्ड बटन: एनिमेशन चालू = चमक-रेखा का लूप', (t) async {
    _phone(t, still: false);
    final st = await seeded(t);
    await _open(t, st, 'mcq');
    // चक्कर का ~70% (चमक-रेखा बीच में)
    await t.pump(const Duration(milliseconds: 1680 - 1680 % 120));
    var seen = false;
    for (var i = 0; i < 20 && !seen; i++) {
      await t.pump(const Duration(milliseconds: 60));
      seen = find.byKey(const ValueKey('mcq_record_shine')).evaluate().isNotEmpty;
    }
    expect(seen, isTrue, reason: 'चमक-रेखा गुज़रती है');
    await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/c_setup/record_fx_frame_hi360.png'));
    await _end(t);
    await _end(t);
  });
}
