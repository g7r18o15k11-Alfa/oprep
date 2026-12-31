// अटके भुगतान की अपने-आप जाँच (निदेशक, 25 दिसं 2026: "ऑटोमेटिक प्रो खुल जाना चाहिए")।
// पैसा कट गया पर ऐप बंद हुआ या नेट टूटा → ऐप अगली बार खुलते/लौटते ही पे-रिले से ख़ुद पूछता है और PRO या डाउट दे देता है।
// नई जगह डाला गया ऐप एक बार पूछता है कि इस फ़ोन पर चालू PRO तो नहीं। जहाँ ख़रीद नहीं (constable) वहाँ कोई कॉल नहीं।
import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'payment.dart';
import 'premium.dart';
import 'play_pay.dart';
import 'pro_access.dart';

class PayWatch {
  PayWatch(this.prefs, {required this.onPaid, this.onSeat, RazorpayPay? pay})
      : _pay = pay ?? openPay(prefs) {
    // Google पर अधूरा भुगतान (जैसे नकद) ऐप खुला रहते पूरा हुआ
    if (_pay case final PlayPay p) p.play.onChanged(() => unawaited(check()));
  }
  final SharedPreferences prefs;

  /// PRO चालू हुआ या डाउट जुड़े: ताले हटाना + सूचना
  final void Function(RzpResult r) onPaid;
  final RazorpayPay _pay;

  /// खाते की ताज़ा स्थिति: ताले बदलना, दूसरे फ़ोन पर खुल गया हो तो बाहर निकलना
  final void Function(ProSeat s)? onSeat;

  /// पर्ची इतने समय में एक बार नई होती है (ऐप खुलते या सामने लौटते ही; खाता बदले तो तुरंत)
  static const renewEvery = Duration(hours: 6), retryEvery = Duration(minutes: 2);
  final _clock = Stopwatch()..start();
  Duration? _seatNext;
  bool _asking = false;

  static const kRestored = 'alfa_pay_restored_v1';
  static const gaps = [20, 60, 180, 600];
  bool _on = false;
  int _try = 0;
  Timer? _timer;

  /// ऐप खुला या सामने लौटा
  Future<void> check() {
    _try = 0;
    unawaited(seat());
    return _check();
  }

  /// खाता इस फ़ोन पर चालू है? PRO की पर्ची नई करो। [now] = खाता अभी बदला/खुला, इसलिए रुकना नहीं
  Future<void> seat({bool now = false}) async {
    if (_asking || !PaymentProviders.canBuyInApp) return;
    if (!now && _seatNext != null && _clock.elapsed < _seatNext!) return;
    _asking = true;
    try {
      final r = await _pay.me();
      _seatNext = _clock.elapsed + (r == ProSeat.pro || r == ProSeat.free ? renewEvery : retryEvery);
      if (r == ProSeat.free) await Premium.instance.drop();
      onSeat?.call(r);
    } finally {
      _asking = false;
    }
  }

  Future<void> _check() async {
    // भुगतान-पन्ना ख़ुद जाँच रहा हो तो दोहराना नहीं
    if (_on || RazorpayPay.busy || !PaymentProviders.canBuyInApp) return;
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

  void dispose() {
    _timer?.cancel();
    if (_pay case final PlayPay p) p.play.onChanged(null);
  }
}
