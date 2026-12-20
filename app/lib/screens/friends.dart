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
import '../widgets/community_ui.dart';
import '../widgets/gfx/game.dart';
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
  const FriendsScreen({super.key, this.initial, this.initialStatus, this.openAdd = false, this.phase});

  /// टेस्ट/golden: नेटवर्क की जगह तय सूची
  final List<FriendRow>? initial;
  final Map<String, FriendStatus>? initialStatus;

  /// "आपके साथी" के "+ जोड़ें" से आए हों तो जोड़ने की शीट सीधे खुले
  final bool openAdd;

  /// screenshot: पीछे के दृश्य का स्थिर फ़्रेम
  final double? phase;
  @override
  State<FriendsScreen> createState() => FriendsScreenState();
}

/// मेरे दोस्त (निदेशक, 20 दिसं): [PlayerBar] → बड़ा "मेरे दोस्त" → दो छोटी निर्देश-पट्टियाँ → आए अनुरोध → दोस्त → भेजे अनुरोध →
/// "मेरी फ़ोटो" की पतली पट्टी; नीचे टिका सुनहरा "दोस्त जोड़ें"।
class FriendsScreenState extends State<FriendsScreen> {
  late Future<(List<FriendRow>, Map<String, FriendStatus>)> _f = _load();

  @override
  void initState() {
    super.initState();
    if (widget.openAdd) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _add() : null);
  }

  Future<(List<FriendRow>, Map<String, FriendStatus>)> _load() async {
    if (widget.initial != null) return (widget.initial!, widget.initialStatus ?? const <String, FriendStatus>{});
    final st = AppScope.read(context);
    final tg = TogetherService.of(st.cloud);
    final l = [for (final f in await st.cloud.friends()) if (!tg.blocked.contains(f.uid)) f];
    return (l, await tg.statuses(l));
  }

  void _reload() => setState(() => _f = _load());

  Future<void> _add() async {
    final st = AppScope.read(context);
    final s = st.s;
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0E1226),
      shape: const ChamferShape(cut: 14, side: BorderSide(color: G.gold2, width: 1.2)),
      builder: (c) => const AddFriendSheet(),
    );
    if (name == null || name.trim().isEmpty) return;
    final e = await st.cloud.requestFriend(name);
    if (mounted) toast(context, s.t(e ?? 'fr_sent'));
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final pal = CommPalette.of();
    return FutureBuilder<(List<FriendRow>, Map<String, FriendStatus>)>(
      future: _f,
      builder: (context, snap) {
        final (l, stat) = snap.data ?? (const <FriendRow>[], const <String, FriendStatus>{});
        final now = st.now;
        bool live(FriendRow f) => stat[f.uid]?.liveAt(now) ?? false;
        final inc = [for (final f in l) if (f.status == 'in') f];
        final ok = [for (final f in l) if (f.status == 'ok') f]..sort((a, b) => (live(b) ? 1 : 0).compareTo(live(a) ? 1 : 0));
        final out = [for (final f in l) if (f.status != 'ok' && f.status != 'in') f];
        Widget rows(List<FriendRow> x) => Column(children: [for (final f in x) FriendTile(f: f, status: stat[f.uid], onChanged: _reload)]);
        return CommPage(
          title: s.t('cx_friends'),
          icon: Icons.people_alt_rounded,
          phase: widget.phase,
          toolsLeft: ok.isEmpty
              ? null
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  if (ok.any(live)) ...[const PulseDot(color: G.green, size: 8), const SizedBox(width: 6)],
                  Text(s.f('cx_online_of', {'a': ok.where(live).length, 'b': ok.length}), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFF7CF5B0))),
                ]),
          bottom: GameBtn(key: const ValueKey('fr_add_btn'), label: s.t('cx_fr_add'), icon: Icons.person_add_alt_1_rounded, height: 42, loop: true, onTap: _add),
          children: [
            CommHint(s.t('cx_fr_h1'), icon: Icons.alternate_email_rounded, color: pal.strips[0]),
            CommHint(s.t('cx_fr_h2'), icon: Icons.touch_app_rounded, color: pal.accent2),
            if (!snap.hasData)
              const SizedBox(height: 160, child: Loading())
            else if (l.isEmpty) ...[
              const SizedBox(height: 18),
              Center(child: HexAvatar(size: 64, ring: pal.accent2, child: Container(width: 60, height: 60, color: G.deep(pal.accent2, .4), child: Icon(Icons.group_add_rounded, size: 34, color: Color.lerp(pal.accent2, Colors.white, .5))))),
              const SizedBox(height: 8),
              Text(s.t('cx_fr_none_t'), key: const ValueKey('fr_none'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 17, color: Colors.white)),
              const SizedBox(height: 6),
              CommHint(s.t('cx_fr_none_h'), icon: Icons.south_rounded, color: G.gold2),
            ] else ...[
              if (inc.isNotEmpty) ...[CommSection(s.t('cx_fr_in'), color: G.green, count: inc.length), rows(inc)],
              if (ok.isNotEmpty) ...[CommSection(s.t('cx_fr_ok'), color: pal.strips[0], count: ok.length), rows(ok)],
              if (out.isNotEmpty) ...[CommSection(s.t('cx_fr_out'), color: G.muted, count: out.length), rows(out)],
            ],
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: GameStrip(
                key: const ValueKey('my_photo_strip'),
                color: G.violet,
                height: 44,
                lead: HexAvatar(size: 28, glow: false, child: MyPhotoOr(size: 60, fallback: friendAvatar(st.coins.levelIndex, st.coins.equippedSet.toList(), 60))),
                title: s.t('cx_my_photo'),
                trailing: const StripGo(color: G.violet),
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  backgroundColor: const Color(0xFF0E1226),
                  shape: const ChamferShape(cut: 14, side: BorderSide(color: G.violet, width: 1.2)),
                  builder: (c) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(14, 16, 14, 14), child: MyPhotoBox(fallback: friendAvatar(st.coins.levelIndex, st.coins.equippedSet.toList(), 48)))),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// "दोस्त जोड़ें" शीट: एक खाना (@यूज़रनेम) + सुनहरा "अनुरोध भेजें" — लौटाता है लिखा नाम
class AddFriendSheet extends StatefulWidget {
  const AddFriendSheet({super.key});
  @override
  State<AddFriendSheet> createState() => _AddFriendSheetState();
}

class _AddFriendSheetState extends State<AddFriendSheet> {
  final _u = TextEditingController();
  @override
  void dispose() {
    _u.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 14 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: GameTitle(s.t('cx_fr_add'), size: 20)),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('fr_add_field'),
          controller: _u,
          autofocus: true,
          style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 16, color: Colors.white),
          decoration: InputDecoration(
            prefixText: '@ ',
            prefixStyle: const TextStyle(fontWeight: FontWeight.w800, color: G.gold2, fontSize: 16),
            hintText: s.t('un_label'),
            isDense: true,
            filled: true,
            fillColor: const Color(0xFF151A33),
            border: const OutlineInputBorder(borderSide: BorderSide(color: G.line)),
            enabledBorder: const OutlineInputBorder(borderSide: BorderSide(color: G.line)),
            focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: G.gold2, width: 1.4)),
          ),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        const SizedBox(height: 10),
        GameBtn(key: const ValueKey('fr_send'), label: s.t('fr_send'), icon: Icons.send_rounded, height: 42, onTap: () => Navigator.pop(context, _u.text)),
      ]),
    );
  }
}

/// एक दोस्त की पट्टी (58dp, तिरछी, 3D): षट्कोण अवतार (ऑनलाइन धड़कन) · @नाम · स्थिति · [साथ पढ़ें][⚔] / [स्वीकारें] / [✕]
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
    final isLive = ok && dot == C.easy;
    final pc = commColorFor(f.username);
    final edge = isLive ? G.green : (f.status == 'in' ? G.green : pc);
    final avatar = HexAvatar(
      size: 38,
      ring: pc,
      glow: isLive,
      online: ok ? isLive : null,
      child: ok ? FriendPhotoOr(uid: f.uid, size: 60, fallback: LetterFace(f.username, color: pc)) : LetterFace(f.username, color: pc),
    );
    final sub = f.challenge && !ok ? s.t(f.status == 'in' ? 'cx_with_ch_in' : 'cx_with_ch_out') : line;
    final subColor = f.challenge && !ok ? const Color(0xFFFF8FB0) : (isLive ? const Color(0xFF7CF5B0) : (dot == C.medium ? const Color(0xFFFFD27A) : const Color(0xFFA9B2D6)));
    final List<Widget> actions = ok
        ? [
            CommChipBtn(key: ValueKey('fr_together_${f.uid}'), label: s.t('tg_btn_short'), color: G.green, icon: Icons.menu_book_rounded, onTap: () => startTogetherFlow(context, f)),
            CommChipBtn(key: ValueKey('fr_challenge_${f.uid}'), label: s.t('cx_duel'), color: const Color(0xFFFF4F7B), filled: false, icon: Icons.sports_kabaddi_rounded, onTap: () => startLiveChallenge(context, friend: f)),
          ]
        : f.status == 'in'
            ? [
                CommChipBtn(
                    key: ValueKey('fr_accept_${f.uid}'),
                    label: s.t('cx_accept'),
                    color: G.green,
                    icon: Icons.check_rounded,
                    onTap: () async {
                      await st.cloud.acceptFriend(f);
                      onChanged?.call();
                    }),
              ]
            : [
                CommChipBtn(
                    key: ValueKey('fr_cancel_${f.uid}'),
                    label: s.t('fr_remove'),
                    color: G.muted,
                    filled: false,
                    icon: Icons.close_rounded,
                    onTap: () async {
                      await st.cloud.removeFriend(f);
                      onChanged?.call();
                    }),
              ];
    final text = Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('@${f.username}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: Colors.white, height: 1.1)),
      const SizedBox(height: 1),
      Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 11.5, color: subColor, height: 1.15)),
    ]);
    return Padding(
      key: ValueKey('fr_row_${f.uid}'),
      padding: const EdgeInsets.only(bottom: 7, right: 4),
      child: LayoutBuilder(builder: (context, c) {
        // पतली स्क्रीन (320): केवल "साथ पढ़ें"; चैलेंज दोस्त के पत्रक में (वहाँ भी है)
        final narrow = c.maxWidth < 330;
        final acts = narrow && actions.length > 1 ? actions.sublist(0, 1) : actions;
        final strip = Container(
          height: 58,
          decoration: ShapeDecoration(
            shape: const SlantBorder(slant: 10, both: false),
            gradient: LinearGradient(colors: [G.deep(edge, isLive ? .50 : .38), const Color(0xE6101428)], stops: const [0, .62]),
          ),
          child: Stack(children: [
            Positioned(left: 0, top: 0, bottom: 0, child: Container(width: 4, color: edge)),
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 0, 12, 0),
              child: Row(children: [avatar, const SizedBox(width: 8), Expanded(child: text), for (final a in acts) Padding(padding: const EdgeInsets.only(left: 4), child: a)]),
            ),
          ]),
        );
        return commAura(context, strip, edge, height: 58, hot: isLive || f.status == 'in', onTap: ok ? () => showFriendSheet(context, f, status: status, onChanged: onChanged) : null, label: '@${f.username}, $sub');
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
