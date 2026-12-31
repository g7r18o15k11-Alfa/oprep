import 'dart:convert';
import 'dart:math';

import '../core/flavor.dart';

/// Firebase से जुड़े शुद्ध नियम (टेस्ट योग्य): IST सप्ताह, सिक्कों का धक्का (नियम-सीमाओं के भीतर),
/// backup का विलय, chunk, संदेश-फ़िल्टर, मुफ़्त-सीमा (Spark) की दरें।

// ------------------------------------------------------------ मुफ़्त-सीमा के लिए दरें (FIREBASE.md का बजट इन्हीं पर)
class CloudBudget {
  /// सिक्के/लीडरबोर्ड: बदलाव हो तो अधिकतम हर 15 मिनट
  static const coinSyncEvery = Duration(minutes: 15);

  /// ऐप पीछे जाने पर sync — पर पिछली sync से कम-से-कम 3 मिनट बाद
  static const pauseSyncGap = Duration(minutes: 3);

  /// "अभी पढ़ रहे": पढ़ाई का समय गिना जा रहा हो तभी, हर 4 मिनट
  static const presenceEvery = Duration(minutes: 4);

  /// इतने समय के भीतर की heartbeat = "अभी पढ़ रहे"
  static const presenceWindow = Duration(minutes: 6);
  static const presenceCountTtl = Duration(minutes: 5);

  /// लीडरबोर्ड cache — Home पर 60 मिनट, समुदाय पर 30 मिनट
  static const homeBoardTtl = Duration(minutes: 60);
  static const commBoardTtl = Duration(minutes: 30);
  static const homeTopN = 3;
  static const commTopN = 15;

  /// ग्रुप-चैट: आख़िरी 20 संदेश, बाकी "पुराने संदेश" से (listener सिर्फ़ चैट-स्क्रीन खुली होने तक)
  static const chatPage = 20;

  /// backup: दिन में एक बार अपने-आप (बदलाव हो तो), chunk ≤ 300 KB
  /// v0.5.2: लॉगिन अनिवार्य है और खाता ही "दूसरा फ़ोन/दूसरा बिल्ड" है, इसलिए backup अब हर 15 मिनट (केवल तब जब कुछ बदला हो)
  static const autoBackupEvery = Duration(minutes: 15);
  static const chunkChars = 300000;

  /// संदेशों के बीच — v0.3.8 (निदेशक): कोई इंतज़ार नहीं; सिर्फ़ छिपी सुरक्षा (नियम: एक सदस्य के दो संदेशों में ≥ 1 s,
  /// यानी अधिकतम ~60/मिनट)। ऐप जल्दी-जल्दी भेजे गए संदेशों को ख़ुद कतार में रखकर 1 s पूरा होने पर भेजता है — छात्र को
  /// कभी "रुकें" नहीं दिखता।
  static const messageGap = Duration(seconds: 1);
}

/// 13 वर्ष से कम आयु का खाता नहीं बनता (निजता नीति)। 13–17: अभिभावक-सहमति (onboarding) और 18 से कम पर समुदाय की बातचीत/दोस्ती बंद
/// (AppState.isMinor) — निदेशक, 20 दिसं: 18+ न होने पर रोकना नहीं, सिर्फ़ सामाजिक सुविधाएँ बंद।
///
/// ★ Play वाला रूप केवल 18+ (निदेशक, 28 दिसं 2026): 18 से कम वाला न login कर सकता है, न ऐप खोल सकता है
/// ([AppState.ageStop])। सीधे APK में पहले जैसा 13+।
int get minAppAge => Flavor.isDirect ? 13 : 18;

/// कम आयु पर login न होने का कारण (l10n key)
String get underAgeKey => Flavor.isDirect ? 'cl_under13' : 'cl_under18';

// ------------------------------------------------------------ IST सप्ताह
const istOffset = Duration(hours: 5, minutes: 30);

/// किसी क्षण का IST "दीवार-घड़ी" समय (UTC fields में)
DateTime istWall(DateTime t) => t.toUtc().add(istOffset);

/// ISO सप्ताह (सोमवार से) — IST तारीख़ से। जैसे "2026-W49"
String weekKeyIST(DateTime t) {
  final w = istWall(t);
  final d = DateTime.utc(w.year, w.month, w.day);
  final thursday = d.add(Duration(days: 4 - d.weekday)); // ISO: सप्ताह उसी साल का जिसमें गुरुवार
  final jan1 = DateTime.utc(thursday.year, 1, 1);
  final week = 1 + thursday.difference(jan1).inDays ~/ 7;
  return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
}

/// सप्ताह का सोमवार 00:00 IST (UTC क्षण)
DateTime weekStartIST(String key) {
  final m = RegExp(r'^(\d{4})-W(\d{2})$').firstMatch(key)!;
  final y = int.parse(m.group(1)!), w = int.parse(m.group(2)!);
  final jan4 = DateTime.utc(y, 1, 4);
  final mon1 = jan4.subtract(Duration(days: jan4.weekday - 1));
  final monWall = mon1.add(Duration(days: 7 * (w - 1)));
  return monWall.subtract(istOffset);
}

String previousWeekKey(String key) => weekKeyIST(weekStartIST(key).subtract(const Duration(hours: 1)));

/// साप्ताहिक बोर्ड "अंतिम": अगले सोमवार 18:00 IST से (तब तक देर से आए offline सिक्के जुड़ सकते हैं)
DateTime weekFinalAt(String key) => weekStartIST(key).add(const Duration(days: 7, hours: 18));

bool weekIsFinal(String key, DateTime now) => !now.toUtc().isBefore(weekFinalAt(key));

/// इस सप्ताह के दिन (IST तारीख़ें, "yyyy-mm-dd") — स्थानीय सिक्के/पढ़ाई-मिनट जोड़ने को
List<String> weekDayKeys(String key) {
  final s = istWall(weekStartIST(key));
  String two(int n) => n.toString().padLeft(2, '0');
  return [
    for (var i = 0; i < 7; i++)
      () {
        final d = s.add(Duration(days: i));
        return '${d.year}-${two(d.month)}-${two(d.day)}';
      }(),
  ];
}

String boardWeekly(String exam, String week) => '${exam}_$week';
String boardOverall(String exam) => '${exam}_all';

// ------------------------------------------------------------ सिक्कों का धक्का (नियम-सीमा के भीतर)

/// नियम (firestore.rules) की सीमाएँ — यहाँ वही, ताकि लिखावट अस्वीकार न हो
class CoinRulesCloud {
  static const minGap = Duration(seconds: 60);
  static const perMinute = 30;
  static const burst = 200;
  static const perWrite = 500;
  static const perDay = 3000;
  static const importCap = 30000;
  static const weeklyCap = 21000;
  static const firstWeeklyCap = 3000;

  /// घड़ी का अंतर (फ़ोन बनाम सर्वर) — इतना कम मानकर गिनें
  static const skew = Duration(seconds: 30);
}

class CoinPush {
  const CoinPush(this.coins, this.dayCoins, this.newDay);
  final int coins, dayCoins;
  final bool newDay;
}

/// सर्वर पर [serverCoins] (आख़िरी लिखावट [lastAt], दिन-शुरू [dayStart], आज [dayCoins]) और फ़ोन पर [local] —
/// इस बार कितने तक भेजें? null = अभी कुछ नहीं (बराबर, या 60 सेकंड नहीं हुए)। बाकी अगली बार।
CoinPush? planCoinPush({
  required int serverCoins,
  required int dayCoins,
  required DateTime dayStart,
  required DateTime lastAt,
  required int local,
  required DateTime now,
}) {
  if (local <= serverCoins) return null;
  final elapsed = now.difference(lastAt) - CoinRulesCloud.skew;
  if (elapsed < CoinRulesCloud.minGap) return null;
  final mins = elapsed.inSeconds / 60.0;
  final newDay = now.difference(dayStart) - CoinRulesCloud.skew >= const Duration(hours: 24);
  final dayLeft = CoinRulesCloud.perDay - (newDay ? 0 : dayCoins);
  final allow = [
    (CoinRulesCloud.perMinute * mins + CoinRulesCloud.burst).floor(),
    CoinRulesCloud.perWrite,
    dayLeft,
    local - serverCoins,
  ].reduce(min);
  if (allow <= 0) return null;
  return CoinPush(serverCoins + allow, (newDay ? 0 : dayCoins) + allow, newDay);
}

class BoardPush {
  const BoardPush(this.coins, this.studyMin);
  final int coins, studyMin;
}

/// लीडरबोर्ड entry का अगला मान (null = कुछ नहीं)। [server] null = नई entry।
BoardPush? planBoardPush({
  required int? serverCoins,
  required int? serverStudyMin,
  required DateTime? lastAt,
  required int localCoins,
  required int localStudyMin,
  required DateTime now,
  required bool weekly,
}) {
  if (serverCoins == null || lastAt == null) {
    final cap = weekly ? CoinRulesCloud.firstWeeklyCap : CoinRulesCloud.importCap;
    final studyCap = weekly ? 600 : 100000;
    return BoardPush(min(localCoins, cap), min(localStudyMin, studyCap));
  }
  final elapsed = now.difference(lastAt) - CoinRulesCloud.skew;
  if (elapsed < CoinRulesCloud.minGap) return null;
  final mins = elapsed.inSeconds / 60.0;
  var coins = serverCoins;
  if (localCoins > serverCoins) {
    final allow = [(CoinRulesCloud.perMinute * mins + CoinRulesCloud.burst).floor(), CoinRulesCloud.perWrite, localCoins - serverCoins].reduce(min);
    coins = serverCoins + max(0, allow);
    if (weekly) coins = min(coins, CoinRulesCloud.weeklyCap);
  }
  var study = serverStudyMin ?? 0;
  if (localStudyMin > study) study = min(localStudyMin, study + mins.floor() + 5);
  if (coins == serverCoins && study == (serverStudyMin ?? 0)) return null;
  return BoardPush(coins, study);
}

// ------------------------------------------------------------ backup का विलय (हर key अलग)

enum KeyAction { upload, download, keep }

/// "फ़ोन नया हो तो फ़ोन जीतता है" — बराबर पर भी फ़ोन (upload)
KeyAction decideKey({required int? localMtime, required int? remoteMtime, required bool localEmpty}) {
  if (remoteMtime == null) return localEmpty ? KeyAction.keep : KeyAction.upload;
  if (localMtime == null || localEmpty) return KeyAction.download;
  return localMtime >= remoteMtime ? KeyAction.upload : KeyAction.download;
}

/// "प्रगति का वज़न" — जो side ज़्यादा आगे है वही जीतती है, चाहे उसकी घड़ी पुरानी हो (v0.5.2)।
/// सिर्फ़ बढ़ने वाली चीज़ें गिनी जाती हैं (कमाए सिक्के, पढ़ाई के सेकंड, उत्तर/पढ़े नोट्स…); null = इस key पर वज़न लागू नहीं
/// (सेटिंग/प्रोफ़ाइल/स्टडी-रूम) — वहाँ सिर्फ़ बदलने का समय। सिक्के ख़र्च होने से "कमाए" नहीं घटते, इसलिए ख़र्च पर प्रगति नहीं गिरती।
int? progressScore(String key, String? raw) {
  if (raw == null || raw.isEmpty) return null;
  Object? j;
  try {
    j = jsonDecode(raw);
  } catch (_) {
    return null;
  }
  if (j is! Map) return null;
  int n(Object? v) => v is num ? v.toInt() : 0;
  int len(Object? v) => v is Map ? v.length : (v is List ? v.length : 0);
  switch (key) {
    case 'oprep_coins_v2':
      return n(j['earned']);
    case 'oprep_study_v2':
      final d = j['days'];
      return d is Map ? d.values.fold<int>(0, (a, b) => a + n(b)) : 0;
    case 'oprep_progress_v2':
      return len(j['qa']) + len(j['nr']) + len(j['tests']) + len(j['qb']) + len(j['bb']);
    case 'oprep_arcade_v1':
      return len(j['unlocked']) + len(j['mst']) + len(j['rev']);
    case 'oprep_essentials_v1':
      return len(j['c']) + len(j['d']) + len(j['u']);
  }
  return null;
}

/// एक key का फ़ैसला। [fresh] = नया/ख़ाली फ़ोन (onboarding नहीं हुआ): खाते की हर key उतरे — नए फ़ोन की ताज़ा ख़ाली फ़ाइलें
/// (जिनका "बदलने का समय" ज़्यादा नया होता है) खाते की असली प्रगति को कभी न दबाएँ। यही वह बग था जिसमें दूसरे बिल्ड पर
/// login के बाद प्रगति "नई" बन जाती थी।
KeyAction decideRestoreKey(
  String key, {
  required bool fresh,
  required String? localRaw,
  required int? localMtime,
  required String? remoteRaw,
  required int? remoteMtime,
}) {
  final localEmpty = localRaw == null;
  if (remoteRaw == null) return localEmpty ? KeyAction.keep : KeyAction.upload;
  if (fresh || localEmpty) return KeyAction.download;
  final ls = progressScore(key, localRaw), rs = progressScore(key, remoteRaw);
  if (ls != null && rs != null && ls != rs) return ls > rs ? KeyAction.upload : KeyAction.download;
  return decideKey(localMtime: localMtime, remoteMtime: remoteMtime, localEmpty: false);
}

/// सभी keys पर निर्णय (पुराना रूप — सिर्फ़ समय से; टेस्ट/संगति के लिए)
Map<String, KeyAction> mergePlan(Map<String, int?> local, Map<String, int> remote, {Set<String> emptyLocal = const {}}) {
  final keys = {...local.keys, ...remote.keys};
  return {
    for (final k in keys) k: decideKey(localMtime: local[k], remoteMtime: remote[k], localEmpty: emptyLocal.contains(k) || !local.containsKey(k)),
  };
}

/// बड़ा JSON-पाठ टुकड़ों में (हर Firestore दस्तावेज़ 1 MiB से कम रहे)
List<String> chunkText(String s, {int size = CloudBudget.chunkChars}) {
  if (s.isEmpty) return [''];
  return [for (var i = 0; i < s.length; i += size) s.substring(i, min(s.length, i + size))];
}

// ------------------------------------------------------------ संदेश-फ़िल्टर (client; नियम सिर्फ़ लंबाई/दर जाँचते हैं)

/// अंकों की लड़ी (बीच में एक space/-/.); इनमें से फ़ोन नंबर [_phoneSpans] चुनता है
final _digitRun = RegExp(r'\d+(?:[\s\-.]\d+)*');
final _email = RegExp(r'[\w.+-]+@[\w-]+\.[\w.]+');
final _link = RegExp(r'(https?://\S+|www\.\S+|(?:wa|t)\.me/\S+|\b[a-z0-9-]+(?:\.[a-z0-9-]+)*\.(?:com|net|org|in|me|ly|co|app|link|gl)\b(?:/\S*)?)', caseSensitive: false);

/// देवनागरी अंक → 0-9 (लंबाई वही, इसलिए जगह भी वही)
String _asciiDigits(String t) => t.replaceAllMapped(RegExp('[०-९]'), (m) => '${m.group(0)!.codeUnitAt(0) - 0x0966}');

/// भारतीय मोबाइल नंबर कहाँ-कहाँ है: 6–9 से शुरू 10 अंक (आगे 91/0 भी), टुकड़ों में या एक-एक अंक दूर लिखा हो तब भी।
/// वर्षों की सूची ("1757 1857 1947") या पदों की संख्या नंबर नहीं मानी जाती।
List<(int, int)> _phoneSpans(String text) {
  final t = _asciiDigits(text);
  final out = <(int, int)>[];
  for (final run in _digitRun.allMatches(t)) {
    final toks = [for (final m in RegExp(r'\d+').allMatches(run.group(0)!)) (run.start + m.start, run.start + m.end, m.group(0)!)];
    for (var i = 0; i < toks.length; i++) {
      var joined = '';
      for (var j = i; j < toks.length; j++) {
        joined += toks[j].$3;
        if (joined.length > 13) break;
        final core = joined.replaceFirst(RegExp(r'^(?:0?91|0)(?=\d{10}$)'), '');
        if (core.length != 10 || !RegExp('^[6-9]').hasMatch(core)) continue;
        final lens = [for (var k = i; k <= j; k++) toks[k].$3.length];
        final body = joined.length > 10 && lens.length > 1 && lens.first <= 3 ? lens.sublist(1) : lens;
        if (body.every((n) => n >= 3) || lens.every((n) => n == 1)) {
          out.add((toks[i].$1, toks[j].$2));
          i = j;
          break;
        }
      }
    }
  }
  return out;
}

/// गाली के शब्द (हिंदी/रोमन/अंग्रेज़ी) — सूची छोटी रखी है; Report से बाकी पकड़ में आता है
const abuseWords = [
  'चूतिया', 'चुतिया', 'मादरचोद', 'बहनचोद', 'भेनचोद', 'भोसड़ी', 'भोसडी', 'गांडू', 'गाण्डू', 'हरामी', 'हरामज़ादा',
  'हरामजादा', 'कमीना', 'कमीने', 'रंडी', 'लौड़ा', 'लौडा', 'लंड',
  'chutiya', 'chutiye', 'madarchod', 'mc', 'bc', 'behenchod', 'bhenchod', 'bhosdi', 'bhosdike', 'gandu', 'harami', 'haramzada',
  'kamina', 'kamine', 'randi', 'lauda', 'lund', 'fuck', 'fucking', 'shit', 'bitch', 'bastard', 'asshole', 'dick',
];

/// • रोमन: पूरा शब्द। 'bc'/'mc' केवल छोटे अक्षरों में और अंक के बाद नहीं ("300 BC", "BC आयोग" गाली नहीं)।
/// • हिंदी: शब्द की शुरुआत से ("ब्लंडर" नहीं); छोटे शब्द पूरे हों तभी ("लंडन" नहीं)।
final _abuseRe = [
  for (final w in abuseWords)
    if (w == 'bc' || w == 'mc')
      RegExp('(?<![\\d\\w])(?<!\\d\\s)$w\\b')
    else if (RegExp(r'^[a-z]+$').hasMatch(w))
      RegExp('\\b$w\\b', caseSensitive: false)
    else
      RegExp('(?<![\\u0900-\\u0963])$w${w.length <= 4 ? '(?![\\u0900-\\u0963])' : ''}'),
];

class MaskResult {
  const MaskResult(this.text, {this.phone = false, this.abuse = false});
  final String text;
  final bool phone, abuse;
}

MaskResult maskMessage(String input) {
  var t = input.trim();
  var phone = false, abuse = false;
  String dots(Match m) => '•' * min(m.group(0)!.length, 10);
  if (_email.hasMatch(t) || _link.hasMatch(t)) {
    phone = true;
    t = t.replaceAllMapped(_email, dots).replaceAllMapped(_link, dots);
  }
  for (final (a, b) in _phoneSpans(t).reversed) {
    phone = true;
    t = t.replaceRange(a, b, '•' * min(b - a, 10));
  }
  for (final re in _abuseRe) {
    if (re.hasMatch(t)) {
      abuse = true;
      t = t.replaceAllMapped(re, (m) => '*' * m.group(0)!.runes.length);
    }
  }
  return MaskResult(t, phone: phone, abuse: abuse);
}

/// दो संदेशों की छिपी दूरी — कितने सेकंड बाकी (0 = भेज सकते)
int secondsUntilNextMessage(DateTime? last, DateTime now) {
  if (last == null) return 0;
  final left = CloudBudget.messageGap - now.difference(last);
  return left.isNegative ? 0 : left.inSeconds + 1;
}

/// username: 3–20, a-z 0-9 _
final usernameRe = RegExp(r'^[a-z0-9_]{3,20}$');

String? usernameError(String u) {
  if (u.length < 3) return 'un_short';
  if (u.length > 20) return 'un_long';
  if (!usernameRe.hasMatch(u)) return 'un_chars';
  return null;
}

/// रैंक-बदलाव: पिछले सप्ताह से (धनात्मक = ऊपर गए)
int? rankDelta(int? lastWeek, int? now) => (lastWeek == null || now == null) ? null : lastWeek - now;

/// ग्रुप का code: 6 अक्षर (0/O, 1/I जैसे उलझन वाले नहीं)
String makeGroupCode(Random r) {
  const a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  return [for (var i = 0; i < 6; i++) a[r.nextInt(a.length)]].join();
}
