// "आज" टैब (निदेशक, 1 दिसंबर 2026 — ux_simplify/PLAN.md §1): इस पन्ने पर सिर्फ़ आज के काम।
//   • हेडर (सुनहरा पैनल) → "आज की पढ़ाई" का अलग डिब्बा (समय, लक्ष्य, पट्टी) → "आज का मिशन": सारे काम एक ही डिब्बे में,
//     पतली रेखाओं से अलग। पहला अधूरा काम खुला ("अभी यह करें": क्या + क्यों + कितने सिक्के + बटन)।
//   • ज़्यादा काम हों तो पहले 5, बाकी "और दिखाएँ" में; पूरे हुए काम एक तह में (दबाकर फिर कर सकते हैं)।
//   • सिक्कों की हर संख्या CoinRules से गिनी जाती है — कोड में कोई अलग अंक नहीं।
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue;

import '../../core/app_state.dart';
import '../../core/coins.dart';
import '../../core/pro_access.dart';
import '../../core/storage.dart' show dayKey;
import '../../core/study_time.dart';
import '../../engine/mission.dart';
import '../../engine/qfilter.dart' show StudentLevel;
import '../../engine/schedule.dart';
import '../../integrations.dart';
import '../../screens/alfa_soon.dart' show openAlfaSoon;
import '../../screens/arcade.dart';
import '../../screens/current_affairs.dart';
import '../../screens/essentials.dart';
import '../../content/models.dart';
import '../../screens/home.dart' show LevelUpCard, missionLook;
import '../../screens/notes.dart';
import '../../screens/study_finder.dart' show FinderSel;
import '../../screens/launchers.dart';
import '../../screens/oneliners.dart';
import '../../screens/qfilter_sheet.dart' show startMistakes;
import '../../screens/shell.dart';
import '../../screens/test_runner.dart';
import '../common.dart';
import '../gfx/game.dart';

/// आज का एक काम (मिशन का या हालत से आया: रविवार का मॉक, छूटा मॉक, ग़लतियाँ, लेवल-अप)
class TodayTask {
  TodayTask({
    required this.id,
    required this.icon,
    required this.color,
    required this.title,
    required this.sub,
    required this.why,
    required this.reward,
    required this.rewardShort,
    required this.action,
    required this.onTap,
    this.done = false,
    this.enabled = true,
    this.special = false,
    this.fraction = 0,
    this.locked = false,
    this.count,
  });

  /// पट्टी पर छोटी गिनती "1/2", "25/50" (एक से ज़्यादा लक्ष्य वाले मिशन; null = नहीं)
  final String? count;

  /// अभी खुला नहीं (जैसे साप्ताहिक मॉक — केवल रविवार): "चलो" की जगह 🔒 + दिन, दबाने पर कुछ नहीं
  final bool locked;

  /// v0.3.8: काम कितना हुआ (0…1) — पंक्ति के नीचे की सुनहरी पट्टी
  final double fraction;
  final String id;
  final IconData icon;
  final Color color;
  final String title, sub, action;
  final String? why, reward, rewardShort;
  final VoidCallback onTap;
  final bool done, enabled;

  /// सबसे ऊपर अलग पंक्ति (लेवल-अप) — "अगला काम" नहीं बनती
  final bool special;
}

/// दिखाने का क्रम (buildMission का क्रम नहीं बदलता): समय-सीमा वाले पहले, फिर पढ़ाई का स्वाभाविक क्रम
/// निदेशक (दूसरा फ़ीडबैक): 7 मिशन (नोट्स → वन-लाइनर → करंट अफ़ेयर्स → MCQ → खेल → पूरा पेपर → सेल्फ़ स्टडी) के बाद
/// आठवाँ "साप्ताहिक मॉक टेस्ट दो" (मॉक/छूटा मॉक)
const todayOrder = ['fix', 'weak', 'levelup', 'pet', 'ess', 'notes', 'ol', 'ca', 'quiz', 'arcade', 'paper', 'room', 'mock', 'missed'];

/// मिशन-सूची में गिने जाने वाले "हालत से आए" काम — आठवाँ मिशन (साप्ताहिक मॉक)
const aajMockIds = {'mock', 'missed'};

void _openPhysical(BuildContext context) {
  final st = AppScope.read(context);
  Navigator.push(context, page(Integrations.physicalScreen(context, exam: st.exam, lang: st.lang, gender: st.profile.gender)));
}

/// आज के सारे काम, दिखाने के क्रम में (पूरे हुए भी — UI उन्हें तह में रखता है)
List<TodayTask> buildTodayTasks(BuildContext context, AppState st, String exam, List<MissionItem> items, bool available) {
  final s = st.s;
  final now = st.now;
  String plus(int n) => '+$n';
  final out = <TodayTask>[];

  for (final i in items) {
    final (icon, color) = missionLook(i.id == 'ca' ? 'ca' : i.id);
    final enabled = available || i.id == 'room' || i.id == 'pet';
    final id = i.id;
    late final String title, sub, why, action;
    String? reward, short;
    late final VoidCallback tap;
    switch (id) {
      case 'notes':
        title = s.f('aaj2_m_notes', {'n': i.target});
        sub = s.f('tk_notes_sub', {'n': i.progress, 't': i.target});
        why = s.t('tk_notes_why');
        action = s.t('tk_notes_btn');
        final n = CoinRules.noteRead * i.target + CoinRules.missionTask;
        reward = s.f('tk_coins', {'n': n});
        short = plus(n);
        // v0.3.8 (audit T1): सीधे अगले न-पढ़े टॉपिक के नोट्स
        tap = () => openNextNotes(context, exam);
      case 'ol':
        title = s.f('aaj2_m_ol', {'n': i.target});
        sub = s.f('tk_ol_sub', {'n': i.progress, 't': i.target});
        why = s.t('tk_ol_why');
        action = s.t('tk_ol_btn');
        final n = CoinRules.oneliners25 * (i.target ~/ 25) + CoinRules.missionTask;
        reward = s.f('tk_coins', {'n': n});
        short = plus(n);
        tap = () => openDailyOneLiners(context, exam);
      case 'ca':
        title = s.t('aaj2_m_ca');
        // गेम-रूप: साप्ताहिक प्रगति — इस हफ़्ते (सोम→आज) कितने दिन करंट अफ़ेयर्स पढ़े (मिशन का 'ca' ✓ उस दिन)
        final caDays = caDaysThisWeek(st);
        final ank = st.feeds.ca?.issue.ank;
        sub = [
          if (ank != null && '$ank'.isNotEmpty) s.f('ga_ca_issue', {'a': ank}),
          s.f('ga_ca_week', {'n': caDays}),
        ].join(' · ');
        why = s.t('tk_ca_why');
        action = s.t('tk_ca_btn');
        reward = s.f('tk_coins', {'n': CoinRules.missionTask});
        short = plus(CoinRules.missionTask);
        tap = () => Navigator.push(context, page(const CurrentAffairsScreen()));
      case 'quiz':
        title = s.f('ga_quiz_t', {'n': Launch.missionQuizTarget});
        sub = s.t('tk_quiz_sub');
        why = s.t('tk_quiz_why');
        action = s.t('tk_quiz_btn');
        reward = s.f('tk_coins_right', {'n': CoinRules.missionTask, 'c': CoinRules.quizCorrect});
        short = '${plus(CoinRules.missionTask)}+';
        tap = () => startTest(context, () => Launch.dailyQuiz(st, exam), tag: 'mission_quiz');
      case 'paper':
        title = s.t('aaj2_m_paper');
        sub = s.t('tk_paper_sub');
        why = s.t('tk_paper_why');
        action = s.t('tk_paper_btn');
        final n = CoinRules.dailyPaperDone + CoinRules.missionTask;
        reward = s.f('tk_coins_right', {'n': n, 'c': CoinRules.quizCorrect});
        short = '${plus(n)}+';
        tap = () => startTest(context, () => Launch.dailyPaper(st, exam), tag: 'mission_paper');
      case 'room':
        title = s.t('aaj2_m_room');
        sub = s.f('tk_room_sub', {'t': fmtHM(st, st.tracker.todaySeconds)});
        why = s.t('tk_room_why');
        action = s.t('tk_room_btn');
        reward = s.f('tk_coins_min', {'n': CoinRules.studyPerMin});
        short = s.f('tk_per_min', {'n': CoinRules.studyPerMin});
        tap = () => HomeShell.goTab(context, 2);
      case 'arcade':
        title = s.t('tk_arcade_t');
        // कोष्ठक वाला अंग्रेज़ी अर्थ ("समानार्थी (Synonyms)") पट्टी में नहीं — वरना "…लेवल 1 · बि…" कटता था (समीक्षा 06)
        sub = s.f('tk_arcade_sub', {'g': arcadeMissionTask(st).title(st.lang).replaceAll(RegExp(r'\s*\([^)]*\)'), '')});
        why = s.t('tk_arcade_why');
        action = s.t('tk_arcade_btn');
        reward = s.f('tk_coins', {'n': CoinRules.missionTask});
        short = plus(CoinRules.missionTask);
        tap = () => openArcadeMission(context);
      case 'ess':
        title = s.f('aaj2_m_ess', {'n': i.target});
        sub = s.f('tk_ess_sub', {'n': i.progress, 't': i.target});
        why = s.t('tk_ess_why');
        action = s.t('tk_ess_btn');
        reward = s.f('tk_coins_card', {'n': 1});
        short = null;
        tap = () => openEssentials(context);
      default: // pet
        title = s.t('aaj2_m_pet');
        sub = s.t('tk_pet_sub');
        why = s.t('tk_pet_why');
        action = s.t('tk_pet_btn');
        reward = s.f('tk_coins', {'n': CoinRules.missionTask});
        short = plus(CoinRules.missionTask);
        tap = () => _openPhysical(context);
    }
    out.add(
      TodayTask(
        id: id,
        icon: icon,
        color: color,
        title: title,
        sub: sub,
        why: why,
        reward: reward,
        rewardShort: short,
        action: action,
        onTap: tap,
        done: i.done,
        enabled: enabled,
        count: i.target > 1 ? '${i.progress}/${i.target}' : null,
        fraction: id == 'ca'
            ? caDaysThisWeek(st) / 7
            : i.target <= 0
            ? (i.done ? 1 : 0)
            : (i.progress / i.target).clamp(0.0, 1.0),
      ),
    );
  }

  // ---- हालत से आए काम (गिनती/बोनस में नहीं)
  if (st.levelUpSuggested) {
    out.add(
      TodayTask(
        id: 'levelup',
        icon: Icons.trending_up_rounded,
        color: C.gold,
        title: s.t('tk_levelup_t'),
        sub: s.f('lvup_s', {'l': s.t('lv_${st.level.name}_short'), 'n': s.t('lv_${StudentLevel.values[st.level.index + 1].name}_short')}),
        why: null,
        reward: null,
        rewardShort: null,
        action: s.t('tk_levelup_btn'),
        special: true,
        onTap: () => showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          backgroundColor: const Duo(0xFF121722, 0xFFFFFDF6),
          builder: (c) => const SafeArea(
            child: Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 16), child: LevelUpCard()),
          ),
        ),
      ),
    );
  }
  if (available) {
    final mockToday = Schedule.mockWindowOpen(now);
    if (mockToday) {
      final done = st.progress.mockForWeek(exam, Schedule.weekKey(now)) != null;
      final left = Schedule.mockTimeLeft(now);
      out.add(
        TodayTask(
          id: 'mock',
          icon: Icons.emoji_events_rounded,
          color: C.mock,
          title: s.t('aaj2_m_mock'),
          sub: done ? s.t('weekly_mock_done') : s.f('tk_mock_sub', {'h': left?.inHours ?? 0, 'm': (left?.inMinutes ?? 0) % 60}),
          why: s.t('tk_mock_why'),
          reward: s.f('tk_coins_right', {'n': CoinRules.mockDone, 'c': CoinRules.quizCorrect}),
          rewardShort: '${plus(CoinRules.mockDone)}+',
          action: s.t('tk_mock_btn'),
          done: done,
          onTap: () => startTest(context, () => Launch.weeklyMock(st, exam, Schedule.weekSunday(now))),
        ),
      );
    } else {
      final missed = Schedule.missedSundays(now, st.profile.createdAt.isEmpty ? now : DateTime.parse(st.profile.createdAt), (wk) => st.progress.mockForWeek(exam, wk) != null);
      if (missed.isNotEmpty) {
        out.add(
          TodayTask(
            id: 'missed',
            icon: Icons.event_busy_rounded,
            color: C.mock,
            // निदेशक (दूसरा फ़ीडबैक): सातवें मिशन के बाद की मॉक-पंक्ति = "साप्ताहिक मॉक टेस्ट दो"; छूटे मॉक की गिनती उप-पंक्ति में
            title: s.t('aaj2_m_mock'),
            sub: missed.length == 1 ? s.t('tk_missed_sub') : s.f('missed_mock_n', {'n': missed.length}),
            why: s.t('missed_mock_rule'),
            reward: s.f('tk_coins_right', {'n': CoinRules.mockDone, 'c': CoinRules.quizCorrect}),
            rewardShort: '${plus(CoinRules.mockDone)}+',
            action: s.t('tk_missed_btn'),
            onTap: () => showMissedMocks(context, exam, missed),
          ),
        );
      } else {
        // निदेशक (दूसरा फ़ीडबैक भाग 2): मिशन हमेशा 8 — रविवार से पहले भी आठवीं पट्टी दिखे (🔒 "रविवार को"), मॉक दे दिया हो तो ✓
        // खंड A (20 दिसं): छूटा मॉक आज दिया (आख़िरी छूटा) — पहले पट्टी "छूटा मॉक" से 🔒 "रवि" बन जाती थी, ✔ कभी नहीं
        final done = st.progress.mockForWeek(exam, Schedule.weekKey(now)) != null || lateMockToday(st, exam);
        out.add(
          TodayTask(
            id: 'mock',
            icon: Icons.emoji_events_rounded,
            color: C.mock,
            title: s.t('aaj2_m_mock'),
            sub: done ? s.t('weekly_mock_done') : s.t('aaj2_mock_sun'),
            why: s.t('tk_mock_why'),
            reward: null,
            rewardShort: null,
            action: s.t('tk_mock_btn'),
            done: done,
            locked: !done,
            onTap: () {},
          ),
        );
      }
    }
    // गेम-रूप (निदेशक 19 दिसं 2026): ग़लतियाँ = बड़ा लाल बटन "अपनी N ग़लतियाँ सुधारें" (ग़लती-डायरी, startMistakes);
    // कमज़ोर टॉपिक अलग पतली पट्टी।
    final open = st.progress.openMistakes(exam);
    if (open.isNotEmpty) {
      out.add(
        TodayTask(
          id: 'fix',
          icon: Icons.replay_rounded,
          color: G.danger2,
          title: s.f('ga_fix_btn', {'n': open.length}),
          sub: s.t('tk_fix_sub'),
          why: s.t('tk_fix_why'),
          reward: s.f('tk_coins_fix', {'n': CoinRules.mistakeFixed}),
          rewardShort: s.f('ga_per_q', {'n': CoinRules.mistakeFixed}),
          action: s.t('tk_fix_btn'),
          onTap: () => startMistakes(context, exam),
        ),
      );
    }
    final weak = st.progress.weakTopics(exam: exam);
    if (weak.isNotEmpty) {
      final wt = weak.first.$2;
      final t = st.repo.manifestIfLoaded(exam)?.topicById[wt];
      out.add(
        TodayTask(
          id: 'weak',
          icon: Icons.trending_up_rounded,
          color: C.medium,
          title: s.f('tk_weak_t', {'t': t?.name(st.lang) ?? wt, 'p': ((weak.first.$3) * 100).round()}),
          sub: s.t('tk_fix_sub'),
          why: s.t('tk_fix_why'),
          reward: s.f('tk_coins_fix', {'n': CoinRules.mistakeFixed}),
          rewardShort: null,
          action: s.t('tk_fix_btn'),
          onTap: () => startTest(context, () => Launch.weak(st, exam, wt)),
        ),
      );
    }
  }
  out.sort((a, b) => todayOrder.indexOf(a.id).compareTo(todayOrder.indexOf(b.id)));
  return out;
}

/// छूटे साप्ताहिक मॉक की सूची (नीचे से शीट)
Future<void> showMissedMocks(BuildContext context, String exam, List<DateTime> sundays) {
  final st = AppScope.read(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (c) {
      final s = AppScope.of(c).s;
      return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.t('missed_mock_t'), style: h2),
            const SizedBox(height: 4),
            Text(s.t('missed_mock_rule'), style: small),
            const SizedBox(height: 12),
            for (final d in sundays) ...[
              Box(
                onTap: () {
                  Navigator.pop(c);
                  startTest(context, () => Launch.weeklyMock(st, exam, d, late: true));
                },
                child: Row(
                  children: [
                    const Icon(Icons.event_busy_rounded, color: C.orange),
                    const SizedBox(width: 10),
                    Expanded(child: Text('${s.t('wd_7')}, ${d.day} ${s.t('mo_${d.month}')}', style: h3)),
                    const Icon(Icons.play_arrow_rounded, color: C.mock),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
    },
  );
}

/// v0.3.8 (audit T1): "आज के नोट्स" — सीधे अगला न-पढ़ा टॉपिक: पहले पढ़ाई टैब में चुना टॉपिक, फिर उसी विषय/पैक का
/// पहला न-पढ़ा (नोट्स वाला)। कुछ न मिले तो पढ़ाई टैब।
Future<void> openNextNotes(BuildContext context, String exam) async {
  final st = AppScope.read(context);
  // निदेशक (दूसरा फ़ीडबैक): ख़ाली हालत में पढ़ाई टैब पर फेंकना नहीं — साफ़ "ALFA नोट्स जल्द आ रहे हैं" पन्ना
  if (!st.examAvailable(exam)) {
    await openAlfaSoon(context, exam, 0);
    return;
  }
  // 19 दिसं 2026 (निदेशक: "मिशन 1 छूने पर कुछ नहीं खुलता"): सीधे APK में दरोगा का manifest था ही नहीं — यहाँ
  // अनसँभली त्रुटि से टैप चुपचाप मर जाता था। अब साफ़ संदेश + दोबारा कोशिश।
  final Manifest m;
  try {
    m = await st.repo.manifest(exam);
  } catch (e) {
    debugPrint('openNextNotes: $e');
    if (context.mounted) launchFailNote(context, missing: true, retry: () => openNextNotes(context, exam));
    return;
  }
  if (!context.mounted) return;
  // सब पढ़ लिए हों तो पहला नोट्स वाला टॉपिक (दोहराने को); परीक्षा में नोट्स ही न हों (NTPC, SSC GD…) तो "जल्द आ रहे हैं"
  final t = nextUnreadTopic(st, exam, m) ?? (ProAccess.strict ? freeNotesToday(st, exam, m) : null) ?? firstNotesTopic(m);
  if (t == null) {
    await openAlfaSoon(context, exam, 0);
    return;
  }
  await Navigator.push(context, page(NotesScreen(exam: exam, topic: t)));
}

/// महीने के बाद खुले टॉपिक सब पढ़ लिए हों: जो आज नहीं दोहराया, वही (मिशन के 2 नोट्स रोज़ पूरे हो सकें)
Topic? freeNotesToday(AppState st, String exam, Manifest m) {
  final today = st.progress.readOn(dayKey(st.now));
  for (final sub in m.subjects) {
    for (final t in sub.topics) {
      if (t.hasNotes && ProAccess.topicOpen(t) && !today.contains('$exam|${t.id}')) return t;
    }
  }
  return null;
}

/// परीक्षा का पहला नोट्स वाला टॉपिक (null = इस परीक्षा में नोट्स नहीं)
Topic? firstNotesTopic(Manifest m) {
  for (final sub in m.subjects) {
    for (final t in sub.topics) {
      if (t.hasNotes) return t;
    }
  }
  return null;
}

/// मिशन 2 (वन-लाइनर): परीक्षा में वन-लाइनर ही न हों तो सीधे "ALFA वन-लाइनर जल्द आ रहे हैं" पन्ना (toast नहीं);
/// वरना आज के वन-लाइनर (वहाँ भी ख़ाली/त्रुटि का अपना साफ़ पन्ना है)
Future<void> openDailyOneLiners(BuildContext context, String exam) async {
  final st = AppScope.read(context);
  Manifest? m;
  if (st.examAvailable(exam)) {
    try {
      m = await st.repo.manifest(exam);
    } catch (e) {
      debugPrint('openDailyOneLiners: $e');
    }
  }
  if (!context.mounted) return;
  if (!st.examAvailable(exam) || (m != null && (m.counts['ol'] ?? 0) == 0)) {
    await openAlfaSoon(context, exam, 1);
    return;
  }
  await Navigator.push(context, page(DailyOneLinersScreen(exam: exam)));
}

/// अगला न-पढ़ा टॉपिक (नोट्स वाला)
Topic? nextUnreadTopic(AppState st, String exam, Manifest m) {
  // महीना ख़त्म: मिशन खुले टॉपिक से ही (ताले पर नहीं पटकना)
  bool unread(Topic t) => t.hasNotes && !st.progress.noteRead(exam, t.id) && (!ProAccess.strict || ProAccess.topicOpen(t));
  final sel = FinderSel.fromJson(st.studyFinder[exam]);
  if (!sel.isCa) {
    final p = sel.resolve(m);
    if (p.topic != null && unread(p.topic!)) return p.topic;
    if (p.topic != null) {
      final list = p.topic!.chapter.topics;
      for (final t in list.skip(list.indexOf(p.topic!) + 1)) {
        if (unread(t)) return t;
      }
    }
    for (final t in p.subject.topics) {
      if (unread(t)) return t;
    }
  }
  for (final sub in m.subjects) {
    for (final t in sub.topics) {
      if (unread(t)) return t;
    }
  }
  return null;
}

/// "8 मिनट" / "3 घंटे 51 मिनट" (पूरे शब्द)
String hmLong(AppState st, int sec) {
  final s = st.s;
  final h = sec ~/ 3600, m = (sec % 3600) ~/ 60;
  if (h == 0) return s.f('t8_min_n', {'m': m});
  if (m == 0) return s.f('t8_hr_n', {'h': h});
  return s.f('t8_hr_min_n', {'h': h, 'm': m});
}

/// "1 घं 48 मि" / "4 घं" / "8 मि" (छोटा — आज की पढ़ाई का डिब्बा)
String hmShort(AppState st, int sec) {
  final s = st.s;
  final h = sec ~/ 3600, m = (sec % 3600) ~/ 60;
  if (h == 0) return s.f('ga_m', {'m': m});
  if (m == 0) return s.f('ga_h', {'h': h});
  return s.f('ga_hm', {'h': h, 'm': m});
}

/// आज कोई छूटा (देर से) साप्ताहिक मॉक जमा किया? — आज की आठवीं पट्टी ✔
bool lateMockToday(AppState st, String exam) {
  final today = dayKey(st.now);
  return st.progress.tests.any((r) => r.kind == 'weekly_mock' && r.exam == exam && r.late && dayKey(DateTime.fromMillisecondsSinceEpoch(r.ts)) == today);
}

/// इस हफ़्ते (सोमवार → आज) कितने दिन करंट अफ़ेयर्स का मिशन-काम पूरा हुआ (Progress.doneByDay में 'ca')
int caDaysThisWeek(AppState st) {
  final now = st.now;
  final today = DateTime(now.year, now.month, now.day);
  var n = 0;
  for (var i = 0; i < now.weekday; i++) {
    if (st.progress.doneByDay[dayKey(today.subtract(Duration(days: i)))]?.contains('ca') ?? false) n++;
  }
  return n;
}

// =====================================================================================
/// v0.3.8 (निदेशक): "आज की पढ़ाई" — पट्टी + दाईं ओर दिन-तारीख़ की सुनहरी पट्टी · बड़े सुनहरे अक्षरों में
/// "दैनिक लक्ष्य: 4 घंटे" · "8 मिनट पढ़े · 3 घंटे 51 मिनट बाकी" · आड़ी पट्टी। यहाँ कोई टाइमर/शुरू बटन नहीं —
/// पढ़ाई ऐप की study screens अपने-आप गिनती हैं।
class StudyTodayBox extends StatelessWidget {
  const StudyTodayBox({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final sec = st.tracker.todaySeconds;
    const target = StudyTracker.dailyTargetSec;
    final done = sec >= target;
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 5),
      child: GameCard(
        key: const ValueKey('study_today'),
        pad: const EdgeInsets.fromLTRB(12, 7, 12, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // निदेशक (दूसरा फ़ीडबैक): नाम "आज की पढ़ाई का प्रगति चार्ट" — पूरी पंक्ति शीर्षक की; समय पट्टी के दाएँ
            Text(
              s.t('aaj2_progress_t'),
              key: const ValueKey('study_today_title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: C.hi, height: 1.15),
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                Expanded(flex: 3, child: SlantHud(value: sec / target, segments: 16, hue: true, key: const ValueKey('study_today_bar'))),
                const SizedBox(width: 10),
                // बड़े अक्षरों (130%) पर भी पट्टी को जगह मिले: समय ≤ 40% चौड़ाई, ज़रूरत हो तो थोड़ा छोटा
                Flexible(
                  flex: 2,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      '${hmShort(st, sec)} / ${hmShort(st, target)}',
                      key: const ValueKey('study_today_line'),
                      maxLines: 1,
                      style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: done ? G.green : G.gold1, height: 1.15),
                    ),
                  ),
                ),
              ],
            ),
            if (st.tracker.selfToday > 0) ...[
              const SizedBox(height: 5),
              Text(s.f('self_today', {'m': st.tracker.selfToday}), style: ts(12, c: G.muted)),
            ],
          ],
        ),
      ),
    );
  }
}

/// तिरछे टुकड़ों वाली HUD-पट्टी (गेम-रूप): भरे टुकड़े सुनहरे, बाकी धुंधले
class SlantHud extends StatelessWidget {
  const SlantHud({super.key, required this.value, this.segments = 16, this.height = 9, this.color = G.gold2, this.hue = false});
  final double value;
  final int segments;
  final double height;
  final Color color;

  /// रंग-बदलती पट्टी (स्थायी नियम 5): भरे टुकड़े एक ठोस रंग जो प्रगति के साथ लाल → पीला → हरा → आसमानी
  final bool hue;
  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    final full = v * segments;
    return Semantics(
      value: '${(v * 100).round()}%',
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            for (var i = 0; i < segments; i++) ...[
              if (i > 0) const SizedBox(width: 2.5),
              Expanded(
                child: Container(
                  decoration: hue
                      ? ShapeDecoration(
                          shape: const SlantBorder(slant: 4),
                          color: i < full.floor() ? ProgressHue.at(v) : (i < full ? ProgressHue.at(v).withValues(alpha: .5) : C.hi.withValues(alpha: .10)),
                        )
                      : ShapeDecoration(
                    shape: const SlantBorder(slant: 4),
                    gradient: i < full.floor()
                        ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.goldA, G.goldB])
                        : (i < full ? LinearGradient(colors: [G.goldB, G.goldB, Colors.white.withValues(alpha: .10)], stops: [0, full - i, full - i]) : null),
                    color: i < full ? null : C.hi.withValues(alpha: .10),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// धातु जैसे सुनहरे अक्षर (gradient)
class MetalGoldText extends StatelessWidget {
  const MetalGoldText(this.text, {super.key, this.size = 22});
  final String text;
  final double size;
  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: (r) => const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFFF1C2), Color(0xFFFFE6A3), Color(0xFFF5C451), Color(0xFFB8860B), Color(0xFFFFE6A3)],
      stops: [0, .3, .55, .8, 1],
    ).createShader(r),
    child: Text(
      text,
      style: ts(size, w: FontWeight.w800, c: C.hi, h: 1.2),
    ),
  );
}

// =====================================================================================
/// "आज के मिशन" — निदेशक (दूसरा फ़ीडबैक, भाग 1 + 2):
///   • ऊपर बड़ी सुनहरी पट्टी "आज के मिशन ······ 1/8" → उसके ठीक नीचे रंग-बदलती प्रगति-पट्टी → उसके ठीक नीचे
///     "हर मिशन +5 · सब पूरे +25" → 8 मिशन-पट्टियाँ (7 + आठवाँ "साप्ताहिक मॉक टेस्ट दो")।
///   • हर पट्टी साइड-पैनल की पट्टियों जैसी सपाट: एक ठोस रंग, बग़ल से तिरछे कटे किनारे, कोई ग्रेडिएंट/झुकाव नहीं;
///     बड़ा सफ़ेद शीर्षक, बड़ा सुनहरा "चलो ▶", पूरा = ✓।
///   • लाइव प्रभाव: एक ही साझा AnimationController — पतली चमक-रेखा बारी-बारी हर पट्टी के ऊपरी किनारे पर चलती है
///     (गति-बजट: पूरी सूची का एक लूप; GfxScope.still में बिल्कुल स्थिर)।
class TodayMission extends StatefulWidget {
  const TodayMission({super.key, required this.exam, required this.items, required this.available, this.fallback});
  final String exam;
  final List<MissionItem> items;
  final bool available;

  /// चुनी परीक्षा की सामग्री न हो तो साफ़ वाक्य
  final String? fallback;

  /// एक पट्टी की बारी (साझा चमक) — 8 पट्टियाँ ≈ 10.4 s का एक चक्र
  static const turn = Duration(milliseconds: 1300);

  @override
  State<TodayMission> createState() => _TodayMissionState();
}

class _TodayMissionState extends State<TodayMission> with SingleTickerProviderStateMixin {
  late final AnimationController _glow = AnimationController(vsync: this);
  bool _still = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = GfxScope.still(context);
    if (_still) _glow.stop();
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  void _sync(int slots) {
    if (_still || slots == 0) return;
    final d = TodayMission.turn * slots;
    if (_glow.duration != d || !_glow.isAnimating) {
      _glow.duration = d;
      _glow.repeat();
    }
  }

  @override
  Widget build(BuildContext context) {
    final exam = widget.exam, items = widget.items, available = widget.available, fallback = widget.fallback;
    final st = AppScope.of(context);
    final s = st.s;
    final tasks = buildTodayTasks(context, st, exam, items, available);
    final ids = {for (final i in items) i.id, ...aajMockIds};
    // दिखाने का क्रम todayOrder से (नोट्स → वन-लाइनर → करंट अफ़ेयर्स → MCQ → खेल → पेपर → सेल्फ़ स्टडी → साप्ताहिक मॉक)
    final mission = [
      for (final t in tasks)
        if (ids.contains(t.id)) t,
    ];
    final extra = [
      for (final t in tasks)
        if (!ids.contains(t.id) && t.id != 'fix') t,
    ];
    final fix = tasks.where((t) => t.id == 'fix').firstOrNull;
    final count = mission.where((t) => t.done).length;
    final total = mission.length;
    final allDone = items.where((i) => !i.optional).every((i) => i.done);
    final rest = Schedule.isRestDay(st.now) && Integrations.petExams.contains(st.exam);
    const coinStyle = TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 13, color: G.text, height: 1.1);
    const coinNum = TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 13.5, color: G.gold1, height: 1.1);
    final slots = mission.length + extra.length;
    _sync(slots);
    Widget strip(TodayTask t, int i, {int? n, bool wrap = false}) => Opacity(
      key: ValueKey('mission_${t.id}'),
      opacity: t.enabled || t.locked ? 1 : .5,
      child: AajMissionStrip(
        key: ValueKey('mission_bar_${t.id}'),
        n: n,
        task: t,
        color: aajStripColor(t.id),
        fontIndex: i,
        glow: _still ? null : _glow,
        slot: i,
        slots: slots,
        wrap: wrap,
      ),
    );
    return Column(
      key: const ValueKey('home_mission'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 25 दिसं (निदेशक): ग़लतियाँ और कमज़ोर टॉपिक जहाँ भी हों, सबसे ऊपर
        // ग़लतियाँ = बड़ा मोटा लाल बटन, लगातार चमक (ख़तरे वाली बात)
        if (fix != null)
          Padding(
            padding: const EdgeInsets.only(top: 1, bottom: 3),
            child: GameBtn(
              key: const ValueKey('mission_fix'),
              label: fix.title,
              kind: GameBtnKind.danger,
              loop: true,
              height: 44,
              fontSize: 16.5,
              onTap: fix.enabled ? fix.onTap : null,
              trailing: fix.rewardShort == null
                  ? null
                  : Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: ShapeDecoration(shape: const SlantBorder(slant: 4), color: Colors.black.withValues(alpha: .28)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const GoldCoin(size: 14),
                          const SizedBox(width: 3),
                          Text(
                            fix.rewardShort!,
                            style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: G.goldA, height: 1.1),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        for (final (j, t) in extra.indexed)
          if (t.id == 'weak')
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: strip(t, mission.length + j, wrap: true),
            ),
        // बड़ी सुनहरी पट्टी: "आज के मिशन" ······ "1/8"
        AajMissionHead(title: s.t('aaj2_missions'), count: count, total: total),
        // ठीक नीचे: रंग-बदलती प्रगति-पट्टी (लाल → पीला → हरा → आसमानी)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
          child: SlantHud(key: const ValueKey('home_mission_bar'), value: total == 0 ? 0 : count / total, segments: total == 0 ? 8 : total, height: 8, hue: true),
        ),
        // ठीक नीचे: "हर मिशन +5 · सब पूरे +25"
        Padding(
          key: const ValueKey('home_mission_coins'),
          padding: const EdgeInsets.fromLTRB(2, 5, 2, 7),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${s.t('ga_each')} ', style: coinStyle),
                  const GoldCoin(size: 15),
                  Text(' +${CoinRules.missionTask}', style: coinNum),
                  Text('   ·   ${s.t('ga_all_done')} ', style: coinStyle),
                  const GoldCoin(size: 15),
                  Text(' +${CoinRules.missionAll}', style: coinNum),
                ],
              ),
            ),
          ),
        ),
        if (fallback != null)
          Padding(
            key: const ValueKey('home_exam_fallback'),
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 4),
            child: Text(fallback, style: ts(12.5, c: G.muted)),
          ),
        if (!available)
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 4),
            child: Text(s.t('exam_no_content'), style: ts(12.5, c: G.muted)),
          ),
        if (allDone) _AllDone(),
        Column(
          key: const ValueKey('mission_list'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, t) in mission.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: strip(t, i, n: i + 1),
              ),
          ],
        ),
        // बाकी ख़ास काम (लेवल-अप) — पतली पट्टियाँ, बिना अलग शीर्षक
        for (final (j, t) in extra.indexed)
          if (t.id != 'weak') Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: strip(t, mission.length + j, wrap: true),
          ),
        // रविवार (PET-परीक्षा): आराम का दिन — अलग छोटी पंक्ति, सबसे नीचे (प्रगति-पट्टी के नीचे नहीं)
        if (rest)
          Padding(
            key: const ValueKey('home_rest_day'),
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
            child: Text(s.t('tk_rest'), textAlign: TextAlign.center, style: ts(12.5, c: C.greenText, w: FontWeight.w700)),
          ),
      ],
    );
  }
}

/// "आज के मिशन ······ 1/8" — बड़ी सुनहरी तिरछी पट्टी (PageTitle जैसी, पर बाएँ शीर्षक और दाएँ बड़ा अंक)
class AajMissionHead extends StatelessWidget {
  const AajMissionHead({super.key, required this.title, required this.count, required this.total});
  final String title;
  final int count, total;
  static const height = 42.0;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    label: '$title $count/$total',
    excludeSemantics: true,
    child: Container(
      key: const ValueKey('home_mission_head'),
      height: height,
      padding: const EdgeInsets.fromLTRB(16, 0, 18, 0),
      decoration: ShapeDecoration(
        shape: const SlantBorder(slant: 12, side: BorderSide(color: G.goldLip, width: 1.2)),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad),
        shadows: GfxScope.lite(context) ? null : const [BoxShadow(color: G.goldLip, offset: Offset(0, 2))],
      ),
      child: Row(
        children: [
          const Icon(Icons.flag_rounded, size: 22, color: G.onGold),
          const SizedBox(width: 6),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                title,
                key: const ValueKey('home_mission_title'),
                maxLines: 1,
                style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 21, color: G.onGold, height: 1.1),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count/$total',
            key: const ValueKey('home_mission_count'),
            style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 25, color: G.onGold, height: 1),
          ),
        ],
      ),
    ),
  );
}

// =====================================================================================
// मिशन-पट्टी (निदेशक: "साइड पैनल की क्षैतिज पट्टियाँ पसंद हैं — सिंगल कलर में है और स्पष्ट है"): एक ठोस रंग,
// बग़ल से तिरछे कटे किनारे (SlantBorder), न ग्रेडिएंट, न आगे गहरा होना, न पूरी पट्टी का झुकाव।

/// मिशन-पट्टी का ठोस रंग (रंग = अर्थ: नोट्स हरा, वन-लाइनर नारंगी, करंट अफ़ेयर्स आसमानी, MCQ नीला, खेल गुलाबी-बैंगनी,
/// पूरा पेपर बैंगनी, सेल्फ़ स्टडी फ़िरोज़ी, मॉक गहरा गुलाबी-लाल)। सब इतने गहरे कि सफ़ेद अक्षर ≥ 4.5:1 (WCAG AA) — टेस्ट में नापा।
Color aajStripColor(String id) => switch (id) {
  'notes' => const Color(0xFF15703D),
  'ol' => const Color(0xFF9A4A08),
  'ca' => const Color(0xFF0B5F8C),
  'quiz' => const Color(0xFF1F47B8),
  'arcade' => const Color(0xFF8E1F78),
  'paper' => const Color(0xFF5A2DB0),
  'room' => const Color(0xFF0D6B64),
  'ess' => const Color(0xFF0F6B50),
  'pet' => const Color(0xFFA0420F),
  'mock' || 'missed' => const Color(0xFFA51E45),
  'weak' => const Color(0xFF85570A),
  'levelup' => const Color(0xFF6A1FC2),
  _ => const Duo(0xFF2A3360, 0xFFCDBF95),
};

/// पूरी हुई पट्टी का रंग: उसी रंग का गहरा ठोस रूप (सफ़ेद अक्षर फिर भी साफ़) + हरा ✓
Color aajStripDoneColor(Color c) => Color.lerp(c, const Color(0xFF0B0F1E), Duo.light ? .22 : .45)!;

/// शीर्षक के अक्षर (सफ़ेद) और गिनती/उप-पाठ के अक्षर (88% सफ़ेद, पट्टी पर मिलाकर ठोस रंग)
const aajStripText = Colors.white;
Color aajStripSub(Color bg) => Color.alphaBlend(Colors.white.withValues(alpha: .88), bg);

/// "चलो ▶" बटन: सुनहरा (मुख्य बटन का रंग) + लगभग काले अक्षर
const aajGoBg = G.goldB;
const aajGoText = G.onGold;

/// ✓ (पूरा): हरा + लगभग काला चिह्न
const aajDoneBg = G.green;
const aajDoneInk = Duo(0xFF04140A, 0xFFFFFFFF);

/// WCAG कंट्रास्ट-अनुपात (1…21)
double contrastRatio(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

/// हर पट्टी का अपना साफ़ फ़ॉन्ट (निदेशक: "हर पट्टी में अलग-अलग साफ़ अच्छे फ़ॉन्ट") — ऐप में बंडल, देवनागरी + Latin
/// (Martel/Tiro जैसे serif पतली पट्टी में कम साफ़ पढ़े जाते थे — इसलिए तीनों sans: Mukta, Hind, Poppins, बारी-बारी)
const aajStripFonts = ['Mukta', 'Hind', 'Poppins'];
TextStyle aajStripTitleStyle(int i) {
  final f = aajStripFonts[i % aajStripFonts.length];
  return TextStyle(fontFamily: f, fontWeight: f == 'Mukta' ? FontWeight.w800 : FontWeight.w700, fontSize: f == 'Mukta' ? 17 : 16, color: aajStripText, height: 1.1);
}

/// एक मिशन = ठोस रंग की सपाट पट्टी (बग़ल से तिरछी कटी): क्रमांक-खाना · बड़ा शीर्षक (एक पंक्ति) · [गिनती] ·
/// बड़ा "चलो ▶" / ✓ / 🔒 · नीचे पतली प्रगति-रेखा। निर्देश/विवरण अगले पन्ने पर (स्थायी नियम 4) — पट्टी पर केवल शीर्षक।
class AajMissionStrip extends StatelessWidget {
  const AajMissionStrip({super.key, this.n, required this.task, required this.color, required this.fontIndex, this.glow, this.slot = 0, this.slots = 1, this.wrap = false});
  final int? n;

  /// F1 (निदेशक, फ़ोन-जाँच 3): आख़िर की सुझाव-पट्टियाँ (कमज़ोर टॉपिक, लेवल-अप…) — लंबा नाम एक पंक्ति में सिकुड़कर बहुत छोटा
  /// हो जाता था; अब 2 पंक्ति तक (पढ़ने लायक़ आकार), पट्टी ज़रूरत भर ऊँची (कम से कम 44)
  final bool wrap;
  final TodayTask task;
  final Color color;
  final int fontIndex;

  /// साझा चमक (null = स्थिर)
  final Animation<double>? glow;
  final int slot, slots;

  static const height = 44.0;
  static const shape = SlantBorder(slant: 10);

  double get progress => task.done ? 1 : task.fraction;

  /// "1/2", "25/50" (एक से ज़्यादा लक्ष्य हो और अधूरा हो तब)
  static String? countOf(TodayTask t) => t.done ? null : t.count;

  @override
  Widget build(BuildContext context) {
    final t = task;
    final s = AppScope.of(context).s;
    final bg = t.done ? aajStripDoneColor(color) : color;
    final sub = aajStripSub(bg);
    final count = countOf(t);
    final content = Row(
      children: [
        // क्रमांक-खाना (गहरा तिरछा खाना, सफ़ेद अंक) — साइड पैनल की पट्टी के आइकन-खाने जैसा
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: ShapeDecoration(shape: const ChamferShape(cut: 6), color: Colors.black.withValues(alpha: .30)),
          child: n == null
              ? Icon(t.icon, size: 18, color: aajStripText)
              : Text(
                  '$n',
                  key: ValueKey('home_mnum_$n'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 18, color: aajStripText, height: 1),
                ),
        ),
        const SizedBox(width: 9),
        // एक पंक्ति में पूरा नाम: तंग फ़ोन (320) / बड़े अक्षरों पर थोड़ा छोटा होता है, "…" से कटता नहीं
        Expanded(
          child: wrap
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text(t.title,
                      key: ValueKey('mtitle_${t.id}'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: aajStripTitleStyle(fontIndex).copyWith(fontSize: 15, height: 1.15)),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(t.title, key: ValueKey('mtitle_${t.id}'), maxLines: 1, softWrap: false, style: aajStripTitleStyle(fontIndex)),
                ),
        ),
        if (count != null) ...[
          const SizedBox(width: 4),
          Text(
            count,
            key: ValueKey('mcount_${t.id}'),
            style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 13, color: sub, height: 1),
          ),
        ],
        const SizedBox(width: 6),
        ValueListenableBuilder<Object?>(
          valueListenable: launching,
          builder: (context, busy, _) => busy == 'mission_${t.id}'
              ? const SizedBox(
                  width: 66,
                  child: Center(
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: aajGoBg)),
                  ),
                )
              : _AajGo(label: s.t('ga_go'), done: t.done, locked: t.locked ? s.t('aaj2_mock_day') : null),
        ),
      ],
    );
    final strip = Container(
      height: wrap ? null : height,
      constraints: wrap ? const BoxConstraints(minHeight: height) : null,
      decoration: ShapeDecoration(shape: shape, color: bg),
      child: Stack(
        fit: StackFit.passthrough, // वरना पाठ 44 की पट्टी में ऊपर चिपकता है
        children: [
          if (wrap)
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: height),
              child: Center(heightFactor: 1, child: Padding(padding: const EdgeInsets.fromLTRB(12, 0, 14, 2), child: content)),
            )
          else
            Padding(padding: const EdgeInsets.fromLTRB(12, 0, 14, 2), child: content),
          // प्रगति-रेखा (हल्की पटरी पर सुनहरा भराव) — केवल अधूरे, शुरू हो चुके काम पर
          if (!t.done && progress > 0)
            Positioned(
              left: 52,
              right: 90,
              bottom: 4,
              child: Container(
                height: 2.5,
                color: C.hi.withValues(alpha: .22),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(widthFactor: progress.clamp(0.0, 1.0), child: const ColoredBox(color: G.goldA)),
              ),
            ),
          if (glow != null && !t.done && !t.locked)
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(child: CustomPaint(painter: AajGlintLine(glow!, slot, slots))),
              ),
            ),
        ],
      ),
    );
    final tappable = t.enabled && !t.locked;
    return Semantics(
      button: tappable,
      label: '${t.title}, ${t.sub}',
      excludeSemantics: true,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: tappable ? t.onTap : null, child: strip),
    );
  }
}

/// बड़ा "चलो ▶" (सुनहरा, लगभग काले अक्षर) / पूरा = हरा ✓ / बंद = 🔒 + दिन (धुँधला)
class _AajGo extends StatelessWidget {
  const _AajGo({required this.label, required this.done, this.locked});
  final String label;
  final bool done;
  final String? locked;
  @override
  Widget build(BuildContext context) {
    final lockedNow = locked != null && !done;
    return Container(
      key: const ValueKey('aaj_mission_go'),
      height: 34,
      constraints: const BoxConstraints(minWidth: 66),
      padding: const EdgeInsets.symmetric(horizontal: 11),
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        shape: const SlantBorder(slant: 7),
        color: done ? aajDoneBg : (lockedNow ? Colors.black.withValues(alpha: .32) : aajGoBg),
      ),
      child: done
          ? const Icon(Icons.check_rounded, size: 24, color: aajDoneInk)
          : lockedNow
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_rounded, size: 15, color: C.hi),
                const SizedBox(width: 3),
                Text(locked!, maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: C.hi, height: 1.1)),
              ],
            )
          : GoLabel(
              label,
              style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 17, color: aajGoText, height: 1.1),
            ),
    );
  }
}

/// लाइव प्रभाव: एक ही AnimationController, हर पट्टी की अपनी बारी (slot) में एक पतली सफ़ेद चमक-रेखा पट्टी के ऊपरी
/// किनारे पर बाएँ से दाएँ चलती है — ठोस (ग्रेडिएंट नहीं), पट्टी का रंग नहीं बदलता।
class AajGlintLine extends CustomPainter {
  AajGlintLine(this.t, this.slot, this.slots) : super(repaint: t);
  final Animation<double> t;
  final int slot, slots;

  /// रेखा की लंबाई/मोटाई (dp)
  static const len = 56.0, thick = 2.0;

  /// इस पल रेखा का बायाँ सिरा (null = इस पट्टी की बारी नहीं)
  static double? x(double value, int slot, int slots, double width) {
    final p = (value * slots - slot) / .8; // अपनी बारी के पहले 80% में गुज़रे
    if (p < 0 || p > 1) return null;
    return -len + p * (width + len);
  }

  @override
  void paint(Canvas canvas, Size s) {
    final left = x(t.value, slot, slots, s.width);
    if (left == null) return;
    final rect = Offset.zero & s;
    canvas.save();
    canvas.clipPath(AajMissionStrip.shape.getOuterPath(rect));
    final paint = Paint()..color = C.hi.withValues(alpha: .85);
    canvas.drawRect(Rect.fromLTWH(left, 0, len, thick), paint);
    canvas.drawRect(Rect.fromLTWH(left + len * .35 - 10, s.height - thick, len * .6, thick), paint..color = C.hi.withValues(alpha: .45));
    canvas.restore();
  }

  @override
  bool shouldRepaint(AajGlintLine o) => o.slot != slot || o.slots != slots;
}

class _AllDone extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Container(
      key: const ValueKey('home_all_done'),
      margin: const EdgeInsets.fromLTRB(2, 2, 2, 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: 10, side: BorderSide(color: G.green.withValues(alpha: .7), width: 1.3)),
        gradient: LinearGradient(colors: [G.deep(G.green, .35), const Duo(0xFF0D1122, 0xFFFFFDF6)]),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.emoji_events_rounded, color: C.gold, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(s.t('tk_all_t'), style: ts(16, w: FontWeight.w800, h: 1.25)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(s.f('tk_all_s', {'n': CoinRules.missionAll}), style: small),
          const SizedBox(height: 8),
          GameBtn(label: s.t('tk_all_btn'), kind: GameBtnKind.accent, color: G.notes, icon: Icons.menu_book_rounded, height: 40, expand: false, onTap: () => HomeShell.goTab(context, 1)),
        ],
      ),
    );
  }
}

/// धातु जैसा सुनहरा अंक, धीमी चमक की लकीर (हल्के-इफ़ेक्ट/कम-हलचल में स्थिर); पूरा = छोटा ✓
class GoldNumeral extends StatelessWidget {
  const GoldNumeral(this.n, {super.key, this.done = false, this.size = 42});
  final int n;
  final bool done;
  final double size;
  @override
  Widget build(BuildContext context) {
    final lite = GfxScope.lite(context);
    final face = Container(
      width: size,
      height: size,
      // ओवल-प्रतिबंध: गोल सिक्के-जैसा नहीं, कटे कोने वाला खाना
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: size * .22, side: BorderSide(color: done ? C.easy : C.gold, width: 2)),
        gradient: const RadialGradient(colors: [Duo(0xFF3A2B0B, 0xFFF9F2E1), Duo(0xFF17120A, 0xFFF4EFE6)]),
        shadows: lite ? null : [BoxShadow(color: C.gold.withValues(alpha: .28), blurRadius: 10, spreadRadius: -3)],
      ),
      alignment: Alignment.center,
      child: MetalGoldText('$n', size: size * .52),
    );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ShimmerSweep(shape: ChamferShape(cut: size * .22), strength: .38, offset: n * .13, period: const Duration(milliseconds: 3800), child: face),
          if (done)
            Positioned(
              right: -3,
              bottom: -3,
              child: Container(
                decoration: const ShapeDecoration(color: C.bg, shape: ChamferShape(cut: 4)),
                child: const Icon(Icons.check_circle_rounded, size: 18, color: C.easy),
              ),
            ),
        ],
      ),
    );
  }
}

/// दबाने पर हल्का सिकुड़ना + सुनहरी चमक (हर काम की पंक्ति)
class PressPop extends StatefulWidget {
  const PressPop({super.key, required this.child, required this.onTap, this.radius = 12});
  final Widget child;
  final VoidCallback? onTap;
  final double radius;
  @override
  State<PressPop> createState() => _PressPopState();
}

class _PressPopState extends State<PressPop> {
  bool _down = false;
  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(widget.radius);
    final still = GfxScope.still(context);
    return Listener(
      onPointerDown: widget.onTap == null ? null : (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down && !still ? .97 : 1,
        duration: const Duration(milliseconds: 110),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            borderRadius: r,
            color: _down ? C.tint(C.gold, .10) : Colors.transparent,
            boxShadow: _down && !still ? [BoxShadow(color: C.gold.withValues(alpha: .30), blurRadius: 14, spreadRadius: -4)] : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(borderRadius: r, splashColor: C.gold.withValues(alpha: .18), highlightColor: Colors.transparent, onTap: widget.onTap, child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// काम के नीचे की सुनहरी रेखा = उसी काम की प्रगति (gradient भराव); पूरा = भरी + ✓
class TaskProgressBar extends StatelessWidget {
  const TaskProgressBar({super.key, required this.value, this.done = false});
  final double value;
  final bool done;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
    child: Row(
      children: [
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(color: const Color(0x40B8860B), borderRadius: BorderRadius.circular(6)),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: value.clamp(0.0, 1.0),
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    gradient: LinearGradient(colors: ProgressHue.gradient(done ? 1 : value)),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (done) ...[const SizedBox(width: 6), const Icon(Icons.check_circle_rounded, size: 16, color: C.easy)],
      ],
    ),
  );
}

/// पुराने छात्रों के लिए एक बार: "बाकी सब अब ☰ मेनू में" (3 बार दिखकर या ✕ से बंद)
class MovedHint extends StatefulWidget {
  const MovedHint({super.key});
  static const storeKey = 'oprep_moved_hint_v1';
  static const maxShows = 3;
  @override
  State<MovedHint> createState() => _MovedHintState();
}

class _MovedHintState extends State<MovedHint> {
  bool? _show;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_show != null) return;
    final st = AppScope.read(context);
    final m = st.store.read(MovedHint.storeKey);
    final n = (m?['n'] as num?)?.toInt() ?? 0;
    // नया छात्र (onboarding अभी हुआ) — उसे मार्गदर्शन (tour) बताता है; पुराना छात्र = पहले से onboarded
    final closed = m?['closed'] == true;
    _show = !closed && n < MovedHint.maxShows && st.onboarded;
    if (_show!) st.store.write(MovedHint.storeKey, {'n': n + 1, 'closed': false});
  }

  void _close() {
    AppScope.read(context).store.write(MovedHint.storeKey, {'n': MovedHint.maxShows, 'closed': true});
    setState(() => _show = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_show != true) return const SizedBox.shrink();
    final s = AppScope.of(context).s;
    return InfoBox(
      key: const ValueKey('home_moved_hint'),
      tone: C.notes,
      margin: const EdgeInsets.only(top: Bx.gap),
      padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
      onTap: () {
        _close();
        HomeShell.openMenu(context);
      },
      child: Row(
        children: [
          const Icon(Icons.menu_rounded, color: C.notes, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(s.t('tk_moved'), style: ts(13.5, w: FontWeight.w700, h: 1.3)),
          ),
          IconButton(
            tooltip: s.t('close'),
            onPressed: _close,
            icon: const Icon(Icons.close_rounded, color: C.muted, size: 20),
          ),
        ],
      ),
    );
  }
}
