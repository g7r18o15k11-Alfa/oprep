import '../content/essentials.dart';
import 'progress.dart';

/// "आपके लिए सुझाव" — सिक्के कहाँ लगाएँ, छात्र की कमज़ोरी देखकर।
/// संकेत: विषय/टॉपिक की पकड़ (<60%), विषय-वार बाकी ग़लतियाँ, विषय-वार धीमी गति।
/// (OP आर्केड जुड़ने पर उसके MathSkill/ArcadeProgress के कमज़ोर track भी यहीं जुड़ेंगे — [SubjectSignal.arcadeWeakTrack])

/// एक विषय के संकेत (Progress से; टेस्ट में सीधे बनाए जा सकते हैं)
class SubjectSignal {
  const SubjectSignal({
    required this.subject,
    this.attempted = 0,
    this.mastery,
    this.openMistakes = 0,
    this.answeredTimed = 0,
    this.secPerQ,
    this.weakTopic,
    this.weakTopicMastery,
    this.arcadeWeakTrack,
  });
  final String subject;
  final int attempted;
  final double? mastery; // 0..1
  final int openMistakes;
  final int answeredTimed; // गति किस आधार पर (एक-विषय टेस्टों में उत्तर दिए प्रश्न)
  final double? secPerQ;
  final String? weakTopic; // सबसे कमज़ोर टॉपिक का नाम (track चुनने के लिए)
  final double? weakTopicMastery;
  final String? arcadeWeakTrack; // आर्केड से (अभी null)
}

/// सीमाएँ — एक जगह
class AdviceRules {
  static const masteryBelow = 0.60;
  static const minAttempted = 10; // इससे कम प्रश्न = अभी अनुमान नहीं
  static const mistakesAtLeast = 8;
  static const minTimed = 10;
  static const maxCards = 3;

  /// इससे धीमा = "धीमी गति" (सेकंड/प्रश्न)
  static double slowSec(KitId k) => switch (k) {
        KitId.maths => 60,
        KitId.reasoning => 45,
        _ => 25,
      };
}

enum AdviceKind { kit, shop }

/// एक सुझाव-कार्ड
class CoinAdvice {
  const CoinAdvice({
    required this.kind,
    this.subject,
    this.kit,
    this.level = KitLevel.beginner,
    this.games = const [],
    this.track,
    this.mastery,
    this.topic,
    this.topicMastery,
    this.secPerQ,
    this.mistakes = 0,
    this.need = 0,
    this.shopItemId,
    this.shopPrice = 0,
    this.coinsShort = 0,
  });
  final AdviceKind kind;
  final String? subject;
  final KitId? kit;
  final KitLevel level;

  /// आर्केड खेल (l10n keys, जैसे ag_math_school)
  final List<String> games;

  /// गणित-शाला का track (arcade track id: pct/mul/div/frac/dec/sqcube/add/sub)
  final String? track;
  final double? mastery, topicMastery, secPerQ;
  final String? topic;
  final int mistakes;
  final double need;
  final String? shopItemId;
  final int shopPrice, coinsShort;

  int get kitPrice => KitPrices.price(level);
  bool get slow => kit != null && secPerQ != null && secPerQ! > AdviceRules.slowSec(kit!);
}

/// टॉपिक के नाम से गणित-शाला का track (arcade curriculum ids)
String? mathTrackFor(String? topic) {
  if (topic == null) return null;
  final t = topic.toLowerCase();
  const rules = [
    ('pct', ['प्रतिशत', 'percent', 'लाभ', 'हानि', 'profit', 'loss', 'ब्याज', 'interest', 'बट्टा', 'discount']),
    ('frac', ['भिन्न', 'fraction', 'अनुपात', 'ratio', 'समानुपात']),
    ('dec', ['दशमलव', 'decimal']),
    ('sqcube', ['वर्ग', 'घन', 'square', 'cube', 'घात', 'power', 'मूल', 'root']),
    ('div', ['भाग', 'division', 'divisib', 'ल.स.', 'म.स.', 'lcm', 'hcf', 'गुणनखंड']),
    ('mul', ['गुणा', 'multipl', 'सरलीकरण', 'simplif']),
    ('add', ['जोड़', 'addition', 'औसत', 'average']),
  ];
  for (final (id, keys) in rules) {
    if (keys.any(t.contains)) return id;
  }
  return null;
}

/// कमज़ोरी → सिक्कों का उपयोग। शुद्ध फ़ंक्शन; सबसे बड़ी ज़रूरत पहले, 1–3 कार्ड।
/// कुछ भी कमज़ोर नहीं तो (और सिर्फ़ तब) अवतार की दुकान का सबसे नज़दीकी सामान।
List<CoinAdvice> coinAdvice(Iterable<SubjectSignal> signals, {String? shopItemId, int shopPrice = 0, int coinsShort = 0}) {
  final byKit = <KitId, CoinAdvice>{};
  for (final sg in signals) {
    final kit = kitForSubject(sg.subject);
    if (kit == null) continue;
    var need = 0.0;
    final m = sg.attempted >= AdviceRules.minAttempted ? sg.mastery : null;
    if (m != null && m < AdviceRules.masteryBelow) {
      need += (AdviceRules.masteryBelow - m) * 100; // 42% → 18
    } else if (sg.weakTopicMastery != null) {
      need += (AdviceRules.masteryBelow - sg.weakTopicMastery!) * 50; // विषय ठीक, पर एक टॉपिक कमज़ोर
    }
    if (sg.openMistakes >= AdviceRules.mistakesAtLeast) need += (sg.openMistakes / 2).clamp(0, 25).toDouble();
    final sp = sg.answeredTimed >= AdviceRules.minTimed ? sg.secPerQ : null;
    final lim = AdviceRules.slowSec(kit);
    if (sp != null && sp > lim) need += ((sp / lim - 1) * 20).clamp(0, 20).toDouble();
    if (need <= 0) continue;
    final games = switch (kit) {
      KitId.maths => const ['ag_math_school'],
      KitId.english => const ['ag_sentence', 'ag_words_en'],
      KitId.hindi => const ['ag_words_hi'],
      _ => const <String>[],
    };
    final adv = CoinAdvice(
      kind: AdviceKind.kit,
      subject: sg.subject,
      kit: kit,
      // बहुत कमज़ोर/पता नहीं = शुरुआत (मुफ़्त); बाकी = इंटरमीडिएट
      level: (m == null || m < 0.40) ? KitLevel.beginner : KitLevel.intermediate,
      games: games,
      track: kit == KitId.maths ? (sg.arcadeWeakTrack ?? mathTrackFor(sg.weakTopic)) : null,
      mastery: m,
      topic: sg.weakTopic,
      topicMastery: sg.weakTopicMastery,
      secPerQ: sp,
      mistakes: sg.openMistakes,
      need: need,
    );
    final prev = byKit[kit];
    if (prev == null || adv.need > prev.need) byKit[kit] = adv;
  }
  final out = byKit.values.toList()..sort((a, b) => b.need.compareTo(a.need));
  if (out.isNotEmpty) return out.take(AdviceRules.maxCards).toList();
  if (shopItemId == null) return const [];
  return [CoinAdvice(kind: AdviceKind.shop, shopItemId: shopItemId, shopPrice: shopPrice, coinsShort: coinsShort)];
}

/// Progress से एक परीक्षा के विषय-संकेत
List<SubjectSignal> subjectSignals(Progress p, String exam, Iterable<String> subjects, {String Function(String topicId)? topicName}) {
  // गति: सिर्फ़ एक-विषय वाले टेस्ट (मिले-जुले टेस्ट का समय विषयों में बाँटा नहीं जा सकता)
  final dur = <String, int>{}, ans = <String, int>{};
  for (final t in p.tests) {
    if (t.exam != exam || t.bySubject.length != 1) continue;
    final sub = t.bySubject.keys.first;
    final answered = t.correct + t.wrong;
    if (answered == 0 || t.durationSec <= 0) continue;
    dur[sub] = (dur[sub] ?? 0) + t.durationSec;
    ans[sub] = (ans[sub] ?? 0) + answered;
  }
  final mist = <String, int>{};
  for (final m in p.openMistakes(exam)) {
    mist[m.subject] = (mist[m.subject] ?? 0) + 1;
  }
  final weak = p.weakTopics(exam: exam);
  return [
    for (final s in subjects)
      () {
        String? wt;
        double? wm;
        for (final (e, topic, mastery) in weak) {
          if (e != exam || !(topic == s || topic.startsWith('$s-'))) continue;
          if (wm == null || mastery < wm) {
            wt = topicName?.call(topic) ?? topic;
            wm = mastery;
          }
        }
        return SubjectSignal(
          subject: s,
          attempted: p.subjectAttempted(exam, s),
          mastery: p.subjectMastery(exam, s),
          openMistakes: mist[s] ?? 0,
          answeredTimed: ans[s] ?? 0,
          secPerQ: (ans[s] ?? 0) == 0 ? null : dur[s]! / ans[s]!,
          weakTopic: wt,
          weakTopicMastery: wm,
        );
      }(),
  ];
}
