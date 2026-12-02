// v0.3.2 (निदेशक): "मैंने दोस्त बना लिया, पर साथ पढ़ें कैसे?" — मित्र-सूची साफ़ (स्थिति-बिंदु, "अभी पढ़ रहा: X",
// "साथ पढ़ें" बटन) + नाम छूते ही सादा पत्रक: 📚 साथ पढ़ें · ⚔️ Coin Loot चैलेंज · 🏆 मुक़ाबला · हटाएँ/रोकें।
// साथ-पढ़ाई Study Room में चलती है (TogetherCard): "आप 25 मि · राहुल 22 मि 🟢", ग्रुप-चैट, ख़त्म → दोनों को सार।
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../cloud/cloud_service.dart';
import '../cloud/together_service.dart';
import '../content/models.dart';
import '../core/app_state.dart';
import '../integrations.dart';
import '../widgets/common.dart';
import '../widgets/photo_avatar.dart';
import '../engine/study_pick.dart' show StudyPick;
import 'challenges.dart' show startLiveChallenge;
import 'cloud_ui.dart' show GroupChatScreen, levelRing;
import 'person_sheet.dart';
import 'shell.dart';
import 'notes.dart' show NotesScreen;
import 'study_finder.dart';

TogetherService togetherOf(BuildContext context) => TogetherService.of(AppScope.read(context).cloud);

/// "आज 1 घं 20 मि" / "20 मि"
String fmtMinutes(AppState st, int m) => m >= 60 ? st.s.f('h_min', {'h': m ~/ 60, 'm': m % 60}) : st.s.f('only_min', {'m': m});

/// सूची/पत्रक की स्थिति-पंक्ति: (बिंदु का रंग, पाठ)
(Color, String) friendLine(AppState st, FriendRow f, FriendStatus? p) {
  final s = st.s;
  if (f.status != 'ok') return (C.faint, s.t('fr_${f.status}'));
  if (p == null) return (C.faint, s.t('fr_ok'));
  final now = st.now;
  if (p.liveAt(now)) {
    final sub = p.subject(st.lang);
    return (C.easy, sub.isEmpty ? s.t('fs_live') : s.f('fs_live_subj', {'s': sub}));
  }
  final today = p.todayAt(now);
  if (today > 0) return (C.medium, s.f('fs_today', {'t': fmtMinutes(st, today)}));
  if (p.lastActive != null) return (C.faint, s.f('fs_last', {'t': agoText(st, now.difference(p.lastActive!))}));
  return (C.faint, s.t('fr_ok'));
}

String agoText(AppState st, Duration d) {
  final s = st.s;
  if (d.inMinutes < 60) return s.f('ago_min', {'n': d.inMinutes.clamp(1, 59)});
  if (d.inHours < 24) return s.f('ago_h', {'n': d.inHours});
  return s.f('ago_d', {'n': d.inDays});
}

Widget friendAvatar(int level, List<String> equipped, double size) => Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: levelRing(level), width: 2)),
      child: ClipOval(child: Integrations.avatar(level: level, size: size, equipped: equipped.toSet(), animate: false)),
    );

// ------------------------------------------------------------ सूची

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key, this.initial, this.initialStatus});

  /// टेस्ट/golden: नेटवर्क की जगह तय सूची
  final List<FriendRow>? initial;
  final Map<String, FriendStatus>? initialStatus;
  @override
  State<FriendsScreen> createState() => FriendsScreenState();
}

class FriendsScreenState extends State<FriendsScreen> {
  late Future<(List<FriendRow>, Map<String, FriendStatus>)> _f = _load();

  Future<(List<FriendRow>, Map<String, FriendStatus>)> _load() async {
    if (widget.initial != null) return (widget.initial!, widget.initialStatus ?? const <String, FriendStatus>{});
    final st = AppScope.read(context);
    final tg = TogetherService.of(st.cloud);
    final l = [for (final f in await st.cloud.friends()) if (!tg.blocked.contains(f.uid)) f];
    // पहले मित्र, फिर आए अनुरोध, फिर भेजे
    l.sort((a, b) => _rank(a.status).compareTo(_rank(b.status)));
    return (l, await tg.statuses(l));
  }

  static int _rank(String s) => switch (s) { 'ok' => 0, 'in' => 1, _ => 2 };

  void _reload() => setState(() => _f = _load());

  Future<void> _add() async {
    final st = AppScope.read(context);
    final s = st.s;
    final u = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.t('fr_add')),
        content: TextField(controller: u, decoration: InputDecoration(prefixText: '@', labelText: s.t('un_label'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(s.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(s.t('fr_send'))),
        ],
      ),
    );
    if (ok != true) return;
    final e = await st.cloud.requestFriend(u.text);
    if (mounted) toast(context, s.t(e ?? 'fr_sent'));
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('fr_title'))),
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.person_add_rounded), label: Text(s.t('fr_add'))),
      body: FutureBuilder<(List<FriendRow>, Map<String, FriendStatus>)>(
        future: _f,
        builder: (context, snap) {
          if (!snap.hasData) return const Loading();
          final (l, stat) = snap.data!;
          final mine = MyPhotoBox(fallback: friendAvatar(st.coins.levelIndex, st.coins.equippedSet.toList(), 48));
          if (l.isEmpty) return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 90), children: [mine, const SizedBox(height: 16), EmptyNote(s.t('fr_none'), icon: Icons.people_outline_rounded)]);
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 90), children: [
            // v0.3.7 मेरी फ़ोटो — सिर्फ़ आपसी दोस्तों को
            mine,
            const SizedBox(height: 10),
            Text(s.t('fr_tap_hint'), style: small),
            const SizedBox(height: 8),
            for (final f in l) ...[FriendTile(f: f, status: stat[f.uid], onChanged: _reload), const SizedBox(height: 8)],
          ]);
        },
      ),
    );
  }
}

/// एक पंक्ति: अवतार-बिंदु · @नाम · स्थिति · [📚 साथ पढ़ें] (मित्र हों तो) / [स्वीकारें]
class FriendTile extends StatelessWidget {
  const FriendTile({super.key, required this.f, this.status, this.onChanged});
  final FriendRow f;
  final FriendStatus? status;
  final VoidCallback? onChanged;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final (dot, line) = friendLine(st, f, status);
    final ok = f.status == 'ok';
    final avatar = Stack(clipBehavior: Clip.none, children: [
      // v0.3.7: आपसी दोस्त की फ़ोटो (हो तो)
      Builder(builder: (context) {
        final letter = CircleAvatar(radius: 20, backgroundColor: C.tint(C.notes, .25), child: Text(f.username.isEmpty ? '?' : f.username[0].toUpperCase(), style: ts(17, w: FontWeight.w800, c: C.notes)));
        return f.status == 'ok' ? FriendPhotoOr(uid: f.uid, size: 40, fallback: letter) : letter;
      }),
      Positioned(right: -1, bottom: -1, child: Container(width: 13, height: 13, decoration: BoxDecoration(color: dot, shape: BoxShape.circle, border: Border.all(color: C.card, width: 2)))),
    ]);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('@${f.username}', maxLines: 1, overflow: TextOverflow.ellipsis, style: h3),
      const SizedBox(height: 2),
      Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(13.5, c: dot == C.easy ? C.greenText : C.muted, h: 1.3)),
      // v0.3.3: निवेदन के साथ चुनौती भी
      if (f.challenge && f.status != 'ok')
        Text(s.t(f.status == 'in' ? 'fr_with_ch_in' : 'fr_with_ch_out'), key: ValueKey('fr_ch_${f.uid}'), style: ts(13, w: FontWeight.w800, c: C.mock, h: 1.3)),
    ]);
    final Widget action = ok
        ? SizedBox(
            height: 44,
            child: FilledButton.icon(
              key: ValueKey('fr_together_${f.uid}'),
              style: FilledButton.styleFrom(backgroundColor: C.lime, foregroundColor: C.bg, padding: const EdgeInsets.symmetric(horizontal: 12), textStyle: ts(14, w: FontWeight.w800)),
              onPressed: () => startTogetherFlow(context, f),
              icon: const Icon(Icons.menu_book_rounded, size: 18),
              label: Text(s.t('tg_btn_short')),
            ),
          )
        : f.status == 'in'
            ? TextButton(
                onPressed: () async {
                  await st.cloud.acceptFriend(f);
                  onChanged?.call();
                },
                child: Text(s.t('fr_accept')))
            : IconButton(
                tooltip: s.t('fr_remove'),
                icon: const Icon(Icons.close_rounded, color: C.muted),
                onPressed: () async {
                  await st.cloud.removeFriend(f);
                  onChanged?.call();
                },
              );
    return Box(
      key: ValueKey('fr_row_${f.uid}'),
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      onTap: ok ? () => showFriendSheet(context, f, status: status, onChanged: onChanged) : null,
      child: LayoutBuilder(builder: (context, c) {
        // पतली स्क्रीन (320): नाम/स्थिति पूरे दिखें — "साथ पढ़ें" बटन नीचे पूरी चौड़ाई में
        final narrow = ok && c.maxWidth < 300;
        // v0.3.6: दोस्त को सीधे लाइव चैलेंज (भेजने की sheet इसी दोस्त के साथ)
        final duel = ok
            ? IconButton(
                key: ValueKey('fr_challenge_${f.uid}'),
                tooltip: s.t('ch_btn'),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: const Icon(Icons.sports_kabaddi_rounded, color: C.mock),
                onPressed: () => startLiveChallenge(context, friend: f),
              )
            : null;
        final row = Row(children: [avatar, const SizedBox(width: 12), Expanded(child: text), ?duel, if (!narrow) ...[const SizedBox(width: 6), action]]);
        if (!narrow) return row;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [row, const SizedBox(height: 8), action]);
      }),
    );
  }
}

// ------------------------------------------------------------ पत्रक: person_sheet.dart (लीडरबोर्ड और मित्र — एक ही component)

Future<void> showFriendSheet(BuildContext context, FriendRow f, {FriendStatus? status, VoidCallback? onChanged}) =>
    showPersonSheet(context, uid: f.uid, username: f.username, friend: f, onChanged: onChanged);

// ------------------------------------------------------------ साथ पढ़ाई शुरू

/// 1) टॉपिक चुनें (साझा topic picker) → 2) ग्रुप/न्योता → 3) Study Room में टाइमर
Future<void> startTogetherFlow(BuildContext context, FriendRow f) async {
  final st = AppScope.read(context);
  final s = st.s;
  final exam = st.exam;
  if (!st.examAvailable(exam)) {
    toast(context, s.t('no_questions'));
    return;
  }
  final m = await st.repo.manifest(exam);
  if (!context.mounted) return;
  final pick = await showModalBottomSheet<StudyPick>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => TogetherTopicSheet(exam: exam, m: m, friend: f),
  );
  if (pick == null || !context.mounted) return;
  final topic = pick.topic?.name(st.lang) ?? pick.chapter?.name(st.lang) ?? pick.subject.name(st.lang);
  final topicId = pick.topic?.id ?? pick.chapter?.id ?? pick.subject.id;
  final e = await TogetherService.of(st.cloud).start(f, topic: topic, topicId: topicId, exam: exam);
  if (!context.mounted) return;
  if (e != null) {
    toast(context, s.t(e));
    return;
  }
  if (!st.room.active) st.room.start(50 * 60);
  toast(context, s.f('tg_invited', {'u': f.username}));
  // फ़्रेंड-स्क्रीन से हों तो वापस shell, फिर Study Room टैब (दोस्त के "जुड़ें" दबाते ही दोनों फ़ोन पर वही नोट्स —
  // TogetherService.onLive → openTogetherTopic, invite_popups.dart)
  Navigator.of(context).popUntil((r) => r.isFirst);
  HomeShell.goTab(navigatorKey.currentContext ?? context, 2);
}

/// v0.3.7 (निदेशक): साथ-पढ़ाई शुरू होते ही दोनों फ़ोन पर वही पन्ना — टॉपिक हो तो सीधे उसके नोट्स; भाग/विषय हो तो पढ़ाई टैब
/// उसी चुनाव पर। कोई और क़दम नहीं। (v0.3.6 में popup के context से HomeShell नहीं मिलता था — इसलिए "कुछ नहीं खुला"।)
Future<void> openTogetherTopic(BuildContext context, {required String exam, required String topicId}) async {
  final st = AppScope.read(context);
  final fallback = Navigator.maybeOf(context);
  if (!st.room.active) st.room.start(50 * 60);
  final m = st.examAvailable(exam) ? await st.repo.manifest(exam) : null;
  final nav = navigatorKey.currentState ?? fallback;
  if (nav == null) return;
  final t = m?.topicById[topicId];
  if (t != null) {
    st.setStudyFinder(exam, {...?st.studyFinder[exam], 'sub': t.chapter.subject.id, 'ch': t.chapter.id, 'tp': t.id});
    nav.popUntil((r) => r.isFirst);
    await nav.push(page(NotesScreen(exam: exam, topic: t)));
    return;
  }
  final ch = m?.chapterById[topicId];
  final sub = ch?.subject.id ?? (m?.subject(topicId)?.id);
  if (sub != null) st.setStudyFinder(exam, {...?st.studyFinder[exam], 'sub': sub, 'ch': ?ch?.id});
  nav.popUntil((r) => r.isFirst);
  HomeShellState.current?.setTab(1);
}

class TogetherTopicSheet extends StatefulWidget {
  const TogetherTopicSheet({super.key, required this.exam, required this.m, required this.friend});
  final String exam;
  final Manifest m;
  final FriendRow friend;
  @override
  State<TogetherTopicSheet> createState() => _TogetherTopicSheetState();
}

class _TogetherTopicSheetState extends State<TogetherTopicSheet> {
  late FinderSel sel = FinderSel.fromJson(AppScope.read(context).studyFinder[widget.exam]);
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final pick = sel.resolve(widget.m);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(s.f('tg_pick_t', {'u': widget.friend.username}), style: h2),
          const SizedBox(height: 4),
          Text(s.t('tg_pick_s'), style: small),
          const SizedBox(height: 12),
          StudyPicker(exam: widget.exam, m: widget.m, sel: sel, pick: pick, onChanged: (v) {
            setState(() => sel = v);
            st.setStudyFinder(widget.exam, v.toJson());
          }),
          const SizedBox(height: 14),
          PrimaryBtn(s.t('tg_send'), key: const ValueKey('tg_send'), icon: Icons.send_rounded, onPressed: () => Navigator.pop(context, pick)),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------ न्योता-पट्टी (Home / Study Room)

class TogetherInviteBanner extends StatelessWidget {
  const TogetherInviteBanner({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    if (!st.cloud.signedIn) return const SizedBox.shrink();
    final tg = TogetherService.of(st.cloud);
    return ListenableBuilder(
      listenable: tg,
      builder: (context, _) {
        final inv = tg.invites;
        if (inv.isEmpty || tg.active) return const SizedBox.shrink();
        final i = inv.first;
        final s = st.s;
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Glass(
            key: const ValueKey('tg_invite_banner'),
            accent: C.lime,
            glow: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Icon(Icons.group_rounded, color: C.lime),
                const SizedBox(width: 10),
                Expanded(child: Text(s.f('tg_inv_title', {'u': i.name}), style: ts(16, w: FontWeight.w800, h: 1.3))),
              ]),
              const SizedBox(height: 4),
              Text(s.f('tg_inv_body', {'t': i.topic}), style: small),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: PrimaryBtn(s.t('tg_join'), key: const ValueKey('tg_join'), icon: Icons.play_arrow_rounded, onPressed: () => acceptTogether(context, i)),
                ),
                const SizedBox(width: 8),
                TonalBtn(s.t('tg_later'), color: C.muted, expand: false, onPressed: () => tg.decline(i)),
              ]),
            ]),
          ),
        );
      },
    );
  }
}

Future<void> acceptTogether(BuildContext context, TogetherInvite i) async {
  final st = AppScope.read(context);
  final e = await TogetherService.of(st.cloud).accept(i);
  if (!context.mounted) return;
  if (e != null) {
    toast(context, st.s.t(e));
    return;
  }
  // उसी टॉपिक के नोट्स — सीधे (मेज़बान के फ़ोन पर भी वही, TogetherService.onLive से)
  await openTogetherTopic(context, exam: i.exam, topicId: i.topicId);
}

// ------------------------------------------------------------ Study Room: चालू साथ-पढ़ाई

class TogetherCard extends StatefulWidget {
  const TogetherCard({super.key});
  @override
  State<TogetherCard> createState() => _TogetherCardState();
}

class _TogetherCardState extends State<TogetherCard> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    final tg = togetherOf(context);
    unawaited(tg.refreshSession(force: true));
    // कार्ड दिखे तब तक हर मिनट मित्र की स्थिति (1 read + सत्र 1 read)
    _t = Timer.periodic(const Duration(seconds: 60), (_) {
      if (mounted && TickerMode.valuesOf(context).enabled) unawaited(tg.refreshSession());
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final tg = togetherOf(context);
    return ListenableBuilder(
      listenable: tg,
      builder: (context, _) {
        final sum = tg.summary;
        if (sum != null) return TogetherSummaryCard(sum: sum, onClose: tg.clearSummary);
        final ses = tg.session;
        if (ses == null || ses.state == 'done') return const SizedBox.shrink();
        final p = tg.partner;
        final live = p != null && p.tg == ses.gid && p.liveAt(st.now);
        final waiting = ses.state == 'invited';
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Glass(
            key: const ValueKey('tg_card'),
            accent: C.ol,
            glow: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Icon(Icons.group_rounded, color: C.ol, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(s.f('tg_title', {'u': ses.partnerName}), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16, w: FontWeight.w800))),
              ]),
              const SizedBox(height: 2),
              Row(children: [
                const Icon(Icons.place_rounded, size: 15, color: C.muted),
                const SizedBox(width: 2),
                Expanded(child: Text(ses.topic, maxLines: 1, overflow: TextOverflow.ellipsis, style: small)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _Timer(label: s.t('fs_you'), min: tg.myMin, live: st.tracker.counting, color: C.ol)),
                const SizedBox(width: 10),
                Expanded(child: _Timer(label: '@${ses.partnerName}', min: tg.partnerMin(), live: live, color: C.mock, waiting: waiting ? s.t('tg_waiting') : null)),
              ]),
              const SizedBox(height: 8),
              Text(
                waiting ? s.t('tg_waiting_s') : s.f('tg_line', {'a': fmtMinutes(st, tg.myMin), 'u': ses.partnerName, 'b': fmtMinutes(st, tg.partnerMin())}),
                key: const ValueKey('tg_line'),
                style: ts(14.5, w: FontWeight.w700, h: 1.35),
              ),
              const SizedBox(height: 10),
              TonalBtn(s.t('tg_chat'), color: C.notes, icon: Icons.chat_rounded, onPressed: () {
                final g = st.cloud.groups.where((g) => g.id == ses.gid).firstOrNull;
                if (g != null) Navigator.push(context, page(GroupChatScreen(group: g)));
              }),
              const SizedBox(height: 8),
              TonalBtn(s.t('tg_end'), key: const ValueKey('tg_end'), color: C.muted, icon: Icons.stop_rounded, onPressed: () async {
                final ok = await confirm(context, s.t('tg_end_q'), s.t('tg_end_b'), s.t('tg_end'));
                if (ok) await tg.finish();
              }),
              Padding(padding: const EdgeInsets.only(top: 6), child: Text(s.t('tg_chat_rule'), style: tiny)),
            ]),
          ),
        );
      },
    );
  }
}

class _Timer extends StatelessWidget {
  const _Timer({required this.label, required this.min, required this.live, required this.color, this.waiting});
  final String label;
  final int min;
  final bool live;
  final Color color;
  final String? waiting;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(color: C.tint(color, .12), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withValues(alpha: .5))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (live) PulseDot(color: C.easy, size: 8) else Container(width: 8, height: 8, decoration: const BoxDecoration(color: C.faint, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13, c: C.muted, w: FontWeight.w700))),
        ]),
        const SizedBox(height: 2),
        Text(waiting ?? fmtMinutes(st, min), maxLines: 1, overflow: TextOverflow.ellipsis, style: waiting != null ? ts(14, c: C.muted, w: FontWeight.w700) : numStyle(22, color: color)),
      ]),
    );
  }
}

class TogetherSummaryCard extends StatelessWidget {
  const TogetherSummaryCard({super.key, required this.sum, required this.onClose});
  final TogetherSummary sum;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Glass(
        key: const ValueKey('tg_summary'),
        accent: C.gold,
        glow: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.celebration_rounded, color: C.gold),
            const SizedBox(width: 8),
            Expanded(child: Text(s.f('tg_sum_t', {'u': sum.partnerName}), style: ts(16, w: FontWeight.w800, c: C.gold))),
            IconButton(onPressed: onClose, icon: const Icon(Icons.close_rounded, color: C.muted), tooltip: s.t('close')),
          ]),
          Text(sum.topic, style: small),
          const SizedBox(height: 8),
          Text(s.f('tg_sum_line', {'a': fmtMinutes(st, sum.myMin), 'u': sum.partnerName, 'b': fmtMinutes(st, sum.partnerMin), 't': fmtMinutes(st, sum.totalMin)}),
              style: ts(15, w: FontWeight.w700, h: 1.4)),
        ]),
      ),
    );
  }
}
