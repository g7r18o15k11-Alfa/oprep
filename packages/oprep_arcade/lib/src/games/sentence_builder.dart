import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../audio/sfx_synth.dart';
import '../core/catalog.dart';
import '../core/progress.dart';
import '../sentences/sentence_data.dart';
import '../sentences/sentence_logic.dart';
import '../strings.dart';
import '../ui/common.dart';
import '../ui/confetti.dart';
import '../ui/env.dart';
import '../ui/learning.dart';
import '../ui/shell.dart';

import '../ui/theme.dart';

/// v0.3.2 (director): English grammar game — titles, labels and in-game instructions always in English.
const en = ArcadeStrings('en');

const _sbColor = AC.blue;
const _sentTrack = 'sent';

SentenceItem? _sentenceById(String id) {
  for (final t in kGrammarTopics) {
    for (final s in t.sentences) {
      if (s.id == id) return s;
    }
  }
  return null;
}

/// वाक्य बनाओ / Sentence Builder.
class SentenceBuilderScreen extends StatelessWidget {
  const SentenceBuilderScreen({super.key, required this.env});
  final ArcadeEnv env;
  @override
  Widget build(BuildContext context) => GameShell(
    env: env,
    child: SbHome(env: env),
  );
}

class SbHome extends StatefulWidget {
  const SbHome({super.key, required this.env});
  final ArcadeEnv env;
  @override
  State<SbHome> createState() => _SbHomeState();
}

class _SbHomeState extends State<SbHome> {
  ArcadeEnv get env => widget.env;
  late int _sel = () {
    if (env.missionTask?.gameId == ArcadeGames.sentenceBuilder) return env.missionTask!.level.clamp(0, kGrammarTopics.length - 1);
    return (env.progress.peek(_sentTrack)?.unlocked ?? 0).clamp(0, kGrammarTopics.length - 1);
  }();

  Future<void> _mode(ArcadePlayMode m) async {
    final ok = await env.charge(m);
    if (!ok || !mounted) return;
    final topic = kGrammarTopics[_sel];
    final page = switch (m) {
      ArcadePlayMode.learn => SbLearnPage(env: env, topic: topic),
      _ => SbPlayPage(env: env, level: _sel, timed: m == ArcadePlayMode.test),
    };
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) setState(() {});
  }

  Future<void> _review() async {
    final ok = await env.charge(ArcadePlayMode.practice);
    if (!ok || !mounted) return;
    final items = [for (final e in env.progress.weak('sent:').take(8)) ?_sentenceById(e.key.substring(5))];
    if (items.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SbPlayPage(env: env, level: null, timed: false, items: items),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final tp = env.progress.peek(_sentTrack) ?? TrackProgress();
    final weak = env.progress.weak('sent:');
    final locked = _sel > tp.unlocked;
    return ArcadeScaffold(
      title: s.t('g.sentence_builder'),
      subtitle: s.t('sb.levels'),
      accent: _sbColor,
      actions: [SoundButton(on: env.soundOn, onToggle: () => setState(env.toggleSound), labelOn: s.t('sound.on'), labelOff: s.t('sound.off'))],
      body: Column(
        children: [
          Expanded(
            child: WindingPath(
              rowHeight: 86,
              header: Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                child: Material(
                  color: AC.orangeBg,
                  shape: const ChamferShape(cut: 10),
                  child: InkWell(
                    customBorder: const ChamferShape(cut: 10),
                    onTap: weak.isEmpty ? null : _review,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 52),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: AC.orange.withValues(alpha: 0.5))), ),
                      child: Row(
                        children: [
                          const Icon(Icons.replay_circle_filled_rounded, color: AC.orange),
                          const SizedBox(width: 8),
                          Expanded(child: Text(weak.isEmpty ? s.t('sb.reviewEmpty') : '${s.t('sb.review')} · ${weak.length}', style: body)),
                          if (weak.isNotEmpty) const Icon(Icons.chevron_right_rounded, color: AC.muted),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              nodes: [
                for (var i = 0; i < kGrammarTopics.length; i++)
                  PathNode(
                    color: [_sbColor, AC.teal, AC.purple, AC.lime, AC.yellow, AC.orange, AC.pink, AC.red, AC.green, AC.gold][i],
                    glyph: '${i + 1}',
                    title: kGrammarTopics[i].title(env.lang),
                    // नाम अंग्रेज़ी में (निदेशक), नीचे हिंदी अर्थ — कोष्ठक के उदाहरण बिना, ताकि कटे नहीं
                    // (समीक्षा 06: "Present Simple" दो बार और "Modals (can / should / …" कटा था)
                    subtitle: env.lang == 'en'
                        ? s.f('sb.count', {'n': kGrammarTopics[i].sentences.length})
                        : '${kGrammarTopics[i].titleHi.replaceAll(RegExp(r'\s*\(.*\)\s*'), '').trim()} · ${s.f('sb.count', {'n': kGrammarTopics[i].sentences.length})}',
                    stars: tp.starsAt(i),
                    locked: i > tp.unlocked,
                    current: i == _sel,
                    badge: env.missionTask?.gameId == ArcadeGames.sentenceBuilder && env.missionTask!.level == i ? s.t('mission.chip') : null,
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
            decoration: const BoxDecoration(
              color: AC.card,
              borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
              border: Border(top: BorderSide(color: _sbColor, width: 2)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(kGrammarTopics[_sel].title(env.lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: h3),
                    ),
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
                  ModeButtons(env: env, onMode: _mode, targetText: s.t('gym.targetAcc')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ======================= learn card =======================

class SbLearnPage extends StatelessWidget {
  const SbLearnPage({super.key, required this.env, required this.topic});
  final ArcadeEnv env;
  final GrammarTopic topic;

  String? _hindiFor(List<(String, int)> ex) {
    final text = ex.map((e) => e.$1).join(' ').toLowerCase();
    for (final s in topic.sentences) {
      if (s.text.toLowerCase().startsWith(text)) return s.hi;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    return ArcadeScaffold(
      title: '${en.t('sb.learn')} · ${topic.title(env.lang)}',
      // समीक्षा 10: शीर्षक में अंग्रेज़ी नाम है ही — नीचे वही दोबारा ("Present Simple" दो बार) नहीं; हिंदी में उसका हिंदी नाम
      subtitle: env.lang == 'en' ? null : topic.titleHi.replaceAll(RegExp(r'\s*\(.*\)\s*'), '').trim(),
      accent: _sbColor,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
              children: [
                Text(
                  en.t('sb.structure'),
                  style: small.copyWith(color: AC.muted, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  runSpacing: 6,
                  children: [
                    for (var i = 0; i < topic.parts.length; i++) ...[
                      if (i > 0) Text('+', style: numStyle(18, color: AC.faint)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: Color(topic.parts[i].color), width: 1.6)), color: Color(topic.parts[i].color).withValues(alpha: 0.16)),
                        child: Text(
                          topic.parts[i].en,
                          style: small.copyWith(color: Color(topic.parts[i].color), fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                Panel(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.lightbulb_rounded, color: AC.yellow, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(topic.explain(env.lang), style: body.copyWith(height: 1.5)),
                            if (topic.explainNote(env.lang) != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                topic.explainNote(env.lang)!,
                                key: const ValueKey('sb_note_hi'),
                                style: small.copyWith(color: AC.muted, height: 1.4),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  en.t('sb.examples'),
                  style: small.copyWith(color: AC.muted, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                for (final ex in topic.examples)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final (w, p) in ex)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: p < 0 ? AC.card2 : Color(topic.parts[p].color).withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(9),
                                    border: Border(bottom: BorderSide(color: p < 0 ? AC.line : Color(topic.parts[p].color), width: 3)),
                                  ),
                                  child: Text(w, style: h3.copyWith(color: p < 0 ? AC.text : Color(topic.parts[p].color))),
                                ),
                            ],
                          ),
                          if (_hindiFor(ex) case final hi?)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(hi, style: body.copyWith(color: AC.muted)),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
            child: PillButton(
              label: s.t('btn.done'),
              icon: Icons.check_rounded,
              onTap: () {
                env.activities.add({'mode': 'learn', 'topic': topic.id});
                Navigator.of(context).maybePop();
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ======================= play (relaxed / timed) =======================

class SbPlayPage extends StatefulWidget {
  const SbPlayPage({
    super.key,
    required this.env,
    required this.level,
    required this.timed,
    this.items,
    this.count = 8,
    this.debugPlaced,
    this.debugWrong = false,
    this.debugCorrect = false,
    this.debugFallT,
  });
  final ArcadeEnv env;

  /// Topic index (null for a review round).
  final int? level;
  final bool timed;
  final List<SentenceItem>? items;
  final int count;

  /// Goldens: tiles already placed (by tile order index), and a forced feedback state.
  final List<int>? debugPlaced;
  final bool debugWrong;
  final bool debugCorrect;
  final double? debugFallT;
  @override
  State<SbPlayPage> createState() => _SbPlayPageState();
}

enum _Fb { none, correct, wrong, reveal }

class _SbPlayPageState extends State<SbPlayPage> with TickerProviderStateMixin {
  ArcadeEnv get env => widget.env;
  late final List<SentenceItem> _items = widget.items ?? _pick();
  int _i = 0;
  late SentencePuzzle _p;
  late List<String> _tiles; // shuffled tokens
  final List<int> _answer = [];
  _Fb _fb = _Fb.none;
  int _wrongAt = -1;
  int _shake = 0;
  int _confetti = 0;
  int _tries = 0;
  bool _meaning = false;
  final McqStats _stats = McqStats();
  LevelOutcome? _outcome;
  bool _finished = false;
  late final AnimationController _fall = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve);
  // Timers must keep real time even when the system asks for reduced motion.
  late final AnimationController _clock = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve);
  Timer? _next;
  final Stopwatch _sw = Stopwatch();

  List<SentenceItem> _pick() {
    final topic = kGrammarTopics[widget.level!];
    final due = [for (final e in env.progress.due('sent:${topic.id}')) ?_sentenceById(e.key.substring(5))].take(2).toList();
    final rest = [...topic.sentences]..shuffle(env.rnd);
    return [...due, ...rest.where((s) => !due.contains(s))].take(widget.count).toList();
  }

  @override
  void initState() {
    super.initState();
    _load();
    if (widget.debugPlaced != null) _answer.addAll(widget.debugPlaced!);
    if (widget.debugWrong) {
      _fb = _Fb.wrong;
      _wrongAt = _p.firstWrong([for (final k in _answer) _tiles[k]]);
    }
    if (widget.debugCorrect) {
      _answer
        ..clear()
        ..addAll(_canonicalOrder());
      _fb = _Fb.correct;
      _meaning = true;
    }
    _clock.addStatusListener((st) {
      if (st == AnimationStatus.completed && _fb == _Fb.none) _timeUp();
    });
  }

  List<int> _canonicalOrder() {
    final used = <int>{};
    return [
      for (final w in _p.tiles)
        () {
          final k = List.generate(_tiles.length, (i) => i).firstWhere((i) => !used.contains(i) && _tiles[i] == w);
          used.add(k);
          return k;
        }(),
    ];
  }

  void _load() {
    _p = SentencePuzzle(_items[_i]);
    _tiles = _p.shuffled(env.rnd);
    _answer.clear();
    _fb = _Fb.none;
    _wrongAt = -1;
    _tries = 0;
    _meaning = false;
    _sw
      ..reset()
      ..start();
    if (widget.timed) {
      final n = _tiles.length;
      _fall.duration = Duration(milliseconds: (n * 350 + 1600));
      if (widget.debugFallT != null) {
        _fall.value = widget.debugFallT!;
      } else {
        _fall.forward(from: 0);
      }
      _clock.duration = Duration(seconds: 8 + 3 * n);
      if (widget.debugFallT == null) _clock.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _next?.cancel();
    _fall.dispose();
    _clock.dispose();
    super.dispose();
  }

  String get _key => 'sent:${_items[_i].id}';

  void _place(int k) {
    if (_fb == _Fb.correct || _fb == _Fb.reveal || _answer.contains(k)) return;
    env.sfx(Sfx.tap);
    setState(() {
      _answer.add(k);
      if (_fb == _Fb.wrong) {
        _fb = _Fb.none;
        _wrongAt = -1;
      }
    });
    if (_answer.length == _tiles.length) _check();
  }

  void _unplace(int pos) {
    if (_fb == _Fb.correct || _fb == _Fb.reveal) return;
    setState(() {
      _answer.removeAt(pos);
      _fb = _Fb.none;
      _wrongAt = -1;
    });
  }

  void _move(int from, int to) {
    if (_fb == _Fb.correct || _fb == _Fb.reveal || from == to) return;
    setState(() {
      final k = _answer.removeAt(from);
      _answer.insert(to.clamp(0, _answer.length), k);
      _fb = _Fb.none;
      _wrongAt = -1;
    });
    if (_answer.length == _tiles.length) _check();
  }

  void _check() {
    final words = [for (final k in _answer) _tiles[k]];
    if (_p.isAccepted(words)) {
      _sw.stop();
      _clock.stop();
      final firstTry = _tries == 0;
      _record(firstTry);
      env.sfx(Sfx.clap);
      env.good();
      setState(() {
        _fb = _Fb.correct;
        _meaning = true;
        _confetti++;
      });
      if (widget.timed) _next = Timer(const Duration(milliseconds: 1800), _advance);
    } else {
      _tries++;
      env.bad();
      final wrongAt = _p.firstWrong(words);
      if (widget.timed) {
        // test: one attempt per sentence
        _sw.stop();
        _clock.stop();
        _record(false);
        setState(() {
          _fb = _Fb.reveal;
          _wrongAt = wrongAt;
          _shake++;
        });
        _next = Timer(const Duration(milliseconds: 2400), _advance);
      } else {
        if (_tries == 1) env.progress.reviewWrong(_key);
        setState(() {
          _fb = _tries >= 3 ? _Fb.reveal : _Fb.wrong;
          _wrongAt = wrongAt;
          _shake++;
        });
        if (_tries >= 3) _record(false, already: true);
      }
    }
  }

  void _record(bool ok, {bool already = false}) {
    _stats
      ..total += 1
      ..totalMs += _sw.elapsedMilliseconds;
    if (ok) {
      _stats.correct++;
      _stats.score += 100 + (widget.timed ? math.max(0, ((_clock.duration!.inMilliseconds * (1 - _clock.value)) / 1000).round() * 5) : 0);
      env.correct++;
      env.progress.reviewCorrect(_key);
    } else {
      env.wrong++;
      if (!already) env.progress.reviewWrong(_key);
    }
  }

  void _timeUp() {
    if (_fb != _Fb.none && _fb != _Fb.wrong) return;
    env.bad();
    _sw.stop();
    _record(false);
    setState(() => _fb = _Fb.reveal);
    _next = Timer(const Duration(milliseconds: 2400), _advance);
  }

  void _advance() {
    _next?.cancel();
    if (!mounted) return;
    if (_i + 1 >= _items.length) {
      _finish();
      return;
    }
    setState(() {
      _i++;
      _load();
    });
  }

  void _finish() {
    env.score += _stats.score;
    if (widget.timed && widget.level != null) {
      _outcome = LevelRules.applyTest(
        env.progress.track(_sentTrack),
        level: widget.level!,
        levelCount: kGrammarTopics.length,
        correct: _stats.correct,
        total: _stats.total,
        totalMs: _stats.totalMs,
        score: _stats.score,
      );
      if (_outcome!.passed) env.sfx(Sfx.win);
      env.checkMission(testFinished: true);
    }
    env.activities.add({
      'mode': widget.timed ? 'test' : 'practice',
      'topic': widget.level == null ? 'review' : kGrammarTopics[widget.level!].id,
      'correct': _stats.correct,
      'total': _stats.total,
    });
    env.commit();
    setState(() => _finished = true);
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final title = widget.level == null ? en.t('sb.review') : kGrammarTopics[widget.level!].title(env.lang);
    return ArcadeScaffold(
      title: title,
      subtitle: s.t(widget.timed ? 'sb.timed' : 'sb.practice'),
      accent: _sbColor,
      actions: [SoundButton(on: env.soundOn, onToggle: () => setState(env.toggleSound), labelOn: s.t('sound.on'), labelOff: s.t('sound.off'))],
      body: _finished
          ? LevelResultView(
              env: env,
              outcome: _outcome,
              stats: _stats,
              practice: !widget.timed,
              onRetry: () => Navigator.of(context).maybePop(),
              onContinue: () => Navigator.of(context).maybePop(),
            )
          : Stack(
              children: [
                // confetti behind the cards, so the Hindi meaning stays readable
                Positioned.fill(
                  child: ConfettiBurst(trigger: _confetti, staticT: widget.debugCorrect ? 0.45 : null),
                ),
                Padding(padding: const EdgeInsets.fromLTRB(14, 2, 14, 12), child: _board()),
              ],
            ),
    );
  }

  Widget _board() {
    final s = env.s;
    final item = _items[_i];
    final words = [for (final k in _answer) _tiles[k]];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(s.f('sb.sentenceOf', {'a': _i + 1, 'b': _items.length}), style: small.copyWith(fontWeight: FontWeight.w700)),
            const Spacer(),
            if (!_meaning && _fb == _Fb.none || _fb == _Fb.wrong)
              GestureDetector(
                onTap: () => setState(() => _meaning = true),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  alignment: Alignment.center,
                  child: Chip2(en.t('sb.showMeaning'), color: AC.yellow, icon: Icons.translate_rounded),
                ),
              ),
          ],
        ),
        if (widget.timed)
          AnimatedBuilder(
            animation: _clock,
            builder: (_, _) => Meter(value: 1 - _clock.value, color: _clock.value < 0.7 ? _sbColor : AC.orange, height: 8),
          )
        else
          Meter(value: _i / _items.length, color: _sbColor.withValues(alpha: 0.6), height: 8, graded: true),
        const SizedBox(height: 8),
        if (_meaning && _fb != _Fb.correct)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              '${en.t('sb.meaning')}: ${item.hi}',
              textAlign: TextAlign.center,
              style: body.copyWith(color: AC.yellow),
            ),
          ),
        // ---- answer area ----
        Shake(
          trigger: _shake,
          child: Container(
            constraints: const BoxConstraints(minHeight: 120),
            padding: const EdgeInsets.all(10),
            decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(
                color: switch (_fb) {
                  _Fb.correct => AC.green,
                  _Fb.wrong || _Fb.reveal => AC.red,
                  _ => _sbColor.withValues(alpha: 0.5),
                },
                width: 2,
              )), color: _fb == _Fb.correct ? AC.greenBg : AC.card),
            child: _answer.isEmpty
                ? Center(
                    child: Text(en.t('sb.build'), style: small.copyWith(color: AC.faint)),
                  )
                : Wrap(spacing: 6, runSpacing: 8, children: [for (var pos = 0; pos < _answer.length; pos++) _answerTile(pos, words)]),
          ),
        ),
        const SizedBox(height: 8),
        _feedback(),
        const SizedBox(height: 6),
        // ---- pool ----
        Expanded(child: _fb == _Fb.correct ? const SizedBox.shrink() : (widget.timed ? _fallingPool() : _relaxedPool())),
        if (!widget.timed && (_fb == _Fb.none || _fb == _Fb.wrong) && _answer.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: GhostButton(label: s.t('sb.clear'), icon: Icons.backspace_outlined, onTap: () => setState(_answer.clear)),
          ),
        if (_fb == _Fb.correct && !widget.timed || _fb == _Fb.reveal && !widget.timed)
          PillButton(label: s.t('btn.next'), icon: Icons.arrow_forward_rounded, onTap: _advance),
      ],
    );
  }

  Widget _feedback() {
    final s = env.s;
    final item = _items[_i];
    switch (_fb) {
      case _Fb.correct:
        final words = [for (final k in _answer) _tiles[k]];
        final alt = words.join(' ') != _p.tiles.join(' ');
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: AC.green.withValues(alpha: 0.6))), color: AC.greenBg),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.celebration_rounded, color: AC.green),
                  const SizedBox(width: 6),
                  Text(en.t('sb.correct'), style: h3.copyWith(color: AC.green)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                item.hi,
                textAlign: TextAlign.center,
                style: h2.copyWith(color: AC.text),
              ),
              if (alt)
                Text(
                  s.f('sb.alsoOk', {'s': _p.answerText}),
                  textAlign: TextAlign.center,
                  style: tiny.copyWith(color: AC.green),
                ),
            ],
          ),
        );
      case _Fb.wrong:
        return Text(
          en.t('sb.wrong'),
          textAlign: TextAlign.center,
          style: body.copyWith(color: AC.redText),
        );
      case _Fb.reveal:
        return Column(
          children: [
            Text(
              s.f('sb.answer', {'s': _p.answerText}),
              textAlign: TextAlign.center,
              style: body.copyWith(color: AC.text, fontWeight: FontWeight.w800),
            ),
            Text(item.hi, textAlign: TextAlign.center, style: small),
          ],
        );
      case _Fb.none:
        return Text(widget.timed ? en.t('sb.tapWords') : en.t('sb.dragHint'), textAlign: TextAlign.center, style: tiny);
    }
  }

  Widget _tileBox(String text, {Color color = AC.text, Color bg = AC.card2, Color edge = AC.line, bool big = false}) => Container(
    constraints: const BoxConstraints(minHeight: 46, minWidth: 46),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      border: Border(
        top: BorderSide(color: edge, width: 1.2),
        left: BorderSide(color: edge, width: 1.2),
        right: BorderSide(color: edge, width: 1.2),
        bottom: BorderSide(color: edge, width: 4),
      ),
    ),
    child: Center(
      widthFactor: 1,
      child: Text(text, style: (big ? h2 : h3).copyWith(color: color)),
    ),
  );

  Widget _answerTile(int pos, List<String> words) {
    final last = pos == _answer.length - 1 && _answer.length == _tiles.length;
    var text = words[pos];
    if (pos == 0) text = text[0].toUpperCase() + text.substring(1);
    if (last) text = '$text${_p.punct}';
    final wrong = (_fb == _Fb.wrong || _fb == _Fb.reveal) && pos == _wrongAt;
    final done = _fb == _Fb.correct;
    final box = _tileBox(
      text,
      color: wrong ? AC.redText : (done ? AC.green : AC.text),
      bg: wrong ? AC.redBg : (done ? AC.greenBg : AC.blueBg),
      edge: wrong ? AC.red : (done ? AC.green : _sbColor),
    );
    if (widget.timed || done) return GestureDetector(onTap: () => _unplace(pos), child: box);
    return DragTarget<int>(
      onWillAcceptWithDetails: (d) => d.data != pos,
      onAcceptWithDetails: (d) => _move(d.data, pos),
      builder: (_, cand, _) => Draggable<int>(
        data: pos,
        feedback: Material(
          color: Colors.transparent,
          child: Opacity(opacity: 0.9, child: box),
        ),
        childWhenDragging: Opacity(opacity: 0.3, child: box),
        child: GestureDetector(
          onTap: () => _unplace(pos),
          child: Container(
            decoration: cand.isNotEmpty
                ? BoxDecoration(
                    border: Border(left: BorderSide(color: AC.lime, width: 3)),
                  )
                : null,
            child: box,
          ),
        ),
      ),
    );
  }

  Widget _relaxedPool() => SingleChildScrollView(
    child: Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 10,
        children: [
          for (var k = 0; k < _tiles.length; k++)
            _answer.contains(k)
                ? Opacity(opacity: 0.18, child: _tileBox(_tiles[k]))
                : GestureDetector(
                    key: ValueKey('pool_$k'),
                    onTap: () => _place(k),
                    child: _tileBox(_tiles[k], bg: AC.card, edge: AC.yellow.withValues(alpha: 0.7)),
                  ),
        ],
      ),
    ),
  );

  Widget _fallingPool() {
    final n = _tiles.length;
    return LayoutBuilder(
      builder: (_, c) {
        const cols = 3, gap = 8.0, h = 50.0;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return AnimatedBuilder(
          animation: _fall,
          builder: (_, _) {
            final total = (_fall.duration?.inMilliseconds ?? 1) / 1000;
            final t = _fall.value * total;
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (var k = 0; k < n; k++)
                  if (!_answer.contains(k))
                    () {
                      final row = k ~/ cols, col = k % cols;
                      final local = ((t - k * 0.35) / 1.6).clamp(0.0, 1.0);
                      final e = Curves.easeOutCubic.transform(local);
                      final endY = c.maxHeight - (row + 1) * (h + gap);
                      final y = -h + (endY + h) * e;
                      final sway = math.sin((local + k) * math.pi * 2) * 6 * (1 - e);
                      return Positioned(
                        left: col * (w + gap) + sway,
                        top: y,
                        width: w,
                        height: h,
                        child: Opacity(
                          opacity: local == 0 ? 0 : 1,
                          child: GestureDetector(
                            onTap: () => _place(k),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: _tileBox(_tiles[k], bg: AC.card, edge: AC.yellow.withValues(alpha: 0.8)),
                            ),
                          ),
                        ),
                      );
                    }(),
              ],
            );
          },
        );
      },
    );
  }
}
