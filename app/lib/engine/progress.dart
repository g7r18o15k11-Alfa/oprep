import '../core/safe_notifier.dart';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/coins.dart';
import '../core/storage.dart';
import 'schedule.dart';

/// ग़लती-डायरी: अंतराल-दोहराव 1 → 3 → 7 दिन; लगातार 2 बार सही = "पक्का"।
class Mistake {
  Mistake(this.qid, this.exam, this.subject, this.topic, this.firstWrong, this.due, {this.reviews = 0, this.streak = 0, this.pakka = false});
  final String qid, exam, subject;
  final String? topic;
  final String firstWrong; // day key
  String due; // day key — इस दिन या बाद में दोहराना है
  int reviews; // कितनी बार दोहराया (due होने पर)
  int streak; // लगातार सही
  bool pakka;

  static const intervals = [1, 3, 7];

  Map<String, Object?> toJson() =>
      {'e': exam, 's': subject, 't': topic, 'f': firstWrong, 'd': due, 'r': reviews, 'k': streak, if (pakka) 'p': true};
  static Mistake fromJson(String id, Map<String, dynamic> j) => Mistake(id, j['e'] as String, j['s'] as String, j['t'] as String?,
      j['f'] as String, j['d'] as String,
      reviews: (j['r'] as num?)?.toInt() ?? 0, streak: (j['k'] as num?)?.toInt() ?? 0, pakka: j['p'] == true);
}

class QStat {
  QStat(this.n, this.c, this.last);
  int n; // प्रयास
  int c; // सही
  bool last; // आख़िरी प्रयास सही?
  List<int> toJson() => [n, c, last ? 1 : 0];
  static QStat fromJson(List j) => QStat((j[0] as num).toInt(), (j[1] as num).toInt(), (j[2] as num) == 1);
}

/// टॉपिक/अध्याय/विषय का जोड़ — "महारत %" = आख़िरी प्रयास में सही प्रश्न ÷ हल किए अलग प्रश्न।
class Agg {
  Agg(this.attempted, this.lastCorrect);
  int attempted, lastCorrect;
  double? get mastery => attempted == 0 ? null : lastCorrect / attempted;
  List<int> toJson() => [attempted, lastCorrect];
}

class TestRecord {
  TestRecord({
    required this.id,
    required this.kind,
    required this.exam,
    required this.title,
    this.ref,
    required this.ts,
    required this.n,
    required this.correct,
    required this.wrong,
    required this.score,
    required this.max,
    required this.durationSec,
    this.bySubject = const {},
    this.weekKey,
    this.late = false,
    this.attemptId,
  });

  /// विकल्प-क्रम का seed (बाद में समीक्षा उसी क्रम में खुल सके)
  final String? attemptId;
  final String id, kind, exam, title;
  final String? ref, weekKey;
  final int ts, n, correct, wrong, durationSec;
  final double score, max;
  final Map<String, List<int>> bySubject; // subject -> [n, correct]
  final bool late;
  int get skipped => n - correct - wrong;
  double get pct => max <= 0 ? 0 : (score / max * 100).clamp(-100, 100).toDouble();
  double get secPerQ => (correct + wrong) == 0 ? 0 : durationSec / (correct + wrong);

  Map<String, Object?> toJson() => {
        'id': id, 'k': kind, 'e': exam, 'ti': title, 'r': ref, 'ts': ts, 'n': n, 'c': correct, 'w': wrong,
        'sc': score, 'mx': max, 'du': durationSec, 'bs': bySubject, 'wk': weekKey, if (late) 'l': true, if (attemptId != null) 'at': attemptId,
      };
  static TestRecord fromJson(Map<String, dynamic> j) => TestRecord(
        id: j['id'] as String,
        kind: j['k'] as String,
        exam: j['e'] as String,
        title: j['ti'] as String,
        ref: j['r'] as String?,
        ts: (j['ts'] as num).toInt(),
        n: (j['n'] as num).toInt(),
        correct: (j['c'] as num).toInt(),
        wrong: (j['w'] as num).toInt(),
        score: (j['sc'] as num).toDouble(),
        max: (j['mx'] as num).toDouble(),
        durationSec: (j['du'] as num).toInt(),
        bySubject: {
          for (final e in ((j['bs'] as Map?) ?? const {}).entries) '${e.key}': [for (final x in e.value as List) (x as num).toInt()]
        },
        weekKey: j['wk'] as String?,
        late: j['l'] == true,
        attemptId: j['at'] as String?,
      );
}

/// छात्र की पूरी पढ़ाई-प्रगति (इसी फ़ोन में)।
class Progress extends ChangeNotifier with SafeNotifier {
  Progress(this._store, this._clock, this._coins);
  final Store _store;
  final Clock _clock;
  final CoinLedger _coins;
  static const _key = 'oprep_progress_v2';
  static const weakThreshold = 0.6;
  static const weakMinAttempts = 5;

  final Map<String, QStat> qa = {};
  final Map<String, Agg> agg = {}; // 'exam|t:topic', 'exam|c:chapter', 'exam|s:subject'
  final Map<String, Mistake> mistakes = {};
  final Map<String, String> notesRead = {}; // 'exam|topic' -> पहली बार पढ़ने का दिन
  final Map<String, List<String>> readByDay = {}; // day -> ['exam|topic', …]
  final Map<String, int> olSeen = {}; // 'exam|topic' -> कितने देखे
  final Map<String, int> olByDay = {};
  int olBlock = 0;
  final Map<String, int> quizBest = {}; // 'exam|topic' -> %
  final Map<String, int> starsGiven = {}; // 'exam|topic' -> bitmask
  final Map<String, int> bossBest = {}; // 'exam|chapter' -> %
  final Map<String, Set<String>> doneByDay = {}; // day -> मिशन काम
  List<TestRecord> tests = [];
  String? lastTopic; // 'exam|topic' — "जारी रखें"
  final Set<String> shieldedDays = {}; // स्ट्रीक कवच से बचाए दिन

  /// निदेशक (27 दिसं): "इस हफ़्ते के काम" — सोमवार का दिन → काम → पूरे हुए संदर्भ (जैसे मॉक की परीक्षाएँ)
  final Map<String, Map<String, List<String>>> weekDone = {};

  /// इस हफ़्ते सच में पढ़े टॉपिक (साप्ताहिक टेस्ट का स्रोत): सोमवार → 'exam|topic' → [नोट पूरा, वन-लाइनर, हल प्रश्न]
  final Map<String, Map<String, List<int>>> weekStudy = {};

  /// बने साप्ताहिक टेस्ट के प्रश्न ('exam|सोमवार' → ['qid|topic']) — अधूरा टेस्ट वही खुले, हफ़्ता बदलने पर भी
  final Map<String, List<String>> weekTests = {};

  /// इतने हफ़्ते याद रहें
  static const weeksKept = 6;

  /// टॉपिक "पढ़ा" तभी: नोट पूरा, या 10 वन-लाइनर, या 5 प्रश्न (केवल खोलकर बंद किया = नहीं)
  static const studiedOl = 10, studiedQ = 5;

  String get week => Schedule.weekStart(_clock.now());

  /// दिन-वार, प्रश्न-स्तर-वार उत्तर: day -> [n1, c1, n2, c2, n3, c3] ("अगले स्तर पर चलें?" के लिए)
  final Map<String, List<int>> dfByDay = {};

  /// किसी प्रश्न-स्तर (1–3) के दिन-वार [n, सही]
  Map<String, List<int>> levelDays(int df) => {for (final e in dfByDay.entries) e.key: [e.value[(df - 1) * 2], e.value[(df - 1) * 2 + 1]]};

  String get _today => dayKey(_clock.now());

  void _studied(String exam, String topic, int slot, int n) {
    final v = weekStudy.putIfAbsent(week, () => {}).putIfAbsent('$exam|$topic', () => [0, 0, 0]);
    v[slot] = slot == 0 ? 1 : v[slot] + n;
  }

  /// [week] हफ़्ते में इस परीक्षा के पढ़े टॉपिक
  List<String> studiedTopics(String exam, String week) => [
        for (final e in (weekStudy[week] ?? const <String, List<int>>{}).entries)
          if (e.key.startsWith('$exam|') && (e.value[0] > 0 || e.value[1] >= studiedOl || e.value[2] >= studiedQ)) e.key.substring(exam.length + 1),
      ];

  int weekCount(String task) => weekDone[week]?[task]?.length ?? 0;

  /// हफ़्ते का काम: [ref] एक बार ही गिना जाता है; [target] पूरा होते ही सिक्के। true = अभी पूरा हुआ।
  bool markWeek(String task, String ref, {int target = 1, int coins = CoinRules.weekTask}) {
    final l = weekDone.putIfAbsent(week, () => {}).putIfAbsent(task, () => []);
    if (l.length >= target || l.contains(ref)) return false;
    l.add(ref);
    final full = l.length >= target;
    if (full) _coins.earn(task == 'all' ? 'week' : 'week_task', coins, ref: '$week#$task');
    _save();
    return full;
  }

  /// "हफ़्ते का विजेता" — कितने हफ़्ते सारे काम पूरे किए (कुल; पुराने हफ़्ते छँटने पर भी गिनती रहती है)
  int weeksWon = 0;

  void keepWeekTest(String exam, String week, List<String> ids) {
    weekTests['$exam|$week'] = ids;
    _save();
  }

  void load() {
    final j = _store.read(_key);
    if (j == null) return;
    (j['qa'] as Map? ?? const {}).forEach((k, v) => qa['$k'] = QStat.fromJson(v as List));
    (j['agg'] as Map? ?? const {}).forEach((k, v) => agg['$k'] = Agg((v[0] as num).toInt(), (v[1] as num).toInt()));
    (j['mi'] as Map? ?? const {}).forEach((k, v) => mistakes['$k'] = Mistake.fromJson('$k', v as Map<String, dynamic>));
    (j['nr'] as Map? ?? const {}).forEach((k, v) => notesRead['$k'] = '$v');
    (j['rd'] as Map? ?? const {}).forEach((k, v) => readByDay['$k'] = List<String>.from(v as List));
    olSeen.addAll(intMap(j['os']));
    olByDay.addAll(intMap(j['od']));
    olBlock = (j['ob'] as num?)?.toInt() ?? 0;
    quizBest.addAll(intMap(j['qb']));
    starsGiven.addAll(intMap(j['sg']));
    bossBest.addAll(intMap(j['bb']));
    (j['dd'] as Map? ?? const {}).forEach((k, v) => doneByDay['$k'] = Set<String>.from(v as List));
    tests = [for (final t in (j['tests'] as List? ?? const [])) TestRecord.fromJson(t as Map<String, dynamic>)];
    lastTopic = j['lt'] as String?;
    shieldedDays.addAll(List<String>.from(j['sh'] as List? ?? const []));
    (j['wd'] as Map? ?? const {}).forEach((k, v) => weekDone['$k'] = {for (final e in (v as Map).entries) '${e.key}': List<String>.from(e.value as List)});
    (j['ws'] as Map? ?? const {}).forEach((k, v) => weekStudy['$k'] = {for (final e in (v as Map).entries) '${e.key}': [for (final x in e.value as List) (x as num).toInt()]});
    (j['wt'] as Map? ?? const {}).forEach((k, v) => weekTests['$k'] = List<String>.from(v as List));
    weeksWon = (j['ww'] as num?)?.toInt() ?? 0;
    (j['df'] as Map? ?? const {}).forEach((k, v) => dfByDay['$k'] = [for (final x in v as List) (x as num).toInt()]);
  }

  Map<String, Object?> _json() {
    // पुराने दिनों के छोटे रिकॉर्ड छाँटें (30 दिन)
    final cutoff = dayKey(_clock.now().subtract(const Duration(days: 30)));
    readByDay.removeWhere((k, _) => k.compareTo(cutoff) < 0);
    doneByDay.removeWhere((k, _) => k.compareTo(cutoff) < 0);
    dfByDay.removeWhere((k, _) => k.compareTo(cutoff) < 0);
    final wk = dayKey(_clock.now().subtract(const Duration(days: 7 * weeksKept)));
    weekDone.removeWhere((k, _) => k.compareTo(wk) < 0);
    weekStudy.removeWhere((k, _) => k.compareTo(wk) < 0);
    weekTests.removeWhere((k, _) => k.split('|').last.compareTo(wk) < 0);
    return {
      if (weekDone.isNotEmpty) 'wd': weekDone,
      if (weekStudy.isNotEmpty) 'ws': weekStudy,
      if (weekTests.isNotEmpty) 'wt': weekTests,
      if (weeksWon > 0) 'ww': weeksWon,
      'df': dfByDay,
      'qa': qa.map((k, v) => MapEntry(k, v.toJson())),
      'agg': agg.map((k, v) => MapEntry(k, v.toJson())),
      'mi': mistakes.map((k, v) => MapEntry(k, v.toJson())),
      'nr': notesRead,
      'rd': readByDay,
      'os': olSeen,
      'od': olByDay,
      'ob': olBlock,
      'qb': quizBest,
      'sg': starsGiven,
      'bb': bossBest,
      'dd': doneByDay.map((k, v) => MapEntry(k, v.toList())),
      'tests': [for (final t in tests.take(300)) t.toJson()],
      'lt': lastTopic,
      'sh': shieldedDays.toList(),
    };
  }

  void _save() {
    _store.writeLater(_key, _json);
    notifyListeners();
  }

  // ------------------------------------------------------------ उत्तर दर्ज
  void _bump(String key, bool isNew, bool correct, bool? prevLast) {
    final a = agg.putIfAbsent(key, () => Agg(0, 0));
    if (isNew) {
      a.attempted++;
      if (correct) a.lastCorrect++;
    } else {
      a.lastCorrect += (correct ? 1 : 0) - (prevLast == true ? 1 : 0);
    }
  }

  /// एक प्रश्न का उत्तर। [save]=false हो तो कई उत्तरों के बाद [commit] बुलाएँ।
  void answer(String exam, Question q, bool correct, {bool save = true}) {
    final prev = qa[q.id];
    final isNew = prev == null;
    final prevLast = prev?.last;
    final s = prev ?? QStat(0, 0, false);
    s.n++;
    if (correct) s.c++;
    s.last = correct;
    qa[q.id] = s;
    if (q.topic != null) _studied(exam, q.topic!, 2, 1);
    if (q.topic != null) _bump('$exam|t:${q.topic}', isNew, correct, prevLast);
    if (q.chapter != null) _bump('$exam|c:${q.chapter}', isNew, correct, prevLast);
    _bump('$exam|s:${q.subject}', isNew, correct, prevLast);
    _spaced(exam, q, correct);
    final d = dfByDay.putIfAbsent(_today, () => List.filled(6, 0));
    final i = (q.df.clamp(1, 3) - 1) * 2;
    d[i]++;
    if (correct) d[i + 1]++;
    if (save) _save();
  }

  void commit() => _save();

  void _spaced(String exam, Question q, bool correct) {
    final today = _today;
    final m = mistakes[q.id];
    final tomorrow = dayKey(_clock.now().add(const Duration(days: 1)));
    if (!correct) {
      if (m == null || m.pakka) {
        mistakes[q.id] = Mistake(q.id, exam, q.subject, q.topic, today, tomorrow);
      } else if (m.due.compareTo(today) <= 0) {
        // दोहराने के दिन ग़लत: क्रम आगे बढ़ता है पर लगातार-सही की गिनती शून्य
        m.reviews++;
        m.streak = 0;
        m.due = dayKey(_clock.now().add(Duration(days: Mistake.intervals[min(m.reviews, 2)])));
      } else {
        // दोहराने के दिन से पहले फिर ग़लत: नए सिरे से (कल)
        m.reviews = 0;
        m.streak = 0;
        m.due = tomorrow;
      }
      return;
    }
    if (m == null || m.pakka) return;
    if (m.due.compareTo(today) > 0) return; // दोहराने का दिन अभी नहीं आया — गिनती नहीं
    m.reviews++;
    m.streak++;
    if (m.streak >= 2) {
      m.pakka = true;
      _coins.earn('mistake', CoinRules.mistakeFixed, ref: q.id);
    } else {
      m.due = dayKey(_clock.now().add(Duration(days: Mistake.intervals[min(m.reviews, 2)])));
    }
  }

  List<Mistake> dueMistakes(String? exam) {
    final t = _today;
    return mistakes.values.where((m) => !m.pakka && m.due.compareTo(t) <= 0 && (exam == null || m.exam == exam)).toList()
      ..sort((a, b) => a.due.compareTo(b.due));
  }

  List<Mistake> openMistakes(String? exam) => mistakes.values.where((m) => !m.pakka && (exam == null || m.exam == exam)).toList();
  int get pakkaCount => mistakes.values.where((m) => m.pakka).length;
  bool isMistake(String qid) => mistakes[qid]?.pakka == false;

  // ------------------------------------------------------------ महारत
  double? topicMastery(String exam, String topic) => agg['$exam|t:$topic']?.mastery;
  int topicAttempted(String exam, String topic) => agg['$exam|t:$topic']?.attempted ?? 0;
  double? chapterMastery(String exam, String chapter) => agg['$exam|c:$chapter']?.mastery;
  double? subjectMastery(String exam, String subject) => agg['$exam|s:$subject']?.mastery;
  int subjectAttempted(String exam, String subject) => agg['$exam|s:$subject']?.attempted ?? 0;

  bool isWeak(String exam, String topic) {
    final a = agg['$exam|t:$topic'];
    return a != null && a.attempted >= weakMinAttempts && a.mastery! < weakThreshold;
  }

  /// कमज़ोर टॉपिक (<60%, कम-से-कम 5 प्रश्न हल), सबसे कमज़ोर पहले
  List<(String exam, String topic, double mastery)> weakTopics({String? exam}) {
    final out = <(String, String, double)>[];
    agg.forEach((k, a) {
      final i = k.indexOf('|t:');
      if (i < 0) return;
      final e = k.substring(0, i);
      if (exam != null && e != exam) return;
      if (a.attempted >= weakMinAttempts && a.mastery! < weakThreshold) out.add((e, k.substring(i + 3), a.mastery!));
    });
    out.sort((a, b) => a.$3.compareTo(b.$3));
    return out;
  }

  // ------------------------------------------------------------ नोट्स / वन-लाइनर / ⭐
  bool noteRead(String exam, String topic) => notesRead.containsKey('$exam|$topic');
  List<String> readOn(String day) => readByDay[day] ?? const [];
  int get notesToday => readOn(_today).length;

  /// नोट्स पढ़े — उसी टॉपिक पर दिन में एक बार सिक्के
  void markNoteRead(String exam, Topic t) {
    final key = '$exam|${t.id}';
    final list = readByDay.putIfAbsent(_today, () => []);
    if (list.contains(key)) return;
    list.add(key);
    _studied(exam, t.id, 0, 1);
    notesRead.putIfAbsent(key, () => _today);
    _coins.earn('note', CoinRules.noteRead, ref: key);
    _checkStars(exam, t);
    _save();
  }

  int olSeenFor(String exam, String topic) => olSeen['$exam|$topic'] ?? 0;
  int get olToday => olByDay[_today] ?? 0;

  /// वन-लाइनर देखे गए (गिनती बढ़ी)। टॉपिक-मोड में [topic] के साथ उच्चतम index।
  /// [paidLines] = इनमें से कितनी पंक्तियाँ सिक्कों के लायक (असली पढ़ाई, CoinRules.olReadSecPerLine); null = सब।
  /// आज के मिशन की गिनती ([olToday]) [newlySeen] से बढ़ती है, सिक्के केवल [paidLines] से।
  void markOneLiners(int newlySeen, {String? exam, Topic? topic, int? highWater, int? paidLines}) {
    final paid = paidLines ?? newlySeen;
    if (newlySeen <= 0 && paid <= 0 && highWater == null) return;
    if (newlySeen > 0 || paid > 0) {
      olByDay[_today] = (olByDay[_today] ?? 0) + newlySeen;
      olBlock += paid < 0 ? 0 : paid;
      while (olBlock >= 25) {
        olBlock -= 25;
        _coins.earn('ol', CoinRules.oneliners25);
      }
    }
    if (exam != null && topic != null && highWater != null) {
      final k = '$exam|${topic.id}';
      if (highWater > (olSeen[k] ?? 0)) {
        _studied(exam, topic.id, 1, highWater - (olSeen[k] ?? 0));
        olSeen[k] = highWater;
      }
      _checkStars(exam, topic);
    }
    _save();
  }

  void recordTopicQuiz(String exam, Topic t, int pct) {
    final k = '$exam|${t.id}';
    if (pct > (quizBest[k] ?? -1)) quizBest[k] = pct;
    _checkStars(exam, t);
    _save();
  }

  /// ⭐ 1 = नोट्स पढ़े, ⭐ 2 = सारे वन-लाइनर देखे, ⭐ 3 = क्विज़ 80%+
  List<bool> starSteps(String exam, Topic t) => [
        t.hasNotes && noteRead(exam, t.id),
        t.ol > 0 && olSeenFor(exam, t.id) >= t.ol,
        t.q > 0 && (quizBest['$exam|${t.id}'] ?? 0) >= 80,
      ];

  int stars(String exam, Topic t) => starSteps(exam, t).where((x) => x).length;

  void _checkStars(String exam, Topic t) {
    final k = '$exam|${t.id}';
    final steps = starSteps(exam, t);
    var given = starsGiven[k] ?? 0;
    for (var i = 0; i < 3; i++) {
      if (steps[i] && (given & (1 << i)) == 0) {
        given |= 1 << i;
        _coins.earn('star', CoinRules.star, ref: '$k#${i + 1}');
      }
    }
    starsGiven[k] = given;
  }

  void recordBoss(String exam, String chapter, int pct) {
    final k = '$exam|$chapter';
    final first = (bossBest[k] ?? 0) < 80 && pct >= 80;
    if (pct > (bossBest[k] ?? -1)) bossBest[k] = pct;
    if (first) _coins.earn('boss', CoinRules.bossWin, ref: k);
    _save();
  }

  void shieldDay(String day) {
    shieldedDays.add(day);
    _save();
  }

  void setLastTopic(String exam, String topic) {
    lastTopic = '$exam|$topic';
    _save();
  }

  // ------------------------------------------------------------ टेस्ट
  void addTest(TestRecord r) {
    tests.insert(0, r);
    _save();
  }

  bool doneToday(String task) => doneByDay[_today]?.contains(task) ?? false;
  Set<String> get tasksToday => doneByDay[_today] ?? <String>{};

  /// मिशन का काम पूरा — पहली बार पर सिक्के। true = अभी पहली बार।
  bool markTask(String task, {int coins = CoinRules.missionTask}) {
    final s = doneByDay.putIfAbsent(_today, () => <String>{});
    if (!s.add(task)) return false;
    _coins.earn(task == 'mission_all' ? 'mission' : 'task', coins, ref: task);
    _save();
    return true;
  }

  TestRecord? mockForWeek(String exam, String weekKey) {
    for (final t in tests) {
      if (t.kind == 'weekly_mock' && t.exam == exam && t.weekKey == weekKey) return t;
    }
    return null;
  }

  /// लगातार कितने दिन कुछ पढ़ा/किया
  int streak(Set<String> activeDays) {
    var d = dateOnly(_clock.now());
    if (!activeDays.contains(dayKey(d))) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (activeDays.contains(dayKey(d))) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  void reset() {
    qa.clear();
    agg.clear();
    mistakes.clear();
    notesRead.clear();
    readByDay.clear();
    olSeen.clear();
    olByDay.clear();
    olBlock = 0;
    quizBest.clear();
    starsGiven.clear();
    bossBest.clear();
    doneByDay.clear();
    tests = [];
    lastTopic = null;
    shieldedDays.clear();
    weekDone.clear();
    weekStudy.clear();
    weekTests.clear();
    weeksWon = 0;
    notifyListeners();
  }
}
