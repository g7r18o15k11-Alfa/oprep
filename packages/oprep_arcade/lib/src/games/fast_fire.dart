import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../drill/drill.dart';
import '../drill/drill_sources.dart';
import '../drill/engine.dart';
import '../math/skill.dart';
import '../ui/common.dart';
import '../ui/env.dart';
import '../ui/fx.dart';
import '../ui/shell.dart';
import '../ui/theme.dart';
import 'drill_play.dart';
import 'practice.dart' show PracticeRequest;

/// फ़ास्ट-फ़ायर (catalog game): a generic speed drill over ANY deck — built-in (tables,
/// squares, cubes, percentages, letter positions, Math Gym mix) and the host's own decks
/// (Essential Kit, one-liners, MCQs) — in three skins, with options or the number pad.
class FastFireScreen extends StatelessWidget {
  const FastFireScreen({super.key, required this.env, this.initialSkin = DrillSkin.rain, this.initialPad = false});
  final ArcadeEnv env;
  final DrillSkin initialSkin;
  final bool initialPad;
  @override
  Widget build(BuildContext context) => GameShell(
    env: env,
    child: FastFireHome(env: env, initialSkin: initialSkin, initialPad: initialPad),
  );
}

class FastFireHome extends StatefulWidget {
  const FastFireHome({super.key, required this.env, this.initialSkin = DrillSkin.rain, this.initialPad = false});
  final ArcadeEnv env;
  final DrillSkin initialSkin;
  final bool initialPad;
  @override
  State<FastFireHome> createState() => _FastFireHomeState();
}

class _FastFireHomeState extends State<FastFireHome> {
  ArcadeEnv get env => widget.env;
  late DrillSkin _skin = widget.initialSkin;
  late bool _pad = widget.initialPad;
  late final List<DrillSource> _builtin = BuiltinDrills.all(skill: MathSkill.fromProgress(env.progress));

  String _key(DrillSource d) => '${d.id}.${_skin.name}${_pad && d.numeric ? '.pad' : ''}';

  Future<void> _play(DrillSource d) async {
    final pad = _pad && d.numeric;
    final cfg = DrillPlayConfig(
      recordKey: _key(d),
      title: d.title(env.lang),
      subtitle: env.s.t('ff.skin.${_skin.name}'),
      skin: _skin,
      numpad: pad,
      timer: d.kind == DrillKind.exam ? DrillTimerMode.exam : DrillTimerMode.fact,
      // v0.3.8: MCQ (परीक्षा-प्रकार) डेक में "जान/कवच" नहीं — राउंड पूरा चलता है
      shields: _skin == DrillSkin.rocket || d.kind == DrillKind.exam ? null : 3,
      fixedSeconds: d.kind == DrillKind.exam ? PracticeRequest.defaultSeconds : null,
      accent: switch (_skin) {
        DrillSkin.wave => AC.purple,
        DrillSkin.rocket => AC.teal,
        _ => AC.lime,
      },
    );
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DrillPlayPage(env: env, source: d, config: cfg),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final host = env.hooks.drillSources;
    return ArcadeScaffold(
      title: s.t('g.fast_fire'),
      subtitle: s.t('ff.sub'),
      accent: AC.orange,
      actions: [...env.recordAction(context), SoundButton(on: env.soundOn, onToggle: () => setState(env.toggleSound), labelOn: s.t('sound.on'), labelOff: s.t('sound.off'))],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
        children: [
          Text(
            s.t('ff.pickSkin'),
            style: small.copyWith(fontWeight: FontWeight.w800, color: AC.text).pg,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final (k, icon, c) in const [
                (DrillSkin.rain, Icons.water_drop_rounded, AC.lime),
                (DrillSkin.wave, Icons.shield_moon_rounded, AC.purple),
                (DrillSkin.rocket, Icons.rocket_launch_rounded, AC.teal),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: PressButton(
                      onDown: () => setState(() => _skin = k),
                      color: _skin == k ? Color.lerp(c, AC.bg, 0.72)! : AC.card,
                      border: _skin == k ? c : AC.line,
                      glow: _skin == k ? c : null,
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                      child: Column(
                        children: [
                          Icon(icon, color: c, size: 28),
                          const SizedBox(height: 4),
                          // समीक्षा 09: English 320 पर "Monster w…" कटता था — कटने की जगह थोड़ा छोटा होकर पूरा
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              s.t('ff.skin.${k.name}'),
                              maxLines: 1,
                              textAlign: TextAlign.center,
                              style: small.copyWith(color: AC.text, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(_skin == DrillSkin.rocket ? s.t('ff.rocketRound') : s.f('ff.round', {'n': DrillRules.roundSize}), textAlign: TextAlign.center, style: tiny.pg),
          const SizedBox(height: 12),
          Text(
            s.t('ff.input'),
            style: small.copyWith(fontWeight: FontWeight.w800, color: AC.text).pg,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final (pad, icon, label) in [(false, Icons.touch_app_rounded, s.t('ff.options')), (true, Icons.dialpad_rounded, s.t('ff.numpad'))])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: ChoiceChip( // oval-ok: आकार नीचे shape: से तिरछा
                      shape: const SlantBorder(slant: 7),
                      selected: _pad == pad,
                      onSelected: (_) => setState(() => _pad = pad),
                      showCheckmark: false,
                      avatar: Icon(icon, size: 18, color: _pad == pad ? AC.bg : AC.muted),
                      label: SizedBox(
                        width: double.infinity,
                        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      labelStyle: body.copyWith(color: _pad == pad ? AC.bg : AC.text, fontWeight: FontWeight.w800),
                      selectedColor: AC.orange,
                      backgroundColor: AC.card,
                      side: BorderSide(color: _pad == pad ? AC.orange : AC.line),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _section(s.t('ff.basics'), Icons.bolt_rounded),
          for (final d in _builtin) _deck(d),
          if (host.isNotEmpty) ...[const SizedBox(height: 10), _section(s.t('ff.myKit'), Icons.inventory_2_rounded), for (final d in host) _deck(d)],
        ],
      ),
    );
  }

  Widget _section(String t, IconData i) => Padding(
    padding: const EdgeInsets.only(bottom: 6, top: 2),
    child: Row(
      children: [
        Icon(i, size: 18, color: AC.orange.pg),
        const SizedBox(width: 6),
        Text(t, style: h3.pg),
      ],
    ),
  );

  Widget _deck(DrillSource d) {
    final s = env.s;
    final best = DrillRecords.bestScore(env.progress, _key(d));
    final speed = DrillRecords.bestSpeed(env.progress, _key(d));
    final c = switch (d.subject) {
      'math' => AC.lime,
      'reasoning' => AC.teal,
      'english' => AC.blue,
      'hindi' => AC.pink,
      _ => AC.purple,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Material(
        color: AC.card,
        shape: const ChamferShape(cut: 10),
        child: InkWell(
          customBorder: const ChamferShape(cut: 10),
          onTap: () => _play(d),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: c.withValues(alpha: 0.35))), ),
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: Plain.h(40),
                  decoration: BoxDecoration(color: c, borderRadius: opRadius(3)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // समीक्षा 09 (English): "One-liners: Geography · भारत का भौ…" कटता था — 2 पंक्ति
                      Text(
                        d.title(env.lang),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: body.copyWith(fontWeight: FontWeight.w800),
                      ),
                      // ख़ाली नीचे-पंक्ति नहीं (अकेला शीर्षक ऊपर चिपका दिखता था)
                      for (final sub in [[?d.subtitle(env.lang), if (_pad && !d.numeric) s.t('ff.options')].where((e) => e.isNotEmpty).join(' · ')])
                        if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: tiny),
                    ],
                  ),
                ),
                if (best > 0 || speed != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (best > 0)
                        Text(
                          s.f('ff.best', {'n': best}),
                          style: tiny.copyWith(color: AC.yellow, fontWeight: FontWeight.w800),
                        ),
                      if (speed != null)
                        Text(
                          s.f('ff.bestSpeed', {'n': speed.toStringAsFixed(1)}),
                          style: tiny.copyWith(color: AC.teal, fontWeight: FontWeight.w700),
                        ),
                    ],
                  ),
                const SizedBox(width: 4),
                Icon(Icons.play_circle_fill_rounded, color: Plain.on ? Plain.green : c, size: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
