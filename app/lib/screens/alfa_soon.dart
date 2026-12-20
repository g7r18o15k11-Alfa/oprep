// दौर 2 (निदेशक, 20 दिसं 2026): जिस परीक्षा/टॉपिक में ALFA नोट्स या वन-लाइनर अभी नहीं, वहाँ बटन ग़ायब नहीं और दबाने पर क्षणिक
// toast या "कुछ नहीं" भी नहीं — यह साफ़ ख़ाली-हालत पन्ना: "इस परीक्षा के ALFA नोट्स जल्द आ रहे हैं" + काम का अगला क़दम
// (उसी विषय/टॉपिक के MCQ से टेस्ट)। पढ़ाई टैब की पट्टियाँ, साइड पैनल (स्टडी नोट्स / वन-लाइनर) सब यहीं आते हैं।
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../engine/study_pick.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import 'mcq_setup.dart';

/// [kind] 0 नोट्स · 1 वन-लाइनर। [pick] = पढ़ाई टैब का चुनाव (null = परीक्षा-स्तर)
Future<void> openAlfaSoon(BuildContext context, String exam, int kind, {StudyPick? pick}) =>
    Navigator.push(context, page(AlfaSoonScreen(exam: exam, kind: kind, pick: pick)));

/// संदेश की key: परीक्षा में यह सामग्री है ही नहीं → "इस परीक्षा के …"; है पर इस टॉपिक में नहीं → "इस टॉपिक के …"
/// खंड K: [pick] का पूरा विषय ही ऐसा हो जिसके नोट्स होते ही नहीं (गणित/तर्कशक्ति/हिंदी/अंग्रेज़ी — NCERT नहीं) → वही साफ़ कारण
String alfaSoonKey(Manifest? m, int kind, {bool examMissing = false, StudyPick? pick}) {
  if (examMissing || m == null) return 'kq_soon_exam_all';
  if (kind == 0 && pick != null && !pick.subject.topics.any((t) => t.hasNotes)) return 'kcov_no_notes_subject';
  if (kind == 1 && pick != null && pick.subject.ol == 0) return 'kcov_no_ol_subject';
  final examHas = kind == 0 ? ((m.counts['notes'] ?? 0) + (m.counts['master_notes'] ?? 0)) > 0 : (m.counts['ol'] ?? 0) > 0;
  return examHas ? (kind == 0 ? 'kq_soon_topic_notes' : 'kq_soon_topic_ol') : (kind == 0 ? 'kq_soon_exam_notes' : 'kq_soon_exam_ol');
}

class AlfaSoonScreen extends StatelessWidget {
  const AlfaSoonScreen({super.key, required this.exam, required this.kind, this.pick});
  final String exam;
  final int kind;
  final StudyPick? pick;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final available = st.examAvailable(exam);
    final m = available ? st.repo.manifestIfLoaded(exam) : null;
    final key = alfaSoonKey(m, kind, examMissing: !available, pick: pick);
    final p = pick;
    final canMcq = p != null && enabledTabs(StudyPick(subject: p.subject, chapter: p.chapter, topic: p.topic, scope: p.scope, tab: 2)).contains(2);
    final where = p == null ? st.examName(exam) : [p.subject.name(st.lang), if (p.topic != null) p.topic!.name(st.lang)].join(' › ');
    return Scaffold(
      key: const ValueKey('alfa_soon'),
      appBar: GoldTitleBar(title: s.t(kind == 0 ? 'kq_notes_title' : 'kq_ol_title')),
      body: ListView(padding: const EdgeInsets.fromLTRB(18, 22, 18, 24), children: [
        const Center(child: Illo('locked', size: 96)),
        const SizedBox(height: 16),
        Text(s.t(key), key: ValueKey('alfa_soon_$key'), textAlign: TextAlign.center, style: ts(20, w: FontWeight.w800, c: C.gold, h: 1.3)),
        const SizedBox(height: 8),
        Text(where, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(14, c: C.muted, h: 1.35)),
        const SizedBox(height: 22),
        if (canMcq) ...[
          GameBtn(
            key: const ValueKey('alfa_soon_mcq'),
            label: s.t('st_go_mcq'),
            icon: Icons.task_alt_rounded,
            kind: GameBtnKind.accent,
            color: G.mcq,
            onTap: () => openMcqSetup(context, McqSetup.scope(exam, StudyPick(subject: p.subject, chapter: p.chapter, topic: p.topic, scope: p.scope, tab: 2))),
          ),
          const SizedBox(height: 8),
        ],
        GameBtn(
          key: const ValueKey('alfa_soon_back'),
          label: s.t('kq_soon_back'),
          icon: Icons.arrow_back_rounded,
          kind: GameBtnKind.dark,
          onTap: () => Navigator.pop(context),
        ),
      ]),
    );
  }
}
