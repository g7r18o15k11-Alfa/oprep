import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show ChamferShape, Duo, G;

import '../format.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../run_tracker.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/route_map.dart';
import 'band_boxes.dart';
import 'home_widgets.dart' show PFit, PSlab;

/// The window while running: the route on top, the numbers below. Nothing scrolls: a runner cannot scroll.
/// On a short screen the stats row goes first, then the next-band hint; the clock, the projection and the buttons stay.
class RunLiveView extends StatefulWidget {
  const RunLiveView({
    super.key,
    required this.s,
    required this.rule,
    required this.tracker,
    required this.score,
    required this.accuracy,
    required this.onPauseResume,
    required this.onStop,
  });
  final PStrings s;
  final EventRule rule;
  final RunTracker tracker;

  /// Score of the projected finish time; null while the pace is still being measured.
  final EventScore? score;

  /// GPS accuracy (± metres) of the last fix.
  final double? accuracy;
  final VoidCallback onPauseResume;
  final VoidCallback onStop;

  /// "धूप" (sunlight mode): kept until the app closes, not saved.
  @visibleForTesting
  static bool sun = false;

  @override
  State<RunLiveView> createState() => _RunLiveViewState();
}

/// Colours of the numbers half. Sunlight mode is ink on paper in both themes: a white screen stays readable outdoors
/// where a dark one only mirrors the sky.
class _Look {
  _Look(this.sun);
  final bool sun;
  late final Color bg = !sun ? PC.bg : (Duo.light ? G.s1 : G.hi);
  late final Color text = !sun ? PC.text : (Duo.light ? G.hi : G.bg);
  late final Color soft = sun ? text : PC.muted;
  late final Color good = sun ? text : PC.lime;
  late final Color bad = sun ? G.danger2 : PC.redText;
}

/// What fits below the map, and how big.
class _Plan {
  const _Plan({required this.size, this.hint = true, this.stats = true, this.strip = true, required this.used});
  final double size;
  final bool hint, stats, strip;

  /// Height of everything except the clock.
  final double used;
}

class _RunLiveViewState extends State<RunLiveView> {
  static const _gap = 7.0, _bar = 8.0;

  PStrings get s => widget.s;

  double _projH(TextScaler ts, double size, bool hint) => (ts.scale(35) + ts.scale(33) + (hint ? ts.scale(25) : 0)) * size + 12;
  double _statsH(TextScaler ts, double size) => (ts.scale(18) + ts.scale(27)) * size;
  double _stripH(TextScaler ts) => ts.scale(20) + ts.scale(16) + ts.scale(21) + 14;

  _Plan _plan(double height, TextScaler ts, bool sun) {
    final sizes = [if (sun) 1.18, 1.0, .9, if (ts.scale(1) > 1.2) .8];
    final clock = sun ? 78.0 : 60.0;
    _Plan make(double size, bool hint, bool stats, bool strip) => _Plan(
          size: size,
          hint: hint,
          stats: stats,
          strip: strip,
          used: _projH(ts, size, hint) + _gap + (strip ? _stripH(ts) + _gap : 0) + _bar + _gap + (stats ? _statsH(ts, size) + _gap : 0),
        );
    for (final (hint, stats, strip) in const [(true, true, true), (true, false, true), (false, false, true), (false, false, false)]) {
      for (final size in sizes) {
        final p = make(size, hint, stats, strip);
        if (p.used + clock <= height) return p;
      }
    }
    return make(sizes.last, false, false, false);
  }

  @override
  Widget build(BuildContext context) {
    final sun = RunLiveView.sun;
    final look = _Look(sun);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: LayoutBuilder(builder: (context, c) {
        final ts = MediaQuery.textScalerOf(context);
        // a very short window (split screen) gives its height to the numbers
        final need = 64 + _projH(ts, 1, false) + _bar + 2 * _gap + 72;
        var map = math.min(c.maxHeight * (sun ? .39 : (c.maxHeight < 620 ? .4 : .45)), c.maxHeight - need);
        if (map < 130) map = 0;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (map > 0) SizedBox(height: map, child: _map()),
          Expanded(
            child: Container(
              decoration: BoxDecoration(color: look.bg, border: const Border(top: BorderSide(color: G.gold2, width: 1.5))),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: LayoutBuilder(builder: (context, c) => _numbers(_plan(c.maxHeight, ts, sun), look, ts))),
                _buttons(),
              ]),
            ),
          ),
        ]);
      }),
    );
  }

  Widget _map() {
    final t = widget.tracker;
    final acc = widget.accuracy;
    final good = acc != null && acc <= 25;
    return RouteMap(
      route: t.route,
      meters: t.routeMeters,
      s: s,
      live: t.state == RunState.running,
      framed: false,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
        child: Row(children: [
          Expanded(
            child: Row(children: [
              Flexible(
                flex: 3,
                child: PFit(PTag('GPS ${acc == null ? '–' : '±${acc.round()}'} ${s.t('m')}',
                    key: const ValueKey('rw_gps'), fg: good ? PC.greenText : PC.yellowText, bg: good ? PC.greenBg : PC.yellowBg)),
              ),
              const SizedBox(width: 6),
              Flexible(
                flex: 5,
                child: PFit(PTag('${fmtDistance(s, t.distance)} / ${fmtDistance(s, t.targetMeters)}',
                    key: const ValueKey('rw_dist_total'), fg: PC.text, bg: PC.card)),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          PSlab(
            key: const ValueKey('rw_sun'),
            label: s.t('rw_sun'),
            icon: Icons.wb_sunny_rounded,
            height: 32,
            selected: RunLiveView.sun,
            onTap: () => setState(() => RunLiveView.sun = !RunLiveView.sun),
          ),
        ]),
      ),
    );
  }

  Widget _numbers(_Plan p, _Look look, TextScaler ts) {
    final t = widget.tracker;
    final sc = widget.score;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: _clock(look)),
      SizedBox(height: _projH(ts, p.size, p.hint), child: _projection(p, look, ts)),
      const SizedBox(height: _gap),
      if (p.strip) ...[
        RunBandBoxes(s: s, rule: widget.rule, strip: true, lit: sc == null ? null : runBandIndex(sc)),
        const SizedBox(height: _gap),
      ],
      if (p.stats) ...[
        SizedBox(
          height: _statsH(ts, p.size),
          child: Row(children: [
            _stat('rw_stat_dist', s.t('distance'), fmtDistance(s, t.distance), p, look, ts),
            const SizedBox(width: 10),
            _stat('rw_stat_left', s.t('remaining'), fmtDistance(s, t.remainingMeters), p, look, ts),
            const SizedBox(width: 10),
            _stat('rw_stat_pace', s.t('pace_now'), fmtPace(s, t.currentPaceSecPerKm), p, look, ts),
          ]),
        ),
        const SizedBox(height: _gap),
      ],
      ClipRRect(
        borderRadius: BorderRadius.circular(99), // oval-ok: प्रगति-पट्टी
        child: LinearProgressIndicator(
            value: t.progress, minHeight: _bar, backgroundColor: look.sun ? look.text.withValues(alpha: .2) : PC.line, color: look.good),
      ),
      const SizedBox(height: _gap),
    ]);
  }

  Widget _clock(_Look look) {
    final t = widget.tracker;
    final paused = t.state == RunState.paused;
    return Row(children: [
      Expanded(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 150),
            child: SizedBox.expand(
              child: FittedBox(
                child: Text(
                  fmtClock(t.elapsedMs / 1000),
                  key: const ValueKey('rw_clock'),
                  maxLines: 1,
                  // digits of one width: the clock does not shake every second
                  style: numStyle(100, color: paused ? look.soft : look.text)
                      .copyWith(height: 1, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ),
            ),
          ),
        ),
      ),
      if (paused) PTag(s.t('paused'), key: const ValueKey('rw_paused'), fg: PC.yellowText, bg: PC.yellowBg),
    ]);
  }

  /// "9 सेकंड तेज़ = 40 अंक"; pass/fail runs: "12 सेकंड बचे" / "8 सेकंड देर". Null in the top band.
  String? _gapText(EventScore sc) {
    final tip = sc.tip;
    if (tip == null) return null;
    if (widget.rule.scored) return s.f('rw_gap_next', {'d': tip.delta, 'm': sc.marks + tip.gainMarks});
    return s.f(sc.passed ? 'rw_gap_left' : 'rw_gap_late', {'d': tip.delta});
  }

  /// The main line: projected finish time and its marks, then the gap to the next band.
  Widget _projection(_Plan p, _Look look, TextScaler ts) {
    final sc = widget.score;
    final bad = sc != null && !sc.passed;
    final base = pBody.copyWith(fontSize: 17 * p.size, color: look.text, fontWeight: look.sun ? FontWeight.w800 : null);
    final color = bad ? look.bad : look.good;
    Widget line(double height, Widget child) =>
        SizedBox(height: ts.scale(height) * p.size, child: PFit(child, alignment: Alignment.center));
    final Widget child;
    if (sc == null) {
      child = Center(child: Text(s.t('rw_proj_wait'), key: const ValueKey('rw_proj_wait'), style: base, textAlign: TextAlign.center));
    } else {
      final res = bad ? s.t('h_fail') : (widget.rule.scored ? s.f('marks_n', {'n': sc.marks}) : s.t('pass'));
      final gap = p.hint ? _gapText(sc) : null;
      child = Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        line(
            35,
            Text.rich(templateSpan(s.t('rw_proj'), {'t': TextSpan(text: fmtClock(sc.value!), style: numStyle(31 * p.size, color: color))}),
                key: const ValueKey('rw_proj'), style: base)),
        line(
            33,
            Text.rich(templateSpan(s.t('rw_proj_res'), {'r': TextSpan(text: res, style: numStyle(28 * p.size, color: color))}),
                key: const ValueKey('rw_proj_res'), style: base)),
        if (gap != null) line(25, Text(gap, key: const ValueKey('rw_gap'), style: pH2.copyWith(fontSize: 18 * p.size, color: look.text))),
      ]);
    }
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: look.sun ? look.bg : (bad ? PC.redBg : PC.card),
        shape: ChamferShape(
            cut: 10,
            side: BorderSide(
                color: look.sun ? (bad ? look.bad : look.text) : (bad ? PC.red : (sc == null ? PC.line : G.gold2)), width: look.sun ? 2 : 1.2)),
      ),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), child: child),
    );
  }

  Widget _stat(String key, String label, String value, _Plan p, _Look look, TextScaler ts) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
              height: ts.scale(18) * p.size,
              child: PFit(Text(label, style: pSmall.copyWith(fontSize: 13 * p.size, color: look.soft, fontWeight: look.sun ? FontWeight.w800 : null)))),
          SizedBox(
            height: ts.scale(27) * p.size,
            child: PFit(Text.rich(
              TextSpan(children: [
                // big digits, small unit
                TextSpan(text: value.split(' ').first, style: numStyle(24 * p.size, color: look.text)),
                if (value.contains(' ')) TextSpan(text: value.substring(value.indexOf(' '))),
              ]),
              key: ValueKey(key),
              maxLines: 1,
              style: pBody.copyWith(fontSize: 14 * p.size, height: 1.1, color: look.text),
            )),
          ),
        ]),
      );

  Widget _buttons() {
    final paused = widget.tracker.state == RunState.paused;
    return Row(children: [
      Expanded(
        child: PButton(
          label: paused ? s.t('resume') : s.t('pause'),
          icon: paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
          outline: !paused,
          onPressed: widget.onPauseResume,
        ),
      ),
      const SizedBox(width: 12),
      Expanded(child: PButton(label: s.t('stop'), icon: Icons.stop_rounded, outline: true, danger: true, onPressed: widget.onStop)),
    ]);
  }
}
