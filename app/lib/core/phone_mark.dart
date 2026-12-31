// फ़ोन की पहचान (निदेशक, 27 दिसं 2026: "आइडेंटिटी के लिए डिवाइस आईडी लीजिए… हमें उस फ़ोन से मतलब है")।
// AI-रिले के /trial से: यह फ़ोन पहली बार किस दिन दिखा। ऐप हटाने, डेटा मिटाने या नई ईमेल से वह दिन नहीं बदलता।
// भेजते हैं: Android ID और MediaDrm पहचान के hash (असली संख्या फ़ोन से बाहर नहीं जाती)। नाम, ईमेल, खाता कुछ नहीं।
// केवल वहाँ, जहाँ PRO और फ़्री महीना हैं (Premium.enabled); बाकी रूपों से कुछ नहीं जाता।
import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ai_teacher_api.dart';
import 'premium.dart';

/// इस फ़ोन की स्थिर पहचान: 64 hex (Android ID का hash)। ऐप हटाकर लगाने, डेटा मिटाने या नई ईमेल से नहीं बदलती; factory reset या फ़ोन
/// की दूसरी प्रोफ़ाइल में बदलती है। payKey (भुगतान-सूची की निजी चाबी) से एक और hash, इसलिए इससे वह चाबी नहीं निकलती।
/// [Premium.init] के बाद ही बुलाएँ (main.dart में runApp के शुरू में हो जाता है); उससे पहले ख़ाली।
String phoneId() => Premium.instance.payKey.isEmpty ? '' : crypto.sha256.convert(utf8.encode('oprep-phone|${Premium.instance.payKey}')).toString();

enum PhoneAnswer {
  ok,

  /// इंटरनेट बंद
  noNet,

  /// इंटरनेट है, पर रिले बंद/पुराना/व्यस्त: छात्र के हाथ में कुछ नहीं
  down,
}

abstract interface class PhoneClock {
  /// [what] = किस चीज़ की परख (pro_month, आगे शिक्षक की परख का अलग नाम); [since] = इस फ़ोन पर ऐप का अपना दर्ज पहला दिन
  Future<({PhoneAnswer answer, DateTime? first})> first(String what, DateTime? since);
}

class RelayPhoneClock implements PhoneClock {
  RelayPhoneClock(SharedPreferences prefs, {AitHttp? http}) : _api = AitApi(prefs: prefs, appId: Premium.instance.appId, http: http);
  final AitApi _api;
  String? _drm;

  @override
  Future<({PhoneAnswer answer, DateTime? first})> first(String what, DateTime? since) async {
    if ((_drm ?? '').isEmpty) {
      try {
        _drm = await const MethodChannel('oprep/device').invokeMethod<String>('phoneMark') ?? '';
      } catch (_) {
        _drm = '';
      }
    }
    final r = await _api.trial(what, {'phone': phoneId(), 'drm': _drm, 'since': ?since?.millisecondsSinceEpoch});
    final ms = r.json['first'];
    if (r.ok && ms is int) return (answer: PhoneAnswer.ok, first: DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true));
    return (answer: (r.status == 0 || r.off) && !_api.netOk ? PhoneAnswer.noNet : PhoneAnswer.down, first: null);
  }
}
