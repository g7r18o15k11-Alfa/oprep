import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/flavor.dart';
import '../engine/qfilter.dart';
import '../widgets/common.dart';
import '../master/master_screens.dart';
import '../widgets/rewards.dart';
import 'exam_info.dart';
import 'home.dart' show pickExam;
import 'qfilter_sheet.dart';
import 'shell.dart';
import 'study_finder.dart';

/// पढ़ाई टैब (v0.3.6, ux_simplify/PLAN.md §2): ☰ · "पढ़ाई" · परीक्षा-बिल्ला · क़दम 1 डिब्बा (विषय ▾ → भाग ▾ → टॉपिक ▾) ·
/// टॉपिक-कार्ड (क़दम 2: नोट्स | वन-लाइनर | MCQ) · "टेस्ट और पेपर ☰ मेनू में" पंक्ति।
/// अलग विषय-पेज अब पढ़ाई के रास्ते में नहीं (§5.5); करंट अफ़ेयर्स/नौकरी/खेल साइड मेनू में।
class StudyTab extends StatelessWidget {
  const StudyTab({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final exam = st.exam;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
      TabHeader(
        title: s.t('tab_study'),
        voiceId: 'study',
        // सिपाही-ऐप: बिल्ला सिर्फ़ नाम (दबाने/बदलने लायक़ नहीं)
        below: Flavor.isConstable
            ? ExamBadge(st.examName(exam), key: const ValueKey('study_exam_badge'), compact: true, label: s.t('my_exam'))
            : ExamBadge(st.examName(exam),
                key: const ValueKey('study_exam_badge'), compact: true, label: s.t('exam_sheet_title'), hint: s.t('exam_change_hint'), onTap: () => pickExam(context)),
      ),
      // v0.4.0: मास्टर बैंक (सारी परीक्षाएँ, विषय-पेड़) — पुराने पैक के साथ-साथ
      const Padding(padding: EdgeInsets.only(top: 12), child: MasterEntryCard()),
      if (!st.examAvailable(exam))
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            EmptyState(illo: 'locked', text: s.t('exam_no_content')),
            const SizedBox(height: 12),
            TonalBtn(s.t('exam_info'), color: C.notes, icon: Icons.info_outline_rounded, onPressed: () => Navigator.push(context, page(ExamInfoScreen(exam: exam)))),
          ]),
        )
      else
        FutureBuilder<Manifest>(
          future: st.repo.manifest(exam),
          builder: (context, snap) {
            if (!snap.hasData) return const Loading();
            // v0.3.6 (निदेशक): सिर्फ़ "टॉपिक चुनें → पढ़ें"। Essential Kit, करंट अफ़ेयर्स के अंक और "परीक्षा दें"
            // (पेपर, PYQ, ग़लतियाँ) ☰ मेनू में; रोज़ की क्विज़ "आज" का काम; करंट अफ़ेयर्स विषय-सूची में भी।
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              StudyFinder(exam: exam, m: snap.data!),
              const SizedBox(height: 12),
              InfoBox(
                key: const ValueKey('study_more_in_menu'),
                onTap: () => HomeShell.openMenu(context),
                child: Row(children: [
                  const Icon(Icons.menu_rounded, color: C.mock, size: 22),
                  const SizedBox(width: 10),
                  Expanded(child: Text(s.t('st_more_in_menu'), style: ts(14, w: FontWeight.w700, h: 1.3))),
                  const Icon(Icons.chevron_right_rounded, color: C.muted),
                ]),
              ),
            ]);
          },
        ),
    ]);
  }
}

/// पिछले सालों के प्रश्न (PYQ): मिला-जुला या विषय चुनें
Future<void> showPyqPicker(BuildContext context, String exam) async {
  final st = AppScope.read(context);
  final s = st.s;
  final m = await st.repo.manifest(exam);
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF121722),
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .75),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
          Text(s.t('pyq_practice'), style: ts(18, w: FontWeight.w800, c: C.gold)),
          const SizedBox(height: 4),
          Text(s.t('pyq_practice_help'), style: small),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: ChipX(s.t('pyq_mix'), icon: Icons.shuffle_rounded, color: C.mock, onTap: () {
              Navigator.pop(c);
              startFiltered(context,
                  exam: exam, counts: Future.value(sumCounts(m.subjects.map((x) => x.pyc))), kind: 'pyq_practice', title: s.t('pyq_mix'), pyqOnly: true);
            }),
          ),
          const SizedBox(height: 4),
          Text(s.t('pyq_by_subject'), style: ts(14, w: FontWeight.w700, c: C.muted)),
          Wrap(spacing: 8, children: [
            for (final sub in m.subjects.where((x) => x.q > 0))
              ChipX(sub.name(st.lang), color: C.mock, onTap: () {
                Navigator.pop(c);
                startFiltered(context,
                    exam: exam, counts: Future.value(sub.pyc), kind: 'pyq_practice', title: 'PYQ · ${sub.name(st.lang)}', subject: sub.id, pyqOnly: true);
              }),
          ]),
          const SizedBox(height: 8),
          Text(s.t('pyq_topic_hint'), style: small),
        ]),
      ),
    ),
  );
}
