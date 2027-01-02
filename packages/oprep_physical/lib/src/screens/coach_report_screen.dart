// "कोच रिपोर्ट": where the runner loses time, lap by lap over the last runs, then what hurts, then advice.
// The advice itself comes from a table of the host ([advise]); what hurts stays on this page and is never shared.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../format.dart';
import '../models.dart';
import '../run_tracker.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/emboss.dart';
import '../widgets/game.dart';
import '../widgets/mentor_card.dart';
import '../widgets/watch_ui.dart';
import 'home_widgets.dart' show PFit;

const reportPains = ['shin', 'knee', 'ankle', 'thigh', 'tired', 'breath'];
const _painIcons = [Icons.airline_seat_legroom_extra_rounded, Icons.accessibility_new_rounded, Icons.do_not_step_rounded, Icons.directions_run_rounded, Icons.battery_2_bar_rounded, Icons.air_rounded];

typedef CoachAdvice = ({IconData icon, String title, String text});

/// Average seconds of every 400 m lap over [runs]; laps fewer than all of them have are left out.
List<double> lapAverages(List<RunSession> runs) {
  final all = [for (final r in runs) if (r.lapsMs.length >= 2) splitDurations(r.lapsMs)];
  if (all.isEmpty) return const [];
  final n = all.map((l) => l.length).reduce(math.min);
  return [for (var i = 0; i < n; i++) all.fold<int>(0, (a, l) => a + l[i]) / all.length / 1000];
}

class CoachReportScreen extends StatefulWidget {
  const CoachReportScreen({super.key, required this.s, required this.runs, required this.advise, this.onListen, this.onMentor, this.picked = const {}, this.verdict});

  /// What the laps say, from the same table as the spoken report: the lap where the pace breaks, or a sentence.
  final ({int? lap, String text})? verdict;
  final PStrings s;

  /// Finished runs of one exam, oldest first; the last four count.
  final List<RunSession> runs;
  final List<CoachAdvice> Function(Set<String> pains) advise;
  final ValueChanged<Set<String>>? onListen;
  final OnMentor? onMentor;
  final Set<String> picked;
  @override
  State<CoachReportScreen> createState() => _CoachReportScreenState();
}

class _CoachReportScreenState extends State<CoachReportScreen> {
  late Set<String> _pains = {...widget.picked};
  PStrings get s => widget.s;

  @override
  Widget build(BuildContext context) {
    final last = widget.runs.length > 4 ? widget.runs.sublist(widget.runs.length - 4) : widget.runs;
    final laps = lapAverages(last), advice = widget.advise(_pains);
    return themed(Scaffold(
      appBar: pAppBar(context, s.t('cr_title')),
      body: PageBack(
        stadium: true,
        child: SafeArea(
          top: false,
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 8), children: [
                if (laps.isEmpty)
                  Text(s.t('cr_none'), textAlign: TextAlign.center, style: wRow.copyWith(color: PC.text.pg))
                else ...[
                  GoldHead(s.f('cr_last', {'n': '${last.length}'}), size: 18),
                  const SizedBox(height: 8),
                  _laps(laps),
                ],
                const SizedBox(height: 14),
                GoldHead(s.t('cr_pain'), size: 17),
                const SizedBox(height: 8),
                for (var r = 0; r < 3; r++) ...[
                  if (r > 0) const SizedBox(height: 6),
                  Row(children: [for (final i in [r * 2, r * 2 + 1]) ...[if (i.isOdd) const SizedBox(width: 6), Expanded(child: _pain(i))]]),
                ],
                if (advice.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  GoldHead(s.t('cr_advice'), size: 17),
                  const SizedBox(height: 8),
                  for (final a in advice) ...[_advice(a), const SizedBox(height: 7)],
                ],
                const SizedBox(height: 10),
                Text(s.t('cr_danger'), key: const ValueKey('cr_danger'), textAlign: TextAlign.center, style: wSmall.copyWith(fontSize: 14, color: PC.text.pg)),
                if (widget.onMentor != null && !_pains.any(const {'shin', 'knee', 'ankle', 'thigh'}.contains)) ...[const SizedBox(height: 12), MentorCard(s: s, onOpen: widget.onMentor!)],
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: ActionBtn(key: const ValueKey('cr_listen'), label: s.t('cr_listen'), icon: Icons.volume_up_rounded, onTap: () => widget.onListen?.call(_pains)),
            ),
          ]),
        ),
      ),
    ));
  }

  Widget _laps(List<double> laps) {
    final v = widget.verdict, slow = v?.lap != null && v!.lap! <= laps.length ? v.lap! - 1 : laps.indexOf(laps.reduce(math.max)), fast = laps.reduce(math.min), worst = laps[slow], top = laps.reduce(math.max);
    final broken = v != null ? v.lap != null : worst - fast >= 2; // two seconds of 400 m: less is within the noise of GPS
    return Container(
      key: const ValueKey('cr_laps'),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: 12, side: BorderSide(color: G.gold2.pg, width: 1.2)),
        gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.cardGrad),
      ),
      child: Column(children: [
        SizedBox(
          height: 138,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (i, x) in laps.indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: _bar(i, x, .45 + .55 * (top == fast ? 0 : (x - fast) / (top - fast)), broken && i == slow)),
            ],
          ]),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Icon(broken || v != null ? Icons.flag_rounded : Icons.check_circle_rounded, size: 24, color: broken ? WC.title.pg : PC.greenText.pg),
          const SizedBox(width: 8),
          Expanded(child: Text(broken ? s.f('cr_break', {'l': '${slow + 1}', 'n': '${(worst - fast).round()}'}) : v?.text ?? s.t('cr_even'), style: wRow.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: broken ? WC.title.pg : PC.greenText.pg))),
        ]),
      ]),
    );
  }

  Widget _bar(int i, double sec, double part, bool bad) {
    final c = bad ? const [Color(0xFFFFE27A), Color(0xFFFF9D00), Color(0xFF8A4300)] : const [Color(0xFF8FF0B5), Color(0xFF27B163), Color(0xFF0D5A2F)];
    return Column(mainAxisAlignment: MainAxisAlignment.end, children: [
      PFit(Text(fmtClock(sec), style: numStyle(19, color: bad ? WC.title.pg : PC.text.pg)), alignment: Alignment.center),
      const SizedBox(height: 3),
      Container(
        height: 78 * part,
        decoration: ShapeDecoration(shape: const ChamferShape(cut: 7), gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c)),
        child: const CustomPaint(painter: Emboss(ChamferShape(cut: 7), depth: 4, light: .5), child: SizedBox.expand()),
      ),
      const SizedBox(height: 4),
      PFit(Text(s.f('cr_lap', {'n': '${i + 1}'}), style: wSmall.copyWith(fontWeight: FontWeight.w700, color: PC.text.pg)), alignment: Alignment.center),
    ]);
  }

  Widget _pain(int i) {
    final id = reportPains[i], on = _pains.contains(id);
    return PlaceBtn(
        key: ValueKey('cr_$id'), icon: on ? Icons.check_box_rounded : _painIcons[i], label: s.t('cr_p_$id'), on: on, height: 44, onTap: () => setState(() => _pains = on ? ({..._pains}..remove(id)) : {..._pains, id}));
  }

  Widget _advice(CoachAdvice a) => Container(
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
        decoration: ShapeDecoration(color: WC.row.pg, shape: ChamferShape(cut: 9, side: BorderSide(color: WC.boxLine.pg, width: 1.2))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(a.icon, size: 26, color: G.gold1.pg),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.title, style: wRow.copyWith(fontSize: 15, fontWeight: FontWeight.w800, color: WC.title.pg)),
              Text(a.text, style: wSmall.copyWith(fontSize: 15, color: PC.text.pg)),
            ]),
          ),
        ]),
      );
}
