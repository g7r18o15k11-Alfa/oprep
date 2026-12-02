// v0.3.6 दोस्तों के न्योते → ध्यान-popup (widgets/attention_popup.dart)। निदेशक: न्योता छोटा पत्ता या सिर्फ़ फ़ोन की सूचना
// नहीं — जिस भी पन्ने पर हों उसके ऊपर popup, जो छूट न सके।
// • लाइव चैलेंज (priority 30): अवतार, "@दोस्त ने आपको चैलेंज भेजा है", खेल · विषय · प्रश्न, 2:00 घड़ी, बड़ा "स्वीकार करें",
//   "अभी नहीं" (= मना, दोस्त को पता चलता है), × (= बाद में; न्योता समय रहते पन्ने पर बना रहता है)। कई हों तो सबसे नया +
//   "और 2 चैलेंज" (पन्ना खुलता है)।
// • Coin Loot का न्योता (20): "जुड़ें" = Coin Loot खुलकर entry सिक्के दिखाकर पूछता है। साथ-पढ़ाई (10): "जुड़ें और पढ़ें"।
// • ऐप खुलते/पीछे से लौटते ही (× से बंद किए भी) फिर सामने। मैच/इंतज़ार चलते समय कोई popup नहीं।
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../cloud/coinloot_logic.dart';
import '../cloud/coinloot_service.dart';
import '../cloud/inbox_service.dart';
import '../cloud/ticker_service.dart';
import '../cloud/live_logic.dart';
import '../cloud/live_service.dart';
import '../cloud/together_service.dart';
import '../core/app_state.dart';
import '../widgets/attention_popup.dart';
import '../widgets/common.dart';
import '../widgets/top_banner.dart';
import 'challenges.dart';
import 'coinloot.dart' show joinLootDirect;
import 'friends.dart' show acceptTogether, openTogetherTopic;
import 'inbox.dart' show inboxLook, openInboxTarget;

class FriendInviteBridge extends StatefulWidget {
  const FriendInviteBridge({super.key, required this.child, this.queue});
  final Widget child;
  final AttentionQueue? queue;
  @override
  State<FriendInviteBridge> createState() => FriendInviteBridgeState();
}

class FriendInviteBridgeState extends State<FriendInviteBridge> with WidgetsBindingObserver {
  AppState? _st;
  final List<Listenable> _srcs = [];
  final Set<String> _hidden = {};
  Set<String> _mine = {};
  AttentionQueue get q => widget.queue ?? AttentionQueue.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final st = AppScope.of(context);
    if (!identical(st, _st)) {
      for (final l in _srcs) {
        l.removeListener(_sync);
      }
      _srcs
        ..clear()
        ..addAll([st.cloud, LiveService.of(st.cloud), CoinLootService.of(st.cloud), TogetherService.of(st.cloud)]);
      for (final l in _srcs) {
        l.addListener(_sync);
      }
      _st = st;
      _hooks(st);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// v0.3.7: घंटी की नई सूचना → ऊपर का पत्ता; "अभी क्या हो रहा" → पत्ता; साथ-पढ़ाई का दोस्त जुड़ा → मेज़बान पर वही नोट्स
  void _hooks(AppState st) {
    InboxService.onBanner = (i) {
      final (icon, color) = inboxLook(i.kind);
      TopBanners.instance.show(TopBanner(
        text: i.title,
        // ग्रुप-संदेश: सिर्फ़ "@username: संदेश"
        sub: i.body.isEmpty || i.kind == InboxKind.group ? null : i.body,
        icon: icon,
        color: color,
        group: i.kind == InboxKind.qa ? 'qa' : i.id,
        onTap: (c) {
          InboxService.of(st).markRead(i.id);
          return openInboxTarget(c, i.go);
        },
      ));
    };
    TickerService.of(st.cloud).onEvent = (e) {
      // मैच/इंतज़ार चलते समय नहीं
      final live = LiveService.of(st.cloud);
      if (live.cur != null && !live.cur!.closed) return;
      TopBanners.instance.show(TopBanner(
        text: st.s.f(e.key, {'a': e.a, 'b': e.b ?? ''}),
        icon: tickerIcon(e.k),
        color: C.goldLight,
        group: 'ticker',
      ));
    };
    TogetherService.onLive = (sess) {
      final c = navigatorKey.currentContext;
      if (c == null || !c.mounted) return;
      TopBanners.instance.show(TopBanner(text: st.s.f('s7_tg_joined', {'u': sess.partnerName}), icon: Icons.menu_book_rounded, color: C.ol, group: 'tg_live'));
      unawaited(openTogetherTopic(c, exam: sess.exam, topicId: sess.topicId));
    };
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // पीछे से लौटे: × से बंद किए न्योते भी फिर सामने (अगर अब भी खुले हैं)
    _hidden.clear();
    final st = _st;
    if (st != null && st.cloud.signedIn) unawaited(TogetherService.of(st.cloud).checkInbox());
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final l in _srcs) {
      l.removeListener(_sync);
    }
    super.dispose();
  }

  /// × / समय पूरा / "और चैलेंज": यह popup अभी नहीं — अगला (अगर हो) सामने
  void _hide(String id) {
    _hidden.add(id);
    _sync();
  }

  void _sync() {
    final st = _st;
    if (st == null || !mounted) return;
    final want = <String, AttentionItem Function()>{};
    if (st.cloud.signedIn) {
      final live = LiveService.of(st.cloud);
      final busy = live.cur != null && !live.cur!.closed;
      if (!busy) {
        final inv = live.invites;
        final open = [for (final m in inv) if (!_hidden.contains(_liveId(m))) m];
        if (open.isNotEmpty) want[_liveId(open.first)] = () => _liveItem(st, open.first, inv.length - 1);
        final loot = CoinLootService.of(st.cloud).pending.where((i) => !_hidden.contains('loot:${i.rid}')).firstOrNull;
        if (loot != null) want['loot:${loot.rid}'] = () => _lootItem(st, loot);
        final tg = TogetherService.of(st.cloud).invites.where((i) => !_hidden.contains(_tgId(i))).firstOrNull;
        if (tg != null) want[_tgId(tg)] = () => _tgItem(st, tg);
      }
    }
    for (final id in _mine.difference(want.keys.toSet())) {
      q.remove(id);
    }
    for (final e in want.entries) {
      if (!q.contains(e.key)) q.show(e.value());
    }
    _mine = want.keys.toSet();
  }

  static String _liveId(LiveMatch m) => 'lv:${m.id}:${m.seed}';
  static String _tgId(TogetherInvite i) => 'tg:${i.gid}:${i.at?.millisecondsSinceEpoch}';

  AttentionItem _liveItem(AppState st, LiveMatch m, int more) {
    final s = st.s;
    final svc = LiveService.of(st.cloud);
    final id = _liveId(m);
    return AttentionItem(
      id: id,
      priority: 30,
      accent: C.green,
      leading: PlayerAvatar(uid: m.a, name: m.an, size: 84),
      title: s.f('lv_inv_title', {'u': m.an}),
      details: [
        AttentionChip(icon: liveKindIcon(m.kind), text: s.t('lv_kind_${m.kind.name}'), color: liveKindColor(m.kind)),
        AttentionChip(icon: Icons.menu_book_rounded, text: m.title, color: C.ol),
        AttentionChip(icon: Icons.format_list_numbered_rounded, text: s.f('lv_n_q', {'n': m.n}), color: C.gold),
      ],
      remainingMs: () => m.inviteLeft(svc.serverNow()),
      totalMs: liveInviteMs,
      primaryLabel: s.t('lv_accept'),
      onPrimary: (c) => acceptLive(c, m),
      secondaryLabel: s.t('lv_later'),
      onSecondary: (_) => svc.decline(m),
      closeTooltip: s.t('lv_close_later'),
      onClose: (_) => _hide(id),
      onExpire: (_) => _hide(id),
      linkLabel: more > 0 ? s.f('lv_more', {'n': more}) : null,
      onLink: (c) {
        _hide(id);
        return openChallenges(c);
      },
    );
  }

  AttentionItem _lootItem(AppState st, LootInvite i) {
    final s = st.s;
    final id = 'loot:${i.rid}';
    return AttentionItem(
      id: id,
      priority: 20,
      accent: C.gold,
      leading: LetterAvatar(name: i.name, size: 76, color: C.gold),
      title: s.f('nt_loot', {'u': i.name}),
      details: [
        AttentionChip(icon: Icons.bolt_rounded, text: s.t(i.mode == LootMode.fff ? 'lt_mode_fff' : 'lt_mode_qa'), color: C.gold),
        AttentionChip(icon: Icons.toll_rounded, text: s.f('lv_loot_entry', {'e': i.entry}), color: C.gold),
      ],
      // v0.3.7: "जुड़ें" = सीधे कमरे में (कोड अपने-आप, entry ऊपर दिख रही है), आते ही तैयार
      primaryLabel: s.f('s7_lt_join_e', {'e': i.entry}),
      primaryIcon: Icons.login_rounded,
      onPrimary: (c) async {
        _hide(id);
        await joinLootDirect(c, i.code);
      },
      secondaryLabel: s.t('lv_later'),
      onSecondary: (_) {
        _hide(id);
        return CoinLootService.of(st.cloud).dropInvite(i.rid);
      },
      onClose: (_) => _hide(id),
    );
  }

  AttentionItem _tgItem(AppState st, TogetherInvite i) {
    final s = st.s;
    final id = _tgId(i);
    return AttentionItem(
      id: id,
      priority: 10,
      accent: C.ol,
      leading: LetterAvatar(name: i.name, size: 76, color: C.ol),
      title: s.f('tg_inv_title', {'u': i.name}),
      body: i.topic.isEmpty ? null : s.f('tg_inv_body', {'t': i.topic}),
      primaryLabel: s.t('tg_join'),
      primaryIcon: Icons.menu_book_rounded,
      onPrimary: (c) {
        _hide(id);
        return acceptTogether(c, i);
      },
      secondaryLabel: s.t('lv_later'),
      onSecondary: (_) {
        _hide(id);
        return TogetherService.of(st.cloud).decline(i);
      },
      onClose: (_) => _hide(id),
    );
  }

  /// ऊपर का पत्ता और "+N सिक्के" — पूरे ऐप के ऊपर
  @override
  Widget build(BuildContext context) => TopBannerLayer(child: widget.child);
}

IconData tickerIcon(String k) => switch (k) {
      'grp' => Icons.groups_rounded,
      'loot' => Icons.bolt_rounded,
      'live' || 'win' => Icons.sports_kabaddi_rounded,
      'tg' => Icons.menu_book_rounded,
      _ => Icons.people_alt_rounded,
    };
