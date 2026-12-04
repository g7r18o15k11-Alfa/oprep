import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:oprep_avatar/oprep_avatar.dart' show kLevelTable, LevelSystem;

import '../cloud/sync_logic.dart' show boardWeekly, weekKeyIST;
import '../content/models.dart';
import '../core/app_state.dart';
import 'package:oprep_physical/oprep_physical.dart' show PetEngine;

import '../core/coins.dart';
import '../core/l10n.dart';
import '../core/storage.dart';
import '../core/study_time.dart';
import '../integrations.dart';
import '../core/theme.dart';
import '../widgets/common.dart' show AppScope, page, fmtHM, CoinChip, Tag, GfxScope, TonalBtn, PrimaryBtn;
import '../widgets/gfx/boxes.dart' show SectionBox, BoxRows, GoldStrip;
import '../widgets/today/today_tasks.dart' show TodayTask, buildTodayTasks;
import '../widgets/fx/fx.dart';
import '../widgets/fx/reveal.dart';
import '../widgets/progress/achievements.dart';
import '../widgets/progress/badges.dart';
import '../widgets/progress/fill_bar.dart';
import '../widgets/progress/hero.dart';
import '../widgets/progress/sections.dart';
import '../widgets/progress/stats.dart';
import '../widgets/progress/study_chart.dart';
import 'papers.dart';
import 'shell.dart';
import 'subject.dart';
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

  /// v0.3.7: सुझाव-popup कब (टैब खुलने के बाद); टेस्ट 0 कर सकते हैं · false = कभी नहीं
  static Duration tipDelay = const Duration(milliseconds: 700);
  static bool tipsEnabled = true;

  /// हर सुझाव दिन में एक बार (इसी फ़ोन में याद)
  static const tipKey = 'oprep_pg_tips_v1';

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
    if (ProgressTab.tipsEnabled) {
      _timers.add(Timer(ProgressTab.tipDelay, () {
        if (mounted && _visible) _maybeTip();
      }));
    }
  }

  // ------------------------------------------------------------ v0.3.7 सुझाव-popup (निदेशक)
  /// छात्र को कुछ बताना/मदद करनी हो (सोमवार का PET टेस्ट, छूटा मॉक, कमज़ोर टॉपिक/ग़लतियाँ) — एक बार में एक,
  /// छोटा, बंद करने लायक; हर सुझाव दिन में एक ही बार।
  void _maybeTip() {
    final st = AppScope.read(context);
    final exam = st.exam;
    final avail = st.examAvailable(exam);
    final seen = Map<String, dynamic>.from(st.store.read(ProgressTab.tipKey) ?? const {});
    final today = st.today;
    final tasks = buildTodayTasks(context, st, exam, st.mission(exam), avail);
    final tip = tasks.where((t) => const {'pet', 'missed', 'fix'}.contains(t.id) && !t.done && t.enabled && seen[t.id] != today).firstOrNull;
    if (tip == null) return;
    seen[tip.id] = today;
    st.store.write(ProgressTab.tipKey, seen);
    if (_toast != null) setState(() => _toast = null);
    _tipOpen = true;
    showDialog<void>(
      context: context,
      barrierColor: const Color(0x66000000),
      builder: (c) => ProgressTipPopup(task: tip, onGo: () {
        Navigator.pop(c);
        tip.onTap();
      }),
    ).whenComplete(() => _tipOpen = false);
  }

  /// सुझाव खुला हो तो ऊपर की सूचना नहीं (एक बार में एक ही बात)
  bool _tipOpen = false;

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
    if (!mounted || !_visible || _toastsThisVisit >= 2 || _tipOpen) return;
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
              top: 8,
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
    return [
      _header(context, st),
      const SizedBox(height: 8),
      HeroCard(
        d: hero,
        s: s,
        avatar: Integrations.avatar(level: st.coins.levelIndex, size: 80, equipped: st.coins.equippedSet, animate: !_reduce && !lite),
        onCoins: () => _coinRules(context),
        onNext: null,
        onRank: () => HomeShell.goTab(context, 5), // v0.3.7: नया लीडरबोर्ड टैब
      ),
      // v0.3.6: अवतार दुकान और पावर-अप "सिक्के कहाँ लगाएँ" (मेनू) में
      GoldHeading(s.t('pg_h_today'), icon: Icons.bolt_rounded, offset: 0),
      _todayTiles(st),
      GoldHeading(
        s.t('study_time'),
        icon: Icons.bar_chart_rounded,
        offset: 1.2,
        trailing: SegToggle(labels: [s.t('pg_7days'), s.t('pg_weeks')], index: _chartMode, onChanged: (i) => setState(() => _chartMode = i)),
      ),
      _studyChart(st),
      GoldHeading(s.t('pg_h_subjects'), icon: Icons.auto_graph_rounded, offset: 2.4),
      m != null
          ? _subjects(context, st, m)
          : FutureBuilder<Manifest>(
              future: st.examAvailable(st.exam) ? st.repo.manifest(st.exam) : null,
              builder: (context, snap) => snap.data == null
                  ? GlassCard(child: EmptyHint(icon: Icons.menu_book_rounded, text: s.t('pg_empty_subjects')))
                  : _subjects(context, st, snap.data!),
            ),
      GoldHeading(s.t('mock_trend'), icon: Icons.show_chart_rounded, offset: 3.6),
      _mocks(context, st),
      if (st.anyPetExam) ...[
        GoldHeading(s.t('pg_h_pet'), icon: Icons.directions_run_rounded, offset: 4.2),
        _pet(context, st),
      ],
      // v0.3.8 (निदेशक): बिल्लों का पूरा हिस्सा इस पन्ने से हटा (डेटा-कोड बाकी जगहों के लिए रहता है)
      GoldHeading(s.t('pg_h_weak'), icon: Icons.healing_rounded, offset: 5.4),
      m != null ? _weak(context, st, m) : _weak(context, st, null),
    ];
  }

  /// हेडर: ☰ + "मेरी प्रगति" (हर टैब जैसा; सेटिंग और "हल्के इफ़ेक्ट" साइड मेनू/सेटिंग में)
  Widget _header(BuildContext context, AppState st) => TabHeader(title: st.s.t('tab_progress'), voiceId: 'progress');

  /// v0.3.7 (निदेशक): आज / इस हफ़्ते — खानों की जगह एक डिब्बे में सूची (आइकन · पाठ · मान, बीच में पतली रेखा)
  Widget _todayTiles(AppState st) {
    final s = st.s;
    final t = st.tracker;
    final df = st.progress.dfByDay[st.today];
    final qn = df == null ? 0 : df[0] + df[2] + df[4];
    final qc = df == null ? 0 : df[1] + df[3] + df[5];
    final weekDays = st.now.weekday; // सोमवार से आज तक
    return SectionBox(
      key: const ValueKey('pg_today_list'),
      tone: PX.violet,
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      margin: const EdgeInsets.only(top: 8),
      child: BoxRows(indent: 46, children: [
        _TodayRow(
          key: const ValueKey('tile_today'),
          icon: Icons.timer_rounded,
          color: PX.violet,
          label: s.t('pg_today_study'),
          sub: s.f('pg_goal_pct', {'p': (t.todaySeconds * 100 / StudyTracker.dailyTargetSec).floor()}),
          value: fmtHM(st, t.todaySeconds),
        ),
        _TodayRow(
          key: const ValueKey('tile_week'),
          icon: Icons.date_range_rounded,
          color: PX.blue,
          label: s.t('pg_week_study'),
          sub: s.f('pg_avg_day', {'t': fmtHM(st, t.weekSeconds ~/ weekDays)}),
          value: fmtHM(st, t.weekSeconds),
        ),
        _TodayRow(
          key: const ValueKey('tile_q'),
          icon: Icons.task_alt_rounded,
          color: PX.teal,
          label: s.t('pg_today_q'),
          sub: qn == 0 ? s.t('pg_none_yet') : s.f('pg_correct_pct', {'p': (qc * 100 / qn).round()}),
          value: '$qn',
        ),
        _TodayRow(
          key: const ValueKey('tile_coins'),
          icon: Icons.monetization_on_rounded,
          color: PX.gold,
          label: s.t('pg_today_coins'),
          sub: s.f('pg_all_time_t', {'t': fmtHM(st, t.allSeconds)}),
          value: '${st.coins.earnedOn(st.today)}',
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
            height: 150,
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
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        StudyBarsChart(
          id: weeks ? 'chart_w' : 'chart_d',
          seconds: secs,
          labels: labels,
          goalSec: goal,
          goalLabel: s.f('pg_goal_line', {'t': s.f('pg_hours', {'h': goal ~/ 3600})}),
          fmt: (x) => fmtHM(st, x),
          highlight: secs.length - 1,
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

  Widget _subjects(BuildContext context, AppState st, Manifest m) {
    final s = st.s;
    final cov = subjectCoverage(st, m);
    final allActive = cov.where((c) => c.active).toList()..sort((a, b) => b.fraction.compareTo(a.fraction) != 0 ? b.fraction.compareTo(a.fraction) : b.attempted.compareTo(a.attempted));
    // साफ़ पन्ना: सबसे आगे वाले 4 विषय; बाकी "और" में
    const top = 4;
    final active = allActive.take(top).toList();
    final rest = [...allActive.skip(top), ...cov.where((c) => !c.active)];
    final hiddenActive = allActive.length > top ? allActive.length - top : 0;
    final hue = {for (final (i, c) in cov.indexed) c.subject.id: subjectHues[i % subjectHues.length]};
    Widget row(SubjectCoverage c, int i) => SubjectPrepRow(
          cov: c,
          name: c.subject.name(st.lang),
          color: hue[c.subject.id]!,
          s: s,
          delay: Duration(milliseconds: 70 * (i % 6)),
          onTap: () => Navigator.push(context, page(SubjectScreen(exam: m.exam, subject: c.subject))),
        );
    return GlassCard(
      accent: PX.blue,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (active.isEmpty) ...[
          const SizedBox(height: 6),
          EmptyHint(icon: Icons.menu_book_rounded, color: PX.blue, text: s.t('pg_empty_subjects')),
          const SizedBox(height: 6),
        ],
        for (final (i, c) in active.indexed) ...[
          if (i > 0) Divider(height: 8, color: Colors.white.withValues(alpha: .06)),
          row(c, i),
        ],
        if (rest.isNotEmpty) ...[
          if (_showAllSubjects)
            for (final (i, c) in rest.indexed) ...[
              Divider(height: 8, color: Colors.white.withValues(alpha: .06)),
              row(c, i),
            ],
          TextButton.icon(
            onPressed: () => setState(() => _showAllSubjects = !_showAllSubjects),
            icon: Icon(_showAllSubjects ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: PX.blue),
            label: Text(_showAllSubjects ? s.t('pg_less') : s.f(hiddenActive > 0 ? 'pg_more_all' : 'pg_more_subjects', {'n': rest.length}),
                style: const TextStyle(color: PX.blue, fontWeight: FontWeight.w800, fontSize: 14)),
          ),
        ],
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 4),
          child: Wrap(spacing: 12, runSpacing: 4, children: [
            _legend(PX.blue, 2, s.t('pg_dot_done')),
            _legend(PX.blue, 1, s.t('pg_dot_some')),
            _legend(PX.blue, 0, s.t('pg_dot_none')),
            _legendIcon(Icons.menu_book_rounded, PX.blue, s.t('pg_tr_notes')),
            _legendIcon(Icons.bolt_rounded, PX.teal, s.t('pg_tr_ol')),
            _legendIcon(Icons.task_alt_rounded, PX.violet, s.t('pg_tr_mcq')),
          ]),
        ),
      ]),
    );
  }

  Widget _legend(Color c, int state, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(width: 11, height: 12, child: TopicDots(states: [state], color: c)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11.5, color: C.faint)),
      ]);

  Widget _legendIcon(IconData i, Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(i, size: 13, color: c),
        const SizedBox(width: 3),
        Text(label, style: const TextStyle(fontSize: 11.5, color: C.faint)),
      ]);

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
      accent: PX.pink,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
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
        const SizedBox(height: 12),
        NeonLineChart(id: 'mock_line', values: vals, labels: [for (final t in mocks) _dm(t.ts)]),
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
          RevealFillBar(id: 'pet_marks', value: sc.total / sc.maxTotal, color: PX.orange, color2: PX.gold, segments: 10),
        ],
      ]),
    );
  }

  Widget _weak(BuildContext context, AppState st, Manifest? m) {
    final s = st.s;
    final exam = st.exam;
    final weak = st.progress.weakTopics(exam: exam).take(3).toList();
    final attempted = st.progress.qa.isNotEmpty;
    final open = st.progress.openMistakes(exam).length;
    final pakka = st.progress.pakkaCount;
    final counters = Row(children: [
      Expanded(child: MiniStat(value: '$open', label: s.t('mistakes_open'), color: open > 0 ? PX.medium : C.text)),
      Expanded(child: MiniStat(value: '$pakka', label: s.t('mistakes_pakka'), color: PX.easy)),
      Expanded(child: MiniStat(value: '${st.progress.tests.length}', label: s.t('tests_done'), color: PX.violet)),
    ]);
    return GlassCard(
      accent: weak.isEmpty ? PX.easy : PX.hard,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (weak.isEmpty)
          EmptyHint(icon: attempted ? Icons.verified_rounded : Icons.quiz_rounded, color: attempted ? PX.easy : PX.violet, text: s.t(attempted ? 'pg_no_weak' : 'pg_empty_weak'))
        else ...[
          for (final (i, w) in weak.indexed) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: InkWell(
                onTap: m?.topicById[w.$2] == null ? null : () => Navigator.push(context, page(TopicScreen(exam: exam, topic: m!.topicById[w.$2]!))),
                child: _WeakRow(
                  id: 'weak_${w.$2}',
                  name: m?.topicById[w.$2]?.name(st.lang) ?? w.$2,
                  value: w.$3,
                  s: s,
                  delay: Duration(milliseconds: 80 * i),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          NeonButton(
            label: s.t('pg_fix_now'),
            icon: Icons.healing_rounded,
            color: PX.rose,
            onTap: m?.topicById[weak.first.$2] == null ? null : () => Navigator.push(context, page(TopicScreen(exam: exam, topic: m!.topicById[weak.first.$2]!))),
          ),
        ],
        const SizedBox(height: 14),
        counters,
      ]),
    );
  }

  // ------------------------------------------------------------ शीट
  void _coinRules(BuildContext context) {
    final st = AppScope.read(context);
    final s = st.s;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(s.t('how_coins'), style: h2),
            const SizedBox(height: 6),
            Text(s.t('coins_policy'), style: small),
            const SizedBox(height: 12),
            for (final (k, v) in CoinRules.table)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Expanded(child: Text(s.t(k), style: const TextStyle(fontSize: 15, height: 1.3))),
                  CoinChip(v),
                ]),
              ),
            const SizedBox(height: 10),
            Text(s.t('levels_rule'), style: small),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (var i = 0; i < kLevelTable.length; i++) Tag('${kLevelTable[i].name(st.lang)} · ${kLevelTable[i].minTotalEarned}', color: kLevelTable[i].color, bg: C.card2),
            ]),
          ]),
        ),
      ),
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
        color: PX.hard,
        color2: PX.medium,
        leading: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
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

/// आज / हफ़्ते की सूची की एक पंक्ति: (आइकन) नाम + छोटी पंक्ति · दाईं ओर बड़ा मान
class _TodayRow extends StatelessWidget {
  const _TodayRow({super.key, required this.icon, required this.color, required this.label, required this.sub, required this.value});
  final IconData icon;
  final Color color;
  final String label, sub, value;
  @override
  Widget build(BuildContext context) => Semantics(
        label: '$label: $value. $sub',
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: .18), border: Border.all(color: color.withValues(alpha: .7))),
                child: Icon(icon, color: color, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, maxLines: 2, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: C.text, height: 1.25)),
                  Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: C.muted, height: 1.3)),
                ]),
              ),
              const SizedBox(width: 8),
              Text(value, style: numStyle(20, color: color)),
            ]),
          ),
        ),
      );
}

/// v0.3.7: छोटा सुझाव-popup (एक बार में एक) — "आपके लिए एक सुझाव" · काम · [बाद में] [करें]
class ProgressTipPopup extends StatelessWidget {
  const ProgressTipPopup({super.key, required this.task, required this.onGo});
  final TodayTask task;
  final VoidCallback onGo;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Dialog(
      key: const ValueKey('pg_tip'),
      backgroundColor: const Color(0xFF151A23),
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: C.gold, width: 1.5)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Align(alignment: Alignment.centerLeft, child: GoldStrip(s.t('t7_tip_h'), icon: Icons.lightbulb_rounded, size: 14.5))),
            IconButton(
              key: const ValueKey('pg_tip_close'),
              tooltip: s.t('close'),
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded, color: C.text),
            ),
          ]),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(task.icon, color: task.color, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(task.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: C.text, height: 1.3)),
                  const SizedBox(height: 2),
                  Text(task.sub, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: C.muted, height: 1.35)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PrimaryBtn(task.action, key: const ValueKey('pg_tip_go'), color: task.color, onPressed: onGo),
              const SizedBox(height: 6),
              TonalBtn(s.t('t7_tip_later'), key: const ValueKey('pg_tip_later'), color: C.muted, onPressed: () => Navigator.pop(context)),
            ]),
          ),
        ]),
      ),
    );
  }
}
