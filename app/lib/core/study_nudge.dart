// निदेशक, 25 दिसं 2026: "ऐप शुरू होने के बाद नोटिफ़िकेशन की अनुमति के लिए बोलें… और ऐप बैकग्राउंड में बंद न हो जाए, उसकी भी याद दिलाएँ।"
// (1) रोज़ की पढ़ाई की याद — फ़ोन में ही तय समय पर एक सूचना (StudyReminder.kt); आज के मिशन पूरे हों तो उस दिन नहीं।
// (2) अनुमति की याद — पहले फ़ायदे की एक पंक्ति, फिर Android का अपना सवाल। "अभी नहीं" पर 3 दिन बाद, कुल 3 बार से ज़्यादा नहीं।
// (3) "ऐप बंद न हो" — Play की नीति सीधे बैटरी-छूट माँगने नहीं देती (developer.android.com, Doze), इसलिए केवल फ़ोन की
//     "ऐप की जानकारी" खुलती है; छात्र वहाँ ख़ुद बैटरी → Unrestricted चुनता है।
import 'package:flutter/services.dart';

import '../cloud/notify_service.dart' show NotifyService;
import '../engine/mission.dart';
import 'app_state.dart';

/// फ़ोन की ओर की क्रियाएँ (असली = MethodChannel; टेस्ट = नक़ली)
class NudgePort {
  const NudgePort();
  static const _ch = MethodChannel('oprep/device');
  Future<void> reminder(Map<String, Object> args) async {
    try {
      await _ch.invokeMethod<bool>('studyReminder', args);
    } catch (_) {/* पुराना APK / टेस्ट */}
  }

  /// null = पता नहीं (Android नहीं)
  Future<bool?> batteryFree() async {
    try {
      return await _ch.invokeMethod<bool>('batteryFree');
    } catch (_) {
      return null;
    }
  }

  /// [page]: 'notif' (सूचनाएँ) या 'app' (ऐप की जानकारी)
  Future<bool> openSettings(String page) async {
    try {
      return await _ch.invokeMethod<bool>('openSettings', {'page': page}) ?? false;
    } catch (_) {
      return false;
    }
  }
}

enum NudgeKind { notify, battery }

class StudyNudge {
  StudyNudge(this.st);
  final AppState st;
  static NudgePort port = const NudgePort();

  static const key = 'oprep_study_nudge_v1';
  static const maxAsks = 3, gapDays = 3;

  Map<String, dynamic> get _m => st.store.read(key) ?? {};
  void _save(Map<String, dynamic> add) => st.store.write(key, {..._m, ...add});

  // ------------------------------------------------------------ रोज़ की याद
  bool get reminderOn => _m['on'] != false;
  int get hour => (_m['h'] as num?)?.toInt() ?? 19;
  int get minute => (_m['m'] as num?)?.toInt() ?? 0;
  String get timeText {
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final clock = '$h12:${minute.toString().padLeft(2, '0')}';
    if (st.lang == 'en') return '$clock ${hour < 12 ? 'AM' : 'PM'}';
    final part = switch (hour) { >= 4 && < 12 => 'rem_morning', >= 12 && < 16 => 'rem_noon', >= 16 && < 20 => 'rem_evening', _ => 'rem_night' };
    return '${st.s.t(part)} $clock बजे';
  }

  Future<void> setReminder({bool? on, int? h, int? m}) async {
    _save({'on': ?on, 'h': ?h, 'm': ?m});
    await sync();
  }

  bool get _todayDone {
    final items = st.mission().where((MissionItem i) => !i.optional);
    return items.isNotEmpty && items.every((i) => i.done);
  }

  /// ऐप खुलने, पीछे जाने और सेटिंग बदलने पर: ताज़ा पाठ और समय फ़ोन को
  Future<void> sync() async {
    if (!st.onboarded || !reminderOn) return port.reminder(const {'on': false});
    return port.reminder({
      'on': true,
      'h': hour,
      'm': minute,
      'title': st.s.t('rem_title'),
      'body': st.s.f('rem_body', {'e': st.s.t('exam_short_${st.exam}')}),
      'skipToday': _todayDone,
    });
  }

  // ------------------------------------------------------------ कब याद दिलाएँ
  bool _due(String k) {
    final n = (_m['$k.n'] as num?)?.toInt() ?? 0;
    final at = (_m['$k.at'] as num?)?.toInt();
    return n < maxAsks && (at == null || st.now.difference(DateTime.fromMillisecondsSinceEpoch(at)).inDays >= gapDays);
  }

  void markShown(NudgeKind k) => _save({'${k.name}.n': ((_m['${k.name}.n'] as num?)?.toInt() ?? 0) + 1, '${k.name}.at': st.now.millisecondsSinceEpoch});

  /// इस बार कौन-सी याद (एक बार में एक ही): पहले सूचना, वह मिल जाए या अभी न पूछनी हो तो बैटरी
  Future<NudgeKind?> next() async {
    if (!st.onboarded) return null;
    final p = await NotifyService.port.permission();
    if ((p == 'ask' || p == 'denied') && _due('notify')) return NudgeKind.notify;
    if (await port.batteryFree() == false && _due('battery')) return NudgeKind.battery;
    return null;
  }

  /// "चालू करें": पहली बार Android का सवाल; पहले मना हो चुका हो तो फ़ोन की सूचना-सेटिंग
  Future<void> allowNotifications() async {
    final p = await NotifyService.port.permission();
    if (p == 'ask' && !NotifyService.of(st).asked) {
      await NotifyService.of(st).request();
    } else {
      await port.openSettings('notif');
    }
  }
}
