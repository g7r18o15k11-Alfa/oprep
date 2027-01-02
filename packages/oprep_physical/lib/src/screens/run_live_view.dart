import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../format.dart';
import '../pet_rules.dart';
import '../run_cue.dart';
import '../run_settings.dart';
import '../run_target.dart';
import '../run_track.dart';
import '../run_tracker.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/emboss.dart';
import '../widgets/game.dart';
import '../widgets/watch_faces.dart';
import '../widgets/watch_ui.dart';
import 'home_widgets.dart' show PFit;
import 'ready_pad.dart' show GpsNow, GpsState, runName, watchWords;

/// Green inside the lap band, gold when faster, red when slower: on a card.
Color paceZoneColor(PaceZone z) => switch (z) { PaceZone.inside => PC.green, PaceZone.faster => PC.yellow, PaceZone.slower => PC.redText };

/// "लक्ष्य 5:00 · लय 67 सेकंड"
String runTargetLine(PStrings s, RunTarget t) =>
    '${s.f('rw_t_goal', {'t': fmtClock(t.seconds)})} · ${s.f('rw_t_lap', {'a': t.coachLapSec, 'b': t.evenLapSec.round()})}';

/// Colours of the running screen. [paper] = "धूप" and the white theme: ink on white stays readable outdoors where a dark
/// screen only mirrors the sky.
class RunInk {
  const RunInk(this.paper);
  final bool paper;
  Color get text => paper ? const Color(0xFF0B0D12) : const Color(0xFFF3F5FF);
  Color get soft => paper ? const Color(0xFF3A4152) : const Color(0xFFB9C1DC);
  Color get gold => paper ? const Color(0xFF0B0D12) : const Color(0xFFFFE27A);
  Color get empty => paper ? const Color(0xFFD5DCE6) : const Color(0xFF2B3355);
  List<Color> get full => paper ? const [Color(0xFF1457B8), Color(0xFF123F86)] : const [Color(0xFFFFE27A), Color(0xFFFFB300)];
  Color get bad => paper ? const Color(0xFFB01722) : const Color(0xFFFF9A9A);
  Color get good => paper ? const Color(0xFF0F6B34) : const Color(0xFF7EE2A0);
  Color get warn => paper ? const Color(0xFF8A3D00) : const Color(0xFFF5D06B);
}

/// The window while running: watch, marks, cue, time and distance left, laps, one line of the coach. Nothing scrolls and
/// nothing has to be touched.
class RunLiveView extends StatelessWidget {
  const RunLiveView({
    super.key,
    required this.s,
    required this.exam,
    required this.rule,
    required this.choices,
    required this.target,
    required this.tracker,
    required this.now,
    required this.reading,
    required this.cue,
    required this.look,
    required this.paper,
    required this.line,
    required this.gps,
    required this.gpsLost,
    required this.voiceOn,
    required this.onVoice,
    required this.onPauseResume,
    required this.onStop,
    required this.onReset,
    this.locked = false,
    this.volume = false, this.onFinish,
  });

  /// The runner's own finish; with it the page is locked against touches (see [RunGuard]).
  final VoidCallback? onFinish;

  /// Free mode: the watch and the distance run, marks and coach stay closed.
  final bool locked;
  final PStrings s;

  /// The exam's name: always on top.
  final String exam;
  final EventRule rule;

  /// The exam's targets, hardest first (steps of a pass/fail exam).
  final List<RunTarget> choices;
  final RunTarget target;
  final RunTracker tracker;
  final ValueNotifier<WatchNow> now;
  final RunReading reading;
  final RunCue cue;
  final WatchLook look;
  final bool paper;

  /// The coach's current line; null = the target instead.
  final String? line;
  final GpsNow gps;
  final bool gpsLost, voiceOn;

  /// The phone's volume button finishes too.
  final bool volume;
  final ValueChanged<bool> onVoice;
  final VoidCallback onPauseResume, onStop, onReset;

  RunInk get ink => RunInk(paper);
  bool get _paused => tracker.state == RunState.paused;

  @override
  Widget build(BuildContext context) {
    final page = CustomPaint(
      key: const ValueKey('rw_edge'),
      painter: CueEdge(locked ? RunCue.none : cue, paper: paper),
      child: SafeArea(
        child: LayoutBuilder(builder: (context, b) {
          final h = b.maxHeight, tile = h >= 720 ? 116.0 : (h >= 600 ? 96.0 : 76.0), gap = h >= 720 ? 12.0 : (h >= 600 ? 8.0 : 5.0);
          final cols = [
            _head(),
            SizedBox(height: gap),
            Expanded(child: _watch()),
            SizedBox(height: gap),
            if (!locked || tracker.vehicle || gpsLost) ...[_Say(_status(), color: _statusColor, icon: _statusIcon), SizedBox(height: gap)],
            if (locked)
              _Say(s.t('free_live'), key: const ValueKey('rw_locked'), color: ink.gold, icon: Icons.lock_rounded)
            else
              SizedBox(height: tile, child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: _marks(tile)), const SizedBox(width: 8), SizedBox(width: 80, child: _cueTile())])),
            // a split screen: the numbers above say more than the bars
            if (h >= 460) ...[SizedBox(height: gap), _left(context), SizedBox(height: gap), _laps()],
            SizedBox(height: gap),
            if (onFinish == null)
              _buttons()
            else
              RunGuard(s: s, ready: tracker.handReady, left: (tracker.targetMeters * .75 - tracker.distance).ceil(), paused: _paused, onFinish: onFinish!, volume: volume, buttons: _buttons()),
          ];
          return Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 10), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: cols));
        }),
      ),
    );
    return paper ? ColoredBox(color: const Color(0xFFFFFFFF), child: page) : PageBack(child: page);
  }

  Widget _buttons() => Row(children: [
              Expanded(
                flex: 5,
                child: ActionBtn(
                    key: const ValueKey('rw_pause'),
                    tight: true,
                    label: s.t(_paused ? 'resume' : 'pause'),
                    icon: _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                    tone: _paused ? ActTone.green : ActTone.blue,
                    onTap: onPauseResume),
              ),
              const SizedBox(width: 7),
              Expanded(flex: 6, child: ActionBtn(key: const ValueKey('rw_stop'), tight: true, label: s.t('stop'), icon: Icons.stop_rounded, tone: ActTone.red, onTap: onStop)),
              const SizedBox(width: 7),
              Expanded(flex: 5, child: ActionBtn(key: const ValueKey('rw_reset'), tight: true, label: s.t('rn_reset'), icon: Icons.restart_alt_rounded, tone: ActTone.gold, onTap: onReset)),
            ]);

  // ---- one line of text

  String _status() => tracker.vehicle
      ? s.t('rw_vehicle')
      : gpsLost
          ? s.t('rn_gps_lost')
          : line ?? (tracker.distance < 100 ? s.t('rn_measuring') : lapGoal(s, target));
  Color get _statusColor => tracker.vehicle ? ink.bad : (gpsLost ? ink.warn : ink.text);
  IconData get _statusIcon => tracker.vehicle ? Icons.directions_car_rounded : (gpsLost ? Icons.gps_off_rounded : (line == null ? Icons.flag_rounded : Icons.campaign_rounded));

  // ---- what is being run: exam, distance, target

  Widget _head() => SizedBox(
        height: 40,
        child: DecoratedBox(
          decoration: const ShapeDecoration(
            gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2F49A8), Color(0xFF14204F)]),
            shape: SlantBorder(slant: 9),
            shadows: [OpGlow(color: Color(0x8C000000), offset: Offset(0, 3), blurRadius: 3)],
          ),
          child: CustomPaint(
            painter: const Emboss(SlantBorder(slant: 9)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 12, 0),
              child: Row(children: [
                Expanded(
                    flex: 6,
                    child: PFit(Text(exam, key: const ValueKey('rw_exam'), style: wRow.copyWith(fontSize: 18, fontWeight: FontWeight.w700, color: const Color(0xFFFFE27A))))),
                const SizedBox(width: 10),
                Expanded(
                  flex: 5,
                  child: PFit(
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(runName(s, rule), key: const ValueKey('rw_dist'), style: wRow.copyWith(color: const Color(0xFFFFFFFF))),
                        const SizedBox(width: 10),
                        const Icon(Icons.flag_rounded, size: 20, color: Color(0xFFFFE27A)),
                        const SizedBox(width: 3),
                        Text(fmtClock(target.seconds), key: const ValueKey('rw_goal'), style: numStyle(19, color: const Color(0xFFFFFFFF))),
                      ]),
                      alignment: Alignment.centerRight),
                ),
              ]),
            ),
          ),
        ),
      );

  // ---- the watch with GPS, voice and "paused" on it

  Widget _watch() {
    final c = switch (gps.state) { GpsState.ready => ink.good, GpsState.off => ink.soft, _ => ink.warn };
    return Stack(children: [
      Positioned.fill(child: WatchView(key: const ValueKey('rw_watch'), look: look, race: WatchRace.of(target), words: watchWords(s), now: now)),
      Positioned(
        left: 0,
        top: 0,
        child: Row(key: const ValueKey('rw_gps'), mainAxisSize: MainAxisSize.min, children: [
            Container(width: 9, height: 9, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 5),
            Text([s.t('rd_gps'), if (gps.m case final m?) '±$m'].join(' '), style: wTiny.copyWith(color: c)),
          ]),
      ),
      Positioned(right: 0, top: 0, child: VoiceBtn(key: const ValueKey('rw_voice'), s: s, on: voiceOn, paper: paper, onChanged: onVoice)),
      if (_paused)
        Positioned.fill(
          child: Center(
            child: Container(
              key: const ValueKey('rw_paused'),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              decoration: ShapeDecoration(color: const Color(0xF20A0E1C), shape: ChamferShape(cut: 10, side: BorderSide(color: G.goldB.pg, width: 2))),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.pause_rounded, size: 32, color: Color(0xFFFFE27A)),
                const SizedBox(width: 8),
                Text(s.t('paused'), style: wTitle.copyWith(color: const Color(0xFFFFFFFF))),
              ]),
            ),
          ),
        ),
    ]);
  }

  // ---- expected result with its steps

  Widget _marks(double tile) {
    final sc = reading.score, scored = rule.scored;
    // a practice run has a time to keep, nothing to pass
    final own = rule.implementKey == null;
    final (String big, String small) = sc == null
        ? ('–', scored ? '/${rule.maxMarks}' : '')
        : !sc.passed
            ? (s.t(own ? 'rn_faster' : 'h_fail'), '')
            : (scored ? ('${sc.marks}', '/${rule.maxMarks}') : (s.t(own ? 'rw_lap_in' : 'pass'), ''));
    final color = sc == null ? const Color(0xFFFFFFFF) : (sc.passed ? (scored ? const Color(0xFFFFE27A) : const Color(0xFF7EE2A0)) : const Color(0xFFFF9A9A));
    // easiest step first
    final steps = [
      if (scored)
        for (final b in rule.bands.reversed) (label: '${b.marks}', got: sc != null && sc.passed && sc.marks >= b.marks)
      else
        for (final t in choices.reversed) (label: fmtClock(t.seconds), got: sc != null && sc.value! <= t.lastSecond),
    ];
    final next = sc == null ? -1 : steps.indexWhere((x) => !x.got), room = tile - 18;
    return Container(
      key: const ValueKey('rw_marks'),
      decoration: const ShapeDecoration(
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF24306A), Color(0xFF131A38)]),
        shape: ChamferShape(cut: 12, side: BorderSide(color: Color(0xFF5B7BE8), width: 1.2)),
      ),
      child: CustomPaint(
        painter: const Emboss(ChamferShape(cut: 12), depth: 4, gloss: .1),
        child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: SizedBox(
            height: room,
            child: PFit(Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(
                  TextSpan(children: [
                    TextSpan(text: big, style: numStyle(sc != null && !sc.passed || !scored ? 40 : 54, color: color).copyWith(shadows: const [Shadow(color: Color(0xCC000000), offset: Offset(0, 3), blurRadius: 2)])),
                    TextSpan(text: small, style: numStyle(16, color: const Color(0xFFF3F5FF))),
                  ]),
                  key: const ValueKey('rw_proj_res')),
              Text(
                  sc == null ? s.t('est_tag') : '${fmtClock(sc.value!)} ${s.t('est_tag')}',
                  key: const ValueKey('rw_proj'),
                  style: wTiny.copyWith(fontSize: 15, fontWeight: FontWeight.w400, color: const Color(0xFFF3F5FF))),
            ])),
          ),
        ),
        const SizedBox(width: 6),
        for (final (i, x) in steps.indexed) ...[
          if (i > 0) const SizedBox(width: 1),
          SizedBox(
            width: scored ? 24 : 34,
            height: room * (steps.length == 1 ? 1 : .46 + .54 * i / (steps.length - 1)),
            child: CustomPaint(
              painter: Bar3D(on: x.got, next: i == next),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(2, 8, 7, 0),
                child: Align(
                    alignment: Alignment.topCenter,
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(x.label, style: numStyle(15, color: x.got ? const Color(0xFF2A1700) : const Color(0xFFFFFFFF))))),
              ),
            ),
          ),
        ],
      ]))),
    );
  }

  Widget _cueTile() {
    final k = cueColor(cue);
    return Semantics(
      key: ValueKey('rw_cue_${cue.name}'),
      label: s.t(switch (cue) { RunCue.faster => 'rn_faster', RunCue.onPace => 'rn_on_pace', RunCue.slower => 'rn_slower', RunCue.none => 'rn_measuring' }),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          gradient: OpLinear(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(k, const Color(0xFFFFFFFF), .3)!, k, Color.lerp(k, const Color(0xFF000000), .18)!]),
          shape: ChamferShape(cut: 12, side: paper ? const BorderSide(color: Color(0xFF0B0D12), width: 2) : BorderSide.none),
          shadows: paper ? null : [OpGlow(color: k.withValues(alpha: .6), blurRadius: 14)],
        ),
        child: CustomPaint(painter: const Emboss(ChamferShape(cut: 12), depth: 6, gloss: .3), foregroundPainter: CueSign(cue), child: const SizedBox.expand()),
      ),
    );
  }

  // ---- time and distance left

  Widget _left(BuildContext context) {
    final part = tracker.progress;
    return SizedBox(
      height: 32,
      child: Row(children: [
        Icon(Icons.hourglass_bottom_rounded, size: 24, color: ink.gold),
        const SizedBox(width: 4),
        SizedBox(
          width: 88,
          child: RepaintBoundary(
              child: ValueListenableBuilder(
            valueListenable: now,
            builder: (_, n, _) {
              final left = target.seconds - n.sec, over = left < 0;
              return Semantics(
                label: s.t(over ? 'rn_time_over' : 'rn_time_left'),
                child: PFit(Text('${over ? '+' : ''}${watchDigits(left.abs())}',
                    key: const ValueKey('rw_left'), style: numStyle(27, color: over ? ink.bad : ink.text).copyWith(fontFeatures: const [FontFeature.tabularFigures()]))),
              );
            },
          )),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Semantics(
            value: '${tracker.distance.round()} / ${tracker.targetMeters.round()} ${s.t('rn_m')}',
            child: LayoutBuilder(builder: (_, b) {
              final x = 14 + (b.maxWidth - 28) * part;
              return Stack(key: const ValueKey('rw_bar'), clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
                Container(height: 14, decoration: ShapeDecoration(color: ink.empty, shape: const SlantBorder(slant: 5))),
                Positioned(
                    left: x,
                    right: 0,
                    child: Container(height: 14, decoration: ShapeDecoration(gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: ink.full), shape: const SlantBorder(slant: 5)))),
                Positioned(
                  left: x - 14,
                  child: Container(
                      width: 28,
                      height: 28,
                      decoration: ShapeDecoration(color: paper ? const Color(0xFF0B0D12) : const Color(0xFFFFFFFF), shape: const ChamferShape(cut: 6)),
                      child: Icon(Icons.directions_run_rounded, size: 22, color: paper ? const Color(0xFFFFFFFF) : const Color(0xFF14192E))),
                ),
              ]);
            }),
          ),
        ),
        const SizedBox(width: 4),
        Icon(Icons.sports_score_rounded, size: 28, color: ink.text),
      ]),
    );
  }

  Widget _laps() {
    final all = lapCount(tracker.targetMeters), track = trackLaps(tracker);
    final done = math.min(track?.done ?? (tracker.distance / RunTarget.lapMeters).floor(), all);
    return Semantics(
      label: s.f('rn_lap_of', {'a': done, 'b': all}),
      excludeSemantics: true,
      child: Row(key: const ValueKey('rw_laps_row'), children: [
        Icon(track == null ? Icons.loop_rounded : (track.corrected ? Icons.task_alt_rounded : Icons.stadium_rounded), size: 24, color: ink.gold),
        const SizedBox(width: 6),
        if (all > 4) ...[SizedBox(width: 46, child: PFit(Text('$done/$all', style: numStyle(17, color: ink.text)))), const SizedBox(width: 4)],
        for (var i = 0; i < all; i++) ...[
          if (i > 0) SizedBox(width: all > 4 ? 2 : 4),
          Expanded(
            child: Container(
              height: 14,
              decoration: ShapeDecoration(
                gradient: i < done ? OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: ink.full) : null,
                color: i < done ? null : ink.empty,
                shape: SlantBorder(slant: all > 4 ? 4 : 6),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

/// "लक्ष्य 5:00 · 400 मीटर की लय 67 सेकंड"
String lapGoal(PStrings s, RunTarget t) =>
    '${s.f('rw_t_goal', {'t': fmtClock(t.seconds)})} · ${s.f('rw_target_band', {'a': t.coachLapSec, 'b': t.evenLapSec.round()})}';

/// At most two lines. A longer line of the coach loses its first sentences: those numbers are on the screen anyway, and
/// the advice stands at the end.
class _Say extends StatelessWidget {
  const _Say(this.text, {super.key, required this.color, required this.icon});
  final String text;
  final Color color;
  final IconData icon;

  static const _style = TextStyle(fontFamily: 'Mukta', fontSize: 16, fontWeight: FontWeight.w600, height: 1.3, leadingDistribution: TextLeadingDistribution.even);

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    // measured with everything the page adds to it
    final style = DefaultTextStyle.of(context).style.merge(_style).copyWith(color: color);
    return SizedBox(
      height: scale.scale(39) + 2,
      child: Row(children: [
        Icon(icon, size: 22, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: LayoutBuilder(builder: (_, b) {
            return Text(fitSentences(text, style, scale, b.maxWidth), key: const ValueKey('rw_say'), maxLines: 2, textScaler: scale, style: style);
          }),
        ),
      ]),
    );
  }
}

/// The last sentences of [text] that fit into two lines of [width].
String fitSentences(String text, TextStyle style, TextScaler scale, double width) {
  bool fits(String x) {
    final p = TextPainter(text: TextSpan(text: x, style: style), textDirection: TextDirection.ltr, textScaler: scale, maxLines: 2)..layout(maxWidth: width);
    final ok = !p.didExceedMaxLines;
    p.dispose();
    return ok;
  }

  final all = RegExp(r'[^।.!?]+[।.!?]*\s*').allMatches(text).map((m) => m[0]!).toList();
  for (var i = 0; i < all.length; i++) {
    final x = all.skip(i).join().trim();
    if (fits(x) || i == all.length - 1) return x;
  }
  return text;
}

/// Light on the edges of the screen in the colour of the cue.
class CueEdge extends CustomPainter {
  const CueEdge(this.cue, {required this.paper});
  final RunCue cue;
  final bool paper;
  @override
  void paint(Canvas c, Size z) {
    if (cue == RunCue.none) return;
    final k = cueColor(cue), wide = paper ? 7.0 : 3.0;
    void side(Rect r, Alignment a, Alignment b) => c.drawRect(
        r,
        Paint()
          ..shader = OpLinear(begin: a, end: b, colors: [k.withValues(alpha: paper ? .75 : .62), k.withValues(alpha: paper ? .22 : .16), k.withValues(alpha: 0)], stops: const [0, .4, 1]).createShader(r));
    side(Rect.fromLTWH(0, 0, 36, z.height), Alignment.centerLeft, Alignment.centerRight);
    side(Rect.fromLTWH(z.width - 36, 0, 36, z.height), Alignment.centerRight, Alignment.centerLeft);
    side(Rect.fromLTWH(0, 0, z.width, 36), Alignment.topCenter, Alignment.bottomCenter);
    side(Rect.fromLTWH(0, z.height - 36, z.width, 36), Alignment.bottomCenter, Alignment.topCenter);
    c.drawRect(
        (Offset.zero & z).deflate(wide / 2),
        Paint()
          ..color = k
          ..style = PaintingStyle.stroke
          ..strokeWidth = wide);
  }

  @override
  bool shouldRepaint(CueEdge o) => o.cue != cue || o.paper != paper;
}

/// Arrows up = faster, arrows down = slower, tick = keep it, runner = still measuring.
class CueSign extends CustomPainter {
  const CueSign(this.cue);
  final RunCue cue;
  @override
  void paint(Canvas c, Size z) {
    const dark = Color(0xFF1A1206);
    c.translate(z.width / 2, z.height / 2);
    c.scale(math.min(z.width / 88, z.height / 128) * 1.06);
    switch (cue) {
      case RunCue.none:
        final p = TextPainter(
            text: TextSpan(text: String.fromCharCode(Icons.directions_run_rounded.codePoint), style: TextStyle(fontFamily: Icons.directions_run_rounded.fontFamily, fontSize: 60, color: const Color(0xFFFFFFFF))),
            textDirection: TextDirection.ltr)
          ..layout();
        p.paint(c, Offset(-p.width / 2, -p.height / 2));
        p.dispose();
      case RunCue.onPace:
        c.drawPath(
            Path()..addPolygon(const [Offset(-24, 2), Offset(-7, 19), Offset(25, -17)], false),
            Paint()
              ..color = dark
              ..style = PaintingStyle.stroke
              ..strokeWidth = 12
              ..strokeJoin = StrokeJoin.miter);
      case RunCue.faster || RunCue.slower:
        if (cue == RunCue.slower) c.scale(1, -1);
        c.translate(0, -3);
        // two arrows and the trail they leave
        for (final (y, a) in const [(-46.0, 1.0), (-20.0, 1.0), (6.0, .38)]) {
          c.drawPath(Path()..addPolygon([Offset(0, y), Offset(29, y + 24), Offset(29, y + 40), Offset(0, y + 16), Offset(-29, y + 40), Offset(-29, y + 24)], true), Paint()..color = dark.withValues(alpha: a));
        }
    }
  }

  @override
  bool shouldRepaint(CueSign o) => o.cue != cue;
}
