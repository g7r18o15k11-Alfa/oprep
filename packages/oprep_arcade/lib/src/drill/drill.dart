import 'dart:math';

import 'match.dart';

/// Fact recall (Essential Kit cards, tables, one-liners) vs an exam-type MCQ. Facts use the
/// short drill timer; exam items use the real exam's pace (see `ExamPace`).
enum DrillKind { fact, exam }

/// A word-order item (falling sentence-builder): tiles in canonical order plus every
/// accepted order (वाक्य बनाओ rule R2: only an end time/place/reason phrase may move to the front).
class OrderSpec {
  const OrderSpec({required this.tiles, required this.accepted, this.punct = '.', this.meaning});
  final List<String> tiles;
  final List<List<String>> accepted;
  final String punct;

  /// Hindi meaning (shown as the hint line).
  final String? meaning;

  bool accepts(List<String> words) => accepted.any((o) => o.length == words.length && List.generate(o.length, (i) => o[i] == words[i]).every((b) => b));

  /// Index of the first wrong word against the closest accepted order (−1 = correct).
  int firstWrong(List<String> words) {
    var best = 0;
    for (final o in accepted) {
      var k = 0;
      while (k < words.length && k < o.length && words[k] == o[k]) {
        k++;
      }
      if (k == o.length && k == words.length) return -1;
      if (k > best) best = k;
    }
    return best;
  }

  /// "I am here." — capital first letter + punctuation.
  String display(List<String> words) {
    if (words.isEmpty) return '';
    final first = words.first[0].toUpperCase() + words.first.substring(1);
    return [first, ...words.skip(1)].join(' ') + punct;
  }

  String get answerText => display(tiles);
}

final RegExp _blankRe = RegExp(r'_{2,}|\.{4,}|…+');

/// One fast-drill question: a prompt and 2–6 options (falling words may be up to 6), one correct.
///
/// Hosts build these from Essential Kit cards, one-liners and MCQs (see the adapters in
/// `drill_sources.dart` and `PracticeQuestion`). Invalid items are dropped, never shown.
class DrillItem {
  const DrillItem({
    required this.id,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    this.explanation,
    this.subject = 'gk',
    this.deckId,
    this.ref,
    this.kind = DrillKind.fact,
    this.qtype = 'simple',
    this.match,
    this.body,
    this.speak,
    this.speakLang,
    this.rule,
    this.order,
    this.lang,
    this.alt,
  });

  /// v0.3.7: the language this item is written in (`hi` / `en`; null = not language-bound).
  final String? lang;

  /// v0.3.7: the same question in the other language (null = only one language) — the in-game हिं/EN switch.
  final DrillItem? Function()? alt;

  /// Stable id (used for mastery streaks and callbacks), e.g. `tbl|7|8` or the app's question id.
  final String id;
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String? explanation;

  /// `math`, `reasoning`, `english`, `hindi`, `gk`, `science`, `polity`, … (free text).
  final String subject;

  /// The deck/source this came from (filled by the engine when null).
  final String? deckId;

  /// Opaque host reference (question id, card id) passed back in callbacks.
  final String? ref;
  final DrillKind kind;

  /// The app's question type tag: simple | negative | numeric | statement | assertion | sequence | match.
  final String qtype;

  /// Two-column match data (List-I / List-II + the answer code) when the item is a सुमेलन.
  final MatchSpec? match;

  /// Opaque host payload for `questionBuilder` (e.g. the app's `Question`), used by the
  /// static arena to render the body with the app's own widget.
  final Object? body;

  /// Spoken aloud after a right answer (e.g. the full sentence in शब्द-बारिश).
  final String? speak;

  /// BCP-47 voice for [speak]: `en-IN` / `hi-IN`.
  final String? speakLang;

  /// One-line rule shown at once on a wrong answer ("He/She के साथ verb+s").
  final String? rule;

  /// Word-order item (type-b falling sentence-builder); [options] then holds just the answer text.
  final OrderSpec? order;

  String get answer => options[correctIndex];

  bool get isValid => order != null ? (id.isNotEmpty && prompt.trim().isNotEmpty && order!.tiles.length >= 2 && order!.accepts(order!.tiles)) : _validChoice;

  bool get _validChoice =>
      id.isNotEmpty &&
      prompt.trim().isNotEmpty &&
      options.length >= 2 &&
      options.length <= 6 &&
      options.every((o) => o.trim().isNotEmpty) &&
      {for (final o in options) o.trim()}.length == options.length &&
      correctIndex >= 0 &&
      correctIndex < options.length;

  /// Fill-in-the-blank stem (`____`, `......`, `…`).
  bool get hasBlank => _blankRe.hasMatch(prompt);

  /// The prompt with every blank drawn as a visible "____".
  String get displayPrompt => prompt.replaceAll(_blankRe, '____');

  /// The answer as a whole number for the number pad: plain digits only, at most 6.
  int? get numericAnswer {
    final a = answer.trim();
    return RegExp(r'^\d{1,6}$').hasMatch(a) ? int.parse(a) : null;
  }

  /// Longest option, in characters (decides falling vs static options).
  int get longestOption => options.fold(0, (a, o) => max(a, o.trim().length));

  DrillItem copyWith({List<String>? options, int? correctIndex, String? deckId}) => DrillItem(
    id: id,
    prompt: prompt,
    options: options ?? this.options,
    correctIndex: correctIndex ?? this.correctIndex,
    explanation: explanation,
    subject: subject,
    deckId: deckId ?? this.deckId,
    ref: ref,
    kind: kind,
    qtype: qtype,
    match: match,
    body: body,
    speak: speak,
    speakLang: speakLang,
    rule: rule,
    order: order,
  );

  /// Same item with the options in a random order.
  DrillItem shuffled(Random rnd) {
    if (order != null) return this;
    final idx = List.generate(options.length, (i) => i)..shuffle(rnd);
    return copyWith(options: [for (final i in idx) options[i]], correctIndex: idx.indexOf(correctIndex));
  }

  @override
  String toString() => 'DrillItem($id: $prompt → $answer)';
}

/// Where Fast-Fire gets its items. The package ships built-in sources (tables, squares,
/// cubes, percentages, letter positions, Math Gym generators); the host adds its own
/// (Essential Kit decks, one-liners, MCQs) through `ArcadeConfig.drillSources`.
abstract class DrillSource {
  const DrillSource();

  /// Stable id (records are stored per id), e.g. `tables`, `ess:english-antonyms`.
  String get id;

  String title(String lang);

  /// Optional one-line description for the deck picker.
  String? subtitle(String lang) => null;

  /// Free-text subject (`math`, `reasoning`, `english`, …) for colours and callbacks.
  String get subject;

  /// True when every item has a [DrillItem.numericAnswer] (the number-pad variant is offered).
  bool get numeric => false;

  /// Fact decks get the short drill timer; exam decks use the exam pace.
  DrillKind get kind => DrillKind.fact;

  /// Up to [count] items at difficulty [tier] (1 easy … 3 hard; sources without tiers may
  /// ignore it). May return fewer; may repeat for small decks.
  Future<List<DrillItem>> items({required int count, required String lang, required Random rnd, int tier = 2});
}

/// A wrong (or timed-out) answer in any study game, for the host's mistake diary and spaced review.
class ArcadeMistake {
  const ArcadeMistake({
    required this.gameId,
    required this.itemId,
    required this.prompt,
    required this.answer,
    required this.subject,
    this.options = const [],
    this.chosen,
    this.deckId,
    this.ref,
    this.explanation,
    this.ms = 0,
  });
  final String gameId;
  final String itemId;
  final String prompt;
  final String answer;
  final String subject;
  final List<String> options;

  /// The option the student tapped / the number typed; null when time ran out.
  final String? chosen;
  final String? deckId;
  final String? ref;
  final String? explanation;
  final int ms;

  bool get timedOut => chosen == null;

  Map<String, Object?> toJson() => {
    'gameId': gameId,
    'itemId': itemId,
    'prompt': prompt,
    'answer': answer,
    'subject': subject,
    'options': options,
    'chosen': chosen,
    'deckId': deckId,
    'ref': ref,
    'explanation': explanation,
    'ms': ms,
  };

  @override
  String toString() => 'ArcadeMistake(${toJson()})';
}

/// An item the student now knows (see `MasteryRules`).
class ArcadeMastered {
  const ArcadeMastered({required this.gameId, required this.itemId, required this.prompt, required this.answer, required this.subject, this.deckId, this.ref});
  final String gameId;
  final String itemId;
  final String prompt;
  final String answer;
  final String subject;
  final String? deckId;
  final String? ref;

  @override
  String toString() => 'ArcadeMastered($gameId $itemId: $prompt → $answer)';
}

/// Per-question result in game practice (every answered or timed-out item), so the app's
/// mistake diary, mastery and coins keep working exactly as with its static MCQ screens.
class DrillQuestionResult {
  const DrillQuestionResult({
    required this.itemId,
    required this.correct,
    required this.ms,
    required this.allottedMs,
    this.ref,
    this.chosenIndex,
    this.matchPairsRight,
    this.matchPairsTotal,
    this.skin,
  });
  final String itemId;
  final String? ref;
  final bool correct;

  /// Index tapped in the item's ORIGINAL option order (before any shuffle); null = time ran
  /// out (or a match board was checked — see [matchPairsRight]).
  final int? chosenIndex;
  final int ms;
  final int allottedMs;

  /// Match play mode: how many pairs were right / how many there were.
  final int? matchPairsRight;
  final int? matchPairsTotal;

  /// Skin used for the item (`rain`, `arena`, `match`, `wave`, `rocket`).
  final String? skin;

  bool get timedOut => chosenIndex == null && matchPairsTotal == null;

  Map<String, Object?> toJson() => {
    'itemId': itemId,
    'ref': ref,
    'correct': correct,
    'chosenIndex': chosenIndex,
    'ms': ms,
    'allottedMs': allottedMs,
    'matchPairsRight': matchPairsRight,
    'matchPairsTotal': matchPairsTotal,
    'skin': skin,
  };

  @override
  String toString() => 'DrillQuestionResult(${toJson()})';
}

/// Text-to-speech provided by the host (the app uses flutter_tts). [lang] is a BCP-47 tag:
/// `en-IN` for English, `hi-IN` for Hindi. The returned future should complete when the
/// speech has finished (flutter_tts: `awaitSpeakCompletion(true)`).
typedef ArcadeSpeak = Future<void> Function(String text, String lang);

/// BCP-47 speech tag for an arcade language code.
String speechLang(String lang) => lang == 'en' ? 'en-IN' : 'hi-IN';
