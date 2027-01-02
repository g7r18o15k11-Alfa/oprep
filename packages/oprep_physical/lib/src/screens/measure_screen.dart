// "अपना ट्रैक नापें": walk a road once, mark start and finish, run there every day.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../strings.dart';
import '../theme.dart';
import '../widgets/game.dart';
import '../widgets/watch_ui.dart';
import 'home_widgets.dart' show PFit;
import 'practice_screen.dart';

typedef MyTrack = ({String name, int meters});

class MeasureScreen extends StatefulWidget {
  const MeasureScreen({super.key, required this.s, this.walked, this.accuracy, this.tracks = const [], this.onStart, this.onEnd});
  final PStrings s;

  /// Metres walked since the start mark; null = not started.
  final double? walked;
  final int? accuracy;
  final List<MyTrack> tracks;
  final ValueChanged<int>? onStart;
  final VoidCallback? onEnd;
  @override
  State<MeasureScreen> createState() => _MeasureScreenState();
}

class _MeasureScreenState extends State<MeasureScreen> {
  int _m = 1600;
  PStrings get s => widget.s;

  @override
  Widget build(BuildContext context) {
    final w = widget.walked, left = math.max(0, _m - (w ?? 0).round());
    return themed(Scaffold(
      appBar: pAppBar(context, s.t('mt_title')),
      body: PageBack(
        stadium: true,
        child: SafeArea(
          top: false,
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 8), children: [
                GoldHead(s.t(w == null ? 'mt_dist' : 'mt_walk'), size: 18),
                const SizedBox(height: 8),
                if (w == null) DistanceGrid(s: s, value: _m, onPick: (m) => setState(() => _m = m)),
                const SizedBox(height: 14),
                SizedBox(height: 190, child: CustomPaint(key: const ValueKey('mt_road'), painter: _Road((w ?? 0) / _m), child: Align(
                  alignment: const Alignment(0, -1),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('${(w ?? 0).round()}', style: numStyle(64, color: PC.text.pg).copyWith(height: 1.05, shadows: Plain.on ? null : const [Shadow(color: Color(0xCC000000), offset: Offset(0, 4), blurRadius: 3)])),
                    Text('/ $_m ${s.t('rn_m')}', style: numStyle(20, color: WC.title.pg)),
                  ]),
                ))),
                const SizedBox(height: 10),
                if (w != null) Center(child: Text(s.f('mt_left', {'n': '$left'}), style: numStyle(26, color: PC.greenText.pg))),
                const SizedBox(height: 6),
                if (widget.accuracy case final a?) Center(child: Text('${s.t('rd_gps')} ±$a ${s.t('rn_m')}', style: wRow.copyWith(fontSize: 15, color: PC.greenText.pg))),
                Text(s.t('mt_note'), textAlign: TextAlign.center, style: wSmall.copyWith(fontSize: 15, color: PC.text.pg)),
                if (w == null && widget.tracks.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  GoldHead(s.t('mt_saved'), size: 18),
                  const SizedBox(height: 6),
                  for (final (i, t) in widget.tracks.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: LineRow(icon: Icons.route_rounded, color: WC.badges[i % WC.badges.length], label: t.name, height: 46, end: PFit(Text('${t.meters} ${s.t('rn_m')}', style: wRow.copyWith(color: WC.title))), onTap: () {}),
                    ),
                ],
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: ActionBtn(
                  key: const ValueKey('mt_go'),
                  label: s.t(w == null ? 'mt_start' : 'mt_end'),
                  icon: w == null ? Icons.place_rounded : Icons.sports_score_rounded,
                  tone: w == null ? ActTone.gold : ActTone.green,
                  onTap: w == null ? () => widget.onStart?.call(_m) : widget.onEnd),
            ),
          ]),
        ),
      ),
    ));
  }
}

/// A road from the start mark to the flag, with the part already walked in gold.
class _Road extends CustomPainter {
  _Road(this.part);
  final double part;
  @override
  void paint(Canvas c, Size z) {
    final p = Path()
      ..moveTo(26, z.height - 22)
      ..cubicTo(z.width * .36, z.height - 6, z.width * .42, z.height - 66, z.width * .62, z.height - 44)
      ..cubicTo(z.width * .78, z.height - 28, z.width * .82, z.height - 70, z.width - 26, z.height - 62);
    Paint line(Color x, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w
      ..color = x;
    c.drawPath(p.shift(const Offset(0, 5)), line(const Color(0x80000000), 26));
    c.drawPath(p, line(const Color(0xFFE9EDF8), 26));
    c.drawPath(p, line(const Color(0xFF3A4157), 21));
    final m = p.computeMetrics().single, at = m.length * part.clamp(0, 1);
    for (var x = 6.0; x < m.length; x += 22) {
      c.drawPath(m.extractPath(x, x + 10), line(const Color(0x99FFFFFF), 2.5));
    }
    if (part > 0) {
      c.drawPath(m.extractPath(0, at), line(const Color(0x66FFB300), 24));
      c.drawPath(m.extractPath(0, at), line(const Color(0xFFFFB300), 9));
    }
    void mark(Offset o, IconData i, Color k) {
      final t = TextPainter(text: TextSpan(text: String.fromCharCode(i.codePoint), style: TextStyle(fontFamily: i.fontFamily, fontSize: 38, color: k, shadows: const [Shadow(color: Color(0xCC000000), offset: Offset(0, 3), blurRadius: 3)])), textDirection: TextDirection.ltr)..layout();
      t.paint(c, o - Offset(t.width / 2, t.height - 2));
      t.dispose();
    }

    mark(m.getTangentForOffset(0)!.position, Icons.place_rounded, const Color(0xFF3BD07B));
    mark(m.getTangentForOffset(m.length)!.position, Icons.sports_score_rounded, const Color(0xFFFFE27A));
    if (part > 0) mark(m.getTangentForOffset(at)!.position + const Offset(0, 4), Icons.directions_walk_rounded, const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(_Road old) => old.part != part;
}
