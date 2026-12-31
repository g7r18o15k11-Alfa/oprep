// ग्रुप की चैट (28 दिसं 2026): संदेशों की सूची + लिखने की पट्टी, एक ही विजेट में।
// साधारण ग्रुप (groups/{gid}) और शिक्षक का ग्रुप (batches/{bid}) दोनों [ChatRoom] देकर यही दिखाते हैं।
// हर संदेश पर ⋮ या लंबा दबाना: कॉपी · हटाएँ (अपना, या एडमिन/शिक्षक किसी का) · रिपोर्ट · ब्लॉक।
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/plain.dart';

import '../cloud/chat_room.dart';
import '../cloud/cloud_service.dart';
import '../cloud/doc_store.dart' show CloudError, cloudErrorKey;
import '../cloud/qa_service.dart';
import '../cloud/sync_logic.dart';
import '../cloud/together_service.dart';
import '../core/app_state.dart';
import '../screens/report_block.dart' show showReportSheet;
import 'common.dart';
import 'community_ui.dart';
import 'gfx/game.dart';

class ChatView extends StatefulWidget {
  const ChatView({super.key, required this.room, this.initial, this.onName, this.onLatest});
  final ChatRoom room;

  /// टेस्ट/golden: listener की जगह तय संदेश (नया पहले)
  final List<ChatMsg>? initial;

  /// लेखक का नाम छूने पर (छोटी प्रोफ़ाइल)। null = नाम केवल दिखता है
  final void Function(ChatMsg m)? onName;

  /// नए संदेश दिखे (पढ़ा हुआ मानने के लिए)
  final VoidCallback? onLatest;
  @override
  State<ChatView> createState() => ChatViewState();
}

class ChatViewState extends State<ChatView> {
  final text = TextEditingController();
  late final Stream<List<ChatMsg>> _stream =
      widget.initial != null ? Stream.value(widget.initial!) : AppScope.read(context).cloud.roomMessages(widget.room);

  /// सबसे नए 30 से पुराने, जो छात्र ने खोले (नया पहले)
  final List<ChatMsg> _older = [];
  final Set<String> _gone = {};
  bool _olderEnd = false, _olderBusy = false;

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  /// कोई इंतज़ार नहीं: लिखा पाठ तुरंत ख़ाली, भेजना पीछे; न जाए तो पाठ वापस
  Future<void> _send() async {
    final st = AppScope.read(context);
    final raw = text.text;
    if (raw.trim().isEmpty) return;
    final m = maskMessage(raw);
    text.clear();
    final e = await st.cloud.sendTo(widget.room, raw);
    if (!mounted) return;
    if (e == null) {
      if (m.phone || m.abuse) toast(context, st.s.t('ch_masked'));
    } else {
      if (text.text.isEmpty) text.text = raw;
      toast(context, st.s.f(e, {'s': st.cloud.secondsToNextMessage()}));
    }
  }

  Future<void> _loadOlder(DateTime? before) async {
    if (before == null || _olderBusy) return;
    final st = AppScope.read(context);
    setState(() => _olderBusy = true);
    final l = await st.cloud.olderMessages(widget.room, before);
    if (!mounted) return;
    setState(() {
      _olderBusy = false;
      if (l == null) return;
      _older.addAll(l);
      _olderEnd = l.length < CloudBudget.chatPage;
    });
    if (l == null) toast(context, st.s.t(st.cloud.lastError ?? 'cl_offline'));
  }

  Set<String> _blocked(AppState st) => {...TogetherService.of(st.cloud).blocked, ...QaService.of(st.cloud).blocked};

  Future<void> _menu(ChatMsg m) async {
    final st = AppScope.read(context);
    final s = st.s;
    final me = st.cloud.uid;
    final mine = m.uid == me;
    final canDel = widget.room.canDelete(me, m.uid);
    final r = await showCommSheet<String>(context, builder: (c) {
      Widget row(String id, IconData icon, Color k, String t, [String? sub]) => Padding(
            padding: const EdgeInsets.only(bottom: 5, right: 4),
            child: CommStrip(
              key: ValueKey('msg_$id'),
              color: k,
              height: sub == null ? 40 : 48,
              lead: CommHexIcon(icon, color: k, size: 26),
              title: s.t(t),
              sub: sub == null ? null : s.t(sub),
              trailing: StripGo(color: k),
              onTap: () => Navigator.pop(c, id),
            ),
          );
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CommHint('“${m.text}”', icon: Icons.format_quote_rounded, color: G.muted),
            row('copy', Icons.copy_rounded, G.cyan, 'gc_m_copy'),
            if (canDel) row('del', Icons.delete_rounded, G.red, 'gc_m_del', 'gc_m_del_s'),
            if (!mine && !m.deletedUser) ...[
              row('report', Icons.flag_rounded, G.orange, 'gc_m_report', 'gc_m_report_s'),
              row('block', Icons.block_rounded, G.red, 'gc_m_block', 'gc_m_block_s'),
            ],
          ]),
        ),
      );
    });
    if (r == null || !mounted) return;
    switch (r) {
      case 'copy':
        await Clipboard.setData(ClipboardData(text: [?m.q, m.text].join('\n')));
        if (mounted) toast(context, s.t('gc_copied'));
      case 'del':
        final e = await st.cloud.deleteMessage(widget.room, m.id);
        if (!mounted) return;
        if (e == null) setState(() => _gone.add(m.id));
        toast(context, s.t(e ?? 'gc_deleted'));
      case 'report':
        final ok = await showReportSheet(context, targetName: m.name, kind: 'message', target: m.uid, gid: widget.room.id, mid: m.id, quoted: m.text);
        if (ok && mounted) toast(context, s.t('ch_reported'));
      case 'block':
        await TogetherService.of(st.cloud).block(FriendRow(uid: m.uid, username: m.name, status: 'none'));
        if (!mounted) return;
        setState(() {});
        toast(context, s.t('fs_blocked'));
    }
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  String _dayLabel(DateTime d) {
    final st = AppScope.read(context);
    if (_sameDay(d, st.now)) return st.s.t('gc_today');
    if (_sameDay(d, st.now.subtract(const Duration(days: 1)))) return st.s.t('gc_yesterday');
    return '${d.day}/${d.month}/${d.year}';
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: StreamBuilder<List<ChatMsg>>(
            stream: _stream,
            builder: (context, snap) {
              final st = AppScope.of(context);
              final s = st.s;
              final live = snap.data;
              if (live == null || (snap.hasError && live.isEmpty)) {
                if (!snap.hasError) return const Loading();
                final e = snap.error;
                // हटाए जाते ही सर्वर पढ़ना बंद कर देता है: "नियम" वाली पंक्ति नहीं, सीधी बात
                final gone = e is CloudError && e.code == 'permission-denied';
                return EmptyNote(s.t(gone ? 'gc_gone' : e is CloudError ? cloudErrorKey(e) : 'cl_offline'), icon: gone ? Icons.group_off_rounded : Icons.cloud_off_rounded);
              }
              if (widget.onLatest != null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? widget.onLatest!() : null);
              final seen = <String>{};
              final all = [for (final m in [...live, ..._older]) if (!_gone.contains(m.id) && seen.add(m.id)) m];
              final bl = _blocked(st);
              final ms = [for (final m in all) if (!bl.contains(m.uid)) m];
              final hidden = all.length - ms.length;
              if (all.isEmpty) return EmptyNote(s.t('ch_empty_room'), icon: Icons.forum_outlined);
              final more = live.length >= CloudBudget.chatPage || _older.isNotEmpty;
              return ListView.builder(
                key: const ValueKey('chat_list'),
                reverse: true,
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                itemCount: ms.length + 1,
                itemBuilder: (context, i) {
                  if (i == ms.length) {
                    return Column(mainAxisSize: MainAxisSize.min, children: [
                      if (more && !_olderEnd)
                        CommChipBtn(key: const ValueKey('chat_older'), label: s.t('gc_older'), color: CommPalette.of().accent, filled: false, icon: _olderBusy ? Icons.hourglass_top_rounded : Icons.expand_less_rounded, onTap: () => _loadOlder(all.last.at))
                      else if (more)
                        Text(s.t('gc_older_end'), style: const TextStyle(fontFamily: 'Mukta', fontSize: 12, color: C.muted)),
                      if (hidden > 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(s.f('gc_hidden', {'n': hidden}), key: const ValueKey('chat_hidden'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontSize: 12, color: C.muted)),
                        ),
                    ]);
                  }
                  final m = ms[i];
                  final up = i + 1 < ms.length ? ms[i + 1] : null; // इससे पुराना, ऊपर वाला
                  final newDay = m.at != null && (up?.at == null || !_sameDay(m.at!, up!.at!));
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (newDay) _DayMark(_dayLabel(m.at!)),
                    _Bubble(
                      m: m,
                      room: widget.room,
                      mine: m.uid == st.cloud.uid,
                      showName: newDay || up?.uid != m.uid,
                      onMenu: () => _menu(m),
                      onName: widget.onName == null || m.deletedUser ? null : () => widget.onName!(m),
                    ),
                  ]);
                },
              );
            },
          ),
        ),
        _Composer(room: widget.room, text: text, onSend: _send),
      ]);
}

class _DayMark extends StatelessWidget {
  const _DayMark(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 6),
        // सीधे पन्ने पर है (पट्टी पर नहीं), इसलिए .pg
        child: Center(child: Text(label, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: C.muted.pg, height: 1.3))),
      );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.m, required this.room, required this.mine, required this.showName, required this.onMenu, this.onName});
  final ChatMsg m;
  final ChatRoom room;
  final bool mine, showName;
  final VoidCallback onMenu;
  final VoidCallback? onName;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final pal = CommPalette.of();
    final owner = m.uid == room.owner;
    final name = m.deletedUser ? s.t('ch_deleted_user') : '${room.atNames ? '@' : ''}${m.name}';
    final k = mine ? pal.accent : commColorFor(m.name);
    final bubble = GestureDetector(
      onLongPress: onMenu,
      child: Container(
        margin: EdgeInsets.only(bottom: 5, top: showName ? 2 : 0),
        padding: const EdgeInsets.fromLTRB(11, 5, 6, 5),
        decoration: ShapeDecoration(
          shape: ChamferShape(cut: 8, side: BorderSide(color: k.withValues(alpha: .55), width: 1)),
          gradient: OpLinear(colors: mine ? [G.deep(k, .45), G.deep(k, .30)] : [const Duo(0xF0151A36, 0xF0F4EBD3, 0xF0F3F6FA), const Duo(0xF0101428, 0xF0FFFDF6, 0xF0FFFFFF)]),
        ),
        child: IntrinsicWidth(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (!mine && showName)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onName,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (owner && !m.deletedUser) ...[CommTag(s.t(room.ownerTag ? 'gc_teacher' : 'gc_admin'), color: G.gold2), const SizedBox(width: 5)],
                  Flexible(child: Text(name, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontSize: 12, fontWeight: FontWeight.w800, color: m.deletedUser ? C.faint : G.readable(G.lift(k, .2)), height: 1.25))),
                ]),
              ),
            if (m.q != null) McqCard(m.q!, key: ValueKey('msg_q_${m.id}')),
            Text(m.text, style: const TextStyle(fontFamily: 'Mukta', fontSize: 15, color: C.hi, height: 1.35)),
            // समय + ⋮ (रिपोर्ट/ब्लॉक/हटाना यहीं; दिखने में छोटा, छूने में पूरी पट्टी)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onMenu,
              child: Semantics(
                button: true,
                label: s.t('gc_menu'),
                child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  const SizedBox(width: 40, height: 20),
                  if (m.at != null) Text('${m.at!.hour.toString().padLeft(2, '0')}:${m.at!.minute.toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 10.5, color: Duo(0xFF8A94B8, 0xFF515C85, 0xFF56657A))),
                  Icon(Icons.more_vert_rounded, key: ValueKey('msg_menu_${m.id}'), size: 16, color: const Duo(0xFF8A94B8, 0xFF515C85, 0xFF56657A)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .80), child: bubble),
    );
  }
}

/// चैट में आया MCQ: बाईं रंगीन रेखा के साथ प्रश्न और विकल्प (उत्तर नहीं, ताकि साथी सोचें)
class McqCard extends StatelessWidget {
  const McqCard(this.q, {super.key, this.maxLines});
  final String q;
  final int? maxLines;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 3, bottom: 5, right: 5),
        padding: const EdgeInsets.fromLTRB(9, 5, 8, 6),
        decoration: const BoxDecoration(
          color: Duo(0x33000000, 0xFFFFFDF6, 0xFFFFFFFF),
          border: BorderDirectional(start: BorderSide(color: G.gold2, width: 3)),
        ),
        child: Text(q, maxLines: maxLines, overflow: maxLines == null ? null : TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontSize: 14, fontWeight: FontWeight.w600, color: C.hi, height: 1.4)),
      );
}

class _Composer extends StatelessWidget {
  const _Composer({required this.room, required this.text, required this.onSend});
  final ChatRoom room;
  final TextEditingController text;
  final VoidCallback onSend;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final pal = CommPalette.of();
    if (!room.canWrite(st.cloud.uid)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
        child: CommHint(s.t(room.frozen ? 'gc_frozen' : 'gc_owner_only'), key: const ValueKey('chat_locked'), icon: Icons.lock_rounded, color: G.orange),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: TextField(
            key: const ValueKey('chat_field'),
            controller: text,
            maxLength: 300,
            minLines: 1,
            maxLines: 4,
            style: const TextStyle(fontFamily: 'Mukta', fontSize: 15, color: C.hi),
            decoration: commInputDeco(s.t('ch_hint'), counter: ''),
          ),
        ),
        const SizedBox(width: 6),
        Semantics(
          button: true,
          label: s.t('gc_share'),
          excludeSemantics: true,
          child: OpGesture(
            key: const ValueKey('chat_send'),
            behavior: HitTestBehavior.opaque,
            onTap: onSend,
            child: Container(
              width: 50,
              height: 44,
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 8, side: BorderSide(color: pal.accent, width: 1.2)),
                gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [opShade(pal.accent, Colors.white, .25), pal.accent]),
              ),
              child: Icon(Icons.send_rounded, size: 21, color: G.onFill(pal.accent)),
            ),
          ),
        ),
      ]),
    );
  }
}
