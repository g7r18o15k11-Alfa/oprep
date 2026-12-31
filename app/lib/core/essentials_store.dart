import 'safe_notifier.dart';
import 'package:material_ui/material_ui.dart';

import '../content/essentials.dart';
import '../engine/leitner.dart';
import 'coins.dart';
import 'storage.dart';

/// OP Essentials की प्रगति (इसी फ़ोन में): कार्ड-वार Leitner स्थिति, पूरे पक्के डेक, सिक्कों से खुले स्तर,
/// और रोज़ कितने कार्ड दोहराए (शुरुआत-स्तर के मिशन-सुझाव "आज के 20 Essential कार्ड" के लिए)।
class EssentialsStore extends ChangeNotifier with SafeNotifier {
  EssentialsStore(this._store, this._clock, this._coins);
  final Store _store;
  final Clock _clock;
  final CoinLedger _coins;
  static const key = 'oprep_essentials_v1';

  final Map<String, CardState> cards = {};
  final Set<String> decksDone = {};
  final Set<String> unlocked = {}; // 'kit|level'
  final Map<String, int> reviewedByDay = {};

  /// डेक के 3 काम (निदेशक 20 दिसं): कितने हुए। bit: सीखें=1, फ़्लैश कार्ड=2, तेज़ परीक्षा=4। तीनों हों → डेक "पूरा" (हरा)।
  /// यह "पक्का" (लगातार 2 सही) से अलग है — पहली बार करते ही प्रगति दिखे।
  static const stepLearn = 1, stepFlash = 2, stepTest = 4, stepAll = 7;
  final Map<String, int> stepMask = {};

  int stepsDone(String deckId) {
    final m = stepMask[deckId] ?? 0;
    return (m & 1) + ((m >> 1) & 1) + ((m >> 2) & 1);
  }

  bool hasStep(String deckId, int step) => ((stepMask[deckId] ?? 0) & step) != 0;

  /// तीनों काम हो चुके (या पुराना पूरा-पक्का डेक)
  bool deckComplete(String deckId) => (stepMask[deckId] ?? 0) == stepAll || decksDone.contains(deckId);

  /// डेक की प्रगति 0–1 = कितने काम हुए / 3 (पूरा-पक्का हो तो 1)
  double deckProgress(String deckId) => decksDone.contains(deckId) ? 1 : stepsDone(deckId) / 3;

  /// किट की प्रगति = सब डेकों के कामों का औसत
  double kitProgress(Iterable<EssDeck> decks) {
    final l = decks.toList();
    if (l.isEmpty) return 0;
    return l.fold<double>(0, (a, d) => a + deckProgress(d.id)) / l.length;
  }

  void markStep(String deckId, int step) {
    final before = stepMask[deckId] ?? 0;
    if (before & step != 0) return;
    stepMask[deckId] = before | step;
    _save();
  }

  int get today => dayNum(_clock.now());
  CardState? state(String id) => cards[id];

  void load() {
    final j = _store.read(key);
    if (j == null) return;
    try {
      (j['c'] as Map? ?? const {}).forEach((k, v) => cards['$k'] = CardState.fromJson(v as List));
    } catch (_) {/* ख़राब — नई शुरुआत */}
    decksDone.addAll(List<String>.from(j['d'] as List? ?? const []));
    unlocked.addAll(List<String>.from(j['u'] as List? ?? const []));
    (j['r'] as Map? ?? const {}).forEach((k, v) => reviewedByDay['$k'] = (v as num).toInt());
    (j['p'] as Map? ?? const {}).forEach((k, v) => stepMask['$k'] = (v as num).toInt());
  }

  void _save() {
    final cutoff = dayKey(_clock.now().subtract(const Duration(days: 30)));
    reviewedByDay.removeWhere((k, _) => k.compareTo(cutoff) < 0);
    _store.writeLater(key, () => {
          'c': cards.map((k, v) => MapEntry(k, v.toJson())),
          'd': decksDone.toList(),
          'u': unlocked.toList(),
          'r': reviewedByDay,
          'p': stepMask,
        });
    notifyListeners();
  }

  int get reviewedToday => reviewedByDay[dayKey(_clock.now())] ?? 0;

  /// एक उत्तर (फ़्लैशकार्ड "याद था/नहीं" या तेज़ परीक्षा)। सिक्के: नया पक्का कार्ड +1 (एक बार), पूरा डेक पक्का +20 (एक बार)।
  ({bool newPakka, bool deckDone}) record(EssDeck deck, EssCard card, bool correct) {
    final before = cards[card.id];
    var s = review(before, correct, today);
    var newPakka = false;
    if (s.pakka && !s.coined) {
      s = CardState(box: s.box, streak: s.streak, due: s.due, pakka: true, coined: true, seen: s.seen);
      _coins.earn('ess_card', KitPrices.cardPakka, ref: card.id, popup: false);
      newPakka = true;
    }
    cards[card.id] = s;
    final d = dayKey(_clock.now());
    reviewedByDay[d] = (reviewedByDay[d] ?? 0) + 1;
    var deckDone = false;
    if (!decksDone.contains(deck.id) && deck.cards.every((c) => cards[c.id]?.pakka == true)) {
      decksDone.add(deck.id);
      _coins.earn('ess_deck', KitPrices.deckPakka, ref: deck.id);
      deckDone = true;
    }
    _save();
    return (newPakka: newPakka, deckDone: deckDone);
  }

  /// स्तर खुला? शुरुआत हमेशा; ट्रायल/Pro में सब; वरना ख़रीदा हुआ
  bool canOpen(String kit, KitLevel l, {bool pro = false}) =>
      l == KitLevel.beginner || pro || KitPrices.trialAllFree || unlocked.contains('$kit|${l.name}');

  /// सिक्कों से स्तर खोलें (ट्रायल में 0)
  bool unlock(String kit, KitLevel l, {bool pro = false}) {
    if (canOpen(kit, l, pro: pro) && unlocked.contains('$kit|${l.name}')) return true;
    final price = KitPrices.charge(l, pro: pro);
    if (!_coins.spendFor('ess_unlock', price, ref: '$kit|${l.name}')) return false;
    unlocked.add('$kit|${l.name}');
    _save();
    return true;
  }

  void reset() {
    cards.clear();
    decksDone.clear();
    unlocked.clear();
    reviewedByDay.clear();
    stepMask.clear();
    notifyListeners();
  }
}
