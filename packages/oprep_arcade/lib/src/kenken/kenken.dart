import 'dart:math';

/// A cage: cells (index r*n+c), an operation and a target. Ops: '+', '×', '=' (single cell).
class Cage {
  const Cage(this.cells, this.op, this.target);
  final List<int> cells;
  final String op;
  final int target;

  String get label => op == '=' ? '$target' : '$target$op';

  bool satisfiedBy(List<int> values) {
    final v = [for (final c in cells) values[c]];
    if (v.any((x) => x == 0)) return false;
    return switch (op) {
      '+' => v.reduce((a, b) => a + b) == target,
      '×' => v.reduce((a, b) => a * b) == target,
      _ => v.first == target,
    };
  }
}

/// A KenKen-style puzzle ("गणित-सुडोकू" / Math Grid). Every row and column holds 1..n once;
/// every cage's cells combine (+ or ×) to its target. Generated puzzles have ONE solution.
class KenKenPuzzle {
  KenKenPuzzle(this.n, this.solution, this.cages) : _cageOf = List.filled(n * n, -1) {
    for (var i = 0; i < cages.length; i++) {
      for (final c in cages[i].cells) {
        _cageOf[c] = i;
      }
    }
  }

  final int n;
  final List<int> solution;
  final List<Cage> cages;
  final List<int> _cageOf;

  int cageIndexOf(int cell) => _cageOf[cell];
  Cage cageOf(int cell) => cages[_cageOf[cell]];

  /// The cell that carries the cage label (top-most, then left-most).
  bool isLabelCell(int cell) => cageOf(cell).cells.reduce(min) == cell;

  /// Cells in conflict: duplicate in row/column, or in a filled cage that misses its target.
  Set<int> conflicts(List<int> values) {
    final bad = <int>{};
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final i = r * n + c;
        final v = values[i];
        if (v == 0) continue;
        for (var k = 0; k < n; k++) {
          if (k != c && values[r * n + k] == v) bad.add(i);
          if (k != r && values[k * n + c] == v) bad.add(i);
        }
      }
    }
    for (final cage in cages) {
      if (cage.cells.every((c) => values[c] != 0) && !cage.satisfiedBy(values)) bad.addAll(cage.cells);
    }
    return bad;
  }

  bool isSolved(List<int> values) {
    for (var i = 0; i < n * n; i++) {
      if (values[i] != solution[i]) return false;
    }
    return true;
  }
}

class KenKen {
  KenKen._();

  /// Latin square from a cyclic base with shuffled rows, columns and symbols.
  static List<int> latin(int n, Random rnd) {
    final rows = List.generate(n, (i) => i)..shuffle(rnd);
    final cols = List.generate(n, (i) => i)..shuffle(rnd);
    final sym = List.generate(n, (i) => i + 1)..shuffle(rnd);
    return [
      for (var r = 0; r < n; r++)
        for (var c = 0; c < n; c++) sym[(rows[r] + cols[c]) % n],
    ];
  }

  static List<Cage> cages(int n, List<int> sol, Random rnd) {
    final owner = List.filled(n * n, -1);
    final order = List.generate(n * n, (i) => i)..shuffle(rnd);
    final groups = <List<int>>[];
    int wantSize() {
      final x = rnd.nextDouble();
      if (n <= 4) return x < 0.12 ? 1 : (x < 0.62 ? 2 : 3);
      return x < 0.08 ? 1 : (x < 0.55 ? 2 : (x < 0.9 ? 3 : 4));
    }

    for (final start in order) {
      if (owner[start] != -1) continue;
      final g = [start];
      owner[start] = groups.length;
      final size = wantSize();
      while (g.length < size) {
        final opts = <int>[];
        for (final c in g) {
          final r = c ~/ n, k = c % n;
          for (final (dr, dk) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
            final rr = r + dr, kk = k + dk;
            if (rr < 0 || kk < 0 || rr >= n || kk >= n) continue;
            final j = rr * n + kk;
            if (owner[j] == -1 && !opts.contains(j)) opts.add(j);
          }
        }
        if (opts.isEmpty) break;
        final j = opts[rnd.nextInt(opts.length)];
        owner[j] = groups.length;
        g.add(j);
      }
      groups.add(g);
    }
    return [
      for (final g in groups)
        if (g.length == 1)
          Cage(g, '=', sol[g.first])
        else if (rnd.nextBool() && g.map((c) => sol[c]).reduce((a, b) => a * b) <= 400)
          Cage(g..sort(), '×', g.map((c) => sol[c]).reduce((a, b) => a * b))
        else
          Cage(g..sort(), '+', g.map((c) => sol[c]).reduce((a, b) => a + b)),
    ];
  }

  /// Counts solutions up to [limit] (2 is enough to prove uniqueness).
  static int countSolutions(int n, List<Cage> cages, {int limit = 2}) {
    final cageOf = List.filled(n * n, 0);
    for (var i = 0; i < cages.length; i++) {
      for (final c in cages[i].cells) {
        cageOf[c] = i;
      }
    }
    final values = List.filled(n * n, 0);
    final rowMask = List.filled(n, 0), colMask = List.filled(n, 0);
    var count = 0;

    bool cageOk(int ci, int cell, int v) {
      final cage = cages[ci];
      var k = 0, acc = cage.op == '×' ? 1 : 0;
      for (final c in cage.cells) {
        final x = c == cell ? v : values[c];
        if (x == 0) {
          k++;
        } else {
          acc = cage.op == '×' ? acc * x : acc + x;
        }
      }
      switch (cage.op) {
        case '=':
          return v == cage.target;
        case '+':
          final rem = cage.target - acc;
          return k == 0 ? rem == 0 : (rem >= k && rem <= k * n);
        default:
          if (cage.target % acc != 0) return false;
          final rem = cage.target ~/ acc;
          if (k == 0) return rem == 1;
          var maxP = 1;
          for (var i = 0; i < k; i++) {
            maxP *= n;
          }
          return rem <= maxP;
      }
    }

    void search() {
      if (count >= limit) return;
      var best = -1, bestCount = 99, bestCands = 0;
      for (var i = 0; i < n * n; i++) {
        if (values[i] != 0) continue;
        final r = i ~/ n, c = i % n;
        var cands = 0, cnt = 0;
        for (var v = 1; v <= n; v++) {
          final bit = 1 << v;
          if (rowMask[r] & bit != 0 || colMask[c] & bit != 0) continue;
          if (!cageOk(cageOf[i], i, v)) continue;
          cands |= bit;
          cnt++;
        }
        if (cnt == 0) return;
        if (cnt < bestCount) {
          best = i;
          bestCount = cnt;
          bestCands = cands;
          if (cnt == 1) break;
        }
      }
      if (best == -1) {
        count++;
        return;
      }
      final r = best ~/ n, c = best % n;
      for (var v = 1; v <= n; v++) {
        final bit = 1 << v;
        if (bestCands & bit == 0) continue;
        values[best] = v;
        rowMask[r] |= bit;
        colMask[c] |= bit;
        search();
        values[best] = 0;
        rowMask[r] &= ~bit;
        colMask[c] &= ~bit;
        if (count >= limit) return;
      }
    }

    search();
    return count;
  }

  /// A puzzle with exactly one solution (size 4 or 6).
  static KenKenPuzzle generate(int n, Random rnd) {
    while (true) {
      final sol = latin(n, rnd);
      final cs = cages(n, sol, rnd);
      if (countSolutions(n, cs) == 1) return KenKenPuzzle(n, sol, cs);
    }
  }
}
