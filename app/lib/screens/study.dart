import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';


import '../core/exam_shelf.dart' show sampleExams;
import '../content/models.dart';
import '../core/flavor.dart';
import '../widgets/common.dart';
import '../master/master_screens.dart';
import 'diary.dart' show DiaryScreen;
import 'favorites.dart' show FavoritesScreen;
import 'news.dart' show openNews;
import 'exam_analysis.dart';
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
import '../widgets/ai_trio.dart';
import '../widgets/topic_picker.dart' show GoldStepBox;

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
    return ListView(padding: const EdgeInsets.fromLTRB(16, 2, 16, 16), children: [
      // 27 दिसं (निदेशक): साइड पैनल वाली ही पट्टी (AI टीचर, Study Bot, माइंड मैप); औज़ार-पंक्ति का "डाउट" इस टैब पर नहीं दोहराता
      Padding(padding: const EdgeInsets.only(bottom: 6), child: AiTrioStrip(id: 'study', open: (w) => Navigator.push(context, page(w)))),
      TabHeader(
        title: s.t('tab_study'),
        voiceId: 'study',
        // AI टीचर बटन नीचे शीर्षक की पंक्ति में (320 dp पर परीक्षा-नाम न छिपे)
        aiTeacher: false,
        // चरण A: परीक्षा-चुनाव ☰ वाली पंक्ति में (सिपाही-ऐप: केवल नाम, बदलने लायक़ नहीं)
        exam: Flavor.isConstable
            ? HeaderExamField(name: st.examName(exam), key: const ValueKey('study_exam_badge'), wide: true, label: s.t('my_exam'))
            // आज के पन्ने वाला ही छोटा नाम, ताकि एक परीक्षा दो नामों से न दिखे
            : HeaderExamField(
                name: s.has('exam_short_$exam') ? s.t('exam_short_$exam') : st.examName(exam),
                key: const ValueKey('study_exam_badge'), wide: true,
                label: s.t('exam_sheet_title'),
                onTap: () => pickExam(context)),
      ),
      // दौर 2: बड़ा शीर्षक "स्टडी एरिया" और AI टीचर अब शेल की PageTitle/PageToolsRow में — यहाँ दोहराव हटा
      // दौर 2 (निदेशक, 20 दिसं): हर परीक्षा में एक ही पूरा लेआउट; लोडिंग / त्रुटि + "दोबारा कोशिश" / ख़ाली — तीनों साफ़
      StudyBody(key: ValueKey('study_body_$exam'), exam: exam),
      // v0.4.0: मास्टर बैंक (सारी परीक्षाएँ, विषय-पेड़) — पुराने पैक के साथ-साथ (नीचे, ताकि क़दम 1-2 पहले दिखें)
      // दौर 3 (निदेशक, बिंदु 16): सबसे नीचे मास्टर बैंक ज़्यादा उभरे — सुनहरी चमकती फ़्रेम + आगे-पीछे होता तीर
      const Padding(padding: EdgeInsets.only(top: 6), child: MasterSpotlight()),
    ]);
  }
}

/// खंड K: परीक्षा के पैक में असली PYQ कितने (विषयों की pyc-गिनती का योग)
int manifestPyq(Manifest m) => m.subjects.fold(0, (a, sub) => a + sub.pyc.values.fold<int>(0, (b, row) => b + row.fold<int>(0, (c, x) => c + x)));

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
          color: const Duo(0xFF1C1217, 0xFFF1E9ED, 0xFFE6EEFA),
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
      if (!hasNotes) soon = s.t(alfaSoonKey(m, 0, pick: p));
    }
    final mistakes = st.progress.openMistakes(exam).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // 25 दिसं (निदेशक): ग़लतियाँ और सुधार जहाँ भी हों, सबसे ऊपर
      if (m != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: GameBtn(
            key: const ValueKey('study_diary'),
            label: mistakes > 0 ? '${s.t('dr_mistakes_top')} · $mistakes' : s.t('dr_mistakes_top'),
            icon: Icons.gps_fixed_rounded,
            kind: mistakes > 0 ? GameBtnKind.danger : GameBtnKind.dark,
            color: G.red,
            height: Plain.h(40),
            fontSize: 14,
            onTap: () => startMistakes(context, exam),
          ),
        ),
      if (m != null)
        StudyFinder(exam: exam, m: m, notice: soon)
      else
        _EmptyFinder(exam: exam, notice: soon!),
      const GoldDivider(margin: EdgeInsets.fromLTRB(4, 7, 4, 1)),
      Row(key: const ValueKey('study_more_in_menu'), children: [
        Expanded(
          child: GameBtn(
            key: const ValueKey('study_papers'),
            label: s.t('st_full_paper'),
            icon: narrow ? null : Icons.description_rounded,
            kind: GameBtnKind.dark,
            color: G.blue,
            height: Plain.h(40),
            fontSize: 12.5,
            onTap: () => Navigator.push(context, page(PapersScreen(exam: exam))),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: GameBtn(
            key: const ValueKey('study_pyq'),
            label: s.t(sampleExams.contains(exam) ? 'army_papers' : 'st_pyq'),
            icon: narrow ? null : Icons.history_edu_rounded,
            kind: GameBtnKind.dark,
            color: G.pyq,
            height: Plain.h(40),
            fontSize: 12.5,
            // सेना के नमूना पेपर (अग्निवीर); वरना खंड K: जिस परीक्षा के असली पिछले पेपर ही नहीं (अग्निवीर — केवल मॉडल पेपर) वहाँ साफ़ कारण, ख़ाली सेटअप नहीं
            onTap: m == null
                ? () => openAlfaSoon(context, exam, 2)
                : sampleExams.contains(exam)
                ? () => Navigator.push(context, page(PapersScreen(exam: exam, samples: true)))
                : (manifestPyq(m) == 0 ? () => toast(context, s.t('kcov_no_pyq_model')) : () => showPyqPicker(context, exam)),
          ),
        ),
      ]),
      // मेरी डायरी · पसंदीदा · समाचार (निदेशक, 27 दिसं): हर पढ़ाई-पन्ने से एक छुअन पर
      Row(children: [
        for (final (i, (k, t, ic, c, f)) in [
          ('study_mydiary', 'dy_t', Icons.edit_note_rounded, G.gold2, () => Navigator.push(context, page(const DiaryScreen()))),
          ('study_fav', 'fv_t', Icons.star_rounded, G.gold2, () => Navigator.push(context, page(const FavoritesScreen()))),
          if (st.news.visible) ('study_news', 'nw_page', Icons.campaign_rounded, G.ca, () => openNews(context)),
        ].indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(child: GameBtn(key: ValueKey(k), label: s.t(t), icon: narrow ? null : ic, kind: GameBtnKind.dark, color: c, height: 40, fontSize: 12.5, onTap: f)),
        ],
      ]),
      GameBtn(key: const ValueKey('study_analysis'), label: s.t('ean_title'), icon: Icons.insights_rounded, kind: GameBtnKind.dark, color: G.green, height: 40, onTap: () => Navigator.push(context, page(ExamAnalysisScreen(exam: exam)))),
      if (m == null) ...[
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
    // दौर 3: सामग्री वाली परीक्षा जैसे ही दो सुनहरे डिब्बे (STEP 1 · STEP 2), बीच में जगह
    return Column(key: const ValueKey('study_step1'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GoldStepBox(key: const ValueKey('study_step1_box'), children: [
        StepHead(step: 'STEP 1', title: s.t('st_step1')),
        SlimPickField(key: const ValueKey('finder_subject'), label: s.t('pk_f_subject'), color: G.cyan, value: s.t('kq_soon_short'), enabled: false, onTap: soon),
        SlimPickField(key: const ValueKey('finder_part'), label: s.t('pk_f_part'), color: G.violet, value: s.t('kq_soon_short'), enabled: false, onTap: soon),
        SlimPickField(key: const ValueKey('finder_topic'), label: s.t('pk_f_topic'), color: G.orange, value: s.t('kq_soon_short'), enabled: false, onTap: soon),
      ]),
      SizedBox(height: GoldStepBox.gap),
      GoldStepBox(key: const ValueKey('study_step2_box'), children: [
        StepHead(step: 'STEP 2', title: s.t('st_step2'), hint: s.t('st_step2_hint')),
        AlfaSoonStrip(notice),
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: ActionStrip(
              key: ValueKey('study_go_${const ['notes', 'ol', 'mcq'][i]}'),
              icon: TopicTabs.icons[i],
              color: const [G.notes, G.oneLiner, G.mcq][i],
              label: [s.t('st_go_notes'), s.t('st_go_ol'), s.t('st_go_mcq')][i],
              enabled: false,
              onTap: () => openAlfaSoon(context, exam, i),
            ),
          ),
      ]),
    ]);
  }
}

/// दौर 3 (निदेशक फ़ोन-जाँच, बिंदु 16): पढ़ाई टैब में सबसे नीचे "मास्टर बैंक — सारी परीक्षाएँ" ज़्यादा उभरे।
/// सुनहरी चमकती कटे-कोने फ़्रेम + लूप में गुज़रती चमक-लकीर (ShimmerSweep) + बाएँ से कार्ड की ओर आगे-पीछे होता दोहरा तीर
/// (साझा DropArrow की ताल: दो उछाल, फिर विराम)। "एनिमेशन बंद"/हल्के इफ़ेक्ट में दोनों स्थिर (फ़्रेम और तीर दिखते रहते हैं)।
class MasterSpotlight extends StatelessWidget {
  const MasterSpotlight({super.key});
  @override
  Widget build(BuildContext context) {
    const inner = ChamferShape(cut: 10);
    return Container(
      key: const ValueKey('master_spotlight'),
      padding: const EdgeInsets.fromLTRB(2, 3, 3, 3),
      decoration: ShapeDecoration(
        shape: const ChamferShape(cut: 12, side: BorderSide(color: G.gold1, width: 1.6)),
        gradient: const OpLinear(colors: [Duo(0xFF3A2A06, 0xFFFBF2E0, 0xFFFFFFFF), Duo(0xFF151A30, 0xFFF4EBD3, 0xFFF3F6FA)], stops: [0, .55]),
        shadows: [OpGlow(color: G.gold2.withValues(alpha: .5), blurRadius: 12)],
      ),
      child: ShimmerSweep(
        period: const Duration(milliseconds: 3600),
        strength: .32,
        color: G.gold1,
        shape: inner,
        child: Row(children: [
          // कार्ड की ओर इशारा करता तीर (नीचे-वाला तीर 270° घुमाकर दाईं ओर; उसकी उछाल अब आगे-पीछे)
          const SizedBox(
            key: ValueKey('master_spotlight_arrow'),
            width: 30,
            child: Center(
              child: RotatedBox(
                quarterTurns: 3,
                child: DropArrow(icon: Icons.keyboard_double_arrow_down_rounded, size: 28, color: G.gold1),
              ),
            ),
          ),
          const Expanded(child: MasterEntryCard()),
        ]),
      ),
    );
  }
}
