// क़ीमत वाला पन्ना, फ़्री महीने में भी (निदेशक, 25 दिसं 2026: "free ke sath sath pricing page banaiye, koi agar pahle hi
// payment karna chahe to kar le") + फ़्री दिन न कटें + AI टीचर की रोज़ की सीमा फ़्री महीने में भी।
// PNG: flutter test --update-goldens test/pricing_page_test.dart → test/goldens/pricing/
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/payment.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/core/trial.dart';
import 'package:oprep/screens/ai_teacher.dart';
import 'package:oprep/screens/ai_teacher_recharge.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/premium_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ai_teacher_test.dart' as ait;
import 'rzp_checkout_test.dart' show FakeRelay, FakeCheckout;
import 'screens_test.dart' show seeded, app, settle;
import 'support/test_fonts.dart';

DateTime _d(int y, int m, int d) => DateTime.utc(y, m, d);

class _Acc implements AccountClock {
  _Acc(this.accountCreatedAt, this.server);
  @override
  final DateTime? accountCreatedAt;
  final DateTime? server;
  @override
  Future<DateTime?> serverNow() async => server;
}

/// Direct, महीना चालू: खाता 10 जन 2027, आज 16 जन → आख़िरी फ़्री दिन 9 फ़र, 24 दिन बाकी
Future<void> _trial(WidgetTester t, SharedPreferences prefs, {DateTime? now, bool? paid = false}) async {
  final at = now ?? DateTime.utc(2027, 1, 16, 6);
  Flavor.debugOverride = Flavor.direct;
  ProAccess.debugEnforce = true;
  ProAccess.debugPaid = paid;
  Trial.debugOn = true;
  Trial.debugWall = () => at;
  Trial.debugMono = () => Duration.zero;
  Trial.instance.init(prefs);
  await t.runAsync(() => Trial.instance.sync(_Acc(DateTime.utc(2027, 1, 10, 6), at), force: true));
}

void _phone(WidgetTester t, {double w = 360, double h = 800, double scale = 1}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _wait(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await settle(t);
  }
}

Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
}

Finder _k(String k) => find.byKey(ValueKey(k));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
    await loadEmojiFonts();
  });
  tearDown(() {
    Flavor.debugOverride = null;
    ProAccess.debugEnforce = ProAccess.debugPaid = ProAccess.debugTrial = null;
    Trial.debugOn = null;
    Trial.debugWall = null;
    Trial.debugMono = null;
  });

  group('फ़्री दिन नहीं कटते (creditFreeDays)', () {
    String f(String exp, DateTime today, {DateTime? last}) => creditFreeDays(exp, from: _d(2027, 1, 10), lastFree: last ?? _d(2027, 2, 9), today: today);
    test('अनलॉकर / पुरानी रिले का कोड (भुगतान के दिन से) → महीना ख़त्म होने के बाद से; कोड बाद में डालें तब भी', () {
      expect(f('270216', _d(2027, 1, 16)), '270309', reason: '1 माह');
      expect(f('270716', _d(2027, 1, 16)), '270809', reason: '6 माह');
      expect(f('280116', _d(2027, 1, 16)), '280209', reason: '1 साल');
      expect(f('270216', _d(2027, 1, 25)), '270309', reason: '9 दिन बाद डाला');
      expect(f('270716', _d(2027, 3, 20)), '270809', reason: 'दोबारा इंस्टॉल');
    });
    test('नई रिले (free_until जुड़ा हुआ), लाइफ़टाइम, महीने के बाद की ख़रीद: दोबारा कुछ नहीं जुड़ता', () {
      expect(f('270309', _d(2027, 1, 16)), '270309');
      expect(f('280209', _d(2027, 1, 16)), '280209');
      expect(f('991231', _d(2027, 1, 16)), '991231');
      expect(f('270320', _d(2027, 2, 20)), '270320', reason: 'महीने के 11 दिन बाद लिया');
      expect(f('270716', _d(2027, 6, 16)), '270716', reason: 'जून में लिया 1 माह, 6 माह वाला नहीं समझना');
    });
    test('महीने का छोटा होना: अनलॉकर जैसा (31 जन + 1 = 28 फ़र)', () {
      expect(yymmdd(addMonths(_d(2027, 1, 31), 1)), '270228');
      expect(yymmdd(addMonths(_d(2027, 12, 31), 2)), '280229');
      expect(f('270108', _d(2026, 12, 8)), '270309', reason: 'रिलीज़ के दिन से पहले की जाँच-ख़रीद');
      expect(f('270228', _d(2027, 1, 30), last: _d(2027, 1, 31)), '270228');
    });
    test('हर दिन × हर योजना: भुगतान किसी भी दिन हो, अंत = आख़िरी फ़्री दिन + योजना', () {
      for (var i = 0; i <= 30; i++) {
        final day = _d(2027, 1, 10 + i);
        for (final m in [1, 6, 12]) {
          final want = yymmdd(addMonths(_d(2027, 2, 9), m));
          expect(f(yymmdd(addMonths(day, m)), day), want, reason: '$day +$m');
          expect(f(want, day), want);
        }
      }
    });
  });

  testWidgets('ऐप रिले को आख़िरी फ़्री दिन भेजता है; लाइफ़टाइम में नहीं', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    for (final (plan, want) in [(kProPlans[0], '270209'), (kProPlans[3], null)]) {
      final r = FakeRelay();
      await RazorpayPay(prefs: prefs, appId: 'ABCDEFGH', http: r.call, checkout: FakeCheckout(RzpCheckoutStatus.success).call, redeem: (_) async => (ok: true, expired: false))
          .buy(plan, freeUntil: '270209');
      expect(r.calls.firstWhere((x) => x.$2.endsWith('/order')).$3!['free_until'], want);
    }
  });

  group('पन्ना', () {
    for (final (lang, w, h, scale) in [('hi', 360.0, 800.0, 1.0), ('en', 360.0, 800.0, 1.0), ('hi', 320.0, 640.0, 1.3), ('en', 320.0, 640.0, 1.3)]) {
      testWidgets('फ़्री महीने में: प्लान, तारीख़ें, AI रिचार्ज अलग $lang ${w.toInt()} ×$scale', (t) async {
        _phone(t, w: w, h: h, scale: scale);
        final st = await seeded(t, lang: lang);
        await t.runAsync(() => Premium.instance.init(st.store.prefs, deviceIdForTest: 'device-123'));
        await _trial(t, st.store.prefs);
        final r = FakeRelay(), c = FakeCheckout(RzpCheckoutStatus.success);
        if (scale == 1) {
          r
            ..healthTest = false
            ..key = 'rzp_live_X'; // असली भुगतान वाला रूप: TEST का पाठ नहीं
        }
        final pay = RazorpayPay(prefs: st.store.prefs, appId: Premium.instance.appId, http: r.call, checkout: c.call, redeem: (_) async => (ok: true, expired: false));
        await t.pumpWidget(app(st, PremiumScreen(rzp: pay)));
        await _wait(t);
        expect(t.takeException(), isNull);
        final date = lang == 'hi' ? '9 फ़रवरी' : '9 Feb';
        expect(t.widget<Text>(_k('prl_what')).data, contains(date));
        expect(t.widget<Text>(_k('prl_what_s')).data, contains(date));
        for (final (id, d) in [('m1', '09-03-2027'), ('m6', '09-08-2027'), ('y1', '09-02-2028')]) {
          expect(t.widget<Text>(_k('pr_until_$id')).data, contains(d));
        }
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/pricing/trial_${lang}_${w.toInt()}.png'));
        if (w == 360) {
          expect(t.getBottomLeft(_k('pr_ai')).dy, lessThanOrEqualTo(h), reason: 'एक स्क्रीन में पूरा');
        }
        await t.scrollUntilVisible(_k('pr_ai'), 120, scrollable: find.byType(Scrollable).first);
        await settle(t);
        expect(t.widget<Text>(_k('pr_ai_s')).data, contains('${AitQuota.freePerDay}'));
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/pricing/trial_${lang}_${w.toInt()}_end.png'));
        await t.scrollUntilVisible(_k('rzp_pay'), -120, scrollable: find.byType(Scrollable).first);
        await settle(t);
        await t.tap(_k('rzp_pay'));
        await _wait(t);
        expect(r.calls.firstWhere((x) => x.$2.endsWith('/order')).$3!['free_until'], '270209');
        expect(t.takeException(), isNull);
        await _end(t);
      });
    }

    testWidgets('AI रिचार्ज का हिस्सा रिचार्ज-पन्ना खोलता है', (t) async {
      _phone(t);
      final st = await seeded(t);
      await _trial(t, st.store.prefs);
      await t.pumpWidget(app(st, PremiumScreen(rzp: RazorpayPay(prefs: st.store.prefs, appId: 'ABCDEFGH', http: FakeRelay().call, checkout: FakeCheckout(RzpCheckoutStatus.success).call, redeem: (_) async => (ok: true, expired: false)))));
      await _wait(t);
      await t.tap(_k('pr_ai'));
      await _wait(t);
      expect(find.byType(AitRechargeScreen), findsOneWidget);
      await _end(t);
    });

    testWidgets('रिले चुप: UPI + कोड अपने-आप खुला', (t) async {
      _phone(t, h: 1400);
      final st = await seeded(t);
      await _trial(t, st.store.prefs);
      final r = FakeRelay()..healthTest = null;
      await t.pumpWidget(app(st, PremiumScreen(rzp: RazorpayPay(prefs: st.store.prefs, appId: 'ABCDEFGH', http: r.call, checkout: FakeCheckout(RzpCheckoutStatus.success).call, redeem: (_) async => (ok: true, expired: false)))));
      await _wait(t);
      expect(_k('prl_upi'), findsOneWidget);
      expect(_k('premium_code'), findsOneWidget);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/pricing/upi_open_hi_360.png'));
      await _end(t);
    });

    testWidgets('PRO चालू: दोबारा भुगतान का बटन नहीं; महीने के बाद ताला-पाठ', (t) async {
      _phone(t);
      final st = await seeded(t);
      await _trial(t, st.store.prefs, paid: true);
      await t.pumpWidget(app(st, const PremiumScreen()));
      await _wait(t);
      expect(find.text(st.s.t('pr_on')), findsOneWidget);
      for (final k in ['rzp_pay', 'prl_upi', 'prl_plan_y1']) {
        expect(_k(k), findsNothing, reason: k);
      }
      expect(_k('premium_code'), findsOneWidget);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/pricing/paid_hi_360.png'));
      await _end(t);
      await _trial(t, st.store.prefs, now: DateTime.utc(2027, 2, 12, 6));
      await t.pumpWidget(app(st, PremiumScreen(what: (_) => 'बॉस-लड़ाई')));
      await _wait(t);
      expect(_k('tri_safe'), findsOneWidget);
      expect(_k('prl_plan_y1'), findsOneWidget);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/pricing/locked_hi_360.png'));
      await _end(t);
    });

    testWidgets('Play: न दाम, न UPI/Razorpay, न AI रिचार्ज; साइड पैनल में पंक्ति नहीं', (t) async {
      _phone(t);
      final st = await seeded(t);
      await _trial(t, st.store.prefs);
      Flavor.debugOverride = Flavor.oprep;
      await t.pumpWidget(app(st, const PremiumScreen()));
      await _wait(t);
      for (final k in ['rzp_pay', 'rzp_or', 'prl_upi', 'premium_code', 'pr_ai', 'prl_plan_m1']) {
        expect(_k(k), findsNothing, reason: k);
      }
      expect(find.textContaining('₹'), findsNothing);
      expect(_k('prl_play_info'), findsOneWidget);
      await t.pumpWidget(app(st, const Scaffold(body: AppDrawer())));
      await settle(t);
      expect(_k('dr_pro'), findsNothing);
      await _end(t);
    });

    testWidgets('साइड पैनल (Direct): पंक्ति से पन्ना खुलता है', (t) async {
      for (final (lang, w, scale) in [('hi', 360.0, 1.0), ('en', 320.0, 1.3)]) {
        _phone(t, w: w, scale: scale);
        final st = await seeded(t, lang: lang);
        await _trial(t, st.store.prefs);
        await t.pumpWidget(app(st, const Scaffold(body: SizedBox(width: 304, child: AppDrawer()))));
        await settle(t);
        expect(_k('dr_pro'), findsOneWidget);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/pricing/drawer_${lang}_${w.toInt()}.png'));
        await _end(t);
      }
    });
  });

  group('AI टीचर की सीमा (निदेशक, 25 दिसं: "free main bhi ai teacher use ki limit")', () {
    testWidgets('फ़्री महीने में और PRO में भी: 5 पूरे → रिले का 402 → रिचार्ज-पन्ना; ऐप रिले को ट्रायल/PRO नहीं बताता', (t) async {
      for (final paid in [false, true]) {
        _phone(t);
        final st = await seeded(t);
        await _trial(t, st.store.prefs, paid: paid);
        expect(ProAccess.unlocked, isTrue, reason: 'बाकी सब खुला');
        final r = ait.FakeRelay()..quota = {'free_left': 0, 'paid_left': 0, 'paid_expires': null};
        r.asks.add((402, {'need': 'refill', 'quota': {'free_left': 0, 'paid_left': 0, 'paid_expires': null}}));
        await t.pumpWidget(app(st, AiTeacherScreen(key: ValueKey(paid), appId: 'ABCDEFGH', http: r.call)));
        await _wait(t);
        await t.enterText(find.byType(TextField).first, '15% कैसे निकालें?');
        await t.testTextInput.receiveAction(TextInputAction.send);
        await _wait(t);
        if (find.byType(AitRechargeScreen).evaluate().isEmpty) {
          await t.tap(_k('ait_send'));
          await _wait(t);
        }
        expect(find.byType(AitRechargeScreen), findsOneWidget, reason: 'paid=$paid');
        final ask = r.log.firstWhere((l) => l.$2.path.endsWith('/ask'));
        expect('${ask.$3} ${ask.$4}'.toLowerCase(), isNot(anyOf(contains('trial'), contains('premium'))));
        await _end(t);
      }
    });
  });
}
