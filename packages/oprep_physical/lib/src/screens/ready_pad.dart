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
import '../widgets/game.dart';
import '../widgets/watch_faces.dart';
import '../widgets/watch_ui.dart';
import 'practice_screen.dart' show metersName;
import 'home_widgets.dart' show PFit;
import 'test_board.dart' show ProGate;

WatchWords watchWords(PStrings s) => WatchWords(meter: s.t('rn_m'), kmh: s.t('rn_kmh'), lap: (a, b) => s.f('rn_lap_of', {'a': a, 'b': b}), go: s.t('cd_go'));

/// "1 मील", without the bracket.
String runName(PStrings s, EventRule r) => r.implementKey == null ? metersName(s, r.distanceMeters!.round()) : s.t(r.implementKey!).split(' (').first;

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
    this.last,
    this.onLast,
    this.pro,
    this.now,
    this.counting = false,
    this.track = false,
    this.onTrack,
    this.onPain,
    this.onFriend,
    this.friend = false,
    this.practice,
  });

  /// The name of a run that is not a test: one distance and one time, nothing to choose.
  final String? practice;

  /// A trial run for a friend; [friend] = one is set up, and the button goes back to the owner.
  final VoidCallback? onFriend;
  final bool friend;

  /// "It hurts", beside the start: a start without it means no pain.
  final VoidCallback? onPain;

  /// Measured track (the runner presses finish) or open road (GPS finishes); no [onTrack] = no choice shown.
  final bool track;
  final ValueChanged<bool>? onTrack;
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

  /// The runner's last run for this exam, beside the start button.
  final RunSession? last;
  final VoidCallback? onLast;

  /// Free runs left, or "watch only"; null = nothing to say.
  final ProGate? pro;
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
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3), child: PFit(
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text(time, style: numStyle(23, color: on ? G.onGold : PC.text.pg).copyWith(height: 1.2, shadows: on ? null : const [OpTextGlow(color: Color(0xB3000000), offset: Offset(0, 2), blurRadius: 1)])),
              if (sub != null) Text(sub, style: wTiny.copyWith(color: on ? G.onGold : tone.pg)),
            ]),
            alignment: Alignment.center,
          ))),
        ),
        const SizedBox(height: 3),
        Padding(padding: EdgeInsets.only(right: Plain.on ? 0 : 9), child: ColoredBox(color: on ? G.gold1.pg : tone.pg, child: const SizedBox(height: 2.5))),
      ]),
    );
  }

  Widget _free(ProGate p) => Tap(
        key: const ValueKey('rd_free'),
        onTap: p.onPro,
        child: SizedBox(
          height: 44,
          child: Center(
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: ShapeDecoration(color: const Duo(0xE60A1024, 0xE6FFF9E6, 0xFFFFFFFF).pg, shape: SlantBorder(slant: 7, side: BorderSide(color: WC.boxLine.pg, width: 1))),
              child: PFit(
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(p.locked ? Icons.lock_rounded : Icons.workspace_premium_rounded, size: 20, color: G.gold1),
                const SizedBox(width: 5),
                Text(p.locked ? s.t('free_mode') : s.f('free_left', {'n': '${p.freeLeft}'}), style: wSmall.copyWith(fontWeight: FontWeight.w600, color: PC.text.pg)),
                const SizedBox(width: 8),
                Text(s.t('lock_open'), style: wSmall.copyWith(fontWeight: FontWeight.w700, color: WC.title.pg)),
                LineRow.next,
              ]),
              alignment: Alignment.center,
            )),
          ),
        ),
      );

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
    final all = practice != null ? const <RunTarget>[] : RunTarget.choices(exam, gender, rule), race = WatchRace.of(target), words = watchWords(s);
    Widget quiet(Widget x) => counting ? Visibility.maintain(visible: false, child: x) : x;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (tools != null) quiet(_fact()),
      quiet(GoldHead(practice ?? s.f(rule.scored ? 'rd_bands_marks' : 'rd_bands_pass', {'e': s.t('exam_short_${exam.id}')}), key: const ValueKey('rd_bands_head'))),
      const SizedBox(height: 2),
      quiet(Row(children: [
        for (final (i, t) in all.indexed) ...[
          if (i > 0) SizedBox(width: Plain.on ? 6 : 4),
          Expanded(child: _tile(t, _tones[i % _tones.length])),
        ],
        if (practice != null) Expanded(child: PFit(Text('${runName(s, rule)} · ${fmtClock(target.seconds)}', key: const ValueKey('rd_practice'), style: numStyle(30, color: PC.text.pg)), alignment: Alignment.center)),
      ])),
      if (onTrack case final f?) ...[
        const SizedBox(height: 4),
        quiet(Row(children: [
          Expanded(child: PlaceBtn(key: const ValueKey('rd_road'), icon: Icons.satellite_alt_rounded, label: s.t('rd_road'), on: !track, onTap: () => f(false))),
          const SizedBox(width: 6),
          Expanded(child: PlaceBtn(key: const ValueKey('rd_track'), icon: Icons.stadium_rounded, label: s.t('rd_track'), on: track, onTap: () => f(true))),
        ])),
      ],
      if (pro case final p? when p.locked || p.freeLeft != null) quiet(_free(p)),
      const SizedBox(height: 8),
      Expanded(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 128),
          child: Stack(children: [
            Positioned.fill(bottom: onPain != null && !counting && MediaQuery.sizeOf(context).height < 720 ? 32 : 0, child: WatchView(key: const ValueKey('rd_watch'), look: look, race: race, words: words, now: now, read: false)),
            Positioned(right: 0, bottom: onFriend != null && !counting ? 42 : 0, child: _gps()),
            if (onFriend != null && !counting)
              Positioned(
                right: 0,
                bottom: -6,
                child: PlaceBtn(key: const ValueKey('rd_friend'), icon: friend ? Icons.person_rounded : Icons.group_rounded, label: s.t(friend ? 'fr_me' : 'fr_run'), on: friend, onTap: onFriend!),
              ),
            if (onPain != null && !counting)
              Positioned(
                left: 0,
                bottom: -6,
                child: PlaceBtn(key: const ValueKey('rd_pain'), icon: Icons.healing_rounded, label: s.t('pk_have'), on: false, onTap: onPain!),
              ),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      pop ??
          quiet(Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (last case final x?) ...[
              Expanded(child: LastRunCard(key: const ValueKey('rd_last'), s: s, run: x, onTap: onLast)),
              const SizedBox(width: 6),
            ],
            SizedBox(width: 178, child: StartBtn(key: const ValueKey('rd_start'), label: startLabel ?? s.t('start_run'), onTap: onStart)),
          ])),
      const SizedBox(height: 4),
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
