import 'dart:async';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import 'audio/nature_synth.dart';
import 'audio/sound_player.dart';
import 'logic/break_timer.dart';
import 'strings.dart';
import 'ui/bz_ui.dart';
import 'ui/shape_game.dart';
import 'ui/sliding_game.dart';
import 'ui/word_sudoku_game.dart';

/// ब्रेक ज़ोन के तीन खेल।
enum BreakGame { wordSudoku, sliding, shapes }

/// ब्रेक ज़ोन — 5 मिनट का आराम: तीन छोटे खेल + सुकून की आवाज़ें + उलटी गिनती।
///
/// * "1 घंटे में 1 बार" वाला ताला **मुख्य ऐप** रखता है; यह स्क्रीन सिर्फ़ खुलती है।
/// * यहाँ कोई सिक्के नहीं, और यह समय पढ़ाई में नहीं जुड़ता।
/// * समय पूरा होने पर "ब्रेक पूरा — चलिए वापस पढ़ाई पर" कार्ड दिखता है और
///   [onFinished] एक बार बुलाया जाता है। उसका बटन [onBackToStudy] बुलाता है।
class BreakZoneScreen extends StatefulWidget {
  const BreakZoneScreen({
    super.key,
    required this.lang,
    this.durationSeconds = 300,
    this.onFinished,
    this.onBackToStudy,
    this.initialGame = BreakGame.wordSudoku,
    this.initialSound = NatureSound.waterfall,
    this.autoPlaySound = true,
    this.initialVolume = 0.5,
    this.soundPlayer,
    this.seed,
  });

  /// 'hi' या 'en'।
  final String lang;

  /// ब्रेक की लंबाई (डिफ़ॉल्ट 300 = 5 मिनट)।
  final int durationSeconds;

  /// उलटी गिनती पूरी होने पर (सिर्फ़ एक बार)। जल्दी बंद करने पर नहीं बुलाया जाता।
  final VoidCallback? onFinished;

  /// "पढ़ाई पर लौटें" (अंत वाला कार्ड) या ऊपर का ✕ दबाने पर।
  /// न दिया हो तो स्क्रीन ख़ुद `Navigator.maybePop` करती है।
  final VoidCallback? onBackToStudy;

  final BreakGame initialGame;
  final NatureSound initialSound;

  /// खुलते ही आवाज़ शुरू हो?
  final bool autoPlaySound;

  /// 0..1
  final double initialVolume;

  /// आवाज़ बजाने वाला। न दिया हो तो [SynthNatureSoundPlayer] (audioplayers) बनता है।
  /// दिया गया player यह स्क्रीन बंद होने पर सिर्फ़ `stop()` होता है, `dispose()` नहीं।
  final NatureSoundPlayer? soundPlayer;

  /// खेलों की मिलावट दोहराने लायक़ बनाने के लिए (tests/screenshots)।
  final int? seed;

  @override
  State<BreakZoneScreen> createState() => BreakZoneScreenState();
}

class BreakZoneScreenState extends State<BreakZoneScreen> with WidgetsBindingObserver {
  late final BzStrings s = BzStrings(widget.lang);
  late final Random _rnd = Random(widget.seed);
  late final BreakCountdown countdown;
  late final NatureSoundPlayer _player;
  late final bool _ownsPlayer;
  Timer? _ticker;

  late BreakGame game = widget.initialGame;
  NatureSound? sound; // null = बंद
  late double volume = widget.initialVolume.clamp(0.0, 1.0);
  bool soundLoading = false;
  bool soundError = false;
  bool finished = false;
  bool _closed = false;

  final _sudokuKey = GlobalKey<WordSudokuGameState>();
  final _slideKey = GlobalKey<SlidingGameState>();
  final _shapeKey = GlobalKey<ShapeGameState>();

  /// परीक्षण के लिए खेलों की state।
  WordSudokuGameState? get sudokuState => _sudokuKey.currentState;
  SlidingGameState? get slidingState => _slideKey.currentState;
  ShapeGameState? get shapeState => _shapeKey.currentState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    countdown = BreakCountdown(total: Duration(seconds: max(1, widget.durationSeconds)), startedAt: clock.now());
    _ownsPlayer = widget.soundPlayer == null;
    _player = widget.soundPlayer ?? SynthNatureSoundPlayer();
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());
    if (widget.autoPlaySound) {
      // पहला frame बन जाने दें, फिर आवाज़ (synthesis थोड़ा समय लेता है)।
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !finished) selectSound(widget.initialSound);
      });
    }
  }

  void _tick() {
    if (!mounted || finished) return;
    if (countdown.isDone(clock.now())) {
      _finish();
    } else {
      setState(() {});
    }
  }

  void _finish() {
    if (finished) return;
    _ticker?.cancel();
    setState(() => finished = true);
    _player.stop();
    widget.onFinished?.call();
  }

  void _back() {
    if (_closed) return;
    _closed = true;
    _player.stop();
    if (widget.onBackToStudy != null) {
      widget.onBackToStudy!();
    } else {
      Navigator.maybePop(context);
    }
    // अगर host ने स्क्रीन नहीं हटाई तो बटन फिर से काम करे।
    Future<void>.delayed(const Duration(milliseconds: 600), () => _closed = false);
  }

  /// आवाज़ चुनें (null = बंद)।
  Future<void> selectSound(NatureSound? next) async {
    setState(() {
      sound = next;
      soundError = false;
      soundLoading = next != null;
    });
    try {
      if (next == null) {
        await _player.stop();
      } else {
        await _player.play(next, volume);
      }
    } catch (_) {
      if (mounted && sound == next) setState(() => soundError = true);
    } finally {
      if (mounted && sound == next) setState(() => soundLoading = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _player.pause();
    } else if (state == AppLifecycleState.resumed) {
      _tick();
      if (!finished && sound != null && !soundError) _player.resume();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    if (_ownsPlayer) {
      _player.dispose();
    } else {
      _player.stop();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BzColors.bg,
      body: SafeArea(
        child: Stack(children: [
          Column(children: [
            _header(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _soundCard(),
                  const SizedBox(height: 14),
                  _gameTabs(),
                  const SizedBox(height: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _visible(BreakGame.wordSudoku, WordSudokuGame(key: _sudokuKey, s: s, random: _rnd)),
                      _visible(BreakGame.sliding, SlidingGame(key: _slideKey, s: s, random: _rnd)),
                      _visible(BreakGame.shapes, ShapeGame(key: _shapeKey, s: s, random: _rnd)),
                    ],
                  ),
                ]),
              ),
            ),
          ]),
          if (finished) Positioned.fill(child: _finishCard()),
        ]),
      ),
    );
  }

  // छुपे खेल की ऊँचाई scroll को लंबा न करे।
  Widget _visible(BreakGame g, Widget child) => Visibility(
        visible: game == g,
        maintainState: true,
        child: child,
      );

  Widget _header() {
    final now = clock.now();
    final left = countdown.remaining(now);
    final prog = countdown.progress(now);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 16, 10),
      child: Row(children: [
        SizedBox(
          width: 48,
          height: 48,
          child: IconButton(
            key: const ValueKey('bz_close'),
            tooltip: s.t('close'),
            onPressed: _back,
            icon: const Icon(Icons.close, color: BzColors.text),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('title'), style: bzH1),
            Text(s.t('subtitle'), style: bzSmall, maxLines: 2),
          ]),
        ),
        const SizedBox(width: 10),
        Semantics(
          label: s.t('time_left'),
          value: BreakCountdown.format(left),
          child: SizedBox(
            width: 76,
            height: 76,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: 1 - prog,
                  strokeWidth: 5,
                  strokeCap: StrokeCap.round,
                  backgroundColor: BzColors.line,
                  valueColor: const AlwaysStoppedAnimation(BzColors.lime),
                ),
              ),
              Text(BreakCountdown.format(left), key: const ValueKey('bz_time'), style: bzNum(19, color: BzColors.lime)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _soundCard() {
    String? status;
    Color statusColor = BzColors.faint;
    if (soundError) {
      status = s.t('sound_error');
      statusColor = BzColors.redText;
    } else if (soundLoading) {
      status = s.t('sound_loading');
    }
    final items = <(NatureSound?, String, IconData)>[
      (NatureSound.waterfall, s.t('waterfall'), Icons.landscape_outlined),
      (NatureSound.stream, s.t('stream'), Icons.waves),
      (NatureSound.rain, s.t('rain'), Icons.water_drop_outlined),
      (null, s.t('off'), Icons.volume_off_outlined),
    ];
    return BzBox(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.spa_outlined, color: BzColors.lime, size: 20),
          const SizedBox(width: 6),
          Text(s.t('sounds'), style: bzBody.copyWith(fontWeight: FontWeight.w800)),
          const Spacer(),
          if (status != null) Flexible(child: Text(status, style: bzSmall.copyWith(color: statusColor), maxLines: 1, overflow: TextOverflow.ellipsis)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          for (final (i, it) in items.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              flex: it.$1 == null ? 3 : 4,
              child: BzChoice(
                key: ValueKey('sound_${it.$1?.name ?? 'off'}'),
                label: it.$2,
                icon: it.$3,
                selected: sound == it.$1,
                onTap: () => selectSound(it.$1),
              ),
            ),
          ],
        ]),
        Row(children: [
          const Icon(Icons.volume_down, color: BzColors.muted, size: 22),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: BzColors.lime,
                inactiveTrackColor: BzColors.line,
                thumbColor: BzColors.lime,
                overlayColor: BzColors.lime.withValues(alpha: 0.12),
                trackHeight: 4,
              ),
              child: Slider(
                key: const ValueKey('bz_volume'),
                value: volume,
                label: s.t('volume'),
                onChanged: sound == null
                    ? null
                    : (v) {
                        setState(() => volume = v);
                        _player.setVolume(v);
                      },
              ),
            ),
          ),
          const Icon(Icons.volume_up, color: BzColors.muted, size: 22),
        ]),
      ]),
    );
  }

  Widget _gameTabs() {
    final tabs = [
      (BreakGame.wordSudoku, s.t('game_sudoku'), Icons.grid_view_rounded),
      (BreakGame.sliding, s.t('game_slide'), Icons.apps),
      (BreakGame.shapes, s.t('game_shapes'), Icons.category_outlined),
    ];
    return Row(children: [
      for (final (i, t) in tabs.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: BzChoice(
            key: ValueKey('tab_${t.$1.name}'),
            label: t.$2,
            icon: t.$3,
            selected: game == t.$1,
            onTap: () => setState(() => game = t.$1),
          ),
        ),
      ],
    ]);
  }

  Widget _finishCard() {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOut,
      builder: (context, v, child) => Opacity(opacity: v, child: child),
      child: Container(
        color: BzColors.bg.withValues(alpha: 0.94),
        padding: const EdgeInsets.all(24),
        alignment: Alignment.center,
        child: BzBox(
          padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
          border: BzColors.lime.withValues(alpha: 0.45),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: BzColors.limeDark,
                border: Border.all(color: BzColors.lime, width: 2),
              ),
              child: const Icon(Icons.check_rounded, color: BzColors.lime, size: 50),
            ),
            const SizedBox(height: 18),
            Text(s.t('finish_title'), key: const ValueKey('bz_finish'), textAlign: TextAlign.center, style: bzH1),
            const SizedBox(height: 8),
            Text(s.t('finish_body'), textAlign: TextAlign.center, style: bzSmall.copyWith(fontSize: 15)),
            const SizedBox(height: 22),
            BzButton(
              key: const ValueKey('bz_back'),
              label: s.t('back_to_study'),
              icon: Icons.menu_book_rounded,
              onPressed: _back,
            ),
          ]),
        ),
      ),
    );
  }
}
