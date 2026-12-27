import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show Duo, G;

/// The 8 warrior levels, lowest first.
enum WarriorLevel { bronze, silver, gold, platinum, diamond, master, grandmaster, opLegend }

/// One row of the level table.
class LevelInfo {
  const LevelInfo({
    required this.level,
    required this.minTotalEarned,
    required this.nameHi,
    required this.nameEn,
    required this.color,
    required this.colorDark,
  });

  final WarriorLevel level;

  /// Lifetime coins EARNED (spending never lowers this) needed to reach the level.
  final int minTotalEarned;
  final String nameHi;
  final String nameEn;

  /// Tier colour (badge, belt buckle, glow) and its darker shade.
  final Color color;
  final Color colorDark;

  /// भराव, बिल्ला, बेल्ट, चमक: हर थीम में वही चमकीला रंग ([color] लाइट थीम में अक्षर के लिए गहरा हो जाता है)
  Color get bright => switch (color) { final Duo d => Color(d.dark), final c => c };

  String name(String lang) => lang == 'en' ? nameEn : nameHi;

  /// Approximate hours of in-app study needed, at [LevelSystem.coinsPerStudyHour].
  double get studyHours => minTotalEarned / LevelSystem.coinsPerStudyHour;
}

/// THE level table. All thresholds live here — change numbers only in this list.
///
/// Basis: 10 coins every 5 minutes of study = 120 coins per hour. Quizzes, missions and
/// tests add extra coins on top, so real students will move a little faster than the
/// "study hours" column suggests.
const List<LevelInfo> kLevelTable = [
  LevelInfo(level: WarriorLevel.bronze, minTotalEarned: 0, nameHi: 'ब्रॉन्ज़', nameEn: 'Bronze',
      color: Duo(0xFFD08A4E, 0xFF855023, 0xFF1457B8), colorDark: Duo(0xFF7A4A22, 0xFF7A4A22, 0xFF1457B8)),
  LevelInfo(level: WarriorLevel.silver, minTotalEarned: 600, nameHi: 'सिल्वर', nameEn: 'Silver',
      color: Duo(0xFFC9D1DC, 0xFF3A425E, 0xFF56657A), colorDark: Duo(0xFF6B7585, 0xFF6B7585, 0xFFB9C4D3)),
  LevelInfo(level: WarriorLevel.gold, minTotalEarned: 1800, nameHi: 'गोल्ड', nameEn: 'Gold',
      color: Duo(0xFFF5C542, 0xFF795A06, 0xFF1457B8), colorDark: Duo(0xFF9A6F0A, 0xFF9A6F0A, 0xFF1457B8)),
  LevelInfo(level: WarriorLevel.platinum, minTotalEarned: 4200, nameHi: 'प्लैटिनम', nameEn: 'Platinum',
      color: Duo(0xFF7EE3D8, 0xFF176960, 0xFF1457B8), colorDark: Duo(0xFF237A72, 0xFF237A72, 0xFF1457B8)),
  LevelInfo(level: WarriorLevel.diamond, minTotalEarned: 8400, nameHi: 'डायमंड', nameEn: 'Diamond',
      color: Duo(0xFF6CB6FF, 0xFF055CB3, 0xFF1457B8), colorDark: Duo(0xFF1D4E9E, 0xFF1D4E9E, 0xFF1457B8)),
  LevelInfo(level: WarriorLevel.master, minTotalEarned: 15000, nameHi: 'मास्टर', nameEn: 'Master',
      color: Duo(0xFFB394FF, 0xFF555E7A, 0xFF56657A), colorDark: Duo(0xFF5631B8, 0xFF5631B8, 0xFF1457B8)),
  LevelInfo(level: WarriorLevel.grandmaster, minTotalEarned: 24000, nameHi: 'ग्रैंडमास्टर', nameEn: 'Grandmaster',
      color: Duo(0xFFFF7A7A, 0xFFBD0505, 0xFFC02020), colorDark: Duo(0xFFA3222B, 0xFFA3222B, 0xFFC02020)),
  LevelInfo(level: WarriorLevel.opLegend, minTotalEarned: 36000, nameHi: 'OP लीजेंड', nameEn: 'OP Legend',
      color: Duo(0xFFC9F24D, 0xFF4D6407, 0xFF1457B8), colorDark: Duo(0xFF5E7A12, 0xFF5E7A12, 0xFF1457B8)),
];

/// Progress of a student inside the level table.
class LevelProgress {
  const LevelProgress({
    required this.totalEarned,
    required this.level,
    required this.next,
    required this.legendStars,
  });

  final int totalEarned;
  final WarriorLevel level;

  /// `null` once OP Legend is reached.
  final WarriorLevel? next;

  /// Stars earned after OP Legend (one per [LevelSystem.coinsPerLegendStar]).
  final int legendStars;

  LevelInfo get info => LevelSystem.info(level);
  LevelInfo? get nextInfo => next == null ? null : LevelSystem.info(next!);

  bool get isMax => next == null;

  /// Coins earned since this level (or since the last legend star at OP Legend).
  int get coinsIntoLevel => isMax
      ? (totalEarned - info.minTotalEarned) % LevelSystem.coinsPerLegendStar
      : totalEarned - info.minTotalEarned;

  /// Size of the current step.
  int get coinsForLevel => isMax ? LevelSystem.coinsPerLegendStar : nextInfo!.minTotalEarned - info.minTotalEarned;

  /// Coins still to earn for the next level (or next legend star).
  int get coinsToNext => coinsForLevel - coinsIntoLevel;

  /// 0..1 progress bar value.
  double get fraction => (coinsIntoLevel / coinsForLevel).clamp(0.0, 1.0);
}

/// Level maths. Everything is based on lifetime EARNED coins, so buying items in the
/// shop never makes a student lose a level or rank.
class LevelSystem {
  LevelSystem._();

  /// Coins for every 5 minutes of study (the Study Room pop-up).
  static const coinsPer5Min = 10;

  /// = 12 × 10 coins.
  static const coinsPerStudyHour = 120;

  /// After OP Legend, one extra star (and one more chest medal, up to 5) per this many coins.
  static const coinsPerLegendStar = 6000;

  /// Highest number of medals drawn on the chest.
  static const maxMedals = 5;

  static List<LevelInfo> get table => kLevelTable;

  static LevelInfo info(WarriorLevel l) => kLevelTable[l.index];

  static WarriorLevel levelFor(int totalEarned) {
    var l = WarriorLevel.bronze;
    for (final row in kLevelTable) {
      if (totalEarned >= row.minTotalEarned) l = row.level;
    }
    return l;
  }

  static int legendStars(int totalEarned) {
    final base = info(WarriorLevel.opLegend).minTotalEarned;
    if (totalEarned < base) return 0;
    return (totalEarned - base) ~/ coinsPerLegendStar;
  }

  /// Medals shown on the chest when the medal item is worn: 1 at OP Legend, +1 per star.
  static int medalCount(int legendStars) => (1 + legendStars).clamp(1, maxMedals);

  static LevelProgress progress(int totalEarned) {
    final t = totalEarned < 0 ? 0 : totalEarned;
    final l = levelFor(t);
    final next = l == WarriorLevel.opLegend ? null : WarriorLevel.values[l.index + 1];
    return LevelProgress(totalEarned: t, level: l, next: next, legendStars: legendStars(t));
  }

  /// True when going from [before] to [after] total coins crosses a level boundary.
  static bool didLevelUp(int before, int after) => levelFor(after).index > levelFor(before).index;

  /// Coins still needed (lifetime) before [target] is reached; 0 if already there.
  static int coinsUntil(WarriorLevel target, int totalEarned) {
    final need = info(target).minTotalEarned - totalEarned;
    return need > 0 ? need : 0;
  }
}
