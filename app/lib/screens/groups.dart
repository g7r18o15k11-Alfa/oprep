// स्टडी ग्रुप (28 दिसं 2026, निदेशक: "हर ग्रुप के अंदर चैटिंग का ऑप्शन दीजिए"):
// ग्रुप-सूची (आख़िरी संदेश + नई गिनती) → चैट (पतला शीर्षक) → ग्रुप की जानकारी (कोड, दोस्त जोड़ना, सदस्य, सेटिंग)।
// लड़के-लड़की: दोस्त खोज से केवल अपने वर्ग के मिलते हैं; कोड से दोनों जुड़ सकते हैं (निदेशक, 28 दिसं)।
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/plain.dart';
import 'package:share_plus/share_plus.dart';

import '../cloud/chat_room.dart';
import '../cloud/cloud_service.dart';
import '../cloud/inbox_service.dart';
import '../cloud/notify_service.dart' show NotifyService;
import '../cloud/qa_service.dart';
import '../cloud/together_service.dart';
import '../core/app_state.dart';
import '../integrations.dart';
import '../widgets/chat_view.dart';
import '../widgets/common.dart';
import '../widgets/community_ui.dart';
import '../widgets/gfx/game.dart';
import '../widgets/photo_avatar.dart' show PersonPhotoOr;
import '../widgets/sensitive.dart';
import 'cloud_ui.dart' show levelRing;
import 'community.dart' show alfaInviteLink;
import 'person_sheet.dart' show showPersonSheet;

/// ग्रुप की चैट खोलना (सूची, कम्युनिटी की झलक, नया ग्रुप: सब यहीं से)
Future<void> openGroupChat(BuildContext context, GroupInfo g) => Navigator.push<void>(context, page(GroupChatScreen(group: g)));

/// एक ग्रुप की पट्टी: नाम, आख़िरी संदेश, समय, नई गिनती
class GroupStrip extends StatelessWidget {
  const GroupStrip({super.key, required this.group});
  final GroupInfo group;

  static String when(DateTime at, DateTime now, String yesterday) {
    if (at.year == now.year && at.month == now.month && at.day == now.day) return '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    final y = now.subtract(const Duration(days: 1));
    if (at.year == y.year && at.month == y.month && at.day == y.day) return yesterday;
    return '${at.day}/${at.month}';
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final k = CommPalette.of().strips[2];
    final ns = NotifyService.of(st);
    return ValueListenableBuilder<int>(
      valueListenable: NotifyService.groupTick,
      builder: (context, _, _) {
        final m = ns.lastMsg[group.id];
        final n = ns.unreadIn(group.id);
        final hide = m != null && TogetherService.of(st.cloud).blocked.contains(m.uid);
        final sub = m == null || hide ? s.t('gc_no_msg') : '${m.uid == st.cloud.uid ? s.t('gc_me') : m.deletedUser ? s.t('ch_deleted_user') : '@${m.name}'}: ${m.text.replaceAll('\n', ' ')}';
        return Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: CommStrip(
            color: k,
            height: 46,
            hot: n > 0,
            lead: CommHexIcon(Icons.forum_rounded, color: k, size: 28),
            title: group.name,
            sub: hide ? s.f('gr_members_n', {'n': group.members.length}) : sub,
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (ns.muted(group.id)) const Padding(padding: EdgeInsets.only(right: 5), child: Icon(Icons.notifications_off_rounded, size: 15, color: C.muted)),
              if (m?.at != null) Padding(padding: const EdgeInsets.only(right: 6), child: Text(when(m!.at!, st.now, s.t('gc_yesterday')), style: const TextStyle(fontFamily: 'Mukta', fontSize: 11.5, color: C.muted))),
              commGo(k, badge: n),
            ]),
            onTap: () => openGroupChat(context, group),
          ),
        );
      },
    );
  }
}

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key, this.phase});
  final double? phase;
  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  @override
  void initState() {
    super.initState();
    AppScope.read(context).cloud.loadGroups();
  }

  Future<void> _create() => createGroupFlow(context);

  Future<void> _join() async {
    final st = AppScope.read(context);
    final s = st.s;
    final before = {for (final g in st.cloud.groups) g.id};
    final r = await showCommInput(context, title: s.t('gr_join'), icon: Icons.vpn_key_rounded, fields: [CommField(s.t('gr_code'), maxLength: 6, caps: true)], button: s.t('cx_gr_join_btn'), buttonIcon: Icons.login_rounded);
    if (r == null || r.first.trim().isEmpty) return;
    final e = await st.cloud.joinByCode(r.first);
    if (!mounted) return;
    toast(context, s.t(e ?? 'gr_joined'));
    final g = e != null ? null : st.cloud.groups.where((g) => !before.contains(g.id)).firstOrNull;
    if (g != null) await openGroupChat(context, g);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final pal = CommPalette.of();
    return CommPage(
      title: s.t('gc_tile'),
      icon: Icons.groups_rounded,
      phase: widget.phase,
      children: [
        Row(children: [
          Expanded(child: GameBtn(key: const ValueKey('gr_create_btn'), label: s.t('cx_gr_new'), icon: Icons.add_rounded, height: 38, loop: st.cloud.groups.isEmpty, onTap: _create)),
          const SizedBox(width: 8),
          Expanded(child: GameBtn(key: const ValueKey('gr_join_btn'), label: s.t('cx_gr_code'), icon: Icons.vpn_key_rounded, kind: GameBtnKind.dark, color: pal.accent, height: 38, onTap: _join)),
        ]),
        ListenableBuilder(
          listenable: st.cloud,
          builder: (context, _) {
            final gs = st.cloud.groups;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (gs.isNotEmpty) CommSection(s.t('cx_gr_mine'), color: pal.strips[2], count: gs.length),
              for (final g in gs) GroupStrip(key: ValueKey('gr_row_${g.id}'), group: g),
              if (gs.isEmpty) ...[
                const SizedBox(height: 22),
                Center(child: CommHexIcon(Icons.group_add_rounded, color: pal.strips[2], size: 56)),
                const SizedBox(height: 8),
                Text(s.t('cx_gr_none'), key: const ValueKey('gr_none'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: C.hi)),
                const SizedBox(height: 10),
              ],
            ]);
          },
        ),
        CommHint(s.t('gc_h1'), icon: Icons.groups_rounded, color: pal.strips[2]),
      ],
    );
  }
}

/// दोस्त (आपसी, ब्लॉक नहीं), जो [g] में नहीं
Future<List<FriendRow>> _addable(AppState st, [GroupInfo? g]) async {
  final bl = TogetherService.of(st.cloud).blocked;
  return [for (final f in await st.cloud.friends()) if (f.status == 'ok' && !bl.contains(f.uid) && !(g?.members.contains(f.uid) ?? false)) f];
}

/// नया ग्रुप: नाम + दोस्त एक ही शीट में, बनते ही चैट खुलती है
Future<void> createGroupFlow(BuildContext context) async {
  final st = AppScope.read(context);
  final friends = await _addable(st);
  if (!context.mounted) return;
  final r = await showCommSheet<(String, String, List<FriendRow>)>(context, builder: (_) => CreateGroupSheet(friends: friends));
  if (r == null || !context.mounted) return;
  final (g, e) = await st.cloud.newGroup(r.$1, topic: r.$2, friends: r.$3);
  if (!context.mounted) return;
  if (g == null) {
    toast(context, st.s.t(e ?? 'cl_offline'));
    return;
  }
  await openGroupChat(context, g);
}

class CreateGroupSheet extends StatefulWidget {
  const CreateGroupSheet({super.key, required this.friends});
  final List<FriendRow> friends;
  @override
  State<CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends State<CreateGroupSheet> {
  final name = TextEditingController(), topic = TextEditingController();
  final Set<String> _on = {};

  @override
  void dispose() {
    name.dispose();
    topic.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    const field = TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 15.5, color: C.hi);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 14 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CommSheetTitle(s.t('gc_new_t'), icon: Icons.group_add_rounded),
        TextField(key: const ValueKey('comm_field_0'), controller: name, maxLength: 40, onChanged: (_) => setState(() {}), textInputAction: TextInputAction.next, style: field, decoration: commInputDeco(s.t('gr_name'), counter: '')),
        const SizedBox(height: 6),
        TextField(key: const ValueKey('comm_field_1'), controller: topic, maxLength: 60, style: field, decoration: commInputDeco(s.t('gr_topic'), counter: '')),
        if (widget.friends.isEmpty) ...[const SizedBox(height: 8), CommHint(s.t('gc_pick_none'), icon: Icons.vpn_key_rounded)] else ...[
          CommSection(s.t('gc_pick'), count: _on.length),
          _FriendPicks(friends: widget.friends, on: _on, room: 9, onChanged: () => setState(() {})),
        ],
        const SizedBox(height: 10),
        GameBtn(
          key: const ValueKey('comm_input_ok'),
          label: s.t('gc_make_open'),
          icon: Icons.forum_rounded,
          height: 38,
          onTap: name.text.trim().isEmpty ? null : () => Navigator.pop(context, (name.text, topic.text, [for (final f in widget.friends) if (_on.contains(f.uid)) f])),
        ),
      ]),
    );
  }
}

class _FriendPicks extends StatelessWidget {
  const _FriendPicks({required this.friends, required this.on, required this.room, required this.onChanged});
  final List<FriendRow> friends;
  final Set<String> on;

  /// कितनी जगह बची
  final int room;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 220),
        child: SingleChildScrollView(
          child: Wrap(spacing: 7, runSpacing: 7, children: [
            for (final f in friends)
              CommPick(
                key: ValueKey('pick_${f.uid}'),
                label: '@${f.username}',
                icon: Icons.person_add_alt_1_rounded,
                color: CommPalette.of().strips[2],
                selected: on.contains(f.uid),
                onTap: () {
                  if (!on.remove(f.uid)) {
                    if (on.length >= room) return toast(context, AppScope.read(context).s.t('gr_full'));
                    on.add(f.uid);
                  }
                  onChanged();
                },
              ),
          ]),
        ),
      );
}

// ------------------------------------------------------------------ चैट

class GroupChatScreen extends StatefulWidget {
  const GroupChatScreen({super.key, required this.group, this.initial, this.initialMembers, this.phase});
  final GroupInfo group;

  /// टेस्ट/golden: listener की जगह तय संदेश
  final List<ChatMsg>? initial;

  /// टेस्ट/golden: "आज कितनों ने पढ़ा" के लिए तय सदस्य
  final List<MemberRow>? initialMembers;
  final double? phase;
  @override
  State<GroupChatScreen> createState() => GroupChatScreenState();
}

class GroupChatScreenState extends State<GroupChatScreen> {
  late final AppState _st = AppScope.read(context);
  late final Future<Map<String, int>> _today = widget.initialMembers != null ? Future.value({for (final m in widget.initialMembers!) m.uid: m.todayMin}) : _st.cloud.groupToday(widget.group);
  String get _gid => widget.group.id;

  @override
  void initState() {
    super.initState();
    // यह चैट खुली है: इसके संदेशों पर ऊपर का पत्ता नहीं, घंटी में पढ़े हुए
    NotifyService.openChatGid = _gid;
    InboxService.of(_st).markWhere((i) => i.go['gid'] == _gid && i.kind == InboxKind.group);
  }

  @override
  void dispose() {
    if (NotifyService.openChatGid == _gid) NotifyService.openChatGid = null;
    super.dispose();
  }

  Future<void> _info(GroupInfo g) async {
    final left = await Navigator.push<bool>(context, page(GroupInfoScreen(group: g, initial: widget.initialMembers)));
    if (left == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => OthersMessagesNotice(child: Builder(builder: _buildScreen));

  Widget _buildScreen(BuildContext context) {
    final s = AppScope.of(context).s;
    return Scaffold(
      backgroundColor: G.page,
      body: CommBackdrop(
        phase: widget.phase,
        child: SafeArea(
          child: Column(children: [
            ListenableBuilder(
              listenable: _st.cloud,
              builder: (context, _) {
                final g = _st.cloud.groupById(_gid) ?? widget.group;
                return FutureBuilder<Map<String, int>>(
                  future: _today,
                  builder: (context, snap) {
                    final a = [for (final e in (snap.data ?? const <String, int>{}).entries) if (e.value > 0 && g.members.contains(e.key)) e].length;
                    return ChatHeader(
                      title: g.name,
                      sub: s.f(a > 0 ? 'gc_head_fire' : 'gc_head', {'n': g.members.length, 'a': a}),
                      onInfo: () => _info(g),
                    );
                  },
                );
              },
            ),
            Expanded(
              child: ChatView(
                room: ChatRoom.group(widget.group),
                initial: widget.initial,
                onLatest: () => NotifyService.of(_st).markGroupSeen(_gid),
                onName: (m) => showPersonSheet(context, uid: m.uid, username: m.name),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// चैट का पतला शीर्षक (एक पंक्ति, 48): ← · नाम + सदस्य · जानकारी। शिक्षक का ग्रुप भी यही लगाए।
class ChatHeader extends StatelessWidget {
  const ChatHeader({super.key, required this.title, required this.sub, this.onInfo});
  final String title, sub;
  final VoidCallback? onInfo;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final k = CommPalette.of().strips[2];
    return Container(
      constraints: const BoxConstraints(minHeight: 50),
      padding: const EdgeInsets.fromLTRB(6, 2, 8, 2),
      decoration: BoxDecoration(
        gradient: OpLinear(colors: [G.deep(k, .45), const Duo(0xE60E1226, 0xFFFFFDF6, 0xFFFFFFFF)]),
        border: Border(bottom: BorderSide(color: k.withValues(alpha: .7), width: 1.2)),
      ),
      child: Row(children: [
        const CommBack(),
        const SizedBox(width: 4),
        Expanded(
          child: OpGesture(
            behavior: HitTestBehavior.opaque,
            onTap: onInfo,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              FitTwoLines(title, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 16, color: C.hi, height: 1.12)),
              Text(sub, key: const ValueKey('chat_sub'), maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w600, fontSize: 12, color: G.readable(G.lift(k, .3)), height: 1.2)),
            ]),
          ),
        ),
        if (onInfo != null) CommChipBtn(key: const ValueKey('gr_members_btn'), label: '', tooltip: s.t('gc_info'), color: k, filled: false, icon: Icons.group_rounded, onTap: onInfo),
      ]),
    );
  }
}

// ------------------------------------------------------------------ ग्रुप की जानकारी

/// कोड और न्योता → दोस्त जोड़ना → सदस्य → सेटिंग (घंटी, नाम, नया कोड, छोड़ना)। लौटाता है true = ग्रुप छोड़ा।
class GroupInfoScreen extends StatefulWidget {
  const GroupInfoScreen({super.key, required this.group, this.initial, this.phase});
  final GroupInfo group;
  final List<MemberRow>? initial;
  final double? phase;
  @override
  State<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends State<GroupInfoScreen> {
  late final AppState _st = AppScope.read(context);
  late Future<List<MemberRow>> _f = widget.initial != null ? Future.value(widget.initial!) : _st.cloud.members(_g);
  GroupInfo get _g => _st.cloud.groupById(widget.group.id) ?? widget.group;

  void _reload() {
    if (!mounted) return;
    setState(() {
      _f = _st.cloud.members(_g);
    });
  }

  Future<void> _add() async {
    final s = _st.s;
    final g = _g;
    if (g.members.length >= 10) return toast(context, s.t('gr_full'));
    final l = await _addable(_st, g);
    if (!mounted) return;
    if (l.isEmpty) return toast(context, s.t('gc_add_none'));
    final on = <String>{};
    final ok = await showCommSheet<bool>(
      context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CommSheetTitle(s.t('gc_add'), icon: Icons.person_add_alt_1_rounded),
            _FriendPicks(friends: l, on: on, room: 10 - g.members.length, onChanged: () => set(() {})),
            const SizedBox(height: 10),
            GameBtn(key: const ValueKey('gc_add_ok'), label: s.t('gc_add'), icon: Icons.check_rounded, height: 38, onTap: on.isEmpty ? null : () => Navigator.pop(c, true)),
          ]),
        ),
      ),
    );
    if (ok != true) return;
    final e = await _st.cloud.addFriends(g, [for (final f in l) if (on.contains(f.uid)) f]);
    if (!mounted) return;
    toast(context, s.t(e ?? 'gc_added'));
    _reload();
  }

  Future<void> _share() async {
    final g = _g;
    try {
      await SharePlus.instance.share(ShareParams(text: _st.s.f('gc_share_msg', {'g': g.name, 'c': g.code, 'l': alfaInviteLink()})));
    } catch (_) {
      if (mounted) toast(context, _st.s.t('cx_invite_fail'));
    }
  }

  Future<void> _remove(MemberRow m) async {
    final s = _st.s;
    if (!await confirm(context, s.f('gc_rm_q', {'u': m.username}), s.t('gc_rm_b'), s.t('gc_rm'))) return;
    final e = await _st.cloud.removeMember(_g, m.uid);
    if (!mounted) return;
    toast(context, s.t(e ?? 'gc_rm_done'));
    _reload();
  }

  Future<void> _rename() async {
    final s = _st.s;
    final g = _g;
    final r = await showCommInput(context,
        title: s.t('gc_rename'), icon: Icons.edit_rounded, fields: [CommField(s.t('gr_name'), maxLength: 40, initial: g.name), CommField(s.t('gr_topic'), maxLength: 60, initial: g.topic)], button: s.t('gc_save'), buttonIcon: Icons.check_rounded);
    if (r == null) return;
    final e = await _st.cloud.renameGroup(g, r[0], r[1]);
    if (e != null && mounted) toast(context, s.t(e));
  }

  Future<void> _newCode() async {
    final s = _st.s;
    if (!await confirm(context, s.t('gc_code_new_q'), s.t('gc_code_new_b'), s.t('gc_code_new'))) return;
    final e = await _st.cloud.newGroupCode(_g);
    if (mounted) toast(context, s.t(e ?? 'gc_code_done'));
  }

  Future<void> _leave() async {
    final s = _st.s;
    final host = _g.host == _st.cloud.uid;
    if (!await confirm(context, s.t('gr_leave_q'), s.t(host ? 'gr_leave_host_b' : 'gr_leave_b'), s.t('gr_leave'))) return;
    final e = await _st.cloud.leaveGroup(_g);
    if (!mounted) return;
    e == null ? Navigator.pop(context, true) : toast(context, s.t(e));
  }

  void _unblock(MemberRow m) {
    TogetherService.of(_st.cloud).unblock(m.uid);
    toast(context, _st.s.t('gc_unblocked'));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    return ListenableBuilder(listenable: _st.cloud, builder: (context, _) => _page(context, _g));
  }

  Widget _page(BuildContext context, GroupInfo g) {
    final s = _st.s;
    final pal = CommPalette.of();
    final host = g.host == _st.cloud.uid;
    final ns = NotifyService.of(_st);
    final muted = ns.muted(g.id);
    Widget setRow(String key, IconData icon, Color k, String t, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: CommStrip(key: ValueKey(key), color: k, height: 38, lead: CommHexIcon(icon, color: k, size: 25), title: s.t(t), trailing: StripGo(color: k), onTap: onTap),
        );
    return CommPage(
      title: g.name,
      phase: widget.phase,
      toolsLeft: g.topic.isEmpty ? null : Text(g.topic, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: G.liftPg(pal.strips[2], .3))),
      children: [
        // कोड एक पंक्ति में: कोड · कॉपी · भेजें
        CommCard(
          color: G.gold2,
          pad: const EdgeInsets.fromLTRB(12, 0, 6, 0),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(s.t('gc_code'), style: const TextStyle(fontFamily: 'Mukta', fontSize: 11.5, color: C.muted, height: 1.2)),
                Text(g.code, key: const ValueKey('gc_code_txt'), style: numStyle(18, color: G.readable(G.gold2)).copyWith(letterSpacing: 2)),
              ]),
            ),
            CommChipBtn(
              key: const ValueKey('gc_copy'),
              label: s.t('gc_copy'),
              color: pal.accent,
              filled: false,
              icon: Icons.copy_rounded,
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: g.code));
                if (context.mounted) toast(context, s.t('gc_copied'));
              },
            ),
            const SizedBox(width: 6),
            CommChipBtn(key: const ValueKey('gc_share'), label: s.t('gc_share'), color: G.green, icon: Icons.share_rounded, onTap: _share),
          ]),
        ),
        FutureBuilder<List<MemberRow>>(
          future: _f,
          builder: (context, snap) {
            final ms = snap.data;
            final bl = {...TogetherService.of(_st.cloud).blocked, ...QaService.of(_st.cloud).blocked};
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: CommSection(s.t('gr_members'), color: pal.strips[2], count: g.members.length)),
                if (host) ...[const SizedBox(width: 6), CommChipBtn(key: const ValueKey('gc_add'), label: s.t('gc_add'), color: pal.strips[2], icon: Icons.person_add_alt_1_rounded, onTap: _add)],
              ]),
              if (ms == null) const SizedBox(height: 100, child: Loading()) else ...[
                if (ms.any((m) => m.todayMin > 0)) Padding(padding: const EdgeInsets.only(bottom: 6), child: GroupFire(done: ms.where((m) => m.todayMin > 0).length, total: ms.length)),
                for (final m in ms)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: CommStrip(
                      key: ValueKey('gc_mem_${m.uid}'),
                      color: m.online ? G.green : commColorFor(m.username),
                      height: 44,
                      hot: m.online,
                      lead: HexAvatar(size: 28, ring: levelRing(m.level), online: m.online, glow: false, child: PersonPhotoOr(uid: m.uid, size: 60, fallback: Integrations.avatar(level: m.level, size: 60, animate: false))),
                      title: '@${m.username}',
                      sub: [if (m.uid == g.host) s.t('gc_admin'), if (m.uid == _st.cloud.uid) s.t('gc_you'), s.t(m.online ? 'gr_online' : 'gr_offline'), if (m.todayMin > 0) s.f('cx_today_min', {'m': m.todayMin})].join(' · '),
                      trailing: bl.contains(m.uid)
                          ? CommChipBtn(key: ValueKey('gc_unblock_${m.uid}'), label: s.t('gc_unblock'), color: G.orange, filled: false, icon: Icons.lock_open_rounded, onTap: () => _unblock(m))
                          : host && m.uid != _st.cloud.uid
                              ? CommChipBtn(key: ValueKey('gc_rm_${m.uid}'), label: s.t('gc_rm'), color: G.red, filled: false, icon: Icons.person_remove_rounded, onTap: () => _remove(m))
                              : null,
                      onTap: () => showPersonSheet(context, uid: m.uid, username: m.username),
                    ),
                  ),
              ],
            ]);
          },
        ),
        CommSection(s.t('gc_set'), color: pal.accent),
        setRow('gc_mute', muted ? Icons.notifications_active_rounded : Icons.notifications_off_rounded, G.violet, muted ? 'gc_unmute' : 'gc_mute', () => setState(() => ns.setMuted(g.id, !muted))),
        if (host) setRow('gc_rename', Icons.edit_rounded, G.cyan, 'gc_rename', _rename),
        if (host) setRow('gc_newcode', Icons.vpn_key_rounded, G.gold2, 'gc_code_new', _newCode),
        setRow('gc_leave', Icons.logout_rounded, G.red, 'gr_leave', _leave),
      ],
    );
  }
}

/// "ग्रुप की आज की आग": आज कितने सदस्य पढ़ चुके (हर सदस्य के अपने दस्तावेज़ से) — सब पढ़ें तो आग पूरी सुनहरी।
/// (केवल आज; कई दिन की गिनती गढ़ी नहीं जाती।)
class GroupFire extends StatelessWidget {
  const GroupFire({super.key, required this.done, required this.total});
  final int done, total;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final v = total == 0 ? 0.0 : done / total;
    final full = total > 0 && done >= total;
    final k = full ? G.gold2 : G.orange;
    return Container(
      key: const ValueKey('gr_fire'),
      height: Plain.h(36),
      padding: const EdgeInsets.fromLTRB(8, 0, 10, 0),
      decoration: ShapeDecoration(
        shape: SlantBorder(slant: 8, side: BorderSide(color: k.withValues(alpha: .8), width: 1.2)),
        gradient: OpLinear(colors: [G.deep(k, .45), const Duo(0xE60E1226, 0xFFFFFDF6, 0xE6FFFFFF)]),
        shadows: full ? [OpGlow(color: k.withValues(alpha: .5), blurRadius: 10)] : null,
      ),
      child: Row(children: [
        Icon(Icons.local_fire_department_rounded, size: 20, color: k),
        const SizedBox(width: 5),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.f(full ? 'cx_fire_full' : 'cx_fire', {'a': done, 'b': total}), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12.5, color: G.lift(k, .35), height: 1.1)),
            const SizedBox(height: 3),
            Container(
              height: 4,
              color: C.hi.withValues(alpha: .10),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(widthFactor: v.clamp(0, 1), child: Container(decoration: BoxDecoration(gradient: OpLinear(colors: [G.orange, k]), boxShadow: [OpGlow(color: k, blurRadius: 4)]))),
            ),
          ]),
        ),
      ]),
    );
  }
}

