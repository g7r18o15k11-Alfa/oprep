import 'dart:math';

import '../content/models.dart';

/// अंक-गणना — negative marking सहित (परीक्षा-वार नियम info.json / मॉक-फ़ाइल से)।
class ScoreResult {
  ScoreResult(this.correct, this.wrong, this.skipped, this.score, this.max, this.negativeApplied);
  final int correct, wrong, skipped;
  final double score, max, negativeApplied;
  double get pct => max <= 0 ? 0 : score / max * 100;
}

/// जिन विषयों में आयोग ग़लत उत्तर पर नहीं काटता: SSC MTS का सत्र 1 (गणित, तर्क); सत्र 2 में कटौती है
const noCutSubjects = <String, Set<String>>{'ssc_mts': {'maths', 'reasoning'}};

ScoreResult scoreTest(List<Question> qs, Map<int, int> answers, {required double perCorrect, required double perWrong, Set<String> noCut = const {}}) {
  var c = 0, w = 0, free = 0;
  for (var i = 0; i < qs.length; i++) {
    final a = answers[i];
    if (a == null) continue;
    if (a == qs[i].answer) {
      c++;
    } else {
      w++;
      if (noCut.contains(qs[i].subject)) free++;
    }
  }
  final neg = (w - free) * perWrong.abs();
  final score = c * perCorrect - neg;
  return ScoreResult(c, w, qs.length - c - w, double.parse(score.toStringAsFixed(4)), qs.length * perCorrect, neg);
}

/// विषय-वार [n, सही]
Map<String, List<int>> bySubject(List<Question> qs, Map<int, int> answers) {
  final out = <String, List<int>>{};
  for (var i = 0; i < qs.length; i++) {
    final e = out.putIfAbsent(qs[i].subject, () => [0, 0]);
    e[0]++;
    if (answers[i] == qs[i].answer) e[1]++;
  }
  return out;
}

/// स्थिर (deterministic) random — एक दिन/परीक्षा पर वही पेपर।
int seedFor(String exam, String day, [String salt = '']) {
  var h = 0x811C9DC5;
  for (final c in '$exam|$day|$salt'.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0x7FFFFFFF;
  }
  return h;
}

/// रोज़ का पूरा पेपर: blueprint के विषय-अनुपात से प्रश्न चुनें। किसी विषय में कम प्रश्न हों तो
/// बाकी संख्या बचे विषयों में (उनके अनुपात से) भरी जाती है। क्रम: विषय-खंड, जैसे असली पेपर।
List<Question> composePaper(Map<String, int> counts, Map<String, List<Question>> pools, int seed, {Set<String> avoid = const {}}) {
  final rnd = Random(seed);
  final total = counts.values.fold(0, (a, b) => a + b);
  final picked = <String, List<Question>>{};
  var deficit = 0;
  for (final e in counts.entries) {
    final pool = List.of(pools[e.key] ?? const <Question>[])..shuffle(rnd);
    // पहले वे प्रश्न जो छात्र ने अभी तक नहीं किए
    pool.sort((a, b) => (avoid.contains(a.id) ? 1 : 0) - (avoid.contains(b.id) ? 1 : 0));
    final take = min(e.value, pool.length);
    picked[e.key] = pool.sublist(0, take);
    deficit += e.value - take;
  }
  // कमी पूरी करें
  var guard = 0;
  while (deficit > 0 && guard++ < 1000) {
    var filled = false;
    for (final k in counts.keys) {
      if (deficit == 0) break;
      final pool = pools[k] ?? const <Question>[];
      final have = picked[k]!.map((q) => q.id).toSet();
      final rest = pool.where((q) => !have.contains(q.id)).toList();
      if (rest.isEmpty) continue;
      picked[k]!.add(rest[rnd.nextInt(rest.length)]);
      deficit--;
      filled = true;
    }
    if (!filled) break;
  }
  final out = <Question>[for (final k in counts.keys) ...picked[k]!];
  return out.length > total ? out.sublist(0, total) : out;
}

/// largest-remainder से पूर्णांक बँटवारा (क्विज़ के 45 प्रश्नों को blueprint अनुपात में)
Map<String, int> scaleCounts(Map<String, int> counts, int total) {
  final sum = counts.values.fold(0, (a, b) => a + b);
  if (sum == 0 || total <= 0) return {};
  final raw = {for (final e in counts.entries) e.key: e.value * total / sum};
  final out = {for (final e in raw.entries) e.key: e.value.floor()};
  var rest = total - out.values.fold(0, (a, b) => a + b);
  final keys = raw.keys.toList()..sort((a, b) => (raw[b]! - raw[b]!.floor()).compareTo(raw[a]! - raw[a]!.floor()));
  for (final k in keys) {
    if (rest <= 0) break;
    out[k] = out[k]! + 1;
    rest--;
  }
  out.removeWhere((_, v) => v == 0);
  return out;
}
