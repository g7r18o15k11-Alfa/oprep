// Behind the small "it hurts" button beside the start (a start without it = no pain): where, when, then easy run or rest.
// Free for everyone: this is about safety. The answers stay on the phone.
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../strings.dart';
import '../theme.dart';
import '../widgets/emboss.dart';
import '../widgets/game.dart';
import '../widgets/watch_ui.dart';

/// What today allows, by the pain. A test is never advised with pain, but nothing is locked: the runner
/// decides, and is not asked again.
enum RunPlan { test, tempo, easy, rest, doctor }

/// The director's own check: press the spot. Not even then; only when pressed; while running; walking or at night too.
enum PainStage { none, press, running, rest }

RunPlan planFor(PainStage x) => switch (x) { PainStage.none => RunPlan.tempo, PainStage.press => RunPlan.easy, PainStage.running => RunPlan.rest, PainStage.rest => RunPlan.doctor };

const painPlaces = ['shin', 'knee', 'calf', 'ankle', 'heel', 'sole', 'thigh_front', 'thigh_back', 'hip', 'back'];

typedef PainAnswer = ({String place, PainStage stage});

class PainCheckScreen extends StatefulWidget {
  const PainCheckScreen({super.key, required this.s, required this.onGo, this.text, this.start, this.startPlace});

  /// Skip the first question.
  final String? startPlace;
  final PStrings s;

  /// Advice for this very place from the host's table, instead of the general line.
  final String Function(PainAnswer a)? text;

  /// The runner's way on; the advice first, a test only when they insist.
  final void Function(RunPlan plan, PainAnswer? pain) onGo;
  final PainAnswer? start;
  @override
  State<PainCheckScreen> createState() => _PainCheckScreenState();
}

class _PainCheckScreenState extends State<PainCheckScreen> {
  late String? _place = widget.start?.place ?? widget.startPlace;
  late PainStage? _stage = widget.start?.stage;
  PStrings get s => widget.s;

  static const _green = [Color(0xFF4FD68A), Color(0xFF168A48), Color(0xFF08401F)];
  static const _amber = [Color(0xFFFFC95C), Color(0xFFE07A00), Color(0xFF8A3D00)];
  static const _red = [Color(0xFFFF8A8A), Color(0xFFC81E2C), Color(0xFF6E0B14)];
  static const _deep = [Color(0xFFC05A66), Color(0xFF7A0D16), Color(0xFF3D050A)];
  static const _blue = [Color(0xFF6F92FF), Color(0xFF2647C8), Color(0xFF12226B)];

  @override
  Widget build(BuildContext context) => themed(Scaffold(
        appBar: pAppBar(context, s.t('pk_title')),
        body: PageBack(
          stadium: true,
          child: SafeArea(
            top: false,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 26, 16, 20), children: switch ((_place, _stage)) {
              (null, _) => [
                  GoldHead(s.t('pk_ask'), size: 21),
                  const SizedBox(height: 18),
                  for (var i = 0; i < painPlaces.length; i += 2) ...[
                    Row(children: [
                      for (final p in painPlaces.skip(i).take(2)) ...[
                        if (p != painPlaces[i]) const SizedBox(width: 8),
                        Expanded(child: PlaceBtn(key: ValueKey('pk_$p'), icon: null, label: s.t('pk_at_$p'), on: false, height: 56, onTap: () => setState(() => _place = p))),
                      ],
                    ]),
                    const SizedBox(height: 10),
                  ],
                ],
              (_, null) => [
                  GoldHead(s.t('pk_when'), size: 21),
                  const SizedBox(height: 20),
                  for (final (x, c, i) in [(PainStage.none, _green, Icons.sentiment_satisfied_alt_rounded), (PainStage.press, _amber, Icons.touch_app_rounded), (PainStage.running, _red, Icons.warning_rounded), (PainStage.rest, _deep, Icons.local_hospital_rounded)]) ...[
                    BigChoice(key: ValueKey('pk_${x.name}'), icon: i, label: s.t('pk_s_${x.name}'), colors: c, onTap: () => setState(() => _stage = x)),
                    const SizedBox(height: 14),
                  ],
                ],
              (final p?, final x?) => _result((place: p, stage: x)),
            }),
          ),
        ),
      ));

  List<Widget> _result(PainAnswer a) {
    final plan = planFor(a.stage), stop = plan == RunPlan.rest || plan == RunPlan.doctor;
    final (icon, colors) = switch (plan) {
      RunPlan.test => (Icons.timer_rounded, _green), // never advised here
      RunPlan.tempo => (Icons.directions_run_rounded, _green),
      RunPlan.easy => (Icons.directions_walk_rounded, _amber),
      RunPlan.rest => (Icons.bedtime_rounded, _blue),
      RunPlan.doctor => (Icons.local_hospital_rounded, _red),
    };
    return [
      Center(
        child: Container(
          width: 104,
          height: 104,
          decoration: ShapeDecoration(shape: const ChamferShape(cut: 24), gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors), shadows: const [OpGlow(color: Color(0xB3000000), offset: Offset(0, 7), blurRadius: 4)]),
          child: CustomPaint(painter: const Emboss(ChamferShape(cut: 24), depth: 6, light: .6), child: Icon(icon, size: 58, color: const Color(0xFFFFFFFF))),
        ),
      ),
      const SizedBox(height: 16),
      GoldHead(s.t('pk_h_${plan.name}'), size: 21),
      const SizedBox(height: 8),
      Text(widget.text?.call(a) ?? s.t('pk_t_${plan.name}'), textAlign: TextAlign.center, style: wRow.copyWith(fontSize: 16.5, height: 1.4, color: PC.text.pg)),
      const SizedBox(height: 24),
      BigChoice(key: const ValueKey('pk_go'), icon: icon, label: s.t('pk_b_${plan.name}'), colors: _green, onTap: () => widget.onGo(plan, a)),
      if (!stop) ...[
        const SizedBox(height: 14),
        PlaceBtn(key: const ValueKey('pk_rest'), icon: Icons.bedtime_rounded, label: s.t('pk_b_rest'), on: false, height: 50, onTap: () => widget.onGo(RunPlan.rest, a)),
      ],
      const SizedBox(height: 14),
      PlaceBtn(key: const ValueKey('pk_test'), icon: Icons.timer_rounded, label: s.t('pk_anyway'), on: false, height: 50, onTap: () => widget.onGo(RunPlan.test, a)),
      const SizedBox(height: 20),
      Text(s.t('pk_note'), textAlign: TextAlign.center, style: wSmall.copyWith(fontSize: 15, color: PC.text.pg)),
    ];
  }
}

/// A large answer in one colour.
class BigChoice extends StatelessWidget {
  const BigChoice({super.key, required this.icon, required this.label, required this.colors, required this.onTap});
  final IconData icon;
  final String label;
  final List<Color> colors;
  final VoidCallback onTap;
  static const _shape = SlantBorder(slant: 12, side: BorderSide(color: Color(0xFFFFE9A8), width: 1.6));
  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        label: label,
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          decoration: ShapeDecoration(shape: _shape, gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors), shadows: const [OpGlow(color: Color(0xB3000000), offset: Offset(0, 6), blurRadius: 4)]),
          child: CustomPaint(
            foregroundPainter: const Emboss(_shape, depth: 5, light: .55, gloss: .16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 20, 8),
              child: Row(children: [
                Icon(icon, size: 36, color: const Color(0xFFFFFFFF), shadows: const [Shadow(color: Color(0x99000000), offset: Offset(0, 3), blurRadius: 2)]),
                const SizedBox(width: 16),
                Expanded(child: Text(label, style: wTitle.copyWith(fontSize: 17, height: 1.25, color: const Color(0xFFFFFFFF), shadows: const [Shadow(color: Color(0x99000000), offset: Offset(0, 2), blurRadius: 2)]))),
              ]),
            ),
          ),
        ),
      );
}
