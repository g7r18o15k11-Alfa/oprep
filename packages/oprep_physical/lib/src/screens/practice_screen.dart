// "अभ्यास-दौड़": a distance and a time of the runner's own, with a hint from the exam's target.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../format.dart';
import '../models.dart';
import '../pet_rules.dart';
import '../run_target.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/emboss.dart';
import '../widgets/game.dart';
import '../widgets/mentor_card.dart';
import '../widgets/watch_faces.dart' show LcdDigits;
import '../widgets/watch_ui.dart';
import 'home_widgets.dart' show PFit;

/// Distances to pick; 0 = the runner's own.
const practiceMeters = [100, 400, 800, 1600, 5000, 0];

String metersName(PStrings s, int m) => m == 0 ? s.t('pc_own') : (m >= 5000 && m % 1000 == 0 ? '${m ~/ 1000} ${s.t('km')}' : '$m ${s.t('rn_m')}');

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key, required this.s, required this.exam, required this.rule, required this.target, this.onStart, this.onRhythm, this.onMentor, this.rhythm = false, this.meters});

  /// Opened for this distance (a measured track).
  final int? meters;

  /// Two laps in a row at one time per lap.
  final ValueChanged<int>? onRhythm;
  final bool rhythm;
  final PStrings s;
  final OnMentor? onMentor;
  final PetExam exam;
  final EventRule? rule;
  final RunTarget? target;
  final void Function(int meters, int seconds)? onStart;
  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  late bool _two = widget.rhythm;
  int _lap = 80;
  late int _m = switch (widget.meters) { null => 400, final m when practiceMeters.contains(m) => m, _ => 0 }, _own = widget.meters ?? 1000;
  late int _sec = _hint(_meters) ?? (_meters * .2).round();
  PStrings get s => widget.s;
  int get _meters => _m == 0 ? _own : _m;

  /// The exam's target carried over at an even pace; 400 m is the coach's own rhythm lap. The research table of lap targets takes this place when it is there.
  int? _hint(int m) {
    final r = widget.rule, t = widget.target;
    if (r?.distanceMeters == null || t == null) return null;
    return m == 400 ? t.coachLapSec : (t.seconds * m / r!.distanceMeters!).floor();
  }

  void _set(int sec) {
    HapticFeedback.selectionClick();
    setState(() => _two ? _lap = sec.clamp(50, 180) : _sec = sec.clamp(5, 5 * 3600));
  }

  @override
  Widget build(BuildContext context) {
    final hint = _two ? null : _hint(_meters);
    return themed(Scaffold(
      appBar: pAppBar(context, s.t('pc_run')),
      body: PageBack(
        stadium: true,
        child: SafeArea(
          top: false,
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 8), children: [
                Row(children: [
                  for (final (i, r) in const [false, true].indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: PlaceBtn(key: ValueKey(r ? 'pc_rhythm' : 'pc_one'), icon: r ? Icons.repeat_rounded : Icons.directions_run_rounded, label: s.t(r ? 'pc_rhythm' : 'pc_one'), on: _two == r, height: 44, onTap: () => setState(() => _two = r))),
                  ],
                ]),
                const SizedBox(height: 16),
                GoldHead(s.t(_two ? 'pc_rhythm_head' : 'pc_dist'), size: _two ? 22 : 18),
                const SizedBox(height: 8),
                if (!_two) DistanceGrid(s: s, value: _m, onPick: (m) {
                  setState(() => _m = m);
                  _set(_hint(_meters) ?? (_meters * .2).round());
                }),
                if (_m == 0 && !_two) ...[
                  const SizedBox(height: 8),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    _step(Icons.remove_rounded, () => setState(() => _own = (_own - 100).clamp(100, 42200))),
                    SizedBox(width: 150, child: PFit(Text('$_own ${s.t('rn_m')}', style: numStyle(30, color: PC.text.pg)), alignment: Alignment.center)),
                    _step(Icons.add_rounded, () => setState(() => _own = (_own + 100).clamp(100, 42200))),
                  ]),
                ],
                const SizedBox(height: 18),
                GoldHead(s.t(_two ? 'pc_lap_time' : 'pc_time'), size: 18),
                const SizedBox(height: 8),
                Row(children: [
                  _pair(s.t('pc_min'), 60),
                  const SizedBox(width: 8),
                  Expanded(child: LcdBox(height: 118, child: LcdDigits(ms: (_two ? _lap : _sec) * 1000, tenths: false))),
                  const SizedBox(width: 8),
                  _pair(s.t('pc_sec'), 1),
                ]),
                if (hint != null) ...[
                  const SizedBox(height: 12),
                  Tap(
                    key: const ValueKey('pc_hint'),
                    onTap: () => _set(hint),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: ShapeDecoration(color: WC.row.pg, shape: SlantBorder(slant: 8, side: BorderSide(color: G.gold2.pg, width: 1.2))),
                      child: Row(children: [
                        Icon(Icons.lightbulb_rounded, size: 22, color: G.gold1.pg),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Text(s.f('pc_hint', {'e': s.t('exam_short_${widget.exam.id}'), 't': fmtClock(widget.target!.seconds), 'd': metersName(s, _meters), 'x': fmtClock(hint)}),
                                style: wRow.copyWith(fontSize: 15, color: PC.text.pg))),
                      ]),
                    ),
                  ),
                ],
                if (_two) ...[
                  const SizedBox(height: 14),
                  Row(children: [
                    for (final (i, x) in const [80, 85, 90].indexed) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(child: PlaceBtn(key: ValueKey('pc_lap_$x'), icon: null, label: '$x ${s.t('pc_sec')}', on: _lap == x, height: 44, onTap: () => _set(x))),
                    ],
                  ]),
                  const SizedBox(height: 14),
                  Text(s.t('pc_rhythm_how'), textAlign: TextAlign.center, style: wRow.copyWith(fontSize: 15, height: 1.35, color: PC.text.pg)),
                ],
                if (_two && widget.onMentor != null) ...[const SizedBox(height: 18), MentorCard(s: s, onOpen: widget.onMentor!)],
                if (_meters <= 100 && !_two) Padding(padding: const EdgeInsets.only(top: 10), child: Text(s.t('pc_100'), textAlign: TextAlign.center, style: wSmall.copyWith(fontSize: 15, color: PC.text.pg))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Center(child: SizedBox(width: 230, child: StartBtn(key: const ValueKey('pc_start'), label: s.t('pc_start'), onTap: () => _two ? widget.onRhythm?.call(_lap) : widget.onStart?.call(_meters, _sec)))),
            ),
          ]),
        ),
      ),
    ));
  }

  Widget _pair(String label, int by) => Column(children: [
        _step(Icons.add_rounded, () => _set((_two ? _lap : _sec) + by)),
        SizedBox(width: 50, height: 26, child: PFit(Text(label, style: wSmall.copyWith(fontWeight: FontWeight.w700, color: PC.text.pg)), alignment: Alignment.center)),
        _step(Icons.remove_rounded, () => _set((_two ? _lap : _sec) - by)),
      ]);

  Widget _step(IconData icon, VoidCallback onTap) => SquareBtn(icon: icon, label: icon == Icons.add_rounded ? '+' : '-', gold: true, onTap: onTap);
}

/// Six distances in two rows.
class DistanceGrid extends StatelessWidget {
  const DistanceGrid({super.key, required this.s, required this.value, required this.onPick});
  final PStrings s;
  final int value;
  final ValueChanged<int> onPick;
  @override
  Widget build(BuildContext context) => Column(children: [
        for (var r = 0; r < 2; r++) ...[
          if (r > 0) const SizedBox(height: 7),
          Row(children: [
            for (final (i, m) in practiceMeters.skip(r * 3).take(3).indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(child: PlaceBtn(key: ValueKey('dist_$m'), icon: null, label: metersName(s, m), on: m == value, height: 48, onTap: () => onPick(m))),
            ],
          ]),
        ],
      ]);
}

/// The grey-green display of a stopwatch, framed.
class LcdBox extends StatelessWidget {
  const LcdBox({super.key, required this.child, required this.height});
  final Widget child;
  final double height;
  static const _shape = ChamferShape(cut: 14, side: BorderSide(color: Color(0xFF0B1020), width: 3));
  @override
  Widget build(BuildContext context) => Container(
        height: height,
        decoration: const ShapeDecoration(
            shape: _shape,
            gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFB9C7AE), Color(0xFF9DAE93)]),
            shadows: [OpGlow(color: Color(0xFFFFB300), blurRadius: 10)]),
        child: CustomPaint(foregroundPainter: const Emboss(_shape, depth: 3, light: .2, dark: .5, gloss: .22), child: Padding(padding: const EdgeInsets.fromLTRB(12, 14, 12, 14), child: child)),
      );
}
