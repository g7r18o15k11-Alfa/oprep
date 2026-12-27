import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:oprep_avatar/oprep_avatar.dart' show WarriorLevel;

import '../audio/arcade_sound.dart';
import '../audio/sfx_synth.dart';
import '../core/catalog.dart';
import '../core/hooks.dart';
import '../drill/drill.dart';
import '../core/mission.dart';
import '../core/models.dart';
import '../core/progress.dart';
import '../strings.dart';

/// Active-time clock (pauses when the app is in the background or a game is paused).
class ActiveClock {
  ActiveClock({DateTime Function()? now}) : _now = now ?? DateTime.now;
  final DateTime Function() _now;
  Duration _acc = Duration.zero;
  DateTime? _since;

  bool get running => _since != null;
  void start() => _since ??= _now();
  void pause() {
    if (_since == null) return;
    _acc += _now().difference(_since!);
    _since = null;
  }

  Duration get elapsed => _since == null ? _acc : _acc + _now().difference(_since!);
  int get seconds => elapsed.inSeconds;

  /// For tests / previews.
  void add(Duration d) => _acc += d;
}

/// Everything a game screen needs from the host, plus the session's running totals.
class ArcadeEnv {
  ArcadeEnv({
    required this.gameId,
    required this.lang,
    required this.progress,
    this.onProgress,
    this.warriorLevel = WarriorLevel.bronze,
    this.equipped = const {},
    this.questionSource,
    ArcadeSound? sound,
    this.chargeHook,
    this.chargePreview,
    this.funSecondsLeft,
    this.missionTask,
    DateTime? now,
    this.haptics = true,
    int? seed,
    this.reduceMotion = false,
    this.previousBest = 0,
    this.onResult,
    this.hooks = const ArcadeStudyHooks(),
  }) : s = ArcadeStrings(lang),
       sound = sound ?? const SilentArcadeSound(),
       now = now ?? DateTime.now(),
       rnd = Random(seed),
       clock = ActiveClock();

  final String gameId;
  final String lang;
  final ArcadeStrings s;

  /// Working copy; mutate, then [commit].
  final ArcadeProgress progress;
  final ValueChanged<ArcadeProgress>? onProgress;
  final WarriorLevel warriorLevel;
  final Set<String> equipped;
  final ArcadeQuestionSource? questionSource;
  final ArcadeSound sound;

  /// Asks the host to spend energy for [mode]; null = always free.
  final Future<bool> Function(ArcadePlayMode mode)? chargeHook;

  /// Coins [mode] will cost now (after Pro / trial rules), for labels.
  final int Function(ArcadePlayMode mode)? chargePreview;

  /// Fun games: seconds of fun time left today (null = no cap).
  final int? funSecondsLeft;

  /// Non-null in mission mode.
  final ArcadeMissionTask? missionTask;
  final DateTime now;
  final bool haptics;
  final bool reduceMotion;
  final int previousBest;

  /// Called with each finished play (fun games) or once per session (learning games).
  final void Function(ArcadeResult result)? onResult;

  /// Speech, mistake/mastery callbacks, host decks, exam pace, power-ups…
  final ArcadeStudyHooks hooks;
  final Random rnd;
  final ActiveClock clock;

  // ---- session totals ----
  int correct = 0;
  int wrong = 0;
  int score = 0;
  bool missionDone = false;
  bool timeUp = false;
  final Map<String, Object?> detail = {};
  final List<Map<String, Object?>> activities = [];
  final StreamController<void> _missionEvents = StreamController.broadcast();

  bool get isMission => missionTask != null;
  bool get soundOn => progress.soundOn;
  ArcadeGameInfo get info => arcadeGame(gameId);

  /// v0.3.4: this game's name for the recording intro.
  ArcadePlayInfo get playInfo =>
      ArcadePlayInfo(gameId: gameId, titleHi: const ArcadeStrings('hi').t('g.$gameId'), titleEn: const ArcadeStrings('en').t('g.$gameId'));

  /// v0.3.4: the host's "रिकॉर्ड करें" button for a start screen ([] when the host has none).
  List<Widget> recordAction(BuildContext context, [ArcadePlayInfo? info]) {
    final b = hooks.record.button;
    return b == null ? const [] : [b(context, info ?? playInfo)];
  }

  /// Fires once when the mission rule is met.
  Stream<void> get missionEvents => _missionEvents.stream;

  void commit() => onProgress?.call(progress.copy());

  void toggleSound() {
    progress.soundOn = !progress.soundOn;
    commit();
  }

  /// v0.3.4: the music ducks under every jingle/fanfare.
  static const _stingers = {Sfx.jingle0, Sfx.jingle1, Sfx.jingle2, Sfx.jingle3, Sfx.jingle4, Sfx.jingleBig, Sfx.afsos, Sfx.fanfare, Sfx.win, Sfx.clap};

  void sfx(Sfx s) {
    if (!soundOn) return;
    if (_stingers.contains(s)) hooks.music?.duck();
    sound.play(s);
  }

  void good() {
    sfx(Sfx.jingle0);
    if (haptics) HapticFeedback.lightImpact();
  }

  void bad() {
    sfx(Sfx.afsos);
    if (haptics) HapticFeedback.mediumImpact();
  }

  /// Right answer in a drill: deep thump (pitch rises with [tier]) + a heavy haptic thump.
  /// `HapticFeedback` needs no VIBRATE permission (custom patterns would).
  void thump(int tier, {bool milestone = false}) {
    // v0.3.4 (निदेशक): सही पर छोटी achievement-धुन (लड़ी के साथ ऊँची), पड़ाव पर बड़ी धुन
    sfx(milestone ? Sfx.jingleBig : jingleFor(tier));
    if (haptics) milestone ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact();
  }

  /// Wrong answer in a drill: soft low buzz + a light tick.
  void buzz() {
    sfx(Sfx.afsos);
    if (haptics) HapticFeedback.lightImpact();
  }

  /// अभी कौन-सा स्पीकर-बटन बोल रहा है (बटन की id); null = कोई नहीं
  final ValueNotifier<String?> speaking = ValueNotifier(null);
  int _sayTok = 0;

  /// 🔊 बटन: पहली बार = बोलो, वही बटन दोबारा = तुरंत चुप। बोलते समय संगीत धीमा।
  Future<void> toggleSay(String id, String text, String voice) async {
    final sp = hooks.speak;
    if (sp == null) return;
    if (speaking.value == id) return hush();
    await hush();
    if (_gone || text.trim().isEmpty) return;
    final tok = ++_sayTok;
    speaking.value = id;
    hooks.music?.dim(true);
    try {
      await sp(text, voice);
    } catch (_) {}
    if (tok == _sayTok && !_gone) {
      speaking.value = null;
      hooks.music?.dim(false);
    }
  }

  bool _gone = false;

  /// Speaks [text] (if the host gave a voice and sound is on). Never throws.
  Future<void> say(String text, String voice) async {
    final sp = hooks.speak;
    if (sp == null || !soundOn || text.trim().isEmpty) return;
    try {
      await sp(text, voice);
    } catch (_) {}
  }

  /// Stops the current speech (if the host can). Never throws.
  Future<void> hush() async {
    if (!_gone && speaking.value != null) {
      _sayTok++;
      speaking.value = null;
      hooks.music?.dim(false);
    }
    final st = hooks.stopSpeech;
    if (st == null) return;
    try {
      await st();
    } catch (_) {}
  }

  int _minutesReported = 0;

  /// Fires `onActiveMinute` once per full active minute (called by the shell's 10 s tick).
  void tickMinutes() {
    final m = clock.seconds ~/ 60;
    if (m > _minutesReported) {
      _minutesReported = m;
      hooks.onActiveMinute?.call(gameId, m);
    }
  }

  /// Reports a wrong answer to the host's mistake diary.
  void mistake(DrillItem it, {String? chosen, int ms = 0}) => hooks.onMistake?.call(
    ArcadeMistake(
      gameId: gameId,
      itemId: it.id,
      prompt: it.prompt,
      answer: it.answer,
      subject: it.subject,
      options: it.options,
      chosen: chosen,
      deckId: it.deckId,
      ref: it.ref,
      explanation: it.explanation ?? it.rule,
      ms: ms,
    ),
  );

  /// Mission mode: free until the mission is done. Otherwise the host's hook decides.
  Future<bool> charge(ArcadePlayMode mode) async {
    if (isMission && !missionDone) return true;
    return chargeHook == null ? true : await chargeHook!(mode);
  }

  void checkMission({bool testFinished = false}) {
    if (!isMission || missionDone) return;
    if (testFinished || clock.seconds >= kMissionMinutes * 60) {
      missionDone = true;
      _missionEvents.add(null);
    }
  }

  bool get funTimeOver => funSecondsLeft != null && clock.seconds >= funSecondsLeft!;

  int _playStart = 0;
  bool _reported = false;

  /// Fun games: start counting a new play (after "play again").
  void beginPlay() {
    _playStart = clock.seconds;
    correct = 0;
    wrong = 0;
    score = 0;
    detail.clear();
    _reported = false;
  }

  /// Sends the current play/session to the host once.
  void report({bool? isBest}) {
    if (_reported) return;
    _reported = true;
    final r = result(isBest: isBest);
    lastResult = r;
    progress.recordBest(gameId, score);
    commit();
    onResult?.call(r);
  }

  bool get reported => _reported;

  /// The last reported play/session.
  ArcadeResult? lastResult;

  ArcadeResult result({bool? isBest}) {
    final prev = max(previousBest, progress.best[gameId] ?? 0);
    final best = isBest ?? (score > prev && score > 0);
    return ArcadeResult(
      gameId: gameId,
      score: score,
      correct: correct,
      wrong: wrong,
      durationSeconds: clock.seconds - _playStart,
      isBest: best,
      countsAsStudy: info.isLearning,
      missionDone: missionDone,
      timeUp: timeUp,
      detail: {...detail, if (activities.isNotEmpty) 'activities': activities},
    );
  }

  void dispose() {
    _gone = true;
    _missionEvents.close();
    speaking.dispose();
  }
}
