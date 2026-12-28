import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../media/topic_media.dart';
import '../content/models.dart';
import '../engine/qfilter.dart' show countFor;
import 'qfilter_sheet.dart';
import '../widgets/common.dart';
import '../widgets/premium_gate.dart' show ProAccess, ensurePremium;
import 'launchers.dart';
import 'notes.dart';
import 'oneliners.dart';
import 'test_runner.dart';
import '../master/master_ui.dart';
import '../widgets/gfx/game.dart';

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
      appBar: AppBar(title: BarTitle(t.name(st.lang))),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 28), children: [
        Text('${t.chapter.subject.name(st.lang)} › ${t.chapter.name(st.lang)}', style: small.pg),
        const SizedBox(height: 2),
        GameTitle(t.name(st.lang), size: 19),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Stars(got: steps.where((x) => x).length, max: t.maxStars, size: 20, onPage: true),
          if (t.chapter.pro) const ProTag(),
          if (mastery != null) Tag(s.f('mastery_p', {'p': (mastery * 100).round()}), color: mastery >= .6 ? C.greenText : C.yellowText, bg: mastery >= .6 ? C.greenBg : C.yellowBg),
        ]),
        if (weak || open > 0) ...[
          const SizedBox(height: 10),
          MbStrip(
            color: G.amber,
            lead: const MbIndex('', color: Duo(0xFFB8860B, 0xFFB8860B, 0xFF1457B8), icon: Icons.warning_amber_rounded),
            title: s.t('not_done_before'),
            stats: [mbStat(s.f('topic_weak_s', {'n': open}), fg: G.text)],
            onTap: () => startTest(context, () => Launch.weak(st, exam, t.id)),
          ),
        ],
        const SizedBox(height: 12),
        _Step(
          icon: Icons.chrome_reader_mode_rounded,
          title: s.t('alfa_notes'),
          sub: t.hasNotes ? s.t('alfa_notes_s') : s.t('notes_not_yet'),
          done: steps[0],
          star: 1,
          enabled: t.hasNotes,
          onTap: () => Navigator.push(context, page(NotesScreen(exam: exam, topic: t))),
        ),
        const SizedBox(height: 7),
        _Step(
          icon: Icons.auto_stories_rounded,
          title: s.t('ncert_notes'),
          sub: s.t('ncert_notes_s'),
          enabled: false,
          trailing: mbStat(s.t('soon')),
        ),
        const SizedBox(height: 7),
        _Step(
          icon: Icons.bolt_rounded,
          title: s.t('oneliners'),
          sub: t.ol > 0 ? s.f('ol_progress', {'n': st.progress.olSeenFor(exam, t.id).clamp(0, t.ol), 't': t.ol}) : s.t('ol_not_yet'),
          done: steps[1],
          star: 2,
          enabled: t.ol > 0,
          onTap: () => Navigator.push(context, page(OneLinersScreen(exam: exam, subject: t.chapter.subject, topic: t))),
        ),
        const SizedBox(height: 7),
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
              padding: const EdgeInsets.only(top: 7),
              child: _Step(
                icon: Icons.play_circle_rounded,
                title: s.t('tm_mcq_video'),
                sub: s.t('tm_video'),
                onTap: () async {
                  if (ProAccess.strict && !ProAccess.topicOpen(t) && !await ensurePremium(context, what: t.name)) return;
                  if (context.mounted) await openLink(context, TopicMedia.instance.fileUri(v).toString());
                },
              ),
            );
          },
        ),
        const SizedBox(height: 7),
        _Step(
          icon: Icons.history_rounded,
          title: s.t('topic_pyq'),
          sub: s.t('topic_pyq_s'),
          enabled: countFor(t.pyc) > 0,
          // सीधे इसी टॉपिक के PYQ। (साझा PYQ-सेटअप पूरे बैंक का है; वह यहाँ खुलता था तो दूसरे टॉपिक के प्रश्न आते थे)
          onTap: () async {
            if (ProAccess.strict && !ProAccess.topicOpen(t) && !await ensurePremium(context, what: t.name)) return;
            if (context.mounted) await startTest(context, () => Launch.pyqPractice(st, exam, topic: t.id, title: 'PYQ · ${t.name(st.lang)}'));
          },
        ),
      ]),
    );
  }
}

/// निदेशक-फ़ीडबैक 19 दिसं (घ): बड़े डिब्बे → पतली तिरछी गेम-पट्टी; पूरा = हरा, सितारा दाएँ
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
    final k = done ? G.green : (enabled ? G.cyan : G.line);
    return MbStrip(
      color: k,
      dim: !enabled,
      lead: MbIndex('', color: done ? G.notes : (enabled ? const Duo(0xFF1C8FB5, 0xFF1C8FB5, 0xFF1457B8) : const Duo(0xFF2A3360, 0xFFCDBF95, 0xFFD5DCE6)), icon: icon),
      title: title,
      stats: [Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontSize: 12, color: G.muted, height: 1.2))],
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        ?trailing,
        if (star != null)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(done ? Icons.star_rounded : Icons.star_outline_rounded, color: done ? G.gold1 : G.faint, size: 21),
            Text('$star', style: numStyle(12, color: done ? G.gold1 : G.faint)),
          ]),
        if (enabled && onTap != null) Icon(Icons.chevron_right_rounded, size: 22, color: G.lift(k, .3)),
      ]),
      onTap: enabled ? onTap : null,
    );
  }
}
