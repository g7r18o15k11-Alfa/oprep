// "सूचनाएँ चालू करें" और "ऐप बंद न हो" की याद (नियम: core/study_nudge.dart)। साझा ध्यान-popup (attention_popup.dart) से।
import 'package:material_ui/material_ui.dart';

import '../core/study_nudge.dart';
import 'attention_popup.dart';
import 'common.dart';
import 'gfx/game.dart';

AttentionItem studyNudgeItem(StudyNudge n, NudgeKind k) {
  final s = n.st.s;
  final notify = k == NudgeKind.notify;
  final id = notify ? 'nud_nt' : 'nud_bt';
  return AttentionItem(
    id: id,
    priority: 1,
    accent: G.gold2,
    leading: HexIcon(notify ? Icons.notifications_active_rounded : Icons.battery_saver_rounded, color: G.gold2, size: 52),
    title: s.t('${id}_t'),
    body: s.t('${id}_b'),
    primaryLabel: s.t('${id}_yes'),
    primaryIcon: notify ? Icons.notifications_active_rounded : Icons.settings_rounded,
    onPrimary: (_) => notify ? n.allowNotifications() : StudyNudge.port.openSettings('app'),
    secondaryLabel: s.t('nt_ask_later'),
    onSecondary: (_) {},
    closeTooltip: s.t('close'),
  );
}

/// याद बनती हो तो दिखाए; true = दिखाई गई
Future<bool> showStudyNudge(StudyNudge n, {AttentionQueue? queue}) async {
  final k = await n.next();
  if (k == null) return false;
  n.markShown(k);
  (queue ?? AttentionQueue.instance).show(studyNudgeItem(n, k));
  return true;
}
