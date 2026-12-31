import 'package:oprep_style/plain.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../audio/sfx_synth.dart';
import '../core/catalog.dart';
import '../core/progress.dart';
import '../ui/common.dart';
import '../ui/confetti.dart';
import '../ui/env.dart';
import '../ui/learning.dart';
import '../ui/shell.dart';
import '../ui/study_music.dart';
import '../audio/music_synth.dart';
import '../strings.dart';
import '../ui/theme.dart';
import '../vocab/vocab.dart';

const _vbColor = AC.pink;

const _glyphs = {
  'en.syn': '=',
  'en.ant': '≠',
  'en.ows': '1',
  'en.idm': '“”',
  'en.conf': '?',
  'en.spel': 'Abc',
  'hi.par': '=',
  'hi.vil': '≠',
  'hi.ek': '१',
  'hi.muh': '“”',
  'hi.var': 'क',
};

/// शब्द-भंडार / Vocab Builder.
class VocabBuilderScreen extends StatelessWidget {
  const VocabBuilderScreen({super.key, required this.env});
  final ArcadeEnv env;
  @override
  Widget build(BuildContext context) => GameShell(
    env: env,
    child: VbHome(env: env),
  );
}

class VbHome extends StatefulWidget {
  const VbHome({super.key, required this.env, this.initialLang});
  final ArcadeEnv env;
  final String? initialLang;
  @override
  State<VbHome> createState() => _VbHomeState();
}

class _VbHomeState extends State<VbHome> {
  ArcadeEnv get env => widget.env;
  late String _lang = widget.initialLang ?? (env.missionTask?.gameId == ArcadeGames.vocabBuilder ? vocabTrack(env.missionTask!.trackId).lang : 'en');

  @override
  void initState() {
    super.initState();
    final m = env.missionTask;
    if (m != null && m.gameId == ArcadeGames.vocabBuilder) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open(vocabTrack(m.trackId));
      });
    }
  }

  Future<void> _open(VocabTrack t) async {
    env.sfx(Sfx.tap);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VbTrackPage(env: env, track: t),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final tracks = kVocabTracks.where((t) => t.lang == _lang).toList();
    return ArcadeScaffold(
      title: s.t('g.vocab_builder'),
      subtitle: s.t('vb.categories'),
      accent: _vbColor,
      actions: [SoundButton(on: env.soundOn, onToggle: () => setState(env.toggleSound), labelOn: s.t('sound.on'), labelOff: s.t('sound.off'))],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
        children: [
          // v0.5.1: भाषा-टैब = ऐप के तिरछे chip (चुना सुनहरा), बराबर दो हिस्से
          Row(
            children: [
              for (final l in ['en', 'hi']) ...[
                if (l == 'hi') const SizedBox(width: 8),
                Expanded(
                  child: OpChip(
                    key: ValueKey('vb_tab_$l'),
                    label: s.t(l == 'en' ? 'f.english' : 'f.hindi'),
                    icon: l == 'en' ? Icons.abc_rounded : Icons.translate_rounded,
                    selected: _lang == l,
                    expand: true,
                    fontSize: 15,
                    onTap: () => setState(() => _lang = l),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          for (final t in tracks)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _TrackCard(env: env, track: t, onTap: () => _open(t)),
            ),
        ],
      ),
    );
  }
}

/// नाम टैब की भाषा में; दूसरी भाषा का नाम हो तो बगल में छोटा और फीका (निदेशक)
class VbTrackName extends StatelessWidget {
  const VbTrackName({super.key, required this.track, required this.uiLang, this.style});
  final VocabTrack track;
  final String uiLang;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) {
    final alt = track.altName(uiLang);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: track.name, style: style ?? h3),
          if (alt != null) TextSpan(text: '  $alt', style: tiny.copyWith(color: AC.faint, fontWeight: FontWeight.w600)),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _TrackCard extends StatelessWidget {
  const _TrackCard({required this.env, required this.track, required this.onTap});
  final ArcadeEnv env;
  final VocabTrack track;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final tp = env.progress.peek(track.progressId) ?? TrackProgress();
    final c = Plain.id(G.readable(Color(track.color)));
    final weak = env.progress.weak('voc:${track.id}_').length;
    final mission = env.missionTask?.trackId == track.id;
    // v0.5.1: कम ऊँचा (≈64dp) — छोटा कटे-कोने वाला चिह्न, एक पंक्ति नाम, एक पंक्ति गिनती + पतली पट्टी
    return OpCard(
      key: ValueKey('vb_track_${track.id}'),
      onTap: onTap,
      edge: mission ? AC.lime : c.withValues(alpha: 0.5),
      edgeWidth: mission ? 2 : 1.3,
      pad: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: Plain.h(40),
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              shape: const ChamferShape(cut: 9),
              gradient: OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [opShade(c, Colors.white, Duo.light ? 0.08 : 0.25), c]),
              shadows: [OpGlow(color: Color.lerp(c, AC.bg, 0.6)!, offset: const Offset(0, 3))],
            ),
            child: FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(7),
                child: Text(_glyphs[track.id]!, style: numStyle(20, color: AC.bg, weight: FontWeight.w800)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(child: VbTrackName(track: track, uiLang: env.lang)),
                    if (mission) ...[const SizedBox(width: 6), Chip2(s.t('mission.chip'), color: AC.lime)],
                  ],
                ),
                Text(
                  '${s.f('vb.items', {'n': track.items.length})} · ${s.t('gym.levelsDone')} ${tp.levelsDone()}/${track.levelCount}${weak > 0 ? ' · ${s.t('gym.weak')} $weak' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tiny.copyWith(color: AC.muted),
                ),
                const SizedBox(height: 4),
                Meter(value: tp.levelsDone() / track.levelCount, color: c, height: 5),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OpTag('${tp.totalStars}', fg: AC.gold, icon: Icons.star_rounded, size: 13),
        ],
      ),
    );
  }
}

// ======================= track: sets ladder =======================

/// v0.5.1 (निदेशक): असली गतिविधि के नाम — सीखें = फ़्लैश कार्ड्स, अभ्यास = मैचिंग (वाक्य/वर्तनी वाले खेलों में
/// अभ्यास MCQ, क्योंकि वहाँ जोड़ी नहीं), परीक्षा = MCQ
List<String> vbModeLabels(ArcadeStrings s, VocabTrack t) => [
  s.t('vbx.flash'),
  s.t(t.style == VocabStyle.pairs ? 'vbx.match' : 'vbx.practiceMcq'),
  s.t('vbx.mcq'),
];

List<IconData> vbModeIcons(VocabTrack t) => [
  Icons.style_rounded,
  t.style == VocabStyle.pairs ? Icons.extension_rounded : Icons.edit_note_rounded,
  Icons.bolt_rounded,
];

class VbTrackPage extends StatefulWidget {
  const VbTrackPage({super.key, required this.env, required this.track});
  final ArcadeEnv env;
  final VocabTrack track;
  @override
  State<VbTrackPage> createState() => _VbTrackPageState();
}

class _VbTrackPageState extends State<VbTrackPage> {
  ArcadeEnv get env => widget.env;
  VocabTrack get t => widget.track;
  late int _sel = () {
    if (env.missionTask?.trackId == t.id) return env.missionTask!.level.clamp(0, t.levelCount - 1);
    return (env.progress.peek(t.progressId)?.unlocked ?? 0).clamp(0, t.levelCount - 1);
  }();

  Future<void> _mode(ArcadePlayMode m) async {
    final ok = await env.charge(m);
    if (!ok || !mounted) return;
    final page = switch (m) {
      ArcadePlayMode.learn => VbLearnPage(env: env, track: t, level: _sel),
      ArcadePlayMode.practice => VbPracticePage(env: env, track: t, level: _sel),
      _ => VbTestPage(env: env, track: t, level: _sel),
    };
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) setState(() {});
  }

  /// ROOT CAUSE (निदेशक: "1 को टच करने पर कुछ भी पॉपअप नहीं होता"): स्टेज छूने पर सिर्फ़ `_sel` बदलता था — जो पहले से
  /// चुना था (स्टेज 1), उस पर कुछ नहीं बदलता था, और काम के बटन नीचे की पट्टी में छिपे थे। अब: खुला स्टेज = तीनों काम
  /// वाला popup; बंद स्टेज = छोटा संदेश।
  void _tapStage(int i) {
    env.sfx(Sfx.tap);
    final tp = env.progress.peek(t.progressId) ?? TrackProgress();
    if (i > tp.unlocked) {
      showLockedStage(context, env);
      return;
    }
    setState(() => _sel = i);
    showModeSheet(
      context,
      env: env,
      title: env.s.f('vb.set', {'n': i + 1}),
      color: Plain.id(G.readable(Color(t.color))),
      stars: tp.starsAt(i),
      labels: vbModeLabels(env.s, t),
      icons: vbModeIcons(t),
      targetText: env.s.f('gym.target', {'s': t.targetSec.toStringAsFixed(0)}),
      onMode: _mode,
    );
  }

  Future<void> _review() async {
    final ok = await env.charge(ArcadePlayMode.practice);
    if (!ok || !mounted) return;
    final items = [for (final e in env.progress.weak('voc:${t.id}_').take(10)) ?vocabItem(e.key.substring(4))];
    if (items.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VbTestPage(env: env, track: t, level: -1, items: items, practice: true),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final tp = env.progress.peek(t.progressId) ?? TrackProgress();
    final c = Plain.id(G.readable(Color(t.color)));
    final weak = env.progress.weak('voc:${t.id}_');
    final locked = _sel > tp.unlocked;
    return ArcadeScaffold(
      title: t.name,
      subtitle: '${s.t('gym.levelsDone')} ${tp.levelsDone()}/${t.levelCount}${tp.questions == 0 ? '' : ' · ${s.t('gym.acc')} ${(tp.accuracy * 100).round()}%'}',
      accent: c,
      body: Column(
        children: [
          Expanded(
            child: WindingPath(
              rowHeight: 80,
              header: Padding(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 4),
                child: weak.isEmpty
                    ? Row(
                        children: [
                          Icon(Icons.touch_app_rounded, size: 16, color: (Duo.golden ? G.liftPg(c, .4) : c)),
                          const SizedBox(width: 6),
                          Expanded(child: Text(s.t('lad.tapStage'), style: small.copyWith(color: AC.muted, fontWeight: FontWeight.w700).pg)),
                        ],
                      )
                    : GhostButton(label: '${s.t('vb.review')} · ${weak.length}', icon: Icons.replay_rounded, color: AC.orange, onTap: _review),
              ),
              nodes: [
                for (var i = 0; i < t.levelCount; i++)
                  PathNode(
                    color: c,
                    glyph: '${i + 1}',
                    title: s.f('vb.set', {'n': i + 1}),
                    subtitle: t
                        .level(i)
                        .take(2)
                        .map((e) => e.style == VocabStyle.spelling ? e.answer : e.prompt)
                        .map((p) => p.length > 14 ? '${p.substring(0, 13)}…' : p)
                        .join(', '),
                    stars: tp.starsAt(i),
                    locked: i > tp.unlocked,
                    current: i == _sel,
                    onTap: () => _tapStage(i),
                  ),
              ],
            ),
          ),
          LevelDock(
            env: env,
            color: c,
            title: s.f('vb.set', {'n': _sel + 1}),
            stars: tp.starsAt(_sel),
            locked: locked,
            onMode: _mode,
            labels: vbModeLabels(s, t),
            icons: vbModeIcons(t),
            targetText: s.f('gym.target', {'s': t.targetSec.toStringAsFixed(0)}),
          ),
        ],
      ),
    );
  }
}

extension on VocabItem {
  VocabStyle get style => vocabTrack(track).style;
}

// ======================= learn: flip cards =======================

/// v0.5.1 (निदेशक: "फ़्लैश कार्ड एकदम बेकार-सा, कोई इफ़ेक्ट नहीं, कोई म्यूज़िक नहीं"): असली 3D पलट (perspective),
/// "याद है" पर हरी / "फिर से" पर नारंगी चमक, रंग बदलती प्रगति-रेखा, "लगातार n" लड़ी, और शांत एकाग्रता-संगीत
/// (पन्ना खुलते ही, छोड़ते ही बंद; 🎵 बटन)।
class VbLearnPage extends StatefulWidget {
  const VbLearnPage({super.key, required this.env, required this.track, required this.level, this.debugFlipped = false, this.debugStreak = 0});
  final ArcadeEnv env;
  final VocabTrack track;
  final int level;
  final bool debugFlipped;
  final int debugStreak;
  @override
  State<VbLearnPage> createState() => _VbLearnPageState();
}

class _VbLearnPageState extends State<VbLearnPage> with TickerProviderStateMixin {
  ArcadeEnv get env => widget.env;
  late final List<VocabItem> _items = widget.track.level(widget.level);
  int _i = 0;
  late int _streak = widget.debugStreak;
  int _known = 0;
  late final StudyMusic _music = StudyMusic(env, MusicStyle.focus);
  late final AnimationController _flip = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: widget.debugFlipped ? 1 : 0);
  late final AnimationController _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  Color _glowColor = AC.green;

  bool get _flipped => _flip.value >= 0.5;

  @override
  void initState() {
    super.initState();
    _music.start();
  }

  @override
  void dispose() {
    _music.stop();
    _flip.dispose();
    _glow.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    env.sfx(Sfx.tap);
    if (env.reduceMotion) {
      _flip.value = _flipped ? 0 : 1;
      setState(() {});
    } else {
      _flipped ? _flip.reverse() : _flip.forward();
    }
  }

  void _next(bool known) {
    final it = _items[_i];
    if (!known) env.progress.reviewWrong('voc:${it.id}');
    env.sfx(known ? Sfx.correct : Sfx.tap);
    _glowColor = known ? AC.green : AC.orange;
    if (!env.reduceMotion) _glow.forward(from: 0);
    if (_i + 1 >= _items.length) {
      env.activities.add({'mode': 'learn', 'track': widget.track.id, 'level': widget.level});
      env.commit();
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _i++;
      if (known) {
        _known++;
        _streak++;
      } else {
        _streak = 0;
      }
      _flip.value = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final t = widget.track;
    final c = Plain.id(G.readable(Color(t.color)));
    final it = _items[_i];
    final spelling = t.style == VocabStyle.spelling;
    final front = spelling ? it.answer : it.prompt;
    return ArcadeScaffold(
      title: '${s.t('vbx.flash')} · ${s.f('vb.set', {'n': widget.level + 1})}',
      subtitle: t.name,
      accent: c,
      actions: [if (_music.available) MusicToggle(music: _music, onChanged: () => setState(() {}))],
      body: Padding(
        padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Flexible(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: QuestionBand(s.f('vbx.card', {'a': _i + 1, 'b': _items.length}), key: const ValueKey('flash_band'), size: 15, icon: Icons.style_rounded, still: true),
                  ),
                ),
                const SizedBox(width: 6),
                if (_streak >= 2) ...[
                  Flexible(flex: 2, child: Chip2(s.f('vbx.streak', {'n': _streak}), color: AC.orange, icon: Icons.local_fire_department_rounded)),
                  const SizedBox(width: 6),
                ],
                Flexible(flex: 2, child: Chip2(s.f('vbx.known', {'n': _known}), color: AC.green, icon: Icons.check_rounded)),
              ],
            ),
            const SizedBox(height: 8),
            Meter(value: (_i + (_flipped ? 1 : 0.5)) / _items.length, height: 7, graded: true),
            const SizedBox(height: 10),
            Expanded(
              child: OpGesture(
                key: const ValueKey('vb_flashcard'),
                behavior: HitTestBehavior.opaque,
                onTap: _toggleFlip,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_flip, _glow]),
                  builder: (_, _) {
                    final a = Curves.easeInOutCubic.transform(_flip.value) * math.pi;
                    final back = a > math.pi / 2;
                    final g = _glow.isAnimating ? (1 - _glow.value) : 0.0;
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0012)
                        ..rotateY(back ? a - math.pi : a),
                      child: _face(context, back: back, c: c, front: front, it: it, spelling: spelling, glow: g),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: PillButton(key: const ValueKey('vb_again'), label: s.t('vb.again'), icon: Icons.replay_rounded, color: AC.orange, dense: true, onTap: () => _next(false)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PillButton(key: const ValueKey('vb_known'), label: s.t('vb.known'), icon: Icons.check_rounded, color: AC.green, dense: true, onTap: () => _next(true)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _face(BuildContext context, {required bool back, required Color c, required String front, required VocabItem it, required bool spelling, required double glow}) {
    final s = env.s;
    final t = widget.track;
    final edge = glow > 0 ? Color.lerp(c, _glowColor, glow)! : c;
    return Container(
      key: ValueKey('vb_face_${back ? 'back' : 'front'}'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: 18, side: BorderSide(color: edge, width: 2 + glow * 2)),
        gradient: OpLinear(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: back ? [Color.lerp(AC.card, c, 0.32)!, Color.lerp(AC.card2, c, 0.12)!] : const [Duo(0xFF1B2246, 0xFFF4EBD3, 0xFFF3F6FA), AC.card2],
        ),
        shadows: [
          OpGlow(color: Color.lerp(c, AC.bg, 0.72)!, offset: const Offset(0, 7)),
          if (glow > 0) OpGlow(color: _glowColor.withValues(alpha: 0.55 * glow), blurRadius: 26, spreadRadius: 3),
        ],
      ),
      child: Stack(
        children: [
          // हल्का बड़ा चिह्न (कार्ड का "चेहरा")
          Positioned(
            right: -4,
            bottom: -18,
            child: Text(_glyphs[t.id] ?? '', style: numStyle(120, color: c.withValues(alpha: 0.07))),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!back) ...[
                Center(child: OpTag(t.name, fg: c)),
                const SizedBox(height: 16),
                Flexible(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 300),
                        child: Text(front, textAlign: TextAlign.center, style: h1.copyWith(fontSize: front.length > 30 ? 22 : 32)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.touch_app_rounded, color: c.withValues(alpha: 0.8), size: 18),
                    const SizedBox(width: 6),
                    Text(s.t('vb.flipHint'), style: tiny.copyWith(color: AC.muted)),
                  ],
                ),
              ] else ...[
                if (!spelling) Text(it.prompt, textAlign: TextAlign.center, style: body.copyWith(color: AC.muted)),
                const SizedBox(height: 6),
                Flexible(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 300),
                        child: Text(it.answer, textAlign: TextAlign.center, style: h1.copyWith(color: c, fontSize: it.answer.length > 26 ? 22 : 32)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: ShapeDecoration(shape: ChamferShape(cut: 8, side: BorderSide(color: c.withValues(alpha: 0.4))), color: AC.bg.withValues(alpha: 0.7)),
                  child: Text(it.note, textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis, style: body),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// ======================= practice: match pairs =======================

class VbPracticePage extends StatefulWidget {
  const VbPracticePage({super.key, required this.env, required this.track, required this.level, this.debugMatched = const {}, this.debugSelected});
  final ArcadeEnv env;
  final VocabTrack track;
  final int level;
  final Set<int> debugMatched;
  final int? debugSelected;
  @override
  State<VbPracticePage> createState() => _VbPracticePageState();
}

class _VbPracticePageState extends State<VbPracticePage> {
  ArcadeEnv get env => widget.env;
  late final List<List<VocabItem>> _boards = _makeBoards();
  int _b = 0;
  late List<int> _right = _shuffleRight();
  late final Set<int> _matched = {...widget.debugMatched};
  late int? _sel = widget.debugSelected;
  int? _bad;
  int _shake = 0;
  int _confetti = 0;
  final Set<String> _missed = {};
  final McqStats _stats = McqStats();
  bool _done = false;

  List<List<VocabItem>> _makeBoards() {
    final items = [...widget.track.level(widget.level)]..shuffle(env.rnd);
    final out = <List<VocabItem>>[];
    var rest = items;
    while (rest.isNotEmpty) {
      final b = matchBoard(rest, env.rnd, pairs: math.min(4, rest.length));
      if (b.isEmpty) break;
      out.add(b);
      rest = rest.where((i) => !b.contains(i)).toList();
    }
    return out;
  }

  List<int> _shuffleRight() => List.generate(_boards[_b].length, (i) => i)..shuffle(env.rnd);

  void _tapLeft(int i) {
    if (_matched.contains(i)) return;
    env.sfx(Sfx.tap);
    setState(() {
      _sel = i;
      _bad = null;
    });
  }

  void _tapRight(int j) {
    final sel = _sel;
    if (sel == null || _matched.contains(j)) return;
    final board = _boards[_b];
    if (sel == j) {
      final it = board[sel];
      final firstTry = !_missed.contains(it.id);
      _stats.total++;
      if (firstTry) {
        _stats.correct++;
        env.correct++;
        _stats.score += 20;
        env.progress.reviewCorrect('voc:${it.id}');
      }
      env.good();
      setState(() {
        _matched.add(j);
        _sel = null;
      });
      if (_matched.length == board.length) {
        _confetti++;
        env.sfx(Sfx.win);
        Future.delayed(const Duration(milliseconds: 900), () {
          if (!mounted) return;
          if (_b + 1 >= _boards.length) {
            env.score += _stats.score;
            env.activities.add({'mode': 'practice', 'track': widget.track.id, 'level': widget.level, 'correct': _stats.correct, 'total': _stats.total});
            env.commit();
            setState(() => _done = true);
          } else {
            setState(() {
              _b++;
              _matched.clear();
              _right = _shuffleRight();
            });
          }
        });
      }
    } else {
      final it = board[sel];
      if (_missed.add(it.id)) {
        env.wrong++;
        env.progress.reviewWrong('voc:${it.id}');
      }
      env.bad();
      setState(() {
        _bad = j;
        _shake++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final t = widget.track;
    final c = Plain.id(G.readable(Color(t.color)));
    if (t.style != VocabStyle.pairs) {
      // blank / spelling categories practise as untimed MCQs with the explanation
      return VbTestPage(env: env, track: t, level: widget.level, practice: true);
    }
    final board = _boards[_b];
    return ArcadeScaffold(
      title: '${s.t('vbx.match')} · ${s.f('vb.set', {'n': widget.level + 1})}',
      subtitle: t.name,
      accent: c,
      body: _done
          ? LevelResultView(
              env: env,
              outcome: null,
              stats: _stats,
              practice: true,
              onRetry: () => Navigator.of(context).maybePop(),
              onContinue: () => Navigator.of(context).maybePop(),
            )
          : Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // v0.5.1: बाकी MCQ जैसी सुनहरी पट्टी "बोर्ड 1 / 3", रंगीन खंड-पट्टी
                      Row(
                        children: [
                          Flexible(
                            child: QuestionBand(s.f('vbx.board', {'a': _b + 1, 'b': _boards.length}), key: const ValueKey('match_band'), size: 15, icon: Icons.extension_rounded, still: true),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(s.t('vb.matchHint'), maxLines: 2, overflow: TextOverflow.ellipsis, style: tiny.copyWith(color: AC.muted).pg),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          for (var k = 0; k < _boards.length; k++)
                            Expanded(
                              child: Container(
                                height: 6,
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                decoration: ShapeDecoration(
                                  shape: const SlantBorder(slant: 3),
                                  color: k < _b ? AC.green : (k == _b ? c : AC.line),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        // निदेशक: "मैचिंग के लिए पेपर-बोर्ड जैसा" — गहरे बोर्ड पर दो कॉलम
                        // v0.5.1: खाने कम ऊँचे (≤ 74dp) — पूरा बोर्ड ऊपर, बेवजह लंबे खाने नहीं
                        child: LayoutBuilder(
                          builder: (context, bc) {
                            final th = ((bc.maxHeight - 14) / board.length).clamp(52.0, 74.0);
                            return Align(
                              alignment: Alignment.topCenter,
                              child: OpCard(
                          key: const ValueKey('match_board'),
                          edge: c.withValues(alpha: 0.45),
                          cut: 14,
                          pad: const EdgeInsets.fromLTRB(10, 10, 10, 2),
                          fill: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(const Duo(0xFF151A33, 0xFFF4EBD3, 0xFFF3F6FA), c, 0.08)!, const Duo(0xFF0B0E1C, 0xFFFFFDF6, 0xFFFFFFFF)]),
                          child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (var i = 0; i < board.length; i++)
                                    SizedBox(
                                      height: th,
                                      child: Padding(
                                        padding: const EdgeInsets.only(bottom: 8),
                                        child: _pairTile(
                                          board[i].prompt,
                                          matched: _matched.contains(i),
                                          selected: _sel == i,
                                          color: c,
                                          onTap: () => _tapLeft(i),
                                          left: true,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Shake(
                                trigger: _shake,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (final j in _right)
                                      SizedBox(
                                        height: th,
                                        child: Padding(
                                          padding: const EdgeInsets.only(bottom: 8),
                                          child: _pairTile(board[j].answer, matched: _matched.contains(j), bad: _bad == j, color: c, onTap: () => _tapRight(j)),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned.fill(child: ConfettiBurst(trigger: _confetti)),
              ],
            ),
    );
  }

  Widget _pairTile(
    String text, {
    required bool matched,
    bool selected = false,
    bool bad = false,
    required Color color,
    required VoidCallback onTap,
    bool left = false,
  }) {
    final (bg, edge, fg) = matched
        ? (AC.greenBg, AC.green, AC.green)
        : bad
        ? (AC.redBg, AC.red, AC.redText)
        : selected
        ? (AC.yellowBg, AC.yellow, AC.yellow)
        : left
        ? (Color.lerp(AC.card, color, 0.12)!, color.withValues(alpha: 0.55), AC.text)
        : (AC.card, AC.line, AC.text);
    // v0.5.1: एक ही कटे-कोने का आकार (पहले गोल किनार + कटा भराव मिला-जुला), नीचे पतला रंगीन होंठ
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        customBorder: const ChamferShape(cut: 9),
        onTap: matched ? null : onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: Plain.h(48)),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            shape: ChamferShape(cut: 9, side: BorderSide(color: edge, width: selected || bad || matched ? 2 : 1.3)),
            color: bg,
            shadows: [OpGlow(color: opShade(edge, Colors.black, 0.55), offset: const Offset(0, 3))],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (matched)
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Icon(Icons.check_circle_rounded, color: AC.green, size: 18),
                ),
              Flexible(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: (text.length > 22 ? small.copyWith(color: fg, fontWeight: FontWeight.w700) : h3.copyWith(color: fg)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ======================= test (and MCQ practice) =======================

class VbTestPage extends StatefulWidget {
  const VbTestPage({super.key, required this.env, required this.track, required this.level, this.items, this.practice = false, this.debugAnswered});
  final ArcadeEnv env;
  final VocabTrack track;

  /// Set index (−1 for a review round).
  final int level;
  final List<VocabItem>? items;
  final bool practice;
  final int? debugAnswered;
  @override
  State<VbTestPage> createState() => _VbTestPageState();
}

class _VbTestPageState extends State<VbTestPage> {
  ArcadeEnv get env => widget.env;

  /// v0.5.1: MCQ-परीक्षा में तेज़ लूप, आराम-अभ्यास में शांत (पन्ना छोड़ते ही बंद)
  late final StudyMusic _music = StudyMusic(env, widget.practice ? MusicStyle.focus : MusicStyle.race);

  @override
  void initState() {
    super.initState();
    _music.start();
  }

  @override
  void dispose() {
    _music.stop();
    super.dispose();
  }

  late final List<McqItem> _items = _build();
  McqStats? _stats;
  LevelOutcome? _outcome;

  McqItem _mcq(VocabItem it, {bool review = false}) {
    final opts = it.options(env.rnd);
    return McqItem(
      prompt: it.prompt,
      ask: widget.track.ask(env.lang),
      options: opts,
      answer: opts.indexOf(it.answer),
      explain: it.note,
      reviewKey: 'voc:${it.id}',
      isReview: review,
    );
  }

  List<McqItem> _build() {
    if (widget.items != null) return [for (final i in widget.items!) _mcq(i, review: true)];
    final due = [for (final e in env.progress.due('voc:${widget.track.id}_').take(2)) ?vocabItem(e.key.substring(4))];
    final set = [...widget.track.level(widget.level)]..shuffle(env.rnd);
    return [for (final i in due) _mcq(i, review: true), for (final i in set.where((x) => !due.contains(x))) _mcq(i)];
  }

  void _done(McqStats st) {
    env.score += st.score;
    final t = widget.track;
    if (!widget.practice && widget.level >= 0) {
      _outcome = LevelRules.applyTest(
        env.progress.track(t.progressId),
        level: widget.level,
        levelCount: t.levelCount,
        correct: st.correct,
        total: st.total,
        totalMs: st.totalMs,
        targetSec: t.targetSec,
        score: st.score,
      );
      if (_outcome!.passed) env.sfx(Sfx.win);
      env.checkMission(testFinished: true);
    }
    env.activities.add({'mode': widget.practice ? 'practice' : 'test', 'track': t.id, 'level': widget.level, 'correct': st.correct, 'total': st.total});
    env.commit();
    setState(() => _stats = st);
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final t = widget.track;
    final c = Plain.id(G.readable(Color(t.color)));
    return ArcadeScaffold(
      title: '${s.t(widget.practice ? 'vbx.practiceMcq' : 'vbx.mcq')}${widget.level >= 0 ? ' · ${s.f('vb.set', {'n': widget.level + 1})}' : ''}',
      subtitle: t.name,
      accent: c,
      actions: [
        if (_music.available) MusicToggle(music: _music, onChanged: () => setState(() {})),
        SoundButton(on: env.soundOn, onToggle: () => setState(env.toggleSound), labelOn: s.t('sound.on'), labelOff: s.t('sound.off')),
      ],
      body: _stats == null
          ? McqRunner(
              env: env,
              items: _items,
              mode: widget.practice ? McqMode.practice : McqMode.test,
              targetSec: t.targetSec,
              accent: c,
              onDone: _done,
              debugAnswered: widget.debugAnswered,
            )
          : LevelResultView(
              env: env,
              outcome: _outcome,
              stats: _stats!,
              targetSec: widget.practice ? null : t.targetSec,
              practice: widget.practice,
              onRetry: () => Navigator.of(context).maybePop(),
              onContinue: () => Navigator.of(context).maybePop(),
            ),
    );
  }
}
