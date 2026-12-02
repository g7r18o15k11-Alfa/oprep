import 'package:oprep_avatar/oprep_avatar.dart' show WarriorLevel;

/// Learning games are STUDY (count as study time, no daily cap). Fun games spend coins on
/// energy, are capped per day, and never count as study time.
enum ArcadeKind { learning, fun }

/// Subject chips in the hub.
enum ArcadeSubject { math, english, hindi, reasoning, gk }

/// What the student is starting. Learning games have learn/practice/test; fun games have play.
enum ArcadePlayMode { learn, practice, test, play }

/// Game ids (stable: used in storage, results and callbacks).
class ArcadeGames {
  ArcadeGames._();
  static const mathGym = 'math_gym';
  static const sentenceBuilder = 'sentence_builder';
  static const vocabBuilder = 'vocab_builder';
  static const mathDash = 'math_dash';
  static const mathGrid = 'math_grid';
  static const monsterBattle = 'monster_battle';
  static const wordRain = 'word_rain';
  static const mathRain = 'math_rain';
  static const fastFire = 'fast_fire';
}

/// One row of the catalog.
class ArcadeGameInfo {
  const ArcadeGameInfo({
    required this.id,
    required this.kind,
    required this.subjects,
    required this.unlockLevel,
    required this.unlockPrice,
    this.energyLearn = 0,
    this.energyPractice = 0,
    this.energyTest = 0,
    this.energyPlay = 0,
    this.alwaysOpen = false,
  });

  /// Study drills that are never locked and never cost energy (studying is never blocked).
  final bool alwaysOpen;

  final String id;
  final ArcadeKind kind;
  final List<ArcadeSubject> subjects;

  /// Level needed before the one-time coin unlock is possible.
  final WarriorLevel unlockLevel;

  /// One-time coin price to unlock (never shown as money; coins are earned only by study).
  final int unlockPrice;

  /// Coins ("energy") spent each time a mode starts.
  final int energyLearn;
  final int energyPractice;
  final int energyTest;
  final int energyPlay;

  bool get isLearning => kind == ArcadeKind.learning;
  bool get isFun => kind == ArcadeKind.fun;

  int energyFor(ArcadePlayMode m) => switch (m) {
    ArcadePlayMode.learn => energyLearn,
    ArcadePlayMode.practice => energyPractice,
    ArcadePlayMode.test => energyTest,
    ArcadePlayMode.play => energyPlay,
  };

  /// Smallest and largest energy cost across the modes this game uses.
  (int, int) get energyRange {
    if (isFun) return (energyPlay, energyPlay);
    final v = [energyLearn, energyPractice, energyTest]..sort();
    return (v.first, v.last);
  }
}

/// THE catalog. Change prices, levels and energy only here.
///
/// | Game | Kind | Unlock | Energy |
/// |---|---|---|---|
/// | Math Gym | learning | Bronze, 150 | learn 5 · practice 5 · test 10 |
/// | Sentence Builder | learning | Bronze, 150 | learn 5 · practice 5 · test 10 |
/// | Vocab Builder | learning | Bronze, 150 | learn 5 · practice 5 · test 10 |
/// | Word Rain / Math Rain / Fast-Fire | learning | always open | free |
/// | Math Grid | fun | Silver, 300 | 10 per play |
/// | Math Dash | fun | Silver, 300 | 15 per play |
/// | Warrior vs Monsters | fun | Gold, 600 | 20 per play |
const List<ArcadeGameInfo> kArcadeCatalog = [
  ArcadeGameInfo(
    id: ArcadeGames.mathGym,
    kind: ArcadeKind.learning,
    subjects: [ArcadeSubject.math],
    unlockLevel: WarriorLevel.bronze,
    unlockPrice: 150,
    energyLearn: 5,
    energyPractice: 5,
    energyTest: 10,
  ),
  ArcadeGameInfo(
    id: ArcadeGames.sentenceBuilder,
    kind: ArcadeKind.learning,
    subjects: [ArcadeSubject.english],
    unlockLevel: WarriorLevel.bronze,
    unlockPrice: 150,
    energyLearn: 5,
    energyPractice: 5,
    energyTest: 10,
  ),
  ArcadeGameInfo(
    id: ArcadeGames.vocabBuilder,
    kind: ArcadeKind.learning,
    subjects: [ArcadeSubject.english, ArcadeSubject.hindi],
    unlockLevel: WarriorLevel.bronze,
    unlockPrice: 150,
    energyLearn: 5,
    energyPractice: 5,
    energyTest: 10,
  ),
  ArcadeGameInfo(
    id: ArcadeGames.wordRain,
    kind: ArcadeKind.learning,
    subjects: [ArcadeSubject.english, ArcadeSubject.hindi],
    unlockLevel: WarriorLevel.bronze,
    unlockPrice: 0,
    alwaysOpen: true,
  ),
  ArcadeGameInfo(
    id: ArcadeGames.mathRain,
    kind: ArcadeKind.learning,
    subjects: [ArcadeSubject.math],
    unlockLevel: WarriorLevel.bronze,
    unlockPrice: 0,
    alwaysOpen: true,
  ),
  ArcadeGameInfo(
    id: ArcadeGames.fastFire,
    kind: ArcadeKind.learning,
    subjects: [ArcadeSubject.math, ArcadeSubject.reasoning, ArcadeSubject.english, ArcadeSubject.gk],
    unlockLevel: WarriorLevel.bronze,
    unlockPrice: 0,
    alwaysOpen: true,
  ),
  ArcadeGameInfo(
    id: ArcadeGames.mathGrid,
    kind: ArcadeKind.fun,
    subjects: [ArcadeSubject.reasoning, ArcadeSubject.math],
    unlockLevel: WarriorLevel.silver,
    unlockPrice: 300,
    energyPlay: 10,
  ),
  ArcadeGameInfo(
    id: ArcadeGames.mathDash,
    kind: ArcadeKind.fun,
    subjects: [ArcadeSubject.math],
    unlockLevel: WarriorLevel.silver,
    unlockPrice: 300,
    energyPlay: 15,
  ),
  ArcadeGameInfo(
    id: ArcadeGames.monsterBattle,
    kind: ArcadeKind.fun,
    subjects: [ArcadeSubject.math, ArcadeSubject.gk],
    unlockLevel: WarriorLevel.gold,
    unlockPrice: 600,
    energyPlay: 20,
  ),
];

/// Daily fun-game time rules (study-app rules; learning games have no cap).
///
/// Free: 10 min base, +5 min for every 30 min of study or every completed mission item,
/// total at most 30 min. Pro: 60 min.
class ArcadeTimeRules {
  ArcadeTimeRules._();
  static const freeBaseMinutes = 10;
  static const bonusStepMinutes = 5;
  static const studyMinutesPerBonus = 30;
  static const freeMaxMinutes = 30;
  static const proMinutes = 60;
}

ArcadeGameInfo arcadeGame(String id) => kArcadeCatalog.firstWhere((g) => g.id == id);
