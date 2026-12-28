// RZP2_flavor_isolation: Razorpay अब pub plugin नहीं, अपना MethodChannel "oprep/razorpay" (android/app/src/direct/
// PayBridge.kt)। यहाँ नक़ली native handler से Dart-पक्ष का प्रोटोकॉल जाँचा जाता है; Play/constable पर channel कभी न बुले।
// पुराने कोड पर fail: openRazorpayCheckout razorpay_flutter का Razorpay() बनाता था, यह channel/`direct`/
// rzpResultFromChannel थे ही नहीं।
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/payment.dart';
import 'package:oprep/core/razorpay_checkout.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  void fake(Object? Function(MethodCall c) reply) {
    calls = [];
    messenger.setMockMethodCallHandler(kRazorpayChannel, (c) async {
      calls.add(c);
      return reply(c);
    });
  }

  tearDown(() {
    messenger.setMockMethodCallHandler(kRazorpayChannel, null);
    Flavor.debugOverride = null;
  });

  const opts = <String, dynamic>{
    'key': 'rzp_test_x',
    'amount': 9900,
    'currency': 'INR',
    'order_id': 'order_ABC',
    'notes': {'app_id': 'ABCDEFGH', 'plan': 'm1'},
    'retry': {'enabled': true, 'max_count': 2},
  };

  test('Direct: open → success में payment/order/signature लौटते हैं; options जस के तस native तक', () async {
    fake((_) => {'type': 'success', 'payment_id': 'pay_1', 'order_id': 'order_ABC', 'signature': 'sig'});
    final r = await openRazorpayCheckout(opts, direct: true);
    expect(r.status, RzpCheckoutStatus.success);
    expect([r.paymentId, r.orderId, r.signature], ['pay_1', 'order_ABC', 'sig']);
    expect(calls.single.method, 'open');
    expect(calls.single.arguments, opts);
  });

  test('Direct: त्रुटि-कोड → स्थिति (रद्द / नेटवर्क / TLS / अन्य / wallet / busy)', () async {
    for (final (reply, st) in [
      ({'type': 'error', 'code': 'cancelled', 'message': 'x'}, RzpCheckoutStatus.cancelled),
      ({'type': 'error', 'code': 'network'}, RzpCheckoutStatus.network),
      ({'type': 'error', 'code': 'tls'}, RzpCheckoutStatus.network),
      ({'type': 'error', 'code': 'invalid'}, RzpCheckoutStatus.failure),
      ({'type': 'error', 'code': 'busy'}, RzpCheckoutStatus.failure),
      ({'type': 'wallet', 'wallet': 'paytm'}, RzpCheckoutStatus.failure),
      ({'type': 'unavailable'}, RzpCheckoutStatus.failure),
      (<String, Object>{}, RzpCheckoutStatus.failure),
    ]) {
      fake((_) => reply);
      expect((await openRazorpayCheckout(opts, direct: true)).status, st, reason: '$reply');
    }
    fake((_) => {'type': 'error', 'code': 'failure', 'message': 'Card declined'});
    expect((await openRazorpayCheckout(opts, direct: true)).message, 'Card declined');
  });

  test('Direct: native त्रुटि / पुल न हो / null → विफल (future अटकता नहीं)', () async {
    fake((_) => throw PlatformException(code: 'boom', message: 'bad'));
    expect((await openRazorpayCheckout(opts, direct: true)).status, RzpCheckoutStatus.failure);
    messenger.setMockMethodCallHandler(kRazorpayChannel, null); // MissingPluginException
    expect((await openRazorpayCheckout(opts, direct: true)).message, 'unavailable');
    fake((_) => null);
    expect((await openRazorpayCheckout(opts, direct: true)).status, RzpCheckoutStatus.failure);
  });

  test('Play / constable: channel कभी नहीं बुलाया जाता', () async {
    for (final f in [Flavor.oprep, Flavor.constable]) {
      Flavor.debugOverride = f;
      fake((_) => {'type': 'success', 'payment_id': 'pay_1'});
      final r = await openRazorpayCheckout(opts);
      expect(r.status, RzpCheckoutStatus.failure, reason: f);
      expect(calls, isEmpty, reason: f);
    }
    Flavor.debugOverride = Flavor.direct;
    fake((_) => {'type': 'success', 'payment_id': 'pay_1'});
    expect((await openRazorpayCheckout(opts)).status, RzpCheckoutStatus.success);
  });

  test('बिल्ड-ढाँचा: Razorpay का SDK केवल Direct में (Play में बंद स्विच के पीछे); Google Play Billing केवल Play में', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('"directImplementation"("com.razorpay:checkout:'));
    expect(gradle, contains('val playUcb = providers.gradleProperty("oprepUcb").orNull == "true"'));
    for (final l in gradle.split('\n').where((l) => l.contains('com.razorpay:') && !l.contains('"directImplementation"'))) {
      expect(l.trim(), startsWith('if (playUcb) "oprepImplementation"('), reason: 'स्विच के बिना Play में Razorpay नहीं');
    }
    expect([for (final l in gradle.split('\n')) if (l.contains('com.android.billingclient')) l.trim().split('(').first], ['"oprepImplementation"']);
    expect(gradle, contains('getByName("oprep").kotlin.srcDir(if (playUcb) "src/rzp/kotlin" else "src/norzp/kotlin")'));
    expect(gradle, contains('getByName("constable").kotlin.srcDir("src/norzp/kotlin")'));
    expect(File('android/gradle.properties').readAsStringSync(), isNot(contains('oprepUcb')));
    expect(File('pubspec.yaml').readAsStringSync(), isNot(contains('razorpay_flutter')));
    expect(File('android/app/src/main/AndroidManifest.xml').readAsStringSync(), isNot(contains('android.permission.NFC')));
    expect(File('android/app/src/direct/AndroidManifest.xml').readAsStringSync(), contains('android.permission.NFC" tools:node="remove"'));
    const k = 'kotlin/com/alfaacademy/oprep';
    String src(String f) => File('android/app/src/$f.kt').readAsStringSync();
    expect(src('rzp/$k/RzpBridge'), contains('import com.razorpay.Checkout'));
    final stub = src('norzp/$k/RzpBridge');
    expect(stub, allOf(isNot(contains('com.razorpay')), contains('"oprep/razorpay"'), contains('"unavailable"')));
    for (final f in ['direct', 'constable']) {
      expect(src('$f/$k/PayBridge'), contains('typealias PayBridge = RzpBridge'), reason: f);
    }
    expect(src('oprep/$k/PayBridge'), allOf(contains('RzpBridge(activity)'), contains('PlayBilling(activity)'), isNot(contains('com.razorpay'))));
    expect(src('oprep/$k/PlayBilling'), isNot(contains('com.razorpay')));
    expect(File('android/app/src/main/$k/PayBridge.kt').existsSync(), isFalse, reason: 'main में हो तो flavor वाली से टकराएगी');
    final main = src('main/$k/MainActivity');
    expect(main, contains('pay.attach('));
    expect(main, contains('pay.onActivityResult('));
    expect(main, isNot(contains('com.razorpay')));
  });
}
