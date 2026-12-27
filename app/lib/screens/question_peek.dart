import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../content/repo.dart';
import '../widgets/common.dart';
import '../widgets/diary_edge.dart';
import '../widgets/page_kit.dart';
import '../widgets/q_tools.dart';
import '../core/pro_access.dart';
import '../widgets/premium_gate.dart' show ensurePremium;
import 'test_runner.dart' show QuestionView;

/// पैक में से एक प्रश्न (डायरी के नोट और ⭐ सूची से): टॉपिक पता हो तो उसी टॉपिक में, वरना पूरे विषय में
Future<Question?> findQuestion(ContentRepo repo, {required String exam, required String subject, String? topic, required String id}) async {
  final m = await repo.manifest(exam);
  final t = topic == null ? null : m.topicById[topic];
  Question? pick(List<Question> l) => l.where((q) => q.id == id).firstOrNull;
  if (t != null) {
    final q = pick(await repo.topicQuestions(exam, t));
    if (q != null) return q;
  }
  final s = m.subject(subject);
  return s == null ? null : pick(await repo.subjectQuestions(exam, s));
}

/// एक प्रश्न, सही उत्तर, व्याख्या, जुड़े तथ्य; ⭐, अपना नोट और AI टीचर यहीं
class QuestionPeek extends StatelessWidget {
  const QuestionPeek({super.key, required this.exam, required this.subject, this.topic, required this.id, this.body});
  final String exam, subject, id;
  final String? topic;
  final Map<String, dynamic>? body;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final m = st.repo.manifestIfLoaded(exam);
    final t = topic == null ? null : m?.topicById[topic];
    final lang = st.mcqLangFor(exam);
    return DiaryEdge(
      target: DiaryTarget(id, {
        'kind': 'q', 'exam': exam, 'subject': subject, 'qid': id, 'topic': ?topic, //
        'subjectName': ?m?.subject(subject)?.name(st.lang), 'topicName': ?t?.name(st.lang),
      }),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        appBar: GoldTitleBar(title: s.t('qp_t')),
        body: SafeArea(
          top: false,
          child: AsyncBody<Question?>(
            id: 'qp',
            load: () async => body != null ? Question.fromJson(body!) : await findQuestion(st.repo, exam: exam, subject: subject, topic: topic, id: id),
            isEmpty: (q) => q == null,
            emptyText: s.t('fv_gone'),
            builder: (context, q) => ListView(padding: const EdgeInsets.fromLTRB(16, 10, 22, 28), children: [
              if (t != null)
                Row(children: [
                  Expanded(child: Text('${t.chapter.subject.name(st.lang)} · ${t.name(st.lang)}', style: small)),
                  FavStar(favOfQuestion(q!, exam: exam, lang: st.lang)),
                ]),
              QuestionView(q: q!, lang: lang, reveal: true, showTags: true),
              QExtras(q: q, exam: exam, lang: lang, facts: false),
            ]),
          ),
        ),
      ),
    );
  }
}

/// ताला वही: टॉपिक बंद हो तो प्रीमियम पन्ना, खुलते ही प्रश्न
Future<void> openQuestionPeek(BuildContext context, {required String exam, required String subject, String? topic, required String id, Map<String, dynamic>? body}) async {
  final st = AppScope.read(context);
  if (body == null) {
    try {
      final t = topic == null ? null : (await st.repo.manifest(exam)).topicById[topic];
      if (!context.mounted) return;
      if (t != null && !ProAccess.topicOpen(t) && !await ensurePremium(context, what: t.name)) return;
    } catch (_) {}
  }
  if (!context.mounted) return;
  await Navigator.push<void>(context, page(QuestionPeek(exam: exam, subject: subject, topic: topic, id: id, body: body)));
}
