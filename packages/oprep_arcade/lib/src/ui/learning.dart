import 'package:oprep_style/plain.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../audio/sfx_synth.dart';
import '../core/catalog.dart';
import '../core/progress.dart';
import 'common.dart';
import 'confetti.dart';
import 'env.dart';
import 'theme.dart';

// ======================= winding path =======================

class PathNode {
  const PathNode({
    required this.color,
    required this.glyph,
    required this.title,
    this.subtitle,
    this.stars = 0,
    this.maxStars = 3,
    this.locked = false,
    this.current = false,
    this.badge,
    this.onTap,
  });
  final Color color;
  final String glyph;
  final String title;
  final String? subtitle;
  final int stars;
  final int maxStars;
  final bool locked;
  final bool current;
  final String? badge;
  final VoidCallback? onTap;
}

/// A colourful zig-zag path of round nodes (track map / level ladder).
class WindingPath extends StatelessWidget {
  const WindingPath({super.key, required this.nodes, this.header, this.footer, this.rowHeight = 96});
  final List<PathNode> nodes;
  final Widget? header;
  final Widget? footer;
  final double rowHeight;

  static const _xs = [0.5, 0.74, 0.5, 0.26];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: nodes.length + 2,
          itemBuilder: (_, i) {
            if (i == 0) return header ?? const SizedBox(height: 8);
            if (i == nodes.length + 1) return footer ?? const SizedBox.shrink();
            final k = i - 1;
            final x = _xs[k % _xs.length] * w;
            final px = k == 0 ? null : _xs[(k - 1) % _xs.length] * w;
            return SizedBox(
              height: rowHeight,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(child: CustomPaint(painter: _Connector(px, x, nodes[k].locked ? AC.line : nodes[k].color, rowHeight))),
                  _NodeView(node: nodes[k], x: x, width: w, rowHeight: rowHeight),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _Connector extends CustomPainter {
  _Connector(this.px, this.x, this.color, this.h);
  final double? px;
  final double x;
  final Color color;
  final double h;
  @override
  void paint(Canvas canvas, Size size) {
    if (px == null) return;
    final p = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(px!, -h / 2 + 30)
      ..cubicTo(px!, 0, x, 0, x, h / 2 - 30);
    // dashed
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + 10, m.length)), p);
        d += 18;
      }
    }
  }

  @override
  bool shouldRepaint(_Connector old) => old.px != px || old.x != x || old.color != color;
}

class _NodeView extends StatelessWidget {
  const _NodeView({required this.node, required this.x, required this.width, required this.rowHeight});
  final PathNode node;
  final double x;
  final double width;
  final double rowHeight;

  @override
  Widget build(BuildContext context) {
    const d = 58.0;
    final left = x < width / 2 - 1;
    final center = (x - width / 2).abs() < 1;
    final textOnRight = left || center;
    // सफ़ेद: सितारा पा चुका पायदान हरा (पूरा), बाकी नीले
    final c = node.locked ? AC.line : (Plain.on && node.stars > 0 ? Plain.green : node.color);
    final circle = Semantics(
      button: true,
      label: node.title,
      child: OpGesture(
        onTap: node.onTap,
        child: Container(
          width: d,
          height: d,
          // v0.5.1: गोल नहीं — कटे कोनों वाला तिरछा-सा पत्थर (सीढ़ी का पायदान), ऊपर से चमक, नीचे गहरा होंठ
          decoration: ShapeDecoration(
            shape: ChamferShape(
              cut: 15,
              side: BorderSide(color: node.current ? AC.text : Color.lerp(c, AC.bg, 0.4)!, width: node.current ? 3 : 2),
            ),
            gradient: node.locked
                ? null
                : OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [opShade(c, Colors.white, Duo.light ? 0.1 : 0.3), c, Color.lerp(c, Duo.light ? Colors.black : AC.bg, Duo.light ? 0.15 : 0.4)!]),
            color: node.locked ? AC.card : null,
            shadows: [
              OpGlow(color: Color.lerp(c, AC.bg, 0.55)!, offset: const Offset(0, 5)),
              if (node.current) OpGlow(color: c.withValues(alpha: 0.45), blurRadius: 18, spreadRadius: 2),
            ],
          ),
          alignment: Alignment.center,
          child: node.locked
              ? const Icon(Icons.lock_rounded, color: AC.faint, size: 24)
              : FittedBox(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      node.glyph,
                      style: numStyle(24, color: AC.bg, weight: FontWeight.w800),
                    ),
                  ),
                ),
        ),
      ),
    );
    // समीक्षा 10: 320 पर "Mixed · 404 sentences" दाएँ किनारे को छूता था (लेबल 10 हटकर शुरू, पर चौड़ाई में केवल 16 घटे) —
    // अब किनारे तक कम-से-कम 16 की जगह।
    final labelW = textOnRight ? width - x - d / 2 - 26 : x - d / 2 - 26;
    final label = SizedBox(
      width: math.max(80, labelW),
      child: OpGesture(
        onTap: node.onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          crossAxisAlignment: textOnRight ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (node.badge != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Chip2(node.badge!, color: AC.lime),
              ),
            // समीक्षा 09 (English): "Percent ↔ fractio…" कटता था — 3 पंक्ति तक, और ऊँचाई कम पड़े तो पूरा लेबल थोड़ा छोटा (नीचे FittedBox)
            Text(
              // "2-digit" जैसे शब्द hyphen पर नहीं टूटते (word joiner) — पंक्ति केवल खाली जगह पर बदले
              node.title.replaceAllMapped(RegExp(r'(\w)-(\w)'), (m) => '${m[1]}-\u2060${m[2]}'),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textAlign: textOnRight ? TextAlign.left : TextAlign.right,
              style: body.copyWith(color: node.locked ? AC.faint : AC.text, fontWeight: FontWeight.w800, height: 1.2).pg,
            ),
            // छोटा फ़ोन (320): कटने ("… 20 वा…") की जगह थोड़ा छोटा होकर पूरा दिखे
            if (node.subtitle != null)
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: textOnRight ? Alignment.centerLeft : Alignment.centerRight,
                child: Text(
                  node.subtitle!,
                  maxLines: 1,
                  style: tiny.copyWith(color: node.locked ? AC.faint : AC.muted).pg,
                ),
              ),
            if (node.maxStars > 0 && !node.locked) StarRow(node.stars, size: 15, max: node.maxStars),
          ],
        ),
      ),
    );
    return Positioned(
      left: 0,
      right: 0,
      top: (rowHeight - d) / 2,
      height: d,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(left: x - d / 2, top: 0, child: circle),
          Positioned(
            left: textOnRight ? x + d / 2 + 10 : null,
            right: textOnRight ? null : width - x + d / 2 + 10,
            top: -6,
            bottom: -6,
            child: Align(
              alignment: textOnRight ? Alignment.centerLeft : Alignment.centerRight,
              child: FittedBox(fit: BoxFit.scaleDown, alignment: textOnRight ? Alignment.centerLeft : Alignment.centerRight, child: label),
            ),
          ),
        ],
      ),
    );
  }
}

// ======================= mode buttons =======================

/// v0.5.1 (निदेशक): एक लेवल के तीन काम — [labels] असली गतिविधि के नाम (शब्द-भंडार: फ़्लैश कार्ड्स / मैचिंग / MCQ),
/// null = सीखें / अभ्यास / परीक्षा। तिरछे आयताकार, कम ऊँचे (46–48dp), रंग = अर्थ (नीला सीखना, हरा अभ्यास, सुनहरा परीक्षा)।
/// [vertical] = popup में पूरी चौड़ाई की तीन पंक्तियाँ; नहीं तो एक पंक्ति में तीन।
class ModeButtons extends StatelessWidget {
  const ModeButtons({super.key, required this.env, required this.onMode, this.testLocked = false, this.targetText, this.labels, this.icons, this.vertical = false});
  final ArcadeEnv env;
  final void Function(ArcadePlayMode) onMode;
  final bool testLocked;
  final String? targetText;
  final List<String>? labels;
  final List<IconData>? icons;
  final bool vertical;

  static const modes = [ArcadePlayMode.learn, ArcadePlayMode.practice, ArcadePlayMode.test];
  static const colors = [AC.blue, AC.green, AC.lime];
  static const defaultIcons = [Icons.menu_book_rounded, Icons.edit_note_rounded, Icons.bolt_rounded];

  String _cost(ArcadePlayMode m) {
    final s = env.s;
    if (env.isMission && !env.missionDone) return s.t('cost.free');
    final c = env.chargePreview?.call(m) ?? env.info.energyFor(m);
    return c == 0 ? s.t('cost.free') : s.f('cost.n', {'n': c});
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final names = labels ?? [s.t('gym.learn'), s.t('gym.practice'), s.t('gym.test')];
    final ics = icons ?? defaultIcons;
    Widget b(int k) => _ModeBtn(
      key: ValueKey('mode_${modes[k].name}'),
      label: names[k],
      cost: _cost(modes[k]),
      icon: ics[k],
      color: colors[k],
      wide: vertical,
      onTap: () => onMode(modes[k]),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (vertical)
          for (var k = 0; k < 3; k++) Padding(padding: EdgeInsets.only(top: k == 0 ? 0 : 8), child: b(k))
        else
          Row(
            children: [
              Expanded(child: b(0)),
              const SizedBox(width: 6),
              Expanded(child: b(1)),
              const SizedBox(width: 6),
              Expanded(child: b(2)),
            ],
          ),
        if (targetText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              targetText!,
              textAlign: TextAlign.center,
              style: tiny.copyWith(color: AC.muted),
            ),
          ),
      ],
    );
  }
}

class _ModeBtn extends StatelessWidget {
  const _ModeBtn({super.key, required this.label, required this.cost, required this.icon, required this.color, required this.wide, required this.onTap});
  final String label, cost;
  final IconData icon;
  final Color color;
  final bool wide;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = SlantBorder(slant: 9, side: BorderSide(color: color.withValues(alpha: 0.75), width: 1.4));
    final fill = OpLinear(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color.lerp(AC.card, color, 0.26)!, Color.lerp(AC.card2, color, 0.10)!],
    );
    final costTag = Text(cost, maxLines: 1, style: tiny.copyWith(color: color, fontWeight: FontWeight.w800, height: 1.1));
    final child = wide
        ? Row(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: h3.copyWith(height: 1.15)),
              ),
              const SizedBox(width: 8),
              OpTag(cost, fg: color),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: color, size: 20),
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: color, size: 16),
                    const SizedBox(width: 4),
                    Text(label, maxLines: 1, style: body.copyWith(fontWeight: FontWeight.w800, height: 1.15)),
                  ],
                ),
              ),
              costTag,
            ],
          );
    return Semantics(
      button: true,
      label: label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: wide ? 48 : 48),
            padding: EdgeInsets.symmetric(horizontal: wide ? 16 : 10, vertical: 4),
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              shape: shape,
              gradient: fill,
              shadows: [OpGlow(color: opShade(color, Colors.black, 0.7), offset: const Offset(0, 3))],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// v0.5.1 (निदेशक): खुले स्टेज को छूते ही popup — तीनों काम यहीं। बंद स्टेज = छोटा संदेश ([showLockedStage])।
Future<void> showModeSheet(
  BuildContext context, {
  required ArcadeEnv env,
  required String title,
  required Color color,
  required void Function(ArcadePlayMode) onMode,
  int stars = 0,
  String? targetText,
  List<String>? labels,
  List<IconData>? icons,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: OpCard(
          key: const ValueKey('mode_sheet'),
          edge: color.withValues(alpha: 0.8),
          edgeWidth: 1.6,
          glow: true,
          cut: 14,
          pad: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Flexible(child: GoldRibbon(title, icon: Icons.flag_rounded)),
                  const Spacer(),
                  StarRow(stars, size: 18),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
                child: Text(env.s.t('lad.choose'), style: small.copyWith(color: AC.muted, fontWeight: FontWeight.w700)),
              ),
              ModeButtons(
                env: env,
                vertical: true,
                labels: labels,
                icons: icons,
                targetText: targetText,
                onMode: (m) {
                  Navigator.of(ctx).pop();
                  onMode(m);
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// बंद स्टेज छूने पर छोटा संदेश (popup नहीं)
void showLockedStage(BuildContext context, ArcadeEnv env) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: const ValueKey('stage_locked'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1600),
        backgroundColor: AC.card2,
        shape: const ChamferShape(cut: 8, side: BorderSide(color: AC.line)),
        content: Row(
          children: [
            const Icon(Icons.lock_rounded, color: AC.muted, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(env.s.t('lad.lockedPrev'), style: body)),
          ],
        ),
      ),
    );
}

/// सीढ़ी के नीचे की पट्टी: चुने स्टेज का नाम + तारे, संकेत "इनमें से चुनें", फिर तीन पतले बटन।
class LevelDock extends StatelessWidget {
  const LevelDock({
    super.key,
    required this.env,
    required this.color,
    required this.title,
    required this.locked,
    required this.onMode,
    this.stars = 0,
    this.lead,
    this.targetText,
    this.labels,
    this.icons,
  });
  final ArcadeEnv env;
  final Color color;
  final String title;
  final bool locked;
  final void Function(ArcadePlayMode) onMode;
  final int stars;
  final Widget? lead;
  final String? targetText;
  final List<String>? labels;
  final List<IconData>? icons;

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    return Container(
      key: const ValueKey('level_dock'),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      decoration: BoxDecoration(
        gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.cardGrad),
        border: Border(top: BorderSide(color: color.withValues(alpha: 0.7), width: 2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (lead != null) ...[lead!, const SizedBox(width: 8)],
              Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: h3)),
              StarRow(stars, size: 17),
            ],
          ),
          const SizedBox(height: 4),
          if (locked)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.lock_rounded, color: AC.muted, size: 18),
                  const SizedBox(width: 6),
                  Flexible(child: Text(s.t('lad.lockedPrev'), style: body.copyWith(color: AC.muted))),
                ],
              ),
            )
          else ...[
            Row(
              children: [
                Icon(Icons.south_rounded, size: 14, color: color),
                const SizedBox(width: 4),
                Text(s.t('lad.choose'), key: const ValueKey('dock_hint'), style: small.copyWith(color: color, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 6),
            ModeButtons(env: env, onMode: onMode, targetText: targetText, labels: labels, icons: icons),
          ],
        ],
      ),
    );
  }
}

// ======================= MCQ runner =======================

class McqItem {
  const McqItem({
    required this.prompt,
    required this.options,
    required this.answer,
    this.ask,
    this.hint,
    this.explain,
    this.reviewKey,
    this.numeric = false,
    this.isReview = false,
  });
  final String prompt;
  final String? ask;
  final List<String> options;
  final int answer;
  final String? hint;
  final String? explain;
  final String? reviewKey;
  final bool numeric;
  final bool isReview;
}

class McqStats {
  McqStats({this.correct = 0, this.total = 0, this.totalMs = 0, this.score = 0, this.bestStreak = 0});
  int correct;
  int total;
  int totalMs;
  int score;
  int bestStreak;
}

enum McqMode { practice, test }

/// Runs a list of MCQs. Practice: untimed, hint button, explanation after each answer.
/// Test: per-question timer, fast taps, close distractors; average time is measured.
class McqRunner extends StatefulWidget {
  const McqRunner({
    super.key,
    required this.env,
    required this.items,
    required this.mode,
    required this.onDone,
    this.targetSec,
    this.accent = AC.lime,
    this.initialIndex = 0,
    this.debugShowHint = false,
    this.debugAnswered,
    this.watermark,
  });

  /// Big faint symbol in the prompt card (e.g. the track's "×").
  final String? watermark;
  final ArcadeEnv env;
  final List<McqItem> items;
  final McqMode mode;
  final double? targetSec;
  final Color accent;
  final void Function(McqStats) onDone;
  final int initialIndex;

  /// Goldens: open with the hint visible / with an option already chosen.
  final bool debugShowHint;
  final int? debugAnswered;

  @override
  State<McqRunner> createState() => _McqRunnerState();
}

class _McqRunnerState extends State<McqRunner> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late int _i = widget.initialIndex;
  int? _picked;
  bool _showHint = false;
  bool _timedOut = false;
  int _streak = 0;
  final McqStats _stats = McqStats();
  late final AnimationController _timer;
  final Stopwatch _sw = Stopwatch();
  Timer? _advance;
  int _confetti = 0;

  bool get _test => widget.mode == McqMode.test;
  double get _limit => ((widget.targetSec ?? 8) * 2.5).clamp(8.0, 40.0);
  McqItem get _q => widget.items[_i];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer =
        AnimationController(
          vsync: this,
          duration: Duration(milliseconds: (_limit * 1000).round()),
          animationBehavior: AnimationBehavior.preserve,
        )..addStatusListener((st) {
          if (st == AnimationStatus.completed && _picked == null) _timeout();
        });
    _showHint = widget.debugShowHint;
    _picked = widget.debugAnswered;
    _startQuestion();
  }

  void _startQuestion() {
    _sw
      ..reset()
      ..start();
    if (_test && _picked == null) _timer.forward(from: 0);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_picked == null) {
        _sw.start();
        if (_test) _timer.forward();
      }
    } else {
      _sw.stop();
      _timer.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _advance?.cancel();
    _timer.dispose();
    super.dispose();
  }

  void _record(bool ok) {
    final env = widget.env;
    _sw.stop();
    _timer.stop();
    final ms = math.min(_sw.elapsedMilliseconds, (_limit * 1000).round());
    _stats
      ..total += 1
      ..totalMs += ms;
    if (ok) {
      _stats.correct++;
      _streak++;
      _stats.bestStreak = math.max(_stats.bestStreak, _streak);
      final t = widget.targetSec ?? 8;
      _stats.score += 10 + (_test ? math.max(0, ((t * 1000 - ms) / 1000 * 2).round()) : 0);
      env.correct++;
      env.good();
      if (_q.reviewKey != null) env.progress.reviewCorrect(_q.reviewKey!);
      if (_streak > 0 && _streak % 5 == 0) {
        _confetti++;
        env.sfx(Sfx.win);
      }
    } else {
      _streak = 0;
      env.wrong++;
      env.bad();
      if (_q.reviewKey != null) env.progress.reviewWrong(_q.reviewKey!);
    }
  }

  void _pick(int k) {
    if (_picked != null) return;
    final ok = k == _q.answer;
    setState(() => _picked = k);
    _record(ok);
    if (_test) {
      _advance = Timer(Duration(milliseconds: ok ? 550 : 1500), _next);
    } else if (ok) {
      _advance = Timer(Duration(milliseconds: (_q.explain ?? _q.hint) == null ? 650 : 1600), _next);
    }
  }

  void _timeout() {
    if (_picked != null) return;
    setState(() {
      _picked = -1;
      _timedOut = true;
    });
    _record(false);
    _advance = Timer(const Duration(milliseconds: 1500), _next);
  }

  void _next() {
    _advance?.cancel();
    if (!mounted) return;
    if (_i + 1 >= widget.items.length) {
      widget.onDone(_stats);
      return;
    }
    setState(() {
      _i++;
      _picked = null;
      _showHint = false;
      _timedOut = false;
    });
    _startQuestion();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.env.s;
    final q = _q;
    final answered = _picked != null;
    final short = q.options.every((o) => o.length <= 12);
    OptionState st(int k) {
      if (!answered) return OptionState.idle;
      if (k == q.answer) return OptionState.correct;
      if (k == _picked) return OptionState.wrong;
      return OptionState.dim;
    }

    Widget opt(int k) => OptionTile(text: q.options[k], numeric: q.numeric, big: short, state: st(k), onTap: answered ? null : () => _pick(k));

    final feedback = !answered
        ? null
        : (_picked == q.answer
              ? (!_test ? (q.explain ?? q.hint) : null)
              : '${_timedOut ? '${s.t('q.timeout')} · ' : ''}${s.f('q.correctWas', {'a': q.options[q.answer]})}${q.explain != null ? '\n${q.explain}' : (q.hint != null ? '\n${q.hint}' : '')}');

    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // v0.5.1 (निदेशक): बाकी MCQ जैसा — सुनहरी तिरछी "प्रश्न n / N" पट्टी (still = कम गति वाले फ़ोन/टेस्ट)
              Row(
                children: [
                  Flexible(
                    child: QuestionBand(
                      s.f('gym.qOf', {'a': _i + 1, 'b': widget.items.length}),
                      key: const ValueKey('mcq_band'),
                      size: 16,
                      still: widget.env.reduceMotion || widget.env.hooks.liteEffects,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (q.isReview)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Chip2(s.t('gym.reviewTag'), color: AC.orange, icon: Icons.replay_rounded),
                    ),
                  if (_streak >= 2) Chip2(s.f('dash.streak', {'n': _streak}), color: AC.lime, icon: Icons.local_fire_department_rounded),
                ],
              ),
              const SizedBox(height: 6),
              if (_test)
                AnimatedBuilder(
                  animation: _timer,
                  builder: (_, _) {
                    final left = 1 - _timer.value;
                    return Meter(value: left, color: left > 0.35 ? widget.accent : AC.orange, height: 8);
                  },
                )
              else
                Meter(value: (_i + (answered ? 1 : 0)) / widget.items.length, color: widget.accent.withValues(alpha: 0.6), height: 8, graded: true),
              const SizedBox(height: 10),
              Expanded(
                flex: 5,
                child: Panel(
                  color: AC.card,
                  border: widget.accent.withValues(alpha: 0.35),
                  padding: EdgeInsets.zero,
                  child: Stack(
                    children: [
                      if (widget.watermark != null)
                        Positioned(
                          right: -6,
                          bottom: -30,
                          child: Text(widget.watermark!, style: numStyle(150, color: widget.accent.withValues(alpha: 0.07))),
                        ),
                      Positioned(
                        left: 0,
                        top: 0,
                        right: 0,
                        height: 4,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: OpLinear(colors: [widget.accent.withValues(alpha: 0), widget.accent, widget.accent.withValues(alpha: 0)]),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (q.ask != null)
                              Text(
                                q.ask!,
                                textAlign: TextAlign.center,
                                style: small.copyWith(color: widget.accent, fontWeight: FontWeight.w700),
                              ),
                            Flexible(
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 320),
                                    child: Text(
                                      q.prompt,
                                      textAlign: TextAlign.center,
                                      style: q.numeric ? numStyle(q.prompt.length > 14 ? 34 : 52) : h1.copyWith(fontSize: q.prompt.length > 40 ? 20 : 24),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (!_test && !answered && q.hint != null)
                              _showHint
                                  ? _HintBox(text: q.hint!, title: s.t('btn.hint'))
                                  : Align(
                                      child: GhostButton(
                                        label: s.t('btn.hint'),
                                        icon: Icons.lightbulb_outline_rounded,
                                        color: AC.yellow,
                                        onTap: () {
                                          widget.env.sfx(Sfx.tap);
                                          setState(() => _showHint = true);
                                        },
                                      ),
                                    ),
                            if (feedback != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  feedback,
                                  textAlign: TextAlign.center,
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                  style: small.copyWith(color: _picked == q.answer ? AC.green : AC.redText, fontWeight: FontWeight.w700),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (short && q.options.length == 4)
                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: opt(0)),
                        const SizedBox(width: 10),
                        Expanded(child: opt(1)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: opt(2)),
                        const SizedBox(width: 10),
                        Expanded(child: opt(3)),
                      ],
                    ),
                  ],
                )
              else
                Column(
                  children: [for (var k = 0; k < q.options.length; k++) Padding(padding: const EdgeInsets.only(bottom: 8), child: opt(k))],
                ),
              if (!_test && answered && _picked != q.answer)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: PillButton(label: s.t('btn.next'), icon: Icons.arrow_forward_rounded, onTap: _next),
                ),
            ],
          ),
        ),
        Positioned.fill(child: ConfettiBurst(trigger: _confetti)),
      ],
    );
  }
}

class _HintBox extends StatelessWidget {
  const _HintBox({required this.text, required this.title});
  final String text;
  final String title;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 6),
    padding: const EdgeInsets.all(10),
    decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: AC.yellow.withValues(alpha: 0.6))), color: AC.yellowBg),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.lightbulb_rounded, color: AC.yellow, size: 18),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: numStyle(
              14,
              color: AC.text,
              weight: FontWeight.w500,
            ).copyWith(height: 1.35, fontFamily: 'Mukta', fontFamilyFallback: const ['SpaceGrotesk']),
          ),
        ),
      ],
    ),
  );
}

// ======================= level result =======================

class LevelResultView extends StatelessWidget {
  const LevelResultView({
    super.key,
    required this.env,
    required this.outcome,
    required this.stats,
    this.targetSec,
    required this.onRetry,
    required this.onContinue,
    this.practice = false,
  });
  final ArcadeEnv env;
  final LevelOutcome? outcome;
  final McqStats stats;
  final double? targetSec;
  final VoidCallback onRetry;
  final VoidCallback onContinue;
  final bool practice;

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final acc = stats.total == 0 ? 0 : (stats.correct * 100 / stats.total).round();
    final avg = stats.total == 0 ? 0.0 : stats.totalMs / stats.total / 1000;
    final passed = outcome?.passed ?? false;
    final title = practice
        ? s.f('gym.practiceDone', {'a': stats.correct, 'b': stats.total})
        : (passed ? s.t('gym.passed') : (targetSec == null ? s.t('gym.notPassedAcc') : s.f('gym.notPassed', {'s': targetSec!.toStringAsFixed(0)})));
    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle, // oval-ok: सजावटी परिणाम-गोला (बटन नहीं)
                    color: (passed || practice ? AC.lime : AC.orange).withValues(alpha: 0.15),
                    border: Border.all(color: passed || practice ? AC.lime : AC.orange, width: 3),
                  ),
                  child: Icon(
                    passed ? Icons.emoji_events_rounded : (practice ? Icons.check_rounded : Icons.fitness_center_rounded),
                    size: 50,
                    color: passed || practice ? AC.lime : AC.orange,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (!practice && outcome != null) Center(child: StarRow(outcome!.stars, size: 40)),
              const SizedBox(height: 8),
              Text(title, textAlign: TextAlign.center, style: h2),
              if (outcome?.unlockedNext ?? false)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    s.t('gym.unlocked'),
                    textAlign: TextAlign.center,
                    style: body.copyWith(color: AC.lime),
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  StatBox(label: s.t('gym.acc'), value: '$acc%', color: acc >= 80 ? AC.green : AC.orange),
                  const SizedBox(width: 8),
                  StatBox(
                    label: s.t('gym.avg'),
                    value: s.f('sec', {'s': avg.toStringAsFixed(1)}),
                    color: targetSec == null || avg <= targetSec! ? AC.green : AC.orange,
                  ),
                  const SizedBox(width: 8),
                  StatBox(label: s.t('res.score'), value: '${stats.score}', color: AC.lime),
                ],
              ),
              const SizedBox(height: 20),
              PillButton(label: s.t('btn.continue'), icon: Icons.arrow_forward_rounded, onTap: onContinue),
              const SizedBox(height: 10),
              GhostButton(label: s.t('btn.retry'), icon: Icons.replay_rounded, onTap: onRetry),
            ],
          ),
        ),
        if (passed) const Positioned.fill(child: ConfettiBurst(trigger: 1, autoPlay: true)),
      ],
    );
  }
}
