import 'package:oprep_style/plain.dart';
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
import '../drill/resume.dart';
import '../drill/mcq_prefs.dart';
import '../ui/common.dart';
import '../ui/mcq_options.dart';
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
    this.hideEmptyTypes = false,
    this.mixCount,
    this.mistakesMode = false,
    this.scope = const [],
    this.countdown = true,
    this.resumeKey,
    this.resumeStore,
    this.marking = const McqMarking(1),
  }) : titleEn = titleEn ?? titleHi;

  /// निदेशक (25 दिसं 2026): "जिस आयोग में जितना नंबर, उतना ही" — एक सही उत्तर के अंक और ग़लत पर कटौती (परीक्षा तय न हो तो 1 और 0);
  /// रफ़्तार/लड़ी के अंक MCQ में नहीं।
  final McqMarking marking;

  /// फ़ोन-जाँच 3 (निदेशक, 20 दिसं), खंड B: अधूरा MCQ — इस अनुरोध की पहचान (अनुरोध-id + परीक्षा) और host का भंडार।
  /// दोनों हों तो हर उत्तर के बाद प्रगति रिकॉर्ड, अगली बार सेटअप खुलते ही "आप प्रश्न 5 तक कर चुके हैं…" पॉपअप; null = नहीं।
  final String? resumeKey;
  final McqResumeStore? resumeStore;

  /// दौर 2 (निदेशक, 20 दिसं) — **एक ही साझा MCQ-सेटअप**: "किस तरह के प्रश्न?" के प्रकार (क्रम सहित; `PracticeQuestion.qtype`
  /// से मिलते हैं; नाम `mcq3.qt.<id>`)। सबसे ऊपर अपने-आप "सब मिक्स (फुल पेपर जैसा)"। जिस प्रकार का कोई प्रश्न [questions] में
  /// नहीं वह फीका + "जल्द" (ग़लतियाँ-रूप [mistakesMode] में "इसमें आपने ग़लती नहीं की") — छिपता नहीं। null = यह हिस्सा नहीं
  /// (जैसे चुनौती, जहाँ सेट तय है)।
  final List<String>? typeIds;

  /// निदेशक (21 दिसं, Essential Kit): जिस प्रकार का कोई प्रश्न [questions] में नहीं (और इस सामग्री के लिए बनना भी लागू नहीं —
  /// जैसे पहाड़ों में कथन/सुमेलन) उसकी पंक्ति पूरी तरह छिपती है, "जल्द" भी नहीं। केवल एक प्रकार बचे तो "किस तरह के प्रश्न?" का
  /// खंड ही नहीं बनता ("सब मिक्स" वही है)। false = पहले जैसा (फीकी + "जल्द"), जहाँ वे प्रकार आगे बनने वाले हैं।
  final bool hideEmptyTypes;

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

  /// खंड C (निदेशक, 20 दिसं): प्रश्नों की भाषा — गिनती-डिब्बे के नीचे-दाएँ हिं/EN; इसी MCQ पर लागू (खेल को
  /// [DrillPlayConfig.questionLang] से — चलते MCQ का भाषा-बटन वही स्थिति आगे बदलता है)
  late String _lang = env.lang == 'en' ? 'en' : 'hi';

  /// किसी प्रश्न का दूसरी भाषा वाला रूप है?
  late final bool _bilingual = _all.any((e) => e.$1.alt != null);

  /// प्रश्न चुनी भाषा में (दूसरी भाषा न हो तो वही)
  DrillItem _inLang(DrillItem it) => it.lang == null || it.lang == _lang || it.alt == null ? it : (it.alt!() ?? it);

  @override
  void initState() {
    super.initState();
    _recCount?.addListener(_followRecording);
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerResume());
  }

  // ---- फ़ोन-जाँच 3, खंड B: अधूरा MCQ फिर वहीं से

  McqResumeStore? get _resumeStore => widget.request.resumeKey == null ? null : widget.request.resumeStore;

  DrillItem? _byId(String id) {
    for (final e in _all) {
      if (e.$1.id == id) return e.$1;
    }
    return null;
  }

  /// सेटअप खुलते ही: अधूरा रिकॉर्ड हो (≥1 उत्तर, पूरा नहीं, एक सप्ताह से नया) तो छोटा पॉपअप [आगे करें] [नए सिरे से]
  Future<void> _offerResume() async {
    final store = _resumeStore;
    if (store == null || !mounted) return;
    final rec = store.read(widget.request.resumeKey!);
    if (rec == null) return;
    if (!rec.resumable || rec.ids.where((id) => _byId(id) != null).length <= rec.done) {
      store.clear(rec.key);
      return;
    }
    final go = await showMcqResumeDialog(context, env.s, done: rec.done);
    if (!mounted || go == null) return;
    if (go) {
      _start(resume: rec);
    } else {
      store.clear(rec.key);
    }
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

  // ---- 27 दिसं (निदेशक): हर MCQ से पहले संगीत और हर प्रश्न का समय; पिछली पसंद विषय के हिसाब से याद

  Set<String> get _subjects => {for (final it in _items) it.subject};
  bool get _mixed => _subjects.length > 1;
  String get _timeKey => _mixed ? McqPrefs.mix : (_subjects.firstOrNull ?? '');

  /// पूरा सेट गणित/तर्कशक्ति का = संगीत पहले से बंद (पसंद उसी विषय में याद)
  String? get _quiet {
    final all = _subjects;
    return all.isNotEmpty && all.every(McqPrefs.calc) ? (all.toList()..sort()).join('+') : null;
  }

  /// null = विषय अनुसार (केवल मिले-जुले सेट में)
  int? get _time => _mixed ? McqPrefs.saved(env.progress, _timeKey) : McqPrefs.secondsFor(env.progress, _timeKey);

  bool get _musicOn => env.soundOn && McqPrefs.musicOn(env.progress, _quiet) && (env.hooks.music?.enabled() ?? false);

  void _setMusic() {
    final on = !_musicOn;
    if (on && !env.soundOn) env.toggleSound();
    McqPrefs.setMusic(env.progress, _quiet, on);
    env.commit();
    if (on) env.hooks.onMusicOn?.call();
    setState(() {});
  }

  Widget _playOptions() {
    final s = env.s;
    final music = env.hooks.music == null ? null : MusicChip(s: s, on: _musicOn, onTap: _setMusic);
    return Padding(
      key: const ValueKey('mcq_play_options'),
      padding: const EdgeInsets.only(bottom: 6),
      child: _fixed
          ? Align(alignment: Alignment.centerRight, child: music)
          : TimeChoiceRow(
              s: s,
              value: _time,
              bySubject: _mixed,
              trailing: music,
              onChanged: (v) {
                McqPrefs.save(env.progress, _timeKey, v);
                env.commit();
                setState(() {});
              },
            ),
    );
  }

  void _start({McqResume? resume}) {
    var items = [for (final it in _items) _inLang(it)];
    if (items.isEmpty && resume == null) return;
    var n = widget.request.roundSize ?? _count.clamp(1, items.length);
    // अधूरा MCQ: वही प्रश्न उसी क्रम में — हल हो चुके गिनती में (resumeFrom), बाक़ी आगे
    final seed = <(DrillItem, McqResumeEntry)>[];
    List<String> roundIds;
    if (resume != null) {
      final done = {for (final a in resume.answers) a.id: a};
      for (final a in resume.answers) {
        if (_byId(a.id) case final it?) seed.add((_inLang(it), a));
      }
      items = [
        for (final id in resume.ids)
          if (!done.containsKey(id))
            if (_byId(id) case final it?) _inLang(it),
      ];
      if (items.isEmpty) return;
      n = seed.length + items.length;
      roundIds = [for (final e in seed) e.$1.id, for (final it in items) it.id];
    } else {
      roundIds = [for (final it in items.where((i) => i.isValid).take(n)) it.id];
    }
    final store = _resumeStore;
    final key = widget.request.resumeKey;
    void onAnswers(List<McqResumeEntry> answers, bool done) {
      if (store == null || key == null) return;
      if (done) {
        store.clear(key);
      } else {
        store.write(McqResume(key: key, ids: roundIds, answers: answers, ts: DateTime.now().millisecondsSinceEpoch));
      }
    }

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
      timing: !_fixed,
      timeMixed: _mixed,
      timeChoice: _time,
      quiet: _quiet,
      fair: _fixed,
      accent: AC.blue,
      streakCoins: widget.request.streakCoins,
      musicStyle: widget.request.musicStyle,
      // दौर 2 (निदेशक, 20 दिसं): हर MCQ में एक ही लेआउट — प्रश्न नीचे, विकल्प ऊपर से गिरते
      rainOnly: true,
      questionLang: _lang,
      // फ़ोन-जाँच 3, खंड B: नतीजा-बॉक्स, पिछला/अगला, प्रश्न के नीचे हिं|EN; अधूरा MCQ का रिकॉर्ड
      mcqTools: true,
      marking: widget.request.marking,
      resumeFrom: seed,
      onAnswers: store == null || key == null ? null : onAnswers,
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
    // खंड C: फ़ोन की "एनिमेशन बंद" सेटिंग पर भी स्थिर (env.reduceMotion को ऐप भरता ही नहीं था — लूप चलते रहते)
    final still = env.reduceMotion || env.hooks.liteEffects || MediaQuery.disableAnimationsOf(context);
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
                if (r.typeIds != null && !_fixed && _visibleTypeIds(r).isNotEmpty) ...[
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
              color: Duo(0xF20E121B, 0xFFFFFDF6, 0xF2FFFFFF),
              border: Border(top: BorderSide(color: Duo(0x33E8B84A, 0x337A5A10, 0x331457B8))),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (items.isNotEmpty) _playOptions(),
                  // खंड C: दोनों बटनों के ऊपर एक पंक्ति — रिकॉर्ड करें, दोस्तों को शेयर करें
                  if (env.hooks.record.prepare != null && items.isNotEmpty) ...[
                    Row(
                      key: const ValueKey('mcq_share_line'),
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.videocam_rounded, size: 16, color: Duo(0xFFFF7A7A, 0xFFBD0505, 0xFFC02020)),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            s.t('mcqc.share_line'),
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            style: small.copyWith(fontSize: 12.5, color: const Duo(0xFFFFD6D6, 0xFFBD0505, 0xFFC02020), fontWeight: FontWeight.w700, height: 1.2),
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Icon(Icons.share_rounded, size: 15, color: Duo(0xFFFF7A7A, 0xFFBD0505, 0xFFC02020)),
                      ],
                    ),
                    const SizedBox(height: 7),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: _StartButton(key: const ValueKey('pr_start'), label: s.t('mcq2.start'), still: still, onTap: items.isEmpty || _busy ? null : _start),
                      ),
                      if (env.hooks.record.prepare != null && items.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        Expanded(child: _RecordPlayButton(label: s.t('mcq.record'), busy: _busy, still: still, onTap: _recordAndPlay)),
                      ],
                    ],
                  ),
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
      gradient: OpLinear(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: r.mistakesMode ? const [Duo(0xFF3A1A20, 0xFFF4E6E9, 0xFFE6EEFA), Duo(0xFF151A23, 0xFFFFFDF6, 0xFFFFFFFF)] : const [Duo(0xFF1C2A4A, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF151A23, 0xFFFFFDF6, 0xFFFFFFFF)],
      ),
      shadows: [OpGlow(color: AC.blue.withValues(alpha: 0.18), blurRadius: 14, spreadRadius: -4)],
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

  /// दिखने वाले प्रकार: [PracticeRequest.hideEmptyTypes] हो तो केवल वही जिनके प्रश्न हैं; एक ही बचे तो कुछ नहीं (चयन व्यर्थ)
  List<String> _visibleTypeIds(PracticeRequest r) {
    final all = r.typeIds ?? const <String>[];
    if (!r.hideEmptyTypes) return all;
    final have = [for (final t in all) if (_typeCount(t) > 0) t];
    return have.length <= 1 ? const <String>[] : have;
  }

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
          const SizedBox(height: 8),
          _TypeRow(
            key: const ValueKey('mcq_type_mix'),
            label: s.t(r.mistakesMode ? 'mcq3.mix_mistakes' : 'mcq3.mix'),
            count: mixN,
            selected: _types.isEmpty,
            mix: true,
            onTap: mixN == 0 ? null : () => _setTypes({}),
          ),
          for (final t in _visibleTypeIds(r))
            () {
              final n = _typeCount(t);
              return _TypeRow(
                key: ValueKey('mcq_type_$t'),
                color: kQTypeColors[t] ?? AC.blue,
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
          // खंड C: नीचे-दाएँ कोने में प्रश्नों की भाषा (तिरछा आयत) — इसी MCQ पर लागू
          const SizedBox(height: 8),
          Row(
            key: const ValueKey('mcq_lang_row'),
            children: [
              // निदेशक, 27 दिसं: "भाषा:" जैसा शब्द नहीं, सीधे "हिंदी" और "English"
              const Spacer(),
              _LangToggle(
                value: _lang,
                hi: s.t('mcqc.lang_hi'),
                en: s.t('mcqc.lang_en'),
                label: s.t('mcqc.lang'),
                onChanged: _bilingual ? (v) => setState(() => _lang = v) : null,
              ),
            ],
          ),
          const SizedBox(height: 7),
          // आयोग का नियम, शुरू में ही: "हर सही +2 · हर ग़लत −0.2 · छोड़ने पर 0"
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(key: const ValueKey('pr_marking'), mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.gavel_rounded, size: 16, color: AC.gold),
              const SizedBox(width: 6),
              Text(s.f('mk.right', {'r': McqMarking.fmt(r.marking.right)}), style: body.copyWith(fontSize: 13.5, color: AC.green, fontWeight: FontWeight.w800)),
              Text('  ·  ', style: body.copyWith(fontSize: 13.5)),
              Text(r.marking.wrong > 0 ? s.f('mk.wrong', {'w': r.marking.wrongText}) : s.t('mk.wrong0'),
                  style: body.copyWith(fontSize: 13.5, color: r.marking.wrong > 0 ? AC.red : AC.muted, fontWeight: FontWeight.w800)),
              if (r.marking.wrong > 0) Text('  ·  ${s.t('mk.skip')}', style: body.copyWith(fontSize: 13.5, color: AC.muted, fontWeight: FontWeight.w700)),
            ]),
          ),
          if (r.marking.note != null) Text(r.marking.note!, key: const ValueKey('pr_marking_note'), style: small.copyWith(color: AC.muted)),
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
      child: OpGesture(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _count = n),
        child: Container(
          height: Plain.h(36),
          constraints: const BoxConstraints(minWidth: 52),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: ShapeDecoration(
            color: sel ? Color.alphaBlend(AC.gold.withValues(alpha: 0.26), AC.card) : const Duo(0xE6151A23, 0xFFFFFDF6, 0xE6FFFFFF),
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
  static const _blue = Duo(0xFF3F8CFF, 0xFF3F8CFF, 0xFF1457B8);

  @override
  Widget build(BuildContext context) {
    final on = b.onTap != null;
    return Semantics(
      button: true,
      enabled: on,
      label: '${b.label}: ${b.value}',
      excludeSemantics: true,
      child: OpGesture(
        key: ValueKey('mcq_scope_${b.id ?? b.label}'),
        behavior: HitTestBehavior.opaque,
        onTap: on ? () => b.onTap!(context) : null,
        child: Opacity(
          opacity: on ? 1 : 0.55,
          child: Container(
            height: Plain.h(40),
            padding: const EdgeInsets.fromLTRB(16, 0, 14, 0),
            decoration: ShapeDecoration(
              shape: const SlantBorder(slant: 9, side: BorderSide(color: Duo(0xFF9CC4FF, 0xFF3A425E, 0xFF56657A), width: 1.2)),
              gradient: const OpLinear(colors: [Duo(0xFF5B9DFF, 0xFF5B9DFF, 0xFF1457B8), _blue]),
              shadows: [OpGlow(color: _blue.withValues(alpha: 0.30), blurRadius: 10, spreadRadius: -2), const OpGlow(color: Duo(0xFF1E4FA8, 0xFF1E4FA8, 0xFF1457B8), offset: Offset(0, 3))],
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 58,
                  child: Text(b.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: small.copyWith(color: const Duo(0xFFE3EEFF, 0xFF3A425E, 0xFFFFFFFF), fontWeight: FontWeight.w700, height: 1)),
                ),
                Expanded(
                  child: Text(
                    b.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: h3.copyWith(color: Colors.white, fontSize: 15.5, height: 1.1, shadows: const [OpTextGlow(color: Duo(0x55000000, 0x00000000), offset: Offset(0, 1), blurRadius: 2)]),
                  ),
                ),
                if (on) DropArrow(icon: Icons.arrow_drop_down_rounded, color: Plain.on ? Colors.white : G.hi, size: 26),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// खंड C (निदेशक, 20 दिसं: "हॉरिज़ॉन्टल पट्टियाँ कलरफ़ुल, 3D इफ़ेक्ट के साथ"): हर प्रश्न-प्रकार का अपना रंग।
/// रंग = अर्थ: लाल (ग़लती/ख़तरा) और सुनहरा (चुना/सिक्के) किसी प्रकार को नहीं दिए; "सब मिक्स" = सारे रंगों की पट्टी।
const kQTypeColors = <String, Color>{
  'simple': Duo(0xFF3F8CFF, 0xFF3F8CFF, 0xFF1457B8), // नीला
  'statement': Duo(0xFF14B8A6, 0xFF0C6A5F, 0xFF1457B8), // फ़िरोज़ी
  'negative': Duo(0xFFF97316, 0xFF9F4404, 0xFF1457B8), // नारंगी
  'match': Duo(0xFF8B5CF6, 0xFF8B5CF6, 0xFF1457B8), // बैंगनी
  'assertion': Duo(0xFFEC4899, 0xFFEC4899, 0xFF1457B8), // गुलाबी
  'sequence': Duo(0xFF22A06B, 0xFF22A06B, 0xFF1457B8), // हरा
  'numeric': Duo(0xFF6366F1, 0xFF6366F1, 0xFF1457B8), // जामुनी-नीला
  'picture': Duo(0xFF0EA5C6, 0xFF09677C, 0xFF1457B8), // आसमानी
};

/// प्रश्न-प्रकार की एक पंक्ति (≥40, तिरछी, 3D): अपने रंग का भराव (ऊपर हल्का → नीचे गहरा), ऊपर चमक-किनारा, नीचे गहरी परत
/// (3 dp "मोटाई")। चुना = सुनहरा किनारा + सुनहरी चमक + सुनहरा ☑; बाक़ी = वही रंग डिम (पाठ सफ़ेद, पढ़ने लायक)।
/// कोई प्रश्न नहीं (जल्द / "इसमें आपने ग़लती नहीं की") = और फीका, छूने पर कुछ नहीं।
class _TypeRow extends StatelessWidget {
  const _TypeRow({super.key, required this.label, required this.count, required this.selected, this.note, this.onTap, this.mix = false, this.color = AC.blue});
  final String label;
  final int count;
  final bool selected, mix;
  final String? note;
  final VoidCallback? onTap;
  final Color color;

  static const _base = Duo(0xFF141927, 0xFFFFFDF6, 0xFFFFFFFF);
  static const _shape = SlantBorder(slant: 9);

  /// लाइट: सादी सफ़ेद पंक्ति; चुनी हुई हल्की नीली
  Widget _plain(bool on) => Semantics(
        button: true,
        enabled: on,
        selected: selected,
        label: note == null ? '$label, $count' : '$label, $note',
        excludeSemantics: true,
        child: PlainTap(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: Plain.strip),
            margin: const EdgeInsets.only(bottom: 3),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: selected ? Plain.tint : Plain.white,
              borderRadius: opRadius(Plain.corner),
              border: Border.all(color: selected ? Plain.blue : Plain.line),
            ),
            child: Row(children: [
              _CheckBox(selected: selected),
              const SizedBox(width: 9),
              Expanded(
                flex: 3,
                child: Text(label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: body.copyWith(fontSize: 14, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: selected ? Plain.navy : on ? Plain.ink : Plain.muted, height: 1.15)),
              ),
              const SizedBox(width: 10),
              if (note != null)
                Expanded(
                  flex: 2,
                  child: Text(note!, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right, style: small.copyWith(fontSize: 12, color: Plain.muted, fontWeight: FontWeight.w600, height: 1.15)),
                )
              else
                Text('$count', style: numStyle(14, color: Plain.blue, weight: FontWeight.w700)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    if (Plain.on) return _plain(on);
    // डिम = रंग का गहरा रूप (अँधेरे में भी पढ़ने लायक); चुना = पूरा रंग
    final dim = !selected;
    Color tone(Color c) => dim ? Color.lerp(c, _base, on ? 0.52 : 0.72)! : c;
    final colors = mix
        ? [for (final c in kQTypeColors.values.take(6)) tone(c)]
        : [tone(G.lift(color, 0.22)), tone(color), tone(opShade(color, Colors.black, 0.30))];
    final edge = selected ? AC.gold : opShade(mix ? const Duo(0xFF9AA6C4, 0xFF4D5D84, 0xFF56657A) : color, Colors.white, 0.25).withValues(alpha: on ? 0.55 : 0.25);
    final depth = opShade(mix ? const Duo(0xFF3A3F66, 0xFFCDBF95, 0xFFD5DCE6) : color, Colors.black, 0.62);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        button: true,
        enabled: on,
        selected: selected,
        label: note == null ? '$label, $count' : '$label, $note',
        excludeSemantics: true,
        child: OpGesture(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Opacity(
            opacity: on ? 1 : 0.6,
            child: Container(
              // समीक्षा 13 🟠7: नाम 2 पंक्ति तक (कटे नहीं), कारण दाएँ अलग जगह (2 पंक्ति तक)
              constraints: BoxConstraints(minHeight: Plain.h(40)),
              decoration: ShapeDecoration(
                shape: _shape.copyWith(side: BorderSide(color: edge, width: selected ? 2 : 1)),
                gradient: mix
                    ? OpLinear(colors: colors)
                    : OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors, stops: const [0, 0.45, 1]),
                shadows: [
                  // नीचे की गहरी परत (3D मोटाई)
                  OpGlow(color: depth, offset: const Offset(0, 3)),
                  if (selected) OpGlow(color: AC.gold.withValues(alpha: 0.45), blurRadius: 12, spreadRadius: -2),
                ],
              ),
              child: Stack(
                fit: StackFit.passthrough, // वरना नाम 40 की पट्टी में ऊपर चिपकता है
                children: [
                  // ऊपर का चमक-किनारा + ऊपरी आधे पर हल्की परत (उभरा हुआ)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: IgnorePointer(
                      child: ClipPath(
                        clipper: const ShapeBorderClipper(shape: _shape),
                        child: Container(
                          height: 16,
                          decoration: BoxDecoration(
                            gradient: OpLinear(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.white.withValues(alpha: selected ? 0.34 : 0.16), Colors.white.withValues(alpha: 0)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (mix)
                    // सब मिक्स: बहुरंगी पर पाठ साफ़ दिखे — हल्की गहरी परत
                    Positioned.fill(child: IgnorePointer(child: ClipPath(clipper: const ShapeBorderClipper(shape: _shape), child: ColoredBox(color: Colors.black.withValues(alpha: 0.18))))),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 5, 14, 5),
                    child: Row(
                      children: [
                        _CheckBox(selected: selected),
                        const SizedBox(width: 9),
                        Expanded(
                          flex: 3,
                          child: Text(
                            label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: body.copyWith(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: mix ? Colors.white : on ? G.hi : const Duo(0xFFC9CFDD, 0xFF3A425E, 0xFF56657A),
                              height: 1.1,
                              shadows: const [OpTextGlow(color: Duo(0x99000000, 0x00000000), offset: Offset(0, 1), blurRadius: 2)],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        if (note != null)
                          Expanded(
                            flex: 2,
                            child: Text(note!, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right, style: small.copyWith(color: const Duo(0xFFC9CFDD, 0xFF3A425E, 0xFF56657A), fontWeight: FontWeight.w700, height: 1.15)),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                            decoration: ShapeDecoration(
                              shape: SlantBorder(slant: 5, side: BorderSide(color: selected ? AC.gold : G.hi.withValues(alpha: 0.25))),
                              color: const Duo(0x52000000, 0xB3FFFDF6, 0xB3FFFFFF),
                            ),
                            child: Text('$count', style: numStyle(14, color: selected ? const Duo(0xFFFFE08A, 0xFF775903, 0xFF1457B8) : G.hi, weight: FontWeight.w800)),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// चुनाव का ☐/☑ — चुना = सुनहरा भरा (गाढ़ा ✓), बाक़ी = सफ़ेद किनारा
class _CheckBox extends StatelessWidget {
  const _CheckBox({required this.selected});
  final bool selected;
  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    decoration: ShapeDecoration(
      shape: ChamferShape(cut: 4, side: BorderSide(color: selected ? const Duo(0xFFFFE08A, 0xFF775903, 0xFF1457B8) : G.hi.withValues(alpha: 0.75), width: 1.5)),
      color: selected ? const Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8) : const Duo(0x40000000, 0x99FFFDF6, 0x99FFFFFF),
    ),
    child: selected ? const Icon(Icons.check_rounded, size: 16, color: Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF)) : null,
  );
}

/// खंड C: प्रश्नों की भाषा — दो छोटे तिरछे खाने "हिं | EN" (चुना = सुनहरा, दूसरा डिम)। [onChanged] null = दूसरी भाषा
/// के प्रश्न ही नहीं (फीका)।
class _LangToggle extends StatelessWidget {
  const _LangToggle({required this.value, required this.hi, required this.en, required this.label, this.onChanged});
  final String value, hi, en, label;
  final ValueChanged<String>? onChanged;

  Widget _cell(String id, String text) {
    final sel = value == id;
    return Semantics(
      button: true,
      selected: sel,
      enabled: onChanged != null,
      label: '$label: $text',
      excludeSemantics: true,
      child: OpGesture(
        key: ValueKey('mcq_lang_$id'),
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null || sel ? null : () => onChanged!(id),
        child: Container(
          height: 32,
          constraints: const BoxConstraints(minWidth: 46),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: ShapeDecoration(
            shape: SlantBorder(slant: 7, side: BorderSide(color: sel ? AC.gold : AC.line, width: sel ? 1.6 : 1)),
            gradient: sel ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFFFFE08A, 0xFFFFE08A, 0xFF1457B8), Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8), Duo(0xFFC9962A, 0xFFC9962A, 0xFF1457B8)]) : null,
            color: sel ? null : const Duo(0xE6151A23, 0xFFFFFDF6, 0xE6FFFFFF),
            shadows: sel ? [OpGlow(color: AC.gold.withValues(alpha: 0.35), blurRadius: 8, spreadRadius: -2)] : null,
          ),
          child: Center(
            widthFactor: 1,
            child: Text(text, style: body.copyWith(fontSize: 14, fontWeight: FontWeight.w900, height: 1.1, color: sel ? const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF) : AC.text)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Opacity(
    key: const ValueKey('mcq_lang'),
    opacity: onChanged == null ? 0.5 : 1,
    child: Row(mainAxisSize: MainAxisSize.min, children: [_cell('hi', hi), const SizedBox(width: 4), _cell('en', en)]),
  );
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
      gradient: OpLinear(colors: [Duo(0xFFFF5A5A, 0xFFFF5A5A, 0xFFC62828), Color(0xFFC62828)]),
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
    backgroundColor: const Duo(0xFF070A12, 0xFF070A12, 0xFFF3F6FA),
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
            CustomPaint(painter: _CountGlow(t: widget.still ? 0.5 : f, color: [Plain.on ? Plain.green : AC.gold.pg, const Duo(0xFF4FD1FF, 0xFF4FD1FF, 0xFF157A3C), const Duo(0xFFFF5AA5, 0xFFFF5AA5, 0xFF157A3C)][i])),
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
                    color: const Duo(0xFFFFE08A, 0xFFFFE08A, 0xFF1457B8),
                    shadows: [OpTextGlow(color: AC.gold.withValues(alpha: glow), blurRadius: 40), const OpTextGlow(color: Duo(0xFF7A5A12, 0xFF7A5A12, 0xFF1457B8), offset: Offset(0, 6))],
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
                style: h2.copyWith(color: G.hi.pg.withValues(alpha: 0.85), letterSpacing: 1.2),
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
        ..color = color.withValues(alpha: Plain.on ? 1 : 0.55 * (1 - t)),
    );
    canvas.drawCircle(c, size.shortestSide * 0.3, Paint()..shader = OpRadial(colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: size.shortestSide * 0.3)));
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
    final ink = on ? const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF) : AC.muted;
    final content = SizedBox(
      height: Plain.h(44),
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
            gradient: on ? const OpLinear(colors: [Duo(0xFFFFE08A, 0xFFFFE08A, 0xFF1457B8), Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8), Duo(0xFFC9962A, 0xFFC9962A, 0xFF1457B8)], begin: Alignment.topCenter, end: Alignment.bottomCenter) : null,
            color: on ? null : AC.line,
            shadows: on ? [OpGlow(color: AC.gold.withValues(alpha: 0.35), blurRadius: 12, spreadRadius: -2)] : null,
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
                                      gradient: OpLinear(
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

/// "रिकॉर्ड करके खेलें" — खंड C (निदेशक, 20 दिसं: "कंप्लीट रेड, स्पेशल इफ़ेक्ट्स ताकि टच करने का मन करे"): पूरा लाल भरा,
/// तिरछा, 44 ऊँचा, सफ़ेद पाठ। एक ही लूप (2.4 s) से: तिरछी चमक-रेखा का गुज़रना + हल्की धड़कन (1 → 1.03) + साँस लेती लाल
/// चमक + धड़कता सफ़ेद रिकॉर्ड-बिंदु। "एनिमेशन बंद"/हल्के इफ़ेक्ट = स्थिर (चमक स्थिर, कोई गति नहीं)।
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
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  static const _shape = SlantBorder(slant: 7);
  static const _red = Duo(0xFFE5252A, 0xFFE5252A, 0xFFC62828);

  @override
  void initState() {
    super.initState();
    if (!widget.still) _loop.repeat();
  }

  @override
  void didUpdateWidget(_RecordPlayButton old) {
    super.didUpdateWidget(old);
    if (!widget.still && !_loop.isAnimating) _loop.repeat();
    if (widget.still && _loop.isAnimating) _loop.stop();
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    excludeSemantics: true,
    child: AnimatedBuilder(
      animation: _loop,
      builder: (context, child) {
        final v = _loop.value;
        // धड़कन: दो बार की हल्की थाप जैसी नहीं — एक कोमल साँस (sin)
        final beat = widget.still ? 0.5 : 0.5 - 0.5 * math.cos(2 * math.pi * v);
        final scale = 1 + 0.03 * beat;
        // चमक-रेखा: चक्कर के 50–95% में बाएँ से दाएँ (स्टार्ट बटन की चमक 0–55% में — दोनों एक साथ नहीं)
        final t = widget.still ? -1.0 : ((v - 0.5) / 0.45);
        return Transform.scale(
          scale: scale,
          child: DecoratedBox(
            key: const ValueKey('mcq_record_glow'),
            decoration: ShapeDecoration(
              shape: _shape,
              shadows: [
                OpGlow(color: const Duo(0xFF6E0A0D, 0xFFF6C1C2, 0xFFFDEBEA), offset: const Offset(0, 3)),
                OpGlow(color: const Duo(0xFFFF3B3B, 0xFFFF3B3B, 0xFFC62828).withValues(alpha: 0.35 + 0.35 * beat), blurRadius: 10 + 8 * beat, spreadRadius: -1 + 2 * beat),
              ],
            ),
            child: Material(
              color: _red,
              shape: const SlantBorder(slant: 7, side: BorderSide(color: Duo(0xFFFF8A8A, 0xFFBD0505, 0xFFC02020), width: 1.2)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('mcq_record'),
                onTap: widget.busy ? null : widget.onTap,
                splashColor: G.hi24,
                child: Stack(
                  children: [
                    // ऊपर हल्की चमक (उभरा 3D), नीचे गहरा लाल
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: OpLinear(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.white.withValues(alpha: 0.22), Colors.white.withValues(alpha: 0), Colors.black.withValues(alpha: 0.18)],
                              stops: const [0, 0.5, 1],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (t > 0 && t < 1)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: DecoratedBox(
                            key: const ValueKey('mcq_record_shine'),
                            decoration: BoxDecoration(
                              gradient: OpLinear(
                                begin: Alignment(-1.6 + 3.2 * t - 0.45, -1),
                                end: Alignment(-1.6 + 3.2 * t + 0.45, 1),
                                colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: 0.5), Colors.white.withValues(alpha: 0)],
                              ),
                            ),
                          ),
                        ),
                      ),
                    child!,
                  ],
                ),
              ),
            ),
          ),
        );
      },
      child: SizedBox(
        height: Plain.h(44),
        // समीक्षा 10: 320 पर "Record and play" दाएँ तिरछे किनारे को न छुए — तिरछेपन (7) जितनी और जगह दोनों ओर
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.busy)
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.2, color: G.hi))
              else
                AnimatedBuilder(
                  animation: _loop,
                  builder: (_, _) {
                    final b = widget.still ? 1.0 : (0.5 - 0.5 * math.cos(4 * math.pi * _loop.value));
                    return Container(
                      key: const ValueKey('mcq_record_dot'),
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle, // oval-ok: रिकॉर्डिंग का सूचक-बिंदु
                        color: Colors.white,
                        border: Border.all(color: const Duo(0xFF8E1F1F, 0xFF8E1F1F, 0xFFC02020), width: 2.5 - 1.0 * b),
                        boxShadow: [OpGlow(color: Colors.white.withValues(alpha: 0.6 * b), blurRadius: 3 + 6 * b, spreadRadius: 0.5 * b)],
                      ),
                    );
                  },
                ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    style: h3.copyWith(fontSize: 15.5, color: Colors.white, fontWeight: FontWeight.w900, shadows: const [OpTextGlow(color: Duo(0x88000000, 0x00000000), offset: Offset(0, 1), blurRadius: 2)]),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// फ़ोन-जाँच 3 (निदेशक, 20 दिसं), खंड B: अधूरे MCQ का छोटा पॉपअप — "आप प्रश्न 5 तक कर चुके हैं, प्रश्न 6 से आगे करें"
/// [नए सिरे से] [आगे करें]। true = आगे करें, false = नए सिरे से, null = बंद किया (रिकॉर्ड वैसा ही)। ऐप का परीक्षा-runner भी यही बुलाता है।
Future<bool?> showMcqResumeDialog(BuildContext context, ArcadeStrings s, {required int done}) => showDialog<bool>(
  context: context,
  barrierColor: const Color(0xB3000000),
  builder: (c) => Dialog(
    key: const ValueKey('mcq_resume'),
    backgroundColor: Colors.transparent, shape: Plain.on ? const RoundedRectangleBorder() : null,
    elevation: 0,
    insetPadding: const EdgeInsets.symmetric(horizontal: 22),
    child: Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: ShapeDecoration(
        gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF1C2638, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF111723, 0xFFFFFDF6, 0xFFFFFFFF)]),
        shape: ChamferShape(cut: 12, side: BorderSide(color: AC.gold.withValues(alpha: 0.85), width: 1.6)),
        shadows: [OpGlow(color: AC.gold.withValues(alpha: 0.25), blurRadius: 18, spreadRadius: -4)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.history_rounded, color: Plain.on ? Plain.red : AC.gold, size: 20),
              const SizedBox(width: 6),
              Expanded(child: Text(s.t('mrb.resumeT'), style: h3.copyWith(fontSize: 16, color: Plain.on ? Plain.red : AC.gold))),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            s.f('mrb.resume', {'n': done, 'm': done + 1}),
            key: const ValueKey('mcq_resume_text'),
            style: body.copyWith(fontSize: 16, fontWeight: FontWeight.w700, height: 1.4),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _ResumeBtn(key: const ValueKey('mcq_resume_fresh'), label: s.t('mrb.fresh'), gold: false, onTap: () => Navigator.of(c).pop(false))),
              const SizedBox(width: 8),
              Expanded(child: _ResumeBtn(key: const ValueKey('mcq_resume_go'), label: s.t('mrb.go'), gold: true, onTap: () => Navigator.of(c).pop(true))),
            ],
          ),
        ],
      ),
    ),
  ),
);

class _ResumeBtn extends StatelessWidget {
  const _ResumeBtn({super.key, required this.label, required this.gold, required this.onTap});
  final String label;
  final bool gold;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: OpGesture(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: Plain.h(42),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: ShapeDecoration(
          gradient: gold ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFFFFE08A, 0xFFFFE08A, 0xFF1457B8), Duo(0xFFFFC23A, 0xFFFFC23A, 0xFF1457B8)]) : null,
          color: gold ? null : const Duo(0xFF16233A, 0xFFF4EBD3, 0xFFF3F6FA),
          shape: SlantBorder(slant: 9, side: gold ? BorderSide.none : BorderSide(color: AC.blue.withValues(alpha: 0.75), width: 1.3)),
          shadows: gold ? const [OpGlow(color: Duo(0xFF6B4A0C, 0xFF6B4A0C, 0xFF1457B8), offset: Offset(0, 3))] : null,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, maxLines: 1, style: body.copyWith(fontSize: 15, fontWeight: FontWeight.w900, color: gold ? const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF) : AC.text)),
        ),
      ),
    ),
  );
}
