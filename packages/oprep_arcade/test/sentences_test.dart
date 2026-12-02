import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

final _deva = RegExp(r'[ऀ-ॿ]');
const _determiners = {'the', 'a', 'an', 'my', 'his', 'her', 'our', 'your', 'their'};
const _floating = {'sometimes', 'often', 'here', 'soon', 'usually', 'also', 'and', 'daily', 'always'};

List<String> _movableTail(List<String> tiles) {
  // longest movable phrase that ends the sentence
  for (var n = 4; n >= 1; n--) {
    if (tiles.length <= n) continue;
    final tail = tiles.sublist(tiles.length - n).join(' ').toLowerCase();
    if (kMovablePhrases.contains(tail)) return tiles.sublist(tiles.length - n);
  }
  return const [];
}

void main() {
  final all = [for (final t in kGrammarTopics) ...t.sentences];

  test('200 sentences: 10 topics × 20, unique ids and texts', () {
    expect(kGrammarTopics.length, 10);
    for (final t in kGrammarTopics) {
      expect(t.sentences.length, 20, reason: t.id);
      expect(t.sentences.every((s) => s.id.startsWith(t.id)), isTrue);
    }
    expect(all.length, 200);
    expect(all.map((s) => s.id).toSet().length, 200);
    expect(all.map((s) => s.text.toLowerCase()).toSet().length, 200);
  });

  test('each sentence: 4–9 words, ends with . or ?, Hindi meaning present', () {
    for (final s in all) {
      final p = SentencePuzzle(s);
      expect(p.tiles.length, inInclusiveRange(4, 9), reason: s.text);
      expect(['.', '?'], contains(p.punct), reason: s.text);
      expect(s.hi.trim(), isNotEmpty, reason: s.id);
      expect(_deva.hasMatch(s.hi), isTrue, reason: 'Hindi in Devanagari: ${s.id}');
      expect(s.hi.endsWith(p.isQuestion ? '?' : '।'), isTrue, reason: 'Hindi punctuation matches: ${s.id} ${s.hi}');
    }
  });

  test('every tile set can form its target exactly', () {
    final rnd = Random(1);
    for (final s in all) {
      final p = SentencePuzzle(s);
      expect(p.isAccepted(p.tiles), isTrue);
      expect(SentencePuzzle.display(p.tiles, p.punct), s.text, reason: 'auto capital + punctuation rebuild the text');
      final sh = p.shuffled(rnd);
      expect([...sh]..sort(), [...p.tiles]..sort(), reason: 'shuffle keeps the same tiles');
      expect(p.firstWrong(p.tiles), -1);
    }
  });

  test('R1: tiles never give away the first word by a capital letter', () {
    for (final s in all) {
      final first = SentencePuzzle(s).tiles.first;
      if (first[0] == first[0].toUpperCase() && first[0] != first[0].toLowerCase()) {
        expect(kProperWords, contains(first), reason: s.text);
      }
    }
  });

  test('R2: accepted orders = canonical + fronted time/place phrase only (and only when intended)', () {
    for (final s in all) {
      final p = SentencePuzzle(s);
      expect(p.accepted.length, s.front > 0 ? 2 : 1, reason: s.text);
      for (final o in p.accepted) {
        expect([...o]..sort(), [...p.tiles]..sort(), reason: 'accepted order is a permutation of the tiles: ${s.text}');
      }
      if (s.front > 0) {
        expect(p.isQuestion, isFalse, reason: 'questions never front: ${s.text}');
        final tail = p.tiles.sublist(p.tiles.length - s.front).join(' ').toLowerCase();
        expect(kMovablePhrases, contains(tail), reason: 'fronted part must be a listed movable phrase: ${s.text}');
        expect(p.accepted[1], [...p.tiles.sublist(p.tiles.length - s.front), ...p.tiles.sublist(0, p.tiles.length - s.front)]);
        expect(p.accepted[0].join(' ') == p.accepted[1].join(' '), isFalse);
      }
    }
  });

  test('R2 lint: every statement that ends in a movable phrase declares it', () {
    for (final s in all) {
      final p = SentencePuzzle(s);
      if (p.isQuestion) continue;
      final tail = _movableTail(p.tiles);
      expect(s.front, tail.length, reason: 'ends with "${tail.join(' ')}" → front must be ${tail.length}: ${s.text}');
    }
  });

  test('R3 lint: no floating adverbs/pairs, no two swappable noun phrases', () {
    for (final s in all) {
      final words = SentencePuzzle(s).tiles.map((w) => w.toLowerCase()).toList();
      for (final w in words) {
        expect(_floating.contains(w), isFalse, reason: '"$w" can float: ${s.text}');
      }
      final dets = [
        for (var i = 0; i < words.length - 1; i++)
          if (_determiners.contains(words[i])) i,
      ];
      if (_determiners.contains(words.first)) {
        expect(dets.length, lessThan(2), reason: 'subject noun phrase + another determiner noun phrase can swap: ${s.text}');
      }
    }
  });

  test('no other permutation is accepted (sampled) and the hint points at the first wrong tile', () {
    final rnd = Random(7);
    for (final s in all) {
      final p = SentencePuzzle(s);
      final acceptedKeys = {for (final o in p.accepted) o.join(' ')};
      for (var k = 0; k < 60; k++) {
        final perm = [...p.tiles]..shuffle(rnd);
        final ok = p.isAccepted(perm);
        expect(ok, acceptedKeys.contains(perm.join(' ')));
        if (!ok) {
          final i = p.firstWrong(perm);
          expect(i, inInclusiveRange(0, perm.length - 1));
          expect(p.accepted.any((o) => o.take(i).join(' ') == perm.take(i).join(' ')), isTrue);
        }
      }
    }
  });

  test('learn cards: structure parts, explanation and 2 colour-coded examples in both languages', () {
    for (final t in kGrammarTopics) {
      expect(t.parts.length, greaterThanOrEqualTo(3));
      expect(t.explainHi, isNotEmpty);
      expect(t.explainEn, isNotEmpty);
      expect(t.examples.length, 2);
      for (final e in t.examples) {
        for (final (_, part) in e) {
          expect(part, inInclusiveRange(-1, t.parts.length - 1));
        }
      }
    }
  });

  test('topic sanity: each level\'s sentences use its grammar', () {
    bool all20(String id, bool Function(List<String> w) ok) =>
        grammarTopic(id).sentences.every((s) => ok(SentencePuzzle(s).tiles.map((e) => e.toLowerCase()).toList()));
    expect(all20('pc', (w) => w.any((x) => x.endsWith('ing')) && w.any((x) => ['am', 'is', 'are'].contains(x))), isTrue);
    expect(all20('fu', (w) => w.contains('will') || w.contains('going')), isTrue);
    expect(all20('ar', (w) => w.any((x) => ['a', 'an', 'the'].contains(x))), isTrue);
    expect(all20('qu', (w) => true) && grammarTopic('qu').sentences.every((s) => s.text.endsWith('?')), isTrue);
    expect(all20('ne', (w) => w.contains('not') || w.contains('never') || w.contains('no') || w.contains('cannot')), isTrue);
    expect(all20('mo', (w) => w.any((x) => ['can', 'could', 'should', 'must', 'may', 'might', 'would', 'need'].contains(x))), isTrue);
    expect(all20('pa', (w) => w.any((x) => ['is', 'are', 'was', 'were', 'be', 'been'].contains(x))), isTrue);
    expect(
      all20('pr', (w) => w.any((x) => ['in', 'on', 'at', 'into', 'across', 'near', 'of', 'outside', 'by', 'among', 'with', 'off', 'to'].contains(x))),
      isTrue,
    );
  });
}
