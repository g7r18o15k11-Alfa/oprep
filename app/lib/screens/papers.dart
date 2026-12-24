import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/app_state.dart' show AppState;
import '../widgets/gfx/game.dart';
import '../widgets/page_kit.dart';
import '../engine/paper_access.dart';
import '../engine/papergen/pg_service.dart';
import '../core/recorder.dart';
import '../widgets/common.dart';
import '../widgets/premium_gate.dart' show ProAccess, ensurePremium;
import 'launchers.dart';
import 'test_runner.dart';

/// पूरे पेपर — सिर्फ़ दो विकल्प (निदेशक, 20 दिसं):
///  1. "प्रहार <परीक्षा> मॉक टेस्ट" ▾ — पेपर 1, 2, 3… (असीमित, प्रश्न-पत्र जनरेटर से, ज़रूरत पर बनते हैं)
///  2. "पिछले वर्षों के पेपर (PYQ)" ▾ — असली पुराने पेपर
/// चुनने के बाद की विंडो (नियम-शीट → परीक्षा-मोड → नतीजा) पहले जैसी। रिकॉर्ड TestRecord में (ref `pg:<परीक्षा>:<N>`); PDF नहीं।
class PapersScreen extends StatefulWidget {
  const PapersScreen({super.key, required this.exam});
  final String exam;

  @override
  State<PapersScreen> createState() => _PapersScreenState();
}

class _PapersScreenState extends State<PapersScreen> {
  bool _mockOpen = false, _pyqOpen = false;
  int _extra = 0;

  @override
  void initState() {
    super.initState();
    AppScope.read(context).guru.touchFeature('papergen');
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final exam = widget.exam;
    return Scaffold(
      appBar: GoldTitleBar(title: s.t('full_papers')),
      // दौर 2 (जाँच-रिपोर्ट #2): पहले `!hasData → Loading()` बिना त्रुटि-शाखा — सामग्री न खुले तो अनंत चक्र। अब AsyncBody:
      // लोडिंग / त्रुटि + "दोबारा कोशिश" / ख़ाली ("इस परीक्षा के पेपर अभी नहीं")
      body: AsyncBody<List<MockMeta>>(
        id: 'papers',
        load: () => st.repo.mocks(exam),
        isEmpty: (all) => all.isEmpty,
        emptyText: s.t('pz_papers_empty'),
        emptyIcon: Icons.description_outlined,
        builder: (context, all) {
          final prahar = all.where((m) => !m.isPyq).toList();
          final pyq = all.where((m) => m.isPyq).toList();
          final series = pgSeriesFor(exam);
          return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
            InfoBox(child: Text(s.t('mt_help'), style: small)),
            if (series != null)
              _DropRow(
                key: const ValueKey('mt_mock_row'),
                icon: Icons.bolt_rounded,
                color: C.mock,
                title: series.title(st.lang),
                sub: s.t('mt_sub_mock'),
                open: _mockOpen,
                onTap: () => setState(() => _mockOpen = !_mockOpen),
                children: [
                  for (var n = 1; n <= PapergenService.of(st).listLength(series.gen, extra: _extra); n++) _GenTile(exam: exam, series: series, n: n),
                  _MoreTile(onTap: () => setState(() => _extra += 5)),
                ],
              )
            else if (prahar.isNotEmpty)
              // जिस परीक्षा का पैटर्न जनरेटर में अभी नहीं (अग्निवीर): ऐप के प्रश्नों से बने अभ्यास मॉक (tools/content_pack/agniveer_practice.py), सीमित सूची
              _DropRow(
                key: const ValueKey('mt_mock_row'),
                icon: Icons.bolt_rounded,
                color: C.mock,
                title: s.t('practice_mocks'),
                sub: s.f('practice_mocks_sub', {'n': prahar.length}),
                open: _mockOpen,
                onTap: () => setState(() => _mockOpen = !_mockOpen),
                children: [for (final (i, m) in prahar.indexed) _PaperTile(exam: exam, m: m, indexInType: i)],
              ),
            if (series == null && prahar.isEmpty && pyq.isEmpty)
              Padding(padding: const EdgeInsets.only(top: 14), child: Text(s.t('mt_soon'), style: small)),
            if (pyq.isNotEmpty)
              _DropRow(
                key: const ValueKey('mt_pyq_row'),
                icon: Icons.history_edu_rounded,
                color: C.blue,
                title: s.t('pyq_papers'),
                sub: s.f('mt_sub_pyq', {'n': pyq.length}),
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

/// एक विकल्प-पंक्ति + दबाने पर नीचे खुलने वाली छोटी सूची (अधिकतम ~6 पंक्तियाँ दिखें, आगे स्क्रॉल)
class _DropRow extends StatelessWidget {
  const _DropRow({super.key, required this.icon, required this.color, required this.title, required this.sub, required this.open, required this.onTap, required this.children});
  final IconData icon;
  final Color color;
  final String title, sub;
  final bool open;
  final VoidCallback onTap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Box(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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
        if (open)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 360),
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.only(top: 8),
              itemCount: children.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (_, i) => children[i],
            ),
          ),
      ]),
    );
  }
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Box(
      key: const ValueKey('mt_more'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      onTap: onTap,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.add_rounded, color: C.muted, size: 20),
        const SizedBox(width: 6),
        Text(s.t('mt_mock_more'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: C.muted)),
      ]),
    );
  }
}

/// "पेपर N" — जनरेटर वाला मॉक (अनंत सूची की एक पंक्ति)
class _GenTile extends StatelessWidget {
  const _GenTile({required this.exam, required this.series, required this.n});
  final String exam;
  final PgSeries series;
  final int n;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final ref = pgRef(series.gen, n);
    final best = st.progress.tests.where((t) => t.ref == ref).map((t) => t.pct).fold<double?>(null, (a, b) => a == null || b > a ? b : a);
    return Box(
      key: ValueKey('mt_paper_$n'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      onTap: () => _start(context, st),
      child: Row(children: [
        Expanded(child: Text(s.f('mt_paper', {'n': n}), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700))),
        // छोटा चिह्न (सूची कम-शब्द रहे): हरा खुला ताला = हमेशा मुफ़्त; सुनहरा = Pro (ट्रायल में खुला)
        if (PaperAccess.alwaysFree(n - 1))
          Icon(Icons.lock_open_rounded, key: ValueKey('mt_free_$n'), size: 18, color: C.greenText)
        else
          Icon(Icons.workspace_premium_rounded, key: ValueKey('mt_pro_$n'), size: 18, color: C.gold),
        const SizedBox(width: 10),
        if (best != null)
          Text(s.f('mt_done_best', {'p': best.round()}), style: numStyle(13, color: C.mock))
        else
          Text(s.t('mt_new'), style: small),
        const SizedBox(width: 4),
        const Icon(Icons.chevron_right_rounded, color: C.muted),
      ]),
    );
  }

  void _start(BuildContext context, AppState st) {
    final s = st.s;
    if (!PaperAccess.canOpen(n - 1, isPro: ProAccess.paid)) {
      showPaperLocked(context);
      return;
    }
    final svc = PapergenService.of(st);
    infoSheet(
      context,
      '${series.title(st.lang)} · ${s.f('mt_paper', {'n': n})}',
      [s.t('mt_rule_basis'), s.t('paper_rule_auto')].join('\n• ').replaceFirst('', '• '),
      button: s.t('start_paper'),
      onButton: () async {
        final block = PaperAccess.blocksRecording(n - 1);
        if (block) {
          RecordingController.blocked = true;
          await RecordingController.instance.stop(reason: 'blocked');
        }
        if (!context.mounted) return;
        final messenger = ScaffoldMessenger.maybeOf(context);
        try {
          if (context.mounted) {
            await startTest(context, () async {
              try {
                return await svc.specFor(exam, n, onProgress: (d, t) {
                  if (t > 0 && d < t) {
                    messenger?.hideCurrentSnackBar();
                    messenger?.showSnackBar(SnackBar(duration: const Duration(minutes: 2), content: Text(s.f('mt_downloading', {'d': d, 't': t}))));
                  }
                });
              } finally {
                messenger?.hideCurrentSnackBar();
              }
            });
          }
        } finally {
          if (block) RecordingController.blocked = false;
        }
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
    final best = st.progress.tests.where((t) => t.ref == m.id).map((t) => t.pct).fold<double?>(null, (a, b) => a == null || b > a ? b : a);
    final free = PaperAccess.alwaysFree(indexInType);
    final meta = [
      s.f('paper_meta', {'n': m.n, 'm': m.durationMin}),
      if (m.dropped > 0) m.dropped == 1 ? s.t('paper_dropped_1') : s.f('paper_dropped', {'n': m.dropped}),
      ?m.note(st.lang),
    ].join(' · ');
    // दौर 2: पुराना ऊँचा डिब्बा (3–4 पंक्तियाँ + गोल टैग) → साइड-पैनल जैसी पतली एक-रंग पट्टी; टैग दाएँ, तिरछा
    return KitRow(
      icon: m.isPyq ? Icons.history_edu_rounded : Icons.bolt_rounded,
      color: m.isPyq ? C.blue : C.mock,
      title: m.title(st.lang),
      sub: meta,
      subLines: 2,
      onTap: () => _start(context),
      trailing: best == null ? null : Text('${best.round()}%', style: numStyle(13, color: C.mock)),
      below: Align(
        alignment: Alignment.centerLeft,
        child: free
            ? OpTag(s.t('paper_free'), key: ValueKey('paper_free_${m.id}'), fg: C.greenText, icon: Icons.lock_open_rounded, size: 11.5)
            : OpTag(s.t(PaperAccess.trialAllFree ? 'paper_pro_trial' : 'paper_pro'), key: ValueKey('paper_pro_${m.id}'), fg: C.gold, icon: Icons.workspace_premium_rounded, size: 11.5),
      ),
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
      [
        s.f('paper_rule_time', {'m': m.durationMin, 'n': m.n}),
        s.f('paper_rule_marks', {'c': fmtNum(m.marking.correct)}),
        neg > 0 ? s.f('paper_rule_neg', {'w': fmtNum(neg)}) : s.t('paper_rule_noneg'),
        s.t(m.marking.basis == 'mock_file' ? 'paper_basis_mock' : 'paper_basis_info'),
        s.t('paper_rule_auto'),
        if (m.note(st.lang) != null) m.note(st.lang)!,
      ].join('\n• ').replaceFirst('', '• '),
      button: s.t('start_paper'),
      onButton: () async {
        // v0.3.4: Pro पेपर + recordingBlocked → रिकॉर्डिंग रुके/शुरू न हो (अभी switch बंद)
        final block = PaperAccess.blocksRecording(indexInType);
        if (block) {
          RecordingController.blocked = true;
          await RecordingController.instance.stop(reason: 'blocked');
        }
        try {
          if (context.mounted) await startTest(context, () => Launch.mock(st, exam, m));
        } finally {
          if (block) RecordingController.blocked = false;
        }
      },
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
