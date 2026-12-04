import 'package:material_ui/material_ui.dart';

import '../widgets/common.dart';
import '../cloud/live_service.dart';
import 'challenges.dart';
import 'cloud_ui.dart';
import 'coinloot.dart';
import 'qa.dart';
import 'shell.dart' show TabHeader;

/// समुदाय (ऊपर से नीचे): खाता/"अभी पढ़ रहे" → छोटा लीडरबोर्ड → दोस्त → दोस्तों के साथ खेलें → स्टडी ग्रुप → Coin Loot → सवाल-जवाब।
/// हर कार्ड पर करने वाला काम (क्रिया) + एक पंक्ति "यह क्या है, क्यों छुएँ"। कोई नक़ली पोस्ट/छात्र/गिनती नहीं।
class CommunityTab extends StatelessWidget {
  const CommunityTab({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final signed = st.cloud.signedIn;
    Widget tile(Key key, IconData icon, Color color, String t, String b, void Function() open, {int badge = 0}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Glass(
            key: key,
            accent: signed ? color.withValues(alpha: .55) : null,
            fill: signed ? C.tint(color, .08) : null,
            padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
            onTap: signed ? open : () => googleLogin(context),
            child: Row(children: [
              Badge(
                  isLabelVisible: badge > 0,
                  label: Text('$badge'),
                  backgroundColor: C.mock,
                  child: HexIcon(icon, color: signed ? color : C.faint, size: 44)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t(t), style: h3),
                  const SizedBox(height: 2),
                  Text(s.f(b, {'n': badge}), style: small),
                  if (!signed) ...[
                    const SizedBox(height: 4),
                    Row(children: [
                      const Icon(Icons.lock_outline_rounded, size: 14, color: C.yellowText),
                      const SizedBox(width: 4),
                      Flexible(child: Text(s.t('cl_needs_login'), style: const TextStyle(fontSize: 12, color: C.yellowText, fontWeight: FontWeight.w700))),
                    ]),
                  ],
                ]),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, color: signed ? color : C.muted),
            ]),
          ),
        );
    // v0.3.6 (ux_simplify/PLAN.md §4): लीडरबोर्ड छोटा (पूरा पोडियम "पूरा बोर्ड" में) · क्रम: दोस्त → दोस्तों के साथ खेलें →
    // ग्रुप → Coin Loot → सवाल-जवाब · Telegram मेनू के "मदद और ALFA" में (वही link)।
    return ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: [
      TabHeader(title: s.t('comm_title'), sub: s.t('comm_sub'), voiceId: 'community'),
      const SizedBox(height: 10),
      if (!signed) ...[const AccountCard(), const SizedBox(height: 12)] else const StudyingNowChip(),
      const LeaderboardCard(compact: true),
      const SizedBox(height: 12),
      tile(const ValueKey('cm_friends'), Icons.people_alt_rounded, C.notes, 'cm_friends_t', 'cm_friends_s', () => Navigator.push(context, page(const FriendsScreen()))),
      // v0.3.6 दोस्तों के साथ खेलें (अलग पन्ना) — गिनती का बिल्ला
      ListenableBuilder(
        listenable: LiveService.of(st.cloud),
        builder: (c, _) => tile(const ValueKey('cm_challenges'), Icons.sports_kabaddi_rounded, C.mock, 'cm_ch_t',
            signed && LiveService.of(st.cloud).badge > 0 ? 'cm_ch_s_n' : 'cm_ch_s', () => openChallenges(context),
            badge: signed ? LiveService.of(st.cloud).badge : 0),
      ),
      tile(const ValueKey('cm_groups'), Icons.groups_rounded, C.ol, 'cm_groups_t', 'cm_groups_s', () => Navigator.push(context, page(const GroupsScreen()))),
      tile(const ValueKey('cm_loot'), Icons.bolt_rounded, C.gold, 'cm_loot_t', 'cm_loot_s', () => openCoinLoot(context)),
      tile(const ValueKey('cm_qa'), Icons.question_answer_rounded, C.physical, 'cm_qa_t', 'cm_qa_s', () => openQa(context)),
      const SizedBox(height: 4),
      InfoBox(child: Text(s.t('cm_real'), style: tiny, textAlign: TextAlign.center)),
    ]);
  }
}
