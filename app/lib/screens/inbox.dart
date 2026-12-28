// v0.3.7 घंटी 🔔 (हर टैब के हेडर में, "आज" में भी): लाल गिनती; छूने पर ऊपर से खुलती सूची (आम ऐप जैसी) — हर पंक्ति
// छूकर सीधे सही पन्ना, पढ़ी हुई हो जाती है; "सब पढ़ लिया"। डेटा: cloud/inbox_service.dart।
// यहीं: सूचना/घंटी/पत्ते से "कहाँ जाना है" (openInboxTarget) — एक ही रास्ता, ताकि हर जगह एक जैसा खुले।
import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show ChamferShape;

import '../cloud/inbox_service.dart';
import '../cloud/mod_service.dart';
import '../cloud/qa_logic.dart' show qaAgo;
import '../cloud/qa_service.dart';
import '../cloud/together_service.dart';
import '../widgets/common.dart';
import 'challenges.dart' show openChallenges;
import 'cloud_ui.dart' show GroupChatScreen;
import 'coinloot.dart' show CoinLootScreen, joinLootDirect, openCoinLoot;
import 'friends.dart' show FriendsScreen, acceptTogether;
import 'mod_reports.dart' show ModReportsScreen;
import 'qa.dart' show QaQuestionScreen, QaScreen;

const _kindIcon = {
  InboxKind.friend: (Icons.person_add_alt_1_rounded, C.notes),
  InboxKind.live: (Icons.sports_kabaddi_rounded, C.mock),
  InboxKind.loot: (Icons.bolt_rounded, C.gold),
  InboxKind.together: (Icons.menu_book_rounded, C.ol),
  InboxKind.group: (Icons.forum_rounded, C.ol),
  InboxKind.qa: (Icons.question_answer_rounded, C.physical),
  InboxKind.report: (Icons.flag_rounded, C.hard),
  InboxKind.remind: (Icons.alarm_rounded, C.mcq),
};

(IconData, Color) inboxLook(InboxKind k) => _kindIcon[k]!;

/// हेडर की घंटी (48 dp), लाल गिनती
class NotifyBell extends StatelessWidget {
  const NotifyBell({super.key, this.size = 40});
  final double size;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final inbox = InboxService.of(st);
    return ListenableBuilder(
      listenable: inbox,
      builder: (context, _) {
        final n = inbox.unread;
        final label = n == 0 ? s.t('s7_bell') : s.f('s7_bell_n', {'n': n});
        return Tooltip(
          message: label,
          child: Semantics(
            button: true,
            label: label,
            excludeSemantics: true,
            child: InkWell(
              key: const ValueKey('notify_bell'),
              customBorder: const ChamferShape(cut: 8),
              onTap: () => showInbox(context),
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: 44, minHeight: Plain.h(48)),
                child: Center(
                  child: Badge(
                    isLabelVisible: n > 0,
                    backgroundColor: C.red,
                    textColor: Colors.white,
                    label: Text(n > 9 ? '9+' : '$n', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11)),
                    offset: const Offset(2, -2),
                    child: Container(
                      width: size,
                      height: size,
                      // समीक्षा 12 🟠8(घ): गोला नहीं — कटे-कोने वाला चौकोर
                      decoration: ShapeDecoration(
                        color: n > 0 ? C.tint(C.gold, .22) : const Duo(0xFF151C2A, 0xFFFFFDF6, 0xFFFFFFFF),
                        shape: ChamferShape(cut: size * .24, side: BorderSide(color: n > 0 ? C.gold : C.line)),
                      ),
                      child: Icon(n > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, color: n > 0 ? C.gold : C.text, size: Plain.on ? 18 : 22),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// ऊपर से खुलती सूचना-सूची
Future<void> showInbox(BuildContext context) => showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: AppScope.read(context).s.t('close'),
      barrierColor: const Color(0x99000000),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (c, a1, a2) => const InboxPanel(),
      transitionBuilder: (c, a, _, child) => SlideTransition(
        position: Tween(begin: const Offset(0, -.15), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
        child: FadeTransition(opacity: a, child: child),
      ),
    );

class InboxPanel extends StatelessWidget {
  const InboxPanel({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final inbox = InboxService.of(st);
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
          child: Material(
            color: const Duo(0xFA121823, 0xFAFFFDF6, 0xFAFFFFFF),
            shape: RoundedRectangleBorder(borderRadius: opRadius(18), side: const BorderSide(color: C.goldDeep, width: 1.4)),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .78, maxWidth: 520),
              child: ListenableBuilder(
                listenable: inbox,
                builder: (context, _) {
                  final items = inbox.items;
                  return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 10, 4, 6),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Expanded(child: Align(alignment: Alignment.centerLeft, child: GoldStrip(s.t('s7_inbox_title'), icon: Icons.notifications_rounded, maxLines: 1))),
                          IconButton(tooltip: s.t('close'), onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, color: C.muted)),
                        ]),
                        if (inbox.unread > 0)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              key: const ValueKey('inbox_all_read'),
                              onPressed: inbox.markAllRead,
                              icon: const Icon(Icons.done_all_rounded, size: 18, color: C.ol),
                              label: Text(s.t('s7_inbox_all_read'), style: ts(13.5, w: FontWeight.w800, c: C.ol)),
                            ),
                          ),
                      ]),
                    ),
                    if (items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 18),
                        child: InfoBox(
                          child: Row(children: [
                            const Icon(Icons.notifications_off_outlined, color: C.muted),
                            const SizedBox(width: 10),
                            Expanded(child: Text(s.t(st.cloud.signedIn ? 's7_inbox_empty' : 's7_inbox_login'), style: small)),
                          ]),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(10, 2, 10, 12),
                          itemCount: items.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
                          itemBuilder: (c, i) => InboxRow(item: items[i]),
                        ),
                      ),
                  ]);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class InboxRow extends StatelessWidget {
  const InboxRow({super.key, required this.item});
  final InboxItem item;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final (icon, color) = inboxLook(item.kind);
    final (k, n) = qaAgo(DateTime.fromMillisecondsSinceEpoch(item.atMs), st.now);
    final ago = st.s.f(k == 'qa_ago_day' && n == 1 ? 'qa_ago_day1' : k, {'n': n});
    return InfoBox(
      key: ValueKey('inbox_${item.id}'),
      tone: item.read ? C.line : color,
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      onTap: () async {
        InboxService.of(st).markRead(item.id);
        final nav = Navigator.of(context);
        nav.pop();
        await openInboxTarget(nav.context, item.go);
      },
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 38,
          height: Plain.h(38),
          decoration: BoxDecoration(shape: BoxShape.circle, color: C.tint(color, .25), border: Border.all(color: color)),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(14.5, w: item.read ? FontWeight.w600 : FontWeight.w800, c: item.read ? C.muted : C.text, h: 1.25)),
            if (item.body.isNotEmpty) Text(item.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(13, c: C.muted, h: 1.25)),
            const SizedBox(height: 2),
            Text(ago, style: tiny),
          ]),
        ),
        if (!item.read) Padding(padding: const EdgeInsets.only(top: 4, left: 6), child: StatusDot(color, size: 10)),
      ]),
    );
  }
}

/// घंटी की पंक्ति / ऊपर का पत्ता / फ़ोन की सूचना → सही पन्ना। [go] = InboxItem.go
Future<void> openInboxTarget(BuildContext context, Map<String, String> go) async {
  final st = AppScope.read(context);
  if (!context.mounted) return;
  switch (go['open']) {
    case 'friends':
      await Navigator.push(context, page(const FriendsScreen()));
    case 'live':
      await openChallenges(context);
    case 'loot':
      final code = go['code'] ?? '';
      if (code.isNotEmpty && go['link'] == '1') {
        // v0.6 बाहर का न्योता-लिंक: एक बार प्रवेश-सिक्के दिखाकर हाँ (आगे भेजा गया लिंक बिना पूछे सिक्के न काटे)
        await Navigator.push(context, page(CoinLootScreen(joinCode: code)));
      } else if (code.isNotEmpty) {
        await joinLootDirect(context, code);
      } else {
        openCoinLoot(context);
      }
    case 'together':
      final tg = TogetherService.of(st.cloud);
      final inv = tg.invites.where((i) => i.gid == go['gid']).firstOrNull ?? (await tg.checkInbox()).where((i) => i.gid == go['gid']).firstOrNull;
      if (!context.mounted) return;
      if (inv != null) {
        await acceptTogether(context, inv);
      } else {
        await Navigator.push(context, page(const FriendsScreen()));
      }
    case 'group':
      final gid = go['gid'];
      var g = st.cloud.groups.where((x) => x.id == gid).firstOrNull;
      g ??= (await st.cloud.loadGroups()).where((x) => x.id == gid).firstOrNull;
      if (!context.mounted || g == null) return;
      await Navigator.push(context, page(GroupChatScreen(group: g)));
    case 'mod':
      if (ModService.allowed(st.cloud)) await Navigator.push(context, page(const ModReportsScreen()));
    case 'qa':
      final exam = go['exam'] ?? st.exam;
      final qid = go['qid'];
      QaQuestion? q;
      if (qid != null) q = (await QaService.of(st.cloud).list(exam: exam))?.where((x) => x.id == qid).firstOrNull;
      if (!context.mounted) return;
      await Navigator.push(context, page(q != null ? QaQuestionScreen(q: q) : QaScreen(exam: exam)));
  }
}

/// ऊपर का पत्ता (TopBanner) के लिए छोटा रूप
(IconData, Color) bannerLook(InboxItem i) => inboxLook(i.kind);

/// v0.3.7 (सूचना से ऐप खुला): {open: loot|group|together|friends|qa, code/gid/qid}
void openPushTarget(Map<String, Object?> l) {
  final c = navigatorKey.currentContext;
  if (c == null || !c.mounted) return;
  unawaited(openInboxTarget(c, {for (final e in l.entries) if (e.value != null) e.key: '${e.value}'}));
}
