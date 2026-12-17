// सीधा APK (flavor direct) का प्रीमियम: ALFA अनलॉक-कोड, बिना इंटरनेट जाँच (माइंड मैप वाला ही तरीका, पर OPrep का अपना secret/ID)।
// कोड = YYMMDD + SHA-256("<secret>|<ऐप-ID>|<YYMMDD>") के पहले 40 bit (8 अक्षर, Crockford-जैसा base32)। लाइफ़टाइम = 991231।
// secret बिल्ड में `--dart-define=OPREP_UNLOCK_SECRET=…` से आता है — repo में कभी नहीं।
// Play वाले (और constable) build में यह पूरा तंत्र बंद है: कोई ताला नहीं।
import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flavor.dart';

const kUnlockSecret = String.fromEnvironment('OPREP_UNLOCK_SECRET');
const kFreeTopicsPerSubject = 2;
const _b32 = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

String _code8(String secret, String id, String exp) {
  var n = BigInt.parse(crypto.sha256.convert(utf8.encode('$secret|$id|$exp')).toString().substring(0, 10), radix: 16);
  final out = StringBuffer();
  final chars = <String>[];
  for (var i = 0; i < 8; i++) {
    chars.add(_b32[(n & BigInt.from(31)).toInt()]);
    n = n >> 5;
  }
  out.writeAll(chars.reversed);
  return out.toString();
}

/// कोड बनाना (secret वाली जगह की जाँच/परीक्षण के लिए; असली कोड unlocker_app से बनते हैं)
@visibleForTesting
String codeFor(String secret, String id, String exp) {
  final h = _code8(secret, id, exp);
  return '$exp-${h.substring(0, 4)}-${h.substring(4)}';
}

String premiumAppId(String deviceId) {
  var n = BigInt.parse(crypto.sha256.convert(utf8.encode('oprep|$deviceId')).toString().substring(0, 10), radix: 16);
  final chars = <String>[];
  for (var i = 0; i < 8; i++) {
    chars.add(_b32[(n & BigInt.from(31)).toInt()]);
    n = n >> 5;
  }
  return chars.reversed.join();
}

/// कोड जाँचो: null = ग़लत; ({exp, expired}) = सही कोड (expired = तारीख़ निकल चुकी)
({String exp, bool expired})? checkUnlockCode(String raw, {required String secret, required String appId, required DateTime today}) {
  final c = raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (!RegExp(r'^\d{6}[A-Z0-9]{8}$').hasMatch(c) || secret.isEmpty) return null;
  final exp = c.substring(0, 6), h = c.substring(6);
  if (h != _code8(secret, appId, exp) && h != _code8(secret, 'ALL', exp)) return null;
  final t = (today.year % 100) * 10000 + today.month * 100 + today.day;
  return (exp: exp, expired: int.parse(exp) < t);
}

class Premium {
  Premium._();
  static final Premium instance = Premium._();

  static const _kExp = 'premium_exp';
  SharedPreferences? _prefs;
  String appId = '';
  String _exp = '';

  /// तंत्र चालू? (केवल direct flavor, और secret दिया गया हो)
  bool get enabled => Flavor.isDirect && kUnlockSecret.isNotEmpty;

  Future<void> init(SharedPreferences prefs, {String? deviceIdForTest}) async {
    _prefs = prefs;
    _exp = prefs.getString(_kExp) ?? '';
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
  }

  String get appIdShown => appId.length == 8 ? '${appId.substring(0, 4)}-${appId.substring(4)}' : appId;

  bool active([DateTime? now]) {
    if (!enabled) return true;
    if (_exp.isEmpty) return false;
    final d = now ?? DateTime.now();
    return int.parse(_exp) >= (d.year % 100) * 10000 + d.month * 100 + d.day;
  }

  String get expText => _exp == '991231' ? 'लाइफ़टाइम' : (_exp.length == 6 ? '${_exp.substring(4, 6)}-${_exp.substring(2, 4)}-20${_exp.substring(0, 2)}' : '');

  /// सही कोड हो तो सहेजकर true; (false, expired?) — expired true = कोड सही पर तारीख़ निकल चुकी
  Future<({bool ok, bool expired})> unlock(String raw, {DateTime? now}) async {
    final r = checkUnlockCode(raw, secret: kUnlockSecret, appId: appId, today: now ?? DateTime.now());
    if (r == null) return (ok: false, expired: false);
    if (r.expired) return (ok: false, expired: true);
    _exp = r.exp;
    await _prefs?.setString(_kExp, _exp);
    return (ok: true, expired: false);
  }

  /// हर विषय के पहले [kFreeTopicsPerSubject] टॉपिक मुफ़्त; बाक़ी पर ताला (तंत्र बंद = कभी ताला नहीं)
  bool topicLocked(int rankInSubject, [DateTime? now]) => enabled && rankInSubject >= kFreeTopicsPerSubject && !active(now);
}
