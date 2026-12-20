// असली Razorpay checkout (razorpay_flutter) — केवल Direct flavor से बुलाया जाता है (PremiumScreen में
// RazorpayProvider.available की जाँच के पीछे)। Play/constable build में यह फ़ंक्शन कभी नहीं चलता।
import 'dart:async';

import 'package:razorpay_flutter/razorpay_flutter.dart';

import 'payment.dart';

Future<RzpCheckoutResult> openRazorpayCheckout(Map<String, dynamic> options) {
  final done = Completer<RzpCheckoutResult>();
  final rzp = Razorpay();
  void finish(RzpCheckoutResult r) {
    if (done.isCompleted) return;
    done.complete(r);
    // listener के भीतर से हटाना सुरक्षित नहीं — अगली बारी में
    scheduleMicrotask(rzp.clear);
  }

  rzp.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse s) {
    finish(RzpCheckoutResult(RzpCheckoutStatus.success, paymentId: s.paymentId ?? '', orderId: s.orderId ?? '', signature: s.signature ?? ''));
  });
  rzp.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse f) {
    final st = switch (f.code) {
      Razorpay.PAYMENT_CANCELLED => RzpCheckoutStatus.cancelled,
      Razorpay.NETWORK_ERROR || Razorpay.TLS_ERROR => RzpCheckoutStatus.network,
      _ => RzpCheckoutStatus.failure,
    };
    finish(RzpCheckoutResult(st, message: f.message ?? ''));
  });
  // बाहरी wallet (Paytm आदि) — order-आधारित जाँच नहीं हो पाती, इसलिए विफल मानकर UPI-बैकअप
  rzp.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse w) => finish(const RzpCheckoutResult(RzpCheckoutStatus.failure, message: 'external_wallet')));
  // open() एक `async void` है — उसकी त्रुटि (जैसे PlatformException) यहीं पकड़ें, नहीं तो future कभी पूरा न होता
  runZonedGuarded(() => rzp.open(options), (e, _) => finish(RzpCheckoutResult(RzpCheckoutStatus.failure, message: '$e')));
  return done.future;
}
