import 'dart:math';

import '../content/models.dart';

/// विकल्पों का क्रम बदला जा सकता है या नहीं
enum OrderLock {
  /// पूरा क्रम बदल सकते हैं
  none,

  /// सिर्फ़ आख़िरी विकल्प ("उपर्युक्त सभी / इनमें से कोई नहीं") अपनी जगह; बाकी बदल सकते हैं
  keepLast,

  /// क्रम बिल्कुल नहीं बदलेगा (विकल्प स्थिति/सूची पर निर्भर)
  full,
}

String _n(String s) => s
    .toLowerCase()
    .replaceAll('़', '') // नुक़्ता
    .replaceAll('ँ', 'ं')
    .replaceAll(RegExp(r'[।.!]+$'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// "उपर्युक्त सभी" / "इनमें से कोई नहीं" जैसे — जिन्हें आख़िर में रहना ही चाहिए
final _allNone = <RegExp>[
  RegExp(r'^(उपर्युक्त|उपरोक्त|ऊपर्युक्त|उपयुक्त|इनमें|इन|ऊपर)\s*(में\s*)?(से\s*)?(सभी|सब)(\s*(सही|ग़लत|गलत))?(\s*(है|हैं))?$'),
  RegExp(r'^(उपर्युक्त|उपरोक्त|ऊपर्युक्त|उपयुक्त|इनमें|इन|ऊपर दिए गए)\s*(में\s*)?(से\s*)?(कोई|कोई भी)\s*(नहीं|नही)(\s*(है|हैं))?$'),
  RegExp(r'^(उपर्युक्त|उपरोक्त|इनमें से)\s*(में से\s*)?(एक से अधिक|एक से ज़्यादा|एक से ज्यादा)$'),
  RegExp(r'^(सभी|सब|कोई नहीं|कोई भी नहीं)(\s*(सही|ग़लत|गलत))?$'),
  RegExp(r'^(all|none)\s+of\s+(the\s+)?(above|these|them)(\s*\(.*\))?$'),
  RegExp(r'^(all|none)\s+(the\s+)?above$'),
  RegExp(r'^more than one of the above$'),
  // BPSC का पाँचवाँ विकल्प (60वीं–68वीं)
  RegExp(r'^(उपर्युक्त|उपरोक्त|इनमें|इन)( में)? से कोई नहीं\s*/\s*((उपर्युक्त|उपरोक्त|इनमें|इन)( में)? से )?एक से अधिक$'),
  RegExp(r'^none of (the above|these)\s*/\s*more than one( of (the above|these))?$'),
  RegExp(r'^(none|all)$'),
];

/// संयोजन/स्थिति वाले विकल्प — पूरा क्रम ताला
final _combo = <RegExp>[
  RegExp(r'^(दोनों|दोनो)(\s|$)'), // (देवनागरी पर \b काम नहीं करता)
  RegExp(r'(^|\s)(न तो|ना तो)\s'),
  RegExp(r'^केवल\s*[\(\[]?\s*([0-9ivxIVXa-dA-D]+)\b'),
  RegExp(r'^only\s*[\(\[]?\s*([0-9ivx]+|[a-d])\b'),
  // "1 और 2", "A और B", "(a) और (b)", "1, 2 और 3", "a तथा c", "1 and 2", "a, b and c"
  RegExp(r'^[\(\[]?\s*([0-9]|[ivx]{1,4}|[a-d])\s*[\)\]]?\s*(,\s*[\(\[]?\s*([0-9]|[ivx]{1,4}|[a-d])\s*[\)\]]?\s*)*(और|तथा|एवं|व|and|&)\s*[\(\[]?\s*([0-9]|[ivx]{1,4}|[a-d])\s*[\)\]]?(\s*(दोनों|सभी|सही|ग़लत|गलत|both))?$'),
  RegExp(r'^(both|neither)\b'),
  RegExp(r'\b(both|neither)\s+(a|1|i)\b'),
  RegExp(r'^(a|1|i)\s+(and|or)\s+(b|2|ii)\b'),
  // अभिकथन-कारण
  RegExp(r'(अभिकथन|कथन)\s*\(?\s*[a1ए]\s*\)?.*(कारण|कथन)\s*\(?\s*[r2बी]\s*\)?'),
  RegExp(r'\b(assertion|a)\b.*\b(reason|r)\b.*\b(true|false|correct|explanation)\b'),
];

/// मिलान-कोड: "A-1, B-2 …", "a-ii b-iv", "1-C, 2-B", "A→3"
final _matchCode = RegExp(r'\b([a-z]|[0-9]|[ivx]{1,4})\s*[-–—→:]\s*([a-z]|[0-9]|[ivx]{1,4})\b');

/// सिर्फ़ सूची-चिह्नों से बना विकल्प: "2, 4, 1, 3", "ABCD", "(i), (iii)", "i-ii-iv", "b c a d"
final _codeOnly = RegExp(r'^[\s,;()\[\]\-–—>→/0-9ivxa-d]+$');
final _listInQuestion = <RegExp>[
  RegExp(r'(^|\s|\n)[1-5][.)]\s+\S'),
  RegExp(r'\((i{1,3}|iv|v|[1-5]|[a-dA-D])\)'),
  RegExp(r'(^|\s|\n)(i{1,3}|iv|v)[.)]\s'),
  RegExp(r'(^|\s|\n)[A-D][.)]\s'),
  RegExp(r'(सूची|list|column|स्तंभ)', caseSensitive: false),
];

bool isAllNone(String option) {
  final o = _n(option).replaceAll(RegExp(r'^\(?[a-d1-4]\)\s*'), '');
  return _allNone.any((r) => r.hasMatch(o));
}

bool _isCombo(String option) {
  final o = _n(option);
  return _combo.any((r) => r.hasMatch(o));
}

bool _isCode(String option, String? question) {
  final o = _n(option);
  if (_matchCode.allMatches(o).length >= 2) return true;
  if (!_codeOnly.hasMatch(o)) return false;
  // शुद्ध संख्या-उत्तर (84, 1.5, 120) — सूची-चिह्न नहीं; सिर्फ़ 1-अंकीय/रोमन/a-d टोकन
  final toks = RegExp(r'[0-9]+|[ivx]+|[a-d]').allMatches(o).map((m) => m.group(0)!).toList();
  if (toks.isEmpty) return false;
  final markers = toks.every((t) => RegExp(r'^([1-9]|i{1,3}|iv|v|vi{0,3}|ix|x|[a-d])$').hasMatch(t));
  if (!markers) return false;
  if (toks.length >= 2) return true; // "2, 4, 1, 3" — क्रम-कोड
  final q = question ?? '';
  return _listInQuestion.any((r) => r.hasMatch(q));
}

/// प्रश्न-पाठ की अपनी सूची के चिह्न ("1. …", "(ii) …", "A. …", "(c) …", "कथन 2") — छोटे अक्षरों में।
/// v0.3.2: विकल्प जो सिर्फ़ इन्हीं चिह्नों से बने हों ("केवल 1 और 2", "A-2, B-1 …", "2-3-1-4") अपना अर्थ ख़ुद
/// बताते हैं — उनका क्रम बदलना सुरक्षित है (विकल्प-स्थान पर निर्भर नहीं)।
Set<String> questionListLabels(String? question) {
  final q = question ?? '';
  final out = <String>{};
  for (final m in _labelRe.allMatches(q)) {
    final l = (m.group(1) ?? m.group(2))!.toLowerCase();
    out.add(l);
  }
  for (final m in _stmtRe.allMatches(q)) {
    out.add(m.group(2)!.toLowerCase());
  }
  return out;
}

const _lbl = r'[0-9]{1,2}|[ivxIVX]{1,4}|[a-hA-H]';
final _labelRe = RegExp('(?:^|[\\s,;:/(])(?:\\(($_lbl)\\)|($_lbl)[.)])(?=\\s*\\S)');
final _stmtRe = RegExp(r'(कथन|statement|Statement|STATEMENT)\s*[-–(]?\s*([0-9]{1,2}|[IVX]{1,4}|[ivx]{1,4})\b');
final _tokRe = RegExp(r'(?<![a-z\u0900-\u097F])([0-9]{1,2}|[ivx]{1,4}|[a-h])(?![a-z0-9])');

/// विकल्प के सूची-चिह्न ("केवल 1 और 3" → {1, 3}; "a-ii, b-i" → {a, ii, b, i})
List<String> optionTokens(String option) => [for (final m in _tokRe.allMatches(_n(option))) m.group(1)!];

/// विकल्प सिर्फ़ प्रश्न की अपनी सूची के चिह्नों से बना है (दूसरे विकल्पों की तरफ़ इशारा नहीं)
bool _selfDescribing(String option, Set<String> labels) {
  if (labels.isEmpty) return false;
  final t = optionTokens(option);
  return t.isNotEmpty && t.every(labels.contains);
}

/// सुमेलन-कोड/कथन-संयोजन/क्रम-कोड जो प्रश्न की सूची से अपना अर्थ लेते हैं, उनका क्रम भी बदले (v0.3.2)।
/// false = पुराना नियम (ऐसे हर सेट पर पूरा ताला)।
const shuffleSelfDescribingCodes = true;

bool _isAssertionSet(List<String> options) {
  final o = options.map(_n).join(' | ');
  return RegExp(r'(अभिकथन|कथन)\s*\(?\s*[a1ए]\s*\)?.*(कारण|कथन)\s*\(?\s*[r2बी]\s*\)?').hasMatch(o) ||
      RegExp(r'\b(a)\b.*\b(r)\b.*\b(true|false|correct|explanation)\b').hasMatch(o) ||
      RegExp(r'\ba\s*(और|तथा)\s*r\b').hasMatch(o);
}

/// शुद्ध function: किसी विकल्प-सेट का क्रम-ताला।
/// • full: विकल्प दूसरे विकल्पों/स्थान की तरफ़ इशारा करते हैं ("दोनों", "उपर्युक्त सभी" बीच में, "a और b" जब
///   प्रश्न में ऐसी सूची नहीं), या अभिकथन-कारण (परीक्षा की तय क्रम-परंपरा)।
/// • keepLast: आख़िरी "उपर्युक्त सभी / इनमें से कोई नहीं"।
/// • none: बाकी सब — प्रश्न की सूची से अर्थ लेने वाले कोड/संयोजन भी (देखें [shuffleSelfDescribingCodes])।
OrderLock optionOrderLock(List<String> options, {String? type, String? question}) {
  if (options.length < 2) return OrderLock.full;
  if (type == 'assertion') return OrderLock.full;
  if (_isAssertionSet(options)) return OrderLock.full;
  final labels = shuffleSelfDescribingCodes ? questionListLabels(question) : const <String>{};
  final last = options.length - 1;
  var allNoneLast = false;
  for (var i = 0; i < options.length; i++) {
    final o = options[i];
    if (isAllNone(o)) {
      if (i != last) return OrderLock.full;
      allNoneLast = true;
      continue;
    }
    if (_isCombo(o) || _isCode(o, question)) {
      if (_selfDescribing(o, labels)) continue;
      return OrderLock.full;
    }
  }
  return allNoneLast ? OrderLock.keepLast : OrderLock.none;
}

/// दोनों भाषाओं के विकल्प देखकर ताला (जो ज़्यादा सख़्त हो)
OrderLock questionLock(Question q) {
  // कथन-कारण: परीक्षा की तय क्रम-परंपरा — कभी नहीं बदलता
  if (q.qt == 'assertion') return OrderLock.full;
  // सुमेलन: पुराने नियम में हमेशा ताला; v0.3.2 से कोड प्रश्न की सूची से मिलें तो बदल सकते हैं
  if (q.qt == 'match' && !shuffleSelfDescribingCodes) return OrderLock.full;
  final a = optionOrderLock(q.oHi ?? q.oEn ?? const [], type: q.type, question: q.qHi ?? q.qEn);
  final b = q.oEn == null || q.oHi == null ? a : optionOrderLock(q.oEn!, type: q.type, question: q.qEn ?? q.qHi);
  var lock = OrderLock.values[max(a.index, b.index)];
  // सुमेलन जिसके कोड पढ़े नहीं जा सके — ताला ही
  if (q.qt == 'match' && lock == OrderLock.none && !_allCodesKnown(q)) lock = OrderLock.full;
  return lock;
}

bool _allCodesKnown(Question q) {
  final o = q.oHi ?? q.oEn ?? const <String>[];
  final labels = questionListLabels(q.qHi ?? q.qEn);
  return o.every((x) => (_isCode(x, q.qHi ?? q.qEn) || _isCombo(x)) && _selfDescribing(x, labels));
}

/// FNV-1a — attempt id + प्रश्न id से स्थिर seed
int shuffleSeed(String attemptId, String questionId) {
  var h = 0x811C9DC5;
  for (final c in '$attemptId|$questionId'.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0x7FFFFFFF;
  }
  return h;
}

/// permutation p: p[दिखने की जगह] = मूल विकल्प का index
List<int> optionPermutation(int n, OrderLock lock, int seed) {
  final p = List<int>.generate(n, (i) => i);
  if (lock == OrderLock.full || n < 2) return p;
  final free = lock == OrderLock.keepLast ? n - 1 : n;
  final rnd = Random(seed);
  for (var i = free - 1; i > 0; i--) {
    final j = rnd.nextInt(i + 1);
    final t = p[i];
    p[i] = p[j];
    p[j] = t;
  }
  return p;
}

/// इस attempt में दिखने वाला प्रश्न (विकल्प क्रम बदला, उत्तर-index उसी हिसाब से)
Question displayQuestion(Question q, String attemptId) {
  final n = (q.oHi ?? q.oEn ?? const []).length;
  final p = optionPermutation(n, questionLock(q), shuffleSeed(attemptId, q.id));
  return q.permuted(p);
}

/// पूरे सेट (पेपर/क्विज़/खेल-राउंड) के दिखने वाले प्रश्न — **संतुलित** उत्तर-स्थान (v0.3.2)।
///
/// [displayQuestion] हर प्रश्न को अलग-अलग random करता है; स्रोत झुका हो (PRAHAR मॉक में 57–64% "B",
/// वेबसाइट daily में 74% "A") और कुछ प्रश्न ताले में हों तो एक पेपर में किसी एक अक्षर पर 40%+ उत्तर आ सकते थे।
/// यहाँ: ताले वाले प्रश्न अपनी जगह गिने जाते हैं, फिर बाकी हर प्रश्न का सही उत्तर उन स्थानों में से किसी एक पर
/// रखा जाता है जहाँ अब तक सबसे कम (या एक ज़्यादा) उत्तर हैं — seeded random से, इसलिए क्रम अंदाज़े लायक़ नहीं,
/// पर A/B/C/D लगभग बराबर। वही attemptId + वही प्रश्न-सूची = वही क्रम (समीक्षा, फिर खोलना)।
List<Question> displayPaper(List<Question> qs, String attemptId) {
  if (qs.isEmpty) return const [];
  final rnd = Random(shuffleSeed(attemptId, 'paper|${qs.length}|${qs.first.id}|${qs.last.id}'));
  final counts = <int, int>{};
  final target = List<int?>.filled(qs.length, null);
  final locks = [for (final q in qs) questionLock(q)];
  final free = <int>[];
  for (var i = 0; i < qs.length; i++) {
    final q = qs[i];
    final n = (q.oHi ?? q.oEn ?? const []).length;
    final fixed = n < 2 || locks[i] == OrderLock.full || (locks[i] == OrderLock.keepLast && (q.answer == n - 1 || n < 3));
    if (fixed || q.answer < 0 || q.answer >= n) {
      counts[q.answer] = (counts[q.answer] ?? 0) + 1;
    } else {
      free.add(i);
    }
  }
  free.shuffle(rnd);
  for (final i in free) {
    final q = qs[i];
    final n = (q.oHi ?? q.oEn)!.length;
    final allowed = locks[i] == OrderLock.keepLast ? n - 1 : n;
    // चार स्थानों तक ही संतुलन (5-विकल्प वाले कम प्रश्नों में E भी मिल सकता है)
    final pos = [for (var k = 0; k < allowed; k++) k];
    final low = pos.map((k) => counts[k] ?? 0).reduce(min);
    final pick = [for (final k in pos) if ((counts[k] ?? 0) <= low + (allowed >= 4 ? 1 : 0)) k];
    // ठीक न्यूनतम वाले को दोगुना मौक़ा — संतुलन बना रहे, फिर भी अंदाज़ा न लगे
    final weighted = [for (final k in pick) ...((counts[k] ?? 0) == low ? [k, k] : [k])];
    final t = weighted[rnd.nextInt(weighted.length)];
    target[i] = t;
    counts[t] = (counts[t] ?? 0) + 1;
  }
  return [
    for (var i = 0; i < qs.length; i++)
      target[i] == null ? qs[i] : qs[i].permuted(_permFor(qs[i], locks[i], target[i]!, rnd)),
  ];
}

/// उत्तर को स्थान [t] पर रखने वाला permutation (keepLast: आख़िरी अपनी जगह); बाकी विकल्प random
List<int> _permFor(Question q, OrderLock lock, int t, Random rnd) {
  final n = (q.oHi ?? q.oEn)!.length;
  final movable = lock == OrderLock.keepLast ? n - 1 : n;
  final others = [for (var k = 0; k < movable; k++) if (k != q.answer) k]..shuffle(rnd);
  final p = List<int>.filled(n, -1);
  p[t] = q.answer;
  var j = 0;
  for (var k = 0; k < movable; k++) {
    if (k == t) continue;
    p[k] = others[j++];
  }
  if (movable < n) p[n - 1] = n - 1;
  return p;
}

/// सेट में उत्तर-स्थानों की गिनती (टेस्ट/रिपोर्ट)
List<int> answerPositions(List<Question> qs, {int width = 4}) {
  final c = List<int>.filled(width, 0);
  for (final q in qs) {
    if (q.answer >= 0 && q.answer < width) c[q.answer]++;
  }
  return c;
}
