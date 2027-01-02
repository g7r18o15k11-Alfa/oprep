// The game look of the first page: the start button, the player's name plate, the last run.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../format.dart';
import '../models.dart';
import 'watch_faces.dart' show LcdDigits;
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../screens/home_widgets.dart' show PFit, verdictText;
import '../strings.dart';
import '../theme.dart';
import 'emboss.dart';
import 'watch_ui.dart';

/// Small, raised, with a slow glow around it. 56 high and never less than 150 wide: easy to press, not a full strip.
class StartBtn extends StatefulWidget {
  const StartBtn({super.key, required this.label, required this.onTap});
  final String label;

  /// null = off
  final VoidCallback? onTap;
  @override
  State<StartBtn> createState() => _StartBtnState();
}

class _StartBtnState extends State<StartBtn> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(StartBtn old) {
    super.didUpdateWidget(old);
    _run();
  }

  void _run() {
    final still = MediaQuery.disableAnimationsOf(context) || Plain.on || widget.onTap == null;
    if (still) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static const _shape = ChamferShape(cut: 14);

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null, white = Plain.on;
    final ink = !on ? const Duo(0xFFB6BED6, 0xFF54451C, 0xFF46536A) : (white ? const Color(0xFFFFFFFF) : G.onGold);
    final fill = !on
        ? const [Duo(0xFF2B3147, 0xFFE4DCC4, 0xFFF3F6FA), Duo(0xFF1C2133, 0xFFD8CFB4, 0xFFF3F6FA)]
        : const [Duo(0xFFFFF0A8, 0xFFFFF0A8, 0xFF157A3C), Duo(0xFFFFB300, 0xFFFFB300, 0xFF157A3C), Duo(0xFFE06C00, 0xFFE06C00, 0xFF157A3C)];
    final face = Container(
      height: 52,
      decoration: ShapeDecoration(
        shape: _shape,
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fill),
        shadows: on ? const [OpGlow(color: Color(0xFF8A3E00), offset: Offset(0, 5))] : null,
      ),
      child: CustomPaint(
        painter: on ? const Emboss(_shape, depth: 5, light: .7) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(shape: BoxShape.circle, color: !on ? null : (white ? const Color(0xFFFFFFFF) : const Color(0xFF3A1D00))),
              child: Icon(Icons.play_arrow_rounded, size: 26, color: !on ? ink : (white ? const Color(0xFF157A3C) : const Color(0xFFFFD84D))),
            ),
            const SizedBox(width: 8),
            Flexible(child: PFit(Text(widget.label, style: wRow.copyWith(color: ink, fontSize: 20, fontWeight: FontWeight.w800)), alignment: Alignment.center)),
          ]),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 9),
      child: Tap(
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _c,
          child: face,
          builder: (_, child) => CustomPaint(painter: on && !white ? _Glow(_c.value) : null, child: child),
        ),
      ),
    );
  }
}

class _Glow extends CustomPainter {
  const _Glow(this.t);
  final double t;
  @override
  void paint(Canvas c, Size z) {
    final p = const ChamferShape(cut: 14).getOuterPath((Offset.zero & z).inflate(1.5 + 2.5 * t));
    c.drawPath(
        p,
        Paint()
          ..color = G.gold2.withValues(alpha: .25 + .55 * t)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 + 1.5 * t);
  }

  @override
  bool shouldRepaint(_Glow o) => o.t != t;
}

/// The runner's name as on a game's player card.
class PlayerTag extends StatelessWidget {
  const PlayerTag(this.name, {super.key, this.height = 36});
  final String name;
  final double height;
  @override
  Widget build(BuildContext context) {
    const shape = SlantBorder(slant: 10, side: BorderSide(color: Duo(0xFFFFC940, 0xFFB87400, 0xFF1457B8), width: 1.6));
    return Semantics(
      header: true,
      child: Container(
        height: height,
        decoration: const ShapeDecoration(
          shape: shape,
          gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFFB3202A, 0xFFB3202A, 0xFFFFFFFF), Duo(0xFF5A0B22, 0xFF7A1020, 0xFFFFFFFF)]),
          shadows: [OpGlow(color: Color(0x99000000), offset: Offset(0, 3))],
        ),
        child: CustomPaint(
          painter: const Emboss(SlantBorder(slant: 10), depth: 3.5),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.bolt_rounded, size: 20, color: Plain.on ? Plain.green : const Color(0xFFFFE27A)),
              const SizedBox(width: 6),
              Flexible(
                child: PFit(Text(name,
                    style: wTitle.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .6,
                        color: Plain.on ? Plain.green : const Color(0xFFFFF3C4),
                        shadows: Plain.on ? null : const [OpTextGlow(color: Color(0xCC000000), offset: Offset(0, 2), blurRadius: 1)]))),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "पिछली दौड़ 5:32, 30 अंक" beside the start button.
class LastRunCard extends StatelessWidget {
  const LastRunCard({super.key, required this.s, required this.run, required this.onTap});
  final PStrings s;
  final RunSession run;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sec = ((run.targetTimeMs ?? run.elapsedMs) / 1000).floor();
    final (word, color) = switch ((run.passed, run.marks)) {
      (false, _) => (s.t('fail'), PC.redText),
      (_, final m?) => (s.f('marks_n', {'n': m}), PC.greenText),
      (true, _) => (s.t('pass'), PC.greenText),
      _ => (fmtDistance(s, run.distanceMeters), PC.muted),
    };
    return Tap(
      onTap: onTap,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        decoration: const ShapeDecoration(color: WC.box, shape: ChamferShape(cut: 10, side: BorderSide(color: WC.boxLine, width: 1.2))),
        child: PFit(Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.t('last_run'), style: wTiny.copyWith(color: WC.title)),
          Text.rich(TextSpan(children: [
            TextSpan(text: s.f('last_run_time', {'m': sec ~/ 60, 's': sec % 60}), style: wSmall.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
            TextSpan(text: '  $word', style: wSmall.copyWith(fontSize: 16, fontWeight: FontWeight.w800, color: color)),
          ])),
        ])),
      ),
    );
  }
}

/// A golden line of words in the middle, over a group.
class GoldHead extends StatelessWidget {
  const GoldHead(this.text, {super.key, this.size = 17});
  final String text;
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: PFit(Text(text, textAlign: TextAlign.center, style: wTitle.copyWith(fontSize: size, height: 1.3, color: WC.title.pg)), alignment: Alignment.center),
      );
}

/// The finish time on a real stopwatch display, and the marks as a medal beside it. No [score] = only the time.
class ResultLcd extends StatelessWidget {
  const ResultLcd({super.key, required this.s, required this.ms, required this.score});
  final PStrings s;
  final int ms;
  final EventScore? score;

  @override
  Widget build(BuildContext context) {
    final sc = score;
    const shape = ChamferShape(cut: 14, side: BorderSide(color: Color(0xFF0B1020), width: 3));
    return Row(children: [
      Expanded(
        flex: 7,
        child: Container(
          height: 104,
          decoration: const ShapeDecoration(
              shape: shape,
              gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFB9C7AE), Color(0xFF9DAE93)]),
              shadows: [OpGlow(color: Color(0xFFFFB300), blurRadius: 10)]),
          child: CustomPaint(
            foregroundPainter: const Emboss(shape, depth: 3, light: .2, dark: .5, gloss: .22),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(s.t('time'), style: wTiny.copyWith(fontSize: 15, color: const Color(0xFF27331F))),
                Expanded(child: LcdDigits(ms: ms)),
              ]),
            ),
          ),
        ),
      ),
      if (sc != null) ...[
        const SizedBox(width: 10),
        Expanded(
          flex: 4,
          child: Container(
            height: 104,
            decoration: ShapeDecoration(
              shape: const ChamferShape(cut: 14),
              gradient: OpLinear(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: sc.passed ? const [Color(0xFFFFF0A8), Color(0xFFFFB300), Color(0xFFE07B00)] : const [Color(0xFFE85656), Color(0xFFB01722), Color(0xFF7A0D16)]),
              shadows: const [OpGlow(color: Color(0x99000000), offset: Offset(0, 5))],
            ),
            child: CustomPaint(
              painter: const Emboss(ChamferShape(cut: 14), depth: 5, light: .7),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: PFit(
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(verdictText(s, sc), key: const ValueKey('rw_done_marks'), style: numStyle(40, color: sc.passed ? const Color(0xFF2A1700) : const Color(0xFFFFFFFF))),
                      Text(sc.passed && sc.rule.scored ? '${s.t('marks_word')} ${s.t('est_tag')}' : s.t('est_tag'), style: wSmall.copyWith(fontWeight: FontWeight.w700, color: sc.passed ? const Color(0xFF2A1700) : const Color(0xFFFFFFFF))),
                    ]),
                    alignment: Alignment.center),
              ),
            ),
          ),
        ),
      ],
    ]);
  }
}

/// "GPS से" / "नपा ट्रैक": low, embossed, the chosen one gold.
class PlaceBtn extends StatelessWidget {
  const PlaceBtn({super.key, required this.icon, required this.label, required this.on, required this.onTap, this.height = 34});
  final IconData? icon;
  final String label;
  final bool on;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ink = on ? G.onGold.pg : PC.text.pg, shape = SlantBorder(slant: 7, side: BorderSide(color: on ? const Color(0xFFFFF0A8) : WC.boxLine.pg, width: 1.2));
    return Tap(
      onTap: onTap,
      selected: on,
      label: label,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: height < 44 ? (44 - height) / 2 : 0),
        child: Container(
          height: height,
          decoration: ShapeDecoration(
            shape: shape,
            color: !on && (Duo.golden || Plain.on) ? WC.row.pg : null,
            gradient: on ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad) : (Duo.golden || Plain.on ? null : const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A3668), Color(0xFF151C3A)])),
          ),
          child: CustomPaint(
            foregroundPainter: Emboss(shape, depth: 2.5, light: .35, gloss: .05),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: PFit(
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    if (icon != null) ...[Icon(icon, size: 19, color: ink), const SizedBox(width: 6)],
                    Text(label, style: wRow.copyWith(fontSize: 16, fontWeight: FontWeight.w700, color: ink)),
                  ]),
                  alignment: Alignment.center),
            ),
          ),
        ),
      ),
    );
  }
}

/// Two times of one run: the runner's own finish and the one by GPS.
class FinishPick extends StatelessWidget {
  const FinishPick({super.key, required this.s, required this.handMs, required this.gpsMs, required this.gap, required this.gps, required this.onPick});
  final PStrings s;
  final int handMs, gpsMs;

  /// Metres GPS measured more (+) or less (-) than the exam distance.
  final int gap;
  final bool gps;
  final ValueChanged<bool> onPick;

  @override
  Widget build(BuildContext context) => Column(key: const ValueKey('rw_pick'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.satellite_alt_rounded, size: 20, color: G.gold2.pg),
          const SizedBox(width: 6),
          Flexible(child: PFit(Text(s.f(gap < 0 ? 'fp_less' : 'fp_more', {'n': '${gap.abs()}'}), style: wRow.copyWith(fontSize: 16, color: PC.text.pg)))),
        ]),
        Row(children: [
          Expanded(child: PlaceBtn(key: const ValueKey('fp_hand'), icon: Icons.sports_score_rounded, label: '${s.t('fp_hand')} ${fmtFinish(handMs / 1000)}', on: !gps, onTap: () => onPick(false))),
          const SizedBox(width: 6),
          Expanded(child: PlaceBtn(key: const ValueKey('fp_gps'), icon: null, label: '${s.t('fp_gps')} ${fmtFinish(gpsMs / 1000)}', on: gps, onTap: () => onPick(true))),
        ]),
      ]);
}

/// The running page is locked: a touch stops nothing. "Finish" wakes up in the last quarter; pause, stop and reset come
/// out with a slide over the whole strip and go away again by themselves.
class RunGuard extends StatefulWidget {
  const RunGuard({super.key, required this.s, required this.ready, required this.left, required this.paused, required this.onFinish, required this.buttons, this.volume = false});
  final PStrings s;
  final bool ready, paused, volume;

  /// Metres until "finish" wakes up.
  final int left;
  final VoidCallback onFinish;
  final Widget buttons;
  @override
  State<RunGuard> createState() => _RunGuardState();
}

class _RunGuardState extends State<RunGuard> {
  double _x = 0;
  bool _open = false;
  Timer? _t;

  void _unlock() {
    HapticFeedback.mediumImpact();
    setState(() {
      _open = true;
      _x = 0;
    });
    _t?.cancel();
    _t = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _open = false);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Opacity(
        opacity: widget.ready ? 1 : .55,
        child: ActionBtn(
            key: const ValueKey('rw_finish'),
            label: widget.ready ? s.t(widget.volume ? 'rg_finish_v' : 'rg_finish') : s.f('rg_wait', {'n': '${widget.left < 0 ? 0 : widget.left}'}),
            icon: Icons.sports_score_rounded,
            tone: ActTone.green,
            onTap: widget.ready ? widget.onFinish : null),
      ),
      const SizedBox(height: 8),
      if (_open || widget.paused) widget.buttons else _slide(s),
    ]);
  }

  Widget _slide(PStrings s) => LayoutBuilder(builder: (context, b) {
        const knob = 64.0;
        final room = b.maxWidth - knob;
        return Semantics(
          button: true,
          label: s.t('rg_slide'),
          onTap: _unlock,
          child: Container(
            key: const ValueKey('rw_slide'),
            height: 48,
            decoration: const ShapeDecoration(shape: SlantBorder(slant: 8, side: BorderSide(color: Color(0xFF5B7BE8), width: 1.2)), color: Color(0xF20B1128)),
            child: Stack(children: [
              Positioned.fill(
                left: knob + 6,
                right: 14,
                child: Opacity(opacity: (1 - _x / room).clamp(0, 1), child: PFit(Text(s.t('rg_slide'), style: wRow.copyWith(fontSize: 16, color: const Color(0xFFE8EDFF))), alignment: Alignment.center)),
              ),
              Positioned(
                left: _x,
                top: 0,
                bottom: 0,
                width: knob,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragUpdate: (d) => setState(() => _x = (_x + d.delta.dx).clamp(0, room)),
                  onHorizontalDragEnd: (_) => _x > room * .85 ? _unlock() : setState(() => _x = 0),
                  onHorizontalDragCancel: () => setState(() => _x = 0),
                  child: Container(
                    decoration: const ShapeDecoration(shape: SlantBorder(slant: 8), gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad)),
                    child: const CustomPaint(
                      foregroundPainter: Emboss(SlantBorder(slant: 8), depth: 4, light: .6),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.lock_rounded, size: 22, color: Color(0xFF2A1700)), Icon(Icons.keyboard_double_arrow_right_rounded, size: 22, color: Color(0xFF2A1700))]),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        );
      });
}

/// The next test's time: 5 to 10 seconds better, more towards the next band when it is that near.
int nextTestGoal(EventRule r, double now) {
  final whole = now.ceil();
  for (final b in r.bands.reversed) {
    final edge = b.inclusive ? b.limit.toInt() : b.limit.toInt() - 1, gap = whole - edge;
    if (gap >= 5 && gap <= 10) return edge;
  }
  return whole - (now * .02).round().clamp(5, 10);
}

class NextGoal extends StatelessWidget {
  const NextGoal({super.key, required this.s, required this.now, required this.rule});
  final PStrings s;
  final double now;
  final EventRule rule;
  @override
  Widget build(BuildContext context) {
    final goal = nextTestGoal(rule, now);
    const shape = SlantBorder(slant: 8, side: BorderSide(color: Color(0xFF8FF0B5), width: 1.2));
    return Container(
      key: const ValueKey('rw_next_goal'),
      height: 46,
      decoration: const ShapeDecoration(shape: shape, gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1FA35A), Color(0xFF0B4F2A)])),
      child: CustomPaint(
        foregroundPainter: const Emboss(shape, depth: 3, light: .4, gloss: .08),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: PFit(
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.flag_rounded, size: 22, color: Color(0xFFFFE27A)),
                const SizedBox(width: 8),
                Text(s.t('nx_goal'), style: wRow.copyWith(fontSize: 16, color: const Color(0xFFFFFFFF))),
                const SizedBox(width: 10),
                Text(fmtClock(goal), style: numStyle(24, color: const Color(0xFFFFE27A))),
                const SizedBox(width: 10),
                Text(s.f('nx_gain', {'n': '${now.ceil() - goal}'}), style: wSmall.copyWith(fontSize: 16, fontWeight: FontWeight.w700, color: const Color(0xFFFFFFFF))),
              ]),
              alignment: Alignment.center),
        ),
      ),
    );
  }
}
