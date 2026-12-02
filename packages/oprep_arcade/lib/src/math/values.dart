/// Exact math values (no floating point anywhere in answers).
library;

int gcd(int a, int b) {
  a = a.abs();
  b = b.abs();
  while (b != 0) {
    final t = a % b;
    a = b;
    b = t;
  }
  return a;
}

int lcm(int a, int b) => a ~/ gcd(a, b) * b;

int pow10(int p) {
  var r = 1;
  for (var i = 0; i < p; i++) {
    r *= 10;
  }
  return r;
}

/// A value shown as an answer option. Equality uses [key] (language-neutral).
sealed class MathValue {
  const MathValue();
  String get key;
  String show(String lang);
  @override
  bool operator ==(Object other) => other is MathValue && other.key == key;
  @override
  int get hashCode => key.hashCode;
  @override
  String toString() => key;
}

class IntV extends MathValue {
  const IntV(this.v);
  final int v;
  @override
  String get key => 'i$v';
  @override
  String show(String lang) => v < 0 ? '−${-v}' : '$v';
}

/// Fraction always stored in lowest terms with a positive denominator.
class FracV extends MathValue {
  factory FracV(int n, int d) {
    if (d == 0) throw ArgumentError('zero denominator');
    if (d < 0) {
      n = -n;
      d = -d;
    }
    final g = gcd(n, d);
    return FracV._(n ~/ (g == 0 ? 1 : g), d ~/ (g == 0 ? 1 : g));
  }
  const FracV._(this.n, this.d);

  /// Unsimplified value (for distractors such as "6/9").
  const FracV.raw(this.n, this.d);
  final int n;
  final int d;
  bool get isSimplest => gcd(n, d) == 1;
  @override
  String get key => 'f$n/$d';
  @override
  String show(String lang) => d == 1 ? '$n' : '$n/$d';
}

/// Decimal = scaled / 10^places, normalised (no trailing zeros).
class DecV extends MathValue {
  factory DecV(int scaled, int places) {
    while (places > 0 && scaled % 10 == 0) {
      scaled ~/= 10;
      places--;
    }
    return DecV._(scaled, places);
  }
  const DecV._(this.scaled, this.places);
  final int scaled;
  final int places;
  @override
  String get key => 'd${show('en')}';
  @override
  String show(String lang) {
    if (places == 0) return '$scaled';
    final neg = scaled < 0;
    final s = scaled.abs().toString().padLeft(places + 1, '0');
    final r = '${s.substring(0, s.length - places)}.${s.substring(s.length - places)}';
    return neg ? '−$r' : r;
  }
}

/// Quotient with remainder.
class RemV extends MathValue {
  const RemV(this.q, this.r);
  final int q;
  final int r;
  @override
  String get key => 'r$q,$r';
  @override
  String show(String lang) => lang == 'en' ? '$q R $r' : '$q शेष $r';
}

/// Signed percent change (+25% / −20%).
class PctChangeV extends MathValue {
  const PctChangeV(this.v);
  final int v;
  @override
  String get key => 'p$v';
  @override
  String show(String lang) => v >= 0 ? '+$v%' : '−${-v}%';
}

/// A fixed label such as "12½%".
class LabelV extends MathValue {
  const LabelV(this.label);
  final String label;
  @override
  String get key => 'l$label';
  @override
  String show(String lang) => label;
}
