// फ़ोन की पहचान से फ़्री महीना (निदेशक, 27 दिसं 2026: "आइडेंटिटी के लिए डिवाइस आईडी लीजिए… हमें उस फ़ोन से मतलब है")।
// ऐप हटाकर/डेटा मिटाकर नया Gmail = वही महीना; बीच महीने वाले का दिन नहीं कटता; नेट/रिले न मिले तो ताला नहीं।
// तस्वीरें: flutter test --update-goldens test/phone_trial_test.dart → test/goldens/phone_trial/ (commit नहीं होतीं)
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/phone_mark.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/core/trial.dart';
import 'package:oprep/screens/privacy.dart';
import 'package:oprep/widgets/premium_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show app, seeded, settle;
import 'support/test_fonts.dart';

DateTime _wall = DateTime.utc(2027);
final _t = Trial.instance;

DateTime ist(int y, int m, int d, [int h = 12]) => DateTime.utc(y, m, d, h).subtract(const Duration(hours: 5, minutes: 30));

class _Acc implements AccountClock {
  _Acc(this.accountCreatedAt);
  @override
  DateTime? accountCreatedAt;
  bool net = true;
  @override
  Future<DateTime?> serverNow() async => net ? _wall : null;
}

/// रिले: एक फ़ोन का पहला दिन (test_v14.py में असली नियम परखे हैं; यहाँ उसका ऐप वाला सिरा)
class _Phone implements PhoneClock {
  PhoneAnswer answer = PhoneAnswer.ok;
  DateTime? first_;
  final asked = <(String, DateTime?)>[];
  @override
  Future<({PhoneAnswer answer, DateTime? first})> first(String what, DateTime? since) async {
    asked.add((what, since));
    if (answer != PhoneAnswer.ok) return (answer: answer, first: null);
    return (answer: answer, first: first_ ??= since ?? _wall);
  }
}

Future<SharedPreferences> _fresh() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Phone phone;
  Object? mark = 'ab' * 32;
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('oprep/device'), (c) async => switch (c.method) { 'simCountry' => 'in', 'phoneMark' => mark, _ => true });
    await loadAppFonts();
    await loadEmojiFonts();
  });
  setUp(() {
    phone = _Phone();
    Trial.debugWall = () => _wall;
    Trial.debugMono = () => Duration.zero;
    Trial.debugPhone = phone;
    Trial.debugOn = true;
    Flavor.debugOverride = Flavor.direct;
    ProAccess.debugEnforce = true;
    ProAccess.debugPaid = false;
  });
  tearDown(() {
    Trial.debugWall = null;
    Trial.debugMono = null;
    Trial.debugPhone = null;
    Trial.debugOn = null;
    Flavor.debugOverride = null;
    ProAccess.debugEnforce = ProAccess.debugPaid = null;
    final b = TestWidgetsFlutterBinding.instance.platformDispatcher..clearAllTestValues();
    b.views.first.reset();
  });

  group('छेद बंद', () {
    test('ऐप हटाया या डेटा मिटाया, फिर नया Gmail: वही पुराना महीना', () async {
      _wall = ist(2027, 1, 10);
      _t.init(await _fresh());
      await _t.sync(_Acc(_wall));
      expect(_t.lastDay, DateTime.utc(2027, 2, 9));
      expect(phone.asked.single.$1, 'pro_month');
      _wall = ist(2027, 2, 20);
      _t.init(await _fresh());
      await _t.sync(_Acc(_wall));
      expect(_t.lastDay, DateTime.utc(2027, 2, 9));
      expect(ProAccess.strict, isTrue);
    });

    test('नए ऐप से पहले से चल रहे महीने वाला: एक दिन नहीं कटता, रिले को अपना पहला दिन बताता है', () async {
      final p = await _fresh();
      Trial.debugPhone = null; // पुराना ऐप: फ़ोन वाली बात नहीं थी
      _wall = ist(2027, 1, 1);
      _t.init(p);
      await _t.sync(_Acc(_wall));
      final last = _t.lastDay;
      Trial.debugPhone = phone;
      _wall = ist(2027, 1, 15);
      _t.init(p);
      await _t.sync(_Acc(ist(2027, 1, 1)));
      expect(phone.asked.single.$2, ist(2027, 1, 1));
      expect((_t.lastDay, _t.daysLeft), (last, 16));
    });

    test('रिले बाद में दिन लौटाए (साझा MediaDrm पकड़ी गई): कटा महीना वापस', () async {
      _wall = ist(2027, 2, 20);
      phone.first_ = ist(2027, 1, 1);
      final p = await _fresh();
      _t.init(p);
      final a = _Acc(_wall);
      await _t.sync(a);
      expect(ProAccess.strict, isTrue);
      phone.first_ = ist(2027, 2, 20);
      _wall = ist(2027, 2, 21, 13);
      await _t.sync(a);
      expect(ProAccess.unlocked, isTrue);
      _t.init(p); // ऐप दोबारा खुला, दर्ज दिन वही
      expect(_t.startDay, DateTime.utc(2027, 2, 20));
    });
  });

  group('कब पूछता है', () {
    test('जवाब मिल गया तो दिन में एक बार; न मिले तो 10 मिनट से पहले दोबारा नहीं', () async {
      _wall = ist(2027, 1, 10);
      _t.init(await _fresh());
      final a = _Acc(_wall);
      phone.answer = PhoneAnswer.down;
      await _t.sync(a);
      await _t.sync(a);
      expect(phone.asked, hasLength(1));
      _wall = _wall.add(const Duration(minutes: 11));
      phone.answer = PhoneAnswer.ok;
      await _t.sync(a);
      _wall = _wall.add(const Duration(hours: 20));
      await _t.sync(a);
      expect(phone.asked, hasLength(2));
      _wall = _wall.add(const Duration(hours: 5));
      await _t.sync(a);
      expect(phone.asked, hasLength(3));
    });

    test('ट्रायल बंद या Play वाला build: रिले से कोई बात नहीं', () async {
      Trial.debugPhone = null;
      for (final (on, direct) in [(false, true), (true, false)]) {
        Trial.debugOn = on;
        Flavor.debugOverride = direct ? Flavor.direct : null;
        _wall = ist(2027, 1, 10);
        final p = await _fresh();
        _t.init(p);
        await _t.sync(_Acc(_wall));
        expect(p.getString(Trial.key) ?? '', isNot(contains('"a"')), reason: 'पूछने का निशान नहीं');
      }
    });
  });

  test('रिले बंद या नेट बंद: महीना चलता रहे; 3 दिन बाद भी केवल नेट बंद होने पर नेट माँगे', () async {
    _wall = ist(2027, 1, 10);
    final p = await _fresh();
    _t.init(p);
    final a = _Acc(_wall);
    phone.answer = PhoneAnswer.down;
    await _t.sync(a);
    _wall = ist(2027, 1, 14);
    await _t.sync(a);
    expect((_t.needNet, ProAccess.unlocked), (false, true), reason: 'रिले हमारी ओर से बंद: छात्र से कुछ न कहो');
    phone.answer = PhoneAnswer.noNet;
    a.net = false;
    _wall = ist(2027, 1, 15);
    _t.init(p); // पूछने का पहला दिन याद रहता है
    expect(_t.needNet, isFalse, reason: 'अभी कोशिश नहीं की');
    await _t.sync(a);
    expect((_t.needNet, ProAccess.unlocked, _t.daysLeft), (true, true, 25));
    phone.answer = PhoneAnswer.ok;
    await _t.sync(a, force: true);
    expect((_t.needNet, _t.daysLeft), (false, 25));
  });

  group('रिले को क्या जाता है', () {
    late SharedPreferences p;
    final sent = <(Uri, Map<String, String>, String?)>[];
    var drive = 200, relay = 200;
    Future<AitResp> http(String m, Uri u, Map<String, String> h, String? b, Duration d) async {
      sent.add((u, h, b));
      if (u.host == 'drive.google.com') return AitResp(drive, drive == 200 ? '{"base":"https://relay.test"}' : '');
      return AitResp(relay, relay == 200 ? '{"first":${ist(2027, 1, 1).millisecondsSinceEpoch}}' : '{}');
    }

    setUp(() async {
      p = await _fresh();
      sent.clear();
      drive = relay = 200;
      await Premium.instance.init(p, deviceIdForTest: 'device-123');
    });

    test('केवल hash: नाम, ईमेल, Android ID या भुगतान की चाबी नहीं', () async {
      final r = await RelayPhoneClock(p, http: http).first('pro_month', ist(2027, 1, 3));
      expect((r.answer, r.first), (PhoneAnswer.ok, ist(2027, 1, 1)));
      final b = jsonDecode(sent.last.$3!) as Map;
      expect(sent.last.$1.path, '/trial');
      expect(b.keys, unorderedEquals(['what', 'phone', 'drm', 'since']));
      expect(b['phone'], matches(RegExp(r'^[0-9a-f]{64}$')));
      expect((b['phone'], b['drm']), (phoneId(), mark));
      for (final x in ['device-123', Premium.instance.payKey]) {
        expect('${sent.last}', isNot(contains(x)));
      }
    });

    test('MediaDrm न मिले तो भी चलता है; नेट बंद और रिले बंद/पुराना अलग पहचाने जाते हैं', () async {
      mark = null;
      addTearDown(() => mark = 'ab' * 32);
      expect((await RelayPhoneClock(p, http: http).first('pro_month', null)).answer, PhoneAnswer.ok);
      final b = jsonDecode(sent.last.$3!) as Map;
      expect((b['drm'], b.containsKey('since')), ('', false));
      relay = 404;
      expect((await RelayPhoneClock(p, http: http).first('pro_month', null)).answer, PhoneAnswer.down);
      relay = 0;
      expect((await RelayPhoneClock(p, http: http).first('pro_month', null)).answer, PhoneAnswer.down);
      drive = 0;
      expect((await RelayPhoneClock(p, http: http).first('pro_month', null)).answer, PhoneAnswer.noNet);
    });
  });

  for (final (lang, w, h, font) in [('hi', 360.0, 800.0, 1.0), ('en', 360.0, 800.0, 1.0), ('hi', 320.0, 640.0, 1.3), ('en', 320.0, 640.0, 1.3)]) {
    testWidgets('नेट वाली पट्टी और निजता की पंक्ति $lang ${w.toInt()}×${h.toInt()} फ़ॉन्ट $font', (t) async {
      final tag = '$lang${w.toInt()}';
      t.view.physicalSize = Size(w * 3, h * 3);
      t.view.devicePixelRatio = 3.0;
      t.platformDispatcher.textScaleFactorTestValue = font;
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      final st = await seeded(t, lang: lang);
      _wall = ist(2027, 1, 10);
      phone.answer = PhoneAnswer.noNet;
      final a = _Acc(_wall);
      await t.runAsync(() async {
        _t.init(st.store.prefs);
        await _t.sync(a);
        _wall = ist(2027, 1, 13, 14);
        await _t.sync(a);
      });
      await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: Column(children: [TrialStrip(padding: EdgeInsets.all(12))])))));
      await settle(t);
      final net = find.byKey(const ValueKey('trial_net'));
      expect(net, findsOneWidget);
      for (final k in ['tri_net', 'tri_net_s', 'tri_net_go']) {
        final f = find.text(st.s.t(k).replaceAll('▶', '').trim());
        expect(f, findsOneWidget, reason: k);
        expect(t.renderObject<RenderBox>(f).hasSize, isTrue);
      }
      expect(t.takeException(), isNull);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/phone_trial/नेट_पट्टी_$tag.png'));
      phone.answer = PhoneAnswer.ok;
      await t.tap(net);
      await settle(t);
      expect(net, findsNothing);
      expect(find.byKey(const ValueKey('trial_strip')), findsOneWidget);

      await t.pumpWidget(app(st, const PrivacyScreen()));
      await settle(t);
      final line = find.text(st.s.t('privacy_phone').replaceFirst('• ', ''));
      await t.scrollUntilVisible(line, 200, scrollable: find.byType(Scrollable).first);
      await settle(t);
      expect(t.takeException(), isNull);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/phone_trial/निजता_$tag.png'));
      Flavor.debugOverride = null;
      expect(privacyText(st.s), isNot(anyOf(contains(st.s.t('privacy_phone')), contains(st.s.t('privacy_pro_phone')))), reason: 'Play वाले build में यह पंक्ति नहीं');
      await t.pumpWidget(const SizedBox());
    });
  }
}
