// अटके भुगतान की अपने-आप जाँच (निदेशक, 25 दिसं 2026: "ऑटोमेटिक प्रो खुल जाना चाहिए")।
// पैसा कट गया पर ऐप बंद हुआ या नेट टूटा → ऐप अगली बार खुलते/लौटते ही पे-रिले से ख़ुद पूछता है और PRO या डाउट दे देता है।
// नई जगह डाला गया ऐप एक बार पूछता है कि इस फ़ोन पर चालू PRO तो नहीं। केवल Direct; Play पर कोई कॉल नहीं।
import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'payment.dart';
import 'premium.dart';
import 'pro_access.dart';
import 'razorpay_checkout.dart';

class PayWatch {
  PayWatch(this.prefs, {required this.onPaid, RazorpayPay? pay})
      : _pay = pay ?? RazorpayPay(prefs: prefs, appId: Premium.instance.appId, checkout: openRazorpayCheckout, redeem: (c) => Premium.instance.unlock(c));
  final SharedPreferences prefs;

  /// PRO चालू हुआ या डाउट जुड़े: ताले हटाना + सूचना
  final void Function(RzpResult r) onPaid;
  final RazorpayPay _pay;

  static const kRestored = 'alfa_pay_restored_v1';
  static const gaps = [20, 60, 180, 600];
  bool _on = false;
  int _try = 0;
  Timer? _timer;

  /// ऐप खुला या सामने लौटा
  Future<void> check() {
    _try = 0;
    return _check();
  }

  Future<void> _check() async {
    // भुगतान-पन्ना ख़ुद जाँच रहा हो तो दोहराना नहीं
    if (_on || RazorpayPay.busy || !const RazorpayProvider().available) return;
    final restore = !ProAccess.paid && !(prefs.getBool(kRestored) ?? false);
    if (!_pay.hasOpen && !restore) return;
    _on = true;
    _timer?.cancel();
    try {
      final had = ProAccess.paid;
      for (final r in await _pay.recover(always: restore)) {
        if (r.outcome == RzpOutcome.ok && (r.has(pack: true) || !had)) onPaid(r);
      }
      if (_pay.reached) await prefs.setBool(kRestored, true);
    } finally {
      _on = false;
    }
    // पैसा कट चुका है पर पुष्टि नहीं आई: ऐप खुला रहे तो थोड़ी-थोड़ी देर में फिर
    if (_pay.hasPending && _try < gaps.length) _timer = Timer(Duration(seconds: gaps[_try++]), _check);
  }

  void dispose() => _timer?.cancel();
}
