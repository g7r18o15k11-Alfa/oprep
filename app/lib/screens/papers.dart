import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/page_kit.dart';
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
          return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 24), children: [
            KitNote(s.t('papers_help'), icon: Icons.timer_outlined),
            if (prahar.isNotEmpty) ...[
              KitHead(s.t('prahar_mocks'), color: C.mock, trailing: Text('${prahar.length}', style: numStyle(13, color: C.muted))),
              for (final (i, m) in prahar.indexed) _PaperTile(exam: exam, m: m, indexInType: i),
            ],
            if (pyq.isNotEmpty) ...[
              KitHead(s.t('pyq_papers'), color: C.blue, trailing: Text('${pyq.length}', style: numStyle(13, color: C.muted))),
              for (final (i, m) in pyq.indexed) _PaperTile(exam: exam, m: m, indexInType: i),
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
