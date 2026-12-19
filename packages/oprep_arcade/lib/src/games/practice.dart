import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/music_synth.dart';
import 'package:oprep_style/oprep_style.dart';

import '../core/catalog.dart';
import '../core/hooks.dart';
import '../drill/drill.dart';
import '../drill/drill_sources.dart';
import '../drill/engine.dart';
import '../ui/common.dart';
import '../ui/count_stepper.dart';
import '../ui/env.dart';
import '../ui/launcher.dart';
import '../ui/shell.dart';
import '../ui/theme.dart';
import '../strings.dart';
import 'drill_play.dart';

/// How the app starts a question set: as a game (प्रश्न-बारिश / static arena / जोड़ी मिलाओ)
/// or in its own exam-like runner (full daily paper, weekly mock: timer, palette, negative
/// marking — they must mirror the real exam).
enum PracticeMode { game, exam }

/// A practice set from the app.
class PracticeRequest {
  const PracticeRequest({
    required this.id,
    required this.titleHi,
    String? titleEn,
    required this.questions,
    this.mode = PracticeMode.game,
    this.roundSize,
    this.initialCount,
    this.countNote,
    this.subtitle,
    this.initialLevel,
    this.secondsPerQuestion = PracticeRequest.defaultSeconds,
    this.streakCoins,
    this.pageTitle,
    this.musicStyle,
  }) : titleEn = titleEn ?? titleHi;

  /// v0.5.1 (निदेशक: "तेज़ वाले MCQ में कोई म्यूज़िक नहीं"): खेल का संगीत तय करें (Essentials तेज़ परीक्षा = तेज़ `chase`);
  /// null = skin के हिसाब से।
  final MusicStyle? musicStyle;

  /// शुरू-पन्ने का शीर्षक (जिस मेनू-पंक्ति से खुला उसी का नाम, जैसे "MCQ अभ्यास" / "प्रश्न-बारिश"); null = "MCQ टेस्ट"
  final String? pageTitle;

  /// v0.3.9: bonus coins the host pays for the n-th right answer in a row (shown on the 5/10-streak banner, e.g. the app's
  /// `CoinRules.comboBonus`); null = the banner shows the game's bonus points instead. The host still pays the coins itself.
  final int Function(int streak)? streakCoins;

  /// v0.3.8 (निदेशक): सामान्य MCQ-अभ्यास में हर प्रश्न को 30 सेकंड (जल्दी उत्तर = अगला प्रश्न तुरंत)
  static const defaultSeconds = 30.0;

  /// Stable id for records (e.g. `topic:polity-1`, `daily`, `mistakes`).
  final String id;
  final String titleHi, titleEn;
  final List<PracticeQuestion> questions;
  final PracticeMode mode;

  /// Items per round, fixed by the host (a challenge: the whole set). null = the student picks it on the start page
  /// ("कितने प्रश्न करने हैं?", 10 by default). "फिर खेलें" continues through the set.
  final int? roundSize;

  /// v0.3.7: the count the host already picked — the start page shows it, still changeable. null = 10 (or fewer).
  final int? initialCount;

  /// v0.3.7: one line under the count chooser (e.g. the host's mission rule "कम-से-कम 45 प्रश्न करें"); null = none.
  final String? countNote;

  /// v0.3.8: second line in the topic box ("इतिहास · प्राचीन भारत"); null = none.
  final String? subtitle;

  /// v0.3.8: difficulty pre-selected on the start window (1–3; null = all levels).
  final int? initialLevel;

  /// v0.3.8: time for each exam-type question (seconds).
  final double secondsPerQuestion;
  String title(String lang) => lang == 'en' ? titleEn : titleHi;
}

/// What a game-mode practice produced (every per-question result was also sent live through
/// `ArcadeStudyHooks.onQuestionResult` / `onMistake`).
class PracticeOutcome {
  const PracticeOutcome({required this.results, required this.rounds, required this.bestScore, required this.seconds});
  final List<DrillQuestionResult> results;
  final int rounds;
  final int bestScore;

  /// Active seconds in the game (pauses excluded).
  final int seconds;
  int get correct => results.where((r) => r.correct).length;
  int get wrong => results.length - correct;
}

/// Opens app MCQs as a game. Exam mode is the app's own runner: [openExamRunner] is called.
class ArcadePractice {
  ArcadePractice._();

  /// Key in `ArcadeProgress.best` for the opened speed levels (0 exam, 1 + fast, 2 + topper).
  static const speedKey = 'pace.unlocked';

  static Future<PracticeOutcome?> open(
    BuildContext context, {
    required ArcadeConfig config,
    required PracticeRequest request,
    Future<void> Function()? openExamRunner,
  }) async {
    if (request.mode == PracticeMode.exam) {
      await openExamRunner?.call();
      return null;
    }
    final env = ArcadeLauncher.makeEnv(ArcadeGames.fastFire, config);
    final results = <DrillQuestionResult>[];
    var rounds = 0, best = 0;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => Theme(
          data: Theme.of(ctx).brightness == Brightness.dark ? Theme.of(ctx) : arcadeTheme(),
          child: GameShell(
            env: env,
            showHowTo: false,
            reportOnPop: false,
            child: PracticeStartPage(
              env: env,
              request: request,
              onRoundEnd: (run) {
                rounds++;
                best = math.max(best, run.score);
                results.addAll(run.results);
              },
            ),
          ),
        ),
      ),
    );
    env.dispose();
    return PracticeOutcome(results: results, rounds: rounds, bestScore: best, seconds: env.clock.seconds);
  }
}

/// v0.3.8 (निदेशक): MCQ शुरू करने की एक ही खिड़की — "MCQ टेस्ट" सुनहरी पट्टी · टॉपिक का सजा डिब्बा · कठिनाई ·
/// "कितने प्रश्न करने हैं?" · [खेल शुरू करें] · "रिकॉर्ड करके खेलें"। रफ़्तार/परीक्षा-गति के विकल्प नहीं — हर प्रश्न 30 s।
class PracticeStartPage extends StatefulWidget {
  const PracticeStartPage({super.key, required this.env, required this.request, this.onRoundEnd});
  final ArcadeEnv env;
  final PracticeRequest request;
  final void Function(DrillRun run)? onRoundEnd;
  @override
  State<PracticeStartPage> createState() => _PracticeStartPageState();
}

class _PracticeStartPageState extends State<PracticeStartPage> {
  ArcadeEnv get env => widget.env;

  /// v0.3.4: "प्रश्न-बारिश" in the recording intro · v0.3.7: + how many may be chosen (null = fixed set, e.g. a challenge)
  ArcadePlayInfo get _info => ArcadePlayInfo(
    gameId: 'practice',
    titleHi: const ArcadeStrings('hi').t('pr.title'),
    titleEn: const ArcadeStrings('en').t('pr.title'),
    maxCount: _fixed ? null : _items.length,
  );

  /// सारे प्रश्न (स्तर सहित)
  late final List<(DrillItem, int?)> _all = [
    for (final q in widget.request.questions)
      if (q.toDrillItem(env.lang) case final it?) (it, q.level),
  ];

  /// v0.3.8: कठिनाई का चुनाव तभी जब प्रश्नों पर स्तर लिखा हो (और राउंड तय न हो)
  bool get _hasLevels => !_fixed && _all.any((e) => e.$2 != null);
  late int? _level = _hasLevels && widget.request.initialLevel != null && _countAt(widget.request.initialLevel) > 0 ? widget.request.initialLevel : null;
  int _countAt(int? l) => l == null ? _all.length : _all.where((e) => e.$2 == l).length;

  List<DrillItem> get _items => [for (final e in _all) if (_level == null || e.$2 == _level) e.$1];

  /// v0.3.7: a challenge (or any host-fixed round) keeps its size — fair for both players
  bool get _fixed => widget.request.roundSize != null;

  /// v0.3.7 (निदेशक): "कितने प्रश्न करने हैं?" — 10 by default, − / + / typed, 1…available
  late int _count = _items.isEmpty ? 0 : (widget.request.initialCount ?? defaultQuestionCount(_items.length)).clamp(1, _items.length);

  ValueListenable<int?>? get _recCount => env.hooks.record.questionCount;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _recCount?.addListener(_followRecording);
  }

  @override
  void dispose() {
    _recCount?.removeListener(_followRecording);
    super.dispose();
  }

  void _followRecording() {
    final v = _recCount?.value;
    if (!mounted || v == null || _fixed || _items.isEmpty) return;
    setState(() => _count = v.clamp(1, _items.length));
  }

  void _setLevel(int? l) => setState(() {
    _level = l;
    final n = _items.length;
    if (n > 0) _count = _count.clamp(1, n);
  });

  void _start() {
    final items = _items;
    if (items.isEmpty) return;
    final n = widget.request.roundSize ?? _count.clamp(1, items.length);
    final src = ListDrillSource(
      id: 'pr.${widget.request.id}',
      titleHi: widget.request.titleHi,
      titleEn: widget.request.titleEn,
      subject: items.first.subject,
      list: items,
      shuffle: false,
      repeat: true,
    );
    final cfg = DrillPlayConfig(
      play: _info,
      recordKey: 'pr.${widget.request.id}',
      title: widget.request.title(env.lang),
      subtitle: widget.request.pageTitle ?? env.s.t('mcq.title'),
      skin: DrillSkin.rain,
      timer: DrillTimerMode.exam,
      roundSize: n,
      // v0.3.8 (निदेशक): MCQ में "जान/कवच" नहीं — राउंड चुनी गिनती पूरी होने पर ही ख़त्म होता है
      shields: null,
      fixedSeconds: widget.request.secondsPerQuestion,
      accent: AC.blue,
      streakCoins: widget.request.streakCoins,
      musicStyle: widget.request.musicStyle,
    );
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => DrillPlayPage(env: env, source: src, config: cfg, onRoundEnd: widget.onRoundEnd),
          ),
        )
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  /// "रिकॉर्ड करके खेलें": ऐप की रिकॉर्डिंग-सेटिंग (एक खिड़की) → "रिकॉर्डिंग शुरू करें" = रिकॉर्डिंग + खेल साथ-साथ
  Future<void> _recordAndPlay() async {
    final prep = env.hooks.record.prepare;
    if (prep == null || _busy) return;
    setState(() => _busy = true);
    var ok = false;
    try {
      ok = await prep(context, _info);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) _start();
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final items = _items;
    final r = widget.request;
    final secs = r.secondsPerQuestion.round();
    final anyExam = items.any((i) => i.kind == DrillKind.exam);
    final pageTitle = r.pageTitle ?? s.t('mcq.title');
    return ArcadeScaffold(
      title: pageTitle,
      titleWidget: Align(alignment: Alignment.centerLeft, child: GoldRibbon(pageTitle, key: const ValueKey('mcq_title'), icon: Icons.task_alt_rounded, size: 17)),
      accent: AC.blue,
      actions: [?env.hooks.guideButton?.call('mcq')],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
        children: [
          // चुना विषय/टॉपिक — सजा हुआ डिब्बा
          Container(
            key: const ValueKey('mcq_topic_box'),
            padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
            decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: AC.blue.withValues(alpha: 0.75), width: 1.5)), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1C2A4A), Color(0xFF151A23)]),
              
              shadows: [BoxShadow(color: AC.blue.withValues(alpha: 0.18), blurRadius: 14, spreadRadius: -4)]),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: AC.blue.withValues(alpha: 0.18), border: Border.all(color: AC.blue.withValues(alpha: 0.8))),
                  child: const Icon(Icons.menu_book_rounded, color: AC.blue, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.title(env.lang), maxLines: 2, overflow: TextOverflow.ellipsis, style: h3.copyWith(height: 1.25)),
                      if (r.subtitle != null) Text(r.subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: small.copyWith(color: AC.text)),
                      const SizedBox(height: 2),
                      Text(s.f('mcq.avail', {'n': _all.length}), style: small.copyWith(color: AC.muted, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_hasLevels) ...[
            const SizedBox(height: 8),
            Panel(
              key: const ValueKey('mcq_level_box'),
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              border: AC.purple.withValues(alpha: 0.7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(alignment: Alignment.centerLeft, child: GoldRibbon(s.t('mcq.level'), icon: Icons.signal_cellular_alt_rounded)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    // शून्य वाले स्तर छिपे (समीक्षा 06) — चुना हुआ हो तो दिखे
                    children: [for (final l in const [null, 1, 2, 3]) if (l == null || _countAt(l) > 0 || _level == l) _levelChip(l)],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          // v0.3.7: कितने प्रश्न — सुनहरी पट्टी वाली हेडिंग, अपने डिब्बे में
          Panel(
            key: const ValueKey('pr_count_box'),
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            border: AC.gold.withValues(alpha: 0.75),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(alignment: Alignment.centerLeft, child: GoldRibbon(s.t('cnt.title'), icon: Icons.format_list_numbered_rounded)),
                const SizedBox(height: 6),
                if (_fixed || items.isEmpty)
                  Text(s.f('cnt.fixed', {'n': r.roundSize ?? items.length}), style: h3)
                else
                  CountStepper(
                    key: ValueKey('cnt_${_level ?? 0}'),
                    value: _count.clamp(1, items.length),
                    max: items.length,
                    onChanged: (v) => setState(() => _count = v),
                    title: s.t('cnt.title'),
                    showTitle: false,
                    availableLabel: s.f('cnt.avail', {'n': items.length}),
                    hint: s.t('cnt.hint'),
                    decrementLabel: s.t('cnt.less'),
                    incrementLabel: s.t('cnt.more'),
                  ),
                if (r.countNote != null && !_fixed) ...[
                  const SizedBox(height: 8),
                  Row(
                    key: const ValueKey('pr_count_note'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.flag_rounded, size: 18, color: _count >= (r.initialCount ?? 0) ? AC.green : AC.gold),
                      const SizedBox(width: 6),
                      Expanded(child: Text(r.countNote!, style: body.copyWith(fontSize: 14, color: AC.text, fontWeight: FontWeight.w700))),
                    ],
                  ),
                ],
                if (anyExam) ...[
                  const SizedBox(height: 8),
                  Row(
                    key: const ValueKey('mcq_time_line'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.timer_rounded, size: 17, color: AC.lime),
                      const SizedBox(width: 6),
                      Expanded(child: Text(s.f('mcq.time', {'s': secs}), style: small.copyWith(color: AC.text))),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          // v0.3.9 (निदेशक): दोनों बटन एक पंक्ति में, आधी-आधी चौड़ाई, पतले (44)
          Row(
            children: [
              Expanded(
                child: _StartButton(
                  key: const ValueKey('pr_start'),
                  label: _fixed || items.isEmpty ? s.t('pr.start') : s.f('pr.start_n', {'n': _count.clamp(1, items.length)}),
                  onTap: items.isEmpty || _busy ? null : _start,
                ),
              ),
              if (env.hooks.record.prepare != null && items.isNotEmpty) ...[
                const SizedBox(width: 8),
                Expanded(child: _RecordPlayButton(label: s.t('mcq.record'), busy: _busy, still: env.reduceMotion || env.hooks.liteEffects, onTap: _recordAndPlay)),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _levelChip(int? l) {
    final s = env.s;
    final n = _countAt(l);
    final sel = _level == l;
    final c = switch (l) {
      1 => AC.green,
      2 => AC.yellow,
      3 => AC.red,
      _ => AC.purple,
    };
    // समीक्षा 08: गोल गोली नहीं — ऐप के बाकी chip जैसा तिरछा (SlantBorder), रंगीन बिंदु, 44 का छूने का क्षेत्र
    final label = '${s.t('mcq.lv${l ?? 0}')} · $n';
    return Semantics(
      button: true,
      selected: sel,
      enabled: n > 0,
      label: '${s.t('mcq.lv${l ?? 0}')} $n',
      excludeSemantics: true,
      child: Opacity(
        opacity: n == 0 ? 0.4 : 1,
        child: GestureDetector(
          key: ValueKey('mcq_lvl_${l ?? 0}'),
          behavior: HitTestBehavior.opaque,
          onTapDown: n == 0 ? null : (_) => _setLevel(l),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: ShapeDecoration(
                color: sel ? Color.alphaBlend(c.withValues(alpha: 0.26), AC.card) : const Color(0xE6151A23),
                shape: SlantBorder(slant: 7, side: BorderSide(color: sel ? c : AC.line, width: sel ? 1.6 : 1)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (sel) Icon(Icons.check_rounded, size: 16, color: c) else Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: c)),
                  const SizedBox(width: 6),
                  Text(label, style: body.copyWith(fontSize: 15, fontWeight: sel ? FontWeight.w800 : FontWeight.w700, color: AC.text, height: 1.1)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// v0.3.9: मुख्य बटन — सुनहरा, 44 ऊँचा, आधी चौड़ाई (लंबा लेबल छोटा होकर समाता है)
class _StartButton extends StatelessWidget {
  const _StartButton({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: ShapeDecoration(shape: ChamferShape(cut: 6), gradient: on ? const LinearGradient(colors: [Color(0xFFFFE08A), AC.gold, Color(0xFFC9962A)], begin: Alignment.topCenter, end: Alignment.bottomCenter) : null,
            color: on ? null : AC.line),
          child: InkWell(
            customBorder: const ChamferShape(cut: 6),
            onTap: onTap,
            child: SizedBox(
              height: 44,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.play_arrow_rounded, size: 20, color: on ? const Color(0xFF1A1205) : AC.muted),
                    const SizedBox(width: 4),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(label, maxLines: 1, style: h3.copyWith(fontSize: 15, color: on ? const Color(0xFF1A1205) : AC.muted, fontWeight: FontWeight.w900)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "रिकॉर्ड करके खेलें" — लाल किनारे वाला दूसरा बटन; v0.3.9: लगातार धड़कता लाल बिंदु (साफ़ दिखे कि यह रिकॉर्डिंग है)
class _RecordPlayButton extends StatefulWidget {
  const _RecordPlayButton({required this.label, required this.busy, required this.onTap, this.still = false});
  final String label;
  final bool busy;
  final bool still;
  final VoidCallback onTap;
  @override
  State<_RecordPlayButton> createState() => _RecordPlayButtonState();
}

class _RecordPlayButtonState extends State<_RecordPlayButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void initState() {
    super.initState();
    if (!widget.still) _pulse.repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    excludeSemantics: true,
    child: Material(
      color: const Color(0xFF2A1013),
      shape: const SlantBorder(slant: 7, side: BorderSide(color: Color(0xFFFF5A5A), width: 1.6)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('mcq_record'),
        onTap: widget.busy ? null : widget.onTap,
        child: SizedBox(
          height: 44,
          // समीक्षा 10: 320 पर "Record and play" दाएँ तिरछे किनारे को छूता था — तिरछेपन (7) जितनी और जगह दोनों ओर
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.busy)
                  const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFFFF5A5A)))
                else
                  AnimatedBuilder(
                    animation: _pulse,
                    builder: (_, _) {
                      final v = widget.still ? 1.0 : _pulse.value;
                      return Container(
                        key: const ValueKey('mcq_record_dot'),
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color.lerp(const Color(0xFF8E1F1F), const Color(0xFFFF3B3B), v),
                          boxShadow: [BoxShadow(color: const Color(0xFFFF3B3B).withValues(alpha: 0.7 * v), blurRadius: 4 + 8 * v, spreadRadius: 1.5 * v)],
                        ),
                      );
                    },
                  ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(widget.label, maxLines: 1, style: h3.copyWith(fontSize: 15, color: AC.text))),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
