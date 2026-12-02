// "आज" टैब (निदेशक, 1 दिसंबर 2026 — ux_simplify/PLAN.md §1): इस पन्ने पर सिर्फ़ आज के काम।
//   • हेडर (सुनहरा पैनल) → "आज की पढ़ाई" का अलग डिब्बा (समय, लक्ष्य, पट्टी) → "आज का मिशन": सारे काम एक ही डिब्बे में,
//     पतली रेखाओं से अलग। पहला अधूरा काम खुला ("अभी यह करें": क्या + क्यों + कितने सिक्के + बटन)।
//   • ज़्यादा काम हों तो पहले 5, बाकी "और दिखाएँ" में; पूरे हुए काम एक तह में (दबाकर फिर कर सकते हैं)।
//   • सिक्कों की हर संख्या CoinRules से गिनी जाती है — कोड में कोई अलग अंक नहीं।
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/coins.dart';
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
const todayOrder = ['levelup', 'mock', 'pet', 'ess', 'notes', 'ol', 'ca', 'quiz', 'fix', 'arcade', 'paper', 'missed', 'room'];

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
        sub = s.f('tk_ca_sub', {'a': st.feeds.ca?.issue.ank ?? ''});
        why = s.t('tk_ca_why');
        action = s.t('tk_ca_btn');
        reward = s.f('tk_coins', {'n': CoinRules.missionTask});
        short = plus(CoinRules.missionTask);
        tap = () => Navigator.push(context, page(const CurrentAffairsScreen()));
      case 'quiz':
        title = s.f('tk_quiz_t', {'n': Launch.missionQuizTarget});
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
        sub = s.f('tk_arcade_sub', {'g': arcadeMissionTask(st).title(st.lang)});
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
    out.add(TodayTask(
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
        fraction: i.target <= 0 ? (i.done ? 1 : 0) : (i.progress / i.target).clamp(0.0, 1.0)));
  }

  // ---- हालत से आए काम (गिनती/बोनस में नहीं)
  if (st.levelUpSuggested) {
    out.add(TodayTask(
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
        builder: (c) => const SafeArea(child: Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 16), child: LevelUpCard())),
      ),
    ));
  }
  if (available) {
    final mockToday = Schedule.mockWindowOpen(now);
    if (mockToday) {
      final done = st.progress.mockForWeek(exam, Schedule.weekKey(now)) != null;
      final left = Schedule.mockTimeLeft(now);
      out.add(TodayTask(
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
      ));
    } else {
      final missed = Schedule.missedSundays(
        now,
        st.profile.createdAt.isEmpty ? now : DateTime.parse(st.profile.createdAt),
        (wk) => st.progress.mockForWeek(exam, wk) != null,
      );
      if (missed.isNotEmpty) {
        out.add(TodayTask(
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
        ));
      }
    }
    final weak = st.progress.weakTopics(exam: exam);
    final due = st.progress.dueMistakes(exam);
    if (weak.isNotEmpty || due.isNotEmpty) {
      final wt = weak.isEmpty ? null : weak.first.$2;
      final t = wt == null ? null : st.repo.manifestIfLoaded(exam)?.topicById[wt];
      out.add(TodayTask(
        id: 'fix',
        icon: Icons.replay_rounded,
        color: C.medium,
        title: wt != null ? s.f('tk_weak_t', {'t': t?.name(st.lang) ?? wt, 'p': ((weak.first.$3) * 100).round()}) : s.f('tk_fix_t', {'n': due.length}),
        sub: due.isNotEmpty ? s.f('due_mistakes', {'n': due.length}) : s.t('tk_fix_sub'),
        why: s.t('tk_fix_why'),
        reward: s.f('tk_coins_fix', {'n': CoinRules.mistakeFixed}),
        rewardShort: null,
        action: s.t('tk_fix_btn'),
        onTap: () => wt != null ? startTest(context, () => Launch.weak(st, exam, wt)) : startMistakes(context, exam),
      ));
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
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
              child: Row(children: [
                const Icon(Icons.event_busy_rounded, color: C.orange),
                const SizedBox(width: 10),
                Expanded(child: Text('${s.t('wd_7')}, ${d.day} ${s.t('mo_${d.month}')}', style: h3)),
                const Icon(Icons.play_arrow_rounded, color: C.mock),
              ]),
            ),
            const SizedBox(height: 8),
          ],
        ]),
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
  final m = await st.repo.manifest(exam);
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
    return SectionBox(
      key: const ValueKey('study_today'),
      title: s.t('today_study'),
      icon: Icons.schedule_rounded,
      tone: C.ol,
      offset: .2,
      trailing: GoldStrip('${s.t('wd_${now.weekday}')}, ${now.day} ${s.t('mo_${now.month}')}', key: const ValueKey('study_today_date'), size: 13.5),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        MetalGoldText(s.f('t8_daily_goal', {'t': hmLong(st, target)}), key: const ValueKey('study_today_goal'), size: 24),
        const SizedBox(height: 4),
        Text(
          done ? s.f('t8_studied_done', {'a': hmLong(st, sec)}) : s.f('t8_studied_left', {'a': hmLong(st, sec), 'b': hmLong(st, target - sec)}),
          key: const ValueKey('study_today_line'),
          style: ts(15, w: FontWeight.w700, c: done ? C.easy : C.text, h: 1.3),
        ),
        const SizedBox(height: 8),
        HudBar(value: sec / target, segments: 16, color: const Color(0xFFFFE6A3), color2: C.gold, height: 14),
        if (st.tracker.selfToday > 0) ...[const SizedBox(height: 6), Text(s.f('self_today', {'m': st.tracker.selfToday}), style: ts(12.5, c: C.text))],
        if (rest) Padding(padding: const EdgeInsets.only(top: 6), child: Text(s.t('tk_rest'), style: ts(13, c: C.greenText, w: FontWeight.w700))),
      ]),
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
        child: Text(text, style: ts(size, w: FontWeight.w800, c: Colors.white, h: 1.2)),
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
    final mission = [for (final t in tasks) if (ids.contains(t.id)) t];
    final extra = [for (final t in tasks) if (!ids.contains(t.id)) t];
    final count = items.where((i) => i.done).length;
    final allDone = items.where((i) => !i.optional).every((i) => i.done);
    return SectionBox(
      key: const ValueKey('home_mission'),
      title: s.t('mission'),
      icon: Icons.flag_rounded,
      tone: C.gold,
      offset: .6,
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: C.tint(C.gold, .18), borderRadius: BorderRadius.circular(999), border: Border.all(color: Bx.edge(C.gold))),
        child: Text(s.f('n_of_done', {'a': count, 'b': items.length}), style: ts(13.5, w: FontWeight.w800, c: C.gold)),
      ),
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (fallback != null) Padding(key: const ValueKey('home_exam_fallback'), padding: const EdgeInsets.only(bottom: 4), child: Text(fallback!, style: small)),
            if (!available) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(s.t('exam_no_content'), style: small)),
            if (!allDone) Text(s.f('tk_bonus', {'n': CoinRules.missionAll}), style: ts(13.5, c: C.text, w: FontWeight.w600)),
          ]),
        ),
        if (allDone) _AllDone(),
        Column(key: const ValueKey('mission_list'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, t) in mission.indexed) _NumberedTask(n: i + 1, task: t),
        ]),
        if (extra.isNotEmpty) ...[
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: GoldStrip(s.t('t8_extra_tasks'), icon: Icons.star_rounded, size: 14)),
          const SizedBox(height: 4),
          BoxRows(children: [for (final t in extra) _TaskRow(task: t)]),
        ],
      ]),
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: C.tint(C.easy, .14), borderRadius: BorderRadius.circular(12), border: Border.all(color: Bx.edge(C.easy))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.emoji_events_rounded, color: C.gold, size: 28),
          const SizedBox(width: 10),
          Expanded(child: Text(s.t('tk_all_t'), style: ts(16, w: FontWeight.w800, h: 1.25))),
        ]),
        const SizedBox(height: 4),
        Text(s.f('tk_all_s', {'n': CoinRules.missionAll}), style: small),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerLeft, child: TonalBtn(s.t('tk_all_btn'), color: C.notes, icon: Icons.menu_book_rounded, onPressed: () => HomeShell.goTab(context, 1))),
      ]),
    );
  }
}

/// सिक्कों की छोटी chip ("+25")
class _CoinTag extends StatelessWidget {
  const _CoinTag(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(color: C.goldBg, borderRadius: BorderRadius.circular(999), border: Border.all(color: C.goldDeep)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.toll_rounded, size: 14, color: C.gold),
          const SizedBox(width: 3),
          Text(text, style: numStyle(12.5, color: C.gold)),
        ]),
      );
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
      child: Stack(clipBehavior: Clip.none, children: [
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
      ]),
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
            child: InkWell(
              borderRadius: r,
              splashColor: C.gold.withValues(alpha: .18),
              highlightColor: Colors.transparent,
              onTap: widget.onTap,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// एक क्रमांकित काम: [1] शीर्षक · छोटी पंक्ति · सिक्के · ›  /  नीचे सुनहरी प्रगति-पट्टी
class _NumberedTask extends StatelessWidget {
  const _NumberedTask({required this.n, required this.task});
  final int n;
  final TodayTask task;
  @override
  Widget build(BuildContext context) {
    final t = task;
    return Opacity(
      opacity: t.enabled ? 1 : .5,
      child: Semantics(
        button: true,
        label: '$n. ${t.title}. ${t.sub}${t.reward == null ? '' : '. ${t.reward}'}',
        excludeSemantics: true,
        child: Column(key: ValueKey('mission_${t.id}'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PressPop(
            onTap: t.enabled ? t.onTap : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 60),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 2, 8),
                child: Row(children: [
                  GoldNumeral(n, done: t.done),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.title,
                          maxLines: 2,
                          style: ts(15.5, w: FontWeight.w800, c: t.done ? C.muted : C.text, h: 1.25)
                              .copyWith(decoration: t.done ? TextDecoration.lineThrough : null, decorationColor: C.muted)),
                      Text(t.sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12.5, c: C.muted, h: 1.25)),
                    ]),
                  ),
                  if (!t.done && t.rewardShort != null) ...[const SizedBox(width: 6), _CoinTag(t.rewardShort!)],
                  ValueListenableBuilder<Object?>(
                    valueListenable: launching,
                    builder: (context, busy, _) => busy == 'mission_${t.id}'
                        ? const Padding(padding: EdgeInsets.all(6), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: C.gold)))
                        : Icon(Icons.chevron_right_rounded, color: t.done ? C.faint : C.gold),
                  ),
                ]),
              ),
            ),
          ),
          TaskProgressBar(value: t.done ? 1 : t.fraction, done: t.done, key: ValueKey('mission_bar_${t.id}')),
        ]),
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
        child: Row(children: [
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
                      gradient: LinearGradient(colors: done ? const [Color(0xFF2E9E5B), C.easy] : const [C.goldDeep, C.gold, C.goldLight]),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (done) ...[const SizedBox(width: 6), const Icon(Icons.check_circle_rounded, size: 16, color: C.easy)],
        ]),
      );
}

/// ख़ास काम (मॉक, छूटे मॉक, कमज़ोर टॉपिक, लेवल-अप) — एक पंक्ति: आइकन · शीर्षक + छोटी पंक्ति · सिक्के · ›
class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task});
  final TodayTask task;
  @override
  Widget build(BuildContext context) {
    final t = task;
    return Opacity(
      opacity: t.enabled ? 1 : .45,
      child: Semantics(
        button: true,
        label: '${t.title}. ${t.sub}${t.reward == null ? '' : '. ${t.reward}'}',
        excludeSemantics: true,
        child: PressPop(
          key: ValueKey('mission_${t.id}'),
          onTap: t.enabled ? t.onTap : null,
          radius: 10,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 2, 6),
              child: Row(children: [
                HexIcon(t.icon, color: t.done ? C.easy : t.color, size: 34, done: t.done),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.title,
                        maxLines: 2,
                        style: ts(15.5, w: FontWeight.w800, c: t.done ? C.faint : C.text, h: 1.25)
                            .copyWith(decoration: t.done ? TextDecoration.lineThrough : null, decorationColor: C.faint)),
                    Text(t.sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12.5, c: C.muted, h: 1.25)),
                  ]),
                ),
                if (!t.done && t.rewardShort != null) ...[const SizedBox(width: 6), _CoinTag(t.rewardShort!)],
                Icon(Icons.chevron_right_rounded, color: t.done ? C.faint : t.color),
              ]),
            ),
          ),
        ),
      ),
    );
  }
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
      child: Row(children: [
        const Icon(Icons.menu_rounded, color: C.notes, size: 22),
        const SizedBox(width: 8),
        Expanded(child: Text(s.t('tk_moved'), style: ts(13.5, w: FontWeight.w700, h: 1.3))),
        IconButton(tooltip: s.t('close'), onPressed: _close, icon: const Icon(Icons.close_rounded, color: C.muted, size: 20)),
      ]),
    );
  }
}
