import 'safe_notifier.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'coins.dart';
import 'storage.dart';

/// पढ़ाई का समय — **सिर्फ़ ऐप की study screens** (नोट्स, वन-लाइनर, क्विज़/टेस्ट) पर गिना जाता है
/// (निदेशक का फ़ैसला)। 3 मिनट तक स्क्रीन न छुई तो गिनती रुक जाती है (idle stop)।
/// ब्रेक ज़ोन/खेल का समय नहीं जुड़ता। अपनी किताब वाली self-study अलग रखी जाती है
/// (रिपोर्ट में दिखती है; सिक्के/लीडरबोर्ड में नहीं)।
class StudyTracker extends ChangeNotifier with SafeNotifier, WidgetsBindingObserver {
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

  /// दिन → 24 घंटों के सेकंड (प्रगति का "किस घंटे कितना पढ़ा" चार्ट; 27 दिसं से नाप शुरू, इसलिए पुराने दिन ख़ाली)
  final Map<String, List<int>> hoursByDay = {};
  static const hourDaysKept = 30;

  final List<SelfStudyEntry> selfStudy = [];
  int blockSec = 0; // 1-मिनट के सिक्का-खंड की प्रगति
  int totalSeconds = 0;

  int _zones = 0;
  final List<String> _kinds = [];

  /// _kinds के साथ-साथ: हर खुली study screen का टॉपिक ('exam|topicId') या null — गुरुजी का टॉपिक-वार समय
  final List<String?> _topics = [];

  /// हर जुड़ी अवधि पर (टॉपिक, प्रकार, सेकंड); AppState इसे GuruStore से जोड़ता है
  void Function(String? topic, String kind, int sec)? onSeconds;
  DateTime? _lastTouch;
  bool _resumed = true;
  Timer? _timer;
  int _lastNotifiedMinute = -1;

  /// दौर 2 (निदेशक: "नोट्स की स्टॉप-वॉच चलती ही नहीं, मिली-सेकंड तक चले"): गिनती अब असली बीते समय (wall-clock) से।
  /// पहले हर `Timer.periodic` की धड़कन पर +1 सेकंड जुड़ता था — फ़ोन पर timer देर से/छूटकर चले तो घड़ी रुकती-अटकती थी,
  /// और मिली-सेकंड तो थे ही नहीं (घड़ी अंदाज़े से सौवाँ हिस्सा बनाती थी)। अब [_markFrom] = जहाँ तक समय गिना जा चुका;
  /// हर tick/पढ़ाई-स्क्रीन बंद/ऐप पीछे जाने पर `min(अभी, आख़िरी टच + idle सीमा) − _markFrom` जुड़ता है।
  /// [_carryMs] = पूरे सेकंड से बचा हिस्सा (सेकंड/सिक्कों की पुरानी इकाई वही रहती है)।
  DateTime? _markFrom;
  int _carryMs = 0;

  bool get counting => _zones > 0 && _resumed && _lastTouch != null && _clock.now().difference(_lastTouch!) <= idleLimit;
  bool get inZone => _zones > 0;

  /// गिनती का आख़िरी पल: अभी, या (idle हो चुके तो) आख़िरी टच + 3 मिनट
  DateTime _countEnd(DateTime now) {
    final cap = _lastTouch!.add(idleLimit);
    return now.isAfter(cap) ? cap : now;
  }

  /// अभी तक बिना जुड़ा (चालू हिस्सा) — मिली-सेकंड
  int get _pendingMs {
    final from = _markFrom;
    if (from == null || _zones == 0 || !_resumed || _lastTouch == null) return 0;
    final d = _countEnd(_clock.now()).difference(from).inMilliseconds;
    return d > 0 ? d : 0;
  }

  /// आज की असली पढ़ाई, मिली-सेकंड तक (घड़ी इसी को दिखाती है; हर फ़्रेम पढ़ सकते हैं — कुछ लिखता नहीं)
  int get todayMs => todaySeconds * 1000 + _carryMs + _pendingMs;

  /// कुल असली पढ़ाई, मिली-सेकंड तक (स्टडी रूम का "पढ़ा हुआ" हिस्सा)
  int get totalMs => totalSeconds * 1000 + _carryMs + _pendingMs;

  /// [_markFrom] से [now] (idle-सीमा तक) का समय जोड़ें
  void _accrue(DateTime now) {
    final from = _markFrom;
    if (from == null || _zones == 0 || !_resumed || _lastTouch == null) return;
    final end = _countEnd(now);
    final d = end.difference(from).inMilliseconds;
    if (d <= 0) return;
    _markFrom = end;
    _carryMs += d;
    final sec = _carryMs ~/ 1000;
    if (sec > 0) {
      _carryMs -= sec * 1000;
      _addSeconds(sec, now);
    }
  }

  void load() {
    final j = _store.read(_key);
    WidgetsBinding.instance.addObserver(this);
    if (j == null) return;
    secondsByDay
      ..clear()
      ..addAll(intMap(j['days']));
    kindByDay.clear();
    (j['kinds'] as Map? ?? const {}).forEach((k, v) => kindByDay['$k'] = intMap(v));
    hoursByDay.clear();
    (j['hours'] as Map? ?? const {}).forEach((k, v) {
      if (v is List && v.length == 24) hoursByDay['$k'] = [for (final x in v) (x as num).toInt()];
    });
    selfStudy
      ..clear()
      ..addAll([for (final e in (j['self'] as List? ?? const [])) SelfStudyEntry.fromJson(e as Map<String, dynamic>)]);
    blockSec = ((j['block'] as num?)?.toInt() ?? 0) % coinBlock; // पुराने 5-मिनट खंड से आया बचा हिस्सा
    totalSeconds = secondsByDay.values.fold(0, (a, b) => a + b);
  }

  Map<String, Object?> _json() => {
        'days': secondsByDay,
        'kinds': kindByDay,
        if (hoursByDay.isNotEmpty) 'hours': hoursByDay,
        'self': [for (final e in selfStudy) e.toJson()],
        'block': blockSec,
      };

  void _save() => _store.writeLater(_key, _json);

  /// ऐप की जड़ में Listener हर टच पर इसे बुलाता है।
  void touch() {
    final now = _clock.now();
    // idle के बाद पहला टच: पिछला हिस्सा (idle-सीमा तक) जोड़ें, नई गिनती अभी से — बीच का idle समय नहीं जुड़ता
    if (_lastTouch == null || now.difference(_lastTouch!) > idleLimit) {
      if (_lastTouch != null) _accrue(now);
      if (_zones > 0 && _resumed) _markFrom = now;
    }
    _lastTouch = now;
  }

  /// study screen खुली (StudyZone mount)
  void enter(String kind, {String? topic}) {
    final now = _clock.now();
    if (_zones > 0) _accrue(now);
    _zones++;
    _kinds.add(kind);
    _topics.add(topic);
    _lastTouch ??= now;
    touch();
    if (_zones == 1 || _markFrom == null) _markFrom = now;
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  /// उसी पढ़ाई-क्षेत्र में टॉपिक बदला (जैसे मास्टर रीडर में ALFA → NCERT नोट): अब तक का समय पुराने टॉपिक में, आगे का नए में
  void retopic(String kind, String? topic) {
    final ki = _kinds.lastIndexOf(kind);
    if (ki < 0 || _topics[ki] == topic) return;
    if (_zones > 0) _accrue(_clock.now());
    _topics[ki] = topic;
  }

  void exit(String kind) {
    _accrue(_clock.now());
    _zones = (_zones - 1).clamp(0, 1 << 20);
    final ki = _kinds.lastIndexOf(kind);
    if (ki >= 0) {
      _kinds.removeAt(ki);
      _topics.removeAt(ki);
    }
    if (_zones == 0) {
      _markFrom = null;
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
    final now = _clock.now();
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _resumed) return;
    if (!resumed) {
      // पीछे जाते ही तब तक का समय जोड़ें; बाहर का समय नहीं गिनता
      _accrue(now);
      _resumed = false;
      _markFrom = null;
      _save();
      return;
    }
    _resumed = true;
    _lastTouch = now;
    if (_zones > 0) _markFrom = now;
  }

  /// हर सेकंड (टेस्ट में सीधे बुलाएँ): तब तक का असली बीता समय जोड़ता है (धड़कन देर से आए तो भी सही)।
  /// गिनती तभी जब study screen खुली, ऐप सामने, और आख़िरी टच 3 मिनट के भीतर (उसके बाद का समय नहीं)।
  void tick() {
    _accrue(_clock.now());
    final minute = totalSeconds ~/ 60;
    if (minute != _lastNotifiedMinute) {
      _lastNotifiedMinute = minute;
      notifyListeners();
    }
  }

  /// [now] पर ख़त्म हुए [seconds] उनके असली घंटों में (घंटा बदले तो पिछले घंटे का हिस्सा उसी में; दिन वही रहता है)
  void _addHours(int seconds, DateTime now) {
    final d = dayKey(now);
    if (!hoursByDay.containsKey(d)) {
      final old = dayKey(now.subtract(const Duration(days: hourDaysKept)));
      hoursByDay.removeWhere((k, _) => k.compareTo(old) < 0);
    }
    final h = hoursByDay.putIfAbsent(d, () => List.filled(24, 0));
    var left = seconds, hour = now.hour, room = now.minute * 60 + now.second;
    while (left > 0) {
      final take = hour == 0 || left < room ? left : room;
      h[hour] += take;
      left -= take;
      hour--;
      room = 3600;
    }
  }

  void _addSeconds(int seconds, DateTime now) {
    _addHours(seconds, now);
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
    onSeconds?.call(_topics.isEmpty ? null : _topics.last, kind, seconds);
    _save();
  }

  /// ऐप के बाहर गिना पढ़ाई-समय (जैसे OP आर्केड के सीखने वाले खेल: ArcadeResult.countsAsStudy) —
  /// वही 2 सिक्के/मिनट और 4 घंटे का लक्ष्य
  void creditStudy(int seconds, String kind) {
    if (seconds <= 0) return;
    _addHours(seconds, _clock.now());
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
    hoursByDay.clear();
    selfStudy.clear();
    blockSec = 0;
    totalSeconds = 0;
    _carryMs = 0;
    if (_markFrom != null) _markFrom = _clock.now();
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
