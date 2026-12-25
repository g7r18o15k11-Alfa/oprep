// एक मानक भुगतान पन्ना (निदेशक, 25 दिसं 2026)। PNG: flutter test --update-goldens → test/goldens/pay/
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/core/pro_access.dart';
import 'package:oprep/core/trial.dart';
import 'package:oprep/screens/pay_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show seeded, app, settle;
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

class FakeDesk extends PayDesk {
  @override
  bool? online = true;
  @override
  bool packsOn = true, testMode = false, busy = false;
  @override
  AitQuota? quota = const AitQuota(freeLeft: 3);
  @override
  List<PayItem>? items = [];
  @override
  List<PayTicket> tickets = [];
  @override
  ({String text, bool warn})? notice;
  final paid = <String>[], sent = <(String, String, String)>[], checked = <String>[];
  bool ok = true;
  @override
  Future<void> refresh() async {}
  @override
  Future<bool> pay(String plan) async {
    paid.add(plan);
    return ok;
  }

  @override
  Future<void> check(PayItem item) async => checked.add(item.orderId);
  @override
  Future<String?> complain({required String why, required String text, String paymentId = ''}) async {
    if (online == false) return null;
    sent.add((why, text, paymentId));
    return '1042';
  }
}

final _items = [
  PayItem(orderId: 'order_TkP9aWx1', at: DateTime.utc(2027, 1, 16, 5, 12), plan: 'd20', rupees: 20, state: PayState.pending, paymentId: 'pay_TkP9d3Lm0Qz7Yb'),
  PayItem(orderId: 'order_TjM2kRf8', at: DateTime.utc(2027, 1, 14, 13, 47), plan: 'm6', rupees: 250, state: PayState.paid, paymentId: 'pay_TjM2p8Xc5Ns1Hv', exp: '270809'),
  PayItem(orderId: 'order_TjL7bQe4', at: DateTime.utc(2027, 1, 14, 13, 40), plan: 'm6', rupees: 250, state: PayState.failed),
];
final _tickets = [
  PayTicket(no: '1038', at: DateTime.utc(2027, 1, 12, 6), why: 'idea', state: TicketState.solved, reply: 'धन्यवाद। अगले संस्करण में जोड़ेंगे।'),
];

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

  for (final (lang, w, h, scale) in [('hi', 360.0, 800.0, 1.0), ('en', 360.0, 800.0, 1.0), ('hi', 320.0, 640.0, 1.3), ('en', 320.0, 640.0, 1.3)]) {
    final tag = '${lang}_${w.toInt()}';
    testWidgets('तीनों टैब, चुनाव, भुगतान, रसीद, शिकायत $tag', (t) async {
      phone(t, w, h, scale);
      final st = await seeded(t, lang: lang);
      await t.runAsync(() => Premium.instance.init(st.store.prefs, deviceIdForTest: 'device-123'));
      await _at(t, st.store.prefs, DateTime.utc(2027, 1, 16, 6));
      final d = FakeDesk()
        ..items = _items
        ..tickets = _tickets;
      await t.pumpWidget(app(st, PayScreen(desk: d)));
      await shot(t, '1_plan_$tag');
      // हर कार्ड चुना जा सके और बटन पर वही रकम आए (पुराना दोष: ₹10/₹100 चुने ही नहीं जाते थे)
      for (final (key, rs) in [('prl_plan_m1', 50), ('prl_plan_m6', 250), ('prl_plan_life', 1000), ('ait_pack_0', 10), ('ait_pack_2', 100), ('ait_pack_1', 20)]) {
        await t.ensureVisible(_k(key));
        await t.tap(_k(key));
        await settle(t);
        expect(find.descendant(of: _k('rzp_pay'), matching: find.textContaining('₹$rs ')).evaluate().isNotEmpty || find.descendant(of: _k('rzp_pay'), matching: find.textContaining('₹$rs')).evaluate().isNotEmpty, isTrue, reason: key);
        expect(t.getBottomLeft(_k('rzp_pay')).dy, lessThanOrEqualTo(h));
      }
      await shot(t, '1_pack_$tag');
      await t.tap(_k('pay_tab_1'));
      await shot(t, '2_payments_$tag');
      await t.tap(_k('rzp_check_order_TkP9aWx1'));
      expect(d.checked, ['order_TkP9aWx1']);
      await t.ensureVisible(_k('pay_receipt_order_TjM2kRf8'));
      await t.tap(_k('pay_receipt_order_TjM2kRf8'));
      await shot(t, '2_receipt_$tag');
      await t.ensureVisible(_k('pay_rc_close'));
      await t.tap(_k('pay_rc_close'));
      await settle(t);
      await t.ensureVisible(_k('pay_help_order_TjM2kRf8'));
      await t.tap(_k('pay_help_order_TjM2kRf8'));
      await settle(t);
      expect(_k('pay_send'), findsNothing, reason: 'सफल भुगतान: कारण ख़ुद चुने');
      await t.ensureVisible(_k('pay_why_no_pro'));
      await t.tap(_k('pay_why_no_pro'));
      await settle(t);
      await t.drag(_k('pay_list_2'), const Offset(0, 900));
      await shot(t, '3_help_$tag');
      await t.ensureVisible(_k('pay_send'));
      await t.tap(_k('pay_send'));
      await settle(t);
      expect(d.sent, [('no_pro', '', 'pay_TjM2p8Xc5Ns1Hv')]);
      await t.drag(_k('pay_list_2'), const Offset(0, 900));
      await settle(t);
      expect(_k('pay_sent'), findsOneWidget);
      await t.drag(_k('pay_list_2'), const Offset(0, -1500));
      await shot(t, '3_help_end_$tag');
      await t.tap(_k('pay_tab_0'));
      await settle(t);
      await t.tap(_k('rzp_pay'));
      await settle(t);
      expect(d.paid, ['d20']);
      expect(_k('rzp_success'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('नेट नहीं; महीना ख़त्म; PRO चालू; ख़ाली सूची', (t) async {
    phone(t, 360, 800, 1);
    final st = await seeded(t);
    await t.runAsync(() => Premium.instance.init(st.store.prefs, deviceIdForTest: 'device-123'));
    await _at(t, st.store.prefs, DateTime.utc(2027, 2, 12, 6));
    final d = FakeDesk()..online = false;
    await t.pumpWidget(app(st, PayScreen(desk: d, what: (_) => 'बॉस-लड़ाई')));
    await shot(t, '4_offline_locked_hi_360');
    await t.tap(_k('pay_tab_1'));
    await shot(t, '4_empty_hi_360');
    await t.pumpWidget(const SizedBox());
    await _at(t, st.store.prefs, DateTime.utc(2027, 1, 16, 6), paid: true);
    await st.store.prefs.setString('premium_exp', '270809');
    await t.runAsync(() => Premium.instance.init(st.store.prefs, deviceIdForTest: 'device-123'));
    d
      ..online = true
      ..items = [_items[1]]
      ..quota = const AitQuota(freeLeft: 5, paidLeft: 42);
    await t.pumpWidget(app(st, PayScreen(desk: d, key: const ValueKey('p'))));
    await shot(t, '4_paid_hi_360');
    expect(_k('prl_plan_y1'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Play: न दाम, न बटन', (t) async {
    phone(t, 360, 800, 1);
    final st = await seeded(t);
    await _at(t, st.store.prefs, DateTime.utc(2027, 1, 16, 6));
    Flavor.debugOverride = Flavor.oprep;
    await t.pumpWidget(app(st, PayScreen(desk: FakeDesk())));
    await settle(t);
    for (final k in ['rzp_pay', 'prl_plan_m1', 'ait_pack_0', 'pay_tab_0', 'pay_status']) {
      expect(_k(k), findsNothing, reason: k);
    }
    expect(find.textContaining('₹'), findsNothing);
    expect(_k('prl_play_info'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
