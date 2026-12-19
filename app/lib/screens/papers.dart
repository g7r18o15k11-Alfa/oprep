import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../widgets/common.dart';
import '../engine/paper_access.dart';
import '../core/recorder.dart';
import 'arcade.dart' show ArcadeHostRules;
import 'launchers.dart';
import 'test_runner.dart';

/// पूरे पेपर: PRAHAR मॉक + PYQ (परीक्षा-मोड: उलटी गिनती, अपने-आप जमा, negative marking)
class PapersScreen extends StatelessWidget {
  const PapersScreen({super.key, required this.exam});
  final String exam;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('full_papers'))),
      body: FutureBuilder<List<MockMeta>>(
        future: st.repo.mocks(exam),
        builder: (context, snap) {
          if (!snap.hasData) return const Loading();
          final all = snap.data!;
          final prahar = all.where((m) => !m.isPyq).toList();
          final pyq = all.where((m) => m.isPyq).toList();
          return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
            InfoBox(child: Text(s.t('papers_help'), style: small)),
            if (prahar.isNotEmpty) ...[
              SectionTitle(s.t('prahar_mocks'), trailing: Text('${prahar.length}', style: numStyle(14, color: C.muted))),
              for (final (i, m) in prahar.indexed) ...[_PaperTile(exam: exam, m: m, indexInType: i), const SizedBox(height: 8)],
            ],
            if (pyq.isNotEmpty) ...[
              SectionTitle(s.t('pyq_papers'), trailing: Text('${pyq.length}', style: numStyle(14, color: C.muted))),
              for (final (i, m) in pyq.indexed) ...[_PaperTile(exam: exam, m: m, indexInType: i), const SizedBox(height: 8)],
            ],
          ]);
        },
      ),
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
    return Box(
      padding: const EdgeInsets.all(14),
      onTap: () => _start(context),
      child: Row(children: [
        Icon(m.isPyq ? Icons.history_edu_rounded : Icons.bolt_rounded, color: m.isPyq ? C.blue : C.mock),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.title(st.lang), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.3)),
            const SizedBox(height: 2),
            Text(s.f('paper_meta', {'n': m.n, 'm': m.durationMin}), style: small),
            if (m.dropped > 0) Text(m.dropped == 1 ? s.t('paper_dropped_1') : s.f('paper_dropped', {'n': m.dropped}), style: tiny),
            const SizedBox(height: 4),
            PaperAccess.alwaysFree(indexInType)
                ? Tag(s.t('paper_free'), key: ValueKey('paper_free_${m.id}'), color: C.greenText, bg: C.greenBg, icon: Icons.lock_open_rounded)
                : Tag(s.t(PaperAccess.trialAllFree ? 'paper_pro_trial' : 'paper_pro'), key: ValueKey('paper_pro_${m.id}'), color: C.gold, bg: C.tint(C.gold, .14), icon: Icons.workspace_premium_rounded),
            if (m.note(st.lang) != null) ...[
              const SizedBox(height: 4),
              Tag(m.note(st.lang)!, color: C.orange, bg: C.orangeBg, icon: Icons.info_outline_rounded),
            ],
          ]),
        ),
        if (best != null) Text('${best.round()}%', style: numStyle(14, color: C.mock)),
        const SizedBox(width: 4),
        const Icon(Icons.chevron_right_rounded, color: C.muted),
      ]),
    );
  }

  void _start(BuildContext context) {
    final st = AppScope.read(context);
    final s = st.s;
    if (!PaperAccess.canOpen(indexInType, isPro: ArcadeHostRules.isPro)) {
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
  return infoSheet(context, s.t('paper_locked_t'), s.f('paper_locked_b', {'n': PaperAccess.freePerType}), button: s.t('paper_locked_btn'), onButton: () {});
}
