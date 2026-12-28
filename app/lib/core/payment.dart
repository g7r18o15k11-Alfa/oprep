// खंड H: प्रो और AI टीचर के डाउट ख़रीदने की परत (PaymentProvider)।
// ★ निदेशक, 25 दिसं 2026: भुगतान केवल Razorpay से (UPI + रसीद + WhatsApp + कोड वाला रास्ता ऐप से हटा)। PRO और डाउट भुगतान
//   होते ही अपने-आप। पे-रिले PRO के लिए वही अनलॉक-कोड लौटाती है जो premium.dart जाँचता है; छात्र उसे कभी नहीं देखता।
//
// ⚠ Play नीति: Play Store वाले रूप में PRO और डाउट Google Play से बिकते हैं (play_pay.dart, [Flavor.playShop])। वहाँ Razorpay केवल
//   तब, जब छात्र Google के अपने पन्ने पर उसे चुने ([Flavor.playUcb], Console में कार्यक्रम से जुड़ने के बाद)। constable में कुछ नहीं बिकता।
// ⚠ कोई secret इस फ़ाइल में नहीं। Razorpay का सार्वजनिक key-id `--dart-define=RAZORPAY_KEY_ID` से (डिफ़ॉल्ट = सार्वजनिक
//   Test key-id); key-secret कभी ऐप में नहीं — order बनाना और भुगतान की पुष्टि VM पे-रिले (alfa_pay) का काम।
import 'dart:convert';

import 'package:flutter/foundation.dart' show protected;
import 'package:shared_preferences/shared_preferences.dart';

import 'ai_teacher_api.dart' show AitApi, AitHttp, AitResp;
import 'flavor.dart';
import 'premium.dart' show Premium;
import 'version.dart';

/// सार्वजनिक key-id (secret नहीं), केवल तब काम आती है जब रिले अपनी key-id न भेजे। Test या Live का फ़ैसला यहाँ नहीं:
/// checkout रिले की key से खुलता है, इसलिए TEST का पाठ भी उसी से तय होता है ([RazorpayPay.testMode])।
const kRazorpayKeyId = String.fromEnvironment('RAZORPAY_KEY_ID', defaultValue: 'rzp_test_UEHc5uh0elMbaL');

/// पे-रिले का पता Drive की स्थिर फ़ाइल pay_url.json से (AI टीचर के ait_url.json जैसा; रिले हर tunnel-पते पर इसे बदलता है)
const kPayUrlFile = 'https://drive.google.com/uc?export=download&id=1hsnUbQasA7e7v-P7DNGINZjmOSsoR9za';

/// जाँच के लिए सीधा पता (`--dart-define=PAY_RELAY_BASE=https://…/pay`); ख़ाली = Drive वाली फ़ाइल
const kPayRelayBase = String.fromEnvironment('PAY_RELAY_BASE');

/// प्रो योजना (दाम निदेशक के तय: ₹50/माह, ₹250/6 माह, ₹400/साल (25 दिसं 2026 से, पहले ₹500))
class ProPlan {
  const ProPlan(this.id, this.rupees, this.months);
  final String id;
  final int rupees;

  /// 0 = लाइफ़टाइम
  final int months;

  bool get lifetime => months == 0;

  /// ≈ प्रति माह (लाइफ़टाइम = null)
  int? get perMonth => lifetime ? null : (rupees / months).round();
}

/// बिकने वाले प्लान
const kProPlans = [ProPlan('m1', 50, 1), ProPlan('m6', 250, 6), ProPlan('y1', 400, 12)];

/// अब नहीं बिकते (निदेशक, 27 दिसं 2026: लाइफ़टाइम हटा)। जिसने लिया है उसका PRO, रसीद और अटका भुगतान चलते रहें, इसलिए नाम-दाम यहाँ हैं।
const kOldPlans = [ProPlan('life', 1000, 0)];

/// बिकता या पुराना प्लान; अनजान = null
ProPlan? proPlan(String id) => [...kProPlans, ...kOldPlans].where((p) => p.id == id).firstOrNull;

/// सुझाई योजना (कार्ड पर "सुझाव"; "सबसे ज़्यादा लिया जाता है" जैसा नकली दावा नहीं)
const kSuggestedPlan = 'y1';

/// AI टीचर के डाउट (30 दिन)। गिनती बदलनी हो तो तीन जगह एक साथ: यहाँ, AI-रिले (ait_v14.py, PACKS) और पे-रिले (pay/server.py, PACKS)।
class DoubtPack {
  const DoubtPack(this.rupees, this.doubts);
  final int rupees, doubts;
  String get id => 'd$rupees';
}

const kDoubtPacks = [DoubtPack(10, 20), DoubtPack(20, 40), DoubtPack(100, 220)];

/// एक चीज़ का दाम; ख़ाली = 0 (साथ में डाउट न लिए हों)
int planRupees(String plan) => plan.isEmpty ? 0 : isDoubtPack(plan) ? kDoubtPacks.firstWhere((p) => p.id == plan).rupees : proPlan(plan)!.rupees;
bool isDoubtPack(String id) => id.startsWith('d');

/// इस ख़रीद में [pack] की क़िस्म वाली चीज़ है? (true = डाउट, false = PRO)। एक भुगतान में दोनों हो सकते हैं: [plan] PRO, [extra] डाउट-पैक।
bool buysKind(String plan, String extra, {required bool pack}) => pack ? isDoubtPack(plan) || extra.isNotEmpty : !isDoubtPack(plan);

/// एक भुगतान-प्रदाता
abstract class PaymentProvider {
  const PaymentProvider();

  /// 'razorpay' | 'play'
  String get id;

  /// इस build में चल सकता है? (false = ताले-पन्ने पर दिखे ही नहीं)
  bool get available;
}

/// Razorpay checkout (निदेशक 20 दिसं: "Razorpay का पूरा checkout"; 25 दिसं से यही एक रास्ता)।
/// केवल Direct flavor। order और भुगतान-जाँच VM के पे-रिले (alfa_pay, oprep_redesign/razorpay_relay/) पर; key-secret और
/// अनलॉक-secret केवल वहाँ। ऐप में सिर्फ़ सार्वजनिक key-id। पूरा बहाव: [RazorpayPay]।
class RazorpayProvider extends PaymentProvider {
  const RazorpayProvider();

  /// बिल्ड में key-id है? (डिफ़ॉल्ट = सार्वजनिक Test key-id)
  static bool get configured => kRazorpayKeyId.isNotEmpty;
  @override
  String get id => 'razorpay';

  /// Play/constable पर कभी नहीं (Play नीति) — वहाँ checkout का कोई कॉल भी नहीं होता
  @override
  bool get available => Flavor.isDirect && configured;
}

/// Google Play से भुगतान (play_pay.dart), केवल Play Store वाले रूप में
class PlayBillingProvider extends PaymentProvider {
  const PlayBillingProvider();
  @override
  String get id => 'play';
  @override
  bool get available => Flavor.playShop;
}

class PaymentProviders {
  PaymentProviders._();
  static const all = <PaymentProvider>[RazorpayProvider(), PlayBillingProvider()];

  /// इस build में दिखने लायक प्रदाता (constable = ख़ाली → कोई ख़रीद-बटन नहीं)
  static List<PaymentProvider> get available => [for (final p in all) if (p.available) p];

  /// ख़रीद-बटन दिखे?
  static bool get canBuyInApp => available.isNotEmpty;
}

// ---------------------------------------------------------------------------------------------- Razorpay बहाव

/// checkout का नतीजा (razorpay_checkout.dart असली; टेस्ट नक़ली देते हैं)
enum RzpCheckoutStatus { success, cancelled, network, failure }

class RzpCheckoutResult {
  const RzpCheckoutResult(this.status, {this.paymentId = '', this.orderId = '', this.signature = '', this.message = ''});
  final RzpCheckoutStatus status;
  final String paymentId, orderId, signature, message;
}

typedef RzpCheckoutFn = Future<RzpCheckoutResult> Function(Map<String, dynamic> options);
/// रिले की पर्ची फ़ोन में लगाना ([Premium.apply])
typedef ProApplyFn = Future<bool> Function(String lease);

enum RzpOutcome {
  /// PRO चालू या डाउट जुड़े
  ok,
  cancelled,
  failed,
  network,

  /// पे-रिले बंद/कॉन्फ़िग नहीं: भुगतान शुरू ही नहीं हुआ, थोड़ी देर बाद
  relayDown,

  /// भुगतान हुआ, पर पुष्टि अभी बाकी (नेट/रिले) — ऐप ख़ुद फिर जाँचता है, बटन से भी
  pending,

  /// रिले ने भुगतान नहीं माना — भुगतान-ID दिखती है
  verifyFailed,

  /// भुगतान पक्का, पर PRO इस फ़ोन पर नहीं लगा (रिले और बिल्ड की चाबी अलग) — भुगतान-ID दिखती है
  codeRejected,

  /// यह खाता इस बीच दूसरे फ़ोन पर खुल गया: पैसा नहीं कटा (ऐप यहाँ से बाहर निकल रहा है)
  otherPhone,

  /// 24 घंटे में बहुत बार फ़ोन बदला गया: कल फिर
  tooMany,

  /// Google Play पर भुगतान शुरू हुआ, पूरा नहीं (दुकान पर नकद, धीमा UPI): पूरा होते ही चीज़ अपने-आप
  waiting,

  /// इस खाते या फ़ोन पर डाउट-पैक का पैसा लौट चुका है: नया पैक अभी नहीं (पैसा नहीं कटा)
  packBlocked,

  /// फ़ोन में Google Play का भुगतान नहीं खुलता (Play Store बंद या उसमें Google खाता नहीं)
  noStore,

  /// पन्ने पर TEST लिखा था पर रिले की key Live निकली — checkout नहीं खोला, छात्र को पहले बताना है कि पैसा कटेगा
  nowLive,
}

class RzpResult {
  const RzpResult(this.outcome, {this.exp = '', this.paymentId = '', this.plan = '', this.pack = '', this.added = 0, this.packWait = false});
  final RzpOutcome outcome;
  final String exp, paymentId, plan;

  /// PRO के साथ उसी भुगतान में लिया डाउट-पैक ('' = नहीं)
  final String pack;

  /// डाउट की गिनती (अकेला पैक या PRO के साथ)
  final int added;

  /// PRO चालू, पर साथ के डाउट AI-रिले में जुड़ने बाकी: पे-रिले ख़ुद जोड़ती है, ऐप को कुछ नहीं करना
  final bool packWait;

  /// PRO और डाउट, दोनों एक भुगतान में
  bool get both => pack.isNotEmpty;
  bool has({required bool pack}) => buysKind(plan, this.pack, pack: pack);
}

/// YYMMDD → "DD-MM-20YY" / "लाइफ़टाइम"
String proExpText(String exp, [String lang = 'hi']) =>
    exp == '991231' ? (lang == 'en' ? 'Lifetime' : 'लाइफ़टाइम') : (exp.length == 6 ? '${exp.substring(4, 6)}-${exp.substring(2, 4)}-20${exp.substring(0, 2)}' : exp);

/// Razorpay से PRO: रिले से order → checkout → रिले से जाँच + पर्ची → [Premium.apply]। ख़रीद Google खाते की होती है, इसलिए हर अनुरोध में
/// Firebase का पहचान-token जाता है; रिले उसे जाँचकर केवल खाते का निशान रखती है।
class RazorpayPay {
  RazorpayPay({required this.prefs, required this.appId, required this.checkout, required this.apply, AitHttp? http, String? viewKey, this._token})
      : _http = http ?? AitApi.defaultHttp,
        _key = viewKey;
  final SharedPreferences prefs;

  /// 8 अक्षर का ऐप-ID (बिना "-")
  final String appId;
  final RzpCheckoutFn checkout;
  final ProApplyFn apply;
  final AitHttp _http;
  final String? _key;
  final Future<String?> Function()? _token;

  /// इस फ़ोन की पहचान रिले के लिए ([Premium.payKey]): ऐप-ID रसीद पर छपी है, इसलिए अकेली उससे सूची नहीं मिलती
  String get viewKey => _key ?? Premium.instance.payKey;

  /// Google खाते का ताज़ा token; न मिले (नेट नहीं) तो ''
  @protected
  Future<String> ident() async {
    try {
      return await (_token ?? Premium.instance.idToken)?.call().timeout(const Duration(seconds: 15)) ?? '';
    } catch (_) {
      return '';
    }
  }

  static const kBase = 'alfa_pay_base';
  static const kPending = 'alfa_pay_pending';
  static const kLog = 'alfa_pay_log';

  String? base;

  /// रिले की key Test है? null = अभी पता नहीं। पता न हो तो "पैसा नहीं कटेगा" कभी न लिखें।
  bool? testMode;

  /// रिले डाउट-पैक बेचना जानती है? (पुरानी रिले नहीं)
  bool packsUp = false;

  /// रिले PRO को चालू तारीख़ के बाद से आगे बढ़ाना जानती है?
  bool extendUp = false;

  /// रिले PRO और डाउट एक भुगतान में लेना जानती है? (पुरानी नहीं: तब पन्ना एक बार में एक ही चीज़ चुनने देता है)
  bool comboUp = false;

  /// रिले Google Play की ख़रीद पक्की कर सकती है? / Play वाले ऐप में Razorpay का रास्ता खुला है?
  @protected
  bool playUp = false, ucbUp = false;

  // ------------------------------------------------------------------ दाम

  /// एक चीज़ का दाम (₹); null = अभी पता नहीं (Play में दाम Google से आता है, ऐप में लिखा नहीं)
  num? priceOf(String plan) => planRupees(plan);

  /// भुगतान Google Play से है?
  bool get store => false;

  /// भुगतान शुरू न हो सकने का कारण (पाठ की चाबी)
  String get downKey => 'rzp_down';

  /// पिछली पूछताछ में इंटरनेट था? (रिले बंद और नेट बंद के संदेश अलग हैं)
  bool netOk = true;

  /// रिले चालू है? null = अभी पूछा नहीं
  bool? up;

  /// रिले से पूछना कि key Test है या Live (भुगतान-पन्ना खुलते ही)। गड़बड़ी पर [testMode] null रहता है।
  Future<void> probe() async {
    up = false;
    final b = base ?? await resolveBase();
    if (b == null) return;
    Future<AitResp> ask(String b) => _http('GET', Uri.parse('$b/health'), const {'Accept': 'application/json'}, null, const Duration(seconds: 12));
    var r = await ask(b);
    if (r.status != 200) {
      // पता बदल चुका हो सकता है (tunnel restart)
      final n = await resolveBase();
      if (n == null || n == b) return;
      r = await ask(n);
      if (r.status != 200) return;
    }
    netOk = true;
    try {
      final j = jsonDecode(r.body);
      if (j is Map && j['configured'] == true && j['acct'] == true && j['test'] is bool) {
        testMode = j['test'] as bool;
        packsUp = j['ai_packs'] == true;
        _histUp = j['history'] == true;
        extendUp = j['extend'] == true;
        comboUp = packsUp && j['combo'] == true;
        playUp = j['play'] == true;
        ucbUp = j['ucb'] == true;
        up = true;
      }
    } catch (_) {}
  }

  String get _app => appId.replaceAll('-', '').toUpperCase();

  Future<String?> resolveBase() async {
    if (kPayRelayBase.isNotEmpty) return base = kPayRelayBase;
    final r = await _http('GET', Uri.parse(kPayUrlFile), const {'Accept': 'application/json'}, null, const Duration(seconds: 12));
    netOk = r.status != 0;
    if (r.status == 200) {
      try {
        final j = jsonDecode(r.body);
        if (j is Map) {
          final b = '${j['base'] ?? ''}'.trim();
          if (!b.startsWith('https://')) return base = null;
          base = b.endsWith('/') ? b.substring(0, b.length - 1) : b;
          await prefs.setString(kBase, base!);
          return base;
        }
      } catch (_) {}
    }
    final saved = prefs.getString(kBase) ?? '';
    return base = saved.isEmpty ? null : saved;
  }

  /// (status, json); status -1 = रिले का पता नहीं, 0 = नेटवर्क
  @protected
  Future<(int, Map)> post(String path, Map<String, Object?> body) async {
    if (base == null && await resolveBase() == null) return (-1, const {});
    Future<(int, Map)> send() async {
      final r = await _http('POST', Uri.parse('$base$path'), {'Accept': 'application/json', 'X-App-Ver': appVersion, 'X-Pay-Key': viewKey}, jsonEncode(body), const Duration(seconds: 40));
      Map j = const {};
      try {
        final d = jsonDecode(r.body);
        if (d is Map) j = d;
      } catch (_) {}
      return (r.status, j);
    }

    var r = await send();
    if (r.$1 == 0) {
      // पता बदला हो सकता है (tunnel restart) — Drive फिर पढ़कर एक बार और
      if (await resolveBase() == null) return (-1, const {});
      r = await send();
    }
    return r;
  }

  // ------------------------------------------------------------------ फ़ोन में सहेजे order (checkout खुलने से पहले से)

  /// {order_id, plan, pack?, at, payment_id?, signature?, bad?}। checkout से पहले लिखा जाता है, इसलिए भुगतान के बीच ऐप बंद हो
  /// तब भी अगली बार पता रहे कि रिले से पूछना है।
  List<Map<String, Object?>> _open() {
    final raw = prefs.getString(kPending) ?? '';
    if (raw.isEmpty) return [];
    try {
      final j = jsonDecode(raw);
      // 0.5.7 में एक ही भुगतान रहता था (Map)
      return [for (final x in j is List ? j : [j]) if (x is Map && '${x['order_id'] ?? ''}'.isNotEmpty) x.cast<String, Object?>()];
    } catch (_) {
      return [];
    }
  }

  Future<void> _save(List<Map<String, Object?>> l) => l.isEmpty ? prefs.remove(kPending) : prefs.setString(kPending, jsonEncode(l));
  Future<void> _put(Map<String, Object?> r) => _save([for (final x in _open()) if (x['order_id'] != r['order_id']) x, r]);
  Future<void> _drop(Object? oid) => _save([for (final x in _open()) if (x['order_id'] != oid) x]);
  static bool _paidRec(Map x) => '${x['payment_id'] ?? ''}'.isNotEmpty && x['bad'] != true;

  /// कोई order जिसका नतीजा अभी पक्का नहीं (ऐप खुलते ही [recover])
  bool get hasOpen => _open().isNotEmpty;

  static String _packOf(Map x) => '${x['pack'] ?? ''}';

  /// पैसा कट चुका, चीज़ नहीं मिली ([pack] = डाउट-पैक, वरना PRO)
  bool pendingFor({required bool pack}) => _open().any((x) => _paidRec(x) && buysKind('${x['plan']}', _packOf(x), pack: pack));
  bool get hasPending => _open().any(_paidRec);

  /// पैसा कट चुके पर पुष्टि बाकी वाले order: {order_id, plan, pack?, at, payment_id}
  List<Map<String, Object?>> get pendingOrders => _open().where((x) => '${x['payment_id'] ?? ''}'.isNotEmpty).toList();
  String get pendingPaymentId => '${_open().where(_paidRec).firstOrNull?['payment_id'] ?? ''}';

  // ------------------------------------------------------------------ ख़रीद

  /// [freeUntil] = आख़िरी फ़्री दिन (YYMMDD): रिले प्लान उसके बाद से गिनती है।
  /// [pack] = साथ में डाउट भी, उसी एक भुगतान में ([comboUp] होने पर ही)
  Future<RzpResult> buy(ProPlan plan, {String description = 'OPrep PRO', String? freeUntil, DoubtPack? pack}) =>
      buyWith(plan.id, description, plan.lifetime ? null : freeUntil, pack: pack?.id ?? '');

  /// AI टीचर के डाउट: रिले भुगतान पक्का करके ख़ुद AI-रिले में जोड़ती है (एक भुगतान = एक बार)
  Future<RzpResult> buyPack(DoubtPack p, {String description = 'OPrep AI'}) => buyWith(p.id, description, null);

  /// इस फ़ोन से हुए भुगतान, नए पहले ("मेरे भुगतान"): {at, plan, payment_id, exp | added} (साथ लिए हों तो pack और दोनों)
  List<Map<String, Object?>> get history {
    try {
      return [for (final x in jsonDecode(prefs.getString(kLog) ?? '[]') as List) if (x is Map) x.cast<String, Object?>()];
    } catch (_) {
      return const [];
    }
  }

  bool _histUp = false;

  /// रिले के पास इस फ़ोन के सारे भुगतान (ऐप दोबारा डालने पर भी मिलते हैं), नए पहले: {order_id, at, plan, amount (पैसे में),
  /// state: paid | wait (पुष्टि बाकी) | open (कोशिश हुई, पैसा नहीं आया), payment_id, exp | added; साथ लिए हों तो दोनों और pack, pack_amount, pack_wait?}। null = रिले चुप या पुरानी; तब [history]।
  Future<List<Map<String, Object?>>?> fetchHistory() async {
    if (!_histUp) return null;
    final (st, j) = await post('/history', {'app_id': _app, 'id_token': await ident()});
    final l = j['items'];
    if (st != 200 || l is! List) return null;
    return [for (final x in l) if (x is Map) x.cast<String, Object?>()];
  }

  /// [history] की पंक्ति में और क्या लिखना है
  @protected
  Map<String, Object?> logExtra(RzpResult r) => const {};

  Future<void> _log(RzpResult r) async {
    final h = history;
    if (r.paymentId.isEmpty || h.any((x) => x['payment_id'] == r.paymentId)) return;
    final row = {'at': DateTime.now().millisecondsSinceEpoch, 'plan': r.plan, 'payment_id': r.paymentId, if (!isDoubtPack(r.plan)) 'exp': r.exp, if (r.both) 'pack': r.pack, if (r.added > 0) 'added': r.added, ...logExtra(r)};
    await prefs.setString(kLog, jsonEncode([row, ...h.take(49)]));
  }

  /// भुगतान-पन्ना खुला है? तब ऐप के लौटने पर पीछे वाली जाँच न चले (वही काम यहाँ होता है)
  static bool busy = false;

  /// [extra] = order के साथ रिले को और क्या भेजना है (Play वाले ऐप में Google का token)
  @protected
  Future<RzpResult> buyWith(String plan, String description, String? freeUntil, {String pack = '', Map<String, Object?> extra = const {}}) async {
    // इस ख़रीद की कोई भी चीज़ पिछले अटके भुगतान में है?
    bool same(RzpResult r) => [true, false].any((k) => r.has(pack: k) && buysKind(plan, pack, pack: k));
    busy = true;
    try {
      // पिछला भुगतान अटका हो तो पहले वही: दोबारा पैसा न कटे
      if (hasOpen) {
        for (final r in await recover()) {
          if (r.outcome == RzpOutcome.ok && same(r)) return r;
        }
        if ([true, false].any((k) => buysKind(plan, pack, pack: k) && pendingFor(pack: k))) return RzpResult(RzpOutcome.pending, paymentId: pendingPaymentId, plan: plan);
      }
      final id = await ident();
      if (id.isEmpty) return RzpResult(RzpOutcome.network, plan: plan);
      final (st, o) = await post('/order', {'plan': plan, if (pack.isNotEmpty) 'pack': pack, 'app_id': _app, 'free_until': ?freeUntil, 'id_token': id, ...extra});
      if (st == 409) return RzpResult(o['error'] == 'too_many' ? RzpOutcome.tooMany : RzpOutcome.otherPhone, plan: plan);
      if (st == 0) return RzpResult(RzpOutcome.network, plan: plan);
      final oid = '${o['order_id'] ?? ''}';
      // 503 = रिले/AI-रिले बंद · 502 = Razorpay बंद · 429 = बहुत जल्दी-जल्दी · 400 = पैक न जानने वाली पुरानी रिले
      if (st != 200 || !oid.startsWith('order_')) return RzpResult(RzpOutcome.relayDown, plan: plan);
      // स्क्रीन पर लिखी और कटने वाली रकम हमेशा एक: रिले का जोड़ा दाम अलग हो (या वह साथ वाला पैक न जाने) तो checkout खुलता ही नहीं
      if (o['amount'] != ((priceOf(plan) ?? 0) + (pack.isEmpty ? 0 : priceOf(pack) ?? 0)) * 100) return RzpResult(RzpOutcome.relayDown, plan: plan);
      // order उसी खाते का है जिसकी key से रिले ने बनाया — अलग हो तो रिले वाली (दोनों सार्वजनिक key-id)
      final sk = '${o['key_id'] ?? ''}';
      final key = sk.startsWith('rzp_') ? sk : kRazorpayKeyId;
      final saidTest = testMode == true;
      testMode = key.startsWith('rzp_test_');
      if (saidTest && testMode == false) return RzpResult(RzpOutcome.nowLive, plan: plan);
      final rec = <String, Object?>{'order_id': oid, 'plan': plan, if (pack.isNotEmpty) 'pack': pack, 'at': DateTime.now().millisecondsSinceEpoch};
      await _put(rec);
      final r = await checkout({
        'key': key,
        'amount': o['amount'],
        'currency': 'INR',
        'order_id': oid,
        'name': 'ALFA Academy',
        'description': description,
        // कोई निजी डेटा नहीं (नाम/फ़ोन/ईमेल नहीं) — केवल ऐप-ID notes में
        'notes': {'app_id': _app, 'plan': plan, if (pack.isNotEmpty) 'pack': pack},
        'theme': {'color': '#F2B632'},
        'retry': {'enabled': true, 'max_count': 2},
      });
      if (r.status == RzpCheckoutStatus.success) {
        rec.addAll({'payment_id': r.paymentId, 'signature': r.signature});
        await _put(rec);
        return await _verify(rec);
      }
      // रद्द/विफल दिखा, पर पैसा कट चुका हो सकता है (UPI ऐप से लौटते समय) → एक बार रिले से पक्का
      for (final x in await recover()) {
        if (x.outcome == RzpOutcome.ok && same(x)) return x;
      }
      return RzpResult(
          switch (r.status) {
            RzpCheckoutStatus.cancelled => RzpOutcome.cancelled,
            RzpCheckoutStatus.network => RzpOutcome.network,
            _ => RzpOutcome.failed,
          },
          plan: plan);
    } finally {
      busy = false;
    }
  }

  @protected
  Future<RzpResult> grant(String plan, Map j, String pid, {String pack = ''}) async {
    final added = (j['added'] as num?)?.toInt() ?? 0;
    if (isDoubtPack(plan)) {
      final r = RzpResult(RzpOutcome.ok, plan: plan, paymentId: pid, added: added);
      await _log(r);
      return r;
    }
    final ok = await apply('${j['lease'] ?? ''}');
    final r = RzpResult(ok ? RzpOutcome.ok : RzpOutcome.codeRejected, exp: '${j['exp'] ?? ''}', paymentId: pid, plan: plan, pack: pack, added: added, packWait: pack.isNotEmpty && (j['pack_wait'] == true || added == 0));
    await _log(r);
    return r;
  }

  Future<RzpResult> _verify(Map<String, Object?> rec) async {
    final pid = '${rec['payment_id']}', plan = '${rec['plan']}';
    final (st, j) = await post('/verify', {'order_id': rec['order_id'], 'payment_id': pid, 'signature': rec['signature'], 'plan': plan, 'app_id': _app, 'id_token': await ident()});
    if (st <= 0 || st == 429 || st >= 500) return RzpResult(RzpOutcome.pending, paymentId: pid, plan: plan);
    // भुगतान पक्का और खाते में दर्ज, पर खाते की पहचान इस पल नहीं हो पाई: पर्ची अगली जाँच में आएगी
    if (st == 200 && j['ok'] == true && !isDoubtPack(plan) && j['login'] != null) return RzpResult(RzpOutcome.pending, paymentId: pid, plan: plan);
    if (st == 200 && j['ok'] == true && (isDoubtPack(plan) || '${j['lease'] ?? ''}'.isNotEmpty)) {
      final r = await grant(plan, j, pid, pack: _packOf(rec));
      await _drop(rec['order_id']);
      return r;
    }
    // हस्ताक्षर न मिले तो भी असली सच Razorpay के पास है
    for (final x in await _status()) {
      if (x.outcome == RzpOutcome.ok && x.plan == plan) return x;
    }
    if (_open().any((x) => x['order_id'] == rec['order_id'])) await _put({...rec, 'bad': true});
    return RzpResult(RzpOutcome.verifyFailed, paymentId: pid, plan: plan);
  }

  // ------------------------------------------------------------------ अटका भुगतान: ख़ुद जाँच

  /// ऐप खुलते ही, नेट लौटने पर, और "भुगतान की स्थिति जाँचें" पर। पैसा कट चुका हो तो PRO/डाउट यहीं मिलते हैं।
  /// [always] = फ़ोन में कोई order न हो तब भी पूछो (ऐप दोबारा डाला गया: चालू PRO लौट आए)।
  /// ख़ाली सूची = नया कुछ नहीं; [reached] बताता है कि रिले तक बात पहुँची या नहीं।
  Future<List<RzpResult>> recover({bool always = false}) async {
    reached = false;
    final out = <RzpResult>[];
    for (final x in _open().where(_paidRec).toList()) {
      final r = await _verify(x);
      if (r.outcome != RzpOutcome.pending) {
        reached = true;
        out.add(r);
      }
    }
    if (always || _open().any((x) => !_paidRec(x))) out.addAll(await _status());
    return out;
  }

  bool reached = false;

  Future<List<RzpResult>> _status() async {
    final (st, j) = await post('/status', {'app_id': _app, 'id_token': await ident()});
    if (st != 200 || j['orders'] is! Map) return const [];
    reached = true;
    final orders = j['orders'] as Map, lease = '${j['lease'] ?? ''}';
    final out = <RzpResult>[];
    var pro = false;
    for (final x in _open()) {
      final plan = '${x['plan']}', o = orders[x['order_id']];
      final state = o is Map ? o['state'] : null;
      if (state == 'paid' && (isDoubtPack(plan) || lease.isNotEmpty)) {
        out.add(await grant(plan, isDoubtPack(plan) ? o as Map : {...j, for (final k in const ['added', 'pack_wait']) k: ?(o as Map)[k]}, '${x['payment_id'] ?? ''}', pack: _packOf(x)));
        pro = pro || !isDoubtPack(plan);
        await _drop(x['order_id']);
      } else if (state == 'none' && !_paidRec(x) || DateTime.now().millisecondsSinceEpoch - ((x['at'] as num?) ?? 0) > const Duration(days: 3).inMilliseconds && !_paidRec(x)) {
        await _drop(x['order_id']);
      }
    }
    // फ़ोन को order याद नहीं (ऐप दोबारा डाला गया), पर रिले के पास चालू PRO है
    if (!pro && lease.isNotEmpty) out.add(await grant('${j['plan']}', j, ''));
    return out;
  }

  // ------------------------------------------------------------------ खाता: एक समय में एक फ़ोन

  /// रिले से पूछो कि यह खाता इस फ़ोन पर चालू है या नहीं, और PRO की ताज़ा पर्ची लाओ। [apply] यहीं हो जाता है।
  Future<ProSeat> me() async {
    final id = await ident();
    if (id.isEmpty) return ProSeat.unknown;
    return _seat(await post('/me', {'app_id': _app, 'id_token': id}));
  }

  Future<ProSeat> _seat((int, Map) r) async {
    final (st, j) = r;
    if (st == 409) return j['error'] == 'too_many' ? ProSeat.tooMany : ProSeat.other;
    if (st != 200 || j['ok'] != true) return ProSeat.unknown;
    final lease = '${j['lease'] ?? ''}';
    if (lease.isEmpty) return ProSeat.free;
    return await apply(lease) ? ProSeat.pro : ProSeat.unknown;
  }

  /// अकादमी का दिया PRO-कोड (अनलॉकर, "PA-261227-1-…"): रिले जाँचती है, एक ही बार चलता है, इसी खाते में PRO खुलता है।
  /// null = खुल गया; वरना कारण: bad | used | expired | other | many | net
  Future<String?> redeemCode(String code, {String? freeUntil}) async {
    final id = await ident();
    if (id.isEmpty) return 'net';
    final r = await post('/code', {'app_id': _app, 'id_token': id, 'code': code, 'free_until': ?freeUntil});
    if (r.$1 == 200 && r.$2['ok'] != true) return '${r.$2['reason'] ?? 'bad'}';
    return switch (await _seat(r)) { ProSeat.pro => null, ProSeat.other => 'other', ProSeat.tooMany => 'many', _ => 'net' };
  }
}

/// [RazorpayPay.me] का जवाब: pro = PRO चालू (पर्ची लग गई), free = चालू PRO नहीं, other = खाता दूसरे फ़ोन पर चालू,
/// tooMany = 24 घंटे में बहुत बार फ़ोन बदला, unknown = पता नहीं चला (नेट/रिले)
enum ProSeat { pro, free, other, tooMany, unknown }
