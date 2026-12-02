import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'coins.dart';
import 'storage.dart';

/// पढ़ाई का समय — **सिर्फ़ ऐप की study screens** (नोट्स, वन-लाइनर, क्विज़/टेस्ट) पर गिना जाता है
/// (निदेशक का फ़ैसला)। 3 मिनट तक स्क्रीन न छुई तो गिनती रुक जाती है (idle stop)।
/// ब्रेक ज़ोन/खेल का समय नहीं जुड़ता। अपनी किताब वाली self-study अलग रखी जाती है
/// (रिपोर्ट में दिखती है; सिक्के/लीडरबोर्ड में नहीं)।
class StudyTracker extends ChangeNotifier with WidgetsBindingObserver {
  StudyTracker(this._store, this._clock, this._coins);
  final Store _store;
  final Clock _clock;
  final CoinLedger _coins;
  static const _key = 'oprep_study_v2';

  static const idleLimit = Duration(minutes: 3);
  static const coinBlock = 60; // सेकंड = 1 मिनट (निदेशक, 29 नवंबर 2026)
  static const dailyTargetSec = 4 * 3600; // रोज़ 4 घंटे (निदेशक)

  final Map<String, int> secondsByDay = {};
  final Map<String, Map<String, int>> kindByDay = {}; // day -> kind -> seconds
  final List<SelfStudyEntry> selfStudy = [];
  int blockSec = 0; // 1-मिनट के सिक्का-खंड की प्रगति
  int totalSeconds = 0;

  int _zones = 0;
  final List<String> _kinds = [];
  DateTime? _lastTouch;
  bool _resumed = true;
  Timer? _timer;
  int _lastNotifiedMinute = -1;

  bool get counting => _zones > 0 && _resumed && _lastTouch != null && _clock.now().difference(_lastTouch!) <= idleLimit;
  bool get inZone => _zones > 0;

  void load() {
    final j = _store.read(_key);
    WidgetsBinding.instance.addObserver(this);
    if (j == null) return;
    secondsByDay
      ..clear()
      ..addAll(intMap(j['days']));
    kindByDay.clear();
    (j['kinds'] as Map? ?? const {}).forEach((k, v) => kindByDay['$k'] = intMap(v));
    selfStudy
      ..clear()
      ..addAll([for (final e in (j['self'] as List? ?? const [])) SelfStudyEntry.fromJson(e as Map<String, dynamic>)]);
    blockSec = ((j['block'] as num?)?.toInt() ?? 0) % coinBlock; // पुराने 5-मिनट खंड से आया बचा हिस्सा
    totalSeconds = secondsByDay.values.fold(0, (a, b) => a + b);
  }

  Map<String, Object?> _json() => {
        'days': secondsByDay,
        'kinds': kindByDay,
        'self': [for (final e in selfStudy) e.toJson()],
        'block': blockSec,
      };

  void _save() => _store.writeLater(_key, _json);

  /// ऐप की जड़ में Listener हर टच पर इसे बुलाता है।
  void touch() {
    _lastTouch = _clock.now();
  }

  /// study screen खुली (StudyZone mount)
  void enter(String kind) {
    _zones++;
    _kinds.add(kind);
    _lastTouch ??= _clock.now();
    touch();
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  void exit(String kind) {
    _zones = (_zones - 1).clamp(0, 1 << 20);
    _kinds.remove(kind);
    if (_zones == 0) {
      _timer?.cancel();
      _timer = null;
      _save();
      // dispose के दौरान बुलाया जाता है — widget tree locked होता है, इसलिए अगले microtask में
      scheduleMicrotask(() {
        if (!_disposed) notifyListeners();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    if (_resumed) touch();
    if (!_resumed) _save();
  }

  /// हर सेकंड (टेस्ट में सीधे बुलाएँ)। गिनती तभी जब study screen खुली, ऐप सामने, और
  /// आख़िरी टच 3 मिनट के भीतर।
  void tick([int seconds = 1]) {
    if (!counting) return;
    final now = _clock.now();
    final d = dayKey(now);
    secondsByDay[d] = (secondsByDay[d] ?? 0) + seconds;
    final kind = _kinds.isEmpty ? 'other' : _kinds.last;
    final km = kindByDay.putIfAbsent(d, () => {});
    km[kind] = (km[kind] ?? 0) + seconds;
    totalSeconds += seconds;
    blockSec += seconds;
    while (blockSec >= coinBlock) {
      blockSec -= coinBlock;
      _coins.earn('study', CoinRules.studyPerMin);
    }
    _save();
    final minute = totalSeconds ~/ 60;
    if (minute != _lastNotifiedMinute) {
      _lastNotifiedMinute = minute;
      notifyListeners();
    }
  }

  /// ऐप के बाहर गिना पढ़ाई-समय (जैसे OP आर्केड के सीखने वाले खेल: ArcadeResult.countsAsStudy) —
  /// वही 2 सिक्के/मिनट और 4 घंटे का लक्ष्य
  void creditStudy(int seconds, String kind) {
    if (seconds <= 0) return;
    final d = dayKey(_clock.now());
    secondsByDay[d] = (secondsByDay[d] ?? 0) + seconds;
    final km = kindByDay.putIfAbsent(d, () => {});
    km[kind] = (km[kind] ?? 0) + seconds;
    totalSeconds += seconds;
    blockSec += seconds;
    while (blockSec >= coinBlock) {
      blockSec -= coinBlock;
      _coins.earn('study', CoinRules.studyPerMin, popup: false);
    }
    _save();
    notifyListeners();
  }

  int secondsOn(DateTime day) => secondsByDay[dayKey(day)] ?? 0;
  int get todaySeconds => secondsOn(_clock.now());

  /// सप्ताह = सोमवार से रविवार
  int get weekSeconds {
    final now = dateOnly(_clock.now());
    final monday = now.subtract(Duration(days: now.weekday - 1));
    var s = 0;
    for (var i = 0; i < 7; i++) {
      s += secondsOn(monday.add(Duration(days: i)));
    }
    return s;
  }

  int get monthSeconds {
    final now = _clock.now();
    final prefix = dayKey(now).substring(0, 7);
    return secondsByDay.entries.where((e) => e.key.startsWith(prefix)).fold(0, (a, e) => a + e.value);
  }

  int get allSeconds => totalSeconds;

  /// पिछले n दिनों का समय (चार्ट के लिए), पुराना पहले
  List<int> lastDays(int n) {
    final now = dateOnly(_clock.now());
    return [for (var i = n - 1; i >= 0; i--) secondsOn(now.subtract(Duration(days: i)))];
  }

  // ---- self-study (अपनी किताब) — अलग हिसाब
  void addSelfStudy(int minutes, String note) {
    if (minutes <= 0) return;
    selfStudy.insert(0, SelfStudyEntry(dayKey(_clock.now()), minutes, note.trim()));
    _save();
    notifyListeners();
  }

  void removeSelfStudy(SelfStudyEntry e) {
    selfStudy.remove(e);
    _save();
    notifyListeners();
  }

  int selfMinutesSince(DateTime from) {
    final k = dayKey(from);
    return selfStudy.where((e) => e.day.compareTo(k) >= 0).fold(0, (a, e) => a + e.minutes);
  }

  int get selfToday => selfStudy.where((e) => e.day == dayKey(_clock.now())).fold(0, (a, e) => a + e.minutes);
  int get selfAll => selfStudy.fold(0, (a, e) => a + e.minutes);

  void reset() {
    secondsByDay.clear();
    kindByDay.clear();
    selfStudy.clear();
    blockSec = 0;
    totalSeconds = 0;
    notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

class SelfStudyEntry {
  SelfStudyEntry(this.day, this.minutes, this.note);
  final String day;
  final int minutes;
  final String note;
  Map<String, Object> toJson() => {'d': day, 'm': minutes, 'n': note};
  static SelfStudyEntry fromJson(Map<String, dynamic> j) =>
      SelfStudyEntry(j['d'] as String, (j['m'] as num).toInt(), (j['n'] as String?) ?? '');
}
