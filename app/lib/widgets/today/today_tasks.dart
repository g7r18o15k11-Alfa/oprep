// "आज" टैब (निदेशक, 1 दिसंबर 2026 — ux_simplify/PLAN.md §1): इस पन्ने पर सिर्फ़ आज के काम।
//   • हेडर (सुनहरा पैनल) → "आज की पढ़ाई" का अलग डिब्बा (समय, लक्ष्य, पट्टी) → "आज का मिशन": सारे काम एक ही डिब्बे में,
//     पतली रेखाओं से अलग। पहला अधूरा काम खुला ("अभी यह करें": क्या + क्यों + कितने सिक्के + बटन)।
//   • ज़्यादा काम हों तो पहले 5, बाकी "और दिखाएँ" में; पूरे हुए काम एक तह में (दबाकर फिर कर सकते हैं)।
//   • सिक्कों की हर संख्या CoinRules से गिनी जाती है — कोड में कोई अलग अंक नहीं।
import 'package:oprep_style/plain.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue;

import '../../screens/study.dart' show showPyqPicker;
import '../../core/exam_shelf.dart' show noFullPaperExams, sampleExams;
import '../../core/app_state.dart';
import '../../core/coins.dart';
import '../../core/storage.dart' show dayKey;
import '../../core/study_time.dart';
import '../../engine/mission.dart';
import '../../engine/qfilter.dart' show StudentLevel;
import '../../engine/schedule.dart';
import '../../integrations.dart';
import '../../screens/alfa_soon.dart' show openAlfaSoon;
import '../../engine/builder.dart' show StudyBuilder;
import '../../screens/coinloot.dart' show openCoinLoot;
import '../../screens/news.dart' show openNews;
import '../../screens/papers.dart' show PapersScreen;
import '../../screens/record_flow.dart' show RecordSession;
import '../../screens/current_affairs.dart';
import '../../screens/essentials.dart';
import '../../content/models.dart';
import '../../screens/home.dart' show LevelUpCard, missionLook;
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
    this.lockLabel,
    this.count,
  });

  /// पट्टी पर छोटी गिनती "1/2", "25/50" (एक से ज़्यादा लक्ष्य वाले मिशन; null = नहीं)
  final String? count;

  /// अभी खुला नहीं (जैसे साप्ताहिक मॉक — केवल रविवार): "चलो" की जगह 🔒 + दिन, दबाने पर कुछ नहीं
  final bool locked;

  /// 🔒 के साथ क्या लिखें ("शनि")
  final String? lockLabel;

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

/// दिखाने का क्रम, निदेशक (27 दिसं): आज का समाचार → करंट अफ़ेयर्स → अपनी ग़लतियाँ → फ़्लैश कार्ड → स्टडी नोट्स → वन-लाइनर →
/// MCQ → पूरा पेपर। साप्ताहिक टेस्ट रोज़ की सूची में नहीं, "इस हफ़्ते के काम" में ([buildWeekTasks])।
const todayOrder = ['news', 'ca', 'fix', 'ess', 'room', 'ol', 'quiz', 'paper', 'pet', 'weak', 'levelup'];

void _openPhysical(BuildContext context) {
  final st = AppScope.read(context);
  Navigator.push(context, page(Integrations.physicalScreen(context, exam: st.exam, lang: st.lang, gender: st.profile.gender)));
}

/// आज के सारे काम, दिखाने के क्रम में (पूरे हुए भी — UI उन्हें तह में रखता है)
List<TodayTask> buildTodayTasks(BuildContext context, AppState st, String exam, List<MissionItem> items, bool available) {
  final s = st.s;
  String plus(int n) => '+$n';
  final out = <TodayTask>[];

  for (final i in items) {
    final (icon, color) = missionLook(i.id);
    final enabled = available || const {'room', 'pet', 'news', 'ca'}.contains(i.id);
    final id = i.id;
    late final String title, sub, why, action;
    String? reward, short;
    late final VoidCallback tap;
    switch (id) {
      case 'news':
        title = s.t('nw_title');
        sub = s.t('nw_sub');
        why = s.t('nw_sub');
        action = s.t('ga_go');
        reward = s.f('tk_coins', {'n': CoinRules.missionTask});
        short = plus(CoinRules.missionTask);
        tap = () => openNews(context);
      case 'fix':
        // निदेशक (27 दिसं): ग़लतियाँ करंट अफ़ेयर्स के ठीक बाद, बाकी मिशनों जैसी पट्टी (पहले ऊपर अलग बड़ा लाल बटन)
        final open = st.progress.openMistakes(exam).length;
        title = open == 0 ? s.t('mk_page_title') : s.f('aaj3_m_fix', {'n': open});
        sub = s.t('tk_fix_sub');
        why = s.t('tk_fix_why');
        action = s.t('tk_fix_btn');
        reward = s.f('tk_coins_fix', {'n': CoinRules.mistakeFixed});
        short = s.f('ga_per_q', {'n': CoinRules.mistakeFixed});
        tap = () => startMistakes(context, exam);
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
        title = s.t('aaj3_m_room');
        sub = s.f('tk_room_sub', {'t': fmtHM(st, st.tracker.todaySeconds)});
        why = s.t('tk_room_why');
        action = s.t('tk_room_btn');
        reward = s.f('tk_coins_min', {'n': CoinRules.studyPerMin});
        short = s.f('tk_per_min', {'n': CoinRules.studyPerMin});
        tap = () => HomeShell.goTab(context, 2);
      case 'ess':
        title = s.f('aaj3_m_ess', {'n': i.target});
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
          backgroundColor: const Duo(0xFF121722, 0xFFFFFDF6, 0xFFFFFFFF),
          builder: (c) => const SafeArea(
            child: Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 16), child: LevelUpCard()),
          ),
        ),
      ),
    );
  }
  if (available) {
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

/// "इस हफ़्ते के काम" (निदेशक, 27 दिसं): सोमवार से रविवार, हर हफ़्ते नए। गिनती [buildWeek], बटन यहाँ।
List<TodayTask> buildWeekTasks(BuildContext context, AppState st, String exam, bool available) {
  final s = st.s;
  final now = st.now;
  return [
    for (final i in st.weekItems(exam))
      () {
        final (IconData icon, VoidCallback tap) = switch (i.id) {
          'pyq' when noFullPaperExams.contains(exam) => (Icons.history_edu_rounded, () => showPyqPicker(context, exam)),
          'pyq' when sampleExams.contains(exam) => (Icons.history_edu_rounded, () => Navigator.push(context, page(PapersScreen(exam: exam, samples: true)))),
          'pyq' || 'mock' => (i.id == 'pyq' ? Icons.history_edu_rounded : Icons.emoji_events_rounded, () => Navigator.push(context, page(PapersScreen(exam: exam)))),
          'loot' => (Icons.flash_on_rounded, () => openCoinLoot(context)),
          'wtest' => (Icons.fact_check_rounded, () => openWeekTest(context, exam)),
          'rec' => (Icons.videocam_rounded, () => recordOneGame(context, exam)),
          _ => (Icons.replay_rounded, () => startTest(context, () => Launch.weekMistakes(st, exam), tag: 'mission_wfix')),
        };
        // साप्ताहिक टेस्ट शनि-रवि को खुलता है; पिछले हफ़्ते का अधूरा टेस्ट किसी भी दिन
        final locked = i.id == 'wtest' && !i.done && !Schedule.weekTestOpen(now) && Launch.weekUnfinished(st, exam) == null;
        final word = i.id != 'pyq' ? i.id : (sampleExams.contains(exam) ? 'army' : (noFullPaperExams.contains(exam) ? 'pyqn' : 'pyq'));
        return TodayTask(
          id: 'w_${i.id}',
          icon: icon,
          color: C.mock,
          title: s.t('wk_t_$word'),
          sub: s.t('wk_s_$word'),
          why: null,
          reward: null,
          rewardShort: '+${CoinRules.weekTask}',
          action: s.t('ga_go'),
          onTap: tap,
          done: i.done,
          enabled: available || i.id == 'loot',
          locked: locked,
          lockLabel: s.t('wk_sat'),
          count: i.target > 1 ? '${i.progress}/${i.target}' : null,
          fraction: i.progress / i.target,
        );
      }(),
  ];
}

/// साप्ताहिक टेस्ट: इस हफ़्ते जो पढ़ा उसी से। कुछ न पढ़ा हो तो ख़ाली टेस्ट नहीं, साफ़ बात और पढ़ाई का बटन;
/// कम पढ़ा हो तो पहले बता दिया जाता है कि टेस्ट छोटा है और क्यों।
Future<void> openWeekTest(BuildContext context, String exam) async {
  final st = AppScope.read(context);
  final last = Launch.weekUnfinished(st, exam) != null;
  if (!last) {
    final n = st.progress.studiedTopics(exam, st.progress.week).length;
    final made = st.progress.weekTests.containsKey('$exam|${st.progress.week}');
    if (!made && n < StudyBuilder.weekSmallTopics) {
      final go = await showDialog<bool>(
        context: context,
        builder: (c) {
          final s = AppScope.of(c).s;
          return AlertDialog(
            key: const ValueKey('week_small'),
            title: Text(s.t(n == 0 ? 'wk_none_t' : 'wk_small_t')),
            content: Text(n == 0 ? s.t('wk_none_s') : s.f('wk_small_s', {'n': n})),
            actions: [
              GameBtn(key: const ValueKey('week_study'), label: s.t('wk_go_study'), height: 38, expand: false, kind: n == 0 ? GameBtnKind.gold : GameBtnKind.dark, onTap: () => Navigator.pop(c, false)),
              if (n > 0) GameBtn(key: const ValueKey('week_start'), label: s.t('wk_start_small'), height: 38, expand: false, onTap: () => Navigator.pop(c, true)),
            ],
          );
        },
      );
      if (!context.mounted || go == null) return;
      if (!go) return HomeShell.goTab(context, 1);
    }
  }
  await startTest(context, () => Launch.weekTest(st, exam, resumeLast: last), tag: 'mission_w_wtest');
}

/// "एक गेम रिकॉर्ड करके डालो": रिकॉर्ड-बटन तैयार करके सीधे MCQ खेल; वीडियो शेयर करने पर काम पूरा (record_flow.dart)
Future<void> recordOneGame(BuildContext context, String exam) async {
  final st = AppScope.read(context);
  RecordSession.instance.arm(true);
  toast(context, st.s.t('rs_again_hint'));
  await startTest(context, () => Launch.dailyQuiz(st, exam), tag: 'mission_w_rec');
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
/// आज पढ़ा समय: एक ही पतली पंक्ति "पढ़ाई का समय ▰▰▱ 8 मि / 4 घं" (निदेशक, 27 दिसं 2026: "पूरे स्क्रीन के एलिमेंट को
/// थोड़ा कॉम्पैक्ट बनाइए")। यहाँ कोई टाइमर/शुरू बटन नहीं; पढ़ाई ऐप की study screens अपने-आप गिनती हैं।
class StudyTodayBox extends StatelessWidget {
  const StudyTodayBox({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final sec = st.tracker.todaySeconds;
    const target = StudyTracker.dailyTargetSec;
    final done = sec >= target;
    Widget fit(Alignment a, Widget child) => Flexible(flex: 3, child: FittedBox(fit: BoxFit.scaleDown, alignment: a, child: child));
    return Padding(
      key: const ValueKey('study_today'),
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 5),
      child: SizedBox(
        height: 20,
        child: Row(
          children: [
            fit(
              Alignment.centerLeft,
              Text(
                // सेल्फ़ स्टडी के मिनट इसी कुल समय में गिने जा चुके हैं, इसलिए अलग पंक्ति नहीं
                s.t('aaj3_time'),
                key: const ValueKey('study_today_title'),
                maxLines: 1,
                style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 13.5, color: G.text.pg, height: 1.1),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(flex: 4, child: SlantHud(value: sec / target, segments: 14, height: 7, hue: true, key: const ValueKey('study_today_bar'))),
            const SizedBox(width: 8),
            fit(
              Alignment.centerRight,
              Text(
                '${hmShort(st, sec)} / ${hmShort(st, target)}',
                key: const ValueKey('study_today_line'),
                maxLines: 1,
                style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13.5, color: (done ? G.green : G.gold1).pg, height: 1.1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// लाइट: प्रगति की रेखाएँ लाल (निदेशक, 27 दिसं 2026): भरा हिस्सा चटख, ख़ाली हल्का लाल
const lightLineDone = Duo(0xFFFF2A2A, 0xFFFF2A2A, 0xFFC62828), lightLineRest = Duo(0xFFD9A3A3, 0xFFD9A3A3, 0xFFC62828);

/// तिरछे टुकड़ों वाली HUD-पट्टी (गेम-रूप): भरे टुकड़े सुनहरे, बाकी धुंधले
class SlantHud extends StatelessWidget {
  const SlantHud({super.key, required this.value, this.segments = 16, this.height = 9, this.color = G.gold2, this.hue = false, this.line = false, this.fill});
  final double value;

  /// भरे टुकड़ों का पक्का रंग ([hue] की जगह): सफ़ेद में लाल पट्टी के नीचे की रेखा हरी, ताकि उसमें न मिले
  final Color? fill;
  final int segments;
  final double height;
  final Color color;

  /// रंग-बदलती पट्टी (स्थायी नियम 5): भरे टुकड़े एक ठोस रंग जो प्रगति के साथ लाल → पीला → हरा → आसमानी
  final bool hue;

  /// शीर्षक के नीचे की प्रगति-रेखा: लाइट में लाल
  final bool line;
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
                          color: line && Duo.golden ? (i < full.floor() ? lightLineDone : lightLineRest) : i < full.floor() ? (fill ?? ProgressHue.at(v)) : (i < full ? (fill ?? ProgressHue.at(v)).withValues(alpha: .5) : C.hi.pg.withValues(alpha: Duo.golden ? .22 : .10)),
                        )
                      : ShapeDecoration(
                    shape: const SlantBorder(slant: 4),
                    gradient: i < full.floor()
                        ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.goldA, G.goldB])
                        : (i < full ? OpLinear(colors: [G.goldB, G.goldB, Colors.white.withValues(alpha: .10)], stops: [0, full - i, full - i]) : null),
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
    shaderCallback: (r) => const OpLinear(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Duo(0xFFFFF1C2, 0xFFFFF1C2, 0xFFFFFFFF), Duo(0xFFFFE6A3, 0xFFFFE6A3, 0xFF1457B8), Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8), Duo(0xFFB8860B, 0xFFB8860B, 0xFF1457B8), Duo(0xFFFFE6A3, 0xFFFFE6A3, 0xFF1457B8)],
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
    final ids = {for (final i in items) i.id};
    final week = buildWeekTasks(context, st, exam, available);
    // दिखाने का क्रम todayOrder से (नोट्स → वन-लाइनर → करंट अफ़ेयर्स → MCQ → खेल → पेपर → सेल्फ़ स्टडी → साप्ताहिक मॉक)
    final mission = [
      for (final t in tasks)
        if (ids.contains(t.id)) t,
    ];
    final extra = [
      for (final t in tasks)
        if (!ids.contains(t.id)) t,
    ];
    final count = mission.where((t) => t.done).length;
    final total = mission.length;
    final allDone = items.where((i) => !i.optional).every((i) => i.done);
    final slots = mission.length + week.length + extra.length;
    _sync(slots);
    // पहला अधूरा मिशन: उसी का "चलो" भरा सुनहरा, बाकी के केवल सुनहरी किनार वाले
    final nextId = mission.where((t) => !t.done && t.enabled && !t.locked).firstOrNull?.id;
    Widget strip(TodayTask t, int i, {int? n, bool wrap = false}) => Opacity(
      key: ValueKey('mission_${t.id}'),
      opacity: t.enabled || t.locked ? 1 : .5,
      child: AajMissionStrip(
        key: ValueKey('mission_bar_${t.id}'),
        n: n,
        task: t,
        color: aajStripColor(t.id),
        next: t.id == nextId,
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
        // पन्ने की एक ही सुनहरी पट्टी: "आज का मिशन ······ 1/6", उसी में "हर मिशन +5 · सब पूरे +25"
        AajMissionHead(title: s.t('aaj2_missions'), sub: _coins(st), count: count, total: total),
        // ठीक नीचे: रंग-बदलती प्रगति-पट्टी (लाल → पीला → हरा → आसमानी)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
          child: SlantHud(key: const ValueKey('home_mission_bar'), value: total == 0 ? 0 : count / total, segments: total == 0 ? 8 : total, height: 5, hue: true, line: true),
        ),
        if (fallback != null)
          Padding(
            key: const ValueKey('home_exam_fallback'),
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 4),
            child: Text(fallback, style: ts(12.5, c: G.muted.pg)),
          ),
        if (!available)
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 4),
            child: Text(s.t('exam_no_content'), style: ts(12.5, c: G.muted.pg)),
          ),
        if (allDone) _AllDone(),
        Column(
          key: const ValueKey('mission_list'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, t) in mission.indexed)
              strip(t, i, n: i + 1),
          ],
        ),
        // बाकी ख़ास काम (लेवल-अप) — पतली पट्टियाँ, बिना अलग शीर्षक
        for (final (j, t) in extra.indexed)
          strip(t, mission.length + week.length + j, wrap: true),
        const SizedBox(height: 4),
        WeekHead(count: week.where((t) => t.done).length, total: week.length),
        Column(
          key: const ValueKey('week_list'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, t) in week.indexed)
              strip(t, mission.length + i, n: i + 1),
          ],
        ),
      ],
    );
  }
}

/// "हर मिशन 🪙 +5 · सब पूरे 🪙 +25" — सुनहरी पट्टी के अंदर की छोटी पंक्ति
Widget _coins(AppState st) {
  final s = st.s;
  const word = TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12, color: G.onGold, height: 1.1);
  const num = TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 12, color: G.onGold, height: 1.1);
  return Row(
    key: const ValueKey('home_mission_coins'),
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('${s.t('ga_each')} ', style: word),
      const GoldCoin(size: 13, onFill: Plain.green),
      Text(' +${CoinRules.missionTask}', style: num),
      Text('  ·  ${s.t('ga_all_done')} ', style: word),
      const GoldCoin(size: 13, onFill: Plain.green),
      Text(' +${CoinRules.missionAll}', style: num),
    ],
  );
}

/// "इस हफ़्ते के काम ······ 2/6" + कब तक + इनाम: डार्क में मुख्य पट्टी से हल्की (गहरी पट्टी, सुनहरी किनार), लाइट में भरी सुनहरी
class WeekHead extends StatelessWidget {
  const WeekHead({super.key, required this.count, required this.total});
  final int count, total;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final left = Schedule.weekDaysLeft(st.now);
    final all = count == total;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AajMissionHead(
        key: const ValueKey('week_head'),
        title: s.t('wk_title'),
        count: count,
        total: total,
        week: true,
        sub: Text(
          all
              ? s.f('wk_all_done', {'n': CoinRules.weekAll})
              : '${left == 0 ? s.t('wk_last_day') : s.f('wk_days_left', {'n': left})}  ·  ${s.f('wk_each', {'n': CoinRules.weekTask})}  ·  ${s.f('wk_all', {'n': CoinRules.weekAll})}',
          key: const ValueKey('week_line'),
          maxLines: 1,
          style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12, color: Duo.light ? G.onGold : (all ? C.greenText : (left <= 1 ? G.readable(G.red) : G.text)), height: 1.1),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
        child: SlantHud(value: total == 0 ? 0 : count / total, segments: math.max(1, total), height: 4, hue: true, line: true, fill: Plain.on ? Plain.green : null),
      ),
    ]);
  }
}

/// "आज का मिशन ······ 1/6": बाएँ चिह्न, शीर्षक और उसके नीचे छोटी पंक्ति [sub]; दाएँ बड़ा अंक।
/// आज = भरी सुनहरी (पन्ने की एक ही), [week] = गहरी पट्टी पर सुनहरी किनार
class AajMissionHead extends StatelessWidget {
  const AajMissionHead({super.key, required this.title, required this.sub, required this.count, required this.total, this.week = false});
  final bool week;
  final String title;
  final Widget sub;
  final int count, total;
  static double get height => Plain.on ? 36 : 44;
  static double get weekHeight => Plain.on ? 36 : 38;
  @override
  Widget build(BuildContext context) {
    // लाइट: हफ़्ते का शीर्षक भी "आज का मिशन" जैसी भरी सुनहरी पट्टी (निदेशक, 27 दिसं 2026)
    final gold = !week || Duo.golden;
    // सफ़ेद: आज = भरी हरी, हफ़्ता = भरी लाल पट्टी, सफ़ेद अक्षर (निदेशक, 27 दिसं: शीर्षक नीला नहीं, दोनों अलग दिखें)
    final ink = Plain.on ? Plain.white : (gold ? G.onGold : G.gold1);
    return Semantics(
      header: true,
      label: '$title $count/$total',
      excludeSemantics: true,
      child: Container(
        key: week ? null : const ValueKey('home_mission_head'),
        height: week ? weekHeight : height,
        padding: const EdgeInsets.fromLTRB(16, 1, 18, 1),
        decoration: Plain.on
            ? BoxDecoration(color: week ? Plain.red : Plain.green, borderRadius: opRadius(4))
            : ShapeDecoration(
          shape: SlantBorder(slant: 12, side: BorderSide(color: gold ? G.goldLip : G.gold2.withValues(alpha: .55), width: 1.2)),
          color: gold ? null : aajCalmStrip,
          gradient: !gold ? null : const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad),
          shadows: !gold || GfxScope.lite(context) ? null : const [OpGlow(color: G.goldLip, offset: Offset(0, 2))],
        ),
        child: Row(
          children: [
            Icon(week ? Icons.date_range_rounded : Icons.flag_rounded, size: week ? 18 : 22, color: ink),
            const SizedBox(width: 8),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      key: week ? null : const ValueKey('home_mission_title'),
                      maxLines: 1,
                      style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: week ? (Plain.on ? 14.5 : 15.5) : (Plain.on ? 16.5 : 20), color: ink, height: 1.12),
                    ),
                    sub,
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$count/$total',
              key: week ? const ValueKey('week_count') : const ValueKey('home_mission_count'),
              style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: week ? (Plain.on ? 16 : 18) : (Plain.on ? 19 : 24), color: ink, height: 1),
            ),
          ],
        ),
      ),
    );
  }
}

/// शांत रूप की पट्टी का एक ही गहरा रंग
const aajCalmStrip = Duo(0xFF171E3A, 0xFFF1E9D6, 0xFFF3F6FA);

/// "आज" की पट्टियों के दो रूप (निदेशक चुनेंगे, 27 दिसं 2026): false = हर पट्टी अपने रंग में (पहले से शांत),
/// true = सब एक गहरे रंग में, रंग केवल बाएँ किनारे और क्रमांक-खाने पर
bool aajCalm = true;

/// पट्टियों के बीच की रेखा: true = मिशन की प्रगति से भरती है, false = सादी सुनहरी (निदेशक चुनेंगे)
bool aajLineFills = true;

// =====================================================================================
// मिशन-पट्टी (निदेशक: "साइड पैनल की क्षैतिज पट्टियाँ पसंद हैं — सिंगल कलर में है और स्पष्ट है"): एक ठोस रंग,
// बग़ल से तिरछे कटे किनारे (SlantBorder), न ग्रेडिएंट, न आगे गहरा होना, न पूरी पट्टी का झुकाव।

/// मिशन-पट्टी का ठोस रंग (रंग = अर्थ: नोट्स हरा, वन-लाइनर नारंगी, करंट अफ़ेयर्स आसमानी, MCQ नीला, खेल गुलाबी-बैंगनी,
/// पूरा पेपर बैंगनी, सेल्फ़ स्टडी फ़िरोज़ी, मॉक गहरा गुलाबी-लाल)। सब इतने गहरे कि सफ़ेद अक्षर ≥ 4.5:1 (WCAG AA) — टेस्ट में नापा।
Color aajStripColor(String id) => switch (id) {
  'news' => const Duo(0xFF15703D, 0xFF15703D, 0xFF1457B8),
  'fix' || 'w_wfix' => const Duo(0xFFB3261E, 0xFFB3261E, 0xFFC02020),
  'ol' => const Duo(0xFF9A4A08, 0xFF9A4A08, 0xFF1457B8),
  'ca' => const Duo(0xFF0B5F8C, 0xFF0B5F8C, 0xFF1457B8),
  'quiz' => const Duo(0xFF1F47B8, 0xFF1F47B8, 0xFF1457B8),
  'w_pyq' => const Duo(0xFF5A2DB0, 0xFF5A2DB0, 0xFF1457B8),
  'w_loot' => const Duo(0xFF85570A, 0xFF85570A, 0xFF1457B8),
  'w_wtest' => const Duo(0xFF1F47B8, 0xFF1F47B8, 0xFF1457B8),
  'w_rec' => const Duo(0xFF8E1F78, 0xFF8E1F78, 0xFF1457B8),
  'paper' => const Duo(0xFF5A2DB0, 0xFF5A2DB0, 0xFF1457B8),
  'room' => const Duo(0xFF0D6B64, 0xFF0D6B64, 0xFF1457B8),
  'ess' => const Duo(0xFF0F6B50, 0xFF0F6B50, 0xFF1457B8),
  'pet' => const Duo(0xFFA0420F, 0xFFA0420F, 0xFF1457B8),
  'w_mock' => const Duo(0xFFA51E45, 0xFFA51E45, 0xFF1457B8),
  'weak' => const Duo(0xFF85570A, 0xFF85570A, 0xFF1457B8),
  'levelup' => const Duo(0xFF6A1FC2, 0xFF6A1FC2, 0xFF1457B8),
  _ => const Duo(0xFF2A3360, 0xFFCDBF95, 0xFFD5DCE6),
};

/// पूरी हुई पट्टी का रंग: उसी रंग का गहरा ठोस रूप (सफ़ेद अक्षर फिर भी साफ़) + हरा ✓
Color aajStripDoneColor(Color c) => Color.lerp(c, const Duo(0xFF0B0F1E, 0xFF0B0F1E, 0xFFFFFFFF), Duo.light ? .22 : .45)!;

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
  return TextStyle(fontFamily: f, fontWeight: f == 'Mukta' ? FontWeight.w800 : FontWeight.w700, fontSize: f == 'Mukta' ? 16 : 15, color: aajStripText, height: 1.1);
}

/// एक मिशन = ठोस रंग की सपाट पट्टी (बग़ल से तिरछी कटी): क्रमांक-खाना · बड़ा शीर्षक (एक पंक्ति) · [गिनती] ·
/// बड़ा "चलो ▶" / ✓ / 🔒 · नीचे पतली प्रगति-रेखा। निर्देश/विवरण अगले पन्ने पर (स्थायी नियम 4) — पट्टी पर केवल शीर्षक।
class AajMissionStrip extends StatelessWidget {
  const AajMissionStrip({super.key, this.n, required this.task, required this.color, required this.fontIndex, this.glow, this.slot = 0, this.slots = 1, this.wrap = false, this.next = false});

  /// अगला करने वाला मिशन: "चलो" भरा सुनहरा
  final bool next;
  final int? n;

  /// F1 (निदेशक, फ़ोन-जाँच 3): आख़िर की सुझाव-पट्टियाँ (कमज़ोर टॉपिक, लेवल-अप…) — लंबा नाम एक पंक्ति में सिकुड़कर बहुत छोटा
  /// हो जाता था; अब 2 पंक्ति तक (पढ़ने लायक़ आकार), पट्टी ज़रूरत भर ऊँची (कम से कम [height])
  final bool wrap;
  final TodayTask task;
  final Color color;
  final int fontIndex;

  /// साझा चमक (null = स्थिर)
  final Animation<double>? glow;
  final int slot, slots;

  /// निदेशक (27 दिसं): पट्टी और पतली; नीचे की ख़ाली जगह भी छूने लायक़ (कुल 40)
  static double get height => Plain.on ? 32 : 35;
  static double get gap => Plain.on ? 3 : 5;
  static const shape = SlantBorder(slant: 10);

  double get progress => task.done ? 1 : task.fraction;

  /// "1/2", "25/50" (एक से ज़्यादा लक्ष्य हो और अधूरा हो तब)
  static String? countOf(TodayTask t) => t.done ? null : t.count;

  @override
  Widget build(BuildContext context) {
    final t = task;
    final s = AppScope.of(context).s;
    final own = t.done ? aajStripDoneColor(color) : color;
    final calm = aajCalm || Plain.on;
    final bg = Plain.on ? Plain.white : (calm ? aajCalmStrip : own);
    final ink = calm ? C.hi : aajStripText;
    final sub = calm ? G.text : aajStripSub(bg);
    final numInk = Plain.on ? (t.done ? Plain.greenInk : Plain.navy) : aajStripText;
    final count = countOf(t);
    // तंग फ़ोन: गिनती "25/50" में लक्ष्य लिखा ही है, इसलिए नाम में वही "50" दोबारा नहीं; नाम बाकी पट्टियों जितना बड़ा रहे
    final narrow = MediaQuery.sizeOf(context).width < 340;
    final title = narrow && count != null ? t.title.replaceFirst('${count.split('/').last} ', '') : t.title;
    final content = Row(
      children: [
        // क्रमांक-खाना (गहरा तिरछा खाना, सफ़ेद अंक) — साइड पैनल की पट्टी के आइकन-खाने जैसा
        Container(
          width: 25,
          height: 25,
          alignment: Alignment.center,
          decoration: ShapeDecoration(shape: const ChamferShape(cut: 6), color: Plain.on ? (t.done ? Plain.greenTint : Plain.tint) : (calm ? own : Colors.black.withValues(alpha: .30))),
          child: n == null
              ? Icon(t.icon, size: 18, color: numInk)
              : Text(
                  '$n',
                  key: ValueKey('home_mnum_$n'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: Plain.on ? 14 : 16.5, color: numInk, height: 1),
                ),
        ),
        const SizedBox(width: 9),
        // एक पंक्ति में पूरा नाम: तंग फ़ोन (320) / बड़े अक्षरों पर थोड़ा छोटा होता है, "…" से कटता नहीं
        Expanded(
          child: wrap
              ? Padding(
                  padding: EdgeInsets.symmetric(vertical: Plain.on ? 2 : 5),
                  child: FitTwoLines(title, key: ValueKey('mtitle_${t.id}'), style: aajStripTitleStyle(fontIndex).copyWith(color: ink, fontSize: 14, height: 1.15)),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(title, key: ValueKey('mtitle_${t.id}'), maxLines: 1, softWrap: false, style: aajStripTitleStyle(fontIndex).copyWith(color: ink)),
                ),
        ),
        if (count != null) ...[
          const SizedBox(width: 4),
          Text(
            count,
            key: ValueKey('mcount_${t.id}'),
            textScaler: narrow ? TextScaler.noScaling : null,
            style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: narrow ? 11.5 : 13, color: sub, height: 1),
          ),
        ],
        const SizedBox(width: 6),
        ValueListenableBuilder<Object?>(
          valueListenable: launching,
          builder: (context, busy, _) => busy == 'mission_${t.id}'
              ? const SizedBox(
                  width: 54,
                  child: Center(
                    child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.4, color: aajGoBg)),
                  ),
                )
              : _AajGo(label: s.t('ga_go'), done: t.done, filled: next, locked: t.locked ? t.lockLabel : null),
        ),
      ],
    );
    final strip = Container(
      height: wrap ? null : height,
      constraints: wrap ? BoxConstraints(minHeight: height) : null,
      // लाइट: काम के अपने रंग की हल्की ढाल (प्रगति पन्ने की पट्टियों जैसी)
      decoration: Duo.golden && calm
          ? ShapeDecoration(shape: shape, gradient: OpLinear(colors: [G.deep(color, .52), G.deep(color, .16)]))
          : ShapeDecoration(shape: shape, color: bg),
      child: Stack(
        fit: StackFit.passthrough, // वरना पाठ 44 की पट्टी में ऊपर चिपकता है
        children: [
          if (wrap)
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: Center(heightFactor: 1, child: Padding(padding: const EdgeInsets.fromLTRB(12, 0, 14, 2), child: content)),
            )
          else
            Padding(padding: const EdgeInsets.fromLTRB(12, 0, 14, 2), child: content),
          if (calm && !Plain.on) Positioned(left: 0, top: 0, bottom: 0, width: 14, child: CustomPaint(painter: _AajEdge(own))),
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
      child: OpGesture(behavior: HitTestBehavior.opaque, onTap: tappable ? t.onTap : null, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        strip,
        SizedBox(key: ValueKey('mline_${t.id}'), height: gap, child: CustomPaint(painter: _GoldLine(aajLineFills ? progress.clamp(0.0, 1.0) : null, Duo.golden ? const [lightLineRest, lightLineDone] : const [G.gold2, G.goldA]))),
      ])),
    );
  }
}

/// दो पट्टियों के बीच की सुनहरी रेखा (निदेशक, 27 दिसं 2026: "आइज़ को डिवाइड पसंद है"): ऊपर वाले मिशन की प्रगति जितनी चमकीली,
/// बाकी मंद सुनहरी; [fill] null = सादी सुनहरी रेखा
class _GoldLine extends CustomPainter {
  const _GoldLine(this.fill, this.colors);
  final double? fill;
  final List<Color> colors;
  static double get thick => Duo.golden ? 3 : 2;
  @override
  void paint(Canvas canvas, Size s) {
    if (Plain.on) {
      // सादा रूप: पतली स्लेटी रेखा, जितना काम हुआ उतनी नीली
      final y = s.height / 2;
      canvas.drawRect(Rect.fromLTWH(0, y - .5, s.width, 1), Paint()..color = Plain.line);
      if ((fill ?? 0) > 0) canvas.drawRect(Rect.fromLTWH(0, y - 1, s.width * fill!, 2), Paint()..color = fill! >= 1 ? Plain.green : Plain.blue);
      return;
    }
    final top = (s.height - thick) / 2, w = s.width - AajMissionStrip.shape.slant;
    // दोनों सिरे पट्टी जैसे तिरछे
    Path bar(double a, double b) => Path()..addPolygon([Offset(a + 1, top), Offset(b + 1, top), Offset(b, top + thick), Offset(a, top + thick)], true);
    canvas.drawPath(bar(0, w), Paint()..color = colors.first.withValues(alpha: Duo.golden ? 1 : (fill == null ? .75 : .32)));
    if ((fill ?? 0) > 0) canvas.drawPath(bar(0, w * fill!), Paint()..color = colors.last);
  }

  @override
  bool shouldRepaint(_GoldLine o) => o.fill != fill || o.colors != colors;
}

/// शांत रूप में पट्टी का तिरछा रंगीन बायाँ किनारा (पट्टी के अपने कटाव के साथ)
class _AajEdge extends CustomPainter {
  const _AajEdge(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size s) {
    final k = AajMissionStrip.shape.slant;
    canvas.drawPath(Path()..addPolygon([Offset(k, 0), Offset(k + 4, 0), Offset(4, s.height), Offset(0, s.height)], true), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_AajEdge o) => o.color != color;
}

/// "चलो ▶" (अगला मिशन = भरा सुनहरा, लगभग काले अक्षर) / पूरा = हरा ✓ / बंद = 🔒 + दिन (धुँधला)
class _AajGo extends StatelessWidget {
  const _AajGo({required this.label, required this.done, required this.filled, this.locked});
  final bool filled;
  final String label;
  final bool done;
  final String? locked;
  @override
  Widget build(BuildContext context) {
    final lockedNow = locked != null && !done;
    return Container(
      key: const ValueKey('aaj_mission_go'),
      height: 25,
      constraints: const BoxConstraints(minWidth: 54),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        shape: SlantBorder(slant: 6, side: done || lockedNow || filled ? BorderSide.none : const BorderSide(color: aajGoBg, width: 1.2)),
        color: done ? aajDoneBg : (lockedNow || !filled ? (Plain.on ? (lockedNow ? Plain.grey : Plain.white) : (Duo.golden ? Colors.white.withValues(alpha: .55) : Colors.black.withValues(alpha: aajCalm && Duo.light ? .06 : .32))) : (Plain.on ? Plain.blue : aajGoBg)),
      ),
      child: done
          ? const Icon(Icons.check_rounded, size: 19, color: aajDoneInk)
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
              style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: filled ? aajGoText : (aajCalm ? G.gold1 : const Duo(0xFFFFE6A3, 0xFFFFE6A3, 0xFF1457B8)), height: 1.1),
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
        gradient: OpLinear(colors: [G.deep(G.green, .35), const Duo(0xFF0D1122, 0xFFFFFDF6, 0xFFFFFFFF)]),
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
        gradient: const OpRadial(colors: [Duo(0xFF3A2B0B, 0xFFF9F2E1, 0xFFF3F6FA), Duo(0xFF17120A, 0xFFF4EFE6, 0xFFF3F6FA)]),
        shadows: lite ? null : [OpGlow(color: C.gold.withValues(alpha: .28), blurRadius: 10, spreadRadius: -3)],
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
    final r = opRadius(widget.radius);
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
            boxShadow: _down && !still ? [OpGlow(color: C.gold.withValues(alpha: .30), blurRadius: 14, spreadRadius: -4)] : null,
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
            decoration: BoxDecoration(color: const Duo(0x40B8860B, 0x40B8860B, 0x401457B8), borderRadius: opRadius(6)),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: value.clamp(0.0, 1.0),
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: opRadius(6),
                    gradient: OpLinear(colors: ProgressHue.gradient(done ? 1 : value)),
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
