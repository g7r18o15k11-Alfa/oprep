import '../strings.dart';

/// Percent ↔ fraction shortcut table (exact rationals; labels use ½ ⅓ ⅔).
class PercentFraction {
  const PercentFraction(this.label, this.pctNum, this.pctDen, this.num, this.den);

  /// e.g. "33⅓%"
  final String label;

  /// The percent as an exact rational pctNum/pctDen (33⅓ = 100/3).
  final int pctNum;
  final int pctDen;

  /// The equal fraction num/den.
  final int num;
  final int den;
}

const List<PercentFraction> kPercentFractions = [
  PercentFraction('50%', 50, 1, 1, 2),
  PercentFraction('33⅓%', 100, 3, 1, 3),
  PercentFraction('25%', 25, 1, 1, 4),
  PercentFraction('20%', 20, 1, 1, 5),
  PercentFraction('16⅔%', 50, 3, 1, 6),
  PercentFraction('12½%', 25, 2, 1, 8),
  PercentFraction('11⅑%', 100, 9, 1, 9),
  PercentFraction('10%', 10, 1, 1, 10),
  PercentFraction('8⅓%', 25, 3, 1, 12),
  PercentFraction('6¼%', 25, 4, 1, 16),
  PercentFraction('5%', 5, 1, 1, 20),
  PercentFraction('4%', 4, 1, 1, 25),
  PercentFraction('66⅔%', 200, 3, 2, 3),
  PercentFraction('75%', 75, 1, 3, 4),
  PercentFraction('37½%', 75, 2, 3, 8),
  PercentFraction('62½%', 125, 2, 5, 8),
  PercentFraction('87½%', 175, 2, 7, 8),
  PercentFraction('40%', 40, 1, 2, 5),
  PercentFraction('60%', 60, 1, 3, 5),
  PercentFraction('83⅓%', 250, 3, 5, 6),
];

/// A trick applied to one input: the result computed BY THE TRICK (not by direct
/// multiplication) plus its written steps. Property tests compare [result] with a×b.
class TrickRun {
  const TrickRun(this.result, this._steps);
  final int result;
  final String Function(String lang) _steps;
  String steps(String lang) => _steps(lang);
}

/// Exam tricks (SSC / Railway / Bihar Police). Each is implemented the way a student does it.
class Tricks {
  Tricks._();

  static const ids = ['t11', 't5', 't25', 'tsq5', 'tnear', 'tpct'];

  /// ×11: write the outer digits, put sums of neighbouring digits between them, carry left.
  /// 2- and 3-digit numbers (any n ≥ 10 actually works).
  static TrickRun times11(int n) {
    final d = n.toString().split('').map(int.parse).toList();
    // columns from the right: last digit, then pair sums, then first digit
    final cols = <int>[d.last];
    for (var i = d.length - 1; i > 0; i--) {
      cols.add(d[i] + d[i - 1]);
    }
    cols.add(d.first);
    final outDigits = <int>[];
    var carry = 0;
    for (final c in cols) {
      final v = c + carry;
      outDigits.add(v % 10);
      carry = v ~/ 10;
    }
    if (carry > 0) outDigits.add(carry);
    final result = int.parse(outDigits.reversed.join());
    final mids = [for (var i = 0; i < d.length - 1; i++) '${d[i]}+${d[i + 1]}'];
    return TrickRun(result, (lang) {
      final s = ArcadeStrings(lang);
      return s.f('tr.11steps', {'n': n, 'a': d.first, 'm': mids.join(', '), 'b': d.last, 'r': result});
    });
  }

  /// ×5 = ×10 ÷ 2: halve the number; even → add 0, odd → (n−1)/2 then 5.
  static TrickRun times5(int n) {
    final half = n ~/ 2;
    final result = n.isEven ? half * 10 : half * 10 + 5;
    return TrickRun(result, (lang) {
      final s = ArcadeStrings(lang);
      return n.isEven ? s.f('tr.5even', {'n': n, 'h': half, 'r': result}) : s.f('tr.5odd', {'n': n, 'h': half, 'r': result});
    });
  }

  /// ×25 = ×100 ÷ 4: n ÷ 4 = q rem r → q hundreds + r × 25.
  static TrickRun times25(int n) {
    final q = n ~/ 4, r = n % 4;
    final result = q * 100 + r * 25;
    return TrickRun(result, (lang) {
      final s = ArcadeStrings(lang);
      return r == 0 ? s.f('tr.25exact', {'n': n, 'q': q, 'r': result}) : s.f('tr.25rem', {'n': n, 'q': q, 'm': r, 'x': r * 25, 'r': result});
    });
  }

  /// (10a+5)² = a×(a+1) followed by 25.
  static TrickRun squareEnding5(int n) {
    if (n % 10 != 5) throw ArgumentError('needs a number ending in 5');
    final a = n ~/ 10;
    final result = a * (a + 1) * 100 + 25;
    return TrickRun(result, (lang) => ArcadeStrings(lang).f('tr.sq5', {'n': n, 'a': a, 'b': a + 1, 'p': a * (a + 1), 'r': result}));
  }

  /// Near base 100 (both below): deficits x=100−a, y=100−b; left = a−y, right = x×y
  /// (two digits, carry if ≥ 100). result = left×100 + x×y.
  static TrickRun nearBase(int a, int b) {
    final x = 100 - a, y = 100 - b;
    final left = a - y;
    final right = x * y;
    final result = left * 100 + right;
    return TrickRun(result, (lang) {
      final s = ArcadeStrings(lang);
      return s.f('tr.near', {'a': a, 'b': b, 'x': x, 'y': y, 'l': left, 'p': right < 10 ? '0$right' : '$right', 'r': result});
    });
  }

  /// x% of y via the equal fraction.
  static TrickRun percentShortcut(int index, int y) {
    final p = kPercentFractions[index];
    final result = y ~/ p.den * p.num;
    return TrickRun(result, (lang) => '${p.label} = ${p.num}/${p.den} → $y ÷ ${p.den} = ${y ~/ p.den} → × ${p.num} = $result');
  }
}
