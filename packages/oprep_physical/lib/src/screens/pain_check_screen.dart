// Before the day's first run: one touch says "all well", or where it hurts and how. Then: test, easy run or rest.
// Free for everyone: this is about safety. The answers stay on the phone.
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../strings.dart';
import '../theme.dart';
import '../widgets/emboss.dart';
import '../widgets/game.dart';
import '../widgets/watch_ui.dart';
import 'home_widgets.dart' show PFit;

enum RunPlan { test, easy, rest }

/// Shin bone pain as the runner knows it: after the run; at first, gone when warm; all the time.
enum PainStage { after, warm, always }

typedef PainAnswer = ({String place, PainStage stage});

class PainCheckScreen extends StatefulWidget {
  const PainCheckScreen({super.key, required this.s, required this.plan, required this.onGo, this.start});
  final PStrings s;

  /// What to do today with this pain; the rules are the host's table.
  final ({RunPlan plan, String text}) Function(PainAnswer a) plan;

  /// The runner's way on; the warning does not hold anybody back by force.
  final void Function(RunPlan plan, PainAnswer? pain) onGo;
  final PainAnswer? start;
  @override
  State<PainCheckScreen> createState() => _PainCheckScreenState();
}

class _PainCheckScreenState extends State<PainCheckScreen> {
  late String? _place = widget.start?.place;
  late PainStage? _stage = widget.start?.stage;
  PStrings get s => widget.s;

  static const _green = [Color(0xFF4FD68A), Color(0xFF168A48), Color(0xFF08401F)];
  static const _amber = [Color(0xFFFFC95C), Color(0xFFE07A00), Color(0xFF8A3D00)];
  static const _red = [Color(0xFFFF8A8A), Color(0xFFC81E2C), Color(0xFF6E0B14)];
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
                  GoldHead(s.t('pk_ask'), size: 25),
                  const SizedBox(height: 20),
                  BigChoice(key: const ValueKey('pk_ok'), icon: Icons.thumb_up_rounded, label: s.t('pk_ok'), colors: _green, onTap: () => widget.onGo(RunPlan.test, null)),
                  const SizedBox(height: 14),
                  BigChoice(key: const ValueKey('pk_shin'), icon: Icons.airline_seat_legroom_extra_rounded, label: s.t('pk_shin'), colors: _amber, onTap: () => setState(() => _place = 'shin')),
                  const SizedBox(height: 14),
                  BigChoice(key: const ValueKey('pk_other'), icon: Icons.accessibility_new_rounded, label: s.t('pk_other'), colors: _blue, onTap: () => setState(() => _place = 'other')),
                ],
              (_, null) => [
                  GoldHead(s.t('pk_when'), size: 25),
                  const SizedBox(height: 20),
                  for (final (x, c, i) in [(PainStage.after, _blue, Icons.nightlight_round), (PainStage.warm, _amber, Icons.wb_sunny_rounded), (PainStage.always, _red, Icons.warning_rounded)]) ...[
                    BigChoice(key: ValueKey('pk_${x.name}'), icon: i, label: s.t('pk_${x.name}'), colors: c, onTap: () => setState(() => _stage = x)),
                    const SizedBox(height: 14),
                  ],
                ],
              (final p?, final x?) => _result((place: p, stage: x)),
            }),
          ),
        ),
      ));

  List<Widget> _result(PainAnswer a) {
    final r = widget.plan(a);
    return [
      Center(
        child: Container(
          width: 104,
          height: 104,
          decoration: ShapeDecoration(shape: const ChamferShape(cut: 24), gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: r.plan == RunPlan.rest ? _red : _amber), shadows: const [OpGlow(color: Color(0xB3000000), offset: Offset(0, 7), blurRadius: 4)]),
          child: CustomPaint(painter: const Emboss(ChamferShape(cut: 24), depth: 6, light: .6), child: Icon(r.plan == RunPlan.rest ? Icons.bedtime_rounded : Icons.front_hand_rounded, size: 58, color: const Color(0xFFFFFFFF))),
        ),
      ),
      const SizedBox(height: 16),
      GoldHead(s.t(r.plan == RunPlan.test ? 'pk_go' : 'pk_no'), size: 27),
      const SizedBox(height: 8),
      Text(r.text, textAlign: TextAlign.center, style: wRow.copyWith(fontSize: 18, height: 1.4, color: PC.text.pg)),
      const SizedBox(height: 24),
      if (r.plan != RunPlan.rest) ...[
        BigChoice(key: const ValueKey('pk_easy'), icon: Icons.directions_walk_rounded, label: s.t('pk_easy'), colors: _green, onTap: () => widget.onGo(RunPlan.easy, a)),
        const SizedBox(height: 14),
      ],
      BigChoice(key: const ValueKey('pk_rest'), icon: Icons.bedtime_rounded, label: s.t('pk_rest'), colors: _blue, onTap: () => widget.onGo(RunPlan.rest, a)),
      SizedBox(
        height: 52,
        child: Tap(
          key: const ValueKey('pk_anyway'),
          label: s.t('pk_anyway'),
          onTap: () => widget.onGo(RunPlan.test, a),
          child: Center(child: PFit(Text(s.t('pk_anyway'), style: wSmall.copyWith(fontSize: 15, color: PC.text.pg, decoration: TextDecoration.underline)), alignment: Alignment.center)),
        ),
      ),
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
                Expanded(child: Text(label, style: wTitle.copyWith(fontSize: 20, height: 1.25, color: const Color(0xFFFFFFFF), shadows: const [Shadow(color: Color(0x99000000), offset: Offset(0, 2), blurRadius: 2)]))),
              ]),
            ),
          ),
        ),
      );
}
