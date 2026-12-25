// सीधा APK (flavor direct) का प्रीमियम: ALFA अनलॉक-कोड, बिना इंटरनेट जाँच (माइंड मैप वाला ही तरीका, पर OPrep का अपना secret/ID)।
// कोड = YYMMDD + SHA-256("<secret>|<ऐप-ID>|<YYMMDD>") के पहले 40 bit (8 अक्षर, Crockford-जैसा base32)। लाइफ़टाइम = 991231।
// secret बिल्ड में `--dart-define=OPREP_UNLOCK_SECRET=…` से आता है — repo में कभी नहीं।
// Play वाले (और constable) build में यह पूरा तंत्र बंद है: कोई ताला नहीं।
import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flavor.dart';
import 'trial.dart';

const kUnlockSecret = String.fromEnvironment('OPREP_UNLOCK_SECRET');
const kFreeTopicsPerSubject = 2;
const kLifetimeExp = '991231';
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

/// कोड बनाना ([Premium.proof] और परीक्षण के लिए; असली कोड पे-रिले/unlocker_app से बनते हैं)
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

/// [m] महीने आगे (31 जन + 1 माह = 28/29 फ़र; अनलॉकर और पे-रिले जैसा ही)
DateTime addMonths(DateTime d, int m) {
  final last = DateTime.utc(d.year, d.month + m + 1, 0).day;
  return DateTime.utc(d.year, d.month + m, d.day < last ? d.day : last);
}

String yymmdd(DateTime d) => [d.year % 100, d.month, d.day].map((x) => '$x'.padLeft(2, '0')).join();

/// फ़्री महीने में लिए प्लान के बचे फ़्री दिन न कटें: प्लान [lastFree] (आख़िरी फ़्री दिन) के बाद से गिना जाए।
///
/// अनलॉकर और पुरानी पे-रिले कोड में "भुगतान का दिन + महीने" लिखते हैं। वही महीने [lastFree] से गिनकर असली अंतिम तारीख़
/// यहीं बनती है। नई रिले दिन पहले से जोड़ देती है; उसकी तारीख़ आगे के दिन से मेल खाती है, इसलिए दोबारा कुछ नहीं जुड़ता।
/// [from] = फ़्री महीने का पहला दिन, [today] = आज (सब UTC-आधी रात वाले भारत के दिन)।
String creditFreeDays(String exp, {required DateTime from, required DateTime lastFree, required DateTime today}) {
  if (exp == kLifetimeExp || today.difference(lastFree).inDays > 90) return exp; // देर से आए कोड में "किस दिन का" पक्का नहीं
  const plans = [1, 6, 12];
  for (final m in plans) {
    if (yymmdd(addMonths(lastFree, m)) == exp) return exp;
  }
  final end = today.isBefore(lastFree) ? today : lastFree;
  final first = from.isAfter(end) ? end : from; // रिलीज़ के दिन (epoch) से पहले की जाँच-ख़रीद
  for (var d = end; !d.isBefore(first); d = d.subtract(const Duration(days: 1))) {
    for (final m in plans) {
      if (yymmdd(addMonths(d, m)) == exp) return yymmdd(addMonths(lastFree, m));
    }
  }
  return exp;
}

class Premium {
  Premium._();
  static final Premium instance = Premium._();

  static const _kExp = 'premium_exp';
  SharedPreferences? _prefs;
  String appId = '';

  /// पे-रिले पर "मेरे भुगतान" की चाबी (64 hex): फ़ोन के Android ID से, इसलिए ऐप दोबारा डालने पर वही; ऐप-ID
  /// (जो रसीद पर छपी है) से निकाली नहीं जा सकती। न दिखाएँ, न log करें।
  String payKey = '';

  /// चालू PRO का हस्ताक्षर वाला कोड; PRO न हो तो null
  String? get proof => kUnlockSecret.isEmpty || _exp.isEmpty || !active() ? null : codeFor(kUnlockSecret, appId, _exp);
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
    payKey = crypto.sha256.convert(utf8.encode('oprep-pay|$dv')).toString();
  }

  String get appIdShown => appId.length == 8 ? '${appId.substring(0, 4)}-${appId.substring(4)}' : appId;

  bool active([DateTime? now]) {
    if (!enabled) return true;
    if (_exp.isEmpty) return false;
    final d = now ?? DateTime.now();
    return int.parse(_exp) >= (d.year % 100) * 10000 + d.month * 100 + d.day;
  }

  /// अंतिम तारीख़ YYMMDD (फ़्री दिन जुड़कर); '' = PRO नहीं
  String get exp => _exp;

  String get expText => _exp == '991231' ? 'लाइफ़टाइम' : (_exp.length == 6 ? '${_exp.substring(4, 6)}-${_exp.substring(2, 4)}-20${_exp.substring(0, 2)}' : '');

  /// सही कोड हो तो सहेजकर true; (false, expired?) — expired true = कोड सही पर तारीख़ निकल चुकी
  Future<({bool ok, bool expired})> unlock(String raw, {DateTime? now}) async {
    final r = checkUnlockCode(raw, secret: kUnlockSecret, appId: appId, today: now ?? DateTime.now());
    if (r == null) return (ok: false, expired: false);
    final tr = Trial.instance;
    final exp = tr.on ? creditFreeDays(r.exp, from: tr.startDay, lastFree: tr.lastDay, today: tr.today) : r.exp;
    if (r.expired && exp == r.exp) return (ok: false, expired: true);
    // चालू PRO इससे आगे तक का है (रिले वही पुराना कोड दोबारा लौटाए): तारीख़ कभी पीछे न जाए
    if (_exp.compareTo(exp) >= 0) return (ok: true, expired: false);
    // पुराने भुगतान का कोड दोबारा आए (अटके भुगतान की जाँच) तो आगे बढ़ा हुआ PRO पीछे न जाए
    if (_exp.isNotEmpty && active(now) && exp.compareTo(_exp) < 0) return (ok: true, expired: false);
    _exp = exp;
    await _prefs?.setString(_kExp, _exp);
    return (ok: true, expired: false);
  }

  /// हर विषय के पहले [kFreeTopicsPerSubject] टॉपिक मुफ़्त; बाक़ी पर ताला (तंत्र बंद = कभी ताला नहीं)
  bool topicLocked(int rankInSubject, [DateTime? now]) => enabled && rankInSubject >= kFreeTopicsPerSubject && !active(now);
}
