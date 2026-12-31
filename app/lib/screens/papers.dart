import 'package:oprep_style/plain.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/flavor.dart';
import '../content/models.dart';
import '../core/app_state.dart' show AppState;
import '../core/exam_shelf.dart' show sampleExams;
import '../widgets/gfx/game.dart';
import '../widgets/page_kit.dart';
import '../engine/builder.dart' show StudyBuilder;
import '../engine/paper_access.dart';
import '../engine/papergen/pg_service.dart';
import '../engine/papergen/practice_mocks.dart';
import '../core/recorder.dart';
import '../engine/schedule.dart';
import '../pdf/mock_pdf.dart' show MockPdfDoc;
import '../widgets/common.dart';
import '../widgets/premium_gate.dart' show ProAccess, ensurePremium;
import 'launchers.dart';
import 'mock_pdf.dart';
import 'shell.dart' show HomeShell;
import 'test_runner.dart';

/// पूरे पेपर, दो पंक्तियाँ (निदेशक, 20 और 25 दिसं):
///  1. "प्रहार <परीक्षा> मॉक टेस्ट" ▾: बने-बनाए मॉक, फिर छात्र के बनाए "अभ्यास मॉक N", और नीचे हमेशा दिखने वाला "+" बटन।
///     "+" दबाते ही फ़ोन पर ही नया मॉक ([PracticeMocks]): परीक्षा का पैटर्न, टॉपिक-भार, और कोई पुराना प्रश्न दोबारा नहीं।
///  2. "पिछले वर्षों के पेपर (PYQ)" ▾: असली पुराने पेपर
/// हर मॉक/पेपर पर "PDF": ऐप के अंदर बनती और खुलती है, बाहर नहीं जाती (screens/mock_pdf.dart)।
/// पहले वाले ऑनलाइन पेपर (pg:…) अब नए नहीं बनते; जो छात्र खोल चुका, वे सूची में बने रहते हैं।
class PapersScreen extends StatefulWidget {
  const PapersScreen({super.key, required this.exam, this.samples = false});
  final String exam;

  /// "सेना के नमूना पेपर" की सूची पहले से खुली
  final bool samples;

  @override
  State<PapersScreen> createState() => _PapersScreenState();
}

class _PapersScreenState extends State<PapersScreen> {
  bool _mockOpen = false, _pyqOpen = false, _busy = false;
  late bool _sampleOpen = widget.samples;
  int _made = 0; // अभी बना मॉक (−1 = नहीं बन सका); संदेश "+" के नीचे ही, ताकि कोई बटन न ढके
  List<String>? _out; // नए प्रश्न ख़त्म: किन विषयों के
  final ScrollController _list = ScrollController();

  @override
  void initState() {
    super.initState();
    AppScope.read(context).guru.touchFeature('papergen');
  }

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  /// "+": अगला अभ्यास मॉक। [index] = सूची में उसकी जगह (मुफ़्त/Pro का नियम इसी से)
  Future<void> _add(AppState st, int index) async {
    if (_busy) return;
    if (_out != null) return _sayOut(st);
    if (!PaperAccess.canOpen(index, isPro: ProAccess.paid)) return showPaperLocked(context);
    setState(() => _busy = true);
    try {
      final m = await PracticeMocks.of(st).make(widget.exam);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _made = m.n;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_list.hasClients) _list.animateTo(_list.position.maxScrollExtent, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      });
    } on PracticeExhausted catch (e) {
      final man = await st.repo.manifest(widget.exam);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _out = [for (final x in e.sections) const {'MAT', 'REA', 'GK', 'SCI'}.contains(x) ? st.s.t('pm_sec_$x') : (man.subject(x) ?? (x == 'current_affairs' ? man.subject('general_awareness') : null))?.name(st.lang) ?? x];
      });
      _sayOut(st);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _made = -1;
      });
    }
  }

  void _sayOut(AppState st) => infoSheet(context, st.s.t('pm_out_t'), st.s.f('pm_out', {'s': _out!.join(', ')}), button: st.s.t('ok_btn'), onButton: () {});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final exam = widget.exam;
    return Scaffold(
      appBar: GoldTitleBar(title: s.t('full_papers')),
      // दौर 2 (जाँच-रिपोर्ट #2): पहले `!hasData → Loading()` बिना त्रुटि-शाखा — सामग्री न खुले तो अनंत चक्र। अब AsyncBody:
      // लोडिंग / त्रुटि + "दोबारा कोशिश" / ख़ाली ("इस परीक्षा के पेपर अभी नहीं")
      body: AsyncBody<(List<MockMeta>, PracticeShape?)>(
        id: 'papers',
        load: () async => (await st.repo.mocks(exam), await PracticeMocks.of(st).shape(exam)),
        isEmpty: (all) => all.$1.isEmpty && all.$2 == null,
        emptyText: s.t('pz_papers_empty'),
        emptyIcon: Icons.description_outlined,
        builder: (context, all) {
          final ready = all.$1.where((m) => !m.isPyq && !m.isSample).toList();
          final sample = all.$1.where((m) => m.isSample).toList();
          final pyq = all.$1.where((m) => m.isPyq).toList();
          final shape = all.$2;
          final series = pgSeriesFor(exam);
          final online = series == null ? const <int>[] : PapergenService.of(st).openedNumbers(series.gen);
          final made = PracticeMocks.of(st).made(exam);
          final count = ready.length + online.length + made.length;
          // कटौती न हो तो ऊपर भी वही लिखें जो पेपर के भीतर लिखा है
          final noCut = all.$1.isNotEmpty && all.$1.every((m) => m.marking.wrong == 0) && (shape?.neg ?? 0) == 0;
          return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
            InfoBox(child: Text(s.t(noCut ? 'mt_help_nocut' : 'mt_help'), style: small)),
            if (sample.isNotEmpty)
              _DropRow(
                key: const ValueKey('mt_sample_row'),
                icon: Icons.military_tech_rounded,
                color: C.gold,
                title: s.t('army_papers'),
                sub: s.f('army_papers_s', {'p': sample.length}),
                note: sample.first.note(st.lang),
                open: _sampleOpen,
                onTap: () => setState(() => _sampleOpen = !_sampleOpen),
                children: [for (final (i, m) in sample.indexed) _PaperTile(exam: exam, m: m, indexInType: i)],
              ),
            if (count > 0 || shape != null)
              _DropRow(
                key: const ValueKey('mt_mock_row'),
                icon: Icons.bolt_rounded,
                color: C.mock,
                title: series?.title(st.lang) ?? s.t('practice_mocks'),
                sub: s.f(shape == null ? 'practice_mocks_sub' : 'pm_list_sub', {'n': count}),
                open: _mockOpen,
                controller: _list,
                onTap: () => setState(() => _mockOpen = !_mockOpen),
                footer: shape == null ? null : _AddButton(busy: _busy, out: _out != null, note: _made == 0 ? null : _made < 0 ? s.t('pm_fail') : s.f('pm_made', {'n': _made}), onTap: () => _add(st, count)),
                children: [
                  for (final (i, m) in ready.indexed) _PaperTile(exam: exam, m: m, indexInType: i),
                  for (final (i, n) in online.indexed) _GenTile(exam: exam, series: series!, n: n, index: ready.length + i),
                  for (final (i, m) in made.indexed) _MadeTile(exam: exam, m: m, shape: shape, index: ready.length + online.length + i),
                ],
              ),
            _WeekTestRow(exam: exam),
            if (count == 0 && shape == null && pyq.isEmpty && sample.isEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Text(s.t('mt_soon'), style: small)),
            if (pyq.isNotEmpty)
              _DropRow(
                key: const ValueKey('mt_pyq_row'),
                icon: Icons.history_edu_rounded,
                color: C.blue,
                title: s.t(sampleExams.contains(exam) ? 'army_recall' : 'pyq_papers'),
                sub: s.f(sampleExams.contains(exam) ? 'army_recall_s' : 'mt_sub_pyq', {'n': pyq.length}),
                note: sampleExams.contains(exam) ? pyq.first.note(st.lang) : null,
                open: _pyqOpen,
                onTap: () => setState(() => _pyqOpen = !_pyqOpen),
                children: [for (final (i, m) in pyq.indexed) _PaperTile(exam: exam, m: m, indexInType: i)],
              ),
          ]);
        },
      ),
    );
  }
}

/// साप्ताहिक टेस्ट का दरवाज़ा (28 दिसं 2026: "आज" की सूची से हटा, सुविधा यहीं): शनि-रवि को, या पिछला अधूरा कभी भी
class _WeekTestRow extends StatelessWidget {
  const _WeekTestRow({required this.exam});
  final String exam;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final open = Schedule.weekTestOpen(st.now) || Launch.weekUnfinished(st, exam) != null;
    return Padding(
      padding: EdgeInsets.only(top: Plain.gap(12)),
      child: Box(
        key: const ValueKey('mt_week_row'),
        padding: EdgeInsets.symmetric(horizontal: Plain.on ? 10 : 14, vertical: Plain.on ? 4 : 9),
        onTap: () => open ? openWeekTest(context, exam) : toast(context, s.t('wk_test_when')),
        child: Row(children: [
          Icon(Icons.fact_check_rounded, color: open ? C.mock : C.muted, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('wk_test_t'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.25)),
              const SizedBox(height: 2),
              Text(s.t(open ? 'wk_s_wtest' : 'wk_test_when'), style: small),
            ]),
          ),
          Icon(open ? Icons.chevron_right_rounded : Icons.lock_rounded, color: C.muted, size: open ? 26 : 20),
        ]),
      ),
    );
  }
}

/// साप्ताहिक टेस्ट: इस हफ़्ते जो पढ़ा उसी से। कुछ न पढ़ा हो तो ख़ाली टेस्ट नहीं, साफ़ बात और पढ़ाई का बटन;
/// कम पढ़ा हो तो पहले बता दिया जाता है कि टेस्ट छोटा है और क्यों।
Future<void> openWeekTest(BuildContext context, String exam) async {
  final st = AppScope.read(context);
  final last = Launch.weekUnfinished(st, exam) != null;
  if (!last) {
    final n = st.progress.studiedTopics(exam, st.progress.week).length;
    final made = st.progress.weekTests.containsKey('$exam|${st.progress.week}');
    if (!made && n < StudyBuilder.weekSmallTopics) {
      final go = await showDialog<bool>(
        context: context,
        builder: (c) {
          final s = AppScope.of(c).s;
          return AlertDialog(
            key: const ValueKey('week_small'),
            title: Text(s.t(n == 0 ? 'wk_none_t' : 'wk_small_t')),
            content: Text(n == 0 ? s.t('wk_none_s') : s.f('wk_small_s', {'n': n})),
            actions: [
              GameBtn(key: const ValueKey('week_study'), label: s.t('wk_go_study'), height: 38, expand: false, kind: n == 0 ? GameBtnKind.gold : GameBtnKind.dark, onTap: () => Navigator.pop(c, false)),
              if (n > 0) GameBtn(key: const ValueKey('week_start'), label: s.t('wk_start_small'), height: 38, expand: false, onTap: () => Navigator.pop(c, true)),
            ],
          );
        },
      );
      if (!context.mounted || go == null) return;
      if (!go) return HomeShell.goTab(context, 1);
    }
  }
  await startTest(context, () => Launch.weekTest(st, exam, resumeLast: last), tag: 'week_test');
}

/// मॉक-सूची के नीचे का "+" (सूची के स्क्रॉल से बाहर, इसलिए हमेशा सामने)
class _AddButton extends StatelessWidget {
  const _AddButton({required this.busy, required this.out, required this.onTap, this.note});
  final bool busy, out;
  final String? note;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GameBtn(
          key: const ValueKey('mt_add'),
          height: Plain.h(46),
          label: s.t(busy ? 'pm_making' : (out ? 'pm_out_btn' : 'pm_add')),
          icon: busy ? Icons.hourglass_top_rounded : (out ? Icons.block_rounded : Icons.add_rounded),
          kind: out || busy ? GameBtnKind.dark : GameBtnKind.gold,
          onTap: onTap,
        ),
        if (note != null && !busy) Padding(padding: const EdgeInsets.only(top: 6), child: Text(note!, textAlign: TextAlign.center, style: small)),
      ]),
    );
  }
}

/// हर मॉक का छोटा "PDF" बटन (छूने की जगह 48dp ऊँची)
class _PdfButton extends StatelessWidget {
  const _PdfButton({required this.id, required this.onTap});
  final String id;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'PDF',
        child: OpGesture(
          key: ValueKey('mt_pdf_$id'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            height: Plain.h(48),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: const ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: C.gold, width: 1.2)), color: Duo(0xFF1B2036, 0xFFF4EBD3, 0xFFF3F6FA)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.picture_as_pdf_rounded, size: 16, color: C.gold),
                  const SizedBox(width: 4),
                  Text(AppScope.of(context).s.t('mpdf_btn'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: C.gold, height: 1.1)),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// PDF पन्ना खोलना; ताला वही जो पेपर पर
Future<void> _openPdf(BuildContext context, int index, String exam, String title, String ref, Future<({List<Question> qs, int min, double mark, double neg, String? note})?> Function() load) async {
  if (!PaperAccess.canOpen(index, isPro: ProAccess.paid)) return showPaperLocked(context);
  final st = AppScope.read(context);
  await Navigator.push(
    context,
    page(MockPdfScreen(
      title: title,
      load: () async {
        final d = await load();
        if (d == null) return null;
        final man = await st.repo.manifest(exam);
        final name = (await st.repo.index()).where((e) => e.id == exam).firstOrNull;
        return MockPdfDoc(
          exam: exam,
          examName: st.lang == 'en' ? name?.nameEn ?? exam : name?.nameHi ?? exam,
          title: title,
          ref: ref,
          lang: st.lang,
          questions: d.qs,
          minutes: d.min,
          mark: d.mark,
          neg: d.neg,
          note: d.note,
          subjectName: (x) => man.subject(x)?.name(st.lang) ?? '',
        );
      },
    )),
  );
}

/// परीक्षा शुरू: Pro पेपर पर रिकॉर्डिंग का नियम लगाकर
Future<void> _run(BuildContext context, int index, Future<TestSpec?> Function() spec) async {
  // v0.3.4: Pro पेपर + recordingBlocked → रिकॉर्डिंग रुके/शुरू न हो (अभी switch बंद)
  final block = PaperAccess.blocksRecording(index);
  if (block) {
    RecordingController.blocked = true;
    await RecordingController.instance.stop(reason: 'blocked');
  }
  try {
    if (context.mounted) await startTest(context, spec);
  } finally {
    if (block) RecordingController.blocked = false;
  }
}

String _rules(List<String> r) => r.join('\n• ').replaceFirst('', '• ');

/// एक मॉक/पेपर की पंक्ति: नाम, प्रश्न और समय, मुफ़्त/Pro निशान, सबसे अच्छा नतीजा, PDF
class _MockRow extends StatelessWidget {
  const _MockRow({super.key, required this.id, required this.testRef, required this.index, required this.icon, required this.color, required this.title, required this.sub, required this.onTap, this.onPdf, this.download});
  final String id, testRef, title, sub;

  /// डेटा उतर रहा हो: (कितना, कुल), प्रगति इसी पंक्ति में दिखती है
  final (int, int)? download;
  final int index;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback? onPdf;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final best = st.progress.tests.where((t) => t.ref == testRef).map((t) => t.pct).fold<double?>(null, (a, b) => a == null || b > a ? b : a);
    final free = PaperAccess.alwaysFree(index);
    final short = download == null && sub.length < 30; // छोटी जानकारी निशान के साथ एक ही पंक्ति में, पट्टी पतली
    // दौर 2: पुराना ऊँचा डिब्बा (3–4 पंक्तियाँ + गोल टैग) → साइड-पैनल जैसी पतली एक-रंग पट्टी; टैग तिरछा
    return KitRow(
      icon: icon,
      color: color,
      title: title,
      sub: short ? null : sub,
      subLines: 2,
      onTap: onTap,
      trailing: onPdf == null ? null : _PdfButton(id: id, onTap: onPdf!),
      // Wrap: PDF बटन के बाद जगह कम बचती है; छोटे फ़ोन पर "सबसे अच्छा %" अगली पंक्ति में
      below: download != null ? _DownloadLine(download!) : Wrap(spacing: 6, runSpacing: 3, crossAxisAlignment: WrapCrossAlignment.center, children: [
        if (short) Text(sub, style: ts(12, c: G.muted, h: 1.25)),
        // जहाँ न ताला है न ख़रीद: "मुफ़्त/Pro/ट्रायल" का कोई निशान नहीं
        if (Flavor.shop) free
            ? OpTag(s.t('paper_free'), key: ValueKey('paper_free_$id'), fg: C.greenText, icon: Icons.lock_open_rounded, size: 11.5)
            : OpTag(s.t(PaperAccess.trialAllFree ? 'paper_pro_trial' : 'paper_pro'), key: ValueKey('paper_pro_$id'), fg: C.gold, icon: Icons.workspace_premium_rounded, size: short ? 10.5 : 11.5),
        if (best != null) Text(s.f('mt_done_best', {'p': best.round()}), style: numStyle(12, color: C.mock)),
      ]),
    );
  }
}

/// निदेशक, 25 दिसं: "डेटा उतर रहा है" की पट्टी शुरू वाले बटन को ढक देती थी। अब वही सूचना उसी मॉक की पंक्ति के भीतर।
class _DownloadLine extends StatelessWidget {
  const _DownloadLine(this.p);
  final (int, int) p;
  @override
  Widget build(BuildContext context) {
    final (d, t) = p;
    return Column(key: const ValueKey('mt_download_line'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(AppScope.of(context).s.f('mt_downloading', {'d': d, 't': t}), style: ts(12.5, w: FontWeight.w600, c: C.gold, h: 1.3)),
      const SizedBox(height: 5),
      LinearProgressIndicator(value: t == 0 ? null : d / t, minHeight: 4, color: C.gold, backgroundColor: const Duo(0x33FFFFFF, 0x3314192E, 0x3317212F)),
    ]);
  }
}

/// "+" से बना अभ्यास मॉक
class _MadeTile extends StatelessWidget {
  const _MadeTile({required this.exam, required this.m, required this.shape, required this.index});
  final String exam;
  final MadeMock m;
  final PracticeShape? shape;
  final int index;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final pm = PracticeMocks.of(st);
    final ref = PracticeMocks.refOf(exam, m.n);
    final p = shape;
    final title = s.f('pm_title', {'n': m.n});
    return _MockRow(
      key: ValueKey('mt_made_${m.n}'),
      id: 'made_${m.n}',
      testRef: ref,
      index: index,
      icon: Icons.bolt_rounded,
      color: C.mock,
      title: title,
      sub: s.f('pm_sub', {'n': m.ids.length, 'm': p?.min ?? ''}),
      onPdf: p == null
          ? null
          : () => _openPdf(context, index, exam, title, ref, () async => (qs: await pm.questions(exam, m), min: p.min, mark: p.mark, neg: p.neg, note: [s.t('pm_note'), ?mockRuleNote(exam, s)].join(' '))),
      onTap: () {
        if (!PaperAccess.canOpen(index, isPro: ProAccess.paid)) {
          showPaperLocked(context);
          return;
        }
        infoSheet(
          context,
          title,
          _rules([
            if (p != null) s.f('paper_rule_time', {'m': p.min, 'n': m.ids.length}),
            if (p != null) s.f('paper_rule_marks', {'c': fmtNum(p.mark)}),
            if (p != null) p.neg > 0 ? s.f('paper_rule_neg', {'w': fmtNum(p.neg)}) : s.t('paper_rule_noneg'),
            ?mockRuleNote(exam, s),
            s.t('pm_rule_new'),
            s.t('paper_rule_auto'),
            s.t('pm_note'),
          ]),
          button: s.t('start_paper'),
          onButton: () => _run(context, index, () => pm.spec(exam, m)),
        );
      },
    );
  }
}

/// एक विकल्प-पंक्ति + दबाने पर नीचे खुलने वाली छोटी सूची (अधिकतम ~6 पंक्तियाँ दिखें, आगे स्क्रॉल)
class _DropRow extends StatefulWidget {
  const _DropRow({super.key, required this.icon, required this.color, required this.title, required this.sub, required this.open, required this.onTap, required this.children, this.footer, this.controller, this.note});
  final IconData icon;

  /// सूची के नीचे, स्क्रॉल से बाहर ("+" बटन)
  final Widget? footer;
  final ScrollController? controller;

  /// पूरी सूची की एक सूचना, सूची के ठीक ऊपर
  final String? note;
  final Color color;
  final String title, sub;
  final bool open;
  final VoidCallback onTap;
  final List<Widget> children;

  @override
  State<_DropRow> createState() => _DropRowState();
}

class _DropRowState extends State<_DropRow> {
  final ScrollController _own = ScrollController();

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _DropRow(:icon, :footer, :color, :title, :sub, :open, :onTap, :children, :note) = widget;
    final bar = widget.controller ?? _own;
    return Padding(
      padding: EdgeInsets.only(top: Plain.gap(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Box(
          padding: EdgeInsets.symmetric(horizontal: Plain.on ? 10 : 14, vertical: Plain.on ? 4 : 9),
          onTap: onTap,
          child: Row(children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.25)),
                const SizedBox(height: 2),
                Text(sub, style: small),
              ]),
            ),
            DropArrow(open: open, color: C.muted, size: 28),
          ]),
        ),
        if (open && note != null) Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 0), child: Text(note, style: small.pg)),
        if (open && children.isNotEmpty)
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: math.max(300, MediaQuery.sizeOf(context).height * .58)),
            // सुनहरी पट्टी हमेशा दिखे: नीचे और पेपर हैं, यह साफ़ रहे
            child: RawScrollbar(
              controller: bar,
              thumbVisibility: true,
              thumbColor: G.gold2,
              thickness: 4,
              minThumbLength: 36,
              child: ListView.separated(
                controller: bar,
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(0, 8, 9, 0),
                itemCount: children.length,
                separatorBuilder: (_, _) => const SizedBox(height: 2),
                itemBuilder: (_, i) => children[i],
              ),
            ),
          ),
        if (open) ?footer,
      ]),
    );
  }
}

/// पहले खोला हुआ ऑनलाइन पेपर (build 25 तक): रिकॉर्ड और दोबारा देने के लिए बना रहता है, डेटा इंटरनेट से
class _GenTile extends StatelessWidget {
  const _GenTile({required this.exam, required this.series, required this.n, required this.index});
  final String exam;
  final PgSeries series;
  final int n, index;

  /// अभी कौन-सा मॉक उतर रहा है और कितना (एक समय में एक ही मॉक खुलता है)
  static final ValueNotifier<(String, int, int)?> _dl = ValueNotifier(null);
  String get _ref => pgRef(series.gen, n);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(valueListenable: _dl, builder: (context, dl, _) => _row(context, dl != null && dl.$1 == _ref ? (dl.$2, dl.$3) : null));

  Widget _row(BuildContext context, (int, int)? download) {
    final st = AppScope.of(context);
    return _MockRow(
      download: download,
      key: ValueKey('mt_paper_$n'),
      id: 'online_$n',
      testRef: _ref,
      index: index,
      icon: Icons.cloud_download_outlined,
      color: C.mock,
      title: st.s.f('pm_online', {'n': n}),
      sub: st.s.t('mt_rule_basis'),
      onTap: () => _start(context, st),
    );
  }

  void _start(BuildContext context, AppState st) {
    final s = st.s;
    if (!PaperAccess.canOpen(index, isPro: ProAccess.paid)) {
      showPaperLocked(context);
      return;
    }
    final svc = PapergenService.of(st);
    infoSheet(
      context,
      '${series.title(st.lang)} · ${s.f('mt_paper', {'n': n})}',
      [s.t('mt_rule_basis'), s.t('paper_rule_auto')].join('\n• ').replaceFirst('', '• '),
      button: s.t('start_paper'),
      onButton: () {
        _run(context, index, () async {
          try {
            return await svc.specFor(exam, n, onProgress: (d, t) {
              if (t > 0 && d < t) _dl.value = (_ref, d, t);
            });
          } finally {
            _dl.value = null;
          }
        });
      },
    );
  }
}

class _PaperTile extends StatelessWidget {
  const _PaperTile({required this.exam, required this.m, required this.indexInType});
  final String exam;
  final MockMeta m;

  /// उसी प्रकार (PRAHAR / PYQ) की सूची में स्थान — पहले 3 हमेशा मुफ़्त (PaperAccess)
  final int indexInType;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    // सेना के नमूना और याद वाले पेपर: एक ही सूचना हर पंक्ति में कटकर दोहराती थी; अब सूची के ऊपर एक बार पूरी
    final oneNote = m.isSample || sampleExams.contains(exam);
    final meta = [
      s.f('paper_meta', {'n': m.n, 'm': m.durationMin}),
      if (m.dropped > 0 && !oneNote) m.dropped == 1 ? s.t('paper_dropped_1') : s.f('paper_dropped', {'n': m.dropped}),
      if (!oneNote) ?m.note(st.lang),
    ].join(' · ');
    return _MockRow(
      id: m.id,
      testRef: m.id,
      index: indexInType,
      icon: m.isPyq ? Icons.history_edu_rounded : Icons.bolt_rounded,
      color: m.isPyq ? C.blue : C.mock,
      // परीक्षा का नाम और "याद पर" सूची के सिर और सूचना में लिखा है
      title: oneNote ? m.title(st.lang).replaceAll(RegExp(r'^(अग्निवीर|Agniveer) GD | \((याद पर|memory-based)\)$'), '') : m.title(st.lang),
      sub: meta,
      onTap: () => _start(context),
      onPdf: () => _openPdf(context, indexInType, exam, m.title(st.lang), m.id, () async {
        final mk = await st.repo.mock(exam, m.id);
        return mk == null ? null : (qs: mk.questions, min: m.durationMin, mark: m.marking.correct, neg: m.marking.wrong, note: m.note(st.lang));
      }),
    );
  }

  void _start(BuildContext context) {
    final st = AppScope.read(context);
    final s = st.s;
    if (!PaperAccess.canOpen(indexInType, isPro: ProAccess.paid)) {
      showPaperLocked(context);
      return;
    }
    final neg = m.marking.wrong;
    infoSheet(
      context,
      m.title(st.lang),
      _rules([
        s.f('paper_rule_time', {'m': m.durationMin, 'n': m.n}),
        s.f('paper_rule_marks', {'c': fmtNum(m.marking.correct)}),
        neg > 0 ? s.f('paper_rule_neg', {'w': fmtNum(neg)}) : s.t('paper_rule_noneg'),
        s.t(m.marking.basis == 'mock_file' ? 'paper_basis_mock' : 'paper_basis_info'),
        s.t('paper_rule_auto'),
        if (m.note(st.lang) != null) m.note(st.lang)!,
      ]),
      button: s.t('start_paper'),
      onButton: () => _run(context, indexInType, () => Launch.mock(st, exam, m)),
    );
  }
}

/// पेपर Pro में (switch बंद होने के बाद): "Pro में खोलें / रिचार्ज करें" — अभी भुगतान नहीं, सिर्फ़ जानकारी
Future<void> showPaperLocked(BuildContext context) {
  final s = AppScope.read(context).s;
  // खंड H: Direct APK में ताले चालू → सीधे वही एक ताले-पन्ना (योजना · UPI · कोड)
  if (ProAccess.enforced) return ensurePremium(context, what: (_) => s.t('paper_locked_t'));
  return infoSheet(context, s.t('paper_locked_t'), s.f('paper_locked_b', {'n': PaperAccess.freePerType}), button: s.t('paper_locked_btn'), onButton: () {});
}
