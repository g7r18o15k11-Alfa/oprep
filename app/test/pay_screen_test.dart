// एक मानक भुगतान पन्ना (निदेशक, 25 दिसं 2026)। PNG: flutter test --update-goldens → test/goldens/pay/
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/payment.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/core/pro_access.dart';
import 'package:oprep/core/trial.dart';
import 'package:oprep/screens/pay_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show seeded, app, settle;
import 'support/pro_sign.dart';
import 'support/test_fonts.dart';

class _Acc implements AccountClock {
  _Acc(this.accountCreatedAt, this.server);
  @override
  final DateTime? accountCreatedAt;
  final DateTime? server;
  @override
  Future<DateTime?> serverNow() async => server;
}

/// Direct; खाता 10 जन 2027, आख़िरी फ़्री दिन 9 फ़र
Future<void> _at(WidgetTester t, SharedPreferences prefs, DateTime at, {bool paid = false}) async {
  Flavor.debugOverride = Flavor.direct;
  ProAccess.debugEnforce = true;
  ProAccess.debugPaid = paid;
  Trial.debugOn = true;
  Trial.debugWall = () => at;
  Trial.debugMono = () => Duration.zero;
  Trial.instance.init(prefs);
  await t.runAsync(() => Trial.instance.sync(_Acc(DateTime.utc(2027, 1, 10, 6), at), force: true));
}

/// नक़ली पे-रिले (सूची, आगे बढ़ाना सहित) + AI गिनती
class Relay {
  bool net = true, extend = true, test = false;
  List<Map<String, Object?>> items = [];
  int amountOff = 0;
  final calls = <(String, Map?, Map<String, String>)>[];
  final opened = <Map<String, dynamic>>[];
  final launched = <Uri>[];
  bool whatsapp = true;

  Future<AitResp> pay(String method, Uri u, Map<String, String> h, String? body, Duration _) async {
    final j = body == null ? null : jsonDecode(body) as Map;
    calls.add((u.path, j, h));
    if (!net) return const AitResp(0, '');
    AitResp ok(Map m) => AitResp(200, jsonEncode({'ok': true, ...m}));
    if (u.toString() == kPayUrlFile) return ok({'base': 'https://pay.example.test/pay'});
    if (u.path.endsWith('/health')) return ok({'configured': true, 'acct': true, 'test': test, 'ai_packs': true, 'history': true, 'extend': extend});
    if (u.path.endsWith('/history')) return ok({'items': items});
    if (u.path.endsWith('/status')) return ok({'orders': {}});
    if (u.path.endsWith('/order')) return ok({'order_id': 'order_N1', 'amount': planRupees('${j!['plan']}') * 100 + amountOff, 'key_id': 'rzp_live_X'});
    if (u.path.endsWith('/verify')) return isDoubtPack('${j!['plan']}') ? ok({'added': 50, 'plan': j['plan']}) : ok({'lease': 'R.x', 'exp': '280209', 'plan': j['plan']});
    return const AitResp(404, '{}');
  }

  Future<RzpCheckoutResult> checkout(Map<String, dynamic> o) async {
    opened.add(o);
    return RzpCheckoutResult(RzpCheckoutStatus.success, paymentId: 'pay_N1', orderId: 'order_N1', signature: 's');
  }

  PayDesk desk(SharedPreferences prefs, {int free = 3, int paid = 0}) => PayDesk(
        pay: RazorpayPay(prefs: prefs, appId: 'ABCDEFGH', http: pay, checkout: checkout, apply: (_) async => true, token: () async => 'tok', viewKey: 'a1' * 32),
        ait: AitApi(prefs: prefs, appId: 'ABCDEFGH', http: (m, u, h, b, d) async => !net ? const AitResp(0, '') : AitResp(200, jsonEncode(u.toString() == aitBaseUrl ? {'base': 'https://ai.example.test/ait'} : {'ok': true, 'free_left': free, 'paid_left': paid}))),
        launch: (u) async {
          launched.add(u);
          return u.scheme == 'mailto' || whatsapp;
        },
      );
}

final _items = <Map<String, Object?>>[
  {'order_id': 'order_TkP9aWx1', 'at': '2027-01-16T10:42:00+05:30', 'plan': 'd20', 'amount': 2000, 'state': 'wait', 'payment_id': 'pay_TkP9d3Lm0Qz7Yb'},
  {'order_id': 'order_TjM2kRf8', 'at': '2027-01-14T19:17:00+05:30', 'plan': 'm6', 'amount': 25000, 'state': 'paid', 'payment_id': 'pay_TjM2p8Xc5Ns1Hv', 'exp': '270809'},
  {'order_id': 'order_TjL7bQe4', 'at': '2027-01-14T19:10:00+05:30', 'plan': 'm6', 'amount': 25000, 'state': 'open'},
  {'order_id': 'order_NOPAY', 'at': '2027-01-14T19:00:00+05:30', 'plan': 'm1', 'amount': 5000, 'state': 'created'},
];

Future<void> _wait(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await settle(t);
  }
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
    Premium.instance.setAccount(null);
    Premium.debugKeys = null;
    Flavor.debugOverride = null;
    ProAccess.debugEnforce = ProAccess.debugPaid = ProAccess.debugTrial = null;
    Trial.debugOn = null;
    Trial.debugWall = null;
    Trial.debugMono = null;
  });

  void phone(WidgetTester t, double w, double h, double scale) {
    t.view.physicalSize = Size(w * 3, h * 3);
    t.view.devicePixelRatio = 3.0;
    t.platformDispatcher.textScaleFactorTestValue = scale;
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<void> shot(WidgetTester t, String name) async {
    await settle(t);
    expect(t.takeException(), isNull, reason: name);
    await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/pay/$name.png'));
  }

  Future<AppState> open(WidgetTester t, Relay r, {String lang = 'hi', DateTime? at, bool paid = false, String exp = '', PayDesk? desk, PayScreen Function(PayDesk)? page}) async {
    final st = await seeded(t, lang: lang);
    await t.runAsync(() => Premium.instance.init(st.store.prefs, deviceIdForTest: 'device-123'));
    if (exp.isNotEmpty) {
      Flavor.debugOverride = Flavor.direct;
      Premium.debugKeys = [testPub()];
      Premium.instance.setAccount('u_1');
      expect(await t.runAsync(() => Premium.instance.apply(testLease(Premium.instance.appId, 'u_1', exp, exp))), isTrue);
    }
    await _at(t, st.store.prefs, at ?? DateTime.utc(2027, 1, 16, 6), paid: paid);
    final d = r.desk(st.store.prefs);
    await t.pumpWidget(app(st, page?.call(d) ?? PayScreen(desk: d)));
    await _wait(t);
    return st;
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
    await _wait(t);
  }

  Finder inBtn(String text) => find.descendant(of: _k('rzp_pay'), matching: find.textContaining(text));

  for (final (lang, w, h, scale) in [('hi', 360.0, 800.0, 1.0), ('en', 360.0, 800.0, 1.0), ('hi', 320.0, 640.0, 1.3), ('en', 320.0, 640.0, 1.3)]) {
    final tag = '${lang}_${w.toInt()}';
    testWidgets('तीनों टैब, चुनाव, भुगतान, रसीद, शिकायत $tag', (t) async {
      phone(t, w, h, scale);
      final r = Relay()..items = _items;
      await open(t, r, lang: lang);
      // पहले से कुछ चुना नहीं: बटन रकम नहीं, "प्लान चुनें" कहता है और दबाने पर भुगतान नहीं खुलता
      expect(inBtn('₹'), findsNothing);
      await shot(t, '1_none_$tag');
      await tap(t, 'rzp_pay');
      expect(r.opened, isEmpty);
      for (final (key, rs) in [('prl_plan_m1', 50), ('prl_plan_m6', 250), ('ait_pack_10', 10), ('ait_pack_100', 100), ('ait_pack_20', 20), ('prl_plan_y1', 400)]) {
        await tap(t, key);
        expect(inBtn('₹$rs'), findsOneWidget, reason: key);
        expect(t.getBottomLeft(_k('rzp_pay')).dy, lessThanOrEqualTo(h));
        if (key == 'ait_pack_20') {
          await shot(t, '1_pack_$tag');
          expect(_k('pay_fp_1'), findsOneWidget, reason: 'पैक चुना तो पैक की सुविधाएँ, PRO की नहीं');
          expect(_k('pay_detail'), findsNothing);
        }
      }
      await shot(t, '1_plan_$tag');
      await tap(t, 'pay_tab_1');
      await shot(t, '2_payments_$tag');
      expect(_k('pay_item_order_NOPAY'), findsNothing, reason: 'जिस पर पैसा भेजा ही नहीं, वह "जाँच में" न दिखे');
      await tap(t, 'pay_receipt_order_TjM2kRf8');
      await shot(t, '2_receipt_$tag');
      await tap(t, 'pay_rc_close');
      await tap(t, 'pay_help_order_TjM2kRf8');
      expect(_k('pay_send'), findsNothing, reason: 'सफल भुगतान: कारण ख़ुद चुने');
      await tap(t, 'pay_why_no_pro');
      await t.enterText(_k('pay_text'), 'कल से नहीं खुल रहा');
      await t.drag(_k('pay_list_2'), const Offset(0, 900));
      await shot(t, '3_help_$tag');
      await tap(t, 'pay_send');
      final u = r.launched.single, m = u.queryParameters['text']!;
      expect((u.scheme, u.queryParameters['phone']), ('whatsapp', '919955150786'));
      final no = RegExp(r'#(\d{4}-\d{3})').firstMatch(m)!.group(1)!;
      expect(no, startsWith('0116-'));
      for (final part in ['₹250', 'pay_TjM2p8Xc5Ns1Hv', 'order_TjM2kRf8', Premium.instance.appIdShown, 'कल से नहीं खुल रहा', '2027']) {
        expect(m, contains(part));
      }
      if (lang == 'hi' && w == 360) debugPrint(m);
      expect(r.calls.where((c) => c.$1.contains('complaint')), isEmpty);
      expect(_k('pay_sent'), findsOneWidget);
      if (_k('pay_ticket_$no').evaluate().isEmpty) await t.dragUntilVisible(_k('pay_ticket_$no'), find.byType(ListView), const Offset(0, -80));
      expect(_k('pay_ticket_$no'), findsOneWidget);
      await shot(t, '3_sent_$tag');
      await tap(t, 'pay_again_$no');
      expect(r.launched.last, u, reason: 'वही संदेश, वही नंबर');
      await t.drag(_k('pay_list_2'), const Offset(0, -1500));
      await shot(t, '3_help_end_$tag');
      await tap(t, 'pay_tab_0');
      await tap(t, 'rzp_pay');
      expect(r.opened.single['amount'], 40000);
      expect(_k('rzp_success'), findsOneWidget);
      await shot(t, '1_success_$tag');
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('WhatsApp नहीं: ईमेल का रास्ता; भुगतान के बिना सुझाव पर भुगतान की पंक्तियाँ नहीं', (t) async {
    phone(t, 360, 800, 1);
    final r = Relay()..whatsapp = false;
    await open(t, r, page: (d) => PayScreen(desk: d, tab: 2));
    await tap(t, 'pay_why_idea');
    await tap(t, 'pay_send');
    expect(r.launched, isEmpty, reason: 'सुझाव में लिखना ज़रूरी');
    await t.enterText(_k('pay_text'), 'डार्क थीम का विकल्प दें & आवाज़ + धीमी');
    await settle(t);
    await tap(t, 'pay_send');
    expect(_k('pay_no_wa'), findsOneWidget);
    expect(find.byKey(const ValueKey('pay_sent')), findsNothing, reason: 'नहीं गई तो "भेज दी" नहीं');
    await shot(t, '3_no_whatsapp_hi_360');
    await tap(t, 'pay_mail');
    final u = r.launched.last;
    expect((u.scheme, u.path), ('mailto', 'help@alfaacademy.in'));
    expect(u.queryParameters['body'], allOf(contains('डार्क थीम का विकल्प दें & आवाज़ + धीमी'), isNot(contains('Payment ID'))));
    expect(_k('pay_sent'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('नेट नहीं; महीना ख़त्म', (t) async {
    phone(t, 360, 800, 1);
    final r = Relay()..net = false;
    await open(t, r, at: DateTime.utc(2027, 2, 12, 6), page: (d) => PayScreen(desk: d, what: (_) => 'बॉस-लड़ाई'));
    expect(_k('rzp_msg_network'), findsOneWidget);
    await shot(t, '4_offline_locked_hi_360');
    await tap(t, 'pay_tab_1');
    expect(_k('rzp_check'), findsOneWidget, reason: 'सूची ख़ाली हो तब भी जाँच का रास्ता');
    await shot(t, '4_empty_hi_360');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('PRO चालू: आगे बढ़ाने पर तारीख़ चालू PRO के बाद से; पुरानी रिले या लाइफ़टाइम पर यह बॉक्स नहीं', (t) async {
    phone(t, 360, 800, 1);
    await open(t, Relay(), paid: true, exp: '270809');
    await tap(t, 'prl_plan_y1');
    expect(find.descendant(of: _k('prl_plan_y1'), matching: find.textContaining('09-08-2028')), findsOneWidget);
    await shot(t, '4_extend_hi_360');
    await t.pumpWidget(const SizedBox());
    await open(t, Relay()..extend = false, paid: true, exp: '270809');
    expect(_k('pay_box_pro'), findsNothing, reason: 'रिले दिन जोड़ना न जाने तो बेचें नहीं');
    await t.pumpWidget(const SizedBox());
    await open(t, Relay(), paid: true, exp: '991231');
    expect(_k('pay_box_pro'), findsNothing);
    expect(_k('pay_box_ai'), findsOneWidget);
    await shot(t, '4_lifetime_hi_360');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('पुराना लाइफ़टाइम: सूची और रसीद में नाम रहता है, बेचा नहीं जाता; नया फ़ोन = Payment ID माँगता है', (t) async {
    phone(t, 360, 800, 1);
    final r = Relay()
      ..items = [
        {'order_id': 'order_L', 'at': '2026-12-26T10:42:00+05:30', 'plan': 'life', 'amount': 100000, 'state': 'paid', 'payment_id': 'pay_L', 'exp': '991231'},
      ];
    await open(t, r, paid: true, exp: '991231');
    expect(_k('prl_plan_y1'), findsNothing);
    expect(_k('pay_detail'), findsOneWidget, reason: 'PRO वाले को दिखे कि क्या-क्या खुला है');
    await tap(t, 'pay_tab_1');
    expect(_k('pay_item_order_L'), findsOneWidget);
    expect(find.textContaining('लाइफ़टाइम'), findsOneWidget);
    await tap(t, 'pay_tab_2');
    await tap(t, 'pay_why_new_phone');
    await tap(t, 'pay_send');
    expect(r.launched, isEmpty, reason: 'पहचान लिखे बिना नहीं');
    await t.enterText(_k('pay_text'), 'pay_L');
    await settle(t);
    await tap(t, 'pay_send');
    expect(r.launched.single.queryParameters['text'], allOf(contains('pay_L'), contains(Premium.instance.appIdShown)));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('रिले का दाम पन्ने से ज़्यादा: checkout नहीं खुलता', (t) async {
    phone(t, 360, 800, 1);
    final r = Relay()..amountOff = 10000;
    await open(t, r);
    await tap(t, 'prl_plan_y1');
    await tap(t, 'rzp_pay');
    expect(r.opened, isEmpty);
    expect(_k('rzp_msg_relayDown'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('चाबी हेडर में जाती है, body या ऐप-ID से नहीं', (t) async {
    phone(t, 360, 800, 1);
    final r = Relay()..items = _items;
    await open(t, r);
    final h = r.calls.firstWhere((c) => c.$1.endsWith('/history'));
    expect(h.$3['X-Pay-Key'], 'a1' * 32);
    expect(h.$2, {'app_id': 'ABCDEFGH', 'id_token': 'tok'});
    expect(Premium.instance.payKey, matches(RegExp(r'^[0-9a-f]{64}$')));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Play: न दाम, न बटन, न रिले को कॉल', (t) async {
    phone(t, 360, 800, 1);
    final st = await seeded(t);
    await _at(t, st.store.prefs, DateTime.utc(2027, 1, 16, 6));
    Flavor.debugOverride = Flavor.oprep;
    final r = Relay();
    await t.pumpWidget(app(st, PayScreen(desk: r.desk(st.store.prefs))));
    await _wait(t);
    for (final k in ['rzp_pay', 'prl_plan_m1', 'ait_pack_10', 'pay_tab_0', 'pay_status', 'pay_send']) {
      expect(_k(k), findsNothing, reason: k);
    }
    expect(find.textContaining('₹'), findsNothing);
    expect(_k('prl_play_info'), findsOneWidget);
    expect(r.calls, isEmpty);
    await t.pumpWidget(const SizedBox());
  });
}
