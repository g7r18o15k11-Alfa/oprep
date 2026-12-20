// खंड H: प्रो ख़रीदने की साफ़ परत (PaymentProvider)। ऐप-ID और अनलॉक-कोड वाला तरीक़ा (premium.dart) जस का तस।
//
// ⚠ Play नीति: Play build (flavor oprep/constable) में UPI/Razorpay से कोई डिजिटल बिक्री नहीं — वहाँ केवल
//   Play Billing चल सकता है (अभी बना नहीं)। इसलिए [PaymentProviders.available] Play पर ख़ाली सूची देता है और
//   ताले-पन्ने पर कोई ख़रीद-बटन/UPI/कोड-खाना नहीं बनता।
// ⚠ कोई key/secret इस फ़ाइल में नहीं। Razorpay का सार्वजनिक key-id भी बिल्ड-समय `--dart-define` से ही आएगा;
//   key-secret कभी ऐप में नहीं (order बनाना और भुगतान की पुष्टि सर्वर/Cloud Function का काम)।
import 'flavor.dart';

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

/// Razorpay — ढाँचा भर (निदेशक: "Razorpay भी लगाएँगे")। अभी बंद।
/// TODO(razorpay): 1) Razorpay खाता + KYC; 2) सार्वजनिक key-id बिल्ड में `--dart-define=RAZORPAY_KEY_ID=rzp_live_…`
///   (key-secret कभी ऐप में नहीं); 3) सर्वर (Cloud Function/रिले) order बनाए और webhook से भुगतान जाँचकर उसी
///   ऐप-ID का अनलॉक-कोड लौटाए (कोड-सूत्र premium.dart वाला ही, secret सर्वर पर); 4) केवल Direct flavor; 5) तब
///   `available` में `_keyId.isNotEmpty` के साथ असली जाँच और Checkout/पन्ना — नई dependency निदेशक की हाँ के बाद।
class RazorpayProvider extends PaymentProvider {
  const RazorpayProvider();
  static const _keyId = String.fromEnvironment('RAZORPAY_KEY_ID');

  /// बिल्ड में key-id दिया गया? (अभी केवल जानकारी; चालू करने का फ़ैसला ऊपर के TODO के बाद)
  static bool get configured => _keyId.isNotEmpty;
  @override
  String get id => 'razorpay';

  /// अभी हमेशा बंद। चालू करते समय: `Flavor.isDirect && configured && <सर्वर तैयार>`
  @override
  bool get available => false;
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
