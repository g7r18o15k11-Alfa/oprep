// Around a run: a short warm-up that may be skipped, and the 50 m of easy jogging after the line, before the result.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../strings.dart';
import '../theme.dart';
import '../widgets/emboss.dart';
import '../widgets/game.dart';
import '../widgets/watch_faces.dart' show LcdDigits;
import '../widgets/watch_ui.dart';
import 'home_widgets.dart' show PFit;
import 'practice_screen.dart' show LcdBox;

const _white = Color(0xFFFFFFFF);

class WarmupScreen extends StatefulWidget {
  const WarmupScreen({super.key, required this.s, required this.onReady, this.actions});
  final PStrings s;

  /// true = the shins are sore.
  final ValueChanged<bool> onReady;
  final List<Widget>? actions;
  @override
  State<WarmupScreen> createState() => _WarmupScreenState();
}

class _WarmupScreenState extends State<WarmupScreen> {
  final _done = <String>{};
  PStrings get s => widget.s;

  bool _shin = false;

  static const _blue = [Color(0xFF6F92FF), Color(0xFF2647C8), Color(0xFF12226B)], _green = [Color(0xFF4FD68A), Color(0xFF168A48), Color(0xFF08401F)];

  /// Sore shins take no bounce.
  static const _soft = [
    ('turn', Icons.autorenew_rounded, _green),
    ('heel', Icons.keyboard_arrow_up_rounded, _amber),
    ('knee', Icons.directions_walk_rounded, _blue),
    ('mind', Icons.psychology_rounded, _violet),
  ];
  static const _amber = [Color(0xFFFFB84D), Color(0xFFD97706), Color(0xFF7A3B00)], _violet = [Color(0xFFB794FF), Color(0xFF6D3BD1), Color(0xFF2F1470)];
  static const _steps = [
    ('jog', Icons.directions_run_rounded, _green),
    ('ankle', Icons.directions_walk_rounded, _amber),
    ('pogo', Icons.keyboard_double_arrow_up_rounded, _blue),
    ('mind', Icons.psychology_rounded, _violet),
  ];

  @override
  Widget build(BuildContext context) => themed(Scaffold(
        appBar: pAppBar(context, s.t('wu_title'), actions: widget.actions),
        body: PageBack(
          stadium: true,
          child: SafeArea(
            top: false,
            child: Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 22, 16, 8), children: [
                  GoldHead(s.t('wu_ask'), size: 21),
                  const SizedBox(height: 16),
                  for (final (id, icon, colors) in _shin ? _soft : _steps) ...[
                    _step(id, icon, colors),
                    const SizedBox(height: 10),
                  ],
                  Center(child: SizedBox(width: 240, child: PlaceBtn(key: const ValueKey('wu_shin'), icon: Icons.healing_rounded, label: s.t('wu_shin'), on: _shin, height: 44, onTap: () => setState(() => _shin = !_shin)))),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: SizedBox(width: 230, child: StartBtn(key: const ValueKey('wu_go'), label: s.t('wu_go'), onTap: () => widget.onReady(_shin))),
              ),
              Tap(
                key: const ValueKey('wu_skip'),
                label: s.t('wu_skip'),
                onTap: () => widget.onReady(_shin),
                child: SizedBox(height: 48, child: Center(child: PFit(Text(s.t('wu_skip'), style: wRow.copyWith(fontSize: 15, color: WC.title.pg, decoration: TextDecoration.underline, decorationColor: WC.title.pg)), alignment: Alignment.center))),
              ),
            ]),
          ),
        ),
      ));

  Widget _step(String id, IconData icon, List<Color> colors) {
    final on = _done.contains(id);
    final shape = SlantBorder(slant: 10, side: BorderSide(color: on ? const Color(0xFF6CF0A0) : const Color(0x66FFE9A8), width: on ? 2.2 : 1.2));
    return Tap(
      key: ValueKey('wu_$id'),
      label: s.t('wu_$id'),
      selected: on,
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => on ? _done.remove(id) : _done.add(id));
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 74),
        decoration: ShapeDecoration(shape: shape, gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors), shadows: const [OpGlow(color: Color(0xB3000000), offset: Offset(0, 5), blurRadius: 4)]),
        child: CustomPaint(
          foregroundPainter: Emboss(shape, depth: 4, light: .5, gloss: .12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 16, 10),
            child: Row(children: [
              Icon(icon, size: 40, color: _white, shadows: const [Shadow(color: Color(0x99000000), offset: Offset(0, 3), blurRadius: 2)]),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: PFit(Text(s.t('wu_$id'), style: wTitle.copyWith(fontSize: 17, height: 1.2, color: _white)))),
                    const SizedBox(width: 8),
                    Text(s.t('wu_${id}_n'), style: wTitle.copyWith(fontSize: 15, color: const Color(0xFFFFF1B8))),
                  ]),
                  Text(s.t('wu_${id}_how'), style: wRow.copyWith(fontSize: 15, height: 1.25, color: _white)),
                ]),
              ),
              const SizedBox(width: 8),
              Icon(on ? Icons.check_circle_rounded : Icons.circle_outlined, size: 28, color: on ? const Color(0xFF6CF0A0) : _white),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The clock has stopped, the runner has not: [left] of 50 m. The page goes on to the result by itself.
class CooldownView extends StatelessWidget {
  const CooldownView({super.key, required this.s, required this.ms, required this.left, required this.onResult});
  final PStrings s;
  final int ms, left;
  final VoidCallback onResult;
  @override
  Widget build(BuildContext context) => PageBack(
        stadium: true,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
            child: Column(children: [
              LcdBox(height: 104, child: LcdDigits(ms: ms)),
              Expanded(
                child: FittedBox(
                  child: SizedBox(
                    width: 320,
                    child: Column(children: [
                      const SizedBox(height: 18),
                      const Icon(Icons.directions_run_rounded, size: 84, color: Color(0xFF6CF0A0), shadows: [Shadow(color: Color(0xCC000000), offset: Offset(0, 4), blurRadius: 3)]),
                      GoldHead(s.t('cl_title'), size: 30),
                      const SizedBox(height: 4),
                      Text(s.t('cl_how'), textAlign: TextAlign.center, style: wTitle.copyWith(fontSize: 17, height: 1.35, color: PC.text.pg)),
                      const SizedBox(height: 16),
                      Text('$left ${s.t('rn_m')}', style: numStyle(60, color: const Color(0xFF6CF0A0))),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 18,
                        child: DecoratedBox(
                          decoration: const ShapeDecoration(shape: SlantBorder(slant: 5, side: BorderSide(color: Color(0xFF6CF0A0), width: 1.2)), color: Color(0x88000000)),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: (1 - left / 50).clamp(.02, 1),
                              child: const DecoratedBox(decoration: ShapeDecoration(shape: SlantBorder(slant: 5), gradient: OpLinear(colors: [Color(0xFF168A48), Color(0xFF6CF0A0)])), child: SizedBox.expand()),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                    ]),
                  ),
                ),
              ),
              Tap(
                key: const ValueKey('cl_result'),
                label: s.t('cl_result'),
                onTap: onResult,
                child: SizedBox(height: 48, child: Center(child: PFit(Text(s.t('cl_result'), style: wRow.copyWith(fontSize: 15, color: WC.title.pg, decoration: TextDecoration.underline, decorationColor: WC.title.pg)), alignment: Alignment.center))),
              ),
            ]),
          ),
        ),
      );
}
