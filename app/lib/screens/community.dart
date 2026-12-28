import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../core/flavor.dart';

import '../cloud/cloud_service.dart';
import '../cloud/live_service.dart';
import '../cloud/notify_service.dart' show NotifyService;
import '../cloud/together_service.dart';
import '../widgets/common.dart';
import '../widgets/attract.dart' show LoopBtn;
import '../widgets/community_ui.dart';
import '../widgets/gfx/game.dart' show FitTwoLines, G, SlantBorder, StripGo;
import '../widgets/photo_avatar.dart';
import 'challenges.dart';
import 'cloud_ui.dart';
import 'coinloot.dart';
import 'friends.dart';
import '../tutor/tutor_home.dart' show TutorDoor;
import 'groups.dart' show GroupStrip, createGroupFlow;
import 'mod_reports.dart' show ModStrip;
import 'qa.dart';

/// कम्युनिटी (निदेशक, 20 दिसं: "आते ही ख़ुशी आए"): [PlayerBar] → बड़ा "कम्युनिटी" → 🔊🔔भाषा (बाएँ "अभी N पढ़ रहे") →
/// "आपके साथी" (षट्कोण अवतार, ऑनलाइन धड़कन) → छोटा लीडरबोर्ड → पाँच पट्टियाँ, हर एक पर केवल शीर्षक।
/// विवरण/निर्देश उस पट्टी के अंदर वाले पन्ने पर। कोई नक़ली पोस्ट/छात्र/गिनती नहीं।
class CommunityTab extends StatelessWidget {
  const CommunityTab({super.key, this.phase, this.squad, this.backdrop = true});

  /// शेल अपना पूरी-स्क्रीन दृश्य लगाता है (वहाँ false); अकेले पन्ने/टेस्ट में यहीं
  final bool backdrop;

  /// screenshot: पीछे के दृश्य का स्थिर फ़्रेम
  final double? phase;

  /// टेस्ट/golden: नेटवर्क की जगह तय साथी
  final List<(FriendRow, FriendStatus?)>? squad;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final signed = st.cloud.signedIn;
    final minor = st.cloud.isMinor; // 18 से कम: सामाजिक पट्टियाँ बंद (लीडरबोर्ड खुला)
    CommTile tile(String key, IconData icon, CommTone tone, String t, void Function() open, {int badge = 0, bool minorOk = false, bool guestOk = false}) {
      final minorLock = minor && !minorOk;
      final locked = !guestOk && (!signed || minorLock);
      return CommTile(
        key: ValueKey(key),
        icon: icon,
        tone: tone,
        title: s.t(t),
        badge: badge,
        locked: locked,
        onTap: guestOk
            ? open
            : minorLock
                ? () => toast(context, s.t('cl_minor'))
                : signed
                    ? open
                    : () => googleLogin(context),
      );
    }

    // 25 दिसं (निदेशक): एक पट्टी पर दो बटन → छहों एक स्क्रीन में; पूरा ठोस रंग (पारदर्शी नहीं), हर काम का अपना रंग,
    // किनारे ऊपर के डिब्बों की सीध में (झुकाव नहीं)
    Widget pair(Widget a, Widget b) => Padding(
          padding: EdgeInsets.zero, // बटन के ऊपर-नीचे की अदृश्य छूने की जगह ही दूरी है
          child: Row(children: [Expanded(child: a), const SizedBox(width: 8), Expanded(child: b)]),
        );

    final list = ListView(padding: const EdgeInsets.fromLTRB(12, 2, 12, 16), children: [
      // PlayerBar → "कम्युनिटी" → औज़ार-पंक्ति अब HomeShell लगाता है (साझा, हर टैब पर) — यहाँ केवल "अभी N पढ़ रहे"
      const Align(alignment: Alignment.centerLeft, child: StudyingNowChip()),
      if (!signed) const AccountCard() else CommSquad(initial: squad),
      const SizedBox(height: 8),
      // ऑनलाइन सुविधा न हो तो यही बात ऊपर का कार्ड कह चुका है; दोबारा नहीं।
      if (st.cloud.available) ...const [LeaderboardCard(compact: true), SizedBox(height: 2)],
      pair(
        tile('cm_friends', Icons.people_alt_rounded, CommTone.friends, 'cx_friends', () => Navigator.push(context, page(const FriendsScreen())), minorOk: true),
        ListenableBuilder(
          listenable: LiveService.of(st.cloud),
          builder: (c, _) => tile('cm_challenges', Icons.sports_kabaddi_rounded, CommTone.play, 'cx_play', () => openChallenges(context), badge: signed ? LiveService.of(st.cloud).badge : 0),
        ),
      ),
      pair(
        ValueListenableBuilder<int>(
          valueListenable: NotifyService.groupTick,
          builder: (c, _, _) => tile('cm_groups', Icons.forum_rounded, CommTone.groups, 'gc_tile', () => Navigator.push(context, page(const GroupsScreen())), badge: signed && !minor ? NotifyService.of(st).unreadGroups : 0),
        ),
        tile('cm_loot', Icons.bolt_rounded, CommTone.loot, 'cx_loot', () => openCoinLoot(context)),
      ),
      pair(
        tile('cm_qa', Icons.question_answer_rounded, CommTone.qa, 'cx_qa', () => openQa(context)),
        // दोस्त को ALFA में बुलाओ (निदेशक-हाँ, 20 दिसं) — फ़ोन की share sheet पर बुलावा + अपना ID; बिना लॉग-इन भी
        tile('cm_invite', Icons.share_rounded, CommTone.invite, 'lay_invite', () => inviteToAlfa(context), guestOk: true),
      ),
      const TutorDoor(),
      if (signed) const ModStrip(),
      if (signed && !minor) const MyGroupsPeek(),
    ]);
    return backdrop ? CommBackdrop(phase: phase, child: list) : list;
  }
}

/// "मेरे ग्रुप": सबसे ताज़ी तीन चैट, छूते ही वही चैट (28 दिसं)। ग्रुप न हो तो बनाने की एक पट्टी।
class MyGroupsPeek extends StatelessWidget {
  const MyGroupsPeek({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final k = CommPalette.of().strips[2];
    return ListenableBuilder(
      listenable: Listenable.merge([st.cloud, NotifyService.groupTick]),
      builder: (context, _) {
        final ns = NotifyService.of(st);
        int at(GroupInfo g) => ns.lastMsg[g.id]?.at?.millisecondsSinceEpoch ?? 0;
        final gs = [...st.cloud.groups]..sort((a, b) => at(b).compareTo(at(a)));
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CommSection(s.t('cx_gr_mine'), color: k, count: gs.isEmpty ? null : gs.length),
          for (final g in gs.take(3)) GroupStrip(key: ValueKey('peek_${g.id}'), group: g),
          if (gs.isEmpty) CommStrip(key: const ValueKey('peek_new'), color: k, height: 38, lead: CommHexIcon(Icons.group_add_rounded, color: k, size: 25), title: s.t('gc_peek_new'), trailing: StripGo(color: k), onTap: () => createGroupFlow(context)),
        ]);
      },
    );
  }
}

/// कम्युनिटी के छह बटनों के रंग (ऊपर → नीचे, ठोस) — रंग = काम; लाल नहीं (लाल = ग़लती)
enum CommTone {
  friends([Duo(0xFF3E9BFF, 0xFF055BB8, 0xFF1457B8), Duo(0xFF1561D6, 0xFF1561D6, 0xFF1457B8)], Duo(0xFF0B3478, 0xFFCDBF95, 0xFFD5DCE6)),
  play([Duo(0xFFFF5FA8, 0xFFB80557, 0xFF157A3C), Duo(0xFFCB1F72, 0xFFCB1F72, 0xFF157A3C)], Duo(0xFF6D0D3B, 0xFFF6C1DA, 0xFFE6EEFA)),
  groups([Duo(0xFF22B573, 0xFF146B44, 0xFF157A3C), Duo(0xFF0B7A49, 0xFF0B7A49, 0xFF157A3C)], Duo(0xFF05432A, 0xFFE0FBF0, 0xFFFFFFFF)),
  loot([Duo(0xFFFFD95A, 0xFFFFD95A, 0xFF1457B8), Duo(0xFFF2A100, 0xFFF2A100, 0xFF1457B8)], Duo(0xFF8F5600, 0xFF8F5600, 0xFF1457B8), ink: Duo(0xFF2A1700, 0xFF2A1700, 0xFFFFFFFF)),
  qa([Duo(0xFF9B6BFF, 0xFF9B6BFF, 0xFF1457B8), Duo(0xFF6532DB, 0xFF6532DB, 0xFF1457B8)], Duo(0xFF351578, 0xFFD2C2F4, 0xFFE6EEFA)),
  invite([Duo(0xFF12B5C9, 0xFF0A6570, 0xFF157A3C), Duo(0xFF087789, 0xFF087789, 0xFF157A3C)], Duo(0xFF05424D, 0xFFE0F6FB, 0xFFE6EEFA));

  const CommTone(this.fill, this.lip, {this.ink = Colors.white});
  final List<Color> fill;
  final Color lip, ink;
}

/// आधी चौड़ाई का पतला ठोस तिरछा बटन (34 + 2 का होंठ; छूने की जगह 44): आइकन + नाम (दो पंक्ति तक, कटे नहीं)। लॉग-इन बाक़ी = वही रंग + छोटा ताला।
class CommTile extends StatelessWidget {
  const CommTile({super.key, required this.icon, required this.tone, required this.title, required this.onTap, this.badge = 0, this.locked = false});
  final IconData icon;
  final CommTone tone;
  final String title;
  final VoidCallback onTap;
  final int badge;
  final bool locked;
  /// दिखने वाली ऊँचाई (निदेशक, 27 दिसं 2026: "स्ट्रिप की हाइट ज़्यादा है")
  static const double height = 34;

  @override
  Widget build(BuildContext context) {
    final ink = tone.ink;
    final light = ink == Colors.white;
    return Semantics(
      button: true,
      label: badge > 0 ? '$title, $badge' : title,
      excludeSemantics: true,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: height,
          margin: const EdgeInsets.fromLTRB(0, 4, 0, 6),
          padding: const EdgeInsets.fromLTRB(14, 0, 12, 0),
          decoration: ShapeDecoration(
            shape: SlantBorder(slant: 9, side: BorderSide(color: G.lift(tone.fill.first, .45), width: 1.2)),
            gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: tone.fill),
            shadows: [OpGlow(color: tone.lip, offset: const Offset(0, 2))],
          ),
          child: Row(children: [
            Icon(icon, size: 19, color: ink),
            const SizedBox(width: 7),
            Expanded(
              child: FitTwoLines(title,
                  style: TextStyle(
                      fontFamily: 'Mukta',
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: ink,
                      height: 1.08,
                      shadows: light ? const [OpTextGlow(color: Duo(0x73000000, 0x00000000), offset: Offset(0, 1), blurRadius: 2)] : null)),
            ),
            if (badge > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: const ShapeDecoration(shape: SlantBorder(slant: 4, side: BorderSide(color: Colors.white, width: 1)), color: G.danger2),
                child: Text('$badge', style: numStyle(12.5, color: Colors.white)),
              )
            else if (locked)
              Icon(Icons.lock_rounded, size: 15, color: ink.withValues(alpha: .85)),
          ]),
        ),
      ),
    );
  }
}

/// "आपके साथी": दोस्तों के षट्कोण अवतार एक क्षैतिज पंक्ति में — पढ़ रहे पहले (हरी धड़कन), आख़िर में "+ जोड़ें"।
/// छूने पर उस दोस्त का पत्रक। दोस्त न हों तो एक छोटी स्वागत-पट्टी।
class CommSquad extends StatefulWidget {
  const CommSquad({super.key, this.initial});
  final List<(FriendRow, FriendStatus?)>? initial;
  @override
  State<CommSquad> createState() => _CommSquadState();
}

class _CommSquadState extends State<CommSquad> {
  late Future<List<(FriendRow, FriendStatus?)>> _f = _load();

  Future<List<(FriendRow, FriendStatus?)>> _load() async {
    if (widget.initial != null) return widget.initial!;
    final st = AppScope.read(context);
    final tg = TogetherService.of(st.cloud);
    final l = [for (final f in await st.cloud.friends()) if (f.status == 'ok' && !tg.blocked.contains(f.uid)) f];
    final stat = await tg.statuses(l);
    return [for (final f in l) (f, stat[f.uid])];
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final pal = CommPalette.of();
    return FutureBuilder<List<(FriendRow, FriendStatus?)>>(
      future: _f,
      builder: (context, snap) {
        final l = [...?snap.data];
        final now = st.now;
        l.sort((a, b) => (b.$2?.liveAt(now) ?? false ? 1 : 0).compareTo(a.$2?.liveAt(now) ?? false ? 1 : 0));
        final live = l.where((e) => e.$2?.liveAt(now) ?? false).length;
        void add() => Navigator.push(context, page(const FriendsScreen(openAdd: true))).then((_) => setState(() { _f = _load(); }));
        final addHex = OpGesture(
          key: const ValueKey('cx_squad_add'),
          behavior: HitTestBehavior.opaque,
          onTap: add,
          child: SizedBox(
            width: 52,
            child: Column(children: [
              HexAvatar(size: 40, ring: pal.accent2, glow: false, child: Container(width: 60, height: 60, color: G.deep(pal.accent2, .4), child: Icon(Icons.person_add_alt_1_rounded, size: 30, color: G.lift(pal.accent2, .5)))),
              const SizedBox(height: 3),
              Text(s.t('cx_add'), maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 11, color: G.lift(pal.accent2, .4), height: 1.1)),
            ]),
          ),
        );
        return CommCard(
          key: const ValueKey('cx_squad'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (commLook == CommLook.utsav) const Padding(padding: EdgeInsets.only(bottom: 4), child: CommGarland()),
            Row(children: [
              Expanded(
                child: Text(s.f('cx_hello', {'n': firstName(st.profile.name)}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: Plain.on ? Plain.green : Duo.light ? G.readable(pal.accent) : Color.lerp(pal.accent, Colors.white, .35), height: 1.1, shadows: Duo.light ? null : [OpTextGlow(color: pal.accent.withValues(alpha: .5), blurRadius: 8)])),
              ),
              // 25 दिसं (निदेशक): लंबा वाक्य नहीं — दोस्त न हों तो नमस्ते की ही पंक्ति में छोटा, लूप में पॉप होता बटन
              if (l.isEmpty && snap.hasData)
                LoopBtn(
                  key: const ValueKey('cx_squad_add'),
                  label: s.t('lay_add_friend'),
                  icon: Icons.person_add_alt_1_rounded,
                  height: 34,
                  fontSize: 13.5,
                  expand: false,
                  arrow: false,
                  onTap: add,
                ),
              if (live > 0) ...[
                const PulseDot(color: G.green, size: 8),
                const SizedBox(width: 5),
                Text(s.f('cx_squad_live', {'n': live}), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: Duo(0xFF7CF5B0, 0xFF086D34, 0xFF0F7036))),
              ],
            ]),
            if (!(l.isEmpty && snap.hasData)) const SizedBox(height: 6),
            if (!(l.isEmpty && snap.hasData))
              SizedBox(
                height: 48 + MediaQuery.textScalerOf(context).scale(24.4), // नाम की दो पंक्ति, बड़े अक्षर पर भी
                child: Stack(children: [
                  if (commLook == CommLook.tara) Positioned.fill(child: CustomPaint(painter: _LinkPainter(n: l.length + 1, color: pal.accent))),
                  ListView(scrollDirection: Axis.horizontal, children: [
                  for (final (f, p) in l)
                    OpGesture(
                      key: ValueKey('cx_squad_${f.uid}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => showFriendSheet(context, f, status: p),
                      child: SizedBox(
                        width: 60,
                        child: Column(children: [
                          HexAvatar(
                            size: 40,
                            ring: commColorFor(f.username),
                            online: p?.liveAt(now) ?? false,
                            child: FriendPhotoOr(uid: f.uid, size: 60, fallback: LetterFace(f.username, color: commColorFor(f.username))),
                          ),
                          const SizedBox(height: 3),
                          // नाम "…" से न कटे: "_" के बाद दूसरी पंक्ति (अदृश्य तोड़-बिंदु)
                          Text(f.username.replaceAll('_', '_\u200B'), maxLines: 2, textAlign: TextAlign.center, semanticsLabel: f.username, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 11, color: Duo(0xFFDCE2FF, 0xFF3A425E, 0xFF56657A), height: 1.1)),
                        ]),
                      ),
                    ),
                  addHex,
                  // नियॉन: स्क्वॉड के ख़ाली खाने (5 तक) — "और साथी जोड़ें" का न्योता
                  if (commLook == CommLook.neon)
                    for (var i = l.length + 1; i < 5; i++)
                      SizedBox(width: 52, child: Column(children: [HexAvatar(size: 40, ring: pal.accent.withValues(alpha: .35), glow: false, child: Container(width: 60, height: 60, color: const Duo(0xFF0B1030, 0xFFFFFDF6, 0xFFFFFFFF))), const SizedBox(height: 3), const Text('—', style: TextStyle(color: Duo(0x667A84A8, 0x667A84A8, 0x66B9C4D3), fontSize: 11, height: 1.1))])),
                ]),
                ]),
              ),
          ]),
        );
      },
    );
  }
}

/// पहला नाम ("आरव कुमार" → "आरव")
String firstName(String n) {
  final p = n.trim().split(RegExp(r'\s+'));
  return p.isEmpty || p.first.isEmpty ? 'साथी' : p.first;
}

/// तारामंडल-रूप: साथियों के अवतारों को जोड़ती रेखा (बिंदुदार) — "हम सब जुड़े हैं"
class _LinkPainter extends CustomPainter {
  _LinkPainter({required this.n, required this.color});
  final int n;
  final Color color;
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = color.withValues(alpha: .45)
      ..strokeWidth = 1.2;
    for (var i = 0; i < n - 1; i++) {
      final a = Offset(28.0 + i * 56, 22), b = Offset(28.0 + (i + 1) * 56, 22);
      for (var x = a.dx + 22; x < b.dx - 22; x += 6) {
        canvas.drawLine(Offset(x, a.dy), Offset(x + 3, a.dy), p);
      }
    }
  }

  @override
  bool shouldRepaint(_LinkPainter o) => o.n != n || o.color != color;
}

/// बुलावे का लिंक: Play-संस्करण → Play Store; direct/सिपाही → ALFA की वेबसाइट (APK वहीं/WhatsApp से)
String alfaInviteLink() => Flavor.isDirect ? 'https://www.alfaacademy.in' : 'https://play.google.com/store/apps/details?id=${Flavor.packageId}';

/// दोस्त को ALFA (OPrep) में बुलाओ — बुलावे का पाठ + अपना ID, फ़ोन की share sheet से
Future<void> inviteToAlfa(BuildContext context) async {
  final st = AppScope.read(context);
  final s = st.s;
  final u = st.cloud.signedIn ? st.cloud.username : null;
  final text = s.f(u == null ? 'cx_invite_msg0' : 'cx_invite_msg', {'u': u ?? '', 'l': alfaInviteLink()});
  try {
    await SharePlus.instance.share(ShareParams(text: text));
  } catch (_) {
    if (context.mounted) toast(context, s.t('cx_invite_fail'));
  }
}
