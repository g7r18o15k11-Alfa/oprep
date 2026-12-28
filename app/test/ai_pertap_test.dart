// AI टीचर, हर टैप की गिनती (निदेशक, 27 दिसं 2026): AI से नया जवाब मँगाने वाला हर टैप = 1 डाउट (रिले v1.4, quota.per_tap)।
// ⚡ किन बटनों पर, बचे डाउट, 0 पर रिचार्ज और वहीं से आगे, 402/503, पुराना रिले = पहले जैसा।
// तस्वीरें: flutter test --update-goldens test/ai_pertap_test.dart → test/goldens/ai_pertap/ (commit नहीं होतीं)
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/screens/ai_teacher.dart';
import 'package:oprep/screens/ai_teacher_recharge.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ai_gate_test.dart' show againReply, answerV12;
import 'ai_teacher_test.dart' show FakeRelay, q;
import 'screens_test.dart' show app, loadImages, seeded, teardown;
import 'support/test_fonts.dart';

Finder _k(String k) => find.byKey(ValueKey(k));

Map<String, Object?> _pt(int free, [int paid = 0]) => {...q(free, paid), 'per_tap': true};
Map<String, Object?> _with(Map<String, Object?> r, int free, [int paid = 0]) => {...r, 'quota': _pt(free, paid)};

const _shortReply = {
  'doubt_id': 'd_v12',
  'kind': 'follow',
  'say': 'दस प्रतिशत निकालो और उसका आधा जोड़ दो।',
  'board': ['360 का 10% = 36', '360 का 15% = 36 + 18 = 54'],
};
const _moreReply = {
  'doubt_id': 'd_v12',
  'kind': 'follow',
  'say': 'क्योंकि दस का आधा पाँच है।',
  'board': ['10 ÷ 2 = 5'],
};

Future<void> _pump(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 60));
  }
}

Future<AppState> _open(WidgetTester t, FakeRelay r, {String lang = 'hi', String mode = 'fast', double w = 360, double h = 800, double font = 1, bool direct = true, String? shot}) async {
  Flavor.debugOverride = direct ? Flavor.direct : null;
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.textScaleFactorTestValue = font;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  final st = await seeded(t, lang: lang, onboarded: false);
  await t.runAsync(() => st.store.prefs.setString(AitKeys.mode, mode));
  await t.pumpWidget(app(st, AiTeacherScreen(http: r.call, appId: 'ABCD2345')));
  await _pump(t, 8);
  expect(_k('ait_google'), findsOneWidget, reason: 'सवाल कहाँ जाता है, पूछने से पहले दिखे');
  if (shot != null) await _shot(t, shot);
  await t.enterText(_k('ait_input'), '360 का 15% कैसे?');
  await t.pump();
  await t.tap(_k('ait_send'));
  await _pump(t);
  return st;
}

Future<void> _tap(WidgetTester t, String k) async {
  await t.tap(_k(k));
  await _pump(t);
}

/// इस बटन के कोने में ⚡ है?
bool _bolt(String k) {
  final stacks = find.ancestor(of: _k(k), matching: find.byType(Stack)).evaluate();
  return stacks.any((e) => (e.widget as Stack).children.any((c) => c is Positioned && c.child is ExcludeSemantics && ((c.child as ExcludeSemantics).child as Icon?)?.key == const ValueKey('ait_bolt')));
}

Future<SharedPreferences> _prefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

String _costText(WidgetTester t) => t.widget<Text>(_k('ait_cost_line')).data!;

Future<void> _shot(WidgetTester t, String name) async {
  await loadImages(t);
  await _pump(t, 1);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ai_pertap/$name.png'));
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
    Flavor.debugOverride = null;
    final b = TestWidgetsFlutterBinding.instance.platformDispatcher..clearAllTestValues();
    b.views.first.reset();
  });

  testWidgets('⚡ केवल उन बटनों पर जिनसे नया जवाब आता है; हर टैप के बाद बचे डाउट घटे दिखते हैं', (t) async {
    final r = FakeRelay()
      ..quota = _pt(5)
      ..asks.addAll([(200, _with(answerV12(), 4)), (200, _with(againReply(1), 3)), (200, _with(_moreReply, 2)), (200, _with(againReply(1), 1))]);
    final st = await _open(t, r);
    expect(_costText(t), st.s.f('ait_tap_cost', {'n': 4}));
    for (final (k, on) in [('aitg_again', true), ('aitg_ok', false), ('ait_slower', true), ('ait_faster', true), ('ait_spd_up', false)]) {
      expect(_bolt(k), on, reason: k);
    }
    await _tap(t, 'aitg_again');
    expect(_costText(t), st.s.f('ait_tap_cost', {'n': 3}));
    expect(find.text(st.s.f('ait_left', {'t': 5, 'n': 3})), findsOneWidget);
    await _tap(t, 'aitg_ok');
    expect(r.askBodies.length, 2, reason: '"समझ आया" मुफ़्त');
    for (final (k, on) in [('ait_more', true), ('ait_practice', false), ('ait_new', false)]) {
      expect(_bolt(k), on, reason: k);
    }
    await _tap(t, 'ait_more');
    await t.enterText(_k('ait_input'), 'पाँच प्रतिशत आधा क्यों?');
    await t.pump();
    await _tap(t, 'ait_send');
    expect(_costText(t), st.s.f('ait_tap_cost', {'n': 2}));
    await _tap(t, 'ait_practice');
    expect((_bolt('ait_explain'), _bolt('ait_skip')), (true, false));
    expect(r.askBodies.length, 3, reason: 'अभ्यास खोलना मुफ़्त');
    await _tap(t, 'ait_explain');
    expect(r.askBodies.length, 4);
    expect(_costText(t), st.s.f('ait_tap_cost', {'n': 1}));
    await teardown(t);
  });

  testWidgets('अगला स्टेप और सहेजा हल मुफ़्त: न ⚡, न अनुरोध', (t) async {
    final r = FakeRelay()
      ..quota = _pt(5)
      ..asks.addAll([(200, _with(answerV12(), 4)), (200, _with(_shortReply, 3))]);
    final st = await _open(t, r, mode: 'slow');
    while (_k('ait_next').evaluate().isNotEmpty) {
      expect(_bolt('ait_next'), isFalse);
      await _tap(t, 'ait_next');
    }
    expect(r.askBodies.length, 1);
    await _tap(t, 'ait_faster');
    expect(r.askBodies.length, 2);
    expect((_bolt('ait_slower'), _bolt('ait_faster')), (false, false), reason: 'दोनों हल अब फ़ोन में हैं');
    await _tap(t, 'ait_slower');
    await _tap(t, 'ait_faster');
    expect(r.askBodies.length, 2);
    expect(_costText(t), st.s.f('ait_tap_cost', {'n': 3}));
    await teardown(t);
  });

  testWidgets('0 बचे: बिना अनुरोध रिचार्ज पन्ना, हल वहीं; डाउट जुड़ते ही वही काम आगे', (t) async {
    final r = FakeRelay()
      ..quota = _pt(0)
      ..asks.addAll([(200, _with(answerV12(), 0)), (200, _with(againReply(1), 0, 19))]);
    final st = await _open(t, r);
    expect(_costText(t), st.s.t('ait_tap_zero'));
    await _tap(t, 'aitg_again');
    expect(find.byType(AitRechargeScreen), findsOneWidget);
    expect(r.askBodies.length, 1, reason: '0 पर रिले को सवाल ही नहीं जाता');
    r.quota = _pt(0, 20);
    Navigator.pop(t.element(find.byType(AitRechargeScreen)), 20);
    await _pump(t, 16);
    expect(r.askBodies.length, 2);
    expect(find.text('100 का 15% = 15'), findsOneWidget);
    expect(_costText(t), st.s.f('ait_tap_cost', {'n': 19}));
    await teardown(t);
  });

  testWidgets('0 बचे और रिचार्ज किए बिना लौटे: हल और लिखा सवाल दोनों बचे रहते हैं', (t) async {
    final r = FakeRelay()
      ..quota = _pt(0)
      ..asks.add((200, _with(answerV12(), 0)));
    await _open(t, r);
    await _tap(t, 'aitg_ok');
    await _tap(t, 'ait_more');
    await t.enterText(_k('ait_input'), 'आधा क्यों?');
    await t.pump();
    await _tap(t, 'ait_send');
    expect(find.byType(AitRechargeScreen), findsOneWidget);
    Navigator.pop(t.element(find.byType(AitRechargeScreen)));
    await _pump(t, 16);
    expect(r.askBodies.length, 1);
    expect(find.text('360 का 10% = 36'), findsOneWidget);
    expect(find.text('आधा क्यों?'), findsOneWidget, reason: 'लिखा सवाल खाने में वापस');
    await teardown(t);
  });

  testWidgets('गिनती पुरानी थी (फ़ोन में 0, रिले पर 20): रिचार्ज नहीं माँगता, सीधे आगे', (t) async {
    final r = FakeRelay()
      ..quota = _pt(0)
      ..asks.addAll([(200, _with(answerV12(), 0)), (200, _with(againReply(1), 0, 19))]);
    await _open(t, r);
    r.quota = _pt(0, 20);
    await _tap(t, 'aitg_again');
    expect(find.byType(AitRechargeScreen), findsNothing);
    expect(r.askBodies.length, 2);
    await teardown(t);
  });

  testWidgets('Play वाला build, 0 बचे: रिचार्ज की बात नहीं, केवल "कल फिर"', (t) async {
    final r = FakeRelay()
      ..quota = _pt(0)
      ..asks.add((200, _with(answerV12(), 0)));
    final st = await _open(t, r, direct: false);
    expect(_costText(t), st.s.t('ait_tap_zero_p'));
    await _tap(t, 'aitg_again');
    expect(find.byType(AitRechargeScreen), findsNothing);
    expect(find.text(st.s.t('ait_free_done')), findsWidgets);
    expect(r.askBodies.length, 1);
    await teardown(t);
  });

  for (final (name, paid, direct, key) in [
    ('Direct, ख़रीदे 0', 0, true, 'ait_free_busy'),
    ('Direct, ख़रीदे हैं', 7, true, 'ait_e503'),
    ('Play', 0, false, 'ait_e503'),
  ]) {
    testWidgets('503 busy (सबका मुफ़्त हिस्सा पूरा), $name → सही वाक्य', (t) async {
      final r = FakeRelay()
        ..quota = _pt(5, paid)
        ..asks.addAll([
          (200, _with(answerV12(), 4, paid)),
          (503, {'error': 'busy', 'quota': _pt(4, paid)}),
        ]);
      final st = await _open(t, r, direct: direct);
      await _tap(t, 'aitg_again');
      expect(t.widget<Text>(_k('ait_line')).data, st.s.t(key));
      expect(find.text('360 का 10% = 36'), findsOneWidget);
      await teardown(t);
    });
  }

  testWidgets('पुराना रिले (per_tap नहीं): न ⚡, न पंक्ति, 0 पर भी "फिर से" पहले जैसा', (t) async {
    final r = FakeRelay()..asks.addAll([(200, answerV12(free: 0)), (200, againReply(1, free: 0))]);
    await _open(t, r);
    expect(_k('ait_bolt'), findsNothing);
    expect(_k('ait_cost_line'), findsNothing);
    await _tap(t, 'aitg_again');
    expect(find.byType(AitRechargeScreen), findsNothing);
    expect(find.text('100 का 15% = 15'), findsOneWidget);
    await teardown(t);
  });

  test('ऐप अपना संस्करण और अनुरोध की पहचान भेजता है (रिले इन्हीं से गिनती करता है)', () async {
    // संस्करण: रिले 0.6.3+ को per_tap मानती है; rid: नेट टूटकर दोबारा गया अनुरोध दो बार न कटे
    final r = FakeRelay();
    final p = await _prefs();
    final api = AitApi(prefs: p, appId: 'ABCD-2345', http: r.call);
    await api.follow(doubtId: 'd', step: 0, q: 'x', mode: 'fast', teacher: 'r');
    await api.again(doubtId: 'd', depth: 1, prev: '', q: 'x', mode: 'slow', teacher: 'r');
    final heads = [for (final l in r.log) if (l.$2.path.endsWith('/ask')) l.$3];
    expect(heads, hasLength(2));
    for (final h in heads) {
      expect(h['X-App-Id'], 'ABCD2345');
      expect(h['X-App-Ver'], matches(RegExp(r'^\d+\.\d+\.\d+$')));
    }
    expect({for (final b in r.askBodies) b['rid']}, hasLength(2));
  });

  for (final (lang, w, h, font) in [('hi', 360.0, 800.0, 1.0), ('en', 360.0, 800.0, 1.0), ('hi', 320.0, 640.0, 1.3), ('en', 320.0, 640.0, 1.3)]) {
    testWidgets('तस्वीरें $lang ${w.toInt()}×${h.toInt()} फ़ॉन्ट $font: ख़र्च की पंक्ति कटती नहीं', (t) async {
      final tag = '$lang${w.toInt()}';
      final r = FakeRelay()
        ..quota = _pt(5)
        ..asks.addAll([(200, _with(answerV12(), 4)), (200, _with(againReply(1), 0))]);
      final st = await _open(t, r, lang: lang, w: w, h: h, font: font, shot: '0_शुरू_$tag');
      void fits() {
        final line = t.getRect(_k('ait_cost_line'));
        expect(line.left, greaterThanOrEqualTo(0));
        expect(line.right, lessThanOrEqualTo(w));
        expect(t.takeException(), isNull);
      }

      fits();
      await _shot(t, '1_गेट_$tag');
      await _tap(t, 'aitg_again');
      expect(_costText(t), st.s.t('ait_tap_zero'));
      fits();
      await _shot(t, '2_शून्य_$tag');
      await _tap(t, 'aitg_ok');
      fits();
      await _shot(t, '3_और_पूछें_$tag');
      await _tap(t, 'ait_practice');
      fits();
      await _shot(t, '4_अभ्यास_$tag');
      await teardown(t);
    });
  }
}
