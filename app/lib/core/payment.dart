// खंड H: प्रो ख़रीदने की साफ़ परत (PaymentProvider)। ऐप-ID और अनलॉक-कोड वाला तरीक़ा (premium.dart) जस का तस।
//
// ⚠ Play नीति: Play build (flavor oprep/constable) में UPI/Razorpay से कोई डिजिटल बिक्री नहीं — वहाँ केवल
//   Play Billing चल सकता है (अभी बना नहीं)। इसलिए [PaymentProviders.available] Play पर ख़ाली सूची देता है और
//   ताले-पन्ने पर कोई ख़रीद-बटन/UPI/कोड-खाना नहीं बनता।
// ⚠ कोई secret इस फ़ाइल में नहीं। Razorpay का सार्वजनिक key-id `--dart-define=RAZORPAY_KEY_ID` से (डिफ़ॉल्ट = सार्वजनिक
//   Test key-id); key-secret कभी ऐप में नहीं — order बनाना और भुगतान की पुष्टि VM पे-रिले (alfa_pay) का काम।
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'ai_teacher_api.dart' show AitHttp, defaultAitHttp;
import 'flavor.dart';
import 'version.dart';

/// सार्वजनिक key-id (secret नहीं), केवल तब काम आती है जब रिले अपनी key-id न भेजे। Test या Live का फ़ैसला यहाँ नहीं:
/// checkout रिले की key से खुलता है, इसलिए TEST का पाठ भी उसी से तय होता है ([RazorpayPay.testMode])।
const kRazorpayKeyId = String.fromEnvironment('RAZORPAY_KEY_ID', defaultValue: 'rzp_test_UEHc5uh0elMbaL');

/// पे-रिले का पता Drive की स्थिर फ़ाइल pay_url.json से (AI टीचर के ait_url.json जैसा; रिले हर tunnel-पते पर इसे बदलता है)
const kPayUrlFile = 'https://drive.google.com/uc?export=download&id=1hsnUbQasA7e7v-P7DNGINZjmOSsoR9za';

/// जाँच के लिए सीधा पता (`--dart-define=PAY_RELAY_BASE=https://…/pay`); ख़ाली = Drive वाली फ़ाइल
const kPayRelayBase = String.fromEnvironment('PAY_RELAY_BASE');

/// प्रो योजना (दाम निदेशक के तय: ₹50/माह, ₹250/6 माह, ₹500/साल, ₹1000 लाइफ़टाइम)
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

const kProPlans = [ProPlan('m1', 50, 1), ProPlan('m6', 250, 6), ProPlan('y1', 500, 12), ProPlan('life', 1000, 0)];

/// सुझाई योजना (कार्ड पर "सुझाव"; "सबसे ज़्यादा लिया जाता है" जैसा नकली दावा नहीं)
const kSuggestedPlan = 'y1';

/// ALFA का UPI (ai_teacher_recharge.dart वाला ही)
const kProUpiId = '8899582096@axl';
const kProUpiName = 'ALFA Academy';

/// एक भुगतान-प्रदाता
abstract class PaymentProvider {
  const PaymentProvider();

  /// 'upi_code' | 'razorpay' | 'play'
  String get id;

  /// इस build में चल सकता है? (false = ताले-पन्ने पर दिखे ही नहीं)
  bool get available;

  /// भुगतान के बाद अनलॉक-कोड डालना पड़ता है?
  bool get needsCode;

  /// भुगतान शुरू करने का पता (बाहरी ऐप/पन्ना) — null = यह प्रदाता अभी शुरू नहीं कर सकता
  Uri? startUri(ProPlan plan, String appId);
}

/// अभी का रास्ता: UPI ऐप (रकम + ऐप-ID पहले से भरे) → रसीद WhatsApp पर → ALFA अनलॉकर से कोड → ऐप में कोड। केवल Direct।
class UpiCodeProvider extends PaymentProvider {
  const UpiCodeProvider();
  @override
  String get id => 'upi_code';
  @override
  bool get available => Flavor.isDirect;
  @override
  bool get needsCode => true;
  @override
  Uri? startUri(ProPlan plan, String appId) => available
      ? Uri(scheme: 'upi', host: 'pay', queryParameters: {
          'pa': kProUpiId,
          'pn': kProUpiName,
          'am': '${plan.rupees}',
          'cu': 'INR',
          'tn': 'OPrep PRO ${plan.id} $appId',
        })
      : null;
}

/// Razorpay checkout (निदेशक 20 दिसं: "Razorpay का पूरा checkout इसी बिल्ड में, Test key से; UPI + अनलॉकर बैकअप रहे")।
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
  @override
  bool get needsCode => false;
  @override
  Uri? startUri(ProPlan plan, String appId) => null;
}

/// Play Billing — ढाँचा भर (Play पर पैसा लेने का एकमात्र वैध रास्ता; निदेशक का फ़ैसला बाकी, in_app_purchase नहीं जुड़ा)
class PlayBillingProvider extends PaymentProvider {
  const PlayBillingProvider();
  @override
  String get id => 'play';
  @override
  bool get available => false;
  @override
  bool get needsCode => false;
  @override
  Uri? startUri(ProPlan plan, String appId) => null;
}

class PaymentProviders {
  PaymentProviders._();
  static const all = <PaymentProvider>[UpiCodeProvider(), RazorpayProvider(), PlayBillingProvider()];

  /// इस build में दिखने लायक प्रदाता (Play/constable = ख़ाली → कोई ख़रीद-बटन नहीं)
  static List<PaymentProvider> get available => [for (final p in all) if (p.available) p];

  /// ख़रीद-बटन/कोड-खाना दिखे? (केवल Direct)
  static bool get canBuyInApp => Flavor.isDirect && available.isNotEmpty;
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
typedef RzpRedeemFn = Future<({bool ok, bool expired})> Function(String code);

enum RzpOutcome {
  /// PRO चालू (कोड लग गया)
  ok,
  cancelled,
  failed,
  network,

  /// पे-रिले बंद/कॉन्फ़िग नहीं — UPI + कोड से लें
  relayDown,

  /// भुगतान हुआ, पर कोड लेते समय नेटवर्क/Razorpay गड़बड़ — "फिर जाँचें" (भुगतान-ID फ़ोन में सहेजा)
  pending,

  /// रिले ने भुगतान नहीं माना — भुगतान-ID के साथ WhatsApp
  verifyFailed,

  /// कोड मिला पर इस फ़ोन पर नहीं लगा — कोड WhatsApp पर
  codeRejected,

  /// पन्ने पर TEST लिखा था पर रिले की key Live निकली — checkout नहीं खोला, छात्र को पहले बताना है कि पैसा कटेगा
  nowLive,
}

class RzpResult {
  const RzpResult(this.outcome, {this.code = '', this.exp = '', this.paymentId = ''});
  final RzpOutcome outcome;
  final String code, exp, paymentId;
}

/// YYMMDD → "DD-MM-20YY" / "लाइफ़टाइम"
String proExpText(String exp, [String lang = 'hi']) =>
    exp == '991231' ? (lang == 'en' ? 'Lifetime' : 'लाइफ़टाइम') : (exp.length == 6 ? '${exp.substring(4, 6)}-${exp.substring(2, 4)}-20${exp.substring(0, 2)}' : exp);

/// Razorpay से PRO: रिले से order → checkout → रिले से जाँच + कोड → मौजूदा अनलॉक-रास्ते (Premium.unlock) से लागू।
class RazorpayPay {
  RazorpayPay({required this.prefs, required this.appId, required this.checkout, required this.redeem, AitHttp? http}) : _http = http ?? defaultAitHttp;
  final SharedPreferences prefs;

  /// 8 अक्षर का ऐप-ID (बिना "-")
  final String appId;
  final RzpCheckoutFn checkout;
  final RzpRedeemFn redeem;
  final AitHttp _http;

  static const kBase = 'alfa_pay_base';
  static const kPending = 'alfa_pay_pending';

  String? base;

  /// रिले की key Test है? null = अभी पता नहीं। पता न हो तो "पैसा नहीं कटेगा" कभी न लिखें।
  bool? testMode;

  /// रिले से पूछना कि key Test है या Live (भुगतान-पन्ना खुलते ही)। गड़बड़ी पर [testMode] null रहता है।
  Future<void> probe() async {
    final b = base ?? await resolveBase();
    if (b == null) return;
    final r = await _http('GET', Uri.parse('$b/health'), const {'Accept': 'application/json'}, null, const Duration(seconds: 12));
    if (r.status != 200) return;
    try {
      final j = jsonDecode(r.body);
      if (j is Map && j['configured'] == true && j['test'] is bool) testMode = j['test'] as bool;
    } catch (_) {}
  }

  String get _app => appId.replaceAll('-', '').toUpperCase();

  Future<String?> resolveBase() async {
    if (kPayRelayBase.isNotEmpty) return base = kPayRelayBase;
    final r = await _http('GET', Uri.parse(kPayUrlFile), const {'Accept': 'application/json'}, null, const Duration(seconds: 12));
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
  Future<(int, Map)> _post(String path, Map<String, Object?> body) async {
    if (base == null && await resolveBase() == null) return (-1, const {});
    Future<(int, Map)> send() async {
      final r = await _http('POST', Uri.parse('$base$path'), {'Accept': 'application/json', 'X-App-Ver': appVersion}, jsonEncode(body), const Duration(seconds: 40));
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

  /// पिछली बार भुगतान हुआ पर कोड नहीं मिला?
  bool get hasPending => (prefs.getString(kPending) ?? '').isNotEmpty;

  String get pendingPaymentId {
    try {
      return '${(jsonDecode(prefs.getString(kPending) ?? '{}') as Map)['payment_id'] ?? ''}';
    } catch (_) {
      return '';
    }
  }

  /// [freeUntil] = आख़िरी फ़्री दिन (YYMMDD): रिले प्लान उसके बाद से गिनती है। पुरानी रिले इसे अनदेखा करे तो वही हिसाब
  /// कोड लगते समय फ़ोन में होता है ([creditFreeDays])।
  Future<RzpResult> buy(ProPlan plan, {String description = 'OPrep PRO', String? freeUntil}) async {
    if (hasPending) return resumePending();
    final (st, o) = await _post('/order', {'plan': plan.id, 'app_id': _app, 'free_until': ?(plan.lifetime ? null : freeUntil)});
    if (st == -1 || st == 503) return const RzpResult(RzpOutcome.relayDown);
    if (st == 0) return const RzpResult(RzpOutcome.network);
    final oid = '${o['order_id'] ?? ''}';
    if (st != 200 || !oid.startsWith('order_')) return RzpResult(st == 502 ? RzpOutcome.network : RzpOutcome.failed);
    // order उसी खाते का है जिसकी key से रिले ने बनाया — अलग हो तो रिले वाली (दोनों सार्वजनिक key-id)
    final sk = '${o['key_id'] ?? ''}';
    final key = sk.startsWith('rzp_') ? sk : kRazorpayKeyId;
    final saidTest = testMode == true;
    testMode = key.startsWith('rzp_test_');
    if (saidTest && testMode == false) return const RzpResult(RzpOutcome.nowLive);
    final r = await checkout({
      'key': key,
      'amount': o['amount'],
      'currency': 'INR',
      'order_id': oid,
      'name': 'ALFA Academy',
      'description': description,
      // कोई निजी डेटा नहीं (नाम/फ़ोन/ईमेल नहीं) — केवल ऐप-ID notes में
      'notes': {'app_id': _app, 'plan': plan.id},
      'theme': {'color': '#F2B632'},
      'retry': {'enabled': true, 'max_count': 2},
    });
    switch (r.status) {
      case RzpCheckoutStatus.cancelled:
        return const RzpResult(RzpOutcome.cancelled);
      case RzpCheckoutStatus.network:
        return const RzpResult(RzpOutcome.network);
      case RzpCheckoutStatus.failure:
        return const RzpResult(RzpOutcome.failed);
      case RzpCheckoutStatus.success:
        break;
    }
    final p = {'order_id': r.orderId.isEmpty ? oid : r.orderId, 'payment_id': r.paymentId, 'signature': r.signature, 'plan': plan.id};
    await prefs.setString(kPending, jsonEncode(p));
    return _verify(p);
  }

  Future<RzpResult> resumePending() async {
    Map<String, String> p;
    try {
      p = {for (final e in (jsonDecode(prefs.getString(kPending) ?? '') as Map).entries) '${e.key}': '${e.value}'};
    } catch (_) {
      await prefs.remove(kPending);
      return const RzpResult(RzpOutcome.failed);
    }
    return _verify(p);
  }

  Future<RzpResult> _verify(Map<String, String> p) async {
    final pid = p['payment_id'] ?? '';
    final (st, j) = await _post('/verify', {...p, 'app_id': _app});
    if (st <= 0 || st == 429 || st >= 500) return RzpResult(RzpOutcome.pending, paymentId: pid);
    final code = '${j['code'] ?? ''}';
    if (st != 200 || j['ok'] != true || code.isEmpty) {
      await prefs.remove(kPending);
      return RzpResult(RzpOutcome.verifyFailed, paymentId: pid);
    }
    await prefs.remove(kPending);
    final exp = '${j['exp'] ?? ''}';
    final u = await redeem(code);
    return RzpResult(u.ok ? RzpOutcome.ok : RzpOutcome.codeRejected, code: code, exp: exp, paymentId: pid);
  }
}
