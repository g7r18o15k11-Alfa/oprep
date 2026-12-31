import 'dart:math';

import '../math/curriculum.dart';
import '../math/facts.dart';
import '../strings.dart';
import '../math/skill.dart';
import '../math/tricks.dart';
import '../math/values.dart';
import 'drill.dart';
import 'match.dart';

// =====================================================================================
// Built-in sources (generated in code, always correct)
// =====================================================================================

DrillItem _fromFact(MathFact f, String lang, String deck, {String subject = 'math'}) => DrillItem(
  id: 'gym:${f.key}',
  prompt: f.prompt(lang).contains('?') ? f.prompt(lang) : '${f.prompt(lang)} = ?',
  options: [for (final o in f.options) o.show(lang)],
  correctIndex: f.answerIndex,
  explanation: f.hint(lang),
  subject: subject,
  deckId: deck,
);

final _varieties = Expando<MathVariety>();

/// A source over a Math Gym fact generator.
class MathFactSource extends DrillSource {
  const MathFactSource({required this.id, required this.titleHi, required this.titleEn, required this.gen, this.numeric = true, this.subHi, this.subEn});
  @override
  final String id;
  final String titleHi, titleEn;
  final String? subHi, subEn;

  /// Generator for a tier (1 easy … 3 hard).
  final MathFact Function(Random rnd, int tier) gen;
  @override
  final bool numeric;
  @override
  String title(String lang) => lang == 'en' ? titleEn : titleHi;
  @override
  String? subtitle(String lang) => lang == 'en' ? subEn : subHi;
  @override
  String get subject => 'math';

  @override
  Future<List<DrillItem>> items({required int count, required String lang, required Random rnd, int tier = 2}) async {
    // v0.3.2: फ़ास्ट-फ़ायर maths decks — no repeated answer / operand pair inside a round (MathVariety)
    final v = _varieties[this] ??= MathVariety(candidates: 24);
    final out = <DrillItem>[];
    for (var k = 0; k < count; k++) {
      final f = v.pick(() => gen(rnd, tier), rnd, accept: (f) => !numeric || (f.answer is IntV && (f.answer as IntV).v >= 0));
      if (f == null) break;
      out.add(_fromFact(f, lang, id));
    }
    return out;
  }
}

/// Math Gym mix at the student's level (difficulty 1..10); integer answers only when [numeric].
class MathGymMixSource extends DrillSource {
  MathGymMixSource({this.skill = const MathSkill(), this.difficulty = 3, this.numeric = false});
  final MathSkill skill;
  final int difficulty;
  @override
  final bool numeric;
  @override
  String get id => numeric ? 'gym_mix_pad' : 'gym_mix';
  @override
  String title(String lang) => lang == 'en' ? 'Math Gym mix' : 'गणित-शाला मिश्रण';
  @override
  String? subtitle(String lang) => lang == 'en' ? 'Your unlocked Math Gym levels' : 'आपके खुले गणित-शाला लेवल';
  @override
  String get subject => 'math';

  @override
  Future<List<DrillItem>> items({required int count, required String lang, required Random rnd, int tier = 2}) async {
    final picker = MathQuestionPicker(skill: skill, rnd: rnd);
    final out = <DrillItem>[];
    for (var tries = 0; out.length < count && tries < count * 8; tries++) {
      final f = picker.next((difficulty + (tier - 2) * 2).clamp(1, 10));
      if (numeric && (f.answer is! IntV || (f.answer as IntV).v < 0)) continue;
      out.add(_fromFact(f, lang, id));
    }
    return out;
  }
}

int _r(Random rnd, int a, int b) => a + rnd.nextInt(b - a + 1);

/// One Math Gym level as a drill source (reuses the gym's generators). Tier 1 serves the
/// level below (warm-up / easy finish); tiers 2–3 serve this level.
class GymLevelSource extends DrillSource {
  GymLevelSource(this.trackId, this.level, {this.numericOnly = false, this.stage, this.stages = 1});
  final String trackId;
  final int level;
  final bool numericOnly;

  /// v0.3.2: stage inside the level (0-based; null = the whole level). Each stage takes a harder slice of the
  /// level's own band (bigger operands, more carries) — see [MathVariety].
  final int? stage;
  final int stages;
  final MathVariety _variety = MathVariety();
  @override
  String get id => 'gym.$trackId.$level${stage == null ? '' : '.s$stage'}${numericOnly ? '.pad' : ''}';
  @override
  String title(String lang) => '${ArcadeStrings(lang).t('gym.track.$trackId')} · ${ArcadeStrings(lang).f('gym.level', {'n': level + 1})}';
  @override
  String? subtitle(String lang) => ArcadeStrings(lang).t('gym.lv.$trackId.$level');
  @override
  String get subject => 'math';
  @override
  bool get numeric => numericOnly;

  @override
  Future<List<DrillItem>> items({required int count, required String lang, required Random rnd, int tier = 2}) async {
    final t = gymTrack(trackId);
    final lv = tier <= 1 && stage == null ? max(0, level - 1) : level;
    final out = <DrillItem>[];
    for (var k = 0; k < count; k++) {
      final f = _variety.pick(
        () => t.levels[lv].gen(rnd),
        rnd,
        stage: stage,
        stages: stages,
        accept: (f) => !numericOnly || (f.answer is IntV && (f.answer as IntV).v >= 0),
      );
      if (f == null) break;
      out.add(_fromFact(f, lang, id));
    }
    return out;
  }
}

/// Built-in fact decks. Ids are stable (records are stored per id).
class BuiltinDrills {
  BuiltinDrills._();

  static final tables = MathFactSource(
    id: 'tables',
    titleHi: 'पहाड़े 2–20',
    titleEn: 'Tables 2–20',
    subHi: '7 × 8 = ?',
    subEn: '7 × 8 = ?',
    gen: (rnd, t) => MathFacts.build('mul', [
      switch (t) {
        1 => _r(rnd, 2, 10),
        2 => _r(rnd, 6, 15),
        _ => _r(rnd, 11, 20),
      },
      _r(rnd, 2, 10),
    ], rnd),
  );
  static final squares = MathFactSource(
    id: 'squares',
    titleHi: 'वर्ग 1–30',
    titleEn: 'Squares 1–30',
    subHi: '17² = ?',
    subEn: '17² = ?',
    gen: (rnd, t) => MathFacts.build('sq', [
      switch (t) {
        1 => _r(rnd, 2, 12),
        2 => _r(rnd, 8, 20),
        _ => _r(rnd, 15, 30),
      },
    ], rnd),
  );
  static final cubes = MathFactSource(
    id: 'cubes',
    titleHi: 'घन 1–20',
    titleEn: 'Cubes 1–20',
    subHi: '12³ = ?',
    subEn: '12³ = ?',
    gen: (rnd, t) => MathFacts.build('cube', [
      switch (t) {
        1 => _r(rnd, 2, 8),
        2 => _r(rnd, 5, 14),
        _ => _r(rnd, 10, 20),
      },
    ], rnd),
  );
  static final percents = MathFactSource(
    id: 'percents',
    titleHi: 'भिन्न ↔ प्रतिशत',
    titleEn: 'Fractions ↔ percent',
    subHi: '1/8 = ?%',
    subEn: '1/8 = ?%',
    numeric: false,
    gen: (rnd, t) => MathFacts.build(rnd.nextBool() ? 'f2p' : 'p2f', [rnd.nextInt(kPercentFractions.length)], rnd),
  );
  static const alphabet = AlphabetSource();
  static const alphabetReverse = AlphabetSource(mode: AlphabetMode.reverse);
  static const alphabetOpposite = AlphabetSource(mode: AlphabetMode.opposite);

  /// The built-in decks, in picker order.
  static List<DrillSource> all({MathSkill skill = const MathSkill()}) => [
    tables,
    squares,
    cubes,
    percents,
    alphabet,
    alphabetReverse,
    alphabetOpposite,
    MathGymMixSource(skill: skill, numeric: true),
  ];
}

enum AlphabetMode { forward, reverse, opposite }

/// Letter positions (reasoning): A = 1 … Z = 26, reverse positions, opposite letters.
class AlphabetSource extends DrillSource {
  const AlphabetSource({this.mode = AlphabetMode.forward});
  final AlphabetMode mode;
  static const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

  @override
  String get id => switch (mode) {
    AlphabetMode.forward => 'abc_pos',
    AlphabetMode.reverse => 'abc_rev',
    AlphabetMode.opposite => 'abc_opp',
  };
  @override
  String title(String lang) => switch (mode) {
    AlphabetMode.forward => lang == 'en' ? 'Letter positions A=1…Z=26' : 'अक्षर-स्थान A=1…Z=26',
    AlphabetMode.reverse => lang == 'en' ? 'Reverse positions (Z=1)' : 'उल्टा स्थान (Z=1)',
    AlphabetMode.opposite => lang == 'en' ? 'Opposite letters (A↔Z)' : 'विपरीत अक्षर (A↔Z)',
  };
  @override
  String? subtitle(String lang) => switch (mode) {
    AlphabetMode.forward => 'P = ?',
    AlphabetMode.reverse => lang == 'en' ? 'Reverse of D = ?' : 'D का उल्टा स्थान = ?',
    AlphabetMode.opposite => 'H ↔ ?',
  };
  @override
  String get subject => 'reasoning';
  @override
  bool get numeric => mode != AlphabetMode.opposite;

  @override
  Future<List<DrillItem>> items({required int count, required String lang, required Random rnd, int tier = 2}) async {
    final out = <DrillItem>[];
    for (var k = 0; k < count; k++) {
      final i = rnd.nextInt(26);
      final l = letters[i];
      switch (mode) {
        case AlphabetMode.opposite:
          final ans = letters[25 - i];
          final pool = <String>{
            for (final d in [24 - i, 26 - i, i, 25 - i + 2, 25 - i - 2])
              if (d >= 0 && d < 26 && d != 25 - i) letters[d],
          }.toList()..shuffle(rnd);
          final opts = [ans, ...pool.take(3)];
          out.add(_item('abc_opp|$l', '$l ↔ ?', opts, 'reasoning', id, rnd));
        case AlphabetMode.forward:
        case AlphabetMode.reverse:
          final ans = mode == AlphabetMode.forward ? i + 1 : 26 - i;
          final prompt = mode == AlphabetMode.forward ? '$l = ?' : (lang == 'en' ? 'Reverse of $l = ?' : '$l का उल्टा स्थान = ?');
          final ds = numberDistractors(ans, rnd, min: 1, max: 26);
          out.add(_item('$id|$l', prompt, ['$ans', for (final d in ds) '$d'], 'reasoning', id, rnd));
      }
    }
    return out;
  }
}

DrillItem _item(String id, String prompt, List<String> opts, String subject, String deck, Random rnd, {String? explanation}) =>
    DrillItem(id: id, prompt: prompt, options: opts, correctIndex: 0, subject: subject, deckId: deck, explanation: explanation).shuffled(rnd);

/// Three distinct plausible wrong numbers near [ans] (±1, ±2, ±10, digit swap), within [min, max].
List<int> numberDistractors(int ans, Random rnd, {int min = 0, int? max}) {
  final cands = <int>{};
  final s = '$ans';
  if (s.length >= 2) cands.add(int.parse(s.substring(0, s.length - 2) + s[s.length - 1] + s[s.length - 2]));
  for (final d in [1, -1, 2, -2, 10, -10, 3, -3, 5, -5, 11, -11]) {
    cands.add(ans + d);
  }
  cands.removeWhere((v) => v == ans || v < min || (max != null && v > max));
  final close = cands.where((v) => (v - ans).abs() <= 2).toList()..shuffle(rnd);
  final far = cands.where((v) => (v - ans).abs() > 2).toList()..shuffle(rnd);
  return [...close.take(2), ...far, ...close.skip(2)].take(3).toList();
}

// =====================================================================================
// Adapters for host content
// =====================================================================================

/// A front/back card (Essential Kit) in the language to show.
class DrillCard {
  const DrillCard({required this.id, required this.front, required this.back, this.explanation});
  final String id;
  final String front;
  final String back;
  final String? explanation;
}

/// The short answer of a card back: first line, before a two-space note `  (…)` or ` — `.
String shortAnswer(String back) {
  var s = back.split('\n').first;
  for (final cut in ['  (', ' — ']) {
    final i = s.indexOf(cut);
    if (i > 0) s = s.substring(0, i);
  }
  return s.trim();
}

/// Turns an Essential Kit deck into 4-option drill items. Wrong options are the short
/// answers of OTHER cards of the same deck (same kind of answer: numbers with numbers,
/// similar length first), so they are plausible but never the right answer.
class CardDeckSource extends DrillSource {
  CardDeckSource({required this.id, required this.titleHi, String? titleEn, required this.subject, required this.cards, this.subHi, this.subEn})
    : titleEn = titleEn ?? titleHi;
  @override
  final String id;
  final String titleHi, titleEn;
  final String? subHi, subEn;
  @override
  final String subject;

  /// Cards in the language being played (the host picks front/back by language).
  final List<DrillCard> cards;

  @override
  String title(String lang) => lang == 'en' ? titleEn : titleHi;
  @override
  String? subtitle(String lang) => lang == 'en' ? subEn : subHi;

  late final List<String> _answers = [for (final c in cards) shortAnswer(c.back)];
  static final _num = RegExp(r'^\d{1,6}$');

  @override
  bool get numeric => _answers.isNotEmpty && _answers.every(_num.hasMatch);

  /// One item for card [i], or null when the deck cannot give 3 distinct wrong options.
  DrillItem? itemFor(int i, Random rnd) {
    final ans = _answers[i];
    if (ans.isEmpty) return null;
    final isNum = _num.hasMatch(ans);
    final pool = <String>{
      for (var j = 0; j < _answers.length; j++)
        if (j != i && _answers[j] != ans && _answers[j].isNotEmpty && _num.hasMatch(_answers[j]) == isNum) _answers[j],
    }.toList();
    pool.sort((a, b) => (a.length - ans.length).abs().compareTo((b.length - ans.length).abs()));
    final near = pool.take(6).toList()..shuffle(rnd);
    final wrong = near.take(3).toList();
    if (wrong.length < 3 && isNum) {
      for (final d in numberDistractors(int.parse(ans), rnd)) {
        if (wrong.length < 3 && !wrong.contains('$d')) wrong.add('$d');
      }
    }
    if (wrong.length < 3) return null;
    final c = cards[i];
    return _item(c.id, c.front, [ans, ...wrong], subject, id, rnd, explanation: c.explanation ?? (c.back.trim() != ans ? c.back.trim() : null));
  }

  @override
  Future<List<DrillItem>> items({required int count, required String lang, required Random rnd, int tier = 2}) async {
    final idx = List.generate(cards.length, (i) => i)..shuffle(rnd);
    final out = <DrillItem>[];
    for (var k = 0; out.length < count && k < count * 3 && idx.isNotEmpty; k++) {
      final it = itemFor(idx[k % idx.length], rnd);
      if (it != null) out.add(it);
      if (k % idx.length == idx.length - 1) idx.shuffle(rnd);
    }
    return out;
  }
}

/// A one-liner with its key answer marked, e.g. text "बिहार की राजधानी पटना है।",
/// answer "पटना", group "capital".
class DrillCloze {
  const DrillCloze({required this.id, required this.text, required this.answer, this.group = '', this.subject = 'gk'});
  final String id;
  final String text;
  final String answer;

  /// Only answers of the same group are used as wrong options (capitals with capitals…).
  final String group;
  final String subject;
}

/// One-liners → fill-in-the-blank 4-option items (the answer span becomes "____").
class ClozeSource extends DrillSource {
  ClozeSource({required this.id, required this.titleHi, String? titleEn, required this.subject, required this.lines, this.subtitleHi, this.subtitleEn})
    : titleEn = titleEn ?? titleHi;
  @override
  final String id;
  final String titleHi, titleEn;

  /// Optional second line in the deck picker (e.g. a chapter name that exists only in Hindi, kept off the English title line).
  final String? subtitleHi, subtitleEn;
  @override
  String? subtitle(String lang) => lang == 'en' ? subtitleEn : subtitleHi;
  @override
  final String subject;
  final List<DrillCloze> lines;
  @override
  String title(String lang) => lang == 'en' ? titleEn : titleHi;

  DrillItem? itemFor(DrillCloze c, Random rnd) {
    if (!c.text.contains(c.answer) || c.answer.trim().isEmpty) return null;
    final pool = <String>{
      for (final o in lines)
        if (o.group == c.group && o.answer != c.answer && !c.text.contains(o.answer)) o.answer,
    }.toList()..shuffle(rnd);
    if (pool.length < 3) return null;
    return _item(c.id, c.text.replaceFirst(c.answer, '____'), [c.answer, ...pool.take(3)], c.subject, id, rnd);
  }

  @override
  Future<List<DrillItem>> items({required int count, required String lang, required Random rnd, int tier = 2}) async {
    final l = [...lines]..shuffle(rnd);
    return [for (final c in l) ?itemFor(c, rnd)].take(count).toList();
  }
}

/// A fixed list of items (MCQs from the app, a "repeat mistakes" round…).
class ListDrillSource extends DrillSource {
  ListDrillSource({
    required this.id,
    required this.titleHi,
    String? titleEn,
    required this.subject,
    required this.list,
    this.kind = DrillKind.exam,
    this.shuffle = true,
    this.repeat = false,
  }) : titleEn = titleEn ?? titleHi;
  @override
  final String id;
  final String titleHi, titleEn;
  @override
  final String subject;
  final List<DrillItem> list;
  @override
  final DrillKind kind;
  final bool shuffle;

  /// Cycle through the list when more items are asked for.
  final bool repeat;
  int _i = 0;
  @override
  String title(String lang) => lang == 'en' ? titleEn : titleHi;
  @override
  bool get numeric => list.isNotEmpty && list.every((i) => i.numericAnswer != null);

  @override
  Future<List<DrillItem>> items({required int count, required String lang, required Random rnd, int tier = 2}) async {
    final valid = list.where((i) => i.isValid).toList();
    if (shuffle && _i == 0) valid.shuffle(rnd);
    final out = <DrillItem>[];
    while (out.length < count && valid.isNotEmpty && (repeat || _i < valid.length)) {
      out.add(valid[_i % valid.length]);
      _i++;
    }
    return out;
  }
}

/// The app's question model, flattened. The app maps its `Question` to this once
/// (see INTEGRATION_v2.md); the package turns it into a [DrillItem] for the shown language.
class PracticeQuestion {
  const PracticeQuestion({
    required this.id,
    required this.answer,
    this.textHi,
    this.textEn,
    this.optionsHi,
    this.optionsEn,
    this.explanationHi,
    this.explanationEn,
    this.qtype = 'simple',
    this.ml,
    this.mle,
    this.subject = 'gk',
    this.body,
    this.recall = false,
    this.level,
  });
  final String id;
  final String? textHi, textEn, explanationHi, explanationEn;

  /// v0.3.8: कठिनाई 1 आसान · 2 मध्यम · 3 कठिन (null = पता नहीं) — शुरू-पन्ने के स्तर-चुनाव के लिए
  final int? level;

  /// Recall card (Essential Kit, tables): the short fact timer, not the exam pace.
  final bool recall;
  final List<String>? optionsHi, optionsEn;

  /// Correct option index (in the order given).
  final int answer;
  final String qtype;

  /// Parsed match layouts (`ml` from the Hindi text, `mle` from the English text).
  final Map<String, dynamic>? ml, mle;
  final String subject;

  /// Passed back to `questionBuilder` (e.g. the app's `Question`).
  final Object? body;

  /// Same language fallback as the app: missing language → the other one.
  /// v0.3.7: both languages present and different → the item carries its other-language twin ([DrillItem.alt]).
  bool get bilingual =>
      textHi != null && textEn != null && textHi!.trim() != textEn!.trim() && optionsHi != null && optionsEn != null && optionsHi!.length == optionsEn!.length;

  DrillItem? toDrillItem(String lang) {
    final en = lang == 'en';
    final text = (en ? (textEn ?? textHi) : (textHi ?? textEn)) ?? '';
    final opts = (en ? (optionsEn ?? optionsHi) : (optionsHi ?? optionsEn)) ?? const <String>[];
    final x = en ? (explanationEn ?? explanationHi) : (explanationHi ?? explanationEn);
    if (answer < 0 || answer >= opts.length) return null;
    final useEn = en ? textEn != null : textHi == null;
    final spec = qtype == 'match' || ml != null || mle != null ? MatchSpec.fromLayout(useEn ? mle : ml, opts[answer]) : null;
    final it = DrillItem(
      id: id,
      prompt: text,
      options: opts,
      correctIndex: answer,
      explanation: x,
      subject: subject,
      ref: id,
      kind: recall ? DrillKind.fact : DrillKind.exam,
      qtype: qtype,
      match: spec,
      body: body,
      lang: en ? 'en' : 'hi',
      alt: bilingual ? () => toDrillItem(en ? 'hi' : 'en') : null,
    );
    return it.isValid ? it : null;
  }
}

/// Variety inside a round (v0.3.2, director: "too many problems lead to the same answer"):
/// • no answer value twice in a round (when the level's range allows it);
/// • no operand pair twice, in either order;
/// • stages take a harder slice of the band (candidates sorted by size + carries);
/// • add/sub alternate between carry and no-carry where both exist.
/// The "round" is the last [window] items (a drill round has [DrillRules.roundSize]).
class MathVariety {
  MathVariety({this.window = 12, this.candidates = 80}); // 12 = DrillRules.roundSize
  final int window;
  final int candidates;
  final List<String> _answers = [];
  final List<String> _pairs = [];
  int _carryTurn = 0;

  static String pairKey(MathFact f) => f.args.length == 2 ? (f.args.toList()..sort()).join('|') : f.args.join('|');
  static String answerKey(MathFact f) => f.answer.show('en');

  /// Has a carry (add) or a borrow (sub) in some column.
  static bool carries(MathFact f) {
    if (f.args.length != 2 || (f.op != 'add' && f.op != 'sub')) return false;
    var x = f.args[0], y = f.args[1];
    while (x > 0 || y > 0) {
      if (f.op == 'add' ? (x % 10 + y % 10 >= 10) : (x % 10 < y % 10)) return true;
      x ~/= 10;
      y ~/= 10;
    }
    return false;
  }

  /// Rough difficulty inside a level: digits of the operands + carries.
  static double difficulty(MathFact f) {
    var d = 0.0;
    for (final a in f.args) {
      d += a.abs() <= 1 ? 0 : (log(a.abs()) / ln10);
    }
    var x = f.args.isNotEmpty ? f.args[0] : 0, y = f.args.length > 1 ? f.args[1] : 0;
    if (f.op == 'add' || f.op == 'sub') {
      while (x > 0 || y > 0) {
        if (f.op == 'add' ? (x % 10 + y % 10 >= 10) : (x % 10 < y % 10)) d += 0.6;
        x ~/= 10;
        y ~/= 10;
      }
    }
    return d;
  }

  void reset() {
    _answers.clear();
    _pairs.clear();
  }

  MathFact? pick(MathFact Function() gen, Random rnd, {int? stage, int stages = 1, bool Function(MathFact f)? accept}) {
    final pool = <MathFact>[];
    for (var i = 0; i < candidates; i++) {
      final f = gen();
      if (accept == null || accept(f)) pool.add(f);
    }
    if (pool.isEmpty) return null;
    // stage slice: sort by difficulty; stage s of n takes the s-th fifth (with a little overlap)
    var slice = pool;
    if (stage != null && stages > 1) {
      pool.sort((a, b) => difficulty(a).compareTo(difficulty(b)));
      final lo = (pool.length * stage / stages).floor();
      final hi = max(lo + 1, min(pool.length, (pool.length * (stage + 1.5) / stages).ceil()));
      slice = pool.sublist(min(lo, pool.length - 1), hi);
    }
    final wantCarry = (_carryTurn++) % 2 == 0;
    MathFact? best;
    var bestScore = -1;
    for (final f in slice..shuffle(rnd)) {
      var sc = 0;
      if (!_answers.contains(answerKey(f))) sc += 4;
      if (!_pairs.contains(pairKey(f))) sc += 2;
      if (carries(f) == wantCarry) sc += 1;
      if (sc > bestScore) {
        best = f;
        bestScore = sc;
        if (sc == 7) break;
      }
    }
    if (best == null) return null;
    if (bestScore < 6) {
      // the stage slice ran out of fresh answers/pairs — take the nearest fresh one from the whole band
      final mid = difficulty(best);
      final rest = [
        for (final f in pool)
          if (!_answers.contains(answerKey(f)) && !_pairs.contains(pairKey(f))) f,
      ]..sort((a, b) => (difficulty(a) - mid).abs().compareTo((difficulty(b) - mid).abs()));
      if (rest.isNotEmpty) best = rest.first;
    }
    _answers.add(answerKey(best));
    _pairs.add(pairKey(best));
    while (_answers.length > window) {
      _answers.removeAt(0);
    }
    while (_pairs.length > window) {
      _pairs.removeAt(0);
    }
    return best;
  }
}
