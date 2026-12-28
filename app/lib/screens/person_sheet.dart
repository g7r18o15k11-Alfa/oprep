// v0.3.2 (निदेशक): लीडरबोर्ड पर किसी को छूते ही "प्रोफ़ाइल-कार्ड" — उनकी शान दिखे (सही होड़ जगे)।
// एक ही component: लीडरबोर्ड (चबूतरा, रैंक-पट्टियाँ, Home/साथी की झलक) और मित्र-सूची, दोनों यही खोलते हैं।
// निजता (बाध्यकारी): सिर्फ़ सार्वजनिक प्रोफ़ाइल — username, अवतार, परीक्षा, लेवल, सिक्के/रैंक, ज़िला, राज्य,
// बिल्ले, लगातार दिन। मॉक-अंक, जन्मतिथि, श्रेणी, लंबाई, वज़न, ईमेल कभी नहीं (वे users/{uid} में हैं ही नहीं)।
// "अभी क्या पढ़ रहा" सिर्फ़ आपसी मित्रों को (friendStatus नियम)।
// 20 दिसं 2026 (निदेशक, दूसरा फ़ीडबैक भाग 2 "लीडर बोर्ड पन्ना"): bottom-sheet की जगह पूरा **साझा प्रोफ़ाइल पन्ना**
// ([PlayerProfilePage]) — हर लीडरबोर्ड (इस हफ़्ते/अब तक/मेरा ज़िला/ग्रुप), कम्युनिटी का चबूतरा/रैंक-पट्टियाँ और मित्र-सूची
// यही खोलते हैं। रैंक-रंग (सोना/चाँदी/काँसा, बाक़ी लेवल-रंग) पूरे पन्ने पर; चौड़ी चमकती पट्टी पर PlayerBadge(large);
// आँकड़े शिमर-कार्ड; ज़िला/परीक्षा रंगीन पट्टियाँ; हरा "दोस्ती का अनुरोध भेजें"; लाल "ब्लॉक और रिपोर्ट"। 2D बिल्ले नहीं।
import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'leaderboard.dart' show podiumColors;
import '../widgets/gfx/game.dart' show G, GameBtn, GameBtnKind, SlantBorder, ChamferShape, GoldCoin;
import '../widgets/player/player.dart';

import '../cloud/cloud_service.dart';
import '../cloud/doc_store.dart';
import '../cloud/sync_logic.dart';
import '../cloud/photo_service.dart';
import '../cloud/together_service.dart';
import '../core/profile_look.dart';
import '../core/app_state.dart';
import '../widgets/common.dart';
import '../widgets/photo_avatar.dart';
import '../widgets/progress/achievements.dart';
import 'challenges.dart';
import 'coinloot.dart' show CreateLootScreen;
import 'report_block.dart' show showBlockOrReport;
import 'friends.dart';
import 'my_profile.dart' show MyLookChips, lookBanner;
import 'onboarding.dart' show ProfileEditScreen;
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

/// किसी खिलाड़ी का साझा प्रोफ़ाइल पन्ना खोलें (पूरा पन्ना; back/✕ से वापस)
Future<void> showPersonSheet(BuildContext context, {required String uid, String username = '', BoardRow? row, BoardView? board, FriendRow? friend, PersonData? data, VoidCallback? onChanged}) =>
    Navigator.of(context).push<void>(page(PlayerProfilePage(uid: uid, username: username, row: row, board: board, friend: friend, data: data, onChanged: onChanged)));

/// साझा प्रोफ़ाइल पन्ना (नया नाम; पुराना [PersonSheet] वही widget)
typedef PlayerProfilePage = PersonSheet;

/// रैंक-रंग [हल्का, मुख्य, गहरा]: टॉप 3 = सोना/चाँदी/काँसा, बाक़ी = लेवल (ब्रॉन्ज़…OP लीजेंड) का रंग
List<Color> profileColors(PersonData d) => podiumColors(d.rank) ?? tierColors(PlayerBadgeData.fromPublicProfile(d.profile).tier);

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
  void _reload() => setState(() { _f = _load(); });

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return FutureBuilder<PersonData>(
      future: _f,
      builder: (context, snap) {
        final d = snap.data;
        final rc = d == null ? const [G.goldA, G.goldB, G.goldC] : profileColors(d);
        return Scaffold(
          key: const ValueKey('player_profile'),
          backgroundColor: C.page,
          body: Aurora(
            colors: [rc[1], rc[2], C.mock],
            particles: d?.rank != null && d!.rank! <= 3,
            child: SafeArea(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _TopRow(d: d),
                Expanded(
                  child: d == null
                      ? const Loading()
                      : SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(12, 2, 12, 16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            _Header(d: d),
                            const SizedBox(height: 10),
                            if (d.profile.uid == st.cloud.uid) ..._mine(context, d) else ..._theirs(context, d),
                          ]),
                        ),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _mine(BuildContext context, PersonData d) {
    final st = AppScope.read(context);
    final s = st.s;
    return [
      // खंड G: अपनी फ़ोटो/सज्जा MY PROFILE में — केवल इसी फ़ोन पर (दूसरों को यह पन्ना कार्टून-अवतार और रैंक-रंग में दिखता है)
      _InfoStrip(key: const ValueKey('ps_me'), color: G.green, icon: Icons.verified_user_rounded, text: s.t('ps_this_is_you')),
      const SizedBox(height: 6),
      _InfoStrip(key: const ValueKey('ps_photo_local'), color: G.cyan, icon: Icons.lock_rounded, text: s.t(MyPhotoState.of(st).shared ? 'gp_ph_note_shared' : 'gp_ph_local_s')),
      const SizedBox(height: 8),
      GameBtn(
        key: const ValueKey('ps_edit_profile'),
        label: s.t('gp_edit_btn'),
        kind: GameBtnKind.gold,
        icon: Icons.brush_rounded,
        onTap: () => Navigator.push(context, page(const ProfileEditScreen())),
      ),
      // फ़ोटो दोस्तों को दिख रही हो तो हटाने का रास्ता यहीं
      if (st.cloud.signedIn && PhotoService.of(st.cloud).mine != null) ...[
        const SizedBox(height: 6),
        MyPhotoBox(fallback: friendAvatar(d.profile.level, d.profile.equipped, 48)),
      ],
      GameBtn(label: s.t('ps_my_progress'), kind: GameBtnKind.accent, color: C.mock, icon: Icons.insights_rounded, onTap: () {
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: ShapeDecoration(color: C.tint(dot, .14), shape: SlantBorder(slant: 8, side: BorderSide(color: dot.withValues(alpha: .6)))),
        child: Row(children: [
          if (dot == C.easy) PulseDot(color: dot) else Container(width: 10, height: 10, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)), // oval-ok: स्थिति-सूचक बिंदु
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
      out.add(Text(cmp, key: const ValueKey('ps_compare'), textAlign: TextAlign.center, style: ts(15, w: FontWeight.w800, c: G.gold1, h: 1.3).pg));
      out.add(const SizedBox(height: 6));
    }
    // मित्रता — भरोसे का हरा (स्वीकार = नीला), "स्टार्ट स्टडिंग" जैसी चमक; दोस्त हों तो हरी पट्टी
    final fs = f?.status;
    if (fs == 'ok') {
      out.add(_InfoStrip(key: const ValueKey('ps_friend'), color: G.green, icon: Icons.check_circle_rounded, text: s.t('ps_friends')));
    } else {
      out.add(GameBtn(
        key: const ValueKey('ps_friend'),
        label: switch (fs) { 'out' => s.t('ps_req_sent'), 'in' => s.t('fr_accept'), _ => s.t('mrk_fr_send') },
        kind: GameBtnKind.accent,
        color: fs == 'in' ? const Duo(0xFF2F80ED, 0xFF2F80ED, 0xFF1457B8) : const Duo(0xFF1FA463, 0xFF1FA463, 0xFF157A3C),
        icon: fs == 'out' ? Icons.hourglass_top_rounded : Icons.person_add_alt_1_rounded,
        height: Plain.h(46),
        fontSize: 15.5,
        loop: fs != 'out',
        onTap: fs == 'out'
            ? null
            : () async {
                final e = fs == 'in' ? ((await st.cloud.acceptFriend(f!)) ? null : (st.cloud.lastError ?? 'cl_offline')) : await st.cloud.requestFriend(p.username);
                if (context.mounted) toast(context, s.t(e ?? (fs == 'in' ? 'fr_ok' : 'fr_sent')));
                _reload();
                widget.onChanged?.call();
              },
      ));
    }
    out.add(const SizedBox(height: 4));
    if (d.mutual) {
      out.add(GameBtn(label: s.t('tg_btn'), key: const ValueKey('fs_together'), icon: Icons.menu_book_rounded, onTap: () {
        Navigator.pop(context);
        startTogetherFlow(context, f!);
      }));
      // v0.3.6 लाइव चैलेंज — सिर्फ़ आपसी मित्र; भेजने की sheet इसी दोस्त के साथ खुलती है
      out.add(GameBtn(label: s.t('ch_btn'), key: const ValueKey('ps_challenge'), kind: GameBtnKind.accent, color: C.mock, icon: Icons.sports_kabaddi_rounded, onTap: () {
        Navigator.pop(context);
        startLiveChallenge(navigatorKey.currentContext ?? context, friend: f);
      }));
    } else {
      out.add(GameBtn(label: s.t('ps_study_now'), key: const ValueKey('ps_study'), kind: GameBtnKind.dark, color: G.gold2, icon: Icons.play_arrow_rounded, onTap: () {
        Navigator.of(context).popUntil((r) => r.isFirst);
        HomeShell.goTab(navigatorKey.currentContext ?? context, 1);
      }));
    }
    if (d.inviteGroup != null) {
      out.add(GameBtn(label: s.t('ps_group_invite'), key: const ValueKey('ps_group'), kind: GameBtnKind.dark, color: C.ol, icon: Icons.group_add_rounded, onTap: () async {
        final e = await st.cloud.inviteByUsername(d.inviteGroup!, p.username);
        if (context.mounted) toast(context, s.t(e ?? 'gr_invited'));
        _reload();
      }));
    }
    // Coin Loot चैलेंज — सिर्फ़ आपसी मित्र (सुरक्षा-नियम)
    if (d.mutual) {
      out.add(GameBtn(label: s.t('fs_loot'), key: const ValueKey('fs_loot'), kind: GameBtnKind.dark, color: G.gold2, icon: Icons.bolt_rounded, onTap: () {
        Navigator.pop(context);
        Navigator.push(context, page(CreateLootScreen(inviteFriend: f)));
      }));
      out.add(GameBtn(label: s.t('fs_vs'), key: const ValueKey('fs_vs'), kind: GameBtnKind.dark, color: C.mock, icon: Icons.emoji_events_rounded, onTap: () => setState(() => showVs = !showVs)));
      if (showVs) {
        out.add(const SizedBox(height: 6));
        out.add(VsCard(name: p.username, me: d.myWeekCoins ?? 0, them: d.weekCoins ?? 0));
      }
    }
    out.add(const SizedBox(height: 10));
    out.add(Row(children: [
      if (f != null) ...[
        Expanded(
          child: GameBtn(
            key: const ValueKey('fs_remove'),
            label: s.t('fr_remove'),
            kind: GameBtnKind.dark,
            icon: Icons.person_remove_rounded,
            height: Plain.h(40),
            fontSize: 13.5,
            onTap: () async {
              final ok = await confirm(context, s.t('fs_remove_q'), s.f('fs_remove_b', {'u': p.username}), s.t('fr_remove'));
              if (!ok || !context.mounted) return;
              await st.cloud.removeFriend(f);
              if (context.mounted) Navigator.pop(context);
              widget.onChanged?.call();
            },
          ),
        ),
        const SizedBox(width: 8),
      ],
      Expanded(
        child: GameBtn(
          key: const ValueKey('fs_block'),
          label: s.t('mrk_block'),
          kind: GameBtnKind.danger,
          icon: Icons.block_rounded,
          height: Plain.h(40),
          fontSize: 13.5,
          onTap: () => _block(context, d),
        ),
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

/// ऊपर की पंक्ति: ← वापस · (रैंक हो तो) "#1 · इस हफ़्ते रैंक" धातु-टैग
class _TopRow extends StatelessWidget {
  const _TopRow({required this.d});
  final PersonData? d;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final rank = d?.rank;
    final rc = d == null ? null : profileColors(d!);
    return SizedBox(
      height: 52,
      child: Row(children: [
        const SizedBox(width: 6),
        Semantics(
          button: true,
          label: MaterialLocalizations.of(context).backButtonTooltip,
          child: OpGesture(
            key: const ValueKey('ps_back'),
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.maybePop(context),
            child: SizedBox(
              width: 52,
              height: Plain.h(48),
              child: Center(
                child: Container(
                  width: 42,
                  height: Plain.h(36),
                  decoration: const ShapeDecoration(shape: SlantBorder(slant: 7, side: BorderSide(color: G.gold2, width: 1.3)), color: Duo(0xFF15192E, 0xFFF4EBD3, 0xFFF3F6FA)),
                  child: const Icon(Icons.arrow_back_rounded, color: G.gold1, size: 22),
                ),
              ),
            ),
          ),
        ),
        const Spacer(),
        if (rank != null && rc != null)
          Container(
            key: const ValueKey('ps_rank'),
            height: 32,
            padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
            decoration: ShapeDecoration(
              shape: const SlantBorder(slant: 8),
              gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: rc),
              shadows: [OpGlow(color: rc[1].withValues(alpha: .5), blurRadius: 10)],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (rank <= 3) const Icon(Icons.workspace_premium_rounded, size: 18, color: Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF)),
              Text(' #$rank', style: numStyle(17, color: const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF))),
              const SizedBox(width: 6),
              Text(s.t('mrk_rank_week'), style: ts(12.5, w: FontWeight.w800, c: const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF), h: 1.1)),
            ]),
          ),
        const SizedBox(width: 12),
      ]),
    );
  }
}

/// सिर: चौड़ी चमकती क्षैतिज पट्टी (रैंक-रंग) पर साझा PlayerBadge(large) — नाम बड़ा, ID, रैंक-नाम, कुल सिक्के, "लेवल N";
/// फिर आँकड़ों के शिमर-कार्ड; फिर ज़िला और "तैयारी: परीक्षा" की रंगीन पट्टियाँ
class _Header extends StatelessWidget {
  const _Header({required this.d});
  final PersonData d;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    if (d.profile.uid != st.cloud.uid) return _build(context, st);
    return ListenableBuilder(listenable: ProfileLook.of(st), builder: (context, _) => _build(context, st));
  }

  Widget _build(BuildContext context, AppState st) {
    final s = st.s;
    final p = d.profile;
    final rc = profileColors(d);
    final isMe = p.uid == st.cloud.uid;
    // अपनी या आपसी दोस्त की फ़ोटो (नियम बाकी को मना करते हैं); वरना कार्टून-अवतार
    final data = isMe ? PlayerBadgeData(name: p.username, username: p.username, uid: p.uid, level: p.level, coins: p.earned, equipped: p.equipped.toSet(), isMe: true) : PlayerBadgeData.fromPublicProfile(p, friend: d.mutual);
    final place = [p.district, p.state].where((x) => x.isNotEmpty).join(', ');
    final exams = [for (final e in p.exams.take(2)) st.examName(e)].join(' · ');
    const shape = SlantBorder(slant: 14);
    // अपना पन्ना: MY PROFILE की बैनर-थीम (इसी फ़ोन की सज्जा); दूसरों का: रैंक-रंग
    final look = isMe ? ProfileLook.of(st) : null;
    final strip = Container(
      key: const ValueKey('ps_name_strip'),
      padding: const EdgeInsets.fromLTRB(14, 10, 18, 10),
      decoration: ShapeDecoration(
        shape: shape,
        gradient: look != null && look.selected(LookGroup.banner) != LookCatalog.banners.first.id
            ? lookBanner(look)
            : OpLinear(colors: [G.deep(rc[1], .62), G.deep(rc[1], .30), const Duo(0xFF10142A, 0xFFFFFDF6, 0xFFFFFFFF)], stops: const [0, .55, 1]),
        shadows: [OpGlow(color: rc[1].withValues(alpha: .45), blurRadius: 18, spreadRadius: -4), OpGlow(color: G.deep(rc[2], .2), offset: const Offset(0, 3))],
      ),
      child: Row(children: [
        Flexible(child: PlayerBadge(data: data, size: PlayerBadgeSize.large)),
      ]),
    );
    return Column(key: const ValueKey('ps_header'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Stack(children: [
        ShimmerSweep(period: const Duration(milliseconds: 3200), strength: .30, shape: shape, child: strip),
        // ऊपर-नीचे धातु की पतली रेखा
        Positioned(left: 14, right: 14, top: 0, child: Container(height: 2, color: rc[0].withValues(alpha: .9))),
        Positioned(left: 0, right: 14, bottom: 0, child: Container(height: 2, color: rc[1])),
      ]),
      if (isMe) const Padding(padding: EdgeInsets.only(top: 8), child: MyLookChips(onPage: true)),
      const SizedBox(height: 10),
      Row(children: [
        if (d.weekCoins != null) Expanded(child: _Stat(key: const ValueKey('ps_stat_week'), value: '${d.weekCoins}', label: s.t('ps_week_coins'), color: G.gold2, coin: true, offset: 0)),
        Expanded(child: _Stat(key: const ValueKey('ps_stat_all'), value: '${p.earned}', label: s.t('ps_all_coins'), color: rc[1], coin: true, offset: .33)),
        Expanded(child: _Stat(key: const ValueKey('ps_stat_streak'), value: '${p.streak}', label: s.t('ps_streak'), color: G.orange, icon: Icons.local_fire_department_rounded, offset: .66)),
      ]),
      if (place.isNotEmpty) ...[const SizedBox(height: 8), _InfoStrip(key: const ValueKey('ps_place'), color: G.cyan, icon: Icons.place_rounded, text: place)],
      if (exams.isNotEmpty) ...[const SizedBox(height: 6), _InfoStrip(key: const ValueKey('ps_exam'), color: G.violet, icon: Icons.shield_rounded, text: s.f('mrk_prep', {'e': exams}))],
    ]);
  }
}

/// आँकड़े का कार्ड: कटे कोने, रंगीन किनार, ऊपर रंग की हल्की चमक + चलती शिमर-लकीर (हर कार्ड अलग समय पर)
class _Stat extends StatelessWidget {
  const _Stat({super.key, required this.value, required this.label, required this.color, this.icon, this.coin = false, this.offset = 0});
  final String value, label;
  final Color color;
  final IconData? icon;
  final bool coin;
  final double offset;
  @override
  Widget build(BuildContext context) {
    final shape = ChamferShape(cut: 9, side: BorderSide(color: color.withValues(alpha: .85), width: 1.4));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: ShimmerSweep(
        period: const Duration(milliseconds: 3600),
        offset: offset,
        strength: .22,
        shape: shape,
        child: Container(
          height: 62,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: ShapeDecoration(
            shape: shape,
            gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(color, .38), const Duo(0xFF0E1226, 0xFFFFFDF6, 0xFFFFFFFF)]),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (coin) const GoldCoin(size: 16),
              if (icon != null) Icon(icon, size: 18, color: color),
              const SizedBox(width: 3),
              Flexible(child: FittedBox(child: Text(value, style: numStyle(20, color: coin ? G.gold1 : color)))),
            ]),
            const SizedBox(height: 2),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: ts(11.5, c: G.text.withValues(alpha: .8), w: FontWeight.w700, h: 1.1)),
          ]),
        ),
      ),
    );
  }
}

/// रंगीन तिरछी जानकारी-पट्टी (ज़िला, परीक्षा, "यह आप हैं", "दोस्त हैं") — एक ठोस रंग, साफ़ हल्का पाठ
class _InfoStrip extends StatelessWidget {
  const _InfoStrip({super.key, required this.color, required this.icon, required this.text});
  final Color color;
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        height: Plain.h(40),
        padding: const EdgeInsets.fromLTRB(0, 0, 14, 0),
        decoration: ShapeDecoration(shape: SlantBorder(slant: 9, both: false, side: BorderSide(color: color.withValues(alpha: .7))), color: G.deep(color, .30)),
        child: Row(children: [
          Container(width: 5, color: color),
          const SizedBox(width: 9),
          Icon(icon, size: 18, color: G.lift(color, .3)),
          const SizedBox(width: 7),
          Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w800, c: G.text, h: 1.1))),
        ]),
      );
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
