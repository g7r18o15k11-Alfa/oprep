import 'package:oprep_style/plain.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';
import 'package:oprep_avatar/oprep_avatar.dart' show WarriorAvatar;

import '../audio/game_music.dart';
import '../audio/music_synth.dart';
import '../audio/sfx_synth.dart';
import '../core/hooks.dart';
import '../drill/drill.dart';
import '../drill/engine.dart';
import '../drill/match.dart';
import '../drill/numpad.dart';
import '../drill/pace.dart';
import '../drill/mcq_prefs.dart';
import '../drill/resume.dart';
import '../ui/common.dart';
import '../ui/confetti.dart';
import '../ui/env.dart';
import '../ui/fx.dart';
import '../ui/mcq_options.dart';
import '../ui/rough_panel.dart';
import '../ui/theme.dart';
import '../strings.dart';
import '../wordrain/rain_course.dart';
import 'drill_scenes.dart';
import 'drill_widgets.dart';
import 'monster_painter.dart';
import 'rule_book.dart';

/// Where an item's time limit comes from.
enum DrillTimerMode {
  /// Recall drill: short, tightening with the adaptive tier.
  fact,

  /// Exam-type MCQ: the exam's pace × qtype multiplier × speed level.
  exam,

  /// Word/answer rain: the falling time (8 s → 5 s, adapting ±10 %).
  fall,
}

/// One play configuration (shared by Fast-Fire, शब्द-बारिश, गणित-बारिश and game-mode practice).
class DrillPlayConfig {
  const DrillPlayConfig({
    required this.recordKey,
    required this.title,
    this.subtitle,
    this.skin = DrillSkin.rain,
    this.numpad = false,
    this.roundSize = DrillRules.roundSize,
    this.shields = DrillRules.shields,
    this.timer = DrillTimerMode.fact,
    this.speed = SpeedLevel.exam,
    this.fallLevel = 0,
    this.speedKey,
    this.stageResult,
    this.openNext,
    this.nextTitle,
    this.matchBoard = true,
    this.powerUps = true,
    this.lessons = const [],
    this.accent = AC.lime,
    this.speakOnCorrect = false,
    this.play,
    this.musicStyle,
    this.fixedSeconds,
    this.streakCoins,
    this.rainOnly = false,
    this.questionLang,
    this.mcqTools = false,
    this.marking,
    this.resumeFrom = const [],
    this.onAnswers,
    this.timing = false,
    this.timeChoice,
    this.timeMixed = false,
    this.quiet,
    this.fair = false,
  });

  /// 27 दिसं (निदेशक): घड़ी छात्र की पसंद की और खेल के बीच भी बदलने लायक। [timeChoice]: सेकंड, 0 = बिना घड़ी,
  /// null = हर प्रश्न का समय उसके विषय से ([timeMixed] = कई विषयों का सेट, तब "विषय अनुसार" बटन दिखे)
  final bool timing, timeMixed;
  final int? timeChoice;

  /// पूरा सेट गणित/तर्कशक्ति का हो तो वह विषय: संगीत पहले से बंद, पसंद अलग याद ([McqPrefs.musicOn])
  final String? quiet;

  /// चुनौती / लाइव मुक़ाबला: कैलकुलेटर नहीं, और रिकॉर्डिंग बंद होने या पन्ना बदलने से खेल नहीं रुकता
  final bool fair;

  /// खंड C (निदेशक, 20 दिसं): MCQ-सेटअप पर चुनी प्रश्न-भाषा ('hi' / 'en'); खेल की हिं/EN भाषा-स्थिति ([_qLang]) इसी से शुरू
  /// होती है — चलते MCQ का भाषा-बटन वही स्थिति बदलता है। null = ऐप की भाषा।
  final String? questionLang;

  /// फ़ोन-जाँच 3 (निदेशक, 20 दिसं), खंड B — MCQ-अभ्यास के औज़ार: नतीजे में हर प्रश्न का scroll-बॉक्स (प्रश्न, सही उत्तर,
  /// आपका उत्तर, सही/ग़लत, व्याख्या) · प्रश्न के नीचे [पिछला प्रश्न] [हिं|EN] [अगला प्रश्न]।
  final bool mcqTools;

  /// आयोग वाली मार्किंग; null = खेल वाले अंक (रफ़्तार + लड़ी)
  final McqMarking? marking;

  /// अधूरा MCQ फिर से: पहले हल हो चुके प्रश्न (गिनती/नतीजे में जुड़ते हैं; ऐप को दोबारा नहीं भेजे जाते)
  final List<(DrillItem, McqResumeEntry)> resumeFrom;

  /// हर उत्तर के बाद (पहला राउंड, "ग़लतियाँ सुधारें" नहीं) अब तक के उत्तर; [done] = राउंड पूरा (रिकॉर्ड मिटाएँ)
  final void Function(List<McqResumeEntry> answers, bool done)? onAnswers;

  /// दौर 2 (निदेशक, 20 दिसं): MCQ-अभ्यास में **हर बार एक ही लेआउट** — प्रश्न नीचे, विकल्प ऊपर से गिरते (रेन)।
  /// true = लंबे/कथन/सुमेलन वाले प्रश्न भी "स्थिर मैदान" या "जोड़ी-बोर्ड" में नहीं जाते (वाक्य-क्रम/नंबर-पैड वैसे ही)।
  final bool rainOnly;

  /// v0.3.9: coins the host pays for the n-th right answer in a row — shown on the 5/10-streak banner ("बोनस +10 ₵").
  /// null = the banner shows the game's streak points.
  final int Function(int streak)? streakCoins;

  /// v0.3.8 (निदेशक): हर प्रश्न का तय समय (MCQ-अभ्यास = 30 s) — परीक्षा-गति/रफ़्तार-स्तर नहीं। null = पुराना नियम।
  final double? fixedSeconds;

  /// v0.3.4: what the recording intro calls this game (default: the game's own name).
  final ArcadePlayInfo? play;

  /// v0.3.4: background-music style (default by skin).
  final MusicStyle? musicStyle;

  /// Records are stored under this key (`ff.<key>`).
  final String recordKey;
  final String title;
  final String? subtitle;

  /// Preferred skin (long/complex items still switch to the arena / match board).
  final DrillSkin skin;
  final bool numpad;

  /// Items per round (0 = until the rocket's clock runs out).
  final int roundSize;

  /// Shields inside one round (null = none).
  final int? shields;
  final DrillTimerMode timer;
  final SpeedLevel speed;

  /// Starting fall speed for rain levels (level index).
  final int fallLevel;

  /// v0.3.2: falling games remember the student's 🐢/सामान्य/⚡ choice under this game key (null = no chip).
  final String? speedKey;

  /// v0.3.2 stages: decides (and stores) what the finished round unlocks; null = not a stage game.
  final StageOutcome Function(DrillRun run)? stageResult;

  /// Opens the next stage/level ("अगला गेम →"; also called by itself after "लेवल अप!" on [StageOutcome.autoNext]).
  final void Function(BuildContext context)? openNext;

  /// e.g. "2.3" — shown in the level-up banner and on the button.
  final String? nextTitle;
  final bool matchBoard;
  final bool powerUps;

  /// Rule-book pages shown from the pause menu.
  final List<RainLesson> lessons;
  final Color accent;

  /// Speak `DrillItem.speak` (the full sentence) after a right answer, then "सही!".
  final bool speakOnCorrect;
}

/// Golden-test hooks: freeze one moment of play.
class DrillDebug {
  const DrillDebug({
    required this.item,
    this.phase = 'ask',
    this.t = 0.4,
    this.picked,
    this.typed = '',
    this.run,
    this.matchOrder,
    this.matchChecked = false,
    this.km = 0,
    this.escaped = 0,
    this.fxAt,
    this.placed = const [],
    this.stage,
    this.studyFirst,
  });
  final DrillItem item;

  /// Result screen (phase `over`): stage outcome ("अगला गेम", "लेवल अप!") and the "पहले ये याद कर लें" card.
  final StageOutcome? stage;
  final StudyFirst? studyFirst;

  /// Sentence-builder: tiles already placed (indexes into the shuffled tiles). Phase `hint`
  /// shows the 3-second "शब्द क्रम से चुनो" card.
  final List<int> placed;

  /// ask | right | wrong | over | paused | hint
  final String phase;
  final double t;
  final int? picked;
  final String typed;
  final DrillRun? run;
  final List<int>? matchOrder;
  final bool matchChecked;
  final double km;
  final int escaped;

  /// Draw a frozen particle burst here (relative 0..1 of the screen).
  final Alignment? fxAt;
}

enum _Phase { loading, ask, right, wrong, over }

/// The play core: one round of items in the chosen skin, with streaks, shields, power-ups,
/// the redemption round and the result card.
class DrillPlayPage extends StatefulWidget {
  const DrillPlayPage({super.key, required this.env, required this.source, required this.config, this.onRoundEnd, this.debug});
  final ArcadeEnv env;
  final DrillSource source;
  final DrillPlayConfig config;

  /// Called once per finished first-pass round (stars, unlocks…).
  final void Function(DrillRun run)? onRoundEnd;
  final DrillDebug? debug;

  @override
  State<DrillPlayPage> createState() => DrillPlayPageState();
}

class DrillPlayPageState extends State<DrillPlayPage> with TickerProviderStateMixin, WidgetsBindingObserver {
  ArcadeEnv get env => widget.env;
  DrillPlayConfig get cfg => widget.config;

  late DrillRun _run = _newRun();
  DrillRun? _mainRun;
  bool _redeeming = false;
  final List<DrillItem> _queue = [];
  DrillItem? _it;
  DrillSkin _skin = DrillSkin.rain;
  double _limit = 8;
  _Phase _phase = _Phase.loading;
  int? _picked;
  NumPadInput? _pad;
  MatchBoard? _board;
  List<bool>? _matchResults;
  int? _matchSel;
  final Set<int> _hidden = {};
  bool _frozen = false;
  bool _paused = false;

  /// 25 दिसं (निदेशक): MCQ के बीच का सवाल — 'leave' (वापस जाना) या 'finish' (जल्दी समाप्त करें); तब खेल रुका रहता है
  String? _ask;
  bool _ruleBook = false;
  String? _banner;
  String? _praise;
  int _bannerTier = 0;

  /// v0.3.9: 0 none · 1 "🔥 5 STREAK!" · 2 "⚡ 10 STREAK!" (big banner + voice; 10 adds confetti)
  int _big = 0;
  String _bigSub = '';
  int _confetti = 0;

  /// v0.3.9: bumps on every judged answer — a late timer of an old answer never advances a newer one
  int _seq = 0;
  int _wrongShake = 0;
  StageOutcome _stage = StageOutcome.stay;
  bool _levelUp = false;
  Timer? _autoNext;
  StudyFirst? _studyFirst;
  final Set<String> _decks = {};
  late RainSpeed _rainSpeed = cfg.speedKey == null ? RainSpeed.normal : FallRules.read(env.progress.best, cfg.speedKey!);
  late final FallSpeed _fall = FallSpeed.forLevel(cfg.fallLevel, speed: _rainSpeed);
  bool get _speedChip => cfg.timer == DrillTimerMode.fall && cfg.speedKey != null;

  /// Speed chip: remembered per game; applies from the next item (the current one keeps its limit).
  void _setSpeed(RainSpeed sp) {
    if (sp == _rainSpeed) return;
    setState(() => _rainSpeed = sp);
    _fall.rebase(sp, stage: cfg.fallLevel);
    FallRules.write(env.progress.best, cfg.speedKey!, sp);
    env.commit();
  }

  double _km = 0;
  int _rocketMs = DrillRules.rocketSeconds * 1000;
  Timer? _next;
  Timer? _rocketTimer;
  (bool, bool) _records = (false, false);
  int _masteredNow = 0;
  int _monsterKind = 0;
  bool _fetching = false;
  bool _exhausted = false;

  // ---- फ़ोन-जाँच 3, खंड B: हर हल किए प्रश्न का लेखा (पहला राउंड) — नतीजा-बॉक्स, "पिछला प्रश्न", अधूरा-MCQ रिकॉर्ड
  final List<_Logged> _log = [];

  /// "पिछला प्रश्न" से देखा जा रहा प्रश्न ([_log] का सूचकांक); null = खेल चल रहा है
  int? _peek;
  bool _seeded = false;

  /// राउंड पूरा होने के बाद ("फिर खेलें") रिकॉर्ड नहीं
  bool _logOff = false;
  final ScrollController _reviewScroll = ScrollController(), _fullScroll = ScrollController();
  final ScrollController _peekScroll = ScrollController();

  // ---- 27 दिसं (निदेशक): चुना समय, बीच में घड़ी बंद, रफ़ पैनल, रिकॉर्डिंग बंद होते ही रुकना

  /// null = विषय अनुसार, 0 = बिना घड़ी
  late int? _tChoice = widget.config.timeChoice;
  int? _tPrev;

  /// घड़ी बदलने से पहले इसी प्रश्न पर बीता समय
  int _carry = 0;

  /// बीच में घड़ी बंद की तो विकल्प यहीं ठहरें; null (और घड़ी बंद) = बीच में सजे हुए
  double? _holdT;

  /// बिना घड़ी में नापने के लिए (समय दर्ज होता रहता है)
  static const _openLimit = 3600.0;

  int _secsFor(DrillItem it) => _tChoice ?? McqPrefs.secondsFor(env.progress, it.subject);
  bool get _untimed => cfg.timing && _it != null && _it!.order == null && _secsFor(_it!) == 0;

  /// अंक और "तेज़ उत्तर" की कसौटी: घड़ी न हो तो विषय का मानक समय
  double get _allot => _untimed ? McqPrefs.standard(_it!.subject).toDouble() : _limit;

  /// रिकॉर्डिंग बंद / ऐप पीछे / कोई पन्ना ऊपर: छात्र के "आगे खेलें" तक रुका रहे
  bool _held = false;
  bool _heldByRec = false;
  bool _rough = false;
  final _rainKey = GlobalKey(), _handleKey = GlobalKey(), _fbKey = GlobalKey();
  final ScrollController _qScroll = ScrollController();

  /// "लंबा वीडियो" रिकॉर्डिंग: अगला प्रश्न केवल छूने पर
  bool get _manual => env.hooks.record.tutor?.value != null;

  void _setTime(int? v) {
    if (!cfg.timing || v == _tChoice) return;
    final live = _phase == _Phase.ask && _it != null && _it!.order == null;
    final was = _untimed;
    final running = _clock.isAnimating;
    final now = _clock.value;
    if (live) _carry = _ms;
    _clock.stop();
    setState(() {
      _tPrev = _tChoice;
      _tChoice = v;
      if (!live) return;
      _holdT = _untimed ? (was ? _holdT : now) : null;
      _limit = _limitFor(_it!);
      _clock.duration = Duration(milliseconds: (_limit * 1000).round());
      _clock.value = 0;
    });
    if (live && running) _clock.forward();
  }

  void _toggleClock() {
    if (_phase != _Phase.ask || _paused || _it == null) return;
    env.sfx(Sfx.tap);
    if (!_untimed) return _setTime(0);
    final back = _tPrev;
    _setTime(back == 0 || (back == null && (!cfg.timeMixed || McqPrefs.secondsFor(env.progress, _it!.subject) == 0)) ? McqPrefs.standard(_it!.subject) : back);
  }

  bool get _musicWant => env.soundOn && McqPrefs.musicOn(env.progress, cfg.quiet);

  /// बटन "चालू" तभी जब संगीत सच में बज रहा हो (या अभी शुरू हो रहा हो / खेल रुका हो)
  bool get _musicShown {
    final m = env.hooks.music;
    return m != null && _musicWant && m.enabled() && identical(m.owner, this) && (m.state.value == MusicState.on || m.state.value == MusicState.starting);
  }

  /// चाहा पर नहीं बजा: क्यों, एक बार साफ़ बताएँ
  MusicState _musicSaid = MusicState.off;
  String? _musicNote;
  Timer? _musicNoteT;
  void _onMusic() {
    if (!mounted) return;
    final v = env.hooks.music!.state.value;
    if (_musicWant && v != _musicSaid) {
      final k = switch (v) { MusicState.silent => 'mcqo.music_silent', MusicState.busy => 'mcqo.music_busy', MusicState.failed => 'mcqo.music_failed', _ => null };
      if (k != null) {
        // नीचे का SnackBar "अगला" और भाषा-बटन ढक देता था; इसलिए ऊपर की पतली पट्टी, जो छूना नहीं रोकती
        _musicNote = env.s.t(k);
        _musicNoteT?.cancel();
        _musicNoteT = Timer(const Duration(seconds: 3), () {
          if (mounted) setState(() => _musicNote = null);
        });
      }
    }
    _musicSaid = v;
    // stop() किसी पन्ने के हटते समय भी आता है
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }


  void _syncMusic({bool force = false}) {
    final m = env.hooks.music;
    if (m == null) return;
    if (_musicWant && _beforePlayDone && _phase != _Phase.over) {
      if (m.playing && identical(m.owner, this)) return;
      unawaited(m.start(_style, owner: this, force: force).then((_) {
        if (mounted && _paused) m.pause(owner: this);
      }));
    } else {
      m.stop(owner: this);
    }
  }

  void _toggleMusic() {
    final on = !_musicShown;
    if (on && !env.soundOn) env.toggleSound();
    McqPrefs.setMusic(env.progress, cfg.quiet, on);
    env.commit();
    if (on) env.hooks.onMusicOn?.call();
    _musicSaid = MusicState.off;
    setState(() => _syncMusic(force: on));
  }

  /// स्पीकर बंद = सब चुप: आवाज़ें, बोलता प्रश्न और संगीत
  void _toggleSound() {
    env.toggleSound();
    if (!env.soundOn) unawaited(env.hush());
    setState(_syncMusic);
  }

  /// रिकॉर्डिंग बंद हुई: उसी क्षण रुकें
  void _onFreeze() {
    if (!mounted || cfg.fair || _phase == _Phase.over || !_beforePlayDone) return;
    _hold(rec: true);
  }

  /// फ़ोन आया: वही नियम जो ऐप पीछे जाने पर
  void _onCall() {
    if (mounted && ArcadeCalls.on.value) didChangeAppLifecycleState(AppLifecycleState.paused);
  }

  void _hold({bool rec = false}) {
    _held = true;
    _heldByRec = _heldByRec || rec;
    _paused ? setState(() {}) : _pause();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused || !cfg.mcqTools || cfg.fair || widget.debug != null) return;
    if (_beforePlayDone && _phase != _Phase.over && !_paused) _hold();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // खेल के ऊपर कोई और पन्ना/खिड़की खुली (शेयर, सेटिंग, AI टीचर)
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (current || !cfg.mcqTools || cfg.fair || widget.debug != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _beforePlayDone && _phase != _Phase.over && !_paused && ModalRoute.of(context)?.isCurrent == false) _hold();
    });
  }

  // ---- रफ़ पैनल

  bool get _roughOk => cfg.mcqTools && env.hooks.rough != null && _pad == null && _skin == DrillSkin.rain;

  void _openRough() {
    if (_rough || _paused) return;
    setState(() => _rough = true);
    _syncExclude();
  }

  void _closeRough() {
    if (!_rough) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _rough = false);
    _syncExclude();
  }

  /// Android का किनारे वाला "वापस" इशारा हत्थे/पैनल पर न चले
  void _syncExclude() {
    final f = env.hooks.gestureExclude;
    if (f == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = (_rough ? _rainKey : _handleKey).currentContext?.findRenderObject();
      f(box is RenderBox && box.attached && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null);
    });
  }

  Widget _roughLayer() {
    final screen = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final rain = _rainKey.currentContext?.findRenderObject() as RenderBox?;
    final kb = MediaQuery.viewInsetsOf(context).bottom;
    var top = 96.0, bottom = 200.0;
    if (screen != null && rain != null && screen.hasSize && rain.hasSize) {
      top = rain.localToGlobal(Offset.zero, ancestor: screen).dy;
      bottom = screen.size.height - top - rain.size.height;
    }
    return Positioned(
      top: kb > 0 ? 4 : top,
      bottom: kb > 0 ? kb : math.max(0, bottom),
      right: 0,
      width: MediaQuery.sizeOf(context).width * .9,
      child: TweenAnimationBuilder<double>(
        key: const ValueKey('rough_layer'),
        tween: Tween(begin: _reduce ? 0 : 1, end: 0),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        builder: (_, v, child) => FractionalTranslation(translation: Offset(v, 0), child: child),
        child: RoughPanel(id: _it!.id, meta: env.hooks.roughMeta?.call(_it!) ?? {'subject': _it!.subject, 'question': _it!.id}, store: env.hooks.rough!, lang: env.lang, calculator: !cfg.fair, onClose: _closeRough),
      ),
    );
  }

  /// उत्तर के बाद व्याख्या अपने-आप सामने (जगह हो तो पूरी, नहीं तो शुरू से)
  void _showFeedback() {
    if (_skin != DrillSkin.rain) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _fbKey.currentContext;
      if (!mounted || c == null || !_qScroll.hasClients) return;
      final box = c.findRenderObject() as RenderBox?;
      if (box == null || box.size.height < 4) return;
      final whole = box.size.height <= _qScroll.position.viewportDimension;
      Scrollable.ensureVisible(
        c,
        duration: _reduce ? Duration.zero : const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        alignmentPolicy: whole ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd : ScrollPositionAlignmentPolicy.explicit,
      );
    });
  }

  /// पढ़ने के लिए उँगली लगी = अपने-आप अगला प्रश्न नहीं; छात्र ख़ुद "अगला" दबाए
  bool _onRead(ScrollNotification n) {
    if (n is ScrollStartNotification && n.dragDetails != null && _answered) {
      _next?.cancel();
      _seq++;
    }
    return false;
  }

  // sentence-builder (type b)
  List<String> _bTiles = const [];
  final List<int> _bPlaced = [];
  int _bWrongAt = -1;
  bool _hintOn = false;
  Timer? _hintTimer;
  DrillSkin? _lastSkin;
  late final AnimationController _hintAnim = AnimationController(vsync: this, duration: FeelTimings.builderHint, animationBehavior: AnimationBehavior.preserve);

  late final AnimationController _clock = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve);
  late final AnimationController _fx = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    animationBehavior: AnimationBehavior.preserve,
  );
  late final AnimationController _idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  /// v0.3.8 (निदेशक): MCQ के पीछे हल्की चलती पृष्ठभूमि (हल्के-इफ़ेक्ट / कम-हलचल में स्थिर)
  late final AnimationController _bg = AnimationController(vsync: this, duration: const Duration(seconds: 12));
  late final FxController _fxc = FxController(lite: env.hooks.liteEffects);
  final _stackKey = GlobalKey();

  bool get _reduce => env.reduceMotion || (widget.debug == null && MediaQuery.maybeDisableAnimationsOf(context) == true);
  bool get _rocket => cfg.skin == DrillSkin.rocket;
  bool get _wave => cfg.skin == DrillSkin.wave;

  DrillRun _newRun() => DrillRun(roundSize: _rocketish ? 0 : cfg.roundSize, shields: _rocketish ? null : cfg.shields);
  bool get _rocketish => widget.config.skin == DrillSkin.rocket;

  @override
  void initState() {
    super.initState();
    _fxc.attach(this);
    _clock.addStatusListener((st) {
      if (st == AnimationStatus.completed && _phase == _Phase.ask) _timeout();
    });
    final d = widget.debug;
    if (d != null) {
      _setupDebug(d);
      return;
    }
    env.hooks.music?.state.addListener(_onMusic);
    if (!env.reduceMotion) _idle.repeat();
    if (!env.reduceMotion && !env.hooks.liteEffects) _bg.repeat();
    env.hooks.record.pauseRequests?.addListener(_hostPause);
    env.hooks.record.freeze?.addListener(_onFreeze);
    ArcadeCalls.on.addListener(_onCall);
    WidgetsBinding.instance.addObserver(this);
    _clock.addListener(_tickMusic);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  // ------------------------------------------------------------------ v0.3.4 recording + music

  ArcadePlayInfo get _info =>
      cfg.play ??
      ArcadePlayInfo(gameId: env.gameId, titleHi: const ArcadeStrings('hi').t('g.${env.gameId}'), titleEn: const ArcadeStrings('en').t('g.${env.gameId}'));

  MusicStyle get _style =>
      cfg.musicStyle ??
      switch (cfg.skin) {
        DrillSkin.rocket || DrillSkin.wave => MusicStyle.chase,
        DrillSkin.builder || DrillSkin.arena || DrillSkin.match => MusicStyle.puzzle,
        _ => cfg.numpad ? MusicStyle.chase : MusicStyle.race,
      };

  bool _beforePlayDone = false;

  /// The host's recorder bar asked to pause / resume → the game follows (timers, falling options).
  void _hostPause() {
    final want = env.hooks.record.pauseRequests?.value ?? false;
    if (!mounted) return;
    if (want && !_paused) {
      _pause(fromHost: true);
    } else if (!want && _paused && !_held && _ask == null) {
      _resume(fromHost: true);
    }
  }

  int _musicLevel = 0;
  void _tickMusic() {
    final m = env.hooks.music;
    if (m == null || _phase != _Phase.ask) return;
    final l = GameMusic.levelFor(streak: _run.streak, timeUsed: _clock.value);
    if (l != _musicLevel) {
      _musicLevel = l;
      m.setIntensity(l);
    }
  }

  void _musicFor(int level) {
    _musicLevel = level;
    env.hooks.music?.setIntensity(level);
  }

  void _setupDebug(DrillDebug d) {
    if (d.run != null) _run = d.run!;
    if (d.stage != null) {
      _stage = d.stage!;
      _levelUp = d.stage == StageOutcome.autoNext;
    }
    _studyFirst = d.studyFirst;
    _km = d.km;
    _run.shieldsLeft = (_run.shieldsLeft ?? 0) - d.escaped;
    _present(d.item, start: false);
    _clock.value = d.t;
    if (_pad != null) {
      for (final ch in d.typed.split('')) {
        if (ch.isNotEmpty) _pad!.type(int.parse(ch));
      }
    }
    if (d.matchOrder != null && _board != null) {
      _board!.order
        ..clear()
        ..addAll(d.matchOrder!);
      if (d.matchChecked) _matchResults = _board!.check();
    }
    _picked = d.picked;
    _phase = switch (d.phase) {
      'right' => _Phase.right,
      'wrong' => _Phase.wrong,
      'over' => _Phase.over,
      _ => _Phase.ask,
    };
    _paused = d.phase == 'paused';
    if (_skin == DrillSkin.builder) {
      _bPlaced
        ..clear()
        ..addAll(d.placed);
      _hintOn = d.phase == 'hint';
      if (_hintOn) _hintAnim.value = 0.55;
      if (d.phase == 'wrong') {
        final spec = d.item.order!;
        final words = [for (final i in _bPlaced) _bTiles[i]];
        _bWrongAt = spec.firstWrong(words);
      }
    }
    if (_phase == _Phase.right) {
      _fx.value = 1;
      final st = _run.streak;
      if (st >= 2) {
        _banner = env.s.f('ff.streak', {'n': st, 'b': DrillRules.streakBonus(st)});
        _praise = env.s.t(DrillRules.praiseKey(st));
        _bannerTier = DrillRules.effectTier(st);
      }
    }
    if (d.fxAt != null) {
      _fxc.frozen = const Duration(milliseconds: 260);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final box = _stackKey.currentContext?.findRenderObject() as RenderBox?;
        if (box == null || !mounted) return;
        final p = d.fxAt!.alongSize(box.size);
        _fxc.burst(p, AC.lime, big: true, seed: 4);
        _fxc.pop(p + const Offset(0, -30), '+${cfg.marking != null ? McqMarking.fmt(cfg.marking!.right) : DrillRules.points(elapsedSec: 2, limitSec: _limit) + DrillRules.streakBonus(_run.streak)}', AC.yellow);
        _fxc.frozen = const Duration(milliseconds: 270);
        _fxc.now = _fxc.frozen!;
        setState(() {});
      });
    }
  }

  @override
  void dispose() {
    env.hooks.record.pauseRequests?.removeListener(_hostPause);
    env.hooks.record.freeze?.removeListener(_onFreeze);
    ArcadeCalls.on.removeListener(_onCall);
    WidgetsBinding.instance.removeObserver(this);
    env.hooks.gestureExclude?.call(null);
    _qScroll.dispose();
    // F1: केवल अपना संगीत (देर से आया dispose नए खेल का संगीत न काटे); start चल रहा हो तब भी native तक जाता है
    env.hooks.music?.state.removeListener(_onMusic);
    env.hooks.music?.stop(owner: this);
    unawaited(env.hush());
    if (widget.debug == null) env.hooks.record.onPlayLeave?.call();
    _next?.cancel();
    _rocketTimer?.cancel();
    _musicNoteT?.cancel();
    _clock.dispose();
    _fx.dispose();
    _idle.dispose();
    _bg.dispose();
    _hintTimer?.cancel();
    _autoNext?.cancel();
    _hintAnim.dispose();
    _fxc.dispose();
    _reviewScroll.dispose();
    _fullScroll.dispose();
    _rvFilter.dispose();
    _rvOpen.dispose();
    _peekScroll.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ flow

  Future<void> _start() async {
    // v0.3.4: popup / customise sheet / consent / intro — before the first item (the round has not begun yet)
    final before = env.hooks.record.beforePlay;
    if (before != null) {
      try {
        await before(context, _info);
      } catch (_) {}
      if (!mounted) return;
    }
    _beforePlayDone = true;
    // v0.3.7: the recording sheet's "कितने प्रश्न? 10 · 20 · कस्टम" — this round only, never more than the set
    final want = env.hooks.record.questionCount?.value;
    final max = _info.maxCount;
    if (want != null && max != null && max > 0 && !_rocketish && !_redeeming && _run.answered == 0) {
      _run = DrillRun(roundSize: want.clamp(1, max), shields: cfg.shields);
    }
    // "लंबा वीडियो" में घड़ी पहले से बंद (शिक्षक चाहे तो चालू)
    if (cfg.timing && env.hooks.record.tutor?.value == false) _tChoice = 0;
    _seedResume();
    _syncMusic();
    _musicLevel = 0;
    // the host may have paused while the intro ran
    if (env.hooks.record.pauseRequests?.value == true && !_paused) _pause(fromHost: true);
    if (_rocket) {
      _rocketTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
        if (_paused || _phase == _Phase.over || !mounted) return;
        setState(() => _rocketMs -= 250);
        if (_rocketMs <= 0) _endRound();
      });
    }
    await _advance();
  }

  Future<void> _fetch() async {
    if (_fetching || _exhausted) return;
    _fetching = true;
    try {
      final tier = _run.inEasyFinish ? 1 : _run.tier.tier;
      final got = await widget.source.items(count: 4, lang: env.lang, rnd: env.rnd, tier: tier);
      final ok = got.where((i) => i.isValid && (!cfg.numpad || i.numericAnswer != null)).toList();
      if (ok.isEmpty) _exhausted = true;
      _queue.addAll(ok);
    } catch (_) {
      _exhausted = true;
    }
    _fetching = false;
  }

  Future<void> _advance() async {
    if (!mounted) return;
    // पिछले प्रश्न की आवाज़ (🔊 प्रश्न सुनें / सही वाक्य) अगले प्रश्न पर न चलती रहे
    unawaited(env.hush());
    if (_run.over || (_rocket && _rocketMs <= 0)) {
      _endRound();
      return;
    }
    if (_queue.isEmpty && !_redeeming) await _fetch();
    if (!mounted) return;
    if (_queue.isEmpty) {
      _endRound();
      return;
    }
    final it = _queue.removeAt(0);
    if (!_redeeming && _queue.length < 2) unawaited(_fetch());
    setState(() => _present(it));
  }

  double _limitFor(DrillItem it) {
    if (it.order != null) {
      // per-word time scaled by the fall speed (15 s = 1×), never less than the fall time itself
      return math.max(
        _fall.seconds,
        (it.order!.tiles.length * FeelTimings.builderPerWord + FeelTimings.builderBase) * (_fall.seconds / FallRules.baseFor(RainSpeed.normal)),
      );
    }
    if (cfg.timing) {
      final n = _secsFor(it);
      return n == 0 ? _openLimit : n.toDouble();
    }
    if (cfg.fixedSeconds != null && it.kind == DrillKind.exam) return cfg.fixedSeconds!;
    final pace = env.hooks.examPace;
    if (it.kind == DrillKind.exam && pace != null) {
      return DrillTiming.examSeconds(pace, qtype: it.qtype, speed: cfg.speed, times: env.hooks.qtypeTimes);
    }
    return switch (cfg.timer) {
      DrillTimerMode.fall => _fall.seconds + (cfg.numpad ? 2 : 0),
      _ => DrillTiming.factSeconds(1 + (_run.tier.tier - 1) * 3, numpad: cfg.numpad),
    };
  }

  // ------------------------------------------------------------------ v0.3.7 question language (हिं / EN)

  /// The language the student switched to in this game (null = the app's language).
  late String? _qLang = widget.config.questionLang;

  DrillItem _inLang(DrillItem it) {
    final want = _qLang;
    if (want == null || it.lang == null || it.lang == want || it.alt == null) return it;
    return it.alt!() ?? it;
  }

  String get _itLang => _it?.lang ?? env.lang;

  void _switchLang() {
    final it = _it;
    final other = it?.alt?.call();
    if (it == null || other == null) return;
    unawaited(env.hush());
    setState(() {
      _qLang = other.lang;
      _it = other;
      if (_skin == DrillSkin.match && other.match != null && _phase == _Phase.ask) {
        _board = MatchBoard(other.match!, rnd: env.rnd);
        _matchResults = null;
        _matchSel = null;
      }
    });
  }

  /// हर नए प्रश्न पर बढ़ता है: प्रश्न-डिब्बा सबसे ऊपर से शुरू हो (पिछले प्रश्न का खिसकाव न बचे)
  int _shown = 0;

  void _present(DrillItem item, {bool start = true}) {
    _shown++;
    final it = _inLang(item);
    _it = it;
    if (it.deckId != null) _decks.add(it.deckId!);
    _skin = cfg.numpad ? cfg.skin : DrillRules.skinFor(it, cfg.skin, matchBoard: cfg.matchBoard, rainOnly: cfg.rainOnly);
    if (_skin == DrillSkin.match && cfg.skin != DrillSkin.rain && cfg.skin != DrillSkin.arena) _skin = DrillSkin.match;
    _limit = _limitFor(it);
    _carry = 0;
    _holdT = null;
    if (start && widget.debug == null) _syncExclude();
    _picked = null;
    _hidden.clear();
    _frozen = false;
    _pad = cfg.numpad ? NumPadInput(it.numericAnswer ?? 0) : null;
    _board = _skin == DrillSkin.match ? MatchBoard(it.match!, rnd: env.rnd) : null;
    _matchResults = null;
    _matchSel = null;
    _phase = _Phase.ask;
    _monsterKind = (_run.answered + (_redeeming ? 1 : 0)) % 3;
    if (start && widget.debug == null) _musicFor(GameMusic.levelFor(streak: _run.streak, timeUsed: 0));
    _fx.value = 0;
    _clock.duration = Duration(milliseconds: (_limit * 1000).round());
    var hint = false;
    if (_skin == DrillSkin.builder) {
      final spec = it.order!;
      _bTiles = [...spec.tiles];
      for (var k = 0; k < 20; k++) {
        _bTiles.shuffle(env.rnd);
        if (!spec.accepts(_bTiles)) break;
      }
      _bPlaced.clear();
      _bWrongAt = -1;
      // the 3-second "शब्द क्रम से चुनो" card before every type-b round
      hint = _lastSkin != DrillSkin.builder || _run.answered == 0;
    }
    _lastSkin = _skin;
    if (hint) {
      _hintOn = true;
      _clock.value = 0;
      if (start) {
        _hintAnim.forward(from: 0);
        _hintTimer?.cancel();
        _hintTimer = Timer(FeelTimings.builderHint, _endHint);
      }
      return;
    }
    if (start && !_paused) {
      _clock.forward(from: 0);
    } else {
      _clock.value = 0;
    }
  }

  void _endHint() {
    if (!mounted || !_hintOn) return;
    setState(() => _hintOn = false);
    if (!_paused) _clock.forward(from: 0);
  }

  // ------------------------------------------------------------------ sentence builder

  void _placeTile(int k, [Offset? at]) {
    if (_phase != _Phase.ask || _paused || _hintOn || _bPlaced.contains(k)) return;
    env.sfx(Sfx.tap);
    setState(() => _bPlaced.add(k));
    if (_bPlaced.length == _bTiles.length) {
      final words = [for (final i in _bPlaced) _bTiles[i]];
      final spec = _it!.order!;
      final ok = spec.accepts(words);
      if (!ok) _bWrongAt = spec.firstWrong(words);
      _judge(ok ? _it!.correctIndex : -1, at: at, typed: spec.display(words));
    }
  }

  void _unplace(int slot) {
    if (_phase != _Phase.ask || _paused || slot >= _bPlaced.length) return;
    env.sfx(Sfx.tap);
    setState(() => _bPlaced.removeAt(slot));
  }

  int get _ms => _carry + (_clock.value * _limit * 1000).round();

  void _timeout() {
    if (_phase != _Phase.ask) return;
    if (_untimed) {
      _carry = _ms;
      _clock.forward(from: 0);
      return;
    }
    if (_skin == DrillSkin.match) {
      _checkMatch(timedOut: true);
      return;
    }
    _judge(null);
  }

  void _tap(int k, [Offset? at]) {
    if (_phase != _Phase.ask || _paused) return;
    _judge(k, at: at);
  }

  void _digit(int d) {
    if (_phase != _Phase.ask || _paused || _pad == null) return;
    env.sfx(Sfx.tap);
    final st = _pad!.type(d);
    setState(() {});
    if (st == NumPadStatus.correct) _judge(_it!.correctIndex, at: null, typed: _pad!.typed);
    if (st == NumPadStatus.wrong) _judge(-1, typed: _pad!.typed);
  }

  Offset? _local(Offset? global) {
    if (global == null) return null;
    final box = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    return box?.globalToLocal(global);
  }

  void _judge(int? k, {Offset? at, String? typed}) {
    final it = _it!;
    _clock.stop();
    if (env.speaking.value != null) unawaited(env.hush());
    final ms = _ms;
    final ok = k != null && k == it.correctIndex;
    final a = _run.submit(item: it, isCorrect: ok, ms: ms, allottedSec: _allot, chosenIndex: k == null || k < 0 ? null : k, skinUsed: _skin, attempted: typed != null);
    _report(it, ok, ms, chosen: typed ?? (k == null || k < 0 ? null : it.options[k]));
    _logAnswer(it, k == null || k < 0 ? null : k, typed, ok, ms);
    if (cfg.timer == DrillTimerMode.fall) _fall.record(ok);
    if (ok && _speedChip && _rainSpeed == RainSpeed.fast) _run.score += FallRules.fastBonus;
    setState(() {
      _picked = k;
      _phase = ok ? _Phase.right : _Phase.wrong;
    });
    _showFeedback();
    if (ok) {
      _reward(a, _local(at));
    } else {
      _miss(a);
    }
  }

  void _report(DrillItem it, bool ok, int ms, {String? chosen, int? pairsRight, int? pairsTotal}) {
    env.hooks.onQuestionResult?.call(_run.results.last);
    if (ok) {
      env.correct++;
    } else {
      env.wrong++;
      if (!_redeeming) env.mistake(it, chosen: chosen, ms: ms);
    }
    if (MasteryRules.record(env.progress, it.id, correct: ok, fast: MasteryRules.isFast(ms, _allot))) {
      _masteredNow++;
      env.hooks.onMastered?.call(
        ArcadeMastered(gameId: env.gameId, itemId: it.id, prompt: it.prompt, answer: it.answer, subject: it.subject, deckId: it.deckId, ref: it.ref),
      );
    }
  }

  void _reward(DrillAnswer a, Offset? at) {
    final tier = DrillRules.effectTier(a.streak);
    final seq = ++_seq;
    // v0.3.9 (निदेशक): सही = चमकीली "डिंग", हर लगातार सही पर एक सुर ऊँची (+7 तक); पड़ाव पर ऊपर से बड़ी धुन
    _ding(a.streak, a.milestone);
    if (DrillRules.claps(a.streak)) env.sfx(Sfx.clap);
    _big = a.streak == 10 ? 2 : (a.streak == 5 ? 1 : 0);
    if (_big > 0) {
      final coins = cfg.streakCoins?.call(a.streak) ?? 0;
      final b = coins > 0 ? '$coins ${env.s.t('ff.coinUnit')}' : (cfg.marking != null ? null : '${a.bonus} ${env.s.t('ff.ptUnit')}');
      _bigSub = b == null ? env.s.t(_big == 2 ? 'ff.big10Sub0' : 'ff.big5Sub0') : env.s.f(_big == 2 ? 'ff.big10Sub' : 'ff.big5Sub', {'b': b});
      if (_big == 2) _confetti++;
    }
    if (_wave) env.sfx(Sfx.orb);
    if (_rocket) {
      env.sfx(Sfx.boost);
      _km += 5 + a.streak.clamp(0, 10).toDouble();
    }
    final box = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final size = box?.size ?? const Size(360, 640);
    final p = at ?? Offset(size.width / 2, size.height * (_wave ? 0.32 : 0.42));
    _fxc.burst(p, const [AC.lime, AC.yellow, AC.orange, AC.pink, AC.purple][tier], big: a.milestone, seed: _run.answered);
    _fxc.pop(p + const Offset(0, -26), '+${cfg.marking != null ? McqMarking.fmt(cfg.marking!.right) : a.total}', AC.yellow);
    _praise = env.s.t(DrillRules.praiseKey(a.streak));
    _banner = a.streak >= 2 ? (cfg.marking != null ? env.s.f('ff.streakN', {'n': a.streak}) : env.s.f('ff.streak', {'n': a.streak, 'b': a.bonus})) : null;
    _bannerTier = tier;
    _fx.forward(from: 0);
    final it = _it!;
    // v0.3.9: व्याख्या हो तो हरे डिब्बे में पढ़ने का समय; 5/10 की लड़ी पर बैनर + आवाज़ का समय ("अगला सवाल ▶" से तुरंत आगे)
    final hasWhy = (it.explanation ?? '').trim().isNotEmpty;
    final wait = _big == 2 ? 2200 : (_big == 1 ? 1600 : (hasWhy ? 1900 + (cfg.mcqTools ? ((it.explanation!.length - 120) * 14).clamp(0, 4000) : 0) : FeelTimings.nextAfterCorrect.inMilliseconds));
    final waits = <Future<void>>[Future<void>.delayed(Duration(milliseconds: wait))];
    if (_big > 0) {
      final line = env.s.t(_big == 2 ? 'ff.big10Say' : 'ff.big5Say');
      waits.add(env.say(line, speechLang(env.lang)).timeout(const Duration(seconds: 4), onTimeout: () {}));
    }
    if (cfg.speakOnCorrect && it.speak != null && env.hooks.speak != null && env.soundOn) {
      waits.add(
        () async {
          await env.say(it.speak!, it.speakLang ?? speechLang(it.lang ?? env.lang));
          if (!mounted || _phase != _Phase.right || _it != it) return;
          await env.say(env.s.t('ff.spokenCorrect'), speechLang(env.lang));
        }().timeout(const Duration(seconds: 7), onTimeout: () {}),
      );
    }
    Future.wait(waits).then((_) {
      if (!mounted || _phase != _Phase.right || seq != _seq || _manual) return;
      _goNext();
    });
  }

  /// v0.3.9: right-answer sound — bright ding, +1 semitone per answer in a row (cap +7); milestone adds the big jingle
  /// a moment later (effects no longer take audio focus, so both are heard). Heavy haptic on milestones.
  void _ding(int streak, bool milestone) {
    if (env.soundOn) env.hooks.music?.duck(450);
    env.sfx(dingFor(streak));
    if (milestone) {
      Future<void>.delayed(const Duration(milliseconds: 170), () {
        if (mounted) env.sfx(Sfx.jingleBig);
      });
    }
    if (env.haptics) milestone ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact();
  }

  /// v0.3.9: "अगला सवाल ▶" — व्याख्या पढ़ ली, तुरंत आगे
  void _nextNow() {
    if (!_answered || _paused) return;
    _next?.cancel();
    _seq++;
    unawaited(env.hush());
    _goNext();
  }

  void _miss(DrillAnswer a) {
    _seq++;
    _big = 0;
    env.buzz();
    _musicFor(0);
    _banner = null;
    _praise = null;
    _wrongShake++;
    _fx.forward(from: 0);
    if (_manual) return;
    final n = _it!.explanation?.length ?? 0;
    // व्याख्या अब पूरी दिखती है: लंबी हो तो पढ़ने का समय भी ज़्यादा
    final extra = (n > 60 ? 900 : 0) + (cfg.mcqTools ? ((n - 120) * 18).clamp(0, 6000) : 0);
    _next = Timer(FeelTimings.nextAfterWrong + Duration(milliseconds: extra), _goNext);
  }

  void _goNext() {
    if (!mounted || _paused || _peek != null) return;
    _advance();
  }

  // ------------------------------------------------------------------ फ़ोन-जाँच 3, खंड B: लेखा · पिछला/अगला · अधूरा MCQ

  /// अधूरा MCQ "आगे करें": पहले के उत्तर गिनती/नतीजे में (एक ही बार; अंक/लड़ी नए सिरे से — पुराने उत्तर पर अंक नहीं)
  void _seedResume() {
    if (_seeded || cfg.resumeFrom.isEmpty || _redeeming || _run.answered > 0) return;
    _seeded = true;
    for (final (it, e) in cfg.resumeFrom) {
      final k = e.chosen == null ? null : _indexOfText(it, e.chosen!);
      _run.submit(item: it, isCorrect: e.ok, ms: 0, allottedSec: _limitFor(it), chosenIndex: k, attempted: e.chosen != null);
      _log.add(_Logged(it, k, k == null ? e.chosen : null, e.ok, e.ms));
    }
    _run
      ..score = 0
      ..streak = 0
      ..bestStreak = 0
      ..totalMs = 0
      ..examAnswered = 0
      ..examMs = 0
      ..examAllottedSec = 0;
  }

  int? _indexOfText(DrillItem it, String text) {
    var k = it.options.indexOf(text);
    if (k < 0) k = it.alt?.call()?.options.indexOf(text) ?? -1;
    return k < 0 ? null : k;
  }

  void _logAnswer(DrillItem it, int? chosen, String? typed, bool ok, int ms) {
    if (_redeeming || _logOff) return;
    _log.add(_Logged(it, chosen, typed, ok, ms));
    _emitLog(done: false);
  }

  void _emitLog({required bool done}) {
    final f = cfg.onAnswers;
    if (f == null || widget.debug != null) return;
    f([
      for (final l in _log)
        McqResumeEntry(id: l.item.id, chosen: l.typed ?? (l.chosen == null || l.chosen! >= l.item.options.length ? null : l.item.options[l.chosen!]), ok: l.ok, ms: l.ms),
    ], done);
  }

  /// "अगला प्रश्न": उत्तर हो चुका = तुरंत आगे; अभी उत्तर नहीं = छोड़ें (समय-ख़त्म जैसा, नतीजे में "छोड़ा") और आगे
  void _navNext() {
    if (_paused || _phase == _Phase.over || _hintOn || _it == null || _peek != null) return;
    if (_phase == _Phase.ask) {
      if (_skin == DrillSkin.match) {
        _checkMatch(timedOut: true);
      } else {
        _judge(null);
      }
    }
    _nextNow();
  }

  /// "पिछला प्रश्न": खेल रुकता है (घड़ी, अपने-आप आगे जाना), पिछला हल किया प्रश्न अपने उत्तर और सही उत्तर के साथ
  void _openPeek(int k) {
    if (_log.isEmpty || _phase == _Phase.over || _paused) return;
    _clock.stop();
    _next?.cancel();
    _hintTimer?.cancel();
    unawaited(env.hush());
    setState(() => _peek = k.clamp(0, _log.length - 1));
    if (_peekScroll.hasClients) _peekScroll.jumpTo(0);
  }

  void _peekTo(int k) {
    if (k >= _log.length) {
      _closePeek();
      return;
    }
    setState(() => _peek = math.max(0, k));
    if (_peekScroll.hasClients) _peekScroll.jumpTo(0);
  }

  /// खेल पर लौटें: बिना उत्तर वाला प्रश्न = घड़ी वहीं से चले; उत्तर हो चुका = "अगला प्रश्न" दबाने तक वहीं
  void _closePeek() {
    if (_peek == null) return;
    setState(() => _peek = null);
    if (_paused) return;
    if (_hintOn) {
      _hintTimer = Timer(const Duration(milliseconds: 900), _endHint);
    } else if (_phase == _Phase.ask && !_frozen) {
      _clock.forward();
    }
  }

  // ------------------------------------------------------------------ match

  void _swap(int a, int b) {
    if (_phase != _Phase.ask || _board == null) return;
    env.sfx(Sfx.snap);
    setState(() {
      _board!.swap(a, b);
      _matchSel = null;
    });
  }

  void _select(int slot) {
    if (_phase != _Phase.ask) return;
    if (_matchSel == null) {
      setState(() => _matchSel = slot);
    } else if (_matchSel == slot) {
      setState(() => _matchSel = null);
    } else {
      _swap(_matchSel!, slot);
    }
  }

  void _checkMatch({bool timedOut = false}) {
    if (_phase != _Phase.ask || _board == null) return;
    final it = _it!;
    _clock.stop();
    if (env.speaking.value != null) unawaited(env.hush());
    final ms = _ms;
    final res = _board!.check();
    final right = res.where((r) => r).length;
    final ok = !timedOut && right == res.length;
    final a = _run.submit(item: it, isCorrect: ok, ms: ms, allottedSec: _allot, matchRight: right, matchTotal: res.length, skinUsed: DrillSkin.match, attempted: !timedOut);
    _report(it, ok, ms, chosen: timedOut ? null : '$right/${res.length}', pairsRight: right, pairsTotal: res.length);
    _logAnswer(it, null, timedOut ? null : '$right/${res.length}', ok, ms);
    env.sfx(Sfx.snap);
    setState(() {
      _matchResults = res;
      _phase = ok ? _Phase.right : _Phase.wrong;
    });
    _showFeedback();
    if (ok) {
      _reward(a, null);
    } else {
      env.buzz();
      _banner = null;
      // the correct pairs slide into place so the student sees the answer
      _next = Timer(const Duration(milliseconds: 900), () {
        if (!mounted) return;
        setState(() {
          final solved = _board!.solvedOrder;
          _board!.order
            ..clear()
            ..addAll(solved);
          _matchResults = List.filled(res.length, true);
        });
        if (!_manual) _next = Timer(const Duration(milliseconds: 2200), _goNext);
      });
    }
  }

  // ------------------------------------------------------------------ power-ups

  Future<void> _usePowerUp(PowerUp p) async {
    if (_phase != _Phase.ask || !_run.canUsePowerUp()) return;
    final ok = await (env.hooks.onUsePowerUp?.call(p) ?? Future.value(false));
    if (!ok || !mounted || _phase != _Phase.ask) return;
    setState(() {
      _run.powerUpsUsed++;
      switch (p) {
        case PowerUp.fiftyFifty:
          if (_it!.order != null) return;
          final wrong = [
            for (var i = 0; i < _it!.options.length; i++)
              if (i != _it!.correctIndex) i,
          ]..shuffle(env.rnd);
          _hidden.addAll(wrong.take(math.min(2, wrong.length - 1)));
        case PowerUp.timeFreeze:
          _frozen = true;
          _clock.stop();
        case PowerUp.comboShield:
          _run.comboShieldArmed = true;
      }
    });
    env.sfx(Sfx.orb);
  }

  // ------------------------------------------------------------------ round end

  void _endRound() {
    if (_phase == _Phase.over) return;
    _clock.stop();
    _next?.cancel();
    _rocketTimer?.cancel();
    env.hooks.music?.stop(owner: this);
    final hadBest = (env.progress.best[cfg.marking != null ? DrillRecords.percentKey(cfg.recordKey) : DrillRecords.scoreKey(cfg.recordKey)] ?? 0) > 0;
    if (!_redeeming) {
      if (cfg.marking case final m?) _run.score = m.total(_run).round();
      _records = DrillRecords.save(env.progress, cfg.recordKey, _run, percent: cfg.marking != null);
      env.score = math.max(env.score, _run.score);
      env.commit();
      widget.onRoundEnd?.call(_run);
      _mainRun = _run;
      if (!_logOff) {
        _emitLog(done: true);
        _logOff = true;
      }
      // "पहले ये याद कर लें" — weak round from an Essential Kit deck (or a maths generator with a matching deck)
      final q = StudyFirstQuery(sourceId: widget.source.id, deckIds: {..._decks}, accuracy: _run.accuracy, timeouts: _run.timeouts, answered: _run.answered);
      env.hooks.onRoundEnd?.call(q);
      _studyFirst = StudyFirstRules.weak(_run) ? env.hooks.studyFirst?.call(q) : null;
      // stages: unlock / auto level-up
      _stage = cfg.stageResult?.call(_run) ?? StageOutcome.stay;
      if (_stage == StageOutcome.autoNext && cfg.openNext != null) {
        _levelUp = true;
        _autoNext = Timer(const Duration(milliseconds: 1800), () {
          if (mounted && _levelUp) cfg.openNext!(context);
        });
      }
    } else {
      env.commit();
    }
    env.sfx(_run.accuracy >= 0.8 ? Sfx.fanfare : Sfx.clap);
    setState(() => _phase = _Phase.over);
    if (!_redeeming && widget.debug == null) {
      env.hooks.record.onPlayEnd?.call(
        ArcadePlaySummary(
          info: _info,
          points: _run.score,
          correct: _run.correct,
          answered: _run.answered,
          seconds: (_run.totalMs / 1000).round(),
          bestStreak: _run.bestStreak,
          newBest: hadBest && _records.$1,
          levelUp: _stage != StageOutcome.stay,
        ),
      );
    }
  }

  void _redeem() {
    final mistakes = [...?_mainRun?.mistakes];
    if (mistakes.isEmpty) return;
    _redeeming = true;
    _queue
      ..clear()
      ..addAll(mistakes);
    setState(() => _run = DrillRun(roundSize: mistakes.length, shields: null, redemption: true));
    _advance();
  }

  void _replay() {
    _autoNext?.cancel();
    _levelUp = false;
    _redeeming = false;
    _mainRun = null;
    _queue.clear();
    _exhausted = false;
    _km = 0;
    _rocketMs = DrillRules.rocketSeconds * 1000;
    _masteredNow = 0;
    setState(() => _run = _newRun());
    _start();
  }

  void _pause({bool fromHost = false}) {
    if (_phase == _Phase.over || _paused) return;
    _clock.stop();
    _hintTimer?.cancel();
    env.clock.pause();
    env.hooks.music?.pause(owner: this);
    unawaited(env.hush());
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _paused = true);
    if (!fromHost) env.hooks.record.onGamePause?.call(true);
  }

  void _resume({bool fromHost = false}) {
    if (!_paused) return;
    _held = false;
    _heldByRec = false;
    env.clock.start();
    env.hooks.music?.resume(owner: this);
    if (!fromHost) env.hooks.record.onGamePause?.call(false);
    if (!_beforePlayDone) {
      setState(() {
        _paused = false;
        _ruleBook = false;
      });
      return;
    }
    setState(() {
      _paused = false;
      _ruleBook = false;
    });
    if (_peek != null) return; // "पिछला प्रश्न" खुला है: घड़ी वहाँ से लौटने पर
    if (_hintOn) {
      _hintTimer?.cancel();
      _hintTimer = Timer(const Duration(milliseconds: 1200), _endHint);
    } else if (_phase == _Phase.ask && !_frozen) {
      _clock.forward();
    } else if ((_phase == _Phase.right || _phase == _Phase.wrong) && !_manual) {
      _next?.cancel();
      _next = Timer(const Duration(milliseconds: 600), _goNext);
    }
  }

  void _onBack() {
    if (_ask != null) return _askNo();
    if (_ruleBook) return setState(() => _ruleBook = false);
    if (_rough) return _closeRough();
    if (_peek != null) return _closePeek();
    _askFor('leave');
  }

  void _askFor(String what) {
    if (_phase == _Phase.over || _ask != null || (what == 'finish' && _log.isEmpty)) return;
    _pause();
    setState(() => _ask = what);
  }

  void _askNo() {
    setState(() => _ask = null);
    _resume();
  }

  void _askYes() {
    final leave = _ask == 'leave';
    _ask = null;
    if (leave) {
      Navigator.of(context).pop(); // उत्तर हर प्रश्न पर लिखे जा चुके हैं (_emitLog); अगली बार "आगे करें"
    } else {
      _resume();
      _endRound(); // अब तक के उत्तरों का नतीजा; बाकी प्रश्न ग़लत नहीं गिने जाते
    }
  }

  Widget _askCard() {
    final s = env.s;
    final leave = _ask == 'leave';
    final n = _log.length;
    final total = _run.roundSize;
    final left = total > n ? total - n : 0;
    final body = leave
        ? (n == 0 ? s.t('mrb.leaveB0') : (cfg.onAnswers != null ? s.f('mrb.leaveB', {'n': n}) : s.t('mrb.leaveBx')))
        : s.f('mrb.finishB', {'n': n, 'm': left});
    return ColoredBox(
      key: ValueKey('mcq_ask_$_ask'),
      color: const Duo(0xD90B0E14, 0xD90B0E14, 0xD9FFFFFF),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Panel(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(leave ? Icons.help_rounded : Icons.flag_rounded, color: AC.gold, size: 44),
                const SizedBox(height: 6),
                Text(s.t(leave ? 'mrb.leaveT' : 'mrb.finishT'), textAlign: TextAlign.center, style: h2),
                const SizedBox(height: 6),
                Text(body, textAlign: TextAlign.center, style: small.copyWith(color: AC.text, fontSize: 14.5, height: 1.4)),
                const SizedBox(height: 14),
                PillButton(key: const ValueKey('mcq_ask_no'), label: s.t('mrb.stay'), icon: Icons.play_arrow_rounded, onTap: _askNo),
                const SizedBox(height: 8),
                GhostButton(
                  key: const ValueKey('mcq_ask_yes'),
                  label: s.t(leave ? 'mrb.leaveYes' : 'mrb.finishYes'),
                  icon: leave ? Icons.logout_rounded : Icons.flag_rounded,
                  color: leave ? AC.red : AC.green,
                  onTap: _askYes,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // MCQ के बीच से सीधे बाहर नहीं: पहले पूछें (उत्तर न खोएँ)
      canPop: !cfg.mcqTools || _phase == _Phase.over || widget.debug != null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        backgroundColor: AC.page,
        resizeToAvoidBottomInset: !cfg.mcqTools, // रफ़ में टाइप करते समय पैनल ख़ुद ऊपर खिसकता है
        body: SafeArea(
          child: Stack(
            key: _stackKey,
            children: [
              Column(
                children: [
                  _hud(),
                  _subHud(),
                  Expanded(
                    child: _it == null ? const Center(child: CircularProgressIndicator(color: AC.lime)) : _body(),
                  ),
                ],
              ),
              Positioned.fill(
                child: IgnorePointer(child: CustomPaint(painter: FxPainter(_fxc))),
              ),
              if (_big > 0 && _phase == _Phase.right)
                Positioned(
                  top: 120,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(child: Center(child: BigStreakBanner(key: ValueKey('big_streak_$_big'), title: env.s.t(_big == 2 ? 'ff.big10' : 'ff.big5'), sub: _bigSub, big: _big == 2, still: _reduce))),
                ),
              if (_big == 2 && _phase == _Phase.right && !_reduce)
                Positioned.fill(child: IgnorePointer(child: ConfettiBurst(key: ValueKey('streak_confetti_$_confetti'), trigger: _confetti, autoPlay: true, origin: const Alignment(0, -0.4)))),
              if (_banner != null && _phase == _Phase.right && _big == 0)
                Positioned(
                  top: 88,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: StreakBanner(text: _banner!, praise: _praise, tier: _bannerTier),
                    ),
                  ),
                ),
              if (_musicNote != null && _phase != _Phase.over)
                Positioned(
                  key: const ValueKey('mcq_music_note'),
                  top: 48,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Container(
                      height: 28,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      alignment: Alignment.center,
                      color: const Duo(0xFF3A2A05, 0xFFFFE9B0, 0xFFE6EEFA),
                      child: FittedBox(fit: BoxFit.scaleDown, child: Text(_musicNote!, maxLines: 1, style: small.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: const Duo(0xFFFFE08A, 0xFF5A3D00, 0xFF1457B8)))),
                    ),
                  ),
                ),
              if (_rough && _roughOk && _it != null && _phase != _Phase.over) _roughLayer(),
              if (_peek != null && _phase != _Phase.over) Positioned.fill(child: _peekView()),
              if (_paused) Positioned.fill(child: _ask == null ? _pauseCard() : _askCard()),
              if (_phase == _Phase.over) Positioned.fill(child: _result()),
            ],
          ),
        ),
      ),
    );
  }

  static const _hudIcon = Size(36, 36);

  Widget _hud() {
    final s = env.s;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 0),
      child: Row(
        children: [
          RoundIcon(icon: Icons.close_rounded, label: s.t(cfg.mcqTools ? 'mrb.leaveYes' : 'btn.exit'), bg: Colors.transparent, size: _hudIcon, onTap: () => Navigator.of(context).maybePop()),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (cfg.mcqTools)
                  // लंबा टॉपिक-नाम दो पंक्ति में (पट्टी की ऊँचाई वही)
                  MediaQuery.withNoTextScaling(
                    child: Text(_redeeming ? s.t('ff.redeemTitle') : cfg.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: h3.copyWith(fontSize: 14, height: 1.15).pg),
                  )
                else
                  Text(_redeeming ? s.t('ff.redeemTitle') : cfg.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: h3.pg),
                if (cfg.subtitle != null && !_redeeming && !cfg.mcqTools)
                  Text(
                    cfg.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tiny.copyWith(color: cfg.accent).pg,
                  ),
              ],
            ),
          ),
          if (cfg.marking case final m?)
            // आयोग वाले अंक: "14/20" (मिले, कटौती घटाकर / पूरे राउंड के)
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(s.t('mrb.marks'), style: tiny.copyWith(color: AC.muted.pg, fontWeight: FontWeight.w800, height: 1)),
                Text(
                  _run.roundSize > 0 ? '${McqMarking.fmt(m.total(_run))}/${McqMarking.fmt(_run.roundSize * m.right)}' : McqMarking.fmt(m.total(_run)),
                  key: const ValueKey('mcq_marks'),
                  semanticsLabel: '${s.t('ff.res.points')} ${McqMarking.fmt(m.total(_run))}',
                  style: numStyle(17, color: AC.yellow.pg).copyWith(height: 1.1),
                ),
              ],
            )
          else
          TweenAnimationBuilder<double>(
            tween: Tween(end: _run.score.toDouble()),
            duration: const Duration(milliseconds: 260),
            builder: (_, v, _) => Text('${v.round()}', style: numStyle(20, color: AC.yellow).pg),
          ),
          if (_speedChip) ...[const SizedBox(width: 4), _speedPill()],
          if (_it?.alt != null && !_navShown) ...[const SizedBox(width: 4), _langPill()],
          // MCQ: ⭐ और संगीत भी इसी एक पंक्ति में (निदेशक, 28 दिसं: ऊपर कम ऊँचा, सटा हुआ)
          if (cfg.mcqTools && env.hooks.favorites != null && _it != null) _favBtn(_it!),
          SoundButton(on: env.soundOn, onToggle: _toggleSound, labelOn: s.t('sound.on'), labelOff: s.t('sound.off'), size: _hudIcon),
          if (cfg.mcqTools && env.hooks.music != null) _musicBtn(),
          RoundIcon(icon: Icons.pause_rounded, label: s.t('paused'), bg: Colors.transparent, size: _hudIcon, onTap: _pause),
        ],
      ),
    );
  }

  /// v0.3.7: हिं | EN — the question (and its options) in the other language, from now on in this game
  Widget _langPill() {
    final cur = _itLang;
    Widget seg(String code, String label) {
      final on = cur == code;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: ShapeDecoration(color: on ? const Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8) : Colors.transparent, shape: const SlantBorder(slant: 5)),
        child: Text(label, style: tiny.copyWith(fontSize: 12.5, fontWeight: FontWeight.w800, color: on ? const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF) : AC.text, height: 1.1)),
      );
    }

    return Semantics(
      button: true,
      label: env.s.t('dq.lang'),
      excludeSemantics: true,
      child: OpGesture(
        key: const ValueKey('dq_lang'),
        onTap: _switchLang,
        child: Container(
          constraints: const BoxConstraints(minHeight: 34),
          padding: const EdgeInsets.all(3),
          decoration: ShapeDecoration(
            color: const Duo(0xFF1A2130, 0xFFF4EBD3, 0xFFF3F6FA),
            shape: SlantBorder(slant: 7, side: BorderSide(color: AC.gold.withValues(alpha: 0.8), width: 1.3)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [seg('hi', 'हिंदी'), seg('en', 'English')]),
        ),
      ),
    );
  }

  /// HUD chip: tap = next speed (🐢 → सामान्य → ⚡ → 🐢)
  Widget _speedPill() {
    final s = env.s;
    final c = speedColor(_rainSpeed);
    return Semantics(
      button: true,
      label: '${s.t('rs.title')}: ${s.t('rs.${_rainSpeed.name}')}',
      excludeSemantics: true,
      child: OpGesture(
        key: const ValueKey('rs_chip'),
        onTap: () => _setSpeed(RainSpeed.values[(_rainSpeed.index + 1) % 3]),
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: ShapeDecoration(
            color: G.soft(c, 0.16),
            shape: SlantBorder(slant: 7, side: BorderSide(color: c.withValues(alpha: 0.7))),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(speedIcon(_rainSpeed), size: 15, color: c),
              const SizedBox(width: 3),
              Text(
                s.t('rs.${_rainSpeed.name}'),
                style: tiny.copyWith(color: c, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _subHud() {
    final s = env.s;
    final pu = cfg.powerUps && !_redeeming ? env.hooks.powerUps.entries.where((e) => e.value > 0).toList() : const <MapEntry<PowerUp, int>>[];
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 1, 12, cfg.mcqTools ? 4 : 6),
      child: Column(
        children: [
          Row(
            children: [
              if (_rocket) ...[
                Icon(Icons.timer_rounded, size: 18, color: Plain.on ? Plain.green : AC.teal.pg),
                const SizedBox(width: 4),
                Text('${(_rocketMs / 1000).ceil()}', style: numStyle(15, color: Plain.on ? Plain.green : AC.teal.pg)),
                const SizedBox(width: 8),
                Expanded(
                  child: RoundBar(value: _rocketMs / (DrillRules.rocketSeconds * 1000), color: Plain.on ? Plain.green : AC.teal),
                ),
              ] else
                Expanded(
                  child: RoundBar(value: _run.progress, color: _redeeming ? AC.orange : cfg.accent),
                ),
              const SizedBox(width: 10),
              if (_run.hasShields && !_redeeming)
                for (var i = 0; i < (cfg.shields ?? 0); i++)
                  Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: Icon(
                      _wave ? Icons.favorite_rounded : Icons.shield_rounded,
                      size: 18,
                      color: i < (_run.shieldsLeft ?? 0) ? (_wave ? AC.red : (Plain.on ? Plain.green : AC.teal)).pg : AC.line,
                    ),
                  ),
              if (_run.streak >= 2) ...[
                const SizedBox(width: 8),
                Icon(Icons.local_fire_department_rounded, size: 18, color: AC.orange.pg),
                Text('${_run.streak}', style: numStyle(14, color: AC.orange.pg)),
              ],
              if (!cfg.mcqTools && env.hooks.music != null) _musicBtn(),
            ],
          ),
          if (pu.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                for (final e in pu)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: PressButton(
                      onDown: _phase == _Phase.ask && _run.canUsePowerUp() ? () => _usePowerUp(e.key) : null,
                      color: AC.purpleBg,
                      border: AC.purple.withValues(alpha: 0.7),
                      radius: 12,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      semanticsLabel: s.t('pu.${e.key.name}'),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            switch (e.key) {
                              PowerUp.fiftyFifty => Icons.filter_2_rounded,
                              PowerUp.timeFreeze => Icons.ac_unit_rounded,
                              PowerUp.comboShield => Icons.security_rounded,
                            },
                            size: 16,
                            color: AC.purple,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            e.key == PowerUp.fiftyFifty ? '50:50 ×${e.value}' : '×${e.value}',
                            style: tiny.copyWith(color: AC.text, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ),
                const Spacer(),
                Text('${_run.powerUpsUsed}/${DrillRules.maxPowerUpsPerRound}', style: tiny.pg),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// ऊपर की पतली पंक्ति का छोटा बटन (दिखने में 20 का आइकन, छूने का क्षेत्र 38)
  Widget _miniBtn(Key key, IconData icon, String label, Color color, VoidCallback onTap, {bool onCard = false}) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: InkWell(
      key: key,
      customBorder: const SlantBorder(slant: 6),
      onTap: onTap,
      child: SizedBox(width: 36, height: 36, child: Icon(icon, size: 22, color: onCard ? color : color.pg)),
    ),
  );

  Widget _musicBtn() => _miniBtn(
    const ValueKey('game_music'),
    _musicShown ? Icons.music_note_rounded : Icons.music_off_rounded,
    '${env.s.t('mcqo.music')}: ${env.s.t(_musicShown ? 'mcqo.on' : 'mcqo.mOff')}',
    _musicShown ? AC.gold : AC.muted,
    _toggleMusic,
  );

  Widget _favBtn(DrillItem it, {Key key = const ValueKey('mcq_fav'), bool onCard = false}) {
    final fav = env.hooks.favorites!;
    final on = fav.isFav(it);
    return _miniBtn(key, on ? Icons.star_rounded : Icons.star_outline_rounded, env.s.t(on ? 'fav.del' : 'fav.add'), on ? AC.gold : AC.muted, () {
      env.sfx(Sfx.tap);
      fav.toggle(it);
      setState(() {});
      _rvOpen.value = {..._rvOpen.value};
    }, onCard: onCard);
  }

  Widget _body() => switch (_skin) {
    DrillSkin.arena => _arena(),
    DrillSkin.match => _match(),
    DrillSkin.wave => _waveBody(),
    DrillSkin.rocket => _rocketBody(),
    DrillSkin.rain => _rain(),
    DrillSkin.builder => _builderBody(),
  };

  // ---------------- shared bits ----------------

  bool get _answered => _phase == _Phase.right || _phase == _Phase.wrong;

  /// Time chip at the start of each exam question: "सुमेलन: 2 मि 6 से".
  Widget? _timeChip() {
    final it = _it!;
    // v0.3.8: तय 30 s वाले MCQ में प्रकार-वार समय का chip नहीं (सेकंड पट्टी में दिखते हैं)
    if (it.kind != DrillKind.exam || env.hooks.examPace == null || cfg.fixedSeconds != null) return null;
    final s = env.s;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: AC.blue.withValues(alpha: 0.5))), color: AC.blueBg),
      child: Text(
        '${s.t('qt.${it.qtype}')}: ${DrillTiming.format(_limit, env.lang)}',
        style: tiny.copyWith(color: AC.blue, fontWeight: FontWeight.w800),
      ),
    );
  }

  Widget _speakBtn() {
    if (env.hooks.speak == null) return const SizedBox.shrink();
    final it = _it!;
    final id = 'q:${it.id}';
    // वही बटन दोबारा = तुरंत चुप; बोलते समय आइकन बदला हुआ
    return ValueListenableBuilder<String?>(
      valueListenable: env.speaking,
      builder: (_, now, _) => RoundIcon(
        key: const ValueKey('mcq_speak'),
        icon: now == id ? Icons.stop_circle_rounded : Icons.volume_up_rounded,
        label: env.s.t(now == id ? 'ff.speakStop' : 'ff.speakQ'),
        color: now == id ? AC.orange : AC.teal,
        bg: Colors.transparent,
        onCard: true,
        onTap: () => env.toggleSay(id, it.prompt.replaceAll('____', _itLang == 'en' ? 'blank' : 'रिक्त स्थान'), it.speakLang ?? speechLang(_itLang)),
      ),
    );
  }

  /// v0.3.7 (निदेशक): गोल घड़ी की जगह आड़ी पट्टी
  Widget _timer() {
    final bar = AnimatedBuilder(
      animation: _clock,
      builder: (_, _) {
        final left = ((1 - _clock.value) * _limit).ceil();
        return TimerBar(fraction: 1 - _clock.value, secondsLeft: left, semanticsLabel: cfg.timing ? null : env.s.f('dq.time', {'n': left}));
      },
    );
    if (!cfg.timing || _it?.order != null) return bar;
    // छूने पर घड़ी बंद / चालू (तिरछी रेखा = यह बटन है)
    final off = _untimed;
    return Semantics(
      button: true,
      label: off ? env.s.t('mcqo.timerOff') : env.s.f('mcqo.timerOn', {'n': ((1 - _clock.value) * _limit).ceil()}),
      excludeSemantics: true,
      child: OpGesture(
        key: const ValueKey('mcq_clock'),
        behavior: HitTestBehavior.opaque,
        onTap: _toggleClock,
        child: SizedBox(
          height: Plain.h(44),
          child: Center(
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: ShapeDecoration(color: AC.card2, shape: SlantBorder(slant: 7, side: BorderSide(color: (off ? AC.muted : AC.teal).withValues(alpha: .7)))),
              child: off
                  ? FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.timer_off_rounded, size: 17, color: AC.muted),
                        const SizedBox(width: 4),
                        Text(env.s.t('mcqo.clockOff'), maxLines: 1, style: small.copyWith(color: AC.text, fontWeight: FontWeight.w800, height: 1.1)),
                      ]),
                    )
                  : Center(child: bar),
            ),
          ),
        ),
      ),
    );
  }

  /// v0.3.7: "प्रश्न 3 / 10" सुनहरी पट्टी (round with a size only)
  Widget? _qStrip() {
    final total = _run.roundSize;
    if (total <= 0 || _rocket) return null;
    final n = (_answered || _phase == _Phase.over ? _run.answered : _run.answered + 1).clamp(1, total);
    // v0.4: बड़ी तिरछी सुनहरी पट्टी + सिर्फ़ इसी पर चमक; हर नए प्रश्न पर एक बार प्रवेश
    return QuestionBand(env.s.f('dq.n', {'a': n, 'b': total}), key: const ValueKey('dq_strip'), still: _reduce || env.hooks.liteEffects);
  }

  /// Feedback line under the question (rule / explanation on a wrong answer; redemption shows the rule first).
  Widget _feedback() {
    final it = _it!;
    final s = env.s;
    // मिलान-प्रश्न: सही जोड़ियाँ आमने-सामने की तालिका में (कोड "A-3, B-1" की जगह)
    final pairs = _answered ? _pairs(it, _itLang, _picked) : null;
    if (_phase == _Phase.wrong) {
      final timeout = _picked == null && _pad == null && _matchResults == null && !(_skin == DrillSkin.builder && _bPlaced.length == _bTiles.length);
      final rule = it.rule ?? it.explanation;
      // v0.3.9 (निदेशक): व्याख्या अपने अलग डिब्बे में — ग़लत पर लाल पट्टी + सही उत्तर, नीचे हरा "व्याख्या ▸"
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Container(
          key: const ValueKey('dq_explain_wrong'),
          decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: AC.red.withValues(alpha: 0.55))), color: const Duo(0xFF1A1012, 0xFFF1E9EB, 0xFFE6EEFA)),
          clipBehavior: Clip.antiAlias,
          // बाईं लाल पट्टी; IntrinsicHeight नहीं (भीतर की तालिका चौड़ाई नापकर बनती है)
          child: DecoratedBox(
            decoration: const BoxDecoration(border: Border(left: BorderSide(color: AC.red, width: 4))),
            child: Padding(
                    padding: const EdgeInsets.fromLTRB(13, 6, 6, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // सही उत्तर + "अगला सवाल ▶" एक ही पंक्ति में (छोटे फ़ोन 320×640 पर भी जगह बचे)
                        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                          Expanded(
                            child: Text(
                              pairs != null ? s.t(timeout ? 'ff.timeout' : 'mrb.wrong') : '${timeout ? '${s.t('ff.timeout')} · ' : ''}${s.f('ff.rightAnswer', {'a': it.answer})}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: small.copyWith(color: pairs != null ? AC.red : AC.green, fontWeight: FontWeight.w800),
                            ),
                          ),
                          if (!_navShown) ...[const SizedBox(width: 6), _nextBtn()],
                        ]),
                        if (pairs != null) ...[const SizedBox(height: 3), pairs],
                        if (rule != null) ...[
                          const SizedBox(height: 2),
                          _whyText(rule, AC.green, lines: pairs != null || (_skin == DrillSkin.rain && _pad == null) ? null : (MediaQuery.sizeOf(context).height < 700 ? 2 : 4)),
                        ],
                      ],
                    ),
                  ),
          ),
        ),
      );
    }
    if (_phase == _Phase.right && (pairs != null || (it.explanation ?? '').trim().isNotEmpty) && !cfg.speakOnCorrect) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Container(
          key: const ValueKey('dq_explain'),
          padding: const EdgeInsets.fromLTRB(9, 6, 6, 6),
          decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: AC.green, width: 1.6)), color: AC.greenBg,
            
            
            shadows: [OpGlow(color: AC.green.withValues(alpha: 0.18), blurRadius: 10, spreadRadius: -2)]),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (pairs != null) ...[pairs, const SizedBox(height: 4)],
              if ((it.explanation ?? '').trim().isNotEmpty) _whyText(it.explanation!, AC.green, lines: pairs != null || (_skin == DrillSkin.rain && _pad == null) ? null : 4),
              if (!_navShown) _nextBtn(),
            ],
          ),
        ),
      );
    }
    if (_redeeming && _phase == _Phase.ask && (it.rule ?? it.explanation) != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          '${s.t('ff.ruleLabel')}: ${it.rule ?? it.explanation}',
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: tiny.copyWith(color: AC.orange, fontWeight: FontWeight.w700),
        ),
      );
    }
    if (_phase == _Phase.right && cfg.speakOnCorrect) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.record_voice_over_rounded, size: 16, color: AC.green),
            const SizedBox(width: 6),
            Text(
              s.t('ff.spokenCorrect'),
              style: small.copyWith(color: AC.green, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }

  /// उत्तर के बाद मिलान-प्रश्न की सही जोड़ियाँ (ऐप का अपना ढाँचा); मिलान-प्रश्न न हो तो null
  Widget? _pairs(DrillItem it, String lang, int? chosen) => env.hooks.answerBuilder?.call(context, it, lang, chosen);

  /// कूट-विकल्प ("A-3, B-1 …") बराबर खानों में; साधारण विकल्प पर null
  Widget? _coded(DrillItem it, int i, String lang, Color color, double size) => env.hooks.optionBuilder?.call(context, it, i, lang, color, size);

  /// "व्याख्या ▸ …"
  Widget _whyText(String text, Color c, {int? lines = 4}) => Text.rich(
    TextSpan(
      children: [
        TextSpan(text: '${env.s.t('ff.explain')} ▸ ', style: small.copyWith(color: c, fontWeight: FontWeight.w900)),
        TextSpan(text: text, style: small.copyWith(color: AC.text, fontWeight: FontWeight.w600, height: 1.35)),
      ],
    ),
    maxLines: lines,
    overflow: lines == null ? null : TextOverflow.ellipsis,
  );

  /// छोटा "अगला सवाल ▶" (48 का tap-क्षेत्र, दिखने में पतला)
  Widget _nextBtn() => Align(
    alignment: Alignment.centerRight,
    child: Semantics(
      button: true,
      label: env.s.t('ff.nextQ'),
      excludeSemantics: true,
      child: OpGesture(
        key: const ValueKey('dq_next'),
        behavior: HitTestBehavior.opaque,
        onTap: _nextNow,
        child: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: ShapeDecoration(shape: ChamferShape(cut: 6), gradient: const OpLinear(colors: [Duo(0xFFFFE08A, 0xFFFFE08A, 0xFF1457B8), Duo(0xFFFFC23A, 0xFFFFC23A, 0xFF1457B8)])),
            // ▶ आइकन से (अक्षर कई फ़ोन पर इमोजी बन जाता है)
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: Text(env.s.t('ff.nextQ'), maxLines: 1, overflow: TextOverflow.ellipsis, style: small.copyWith(color: const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF), fontWeight: FontWeight.w900, height: 1.1))),
                const Icon(Icons.play_arrow_rounded, size: 17, color: Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF)),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  // ---------------- फ़ोन-जाँच 3, खंड B: [पिछला प्रश्न] [हिं|EN] [अगला प्रश्न] · पिछला प्रश्न देखना · नतीजा-बॉक्स ----------------

  /// प्रश्न के नीचे की पंक्ति (MCQ-अभ्यास, रेन, नंबर-पैड नहीं)
  bool get _navShown => cfg.mcqTools && _skin == DrillSkin.rain && _pad == null;

  Widget _navRow() {
    final s = env.s;
    return Padding(
      key: const ValueKey('mcq_nav'),
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(
            flex: 10,
            child: _navBtn(
              const ValueKey('mcq_prev'),
              s.t('mrb.prevS'),
              Icons.chevron_left_rounded,
              lead: true,
              onTap: _log.isEmpty || _paused ? null : () => _openPeek(_log.length - 1),
            ),
          ),
          if (_it?.alt != null) ...[const SizedBox(width: 4), _langPill()],
          const SizedBox(width: 4),
          Expanded(
            flex: 16,
            child: _navBtn(const ValueKey('mcq_finish'), s.t('mrb.finish'), Icons.flag_rounded,
                lead: true, tone: AC.green, onTap: _log.isEmpty || _paused || _phase == _Phase.over ? null : () => _askFor('finish')),
          ),
          const SizedBox(width: 4),
          Expanded(
            flex: 10,
            child: _navBtn(const ValueKey('mcq_next'), s.t('mrb.nextS'), Icons.chevron_right_rounded, gold: true, onTap: _phase == _Phase.over ? null : _navNext),
          ),
        ],
      ),
    );
  }

  /// पतला तिरछा बटन (दिखने में 34, छूने का क्षेत्र 40); [gold] = मुख्य (अगला), बाक़ी नीली रेखा
  Widget _navBtn(Key key, String label, IconData icon, {bool lead = false, bool gold = false, Color tone = AC.blue, VoidCallback? onTap}) {
    final on = onTap != null;
    final fg = gold ? const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF) : (on ? AC.text : AC.muted);
    final ic = Icon(icon, size: 18, color: fg);
    final txt = Text(label, maxLines: 1, style: small.copyWith(fontSize: 13, fontWeight: FontWeight.w900, color: fg, height: 1.1));
    return Semantics(
      button: true,
      enabled: on,
      label: label,
      excludeSemantics: true,
      child: OpGesture(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: Plain.h(40),
          child: Center(
            child: Opacity(
              opacity: on ? 1 : 0.45,
              child: Container(
                height: 34,
                padding: EdgeInsets.only(left: lead ? 4 : 10, right: lead ? 10 : 4),
                decoration: ShapeDecoration(
                  gradient: gold ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFFFFE08A, 0xFFFFE08A, 0xFF1457B8), Duo(0xFFFFC23A, 0xFFFFC23A, 0xFF1457B8)]) : null,
                  color: gold ? null : const Duo(0xFF16233A, 0xFFF4EBD3, 0xFFF3F6FA),
                  shape: SlantBorder(slant: 8, side: gold ? BorderSide.none : BorderSide(color: tone.withValues(alpha: 0.7), width: 1.3)),
                  shadows: gold ? const [OpGlow(color: Duo(0xFF6B4A0C, 0xFF6B4A0C, 0xFF1457B8), offset: Offset(0, 2.5))] : null,
                ),
                child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: lead ? [ic, const SizedBox(width: 2), txt] : [txt, const SizedBox(width: 2), ic])),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// "पिछला प्रश्न" का पन्ना: प्रश्न · विकल्प (सही हरा, आपका ग़लत लाल) · व्याख्या · [पिछला] [अगला / खेल पर लौटें]
  Widget _peekView() {
    final s = env.s;
    final k = _peek!.clamp(0, _log.length - 1);
    final l = _log[k];
    final it = _inLang(l.item);
    final total = _run.roundSize > 0 ? _run.roundSize : _log.length;
    final last = k >= _log.length - 1;
    return Material(
      key: const ValueKey('mcq_peek'),
      color: AC.page,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 2, 10, 0),
            child: Row(
              children: [
                RoundIcon(icon: Icons.close_rounded, label: s.t('mrb.back'), bg: Colors.transparent, onTap: _closePeek),
                Expanded(child: QuestionBand(s.f('mrb.peek', {'a': k + 1, 'b': total}), still: true)),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: _peekScroll,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  env.hooks.questionBuilder?.call(context, it, it.lang ?? env.lang) ??
                      codeText(it.hasBlank ? it.displayPrompt : it.prompt, reasoning: isReasoning(it.subject), style: h3.copyWith(fontSize: 17, height: 1.42)),
                  const SizedBox(height: 10),
                  for (var i = 0; i < it.options.length; i++) _peekOption(it, i, l),
                  if (l.typed != null && l.chosen == null) ...[
                    const SizedBox(height: 4),
                    Text('${s.t('mrb.yours')}: ${l.typed}', style: small.copyWith(color: l.ok ? AC.green : AC.red, fontWeight: FontWeight.w800)),
                  ],
                  if (l.chosen == null && l.typed == null) ...[
                    const SizedBox(height: 4),
                    Text('${s.t('mrb.yours')}: ${s.t('mrb.none')}', style: small.copyWith(color: AC.muted, fontWeight: FontWeight.w800)),
                  ],
                  if (_pairs(it, it.lang ?? env.lang, l.chosen) case final t?) ...[const SizedBox(height: 6), t],
                  if ((it.explanation ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.fromLTRB(9, 6, 9, 6),
                      decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: AC.green.withValues(alpha: 0.7))), color: AC.greenBg),
                      child: _whyText(it.explanation!, AC.green, lines: null),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _navBtn(const ValueKey('peek_prev'), s.t('mrb.prev'), Icons.chevron_left_rounded, lead: true, onTap: k == 0 ? null : () => _peekTo(k - 1)),
                    ),
                  ),
                  if (l.item.alt != null) ...[const SizedBox(width: 6), _langPill(), const SizedBox(width: 6)],
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _navBtn(
                        const ValueKey('peek_next'),
                        last ? s.t('mrb.back') : s.t('mrb.next'),
                        Icons.chevron_right_rounded,
                        gold: true,
                        onTap: () => _peekTo(k + 1),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _peekOption(DrillItem it, int i, _Logged l) {
    final right = i == it.correctIndex;
    final mine = l.chosen == i;
    final c = right ? AC.green : (mine ? AC.red : AC.line);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 7, 10, 7),
        decoration: ShapeDecoration(
          color: right ? const Duo(0xFF14532D, 0xFFC5F1D7, 0xFFE6F4EB) : (mine ? const Duo(0xFF5B1E24, 0xFFEDC9CD, 0xFFFDEBEA) : const Duo(0xFF161B26, 0xFFFFFDF6, 0xFFFFFFFF)),
          shape: SlantBorder(slant: 8, side: BorderSide(color: c, width: right || mine ? 1.6 : 1)),
        ),
        child: Row(
          children: [
            Text('${String.fromCharCode(65 + i)}.', style: numStyle(13, color: right ? AC.green : (mine ? AC.red : AC.muted))),
            const SizedBox(width: 8),
            Expanded(child: _coded(it, i, it.lang ?? env.lang, AC.text, 15) ?? codeText(it.options[i], reasoning: isReasoning(it.subject), style: body.copyWith(fontSize: 15, fontWeight: FontWeight.w700, height: 1.3))),
            if (right) const Icon(Icons.check_rounded, size: 18, color: AC.green) else if (mine) const Icon(Icons.close_rounded, size: 18, color: AC.red),
          ],
        ),
      ),
    );
  }

  /// नतीजे की सूची का फ़िल्टर (आधे पन्ने और पूरे पन्ने में एक ही): 0 सब · 1 केवल ग़लत · 2 छोड़े
  final _rvFilter = ValueNotifier<int>(0);

  /// खुली पंक्तियाँ (पूरी व्याख्या, मेरा नोट, जुड़े तथ्य); बंद = व्याख्या की एक पंक्ति
  final _rvOpen = ValueNotifier<Set<int>>(const {});

  int _stdMs(_Logged l) => McqPrefs.standard(l.item.subject) * 1000;
  bool _slow(_Logged l) => l.ms > _stdMs(l);

  bool _skipped(_Logged l) => !l.ok && l.chosen == null && l.typed == null;

  List<int> _rvIdx(int f) => [
    for (var i = 0; i < _log.length; i++)
      if (switch (f) { 0 => true, 1 => !_log[i].ok && !_skipped(_log[i]), 2 => _skipped(_log[i]), _ => _slow(_log[i]) }) i,
  ];

  /// "सब 10 · केवल ग़लत 4 · छोड़े 1" और दाईं ओर [trailing]
  Widget _rvBar({Widget? trailing}) {
    final s = env.s;
    return ValueListenableBuilder<int>(
      valueListenable: _rvFilter,
      builder: (_, f, _) => Row(
        children: [
          Expanded(
            // जगह कम हो तो तीनों एक बराबर छोटे हों, कोई छिपे नहीं
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (k, label) in [(0, 'mrb.fAll'), (1, 'mrb.fWrong'), (2, 'mrb.fSkip'), (3, 'mrb.fSlow')])
                  if (k < 2 || _rvIdx(k).isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: _resBtn(ValueKey('mcq_filter_$k'), s.f(label, {'n': _rvIdx(k).length}), null, gold: f == k, small32: true, tone: AC.gold, onTap: () => _rvFilter.value = k),
                    ),
              ],
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  /// "कुल समय 7 मि 12 से · औसत 43 से"
  Widget? _tookLine({bool onPage = false}) {
    final t = [for (final l in _log) if (l.ms > 0) l.ms];
    if (t.isEmpty) return null;
    final sum = t.fold<int>(0, (a, b) => a + b);
    String f(double ms) => DrillTiming.format((ms / 1000).roundToDouble(), env.lang);
    return Row(key: const ValueKey('mcq_took'), children: [
      Icon(Icons.timer_rounded, size: 15, color: onPage ? AC.teal.pg : AC.teal),
      const SizedBox(width: 4),
      Expanded(child: Text(env.s.f('mrb.took', {'t': f(sum.toDouble()), 'a': f(sum / t.length)}), style: tiny.copyWith(color: onPage ? AC.text.pg : AC.text, fontWeight: FontWeight.w800))),
    ]);
  }

  Widget _rvList(ScrollController controller, {List<Widget> lead = const []}) => ValueListenableBuilder<int>(
    valueListenable: _rvFilter,
    builder: (_, f, _) {
      final idx = _rvIdx(f);
      return Scrollbar(
        controller: controller,
        thumbVisibility: true,
        child: ListView.separated(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(10, 0, 12, 12),
          itemCount: lead.length + math.max(1, idx.length),
          separatorBuilder: (_, _) => const SizedBox(height: 6),
          itemBuilder: (_, k) {
            if (k < lead.length) return lead[k];
            if (idx.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(env.s.t('mrb.noWrong'), textAlign: TextAlign.center, style: h3.copyWith(color: AC.green)),
              );
            }
            final i = idx[k - lead.length];
            return ValueListenableBuilder<Set<int>>(valueListenable: _rvOpen, builder: (_, open, _) => _reviewRow(i, open.contains(i)));
          },
        ),
      );
    },
  );

  /// वही सूची पूरे पन्ने में: बच्चा केवल अपनी ग़लतियों पर ध्यान दे; "पीछे" से नतीजे पर वापस
  void _openReview() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (c) => Scaffold(
          key: const ValueKey('mcq_review_full'),
          backgroundColor: AC.page,
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 2, 10, 0),
                  child: Row(
                    children: [
                      RoundIcon(icon: Icons.arrow_back_rounded, label: env.s.t('mrb.toResult'), bg: Colors.transparent, onTap: () => Navigator.of(c).maybePop()),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(env.s.t('mrb.title'), maxLines: 1, style: h3.copyWith(color: Plain.title(AC.gold)).pg),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: _rvBar()),
                Expanded(child: _rvList(_fullScroll, lead: [?_tookLine(onPage: true)])),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _reviewRow(int i, bool open) {
    final s = env.s;
    final l = _log[i];
    final it = _inLang(l.item);
    final skipped = l.chosen == null && l.typed == null;
    final col = l.ok ? AC.green : (skipped ? AC.muted : AC.red);
    final lang = it.lang ?? env.lang;
    final pairs = _pairs(it, lang, l.chosen);
    final yours = l.typed ?? (l.chosen != null && l.chosen! < it.options.length ? it.options[l.chosen!] : null);
    final exp = (it.explanation ?? '').trim();
    Widget kv(String k, String v, Color c) => Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$k: ', style: tiny.copyWith(color: AC.muted, fontWeight: FontWeight.w800)),
            TextSpan(text: codeSpans(v, reasoning: isReasoning(it.subject)) == null ? v : null, children: codeSpans(v, reasoning: isReasoning(it.subject)), style: small.copyWith(color: c, fontWeight: FontWeight.w800, height: 1.3)),
          ],
        ),
      ),
    );
    final hot = l.ms > 2 * _stdMs(l) ? AC.red : (_slow(l) ? AC.yellow : AC.teal);
    final more = open ? env.hooks.reviewMore?.call(context, it, chosen: yours, lang: lang) : null;
    final note = env.hooks.rough?.read(l.item.id);
    return OpGesture(
      behavior: HitTestBehavior.opaque,
      onTap: () => _rvOpen.value = open ? ({..._rvOpen.value}..remove(i)) : {..._rvOpen.value, i},
      child: Container(
      key: ValueKey('mcq_review_$i'),
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 7),
      decoration: ShapeDecoration(
        color: G.soft(col, 0.07),
        shape: ChamferShape(cut: 6, side: BorderSide(color: col.withValues(alpha: 0.55))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(s.f('mrb.q', {'n': i + 1}), style: tiny.copyWith(color: AC.gold, fontWeight: FontWeight.w900)),
              if (l.ms > 0) ...[
                const SizedBox(width: 8),
                Icon(Icons.timer_rounded, size: 13, color: hot),
                const SizedBox(width: 2),
                Text(s.f('mrb.sec', {'n': math.max(1, (l.ms / 1000).round())}), key: ValueKey('mcq_ms_$i'), style: tiny.copyWith(color: hot, fontWeight: FontWeight.w900)),
              ],
              const Spacer(),
              if (env.hooks.favorites != null) _favBtn(l.item, key: ValueKey('mcq_fav_$i'), onCard: true),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: ShapeDecoration(color: col.withValues(alpha: 0.2), shape: SlantBorder(slant: 5, side: BorderSide(color: col))),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(l.ok ? Icons.check_rounded : (skipped ? Icons.remove_rounded : Icons.close_rounded), size: 13, color: col),
                    const SizedBox(width: 2),
                    Text(s.t(l.ok ? 'mrb.right' : (skipped ? 'mrb.skip' : 'mrb.wrong')), style: tiny.copyWith(color: col, fontWeight: FontWeight.w900, height: 1.1)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          env.hooks.reviewBuilder?.call(context, it, lang) ??
              codeText(it.hasBlank ? it.displayPrompt : it.prompt, reasoning: isReasoning(it.subject), style: small.copyWith(color: AC.text, fontWeight: FontWeight.w700, height: 1.35)),
          if (pairs != null) ...[
            const SizedBox(height: 6),
            pairs,
            if (skipped) kv(s.t('mrb.yours'), s.t('mrb.none'), AC.muted),
          ] else ...[
            kv(s.t('mrb.correct'), it.answer, AC.green),
            kv(s.t('mrb.yours'), yours ?? s.t('mrb.none'), l.ok ? AC.green : (skipped ? AC.muted : AC.red)),
          ],
          const SizedBox(height: 3),
          if (open) ...[
            exp.isEmpty ? Text(s.t('mrb.noExp'), style: small.copyWith(color: AC.muted, fontWeight: FontWeight.w700)) : _whyText(exp, AC.green, lines: null),
            if (note != null) RoughPreview(data: note, label: s.t('rgh.mine')),
            ?more,
          ] else if (exp.isNotEmpty)
            _whyText(exp.replaceAll(RegExp(r'\s+'), ' '), AC.green, lines: 1),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (!open && note != null) ...[const Icon(Icons.edit_note_rounded, size: 16, color: AC.gold), const SizedBox(width: 2), Text(s.t('rgh.mine'), style: tiny.copyWith(color: AC.gold, fontWeight: FontWeight.w800)), const Spacer()],
              Flexible(child: Text(s.t(open ? 'mrb.less' : 'mrb.more'), maxLines: 1, overflow: TextOverflow.ellipsis, style: tiny.copyWith(color: AC.blue, fontWeight: FontWeight.w900))),
              Icon(open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 18, color: AC.blue),
            ],
          ),
        ],
      ),
    ),
    );
  }

  String? get _fill {
    final it = _it!;
    if (_phase == _Phase.right || _phase == _Phase.wrong) return it.answer;
    return null;
  }

  Widget _questionPanel({bool compact = false, bool fill = false}) {
    final it = _it!;
    final chip = _timeChip();
    final strip = _qStrip();
    // मिलान-प्रश्न का उत्तर आते ही सही जोड़ियों की तालिका सबसे ऊपर, प्रश्न उसके नीचे
    final pairsFirst = _answered && _pairs(it, _itLang, _picked) != null;
    final len = it.prompt.length;
    final style = it.numericAnswer != null && len < 16
        ? numStyle(compact ? 28 : 38)
        : (len < 45
              ? h1.copyWith(fontSize: compact ? 21 : 26, height: 1.38, fontWeight: FontWeight.w900)
              : len < 90
              ? h1.copyWith(fontSize: compact ? 18.5 : 22, height: 1.38, fontWeight: FontWeight.w900)
              : h2.copyWith(fontSize: 18.5, height: 1.38, fontWeight: FontWeight.w900));
    // v0.4 (निदेशक): प्रश्न-पैनल साफ़ दिखे — सुनहरा 1.5 px किनारा + ऊपर हल्की चमक
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: AC.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        border: Border.all(color: AC.gold.withValues(alpha: 0.75), width: 1.5),
        gradient: OpLinear(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(AC.card, AC.gold, 0.10)!, AC.card],
          stops: const [0, 0.35],
        ),
        boxShadow: [OpGlow(color: AC.gold.withValues(alpha: 0.22), blurRadius: 16, spreadRadius: -2, offset: const Offset(0, -3))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // v0.3.7: एक ही पंक्ति — [प्रश्न 3 / 10] [⏱ आड़ी पट्टी] [🔊] (पट्टी हो तो समय-chip नहीं; सेकंड पट्टी में दिखते हैं)
          Row(
            children: [
              // 320 चौड़े फ़ोन पर पट्टी जगह से बड़ी न हो (Flexible → अक्षर छोटे होकर समा जाएँ)
              if (strip ?? chip case final lead?) ConstrainedBox(constraints: const BoxConstraints(maxWidth: 170), child: lead),
              const SizedBox(width: 10),
              Expanded(child: _timer()),
              _speakBtn(),
            ],
          ),
          if (strip == null && chip == null && _skin == DrillSkin.rain && _pad == null)
            Text(env.s.t('ff.tapRight'), maxLines: 1, overflow: TextOverflow.ellipsis, style: small.copyWith(color: AC.text)),
          const SizedBox(height: 4),
          if (fill && _pad == null)
            // दौर 2 (MCQ-अभ्यास, हमेशा रेन; 27 दिसं से शब्द-बारिश भी): पूरा प्रश्न — कथन-सूची/तालिका ऐप के अपने ढाँचे में, लंबा हो तो खिसकाएँ (कटे नहीं)
            Expanded(
              child: KeyedSubtree(
                // नया प्रश्न (और मिलान-प्रश्न का उत्तर) हमेशा ऊपर से दिखे
                key: ValueKey('rain_q_${_shown}_${it.lang}_$pairsFirst'),
                child: NotificationListener<ScrollNotification>(
                onNotification: _onRead,
                child: Scrollbar(
                controller: _qScroll,
                thumbVisibility: _answered,
                child: LayoutBuilder(builder: (_, room) => SingleChildScrollView(
                key: const ValueKey('rain_q_scroll'),
                controller: _qScroll,
                // शब्द-बारिश का छोटा वाक्य बीच में, MCQ का प्रश्न ऊपर से
                child: ConstrainedBox(constraints: BoxConstraints(minHeight: cfg.rainOnly ? 0 : room.maxHeight), child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (pairsFirst) ...[KeyedSubtree(key: _fbKey, child: _feedback()), const SizedBox(height: 10)],
                    Shake(
                      trigger: _wrongShake,
                      child: env.hooks.questionBuilder?.call(context, it, _itLang) ??
                          BlankText(
                            reasoning: isReasoning(it.subject), text: it.hasBlank ? it.displayPrompt : it.prompt,
                            fill: it.hasBlank ? _fill : null,
                            style: _longRainQ ? h3.copyWith(fontSize: 17, height: 1.42) : style,
                            align: _longRainQ ? TextAlign.start : TextAlign.center,
                          ),
                    ),
                    if (!pairsFirst) KeyedSubtree(key: _fbKey, child: _feedback()),
                  ],
                )),
              )),
              ),
              ),
              ),
            ),
          if (fill && _pad == null && _navShown) _navRow(),
          if (!(fill && _pad == null)) ...[
          if (!(_skin == DrillSkin.rain && _pad != null))
            Shake(
              trigger: _wrongShake,
              child: BlankText(reasoning: isReasoning(it.subject), text: it.hasBlank ? it.displayPrompt : it.prompt, fill: it.hasBlank ? _fill : null, style: style, maxLines: compact ? 3 : 5),
            ),
          if (_pad != null) _padDisplay(),
          _feedback(),
          ],
        ],
      ),
    );
  }

  Widget _padDisplay() {
    final p = _pad!;
    final c = switch (p.status) {
      NumPadStatus.correct => AC.green,
      NumPadStatus.wrong => AC.red,
      NumPadStatus.typing => AC.lime,
    };
    return Container(
      margin: const EdgeInsets.only(top: 6),
      constraints: const BoxConstraints(minWidth: 120),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: c, width: 2)), color: AC.card2),
      child: Text(
        p.typed.isEmpty ? ' ' : p.typed,
        textAlign: TextAlign.center,
        style: numStyle(30, color: c),
      ),
    );
  }

  Color _optColor(int k, [Color? tint]) {
    if (!_answered) return tint == null ? const Duo(0xFF1F2A3F, 0xFFF4EBD3, 0xFFF3F6FA) : Color.lerp(tint, const Duo(0xFF101626, 0xFFFFFDF6, 0xFFFFFFFF), 0.74)!;
    if (k == _it!.correctIndex) return const Duo(0xFF14532D, 0xFFC5F1D7, 0xFFE6F4EB);
    if (k == _picked) return const Duo(0xFF5B1E24, 0xFFEDC9CD, 0xFFFDEBEA);
    return const Duo(0xFF161B26, 0xFFFFFDF6, 0xFFFFFFFF);
  }

  Color? _optBorder(int k, [Color? tint]) {
    if (!_answered) return tint;
    if (k == _it!.correctIndex) return AC.green;
    if (k == _picked) return AC.red;
    return AC.line;
  }

  Widget _optionButton(
    int k, {
    double fontSize = 20,
    bool center = true,
    bool glow = false,
    VoidCallback? onLong,
    Color? tint,
    double radius = 16,
    bool letter = false,
    double slant = 0,
    int? maxLines,
  }) {
    final it = _it!;
    final text = it.options[k];
    final numeric = RegExp(r'^[\d\s.,/%−-]+$').hasMatch(text);
    final hidden = _hidden.contains(k);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: hidden ? 0.15 : 1,
      child: PressButton(
        onDown: null,
        onTapDownAt: hidden || _phase != _Phase.ask ? null : (g) => _tap(k, g),
        onLongPress: onLong,
        color: _optColor(k, tint),
        border: _optBorder(k, tint),
        radius: radius,
        slant: slant,
        glow: glow && !_answered ? (tint ?? cfg.accent) : (_answered && k == it.correctIndex ? AC.green : null),
        padding: maxLines != null
            ? EdgeInsets.symmetric(horizontal: slant > 0 ? 14 : 10, vertical: 4)
            : EdgeInsets.symmetric(horizontal: slant > 0 ? 14 : 10, vertical: letter ? 13 : 10),
        semanticsLabel: text,
        child: () {
          final Widget label = _coded(it, k, _itLang, AC.text, math.min(16, fontSize)) ?? codeText(
            text,
            reasoning: isReasoning(it.subject),
            textAlign: center ? TextAlign.center : TextAlign.start,
            maxLines: maxLines ?? (letter ? 4 : 3),
            overflow: TextOverflow.ellipsis,
            style: numeric ? numStyle(fontSize + 4) : body.copyWith(fontSize: fontSize, fontWeight: FontWeight.w800, height: 1.25),
          );
          if (!letter) return label;
          final c = _optBorder(k, tint) ?? cfg.accent;
          final dot = maxLines != null ? 24.0 : 32.0;
          return Row(
            children: [
              Container(
                width: dot,
                height: dot,
                alignment: Alignment.center,
                decoration: slant > 0
                    ? ShapeDecoration(shape: ChamferShape(cut: 5, side: BorderSide(color: c, width: 1.5)), color: c.withValues(alpha: Duo.light ? .1 : 0.2))
                    : BoxDecoration(
                        shape: BoxShape.circle, // oval-ok: क्रमांक-गोला
                        color: c.withValues(alpha: Duo.light ? .1 : 0.2),
                        border: Border.all(color: c, width: 1.5),
                      ),
                child: Text(String.fromCharCode(65 + k), style: numStyle(maxLines != null ? 12.5 : 15, color: _answered && k != it.correctIndex && k != _picked ? AC.muted : c)),
              ),
              SizedBox(width: maxLines != null ? 8 : 10),
              Expanded(child: label),
            ],
          );
        }(),
      ),
    );
  }

  Widget _grid() {
    final n = _it!.options.length;
    Widget cell(int k) => Expanded(
      child: Padding(padding: const EdgeInsets.all(4), child: _optionButton(k)),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var r = 0; r < (n + 1) ~/ 2; r++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  cell(r * 2),
                  if (r * 2 + 1 < n) cell(r * 2 + 1) else const Expanded(child: SizedBox()),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _input() => _pad != null
      ? Padding(
          padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
          child: NumPadView(onDigit: _digit, onBack: () => setState(() => _pad?.back()), enabled: _phase == _Phase.ask),
        )
      : _grid();

  // ---------------- rain ----------------

  /// MCQ-अभ्यास में लंबा/सजा (कथन-सूची, सुमेलन-तालिका) प्रश्न — नीचे का हिस्सा थोड़ा बड़ा और खिसकने वाला
  bool get _longRainQ => cfg.rainOnly && _pad == null && (_it!.prompt.length > 110 || _it!.match != null || _it!.options.length > 4);

  /// लंबे या पाँच विकल्प: पूरे पढ़े जाएँ, "…" पर न कटें, इसलिए विकल्पों को ज़्यादा जगह और उसी हिसाब से पंक्तियाँ
  bool get _tallOpts {
    final it = _it!;
    final longest = it.options.fold<int>(0, (a, o) => math.max(a, o.length));
    return cfg.rainOnly && _pad == null && longest > 14 && (longest > 44 || it.options.length > 4);
  }

  /// सबसे बड़ा अक्षर (दिखने में 10 से छोटा नहीं) जिसमें हर विकल्प अपनी पट्टी में पूरा आए और कोई शब्द बीच से न टूटे
  double _fitFont(List<String> options, double w, double h, {double max = 16}) {
    final scaler = MediaQuery.textScalerOf(context);
    final min = math.min(10.0, 100 / scaler.scale(10));
    for (var f = max; f > min; f -= .5) {
      final ok = options.every((o) {
        final p = TextPainter(
          text: TextSpan(text: o, style: DefaultTextStyle.of(context).style.merge(body.copyWith(fontSize: f, fontWeight: FontWeight.w800, height: 1.25))),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout(maxWidth: w);
        final fits = p.height <= h && p.minIntrinsicWidth <= w;
        p.dispose();
        return fits;
      });
      if (ok) return f;
    }
    return min;
  }

  Widget _rain() {
    // उत्तर आते ही व्याख्या को ज़्यादा जगह (विकल्प ऊपर छोटे क्षेत्र में दिखते रहें)
    final read = _answered && cfg.mcqTools && _pad == null && !_tallOpts && (_it!.explanation ?? '').trim().length > 60;
    // शब्द-बारिश: छोटे फ़ोन या बड़े अक्षर पर उत्तर के बाद वाक्य, नियम और "अगला सवाल" को ज़्यादा जगह
    final tight = _answered && !cfg.rainOnly && _pad == null && (MediaQuery.sizeOf(context).height < 700 || MediaQuery.textScalerOf(context).scale(10) > 11);
    return Column(
      children: [
        Expanded(
          flex: read || tight ? 2 : _pad == null && _tallOpts ? (_it!.options.any((o) => o.length > 90) ? 7 : 5) : 3,
          child: LayoutBuilder(
            key: _rainKey,
            builder: (_, c) => Stack(
              key: const ValueKey('rain_area'),
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _clock,
                    builder: (_, _) => CustomPaint(
                      painter: RainSkyPainter(t: _clock.value, accent: cfg.accent, still: _reduce, lite: env.hooks.liteEffects),
                    ),
                  ),
                ),
                if (_pad != null) _fallingProblem(c.biggest) else ..._fallingOptions(_roughOk ? Size(c.maxWidth - RoughHandle.width, c.maxHeight) : c.biggest),
                if (_roughOk && _phase != _Phase.over)
                  Positioned(
                    right: 0,
                    top: math.max(0, (c.maxHeight - RoughHandle.height) / 2),
                    child: KeyedSubtree(key: _handleKey, child: RoughHandle(label: env.s.t('rgh.handle'), saved: env.hooks.rough!.read(_it!.id) != null, onOpen: _openRough)),
                  ),
              ],
            ),
          ),
        ),
        if (_pad != null) ...[
          _questionPanel(compact: true),
          ColoredBox(color: AC.card, child: _input()),
        ] else
          // दौर 2: लंबा प्रश्न (कथन/सुमेलन) नीचे के आधे हिस्से में पूरा दिखे (खिसकाकर), विकल्प ऊपर गिरते रहें
          // मिलान-प्रश्न: विकल्प छोटे कूट हैं, इसलिए तालिका को ज़्यादा जगह
          Expanded(flex: read || tight ? 3 : _longRainQ ? (_it!.options.length <= 4 && _coded(_it!, 0, _itLang, AC.text, 16) != null ? 4 : 3) : 2, child: _questionPanel(fill: true)),
      ],
    );
  }

  List<Widget> _fallingOptions(Size area) {
    final it = _it!;
    final n = it.options.length;
    // दौर 2 (निदेशक, 20 दिसं): लंबे विकल्प (कथन/सुमेलन वाले) पूरी चौड़ाई की एक-एक पट्टी में गिरते हैं — पढ़ने लायक़;
    // छोटे विकल्प पहले की तरह 2–3 कतारों (lanes) में।
    final longest = it.options.fold<int>(0, (a, o) => math.max(a, o.length));
    final coded = [for (var i = 0; i < n; i++) _coded(it, i, _itLang, AC.text, 16)].nonNulls.isNotEmpty;
    final wide = (longest > 14 || coded) && cfg.rainOnly;
    final lanes = wide ? 1 : (n <= 3 ? n : (n == 4 ? 2 : 3));
    final rows = (n + lanes - 1) ~/ lanes;
    const pad = 8.0;
    final laneW = (area.width - pad * (lanes + 1)) / lanes;
    const gap = 8.0;
    // पट्टी की ऊँचाई: जगह के हिसाब से (60 तक; बहुत तंग हो तो 40 से कम नहीं)
    final fit = (area.height - 16 - gap * (rows - 1)) / rows;
    final tall = _tallOpts;
    // A–D हर विकल्प पर (निदेशक); छोटे विकल्पों में अक्षर-डिब्बे के बाद बची जगह के हिसाब से माप
    final lettered = wide || cfg.mcqTools;
    final chipH = tall ? fit.clamp(40.0, longest > 44 ? 92.0 : 54.0) : (wide ? fit.clamp(40.0, MediaQuery.textScalerOf(context).scale(10) > 11 ? 62.0 : 54.0) : fit.clamp(44.0, 60.0));
    // अक्षर को मिली जगह = पट्टी − (किनारे 28 + डिब्बा 24 + 8 + रेखा 3 + नाप का अंतर 5) और ऊपर-नीचे 15
    final font = !wide ? 0.0 : _fitFont(it.options, laneW - (tall ? 74 : 68), chipH - 15, max: tall || longest <= 40 ? 16 : 14.5);
    final digits = it.options.every((o) => RegExp(r'^[\d\s.,/%−-]+$').hasMatch(o)); // अंक 4 बड़े अक्षर में छपते हैं
    final wordFont = lettered ? 0.0 : _fitFont(it.options, (laneW - 44) * (digits ? .8 : 1), chipH - 15, max: longest > 14 ? 17 : 22);
    final smallFont = wide || !lettered ? 0.0 : _fitFont(it.options, laneW - 78, chipH - 15, max: 21);
    final landY = area.height - chipH - 10;
    return [
      for (var i = 0; i < n; i++)
        AnimatedBuilder(
          animation: _clock,
          builder: (_, child) {
            final lane = i % lanes, row = i ~/ lanes;
            final x = pad + lane * (laneW + pad);
            double y;
            final t = _untimed ? _holdT : _clock.value;
            if (_reduce || t == null) {
              // reduced motion: options rest in a grid; the ring shows the time
              final top = math.max(4.0, (area.height - rows * (chipH + gap)) / 2);
              y = top + row * (chipH + gap);
            } else {
              // director (v0.3.2): all options are fully visible at the top from the very first frame,
              // then fall together; every option reaches the ground exactly when the time is up.
              const top = 8.0;
              final startY = top + row * (chipH + gap) + (lane.isOdd ? 6.0 : 0.0);
              final land = math.max(startY, landY - (rows - 1 - row) * (chipH + gap) - (lane.isOdd ? 0.0 : 6.0));
              y = startY + (land - startY) * t;
            }
            return Positioned(left: x, top: y, width: laneW, height: chipH, child: child!);
          },
          child: KeyedSubtree(
            key: ValueKey('fall_opt_$i'),
            child: _optionButton(
              i,
              fontSize: wide ? font : lettered ? smallFont : wordFont,
              glow: true,
              tint: _laneColors[i % _laneColors.length],
              radius: 6,
              slant: 10,
              letter: lettered,
              maxLines: tall ? math.max(1, (chipH - 14) ~/ (font * 1.25)) : (wide ? 2 : (lettered ? math.max(1, (chipH - 9) ~/ (smallFont * 1.25)) : null)),
            ),
          ),
        ),
    ];
  }

  static const _laneColors = [AC.lime, AC.teal, AC.pink, AC.yellow, AC.blue, AC.orange];

  Widget _fallingProblem(Size area) {
    final it = _it!;
    const h = 64.0;
    final w = math.min(area.width - 40, 220.0);
    return AnimatedBuilder(
      animation: _clock,
      builder: (_, child) {
        final y = _reduce ? (area.height - h) / 2 : 8 + (area.height - h - 16) * _clock.value; // visible from the first frame
        return Positioned(left: (area.width - w) / 2, top: y, width: w, height: h, child: child!);
      },
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Duo(0xFF233054, 0xFFCDBF95, 0xFFD5DCE6),
          borderRadius: opRadius(14),
          border: Border.all(color: _phase == _Phase.right ? AC.green : (_phase == _Phase.wrong ? AC.red : cfg.accent), width: 2.5),
          boxShadow: [OpGlow(color: cfg.accent.withValues(alpha: 0.35), blurRadius: 18)],
        ),
        child: FittedBox(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(it.prompt.replaceAll(' = ?', ''), style: numStyle(28)),
          ),
        ),
      ),
    );
  }

  // ---------------- sentence builder (type b) ----------------

  Widget _builderBody() {
    final it = _it!;
    final spec = it.order!;
    final s = env.s;
    final done = _answered;
    final words = done && _phase == _Phase.wrong ? spec.tiles : [for (final i in _bPlaced) _bTiles[i]];
    Widget slot(int i) {
      final filled = i < words.length;
      final wrongHere = _phase == _Phase.wrong;
      final c = _phase == _Phase.right
          ? AC.green
          : wrongHere
          ? AC.green
          : AC.lime;
      final child = Container(
        constraints: const BoxConstraints(minWidth: 46),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: filled ? c : const Duo(0x66C9F24D, 0x664D6407, 0x661457B8), width: 1.6)), color: filled ? Color.lerp(c, AC.bg, 0.7) : const Duo(0x22FFFFFF, 0x2214192E, 0x2217212F)),
        child: Text(
          filled ? (i == 0 ? words[i][0].toUpperCase() + words[i].substring(1) : words[i]) : ' ',
          textAlign: TextAlign.center,
          style: body.copyWith(fontWeight: FontWeight.w800),
        ),
      );
      return OpGesture(onTap: filled && !done ? () => _unplace(i) : null, child: child);
    }

    return Stack(
      children: [
        Column(
          children: [
            Expanded(
              flex: 3,
              child: LayoutBuilder(
                builder: (_, c) => Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: _clock,
                        builder: (_, _) => CustomPaint(
                          painter: RainSkyPainter(t: _clock.value, accent: cfg.accent, still: _reduce, lite: env.hooks.liteEffects),
                        ),
                      ),
                    ),
                    AnimatedBuilder(
                      animation: _clock,
                      builder: (_, child) {
                        final room = math.max(0.0, c.maxHeight - 130);
                        final y = _reduce ? room / 2 : 8 + (room - 8) * _clock.value;
                        return Positioned(left: 10, right: 10, top: y, child: child!);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: (_phase == _Phase.right ? AC.green : cfg.accent).withValues(alpha: 0.7), width: 1.6)), color: const Duo(0xCC111827, 0xFFFFFDF6, 0xCCFFFFFF),
                          
                          
                          shadows: [OpGlow(color: cfg.accent.withValues(alpha: 0.25), blurRadius: 16)]),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            for (var i = 0; i < spec.tiles.length; i++) slot(i),
                            Text(spec.punct, style: h2.copyWith(color: AC.lime)),
                            if (_phase == _Phase.wrong && _bPlaced.length == _bTiles.length && _bWrongAt >= 0)
                              SizedBox(
                                width: double.infinity,
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: '${s.t('wb.yours')}: ',
                                        style: tiny.copyWith(color: AC.muted),
                                      ),
                                      for (var i = 0; i < _bPlaced.length; i++)
                                        TextSpan(
                                          text: '${_bTiles[_bPlaced[i]]} ',
                                          style: small.copyWith(
                                            color: i >= _bWrongAt ? AC.redText : AC.muted,
                                            fontWeight: i == _bWrongAt ? FontWeight.w800 : FontWeight.w400,
                                            decoration: i == _bWrongAt ? TextDecoration.underline : null,
                                          ),
                                        ),
                                    ],
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: BoxDecoration(
                  color: AC.card,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                  border: Border(top: BorderSide(color: cfg.accent, width: 2)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.swipe_up_rounded, size: 18, color: AC.lime),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            s.t('wb.title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: small.copyWith(color: AC.text, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _timer(),
                    if (spec.meaning != null && !done)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '${s.t('wb.meaning')}: ${spec.meaning}',
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: small.copyWith(color: AC.muted),
                        ),
                      ),
                    const Spacer(),
                    if (!done)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          for (var k = 0; k < _bTiles.length; k++)
                            if (!_bPlaced.contains(k))
                              PressButton(
                                onDown: null,
                                onTapDownAt: (g) => _placeTile(k, g),
                                color: _optColor(k, _laneColors[k % _laneColors.length]),
                                border: _laneColors[k % _laneColors.length],
                                radius: 14,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                                semanticsLabel: _bTiles[k],
                                child: Text(_bTiles[k], style: body.copyWith(fontSize: 17, fontWeight: FontWeight.w800)),
                              ),
                        ],
                      )
                    else
                      _feedback(),
                    const Spacer(),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (_hintOn) Positioned.fill(child: _builderHint()),
      ],
    );
  }

  /// "शब्द क्रम से चुनो" — a 3-second card with a tiny demo: three words fly into three slots.
  Widget _builderHint() {
    final s = env.s;
    const demo = ['I', 'am', 'here'];
    return ColoredBox(
      color: const Duo(0xE60B0E14, 0xE60B0E14, 0xE6FFFFFF),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Panel(
            padding: const EdgeInsets.all(16),
            border: AC.lime.withValues(alpha: 0.6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  s.t('wb.title'),
                  textAlign: TextAlign.center,
                  style: h1.copyWith(color: AC.lime),
                ),
                const SizedBox(height: 4),
                Text(
                  s.t('wb.hint'),
                  textAlign: TextAlign.center,
                  style: small.copyWith(color: AC.text),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 120,
                  child: LayoutBuilder(
                    builder: (_, c) => AnimatedBuilder(
                      animation: _hintAnim,
                      builder: (_, _) {
                        final t = _reduce ? 1.0 : _hintAnim.value;
                        final w = c.maxWidth;
                        const bw = 62.0, bh = 34.0;
                        double slotX(int k) => w / 2 - 1.5 * bw - 8 + k * (bw + 8);
                        double tileX(int k) => w / 2 - 1.5 * bw - 8 + [2, 0, 1][k] * (bw + 8);
                        final kids = <Widget>[];
                        for (var k = 0; k < 3; k++) {
                          kids.add(
                            Positioned(
                              left: slotX(k),
                              top: 4,
                              width: bw,
                              height: bh,
                              child: Container(
                                decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: const Duo(0x66C9F24D, 0x664D6407, 0x661457B8), width: 1.4)), color: const Duo(0x22FFFFFF, 0x2214192E, 0x2217212F)),
                              ),
                            ),
                          );
                        }
                        for (var k = 0; k < 3; k++) {
                          final p = ((t * 3.2 - k * 0.95)).clamp(0.0, 1.0);
                          final e = Curves.easeInOut.transform(p);
                          final x = tileX(k) + (slotX(k) - tileX(k)) * e;
                          final y = 80 + (4 - 80) * e;
                          kids.add(
                            Positioned(
                              left: x,
                              top: y,
                              width: bw,
                              height: bh,
                              child: Container(
                                alignment: Alignment.center,
                                decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: p >= 1 ? AC.green : _laneColors[k], width: 1.6)), color: Color.lerp(_laneColors[k], AC.bg, 0.7)),
                                child: Text(demo[k], style: body.copyWith(fontWeight: FontWeight.w800)),
                              ),
                            ),
                          );
                          if (p > 0 && p < 1) {
                            kids.add(
                              Positioned(
                                left: x + bw * 0.55,
                                top: y + bh * 0.5,
                                child: const Icon(Icons.touch_app_rounded, color: AC.yellow, size: 26),
                              ),
                            );
                          }
                        }
                        return Stack(children: kids);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                AnimatedBuilder(
                  animation: _hintAnim,
                  builder: (_, _) => RoundBar(value: 1 - _hintAnim.value, color: AC.lime),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: _endHint,
                  child: Text(s.t('btn.gotIt'), style: body.copyWith(color: AC.lime)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------- arena ----------------

  Widget _arena() {
    final it = _it!;
    final builder = env.hooks.questionBuilder;
    final custom = builder?.call(context, it, _itLang);
    final chip = _timeChip();
    return _liveBackdrop(
      // पाँच लंबे विकल्प (BPSC) छोटे फ़ोन पर प्रश्न को न ढँकें: विकल्प ज़्यादा से ज़्यादा 62% जगह लें, उससे लंबे हों तो खिसकें
      child: LayoutBuilder(
        builder: (_, box) => Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: cfg.accent.withValues(alpha: 0.45))), color: AC.card),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [?_qStrip(), const Spacer(), _speakBtn()]),
                    const SizedBox(height: 6),
                    Row(children: [if (chip != null) ...[chip, const SizedBox(width: 8)], Expanded(child: _timer())]),
                    const SizedBox(height: 8),
                    custom ??
                        BlankText(
                          reasoning: isReasoning(it.subject), text: it.hasBlank ? it.displayPrompt : it.prompt,
                          fill: it.hasBlank ? _fill : null,
                          style: h3.copyWith(fontSize: 17.5, height: 1.45),
                          align: TextAlign.start,
                        ),
                    _feedback(),
                  ],
                ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: box.maxHeight * .62),
            child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var k = 0; k < it.options.length; k++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _optionButton(
                      k,
                      fontSize: 17.5,
                      center: false,
                      glow: true,
                      letter: true,
                      tint: _laneColors[k % _laneColors.length],
                      onLong: () => env.say(it.options[k], speechLang(_itLang)),
                    ),
                  ),
              ],
            ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  /// v0.3.8: धीरे तैरती रोशनी के गोले (स्थिर: हल्के-इफ़ेक्ट / कम-हलचल / golden)
  Widget _liveBackdrop({required Widget child}) => Stack(
    children: [
      Positioned.fill(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _bg,
            builder: (_, _) => CustomPaint(key: const ValueKey('mcq_live_bg'), painter: LiveBackdropPainter(t: _bg.value, accent: cfg.accent)),
          ),
        ),
      ),
      child,
    ],
  );

  // ---------------- match ----------------

  Widget _match() {
    final it = _it!;
    final s = env.s;
    final spec = it.match!;
    final chip = _timeChip();
    final res = _matchResults;
    return _liveBackdrop(
      child: Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_qStrip() case final strip?) ...[Align(alignment: Alignment.centerLeft, child: strip), const SizedBox(height: 6)],
                Row(
                  children: [
                    Icon(Icons.swap_vert_circle_rounded, color: AC.pink.pg, size: 22),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(s.t('mt.title'), style: h3.copyWith(color: AC.pink).pg),
                    ),
                    ?chip,
                  ],
                ),
                const SizedBox(height: 4),
                OnPaper(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _timer(),
                    const SizedBox(height: 4),
                    Text(spec.stem.isNotEmpty ? spec.stem : it.prompt, maxLines: 3, overflow: TextOverflow.ellipsis, style: body.copyWith(height: 1.35)),
                  ]),
                ),
                const SizedBox(height: 4),
                Text(s.t('mt.hint'), style: tiny.copyWith(color: AC.muted).pg),
                const SizedBox(height: 8),
                MatchBoardView(
                  spec: spec,
                  order: _board!.order,
                  lang: env.lang,
                  onSwap: _swap,
                  selected: _matchSel,
                  onSelect: _select,
                  results: res,
                  locked: _phase != _Phase.ask,
                ),
                if (res != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _phase == _Phase.right
                          ? s.t('ff.praise3')
                          : s.f('mt.right', {'r': _run.results.lastOrNull?.matchPairsRight ?? res.where((x) => x).length, 'n': spec.l1.length}),
                      textAlign: TextAlign.center,
                      style: h3.copyWith(color: _phase == _Phase.right ? AC.green : AC.orange).pg,
                    ),
                  ),
                if (_phase == _Phase.wrong && it.explanation != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      it.explanation!,
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: small.copyWith(color: AC.text).pg,
                    ),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: SizedBox(
            width: double.infinity,
            child: PressButton(
              onDown: _phase == _Phase.ask ? _checkMatch : null,
              color: _phase == _Phase.ask ? AC.lime : AC.card,
              edge: const Duo(0xFF5E7A12, 0xFF5E7A12, 0xFF1457B8),
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.fact_check_rounded, color: _phase == _Phase.ask ? AC.bg : AC.muted),
                  const SizedBox(width: 8),
                  Text(s.t('mt.check'), style: h3.copyWith(color: _phase == _Phase.ask ? AC.bg : AC.muted)),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
    );
  }

  // ---------------- wave ----------------

  Widget _waveBody() {
    final it = _it!;
    final s = env.s;
    final kinds = [MonsterKind.alas, MonsterKind.neend, MonsterKind.mobile];
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (_, c) {
              final w = c.maxWidth, h = c.maxHeight;
              final wSize = math.min(w * 0.36, h * 0.62);
              final mSize = math.min(w * 0.3, h * 0.5);
              final warriorX = w * 0.04 + wSize * 0.62;
              return AnimatedBuilder(
                animation: Listenable.merge([_clock, _fx, _idle]),
                builder: (_, _) {
                  final t = _clock.value;
                  final rush = _phase == _Phase.wrong ? Curves.easeIn.transform(_fx.value) : 0.0;
                  final mx = _reduce ? w * 0.72 : lerpDouble(w + mSize * 0.1, warriorX + mSize * 0.3, (t + (1 - t) * rush).clamp(0.0, 1.0));
                  final front = Offset(mx, h * 0.56);
                  final pop = _phase == _Phase.right ? Curves.easeOut.transform(_fx.value) : 0.0;
                  return Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(painter: WaveGroundPainter(danger: t)),
                      ),
                      // queued monsters (smaller, behind)
                      for (var q = 1; q <= 2; q++)
                        Positioned(
                          left: math.min(w - mSize * 0.5, mx + q * mSize * 0.7),
                          top: h * 0.56 - mSize * 0.3,
                          width: mSize * 0.6,
                          height: mSize * 0.6,
                          child: Opacity(
                            opacity: 0.45,
                            child: CustomPaint(
                              painter: MonsterPainter(kind: kinds[(_monsterKind + q) % 3], t: _idle.value),
                            ),
                          ),
                        ),
                      Positioned(
                        left: front.dx - mSize / 2,
                        top: front.dy - mSize / 2,
                        width: mSize,
                        height: mSize,
                        child: CustomPaint(
                          painter: MonsterPainter(kind: kinds[_monsterKind], t: _idle.value, poof: pop, lunge: rush),
                        ),
                      ),
                      // the sign the monster carries
                      if (pop < 0.5)
                        Positioned(
                          left: (front.dx - 70).clamp(4.0, w - 144),
                          top: math.max(2, front.dy - mSize / 2 - 46),
                          width: 140,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: const Duo(0xFF8A6A2A, 0xFF8A6A2A, 0xFF1457B8), width: 2)), color: const Duo(0xFFFFF4D6, 0xFFFFF4D6, 0xFFFFFFFF)),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(it.prompt.length <= 14 ? it.prompt : '?', style: numStyle(22, color: const Duo(0xFF14192E, 0xFF14192E, 0xFF17212F))),
                            ),
                          ),
                        ),
                      Positioned(
                        left: w * 0.02,
                        bottom: h * 0.06,
                        width: wSize,
                        height: wSize,
                        child: RepaintBoundary(
                          child: WarriorAvatar(level: env.warriorLevel, equipped: env.equipped, size: wSize, animate: false, lang: env.lang),
                        ),
                      ),
                      if (_phase == _Phase.right)
                        Positioned.fill(
                          child: CustomPaint(
                            painter: OrbPainter(from: Offset(warriorX, h * 0.55), to: front, t: (_fx.value * 1.6).clamp(0.0, 0.999)),
                          ),
                        ),
                      if (_phase == _Phase.wrong)
                        Positioned(
                          left: 8,
                          top: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: AC.red)), color: AC.redBg),
                            child: Text(
                              s.t('wave.escaped'),
                              style: small.copyWith(color: AC.redText, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ),
        _questionPanel(compact: true),
        ColoredBox(color: AC.card, child: _input()),
      ],
    );
  }

  // ---------------- rocket ----------------

  Widget _rocketBody() {
    final s = env.s;
    return Column(
      children: [
        Expanded(
          child: AnimatedBuilder(
            animation: Listenable.merge([_fx, _clock]),
            builder: (_, _) {
              final boost = _phase == _Phase.right ? 1 - _fx.value * 0.6 : 0.25;
              final wob = _phase == _Phase.wrong ? math.sin(_fx.value * math.pi * 4) * (1 - _fx.value) : 0.0;
              return Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: RocketScenePainter(km: _km, boost: boost, wobble: wob, lite: env.hooks.liteEffects),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: AC.teal)), color: const Duo(0xCC0B0E14, 0xFFFFFDF6, 0xCCFFFFFF)),
                      child: Text(
                        _km >= 100 ? '${s.f('rocket.km', {'n': _km.round()})} · ${s.t('rocket.space')}' : s.f('rocket.km', {'n': _km.round()}),
                        style: numStyle(16, color: AC.teal),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        _questionPanel(compact: true),
        ColoredBox(color: AC.card, child: _input()),
      ],
    );
  }

  // ---------------- pause & result ----------------

  Widget _pauseCard() {
    final s = env.s;
    if (_ruleBook) {
      return ColoredBox(
        color: AC.page,
        child: RuleBookView(lessons: cfg.lessons, lang: env.lang, onClose: () => setState(() => _ruleBook = false)),
      );
    }
    return ColoredBox(
      color: const Duo(0xD90B0E14, 0xD90B0E14, 0xD9FFFFFF),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Panel(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.pause_circle_filled_rounded, color: AC.lime, size: 44),
                const SizedBox(height: 4),
                Text(s.t('paused'), textAlign: TextAlign.center, style: h2),
                if (_heldByRec) Text(s.t('mcqo.held'), key: const ValueKey('pause_held'), textAlign: TextAlign.center, style: small.copyWith(color: AC.text, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                PillButton(key: const ValueKey('pause_go'), label: s.t(cfg.mcqTools ? 'mcqo.go' : 'btn.resume'), icon: Icons.play_arrow_rounded, onTap: _resume),
                if (cfg.timing) ...[
                  const SizedBox(height: 10),
                  TimeChoiceRow(s: s, value: _tChoice, bySubject: cfg.timeMixed, onChanged: _setTime),
                ],
                if (_speedChip) ...[
                  const SizedBox(height: 12),
                  Text(
                    s.t('rs.title'),
                    textAlign: TextAlign.center,
                    style: small.copyWith(color: AC.muted, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  SpeedChoice(value: _rainSpeed, strings: s, onChanged: _setSpeed),
                ],
                if (cfg.lessons.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  GhostButton(label: s.t('wr.ruleBook'), icon: Icons.menu_book_rounded, color: AC.blue, onTap: () => setState(() => _ruleBook = true)),
                ],
                const SizedBox(height: 8),
                GhostButton(label: s.t(cfg.mcqTools ? 'mrb.leaveYes' : 'btn.exit'), icon: Icons.logout_rounded, color: AC.muted, onTap: () => Navigator.of(context).maybePop()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// MCQ का नतीजा: ऊपर पतला सार और एक पंक्ति में बटन (आधे पन्ने से कम), नीचे कम से कम आधे पन्ने में हर प्रश्न का नतीजा
  Widget _mcqResult({required String headline, required bool win, required int acc, String? paceLine, required bool canRedeem}) {
    final s = env.s;
    final r = _run;
    final main = _mainRun ?? r;
    Widget cell(String v, String label, Color c) => Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(v, maxLines: 1, style: numStyle(17, color: c).copyWith(height: 1.15))),
          FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: tiny.copyWith(height: 1.15))),
        ],
      ),
    );
    Widget mark(String label, String v, Color c) => Expanded(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '$label ', style: tiny.copyWith(height: 1.2)),
              TextSpan(text: v, style: numStyle(14.5, color: c).copyWith(height: 1.2)),
            ],
          ),
          maxLines: 1,
        ),
      ),
    );
    Widget strip(Key key, List<Widget> cells) => Container(
      key: key,
      margin: const EdgeInsets.only(top: 5),
      padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
      decoration: ShapeDecoration(shape: const SlantBorder(slant: 7, side: BorderSide(color: AC.line)), color: AC.card2),
      child: Row(
        children: [
          for (final (i, c) in cells.indexed) ...[if (i > 0) Container(width: 1, height: 20, margin: const EdgeInsets.symmetric(horizontal: 4), color: AC.line), c],
        ],
      ),
    );
    final inPace = r.examAvgSeconds <= r.examAvgAllotted;
    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: AC.page)),
        LayoutBuilder(
          builder: (_, box) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                // सार + बटन मिलकर आधे पन्ने से ऊपर ही रहें; बहुत बड़े अक्षर पर सार खिसकता है, बटन नहीं छिपते
                constraints: BoxConstraints(maxHeight: math.max(60, box.maxHeight * 0.5 - 48)),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(win ? Icons.emoji_events_rounded : Icons.flag_rounded, color: (win ? AC.gold : AC.orange).pg, size: 26),
                          const SizedBox(width: 6),
                          Expanded(child: Text(headline, maxLines: 2, overflow: TextOverflow.ellipsis, style: h3.copyWith(height: 1.2).pg)),
                          const SizedBox(width: 6),
                          Text('$acc%', style: numStyle(24, color: (acc >= 80 ? AC.green : AC.orange).pg)),
                        ],
                      ),
                      strip(const ValueKey('mcq_stats'), [
                        cell(s.f('ff.res.of', {'c': r.correct, 't': r.answered}), s.t('ff.res.correct'), AC.green),
                        if (cfg.marking == null || _redeeming) cell('${r.score}', s.t('ff.res.points'), AC.yellow),
                        cell('${r.bestStreak}', s.t('ff.res.bestStreak'), AC.orange),
                        cell(s.f('mrb.sec', {'n': r.avgSeconds.toStringAsFixed(1)}), s.t('ff.res.avg'), AC.teal),
                      ]),
                      if (cfg.marking case final m? when !_redeeming)
                        // सही के अंक · कटे अंक · कुल, अलग-अलग
                        strip(const ValueKey('mcq_marks_split'), [
                          mark(s.t('mk.res.gain'), '+${McqMarking.fmt(m.gained(r))}', AC.green),
                          mark(s.t('mk.res.cut'), m.cut(r) > 0 ? McqMarking.fmt(-m.cut(r)) : '0', AC.red),
                          mark(s.t('mk.res.total'), '${McqMarking.fmt(m.total(r))}/${McqMarking.fmt(r.answered * m.right)}', AC.yellow),
                        ]),
                      if (paceLine != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              Icon(inPace ? Icons.check_circle_rounded : Icons.speed_rounded, color: (inPace ? AC.green : AC.orange).pg, size: 16),
                              const SizedBox(width: 5),
                              Expanded(child: Text(paceLine, style: tiny.copyWith(color: AC.text.pg, fontWeight: FontWeight.w700, height: 1.25))),
                            ],
                          ),
                        ),
                      if (!_redeeming && (_records.$1 || _records.$2 || _masteredNow > 0))
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (_records.$1) Chip2(s.t('ff.newRecord'), color: AC.gold, icon: Icons.workspace_premium_rounded),
                              if (_records.$2) Chip2(s.t('ff.newSpeed'), color: AC.teal, icon: Icons.bolt_rounded),
                              if (_masteredNow > 0) Chip2(s.f('ff.mastered', {'n': _masteredNow}), color: AC.green, icon: Icons.verified_rounded),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 2, 10, 2),
                child: Row(
                  key: const ValueKey('mcq_result_btns'),
                  children: [
                    if (canRedeem) ...[
                      Expanded(
                        flex: 15,
                        child: _resBtn(const ValueKey('mcq_redeem'), s.f('ff.redeem', {'n': main.mistakes.length}), Icons.healing_rounded, gold: true, onTap: _redeem),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Expanded(flex: 10, child: _resBtn(const ValueKey('mcq_again'), s.t('mrb.again'), Icons.replay_rounded, gold: !canRedeem, onTap: _replay)),
                    const SizedBox(width: 4),
                    Expanded(
                      flex: 10,
                      child: _resBtn(const ValueKey('mcq_exit'), s.t('mrb.leaveYes'), Icons.logout_rounded, tone: AC.muted, onTap: () => Navigator.of(context).maybePop()),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Container(
                  key: const ValueKey('mcq_review_box'),
                  decoration: BoxDecoration(
                    color: const Duo(0xFF0E131D, 0xFFFFFDF6, 0xFFFFFFFF),
                    border: Border(top: BorderSide(color: AC.gold.withValues(alpha: 0.5))),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: _rvBar(
                          trailing: _resBtn(const ValueKey('mcq_review_open'), s.t('mrb.full'), Icons.open_in_full_rounded, small32: true, tone: AC.blue, onTap: _openReview),
                        ),
                      ),
                      Expanded(child: _rvList(_reviewScroll, lead: [?_tookLine(), if (_studyFirst != null) StudyFirstCard(s: s, sf: _studyFirst!)])),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (win && !_reduce) const Positioned.fill(child: IgnorePointer(child: ConfettiBurst(trigger: 1, autoPlay: true))),
      ],
    );
  }

  /// नतीजे का तिरछा बटन: दिखने में 38 ([small32]: 32), छूने का क्षेत्र 44, अक्षर बीच में; सुनहरा = मुख्य या चुना हुआ
  Widget _resBtn(Key key, String label, IconData? icon, {bool gold = false, bool small32 = false, Color tone = AC.lime, required VoidCallback onTap}) {
    final fg = gold ? const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF) : AC.text;
    return Semantics(
      button: true,
      selected: icon == null ? gold : null,
      label: label,
      excludeSemantics: true,
      child: OpGesture(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: Plain.h(44),
          child: Center(
            widthFactor: small32 ? 1 : null,
            child: Container(
              height: small32 ? 32 : 38,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: ShapeDecoration(
                gradient: gold ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFFFFE08A, 0xFFFFE08A, 0xFF1457B8), Duo(0xFFFFC23A, 0xFFFFC23A, 0xFF1457B8)]) : null,
                color: gold ? null : const Duo(0xFF16233A, 0xFFF4EBD3, 0xFFF3F6FA),
                shape: SlantBorder(slant: 7, side: gold ? BorderSide.none : BorderSide(color: tone.withValues(alpha: 0.75), width: 1.3)),
                shadows: gold && !small32 ? const [OpGlow(color: Duo(0xFF6B4A0C, 0xFF6B4A0C, 0xFF1457B8), offset: Offset(0, 2.5))] : null,
              ),
              child: Center(
                widthFactor: small32 ? 1 : null,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[Icon(icon, size: 17, color: fg), const SizedBox(width: 4)],
                      Text(label, maxLines: 1, style: small.copyWith(fontSize: small32 ? 13 : 14, color: fg, fontWeight: FontWeight.w900, height: 1.1)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _result() {
    final s = env.s;
    final r = _run;
    final main = _mainRun ?? r;
    final pace = env.hooks.examPace;
    final acc = (r.accuracy * 100).round();
    final redeemLeft = _redeeming ? r.mistakes.length : 0;
    final canRedeem = !_redeeming && main.mistakes.isNotEmpty;
    final headline = _redeeming
        ? (redeemLeft == 0 ? s.t('ff.redeemDone') : s.f('ff.redeemLeft', {'n': redeemLeft}))
        : (r.outOfShields ? s.t('ff.res.shields') : s.t('ff.res.title'));
    String? paceLine;
    if (!_redeeming && pace != null && r.examAnswered > 0) {
      final avg = r.examAvgSeconds.round();
      final target = r.examAvgAllotted.round();
      paceLine = s.f(avg <= target ? 'ff.res.paceFaster' : 'ff.res.paceSlower', {
        'p': DrillTiming.format(target.toDouble(), env.lang, long: true),
      });
    }
    final win = r.accuracy >= 0.8 || (_redeeming && redeemLeft == 0);
    if (cfg.mcqTools && _log.isNotEmpty) return _mcqResult(headline: headline, win: win, acc: acc, paceLine: paceLine, canRedeem: canRedeem);
    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: Duo(0xEB0B0E14, 0xEB0B0E14, 0xEBFFFFFF))),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Panel(
              padding: const EdgeInsets.all(16),
              border: (win ? AC.lime : AC.orange).withValues(alpha: 0.6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(win ? Icons.emoji_events_rounded : Icons.flag_rounded, color: win ? AC.gold : AC.orange, size: 46),
                  const SizedBox(height: 4),
                  Text(headline, textAlign: TextAlign.center, style: h2),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _stat(s.t('ff.res.accuracy'), '$acc%', acc >= 80 ? AC.green : AC.orange),
                      const SizedBox(width: 6),
                      _stat(s.t('ff.res.points'), cfg.marking == null ? '${r.score}' : '${McqMarking.fmt(cfg.marking!.total(r))}/${McqMarking.fmt(r.answered * cfg.marking!.right)}', AC.yellow),
                      const SizedBox(width: 6),
                      _stat(s.t('ff.res.bestStreak'), '${r.bestStreak}', AC.orange),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _stat(s.t('ff.res.correct'), s.f('ff.res.of', {'c': r.correct, 't': r.answered}), AC.text),
                      const SizedBox(width: 6),
                      _stat(s.t('ff.res.avg'), s.f('ff.res.avgSec', {'n': r.avgSeconds.toStringAsFixed(1)}), AC.teal),
                    ],
                  ),
                  if (cfg.marking case final m? when !_redeeming) ...[
                    const SizedBox(height: 6),
                    // सही के अंक · कटे अंक · कुल, अलग-अलग
                    Row(
                      key: const ValueKey('mcq_marks_split'),
                      children: [
                        _stat(s.t('mk.res.gain'), '+${McqMarking.fmt(m.gained(r))}', AC.green),
                        const SizedBox(width: 6),
                        _stat(s.t('mk.res.cut'), m.cut(r) > 0 ? McqMarking.fmt(-m.cut(r)) : '0', AC.red),
                        const SizedBox(width: 6),
                        _stat(s.t('mk.res.total'), McqMarking.fmt(m.total(r)), AC.yellow),
                      ],
                    ),
                  ],
                  if (paceLine != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          r.examAvgSeconds <= r.examAvgAllotted ? Icons.check_circle_rounded : Icons.speed_rounded,
                          color: r.examAvgSeconds <= r.examAvgAllotted ? AC.green : AC.orange,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            paceLine,
                            style: small.copyWith(color: AC.text, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (!_redeeming && (_records.$1 || _records.$2 || _masteredNow > 0)) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (_records.$1) Chip2(s.t('ff.newRecord'), color: AC.gold, icon: Icons.workspace_premium_rounded),
                        if (_records.$2) Chip2(s.t('ff.newSpeed'), color: AC.teal, icon: Icons.bolt_rounded),
                        if (_masteredNow > 0) Chip2(s.f('ff.mastered', {'n': _masteredNow}), color: AC.green, icon: Icons.verified_rounded),
                      ],
                    ),
                  ],
                  if (_studyFirst != null) ...[const SizedBox(height: 12), StudyFirstCard(s: s, sf: _studyFirst!)],
                  const SizedBox(height: 14),
                  if (!_redeeming && _stage != StageOutcome.stay && cfg.openNext != null) ...[
                    if (_levelUp)
                      Container(
                        key: const ValueKey('stage_levelup'),
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                        decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: AC.lime)), color: AC.lime.withValues(alpha: 0.16)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.rocket_launch_rounded, color: AC.lime),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(s.f('st.levelUp', {'n': cfg.nextTitle ?? ''}), style: h3.copyWith(color: AC.lime)),
                            ),
                          ],
                        ),
                      ),
                    PillButton(
                      key: const ValueKey('stage_next'),
                      label: s.f('st.next', {'n': cfg.nextTitle ?? ''}),
                      icon: Icons.play_arrow_rounded,
                      onTap: () {
                        _autoNext?.cancel();
                        cfg.openNext!(context);
                      },
                    ),
                    const SizedBox(height: 8),
                    GhostButton(label: s.t('ff.again'), icon: Icons.replay_rounded, color: AC.lime, onTap: _replay),
                  ] else if (canRedeem) ...[
                    PillButton(label: s.f('ff.redeem', {'n': main.mistakes.length}), icon: Icons.healing_rounded, color: AC.orange, onTap: _redeem),
                    const SizedBox(height: 4),
                    Text(s.t('ff.redeemHint'), textAlign: TextAlign.center, style: tiny),
                    const SizedBox(height: 10),
                    GhostButton(label: s.t('ff.again'), icon: Icons.replay_rounded, color: AC.lime, onTap: _replay),
                  ] else
                    PillButton(label: s.t('ff.again'), icon: Icons.replay_rounded, onTap: _replay),
                  const SizedBox(height: 8),
                  GhostButton(label: s.t(cfg.mcqTools ? 'mrb.leaveYes' : 'btn.exit'), icon: Icons.logout_rounded, color: AC.muted, onTap: () => Navigator.of(context).maybePop()),
                ],
              ),
            ),
          ),
        ),
        if (win && !_reduce) const Positioned.fill(child: IgnorePointer(child: ConfettiBurst(trigger: 1, autoPlay: true))),
      ],
    );
  }

  Widget _stat(String label, String value, Color c) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: AC.line)), color: AC.card2),
      child: Column(
        children: [
          FittedBox(
            child: Text(value, style: numStyle(20, color: c)),
          ),
          const SizedBox(height: 2),
          Text(label, textAlign: TextAlign.center, maxLines: 2, style: tiny.copyWith(height: 1.15)),
        ],
      ),
    ),
  );
}

double lerpDouble(double a, double b, double t) => a + (b - a) * t;

Color speedColor(RainSpeed s) => switch (s) {
  RainSpeed.slow => AC.teal,
  RainSpeed.normal => AC.lime,
  RainSpeed.fast => AC.orange,
};

IconData speedIcon(RainSpeed s) => switch (s) {
  RainSpeed.slow => Icons.pets_rounded,
  RainSpeed.normal => Icons.speed_rounded,
  RainSpeed.fast => Icons.bolt_rounded,
};

/// 🐢 धीमी (20 s) · सामान्य (15 s) · ⚡ तेज़ (10 s) — pause menu and the level (start) page
class SpeedChoice extends StatelessWidget {
  const SpeedChoice({super.key, required this.value, required this.strings, required this.onChanged});
  final RainSpeed value;
  final ArcadeStrings strings;
  final ValueChanged<RainSpeed> onChanged;
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final sp in RainSpeed.values) ...[
          if (sp.index > 0) const SizedBox(width: 6),
          Expanded(
            child: OpGesture(
              key: ValueKey('rs_${sp.name}'),
              onTap: () => onChanged(sp),
              child: Container(
                constraints: BoxConstraints(minHeight: Plain.h(48)),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: sp == value ? speedColor(sp) : AC.line, width: sp == value ? 1.6 : 1)), color: sp == value ? G.soft(speedColor(sp), 0.28) : AC.card2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(speedIcon(sp), size: 16, color: speedColor(sp)),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            strings.t('rs.${sp.name}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: small.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    Text(strings.f('rs.secs', {'n': FallRules.baseFor(sp).round()}), style: tiny.copyWith(color: AC.muted)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// "पहले ये याद कर लें → OP Essential Kit: वर्ग 1–30 (पढ़ें)"
class StudyFirstCard extends StatelessWidget {
  const StudyFirstCard({super.key, required this.s, required this.sf});
  final ArcadeStrings s;
  final StudyFirst sf;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('study_first'),
        customBorder: const ChamferShape(cut: 10),
        onTap: sf.open,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: AC.teal.withValues(alpha: 0.7))), color: AC.teal.withValues(alpha: 0.12)),
          child: Row(
            children: [
              const Icon(Icons.menu_book_rounded, color: AC.teal, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.t('sf.title'),
                      style: small.copyWith(color: AC.muted, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(s.f('sf.deck', {'d': sf.title}), style: body.copyWith(fontWeight: FontWeight.w800, height: 1.3)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                s.t('sf.open'),
                style: small.copyWith(color: AC.teal, fontWeight: FontWeight.w800),
              ),
              const Icon(Icons.chevron_right_rounded, color: AC.teal),
            ],
          ),
        ),
      ),
    );
  }
}

/// एक हल किया प्रश्न (नतीजा-बॉक्स / "पिछला प्रश्न"): [chosen] = विकल्प-सूचकांक, [typed] = नंबर-पैड/वाक्य/जोड़ी का उत्तर-पाठ
class _Logged {
  const _Logged(this.item, this.chosen, this.typed, this.ok, [this.ms = 0]);

  /// प्रश्न सामने रहने का समय; 0 = पता नहीं (पुराना रिकॉर्ड)
  final int ms;
  final DrillItem item;
  final int? chosen;
  final String? typed;
  final bool ok;
}
