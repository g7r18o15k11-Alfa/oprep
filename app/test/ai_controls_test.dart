// AI टीचर, 25 दिसं (निदेशक की v0.5.7 फ़ोन-जाँच): डाउट के जवाब में चार नियंत्रण (बोलने की गति − / +, धीरे / तेज़ पढ़ाएँ),
// "अगला स्टेप", चलती कलम, और अभ्यास पर "स्किप करें" / "आप समझाइए"। इनमें से किसी से छात्र का डाउट नहीं कटता।
// चलाएँ: flutter test test/ai_controls_test.dart --no-pub --update-goldens  (सबूत-PNG: test/goldens/ai_controls/)
import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/screens/ai_teacher.dart';

import 'ai_gate_test.dart' show answerV12, againReply;
import 'ai_teacher_test.dart' show FakeRelay, q;
import 'screens_test.dart' show seeded, app, teardown, loadImages;
import 'support/test_fonts.dart';

/// असली बोलने जैसा: speak तब तक चलता है जब तक [finish] या stop न हो
class _SlowSpeaker extends FakeSpeaker {
  Completer<void>? _c;
  @override
  Future<SpeakResult> speak(String text, String lang, {String? voice, double speed = 1}) async {
    await super.speak(text, lang, voice: voice, speed: speed);
    final c = _c = Completer<void>();
    await c.future;
    return SpeakResult.ok;
  }

  void finish() {
    final c = _c;
    if (c != null && !c.isCompleted) c.complete();
  }

  @override
  Future<void> stop() async {
    finish();
    await super.stop();
  }
}

Finder _k(String k) => find.byKey(ValueKey(k));

Future<void> _pump(WidgetTester t, [int n = 12, int ms = 60]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(Duration(milliseconds: ms));
  }
}

Future<AppState> _open(WidgetTester t, FakeRelay r, {String lang = 'hi', String mode = 'slow', double w = 360, double h = 640, double? speed}) async {
  addTearDown(t.view.reset);
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  final st = await seeded(t, lang: lang, onboarded: false);
  await t.runAsync(() async {
    await st.store.prefs.setString(AitKeys.mode, mode);
    if (speed != null) await st.store.prefs.setDouble(AitKeys.speed, speed);
  });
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
  await t.tap(_k(k));
  await _pump(t);
}

Future<void> _shot(WidgetTester t, String name) async {
  await loadImages(t);
  await _pump(t, 1);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ai_controls/$name.png'));
}

AiTeacherScreenState _state(WidgetTester t) => t.state<AiTeacherScreenState>(find.byType(AiTeacherScreen));

Map<String, Object?> _short({String last = '360 का 15% = 36 + 18 = 54'}) => {
  'doubt_id': 'd_v12',
  'kind': 'follow',
  'say': 'दस प्रतिशत निकालो और उसका आधा जोड़ दो।',
  'board': ['360 का 10% = 36', last],
  'quota': q(4),
};

Map<String, Object?> _solved({bool checked = true, String ans = '36'}) => {
  'doubt_id': 'd_v12',
  'kind': 'again',
  'depth': 1,
  'steps': [
    {
      'say': 'पहले दो सौ चालीस का दस प्रतिशत, चौबीस।',
      'board': ['240 का 10% = 24'],
      'marks': [
        {'line': 0, 'type': 'circle', 'text': '24'},
      ],
    },
    {
      'say': 'उसका आधा बारह जोड़ो।',
      'board': ['240 का 15% = 24 + 12 = $ans'],
      'marks': [],
    },
  ],
  'answer': ans,
  'answer_say': 'उत्तर छत्तीस।',
  'practice': {'q': '120 का 15% = ?', 'say': 'अब यह।', 'ans': 18, 'hint': '12 + 6'},
  'src': {'checked': checked, 'bad': []},
  'quota': q(4),
};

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

  testWidgets('चारों नियंत्रण पहले संकेत से गेट के बाद तक दिखते हैं; "अगला" नहीं, "अगला स्टेप"', (t) async {
    final r = FakeRelay()..asks.add((200, answerV12()));
    await _open(t, r);
    expect(_k('ait_controls'), findsNothing, reason: 'डाउट से पहले नहीं');
    await _ask(t, '360 का 15% कैसे?');
    void four() {
      for (final k in ['ait_spd_dn', 'ait_spd_up', 'ait_slower', 'ait_faster']) {
        expect(_k(k).hitTestable(), findsOneWidget, reason: k);
      }
    }

    four();
    expect(find.text('अगला स्टेप'), findsOneWidget);
    expect(find.text('अगला'), findsNothing);
    for (var i = 0; i < 5; i++) {
      await _tap(t, 'ait_next');
      four();
    }
    expect(_k('aitg_ok'), findsOneWidget);
    await _tap(t, 'aitg_ok');
    four();
    expect(r.askBodies.length, 1);
    await teardown(t);
  });

  testWidgets('गति: − / + से बदलती है, याद रहती है, बोलते-बोलते वही वाक्य नई गति से; pitch/आवाज़ वही', (t) async {
    final slow = _SlowSpeaker();
    Speaker.instance = slow;
    final r = FakeRelay()..asks.add((200, answerV12()));
    final st = await _open(t, r);
    await _ask(t, '360 का 15% कैसे?');
    expect(slow.said.single.$1, 'पंद्रह को दस और पाँच में तोड़ो।');
    expect(slow.speeds.single, 1.0);
    await _tap(t, 'ait_spd_dn');
    expect(slow.said.map((e) => e.$1), ['पंद्रह को दस और पाँच में तोड़ो।', 'पंद्रह को दस और पाँच में तोड़ो।']);
    expect(slow.speeds, [1.0, .85]);
    expect(slow.voices, ['m', 'm']);
    expect(find.text('0.85×'), findsOneWidget);
    expect(st.store.prefs.getDouble(AitKeys.speed), .85);
    slow.finish();
    await _pump(t);
    expect(slow.said.length, 2, reason: 'पूरा होने पर दोबारा नहीं');
    for (var i = 0; i < 6; i++) {
      await _tap(t, 'ait_spd_up');
    }
    expect(find.text('1.5×'), findsOneWidget);
    expect(r.askBodies.length, 1);
    await teardown(t);
  });

  testWidgets('"अगला स्टेप" चल रहे कदम पर भी चलता है: बोलना रुकता है, कुछ छूटता नहीं', (t) async {
    final slow = _SlowSpeaker();
    Speaker.instance = slow;
    final r = FakeRelay()..asks.add((200, answerV12()));
    await _open(t, r);
    await _ask(t, '360 का 15% कैसे?');
    for (var i = 0; i < 5; i++) {
      await _tap(t, 'ait_next');
    }
    // आख़िरी कदम बोल रहे हैं; उत्तर अभी बाकी
    expect(find.text('54 < 360'), findsOneWidget);
    expect(_k('ait_next'), findsNothing);
    slow.finish();
    await _pump(t);
    slow.finish();
    await _pump(t);
    expect(_k('ait_answer'), findsOneWidget);
    expect(_k('aitg_ok'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('तेज़ पढ़ाएँ → छोटा तरीका (follow, मुफ़्त); धीरे → वही पूरा हल बिना नए अनुरोध; फिर तेज़ → नया अनुरोध नहीं; फिर धीरे ×2 → again', (t) async {
    final r = FakeRelay()
      ..asks.add((200, answerV12()))
      ..asks.add((200, _short()))
      ..asks.add((200, againReply(1)));
    final st = await _open(t, r);
    await _ask(t, '360 का 15% कैसे?');
    await _tap(t, 'ait_next'); // कदम 1 तक
    await _tap(t, 'ait_faster');
    final f = r.askBodies[1]['follow'] as Map;
    expect(f['doubt_id'], 'd_v12');
    expect(f['q'], contains('शॉर्टकट'));
    expect(find.text(st.s.t('aitf_head')), findsOneWidget);
    expect(find.text('360 का 15% = 36 + 18 = 54'), findsOneWidget);
    expect(_k('ait_answer'), findsOneWidget);
    expect(_k('ait_next'), findsNothing, reason: 'छोटा तरीका एक साथ');
    expect(_k('aitg_ok'), findsOneWidget);
    expect(st.store.prefs.getString(AitKeys.mode), 'fast');
    await _tap(t, 'ait_faster');
    expect(find.text(st.s.t('aitf_max')), findsOneWidget);
    await _tap(t, 'ait_slower');
    expect(r.askBodies.length, 2, reason: 'पूरा हल फ़ोन में ही था');
    expect(find.text('360 का 10% = 36'), findsOneWidget);
    expect(find.text('54 < 360'), findsNothing, reason: 'एक-एक कदम');
    expect(_k('ait_next'), findsOneWidget);
    await _tap(t, 'ait_faster');
    expect(r.askBodies.length, 2, reason: 'छोटा तरीका याद था');
    await _tap(t, 'ait_slower');
    await _tap(t, 'ait_slower');
    expect(r.askBodies.length, 3);
    expect((r.askBodies[2]['follow'] as Map)['again'], isTrue);
    expect(find.text('100 का 15% = 15'), findsOneWidget);
    expect(_state(t).againDepth, 1);
    expect(find.text(st.s.f('ait_left', {'t': 5, 'n': 4})), findsOneWidget, reason: 'डाउट नहीं कटा');
    await teardown(t);
  });

  testWidgets('ग़लत शॉर्टकट (उत्तर न मिले) या नेटवर्क-फ़ेल → नहीं दिखता, हल वहीं से आगे चलता है', (t) async {
    final r = FakeRelay()
      ..asks.add((200, answerV12()))
      ..asks.add((200, _short(last: '360 का 15% = 45')))
      ..asks.add((503, {'error': 'busy'}));
    final st = await _open(t, r);
    await _ask(t, '360 का 15% कैसे?');
    await _tap(t, 'ait_next');
    await _tap(t, 'ait_faster');
    expect(find.text('360 का 15% = 45'), findsNothing);
    expect(find.text(st.s.t('aitf_fail')), findsOneWidget);
    await _tap(t, 'ait_faster');
    expect(find.text(st.s.t('ait_e503')), findsOneWidget);
    expect(find.text('360 का 10% = 36', skipOffstage: false), findsOneWidget);
    await _tap(t, 'ait_next');
    expect(find.text('360 का 5% = 18', skipOffstage: false), findsOneWidget, reason: 'कदम 2');
    await teardown(t);
  });

  testWidgets('और पूछें बीच में: जवाब के बाद हल का छूटा हिस्सा वहीं से', (t) async {
    final slow = _SlowSpeaker();
    Speaker.instance = slow;
    final r = FakeRelay()
      ..asks.add((200, answerV12()))
      ..asks.add((200, _short()));
    await _open(t, r, mode: 'fast');
    await _ask(t, '360 का 15% कैसे?');
    expect(_k('ait_input'), findsOneWidget, reason: 'बटन दबाए बिना ही लिख सकते हैं');
    expect(_k('ait_more'), findsNothing);
    await _ask(t, 'क्यों?');
    expect((r.askBodies.last['follow'] as Map)['q'], 'क्यों?', reason: 'हल के बीच लिखा सवाल इसी डाउट पर, नया डाउट नहीं');
    slow.finish();
    await _pump(t);
    expect(_k('ait_next'), findsOneWidget);
    await _tap(t, 'ait_next');
    for (var i = 0; i < 8; i++) {
      slow.finish();
      await _pump(t, 4);
    }
    expect(find.text('54 < 360', skipOffstage: false), findsOneWidget);
    expect(_k('ait_answer', ), findsOneWidget);
    await teardown(t);
  });

  Future<AppState> toPractice(WidgetTester t, FakeRelay r, {String lang = 'hi', String mode = 'fast', double w = 360}) async {
    final st = await _open(t, r, lang: lang, mode: mode, w: w);
    await _ask(t, '360 का 15% कैसे?');
    while (_k('ait_next').evaluate().isNotEmpty) {
      await _tap(t, 'ait_next');
    }
    await _tap(t, 'aitg_ok');
    await _tap(t, 'ait_practice');
    return st;
  }

  testWidgets('स्किप करें: सवाल हटता है, ग़लत नहीं गिना, कोई अनुरोध नहीं; मन हो तो लौट सकते हैं', (t) async {
    final r = FakeRelay()..asks.add((200, answerV12()));
    final st = await toPractice(t, r);
    expect(find.text('स्किप करें'), findsOneWidget);
    expect(find.text('आप समझाइए'), findsOneWidget);
    await _tap(t, 'ait_skip');
    expect(_k('ait_pad'), findsNothing);
    expect(_k('ait_practice_q'), findsNothing);
    expect(find.byIcon(Icons.close_rounded), findsNothing);
    expect(find.text(st.s.t('aitp_skip_line')), findsOneWidget);
    expect(r.askBodies.length, 1);
    await _tap(t, 'ait_practice');
    expect(_k('ait_practice_q'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('आप समझाइए: वही सवाल टीचर हल करते हैं, डाउट नहीं कटता, ग़लत नहीं गिना; फिर नया मिलता-जुलता अभ्यास', (t) async {
    final r = FakeRelay()
      ..asks.add((200, answerV12()))
      ..asks.add((200, _solved()))
      ..asks.add((200, againReply(1)));
    final st = await toPractice(t, r);
    await _tap(t, 'ait_explain');
    final f = r.askBodies[1]['follow'] as Map;
    expect(f['again'], isTrue);
    expect(f['prev'], contains('240 का 15% = ?'));
    expect(f['q'], contains('240 का 15% = ?'));
    expect(_k('ait_practice_q'), findsOneWidget);
    expect(find.text('240 का 10% = 24'), findsOneWidget);
    expect(find.text('${st.s.t('ait_answer')} = 36'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsNothing);
    expect(find.text(st.s.f('ait_left', {'t': 5, 'n': 4})), findsOneWidget);
    // गेट पर "फिर से" भी इसी सवाल पर
    await _tap(t, 'aitg_again');
    expect((r.askBodies[2]['follow'] as Map)['prev'], allOf(contains('240 का 15% = ?'), contains('240 का 10% = 24')));
    await _tap(t, 'aitg_ok');
    expect(_k('ait_practice'), findsOneWidget);
    await teardown(t);
  });

  for (final (name, res) in [
    ('नेटवर्क/सेवा बंद', (503, <String, Object?>{'error': 'busy'})),
    ('बिना-जाँचा और अलग उत्तर', (200, _solved(checked: false, ans: '40'))),
  ]) {
    testWidgets('आप समझाइए, $name: संकेत और पक्का उत्तर फिर भी मिलता है', (t) async {
      final r = FakeRelay()
        ..asks.add((200, answerV12()))
        ..asks.add(res);
      final st = await toPractice(t, r);
      await _tap(t, 'ait_explain');
      expect(find.text('24 + 12'), findsOneWidget);
      expect(find.text('${st.s.t('ait_answer')} = 36'), findsOneWidget);
      expect(find.textContaining('40'), findsOneWidget, reason: 'केवल सवाल वाला 240');
      await teardown(t);
    });
  }

  testWidgets('ख़र्च की सीमा: एक डाउट पर 8 नए जवाब; उसके बाद अनुरोध नहीं, पर "आप समझाइए" संकेत और उत्तर देता रहता है', (t) async {
    final r = FakeRelay()..asks.add((200, answerV12()));
    for (var i = 0; i < 12; i++) {
      r.asks.add((200, _solved()));
    }
    final st = await toPractice(t, r);
    for (var i = 0; i < 9; i++) {
      await _tap(t, 'ait_explain');
      expect(_k('ait_answer'), findsOneWidget);
      await _tap(t, 'aitg_ok');
      if (i < 8) await _tap(t, 'ait_practice');
    }
    expect(r.askBodies.length, 1 + 8);
    await _tap(t, 'ait_faster');
    expect(find.text(st.s.t('aitx_max')), findsOneWidget);
    expect(r.askBodies.length, 1 + 8);
    await teardown(t);
  });

  test('aitNum: सीधी संख्या ही', () {
    expect([for (final x in ['54', '10 दिन', '₹1,000', '2.5 घंटे', '5 ÷ 4', '15%', '20 और 30', 'दसवाँ']) aitNum(x)], [54, 10, 1000, 2.5, null, null, null, null]);
  });

  for (final (w, lang) in [(360.0, 'hi'), (320.0, 'hi'), (320.0, 'en'), (360.0, 'en')]) {
    testWidgets('नाप $lang ${w.toInt()}: नियंत्रण 38+dp ऊँचे, स्क्रीन के अंदर, बोर्ड बड़ा; अभ्यास-पट भी', (t) async {
      final r = FakeRelay()..asks.add((200, answerV12()));
      await _open(t, r, w: w, lang: lang);
      await _ask(t, '360 का 15% कैसे?');
      expect(t.takeException(), isNull);
      for (final k in ['ait_spd_dn', 'ait_spd_up', 'ait_slower', 'ait_faster']) {
        final b = t.getRect(_k(k));
        expect(b.right, lessThanOrEqualTo(w));
        expect(b.height, greaterThanOrEqualTo(40), reason: k);
      }
      expect(t.getSize(_k('ait_board')).height, greaterThan(270));
      for (final k in ['ait_slower', 'ait_faster']) {
        final p = t.renderObject<RenderParagraph>(find.descendant(of: _k(k), matching: find.byType(RichText)));
        expect(p.size.width + .5, greaterThanOrEqualTo(p.getMaxIntrinsicWidth(double.infinity)), reason: '$k: नाम कटा');
      }
      while (_k('ait_next').evaluate().isNotEmpty) {
        await _tap(t, 'ait_next');
      }
      await _shot(t, 'गेट_${lang}_${w.toInt()}');
      await _tap(t, 'aitg_ok');
      expect(t.takeException(), isNull);
      await _shot(t, 'हल_के_बाद_${lang}_${w.toInt()}');
      await _tap(t, 'ait_practice');
      expect(t.takeException(), isNull);
      expect(t.getRect(_k('ait_pad')).bottom, lessThanOrEqualTo(640));
      expect(t.getSize(_k('ait_board')).height, greaterThan(180));
      await _shot(t, 'अभ्यास_${lang}_${w.toInt()}');
      await teardown(t);
    });
  }

  testWidgets('सबूत: कलम लिखते हुए (बैटरी-सेवर/कम-एनिमेशन वाला फ़ोन)', (t) async {
    PenLine.instant = false;
    final r = FakeRelay()..asks.add((200, answerV12()));
    await _open(t, r);
    await _ask(t, '360 का 15% कैसे?');
    await _pump(t, 8, 100);
    expect(_k('ait_writing'), findsOneWidget);
    await _shot(t, 'कलम_1_संकेत');
    await _pump(t, 60, 100);
    await t.tap(_k('ait_next'));
    await _pump(t, 60, 100);
    await t.tap(_k('ait_next'));
    await _pump(t, 11, 100);
    expect(_k('ait_writing'), findsNWidgets(2), reason: 'पहली पंक्ति चल रही, दूसरी अपनी बारी के इंतज़ार में');
    await _shot(t, 'कलम_2_कदम');
    await _pump(t, 12, 100);
    await _shot(t, 'कलम_3_निशान');
    await _pump(t, 60, 100);
    await t.tap(_k('ait_next'));
    await _pump(t, 14, 100);
    await _shot(t, 'कलम_4_कदम3');
    await _pump(t, 60, 100);
    await teardown(t);
  });
}
