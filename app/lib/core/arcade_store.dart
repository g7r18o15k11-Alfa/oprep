import 'safe_notifier.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

import 'storage.dart';
import '../engine/study_first.dart';

/// खेलों की ग़लती (शब्द-बारिश, गणित-बारिश, फ़ास्ट-फ़ायर के कार्ड/तथ्य — MCQ नहीं, वे ग़लती-डायरी में) की
/// 1/3/7-दिन दोहराई। ग़लत → कल; फिर हर सही (due के दिन) पर 3 दिन, 7 दिन; तीसरी बार सही = पक्का (सूची से बाहर)।
class DrillReview {
  DrillReview({
    required this.id,
    required this.prompt,
    required this.answer,
    required this.options,
    required this.subject,
    required this.gameId,
    required this.due,
    this.step = 0,
    this.explanation,
    this.deckId,
  });
  final String id, prompt, answer, subject, gameId;
  final List<String> options;
  final String? explanation, deckId;

  /// कितनी बार due पर सही (0..2)
  int step;

  /// अगली दोहराई का दिन (dayKey)
  String due;

  static const intervals = [1, 3, 7];

  Map<String, Object?> toJson() => {
        'p': prompt, 'a': answer, 'o': options, 's': subject, 'g': gameId, 'd': due, 'n': step,
        if (explanation != null) 'x': explanation,
        if (deckId != null) 'k': deckId,
      };
  static DrillReview fromJson(String id, Map j) => DrillReview(
        id: id,
        prompt: j['p'] as String,
        answer: j['a'] as String,
        options: List<String>.from(j['o'] as List),
        subject: (j['s'] as String?) ?? 'gk',
        gameId: (j['g'] as String?) ?? '',
        due: j['d'] as String,
        step: (j['n'] as num?)?.toInt() ?? 0,
        explanation: j['x'] as String?,
        deckId: j['k'] as String?,
      );

  /// फ़ास्ट-फ़ायर का "आज की दोहराई" डेक इसी से बनता है
  DrillItem? toItem() {
    final i = options.indexOf(answer);
    if (i < 0 || options.length < 2) return null;
    return DrillItem(id: id, prompt: prompt, options: options, correctIndex: i, explanation: explanation, subject: subject, deckId: deckId, kind: DrillKind.fact);
  }
}

/// OP आर्केड (oprep_arcade) का host-डेटा: खोले गए खेल, ArcadeProgress, और रोज़ के "मज़ेदार" खेल-मिनट
/// (पढ़ाई से अलग गिने जाते हैं)। सिक्के CoinLedger में (arcade_unlock / arcade_energy)।
/// v0.3.1: खेलों की ग़लतियों की 1/3/7-दिन दोहराई ([reviews]) और "पक्का" हुए खेल-आइटम ([mastered])।
class ArcadeStore extends ChangeNotifier with SafeNotifier {
  ArcadeStore(this._store, this._clock);
  final Store _store;
  final Clock _clock;
  static const key = 'oprep_arcade_v1';

  Set<String> unlocked = {};
  ArcadeProgress progress = ArcadeProgress();
  final Map<String, int> funSecondsByDay = {};
  final Map<String, DrillReview> reviews = {};
  final Set<String> mastered = {};
  static const maxReviews = 300, maxMastered = 3000;

  /// v0.3.2: Essentials डेक → पिछले राउंडों की सही-दर (नए आख़िर में, अधिकतम 5) — "पहले ये याद कर लें"
  final Map<String, List<double>> deckRounds = {};

  void recordDeckRound(String deck, double accuracy) {
    final l = deckRounds.putIfAbsent(deck, () => []);
    l.add(double.parse(accuracy.toStringAsFixed(3)));
    while (l.length > 5) {
      l.removeAt(0);
    }
    _save();
  }

  /// पिछले 2 राउंड दोनों 70% से कम वाले डेक
  List<String> get weakDecks => [for (final e in deckRounds.entries) if (StudyFirstRule.weakDeck(e.value)) e.key];

  void load() {
    final j = _store.read(key);
    if (j == null) return;
    unlocked = Set<String>.from(j['unlocked'] as List? ?? const []);
    try {
      final p = j['progress'];
      if (p is Map) progress = ArcadeProgress.fromJson(p.cast<String, Object?>());
    } catch (_) {/* ख़राब डेटा — नई प्रगति */}
    (j['fun'] as Map? ?? const {}).forEach((k, v) => funSecondsByDay['$k'] = (v as num).toInt());
    try {
      (j['rev'] as Map? ?? const {}).forEach((k, v) => reviews['$k'] = DrillReview.fromJson('$k', v as Map));
      mastered.addAll(List<String>.from(j['mst'] as List? ?? const []));
      (j['dr'] as Map? ?? const {}).forEach((k, v) => deckRounds['$k'] = [for (final x in v as List) (x as num).toDouble()]);
    } catch (_) {/* ख़राब — दोहराई नई */}
  }

  void _save() {
    final cutoff = dayKey(_clock.now().subtract(const Duration(days: 30)));
    funSecondsByDay.removeWhere((k, _) => k.compareTo(cutoff) < 0);
    _store.write(key, {
      'unlocked': unlocked.toList(),
      'progress': progress.toJson(),
      'fun': funSecondsByDay,
      'rev': reviews.map((k, v) => MapEntry(k, v.toJson())),
      'mst': mastered.toList(),
      if (deckRounds.isNotEmpty) 'dr': deckRounds,
    });
    notifyListeners();
  }

  int get funMinutesToday => (funSecondsByDay[dayKey(_clock.now())] ?? 0) ~/ 60;
  int get funSecondsToday => funSecondsByDay[dayKey(_clock.now())] ?? 0;

  void addFun(int seconds) {
    if (seconds <= 0) return;
    final d = dayKey(_clock.now());
    funSecondsByDay[d] = (funSecondsByDay[d] ?? 0) + seconds;
    _save();
  }

  void unlock(String gameId) {
    unlocked.add(gameId);
    _save();
  }

  /// खेल के भीतर का 🎵 बटन दबा → ऐप की वही एक संगीत-सेटिंग बदले (AppState)
  void Function(bool on)? onMusic;

  void setProgress(ArcadeProgress p) {
    progress = p;
    _save();
    onMusic?.call(p.studyMusicOn);
  }

  String _inDays(int n) => dayKey(_clock.now().add(Duration(days: n)));

  /// खेल की ग़लती → कल दोहराई (पहले से हो तो फिर से शुरू)
  void addMistake(ArcadeMistake m) {
    final opts = m.options.isEmpty ? [m.answer] : m.options;
    reviews[m.itemId] = DrillReview(
      id: m.itemId,
      prompt: m.prompt,
      answer: m.answer,
      options: List<String>.from(opts),
      subject: m.subject,
      gameId: m.gameId,
      explanation: m.explanation,
      deckId: m.deckId,
      due: _inDays(DrillReview.intervals.first),
    );
    mastered.remove(m.itemId);
    if (reviews.length > maxReviews) {
      final oldest = (reviews.values.toList()..sort((a, b) => a.due.compareTo(b.due))).first;
      reviews.remove(oldest.id);
    }
    _save();
  }

  /// उत्तर: दोहराई का दिन आ गया हो और सही हो → अगला क़दम (3 दिन, 7 दिन, फिर पक्का)। ग़लत का काम [addMistake] करता है।
  void answered(String id, bool correct) {
    final r = reviews[id];
    if (r == null || !correct || r.due.compareTo(dayKey(_clock.now())) > 0) return;
    r.step++;
    if (r.step >= DrillReview.intervals.length) {
      reviews.remove(id);
      mastered.add(id);
    } else {
      r.due = _inDays(DrillReview.intervals[r.step]);
    }
    _save();
  }

  /// आज (या पहले) की बाक़ी दोहराई
  List<DrillReview> dueReviews() {
    final today = dayKey(_clock.now());
    return reviews.values.where((r) => r.due.compareTo(today) <= 0).toList()..sort((a, b) => a.due.compareTo(b.due));
  }

  /// package का नियम (3 अलग दिन, तेज़ + सही) पूरा — "पक्का" निशान
  void markMastered(String id) {
    if (!mastered.add(id)) return;
    reviews.remove(id);
    if (mastered.length > maxMastered) mastered.remove(mastered.first);
    _save();
  }

  void reset() {
    unlocked = {};
    progress = ArcadeProgress();
    funSecondsByDay.clear();
    reviews.clear();
    mastered.clear();
    notifyListeners();
  }
}
