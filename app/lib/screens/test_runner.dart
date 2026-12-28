import 'package:oprep_style/plain.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show MemoryRoughStore;
import 'package:oprep_style/oprep_style.dart' show DropArrow, codeText, isReasoning;
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ArcadeStrings, McqResume, McqResumeEntry, showMcqResumeDialog;
import '../content/label_en.dart';
import '../widgets/diary_edge.dart';
import '../widgets/q_tools.dart';
import '../widgets/coach_marks.dart';

import '../content/models.dart';
import '../content/qlayout.dart' show CodeOption;
import '../content/repo.dart';
import '../core/exam_shelf.dart' show noFullPaperExams;
import '../core/recorder.dart' show RecordingController;
import '../core/app_state.dart';
import '../core/coins.dart';
import '../core/feedback.dart';
import '../core/mcq_resume.dart';
import '../engine/mission.dart' show weekPyqTarget;
import '../core/storage.dart' show dayKey;
import '../core/tts.dart' show Speaker;
import '../engine/study_pick.dart';
import '../engine/paper.dart';
import '../engine/progress.dart';
import '../engine/shuffle.dart';
import '../widgets/common.dart';
import '../widgets/premium_gate.dart' show ProAccess, ensurePremium;
import '../widgets/gfx/game.dart' show ChamferShape, G, SlantBorder;
import '../widgets/mcq_result_box.dart';
import '../widgets/question_body.dart';
import '../widgets/study_zone.dart';
import 'ask_group.dart' show AskGroupBtn;
import 'game_practice.dart';
import 'launchers.dart';
import 'mcq_setup.dart' show McqSetup;
import 'notes.dart';
import 'oneliners.dart';
import 'shell.dart' show HomeShell;
import '../widgets/voice_button.dart';

/// एक टेस्ट/क्विज़ की पूरी जानकारी
class TestSpec {
  TestSpec({
    required this.kind,
    required this.exam,
    required this.title,
    required this.questions,
    this.examMode = false,
    this.durationSec,
    this.perCorrect = 1,
    this.perWrong = 0,
    this.ref,
    this.weekKey,
    this.late = false,
    this.markingNote,
    this.track = true,
    this.attemptId,
    this.notice,
    this.count,
    this.minCount,
    this.subtitle,
    this.level,
    this.pageTitle,
    this.setup,
    this.mixCount,
  });

  /// दौर 2 (निदेशक, 20 दिसं): साझा MCQ-सेटअप का चुनाव (शुरू-पन्ने के विषय/टॉपिक बटन इसी से); null = पुराने रास्ते
  final McqSetup? setup;

  /// साझा सेटअप: [questions] के पहले इतने = "सब मिक्स"; बाकी हर प्रकार के बचे प्रश्न (null = सब मिक्स)
  final int? mixCount;

  /// MCQ-खिड़की का शीर्षक = जिस मेनू-पंक्ति से खुली उसका नाम (समीक्षा 08); null = "MCQ टेस्ट"
  final String? pageTitle;

  /// v0.3.8: MCQ-खिड़की के टॉपिक-डिब्बे की दूसरी पंक्ति ("इतिहास · प्राचीन भारत")
  final String? subtitle;

  /// v0.3.8: MCQ-खिड़की पर पहले से चुना स्तर (1–3; null = सभी)
  final int? level;

  /// v0.3.7: मिशन-क्विज़ — इतने (या ज़्यादा) प्रश्न किए तभी मिशन का काम ✓ (null = कोई शर्त नहीं)
  final int? minCount;

  /// v0.3.7: खेल के शुरू-पन्ने पर पहले से चुनी गिनती ("कितने प्रश्न करने हैं?") — null = 10 (या कम उपलब्ध हों तो उतने)
  final int? count;

  TestSpec withCount(int? n) => TestSpec(
        kind: kind, exam: exam, title: title, questions: questions, examMode: examMode, durationSec: durationSec,
        perCorrect: perCorrect, perWrong: perWrong, ref: ref, weekKey: weekKey, late: late, markingNote: markingNote,
        track: track, attemptId: attemptId, notice: notice, count: n, minCount: minCount, subtitle: subtitle, level: level, pageTitle: pageTitle, setup: setup, mixCount: mixCount,
      );

  TestSpec withStart({String? subtitle, int? level, String? pageTitle}) => TestSpec(
        kind: kind, exam: exam, title: title, questions: questions, examMode: examMode, durationSec: durationSec,
        perCorrect: perCorrect, perWrong: perWrong, ref: ref, weekKey: weekKey, late: late, markingNote: markingNote,
        track: track, attemptId: attemptId, notice: notice, count: count, minCount: minCount, subtitle: subtitle ?? this.subtitle, level: level ?? this.level,
        pageTitle: pageTitle ?? this.pageTitle, setup: setup, mixCount: mixCount,
      );

  /// शुरू होते ही छोटा संदेश (जैसे "कठिन कथन-आधारित कम हैं — मध्यम भी जोड़े")
  final String? notice;

  /// विकल्प-क्रम का seed। नया attempt = null (अपने-आप बनता है); फिर से खोलने/resume पर वही id दें
  final String? attemptId;

  /// इसी spec की प्रति, दिखने वाले (क्रम बदले) प्रश्नों के साथ — परिणाम/समीक्षा उसी क्रम में
  TestSpec displayed(List<Question> qs, String id, {(double, double)? marks}) => TestSpec(
        kind: kind, exam: exam, title: title, questions: qs, examMode: examMode, durationSec: durationSec,
        perCorrect: marks?.$1 ?? perCorrect, perWrong: marks?.$2 ?? perWrong, ref: ref, weekKey: weekKey, late: late, markingNote: markingNote,
        track: track, attemptId: id, notice: notice, count: count, minCount: minCount, subtitle: subtitle, level: level, pageTitle: pageTitle, setup: setup, mixCount: mixCount,
      );

  /// false = प्रश्न सामग्री-पैक के बाहर (जैसे करंट अफ़ेयर्स feed) — ग़लती-डायरी/महारत में नहीं
  final bool track;

  /// daily_quiz | daily_paper | weekly_mock | full_paper | topic | boss | weak | mistakes | pyq_practice | subject
  final String kind;
  final String exam, title;
  final List<Question> questions;
  final bool examMode;
  final int? durationSec;
  final double perCorrect, perWrong;
  final String? ref, weekKey, markingNote;
  final bool late;
}

/// v0.3.8 (निदेशक, audit G11): अभी कौन-सा बटन टेस्ट तैयार कर रहा है ([startTest] का `tag`) — वही बटन
/// घूमता चिह्न दिखाता है; बीच में रोकने वाली "तैयार हो रहा है…" खिड़की नहीं। null = कुछ नहीं।
final launching = ValueNotifier<Object?>(null);

/// सामग्री लोड करके टेस्ट/खेल खोलें। [tag] = दबाया गया बटन ([launching] से उस पर busy-चिह्न)। दोहरा दबाना = कुछ नहीं।
Future<void> startTest(BuildContext context, Future<TestSpec?> Function() build, {Object? tag}) async {
  if (launching.value != null) return;
  launching.value = tag ?? true;
  TestSpec? spec;
  Object? error;
  try {
    spec = await build();
  } catch (e) {
    // 19 दिसं 2026: पहले यह चुपचाप "प्रश्न नहीं मिले" बनता था — असली कारण (सीधे APK में दरोगा की सामग्री ही नहीं) छिपा रहा
    debugPrint('startTest: $e');
    error = e;
    spec = null;
  } finally {
    launching.value = null;
  }
  if (!context.mounted) return;
  if (spec == null || spec.questions.isEmpty) {
    launchFailNote(context, missing: error != null, retry: () => startTest(context, build, tag: tag));
    return;
  }
  // महीना ख़त्म और PRO नहीं (स्विच बंद = कभी नहीं): बॉस, बंद टॉपिक, रोज़ की गिनती, छूटा मॉक — सारे रास्ते यहीं से गुज़रते हैं
  if (ProAccess.strict) {
    final g = await freeGate(AppScope.read(context), spec);
    if (!context.mounted) return;
    if (g.block != null) {
      if (!await ensurePremium(context, what: g.block) || !context.mounted) return;
    } else {
      spec = g.spec;
    }
  }
  // अभ्यास = खेल (प्रश्न-बारिश); परीक्षा-मोड (रोज़ का पूरा पेपर, साप्ताहिक मॉक, पूरा पेपर, बॉस) = असली परीक्षा जैसा runner
  if (opensAsGame(spec)) {
    await openGamePractice(context, spec);
    return;
  }
  // फ़ोन-जाँच 3, खंड B: अधूरा छोड़ा MCQ (वही प्रश्न) → "आप प्रश्न 5 तक कर चुके हैं, प्रश्न 6 से आगे करें"
  final st = AppScope.read(context);
  final bank = McqResumeBank.of(st);
  final rkey = testResumeKey(spec);
  final rec = bank.read(rkey);
  McqResume? resume;
  if (rec != null) {
    final same = rec.ids.length == spec.questions.length && [for (var i = 0; i < rec.ids.length; i++) rec.ids[i] == spec.questions[i].id].every((x) => x);
    if (!same || !rec.resumable || rec.extra['att'] is! String) {
      bank.clear(rkey);
    } else {
      final go = await showMcqResumeDialog(context, ArcadeStrings(st.lang), done: rec.done);
      if (!context.mounted || go == null) return;
      if (go) {
        resume = rec;
      } else {
        bank.clear(rkey);
      }
    }
  }
  if (!context.mounted) return;
  await Navigator.push(
      context, page(TestScreen(spec: resume == null ? spec : spec.displayed(spec.questions, resume.extra['att'] as String), resume: resume)));
}

/// महीने के बाद मुफ़्त छात्र के लिए यह टेस्ट: block != null = ताले-पन्ना (नाम), वरना खेलने लायक spec।
/// • बॉस = जिस भाग के सारे टॉपिक खुले हों • टॉपिक = खुला हो • कमज़ोर टॉपिक बंद हो तो केवल अपनी ग़लतियाँ
/// • रोज़ की क्विज़: दिन में मिशन जितने (20) प्रश्न • रोज़ का पेपर: दिन में 1 • छूटे रविवार के मॉक PRO (आज वाला खुला)
/// ग़लतियाँ, करंट अफ़ेयर्स और पेपर-सूची (अपना ताला PaperAccess) यहाँ नहीं रुकते।
Future<({String Function(String)? block, TestSpec spec})> freeGate(AppState st, TestSpec spec) async {
  String name(String _) => spec.title;
  final today = [for (final r in st.progress.tests) if (r.exam == spec.exam && r.kind == spec.kind && dayKey(DateTime.fromMillisecondsSinceEpoch(r.ts)) == dayKey(st.now)) r];
  switch (spec.kind) {
    case 'daily_quiz' when today.fold<int>(0, (a, r) => a + r.n) >= Launch.missionQuizTarget:
    case 'daily_paper' when today.isNotEmpty:
      return (block: (_) => st.s.f('tri_again', {'t': spec.title}), spec: spec);
    case 'weekly_mock' when spec.late:
      return (block: name, spec: spec);
    case 'boss':
      final c = (await st.repo.manifest(spec.exam)).chapterById[spec.ref];
      return (block: c == null || ProAccess.chapterOpen(c) ? null : name, spec: spec);
    case 'topic' || 'weak':
      final t = (await st.repo.manifest(spec.exam)).topicById[spec.ref];
      if (t == null || ProAccess.topicOpen(t)) return (block: null, spec: spec);
      if (spec.kind == 'topic') return (block: t.name, spec: spec);
      final own = {for (final m in st.progress.openMistakes(spec.exam)) m.qid};
      final qs = [for (final q in spec.questions) if (own.contains(q.id)) q];
      return qs.isEmpty
          ? (block: t.name, spec: spec)
          : (block: null, spec: TestSpec(kind: 'weak', exam: spec.exam, title: spec.title, questions: qs, ref: spec.ref));
  }
  return (block: null, spec: spec);
}

/// परीक्षा-runner के अधूरे MCQ की पहचान
String testResumeKey(TestSpec spec) => mcqResumeKey(spec.exam, spec.kind, spec.ref ?? spec.weekKey, spec.title);

/// प्रश्न न मिलने पर साफ़ संदेश + एक काम का बटन (19 दिसं 2026, निदेशक: "अभी यहाँ प्रश्न नहीं मिले।" अकेला बेकार था)।
/// [missing] = सामग्री खुली ही नहीं (फ़ाइल नहीं/टूटी) → "फ़ोन में सामग्री नहीं मिली" + दोबारा कोशिश;
/// वरना सच में प्रश्न नहीं → "पढ़ाई टैब से दूसरा टॉपिक चुनें" + पढ़ाई टैब।
void launchFailNote(BuildContext context, {required bool missing, VoidCallback? retry}) {
  final s = AppScope.read(context).s;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: ValueKey(missing ? 'aaj_fail_missing' : 'aaj_fail_empty'),
        content: Text(s.t(missing ? 'aaj_content_missing' : 'aaj_no_q')),
        duration: const Duration(seconds: 6),
        action: missing
            ? (retry == null ? null : SnackBarAction(label: s.t('aaj_retry'), textColor: G.gold1, onPressed: retry))
            : SnackBarAction(
                label: s.t('aaj_study_tab'),
                textColor: G.gold1,
                onPressed: () {
                  if (!context.mounted) return;
                  Navigator.of(context).popUntil((r) => r.isFirst);
                  HomeShell.goTab(context, 1);
                },
              ),
      ),
    );
}

/// एक attempt का पूरा हिसाब — **एक ही जगह** (TestScreen का जमा और खेल-मोड का अंत, दोनों यही बुलाते हैं):
/// अंक (negative marking सहित) · प्रगति commit · TestRecord · सिक्के (quiz + combo-बोनस + 2x) · मिशन-काम ·
/// टॉपिक/बॉस रिकॉर्ड · मिशन settle। [answeredLive] = हर उत्तर पर `progress.answer` पहले ही हो चुका
/// (अभ्यास/खेल) — तब यहाँ दोबारा नहीं (महारत/ग़लती-डायरी एक ही बार)। पढ़ाई-समय यहाँ नहीं जुड़ता (StudyZone गिनता है)।
({ScoreResult result, TestRecord record}) recordRun(AppState st, TestSpec spec, List<Question> qs, Map<int, int> answers,
    {required int durationSec, int comboBonus = 0, required String attemptId, required bool answeredLive}) {
  final res = scoreTest(qs, answers, perCorrect: spec.perCorrect, perWrong: spec.perWrong, noCut: noCutSubjects[spec.exam] ?? const {});
  if (!answeredLive && spec.track) {
    for (final e in answers.entries) {
      st.progress.answer(spec.exam, qs[e.key], e.value == qs[e.key].answer, save: false);
    }
  }
  st.progress.commit();
  final record = TestRecord(
    id: '${st.now.millisecondsSinceEpoch}',
    kind: spec.kind,
    exam: spec.exam,
    title: spec.title,
    ref: spec.ref,
    ts: st.now.millisecondsSinceEpoch,
    n: qs.length,
    correct: res.correct,
    wrong: res.wrong,
    score: res.score,
    max: res.max,
    durationSec: durationSec,
    bySubject: bySubject(qs, answers),
    weekKey: spec.weekKey,
    late: spec.late,
    attemptId: attemptId,
  );
  st.progress.addTest(record);
  _runRewards(st, spec, qs, answers, res, record, comboBonus);
  if (spec.kind == tutorKind) onTutorRun?.call(st, spec, qs, answers, durationSec);
  return (result: res, record: record);
}

/// शिक्षक का दिया काम ("मेरा ग्रुप", lib/tutor): जमा होते ही नतीजा उसी ग्रुप को
const tutorKind = 'tutor';
void Function(AppState st, TestSpec spec, List<Question> qs, Map<int, int> answers, int sec)? onTutorRun;

/// मिशन-क्विज़ पूरी? (हल किए प्रश्न ≥ लक्ष्य)
bool missionQuizDone(TestSpec spec, int answered) => answered >= (spec.minCount ?? 0);

void _runRewards(AppState st, TestSpec spec, List<Question> qs, Map<int, int> answers, ScoreResult res, TestRecord r, int comboBonus) {
  // समाचार के प्रश्न रोज़ कितनी भी बार, सिक्के हर प्रश्न पर एक ही बार
  final right = spec.kind == 'news_quiz' ? st.news.payOnce([for (final e in answers.entries) if (e.value == qs[e.key].answer) qs[e.key].id]) : res.correct;
  if (spec.kind == 'news_quiz' && right == 0) comboBonus = 0;
  // combo के पड़ाव-बोनस (बोनस खाता — लेवल/रैंक में नहीं), सिर्फ़ अभ्यास + पैक के प्रश्न
  if (!spec.examMode && spec.track && comboBonus > 0) st.coins.earn(CoinLedger.bonusReason, comboBonus, ref: r.id, popup: false);
  if (right > 0) {
    st.coins.earn('quiz', right * CoinRules.quizCorrect, ref: r.id);
    // 2x पावर-अप: सिर्फ़ अभ्यास में (मॉक/PYQ/रोज़ का पेपर नहीं); बोनस अलग खाते में, रैंक में नहीं
    if (!spec.examMode && st.coins.boostActive(st.now)) {
      st.coins.earn(CoinLedger.bonusReason, right * CoinRules.quizCorrect, ref: r.id, popup: false);
    }
  }
  final pct = res.max <= 0 ? 0 : (res.correct / qs.length * 100).round();
  switch (spec.kind) {
    case 'daily_quiz':
      // v0.3.7 (निदेशक): मिशन का ✓ सिर्फ़ लक्ष्य जितने (या ज़्यादा) प्रश्नों पर; कम में सिक्के/पढ़ाई-समय मिलते हैं, ✓ नहीं
      if (missionQuizDone(spec, qs.length)) st.progress.markTask('quiz');
    case 'ca_quiz':
      st.progress.markTask('ca'); // v0.3.6: "आज के करंट अफ़ेयर्स" काम
    case 'daily_paper':
      if (st.progress.markTask('paper')) st.coins.earn('paper', CoinRules.dailyPaperDone, ref: r.id);
    case 'weekly_mock' || 'full_paper':
      if (answers.length >= qs.length ~/ 2) {
        st.coins.earn('mock', CoinRules.mockDone, ref: r.id);
        if (Launch.pyqRefs.contains('${spec.exam}|${spec.ref}')) {
          st.progress.markWeek('pyq', r.id);
        } else {
          st.progress.markTask('paper'); // आज का "मॉक टेस्ट": रोज़ का पेपर हो या मॉक-सूची का कोई मॉक
        }
      }
    case 'pyq_practice':
      // जिस परीक्षा का पूरा असली पेपर ऐप में नहीं, वहाँ हफ़्ते का यही काम PYQ अभ्यास से पूरा होता है
      if (noFullPaperExams.contains(spec.exam) && answers.length >= weekPyqTarget) st.progress.markWeek('pyq', r.id);
    case 'master_paper':
      if (answers.length >= qs.length ~/ 2) st.progress.markWeek('pyq', r.id);
    case 'mistakes':
      // हफ़्ते का काम "अपनी ग़लतियाँ सुधारें": 5 ग़लतियाँ (या जितनी हों) दोबारा कीं
      if (answers.length >= math.min(5, qs.length)) st.progress.markWeek('wfix', r.id);
    case 'topic':
      final t = st.repo.manifestIfLoaded(spec.exam)?.topicById[spec.ref];
      if (t != null) st.progress.recordTopicQuiz(spec.exam, t, pct);
    case 'boss':
      if (spec.ref != null) st.progress.recordBoss(spec.exam, spec.ref!, pct);
  }
  st.settle();
}

class TestScreen extends StatefulWidget {
  const TestScreen({super.key, required this.spec, this.resume});
  final TestSpec spec;

  /// फ़ोन-जाँच 3, खंड B: "आगे करें" — पिछले उत्तर, सूचकांक, "बाद में देखें", बचा समय (spec.attemptId रिकॉर्ड वाला)
  final McqResume? resume;
  @override
  State<TestScreen> createState() => TestScreenState();
}

class TestScreenState extends State<TestScreen> {
  final Map<int, int> answers = {};
  int index = 0;
  late final DateTime _start;
  Timer? _timer;
  int _left = 0;
  bool _submitted = false;

  /// हर प्रश्न पर लगे सेकंड (सूचकांक से); अधूरा छोड़कर लौटने पर भी जुड़ते हैं
  final Map<int, int> times = {};
  Timer? _qTimer;

  /// मॉक में केवल ख़ाली रफ़ पन्ना (हर प्रश्न का अलग); टेस्ट के साथ मिट जाता है
  final MemoryRoughStore _scratch = MemoryRoughStore();
  final _edge = GlobalKey<DiaryEdgeState>();
  late final Set<String> _wasMistake;
  final Map<int, Set<int>> _hidden = {}; // पावर-अप से हटाए विकल्प

  /// v0.3.2 परीक्षा-मोड: "बाद में देखें" (mark for review) वाले प्रश्न
  final Set<int> review = {};

  /// परीक्षा-मोड के खंड (विषय-वार, पेपर के क्रम में): (विषय id, उस खंड के प्रश्न-क्रमांक)
  late final List<(String, List<int>)> sections = examSections(qs);
  void toggleReview() => setState(() => review.contains(index) ? review.remove(index) : review.add(index));

  /// खंड पर टैप: उस खंड का पहला बिना-उत्तर प्रश्न (सब हो गए तो पहला)
  void goSection(int si) {
    final ids = sections[si].$2;
    goTo(ids.firstWhere((i) => !answers.containsKey(i), orElse: () => ids.first));
  }

  /// लगातार सही (सिर्फ़ अभ्यास) — हर प्रश्न पर उस समय की लड़ी और पड़ाव-बोनस (combo-पट्टी उसी प्रश्न पर)
  final combo = ComboCounter();
  final Map<int, (int streak, int bonus)> comboAt = {};

  TestSpec get spec => widget.spec;
  /// इस attempt की पहचान — विकल्पों का क्रम इसी से (प्रश्न id के साथ) तय; resume पर वही रहे
  late final String attemptId = spec.attemptId ?? '${AppScope.read(context).now.microsecondsSinceEpoch}-${spec.kind}';

  /// दिखने वाले प्रश्न: पूरे पेपर में संतुलित उत्तर-स्थान (displayPaper; स्थिति-निर्भर विकल्प वाले सेट नहीं बदलते)
  late final List<Question> _shown = displayPaper(spec.questions, attemptId);
  List<Question> get qs => _shown;

  // ---- फ़ोन-जाँच 3, खंड B: अधूरा MCQ — हर उत्तर/हटने पर रिकॉर्ड, जमा होने पर मिटे
  late final McqResumeBank _bank;
  late final String _rkey = testResumeKey(spec);

  void _restore(McqResume r) {
    final ans = r.extra['ans'];
    if (ans is Map) {
      for (final e in ans.entries) {
        final i = int.tryParse('${e.key}'), o = e.value;
        if (i != null && i >= 0 && i < qs.length && o is num) answers[i] = o.toInt();
      }
    }
    if (r.extra['sec'] case final Map m) {
      for (final e in m.entries) {
        final i = int.tryParse('${e.key}');
        if (i != null && i >= 0 && i < qs.length && e.value is num) times[i] = (e.value as num).toInt();
      }
    }
    if (r.extra['rev'] case final List rev) {
      review.addAll([for (final x in rev) if (x is num && x >= 0 && x < qs.length) x.toInt()]);
    }
    // पहला बिना-उत्तर प्रश्न (अभ्यास: उत्तर दिए के ठीक बाद वाला)
    var at = 0;
    while (at < qs.length - 1 && answers.containsKey(at)) {
      at++;
    }
    index = spec.examMode && r.extra['idx'] is num ? (r.extra['idx'] as num).toInt().clamp(0, qs.length - 1) : at;
    if (spec.examMode && answers.containsKey(index)) index = at;
  }

  void _saveResume() {
    if (_submitted || answers.isEmpty) return;
    final keys = answers.keys.toList()..sort();
    _bank.write(McqResume(
      key: _rkey,
      ids: [for (final q in spec.questions) q.id],
      answers: [for (final i in keys) McqResumeEntry(id: qs[i].id, ok: answers[i] == qs[i].answer)],
      ts: 0,
      extra: {
        'att': attemptId,
        'ans': {for (final i in keys) '$i': answers[i]},
        'idx': index,
        if (spec.examMode && spec.durationSec != null) 'left': _left,
        if (review.isNotEmpty) 'rev': review.toList(),
        if (times.isNotEmpty) 'sec': {for (final e in times.entries) '${e.key}': e.value},
      },
    ));
  }

  @override
  void initState() {
    super.initState();
    final st = AppScope.read(context);
    _start = st.now; // पहले late था और पहली बार जमा करते समय बनता था, इसलिए समय हमेशा 00:00 आता था
    _bank = McqResumeBank.of(st);
    if (widget.resume != null) _restore(widget.resume!);
    if (spec.examMode && allExams.contains(spec.exam)) unawaited(st.repo.manifest(spec.exam).then((_) {}, onError: (_) {})); // नतीजे में विषय का नाम दिखे, भीतरी कोड नहीं
    if (spec.examMode) maybeShowTour(context, 'test'); // v0.3.3 पहली बार का मार्गदर्शन (परीक्षा-runner)
    _wasMistake = {for (final q in qs) if (spec.track && st.progress.isMistake(q.id)) q.id};
    if (spec.notice != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) toast(context, spec.notice!);
      });
    }
    RecordingController.instance.holdShare(); // टेस्ट के बीच शेयर-पन्ना ऊपर न खुले
    _qTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      // अभ्यास में उत्तर के बाद व्याख्या पढ़ने का समय प्रश्न का नहीं
      if (mounted && !_submitted && (spec.examMode || !answers.containsKey(index))) times[index] = (times[index] ?? 0) + 1;
    });
    if (spec.examMode && spec.durationSec != null) {
      final left = widget.resume?.extra['left'];
      _left = left is num && left > 0 ? left.toInt() : spec.durationSec!;
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _left--);
        if (_left <= 0) submit(auto: true);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _qTimer?.cancel();
    _saveResume();
    RecordingController.instance.releaseShare();
    super.dispose();
  }

  /// प्रश्न पर जाएँ (प्रश्न-सूची, टेस्ट)
  void goTo(int i) => setState(() => index = i.clamp(0, qs.length - 1));

  void select(int option) {
    if (!spec.examMode && answers.containsKey(index)) return; // अभ्यास: पहला उत्तर पक्का
    final st = AppScope.read(context);
    final right = option == qs[index].answer;
    setState(() {
      answers[index] = option;
      if (!spec.examMode) {
        final b = combo.hit(right, bonusFor: spec.track ? CoinRules.comboBonus : null);
        comboAt[index] = (combo.streak, b);
      }
    });
    if (spec.examMode) {
      // परीक्षा-मोड: सही/ग़लत नहीं बताते — बस हल्का click
      if (st.hapticOn) Haptics.click();
      _saveResume();
      return;
    }
    // v0.3.9 (निदेशक): सही = ऊँची होती "डिंग" (लगातार सही के साथ एक-एक सुर); 5 और 10 लगातार पर शाबाशी की आवाज़
    right ? st.fb.correct(streak: combo.streak) : st.fb.wrong();
    if (right && st.soundOn && (combo.streak == 5 || combo.streak == 10)) {
      final line = st.s.t(combo.streak == 10 ? 'streak_say10' : 'streak_say5');
      Future<void>.delayed(const Duration(milliseconds: 450), () => Speaker.instance.speak(line, st.lang));
    }
    if ((comboAt[index]?.$2 ?? 0) > 0) Future<void>.delayed(const Duration(milliseconds: 220), st.fb.combo);
    if (spec.track) st.progress.answer(spec.exam, qs[index], right, save: false);
    _saveResume();
  }

  /// "टेस्ट जमा करें" — कभी भी; पहले सार: "उत्तर दिए: 62 · बिना उत्तर: 38 · बाद में देखें: 4"
  Future<void> confirmSubmit() async {
    final s = AppScope.read(context).s;
    final left = qs.length - answers.length;
    final body = s.f('submit_summary', {'a': answers.length, 'u': left, 'r': review.length});
    final ok = await confirm(context, s.t('submit_q'), body, s.t('submit'));
    if (ok) submit();
  }

  /// लगा समय: घड़ी वाले टेस्ट में घड़ी से (अधूरा छोड़कर दोबारा खोला हो तो पहले का भी), बाकी में खोलने से अब तक
  int get _spentSec => spec.examMode && spec.durationSec != null
      ? (spec.durationSec! - _left).clamp(0, spec.durationSec!)
      : AppScope.read(context).now.difference(_start).inSeconds;

  /// जमा — अंक (negative marking सहित), प्रगति, सिक्के, रिकॉर्ड (recordRun — खेल-मोड भी यही बुलाता है)
  void submit({bool auto = false}) {
    if (_submitted) return;
    _submitted = true;
    _timer?.cancel();
    _bank.clear(_rkey);
    final st = AppScope.read(context);
    final run = recordRun(st, spec, qs, answers,
        durationSec: _spentSec, comboBonus: combo.bonus, attemptId: attemptId, answeredLive: !spec.examMode);
    // समय ख़त्म होते वक़्त कोई खिड़की (जमा करें?, प्रश्न-सूची, रफ़) खुली हो तो पहले वह बंद; वरना नतीजा उसकी जगह
    // लेता और पीछे जाने पर ख़त्म हो चुका टेस्ट फिर दिखता।
    final own = ModalRoute.of(context);
    if (own != null && own.isActive && !own.isCurrent) Navigator.popUntil(context, (r) => r == own);
    Navigator.pushReplacement(
        context, page(ResultScreen(spec: spec.displayed(qs, attemptId), result: run.result, answers: Map.of(answers), record: run.record, auto: auto, times: Map.of(times))));
  }

  /// पावर-अप (सिर्फ़ अभ्यास में — package का नियम: मॉक/PYQ में नहीं): 50-50 दो ग़लत विकल्प हटाता है,
  /// संकेत एक ग़लत विकल्प हटाता है।
  Widget _powerUps(BuildContext context, Question q) {
    final st = AppScope.of(context);
    final c = st.coins;
    final hint = c.powerUps['pu_hint'] ?? 0, fifty = c.powerUps['pu_fifty_fifty'] ?? 0;
    if (hint == 0 && fifty == 0) return const SizedBox();
    final opts = q.options(st.lang).length;
    void remove(int n, String id) {
      final h = _hidden.putIfAbsent(index, () => <int>{});
      final wrong = [for (var i = 0; i < opts; i++) if (i != q.answer && !h.contains(i)) i]..shuffle();
      if (wrong.length <= 1 || !c.usePowerUp(id)) return;
      setState(() => h.addAll(wrong.take(n.clamp(0, wrong.length - 1))));
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Wrap(spacing: 8, children: [
        if (fifty > 0) ActionChip(avatar: const Icon(Icons.filter_2_rounded, size: 16, color: C.mcq), label: Text('50-50 ×$fifty'), onPressed: () => remove(2, 'pu_fifty_fifty')), // oval-ok: chip का आकार थीम (chipTheme) से तिरछा
        if (hint > 0) ActionChip(avatar: const Icon(Icons.lightbulb_rounded, size: 16, color: C.gold), label: Text('${st.s.t('hint')} ×$hint'), onPressed: () => remove(1, 'pu_hint')), // oval-ok: chip का आकार थीम (chipTheme) से तिरछा
      ]),
    );
  }

  /// प्रश्न का पट्टी-रंग: 0 बाकी (स्लेटी) · 1 उत्तर दिया (हरा) · 2 बाद में देखें (बैंगनी) · 3 उत्तर + बाद में (बैंगनी + बिंदु)
  int stateOf(int i) => review.contains(i) ? (answers.containsKey(i) ? 3 : 2) : (answers.containsKey(i) ? 1 : 0);

  void _palette() {
    final st = AppScope.read(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) {
      final s = AppScope.of(c).s;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(key: const ValueKey('palette_sheet'), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.f('answered_of', {'a': answers.length, 'n': qs.length}), style: h2),
              const SizedBox(height: 6),
              const PaletteLegend(),
              for (final (sub, ids) in sections) ...[
                const SizedBox(height: 12),
                if (sections.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('${sectionName(st, sub)} · ${ids.where(answers.containsKey).length}/${ids.length}', style: ts(15, w: FontWeight.w800, c: C.gold)),
                  ),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final i in ids)
                    PaletteDot(
                      n: i + 1,
                      state: stateOf(i),
                      current: i == index,
                      size: 42,
                      onTap: () {
                        Navigator.pop(c);
                        goTo(i);
                      },
                    ),
                ]),
              ],
            ]),
          ),
        ),
      );
    },
    );
  }

  /// टॉपिक-क्विज़ हो तो ऊपर पतली पट्टी "📍 विषय › भाग › टॉपिक" (बीच टेस्ट में टॉपिक नहीं बदलता)
  Widget? _topicBar(AppState st) {
    if (spec.ref == null || !(spec.kind == 'topic' || spec.kind == 'weak')) return null;
    final t = st.repo.manifestIfLoaded(spec.exam)?.topicById[spec.ref];
    if (t == null) return null;
    final c = t.chapter;
    final path = [c.subject.name(st.lang), if (c.subject.chapters.length > 1) c.name(st.lang), t.name(st.lang)].join(' › ');
    return TopicBar(path, changeLabel: st.s.t('pk_change'));
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final q = qs[index];
    final answered = answers.containsKey(index);
    final reveal = !spec.examMode && answered;
    final last = index == qs.length - 1;
    final bar = _topicBar(st);
    final streak = spec.examMode ? 0 : combo.streak;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_edge.currentState?.open ?? false) return _edge.currentState!.setOpen(false);
        final ok = await confirm(context, s.t('leave_test_q'), s.t(answers.isEmpty ? 'leave_test_b0' : 'leave_test_b'), s.t('leave'));
        if (ok && context.mounted) {
          st.progress.commit();
          Navigator.pop(context);
        }
      },
      child: DiaryEdge(
        key: _edge,
        ownsBack: false,
        scratch: spec.examMode ? _scratch : null,
        calculator: !spec.examMode,
        target: spec.examMode ? DiaryTarget('scratch:${q.id}', const {}) : _diaryOf(st, q),
        child: Scaffold(
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.close_rounded), tooltip: s.t('leave'), onPressed: () => Navigator.maybePop(context)),
          titleSpacing: 0,
          // परीक्षा-मोड में घड़ी भी है — तब सिर्फ़ "12/100" (कटे नहीं)
          title: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(spec.examMode && spec.durationSec != null ? '${index + 1}/${qs.length}' : s.f('q_of', {'i': index + 1, 'n': qs.length}),
                maxLines: 1, style: spec.examMode && spec.durationSec != null ? numStyle(17, color: Plain.on ? barInk : C.text) : ts(18, w: FontWeight.w800, c: Plain.on ? barInk : C.text)),
          ),
          actions: [
            if (streak >= 3) Padding(padding: const EdgeInsets.only(right: 4), child: ComboBadge(streak: streak)),
            if (spec.examMode && spec.durationSec != null)
              Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: ShapeDecoration(
                      color: _left < 300 ? C.redBg : C.tint(C.mock, .14),
                      shape: SlantBorder(slant: 6, side: BorderSide(color: _left < 300 ? C.red : C.mock.withValues(alpha: .6))),
                    ),
                    child: Row(children: [
                      // 320 dp: घड़ी का आइकन छोड़ें — "12/100" और "टेस्ट जमा करें" पूरे दिखें
                      if (MediaQuery.sizeOf(context).width >= 350) ...[
                        Icon(Icons.timer_rounded, size: 16, color: _left < 300 ? C.redText : C.mock),
                        const SizedBox(width: 4),
                      ],
                      Text(fmtClock(_left.clamp(0, 1 << 30)), style: numStyle(14, color: _left < 300 ? C.redText : C.text)),
                    ]),
                  ),
                ),
              ),
            if (spec.examMode)
              // कभी भी जमा (सिर्फ़ आख़िरी प्रश्न पर नहीं) — पहले सार दिखता है
              Padding(
                padding: const EdgeInsets.only(left: 4, right: 8),
                child: Semantics(
                  button: true,
                  label: s.t('submit'),
                  excludeSemantics: true,
                  child: OpGesture(
                    key: const ValueKey('exam_submit'),
                    behavior: HitTestBehavior.opaque,
                    onTap: confirmSubmit,
                    child: SizedBox(
                      height: Plain.h(44),
                      child: Center(
                        child: Container(
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          alignment: Alignment.center,
                          decoration: const ShapeDecoration(
                            shape: SlantBorder(slant: 7),
                            gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF7BE495, 0xFF7BE495, 0xFF157A3C), G.green]),
                            shadows: [OpGlow(color: Duo(0xFF0E5A2C, 0xFF0E5A2C, 0xFF0F7036), offset: Offset(0, 2.5))],
                          ),
                          child: Text(s.t('submit'), maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13.5, color: Duo(0xFF052611, 0xFFE0FBE9, 0xFFE6F4EB), height: 1.1)),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            else
              IconButton(icon: const Icon(Icons.grid_view_rounded), tooltip: s.t('palette'), onPressed: _palette),
          ],
        ),
        body: StudyZone(
          kind: 'test',
          topic: spec.kind == 'topic' && spec.ref != null ? '${spec.exam}|${spec.ref}' : null,
          child: Column(children: [
            ?bar,
            if (spec.examMode) ExamSectionBar(state: this),
            if (!spec.examMode) Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: QTicks(n: qs.length, index: index, state: [
                for (var i = 0; i < qs.length; i++)
                  !answers.containsKey(i) ? 0 : (spec.examMode ? 3 : (answers[i] == qs[i].answer ? 1 : 2)),
              ]),
            ),
            Expanded(
              child: ListView(key: const ValueKey('q_scroll'), padding: const EdgeInsets.fromLTRB(16, 10, 24, 16), children: [
                // v0.4 (निदेशक): नए बच्चे को साफ़ दिखे कि प्रश्न यहाँ है — बड़ी सुनहरी तिरछी पट्टी
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: QuestionBand(s.f('q_band', {'i': index + 1, 'n': qs.length}), key: const ValueKey('q_band')),
                  ),
                ),
                if (spec.examMode) ExamQuestionTop(state: this),
                if (!spec.examMode && !answered) _powerUps(context, q),
                QuestionView(
                  q: q,
                  lang: st.mcqLangFor(spec.exam),
                  selected: answers[index],
                  reveal: reveal,
                  onSelect: select,
                  wasMistake: _wasMistake.contains(q.id),
                  hidden: _hidden[index] ?? const {},
                  showTags: !spec.examMode && spec.track,
                  combo: reveal && (comboAt[index]?.$2 ?? 0) > 0 ? comboAt[index] : null,
                ),
                // फ़ोन-जाँच 3, खंड B: प्रश्न के नीचे की ख़ाली जगह में हिं|EN — प्रश्न+विकल्प तुरंत, उत्तर/प्रगति वही
                // (परीक्षा-मोड में यही बटन प्रश्न के ऊपर है, इसलिए वहाँ दोबारा नहीं)
                if (!spec.examMode) Padding(
                  padding: const EdgeInsets.only(top: 10),
                  // उत्तर दिखने के बाद बाईं ख़ाली जगह में "ग्रुप में पूछो" (ऊपर कोई नया बटन नहीं)
                  child: Row(children: [
                    Expanded(child: Align(alignment: Alignment.centerLeft, child: reveal && AskGroupBtn.shows(context, q) ? AskGroupBtn(q: q, lang: st.mcqLangFor(spec.exam)) : null)),
                    McqLangToggle(key: const ValueKey('mcq_lang_below'), value: st.mcqLangFor(spec.exam), onChanged: (l) => st.setMcqLang(spec.exam, l)),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
        bottomNavigationBar: spec.examMode ? ExamBottom(state: this) : SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: Row(children: [
              if (spec.examMode) ...[
                SizedBox(
                  width: 52,
                  child: TonalBtn('', color: C.muted, icon: Icons.chevron_left_rounded, onPressed: index == 0 ? null : () => setState(() => index--)),
                ),
                const SizedBox(width: 8),
              ] else ...[
                // फ़ोन-जाँच 3, खंड B: अभ्यास में पीछे जाना (पहले का उत्तर व्याख्या सहित दिखता है)
                Expanded(
                  flex: 2,
                  child: _PrevQBtn(key: const ValueKey('q_prev'), label: s.t('mrv_prev'), onTap: index == 0 ? null : () => setState(() => index--)),
                ),
                const SizedBox(width: 6),
                // 25 दिसं (निदेशक): बीच में ही नतीजा देखना
                if (!last) ...[
                  Expanded(
                    flex: 2,
                    child: _PrevQBtn(key: const ValueKey('q_finish'), label: s.t('mcq_finish_early'), icon: Icons.flag_rounded, onTap: answers.isEmpty ? null : confirmSubmit),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
              Expanded(
                flex: 3,
                child: spec.examMode && !answered && !last
                    // परीक्षा-मोड, उत्तर से पहले: दूसरे दर्जे का "अगला (बिना उत्तर)" — "छोड़ें" नहीं (REPORT E2)
                    ? TonalBtn(s.t('next_unanswered'), key: const ValueKey('q_next'), color: C.muted, icon: Icons.arrow_forward_rounded, onPressed: () => setState(() => index++))
                    : PrimaryBtn(
                        last ? s.t('submit') : (spec.examMode ? s.t('next') : s.t('next_q')),
                        key: const ValueKey('q_next'),
                        icon: last ? Icons.flag_rounded : Icons.arrow_forward_rounded,
                        disabledReason: s.t('tap_an_answer'),
                        onPressed: (!spec.examMode && !answered)
                            ? null
                            : () {
                                if (last) {
                                  spec.examMode ? confirmSubmit() : submit();
                                } else {
                                  setState(() => index++);
                                }
                              },
                      ),
              ),
            ]),
          ),
        ),
      ),
      ),
    );
  }

  /// अभ्यास: इस प्रश्न का डायरी-पन्ना ("मेरी डायरी" में विषय और टॉपिक के साथ)
  DiaryTarget _diaryOf(AppState st, Question q) {
    final m = st.repo.manifestIfLoaded(spec.exam), t = q.topic == null ? null : m?.topicById[q.topic];
    final about = questionHead(q, st.lang);
    return DiaryTarget(q.id, {
      'kind': 'q', 'exam': spec.exam, 'subject': q.subject, 'qid': q.id, 'topic': ?q.topic, //
      'subjectName': ?m?.subject(q.subject)?.name(st.lang), 'topicName': ?t?.name(st.lang), 'about': about.length > 160 ? about.substring(0, 160) : about,
    });
  }
}

/// फ़ोन-जाँच 3, खंड B: अभ्यास का "‹ पिछला प्रश्न" — तिरछा आयत (ओवल नहीं), नीली रेखा; पहले प्रश्न पर फीका
class _PrevQBtn extends StatelessWidget {
  const _PrevQBtn({super.key, required this.label, this.icon = Icons.chevron_left_rounded, this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    final fg = on ? C.text : C.faint;
    return Semantics(
      button: true,
      enabled: on,
      label: label,
      excludeSemantics: true,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(height: Plain.h(46), child: _mid(Container(
          height: Plain.on ? Plain.btnWide : 46,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: ShapeDecoration(
            color: on ? const Duo(0xFF16233A, 0xFFF4EBD3, 0xFFFFFFFF) : C.card,
            shape: SlantBorder(slant: 10, side: BorderSide(color: on ? (Plain.on ? Plain.edge : C.mcq.withValues(alpha: .8)) : C.line, width: Plain.on ? 1 : 1.4)),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 22, color: fg),
              const SizedBox(width: 2),
              Text(label, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontSize: 15.5, fontWeight: FontWeight.w800, color: fg, height: 1.1)),
            ]),
          ),
        ))),
      ),
    );
  }
}

/// लाइट की पतली पट्टी ऊँची जगह के बीच में; डार्क में डिब्बा पूरी जगह भरता है
Widget _mid(Widget w) => Plain.on ? Center(child: w) : w;

/// "🔥 5" — लगातार सही का बिल्ला (ऊपर-दाएँ); पड़ाव जितना बड़ा, चमक उतनी
class ComboBadge extends StatelessWidget {
  const ComboBadge({super.key, required this.streak});
  final int streak;
  @override
  Widget build(BuildContext context) {
    final hot = streak >= 10 ? C.hard : (streak >= 5 ? C.physical : C.medium);
    return Semantics(
      label: AppScope.of(context).s.f('combo_badge', {'n': streak}),
      child: Container(
        key: const ValueKey('combo_badge'),
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: ShapeDecoration(
          shape: ChamferBorder(cut: 7, corners: const [true, true, true, true], gradient: neonEdge(hot), width: 1.3),
          gradient: OpLinear(colors: [C.tint(hot, Duo.light ? .2 : .45), C.tint(hot, Duo.light ? .08 : .18)]),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.local_fire_department_rounded, size: 18, color: G.readable(hot)),
          const SizedBox(width: 2),
          Text('$streak', style: numStyle(15, color: C.hi)),
        ]),
      ),
    );
  }
}

/// खानेदार प्रश्न-पट्टी: हर प्रश्न एक खाना (0 बाकी · 1 सही हरा · 2 ग़लत लाल · 3 दिया (परीक्षा) बैंगनी), अभी वाला उभरा।
/// 30 से ज़्यादा प्रश्न: सादी XP-पट्टी।
class QTicks extends StatelessWidget {
  const QTicks({super.key, required this.n, required this.index, required this.state});
  final int n, index;
  final List<int> state;
  @override
  Widget build(BuildContext context) {
    if (n > 30) return HudBar(value: (index + 1) / n, color: C.mcq, segments: 20, height: 6);
    return SizedBox(
      height: 6,
      child: Row(children: [
        for (var i = 0; i < n; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: opRadius(3),
                color: switch (state[i]) { 1 => C.easy, 2 => C.hard, 3 => C.mcq, _ => i == index ? C.mcq.withValues(alpha: .55) : C.hi.withValues(alpha: .10) },
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

/// "हिंदी | English" — सिर्फ़ इस MCQ स्क्रीन के प्रश्न/विकल्प/व्याख्या की भाषा (ऐप की भाषा नहीं)
class McqLangToggle extends StatelessWidget {
  const McqLangToggle({super.key, required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    Widget seg(String code, String label) {
      final sel = value == code;
      return Semantics(
        button: true,
        selected: sel,
        label: label,
        child: InkWell(
          customBorder: const SlantBorder(slant: 6),
          onTap: sel ? null : () => onChanged(code),
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: 44, minHeight: Plain.h(36)),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              // समीक्षा 12 🟠8(क): ओवल कैप्सूल नहीं — तिरछा आयताकार
              // निदेशक (20 दिसं): चुना = सुनहरा, बाक़ी = डिम
              decoration: ShapeDecoration(color: sel ? G.goldB : Colors.transparent, shape: const SlantBorder(slant: 6)),
              child: Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: sel ? G.onGold : C.muted)),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: const ShapeDecoration(color: C.card, shape: SlantBorder(slant: 8, side: BorderSide(color: C.line))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [seg('hi', 'हिंदी'), seg('en', 'English')]),
    );
  }
}

/// एक प्रश्न: पाठ + विकल्प (+ अभ्यास/समीक्षा में सही/ग़लत, व्याख्या, जुड़े तथ्य, चित्र)
class QuestionView extends StatelessWidget {
  const QuestionView(
      {super.key, required this.q, required this.lang, this.selected, this.reveal = false, this.onSelect, this.wasMistake = false, this.hidden = const {}, this.showTags = false, this.combo});

  /// इस उत्तर पर combo का पड़ाव (लड़ी, बोनस) — उत्तर के बाद पट्टी "🔥 3 लगातार! +5"
  final (int, int)? combo;

  /// प्रकार-badge ("कथन-आधारित") और स्तर-बिंदु — सिर्फ़ अभ्यास में, परीक्षा-मोड में नहीं
  final bool showTags;
  final Set<int> hidden;
  final Question q;

  /// माँगी गई भाषा (MCQ toggle); प्रश्न उस भाषा में न हो तो दूसरी भाषा + छोटा नोट
  final String lang;
  final int? selected;
  final bool reveal, wasMistake;
  final ValueChanged<int>? onSelect;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final show = q.showLang(lang);
    final fallback = show != lang && q.subject != 'english' && q.subject != 'hindi';
    final opts = q.options(show);
    final exp = q.explanation(show);
    final expFallback = !fallback && exp != null && !q.hasExplanation(show) && q.hasExplanation(show == 'en' ? 'hi' : 'en');
    final skipped = selected == null || selected! < 0;
    final facts = q.factsIn(show);
    final diagram = q.img == null ? null : st.repo.diagram(q.img!);
    // सुमेलन/क्रम के कूट-विकल्प ("A-2, B-1 …") — बराबर खानों में
    final codes = codeOptions(q, show);
    final st0 = selected == null || selected! < 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        if (wasMistake) Tag(s.t('not_done_before'), color: C.medium, bg: C.tint(C.medium, .16), icon: Icons.history_rounded),
        if (q.origin == 'pyq' && q.pyqLabel != null) Tag('PYQ · ${AppScope.of(context).lang == 'en' ? pyqLabelEn(q.pyqLabel!) : q.pyqLabel!}', color: C.notes, bg: C.tint(C.notes, .16)),
        if (fallback) Tag(s.t(lang == 'en' ? 'en_not_available' : 'hi_not_available'), color: C.muted, bg: C.card2, icon: Icons.translate_rounded),
        if (q.timeSensitive) Tag(s.t('ts_check_date'), color: C.orange, bg: C.orangeBg, icon: Icons.event_rounded),
        if (showTags && q.qt != 'simple') Tag(s.t('qt_${q.qt}'), color: C.mcq, bg: C.tint(C.mcq, .18), icon: q.qt == 'match' ? Icons.compare_arrows_rounded : null),
        if (showTags) DiffDots(df: q.df),
      ]),
      if (wasMistake || q.origin == 'pyq' || fallback || showTags || q.timeSensitive) const SizedBox(height: 8),
      OnPaper(child: QuestionBody(q: q, lang: show)),
      const SizedBox(height: 12),
      for (var i = 0; i < opts.length; i++)
        if (!hidden.contains(i) || reveal) ...[
          OptionRow(
            key: ValueKey('opt_$i'),
            letter: String.fromCharCode(65 + i),
            text: opts[i],
            code: codes?[i],
            arrows: q.qt == 'sequence',
            reasoning: isReasoning(q.subject),
            state: !reveal
                ? (selected == i ? OptState.selected : OptState.idle)
                : (i == q.answer ? OptState.correct : (selected == i ? OptState.wrong : OptState.idle)),
            onTap: onSelect == null ? null : () => onSelect!(i),
          ),
          const SizedBox(height: 6),
        ],
      if (reveal && combo != null) ...[const SizedBox(height: 4), ComboBanner(streak: combo!.$1, bonus: combo!.$2)],
      if (reveal) ...[
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: st0 ? C.card : (selected == q.answer ? C.tint(C.easy, .10) : C.tint(C.hard, .10)),
            borderRadius: opRadius(14),
            border: Border.all(color: st0 ? C.line : (selected == q.answer ? C.easy.withValues(alpha: .45) : C.hard.withValues(alpha: .45))),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(skipped ? Icons.info_outline_rounded : (selected == q.answer ? Icons.check_circle_rounded : Icons.cancel_rounded),
                  color: skipped ? C.gold : (selected == q.answer ? C.easy : C.hard)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  skipped
                      ? s.f('right_ans', {'a': String.fromCharCode(65 + q.answer)})
                      : (selected == q.answer ? s.t('correct') : s.f('wrong_ans', {'a': String.fromCharCode(65 + q.answer)})),
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: skipped ? C.gold : (selected == q.answer ? C.greenText : C.redText)),
                ),
              ),
            ]),
            if (MatchAnswerTable.canShow(q, show)) ...[
              const SizedBox(height: 8),
              MatchAnswerTable(q: q, lang: show, chosen: selected),
            ],
            if (exp != null) ...[
              const SizedBox(height: 8),
              Text(s.t('explanation'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: C.muted)),
              const SizedBox(height: 2),
              codeText(exp, reasoning: isReasoning(q.subject), style: const TextStyle(fontSize: 15, height: 1.5, color: C.text)),
              if (expFallback) Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.t('exp_hi_only'), style: tiny)),
            ],
            if (facts.isNotEmpty) ...[
              const SizedBox(height: 10),
              FactsList(facts: facts, reasoning: isReasoning(q.subject)),
            ],
            if (!skipped && selected != q.answer && onSelect != null) ...[
              const SizedBox(height: 6),
              Text(s.t('added_to_diary'), style: small),
            ],
          ]),
        ),
        if (diagram != null && !diagram.inQuestion) ...[
          const SizedBox(height: 12),
          DiagramCard(diagram: diagram, lang: show),
        ],
      ],
    ]);
  }
}

/// "🔥 3 लगातार! +5 बोनस सिक्के" — पड़ाव पर; लड़ी जितनी लंबी, असर उतना बड़ा (रंग, कण)। कोई सज़ा नहीं।
class ComboBanner extends StatelessWidget {
  const ComboBanner({super.key, required this.streak, required this.bonus});
  final int streak, bonus;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final hot = streak >= 10 ? C.hard : (streak >= 5 ? C.physical : C.medium);
    return Stack(clipBehavior: Clip.none, children: [
      Container(
        key: const ValueKey('combo_banner'),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: ShapeDecoration(
          shape: ChamferBorder(cut: 14, gradient: neonEdge(hot), width: 1.5),
          gradient: OpLinear(colors: [C.tint(hot, .30), const Duo(0xFF1A140C, 0xFFF4EEE7, 0xFFFFFFFF)]),
        ),
        child: Row(children: [
          Breathe(child: Icon(Icons.local_fire_department_rounded, size: 30 + (streak >= 5 ? 6 : 0) + (streak >= 10 ? 6 : 0), color: hot)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.f('combo_t', {'n': streak}), style: ts(19, w: FontWeight.w800, c: C.gold, h: 1.2)),
              Text(s.t('combo_s'), style: ts(12.5, c: C.muted, h: 1.3)),
            ]),
          ),
          Text('+$bonus', style: numStyle(24, color: C.gold)),
          const SizedBox(width: 4),
          const Icon(Icons.toll_rounded, color: C.gold, size: 20),
        ]),
      ),
      Positioned(right: 10, top: -50, child: Sparkles(color: hot, size: 140, count: 10 + 6 * (streak >= 5 ? 2 : 1), seed: streak)),
    ]);
  }
}

/// स्तर-बिंदु: ●○○ आसान · ●●○ मध्यम · ●●● कठिन
class DiffDots extends StatelessWidget {
  const DiffDots({super.key, required this.df});
  final int df;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final c = switch (df) { 1 => C.green, 2 => C.yellow, _ => C.red };
    return Semantics(
      label: s.t('df_$df'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: const ShapeDecoration(color: C.card2, shape: SlantBorder(slant: 6)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 1; i <= 3; i++)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              width: 7,
              height: 7,
              decoration: BoxDecoration(shape: BoxShape.circle, color: i <= df ? c : C.line), // oval-ok: कठिनाई-बिंदु
            ),
          const SizedBox(width: 5),
          Text(s.t('df_$df'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c)),
        ]),
      ),
    );
  }
}

/// "जुड़े तथ्य" — नींबू-हरे बिंदु; 3 से ज़्यादा हों तो "और देखें"
class FactsList extends StatefulWidget {
  const FactsList({super.key, required this.facts, this.reasoning = false});
  final bool reasoning;
  final List<String> facts;
  @override
  State<FactsList> createState() => _FactsListState();
}

class _FactsListState extends State<FactsList> {
  bool _all = false;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final shown = _all ? widget.facts : widget.facts.take(3).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.t('related_facts'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Plain.title(C.ol))),
      const SizedBox(height: 4),
      for (final f in shown)
        Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(margin: const EdgeInsets.only(top: 8, right: 8), width: 6, height: 6, decoration: const BoxDecoration(color: C.ol, shape: BoxShape.circle)), // oval-ok: सूचक-बिंदु
            Expanded(child: _factText(f)),
          ]),
        ),
      if (widget.facts.length > 3)
        InkWell(
          onTap: () => setState(() => _all = !_all),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(_all ? s.t('show_less') : s.f('show_more_n', {'n': widget.facts.length - 3}),
                style: const TextStyle(color: C.ol, fontWeight: FontWeight.w800, fontSize: 13.5)),
          ),
        ),
    ]);
  }

  /// वन-लाइनर "प्रश्न → उत्तर": उत्तर-भाग हाइलाइट
  Widget _factText(String f) {
    final m = RegExp(r'\s[→—]\s').firstMatch(f);
    const base = TextStyle(fontSize: 14.5, height: 1.45, color: C.text);
    if (m == null) return codeText(f, reasoning: widget.reasoning, style: base);
    return Text.rich(TextSpan(style: base, children: [
      TextSpan(text: f.substring(0, m.end)),
      TextSpan(text: f.substring(m.end), style: const TextStyle(color: C.ol, fontWeight: FontWeight.w700)),
    ]));
  }
}

/// चित्र-कार्ड: छूने पर बड़ा (zoom), नीचे शीर्षक और स्रोत/लाइसेंस
class DiagramCard extends StatelessWidget {
  const DiagramCard({super.key, required this.diagram, required this.lang});
  final Diagram diagram;
  final String lang;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final img = diagram.image;
    return Box(
      padding: const EdgeInsets.all(10),
      onTap: () => Navigator.push(context, page(DiagramZoom(diagram: diagram, lang: lang))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: opRadius(10),
          child: Container(
            color: C.bg,
            constraints: const BoxConstraints(maxHeight: 240),
            width: double.infinity,
            child: Image(image: img, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox(height: 60, child: Center(child: Icon(Icons.broken_image_outlined, color: C.faint)))),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text(diagram.caption(lang), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.35))),
          const Icon(Icons.zoom_in_rounded, color: C.gold, size: 20),
        ]),
        if (diagram.credit != null) Text('${s.t('source')}: ${diagram.credit}', style: tiny),
      ]),
    );
  }
}

enum OptState { idle, selected, correct, wrong }

/// MCQ विकल्प-पंक्ति (REPORT §12.2): 46 dp (लंबा हो तो लपेटकर), गोला 26, पूरी पंक्ति छूने योग्य।
/// 3D दबाव: नीचे 4 px किनार, दबाते ही (100 ms) बैठ जाती है। सूची में स्क्रॉल न हो सके (प्रश्न एक स्क्रीन में)
/// तो उत्तर दबाते ही (press-down) — तेज़ अहसास; स्क्रॉल हो सकता हो तो उँगली उठने पर (स्क्रॉल में ग़लती से उत्तर न लगे)।
/// चुना = बैंगनी किनार + भरा गोला ✓ · सही = हरा भराव + ✓ · ग़लत = लाल भराव + ✕ (सिर्फ़ रंग नहीं)।
class OptionRow extends StatefulWidget {
  const OptionRow({super.key, required this.letter, required this.text, required this.state, this.onTap, this.code, this.arrows = false, this.reasoning = false});

  /// तर्कशक्ति: "SOIL", "I", "0" जैसे कूट साफ़ फ़ॉन्ट में
  final bool reasoning;
  final String letter, text;
  final OptState state;
  final VoidCallback? onTap;

  /// कूट-विकल्प हो तो बराबर खानों में जोड़ियाँ (पाठ की जगह); स्क्रीन-रीडर के लिए मूल पाठ
  final CodeOption? code;
  final bool arrows;
  @override
  State<OptionRow> createState() => _OptionRowState();
}

class _OptionRowState extends State<OptionRow> {
  bool _down = false;
  bool _fired = false;

  bool _canScroll() {
    final p = Scrollable.maybeOf(context)?.position;
    return p == null || !p.hasContentDimensions || p.maxScrollExtent > 0;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final (bg, border, fg, edge) = switch (w.state) {
      OptState.idle => (const Duo(0xE6151A23, 0xFFFFFDF6, 0xE6FFFFFF), C.line, C.text, const Duo(0xFF0A0D13, 0xFFFFFDF6, 0xFFFFFFFF)),
      OptState.selected => (C.tint(C.mcq, .18), C.mcq, C.text, opShade(C.mcq, Colors.black, .55)),
      OptState.correct => (C.tint(C.easy, .20), C.easy, C.greenText, opShade(C.easy, Colors.black, .6)),
      OptState.wrong => (C.tint(C.hard, .18), C.hard, C.redText, opShade(C.hard, Colors.black, .6)),
    };
    final code = w.code;
    final pressed = _down && w.onTap != null;
    final mark = switch (w.state) {
      OptState.correct => Container(
          width: 26, height: 26, decoration: const BoxDecoration(shape: BoxShape.circle, color: C.easy), child: const Icon(Icons.check_rounded, size: 18, color: C.onAccent)), // oval-ok: सही/ग़लत चिह्न (radio जैसा)
      OptState.wrong => Container(
          width: 26, height: 26, decoration: const BoxDecoration(shape: BoxShape.circle, color: C.hard), child: const Icon(Icons.close_rounded, size: 18, color: C.onAccent)), // oval-ok: सही/ग़लत चिह्न (radio जैसा)
      OptState.selected => Container(
          width: 26, height: 26, decoration: const BoxDecoration(shape: BoxShape.circle, color: C.mcq), child: const Icon(Icons.check_rounded, size: 18, color: C.onAccent)), // oval-ok: सही/ग़लत चिह्न (radio जैसा)
      OptState.idle => Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.faint, width: 1.6)), // oval-ok: radio-गोला
          child: Text(w.letter, style: numStyle(13, color: C.muted)),
        ),
    };
    return Semantics(
      button: true,
      selected: w.state == OptState.selected,
      label: '${w.letter}. ${w.text}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: w.onTap == null
            ? null
            : (_) {
                setState(() => _down = true);
                _fired = false;
                if (!_canScroll()) {
                  _fired = true;
                  w.onTap!();
                }
              },
        onTapUp: w.onTap == null
            ? null
            : (_) {
                setState(() => _down = false);
                if (!_fired) w.onTap!();
              },
        onTapCancel: () => setState(() => _down = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          margin: EdgeInsets.only(top: pressed ? 3 : 0),
          padding: EdgeInsets.only(bottom: pressed ? 1 : 4),
          // समीक्षा 12 🟠8: विकल्प-डिब्बे भी कटे-कोने वाले (गोल कोने नहीं), बाक़ी गेम-रूप जैसे
          decoration: ShapeDecoration(color: Plain.on ? Colors.transparent : edge, shape: const ChamferShape(cut: 10)),
          child: Container(
          constraints: BoxConstraints(minHeight: Plain.h(42)),
          padding: const EdgeInsets.fromLTRB(12, 7, 12, 7),
          decoration: ShapeDecoration(
            color: Color.alphaBlend(bg, C.bg),
            shape: ChamferShape(cut: 10, side: BorderSide(color: border, width: w.state == OptState.idle ? 1 : 1.6)),
          ),
          child: Row(children: [
            mark,
            const SizedBox(width: 12),
            Expanded(
              child: code == null
                  ? codeText(w.text, reasoning: w.reasoning, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg, height: 1.3))
                  : CodeOptionView(code: code, color: fg, arrows: w.arrows),
            ),
          ]),
          ),
        ),
      ),
    );
  }
}

class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.spec, required this.result, required this.answers, required this.record, this.auto = false, this.times = const {}});

  /// हर प्रश्न पर लगे सेकंड
  final Map<int, int> times;
  final TestSpec spec;
  final ScoreResult result;
  final Map<int, int> answers;
  final TestRecord record;
  final bool auto;

  /// ग़लत हुए प्रश्न — "ग़लतियाँ सुधारें" (सबसे बड़ा बटन) इन्हीं का नया अभ्यास
  List<Question> get wrongQs => [
        for (var i = 0; i < spec.questions.length; i++)
          if (answers[i] != null && answers[i] != spec.questions[i].answer) spec.questions[i],
      ];

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final man = st.repo.manifestIfLoaded(spec.exam);
    final pct = result.pct;
    final topic = spec.kind == 'topic' && spec.ref != null ? man?.topicById[spec.ref] : null;
    final next = topic == null ? null : nextTopicInChapter(topic);
    final wrong = wrongQs;
    final ringColor = pct >= 80 ? C.easy : (pct >= 50 ? C.medium : C.mcq);
    void review([McqFilter f = McqFilter.all]) => Navigator.push(context, page(ReviewScreen(spec: spec, answers: answers, times: times, filter: f)));
    // मुख्य काम पहले (सुनहरा), सब बटन एक पंक्ति में: ग़लतियाँ सुधारें · अगला टॉपिक/बॉस · बंद करें
    final buttons = <(Key, String, IconData, VoidCallback)>[
      if (wrong.isNotEmpty)
        (
          const ValueKey('fix_mistakes'),
          s.f('fix_mistakes', {'n': wrong.length}),
          Icons.healing_rounded,
          // ग़लतियाँ सुधारें = अभ्यास → खेल-मोड (परिणाम पीछे बना रहता है)
          () => openGamePractice(context, TestSpec(kind: 'mistakes', exam: spec.exam, title: s.t('fix_mistakes_t'), questions: wrong, track: spec.track)),
        ),
      if (next != null)
        (const ValueKey('res_next'), s.t('rw_next_topic'), Icons.arrow_forward_rounded, () => _nextTopic(context, next))
      else if (wrong.isEmpty && topic != null && topic.chapter.topics.last == topic)
        (const ValueKey('res_boss'), s.t('pk_boss'), Icons.local_fire_department_rounded, () => startTest(context, () => Launch.boss(st, spec.exam, topic.chapter))),
      (const ValueKey('res_close'), s.t('close'), Icons.close_rounded, () => Navigator.pop(context)),
    ];
    final subjects = spec.kind == 'week_test'
        ? WeekTopicsBox(spec: spec, answers: answers, record: record)
        : record.bySubject.length < 2
        ? null
        : Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('by_subject'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Plain.title(C.gold))),
              for (final e in record.bySubject.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(children: [
                    Expanded(child: Text(man?.subject(e.key)?.name(st.lang) ?? e.key, style: const TextStyle(fontWeight: FontWeight.w600))),
                    Text('${e.value[1]}/${e.value[0]}', style: numStyle(14, color: C.muted)),
                    const SizedBox(width: 10),
                    SizedBox(width: 90, child: HudBar(value: e.value[0] == 0 ? 0 : e.value[1] / e.value[0], color: C.mcq, segments: 8, height: 8)),
                  ]),
                ),
            ]),
          );
    return Scaffold(
      appBar: AppBar(title: BarTitle(s.t('result'))),
      // निदेशक (27 दिसं): सार और पतले बटन ऊपर के आधे में, नीचे कम से कम आधे पन्ने में हर प्रश्न का नतीजा
      body: LayoutBuilder(
        builder: (context, box) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ConstrainedBox(
            // बहुत बड़े अक्षर पर सार खिसकता है, बटन नहीं छिपते
            constraints: BoxConstraints(maxHeight: math.max(60, box.maxHeight * .5 - 48)),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (auto)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(children: [
                      Icon(Icons.timer_off_rounded, size: 16, color: C.medium.pg),
                      const SizedBox(width: 5),
                      Expanded(child: Text(s.t('auto_submitted'), style: tiny.copyWith(color: C.text.pg))),
                    ]),
                  ),
                Row(children: [
                  Ring(value: pct / 100, size: 54, stroke: 6, color: ringColor, child: Text('${pct.round()}%', style: numStyle(14).pg)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(spec.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: small.copyWith(height: 1.25).pg),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: result.score),
                        duration: GfxScope.still(context) ? Duration.zero : const Duration(milliseconds: 900),
                        curve: Curves.easeOutCubic,
                        builder: (context, v, _) => Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                          Text(fmtNum(v == result.score ? v : (v * 4).round() / 4), key: const ValueKey('res_score'), style: numStyle(25).copyWith(height: 1.2).pg),
                          Text(' / ${fmtNum(result.max)}', style: numStyle(15, color: C.muted.pg)),
                        ]),
                      ),
                    ]),
                  ),
                ]),
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: const ShapeDecoration(shape: SlantBorder(slant: 7, side: BorderSide(color: C.line)), color: C.card),
                  child: Row(children: [
                    _stat(s.t('r_correct'), '${result.correct}', C.easy),
                    _stat(s.t('r_wrong'), '${result.wrong}', C.hard),
                    _stat(s.t('r_skipped'), '${result.skipped}', C.muted),
                    _stat(s.t('r_time'), fmtClock(record.durationSec), C.text),
                  ]),
                ),
                if (spec.perWrong > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(s.f('neg_applied', {'n': fmtNum(result.negativeApplied), 'w': fmtNum(spec.perWrong)}), style: tiny.copyWith(color: C.text.pg), textAlign: TextAlign.center),
                  ),
                if (spec.markingNote != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(spec.markingNote!, style: tiny.pg, textAlign: TextAlign.center)),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
            child: Row(key: const ValueKey('res_btns'), children: [
              for (final (i, b) in buttons.indexed) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  flex: i == 0 && buttons.length > 1 ? 14 : 10,
                  child: SlimBtn(b.$2, key: b.$1, icon: b.$3, gold: i == 0, tone: i == buttons.length - 1 ? C.muted : C.notes, onTap: b.$4),
                ),
              ],
            ]),
          ),
          Expanded(child: McqResultBox(questions: spec.questions, answers: answers, lang: st.mcqLangFor(spec.exam), onExpand: review, lead: subjects, leadFirst: spec.kind == 'week_test', times: times,
              onOpen: (i) => Navigator.push(context, page(ReviewScreen(spec: spec, answers: answers, times: times, only: i))))),
        ]),
      ),
    );
  }

  /// अगला टॉपिक: उसका पहला खुला तरीक़ा (नोट्स → वन-लाइनर → 10 प्रश्न)
  void _nextTopic(BuildContext context, Topic t) {
    final st = AppScope.read(context);
    final p = StudyPick(subject: t.chapter.subject, chapter: t.chapter, topic: t, scope: PickScope.topic, tab: 0);
    final open = enabledTabs(p);
    final tab = open.isEmpty ? 2 : open.first;
    st.setStudyFinder(spec.exam, {...?st.studyFinder[spec.exam], 'sub': t.chapter.subject.id, 'ch': t.chapter.id, 'tp': t.id});
    if (tab == 0) {
      Navigator.pushReplacement(context, page(NotesScreen(exam: spec.exam, topic: t)));
    } else if (tab == 1) {
      Navigator.pushReplacement(context, page(OneLinersScreen(exam: spec.exam, subject: t.chapter.subject, topic: t)));
    } else {
      startTest(context, () => Launch.topicPractice(st, spec.exam, t));
    }
  }

  Widget _stat(String label, String value, Color c) => Expanded(
        child: Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, maxLines: 1, style: numStyle(17, color: c).copyWith(height: 1.15))),
          FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: tiny.copyWith(height: 1.15))),
        ]),
      );
}

/// पूरे पन्ने में हर प्रश्न, सब विकल्पों और व्याख्या के साथ; ऊपर "सब / केवल ग़लत / छोड़े"। "पीछे" से नतीजे पर वापस।
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.spec, required this.answers, this.times = const {}, this.filter = McqFilter.all, this.only});

  /// केवल यही प्रश्न (नतीजे की पंक्ति छूने पर)
  final int? only;
  final Map<int, int> times;
  final TestSpec spec;
  final Map<int, int> answers;
  final McqFilter filter;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late McqFilter _f = widget.filter;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final spec = widget.spec;
    final answers = widget.answers;
    final idx = widget.only != null ? [widget.only!] : mcqFilterIdx(spec.questions, answers, _f);
    final lang = st.mcqLangFor(spec.exam);
    return Scaffold(
      appBar: AppBar(title: BarTitle(s.t('review')), actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Center(child: McqLangToggle(value: st.mcqLangFor(spec.exam), onChanged: (l) => st.setMcqLang(spec.exam, l))),
        ),
      ]),
      body: Column(children: [
        if (widget.only == null) Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: McqFilterBar(questions: spec.questions, answers: answers, value: _f, onChanged: (f) => setState(() => _f = f)),
        ),
        Expanded(
          child: ListView.separated(
            key: ValueKey(_f),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            itemCount: idx.isEmpty ? 1 : idx.length,
            separatorBuilder: (_, _) => const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider()),
            itemBuilder: (context, k) {
              if (idx.isEmpty) return const McqNoWrong();
              final i = idx[k];
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: QuestionBand(s.f('q_band', {'i': i + 1, 'n': spec.questions.length}), live: false, size: 15)),
                  if ((widget.times[i] ?? 0) > 0) ...[const SizedBox(width: 8), QTimeTag(widget.times[i]!, onPage: true)],
                  const Spacer(),
                  FavStar(favOfQuestion(spec.questions[i], exam: spec.exam, lang: st.lang, kind: spec.kind), onPage: true),
                ]),
                const SizedBox(height: 4),
                if (answers[i] == null) ...[Tag(s.t('r_skipped')), const SizedBox(height: 8)],
                QuestionView(q: spec.questions[i], lang: lang, selected: answers[i] ?? -1, reveal: true, showTags: !spec.examMode),
                QExtras(
                  q: spec.questions[i],
                  exam: spec.exam,
                  lang: lang,
                  facts: false, // ऊपर व्याख्या के साथ
                  chosen: switch (answers[i]) { final a? when a >= 0 => spec.questions[i].options(spec.questions[i].showLang(lang)).elementAtOrNull(a), _ => null },
                ),
                if (AskGroupBtn.shows(context, spec.questions[i])) AskGroupBtn(q: spec.questions[i], lang: lang),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------ v0.3.2: परीक्षा-मोड असली CBT जैसा (निदेशक)

/// पेपर के खंड: विषय-वार, पेपर के क्रम में (प्रश्न-क्रम नहीं बदलता; विषय बीच-बीच में आए तो भी उसी खंड में)
List<(String, List<int>)> examSections(List<Question> qs) {
  final order = <String>[];
  final by = <String, List<int>>{};
  for (var i = 0; i < qs.length; i++) {
    final k = qs[i].subject;
    if (!by.containsKey(k)) order.add(k);
    by.putIfAbsent(k, () => []).add(i);
  }
  return [for (final k in order) (k, by[k]!)];
}

String sectionName(AppState st, String subject) {
  for (final e in st.profile.exams.followedBy([st.exam])) {
    final n = st.repo.manifestIfLoaded(e)?.subject(subject)?.name(st.lang);
    if (n != null) return n;
  }
  return subject;
}

/// खंड (विषय) का ड्रॉप-डाउन + "सभी प्रश्न" बटन। निदेशक (19 दिसं 2026): विषयों की स्लाइड-पट्टी की जगह ड्रॉप-डाउन —
/// तिरछा बटन अभी वाला विषय और उसकी गिनती दिखाता है ("इतिहास 1/13 ▾"); छूने पर नीचे से विषय-सूची।
class ExamSectionBar extends StatelessWidget {
  const ExamSectionBar({super.key, required this.state});
  final TestScreenState state;

  void _pick(BuildContext context) {
    final st = AppScope.read(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: G.s1,
      builder: (c) {
      final s = AppScope.of(c).s;
        final secs = state.sections;
        final cur = secs.indexWhere((x) => x.$2.contains(state.index));
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * .75),
            child: SingleChildScrollView(
              key: const ValueKey('sec_sheet'),
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Text(s.t('aaj_pick_section'), style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 17, color: Plain.title(G.gold1), height: 1.2)),
                const SizedBox(height: 8),
                for (var i = 0; i < secs.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: SectionRow(
                      key: ValueKey('sec_$i'),
                      name: sectionName(st, secs[i].$1),
                      done: secs[i].$2.where(state.answers.containsKey).length,
                      total: secs[i].$2.length,
                      selected: i == cur,
                      onTap: () {
                        Navigator.pop(c);
                        state.goSection(i);
                      },
                    ),
                  ),
              ]),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final secs = state.sections;
    final cur = secs.indexWhere((x) => x.$2.contains(state.index)).clamp(0, secs.length - 1);
    final sec = secs[cur];
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
      child: Row(children: [
        Expanded(
          child: SectionDropBtn(
            key: const ValueKey('sec_dd'),
            name: sectionName(st, sec.$1),
            count: '${sec.$2.where(state.answers.containsKey).length}/${sec.$2.length}',
            onTap: () => _pick(context),
          ),
        ),
        const SizedBox(width: 4),
        // आवाज़ से मार्गदर्शन — घड़ी वाले परीक्षा-टेस्ट पर पहली बार एक बार; 🔊 फिर सुनें (app bar में घड़ी + "जमा करें" की जगह रहे)
        if (state.spec.durationSec != null) const VoiceReplayButton('mock', intro: true, size: 30, minWidth: 40, minHeight: 40),
        Semantics(
          button: true,
          label: s.t('palette'),
          excludeSemantics: true,
          child: OpGesture(
            key: const ValueKey('palette_btn'),
            behavior: HitTestBehavior.opaque,
            onTap: state._palette,
            child: SizedBox(
              height: Plain.h(44),
              child: Center(
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: const ShapeDecoration(shape: SlantBorder(slant: 6, side: BorderSide(color: G.gold2, width: 1.2)), color: Duo(0x22FFB300, 0x227C5803, 0x221457B8)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.grid_view_rounded, size: 16, color: G.gold1.pg),
                    const SizedBox(width: 4),
                    Text(s.t('palette'), maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: G.gold1.pg, height: 1.1)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// तिरछा ड्रॉप-डाउन बटन: 📖 विषय-नाम · गिनती · ▾ — 40dp, छूने का क्षेत्र 44dp
class SectionDropBtn extends StatelessWidget {
  const SectionDropBtn({super.key, required this.name, required this.count, required this.onTap});
  final String name, count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$name $count',
      excludeSemantics: true,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: Plain.h(44),
          child: Center(
            child: Container(
              height: Plain.h(38),
              padding: const EdgeInsets.fromLTRB(10, 0, 6, 0),
              decoration: ShapeDecoration(
                shape: const SlantBorder(slant: 8, side: BorderSide(color: G.gold2, width: 1.3)),
                gradient: OpLinear(colors: [G.deep(G.gold2, .32), G.s1]),
              ),
              child: Row(children: [
                const Icon(Icons.menu_book_rounded, size: 17, color: G.gold1),
                const SizedBox(width: 6),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(name, maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: C.hi, height: 1.1)),
                      const SizedBox(width: 6),
                      Text(count, maxLines: 1, style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 13.5, color: G.gold1, height: 1.1)),
                    ]),
                  ),
                ),
                DropArrow(icon: Icons.arrow_drop_down_rounded, size: 24, color: G.gold1),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// विषय-सूची की एक पंक्ति (44dp): नाम · "3/13" · पतली प्रगति-रेखा; अभी वाला = सुनहरी किनार + ✓
class SectionRow extends StatelessWidget {
  const SectionRow({super.key, required this.name, required this.done, required this.total, required this.selected, required this.onTap});
  final String name;
  final int done, total;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final v = total == 0 ? 0.0 : done / total;
    return Semantics(
      button: true,
      selected: selected,
      label: '$name $done/$total',
      excludeSemantics: true,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: Plain.h(44),
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
          decoration: ShapeDecoration(
            shape: SlantBorder(slant: 8, side: BorderSide(color: selected ? G.gold2 : G.line, width: selected ? 1.6 : 1)),
            gradient: OpLinear(colors: [selected ? G.deep(G.gold2, .35) : G.s2, G.s1]),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Row(children: [
              if (selected) ...[const Icon(Icons.check_rounded, size: 16, color: G.gold1), const SizedBox(width: 4)],
              Expanded(
                child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: C.hi, height: 1.1)),
              ),
              Text('$done/$total', style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 13, color: done == total && total > 0 ? G.green : G.gold1, height: 1.1)),
            ]),
            const SizedBox(height: 4),
            ClipRect(
              child: Container(
                height: 3,
                color: C.hi.withValues(alpha: .10),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(widthFactor: v.clamp(0.0, 1.0), child: const ColoredBox(color: G.gold2, child: SizedBox.expand())),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// प्रश्न के ऊपर: "बाद में देखें" + भाषा
class ExamQuestionTop extends StatelessWidget {
  const ExamQuestionTop({super.key, required this.state});
  final TestScreenState state;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final on = state.review.contains(state.index);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            // गेम-रूप: तिरछा chip (बैंगनी = "बाद में देखें" का अर्थ-रंग)
            child: Semantics(
              button: true,
              selected: on,
              label: s.t(on ? 'mark_review_on' : 'mark_review'),
              excludeSemantics: true,
              child: OpGesture(
                key: const ValueKey('mark_review'),
                behavior: HitTestBehavior.opaque,
                onTap: state.toggleReview,
                child: SizedBox(
                  height: Plain.h(44),
                  child: Center(
                    widthFactor: 1,
                    child: Container(
                      height: 34,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: ShapeDecoration(
                        shape: SlantBorder(slant: 7, side: BorderSide(color: C.mcq.withValues(alpha: .8), width: 1.2)),
                        color: on ? C.mcq : C.tint(C.mcq, .12),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(on ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, size: 17, color: on ? Colors.white : C.mcq),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(s.t(on ? 'mark_review_on' : 'mark_review'), maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13.5, color: on ? Colors.white : C.mcq, height: 1.1)),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        McqLangToggle(value: st.mcqLangFor(state.spec.exam), onChanged: (l) => st.setMcqLang(state.spec.exam, l)),
      ]),
    );
  }
}

/// नीचे: [पिछला प्रश्न] [अगला प्रश्न (बिना उत्तर दिए) / उत्तर सेव करें और अगला प्रश्न] + हमेशा दिखती प्रश्न-पट्टी
class ExamBottom extends StatefulWidget {
  const ExamBottom({super.key, required this.state});
  final TestScreenState state;
  @override
  State<ExamBottom> createState() => _ExamBottomState();
}

class _ExamBottomState extends State<ExamBottom> {
  final _strip = ScrollController();
  static const dot = 34.0, gap = 6.0;

  @override
  void dispose() {
    _strip.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ExamBottom old) {
    super.didUpdateWidget(old);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_strip.hasClients) return;
      final x = (widget.state.index * (dot + gap) - _strip.position.viewportDimension / 2 + dot / 2).clamp(0.0, _strip.position.maxScrollExtent);
      _strip.jumpTo(x);
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final ts0 = widget.state;
    final i = ts0.index;
    final last = i == ts0.qs.length - 1;
    final answered = ts0.answers.containsKey(i);
    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // हमेशा दिखती प्रश्न-पट्टी (क्रमांक-गोले, अभी वाला उभरा)
        SizedBox(
          height: dot + 8,
          child: ListView.separated(
            key: const ValueKey('palette_strip'),
            controller: _strip,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            itemCount: ts0.qs.length,
            separatorBuilder: (_, _) => const SizedBox(width: gap),
            itemBuilder: (_, k) => PaletteDot(n: k + 1, state: ts0.stateOf(k), current: k == i, size: dot, onTap: () => ts0.goTo(k)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: Row(children: [
            Expanded(
              flex: 4,
              child: _ExamBtn(
                key: const ValueKey('q_prev'),
                label: s.t('aaj_prev_q'),
                icon: Icons.chevron_left_rounded,
                filled: false,
                onTap: i == 0 ? null : () => ts0.goTo(i - 1),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 7,
              child: _ExamBtn(
                key: const ValueKey('q_next'),
                label: last ? s.t('submit') : s.t(answered ? 'save_next' : 'next_unanswered'),
                icon: last ? Icons.flag_rounded : Icons.chevron_right_rounded,
                filled: answered || last,
                iconAfter: !last,
                onTap: last ? ts0.confirmSubmit : () => ts0.goTo(i + 1),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// नीचे के "पिछला / अगला प्रश्न" बटन (निदेशक 19 दिसं 2026: "अच्छी क्वालिटी के नहीं"): 44dp, तिरछे, नीचे 3D होंठ।
/// [filled] = सुनहरा भराव (उत्तर देकर अगला / जमा); बाकी चालू = पक्का भरा नीला + सफ़ेद अक्षर; बंद = फीका।
class _ExamBtn extends StatefulWidget {
  const _ExamBtn({super.key, required this.label, required this.icon, required this.filled, this.onTap, this.iconAfter = false});
  final String label;
  final IconData icon;
  final bool filled, iconAfter;
  final VoidCallback? onTap;
  @override
  State<_ExamBtn> createState() => _ExamBtnState();
}

class _ExamBtnState extends State<_ExamBtn> {
  bool _down = false;
  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final on = w.onTap != null;
    // समीक्षा 12 🟠10: चालू "पिछला प्रश्न" फीका गहरा-नीला नहीं — पक्का भरा नीला + सफ़ेद अक्षर (केवल पहले प्रश्न पर बंद/धुँधला)
    final fg = w.filled ? G.onGold : (on ? Colors.white : G.faint);
    final lip = w.filled ? G.goldLip : (on ? const Duo(0xFF14205C, 0xFFF4EBD3, 0xFFF3F6FA) : Colors.transparent);
    final shape = SlantBorder(slant: 9, side: w.filled || on ? BorderSide.none : const BorderSide(color: G.line, width: 1.3));
    final icon = Icon(w.icon, size: 19, color: fg);
    return Semantics(
      button: true,
      enabled: on,
      label: w.label,
      excludeSemantics: true,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTapDown: on ? (_) => _set(true) : null,
        onTapUp: on ? (_) => _set(false) : null,
        onTapCancel: () => _set(false),
        onTap: w.onTap,
        child: SizedBox(
          height: Plain.h(48),
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              height: Plain.h(44),
              transform: Matrix4.translationValues(0, _down ? 2 : 0, 0),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: ShapeDecoration(
                shape: shape,
                gradient: w.filled
                    ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad)
                    : OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: on ? const [Duo(0xFF5B7CF0, 0xFF5B7CF0, 0xFF1457B8), Duo(0xFF2F4BC4, 0xFF2F4BC4, 0xFF1457B8)] : const [G.s1, G.s1]),
                shadows: [OpGlow(color: lip, offset: Offset(0, _down ? 1 : 3.5))],
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (!w.iconAfter) ...[icon, const SizedBox(width: 4)],
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(w.label, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14.5, color: fg, height: 1.1)),
                  ),
                ),
                if (w.iconAfter) ...[const SizedBox(width: 4), icon],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// प्रश्न-गोला: 0 बाकी स्लेटी · 1 उत्तर दिया हरा · 2 बाद में देखें बैंगनी · 3 उत्तर + बाद में बैंगनी + हरा बिंदु
class PaletteDot extends StatelessWidget {
  const PaletteDot({super.key, required this.n, required this.state, required this.current, required this.size, this.onTap});
  final int n, state;
  final bool current;
  final double size;
  final VoidCallback? onTap;
  static Color colorOf(int s) => switch (s) { 1 => C.easy, 2 || 3 => C.mcq, _ => const Duo(0xFF3A4253, 0xFFCDBF95, 0xFFD5DCE6) };
  @override
  Widget build(BuildContext context) {
    final c = colorOf(state);
    return Semantics(
      button: true,
      selected: current,
      label: '$n',
      // गेम-रूप (19 दिसं 2026): गोले की जगह कटे-कोने वाला खाना; अभी वाला = सुनहरी मोटी किनार
      child: InkWell(
        key: ValueKey('pd_$n'),
        customBorder: ChamferShape(cut: size * .22),
        onTap: onTap,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              shape: ChamferShape(cut: size * .22, side: BorderSide(color: current ? G.gold2 : c, width: current ? 2.4 : 1.3)),
              color: state == 0 ? G.s2 : C.tint(c, .85),
              shadows: current ? [OpGlow(color: G.gold2.withValues(alpha: .45), blurRadius: 8)] : null,
            ),
            child: Text('$n', style: numStyle(size < 40 ? 13 : 15, color: state == 0 ? C.text : Plain.on ? (state == 4 ? Plain.ink : Plain.white) : G.onFill(C.tint(c, .85), C.hi))),
          ),
          if (state == 3)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(width: 10, height: 10, decoration: ShapeDecoration(color: C.easy, shape: ChamferShape(cut: 3, side: const BorderSide(color: C.bg, width: 1.5)))),
            ),
        ]),
      ),
    );
  }
}

class PaletteLegend extends StatelessWidget {
  const PaletteLegend({super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    Widget item(int st, String key) => Row(mainAxisSize: MainAxisSize.min, children: [
          PaletteDot(n: 0, state: st, current: false, size: 16),
          const SizedBox(width: 5),
          Text(s.t(key), style: small),
        ]);
    return Wrap(key: const ValueKey('palette_legend'), spacing: 12, runSpacing: 6, children: [
      item(1, 'pl_answered'),
      item(0, 'pl_not_answered'),
      item(2, 'pl_review'),
      item(3, 'pl_answered_review'),
    ]);
  }
}

/// v0.4 (निदेशक): "प्रश्न 2 / 12" — सुनहरी तिरछी पट्टी, गहरे अक्षर। [live] हो तो सिर्फ़ इसी पर लगातार चमक
/// (GfxScope.still में बंद) और हर नए प्रश्न पर एक बार ~300 ms प्रवेश (slide + scale)।
class QuestionBand extends StatelessWidget {
  const QuestionBand(this.text, {super.key, this.live = true, this.size = 18});
  final String text;
  final bool live;
  final double size;

  @override
  Widget build(BuildContext context) {
    const shape = SlantBorder(slant: 12, both: false);
    Widget band = Container(
      constraints: BoxConstraints(minHeight: Plain.h(36)),
      padding: const EdgeInsets.fromLTRB(10, 4, 24, 4),
      decoration: const ShapeDecoration(
        shape: shape,
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.headGrad, stops: [0, .6, 1]),
        shadows: [OpGlow(color: Duo(0x55FFB300, 0x55FFB300, 0x551457B8), blurRadius: 10, spreadRadius: -4, offset: Offset(0, 2))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.help_center_rounded, size: size + 1, color: G.onGold),
        const SizedBox(width: 6),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(text, maxLines: 1, style: TextStyle(fontWeight: FontWeight.w900, fontSize: size, color: G.onGold, height: 1.15)),
          ),
        ),
      ]),
    );
    final still = GfxScope.still(context);
    if (!live || still) return Semantics(header: true, child: band);
    band = ShimmerSweep(period: const Duration(milliseconds: 2800), strength: .55, shape: shape, child: band);
    return Semantics(
      header: true,
      child: TweenAnimationBuilder<double>(
        key: ValueKey(text),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutBack,
        child: band,
        builder: (_, t, child) => Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(-18 * (1 - t), 0),
            child: Transform.scale(scale: .82 + .18 * t, alignment: Alignment.centerLeft, child: child),
          ),
        ),
      ),
    );
  }
}

/// साप्ताहिक टेस्ट का नतीजा टॉपिक-वार: कौन-सा पक्का, कौन-सा दोबारा पढ़ना है (सीधे नोट का बटन), और पिछले हफ़्ते से तुलना।
/// हर छात्र के प्रश्न अलग होते हैं, इसलिए यहाँ रैंक नहीं।
class WeekTopicsBox extends StatelessWidget {
  const WeekTopicsBox({super.key, required this.spec, required this.answers, required this.record});
  final TestSpec spec;
  final Map<int, int> answers;
  final TestRecord record;

  /// इतने % या ज़्यादा = पक्का
  static const strong = .7;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final man = st.repo.manifestIfLoaded(spec.exam);
    final by = <String, List<int>>{};
    for (var i = 0; i < spec.questions.length; i++) {
      final q = spec.questions[i];
      final v = by.putIfAbsent(q.topic ?? '', () => [0, 0]);
      v[0]++;
      if (answers[i] == q.answer) v[1]++;
    }
    final rows = [for (final e in by.entries) if (man?.topicById[e.key] case final t?) (t, e.value[1], e.value[0])]..sort((a, b) => (a.$2 / a.$3).compareTo(b.$2 / b.$3));
    int pct(TestRecord r) => r.n == 0 ? 0 : (r.correct * 100 / r.n).round();
    final last = st.progress.tests.where((r) => r.kind == 'week_test' && r.exam == spec.exam && (r.weekKey ?? '').compareTo(spec.weekKey ?? '') < 0).firstOrNull;
    final d = last == null ? 0 : pct(record) - pct(last);
    return Glass(
      key: const ValueKey('week_topics'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          last == null ? s.t('wk_first') : (d > 0 ? s.f('wk_up', {'n': d}) : (d < 0 ? s.f('wk_down', {'n': -d}) : s.t('wk_same'))),
          key: const ValueKey('week_vs_last'),
          style: ts(14, w: FontWeight.w800, c: last == null || d == 0 ? C.gold : (d > 0 ? C.greenText : C.red), h: 1.3),
        ),
        for (final (t, c, n) in rows)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              Icon(c / n >= strong ? Icons.check_circle_rounded : Icons.replay_circle_filled_rounded, size: 18, color: c / n >= strong ? C.easy : C.medium),
              const SizedBox(width: 6),
              Expanded(child: Text(t.name(st.lang), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(13.5, w: FontWeight.w600, h: 1.25))),
              const SizedBox(width: 6),
              Text('$c/$n', style: numStyle(13.5, color: C.muted)),
              const SizedBox(width: 6),
              if (c / n < strong && t.hasNotes)
                SizedBox(
                  width: 92,
                  child: SlimBtn(s.t('wk_reread'), key: ValueKey('wk_note_${t.id}'), icon: Icons.menu_book_rounded, gold: true, tone: C.notes,
                      onTap: () => Navigator.push(context, page(NotesScreen(exam: spec.exam, topic: t)))),
                )
              else
                SizedBox(width: 92, child: Text(s.t(c / n >= strong ? 'wk_strong' : 'wk_weak'), textAlign: TextAlign.center, style: ts(12.5, w: FontWeight.w700, c: c / n >= strong ? C.greenText : C.muted))),
            ]),
          ),
      ]),
    );
  }
}
