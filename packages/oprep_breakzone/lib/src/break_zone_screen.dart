import 'dart:async';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show SlantBorder, ChamferShape;

import 'logic/break_timer.dart';
import 'strings.dart';
import 'ui/bz_ui.dart';
import 'ui/shape_game.dart';
import 'ui/sliding_game.dart';
import 'ui/word_sudoku_game.dart';

/// ब्रेक ज़ोन के तीन खेल।
enum BreakGame { wordSudoku, sliding, shapes }

/// ब्रेक ज़ोन — 5 मिनट का आराम: तीन छोटे खेल + उलटी गिनती।
/// 19 दिसं 2026 (निदेशक, APK v0.5.0): संगीत/प्रकृति-आवाज़ें पूरी तरह हटाईं ("सब बेकार है") — कोई चयन, प्लेयर,
/// आवाज़-पट्टी नहीं। लेआउट नया: पतला हेडर (✕ · नाम · तिरछी उलटी-गिनती चिप + पतली रेखा), आड़े तिरछे खेल-बटन।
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

  /// खेलों की मिलावट दोहराने लायक़ बनाने के लिए (tests/screenshots)।
  final int? seed;

  @override
  State<BreakZoneScreen> createState() => BreakZoneScreenState();
}

class BreakZoneScreenState extends State<BreakZoneScreen> with WidgetsBindingObserver {
  late final BzStrings s = BzStrings(widget.lang);
  late final Random _rnd = Random(widget.seed);
  late final BreakCountdown countdown;
  Timer? _ticker;

  late BreakGame game = widget.initialGame;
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
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());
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
    widget.onFinished?.call();
  }

  void _back() {
    if (_closed) return;
    _closed = true;
    if (widget.onBackToStudy != null) {
      widget.onBackToStudy!();
    } else {
      Navigator.maybePop(context);
    }
    // अगर host ने स्क्रीन नहीं हटाई तो बटन फिर से काम करे।
    Future<void>.delayed(const Duration(milliseconds: 600), () => _closed = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _tick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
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
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _gameTabs(),
                  const SizedBox(height: 10),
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
    return Container(
      decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF15233A), BzColors.bg])),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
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
            const SizedBox(width: 2),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(s.t('title'), maxLines: 1, overflow: TextOverflow.ellipsis, style: bzH2.copyWith(fontSize: 19)),
                Text(s.t('subtitle'), style: bzSmall.copyWith(fontSize: 12.5), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            const SizedBox(width: 8),
            Semantics(
              label: s.t('time_left'),
              value: BreakCountdown.format(left),
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: const ShapeDecoration(
                  shape: SlantBorder(slant: 8, side: BorderSide(color: BzColors.lime, width: 1.4)),
                  color: BzColors.limeDark,
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.timer_outlined, size: 17, color: BzColors.lime),
                  const SizedBox(width: 5),
                  Text(BreakCountdown.format(left), key: const ValueKey('bz_time'), style: bzNum(18, color: BzColors.lime)),
                ]),
              ),
            ),
          ]),
        ),
        // बचा समय — पतली रेखा (बाएँ से घटती)
        Container(
          height: 3,
          color: BzColors.line,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(widthFactor: (1 - prog).clamp(0.0, 1.0), heightFactor: 1, child: const ColoredBox(color: BzColors.lime)),
        ),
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
        if (i > 0) const SizedBox(width: 6),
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
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
          border: BzColors.lime.withValues(alpha: 0.45),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 64,
              height: 64,
              decoration: const ShapeDecoration(
                shape: ChamferShape(cut: 12, side: BorderSide(color: BzColors.lime, width: 2)),
                color: BzColors.limeDark,
              ),
              child: const Icon(Icons.check_rounded, color: BzColors.lime, size: 40),
            ),
            const SizedBox(height: 14),
            Text(s.t('finish_title'), key: const ValueKey('bz_finish'), textAlign: TextAlign.center, style: bzH1),
            const SizedBox(height: 8),
            Text(s.t('finish_body'), textAlign: TextAlign.center, style: bzSmall.copyWith(fontSize: 15)),
            const SizedBox(height: 16),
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
