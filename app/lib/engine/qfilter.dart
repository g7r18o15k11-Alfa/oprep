import 'dart:math';

import '../content/models.dart';

/// प्रश्न-प्रकार (टैग, build.py `qt`) — क्रम = फ़िल्टर-chips का क्रम
const qTypes = ['simple', 'statement', 'negative', 'match', 'assertion', 'sequence', 'numeric'];

/// "एडवांस" छात्र के लिए ज़्यादा हिस्सा
const complexTypes = {'statement', 'match', 'negative', 'assertion', 'sequence'};

/// छात्र का स्तर (प्रोफ़ाइल) — 🌱 शुरुआत · 📘 मध्यम · 🔥 एडवांस
enum StudentLevel { beginner, intermediate, advanced }

StudentLevel levelFromId(String? id) => StudentLevel.values.firstWhere((l) => l.name == id, orElse: () => StudentLevel.intermediate);

/// मिशन/क्विज़/"मिक्स" में स्तर 1/2/3 का अनुपात (निदेशक): शुरुआत 70/25/5 · मध्यम 30/50/20 · एडवांस 10/40/50
List<double> levelMix(StudentLevel l) => switch (l) {
      StudentLevel.beginner => const [.70, .25, .05],
      StudentLevel.intermediate => const [.30, .50, .20],
      StudentLevel.advanced => const [.10, .40, .50],
    };

/// फ़िल्टर-शीट "प्रश्न कैसे चाहिए?" का चुनाव। level null = मिक्स (छात्र के स्तर से); types ख़ाली = सब मिक्स
class QFilter {
  const QFilter({this.level, this.types = const {}});
  final int? level;
  final Set<String> types;

  bool get isDefault => level == null && types.isEmpty;

  Map<String, Object?> toJson() => {if (level != null) 'l': level, if (types.isNotEmpty) 't': types.toList()};
  static QFilter fromJson(Object? j) {
    if (j is! Map) return const QFilter();
    return QFilter(
      level: (j['l'] as num?)?.toInt(),
      types: {for (final t in (j['t'] as List? ?? const [])) if (qTypes.contains(t)) t as String},
    );
  }

  QFilter copyWith({int? level, bool clearLevel = false, Set<String>? types}) =>
      QFilter(level: clearLevel ? null : (level ?? this.level), types: types ?? this.types);
}

/// गिनती जोड़ें (कई टॉपिक/विषय)
TypeCounts sumCounts(Iterable<TypeCounts> all) {
  final out = <String, List<int>>{};
  for (final tc in all) {
    for (final e in tc.entries) {
      final a = out.putIfAbsent(e.key, () => [0, 0, 0]);
      for (var i = 0; i < 3; i++) {
        a[i] += e.value[i];
      }
    }
  }
  return out;
}

/// प्रश्नों की सूची से गिनती (जैसे ग़लती-डायरी)
TypeCounts countsOf(Iterable<Question> qs) {
  final out = <String, List<int>>{};
  for (final q in qs) {
    out.putIfAbsent(q.qt, () => [0, 0, 0])[q.df.clamp(1, 3) - 1]++;
  }
  return out;
}

/// कितने प्रश्न: [types] ख़ाली = सब; [level] null = सब स्तर
int countFor(TypeCounts tc, {Set<String> types = const {}, int? level}) {
  var n = 0;
  for (final e in tc.entries) {
    if (types.isNotEmpty && !types.contains(e.key)) continue;
    n += level == null ? e.value.fold(0, (a, b) => a + b) : e.value[level - 1];
  }
  return n;
}

/// स्तर-क्रम: पहले माँगा स्तर, फिर पास वाले (बराबर दूरी पर पहले कठिन)
List<int> nearestLevels(int l) => [l, ...[for (final d in [1, 2]) ...[l + d, l - d]].where((x) => x >= 1 && x <= 3)];

class Picked {
  const Picked(this.qs, {this.wantedLevel, this.addedLevels = const []});
  final List<Question> qs;

  /// माँगा स्तर (null = मिक्स)
  final int? wantedLevel;

  /// कम पड़ने पर जोड़े गए स्तर (संदेश: "कठिन कथन-आधारित कम हैं — मध्यम भी जोड़े")
  final List<int> addedLevels;
}

/// largest-remainder से n को अनुपात में बाँटें
List<int> splitByRatio(int n, List<double> ratios) {
  final sum = ratios.fold(0.0, (a, b) => a + b);
  final raw = [for (final r in ratios) n * r / sum];
  final out = [for (final r in raw) r.floor()];
  var rest = n - out.fold(0, (a, b) => a + b);
  final order = List.generate(ratios.length, (i) => i)..sort((a, b) => (raw[b] - raw[b].floor()).compareTo(raw[a] - raw[a].floor()));
  for (final i in order) {
    if (rest <= 0) break;
    out[i]++;
    rest--;
  }
  return out;
}

List<Question> _bucket(Iterable<Question> pool, int df, Random rnd, Set<String> avoid, bool preferComplex) {
  final b = pool.where((q) => q.df.clamp(1, 3) == df).toList()..shuffle(rnd);
  // पहले जो छात्र ने नहीं किए
  b.sort((x, y) => (avoid.contains(x.id) ? 1 : 0) - (avoid.contains(y.id) ? 1 : 0));
  if (!preferComplex) return b;
  // एडवांस: कथन/जोड़ी/नकारात्मक/कथन-कारण/क्रम को बराबर हिस्सा (जितने हों) — बारी-बारी
  final cx = b.where((q) => complexTypes.contains(q.qt)).toList();
  final sx = b.where((q) => !complexTypes.contains(q.qt)).toList();
  final out = <Question>[];
  for (var i = 0; out.length < b.length; i++) {
    if (i < cx.length) out.add(cx[i]);
    if (i < sx.length) out.add(sx[i]);
  }
  return out;
}

/// स्तर-अनुपात से n प्रश्न; किसी स्तर में कम हों तो पास वाले स्तर से
List<Question> mixPick(List<Question> pool, int n, List<double> ratios, Random rnd,
    {Set<String> avoid = const {}, bool preferComplex = false}) {
  final buckets = {for (final l in [1, 2, 3]) l: _bucket(pool, l, rnd, avoid, preferComplex)};
  final want = splitByRatio(min(n, pool.length), ratios);
  final out = <Question>[];
  final used = [0, 0, 0];
  final deficit = [0, 0, 0];
  for (var l = 1; l <= 3; l++) {
    final take = min(want[l - 1], buckets[l]!.length);
    out.addAll(buckets[l]!.take(take));
    used[l - 1] = take;
    deficit[l - 1] = want[l - 1] - take;
  }
  // कमी: पास वाले स्तर से
  for (var l = 1; l <= 3; l++) {
    for (final nl in nearestLevels(l).skip(1)) {
      final b = buckets[nl]!;
      while (deficit[l - 1] > 0 && used[nl - 1] < b.length) {
        out.add(b[used[nl - 1]++]);
        deficit[l - 1]--;
      }
    }
  }
  out.shuffle(rnd);
  return out;
}

/// फ़िल्टर लगाकर n प्रश्न। माँगा स्तर × प्रकार [minN] से कम हो तो पास वाले स्तर जोड़ें (और बताएँ)।
Picked pickFiltered(List<Question> pool, QFilter f, StudentLevel student, int n, Random rnd,
    {Set<String> avoid = const {}, int minN = 10}) {
  final typed = f.types.isEmpty ? pool : pool.where((q) => f.types.contains(q.qt)).toList();
  if (f.level == null) {
    return Picked(mixPick(typed, n, levelMix(student), rnd, avoid: avoid, preferComplex: student == StudentLevel.advanced));
  }
  final need = min(n, minN);
  final out = <Question>[];
  final added = <int>[];
  for (final l in nearestLevels(f.level!)) {
    if (l != f.level && out.length >= need) break;
    final b = _bucket(typed, l, rnd, avoid, false);
    if (b.isEmpty) continue;
    if (l != f.level) added.add(l);
    out.addAll(b.take(n - out.length));
    if (out.length >= n) break;
  }
  out.shuffle(rnd);
  return Picked(out, wantedLevel: f.level, addedLevels: added);
}

/// स्तर-जाँच (placement): 10 प्रश्न — 3 आसान · 4 मध्यम · 3 कठिन, सिर्फ़ सरल/कथन-आधारित (जल्दी पढ़े जाएँ)
List<Question> placementSet(List<Question> pool, Random rnd, {int n = 10}) {
  final ok = pool.where((q) => q.qt != 'match' && q.qt != 'numeric' && q.options('hi').length >= 2).toList();
  final want = splitByRatio(n, const [.3, .4, .3]);
  final out = <Question>[];
  for (var l = 1; l <= 3; l++) {
    final b = ok.where((q) => q.df == l).toList()..shuffle(rnd);
    out.addAll(b.take(want[l - 1]));
  }
  if (out.length < n) {
    final rest = ok.where((q) => !out.contains(q)).toList()..shuffle(rnd);
    out.addAll(rest.take(n - out.length));
  }
  out.sort((a, b) => a.df.compareTo(b.df)); // आसान से कठिन
  return out;
}

/// स्तर-जाँच के उत्तर (स्तर, सही?) से सुझाव
StudentLevel suggestLevel(List<(int df, bool correct)> answers) {
  if (answers.isEmpty) return StudentLevel.beginner;
  double acc(int? l) {
    final a = answers.where((x) => l == null || x.$1 == l).toList();
    return a.isEmpty ? 0 : a.where((x) => x.$2).length / a.length;
  }

  final all = acc(null);
  if (acc(3) >= .66 && all >= .7) return StudentLevel.advanced;
  if (acc(2) >= .5 && all >= .5) return StudentLevel.intermediate;
  return StudentLevel.beginner;
}

/// स्तर का "मुख्य" प्रश्न-स्तर (accuracy इसी पर नापी जाती है)
int levelDf(StudentLevel l) => l.index + 1;

/// "अगले स्तर पर चलें?" — पिछले 7 सक्रिय दिन (14 दिन के अंदर), हर दिन इस स्तर के ≥[minPerDay] प्रश्न और ≥85% सही।
/// कभी अपने-आप नहीं बदलता; सिर्फ़ सुझाव।
bool levelUpDue(Map<String, List<int>> byDay, DateTime now, {int minPerDay = 5, double minAcc = .85}) {
  final from = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 13));
  final days = byDay.entries.where((e) {
    final d = DateTime.tryParse(e.key);
    return d != null && !d.isBefore(from) && e.value[0] >= minPerDay;
  }).toList()
    ..sort((a, b) => b.key.compareTo(a.key));
  if (days.length < 7) return false;
  return days.take(7).every((e) => e.value[1] / e.value[0] >= minAcc);
}
