// The two ways to run the laps: an even rhythm for the next goal, or seconds saved early so a tired last lap still
// passes. The app picks one from the student's own time; the student may take the other.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../format.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/emboss.dart';
import '../widgets/game.dart';
import '../widgets/watch_ui.dart';
import 'home_widgets.dart' show PFit;

enum LapMode { even, bank }

/// Laps 1 to 3 at one time, the last with what is left of [limit]. A mile's extra 9 m cost 2 s of it.
/// [ability] = the student's 1600 m time: the rhythm is (time − 20) / 4, never under [lap] (the director's method).
({int lap, int last}) bankLaps({required int limit, required int lap, required int ability, bool mile = false}) {
  final own = ((ability - 20) / 4).ceil(), l = own > lap ? own : lap;
  return (lap: l, last: limit - 3 * l - (mile ? 2 : 0));
}

class LapModeScreen extends StatefulWidget {
  const LapModeScreen({super.key, required this.s, required this.even, required this.goal, required this.bank, required this.limit, required this.advised, required this.onDone, this.actions});
  final PStrings s;

  /// The four laps of the even rhythm, for [goal].
  final List<int> even;
  final int goal;
  final ({int lap, int last}) bank;
  final int limit;
  final LapMode advised;
  final ValueChanged<LapMode> onDone;
  final List<Widget>? actions;
  @override
  State<LapModeScreen> createState() => _LapModeScreenState();
}

class _LapModeScreenState extends State<LapModeScreen> {
  late LapMode _on = widget.advised;
  PStrings get s => widget.s;

  @override
  Widget build(BuildContext context) => themed(Scaffold(
        appBar: pAppBar(context, s.t('lm_title'), actions: widget.actions),
        body: PageBack(
          stadium: true,
          child: SafeArea(
            top: false,
            child: Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 22, 16, 8), children: [
                  GoldHead(s.t('lm_ask'), size: 21),
                  const SizedBox(height: 16),
                  for (final m in [widget.advised, if (widget.advised == LapMode.bank) LapMode.even else LapMode.bank]) ...[
                    _card(m),
                    const SizedBox(height: 14),
                  ],
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: ActionBtn(key: const ValueKey('lm_go'), label: s.t('lv_go'), icon: Icons.arrow_forward_rounded, onTap: () => widget.onDone(_on)),
              ),
            ]),
          ),
        ),
      ));

  Widget _card(LapMode m) {
    final on = m == _on, bank = m == LapMode.bank;
    final laps = bank ? [widget.bank.lap, widget.bank.lap, widget.bank.lap, widget.bank.last] : widget.even;
    final shape = SlantBorder(slant: 12, side: BorderSide(color: on ? const Color(0xFFFFD34D) : const Color(0xFF4A5FA8), width: on ? 2.4 : 1.2));
    const white = Color(0xFFFFFFFF);
    return Tap(
      key: ValueKey('lm_${m.name}'),
      label: s.t('lm_${m.name}'),
      selected: on,
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _on = m);
      },
      child: Container(
        decoration: ShapeDecoration(
          shape: shape,
          gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: bank ? const [Color(0xFF1F9A5A), Color(0xFF0A3D22)] : const [Color(0xFF3563D8), Color(0xFF14245E)]),
          shadows: [OpGlow(color: on ? const Color(0x88FFC21A) : const Color(0x99000000), offset: const Offset(0, 5), blurRadius: on ? 12 : 4)],
        ),
        child: CustomPaint(
          foregroundPainter: Emboss(shape, depth: 4, light: .4, gloss: .08),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(on ? Icons.check_circle_rounded : Icons.circle_outlined, size: 26, color: on ? const Color(0xFFFFE27A) : white),
                const SizedBox(width: 10),
                Expanded(child: PFit(Text(s.t('lm_${m.name}'), style: wTitle.copyWith(fontSize: 19, color: white)))),
                if (m == widget.advised) PFit(Text(s.t('lm_advised'), style: wSmall.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: const Color(0xFFFFE27A)))),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                for (final (i, x) in laps.indexed) ...[
                  if (i > 0) const SizedBox(width: 5),
                  Expanded(
                    child: Container(
                      height: 62 * MediaQuery.textScalerOf(context).scale(1),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      decoration: ShapeDecoration(shape: const SlantBorder(slant: 6), color: bank && i == 3 ? const Color(0xFFFFC21A) : const Color(0x66000000)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        PFit(Text(fmtClock(x), style: numStyle(22, color: bank && i == 3 ? const Color(0xFF241500) : white)), alignment: Alignment.center),
                        PFit(Text(s.f('lm_lap', {'n': i + 1}), style: wSmall.copyWith(fontSize: 15, color: bank && i == 3 ? const Color(0xFF241500) : white)), alignment: Alignment.center),
                      ]),
                    ),
                  ),
                ],
              ]),
              const SizedBox(height: 8),
              Text(s.f('lm_${m.name}_why', {'t': fmtClock(bank ? widget.limit : widget.goal)}), style: wRow.copyWith(fontSize: 15, height: 1.3, color: white)),
            ]),
          ),
        ),
      ),
    );
  }
}
