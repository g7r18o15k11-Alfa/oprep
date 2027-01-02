// "दौड़ने का तरीका": how to hold the rhythm and how to pull at the end. Shown once before the first test and from the
// side panel; the daily way to the test never passes through it.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../strings.dart';
import '../theme.dart';
import '../widgets/game.dart';
import '../widgets/mentor_card.dart';
import '../widgets/watch_ui.dart';
import 'home_widgets.dart' show showPSheet;

const _green = Duo(0xFF45E08A, 0xFF157A3C, 0xFF157A3C), _orange = Duo(0xFFFF9A3D, 0xFFB85400, 0xFFB85400);

class TechniqueScreen extends StatelessWidget {
  const TechniqueScreen({super.key, required this.s, required this.girl, this.shin = false, this.saveLegs = false, this.onTest, this.onMentor});
  final PStrings s;
  final bool girl;

  /// A sore shin: nothing that bounces.
  final bool shin;

  /// Home Guard women, 800 m, pass or fail: no pull at the end, the strength is for the jumps.
  final bool saveLegs;

  /// null = opened for reading only.
  final VoidCallback? onTest;
  final OnMentor? onMentor;

  @override
  Widget build(BuildContext context) => themed(Scaffold(
        appBar: pAppBar(context, s.t('tq_title')),
        body: PageBack(
          stadium: true,
          child: SafeArea(
            top: false,
            child: Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), children: [
                  _phase('tq_rhythm', _green, false, [1, 2, if (!shin) 3, 4]),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Text(s.t(saveLegs ? 'tq_key_hg' : 'tq_key'), textAlign: TextAlign.center, style: wRow.copyWith(fontSize: 16, height: 1.3, fontWeight: FontWeight.w800, color: WC.title.pg)),
                  ),
                  if (!saveLegs) _phase(girl ? 'tq_pull_f' : 'tq_pull_m', _orange, true, [1, 2, 3, if (!shin) 4]),
                  if (shin) Padding(padding: const EdgeInsets.only(top: 10), child: Text(s.t('tq_shin'), textAlign: TextAlign.center, style: wSmall.copyWith(color: PC.text.pg))),
                  if (onTest == null && onMentor != null) ...[const SizedBox(height: 14), MentorCard(s: s, onOpen: onMentor!)],
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Row(children: [
                  Expanded(child: ActionBtn(key: const ValueKey('tq_why'), label: s.t('tq_why'), icon: Icons.help_outline_rounded, tone: ActTone.blue, onTap: () => _why(context))),
                  if (onTest != null) ...[
                    const SizedBox(width: 10),
                    Expanded(child: ActionBtn(key: const ValueKey('tq_go'), label: s.t('tq_go'), icon: Icons.play_arrow_rounded, onTap: onTest)),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ));

  void _why(BuildContext context) => showPSheet<void>(
      context,
      (_) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            GoldHead(s.t('tq_why_head'), size: 19),
            const SizedBox(height: 8),
            Text(s.t('tq_why_text'), style: wRow.copyWith(fontSize: 15, height: 1.45, color: PC.text)),
            const SizedBox(height: 10),
          ]));

  Widget _phase(String id, Duo c, bool pull, List<int> steps) => Container(
        key: ValueKey(id),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: ShapeDecoration(
            shape: ChamferShape(cut: 12, side: BorderSide(color: c.pg, width: 1.4)), gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.cardGrad)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.t(id), style: wTitle.copyWith(fontSize: 18, height: 1.25, fontWeight: FontWeight.w800, color: c.pg)),
          const SizedBox(height: 4),
          Row(children: [
            SizedBox(width: 136, height: 189, child: CustomPaint(painter: RunnerFigure(pull: pull, body: c.pg, limb: PC.text.pg, far: const Duo(0xFF5B6EAD, 0xFF9AA6C8, 0xFF9AA6C8).pg))),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, n) in steps.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 22, child: Text('${i + 1}', style: numStyle(17, color: c.pg))),
                      Expanded(child: Text(s.t('tq_${pull ? 'p' : 'r'}$n'), style: wRow.copyWith(fontSize: 15, height: 1.3, color: PC.text.pg))),
                    ]),
                  ),
              ]),
            ),
          ]),
        ]),
      );
}

/// A runner from the side, built of joints: upright in the rhythm, low with the heel at the hip in the pull.
class RunnerFigure extends CustomPainter {
  const RunnerFigure({required this.pull, required this.body, required this.limb, required this.far});
  final bool pull;
  final Color body, limb, far;

  // degrees: 0 = straight down, + = forward; (thigh, shin, foot), (upper arm, forearm)
  static const _calm = (at: Offset(62, 92), lean: 0.0, near: (-22.0, -38.0, 40.0), back: (38.0, -32.0, 62.0), arm: (-52.0, 48.0), arm2: (28.0, 128.0), nearIsStance: true);
  static const _pull = (at: Offset(54, 88), lean: 9.0, near: (50.0, -104.0, -22.0), back: (-24.0, -34.0, 38.0), arm: (-66.0, 34.0), arm2: (40.0, 140.0), nearIsStance: false);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 128, size.height / 178);
    final f = pull ? _pull : _calm;
    Offset pt(Offset p, double deg, double l) => p + Offset(math.sin(deg * math.pi / 180), math.cos(deg * math.pi / 180)) * l;
    void line(List<Offset> ps, double w, Color c) => canvas.drawPath(
        Path()..addPolygon(ps, false),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = c);
    final hip = f.at, sh = pt(hip, 180 - f.lean, 50), head = pt(sh, 180 - f.lean, 23);
    const shoe = Color(0xFFFFB300);
    var ground = 0.0;
    void leg((double, double, double) a, Color c) {
      final knee = pt(hip, a.$1, 38), ankle = pt(knee, a.$2, 36), toe = pt(ankle, a.$3, 14);
      line([hip, knee], 15, c);
      if (a.$2 < -90) line([knee, ankle], 15, const Duo(0xFF131B36, 0xFFFFFFFF, 0xFFFFFFFF).pg);
      line([knee, ankle], 11, c);
      line([ankle, toe], 8, shoe);
      ground = math.max(ground, toe.dy);
    }

    void arm((double, double) a, Color c) {
      final elbow = pt(sh, a.$1, 25);
      line([sh, elbow, pt(elbow, a.$2, 22)], 9, c);
    }

    // the line of the body
    final top = Offset(hip.dx + (hip.dy - 6) * math.tan(f.lean * math.pi / 180), 6);
    for (var k = 0.0; k < 1; k += .1) {
      line([Offset.lerp(hip, top, k)!, Offset.lerp(hip, top, k + .045)!], 2, body.withValues(alpha: .9));
    }
    arm(f.arm2, far);
    leg(f.back, f.nearIsStance ? far : limb);
    line([hip, sh], 21, body);
    leg(f.near, limb);
    canvas.drawCircle(head, 12.5, Paint()..color = limb);
    arm(f.arm, limb);
    canvas.drawLine(Offset(6, ground + 6), Offset(122, ground + 6), Paint()..color = const Color(0xFF4A5F9E)..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(RunnerFigure o) => o.pull != pull || o.body != body || o.limb != limb;
}
