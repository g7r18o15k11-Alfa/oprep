import 'safe_notifier.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_avatar/oprep_avatar.dart';

import 'storage.dart';

/// सिक्के सिर्फ़ पढ़ाई से मिलते हैं — कभी पैसे से नहीं ख़रीदे जा सकते (निदेशक का पक्का फ़ैसला)।
/// दैनिक सीमा: कोई नहीं (निदेशक, 26 नवंबर 2026)। मूल्य-तालिका: नीचे (निदेशक ने बाद में तय करने
/// को कहा था; v0.2 के लिए CORE ने यह तालिका रखी — बदलनी हो तो सिर्फ़ यहीं बदलें)।
class CoinRules {
  /// हर 1 मिनट की असली (active) पढ़ाई — ऐप की study screens में। निदेशक (29 नवंबर 2026): 5 मिनट की जगह
  /// हर मिनट पर छोटे इनाम, ताकि आलसी छात्र भी शुरू करें। दर वही रही (120 सिक्के/घंटा), इसलिए लेवल-तालिका नहीं बदली।
  static const studyPerMin = 2;
  static const noteRead = 10; // एक टॉपिक के नोट्स पढ़ने पर (उसी टॉपिक पर दिन में एक बार)
  static const oneliners25 = 5; // हर 25 वन-लाइनर दोहराने पर
  /// v0.3.9 (निदेशक: "इनाम सिर्फ़ असली पढ़ाई पर"): वन-लाइनर का पन्ना तभी गिना जाता है (और ऊपर के सिक्के) जब उस पर हर
  /// पंक्ति के लिए कम-से-कम इतने सेकंड रुके — 10 पंक्ति ≈ 25 से, 20 ≈ 50 से। दर वही: 10 का पन्ना ≈ 2, 20 का ≈ 4 सिक्के।
  static const olReadSecPerLine = 2.5;
  /// 20 दिसं 2026 (निदेशक, फ़ोन-जाँच: "50 वन-लाइनर दोहराए, पुष्टि आई, पर आज पर ✔ नहीं आया"): आज के मिशन की गिनती का
  /// अपना हल्का नियम — हर पंक्ति पर कम-से-कम इतने सेकंड (10 का पन्ना ≈ 10 s)। पहले मिशन-गिनती भी ऊपर के 2.5 s वाले
  /// सिक्का-नियम से बँधी थी, इसलिए सामान्य गति से पढ़ने पर भी गिनती 0 रहती थी। सिक्के अब भी केवल [olReadSecPerLine] पर।
  static const olCountSecPerLine = 1.0;
  static const quizCorrect = 2; // क्विज़/टेस्ट में हर सही उत्तर
  static const dailyPaperDone = 50; // रोज़ का पूरा पेपर जमा करने पर (सही उत्तरों के अलावा)
  static const mockDone = 100; // साप्ताहिक मॉक / पूरा PYQ पेपर जमा करने पर
  static const mistakeFixed = 5; // ग़लत प्रश्न "पक्का" होने पर
  static const missionTask = 5; // आज के मिशन का हर काम
  static const missionAll = 25; // पूरा मिशन
  static const weekTask = 20; // इस हफ़्ते का हर काम
  static const weekAll = 100; // हफ़्ते के सारे काम
  static const star = 10; // टॉपिक का हर नया ⭐
  static const bossWin = 50; // बॉस चैलेंज जीतने पर (80%+)

  // ---- v0.3.1 (REPORT §6.1): दोनों "बोनस खाते" में (CoinLedger.bonusReason) — बटुए में जुड़ते हैं, पर लेवल/रैंक में नहीं।
  /// अभ्यास-क्विज़ में लगातार सही (combo) — तय क़दमों का बोनस (गुणा नहीं): 3 लगातार +5 · 5 लगातार +10 ·
  /// 10 लगातार +20 · फिर हर 5 पर +20। ग़लत उत्तर पर लड़ी फिर से शुरू, कुछ कटता नहीं। सिर्फ़ अभ्यास (परीक्षा-मोड/
  /// मॉक में नहीं), सिर्फ़ सामग्री-पैक के प्रश्न; जमा करने पर एक साथ जुड़ता है।
  static int comboBonus(int streak) => switch (streak) {
        3 => 5,
        5 => 10,
        10 => 20,
        _ => streak > 10 && streak % 5 == 0 ? 20 : 0,
      };

  /// स्टडी रूम का "सरप्राइज़ बक्सा" (कभी-कभी): टाइमर में ≥25 असली (गिने गए) मिनट के बाद, 50% संभावना,
  /// 5–20 बोनस सिक्के, दिन में अधिकतम 1 बार।
  static const surpriseMinMinutes = 25;
  static const surpriseMin = 5;
  static const surpriseMax = 20;
  static const surpriseChance = .5;

  /// "सिक्के कैसे मिलते हैं" तालिका (My Progress में दिखती है): (l10n key, सिक्के)
  static const table = <(String, int)>[
    ('cr_study', studyPerMin),
    ('cr_note', noteRead),
    ('cr_ol', oneliners25),
    ('cr_quiz', quizCorrect),
    ('cr_paper', dailyPaperDone),
    ('cr_mock', mockDone),
    ('cr_mistake', mistakeFixed),
    ('cr_task', missionTask),
    ('cr_mission', missionAll),
    ('cr_week_task', weekTask),
    ('cr_week', weekAll),
    ('cr_star', star),
    ('cr_boss', bossWin),
    ('cr_ess_card', 1), // OP Essentials: कार्ड पक्का (KitPrices.cardPakka)
    ('cr_ess_deck', 20), // OP Essentials: पूरा डेक पक्का (KitPrices.deckPakka)
  ];
}

/// लेवल — oprep_avatar का LevelSystem / kLevelTable (एक ही स्रोत)। कुल **कमाए** सिक्कों से
/// (ख़र्च करने पर लेवल/रैंक नहीं घटता; 2x पावर-अप के बोनस सिक्के लेवल/रैंक में नहीं गिने जाते)।
class Levels {
  static List<String> get names => [for (final i in kLevelTable) i.nameEn];
  static List<int> get thresholds => [for (final i in kLevelTable) i.minTotalEarned];
  static int index(int earned) => LevelSystem.levelFor(earned).index;
  static WarriorLevel level(int earned) => LevelSystem.levelFor(earned);
  static String name(int earned, [String lang = 'en']) => LevelSystem.info(LevelSystem.levelFor(earned)).name(lang);
  static int? toNext(int earned) {
    final p = LevelSystem.progress(earned);
    return p.isMax ? null : p.coinsToNext;
  }

  static double progress(int earned) => LevelSystem.progress(earned).fraction;
}

class CoinEntry {
  CoinEntry(this.ts, this.reason, this.amount, [this.ref]);
  final int ts;
  final String reason; // CoinRules key जैसे 'study5', 'quiz', 'shop:<item>'
  final int amount; // ख़र्च पर ऋणात्मक
  final String? ref;

  Map<String, Object?> toJson() => {'t': ts, 'r': reason, 'a': amount, if (ref != null) 'f': ref};
  static CoinEntry fromJson(Map<String, dynamic> j) =>
      CoinEntry((j['t'] as num).toInt(), j['r'] as String, (j['a'] as num).toInt(), j['f'] as String?);
}

/// सिक्कों का खाता — हर प्रविष्टि का कारण साथ में।
class CoinLedger extends ChangeNotifier with SafeNotifier {
  CoinLedger(this._store, this._clock);
  final Store _store;
  final Clock _clock;
  static const _key = 'oprep_coins_v2';
  static const _keep = 400;

  int earned = 0;
  int spent = 0;
  final Map<String, int> byReason = {};
  final Map<String, int> byDay = {};

  /// दिन-वार, 2x बोनस छोड़कर (लीडरबोर्ड के साप्ताहिक सिक्के)
  final Map<String, int> rankByDay = {};
  int rankOn(String day) => rankByDay[day] ?? byDay[day] ?? 0;
  List<CoinEntry> recent = [];
  Set<String> owned = {}; // दुकान की gear चीज़ें
  Set<String> equippedSet = {};
  Map<String, int> powerUps = {}; // पावर-अप id -> गिनती
  int? boostUntilMs; // 2x सिक्के कब तक
  int bonusEarned = 0; // 2x पावर-अप से मिले अतिरिक्त सिक्के (ख़र्च हो सकते हैं, रैंक/लेवल में नहीं)
  static const bonusReason = 'bonus2x';

  /// Coin Loot चैलेंज में जीते सिक्के (entry से ऊपर का लाभ) — ख़र्च हो सकते हैं, रैंक/लेवल/लीडरबोर्ड में नहीं (निदेशक)
  int lootEarned = 0;
  static const lootReason = 'coinloot';

  /// v0.3.3 चुनौती जीतने का बोनस (challengeWinCoins) — Coin Loot की जीत जैसा: ख़र्च हो सकते हैं, रैंक/लेवल/लीडरबोर्ड में नहीं
  int challengeEarned = 0;
  static const challengeReason = 'challenge';
  String? get equipped => equippedSet.isEmpty ? null : equippedSet.join(',');

  /// सिक्के मिलने पर पॉप-अप के लिए (UI सुनता है)
  final ValueNotifier<CoinEntry?> lastEarn = ValueNotifier(null);

  int get balance => earned - spent;

  /// रैंक/लेवल के लिए: पढ़ाई से कमाए (2x बोनस छोड़कर)
  int get rankEarned => earned - bonusEarned - lootEarned - challengeEarned;
  int get levelIndex => Levels.index(rankEarned);
  WarriorLevel get level => Levels.level(rankEarned);
  String levelNameIn(String lang) => Levels.name(rankEarned, lang);
  String get levelName => Levels.name(rankEarned);
  bool boostActive(DateTime now) => boostUntilMs != null && now.millisecondsSinceEpoch < boostUntilMs!;
  int earnedOn(String day) => byDay[day] ?? 0;

  void load() {
    final j = _store.read(_key);
    if (j == null) return;
    earned = (j['earned'] as num?)?.toInt() ?? 0;
    spent = (j['spent'] as num?)?.toInt() ?? 0;
    byReason
      ..clear()
      ..addAll(intMap(j['byReason']));
    byDay
      ..clear()
      ..addAll(intMap(j['byDay']));
    rankByDay
      ..clear()
      ..addAll(intMap(j['rankByDay']));
    recent = [for (final e in (j['recent'] as List? ?? const [])) CoinEntry.fromJson(e as Map<String, dynamic>)];
    owned = Set<String>.from(j['owned'] as List? ?? const []);
    equippedSet = ShopCatalog.sanitize(Set<String>.from(j['equippedSet'] as List? ?? const []), owned: owned);
    powerUps = intMap(j['pu']);
    boostUntilMs = (j['boost'] as num?)?.toInt();
    bonusEarned = (j['bonus'] as num?)?.toInt() ?? 0;
    lootEarned = (j['loot'] as num?)?.toInt() ?? 0;
    challengeEarned = (j['chw'] as num?)?.toInt() ?? 0;
  }

  Map<String, Object?> _json() => {
        'earned': earned,
        'spent': spent,
        'byReason': byReason,
        'byDay': byDay,
        'rankByDay': rankByDay,
        'recent': [for (final e in recent) e.toJson()],
        'owned': owned.toList(),
        'equippedSet': equippedSet.toList(),
        'pu': powerUps,
        'boost': boostUntilMs,
        'bonus': bonusEarned,
        'loot': lootEarned,
        'chw': challengeEarned,
      };

  void _save() => _store.writeLater(_key, _json);

  void earn(String reason, int amount, {String? ref, bool popup = true}) {
    if (amount <= 0) return;
    final now = _clock.now();
    earned += amount;
    if (reason == bonusReason) bonusEarned += amount;
    byReason[reason] = (byReason[reason] ?? 0) + amount;
    final d = dayKey(now);
    final prevRank = rankOn(d);
    byDay[d] = (byDay[d] ?? 0) + amount;
    rankByDay[d] = prevRank + (reason == bonusReason ? 0 : amount);
    final e = CoinEntry(now.millisecondsSinceEpoch, reason, amount, ref);
    recent.insert(0, e);
    if (recent.length > _keep) recent = recent.sublist(0, _keep);
    _save();
    if (popup) lastEarn.value = e;
    notifyListeners();
  }

  /// दुकान से ख़रीद — सिर्फ़ बचे सिक्कों से; लेवल/रैंक पर असर नहीं। gear एक बार; पावर-अप गिनती में।
  bool spend(String item, int price) {
    if (price <= 0 || balance < price) return false;
    final pu = ShopCatalog.powerUp(item);
    if (pu != null) {
      if (ShopCatalog.checkBuyPowerUp(pu, totalEarned: rankEarned, spendable: balance, count: powerUps[item] ?? 0) != BuyState.canBuy) return false;
      powerUps[item] = (powerUps[item] ?? 0) + 1;
    } else {
      final it = ShopCatalog.item(item);
      if (it == null || ShopCatalog.checkBuy(it, totalEarned: rankEarned, spendable: balance, owned: owned) != BuyState.canBuy) return false;
      owned.add(item);
    }
    spent += price;
    recent.insert(0, CoinEntry(_clock.now().millisecondsSinceEpoch, 'shop', -price, item));
    _save();
    notifyListeners();
    return true;
  }

  /// दूसरे ख़र्च (जैसे OP आर्केड: arcade_unlock / arcade_energy) — सिर्फ़ बचे सिक्कों से; रैंक नहीं घटती
  bool spendFor(String reason, int price, {String? ref}) {
    if (price <= 0) return true;
    if (balance < price) return false;
    spent += price;
    byReason['-$reason'] = (byReason['-$reason'] ?? 0) + price;
    recent.insert(0, CoinEntry(_clock.now().millisecondsSinceEpoch, reason, -price, ref));
    _save();
    notifyListeners();
    return true;
  }

  /// Coin Loot: पॉट से मिले सिक्के। entry तक = entry की वापसी (ख़र्च घटता है), उससे ऊपर = जीत (बचे सिक्कों में, रैंक में नहीं)।
  /// [paid] = इस चैलेंज में दिए entry सिक्के। दिन-वार/रैंक-वार गिनती नहीं बदलती।
  void lootPayout(int payout, int paid, {String? ref}) {
    if (payout <= 0) return;
    final back = payout < paid ? payout : paid;
    final win = payout - back;
    spent -= back;
    byReason['-$lootReason'] = (byReason['-$lootReason'] ?? 0) - back;
    if (win > 0) {
      earned += win;
      lootEarned += win;
      byReason[lootReason] = (byReason[lootReason] ?? 0) + win;
    }
    recent.insert(0, CoinEntry(_clock.now().millisecondsSinceEpoch, '$lootReason+', payout, ref));
    if (recent.length > _keep) recent = recent.sublist(0, _keep);
    _save();
    notifyListeners();
  }

  /// चुनौती जीती: बोनस बचे सिक्कों में (दिन-वार/रैंक-वार गिनती नहीं बदलती)
  void challengeWin(int amount, {String? ref}) {
    if (amount <= 0) return;
    earned += amount;
    challengeEarned += amount;
    byReason[challengeReason] = (byReason[challengeReason] ?? 0) + amount;
    final e = CoinEntry(_clock.now().millisecondsSinceEpoch, challengeReason, amount, ref);
    recent.insert(0, e);
    if (recent.length > _keep) recent = recent.sublist(0, _keep);
    _save();
    lastEarn.value = e;
    notifyListeners();
  }

  void setEquipped(Set<String> s) {
    equippedSet = ShopCatalog.sanitize(s, owned: owned);
    _save();
    notifyListeners();
  }

  /// पावर-अप इस्तेमाल (अभ्यास/बैटल में ही — host जाँचता है)। true = था और घटा।
  bool usePowerUp(String id) {
    final n = powerUps[id] ?? 0;
    if (n <= 0) return false;
    powerUps[id] = n - 1;
    if (id == 'pu_coins_2x_30m') {
      boostUntilMs = _clock.now().add(const Duration(minutes: 30)).millisecondsSinceEpoch;
    }
    _save();
    notifyListeners();
    return true;
  }

  void reset() {
    earned = 0;
    spent = 0;
    byReason.clear();
    byDay.clear();
    rankByDay.clear();
    recent = [];
    owned = {};
    equippedSet = {};
    powerUps = {};
    boostUntilMs = null;
    bonusEarned = 0;
    lootEarned = 0;
    challengeEarned = 0;
    notifyListeners();
  }
}
