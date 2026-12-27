// PRO और डाउट एक ही भुगतान में (निदेशक, 27 दिसं 2026: "एक साथ दो चीज़ सेलेक्ट… एक ही बार पेमेंट")।
// नक़ली पे-रिले v6 का जवाब देती है; `combo: false` = पुरानी रिले। PNG: --update-goldens → test/goldens/pay/combo_*
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/pay_watch.dart';
import 'package:oprep/core/payment.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/core/pro_access.dart';
import 'package:oprep/core/trial.dart';
import 'package:oprep/screens/pay_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show seeded, app, settle;
import 'support/test_fonts.dart';

const _code = '280209-AAAA-AAAA';

/// पे-रिले v6: order में दोनों का जोड़, verify और status में दोनों चीज़ें, हर order एक ही बार
class Relay {
  bool combo = true, net = true, wait = false, history = true;
  int off = 0;
  RzpCheckoutStatus pays = RzpCheckoutStatus.success;

  /// checkout के बाद नेट गया (या ऐप बंद हुआ)
  bool dieAfterPay = false;
  final orders = <String, Map>{};
  final paid = <String>{};
  final sent = <Map>[], opened = <Map<String, dynamic>>[], redeemed = <String>[];

  Map _both(String oid) {
    final o = orders[oid]!, pack = '${o['pack'] ?? ''}';
    final n = kDoubtPacks.where((p) => p.id == (pack.isEmpty ? o['plan'] : pack)).firstOrNull?.doubts;
    return {'plan': o['plan'], if (pack.isNotEmpty) 'pack': pack, 'added': ?n, if (pack.isNotEmpty && wait) 'pack_wait': true};
  }

  Future<AitResp> http(String method, Uri u, Map<String, String> h, String? body, Duration _) async {
    final j = body == null ? const {} : jsonDecode(body) as Map;
    if (!net) return const AitResp(0, '');
    AitResp ok(Map m) => AitResp(200, jsonEncode({'ok': true, ...m}));
    if (u.toString() == kPayUrlFile) return ok({'base': 'https://pay.example.test/pay'});
    if (u.path.endsWith('/health')) return ok({'configured': true, 'test': false, 'ai_packs': true, 'history': history, 'extend': true, if (combo) 'combo': true});
    if (u.path.endsWith('/order')) {
      sent.add(j);
      final id = 'order_C${orders.length + 1}';
      orders[id] = j;
      return ok({'order_id': id, 'amount': (planRupees('${j['plan']}') + (combo ? planRupees('${j['pack'] ?? ''}') : 0) + off) * 100, 'key_id': 'rzp_live_X'});
    }
    if (u.path.endsWith('/verify')) return ok({..._both('${j['order_id']}'), if (!isDoubtPack('${orders[j['order_id']]!['plan']}')) ...{'code': _code, 'exp': '280209'}});
    if (u.path.endsWith('/status')) {
      final pro = orders.entries.any((e) => paid.contains(e.key) && !isDoubtPack('${e.value['plan']}'));
      return ok({
        'orders': {for (final id in orders.keys) id: paid.contains(id) ? {'state': 'paid', ..._both(id)} : {'state': 'none', 'plan': orders[id]!['plan']}},
        if (pro) ...{'code': _code, 'exp': '280209', 'plan': 'y1'},
      });
    }
    if (u.path.endsWith('/history')) {
      return ok({
        'items': [
          for (final id in paid)
            {
              'order_id': id, 'at': '2027-01-16T11:30:00+05:30', 'state': 'paid', 'payment_id': 'pay_$id', ..._both(id), //
              'amount': (planRupees('${orders[id]!['plan']}') + planRupees('${orders[id]!['pack'] ?? ''}')) * 100,
              if (!isDoubtPack('${orders[id]!['plan']}')) 'exp': '280209',
              if (orders[id]!['pack'] != null) 'pack_amount': planRupees('${orders[id]!['pack']}') * 100,
            },
        ],
      });
    }
    return const AitResp(404, '{}');
  }

  Future<RzpCheckoutResult> checkout(Map<String, dynamic> o) async {
    opened.add(o);
    if (pays == RzpCheckoutStatus.success || dieAfterPay) paid.add('${o['order_id']}');
    if (dieAfterPay) net = false;
    return RzpCheckoutResult(pays, paymentId: 'pay_${o['order_id']}', orderId: '${o['order_id']}', signature: 's');
  }

  RazorpayPay pay(SharedPreferences p) => RazorpayPay(prefs: p, appId: 'ABCDEFGH', http: http, checkout: checkout, viewKey: 'a1' * 32, have: () => null, redeem: (c) async {
        redeemed.add(c);
        return (ok: true, expired: false);
      });

  PayDesk desk(SharedPreferences p) => PayDesk(
        pay: pay(p),
        ait: AitApi(prefs: p, appId: 'ABCDEFGH', http: (m, u, h, b, d) async => AitResp(200, jsonEncode(u.toString() == aitBaseUrl ? {'base': 'https://ai.example.test/ait'} : {'ok': true, 'free_left': 3, 'paid_left': 0}))),
        launch: (_) async => true,
      );
}

class _Acc implements AccountClock {
  @override
  DateTime? get accountCreatedAt => DateTime.utc(2027, 1, 10, 6);
  @override
  Future<DateTime?> serverNow() async => DateTime.utc(2027, 1, 16, 6);
}

Finder _k(String k) => find.byKey(ValueKey(k));
final _y1 = proPlan('y1')!, _d = kDoubtPacks.first;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
    await loadEmojiFonts();
  });
  setUp(() => Flavor.debugOverride = Flavor.direct);
  tearDown(() {
    Flavor.debugOverride = null;
    ProAccess.debugEnforce = ProAccess.debugPaid = ProAccess.debugTrial = null;
    Trial.debugOn = null;
    Trial.debugWall = null;
    Trial.debugMono = null;
  });

  group('बहाव', () {
    late SharedPreferences prefs;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    test('एक order, दोनों का जोड़, दोनों चीज़ें; बाद में दोबारा कुछ नहीं', () async {
      final r = Relay(), p = r.pay(prefs);
      await p.probe();
      expect(p.comboUp, isTrue);
      final x = await p.buy(_y1, pack: _d);
      expect((x.outcome, x.plan, x.pack, x.added, x.exp, x.packWait), (RzpOutcome.ok, 'y1', _d.id, _d.doubts, '280209', false));
      expect(r.sent.single, containsPair('pack', _d.id));
      expect(r.sent.single.containsKey('amount'), isFalse, reason: 'ऐप रकम भेजता ही नहीं');
      expect(r.opened.single['amount'], (400 + _d.rupees) * 100);
      expect(r.redeemed, [_code]);
      expect(p.hasOpen, isFalse);
      expect(p.history.single, allOf(containsPair('exp', '280209'), containsPair('pack', _d.id), containsPair('added', _d.doubts)));
      expect(await p.recover(), isEmpty);
    });

    test('रिले का जोड़ स्क्रीन से अलग हो या वह पैक न जाने: checkout नहीं खुलता', () async {
      for (final r in [Relay()..off = 1, Relay()..combo = false]) {
        expect((await r.pay(prefs).buy(_y1, pack: _d)).outcome, RzpOutcome.relayDown);
        expect(r.opened, isEmpty);
      }
    });

    test('पैसा कटा और नेट गया: pending दोनों का, नेट लौटते ही दोनों, और दोबारा पैसा नहीं', () async {
      final r = Relay()..dieAfterPay = true, p = r.pay(prefs);
      expect((await p.buy(_y1, pack: _d)).outcome, RzpOutcome.pending);
      expect((p.pendingFor(pack: true), p.pendingFor(pack: false)), (true, true));
      // नेट बंद रहते कोई भी चीज़ फिर ख़रीदो: नया checkout नहीं
      expect((await p.buyPack(_d)).outcome, RzpOutcome.pending);
      expect((await p.buy(_y1)).outcome, RzpOutcome.pending);
      r.net = true;
      final x = await p.buy(_y1, pack: _d);
      expect((x.outcome, x.added, x.exp), (RzpOutcome.ok, _d.doubts, '280209'));
      expect(r.opened, hasLength(1));
    });

    test('checkout के बीच ऐप बंद: फिर खुलने पर PayWatch दोनों देता है, एक बार', () async {
      final r = Relay();
      // order सहेजा गया, भुगतान हुआ, पर ऐप को जवाब नहीं मिला
      r.orders['order_C1'] = {'plan': 'y1', 'pack': _d.id};
      r.paid.add('order_C1');
      await prefs.setString(RazorpayPay.kPending, jsonEncode([{'order_id': 'order_C1', 'plan': 'y1', 'pack': _d.id, 'at': DateTime.now().millisecondsSinceEpoch}]));
      final got = <RzpResult>[];
      final w = PayWatch(prefs, onPaid: got.add, pay: r.pay(prefs));
      await w.check();
      await w.check();
      w.dispose();
      expect([for (final x in got) (x.plan, x.pack, x.added, x.exp)], [('y1', _d.id, _d.doubts, '280209')]);
    });

    test('रद्द दिखा पर पैसा कट चुका था: दोनों मिलते हैं; सच में रद्द हो तो कुछ नहीं', () async {
      final r = Relay()..pays = RzpCheckoutStatus.cancelled, p = r.pay(prefs);
      expect((await p.buy(_y1, pack: _d)).outcome, RzpOutcome.cancelled);
      expect(p.hasOpen, isFalse);
      final q = Relay()..pays = RzpCheckoutStatus.cancelled;
      final z = RazorpayPay(prefs: prefs, appId: 'ABCDEFGH', http: q.http, viewKey: 'a', have: () => null, redeem: (_) async => (ok: true, expired: false), checkout: (o) async {
        q.paid.add('${o['order_id']}');
        return const RzpCheckoutResult(RzpCheckoutStatus.cancelled);
      });
      final x = await z.buy(_y1, pack: _d);
      expect((x.outcome, x.both, x.added), (RzpOutcome.ok, true, _d.doubts));
    });

    test('AI-रिले उस पल बंद: PRO चालू, डाउट बाकी बताए जाते हैं', () async {
      final r = Relay()..wait = true;
      final x = await r.pay(prefs).buy(_y1, pack: _d);
      expect((x.outcome, x.packWait), (RzpOutcome.ok, true));
    });

    test('पुराना भुगतान-रिकॉर्ड (बिना pack) पहले जैसा', () async {
      final r = Relay(), p = r.pay(prefs);
      expect((await p.buyPack(_d)).both, isFalse);
      expect((await p.buy(_y1)).added, 0);
      expect(r.sent.any((x) => x.containsKey('pack')), isFalse);
    });
  });

  group('पन्ना', () {
    Future<void> wait(WidgetTester t) async {
      for (var i = 0; i < 8; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await settle(t);
      }
    }

    Future<PayDesk> open(WidgetTester t, Relay r, {String lang = 'hi', double w = 360, double h = 800, double scale = 1, bool packsFirst = false, void Function(int)? onPack}) async {
      t.view.physicalSize = Size(w * 3, h * 3);
      t.view.devicePixelRatio = 3;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final st = await seeded(t, lang: lang);
      await t.runAsync(() => Premium.instance.init(st.store.prefs, deviceIdForTest: 'device-123'));
      ProAccess.debugEnforce = true;
      ProAccess.debugPaid = false;
      Trial.debugOn = true;
      Trial.debugWall = () => DateTime.utc(2027, 1, 16, 6);
      Trial.debugMono = () => Duration.zero;
      Trial.instance.init(st.store.prefs);
      await t.runAsync(() => Trial.instance.sync(_Acc(), force: true));
      final d = r.desk(st.store.prefs);
      await t.pumpWidget(app(st, PayScreen(desk: d, packsFirst: packsFirst, onPack: onPack)));
      await wait(t);
      return d;
    }

    Future<void> tap(WidgetTester t, String k) async {
      final list = find.byType(ListView);
      if (_k(k).evaluate().isEmpty) {
        await t.drag(list, const Offset(0, 3000));
        await settle(t);
        await t.dragUntilVisible(_k(k), list, const Offset(0, -80));
      }
      await t.ensureVisible(_k(k));
      await settle(t);
      await t.tap(_k(k));
      await wait(t);
    }

    String bar(WidgetTester t) => t.widget<Text>(_k('pay_pick')).textSpan!.toPlainText();
    bool btn(String s) => find.descendant(of: _k('rzp_pay'), matching: find.textContaining(s)).evaluate().isNotEmpty;

    for (final (lang, w, h, scale) in [('hi', 360.0, 800.0, 1.0), ('en', 360.0, 800.0, 1.0), ('hi', 320.0, 640.0, 1.3), ('en', 320.0, 640.0, 1.3)]) {
      final tag = '${lang}_${w.toInt()}';
      testWidgets('दोनों चुनो, हटाओ, भुगतान, सफल-पन्ना, सूची, रसीद $tag', (t) async {
        Future<void> shot(String n) async {
          await settle(t);
          expect(t.takeException(), isNull, reason: n);
          await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/pay/combo_${n}_$tag.png'));
        }

        final r = Relay();
        await open(t, r, lang: lang, w: w, h: h, scale: scale);
        await tap(t, 'prl_plan_m1');
        expect(btn('₹50'), isTrue);
        await tap(t, 'ait_pack_10');
        expect(btn('₹60'), isTrue);
        expect(bar(t), allOf(contains('₹50 + '), contains('${_d.doubts}'), endsWith('₹10 = ₹60')));
        await shot('1_both');
        // दोबारा छूने पर हटता है, दूसरा बना रहता है
        await tap(t, 'ait_pack_10');
        expect(btn('₹50'), isTrue);
        await tap(t, 'ait_pack_20');
        await tap(t, 'prl_plan_m1');
        expect(btn('₹20'), isTrue);
        await tap(t, 'ait_pack_20');
        expect(btn('₹'), isFalse);
        await tap(t, 'prl_plan_y1');
        await tap(t, 'ait_pack_10');
        await tap(t, 'rzp_pay');
        expect(r.opened.single['amount'], 41000);
        expect(_k('rzp_success'), findsOneWidget);
        expect(_k('pay_ok_ai'), findsOneWidget);
        await shot('2_success');
        await tap(t, 'pay_receipt_order_C1');
        await shot('3_receipt');
        expect(find.descendant(of: _k('pay_receipt'), matching: find.textContaining('₹400')), findsOneWidget);
        expect(find.descendant(of: _k('pay_receipt'), matching: find.textContaining('₹10')), findsOneWidget);
        expect(find.descendant(of: _k('pay_receipt'), matching: find.text('₹410')), findsOneWidget);
      });
    }

    testWidgets('पुरानी रिले: एक बार में एक ही, साथ वाली पंक्ति नहीं', (t) async {
      final r = Relay()..combo = false;
      await open(t, r);
      expect(_k('pay_both'), findsNothing);
      await tap(t, 'prl_plan_m1');
      await tap(t, 'ait_pack_10');
      expect(btn('₹10'), isTrue);
      await tap(t, 'prl_plan_m6');
      expect(btn('₹250'), isTrue);
      await tap(t, 'rzp_pay');
      expect(r.sent.single.containsKey('pack'), isFalse);
      expect(_k('pay_ok_ai'), findsNothing);
    });

    testWidgets('डाउट बाकी हों तो सफल-पन्ना यही कहता है', (t) async {
      final r = Relay()..wait = true;
      await open(t, r);
      await tap(t, 'prl_plan_m1');
      await tap(t, 'ait_pack_10');
      await tap(t, 'rzp_pay');
      expect(t.widget<Text>(_k('pay_ok_ai')).data, contains('अपने-आप जुड़ जाएँगे'));
    });

    testWidgets('AI टीचर से: केवल डाउट पर तुरंत लौटना, साथ वाले पर पहले सफल-पन्ना', (t) async {
      final got = <int>[];
      await open(t, Relay(), packsFirst: true, onPack: got.add);
      expect(t.getTopLeft(_k('pay_box_ai')).dy, lessThan(t.getTopLeft(_k('pay_box_pro')).dy));
      await tap(t, 'ait_pack_10');
      await tap(t, 'prl_plan_m1');
      await tap(t, 'rzp_pay');
      expect((got.length, _k('rzp_success').evaluate().length), (0, 1));
      await tap(t, 'rzp_continue');
      expect(got, [_d.doubts]);
    });
  });
}
