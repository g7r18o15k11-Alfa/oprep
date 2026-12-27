// बिल्ले (achievements) — सिर्फ़ असली, इसी फ़ोन में दर्ज कामों से। कोई नक़ली गिनती नहीं।
// हर नियम का unit test: test/progress_fx_test.dart
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart' show PetEngine;

import '../../core/app_state.dart';
import '../../core/storage.dart';

enum BadgeTier { bronze, silver, gold, diamond }

enum BadgeState { earned, progress, locked }

/// एक बिल्ले की परिभाषा। नाम/शर्त के शब्द l10n में: `pg_b_<id>` (नाम), `pg_bq_<id>` (छोटी शर्त), `pg_bh_<id>` (कैसे मिलेगा)।
class BadgeDef {
  const BadgeDef(this.id, this.tier, this.icon, this.target, this.metric, {this.display});
  final String id;
  final BadgeTier tier;

  final IconData icon;
  final int target;
  final int Function(AchInput i) metric;

  /// दिखने वाली प्रगति (अभी, लक्ष्य) अगर metric से अलग हो (जैसे सटीकता: पहले 200 प्रश्न, फिर 80%)
  final (int, int) Function(AchInput i)? display;
}

/// बिल्लों के लिए छात्र का सारा असली डेटा (सादा — test में हाथ से भरा जा सके)
class AchInput {
  const AchInput({
    this.studySec = 0,
    this.bestDaySec = 0,
    this.bestStreak = 0,
    this.notesRead = 0,
    this.stars = 0,
    this.questions = 0,
    this.lastCorrect = 0,
    this.pakka = 0,
    this.tests = 0,
    this.mocks = 0,
    this.bossWins = 0,
    this.missionDays = 0,
    this.weeksWon = 0,
    this.essDecks = 0,
    this.petTests = 0,
    this.petQualified = 0,
    this.anyData = false,
  });

  /// ऐप की study screens का कुल समय (StudyTracker)
  final int studySec;

  /// किसी एक दिन का सबसे ज़्यादा समय
  final int bestDaySec;

  /// सबसे लंबी लगातार-दिन स्ट्रीक (AppState.activeDays से)
  final int bestStreak;

  /// कितने टॉपिक के नोट्स पढ़े (सब परीक्षाएँ)
  final int notesRead;

  /// कुल ⭐ (Progress.starsGiven)
  final int stars;

  /// हल किए अलग प्रश्न, और उनमें आख़िरी प्रयास सही
  final int questions, lastCorrect;

  /// पक्की हुई ग़लतियाँ
  final int pakka;

  /// कुल टेस्ट, पूरे मॉक/PYQ पेपर
  final int tests, mocks;

  /// बॉस चैलेंज 80%+ (अध्याय)
  final int bossWins;

  /// पूरा मिशन वाले दिन
  final int missionDays;

  /// कितने हफ़्ते "इस हफ़्ते के काम" सारे पूरे
  final int weeksWon;

  /// पक्के Essentials डेक
  final int essDecks;

  /// दर्ज PET टेस्ट, और जिनमें सारे इवेंट पास
  final int petTests, petQualified;

  /// कुछ भी डेटा है? (सारा डेटा मिटाने के बाद पुराने बिल्ले न दिखें)
  final bool anyData;

  int get accuracyPct => questions == 0 ? 0 : (lastCorrect * 100 / questions).floor();

  static AchInput fromApp(AppState st) {
    final p = st.progress;
    var stars = 0;
    for (final v in p.starsGiven.values) {
      for (var b = v; b > 0; b >>= 1) {
        stars += b & 1;
      }
    }
    var petQ = 0;
    for (final e in st.physical.pet) {
      try {
        if (PetEngine.score(e.exam, e.gender, e.results, region: e.region).qualified) petQ++;
      } catch (_) {/* अधूरा/पुराना डेटा */}
    }
    return AchInput(
      studySec: st.tracker.allSeconds,
      bestDaySec: st.tracker.secondsByDay.values.fold(0, (a, b) => b > a ? b : a),
      bestStreak: longestStreak(st.activeDays),
      notesRead: p.notesRead.length,
      stars: stars,
      questions: p.qa.length,
      lastCorrect: p.qa.values.where((q) => q.last).length,
      pakka: p.pakkaCount,
      tests: p.tests.length,
      mocks: p.tests.where((t) => t.kind == 'weekly_mock' || t.kind == 'full_paper').length,
      bossWins: p.bossBest.values.where((v) => v >= 80).length,
      missionDays: p.doneByDay.values.where((d) => d.contains('mission_all')).length,
      weeksWon: p.weeksWon,
      essDecks: st.ess.decksDone.length,
      petTests: st.physical.pet.length,
      petQualified: petQ,
      anyData: st.coins.earned > 0 || st.tracker.allSeconds > 0 || p.tests.isNotEmpty || st.physical.pet.isNotEmpty,
    );
  }
}

/// सबसे लंबी लगातार-दिन स्ट्रीक ('yyyy-mm-dd' दिनों के समूह में)
int longestStreak(Set<String> days) {
  if (days.isEmpty) return 0;
  final ds = <DateTime>[];
  for (final d in days) {
    final x = DateTime.tryParse(d);
    if (x != null) ds.add(DateTime.utc(x.year, x.month, x.day));
  }
  ds.sort();
  var best = 0, run = 0;
  DateTime? prev;
  for (final d in ds) {
    run = (prev != null && d.difference(prev).inDays == 1) ? run + 1 : (prev != null && d == prev ? run : 1);
    if (run > best) best = run;
    prev = d;
  }
  return best;
}

/// सटीकता वाला बिल्ला: पहले 200 प्रश्न, फिर 80% सही
const sharpMinQ = 200;
const sharpPct = 80;

int _sharpMetric(AchInput i) => i.questions < sharpMinQ ? 0 : (i.accuracyPct >= sharpPct ? 1 : 0);

/// सारे बिल्ले — क्रम = गैलरी का मूल क्रम (श्रेणी-वार)
final List<BadgeDef> kBadges = [
  // पढ़ाई का समय
  BadgeDef('first_step', BadgeTier.bronze, Icons.bolt_rounded, 10, (i) => i.studySec ~/ 60),
  BadgeDef('hours_10', BadgeTier.silver, Icons.timer_rounded, 10, (i) => i.studySec ~/ 3600),
  BadgeDef('hours_50', BadgeTier.gold, Icons.hourglass_bottom_rounded, 50, (i) => i.studySec ~/ 3600),
  BadgeDef('hours_200', BadgeTier.diamond, Icons.auto_awesome_rounded, 200, (i) => i.studySec ~/ 3600),
  BadgeDef('goal_day', BadgeTier.silver, Icons.track_changes_rounded, 240, (i) => i.bestDaySec ~/ 60),
  // स्ट्रीक
  BadgeDef('streak_3', BadgeTier.bronze, Icons.whatshot_rounded, 3, (i) => i.bestStreak),
  BadgeDef('streak_7', BadgeTier.silver, Icons.local_fire_department_rounded, 7, (i) => i.bestStreak),
  BadgeDef('streak_30', BadgeTier.gold, Icons.wb_sunny_rounded, 30, (i) => i.bestStreak),
  // नोट्स / तारे
  BadgeDef('notes_10', BadgeTier.bronze, Icons.menu_book_rounded, 10, (i) => i.notesRead),
  BadgeDef('notes_50', BadgeTier.gold, Icons.auto_stories_rounded, 50, (i) => i.notesRead),
  BadgeDef('stars_30', BadgeTier.silver, Icons.stars_rounded, 30, (i) => i.stars),
  // प्रश्न
  BadgeDef('mcq_100', BadgeTier.bronze, Icons.check_circle_rounded, 100, (i) => i.questions),
  BadgeDef('mcq_1000', BadgeTier.gold, Icons.done_all_rounded, 1000, (i) => i.questions),
  BadgeDef('sharp_80', BadgeTier.diamond, Icons.gps_fixed_rounded, 1, _sharpMetric, display: sharpProgress),
  BadgeDef('pakka_10', BadgeTier.silver, Icons.verified_rounded, 10, (i) => i.pakka),
  // टेस्ट
  BadgeDef('first_test', BadgeTier.bronze, Icons.flag_rounded, 1, (i) => i.tests),
  BadgeDef('mock_1', BadgeTier.silver, Icons.emoji_events_rounded, 1, (i) => i.mocks),
  BadgeDef('mock_10', BadgeTier.gold, Icons.military_tech_rounded, 10, (i) => i.mocks),
  BadgeDef('boss', BadgeTier.gold, Icons.shield_rounded, 1, (i) => i.bossWins),
  BadgeDef('mission_1', BadgeTier.bronze, Icons.task_alt_rounded, 1, (i) => i.missionDays),
  BadgeDef('week_1', BadgeTier.silver, Icons.date_range_rounded, 1, (i) => i.weeksWon),
  BadgeDef('week_10', BadgeTier.diamond, Icons.workspace_premium_rounded, 10, (i) => i.weeksWon),
  // OP Essentials
  BadgeDef('ess_deck_1', BadgeTier.bronze, Icons.style_rounded, 1, (i) => i.essDecks),
  BadgeDef('ess_deck_10', BadgeTier.gold, Icons.workspace_premium_rounded, 10, (i) => i.essDecks),
  // PET
  BadgeDef('pet_1', BadgeTier.bronze, Icons.directions_run_rounded, 1, (i) => i.petTests),
  BadgeDef('pet_pass', BadgeTier.gold, Icons.fitness_center_rounded, 1, (i) => i.petQualified),
];

BadgeDef? badgeDef(String id) {
  for (final b in kBadges) {
    if (b.id == id) return b;
  }
  return null;
}

/// एक बिल्ले की अभी की स्थिति
class BadgeStatus {
  const BadgeStatus(this.def, this.cur, this.target, this.earned, {this.date});
  final BadgeDef def;

  /// दिखने वाली गिनती (अभी / लक्ष्य) — "3/7"
  final int cur, target;
  final bool earned;

  /// कब मिला ('yyyy-mm-dd'), अगर दर्ज है
  final String? date;

  double get fraction => earned ? 1 : (cur / target).clamp(0.0, 1.0);
  BadgeState get state => earned ? BadgeState.earned : (cur > 0 ? BadgeState.progress : BadgeState.locked);
  String get countLabel => '${cur > target ? target : cur}/$target';
}

/// सटीकता बिल्ले की दिखने वाली प्रगति: पहले प्रश्न (x/200), फिर सही % (x/80)
(int, int) sharpProgress(AchInput i) => i.questions < sharpMinQ ? (i.questions, sharpMinQ) : (i.accuracyPct, sharpPct);

/// सारे बिल्लों की स्थिति। [dates] = पहले से दर्ज मिलने की तारीख़ें (BadgeBook)।
/// एक बार मिला बिल्ला बना रहता है (जैसे स्ट्रीक टूटने पर भी) — पर सारा डेटा मिटा तो नहीं।
List<BadgeStatus> evaluateBadges(AchInput i, {Map<String, String> dates = const {}}) => [
      for (final d in kBadges)
        () {
          final earned = d.metric(i) >= d.target || (i.anyData && dates.containsKey(d.id));
          final (cur, target) = d.display?.call(i) ?? (d.metric(i), d.target);
          return BadgeStatus(d, cur, target, earned, date: earned ? dates[d.id] : null);
        }(),
    ];

/// गैलरी का क्रम: मिले (नए पहले), फिर अधूरे (सबसे पास वाले पहले), फिर बंद (आसान tier पहले)
List<BadgeStatus> galleryOrder(List<BadgeStatus> all) {
  final idx = {for (var k = 0; k < kBadges.length; k++) kBadges[k].id: k};
  int byIdx(BadgeStatus a, BadgeStatus b) => idx[a.def.id]!.compareTo(idx[b.def.id]!);
  final earned = all.where((b) => b.state == BadgeState.earned).toList()
    ..sort((a, b) {
      final c = (b.date ?? '').compareTo(a.date ?? '');
      return c != 0 ? c : byIdx(a, b);
    });
  final prog = all.where((b) => b.state == BadgeState.progress).toList()
    ..sort((a, b) {
      final c = b.fraction.compareTo(a.fraction);
      return c != 0 ? c : byIdx(a, b);
    });
  final locked = all.where((b) => b.state == BadgeState.locked).toList()
    ..sort((a, b) {
      final c = a.def.tier.index.compareTo(b.def.tier.index);
      return c != 0 ? c : byIdx(a, b);
    });
  return [...earned, ...prog, ...locked];
}

/// अगला सबसे पास वाला बिल्ला (हीरो कार्ड का "अगला लक्ष्य")
BadgeStatus? nextBadge(List<BadgeStatus> all) {
  BadgeStatus? best;
  for (final b in all) {
    if (b.earned) continue;
    if (best == null || b.fraction > best.fraction || (b.fraction == best.fraction && b.def.tier.index < best.def.tier.index)) best = b;
  }
  return best;
}

/// मिलने की तारीख़ें और "जश्न हो चुका" — इसी फ़ोन में ('oprep_badges_v1')
class BadgeBook {
  BadgeBook(this._store);
  final Store _store;
  static const key = 'oprep_badges_v1';

  final Map<String, String> dates = {};
  final Set<String> celebrated = {};

  /// पिछली visit में कौन-सा लेवल दिखा (नया लेवल = जश्न)
  int? seenLevel;
  bool _loaded = false;

  void setSeenLevel(int l) {
    load();
    seenLevel = l;
    _save();
  }

  void load() {
    if (_loaded) return;
    _loaded = true;
    final j = _store.read(key);
    if (j == null) return;
    (j['d'] as Map? ?? const {}).forEach((k, v) => dates['$k'] = '$v');
    celebrated.addAll([for (final x in (j['c'] as List? ?? const [])) '$x']);
    seenLevel = (j['l'] as num?)?.toInt();
  }

  /// नए मिले बिल्लों की तारीख़ दर्ज करें। लौटाता है: जिनका जश्न अभी बाक़ी है।
  /// सारा डेटा मिट गया हो (anyData=false) तो पुराना हिसाब भी साफ़।
  List<String> sync(List<BadgeStatus> all, String today, {required bool anyData}) {
    load();
    var changed = false;
    if (!anyData && (dates.isNotEmpty || celebrated.isNotEmpty)) {
      dates.clear();
      celebrated.clear();
      seenLevel = null;
      changed = true;
    }
    for (final b in all) {
      if (b.earned && !dates.containsKey(b.def.id)) {
        dates[b.def.id] = today;
        changed = true;
      }
    }
    if (changed) _save();
    return [for (final b in all) if (b.earned && !celebrated.contains(b.def.id)) b.def.id];
  }

  void markCelebrated(Iterable<String> ids) {
    load();
    if (celebrated.containsAll(ids)) return;
    celebrated.addAll(ids);
    _save();
  }

  void _save() => _store.write(key, {'d': dates, 'c': celebrated.toList(), if (seenLevel != null) 'l': seenLevel});
}
