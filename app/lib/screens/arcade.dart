import 'package:oprep_style/plain.dart';
import 'dart:async';
import 'dart:io' show Platform;
import 'dart:isolate' show Isolate;
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:oprep_avatar/oprep_avatar.dart' show ShopCatalog;

import '../content/essentials.dart';
import '../content/models.dart';
import '../content/qlayout.dart' show MatchLayout;
import '../core/app_state.dart';
import '../core/l10n.dart';
import '../core/feedback.dart' show ChannelMusicPort, GatedArcadeSound, PhoneSound;
import '../core/recorder.dart';
import 'record_flow.dart' show gameRecordHooks;
import '../core/tts.dart';
import '../engine/shuffle.dart';
import '../widgets/coach_marks.dart';
import '../widgets/common.dart';
import '../widgets/diary_edge.dart' show excludeBackGesture;
import '../widgets/q_tools.dart';
import '../widgets/gfx/game.dart' show SlantBorder;
import '../widgets/question_body.dart';
import 'essentials.dart' show DeckScreen;
import 'challenges.dart' show ChallengeBadge, openChallenges;
import 'game_practice.dart';
import 'study_suggest.dart';
import '../engine/study_first.dart';
import '../widgets/voice_button.dart';
import '../widgets/premium_gate.dart' show ProAccess, ensurePremium;

/// OP आर्केड (packages/oprep_arcade) का host-जोड़। सिक्के, खेल-समय, प्रगति ऐप रखता है; package सिर्फ़ callback देता है।
/// ट्रायल: trialAllFree = true (खोलना/खेलना मुफ़्त; खेल-समय की सीमा फिर भी), showProOffer = false।
class ArcadeHostRules {
  static const trialAllFree = true;
  static const isPro = false;
  static const showProOffer = false;

  /// v0.3.1 के पढ़ाई-खेल (हमेशा खुले, पढ़ाई-समय में गिने जाते): शब्द-बारिश, गणित-बारिश, फ़ास्ट-फ़ायर
  static const studyGames = [ArcadeGames.wordRain, ArcadeGames.mathRain, ArcadeGames.fastFire];

  /// "आज एक सीखने वाला खेल" मिशन-काम: package का मिशन-सत्र, या नए पढ़ाई-खेल का एक पूरा राउंड
  /// (≥ 10 उत्तर) / 10 सक्रिय मिनट।
  static bool missionCredit(String gameId, ArcadeResult r) =>
      r.missionDone || (r.countsAsStudy && studyGames.contains(gameId) && (r.correct + r.wrong >= 10 || r.durationSeconds >= kMissionMinutes * 60));
}

WarriorLevel arcadeLevel(AppState st) => WarriorLevel.values[st.coins.levelIndex.clamp(0, WarriorLevel.values.length - 1)];

/// आज की पढ़ाई + पूरे मिशन-काम से बोनस खेल-मिनट (हर 30 मिनट या हर मिशन-काम = +5, अधिकतम 30 तक)
int arcadeBonusMinutes(AppState st) =>
    ArcadeRules.bonusMinutesFor(studyMinutes: st.tracker.todaySeconds ~/ 60, missionItemsDone: st.mission().where((m) => m.done && m.id != 'arcade').length);

int arcadeFunCap(AppState st) => ArcadeRules.funCapMinutes(isPro: ArcadeHostRules.isPro, bonusMinutes: arcadeBonusMinutes(st));

void _onResult(AppState st, String gameId, ArcadeResult r) {
  if (r.countsAsStudy) {
    st.tracker.creditStudy(r.durationSeconds, 'arcade'); // सीखने वाले खेल = पढ़ाई (2 सिक्के/मिनट) — सिर्फ़ यहीं से
  } else {
    st.arcade.addFun(r.durationSeconds); // मज़ेदार खेल — अलग गिनती, पढ़ाई नहीं
  }
  if (ArcadeHostRules.missionCredit(gameId, r)) st.progress.markTask('arcade');
}

void _onNeedMore(BuildContext context, ArcadeNeed need) {
  if (!context.mounted) return;
  showStudySuggestions(context, timeCap: need.reason == ArcadeNeedReason.timeCap);
}

Future<bool> _onStartPlay(AppState st, String gameId, int cost) async => st.coins.spendFor('arcade_energy', cost, ref: gameId);

// ------------------------------------------------------------------ आवाज़
/// पूरे ऐप की एक आर्केड-आवाज़ (code से बनी, कोई फ़ाइल नहीं); टेस्ट में चुप।
ArcadeSound? _arcadeSound;
ArcadeSound get appArcadeSound =>
    _arcadeSound ??= Platform.environment.containsKey('FLUTTER_TEST') ? const SilentArcadeSound() : GatedArcadeSound(SynthArcadeSound());

// ------------------------------------------------------------------ v0.3.4 खेल-संगीत
GameMusic? _music;
AppState? _musicSt;

/// टेस्ट: नक़ली port
@visibleForTesting
MusicPort? musicPortOverride;

/// पूरे ऐप का एक संगीत (native MusicTrack)। बजता तभी है जब: सेटिंग "खेल का संगीत" चालू, फ़ोन silent नहीं, और
/// रिकॉर्डिंग चल रही हो तो छात्र ने sheet में "पृष्ठभूमि संगीत" चालू रखा हो। सिर्फ़ खेल (DrillPlayPage) इसे चलाता है —
/// परीक्षा-runner, नोट्स, पढ़ाई में कभी नहीं।
const gameTune = 'pulse';
GameMusic appGameMusic(AppState st) {
  _musicSt = st;
  return _music ??= GameMusic(
    musicPortOverride ?? (Platform.environment.containsKey('FLUTTER_TEST') ? const SilentMusicPort() : ChannelMusicPort()),
    enabled: () {
      final s = _musicSt;
      if (s == null || !s.musicOn || PhoneSound.silent) return false;
      final rc = RecordingController.instance;
      return !rc.busy || (rc.prefs.music && !rc.long); // लंबे (समझाने वाले) वीडियो में संगीत नहीं
    },
    // 27 दिसं (निदेशक): MCQ और खेलों में उनकी चुनी धुन "नई ताल का जोश" (assets/music/LICENSE.txt)
    trackOf: (_) => gameTune,
    renderer: (_) async {
      final d = await rootBundle.load('assets/music/$gameTune.oma');
      final bytes = d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
      return [await Isolate.run(() => Oma.decode(bytes))];
    },
  );
}

/// आवाज़ से मार्गदर्शन की क्लिप के लिए: संगीत थामें (क्लिप के बाद हमेशा [releaseMusic])। [by]: 'voice', 'lesson' (AI टीचर), 'mic' (Study Bot) — हर एक केवल अपनी
/// रोक हटाता है; जो रोके वही हटाए, चाहे उस पल संगीत बज रहा था या नहीं।
/// F1: खेल के अपने pause से अलग "hold" — क्लिप के बाद खेल रुका हो तो संगीत रुका ही रहे।
void holdMusic(String by) => _music?.hold(by);
void releaseMusic(String by) => _music?.release(by);

/// ऐप पीछे गया / लौटा (main.dart)। F1 जड़-कारण: पहले लौटते ही `resume()` — खेल का pause-पर्दा खुला हो या खेल पहले ही
/// छोड़ा जा चुका हो (stop खोया) तब भी संगीत फिर बजता था। अब अलग hold: लौटने पर केवल वही हटे जो पीछे जाते समय लगा।
void pauseGameMusic() => _music?.hold('app');
void resumeAppMusic() => _music?.release('app');

/// टेस्ट: नया संगीत-object
@visibleForTesting
void resetGameMusic() => _music = null;

/// सेटिंग की "आवाज़" बंद = खेल भी चुप (और नीचे [arcadeSpeak] भी चुप)
ArcadeSound arcadeSoundFor(AppState st, [ArcadeSound? override]) => st.soundOn ? (override ?? appArcadeSound) : const SilentArcadeSound();

/// package का `speak(text, 'en-IN' | 'hi-IN')` → ऐप का Speaker (flutter_tts, awaitSpeakCompletion)।
/// सेटिंग में आवाज़ बंद हो तो कुछ नहीं बोलता (खेल का अपना 🔈 package ख़ुद देखता है)।
Future<void> arcadeSpeak(AppState st, String text, String lang) async {
  if (!st.soundOn || text.trim().isEmpty) return;
  await Speaker.instance.speak(text, lang.toLowerCase().startsWith('en') ? 'en' : 'hi');
}

// ------------------------------------------------------------------ परीक्षा-गति
/// info.json में लिखित-परीक्षा का पैटर्न न हो (अग्निवीर) तो निदेशक की सत्यापित तालिका:
/// अग्निवीर GD 50 प्रश्न / 60 मिनट (या 100/120) = 72 सेकंड।
const kExamPatternFallback = {'agniveer': (questions: 50, minutes: 60)};

/// चुनी परीक्षा की गति = अवधि ÷ प्रश्न (info.json `rules.written`): सिपाही 72 से · दरोगा 72 से ·
/// NTPC CBT-1 54 से · SSC GD 45 से · अग्निवीर 72 से।
ExamPace? examPaceFor(AppState st, String exam) {
  final w = st.repo.infoIfLoaded(exam)?.written;
  var q = (w?['questions'] as num?)?.toInt();
  var m = (w?['duration_min'] as num?)?.toInt();
  if (q == null || m == null || q <= 0 || m <= 0) {
    final f = kExamPatternFallback[exam];
    if (f == null) return null;
    (q, m) = (f.questions, f.minutes);
  }
  return ExamPace.fromPattern(questions: q, minutes: m, examNameHi: const S('hi').t('exam_$exam'), examNameEn: const S('en').t('exam_$exam'), examId: exam);
}

// ------------------------------------------------------------------ पावर-अप (सिर्फ़ पढ़ाई के सिक्कों से — दुकान)
const kArcadePowerUpIds = {
  PowerUp.fiftyFifty: ShopCatalog.fiftyFifty,
  PowerUp.timeFreeze: ShopCatalog.timeFreeze,
  PowerUp.comboShield: ShopCatalog.comboShield,
};

Map<PowerUp, int> arcadePowerUps(AppState st) => {
  for (final e in kArcadePowerUpIds.entries)
    if ((st.coins.powerUps[e.value] ?? 0) > 0) e.key: st.coins.powerUps[e.value]!,
};

// ------------------------------------------------------------------ फ़ास्ट-फ़ायर के डेक
/// वन-लाइनर डेक (ClozeSource) — परीक्षा/भाषा के हिसाब से एक बार बनते हैं ([warmOneLinerDecks])
final Map<String, List<DrillSource>> _olDecks = {};

/// Essential Kit के डेक (CardDeckSource) + आज की दोहराई + वन-लाइनर डेक
List<DrillSource> arcadeDrillSources(AppState st) {
  final lang = st.lang;
  final due = [for (final r in st.arcade.dueReviews()) ?r.toItem()];
  final cat = st.repo.essentialsIfLoaded(st.exam);
  return [
    if (due.length >= 3)
      ListDrillSource(
        id: 'review',
        titleHi: 'आज की दोहराई — खेलों की ग़लतियाँ',
        titleEn: "Today's review — game mistakes",
        subject: 'mix',
        list: due,
        kind: DrillKind.fact,
      ),
    for (final d in cat.decks.values)
      if (d.cards.length >= 4)
        CardDeckSource(
          id: 'ess:${d.id}',
          titleHi: d.hi,
          titleEn: d.en ?? d.hi,
          subject: d.kit.replaceAll('-essential-kit', ''),
          cards: [for (final c in d.cards) DrillCard(id: c.id, front: c.front(lang), back: c.back(lang))],
        ),
    ...?_olDecks['${st.exam}|$lang'],
  ];
}

/// वन-लाइनर "प्रश्न? → उत्तर ★ वर्ष" से भरो-रिक्त (ClozeSource)। उत्तर छोटा (≤ 4 शब्द, ≤ 28 अक्षर, कोष्ठक हटाकर) हो
/// तभी; एक ही अध्याय-समूह में ऐसे उत्तर नहीं रखते जो किसी दूसरे उत्तर से कोई शब्द साझा करें — ताकि ग़लत विकल्प
/// कभी सही-जैसा न हो।
List<ClozeSource> oneLinerDecks(List<OneLiner> lines,
    {required String lang, required String Function(String chapter) title, String? Function(String chapter)? subtitle, int maxDecks = 6}) {
  final byChapter = <String, List<DrillCloze>>{};
  final words = <String, Set<String>>{};
  for (final o in lines) {
    final text = o.text(lang);
    final cut = text.indexOf('→');
    if (cut < 0) continue;
    final q = text.substring(0, cut).trim();
    var a = text.substring(cut + 1).replaceAll(RegExp(r'★.*$'), '').replaceAll(RegExp(r'\s*\([^)]*\)'), '').trim();
    a = a.replaceAll(RegExp(r'[।.]$'), '').trim();
    if (q.isEmpty || a.isEmpty || a.length > 28 || a.split(RegExp(r'\s+')).length > 4) continue;
    final group = o.chapter ?? o.subject;
    final mine = {
      for (final w in a.toLowerCase().split(RegExp(r'[\s,/-]+')))
        if (w.length >= 2) w,
    };
    final seen = words.putIfAbsent(group, () => {});
    if (mine.any(seen.contains)) continue;
    seen.addAll(mine);
    byChapter.putIfAbsent(group, () => []).add(DrillCloze(id: o.id, text: '$q → $a', answer: a, group: group, subject: o.subject));
  }
  final out = <ClozeSource>[];
  for (final e in byChapter.entries) {
    if (e.value.length < 8 || out.length >= maxDecks) continue;
    final sub = subtitle?.call(e.key);
    out.add(ClozeSource(id: 'ol:${e.key}', titleHi: title(e.key), titleEn: title(e.key), subtitleHi: sub, subtitleEn: sub, subject: e.value.first.subject, lines: e.value));
  }
  return out;
}

/// चुने विषय (पढ़ाई टैब) के वन-लाइनर डेक पहले से बना लें — hub/फ़ास्ट-फ़ायर इन्हें तुरंत दिखाएँ।
Future<void> warmOneLinerDecks(AppState st) async {
  final exam = st.exam, lang = st.lang, key = '$exam|$lang';
  if (_olDecks.containsKey(key) || !st.examAvailable(exam)) return;
  _olDecks[key] = const [];
  try {
    final man = await st.repo.manifest(exam);
    final sel = st.studyFinder[exam]?['sub'] as String?;
    final subs = [...man.subjects.where((x) => x.id == sel), ...man.subjects.where((x) => x.id != sel)];
    final decks = <DrillSource>[];
    for (final sub in subs.take(3)) {
      final lines = await st.repo.oneliners(exam, sub.id);
      decks.addAll(
        oneLinerDecks(
          lines,
          lang: lang,
          maxDecks: 3,
          title: (c) {
            final ch = sub.chapters.where((x) => x.id == c).firstOrNull;
            // समीक्षा 10: English में भाग का नाम केवल हिंदी में हो तो वह शीर्षक में नहीं, नीचे अपनी पंक्ति में (subtitle) —
            // "One-liners: History" / "प्राचीन भारत"; एक पंक्ति में दो लिपि नहीं, और डेक की पहचान (भाग) बनी रहती है।
            final name = ch == null || sub.chapters.length == 1 || (lang == 'en' && ch.en == null) ? sub.name(lang) : '${sub.name(lang)} · ${ch.name(lang)}';
            return lang == 'en' ? 'One-liners: $name' : 'वन-लाइनर: $name';
          },
          subtitle: (c) {
            if (lang != 'en' || sub.chapters.length == 1) return null;
            final ch = sub.chapters.where((x) => x.id == c).firstOrNull;
            return ch != null && ch.en == null ? ch.hi : null;
          },
        ),
      );
    }
    _olDecks[key] = decks;
  } catch (_) {
    _olDecks.remove(key);
  }
}

// ------------------------------------------------------------------ hooks
/// ग़लती: MCQ (खेल-अभ्यास का प्रश्न) → progress.answer पहले ही ग़लती-डायरी में डाल चुका; बाक़ी (शब्द-बारिश,
/// गणित, Essential कार्ड, वन-लाइनर) → खेलों की 1/3/7-दिन दोहराई।
void _arcadeMistake(AppState st, ArcadeMistake m, GamePractice? session) {
  if (session != null && session.owns(m.ref ?? m.itemId)) return;
  st.arcade.addMistake(m);
}

/// हर उत्तर: खेल-अभ्यास का MCQ → test_runner जैसा progress.answer (एक बार); Essential कार्ड → उसकी Leitner
/// स्थिति (तेज़-परीक्षा जैसा); खेल-दोहराई का आइटम → अगला क़दम।
void _arcadeAnswer(AppState st, DrillQuestionResult r, GamePractice? session) {
  if (session != null && session.owns(r.ref ?? r.itemId)) {
    session.onResult(r);
    return;
  }
  st.arcade.answered(r.itemId, r.correct);
}

/// Essential कार्ड का खेल में उत्तर (deckId `ess:<deck>`)
void _essAnswer(AppState st, String? deckId, String cardId, bool correct, EssDeck? essDeck) {
  if (deckId == null || !deckId.startsWith('ess:')) return;
  final id = deckId.substring(4);
  final d = essDeck?.id == id ? essDeck : st.repo.essentialsIfLoaded(st.exam).deck(id);
  final c = d?.cards.where((x) => x.id == cardId).firstOrNull;
  if (d != null && c != null) st.ess.record(d, c, correct);
}

/// पूरे ऐप का एक hooks-bundle: ArcadeConfig और ArcadeHome दोनों में यही। [essDeck] = Essentials तेज़-परीक्षा का डेक।
/// [contest] = मुक़ाबला/चुनौती: रफ़ पन्ना ख़ाली, पुराने नोट नहीं खुलते (बराबरी)
ArcadeStudyHooks arcadeHooks(AppState st, {GamePractice? session, EssDeck? essDeck, bool noPowerUps = false, bool contest = false}) {
  final decks = arcadeDrillSources(st);
  final ess = {
    for (final d in decks.whereType<CardDeckSource>())
      for (final c in d.cards) c.id: d.id,
    if (essDeck != null)
      for (final c in essDeck.cards) c.id: 'ess:${essDeck.id}',
  };
  return ArcadeStudyHooks(
    speak: (text, lang) => arcadeSpeak(st, text, lang),
    stopSpeech: () => Speaker.instance.stop(),
    // Essential कार्ड की ग़लती उसकी अपनी Leitner-दोहराई में (ess.record) — दोबारा खेल-दोहराई में नहीं
    onMistake: (m) {
      if (!ess.containsKey(m.itemId)) _arcadeMistake(st, m, session);
    },
    onQuestionResult: (r) {
      _arcadeAnswer(st, r, session);
      if (ess.containsKey(r.itemId)) _essAnswer(st, ess[r.itemId], r.itemId, r.correct, essDeck);
    },
    onMastered: (m) => st.arcade.markMastered(m.itemId),
    // onActiveMinute: सिर्फ़ live दिखाने के लिए होता — पढ़ाई-समय ArcadeResult से एक ही बार (_onResult) जुड़ता है
    drillSources: decks,
    examPace: examPaceFor(st, session?.spec.exam ?? st.exam),
    powerUps: noPowerUps ? const {} : arcadePowerUps(st),
    onUsePowerUp: (p) async => st.coins.usePowerUp(kArcadePowerUpIds[p]!),
    questionBuilder: (ctx, item, lang) {
      final q = item.body;
      if (q is! Question) return null;
      final l = q.showLang(lang);
      // छोटे फ़ोन पर मिलान-तालिका छोटे अक्षरों में, ताकि दोनों सूचियाँ एक साथ दिखें
      return QuestionBody(q: q, lang: l, dense: (MediaQuery.maybeSizeOf(ctx)?.height ?? 800) < 700 && questionLayout(q, l) is MatchLayout);
    },
    // मिलान/क्रम के कूट-विकल्प बराबर खानों में; उत्तर के बाद सही जोड़ियाँ आमने-सामने (खेल में विकल्प-क्रम बदला हो सकता है, इसलिए item के विकल्प)
    optionBuilder: (ctx, item, i, lang, color, size) {
      final q = item.body;
      if (q is! Question) return null;
      final c = codeOptions(q, q.showLang(lang), options: item.options)?[i];
      return c == null ? null : CodeOptionView(code: c, color: color, size: size, arrows: q.qt == 'sequence');
    },
    answerBuilder: (ctx, item, lang, chosen) {
      final q = item.body;
      if (q is! Question || !MatchAnswerTable.canShow(q, q.showLang(lang), options: item.options, answer: item.correctIndex)) return null;
      return MatchAnswerTable(q: q, lang: q.showLang(lang), options: item.options, answer: item.correctIndex, chosen: chosen, dense: true);
    },
    reviewBuilder: (ctx, item, lang) {
      final q = item.body;
      if (q is! Question) return null;
      final l = q.showLang(lang);
      return QuestionBody(q: q, lang: l, dense: true, table: !MatchAnswerTable.canShow(q, l, options: item.options, answer: item.correctIndex));
    },
    liteEffects: st.liteEffects || Plain.on,
    // v0.3.4: रिकॉर्ड-बटन/popup/intro/outro + pause दोनों तरफ़; खेल-संगीत
    record: gameRecordHooks(st),
    music: appGameMusic(st),
    // आवाज़ से मार्गदर्शन: MCQ टेस्ट के शुरू-पन्ने पर 🔊 (पहली बार एक बार अपने-आप)
    guideButton: (id) => VoiceReplayButton(id, intro: true, size: 34),
    // 27 दिसं (निदेशक): ⭐, हर प्रश्न का रफ़ पन्ना (मेरी डायरी), खुले प्रश्न के नीचे जुड़े तथ्य और AI टीचर
    favorites: session == null ? null : favoriteHook(st, exam: session.spec.exam, kind: session.spec.kind),
    rough: contest ? MemoryRoughStore() : st.diary,
    roughMeta: (item) => roughMetaFor(st, item, exam: session?.spec.exam ?? st.exam),
    reviewMore: (ctx, item, {chosen, required lang}) {
      final q = item.body;
      return q is Question ? QExtras(q: q, exam: session?.spec.exam ?? st.exam, lang: lang, chosen: chosen, options: item.options, answer: item.correctIndex) : null;
    },
    onMusicOn: () {
      if (!st.musicOn) st.setMusic(true);
      final rc = RecordingController.instance;
      if (rc.busy && !rc.prefs.music) rc.prefs.music = true;
    },
    gestureExclude: (r) {
      final c = navigatorKey.currentContext;
      if (c != null && c.mounted) excludeBackGesture(c, r);
    },
    // v0.3.2: कमज़ोर राउंड → "पहले ये याद कर लें → OP Essential Kit: <डेक> (पढ़ें)"
    onRoundEnd: (q) {
      final d = studyDeckFor(q.sourceId, q.deckIds, st.repo.essentialsIfLoaded(st.exam).decks.keys.toSet());
      if (d != null && q.answered > 0) st.arcade.recordDeckRound(d, q.accuracy);
    },
    studyFirst: (q) {
      final cat = st.repo.essentialsIfLoaded(st.exam);
      final d = studyDeckFor(q.sourceId, q.deckIds, cat.decks.keys.toSet());
      final deck = d == null ? null : cat.deck(d);
      if (deck == null) return null;
      return StudyFirst(
        title: deck.title(st.lang),
        open: () => navigatorKey.currentState?.push(page(DeckScreen(exam: st.exam, deckId: deck.id))),
      );
    },
  );
}

ArcadeConfig arcadeConfig(
  BuildContext context,
  AppState st, {
  GamePractice? session,
  EssDeck? essDeck,
  ArcadeSound? sound,
  int? seed,
  bool noPowerUps = false,
}) => ArcadeConfig(
  lang: st.lang,
  level: arcadeLevel(st),
  spendableCoins: st.coins.balance,
  progress: st.arcade.progress,
  onProgress: st.arcade.setProgress,
  onStartPlay: (id, cost) => _onStartPlay(st, id, cost),
  onResult: (id, r) => _onResult(st, id, r),
  onNeedMore: (n) => _onNeedMore(context, n),
  questionSource: WeakTopicSource(st),
  equipped: st.coins.equippedSet,
  isPro: ArcadeHostRules.isPro,
  trialAllFree: ArcadeHostRules.trialAllFree,
  funSecondsLeft: max(0, arcadeFunCap(st) * 60 - st.arcade.funSecondsToday),
  now: st.now,
  sound: arcadeSoundFor(st, sound),
  haptics: st.hapticOn,
  seed: seed,
  hooks: arcadeHooks(st, session: session, essDeck: essDeck, noPowerUps: noPowerUps, contest: noPowerUps),
);

/// कोई खेल सीधे खोलें (सिक्के-hub के सुझाव, पढ़ाई टैब, साइड मेनू)
Future<void> openArcadeGame(BuildContext context, String gameId) async {
  // खंड H: Direct APK — मुफ़्त वालों के 3 खेल (kFreeArcadeGames), बाकी PRO (ताले-पन्ना)
  if (!ProAccess.gameOpen(gameId)) {
    await openArcadeProLock(context, gameId);
    return;
  }
  final st = AppScope.read(context);
  final info = arcadeGame(gameId);
  if (!ArcadeHostRules.trialAllFree && !info.alwaysOpen && !st.arcade.unlocked.contains(gameId)) {
    await Navigator.push(context, page(const ArcadeScreen()));
    return;
  }
  try {
    await st.repo.info(st.exam);
  } catch (_) {}
  unawaited(warmOneLinerDecks(st));
  unawaited(PhoneSound.refresh());
  if (!context.mounted) return;
  RecordingController.instance.enterGame(); // रिकॉर्डिंग चल रही हो तो खेल छोड़ने पर रुके
  try {
    await ArcadeLauncher.open(context, gameId, arcadeConfig(context, st));
  } finally {
    RecordingController.instance.exitGame();
  }
}

/// खंड H: बंद खेल का ताले-पन्ना (खुलने पर सीधे वही खेल)
Future<void> openArcadeProLock(BuildContext context, String gameId) async {
  final lang = AppScope.read(context).lang;
  final ok = await ensurePremium(context, what: (_) => ArcadeStrings(lang).t('g.$gameId'));
  if (ok && context.mounted) await openArcadeGame(context, gameId);
}

/// आज का मिशन-खेल (मुफ़्त; खेल खुला न हो तब भी — यह पढ़ाई है)
ArcadeMissionTask arcadeMissionTask(AppState st) => ArcadeMissionTask.forDay(st.arcade.progress, st.now);

/// सिक्के-hub का "OP आर्केड" / पढ़ाई का "सीखने वाले खेल" / साइड मेनू
class ArcadeScreen extends StatefulWidget {
  const ArcadeScreen({super.key, this.sound});

  /// टेस्ट में SilentArcadeSound
  final ArcadeSound? sound;
  @override
  State<ArcadeScreen> createState() => _ArcadeScreenState();
}

class _ArcadeScreenState extends State<ArcadeScreen> {
  @override
  void dispose() {
    RecordingController.instance.exitGame();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // OP आर्केड के खेल package के अंदर खुलते हैं — hub खुला रहने तक 🔴 रिकॉर्ड करें दिखे (v0.3.3)
    RecordingController.instance.enterGame();
    maybeShowTour(context, 'arcade');
    final st = AppScope.read(context);
    // परीक्षा-गति (info.json) और वन-लाइनर डेक — तैयार होते ही hub फिर बनता है
    Future.wait([st.repo.info(st.exam).then((_) {}, onError: (_) {}), warmOneLinerDecks(st)]).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final missionPending = st.mission().any((m) => m.id == 'arcade' && !m.done);
    return Scaffold(
      appBar: AppBar(
        title: Text(st.s.t('use_arcade')),
        actions: [
          // hub का अपना शीर्ष (दूसरा ← और शीर्षक) बंद — सिक्के यहीं
          Padding(padding: const EdgeInsets.only(right: 4), child: CoinChip.wallet(st.coins.balance)),
          // v0.3.3 ⚔️ दोस्त को चुनौती
          if (st.cloud.signedIn)
            ChallengeBadge(
              child: IconButton(
                key: const ValueKey('arc_challenge'),
                tooltip: st.s.t('ch_new'),
                icon: const Icon(Icons.sports_kabaddi_rounded, color: C.mock),
                onPressed: () => openChallenges(context),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          const StudyGamesStrip(),
          Expanded(
            child: ArcadeHome(
              lang: st.lang,
              level: arcadeLevel(st),
              spendableCoins: st.coins.balance,
              unlocked: st.arcade.unlocked,
              playMinutesToday: st.arcade.funMinutesToday,
              bonusMinutesEarned: arcadeBonusMinutes(st),
              progress: st.arcade.progress,
              onProgress: st.arcade.setProgress,
              onUnlock: (id, price) {
                if (st.coins.spendFor('arcade_unlock', price, ref: id)) st.arcade.unlock(id);
              },
              onStartPlay: (id, cost) => _onStartPlay(st, id, cost),
              onPlayEnded: (id, r) => _onResult(st, id, r),
              onNeedMore: (n) => _onNeedMore(context, n),
              questionSource: WeakTopicSource(st),
              equipped: st.coins.equippedSet,
              isPro: ArcadeHostRules.isPro,
              trialAllFree: ArcadeHostRules.trialAllFree,
              showProOffer: ArcadeHostRules.showProOffer,
              missionTask: missionPending ? arcadeMissionTask(st) : null,
              missionDoneToday: !missionPending,
              now: st.now,
              sound: arcadeSoundFor(st, widget.sound),
              haptics: st.hapticOn,
              hooks: arcadeHooks(st),
              showHeader: false,
              // खंड H: Direct APK के प्रो-ताले (Play/स्विच बंद = ख़ाली सूची)
              proLocked: ProAccess.lockedGames(kArcadeCatalog.map((g) => g.id)),
              onProLocked: (id) async {
                await openArcadeProLock(context, id);
                if (mounted) setState(() {});
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// आर्केड के ऊपर: v0.3.1 के तीन पढ़ाई-खेल एक नज़र में (hub की लंबी सूची में नीचे न खोएँ) — छूते ही खेल।
class StudyGamesStrip extends StatelessWidget {
  const StudyGamesStrip({super.key});
  static const _icons = {
    ArcadeGames.wordRain: Icons.text_fields_rounded,
    ArcadeGames.mathRain: Icons.calculate_rounded,
    ArcadeGames.fastFire: Icons.bolt_rounded,
  };
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = ArcadeStrings(st.lang);
    return Container(
      color: const Duo(0xFF0E131C, 0xFFFFFDF6, 0xFFFFFFFF),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            st.s.t('arc_new_games'),
            style: ts(13, w: FontWeight.w800, c: Plain.title(C.gold)),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final (i, g) in ArcadeHostRules.studyGames.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Material(
                    color: C.tint(C.games, .16),
                    shape: SlantBorder(slant: 8, side: BorderSide(color: C.games.withValues(alpha: .55))),
                    child: InkWell(
                      key: ValueKey('arc_strip_$g'),
                      customBorder: const SlantBorder(slant: 8),
                      onTap: () => openArcadeGame(context, g),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: Plain.h(48)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                          // 320 चौड़े फ़ोन पर नाम दो पंक्ति में न टूटे — तंग खाने में आइकन हटे, नाम एक पंक्ति
                          child: LayoutBuilder(
                            builder: (_, box) => Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (box.maxWidth >= 96) ...[Icon(_icons[g], size: 18, color: C.games), const SizedBox(width: 4)],
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      s.t('g.$g'),
                                      maxLines: 1,
                                      textAlign: TextAlign.center,
                                      style: ts(13.5, w: FontWeight.w800, h: 1.15),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// "योद्धा बनाम राक्षस" के प्रश्न: छात्र के कमज़ोर टॉपिक के MCQ (फिर ग़लती-डायरी, फिर दैनिक मिक्स)।
/// छोटे, 2–4 विकल्प वाले; विकल्प-क्रम shuffle (ताले के नियम से)।
class WeakTopicSource implements ArcadeQuestionSource {
  WeakTopicSource(this.st);
  final AppState st;

  @override
  Future<List<ArcadeQuestion>> fetch({required int count, required String lang}) async {
    final exam = st.examAvailable(st.exam) ? st.exam : st.profile.exams.firstWhere(st.examAvailable, orElse: () => st.exam);
    if (!st.examAvailable(exam)) return const [];
    final man = await st.repo.manifest(exam);
    final rnd = Random(st.now.millisecondsSinceEpoch);
    final pool = <Question>[];
    // महीना ख़त्म (ProAccess.strict): Monster Battle में केवल खुले टॉपिक के प्रश्न
    final weak = [
      for (final w in st.progress.weakTopics(exam: exam))
        if (!ProAccess.strict || (man.topicById[w.$2] != null && ProAccess.topicOpen(man.topicById[w.$2]!))) w,
    ];
    for (final w in weak.take(4)) {
      final t = man.topicById[w.$2];
      if (t != null) pool.addAll(await st.repo.topicQuestions(exam, t));
    }
    if (pool.length < count) pool.addAll(await st.builder.resolveMistakes(st.progress.openMistakes(exam).take(30).toList()));
    if (pool.length < count) pool.addAll(await st.builder.dailyQuiz(exam, st.now, st.lang, level: st.level));
    final ok = pool.where((q) {
      final o = q.options(q.showLang(lang));
      return o.length >= 2 && o.length <= 4 && q.qt != 'match' && q.text(q.showLang(lang)).length <= 220 && o.every((x) => x.length <= 60);
    }).toList()..shuffle(rnd);
    final seen = <String>{};
    final picked = <Question>[];
    for (final q0 in ok) {
      if (picked.length >= count || !seen.add(q0.id)) continue;
      picked.add(q0);
    }
    final out = <ArcadeQuestion>[];
    // पूरे राउंड में संतुलित उत्तर-स्थान (displayPaper)
    for (final q in displayPaper(picked, 'arcade-${st.today}')) {
      final l = q.showLang(lang);
      out.add(ArcadeQuestion(id: q.id, text: q.text(l), options: q.options(l), answerIndex: q.answer, explanation: q.explanation(l), topic: q.topic));
    }
    return out;
  }
}
