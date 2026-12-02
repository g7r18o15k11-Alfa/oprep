import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

void main() {
  for (final n in [4, 6]) {
    test('$n×$n puzzles: valid Latin square, cages match, exactly one solution', () {
      for (var seed = 0; seed < 60; seed++) {
        final p = KenKen.generate(n, Random(seed));
        // Latin square
        for (var r = 0; r < n; r++) {
          expect({for (var c = 0; c < n; c++) p.solution[r * n + c]}, {for (var v = 1; v <= n; v++) v});
          expect({for (var c = 0; c < n; c++) p.solution[c * n + r]}, {for (var v = 1; v <= n; v++) v});
        }
        // every cell in exactly one cage; only + × =; cages satisfied by the solution
        final seen = <int>{};
        for (final cage in p.cages) {
          expect(['+', '×', '='], contains(cage.op));
          expect(cage.op == '=' ? cage.cells.length == 1 : cage.cells.length >= 2, isTrue);
          for (final c in cage.cells) {
            expect(seen.add(c), isTrue);
          }
          expect(cage.satisfiedBy(p.solution), isTrue);
        }
        expect(seen.length, n * n);
        // UNIQUE
        expect(KenKen.countSolutions(n, p.cages, limit: 3), 1, reason: 'seed $seed');
        expect(p.conflicts(p.solution), isEmpty);
        expect(p.isSolved(p.solution), isTrue);
      }
    });
  }

  test('solver detects multiple solutions', () {
    // 2 cages of the whole rows with + only → many solutions
    final cages = [
      const Cage([0, 1, 2, 3], '+', 10),
      const Cage([4, 5, 6, 7], '+', 10),
      const Cage([8, 9, 10, 11], '+', 10),
      const Cage([12, 13, 14, 15], '+', 10),
    ];
    expect(KenKen.countSolutions(4, cages), 2);
  });

  test('conflict highlighting: row/column duplicates and wrong cage totals', () {
    final p = KenKen.generate(4, Random(9));
    final v = List.filled(16, 0);
    v[0] = 1;
    v[1] = 1;
    expect(p.conflicts(v), containsAll([0, 1]));
    final w = List.filled(16, 0);
    w[0] = 2;
    w[4] = 2;
    expect(p.conflicts(w), containsAll([0, 4]));
    // fill one multi-cell cage with wrong numbers (if they also avoid duplicates)
    final cage = p.cages.firstWhere((c) => c.cells.length >= 2);
    final x = List.filled(16, 0);
    for (final c in cage.cells) {
      x[c] = p.solution[c] == 4 ? 3 : 4;
    }
    if (!cage.satisfiedBy(x)) expect(p.conflicts(x), containsAll(cage.cells));
  });
}
