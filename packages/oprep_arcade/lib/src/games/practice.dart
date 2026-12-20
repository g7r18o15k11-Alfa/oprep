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

/// दौर 2 (निदेशक, 20 दिसं): आयोग के 8 प्रश्न-प्रकार — बिहार दरोगा विश्लेषण (`exam_packs/DAR/reels/mains_types.json`: सीधा तथ्य,
/// कालक्रम, नकारात्मक (NOT), अभिकथन-कारण, कथन-आधारित, चित्र-आधारित, सुमेलन, गणना / तर्क)। id = ऐप के प्रश्न-टैग (`qt`);
/// 'picture' का टैग अभी किसी प्रश्न पर नहीं — सेटअप में फीका "जल्द"। क्रम = सेटअप की पंक्तियों का क्रम।
const kCommissionQTypes = ['simple', 'statement', 'negative', 'match', 'assertion', 'sequence', 'numeric', 'picture'];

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
    this.typeIds,
    this.mixCount,
    this.mistakesMode = false,
    this.scope = const [],
    this.countdown = true,
  }) : titleEn = titleEn ?? titleHi;

  /// दौर 2 (निदेशक, 20 दिसं) — **एक ही साझा MCQ-सेटअप**: "किस तरह के प्रश्न?" के प्रकार (क्रम सहित; `PracticeQuestion.qtype`
  /// से मिलते हैं; नाम `mcq3.qt.<id>`)। सबसे ऊपर अपने-आप "सब मिक्स (फुल पेपर जैसा)"। जिस प्रकार का कोई प्रश्न [questions] में
  /// नहीं वह फीका + "जल्द" (ग़लतियाँ-रूप [mistakesMode] में "इसमें आपने ग़लती नहीं की") — छिपता नहीं। null = यह हिस्सा नहीं
  /// (जैसे चुनौती, जहाँ सेट तय है)।
  final List<String>? typeIds;

  /// "सब मिक्स" = [questions] के पहले इतने (ऐप का अनुपात वाला मिश्रण); बाकी केवल प्रकार चुनने पर काम आते हैं। null = सब।
  final int? mixCount;

  /// ग़लतियों का अभ्यास: लाल शीर्षक और "इसमें आपने ग़लती नहीं की"
  final bool mistakesMode;

  /// सेटअप का पहला हिस्सा: विषय / टॉपिक के बटन (हल्का नीला, सफ़ेद पाठ, तिरछे)। ख़ाली = केवल शीर्षक वाला डिब्बा।
  final List<PracticeScopeButton> scope;

  /// "स्टार्ट MCQ" के बाद पूरी स्क्रीन 3-2-1 (निदेशक, 20 दिसं)
  final bool countdown;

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

/// MCQ-सेटअप का विषय/टॉपिक बटन — [onTap] ऐप का चुनाव खोलता है (और ज़रूरत हो तो नए सेट के साथ सेटअप दोबारा खोलता है)।
class PracticeScopeButton {
  const PracticeScopeButton({required this.label, required this.value, this.onTap, this.id});
  final String label, value;

  /// टेस्ट/कुंजी के लिए ('subject' / 'topic')
  final String? id;

  /// null = फीका (जैसे परीक्षा में टॉपिक-वार प्रश्न नहीं)
  final void Function(BuildContext context)? onTap;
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

/// v0.3.8 (निदेशक): MCQ शुरू करने की एक ही खिड़की — "MCQ टेस्ट" सुनहरी पट्टी · टॉपिक का सजा डिब्बा ·
/// "कितने प्रश्न करने हैं? … N उपलब्ध" (− संख्या + और नीचे 10 · 20 · 30 … · सभी (N)) · [स्टार्ट MCQ] · "रिकॉर्ड करके खेलें"।
/// दौर 2 (निदेशक, 19 दिसं रात): कठिनाई का डिब्बा हटा (बदलने का विकल्प नहीं — हमेशा सभी स्तर; पहले से चुना/सहेजा स्तर
/// [PracticeRequest.initialLevel] अब अनदेखा), "हर प्रश्न 30 सेकंड…" और नीचे की "उपलब्ध: N" पंक्ति हटीं, बटन पर गिनती नहीं।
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

  /// सारे प्रश्न (क्रम वही जो ऐप ने भेजा) + प्रकार
  late final List<(DrillItem, String)> _all = [
    for (final q in widget.request.questions)
      if (q.toDrillItem(env.lang) case final it?) (it, q.qtype),
  ];

  /// दौर 2: चुने प्रकार (ख़ाली = सब मिक्स)
  Set<String> _types = {};

  /// कितने प्रश्न इस प्रकार के
  int _typeCount(String t) => _all.where((e) => e.$2 == t).length;

  /// चुने प्रकारों के प्रश्न। सब मिक्स = ऐप के मिश्रण वाले पहले [PracticeRequest.mixCount]।
  List<DrillItem> get _items {
    if (_types.isEmpty) {
      final n = widget.request.mixCount;
      final mix = n == null || n >= _all.length ? _all : _all.sublist(0, n.clamp(0, _all.length));
      return [for (final e in mix) e.$1];
    }
    return [for (final e in _all) if (_types.contains(e.$2)) e.$1];
  }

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

  void _setTypes(Set<String> t) {
    setState(() {
      _types = t;
      final n = _items.length;
      if (n > 0) _count = _count.clamp(1, n);
      if (n > 0 && _count < 1) _count = math.min(defaultQuestionCount(n), n);
    });
  }

  void _toggleType(String t) {
    final next = {..._types};
    if (!next.remove(t)) next.add(t);
    _setTypes(next);
  }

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
      // दौर 2 (निदेशक, 20 दिसं): हर MCQ में एक ही लेआउट — प्रश्न नीचे, विकल्प ऊपर से गिरते
      rainOnly: true,
    );
    Widget play() => DrillPlayPage(env: env, source: src, config: cfg, onRoundEnd: widget.onRoundEnd);
    final nav = Navigator.of(context);
    final Future<void> done;
    if (widget.request.countdown) {
      // पूरी स्क्रीन 3-2-1, फिर खेल (उसी जगह — पीछे जाने पर सेटअप पर लौटें)
      done = nav.push<void>(
        PageRouteBuilder<void>(
          opaque: true,
          transitionDuration: const Duration(milliseconds: 160),
          pageBuilder: (ctx, _, _) => McqCountdown(
            still: env.reduceMotion || env.hooks.liteEffects,
            lang: env.lang,
            onDone: (c) => Navigator.of(c).pushReplacement(MaterialPageRoute<void>(builder: (_) => play())),
          ),
        ),
      );
    } else {
      done = nav.push(MaterialPageRoute<void>(builder: (_) => play()));
    }
    done.then((_) {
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
    final pageTitle = r.pageTitle ?? s.t('mcq.title');
    final still = env.reduceMotion || env.hooks.liteEffects;
    return ArcadeScaffold(
      title: pageTitle,
      titleWidget: Align(
        alignment: Alignment.centerLeft,
        child: r.mistakesMode
            ? _RedRibbon(pageTitle, key: const ValueKey('mcq_title'))
            : GoldRibbon(pageTitle, key: const ValueKey('mcq_title'), icon: Icons.task_alt_rounded, size: 17),
      ),
      accent: AC.blue,
      actions: [?env.hooks.guideButton?.call('mcq')],
      body: Column(
        children: [
          Expanded(
            // SingleChildScrollView: पूरा सेटअप एक साथ बने (गिनती का डिब्बा नीचे हो तब भी)
            child: SingleChildScrollView(
              key: const ValueKey('mcq_setup_list'),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // (1) विषय / टॉपिक — हल्के नीले तिरछे बटन, सफ़ेद पाठ
                if (r.scope.isNotEmpty)
                  Column(
                    key: const ValueKey('mcq_scope'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final b in r.scope) Padding(padding: const EdgeInsets.only(bottom: 6), child: _ScopeButton(b)),
                    ],
                  )
                else
                  _topicBox(r),
                const SizedBox(height: 4),
                // (2) किस तरह के प्रश्न
                if (r.typeIds != null && !_fixed) ...[
                  _typesBox(r),
                  const SizedBox(height: 10),
                ],
                // (3) कितने प्रश्न
                _countBox(r, items),
              ],
              ),
            ),
          ),
          // (4) स्टार्ट MCQ (चमकता) + रिकॉर्डिंग — नीचे टिके, हमेशा दिखें
          Container(
            key: const ValueKey('mcq_start_bar'),
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
            decoration: const BoxDecoration(
              color: Color(0xF20E121B),
              border: Border(top: BorderSide(color: Color(0x33E8B84A))),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: _StartButton(key: const ValueKey('pr_start'), label: s.t('mcq2.start'), still: still, onTap: items.isEmpty || _busy ? null : _start),
                  ),
                  if (env.hooks.record.prepare != null && items.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Expanded(child: _RecordPlayButton(label: s.t('mcq.record'), busy: _busy, still: still, onTap: _recordAndPlay)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// चुना विषय/टॉपिक — सजा हुआ डिब्बा (जहाँ बदलने का विकल्प नहीं: रोज़ की क्विज़, ग़लतियाँ, चुनौती)
  Widget _topicBox(PracticeRequest r) => Container(
    key: const ValueKey('mcq_topic_box'),
    padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
    decoration: ShapeDecoration(
      shape: ChamferShape(cut: 10, side: BorderSide(color: (r.mistakesMode ? AC.red : AC.blue).withValues(alpha: 0.75), width: 1.5)),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: r.mistakesMode ? const [Color(0xFF3A1A20), Color(0xFF151A23)] : const [Color(0xFF1C2A4A), Color(0xFF151A23)],
      ),
      shadows: [BoxShadow(color: AC.blue.withValues(alpha: 0.18), blurRadius: 14, spreadRadius: -4)],
    ),
    child: Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: ShapeDecoration(
            shape: ChamferShape(cut: 6, side: BorderSide(color: (r.mistakesMode ? AC.red : AC.blue).withValues(alpha: 0.8))),
            color: (r.mistakesMode ? AC.red : AC.blue).withValues(alpha: 0.18),
          ),
          child: Icon(r.mistakesMode ? Icons.replay_rounded : Icons.menu_book_rounded, color: r.mistakesMode ? AC.redText : AC.blue, size: 19),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r.title(env.lang), maxLines: 2, overflow: TextOverflow.ellipsis, style: h3.copyWith(height: 1.25)),
              if (r.subtitle != null) Text(r.subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: small.copyWith(color: AC.text)),
            ],
          ),
        ),
      ],
    ),
  );

  /// "किस तरह के प्रश्न?" — सब मिक्स + आयोग के प्रकार, एक-एक पंक्ति
  Widget _typesBox(PracticeRequest r) {
    final s = env.s;
    final mixN = widget.request.mixCount == null ? _all.length : math.min(widget.request.mixCount!, _all.length);
    return Panel(
      key: const ValueKey('mcq_types_box'),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      border: AC.blue.withValues(alpha: 0.7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(alignment: Alignment.centerLeft, child: GoldRibbon(s.t('mcq3.types'), icon: Icons.extension_rounded)),
          const SizedBox(height: 6),
          _TypeRow(
            key: const ValueKey('mcq_type_mix'),
            label: s.t(r.mistakesMode ? 'mcq3.mix_mistakes' : 'mcq3.mix'),
            count: mixN,
            selected: _types.isEmpty,
            mix: true,
            onTap: mixN == 0 ? null : () => _setTypes({}),
          ),
          for (final t in r.typeIds!)
            () {
              final n = _typeCount(t);
              return _TypeRow(
                key: ValueKey('mcq_type_$t'),
                label: s.t('mcq3.qt.$t'),
                count: n,
                selected: _types.contains(t),
                note: n > 0 ? null : s.t(r.mistakesMode ? 'mcq3.no_mistake' : 'mcq3.soon'),
                onTap: n == 0 ? null : () => _toggleType(t),
              );
            }(),
        ],
      ),
    );
  }

  /// v0.3.7: कितने प्रश्न — सुनहरी पट्टी वाली हेडिंग, अपने डिब्बे में ("N उपलब्ध" उसी पंक्ति में)
  Widget _countBox(PracticeRequest r, List<DrillItem> items) {
    final s = env.s;
    return Panel(
      key: const ValueKey('pr_count_box'),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      border: AC.gold.withValues(alpha: 0.75),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(child: GoldRibbon(s.t('cnt.title'), icon: Icons.format_list_numbered_rounded)),
              const SizedBox(width: 8),
              Text(
                s.f('mcq2.avail', {'n': items.length}),
                key: const ValueKey('pr_count_avail'),
                style: body.copyWith(fontSize: 14, color: AC.gold, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_fixed || items.isEmpty)
            Text(s.f('cnt.fixed', {'n': r.roundSize ?? items.length}), style: h3)
          else ...[
            CountStepper(
              key: ValueKey('cnt_all_${items.length}'),
              value: _count.clamp(1, items.length),
              max: items.length,
              onChanged: (v) => setState(() => _count = v),
              title: s.t('cnt.title'),
              showTitle: false,
              showFooter: false,
              availableLabel: s.f('cnt.avail', {'n': items.length}),
              decrementLabel: s.t('cnt.less'),
              incrementLabel: s.t('cnt.more'),
            ),
            const SizedBox(height: 8),
            // त्वरित गिनती: 10 · 20 · 30 … (उपलब्ध से कम वाले, अधिकतम 50 तक) · सभी (N)
            Wrap(
              key: const ValueKey('pr_quick'),
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var n = 10; n < items.length && n <= 50; n += 10) _quickChip('$n', n, ValueKey('pr_quick_$n')),
                _quickChip(s.f('mcq2.all', {'n': items.length}), items.length, const ValueKey('pr_quick_all')),
              ],
            ),
          ],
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
        ],
      ),
    );
  }

  /// त्वरित गिनती का चिप (तिरछा, 36 ऊँचा; चुनी गिनती = सुनहरी किनार + भराव)
  Widget _quickChip(String label, int n, Key key) {
    final sel = _count == n;
    return Semantics(
      button: true,
      selected: sel,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _count = n),
        child: Container(
          height: 36,
          constraints: const BoxConstraints(minWidth: 52),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: ShapeDecoration(
            color: sel ? Color.alphaBlend(AC.gold.withValues(alpha: 0.26), AC.card) : const Color(0xE6151A23),
            shape: SlantBorder(slant: 7, side: BorderSide(color: sel ? AC.gold : AC.line, width: sel ? 1.6 : 1)),
          ),
          child: Center(widthFactor: 1, child: Text(label, style: numStyle(15, color: sel ? AC.gold : AC.text, weight: FontWeight.w800))),
        ),
      ),
    );
  }
}

/// विषय/टॉपिक बटन: हल्का नीला भराव, सफ़ेद गाढ़ा पाठ, तिरछे किनारे (40)। बाएँ छोटा लेबल, दाएँ ▾।
class _ScopeButton extends StatelessWidget {
  const _ScopeButton(this.b);
  final PracticeScopeButton b;
  static const _blue = Color(0xFF3F8CFF);

  @override
  Widget build(BuildContext context) {
    final on = b.onTap != null;
    return Semantics(
      button: true,
      enabled: on,
      label: '${b.label}: ${b.value}',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('mcq_scope_${b.id ?? b.label}'),
        behavior: HitTestBehavior.opaque,
        onTap: on ? () => b.onTap!(context) : null,
        child: Opacity(
          opacity: on ? 1 : 0.55,
          child: Container(
            height: 40,
            padding: const EdgeInsets.fromLTRB(16, 0, 14, 0),
            decoration: ShapeDecoration(
              shape: const SlantBorder(slant: 9, side: BorderSide(color: Color(0xFF9CC4FF), width: 1.2)),
              gradient: const LinearGradient(colors: [Color(0xFF5B9DFF), _blue]),
              shadows: [BoxShadow(color: _blue.withValues(alpha: 0.30), blurRadius: 10, spreadRadius: -2), const BoxShadow(color: Color(0xFF1E4FA8), offset: Offset(0, 3))],
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 58,
                  child: Text(b.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: small.copyWith(color: const Color(0xFFE3EEFF), fontWeight: FontWeight.w700, height: 1)),
                ),
                Expanded(
                  child: Text(
                    b.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: h3.copyWith(color: Colors.white, fontSize: 15.5, height: 1.1, shadows: const [Shadow(color: Color(0x55000000), offset: Offset(0, 1), blurRadius: 2)]),
                  ),
                ),
                if (on) DropArrow(icon: Icons.arrow_drop_down_rounded, color: Colors.white, size: 26),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// प्रश्न-प्रकार की एक पंक्ति (38, तिरछी): बाएँ ☐/☑, नाम, दाएँ गिनती — या फीकी "जल्द"
class _TypeRow extends StatelessWidget {
  const _TypeRow({super.key, required this.label, required this.count, required this.selected, this.note, this.onTap, this.mix = false});
  final String label;
  final int count;
  final bool selected, mix;
  final String? note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    final c = mix ? AC.gold : AC.blue;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        button: true,
        enabled: on,
        selected: selected,
        label: note == null ? '$label, $count' : '$label, $note',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Opacity(
            opacity: on ? 1 : 0.45,
            child: Container(
              // समीक्षा 13 🟠7: "Calculation / rea…" — नाम और "जल्द/ग़लती नहीं की" एक ही पंक्ति में आधा-आधा बँटते थे;
              // अब नाम 2 पंक्ति तक (कटे नहीं), कारण दाएँ अलग जगह पर (2 पंक्ति तक), ऊँचाई कम-से-कम 38
              constraints: const BoxConstraints(minHeight: 38),
              padding: const EdgeInsets.fromLTRB(12, 4, 14, 4),
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 8, side: BorderSide(color: selected ? c : AC.line, width: selected ? 1.6 : 1)),
                color: selected ? Color.alphaBlend(c.withValues(alpha: 0.24), AC.card) : const Color(0xE6151A23),
              ),
              child: Row(
                children: [
                  Icon(
                    selected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                    size: 19,
                    color: selected ? c : AC.muted,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: body.copyWith(fontSize: 14.5, fontWeight: FontWeight.w800, color: Colors.white, height: 1.1)),
                  ),
                  const SizedBox(width: 10),
                  if (note != null)
                    Expanded(
                      flex: 2,
                      child: Text(note!, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right, style: small.copyWith(color: AC.muted, fontWeight: FontWeight.w700, height: 1.15)),
                    )
                  else
                    Text('$count', style: numStyle(14, color: selected ? c : AC.text, weight: FontWeight.w800)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ग़लतियों का अभ्यास: लाल तिरछी शीर्षक-पट्टी
class _RedRibbon extends StatelessWidget {
  const _RedRibbon(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    height: 32,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: const ShapeDecoration(
      shape: SlantBorder(slant: 8),
      gradient: LinearGradient(colors: [Color(0xFFFF5A5A), Color(0xFFC62828)]),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.replay_rounded, color: Colors.white, size: 18),
        const SizedBox(width: 6),
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: h3.copyWith(color: Colors.white, fontSize: 16, height: 1.1))),
      ],
    ),
  );
}

/// दौर 2 (निदेशक, 20 दिसं): "स्टार्ट MCQ" के बाद **पूरी स्क्रीन** पर 3 · 2 · 1 (हर अंक ~0.8 s, बड़ा सुनहरा, उछलकर), फिर खेल।
/// कम-एनिमेशन/हल्के इफ़ेक्ट में भी अंक बदलते हैं (केवल उछाल नहीं)। AnimationController = टेस्ट में `pumpAndSettle` से पूरा।
class McqCountdown extends StatefulWidget {
  const McqCountdown({super.key, required this.onDone, this.still = false, this.lang = 'hi'});
  final void Function(BuildContext context) onDone;
  final bool still;
  final String lang;

  /// कुल समय (3 अंक × 800 ms)
  static const total = Duration(milliseconds: 2400);

  @override
  State<McqCountdown> createState() => _McqCountdownState();
}

class _McqCountdownState extends State<McqCountdown> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: McqCountdown.total, animationBehavior: AnimationBehavior.preserve)
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed && mounted && !_fired) {
        _fired = true;
        widget.onDone(context);
      }
    })
    ..forward();
  bool _fired = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF070A12),
    body: AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final v = _c.value * 3;
        final i = v.floor().clamp(0, 2);
        final f = v - i; // 0..1 इस अंक के भीतर
        final n = 3 - i;
        final scale = widget.still ? 1.0 : (f < 0.25 ? 0.6 + 1.8 * f : 1.05 - 0.05 * ((f - 0.25) / 0.75));
        final glow = widget.still ? 0.6 : (1 - f).clamp(0.2, 1.0);
        return Stack(
          fit: StackFit.expand,
          children: [
            // पीछे फैलती रोशनी का घेरा (हर अंक पर एक बार)
            CustomPaint(painter: _CountGlow(t: widget.still ? 0.5 : f, color: const [AC.gold, Color(0xFF4FD1FF), Color(0xFFFF5AA5)][i])),
            Center(
              child: Transform.scale(
                scale: scale,
                child: Text(
                  '$n',
                  key: ValueKey('mcq_countdown_$n'),
                  style: TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 150,
                    height: 1,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFFFFE08A),
                    shadows: [Shadow(color: AC.gold.withValues(alpha: glow), blurRadius: 40), const Shadow(color: Color(0xFF7A5A12), offset: Offset(0, 6))],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: MediaQuery.sizeOf(context).height * 0.22,
              child: Text(
                ArcadeStrings(widget.lang).t('mcq3.get_ready'),
                textAlign: TextAlign.center,
                style: h2.copyWith(color: Colors.white.withValues(alpha: 0.85), letterSpacing: 1.2),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _CountGlow extends CustomPainter {
  _CountGlow({required this.t, required this.color});
  final double t;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * (0.22 + 0.4 * t);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6 * (1 - t) + 1
        ..color = color.withValues(alpha: 0.55 * (1 - t)),
    );
    canvas.drawCircle(c, size.shortestSide * 0.3, Paint()..shader = RadialGradient(colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: size.shortestSide * 0.3)));
  }

  @override
  bool shouldRepaint(_CountGlow old) => old.t != t || old.color != color;
}

/// v0.3.9: मुख्य बटन — सुनहरा, 44 ऊँचा, आधी चौड़ाई। दौर 2: केवल "स्टार्ट MCQ" और लूप में चमक (ऊपर से गुज़रती
/// रोशनी की पट्टी, ~2.6 s); "कम एनिमेशन"/हल्के इफ़ेक्ट में स्थिर।
class _StartButton extends StatefulWidget {
  const _StartButton({super.key, required this.label, required this.onTap, this.still = false});
  final String label;
  final VoidCallback? onTap;
  final bool still;
  @override
  State<_StartButton> createState() => _StartButtonState();
}

class _StartButtonState extends State<_StartButton> with SingleTickerProviderStateMixin {
  late final AnimationController _shine = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  bool get _loop => !widget.still && widget.onTap != null;

  @override
  void initState() {
    super.initState();
    if (_loop) _shine.repeat();
  }

  @override
  void didUpdateWidget(_StartButton old) {
    super.didUpdateWidget(old);
    if (_loop && !_shine.isAnimating) _shine.repeat();
    if (!_loop && _shine.isAnimating) _shine.stop();
  }

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    final ink = on ? const Color(0xFF1A1205) : AC.muted;
    final content = SizedBox(
      height: 44,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.play_arrow_rounded, size: 20, color: ink),
            const SizedBox(width: 4),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(widget.label, maxLines: 1, style: h3.copyWith(fontSize: 15.5, color: ink, fontWeight: FontWeight.w900)),
              ),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: ShapeDecoration(
            shape: const ChamferShape(cut: 6),
            gradient: on ? const LinearGradient(colors: [Color(0xFFFFE08A), AC.gold, Color(0xFFC9962A)], begin: Alignment.topCenter, end: Alignment.bottomCenter) : null,
            color: on ? null : AC.line,
            shadows: on ? [BoxShadow(color: AC.gold.withValues(alpha: 0.35), blurRadius: 12, spreadRadius: -2)] : null,
          ),
          child: InkWell(
            customBorder: const ChamferShape(cut: 6),
            onTap: widget.onTap,
            child: !_loop
                ? content
                : ClipPath(
                    clipper: const ShapeBorderClipper(shape: ChamferShape(cut: 6)),
                    child: AnimatedBuilder(
                      animation: _shine,
                      builder: (context, child) {
                        // रोशनी की तिरछी पट्टी: बाएँ बाहर से दाएँ बाहर तक, चक्कर के पहले 55% में; बाकी समय आराम
                        final t = (_shine.value / 0.55).clamp(0.0, 1.0);
                        final x = -1.6 + 3.2 * t;
                        return Stack(
                          children: [
                            child!,
                            if (t > 0 && t < 1)
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    key: const ValueKey('pr_start_shine'),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment(x - 0.5, -1),
                                        end: Alignment(x + 0.5, 1),
                                        colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: 0.55), Colors.white.withValues(alpha: 0)],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                      child: content,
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
