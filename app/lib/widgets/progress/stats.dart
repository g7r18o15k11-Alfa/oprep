// My Progress की गिनतियाँ — सब असली डेटा से, सादे functions (unit test: test/progress_fx_test.dart)।
import 'dart:math' as math;

import '../../content/models.dart';
import '../../core/app_state.dart';
import '../../core/storage.dart';
import '../../core/study_time.dart';

DateTime _d(DateTime x) => DateTime(x.year, x.month, x.day);

/// पिछले [n] दिनों के सेकंड (पुराना पहले, आख़िरी = आज)
List<int> dayBuckets(Map<String, int> secondsByDay, DateTime now, int n) {
  final t = _d(now);
  return [for (var i = n - 1; i >= 0; i--) secondsByDay[dayKey(DateTime(t.year, t.month, t.day - i))] ?? 0];
}

/// पिछले [n] सप्ताहों (सोमवार से) के (सप्ताह का सोमवार, सेकंड) — आख़िरी = यह सप्ताह (अधूरा)
List<(DateTime, int)> weekBuckets(Map<String, int> secondsByDay, DateTime now, int n) {
  final t = _d(now);
  final monday = DateTime(t.year, t.month, t.day - (t.weekday - 1));
  return [
    for (var w = n - 1; w >= 0; w--)
      () {
        final start = DateTime(monday.year, monday.month, monday.day - 7 * w);
        var s = 0;
        for (var i = 0; i < 7; i++) {
          s += secondsByDay[dayKey(DateTime(start.year, start.month, start.day + i))] ?? 0;
        }
        return (start, s);
      }(),
  ];
}

/// किसी विषय की टॉपिक-वार तैयारी (⭐ से): 0 = शुरू नहीं, 1 = कुछ किया, 2 = पूरा (सारे ⭐)
class SubjectCoverage {
  SubjectCoverage({required this.subject, required this.states, this.mastery, this.attempted = 0, this.tracks = const [(0, 0), (0, 0), (0, 0)]});
  final Subject subject;
  final List<int> states;

  /// तीन रास्ते (ux_audit v4): [नोट्स पढ़े, वन-लाइनर पूरे, क्विज़ 80%+] — (हुए, जितने टॉपिक में संभव)
  final List<(int, int)> tracks;

  /// "महारत %" (आख़िरी प्रयास में सही) — प्रश्न हल न किए हों तो null
  final double? mastery;
  final int attempted;

  int get total => states.length;

  /// कम-से-कम एक ⭐ (नोट्स पढ़े / वन-लाइनर पूरे / क्विज़ 80%) = "पढ़ लिया"
  int get covered => states.where((s) => s > 0).length;
  int get done => states.where((s) => s == 2).length;
  double get fraction => total == 0 ? 0 : covered / total;
  bool get active => covered > 0 || attempted > 0;
}

List<SubjectCoverage> subjectCoverage(AppState st, Manifest m) {
  final exam = m.exam;
  final p = st.progress;
  List<(int, int)> tracks(Subject sub) {
    final done = [0, 0, 0], total = [0, 0, 0];
    for (final t in sub.topics) {
      final st = p.starSteps(exam, t);
      final can = [t.hasNotes, t.ol > 0, t.q > 0];
      for (var i = 0; i < 3; i++) {
        if (can[i]) total[i]++;
        if (st[i]) done[i]++;
      }
    }
    return [for (var i = 0; i < 3; i++) (done[i], total[i])];
  }

  return [
    for (final sub in m.subjects)
      SubjectCoverage(
        subject: sub,
        tracks: tracks(sub),
        states: [
          for (final t in sub.topics)
            () {
              final n = p.stars(exam, t);
              return n == 0 ? 0 : (n >= t.maxStars && t.maxStars > 0 ? 2 : 1);
            }(),
        ],
        mastery: p.subjectMastery(exam, sub.id),
        attempted: p.subjectAttempted(exam, sub.id),
      ),
  ];
}

/// विषय का अगला पड़ाव (25/50/75/100%) तक कितने टॉपिक बाकी — (पड़ाव %, बाकी टॉपिक)
(int, int)? nextMilestone(int covered, int total) {
  if (total == 0) return null;
  for (final m in const [25, 50, 75, 100]) {
    final need = (m * total / 100).ceil();
    if (covered < need) return (m, need - covered);
  }
  return null;
}

/// छोटी सूचनाएँ ("नया रिकॉर्ड!") — सिर्फ़ असली गिनती से। [key] l10n key, [args] भरने वाले मान।
class Fact {
  const Fact(this.kind, this.key, this.args, {this.strong = false});
  final String kind; // record | goal | week | subject | badge | level | streak | newbadge
  final String key;
  final Map<String, Object> args;

  /// मील का पत्थर (कण + कंपन)
  final bool strong;
  @override
  String toString() => '$kind:$key$args';
}

class FactInput {
  const FactInput({
    required this.secondsByDay,
    required this.now,
    this.subjects = const [],
    this.streak = 0,
    this.coinsToNext,
    this.nextLevelName,
    this.nearBadge,
    this.newBadges = const [],
  });
  final Map<String, int> secondsByDay;
  final DateTime now;

  /// (विषय का नाम, पढ़े टॉपिक, कुल टॉपिक)
  final List<(String, int, int)> subjects;
  final int streak;
  final int? coinsToNext;
  final String? nextLevelName;

  /// (बिल्ले का नाम, अभी, लक्ष्य)
  final (String, int, int)? nearBadge;

  /// नए मिले बिल्लों के नाम
  final List<String> newBadges;
}

/// सूचनाएँ, ज़रूरी पहले। स्क्रीन इनमें से ज़्यादा-से-ज़्यादा 2 दिखाती है।
List<Fact> computeFacts(FactInput f) {
  final out = <Fact>[];
  final today = dayKey(f.now);
  final todaySec = f.secondsByDay[today] ?? 0;
  for (final b in f.newBadges) {
    out.add(Fact('newbadge', 'pg_f_newbadge', {'b': b}, strong: true));
  }
  // नया रिकॉर्ड: आज पहले के हर दिन से ज़्यादा (और पहले कम-से-कम 10 मिनट वाला कोई दिन था)
  var prevBest = 0;
  f.secondsByDay.forEach((k, v) {
    if (k != today && k.compareTo(today) < 0 && v > prevBest) prevBest = v;
  });
  if (todaySec >= 60 && prevBest >= 600 && todaySec > prevBest) {
    out.add(Fact('record', 'pg_f_record', {'t': todaySec}, strong: true));
  }
  if (todaySec >= StudyTracker.dailyTargetSec) out.add(const Fact('goal', 'pg_f_goal', {}, strong: true));
  // पिछले 7 दिन बनाम उससे पहले के 7 दिन
  final d14 = dayBuckets(f.secondsByDay, f.now, 14);
  final prev = d14.take(7).fold(0, (a, b) => a + b);
  final cur = d14.skip(7).fold(0, (a, b) => a + b);
  if (prev >= 1800 && cur > prev) {
    final pct = ((cur - prev) * 100 / prev).round();
    if (pct >= 10) out.add(Fact('week', 'pg_f_week', {'p': math.min(pct, 999)}));
  }
  // विषय का अगला पड़ाव बस 1–3 टॉपिक दूर
  (String, int, int)? bestSub;
  for (final (name, covered, total) in f.subjects) {
    if (covered == 0) continue;
    final ms = nextMilestone(covered, total);
    if (ms == null || ms.$2 > 3) continue;
    if (bestSub == null || ms.$2 < bestSub.$2) bestSub = (name, ms.$2, ms.$1);
  }
  if (bestSub != null) out.add(Fact('subject', 'pg_f_subject', {'n': bestSub.$2, 's': bestSub.$1, 'p': bestSub.$3}));
  final nb = f.nearBadge;
  if (nb != null && nb.$2 > 0 && nb.$3 > nb.$2 && nb.$2 / nb.$3 >= .5) {
    out.add(Fact('badge', 'pg_f_badge', {'b': nb.$1, 'c': nb.$2, 't': nb.$3}));
  }
  if (f.coinsToNext != null && f.nextLevelName != null && f.coinsToNext! > 0 && f.coinsToNext! <= 120) {
    out.add(Fact('level', 'pg_f_level', {'n': f.coinsToNext!, 'l': f.nextLevelName!}));
  }
  if (f.streak >= 2) out.add(Fact('streak', 'pg_f_streak', {'n': f.streak}));
  return out;
}
