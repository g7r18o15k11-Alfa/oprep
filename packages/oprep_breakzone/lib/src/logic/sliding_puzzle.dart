import 'dart:math';

/// 3×3 स्लाइडिंग पहेली। `tiles[pos]` = उस जगह की टाइल (1..8), 0 = ख़ाली जगह।
/// हल: [1, 2, 3, 4, 5, 6, 7, 8, 0].
class SlidingPuzzle {
  SlidingPuzzle(List<int> tiles) : tiles = [...tiles] {
    if (!isPermutation(this.tiles)) throw ArgumentError('tiles must be a permutation of 0..8');
  }

  /// सिर्फ़ हल होने लायक़ (solvable) मिलावट, और पहले से हल नहीं।
  factory SlidingPuzzle.shuffled(Random rnd, {int minDistance = 8}) {
    while (true) {
      final t = List<int>.generate(9, (i) => i)..shuffle(rnd);
      if (!isSolvable(t)) {
        // दो (ख़ाली नहीं) टाइलें बदलने से inversion की parity पलट जाती है।
        final a = t.indexWhere((v) => v != 0);
        final b = t.indexWhere((v) => v != 0, a + 1);
        final x = t[a];
        t[a] = t[b];
        t[b] = x;
      }
      final p = SlidingPuzzle(t);
      if (!p.isSolved && p.manhattan >= minDistance) return p;
    }
  }

  static const n = 3;
  static const solved = [1, 2, 3, 4, 5, 6, 7, 8, 0];

  final List<int> tiles;
  int moves = 0;

  static bool isPermutation(List<int> t) => t.length == 9 && t.toSet().length == 9 && t.every((v) => v >= 0 && v <= 8);

  /// 3 चौड़ाई (विषम) वाले बोर्ड पर: inversions सम हों तो हल हो सकता है।
  static bool isSolvable(List<int> t) {
    final seq = t.where((v) => v != 0).toList();
    var inv = 0;
    for (var i = 0; i < seq.length; i++) {
      for (var j = i + 1; j < seq.length; j++) {
        if (seq[i] > seq[j]) inv++;
      }
    }
    return inv.isEven;
  }

  int get blank => tiles.indexOf(0);
  bool get isSolved {
    for (var i = 0; i < 9; i++) {
      if (tiles[i] != solved[i]) return false;
    }
    return true;
  }

  /// हर टाइल की अपनी सही जगह से दूरी का योग (कठिनाई का अंदाज़ा)।
  int get manhattan {
    var d = 0;
    for (var pos = 0; pos < 9; pos++) {
      final v = tiles[pos];
      if (v == 0) continue;
      final goal = v - 1;
      d += (pos ~/ n - goal ~/ n).abs() + (pos % n - goal % n).abs();
    }
    return d;
  }

  /// [pos] वाली टाइल ख़ाली जगह के ठीक बगल (ऊपर/नीचे/दाएँ/बाएँ) है?
  bool canMove(int pos) {
    if (pos < 0 || pos > 8) return false;
    final b = blank;
    if (pos == b) return false;
    final sameRow = pos ~/ n == b ~/ n && (pos % n - b % n).abs() == 1;
    final sameCol = pos % n == b % n && (pos ~/ n - b ~/ n).abs() == 1;
    return sameRow || sameCol;
  }

  /// [pos] वाली टाइल को ख़ाली जगह में खिसकाएँ। चाल गिनी जाती है।
  bool move(int pos) {
    if (!canMove(pos)) return false;
    final b = blank;
    tiles[b] = tiles[pos];
    tiles[pos] = 0;
    moves++;
    return true;
  }

  /// टाइल [value] अभी किस जगह है।
  int positionOf(int value) => tiles.indexOf(value);
}
