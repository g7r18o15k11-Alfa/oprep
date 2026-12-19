import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:oprep_avatar/oprep_avatar.dart' show kLevelTable, LevelSystem;

import '../cloud/sync_logic.dart' show boardWeekly, weekKeyIST;
import '../content/models.dart';
import '../core/app_state.dart';
import 'package:oprep_physical/oprep_physical.dart' show PetEngine;

import '../core/l10n.dart';
import '../core/storage.dart';
import '../core/study_time.dart';
import '../integrations.dart';
import '../core/theme.dart';
import '../widgets/common.dart' show AppScope, page, fmtHM, GfxScope;
import '../widgets/gfx/game.dart' show GameStrip, StripGo, G, GameBtn, GameBtnKind;
import '../widgets/today/today_tasks.dart' show TodayTask, buildTodayTasks;
import '../widgets/fx/fx.dart';
import '../widgets/fx/reveal.dart';
import '../widgets/progress/achievements.dart';
import '../widgets/progress/badges.dart';
import '../widgets/progress/compact.dart';
import '../widgets/progress/fill_bar.dart';
import '../widgets/progress/hero.dart';
import '../widgets/progress/sections.dart';
import '../widgets/progress/stats.dart';
import '../widgets/progress/study_chart.dart';
import 'coins_hub.dart';
import 'launchers.dart';
import 'papers.dart';
import 'qfilter_sheet.dart';
import 'shell.dart';
import 'subject.dart';
import 'test_runner.dart' show startTest;
import 'topic.dart';

/// मेरी प्रगति / My Progress (शब्द-सूची REPORT §9): "पढ़ाई भी गेम जितनी मज़ेदार"।
/// ऊपर लेवल/XP हीरो; फिर आज/हफ़्ता, पढ़ाई-ग्राफ़, विषय-वार तैयारी, मॉक रुझान, PET, बिल्ले, कमज़ोर टॉपिक।
/// हर आँकड़ा असली (इसी फ़ोन का डेटा) — कोई नक़ली संख्या नहीं; डेटा न हो तो प्रोत्साहन वाली ख़ाली अवस्था।
/// हलचल: टैब खुलते ही पट्टियाँ 0 से भरती हैं (एक बार), सूचनाएँ ज़्यादा-से-ज़्यादा 2 प्रति visit।
class ProgressTab extends StatefulWidget {
  const ProgressTab({super.key});

  /// पहली सूचना कब (टैब खुलने के बाद) — दूसरी इसके [factGap] बाद
  static Duration factDelay = const Duration(milliseconds: 1400);
  static Duration factGap = const Duration(milliseconds: 3800);
  static Duration factShow = const Duration(milliseconds: 3200);

  /// "हल्के इफ़ेक्ट" — छात्र का चुनाव (null = फ़ोन देखकर अपने-आप)
  static const fxKey = 'oprep_fx_v1';

  /// दौर 7 (निदेशक): सुझाव अब popup नहीं — पन्ने के ऊपर एक छोटी तिरछी पट्टी · false = पट्टी नहीं (टेस्ट)
  static bool tipsEnabled = true;

  /// test: आख़िरी बार किस खाने को छूकर कौन-सा रास्ता खुला (tile_today → 'study' …)
  @visibleForTesting
  static String? lastRoute;

  @override
  State<ProgressTab> createState() => ProgressTabState();
}

class ProgressTabState extends State<ProgressTab> with TickerProviderStateMixin {
  late final FxClock _clock = FxClock(this);
  final RevealController _reveal = RevealController();
  bool _visible = false;
  bool _reduce = false;
  bool _loadedPrefs = false;
  int _chartMode = 0; // 0 = 7 दिन, 1 = हफ़्ते
  bool _showAllSubjects = false;
  final GlobalKey _chartKey = GlobalKey();
  BadgeBook? _book;

  // सूचनाएँ
  final List<Fact> _queue = [];
  Fact? _toast;
  int _toastSeq = 0;
  int _toastsThisVisit = 0;
  final List<Timer> _timers = [];
  int _levelUpPlay = 0;

  /// "हल्के इफ़ेक्ट" — एक ही स्रोत: ऐप-भर का GfxScope (सेटिंग का switch या low-RAM फ़ोन पर अपने-आप)
  bool get lite => _appLite;
  bool _appLite = false;

  /// test: इस visit में कितनी सूचनाएँ दिखीं (≤2)
  @visibleForTesting
  int get toastsShown => _toastsThisVisit;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final st = AppScope.read(context);
    if (!_loadedPrefs) {
      _loadedPrefs = true;
      _book = BadgeBook(st.store)..load();
    }
    _reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _appLite = context.dependOnInheritedWidgetOfExactType<GfxScope>()?.liteMode ?? false;
    _reveal.reduce = _reduce;
    _reveal.lite = lite;
    _clock.fps = lite ? 15 : 30;
    // IndexedStack का छिपा टैब (Visibility) या TickerMode(false) — दोनों में "छिपा"
    final vis = Visibility.of(context) && TickerMode.valuesOf(context).enabled;
    if (vis != _visible) {
      _visible = vis;
      vis ? _enter() : _leave();
    } else if (vis) {
      _syncClock();
    }
  }

  void _syncClock() {
    if (_visible && !_reduce && !lite) {
      _clock.start();
    } else {
      _clock.stop();
    }
  }

  /// नई visit: सब पट्टियाँ फिर से, सूचनाएँ (≤2)
  void _enter() {
    _reveal.begin();
    _syncClock();
    _toastsThisVisit = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _visible) _prepareFacts();
    });
  }

  // ------------------------------------------------------------ सुझाव-पट्टी (दौर 7, निदेशक: popup हटा)
  /// छात्र को कुछ बताना/मदद करनी हो (सोमवार का PET टेस्ट, छूटा मॉक, ग़लतियाँ) — पन्ने के ऊपर एक ही पट्टी,
  /// popup नहीं, कुछ रोकती नहीं। छूते ही वही काम खुलता है।
  TodayTask? _tip(BuildContext context, AppState st) {
    if (!ProgressTab.tipsEnabled) return null;
    final exam = st.exam;
    final tasks = buildTodayTasks(context, st, exam, st.mission(exam), st.examAvailable(exam));
    return tasks.where((t) => const {'pet', 'missed', 'fix'}.contains(t.id) && !t.done && t.enabled).firstOrNull;
  }

  Widget _tipStrip(AppState st, TodayTask tip) => Padding(
        key: const ValueKey('pg_tip'),
        padding: const EdgeInsets.only(top: 6, right: 6),
        child: GameStrip(
          color: tip.color,
          height: 48,
          lead: Icon(tip.icon, color: tip.color, size: 22),
          title: tip.title,
          sub: tip.sub,
          trailing: const StripGo(color: G.gold2),
          onTap: tip.onTap,
        ),
      );

  void _leave() {
    _reveal.pause();
    _clock.stop();
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    _queue.clear();
    if (_toast != null) setState(() => _toast = null);
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _clock.dispose();
    _reveal.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ सूचनाएँ
  void _prepareFacts() {
    final st = AppScope.read(context);
    final input = AchInput.fromApp(st);
    final book = _book!;
    final badges = evaluateBadges(input, dates: book.dates);
    final datesBefore = book.dates.length;
    final fresh = book.sync(badges, st.today, anyData: input.anyData);
    if (book.dates.length != datesBefore) setState(() {}); // नई तारीख़ें गैलरी में
    // नया लेवल (पिछली visit के बाद)
    final lvl = st.coins.levelIndex;
    final seenLvl = book.seenLevel;
    final levelUp = seenLvl != null && lvl > seenLvl;
    if (seenLvl != lvl) book.setSeenLevel(lvl);
    final prog = LevelSystem.progress(st.coins.rankEarned);
    final m = st.repo.manifestIfLoaded(st.exam);
    final subs = m == null ? <(String, int, int)>[] : [for (final c in subjectCoverage(st, m)) (c.subject.name(st.lang), c.covered, c.total)];
    final facts = <Fact>[
      if (levelUp) Fact('levelup', 'pg_f_levelup', {'l': st.coins.levelNameIn(st.lang)}, strong: true),
      ...computeFacts(FactInput(
        secondsByDay: st.tracker.secondsByDay,
        now: st.now,
        subjects: subs,
        streak: st.streak,
        coinsToNext: prog.isMax ? null : prog.coinsToNext,
        nextLevelName: prog.nextInfo?.name(st.lang),
        // v0.3.8: बिल्ले नहीं दिखते — उनकी सूचनाएँ भी नहीं
        nearBadge: null,
        newBadges: const [],
      )),
    ];
    // दौर 9 (समीक्षा 11): स्ट्रीक की पट्टी सिर पर नहीं — वह प्रोफ़ाइल-कार्ड के "दिन स्ट्रीक" खाने में पहले से है
    facts.removeWhere((f) => f.kind == 'streak');
    // नए बिल्ले एक साथ एक सूचना में (बहुत हों तो)
    final nbFacts = facts.where((f) => f.kind == 'newbadge').toList();
    if (nbFacts.length > 1) {
      facts.removeWhere((f) => f.kind == 'newbadge');
      facts.insert(levelUp ? 1 : 0, Fact('newbadge', 'pg_f_newbadges', {'n': nbFacts.length}, strong: true));
    }
    if (fresh.isNotEmpty) book.markCelebrated(fresh);
    if (levelUp) setState(() => _levelUpPlay++);
    _queue
      ..clear()
      ..addAll(facts.take(2));
    var at = ProgressTab.factDelay;
    for (var i = 0; i < _queue.length; i++) {
      final f = _queue[i];
      _timers.add(Timer(at, () => _showToast(f)));
      at += ProgressTab.factGap;
    }
  }

  void _showToast(Fact f) {
    if (!mounted || !_visible || _toastsThisVisit >= 2) return;
    _toastsThisVisit++;
    final seq = ++_toastSeq;
    setState(() => _toast = f);
    if (f.strong) fxHaptic(strong: true);
    _timers.add(Timer(ProgressTab.factShow, () {
      if (mounted && _toastSeq == seq) setState(() => _toast = null);
    }));
  }

  String _factText(AppState st, Fact f) {
    final args = {...f.args};
    if (f.kind == 'record') args['t'] = fmtHM(st, f.args['t'] as int);
    return st.s.f(f.key, args);
  }

  // ------------------------------------------------------------ build
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final fx = FxScope(
      liteMode: lite,
      reduceMotion: _reduce,
      clock: _clock,
      child: RevealScope(
        controller: _reveal,
        child: Aurora(
          colors: Hues.progress,
          child: Stack(children: [
            NotificationListener<ScrollNotification>(
              onNotification: (n) {
                _reveal.scheduleCheck();
                return false;
              },
              child: KeyedSubtree(
                key: _reveal.viewportKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
                  children: _sections(context, st),
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              // दौर 9: सिर (☰ मेनू, शीर्षक, घंटी, भाषा — 48 dp + 10 ऊपर) के नीचे, उसे कभी न ढके
              top: 64,
              child: _ToastSlot(
                fact: _toast,
                text: _toast == null ? '' : _factText(st, _toast!),
                reduce: _reduce,
                onTap: () => setState(() => _toast = null),
              ),
            ),
          ]),
        ),
      ),
    );
    // डेटा बदला (जैसे सिक्के) — दिखने वाले हिस्सों की फिर जाँच
    _reveal.scheduleCheck();
    return Semantics(label: s.t('tab_progress'), container: true, child: fx);
  }

  List<Widget> _sections(BuildContext context, AppState st) {
    final s = st.s;
    final input = AchInput.fromApp(st);
    final badges = evaluateBadges(input, dates: _book?.dates ?? const {});
    final earnedN = badges.where((b) => b.earned).length;
    final prog = LevelSystem.progress(st.coins.rankEarned);
    final lv = kLevelTable[st.coins.levelIndex];
    final board = st.cloud.cachedBoard(boardWeekly(st.exam, weekKeyIST(st.now)));
    final hero = HeroData(
      name: st.profile.name.isEmpty ? s.t('tab_progress') : st.profile.name,
      levelName: lv.name(st.lang),
      levelColor: lv.color,
      levelColorDark: lv.colorDark,
      fraction: prog.fraction,
      coinsToNext: prog.isMax ? null : prog.coinsToNext,
      nextLevelName: prog.nextInfo?.name(st.lang),
      earned: st.coins.rankEarned,
      wallet: st.coins.balance,
      streak: st.streak,
      badgesEarned: earnedN,
      badgesTotal: badges.length,
      rank: board?.myRank,
      next: null,
      levelUpPlay: _levelUpPlay,
    );
    final m = st.repo.manifestIfLoaded(st.exam);
    final tip = _tip(context, st);
    return [
      _header(context, st),
      if (tip != null) _tipStrip(st, tip),
      const SizedBox(height: 8),
      HeroCard(
        d: hero,
        s: s,
        avatar: Integrations.avatar(level: st.coins.levelIndex, size: 52, equipped: st.coins.equippedSet, animate: !_reduce && !lite),
        onCoins: () => _go('coins', () => Navigator.push(context, page(const CoinsHubScreen()))),
        onRank: () => _go('rank', () => HomeShell.goTab(context, 5)), // लीडरबोर्ड टैब
        onStreak: () => _go('room', () => HomeShell.goTab(context, 2)), // स्ट्रीक = रोज़ की पढ़ाई (स्टडी रूम)
      ),
      _GridHead(s.t('pg_h_today')),
      _todayTiles(context, st),
      GoldHeading(
        s.t('study_time'),
        key: _chartKey,
        icon: Icons.bar_chart_rounded,
        offset: 1.2,
        size: 16,
        top: 14,
        trailing: SegToggle(labels: [s.t('pg_7days'), s.t('pg_weeks')], index: _chartMode, onChanged: (i) => setState(() => _chartMode = i)),
      ),
      _studyChart(st),
      GoldHeading(s.t('pg_h_subjects'), icon: Icons.auto_graph_rounded, offset: 2.4, size: 16, top: 14),
      m != null
          ? _subjects(context, st, m)
          : FutureBuilder<Manifest>(
              future: st.examAvailable(st.exam) ? st.repo.manifest(st.exam) : null,
              builder: (context, snap) => snap.data == null
                  ? GlassCard(child: EmptyHint(icon: Icons.menu_book_rounded, text: s.t('pg_empty_subjects')))
                  : _subjects(context, st, snap.data!),
            ),
      GoldHeading(s.t('mock_trend'), icon: Icons.show_chart_rounded, offset: 3.6, size: 16, top: 14),
      _mocks(context, st),
      if (st.anyPetExam) ...[
        GoldHeading(s.t('pg_h_pet'), icon: Icons.directions_run_rounded, offset: 4.2, size: 16, top: 14),
        _pet(context, st),
      ],
      GoldHeading(s.t('pg_h_weak'), icon: Icons.healing_rounded, offset: 5.4, size: 16, top: 14),
      _weak(context, st, m),
    ];
  }

  /// हर खाने का छूना एक जगह से (test के लिए [ProgressTab.lastRoute])
  void _go(String route, VoidCallback open) {
    ProgressTab.lastRoute = route;
    open();
  }

  /// "इस हफ़्ते" → इसी पन्ने का हफ़्ते-वार ग्राफ़ (अलग साप्ताहिक पन्ना ऐप में नहीं)
  void _openWeekly() {
    setState(() => _chartMode = 1);
    final c = _chartKey.currentContext;
    if (c != null) Scrollable.ensureVisible(c, duration: _reduce ? Duration.zero : const Duration(milliseconds: 350), curve: Curves.easeOut);
  }

  /// हेडर: ☰ + "मेरी प्रगति" (हर टैब जैसा; सेटिंग और "हल्के इफ़ेक्ट" साइड मेनू/सेटिंग में)
  Widget _header(BuildContext context, AppState st) => TabHeader(title: st.s.t('tab_progress'), voiceId: 'progress');

  /// निदेशक (19 दिसं, v0.5.0): आज / इस हफ़्ते — ऊँची सूची की जगह 3 कॉलम के पतले तिरछे चिप (56 dp)।
  /// हर चिप छूने पर उसका पन्ना: पढ़ाई टैब · हफ़्ते का ग्राफ़ · आज का क्विज़ · सिक्का-हब · ग़लती-डायरी · पेपर।
  Widget _todayTiles(BuildContext context, AppState st) {
    final s = st.s;
    final t = st.tracker;
    final exam = st.exam;
    final df = st.progress.dfByDay[st.today];
    final qn = df == null ? 0 : df[0] + df[2] + df[4];
    final qc = df == null ? 0 : df[1] + df[3] + df[5];
    final open = st.progress.openMistakes(exam).length;
    final tests = st.progress.tests.where((x) => x.exam == exam).length;
    return KeyedSubtree(
      key: const ValueKey('pg_today_list'),
      child: ChipGrid(children: [
        StatChip(
          key: const ValueKey('tile_today'),
          icon: Icons.timer_rounded,
          color: PX.violet,
          value: fmtHM(st, t.todaySeconds),
          label: s.t('pgx_today'),
          progress: t.todaySeconds / StudyTracker.dailyTargetSec,
          onTap: () => _go('study', () => HomeShell.goTab(context, 1)),
        ),
        StatChip(
          key: const ValueKey('tile_week'),
          icon: Icons.date_range_rounded,
          color: PX.blue,
          value: fmtHM(st, t.weekSeconds),
          label: s.t('pgx_week'),
          progress: t.weekSeconds / (StudyTracker.dailyTargetSec * 7),
          onTap: () => _go('weekly', _openWeekly),
        ),
        StatChip(
          key: const ValueKey('tile_q'),
          icon: Icons.task_alt_rounded,
          color: PX.teal,
          value: qn == 0 ? '0' : '$qn · ${(qc * 100 / qn).round()}%',
          label: s.t('pgx_q'),
          progress: qn == 0 ? null : qc / qn,
          onTap: () => _go(
              'quiz',
              () => st.examAvailable(exam)
                  ? startTest(context, () => Launch.dailyQuiz(st, exam), tag: 'mission_quiz')
                  : HomeShell.goTab(context, 1)),
        ),
        StatChip(
          key: const ValueKey('tile_coins'),
          icon: Icons.monetization_on_rounded,
          color: PX.gold,
          valueColor: PX.gold,
          value: '${st.coins.earnedOn(st.today)}',
          label: s.t('pgx_coins'),
          onTap: () => _go('coins', () => Navigator.push(context, page(const CoinsHubScreen()))),
        ),
        StatChip(
          key: const ValueKey('tile_mistakes'),
          icon: Icons.replay_rounded,
          color: G.danger2,
          valueColor: open > 0 ? G.danger1 : Colors.white,
          value: '$open',
          label: s.t('pgx_mistakes'),
          onTap: () => _go('mistakes', () => startMistakes(context, exam)),
        ),
        StatChip(
          key: const ValueKey('tile_tests'),
          icon: Icons.assignment_turned_in_rounded,
          color: PX.pink,
          value: '$tests',
          label: s.t('pgx_tests'),
          onTap: () => _go('papers', () => Navigator.push(context, page(PapersScreen(exam: exam)))),
        ),
      ]),
    );
  }

  Widget _studyChart(AppState st) {
    final s = st.s;
    final t = st.tracker;
    final now = st.now;
    final weeks = _chartMode == 1;
    final List<int> secs;
    final List<String> labels;
    if (weeks) {
      final b = weekBuckets(t.secondsByDay, now, 6);
      secs = [for (final x in b) x.$2];
      labels = [for (final (i, x) in b.indexed) i == b.length - 1 ? s.t('pg_wk_now') : '${x.$1.day}/${x.$1.month}'];
    } else {
      secs = dayBuckets(t.secondsByDay, now, 7);
      labels = [for (var i = 6; i >= 0; i--) i == 0 ? s.t('today') : s.t('wd_s_${now.subtract(Duration(days: i)).weekday}')];
    }
    final total = secs.fold(0, (a, b) => a + b);
    final goal = weeks ? StudyTracker.dailyTargetSec * 7 : StudyTracker.dailyTargetSec;
    final allEmpty = t.secondsByDay.values.every((v) => v == 0);
    if (allEmpty) {
      return GlassCard(
        accent: PX.violet,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: 120,
            child: Stack(children: [
              Positioned.fill(child: CustomPaint(painter: GhostBarsPainter(labels, labels.length - 1))),
              Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: const Color(0xE60B0E14), borderRadius: BorderRadius.circular(12), border: Border.all(color: PX.violet.withValues(alpha: .5))),
                  child: Text(s.t('pg_empty_chart'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.35)),
                ),
              ),
            ]),
          ),
        ]),
      );
    }
    final days = weeks ? secs.length : 7;
    final metGoal = weeks ? secs.where((x) => x >= goal).length : secs.where((x) => x >= goal).length;
    return GlassCard(
      accent: PX.violet,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        StudyBarsChart(
          id: weeks ? 'chart_w' : 'chart_d',
          seconds: secs,
          labels: labels,
          goalSec: goal,
          goalLabel: s.f('pg_goal_line', {'t': s.f('pg_hours', {'h': goal ~/ 3600})}),
          fmt: (x) => fmtHM(st, x),
          highlight: secs.length - 1,
          height: 150,
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: MiniStat(value: fmtHM(st, total), label: s.t(weeks ? 'pg_total_6w' : 'pg_total_7d'))),
          Expanded(child: MiniStat(value: fmtHM(st, total ~/ days), label: s.t(weeks ? 'pg_avg_week' : 'pg_avg_day_l'))),
          Expanded(child: MiniStat(value: '$metGoal', label: s.t(weeks ? 'pg_goal_weeks' : 'pg_goal_days'), color: metGoal > 0 ? PX.easy : C.text)),
        ]),
        // v0.3.6: स्टडी रूम वाले आँकड़े (महीना, अब तक) यहीं
        const SizedBox(height: 8),
        Text(s.f('pg_month_all', {'a': fmtHM(st, t.monthSeconds), 'b': fmtHM(st, t.allSeconds)}),
            key: const ValueKey('pg_month_all'), style: const TextStyle(fontSize: 13, color: C.muted, fontWeight: FontWeight.w700)),
        if (t.selfAll > 0) ...[
          const SizedBox(height: 4),
          Text(s.f('self_total', {'m': t.selfAll}), style: tiny),
        ],
        const SizedBox(height: 4),
        Text(s.t('pg_chart_tap'), style: const TextStyle(fontSize: 11.5, color: C.faint)),
      ]),
    );
  }

  /// विषय-वार प्रगति: 2 कॉलम के सघन खाने (52 dp), रंग ProgressHue; छूते ही वह विषय। पहले 6, बाकी "और"।
  Widget _subjects(BuildContext context, AppState st, Manifest m) {
    final s = st.s;
    final cov = subjectCoverage(st, m);
    final active = cov.where((c) => c.active).toList()
      ..sort((a, b) => b.fraction.compareTo(a.fraction) != 0 ? b.fraction.compareTo(a.fraction) : b.attempted.compareTo(a.attempted));
    final ordered = [...active, ...cov.where((c) => !c.active)];
    const top = 6;
    final shown = _showAllSubjects ? ordered : ordered.take(top).toList();
    final rest = ordered.length - top;
    return Column(key: const ValueKey('pg_subjects'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (active.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(s.t('pg_empty_subjects'), style: const TextStyle(fontSize: 13, color: C.muted, fontWeight: FontWeight.w600, height: 1.3)),
        ),
      ChipGrid(cols: 2, children: [
        for (final (i, c) in shown.indexed)
          SubjectTile(
            key: ValueKey('pg_sub_${c.subject.id}'),
            cov: c,
            name: c.subject.name(st.lang),
            pctLabel: '${(c.fraction * 100).round()}%',
            delay: Duration(milliseconds: 60 * (i % 6)),
            onTap: () => _go('subject', () => Navigator.push(context, page(SubjectScreen(exam: m.exam, subject: c.subject)))),
          ),
      ]),
      if (rest > 0)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('pg_sub_more'),
            style: TextButton.styleFrom(minimumSize: const Size(0, 40), padding: const EdgeInsets.symmetric(horizontal: 6)),
            onPressed: () => setState(() => _showAllSubjects = !_showAllSubjects),
            icon: Icon(_showAllSubjects ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: PX.blue, size: 20),
            label: Text(_showAllSubjects ? s.t('pg_less') : s.f('pgx_more', {'n': rest}),
                style: const TextStyle(color: PX.blue, fontWeight: FontWeight.w800, fontSize: 13.5)),
          ),
        ),
    ]);
  }

  Widget _mocks(BuildContext context, AppState st) {
    final s = st.s;
    final exam = st.exam;
    final mocks = st.progress.tests
        .where((t) => t.exam == exam && (t.kind == 'weekly_mock' || t.kind == 'full_paper' || t.kind == 'daily_paper'))
        .take(12)
        .toList()
        .reversed
        .toList();
    if (mocks.isEmpty) {
      return GlassCard(
        accent: PX.pink,
        child: EmptyHint(
          icon: Icons.show_chart_rounded,
          color: PX.pink,
          text: s.t('pg_empty_mock'),
          action: s.t('pg_give_paper'),
          onAction: () => Navigator.push(context, page(PapersScreen(exam: exam))),
        ),
      );
    }
    final vals = [for (final t in mocks) t.pct.clamp(0, 100).toDouble()];
    final best = vals.reduce((a, b) => a > b ? a : b);
    final last = vals.last;
    final delta = vals.length > 1 ? last - vals[vals.length - 2] : null;
    final recent = st.progress.tests.where((t) => t.exam == exam && t.correct + t.wrong > 0).take(8).toList();
    final speed = recent.isEmpty ? null : recent.fold(0.0, (a, t) => a + t.secPerQ) / recent.length;
    return GlassCard(
      key: const ValueKey('pg_mocks'),
      accent: PX.pink,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      onTap: () => _go('papers', () => Navigator.push(context, page(PapersScreen(exam: exam)))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: MiniStat(value: '${last.round()}%', label: s.t('pg_last'), color: PX.pink)),
          Expanded(child: MiniStat(value: '${best.round()}%', label: s.t('pg_best'), color: PX.gold)),
          Expanded(
            child: MiniStat(
              icon: delta == null ? null : (delta >= 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded),
              value: delta == null ? '—' : '${delta.abs().round()}',
              label: s.t('pg_change'),
              color: delta == null ? C.muted : (delta >= 0 ? PX.easy : PX.hard),
            ),
          ),
          if (speed != null) Expanded(child: MiniStat(value: '${speed.round()} ${s.t('sec_short')}', label: s.t('pg_speed'), color: PX.teal)),
        ]),
        const SizedBox(height: 8),
        NeonLineChart(id: 'mock_line', values: vals, labels: [for (final t in mocks) _dm(t.ts)], height: 120),
      ]),
    );
  }

  static String _dm(int ts) {
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    return '${d.day}/${d.month}';
  }

  Widget _pet(BuildContext context, AppState st) {
    final s = st.s;
    final p = st.physical;
    void open() => Navigator.push(context, page(Integrations.physicalScreen(context, exam: st.exam, lang: st.lang, gender: st.profile.gender)));
    if (p.pet.isEmpty) {
      return GlassCard(
        accent: PX.orange,
        child: EmptyHint(
          icon: Icons.directions_run_rounded,
          color: PX.orange,
          text: s.t(p.runs.isEmpty ? 'pg_empty_pet' : 'pg_empty_pet_runs').replaceAll('{n}', '${p.runs.length}'),
          action: s.t('pg_open'),
          onAction: open,
        ),
      );
    }
    final e = p.pet.last;
    final sc = PetEngine.score(e.exam, e.gender, e.results, region: e.region);
    final entered = sc.events.where((x) => x.entered).length;
    final passed = sc.events.where((x) => x.passed).length;
    final ok = sc.qualified;
    return GlassCard(
      accent: PX.orange,
      onTap: open,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          HexBadgeIcon(icon: ok ? Icons.verified_rounded : Icons.directions_run_rounded, color: ok ? PX.easy : PX.orange, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.f('pg_pet_last', {'d': shortDate(s, dayKey(e.date))}), style: const TextStyle(fontSize: 12.5, color: C.faint, fontWeight: FontWeight.w700)),
              Text(s.t(ok ? 'pg_pet_ok' : 'pg_pet_not_yet'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ok ? PX.easy : PX.orange)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          if (sc.scored) Expanded(child: MiniStat(value: '${sc.total}/${sc.maxTotal}', label: s.t('pg_pet_marks'), color: PX.gold)),
          Expanded(child: MiniStat(value: '$passed/${sc.events.length}', label: s.t('pg_pet_pass'), color: passed == sc.events.length ? PX.easy : C.text)),
          Expanded(child: MiniStat(value: '$entered', label: s.t('pg_pet_entered'))),
          Expanded(child: MiniStat(value: '${p.runs.length}', label: s.t('pg_runs'), color: PX.teal)),
        ]),
        if (sc.scored && sc.maxTotal > 0) ...[
          const SizedBox(height: 10),
          RevealFillBar(id: 'pet_marks', value: sc.total / sc.maxTotal, graded: true, segments: 10),
        ],
      ]),
    );
  }

  /// कमज़ोर टॉपिक (छूते ही वह टॉपिक) + लाल "ग़लतियाँ सुधारें" (ग़लती-डायरी) + पक्के/टेस्ट
  Widget _weak(BuildContext context, AppState st, Manifest? m) {
    final s = st.s;
    final exam = st.exam;
    final weak = st.progress.weakTopics(exam: exam).take(3).toList();
    final attempted = st.progress.qa.isNotEmpty;
    final open = st.progress.openMistakes(exam).length;
    final pakka = st.progress.pakkaCount;
    void topic(String id) {
      final t = m?.topicById[id];
      if (t != null) _go('topic', () => Navigator.push(context, page(TopicScreen(exam: exam, topic: t))));
    }

    return GlassCard(
      accent: weak.isEmpty && open == 0 ? PX.easy : G.danger2,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (weak.isEmpty)
          EmptyHint(icon: attempted ? Icons.verified_rounded : Icons.quiz_rounded, color: attempted ? PX.easy : PX.violet, text: s.t(attempted ? 'pg_no_weak' : 'pg_empty_weak'))
        else
          for (final (i, w) in weak.indexed)
            InkWell(
              key: ValueKey('pg_weak_${w.$2}'),
              onTap: m?.topicById[w.$2] == null ? null : () => topic(w.$2),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: _WeakRow(id: 'weak_${w.$2}', name: m?.topicById[w.$2]?.name(st.lang) ?? w.$2, value: w.$3, s: s, delay: Duration(milliseconds: 80 * i)),
              ),
            ),
        // ख़ाली हालत में बंद (फीका) लाल बटन नहीं — कुछ सुधारने को हो तभी
        if (weak.isNotEmpty || open > 0) ...[
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            flex: 3,
            child: GameBtn(
              key: const ValueKey('pg_fix'),
              label: open > 0 ? s.f('pgx_fix', {'n': open}) : s.t('pg_fix_now'),
              icon: Icons.healing_rounded,
              kind: GameBtnKind.danger,
              height: 42,
              fontSize: 13.5,
              onTap: open > 0
                  ? () => _go('mistakes', () => startMistakes(context, exam))
                  : (weak.isNotEmpty && m?.topicById[weak.first.$2] != null ? () => topic(weak.first.$2) : null),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(flex: 2, child: MiniStat(value: '$pakka', label: s.t('mistakes_pakka'), color: PX.easy)),
        ]),
        ],
      ]),
    );
  }
}

/// कमज़ोर टॉपिक: नाम + लाल→नारंगी पट्टी + %
class _WeakRow extends StatelessWidget {
  const _WeakRow({required this.id, required this.name, required this.value, required this.s, this.delay = Duration.zero});
  final String id, name;
  final double value;
  final S s;
  final Duration delay;
  @override
  Widget build(BuildContext context) => RevealFillBar(
        id: id,
        value: value,
        delay: delay,
        graded: true,
        leading: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        label: (f) => Text(s.f('pg_correct_pct', {'p': (f * 100).round()}), style: numStyle(13, color: PX.medium)),
      );
}

/// सूचना का खाँचा: ऊपर से उतरकर (scale+fade), फिर गायब
class _ToastSlot extends StatelessWidget {
  const _ToastSlot({required this.fact, required this.text, required this.reduce, required this.onTap});
  final Fact? fact;
  final String text;
  final bool reduce;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final f = fact;
    final child = f == null
        ? const SizedBox(key: ValueKey('none'), width: double.infinity)
        : Stack(key: ValueKey('${f.kind}${f.args}'), clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
            FactToast(text: text, icon: factLook(f).$1, color: factLook(f).$2, onTap: onTap),
            if (f.strong) Positioned(left: -40, top: -50, child: ParticleBurst(play: 1, color: factLook(f).$2, size: 150)),
          ]);
    return AnimatedSwitcher(
      duration: reduce ? Duration.zero : const Duration(milliseconds: 380),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (c, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(position: Tween(begin: const Offset(0, -.4), end: Offset.zero).animate(a), child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(a), child: c)),
      ),
      child: child,
    );
  }
}

/// ग्रिड के ऊपर छोटा शीर्षक (कम ऊँचा — सबसे ज़रूरी पहले पर्दे में)
class _GridHead extends StatelessWidget {
  const _GridHead(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => GoldHeading(text, icon: Icons.bolt_rounded, size: 16, top: 12);
}
