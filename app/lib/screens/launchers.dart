import '../content/models.dart';
import '../core/app_state.dart';
import '../core/mcq_resume.dart';
import '../core/topic_trend.dart';
import '../engine/papergen/practice_mocks.dart' show PracticeMocks, mockRuleNote;
import '../engine/qfilter.dart';
import '../engine/schedule.dart';
import 'game_practice.dart' show kUnsureMarking;
import 'test_runner.dart';

/// टेस्ट बनाने वाले छोटे कारख़ाने — Home, पढ़ाई टैब, स्टडी रूम सब यहीं से।
class Launch {
  /// "आज का मिशन" की क्विज़ (मिशन 4, "MCQ गेम") — मिशन पूरा होने के लिए कम-से-कम इतने प्रश्न। निदेशक 19 दिसं 2026:
  /// 20 सवाल (पहले 45)। प्रश्नों का पूल StudyBuilder.dailyQuizSize (45) ही रहता है — छात्र चाहे तो ज़्यादा कर सकता है।
  static const missionQuizTarget = 20;

  /// v0.3.7: गिनती पहले से मिशन-लक्ष्य पर (बदल सकते हैं); कम प्रश्न = सिक्के/पढ़ाई-समय हाँ, मिशन का ✓ नहीं
  static Future<TestSpec?> dailyQuiz(AppState st, String exam) async {
    final qs = await st.builder.dailyQuiz(exam, st.now, st.lang, level: st.level);
    final target = qs.length < missionQuizTarget ? qs.length : missionQuizTarget;
    return TestSpec(kind: 'daily_quiz', exam: exam, title: st.s.t('daily_quiz'), questions: qs, count: target, minCount: target);
  }

  /// परीक्षा का नियम: प्रश्न, मिनट, अंक, कटौती। info.json में लिखित पैटर्न न हो (अग्निवीर) तो अभ्यास मॉक वाला ही (practice.json)
  static Future<({int n, int min, double mark, double neg, String? note})?> _rule(AppState st, String exam) async {
    final w = (await st.repo.info(exam)).written;
    if (w != null) {
      return (
        n: (w['questions'] as num).toInt(),
        min: (w['duration_min'] as num).toInt(),
        mark: (w['marks_per_q'] as num).toDouble(),
        neg: (w['negative'] as num).toDouble(),
        note: (st.lang == 'en' ? w['negative_note_en'] : w['negative_note_hi']) as String?,
      );
    }
    final p = await PracticeMocks.of(st).shape(exam);
    return p == null ? null : (n: p.n, min: p.min, mark: p.mark, neg: p.neg, note: mockRuleNote(exam, st.s));
  }

  /// रोज़ का पूरा पेपर: blueprint अनुपात + परीक्षा की असली अवधि और negative marking (info.json)
  static Future<TestSpec?> dailyPaper(AppState st, String exam) async {
    final r = await _rule(st, exam);
    if (r == null) return null;
    final qs = await st.builder.dailyPaper(exam, st.now, st.lang);
    if (qs.isEmpty) return null;
    return TestSpec(
      kind: 'daily_paper',
      exam: exam,
      title: st.s.t('daily_paper'),
      questions: qs,
      examMode: true,
      durationSec: (r.min * 60 * qs.length / r.n).round(),
      perCorrect: r.mark,
      perWrong: r.neg,
      markingNote: r.note,
    );
  }

  /// इस हफ़्ते का अपना टेस्ट। अधूरा हो (पिछले हफ़्ते का भी) तो वही प्रश्न लौटते हैं; startTest "आगे से करें" पूछता है।
  static Future<TestSpec?> weekTest(AppState st, String exam, {bool resumeLast = false}) async {
    final p = st.progress;
    final week = resumeLast ? (weekUnfinished(st, exam) ?? p.week) : p.week;
    var qs = <Question>[];
    final saved = p.weekTests['$exam|$week'];
    if (saved != null) qs = await st.builder.weekTestSaved(exam, saved);
    if (qs.isEmpty && !resumeLast) {
      final trend = await TopicTrends.load(exam);
      qs = await st.builder.weekTest(exam, p.studiedTopics(exam, week), st.weekMistakes(exam), (t) {
        final w = trend?.topics[t.id];
        return w == null ? t.pyq5 : w.now;
      });
      if (qs.isEmpty) return null;
      p.keepWeekTest(exam, week, [for (final q in qs) '${q.id}|${q.topic}']);
    }
    if (qs.isEmpty) return null;
    final r = await _rule(st, exam) ?? (n: 100, min: 90, mark: 1.0, neg: 0.0, note: null);
    return TestSpec(
      kind: 'week_test',
      exam: exam,
      title: st.s.t('wk_test_t'),
      questions: qs,
      examMode: true,
      durationSec: (r.min * 60 * qs.length / r.n).round(),
      perCorrect: r.mark,
      perWrong: r.neg,
      weekKey: week,
    );
  }

  /// पिछले हफ़्ते का अधूरा साप्ताहिक टेस्ट (हफ़्ते की पहचान) — null = कोई नहीं
  static String? weekUnfinished(AppState st, String exam) {
    final bank = McqResumeBank.of(st);
    for (final k in st.progress.weekTests.keys) {
      final i = k.indexOf('|');
      final week = k.substring(i + 1);
      if (k.substring(0, i) != exam || week == st.progress.week) continue;
      if (bank.read(mcqResumeKey(exam, 'week_test', week, ''))?.resumable ?? false) return week;
    }
    return null;
  }

  /// इस हफ़्ते की ग़लतियाँ (हफ़्ते का काम)
  static Future<TestSpec?> weekMistakes(AppState st, String exam) async {
    final qs = await st.builder.resolveMistakes(st.weekMistakes(exam).take(30).toList());
    final n = qs.length < 10 ? qs.length : 10;
    return TestSpec(kind: 'week_fix', exam: exam, title: st.s.t('wk_fix_t'), questions: qs, count: n, minCount: n);
  }

  /// इस बार खुले असली पुराने पेपर (हफ़्ते के काम में "पुराना पेपर" और "मॉक" अलग गिनने को)
  static final Set<String> pyqRefs = {};

  /// पूरा पेपर (PYQ/PRAHAR मॉक) — परीक्षा-मोड, उलटी गिनती, अपने-आप जमा
  static Future<TestSpec?> mock(AppState st, String exam, MockMeta m, {String? weekKey, bool late = false}) async {
    final mk = await st.repo.mock(exam, m.id);
    if (mk == null) return null;
    if (m.isPyq || m.isSample) pyqRefs.add('$exam|${m.id}');
    final note = m.marking.basis == 'mock_file'
        ? st.s.f('marking_mock', {'c': _n(m.marking.correct), 'w': _n(m.marking.wrong)})
        : kUnsureMarking.contains(exam)
        ? st.s.f('mt_marking_p', {'c': _n(m.marking.correct), 'w': _n(m.marking.wrong)})
        : st.s.f('marking_info', {'c': _n(m.marking.correct), 'w': _n(m.marking.wrong)});
    return TestSpec(
      kind: weekKey != null ? 'weekly_mock' : 'full_paper',
      exam: exam,
      title: m.title(st.lang),
      questions: mk.questions,
      examMode: true,
      durationSec: m.durationMin * 60,
      perCorrect: m.marking.correct,
      perWrong: m.marking.wrong,
      ref: m.id,
      weekKey: weekKey,
      late: late,
      markingNote: m.note(st.lang) == null ? note : '$note\n${m.note(st.lang)}',
    );
  }

  static Future<TestSpec?> weeklyMock(AppState st, String exam, DateTime sunday, {bool late = false}) async {
    // एक ही मॉक के दो रूप (SSC GD का भाग-D: हिंदी या अंग्रेज़ी): छात्र की भाषा वाला ही
    final other = st.lang == 'en' ? '-hi' : '-en';
    final m = Schedule.weeklyMock([for (final x in await st.repo.mocks(exam)) if (!x.id.endsWith(other)) x], sunday);
    if (m == null) return null;
    return mock(st, exam, m, weekKey: Schedule.weekKey(sunday), late: late);
  }

  static Future<TestSpec?> topicQuiz(AppState st, String exam, Topic t) async =>
      TestSpec(kind: 'topic', exam: exam, title: t.name(st.lang), questions: await st.builder.topicQuiz(exam, t), ref: t.id);

  static Future<TestSpec?> boss(AppState st, String exam, Chapter c) async => TestSpec(
      kind: 'boss', exam: exam, title: st.s.f('boss_title', {'c': c.name(st.lang)}), questions: await st.builder.bossChallenge(exam, c), ref: c.id);

  static Future<TestSpec?> weak(AppState st, String exam, String topic) async {
    final t = (await st.repo.manifest(exam)).topicById[topic];
    return TestSpec(kind: 'weak', exam: exam, title: t?.name(st.lang) ?? st.s.t('weak_practice'), questions: await st.builder.weakPractice(exam, topic), ref: topic);
  }

  static Future<TestSpec?> mistakes(AppState st, String exam) async =>
      TestSpec(kind: 'mistakes', exam: exam, title: st.s.t('mistake_review'), questions: await st.builder.mistakesReview(exam));

  static Future<TestSpec?> pyqPractice(AppState st, String exam, {String? subject, String? topic, String? title}) async => TestSpec(
      kind: 'pyq_practice',
      exam: exam,
      title: title ?? st.s.t('pyq_mix'),
      questions: await st.builder.pyqPractice(exam, subject: subject, topic: topic));

  /// "प्रश्न कैसे चाहिए?" के चुनाव से अभ्यास (टॉपिक/विषय/PYQ/ग़लती-डायरी)
  static Future<TestSpec?> filtered(AppState st, String exam,
      {required String kind, required String title, required QFilter filter, String? subject, List<String>? topics, String? chapter,
      String? ref, bool pyqOnly = false, bool mistakes = false, int n = 25}) async {
    final p = await st.builder.filteredPractice(exam,
        subject: subject, topics: topics, chapter: chapter, pyqOnly: pyqOnly, mistakes: mistakes, filter: filter, level: st.level, n: n);
    return TestSpec(kind: kind, exam: exam, title: title, questions: p.qs, ref: ref, notice: fallbackNotice(st, filter, p));
  }

  /// v0.3.7: टॉपिक-अभ्यास (खेल) — उपलब्ध सारे प्रश्न (अधिकतम 100) लाएँ; कितने करने हैं, यह छात्र खेल के शुरू-पन्ने पर
  /// चुनता है (पहले से 10)। स्तर-फ़िल्टर हो तो उसी स्तर की गिनती — दूसरे स्तर नहीं मिलते।
  static Future<TestSpec?> topicPractice(AppState st, String exam, Topic t) {
    final f = st.qFilterFor(exam);
    final n = countFor(t.qtc, level: f.level).clamp(1, practicePool);
    return filtered(st, exam, kind: 'topic', title: t.name(st.lang), filter: f, topics: [t.id], ref: t.id, n: n);
  }

  /// खेल-अभ्यास में एक बार में अधिकतम कितने प्रश्न लाएँ (गिनती-चुनाव की ऊपरी सीमा)
  static const practicePool = 100;

  /// स्तर × प्रकार कम पड़े तो: "कठिन कथन-आधारित कम हैं — मध्यम भी जोड़े"
  static String? fallbackNotice(AppState st, QFilter f, Picked p) {
    if (p.addedLevels.isEmpty || p.wantedLevel == null) return null;
    final s = st.s;
    final what = f.types.length == 1 ? '${s.t('df_${p.wantedLevel}')} ${s.t('qt_${f.types.first}')}' : s.t('df_${p.wantedLevel}');
    return s.f('qf_fallback', {'w': what, 'a': p.addedLevels.map((l) => s.t('df_$l')).join(s.t('and_sep'))});
  }

  static String _n(double v) => v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(2);
}
