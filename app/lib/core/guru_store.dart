import 'safe_notifier.dart';
import 'dart:async' show scheduleMicrotask;

import 'package:material_ui/material_ui.dart';

import 'storage.dart';

/// गुरुजी की नींव (चरण 1): जो बातें ऐप पहले दर्ज नहीं करता था — सब इसी फ़ोन में (key `oprep_guru_v1`)।
/// 1) टॉपिक-वार पढ़ाई-समय  2) नोट पूरा होने का संकेत (दिन + समय + उस पल तक का टॉपिक-समय)
/// 3) ऑडियो/वीडियो का हिसाब  4) फ़ीचर की पहली छुअन  5) परीक्षा-तारीख़ और रोज़ का समय (+ ग़ायब रहने के दिन)
/// Study Bot की प्रगति WebView की localStorage में रहती है; उसका छोटा सार [setStudyBot] से यहाँ आता है।
/// सब गिनती असली घटनाओं से है — यहाँ कोई अनुमान या AI नहीं।
class GuruStore extends ChangeNotifier with SafeNotifier {
  GuruStore(this._store, this._clock);
  final Store _store;
  final Clock _clock;
  static const key = 'oprep_guru_v1';

  /// छुए जा सकने वाले फ़ीचर (पहली छुअन यहीं दर्ज होती है)
  static const features = ['notes', 'oneliners', 'test', 'essentials', 'studybot', 'mindmap', 'room', 'aiteacher', 'papergen'];

  static const _maxTopics = 400;

  /// 'exam|topic' -> कुल सेकंड और प्रकार-वार सेकंड
  final Map<String, Map<String, int>> topicSec = {};

  /// 'exam|topic' -> नोट पूरा होने का संकेत
  final Map<String, GuruNoteDone> noteDone = {};

  /// 'exam|topic' -> ऑडियो/वीडियो का हिसाब
  final Map<String, GuruMedia> media = {};

  /// फ़ीचर -> पहली छुअन का दिन
  final Map<String, String> firstTouch = {};

  /// परीक्षा -> परीक्षा-तारीख़ (yyyy-mm-dd), छात्र की अपनी दी हुई
  final Map<String, String> examDate = {};

  /// रोज़ पढ़ने का समय: दिन के कौन-से मिनट (0–1439) और कितने मिनट; null = छात्र ने बताया नहीं
  int? dailyAtMin;
  int? dailyMinutes;

  /// ऐप खुलने के दिन (आख़िरी 90), और पिछली बार से कितने दिन बाद खुला
  final List<String> openDays = [];
  int lastGapDays = 0;

  /// Study Bot का सार (streak, आज के उत्तर, ग़लत, बुकमार्क…)
  Map<String, int> studyBot = {};
  String? studyBotAt;

  String get _today => dayKey(_clock.now());

  void load() {
    final j = _store.read(key);
    if (j == null) return;
    try {
      (j['ts'] as Map? ?? const {}).forEach((k, v) {
        if (v is Map) topicSec['$k'] = intMap(v);
      });
      (j['nd'] as Map? ?? const {}).forEach((k, v) => noteDone['$k'] = GuruNoteDone.fromJson((v as Map).cast<String, dynamic>()));
      (j['md'] as Map? ?? const {}).forEach((k, v) => media['$k'] = GuruMedia.fromJson((v as Map).cast<String, dynamic>()));
      (j['ft'] as Map? ?? const {}).forEach((k, v) => firstTouch['$k'] = '$v');
      (j['ed'] as Map? ?? const {}).forEach((k, v) => examDate['$k'] = '$v');
      dailyAtMin = (j['at'] as num?)?.toInt();
      dailyMinutes = (j['dm'] as num?)?.toInt();
      openDays.addAll(List<String>.from(j['od'] as List? ?? const []));
      lastGapDays = (j['gap'] as num?)?.toInt() ?? 0;
      studyBot = intMap(j['sb']);
      studyBotAt = j['sba'] as String?;
    } catch (_) {/* ख़राब/पुराना डेटा — जितना पढ़ा गया उतना */}
  }

  Map<String, Object?> _json() => {
        'ts': topicSec,
        'nd': noteDone.map((k, v) => MapEntry(k, v.toJson())),
        'md': media.map((k, v) => MapEntry(k, v.toJson())),
        'ft': firstTouch,
        'ed': examDate,
        'at': dailyAtMin,
        'dm': dailyMinutes,
        'od': openDays,
        'gap': lastGapDays,
        'sb': studyBot,
        'sba': studyBotAt,
      };

  void _save({bool now = false}) {
    if (now) {
      _store.write(key, _json());
    } else {
      _store.writeLater(key, _json);
    }
    _notifySoon();
  }

  /// सूचना अगले microtask में, एक बार: हुक build (StudyZone.initState) और dispose (StudyTracker.exit) के बीच भी
  /// बुलाए जाते हैं — तब सीधा notifyListeners "setState during build"/locked-tree गड़बड़ी देता है।
  bool _notifyQueued = false;
  bool _disposed = false;
  void _notifySoon() {
    if (_notifyQueued) return;
    _notifyQueued = true;
    scheduleMicrotask(() {
      _notifyQueued = false;
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // ---------------------------------------------------------------- 1) टॉपिक-वार समय
  /// StudyTracker हर जुड़ी अवधि पर बुलाता है। [topic] = 'exam|topicId'; null (टॉपिक के बिना स्क्रीन) = कुछ नहीं।
  void addTopicSeconds(String? topic, String kind, int sec) {
    if (topic == null || sec <= 0) return;
    if (!topicSec.containsKey(topic) && topicSec.length >= _maxTopics) {
      // सबसे कम समय वाला टॉपिक हटे — फ़ोन की जगह बँधी रहे
      final least = topicSec.entries.reduce((a, b) => (a.value['all'] ?? 0) <= (b.value['all'] ?? 0) ? a : b).key;
      topicSec.remove(least);
    }
    final m = topicSec.putIfAbsent(topic, () => {});
    m['all'] = (m['all'] ?? 0) + sec;
    m[kind] = (m[kind] ?? 0) + sec;
    m['day'] = _dayNum();
    _save();
  }

  int topicSeconds(String exam, String topic) => topicSec['$exam|$topic']?['all'] ?? 0;

  int _dayNum() {
    final d = dateOnly(_clock.now());
    return d.year * 10000 + d.month * 100 + d.day;
  }

  // ---------------------------------------------------------------- 2) नोट पूरा होने का संकेत
  /// नोट पूरा पढ़ा (Progress.markNoteRead के साथ)। पहली बार का दिन/समय ही रहता है; दोबारा पढ़ने पर [again] बढ़ता है।
  void markNoteDone(String exam, String topicId) {
    final ref = '$exam|$topicId';
    final now = _clock.now();
    final prev = noteDone[ref];
    if (prev != null) {
      prev.again++;
    } else {
      noteDone[ref] = GuruNoteDone(day: dayKey(now), atMin: now.hour * 60 + now.minute, secAtDone: topicSec[ref]?['notes'] ?? 0);
    }
    _save();
  }

  // ---------------------------------------------------------------- 3) ऑडियो/वीडियो
  /// ऑडियो चला: [listenedSec] = इस बार असल में कितना सुना (रुकने/ख़त्म होने/स्क्रीन बंद होने पर)
  void addAudio(String topic, {required int listenedSec, bool completed = false, bool newPlay = true}) {
    final m = media.putIfAbsent(topic, GuruMedia.new);
    if (newPlay) m.audioPlays++;
    m.audioSec += listenedSec.clamp(0, 6 * 3600);
    if (completed) m.audioDone++;
    m.lastDay = _today;
    firstTouch.putIfAbsent('audio', () => _today);
    _save();
  }

  /// वीडियो का बटन दबा (वीडियो बाहर के प्लेयर में खुलता है, इसलिए देखा-समय नहीं, केवल दबाने की गिनती)
  void addVideoTap(String topic) {
    final m = media.putIfAbsent(topic, GuruMedia.new);
    m.videoTaps++;
    m.lastDay = _today;
    firstTouch.putIfAbsent('video', () => _today);
    _save();
  }

  // ---------------------------------------------------------------- 4) फ़ीचर की पहली छुअन
  void touchFeature(String id) {
    if (firstTouch.containsKey(id)) return;
    firstTouch[id] = _today;
    _save();
  }

  bool touched(String id) => firstTouch.containsKey(id);

  /// अब तक न छुए (सुझाव के लिए), तय क्रम में
  List<String> get untouched => [for (final f in features) if (!firstTouch.containsKey(f)) f];

  // ---------------------------------------------------------------- 5) तारीख़ें / रोज़ का समय / ग़ायब दिन
  void setExamDate(String exam, String? day) {
    if (day == null) {
      examDate.remove(exam);
    } else {
      examDate[exam] = day;
    }
    _save(now: true);
  }

  void setDailyPlan({int? atMin, int? minutes}) {
    dailyAtMin = atMin?.clamp(0, 1439);
    dailyMinutes = minutes?.clamp(10, 16 * 60);
    _save(now: true);
  }

  /// ऐप खुलने पर (AppState.load) — पिछली बार से कितने दिन बाद, यहीं हिसाब
  void noteOpen() {
    final today = _today;
    if (openDays.isNotEmpty && openDays.last == today) return;
    lastGapDays = openDays.isEmpty ? 0 : dateOnly(_clock.now()).difference(parseDay(openDays.last)).inDays;
    openDays.add(today);
    if (openDays.length > 90) openDays.removeRange(0, openDays.length - 90);
    _save(now: true);
  }

  /// परीक्षा तक बचे दिन (आज समेत नहीं); तारीख़ न हो या बीत चुकी हो तो null
  int? daysToExam(String exam) {
    final d = examDate[exam];
    if (d == null) return null;
    try {
      final n = parseDay(d).difference(dateOnly(_clock.now())).inDays;
      return n < 0 ? null : n;
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------- Study Bot सार
  /// WebView से आया सार (संख्याएँ ही; चैट का पाठ नहीं आता)
  void setStudyBot(Map<String, int> s) {
    studyBot = s;
    studyBotAt = _today;
    firstTouch.putIfAbsent('studybot', () => _today);
    _save();
  }

  void reset() {
    topicSec.clear();
    noteDone.clear();
    media.clear();
    firstTouch.clear();
    examDate.clear();
    dailyAtMin = null;
    dailyMinutes = null;
    openDays.clear();
    lastGapDays = 0;
    studyBot = {};
    studyBotAt = null;
    notifyListeners();
  }
}

class GuruNoteDone {
  GuruNoteDone({required this.day, required this.atMin, required this.secAtDone, this.again = 0});
  final String day;
  final int atMin, secAtDone;
  int again;
  Map<String, Object?> toJson() => {'d': day, 'm': atMin, 's': secAtDone, if (again > 0) 'a': again};
  static GuruNoteDone fromJson(Map<String, dynamic> j) => GuruNoteDone(
      day: '${j['d']}', atMin: (j['m'] as num?)?.toInt() ?? 0, secAtDone: (j['s'] as num?)?.toInt() ?? 0, again: (j['a'] as num?)?.toInt() ?? 0);
}

class GuruMedia {
  GuruMedia();
  int audioPlays = 0, audioSec = 0, audioDone = 0, videoTaps = 0;
  String? lastDay;
  Map<String, Object?> toJson() => {'ap': audioPlays, 'as': audioSec, 'ad': audioDone, 'vt': videoTaps, 'l': lastDay};
  static GuruMedia fromJson(Map<String, dynamic> j) => GuruMedia()
    ..audioPlays = (j['ap'] as num?)?.toInt() ?? 0
    ..audioSec = (j['as'] as num?)?.toInt() ?? 0
    ..audioDone = (j['ad'] as num?)?.toInt() ?? 0
    ..videoTaps = (j['vt'] as num?)?.toInt() ?? 0
    ..lastDay = j['l'] as String?;
}
