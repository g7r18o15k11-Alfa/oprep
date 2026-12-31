// प्रीमियम (Direct और Play Store, [Flavor.shop])। PRO Google खाते के साथ चलता है और एक समय में एक ही फ़ोन पर (निदेशक, 27 दिसं 2026)।
//
// ऐप में कोई ऐसी चाबी नहीं जिससे PRO बनाया जा सके। पे-रिले (v7) चालू PRO की "पर्ची" देती है, जिस पर उसकी निजी चाबी का हस्ताक्षर
// होता है; ऐप केवल सार्वजनिक चाबी (pro_keys.dart) से जाँचता है। पर्ची इसी फ़ोन (ऐप-ID) और इसी खाते की होती है और 7 दिन चलती है।
// नेट मिलते ही चुपचाप नई आ जाती है ([ProSync]); 7 दिन तक नेट न मिले तो PRO रुकता है ([needNet]) और नेट आते ही लौट आता है।
// constable में, और बिना OPREP_PLAY_PAY के बने Play रूप में, यह पूरा तंत्र बंद है: कोई ताला नहीं।
import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ed25519.dart';
import 'flavor.dart';
import 'pro_keys.dart';
import 'trial.dart';

const kFreeTopicsPerSubject = 2;
const kLifetimeExp = '991231';
const _b32 = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

String premiumAppId(String deviceId) {
  var n = BigInt.parse(crypto.sha256.convert(utf8.encode('oprep|$deviceId')).toString().substring(0, 10), radix: 16);
  final chars = <String>[];
  for (var i = 0; i < 8; i++) {
    chars.add(_b32[(n & BigInt.from(31)).toInt()]);
    n = n >> 5;
  }
  return chars.reversed.join();
}

/// खाते का निशान (uid का, उल्टा नहीं निकलता): पर्ची के हस्ताक्षर में यही होता है
String proAccount(String uid) => crypto.sha256.convert(utf8.encode('oprep-acct|$uid')).toString().substring(0, 32);

/// PRO की पर्ची जाँचो: `R.ऐप-ID.PRO की अंतिम तारीख़.पर्ची कब तक.हस्ताक्षर`। null = इस फ़ोन और खाते की नहीं
({String exp, String until})? readLease(String raw, {required String appId, required String uid, required List<String> keys}) {
  final m = RegExp(r'^R\.([A-Z2-9]{8})\.(\d{6})\.(\d{6})\.([\w-]{86})$').firstMatch(raw);
  if (m == null || m[1] != appId || uid.isEmpty) return null;
  final List<int> sig;
  try {
    sig = base64Url.decode('${m[4]}==');
  } catch (_) {
    return null;
  }
  final msg = utf8.encode('oprep-pro|1|$appId|${proAccount(uid)}|${m[2]}|${m[3]}');
  for (final k in keys) {
    if (k.length != 64) continue;
    if (ed25519Verify([for (var i = 0; i < 64; i += 2) int.parse(k.substring(i, i + 2), radix: 16)], msg, sig)) return (exp: m[2]!, until: m[3]!);
  }
  return null;
}

/// [m] महीने आगे (31 जन + 1 माह = 28/29 फ़र; अनलॉकर और पे-रिले जैसा ही)
DateTime addMonths(DateTime d, int m) {
  final last = DateTime.utc(d.year, d.month + m + 1, 0).day;
  return DateTime.utc(d.year, d.month + m, d.day < last ? d.day : last);
}

String yymmdd(DateTime d) => [d.year % 100, d.month, d.day].map((x) => '$x'.padLeft(2, '0')).join();

class Premium {
  Premium._();
  static final Premium instance = Premium._();

  /// इस तारीख़ तक पुराने ऐप (0.6.3 और पहले) में खुला PRO बिना पर्ची भी चलता है। Razorpay से लिया PRO तो पहली बार नेट मिलते ही खाते से जुड़ जाता है;
  /// यह छूट केवल अकादमी के दिए पुराने कोड के लिए है; उसके बाद अकादमी से नया कोड।
  static const kOldUntil = '270131';
  static const _kOld = 'premium_exp', _kLease = 'pro_lease';

  @visibleForTesting
  static List<String>? debugKeys;
  static List<String> get _keys => debugKeys ?? const [kProRelayKey, kProSpareKey];

  SharedPreferences? _prefs;
  String appId = '';

  /// पे-रिले पर "मेरे भुगतान" की चाबी (64 hex): फ़ोन के Android ID से, इसलिए ऐप दोबारा डालने पर वही; ऐप-ID
  /// (जो रसीद पर छपी है) से निकाली नहीं जा सकती। न दिखाएँ, न log करें।
  String payKey = '';

  /// Google खाता (login न हो तो '') और उसका ताज़ा पहचान-token; main.dart जोड़ता है
  String _uid = '';
  Future<String?> Function()? idToken;

  /// रिले से अभी पूछो ("नेट चालू करके जाँचें"); main.dart जोड़ता है
  Future<void> Function()? refresh;

  String _old = '';
  ({String exp, String until})? _lease;

  /// तंत्र चालू? (Direct या ख़रीद वाला Play रूप, और रिले की चाबी लिखी हो)
  bool get enabled => Flavor.shop && _keys.first.isNotEmpty;

  Future<void> init(SharedPreferences prefs, {String? deviceIdForTest}) async {
    _prefs = prefs;
    _old = prefs.getString(_kOld) ?? '';
    if (!RegExp(r'^\d{6}$').hasMatch(_old)) _old = '';
    var dv = deviceIdForTest ?? '';
    if (dv.isEmpty) {
      try {
        dv = await const MethodChannel('oprep/device').invokeMethod<String>('deviceId') ?? '';
      } catch (_) {}
    }
    // Android ID न मिले तो एक बार बना यादृच्छिक ID सहेजा जाता है (reinstall पर बदलेगा — तब कोड दोबारा चाहिए)
    if (dv.isEmpty) {
      dv = prefs.getString('premium_fallback_id') ?? '';
      if (dv.isEmpty) {
        dv = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
        await prefs.setString('premium_fallback_id', dv);
      }
    }
    appId = premiumAppId(dv);
    payKey = crypto.sha256.convert(utf8.encode('oprep-pay|$dv')).toString();
    _read();
  }

  String get appIdShown => appId.length == 8 ? '${appId.substring(0, 4)}-${appId.substring(4)}' : appId;

  void _read() => _lease = !enabled || _uid.isEmpty ? null : readLease(_prefs?.getString(_kLease) ?? '', appId: appId, uid: _uid, keys: _keys);

  /// login/logout: पर्ची केवल उसी खाते में चलती है जिसकी है। true = खाता बदला
  bool setAccount(String? uid) {
    if ((uid ?? '') == _uid) return false;
    _uid = uid ?? '';
    _read();
    return true;
  }

  static String _today([DateTime? now]) => yymmdd(now ?? (Trial.instance.on ? Trial.instance.now().toLocal() : DateTime.now()));

  bool _oldOn(String t) => _old.compareTo(t) >= 0 && kOldUntil.compareTo(t) >= 0;

  bool active([DateTime? now]) {
    if (!enabled) return true;
    final t = _today(now), l = _lease;
    return l != null && l.exp.compareTo(t) >= 0 && l.until.compareTo(t) >= 0 || _oldOn(t);
  }

  /// PRO बचा है पर पर्ची 7 दिन से नई नहीं हुई: एक बार नेट चालू करते ही लौट आएगा
  bool get needNet {
    final t = _today(), l = _lease;
    return enabled && !active() && l != null && l.exp.compareTo(t) >= 0;
  }

  /// अंतिम तारीख़ YYMMDD (फ़्री दिन जुड़कर); '' = PRO नहीं
  String get exp {
    final l = _lease?.exp ?? '', o = _old.isNotEmpty && _oldOn(_today()) ? _old : '';
    return l.isNotEmpty ? l : (o.compareTo(kOldUntil) > 0 ? kOldUntil : o);
  }

  /// रिले की दी पर्ची लगाओ; ग़लत हो तो पुरानी जस की तस और false
  Future<bool> apply(String raw) async {
    final r = readLease(raw, appId: appId, uid: _uid, keys: _keys);
    if (r == null) return false;
    _lease = r;
    await _prefs?.setString(_kLease, raw);
    // खाते में असली PRO आ गया: पुराने ऐप वाली छूट ख़त्म
    if (_old.isNotEmpty) {
      _old = '';
      await _prefs?.remove(_kOld);
    }
    return true;
  }

  /// रिले ने कहा: इस खाते में चालू PRO नहीं (अवधि पूरी या पैसा लौटा)
  Future<void> drop() async {
    _lease = null;
    await _prefs?.remove(_kLease);
  }

  /// हर विषय के पहले [kFreeTopicsPerSubject] टॉपिक मुफ़्त; बाक़ी पर ताला (तंत्र बंद = कभी ताला नहीं)
  bool topicLocked(int rankInSubject, [DateTime? now]) => enabled && rankInSubject >= kFreeTopicsPerSubject && !active(now);
}
