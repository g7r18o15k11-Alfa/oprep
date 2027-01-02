import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/plain.dart';

import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../physical_log.dart';
import '../run_tracker.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/route_map.dart';
import '../widgets/watch_ui.dart' show WC;
import 'home_widgets.dart' show PSlab, RunShareButton, gradeColor;
import 'run_watch_screen.dart' show bestExamTimeMs;

/// Saved GPS runs of one exam (this gender) with personal bests. Opens on [exam]; when other exams have runs too, chips
/// on top switch to them. Two exams' runs are never in one list.
class RunHistoryScreen extends StatefulWidget {
  const RunHistoryScreen({super.key, required this.runs, required this.exam, required this.gender, required this.lang, this.region = PetRegion.general, this.onShareRun});

  /// Share the picture of a saved run; null = no share button on its page.
  final ValueChanged<RunSession>? onShareRun;
  final List<RunSession> runs;
  final PetRegion region;
  final PetExam exam;
  final PetGender gender;
  final String lang;

  @override
  State<RunHistoryScreen> createState() => _RunHistoryScreenState();
}

class _RunHistoryScreenState extends State<RunHistoryScreen> {
  late PetExam exam = widget.exam;

  @override
  Widget build(BuildContext context) {
    final RunHistoryScreen(:runs, :gender, :region, :lang) = widget;
    final s = PStrings(lang);
    final exams = [for (final e in PetExam.values) if (e == widget.exam || runs.any((r) => r.exam == e && r.gender == gender)) e];
    final mine = [for (final r in runs) if (r.gender == gender && r.exam == exam) r]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    final rule = PetEngine.rules(exam, gender, region: region).run;
    final target = rule?.distanceMeters;
    EventScore? verdict(RunSession r) =>
        rule != null && r.counts && r.reachedTarget && r.targetTimeMs != null && sameRunDistance(r.targetMeters, target) ? PetEngine.scoreEvent(rule, r.targetTimeMs! / 1000) : null;
    final best = target == null ? null : bestExamTimeMs(mine, exam, gender, target);
    double? longest;
    double? bestPace;
    for (final r in mine) {
      if (r.vehicle) continue;
      if (longest == null || r.distanceMeters > longest) longest = r.distanceMeters;
      final p = r.paceSecPerKm;
      if (p != null && r.distanceMeters >= 400 && (bestPace == null || p < bestPace)) bestPace = p;
    }
    return themed(Scaffold(
      appBar: pAppBar(context, s.t('run_history')),
      body: ListView(padding: PS.page, children: [
            if (exams.length == 1)
              Text(examName(s, exam), style: pH2.copyWith(color: Plain.title(PC.text.pg)))
            else
              Wrap(spacing: 6, children: [
                for (final e in exams) PSlab(label: s.t('exam_short_${e.id}'), selected: e == exam, onTap: () => setState(() => exam = e)),
              ]),
            const SizedBox(height: 4),
            if (mine.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Column(children: [
                  Icon(Icons.directions_run_rounded, size: 40, color: PC.muted.pg),
                  const SizedBox(height: 6),
                  Text(s.t('no_runs'), textAlign: TextAlign.center, style: pBody.copyWith(color: PC.muted.pg)),
                ]),
              )
            else ...[
              PBox(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _best(s.t('best_exam_time'), best == null ? '–' : fmtClockMs(best.round())),
                  _best(s.t('longest'), longest == null ? '–' : fmtDistance(s, longest)),
                  _best(s.t('best_pace'), fmtPace(s, bestPace)),
                ]),
              ),
              SizedBox(height: PS.gap),
              for (final r in mine) ...[
                PBox(
                  padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RunDetailScreen(run: r, lang: lang, onShareRun: widget.onShareRun))),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(fmtDate(s, r.startedAt), style: pBody),
                        Text('${fmtDistance(s, r.distanceMeters)} · ${fmtPace(s, r.paceSecPerKm)}', style: pSmall),
                        if (r.kind != RunKind.test) Text(s.t('kind_${r.kind.name}'), style: pSmall.copyWith(fontWeight: FontWeight.w700, color: WC.title)),
                        if (r.vehicle) VehicleLabel(s),
                      ]),
                    ),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(fmtClockMs(r.reachedTarget ? r.targetTimeMs! : r.elapsedMs), style: numStyle(18, color: r.vehicle ? PC.muted : PC.text)),
                      if (verdict(r) case final v?)
                        Text(v.passed ? (v.rule.scored ? s.f('marks_n', {'n': v.marks}) : s.t('pass')) : s.t('fail'),
                            style: pSmall.copyWith(fontWeight: FontWeight.w800, color: gradeColor(v))),
                    ]),
                    const Icon(Icons.chevron_right_rounded, color: PC.muted),
                  ]),
                ),
                const SizedBox(height: PS.tight),
              ],
            ],
          ]),
    ));
  }

  Widget _best(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(label, style: pBody)),
          Text(value, style: numStyle(17, color: PC.lime)),
        ]),
      );
}

/// "वाहन की चाल: गिनी नहीं गई"
class VehicleLabel extends StatelessWidget {
  const VehicleLabel(this.s, {super.key, this.style = pSmall});
  final PStrings s;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Text(s.t('rw_vehicle_tag'), style: style.copyWith(fontWeight: FontWeight.w800, color: PC.redText));
}

/// One saved run: time, splits, route shape.
class RunDetailScreen extends StatelessWidget {
  const RunDetailScreen({super.key, required this.run, required this.lang, this.onShareRun});

  /// null = no share button.
  final ValueChanged<RunSession>? onShareRun;
  final RunSession run;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final s = PStrings(lang);
    final durs = splitDurations(run.splitsMs);
    return themed(Scaffold(
      appBar: pAppBar(context, fmtDate(s, run.startedAt)),
      body: ListView(padding: PS.page, children: [
        PBox(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(run.kind == RunKind.test ? examName(s, run.exam) : s.t('kind_${run.kind.name}'), style: pH3),
            Text(run.reachedTarget ? s.f('finish_time', {'dist': fmtDistance(s, run.targetMeters)}) : s.t('not_reached'), style: pSmall),
            Text(fmtClockMs(run.reachedTarget ? run.targetTimeMs! : run.elapsedMs), style: numStyle(38)),
            Text('${fmtDistance(s, run.distanceMeters)} · ${s.t('pace_avg')} ${fmtPace(s, run.paceSecPerKm)}', style: pSmall),
            if (run.vehicle) VehicleLabel(s, style: pBody) else if (run.kind == RunKind.test) if (onShareRun case final share?) ...[const SizedBox(height: 2), RunShareButton(s: s, onTap: () => share(run))],
          ]),
        ),
        SizedBox(height: PS.gap),
        if (durs.isNotEmpty) ...[
          PBox(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(s.t('splits'), style: pH3.copyWith(color: Plain.title(PC.text))),
              for (var i = 0; i < durs.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    Expanded(child: Text(s.f('split_n', {'n': i + 1}), style: pBody)),
                    Text(fmtClock(durs[i] / 1000), style: numStyle(nRow)),
                  ]),
                ),
            ]),
          ),
          SizedBox(height: PS.gap),
        ],
        Text(s.t('route'), style: pH3.copyWith(color: Plain.title(PC.text.pg))),
        const SizedBox(height: 4),
        // वही नक़्शा जो दौड़ पूरी होने पर दिखा था: 100-100 मीटर के निशान, शुरू का झंडा, पैमाना
        SizedBox(height: 280, child: RouteMap(route: run.route, meters: run.routeMeters, s: s, emptyText: s.t('rm_none'))),
      ]),
    ));
  }
}
