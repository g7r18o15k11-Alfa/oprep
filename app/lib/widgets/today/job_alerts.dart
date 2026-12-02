// v0.3.6 नई भर्ती का ध्यान-popup (निदेशक, 1 दिसंबर 2026): "आज" से नौकरी हटी, तो हर नई भर्ती जिसके आप योग्य हैं
// (पढ़ाई/आयु से — openJobsFor) ऐप खुलते ही एक बार popup में; अंतिम तिथि ≤3 दिन रह जाए तो एक बार और।
// साझा component widgets/attention_popup.dart (एक समय पर एक; लाइव मैच/onboarding में नहीं — AttentionHost तय करता है)।
// पहली बार (इस version पर) पहले से खुली भर्तियाँ "देखी हुई" मानी जाती हैं — एक साथ 6 popup न आएँ; उनमें से जिनकी
// अंतिम तिथि पास है, वे popup में आती हैं। बाकी सब मेनू → "नौकरी और फ़िज़िकल" में (गिनती के बिल्ले के साथ)।
import 'package:material_ui/material_ui.dart';

import '../../content/feeds.dart';
import '../../core/app_state.dart';
import '../../screens/current_affairs.dart' show fmtD;
import '../../screens/jobs.dart';
import '../attention_popup.dart';
import '../common.dart';

class JobAlerts {
  static const storeKey = 'oprep_job_alerts_v1';

  /// "बस N दिन बचे" वाला दूसरा popup
  static const soonDays = 3;

  /// दोस्तों के न्योतों (10–30) से नीचे
  static const priority = 5;

  /// खुली, योग्य भर्तियाँ देखकर popup कतार में डालें। एक ही भर्ती पर "नई" एक बार, "जल्द बंद" एक बार।
  static void check(AppState st, {AttentionQueue? queue}) {
    if (!st.onboarded) return;
    final q = queue ?? AttentionQueue.instance;
    final open = openJobsFor(st);
    final m = st.store.read(storeKey);
    final seenNew = {...((m?['new'] as List?) ?? const []).cast<String>()};
    final seenSoon = {...((m?['soon'] as List?) ?? const []).cast<String>()};
    final first = m == null;
    var changed = first;
    for (final (j, _) in open) {
      final left = j.daysLeft(st.now);
      final soon = left != null && left <= soonDays;
      if (!seenNew.contains(j.id)) {
        seenNew.add(j.id);
        changed = true;
        if (!first || soon) {
          if (soon) seenSoon.add(j.id);
          q.show(_item(st, j, soon: soon));
        }
      } else if (soon && !seenSoon.contains(j.id)) {
        seenSoon.add(j.id);
        changed = true;
        q.show(_item(st, j, soon: true));
      }
    }
    if (changed) st.store.write(storeKey, {'new': seenNew.toList(), 'soon': seenSoon.toList()});
  }

  static AttentionItem _item(AppState st, Job j, {required bool soon}) {
    final s = st.s;
    final left = j.daysLeft(st.now) ?? 0;
    return AttentionItem(
      id: 'job:${j.id}',
      priority: priority,
      accent: C.jobs,
      leading: const HexIcon(Icons.work_rounded, color: C.jobs, size: 52),
      title: soon ? (left == 0 ? s.t('ja_soon_today') : s.f('ja_soon_n', {'n': left})) : s.t('ja_new'),
      body: '${j.title}\n${j.org}',
      details: [
        if (j.lastDate != null) Text(s.f('ja_last', {'d': fmtD(j.lastDate!)}), style: ts(13.5, w: FontWeight.w700, c: soon ? C.redText : C.text)),
        Text(s.t('ja_fit'), style: ts(12.5, c: C.muted, h: 1.3)),
      ],
      primaryLabel: s.t('ja_open'),
      primaryIcon: Icons.open_in_new_rounded,
      onPrimary: (c) => Navigator.push(c, page(JobDetailScreen(job: j))),
      linkLabel: s.t('ja_all'),
      onLink: (c) => Navigator.push(c, page(const JobsScreen())),
      closeTooltip: s.t('close'),
    );
  }
}
