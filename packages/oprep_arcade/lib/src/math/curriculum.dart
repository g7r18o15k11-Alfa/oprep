import 'dart:math';

import 'facts.dart';
import 'tricks.dart';
import 'values.dart';

/// What a level's सीखें (learn) step shows.
enum GymSheet { bonds, subBonds, tables2to20, tables21to30, divFacts, fracPct, fracDec, squaresCubes, bodmas, rule }

typedef FactGen = MathFact Function(Random rnd);

/// One rung of a track's ladder: learn → practice → test.
class GymLevel {
  const GymLevel({required this.targetSec, required this.sheet, required this.gen, this.questions = 12});

  /// Average seconds per question needed in the test (with ≥ 80% accuracy) to pass.
  final double targetSec;
  final GymSheet sheet;
  final FactGen gen;

  /// Questions per test round.
  final int questions;
}

/// A Math Gym track (operation).
class GymTrack {
  const GymTrack({required this.id, required this.color, required this.levels});

  /// add, sub, mul, div, frac, dec, pct, sqcube, mixed, tricks
  final String id;
  final int color;
  final List<GymLevel> levels;

  /// Progress / review key prefix, e.g. `gym.mul` and `gym:mul`.
  String get progressId => 'gym.$id';
}

int _r(Random rnd, int lo, int hi) => lo + rnd.nextInt(hi - lo + 1);
T _pick<T>(Random rnd, List<T> l) => l[rnd.nextInt(l.length)];
MathFact _b(Random rnd, String op, List<int> a) => MathFacts.build(op, a, rnd);

// ---------------- generators ----------------

/// जोड़ी संख्याएँ: "7 + ? = 10" — the missing part is the answer (before v0.3.2 the answer was always 10/20/100).
MathFact _addBonds(Random rnd) {
  final t = _pick(rnd, [10, 10, 20, 100]);
  final a = t == 100 ? _r(rnd, 1, 9) * 10 : _r(rnd, 1, t - 1);
  return _b(rnd, 'bond', [a, t]);
}

MathFact _add1(Random rnd) => _b(rnd, 'add', [_r(rnd, 2, 9), _r(rnd, 2, 9)]);
MathFact _add2(Random rnd) => _b(rnd, 'add', [_r(rnd, 11, 99), _r(rnd, 11, 99)]);
MathFact _add3(Random rnd) => _b(rnd, 'add', [_r(rnd, 101, 999), _r(rnd, 11, 999)]);
MathFact _add4(Random rnd) => _b(rnd, 'add', [_r(rnd, 1001, 9999), _r(rnd, 101, 999)]);

MathFact _subBonds(Random rnd) {
  final t = _pick(rnd, [10, 20]);
  return _b(rnd, 'sub', [t, _r(rnd, 1, t - 1)]);
}

MathFact _sub1(Random rnd) {
  final b = _r(rnd, 2, 9);
  final res = _r(rnd, 1, 9);
  return _b(rnd, 'sub', [b + res, b]);
}

MathFact _sub2(Random rnd) {
  final a = _r(rnd, 21, 99);
  return _b(rnd, 'sub', [a, _r(rnd, 11, a - 1)]);
}

MathFact _sub3(Random rnd) {
  final a = _r(rnd, 201, 999);
  return _b(rnd, 'sub', [a, _r(rnd, 11, a - 1)]);
}

MathFact _sub4(Random rnd) {
  final a = _r(rnd, 1001, 9999);
  return _b(rnd, 'sub', [a, _r(rnd, 101, 999)]);
}

MathFact _mulTables(Random rnd) => _b(rnd, 'mul', [_r(rnd, 2, 10), _r(rnd, 1, 10)]);
MathFact _mul1(Random rnd) => _b(rnd, 'mul', [_r(rnd, 2, 9), _r(rnd, 2, 9)]);
MathFact _mul2(Random rnd) => _b(rnd, 'mul', [rnd.nextBool() ? _r(rnd, 11, 20) : _r(rnd, 21, 99), _r(rnd, 2, 9)]);
MathFact _mul3(Random rnd) => _b(rnd, 'mul', [_r(rnd, 12, 49), _r(rnd, 11, 29)]);
MathFact _mul4(Random rnd) => rnd.nextBool() ? _b(rnd, 'mul', [_r(rnd, 21, 30), _r(rnd, 2, 10)]) : _b(rnd, 'mul', [_r(rnd, 101, 999), _r(rnd, 2, 9)]);

MathFact _divFacts(Random rnd) {
  final b = _r(rnd, 2, 10), q = _r(rnd, 1, 10);
  return _b(rnd, 'div', [b * q, b]);
}

MathFact _div1(Random rnd) {
  final b = _r(rnd, 2, 9), q = _r(rnd, 2, 12);
  return _b(rnd, 'div', [b * q, b]);
}

MathFact _div2(Random rnd) {
  final b = _r(rnd, 2, 9);
  final q = _r(rnd, (20 + b - 1) ~/ b, 99 ~/ b);
  return _b(rnd, 'div', [b * q, b]);
}

MathFact _div3(Random rnd) {
  final b = _r(rnd, 2, 9);
  final q = _r(rnd, (100 + b - 1) ~/ b, 999 ~/ b);
  return _b(rnd, 'div', [b * q, b]);
}

MathFact _divRem(Random rnd) {
  final b = _r(rnd, 3, 9);
  final q = _r(rnd, 3, 12);
  final r = _r(rnd, 1, b - 1);
  return _b(rnd, 'divr', [b * q + r, b]);
}

MathFact _pctTable(Random rnd) => _b(rnd, rnd.nextBool() ? 'f2p' : 'p2f', [rnd.nextInt(kPercentFractions.length)]);

MathFact _fracSame(Random rnd) {
  final d = _r(rnd, 3, 12);
  if (rnd.nextBool()) {
    final n1 = _r(rnd, 1, d - 2);
    final n2 = _r(rnd, 1, d - 1 - n1);
    return _b(rnd, 'fadd', [n1, d, n2, d]);
  }
  final n1 = _r(rnd, 2, d - 1);
  return _b(rnd, 'fsub', [n1, d, _r(rnd, 1, n1 - 1), d]);
}

MathFact _fracDiff(Random rnd) {
  const dens = [2, 3, 4, 5, 6, 8, 10, 12];
  while (true) {
    final d1 = _pick(rnd, dens), d2 = _pick(rnd, dens);
    if (d1 == d2) continue;
    final n1 = _r(rnd, 1, d1 - 1), n2 = _r(rnd, 1, d2 - 1);
    if (gcd(n1, d1) != 1 || gcd(n2, d2) != 1) continue;
    if (rnd.nextBool()) return _b(rnd, 'fadd', [n1, d1, n2, d2]);
    if (n1 * d2 > n2 * d1) return _b(rnd, 'fsub', [n1, d1, n2, d2]);
  }
}

MathFact _fracSimp(Random rnd) {
  while (true) {
    final q = _r(rnd, 2, 12), p = _r(rnd, 1, q - 1);
    if (gcd(p, q) != 1) continue;
    final k = _r(rnd, 2, 9);
    return _b(rnd, 'fsimp', [p * k, q * k]);
  }
}

MathFact _fracOf(Random rnd) {
  while (true) {
    final d = _r(rnd, 2, 12), n = _r(rnd, 1, d - 1);
    if (gcd(n, d) != 1) continue;
    return _b(rnd, 'fof', [n, d, d * _r(rnd, 2, 20)]);
  }
}

MathFact _decTable(Random rnd) => _b(rnd, 'f2d', [rnd.nextInt(kDecimalFractions.length)]);
MathFact _dec1(Random rnd) => _b(rnd, 'dadd', [_r(rnd, 11, 99), _r(rnd, 11, 99), 1]);
MathFact _dec2(Random rnd) {
  final x = _r(rnd, 150, 999);
  return _b(rnd, 'dsub', [x, _r(rnd, 101, x - 1), 2]);
}

MathFact _dec3(Random rnd) => _b(rnd, 'dmuli', [_r(rnd, 11, 99), 1, _r(rnd, 2, 9)]);
MathFact _dec4(Random rnd) => _b(rnd, 'dmul', [_r(rnd, 2, 12), 1, _r(rnd, 2, 9), _r(rnd, 1, 2)]);

MathFact _pct1(Random rnd) => _b(rnd, 'pof', [
  _pick(rnd, [10, 25, 50]),
  _r(rnd, 1, 25) * 20,
]);
MathFact _pct2(Random rnd) => _b(rnd, 'pof', [_r(rnd, 1, 19) * 5, _r(rnd, 1, 25) * 20]);
MathFact _pctChange(Random rnd) {
  const bases = [20, 40, 50, 80, 100, 120, 150, 200, 250, 300, 400, 500];
  const changes = [5, 10, 15, 20, 25, 30, 40, 50, 60, 75, 100, -5, -10, -20, -25, -30, -40, -50, -60, -75];
  while (true) {
    final a = _pick(rnd, bases), p = _pick(rnd, changes);
    if ((a * p) % 100 != 0) continue;
    return _b(rnd, 'pchg', [a, a + a * p ~/ 100]);
  }
}

MathFact _pctReverse(Random rnd) {
  while (true) {
    final x = _pick(rnd, [5, 10, 20, 25, 40, 50, 75]);
    final z = _r(rnd, 2, 80) * 10;
    if ((x * z) % 100 != 0) continue;
    return _b(rnd, 'prev', [x, x * z ~/ 100]);
  }
}

MathFact _sqLearn(Random rnd) => rnd.nextInt(3) == 0 ? _b(rnd, 'cube', [_r(rnd, 1, 10)]) : _b(rnd, 'sq', [_r(rnd, 1, 20)]);
MathFact _sq2(Random rnd) => _b(rnd, 'sq', [_r(rnd, 11, 30)]);
MathFact _cube(Random rnd) => _b(rnd, 'cube', [_r(rnd, 2, 15)]);
MathFact _sqrt(Random rnd) {
  final n = _r(rnd, 4, 30);
  return _b(rnd, 'sqrt', [n * n]);
}

MathFact _roots(Random rnd) {
  if (rnd.nextBool()) {
    final n = _r(rnd, 2, 30);
    return _b(rnd, 'cbrt', [n * n * n]);
  }
  return _b(rnd, 'sq', [_r(rnd, 31, 50)]);
}

MathFact _bodLearn(Random rnd) => _b(rnd, 'bod1', [_r(rnd, 1, 9), _r(rnd, 2, 9), _r(rnd, 2, 9)]);
MathFact _bod1(Random rnd) => _b(rnd, 'bod1', [_r(rnd, 5, 30), _r(rnd, 2, 9), _r(rnd, 2, 9)]);
MathFact _bod2(Random rnd) {
  if (rnd.nextBool()) return _b(rnd, 'bod2', [_r(rnd, 2, 15), _r(rnd, 2, 15), _r(rnd, 2, 9)]);
  final c = _r(rnd, 2, 9), q = _r(rnd, 2, 9);
  return _b(rnd, 'bod3', [_r(rnd, q, 40), c * q, c]);
}

MathFact _bod3(Random rnd) {
  while (true) {
    final a = _r(rnd, 3, 12), b = _r(rnd, 3, 12), c = _r(rnd, 2, 9), d = _r(rnd, 2, 9);
    if (a * b >= c * d) return _b(rnd, 'bod4', [a, b, c, d]);
  }
}

MathFact _bod4(Random rnd) {
  final c = _r(rnd, 1, 9);
  return _b(rnd, 'bod5', [_r(rnd, 2, 30), c + _r(rnd, 1, 9), c, _r(rnd, 2, 9)]);
}

MathFact _t11(Random rnd) => _b(rnd, 't11', [rnd.nextInt(3) == 0 ? _r(rnd, 101, 999) : _r(rnd, 12, 99)]);
MathFact _t5(Random rnd) => _b(rnd, 't5', [_r(rnd, 12, 998)]);
MathFact _t25(Random rnd) => _b(rnd, 't25', [_r(rnd, 4, 96)]);
MathFact _tsq5(Random rnd) => _b(rnd, 'tsq5', [_r(rnd, 1, 11) * 10 + 5]);
MathFact _tnear(Random rnd) => _b(rnd, 'tnear', [_r(rnd, 88, 99), _r(rnd, 88, 99)]);
MathFact _tpct(Random rnd) {
  final i = rnd.nextInt(kPercentFractions.length);
  final p = kPercentFractions[i];
  return _b(rnd, 'tpct', [i, p.den * _r(rnd, 2, 30)]);
}

/// THE curriculum. Targets are seconds per question in the level test.
final List<GymTrack> kGymTracks = [
  GymTrack(
    id: 'add',
    color: 0xFF4ADE80,
    levels: [
      GymLevel(targetSec: 4, sheet: GymSheet.bonds, gen: _addBonds),
      GymLevel(targetSec: 4, sheet: GymSheet.rule, gen: _add1),
      GymLevel(targetSec: 8, sheet: GymSheet.rule, gen: _add2),
      GymLevel(targetSec: 12, sheet: GymSheet.rule, gen: _add3, questions: 10),
      GymLevel(targetSec: 16, sheet: GymSheet.rule, gen: _add4, questions: 10),
    ],
  ),
  GymTrack(
    id: 'sub',
    color: 0xFF7AB8FF,
    levels: [
      GymLevel(targetSec: 4, sheet: GymSheet.subBonds, gen: _subBonds),
      GymLevel(targetSec: 4, sheet: GymSheet.rule, gen: _sub1),
      GymLevel(targetSec: 8, sheet: GymSheet.rule, gen: _sub2),
      GymLevel(targetSec: 12, sheet: GymSheet.rule, gen: _sub3, questions: 10),
      GymLevel(targetSec: 16, sheet: GymSheet.rule, gen: _sub4, questions: 10),
    ],
  ),
  GymTrack(
    id: 'mul',
    color: 0xFFC9F24D,
    levels: [
      GymLevel(targetSec: 4, sheet: GymSheet.tables2to20, gen: _mulTables),
      GymLevel(targetSec: 4, sheet: GymSheet.rule, gen: _mul1),
      GymLevel(targetSec: 8, sheet: GymSheet.rule, gen: _mul2),
      GymLevel(targetSec: 18, sheet: GymSheet.rule, gen: _mul3, questions: 10),
      GymLevel(targetSec: 12, sheet: GymSheet.tables21to30, gen: _mul4, questions: 10),
    ],
  ),
  GymTrack(
    id: 'div',
    color: 0xFFFFB36B,
    levels: [
      GymLevel(targetSec: 4, sheet: GymSheet.divFacts, gen: _divFacts),
      GymLevel(targetSec: 5, sheet: GymSheet.rule, gen: _div1),
      GymLevel(targetSec: 8, sheet: GymSheet.rule, gen: _div2),
      GymLevel(targetSec: 12, sheet: GymSheet.rule, gen: _div3, questions: 10),
      GymLevel(targetSec: 10, sheet: GymSheet.rule, gen: _divRem, questions: 10),
    ],
  ),
  GymTrack(
    id: 'frac',
    color: 0xFFFF8FC7,
    levels: [
      GymLevel(targetSec: 6, sheet: GymSheet.fracPct, gen: _pctTable),
      GymLevel(targetSec: 8, sheet: GymSheet.rule, gen: _fracSame),
      GymLevel(targetSec: 15, sheet: GymSheet.rule, gen: _fracDiff, questions: 10),
      GymLevel(targetSec: 8, sheet: GymSheet.rule, gen: _fracSimp),
      GymLevel(targetSec: 9, sheet: GymSheet.rule, gen: _fracOf),
    ],
  ),
  GymTrack(
    id: 'dec',
    color: 0xFF5EEAD4,
    levels: [
      GymLevel(targetSec: 6, sheet: GymSheet.fracDec, gen: _decTable),
      GymLevel(targetSec: 8, sheet: GymSheet.rule, gen: _dec1),
      GymLevel(targetSec: 10, sheet: GymSheet.rule, gen: _dec2),
      GymLevel(targetSec: 10, sheet: GymSheet.rule, gen: _dec3),
      GymLevel(targetSec: 12, sheet: GymSheet.rule, gen: _dec4, questions: 10),
    ],
  ),
  GymTrack(
    id: 'pct',
    color: 0xFFFACC15,
    levels: [
      GymLevel(targetSec: 6, sheet: GymSheet.fracPct, gen: _pctTable),
      GymLevel(targetSec: 6, sheet: GymSheet.rule, gen: _pct1),
      GymLevel(targetSec: 10, sheet: GymSheet.rule, gen: _pct2),
      GymLevel(targetSec: 14, sheet: GymSheet.rule, gen: _pctChange, questions: 10),
      GymLevel(targetSec: 14, sheet: GymSheet.rule, gen: _pctReverse, questions: 10),
    ],
  ),
  GymTrack(
    id: 'sqcube',
    color: 0xFFB394FF,
    levels: [
      GymLevel(targetSec: 4, sheet: GymSheet.squaresCubes, gen: _sqLearn),
      GymLevel(targetSec: 6, sheet: GymSheet.rule, gen: _sq2),
      GymLevel(targetSec: 7, sheet: GymSheet.squaresCubes, gen: _cube),
      GymLevel(targetSec: 6, sheet: GymSheet.squaresCubes, gen: _sqrt),
      GymLevel(targetSec: 9, sheet: GymSheet.rule, gen: _roots),
    ],
  ),
  GymTrack(
    id: 'mixed',
    color: 0xFFF87171,
    levels: [
      GymLevel(targetSec: 8, sheet: GymSheet.bodmas, gen: _bodLearn),
      GymLevel(targetSec: 9, sheet: GymSheet.rule, gen: _bod1),
      GymLevel(targetSec: 11, sheet: GymSheet.rule, gen: _bod2),
      GymLevel(targetSec: 15, sheet: GymSheet.rule, gen: _bod3, questions: 10),
      GymLevel(targetSec: 15, sheet: GymSheet.rule, gen: _bod4, questions: 10),
    ],
  ),
  GymTrack(
    id: 'tricks',
    color: 0xFFF5C451,
    levels: [
      GymLevel(targetSec: 8, sheet: GymSheet.rule, gen: _t11, questions: 10),
      GymLevel(targetSec: 7, sheet: GymSheet.rule, gen: _t5, questions: 10),
      GymLevel(targetSec: 8, sheet: GymSheet.rule, gen: _t25, questions: 10),
      GymLevel(targetSec: 7, sheet: GymSheet.rule, gen: _tsq5, questions: 10),
      GymLevel(targetSec: 12, sheet: GymSheet.rule, gen: _tnear, questions: 10),
      GymLevel(targetSec: 10, sheet: GymSheet.rule, gen: _tpct, questions: 10),
    ],
  ),
];

GymTrack gymTrack(String id) => kGymTracks.firstWhere((t) => t.id == id);

/// Facts shown on a learn sheet (also used for flashcards and the self-check).
List<MathFact> sheetFacts(GymSheet sheet, Random rnd, {int page = 0}) {
  MathFact b(String op, List<int> a) => MathFacts.build(op, a, rnd);
  switch (sheet) {
    case GymSheet.bonds:
      return [
        for (var a = 1; a <= 9; a++) b('add', [a, 10 - a]),
        for (var a = 11; a <= 19; a++) b('add', [a, 20 - a]),
      ];
    case GymSheet.subBonds:
      return [
        for (var a = 1; a <= 9; a++) b('sub', [10, a]),
        for (var a = 11; a <= 19; a++) b('sub', [20, a]),
      ];
    case GymSheet.tables2to20:
    case GymSheet.tables21to30:
      final first = sheet == GymSheet.tables2to20 ? 2 : 21;
      final t = first + page;
      return [
        for (var k = 1; k <= 10; k++) b('mul', [t, k]),
      ];
    case GymSheet.divFacts:
      final t = 2 + page;
      return [
        for (var k = 1; k <= 10; k++) b('div', [t * k, t]),
      ];
    case GymSheet.fracPct:
      return [
        for (var i = 0; i < kPercentFractions.length; i++) b('p2f', [i]),
      ];
    case GymSheet.fracDec:
      return [
        for (var i = 0; i < kDecimalFractions.length; i++) b('f2d', [i]),
      ];
    case GymSheet.squaresCubes:
      return page == 0
          ? [
              for (var n = 1; n <= 30; n++) b('sq', [n]),
            ]
          : [
              for (var n = 1; n <= 30; n++) b('cube', [n]),
            ];
    case GymSheet.bodmas:
      return [
        b('bod1', [2, 3, 4]),
        b('bod2', [2, 3, 4]),
        b('bod3', [20, 12, 4]),
        b('bod4', [6, 7, 4, 5]),
        b('bod5', [5, 9, 3, 4]),
        b('bod1', [9, 2, 5]),
      ];
    case GymSheet.rule:
      return const [];
  }
}

/// Number of pages a sheet has (tables: one page per table).
int sheetPages(GymSheet sheet) => switch (sheet) {
  GymSheet.tables2to20 => 19,
  GymSheet.tables21to30 => 10,
  GymSheet.divFacts => 9,
  GymSheet.squaresCubes => 2,
  _ => 1,
};
