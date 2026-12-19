import 'package:material_ui/material_ui.dart';

import '../widgets/ai_teacher_button.dart' show AiTeacherButton;

import '../content/models.dart';
import '../core/flavor.dart';
import '../engine/qfilter.dart';
import '../widgets/common.dart';
import '../master/master_screens.dart';
import '../widgets/rewards.dart';
import 'exam_info.dart';
import 'papers.dart';
import '../widgets/gfx/game.dart';
import 'home.dart' show pickExam;
import 'qfilter_sheet.dart';
import 'shell.dart';
import 'study_finder.dart';

/// पढ़ाई टैब (v0.3.6, ux_simplify/PLAN.md §2): ☰ · "पढ़ाई" · परीक्षा-बिल्ला · क़दम 1 डिब्बा (विषय ▾ → भाग ▾ → टॉपिक ▾) ·
/// टॉपिक-कार्ड (क़दम 2: नोट्स | वन-लाइनर | MCQ) · फुल पेपर | PYQ | ग़लती-डायरी (चरण A: सीधे बटन)।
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
        // AI टीचर बटन नीचे शीर्षक की पंक्ति में (320 dp पर परीक्षा-नाम न छिपे)
        aiTeacher: false,
        // चरण A: परीक्षा-चुनाव ☰ वाली पंक्ति में (सिपाही-ऐप: केवल नाम, बदलने लायक़ नहीं)
        exam: Flavor.isConstable
            ? HeaderExamField(name: st.examName(exam), key: const ValueKey('study_exam_badge'), label: s.t('my_exam'))
            // समीक्षा 12 🟠5: हेडर में छोटा नाम ("Bihar SI"), ताकि "Bihar Daro…" जैसा न कटे
            : HeaderExamField(
                name: s.has('f12_exs_$exam') ? s.t('f12_exs_$exam') : st.examName(exam),
                key: const ValueKey('study_exam_badge'),
                label: s.t('exam_sheet_title'),
                onTap: () => pickExam(context)),
      ),
      // चरण A (मॉकअप ③): बड़ा बाएँ "📚 पढ़ाई"
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(children: [
          Expanded(child: Align(alignment: Alignment.centerLeft, child: GameTitle(s.t('tab_study'), icon: '📚', size: 24))),
          const AiTeacherButton(label: true),
        ]),
      ),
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
            // v0.3.6/चरण A: "टॉपिक चुनें → पढ़ें"; पेपर, PYQ, ग़लती-डायरी अब सीधे तीन छोटे बटन (पहले "मेनू में हैं" वाक्य)
            // 360 से तंग फ़ोन: आइकन हटाकर पूरा नाम
            final narrow = MediaQuery.sizeOf(context).width < 360;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              StudyFinder(exam: exam, m: snap.data!),
              const GoldDivider(margin: EdgeInsets.fromLTRB(4, 10, 4, 4)),
              Row(key: const ValueKey('study_more_in_menu'), children: [
                Expanded(
                  child: GameBtn(
                    key: const ValueKey('study_papers'),
                    label: s.t('st_full_paper'),
                    icon: narrow ? null : Icons.description_rounded,
                    kind: GameBtnKind.dark,
                    color: G.blue,
                    height: 36,
                    fontSize: 12.5,
                    onTap: () => Navigator.push(context, page(PapersScreen(exam: exam))),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: GameBtn(
                    key: const ValueKey('study_pyq'),
                    label: s.t('st_pyq'),
                    icon: narrow ? null : Icons.history_edu_rounded,
                    kind: GameBtnKind.dark,
                    color: G.pyq,
                    height: 36,
                    fontSize: 12.5,
                    onTap: () => showPyqPicker(context, exam),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: GameBtn(
                    key: const ValueKey('study_diary'),
                    label: s.t('st_diary'),
                    icon: narrow ? null : Icons.menu_book_rounded,
                    kind: GameBtnKind.dark,
                    color: G.red,
                    height: 36,
                    fontSize: 12.5,
                    onTap: () => startMistakes(context, exam),
                  ),
                ),
              ]),
            ]);
          },
        ),
      // v0.4.0: मास्टर बैंक (सारी परीक्षाएँ, विषय-पेड़) — पुराने पैक के साथ-साथ (नीचे, ताकि क़दम 1-2 पहले दिखें)
      const Padding(padding: EdgeInsets.only(top: 12), child: MasterEntryCard()),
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
