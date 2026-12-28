// Razorpay checkout (निदेशक 20 दिसं): Direct में "Razorpay से भुगतान (TEST)" → पे-रिले से order → checkout → /verify →
// कोड अपने-आप Premium.unlock वाले रास्ते से → सफल-पन्ना; रद्द/विफल/नेटवर्क पर साफ़ संदेश। पन्ने का रूप pay_screen_test में।
// Play/constable पर Razorpay का बटन/कॉल बिल्कुल नहीं।
// पुराने कोड पर fail: RazorpayProvider.available हमेशा false था, RazorpayPay/rzp_pay बटन नहीं थे।
// PNG: flutter test --update-goldens test/rzp_checkout_test.dart → test/goldens/rzp/
import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart' show AitApi, AitResp;
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/pay_watch.dart';
import 'package:oprep/core/payment.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/screens/ai_teacher_recharge.dart';
import 'package:oprep/widgets/premium_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show seeded, app, settle;
import 'support/pro_sign.dart';
import 'support/test_fonts.dart';

/// नक़ली पे-रिले: Drive की pay_url.json + /order + /verify
const kLease = 'R.ABCDEFGH.271220.270103.sig';

class FakeRelay {
  FakeRelay({this.base = 'https://pay.example.test/pay'});
  String base;
  int orderStatus = 200;
  List<int> verifyStatuses = [200];
  bool repeat = false;
  String key = 'rzp_test_UEHc5uh0elMbaL';

  /// /health का जवाब; null = रिले चुप
  bool? healthTest = true;

  /// /status का जवाब; null = पुरानी रिले (404)
  Map<String, Object?>? status;
  bool packs = true;

  /// रिले खाते वाली (v7) है?
  bool acct = true;

  /// /me, /code का जवाब और /verify में खाते की गड़बड़ी
  AitResp me = const AitResp(200, '{"ok":true}'), redeem = const AitResp(200, '{"ok":false,"reason":"bad"}');
  String? loginErr;

  /// रिले अभी पुराना दाम (1 साल ₹500) दे रही है
  bool oldPrice = false;
  final calls = <(String, String, Map?)>[];

  Future<AitResp> call(String method, Uri uri, Map<String, String> headers, String? body, Duration timeout) async {
    final j = body == null ? null : jsonDecode(body) as Map;
    calls.add((method, uri.toString(), j));
    if (uri.toString() == kPayUrlFile) return AitResp(200, jsonEncode({'base': base}));
    if (uri.path.endsWith('/health')) return healthTest == null ? const AitResp(0, '') : AitResp(200, jsonEncode({'ok': true, 'configured': true, 'acct': acct, 'test': healthTest, 'ai_packs': packs}));
    if (uri.path.endsWith('/order')) {
      if (orderStatus != 200) return AitResp(orderStatus, orderStatus == 0 ? '' : '{"ok":false,"error":"x"}');
      final amt = {'m1': 5000, 'm6': 25000, 'y1': 40000, 'life': 100000, 'd10': 1000, 'd20': 2000, 'd100': 10000}[j!['plan']];
      if (j['plan'] == 'y1' && oldPrice) return AitResp(200, jsonEncode({'ok': true, 'order_id': 'order_F1', 'amount': 50000, 'currency': 'INR', 'key_id': key}));
      return AitResp(200, jsonEncode({'ok': true, 'order_id': 'order_F1', 'amount': amt, 'currency': 'INR', 'key_id': key, 'test': key.startsWith('rzp_test_')}));
    }
    if (uri.path.endsWith('/me')) return me;
    if (uri.path.endsWith('/code')) return redeem;
    if (uri.path.endsWith('/verify')) {
      if (loginErr != null) return AitResp(200, jsonEncode({'ok': true, 'exp': '271220', 'plan': j!['plan'], 'login': loginErr}));
      final st = verifyStatuses.length > 1 ? verifyStatuses.removeAt(0) : verifyStatuses.first;
      if (st == 0) return const AitResp(0, '');
      if (st != 200) return AitResp(st, '{"ok":false,"error":"signature"}');
      final pack = {'d10': 20, 'd20': 40, 'd100': 220}[j!['plan']];
      if (pack != null) return AitResp(200, jsonEncode({'ok': true, 'added': pack, 'plan': j['plan']}));
      return AitResp(200, jsonEncode({'ok': true, 'lease': kLease, 'exp': '271220', 'plan': j['plan'] ?? 'y1', if (repeat) 'repeat': true}));
    }
    if (uri.path.endsWith('/status') && status != null) return AitResp(200, jsonEncode({'ok': true, ...status!}));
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
    test('Direct = केवल Razorpay (UPI + कोड हटा); Play/constable पर कुछ नहीं; Test key', () {
      expect(kRazorpayKeyId, 'rzp_test_UEHc5uh0elMbaL');
      for (final f in [Flavor.oprep, Flavor.constable]) {
        Flavor.debugOverride = f;
        expect(const RazorpayProvider().available, isFalse, reason: f);
        expect(PaymentProviders.available, isEmpty, reason: f);
      }
      Flavor.debugOverride = Flavor.direct;
      expect(PaymentProviders.available.map((p) => p.id), ['razorpay']);
    });

    test('तारीख़ का पाठ', () {
      expect(proExpText('271220'), '20-12-2027');
      expect(proExpText('991231'), 'लाइफ़टाइम');
    });
  });

  group('RazorpayPay बहाव (नक़ली रिले + checkout)', () {
    late SharedPreferences prefs;
    late List<String> redeemed;
    String? token = 'tok';
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      redeemed = [];
      token = 'tok';
    });
    RazorpayPay mk(FakeRelay r, FakeCheckout c, {bool redeemOk = true}) => RazorpayPay(
        prefs: prefs,
        appId: 'ABCD-EFGH',
        http: r.call,
        checkout: c.call,
        token: () async => token,
        apply: (lease) async {
          redeemed.add(lease);
          return redeemOk;
        });

    test('रिले का दाम स्क्रीन से अलग हो तो checkout नहीं खुलता, कोई भुगतान अटका नहीं दिखता', () async {
      final r = FakeRelay()..oldPrice = true, c = FakeCheckout(RzpCheckoutStatus.success);
      final res = await mk(r, c).buy(kProPlans[2]);
      expect(res.outcome, RzpOutcome.relayDown);
      expect(c.opened, isEmpty);
      expect(prefs.getString(RazorpayPay.kPending), isNull);
    });

    test('सफल: order → checkout (बिना निजी डेटा) → verify → कोड लगा', () async {
      final r = FakeRelay(), c = FakeCheckout(RzpCheckoutStatus.success);
      final res = await mk(r, c).buy(kProPlans[2]);
      expect(res.outcome, RzpOutcome.ok);
      expect(res.exp, '271220');
      expect(redeemed, [kLease], reason: 'Premium.apply वाले रास्ते से');
      final o = c.opened.single;
      expect(o['order_id'], 'order_F1');
      expect(o['amount'], 40000, reason: 'रकम रिले की');
      expect(o['key'], 'rzp_test_UEHc5uh0elMbaL');
      expect(o.containsKey('prefill'), isFalse, reason: 'नाम/फ़ोन/ईमेल नहीं');
      expect(o['notes'], {'app_id': 'ABCDEFGH', 'plan': 'y1'});
      final order = r.calls.firstWhere((x) => x.$2.endsWith('/order')).$3!;
      expect(order, {'plan': 'y1', 'app_id': 'ABCDEFGH', 'id_token': 'tok'}, reason: 'ऐप रकम नहीं भेजता');
      final v = r.calls.firstWhere((x) => x.$2.endsWith('/verify')).$3!;
      expect(v, {'order_id': 'order_F1', 'payment_id': 'pay_F1', 'signature': 'sig', 'plan': 'y1', 'app_id': 'ABCDEFGH', 'id_token': 'tok'});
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
      final b = await p.buy(kProPlans[2]);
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
      // पैसा दिया बताया गया पर रिले ने नहीं माना: भुगतान-ID फ़ोन में रहे, नई ख़रीद न रुके
      expect(prefs.getString(RazorpayPay.kPending), contains('pay_F1'));
      expect(mk(FakeRelay(), FakeCheckout(RzpCheckoutStatus.success)).hasPending, isFalse);
    });

    test('भुगतान के बीच ऐप बंद: order पहले से फ़ोन में; अगली बार रिले से पूछकर PRO, checkout दोबारा नहीं', () async {
      final r = FakeRelay();
      // checkout कभी लौटा ही नहीं (ऐप मारा गया)
      final dead = RazorpayPay(prefs: prefs, appId: 'ABCDEFGH', http: r.call, checkout: (_) => Completer<RzpCheckoutResult>().future, apply: (_) async => true, token: () async => 'tok');
      unawaited(dead.buy(kProPlans[0]));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      RazorpayPay.busy = false;
      expect(jsonDecode(prefs.getString(RazorpayPay.kPending)!), [containsPair('order_id', 'order_F1')]);
      final c = FakeCheckout(RzpCheckoutStatus.success);
      final p = mk(r, c);
      expect(p.hasOpen, isTrue);
      r.status = {'orders': {'order_F1': {'state': 'wait', 'plan': 'm1'}}};
      expect(await p.recover(), isEmpty);
      expect(p.hasOpen, isTrue, reason: 'Razorpay चुप: order न भूले');
      r.status = {'orders': {'order_F1': {'state': 'paid', 'plan': 'm1'}}, 'lease': kLease, 'exp': '271220', 'plan': 'm1'};
      final got = await p.recover();
      expect(got.single.outcome, RzpOutcome.ok);
      expect(redeemed, [kLease]);
      expect(p.hasOpen, isFalse);
      expect(c.opened, isEmpty);
    });

    test('रद्द दिखा पर पैसा कट चुका था (UPI): उसी समय पक्का होकर PRO', () async {
      final r = FakeRelay()..status = {'orders': {'order_F1': {'state': 'paid', 'plan': 'm1'}}, 'lease': kLease, 'exp': '271220', 'plan': 'm1'};
      expect((await mk(r, FakeCheckout(RzpCheckoutStatus.cancelled)).buy(kProPlans[0])).outcome, RzpOutcome.ok);
      expect(redeemed, hasLength(1));
      // सचमुच रद्द: order साफ़, अगली बार बेवजह पूछताछ नहीं
      final r2 = FakeRelay()..status = {'orders': {'order_F1': {'state': 'none', 'plan': 'm1'}}};
      final p2 = mk(r2, FakeCheckout(RzpCheckoutStatus.cancelled));
      expect((await p2.buy(kProPlans[0])).outcome, RzpOutcome.cancelled);
      expect(p2.hasOpen, isFalse);
    });

    test('0.5.7 में अटका भुगतान (पुराना रूप) नए ऐप में भी पूरा होता है', () async {
      await prefs.setString(RazorpayPay.kPending, jsonEncode({'order_id': 'order_OLD', 'payment_id': 'pay_OLD', 'signature': 's', 'plan': 'm1'}));
      final p = mk(FakeRelay(), FakeCheckout(RzpCheckoutStatus.success));
      expect(p.pendingPaymentId, 'pay_OLD');
      expect((await p.recover()).single.outcome, RzpOutcome.ok);
      expect(p.hasPending, isFalse);
    });

    test('ऐप दोबारा डाला: फ़ोन में कुछ नहीं, रिले से चालू PRO लौटा; डाउट-पैक PRO को नहीं छूता; दोनों का इतिहास', () async {
      final r = FakeRelay()..status = {'orders': {}, 'lease': kLease, 'exp': '271220', 'plan': 'y1'};
      final p = mk(r, FakeCheckout(RzpCheckoutStatus.success));
      expect(await p.recover(), isEmpty, reason: 'बिना वजह कोई कॉल नहीं');
      expect(r.calls, isEmpty);
      expect((await p.recover(always: true)).single.outcome, RzpOutcome.ok);
      expect(redeemed, hasLength(1));
      final x = await p.buyPack(kDoubtPacks[2]);
      expect((x.outcome, x.added), (RzpOutcome.ok, 220));
      expect(redeemed, hasLength(1));
      expect(r.calls.lastWhere((c) => c.$2.endsWith('/order')).$3, {'plan': 'd100', 'app_id': 'ABCDEFGH', 'id_token': 'tok'});
      expect(p.history.single, allOf(containsPair('payment_id', 'pay_F1'), containsPair('added', 220)));
    });

    test('PayWatch: अटका पैसा अपने-आप; PRO चालू हो तो दोबारा सूचना नहीं; Play पर कोई कॉल नहीं', () async {
      Flavor.debugOverride = Flavor.direct;
      ProAccess.debugEnforce = true;
      ProAccess.debugPaid = false;
      await prefs.setString(RazorpayPay.kPending, jsonEncode([{'order_id': 'order_F1', 'plan': 'd20', 'at': DateTime.now().millisecondsSinceEpoch}]));
      final r = FakeRelay()..status = {'orders': {'order_F1': {'state': 'paid', 'plan': 'd20', 'added': 50}}};
      final told = <RzpResult>[];
      final w = PayWatch(prefs, onPaid: told.add, pay: mk(r, FakeCheckout(RzpCheckoutStatus.success)));
      await w.check();
      expect(told.single.added, 50);
      final n = r.calls.length;
      await w.check();
      expect(r.calls.length, n, reason: 'एक बार हो गया तो हर बार खुलने पर नहीं पूछता');
      Flavor.debugOverride = Flavor.oprep;
      SharedPreferences.setMockInitialValues({});
      final r2 = FakeRelay();
      await PayWatch(await SharedPreferences.getInstance(), onPaid: told.add, pay: mk(r2, FakeCheckout(RzpCheckoutStatus.success))).check();
      expect(r2.calls, isEmpty);
    });

    test('खाता: token के बिना पैसा नहीं कटता; दूसरे फ़ोन पर खुला या बहुत बार बदला = checkout नहीं खुलता', () async {
      final r = FakeRelay(), c = FakeCheckout(RzpCheckoutStatus.success);
      token = null;
      expect((await mk(r, c).buy(kProPlans[0])).outcome, RzpOutcome.network);
      expect(r.count('/order'), 0);
      token = 'tok';
      for (final (e, want) in [('other_phone', RzpOutcome.otherPhone), ('too_many', RzpOutcome.tooMany)]) {
        final p = RazorpayPay(prefs: prefs, appId: 'ABCDEFGH', checkout: c.call, token: () async => 'tok', apply: (_) async => true,
            http: (m, u, h, b, d) async => u.path.endsWith('/order') ? AitResp(409, '{"ok":false,"error":"$e"}') : r.call(m, u, h, b, d));
        expect((await p.buy(kProPlans[0])).outcome, want);
      }
      expect(c.opened, isEmpty);
      expect(prefs.getString(RazorpayPay.kPending), isNull);
    });

    test('पैसा कटा पर उसी पल खाते की पहचान नहीं हुई: अटका दिखे, अगली जाँच में PRO; दोबारा पैसा नहीं', () async {
      final r = FakeRelay()..loginErr = 'login', c = FakeCheckout(RzpCheckoutStatus.success), p = mk(r, c);
      expect((await p.buy(kProPlans[2])).outcome, RzpOutcome.pending);
      expect(p.pendingFor(pack: false), isTrue);
      r.loginErr = null;
      expect((await p.buy(kProPlans[2])).outcome, RzpOutcome.ok);
      expect(redeemed, [kLease]);
      expect(c.opened, hasLength(1));
    });

    test('पुरानी रिले (खाता नहीं जानती) से ख़रीद शुरू नहीं होती', () async {
      final p = mk(FakeRelay()..acct = false, FakeCheckout(RzpCheckoutStatus.success));
      await p.probe();
      expect(p.up, isFalse);
    });

    test('me और अकादमी का कोड: हर जवाब का मतलब', () async {
      final r = FakeRelay(), p = mk(r, FakeCheckout(RzpCheckoutStatus.success));
      expect(await p.me(), ProSeat.free);
      expect(r.calls.last.$3, {'app_id': 'ABCDEFGH', 'id_token': 'tok'});
      for (final (st, body, want) in [
        (200, '{"ok":true,"lease":"$kLease"}', ProSeat.pro),
        (409, '{"ok":false,"error":"other_phone"}', ProSeat.other),
        (409, '{"ok":false,"error":"too_many"}', ProSeat.tooMany),
        (401, '{"ok":false,"error":"login"}', ProSeat.unknown),
        (404, '', ProSeat.unknown),
        (500, '{}', ProSeat.unknown),
        (0, '', ProSeat.unknown),
      ]) {
        r.me = AitResp(st, body);
        expect(await p.me(), want, reason: '$st $body');
      }
      for (final (st, body, want) in [
        (200, '{"ok":true,"lease":"$kLease"}', null),
        (200, '{"ok":false,"reason":"used"}', 'used'),
        (200, '{"ok":false,"reason":"expired"}', 'expired'),
        (409, '{"ok":false,"error":"other_phone"}', 'other'),
        (0, '', 'net'),
      ]) {
        r.redeem = AitResp(st, body);
        expect(await p.redeemCode('PA-261227-1-ABCD-EFGH', freeUntil: '270125'), want, reason: body);
      }
      expect(r.calls.last.$3, {'app_id': 'ABCDEFGH', 'id_token': 'tok', 'code': 'PA-261227-1-ABCD-EFGH', 'free_until': '270125'});
      token = null;
      expect(await p.me(), ProSeat.unknown);
      expect(await p.redeemCode('PA-261227-1-ABCD-EFGH'), 'net');
    });

    test('PayWatch.seat: PRO नहीं रहा तो पर्ची हटे; नेट नहीं तो पर्ची रहे; बार-बार नहीं पूछता; Play पर कभी नहीं', () async {
      Flavor.debugOverride = Flavor.direct;
      Premium.debugKeys = [testPub()];
      final pro = Premium.instance;
      await pro.init(prefs, deviceIdForTest: 'device-123');
      pro.setAccount('u_1');
      addTearDown(() {
        pro.setAccount(null);
        Premium.debugKeys = null;
      });
      expect(await pro.apply(testLease(pro.appId, 'u_1', '991231', '991231')), isTrue);
      final r = FakeRelay()..me = const AitResp(0, ''), seen = <ProSeat>[];
      final w = PayWatch(prefs, onPaid: (_) {}, onSeat: seen.add, pay: mk(r, FakeCheckout(RzpCheckoutStatus.success)));
      await w.seat();
      expect(pro.active(), isTrue, reason: 'नेट नहीं');
      r.me = const AitResp(200, '{"ok":true}');
      await w.seat();
      expect(seen, [ProSeat.unknown], reason: '2 मिनट से पहले दोबारा नहीं');
      await w.seat(now: true);
      expect(pro.active(), isFalse);
      r.me = const AitResp(409, '{"error":"other_phone"}');
      await w.seat(now: true);
      expect(seen, [ProSeat.unknown, ProSeat.free, ProSeat.other]);
      Flavor.debugOverride = Flavor.oprep;
      final n = r.calls.length;
      await w.seat(now: true);
      expect(r.calls.length, n);
    });

    test('पर्ची मिली पर फ़ोन पर नहीं लगी → codeRejected, भुगतान-ID दिखे', () async {
      final res = await mk(FakeRelay(), FakeCheckout(RzpCheckoutStatus.success), redeemOk: false).buy(kProPlans[0]);
      expect(res.outcome, RzpOutcome.codeRejected);
      expect(res.paymentId, 'pay_F1');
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
      final pay = RazorpayPay(prefs: s.store.prefs, appId: Premium.instance.appId, http: r.call, checkout: c.call, apply: (_) async => true, token: () async => 'tok');
      await t.pumpWidget(app(s, PremiumScreen(what: (l) => l == 'en' ? 'Revolt of 1857' : '1857 का विद्रोह', rzp: pay, then: then)));
      await settle(t);
      return (r, c);
    }

    /// पहले से कुछ चुना नहीं होता: छात्र प्लान चुनता है, तब भुगतान
    Future<void> toPay(WidgetTester t, [String plan = 'prl_plan_y1']) async {
      await _wait(t);
      await t.ensureVisible(find.byKey(ValueKey(plan)));
      await settle(t);
      await t.tap(find.byKey(ValueKey(plan)));
      await settle(t);
    }

    for (final (lang, w, h, tag) in [('hi', 360.0, 800.0, 'hi360'), ('hi', 320.0, 640.0, 'hi320'), ('en', 360.0, 800.0, 'en360')]) {
      testWidgets('Direct: Razorpay पट्टी (TEST), UPI/WhatsApp/कोड/ऐप-ID कहीं नहीं $tag', (t) async {
        await open(t, lang: lang, w: w, h: h);
        await toPay(t);
        expect(find.byKey(const ValueKey('rzp_test_badge')), findsOneWidget);
        expect(find.byKey(const ValueKey('rzp_test_note')), findsOneWidget);
        final box = t.getSize(find.byKey(const ValueKey('rzp_pay')));
        expect(box.height, inInclusiveRange(44, 48), reason: '44dp पट्टी (+3D होंठ)');
        await _shot(t, 'pay_$tag');
        await t.tap(find.byKey(const ValueKey('pay_tab_1')));
        await _wait(t);
        expect(find.byKey(const ValueKey('rzp_check')), findsOneWidget);
        for (final k in ['rzp_or', 'prl_upi', 'prl_wa', 'prl_appid', 'premium_code', 'premium_unlock', 'rzp_wa']) {
          expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
        }
        expect(find.textContaining('WhatsApp'), findsNothing);
        expect(t.takeException(), isNull);
        await _end(t);
      });
    }

    testWidgets('सफल → PRO अपने-आप, सफल-पन्ना (तारीख़; कोड नहीं) → आगे बढ़ें', (t) async {
      final (r, c) = await open(t, then: const Scaffold(body: Text('NEXT-PAGE')));
      await toPay(t);
      await t.tap(find.byKey(const ValueKey('rzp_pay')));
      await _wait(t);
      expect(c.opened, hasLength(1));
      expect(c.opened.single['amount'], 40000, reason: 'चुनी योजना 1 साल');
      expect(find.byKey(const ValueKey('rzp_success')), findsOneWidget);
      expect(find.textContaining('GJGJ'), findsNothing);
      expect(t.widget<Text>(find.byKey(const ValueKey('pay_ok_s'))).data, contains('20-12-2027'));
      await _shot(t, 'success_hi360');
      await t.tap(find.byKey(const ValueKey('rzp_continue')));
      await _wait(t);
      expect(find.text('NEXT-PAGE'), findsOneWidget);
      await _end(t);
    });

    testWidgets('रद्द → साफ़ संदेश', (t) async {
      await open(t, st: RzpCheckoutStatus.cancelled);
      await toPay(t);
      await t.tap(find.byKey(const ValueKey('rzp_pay')));
      await _wait(t);
      expect(find.byKey(const ValueKey('rzp_msg_cancelled')), findsOneWidget);
      expect(find.textContaining('भुगतान रद्द हुआ'), findsOneWidget);
      expect(find.byKey(const ValueKey('rzp_success')), findsNothing);
      await _shot(t, 'cancel_hi360');
      await _end(t);
    });

    testWidgets('रिले बंद: साफ़ वाक्य, दबाने पर भी checkout नहीं खुलता; लौटते ही चलता है', (t) async {
      _phone(t);
      final s = await seeded(t);
      Flavor.debugOverride = Flavor.direct;
      ProAccess.debugEnforce = true;
      ProAccess.debugPaid = false;
      final r = FakeRelay()..healthTest = null, c = FakeCheckout(RzpCheckoutStatus.success);
      final pay = RazorpayPay(prefs: s.store.prefs, appId: 'ABCDEFGH', http: r.call, checkout: c.call, apply: (_) async => true, token: () async => 'tok');
      await t.pumpWidget(app(s, PremiumScreen(rzp: pay)));
      await _wait(t);
      await toPay(t);
      expect(find.byKey(const ValueKey('rzp_msg_relayDown')), findsOneWidget);
      expect(find.textContaining('थोड़ी देर बाद'), findsOneWidget);
      await _shot(t, 'down_hi360');
      await t.tap(find.byKey(const ValueKey('rzp_pay')));
      await _wait(t);
      expect(c.opened, isEmpty);
      expect(r.count('/order'), 0);
      r.healthTest = true;
      await t.tap(find.byKey(const ValueKey('rzp_pay')));
      await _wait(t);
      expect(find.byKey(const ValueKey('rzp_success')), findsOneWidget);
      await _end(t);
    });

    testWidgets('AI रिचार्ज: ₹10, ₹20, ₹100 तीनों चुने जाते हैं, रकम वही जाती है, डाउट गिनती लौटती है', (t) async {
      for (final (lang, w) in [('hi', 360.0), ('en', 320.0)]) {
        for (final (rs, paise, n) in [(10, 1000, 20), (20, 2000, 40), (100, 10000, 220)]) {
          _phone(t, w: w, h: 640);
          final s = await seeded(t, lang: lang);
          Flavor.debugOverride = Flavor.direct;
          final r = FakeRelay(), c = FakeCheckout(RzpCheckoutStatus.success);
          final pay = RazorpayPay(prefs: s.store.prefs, appId: 'ABCDEFGH', http: r.call, checkout: c.call, apply: (_) async => true, token: () async => 'tok');
          int? got;
          await t.pumpWidget(app(s, Builder(builder: (x) => Center(child: TextButton(onPressed: () async => got = await Navigator.push<int>(x, MaterialPageRoute(builder: (_) => AitRechargeScreen(api: AitApi(prefs: s.store.prefs, appId: 'ABCDEFGH'), appId: 'ABCDEFGH', rzp: pay))), child: const Text('GO'))))));
          await settle(t);
          await t.tap(find.text('GO'));
          await _wait(t);
          await t.tap(find.byKey(ValueKey('ait_pack_$rs')));
          await settle(t);
          expect(find.textContaining(RegExp('₹$rs(?!\\d)')), findsNWidgets(2), reason: 'कार्ड + भुगतान-बटन');
          for (final k in ['ait_wa', 'ait_code', 'ait_redeem', 'ait_upi', 'ait_appid']) {
            expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
          }
          expect(t.takeException(), isNull);
          if (rs == 100) await _shot(t, 'recharge_$lang${w.toInt()}');
          await t.tap(find.byKey(const ValueKey('rzp_pay')));
          await _wait(t);
          expect(c.opened.single['amount'], paise);
          expect(got, n);
          await _end(t);
        }
      }
    });

    testWidgets('AI रिचार्ज: पुरानी रिले पैक नहीं जानती → भुगतान शुरू नहीं; पैसा कट चुका, पुष्टि बाकी → दोबारा न देने को कहे', (t) async {
      _phone(t);
      final s = await seeded(t);
      Flavor.debugOverride = Flavor.direct;
      final r = FakeRelay()..packs = false, c = FakeCheckout(RzpCheckoutStatus.success);
      final pay = RazorpayPay(prefs: s.store.prefs, appId: 'ABCDEFGH', http: r.call, checkout: c.call, apply: (_) async => true, token: () async => 'tok');
      await t.pumpWidget(app(s, AitRechargeScreen(api: AitApi(prefs: s.store.prefs, appId: 'ABCDEFGH'), appId: 'ABCDEFGH', rzp: pay)));
      await toPay(t, 'ait_pack_20');
      await t.tap(find.byKey(const ValueKey('rzp_pay')));
      await _wait(t);
      expect(find.byKey(const ValueKey('rzp_msg_relayDown')), findsOneWidget);
      expect(c.opened, isEmpty);
      r
        ..packs = true
        ..verifyStatuses = [502];
      await t.tap(find.byKey(const ValueKey('rzp_pay')));
      await _wait(t);
      expect(find.byKey(const ValueKey('rzp_msg_pending')), findsOneWidget);
      expect(find.textContaining('दोबारा पैसा न दें'), findsOneWidget);
      await _shot(t, 'recharge_pending_hi360');
      await t.tap(find.byKey(const ValueKey('rzp_pay')));
      await _wait(t);
      expect(c.opened, hasLength(1), reason: 'दूसरी बार केवल जाँच');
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
        final pay = RazorpayPay(prefs: s.store.prefs, appId: 'ABCDEFGH', http: r.call, checkout: FakeCheckout(RzpCheckoutStatus.success).call, apply: (_) async => true, token: () async => 'tok');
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
      final pay = RazorpayPay(prefs: s.store.prefs, appId: 'ABCDEFGH', http: r.call, checkout: c.call, apply: (_) async => true, token: () async => 'tok');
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
