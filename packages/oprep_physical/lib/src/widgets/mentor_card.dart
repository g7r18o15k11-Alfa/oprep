// "जौहर सर से सीखिए": the academy's own trainer, one tap from the runner who wants to run better.
// One per page at most, never during a run.
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../format.dart';
import '../pet_engine.dart' show EventScore;
import '../run_tracker.dart' show splitDurations;
import '../strings.dart';
import '../theme.dart';
import '../screens/home_widgets.dart' show PFit;
import 'emboss.dart';
import 'watch_ui.dart';

/// The host opens WhatsApp or the dialler; the number is its own.
enum MentorWay { whatsapp, call }

/// What the runner would ask the trainer about.
enum MentorTopic { bounding, base }

typedef OnMentor = void Function(MentorWay way, MentorTopic topic);

/// Why the end of a run was slower than its start.
enum Fade {
  /// No real loss.
  none,

  /// Slower at the end, inside the time the plan keeps in hand for a tired last lap.
  small,

  /// The first lap was well over the rhythm and the last two paid for it: that is the reason to name first.
  fastStart,

  /// The last of four laps lost more than the time in hand, without a fast start: the aerobic base may be weak.
  base,
}

/// Seconds the plan keeps in hand for the last lap (pacing_data.json, cushion.default_s).
const lastLapCushion = 20;

/// The limits are those of the coach report (coach_report.json: fast_vs_target_pct 3, fade_pct 6), measured against the
/// rhythm lap the runner was given, so that the result and the report name the same reason.
Fade fadeOf(List<int> lapsMs, int rhythmSec) {
  if (lapsMs.length < 2) return Fade.none;
  final d = [for (final x in splitDurations(lapsMs)) x / 1000], best = d.reduce((a, b) => a < b ? a : b);
  if (d.length >= 4) {
    final late = (d[d.length - 2] + d.last) / 2;
    if (d.first <= rhythmSec * .97 && late >= d.first * 1.06) return Fade.fastStart;
    if (d.last - (d[0] + d[1]) / 2 > lastLapCushion) return Fade.base;
  }
  return d.last - best >= 2 ? Fade.small : Fade.none; // two seconds of 400 m: less is within the noise of GPS
}

/// Share of the run's marks under which the trainer is offered.
const mentorBelowShare = .5;

/// Under the average: the run was not passed, or it earned less than half of its marks. A run without marks: not passed.
bool belowAverage(EventScore sc) => !sc.passed || sc.maxMarks > 0 && sc.marks < sc.maxMarks * mentorBelowShare;

ShapeDecoration _box() => ShapeDecoration(
    shape: ChamferShape(cut: 12, side: BorderSide(color: G.gold2.pg, width: 1.4)), gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.cardGrad));

Widget _head(IconData icon, String title) => Row(children: [
      Container(
        width: 46,
        height: 46,
        decoration: const ShapeDecoration(shape: ChamferShape(cut: 9), gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE27A), Color(0xFFFF9D00)])),
        child: CustomPaint(foregroundPainter: const Emboss(ChamferShape(cut: 9), depth: 3, light: .5), child: Center(child: Icon(icon, size: 30, color: const Color(0xFF2A1600)))),
      ),
      const SizedBox(width: 12),
      Expanded(child: Text(title, style: wRow.copyWith(fontSize: 18, height: 1.25, fontWeight: FontWeight.w800, color: WC.title.pg))),
    ]);

Widget _text(String x) => Text(x, style: wRow.copyWith(fontSize: 16, height: 1.35, color: PC.text.pg));

/// Two of the runner's own laps and what lies between them.
Widget _laps(PStrings s, (String, num) a, (String, num) b) {
  Widget one((String, num) x) => Column(children: [
        PFit(Text(x.$1, style: wSmall.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: PC.text.pg)), alignment: Alignment.center),
        Text(fmtClock(x.$2), style: numStyle(26, color: PC.text.pg)),
      ]);
  return Row(children: [
    Expanded(child: one(a)),
    Icon(Icons.trending_down_rounded, size: 30, color: WC.title.pg),
    Expanded(child: one(b)),
  ]);
}

class MentorCard extends StatelessWidget {
  const MentorCard({super.key, required this.s, required this.onOpen, this.lapsMs});
  final PStrings s;
  final OnMentor onOpen;

  /// The laps of a run that broke at the end ([Fade.base]); null = the invitation to learn bounding.
  final List<int>? lapsMs;
  @override
  Widget build(BuildContext context) {
    final d = lapsMs == null ? null : splitDurations(lapsMs!), topic = d == null ? MentorTopic.bounding : MentorTopic.base;
    return Container(
      key: const ValueKey('mentor'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _head(d == null ? Icons.directions_run_rounded : Icons.favorite_rounded, s.t(d == null ? 'mn_title' : 'mn_base')),
        const SizedBox(height: 8),
        if (d != null) ...[
          _laps(s, (s.t('mn_first2'), ((d[0] + d[1]) / 2000).round()), (s.f('cr_lap', {'n': '${d.length}'}), (d.last / 1000).round())),
          const SizedBox(height: 6),
          _text(s.t('mn_base_why')),
          const SizedBox(height: 6),
        ],
        _text(s.t(d == null ? 'mn_text' : 'mn_base_text')),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: ActionBtn(key: const ValueKey('mn_wa'), label: s.t('mn_wa'), icon: Icons.chat_rounded, tone: ActTone.green, onTap: () => onOpen(MentorWay.whatsapp, topic))),
          const SizedBox(width: 10),
          Expanded(child: ActionBtn(key: const ValueKey('mn_call'), label: s.t('mn_call'), icon: Icons.call_rounded, tone: ActTone.blue, onTap: () => onOpen(MentorWay.call, topic))),
        ]),
      ]),
    );
  }
}

/// [Fade.fastStart] in the runner's own numbers, with what to do next time. No invitation here: the reason is the pace.
class FastStartCard extends StatelessWidget {
  const FastStartCard({super.key, required this.s, required this.lapsMs, required this.rhythmSec});
  final PStrings s;
  final List<int> lapsMs;
  final int rhythmSec;
  @override
  Widget build(BuildContext context) {
    final d = splitDurations(lapsMs);
    return Container(
      key: const ValueKey('fast_start'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _head(Icons.speed_rounded, s.t('fs_title')),
        const SizedBox(height: 8),
        _laps(s, (s.f('cr_lap', {'n': '1'}), (d.first / 1000).round()), (s.f('cr_lap', {'n': '${d.length}'}), (d.last / 1000).round())),
        const SizedBox(height: 6),
        _text(s.f('fs_text', {'t': '$rhythmSec'})),
      ]),
    );
  }
}
