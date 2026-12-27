// AI टीचर के जवाब की शिकायत (Play की "AI से बनी सामग्री" नीति: ऐप छोड़े बिना, सीधे डेवलपर तक)।
// Firestore reports/{id}: kind 'ai', target 'ai_teacher', text = पूछा गया + AI का जवाब (≤ 500 अक्षर), why = कारण।
import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'community_ui.dart';
import 'gfx/ds.dart';
import 'gfx/game.dart';

const aiReportReasons = ['bad', 'wrong', 'unsafe', 'other'];

/// सबूत का पाठ: पूछे गए का शुरू और AI के जवाब का अंत (शिकायत ज़्यादातर ताज़ा टुकड़े पर होती है)
String aiReportText(String ask, String answer) {
  String one(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();
  final q = one(ask), a = one(answer);
  return 'Q: ${q.length > 150 ? q.substring(0, 150) : q}\nAI: ${a.length > 330 ? a.substring(a.length - 330) : a}';
}

Future<void> reportAiAnswer(BuildContext context, {required String ask, required String answer, String? id}) async {
  final why = await showCommSheet<String>(context, builder: (c) {
    final s = AppScope.of(c).s;
    String? pick;
    return StatefulBuilder(
      builder: (c, set) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CommSheetTitle(s.t('air_t'), icon: Icons.flag_rounded, color: G.red),
            CommSection(s.t('air_why'), color: G.orange),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final r in aiReportReasons) CommPick(key: ValueKey('air_$r'), label: s.t('air_$r'), selected: pick == r, color: G.orange, onTap: () => set(() => pick = r)),
            ]),
            const SizedBox(height: 8),
            CommHint(s.t('air_proof'), icon: Icons.verified_user_rounded, color: G.muted),
            const SizedBox(height: 4),
            GameBtn(key: const ValueKey('air_send'), label: s.t('rb_send'), icon: Icons.flag_rounded, kind: GameBtnKind.danger, height: 42, onTap: pick == null ? null : () => Navigator.pop(c, pick)),
          ]),
        ),
      ),
    );
  });
  if (why == null || !context.mounted) return;
  final st = AppScope.read(context);
  // Firestore की सीमा: mid ≤ 64 अक्षर
  final ok = await st.cloud.report(kind: 'ai', target: 'ai_teacher', mid: id == null || id.length > 64 ? null : id, text: aiReportText(ask, answer), why: why);
  if (context.mounted) toast(context, st.s.t(ok ? 'air_ok' : 'air_fail'));
}

/// जवाब के नीचे की छोटी पंक्ति
Widget aiReportLink(BuildContext context, VoidCallback onTap) => Align(
      alignment: Alignment.centerLeft,
      child: LinkBtn(AppScope.of(context).s.t('air_link'), key: const ValueKey('air_link'), color: G.muted, icon: Icons.outlined_flag_rounded, chevron: false, onPressed: onTap),
    );
