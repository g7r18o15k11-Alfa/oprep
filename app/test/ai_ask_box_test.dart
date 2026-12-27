// AI टीचर, 27 दिसं (निदेशक): हाथ की लिखावट, "किसी भी विषय का डाउट", चमकता "अगला स्टेप", हमेशा दिखता लिखने का खाना।
// तस्वीरें: flutter test --update-goldens test/ai_ask_box_test.dart → test/goldens/ai_ask_box/ (commit नहीं होतीं)
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/screens/ai_teacher.dart';
import 'package:oprep/widgets/attract.dart' show LoopBtn;

import 'ai_teacher_test.dart' show FakeRelay, q;
import 'screens_test.dart' show app, loadImages, seeded, teardown;
import 'support/test_fonts.dart';

Finder _k(String k) => find.byKey(ValueKey(k));

Map<String, Object?> _pt(int free) => {...q(free), 'per_tap': true};

Map<String, Object?> _step(String say, List<String> board, [List<Object> marks = const []]) => {'say': say, 'board': board, 'marks': marks};

/// इतिहास का जवाब: बोर्ड पर हिसाब नहीं, मुख्य बातें
Map<String, Object?> _history(bool en, {Object? practice}) => {
  'doubt_id': 'd_h',
  'kind': 'answer',
  'hints': <Object>[],
  'steps': en
      ? [
          _step('The immediate spark was the new rifle cartridge.', ['1857: greased cartridges', '29 March → Mangal Pandey'], [{'line': 0, 'type': 'underline', 'text': 'greased cartridges'}]),
          _step('Anger had been building for years.', ['Doctrine of Lapse', 'Heavy land tax → farmers in debt']),
          _step('So sepoys, farmers and rulers joined together.', ['10 May 1857 → Meerut']),
        ]
      : [
          _step('तुरंत का कारण नई राइफ़ल के कारतूस थे।', ['1857: चर्बी वाले कारतूस', '29 मार्च → मंगल पांडे'], [{'line': 0, 'type': 'underline', 'text': 'चर्बी वाले कारतूस'}]),
          _step('ग़ुस्सा कई साल से जमा हो रहा था।', ['हड़प नीति: झाँसी, सतारा', 'ज़्यादा लगान → किसान क़र्ज़ में']),
          _step('इसलिए सिपाही, किसान और राजा साथ आए।', ['10 मई 1857 → मेरठ से शुरुआत']),
        ],
  'answer': en ? 'Cartridges + years of anger' : 'कारतूस + बरसों का ग़ुस्सा',
  'answer_say': 'x',
  'practice': practice,
  'src': {'checked': false, 'bad': <String>[]},
  'quota': _pt(4),
};

Map<String, Object?> _follow(bool en, int left) => {
  'doubt_id': 'd_h',
  'kind': 'follow',
  'say': en ? 'He was a sepoy in Barrackpore.' : 'वे बैरकपुर छावनी में सिपाही थे।',
  'board': [en ? 'Mangal Pandey: Barrackpore' : 'मंगल पांडे: बैरकपुर छावनी'],
  'quota': _pt(left),
};

/// जवाब तब लौटे जब टेस्ट कहे
class _SlowRelay extends FakeRelay {
  Completer<void>? gate;
  @override
  Future<AitResp> call(String method, Uri uri, Map<String, String> headers, String? body, Duration timeout) async {
    if (uri.path.endsWith('/ask')) await gate?.future;
    return super.call(method, uri, headers, body, timeout);
  }
}

Future<void> _pump(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 60));
  }
}

Future<AppState> _open(WidgetTester t, FakeRelay r, {String lang = 'hi', double w = 360, double h = 800, double font = 1}) async {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.textScaleFactorTestValue = font;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  final st = await seeded(t, lang: lang, onboarded: false);
  await t.runAsync(() => st.store.prefs.setString(AitKeys.mode, 'slow'));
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
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ai_ask_box/$name.png'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await loadEmojiFonts();
    await loadAppFonts();
    await loadHandFonts();
  });
  setUp(() {
    Speaker.instance = FakeSpeaker();
    PenLine.instant = true;
  });
  tearDown(() {
    PenLine.instant = false;
    final b = TestWidgetsFlutterBinding.instance.platformDispatcher..clearAllTestValues();
    b.views.first.reset();
  });

  testWidgets('हल के बीच लिखा सवाल: इसी डाउट पर जाता है, 1 डाउट, और हल वहीं से आगे', (t) async {
    final r = FakeRelay()
      ..quota = _pt(5)
      ..asks.addAll([(200, _history(false)), (200, _follow(false, 3))]);
    await _open(t, r);
    await _ask(t, '1857 की क्रांति क्यों हुई?');
    expect(_k('ait_input'), findsOneWidget);
    expect(find.text('हड़प नीति: झाँसी, सतारा'), findsNothing);
    await _ask(t, 'मंगल पांडे कौन थे?');
    expect((r.askBodies.last['follow'] as Map)['doubt_id'], 'd_h');
    expect(find.text('मंगल पांडे: बैरकपुर छावनी'), findsOneWidget);
    expect(find.text('1857: चर्बी वाले कारतूस'), findsOneWidget, reason: 'पुराना हल नहीं मिटा');
    await _tap(t, 'ait_next');
    expect(find.text('हड़प नीति: झाँसी, सतारा'), findsOneWidget, reason: 'वहीं से आगे');
    expect(r.askBodies, hasLength(2), reason: '"अगला स्टेप" से कोई अनुरोध नहीं');
    // "समझ आया?" पर भी खाना इसी डाउट पर; जवाब के बाद गेट लौटे
    await _tap(t, 'ait_next');
    expect(_k('aitg_ok'), findsOneWidget);
    r.asks.add((200, _follow(false, 2)));
    await _ask(t, 'मेरठ ही क्यों?');
    expect(r.askBodies.last['follow'], isNotNull);
    expect(_k('aitg_ok'), findsOneWidget);
    // हल पूरा और समझ आया: अब लिखा सवाल नया डाउट है
    await _tap(t, 'aitg_ok');
    r.asks.add((200, _history(false)));
    await _ask(t, 'प्लासी का युद्ध कब हुआ?');
    expect(r.askBodies.last['follow'], isNull);
    await teardown(t);
  });

  testWidgets('अभ्यास के बीच पूछा: अभ्यास का सवाल साथ जाता है, अभ्यास वहीं रहता है', (t) async {
    final r = FakeRelay()
      ..quota = _pt(5)
      ..asks.addAll([
        (200, _history(false, practice: {'q': 'मेरठ में विद्रोह मई की किस तारीख़ को?', 'say': 'अब आप।', 'ans': 10, 'hint': 'मई'})),
        (200, _follow(false, 3)),
      ]);
    await _open(t, r);
    await _ask(t, '1857 की क्रांति क्यों हुई?');
    await _tap(t, 'ait_next');
    await _tap(t, 'ait_next');
    await _tap(t, 'aitg_ok');
    await _tap(t, 'ait_practice');
    expect(_k('ait_input'), findsOneWidget);
    await _ask(t, 'संकेत दीजिए');
    expect((r.askBodies.last['follow'] as Map)['q'], 'संकेत दीजिए (इस सवाल पर: मेरठ में विद्रोह मई की किस तारीख़ को?)');
    expect(find.textContaining('संकेत दीजिए (इस'), findsNothing);
    expect(_k('ait_pad'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('जवाब बनते समय भी लिख सकते हैं; आवाज़ बंद करने या टीचर बदलने से जवाब नहीं खोता', (t) async {
    final r = _SlowRelay()
      ..quota = _pt(5)
      ..gate = Completer<void>()
      ..asks.add((200, _history(false)));
    await _open(t, r);
    await _ask(t, '1857 की क्रांति क्यों हुई?');
    expect(_k('ait_thinking'), findsOneWidget);
    await t.enterText(_k('ait_input'), 'मंगल पांडे कौन थे?');
    await t.pump();
    await _tap(t, 'ait_sound');
    r.gate!.complete();
    r.gate = null;
    await _pump(t);
    expect(_k('ait_thinking'), findsNothing);
    expect(find.text('1857: चर्बी वाले कारतूस'), findsOneWidget);
    expect(find.text('मंगल पांडे कौन थे?'), findsOneWidget, reason: 'लिखा हुआ बचा रहा');
    await teardown(t);
  });

  testWidgets('बीच के सवाल का जवाब न आए: लिखा सवाल खाने में, हल और "समझ आया?" वहीं', (t) async {
    final r = FakeRelay()
      ..quota = _pt(5)
      ..asks.addAll([(200, _history(false)), (429, {'error': 'slow_down'})]);
    await _open(t, r);
    await _ask(t, '1857 की क्रांति क्यों हुई?');
    await _tap(t, 'ait_next');
    await _tap(t, 'ait_next');
    await _ask(t, 'मेरठ ही क्यों?');
    expect(t.widget<TextField>(_k('ait_input')).controller!.text, 'मेरठ ही क्यों?');
    expect(_k('aitg_ok'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('"अगला स्टेप": लिखते समय शांत, कदम पूरा होते ही चमके, छात्र लिखे तो शांत', (t) async {
    PenLine.instant = false;
    final r = FakeRelay()
      ..quota = _pt(5)
      ..asks.add((200, _history(false)));
    await _open(t, r);
    await _ask(t, '1857 की क्रांति क्यों हुई?');
    expect(find.byKey(const ValueKey('ait_writing')), findsWidgets);
    expect(t.widget(_k('ait_next')), isNot(isA<LoopBtn>()));
    final before = t.getRect(_k('ait_next'));
    await _pump(t, 120);
    expect(t.widget(_k('ait_next')), isA<LoopBtn>());
    expect(t.getRect(_k('ait_next')), before, reason: 'चमक आने पर बटन खिसके नहीं');
    await t.enterText(_k('ait_input'), 'रुकिए');
    await _pump(t, 2);
    expect(t.widget(_k('ait_next')), isNot(isA<LoopBtn>()));
    await teardown(t);
  });

  testWidgets('लिखावट में कोई चिह्न डिब्बा नहीं बनता', (t) async {
    t.view.physicalSize = const Size(1080, 1500);
    t.view.devicePixelRatio = 3.0;
    const lines = [
      '√144 = 12, 5² + 3³ = 52',
      '7 × 8 ÷ 4 − 6 = 8, ±½ ¼ ¾ ⅓',
      '₹1,250 का 12½% = ₹156.25',
      '45° + 45° = 90°, ∠ABC, △',
      'π ≈ 3.14, x₁ ≤ 5 ≠ 7 ≥ 2',
      '3/4 + 1/4 = 1, a² − b² → ∴ θ',
      'क्षत्रिय, ज्ञान, संघर्ष, उत्तर्द्ध',
      'राष्ट्रीय, द्वितीय, श्रृंखला, ड़ ढ़ फ़ ज़',
      'CO₂ + H₂O → H₂CO₃; F = ma',
    ];
    await t.pumpWidget(
      MaterialApp(
        home: Material(
          color: AitColors.slate,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final l in lines) PenLine(l, color: AitColors.step)]),
          ),
        ),
      ),
    );
    await _shot(t, '8_चिह्न');
  });

  for (final (lang, w, h, font) in [('hi', 360.0, 800.0, 1.0), ('en', 360.0, 800.0, 1.0), ('hi', 320.0, 640.0, 1.3), ('en', 320.0, 640.0, 1.3)]) {
    testWidgets('तस्वीरें $lang ${w.toInt()}: खाना हर हालत में दिखता है', (t) async {
      final en = lang == 'en', tag = '$lang${w.toInt()}';
      final r = FakeRelay()
        ..quota = _pt(5)
        ..asks.addAll([(200, _history(en, practice: {'q': en ? 'Meerut, May 1857: which date?' : 'मेरठ, मई 1857: कौन-सी तारीख़?', 'say': '', 'ans': 10, 'hint': '10'})), (200, _follow(en, 3))]);
      await _open(t, r, lang: lang, w: w, h: h, font: font);
      // टीचर की चलती क्लिप नहीं (टेस्ट में लोड नहीं होती), बाकी असर चालू
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
      await _pump(t, 2);
      void box([double kb = 0]) {
        expect(t.takeException(), isNull);
        final b = t.getRect(_k('ait_input'));
        expect(b.bottom, lessThanOrEqualTo(h - kb));
        expect(t.getRect(_k('ait_send')).right, lessThanOrEqualTo(w));
        expect(t.getSize(_k('ait_board')).height, greaterThan(80));
      }

      expect(_k('ait_any'), findsOneWidget);
      expect(_k('ait_google'), findsOneWidget);
      box();
      await _shot(t, '1_शुरू_$tag');
      PenLine.instant = false;
      await _ask(t, en ? 'Why did the 1857 revolt happen?' : '1857 की क्रांति क्यों हुई?');
      await _pump(t, 14);
      box();
      await _shot(t, '2_लिखता_बोर्ड_$tag');
      await _pump(t, 110);
      expect(t.widget(_k('ait_next')), isA<LoopBtn>());
      box();
      await _pump(t, 18);
      await _shot(t, '3_अगला_स्टेप_$tag');
      final kb = h == 640 ? 260.0 : 300.0;
      t.view.viewInsets = FakeViewPadding(bottom: kb * 3);
      await t.enterText(_k('ait_input'), en ? 'Who was Mangal Pandey?' : 'मंगल पांडे कौन थे?');
      await _pump(t);
      box(kb);
      await _shot(t, '4_कीबोर्ड_$tag');
      t.view.viewInsets = FakeViewPadding.zero;
      PenLine.instant = true;
      await _tap(t, 'ait_send');
      box();
      await _shot(t, '5_बीच_का_जवाब_$tag');
      await _tap(t, 'ait_next');
      await _tap(t, 'ait_next');
      await _pump(t, 8);
      box();
      await _shot(t, '6_समझ_आया_$tag');
      await _tap(t, 'aitg_ok');
      box();
      await _tap(t, 'ait_practice');
      box();
      await _shot(t, '7_अभ्यास_$tag');
      await teardown(t);
    });
  }
}
