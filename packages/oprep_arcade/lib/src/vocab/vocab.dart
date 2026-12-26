import 'dart:math';

import 'vocab_en.dart';
import 'vocab_hi.dart';

/// Whole vocab set: written by the OPrep team, NOT yet reviewed by ALFA teachers.
const bool kVocabReviewed = false;

/// Items per level in a vocab track.
const int kVocabLevelSize = 10;

/// How a category is practised and asked.
enum VocabStyle {
  /// word → word (synonym / antonym / one-word / idiom): match-pairs practice.
  pairs,

  /// sentence with a blank: MCQ practice.
  blank,

  /// pick the correct spelling: MCQ practice.
  spelling,
}

class VocabItem {
  const VocabItem({required this.id, required this.track, required this.prompt, required this.answer, required this.distractors, required this.note});
  final String id;
  final String track;
  final String prompt;
  final String answer;
  final List<String> distractors;

  /// Hindi meaning / explanation.
  final String note;

  List<String> options(Random rnd) => [answer, ...distractors]..shuffle(rnd);
}

class VocabTrack {
  const VocabTrack(this.id, this.lang, this.style, this.titleHi, this.titleEn, this.askHi, this.askEn, this.color, this.raw, {this.targetSec = 8});
  final String id;

  /// Content language: 'en' or 'hi'.
  final String lang;
  final VocabStyle style;
  final String titleHi;
  final String titleEn;

  /// Instruction shown above the prompt.
  final String askHi;
  final String askEn;
  final int color;
  final List<String> raw;
  final double targetSec;

  String title(String uiLang) => uiLang == 'en' ? titleEn : titleHi;

  /// v0.5.1 (निदेशक): नाम टैब की भाषा में — अंग्रेज़ी टैब पर केवल "Synonyms" (पहले "समानार्थी (Synonyms)"),
  /// हिंदी टैब पर "पर्यायवाची"। UI की भाषा से नहीं, सामग्री की भाषा से।
  String get name => lang == 'en' ? titleEn : titleHi;

  /// दूसरी भाषा का छोटा नाम, dim दिखाने के लिए (UI और टैब की भाषा अलग हों तभी); null = कुछ नहीं
  String? altName(String uiLang) {
    if (uiLang == lang) return null;
    final a = (lang == 'en' ? titleHi : titleEn).replaceAll(RegExp(r'\s*\(.*\)\s*'), '').trim();
    return a.isEmpty || a == name ? null : a;
  }
  String ask(String uiLang) => uiLang == 'en' ? askEn : askHi;
  String get progressId => 'voc.$id';

  List<VocabItem> get items => _cache[id] ??= [for (var i = 0; i < raw.length; i++) _parse(raw[i], '${id}_${(i + 1).toString().padLeft(3, '0')}')];

  VocabItem _parse(String line, String itemId) {
    final p = line.split('|');
    if (p.length != 4) throw FormatException('bad vocab line: $line');
    // Spelling items carry the Hindi meaning in the prompt; keep it on the card's back too.
    final note = style == VocabStyle.spelling && lang == 'en' ? '${p[0]} — ${p[3]}' : p[3];
    return VocabItem(id: itemId, track: id, prompt: p[0], answer: p[1], distractors: p[2].split(';'), note: note);
  }

  int get levelCount => (items.length / kVocabLevelSize).ceil();
  List<VocabItem> level(int i) => items.sublist(i * kVocabLevelSize, min(items.length, (i + 1) * kVocabLevelSize));
}

final Map<String, List<VocabItem>> _cache = {};

const List<VocabTrack> kVocabTracks = [
  VocabTrack(
    'en.syn',
    'en',
    VocabStyle.pairs,
    'समानार्थी (Synonyms)',
    'Synonyms',
    'समान अर्थ वाला शब्द चुनें',
    'Choose the word with the SAME meaning',
    0xFF4ADE80,
    kEnSynonyms,
  ),
  VocabTrack(
    'en.ant',
    'en',
    VocabStyle.pairs,
    'विलोम (Antonyms)',
    'Antonyms',
    'उलटे अर्थ वाला शब्द चुनें',
    'Choose the word with the OPPOSITE meaning',
    0xFFF87171,
    kEnAntonyms,
  ),
  VocabTrack(
    'en.ows',
    'en',
    VocabStyle.pairs,
    'एक शब्द (One-word)',
    'One-word substitution',
    'इसके लिए एक शब्द चुनें',
    'Choose ONE word for this',
    0xFF7AB8FF,
    kEnOneWord,
    targetSec: 10,
  ),
  VocabTrack(
    'en.idm',
    'en',
    VocabStyle.pairs,
    'मुहावरे (Idioms)',
    'Idioms & phrases',
    'सही अर्थ चुनें',
    'Choose the correct meaning',
    0xFFB394FF,
    kEnIdioms,
    targetSec: 12,
  ),
  VocabTrack(
    'en.conf',
    'en',
    VocabStyle.blank,
    'भ्रमित शब्द',
    'Confusing words',
    'ख़ाली जगह भरें',
    'Fill in the blank',
    0xFFFACC15,
    kEnConfused,
    targetSec: 10,
  ),
  VocabTrack('en.spel', 'en', VocabStyle.spelling, 'सही स्पेलिंग', 'Spelling', 'सही स्पेलिंग चुनें', 'Choose the correct spelling', 0xFF5EEAD4, kEnSpelling),
  VocabTrack(
    'hi.par',
    'hi',
    VocabStyle.pairs,
    'पर्यायवाची',
    'Hindi synonyms (पर्यायवाची)',
    'पर्यायवाची शब्द चुनें',
    'Choose the synonym',
    0xFF4ADE80,
    kHiParyay,
  ),
  VocabTrack('hi.vil', 'hi', VocabStyle.pairs, 'विलोम', 'Hindi antonyms (विलोम)', 'विलोम शब्द चुनें', 'Choose the antonym', 0xFFF87171, kHiVilom),
  VocabTrack(
    'hi.ek',
    'hi',
    VocabStyle.pairs,
    'अनेक शब्दों के लिए एक शब्द',
    'One word for many (हिंदी)',
    'एक शब्द चुनें',
    'Choose the one word',
    0xFF7AB8FF,
    kHiEkShabd,
    targetSec: 10,
  ),
  VocabTrack(
    'hi.muh',
    'hi',
    VocabStyle.pairs,
    'मुहावरे',
    'Hindi idioms (मुहावरे)',
    'मुहावरे का सही अर्थ चुनें',
    'Choose the meaning',
    0xFFB394FF,
    kHiMuhavare,
    targetSec: 12,
  ),
  VocabTrack(
    'hi.var',
    'hi',
    VocabStyle.spelling,
    'शुद्ध वर्तनी',
    'Hindi spelling (वर्तनी)',
    'शुद्ध वर्तनी चुनें',
    'Choose the correct spelling',
    0xFF5EEAD4,
    kHiVartani,
  ),
];

VocabTrack vocabTrack(String id) => kVocabTracks.firstWhere((t) => t.id == id);
VocabItem? vocabItem(String itemId) {
  final dot = itemId.lastIndexOf('_');
  if (dot < 0) return null;
  final tid = itemId.substring(0, dot);
  for (final t in kVocabTracks) {
    if (t.id == tid) {
      for (final i in t.items) {
        if (i.id == itemId) return i;
      }
    }
  }
  return null;
}

/// A 4-pair match board (tap a word, then its partner). Answers on one board are unique.
List<VocabItem> matchBoard(List<VocabItem> pool, Random rnd, {int pairs = 4}) {
  final l = [...pool]..shuffle(rnd);
  final out = <VocabItem>[];
  for (final i in l) {
    if (out.length == pairs) break;
    if (out.any((o) => o.answer == i.answer || o.prompt == i.prompt)) continue;
    out.add(i);
  }
  return out;
}
