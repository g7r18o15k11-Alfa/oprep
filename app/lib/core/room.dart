import 'package:material_ui/material_ui.dart';

import 'storage.dart';
import 'study_time.dart';

enum RoomStatus { green, yellow, red }

/// टाइमर ख़त्म/रुकने पर सार (REPORT §6.1, f6): मिनट · सिक्के · टॉपिक। सिक्के ledger से (start–end के बीच कमाए)।
class RoomSummary {
  const RoomSummary({required this.startMs, required this.endMs, required this.studiedSec, required this.goalSec, required this.topics, required this.reached, this.surprise = 0});
  final int startMs, endMs, studiedSec, goalSec;

  /// 'exam|topicId' — इस टाइमर में खोले टॉपिक (क्रम से)
  final List<String> topics;
  final bool reached;

  /// सरप्राइज़ बक्से के बोनस सिक्के (0 = नहीं मिला)
  final int surprise;
  Map<String, Object?> toJson() => {'s': startMs, 'e': endMs, 'sec': studiedSec, 'g': goalSec, 't': topics, 'r': reached, 'x': surprise};
  static RoomSummary? fromJson(Object? j) => j is Map
      ? RoomSummary(
          startMs: (j['s'] as num).toInt(),
          endMs: (j['e'] as num).toInt(),
          studiedSec: (j['sec'] as num).toInt(),
          goalSec: (j['g'] as num?)?.toInt() ?? 0,
          topics: [for (final x in (j['t'] as List? ?? const [])) '$x'],
          reached: j['r'] == true,
          surprise: (j['x'] as num?)?.toInt() ?? 0)
      : null;
}

/// स्टडी रूम सत्र: custom लक्ष्य (घंटे + मिनट)। समय = इस सत्र में ऐप की study screens पर असली पढ़ाई।
/// "पढ़ाई छोड़ी" नियम (निदेशक + Claude का तरीका): ऐप से बाहर ≤2 मिनट = 🟢, 2–5 मिनट = 🟡 (उस समय के
/// सिक्के नहीं — बाहर रहते पढ़ाई गिनती ही नहीं), 5 मिनट से ज़्यादा या टाइमर रोका = 🔴।
/// कौन-सा ऐप खोला — न पहचाना जाता है, न पूछा (कोई अतिरिक्त permission नहीं)।
class RoomSession extends ChangeNotifier with WidgetsBindingObserver {
  RoomSession(this._store, this._clock, this._tracker);
  final Store _store;
  final Clock _clock;
  final StudyTracker _tracker;
  static const _key = 'oprep_room_v2';
  static const greenAway = Duration(minutes: 2);
  static const redAway = Duration(minutes: 5);
  static const breakEvery = Duration(hours: 1);

  int? startMs;
  int goalSec = 0;
  int startStudySec = 0;
  int? awayStartMs;
  int lastAwaySec = 0;
  int totalAwaySec = 0;
  RoomStatus status = RoomStatus.green;
  bool endedRed = false;
  int? lastBreakMs; // ब्रेक ज़ोन: 1 घंटे में 1 बार
  int sessionsDone = 0;

  /// इस टाइमर में खोले टॉपिक ('exam|topic'), और पिछला सार (popup/कार्ड)
  List<String> topics = [];
  RoomSummary? lastSummary;

  /// सरप्राइज़ बक्सा आख़िरी बार किस दिन (दिन में अधिकतम 1)
  String? surpriseDay;

  /// StudyZone (नोट्स/वन-लाइनर/क्विज़) खुलते ही — टाइमर चालू हो तो टॉपिक याद
  void noteTopic(String key) {
    if (!active || topics.contains(key)) return;
    topics.add(key);
    _save();
  }

  bool get active => startMs != null;

  /// v0.3.8 (निदेशक): घड़ी रोकी — तब तक की पढ़ाई ([_tracker] का कुल) याद; रुके रहते गिनती नहीं बढ़ती
  int? pausedAtStudy;
  bool get paused => active && pausedAtStudy != null;
  int get studiedSec => active ? ((pausedAtStudy ?? _tracker.totalSeconds) - startStudySec).clamp(0, 1 << 30) : 0;
  bool get goalReached => active && studiedSec >= goalSec;
  double get progress => goalSec == 0 ? 0 : (studiedSec / goalSec).clamp(0, 1).toDouble();

  void load() {
    WidgetsBinding.instance.addObserver(this);
    final j = _store.read(_key);
    if (j == null) return;
    startMs = (j['start'] as num?)?.toInt();
    goalSec = (j['goal'] as num?)?.toInt() ?? 0;
    startStudySec = (j['s0'] as num?)?.toInt() ?? 0;
    awayStartMs = (j['away'] as num?)?.toInt();
    lastAwaySec = (j['la'] as num?)?.toInt() ?? 0;
    totalAwaySec = (j['ta'] as num?)?.toInt() ?? 0;
    status = RoomStatus.values[(j['st'] as num?)?.toInt() ?? 0];
    endedRed = j['red'] == true;
    lastBreakMs = (j['brk'] as num?)?.toInt();
    sessionsDone = (j['done'] as num?)?.toInt() ?? 0;
    topics = [for (final x in (j['tp'] as List? ?? const [])) '$x'];
    lastSummary = RoomSummary.fromJson(j['sum']);
    surpriseDay = j['sx'] as String?;
    pausedAtStudy = (j['pz'] as num?)?.toInt();
    // ऐप बंद रहते समय बीता — लौटते ही नियम लागू
    if (awayStartMs != null) _returned();
  }

  void _save() => _store.write(_key, {
        'start': startMs, 'goal': goalSec, 's0': startStudySec, 'away': awayStartMs, 'la': lastAwaySec, 'ta': totalAwaySec,
        'st': status.index, 'red': endedRed, 'brk': lastBreakMs, 'done': sessionsDone,
        'tp': topics, if (lastSummary != null) 'sum': lastSummary!.toJson(), if (surpriseDay != null) 'sx': surpriseDay,
        if (pausedAtStudy != null) 'pz': pausedAtStudy,
      });

  /// v0.3.8: घड़ी रोकें (पढ़ाई-समय/सिक्के ऐप की study screens से वैसे ही; बस इस घड़ी की गिनती रुकती है)
  void pause() {
    if (!active || paused) return;
    pausedAtStudy = _tracker.totalSeconds;
    awayStartMs = null;
    _save();
    notifyListeners();
  }

  /// रुकी घड़ी फिर चलाएँ — रुके समय में हुई पढ़ाई इस घड़ी में नहीं जुड़ती
  void resume() {
    if (!paused) return;
    startStudySec += _tracker.totalSeconds - pausedAtStudy!;
    pausedAtStudy = null;
    _save();
    notifyListeners();
  }

  /// v0.3.8: घड़ी शून्य से — इस सत्र का सार/मिशन नहीं (मिली पढ़ाई और सिक्के वैसे ही रहते हैं)
  void resetClock() {
    startMs = null;
    pausedAtStudy = null;
    awayStartMs = null;
    status = RoomStatus.green;
    endedRed = false;
    topics = [];
    _save();
    notifyListeners();
  }

  void start(int seconds) {
    startMs = _clock.now().millisecondsSinceEpoch;
    goalSec = seconds;
    startStudySec = _tracker.totalSeconds;
    awayStartMs = null;
    lastAwaySec = 0;
    totalAwaySec = 0;
    status = RoomStatus.green;
    endedRed = false;
    topics = [];
    lastSummary = null;
    pausedAtStudy = null;
    _save();
    notifyListeners();
  }

  /// सार दिखा दिया — कार्ड हटाएँ
  void dismissSummary() {
    lastSummary = null;
    _save();
    notifyListeners();
  }

  /// रोका (या 🔴 पर अपने-आप)। true = लक्ष्य पूरा हुआ था।
  bool stop({bool red = false, int surprise = 0}) {
    final reached = goalReached;
    if (active) {
      lastSummary = RoomSummary(
          startMs: startMs!, endMs: _clock.now().millisecondsSinceEpoch, studiedSec: studiedSec, goalSec: goalSec, topics: List.of(topics), reached: reached, surprise: surprise);
    }
    if (reached) sessionsDone++;
    startMs = null;
    pausedAtStudy = null;
    awayStartMs = null;
    status = red || !reached ? RoomStatus.red : RoomStatus.green;
    endedRed = red;
    _save();
    notifyListeners();
    return reached;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!active) return;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (paused) return; // रुकी घड़ी: बाहर जाना ठीक
      awayStartMs ??= _clock.now().millisecondsSinceEpoch;
      _save();
    } else if (state == AppLifecycleState.resumed) {
      _returned();
    }
  }

  /// ऐप पर लौटे — बाहर बिताए समय से स्थिति (टेस्ट भी सीधे बुलाते हैं)
  void markAway() {
    if (!active) return;
    awayStartMs ??= _clock.now().millisecondsSinceEpoch;
    _save();
  }

  void _returned() {
    if (awayStartMs == null) return;
    if (paused) {
      awayStartMs = null;
      return;
    }
    final away = Duration(milliseconds: _clock.now().millisecondsSinceEpoch - awayStartMs!);
    awayStartMs = null;
    lastAwaySec = away.inSeconds;
    totalAwaySec += away.inSeconds;
    if (away > redAway) {
      status = RoomStatus.red;
      stop(red: true);
      return;
    }
    status = away > greenAway ? RoomStatus.yellow : RoomStatus.green;
    _save();
    notifyListeners();
  }

  void returned() => _returned();

  /// लक्ष्य पूरा होते ही (UI बुलाता है)
  void clearYellow() {
    if (status == RoomStatus.yellow) {
      status = RoomStatus.green;
      _save();
      notifyListeners();
    }
  }

  // ---- ब्रेक ज़ोन ताला (1 घंटे में 1 बार)
  Duration? breakLockLeft() {
    if (lastBreakMs == null) return null;
    final left = Duration(milliseconds: lastBreakMs! + breakEvery.inMilliseconds - _clock.now().millisecondsSinceEpoch);
    return left.isNegative || left == Duration.zero ? null : left;
  }

  bool openBreak() {
    if (breakLockLeft() != null) return false;
    lastBreakMs = _clock.now().millisecondsSinceEpoch;
    _save();
    notifyListeners();
    return true;
  }

  void reset() {
    startMs = null;
    goalSec = 0;
    awayStartMs = null;
    lastAwaySec = 0;
    totalAwaySec = 0;
    status = RoomStatus.green;
    endedRed = false;
    lastBreakMs = null;
    sessionsDone = 0;
    topics = [];
    lastSummary = null;
    surpriseDay = null;
    pausedAtStudy = null;
    notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
