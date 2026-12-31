// Play Store वाले ऐप का भुगतान (निदेशक, 28 दिसं 2026): Google Play Billing, PRO के ताले, फ़्री महीना, डाउट-पैक।
// Google का पुल और पे-रिले (v8) दोनों नक़ली। PNG: flutter test --update-goldens test/play_pay_test.dart → test/goldens/play/
import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/pay_watch.dart';
import 'package:oprep/core/payment.dart';
import 'package:oprep/core/play_pay.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/core/pro_access.dart';
import 'package:oprep/core/trial.dart';
import 'package:oprep/screens/pay_receipt.dart';
import 'package:oprep/screens/pay_screen.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/old_code_row.dart';
import 'package:oprep/widgets/state_pick.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show seeded, app, settle;
import 'support/test_fonts.dart';

/// नक़ली Google Play
class Shop extends PlayStore {
  Shop();
  Map<String, num> price = {'pro_m1': 50, 'pro_m6': 250, 'pro_y1': 400, 'doubt_20': 12, 'doubt_40': 25, 'doubt_220': 119};
  String code = 'ok', buyCode = 'ok';

  /// Google के पास लिखी ख़रीदें
  final owned = <PlayBuy>[];

  /// ख़रीद का नतीजा: paid / pending
  bool paid = true;

  /// ख़रीद हो गई पर ऐप को जवाब "रद्द" मिला
  bool lost = false;
  final flows = <({List<String> ids, String acct, String nonce, bool ucb})>[];
  final consumed = <String>[];
  void Function()? changed;
  int n = 0;

  PlayBuy add(List<String> ids, {bool paid = true}) {
    n++;
    final b = PlayBuy(token: 'tok_$n', ids: ids, paid: paid, id: paid ? 'GPA.3344-5566-7788-0000$n' : '', at: DateTime.utc(2027, 1, 14).millisecondsSinceEpoch);
    owned.add(b);
    return b;
  }

  @override
  Future<(String, Map<String, num>)> prices(List<String> ids) async => (code, code == 'ok' ? {for (final i in ids) if (price[i] != null) i: price[i]!} : <String, num>{});
  @override
  Future<(String, List<PlayBuy>)> purchases() async => (code, code == 'ok' ? [...owned] : <PlayBuy>[]);
  @override
  Future<({String code, List<PlayBuy> items, String ext})> buy(List<String> ids, {required String acct, required String nonce, required bool ucb}) async {
    flows.add((ids: ids, acct: acct, nonce: nonce, ucb: ucb));
    if (buyCode != 'ok') return (code: buyCode, items: const <PlayBuy>[], ext: buyCode == 'choice' ? 'ext_token_12345' : '');
    final b = add(ids, paid: paid);
    return lost ? (code: 'cancelled', items: const <PlayBuy>[], ext: '') : (code: 'ok', items: [b], ext: '');
  }

  @override
  Future<void> consume(String token) async {
    consumed.add(token);
    owned.removeWhere((b) => b.token == token);
  }

  @override
  void onChanged(void Function()? f) => changed = f;
}

/// नक़ली पे-रिले v8
class Relay {
  bool play = true, ucb = false;
  int start = 200, verify = 200;
  Map<String, Object?> startErr = const {}, verifyErr = const {};
  bool login = false;
  List<Map<String, Object?>> items = [];
  final calls = <(String, Map?)>[];
  final opened = <Map<String, dynamic>>[];
  static const counts = {'doubt_20': 20, 'doubt_40': 40, 'doubt_220': 220};
  Shop? shop;

  Future<AitResp> call(String method, Uri u, Map<String, String> h, String? body, Duration _) async {
    final j = body == null ? null : jsonDecode(body) as Map;
    calls.add((u.path, j));
    AitResp ok(Map m) => AitResp(200, jsonEncode({'ok': true, ...m}));
    if (u.toString() == kPayUrlFile) return ok({'base': 'https://pay.example.test/pay'});
    if (u.path.endsWith('/health')) return ok({'configured': true, 'acct': true, 'test': true, 'ai_packs': true, 'history': true, 'extend': true, 'combo': true, 'play': play, 'ucb': ucb});
    if (u.path.endsWith('/history')) return ok({'items': items});
    if (u.path.endsWith('/status')) return ok({'orders': {}});
    if (u.path.endsWith('/play/start')) {
      if (start != 200) return AitResp(start, jsonEncode({'ok': false, ...startErr}));
      return ok({'nonce': 'n' * 32, 'acct': 'a' * 32, 'products': [kPlayIds[j!['plan']], if (j['pack'] != null) kPlayIds[j['pack']]]});
    }
    if (u.path.endsWith('/play/verify')) {
      if (verify != 200) return AitResp(verify, jsonEncode({'ok': false, ...verifyErr}));
      final b = shop!.owned.firstWhere((b) => b.token == j!['token']);
      final add = b.ids.map((i) => counts[i]).nonNulls.firstOrNull;
      return ok({'plan': b.plan, if (b.pack.isNotEmpty) 'pack': b.pack, 'added': ?add, if (!isDoubtPack(b.plan)) 'exp': '280209', if (login) 'login': 'other_phone' else 'lease': 'R.x'});
    }
    if (u.path.endsWith('/order')) return ok({'order_id': 'order_N1', 'amount': 5000, 'key_id': 'rzp_live_X'});
    if (u.path.endsWith('/verify')) return ok({'lease': 'R.x', 'exp': '280209', 'plan': j!['plan']});
    return const AitResp(404, '{}');
  }

  int count(String p) => calls.where((c) => c.$1.endsWith(p)).length;
}

PlayPay pay(SharedPreferences prefs, Shop s, Relay r, {String? token = 'tok'}) {
  r.shop = s;
  return PlayPay(
    prefs: prefs,
    appId: 'ABCDEFGH',
    http: r.call,
    checkout: (o) async {
      r.opened.add(o);
      return const RzpCheckoutResult(RzpCheckoutStatus.success, paymentId: 'pay_N1', orderId: 'order_N1', signature: 's');
    },
    apply: (_) async => true,
    token: () async => token,
    viewKey: 'a1' * 32,
    play: s,
  );
}

class _Acc implements AccountClock {
  _Acc(this.accountCreatedAt, this.server);
  @override
  final DateTime? accountCreatedAt;
  final DateTime? server;
  @override
  Future<DateTime?> serverNow() async => server;
}

Finder _k(String k) => find.byKey(ValueKey(k));

Future<void> _wait(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await settle(t);
  }
}

String _all(WidgetTester t) => [for (final w in t.widgetList<RichText>(find.byType(RichText, skipOffstage: false))) w.text.toPlainText()].join('\n');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
    await loadEmojiFonts();
  });
  setUp(() {
    Flavor.debugOverride = Flavor.oprep;
    Flavor.debugPlayPay = true;
    PlayPay.debugReset();
  });
  tearDown(() {
    Flavor.debugOverride = null;
    Flavor.debugPlayPay = Flavor.debugPlayUcb = null;
    ProAccess.debugEnforce = ProAccess.debugPaid = ProAccess.debugTrial = null;
    Trial.debugOn = null;
    Trial.debugWall = null;
    Trial.debugMono = null;
  });

  group('स्विच', () {
    test('Play में ख़रीद चालू: ताले, PRO और Google Play; Razorpay नहीं', () {
      expect(Premium.instance.enabled, isTrue);
      expect(ProAccess.enforced, isTrue);
      expect([for (final p in PaymentProviders.available) p.id], ['play']);
    });
    test('स्विच बंद: Play वाला ऐप पहले जैसा, सब खुला', () {
      Flavor.debugPlayPay = null;
      expect(Flavor.shop, isFalse);
      expect(Premium.instance.enabled, isFalse);
      expect(ProAccess.enforced, isFalse);
      expect(PaymentProviders.canBuyInApp, isFalse);
    });
    test('constable में स्विच चालू हो तब भी कुछ नहीं बिकता; Direct में केवल Razorpay', () {
      Flavor.debugOverride = Flavor.constable;
      expect(PaymentProviders.available, isEmpty);
      expect(Premium.instance.enabled, isFalse);
      Flavor.debugOverride = Flavor.direct;
      Flavor.debugPlayUcb = true;
      expect([for (final p in PaymentProviders.available) p.id], ['razorpay']);
      expect(Flavor.playUcb, isFalse);
    });
    test('चीज़ों के नाम: छह, सब अलग, बिकने वाली हर चीज़ के लिए', () {
      expect(kPlayIds.keys, [...kProPlans.map((p) => p.id), ...kDoubtPacks.map((p) => p.id)]);
      expect({for (final p in kDoubtPacks) kPlayIds[p.id]}, {for (final p in kDoubtPacks) 'doubt_${p.doubts}'});
    });
  });

  group('ख़रीद', () {
    late SharedPreferences prefs;
    late Shop s;
    late Relay r;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      s = Shop();
      r = Relay();
    });
    Future<PlayPay> open({String? token = 'tok'}) async {
      final p = pay(prefs, s, r, token: token);
      await p.probe();
      return p;
    }

    test('दाम केवल Google से; कभी TEST नहीं लिखता', () async {
      final p = pay(prefs, s, r);
      expect(p.priceOf('m1'), isNull, reason: 'आने से पहले कोई दाम नहीं');
      s.price['pro_m1'] = 59;
      await p.probe();
      expect(p.up, isTrue);
      expect(p.priceOf('m1'), 59);
      expect(p.testMode, isNull);
      expect(p.comboUp, isTrue);
    });

    test('PRO: रिले से शुरुआत, Google का पन्ना, रिले से पुष्टि, फिर Google को "दे दिया"', () async {
      final p = await open();
      final x = await p.buy(kProPlans[1], freeUntil: '270209');
      expect((x.outcome, x.plan, x.exp, x.paymentId), (RzpOutcome.ok, 'm6', '280209', 'GPA.3344-5566-7788-00001'));
      final st = r.calls.firstWhere((c) => c.$1.endsWith('/play/start')).$2!;
      expect(st, {'plan': 'm6', 'app_id': 'ABCDEFGH', 'free_until': '270209', 'id_token': 'tok'});
      expect('${s.flows.single}', '${(ids: ['pro_m6'], acct: 'a' * 32, nonce: 'n' * 32, ucb: false)}');
      await Future<void>.delayed(Duration.zero);
      expect(s.consumed, ['tok_1']);
      expect(p.hasPending, isFalse);
      expect(r.opened, isEmpty);
      expect(r.count('/order'), 0);
      expect(p.history.single, containsPair('rupees', 250));
      expect(p.history.single, containsPair('store', 'play'));
    });

    test('PRO और डाउट एक भुगतान में', () async {
      final p = await open();
      final x = await p.buy(kProPlans[0], pack: kDoubtPacks[0]);
      expect(s.flows.single.ids, ['pro_m1', 'doubt_20']);
      expect((x.outcome, x.both, x.pack, x.added, x.packWait), (RzpOutcome.ok, true, 'd10', 20, false));
    });

    test('केवल डाउट', () async {
      final x = await (await open()).buyPack(kDoubtPacks[2]);
      expect((x.outcome, x.added), (RzpOutcome.ok, 220));
    });

    test('रिले मना करे तो Google का पन्ना खुलता ही नहीं', () async {
      for (final (code, err, want) in [
        (409, 'other_phone', RzpOutcome.otherPhone),
        (409, 'too_many', RzpOutcome.tooMany),
        (403, 'pack_refunded', RzpOutcome.packBlocked),
        (429, 'pack_limit', RzpOutcome.relayDown),
        (503, 'ait_down', RzpOutcome.relayDown),
        (0, '', RzpOutcome.network),
      ]) {
        r
          ..start = code
          ..startErr = {'error': err};
        expect((await (await open()).buyPack(kDoubtPacks[0])).outcome, want, reason: err);
      }
      expect((await (await open(token: null)).buy(kProPlans[0])).outcome, RzpOutcome.network, reason: 'खाते की पहचान नहीं');
      expect(s.flows, isEmpty);
    });

    test('Google के जवाब: रद्द, नेट, Play Store नहीं, असफल', () async {
      final p = await open();
      for (final (code, want) in [('cancelled', RzpOutcome.cancelled), ('network', RzpOutcome.network), ('unavailable', RzpOutcome.noStore), ('failure', RzpOutcome.failed)]) {
        s.buyCode = code;
        expect((await p.buy(kProPlans[0])).outcome, want, reason: code);
      }
      expect(r.count('/play/verify'), 0);
    });

    test('"रद्द" दिखा पर पैसा कट चुका: वहीं पकड़ में आता है', () async {
      s.lost = true;
      expect((await (await open()).buy(kProPlans[0])).outcome, RzpOutcome.ok);
    });

    test('पैसा कटा, रिले चुप: अटका रहता है, दोबारा पैसा नहीं; बाद में अपने-आप', () async {
      r.verify = 502;
      final p = await open();
      final x = await p.buy(kProPlans[0]);
      expect(x.outcome, RzpOutcome.pending);
      expect((p.hasPending, p.pendingFor(pack: false), p.pendingFor(pack: true)), (true, true, false));
      expect(p.pendingPaymentId, startsWith('GPA.'));
      expect(s.consumed, isEmpty, reason: 'चीज़ दिए बिना Google को "दे दिया" कभी नहीं');
      expect((await p.buy(kProPlans[2])).outcome, RzpOutcome.pending);
      expect(s.flows.length, 1);
      r.verify = 200;
      // ऐप दोबारा खुला: नया object, Google की सूची से
      final q = pay(prefs, s, r);
      expect([for (final x in await q.recover()) x.outcome], [RzpOutcome.ok]);
      expect(q.reached, isTrue);
      expect(await q.recover(), isEmpty, reason: 'एक ख़रीद एक ही बार');
    });

    test('खाता इस पल दूसरे फ़ोन पर: PRO दर्ज है, पर्ची बाद में; "मिल गया" नहीं कहता', () async {
      r.login = true;
      final p = await open();
      expect((await p.buy(kProPlans[0])).outcome, RzpOutcome.pending);
      expect(s.consumed, isEmpty);
    });

    test('नकद या धीमा भुगतान: इंतज़ार, सूची में दिखे, दूसरी ख़रीद न रुके; पूरा होते ही मिले', () async {
      s.paid = false;
      final p = await open();
      expect((await p.buyPack(kDoubtPacks[0])).outcome, RzpOutcome.waiting);
      expect(r.count('/play/verify'), 0);
      expect(p.hasPending, isFalse, reason: 'पैसा कटा नहीं है');
      expect(p.pendingOrders.single, containsPair('plan', 'd10'));
      expect((await p.recover()).single.outcome, RzpOutcome.waiting);
      s.paid = true;
      expect((await p.buy(kProPlans[0])).outcome, RzpOutcome.ok);
      s.owned
        ..clear()
        ..add(const PlayBuy(token: 'tok_1', ids: ['doubt_20'], paid: true, id: 'GPA.1'));
      expect((await p.recover()).single, isA<RzpResult>().having((x) => x.outcome, 'outcome', RzpOutcome.ok).having((x) => x.added, 'added', 20));
    });

    test('वही नकद वाली चीज़ दोबारा: Google मना करता है, इंतज़ार का संदेश', () async {
      s
        ..add(['doubt_20'], paid: false)
        ..buyCode = 'owned';
      expect((await (await open()).buyPack(kDoubtPacks[0])).outcome, RzpOutcome.waiting);
    });

    test('पैसा लौटी या दूसरे खाते की ख़रीद: कुछ नहीं मिलता, आगे की ख़रीद नहीं रुकती', () async {
      for (final (code, m) in [(402, {'status': 'refunded'}), (409, {'error': 'other_account'}), (409, {'error': 'used'})]) {
        s.add(['pro_m1']);
        r
          ..verify = code
          ..verifyErr = m;
        final p = await open();
        expect(await p.recover(), isEmpty, reason: '$m');
        expect(p.hasPending, isFalse);
        expect(s.consumed, isEmpty);
        s.owned.clear();
      }
      r.verify = 200;
      expect((await (await open()).buy(kProPlans[0])).outcome, RzpOutcome.ok);
    });

    test('रिले ने ख़रीद नहीं मानी: बताता है, "दे दिया" नहीं कहता', () async {
      r.verify = 400;
      final p = await open();
      expect((await p.buy(kProPlans[0])).outcome, RzpOutcome.verifyFailed);
      expect(s.consumed, isEmpty);
      expect(p.hasPending, isFalse);
    });

    test('Console तैयार नहीं, रिले पुरानी या Play Store बंद: बिक्री शुरू नहीं होती', () async {
      r.play = false;
      expect((await open()).up, isFalse);
      r.play = true;
      s.price.clear();
      expect((await open()).up, isFalse);
      s
        ..price['pro_m1'] = 50
        ..code = 'unavailable';
      final p = await open();
      expect((p.up, p.downKey), (false, 'gp_none'));
      s.code = 'network';
      final q = await open();
      expect((q.up, q.netOk, q.downKey), (false, true, 'gp_none'), reason: 'रिले मिली = इंटरनेट है');
    });

    test('PayWatch: ऐप सामने आते ही और Google के बुलावे पर अटकी ख़रीद अपने-आप', () async {
      final p = pay(prefs, s, r), got = <RzpResult>[];
      ProAccess.debugPaid = false;
      final w = PayWatch(prefs, onPaid: got.add, pay: p);
      s.add(['pro_m1']);
      await w.check();
      expect(got.single.outcome, RzpOutcome.ok);
      s.add(['doubt_40']);
      s.changed!();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(got.last.added, 40);
      w.dispose();
      expect(s.changed, isNull);
    });

    test('Razorpay बंद स्विच के पीछे: बिल्ड और रिले, दोनों हाँ कहें तभी Google को बताया जाता है', () async {
      for (final (build, relay) in [(false, true), (true, false)]) {
        Flavor.debugPlayUcb = build;
        r.ucb = relay;
        s.buyCode = 'cancelled';
        await (await open()).buy(kProPlans[0]);
        expect(s.flows.last.ucb, isFalse, reason: '$build $relay');
      }
      // बिल्ड बंद हो और फिर भी "choice" आए तो Razorpay नहीं खुलता
      Flavor.debugPlayUcb = false;
      s.buyCode = 'choice';
      final p = await open()
        ..askArea = () async => 'BIHAR';
      expect((await p.buy(kProPlans[0])).outcome, RzpOutcome.cancelled);
      expect(r.count('/order'), 0);
    });

    test('स्विच चालू, छात्र ने Razorpay चुना: order में Google का token और राज्य; दाम Play जितना ही', () async {
      Flavor.debugPlayUcb = true;
      r.ucb = true;
      s.buyCode = 'choice';
      final p = await open();
      expect((await p.buy(kProPlans[0])).outcome, RzpOutcome.cancelled, reason: 'राज्य नहीं बताया');
      p.askArea = () async => 'BIHAR';
      final x = await p.buy(kProPlans[0]);
      expect(x.outcome, RzpOutcome.ok);
      expect(s.flows.last.ucb, isTrue);
      final o = r.calls.lastWhere((c) => c.$1.endsWith('/order')).$2!;
      expect(o, allOf(containsPair('store', 'play'), containsPair('ext_token', 'ext_token_12345'), containsPair('area', 'BIHAR')));
      expect(r.opened.length, 1);
      s.price['pro_m1'] = 60;
      expect((await (await open()..askArea = () async => 'BIHAR').buy(kProPlans[0])).outcome, RzpOutcome.relayDown, reason: 'Google पर ₹60, order ₹50: checkout नहीं');
      expect(r.opened.length, 1);
    });
  });

  test('Android के पुल का जवाब पढ़ना', () async {
    const st = PlayStore();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(() => m.setMockMethodCallHandler(PlayStore.channel, null));
    Object? reply;
    m.setMockMethodCallHandler(PlayStore.channel, (_) async => reply);
    reply = {
      'code': 'ok',
      'items': [
        {'id': 'pro_m1', 'micros': 50000000, 'currency': 'INR'},
        {'id': 'pro_m6', 'micros': 249500000, 'currency': 'INR'},
        {'id': 'pro_y1', 'micros': 4990000, 'currency': 'USD'},
      ],
    };
    expect((await st.prices(const [])).$2, {'pro_m1': 50, 'pro_m6': 249.5});
    reply = {
      'code': 'ok',
      'items': [
        {'token': 't', 'ids': ['doubt_20', 'pro_m1'], 'state': 'pending', 'id': '', 'at': 5},
      ],
    };
    final b = (await st.purchases()).$2.single;
    expect((b.plan, b.pack, b.paid, b.at), ('m1', 'd10', false, 5));
    reply = null;
    expect((await st.purchases()).$1, 'failure');
    m.setMockMethodCallHandler(PlayStore.channel, null);
    expect((await st.purchases()).$1, 'unavailable');
  });

  test('राज्यों की सूची: 36, रिले जैसी ही लिखावट', () {
    expect(kStates.length, 36);
    expect(kStates.keys.every((k) => RegExp(r'^[A-Z ]+$').hasMatch(k)), isTrue);
  });

  group('पन्ना', () {
    late Shop s;
    late Relay r;
    setUp(() {
      s = Shop();
      r = Relay();
    });

    Future<PayDesk> show(WidgetTester t, {String lang = 'hi', double w = 360, double h = 780, double scale = 1, int tab = 0, bool strict = true, bool packs = false}) async {
      t.view.physicalSize = Size(w * 3, h * 3);
      t.view.devicePixelRatio = 3;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      final st = await seeded(t, lang: lang);
      final at = strict ? DateTime.utc(2027, 2, 20, 6) : DateTime.utc(2027, 1, 16, 6);
      ProAccess.debugPaid = false;
      Trial.debugOn = true;
      Trial.debugWall = () => at;
      Trial.debugMono = () => Duration.zero;
      Trial.instance.init(st.store.prefs);
      await t.runAsync(() => Trial.instance.sync(_Acc(DateTime.utc(2027, 1, 10, 6), at), force: true));
      final d = PayDesk(
        pay: pay(st.store.prefs, s, r),
        ait: AitApi(prefs: st.store.prefs, appId: 'ABCDEFGH', http: (m, u, h, b, _) async => AitResp(200, jsonEncode(u.toString() == aitBaseUrl ? {'base': 'https://ai.example.test/ait'} : {'ok': true, 'free_left': 3, 'paid_left': 0}))),
        launch: (_) async => true,
      );
      await t.pumpWidget(app(st, PayScreen(desk: d, tab: tab, packsFirst: packs)));
      await _wait(t);
      return d;
    }

    Future<void> end(WidgetTester t) async {
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
    }

    Future<void> shot(WidgetTester t, String n) => expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/play/$n.png'));

    for (final (lang, w, h, scale) in [('hi', 360.0, 780.0, 1.0), ('en', 360.0, 780.0, 1.0), ('hi', 320.0, 640.0, 1.3)]) {
      testWidgets('प्लान ($lang, $w, $scale): Google के दाम, PRO + डाउट, सफल-पन्ना; Razorpay का नाम कहीं नहीं', (t) async {
        s.price
          ..['pro_m6'] = 251
          ..['doubt_20'] = 12;
        await show(t, lang: lang, w: w, h: h, scale: scale);
        expect(t.takeException(), isNull);
        expect(find.text('₹251'), findsOneWidget, reason: 'दाम Google वाला, कोड वाला नहीं');
        if (scale == 1) await shot(t, 'plans_$lang');
        await t.tap(_k('prl_plan_m6'));
        await _wait(t);
        await t.scrollUntilVisible(_k('ait_pack_10'), 200, scrollable: find.byType(Scrollable).first);
        await t.tap(_k('ait_pack_10'));
        await _wait(t);
        expect(_all(t), contains('₹263'));
        expect(_all(t), isNot(contains('Razorpay')));
        expect(_all(t), contains('Google Play'));
        if (scale == 1) await shot(t, 'both_$lang');
        await t.tap(_k('rzp_pay'));
        await _wait(t);
        expect(_k('rzp_success'), findsOneWidget);
        expect(t.takeException(), isNull);
        if (scale == 1) await shot(t, 'ok_$lang');
        await end(t);
      });
    }

    testWidgets('फ़्री महीने में भी पन्ना खुलता है और दिन नहीं कटते', (t) async {
      await show(t, strict: false);
      expect(ProAccess.inTrial, isTrue);
      await shot(t, 'trial_hi');
      await t.tap(_k('prl_plan_m1'));
      await _wait(t);
      await t.tap(_k('rzp_pay'));
      await _wait(t);
      expect(r.calls.firstWhere((c) => c.$1.endsWith('/play/start')).$2!['free_until'], '270209');
      await end(t);
    });

    testWidgets('दाम आने से पहले कोई रकम नहीं; Google बंद हो तो साफ़ संदेश', (t) async {
      s.code = 'unavailable';
      final d = await show(t);
      expect(_all(t), isNot(contains(RegExp(r'₹\d'))));
      expect(_k('rzp_msg_relayDown'), findsOneWidget);
      expect(_all(t), contains('Play Store'));
      await shot(t, 'no_store_hi');
      await t.tap(_k('prl_plan_m1'));
      await _wait(t);
      await t.tap(_k('rzp_pay'));
      await _wait(t);
      expect(d.result!.outcome, RzpOutcome.relayDown);
      expect(s.flows, isEmpty);
      await end(t);
    });

    testWidgets('Console में न बनी चीज़ दिखती नहीं', (t) async {
      s.price.remove('doubt_220');
      await show(t, packs: true);
      expect(_k('ait_pack_20'), findsOneWidget);
      expect(_k('ait_pack_100'), findsNothing);
      await end(t);
    });

    testWidgets('नकद बाकी: संदेश और "मेरे भुगतान" में पंक्ति', (t) async {
      s.paid = false;
      await show(t, packs: true);
      await t.tap(_k('ait_pack_10'));
      await _wait(t);
      await t.tap(_k('rzp_pay'));
      await _wait(t);
      expect(_k('rzp_msg_waiting'), findsOneWidget);
      expect(t.takeException(), isNull);
      await shot(t, 'waiting_hi');
      await t.tap(_k('pay_tab_1'));
      await _wait(t);
      expect(_all(t), contains('₹12'));
      await end(t);
    });

    testWidgets('मेरे भुगतान और रसीद: साथ ली चीज़ों का एक ही दाम; रकम न पता हो तो ₹0 नहीं', (t) async {
      r.items = [
        {'order_id': 'play_ab12', 'at': '2027-01-14T19:17:00+05:30', 'plan': 'm6', 'amount': 26200, 'state': 'paid', 'payment_id': 'GPA.3344-5566-7788-11111', 'exp': '270809', 'store': 'play', 'pack': 'd10', 'added': 20},
        {'order_id': 'play_cd34', 'at': '2027-01-12T09:00:00+05:30', 'plan': 'd20', 'amount': 0, 'state': 'paid', 'payment_id': 'GPA.3344-5566-7788-22222', 'store': 'play', 'added': 40},
      ];
      final d = await show(t, tab: 1);
      expect(_k('pay_total_play_ab12'), findsOneWidget);
      expect(_all(t), isNot(contains('₹0')));
      await shot(t, 'list_hi');
      unawaited(showPayReceipt(t.element(find.byType(PayScreen)), d.items!.first));
      await _wait(t);
      expect(_all(t), contains('Google Play'));
      expect(_all(t), isNot(contains('Razorpay')));
      expect(_all(t), isNot(contains('play_ab12')));
      await shot(t, 'receipt_hi');
      await end(t);
    });

    testWidgets('मदद: Google से पैसा लौटने का नियम; Razorpay का नाम नहीं', (t) async {
      await show(t, tab: 2, h: 1400);
      expect(_all(t), contains('Google Play के रास्ते'));
      expect(_all(t), isNot(contains('Razorpay')));
      await shot(t, 'help_hi');
      await end(t);
    });

    testWidgets('साइड पैनल में भुगतान की पंक्ति; सेटिंग में कोड वाला खाना नहीं', (t) async {
      final st = await seeded(t);
      await t.pumpWidget(app(st, const Scaffold(body: Column(children: [Expanded(child: AppDrawer()), OldCodeRow()]))));
      await settle(t);
      expect(_k('dr_pro'), findsOneWidget);
      expect(_k('old_code_row'), findsNothing);
      await end(t);
    });
  });
}
