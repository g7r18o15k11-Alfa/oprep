// Play Store वाले ऐप का भुगतान: Google Play Billing (निदेशक, 28 दिसं 2026: "रेजर पे और गूगल का जो अपना पेमेंट सिस्टम है वो दोनों रखिए")।
//
// बहाव: पे-रिले से शुरुआत (/play/start: यह खाता, यह फ़ोन, डाउट जुड़ सकेंगे या नहीं) → Google का पन्ना → रिले Google से पूछकर पक्का करती है
// (/play/verify) और PRO या डाउट देती है। ऐप ख़ुद कभी नहीं मानता कि पैसा आ गया। दाम केवल Google से आता है, यहाँ कहीं लिखा नहीं।
// पैसा कट गया पर ऐप बंद हुआ: Google ख़रीद याद रखता है, इसलिए ऐप खुलते ही [recover] उसे फिर रिले को दिखाता है।
//
// Razorpay यहाँ केवल [Flavor.playUcb] में: Google अपने पन्ने पर छात्र से पूछता है, और छात्र Razorpay चुने तभी वह खुलता है।
import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flavor.dart';
import 'payment.dart';
import 'premium.dart';
import 'razorpay_checkout.dart';

/// Play Console में चीज़ों के नाम। एक बार बने तो कभी न बदलें; गिनती या अवधि बदले तो नया नाम (पे-रिले pay/play.py में भी यही)।
const kPlayIds = {'m1': 'pro_m1', 'm6': 'pro_m6', 'y1': 'pro_y1', 'd10': 'doubt_20', 'd20': 'doubt_40', 'd100': 'doubt_220'};

/// फ़ोन पर हो चुकी एक ख़रीद, Google के हिसाब से
class PlayBuy {
  const PlayBuy({required this.token, required this.ids, required this.paid, this.id = '', this.at = 0});
  final String token;
  final List<String> ids;

  /// false = भुगतान अभी पूरा नहीं (नकद या धीमा UPI)
  final bool paid;

  /// GPA.… (रसीद वाला नंबर)
  final String id;
  final int at;

  List<String> get _plans => [for (final e in kPlayIds.entries) if (ids.contains(e.value)) e.key];
  String get plan => _plans.where((p) => !isDoubtPack(p)).firstOrNull ?? _plans.firstOrNull ?? '';

  /// PRO के साथ लिया डाउट-पैक ('' = नहीं)
  String get pack => isDoubtPack(plan) ? '' : _plans.where(isDoubtPack).firstOrNull ?? '';
}

/// Google Play का पुल (Android: src/oprep/…/PlayBilling.kt); टेस्ट नक़ली देते हैं
class PlayStore {
  const PlayStore();
  static const channel = MethodChannel('oprep/play');

  Future<Map<Object?, Object?>> _ask(String method, Object? args, Duration wait) async {
    try {
      return await channel.invokeMethod<Map<Object?, Object?>>(method, args).timeout(wait) ?? const {'code': 'failure'};
    } on MissingPluginException {
      return const {'code': 'unavailable'};
    } on TimeoutException {
      return const {'code': 'network'};
    } catch (_) {
      return const {'code': 'failure'};
    }
  }

  static List<Map> _items(Map m) => [for (final x in m['items'] as List? ?? const []) if (x is Map) x];
  static List<PlayBuy> _buys(Map m) => [
        for (final x in _items(m))
          PlayBuy(token: '${x['token']}', ids: [for (final i in x['ids'] as List? ?? const []) '$i'], paid: x['state'] == 'paid', id: '${x['id'] ?? ''}', at: (x['at'] as num?)?.toInt() ?? 0),
      ];

  /// product → दाम (₹)। केवल भारतीय रुपये वाले दाम: पन्ने पर हर रकम ₹ में है
  Future<(String code, Map<String, num>)> prices(List<String> ids) async {
    final m = await _ask('products', {'ids': ids}, const Duration(seconds: 20));
    return ('${m['code']}', {
      for (final x in _items(m))
        if (x['currency'] == 'INR' && x['micros'] is num) '${x['id']}': _rupees(x['micros'] as num),
    });
  }

  static num _rupees(num micros) => micros % 1000000 == 0 ? micros ~/ 1000000 : micros / 1000000;

  Future<(String code, List<PlayBuy>)> purchases() async {
    final m = await _ask('purchases', null, const Duration(seconds: 20));
    return ('${m['code']}', _buys(m));
  }

  /// Google का पन्ना। code 'choice' = छात्र ने वहाँ Razorpay चुना; तब [ext] = Google का token
  Future<({String code, List<PlayBuy> items, String ext})> buy(List<String> ids, {required String acct, required String nonce, required bool ucb}) async {
    final m = await _ask('buy', {'ids': ids, 'acct': acct, 'nonce': nonce, 'ucb': ucb}, const Duration(minutes: 30));
    return (code: '${m['code']}', items: _buys(m), ext: '${m['token'] ?? ''}');
  }

  Future<void> consume(String token) => _ask('consume', {'token': token}, const Duration(seconds: 20));

  /// ऐप खुला रहते किसी पुरानी ख़रीद की हालत बदली (जैसे नकद जमा हो गया)
  void onChanged(void Function()? f) => channel.setMethodCallHandler(f == null ? null : (c) async {
        if (c.method == 'changed') f();
      });
}

/// इस रूप का भुगतान: Play Store वाले में Google Play, बाकी में Razorpay
RazorpayPay openPay(SharedPreferences prefs) => Flavor.playShop
    ? PlayPay(prefs: prefs, appId: Premium.instance.appId, checkout: openRazorpayCheckout, apply: Premium.instance.apply)
    : RazorpayPay(prefs: prefs, appId: Premium.instance.appId, checkout: openRazorpayCheckout, apply: Premium.instance.apply);

/// Google Play से PRO और डाउट। पन्ने के लिए रूप वही जो [RazorpayPay] का; फ़र्क केवल दाम और पैसा लेने के रास्ते में।
class PlayPay extends RazorpayPay {
  PlayPay({required super.prefs, required super.appId, required super.checkout, required super.apply, super.http, super.viewKey, super.token, this.play = const PlayStore()});
  final PlayStore play;

  /// छात्र का राज्य (बड़े अक्षर, अंग्रेज़ी): Razorpay वाली बिक्री की सूचना में Google माँगता है। null = छात्र ने नहीं बताया
  Future<String?> Function()? askArea;

  Map<String, num> _prices = const {};
  bool _noStore = false;

  /// पैसा कट चुका, रिले से पुष्टि बाकी / Google पर भुगतान अभी अधूरा
  List<PlayBuy> _stuck = const [], _cash = const [];

  /// इस बार ऐप खुलने पर निपट चुकी ख़रीदें: Google की सूची से हटने में कुछ पल लगते हैं
  static final _done = <String>{};
  @visibleForTesting
  static void debugReset() => _done.clear();

  @override
  bool get store => true;
  @override
  num? priceOf(String plan) => plan.isEmpty ? 0 : _prices[kPlayIds[plan]];
  @override
  String get downKey => _noStore ? 'gp_none' : super.downKey;

  num? _sum(String plan, String pack) {
    final a = priceOf(plan), b = priceOf(pack);
    return a == null || b == null ? null : a + b;
  }

  @override
  Map<String, Object?> logExtra(RzpResult r) => {'store': 'play', 'rupees': _sum(r.plan, r.pack) ?? 0};

  /// दाम, पिछली ख़रीदें और रिले, तीनों एक साथ। तीनों ठीक हों तभी बटन पैसा लेने जाता है।
  @override
  Future<void> probe() async {
    final (_, (code, prices), _) = await (super.probe(), play.prices([...kPlayIds.values]), _look()).wait;
    if (prices.isNotEmpty) _prices = prices;
    testMode = null;
    _noStore = code == 'unavailable';
    if (up != true) return;
    // रिले तक बात पहुँच गई = इंटरनेट है। Google Play चुप रहे तो "इंटरनेट नहीं" कहना ग़लत होगा
    if (code == 'network') _noStore = true;
    if (!playUp || code != 'ok' || _prices.isEmpty) {
      up = false;
      return;
    }
    packsUp = packsUp && kDoubtPacks.any((p) => priceOf(p.id) != null);
    comboUp = comboUp && packsUp;
  }

  Future<List<PlayBuy>> _look() async {
    final (code, all) = await play.purchases();
    if (code != 'ok') return const [];
    final l = [for (final b in all) if (b.plan.isNotEmpty && !_done.contains(b.token)) b];
    _cash = [for (final b in l) if (!b.paid) b];
    return _stuck = [for (final b in l) if (b.paid) b];
  }

  // ------------------------------------------------------------------ अटकी ख़रीद

  /// Google हर बार बताता है कि क्या लिया हुआ है, इसलिए ऐप सामने आते ही हमेशा पूछना है
  @override
  bool get hasOpen => true;
  @override
  bool pendingFor({required bool pack}) => super.pendingFor(pack: pack) || _stuck.any((b) => buysKind(b.plan, b.pack, pack: pack));
  @override
  bool get hasPending => super.hasPending || _stuck.isNotEmpty;
  @override
  String get pendingPaymentId => _stuck.firstOrNull?.id ?? super.pendingPaymentId;
  @override
  List<Map<String, Object?>> get pendingOrders => [
        ...super.pendingOrders,
        for (final b in [..._stuck, ..._cash])
          {'order_id': 'gp_${b.at}', 'plan': b.plan, if (b.pack.isNotEmpty) 'pack': b.pack, 'at': b.at, 'payment_id': b.id, 'store': 'play', 'rupees': _sum(b.plan, b.pack) ?? 0},
      ];

  @override
  Future<List<RzpResult>> recover({bool always = false}) async {
    reached = false;
    final out = <RzpResult>[];
    var told = false;
    for (final b in await _look()) {
      final r = await _confirm(b);
      told = told || r?.outcome != RzpOutcome.pending;
      if (r != null && r.outcome != RzpOutcome.pending) out.add(r);
    }
    if (always || super.hasOpen) out.addAll(await super.recover(always: always));
    reached = reached || told;
    if (out.isEmpty && _cash.isNotEmpty) out.add(RzpResult(RzpOutcome.waiting, plan: _cash.first.plan, pack: _cash.first.pack));
    return out;
  }

  /// रिले से पक्का करवाना। null = इस ख़रीद से यहाँ कुछ नहीं मिलना (पैसा लौट चुका, या दूसरे खाते की: उसी को मिल गई)
  Future<RzpResult?> _confirm(PlayBuy b) async {
    final (st, j) = await post('/play/verify', {'token': b.token, 'app_id': appId.replaceAll('-', '').toUpperCase(), 'id_token': await ident()});
    RzpResult? r;
    if (st == 200 && j['ok'] == true) {
      final plan = '${j['plan'] ?? b.plan}', lease = '${j['lease'] ?? ''}';
      if (!isDoubtPack(plan) && lease.isEmpty) return RzpResult(RzpOutcome.pending, paymentId: b.id, plan: plan);
      r = await grant(plan, j, b.id, pack: '${j['pack'] ?? ''}');
      // रिले भी यही करती है; दोनों में से जो पहले पहुँचे
      unawaited(play.consume(b.token));
    } else if (st == 402 && j['status'] == 'pending') {
      _stuck = [for (final x in _stuck) if (x.token != b.token) x];
      _cash = [for (final x in _cash) if (x.token != b.token) x, b];
      return RzpResult(RzpOutcome.waiting, plan: b.plan, pack: b.pack);
    } else if (st == 400) {
      r = RzpResult(RzpOutcome.verifyFailed, paymentId: b.id, plan: b.plan);
    } else if (st != 402 && st != 409) {
      return RzpResult(RzpOutcome.pending, paymentId: b.id, plan: b.plan);
    }
    _done.add(b.token);
    _stuck = [for (final x in _stuck) if (x.token != b.token) x];
    _cash = [for (final x in _cash) if (x.token != b.token) x];
    return r;
  }

  // ------------------------------------------------------------------ ख़रीद

  @override
  Future<RzpResult> buy(ProPlan plan, {String description = 'OPrep PRO', String? freeUntil, DoubtPack? pack}) => _buyPlay(plan.id, pack?.id ?? '', freeUntil, description);
  @override
  Future<RzpResult> buyPack(DoubtPack p, {String description = 'OPrep AI'}) => _buyPlay(p.id, '', null, description);

  Future<RzpResult> _buyPlay(String plan, String pack, String? freeUntil, String description) async {
    RzpResult say(RzpOutcome o) => RzpResult(o, plan: plan, pack: pack);
    bool same(RzpResult r) => [true, false].any((k) => r.has(pack: k) && buysKind(plan, pack, pack: k));
    RazorpayPay.busy = true;
    try {
      // पिछली ख़रीद अटकी हो तो पहले वही: दोबारा पैसा न कटे
      for (final r in await recover()) {
        if (r.outcome == RzpOutcome.ok && same(r)) return r;
      }
      if ([true, false].any((k) => buysKind(plan, pack, pack: k) && pendingFor(pack: k))) return RzpResult(RzpOutcome.pending, paymentId: pendingPaymentId, plan: plan);
      if (_sum(plan, pack) == null) return say(RzpOutcome.relayDown);
      final id = await ident();
      if (id.isEmpty) return say(RzpOutcome.network);
      final (st, o) = await post('/play/start', {'plan': plan, if (pack.isNotEmpty) 'pack': pack, 'app_id': appId.replaceAll('-', '').toUpperCase(), 'free_until': ?freeUntil, 'id_token': id});
      if (st == 409) return say(o['error'] == 'too_many' ? RzpOutcome.tooMany : RzpOutcome.otherPhone);
      if (st == 403 && o['error'] == 'pack_refunded') return say(RzpOutcome.packBlocked);
      if (st == 0) return say(RzpOutcome.network);
      final want = [kPlayIds[plan]!, if (pack.isNotEmpty) kPlayIds[pack]!];
      final got = [for (final x in o['products'] as List? ?? const []) '$x'];
      if (st != 200 || got.length != want.length || !want.every(got.contains)) return say(RzpOutcome.relayDown);
      final r = await play.buy(want, acct: '${o['acct']}', nonce: '${o['nonce']}', ucb: Flavor.playUcb && ucbUp);
      if (r.code == 'choice') return await _other(plan, pack, freeUntil, description, r.ext);
      for (final b in r.items) {
        if (b.plan.isEmpty) continue;
        if (!b.paid) {
          _cash = [..._cash, b];
          return say(RzpOutcome.waiting);
        }
        _stuck = [..._stuck, b];
        final x = await _confirm(b);
        if (x != null) return x;
      }
      // "रद्द" या "पहले से है" दिखा, पर ख़रीद हो चुकी हो सकती है: एक बार Google की सूची से पक्का
      for (final x in await recover()) {
        if (x.outcome == RzpOutcome.ok && same(x) || x.outcome == RzpOutcome.waiting && r.code == 'owned') return x;
      }
      if (hasPending) return RzpResult(RzpOutcome.pending, paymentId: pendingPaymentId, plan: plan);
      return say(switch (r.code) { 'cancelled' => RzpOutcome.cancelled, 'network' => RzpOutcome.network, 'unavailable' => RzpOutcome.noStore, _ => RzpOutcome.failed });
    } finally {
      RazorpayPay.busy = false;
    }
  }

  /// छात्र ने Google के पन्ने पर Razorpay चुना
  Future<RzpResult> _other(String plan, String pack, String? freeUntil, String description, String ext) async {
    final area = Flavor.playUcb && ext.isNotEmpty ? await askArea?.call() : null;
    if (area == null) return RzpResult(RzpOutcome.cancelled, plan: plan, pack: pack);
    return buyWith(plan, description, freeUntil, pack: pack, extra: {'store': 'play', 'ext_token': ext, 'area': area});
  }
}
