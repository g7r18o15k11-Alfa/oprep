import 'package:oprep_style/oprep_style.dart' show DropArrow;
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show MusicStyle, ProgressHue;
import 'package:oprep_avatar/oprep_avatar.dart' show kLevelTable, LevelSystem;
import 'package:oprep_style/oprep_style.dart' show G;

import '../cloud/sync_logic.dart' show boardWeekly, weekKeyIST;
import '../content/models.dart';
import '../core/app_state.dart';
import '../engine/progress.dart' show TestRecord;
import 'package:oprep_physical/oprep_physical.dart' show PhysicalLog;

import '../core/l10n.dart';
import '../core/storage.dart';
import '../core/study_time.dart';
import '../integrations.dart';
import '../core/theme.dart';
import '../widgets/shot_share.dart';
import '../widgets/common.dart' show AppScope, page, fmtHM, GfxScope;
import '../widgets/gfx/game.dart' show GameStrip, StripGo, GameBtn, GameBtnKind;
import '../widgets/player/player.dart' show PlayerBadgeData;
import '../widgets/today/today_tasks.dart' show TodayTask, buildTodayTasks, buildWeekTasks;
import '../widgets/fx/fx.dart';
import '../widgets/fx/reveal.dart';
import '../widgets/progress/achievements.dart';
import '../widgets/progress/badges.dart';
import '../widgets/progress/compact.dart';
import '../widgets/progress/details.dart';
import '../widgets/progress/sheet.dart';
import '../widgets/progress/fill_bar.dart';
import '../widgets/progress/hero.dart';
import '../widgets/progress/sections.dart';
import '../widgets/progress/stats.dart';
import '../widgets/progress/study_chart.dart';
import 'arcade.dart' show appGameMusic;
import 'coins_hub.dart';
import 'launchers.dart';
import 'onboarding.dart' show ProfileEditScreen;
import 'papers.dart';
import 'qfilter_sheet.dart';
import 'shell.dart';
import 'subject.dart';
import 'test_runner.dart' show startTest;
import 'topic.dart';

/// प्रोग्रेस रिपोर्ट (निदेशक, दूसरा फ़ीडबैक भाग 2: पूरा "गेमिंग मोड" — प्लेयर-स्टैट्स / कैरेक्टर-शीट)।
/// ऊपर का PlayerBar/PageTitle/ToolsRow शेल का है; यहाँ: (सुझाव-पट्टी) → छात्र-कार्ड (साझा PlayerBadge large, XP, आग)
/// → ढहने वाले खंड (साइड पैनल जैसे): आज/इस हफ़्ते (खुला, 3D पट्टियों की टेबल) · स्टडी टाइम · विषय-प्रोग्रेस · मॉक · PET ·
/// कमज़ोर टॉपिक (लाल) — बाक़ी सब बंद। खुलते ही क्रमवार उभरना + गिनती चढ़ती; पीछे aurora लूप; हल्का संगीत (🎵 से बंद)।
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

  /// test/proof: सब खंड शुरू से खुले (पूरे पन्ने की तस्वीर); ऐप में false = केवल "आज/इस हफ़्ते" खुला
  @visibleForTesting
  static bool debugOpenAll = false;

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

  /// कौन-से खंड खुले — केवल "आज/इस हफ़्ते" शुरू में खुला (याद नहीं रखा जाता)
  final Map<String, bool> _open = {};

  /// हल्का संगीत: पसंद पूरे ऐप की एक ही (AppState.musicOn); और क्या इसी पन्ने ने चलाया
  bool get _musicOn => AppScope.read(context).musicOn;
  bool _musicStarted = false;

  /// test: संगीत इस पन्ने ने चलाया हुआ है?
  @visibleForTesting
  bool get musicStarted => _musicStarted;

  /// खुली हुई पट्टी (आज, हफ़्ता, प्रश्न, सिक्के, विषय, कमज़ोर टॉपिक, स्ट्रीक, रैंक…): एक समय में एक ही
  String? _row;
  final Map<String, GlobalKey> _secKeys = {};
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
    // संगीत: पन्ना दिखे और उसके ऊपर कोई दूसरा पन्ना न हो (ModalRoute.isCurrent) — वरना बंद
    final top = ModalRoute.of(context)?.isCurrent ?? true;
    (vis && top) ? _startMusic() : _stopMusic();
  }

  // ------------------------------------------------------------ हल्का संगीत (मौजूदा GameMusic, शांत "focus" शैली)
  void _startMusic() {
    if (!_musicOn || _musicStarted) return;
    _musicStarted = true;
    unawaited(appGameMusic(AppScope.read(context)).start(MusicStyle.focus, owner: this));
  }

  void _stopMusic() {
    if (!_musicStarted) return;
    _musicStarted = false;
    // किसी दूसरे पन्ने ने अपना संगीत शुरू कर दिया हो तो उसे न रोकें (F1: शैली नहीं, मालिक से पहचान)
    appGameMusic(AppScope.read(context)).stop(owner: this);
  }

  void _toggleMusic() {
    final st = AppScope.read(context);
    st.setMusic(!st.musicOn);
    setState(() {});
    _musicOn ? _startMusic() : _stopMusic();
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
    return tasks.where((t) => t.id == 'pet' && !t.done && t.enabled).firstOrNull;
  }

  Widget _tipStrip(AppState st, TodayTask tip) => KeyedSubtree(
        key: const ValueKey('pg_tip'),
        // दौर 2 (निदेशक): "Fix Mistakes" पट्टी थोड़ी छोटी — 40 dp, केवल शीर्षक (निर्देश अगले पन्ने पर)
        child: GameStrip(
          color: tip.color,
          height: 40,
          lead: Icon(tip.icon, color: tip.color, size: 20),
          title: tip.title,
          titleLines: 2, // 320 / English में "…" नहीं
          trailing: const StripGo(color: G.gold2),
          onTap: tip.onTap,
        ),
      );

  void _leave() {
    _stopMusic();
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
  void deactivate() {
    _stopMusic();
    super.deactivate();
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
        // पूरे पन्ने के पीछे धीमा लूप-प्रभाव: aurora + तैरते रोशनी-कण (still/lite में स्थिर)
        // (shell.dart वाला; यहाँ दूसरा नहीं, वह हर स्क्रोल-फ़्रेम में दोहरा बोझ था)। शेयर वाली तस्वीर के समय ही अपना।
        child: SizedBox.expand(
          child: Stack(children: [
            Positioned.fill(
              child: ValueListenableBuilder<bool>(
                valueListenable: ShotMask.active,
                builder: (_, on, _) => on ? const Aurora(colors: Hues.progress, phase: .15, particles: true) : const SizedBox.shrink(),
              ),
            ),
            NotificationListener<ScrollNotification>(
              onNotification: (n) {
                _reveal.scheduleCheck();
                return false;
              },
              child: KeyedSubtree(
                key: _reveal.viewportKey,
                child: ListView(
                  // शेल का PlayerBar/PageTitle/ToolsRow ऊपर है — यहाँ ऊपर ज़्यादा जगह नहीं
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 28),
                  children: [for (final (i, w) in _sections(context, st).indexed) PgIntro(index: i, child: w)],
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              top: 6,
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
    // F2.5: ऊपर "स्क्रीनशॉट लेकर शेयर करें" — पूरा दिखता पन्ना (शेल की PlayerBar के बिना) + नाम-पट्टी + ALFA वॉटरमार्क
    return Semantics(label: s.t('plb_t_progress'), container: true, child: ShotFrame(title: '${s.t('plb_t_progress')} · ${st.examName(st.exam)}', fileTag: 'progress', child: fx));
  }

  bool _isOpen(String id) => _open[id] ?? (id == 'today' || id == 'weak' || ProgressTab.debugOpenAll);


  /// एक खंड खुले तो बाकी बंद (निदेशक, 27 दिसं: पन्ना लंबा न हो); ऊपर वाला बंद होने से खिसका खंड नज़र में रहे
  void _toggle(String id) {
    final open = !_isOpen(id);
    setState(() {
      if (open) {
        for (final o in const ['weak', 'today', 'study', 'subjects', 'mock', 'pet']) {
          _open[o] = false;
        }
        _row = null;
      }
      _open[id] = open;
    });
    if (open) _reveal0(_secKeys[id]);
  }

  /// पट्टी छुई: अपनी जगह पर खुले या बंद हो, पहले वाली बंद
  void _toggleRow(String id) {
    setState(() => _row = _row == id ? null : id);
    if (_row != null) _reveal0(_secKeys[const {'level', 'wallet', 'rank', 'streak'}.contains(id) ? 'row_hero' : 'row_$id']);
  }

  GlobalKey _key(String id) => _secKeys.putIfAbsent(id, GlobalKey.new);

  /// खुला डिब्बा स्क्रीन के नीचे कटे तो उतना ही खिसकाएँ
  void _reveal0(GlobalKey? k) {
    Timer(const Duration(milliseconds: 260), () {
      final c = k?.currentContext;
      if (!mounted || c == null || !c.mounted) return;
      final box = c.findRenderObject();
      final view = Scrollable.maybeOf(c);
      final port = view?.context.findRenderObject();
      if (box is! RenderBox || port is! RenderBox || view == null) return;
      final top = box.localToGlobal(Offset.zero, ancestor: port).dy;
      final below = top + box.size.height - port.size.height;
      // नीचे कटा = ऊपर खिसकाएँ, पर पट्टी का सिर कभी स्क्रीन से बाहर नहीं
      final by = top < 0 || below > top ? top : (below > 0 ? below : 0.0);
      if (by == 0 || (by > 0 && below <= 0)) return;
      final v = view.position;
      final to = (v.pixels + by).clamp(v.minScrollExtent, v.maxScrollExtent);
      _reduce ? v.jumpTo(to) : unawaited(v.animateTo(to, duration: const Duration(milliseconds: 260), curve: Curves.easeOut));
    });
  }

  /// पट्टी + (खुली हो तो) उसका डेटा
  Widget _drop(String id, Color color, Widget head, PgDetailData Function() d) => Column(
    key: _key('row_$id'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [head, if (_row == id) PgDetail(id: id, color: color, d: d())],
  );

  List<Widget> _sections(BuildContext context, AppState st) {
    final s = st.s;
    final prog = LevelSystem.progress(st.coins.rankEarned);
    final lv = kLevelTable[st.coins.levelIndex];
    final board = st.cloud.cachedBoard(boardWeekly(st.exam, weekKeyIST(st.now)));
    final hero = HeroData(
      levelColor: lv.color,
      fraction: prog.fraction,
      coinsToNext: prog.isMax ? null : prog.coinsToNext,
      nextLevelName: prog.nextInfo?.name(st.lang),
      wallet: st.coins.balance,
      streak: st.streak,
      rank: board?.myRank,
      levelUpPlay: _levelUpPlay,
    );
    final m = st.repo.manifestIfLoaded(st.exam);
    final tip = _tip(context, st);
    final exam = st.exam;
    final t = st.tracker;
    final mocks = _mockList(st);
    final open = st.progress.openMistakes(exam).length;
    final weakN = st.progress.weakTopics(exam: exam).length;
    return [
      // 25 दिसं: सुझाव-पट्टी और शेयर एक ही पंक्ति में (पहले शेयर के बाईं ओर पूरी पंक्ति ख़ाली थी)
      // 27 दिसं (निदेशक: "म्यूज़िक बंद करने का ऑप्शन होना चाहिए"): संगीत का नाम वाला बटन सबसे ऊपर, बिना खिसकाए दिखे
      // (पहले नीचे छात्र-कार्ड में बिना नाम का छोटा ♪ था); सुझाव हो तो वह अपनी पंक्ति में
      if (tip != null) _tipStrip(st, tip),
      Row(key: const ValueKey('pg_shot_row'), children: [
        MusicToggle(key: const ValueKey('pg_music'), on: _musicOn, label: s.t(_musicOn ? 'pgr_music_on' : 'pgr_music_off'), onTap: _toggleMusic),
        const SizedBox(width: 8),
        const Expanded(child: Align(alignment: Alignment.centerRight, child: ShotShareButton())),
      ]),
      // दौड़ वाली परीक्षा में नीचे "रैंक" की जगह "फ़िज़िकल" टैब है, इसलिए रैंक यहाँ सबसे ऊपर (27 दिसं)
      if (HomeShellState.hasPhysical(st))
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: _drop('rankrow', PX.gold, StatRow(
            key: const ValueKey('tile_rank'),
            id: 'rank',
            index: 0,
            icon: Icons.emoji_events_rounded,
            color: const Color(0xFFB8860B),
            valueColor: G.gold1,
            label: s.t('pgd_rank'),
            value: (hero.rank ?? 0).toDouble(),
            format: (v) => hero.rank == null ? s.t('pgd_rank_see') : '#${v.round()}',
            open: _row == 'rankrow',
            onTap: () => _toggleRow('rankrow'),
          ), () => _heroDetail(context, st, 'rank', hero)),
        ),
      // 25 दिसं (निदेशक): ग़लतियाँ और कमज़ोर टॉपिक सबसे ऊपर, शुरू से खुला
      // कमज़ोर टॉपिक — लाल थीम, शीर्षक भी लाल (सुनहरा नहीं)
      PgSection(
        key: _key('weak'),
        id: 'weak',
        icon: Icons.healing_rounded,
        title: s.t('pg_h_weak'),
        color: G.danger2,
        titleColor: const Duo(0xFFFF8A8A, 0xFFBD0505),
        open: _isOpen('weak'),
        onToggle: () => _toggle('weak'),
        summary: open > 0 ? '$open' : (weakN > 0 ? '$weakN' : null),
        summaryColor: G.danger1,
        child: _weak(context, st, m),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Column(key: _key('row_hero'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          HeroCard(
            d: hero,
            s: s,
            badge: PlayerBadgeData.me(st),
            onProfile: () => _toggleRow('level'),
            onCoins: () => _toggleRow('wallet'),
            onRank: () => _toggleRow('rank'),
            onStreak: () => _toggleRow('streak'),
          ),
          if (const {'level', 'wallet', 'rank', 'streak'}.contains(_row)) PgDetail(id: _row!, color: PX.gold, d: _heroDetail(context, st, _row!, hero)),
        ]),
      ),
      PgSection(
        key: _key('today'),
        id: 'today',
        icon: Icons.bolt_rounded,
        title: s.t('pg_h_today'),
        color: PX.violet,
        open: _isOpen('today'),
        onToggle: () => _toggle('today'),
        summary: fmtHM(st, t.todaySeconds),
        child: _todayTiles(context, st),
      ),
      PgSection(
        key: _key('study'),
        id: 'study',
        icon: Icons.bar_chart_rounded,
        title: s.t('pgr_s_study'),
        color: PX.blue,
        open: _isOpen('study'),
        onToggle: () => _toggle('study'),
        summary: fmtHM(st, t.weekSeconds),
        child: _studyChart(st),
      ),
      PgSection(
        key: _key('subjects'),
        id: 'subjects',
        icon: Icons.auto_graph_rounded,
        title: s.t('pg_h_subjects'),
        color: PX.teal,
        open: _isOpen('subjects'),
        onToggle: () => _toggle('subjects'),
        summary: m == null ? null : '${(_overall(st, m) * 100).round()}%',
        summaryColor: m == null ? null : ProgressHue.at(_overall(st, m)),
        child: m != null
            ? _subjects(context, st, m)
            : FutureBuilder<Manifest>(
                future: st.examAvailable(st.exam) ? st.repo.manifest(st.exam) : null,
                builder: (context, snap) => snap.data == null
                    ? GlassCard(padding: const EdgeInsets.all(12), child: EmptyHint(icon: Icons.menu_book_rounded, text: s.t('pg_empty_subjects')))
                    : _subjects(context, st, snap.data!),
              ),
      ),
      PgSection(
        key: _key('mock'),
        id: 'mock',
        icon: Icons.show_chart_rounded,
        title: s.t('pgr_s_mock'),
        color: PX.pink,
        open: _isOpen('mock'),
        onToggle: () => _toggle('mock'),
        summary: mocks.isEmpty ? null : '${mocks.last.pct.clamp(0, 100).round()}%',
        child: _mocks(context, st, mocks),
      ),
      if (st.anyPetExam)
        PgSection(
          key: _key('pet'),
          id: 'pet',
          icon: Icons.directions_run_rounded,
          title: s.t('pg_h_pet'),
          color: PX.orange,
          open: _isOpen('pet'),
          onToggle: () => _toggle('pet'),
          child: _pet(context, st),
        ),
    ];
  }

  /// सब विषयों का औसत (सार-मान)
  double _overall(AppState st, Manifest m) {
    final cov = subjectCoverage(st, m);
    if (cov.isEmpty) return 0;
    return cov.fold(0.0, (a, c) => a + c.fraction) / cov.length;
  }

  List<TestRecord> _mockList(AppState st) => st.progress.tests
      .where((t) => t.exam == st.exam && (t.kind == 'weekly_mock' || t.kind == 'full_paper' || t.kind == 'daily_paper'))
      .take(12)
      .toList()
      .reversed
      .toList();

  /// हर खाने का छूना एक जगह से (test के लिए [ProgressTab.lastRoute]); दूसरा पन्ना खुलने से पहले संगीत बंद
  void _go(String route, VoidCallback open) {
    ProgressTab.lastRoute = route;
    _stopMusic();
    open();
  }

  /// निदेशक (दौर 2): "आज और इस हफ़्ते" — तिरछी 3D चमकती पट्टियों की टेबल (बायाँ कॉलम नाम, दायाँ मान, गिनती चढ़ती)।
  /// निदेशक (27 दिसं): हर पंक्ति छूने पर वहीं खुलकर पहले उसका डेटा, नीचे सही जगह का बटन।
  Widget _todayTiles(BuildContext context, AppState st) {
    final s = st.s;
    final t = st.tracker;
    final exam = st.exam;
    final df = st.progress.dfByDay[st.today];
    final qn = df == null ? 0 : df[0] + df[2] + df[4];
    final qc = df == null ? 0 : df[1] + df[3] + df[5];
    final pct = qn == 0 ? 0 : (qc * 100 / qn).round();
    final open = st.progress.openMistakes(exam).length;
    final tests = st.progress.tests.where((x) => x.exam == exam).length;
    String hm(double v) => fmtHM(st, v.round());
    String n(double v) => '${v.round()}';
    return KeyedSubtree(
      key: const ValueKey('pg_today_list'),
      child: StatTable(rows: [
        _drop('today', PX.violet, StatRow(
          key: const ValueKey('tile_today'),
          id: 'today',
          index: 0,
          icon: Icons.timer_rounded,
          color: PX.violet,
          label: s.t('pgx_today'),
          value: t.todaySeconds.toDouble(),
          format: hm,
          progress: t.todaySeconds / StudyTracker.dailyTargetSec,
          open: _row == 'today',
          onTap: () => _toggleRow('today'),
        ), () => _rowDetail(context, st, 'today')),
        _drop('week', PX.blue, StatRow(
          key: const ValueKey('tile_week'),
          id: 'week',
          index: 1,
          icon: Icons.date_range_rounded,
          color: PX.blue,
          label: s.t('pgx_week'),
          value: t.weekSeconds.toDouble(),
          format: hm,
          progress: t.weekSeconds / (StudyTracker.dailyTargetSec * 7),
          open: _row == 'week',
          onTap: () => _toggleRow('week'),
        ), () => _rowDetail(context, st, 'week')),
        _drop('q', PX.teal, StatRow(
          key: const ValueKey('tile_q'),
          id: 'q',
          index: 2,
          icon: Icons.task_alt_rounded,
          color: PX.teal,
          label: s.t('pgx_q'),
          value: qn.toDouble(),
          format: (v) => qn == 0 ? '0' : '${v.round()} · $pct%',
          progress: qn == 0 ? null : qc / qn,
          open: _row == 'q',
          onTap: () => _toggleRow('q'),
        ), () => _rowDetail(context, st, 'q')),
        _drop('coins', const Color(0xFFB8860B), StatRow(
          key: const ValueKey('tile_coins'),
          id: 'coins',
          index: 3,
          icon: Icons.monetization_on_rounded,
          color: const Color(0xFFB8860B),
          valueColor: G.gold1,
          label: s.t('pgx_coins'),
          value: st.coins.earnedOn(st.today).toDouble(),
          format: n,
          open: _row == 'coins',
          onTap: () => _toggleRow('coins'),
        ), () => _rowDetail(context, st, 'coins')),
        _drop('mistakes', G.danger2, StatRow(
          key: const ValueKey('tile_mistakes'),
          id: 'mistakes',
          index: 4,
          icon: Icons.replay_rounded,
          color: G.danger2,
          valueColor: open > 0 ? const Duo(0xFFFFB3B3, 0xFFBD0505) : C.hi,
          label: s.t('pgx_mistakes'),
          value: open.toDouble(),
          format: n,
          open: _row == 'mistakes',
          onTap: () => _toggleRow('mistakes'),
        ), () => _rowDetail(context, st, 'mistakes')),
        _drop('tests', PX.pink, StatRow(
          key: const ValueKey('tile_tests'),
          id: 'tests',
          index: 5,
          icon: Icons.assignment_turned_in_rounded,
          color: PX.pink,
          label: s.t('pgx_tests'),
          value: tests.toDouble(),
          format: n,
          open: _row == 'tests',
          onTap: () => _toggleRow('tests'),
        ), () => _rowDetail(context, st, 'tests')),
      ]),
    );
  }

  /// स्टडी टाइम: ऊपर बड़ा "लक्ष्य 4 घंटे" + 7 दिन | हफ़्ते; स्तंभ (ख़ाली की भी आउटलाइन); नीचे रंगीन आँकड़ा-खाने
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
    final days = weeks ? secs.length : 7;
    final metGoal = secs.where((x) => x >= goal).length;
    return GlassCard(
      accent: PX.blue,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.flag_rounded, color: PX.gold, size: 22),
          const SizedBox(width: 4),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(s.f(weeks ? 'pgr_goal_w' : 'pgr_goal', {'h': goal ~/ 3600}),
                  key: const ValueKey('pg_goal_big'),
                  maxLines: 1,
                  style: const TextStyle(fontFamily: 'Mukta', fontSize: 21, fontWeight: FontWeight.w800, color: PX.gold, height: 1.1)),
            ),
          ),
          const SizedBox(width: 6),
          SegToggle(labels: [s.t('pg_7days'), s.t('pg_weeks')], index: _chartMode, onChanged: (i) => setState(() => _chartMode = i)),
        ]),
        const SizedBox(height: 6),
        StudyBarsChart(
          id: weeks ? 'chart_w' : 'chart_d',
          seconds: secs,
          labels: labels,
          goalSec: goal,
          goalLabel: '',
          fmt: (x) => fmtHM(st, x),
          highlight: secs.length - 1,
          height: 140,
        ),
        if (allEmpty) ...[
          const SizedBox(height: 4),
          Text(s.t('pg_empty_chart'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, color: C.muted, fontWeight: FontWeight.w700, height: 1.3)),
        ] else ...[
          const SizedBox(height: 8),
          StatCells(cells: [
            StatCell(value: fmtHM(st, total), label: s.t(weeks ? 'pg_total_6w' : 'pg_total_7d'), color: PX.blue),
            StatCell(value: fmtHM(st, total ~/ days), label: s.t(weeks ? 'pg_avg_week' : 'pg_avg_day_l'), color: PX.violet),
            StatCell(value: '$metGoal', label: s.t(weeks ? 'pg_goal_weeks' : 'pg_goal_days'), color: metGoal > 0 ? PX.easy : PX.teal),
          ]),
        ],
        // v0.3.6: स्टडी रूम वाले आँकड़े (महीना, अब तक) यहीं — अब रंगीन खानों में
        const SizedBox(height: 6),
        Semantics(
          label: s.f('pg_month_all', {'a': fmtHM(st, t.monthSeconds), 'b': fmtHM(st, t.allSeconds)}),
          child: StatCells(key: const ValueKey('pg_month_all'), cells: [
            StatCell(value: fmtHM(st, t.monthSeconds), label: s.t('pgr_month'), color: PX.orange),
            StatCell(value: fmtHM(st, t.allSeconds), label: s.t('pgr_all'), color: PX.gold),
          ]),
        ),
        if (t.selfAll > 0) ...[
          const SizedBox(height: 4),
          Text(s.f('self_total', {'m': t.selfAll}), style: tiny),
        ],
      ]),
    );
  }

  /// विषय-वार प्रगति: 2 कॉलम के सघन खाने (52 dp), रंग ProgressHue; छूते ही उसका डेटा। पहले 6, बाकी "और"।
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
      // दो-दो की पंक्तियाँ: छुए विषय का डेटा ठीक उसकी पंक्ति के नीचे
      for (var r = 0; r < shown.length; r += 2) ...[
        if (r > 0) const SizedBox(height: 6),
        Column(key: _key('row_sub_$r'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          ChipGrid(cols: 2, children: [
            for (final (i, c) in shown.skip(r).take(2).indexed)
              SubjectTile(
                key: ValueKey('pg_sub_${c.subject.id}'),
                cov: c,
                name: c.subject.name(st.lang),
                pctLabel: '${(c.fraction * 100).round()}%',
                delay: Duration(milliseconds: 60 * ((r + i) % 6)),
                onTap: () {
                  _toggleRow('sub_${c.subject.id}');
                  if (_row != null) _reveal0(_secKeys['row_sub_$r']);
                },
              ),
          ]),
          for (final c in shown.skip(r).take(2))
            if (_row == 'sub_${c.subject.id}') PgDetail(id: 'sub', color: PX.teal, d: _subjectDetail(context, st, m, c)),
        ]),
      ],
      if (rest > 0)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('pg_sub_more'),
            style: TextButton.styleFrom(minimumSize: const Size(0, 40), padding: const EdgeInsets.symmetric(horizontal: 6)),
            onPressed: () => setState(() => _showAllSubjects = !_showAllSubjects),
            icon: DropArrow(open: _showAllSubjects, color: PX.teal, size: 20),
            label: Text(_showAllSubjects ? s.t('pg_less') : s.f('pgx_more', {'n': rest}),
                style: const TextStyle(color: PX.teal, fontWeight: FontWeight.w800, fontSize: 13.5)),
          ),
        ),
    ]);
  }

  Widget _mocks(BuildContext context, AppState st, List<TestRecord> mocks) {
    final s = st.s;
    final exam = st.exam;
    if (mocks.isEmpty) {
      return GlassCard(
        accent: PX.pink,
        padding: const EdgeInsets.all(12),
        child: EmptyHint(
          icon: Icons.show_chart_rounded,
          color: PX.pink,
          text: s.t('pg_empty_mock'),
          action: s.t('pg_give_paper'),
          onAction: () => _go('papers', () => Navigator.push(context, page(PapersScreen(exam: exam)))),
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
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        StatCells(gap: 5, cells: [
          StatCell(value: '${last.round()}%', label: s.t('pg_last'), color: PX.pink),
          StatCell(value: '${best.round()}%', label: s.t('pg_best'), color: const Color(0xFFB8860B)),
          StatCell(
            value: delta == null ? '—' : '${delta >= 0 ? '↑' : '↓'}${delta.abs().round()}',
            label: s.t('pg_change'),
            color: delta == null ? PX.violet : (delta >= 0 ? PX.easy : PX.hard),
          ),
          if (speed != null) StatCell(value: '${speed.round()} ${s.t('sec_short')}', label: s.t('pg_speed'), color: PX.teal),
        ]),
        const SizedBox(height: 8),
        NeonLineChart(id: 'mock_line', values: vals, labels: [for (final t in mocks) _dm(t.ts)], height: 120),
        const SizedBox(height: 6),
        GameBtn(key: const ValueKey('pgd_go_mock'), label: s.t('pgd_new_paper'), icon: Icons.assignment_rounded, fontSize: 14, onTap: () => _papers(context, exam)),
      ]),
    );
  }

  void _papers(BuildContext context, String exam) => _go('papers', () => Navigator.push(context, page(PapersScreen(exam: exam))));

  // ------------------------------------------------------------ पट्टियों का डेटा (निदेशक, 27 दिसं)
  /// "कल से 12 मि ज़्यादा" जैसी तुलना
  PgLine _versus(S s, int now, int before, String Function(int) fmt, {required String keyMore, required String keyLess, required String keySame}) => now == before
      ? PgLine(Icons.drag_handle_rounded, s.t(keySame))
      : now > before
      ? PgLine(Icons.trending_up_rounded, s.f(keyMore, {'v': fmt(now - before), 'n': now - before}), color: PX.easy)
      : PgLine(Icons.trending_down_rounded, s.f(keyLess, {'v': fmt(before - now), 'n': before - now}), color: PX.orange);

  /// टॉपिक के नाम: पहले 3, बाकी "+2"
  String _names(AppState st, Iterable<String> ids) {
    final m = st.repo.manifestIfLoaded(st.exam);
    final names = [for (final id in ids) ?m?.topicById[id]?.name(st.lang)];
    return _few(names);
  }

  /// पहले 3 नाम, बाकी "+2": छोटे फ़ोन और बड़े अक्षरों पर भी नीचे का बटन दिखे
  static String _few(List<String> l) => l.take(3).join(', ') + (l.length > 3 ? ' +${l.length - 3}' : '');

  (int, int) _answered(AppState st, String day) {
    final d = st.progress.dfByDay[day];
    return d == null ? (0, 0) : (d[0] + d[2] + d[4], d[1] + d[3] + d[5]);
  }

  /// किसी दिन के सिक्के, स्रोत-वार (सबसे ज़्यादा पहले)
  List<PgLine> _coinLines(AppState st, {int max = 4}) {
    final by = <String, int>{};
    for (final e in st.coins.recent) {
      if (e.amount > 0 && dayKey(DateTime.fromMillisecondsSinceEpoch(e.ts)) == st.today) by[e.reason] = (by[e.reason] ?? 0) + e.amount;
    }
    final l = by.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in l.take(max)) PgLine(Icons.add_circle_rounded, '${st.s.t('coin_r_${e.key}')}: +${e.value}', color: PX.gold)];
  }

  PgDetailData _rowDetail(BuildContext context, AppState st, String id) {
    final s = st.s;
    final exam = st.exam;
    final t = st.tracker;
    final p = st.progress;
    final yesterday = dayKey(st.now.subtract(const Duration(days: 1)));
    String hm(int v) => fmtHM(st, v);
    switch (id) {
      case 'today':
        final items = st.mission(exam);
        final titles = {for (final x in buildTodayTasks(context, st, exam, items, st.examAvailable(exam))) x.id: x.title};
        final left = items.where((i) => !i.done && !i.optional).toList();
        final did = items.where((i) => i.done).toList();
        final (qn, qc) = _answered(st, st.today);
        final read = _names(st, [for (final k in p.readOn(st.today)) if (k.startsWith('$exam|')) k.substring(exam.length + 1)]);
        void go() => _go('mission', () => HomeShell.goTab(context, 0));
        final started = t.todaySeconds >= 60 || qn > 0 || did.isNotEmpty || read.isNotEmpty;
        final kinds = (t.kindByDay[st.today] ?? const <String, int>{}).entries.where((e) => e.value >= 60 && s.has('pgd_k_${e.key}')).toList()..sort((a, b) => b.value.compareTo(a.value));
        return PgDetailData(
          empty: started ? null : s.t('pgd_today_none'),
          cells: started
              ? [
                  (hm(t.todaySeconds), s.f('pgd_goal_of', {'h': StudyTracker.dailyTargetSec ~/ 3600}), PX.violet),
                  ('$qn', s.t('pgd_q_done'), PX.teal),
                  (qn == 0 ? '0%' : '${(qc * 100 / qn).round()}%', s.t('pgd_right'), qn == 0 ? PX.teal : ProgressHue.at(qc / qn)),
                ]
              : const [],
          lines: [
            if (started) _versus(s, t.todaySeconds ~/ 60, (t.secondsByDay[yesterday] ?? 0) ~/ 60, (v) => hm(v * 60), keyMore: 'pgd_y_more', keyLess: 'pgd_y_less', keySame: 'pgd_y_same'),
            if (kinds.isNotEmpty) PgLine(Icons.timer_rounded, [for (final e in kinds.take(3)) '${s.t('pgd_k_${e.key}')} ${hm(e.value)}'].join(' · ')),
            if (read.isNotEmpty) PgLine(Icons.menu_book_rounded, s.f('pgd_read', {'v': read})),
            if (did.isNotEmpty) PgLine(Icons.check_circle_rounded, s.f('pgd_done', {'v': _few([for (final i in did) titles[i.id] ?? i.id])}), color: PX.easy),
            if (left.isNotEmpty && started) PgLine(Icons.radio_button_unchecked_rounded, s.f('pgd_left', {'v': _few([for (final i in left) titles[i.id] ?? i.id])}), color: PX.orange),
          ],
          done: left.isEmpty ? s.t('pgd_today_all') : null,
          action: left.isEmpty ? null : (started ? s.f('pgd_today_go', {'n': left.length}) : s.t('pgd_start')),
          onAction: go,
        );
      case 'week':
        final w = weekBuckets(t.secondsByDay, st.now, 2);
        final cur = w.last.$2, prev = w.first.$2;
        final daysIn = st.now.weekday;
        final goal = [for (var i = 0; i < daysIn; i++) t.secondsByDay[dayKey(st.now.subtract(Duration(days: i)))] ?? 0].where((x) => x >= StudyTracker.dailyTargetSec).length;
        final tasks = buildWeekTasks(context, st, exam, st.examAvailable(exam));
        final left = tasks.where((x) => !x.done).toList();
        final read = _names(st, p.studiedTopics(exam, p.week));
        final started = cur >= 60 || read.isNotEmpty || left.length < tasks.length;
        return PgDetailData(
          empty: started ? null : s.t('pgd_week_none'),
          cells: started ? [(hm(cur), s.t('pgd_total'), PX.blue), (hm(cur ~/ daysIn), s.t('pg_avg_day_l'), PX.violet), ('$goal/$daysIn', s.t('pg_goal_days'), goal > 0 ? PX.easy : PX.teal)] : const [],
          lines: [
            if (started) _versus(s, cur ~/ 60, prev ~/ 60, (v) => hm(v * 60), keyMore: 'pgd_w_more', keyLess: 'pgd_w_less', keySame: 'pgd_w_same'),
            if (read.isNotEmpty) PgLine(Icons.menu_book_rounded, s.f('pgd_read', {'v': read})),
            if (left.length < tasks.length) PgLine(Icons.check_circle_rounded, s.f('pgd_done', {'v': _few([for (final x in tasks) if (x.done) x.title])}), color: PX.easy),
            if (left.isNotEmpty) PgLine(Icons.radio_button_unchecked_rounded, s.f('pgd_left', {'v': _few([for (final x in left) x.title])}), color: PX.orange),
          ],
          done: left.isEmpty ? s.t('pgd_week_all') : null,
          action: left.isEmpty ? null : s.f('pgd_week_go', {'n': left.length}),
          onAction: () => _go('week_tasks', () => HomeShell.goTab(context, 0)),
        );
      case 'q':
        final d = p.dfByDay[st.today];
        final (qn, qc) = _answered(st, st.today);
        final (yn, _) = _answered(st, yesterday);
        final quizDone = p.doneToday('quiz');
        const cols = [PX.easy, PX.orange, PX.hard];
        void quiz() => _go('quiz', () => st.examAvailable(exam) ? startTest(context, () => Launch.dailyQuiz(st, exam), tag: 'mission_quiz') : HomeShell.goTab(context, 1));
        void study() => _go('study', () => HomeShell.goTab(context, 1));
        return PgDetailData(
          empty: qn == 0 ? s.t('pgd_q_none') : null,
          cells: qn == 0
              ? const []
              : [
                  ('$qn', s.t('pgd_q_done'), PX.teal),
                  ('$qc', s.t('pgd_right'), PX.easy),
                  ('${qn - qc}', s.t('pgd_wrong'), qn > qc ? PX.hard : PX.teal),
                ],
          lines: [
            if (qn > 0) _versus(s, qn, yn, (v) => '$v', keyMore: 'pgd_q_more', keyLess: 'pgd_q_less', keySame: 'pgd_q_same'),
            if (d != null)
              for (var i = 0; i < 3; i++)
                if (d[i * 2] > 0) PgLine(Icons.signal_cellular_alt_rounded, s.f('pgd_df${i + 1}', {'n': d[i * 2], 'c': d[i * 2 + 1]}), color: cols[i]),
          ],
          done: quizDone ? s.t('pgd_quiz_done') : null,
          action: s.t(quizDone ? 'pgd_q_again' : 'pgd_quiz_go'),
          onAction: quizDone ? study : quiz,
        );
      case 'coins':
        return _coinsDetail(context, st);
      case 'mistakes':
        final open = p.openMistakes(exam);
        final due = p.dueMistakes(exam).length;
        final by = <String, int>{};
        for (final x in open) {
          by[x.subject] = (by[x.subject] ?? 0) + 1;
        }
        final m = st.repo.manifestIfLoaded(exam);
        final top = by.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        String sub(String id) => m?.subjects.where((x) => x.id == id).firstOrNull?.name(st.lang) ?? id;
        return PgDetailData(
          cells: [
            ('${open.length}', s.t('pgd_open'), open.isEmpty ? PX.easy : G.danger2),
            ('$due', s.t('pgd_due'), due > 0 ? PX.orange : PX.teal),
            ('${p.pakkaCount}', s.t('mistakes_pakka'), PX.easy),
          ],
          lines: [for (final e in top.take(4)) PgLine(Icons.replay_rounded, '${sub(e.key)}: ${e.value}', color: G.danger2)],
          done: open.isEmpty ? s.t('pgd_no_mistakes') : null,
          action: open.isEmpty ? null : s.f('pgx_fix', {'n': open.length}),
          actionIcon: Icons.healing_rounded,
          onAction: () => _go('mistakes', () => startMistakes(context, exam)),
        );
      default: // tests
        final all = p.tests.where((x) => x.exam == exam).toList(); // नया पहले
        final pct = [for (final x in all) x.pct.clamp(0, 100).round()];
        return PgDetailData(
          empty: all.isEmpty ? s.t('pgd_tests_none') : null,
          cells: all.isEmpty
              ? const []
              : [
                  ('${pct.first}%', s.t('pg_last'), PX.pink),
                  ('${pct.reduce((a, b) => a > b ? a : b)}%', s.t('pg_best'), const Color(0xFFB8860B)),
                  ('${(pct.fold(0, (a, b) => a + b) / pct.length).round()}%', s.t('pgd_avg'), PX.violet),
                ],
          lines: [
            for (final x in all.take(3)) PgLine(Icons.assignment_turned_in_rounded, s.f('pgd_test_line', {'d': _dm(x.ts), 't': x.title, 'c': x.correct, 'n': x.n}), color: PX.pink),
          ],
          action: s.t(all.isEmpty ? 'pg_give_paper' : 'pgd_new_paper'),
          actionIcon: Icons.assignment_rounded,
          onAction: () => _papers(context, exam),
        );
    }
  }

  PgDetailData _coinsDetail(BuildContext context, AppState st) {
    final s = st.s;
    final today = st.coins.earnedOn(st.today);
    final y = st.coins.earnedOn(dayKey(st.now.subtract(const Duration(days: 1))));
    return PgDetailData(
      cells: [('$today', s.t('pgd_today'), PX.gold), ('$y', s.t('pgd_yesterday'), PX.violet), ('${st.coins.balance}', s.t('pgd_balance'), PX.gold)],
      lines: today == 0 ? [PgLine(Icons.info_outline_rounded, s.t('pgd_coins_none'))] : _coinLines(st),
      action: s.t('pgd_coins_go'),
      actionIcon: Icons.monetization_on_rounded,
      onAction: () => _go('coins', () => Navigator.push(context, page(const CoinsHubScreen()))),
    );
  }

  PgDetailData _heroDetail(BuildContext context, AppState st, String id, HeroData h) {
    final s = st.s;
    final t = st.tracker;
    switch (id) {
      case 'wallet':
        return _coinsDetail(context, st);
      case 'streak':
        final days = st.activeDays;
        final on = days.contains(st.today);
        final last7 = [for (var i = 0; i < 7; i++) dayKey(st.now.subtract(Duration(days: i)))].where(days.contains).length;
        return PgDetailData(
          cells: [('${h.streak}', s.t('pg_streak_days'), PX.orange), ('$last7/7', s.t('pgd_last7'), PX.teal), ('${days.length}', s.t('pgd_days_all'), PX.violet)],
          lines: [PgLine(on ? Icons.check_circle_rounded : Icons.local_fire_department_rounded, s.t(on ? 'pgd_streak_on' : 'pgd_streak_off'), color: on ? PX.easy : PX.orange)],
          action: s.t(on ? 'pgd_streak_more' : 'pgd_streak_go'),
          actionIcon: Icons.local_fire_department_rounded,
          onAction: () => _go('mission', () => HomeShell.goTab(context, 0)),
        );
      case 'rank':
        final from = st.progress.week;
        final week = st.coins.rankByDay.entries.where((e) => e.key.compareTo(from) >= 0).fold(0, (a, e) => a + e.value);
        return PgDetailData(
          cells: [if (h.rank != null) ('#${h.rank}', s.t('pgd_rank'), PX.gold), ('$week', s.t('pgd_week_coins'), PX.orange)],
          lines: [PgLine(Icons.info_outline_rounded, s.t(h.rank == null ? 'pgd_rank_none' : 'pgd_rank_how'))],
          action: s.t('pgd_rank_go'),
          actionIcon: Icons.leaderboard_rounded,
          onAction: () => _go('rank', () => HomeShell.goTab(context, 5)),
        );
      default: // level: छात्र का कार्ड
        final p = st.progress;
        return PgDetailData(
          cells: [
            ('${st.coins.levelIndex + 1}', s.t('pgd_level'), PX.gold),
            (fmtHM(st, t.allSeconds), s.t('pgr_all'), PX.blue),
            ('${p.notesRead.length}', s.t('pgd_notes_read'), PX.teal),
          ],
          lines: [PgLine(Icons.trending_up_rounded, h.coinsToNext == null ? s.t('pg_max_level') : s.f('pg_to_next', {'n': h.coinsToNext!, 'l': h.nextLevelName ?? ''}), color: PX.gold)],
          action: s.t('pgd_profile_go'),
          actionIcon: Icons.person_rounded,
          onAction: () => _go('profile', () => Navigator.push(context, page(const ProfileEditScreen()))),
        );
    }
  }

  PgDetailData _subjectDetail(BuildContext context, AppState st, Manifest m, SubjectCoverage c) {
    final s = st.s;
    final p = st.progress;
    // अगला काम: पहला टॉपिक जिसमें अभी कोई तारा नहीं
    final next = c.subject.topics.where((t) => p.stars(m.exam, t) == 0).firstOrNull;
    String tr(int i) => '${c.tracks[i].$1}/${c.tracks[i].$2}';
    return PgDetailData(
      cells: [
        ('${c.covered}/${c.total}', s.t('pgd_topics'), PX.teal),
        ('${c.attempted}', s.t('pgd_q_done'), PX.violet),
        (c.mastery == null ? '0%' : '${(c.mastery! * 100).round()}%', s.t('pgd_right'), c.mastery == null ? PX.teal : ProgressHue.at(c.mastery!)),
      ],
      lines: [
        PgLine(Icons.menu_book_rounded, '${s.t('pg_tr_notes')} ${tr(0)} · ${s.t('pg_tr_ol')} ${tr(1)} · ${s.t('pg_tr_mcq')} ${tr(2)}'),
        if (next != null) PgLine(Icons.flag_rounded, s.f('pgd_next_topic', {'t': next.name(st.lang)}), color: PX.gold),
      ],
      done: next == null ? s.t('pgd_sub_all') : null,
      action: next == null ? s.t('pgd_sub_open') : s.t(c.active ? 'pgd_topic_go' : 'pgd_topic_first'),
      onAction: () => next == null
          ? _go('subject', () => Navigator.push(context, page(SubjectScreen(exam: m.exam, subject: c.subject))))
          : _go('topic', () => Navigator.push(context, page(TopicScreen(exam: m.exam, topic: next)))),
    );
  }

  PgDetailData _weakDetail(BuildContext context, AppState st, Manifest? m, String id, double mastery) {
    final s = st.s;
    final p = st.progress;
    final exam = st.exam;
    final t = m?.topicById[id];
    final n = p.topicAttempted(exam, id);
    final bad = p.openMistakes(exam).where((x) => x.topic == id).length;
    return PgDetailData(
      cells: [('$n', s.t('pgd_q_done'), PX.violet), ('${(mastery * 100).round()}%', s.t('pgd_right'), ProgressHue.at(mastery)), ('$bad', s.t('pgd_open'), bad > 0 ? G.danger2 : PX.easy)],
      lines: [
        if (t != null && t.hasNotes)
          p.noteRead(exam, id) ? PgLine(Icons.check_circle_rounded, s.t('pgd_note_yes'), color: PX.easy) : PgLine(Icons.menu_book_rounded, s.t('pgd_note_no'), color: PX.orange),
      ],
      action: t == null ? null : s.t('pgd_weak_go'),
      actionIcon: Icons.healing_rounded,
      onAction: t == null ? null : () => _go('topic_practice', () => startTest(context, () => Launch.topicPractice(st, exam, t))),
    );
  }

  static String _dm(int ts) {
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    return '${d.day}/${d.month}';
  }

  Widget _pet(BuildContext context, AppState st) {
    final s = st.s;
    final p = st.physical;
    void open() => _go('pet', () => Navigator.push(context, page(Integrations.physicalScreen(context, exam: st.exam, lang: st.lang, gender: st.profile.gender))));
    if (p.pet.isEmpty) {
      return GlassCard(
        accent: PX.orange,
        padding: const EdgeInsets.all(12),
        child: EmptyHint(
          icon: Icons.directions_run_rounded,
          color: PX.orange,
          text: p.runs.isEmpty ? s.t('pg_empty_pet') : s.f('pg_empty_pet_runs', {'n': p.runs.length}), // एकवचन-नियम S.f से (समीक्षा 13)
          action: s.t('pg_open'),
          onAction: open,
        ),
      );
    }
    final e = p.pet.last;
    // आख़िरी नाप अकेले एक इवेंट की भी हो सकती है; कुल हर इवेंट के ताज़ा नतीजे से (फ़िज़िकल पन्ने जैसा)
    final sc = PhysicalLog(exam: e.exam, gender: e.gender, region: e.region, entries: p.pet, runs: p.runs).standing;
    final entered = sc.events.where((x) => x.entered).length;
    final passed = sc.events.where((x) => x.passed).length;
    final ok = sc.qualified;
    return GlassCard(
      key: const ValueKey('pg_pet'),
      accent: PX.orange,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          HexBadgeIcon(icon: ok ? Icons.verified_rounded : Icons.directions_run_rounded, color: ok ? PX.easy : PX.orange, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.f('pg_pet_last', {'d': shortDate(s, dayKey(e.date))}), style: const TextStyle(fontSize: 12.5, color: C.faint, fontWeight: FontWeight.w700)),
              Text(s.t(ok ? 'pg_pet_ok' : 'pg_pet_not_yet'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ok ? PX.easy : PX.orange)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        StatCells(gap: 5, cells: [
          if (sc.scored) StatCell(value: '${sc.total}/${sc.maxTotal}', label: s.t('pg_pet_marks'), color: const Color(0xFFB8860B)),
          StatCell(value: '$passed/${sc.events.length}', label: s.t('pg_pet_pass'), color: passed == sc.events.length ? PX.easy : PX.orange),
          StatCell(value: '$entered', label: s.t('pg_pet_entered'), color: PX.violet),
          StatCell(value: '${p.runs.length}', label: s.t('pg_runs'), color: PX.teal),
        ]),
        if (sc.scored && sc.maxTotal > 0) ...[
          const SizedBox(height: 10),
          RevealFillBar(id: 'pet_marks', value: sc.total / sc.maxTotal, graded: true, segments: 10),
        ],
        const SizedBox(height: 6),
        GameBtn(key: const ValueKey('pgd_go_pet'), label: s.t('pgd_pet_go'), icon: Icons.directions_run_rounded, fontSize: 14, onTap: open),
      ]),
    );
  }

  /// कमज़ोर टॉपिक — लाल थीम (छूते ही वह टॉपिक) + लाल "ग़लतियाँ सुधारें" (ग़लती-डायरी) + पक्के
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
      key: const ValueKey('pg_weak'),
      accent: G.danger2,
      fill: Color.lerp(PX.glass1, G.danger2, .10),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (weak.isEmpty)
          EmptyHint(icon: attempted ? Icons.verified_rounded : Icons.quiz_rounded, color: attempted ? PX.easy : G.danger2, text: s.t(attempted ? 'pg_no_weak' : 'pg_empty_weak'))
        else
          for (final (i, w) in weak.indexed)
            _drop(
              'weak_${w.$2}',
              G.danger2,
              InkWell(
                key: ValueKey('pg_weak_${w.$2}'),
                onTap: () => _toggleRow('weak_${w.$2}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: _WeakRow(id: 'weak_${w.$2}', name: m?.topicById[w.$2]?.name(st.lang) ?? w.$2, value: w.$3, s: s, delay: Duration(milliseconds: 80 * i)),
                ),
              ),
              () => _weakDetail(context, st, m, w.$2, w.$3),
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
                height: 40,
                fontSize: 13.5,
                onTap: open > 0
                    ? () => _go('mistakes', () => startMistakes(context, exam))
                    : (weak.isNotEmpty && m?.topicById[weak.first.$2] != null ? () => topic(weak.first.$2) : null),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: StatCell(value: '$pakka', label: s.t('mistakes_pakka'), color: PX.easy)),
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
