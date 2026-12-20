// AI टीचर पन्ना (दौर 8) — नक़ली रिले (HTTP परत) से पूरा प्रवाह + 320/360 पर overflow नहीं + goldens।
// चलाएँ: flutter test test/ai_teacher_test.dart   (goldens: --update-goldens → test/goldens/ai_teacher/, gitignored)
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/screens/ai_teacher.dart';
import 'package:oprep/screens/ai_teacher_recharge.dart';
import 'package:oprep/widgets/gfx/fx.dart' show GfxScope;

import 'screens_test.dart' show seeded, app, teardown, loadImages;
import 'support/test_fonts.dart';

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
  await loadAppFonts(); // समीक्षा 13: सारे ऐप-फ़ॉन्ट (□ न आए)
  await loadHandFonts();
}

const base = 'https://relay.example/ait/v1';

/// नक़ली रिले: Drive, /quota, /ask (कतार), /redeem (कतार)
class FakeRelay {
  int driveStatus = 200;
  String driveBody = jsonEncode({'base': base, 'at': 'x'});
  Map<String, Object?> quota = {'free_left': 5, 'paid_left': 0, 'paid_expires': null};
  final List<(int, Map<String, Object?>)> asks = [];
  final List<(int, Map<String, Object?>)> redeems = [];
  final List<(String, Uri, Map<String, String>, Map?)> log = [];
  int driveHits = 0;

  List<Map> get askBodies => [
    for (final l in log)
      if (l.$2.path.endsWith('/ask')) l.$4!,
  ];

  Future<AitResp> call(String method, Uri uri, Map<String, String> headers, String? body, Duration timeout) async {
    log.add((method, uri, headers, body == null ? null : jsonDecode(body) as Map));
    if (uri.host == 'drive.google.com') {
      driveHits++;
      return AitResp(driveStatus, driveStatus == 0 ? '' : driveBody);
    }
    if (uri.path.endsWith('/quota')) return AitResp(200, jsonEncode(quota));
    if (uri.path.endsWith('/ask')) {
      final (code, j) = asks.isEmpty ? (500, <String, Object?>{'error': 'none'}) : asks.removeAt(0);
      return AitResp(code, jsonEncode(j));
    }
    if (uri.path.endsWith('/redeem')) {
      final (code, j) = redeems.removeAt(0);
      return AitResp(code, jsonEncode(j));
    }
    return const AitResp(404, '{}');
  }
}

Map<String, Object?> q(int free, [int paid = 0]) => {'free_left': free, 'paid_left': paid, 'paid_expires': paid > 0 ? '2027-01-18' : null};

Map<String, Object?> answer({bool hints = true, bool checked = true, int free = 4, int paid = 0}) => {
  'doubt_id': 'd_7f3a',
  'kind': 'answer',
  'title': 'प्रतिशत',
  'hints': hints
      ? [
          {
            'say': 'पंद्रह प्रतिशत को दस और पाँच में तोड़ो।',
            'board': ['15% = 10% + 5%'],
          },
          {
            'say': 'दस प्रतिशत के लिए एक शून्य हटाओ।',
            'board': ['360 का 10% = 36'],
          },
        ]
      : [],
  'steps': [
    {
      'say': 'पहले दस प्रतिशत, यानी छत्तीस।',
      'board': ['360 का 10% = 36'],
    },
    {
      'say': 'पाँच प्रतिशत उसका आधा, अठारह।',
      'board': ['5% = 36 ÷ 2 = 18'],
    },
    {
      'say': 'दोनों जोड़ो, चौवन।',
      'board': ['15% = 36 + 18 = 54'],
    },
  ],
  'answer': '54',
  'answer_say': 'उत्तर है चौवन।',
  'practice': {'q': '240 का 15% = ?', 'say': 'अब आप करके देखिए।', 'ans': 36, 'hint': '240 का 10% = 24'},
  'src': {'bank': false, 'checked': checked, 'bad': []},
  'quota': q(free, paid),
};

Map<String, Object?> answerEn() => {
  'doubt_id': 'd_7f3a',
  'kind': 'answer',
  'title': 'Percentage',
  'hints': [],
  'steps': [
    {
      'say': 'First ten percent, that is thirty-six.',
      'board': ['10% of 360 = 36'],
    },
    {
      'say': 'Add half of it, eighteen.',
      'board': ['15% = 36 + 18 = 54'],
    },
  ],
  'answer': '54',
  'answer_say': 'The answer is fifty-four.',
  'practice': {'q': '15% of 240 = ?', 'say': 'Now you try.', 'ans': 36, 'hint': '10% of 240 = 24'},
  'src': {'bank': false, 'checked': true, 'bad': []},
  'quota': q(4),
};

void _phone(WidgetTester t, double w, {double h = 640, double kb = 0, bool still = true}) {
  addTearDown(t.view.reset);
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.view.viewInsets = FakeViewPadding(bottom: kb * 3);
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: still);
  if (!still) addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

Future<void> _pump(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 60));
  }
}

Finder _k(String k) => find.byKey(ValueKey(k));

Future<(AppState, FakeRelay)> _open(
  WidgetTester t, {
  String lang = 'hi',
  String? mode = 'fast',
  FakeRelay? relay,
  Map<String, Object>? prefs,
  double w = 360,
  double kb = 0,
  bool still = true,
  bool lite = false,
}) async {
  _phone(t, w, kb: kb, still: still);
  final st = await seeded(t, lang: lang, onboarded: false);
  final r = relay ?? FakeRelay();
  await t.runAsync(() async {
    if (mode != null) await st.store.prefs.setString(AitKeys.mode, mode);
    for (final e in (prefs ?? const {}).entries) {
      final v = e.value;
      if (v is String) await st.store.prefs.setString(e.key, v);
      if (v is bool) await st.store.prefs.setBool(e.key, v);
    }
  });
  final Widget screen = AiTeacherScreen(http: r.call, appId: 'ABCD2345');
  await t.pumpWidget(app(st, lite ? GfxScope(liteMode: true, child: screen) : screen));
  await _pump(t);
  return (st, r);
}

Future<void> _ask(WidgetTester t, String text) async {
  await t.enterText(_k('ait_input'), text);
  await t.pump();
  await t.tap(_k('ait_send'));
  await _pump(t, 12);
}

Future<void> _shot(WidgetTester t, String name) async {
  await loadImages(t);
  await _pump(t, 2);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ai_teacher/$name.png'));
}

late FakeSpeaker speaker;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('oprep/device'),
      (call) async => call.method == 'simCountry' ? 'in' : true,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (call) async => false,
    );
    await _fonts();
  });
  setUp(() => Speaker.instance = speaker = FakeSpeaker());

  test('आवाज़ चुनना: सर = पुरुष, मैम = महिला hi-IN (नाम/लिंग के संकेत से), न मिले तो null', () {
    final voices = [
      {'name': 'en-in-x-ene-local', 'locale': 'en-IN'},
      {'name': 'hi-in-x-hia-network', 'locale': 'hi-IN', 'network_required': '1'},
      {'name': 'hi-in-x-hia-local', 'locale': 'hi-IN', 'network_required': '0'},
      {'name': 'hi-in-x-hid-local', 'locale': 'hi-IN', 'network_required': '0'},
    ];
    expect(pickVoice(voices, 'hi-IN', 'f')!['name'], 'hi-in-x-hia-local');
    expect(pickVoice(voices, 'hi-IN', 'm')!['name'], 'hi-in-x-hid-local');
    expect(
      pickVoice(
        [
          {'name': 'Lekha', 'locale': 'hi-IN'},
        ],
        'hi-IN',
        'f',
      )!['name'],
      'Lekha',
    );
    expect(
      pickVoice(
        [
          {'name': 'hi-IN-SMTm00', 'locale': 'hi_IN'},
        ],
        'hi-IN',
        'm',
      )!['name'],
      'hi-IN-SMTm00',
    );
    expect(
      pickVoice(
        [
          {'name': 'x', 'locale': 'hi-IN', 'gender': 'female'},
        ],
        'hi-IN',
        'm',
      ),
      isNull,
    );
    expect(pickVoice(null, 'hi-IN', 'm'), isNull);
  });

  test('अवतार: बोलना > लिखना > हाय > स्थिर; मैम की "सुनना" क्लिप नहीं → स्थिर चेहरा', () {
    expect(aitAvState(talking: true, typing: true, waving: true), AitAv.talk);
    expect(aitAvState(talking: false, typing: true, waving: true), AitAv.listen);
    expect(aitAvState(talking: false, typing: false, waving: true), AitAv.wave);
    expect(aitAvState(talking: false, typing: false, waving: false), AitAv.still);
    expect(aitClip('r', AitAv.listen), 'assets/ai_teacher/avatar_listen_128.webp');
    expect(aitClip('rf', AitAv.listen), 'assets/ai_teacher/avatar_128_f.png');
    expect(aitClip('rf', AitAv.talk), 'assets/ai_teacher/avatar_talk_128_f.webp');
    expect(aitClip('r', AitAv.wave), 'assets/ai_teacher/avatar_wave_128.webp');
    for (final f in [
      'avatar_128.png',
      'avatar_128_f.png',
      'avatar_listen_128.webp',
      'avatar_talk_128.webp',
      'avatar_talk_128_f.webp',
      'avatar_wave_128.webp',
      'avatar_wave_128_f.webp',
    ]) {
      expect(File('assets/ai_teacher/$f').existsSync(), isTrue, reason: f);
    }
  });

  group('आधार-पता', () {
    testWidgets('Drive पर base ख़ाली → "जवाब-सेवा जल्द चालू", पन्ना दिखता है, लिखना बंद', (t) async {
      final r = FakeRelay()..driveBody = jsonEncode({'base': ''});
      final (st, _) = await _open(t, relay: r);
      expect(find.text(st.s.t('ait_soon')), findsWidgets);
      expect(_k('ai_soon_mcq'), findsOneWidget);
      expect(_k('ait_hud'), findsOneWidget);
      expect(_k('ait_face'), findsOneWidget);
      expect(t.widget<TextField>(_k('ait_input')).enabled, isFalse);
      expect(r.log.where((l) => l.$2.host != 'drive.google.com'), isEmpty);
      await _shot(t, '01_जल्द_चालू');
      await teardown(t);
    });

    testWidgets('Drive न मिले + कोई सहेजा base नहीं → जल्द चालू; सहेजा base हो तो वही चलता है', (t) async {
      final r = FakeRelay()..driveStatus = 0;
      final (st, _) = await _open(t, relay: r);
      expect(find.text(st.s.t('ait_soon')), findsWidgets);
      await teardown(t);
      final r2 = FakeRelay()..driveStatus = 0;
      final (st2, _) = await _open(t, relay: r2, prefs: {AitKeys.base: base});
      expect(find.text(st2.s.t('ait_soon')), findsNothing);
      expect(r2.log.any((l) => l.$2.toString() == '$base/quota'), isTrue);
      await teardown(t);
    });

    testWidgets('नेटवर्क-फ़ेल पर Drive फिर पढ़कर एक बार और; अच्छा base सहेजा जाता है', (t) async {
      final r = FakeRelay();
      var fails = 1;
      final (st, _) = await _open(t, relay: r);
      expect(st.store.prefs.getString(AitKeys.base), base);
      r.asks.add((200, answer(hints: false)));
      final hits = r.driveHits;
      Future<AitResp> flaky(String m, Uri u, Map<String, String> h, String? b, Duration to) async {
        if (u.path.endsWith('/ask') && fails-- > 0) return const AitResp(0, '');
        return r.call(m, u, h, b, to);
      }

      await t.pumpWidget(app(st, AiTeacherScreen(key: const ValueKey('again'), http: flaky, appId: 'ABCD2345')));
      await _pump(t);
      await _ask(t, '360 का 15%?');
      expect(r.driveHits, greaterThan(hits + 1), reason: 'खुलते समय + फ़ेल के बाद');
      expect(_k('ait_answer'), findsOneWidget);
      await teardown(t);
    });
  });

  testWidgets('HUD: /quota से "5 में से N बचे" (+ रिचार्ज वाले), हेडर में ऐप-ID और संस्करण', (t) async {
    final r = FakeRelay()..quota = q(3, 48);
    final (st, _) = await _open(t, relay: r);
    expect(find.text(st.s.f('ait_left', {'t': 5, 'n': 3})), findsOneWidget);
    expect(find.text(st.s.f('ait_paid', {'n': 48})), findsOneWidget);
    final qh = r.log.firstWhere((l) => l.$2.path.endsWith('/quota')).$3;
    expect(qh['X-App-Id'], 'ABCD2345');
    expect(qh['X-App-Ver'], isNotEmpty);
    await teardown(t);
  });

  testWidgets('पहली बार: गति पूछी जाती है, चुनाव याद; चिप से बदलती है', (t) async {
    final (st, _) = await _open(t, mode: null);
    expect(_k('ait_mode_fast'), findsOneWidget);
    await _shot(t, '02_गति_चुनें');
    await t.tap(_k('ait_mode_slow'));
    await _pump(t);
    expect(st.store.prefs.getString(AitKeys.mode), 'slow');
    expect(_k('ait_card_1'), findsOneWidget);
    await _shot(t, '03_ख़ाली_बोर्ड');
    await t.tap(_k('ait_speed'));
    await _pump(t);
    expect(st.store.prefs.getString(AitKeys.mode), 'fast');
    await teardown(t);
  });

  testWidgets('तेज़: सारे कदम + उत्तर एक साथ, हर say सर की आवाज़ में, HUD उत्तर के quota से, "हिसाब जाँचा"', (t) async {
    final r = FakeRelay();
    r.asks.add((200, answer(hints: false, free: 4)));
    final (st, _) = await _open(t, relay: r);
    await _ask(t, '360 का 15% कितना?');
    final b = r.askBodies.single;
    expect(b['mode'], 'fast');
    expect(b['teacher'], 'r');
    expect(b['q'], '360 का 15% कितना?');
    expect(b['ctx'], {'subject': null, 'topic': null, 'level': null});
    expect(b['follow'], isNull);
    for (final l in ['360 का 10% = 36', '5% = 36 ÷ 2 = 18', '15% = 36 + 18 = 54']) {
      expect(find.text(l), findsOneWidget, reason: l);
    }
    expect(_k('ait_answer'), findsOneWidget);
    expect(_k('ait_checked'), findsOneWidget);
    expect(find.text(st.s.f('ait_left', {'t': 5, 'n': 4})), findsOneWidget);
    expect(speaker.said.map((e) => e.$1), containsAll(['पहले दस प्रतिशत, यानी छत्तीस।', 'उत्तर है चौवन।']));
    expect(speaker.voices.toSet(), {'m'});
    // v1.2 गेट: पूरा हल लिखने के बाद पहले "समझ आया" (test/ai_gate_test.dart)
    await t.tap(_k('aitg_ok'));
    await _pump(t);
    expect(_k('ait_practice'), findsOneWidget);
    expect(_k('ait_more'), findsOneWidget);
    expect(st.store.prefs.getString(AitKeys.lastQ), '360 का 15% कितना?');
    await _shot(t, '05_तेज़_उत्तर');
    await teardown(t);
  });

  testWidgets('"हिसाब जाँचा" केवल src.checked == true पर', (t) async {
    final r = FakeRelay()..asks.add((200, answer(hints: false, checked: false)));
    await _open(t, relay: r);
    await _ask(t, '360 का 15%?');
    expect(_k('ait_answer'), findsOneWidget);
    expect(_k('ait_checked'), findsNothing);
    await teardown(t);
  });

  testWidgets('धीरे: संकेत 1 → "अगला" → संकेत 2 → "अगला" → पूरा हल + उत्तर', (t) async {
    final r = FakeRelay()..asks.add((200, answer()));
    final (st, _) = await _open(t, relay: r, mode: 'slow');
    await _ask(t, '360 का 15% कितना?');
    expect(r.askBodies.single['mode'], 'slow');
    expect(find.text('15% = 10% + 5%'), findsOneWidget);
    expect(find.text('360 का 10% = 36'), findsNothing);
    expect(_k('ait_next'), findsOneWidget);
    expect(_k('ait_checked'), findsNothing);
    await _shot(t, '04_धीरे_संकेत1');
    await t.tap(_k('ait_next'));
    await _pump(t);
    expect(find.text('360 का 10% = 36'), findsOneWidget, reason: 'संकेत 2');
    expect(_k('ait_answer'), findsNothing);
    await t.tap(_k('ait_next'));
    await _pump(t, 12);
    expect(find.text('5% = 36 ÷ 2 = 18'), findsOneWidget);
    expect(_k('ait_answer'), findsOneWidget);
    expect(_k('ait_next'), findsNothing);
    expect(find.text(st.s.t('aitg_gate_line')), findsOneWidget, reason: 'v1.2: हल के बाद गेट');
    await teardown(t);
  });

  testWidgets('clarify: सवाल + विकल्प; विकल्प दबाने पर वही सवाल ctx भरकर', (t) async {
    final r = FakeRelay()
      ..asks.add((
        200,
        {
          'kind': 'clarify',
          'ask': 'किस विषय का सवाल है?',
          'options': ['गणित', 'तर्क', 'GK'],
          'quota': q(5),
        },
      ))
      ..asks.add((200, answer(hints: false)));
    await _open(t, relay: r);
    await _ask(t, 'इसका हल?');
    expect(find.text('किस विषय का सवाल है?'), findsWidgets);
    expect(_k('ait_opt_0'), findsOneWidget);
    await _shot(t, '06_clarify');
    await t.tap(_k('ait_opt_0'));
    await _pump(t, 12);
    final b = r.askBodies;
    expect(b.length, 2);
    expect(b[1]['q'], 'इसका हल?');
    expect((b[1]['ctx'] as Map)['subject'], 'गणित');
    expect(_k('ait_answer'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('और पूछें: follow {doubt_id, step, q} जाता है, बैंगनी डाउट-कार्ड', (t) async {
    final r = FakeRelay()
      ..asks.add((200, answer(hints: false)))
      ..asks.add((
        200,
        {
          'doubt_id': 'd_7f3a',
          'kind': 'follow',
          'say': 'दस प्रतिशत यानी दसवाँ हिस्सा।',
          'board': ['360 ÷ 10 = 36'],
          'quota': q(4),
        },
      ));
    await _open(t, relay: r);
    await _ask(t, '360 का 15%?');
    // v1.2 गेट: पूरा हल लिखने के बाद पहले "समझ आया" (test/ai_gate_test.dart)
    await t.tap(_k('aitg_ok'));
    await _pump(t);
    await t.tap(_k('ait_more'));
    await _pump(t);
    await _ask(t, '10% में शून्य क्यों हटाते हैं?');
    final f = r.askBodies[1]['follow'] as Map;
    expect(f['doubt_id'], 'd_7f3a');
    expect(f['step'], 3);
    expect(f['q'], '10% में शून्य क्यों हटाते हैं?');
    expect(_k('ait_follow_card'), findsOneWidget);
    expect(find.text('360 ÷ 10 = 36'), findsOneWidget);
    expect(speaker.said.last.$1, 'दस प्रतिशत यानी दसवाँ हिस्सा।');
    await _shot(t, '07_और_पूछें');
    await teardown(t);
  });

  testWidgets('offtopic: प्यार से मना', (t) async {
    final r = FakeRelay()
      ..asks.add((
        200,
        {
          'kind': 'offtopic',
          'hints': [
            {'say': 'यह पढ़ाई का सवाल नहीं है। परीक्षा का कोई डाउट पूछिए।'},
          ],
          'quota': q(5),
        },
      ));
    await _open(t, relay: r);
    await _ask(t, 'आज मैच कौन जीतेगा?');
    expect(find.text('यह पढ़ाई का सवाल नहीं है। परीक्षा का कोई डाउट पूछिए।'), findsWidgets);
    expect(_k('ait_answer'), findsNothing);
    await teardown(t);
  });

  testWidgets('अभ्यास: सही उत्तर → शाबाश', (t) async {
    final r = FakeRelay()..asks.add((200, answer(hints: false)));
    final (st, _) = await _open(t, relay: r);
    await _ask(t, '360 का 15%?');
    // v1.2 गेट: पूरा हल लिखने के बाद पहले "समझ आया" (test/ai_gate_test.dart)
    await t.tap(_k('aitg_ok'));
    await _pump(t);
    await t.tap(_k('ait_practice'));
    await _pump(t);
    expect(_k('ait_pad'), findsOneWidget);
    expect(_k('ait_input'), findsNothing);
    await t.tap(_k('ait_pad_3'));
    await t.tap(_k('ait_pad_6'));
    await _pump(t, 2);
    await _shot(t, '08_अभ्यास_अंक-पट');
    await t.tap(_k('ait_pad_check'));
    await _pump(t);
    expect(find.text(st.s.t('ait_right')), findsWidgets);
    expect(_k('ait_pad'), findsNothing);
    await teardown(t);
  });

  testWidgets('अभ्यास: पहली ग़लती → संकेत, दूसरी → उत्तर', (t) async {
    final r = FakeRelay()..asks.add((200, answer(hints: false)));
    final (st, _) = await _open(t, relay: r);
    await _ask(t, '360 का 15%?');
    // v1.2 गेट: पूरा हल लिखने के बाद पहले "समझ आया" (test/ai_gate_test.dart)
    await t.tap(_k('aitg_ok'));
    await _pump(t);
    await t.tap(_k('ait_practice'));
    await _pump(t);
    await t.tap(_k('ait_pad_4'));
    await t.pump();
    await t.tap(_k('ait_pad_check'));
    await _pump(t);
    expect(find.text(st.s.f('ait_wrong_hint', {'h': '240 का 10% = 24'})), findsWidgets);
    expect(_k('ait_pad'), findsOneWidget);
    await t.tap(_k('ait_pad_5'));
    await t.pump();
    await t.tap(_k('ait_pad_check'));
    await _pump(t);
    expect(find.text(st.s.f('ait_wrong_ans', {'a': '36'})), findsWidgets);
    expect(_k('ait_pad'), findsNothing);
    await _shot(t, '09_अभ्यास_ग़लत');
    await teardown(t);
  });

  testWidgets('402 → रिचार्ज पन्ना (पैक, UPI, ऐप-ID) → ग़लत कोड → सही कोड → लौटकर वही सवाल फिर', (t) async {
    Flavor.debugOverride = Flavor.direct; // रिचार्ज पन्ना केवल direct build में
    addTearDown(() => Flavor.debugOverride = null);
    final r = FakeRelay()
      ..asks.add((402, {'need': 'refill', 'quota': q(0)}))
      ..asks.add((200, answer(hints: false, free: 0, paid: 49)))
      ..redeems.add((200, {'ok': false, 'reason': 'bad'}))
      ..redeems.add((200, {'ok': false, 'reason': 'used'}))
      ..redeems.add((200, {'ok': true, 'added': 50, 'quota': q(0, 50)}));
    final (st, _) = await _open(t, relay: r);
    await _ask(t, '360 का 15%?');
    expect(find.byType(AitRechargeScreen), findsOneWidget);
    expect(find.text('₹10'), findsOneWidget);
    expect(find.text('₹100'), findsOneWidget);
    expect(find.text(st.s.f('ait_rc_pack', {'n': 300})), findsOneWidget);
    expect(find.text('8899582096@axl'), findsOneWidget);
    expect(find.text('ABCD-2345'), findsOneWidget);
    expect(_k('ait_wa'), findsOneWidget);
    await _shot(t, '10_रिचार्ज');
    await t.enterText(_k('ait_code'), 'TB-261219-2-XXXX-YYYY');
    await t.tap(_k('ait_redeem'));
    await _pump(t);
    expect(find.text(st.s.t('ait_rc_bad')), findsOneWidget);
    await t.tap(_k('ait_redeem'));
    await _pump(t);
    expect(find.text(st.s.t('ait_rc_used')), findsOneWidget);
    await _shot(t, '11_रिचार्ज_कोड_ग़लत');
    r.quota = q(0, 50);
    await t.tap(_k('ait_redeem'));
    await _pump(t, 16);
    expect(find.byType(AitRechargeScreen), findsNothing);
    expect(r.log.where((l) => l.$2.path.endsWith('/redeem')).last.$4, {'code': 'TB-261219-2-XXXX-YYYY'});
    expect(r.askBodies.length, 2, reason: 'रिचार्ज के बाद वही सवाल फिर');
    expect(_k('ait_answer'), findsOneWidget);
    expect(find.text(st.s.f('ait_paid', {'n': 49})), findsOneWidget);
    await teardown(t);
  });

  testWidgets('402, Play वाला build → रिचार्ज पन्ना नहीं खुलता, केवल "कल फिर" की पंक्ति', (t) async {
    final r = FakeRelay()..asks.add((402, {'need': 'refill', 'quota': q(0)}));
    final (st, _) = await _open(t, relay: r);
    await _ask(t, '360 का 15%?');
    expect(find.byType(AitRechargeScreen), findsNothing);
    expect(find.text(st.s.t('ait_free_done')), findsWidgets);
    expect(find.textContaining('UPI'), findsNothing);
    await teardown(t);
  });

  testWidgets('रिचार्ज: पुराना / दूसरे फ़ोन का कोड — हिंदी कारण', (t) async {
    Flavor.debugOverride = Flavor.direct; // रिचार्ज पन्ना केवल direct build में
    addTearDown(() => Flavor.debugOverride = null);
    final r = FakeRelay()
      ..asks.add((402, {'need': 'refill', 'quota': q(0)}))
      ..redeems.add((200, {'ok': false, 'reason': 'expired'}))
      ..redeems.add((200, {'ok': false, 'reason': 'other_device'}));
    final (st, _) = await _open(t, relay: r);
    await _ask(t, '360 का 15%?');
    await t.enterText(_k('ait_code'), 'TA2612011ABCDEFGH');
    await t.tap(_k('ait_redeem'));
    await _pump(t);
    expect(find.text(st.s.t('ait_rc_expired')), findsOneWidget);
    await t.tap(_k('ait_redeem'));
    await _pump(t);
    expect(find.text(st.s.t('ait_rc_other')), findsOneWidget);
    await teardown(t);
  });

  for (final (code, key) in [(429, 'ait_e429'), (503, 'ait_e503')]) {
    testWidgets('$code → पूरा वाक्य, एक ही बार (टीचर की पंक्ति में); 503 पर "तब तक MCQ खेलें"', (t) async {
      final r = FakeRelay()..asks.add((code, {'error': 'x'}));
      final (st, _) = await _open(t, relay: r);
      await _ask(t, '360 का 15%?');
      expect(find.text(st.s.t(key)), findsOneWidget, reason: 'बोर्ड पर दोबारा नहीं');
      expect(t.widget<Text>(_k('ait_line')).data, st.s.t(key));
      expect(st.s.t(key), code == 429 ? 'थोड़ा रुककर, 1 मिनट बाद पूछिए' : 'AI टीचर अभी आराम पर हैं — 2 मिनट बाद फिर पूछिए');
      expect(_k('ait_rest_mcq'), code == 503 ? findsOneWidget : findsNothing);
      if (code == 503) await _shot(t, '12_आराम_पर');
      await teardown(t);
    });
  }

  testWidgets('वापस: केवल तीर (≥40dp, TalkBack "वापस"); रिले बंद में ऊर्जा "⚡ —" छिपी', (t) async {
    final r = FakeRelay()..driveBody = jsonEncode({'base': ''});
    final (st, _) = await _open(t, relay: r);
    expect(st.s.t('ait_back'), 'वापस');
    expect(find.descendant(of: _k('ait_back'), matching: find.text('वापस')), findsNothing);
    expect(find.text('बाहर'), findsNothing);
    final b = t.getSize(_k('ait_back'));
    expect(b.width, greaterThanOrEqualTo(40));
    expect(b.height, greaterThanOrEqualTo(40));
    expect(find.bySemanticsLabel('वापस'), findsOneWidget);
    expect(_k('ait_energy'), findsNothing);
    await teardown(t);
    final (_, _) = await _open(t, relay: FakeRelay());
    expect(_k('ait_energy'), findsOneWidget, reason: 'रिले चालू हो तो ऊर्जा दिखती है');
    await teardown(t);
  });

  testWidgets('English UI: "Hindi only" तभी जब रिले का जवाब देवनागरी में; अंग्रेज़ी जवाब/जवाब से पहले नहीं; हिंदी UI में कभी नहीं', (t) async {
    const tag = ValueKey('hindi_only_tag');
    var r = FakeRelay()..asks.add((200, answer(hints: false)));
    await _open(t, lang: 'en', relay: r);
    expect(find.byKey(tag), findsNothing, reason: 'जवाब से पहले चेतावनी की ज़रूरत नहीं');
    await _ask(t, '360 का 15%?');
    expect(r.askBodies.single['lang'], 'en');
    expect(find.descendant(of: _k('ait_board'), matching: find.byKey(tag)), findsOneWidget, reason: 'रिले ने हिंदी लौटाई');
    await teardown(t);
    r = FakeRelay()..asks.add((200, answerEn()));
    await _open(t, lang: 'en', relay: r);
    await _ask(t, '15% of 360?');
    expect(r.askBodies.single['lang'], 'en');
    expect(find.byKey(tag), findsNothing, reason: 'अंग्रेज़ी जवाब');
    await teardown(t);
    r = FakeRelay()..asks.add((200, answer(hints: false)));
    await _open(t, relay: r);
    await _ask(t, '360 का 15%?');
    expect(r.askBodies.single['lang'], 'hi');
    expect(find.byKey(tag), findsNothing);
    await teardown(t);
  });

  testWidgets('follow में भी lang भेजा जाता है', (t) async {
    final r = FakeRelay()
      ..asks.add((200, answerEn()))
      ..asks.add((
        200,
        {
          'doubt_id': 'd_7f3a',
          'kind': 'follow',
          'say': 'Sure.',
          'board': ['360 / 10 = 36'],
          'quota': q(3),
        },
      ));
    await _open(t, lang: 'en', relay: r);
    await _ask(t, '15% of 360?');
    // v1.2 गेट: पूरा हल लिखने के बाद पहले "समझ आया" (test/ai_gate_test.dart)
    await t.tap(_k('aitg_ok'));
    await _pump(t);
    await t.tap(_k('ait_more'));
    await _pump(t);
    await _ask(t, 'why?');
    expect(r.askBodies[1]['follow'], isNotNull);
    expect(r.askBodies[1]['lang'], 'en');
    expect(find.byKey(const ValueKey('hindi_only_tag')), findsNothing);
    await teardown(t);
  });

  group('आवाज़ का नियम: टीचर के लिंग की आवाज़ ही; न मिले तो डिफ़ॉल्ट नहीं, आवाज़ बंद + एक पंक्ति', () {
    for (final (teacher, g) in [('r', 'm'), ('rf', 'f')]) {
      testWidgets('$teacher: आवाज़ मिली → उसी में बोलते हैं, पंक्ति नहीं', (t) async {
        final r = FakeRelay()..asks.add((200, answer(hints: false)));
        final (st, _) = await _open(t, relay: r, prefs: {AitKeys.teacher: teacher});
        expect(_k('ait_novoice'), findsNothing);
        await _ask(t, '360 का 15%?');
        expect(speaker.said, isNotEmpty);
        expect(speaker.voices.toSet(), {g});
        expect(find.text(st.s.t('ait_novoice_$g')), findsNothing);
        await teardown(t);
      });

      testWidgets('$teacher: आवाज़ नहीं मिली → कुछ नहीं बोला, "${g == 'm' ? 'पुरुष' : 'महिला'} … आवाज़ बंद" पंक्ति, ध्वनि-बटन कारण बताता है', (t) async {
        speaker.missing.add(g);
        final r = FakeRelay()..asks.add((200, answer(hints: false)));
        final (st, _) = await _open(t, relay: r, prefs: {AitKeys.teacher: teacher});
        expect(find.text(st.s.t('ait_novoice_$g')), findsOneWidget);
        expect(st.s.t('ait_novoice_$g'), contains(g == 'm' ? 'पुरुष' : 'महिला'));
        await _ask(t, '360 का 15%?');
        expect(speaker.said, isEmpty, reason: 'डिफ़ॉल्ट (दूसरे लिंग की) आवाज़ में नहीं');
        expect(_k('ait_answer'), findsOneWidget, reason: 'बोर्ड पर हल पूरा');
        await t.tap(_k('ait_sound'));
        await _pump(t, 4);
        expect(find.text(st.s.t('ait_novoice_why_$g')), findsOneWidget);
        expect(st.store.prefs.getBool(AitKeys.sound), isNull, reason: 'ध्वनि का चुनाव नहीं बदला');
        if (g == 'm') await _shot(t, '19_पुरुष_आवाज़_नहीं');
        await teardown(t);
      });
    }

    testWidgets('सर की आवाज़ नहीं पर मैम की है → मैम चुनते ही पंक्ति हटती है और मैम बोलती हैं', (t) async {
      speaker.missing.add('m');
      final r = FakeRelay()..asks.add((200, answer(hints: false)));
      final (st, _) = await _open(t, relay: r);
      expect(find.text(st.s.t('ait_novoice_m')), findsOneWidget);
      await t.tap(_k('ait_switch'));
      await _pump(t);
      await t.tap(_k('ait_pick_rf'));
      await _pump(t);
      expect(_k('ait_novoice'), findsNothing);
      await _ask(t, '360 का 15%?');
      expect(speaker.voices.toSet(), {'f'});
      await teardown(t);
    });
  });

  testWidgets('टीचर बदलें: मैम चुनें → याद, नाम/चेहरा/आवाज़ मैम की, अनुरोध में teacher rf', (t) async {
    final r = FakeRelay()..asks.add((200, answer(hints: false)));
    final (st, _) = await _open(t, relay: r);
    await t.tap(_k('ait_switch'));
    await _pump(t);
    expect(_k('ait_pick_rf'), findsOneWidget);
    await _shot(t, '13_टीचर_चुनें');
    await t.tap(_k('ait_pick_rf'));
    await _pump(t);
    expect(st.store.prefs.getString(AitKeys.teacher), 'rf');
    expect(find.text(st.s.t('ait_name_rf')), findsOneWidget);
    expect(_k('ait_av_rf_still'), findsOneWidget);
    await _ask(t, '360 का 15%?');
    expect(r.askBodies.single['teacher'], 'rf');
    expect(speaker.voices.toSet(), {'f'});
    await _shot(t, '14_मैम_उत्तर');
    // दोबारा खोलने पर भी मैम
    await t.pumpWidget(app(st, AiTeacherScreen(key: const ValueKey('reopen'), http: r.call, appId: 'ABCD2345')));
    await _pump(t);
    expect(find.text(st.s.t('ait_name_rf')), findsOneWidget);
    await teardown(t);
  });

  testWidgets('ध्वनि बंद → कुछ नहीं बोला जाता; चुनाव याद', (t) async {
    final r = FakeRelay()..asks.add((200, answer(hints: false)));
    final (st, _) = await _open(t, relay: r);
    await t.tap(_k('ait_sound'));
    await _pump(t);
    expect(st.store.prefs.getBool(AitKeys.sound), isFalse);
    await _ask(t, '360 का 15%?');
    expect(speaker.said, isEmpty);
    expect(_k('ait_answer'), findsOneWidget);
    await teardown(t);
  });

  group('नाप: 320/360 × 640, कीबोर्ड खुला भी — overflow नहीं, लिखने का खाना दिखे', () {
    for (final w in [320.0, 360.0]) {
      for (final kb in [0.0, 280.0]) {
        for (final lang in ['hi', 'en']) {
          testWidgets('${w.toInt()} कीबोर्ड=${kb.toInt()} $lang', (t) async {
            final r = FakeRelay()
              ..quota = q(2, 48)
              ..asks.add((200, answer(hints: false, free: 2, paid: 48)));
            await _open(t, relay: r, w: w, kb: kb, lang: lang, prefs: {AitKeys.lastQ: 'एक ट्रेन 60 km/h से 2.5 घंटे में कितनी दूरी तय करेगी?'});
            expect(t.takeException(), isNull);
            Rect vis(Finder f) => t.getRect(f);
            final screenH = 640 - kb;
            expect(vis(_k('ait_input')).bottom, lessThanOrEqualTo(screenH + .5));
            expect(vis(_k('ait_send')).right, lessThanOrEqualTo(w + .5));
            if (kb > 0 && lang == 'hi') await _shot(t, '15_कीबोर्ड_खुला_${w.toInt()}');
            await _ask(t, '360 का 15% कितना?');
            expect(t.takeException(), isNull);
            expect(vis(_k('ait_input')).bottom, lessThanOrEqualTo(screenH + .5));
            expect(t.getSize(_k('ait_board')).height, greaterThan(kb > 0 ? 90 : 220));
            if (lang == 'hi' && w == 320) await _shot(t, '16_उत्तर_320${kb > 0 ? '_कीबोर्ड' : ''}');
            if (kb == 0) {
              // v1.2 गेट: पूरा हल लिखने के बाद पहले "समझ आया" (test/ai_gate_test.dart)
              await t.tap(_k('aitg_ok'));
              await _pump(t);
              await t.tap(_k('ait_practice'));
              await _pump(t);
              expect(t.takeException(), isNull);
              expect(vis(_k('ait_pad_check')).bottom, lessThanOrEqualTo(640.5));
              if (lang == 'en' && w == 320) await _shot(t, '17_अभ्यास_320_en');
            }
            await teardown(t);
          });
        }
      }
    }
  });

  group('पेन-लिखावट: हस्तलिपि (Kalam + Patrick Hand), lite/कम-एनिमेशन में भी', () {
    List<(String, String?)> fams(WidgetTester t) {
      final rt = t.widget<RichText>(find.descendant(of: find.byKey(const ValueKey('ait_pen')), matching: find.byType(RichText)).first);
      final out = <(String, String?)>[];
      rt.text.visitChildren((sp) {
        if (sp is TextSpan && sp.text != null) out.add((sp.text!, sp.style?.fontFamily));
        return true;
      });
      return out;
    }

    test('टुकड़े: अंक/चिह्न → PatrickHand, हिंदी/अक्षर/देवनागरी अंक → Kalam', () {
      const base = TextStyle(fontSize: 20);
      final sp = aitPenSpans('360 का 10% = 36 ÷ 2 − 1 × 3', base);
      expect([for (final x in sp) (x.text, x.style!.fontFamily)], [
        ('360 ', 'PatrickHand'),
        ('का ', 'Kalam'),
        ('10% = 36 ÷ 2 − 1 × 3', 'PatrickHand'),
      ]);
      expect(aitPenSpans('उत्तर १२३', base).single.style!.fontFamily, 'Kalam');
      expect(aitPenSpans('Answer = 54', base).map((x) => x.style!.fontFamily).toList(), ['Kalam', 'PatrickHand']);
      expect(aitPenSpans('', base), isEmpty);
    });

    test('फ़ॉन्ट-फ़ाइलें ऐप में दर्ज (OFL लाइसेंस साथ)', () {
      final pub = File('pubspec.yaml').readAsStringSync();
      for (final f in ['Kalam-Regular.ttf', 'PatrickHand-Regular.ttf']) {
        expect(File('assets/fonts/$f').existsSync(), isTrue, reason: f);
        expect(pub, contains('assets/fonts/$f'));
      }
      expect(pub, contains('family: Kalam'));
      expect(pub, contains('family: PatrickHand'));
      expect(File('assets/fonts/OFL-Kalam.txt').existsSync(), isTrue);
      expect(File('assets/fonts/OFL-PatrickHand.txt').existsSync(), isTrue);
    });

    for (final mode in ['lite', 'कम-एनिमेशन']) {
      testWidgets('$mode: पर्दा नहीं खुलता, पर लिखावट वही हस्तलिपि (सादा Mukta Text नहीं)', (t) async {
        Widget pen = const PenLine('15% = 36 + 18 = 54 उत्तर', color: Colors.white);
        pen = mode == 'lite' ? GfxScope(liteMode: true, child: pen) : MediaQuery(data: const MediaQueryData(disableAnimations: true), child: pen);
        await t.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: Center(child: pen)));
        expect(find.byType(ClipRect), findsNothing, reason: 'स्थिर: पर्दा नहीं');
        final f = fams(t);
        expect(f.map((e) => e.$2).toSet(), {'PatrickHand', 'Kalam'});
        expect(f.any((e) => e.$2 == 'Mukta'), isFalse);
        expect(find.text('15% = 36 + 18 = 54 उत्तर'), findsOneWidget);
      });
    }

    testWidgets('सामान्य: बाएँ से दाएँ खुलता है (ClipRect) और पूरा होने पर भी हस्तलिपि', (t) async {
      // पिछले tests का "कम एनिमेशन" (AnimationController को लगभग शून्य कर देता है) यहाँ न रहे
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await t.pumpWidget(const Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(data: MediaQueryData(), child: Center(child: PenLine('360 का 10% = 36', color: Colors.white))),
      ));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.byType(ClipRect), findsOneWidget);
      expect(fams(t).map((e) => e.$2).toSet(), {'PatrickHand', 'Kalam'});
      await t.pump(const Duration(seconds: 2));
      expect(find.byType(ClipRect), findsNothing);
      expect(fams(t).map((e) => e.$2).toSet(), {'PatrickHand', 'Kalam'});
    });

    for (final (w, lang) in [(360.0, 'hi'), (320.0, 'hi'), (360.0, 'en'), (320.0, 'en')]) {
      for (final lite in [false, true]) {
        testWidgets('बोर्ड ${w.toInt()} $lang ${lite ? 'lite' : 'सामान्य'}', (t) async {
          final r = FakeRelay()..asks.add((200, lang == 'en' ? answerEn() : answer(hints: false)));
          await _open(t, relay: r, w: w, lang: lang, still: lite, lite: lite);
          await _ask(t, lang == 'en' ? '15% of 360?' : '360 का 15% कितना?');
          for (var i = 0; i < 80; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          expect(t.takeException(), isNull);
          expect(find.byKey(const ValueKey('ait_pen')), findsWidgets);
          expect(find.byType(ClipRect).evaluate().where((e) => e.findAncestorWidgetOfExactType<PenLine>() != null), isEmpty, reason: 'लिखावट पूरी');
          await _shot(t, '20_बोर्ड_${lite ? 'lite' : 'सामान्य'}_${lang}_${w.toInt()}');
          await teardown(t);
        });
      }
    }
  });

  testWidgets('English 360: ख़ाली बोर्ड', (t) async {
    await _open(t, lang: 'en', relay: FakeRelay()..quota = q(5));
    expect(t.takeException(), isNull);
    await _shot(t, '18_ख़ाली_बोर्ड_en');
    await teardown(t);
  });
}
