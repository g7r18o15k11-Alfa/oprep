import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show G, ChamferShape;

import '../models.dart';
import '../pet_rules.dart';
import '../run_coach.dart';
import '../test_coach.dart';
import '../run_settings.dart';
import '../run_target.dart';
import '../services.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/game.dart' show PlaceBtn;
import '../widgets/watch_faces.dart';
import '../widgets/watch_ui.dart';
import 'home_widgets.dart' show EarphoneLine, showPSheet;
import 'ready_pad.dart' show LookRow;
import 'run_live_view.dart' show lapGoal;

const coachNameMax = 20;

/// The stored name as the coach's field shows it.
String coachNameField(String? raw) => (raw ?? '').trim().characters.take(coachNameMax).toString();

/// Voice, encouragement, track, sunlight, the coach's name for the student and the watch style. Every change is handed
/// back at once; the name when the sheet is closed. Returns the name as typed.
Future<void> showRunSettings(
  BuildContext context, {
  required PStrings s,
  required PetExam exam,
  required PetGender gender,
  required EventRule rule,
  required RunTarget target,
  required RunSettings settings,
  required ValueChanged<RunSettings> onChanged,
  required String name,
  required ValueChanged<String> onName,
  required RunVoice voice,
  bool board = false,
}) async {
  var typed = name;
  await showPSheet<void>(
    context,
    (_) => _Settings(s: s, rule: rule, target: target, first: settings, onChanged: onChanged, name: name, onName: (n) => typed = n, voice: voice, board: board),
  );
  typed = typed.trim();
  if (typed != name) onName(typed);
}

class _Settings extends StatefulWidget {
  const _Settings({required this.s, required this.rule, required this.target, required this.first, required this.onChanged, required this.name, required this.onName, required this.voice, this.board = false});
  final bool board;
  final PStrings s;
  final EventRule rule;
  final RunTarget target;
  final RunSettings first;
  final ValueChanged<RunSettings> onChanged;
  final String name;
  final ValueChanged<String> onName;
  final RunVoice voice;
  @override
  State<_Settings> createState() => _SettingsState();
}

class _SettingsState extends State<_Settings> {
  PStrings get s => widget.s;
  late RunSettings _set = widget.first;
  late final _name = TextEditingController(text: widget.name);

  /// The open strip: 'name', 'look', 'feedback' or none.
  String? _open;

  /// What "आवाज़ परखें" last spoke.
  String? _said;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _put(RunSettings x) {
    setState(() => _set = x);
    widget.onChanged(x);
    if (!x.voice) {
      _said = null;
      widget.voice.stop().ignore();
    }
  }

  Future<void> _test() async {
    var lang = s.lang;
    try {
      // a phone without a working speech engine may never answer
      lang = await widget.voice.init(s.lang).timeout(const Duration(seconds: 3), onTimeout: () => s.lang);
    } catch (_) {}
    if (!mounted || !_set.voice) return;
    final text = widget.board ? TestCoach.line('behind', mode: _set.talk, lang: lang, v: const {'d': 2})! : RunCoach.sample(widget.rule, lang);
    setState(() => _said = text);
    try {
      await widget.voice.speak(text);
    } catch (_) {}
  }

  void _toggle(String id) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _open = _open == id ? null : id);
  }

  Widget _switch(String key, String label, IconData icon, Color color, bool on, ValueChanged<bool>? f) => LineRow(
        icon: icon,
        color: color,
        label: s.t(label),
        height: 44,
        end: PSwitch(key: ValueKey(key), label: s.t(label), value: on, onChanged: f),
      );

  /// How often the coach speaks, with what it then sounds like.
  Widget _every(bool on) => Container(
        key: const ValueKey('fe_box'),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
        decoration: ShapeDecoration(color: WC.row, shape: ChamferShape(cut: 9, side: const BorderSide(color: WC.boxLine, width: 1.2))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.t('fe_title'), style: wRow.copyWith(fontSize: 15)),
          const SizedBox(height: 6),
          Row(children: [
            for (final (i, m) in RunSettings.everyChoices.indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(child: PlaceBtn(key: ValueKey('fe_$m'), icon: null, label: s.t('fe_$m'), on: _set.every == m, height: 44, onTap: () => _put(_set.copyWith(every: m)))),
            ],
          ]),
          const SizedBox(height: 8),
          for (final (id, v) in switch (_set.every) {
            100 => const [('on_time', <String, int>{}), ('ahead', {'d': 5}), ('behind', {'d': 2})],
            200 => const [('slow_fix', {'t': 36, 'p': 34, 'late': 5})],
            _ => const [('lap_slow', {'lap': 70, 'next': 67})],
          })
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.volume_up_rounded, size: 18, color: G.gold2),
                const SizedBox(width: 8),
                Expanded(child: Text(TestCoach.line(id, mode: _set.talk, lang: s.lang, v: v)!, style: wSmall.copyWith(height: 1.3))),
              ]),
            ),
        ]),
      );

  Widget _point(IconData i, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(i, size: 18, color: G.gold2),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: wSmall)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final v = _set.voice, name = _name.text.trim();
    const pad = EdgeInsets.fromLTRB(10, 8, 10, 4);
    return Column(key: const ValueKey('rd_settings_sheet'), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Icon(Icons.settings_rounded, size: 24, color: WC.title),
        const SizedBox(width: 10),
        Expanded(child: Text(s.t('rd_settings'), style: wTitle.copyWith(color: WC.title))),
        Tap(label: s.t('rd_close'), onTap: () => Navigator.of(context).pop(), child: const SizedBox(width: 40, height: 40, child: Icon(Icons.close_rounded, size: 24, color: PC.text))),
      ]),
      const SizedBox(height: 8),
      for (final x in [
        _switch('rw_voice_switch', 'rd_voice', Icons.volume_up_rounded, WC.violet, v, (on) => _put(_set.copyWith(voice: on))),
        if (widget.board) _every(v),
        _switch('rw_cheer_switch', 'rd_cheer', Icons.campaign_rounded, WC.tealBadge, v && _set.cheer, v ? (on) => _put(_set.copyWith(cheer: on)) : null),
        if (widget.board) _switch('rw_alone_switch', 'rd_alone', Icons.person_rounded, WC.green, _set.alone, (on) => _put(_set.copyWith(alone: on))),
        _switch('rw_buzz_switch', 'rd_buzz', Icons.vibration_rounded, WC.blue, _set.buzz, (on) => _put(_set.copyWith(buzz: on))),
        _switch('rw_track_switch', 'rd_track', Icons.stadium_rounded, WC.red, _set.track, (on) => _put(_set.copyWith(track: on))),
        _switch('rw_sun_switch', 'rd_sun', Icons.wb_sunny_rounded, WC.orange, _set.sun, (on) => _put(_set.copyWith(sun: on))),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LineRow(
            key: const ValueKey('rd_name_row'),
            icon: Icons.record_voice_over_rounded,
            color: WC.blue,
            label: s.t('rd_call'),
            height: 44,
            onTap: () => _toggle('name'),
            end: Row(mainAxisSize: MainAxisSize.min, children: [
              if (name.isNotEmpty && _open != 'name')
                ConstrainedBox(constraints: const BoxConstraints(maxWidth: 84), child: FittedBox(fit: BoxFit.scaleDown, child: Text(name, style: wRow.copyWith(color: WC.title)))),
              LineRow.fold(_open == 'name'),
            ]),
          ),
          if (_open == 'name')
            Padding(
              padding: pad,
              child: TextField(
                key: const ValueKey('rw_coach_name'),
                controller: _name,
                style: pBody,
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.words,
                inputFormatters: [LengthLimitingTextInputFormatter(coachNameMax)],
                decoration: InputDecoration(hintText: s.t('rw_coach_name_hint')),
                onChanged: widget.onName,
                onTapOutside: (_) => FocusScope.of(context).unfocus(),
              ),
            ),
        ]),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LineRow(
            key: const ValueKey('rd_look_row'),
            icon: Icons.timer_rounded,
            color: WC.orange,
            label: s.t('rd_look'),
            height: 44,
            onTap: () => _toggle('look'),
            end: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(s.t('rd_look_${_set.look.name}'), style: wSmall.copyWith(color: WC.title, fontWeight: FontWeight.w600)),
              LineRow.fold(_open == 'look'),
            ]),
          ),
          if (_open == 'look') Padding(padding: pad, child: LookRow(s: s, race: WatchRace.of(widget.target), look: _set.look, onLook: (x) => _put(_set.copyWith(look: x)))),
        ]),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LineRow(
              key: const ValueKey('rd_fb_row'), icon: Icons.graphic_eq_rounded, color: WC.green, label: s.t('rd_fb'), height: 44, onTap: () => _toggle('feedback'), end: LineRow.fold(_open == 'feedback')),
          if (_open == 'feedback')
            Padding(
              padding: pad,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _point(Icons.timer_outlined, s.t(widget.rule.scored ? 'rd_fb_time' : 'rd_fb_time_pass')),
                _point(Icons.trending_down_rounded, s.t('rd_fb_drop')),
                _point(Icons.bolt_rounded, s.t('rd_fb_last')),
                _point(Icons.emoji_events_outlined, s.t('rd_fb_end')),
                const SizedBox(height: 4),
                Text(lapGoal(s, widget.target), key: const ValueKey('rw_target_band'), style: wSmall),
                Text(s.t(widget.rule.scored ? 'rw_est_marks' : 'rw_est_pass'), style: pSmall),
                if (widget.rule.noteKey case final k?) Text(s.t(k), style: pSmall.copyWith(color: PC.yellowText)),
                Text(s.t('screen_off_note'), style: pSmall),
                const SizedBox(height: 6),
                EarphoneLine(s),
                Text(s.t('rw_one_ear'), style: pSmall),
              ]),
            ),
        ]),
      ]) ...[x, const SizedBox(height: 6)],
      const SizedBox(height: 4),
      ActionBtn(key: const ValueKey('rw_voice_test'), label: s.t('rw_voice_test'), icon: Icons.volume_up_rounded, tone: ActTone.green, onTap: v ? _test : null),
      if (_said case final x?) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(x, key: const ValueKey('rw_voice_said'), style: wSmall)),
    ]);
  }
}
