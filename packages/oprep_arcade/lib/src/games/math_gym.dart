import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../audio/sfx_synth.dart';
import '../core/catalog.dart';
import '../core/progress.dart';
import '../drill/drill_sources.dart' show MathVariety;
import '../math/curriculum.dart';
import '../math/facts.dart';
import '../math/tricks.dart';
import '../ui/common.dart';
import '../ui/env.dart';
import '../ui/learning.dart';
import '../ui/shell.dart';
import '../ui/theme.dart';

const _glyph = {'add': '+', 'sub': '−', 'mul': '×', 'div': '÷', 'frac': '½', 'dec': '0.5', 'pct': '%', 'sqcube': 'x²', 'mixed': '( )', 'tricks': '×11'};

Color trackColor(GymTrack t) => Color(t.color);

/// गणित-शाला / Math Gym: all operations as a structured curriculum.
class MathGymScreen extends StatelessWidget {
  const MathGymScreen({super.key, required this.env, this.openTrack});
  final ArcadeEnv env;

  /// Open this track directly (mission mode).
  final String? openTrack;

  @override
  Widget build(BuildContext context) => GameShell(
    env: env,
    child: GymHome(env: env, openTrack: openTrack ?? env.missionTask?.trackId),
  );
}

class GymHome extends StatefulWidget {
  const GymHome({super.key, required this.env, this.openTrack});
  final ArcadeEnv env;
  final String? openTrack;
  @override
  State<GymHome> createState() => _GymHomeState();
}

class _GymHomeState extends State<GymHome> {
  ArcadeEnv get env => widget.env;

  @override
  void initState() {
    super.initState();
    if (widget.openTrack != null && env.missionTask != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open(gymTrack(widget.openTrack!));
      });
    }
  }

  Future<void> _open(GymTrack t) async {
    env.sfx(Sfx.tap);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GymTrackPage(env: env, track: t),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final weak = env.progress.weak('gym:');
    final due = env.progress.due('gym:');
    final nodes = <PathNode>[
      for (final t in kGymTracks)
        () {
          final tp = env.progress.peek(t.progressId);
          final done = tp?.levelsDone() ?? 0;
          final acc = tp == null || tp.questions == 0 ? null : '${(tp.accuracy * 100).round()}%';
          return PathNode(
            color: trackColor(t),
            glyph: _glyph[t.id]!,
            title: s.t('gym.track.${t.id}'),
            subtitle: '${s.t('gym.levelsDone')} $done/${t.levels.length}${acc == null ? '' : ' · $acc'}',
            stars: done,
            maxStars: t.levels.length,
            current: env.missionTask?.trackId == t.id,
            badge: env.missionTask?.trackId == t.id ? s.t('mission.chip') : null,
            onTap: () => _open(t),
          );
        }(),
    ];
    return ArcadeScaffold(
      title: s.t('g.math_gym'),
      subtitle: s.t('gym.map'),
      actions: [
        RoundIcon(
          icon: Icons.insights_rounded,
          label: s.t('gym.progress'),
          bg: Colors.transparent,
          color: AC.lime,
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GymProgressPage(env: env))),
        ),
        SoundButton(on: env.soundOn, onToggle: () => setState(env.toggleSound), labelOn: s.t('sound.on'), labelOff: s.t('sound.off')),
      ],
      body: WindingPath(
        nodes: nodes,
        header: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          child: _WeakCard(
            env: env,
            count: weak.length,
            due: due.length,
            preview: [
              for (final e in weak.take(4))
                if (_factOf(e.key, env) case final f?) '${f.prompt(env.lang)} = ${f.answer.show(env.lang)}',
            ],
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GymWeakPage(env: env)));
              if (mounted) setState(() {});
            },
          ),
        ),
      ),
    );
  }
}

MathFact? _factOf(String reviewKey, ArcadeEnv env) {
  // gym:<track>:<op>|args
  final i = reviewKey.indexOf(':', 4);
  if (i < 0) return null;
  return MathFacts.fromKey(reviewKey.substring(i + 1), env.rnd);
}

String _trackOfKey(String reviewKey) {
  final i = reviewKey.indexOf(':', 4);
  return i < 0 ? 'mul' : reviewKey.substring(4, i);
}

class _WeakCard extends StatelessWidget {
  const _WeakCard({required this.env, required this.count, required this.due, required this.preview, required this.onTap});
  final ArcadeEnv env;
  final int count;
  final int due;
  final List<String> preview;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = env.s;
    return Material(
      color: AC.orangeBg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AC.orange.withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.replay_circle_filled_rounded, color: AC.orange, size: 26),
                  const SizedBox(width: 8),
                  Expanded(child: Text('${s.t('gym.weak')} · $count', style: h3)),
                  if (due > 0) Chip2(s.f('gym.reviewDue', {'n': due}), color: AC.orange),
                  const Icon(Icons.chevron_right_rounded, color: AC.muted),
                ],
              ),
              const SizedBox(height: 4),
              if (count == 0)
                Text(s.t('gym.weakEmpty'), style: small)
              else ...[
                Text(s.t('gym.weakSub'), style: tiny),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final p in preview) Chip2(p, color: AC.text, bg: AC.card)],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ======================= track ladder =======================

class GymTrackPage extends StatefulWidget {
  const GymTrackPage({super.key, required this.env, required this.track});
  final ArcadeEnv env;
  final GymTrack track;
  @override
  State<GymTrackPage> createState() => _GymTrackPageState();
}

class _GymTrackPageState extends State<GymTrackPage> {
  ArcadeEnv get env => widget.env;
  GymTrack get t => widget.track;
  late int _sel = () {
    final tp = env.progress.peek(t.progressId);
    if (env.missionTask?.trackId == t.id) return env.missionTask!.level.clamp(0, t.levels.length - 1);
    return (tp?.unlocked ?? 0).clamp(0, t.levels.length - 1);
  }();

  Future<void> _mode(ArcadePlayMode m) async {
    final ok = await env.charge(m);
    if (!ok || !mounted) return;
    final page = switch (m) {
      ArcadePlayMode.learn => GymLearnPage(env: env, track: t, level: _sel),
      _ => GymRunPage(env: env, track: t, level: _sel, test: m == ArcadePlayMode.test),
    };
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final tp = env.progress.peek(t.progressId) ?? TrackProgress();
    final c = trackColor(t);
    final level = t.levels[_sel];
    final locked = _sel > tp.unlocked;
    return ArcadeScaffold(
      title: s.t('gym.track.${t.id}'),
      subtitle:
          '${s.t('gym.levelsDone')} ${tp.levelsDone()}/${t.levels.length}${tp.questions == 0 ? '' : ' · ${s.t('gym.acc')} ${(tp.accuracy * 100).round()}%'}',
      accent: c,
      actions: [SoundButton(on: env.soundOn, onToggle: () => setState(env.toggleSound), labelOn: s.t('sound.on'), labelOff: s.t('sound.off'))],
      body: Column(
        children: [
          Expanded(
            child: WindingPath(
              rowHeight: 88,
              nodes: [
                for (var i = 0; i < t.levels.length; i++)
                  PathNode(
                    color: c,
                    glyph: '${i + 1}',
                    title: s.t('gym.lv.${t.id}.$i'),
                    subtitle: s.f('gym.level', {'n': i + 1}),
                    stars: tp.starsAt(i),
                    locked: i > tp.unlocked,
                    current: i == _sel,
                    onTap: () {
                      env.sfx(Sfx.tap);
                      setState(() => _sel = i);
                    },
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: BoxDecoration(
              color: AC.card,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              border: Border(top: BorderSide(color: c.withValues(alpha: 0.6), width: 2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(8)),
                      child: Text('L${_sel + 1}', style: numStyle(13, color: AC.bg)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(s.t('gym.lv.${t.id}.$_sel'), maxLines: 1, overflow: TextOverflow.ellipsis, style: h3),
                    ),
                    StarRow(tp.starsAt(_sel), size: 18),
                  ],
                ),
                const SizedBox(height: 10),
                if (locked)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.lock_rounded, color: AC.muted, size: 18),
                        const SizedBox(width: 6),
                        Text(s.t('gym.locked'), style: body.copyWith(color: AC.muted)),
                      ],
                    ),
                  )
                else
                  ModeButtons(env: env, onMode: _mode, targetText: s.f('gym.target', {'s': _fmt(level.targetSec)})),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

// ======================= learn =======================

class GymLearnPage extends StatefulWidget {
  const GymLearnPage({super.key, required this.env, required this.track, required this.level, this.initialTab = 0, this.initialPage = 0});
  final ArcadeEnv env;
  final GymTrack track;
  final int level;
  final int initialTab;
  final int initialPage;
  @override
  State<GymLearnPage> createState() => _GymLearnPageState();
}

class _GymLearnPageState extends State<GymLearnPage> {
  ArcadeEnv get env => widget.env;
  GymLevel get lv => widget.track.levels[widget.level];
  late int _tab = widget.initialTab;
  late int _page = widget.initialPage;
  late List<MathFact> _facts = sheetFacts(lv.sheet, env.rnd, page: _page);
  // flashcards
  int _card = 0;
  bool _flipped = false;
  // hide & say
  int _say = 0;
  bool _revealed = false;
  int _sayRight = 0;
  final Stopwatch _sw = Stopwatch()..start();

  void _setPage(int p) => setState(() {
    _page = p;
    _facts = sheetFacts(lv.sheet, env.rnd, page: p);
    _card = 0;
    _flipped = false;
    _say = 0;
    _revealed = false;
    _sayRight = 0;
  });

  void _done() {
    env.activities.add({'mode': 'learn', 'track': widget.track.id, 'level': widget.level, 'seconds': _sw.elapsed.inSeconds});
    env.commit();
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final c = trackColor(widget.track);
    final hasSheet = lv.sheet != GymSheet.rule && lv.sheet != GymSheet.bodmas;
    return ArcadeScaffold(
      title: '${s.t('gym.learn')} · ${s.t('gym.lv.${widget.track.id}.${widget.level}')}',
      subtitle: s.t('gym.track.${widget.track.id}'),
      accent: c,
      body: Column(
        children: [
          if (hasSheet)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
              child: _Segmented(
                labels: [s.t('gym.sheet'), s.t('gym.flash'), s.t('gym.hideSay')],
                index: _tab,
                color: c,
                onTap: (i) => setState(() => _tab = i),
              ),
            ),
          if (hasSheet && sheetPages(lv.sheet) > 1) _pagePicker(c),
          Expanded(
            child: !hasSheet
                ? _ruleView(c)
                : switch (_tab) {
                    0 => _sheet(c),
                    1 => _flash(c),
                    _ => _hideSay(c),
                  },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
            child: PillButton(label: s.t('btn.done'), icon: Icons.check_rounded, onTap: _done),
          ),
        ],
      ),
    );
  }

  Widget _pagePicker(Color c) {
    final s = env.s;
    final n = sheetPages(lv.sheet);
    String label(int p) => switch (lv.sheet) {
      GymSheet.tables2to20 => '${2 + p}',
      GymSheet.tables21to30 => '${21 + p}',
      GymSheet.divFacts => '÷${2 + p}',
      GymSheet.squaresCubes => p == 0 ? s.t('gym.squares') : s.t('gym.cubes'),
      _ => '${p + 1}',
    };
    return SizedBox(
      height: 50,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
        itemCount: n,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, p) {
          final on = p == _page;
          return Material(
            color: on ? c : AC.card,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _setPage(p),
              child: Container(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                child: Text(label(p), style: numStyle(15, color: on ? AC.bg : AC.text)),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _sheet(Color c) {
    final s = env.s;
    final wide = _facts.length > 12;
    final title = switch (lv.sheet) {
      GymSheet.tables2to20 || GymSheet.tables21to30 => s.f('gym.page', {'n': (lv.sheet == GymSheet.tables2to20 ? 2 : 21) + _page}),
      _ => s.t('gym.lv.${widget.track.id}.${widget.level}'),
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      children: [
        Text(title, style: h2.copyWith(color: c)),
        const SizedBox(height: 8),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: wide ? 3 : 2,
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          childAspectRatio: wide ? 2.0 : 3.1,
          children: [
            for (final f in _facts)
              Container(
                decoration: BoxDecoration(
                  color: AC.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AC.line),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${f.prompt(env.lang)} = ',
                          style: numStyle(17, color: AC.muted, weight: FontWeight.w500),
                        ),
                        TextSpan(
                          text: f.answer.show(env.lang),
                          style: numStyle(18, color: c),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _flash(Color c) {
    final s = env.s;
    final f = _facts[_card];
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
      child: Column(
        children: [
          Text('${_card + 1} / ${_facts.length}', style: small),
          const SizedBox(height: 8),
          Expanded(
            child: GestureDetector(
              onTap: () {
                env.sfx(Sfx.tap);
                setState(() => _flipped = !_flipped);
              },
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (child, a) => AnimatedBuilder(
                  animation: a,
                  child: child,
                  builder: (_, ch) => Transform(alignment: Alignment.center, transform: Matrix4.identity()..rotateY((1 - a.value) * math.pi / 2), child: ch),
                ),
                child: Container(
                  key: ValueKey('$_card$_flipped'),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: _flipped ? [c, Color.lerp(c, AC.bg, 0.4)!] : [AC.card, AC.card2],
                    ),
                    border: Border.all(color: c, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FittedBox(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(_flipped ? f.answer.show(env.lang) : f.prompt(env.lang), style: numStyle(54, color: _flipped ? AC.bg : AC.text)),
                        ),
                      ),
                      if (!_flipped) Text(s.t('gym.tapFlip'), style: small),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: GhostButton(
                  label: s.t('btn.back'),
                  icon: Icons.chevron_left_rounded,
                  onTap: _card == 0
                      ? null
                      : () => setState(() {
                          _card--;
                          _flipped = false;
                        }),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PillButton(
                  label: s.t('btn.next'),
                  icon: Icons.chevron_right_rounded,
                  dense: true,
                  onTap: _card + 1 >= _facts.length
                      ? null
                      : () => setState(() {
                          _card++;
                          _flipped = false;
                        }),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _hideSay(Color c) {
    final s = env.s;
    if (_say >= _facts.length) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.record_voice_over_rounded, color: AC.lime, size: 56),
              const SizedBox(height: 10),
              Text(s.f('gym.selfDone', {'a': _sayRight, 'b': _facts.length}), textAlign: TextAlign.center, style: h3),
              const SizedBox(height: 12),
              GhostButton(label: s.t('btn.retry'), icon: Icons.replay_rounded, onTap: () => _setPage(_page)),
            ],
          ),
        ),
      );
    }
    final f = _facts[_say];
    void mark(bool right) {
      final key = 'gym:${widget.track.id}:${f.key}';
      if (right) {
        _sayRight++;
        env.progress.reviewCorrect(key);
        env.sfx(Sfx.correct);
      } else {
        env.progress.reviewWrong(key);
        env.sfx(Sfx.wrong);
      }
      setState(() {
        _say++;
        _revealed = false;
      });
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
      child: Column(
        children: [
          Text(s.t('gym.sayThen'), style: small.copyWith(color: c)),
          const SizedBox(height: 4),
          Meter(value: _say / _facts.length, color: c, height: 6, graded: true),
          const SizedBox(height: 10),
          Expanded(
            child: Panel(
              child: Center(
                child: FittedBox(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: '${f.prompt(env.lang)} = ', style: numStyle(44)),
                        TextSpan(
                          text: _revealed ? f.answer.show(env.lang) : '?',
                          style: numStyle(44, color: _revealed ? c : AC.faint),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (!_revealed)
            PillButton(label: s.t('gym.show'), icon: Icons.visibility_rounded, color: AC.blue, onTap: () => setState(() => _revealed = true))
          else
            Row(
              children: [
                Expanded(
                  child: PillButton(label: s.t('gym.saidWrong'), icon: Icons.close_rounded, color: AC.red, dense: true, onTap: () => mark(false)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PillButton(label: s.t('gym.saidRight'), icon: Icons.check_rounded, color: AC.green, dense: true, onTap: () => mark(true)),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _ruleView(Color c) {
    final s = env.s;
    final isTrick = widget.track.id == 'tricks';
    final ruleKey = isTrick ? 'gym.rule.${Tricks.ids[widget.level]}' : 'gym.rule.${widget.track.id}';
    final ex = [for (var i = 0; i < 2; i++) lv.gen(env.rnd)];
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(c, AC.bg, 0.72)!, AC.card]),
            border: Border.all(color: c.withValues(alpha: 0.7), width: 1.6),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(isTrick ? Icons.auto_awesome_rounded : Icons.lightbulb_rounded, color: c, size: 22),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(isTrick ? s.t('gym.lv.tricks.${widget.level}') : s.t('gym.method'), style: h3.copyWith(color: c)),
                  ),
                ],
              ),
              if (isTrick)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Chip2(s.t('gym.trickTag'), color: AC.gold),
                ),
              const SizedBox(height: 10),
              Text(s.t(ruleKey), style: body.copyWith(height: 1.5, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        if (lv.sheet == GymSheet.bodmas) ...[const SizedBox(height: 12), _bodmas(c)],
        const SizedBox(height: 14),
        Text(s.t('gym.examples'), style: h3),
        const SizedBox(height: 8),
        for (final f in ex)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${f.prompt(env.lang)} = ${f.answer.show(env.lang)}', style: numStyle(22, color: c)),
                  const SizedBox(height: 6),
                  Text(
                    f.hint(env.lang),
                    style: body.copyWith(color: AC.muted, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _bodmas(Color c) {
    final s = env.s;
    const letters = ['B', 'O', 'D', 'M', 'A', 'S'];
    const colors = [AC.purple, AC.blue, AC.orange, AC.lime, AC.green, AC.pink];
    return Row(
      children: [
        for (var i = 0; i < 6; i++)
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: colors[i].withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors[i]),
              ),
              child: Column(
                children: [
                  Text(letters[i], style: numStyle(22, color: colors[i])),
                  FittedBox(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text(s.t('gym.bodmas.${letters[i]}'), style: tiny.copyWith(color: AC.text)),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({required this.labels, required this.index, required this.onTap, required this.color});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onTap;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: AC.card2,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AC.line),
    ),
    child: Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Material(
              color: i == index ? color : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onTap(i),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: small.copyWith(color: i == index ? AC.bg : AC.text, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

// ======================= practice / test =======================

class GymRunPage extends StatefulWidget {
  const GymRunPage({
    super.key,
    required this.env,
    required this.track,
    required this.level,
    required this.test,
    this.items,
    this.debugShowHint = false,
    this.debugAnswered,
    this.title,
  });
  final ArcadeEnv env;
  final GymTrack? track;
  final int level;
  final bool test;

  /// Fixed items (review rounds, goldens).
  final List<McqItem>? items;
  final bool debugShowHint;
  final int? debugAnswered;
  final String? title;
  @override
  State<GymRunPage> createState() => _GymRunPageState();
}

McqItem gymItem(ArcadeEnv env, String trackId, MathFact f, {bool review = false}) => McqItem(
  prompt: f.prompt(env.lang),
  options: [for (final o in f.options) o.show(env.lang)],
  answer: f.answerIndex,
  hint: f.hint(env.lang),
  reviewKey: 'gym:$trackId:${f.key}',
  numeric: true,
  isReview: review,
);

class _GymRunPageState extends State<GymRunPage> {
  ArcadeEnv get env => widget.env;
  late List<McqItem> _items = widget.items ?? _build();
  McqStats? _stats;
  LevelOutcome? _outcome;
  int _round = 0;

  List<McqItem> _build() {
    final t = widget.track!;
    final lv = t.levels[widget.level];
    final n = widget.test ? lv.questions : 10;
    final dueMax = widget.test ? 2 : 3;
    final out = <McqItem>[];
    for (final e in env.progress.due('gym:${t.id}:').take(dueMax)) {
      final f = _factOf(e.key, env);
      if (f != null) out.add(gymItem(env, t.id, f, review: true));
    }
    final seen = <String>{for (final i in out) i.reviewKey!};
    // v0.3.2: no repeated answer / operand pair inside a set (MathVariety); अभ्यास stays untimed
    final variety = MathVariety(window: n);
    var guard = 0;
    while (out.length < n && guard++ < 60) {
      final f = variety.pick(() => lv.gen(env.rnd), env.rnd);
      if (f == null) break;
      final it = gymItem(env, t.id, f);
      if (seen.add(it.reviewKey!)) out.add(it);
    }
    return out;
  }

  void _done(McqStats st) {
    final t = widget.track;
    env.score += st.score;
    if (widget.test && t != null) {
      final lv = t.levels[widget.level];
      _outcome = LevelRules.applyTest(
        env.progress.track(t.progressId),
        level: widget.level,
        levelCount: t.levels.length,
        correct: st.correct,
        total: st.total,
        totalMs: st.totalMs,
        targetSec: lv.targetSec,
        score: st.score,
      );
      if (_outcome!.passed) env.sfx(Sfx.win);
      env.checkMission(testFinished: true);
    }
    env.activities.add({
      'mode': widget.test ? 'test' : 'practice',
      'track': t?.id ?? 'review',
      'level': widget.level,
      'correct': st.correct,
      'total': st.total,
      'avgMs': st.total == 0 ? 0 : st.totalMs ~/ st.total,
      if (_outcome != null) 'stars': _outcome!.stars,
      if (_outcome != null) 'passed': _outcome!.passed,
    });
    env.commit();
    setState(() => _stats = st);
  }

  Future<void> _retry() async {
    final ok = await env.charge(widget.test ? ArcadePlayMode.test : ArcadePlayMode.practice);
    if (!ok || !mounted) return;
    setState(() {
      _items = widget.items ?? _build();
      _stats = null;
      _outcome = null;
      _round++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final t = widget.track;
    final c = t == null ? AC.orange : trackColor(t);
    final lv = t?.levels[widget.level];
    return ArcadeScaffold(
      title: widget.title ?? '${s.t(widget.test ? 'gym.test' : 'gym.practice')} · ${t == null ? '' : s.t('gym.lv.${t.id}.${widget.level}')}',
      subtitle: t == null ? null : s.t('gym.track.${t.id}'),
      accent: c,
      actions: [SoundButton(on: env.soundOn, onToggle: () => setState(env.toggleSound), labelOn: s.t('sound.on'), labelOff: s.t('sound.off'))],
      body: _stats == null
          ? McqRunner(
              key: ValueKey(_round),
              env: env,
              items: _items,
              mode: widget.test ? McqMode.test : McqMode.practice,
              targetSec: lv?.targetSec,
              accent: c,
              onDone: _done,
              watermark: t == null ? '?' : _glyph[t.id],
              debugShowHint: widget.debugShowHint,
              debugAnswered: widget.debugAnswered,
            )
          : LevelResultView(
              env: env,
              outcome: _outcome,
              stats: _stats!,
              targetSec: lv?.targetSec,
              practice: !widget.test,
              onRetry: _retry,
              onContinue: () => Navigator.of(context).maybePop(),
            ),
    );
  }
}

// ======================= weak facts =======================

class GymWeakPage extends StatefulWidget {
  const GymWeakPage({super.key, required this.env});
  final ArcadeEnv env;
  @override
  State<GymWeakPage> createState() => _GymWeakPageState();
}

class _GymWeakPageState extends State<GymWeakPage> {
  ArcadeEnv get env => widget.env;

  Future<void> _review() async {
    final ok = await env.charge(ArcadePlayMode.practice);
    if (!ok || !mounted) return;
    final items = <McqItem>[
      for (final e in env.progress.weak('gym:').take(12))
        if (_factOf(e.key, env) case final f?) gymItem(env, _trackOfKey(e.key), f, review: true),
    ];
    if (items.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GymRunPage(env: env, track: null, level: 0, test: false, items: items, title: env.s.t('gym.weak')),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final weak = env.progress.weak('gym:');
    return ArcadeScaffold(
      title: s.t('gym.weak'),
      subtitle: s.t('gym.weakSub'),
      accent: AC.orange,
      body: Column(
        children: [
          Expanded(
            child: weak.isEmpty
                ? Center(child: Text(s.t('gym.weakEmpty'), style: h3))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                    itemCount: weak.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final e = weak[i];
                      final f = _factOf(e.key, env);
                      if (f == null) return const SizedBox.shrink();
                      final t = gymTrack(_trackOfKey(e.key));
                      return Panel(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 34,
                              decoration: BoxDecoration(color: trackColor(t), borderRadius: BorderRadius.circular(6)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: '${f.prompt(env.lang)} = ',
                                      style: numStyle(19, color: AC.muted, weight: FontWeight.w500),
                                    ),
                                    TextSpan(
                                      text: f.answer.show(env.lang),
                                      style: numStyle(20, color: AC.text),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Chip2('×${e.misses}', color: AC.redText),
                            const SizedBox(width: 6),
                            StarRow(e.box, size: 14, max: 2),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
            child: PillButton(label: s.t('gym.review'), icon: Icons.replay_rounded, color: AC.orange, onTap: weak.isEmpty ? null : _review),
          ),
        ],
      ),
    );
  }
}

// ======================= progress =======================

class GymProgressPage extends StatelessWidget {
  const GymProgressPage({super.key, required this.env});
  final ArcadeEnv env;
  @override
  Widget build(BuildContext context) {
    final s = env.s;
    return ArcadeScaffold(
      title: '${s.t('gym.progress')} · ${s.t('g.math_gym')}',
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
        itemCount: kGymTracks.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          final t = kGymTracks[i];
          final tp = env.progress.peek(t.progressId) ?? TrackProgress();
          final c = trackColor(t);
          final played = tp.questions > 0;
          return Panel(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                  child: FittedBox(
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Text(_glyph[t.id]!, style: numStyle(18, color: AC.bg)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(s.t('gym.track.${t.id}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: h3),
                          ),
                          Text('${tp.levelsDone()}/${t.levels.length}', style: numStyle(15, color: c)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Meter(value: tp.levelsDone() / t.levels.length, color: c, height: 6, graded: true),
                      const SizedBox(height: 4),
                      Text(
                        played
                            ? '${s.t('gym.acc')} ${(tp.accuracy * 100).round()}% · ${s.t('gym.avg')} ${s.f('sec', {'s': tp.avgSeconds.toStringAsFixed(1)})} · ${s.t('gym.bestScore')} ${tp.bestScore}'
                            : s.t('gym.noProgress'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tiny.copyWith(color: AC.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
