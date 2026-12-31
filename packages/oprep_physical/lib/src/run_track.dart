// TRACK-MODE ADAPTER: the only place where the running watch touches RunTracker's 400 m track mode.

import 'pet_rules.dart';
import 'run_coach.dart';
import 'run_target.dart';
import 'run_tracker.dart';

/// Length of a lap of a measured track; null = track mode off.
double? trackLapOf(bool track) => track ? RunTarget.lapMeters : null;

RunTracker newRunTracker({required EventRule rule, required bool track, required int Function(double) grade, required void Function(RunEvent) onEvent, Duration Function()? clock}) =>
    RunTracker(
      targetMeters: rule.distanceMeters!,
      checkpointMeters: RunCoach.everyMeters,
      grade: grade,
      onEvent: onEvent,
      clock: clock,
      trackLapM: trackLapOf(track),
    );

/// Laps counted in track mode, and whether the last one was snapped to 400 m; null = track mode off.
({int done, bool corrected})? trackLaps(RunTracker t) => t.trackLapM == null ? null : (done: t.lapsDone, corrected: t.lastLapCorrected);
