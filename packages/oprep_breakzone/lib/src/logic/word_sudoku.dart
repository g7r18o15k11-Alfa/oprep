import 'dart:math';

import '../data/word_pairs.dart';

/// 4×4 शब्द-सुडोकू।
///
/// चार "अर्थ" (4 पर्यायवाची जोड़ियाँ) हैं; हर पंक्ति, स्तंभ और 2×2 खाने में
/// हर अर्थ ठीक एक बार आना चाहिए। दिए गए खाने *शब्द* दिखाते हैं (जैसे "जल"),
/// और छात्र ख़ाली खानों में *पर्यायवाची* भरता है (जैसे "पानी") — यानी उसे
/// पता होना चाहिए कि "जल" और "पानी" एक ही अर्थ हैं।
///
/// खानों का क्रम: index = row * 4 + col. मान 0..3 = [pairs] का index, -1 = ख़ाली।
class WordSudoku {
  WordSudoku._(this.pairs, this.solution, this.given) : cells = [for (var i = 0; i < 16; i++) given[i] ? solution[i] : -1];

  /// परीक्षण के लिए: सीधे पहेली बनाएँ।
  WordSudoku.fromGrid(this.pairs, List<int> solution, List<bool> given)
      : solution = List.unmodifiable(solution),
        given = List.unmodifiable(given),
        cells = [for (var i = 0; i < 16; i++) given[i] ? solution[i] : -1];

  static const size = 4;
  static const empty = -1;

  final List<WordPair> pairs;
  final List<int> solution;
  final List<bool> given;
  final List<int> cells;

  /// [bank] से 4 जोड़ियाँ चुनकर नई पहेली। [givens] = कितने खाने पहले से भरे हों
  /// (अनोखा हल बना रहे, इसलिए असल गिनती थोड़ी ज़्यादा हो सकती है)।
  factory WordSudoku.generate(List<WordPair> bank, Random rnd, {int givens = 6}) {
    assert(bank.length >= 4);
    final pool = [...bank]..shuffle(rnd);
    final pairs = List<WordPair>.unmodifiable(pool.take(4));
    final solution = _randomSolution(rnd);

    final keep = List<bool>.filled(16, true);
    final order = List<int>.generate(16, (i) => i)..shuffle(rnd);
    var left = 16;
    for (final i in order) {
      if (left <= givens) break;
      // हर अर्थ का कम-से-कम एक "शब्द" दिखता रहे — ताकि जोड़ी सीखी जाए।
      final v = solution[i];
      final sameLeft = [for (var j = 0; j < 16; j++) if (keep[j] && j != i && solution[j] == v) j].length;
      if (sameLeft == 0) continue;
      keep[i] = false;
      final grid = [for (var j = 0; j < 16; j++) keep[j] ? solution[j] : empty];
      if (countSolutions(grid) == 1) {
        left--;
      } else {
        keep[i] = true;
      }
    }
    return WordSudoku._(pairs, List.unmodifiable(solution), List.unmodifiable(keep));
  }

  static List<int> _randomSolution(Random rnd) {
    // एक मान्य आधार-हल, फिर ऐसे बदलाव जो सुडोकू-नियम नहीं तोड़ते।
    var g = <int>[0, 1, 2, 3, 2, 3, 0, 1, 1, 0, 3, 2, 3, 2, 1, 0];
    final sym = [0, 1, 2, 3]..shuffle(rnd);
    g = [for (final v in g) sym[v]];
    List<int> swapRows(List<int> a, int r1, int r2) {
      final b = [...a];
      for (var c = 0; c < 4; c++) {
        b[r1 * 4 + c] = a[r2 * 4 + c];
        b[r2 * 4 + c] = a[r1 * 4 + c];
      }
      return b;
    }

    List<int> transpose(List<int> a) => [for (var r = 0; r < 4; r++) for (var c = 0; c < 4; c++) a[c * 4 + r]];
    for (var k = 0; k < 2; k++) {
      if (rnd.nextBool()) g = swapRows(g, 0, 1);
      if (rnd.nextBool()) g = swapRows(g, 2, 3);
      if (rnd.nextBool()) g = swapRows(swapRows(g, 0, 2), 1, 3); // पट्टियाँ बदलें
      g = transpose(g); // अगली बार स्तंभों पर यही
    }
    return g;
  }

  // ---------- नियम ----------

  static int _row(int i) => i ~/ 4;
  static int _col(int i) => i % 4;
  static int _box(int i) => (_row(i) ~/ 2) * 2 + (_col(i) ~/ 2);

  static bool _peers(int a, int b) => a != b && (_row(a) == _row(b) || _col(a) == _col(b) || _box(a) == _box(b));

  /// पूरा भरा ग्रिड सुडोकू-नियम मानता है?
  static bool isValidSolution(List<int> g) {
    if (g.length != 16 || g.any((v) => v < 0 || v > 3)) return false;
    for (var a = 0; a < 16; a++) {
      for (var b = a + 1; b < 16; b++) {
        if (_peers(a, b) && g[a] == g[b]) return false;
      }
    }
    return true;
  }

  /// कितने हल हैं ([limit] तक गिनें)।
  static int countSolutions(List<int> grid, {int limit = 2}) {
    final g = [...grid];
    var count = 0;
    void solve() {
      if (count >= limit) return;
      final i = g.indexOf(empty);
      if (i < 0) {
        count++;
        return;
      }
      for (var v = 0; v < 4; v++) {
        var ok = true;
        for (var j = 0; j < 16; j++) {
          if (_peers(i, j) && g[j] == v) {
            ok = false;
            break;
          }
        }
        if (!ok) continue;
        g[i] = v;
        solve();
        g[i] = empty;
        if (count >= limit) return;
      }
    }

    solve();
    return count;
  }

  // ---------- खेल ----------

  bool isGiven(int i) => given[i];

  /// ख़ाली/छात्र के खाने में अर्थ [v] रखें। दिए गए खाने नहीं बदलते।
  bool place(int i, int v) {
    if (given[i] || v < 0 || v > 3) return false;
    cells[i] = v;
    return true;
  }

  void clear(int i) {
    if (!given[i]) cells[i] = empty;
  }

  void reset() {
    for (var i = 0; i < 16; i++) {
      if (!given[i]) cells[i] = empty;
    }
  }

  /// वे खाने जिनका अर्थ अपनी पंक्ति/स्तंभ/खाने में दोहराया गया है।
  Set<int> conflicts() {
    final out = <int>{};
    for (var a = 0; a < 16; a++) {
      if (cells[a] == empty) continue;
      for (var b = a + 1; b < 16; b++) {
        if (cells[b] == cells[a] && _peers(a, b)) {
          out
            ..add(a)
            ..add(b);
        }
      }
    }
    return out;
  }

  bool get isFull => !cells.contains(empty);
  bool get isSolved => isFull && isValidSolution(cells);

  /// खाने में दिखने वाला पाठ: दिया गया = शब्द, भरा गया = पर्यायवाची।
  String? labelAt(int i) {
    final v = cells[i];
    if (v == empty) return null;
    return given[i] ? pairs[v].word : pairs[v].synonym;
  }
}
