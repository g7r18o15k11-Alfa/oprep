import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/plain.dart';

import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../physical_log.dart';
import '../run_tracker.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import 'home_widgets.dart' show PSlab, RunShareButton;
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
        rule != null && r.reachedTarget && r.targetTimeMs != null && sameRunDistance(r.targetMeters, target) ? PetEngine.scoreEvent(rule, r.targetTimeMs! / 1000) : null;
    final best = target == null ? null : bestExamTimeMs(mine, exam, gender, target);
    double? longest;
    double? bestPace;
    for (final r in mine) {
      if (longest == null || r.distanceMeters > longest) longest = r.distanceMeters;
      final p = r.paceSecPerKm;
      if (p != null && r.distanceMeters >= 400 && (bestPace == null || p < bestPace)) bestPace = p;
    }
    return themed(Scaffold(
      appBar: AppBar(title: Text(s.t('run_history'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            if (exams.length == 1)
              Text(examName(s, exam), style: pH2.copyWith(color: Plain.title(PC.text.pg)))
            else
              Wrap(spacing: 6, children: [
                for (final e in exams) PSlab(label: s.t('exam_short_${e.id}'), selected: e == exam, onTap: () => setState(() => exam = e)),
              ]),
            const SizedBox(height: 6),
            if (mine.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Text(s.t('no_runs'), textAlign: TextAlign.center, style: pBody.copyWith(color: PC.muted.pg)),
              )
            else ...[
              PBox(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _best(s.t('best_exam_time'), best == null ? '–' : fmtClockMs(best.round())),
                  _best(s.t('longest'), longest == null ? '–' : fmtDistance(s, longest)),
                  _best(s.t('best_pace'), fmtPace(s, bestPace)),
                ]),
              ),
              const SizedBox(height: 12),
              for (final r in mine) ...[
                PBox(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RunDetailScreen(run: r, lang: lang, onShareRun: widget.onShareRun))),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(fmtDate(s, r.startedAt), style: pBody),
                        Text('${fmtDistance(s, r.distanceMeters)} · ${fmtPace(s, r.paceSecPerKm)}', style: pSmall),
                      ]),
                    ),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(fmtClockMs(r.reachedTarget ? r.targetTimeMs! : r.elapsedMs), style: numStyle(20)),
                      if (verdict(r) case final v?)
                        Text(v.passed ? (v.rule.scored ? s.f('marks_n', {'n': v.marks}) : s.t('pass')) : s.t('fail'),
                            style: pSmall.copyWith(color: v.passed ? PC.lime : PC.redText)),
                    ]),
                  ]),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ]),
    ));
  }

  Widget _best(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(label, style: pBody.copyWith(fontSize: 15))),
          Text(value, style: numStyle(18, color: PC.lime)),
        ]),
      );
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
      appBar: AppBar(title: Text(fmtDate(s, run.startedAt))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        PBox(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(run.reachedTarget ? s.f('finish_time', {'dist': fmtDistance(s, run.targetMeters)}) : s.t('not_reached'), style: pSmall),
            Text(fmtClockMs(run.reachedTarget ? run.targetTimeMs! : run.elapsedMs), style: numStyle(40)),
            Text('${fmtDistance(s, run.distanceMeters)} · ${s.t('pace_avg')} ${fmtPace(s, run.paceSecPerKm)}', style: pSmall),
            if (onShareRun case final share?) ...[const SizedBox(height: 6), RunShareButton(s: s, onTap: () => share(run))],
          ]),
        ),
        const SizedBox(height: 12),
        if (durs.isNotEmpty)
          PBox(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(s.t('splits'), style: pSmall),
              for (var i = 0; i < durs.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    Expanded(child: Text(s.f('split_n', {'n': i + 1}), style: pBody.copyWith(fontSize: 15))),
                    Text(fmtClock(durs[i] / 1000), style: numStyle(16)),
                  ]),
                ),
            ]),
          ),
        const SizedBox(height: 12),
        Text(s.t('route'), style: pSmall.copyWith(color: PC.muted.pg)),
        const SizedBox(height: 6),
        RouteView(route: run.route, height: 260, scaleLabel: (m) => fmtDistance(s, m)),
      ]),
    ));
  }
}
