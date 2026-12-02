import 'dart:collection';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_breakzone/oprep_breakzone.dart';

void main() {
  group('word pairs', () {
    for (final (lang, list) in [('hi', hindiPairs), ('en', englishPairs)]) {
      test('$lang: ~60 pairs, every word unique, no empty / self pairs', () {
        expect(list.length, greaterThanOrEqualTo(60));
        final all = <String>[];
        for (final p in list) {
          expect(p.word.trim(), isNotEmpty);
          expect(p.synonym.trim(), isNotEmpty);
          expect(p.word, isNot(p.synonym));
          all
            ..add(p.word)
            ..add(p.synonym);
        }
        final dupes = all.where((w) => all.where((x) => x == w).length > 1).toSet();
        expect(dupes, isEmpty, reason: 'duplicate words: $dupes');
      });
    }

    test('Hindi words are pure Devanagari, English words are lowercase ASCII', () {
      final deva = RegExp(r'^[ऀ-ॿ]+$');
      for (final p in hindiPairs) {
        expect(deva.hasMatch(p.word) && deva.hasMatch(p.synonym), isTrue, reason: '${p.word}/${p.synonym}');
      }
      final ascii = RegExp(r'^[a-z]+$');
      for (final p in englishPairs) {
        expect(ascii.hasMatch(p.word) && ascii.hasMatch(p.synonym), isTrue, reason: '${p.word}/${p.synonym}');
      }
    });

    test('pairsFor picks by lang', () {
      expect(pairsFor('en'), same(englishPairs));
      expect(pairsFor('hi'), same(hindiPairs));
    });
  });

  group('WordSudoku', () {
    test('300 generated puzzles: valid solution, unique, givens consistent', () {
      for (var seed = 0; seed < 300; seed++) {
        final g = WordSudoku.generate(seed.isEven ? hindiPairs : englishPairs, Random(seed));
        expect(g.pairs.length, 4);
        expect(g.pairs.toSet().length, 4);
        expect(WordSudoku.isValidSolution(g.solution), isTrue, reason: 'seed $seed');
        final givenCount = g.given.where((x) => x).length;
        expect(givenCount, inInclusiveRange(4, 9), reason: 'seed $seed');
        final grid = [for (var i = 0; i < 16; i++) g.given[i] ? g.solution[i] : WordSudoku.empty];
        expect(grid, g.cells);
        expect(WordSudoku.countSolutions(grid), 1, reason: 'puzzle must have exactly one solution (seed $seed)');
        // हर अर्थ का शब्द कम-से-कम एक बार दिखे।
        for (var v = 0; v < 4; v++) {
          expect([for (var i = 0; i < 16; i++) if (g.given[i]) g.solution[i]].contains(v), isTrue, reason: 'seed $seed v $v');
        }
      }
    });

    test('filling the solution solves it; a repeat is a conflict', () {
      final g = WordSudoku.generate(hindiPairs, Random(3));
      final blanks = [for (var i = 0; i < 16; i++) if (!g.isGiven(i)) i];
      expect(g.isSolved, isFalse);
      // एक ख़ाली खाने में उसी पंक्ति के दिए गए अर्थ को दोहराएँ → टकराव।
      final b = blanks.first;
      final row = b ~/ 4;
      final rowVals = [for (var c = 0; c < 4; c++) g.cells[row * 4 + c]].where((v) => v >= 0).toList();
      if (rowVals.isNotEmpty) {
        g.place(b, rowVals.first);
        expect(g.conflicts(), contains(b));
        g.clear(b);
        expect(g.cells[b], WordSudoku.empty);
      }
      for (final i in blanks) {
        expect(g.place(i, g.solution[i]), isTrue);
      }
      expect(g.conflicts(), isEmpty);
      expect(g.isSolved, isTrue);
      // दिए गए खाने नहीं बदलते।
      final given = [for (var i = 0; i < 16; i++) if (g.isGiven(i)) i].first;
      expect(g.place(given, (g.solution[given] + 1) % 4), isFalse);
      // दिया गया खाना "शब्द", भरा गया "पर्यायवाची" दिखाता है।
      expect(g.labelAt(given), g.pairs[g.solution[given]].word);
      expect(g.labelAt(blanks.first), g.pairs[g.solution[blanks.first]].synonym);
      g.reset();
      expect(g.cells.where((v) => v == WordSudoku.empty).length, blanks.length);
    });

    test('validator rejects bad grids', () {
      expect(WordSudoku.isValidSolution([0, 1, 2, 3, 2, 3, 0, 1, 1, 0, 3, 2, 3, 2, 1, 0]), isTrue);
      // पंक्तियाँ ठीक, पर 2×2 खाना ग़लत।
      expect(WordSudoku.isValidSolution([0, 1, 2, 3, 1, 2, 3, 0, 2, 3, 0, 1, 3, 0, 1, 2]), isFalse);
      expect(WordSudoku.isValidSolution(List.filled(16, 0)), isFalse);
      expect(WordSudoku.countSolutions(List.filled(16, WordSudoku.empty)), 2); // limit तक
    });
  });

  group('SlidingPuzzle', () {
    // हल से पहुँचने लायक़ सारी अवस्थाएँ (BFS) — 9!/2 = 181440.
    int enc(List<int> t) => t.fold(0, (a, v) => a * 9 + v);
    late Set<int> reachable;
    setUpAll(() {
      reachable = HashSet<int>();
      final q = Queue<List<int>>()..add([...SlidingPuzzle.solved]);
      reachable.add(enc(SlidingPuzzle.solved));
      while (q.isNotEmpty) {
        final t = q.removeFirst();
        final p = SlidingPuzzle(t);
        for (var pos = 0; pos < 9; pos++) {
          if (!p.canMove(pos)) continue;
          final c = SlidingPuzzle(t)..move(pos);
          if (reachable.add(enc(c.tiles))) q.add(c.tiles);
        }
      }
    });

    test('BFS finds exactly half of all permutations', () {
      expect(reachable.length, 181440);
    });

    test('isSolvable agrees with BFS for random permutations', () {
      final rnd = Random(42);
      for (var i = 0; i < 3000; i++) {
        final t = List<int>.generate(9, (k) => k)..shuffle(rnd);
        expect(SlidingPuzzle.isSolvable(t), reachable.contains(enc(t)), reason: '$t');
      }
    });

    test('shuffled boards are always solvable and never already solved', () {
      for (var seed = 0; seed < 500; seed++) {
        final p = SlidingPuzzle.shuffled(Random(seed));
        expect(reachable.contains(enc(p.tiles)), isTrue, reason: 'seed $seed ${p.tiles}');
        expect(p.isSolved, isFalse);
        expect(p.moves, 0);
        expect(p.manhattan, greaterThanOrEqualTo(8));
      }
    });

    test('moves only adjacent tiles and counts them', () {
      final p = SlidingPuzzle([1, 2, 3, 4, 5, 6, 7, 0, 8]);
      expect(p.canMove(8), isTrue); // 8 दाईं ओर
      expect(p.canMove(6), isTrue); // 7 बाईं ओर
      expect(p.canMove(4), isTrue); // 5 ऊपर
      expect(p.canMove(0), isFalse);
      expect(p.canMove(2), isFalse);
      expect(p.move(0), isFalse);
      expect(p.moves, 0);
      expect(p.move(8), isTrue);
      expect(p.moves, 1);
      expect(p.isSolved, isTrue);
      // पंक्ति के आर-पार (2 → 3) बगल नहीं माना जाता।
      final q = SlidingPuzzle([1, 2, 0, 3, 4, 5, 6, 7, 8]);
      expect(q.canMove(3), isFalse);
      expect(() => SlidingPuzzle([1, 1, 2, 3, 4, 5, 6, 7, 8]), throwsArgumentError);
    });
  });

  group('ShapeRound', () {
    test('random round has 4 distinct kinds, same set top and bottom', () {
      for (var seed = 0; seed < 100; seed++) {
        final r = ShapeRound.random(Random(seed));
        expect(r.targets.toSet().length, 4);
        expect(r.pieces.toSet(), r.targets.toSet());
      }
    });

    test('only matching shapes are accepted; completes after all placed', () {
      final r = ShapeRound(
        [ShapeKind.circle, ShapeKind.star, ShapeKind.heart, ShapeKind.square],
        [ShapeKind.star, ShapeKind.square, ShapeKind.circle, ShapeKind.heart],
      );
      expect(r.tryPlace(ShapeKind.star, ShapeKind.circle), isFalse);
      expect(r.mistakes, 1);
      expect(r.tryPlace(ShapeKind.triangle, ShapeKind.triangle), isFalse); // इस राउंड में नहीं
      for (final k in r.targets) {
        expect(r.tryPlace(k, k), isTrue);
      }
      expect(r.tryPlace(ShapeKind.star, ShapeKind.star), isFalse); // दोबारा नहीं
      expect(r.isComplete, isTrue);
    });
  });

  group('BreakCountdown', () {
    final t0 = DateTime(2026, 11, 28, 10);
    final c = BreakCountdown(total: const Duration(minutes: 5), startedAt: t0);

    test('remaining, progress and done', () {
      expect(c.remaining(t0), const Duration(minutes: 5));
      expect(c.progress(t0), 0);
      expect(c.remaining(t0.add(const Duration(seconds: 90))), const Duration(seconds: 210));
      expect(c.progress(t0.add(const Duration(seconds: 150))), closeTo(0.5, 1e-9));
      expect(c.isDone(t0.add(const Duration(seconds: 299))), isFalse);
      expect(c.isDone(t0.add(const Duration(seconds: 300))), isTrue);
      expect(c.remaining(t0.add(const Duration(hours: 1))), Duration.zero);
      // घड़ी पीछे चली जाए तब भी गड़बड़ नहीं।
      expect(c.remaining(t0.subtract(const Duration(seconds: 5))), const Duration(minutes: 5));
    });

    test('format rounds up seconds', () {
      expect(BreakCountdown.format(const Duration(minutes: 5)), '05:00');
      expect(BreakCountdown.format(const Duration(seconds: 299, milliseconds: 1)), '05:00');
      expect(BreakCountdown.format(const Duration(seconds: 299)), '04:59');
      expect(BreakCountdown.format(const Duration(milliseconds: 200)), '00:01');
      expect(BreakCountdown.format(Duration.zero), '00:00');
    });
  });

  test('strings: hi and en have the same keys', () {
    expect(BzStrings.keysOf('hi'), BzStrings.keysOf('en'));
    expect(BzStrings('hi').t('finish_title'), 'ब्रेक पूरा — चलिए वापस पढ़ाई पर');
    expect(BzStrings('xx').lang, 'hi');
    expect(BzStrings('en').f('slide_solved', {'n': 12}), 'Solved in 12 moves!');
  });
}
