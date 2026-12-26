// खंड H (निदेशक, 20 दिसं 2026): Direct APK के प्रो-ताले — एक ही जगह से तय।
//
// जड़-कारण (क्यों Direct APK में सब मुफ़्त दिखता था):
//   1. ताला केवल मास्टर-बैंक के टॉपिक/पेपर पर था (premium-direct शाखा, master_screens.dart) — और वह भी केवल छूने पर,
//      सूची में कोई 🔒 नहीं। पढ़ाई टैब (नोट्स/वन-लाइनर/MCQ), PYQ-अभ्यास, पुराने v0.3 पन्ने बिना किसी जाँच के।
//   2. पेपर (PaperAccess.trialAllFree), आर्केड (ArcadeHostRules.trialAllFree), Essential Kit — 2 दिसं (v0.3.2) के
//      "Pro आने तक सब मुफ़्त ट्रायल" वाले स्विच, जो कभी Direct flavor/प्रीमियम से जुड़े ही नहीं (हमेशा true)।
//   अब: हर ताला इसी फ़ाइल की एक जाँच से; Play/constable build में कोई ताला नहीं (Premium.enabled = केवल direct)।
//
// ⚑ निदेशक का स्विच: [kDirectProLocks]। true = Direct APK में ताले चालू (डिफ़ॉल्ट, निदेशक 20 दिसं: "पैसे के लिए
//   अनलॉकर के ज़रिए परचेज़ होना था")। false = Direct में भी सब मुफ़्त (पुराना ट्रायल)। बदलने के दो तरीक़े:
//   (क) नीचे की पंक्ति में `defaultValue: true` → false, या (ख) बिल्ड में `--dart-define=OPREP_PRO_LOCKS=false`।
// अनलॉक-कोड का सत्यापन (premium.dart) जस का तस — यहाँ केवल "कहाँ ताला" तय होता है।
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../content/models.dart';
import 'premium.dart';
import 'trial.dart';

/// ⚑ Direct APK में प्रो-ताले चालू? (एक पंक्ति का स्विच — ऊपर देखें)
const kDirectProLocks = bool.fromEnvironment('OPREP_PRO_LOCKS', defaultValue: true);

/// फ़्री-प्रो दस्तावेज़ v1.2 भाग 10.3: मुफ़्त वालों के 3 खेल (बाकी सब प्रो)। Math Gym पूरा खुला (ट्रैक-स्तर का ताला package में नहीं)।
const kFreeArcadeGames = {'math_gym', 'word_rain', 'monster_battle'};

class ProAccess {
  ProAccess._();

  /// टेस्ट: ताले चालू/बंद (null = असली हिसाब)
  @visibleForTesting
  static bool? debugEnforce;

  /// टेस्ट: प्रो ख़रीदा हुआ (null = असली कोड)
  @visibleForTesting
  static bool? debugPaid;

  /// ताले लग रहे हैं? = Direct flavor + secret वाला build + स्विच चालू
  static bool get enforced => debugEnforce ?? (kDirectProLocks && Premium.instance.enabled);

  /// छात्र ने सच में प्रो खोला है (मान्य अनलॉक-कोड)। Play build में हमेशा false — Play वाले "प्रो" नहीं, बस बिना ताले।
  static bool get paid => debugPaid ?? (Premium.instance.enabled && Premium.instance.active(Trial.instance.on ? Trial.instance.now().toLocal() : null));

  /// टेस्ट: महीना चल रहा/ख़त्म (null = असली हिसाब)
  @visibleForTesting
  static bool? debugTrial;

  /// पहला मुफ़्त महीना चल रहा है? (trial.dart का स्विच बंद हो तो कभी नहीं)
  static bool get inTrial => enforced && Trial.instance.on && (debugTrial ?? Trial.instance.active);

  /// सब खुला? (ताले बंद, प्रो, या पहला मुफ़्त महीना)
  static bool get unlocked => !enforced || paid || inTrial;

  /// महीना ख़त्म और प्रो नहीं: 25 दिसं वाले नए ताले (रोज़ की क्विज़/पेपर की गिनती, बॉस, कमज़ोर टॉपिक, चैलेंज…) केवल यहीं।
  /// स्विच बंद = हमेशा false, यानी पहले जैसा ऐप।
  static bool get strict => Trial.instance.on && !unlocked;

  /// विषय के पेड़-क्रम में स्थान [rank] (0 से) मुफ़्त है?
  static bool freeRank(int rank) => rank < kFreeTopicsPerSubject;

  /// टॉपिक का स्थान उसके विषय के सारे भागों में (0 से)
  static int topicRank(Topic t) {
    var i = 0;
    for (final c in t.chapter.subject.chapters) {
      for (final x in c.topics) {
        if (identical(x, t) || x.id == t.id) return i;
        i++;
      }
    }
    return i;
  }

  /// विषय के मुफ़्त टॉपिक (हर विषय के पहले [kFreeTopicsPerSubject])
  static bool topicFree(Topic t) => freeRank(topicRank(t));

  static bool topicOpen(Topic t) => unlocked || topicFree(t);

  /// पूरा भाग: तभी खुला जब उसके सारे टॉपिक मुफ़्त हों (या प्रो)
  static bool chapterOpen(Chapter c) => unlocked || c.topics.every(topicFree);

  /// पूरा विषय: प्रो, या विषय में कुल ≤ मुफ़्त-गिनती टॉपिक (बिना टॉपिक वाले विषय = खुले; नियम टॉपिक पर ही बँधता है)
  static bool subjectOpen(Subject s) => unlocked || s.topics.length <= kFreeTopicsPerSubject;

  /// मास्टर-बैंक टॉपिक ([rank] = MSubject.topicRank)
  static bool masterTopicOpen(int rank) => unlocked || freeRank(rank);

  /// आर्केड खेल
  static bool gameOpen(String gameId) => unlocked || kFreeArcadeGames.contains(gameId);

  /// आर्केड में बंद खेल (ताले न हों = ख़ाली)
  static Set<String> lockedGames(Iterable<String> all) => unlocked ? const {} : {for (final g in all) if (!kFreeArcadeGames.contains(g)) g};
}
