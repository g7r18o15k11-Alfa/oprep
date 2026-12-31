import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../audio/game_music.dart';
import '../drill/drill.dart';
import '../drill/engine.dart';
import '../drill/pace.dart';
import '../ui/rough_panel.dart' show RoughStore;

/// Builds the app's own question body (e.g. its `QuestionBody` with the two-column match
/// layout) for the static arena. [item.body] carries what the app put in `PracticeQuestion.body`.
typedef ArcadeQuestionBuilder = Widget? Function(BuildContext context, DrillItem item, String lang);

/// The host's view of one option ([index] in [item.options]) when it is a match/sequence code ("A-3, B-1 …"):
/// equal cells instead of plain text. null = the option is ordinary text.
typedef ArcadeOptionBuilder = Widget? Function(BuildContext context, DrillItem item, int index, String lang, Color color, double size);

/// After the answer: the right pairs of a match question face to face, the student's wrong pair in red
/// ([chosen] = index in [item.options], null = not answered). null = not a match question.
typedef ArcadeAnswerBuilder = Widget? Function(BuildContext context, DrillItem item, String lang, int? chosen);

/// Everything app-specific the study games need, in one bundle. All optional: without it
/// the games still run (no speech, built-in decks only, fact timers).
class ArcadeStudyHooks {
  const ArcadeStudyHooks({
    this.speak,
    this.stopSpeech,
    this.onMistake,
    this.onQuestionResult,
    this.onMastered,
    this.onActiveMinute,
    this.drillSources = const [],
    this.examPace,
    this.qtypeTimes = const QTypeTimes(),
    this.powerUps = const {},
    this.onUsePowerUp,
    this.questionBuilder,
    this.optionBuilder,
    this.answerBuilder,
    this.reviewBuilder,
    this.liteEffects = false,
    this.studyFirst,
    this.onRoundEnd,
    this.record = const ArcadeRecordHooks(),
    this.music,
    this.guideButton,
    this.favorites,
    this.rough,
    this.roughMeta,
    this.reviewMore,
    this.onMusicOn,
    this.gestureExclude,
  });

  /// 27 दिसं: ⭐ पसंदीदा प्रश्न (null = इस host/खेल में नहीं)
  final FavoriteHook? favorites;

  /// रफ़ काम के पन्ने, प्रश्न-id से (null = हत्था नहीं)
  final RoughStore? rough;

  /// पन्ने की पहचान (विषय, टॉपिक, प्रश्न-id)
  final Map<String, String> Function(DrillItem item)? roughMeta;

  /// नतीजे की सूची में खुले प्रश्न के नीचे host का अपना हिस्सा (जुड़े तथ्य, "AI टीचर से समझें")
  final Widget? Function(BuildContext context, DrillItem item, {String? chosen, required String lang})? reviewMore;

  /// छात्र ने खेल में ♪ से संगीत चालू किया: host अपनी रुकावट (सेटिंग / रिकॉर्डिंग की पसंद) हटाए
  final VoidCallback? onMusicOn;

  /// Android का "किनारे से वापस" इशारा इस जगह पर न चले (रफ़ का हत्था/पैनल); null = सामान्य। माप logical px में।
  final void Function(Rect? r)? gestureExclude;

  /// The host's voice-guide button for a screen header (🔊 replay; the host also plays the screen's intro the
  /// first time). Screen ids: 'mcq' = the MCQ test start page. null = no button.
  final Widget Function(String screenId)? guideButton;

  /// v0.3.4: record entry on start screens, popup/intro before play, outro/share after, pause sync.
  final ArcadeRecordHooks record;

  /// v0.3.4: background music for MCQ games (null = none; the host respects its "खेल का संगीत" switch).
  final GameMusic? music;

  /// v0.3.2: after a weak round (below 70% or several timeouts) — the app's matching Essential Kit deck
  /// ("पहले ये याद कर लें → OP Essential Kit: वर्ग 1–30"); null = none.
  final StudyFirst? Function(StudyFirstQuery q)? studyFirst;

  /// v0.3.2: every finished round (the app keeps per-deck accuracy for its suggestions).
  final void Function(StudyFirstQuery q)? onRoundEnd;

  /// Text-to-speech (flutter_tts in the app): `speak(text, 'en-IN' | 'hi-IN')`.
  final ArcadeSpeak? speak;

  /// v0.3.4: stop whatever is being spoken — called when the next question appears, on pause and when the game closes
  /// (निदेशक: अगला प्रश्न आने या स्क्रीन बदलने पर पिछली आवाज़ बंद हो)।
  final Future<void> Function()? stopSpeech;

  /// Every wrong / timed-out answer → mistake diary + 1/3/7-day spaced review.
  final void Function(ArcadeMistake mistake)? onMistake;

  /// Every answered item (right or wrong) → mastery, coins, attempt history.
  final void Function(DrillQuestionResult result)? onQuestionResult;

  /// Items the student now knows (3 fast right answers on 3 different days).
  final void Function(ArcadeMastered mastered)? onMastered;

  /// Each full ACTIVE minute in a study game (pauses excluded): live 4-hour-goal display.
  /// Study time is still credited once from `ArcadeResult` (do not add both).
  final void Function(String gameId, int minutes)? onActiveMinute;

  /// Host decks for फ़ास्ट-फ़ायर (Essential Kit decks, one-liners, MCQ sets).
  final List<DrillSource> drillSources;

  /// The selected exam's pace (duration ÷ questions). Exam-type items use it as the timer.
  final ExamPace? examPace;
  final QTypeTimes qtypeTimes;

  /// Power-ups the student owns (bought ONLY with study coins in the app, never sold).
  final Map<PowerUp, int> powerUps;

  /// Spend one power-up; return false to refuse.
  final Future<bool> Function(PowerUp p)? onUsePowerUp;
  final ArcadeQuestionBuilder? questionBuilder;
  final ArcadeOptionBuilder? optionBuilder;
  final ArcadeAnswerBuilder? answerBuilder;

  /// Same as [questionBuilder], small, for the result list (statements/lists stay formatted there too).
  final ArcadeQuestionBuilder? reviewBuilder;

  /// Fewer particles, no parallax (cheap phones). Reduced motion is also respected.
  final bool liteEffects;
}

/// What a finished round was about (source id + the deck ids its items carried + how it went).
class StudyFirstQuery {
  const StudyFirstQuery({required this.sourceId, required this.deckIds, required this.accuracy, required this.timeouts, required this.answered});
  final String sourceId;
  final Set<String> deckIds;
  final double accuracy;
  final int timeouts, answered;
}

/// The suggestion card: "पहले ये याद कर लें → [title] (पढ़ें)"; [open] opens that deck's सीखें / flashcards.
class StudyFirst {
  const StudyFirst({required this.title, required this.open});
  final String title;
  final VoidCallback open;
}

/// v0.3.4: which game-style MCQ is starting (for the recording intro "बिहार पुलिस सिपाही · प्रश्न-बारिश").
class ArcadePlayInfo {
  const ArcadePlayInfo({required this.gameId, required this.titleHi, required this.titleEn, this.challenge = false, this.maxCount});

  /// `practice`, `word_rain`, `math_rain`, `fast_fire`, `challenge`…
  final String gameId;
  final String titleHi, titleEn;
  final bool challenge;

  /// v0.3.7: this round's question count can be chosen (1…[maxCount]) — the recording sheet then offers
  /// "कितने प्रश्न? 10 · 20 · कस्टम". null = fixed (other games, challenges).
  final int? maxCount;
  String title(String lang) => lang == 'en' ? titleEn : titleHi;
}

/// v0.3.4: one finished round (game points only — never mock/test marks).
class ArcadePlaySummary {
  const ArcadePlaySummary({
    required this.info,
    required this.points,
    required this.correct,
    required this.answered,
    required this.seconds,
    required this.bestStreak,
    this.newBest = false,
    this.levelUp = false,
  });
  final ArcadePlayInfo info;
  final int points, correct, answered, seconds, bestStreak;

  /// new personal best score in this game/set
  final bool newBest;

  /// stage unlocked / level-up
  final bool levelUp;
  double get accuracy => answered == 0 ? 0 : correct / answered;

  /// a "big achievement" (director): new best, 10 in a row, level-up
  bool get big => newBest || bestStreak >= 10 || levelUp;
}

/// ⭐ पसंदीदा प्रश्न: host के भंडार से
class FavoriteHook {
  const FavoriteHook({required this.isFav, required this.toggle});
  final bool Function(DrillItem item) isFav;

  /// नई हालत लौटाता है
  final bool Function(DrillItem item) toggle;
}

/// फ़ोन की घंटी या कॉल चल रही है (host बताता है): खेल उसी क्षण रुके। ऐप सामने ही रहे (घंटी ऊपर की पट्टी में) तब lifecycle नहीं बदलता।
class ArcadeCalls {
  ArcadeCalls._();
  static final ValueNotifier<bool> on = ValueNotifier(false);
}

/// v0.3.4 recording hooks. All optional; without them games run exactly as before.
class ArcadeRecordHooks {
  const ArcadeRecordHooks({this.button, this.beforePlay, this.onPlayEnd, this.onPlayLeave, this.pauseRequests, this.onGamePause, this.questionCount, this.prepare, this.freeze, this.tutor});

  /// "लंबा वीडियो" रिकॉर्डिंग चल रही है: अगला प्रश्न केवल छूने पर; मान = घड़ी चालू या बंद। null = सामान्य
  final ValueListenable<bool?>? tutor;

  /// 27 दिसं (निदेशक): रिकॉर्डिंग बंद हुई (बटन से या अपने-आप) → हर बढ़त पर खेल उसी क्षण रुके और छात्र के "आगे खेलें" तक रुका रहे
  final ValueListenable<int>? freeze;

  /// v0.3.8: "रिकॉर्ड करके खेलें" on the MCQ start window — the host shows its recording settings; true = confirmed
  /// (recording armed), and the page starts the game at once (no further window).
  final Future<bool> Function(BuildContext context, ArcadePlayInfo info)? prepare;

  /// v0.3.7: the question count picked in the host's recording sheet (null = none picked). The start page
  /// follows it, and a countable round ([ArcadePlayInfo.maxCount]) uses it once [beforePlay] returns.
  final ValueListenable<int?>? questionCount;

  /// The camcorder button the host shows on start screens ("रिकॉर्ड करें").
  final Widget Function(BuildContext context, ArcadePlayInfo info)? button;

  /// Awaited before the first item of a round (popup → sheet → consent → intro). Must never throw.
  final Future<void> Function(BuildContext context, ArcadePlayInfo info)? beforePlay;

  /// Round finished (result card is showing): outro → stop → share. Not awaited by the game.
  final void Function(ArcadePlaySummary summary)? onPlayEnd;

  /// Play page closed (back / exit) — the host stops and saves a running recording.
  final VoidCallback? onPlayLeave;

  /// true = the host's recorder bar asked to pause; false = resume. The game pauses/resumes with it.
  final ValueListenable<bool>? pauseRequests;

  /// The game paused/resumed by itself (its own pause button) — the host pauses/resumes the recorder.
  final void Function(bool paused)? onGamePause;
}
