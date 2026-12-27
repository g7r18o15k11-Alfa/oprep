// AI टीचर v1.2 (खंड L_ai_gate) — नक़ली रिले से: कलम के निशान (steps[].marks), गेट "समझ आया / फिर से समझाओ",
// again (depth 1..3, prev, मुफ़्त), depth-3 सीमा, पुराना रिले (v1.1, बिना marks/again) पर भी सही।
// चलाएँ: flutter test test/ai_gate_test.dart  (सबूत-PNG: --update-goldens → test/goldens/ai_gate/)
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/screens/ai_teacher.dart';
import 'package:oprep/screens/ai_teacher_recharge.dart';

import 'ai_teacher_test.dart' show FakeRelay, answer, q;
import 'screens_test.dart' show seeded, app, teardown, loadImages;
import 'support/test_fonts.dart';

Map<String, Object?> _step(String say, List<String> board, [List<Map<String, Object?>> marks = const []]) => {'say': say, 'board': board, 'marks': marks};

/// v1.2 का धीमा उत्तर: 2 संकेत + 5 कदम, निशान सहित
Map<String, Object?> answerV12({int free = 4, int steps = 5}) => {
  'doubt_id': 'd_v12',
  'kind': 'answer',
  'title': 'प्रतिशत',
  'hints': [
    {
      'say': 'पंद्रह को दस और पाँच में तोड़ो।',
      'board': ['15% = 10% + 5%'],
    },
  ],
  'steps': [
    _step('पहले दस प्रतिशत।', ['360 का 10% = 36'], [
      {'line': 0, 'type': 'circle', 'text': '36'},
    ]),
    _step('पाँच प्रतिशत आधा।', ['36 का आधा = 36 ÷ 2 = 18', '360 का 5% = 18'], [
      {'line': 1, 'type': 'underline', 'text': '360 का 5%'},
      {'line': 0, 'type': 'arrow', 'text': '18'},
    ]),
    _step('जोड़ो।', ['360 का 15% = 36 + 18 = 54'], [
      {'line': 0, 'type': 'box', 'text': '54'},
      {'line': 0, 'type': 'tick', 'text': ''},
    ]),
    _step('याद रखो।', ['10% = शून्य हटाओ'], [
      {'line': 0, 'type': 'star', 'text': 'नहीं-मिलेगा'},
      {'line': 9, 'type': 'wiggle', 'text': 'x'},
    ]),
    _step('जाँचो।', ['54 < 360'], []),
    for (var i = 6; i <= steps; i++) _step('कदम $i।', ['कदम $i = $i'], []),
  ],
  'answer': '54',
  'answer_say': 'उत्तर है चौवन।',
  'practice': {'q': '240 का 15% = ?', 'say': 'अब आप।', 'ans': 36, 'hint': '24 + 12'},
  'src': {'bank': false, 'checked': true, 'bad': []},
  'quota': q(free),
};

Map<String, Object?> againReply(int depth, {int free = 4, String n = '100'}) => {
  'doubt_id': 'd_v12',
  'kind': 'again',
  'depth': depth,
  'steps': [
    _step('सौ का पंद्रह प्रतिशत पंद्रह।', ['$n का 15% = 15'], [
      {'line': 0, 'type': 'circle', 'text': '15%'},
    ]),
    _step('तीन सौ यानी तीन बार सौ।', ['300 = 100 + 100 + 100', '15 + 15 + 15 = 45'], [
      {'line': 1, 'type': 'box', 'text': '45'},
    ]),
  ],
  'answer': '45',
  'answer_say': 'उत्तर पैंतालीस।',
  'practice': {'q': '200 का 15% = ?', 'say': 'अब यह।', 'ans': 30, 'hint': '15 + 15'},
  'src': {'checked': true, 'bad': []},
  'quota': q(free),
};

void _phone(WidgetTester t, double w) {
  addTearDown(t.view.reset);
  t.view.physicalSize = Size(w * 3, 640 * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _pump(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 60));
  }
}

Finder _k(String k) => find.byKey(ValueKey(k));

Future<AppState> _open(WidgetTester t, FakeRelay r, {String lang = 'hi', String mode = 'fast', double w = 360}) async {
  _phone(t, w);
  final st = await seeded(t, lang: lang, onboarded: false);
  await t.runAsync(() => st.store.prefs.setString(AitKeys.mode, mode));
  await t.pumpWidget(app(st, AiTeacherScreen(http: r.call, appId: 'ABCD2345')));
  await _pump(t, 8);
  return st;
}

Future<void> _ask(WidgetTester t, String text) async {
  await t.enterText(_k('ait_input'), text);
  await t.pump();
  await t.tap(_k('ait_send'));
  await _pump(t);
}

Future<void> _tap(WidgetTester t, String k) async {
  await t.ensureVisible(_k(k));
  await t.tap(_k(k));
  await _pump(t);
}

AiTeacherScreenState _state(WidgetTester t) => t.state<AiTeacherScreenState>(find.byType(AiTeacherScreen));

Future<void> _shot(WidgetTester t, String name) async {
  await loadImages(t);
  await _pump(t, 2);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ai_gate/$name.png'));
}

List<AitMark> _marksOf(WidgetTester t, String line) => t.widget<PenLine>(find.byWidgetPredicate((w) => w is PenLine && w.text == line)).marks;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('oprep/device'),
      (call) async => call.method == 'simCountry' ? 'in' : true,
    );
    await loadEmojiFonts();
    await loadAppFonts();
    await loadHandFonts();
  });
  setUp(() {
    Speaker.instance = FakeSpeaker();
    PenLine.instant = true;
  });
  tearDown(() => PenLine.instant = false);

  group('API: marks / again', () {
    test('marks: अधिकतम 2, अनजाना type छोड़ा, पुराना रिले (बिना marks) = ख़ाली', () {
      final st = AitStep.list([
        {
          'say': 'a',
          'board': ['x'],
          'marks': [
            {'line': 0, 'type': 'wiggle', 'text': 'x'},
            {'line': '1', 'type': 'circle', 'text': '36'},
            'bad',
            {'line': 0, 'type': 'star'},
            {'line': 0, 'type': 'tick'},
          ],
        },
        {
          'say': 'b',
          'board': ['y'],
        },
      ]);
      expect(st[0].marks.map((m) => (m.line, m.type, m.text)), [(1, 'circle', '36'), (0, 'star', '')]);
      expect(st[1].marks, isEmpty);
      expect(AitReply(againReply(2)).depth, 2);
      expect(AitReply(answer()).depth, 0);
    });

    test('निशान का अंश: पंक्ति में मिले तो वही, न मिले/ख़ाली तो पूरी पंक्ति', () {
      expect(aitMarkRange('360 का 10% = 36', const AitMark(0, 'circle', '10%')), (7, 10));
      expect(aitMarkRange('360 का 10% = 36', const AitMark(0, 'circle', ' 36 ')), (13, 15), reason: '"360" का हिस्सा नहीं, अलग 36');
      expect(aitMarkRange('360 का 5% = 18', const AitMark(0, 'underline', '360 का 5%')), (0, 9));
      expect(aitMarkRange('3600 + 360', const AitMark(0, 'circle', '36')), (0, 2), reason: 'अलग मेल न हो तो पहला');
      expect(aitMarkRange('360 का 10% = 36', const AitMark(0, 'box', '999')), (0, 15));
      expect(aitMarkRange('abc', const AitMark(0, 'tick', '')), (0, 3));
    });
  });

  testWidgets('कलम के निशान: सही पंक्ति पर, अंश पर घेरा (पूरी पंक्ति नहीं); न मिले तो पूरी पंक्ति; सीमा से बाहर की पंक्ति पास वाली पर', (t) async {
    final r = FakeRelay()..asks.add((200, answerV12()));
    await _open(t, r);
    t.view.physicalSize = Size(t.view.physicalSize.width, t.view.physicalSize.height * 1.3); // सारी पंक्तियाँ एक साथ बनी रहें (नीचे शिकायत की पंक्ति भी है)
    AitMarkPainter.lastRects.clear();
    await _ask(t, '360 का 15% कैसे?');
    expect(_marksOf(t, '360 का 10% = 36').single.type, 'circle');
    expect(_marksOf(t, '36 का आधा = 36 ÷ 2 = 18').single.type, 'arrow');
    expect(_marksOf(t, '360 का 5% = 18').single.type, 'underline');
    expect(_marksOf(t, '360 का 15% = 36 + 18 = 54').map((m) => m.type), ['box', 'tick']);
    expect(_marksOf(t, '10% = शून्य हटाओ').map((m) => m.type), ['star'], reason: 'wiggle छोड़ा');
    expect(_marksOf(t, '54 < 360'), isEmpty);
    expect(_k('ait_marks'), findsNWidgets(5), reason: '5 पंक्तियों पर निशान');
    await t.pump();
    final types = AitMarkPainter.lastRects.map((e) => e.$1).toSet();
    expect(types, containsAll(['circle', 'underline', 'arrow', 'box', 'tick', 'star']));
    // घेरा केवल "36" (आख़िरी अंश) पर — पंक्ति की चौड़ाई से बहुत छोटा, और दाईं ओर
    final line = t.getSize(find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == '360 का 10% = 36'));
    final circ = AitMarkPainter.lastRects.lastWhere((e) => e.$1 == 'circle').$2;
    expect(circ.width, lessThan(line.width * .35));
    expect(circ.left, greaterThan(line.width * .55));
    // ★ का अंश पंक्ति में नहीं → पूरी पंक्ति
    final star = AitMarkPainter.lastRects.lastWhere((e) => e.$1 == 'star').$2;
    final sl = t.getSize(find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == '10% = शून्य हटाओ'));
    expect(star.left, closeTo(0, 1));
    expect(star.width, closeTo(sl.width, 5));
    expect(t.takeException(), isNull);
    await teardown(t);
  });

  testWidgets('पुराना रिले (v1.1, बिना marks): कोई निशान नहीं, हल वैसा ही, गेट दिखता है', (t) async {
    final r = FakeRelay()..asks.add((200, answer(hints: false)));
    await _open(t, r);
    await _ask(t, '360 का 15%?');
    expect(find.text('15% = 36 + 18 = 54'), findsOneWidget);
    expect(_k('ait_marks'), findsNothing);
    expect(_k('aitg_ok'), findsOneWidget);
    expect(_k('aitg_again'), findsOneWidget);
    expect(t.takeException(), isNull);
    await teardown(t);
  });

  testWidgets('धीरे: 4–7 कदम (यहाँ 7) सब लिखे, ①…⑦, फिर गेट; 320 पर overflow नहीं', (t) async {
    final r = FakeRelay()..asks.add((200, answerV12(steps: 7)));
    await _open(t, r, mode: 'slow', w: 320);
    await _ask(t, '360 का 15% कैसे?');
    expect(_k('ait_next'), findsOneWidget, reason: 'पहले संकेत');
    expect(_k('aitg_ok'), findsNothing, reason: 'संकेत पर गेट नहीं');
    for (var i = 1; i <= 7; i++) {
      expect(_k('aitg_ok'), findsNothing, reason: 'कदम $i से पहले गेट नहीं');
      await _tap(t, 'ait_next');
    }
    for (final l in ['कदम 6 = 6', 'कदम 7 = 7']) {
      expect(find.text(l), findsOneWidget, reason: l);
    }
    expect(find.text('7', skipOffstage: false), findsOneWidget, reason: 'सातवाँ क्रमांक');
    expect(_k('ait_answer'), findsOneWidget);
    expect(_k('aitg_ok'), findsOneWidget);
    expect(t.takeException(), isNull);
    await teardown(t);
  });

  testWidgets('गेट: पूरा हल लिखने के बाद केवल दो बटन; "समझ आया" → अभ्यास / और पूछें / नया सवाल', (t) async {
    final r = FakeRelay()..asks.add((200, answerV12()));
    final st = await _open(t, r);
    await _ask(t, '360 का 15% कैसे?');
    expect(_k('aitg_ok'), findsOneWidget);
    expect(_k('aitg_again'), findsOneWidget);
    for (final k in ['ait_practice', 'ait_more', 'ait_new']) {
      expect(_k(k), findsNothing, reason: k);
    }
    expect(find.text(st.s.t('aitg_gate_line')), findsOneWidget);
    // बटन तिरछी पट्टी, 40–44dp
    final h = t.getSize(_k('aitg_ok')).height;
    expect(h, inInclusiveRange(40, 50));
    await _tap(t, 'aitg_ok');
    expect(_state(t).gateOpen, isFalse);
    for (final k in ['ait_practice', 'ait_more', 'ait_new']) {
      expect(_k(k), findsOneWidget, reason: k);
    }
    expect(find.text(st.s.t('aitg_ok_line')), findsOneWidget);
    expect(r.askBodies.length, 1, reason: '"समझ आया" पर कोई अनुरोध नहीं');
    await teardown(t);
  });

  testWidgets('फिर से समझाओ: follow {doubt_id, again, depth 1, prev} → नया पन्ना, शीर्ष, नए कदम + निशान, उत्तर, फिर गेट; गिनती नहीं कटती', (t) async {
    final r = FakeRelay()
      ..asks.add((200, answerV12(free: 4)))
      ..asks.add((200, againReply(1, free: 4)));
    final st = await _open(t, r);
    await _ask(t, '360 का 15% कैसे?');
    expect(find.text(st.s.f('ait_left', {'t': 5, 'n': 4})), findsOneWidget);
    await _tap(t, 'aitg_again');
    final b = r.askBodies[1];
    final f = b['follow'] as Map;
    expect(f['doubt_id'], 'd_v12');
    expect(f['again'], isTrue);
    expect(f['depth'], 1);
    expect(f['prev'], startsWith('360 का 10% = 36 ; 36 का आधा = 36 ÷ 2 = 18 ; 360 का 5% = 18 ; '));
    expect(b['teacher'], 'r');
    expect(b['lang'], 'hi');
    expect(find.text('360 का 10% = 36'), findsNothing, reason: 'पुराना पन्ना साफ़');
    expect(_k('aitg_head'), findsOneWidget);
    expect(find.text(st.s.t('aitg_head')), findsOneWidget);
    expect(find.text('100 का 15% = 15'), findsOneWidget);
    expect(_marksOf(t, '100 का 15% = 15').single.type, 'circle');
    expect(find.text('${st.s.t('ait_answer')} = 45'), findsOneWidget);
    expect(_k('aitg_tag'), findsOneWidget);
    expect(find.text(st.s.f('aitg_tag', {'n': 1})), findsOneWidget);
    expect(_state(t).againDepth, 1);
    expect(_k('aitg_again'), findsOneWidget, reason: 'फिर गेट');
    expect(find.text(st.s.f('ait_left', {'t': 5, 'n': 4})), findsOneWidget, reason: 'गिनती नहीं कटी');
    await teardown(t);
  });

  testWidgets('पुराना रिले (बिना per_tap): "फिर से" 0 बचे पर भी चलता है; रिले 402 दे तो हल वहीं, "कल फिर" की पंक्ति, दोबारा दबा सकते हैं', (t) async {
    final r = FakeRelay()
      ..asks.add((200, answerV12(free: 0)))
      ..asks.add((402, {'need': 'refill', 'quota': q(0)}))
      ..asks.add((200, againReply(1, free: 0)));
    final st = await _open(t, r);
    await _ask(t, '360 का 15% कैसे?');
    await _tap(t, 'aitg_again');
    expect(find.byType(AitRechargeScreen), findsNothing, reason: 'यह Play वाला build है');
    expect(find.text(st.s.t('ait_free_done')), findsWidgets);
    expect(_state(t).againDepth, 0);
    expect(_k('aitg_again'), findsOneWidget, reason: 'दोबारा दबा सकते हैं');
    await t.drag(_k('ait_board_list'), const Offset(0, 900));
    await _pump(t);
    expect(find.text('360 का 10% = 36'), findsOneWidget, reason: 'चल रहा हल वहीं रहता है');
    await _tap(t, 'aitg_again');
    expect(find.text('100 का 15% = 15'), findsOneWidget);
    expect((r.askBodies[2]['follow'] as Map)['depth'], 1, reason: 'विफल पर depth नहीं बढ़ी');
    await teardown(t);
  });

  testWidgets('depth 3 सीमा: 1 → 2 → 3, हर बार prev = पिछली समझाइश; 3 के बाद "फिर से" नहीं, "और पूछें" की ओर', (t) async {
    final r = FakeRelay()
      ..asks.add((200, answerV12()))
      ..asks.add((200, againReply(1, n: '100')))
      ..asks.add((200, againReply(2, n: '10')))
      ..asks.add((200, againReply(3, n: '20')));
    final st = await _open(t, r);
    await _ask(t, '360 का 15% कैसे?');
    for (var d = 1; d <= 3; d++) {
      await _tap(t, 'aitg_again');
      expect(_state(t).againDepth, d);
    }
    final fs = [for (final b in r.askBodies.skip(1)) b['follow'] as Map];
    expect(fs.map((f) => f['depth']), [1, 2, 3]);
    expect(fs[1]['prev'], '100 का 15% = 15 ; 300 = 100 + 100 + 100 ; 15 + 15 + 15 = 45');
    expect(fs[2]['prev'], startsWith('10 का 15% = 15'));
    expect(_k('aitg_again'), findsNothing);
    expect(_k('aitg_ok'), findsNothing);
    expect(_k('ait_more'), findsOneWidget);
    expect(_k('ait_practice'), findsOneWidget);
    expect(find.text(st.s.t('aitg_max')), findsOneWidget);
    expect(find.text(st.s.f('aitg_tag', {'n': 3})), findsOneWidget);
    await _state(t).again(); // सीधा बुलाने पर भी कोई अनुरोध नहीं
    await _pump(t);
    expect(r.askBodies.length, 4);
    await teardown(t);
  });

  testWidgets('पुराना रिले (v1.1) "फिर से" को साधारण follow मानता है → छोटा जवाब कार्ड में, साफ़ पंक्ति, बटन बंद', (t) async {
    final r = FakeRelay()
      ..asks.add((200, answerV12()))
      ..asks.add((
        200,
        {
          'doubt_id': 'd_v12',
          'kind': 'follow',
          'say': 'दस प्रतिशत यानी दसवाँ हिस्सा।',
          'board': ['360 ÷ 10 = 36'],
          'quota': q(4),
        },
      ));
    final st = await _open(t, r);
    await _ask(t, '360 का 15% कैसे?');
    await _tap(t, 'aitg_again');
    expect(_k('ait_follow_card'), findsOneWidget);
    expect(find.text('360 ÷ 10 = 36'), findsOneWidget);
    expect(find.text('${st.s.t('ait_answer')} = 54', skipOffstage: false), findsOneWidget, reason: 'मूल हल बना रहता है');
    expect(find.text(st.s.t('aitg_old')), findsOneWidget);
    expect(_k('aitg_again'), findsNothing);
    expect(_k('ait_more'), findsOneWidget);
    expect(_state(t).againDepth, 0);
    await teardown(t);
  });

  for (final code in [0, 429, 503, 500]) {
    testWidgets('"फिर से" पर $code: depth नहीं बढ़ती, हल बना रहता है, गेट फिर से', (t) async {
      final r = FakeRelay()..asks.add((200, answerV12()));
      final st = await _open(t, r);
      await _ask(t, '360 का 15% कैसे?');
      // 0 = नेटवर्क-फ़ेल: ऐप Drive फिर पढ़कर एक बार और भेजता है — दोनों बार 0
      for (var i = 0; i < (code == 0 ? 2 : 1); i++) {
        r.asks.add((code, {'error': 'x'}));
      }
      await _tap(t, 'aitg_again');
      expect(_state(t).againDepth, 0);
      expect(find.text('${st.s.t('ait_answer')} = 54', skipOffstage: false), findsOneWidget);
      expect(_k('aitg_again'), findsOneWidget);
      final line = switch (code) {
        429 => 'ait_e429',
        503 => 'ait_e503',
        0 => 'ait_enet',
        _ => 'aitg_fail',
      };
      expect(find.text(st.s.t(line)), findsOneWidget);
      await teardown(t);
    });
  }

  // ---------------------------------------------------------------- सबूत-PNG
  for (final (w, lang) in [(360.0, 'hi'), (320.0, 'hi'), (360.0, 'en')]) {
    testWidgets('सबूत $lang ${w.toInt()}: निशान + गेट, फिर "फिर से" पन्ना, फिर depth-3', (t) async {
      final en = lang == 'en';
      // English: बोर्ड-पंक्तियाँ अंग्रेज़ी, बोलने वाले पाठ (say) भी अंग्रेज़ी — जैसा रिले lang "en" पर देता है
      Object? say(Object? v, [String? k]) => switch (v) {
        Map() => <String, Object?>{for (final e in v.entries) '${e.key}': say(e.value, '${e.key}')},
        List() => [for (final x in v) say(x, k)],
        String() when (k == 'say' || k == 'answer_say' || k == 'q' || k == 'hint' || k == 'title' || k == 'text') && aitHasDevanagari(v) => 'Okay, look here.',
        _ => v,
      };
      Map<String, Object?> tr(Map<String, Object?> m) => en
          ? say(jsonDecode(jsonEncode(m).replaceAll('का 10%', 'x 10%').replaceAll('का 15%', 'x 15%').replaceAll('का 5%', 'x 5%').replaceAll('का आधा', 'half').replaceAll('शून्य हटाओ', 'drop a zero').replaceAll(' का', ' x'))) as Map<String, Object?>
          : m;
      final r = FakeRelay()
        ..asks.add((200, tr(answerV12())))
        ..asks.add((200, tr(againReply(1))))
        ..asks.add((200, tr(againReply(2, n: '10'))))
        ..asks.add((200, tr(againReply(3, n: '20'))));
      await _open(t, r, lang: lang, w: w);
      await _ask(t, en ? '15% of 360?' : '360 का 15% कैसे?');
      final tag = '${lang}_${w.toInt()}';
      expect(t.takeException(), isNull);
      await _shot(t, '1_gate_marks_$tag');
      await _tap(t, 'aitg_again');
      expect(t.takeException(), isNull);
      await _shot(t, '2_again_$tag');
      await _tap(t, 'aitg_again');
      await _tap(t, 'aitg_again');
      expect(t.takeException(), isNull);
      await _shot(t, '3_depth3_$tag');
      await teardown(t);
    });
  }
}
