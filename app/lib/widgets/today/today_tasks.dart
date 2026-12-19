// "आज" टैब (निदेशक, 1 दिसंबर 2026 — ux_simplify/PLAN.md §1): इस पन्ने पर सिर्फ़ आज के काम।
//   • हेडर (सुनहरा पैनल) → "आज की पढ़ाई" का अलग डिब्बा (समय, लक्ष्य, पट्टी) → "आज का मिशन": सारे काम एक ही डिब्बे में,
//     पतली रेखाओं से अलग। पहला अधूरा काम खुला ("अभी यह करें": क्या + क्यों + कितने सिक्के + बटन)।
//   • ज़्यादा काम हों तो पहले 5, बाकी "और दिखाएँ" में; पूरे हुए काम एक तह में (दबाकर फिर कर सकते हैं)।
//   • सिक्कों की हर संख्या CoinRules से गिनी जाती है — कोड में कोई अलग अंक नहीं।
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue;

import '../../core/app_state.dart';
import '../../core/coins.dart';
import '../../core/storage.dart' show dayKey;
import '../../core/study_time.dart';
import '../../engine/mission.dart';
import '../../engine/qfilter.dart' show StudentLevel;
import '../../engine/schedule.dart';
import '../../integrations.dart';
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
  });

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
const todayOrder = ['levelup', 'mock', 'pet', 'ess', 'notes', 'ol', 'ca', 'quiz', 'fix', 'weak', 'arcade', 'paper', 'missed', 'room'];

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
        title = s.t('tk_notes_t');
        sub = s.f('tk_notes_sub', {'n': i.progress, 't': i.target});
        why = s.t('tk_notes_why');
        action = s.t('tk_notes_btn');
        final n = CoinRules.noteRead * i.target + CoinRules.missionTask;
        reward = s.f('tk_coins', {'n': n});
        short = plus(n);
        // v0.3.8 (audit T1): सीधे अगले न-पढ़े टॉपिक के नोट्स
        tap = () => openNextNotes(context, exam);
      case 'ol':
        title = s.t('tk_ol_t');
        sub = s.f('tk_ol_sub', {'n': i.progress, 't': i.target});
        why = s.t('tk_ol_why');
        action = s.t('tk_ol_btn');
        final n = CoinRules.oneliners25 * (i.target ~/ 25) + CoinRules.missionTask;
        reward = s.f('tk_coins', {'n': n});
        short = plus(n);
        tap = () => Navigator.push(context, page(DailyOneLinersScreen(exam: exam)));
      case 'ca':
        title = s.t('tk_ca_t');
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
        title = s.t('tk_paper_t');
        sub = s.t('tk_paper_sub');
        why = s.t('tk_paper_why');
        action = s.t('tk_paper_btn');
        final n = CoinRules.dailyPaperDone + CoinRules.missionTask;
        reward = s.f('tk_coins_right', {'n': n, 'c': CoinRules.quizCorrect});
        short = '${plus(n)}+';
        tap = () => startTest(context, () => Launch.dailyPaper(st, exam), tag: 'mission_paper');
      case 'room':
        title = s.t('tk_room_t');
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
        title = s.t('tk_ess_t');
        sub = s.f('tk_ess_sub', {'n': i.progress, 't': i.target});
        why = s.t('tk_ess_why');
        action = s.t('tk_ess_btn');
        reward = s.f('tk_coins_card', {'n': 1});
        short = null;
        tap = () => openEssentials(context);
      default: // pet
        title = s.t('tk_pet_t');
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
          backgroundColor: const Color(0xFF121722),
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
          title: s.t('tk_mock_t'),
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
            title: missed.length == 1 ? s.t('tk_missed_t') : s.f('missed_mock_n', {'n': missed.length}),
            sub: s.t('tk_missed_sub'),
            why: s.t('missed_mock_rule'),
            reward: s.f('tk_coins_right', {'n': CoinRules.mockDone, 'c': CoinRules.quizCorrect}),
            rewardShort: '${plus(CoinRules.mockDone)}+',
            action: s.t('tk_missed_btn'),
            onTap: () => showMissedMocks(context, exam, missed),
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
  final s = st.s;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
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
    ),
  );
}

/// v0.3.8 (audit T1): "आज के नोट्स" — सीधे अगला न-पढ़ा टॉपिक: पहले पढ़ाई टैब में चुना टॉपिक, फिर उसी विषय/पैक का
/// पहला न-पढ़ा (नोट्स वाला)। कुछ न मिले तो पढ़ाई टैब।
Future<void> openNextNotes(BuildContext context, String exam) async {
  final st = AppScope.read(context);
  if (!st.examAvailable(exam)) {
    HomeShell.goTab(context, 1);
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
  final t = nextUnreadTopic(st, exam, m);
  if (t == null) {
    HomeShell.goTab(context, 1);
    return;
  }
  await Navigator.push(context, page(NotesScreen(exam: exam, topic: t)));
}

/// अगला न-पढ़ा टॉपिक (नोट्स वाला)
Topic? nextUnreadTopic(AppState st, String exam, Manifest m) {
  bool unread(Topic t) => t.notes && !st.progress.noteRead(exam, t.id);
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
    final now = st.now;
    final sec = st.tracker.todaySeconds;
    const target = StudyTracker.dailyTargetSec;
    final done = sec >= target;
    final rest = Schedule.isRestDay(now) && Integrations.petExams.contains(st.exam);
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 8),
      child: GameCard(
        key: const ValueKey('study_today'),
        pad: const EdgeInsets.fromLTRB(12, 7, 12, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.t('today_study'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: Colors.white, height: 1.15),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      '${hmShort(st, sec)} / ${hmShort(st, target)}',
                      key: const ValueKey('study_today_line'),
                      maxLines: 1,
                      style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14.5, color: done ? G.green : G.gold1, height: 1.15),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SlantHud(value: sec / target, segments: 16, key: const ValueKey('study_today_bar')),
            if (st.tracker.selfToday > 0) ...[
              const SizedBox(height: 5),
              Text(s.f('self_today', {'m': st.tracker.selfToday}), style: ts(12, c: G.muted)),
            ],
            if (rest)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  s.t('tk_rest'),
                  style: ts(12.5, c: C.greenText, w: FontWeight.w700),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// तिरछे टुकड़ों वाली HUD-पट्टी (गेम-रूप): भरे टुकड़े सुनहरे, बाकी धुंधले
class SlantHud extends StatelessWidget {
  const SlantHud({super.key, required this.value, this.segments = 16, this.height = 9, this.color = G.gold2});
  final double value;
  final int segments;
  final double height;
  final Color color;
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
                  decoration: ShapeDecoration(
                    shape: const SlantBorder(slant: 4),
                    gradient: i < full.floor()
                        ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.gold1, G.gold2])
                        : (i < full ? LinearGradient(colors: [G.gold2, G.gold2, Colors.white.withValues(alpha: .10)], stops: [0, full - i, full - i]) : null),
                    color: i < full ? null : Colors.white.withValues(alpha: .10),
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
      colors: [Color(0xFFFFF1C2), C.goldLight, C.gold, Color(0xFFB8860B), C.goldLight],
      stops: [0, .3, .55, .8, 1],
    ).createShader(r),
    child: Text(
      text,
      style: ts(size, w: FontWeight.w800, c: Colors.white, h: 1.2),
    ),
  );
}

// =====================================================================================
/// v0.3.8 (निदेशक): "आज का मिशन" — सातों काम हमेशा दिखते हैं, 1…7 क्रमांक (चमकते सुनहरे अंक), हर काम के नीचे
/// सुनहरी पट्टी जो उसी काम की प्रगति है (पूरा = भरी + ✓)। कोई तह/"आगे के काम" नहीं। हर पंक्ति दबाने पर
/// हल्का दबाव-असर और सीधे वही काम खुलता है।
class TodayMission extends StatelessWidget {
  const TodayMission({super.key, required this.exam, required this.items, required this.available, this.fallback});
  final String exam;
  final List<MissionItem> items;
  final bool available;

  /// चुनी परीक्षा की सामग्री न हो तो साफ़ वाक्य
  final String? fallback;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final tasks = buildTodayTasks(context, st, exam, items, available);
    final ids = {for (final i in items) i.id};
    // दिखाने का क्रम todayOrder से (नोट्स → वन-लाइनर → करंट अफ़ेयर्स → क्विज़ …)
    final mission = [
      for (final t in tasks)
        if (ids.contains(t.id)) t,
    ];
    final extra = [
      for (final t in tasks)
        if (!ids.contains(t.id) && t.id != 'fix') t,
    ];
    final fix = tasks.where((t) => t.id == 'fix').firstOrNull;
    final count = items.where((i) => i.done).length;
    final allDone = items.where((i) => !i.optional).every((i) => i.done);
    final coinStyle = const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12.5, color: G.muted, height: 1.1);
    final coinNum = const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 12.5, color: G.gold1, height: 1.1);
    return Column(
      key: const ValueKey('home_mission'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // शीर्षक + "3/7" एक ही पंक्ति में
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 2, 2, 6),
          child: Row(
            children: [
              Expanded(child: GameTitle(s.t('ga_missions'), size: 18)),
              const SizedBox(width: 8),
              Container(
                key: const ValueKey('home_mission_count'),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: ShapeDecoration(
                  shape: const SlantBorder(slant: 6, side: BorderSide(color: G.gold2, width: 1.2)),
                  color: G.deep(G.gold2, .25),
                ),
                child: Text(
                  '$count/${items.length}',
                  style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 13, color: G.gold1, height: 1.2),
                ),
              ),
            ],
          ),
        ),
        if (fallback != null)
          Padding(
            key: const ValueKey('home_exam_fallback'),
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 4),
            child: Text(fallback!, style: ts(12.5, c: G.muted)),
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
                padding: const EdgeInsets.only(bottom: 5),
                child: _MissionStrip(n: i + 1, task: t, color: G.strip(i)),
              ),
          ],
        ),
        // सिक्के एक ही पंक्ति में (हर पंक्ति में नहीं)
        Padding(
          key: const ValueKey('home_mission_coins'),
          padding: const EdgeInsets.fromLTRB(2, 0, 4, 8),
          child: Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${s.t('ga_each')} ', style: coinStyle),
                  const GoldCoin(size: 15),
                  Text(' +${CoinRules.missionTask}', style: coinNum),
                  Text('  ·  ${s.t('ga_all_done')} ', style: coinStyle),
                  const GoldCoin(size: 15),
                  Text(' +${CoinRules.missionAll}', style: coinNum),
                ],
              ),
            ),
          ),
        ),
        // ग़लतियाँ = बड़ा मोटा लाल बटन, लगातार चमक (ख़तरे वाली बात)
        if (fix != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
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
                            style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: G.gold1, height: 1.1),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        // बाकी ख़ास काम (मॉक, छूटे मॉक, कमज़ोर टॉपिक, लेवल-अप) — पतली पट्टियाँ, बिना अलग शीर्षक
        for (final t in extra)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: _MissionStrip(task: t, color: t.id == 'levelup' ? G.special1 : t.color),
          ),
      ],
    );
  }
}

/// एक मिशन = तिरछी रंगीन पट्टी: क्रमांक · शीर्षक (सफ़ेद, मोटा) · उप-पंक्ति (पट्टी के रंग में) · "चलो ▶"/✓ · नीचे प्रगति-बार
class _MissionStrip extends StatelessWidget {
  const _MissionStrip({this.n, required this.task, required this.color});
  final int? n;
  final TodayTask task;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final t = task;
    final s = AppScope.of(context).s;
    return Opacity(
      key: ValueKey('mission_${t.id}'),
      opacity: t.enabled ? 1 : .5,
      child: GameStrip(
        key: ValueKey('mission_bar_${t.id}'),
        color: color,
        title: t.title,
        sub: t.sub,
        done: t.done,
        progress: t.done ? 1 : t.fraction,
        // 19 दिसं 2026 (निदेशक: कार्ड-ऊँचाई कम): 48 → 42dp — सात काम एक नज़र में
        height: 42,
        // समीक्षा 12 🟠5: लंबे मिशन-शीर्षक (320 पर) "…" से न कटें — ज़रूरत हो तो दूसरी पंक्ति
        titleLines: 2,
        onTap: t.enabled ? t.onTap : null,
        lead: n == null
            ? Icon(t.icon, size: 18, color: color)
            : SizedBox(
                width: 16,
                child: Text(
                  '$n',
                  key: ValueKey('home_mnum_$n'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 18, color: Color.lerp(color, Colors.white, .2), height: 1),
                ),
              ),
        trailing: ValueListenableBuilder<Object?>(
          valueListenable: launching,
          builder: (context, busy, _) => busy == 'mission_${t.id}'
              ? Padding(
                  padding: const EdgeInsets.all(4),
                  child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.2, color: color)),
                )
              : StripGo(color: color, label: s.t('ga_go'), done: t.done),
        ),
      ),
    );
  }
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
        gradient: LinearGradient(colors: [G.deep(G.green, .35), const Color(0xFF0D1122)]),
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
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(colors: [Color(0xFF3A2B0B), Color(0xFF17120A)]),
        border: Border.all(color: done ? C.easy : C.gold, width: 2),
        boxShadow: lite ? null : [BoxShadow(color: C.gold.withValues(alpha: .28), blurRadius: 10, spreadRadius: -3)],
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
          ShimmerSweep(shape: const CircleBorder(), strength: .38, offset: n * .13, period: const Duration(milliseconds: 3800), child: face),
          if (done)
            Positioned(
              right: -3,
              bottom: -3,
              child: Container(
                decoration: const BoxDecoration(color: C.bg, shape: BoxShape.circle),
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
