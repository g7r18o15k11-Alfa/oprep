import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../audio/sfx_synth.dart';
import '../core/catalog.dart';
import '../core/progress.dart';
import '../ui/common.dart';
import '../ui/confetti.dart';
import '../ui/env.dart';
import '../ui/learning.dart';
import '../ui/shell.dart';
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
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AC.card2,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AC.line),
            ),
            child: Row(
              children: [
                for (final l in ['en', 'hi'])
                  Expanded(
                    child: Material(
                      color: _lang == l ? _vbColor : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _lang = l),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 46),
                          alignment: Alignment.center,
                          child: Text(l == 'en' ? 'English' : 'हिंदी', style: h3.copyWith(color: _lang == l ? AC.bg : AC.text)),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (!kVocabReviewed) Chip2(s.t('vb.unreviewed'), color: AC.yellow, icon: Icons.info_outline_rounded),
          const SizedBox(height: 8),
          for (final t in tracks)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _TrackCard(env: env, track: t, onTap: () => _open(t)),
            ),
        ],
      ),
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
    final c = Color(track.color);
    final weak = env.progress.weak('voc:${track.id}_').length;
    final mission = env.missionTask?.trackId == track.id;
    return Material(
      color: AC.card,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: mission ? AC.lime : c.withValues(alpha: 0.45), width: mission ? 2 : 1.3),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(center: const Alignment(-0.3, -0.4), colors: [Color.lerp(c, Colors.white, 0.25)!, c]),
                  boxShadow: [BoxShadow(color: Color.lerp(c, AC.bg, 0.6)!, offset: const Offset(0, 4))],
                ),
                child: FittedBox(
                  child: Padding(
                    padding: const EdgeInsets.all(9),
                    child: Text(
                      _glyphs[track.id]!,
                      style: numStyle(22, color: AC.bg, weight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (mission) Chip2(s.t('mission.chip'), color: AC.lime),
                    Text(track.title(env.lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: h3),
                    const SizedBox(height: 2),
                    Text(
                      '${s.f('vb.items', {'n': track.items.length})} · ${s.t('gym.levelsDone')} ${tp.levelsDone()}/${track.levelCount}${weak > 0 ? ' · ${s.t('gym.weak')} $weak' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tiny.copyWith(color: AC.muted),
                    ),
                    const SizedBox(height: 5),
                    Meter(value: tp.levelsDone() / track.levelCount, color: c, height: 6),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Column(
                children: [
                  const Icon(Icons.star_rounded, color: AC.gold, size: 18),
                  Text('${tp.totalStars}', style: numStyle(13, color: AC.gold)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ======================= track: sets ladder =======================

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
    final c = Color(t.color);
    final weak = env.progress.weak('voc:${t.id}_');
    final locked = _sel > tp.unlocked;
    return ArcadeScaffold(
      title: t.title(env.lang),
      subtitle: '${s.t('gym.levelsDone')} ${tp.levelsDone()}/${t.levelCount}${tp.questions == 0 ? '' : ' · ${s.t('gym.acc')} ${(tp.accuracy * 100).round()}%'}',
      accent: c,
      body: Column(
        children: [
          Expanded(
            child: WindingPath(
              rowHeight: 84,
              header: weak.isEmpty
                  ? null
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                      child: GhostButton(label: '${s.t('vb.review')} · ${weak.length}', icon: Icons.replay_rounded, color: AC.orange, onTap: _review),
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
              border: Border(top: BorderSide(color: c, width: 2)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(s.f('vb.set', {'n': _sel + 1}), style: h3)),
                    StarRow(tp.starsAt(_sel)),
                  ],
                ),
                const SizedBox(height: 10),
                if (locked)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      s.t('gym.locked'),
                      textAlign: TextAlign.center,
                      style: body.copyWith(color: AC.muted),
                    ),
                  )
                else
                  ModeButtons(env: env, onMode: _mode, targetText: s.f('gym.target', {'s': t.targetSec.toStringAsFixed(0)})),
              ],
            ),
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

class VbLearnPage extends StatefulWidget {
  const VbLearnPage({super.key, required this.env, required this.track, required this.level, this.debugFlipped = false});
  final ArcadeEnv env;
  final VocabTrack track;
  final int level;
  final bool debugFlipped;
  @override
  State<VbLearnPage> createState() => _VbLearnPageState();
}

class _VbLearnPageState extends State<VbLearnPage> {
  ArcadeEnv get env => widget.env;
  late final List<VocabItem> _items = widget.track.level(widget.level);
  int _i = 0;
  late bool _flip = widget.debugFlipped;

  void _next(bool known) {
    final it = _items[_i];
    if (!known) env.progress.reviewWrong('voc:${it.id}');
    env.sfx(known ? Sfx.correct : Sfx.tap);
    if (_i + 1 >= _items.length) {
      env.activities.add({'mode': 'learn', 'track': widget.track.id, 'level': widget.level});
      env.commit();
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _i++;
      _flip = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final t = widget.track;
    final c = Color(t.color);
    final it = _items[_i];
    final spelling = t.style == VocabStyle.spelling;
    final front = spelling ? it.answer : it.prompt;
    return ArcadeScaffold(
      title: '${s.t('vb.learn')} · ${s.f('vb.set', {'n': widget.level + 1})}',
      subtitle: t.title(env.lang),
      accent: c,
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(
          children: [
            Row(
              children: [
                Text('${_i + 1} / ${_items.length}', style: small.copyWith(fontWeight: FontWeight.w700)),
                const Spacer(),
                Text(s.t('vb.flipHint'), style: tiny),
              ],
            ),
            const SizedBox(height: 6),
            Meter(value: (_i + 1) / _items.length, color: c, height: 6),
            const SizedBox(height: 12),
            Expanded(
              child: GestureDetector(
                onTap: () {
                  env.sfx(Sfx.tap);
                  setState(() => _flip = !_flip);
                },
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  transitionBuilder: (child, a) => AnimatedBuilder(
                    animation: a,
                    child: child,
                    builder: (_, ch) => Transform(alignment: Alignment.center, transform: Matrix4.identity()..rotateY((1 - a.value) * math.pi / 2), child: ch),
                  ),
                  child: Container(
                    key: ValueKey('$_i$_flip'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: _flip ? [Color.lerp(c, AC.bg, 0.25)!, Color.lerp(c, AC.bg, 0.6)!] : [AC.card, AC.card2],
                      ),
                      border: Border.all(color: c, width: 2),
                      boxShadow: [BoxShadow(color: Color.lerp(c, AC.bg, 0.7)!, offset: const Offset(0, 8))],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (!_flip) ...[
                          Text(
                            t.title(env.lang),
                            style: small.copyWith(color: c, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            front,
                            textAlign: TextAlign.center,
                            style: h1.copyWith(fontSize: front.length > 30 ? 22 : 32),
                          ),
                          const SizedBox(height: 18),
                          Icon(Icons.touch_app_rounded, color: c.withValues(alpha: 0.7), size: 30),
                        ] else ...[
                          if (!spelling)
                            Text(
                              it.prompt,
                              textAlign: TextAlign.center,
                              style: body.copyWith(color: AC.bg.withValues(alpha: 0.8)),
                            ),
                          const SizedBox(height: 8),
                          Text(
                            it.answer,
                            textAlign: TextAlign.center,
                            style: h1.copyWith(color: AC.bg, fontSize: it.answer.length > 26 ? 22 : 32),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: AC.bg.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(16)),
                            child: Text(it.note, textAlign: TextAlign.center, style: body),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: PillButton(label: s.t('vb.again'), icon: Icons.replay_rounded, color: AC.orange, dense: true, onTap: () => _next(false)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PillButton(label: s.t('vb.known'), icon: Icons.check_rounded, color: AC.green, dense: true, onTap: () => _next(true)),
                ),
              ],
            ),
          ],
        ),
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
    final c = Color(t.color);
    if (t.style != VocabStyle.pairs) {
      // blank / spelling categories practise as untimed MCQs with the explanation
      return VbTestPage(env: env, track: t, level: widget.level, practice: true);
    }
    final board = _boards[_b];
    return ArcadeScaffold(
      title: '${s.t('vb.match')} · ${s.f('vb.set', {'n': widget.level + 1})}',
      subtitle: t.title(env.lang),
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
                      Text(s.t('vb.matchHint'), textAlign: TextAlign.center, style: small),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          for (var k = 0; k < _boards.length; k++)
                            Expanded(
                              child: Container(
                                height: 6,
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                decoration: BoxDecoration(
                                  color: k < _b ? c : (k == _b ? c.withValues(alpha: 0.5) : AC.line),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                children: [
                                  for (var i = 0; i < board.length; i++)
                                    Expanded(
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
                                  children: [
                                    for (final j in _right)
                                      Expanded(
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
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: matched ? null : onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border(
              top: BorderSide(color: edge, width: 1.5),
              left: BorderSide(color: edge, width: 1.5),
              right: BorderSide(color: edge, width: 1.5),
              bottom: BorderSide(color: edge, width: 4),
            ),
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
    final c = Color(t.color);
    return ArcadeScaffold(
      title: '${s.t(widget.practice ? 'vb.practice' : 'vb.test')}${widget.level >= 0 ? ' · ${s.f('vb.set', {'n': widget.level + 1})}' : ''}',
      subtitle: t.title(env.lang),
      accent: c,
      actions: [SoundButton(on: env.soundOn, onToggle: () => setState(env.toggleSound), labelOn: s.t('sound.on'), labelOff: s.t('sound.off'))],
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
