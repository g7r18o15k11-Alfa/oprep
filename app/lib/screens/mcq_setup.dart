// दौर 2 (निदेशक, 20 दिसं 2026): **पूरे ऐप का एक ही MCQ-सेटअप**। ऐप में कहीं से भी MCQ खुले — पढ़ाई टैब (विषय/टॉपिक चुनकर,
// फुल पेपर | PYQ | ग़लतियाँ पट्टी), साइड पैनल, आज का मिशन-4, AI टीचर, टॉपिक/विषय पन्ने — सब यहीं से `startTest` → खेल का
// शुरू-पन्ना (oprep_arcade `PracticeStartPage`) खुलता है, जिसका क्रम: विषय/टॉपिक (हल्के नीले तिरछे बटन) → किस तरह के प्रश्न
// (सब मिक्स + आयोग के 8 प्रकार, `kCommissionQTypes`) → कितने (− N +, 10/20/30…/सभी) → स्टार्ट MCQ (चमकता) + रिकॉर्डिंग।
// कठिनाई का चुनाव कहीं नहीं (पुरानी कठिनाई/प्रकार-शीट हटी)।
//
// प्रश्न-प्रकार का चयन पुराने "question type filter" (engine/qfilter.dart → QFilter.types → builder.filteredPractice) से ही जुड़ा
// है: "सब मिक्स" = छात्र-स्तर के अनुपात वाला मिश्रण (pickFiltered), हर प्रकार = उसी प्रकार के प्रश्न (QFilter(types: {t}))।
// दोनों एक ही सेट में जाते हैं (पहले मिश्रण, फिर हर प्रकार के बचे प्रश्न) ताकि शुरू-पन्ने पर प्रकार बदलते ही गिनती बदल जाए।
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show PracticeScopeButton;

import '../content/models.dart';
import '../core/app_state.dart';
import '../engine/qfilter.dart';
import '../engine/study_pick.dart';
import '../widgets/common.dart';
import '../widgets/count_stepper.dart' show startCount;
import '../widgets/gfx/game.dart';
import '../widgets/topic_picker.dart' show showTopicSheet;
import 'launchers.dart';
import 'study_finder.dart' show FinderSel;
import 'test_runner.dart';

export 'package:oprep_arcade/oprep_arcade.dart' show kCommissionQTypes;

/// सेटअप किस रूप में खुला
enum McqMode {
  /// विषय/टॉपिक चुनकर (पढ़ाई टैब, साइड पैनल, AI टीचर…) — विषय + टॉपिक बटन
  scope,

  /// पिछले सालों के प्रश्न — केवल विषय बटन (सब विषयों से मिला-जुला / एक विषय)
  pyq,

  /// ग़लतियों का अभ्यास — केवल "किस तरह के प्रश्न" (जिस प्रकार में ग़लती नहीं वह फीका)
  mistakes,
}

/// एक MCQ-सेटअप का चुनाव (शुरू-पन्ने पर बदल सकते हैं)
class McqSetup {
  const McqSetup.scope(this.exam, this.pick)
      : mode = McqMode.scope,
        subject = null;
  const McqSetup.pyq(this.exam, {this.subject})
      : mode = McqMode.pyq,
        pick = null;
  const McqSetup.mistakes(this.exam)
      : mode = McqMode.mistakes,
        pick = null,
        subject = null;

  final McqMode mode;
  final String exam;

  /// scope-रूप: चुना विषय/भाग/टॉपिक; null = सब विषयों से मिला-जुला
  final StudyPick? pick;

  /// pyq-रूप: विषय-id; null = सब विषयों से मिला-जुला
  final String? subject;
}

/// "सब मिक्स" का सेट एक बार में अधिकतम इतने; हर प्रकार के भी अधिकतम इतने (शुरू-पन्ने की "सभी (N)" सीमा)
const mcqSetupPool = Launch.practicePool;

/// सेटअप खोलें (कहीं से भी MCQ) — [tag] = दबाया बटन (उस पर घूमता चिह्न)
Future<void> openMcqSetup(BuildContext context, McqSetup setup, {String? pageTitle, Object? tag}) =>
    startTest(context, () => buildMcqSpec(AppScope.read(context), setup, pageTitle: pageTitle), tag: tag);

/// चुनाव की प्रश्न-गिनती (प्रकार × स्तर) — manifest से, बिना प्रश्न-फ़ाइल खोले
TypeCounts? setupCounts(Manifest m, McqSetup s) {
  switch (s.mode) {
    case McqMode.mistakes:
      return null;
    case McqMode.pyq:
      final sub = s.subject == null ? null : m.subject(s.subject!);
      return sub != null ? sub.pyc : sumCounts(m.subjects.map((x) => x.pyc));
    case McqMode.scope:
      final p = s.pick;
      if (p == null) return sumCounts(m.subjects.map((x) => x.qtc));
      return switch (p.scope) {
        PickScope.topic => p.topic!.qtc,
        PickScope.chapter => p.chapter!.qtc,
        PickScope.subject => p.subject.qtc,
      };
  }
}

/// सेटअप का पूरा सेट: पहले "सब मिक्स" (अनुपात वाला), फिर हर प्रकार के बचे प्रश्न (अधिकतम [mcqSetupPool] हर प्रकार)।
Future<TestSpec?> buildMcqSpec(AppState st, McqSetup setup, {String? pageTitle}) async {
  final s = st.s;
  final exam = setup.exam;
  final m = await st.repo.manifest(exam);
  final tc = setupCounts(m, setup);
  final p = setup.pick;
  final topic = p?.scope == PickScope.topic ? p!.topic : null;
  final kind = switch (setup.mode) {
    McqMode.mistakes => 'mistakes',
    McqMode.pyq => 'pyq_practice',
    McqMode.scope => topic != null ? 'topic' : 'subject',
  };
  final pyqSub = setup.subject == null ? null : m.subject(setup.subject!);
  final title = switch (setup.mode) {
    McqMode.mistakes => s.t('mistake_review'),
    McqMode.pyq => pyqSub == null ? s.t('pyq_mix') : 'PYQ · ${pyqSub.name(st.lang)}',
    McqMode.scope => p == null
        ? s.t('kq_all_subjects')
        : switch (p.scope) {
            PickScope.topic => p.topic!.name(st.lang),
            PickScope.chapter => p.chapter!.name(st.lang),
            PickScope.subject => p.subject.name(st.lang),
          },
  };

  Future<List<Question>> pick(QFilter f, int n) async {
    final sp = await Launch.filtered(st, exam,
        kind: kind,
        title: title,
        filter: f,
        topics: topic == null ? null : [topic.id],
        chapter: p?.scope == PickScope.chapter ? p!.chapter!.id : null,
        subject: setup.mode == McqMode.pyq ? setup.subject : (p == null || p.scope != PickScope.subject ? null : p.subject.id),
        pyqOnly: setup.mode == McqMode.pyq,
        mistakes: setup.mode == McqMode.mistakes,
        n: n);
    return sp?.questions ?? const [];
  }

  final List<Question> all;
  int? mixCount;
  if (setup.mode == McqMode.mistakes) {
    // सारी खुली ग़लतियाँ (प्रकार शुरू-पन्ने पर) — मिक्स = सब
    all = (await st.builder.resolveMistakes(st.progress.openMistakes(exam))).take(mcqSetupPool).toList();
  } else {
    final total = tc == null ? mcqSetupPool : countFor(tc);
    final mix = await pick(const QFilter(), total <= 0 ? mcqSetupPool : total.clamp(1, mcqSetupPool));
    final ids = {for (final q in mix) q.id};
    final out = [...mix];
    for (final t in qTypes) {
      final want = tc == null ? mcqSetupPool : countFor(tc, types: {t}).clamp(0, mcqSetupPool);
      if (want <= 0) continue;
      final have = mix.where((q) => q.qt == t).length;
      if (have >= want) continue;
      for (final q in await pick(QFilter(types: {t}), want)) {
        if (ids.add(q.id)) out.add(q);
      }
    }
    mixCount = mix.length;
    all = out;
  }
  if (all.isEmpty) return null;
  final ch = p?.chapter;
  final chName = ch == null || (st.lang == 'en' && ch.en == null) ? null : ch.name(st.lang);
  final subtitle = p == null ? null : [p.subject.name(st.lang), if (p.scope == PickScope.topic && chName != null && p.subject.chapters.length > 1) chName].join(' · ');
  return TestSpec(
    kind: kind,
    exam: exam,
    title: title,
    questions: all,
    ref: topic?.id,
    count: startCount(mixCount ?? all.length),
    subtitle: subtitle,
    pageTitle: pageTitle ?? (setup.mode == McqMode.mistakes ? s.t('mk_page_title') : s.t('t7_dr_mcq')),
    setup: setup,
    mixCount: mixCount,
  );
}

/// शुरू-पन्ने के विषय/टॉपिक बटन (हल्के नीले)। बदलने पर: चुनाव की शीट (शुरू-पन्ने के ऊपर) → उसी नाम से नया सेटअप।
List<PracticeScopeButton> mcqScopeButtons(AppState st, TestSpec spec) {
  final setup = spec.setup;
  if (setup == null || setup.mode == McqMode.mistakes) return const [];
  final s = st.s;
  final m = st.repo.manifestIfLoaded(setup.exam);
  if (m == null) return const [];
  final p = setup.pick;
  void reopen(BuildContext ctx, McqSetup next) {
    // पुराना शुरू-पन्ना बंद (उसका सत्र दर्ज) → नए चुनाव का सेटअप
    final root = navigatorKey.currentContext;
    Navigator.of(ctx).pop();
    if (root != null && root.mounted) openMcqSetup(root, next, pageTitle: spec.pageTitle);
  }

  final subjectValue = switch (setup.mode) {
    McqMode.pyq => setup.subject == null ? s.t('pyq_mix') : (m.subject(setup.subject!)?.name(st.lang) ?? s.t('pyq_mix')),
    _ => p == null ? s.t('pyq_mix') : p.subject.name(st.lang),
  };
  final subjectBtn = PracticeScopeButton(
    id: 'subject',
    label: s.t('pk_f_subject'),
    value: subjectValue,
    onTap: (ctx) => showMcqSubjectSheet(ctx,
        m: m,
        pyq: setup.mode == McqMode.pyq,
        current: setup.mode == McqMode.pyq ? setup.subject : p?.subject.id,
        onPick: (id) {
          if (setup.mode == McqMode.pyq) {
            reopen(ctx, McqSetup.pyq(setup.exam, subject: id));
          } else {
            final sub = id == null ? null : m.subject(id);
            reopen(ctx, McqSetup.scope(setup.exam, sub == null ? null : StudyPick(subject: sub, scope: PickScope.subject, tab: 2)));
          }
        }),
  );
  if (setup.mode == McqMode.pyq) return [subjectBtn];
  // टॉपिक: विषय में अध्याय/टॉपिक न हों (NTPC/SSC GD) तो बटन वहीं, फीका — "पूरा विषय"
  final hasTopics = p != null && !p.noChapters;
  final topicValue = p == null
      ? s.t('kq_all_topics')
      : switch (p.scope) {
          PickScope.topic => p.topic!.name(st.lang),
          PickScope.chapter => '${s.t('pk_whole_part')} · ${p.chapter!.name(st.lang)}',
          PickScope.subject => s.t('pk_whole_subject'),
        };
  final topicBtn = PracticeScopeButton(
    id: 'topic',
    label: s.t('pk_f_topic'),
    value: topicValue,
    onTap: !hasTopics
        ? null
        : (ctx) {
            final sel = FinderSel(
              sub: p.subject.id,
              chapter: p.chapter?.id,
              topic: p.scope == PickScope.topic ? p.topic!.id : wholePart,
              kind: 'mcq',
            );
            showTopicSheet(ctx, exam: setup.exam, m: m, sel: sel, pick: sel.resolve(m), onPick: (v) => reopen(ctx, McqSetup.scope(setup.exam, v.resolve(m))));
          },
  );
  return [subjectBtn, topicBtn];
}

/// विषय चुनें: सबसे ऊपर "सब विषयों से मिला-जुला", फिर विषय (जिनमें प्रश्न हैं)
Future<void> showMcqSubjectSheet(BuildContext context, {required Manifest m, required bool pyq, required String? current, required ValueChanged<String?> onPick}) {
  final st = AppScope.read(context);
  final s = st.s;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: const Color(0xFF121722),
    builder: (c) => SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(14, 0, 14, 14), children: [
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s.t('pk_subject_l'), style: ts(18, w: FontWeight.w800, c: C.gold))),
          _SubjectRow(
            key: const ValueKey('kq_subj_mix'),
            title: s.t('pyq_mix'),
            icon: Icons.shuffle_rounded,
            selected: current == null,
            onTap: () {
              Navigator.pop(c);
              onPick(null);
            },
          ),
          for (final x in m.subjects)
            if ((pyq ? countFor(x.pyc) : x.q) > 0)
              _SubjectRow(
                key: ValueKey('kq_subj_${x.id}'),
                title: x.name(st.lang),
                trailing: '${pyq ? countFor(x.pyc) : x.q}',
                selected: x.id == current,
                onTap: () {
                  Navigator.pop(c);
                  onPick(x.id);
                },
              ),
        ]),
      ),
    ),
  );
}

class _SubjectRow extends StatelessWidget {
  const _SubjectRow({super.key, required this.title, required this.onTap, this.trailing, this.icon, this.selected = false});
  final String title;
  final String? trailing;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: GameStrip(
          color: selected ? G.gold1 : G.cyan,
          title: title,
          tilt: false,
          height: 42,
          lead: icon == null ? null : Icon(icon, size: 18, color: Colors.white),
          trailing: trailing == null ? null : Text(trailing!, style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 13, color: Colors.white)),
          onTap: onTap,
        ),
      );
}

/// पढ़ाई टैब की PYQ पट्टी (निदेशक, 20 दिसं): केवल 2 विकल्प — "सब विषयों से मिला-जुला" बटन, और "विषय चुनें" ड्रॉप-डाउन +
/// उसके नीचे एक बटन → सीधे साझा MCQ-सेटअप। कठिनाई/प्रकार की कोई बीच की शीट नहीं।
Future<void> showPyqChooser(BuildContext context, String exam) async {
  final st = AppScope.read(context);
  final Manifest m;
  try {
    m = await st.repo.manifest(exam);
  } catch (e) {
    debugPrint('showPyqChooser: $e');
    if (context.mounted) launchFailNote(context, missing: true, retry: () => showPyqChooser(context, exam));
    return;
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF121722),
    builder: (c) => PyqChooser(exam: exam, m: m, onGo: (sub) {
      Navigator.pop(c);
      openMcqSetup(context, McqSetup.pyq(exam, subject: sub), pageTitle: st.s.t('pyq_practice'));
    }),
  );
}

/// PYQ के दो विकल्प (शीट का भीतरी हिस्सा; टेस्ट/चित्र सीधे भी बनाते हैं)
class PyqChooser extends StatefulWidget {
  const PyqChooser({super.key, required this.exam, required this.m, required this.onGo});
  final String exam;
  final Manifest m;
  final ValueChanged<String?> onGo;
  @override
  State<PyqChooser> createState() => _PyqChooserState();
}

class _PyqChooserState extends State<PyqChooser> {
  String? _sub;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final subs = [for (final x in widget.m.subjects) if (countFor(x.pyc) > 0) x];
    final mixN = countFor(sumCounts(widget.m.subjects.map((x) => x.pyc)));
    final cur = _sub == null ? null : widget.m.subject(_sub!);
    return SafeArea(
      top: false,
      child: Padding(
        key: const ValueKey('kq_pyq_chooser'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Align(alignment: Alignment.centerLeft, child: GoldStrip(s.t('pyq_practice'), icon: Icons.history_edu_rounded, size: 15)),
          const SizedBox(height: 12),
          // विकल्प 1: सब विषयों से मिला-जुला
          GameBtn(
            key: const ValueKey('kq_pyq_mix'),
            label: s.t('pyq_mix'),
            icon: Icons.shuffle_rounded,
            kind: GameBtnKind.accent,
            color: G.pyq,
            height: 44,
            trailing: Text('$mixN', style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 13, color: Colors.white)),
            onTap: mixN == 0 ? null : () => widget.onGo(null),
          ),
          const SizedBox(height: 14),
          // विकल्प 2: विषय चुनें ▾ + नीचे एक बटन
          Text(s.t('kq_or_subject'), style: ts(13.5, w: FontWeight.w700, c: C.muted)),
          const SizedBox(height: 6),
          GestureDetector(
            key: const ValueKey('kq_pyq_dropdown'),
            behavior: HitTestBehavior.opaque,
            onTap: () => showMcqSubjectSheet(context, m: widget.m, pyq: true, current: _sub, onPick: (id) => setState(() => _sub = id)),
            child: Container(
              height: 42,
              padding: const EdgeInsets.fromLTRB(14, 0, 10, 0),
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 8, side: BorderSide(color: G.cyan.withValues(alpha: .8), width: 1.3)),
                color: const Color(0xFF16213A),
              ),
              child: Row(children: [
                Expanded(
                  child: Text(cur?.name(st.lang) ?? s.t('kq_pick_subject'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: cur == null ? C.muted : Colors.white, height: 1.1)),
                ),
                if (cur != null) Text('${countFor(cur.pyc)}  ', style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 13, color: Colors.white)),
                const Icon(Icons.arrow_drop_down_rounded, color: G.cyan, size: 26),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          GameBtn(
            key: const ValueKey('kq_pyq_subject_go'),
            label: s.t('kq_pyq_go'),
            icon: Icons.play_arrow_rounded,
            height: 42,
            onTap: _sub == null || subs.isEmpty ? null : () => widget.onGo(_sub),
          ),
        ]),
      ),
    );
  }
}
