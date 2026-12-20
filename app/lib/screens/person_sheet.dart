// v0.3.2 (निदेशक): लीडरबोर्ड पर किसी को छूते ही "प्रोफ़ाइल-कार्ड" — उनकी शान दिखे (सही होड़ जगे)।
// एक ही component: लीडरबोर्ड (चबूतरा, रैंक-पट्टियाँ, Home/साथी की झलक) और मित्र-सूची, दोनों यही खोलते हैं।
// निजता (बाध्यकारी): सिर्फ़ सार्वजनिक प्रोफ़ाइल — username, अवतार, परीक्षा, लेवल, सिक्के/रैंक, ज़िला, राज्य,
// बिल्ले, लगातार दिन। मॉक-अंक, जन्मतिथि, श्रेणी, लंबाई, वज़न, ईमेल कभी नहीं (वे users/{uid} में हैं ही नहीं)।
// "अभी क्या पढ़ रहा" सिर्फ़ आपसी मित्रों को (friendStatus नियम)।
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:oprep_avatar/oprep_avatar.dart' show LevelSystem;

import '../cloud/cloud_service.dart';
import '../cloud/doc_store.dart';
import '../cloud/sync_logic.dart';
import '../cloud/together_service.dart';
import '../core/app_state.dart';
import '../widgets/common.dart';
import '../widgets/photo_avatar.dart';
import '../widgets/progress/achievements.dart';
import '../widgets/progress/badges.dart';
import 'challenges.dart';
import 'coinloot.dart' show CreateLootScreen;
import 'report_block.dart' show showBlockOrReport;
import 'friends.dart';
import 'shell.dart';

/// सार्वजनिक प्रोफ़ाइल (users/{uid}) — सिर्फ़ ये खाने पढ़े जाते हैं
class PublicProfile {
  const PublicProfile({
    required this.uid,
    required this.username,
    this.district = '',
    this.state = '',
    this.exams = const [],
    this.level = 0,
    this.equipped = const [],
    this.earned = 0,
    this.badges = const [],
    this.streak = 0,
  });
  final String uid, username, district, state;
  final List<String> exams, equipped, badges;
  final int level, earned, streak;

  static PublicProfile from(String uid, Map<String, dynamic>? d, {String fallbackName = ''}) => PublicProfile(
        uid: uid,
        username: '${d?['username'] ?? fallbackName}',
        district: '${d?['district'] ?? ''}',
        state: '${d?['state'] ?? ''}',
        exams: [for (final x in (d?['exams'] as List? ?? const [])) '$x'],
        level: (d?['level'] as num? ?? 0).toInt(),
        equipped: [for (final x in (d?['equipped'] as List? ?? const [])) '$x'],
        earned: (d?['earnedCoins'] as num? ?? 0).toInt(),
        badges: [for (final x in (d?['achievements'] as List? ?? const [])) if (badgeDef('$x') != null) '$x'],
        streak: (d?['streak'] as num? ?? 0).toInt(),
      );
}

/// कार्ड का पूरा डेटा
class PersonData {
  const PersonData({required this.profile, this.friend, this.status, this.weekCoins, this.rank, this.myRank, this.myWeekCoins, this.inviteGroup});
  final PublicProfile profile;

  /// मेरी सूची में यह व्यक्ति (null = कोई रिश्ता नहीं)
  final FriendRow? friend;

  /// सिर्फ़ आपसी मित्र हों तो (friendStatus)
  final FriendStatus? status;
  final int? weekCoins, rank, myRank, myWeekCoins;

  /// मेरा ग्रुप जिसका मैं मेज़बान हूँ, जिसमें जगह है और यह व्यक्ति नहीं
  final GroupInfo? inviteGroup;
  bool get mutual => friend?.status == 'ok';
}

/// [row] लीडरबोर्ड से (रैंक/इस सप्ताह के सिक्के), [friend] मित्र-सूची से
Future<PersonData> loadPerson(AppState st, {required String uid, String username = '', BoardRow? row, BoardView? board, FriendRow? friend}) async {
  final cloud = st.cloud;
  Map<String, dynamic>? u;
  try {
    u = await cloud.store?.get('users/$uid');
  } on CloudError {
    u = null;
  }
  final p = PublicProfile.from(uid, u, fallbackName: username.isNotEmpty ? username : (row?.username ?? friend?.username ?? ''));
  var f = friend;
  if (f == null && uid != cloud.uid) {
    f = (await cloud.friends()).where((x) => x.uid == uid).firstOrNull;
  }
  final tg = TogetherService.of(cloud);
  final status = f?.status == 'ok' ? await tg.statusOf(uid) : null;
  int? week = row?.coins, rank = row?.rank, myRank = board?.myRank, myWeek = board?.myCoins;
  if (row == null && uid != cloud.uid) {
    final c = f == null ? null : await tg.card(f);
    week = c?.theirWeek;
    myWeek = c?.myWeek;
  }
  GroupInfo? g;
  if (uid != cloud.uid) {
    final gs = cloud.groups.isEmpty ? await cloud.loadGroups() : cloud.groups;
    g = gs.where((x) => x.host == cloud.uid && x.members.length < 10 && !x.members.contains(uid)).firstOrNull;
  }
  return PersonData(profile: p, friend: f, status: status, weekCoins: week, rank: rank, myRank: myRank, myWeekCoins: myWeek, inviteGroup: g);
}

Future<void> showPersonSheet(BuildContext context, {required String uid, String username = '', BoardRow? row, BoardView? board, FriendRow? friend, PersonData? data, VoidCallback? onChanged}) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => PersonSheet(uid: uid, username: username, row: row, board: board, friend: friend, data: data, onChanged: onChanged),
    );

class PersonSheet extends StatefulWidget {
  const PersonSheet({super.key, required this.uid, this.username = '', this.row, this.board, this.friend, this.data, this.onChanged});
  final String uid, username;
  final BoardRow? row;
  final BoardView? board;
  final FriendRow? friend;

  /// टेस्ट/golden: नेटवर्क की जगह तैयार डेटा
  final PersonData? data;
  final VoidCallback? onChanged;
  @override
  State<PersonSheet> createState() => PersonSheetState();
}

class PersonSheetState extends State<PersonSheet> {
  late Future<PersonData> _f = _load();
  bool showVs = false;
  Future<PersonData> _load() =>
      widget.data != null ? Future.value(widget.data!) : loadPerson(AppScope.read(context), uid: widget.uid, username: widget.username, row: widget.row, board: widget.board, friend: widget.friend);
  void _reload() => setState(() => _f = _load());

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return SafeArea(
      child: FutureBuilder<PersonData>(
        future: _f,
        builder: (context, snap) {
          final d = snap.data;
          if (d == null) return const SizedBox(height: 240, child: Loading());
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              _Header(d: d),
              const SizedBox(height: 10),
              if (d.profile.badges.isNotEmpty) ...[_Badges(ids: d.profile.badges), const SizedBox(height: 10)],
              if (d.profile.uid == st.cloud.uid) ..._mine(context, d) else ..._theirs(context, d),
            ]),
          );
        },
      ),
    );
  }

  List<Widget> _mine(BuildContext context, PersonData d) {
    final s = AppScope.read(context).s;
    return [
      // v0.3.7 दोस्तों वाली फ़ोटो (सिर्फ़ आपसी दोस्तों को)
      MyPhotoBox(fallback: friendAvatar(d.profile.level, d.profile.equipped, 48)),
      const SizedBox(height: 10),
      Container(
        key: const ValueKey('ps_me'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: C.tint(C.ol, .12), borderRadius: BorderRadius.circular(12), border: Border.all(color: C.ol.withValues(alpha: .5))),
        child: Text(s.t('ps_this_is_you'), style: ts(15.5, w: FontWeight.w800, c: C.ol)),
      ),
      const SizedBox(height: 10),
      TonalBtn(s.t('ps_my_progress'), color: C.mock, icon: Icons.insights_rounded, onPressed: () {
        Navigator.of(context).popUntil((r) => r.isFirst);
        HomeShell.goTab(navigatorKey.currentContext ?? context, 4);
      }),
    ];
  }

  List<Widget> _theirs(BuildContext context, PersonData d) {
    final st = AppScope.read(context);
    final s = st.s;
    final f = d.friend;
    final p = d.profile;
    final out = <Widget>[];
    // 18 से कम: केवल तुलना (लीडरबोर्ड प्रदर्शन) + पढ़ाई; दोस्ती/चैलेंज/ग्रुप/Coin Loot बटन नहीं
    if (st.cloud.isMinor) {
      final c = _compare(st, d);
      if (c != null) out.add(Text(c, key: const ValueKey('ps_compare'), style: ts(15.5, w: FontWeight.w800, c: C.gold, h: 1.35)));
      out.add(const SizedBox(height: 8));
      out.add(const SizedBox(height: 8));
      final fs = f?.status;
      out.add(TonalBtn(
        switch (fs) { 'ok' => s.t('ps_friends'), 'out' => s.t('ps_req_sent'), 'in' => s.t('fr_accept'), _ => s.t('fr_send') },
        key: const ValueKey('ps_friend'),
        color: C.notes,
        icon: fs == 'ok' ? Icons.check_circle_rounded : Icons.person_add_rounded,
        onPressed: fs == 'ok' || fs == 'out'
            ? null
            : () async {
                final e = fs == 'in' ? ((await st.cloud.acceptFriend(f!)) ? null : (st.cloud.lastError ?? 'cl_offline')) : await st.cloud.requestFriend(p.username);
                if (context.mounted) toast(context, s.t(e ?? (fs == 'in' ? 'fr_ok' : 'fr_sent')));
                _reload();
                widget.onChanged?.call();
              },
      ));
      out.add(const SizedBox(height: 8));
      out.add(Text(s.t('cl_minor'), key: const ValueKey('ps_minor'), style: tiny));
      return out;
    }
    // मित्र हों तो "अभी पढ़ रहा है: इतिहास" / "आज 1 घं 20 मि पढ़ा"
    if (d.mutual) {
      final (dot, line) = friendLine(st, f!, d.status);
      out.add(Container(
        key: const ValueKey('fs_status'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: C.tint(dot, .12), borderRadius: BorderRadius.circular(12), border: Border.all(color: dot.withValues(alpha: .5))),
        child: Row(children: [
          if (dot == C.easy) PulseDot(color: dot) else Container(width: 10, height: 10, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
          const SizedBox(width: 10),
          Expanded(child: Text(line, style: ts(15, w: FontWeight.w700, h: 1.3))),
        ]),
      ));
      out.add(FriendPhotoActions(uid: p.uid, username: p.username));
      out.add(const SizedBox(height: 6));
    }
    // तुलना: "आप #14 हैं — इनसे 260 सिक्के पीछे" / "आप इनसे 40 सिक्के आगे!"
    final cmp = _compare(st, d);
    if (cmp != null) {
      out.add(Text(cmp, key: const ValueKey('ps_compare'), style: ts(15.5, w: FontWeight.w800, c: C.gold, h: 1.35)));
      out.add(const SizedBox(height: 8));
    }
    if (d.mutual) {
      out.add(PrimaryBtn(s.t('tg_btn'), key: const ValueKey('fs_together'), icon: Icons.menu_book_rounded, onPressed: () {
        Navigator.pop(context);
        startTogetherFlow(context, f!);
      }));
    } else {
      out.add(PrimaryBtn(s.t('ps_study_now'), key: const ValueKey('ps_study'), icon: Icons.play_arrow_rounded, onPressed: () {
        Navigator.of(context).popUntil((r) => r.isFirst);
        HomeShell.goTab(navigatorKey.currentContext ?? context, 1);
      }));
    }
    out.add(const SizedBox(height: 8));
    // v0.3.6 लाइव चैलेंज — सिर्फ़ आपसी मित्र; भेजने की sheet इसी दोस्त के साथ खुलती है
    if (d.mutual) {
      out.add(TonalBtn(s.t('ch_btn'), key: const ValueKey('ps_challenge'), color: C.mock, icon: Icons.sports_kabaddi_rounded, onPressed: () {
        Navigator.pop(context);
        startLiveChallenge(navigatorKey.currentContext ?? context, friend: f);
      }));
      out.add(const SizedBox(height: 8));
    }
    // मित्रता
    final fs = f?.status;
    out.add(TonalBtn(
      switch (fs) { 'ok' => s.t('ps_friends'), 'out' => s.t('ps_req_sent'), 'in' => s.t('fr_accept'), _ => s.t('fr_send') },
      key: const ValueKey('ps_friend'),
      color: C.notes,
      icon: fs == 'ok' ? Icons.check_circle_rounded : Icons.person_add_rounded,
      onPressed: fs == 'ok' || fs == 'out'
          ? null
          : () async {
              final e = fs == 'in' ? ((await st.cloud.acceptFriend(f!)) ? null : (st.cloud.lastError ?? 'cl_offline')) : await st.cloud.requestFriend(p.username);
              if (context.mounted) toast(context, s.t(e ?? (fs == 'in' ? 'fr_ok' : 'fr_sent')));
              _reload();
              widget.onChanged?.call();
            },
    ));
    if (d.inviteGroup != null) {
      out.add(const SizedBox(height: 8));
      out.add(TonalBtn(s.t('ps_group_invite'), key: const ValueKey('ps_group'), color: C.ol, icon: Icons.group_add_rounded, onPressed: () async {
        final e = await st.cloud.inviteByUsername(d.inviteGroup!, p.username);
        if (context.mounted) toast(context, s.t(e ?? 'gr_invited'));
        _reload();
      }));
    }
    // Coin Loot चैलेंज — सिर्फ़ आपसी मित्र (सुरक्षा-नियम)
    if (d.mutual) {
      out.add(const SizedBox(height: 8));
      out.add(TonalBtn(s.t('fs_loot'), key: const ValueKey('fs_loot'), color: C.gold, icon: Icons.bolt_rounded, onPressed: () {
        Navigator.pop(context);
        Navigator.push(context, page(CreateLootScreen(inviteFriend: f)));
      }));
      out.add(const SizedBox(height: 8));
      out.add(TonalBtn(s.t('fs_vs'), key: const ValueKey('fs_vs'), color: C.mock, icon: Icons.emoji_events_rounded, onPressed: () => setState(() => showVs = !showVs)));
      if (showVs) {
        out.add(const SizedBox(height: 10));
        out.add(VsCard(name: p.username, me: d.myWeekCoins ?? 0, them: d.weekCoins ?? 0));
      }
    }
    out.add(const SizedBox(height: 12));
    out.add(const Divider(height: 1));
    out.add(Row(children: [
      if (f != null)
        TextButton.icon(
          key: const ValueKey('fs_remove'),
          style: TextButton.styleFrom(foregroundColor: C.muted, minimumSize: const Size(48, 48)),
          onPressed: () async {
            final ok = await confirm(context, s.t('fs_remove_q'), s.f('fs_remove_b', {'u': p.username}), s.t('fr_remove'));
            if (!ok || !context.mounted) return;
            await st.cloud.removeFriend(f);
            if (context.mounted) Navigator.pop(context);
            widget.onChanged?.call();
          },
          icon: const Icon(Icons.person_remove_rounded, size: 18),
          label: Text(s.t('fr_remove')),
        ),
      const Spacer(),
      TextButton.icon(
        key: const ValueKey('fs_block'),
        style: TextButton.styleFrom(foregroundColor: C.redText, minimumSize: const Size(48, 48)),
        onPressed: () => _block(context, d),
        icon: const Icon(Icons.flag_rounded, size: 18),
        label: Text(s.t('fs_block')),
      ),
    ]));
    return out;
  }

  String? _compare(AppState st, PersonData d) {
    final s = st.s;
    final mine = d.myWeekCoins, theirs = d.weekCoins;
    if (mine == null || theirs == null) return null;
    final gap = theirs - mine;
    if (gap > 0) {
      return d.myRank != null ? s.f('ps_cmp_behind_r', {'r': d.myRank!, 'n': gap}) : s.f('ps_cmp_behind', {'n': gap});
    }
    if (gap < 0) return s.f('ps_cmp_ahead', {'n': -gap});
    return s.t('fs_vs_tie');
  }

  // ब्लॉक (बिना शर्त) या रिपोर्ट (कारण + स्क्रीनशॉट-सबूत ज़रूरी) — report_block.dart
  Future<void> _block(BuildContext context, PersonData d) async {
    final p = d.profile;
    final done = await showBlockOrReport(context, uid: p.uid, username: p.username, friend: d.friend);
    if (!done) return;
    if (context.mounted) Navigator.pop(context);
    widget.onChanged?.call();
  }
}

/// सिर: बड़ा अवतार (टॉप 3 की चमकती किनार), रैंक-बिल्ला (#1 मुकुट), नाम, लेवल, जगह, परीक्षा, सिक्के, लगातार दिन
class _Header extends StatelessWidget {
  const _Header({required this.d});
  final PersonData d;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final p = d.profile;
    final rank = d.rank;
    final top3 = rank != null && rank <= 3;
    final metal = top3 ? Metal.forRank(rank) : null;
    // v0.3.7: अपनी या आपसी दोस्त की फ़ोटो (नियम बाकी को मना करते हैं); वरना कार्टून-अवतार
    final cartoon = friendAvatar(p.level, p.equipped, 84);
    final avatar = d.mutual || p.uid == st.cloud.uid
        ? FriendPhotoOr(uid: p.uid, size: 88, fallback: cartoon)
        : cartoon;
    final place = [p.district, p.state].where((x) => x.isNotEmpty).join(', ');
    final exams = [for (final e in p.exams.take(2)) st.examName(e)].join(' · ');
    return Column(key: const ValueKey('ps_header'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(clipBehavior: Clip.none, children: [
          top3
              ? ShimmerSweep(
                  period: const Duration(seconds: 3),
                  strength: .45,
                  shape: const CircleBorder(),
                  child: Container(padding: const EdgeInsets.all(3), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: metal!.main, width: 3)), child: avatar),
                )
              : avatar,
          if (rank != null)
            Positioned(
              right: -6,
              bottom: -4,
              child: Container(
                key: const ValueKey('ps_rank'),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(color: metal?.main ?? const Color(0xFF6F8BB5), borderRadius: BorderRadius.circular(999), border: Border.all(color: C.bg, width: 2)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (rank == 1) const Icon(Icons.workspace_premium_rounded, size: 15, color: Colors.white),
                  Text('#$rank', style: numStyle(14, color: Colors.white)),
                ]),
              ),
            ),
        ]),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('@${p.username}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(20, w: FontWeight.w800, c: top3 ? metal!.main : C.text)),
            Text(LevelSystem.info(LevelSystem.levelFor(p.earned)).name(st.lang), style: ts(14, w: FontWeight.w800, c: C.gold)),
            if (place.isNotEmpty)
              Row(children: [
                const Icon(Icons.place_rounded, size: 15, color: C.muted),
                const SizedBox(width: 2),
                Flexible(child: Text(place, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13.5, c: C.muted))),
              ]),
            if (exams.isNotEmpty) Text(exams, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13, c: C.muted)),
          ]),
        ),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        if (d.weekCoins != null) Expanded(child: _Stat(value: '${d.weekCoins}', label: s.t('ps_week_coins'), color: C.gold)),
        Expanded(child: _Stat(value: '${p.earned}', label: s.t('ps_all_coins'), color: C.gold)),
        Expanded(child: _Stat(value: '${p.streak}', label: s.t('ps_streak'), color: C.orange, icon: Icons.local_fire_department_rounded)),
      ]),
    ]);
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.color, this.icon});
  final String value, label;
  final Color color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(color: C.card2, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) Icon(icon, size: 16, color: color),
            Flexible(child: FittedBox(child: Text(value, style: numStyle(18, color: color)))),
          ]),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: ts(11.5, c: C.muted, w: FontWeight.w700)),
        ]),
      );
}

/// कमाए बिल्ले (असली चित्र) — "12 बिल्ले"
class _Badges extends StatelessWidget {
  const _Badges({required this.ids});
  final List<String> ids;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Column(key: const ValueKey('ps_badges'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.f('ps_badges_n', {'n': ids.length}), style: ts(13.5, c: C.muted, w: FontWeight.w800)),
      const SizedBox(height: 6),
      SizedBox(
        height: 52,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: ids.length,
          separatorBuilder: (_, _) => const SizedBox(width: 6),
          itemBuilder: (_, i) => Tooltip(
            message: s.t('pg_b_${ids[i]}'),
            child: BadgeMedal(def: badgeDef(ids[i])!, state: BadgeState.earned, size: 48, shine: false),
          ),
        ),
      ),
    ]);
  }
}

/// 🏆 इस सप्ताह: मेरे सिक्के बनाम उनके + "राहुल से 40 सिक्के पीछे"
class VsCard extends StatelessWidget {
  const VsCard({super.key, required this.name, required this.me, required this.them});
  final String name;
  final int me, them;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final gap = me - them;
    final line = gap == 0 ? s.t('fs_vs_tie') : (gap < 0 ? s.f('fs_vs_behind', {'u': name, 'n': -gap}) : s.f('fs_vs_ahead', {'u': name, 'n': gap}));
    final top = me > them ? me : them;
    Widget bar(String label, int v, Color c) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            SizedBox(width: 86, child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13.5, w: FontWeight.w700))),
            Expanded(child: HudBar(value: top == 0 ? 0 : v / top, color: c, segments: 12, height: 9)),
            const SizedBox(width: 8),
            SizedBox(width: 52, child: Text('$v', textAlign: TextAlign.right, style: numStyle(15, color: C.gold))),
          ]),
        );
    return Glass(
      key: const ValueKey('fs_vs_card'),
      accent: C.mock,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.t('fs_vs_t'), style: ts(14, c: C.muted, w: FontWeight.w700)),
        const SizedBox(height: 8),
        bar(s.t('fs_you'), me, C.ol),
        bar('@$name', them, C.mock),
        const SizedBox(height: 2),
        Text(line, style: ts(15, w: FontWeight.w800, c: gap < 0 ? C.orange : C.greenText)),
      ]),
    );
  }
}

/// इस सप्ताह का बोर्ड-id (परीक्षा)
String weeklyBoardFor(AppState st) => boardWeekly(st.exam, weekKeyIST(st.now));

/// सुविधा: लीडरबोर्ड-पंक्ति छूने पर
void openBoardPerson(BuildContext context, BoardRow r, {BoardView? board}) => unawaited(showPersonSheet(context, uid: r.uid, username: r.username, row: r, board: board));
