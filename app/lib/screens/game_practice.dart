// हर अभ्यास-MCQ अब खेल है (निदेशक, 29 नवंबर 2026: "कहीं भी MCQ रहेगा ही नहीं, गेम रहेगा")।
// oprep_arcade का ArcadePractice: प्रश्न-बारिश / स्थिर मैदान / जोड़ी मिलाओ (INTEGRATION_v2.md §4)।
//
// कौन-सा kind कहाँ:
//  • खेल: टॉपिक MCQ टैब (topic, weak, subject, pyq_practice), दैनिक क्विज़ = मिशन-क्विज़ (daily_quiz),
//    ग़लतियाँ दोहराएँ (mistakes), करंट-अफ़ेयर्स अभ्यास (ca_quiz), Essentials तेज़-परीक्षा (essentials.dart)।
//  • परीक्षा-runner (TestScreen): रोज़ का पूरा पेपर, साप्ताहिक मॉक, पूरा पेपर, बॉस — timer, palette, negative marking।
//  • स्तर-जाँच (placement.dart) स्थिर ही — माप सटीक रहे।
//
// गिनती एक ही बार: हर प्रश्न का पहला उत्तर ही प्रगति/ग़लती-डायरी में (फिर खेलें / "ग़लतियाँ सुधारें" राउंड दोबारा
// नहीं गिनते); अंत में test_runner.dart का recordRun — वही अंक, रिकॉर्ड, सिक्के, मिशन, टॉपिक-रिकॉर्ड।
// पढ़ाई-समय: खेल खुला रहने तक StudyTracker.enter('test') (TestScreen के StudyZone जैसा) — creditStudy नहीं,
// इसलिए दोहरी गिनती नहीं।
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

import '../content/models.dart';
import '../core/app_state.dart';
import '../core/coins.dart';
import '../core/mcq_resume.dart';
import '../core/recorder.dart';
import '../core/feedback.dart' show ComboCounter;
import '../engine/paper.dart' show ScoreResult, noCutSubjects;
import '../engine/progress.dart' show TestRecord;
import '../engine/shuffle.dart';
import '../widgets/common.dart';
import 'arcade.dart';
import '../cloud/live_logic.dart' show LiveKind;
import '../cloud/live_service.dart' show LiveChoice, LiveService;
import 'challenges.dart' show startLiveChallenge;
import 'mcq_setup.dart' show mcqScopeButtons;
import 'test_runner.dart';

/// अभ्यास वाले kind जो खेल बनकर खुलते हैं (परीक्षा-मोड कभी नहीं)
const gameKinds = {'topic', 'weak', 'subject', 'pyq_practice', 'daily_quiz', 'mistakes', 'ca_quiz', 'week_fix', 'news_quiz'};

/// असली परीक्षा जैसे runner में रहने वाले kind
const examRunnerKinds = {'daily_paper', 'weekly_mock', 'full_paper', 'boss', 'week_test'};

bool opensAsGame(TestSpec spec) => !spec.examMode && gameKinds.contains(spec.kind);

/// ऐप का `Question` → package का `PracticeQuestion` (दिखने वाला विकल्प-क्रम; सुमेलन का ml/mle; प्रश्न-प्रकार)
PracticeQuestion practiceQuestion(Question q, {bool recall = false}) => PracticeQuestion(
      id: q.id,
      textHi: q.qHi,
      textEn: q.qEn,
      optionsHi: q.oHi,
      optionsEn: q.oEn,
      answer: q.answer,
      explanationHi: q.xHi,
      explanationEn: q.xEn,
      qtype: q.qt,
      ml: q.ml,
      mle: q.mle,
      subject: q.subject,
      body: q,
      recall: recall,
      level: q.df >= 1 && q.df <= 3 ? q.df : null,
    );

typedef PracticeOpener = Future<PracticeOutcome?> Function(BuildContext context,
    {required ArcadeConfig config, required PracticeRequest request, Future<void> Function()? openExamRunner});

/// एक खेल-अभ्यास का हिसाब: हर प्रश्न का पहला उत्तर, लड़ी-बोनस, और अंत में एक बार recordRun।
class GamePractice {
  GamePractice(this.st, this.spec, {Map<String, Question>? originals})
      : _index = {for (var i = 0; i < spec.questions.length; i++) spec.questions[i].id: i},
        originals = originals ?? const {};

  /// id → मूल प्रश्न (विकल्प-क्रम बिना बदले) — अधूरे MCQ के रिकॉर्ड में यही सहेजे जाते हैं
  final Map<String, Question> originals;

  /// फ़ोन-जाँच 3, खंड B: अधूरे MCQ की पहचान; चुनौती (तय गिनती, बराबरी) = नहीं
  String? get resumeKey => roundSize != null ? null : mcqResumeKey(spec.exam, spec.kind, spec.ref, spec.title);

  /// खेल खोलने वाला (असली = ArcadePractice.open)। टेस्ट इसे नक़ली से बदलकर रूटिंग/गिनती जाँचते हैं।
  static PracticeOpener opener = ArcadePractice.open;

  /// आख़िरी खुला सत्र (टेस्ट)
  @visibleForTesting
  static GamePractice? last;

  final AppState st;

  /// दिखने वाले क्रम वाले प्रश्न (displayQuestion के बाद) + attemptId
  final TestSpec spec;
  final Map<String, int> _index;

  /// प्रश्न-क्रमांक → पहला उत्तर (विकल्प-क्रमांक)
  final Map<int, int> first = {};
  final combo = ComboCounter();
  int recordCount = 0;
  ({ScoreResult result, TestRecord record})? run;

  /// v0.3.3: खेल का पूरा नतीजा (चुनौती का अंक इसी से — हर प्रश्न का पहला उत्तर, समय सहित)
  PracticeOutcome? outcome;

  /// बिना उत्तर दिए निकले प्रश्न — माइनस मार्किंग इन पर नहीं
  final Set<int> skipped = {};

  bool owns(String? id) => id != null && _index.containsKey(id);

  /// चुनौती: पूरा सेट एक ही राउंड में (null = package का अपना, अधिकतम 15)
  int? roundSize;

  PracticeRequest request() => PracticeRequest(
        id: '${spec.kind}:${spec.ref ?? spec.title}',
        titleHi: spec.title,
        titleEn: spec.title,
        questions: [for (final q in spec.questions) practiceQuestion(q)],
        roundSize: roundSize,
        initialCount: spec.count,
        subtitle: spec.subtitle,
        initialLevel: spec.level,
        pageTitle: spec.pageTitle,
        countNote: spec.minCount == null || spec.minCount! <= 0 ? null : st.s.f('t7_quiz_min', {'n': spec.minCount!}),
        streakCoins: spec.track ? CoinRules.comboBonus : null,
        // दौर 2 (निदेशक, 20 दिसं): हर MCQ का एक ही सेटअप — विषय/टॉपिक → किस तरह के प्रश्न → कितने → स्टार्ट
        typeIds: kCommissionQTypes,
        mixCount: spec.mixCount,
        mistakesMode: spec.kind == 'mistakes',
        scope: mcqScopeButtons(st, spec),
        resumeKey: resumeKey,
        marking: McqMarking(
          spec.perCorrect,
          spec.perWrong,
          markingUnsure(spec.exam, spec.kind)
              ? st.s.t('mk_unsure')
              : spec.perWrong > 0 && noCutSubjects.containsKey(spec.exam)
              ? st.s.t('mk_session')
              : null,
          {for (final q in spec.questions) if (noCutSubjects[spec.exam]?.contains(q.subject) ?? false) q.id},
        ),
        resumeStore: resumeKey == null ? null : PracticeResumeStore(McqResumeBank.of(st), originals),
      );

  /// हर उत्तर (package → onQuestionResult)। दूसरी बार वही प्रश्न = कुछ नहीं।
  void onResult(DrillQuestionResult r) {
    final i = _index[r.ref ?? r.itemId] ?? _index[r.itemId];
    if (i == null || first.containsKey(i)) return;
    final q = spec.questions[i];
    final n = q.options(st.lang).length;
    // समय ख़त्म / सुमेलन में ग़लत जोड़ी = ग़लत उत्तर (अंक-गणना के लिए कोई ग़लत विकल्प)
    if (!r.correct && r.chosenIndex == null && r.matchPairsRight == null) skipped.add(i); // समय ख़त्म/छोड़ा: अंक-गणना में "छोड़ा"
    first[i] = r.correct ? q.answer : (r.chosenIndex != null && r.chosenIndex != q.answer ? r.chosenIndex! : (q.answer + 1) % (n < 2 ? 2 : n));
    combo.hit(r.correct, bonusFor: spec.track ? CoinRules.comboBonus : null);
    if (spec.track) st.progress.answer(spec.exam, q, r.correct, save: false);
  }

  /// खेल से लौटने पर — एक ही बार। कुछ उत्तर नहीं दिया = सिर्फ़ commit (TestScreen छोड़ने जैसा)।
  void finish(PracticeOutcome? out) {
    if (recordCount > 0) return;
    recordCount++;
    outcome = out;
    if (first.isEmpty) {
      st.progress.commit();
      return;
    }
    final idx = first.keys.toList()..sort();
    final qs = [for (final i in idx) spec.questions[i]];
    final answers = {for (var k = 0; k < idx.length; k++) if (!skipped.contains(idx[k])) k: first[idx[k]]!};
    run = recordRun(st, spec, qs, answers,
        durationSec: out?.seconds ?? 0, comboBonus: combo.bonus, attemptId: spec.attemptId ?? spec.kind, answeredLive: true);
  }
}

/// (सही, ग़लत पर कटौती) = उस परीक्षा का आयोग जितना देता/काटता है (निदेशक, 25 दिसं 2026)। स्रोत: परीक्षा-पैक (info.json
/// `rules.written`, practice.json; test/mcq_marks_test.dart दोनों से मिलाता है)। छोड़ने पर कहीं कटौती नहीं।
/// मास्टर बैंक/NCERT और करंट अफ़ेयर्स किसी एक परीक्षा के नहीं → सही 1, कटौती 0।
const kCommissionMarking = <String, (double, double)>{'sipahi': (1, 0), 'daroga': (2, .2), 'ntpc': (1, 1 / 3), 'sscgd': (2, .25), 'agniveer': (2, 0), 'bssc': (4, 1), 'ssc_chsl': (2, .5), 'ssc_cgl': (2, .5), 'capf': (2, 2 / 3), 'rpf': (1, 1 / 3), 'alp': (1, 1 / 3), 'rrb_groupd': (1, 1 / 3), 'ntpc_cbt2': (1, 1 / 3), 'ssc_mts': (3, 1), 'ssc_cpo': (1, .25), 'bpsc': (1, 1 / 3), 'bpsc_ldc': (4, 1), 'bpsc_aedo': (1, 1 / 3), 'bihar_civil_court': (1, 0), 'nda': (4, 4 / 3), 'cds': (100 / 120, 100 / 360), 'upsc_prelims': (2, 2 / 3), 'vidhan_parishad': (4, 1), 'patna_high_court': (1, 0), 'bihar_fireman_homeguard': (1, 0), 'bssc_office_attendant': (4, 1), 'bssc_field_assistant': (4, 1), 'bssc_ldc_welfare': (4, 0), 'ssc_matric': (2, .5), 'ssc_steno': (1, .25)};

/// अग्निवीर: कटौती 0 (निदेशक, 25 दिसं; सेना की ई-बुक पैरा 27.3), पर 2027 की अधिसूचना में ज़िक्र नहीं, इसलिए साथ में "आधिकारिक अधिसूचना से मिलाएँ"।
/// BSSC: 4 और 1 कई स्रोतों में एक-सा है, पर आयोग की अपनी वेबसाइट से मिलान बाकी (26 दिसं 2026)।
/// पक्का नियम मिलते ही: tools/content_pack/agniveer_practice.py का NEG, ऊपर का मान, और यहाँ से नाम हटाएँ।
const kUnsureMarking = {'agniveer', 'bssc'};
bool markingUnsure(String exam, String kind) => kUnsureMarking.contains(exam) && !kind.startsWith('master') && kind != 'ca_quiz';
(double, double) mcqMarking(String exam, String kind) =>
    kind.startsWith('master') || kind == 'ca_quiz' ? (1, 0) : (kCommissionMarking[exam] ?? (1, 0));

/// अभ्यास-सेट को खेल में खोलें। लौटता है जब छात्र खेल से बाहर आ जाए (परिणाम दर्ज हो चुका)।
/// [seed]/[challenge] (v0.3.3 चुनौती): एक ही seed = दोनों खिलाड़ियों का एक जैसा खेल; पावर-अप बंद (बराबरी)।
Future<GamePractice?> openGamePractice(BuildContext context, TestSpec spec0, {ArcadeSound? sound, int? seed, bool challenge = false, int? roundSize}) async {
  final st = AppScope.read(context);
  final attemptId = spec0.attemptId ?? '${st.now.microsecondsSinceEpoch}-${spec0.kind}';
  // फ़ोन-जाँच 3, खंड B: अधूरा MCQ हो तो उसके प्रश्न भी (इस बार का चयन अलग हो सकता है) — "आगे करें" पर वही प्रश्न
  var base = spec0.questions;
  if (roundSize == null) {
    final saved = McqResumeBank.of(st).read(mcqResumeKey(spec0.exam, spec0.kind, spec0.ref, spec0.title));
    base = [...base, ...savedQuestions(saved, {for (final q in base) q.id})];
  }
  var mk = mcqMarking(spec0.exam, spec0.kind);
  final free = noCutSubjects[spec0.exam];
  if (free != null && base.isNotEmpty && base.every((q) => free.contains(q.subject))) mk = (mk.$1, 0); // केवल बिना कटौती वाले विषय
  final spec = spec0.displayed(displayPaper(base, attemptId), attemptId, marks: mk);
  try {
    await st.repo.info(spec.exam); // परीक्षा-गति (info.json)
  } catch (_) {}
  if (!context.mounted) return null;
  if (spec.notice != null) toast(context, spec.notice!);
  final session = GamePractice(st, spec, originals: {for (final q in base) q.id: q})..roundSize = roundSize;
  GamePractice.last = session;
  if (spec.kind == 'topic' && spec.ref != null) st.room.noteTopic('${spec.exam}|${spec.ref}');
  st.tracker.enter('test');
  final hold = challenge; // दोस्त की चुनौती के बीच शेयर-पन्ना ऊपर न खुले
  if (hold) RecordingController.instance.holdShare();
  RecordingController.instance.enterGame(); // 🔴 रिकॉर्ड करें (v0.3.3)
  PracticeOutcome? out;
  try {
    out = await GamePractice.opener(
      context,
      config: arcadeConfig(context, st, session: session, sound: sound, seed: seed, noPowerUps: challenge),
      request: session.request(),
      openExamRunner: () => Navigator.push(context, page(TestScreen(spec: spec))),
    );
  } finally {
    appGameMusic(st).stop(); // खेल किसी भी रास्ते से बंद हो, संगीत पीछे न बजे
    RecordingController.instance.exitGame();
    if (hold) RecordingController.instance.releaseShare();
    st.tracker.exit('test');
    session.finish(out);
  }
  // v0.3.3: "किसी दोस्त को चुनौती दें" — यही सेट, यही अंक (चुनौती ख़ुद खेलते समय नहीं)
  if (!challenge && context.mounted) offerLiveAfterGame(context, session);
  return session;
}

/// v0.3.8 (निदेशक): खेल के बाद "बहुत बढ़िया! किसी दोस्त के साथ इसी विषय का लाइव मैच खेलें?" — स्क्रीन के बीच में,
/// 1 सेकंड बाद अपने-आप हट जाता है (नीचे बटनों पर नहीं)। शर्तें वही: login, पैक के प्रश्न, कम-से-कम 3 उत्तर।
@visibleForTesting
Duration liveOfferShow = const Duration(seconds: 1);

void offerLiveAfterGame(BuildContext context, GamePractice session) {
  final st = AppScope.read(context);
  if (!st.cloud.signedIn || !session.spec.track || session.first.length < 3 || session.outcome == null) return;
  final spec = session.spec;
  String? subject, topic;
  if (spec.kind == 'topic' && spec.ref != null) {
    topic = spec.ref;
    subject = st.repo.manifestIfLoaded(spec.exam)?.topicById[spec.ref]?.chapter.subject.id;
  } else if (spec.questions.isNotEmpty) {
    subject = spec.questions.first.subject;
  }
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late OverlayEntry e;
  var gone = false;
  void close() {
    if (gone) return;
    gone = true;
    e.remove();
  }

  e = OverlayEntry(
    builder: (_) => AppScope(
      notifier: st,
      child: _LiveOffer(
        text: st.s.t('lv_after_game'),
        button: st.s.t('lv_after_game_btn'),
        onGo: () {
          close();
          startLiveChallenge(
            navigatorKey.currentContext ?? context,
            choice: subject == null ? null : LiveChoice(kind: LiveKind.mcq, subject: subject, topic: topic, n: LiveService.of(st.cloud).lastChoice.n),
          );
        },
      ),
    ),
  );
  overlay.insert(e);
  Future<void>.delayed(liveOfferShow, close);
}

class _LiveOffer extends StatelessWidget {
  const _LiveOffer({required this.text, required this.button, required this.onGo});
  final String text, button;
  final VoidCallback onGo;
  @override
  Widget build(BuildContext context) => Center(
        child: Material(
          key: const ValueKey('ch_after_game'),
          color: const Duo(0xF2151A23, 0xF2FFFDF6, 0xF2FFFFFF),
          shape: RoundedRectangleBorder(borderRadius: opRadius(18), side: const BorderSide(color: C.gold, width: 1.5)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.sports_kabaddi_rounded, color: C.gold, size: 30),
                const SizedBox(height: 6),
                Text(text, textAlign: TextAlign.center, style: ts(15.5, w: FontWeight.w800, h: 1.35)),
                const SizedBox(height: 10),
                TonalBtn(button, color: C.gold, icon: Icons.bolt_rounded, onPressed: onGo),
              ]),
            ),
          ),
        ),
      );
}
