// शब्द-बारिश course: levels (each topic alone, then मिश्रित/mixed), learn cards (rule book),
// one-line rules for wrong answers, and conversion of items to DrillItems for the rain engine.
import 'dart:math';

import '../drill/drill.dart';
import '../sentences/sentence_logic.dart';
import 'rain_en.dart';
import 'rain_hi.dart';
import 'rain_model.dart';

/// Content still pending review by ALFA teachers (like the vocab lists).
const bool kWordRainReviewed = false;

/// A learn card (rule-book page). Examples use role markup: `[s:She]` subject (blue),
/// `[v:goes]` verb (green), `[h:is]` helping verb (orange), `[k:an]` the key word (lime).
///
/// [content] = the game's own language (v0.3.2, director): an English grammar game shows its titles and rules in
/// ENGLISH whatever the app language; Hindi only as the one-line help [note] under the rule (Hindi app). A Hindi
/// grammar game stays fully Hindi. null = follow the app language (maths).
class RainLesson {
  const RainLesson({required this.titleHi, required this.titleEn, required this.ruleHi, required this.ruleEn, required this.examples, this.content});
  final String titleHi, titleEn;
  final String ruleHi, ruleEn;
  final List<String> examples;
  final String? content;
  String title(String lang) => (content ?? lang) == 'en' ? titleEn : titleHi;
  String rule(String lang) => (content ?? lang) == 'en' ? ruleEn : ruleHi;

  /// Hindi help line under the English rule (English game, Hindi app) — else null
  String? note(String lang) => content == 'en' && lang == 'hi' ? ruleHi : null;

  RainLesson withContent(String lang) => RainLesson(titleHi: titleHi, titleEn: titleEn, ruleHi: ruleHi, ruleEn: ruleEn, examples: examples, content: lang);
}

/// One level on the map.
class RainLevel {
  const RainLevel({
    required this.id,
    required this.lang,
    required this.topics,
    required this.lesson,
    this.mixed = false,
    this.irregular = false,
    this.builder = const [],
  });
  final String id;

  /// Content language (`en` / `hi`).
  final String lang;
  final List<String> topics;
  final RainLesson lesson;
  final bool mixed;
  final bool irregular;

  /// वाक्य बनाओ topic ids for a type-b (falling sentence-builder) level.
  final List<String> builder;
  bool get isBuilder => builder.isNotEmpty;
}

/// Parsed markup span: (text, role) — role is '' for plain text, else s/v/h/k.
List<(String, String)> lessonSpans(String markup) {
  final out = <(String, String)>[];
  final re = RegExp(r'\[([svhk]):([^\]]+)\]');
  var i = 0;
  for (final m in re.allMatches(markup)) {
    if (m.start > i) out.add((markup.substring(i, m.start), ''));
    out.add((m.group(2)!, m.group(1)!));
    i = m.end;
  }
  if (i < markup.length) out.add((markup.substring(i), ''));
  return out;
}

const _lPres = RainLesson(
  titleHi: 'Present Simple (सामान्य वर्तमान)',
  titleEn: 'Present Simple',
  ruleHi: 'He / She / It / एक नाम → verb + s/es (goes, watches)। I / We / You / They → verb का मूल रूप (go)।',
  ruleEn: 'He / She / It / one name → verb + s/es (goes, watches). I / We / You / They → the base verb (go).',
  examples: ['Nowadays [s:my sister] [v:goes] to school by bus.', 'These days [s:we] [v:play] cricket.'],
);
const _lProg = RainLesson(
  titleHi: 'Present Continuous (चल रहा काम)',
  titleEn: 'Present Continuous',
  ruleHi: 'अभी हो रहा काम: am / is / are + verb-ing। Look! / now / right now इशारा देते हैं।',
  ruleEn: 'Happening now: am / is / are + verb-ing. Look! / now / right now are the clues.',
  examples: ['Look! [s:Riya] [h:is] [v:flying] a kite.', '[s:I] [h:am] [v:going] to school now.'],
);
const _lPast = RainLesson(
  titleHi: 'Past Simple (सामान्य भूतकाल)',
  titleEn: 'Past Simple',
  ruleHi: 'yesterday / last / ago / 1917 जैसे बीते समय में → V2 (went, saw, made)। कोई helping verb नहीं।',
  ruleEn: 'yesterday / last / ago / in 1917 → V2 (went, saw, made). No helping verb.',
  examples: ['Yesterday [s:I] [v:went] to the market.', '[s:Gandhiji] [v:came] to Champaran in 1917.'],
);
const _lPerf = RainLesson(
  titleHi: 'Present Perfect (पूरा हुआ काम)',
  titleEn: 'Present Perfect',
  ruleHi: 'has / have / had + V3 (done, gone, eaten)। Passive में was/is + V3 + by।',
  ruleEn: 'has / have / had + V3 (done, gone, eaten). Passive: was/is + V3 + by.',
  examples: ['[s:I] [h:have] [v:done] my homework.', 'The bridge [h:was] [v:built] by the British.'],
);
const _lMixT = RainLesson(
  titleHi: 'मिश्रित: चारों काल',
  titleEn: 'Mixed: Four Tenses',
  ruleHi: 'इशारा देखो: nowadays → V1/V1+s · now/Look! → am/is/are + ing · yesterday → V2 · has/have → V3।',
  ruleEn: 'Read the clue: nowadays → V1/V1+s · now/Look! → am/is/are + ing · yesterday → V2 · has/have → V3.',
  examples: ['These days [s:he] [v:walks] to the field.', 'Yesterday [s:he] [v:walked] to the field.'],
);
const _lIrr = RainLesson(
  titleHi: 'अनियमित क्रियाएँ (V2, V3)',
  titleEn: 'Irregular Verbs (V2, V3)',
  ruleHi: 'ये क्रियाएँ -ed नहीं लेतीं: go → went → gone, eat → ate → eaten। तेज़ी से पहचानो!',
  ruleEn: 'These verbs do not take -ed: go → went → gone, eat → ate → eaten. Recognise them fast!',
  examples: ['go → [v:went] → [v:gone]', 'write → [v:wrote] → [v:written]'],
);
const _lSva = RainLesson(
  titleHi: 'Subject–Verb Agreement (कर्ता-क्रिया मेल)',
  titleEn: 'Subject–Verb Agreement',
  ruleHi: 'एकवचन subject → is / has / was; बहुवचन → are / have / were। One of…, Each of…, The news, Mathematics = एकवचन। The police, scissors = बहुवचन।',
  ruleEn: 'Singular subject → is / has / was; plural → are / have / were. One of…, Each of…, The news, Mathematics = singular. The police, scissors = plural.',
  examples: ['[s:One of my friends] [h:is] a doctor.', '[s:The police] [h:are] looking for the thief.'],
);
const _lArt = RainLesson(
  titleHi: 'Articles (आर्टिकल: a / an / the)',
  titleEn: 'Articles (a / an / the)',
  ruleHi: 'आवाज़ देखो, अक्षर नहीं: स्वर-ध्वनि → an (an hour, an MLA); व्यंजन-ध्वनि → a (a university, a one-sided match)। Superlative और नदी/पर्वतमाला/महासागर → the।',
  ruleEn: 'Listen to the sound, not the letter: vowel sound → an (an hour, an MLA); consonant sound → a (a university, a one-sided match). Superlatives and rivers/ranges/oceans → the.',
  examples: ['Such [k:an] honest girl!', 'Everest is [k:the] highest peak.'],
);
const _lPtime = RainLesson(
  titleHi: 'समय के Prepositions',
  titleEn: 'Prepositions of Time',
  ruleHi: 'घड़ी का समय → at (at 6 o\'clock, at night) · दिन/तारीख़ → on (on Monday) · महीना/साल/ऋतु → in (in July)। since = कब से (since 2015), for = कितनी देर (for two hours)।',
  ruleEn: "Clock time → at (at 6 o'clock, at night) · day/date → on (on Monday) · month/year/season → in (in July). since = from a point (since 2015), for = a length of time (for two hours).",
  examples: ['The train leaves [k:at] 6.', 'I have lived here [k:since] 2015.'],
);
const _lPfix = RainLesson(
  titleHi: 'तय Prepositions',
  titleEn: 'Fixed Prepositions',
  ruleHi: 'कुछ शब्द अपना preposition साथ लाते हैं: afraid of, good at, interested in, depend on, listen to, similar to, angry with, suffer from।',
  ruleEn: 'Some words bring their own preposition: afraid of, good at, interested in, depend on, listen to, similar to, angry with, suffer from.',
  examples: ['She is good [k:at] maths.', 'Success depends [k:on] hard work.'],
);
const _lMixP = RainLesson(
  titleHi: 'मिश्रित: Prepositions',
  titleEn: 'Mixed: Prepositions',
  ruleHi: 'पहले देखो: समय है (at/on/in, since/for) या कोई तय जोड़ी (afraid of, good at)?',
  ruleEn: 'First ask: is it time (at/on/in, since/for) or a fixed pair (afraid of, good at)?',
  examples: ['We arrived [k:in] Patna [k:at] night.', 'I am tired [k:of] waiting.'],
);
const _lPron = RainLesson(
  titleHi: 'Pronouns (सर्वनाम)',
  titleEn: 'Pronouns',
  ruleHi: 'कर्ता → I/he/she/we/they · क्रिया/preposition के बाद → me/him/her/us/them · संज्ञा से पहले → my/his/its · अकेला → mine/yours/ours · ख़ुद → myself। its = उसका, it\'s = it is।',
  ruleEn: "Subject → I/he/she/we/they · after a verb/preposition → me/him/her/us/them · before a noun → my/his/its · alone → mine/yours/ours · self → myself. its = possessive, it's = it is.",
  examples: ['[s:My brother and I] play cricket.', 'The dog wagged [k:its] tail.'],
);
const _lModal = RainLesson(
  titleHi: 'Modals + V1 (सहायक क्रिया: can, must…)',
  titleEn: 'Modals + V1',
  ruleHi: 'can / could / may / must / should / will / to / let के बाद हमेशा V1 (मूल रूप): can swim, must wear, want to become।',
  ruleEn: 'After can / could / may / must / should / will / to / let always use V1 (the base form): can swim, must wear, want to become.',
  examples: ['[s:She] [h:can] [v:run] very fast.', '[s:You] [h:must] [v:wear] a helmet.'],
);
const _lQues = RainLesson(
  titleHi: 'प्रश्न बनाना',
  titleEn: 'Question Forms',
  ruleHi: 'Do/Does/Did + V1 (Does she live…?) · Am/Is/Are/Was/Were + -ing या पूरक। Wh-शब्द जवाब से चुनो: जगह → Where, समय → When, कारण → Why, तरीका → How।',
  ruleEn: 'Do/Does/Did + V1 (Does she live…?) · Am/Is/Are/Was/Were + -ing or a complement. Pick the wh-word from the reply: place → Where, time → When, reason → Why, means → How.',
  examples: ['[h:Does] [s:she] [v:live] in Patna?', '[k:Where] do you live? — In Kishanganj.'],
);
const _lMixAll = RainLesson(
  titleHi: 'मिश्रित: पूरा व्याकरण',
  titleEn: 'Mixed: All Grammar',
  ruleHi: 'सब कुछ एक साथ! हर बार पहले इशारा पढ़ो, फिर नियम लगाओ।',
  ruleEn: 'Everything together! Read the clue first, then apply the rule.',
  examples: ['Look! [s:The boys] [h:are] [v:climbing] [k:the] tree.', '[s:She] [h:has] [v:gone] [k:to] Delhi.'],
);

const _lGen = RainLesson(
  titleHi: 'का / की / के',
  titleEn: 'का / की / के (possessive)',
  ruleHi: 'बाद वाली संज्ञा देखो: स्त्रीलिंग → की (सीता की किताब) · पुल्लिंग एकवचन → का (राम का घर) · पुल्लिंग बहुवचन, आदर, या परसर्ग से पहले → के (मोहन के जूते, पेड़ के नीचे)।',
  ruleEn: 'Look at the noun AFTER it: feminine → की · masculine singular → का · masculine plural, respect, or before a postposition → के.',
  examples: ['यह [s:राम] [k:का] घर है।', 'यह [s:सीता] [k:की] किताब है।'],
);
const _lLing = RainLesson(
  titleHi: 'लिंग: क्रिया और विशेषण का मेल',
  titleEn: 'Gender agreement',
  ruleHi: 'क्रिया/विशेषण कर्ता के लिंग-वचन से मिलते हैं: लड़का जा रहा है · लड़की जा रही है · लड़के जा रहे हैं। था/थी/थे/थीं, गया/गई/गए/गईं भी ऐसे ही।',
  ruleEn: 'Verbs and adjectives agree with the subject: लड़का … रहा · लड़की … रही · लड़के … रहे. Same for था/थी/थे/थीं and गया/गई/गए/गईं.',
  examples: ['[s:मेरी बहन] गाना गा [v:रही] है।', '[s:बच्चे] खेल [v:रहे] हैं।'],
);
const _lVachan = RainLesson(
  titleHi: 'वचन: बहुवचन रूप',
  titleEn: 'Number: plural forms',
  ruleHi: 'दो/तीन/कई/सभी के बाद बहुवचन: किताब → किताबें, लड़की → लड़कियाँ, लड़का → लड़के। परसर्ग (को/से/में/ने) से पहले -ओं रूप: लड़कों को, किताबों में।',
  ruleEn: 'After two/three/many/all use the plural: किताबें, लड़कियाँ, लड़के. Before को/से/में/ने use the -ओं form: लड़कों को, किताबों में.',
  examples: ['मेज़ पर तीन [k:किताबें] रखी हैं।', 'सभी [k:लड़कों] को इनाम मिला।'],
);
const _lKarak = RainLesson(
  titleHi: 'कारक-चिह्न: ने / को / से / में / पर',
  titleEn: 'Case markers: ने / को / से / में / पर',
  ruleHi: 'ने: सकर्मक क्रिया के भूतकाल में कर्ता के साथ (राम ने खाना खाया) · को: पाने वाला/जिसे लगे (बच्चे को दूध, राम को भूख) · से: तुलना, अलग होना, साधन · में: अंदर · पर: ऊपर।',
  ruleEn: 'ने: subject of a transitive verb in the past · को: receiver / experiencer · से: comparison, from, with (instrument) · में: inside · पर: on.',
  examples: ['[s:राम] [k:ने] खाना खाया।', 'गंगा हिमालय [k:से] निकलती है।'],
);
const _lMixHi = RainLesson(
  titleHi: 'मिश्रित: हिंदी व्याकरण',
  titleEn: 'Mixed: Hindi grammar',
  ruleHi: 'का/की/के, लिंग, वचन, कारक, काल और वर्तनी — सब एक साथ। पहले बाद वाला शब्द, कर्ता और समय-सूचक शब्द देखो।',
  ruleEn: 'का/की/के, gender, number, case markers, tense and spelling together. Check the next word, the subject and the time word first.',
  examples: ['[s:लड़कियों] [k:ने] रंगोली बनाई।', 'यह [k:मेरी] घड़ी है।'],
);

const _lComp = RainLesson(
  titleHi: 'Comparatives (तुलना: -er / -est)',
  titleEn: 'Comparatives and Superlatives',
  ruleHi: 'दो की तुलना + than → -er / more (taller than)। सबसे ज़्यादा → the + -est / most (the tallest in the class)। as … as के बीच मूल रूप। more taller जैसा दोहरा रूप ग़लत।',
  ruleEn: 'Two things + than → -er / more (taller than). The most of all → the + -est / most (the tallest in the class). Inside as … as → the plain form. Double forms like "more taller" are wrong.',
  examples: ['Ravi is [k:taller] than his brother.', 'Everest is the [k:highest] peak in the world.'],
);
const _lVoice = RainLesson(
  titleHi: 'Voice (वाच्य: Active → Passive)',
  titleEn: 'Voice (Active → Passive)',
  ruleHi:
      'Passive: कर्म आगे + be (is/was/has been/will be) + V3 + by। Ravi wrote the letter → The letter was written by Ravi। be-रूप नए कर्ता और काल से मेल खाए।',
  ruleEn: 'Passive: object first + be (is/was/has been/will be) + V3 + by. Ravi wrote the letter → The letter was written by Ravi. The be-form agrees with the new subject and the tense.',
  examples: ['[s:The letter] [h:was] [v:written] by Ravi.', '[s:English] [h:is] [v:spoken] by millions.'],
);
const _lNarr = RainLesson(
  titleHi: 'Narration (कथन: Direct → Indirect)',
  titleEn: 'Narration (Direct → Indirect)',
  ruleHi: 'said (भूतकाल) हो तो काल एक कदम पीछे: am/is → was, are → were, will → would, can → could, may → might, has/have → had। I → he/she। told + व्यक्ति (told me), said + बिना व्यक्ति।',
  ruleEn: 'With "said" the tense moves one step back: am/is → was, are → were, will → would, can → could, may → might, has/have → had. I → he/she. told + a person (told me); said without one.',
  examples: ['He said that [s:he] [h:was] busy.', 'She [v:told] me that she [h:would] come.'],
);
const _lOws = RainLesson(
  titleHi: 'One-word Substitution (अनेक शब्दों के लिए एक शब्द)',
  titleEn: 'One-word Substitution',
  ruleHi: 'परिभाषा का एक शब्द। उपसर्ग पहचानो: in-/il- = नहीं (invisible, illegible), omni- = सब (omniscient), -ology = अध्ययन (botany, entomology)।',
  ruleEn: 'One word for a definition. Spot the parts: in-/il- = not (invisible, illegible), omni- = all (omniscient), -ology = the study of (entomology).',
  examples: ['Writing that cannot be read is [k:illegible].', 'The study of insects is [k:entomology].'],
);
const _lBuild1 = RainLesson(
  titleHi: 'वाक्य-क्रम: वर्तमान और भूत',
  titleEn: 'Word Order: Present and Past',
  ruleHi: 'अंग्रेज़ी क्रम: कर्ता + क्रिया + कर्म + जगह + समय। शब्द क्रम से छुएँ; अंत का समय/जगह वाला हिस्सा (yesterday, every day) आगे भी आ सकता है।',
  ruleEn:
      'English order: subject + verb + object + place + time. Tap the words in order; a final time/place phrase (yesterday, every day) may also come first.',
  examples: ['[s:I] [v:went] to the market [k:yesterday].', '[k:Yesterday] [s:I] [v:went] to the market.'],
);
const _lBuild2 = RainLesson(
  titleHi: 'वाक्य-क्रम: भविष्य, प्रश्न, नकारात्मक',
  titleEn: 'Word Order: Future, Questions, Negatives',
  ruleHi: 'प्रश्न: सहायक क्रिया पहले (Are you…? Do you…?)। नकारात्मक: सहायक क्रिया + not (do not, is not)। भविष्य: will + V1।',
  ruleEn: 'Questions: the helping verb first (Are you…? Do you…?). Negatives: helping verb + not. Future: will + V1.',
  examples: ['[h:Do] [s:you] [v:like] mangoes?', '[s:She] [h:does] not [v:eat] meat.'],
);
const _lBuild3 = RainLesson(
  titleHi: 'वाक्य-क्रम: Article और Preposition',
  titleEn: 'Word Order: Articles and Prepositions',
  ruleHi: 'article (a/an/the) हमेशा अपनी संज्ञा से ठीक पहले; preposition + संज्ञा एक साथ (on the table)।',
  ruleEn: 'An article (a/an/the) sits right before its noun; a preposition stays with its noun (on the table).',
  examples: ['[s:The cat] is [k:on] [k:the] table.', '[s:I] have [k:an] apple.'],
);
const _lBuild4 = RainLesson(
  titleHi: 'वाक्य-क्रम: Modal और Passive',
  titleEn: 'Word Order: Modals and Passive',
  ruleHi: 'modal + V1 (can swim, should study)। Passive: कर्म + be + V3 (The work is done)।',
  ruleEn: 'modal + V1 (can swim, should study). Passive: object + be + V3 (The work is done).',
  examples: ['[s:You] [h:should] [v:study] daily.', '[s:The room] [h:is] [v:cleaned] daily.'],
);
const _lKaal = RainLesson(
  titleHi: 'काल (भूत, वर्तमान, भविष्य)',
  titleEn: 'Tense (काल)',
  ruleHi: 'समय-सूचक शब्द देखो: पिछले / बीते / पहले → भूतकाल (गया), आजकल → वर्तमान (जाता है), अगले / आने वाले → भविष्यत् (जाएगा)। क्रिया कर्ता के लिंग से भी मिले (गया / गई)।',
  ruleEn: 'Look at the time word: पिछले / बीते / पहले → past (गया), आजकल → present (जाता है), अगले / आने वाले → future (जाएगा). The verb also agrees with the subject (गया / गई).',
  examples: ['पिछले साल [s:राम] दिल्ली [v:गया]।', 'अगले साल [s:सीता] पटना [v:जाएगी]।'],
);
const _lVartani = RainLesson(
  titleHi: 'शुद्ध वर्तनी',
  titleEn: 'Correct spelling (वर्तनी)',
  ruleHi: 'परीक्षा में बार-बार आने वाली वर्तनियाँ: उज्ज्वल (ज्ज्), आशीर्वाद (र्वा), अत्यधिक (त्य), ऐतिहासिक (ऐ), व्यावहारिक (व्या), कवयित्री, चिह्न।',
  ruleEn: 'Spellings exams love: उज्ज्वल (ज्ज्), आशीर्वाद (र्वा), अत्यधिक (त्य), ऐतिहासिक (ऐ), व्यावहारिक (व्या), कवयित्री, चिह्न.',
  examples: ['बच्चों का भविष्य [k:उज्ज्वल] है।', 'दादी ने [k:आशीर्वाद] दिया।'],
);

/// The level maps. English: each topic alone, then mixed; Hindi likewise.
const List<RainLevel> kRainLevelsEn = [
  RainLevel(id: 'en.pres', lang: 'en', topics: ['pres'], lesson: _lPres),
  RainLevel(id: 'en.prog', lang: 'en', topics: ['prog'], lesson: _lProg),
  RainLevel(id: 'en.past', lang: 'en', topics: ['past'], lesson: _lPast),
  RainLevel(id: 'en.b1', lang: 'en', topics: [], lesson: _lBuild1, builder: ['sp', 'pc', 'ps']),
  RainLevel(id: 'en.perf', lang: 'en', topics: ['perf'], lesson: _lPerf),
  RainLevel(id: 'en.mixt', lang: 'en', topics: ['pres', 'prog', 'past', 'perf'], lesson: _lMixT, mixed: true),
  RainLevel(id: 'en.irr', lang: 'en', topics: [], lesson: _lIrr, irregular: true),
  RainLevel(id: 'en.b2', lang: 'en', topics: [], lesson: _lBuild2, builder: ['fu', 'qu', 'ne']),
  RainLevel(id: 'en.sva', lang: 'en', topics: ['sva'], lesson: _lSva),
  RainLevel(id: 'en.art', lang: 'en', topics: ['art'], lesson: _lArt),
  RainLevel(id: 'en.ptime', lang: 'en', topics: ['ptime'], lesson: _lPtime),
  RainLevel(id: 'en.b3', lang: 'en', topics: [], lesson: _lBuild3, builder: ['ar', 'pr']),
  RainLevel(id: 'en.pfix', lang: 'en', topics: ['pfix'], lesson: _lPfix),
  RainLevel(id: 'en.mixp', lang: 'en', topics: ['ptime', 'pfix'], lesson: _lMixP, mixed: true),
  RainLevel(id: 'en.pron', lang: 'en', topics: ['pron'], lesson: _lPron),
  RainLevel(id: 'en.modal', lang: 'en', topics: ['modal'], lesson: _lModal),
  RainLevel(id: 'en.b4', lang: 'en', topics: [], lesson: _lBuild4, builder: ['mo', 'pa']),
  RainLevel(id: 'en.comp', lang: 'en', topics: ['comp'], lesson: _lComp),
  RainLevel(id: 'en.voice', lang: 'en', topics: ['voice'], lesson: _lVoice),
  RainLevel(id: 'en.narr', lang: 'en', topics: ['narr'], lesson: _lNarr),
  RainLevel(id: 'en.ows', lang: 'en', topics: ['ows'], lesson: _lOws),
  RainLevel(id: 'en.ques', lang: 'en', topics: ['ques'], lesson: _lQues),
  RainLevel(
    id: 'en.mix',
    lang: 'en',
    topics: ['pres', 'prog', 'past', 'perf', 'sva', 'art', 'ptime', 'pfix', 'pron', 'modal', 'comp', 'voice', 'narr', 'ows', 'ques'],
    lesson: _lMixAll,
    mixed: true,
  ),
];

const List<RainLevel> kRainLevelsHi = [
  RainLevel(id: 'hi.gen', lang: 'hi', topics: ['gen'], lesson: _lGen),
  RainLevel(id: 'hi.ling', lang: 'hi', topics: ['ling'], lesson: _lLing),
  RainLevel(id: 'hi.vachan', lang: 'hi', topics: ['vachan'], lesson: _lVachan),
  RainLevel(id: 'hi.karak', lang: 'hi', topics: ['karak'], lesson: _lKarak),
  RainLevel(id: 'hi.kaal', lang: 'hi', topics: ['kaal'], lesson: _lKaal),
  RainLevel(id: 'hi.vartani', lang: 'hi', topics: ['vartani'], lesson: _lVartani),
  RainLevel(id: 'hi.mix', lang: 'hi', topics: ['gen', 'ling', 'vachan', 'karak', 'kaal', 'vartani'], lesson: _lMixHi, mixed: true),
];

List<RainLevel> rainLevels(String contentLang) => contentLang == 'en' ? kRainLevelsEn : kRainLevelsHi;

/// All authored items of a language, with stable ids (`en.pres.03`).
List<RainItem> rainItems(String contentLang) {
  final src = contentLang == 'en' ? kRainEn : kRainHi;
  return [
    for (final e in src.entries)
      for (var i = 0; i < e.value.length; i++)
        RainItem(
          id: '$contentLang.${e.key}.${(i + 1).toString().padLeft(2, '0')}',
          lang: contentLang,
          topic: e.key,
          spec: e.value[i],
          options: buildOptions(e.value[i]),
        ),
  ];
}

/// Irregular verbs from the lexicon (V2 or V3 is not just -ed).
List<Verb> irregularVerbs() => [
  for (final v in kVerbs.values)
    if (!(v.past.endsWith('ed') && v.v3.endsWith('ed'))) v,
];

/// Fast irregular-verb trainer items: "go → V2 ?" (options = the verb's own forms).
List<DrillItem> irregularItems(Random rnd, {int words = 4}) {
  final out = <DrillItem>[];
  for (final v in irregularVerbs()) {
    for (final (k, label, ans) in [('v2', 'V2', v.past), ('v3', 'V3', v.v3)]) {
      final wrong = [
        for (final f in v.distinct)
          if (f != ans) f,
      ]..shuffle(rnd);
      final opts = [ans, ...wrong.take(max(1, words - 1))];
      out.add(
        DrillItem(
          id: 'irr.${v.base}.$k',
          prompt: '${v.base} → $label = ?',
          options: opts,
          correctIndex: 0,
          subject: 'english',
          speak: '${v.base}, ${v.past}, ${v.v3}',
          speakLang: 'en-IN',
          rule: '${v.base} → ${v.past} → ${v.v3}',
        ).shuffled(rnd),
      );
    }
  }
  return out;
}

/// The one-line rule shown at once on a wrong answer, in the UI language.
String rainRule(RainSpec s, String ui) {
  final en = ui == 'en';
  String t(String hi, String e) => en ? e : hi;
  switch (s.kind) {
    case RainKind.verb:
      return switch (s.frame) {
        's' => t('He/She/It/एक नाम के साथ verb + s/es → ${s.answer}', 'He/She/It/one name → verb + s/es → ${s.answer}'),
        'pl' => t('I/We/You/They के साथ verb का मूल रूप → ${s.answer}', 'I/We/You/They → base verb → ${s.answer}'),
        'past' => t('बीता समय (yesterday/last/ago) → V2 → ${s.answer}', 'Past time (yesterday/last/ago) → V2 → ${s.answer}'),
        'v3' => t('has/have/had (या was … by) के बाद V3 → ${s.answer}', 'After has/have/had (or was … by) → V3 → ${s.answer}'),
        'ing' => t('am/is/are के बाद verb-ing → ${s.answer}', 'After am/is/are → verb-ing → ${s.answer}'),
        _ => t('can/must/should/will/to/did के बाद V1 → ${s.answer}', 'After can/must/should/will/to/did → V1 → ${s.answer}'),
      };
    case RainKind.agree:
      final p = kSubjectPerson[s.target] ?? '3s';
      final what = switch (p) {
        '1s' => t('I के साथ', 'With I'),
        '3s' => t('"${s.target}" एकवचन है →', '"${s.target}" is singular →'),
        _ => t('"${s.target}" बहुवचन है →', '"${s.target}" is plural →'),
      };
      return '$what ${s.answer}';
    case RainKind.pron:
      return switch (s.frame) {
        'subj' => t('कर्ता की जगह subject रूप → ${s.answer}', 'Subject position → ${s.answer}'),
        'obj' => t('क्रिया/preposition के बाद object रूप → ${s.answer}', 'After a verb/preposition → object form → ${s.answer}'),
        'det' => t('संज्ञा से पहले → ${s.answer}', 'Before a noun → ${s.answer}'),
        'pron' => t('अकेला अधिकार-सूचक → ${s.answer}', 'Standing alone (possessive) → ${s.answer}'),
        'refl' => t('ख़ुद/अपने आप → ${s.answer}', 'Self → ${s.answer}'),
        _ => t("It's = It is (its = उसका)", "It's = It is (its = possessive)"),
      };
    case RainKind.art:
      final a = s.answer.toLowerCase();
      return a == 'the'
          ? t('Superlative / नदी / पर्वतमाला / महासागर / दिशा → the', 'Superlative / river / range / ocean / direction → the')
          : a == 'an'
          ? t('स्वर-ध्वनि (vowel sound) से पहले → an', 'Before a vowel SOUND → an')
          : t('व्यंजन-ध्वनि (consonant sound) से पहले → a', 'Before a consonant SOUND → a');
    case RainKind.prep:
      return switch (s.key) {
        'clock' => t('घड़ी का समय → at', 'Clock time → at'),
        'night' => t('at night (तय जोड़ी)', 'at night (fixed)'),
        'day' => t('दिन/तारीख़ → on', 'Day/date → on'),
        'month' => t('महीना/साल/ऋतु → in', 'Month/year/season → in'),
        'partday' => t('in the morning/evening', 'in the morning/evening'),
        'since' => t('कब से (समय-बिंदु) → since', 'From a point in time → since'),
        'for' => t('कितनी देर (अवधि) → for', 'A length of time → for'),
        _ => t('तय जोड़ी: ${s.key} + ${s.answer}', 'Fixed pair: ${s.key} + ${s.answer}'),
      };
    case RainKind.quest:
      final p = s.frame.split('.');
      return p[1] == 'base'
          ? t('मुख्य क्रिया V1 है → Do/Does/Did → ${s.answer}', 'Main verb in V1 → Do/Does/Did → ${s.answer}')
          : t('-ing या पूरक → Am/Is/Are/Was/Were → ${s.answer}', '-ing or a complement → Am/Is/Are/Was/Were → ${s.answer}');
    case RainKind.wh:
      return t('जवाब देखो → ${s.answer}', 'Look at the reply → ${s.answer}');
    case RainKind.hiGen:
      return t(
        'बाद वाली संज्ञा से मेल: स्त्रीलिंग → की, पुल्लिंग एकवचन → का, बहुवचन/परसर्ग से पहले → के',
        'Agrees with the NEXT noun: fem. → की, masc. sg → का, plural/before a postposition → के',
      );
    case RainKind.hiPost:
      return switch (s.frame) {
        'ne' => t('सकर्मक क्रिया का भूतकाल → कर्ता + ने', 'Transitive verb in the past → subject + ने'),
        'ko' => t('पाने वाला / जिसे लगे / समय → को', 'Receiver / experiencer / day → को'),
        'se' => t('तुलना / अलग होना / साधन / कब से → से', 'Comparison / from / with / since → से'),
        'me' => t('अंदर → में', 'Inside → में'),
        _ => t('ऊपर / सतह पर → पर', 'On top of → पर'),
      };
    case RainKind.hiAgree:
      final n = kHiNouns[s.target];
      final g = n?.g == 'f' ? t('स्त्रीलिंग', 'feminine') : t('पुल्लिंग', 'masculine');
      return t('"${s.target}" $g है → ${s.answer}', '"${s.target}" is $g → ${s.answer}');
    case RainKind.hiNum:
      return t('बहुवचन; परसर्ग से पहले -ओं रूप → ${s.answer}', 'Plural; before a postposition the -ओं form → ${s.answer}');
    case RainKind.degree:
      return switch (s.frame) {
        'comp' => t('दो की तुलना + than → comparative (-er / more) → ${s.answer}', 'Two things + than → comparative (-er / more) → ${s.answer}'),
        'sup' => t('the + सबसे ज़्यादा (in the… / of all) → superlative → ${s.answer}', 'the + of all / in the… → superlative → ${s.answer}'),
        _ => t('as … as के बीच मूल रूप → ${s.answer}', 'Inside as … as → the plain adjective → ${s.answer}'),
      };
    case RainKind.narr:
      return t('said (भूतकाल) के बाद काल पीछे: ${s.key} → ${s.answer}', 'After "said" the tense moves back: ${s.key} → ${s.answer}');
    case RainKind.pick:
      return switch (s.key) {
        'told_obj' ||
        'told_obj_to' => t('told के बाद व्यक्ति (me/us) आता है; said के बाद नहीं → ${s.answer}', 'told takes a person (me/us); said does not → ${s.answer}'),
        'said_noobj' => t('बिना व्यक्ति (me/us) के → said → ${s.answer}', 'No person after the verb → said → ${s.answer}'),
        _ => t('परिभाषा का एक शब्द → ${s.answer}', 'One word for the definition → ${s.answer}'),
      };
    case RainKind.hiTense:
      final tense = kHiTenseForms[s.answer]?.$1;
      final name = switch (tense) {
        'past' => t('भूतकाल (पिछले / बीते / पहले)', 'past (पिछले / बीते / पहले)'),
        'future' => t('भविष्यत् काल (अगले / आने वाले)', 'future (अगले / आने वाले)'),
        _ => t('वर्तमान काल (आजकल)', 'present (आजकल)'),
      };
      return t('समय-सूचक शब्द देखो: $name → ${s.answer}', 'Look at the time word: $name → ${s.answer}');
    case RainKind.hiSpell:
      return t('शुद्ध वर्तनी: ${s.answer}', 'Correct spelling: ${s.answer}');
  }
}

/// Words falling per round: tier 1 → 3, tier 2 → 4, tier 3 → 5 (+1 on later levels), capped by
/// the options the item has.
int rainWords(int tier, int levelIndex) => (2 + tier + (levelIndex >= 8 ? 1 : 0)).clamp(3, 6);

/// A rain item as a DrillItem (gap shown as "____", full sentence spoken on a right answer).
DrillItem rainDrillItem(RainItem it, {required String ui, required int words, required Random rnd}) {
  final wrong = [...it.distractors]..shuffle(rnd);
  final opts = [it.answer, ...wrong.take(max(1, words - 1))];
  return DrillItem(
    id: 'wr:${it.id}',
    prompt: it.text.replaceFirst('_', '____'),
    options: opts,
    correctIndex: 0,
    subject: it.lang == 'en' ? 'english' : 'hindi',
    deckId: 'wr.${it.topic}',
    speak: it.full,
    speakLang: it.lang == 'en' ? 'en-IN' : 'hi-IN',
    // English game: the rule in English; Hindi app → a one-line Hindi help under it. Hindi game: fully Hindi.
    rule: it.lang == 'en' ? (ui == 'hi' ? '${rainRule(it.spec, 'en')}\n${rainRule(it.spec, 'hi')}' : rainRule(it.spec, 'en')) : rainRule(it.spec, 'hi'),
  ).shuffled(rnd);
}

/// Items of a level (any order; the engine samples).
List<RainItem> rainLevelItems(RainLevel l) => [
  for (final it in rainItems(l.lang))
    if (l.topics.contains(it.topic)) it,
];

/// Type-b (falling sentence-builder) items from वाक्य बनाओ sentences; tier = sentence length
/// (1: ≤ 5 words, 2: ≤ 7, 3: any). Uses SentencePuzzle's accepted orders (rule R2).
List<DrillItem> builderItems(List<String> topics, {required String ui, int tier = 2}) {
  final maxWords = switch (tier) {
    1 => 5,
    2 => 7,
    _ => 99,
  };
  final out = <DrillItem>[];
  for (final id in topics) {
    for (final it in grammarTopic(id).sentences) {
      final p = SentencePuzzle(it);
      if (p.tiles.length > maxWords) continue;
      final spec = OrderSpec(tiles: p.tiles, accepted: p.accepted, punct: p.punct, meaning: it.hi);
      out.add(
        DrillItem(
          id: 'wb:${it.id}',
          prompt: 'Tap the words in order',
          options: [p.answerText],
          correctIndex: 0,
          subject: 'english',
          deckId: 'wb.$id',
          speak: p.answerText,
          speakLang: 'en-IN',
          rule: 'Meaning: ${it.hi}',
          order: spec,
        ),
      );
    }
  }
  return out;
}

/// A level as a tiered drill source (tier = falling words). Mixed levels interleave topics.
class RainLevelSource extends DrillSource {
  RainLevelSource(this.level, {required this.index, required this.ui});
  final RainLevel level;
  final int index;
  final String ui;
  late final List<RainItem> _items = rainLevelItems(level);
  final Set<String> _used = {};
  @override
  String get id => 'wr.${level.id}';
  @override
  String title(String lang) => level.lesson.withContent(level.lang).title(lang);
  @override
  String get subject => level.lang == 'en' ? 'english' : 'hindi';

  @override
  Future<List<DrillItem>> items({required int count, required String lang, required Random rnd, int tier = 2}) async {
    final words = rainWords(tier, index);
    if (level.irregular) return (irregularItems(rnd, words: words)..shuffle(rnd)).take(count).toList();
    if (level.isBuilder) {
      var pool = builderItems(level.builder, ui: ui, tier: tier).where((i) => !_used.contains(i.id)).toList();
      if (pool.length < count) {
        _used.clear();
        pool = builderItems(level.builder, ui: ui, tier: tier);
      }
      pool.shuffle(rnd);
      final pick = pool.take(count).toList();
      _used.addAll(pick.map((i) => i.id));
      return pick;
    }
    var pool = _items.where((i) => !_used.contains(i.id)).toList();
    if (pool.length < count) {
      _used.clear();
      pool = [..._items];
    }
    pool.shuffle(rnd);
    final pick = pool.take(count).toList();
    _used.addAll(pick.map((i) => i.id));
    return [for (final it in pick) rainDrillItem(it, ui: ui, words: words, rnd: rnd)];
  }
}
