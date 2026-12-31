// What the running screen shows about the pace. It asks the coach's own rule ([RunCoach.verdictOf]) at every 50 m mark,
// with the 200 m before it, so at a 200 m mark the colour and the spoken line always come from the same numbers.

import 'pet_engine.dart';
import 'pet_rules.dart';
import 'run_coach.dart';
import 'run_target.dart';
import 'run_tracker.dart';

/// [none] = nothing to say yet (just started, paused, standing, vehicle).
enum RunCue { none, faster, onPace, slower }

class RunReading {
  const RunReading({this.cue = RunCue.none, this.finishSec, this.score});
  final RunCue cue;

  /// Finish time if the rest is run like the last 200 m; null = still measuring.
  final double? finishSec;
  final EventScore? score;
}

RunCue cueOfVerdict(PaceVerdict v, {required PaceZone zone, required bool meets}) => switch (v) {
      PaceVerdict.cut => RunCue.faster,
      PaceVerdict.tooFast => RunCue.slower,
      PaceVerdict.onPlan || PaceVerdict.keep => RunCue.onPace,
      // the coach is silent: too late for a step he could name, or a runner who is making up time (never told off)
      PaceVerdict.none => meets || zone == PaceZone.faster ? RunCue.onPace : RunCue.faster,
    };

/// The state of the run right now.
RunReading readRun(RunTracker t, EventRule rule, RunTarget target) {
  if (t.vehicle || t.marksMs.length < 2) return const RunReading();
  const w = RunCoach.everyMeters;
  final mark = t.marksMs.length * RunTracker.markMeters, window = mark >= w ? w : 100.0;
  final last = t.windowMs(window)!, at = t.marksMs.last;
  final speed = window * 1000 / last;
  final proj = projectFinishSeconds(elapsedSec: at / 1000, distance: mark, target: t.targetMeters, speedMps: speed);
  if (proj == null) return const RunReading();
  // whoever stops sees the finish slip away before the next mark; 3 s are allowed for the ragged GPS points
  final now = t.elapsedMs / 1000 + t.remainingMeters / speed;
  final finish = now > proj + 3 ? now : proj;
  final score = projectedScore(rule, finish);
  final crawl = t.speedNowMps;
  if (t.state != RunState.running || crawl != null && crawl < RunCoach.crawlMps) return RunReading(finishSec: finish, score: score);
  final zone = target.zone(last, window);
  if (window < w) return RunReading(cue: zone == PaceZone.slower ? RunCue.faster : RunCue.onPace, finishSec: finish, score: score);
  final v = RunCoach.verdictOf(rule, 'hi', target, CheckpointEvent(meters: mark, atMs: at, lastMs: last, projectedSec: proj), beforeMs: t.windowMs(w, at: mark - w));
  return RunReading(cue: cueOfVerdict(v.kind, zone: zone, meets: projectedScore(rule, proj).value! <= target.lastSecond), finishSec: finish, score: score);
}

/// Keeps a colour for at least [holdMs], so that it never flickers between two GPS points.
class CueKeeper {
  static const holdMs = 4000;
  RunCue shown = RunCue.none;
  int _since = 0;

  /// [atMs] = the running clock.
  RunCue show(RunCue next, int atMs) {
    if (next == shown) return shown;
    if (next == RunCue.none || shown == RunCue.none || atMs - _since >= holdMs) {
      shown = next;
      _since = atMs;
    }
    return shown;
  }
}

/// Laps of 400 m in a race: 4 for 1600 m and for a mile (its last 9 m are no lap), 13 for 5 km.
int lapCount(double meters) => ((meters / RunTarget.lapMeters) - .03).ceil();
