// Word Rain (शब्द-बारिश): models, option building and the grammar checker.
//
// Every item is a sentence with ONE gap "_" and falling options. The checker below decides,
// from authored grammar tables (verb forms, frames, allow-lists of prepositions, Hindi noun
// genders…), which options are acceptable in the gap. A test requires exactly one: the answer.

import 'dart:math';

/// Item kinds (each has its own option builder and acceptance rule).
enum RainKind {
  /// English verb form; options = all forms of [RainSpec.key] (go/goes/went/gone/going).
  verb,

  /// English be/have agreement; [RainSpec.target] = subject phrase, [RainSpec.frame] = pres|past.
  agree,

  /// English pronoun; [RainSpec.key] = person (I, we, you, he, she, it, they), frame = case.
  pron,

  /// English article a / an / the.
  art,

  /// English preposition; [RainSpec.key] = allow-list key; explicit distractors.
  prep,

  /// English question auxiliary (Do/Does/Did/Am/Is/Are/Was/Were); frame = `person.after.tense`.
  quest,

  /// English wh-word; [RainSpec.key] = answer type; explicit distractors.
  wh,

  /// Hindi का/की/के; options का की के ने को.
  hiGen,

  /// Hindi ने/को/से/में/पर; frame = role, key = verb; explicit distractors.
  hiPost,

  /// Hindi agreement (लिंग); key = paradigm, target = the noun it agrees with.
  hiAgree,

  /// Hindi number (वचन); key = noun lemma.
  hiNum,

  /// English degree of comparison; key = adjective, frame = pos | comp | sup.
  degree,

  /// Indirect speech tense change; key = the auxiliary in the direct speech (am, will, can…).
  narr,

  /// Choose-the-word with an allow-list (one-word substitution, reporting verbs);
  /// key = allow-list key in [kPickAllow]; explicit distractors.
  pick,

  /// Hindi tense (काल); frame = past | future | habitual, target = subject noun; explicit distractors.
  hiTense,

  /// Hindi spelling (शुद्ध वर्तनी); explicit distractors (all known misspellings).
  hiSpell,
}

/// Authored data for one item. `_` marks the gap.
class RainSpec {
  const RainSpec(this.kind, this.text, this.answer, {this.key = '', this.frame = '', this.target = '', this.distractors = const []});
  final RainKind kind;
  final String text;
  final String answer;
  final String key;
  final String frame;
  final String target;
  final List<String> distractors;
}

/// A playable item: gap sentence, the answer and the wrong options (all close forms).
class RainItem {
  RainItem({required this.id, required this.lang, required this.topic, required this.spec, required this.options});
  final String id;

  /// Content language: `en` or `hi` (decides the speech voice).
  final String lang;
  final String topic;
  final RainSpec spec;

  /// options[0] is the answer.
  final List<String> options;

  String get text => spec.text;
  String get answer => spec.answer;
  List<String> get distractors => options.sublist(1);
  String get before => text.substring(0, text.indexOf('_'));
  String get after => text.substring(text.indexOf('_') + 1);

  /// The full sentence (spoken aloud on a right answer).
  String get full => text.replaceFirst('_', answer);
}

// =====================================================================================
// English lexicon
// =====================================================================================

enum Vf { base, s, past, v3, ing }

class Verb {
  const Verb(this.base, this.s, this.past, this.v3, this.ing, {this.tr = false, this.ditr = false});
  final String base, s, past, v3, ing;

  /// Takes a direct object whose passive could fit "be + V3" without an object after it.
  final bool tr;

  /// Can take two objects (passive "was given a book" keeps an object): never in "be + _ + NP".
  final bool ditr;

  Map<Vf, String> get forms => {Vf.base: base, Vf.s: s, Vf.past: past, Vf.v3: v3, Vf.ing: ing};

  /// Distinct surface forms, in a fixed order.
  List<String> get distinct => {base, s, past, v3, ing}.toList();
  Set<Vf> roles(String w) => {
    for (final e in forms.entries)
      if (e.value == w) e.key,
  };
}

const Map<String, Verb> kVerbs = {
  'arrive': Verb('arrive', 'arrives', 'arrived', 'arrived', 'arriving'),
  'become': Verb('become', 'becomes', 'became', 'become', 'becoming'),
  'begin': Verb('begin', 'begins', 'began', 'begun', 'beginning', tr: true),
  'boil': Verb('boil', 'boils', 'boiled', 'boiled', 'boiling', tr: true),
  'break': Verb('break', 'breaks', 'broke', 'broken', 'breaking', tr: true),
  'bite': Verb('bite', 'bites', 'bit', 'bitten', 'biting', tr: true),
  'bring': Verb('bring', 'brings', 'brought', 'brought', 'bringing', tr: true, ditr: true),
  'brush': Verb('brush', 'brushes', 'brushed', 'brushed', 'brushing', tr: true),
  'build': Verb('build', 'builds', 'built', 'built', 'building', tr: true, ditr: true),
  'buy': Verb('buy', 'buys', 'bought', 'bought', 'buying', tr: true, ditr: true),
  'call': Verb('call', 'calls', 'called', 'called', 'calling', tr: true),
  'catch': Verb('catch', 'catches', 'caught', 'caught', 'catching', tr: true),
  'celebrate': Verb('celebrate', 'celebrates', 'celebrated', 'celebrated', 'celebrating', tr: true),
  'check': Verb('check', 'checks', 'checked', 'checked', 'checking', tr: true),
  'clean': Verb('clean', 'cleans', 'cleaned', 'cleaned', 'cleaning', tr: true),
  'climb': Verb('climb', 'climbs', 'climbed', 'climbed', 'climbing'),
  'come': Verb('come', 'comes', 'came', 'come', 'coming'),
  'cross': Verb('cross', 'crosses', 'crossed', 'crossed', 'crossing', tr: true),
  'cry': Verb('cry', 'cries', 'cried', 'cried', 'crying'),
  'cut': Verb('cut', 'cuts', 'cut', 'cut', 'cutting', tr: true),
  'dance': Verb('dance', 'dances', 'danced', 'danced', 'dancing'),
  'dig': Verb('dig', 'digs', 'dug', 'dug', 'digging', tr: true),
  'do': Verb('do', 'does', 'did', 'done', 'doing', tr: true),
  'drink': Verb('drink', 'drinks', 'drank', 'drunk', 'drinking', tr: true),
  'eat': Verb('eat', 'eats', 'ate', 'eaten', 'eating', tr: true),
  'fall': Verb('fall', 'falls', 'fell', 'fallen', 'falling'),
  'fill': Verb('fill', 'fills', 'filled', 'filled', 'filling', tr: true),
  'fly': Verb('fly', 'flies', 'flew', 'flown', 'flying', tr: true),
  'get': Verb('get', 'gets', 'got', 'got', 'getting', tr: true, ditr: true),
  'give': Verb('give', 'gives', 'gave', 'given', 'giving', tr: true, ditr: true),
  'go': Verb('go', 'goes', 'went', 'gone', 'going'),
  'grow': Verb('grow', 'grows', 'grew', 'grown', 'growing', tr: true),
  'have': Verb('have', 'has', 'had', 'had', 'having', tr: true),
  'hear': Verb('hear', 'hears', 'heard', 'heard', 'hearing', tr: true),
  'help': Verb('help', 'helps', 'helped', 'helped', 'helping', tr: true),
  'knock': Verb('knock', 'knocks', 'knocked', 'knocked', 'knocking'),
  'laugh': Verb('laugh', 'laughs', 'laughed', 'laughed', 'laughing'),
  'learn': Verb('learn', 'learns', 'learned', 'learned', 'learning', tr: true),
  'leave': Verb('leave', 'leaves', 'left', 'left', 'leaving', tr: true, ditr: true),
  'lift': Verb('lift', 'lifts', 'lifted', 'lifted', 'lifting', tr: true),
  'listen': Verb('listen', 'listens', 'listened', 'listened', 'listening'),
  'live': Verb('live', 'lives', 'lived', 'lived', 'living'),
  'look': Verb('look', 'looks', 'looked', 'looked', 'looking'),
  'lose': Verb('lose', 'loses', 'lost', 'lost', 'losing', tr: true),
  'make': Verb('make', 'makes', 'made', 'made', 'making', tr: true, ditr: true),
  'meet': Verb('meet', 'meets', 'met', 'met', 'meeting', tr: true),
  'miss': Verb('miss', 'misses', 'missed', 'missed', 'missing', tr: true),
  'obey': Verb('obey', 'obeys', 'obeyed', 'obeyed', 'obeying', tr: true),
  'open': Verb('open', 'opens', 'opened', 'opened', 'opening', tr: true),
  'pass': Verb('pass', 'passes', 'passed', 'passed', 'passing', tr: true, ditr: true),
  'plant': Verb('plant', 'plants', 'planted', 'planted', 'planting', tr: true),
  'play': Verb('play', 'plays', 'played', 'played', 'playing', tr: true, ditr: true),
  'practise': Verb('practise', 'practises', 'practised', 'practised', 'practising'),
  'rain': Verb('rain', 'rains', 'rained', 'rained', 'raining'),
  'read': Verb('read', 'reads', 'read', 'read', 'reading', tr: true, ditr: true),
  'respect': Verb('respect', 'respects', 'respected', 'respected', 'respecting', tr: true),
  'ride': Verb('ride', 'rides', 'rode', 'ridden', 'riding', tr: true),
  'ring': Verb('ring', 'rings', 'rang', 'rung', 'ringing', tr: true),
  'run': Verb('run', 'runs', 'ran', 'run', 'running'),
  'see': Verb('see', 'sees', 'saw', 'seen', 'seeing', tr: true),
  'serve': Verb('serve', 'serves', 'served', 'served', 'serving', tr: true),
  'shine': Verb('shine', 'shines', 'shone', 'shone', 'shining'),
  'shut': Verb('shut', 'shuts', 'shut', 'shut', 'shutting', tr: true),
  'sing': Verb('sing', 'sings', 'sang', 'sung', 'singing', tr: true, ditr: true),
  'sleep': Verb('sleep', 'sleeps', 'slept', 'slept', 'sleeping'),
  'solve': Verb('solve', 'solves', 'solved', 'solved', 'solving', tr: true),
  'speak': Verb('speak', 'speaks', 'spoke', 'spoken', 'speaking', tr: true),
  'study': Verb('study', 'studies', 'studied', 'studied', 'studying', tr: true),
  'sweep': Verb('sweep', 'sweeps', 'swept', 'swept', 'sweeping', tr: true),
  'swim': Verb('swim', 'swims', 'swam', 'swum', 'swimming'),
  'take': Verb('take', 'takes', 'took', 'taken', 'taking', tr: true, ditr: true),
  'talk': Verb('talk', 'talks', 'talked', 'talked', 'talking'),
  'teach': Verb('teach', 'teaches', 'taught', 'taught', 'teaching', tr: true, ditr: true),
  'tell': Verb('tell', 'tells', 'told', 'told', 'telling', tr: true, ditr: true),
  'think': Verb('think', 'thinks', 'thought', 'thought', 'thinking'),
  'throw': Verb('throw', 'throws', 'threw', 'thrown', 'throwing', tr: true, ditr: true),
  'tie': Verb('tie', 'ties', 'tied', 'tied', 'tying', tr: true),
  'visit': Verb('visit', 'visits', 'visited', 'visited', 'visiting', tr: true),
  'wait': Verb('wait', 'waits', 'waited', 'waited', 'waiting'),
  'wake': Verb('wake', 'wakes', 'woke', 'woken', 'waking'),
  'walk': Verb('walk', 'walks', 'walked', 'walked', 'walking'),
  'watch': Verb('watch', 'watches', 'watched', 'watched', 'watching', tr: true),
  'wear': Verb('wear', 'wears', 'wore', 'worn', 'wearing', tr: true),
  'win': Verb('win', 'wins', 'won', 'won', 'winning', tr: true),
  'work': Verb('work', 'works', 'worked', 'worked', 'working'),
  'write': Verb('write', 'writes', 'wrote', 'written', 'writing', tr: true, ditr: true),
};

/// Markers that rule out the past (and so pin the simple present).
const kPresentOnly = ['nowadays', 'these days', 'at present'];

/// Markers that pin the past.
final kPastMarker = RegExp(r'\b(yesterday|last|ago|in (1[89]|20)\d\d|when (he|she|I|we|they) was|when (he|she|I|we|they) were)\b', caseSensitive: false);

/// Markers that pin "now" (progressive / be-present questions).
const kNowMarkers = ['now', 'right now', 'at the moment', 'Look!', 'Listen!', 'Shh!', 'these days', 'at present', 'nowadays', 'this year'];

/// Third-person-singular subject heads (the word right before the gap in present-simple items).
const k3sHeads = {
  'sister',
  'ravi',
  'mother',
  'salma',
  'uncle',
  'teacher',
  'train',
  'grandfather',
  'aman',
  'shop',
  'brother',
  'cow',
  'neha',
  'baby',
  'father', //
  'family', 'he', 'she', 'it',
};

/// Non-3rd-singular subject heads.
const kNon3Heads = {'i', 'we', 'you', 'they', 'friends', 'children', 'parents', 'cousins', 'farmers'};

const kAux = {
  'am',
  'is',
  'are',
  'was',
  'were',
  'be',
  'been',
  'has',
  'have',
  'had',
  'do',
  'does',
  'did',
  'will',
  'can',
  'must',
  'should',
  'may',
  'might',
  'could',
  'would',
  'shall',
};
const kBeForms = {'am', 'is', 'are', 'was', 'were', 'be', 'been', 'being'};
const kModalsEtc = {
  'can',
  'could',
  'will',
  'would',
  'shall',
  'should',
  'may',
  'might',
  'must',
  'did',
  'does',
  'do',
  "can't",
  "didn't",
  "doesn't",
  "don't",
  "won't",
  'not', //
};

/// Words that start a direct object right after the gap (block a passive reading of V3).
const kObjectStarters = {
  'a',
  'an',
  'the',
  'my',
  'his',
  'her',
  'our',
  'their',
  'your',
  'its',
  'some',
  'two',
  'three',
  'ten',
  'english',
  'hindi',
  'cricket',
  'holi',
  'tea', //
};

/// Verbs that may follow "to" with a bare infinitive meaning (want to go, need to drink…).
const kToVerbs = {'want', 'wants', 'need', 'needs', 'going', 'ought', 'have', 'has', 'like', 'likes'};

/// Adverbs allowed between an auxiliary/subject and the gap.
const kGapAdverbs = {'not', 'already', 'just', 'never', 'ever', 'still', 'usually', 'always', 'all'};

/// Subject phrase → person (for be/have agreement). `pl` covers "you" too.
const Map<String, String> kSubjectPerson = {
  'The letter': '3s',
  'These cars': 'pl',
  'The match': '3s',
  'Many trees': 'pl',
  'This song': '3s',
  'One of my friends': '3s',
  'The news': '3s',
  'Mathematics': '3s',
  'My friends and I': 'pl',
  'Each of the students': '3s',
  'The boys': 'pl',
  'Neither Ravi nor his sister': '3s',
  'I': '1s',
  'The number of students in our class': '3s',
  'A number of students': 'pl',
  'My father, along with my uncles,': '3s',
  'Ravi and Mohan': 'pl',
  'a mango tree': '3s',
  'many books': 'pl',
  'The police': 'pl',
  'Cattle': 'pl',
  'Everybody': '3s',
  'The scissors': 'pl',
  'My new trousers': 'pl',
  'She': '3s',
  'They': 'pl',
  'We': 'pl',
  'The teacher, with her students,': '3s',
  'Bread': '3s',
  'Your glasses': 'pl',
  'Every boy and girl': '3s',
  'Physics': '3s',
  'He': '3s',
  'You': 'pl',
};

const Map<String, Map<String, Map<String, String>>> kAgree = {
  'be': {
    'pres': {'1s': 'am', '3s': 'is', 'pl': 'are'},
    'past': {'1s': 'was', '3s': 'was', 'pl': 'were'},
  },
  'have': {
    'pres': {'1s': 'have', '3s': 'has', 'pl': 'have'},
    'past': {'1s': 'had', '3s': 'had', 'pl': 'had'},
  },
};
const Map<String, List<String>> kAgreeForms = {
  'be': ['am', 'is', 'are', 'was', 'were'],
  'have': ['has', 'have', 'had', 'having'],
};

/// Pronoun forms and their roles (subject, object, determiner, possessive pronoun, reflexive).
const Map<String, Map<String, Set<String>>> kPronouns = {
  'I': {
    'I': {'subj'},
    'me': {'obj'},
    'my': {'det'},
    'mine': {'pron'},
    'myself': {'refl'},
  },
  'we': {
    'we': {'subj'},
    'us': {'obj'},
    'our': {'det'},
    'ours': {'pron'},
    'ourselves': {'refl'},
  },
  'you': {
    'you': {'subj', 'obj'},
    'your': {'det'},
    'yours': {'pron'},
    'yourself': {'refl'},
  },
  'he': {
    'he': {'subj'},
    'him': {'obj'},
    'his': {'det', 'pron'},
    'himself': {'refl'},
  },
  'she': {
    'she': {'subj'},
    'her': {'obj', 'det'},
    'hers': {'pron'},
    'herself': {'refl'},
  },
  'it': {
    'it': {'subj', 'obj'},
    'its': {'det'},
    "it's": {'itis'},
    'itself': {'refl'},
  },
  'they': {
    'they': {'subj'},
    'them': {'obj'},
    'their': {'det'},
    'theirs': {'pron'},
    'themselves': {'refl'},
  },
};

/// Which roles fit each frame. A possessive pronoun (mine, hers…) is a full noun phrase, so it
/// fits every NP slot ("Please give hers the book" = give her dog…): such forms are acceptable
/// in subject/object/reflexive slots and are therefore never offered there.
const Map<String, Set<String>> kPronAccept = {
  'subj': {'subj', 'pron'},
  'obj': {'obj', 'pron'},
  'refl': {'refl', 'pron'},
  'det': {'det'},
  'pron': {'pron'},
  'itis': {'itis'},
};

/// Words starting with a vowel SOUND (take "an").
const kVowelSound = {'easy', 'honest', 'hour', 'unusual', 'old', 'interesting', 'honour', 'ugly', 'mla', 'egg', 'umbrella', 'idea'};

/// Words starting with a consonant SOUND (take "a") — including the tricky u-/eu-/o- ones.
const kConsonantSound = {'beautiful', 'useful', 'week', 'day', 'one-sided', 'uniform', 'month', 'long', 'university', 'hot'};

/// Triggers after which "the" is impossible: such a/an, What a/an!, once/twice a.
const kAanTriggers = {'such', 'what', 'once', 'twice'};
const kSuperlatives = {'highest', 'tallest', 'best', 'biggest', 'fastest', 'costliest', 'most'};

/// Names that always take "the" (rivers, ranges, oceans, monuments, directions after "in").
const kTheUnique = {'ganga', 'himalayas', 'indian', 'taj', 'brahmaputra', 'east', 'west'};

/// Preposition allow-lists: EVERY preposition acceptable in the slot (generous on purpose;
/// distractors must come from outside the list).
const Map<String, Set<String>> kPrepAllow = {
  // time
  'clock': {'at', 'by', 'after', 'before', 'till', 'until', 'around', 'about', 'from', 'past', 'since', 'near', 'to', 'for', 'towards'},
  'day': {'on', 'by', 'after', 'before', 'from', 'till', 'until', 'since', 'for', 'over', 'through'},
  'month': {'in', 'by', 'during', 'after', 'before', 'from', 'till', 'until', 'since', 'through', 'for', 'over', 'throughout'},
  'partday': {'in', 'during', 'through', 'throughout', 'till', 'until', 'from', 'since', 'for', 'by'},
  'night': {'at', 'by', 'during', 'through', 'till', 'until', 'from', 'since', 'all'},
  'since': {'since', 'from', 'till', 'until', 'after', 'before', 'by', 'in', 'around'},
  'for': {'for', 'over', 'about', 'around', 'within', 'in', 'during', 'under', 'nearly'},
  // fixed collocations
  'afraid': {'of', 'for'},
  'fond': {'of'},
  'interested': {'in'},
  'proud': {'of', 'for'},
  'good': {'at', 'in', 'with', 'for', 'to', 'about'},
  'depend': {'on', 'upon'},
  'listen': {'to', 'for', 'with'},
  'full': {'of', 'with'},
  'belong': {'to', 'in', 'with'},
  'believe': {'in'},
  'agree': {'with', 'to', 'on', 'about'},
  'congratulate': {'on', 'for', 'with'},
  'suffer': {'from', 'for', 'in', 'with'},
  'famous': {'for', 'as', 'in', 'among', 'across', 'around', 'throughout', 'with'},
  'angry': {'with', 'at', 'about', 'for', 'over'},
  'tired': {'of', 'from', 'after', 'with'},
  'jealous': {'of'},
  'similar': {'to', 'in'},
  'capable': {'of'},
  'aware': {'of'},
  'kind': {'to', 'of', 'with', 'towards'},
  'reply': {'to', 'with', 'in', 'by'},
  'consist': {'of', 'in'},
  'prevent': {'from'},
  'thank': {'for'},
  'arrive': {'in', 'at', 'from', 'near', 'into'},
  'insist': {'on', 'upon'},
};

/// The surface forms of a fixed-collocation head (must appear just before the gap).
const Map<String, List<String>> kPrepHeads = {
  'afraid': ['afraid'],
  'fond': ['fond'],
  'interested': ['interested'],
  'proud': ['proud'],
  'good': ['good'],
  'depend': ['depends'],
  'listen': ['listen'],
  'full': ['full'],
  'belong': ['belongs'],
  'believe': ['believe'],
  'agree': ['agree'],
  'congratulate': ['congratulated her'],
  'suffer': ['suffering'],
  'famous': ['famous'],
  'angry': ['angry'],
  'tired': ['tired'],
  'jealous': ['jealous'],
  'similar': ['similar'],
  'capable': ['capable'],
  'aware': ['aware'],
  'kind': ['kind'],
  'reply': ['reply'],
  'consist': ['consists'],
  'prevent': ['prevented us'],
  'thank': ['Thank you'],
  'arrive': ['arrived'],
  'insist': ['insisted'],
};

final Map<String, RegExp> kTimeHeads = {
  'clock': RegExp(r"^_ (\d|half|noon|sunrise|midnight)"),
  'day': RegExp(
    r'^_ (Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday|\d{1,2} (January|February|March|April|May|June|July|August|September|October|November|December))',
  ),
  'month': RegExp(r'^_ (January|February|March|April|May|June|July|August|September|October|November|December|summer|winter|autumn|spring|\d{4})'),
  'partday': RegExp(r'^_ the (morning|evening|afternoon)'),
  'night': RegExp(r'^_ night'),
  'since': RegExp(r'^_ (\d{4}|Monday|last)'),
  'for': RegExp(r'^_ (two|three|five|ten|an?) '),
};

/// Wh-word allowed per answer type (the reply after "—" decides the type).
const Map<String, Set<String>> kWhAllow = {
  'place': {'Where'},
  'time': {'When'},
  'person': {'Who', 'Whom'},
  'reason': {'Why'},
  'means': {'How'},
  'state': {'How'},
  'thing': {'What'},
  'owner': {'Whose'},
  'choice': {'Which', 'What'},
};

const kQuestAux = ['Do', 'Does', 'Did', 'Am', 'Is', 'Are', 'Was', 'Were'];

/// Expected question auxiliary for `person.after.tense` (after = base | ing | pred).
String questAux(String frame) {
  final p = frame.split('.');
  final person = p[0], after = p[1], tense = p[2];
  if (after == 'base') return tense == 'past' ? 'Did' : (person == '3s' ? 'Does' : 'Do');
  if (tense == 'past') return person == 'pl' ? 'Were' : 'Was';
  return switch (person) {
    '1s' => 'Am',
    '3s' => 'Is',
    _ => 'Are',
  };
}

/// Adjective forms: (positive, comparative, superlative, a wrong "close form").
/// The wrong form is a double comparative ("more taller") or a false -er on a long adjective.
const Map<String, (String, String, String, String)> kAdjectives = {
  'tall': ('tall', 'taller', 'tallest', 'more taller'),
  'high': ('high', 'higher', 'highest', 'more higher'),
  'big': ('big', 'bigger', 'biggest', 'more bigger'),
  'old': ('old', 'older', 'oldest', 'more older'),
  'heavy': ('heavy', 'heavier', 'heaviest', 'more heavier'),
  'hot': ('hot', 'hotter', 'hottest', 'more hotter'),
  'fast': ('fast', 'faster', 'fastest', 'more faster'),
  'good': ('good', 'better', 'best', 'more better'),
  'bad': ('bad', 'worse', 'worst', 'more worse'),
  'cold': ('cold', 'colder', 'coldest', 'more colder'),
  'long': ('long', 'longer', 'longest', 'more longer'),
  'easy': ('easy', 'easier', 'easiest', 'more easier'),
  'beautiful': ('beautiful', 'more beautiful', 'most beautiful', 'beautifuller'),
  'difficult': ('difficult', 'more difficult', 'most difficult', 'difficulter'),
  'important': ('important', 'more important', 'most important', 'importanter'),
  'expensive': ('expensive', 'more expensive', 'most expensive', 'expensiver'),
};

/// Phrases after a superlative gap that make the comparison "of all" (not of two).
final kSupCue = RegExp(r'_ \w+ (in the|in our|in India|of all|of my|of the)|_ (in the|in our|of all|of the) ');

/// Exam convention for indirect speech with a past reporting verb (said / told).
const Map<String, String> kBackshift = {
  'am': 'was', 'is': 'was', 'are': 'were', 'will': 'would', 'can': 'could', 'may': 'might', 'shall': 'should', 'has': 'had', 'have': 'had', //
};
const Map<String, List<String>> kNarrFamily = {
  'am': ['was', 'am', 'is', 'were'],
  'is': ['was', 'is', 'were', 'are'],
  'are': ['were', 'are', 'was', 'is'],
  'will': ['would', 'will', 'shall', 'can'],
  'can': ['could', 'can', 'will', 'may'],
  'may': ['might', 'may', 'can', 'will'],
  'has': ['had', 'has', 'have', 'having'],
  'have': ['had', 'have', 'has', 'having'],
};

/// Allow-lists for [RainKind.pick]: EVERY word that fits (generous; distractors come from outside).
const Map<String, Set<String>> kPickAllow = {
  // reporting verbs
  'told_obj': {'told', 'informed', 'assured', 'reminded', 'warned', 'promised', 'convinced', 'taught', 'showed'},
  'said_noobj': {
    'said',
    'explained',
    'replied',
    'added',
    'announced',
    'admitted',
    'complained',
    'felt',
    'thought',
    'knew',
    'agreed',
    'answered',
    'claimed',
    'wrote',
  },
  'told_obj_to': {
    'told',
    'asked',
    'ordered',
    'requested',
    'advised',
    'wanted',
    'warned',
    'reminded',
    'allowed',
    'begged',
    'urged',
    'invited',
    'helped',
    'forced',
    'expected',
  },
  // one-word substitution (definition → words that fit)
  'cannot_read': {'illiterate', 'unlettered', 'uneducated'},
  'books_reading': {'library', 'reading room'},
  'no_meat': {'vegetarian', 'vegan'},
  'children_doctor': {'paediatrician', 'pediatrician'},
  'space': {'astronauts', 'cosmonauts', 'spacemen'},
  'walk_road': {'pedestrians', 'walkers'},
  'watch_match': {'spectators', 'viewers', 'onlookers', 'fans'},
  'eat_plants': {'herbivores', 'herbivorous'},
  'eat_flesh': {'carnivores', 'carnivorous'},
  'same_meaning': {'synonyms'},
  'opposite_meaning': {'antonyms', 'opposites'},
  'by_people': {'democracy'},
  'by_king': {'monarchy', 'kingship'},
  'birds': {'ornithology'},
  'insects': {'entomology'},
  'plants': {'botany', 'phytology'},
  'not_heard': {'inaudible'},
  'not_read': {'illegible', 'unreadable'},
  'not_eaten': {'inedible', 'uneatable'},
  'not_seen': {'invisible', 'unseen'},
  'not_defeated': {'invincible', 'unbeatable', 'unconquerable', 'invulnerable'},
  'not_cured': {'incurable'},
  'not_avoided': {'inevitable', 'unavoidable'},
  'everywhere': {'omnipresent', 'ubiquitous'},
  'knows_all': {'omniscient', 'all-knowing'},
  'own_life': {'autobiographies', 'memoirs'},
};

/// Cue that must appear in a pick item (guards against a definition drifting from its key).
const Map<String, String> kPickCue = {
  'told_obj': ' me that',
  'said_noobj': ' that ',
  'told_obj_to': ' to ',
  'cannot_read': 'cannot read',
  'books_reading': 'books',
  'no_meat': 'meat',
  'children_doctor': 'children',
  'space': 'space',
  'walk_road': 'walk',
  'watch_match': 'watch',
  'eat_plants': 'only plants',
  'eat_flesh': 'only flesh',
  'same_meaning': 'same meaning',
  'opposite_meaning': 'opposite',
  'by_people': 'by the people',
  'by_king': 'king',
  'birds': 'birds',
  'insects': 'insects',
  'plants': 'plants',
  'not_heard': 'heard',
  'not_read': 'read',
  'not_eaten': 'eaten',
  'not_seen': 'seen',
  'not_defeated': 'defeated',
  'not_cured': 'cured',
  'not_avoided': 'avoided',
  'everywhere': 'everywhere',
  'knows_all': 'knows everything',
  'own_life': 'themselves',
};

// =====================================================================================
// Hindi lexicon
// =====================================================================================

/// gender: m | f. Forms: singular direct/oblique, plural direct/oblique.
/// [hon]: honorific noun (plural agreement possible / required).
class HiNoun {
  const HiNoun(this.g, this.sd, this.so, this.pd, this.po, {this.mass = false, this.hon = false, this.plOnly = false});
  final String g, sd, so, pd, po;

  /// Mass noun: singular only (दूध, पानी, चाय…).
  final bool mass;
  final bool hon;

  /// Used only in the plural (लोग).
  final bool plOnly;

  /// (number, case) roles a surface form can have.
  Set<(String, String)> roles(String w) => {
    if (w == sd && !plOnly) ('sg', 'dir'),
    if (w == so && !plOnly) ('sg', 'obl'),
    if (w == pd && !mass) ('pl', 'dir'),
    if (w == po && !mass) ('pl', 'obl'),
  };
  List<String> get distinct => {if (!plOnly) sd, if (!plOnly) so, if (!mass) pd, if (!mass) po}.toList();
}

const Map<String, HiNoun> kHiNouns = {
  'अध्यापिका': HiNoun('f', 'अध्यापिका', 'अध्यापिका', 'अध्यापिकाएँ', 'अध्यापिकाओं'),
  'आँख': HiNoun('f', 'आँख', 'आँख', 'आँखें', 'आँखों'),
  'आम': HiNoun('m', 'आम', 'आम', 'आम', 'आमों'),
  'आवाज़': HiNoun('f', 'आवाज़', 'आवाज़', 'आवाज़ें', 'आवाज़ों'),
  'इनाम': HiNoun('m', 'इनाम', 'इनाम', 'इनाम', 'इनामों'),
  'उम्र': HiNoun('f', 'उम्र', 'उम्र', 'उम्रें', 'उम्रों', mass: true),
  'औरत': HiNoun('f', 'औरत', 'औरत', 'औरतें', 'औरतों'),
  'कंबल': HiNoun('m', 'कंबल', 'कंबल', 'कंबल', 'कंबलों'),
  'कपड़ा': HiNoun('m', 'कपड़ा', 'कपड़े', 'कपड़े', 'कपड़ों'),
  'कमरा': HiNoun('m', 'कमरा', 'कमरे', 'कमरे', 'कमरों'),
  'कमीज़': HiNoun('f', 'कमीज़', 'कमीज़', 'कमीज़ें', 'कमीज़ों'),
  'कलम': HiNoun('f', 'कलम', 'कलम', 'कलमें', 'कलमों'),
  'कली': HiNoun('f', 'कली', 'कली', 'कलियाँ', 'कलियों'),
  'कहानी': HiNoun('f', 'कहानी', 'कहानी', 'कहानियाँ', 'कहानियों'),
  'किताब': HiNoun('f', 'किताब', 'किताब', 'किताबें', 'किताबों'),
  'किसान': HiNoun('m', 'किसान', 'किसान', 'किसान', 'किसानों'),
  'कुर्सी': HiNoun('f', 'कुर्सी', 'कुर्सी', 'कुर्सियाँ', 'कुर्सियों'),
  'केला': HiNoun('m', 'केला', 'केले', 'केले', 'केलों'),
  'कौआ': HiNoun('m', 'कौआ', 'कौए', 'कौए', 'कौओं'),
  'खाना': HiNoun('m', 'खाना', 'खाने', 'खाने', 'खानों', mass: true),
  'खिड़की': HiNoun('f', 'खिड़की', 'खिड़की', 'खिड़कियाँ', 'खिड़कियों'),
  'खेत': HiNoun('m', 'खेत', 'खेत', 'खेत', 'खेतों'),
  'गाड़ी': HiNoun('f', 'गाड़ी', 'गाड़ी', 'गाड़ियाँ', 'गाड़ियों'),
  'गाना': HiNoun('m', 'गाना', 'गाने', 'गाने', 'गानों'),
  'गाय': HiNoun('f', 'गाय', 'गाय', 'गायें', 'गायों'),
  'गुब्बारा': HiNoun('m', 'गुब्बारा', 'गुब्बारे', 'गुब्बारे', 'गुब्बारों'),
  'घंटी': HiNoun('f', 'घंटी', 'घंटी', 'घंटियाँ', 'घंटियों'),
  'घड़ी': HiNoun('f', 'घड़ी', 'घड़ी', 'घड़ियाँ', 'घड़ियों'),
  'घर': HiNoun('m', 'घर', 'घर', 'घर', 'घरों'),
  'घुटना': HiNoun('m', 'घुटना', 'घुटने', 'घुटने', 'घुटनों'),
  'घोंसला': HiNoun('m', 'घोंसला', 'घोंसले', 'घोंसले', 'घोंसलों'),
  'घोड़ा': HiNoun('m', 'घोड़ा', 'घोड़े', 'घोड़े', 'घोड़ों'),
  'चश्मा': HiNoun('m', 'चश्मा', 'चश्मे', 'चश्मे', 'चश्मों'),
  'चाबी': HiNoun('f', 'चाबी', 'चाबी', 'चाबियाँ', 'चाबियों'),
  'चाय': HiNoun('f', 'चाय', 'चाय', 'चाय', 'चायों', mass: true),
  'चिट्ठी': HiNoun('f', 'चिट्ठी', 'चिट्ठी', 'चिट्ठियाँ', 'चिट्ठियों'),
  'चिड़िया': HiNoun('f', 'चिड़िया', 'चिड़िया', 'चिड़ियाँ', 'चिड़ियों'),
  'चोर': HiNoun('m', 'चोर', 'चोर', 'चोर', 'चोरों'),
  'जन्मदिन': HiNoun('m', 'जन्मदिन', 'जन्मदिन', 'जन्मदिन', 'जन्मदिनों'),
  'जूता': HiNoun('m', 'जूता', 'जूते', 'जूते', 'जूतों'),
  'झंडा': HiNoun('m', 'झंडा', 'झंडे', 'झंडे', 'झंडों'),
  'टोपी': HiNoun('f', 'टोपी', 'टोपी', 'टोपियाँ', 'टोपियों'),
  'ठंड': HiNoun('f', 'ठंड', 'ठंड', 'ठंड', 'ठंडों', mass: true),
  'डाली': HiNoun('f', 'डाली', 'डाली', 'डालियाँ', 'डालियों'),
  'डिब्बा': HiNoun('m', 'डिब्बा', 'डिब्बे', 'डिब्बे', 'डिब्बों'),
  'तारा': HiNoun('m', 'तारा', 'तारे', 'तारे', 'तारों'),
  'तितली': HiNoun('f', 'तितली', 'तितली', 'तितलियाँ', 'तितलियों'),
  'दवा': HiNoun('f', 'दवा', 'दवा', 'दवाएँ', 'दवाओं'),
  'दादी': HiNoun('f', 'दादी', 'दादी', 'दादियाँ', 'दादियों', hon: true),
  'दुकान': HiNoun('f', 'दुकान', 'दुकान', 'दुकानें', 'दुकानों'),
  'दूध': HiNoun('m', 'दूध', 'दूध', 'दूध', 'दूधों', mass: true),
  'दोस्त': HiNoun('m', 'दोस्त', 'दोस्त', 'दोस्त', 'दोस्तों'),
  'नदी': HiNoun('f', 'नदी', 'नदी', 'नदियाँ', 'नदियों'),
  'नानी': HiNoun('f', 'नानी', 'नानी', 'नानियाँ', 'नानियों', hon: true),
  'पत्ता': HiNoun('m', 'पत्ता', 'पत्ते', 'पत्ते', 'पत्तों'),
  'परदा': HiNoun('m', 'परदा', 'परदे', 'परदे', 'परदों'),
  'पराठा': HiNoun('m', 'पराठा', 'पराठे', 'पराठे', 'पराठों'),
  'पानी': HiNoun('m', 'पानी', 'पानी', 'पानी', 'पानियों', mass: true),
  'पिताजी': HiNoun('m', 'पिताजी', 'पिताजी', 'पिताजी', 'पिताजी', hon: true, plOnly: true),
  'पुल': HiNoun('m', 'पुल', 'पुल', 'पुल', 'पुलों'),
  'पुलिस': HiNoun('f', 'पुलिस', 'पुलिस', 'पुलिस', 'पुलिस', mass: true),
  'पुस्तक': HiNoun('f', 'पुस्तक', 'पुस्तक', 'पुस्तकें', 'पुस्तकों'),
  'पेड़': HiNoun('m', 'पेड़', 'पेड़', 'पेड़', 'पेड़ों'),
  'पैसा': HiNoun('m', 'पैसा', 'पैसे', 'पैसे', 'पैसों'),
  'पौधा': HiNoun('m', 'पौधा', 'पौधे', 'पौधे', 'पौधों'),
  'बकरी': HiNoun('f', 'बकरी', 'बकरी', 'बकरियाँ', 'बकरियों'),
  'बच्चा': HiNoun('m', 'बच्चा', 'बच्चे', 'बच्चे', 'बच्चों'),
  'बछड़ा': HiNoun('m', 'बछड़ा', 'बछड़े', 'बछड़े', 'बछड़ों'),
  'बस': HiNoun('f', 'बस', 'बस', 'बसें', 'बसों'),
  'बस्ता': HiNoun('m', 'बस्ता', 'बस्ते', 'बस्ते', 'बस्तों'),
  'बहन': HiNoun('f', 'बहन', 'बहन', 'बहनें', 'बहनों'),
  'बाज़ार': HiNoun('m', 'बाज़ार', 'बाज़ार', 'बाज़ार', 'बाज़ारों'),
  'बुखार': HiNoun('m', 'बुखार', 'बुखार', 'बुखार', 'बुखारों', mass: true),
  'बेटा': HiNoun('m', 'बेटा', 'बेटे', 'बेटे', 'बेटों'),
  'बैल': HiNoun('m', 'बैल', 'बैल', 'बैल', 'बैलों'),
  'बोतल': HiNoun('f', 'बोतल', 'बोतल', 'बोतलें', 'बोतलों'),
  'भाई': HiNoun('m', 'भाई', 'भाई', 'भाई', 'भाइयों'),
  'भूख': HiNoun('f', 'भूख', 'भूख', 'भूख', 'भूखों', mass: true),
  'मछली': HiNoun('f', 'मछली', 'मछली', 'मछलियाँ', 'मछलियों'),
  'मलाई': HiNoun('f', 'मलाई', 'मलाई', 'मलाई', 'मलाइयों', mass: true),
  'माँ': HiNoun('f', 'माँ', 'माँ', 'माँएँ', 'माँओं', hon: true),
  'मिठाई': HiNoun('f', 'मिठाई', 'मिठाई', 'मिठाइयाँ', 'मिठाइयों'),
  'मेज़': HiNoun('f', 'मेज़', 'मेज़', 'मेज़ें', 'मेज़ों'),
  'मेला': HiNoun('m', 'मेला', 'मेले', 'मेले', 'मेलों'),
  'मेहमान': HiNoun('m', 'मेहमान', 'मेहमान', 'मेहमान', 'मेहमानों'),
  'मैदान': HiNoun('m', 'मैदान', 'मैदान', 'मैदान', 'मैदानों'),
  'मौसम': HiNoun('m', 'मौसम', 'मौसम', 'मौसम', 'मौसमों'),
  'रंगोली': HiNoun('f', 'रंगोली', 'रंगोली', 'रंगोलियाँ', 'रंगोलियों'),
  'राजधानी': HiNoun('f', 'राजधानी', 'राजधानी', 'राजधानियाँ', 'राजधानियों'),
  'रास्ता': HiNoun('m', 'रास्ता', 'रास्ते', 'रास्ते', 'रास्तों'),
  'रुपया': HiNoun('m', 'रुपया', 'रुपये', 'रुपये', 'रुपयों'),
  'रेलगाड़ी': HiNoun('f', 'रेलगाड़ी', 'रेलगाड़ी', 'रेलगाड़ियाँ', 'रेलगाड़ियों'),
  'रोटी': HiNoun('f', 'रोटी', 'रोटी', 'रोटियाँ', 'रोटियों'),
  'लड़का': HiNoun('m', 'लड़का', 'लड़के', 'लड़के', 'लड़कों'),
  'लड़की': HiNoun('f', 'लड़की', 'लड़की', 'लड़कियाँ', 'लड़कियों'),
  'लोग': HiNoun('m', 'लोग', 'लोग', 'लोग', 'लोगों', plOnly: true),
  'शेर': HiNoun('m', 'शेर', 'शेर', 'शेर', 'शेरों'),
  'सड़क': HiNoun('f', 'सड़क', 'सड़क', 'सड़कें', 'सड़कों'),
  'साइकिल': HiNoun('f', 'साइकिल', 'साइकिल', 'साइकिलें', 'साइकिलों'),
  'सब्ज़ी': HiNoun('f', 'सब्ज़ी', 'सब्ज़ी', 'सब्ज़ियाँ', 'सब्ज़ियों'),
  'हाथ': HiNoun('m', 'हाथ', 'हाथ', 'हाथ', 'हाथों'),
  // proper names used as agreement targets
  'टीम': HiNoun('f', 'टीम', 'टीम', 'टीमें', 'टीमों'),
  'राम': HiNoun('m', 'राम', 'राम', 'राम', 'राम'),
  'रवि': HiNoun('m', 'रवि', 'रवि', 'रवि', 'रवि'),
  'अमन': HiNoun('m', 'अमन', 'अमन', 'अमन', 'अमन'),
  'नेहा': HiNoun('f', 'नेहा', 'नेहा', 'नेहा', 'नेहा'),
  'राजू': HiNoun('m', 'राजू', 'राजू', 'राजू', 'राजू'),
  'मोहन': HiNoun('m', 'मोहन', 'मोहन', 'मोहन', 'मोहन'),
  'सीता': HiNoun('f', 'सीता', 'सीता', 'सीता', 'सीता'),
};

/// Words that may follow a gap but are not possessable nouns (verbs, adjectives, adverbs,
/// place names): no genitive reading.
const kHiNonNouns = {
  'लंबा',
  'निकलती',
  'लिखता',
  'पटना',
  'फल',
  'गिर',
  'लौट',
  'बनी',
  'बीमार',
  'बहुत',
  'रहती',
  'रखी',
  'बैठे',
  'टँगी',
  'बसा',
  'दस',
  'बैठी',
  'उगता',
  'मेले',
  'खड़ी', //
  'तारे', 'किसान', 'आज', 'गाना', 'बंद', 'दूर',
};

/// Experiencer nouns: "X को भूख है" — को fits before them even in a copular sentence.
const kHiExperiencer = {'भूख', 'प्यास', 'बुखार', 'ज़ुकाम', 'डर', 'चिंता', 'शौक़', 'पता', 'याद', 'ख़ुशी', 'दुख'};

const kHiPostpositions = {'को', 'से', 'में', 'पर', 'ने', 'का', 'की', 'के', 'तक'};

/// Postposition the item's ROLE needs (the answer must be in it).
const Map<String, Set<String>> kHiRole = {
  'ne': {'ने'},
  'ko': {'को'},
  'se': {'से'},
  'me': {'में'},
  'par': {'पर'},
};

/// Other postpositions a verb (in the item's sense) also licenses on the gap NP — authored
/// from each verb's valency. Distractors must avoid these.
const Map<String, Set<String>> kHiVerbLicense = {
  'खाना': {}, // खाया
  'पीना': {}, // पिया
  'जोतना': {},
  'बनाना(रोटी)': {'के लिए'},
  'बनाना(पुल)': {'पर'},
  'धोना': {},
  'चुराना': {'से'},
  'फहराना': {'पर'},
  'बनाना(रंगोली)': {'पर', 'में'},
  'पकड़ना': {},
  'पिलाना': {},
  'देना': {},
  'लिखना(चिट्ठी)': {'पर'},
  'लगना(भूख)': {},
  'होना(बुखार)': {},
  'दिलाना': {},
  'बाँटना': {'में'},
  'लगना(पसंद)': {},
  'जाना(है)': {},
  'सुनना(पसंद)': {},
  'तुलना': {}, // X से लंबा
  'निकलना': {},
  'लिखना(पेन)': {'पर', 'में'},
  'जाना(बस)': {'में', 'पर'},
  'काटना': {'पर'},
  'गिरना(छत)': {'पर', 'में'},
  'लौटना': {'को', 'में'},
  'बनना(सामग्री)': {'का', 'की', 'के'},
  'बीमार(समय)': {'तक'},
  'प्यार': {'को', 'पर'},
  'लेना': {},
  'रहना(मछली)': {'पर'},
  'रखना': {'में'},
  'बैठना': {'पर', 'में'},
  'टँगना': {'में'},
  'बसना': {'में'},
  'होना(जेब)': {'पर'},
  'उगना': {'से'},
  'जाना(समय)': {},
  'खड़ा': {'में'},
  'चमकना': {'पर'},
  'काम': {'पर'},
};

/// Agreement paradigms: form → set of (gender, number) it fits. `*` = any number.
const Map<String, Map<String, Set<String>>> kHiParadigms = {
  'रहा': {
    'रहा': {'m.sg'},
    'रही': {'f.sg', 'f.pl'},
    'रहे': {'m.pl'},
  },
  'था': {
    'था': {'m.sg'},
    'थी': {'f.sg'},
    'थे': {'m.pl'},
    'थीं': {'f.pl'},
  },
  'गया': {
    'गया': {'m.sg'},
    'गई': {'f.sg'},
    'गए': {'m.pl'},
    'गईं': {'f.pl'},
  },
  'मेरा': {
    'मेरा': {'m.sg'},
    'मेरी': {'f.sg', 'f.pl'},
    'मेरे': {'m.pl'},
  },
  'अच्छा': {
    'अच्छा': {'m.sg'},
    'अच्छी': {'f.sg', 'f.pl'},
    'अच्छे': {'m.pl'},
  },
  'बड़ा': {
    'बड़ा': {'m.sg'},
    'बड़ी': {'f.sg', 'f.pl'},
    'बड़े': {'m.pl'},
  },
  'नया': {
    'नया': {'m.sg'},
    'नई': {'f.sg', 'f.pl'},
    'नए': {'m.pl'},
  },
  'करता': {
    'करता': {'m.sg'},
    'करती': {'f.sg', 'f.pl'},
    'करते': {'m.pl'},
  },
  'लगाता': {
    'लगाता': {'m.sg'},
    'लगाती': {'f.sg', 'f.pl'},
    'लगाते': {'m.pl'},
  },
};

/// Hindi verb forms for काल items: form → (tense, gender). Masculine/feminine singular subjects only.
const Map<String, (String, String)> kHiTenseForms = {
  'गया': ('past', 'm'), 'गई': ('past', 'f'), 'जाएगा': ('future', 'm'), 'जाएगी': ('future', 'f'), 'जाता है': ('habitual', 'm'), 'जाती है': ('habitual', 'f'), //
  'आया': ('past', 'm'), 'आई': ('past', 'f'), 'आएगा': ('future', 'm'), 'आएगी': ('future', 'f'), 'आता है': ('habitual', 'm'), 'आती है': ('habitual', 'f'), //
  'उठा': ('past', 'm'), 'उठी': ('past', 'f'), 'उठेगा': ('future', 'm'), 'उठेगी': ('future', 'f'), 'उठता है': ('habitual', 'm'), 'उठती है': ('habitual', 'f'), //
  'लौटा': ('past', 'm'),
  'लौटी': ('past', 'f'),
  'लौटेगा': ('future', 'm'),
  'लौटेगी': ('future', 'f'),
  'लौटता है': ('habitual', 'm'),
  'लौटती है': ('habitual', 'f'), //
  'सोया': ('past', 'm'),
  'सोई': ('past', 'f'),
  'सोएगा': ('future', 'm'),
  'सोएगी': ('future', 'f'),
  'सोता है': ('habitual', 'm'),
  'सोती है': ('habitual', 'f'), //
  'दौड़ा': ('past', 'm'),
  'दौड़ी': ('past', 'f'),
  'दौड़ेगा': ('future', 'm'),
  'दौड़ेगी': ('future', 'f'),
  'दौड़ता है': ('habitual', 'm'),
  'दौड़ती है': ('habitual', 'f'), //
  'पहुँचा': ('past', 'm'),
  'पहुँची': ('past', 'f'),
  'पहुँचेगा': ('future', 'm'),
  'पहुँचेगी': ('future', 'f'),
  'पहुँचता है': ('habitual', 'm'),
  'पहुँचती है': ('habitual', 'f'), //
};

/// Time markers → the tenses they allow (कल is avoided: it means both yesterday and tomorrow).
const Map<String, Set<String>> kHiTenseMarkers = {
  'पिछले': {'past'}, 'पिछली': {'past'}, 'बीते': {'past'}, 'पहले': {'past'}, 'सन्': {'past'}, //
  'अगले': {'future'}, 'अगली': {'future'}, 'आने वाले': {'future'}, //
  'आजकल': {'habitual'},
};

/// Standard spellings (certain) and their common misspellings (certainly wrong).
const kHiSpellCorrect = {
  'उज्ज्वल', 'आशीर्वाद', 'अनुग्रह', 'कवयित्री', 'अत्यधिक', 'ऐतिहासिक', 'व्यावहारिक', 'सांसारिक', 'अधीन', 'प्रामाणिक', 'अंतर्धान', 'श्रीमती', //
  'कृपया', 'इकट्ठा', 'परीक्षा', 'आविष्कार', 'क्योंकि', 'निरपराध', 'अनधिकार', 'प्रदर्शनी', 'ज्योत्स्ना', 'चिह्न', 'पूज्य', //
};
const kHiSpellWrong = {
  'उज्वल', 'उज्जवल', 'आर्शीवाद', 'आशिर्वाद', 'अनुगृह', 'अनूग्रह', 'कवियत्री', 'कवित्री', 'अत्याधिक', 'एतिहासिक', 'ऐतहासिक', 'व्यवहारिक', //
  'संसारिक', 'आधीन', 'प्रमाणिक', 'अंतर्ध्यान', 'श्रीमति', 'कृप्या', 'क्रपया', 'इकठ्ठा', 'इकट्टा', 'परिक्षा', 'परीछा', 'अविष्कार', 'क्योकि', //
  'कयोंकि', 'निरपराधी', 'अनाधिकार', 'प्रदर्शिनी', 'ज्योत्सना', 'चिन्ह', 'पूज्यनीय', 'अत्यधीक', 'व्यावहारीक', 'सांसारीक', 'अधिन', 'प्रामाणीक', //
  'अंतरधान', 'श्रिमती', 'आविस्कार', 'निर्पराध', 'अनधीकार', 'प्रर्दशनी', 'जोत्स्ना', 'चिहन', 'पुज्य',
};

/// Words that already agree with a subject and so reveal its number.
const Map<String, String> kHiNumberCues = {
  'अच्छा': 'sg',
  'चला': 'sg',
  'पूरा': 'sg',
  'छोटी': 'sg',
  'आया': 'sg',
  'आए': 'pl',
  'सारे': 'pl',
  'सारी': 'pl',
  'मेरे': 'pl',
};

/// Words before a Hindi gap that make the noun plural.
const kHiPluralCues = {
  'दो',
  'तीन',
  'चार',
  'पाँच',
  'बीस',
  'सभी',
  'सब',
  'कई',
  'बहुत-सी',
  'बहुत-से',
  'दोनों',
  'इन',
  'उन',
  'सारी',
  'सारे',
  'हज़ारों',
  'रंग-बिरंगे',
  'सुंदर',
  'ताज़ी',
};

// =====================================================================================
// Option building + the checker
// =====================================================================================

List<String> _tokens(String s) => s.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
String _clean(String t) => t.replaceAll(RegExp(r"[.,!?;:—।]"), '').toLowerCase();

/// Word right after the gap (lower-case, punctuation stripped); '' at the end.
String nextWord(String text) {
  final after = _tokens(text.substring(text.indexOf('_') + 1));
  return after.isEmpty ? '' : _clean(after.first);
}

/// Words before the gap (punctuation stripped, lower-case), nearest first.
List<String> prevWords(String text) => [for (final t in _tokens(text.substring(0, text.indexOf('_'))).reversed) _clean(t)];

bool _gapAtStart(String text) => text.trimLeft().startsWith('_');

String _cap(String w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1);

/// The options for a spec: answer first, then the wrong ones.
List<String> buildOptions(RainSpec s) {
  final start = _gapAtStart(s.text);
  List<String> fix(List<String> l) => [for (final w in l) start ? _cap(w) : w];
  final List<String> all;
  switch (s.kind) {
    case RainKind.verb:
      all = kVerbs[s.key]!.distinct;
    case RainKind.agree:
      all = kAgreeForms[s.key]!;
    case RainKind.pron:
      final forms = kPronouns[s.key]!;
      final ok = kPronAccept[s.frame]!;
      all = [
        for (final e in forms.entries)
          if (_eq(e.key, s.answer) || e.value.intersection(ok).isEmpty) e.key,
      ];
    case RainKind.art:
      all = ['a', 'an', 'the'];
    case RainKind.quest:
      all = [for (final a in kQuestAux) start ? a : a.toLowerCase()];
    case RainKind.hiGen:
      all = [
        s.answer,
        ...s.distractors.isEmpty ? const ['का', 'की', 'के', 'ने', 'को'] : s.distractors,
      ];
    case RainKind.hiAgree:
      all = kHiParadigms[s.key]!.keys.toList();
    case RainKind.hiNum:
      all = kHiNouns[s.key]!.distinct;
    case RainKind.degree:
      final a = kAdjectives[s.key]!;
      all = [a.$1, a.$2, a.$3, a.$4];
    case RainKind.narr:
      all = kNarrFamily[s.key]!;
    case RainKind.prep:
    case RainKind.wh:
    case RainKind.hiPost:
    case RainKind.pick:
    case RainKind.hiTense:
    case RainKind.hiSpell:
      all = [s.answer, ...s.distractors];
  }
  final fixed = fix(all);
  final ans = fixed.firstWhere((w) => _eq(w, s.answer), orElse: () => s.answer);
  return [
    ans,
    ...{
      for (final w in fixed)
        if (!_eq(w, s.answer)) w,
    },
  ];
}

bool _eq(String a, String b) => a.toLowerCase() == b.toLowerCase();

/// The grammar checker. [problems] lists authoring errors (frame cues missing, words not in
/// the lexicon…); [acceptable] says whether an option fits the gap.
class RainCheck {
  RainCheck._();

  static bool acceptable(RainSpec s, String option) {
    final o = option.trim();
    final lo = o.toLowerCase();
    switch (s.kind) {
      case RainKind.verb:
        final v = kVerbs[s.key]!;
        return v.roles(lo).intersection(_verbAccept(s, v)).isNotEmpty;
      case RainKind.agree:
        final person = kSubjectPerson[s.target];
        return person != null && kAgree[s.key]![s.frame]![person] == lo;
      case RainKind.pron:
        final roles = kPronouns[s.key]!.entries.where((e) => _eq(e.key, o)).map((e) => e.value).firstOrNull ?? const <String>{};
        return roles.intersection(kPronAccept[s.frame]!).isNotEmpty;
      case RainKind.art:
        final nw = nextWord(s.text);
        final theKind = kSuperlatives.contains(nw) || kTheUnique.contains(nw);
        if (lo == 'the') return theKind;
        if (theKind) return false;
        if (lo == 'an') return kVowelSound.contains(nw);
        if (lo == 'a') return kConsonantSound.contains(nw);
        return false;
      case RainKind.prep:
        return kPrepAllow[s.key]!.contains(lo);
      case RainKind.quest:
        return _eq(questAux(s.frame), o);
      case RainKind.wh:
        return kWhAllow[s.key]!.contains(o);
      case RainKind.hiGen:
        return _hiGenitiveOk(s.text, o) || (o == 'को' && kHiExperiencer.contains(_hiNext(s.text)));
      case RainKind.hiPost:
        return kHiRole[s.frame]!.contains(o) || (kHiVerbLicense[s.key] ?? const {}).contains(o) || _hiGenitiveOk(s.text, o);
      case RainKind.hiAgree:
        final feats = kHiParadigms[s.key]![o];
        return feats != null && _hiAgreeFeatures(s).any(feats.contains);
      case RainKind.hiNum:
        final n = kHiNouns[s.key]!;
        return n.roles(o).contains(('pl', _hiNextIsPostposition(s.text) ? 'obl' : 'dir'));
      case RainKind.degree:
        final a = kAdjectives[s.key]!;
        return switch (s.frame) {
          'comp' => lo == a.$2,
          'sup' => lo == a.$3,
          _ => lo == a.$1,
        };
      case RainKind.narr:
        return kBackshift[s.key] == lo;
      case RainKind.pick:
        return kPickAllow[s.key]!.contains(lo);
      case RainKind.hiTense:
        final f = kHiTenseForms[o];
        final n = kHiNouns[s.target];
        return f != null && n != null && f.$2 == n.g && hiTenseAllowed(s.text).contains(f.$1);
      case RainKind.hiSpell:
        return kHiSpellCorrect.contains(o);
    }
  }

  /// Tenses the time markers of a Hindi sentence allow.
  static Set<String> hiTenseAllowed(String text) {
    final out = <String>{};
    for (final e in kHiTenseMarkers.entries) {
      if (text.contains(e.key)) out.addAll(e.value);
    }
    return out;
  }

  static Set<Vf> _verbAccept(RainSpec s, Verb v) {
    switch (s.frame) {
      case 's':
        return {Vf.s};
      case 'pl':
      case 'base':
        return {Vf.base};
      case 'past':
        return {Vf.past};
      case 'v3':
        return {Vf.v3};
      case 'ing':
        final objectFollows = kObjectStarters.contains(nextWord(s.text));
        final passive = v.ditr || (v.tr && !objectFollows);
        return {Vf.ing, if (passive) Vf.v3};
    }
    return const {};
  }

  // ---------- Hindi helpers ----------

  static List<String> _hiAfter(String text) => _tokens(text.substring(text.indexOf('_') + 1)).map((t) => t.replaceAll(RegExp(r'[।?,!]'), '')).toList();

  static String _hiNext(String text) {
    final a = _hiAfter(text);
    return a.isEmpty ? '' : a.first;
  }

  static bool _hiNextIsPostposition(String text) {
    final a = _hiAfter(text);
    return a.isNotEmpty && kHiPostpositions.contains(a.first);
  }

  /// (lemma, noun) for a surface form, or null.
  static (String, HiNoun)? hiLookup(String w) {
    for (final e in kHiNouns.entries) {
      if (e.value.roles(w).isNotEmpty) return (e.key, e.value);
    }
    return null;
  }

  /// Number of the possessed noun after the gap: from its form, else from the final copula /
  /// verb ending (है/था/…ा → sg, हैं/थे/…े → pl).
  static Set<String> _hiNumbers(String text, HiNoun n, String w) {
    final a = _hiAfter(text);
    final obl = a.length > 1 && kHiPostpositions.contains(a[1]);
    final nums = {
      for (final r in n.roles(w))
        if (r.$2 == (obl ? 'obl' : 'dir')) r.$1,
    };
    if (nums.length < 2) return nums;
    final last = a.isEmpty ? '' : a.last;
    if (last == 'है' || last == 'था' || last == 'थी') return {'sg'};
    if (last == 'हैं' || last == 'थे' || last == 'थीं') return {'pl'};
    if (last.endsWith('ा') || last.endsWith('ी')) return {'sg'};
    if (last.endsWith('े') || last.endsWith('ए')) return {'pl'};
    return nums;
  }

  /// Is [o] the genitive (का/की/के) that agrees with the noun after the gap?
  static bool _hiGenitiveOk(String text, String o) {
    if (o != 'का' && o != 'की' && o != 'के') return false;
    final a = _hiAfter(text);
    if (a.isEmpty) return false;
    final w = a.first;
    if (w == 'पास') return o == 'के';
    if (kHiNonNouns.contains(w) || kHiPostpositions.contains(w)) return false;
    final hit = hiLookup(w);
    if (hit == null) return true; // unknown noun: assume a genitive could fit (forces authoring)
    final n = hit.$2;
    if (n.g == 'f') return o == 'की';
    final obl = a.length > 1 && kHiPostpositions.contains(a[1]);
    final nums = _hiNumbers(text, n, w);
    final want = {for (final num in nums) (num == 'pl' || obl || n.hon) ? 'के' : 'का'};
    return want.contains(o);
  }

  static Set<String> _hiAgreeFeatures(RainSpec s) {
    final n = kHiNouns[s.target]!;
    final after = _hiAfter(s.text);
    final cop = after.where((t) => t == 'है' || t == 'हैं').firstOrNull;
    // a subject is in the direct case
    var nums = {
      for (final r in n.roles(_hiTargetForm(s)))
        if (r.$2 == 'dir') r.$1,
    };
    if (n.hon) nums = {...nums, 'pl'};
    if (cop == 'है') nums = nums.intersection({'sg'});
    if (cop == 'हैं') nums = nums.intersection({'pl'});
    if (nums.length > 1) {
      // other words that already agree (चला, आए, पूरा, सारे…) fix the number
      final words = _tokens(s.text).map((t) => t.replaceAll(RegExp(r'[।?,!]'), ''));
      final cue = {for (final w in words) ?kHiNumberCues[w]};
      if (cue.length == 1) nums = nums.intersection(cue);
    }
    return {for (final x in nums) '${n.g}.$x'};
  }

  /// The surface form of the agreement target as written in the sentence.
  static String _hiTargetForm(RainSpec s) {
    final n = kHiNouns[s.target]!;
    final words = _tokens(s.text).map((t) => t.replaceAll(RegExp(r'[।?,!]'), '')).toSet();
    for (final f in [n.pd, n.sd, n.so, n.po]) {
      if (words.contains(f)) return f;
    }
    return n.sd;
  }

  /// Authoring problems (empty = the item is well-formed and its frame cues are present).
  static List<String> problems(RainSpec s) {
    final out = <String>[];
    void need(bool ok, String msg) {
      if (!ok) out.add(msg);
    }

    need('_'.allMatches(s.text).length == 1, 'exactly one gap');
    final prev = prevWords(s.text);
    final lower = s.text.toLowerCase();
    switch (s.kind) {
      case RainKind.verb:
        final v = kVerbs[s.key];
        need(v != null, 'verb ${s.key} not in lexicon');
        if (v == null) break;
        need(v.distinct.contains(s.answer), 'answer is a form of ${s.key}');
        final p = prev.where((w) => !kGapAdverbs.contains(w)).toList();
        // Questions invert: "Have you ever _", "Can you _" — the auxiliary opens the clause.
        final q = s.text.trimRight().endsWith('?');
        final opener = _tokens(s.text.substring(0, s.text.indexOf('_'))).take(3).map(_clean).toList();
        String inv(Set<String> aux) => q ? opener.firstWhere(aux.contains, orElse: () => '') : '';
        final p0 = p.isEmpty ? '' : p.first;
        switch (s.frame) {
          case 's':
          case 'pl':
            need(kPresentOnly.any(lower.contains), 'present-only marker');
            need((s.frame == 's' ? k3sHeads : kNon3Heads).contains(p0), 'subject "$p0" fits ${s.frame}');
          case 'past':
            need(kPastMarker.hasMatch(s.text), 'past marker');
            need(!kAux.contains(p0), 'no auxiliary before a past form');
          case 'v3':
            need(
              {'has', 'have', 'had'}.contains(p0) || inv({'has', 'have', 'had'}).isNotEmpty || (kBeForms.contains(p0) && lower.contains(' by ')),
              'has/have/had (or passive be … by) before the gap',
            );
          case 'ing':
            need(kBeForms.contains(p0) || inv(kBeForms).isNotEmpty, 'be-form before -ing');
            need(!v.ditr, 'no two-object verb in be + -ing (passive "was given a book")');
          case 'base':
            final p1 = p.length > 1 ? p[1] : '';
            need(
              kModalsEtc.contains(p0) || inv(kModalsEtc).isNotEmpty || (p0 == 'to' && kToVerbs.contains(p1)) || (p1 == 'let'),
              'modal / did / to / let before the gap',
            );
          default:
            out.add('unknown frame ${s.frame}');
        }
      case RainKind.agree:
        need(kSubjectPerson.containsKey(s.target), 'subject "${s.target}" in the person table');
        need(s.text.contains(s.target), 'sentence contains the subject');
        need(s.frame == 'pres' ? kPresentOnly.any(lower.contains) : kPastMarker.hasMatch(s.text), 'tense marker for ${s.frame}');
      case RainKind.pron:
        need(kPronouns.containsKey(s.key), 'person');
        need(buildOptions(s).length >= 3, 'at least 2 wrong pronoun forms');
        if (s.frame == 'refl') need({'I', 'we', 'you'}.contains(s.key), 'reflexive items only for I/we/you (a 3rd-person object could be someone else)');
        if (s.frame == 'pron') need(RegExp(r'_[.?!]').hasMatch(s.text) || RegExp(r'_ or ').hasMatch(s.text), 'possessive pronoun closes the phrase');
        if (s.frame == 'det') need(nextWord(s.text).isNotEmpty, 'a noun follows the determiner');
      case RainKind.art:
        final nw = nextWord(s.text);
        final theKind = kSuperlatives.contains(nw) || kTheUnique.contains(nw);
        need(theKind || kVowelSound.contains(nw) || kConsonantSound.contains(nw), 'word after the gap "$nw" is in a sound list');
        if (!theKind) need(prev.isNotEmpty && kAanTriggers.contains(prev.first), 'a/an item has a trigger (such/What/once/twice) so "the" is impossible');
      case RainKind.prep:
        need(kPrepAllow.containsKey(s.key), 'allow-list ${s.key}');
        if (kTimeHeads.containsKey(s.key)) {
          need(kTimeHeads[s.key]!.hasMatch(s.text.substring(s.text.indexOf('_'))), 'time phrase fits ${s.key}');
        } else {
          need(kPrepHeads[s.key]!.any((h) => s.text.substring(0, s.text.indexOf('_')).trimRight().endsWith(h)), 'head "${s.key}" right before the gap');
        }
      case RainKind.quest:
        final tense = s.frame.split('.').last;
        need(tense == 'past' ? kPastMarker.hasMatch(s.text) : kNowMarkers.any(s.text.contains), 'tense marker for $tense');
      case RainKind.wh:
        need(s.text.contains(' — '), 'a reply after "—" fixes the question word');
        need(kWhAllow.containsKey(s.key), 'type');
      case RainKind.hiGen:
        final w = _hiNext(s.text);
        need(w == 'पास' || hiLookup(w) != null, 'noun after the gap "$w" in the lexicon');
      case RainKind.hiPost:
        need(kHiRole.containsKey(s.frame), 'role');
        need(kHiVerbLicense.containsKey(s.key), 'verb ${s.key} in the licence table');
        final w = _hiNext(s.text);
        need(w.isEmpty || kHiNonNouns.contains(w) || kHiPostpositions.contains(w) || hiLookup(w) != null, 'word after the gap "$w" classified');
      case RainKind.hiAgree:
        need(kHiParadigms.containsKey(s.key), 'paradigm');
        need(kHiNouns.containsKey(s.target), 'target noun ${s.target}');
        if (kHiNouns.containsKey(s.target)) {
          need(s.text.contains(_hiTargetForm(s)), 'sentence contains the target noun');
          if (kHiNouns[s.target]!.hon && (s.key == 'था' || s.key == 'गया')) out.add('honorific target with था/गया is ambiguous');
        }
      case RainKind.hiNum:
        need(kHiNouns.containsKey(s.key), 'lemma');
        final before = _tokens(s.text.substring(0, s.text.indexOf('_')));
        need(before.any(kHiPluralCues.contains), 'a plural cue before the gap');
      case RainKind.degree:
        need(kAdjectives.containsKey(s.key), 'adjective ${s.key}');
        final nw = nextWord(s.text);
        final pw = prev.isEmpty ? '' : prev.first;
        switch (s.frame) {
          case 'comp':
            need(nw == 'than', 'a comparative is followed by "than"');
          case 'sup':
            need(pw == 'the' && kSupCue.hasMatch(s.text), 'a superlative has "the" and an all-group (in the …, of all …)');
          case 'pos':
            need(pw == 'as' && nw == 'as', 'positive inside "as … as"');
          default:
            out.add('frame');
        }
      case RainKind.narr:
        need(kBackshift.containsKey(s.key), 'auxiliary ${s.key}');
        final q = RegExp(r'"([^"]+)"').firstMatch(s.text)?.group(1) ?? '';
        need(_tokens(q).map(_clean).contains(s.key), 'the direct speech contains "${s.key}"');
        need(s.text.contains(' said that ') && s.text.contains('→'), 'reported with "said that" after →');
      case RainKind.pick:
        need(kPickAllow.containsKey(s.key), 'allow-list ${s.key}');
        need(kPickCue.containsKey(s.key) && s.text.contains(kPickCue[s.key]!), 'cue for ${s.key} in the sentence');
      case RainKind.hiTense:
        need(kHiNouns.containsKey(s.target), 'subject ${s.target}');
        need(hiTenseAllowed(s.text).length == 1, 'exactly one unambiguous time marker (never कल)');
        need(!_tokens(s.text).contains('कल'), 'कल means both yesterday and tomorrow');
        for (final o in [s.answer, ...s.distractors]) {
          need(kHiTenseForms.containsKey(o), 'form "$o" in the tense table');
        }
      case RainKind.hiSpell:
        need(kHiSpellCorrect.contains(s.answer), 'answer is a certain standard spelling');
        for (final d in s.distractors) {
          need(kHiSpellWrong.contains(d) && !kHiSpellCorrect.contains(d), '"$d" is a known misspelling');
        }
    }
    return out;
  }
}

/// Deterministic sample of [n] wrong options for one round (answer + n distractors).
List<String> rainRound(RainItem item, int words, Random rnd) {
  final wrong = [...item.distractors]..shuffle(rnd);
  return [item.answer, ...wrong.take(max(1, words - 1))]..shuffle(rnd);
}
