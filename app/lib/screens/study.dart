import 'package:material_ui/material_ui.dart';

import '../widgets/ai_teacher_button.dart' show AiTeacherButton;

import '../content/models.dart';
import '../core/flavor.dart';
import '../widgets/common.dart';
import '../master/master_screens.dart';
import 'exam_info.dart';
import 'papers.dart';
import '../widgets/gfx/game.dart';
import 'home.dart' show pickExam;
import 'qfilter_sheet.dart';
import 'shell.dart';
import 'alfa_soon.dart';
import 'mcq_setup.dart' show showPyqChooser;
import '../core/app_state.dart';
import '../engine/study_pick.dart';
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
      // दौर 2 (निदेशक, 20 दिसं): हर परीक्षा में एक ही पूरा लेआउट; लोडिंग / त्रुटि + "दोबारा कोशिश" / ख़ाली — तीनों साफ़
      StudyBody(key: ValueKey('study_body_$exam'), exam: exam),
      // v0.4.0: मास्टर बैंक (सारी परीक्षाएँ, विषय-पेड़) — पुराने पैक के साथ-साथ (नीचे, ताकि क़दम 1-2 पहले दिखें)
      const Padding(padding: EdgeInsets.only(top: 12), child: MasterEntryCard()),
    ]);
  }
}

/// पिछले सालों के प्रश्न (PYQ) — दौर 2 (निदेशक, 20 दिसं): केवल 2 विकल्प ("सब विषयों से मिला-जुला" | "विषय चुनें ▾" + बटन) →
/// सीधे साझा MCQ-सेटअप (mcq_setup.dart → showPyqChooser)। पुराना गोल-चिप वाला शीट हटा।
Future<void> showPyqPicker(BuildContext context, String exam) => showPyqChooser(context, exam);

/// पढ़ाई टैब का शरीर। असली कारण (दरोगा/NTPC/SSC GD पर अनंत घूमता चक्र): पहले `FutureBuilder` में केवल
/// `if (!snap.hasData) return Loading()` था — manifest न खुले (पुराने APK में उस परीक्षा की फ़ाइल ही नहीं, टूटी फ़ाइल, देरी)
/// तो त्रुटि की कोई शाखा नहीं थी और चक्र हमेशा घूमता रहता; ऊपर से जिस परीक्षा की सामग्री नहीं (अग्निवीर) वहाँ पूरा ढाँचा ही नहीं
/// बनता था और NTPC/SSC GD में 0 अध्याय के कारण भाग/टॉपिक बटन ग़ायब। अब: लोडिंग (चक्र) / त्रुटि (साफ़ संदेश + तिरछा
/// "दोबारा कोशिश") / ख़ाली (वही पूरा ढाँचा, फीके बटन + "इस परीक्षा के ALFA नोट्स जल्द आ रहे हैं")।
class StudyBody extends StatefulWidget {
  const StudyBody({super.key, required this.exam});
  final String exam;
  @override
  State<StudyBody> createState() => _StudyBodyState();
}

class _StudyBodyState extends State<StudyBody> {
  Future<Manifest>? _f;

  Future<Manifest> _load(AppState st) => _f ??= st.repo.manifest(widget.exam);

  void _retry() => setState(() => _f = null);

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final exam = widget.exam;
    if (!st.examAvailable(exam)) return StudyLayout(exam: exam, m: null);
    return FutureBuilder<Manifest>(
      future: _load(st),
      builder: (context, snap) {
        if (snap.hasError) {
          debugPrint('StudyBody: ${snap.error}');
          return StudyLoadError(onRetry: _retry);
        }
        if (snap.connectionState != ConnectionState.done || !snap.hasData) {
          return const Padding(key: ValueKey('study_loading'), padding: EdgeInsets.only(top: 8), child: Loading());
        }
        final m = snap.data!;
        return StudyLayout(exam: exam, m: m.subjects.isEmpty ? null : m);
      },
    );
  }
}

/// त्रुटि: साफ़ संदेश + तिरछा "दोबारा कोशिश" (अनंत चक्र नहीं)
class StudyLoadError extends StatelessWidget {
  const StudyLoadError({super.key, required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Padding(
      key: const ValueKey('study_error'),
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: ShapeDecoration(
          shape: ChamferShape(cut: 10, side: BorderSide(color: G.red.withValues(alpha: .7), width: 1.4)),
          color: const Color(0xFF1C1217),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.cloud_off_rounded, color: G.red, size: 24),
            const SizedBox(width: 10),
            Expanded(child: Text(s.t('kq_load_err_t'), style: ts(16, w: FontWeight.w800, h: 1.25))),
          ]),
          const SizedBox(height: 4),
          Text(s.t('kq_load_err_s'), style: ts(13.5, c: C.muted, h: 1.35)),
          const SizedBox(height: 10),
          GameBtn(key: const ValueKey('study_retry_load'), label: s.t('aaj_retry'), icon: Icons.refresh_rounded, kind: GameBtnKind.danger, height: 42, onTap: onRetry),
        ]),
      ),
    );
  }
}

/// हर परीक्षा का एक ही पूरा ढाँचा: STEP 1 (विषय · भाग · टॉपिक) → STEP 2 (नोट्स · वन-लाइनर · MCQ) → फुल पेपर | PYQ | ग़लतियाँ।
/// [m] null = इस परीक्षा की पढ़ाई-सामग्री अभी नहीं (अग्निवीर): वही ढाँचा, फीके बटन, ऊपर "ALFA … जल्द" पट्टी।
class StudyLayout extends StatelessWidget {
  const StudyLayout({super.key, required this.exam, required this.m});
  final String exam;
  final Manifest? m;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final m = this.m;
    // 360 से तंग फ़ोन: आइकन हटाकर पूरा नाम
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final sel = FinderSel.fromJson(st.studyFinder[exam]);
    // "ALFA नोट्स जल्द" — परीक्षा में नोट्स ही नहीं (NTPC/SSC GD/अग्निवीर) या चुने टॉपिक के नहीं (दरोगा के अधिकतर)
    String? soon;
    if (m == null) {
      soon = s.t('kq_soon_exam_all');
    } else if (!sel.isCa) {
      final p = sel.resolve(m);
      final hasNotes = enabledTabs(p).contains(0) || fallbackTabs(p).containsKey(0);
      if (!hasNotes) soon = s.t(alfaSoonKey(m, 0));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (m != null)
        StudyFinder(exam: exam, m: m, notice: soon)
      else
        _EmptyFinder(exam: exam, notice: soon!),
      const GoldDivider(margin: EdgeInsets.fromLTRB(4, 10, 4, 4)),
      Row(key: const ValueKey('study_more_in_menu'), children: [
        Expanded(
          child: GameBtn(
            key: const ValueKey('study_papers'),
            label: s.t('st_full_paper'),
            icon: narrow ? null : Icons.description_rounded,
            kind: GameBtnKind.dark,
            color: G.blue,
            height: 40,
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
            height: 40,
            fontSize: 12.5,
            onTap: m == null ? () => openAlfaSoon(context, exam, 2) : () => showPyqPicker(context, exam),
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
            height: 40,
            fontSize: 12.5,
            onTap: () => startMistakes(context, exam),
          ),
        ),
      ]),
      if (m == null) ...[
        const SizedBox(height: 8),
        GameBtn(key: const ValueKey('study_exam_info'), label: s.t('exam_info'), icon: Icons.info_outline_rounded, kind: GameBtnKind.dark, color: G.cyan, height: 40, onTap: () => Navigator.push(context, page(ExamInfoScreen(exam: exam)))),
      ],
    ]);
  }
}

/// सामग्री नहीं वाली परीक्षा: वही तीन चुनाव-बटन और तीन पट्टियाँ — फीके; छूने पर ख़ाली-हालत पन्ना
class _EmptyFinder extends StatelessWidget {
  const _EmptyFinder({required this.exam, required this.notice});
  final String exam, notice;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    void soon() => toast(context, notice);
    return Column(key: const ValueKey('study_step1'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      StepHead(step: 'STEP 1', title: s.t('st_step1')),
      SlimPickField(key: const ValueKey('finder_subject'), label: s.t('pk_f_subject'), color: G.cyan, value: s.t('kq_soon_short'), enabled: false, onTap: soon),
      SlimPickField(key: const ValueKey('finder_part'), label: s.t('pk_f_part'), color: G.violet, value: s.t('kq_soon_short'), enabled: false, onTap: soon),
      SlimPickField(key: const ValueKey('finder_topic'), label: s.t('pk_f_topic'), color: G.orange, value: s.t('kq_soon_short'), enabled: false, onTap: soon),
      const GoldDivider(margin: EdgeInsets.fromLTRB(4, 10, 4, 2)),
      StepHead(step: 'STEP 2', title: s.t('st_step2'), hint: s.t('st_step2_hint')),
      AlfaSoonStrip(notice),
      for (var i = 0; i < 3; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: ActionStrip(
            key: ValueKey('study_go_${const ['notes', 'ol', 'mcq'][i]}'),
            icon: TopicTabs.icons[i],
            color: const [G.notes, G.oneLiner, G.mcq][i],
            label: [s.t('st_go_notes'), s.t('st_go_ol'), s.t('st_go_mcq')][i],
            enabled: false,
            onTap: () => openAlfaSoon(context, exam, i),
          ),
        ),
    ]);
  }
}
