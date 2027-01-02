// The first thing on "My Progress": how far the runs have come, the level today and what is next.
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../physical_log.dart';
import '../run_target.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/emboss.dart';
import '../widgets/game.dart';
import '../widgets/watch_ui.dart';
import 'home_widgets.dart';

class LevelPanel extends StatefulWidget {
  const LevelPanel({super.key, required this.log, required this.s, required this.today, required this.run, required this.target, required this.runs});
  final PhysicalLog log;
  final PStrings s;
  final DateTime today;
  final EventRule run;
  final RunTarget target;

  /// Finished runs of this exam.
  final int runs;

  @override
  State<LevelPanel> createState() => _LevelPanelState();
}

class _LevelPanelState extends State<LevelPanel> {
  bool _week = false, _bars = true;
  PStrings get s => widget.s;

  @override
  Widget build(BuildContext context) {
    final log = widget.log, r = widget.run, best = log.bestRun, now = log.latest(PetEvent.run);
    final has = now != null;
    EventScore? score(num? v) => v == null ? null : PetEngine.scoreEvent(r, v);
    final b = score(best), n = score(now);
    // the next better band of the best run; at the top: the chosen target
    final i = b?.bandIndex;
    final goal = b == null || !b.passed ? r.bands.lastOrNull : (i == null || i == 0 ? null : r.bands[i - 1]);
    final goalSec = goal?.limit ?? widget.target.seconds;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GoldHead(examName(s, log.exam), size: 26),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.all(10),
        decoration: ShapeDecoration(
          shape: ChamferShape(cut: 10, side: BorderSide(color: G.gold2.pg, width: 1.2)),
          gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.cardGrad),
        ),
        child: ProgressGraph(
          log: log,
          s: s,
          today: widget.today,
          metric: has ? PetEvent.run : null,
          week: _week,
          bars: _bars,
          onWeek: (w) => setState(() => _week = w),
          onBars: (x) => setState(() => _bars = x),
        ),
      ),
      if (has) ...[
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _tile('pr_now', fmtFinish(now), n == null ? '' : verdictText(s, n), Icons.speed_rounded, const [Color(0xFF3F67E8), Color(0xFF1B2F86)])),
          const SizedBox(width: 8),
          Expanded(child: _tile('pr_best', fmtFinish(best!), b == null ? '' : verdictText(s, b), Icons.emoji_events_rounded, const [Color(0xFF177A40), Color(0xFF0A4725)])),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
              child: _tile('pr_goal', fmtClock(goalSec.round()), goal == null || !r.scored ? '' : '${goal.marks}', Icons.flag_rounded, const [Color(0xFFB85208), Color(0xFF7A3000)])),
          const SizedBox(width: 8),
          Expanded(child: _tile('pr_runs', '${widget.runs}', '', Icons.directions_run_rounded, const [Color(0xFF6C3AC6), Color(0xFF351A74)])),
        ]),
        if (best > goalSec) ...[
          const SizedBox(height: 12),
          GoalBar(s: s, best: best, goal: goalSec),
        ],
      ],
    ]);
  }

  Widget _tile(String key, String big, String small, IconData icon, List<Color> colors) => Container(
        height: 46 + 32 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.5),
        decoration: ShapeDecoration(
          shape: const ChamferShape(cut: 11),
          gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
          shadows: const [OpGlow(color: Color(0x80000000), offset: Offset(0, 4), blurRadius: 2)],
        ),
        child: CustomPaint(
          painter: const Emboss(ChamferShape(cut: 11), depth: 4, light: .35, gloss: .07),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Row(children: [
                Icon(icon, size: 18, color: const Color(0xFFFFFFFF)),
                const SizedBox(width: 5),
                Expanded(child: PFit(Text(s.t(key), style: wSmall.copyWith(fontWeight: FontWeight.w700, color: const Color(0xFFFFFFFF))))),
              ]),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(child: PFit(Text(big, style: numStyle(30, color: const Color(0xFFFFFFFF)).copyWith(shadows: const [Shadow(color: Color(0x99000000), offset: Offset(0, 2))])))),
                if (small.isNotEmpty) const SizedBox(width: 8),
                if (small.isNotEmpty) Text(small, style: numStyle(18, color: const Color(0xFFFFF0A8))),
              ]),
            ]),
          ),
        ),
      );
}

/// How many seconds the best run is away from the next goal; the bar turns from red to green on the way.
class GoalBar extends StatelessWidget {
  const GoalBar({super.key, required this.s, required this.best, required this.goal});
  final PStrings s;
  final num best, goal;

  @override
  Widget build(BuildContext context) {
    // 60 s away = the start of the bar
    final gap = (best - goal).ceil(), part = (1 - gap / 60).clamp(.06, 1.0).toDouble();
    final c = HSVColor.fromAHSV(1, part * 130, .85, .88).toColor();
    return Row(children: [
      Expanded(
        child: Container(
          height: 18,
          decoration: const ShapeDecoration(shape: SlantBorder(slant: 6, side: BorderSide(color: Color(0xFF5B7BE8), width: 1)), color: Color(0xFF0B1024)),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: part,
            child: DecoratedBox(
              decoration: ShapeDecoration(shape: const SlantBorder(slant: 6), gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(c, const Color(0xFFFFFFFF), .4)!, c])),
              child: const CustomPaint(painter: Emboss(SlantBorder(slant: 6), depth: 3, light: .5), child: SizedBox.expand()),
            ),
          ),
        ),
      ),
      const SizedBox(width: 10),
      Text(s.f('pr_gap', {'n': '$gap'}), style: wSmall.copyWith(fontWeight: FontWeight.w700, color: PC.text.pg)),
    ]);
  }
}
