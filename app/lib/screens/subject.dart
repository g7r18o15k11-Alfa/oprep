
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import 'qfilter_sheet.dart';
import '../widgets/common.dart';
import 'launchers.dart';
import 'oneliners.dart';
import 'test_runner.dart';
import 'topic.dart';
import '../master/master_ui.dart';
import '../widgets/gfx/game.dart';
import '../widgets/premium_gate.dart' show ProLockTag, topicShowsLock;

/// विषय का level-map: अध्याय → टॉपिक-पड़ाव (⭐ 1/2/3), सारे टॉपिक खुले; अध्याय के अंत में बॉस चैलेंज
class SubjectScreen extends StatelessWidget {
  const SubjectScreen({super.key, required this.exam, required this.subject});
  final String exam;
  final Subject subject;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return Scaffold(
      appBar: AppBar(title: BarTitle(subject.name(st.lang))),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 28), children: [
        // निदेशक-फ़ीडबैक 19 दिसं (घ): गोल पड़ाव/बड़े डिब्बे → तिरछी गेम-पट्टियाँ, पतले बटन
        OpCard(pad: const EdgeInsets.fromLTRB(11, 7, 11, 7), child: Text(s.t('stars_rule'), style: small)),
        const SizedBox(height: 6),
        Row(children: [
          if (subject.q > 0)
            Expanded(
              child: OpBtn(
                icon: Icons.quiz_rounded,
                label: s.t('subject_quiz'),
                height: Plain.h(40),
                fontSize: 14,
                onTap: () => startFiltered(context,
                    exam: exam, counts: Future.value(subject.qtc), kind: 'subject', title: subject.name(st.lang), subject: subject.id),
              ),
            ),
          if (subject.q > 0 && subject.ol > 0) const SizedBox(width: 8),
          if (subject.ol > 0)
            Expanded(
              child: OpBtn(
                kind: OpBtnKind.dark,
                color: G.orange,
                icon: Icons.bolt_rounded,
                label: s.t('oneliners'),
                height: Plain.h(40),
                fontSize: 14,
                onTap: () => Navigator.push(context, page(OneLinersScreen(exam: exam, subject: subject))),
              ),
            ),
        ]),
        if (subject.chapters.isEmpty) ...[
          const SizedBox(height: 16),
          EmptyNote(s.t('no_chapters_yet'), icon: Icons.info_outline_rounded),
        ],
        for (final (i, c) in subject.chapters.indexed) _ChapterMap(exam: exam, chapter: c, index: i),
      ]),
    );
  }
}

class _ChapterMap extends StatelessWidget {
  const _ChapterMap({required this.exam, required this.chapter, required this.index});
  final String exam;
  final Chapter chapter;
  final int index;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final m = st.progress.chapterMastery(exam, chapter.id);
    final boss = st.progress.bossBest['$exam|${chapter.id}'];
    final topics = chapter.topics;
    final allStars = topics.isNotEmpty && topics.every((t) => st.progress.stars(exam, t) >= t.maxStars);
    final k = G.strip(index);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      MbSecHead(chapter.name(st.lang),
          top: 14,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (m != null) ...[Text(s.f('mastery_p', {'p': (m * 100).round()}), style: small.pg), const SizedBox(width: 6)],
            if (chapter.pro) const ProTag() else mbStat(s.t('free'), fg: const Duo(0xFF6EE7A0, 0xFF126D38, 0xFF0F7036)),
          ])),
      for (var i = 0; i < topics.length; i++) _TopicNode(exam: exam, topic: topics[i], index: i, color: k),
      if (chapter.q >= 5)
        MbStrip(
          color: allStars ? const Duo(0xFFFF4D8D, 0xFFFF4D8D, 0xFF1457B8) : Plain.id(G.red),
          lead: MbIndex('', color: allStars ? const Duo(0xFFE0306F, 0xFFE0306F, 0xFF1457B8) : Plain.id(G.danger2), icon: Icons.local_fire_department_rounded),
          title: s.t('boss'),
          stats: [mbStat(boss == null ? s.t('boss_s') : s.f('boss_best', {'p': boss}), fg: G.text)],
          trailing: boss != null && boss >= 80 ? const Icon(Icons.emoji_events_rounded, color: G.gold1) : null,
          onTap: () => startTest(context, () => Launch.boss(st, exam, chapter)),
        ),
    ]);
  }
}

/// एक टॉपिक-पड़ाव: तिरछा क्रमांक (पूरा = ✓ हरा), सितारे, कमज़ोर = पीला चिह्न
class _TopicNode extends StatelessWidget {
  const _TopicNode({required this.exam, required this.topic, required this.index, required this.color});
  final String exam;
  final Topic topic;
  final int index;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final got = st.progress.stars(exam, topic);
    final weak = st.progress.isWeak(exam, topic.id);
    final done = got >= topic.maxStars && topic.maxStars > 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: MbStrip(
        color: done ? G.green : color,
        lead: MbIndex('${index + 1}', color: done ? G.notes : (got > 0 ? color : const Duo(0xFF2A3360, 0xFFCDBF95, 0xFFD5DCE6)), icon: done ? Icons.check_rounded : null),
        title: topic.name(st.lang),
        titleSize: 14.5,
        stats: [
          Stars(got: got, max: topic.maxStars, size: 14),
          if (weak) const Icon(Icons.warning_amber_rounded, size: 15, color: G.amber),
        ],
        trailing: topicShowsLock(topic) ? const ProLockTag() : null, // खंड H
        onTap: () => Navigator.push(context, page(TopicScreen(exam: exam, topic: topic))),
      ),
    );
  }
}
