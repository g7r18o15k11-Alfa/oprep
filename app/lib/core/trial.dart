// निदेशक, 25 दिसं 2026: "1 महीने तक सब कुछ फ्री… जो भी नया बच्चा आता है 1 महीने के बाद प्रीमियम और प्रो वाला हो जाएगा।"
//
// ⚑ स्विच: [kTrialSwitch] — डिफ़ॉल्ट **बंद**। बंद = ऐप का एक भी पन्ना/ताला नहीं बदलता (Direct में ताले पहले दिन से, जैसे आज)।
//   चालू करने का बिल्ड:  --dart-define=OPREP_TRIAL=true --dart-define=OPREP_TRIAL_EPOCH=YYYY-MM-DD (रिलीज़ का दिन)
//   दिन बदलने हों:       --dart-define=OPREP_TRIAL_DAYS=15
//
// महीना कब से: Google खाता OPrep में पहली बार जिस दिन बना (Firebase का समय — फ़ोन का नहीं), इसलिए नया फ़ोन या दोबारा
// इंस्टॉल करने पर महीना नया नहीं होता। पुराने छात्र (खाता [kTrialEpoch] से पहले का) = [kTrialEpoch] से पूरा महीना।
// उसी फ़ोन पर दूसरा Gmail = वही पुराना महीना (पहला दिन फ़ोन में भी दर्ज; logout से नहीं मिटता)।
// ऐप हटाकर या डेटा मिटाकर नया Gmail = तब भी वही महीना: फ़ोन का पहला दिन AI-रिले पर भी दर्ज ([PhoneClock], 27 दिसं)। तीनों में
// सबसे पुराना दिन माना जाता है। रिले न मिले तो कुछ बंद नहीं होता; 3 दिन तक नेट न मिले तो पट्टी नेट चालू करने को कहती है।
// जिस रूप में ख़रीद नहीं (constable): ताले ही नहीं लगते (ProAccess.enforced = false), इसलिए यहाँ का कुछ भी नहीं दिखता।
import 'safe_notifier.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'phone_mark.dart';
import 'premium.dart';

const kTrialSwitch = bool.fromEnvironment('OPREP_TRIAL', defaultValue: false);
const kTrialDays = int.fromEnvironment('OPREP_TRIAL_DAYS', defaultValue: 30);
const kTrialEpoch = String.fromEnvironment('OPREP_TRIAL_EPOCH', defaultValue: '2026-12-26');

/// खाते और सर्वर का समय (असली = FirebaseAuthPort; टेस्ट = नक़ली)
abstract interface class AccountClock {
  /// खाता पहली बार कब बना (सर्वर का दिया); login न हो तो null
  DateTime? get accountCreatedAt;

  /// सर्वर का अभी का समय; नेट न हो तो null
  Future<DateTime?> serverNow();
}

class Trial extends ChangeNotifier with SafeNotifier {
  Trial._();
  static final Trial instance = Trial._();

  /// `Store.keys` में नहीं — logout/"सब मिटाओ" से महीना दोबारा शुरू न हो
  static const key = 'oprep_trial_v1';

  /// ख़त्म होने के बाद इतने दिन पट्टी दिखे, फिर नहीं (बार-बार टोकना नहीं)
  static const endedNoticeDays = 3;
  static const _ist = Duration(hours: 5, minutes: 30);

  @visibleForTesting
  static bool? debugOn;
  @visibleForTesting
  static DateTime Function()? debugWall;
  @visibleForTesting
  static Duration Function()? debugMono;
  @visibleForTesting
  static PhoneClock? debugPhone;

  /// रिले पर इस परख का नाम (शिक्षक की परख अपना अलग नाम लेगी)
  static const phoneWhat = 'pro_month';

  /// पहली बार पूछने के इतने दिन बाद भी नेट न मिला हो तो [needNet]
  static const netAskDays = 3;

  bool get on => debugOn ?? kTrialSwitch;

  SharedPreferences? _prefs;
  AccountClock? _account;

  /// इस फ़ोन पर पहला पक्का दिन / सर्वर से मिलने तक का अस्थायी दिन / आख़िरी देखा समय
  DateTime? _device, _provisional, _seen;

  /// सर्वर का समय और उसी पल फ़ोन की दोनों घड़ियाँ
  ({DateTime server, DateTime wall, Duration mono})? _anchor;
  DateTime? _lastSync;
  bool _syncing = false;
  final _watch = Stopwatch()..start();

  /// रिले के हिसाब से इस फ़ोन का पहला दिन (हर जवाब पिछले की जगह लेता है: साझा MediaDrm पकड़ी जाए तो कटा दिन लौटे)
  DateTime? _phone;

  /// पहली बार कब पूछा / रिले ने आख़िरी बार कब जवाब दिया / आख़िरी कोशिश
  DateTime? _phoneAsk, _phoneOk, _phoneTry;
  PhoneClock? _phoneClock;
  bool _noNet = false;

  DateTime get _wall => (debugWall ?? DateTime.now)().toUtc();
  Duration get _mono => debugMono?.call() ?? _watch.elapsed;

  void init(SharedPreferences prefs) {
    _prefs = prefs;
    _account = null;
    _anchor = null;
    _lastSync = null;
    _device = _provisional = _seen = _phone = _phoneAsk = _phoneOk = _phoneTry = null;
    _noNet = false;
    _phoneClock = debugPhone ?? (on && Premium.instance.enabled ? RelayPhoneClock(prefs) : null);
    if (!on) return;
    try {
      final j = jsonDecode(prefs.getString(key) ?? '{}');
      if (j is Map) {
        DateTime? at(String k) => j[k] is int ? DateTime.fromMillisecondsSinceEpoch(j[k] as int, isUtc: true) : null;
        _device = at('d');
        _provisional = at('p');
        _seen = at('s');
        _phone = at('f');
        _phoneAsk = at('a');
        _phoneOk = at('k');
      }
    } catch (_) {/* टूटी फ़ाइल: खाते की तारीख़ फिर भी सही है */}
    _provisional ??= now();
    touch();
  }

  void _save() {
    _prefs?.setString(
      key,
      jsonEncode({
        for (final (k, t) in [('d', _device), ('p', _provisional), ('s', _seen), ('f', _phone), ('a', _phoneAsk), ('k', _phoneOk)]) k: ?t?.millisecondsSinceEpoch,
      }),
    );
  }

  /// भरोसे का समय (UTC): फ़ोन की घड़ी पीछे करने से पीछे नहीं जाता। सर्वर मिल चुका हो तो उसी से आगे गिनती।
  DateTime now() {
    final wall = _wall;
    final a = _anchor;
    var t = wall;
    if (a != null) {
      final byMono = a.server.add(_mono - a.mono), byWall = a.server.add(wall.difference(a.wall));
      t = byMono.isAfter(byWall) ? byMono : byWall;
    }
    final s = _seen;
    return s != null && s.isAfter(t) ? s : t;
  }

  /// अब तक का समय दर्ज करो (ऐप खुलते/बंद होते)
  void touch() {
    if (!on) return;
    _seen = now();
    _save();
  }

  /// खाता जोड़ो और सर्वर से समय मिलाओ (login पर और ऐप सामने आने पर; घंटे में एक बार)। नेट न हो तो चुपचाप पुराना हिसाब।
  Future<void> sync(Object? auth, {bool force = false}) async {
    if (!on) return;
    final changed = auth is AccountClock && !identical(_account, auth);
    if (auth is AccountClock) _account = auth;
    if (changed) notifyListeners();
    final a = _account;
    if (a == null || a.accountCreatedAt == null || _syncing) return;
    _syncing = true;
    try {
      await _syncClock(a, force);
      await _syncPhone(force);
    } finally {
      _syncing = false;
    }
  }

  Future<void> _syncClock(AccountClock a, bool force) async {
    if (!force && _anchor != null && _lastSync != null && _wall.difference(_lastSync!).abs() < const Duration(hours: 1)) return;
    try {
      final s = await a.serverNow();
      if (s == null) return;
      _lastSync = _wall;
      _anchor = (server: s.toUtc(), wall: _wall, mono: _mono);
      // सर्वर का समय अंतिम: घड़ी ग़लती से आगे चली गई हो तो ईमानदार छात्र का महीना यहीं ठीक होता है
      _seen = s.toUtc();
      _device ??= s.toUtc();
      _save();
      notifyListeners();
    } catch (e) {
      debugPrint('trial sync: $e');
    }
  }

  /// फ़ोन का पहला दिन रिले से: जवाब मिल चुका हो तो दिन में एक बार, वरना हर बार ऐप सामने आने पर (10 मिनट से पहले नहीं)
  Future<void> _syncPhone(bool force) async {
    final c = _phoneClock, last = _phoneTry, ok = _phoneOk;
    if (c == null) return;
    if (!force && ok != null && now().difference(ok) < const Duration(days: 1)) return;
    if (!force && last != null && _wall.difference(last).abs() < const Duration(minutes: 10)) return;
    _phoneTry = _wall;
    _phoneAsk ??= now();
    try {
      final r = await c.first(phoneWhat, _device);
      _noNet = r.answer == PhoneAnswer.noNet;
      if (r.first != null) {
        _phone = r.first!.toUtc();
        _phoneOk = now();
      }
    } catch (e) {
      debugPrint('trial phone: $e');
    }
    _save();
    notifyListeners();
  }

  /// फ़ोन का दिन अब तक पक्का नहीं हुआ, [netAskDays] दिन हो चुके, और अभी भी नेट बंद: एक बार नेट चालू करने को कहो (कुछ बंद नहीं होता)
  bool get needNet => active && _noNet && _phone == null && _phoneAsk != null && now().difference(_phoneAsk!) >= const Duration(days: netAskDays);

  // ------------------------------------------------------------ हिसाब (सारे दिन भारत के समय से)
  static DateTime _day(DateTime utc) {
    final d = utc.toUtc().add(_ist);
    return DateTime.utc(d.year, d.month, d.day);
  }

  static DateTime get epoch => DateTime.tryParse('${kTrialEpoch}T00:00:00+05:30')?.toUtc() ?? DateTime.utc(2026, 12, 25, 18, 30);

  /// महीना जिस पल से गिना जाता है
  DateTime get start {
    final account = _account?.accountCreatedAt?.toUtc();
    var s = account ?? _device ?? _provisional ?? now();
    for (final t in [_device, _phone]) {
      if (t != null && t.isBefore(s)) s = t;
    }
    return s.isBefore(epoch) ? epoch : s;
  }

  /// महीने का पहला दिन और आज (भारत के दिन, [lastDay] जैसे ही रूप में)
  DateTime get startDay => _day(start);
  DateTime get today => _day(now());

  /// आख़िरी मुफ़्त दिन (उस दिन रात 12 बजे तक सब खुला)
  DateTime get lastDay => _day(start).add(const Duration(days: kTrialDays));

  /// आज के बाद बचे दिन: 0 = आज आख़िरी दिन, ऋणात्मक = ख़त्म हुए इतने दिन
  int get daysLeft => lastDay.difference(_day(now())).inDays.clamp(-99999, kTrialDays);

  bool get active => on && daysLeft >= 0;
}

/// महीने के बाद मुफ़्त छात्र की रोज़ की गिनती (जैसे Study Bot के उत्तर)। गिनती केवल ताले लगे होने पर देखो:
///   if (ProAccess.strict && !await const FreeQuota('studybot', 10).take(prefs)) → ensurePremium(context)
class FreeQuota {
  const FreeQuota(this.id, this.perDay);
  final String id;
  final int perDay;

  String get _k => 'oprep_quota_$id';
  String get _today => Trial._day(Trial.instance.now()).toIso8601String().substring(0, 10);

  int left(SharedPreferences p) {
    final v = (p.getString(_k) ?? '').split('|');
    final used = v.length == 2 && v[0] == _today ? int.tryParse(v[1]) ?? 0 : 0;
    return (perDay - used).clamp(0, perDay);
  }

  /// एक इस्तेमाल: true = मिला, false = आज का पूरा
  Future<bool> take(SharedPreferences p) async {
    final n = left(p);
    if (n <= 0) return false;
    await p.setString(_k, '$_today|${perDay - n + 1}');
    return true;
  }
}
