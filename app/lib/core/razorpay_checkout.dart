// असली Razorpay checkout — अपना छोटा MethodChannel पुल "oprep/razorpay" (कोई pub plugin नहीं)।
// Android का पुल केवल Direct flavor में असली है (android/app/src/direct/…/PayBridge.kt, Razorpay SDK
// `directImplementation`); Play (src/oprep) और constable (src/constable) में उसी नाम की खाली क्लास "unavailable"
// लौटाती है — Play AAB में Razorpay SDK आता ही नहीं। Dart यहाँ भी Flavor.isDirect जाँचता है: Play/constable पर
// channel कभी नहीं बुलाया जाता। PremiumScreen इसे RazorpayProvider.available के पीछे ही बुलाता है।
import 'package:flutter/services.dart';

import 'flavor.dart';
import 'payment.dart';

const kRazorpayChannel = MethodChannel('oprep/razorpay');

/// native पुल का जवाब → [RzpCheckoutResult] (PayBridge.kt का प्रोटोकॉल)
RzpCheckoutResult rzpResultFromChannel(Map<Object?, Object?>? m) {
  String s(String k) => '${m?[k] ?? ''}';
  switch (s('type')) {
    case 'success':
      return RzpCheckoutResult(RzpCheckoutStatus.success, paymentId: s('payment_id'), orderId: s('order_id'), signature: s('signature'));
    case 'error':
      final st = switch (s('code')) {
        'cancelled' => RzpCheckoutStatus.cancelled,
        'network' || 'tls' => RzpCheckoutStatus.network,
        _ => RzpCheckoutStatus.failure,
      };
      return RzpCheckoutResult(st, message: s('message'));
    // बाहरी wallet (Paytm आदि) — order-आधारित जाँच नहीं हो पाती, इसलिए विफल मानकर UPI-बैकअप
    case 'wallet':
      return const RzpCheckoutResult(RzpCheckoutStatus.failure, message: 'external_wallet');
    case 'unavailable':
      return const RzpCheckoutResult(RzpCheckoutStatus.failure, message: 'unavailable');
    default:
      return RzpCheckoutResult(RzpCheckoutStatus.failure, message: 'bad_reply:${s('type')}');
  }
}

/// [RzpCheckoutFn] वाला सार्वजनिक रूप वही (payment.dart / premium_gate.dart अपरिवर्तित)।
/// [channel] और [direct] केवल टेस्ट के लिए।
Future<RzpCheckoutResult> openRazorpayCheckout(Map<String, dynamic> options, {MethodChannel channel = kRazorpayChannel, bool? direct}) async {
  if (!(direct ?? Flavor.isDirect)) return const RzpCheckoutResult(RzpCheckoutStatus.failure, message: 'unavailable');
  try {
    return rzpResultFromChannel(await channel.invokeMethod<Map<Object?, Object?>>('open', options));
  } on PlatformException catch (e) {
    return RzpCheckoutResult(RzpCheckoutStatus.failure, message: e.message ?? e.code);
  } on MissingPluginException {
    return const RzpCheckoutResult(RzpCheckoutStatus.failure, message: 'unavailable');
  }
}
