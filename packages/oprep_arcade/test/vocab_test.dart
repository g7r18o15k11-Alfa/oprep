import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

final _deva = RegExp(r'[ऀ-ॿ]');

Map<String, Set<String>> _graph(VocabTrack t) {
  final g = <String, Set<String>>{};
  for (final i in t.items) {
    g.putIfAbsent(i.prompt, () => {}).add(i.answer);
    g.putIfAbsent(i.answer, () => {}).add(i.prompt);
  }
  return g;
}

void main() {
  test('about 300 English and 300 Hindi items, marked unreviewed', () {
    final en = kVocabTracks.where((t) => t.lang == 'en').fold<int>(0, (a, t) => a + t.items.length);
    final hi = kVocabTracks.where((t) => t.lang == 'hi').fold<int>(0, (a, t) => a + t.items.length);
    expect(en, greaterThanOrEqualTo(290));
    expect(hi, greaterThanOrEqualTo(290));
    expect(kVocabReviewed, isFalse);
  });

  test('every item: 3 distinct distractors, answer never among them, note present', () {
    for (final t in kVocabTracks) {
      for (final i in t.items) {
        final why = '${t.id}: ${i.prompt}';
        expect(i.prompt.trim(), isNotEmpty, reason: why);
        expect(i.answer.trim(), isNotEmpty, reason: why);
        expect(i.distractors.length, t.id == 'en.conf' ? inInclusiveRange(1, 3) : 3, reason: why);
        expect(i.distractors.every((d) => d.trim().isNotEmpty), isTrue, reason: why);
        expect(i.distractors.toSet().length, i.distractors.length, reason: 'distinct distractors: $why');
        expect(i.distractors.contains(i.answer), isFalse, reason: 'answer among distractors: $why');
        expect(i.prompt == i.answer, isFalse, reason: why);
        expect(i.note.trim(), isNotEmpty, reason: why);
        expect(_deva.hasMatch(i.note), isTrue, reason: 'Hindi meaning/explanation: $why');
        if (t.lang == 'hi') expect(_deva.hasMatch(i.answer), isTrue, reason: why);
        if (t.id == 'en.conf') expect(i.prompt.contains('___'), isTrue, reason: why);
      }
    }
  });

  test('no duplicates inside a track (prompts and prompt+answer pairs)', () {
    for (final t in kVocabTracks) {
      final prompts = t.items.map((i) => i.prompt.toLowerCase()).toList();
      expect(prompts.toSet().length, prompts.length, reason: 'duplicate prompt in ${t.id}');
      if (t.style == VocabStyle.spelling) {
        final answers = t.items.map((i) => i.answer).toList();
        expect(answers.toSet().length, answers.length, reason: 'duplicate word in ${t.id}');
      }
    }
    final ids = [for (final t in kVocabTracks) ...t.items.map((i) => i.id)];
    expect(ids.toSet().length, ids.length);
  });

  test('synonym distractors are never synonyms, antonym distractors never antonyms (by our own data)', () {
    for (final pair in [('en.syn', 'en.ant'), ('hi.par', 'hi.vil')]) {
      final syn = vocabTrack(pair.$1), ant = vocabTrack(pair.$2);
      final sg = _graph(syn), ag = _graph(ant);
      for (final i in syn.items) {
        for (final d in i.distractors) {
          expect(sg[i.prompt]?.contains(d) ?? false, isFalse, reason: '${i.prompt}: "$d" is listed as a synonym');
        }
      }
      for (final i in ant.items) {
        for (final d in i.distractors) {
          expect(ag[i.prompt]?.contains(d) ?? false, isFalse, reason: '${i.prompt}: "$d" is listed as an antonym');
          // a synonym of the answer would also be an antonym of the word
          expect(sg[i.answer]?.contains(d) ?? false, isFalse, reason: '${i.prompt}: "$d" is a synonym of the antonym ${i.answer}');
        }
      }
    }
  });

  test('spelling: the wrong spellings really differ from the right one', () {
    for (final id in ['en.spel', 'hi.var']) {
      for (final i in vocabTrack(id).items) {
        for (final d in i.distractors) {
          expect(d.toLowerCase() == i.answer.toLowerCase(), isFalse, reason: i.answer);
        }
      }
    }
  });

  test('levels are sets of 10 and match boards never repeat an answer', () {
    final rnd = Random(3);
    for (final t in kVocabTracks) {
      expect(t.levelCount, (t.items.length / 10).ceil());
      for (var l = 0; l < t.levelCount; l++) {
        final items = t.level(l);
        expect(items, isNotEmpty);
        final b = matchBoard(items, rnd);
        expect(b.map((i) => i.answer).toSet().length, b.length);
      }
    }
    expect(vocabItem(vocabTrack('hi.vil').items.first.id)!.answer, 'अंत');
  });
}
