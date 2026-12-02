import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// सवाल-जवाब — शुद्ध नियम (टेस्ट योग्य): कौन जवाब दे सकता है, "सत्यापित" कब, दैनिक सीमाएँ, फ़ोटो छोटी करना।
/// सुरक्षा-नियम (firestore.rules, qa…) यही संख्याएँ जाँचते हैं। ढाँचा: FIREBASE.md §13।
class QaRules {
  /// जवाब देने के लिए: कम-से-कम 60% सही, कम-से-कम 50 प्रश्न हल किए, सर्वर पर कम-से-कम 100 कमाए सिक्के
  static const eligPct = 60;
  static const minAttempts = 50;
  static const minEarned = 100;

  /// 3 योग्य छात्र "सही" कहें → सत्यापित (या पूछने वाला ख़ुद)
  static const verifyVotes = 3;

  /// 3 शिकायत → अपने-आप छिपे
  static const hideReports = 3;

  /// दैनिक सीमा (नियम भी): 10 सवाल, 30 जवाब, 5 फ़ोटो; सवालों में 60 s, जवाबों में 20 s की दूरी
  static const questionsPerDay = 10;
  static const answersPerDay = 30;
  static const photosPerDay = 5;
  static const questionGap = Duration(seconds: 60);
  static const answerGap = Duration(seconds: 20);

  /// पाठ की लंबाई
  static const questionMin = 5, questionMax = 600, answerMin = 2, answerMax = 800;

  /// सत्यापित जवाब पर लेखक को सिक्के (छोटी राशि) — दिन में अधिकतम
  static const answerCoins = 5;
  static const answerCoinsPerDay = 25;

  /// फ़ोटो: लंबी भुजा ≤ 1024 px, JPEG, ≤ 150 KB
  static const photoMaxPx = 1024;
  static const photoMaxBytes = 150 * 1024;

  /// सूची: आख़िरी 20, 5 मिनट cache (मुफ़्त सीमा — FIREBASE.md §9)
  static const listPage = 20;
  static const listTtl = Duration(minutes: 5);

  /// फ़ोटो 120 दिन बाद अपने-आप हटे (TTL, अगर console में चालू) — Firestore की 1 GiB मुफ़्त जगह बचे
  static const photoLife = Duration(days: 120);

  /// अपने जवाब "सत्यापित" हुए? — 30 मिनट में एक बार जाँच, 14 दिन तक
  static const myAnswersEvery = Duration(minutes: 30);
  static const myAnswersKeep = Duration(days: 14);

  /// घड़ी का अंतर (फ़ोन बनाम सर्वर) — दिन बदलने में इतना ज़्यादा मानें
  static const skew = Duration(seconds: 30);
}

/// इस फ़ोन के आँकड़े: सही उत्तर ÷ कुल उत्तर
class QaStats {
  const QaStats(this.attempted, this.correct);
  final int attempted, correct;
  int get pct => attempted == 0 ? 0 : (correct * 100 / attempted).floor();
}

enum QaGate { ok, lowAccuracy, fewAttempts, fewCoins }

/// जवाब दे सकते हैं? (कारण के साथ)
QaGate qaGate(QaStats s, {required int earned}) {
  if (s.attempted < QaRules.minAttempts) return QaGate.fewAttempts;
  if (s.pct < QaRules.eligPct) return QaGate.lowAccuracy;
  if (earned < QaRules.minEarned) return QaGate.fewCoins;
  return QaGate.ok;
}

/// "सत्यापित": 3 योग्य वोट या पूछने वाले की मुहर
bool qaVerified({required int votes, required bool byAsker}) => byAsker || votes >= QaRules.verifyVotes;

/// एक "सही है" वोट के बाद (नियम जैसा): नए वोट, सत्यापित?
({int votes, bool ok}) qaAfterVote({required int votes, required bool ok}) {
  final v = votes + 1;
  return (votes: v, ok: ok || v >= QaRules.verifyVotes);
}

/// एक शिकायत के बाद: गिनती, छिपे?
({int reports, bool hidden}) qaAfterReport(int reports) {
  final r = reports + 1;
  return (reports: r, hidden: r >= QaRules.hideReports);
}

/// दैनिक गिनती (qaUser): नया दिन? अगली गिनती क्या भेजें? — null = सीमा पूरी/जल्दी
class QaCounter {
  const QaCounter({required this.dayStart, required this.qN, required this.aN, required this.iN, this.lastQ, this.lastA});
  final DateTime dayStart;
  final int qN, aN, iN;
  final DateTime? lastQ, lastA;

  bool newDay(DateTime now) => now.difference(dayStart) - QaRules.skew >= const Duration(hours: 24);

  /// सवाल पूछना: null = ठीक; वरना कारण-key और (प्रतीक्षा हो तो) सेकंड
  (String, int)? canAsk(DateTime now, {bool photo = false}) {
    final nd = newDay(now);
    if (!nd && qN >= QaRules.questionsPerDay) return ('qa_cap_q', 0);
    if (photo && !nd && iN >= QaRules.photosPerDay) return ('qa_cap_img', 0);
    final wait = _wait(lastQ, QaRules.questionGap, now);
    if (wait > 0) return ('qa_wait', wait);
    return null;
  }

  (String, int)? canAnswer(DateTime now) {
    if (!newDay(now) && aN >= QaRules.answersPerDay) return ('qa_cap_a', 0);
    final wait = _wait(lastA, QaRules.answerGap, now);
    if (wait > 0) return ('qa_wait', wait);
    return null;
  }

  static int _wait(DateTime? last, Duration gap, DateTime now) {
    if (last == null) return 0;
    final left = gap + QaRules.skew ~/ 6 - now.difference(last);
    return left.isNegative ? 0 : left.inSeconds + 1;
  }
}

/// सवाल का id: नया पहले (Firestore बिना orderBy के id-क्रम देता है — composite index नहीं चाहिए)
String qaId(DateTime now, Random r) {
  final inv = (9999999999999 - now.millisecondsSinceEpoch).toString().padLeft(13, '0');
  const a = 'abcdefghijkmnpqrstuvwxyz23456789';
  return '$inv${[for (var i = 0; i < 4; i++) a[r.nextInt(a.length)]].join()}';
}

/// "5 मिनट पहले" जैसा — (key, संख्या)
(String, int) qaAgo(DateTime at, DateTime now) {
  final d = now.difference(at);
  if (d.inMinutes < 1) return ('qa_ago_now', 0);
  if (d.inHours < 1) return ('qa_ago_min', d.inMinutes);
  if (d.inDays < 1) return ('qa_ago_hr', d.inHours);
  return ('qa_ago_day', d.inDays);
}

// ---------------------------------------------------------------- फ़ोटो (Storage नहीं — फ़ोन पर ही छोटी)

/// कोई भी फ़ोटो → JPEG, लंबी भुजा ≤ 1024 px, ≤ 150 KB (गुणवत्ता 82 से घटाकर, फिर आकार 80% करके)।
/// null = फ़ोटो पढ़ी नहीं जा सकी / इतनी छोटी नहीं हो सकी। isolate में चलाएँ (compute) — UI न अटके।
Uint8List? compressPhoto(Uint8List input, {int maxPx = QaRules.photoMaxPx, int maxBytes = QaRules.photoMaxBytes}) {
  img.Image? src;
  try {
    src = img.decodeImage(input);
  } catch (_) {
    src = null;
  }
  if (src == null) return null;
  src = img.bakeOrientation(src);
  var side = max(src.width, src.height) > maxPx ? maxPx : max(src.width, src.height);
  for (var round = 0; round < 6; round++) {
    final scaled = max(src.width, src.height) <= side
        ? src
        : (src.width >= src.height ? img.copyResize(src, width: side, interpolation: img.Interpolation.average) : img.copyResize(src, height: side, interpolation: img.Interpolation.average));
    for (final q in const [82, 70, 60, 50, 40]) {
      final out = img.encodeJpg(scaled, quality: q);
      if (out.length <= maxBytes) return out;
    }
    side = (side * 0.8).floor();
    if (side < 200) break;
  }
  return null;
}

/// JPEG का आकार (px) — जाँच/टेस्ट के लिए
(int, int)? photoSize(Uint8List jpg) {
  final d = img.decodeJpg(jpg);
  return d == null ? null : (d.width, d.height);
}
