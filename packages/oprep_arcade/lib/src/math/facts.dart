import 'dart:math';

import '../core/models.dart';
import '../strings.dart';
import 'tricks.dart';
import 'values.dart';

/// One math fact/question with 4 options and a step hint. Built only from (op, args), so it
/// can be rebuilt from its [key] for the spaced-review queue.
class MathFact {
  MathFact._(this.op, this.args, this.answer, this.options, this.answerIndex);

  final String op;
  final List<int> args;
  final MathValue answer;
  final List<MathValue> options;
  final int answerIndex;

  /// e.g. `mul|7|8` (prefix `gym:` in the review queue).
  String get key => '$op|${args.join('|')}';

  String prompt(String lang) => MathFacts.prompt(op, args, lang);

  /// The prompt as a full question; prompts that already hold a blank (`5 + ? = 10`) stay as they are.
  String question(String lang) {
    final p = prompt(lang);
    return p.contains('?') ? p : '$p = ?';
  }

  String hint(String lang) => MathFacts.hint(op, args, lang);

  ArcadeQuestion toQuestion(String lang) => ArcadeQuestion(
    text: question(lang),
    options: [for (final o in options) o.show(lang)],
    answerIndex: answerIndex,
    explanation: hint(lang),
    id: 'gym:$key',
  );
}

/// Fractions with terminating decimals (for the decimal track's learn sheet).
const List<(int, int)> kDecimalFractions = [
  (1, 2), (1, 4), (3, 4), (1, 5), (2, 5), (3, 5), (4, 5), (1, 8), (3, 8), (5, 8), (7, 8), //
  (1, 10), (3, 10), (1, 20), (3, 20), (1, 25), (1, 40), (1, 50), (1, 16), (1, 100),
];

/// Exact decimal of n/d (d must have only 2 and 5 as prime factors).
DecV decimalOf(int n, int d) {
  var places = 0;
  var den = d;
  var num = n;
  while (den != 1) {
    if (den % 2 == 0) {
      den ~/= 2;
      num *= 5;
    } else if (den % 5 == 0) {
      den ~/= 5;
      num *= 2;
    } else {
      throw ArgumentError('non-terminating: $n/$d');
    }
    places++;
  }
  return DecV(num, places);
}

String _n(int v) => v < 0 ? '−${-v}' : '$v';
String _d(int scaled, int places) => DecV(scaled, places).show('en');

/// Builders, solvers, prompts and hints for every op.
///
/// Ops: add, sub, mul, div (exact), divr (remainder), fadd, fsub, fsimp, fof, dadd, dsub,
/// dmuli, dmul, pof, pchg, prev, sq, cube, sqrt, cbrt, bod1..bod5, t11, t5, t25, tsq5, tnear,
/// tpct.
class MathFacts {
  MathFacts._();

  static const ops = [
    'add', 'bond', 'sub', 'mul', 'div', 'divr', 'fadd', 'fsub', 'fsimp', 'fof', 'dadd', 'dsub', 'dmuli', 'dmul', //
    'pof', 'pchg', 'prev', 'sq', 'cube', 'sqrt', 'cbrt', 'bod1', 'bod2', 'bod3', 'bod4', 'bod5', //
    't11', 't5', 't25', 'tsq5', 'tnear', 'tpct', 'f2p', 'p2f', 'f2d',
  ];

  /// Exact answer.
  static MathValue solve(String op, List<int> a) {
    switch (op) {
      case 'add':
        return IntV(a[0] + a[1]);
      case 'bond':
        // जोड़ी संख्याएँ: a + ? = t  (v0.3.2 — the answer is the missing part, so answers vary)
        return IntV(a[1] - a[0]);
      case 'sub':
        return IntV(a[0] - a[1]);
      case 'mul':
      case 't11':
      case 't5':
      case 't25':
      case 'tnear':
        return IntV(op == 'mul' || op == 'tnear' ? a[0] * a[1] : a[0] * _trickMul(op));
      case 'div':
        if (a[0] % a[1] != 0) throw ArgumentError('div must be exact: $a');
        return IntV(a[0] ~/ a[1]);
      case 'divr':
        return RemV(a[0] ~/ a[1], a[0] % a[1]);
      case 'fadd':
        return FracV(a[0] * a[3] + a[2] * a[1], a[1] * a[3]);
      case 'fsub':
        return FracV(a[0] * a[3] - a[2] * a[1], a[1] * a[3]);
      case 'fsimp':
        return FracV(a[0], a[1]);
      case 'fof':
        // a = [n, d, x]
        if ((a[2] * a[0]) % a[1] != 0) throw ArgumentError('fof must be exact: $a');
        return IntV(a[2] * a[0] ~/ a[1]);
      case 'dadd':
      case 'dsub':
        // a = [x, y, places] (both scaled by 10^places)
        return DecV(op == 'dadd' ? a[0] + a[1] : a[0] - a[1], a[2]);
      case 'dmuli':
        // a = [x, places, k]
        return DecV(a[0] * a[2], a[1]);
      case 'dmul':
        // a = [x, px, y, py]
        return DecV(a[0] * a[2], a[1] + a[3]);
      case 'pof':
        if ((a[0] * a[1]) % 100 != 0) throw ArgumentError('pof must be exact: $a');
        return IntV(a[0] * a[1] ~/ 100);
      case 'pchg':
        final diff = (a[1] - a[0]) * 100;
        if (diff % a[0] != 0) throw ArgumentError('pchg must be exact: $a');
        return PctChangeV(diff ~/ a[0]);
      case 'prev':
        // x% of ? = y  → ? = y*100/x
        if ((a[1] * 100) % a[0] != 0) throw ArgumentError('prev must be exact: $a');
        return IntV(a[1] * 100 ~/ a[0]);
      case 'sq':
      case 'tsq5':
        return IntV(a[0] * a[0]);
      case 'cube':
        return IntV(a[0] * a[0] * a[0]);
      case 'sqrt':
        return IntV(_isqrt(a[0]));
      case 'cbrt':
        return IntV(_icbrt(a[0]));
      case 'bod1':
        return IntV(a[0] + a[1] * a[2]);
      case 'bod2':
        return IntV((a[0] + a[1]) * a[2]);
      case 'bod3':
        return IntV(a[0] - a[1] ~/ a[2]);
      case 'bod4':
        return IntV(a[0] * a[1] - a[2] * a[3]);
      case 'bod5':
        return IntV(a[0] + (a[1] - a[2]) * a[3]);
      case 'tpct':
        final p = kPercentFractions[a[0]];
        if ((a[1] * p.num) % p.den != 0) throw ArgumentError('tpct must be exact: $a');
        return IntV(a[1] * p.num ~/ p.den);
      case 'f2p':
        return LabelV(kPercentFractions[a[0]].label);
      case 'p2f':
        return FracV(kPercentFractions[a[0]].num, kPercentFractions[a[0]].den);
      case 'f2d':
        final f = kDecimalFractions[a[0]];
        return decimalOf(f.$1, f.$2);
    }
    throw ArgumentError('unknown op $op');
  }

  static int _trickMul(String op) => switch (op) {
    't11' => 11,
    't5' => 5,
    _ => 25,
  };

  static int _isqrt(int v) {
    final r = sqrt(v).round();
    if (r * r != v) throw ArgumentError('not a perfect square: $v');
    return r;
  }

  static int _icbrt(int v) {
    final r = pow(v, 1 / 3).round();
    if (r * r * r != v) throw ArgumentError('not a perfect cube: $v');
    return r;
  }

  static String prompt(String op, List<int> a, String lang) {
    final s = ArcadeStrings(lang);
    switch (op) {
      case 'add':
        return '${a[0]} + ${a[1]}';
      case 'bond':
        return '${a[0]} + ? = ${a[1]}';
      case 'sub':
        return '${a[0]} − ${a[1]}';
      case 'mul':
      case 'tnear':
        return '${a[0]} × ${a[1]}';
      case 't11':
      case 't5':
      case 't25':
        return '${a[0]} × ${_trickMul(op)}';
      case 'div':
      case 'divr':
        return '${a[0]} ÷ ${a[1]}';
      case 'fadd':
        return '${a[0]}/${a[1]} + ${a[2]}/${a[3]}';
      case 'fsub':
        return '${a[0]}/${a[1]} − ${a[2]}/${a[3]}';
      case 'fsimp':
        return s.f('q.simplest', {'f': '${a[0]}/${a[1]}'});
      case 'fof':
        return s.f('q.of', {'p': '${a[0]}/${a[1]}', 'x': a[2]});
      case 'dadd':
        return '${_d(a[0], a[2])} + ${_d(a[1], a[2])}';
      case 'dsub':
        return '${_d(a[0], a[2])} − ${_d(a[1], a[2])}';
      case 'dmuli':
        return '${_d(a[0], a[1])} × ${a[2]}';
      case 'dmul':
        return '${_d(a[0], a[1])} × ${_d(a[2], a[3])}';
      case 'pof':
        return s.f('q.of', {'p': '${a[0]}%', 'x': a[1]});
      case 'tpct':
        return s.f('q.of', {'p': kPercentFractions[a[0]].label, 'x': a[1]});
      case 'pchg':
        return s.f('q.pchg', {'a': a[0], 'b': a[1]});
      case 'prev':
        return s.f('q.prev', {'p': '${a[0]}%', 'y': a[1]});
      case 'sq':
      case 'tsq5':
        return '${a[0]}²';
      case 'cube':
        return '${a[0]}³';
      case 'sqrt':
        return '√${a[0]}';
      case 'cbrt':
        return '³√${a[0]}';
      case 'f2p':
        return '${kPercentFractions[a[0]].num}/${kPercentFractions[a[0]].den} = ?%';
      case 'p2f':
        return kPercentFractions[a[0]].label;
      case 'f2d':
        return '${kDecimalFractions[a[0]].$1}/${kDecimalFractions[a[0]].$2}';
      case 'bod1':
        return '${a[0]} + ${a[1]} × ${a[2]}';
      case 'bod2':
        return '(${a[0]} + ${a[1]}) × ${a[2]}';
      case 'bod3':
        return '${a[0]} − ${a[1]} ÷ ${a[2]}';
      case 'bod4':
        return '${a[0]} × ${a[1]} − ${a[2]} × ${a[3]}';
      case 'bod5':
        return '${a[0]} + (${a[1]} − ${a[2]}) × ${a[3]}';
    }
    throw ArgumentError(op);
  }

  /// Step hint, e.g. "7 × 8 = 7 × (10 − 2) = 70 − 14 = 56".
  static String hint(String op, List<int> a, String lang) {
    final s = ArcadeStrings(lang);
    final ans = solve(op, a).show(lang);
    switch (op) {
      case 'bond':
        return '${a[1]} − ${a[0]} = $ans  →  ${a[0]} + $ans = ${a[1]}';
      case 'add':
        final b = a[1];
        if (b % 10 >= 6 && b > 10) {
          final up = (b ~/ 10 + 1) * 10;
          return '${a[0]} + $b = ${a[0]} + $up − ${up - b} = ${a[0] + up} − ${up - b} = $ans';
        }
        if (b >= 10) {
          final t = b - b % 10;
          return '${a[0]} + $b = ${a[0]} + $t + ${b % 10} = ${a[0] + t} + ${b % 10} = $ans';
        }
        final to10 = 10 - a[0] % 10;
        if (to10 < b && to10 != 10) {
          return '${a[0]} + $b = ${a[0]} + $to10 + ${b - to10} = ${a[0] + to10} + ${b - to10} = $ans';
        }
        return '${a[0]} + $b = $ans';
      case 'sub':
        final b = a[1];
        if (b >= 10 && b % 10 >= 6) {
          final up = (b ~/ 10 + 1) * 10;
          return '${a[0]} − $b = ${a[0]} − $up + ${up - b} = ${a[0] - up} + ${up - b} = $ans';
        }
        if (b >= 10) {
          final t = b - b % 10;
          return '${a[0]} − $b = ${a[0]} − $t − ${b % 10} = ${a[0] - t} − ${b % 10} = $ans';
        }
        return s.f('h.subcheck', {'a': a[0], 'b': b, 'r': ans});
      case 'mul':
        final x = a[0], y = a[1];
        if (x < 10 && y < 10) {
          if (y >= 6) return '$x × $y = $x × (10 − ${10 - y}) = ${x * 10} − ${x * (10 - y)} = $ans';
          if (y == 4) return '$x × 4 = $x × 2 × 2 = ${x * 2} × 2 = $ans';
          return '$x × $y = ${List.filled(y, x).join(' + ')} = $ans';
        }
        if (y < 10) {
          final t = x - x % 10;
          return '$x × $y = $t × $y + ${x % 10} × $y = ${t * y} + ${x % 10 * y} = $ans';
        }
        final t = y - y % 10;
        return '$x × $y = $x × $t + $x × ${y % 10} = ${x * t} + ${x * (y % 10)} = $ans';
      case 'div':
        return s.f('h.div', {'b': a[1], 'q': ans, 'a': a[0]});
      case 'divr':
        final q = a[0] ~/ a[1];
        return '${s.f('h.divr', {'b': a[1], 'q': q, 'p': q * a[1], 'a': a[0], 'r': a[0] - q * a[1]})} → $ans';
      case 'fadd':
      case 'fsub':
        final sign = op == 'fadd' ? '+' : '−';
        final res = op == 'fadd'
            ? a[0] * (lcm(a[1], a[3]) ~/ a[1]) + a[2] * (lcm(a[1], a[3]) ~/ a[3])
            : a[0] * (lcm(a[1], a[3]) ~/ a[1]) - a[2] * (lcm(a[1], a[3]) ~/ a[3]);
        if (a[1] == a[3]) {
          final raw = '${op == 'fadd' ? a[0] + a[2] : a[0] - a[2]}/${a[1]}';
          return '(${a[0]} $sign ${a[2]})/${a[1]} = ${raw == ans ? ans : '$raw = $ans'}';
        }
        final l = lcm(a[1], a[3]);
        final tail = '$res/$l' == ans ? ans : '$res/$l = $ans';
        return '${s.f('h.lcm', {'l': l})} ${a[0] * (l ~/ a[1])}/$l $sign ${a[2] * (l ~/ a[3])}/$l = $tail';
      case 'fsimp':
        final g = gcd(a[0], a[1]);
        return s.f('h.hcf', {'f': '${a[0]}/${a[1]}', 'g': g, 'r': '${a[0] ~/ g}/${a[1] ~/ g}'});
      case 'fof':
        return '${a[2]} ÷ ${a[1]} × ${a[0]} = ${a[2] ~/ a[1]} × ${a[0]} = $ans';
      case 'dadd':
      case 'dsub':
        return '${s.f('h.decalign', {'p': a[2]})} → $ans';
      case 'dmuli':
        return '${a[0]} × ${a[2]} = ${a[0] * a[2]} → ${s.f('h.decplaces', {'p': a[1]})} → $ans';
      case 'dmul':
        return '${a[0]} × ${a[2]} = ${a[0] * a[2]} → ${s.f('h.decplaces', {'p': a[1] + a[3]})} → $ans';
      case 'pof':
        final x = a[0], y = a[1];
        if (x == 50) return '50% = 1/2 → $y ÷ 2 = $ans';
        if (x == 25) return '25% = 1/4 → $y ÷ 4 = $ans';
        if (x == 10) return '10% → $y ÷ 10 = $ans';
        if (x % 10 == 0) return '10% = ${y ~/ 10} → ${y ~/ 10} × ${x ~/ 10} = $ans';
        if (x % 5 == 0 && y % 20 == 0) {
          final ten = y ~/ 10, five = y ~/ 20;
          return '10% = $ten, 5% = $five → $ans';
        }
        return '$y × $x ÷ 100 = $ans';
      case 'tpct':
        final p = kPercentFractions[a[0]];
        return '${p.label} = ${p.num}/${p.den} → ${a[1]} ÷ ${p.den} × ${p.num} = $ans';
      case 'pchg':
        return '(${a[1]} − ${a[0]}) ÷ ${a[0]} × 100 = ${_n(a[1] - a[0])} × 100 ÷ ${a[0]} = $ans';
      case 'prev':
        return '? = ${a[1]} × 100 ÷ ${a[0]} = $ans';
      case 'sq':
        final n = a[0];
        if (n < 11) return '$n × $n = $ans';
        final t = n - n % 10, u = n % 10;
        return '($t + $u)² = ${t * t} + 2×$t×$u + ${u * u} = ${t * t} + ${2 * t * u} + ${u * u} = $ans';
      case 'cube':
        return '${a[0]} × ${a[0]} × ${a[0]} = ${a[0] * a[0]} × ${a[0]} = $ans';
      case 'sqrt':
        return '$ans × $ans = ${a[0]}';
      case 'cbrt':
        return '$ans × $ans × $ans = ${a[0]}';
      case 'bod1':
        return '${s.f('h.bodmul', {'e': '${a[1]} × ${a[2]} = ${a[1] * a[2]}'})} → ${a[0]} + ${a[1] * a[2]} = $ans';
      case 'bod2':
        return '${s.f('h.bodbr', {'e': '${a[0]} + ${a[1]} = ${a[0] + a[1]}'})} → ${a[0] + a[1]} × ${a[2]} = $ans';
      case 'bod3':
        return '${s.f('h.boddiv', {'e': '${a[1]} ÷ ${a[2]} = ${a[1] ~/ a[2]}'})} → ${a[0]} − ${a[1] ~/ a[2]} = $ans';
      case 'bod4':
        return '${s.f('h.bodmul', {'e': '${a[0] * a[1]}, ${a[2] * a[3]}'})} → ${a[0] * a[1]} − ${a[2] * a[3]} = $ans';
      case 'bod5':
        return '${s.f('h.bodbr', {'e': '${a[1]} − ${a[2]} = ${a[1] - a[2]}'})} → ${a[1] - a[2]} × ${a[3]} = ${(a[1] - a[2]) * a[3]} → ${a[0]} + ${(a[1] - a[2]) * a[3]} = $ans';
      case 'f2p':
      case 'p2f':
        final p = kPercentFractions[a[0]];
        return '${p.num}/${p.den} × 100% = ${p.num * 100}/${p.den}% = ${p.label}';
      case 'f2d':
        final f = kDecimalFractions[a[0]];
        final m = 1000 ~/ f.$2;
        return f.$2 <= 1000 && 1000 % f.$2 == 0 ? '${f.$1}/${f.$2} = ${f.$1 * m}/1000 = $ans' : '${f.$1} ÷ ${f.$2} = $ans';
      case 't11':
        return Tricks.times11(a[0]).steps(lang);
      case 't5':
        return Tricks.times5(a[0]).steps(lang);
      case 't25':
        return Tricks.times25(a[0]).steps(lang);
      case 'tsq5':
        return Tricks.squareEnding5(a[0]).steps(lang);
      case 'tnear':
        return Tricks.nearBase(a[0], a[1]).steps(lang);
    }
    return ans;
  }

  /// A fact with 4 shuffled options (answer + 3 close, unique distractors).
  static MathFact build(String op, List<int> args, Random rnd) {
    final ans = solve(op, args);
    final ds = distractors(op, args, ans, rnd);
    final opts = [ans, ...ds]..shuffle(rnd);
    return MathFact._(op, List.unmodifiable(args), ans, opts, opts.indexOf(ans));
  }

  /// Rebuilds a fact from its key (`mul|7|8`), or null if the key is invalid.
  static MathFact? fromKey(String key, Random rnd) {
    final parts = key.split('|');
    if (parts.length < 2 || !ops.contains(parts.first)) return null;
    try {
      return build(parts.first, [for (final p in parts.skip(1)) int.parse(p)], rnd);
    } catch (_) {
      return null;
    }
  }

  /// Exactly 3 unique, plausible values different from [ans].
  static List<MathValue> distractors(String op, List<int> a, MathValue ans, Random rnd) {
    final close = <MathValue>[];
    final far = <MathValue>[];
    void addInt(List<MathValue> into, int v, {bool allowNeg = false}) {
      if (v < 0 && !allowNeg) return;
      into.add(IntV(v));
    }

    if (op == 'p2f') {
      final i = a[0];
      for (final j in [i - 2, i - 1, i + 1, i + 2]) {
        if (j >= 0 && j < kPercentFractions.length) close.add(FracV(kPercentFractions[j].num, kPercentFractions[j].den));
      }
      for (final p in kPercentFractions) {
        far.add(FracV(p.num, p.den));
      }
    } else if (op == 'f2d') {
      for (final f in kDecimalFractions) {
        (f.$2 == kDecimalFractions[a[0]].$2 ? close : far).add(decimalOf(f.$1, f.$2));
      }
      final DecV dv = ans as DecV;
      close.add(DecV(dv.scaled, dv.places + 1));
    } else {
      switch (ans) {
        case IntV(:final v):
          final neg = v < 0;
          int swap(int x) {
            final s = x.abs().toString();
            if (s.length < 2) return x;
            final t = s.substring(0, s.length - 2) + s[s.length - 1] + s[s.length - 2];
            return int.parse(t) * (x < 0 ? -1 : 1);
          }

          switch (op) {
            case 'mul':
            case 't11':
            case 't5':
            case 't25':
            case 'tnear':
              final x = a[0], y = op == 'mul' || op == 'tnear' ? a[1] : _trickMul(op);
              for (final d in [x, y, -x, -y]) {
                addInt(close, v + d);
              }
              addInt(close, swap(v));
              for (final d in [10, -10, 1, -1, 2]) {
                addInt(far, v + d);
              }
            case 'sq':
            case 'tsq5':
              final n = a[0];
              addInt(close, (n + 1) * (n + 1));
              addInt(close, (n - 1) * (n - 1));
              addInt(close, v + n);
              addInt(close, v - n);
              addInt(close, swap(v));
              for (final d in [10, -10, 100]) {
                addInt(far, v + d);
              }
            case 'cube':
              final n = a[0];
              addInt(close, (n + 1) * (n + 1) * (n + 1));
              addInt(close, (n - 1) * (n - 1) * (n - 1));
              addInt(close, n * n * 3);
              addInt(close, swap(v));
              for (final d in [10, -10, n]) {
                addInt(far, v + d);
              }
            case 'sqrt':
            case 'cbrt':
            case 'div':
              for (final d in [1, -1, 2, -2]) {
                addInt(close, v + d);
              }
              if (v > 9) addInt(close, swap(v));
              for (final d in [10, -10, 3]) {
                addInt(far, v + d);
              }
            case 'bod1':
              close.add(IntV((a[0] + a[1]) * a[2])); // left-to-right mistake
              for (final d in [1, -1, a[2], -a[2]]) {
                addInt(close, v + d);
              }
              for (final d in [10, -10]) {
                addInt(far, v + d);
              }
            case 'bod2':
              close.add(IntV(a[0] + a[1] * a[2])); // forgot the brackets
              for (final d in [a[2], -a[2], 1, -1]) {
                addInt(close, v + d);
              }
              addInt(far, v + 10);
              addInt(far, v - 10);
            case 'bod3':
              if ((a[0] - a[1]) % a[2] == 0) addInt(close, (a[0] - a[1]) ~/ a[2], allowNeg: neg);
              for (final d in [1, -1, 2, -2]) {
                addInt(close, v + d, allowNeg: neg);
              }
              addInt(far, v + 10, allowNeg: neg);
            case 'bod4':
            case 'bod5':
              if (op == 'bod5') addInt(close, (a[0] + a[1] - a[2]) * a[3]);
              for (final d in [1, -1, 10, -10, 2]) {
                addInt(close, v + d);
              }
              addInt(far, swap(v));
            default:
              // add, sub, fof, pof, prev, tpct
              // common carry / borrow mistakes (v0.3.2): 47 + 38 → 75 (carry forgotten), 52 − 38 → 26 (borrow forgotten)
              if (op == 'add' && a.length == 2) addInt(close, _digitwise(a[0], a[1], (x, y) => (x + y) % 10));
              if (op == 'sub' && a.length == 2) addInt(close, _digitwise(a[0], a[1], (x, y) => (x - y).abs()));
              addInt(close, v + 10, allowNeg: neg);
              addInt(close, v - 10, allowNeg: neg);
              addInt(close, v + 1, allowNeg: neg);
              addInt(close, v - 1, allowNeg: neg);
              if (v.abs() > 9) addInt(close, swap(v), allowNeg: neg);
              if (op == 'pof' || op == 'prev' || op == 'fof' || op == 'tpct') {
                if (v % 2 == 0 && v > 2) addInt(close, v ~/ 2);
                addInt(close, v * 2);
              }
              for (final d in [2, -2, 5, -5, 20]) {
                addInt(far, v + d, allowNeg: neg);
              }
          }
        case FracV(:final n, :final d):
          if (op == 'fsimp') {
            // partly simplified (equal value, but not the simplest form)
            final g = gcd(a[0], a[1]);
            for (var k = 2; k < g; k++) {
              if (g % k == 0) close.add(FracV.raw(a[0] ~/ k, a[1] ~/ k));
            }
            if (n + 1 < d) close.add(FracV(n + 1, d));
            if (n > 1) close.add(FracV(n - 1, d));
            close.add(FracV(n, d + 1));
            if (d > n + 1) close.add(FracV(n, d - 1));
            far.add(FracV(d, n));
          } else {
            if (op == 'fadd' && a[1] != a[3]) close.add(FracV(a[0] + a[2], a[1] + a[3]));
            if (op == 'fsub' && a[1] != a[3] && a[0] - a[2] > 0 && a[1] - a[3] != 0) {
              close.add(FracV((a[0] - a[2]).abs(), (a[1] - a[3]).abs()));
            }
            close.add(FracV(n + 1, d));
            if (n > 1) close.add(FracV(n - 1, d));
            close.add(FracV(n, d + 1));
            if (d > 2) close.add(FracV(n, d - 1));
            far.add(FracV(n + 2, d));
            far.add(FracV(n, d * 2));
          }
          close.removeWhere((x) => x is FracV && (x.n <= 0 || x.d <= 0));
          far.removeWhere((x) => x is FracV && (x.n <= 0 || x.d <= 0));
          if (op != 'fsimp') {
            // never offer an equal value for a sum/difference
            bool same(MathValue x) => x is FracV && x.n * d == n * x.d;
            close.removeWhere(same);
            far.removeWhere(same);
          }
        case DecV(:final scaled, :final places):
          close.add(DecV(scaled * 10, places)); // ×10
          close.add(DecV(scaled, places + 1)); // ÷10
          close.add(DecV(scaled + 1, places));
          if (scaled > 1) close.add(DecV(scaled - 1, places));
          far.add(DecV(scaled + pow10(places), places));
          if (scaled > pow10(places)) far.add(DecV(scaled - pow10(places), places));
          far.add(DecV(scaled + 10, places));
        case RemV(:final q, :final r):
          final b = a[1];
          close.add(RemV(q + 1, r));
          if (q > 0) close.add(RemV(q - 1, r));
          if (r + 1 < b) close.add(RemV(q, r + 1));
          if (r - 1 > 0) close.add(RemV(q, r - 1));
          if (b - r != r && b - r < b) close.add(RemV(q, b - r));
          far.add(RemV(q + 2, r));
          far.add(RemV(q, 0));
        case LabelV():
          final i = a[0];
          for (final j in [i - 2, i - 1, i + 1, i + 2]) {
            if (j >= 0 && j < kPercentFractions.length) close.add(LabelV(kPercentFractions[j].label));
          }
          for (final p in kPercentFractions) {
            far.add(LabelV(p.label));
          }
        case PctChangeV(:final v):
          close.add(PctChangeV(-v)); // increase vs decrease
          close.add(PctChangeV(v + 5));
          if (v - 5 != 0) close.add(PctChangeV(v - 5));
          final diff = (a[1] - a[0]) * 100;
          if (diff % a[1] == 0) close.add(PctChangeV(diff ~/ a[1])); // divided by the new value
          far.add(PctChangeV(v + 10));
          far.add(PctChangeV(v - 10));
      }
    }
    final out = <MathValue>[];
    void take(List<MathValue> l) {
      l.shuffle(rnd);
      for (final x in l) {
        if (out.length == 3) return;
        if (x != ans && !out.contains(x)) out.add(x);
      }
    }

    take(close);
    take(far);
    var k = 1;
    while (out.length < 3) {
      // last-resort fill (never reached for normal ranges, kept for safety)
      final MathValue x = switch (ans) {
        IntV(:final v) => IntV(v + 3 * k),
        FracV(:final n, :final d) => FracV(n + 2 * k + 1, d + k),
        DecV(:final scaled, :final places) => DecV(scaled + 3 * k, places),
        RemV(:final q, :final r) => RemV(q + 2 + k, r),
        PctChangeV(:final v) => PctChangeV(v + 15 * k),
        LabelV() => LabelV(kPercentFractions[(a[0] + 3 + k) % kPercentFractions.length].label),
      };
      if (x != ans && !out.contains(x)) out.add(x);
      k++;
    }
    return out;
  }
}

/// Column-wise without carry/borrow (for "forgot the carry" distractors).
int _digitwise(int a, int b, int Function(int, int) f) {
  var x = a.abs(), y = b.abs(), out = 0, place = 1;
  while (x > 0 || y > 0) {
    out += f(x % 10, y % 10) * place;
    x ~/= 10;
    y ~/= 10;
    place *= 10;
  }
  return out;
}
