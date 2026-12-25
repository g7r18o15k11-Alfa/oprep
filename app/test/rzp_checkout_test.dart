// Razorpay checkout (निदेशक 20 दिसं): Direct में "Razorpay से भुगतान (TEST)" → पे-रिले से order → checkout → /verify →
// कोड अपने-आप Premium.unlock वाले रास्ते से → सफल-पन्ना; रद्द/विफल/नेटवर्क पर साफ़ संदेश, UPI + कोड नीचे बना रहे।
// Play/constable पर Razorpay का बटन/कॉल बिल्कुल नहीं।
// पुराने कोड पर fail: RazorpayProvider.available हमेशा false था, RazorpayPay/rzp_pay बटन नहीं थे।
// PNG: flutter test --update-goldens test/rzp_checkout_test.dart → test/goldens/rzp/
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart' show AitResp;
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/payment.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/widgets/premium_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show seeded, app, settle;
import 'support/test_fonts.dart';

/// नक़ली पे-रिले: Drive की pay_url.json + /order + /verify
class FakeRelay {
  FakeRelay({this.base = 'https://pay.example.test/pay'});
  String base;
  int orderStatus = 200;
  List<int> verifyStatuses = [200];
  bool repeat = false;
  String key = 'rzp_test_UEHc5uh0elMbaL';

  /// /health का जवाब; null = रिले चुप
  bool? healthTest = true;
  final calls = <(String, String, Map?)>[];

  Future<AitResp> call(String method, Uri uri, Map<String, String> headers, String? body, Duration timeout) async {
    final j = body == null ? null : jsonDecode(body) as Map;
    calls.add((method, uri.toString(), j));
    if (uri.toString() == kPayUrlFile) return AitResp(200, jsonEncode({'base': base}));
    if (uri.path.endsWith('/health')) return healthTest == null ? const AitResp(0, '') : AitResp(200, jsonEncode({'ok': true, 'configured': true, 'test': healthTest}));
    if (uri.path.endsWith('/order')) {
      if (orderStatus != 200) return AitResp(orderStatus, orderStatus == 0 ? '' : '{"ok":false,"error":"x"}');
      final amt = {'m1': 5000, 'm6': 25000, 'y1': 50000, 'life': 100000}[j!['plan']];
      return AitResp(200, jsonEncode({'ok': true, 'order_id': 'order_F1', 'amount': amt, 'currency': 'INR', 'key_id': key, 'test': key.startsWith('rzp_test_')}));
    }
    if (uri.path.endsWith('/verify')) {
      final st = verifyStatuses.length > 1 ? verifyStatuses.removeAt(0) : verifyStatuses.first;
      if (st == 0) return const AitResp(0, '');
      if (st != 200) return AitResp(st, '{"ok":false,"error":"signature"}');
      return AitResp(200, jsonEncode({'ok': true, 'code': '271220-GJGJ-5NQZ', 'exp': '271220', 'plan': j!['plan'] ?? 'y1', if (repeat) 'repeat': true}));
    }
    return const AitResp(404, '{}');
  }

  int count(String p) => calls.where((c) => c.$2.endsWith(p)).length;
}

class FakeCheckout {
  FakeCheckout(this.status);
  RzpCheckoutStatus status;
  final opened = <Map<String, dynamic>>[];
  Future<RzpCheckoutResult> call(Map<String, dynamic> o) async {
    opened.add(o);
    return status == RzpCheckoutStatus.success
        ? RzpCheckoutResult(status, paymentId: 'pay_F1', orderId: '${o['order_id']}', signature: 'sig')
        : RzpCheckoutResult(status);
  }
}

void _phone(WidgetTester t, {double w = 360, double h = 800}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _wait(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await settle(t);
  }
}

Future<void> _shot(WidgetTester t, String name) async {
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/rzp/$name.png'));
}

Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
}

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
    ProAccess.debugEnforce = null;
    ProAccess.debugPaid = null;
  });

  group('प्रदाता और स्थिरांक', () {
    test('Direct = UPI + Razorpay; Play/constable पर Razorpay नहीं; Test key', () {
      expect(kRazorpayKeyId, 'rzp_test_UEHc5uh0elMbaL');
      for (final f in [Flavor.oprep, Flavor.constable]) {
        Flavor.debugOverride = f;
        expect(const RazorpayProvider().available, isFalse, reason: f);
        expect(PaymentProviders.available, isEmpty, reason: f);
      }
      Flavor.debugOverride = Flavor.direct;
      expect(PaymentProviders.available.map((p) => p.id), ['upi_code', 'razorpay']);
    });

    test('रिले का कोड-सूत्र = ऐप का अनलॉक-सूत्र (razorpay_relay/test_pay.py वाला ही नमूना)', () {
      expect(codeFor('unit-test-unlock-secret', 'ABCDEFGH', '271220'), '271220-GJGJ-5NQZ');
      expect(checkUnlockCode('271220-GJGJ-5NQZ', secret: 'unit-test-unlock-secret', appId: 'ABCDEFGH', today: DateTime(2026, 12, 20))?.exp, '271220');
      expect(proExpText('271220'), '20-12-2027');
      expect(proExpText('991231'), 'लाइफ़टाइम');
    });
  });

  group('RazorpayPay बहाव (नक़ली रिले + checkout)', () {
    late SharedPreferences prefs;
    late List<String> redeemed;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      redeemed = [];
    });
    RazorpayPay mk(FakeRelay r, FakeCheckout c, {bool redeemOk = true}) => RazorpayPay(
        prefs: prefs,
        appId: 'ABCD-EFGH',
        http: r.call,
        checkout: c.call,
        redeem: (code) async {
          redeemed.add(code);
          return (ok: redeemOk, expired: false);
        });

    test('सफल: order → checkout (बिना निजी डेटा) → verify → कोड लगा', () async {
      final r = FakeRelay(), c = FakeCheckout(RzpCheckoutStatus.success);
      final res = await mk(r, c).buy(kProPlans[2]);
      expect(res.outcome, RzpOutcome.ok);
      expect(res.exp, '271220');
      expect(redeemed, ['271220-GJGJ-5NQZ'], reason: 'Premium.unlock वाले रास्ते से');
      final o = c.opened.single;
      expect(o['order_id'], 'order_F1');
      expect(o['amount'], 50000, reason: 'रकम रिले की');
      expect(o['key'], 'rzp_test_UEHc5uh0elMbaL');
      expect(o.containsKey('prefill'), isFalse, reason: 'नाम/फ़ोन/ईमेल नहीं');
      expect(o['notes'], {'app_id': 'ABCDEFGH', 'plan': 'y1'});
      final order = r.calls.firstWhere((x) => x.$2.endsWith('/order')).$3!;
      expect(order, {'plan': 'y1', 'app_id': 'ABCDEFGH'}, reason: 'ऐप रकम नहीं भेजता');
      final v = r.calls.firstWhere((x) => x.$2.endsWith('/verify')).$3!;
      expect(v, {'order_id': 'order_F1', 'payment_id': 'pay_F1', 'signature': 'sig', 'plan': 'y1', 'app_id': 'ABCDEFGH'});
      expect(prefs.getString(RazorpayPay.kPending), isNull);
    });

    test('TEST/Live रिले की key से: पता न हो तो null; TEST दिखाकर Live निकले तो checkout नहीं, दोबारा दबाने पर ही', () async {
      final off = FakeRelay()..healthTest = null;
      final p0 = mk(off, FakeCheckout(RzpCheckoutStatus.success));
      await p0.probe();
      expect(p0.testMode, isNull);
      final live = FakeRelay()
        ..key = 'rzp_live_X'
        ..healthTest = false;
      final p1 = mk(live, FakeCheckout(RzpCheckoutStatus.success));
      await p1.probe();
      expect(p1.testMode, isFalse);
      // पन्ना खुलने के बाद रिले Test से Live हुई
      final r = FakeRelay(), c = FakeCheckout(RzpCheckoutStatus.success);
      final p = mk(r, c);
      await p.probe();
      expect(p.testMode, isTrue);
      r.key = 'rzp_live_X';
      expect((await p.buy(kProPlans[0])).outcome, RzpOutcome.nowLive);
      expect(c.opened, isEmpty, reason: 'बिना बताए असली पैसा नहीं');
      expect(p.testMode, isFalse);
      expect((await p.buy(kProPlans[0])).outcome, RzpOutcome.ok);
      expect(c.opened.single['key'], 'rzp_live_X');
    });

    test('रद्द / विफल / नेटवर्क: verify नहीं, कोड नहीं', () async {
      for (final (st, want) in [
        (RzpCheckoutStatus.cancelled, RzpOutcome.cancelled),
        (RzpCheckoutStatus.failure, RzpOutcome.failed),
        (RzpCheckoutStatus.network, RzpOutcome.network),
      ]) {
        final r = FakeRelay();
        expect((await mk(r, FakeCheckout(st)).buy(kProPlans[0])).outcome, want);
        expect(r.count('/verify'), 0);
      }
      expect(redeemed, isEmpty);
    });

    test('रिले बंद (Drive पर base ख़ाली) / order पर नेटवर्क नहीं', () async {
      final c = FakeCheckout(RzpCheckoutStatus.success);
      expect((await mk(FakeRelay(base: ''), c).buy(kProPlans[0])).outcome, RzpOutcome.relayDown);
      expect((await mk(FakeRelay()..orderStatus = 503, c).buy(kProPlans[0])).outcome, RzpOutcome.relayDown);
      expect((await mk(FakeRelay()..orderStatus = 0, c).buy(kProPlans[0])).outcome, RzpOutcome.network);
      expect(c.opened, isEmpty, reason: 'order के बिना checkout नहीं');
    });

    test('भुगतान हुआ पर verify पर नेटवर्क गया → pending सहेजा; "फिर जाँचें" पर नया भुगतान नहीं, वही जाँच', () async {
      final r = FakeRelay()..verifyStatuses = [0, 0, 200];
      final c = FakeCheckout(RzpCheckoutStatus.success);
      final p = mk(r, c);
      final a = await p.buy(kProPlans[1]);
      expect(a.outcome, RzpOutcome.pending);
      expect(a.paymentId, 'pay_F1');
      expect(p.hasPending, isTrue);
      expect(p.pendingPaymentId, 'pay_F1');
      final b = await p.buy(kProPlans[3]);
      expect(b.outcome, RzpOutcome.ok);
      expect(c.opened.length, 1, reason: 'दोबारा पैसा नहीं');
      expect(r.count('/order'), 1);
      expect(p.hasPending, isFalse);
    });

    test('दोहराव: रिले वही कोड दोबारा लौटाए (repeat) → ठीक; ग़लत हस्ताक्षर → verifyFailed + भुगतान-ID', () async {
      final ok = await mk(FakeRelay()..repeat = true, FakeCheckout(RzpCheckoutStatus.success)).buy(kProPlans[0]);
      expect(ok.outcome, RzpOutcome.ok);
      final bad = await mk(FakeRelay()..verifyStatuses = [400], FakeCheckout(RzpCheckoutStatus.success)).buy(kProPlans[0]);
      expect(bad.outcome, RzpOutcome.verifyFailed);
      expect(bad.paymentId, 'pay_F1');
      expect(prefs.getString(RazorpayPay.kPending), isNull);
    });

    test('कोड मिला पर फ़ोन पर नहीं लगा → codeRejected (कोड दिखे)', () async {
      final res = await mk(FakeRelay(), FakeCheckout(RzpCheckoutStatus.success), redeemOk: false).buy(kProPlans[0]);
      expect(res.outcome, RzpOutcome.codeRejected);
      expect(res.code, '271220-GJGJ-5NQZ');
    });
  });

  group('ताले-पन्ना: Razorpay पट्टी', () {
    Future<(FakeRelay, FakeCheckout)> open(WidgetTester t, {String lang = 'hi', double w = 360, double h = 800, RzpCheckoutStatus st = RzpCheckoutStatus.success, Widget? then}) async {
      _phone(t, w: w, h: h);
      final s = await seeded(t, lang: lang);
      await t.runAsync(() => Premium.instance.init(s.store.prefs, deviceIdForTest: 'device-123'));
      Flavor.debugOverride = Flavor.direct;
      ProAccess.debugEnforce = true;
      ProAccess.debugPaid = false;
      final r = FakeRelay(), c = FakeCheckout(st);
      final pay = RazorpayPay(prefs: s.store.prefs, appId: Premium.instance.appId, http: r.call, checkout: c.call, redeem: (_) async => (ok: true, expired: false));
      await t.pumpWidget(app(s, PremiumScreen(what: (l) => l == 'en' ? 'Revolt of 1857' : '1857 का विद्रोह', rzp: pay, then: then)));
      await settle(t);
      return (r, c);
    }

    Future<void> toPay(WidgetTester t) async {
      await t.scrollUntilVisible(find.byKey(const ValueKey('rzp_pay')), 150, scrollable: find.byType(Scrollable).first);
      await settle(t);
    }

    for (final (lang, w, h, tag) in [('hi', 360.0, 800.0, 'hi360'), ('hi', 320.0, 640.0, 'hi320'), ('en', 360.0, 800.0, 'en360')]) {
      testWidgets('Direct: Razorpay पट्टी (TEST) + नीचे UPI-बैकअप $tag', (t) async {
        await open(t, lang: lang, w: w, h: h);
        await toPay(t);
        expect(find.byKey(const ValueKey('rzp_test_badge')), findsOneWidget);
        expect(find.byKey(const ValueKey('rzp_test_note')), findsOneWidget);
        final box = t.getSize(find.byKey(const ValueKey('rzp_pay')));
        expect(box.height, inInclusiveRange(44, 48), reason: '44dp पट्टी (+3D होंठ)');
        await _shot(t, 'pay_$tag');
        // Razorpay चलता हो तो UPI-बैकअप बंद पट्टी में (25 दिसं: एक स्क्रीन वाला पन्ना); छूने पर खुले
        expect(find.byKey(const ValueKey('prl_upi')), findsNothing);
        await t.scrollUntilVisible(find.byKey(const ValueKey('rzp_or')), 150, scrollable: find.byType(Scrollable).first);
        await settle(t);
        await t.tap(find.byKey(const ValueKey('rzp_or')));
        await settle(t);
        await t.scrollUntilVisible(find.byKey(const ValueKey('premium_unlock')), 150, scrollable: find.byType(Scrollable).first);
        for (final k in ['rzp_or', 'prl_upi', 'prl_wa', 'premium_code', 'premium_unlock']) {
          expect(find.byKey(ValueKey(k)), findsOneWidget, reason: 'UPI-बैकअप: $k');
        }
        expect(t.takeException(), isNull);
        await _end(t);
      });
    }

    testWidgets('सफल → सफल-पन्ना (कोड + तारीख़) → आगे बढ़ें', (t) async {
      final (r, c) = await open(t, then: const Scaffold(body: Text('NEXT-PAGE')));
      await toPay(t);
      await t.tap(find.byKey(const ValueKey('rzp_pay')));
      await _wait(t);
      expect(c.opened, hasLength(1));
      expect(c.opened.single['amount'], 50000, reason: 'सुझाई योजना 1 साल');
      expect(find.byKey(const ValueKey('rzp_success')), findsOneWidget);
      expect(find.text('271220-GJGJ-5NQZ'), findsOneWidget);
      expect(find.textContaining('20-12-2027'), findsOneWidget);
      await _shot(t, 'success_hi360');
      await t.tap(find.byKey(const ValueKey('rzp_continue')));
      await _wait(t);
      expect(find.text('NEXT-PAGE'), findsOneWidget);
      await _end(t);
    });

    testWidgets('रद्द → साफ़ संदेश, UPI-बैकअप बना रहे', (t) async {
      await open(t, st: RzpCheckoutStatus.cancelled);
      await toPay(t);
      await t.tap(find.byKey(const ValueKey('rzp_pay')));
      await _wait(t);
      expect(find.byKey(const ValueKey('rzp_msg_cancelled')), findsOneWidget);
      expect(find.textContaining('भुगतान रद्द हुआ'), findsOneWidget);
      expect(find.byKey(const ValueKey('rzp_success')), findsNothing);
      await _shot(t, 'cancel_hi360');
      await t.scrollUntilVisible(find.byKey(const ValueKey('prl_upi')), 150, scrollable: find.byType(Scrollable).first);
      expect(find.byKey(const ValueKey('prl_upi')), findsOneWidget);
      await _end(t);
    });

    testWidgets('विफल → लाल संदेश; नेटवर्क → इंटरनेट संदेश', (t) async {
      await open(t, st: RzpCheckoutStatus.failure);
      await toPay(t);
      await t.tap(find.byKey(const ValueKey('rzp_pay')));
      await _wait(t);
      expect(find.byKey(const ValueKey('rzp_msg_failed')), findsOneWidget);
      await _end(t);
      await open(t, st: RzpCheckoutStatus.network);
      await toPay(t);
      await t.tap(find.byKey(const ValueKey('rzp_pay')));
      await _wait(t);
      expect(find.byKey(const ValueKey('rzp_msg_network')), findsOneWidget);
      await _end(t);
    });

    testWidgets('Live key या रिले चुप: "पैसा नहीं कटेगा" और TEST बैज नहीं', (t) async {
      for (final h in [false, null]) {
        _phone(t);
        final s = await seeded(t);
        Flavor.debugOverride = Flavor.direct;
        ProAccess.debugEnforce = true;
        ProAccess.debugPaid = false;
        final r = FakeRelay()..healthTest = h;
        final pay = RazorpayPay(prefs: s.store.prefs, appId: 'ABCDEFGH', http: r.call, checkout: FakeCheckout(RzpCheckoutStatus.success).call, redeem: (_) async => (ok: true, expired: false));
        await t.pumpWidget(app(s, PremiumScreen(key: ValueKey('$h'), rzp: pay)));
        await settle(t);
        await toPay(t);
        expect(find.byKey(const ValueKey('rzp_pay')), findsOneWidget);
        expect(find.byKey(const ValueKey('rzp_test_badge')), findsNothing);
        expect(find.byKey(const ValueKey('rzp_test_note')), findsNothing);
      }
      await _end(t);
    });

    testWidgets('Play flavor: Razorpay पट्टी/TEST/checkout कुछ नहीं', (t) async {
      _phone(t);
      final s = await seeded(t);
      Flavor.debugOverride = Flavor.oprep;
      ProAccess.debugEnforce = true;
      final r = FakeRelay(), c = FakeCheckout(RzpCheckoutStatus.success);
      final pay = RazorpayPay(prefs: s.store.prefs, appId: 'ABCDEFGH', http: r.call, checkout: c.call, redeem: (_) async => (ok: true, expired: false));
      await t.pumpWidget(app(s, PremiumScreen(rzp: pay)));
      await settle(t);
      await t.scrollUntilVisible(find.byKey(const ValueKey('prl_play_info')), 150, scrollable: find.byType(Scrollable).first);
      await settle(t);
      for (final k in ['rzp_pay', 'rzp_test_badge', 'rzp_or', 'rzp_test_note']) {
        expect(find.byKey(ValueKey(k)), findsNothing, reason: 'Play नीति: $k');
      }
      expect(find.textContaining('Razorpay'), findsNothing);
      expect(r.calls, isEmpty, reason: 'रिले/Drive तक कोई कॉल नहीं');
      expect(c.opened, isEmpty);
      await _shot(t, 'play_hi360');
      await _end(t);
    });
  });
}
