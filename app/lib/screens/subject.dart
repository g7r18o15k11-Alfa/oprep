
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import 'qfilter_sheet.dart';
import '../widgets/common.dart';
import 'launchers.dart';
import 'oneliners.dart';
import 'test_runner.dart';
import 'topic.dart';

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
      appBar: AppBar(title: Text(subject.name(st.lang))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
        InfoBox(child: Text(s.t('stars_rule'), style: small)), // v0.3.6: अपने डिब्बे में
        const SizedBox(height: 10),
        Row(children: [
          if (subject.q > 0)
            Expanded(
              child: PrimaryButton(
                compact: true,
                icon: Icons.quiz_rounded,
                label: s.t('subject_quiz'),
                onPressed: () => startFiltered(context,
                    exam: exam, counts: Future.value(subject.qtc), kind: 'subject', title: subject.name(st.lang), subject: subject.id),
              ),
            ),
          if (subject.q > 0 && subject.ol > 0) const SizedBox(width: 10),
          if (subject.ol > 0)
            Expanded(
              child: PrimaryButton(
                compact: true,
                outline: true,
                icon: Icons.bolt_rounded,
                label: s.t('oneliners'),
                onPressed: () => Navigator.push(context, page(OneLinersScreen(exam: exam, subject: subject))),
              ),
            ),
        ]),
        if (subject.chapters.isEmpty) ...[
          const SizedBox(height: 16),
          EmptyNote(s.t('no_chapters_yet'), icon: Icons.info_outline_rounded),
        ],
        for (final c in subject.chapters) _ChapterMap(exam: exam, chapter: c),
      ]),
    );
  }
}

class _ChapterMap extends StatelessWidget {
  const _ChapterMap({required this.exam, required this.chapter});
  final String exam;
  final Chapter chapter;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final m = st.progress.chapterMastery(exam, chapter.id);
    final boss = st.progress.bossBest['$exam|${chapter.id}'];
    final topics = chapter.topics;
    final allStars = topics.isNotEmpty && topics.every((t) => st.progress.stars(exam, t) >= t.maxStars);
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(chapter.name(st.lang), style: h2),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (chapter.pro) const ProTag() else Tag(s.t('free'), color: C.greenText, bg: C.greenBg),
                if (m != null) Text(s.f('mastery_p', {'p': (m * 100).round()}), style: small),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        for (var i = 0; i < topics.length; i++) _TopicNode(exam: exam, topic: topics[i], index: i, last: i == topics.length - 1),
        if (chapter.q >= 5)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Box(
              color: allStars ? const Color(0xFF2A1420) : C.card,
              border: allStars ? const Color(0xFFFF7A9A) : C.line,
              onTap: () => startTest(context, () => Launch.boss(st, exam, chapter)),
              child: Row(children: [
                Icon(Icons.local_fire_department_rounded, color: allStars ? const Color(0xFFFF7A9A) : C.muted, size: 30),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.t('boss'), style: h3),
                    Text(boss == null ? s.t('boss_s') : s.f('boss_best', {'p': boss}), style: small),
                  ]),
                ),
                if (boss != null && boss >= 80) const Icon(Icons.emoji_events_rounded, color: C.gold),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// level-map का एक पड़ाव (टेढ़ा-मेढ़ा रास्ता)
class _TopicNode extends StatelessWidget {
  const _TopicNode({required this.exam, required this.topic, required this.index, required this.last});
  final String exam;
  final Topic topic;
  final int index;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final got = st.progress.stars(exam, topic);
    final weak = st.progress.isWeak(exam, topic.id);
    final done = got >= topic.maxStars && topic.maxStars > 0;
    final shift = [0.0, 28.0, 56.0, 28.0][index % 4];
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(width: shift),
        SizedBox(
          width: 40,
          child: Column(children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? C.lime : (got > 0 ? C.limeDark : C.card),
                border: Border.all(color: weak ? C.yellow : (got > 0 ? C.lime : C.line), width: 2),
              ),
              child: done
                  ? const Icon(Icons.check_rounded, color: C.bg)
                  : Text('${index + 1}', style: numStyle(15, color: got > 0 ? C.lime : C.muted)),
            ),
            if (!last) Expanded(child: Container(width: 2, color: C.line)),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.push(context, page(TopicScreen(exam: exam, topic: topic))),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(topic.name(st.lang), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.3)),
                  const SizedBox(height: 3),
                  Row(children: [
                    Stars(got: got, max: topic.maxStars, size: 15),
                    if (weak) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.warning_amber_rounded, size: 15, color: C.yellow),
                    ],
                  ]),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
