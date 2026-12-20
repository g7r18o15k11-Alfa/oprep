import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../core/flavor.dart';

import '../cloud/cloud_service.dart';
import '../cloud/live_service.dart';
import '../cloud/together_service.dart';
import '../widgets/common.dart';
import '../widgets/community_ui.dart';
import '../widgets/gfx/game.dart' show G;
import '../widgets/photo_avatar.dart';
import 'challenges.dart';
import 'cloud_ui.dart';
import 'coinloot.dart';
import 'friends.dart';
import 'qa.dart';

/// कम्युनिटी (निदेशक, 20 दिसं: "आते ही ख़ुशी आए"): [PlayerBar] → बड़ा "कम्युनिटी" → 🔊🔔भाषा (बाएँ "अभी N पढ़ रहे") →
/// "आपके साथी" (षट्कोण अवतार, ऑनलाइन धड़कन) → छोटा लीडरबोर्ड → पाँच पट्टियाँ, हर एक पर केवल शीर्षक।
/// विवरण/निर्देश उस पट्टी के अंदर वाले पन्ने पर। कोई नक़ली पोस्ट/छात्र/गिनती नहीं।
class CommunityTab extends StatelessWidget {
  const CommunityTab({super.key, this.phase, this.squad});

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
    final pal = CommPalette.of();
    Widget tile(Key key, IconData icon, Color color, String t, void Function() open, {int badge = 0, bool minorOk = false}) {
      final locked = minor && !minorOk;
      final k = signed && !locked ? color : G.faint;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8, right: 4),
        child: KeyedSubtree(
          key: key,
          child: CommStrip(
            color: k,
            height: 46,
            lead: CommHexIcon(icon, color: k, size: 30),
            title: s.t(t),
            trailing: signed && !locked ? commGo(k, badge: badge) : const Icon(Icons.lock_outline_rounded, size: 18, color: C.yellowText),
            onTap: locked ? () => toast(context, s.t('cl_minor')) : signed ? open : () => googleLogin(context),
          ),
        ),
      );
    }

    return CommBackdrop(
      phase: phase,
      child: ListView(padding: const EdgeInsets.fromLTRB(10, 4, 12, 24), children: [
        // PlayerBar → "कम्युनिटी" → औज़ार-पंक्ति अब HomeShell लगाता है (साझा, हर टैब पर) — यहाँ केवल "अभी N पढ़ रहे"
        const Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.only(bottom: 6), child: StudyingNowChip())),
        if (!signed) ...[const AccountCard(), const SizedBox(height: 10)] else ...[CommSquad(initial: squad), const SizedBox(height: 8)],
        const LeaderboardCard(compact: true),
        const SizedBox(height: 10),
        tile(const ValueKey('cm_friends'), Icons.people_alt_rounded, pal.strips[0], 'cx_friends', () => Navigator.push(context, page(const FriendsScreen())), minorOk: true),
        ListenableBuilder(
          listenable: LiveService.of(st.cloud),
          builder: (c, _) => tile(const ValueKey('cm_challenges'), Icons.sports_kabaddi_rounded, pal.strips[1], 'cx_play', () => openChallenges(context),
              badge: signed ? LiveService.of(st.cloud).badge : 0),
        ),
        tile(const ValueKey('cm_groups'), Icons.groups_rounded, pal.strips[2], 'cx_groups', () => Navigator.push(context, page(const GroupsScreen()))),
        tile(const ValueKey('cm_loot'), Icons.bolt_rounded, pal.strips[3], 'cx_loot', () => openCoinLoot(context)),
        tile(const ValueKey('cm_qa'), Icons.question_answer_rounded, pal.strips[4], 'cx_qa', () => openQa(context)),
        // नया (निदेशक-हाँ, 20 दिसं): दोस्त को ALFA में बुलाओ — फ़ोन की share sheet (WhatsApp आदि) पर बुलावा + अपना ID
        Padding(
          padding: const EdgeInsets.only(top: 4, right: 4),
          child: CommStrip(
            key: const ValueKey('cm_invite'),
            color: pal.accent2,
            height: 46,
            hot: true,
            lead: CommHexIcon(Icons.share_rounded, color: pal.accent2, size: 30),
            title: s.t('cx_invite'),
            trailing: commGo(pal.accent2),
            onTap: () => inviteToAlfa(context),
          ),
        ),
      ]),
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
        void add() => Navigator.push(context, page(const FriendsScreen(openAdd: true))).then((_) => setState(() => _f = _load()));
        final addHex = GestureDetector(
          key: const ValueKey('cx_squad_add'),
          behavior: HitTestBehavior.opaque,
          onTap: add,
          child: SizedBox(
            width: 52,
            child: Column(children: [
              HexAvatar(size: 40, ring: pal.accent2, glow: false, child: Container(width: 60, height: 60, color: G.deep(pal.accent2, .4), child: Icon(Icons.person_add_alt_1_rounded, size: 30, color: Color.lerp(pal.accent2, Colors.white, .5)))),
              const SizedBox(height: 3),
              Text(s.t('cx_add'), maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 11, color: Color.lerp(pal.accent2, Colors.white, .4), height: 1.1)),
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
                    style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: Color.lerp(pal.accent, Colors.white, .35), height: 1.1, shadows: [Shadow(color: pal.accent.withValues(alpha: .5), blurRadius: 8)])),
              ),
              if (live > 0) ...[
                const PulseDot(color: G.green, size: 8),
                const SizedBox(width: 5),
                Text(s.f('cx_squad_live', {'n': live}), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF7CF5B0))),
              ],
            ]),
            const SizedBox(height: 6),
            if (l.isEmpty && snap.hasData)
              Row(children: [
                addHex,
                const SizedBox(width: 8),
                Expanded(child: Text(s.t('cx_squad_none'), maxLines: 2, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFFE6EAFF), height: 1.25))),
              ])
            else
              SizedBox(
                height: 66,
                child: Stack(children: [
                  if (commLook == CommLook.tara) Positioned.fill(child: CustomPaint(painter: _LinkPainter(n: l.length + 1, color: pal.accent))),
                  ListView(scrollDirection: Axis.horizontal, children: [
                  for (final (f, p) in l)
                    GestureDetector(
                      key: ValueKey('cx_squad_${f.uid}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => showFriendSheet(context, f, status: p),
                      child: SizedBox(
                        width: 56,
                        child: Column(children: [
                          HexAvatar(
                            size: 40,
                            ring: commColorFor(f.username),
                            online: p?.liveAt(now) ?? false,
                            child: FriendPhotoOr(uid: f.uid, size: 60, fallback: LetterFace(f.username, color: commColorFor(f.username))),
                          ),
                          const SizedBox(height: 3),
                          Text(f.username, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 11, color: Color(0xFFDCE2FF), height: 1.1)),
                        ]),
                      ),
                    ),
                  addHex,
                  // नियॉन: स्क्वॉड के ख़ाली खाने (5 तक) — "और साथी जोड़ें" का न्योता
                  if (commLook == CommLook.neon)
                    for (var i = l.length + 1; i < 5; i++)
                      SizedBox(width: 52, child: Column(children: [HexAvatar(size: 40, ring: pal.accent.withValues(alpha: .35), glow: false, child: Container(width: 60, height: 60, color: const Color(0xFF0B1030))), const SizedBox(height: 3), const Text('—', style: TextStyle(color: Color(0x667A84A8), fontSize: 11, height: 1.1))])),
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
