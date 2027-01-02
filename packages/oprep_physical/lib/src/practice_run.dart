// A run that is not the exam's test: a distance and a time of the runner's own, two laps of one rhythm, or an easy or
// medium run on a day with a sore leg. It is kept in the history but never in the exam's marks, bests or chart.

import 'format.dart';
import 'models.dart';
import 'pet_rules.dart';
import 'run_coach.dart';
import 'run_settings.dart';
import 'run_target.dart';
import 'run_tracker.dart';
import 'strings.dart';
import 'test_coach.dart';

class PracticeRun {
  const PracticeRun({required this.meters, required this.seconds, this.kind = RunKind.practice});

  /// Two laps of 400 m, each in [lap] seconds.
  const PracticeRun.rhythm(int lap)
      : meters = 800,
        seconds = lap * 2,
        kind = RunKind.rhythm;

  /// [test] = the seconds the runner needs for 1600 m today. Easy: slow enough to talk; medium: no full effort.
  PracticeRun.easy(double test)
      : meters = _easyLaps(test) * 400,
        seconds = (_easyLaps(test) * test / 4 * easyPace).round(),
        kind = RunKind.easy;

  /// Full laps in about 17 minutes ("15–20 मिनट आराम से").
  static int _easyLaps(double test) => (1020 / (test / 4 * easyPace)).round().clamp(3, 12);
  PracticeRun.tempo(double test)
      : meters = 1600,
        seconds = (test * tempoPace).round(),
        kind = RunKind.tempo;

  final int meters, seconds;
  final RunKind kind;

  /// Times the test's pace, from the coach report's table; quicker than [easyLimit] is no easy run any more.
  static const easyPace = 1.5, tempoPace = 1.23, easyLimit = 1.35;

  double get lapSec => seconds * 400 / meters;

  /// Pass or "not yet": no marks.
  EventRule get rule => EventRule(event: PetEvent.run, bands: [Band(seconds.toDouble(), 0)], scored: false, lowerIsBetter: true, distanceMeters: meters.toDouble(), source: '');
  RunTarget get target => RunTarget(seconds: seconds, inclusive: true, meters: meters.toDouble(), coachLapSec: lapSec.round());

  String title(PStrings s) => s.t('kind_${kind.name}');
}

class PracticeCoach implements RunSpeaker {
  PracticeCoach({required this.run, required this.tracker, required this.mode, required this.lang, required this.girl, required this.speak, this.beep, String? name, this.every = 200})
      : name = coachNameOf(name),
        _s = PStrings(lang);
  final PracticeRun run;
  final RunTracker tracker;
  final TalkMode mode;
  final String lang;
  final bool girl;
  final String? name;
  final int every;
  final void Function(String text) speak;

  /// A short run has no time for words: a beep every 25 m at the wanted pace.
  final void Function()? beep;
  final PStrings _s;
  int _next = 100, _beeps = 0;
  bool _started = false, _vehicle = false;

  bool get _easy => run.kind == RunKind.easy;
  bool get _short => run.meters < 400;

  void _say(String id, [Map<String, int> v = const {}]) {
    if (TestCoach.line(id, mode: mode, lang: lang, girl: girl, name: name, v: v) case final x?) speak(x);
  }

  @override
  void start({bool countedDown = false}) {}

  @override
  void onEvent(RunEvent e) {
    if (e is VehicleEvent) _vehicle = true;
    if (e is! FinishEvent) return;
    _vehicle || tracker.vehicle ? speak(_s.t('v_vehicle')) : _say('finish');
  }

  @override
  void tick() {
    if (tracker.state != RunState.running || tracker.vehicle) return;
    if (_short) {
      if (beep != null && _beeps < run.meters ~/ 25 && tracker.elapsedMs >= run.seconds * 1000 * 25 / run.meters * (_beeps + 1)) {
        _beeps++;
        beep!();
      }
      return;
    }
    if (!_started && tracker.distance >= 30) {
      _started = true;
      return _say(_easy ? 'easy_start' : 'start');
    }
    while (tracker.distance >= _next && _next < run.meters) {
      final at = _next, ms = tracker.msAt(at.toDouble());
      if (ms == null) return;
      _next += 100;
      if (tracker.elapsedMs - ms > TestCoach.maxLateMs) continue;
      if (_easy) {
        // faster than a medium run: that is another day's work
        final w = tracker.windowMs(200);
        if (at % 400 == 0 && w != null && w < run.lapSec * 500 * PracticeRun.easyLimit / PracticeRun.easyPace) return _say('easy_slow');
        continue;
      }
      if (at % 400 == 0) {
        final lap = (ms - (tracker.msAt(at - 400.0) ?? 0)) / 1000, want = run.lapSec, v = {'lap': lap.round(), 'next': want.round()};
        // within two percent and a second the rhythm is right
        return _say(lap <= want - 4 ? 'lap_fast' : (lap <= want * 1.02 + 1 ? 'lap_on' : 'lap_slow'), v);
      }
      if (at % every != 0 || run.meters - at < 100) continue;
      final d = ms / 1000 - run.lapSec * at / 400;
      return _say(d.abs() < 1.5 ? 'on_time' : (d < 0 ? 'ahead' : 'behind'), {'d': d.abs().round()});
    }
  }

  /// After the jog: the time, and how far from the wanted one.
  String resultText(int ms) {
    final sec = (ms / 1000).round(), d = sec - run.seconds;
    return [
      TestCoach.line('after50', mode: mode, lang: lang, girl: girl)!,
      _s.f('pr_v_time', {'t': spokenTime(_s, sec)}),
      if (!_easy && d != 0) _s.f(d < 0 ? 'pr_v_under' : 'pr_v_over', {'n': d.abs()}),
    ].join(' ');
  }
}
