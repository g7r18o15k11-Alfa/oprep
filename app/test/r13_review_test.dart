// समीक्षा 13 (निदेशक का दूसरा फ़ीडबैक, बिहार दरोगा) — सुधारों के टेस्ट + proof-चित्र।
// PNG: flutter test --update-goldens test/r13_review_test.dart → test/goldens/r13/ (gitignored)
//
// 🟠3 एकवचन: "1 runs logged" — progress.dart S.f की जगह t().replaceAll('{n}') करता था (नियम से बच निकलता था)।
// 🟠4 रूम: 360×640 / 320×640 पर स्टार्ट पर्दे के नीचे — विषय/भाग/टॉपिक 3 पंक्ति + "क्या पढ़ेंगे" 3 पट्टी।
// 🟠8 PlayerBar: ID केवल signed-in पर बनता था, और रैंक-पट्टी के साथ ≈7dp तक सिकुड़ता था।
// 🟠5 रिपोर्ट-प्रवाह: ब्लॉक/रिपोर्ट चुनाव · ख़ाली · सबूत बिना (भेजें बंद) · भरा।
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/l10n.dart';
import 'package:oprep/main.dart' show OPrepApp;
import 'package:oprep/screens/report_block.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/study_finder.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/community_ui.dart';
import 'package:oprep/widgets/gfx/game.dart';

import 'comm/comm_pages_shots_test.dart' show fakeShot;
import 'comm/comm_support.dart' as comm;
import 'screens_test.dart' show seeded, settle, teardown;
import 'support/test_fonts.dart';

void _phone(WidgetTester t, {double w = 360, double h = 640}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _shot(WidgetTester t, String name) async {
  await settle(t);
  expect(t.takeException(), isNull, reason: 'overflow: $name');
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/r13/$name.png'));
}

Rect _screen(WidgetTester t) => Offset.zero & t.view.physicalSize / t.view.devicePixelRatio;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
  });

  group('🟠3 एकवचन', () {
    test('समीक्षा में गिनाई keys: 1 पर एकवचन, 2 पर बहुवचन', () {
      const en = S('en'), hi = S('hi');
      expect(en.f('tk_fix_t', {'n': 1}), 'Redo your 1 wrong question');
      expect(en.f('topic_weak_s', {'n': 1}), startsWith('1 wrong question of this topic'));
      expect(en.f('mb_asked_here', {'n': 1}), '1 time in this exam');
      expect(en.f('mb_asked_n', {'n': 1}), 'asked 1 time in all');
      expect(en.f('mb_fire_long', {'n': 1}), 'Asked 1 time in this exam');
      expect(en.f('mb_fire_long', {'n': 4}), 'Asked 4 times in this exam');
      expect(en.f('mb_n_papers', {'n': 1}), '1 full paper');
      expect(hi.f('mb_n_papers', {'n': 1}), '1 पूरा पेपर');
      expect(en.f('pg_empty_pet_runs', {'n': 1}), startsWith('1 run logged'));
      expect(hi.f('pg_empty_pet_runs', {'n': 1}), startsWith('1 दौड़ दर्ज है'));
      expect(en.f('pg_empty_pet_runs', {'n': 3}), startsWith('3 runs logged'));
    });
    test('lib/ में कोई {n} सीधे replaceAll से नहीं भरता (S.f का एकवचन-नियम छूटता है)', () {
      final bad = <String>[];
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        if (f.path.endsWith('l10n.dart')) continue;
        final src = f.readAsStringSync();
        if (src.contains("replaceAll('{n}'")) bad.add(f.path);
      }
      expect(bad, isEmpty);
    });
  });

  // ---------------------------------------------------------------- रूम + PlayerBar (360×640, 320×640, en, 360×800)
  for (final (lang, w, h) in [('hi', 360.0, 640.0), ('hi', 320.0, 640.0), ('en', 360.0, 640.0), ('hi', 360.0, 800.0)]) {
    final tag = '${lang}_${w.toInt()}x${h.toInt()}';
    testWidgets('🟠4 रूम: स्टार्ट · स्टॉप · एंड बिना स्क्रॉल दिखें; 🟠8 PlayerBar में ID-पंक्ति — $tag', (t) async {
      _phone(t, w: w, h: h);
      final st = await seeded(t, lang: lang);
      st.setStudyFinder('sipahi', const FinderSel(sub: 'history', chapter: 'history-1', topic: 'history-1-1').toJson());
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await settle(t);
      t.state<HomeShellState>(find.byType(HomeShell)).setTab(2);
      await settle(t);
      final bar = t.getRect(find.byType(GameNavBar).first);
      for (final k in ['room_start', 'room_pause', 'room_finish', 'finder_subject', 'finder_part', 'finder_topic', 'study_go_notes', 'study_go_ol', 'study_go_mcq']) {
        final r = t.getRect(find.byKey(ValueKey(k)));
        expect(_screen(t).contains(r.bottomRight - const Offset(1, 1)), isTrue, reason: '$k पर्दे के बाहर: $r');
        expect(r.bottom, lessThanOrEqualTo(bar.top + 1), reason: '$k टैब-बार के नीचे छिपा: $r, bar ${bar.top}');
      }
      // ID-पंक्ति: बिना यूज़र नेम = "यूज़र नेम बनाएँ"; पढ़ने लायक ऊँचाई (≥ 14dp)
      final id = find.byKey(const ValueKey('home_make_username'));
      expect(id, findsOneWidget);
      expect(t.getRect(id).height, greaterThanOrEqualTo(14));
      await _shot(t, 'room_$tag');
      await teardown(t);
    });
  }

  for (final (lang, w) in [('hi', 320.0), ('hi', 360.0), ('en', 360.0)]) {
    testWidgets('🟠8 signed-in: ID हर टैब पर, ≥ 14dp ऊँचा — $lang ${w.toInt()}×640', (t) async {
      comm.commPhone(t, w: w, h: 640);
      final st = await comm.make(t, lang: lang);
      await t.pumpWidget(comm.app(st, const HomeShell()));
      await comm.settle(t);
      for (final i in [0, 2, 4, 5]) {
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(i);
        await comm.settle(t);
        final id = find.byKey(const ValueKey('home_username'));
        expect(id.hitTestable(), findsOneWidget, reason: 'tab $i');
        expect(t.getRect(id).height, greaterThanOrEqualTo(14), reason: 'tab $i: ID पढ़ने लायक');
      }
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/r13/playerbar_signed_${lang}_${w.toInt()}x640.png'));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    });
  }

  // ---------------------------------------------------------------- 🟠5 रिपोर्ट-प्रवाह
  for (final (lang, w, h) in [('hi', 360.0, 800.0), ('hi', 320.0, 640.0), ('en', 360.0, 800.0)]) {
    final tag = '${lang}_${w.toInt()}x${h.toInt()}';
    testWidgets('🟠5 ब्लॉक/रिपोर्ट: चुनाव · ख़ाली · सबूत बिना भेजें बंद · भरा — $tag', (t) async {
      comm.commPhone(t, w: w, h: h);
      final st = await comm.make(t, lang: lang);
      late BuildContext ctx;
      Future<void> page() async {
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(comm.app(st, Builder(builder: (c) {
          ctx = c;
          return CommPage(title: st.s.t('mrk_block'), phase: .35, children: const []);
        })));
        await comm.settle(t);
      }

      GameBtn send() => t.widget<GameBtn>(find.byKey(const ValueKey('rb_send')));

      // (1) लाल बटन → दो विकल्प, एक ही शब्द "ब्लॉक" और एक-सी शैली (कोई "रोकें" नहीं)
      await page();
      unawaited(showBlockOrReport(ctx, uid: 'f7', username: 'vikas_123'));
      await comm.settle(t);
      expect(find.byKey(const ValueKey('br_block')), findsOneWidget);
      expect(find.byKey(const ValueKey('br_report')), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.textContaining('रोकें'), findsNothing);
      expect(find.byType(CommStrip), findsNWidgets(2));
      await _shot(t, 'report_1_choice_$tag');

      // (2) ख़ाली रिपोर्ट: चेतावनी सबसे ऊपर, भेजें बंद
      await page();
      unawaited(showCommSheet<bool>(ctx, builder: (_) => const ReportSheet(targetName: 'vikas_123', kind: 'friend', target: 'f7')));
      await comm.settle(t);
      expect(find.byKey(const ValueKey('rb_warn')), findsOneWidget);
      expect(find.text(st.s.t('rb_warn')), findsOneWidget);
      expect(send().onTap, isNull);
      await _shot(t, 'report_2_empty_$tag');

      // (3) कारण + लिखा, पर सबूत नहीं → भेजें फिर भी बंद, कमी में केवल "स्क्रीनशॉट"
      await page();
      unawaited(showCommSheet<bool>(ctx,
          builder: (_) => ReportSheet(targetName: 'vikas_123', kind: 'friend', target: 'f7', initialWhy: 'abuse', initialText: lang == 'hi' ? 'ग्रुप में कल रात 9 बजे गालियाँ लिखीं।' : 'Wrote abuses in the group last night at 9.')));
      await comm.settle(t);
      expect(send().onTap, isNull, reason: 'सबूत बिना रिपोर्ट नहीं जाती');
      expect(find.byKey(const ValueKey('rb_pick')), findsOneWidget);
      expect(find.text(st.s.f('rb_missing', {'x': st.s.t('rb_need_shot')})), findsOneWidget);
      await _shot(t, 'report_3_no_proof_$tag');

      // (4) सबूत जुड़ा → भेजें चालू
      await page();
      final jpg = compressEvidence(fakeShot())!;
      unawaited(showCommSheet<bool>(ctx,
          builder: (_) => ReportSheet(
              targetName: 'vikas_123',
              kind: 'friend',
              target: 'f7',
              initialWhy: 'abuse',
              initialText: lang == 'hi' ? 'ग्रुप में कल रात 9 बजे गालियाँ लिखीं, स्क्रीनशॉट में लाल वाला संदेश।' : 'Wrote abuses in the group last night at 9 — the red message in the screenshot.',
              initialImg: jpg)));
      await comm.settle(t);
      expect(find.byKey(const ValueKey('rb_shot')), findsOneWidget);
      expect(find.byKey(const ValueKey('rb_missing')), findsNothing);
      expect(send().onTap, isNotNull);
      await _shot(t, 'report_4_filled_$tag');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    });
  }
}
