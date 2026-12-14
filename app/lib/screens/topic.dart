import 'package:material_ui/material_ui.dart';

import '../media/topic_media.dart';
import '../content/models.dart';
import 'qfilter_sheet.dart';
import '../widgets/common.dart';
import 'launchers.dart';
import 'notes.dart';
import 'oneliners.dart';
import 'test_runner.dart';

/// टॉपिक: ALFA नोट्स · NCERT आधारित नोट्स (जल्द) · वन-लाइनर · क्विज़ · PYQ
class TopicScreen extends StatefulWidget {
  const TopicScreen({super.key, required this.exam, required this.topic});
  final String exam;
  final Topic topic;
  @override
  State<TopicScreen> createState() => _TopicScreenState();
}

class _TopicScreenState extends State<TopicScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.read(context).progress.setLastTopic(widget.exam, widget.topic.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final t = widget.topic;
    final exam = widget.exam;
    final steps = st.progress.starSteps(exam, t);
    final mastery = st.progress.topicMastery(exam, t.id);
    final weak = st.progress.isWeak(exam, t.id);
    final open = st.progress.openMistakes(exam).where((m) => m.topic == t.id).length;
    final best = st.progress.quizBest['$exam|${t.id}'];
    return Scaffold(
      appBar: AppBar(title: Text(t.name(st.lang), maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
        Text('${t.chapter.subject.name(st.lang)} › ${t.chapter.name(st.lang)}', style: small),
        const SizedBox(height: 6),
        Text(t.name(st.lang), style: h1),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Stars(got: steps.where((x) => x).length, max: t.maxStars, size: 20),
          if (t.chapter.pro) const ProTag(),
          if (mastery != null) Tag(s.f('mastery_p', {'p': (mastery * 100).round()}), color: mastery >= .6 ? C.greenText : C.yellowText, bg: mastery >= .6 ? C.greenBg : C.yellowBg),
        ]),
        if (weak || open > 0) ...[
          const SizedBox(height: 14),
          Box(
            color: C.yellowBg,
            border: const Color(0xFF4A3D12),
            onTap: () => startTest(context, () => Launch.weak(st, exam, t.id)),
            child: Row(children: [
              const Icon(Icons.warning_amber_rounded, color: C.yellow),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('not_done_before'), style: const TextStyle(color: C.yellowText, fontWeight: FontWeight.w800)),
                  Text(s.f('topic_weak_s', {'n': open}), style: small),
                ]),
              ),
              const Icon(Icons.play_arrow_rounded, color: C.yellow),
            ]),
          ),
        ],
        const SizedBox(height: 16),
        _Step(
          icon: Icons.chrome_reader_mode_rounded,
          title: s.t('alfa_notes'),
          sub: t.notes ? s.t('alfa_notes_s') : s.t('notes_not_yet'),
          done: steps[0],
          star: 1,
          enabled: t.notes,
          onTap: () => Navigator.push(context, page(NotesScreen(exam: exam, topic: t))),
        ),
        const SizedBox(height: 10),
        _Step(
          icon: Icons.auto_stories_rounded,
          title: s.t('ncert_notes'),
          sub: s.t('ncert_notes_s'),
          enabled: false,
          trailing: const SoonTag(),
        ),
        const SizedBox(height: 10),
        _Step(
          icon: Icons.bolt_rounded,
          title: s.t('oneliners'),
          sub: t.ol > 0 ? s.f('ol_progress', {'n': st.progress.olSeenFor(exam, t.id).clamp(0, t.ol), 't': t.ol}) : s.t('ol_not_yet'),
          done: steps[1],
          star: 2,
          enabled: t.ol > 0,
          onTap: () => Navigator.push(context, page(OneLinersScreen(exam: exam, subject: t.chapter.subject, topic: t))),
        ),
        const SizedBox(height: 10),
        _Step(
          icon: Icons.quiz_rounded,
          title: s.t('topic_quiz'),
          sub: t.q > 0 ? (best == null ? s.f('topic_quiz_s', {'n': t.q}) : s.f('topic_quiz_best', {'p': best, 'n': t.q})) : s.t('q_not_yet'),
          done: steps[2],
          star: 3,
          enabled: t.q > 0,
          onTap: () => startFiltered(context, exam: exam, counts: Future.value(t.qtc), kind: 'topic', title: t.name(st.lang), topics: [t.id], ref: t.id),
        ),
        // MCQ का वीडियो — catalog में हो तभी दिखे
        FutureBuilder<TopicMediaEntry?>(
          future: TopicMedia.instance.entry(exam, t.id),
          builder: (context, snap) {
            final v = snap.data?.mcqVideo;
            if (v == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 10),
              child: _Step(
                icon: Icons.play_circle_rounded,
                title: s.t('tm_mcq_video'),
                sub: s.t('tm_video'),
                onTap: () => openLink(context, TopicMedia.instance.fileUri(v).toString()),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        _Step(
          icon: Icons.history_rounded,
          title: s.t('topic_pyq'),
          sub: s.t('topic_pyq_s'),
          enabled: t.q > 0,
          onTap: () => startFiltered(context,
              exam: exam, counts: Future.value(t.pyc), kind: 'pyq_practice', title: 'PYQ · ${t.name(st.lang)}', topics: [t.id], pyqOnly: true),
        ),
      ]),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.title, required this.sub, this.done = false, this.star, this.enabled = true, this.onTap, this.trailing});
  final IconData icon;
  final String title, sub;
  final bool done, enabled;
  final int? star;
  final VoidCallback? onTap;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : .55,
      child: Box(
        onTap: enabled ? onTap : null,
        border: done ? C.lime : C.line,
        child: Row(children: [
          Icon(icon, color: enabled ? C.lime : C.muted, size: 28),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: h3),
              const SizedBox(height: 2),
              Text(sub, style: small),
            ]),
          ),
          ?trailing,
          if (star != null)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(done ? Icons.star_rounded : Icons.star_outline_rounded, color: done ? C.gold : C.faint, size: 22),
              Text('$star', style: numStyle(12, color: done ? C.gold : C.faint)),
            ]),
        ]),
      ),
    );
  }
}
