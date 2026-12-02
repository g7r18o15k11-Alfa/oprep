import 'dart:math';

import '../core/progress.dart';
import 'curriculum.dart';
import 'facts.dart';

/// What the student can do in Math Gym, for the fun games (Math Dash, Warrior vs Monsters).
/// Derived from [ArcadeProgress]; the host persists the progress, not this.
class MathSkill {
  const MathSkill({this.unlocked = const {}, this.reviewKeys = const []});

  /// Track id → highest unlocked level index (only tracks the student has opened).
  final Map<String, int> unlocked;

  /// Fact keys in the review queue (e.g. `mul|7|8`), most-missed first.
  final List<String> reviewKeys;

  bool get isEmpty => unlocked.isEmpty && reviewKeys.isEmpty;

  factory MathSkill.fromProgress(ArcadeProgress p) {
    final u = <String, int>{};
    for (final t in kGymTracks) {
      final tp = p.peek(t.progressId);
      if (tp != null && (tp.tests > 0 || tp.unlocked > 0)) u[t.id] = tp.unlocked;
    }
    return MathSkill(unlocked: u, reviewKeys: [for (final e in p.weak('gym:')) e.key.substring(e.key.indexOf(':', 4) + 1)]);
  }

  Map<String, Object?> toJson() => {'u': unlocked, 'r': reviewKeys};
  factory MathSkill.fromJson(Map<String, Object?> j) => MathSkill(
    unlocked: {for (final e in ((j['u'] as Map?) ?? const {}).entries) e.key as String: (e.value as num).toInt()},
    reviewKeys: [for (final k in (j['r'] as List?) ?? const []) k as String],
  );
}

/// Picks math questions by difficulty 1..10, from the student's unlocked Math Gym levels
/// (plus review facts) when there is progress, else from a default ladder.
class MathQuestionPicker {
  MathQuestionPicker({this.skill = const MathSkill(), Random? rnd, this.reviewChance = 0.25}) : rnd = rnd ?? Random();

  final MathSkill skill;
  final Random rnd;
  final double reviewChance;

  /// Default ladder: tier i is introduced at difficulty i+1.
  static const List<List<(String, int)>> tiers = [
    [('add', 1), ('sub', 1)],
    [('mul', 1), ('add', 0), ('sub', 0)],
    [('div', 1), ('mul', 0), ('div', 0)],
    [('add', 2), ('sub', 2), ('sqcube', 0), ('pct', 1)],
    [('mul', 2), ('div', 2), ('frac', 4), ('sqcube', 2)],
    [('add', 3), ('sub', 3), ('sqcube', 1), ('pct', 2), ('frac', 1)],
    [('mul', 3), ('div', 3), ('frac', 3), ('dec', 1), ('sqcube', 3)],
    [('pct', 3), ('mixed', 1), ('dec', 3), ('frac', 2)],
    [('mul', 4), ('div', 4), ('mixed', 2), ('pct', 4), ('sqcube', 4)],
    [('add', 4), ('sub', 4), ('mixed', 3), ('dec', 4), ('mixed', 4)],
  ];

  static int rank(String track, int level) {
    for (var i = 0; i < tiers.length; i++) {
      if (tiers[i].contains((track, level))) return i;
    }
    return (level * 2).clamp(0, tiers.length - 1);
  }

  /// The (track, level) pairs this picker may use at [difficulty].
  List<(String, int)> pool(int difficulty) {
    final d = difficulty.clamp(1, 10);
    if (skill.unlocked.isEmpty) {
      return [for (var i = 0; i < d; i++) ...tiers[i]];
    }
    final allowed = <(String, int)>[
      for (final e in skill.unlocked.entries)
        for (var l = 0; l <= e.value && l < gymTrack(e.key).levels.length; l++) (e.key, l),
    ]..sort((a, b) => rank(a.$1, a.$2).compareTo(rank(b.$1, b.$2)));
    if (allowed.length < 3) {
      allowed.addAll([for (var i = 0; i < 2; i++) ...tiers[i]].where((p) => !allowed.contains(p)));
    }
    // reveal the student's pairs gradually as difficulty rises (at least 3)
    final n = max(3, (allowed.length * d / 10).ceil()).clamp(1, allowed.length);
    return allowed.sublist(0, n);
  }

  MathFact next(int difficulty) {
    if (skill.reviewKeys.isNotEmpty && rnd.nextDouble() < reviewChance) {
      final f = MathFacts.fromKey(skill.reviewKeys[rnd.nextInt(min(5, skill.reviewKeys.length))], rnd);
      if (f != null) return f;
    }
    final p = pool(difficulty);
    // favour the newest pairs: 60% from the top third
    final top = p.sublist((p.length * 2 ~/ 3).clamp(0, p.length - 1));
    final pair = rnd.nextDouble() < 0.6 ? top[rnd.nextInt(top.length)] : p[rnd.nextInt(p.length)];
    return gymTrack(pair.$1).levels[pair.$2].gen(rnd);
  }
}
