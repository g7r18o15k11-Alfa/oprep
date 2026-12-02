import 'dart:math';

/// आकार मिलाओ — आकारों के प्रकार।
enum ShapeKind { circle, square, triangle, star, diamond, hexagon, heart, pentagon }

/// एक राउंड: ऊपर ख़ाली खाँचे ([targets]), नीचे रंगीन टुकड़े ([pieces])।
/// हर टुकड़ा अपने जैसे खाँचे में ही बैठता है।
class ShapeRound {
  ShapeRound(this.targets, this.pieces);

  factory ShapeRound.random(Random rnd, {int count = 4}) {
    final kinds = [...ShapeKind.values]..shuffle(rnd);
    final chosen = kinds.take(count).toList();
    final targets = [...chosen]..shuffle(rnd);
    var pieces = [...chosen]..shuffle(rnd);
    // टुकड़े ठीक नीचे-नीचे न हों, वरना खेल बहुत आसान।
    var guard = 0;
    while (guard++ < 20 && _sameColumns(targets, pieces) > 1) {
      pieces = [...chosen]..shuffle(rnd);
    }
    return ShapeRound(targets, pieces);
  }

  static int _sameColumns(List<ShapeKind> a, List<ShapeKind> b) {
    var n = 0;
    for (var i = 0; i < a.length; i++) {
      if (a[i] == b[i]) n++;
    }
    return n;
  }

  final List<ShapeKind> targets;
  final List<ShapeKind> pieces;
  final Set<ShapeKind> placed = {};
  int mistakes = 0;

  bool isPlaced(ShapeKind k) => placed.contains(k);

  /// टुकड़ा [piece] को खाँचे [target] पर रखने की कोशिश।
  bool tryPlace(ShapeKind piece, ShapeKind target) {
    if (placed.contains(piece) || !pieces.contains(piece) || !targets.contains(target)) return false;
    if (piece != target) {
      mistakes++;
      return false;
    }
    placed.add(piece);
    return true;
  }

  bool get isComplete => placed.length == targets.length;
}
