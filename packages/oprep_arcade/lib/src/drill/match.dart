import 'dart:math';

/// One row of a match list: `(label, text)`, e.g. `('A', 'सांभर')`.
typedef MatchRow = (String, String);

/// A सुमेलन (match-the-following) item: List-I, List-II and the correct option's code.
///
/// Built from the app's parsed layout (`ml` / `mle`: `{s, h1, h2, l1: [[label, text]…], l2: …, t}`)
/// plus the text of the correct option (`"A-2, B-1, C-4, D-3"`, `"2 1 4 3"`, `"2143"`, …).
class MatchSpec {
  const MatchSpec({required this.l1, required this.l2, required this.answerCode, this.stem = '', this.h1, this.h2});

  final List<MatchRow> l1;
  final List<MatchRow> l2;
  final String answerCode;
  final String stem;
  final String? h1;
  final String? h2;

  /// From the app's `ml`/`mle` JSON. Null when the layout is missing or malformed.
  static MatchSpec? fromLayout(Object? ml, String answerCode) {
    if (ml is! Map) return null;
    List<MatchRow>? rows(Object? v) {
      if (v is! List || v.length < 2) return null;
      final out = <MatchRow>[];
      for (final x in v) {
        if (x is! List || x.length != 2 || x[0] is! String || x[1] is! String) return null;
        out.add((x[0] as String, x[1] as String));
      }
      return out;
    }

    final l1 = rows(ml['l1']), l2 = rows(ml['l2']);
    if (l1 == null || l2 == null || l2.length < l1.length) return null;
    String? s(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
    return MatchSpec(l1: l1, l2: l2, answerCode: answerCode, stem: s(ml['s']) ?? '', h1: s(ml['h1']), h2: s(ml['h2']));
  }

  /// List-I label → List-II label, or null when the code does not map every List-I item
  /// unambiguously (then the game falls back to the static 4-option arena).
  Map<String, String>? get mapping => deriveMatchMapping([for (final r in l1) r.$1], [for (final r in l2) r.$1], answerCode);

  /// Use the hands-on "जोड़ी मिलाओ" board only when the mapping is certain.
  bool get playable => mapping != null;

  /// Correct List-II index for every List-I row (null when not [playable]).
  List<int>? get solution {
    final m = mapping;
    if (m == null) return null;
    return [for (final r in l1) l2.indexWhere((x) => x.$1 == m[r.$1])];
  }
}

const _lbl = r'(?:[A-Za-z]{1,4}|[1-9]|[कखगघङच])';
final _pairRe = RegExp(r'(?<![A-Za-z0-9])\(?\s*(' + _lbl + r')\s*\)?\s*[-–—→:=]\s*\(?\s*(' + _lbl + r')\s*\)?(?![A-Za-z0-9])');
final _tokRe = RegExp(r'(?<![A-Za-z0-9])\(?(' + _lbl + r')\)?(?![A-Za-z0-9])');
final _digitsRe = RegExp(r'^\s*[1-9]{2,9}\s*$');
final _bareRe = RegExp(r'^[\s,;()0-9ivxIVXA-Za-zकखगघङच]+$');

/// Resolves a code token to one of [labels]: exact match first, then a unique
/// case-insensitive match. Null when absent or ambiguous.
String? _resolve(String tok, List<String> labels) {
  if (labels.contains(tok)) return tok;
  final hits = labels.where((l) => l.toLowerCase() == tok.toLowerCase()).toList();
  return hits.length == 1 ? hits.single : null;
}

/// Derives List-I → List-II from the correct option's code. Supported formats (all seen in
/// the content packs): `a-2, b-1, c-4, d-3` · `(a)-(iv) (b)-(ii) …` · `A – 3, B – 4 …` ·
/// `1-D, 2-C …` · `i-Q, ii-P, iii-R` · `1-ख, 2-घ …` · bare `1 4 2 3` / `3, 4, 1, 2` / `2143`.
/// Returns null unless every List-I label maps to a distinct List-II label.
Map<String, String>? deriveMatchMapping(List<String> l1, List<String> l2, String code) {
  if (l1.length < 2 || l2.length < l1.length) return null;
  final c = code.trim();
  if (c.isEmpty) return null;

  Map<String, String>? fromPairs(List<(String, String)> pairs) {
    final out = <String, String>{};
    for (final (a0, b0) in pairs) {
      final a = _resolve(a0, l1), b = _resolve(b0, l2);
      if (a == null || b == null || out.containsKey(a)) return null;
      out[a] = b;
    }
    return out;
  }

  Map<String, String>? ok(Map<String, String>? m) {
    if (m == null || m.length != l1.length) return null;
    if (m.values.toSet().length != m.length) return null;
    return m;
  }

  final pairs = [for (final m in _pairRe.allMatches(c)) (m.group(1)!, m.group(2)!)];
  final leftover = c.replaceAll(_pairRe, '').replaceAll(RegExp(r'[\s,;.।]|और|and'), '');
  if (pairs.length >= 2 && leftover.isEmpty) {
    return ok(fromPairs(pairs)) ?? ok(fromPairs([for (final (a, b) in pairs) (b, a)]));
  }
  if (_digitsRe.hasMatch(c)) {
    final toks = c.trim().split('');
    if (toks.length != l1.length) return null;
    return ok(fromPairs([for (var i = 0; i < toks.length; i++) (l1[i], toks[i])]));
  }
  if (_bareRe.hasMatch(c)) {
    final toks = [for (final m in _tokRe.allMatches(c)) m.group(1)!];
    if (toks.length != l1.length) return null;
    return ok(fromPairs([for (var i = 0; i < toks.length; i++) (l1[i], toks[i])]));
  }
  return null;
}

/// State of the hands-on match board: which List-II card sits opposite each List-I row.
///
/// `order[i]` (i < rows) is the List-II index opposite row i; indexes ≥ rows are the spare
/// ("बचा हुआ") slots when List-II is longer than List-I.
class MatchBoard {
  MatchBoard(this.spec, {required Random rnd, List<int>? start}) : rows = spec.l1.length, solution = spec.solution! {
    final n = spec.l2.length;
    if (start != null) {
      order = [...start];
    } else {
      order = List.generate(n, (i) => i);
      // Shuffle until no arrangement equals the answer (a fresh board is never solved).
      for (var tries = 0; tries < 50; tries++) {
        order.shuffle(rnd);
        if (!isSolved) break;
      }
      if (isSolved) {
        final t = order[0];
        order[0] = order[1];
        order[1] = t;
      }
    }
  }

  final MatchSpec spec;
  final int rows;
  final List<int> solution;
  late final List<int> order;

  int get slots => order.length;
  int get spareSlots => slots - rows;

  void swap(int a, int b) {
    if (a == b) return;
    final t = order[a];
    order[a] = order[b];
    order[b] = t;
  }

  /// Per-row result (only List-I rows are scored).
  List<bool> check() => [for (var i = 0; i < rows; i++) order[i] == solution[i]];

  int get rightCount => check().where((b) => b).length;

  /// Scoring rule: correct only if ALL pairs are right.
  bool get isSolved => rightCount == rows;

  /// The arrangement after "show me": every row gets its pair, spares keep the rest.
  List<int> get solvedOrder {
    final rest = [
      for (var i = 0; i < slots; i++)
        if (!solution.contains(i)) i,
    ];
    return [...solution, ...rest];
  }
}
