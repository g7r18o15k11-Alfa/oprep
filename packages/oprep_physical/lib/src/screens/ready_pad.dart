import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../format.dart';
import '../models.dart';
import '../pet_rules.dart';
import '../run_settings.dart';
import '../run_target.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/emboss.dart';
import '../widgets/watch_faces.dart';
import '../widgets/watch_ui.dart';
import 'home_widgets.dart' show PFit;

WatchWords watchWords(PStrings s) => WatchWords(meter: s.t('rn_m'), kmh: s.t('rn_kmh'), lap: (a, b) => s.f('rn_lap_of', {'a': a, 'b': b}), go: s.t('cd_go'));

/// "1 मील", without the bracket.
String runName(PStrings s, EventRule r) => s.t(r.implementKey!).split(' (').first;

/// What GPS is doing; [m] = accuracy.
enum GpsState { off, searching, weak, ready }

typedef GpsNow = ({GpsState state, int? m});

const goodFix = 25.0;
GpsNow gpsNow({required bool allowed, RunFixInfo? fix}) => !allowed
    ? (state: GpsState.off, m: null)
    : fix == null
        ? (state: GpsState.searching, m: null)
        : (state: fix.accuracy <= goodFix ? GpsState.ready : GpsState.weak, m: fix.accuracy.round());

typedef RunFixInfo = ({double accuracy});

/// Everything between the exam and the run: the target, the watch, the start button and the watch styles. The same on
/// the first page and on the running watch.
class ReadyPad extends StatelessWidget {
  const ReadyPad({
    super.key,
    required this.s,
    required this.exam,
    required this.gender,
    required this.rule,
    required this.target,
    required this.onTarget,
    required this.look,
    required this.onLook,
    required this.gps,
    required this.onStart,
    this.startLabel,
    this.tools,
    this.pop,
    this.now,
    this.counting = false,
  });
  final PStrings s;
  final PetExam exam;
  final PetGender gender;
  final EventRule rule;
  final RunTarget target;
  final ValueChanged<RunTarget> onTarget;
  final WatchLook look;
  final ValueChanged<WatchLook> onLook;
  final GpsNow gps;

  /// null = off
  final VoidCallback? onStart;
  final String? startLabel;

  /// Buttons at the end of the fact line, when the page has no head of its own.
  final Widget? tools;

  /// A small notice in place of the start button.
  final Widget? pop;
  final ValueNotifier<WatchNow>? now;

  /// The countdown runs: only the watch matters.
  final bool counting;

  static const _tones = [G.cyan, PC.green, WC.teal, PC.yellow, G.violet];

  Widget _fact() => ConstrainedBox(
        constraints: BoxConstraints(minHeight: tools == null ? 24 : 40),
        child: Row(children: [
          Icon(Icons.directions_run_rounded, size: 20, color: G.gold2.pg),
          const SizedBox(width: 4),
          Expanded(
            child: PFit(Text('${runName(s, rule)} · ${s.f('rw_goal_pass', {'t': bandText(s, rule, rule.passBand)})}', key: const ValueKey('rd_fact'), style: wSmall.copyWith(color: PC.text.pg))),
          ),
          const SizedBox(width: 8),
          tools ??
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.flag_rounded, size: 20, color: G.gold2.pg),
                const SizedBox(width: 4),
                Text(s.t('rd_target'), style: wSmall.copyWith(fontWeight: FontWeight.w600, color: WC.title.pg)),
              ]),
        ]),
      );

  Widget _tile(RunTarget t, Duo tone) {
    final on = t.seconds == target.seconds, time = '${t.inclusive ? '' : '<'}${fmtClock(t.seconds)}';
    final sub = t.marks == null ? (t.seconds == rule.passBand.limit ? s.t('pass') : null) : s.f('marks_n', {'n': t.marks!});
    final limit = t.marks == null ? null : rule.bands.firstWhere((b) => b.limit == t.seconds);
    return Tap(
      key: ValueKey('rw_target_${t.seconds}'),
      onTap: () => onTarget(t),
      selected: on,
      label: '${s.t('rd_target')} ${limit == null ? fmtClock(t.seconds) : bandText(s, rule, limit)}${sub == null ? '' : ', $sub'}',
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          height: 56,
          decoration: ShapeDecoration(
            shape: SlantBorder(slant: 9, side: on ? BorderSide.none : BorderSide(color: tone.pg.withValues(alpha: .9), width: 1.3)),
            gradient: OpLinear(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: on
                  ? G.goldGrad
                  : Plain.on
                      ? const [Plain.white, Plain.white]
                      : [for (final a in const [.34, .12]) Color.alphaBlend(tone.pg.withValues(alpha: a), const Color(0xFF10162E))],
            ),
            shadows: const [OpGlow(color: Color(0x8C000000), offset: Offset(0, 3), blurRadius: 3)],
          ),
          child: CustomPaint(
            painter: const Emboss(SlantBorder(slant: 9), depth: 4),
            child: PFit(
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text(time, style: numStyle(23, color: on ? G.onGold : PC.text.pg).copyWith(height: 1.2, shadows: on ? null : const [OpTextGlow(color: Color(0xB3000000), offset: Offset(0, 2), blurRadius: 1)])),
              if (sub != null) Text(sub, style: wTiny.copyWith(color: on ? G.onGold : tone.pg)),
            ]),
            alignment: Alignment.center,
          )),
        ),
        const SizedBox(height: 3),
        Padding(padding: EdgeInsets.only(right: Plain.on ? 0 : 9), child: ColoredBox(color: on ? G.gold1.pg : tone.pg, child: const SizedBox(height: 2.5))),
      ]),
    );
  }

  Widget _gps() {
    final (color, text) = switch (gps.state) {
      GpsState.ready => (PC.greenText.pg, s.f('gps_ready', {'m': gps.m!})),
      GpsState.weak => (PC.yellowText.pg, s.f('gps_weak', {'m': gps.m!})),
      GpsState.searching => (PC.yellowText.pg, s.t('gps_searching').split('…').first),
      GpsState.off => (PC.muted.pg, s.t('rd_gps')),
    };
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Row(key: const ValueKey('rw_gps_line'), mainAxisSize: MainAxisSize.min, children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: gps.state == GpsState.off ? null : color, border: Border.all(color: color, width: 1.5), shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text([s.t('rd_gps'), if (gps.m case final m?) '±$m'].join(' '), style: wTiny.copyWith(color: color)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = RunTarget.choices(exam, gender, rule), race = WatchRace.of(target), words = watchWords(s);
    Widget quiet(Widget x) => counting ? Visibility.maintain(visible: false, child: x) : x;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      quiet(_fact()),
      const SizedBox(height: 4),
      quiet(Row(children: [
        for (final (i, t) in all.indexed) ...[
          if (i > 0) SizedBox(width: Plain.on ? 6 : 4),
          Expanded(child: _tile(t, _tones[i % _tones.length])),
        ],
      ])),
      const SizedBox(height: 8),
      Expanded(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 128),
          child: Stack(children: [
            Positioned.fill(child: WatchView(key: const ValueKey('rd_watch'), look: look, race: race, words: words, now: now, read: false)),
            Positioned(right: 0, bottom: 0, child: _gps()),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      pop ??
          quiet(ActionBtn(
            key: const ValueKey('rd_start'),
            label: startLabel ?? s.t('start_run'),
            icon: Icons.play_arrow_rounded,
            big: true,
            onTap: onStart,
          )),
      const SizedBox(height: 10),
      quiet(LookRow(s: s, race: race, look: look, onLook: onLook)),
    ]);
  }
}

/// The four watches, small; the chosen one framed in gold.
class LookRow extends StatelessWidget {
  const LookRow({super.key, required this.s, required this.race, required this.look, required this.onLook});
  final PStrings s;
  final WatchRace race;
  final WatchLook look;
  final ValueChanged<WatchLook> onLook;

  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, x) in WatchLook.values.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Tap(
              key: ValueKey('rd_look_${x.name}'),
              label: '${s.t('rd_look')}: ${s.t('rd_look_${x.name}')}',
              selected: x == look,
              onTap: () => onLook(x),
              child: Container(
                height: 56,
                padding: const EdgeInsets.all(4),
                decoration: ShapeDecoration(
                  color: x == look ? WC.picked : WC.box,
                  shape: ChamferShape(cut: 8, side: BorderSide(color: x == look ? (Duo.golden ? const Color(0xFFFFB300) : G.gold2) : WC.boxLine, width: x == look ? 2.5 : 1)),
                ),
                child: WatchView(look: x, race: race, words: watchWords(s), read: false),
              ),
            ),
          ),
        ],
      ]);
}
