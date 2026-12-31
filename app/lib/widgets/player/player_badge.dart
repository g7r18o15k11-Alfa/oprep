// साझा प्लेयर-बैज (निदेशक, दूसरा फ़ीडबैक भाग 2 — "स्थायी नियम (7)"): साइड पैनल वाले प्रोफ़ाइल-बैज की शैली हर जगह —
// षट्कोण फ़्रेम में अवतार/फ़ोटो, उसके नीचे "लेवल N", नाम, ID (@यूज़र नेम), रैंक-नाम (ब्रॉन्ज़/सिल्वर/गोल्ड…) और सिक्के।
// फ़्रेम, चमक और रैंक-पट्टी का रंग रैंक (kLevelTable) से: ब्रॉन्ज़ = काँसा, सिल्वर = चाँदी, गोल्ड = सोना …
// 3 आकार: large (साइड पैनल, प्रोफ़ाइल पन्ना), medium (PlayerBar, ऊपरी कार्ड), small (लीडरबोर्ड/दोस्त-सूची की पंक्ति)।
// किसी दूसरे खिलाड़ी का बैज: PlayerBadgeData.fromBoardRow / fromFriendRow / fromMember / fromPublicProfile।
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_avatar/oprep_avatar.dart' show kLevelTable, LevelInfo;

import '../../cloud/cloud_service.dart' show BoardRow, FriendRow, MemberRow;
import '../../core/app_state.dart';
import '../../core/profile_look.dart';
import '../../integrations.dart';
import '../../screens/person_sheet.dart' show PublicProfile;
import '../common.dart';
import '../gfx/game.dart';
import '../photo_avatar.dart' show MyPhotoOr, FriendPhotoOr, PersonPhotoOr;
import '../sensitive.dart';

/// बैज का आकार — large: साइड पैनल/प्रोफ़ाइल पन्ना (षट्कोण 62 dp) · medium: PlayerBar/ऊपरी कार्ड (44 dp) ·
/// small: सूची की पतली पंक्ति (32 dp; "LV n" छोटा)
enum PlayerBadgeSize { large, medium, small }

/// बैज का डेटा — अपना ([PlayerBadgeData.me]) या किसी दूसरे खिलाड़ी का (लीडरबोर्ड/दोस्त/ग्रुप/सार्वजनिक प्रोफ़ाइल से)।
class PlayerBadgeData {
  const PlayerBadgeData({
    required this.name,
    this.username,
    this.uid,
    this.level = 0,
    this.coins,
    this.equipped = const {},
    this.rankName,
    this.photo,
    this.isMe = false,
    this.friendPhoto = false,
  });

  /// दिखने वाला नाम (दूसरों के लिए अक्सर यूज़र नेम ही)
  final String name;

  /// बिना "@" के; null/ख़ाली = ID-पट्टी नहीं
  final String? username;
  final String? uid;

  /// लेवल-तालिका का index (0 = ब्रॉन्ज़ / "लेवल 1")
  final int level;

  /// null = सिक्के नहीं दिखते
  final int? coins;

  /// अवतार का पहना सामान (कार्टून योद्धा)
  final Set<String> equipped;

  /// रैंक-नाम ख़ुद देना हो तो (null = लेवल-तालिका से, भाषा के हिसाब से)
  final String? rankName;

  /// अवतार की जगह कोई और चित्र (null = कार्टून योद्धा; [isMe] हो तो अपनी फ़ोटो पहले)
  final Widget? photo;

  /// अपना बैज: अपनी फ़ोटो (हो तो), नाम/ID रिकॉर्डिंग में छिपते हैं
  final bool isMe;

  /// आपसी दोस्त की फ़ोटो दिखे (सिर्फ़ दोस्तों वाली जगहों पर true)
  final bool friendPhoto;

  int get levelIndex => level.clamp(0, kLevelTable.length - 1);
  LevelInfo get tier => kLevelTable[levelIndex];

  /// "लेवल 1" में दिखने वाली संख्या
  int get levelNo => levelIndex + 1;
  String rankNameIn(String lang) => rankName ?? tier.name(lang);

  /// मेरा अपना बैज (AppState से)
  factory PlayerBadgeData.me(AppState st) => PlayerBadgeData(
        name: st.profile.name.isEmpty ? 'OPrep' : st.profile.name,
        username: st.cloud.signedIn ? st.cloud.username : null,
        uid: st.cloud.signedIn ? st.cloud.uid : null,
        level: st.coins.levelIndex,
        coins: st.coins.balance,
        equipped: st.coins.equippedSet,
        isMe: true,
      );

  /// लीडरबोर्ड की पंक्ति से ([coins] = उस बोर्ड के सिक्के)
  factory PlayerBadgeData.fromBoardRow(BoardRow r, {bool me = false}) =>
      PlayerBadgeData(name: r.username, username: r.username, uid: r.uid, level: r.level, coins: r.coins, equipped: r.equipped.toSet(), isMe: me);

  /// मित्र-सूची की पंक्ति से (लेवल/सिक्के वहाँ नहीं — [level]/[coins] अलग से दें, जैसे FriendCard से)
  factory PlayerBadgeData.fromFriendRow(FriendRow f, {int level = 0, int? coins, Set<String> equipped = const {}}) => PlayerBadgeData(
        name: f.username,
        username: f.username,
        uid: f.uid,
        level: level,
        coins: coins,
        equipped: equipped,
        friendPhoto: f.status == 'ok',
      );

  /// ग्रुप-सदस्य से
  factory PlayerBadgeData.fromMember(MemberRow m) => PlayerBadgeData(name: m.username, username: m.username, uid: m.uid, level: m.level);

  /// सार्वजनिक प्रोफ़ाइल (users/{uid}) से — [coins] = कुल कमाए सिक्के (earned)
  factory PlayerBadgeData.fromPublicProfile(PublicProfile p, {bool friend = false}) => PlayerBadgeData(
        name: p.username,
        username: p.username,
        uid: p.uid,
        level: p.level,
        coins: p.earned,
        equipped: p.equipped.toSet(),
        friendPhoto: friend,
      );
}

/// रैंक के रंग: हल्का · मुख्य · गहरा (फ़्रेम, रैंक-पट्टी, चमक)
List<Color> tierColors(LevelInfo t) => Plain.on ? const [Plain.blue, Plain.blue, Plain.blue] : [opShade(t.bright, Colors.white, .55), t.bright, t.colorDark];

/// साझा प्लेयर-बैज। [onTap] = पूरा बैज छूने पर (जैसे प्रोफ़ाइल)। [showCoins] false = सिक्के बैज में नहीं
/// (PlayerBar सिक्के अपनी चमकती पट्टी में अलग दिखाती है)। [idFallback] = यूज़र नेम न हो तो ID की जगह (जैसे "यूज़र नेम बनाएँ")।
class PlayerBadge extends StatelessWidget {
  const PlayerBadge({
    super.key,
    required this.data,
    this.size = PlayerBadgeSize.medium,
    this.onTap,
    this.showCoins = true,
    this.showRank = true,
    this.idFallback,
    this.nameKey,
    this.idKey,
    this.levelKey,
    this.avatarKey,
    this.semanticsLabel,
  });
  final PlayerBadgeData data;
  final PlayerBadgeSize size;
  final VoidCallback? onTap;
  final bool showCoins, showRank;
  final Widget? idFallback;

  /// पुराने टेस्ट/मार्गदर्शन की कुंजियाँ बनी रहें (जैसे 'drawer_name', 'home_username')
  final Key? nameKey, idKey, levelKey, avatarKey;

  /// स्क्रीन-रीडर ("मेरी प्रोफ़ाइल")
  final String? semanticsLabel;

  /// षट्कोण की चौड़ाई (ऊँचाई ≈ 1.08×)
  static double hexWidth(PlayerBadgeSize s) => switch (s) { PlayerBadgeSize.large => 62, PlayerBadgeSize.medium => 42, PlayerBadgeSize.small => 32 };

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final lang = st.lang;
    final tier = data.tier;
    final hw = hexWidth(size);
    final avatar = PlayerHexAvatar(data: data, size: size, levelKey: levelKey, key: avatarKey);
    final nameSize = switch (size) { PlayerBadgeSize.large => 22.0, PlayerBadgeSize.medium => 17.0, PlayerBadgeSize.small => 14.5 };
    final hasId = data.username != null && data.username!.isNotEmpty;
    final idText = s.f('ga_id', {'u': '@${data.username ?? ''}'});
    Widget priv(Widget w) => data.isMe ? Sensitive(child: w) : w;

    final name = priv(KeyedSubtree(key: nameKey, child: _FitName(data.name, size: nameSize, min: nameSize - 5, glow: size == PlayerBadgeSize.large)));
    Widget? id;
    if (hasId) {
      id = priv(FittedBox(
        key: idKey,
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        // medium में रैंक साथ न हो तो (PlayerBar) ID बड़ा — 12 (समीक्षा 13: ≈7dp पढ़ने में कठिन)
        child: GoldTag(idText, size: switch (size) { PlayerBadgeSize.large => 12.5, PlayerBadgeSize.medium => showRank ? 10.5 : 12, PlayerBadgeSize.small => 9.5 }),
      ));
    } else if (idFallback != null) {
      id = idFallback;
    }
    final rank = showRank
        ? PlayerRankChip(text: data.rankNameIn(lang), tier: tier, height: switch (size) { PlayerBadgeSize.large => 22, PlayerBadgeSize.medium => 18, PlayerBadgeSize.small => 16 })
        : null;
    final coins = showCoins && data.coins != null
        ? Row(mainAxisSize: MainAxisSize.min, children: [
            GoldCoin(size: size == PlayerBadgeSize.large ? 15 : 12.5),
            const SizedBox(width: 3),
            Text(compactCoins(data.coins!, lang),
                key: const ValueKey('player_badge_coins'), style: numStyle(size == PlayerBadgeSize.large ? 13.5 : 12, color: G.gold1)),
          ])
        : null;

    final List<Widget> col;
    switch (size) {
      case PlayerBadgeSize.large:
        col = [
          name,
          if (id != null) ...[const SizedBox(height: 3), Align(alignment: Alignment.centerLeft, child: id)],
          const SizedBox(height: 5),
          Row(children: [
            if (rank != null) Flexible(child: rank),
            if (rank != null && coins != null) const SizedBox(width: 7),
            ?coins,
          ]),
        ];
      case PlayerBadgeSize.medium:
        col = [
          name,
          const SizedBox(height: 2),
          Row(children: [
            if (id != null) Flexible(flex: 3, child: id),
            if (id != null && rank != null) const SizedBox(width: 5),
            if (rank != null) Flexible(flex: 2, child: rank),
            if (coins != null) ...[const SizedBox(width: 6), coins],
          ]),
        ];
      case PlayerBadgeSize.small:
        col = [
          name,
          const SizedBox(height: 1),
          Row(children: [
            if (rank != null) Flexible(child: rank),
            if (coins != null) ...[const SizedBox(width: 6), coins],
          ]),
        ];
    }
    Widget badge = Row(mainAxisSize: MainAxisSize.min, children: [
      avatar,
      SizedBox(width: size == PlayerBadgeSize.small ? 6 : 8),
      // पट्टी की ऊँचाई तय है: बहुत बड़े अक्षर (×1.3) पर नाम और ID की दो पंक्तियाँ इसी में रहें
      Flexible(child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: col))),
    ]);
    // षट्कोण की चौड़ाई से छोटी जगह न मिले (हर पंक्ति में अवतार पूरा दिखे)
    badge = ConstrainedBox(constraints: BoxConstraints(minWidth: hw), child: badge);
    if (onTap == null) return badge;
    return Semantics(
      button: true,
      label: semanticsLabel ?? data.name,
      child: OpGesture(behavior: HitTestBehavior.opaque, onTap: onTap, child: badge),
    );
  }
}

/// नाम का गोला: हल्का नीला, पहला अक्षर नीला
class PlainInitial extends StatelessWidget {
  const PlainInitial(this.name, {super.key, this.size = 32});
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) {
    final n = name.replaceFirst('@', '').trim();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: Plain.tint2), // oval-ok: नाम का गोला
      child: n.isEmpty
          ? Icon(Icons.person_rounded, size: size * .6, color: Plain.blue)
          : Text(n.characters.first.toUpperCase(),
          textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: size * .46, color: Plain.blue, height: 1.1)),
    );
  }
}

/// षट्कोण फ़्रेम (रैंक के रंग की धातु + चमक) में अवतार/फ़ोटो, नीचे "लेवल N" (small में "LV N")
class PlayerHexAvatar extends StatelessWidget {
  const PlayerHexAvatar({super.key, required this.data, this.size = PlayerBadgeSize.medium, this.levelKey, this.showLevel = true});
  final PlayerBadgeData data;
  final PlayerBadgeSize size;
  final Key? levelKey;
  final bool showLevel;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    // खंड G: अपना बैज = MY PROFILE की सज्जा (फ़्रेम-रंग, षट्कोण-शैली) — केवल इसी फ़ोन में, दूसरों के बैज पर असर नहीं
    if (!data.isMe) return _build(context, st, null);
    final look = ProfileLook.of(st);
    return ListenableBuilder(listenable: look, builder: (context, _) => _build(context, st, look));
  }

  /// सादा रूप: नाम का गोला (पहला अक्षर) या अपनी/दोस्त की फ़ोटो; षट्कोण, धातु, चमक नहीं। लेवल नाम के पास पाठ में।
  Widget _plain(BuildContext context) {
    final d = PlayerBadge.hexWidth(size) - (size == PlayerBadgeSize.medium ? 6 : 2);
    final fallback = data.photo ?? PlainInitial(data.name, size: d);
    final pic = data.isMe
        ? MyPhotoOr(size: d, fallback: fallback)
        : (data.friendPhoto && data.uid != null ? FriendPhotoOr(uid: data.uid!, size: d, fallback: fallback) : PersonPhotoOr(uid: data.uid, size: d, fallback: fallback));
    return SizedBox(width: d + 2, height: d, child: ClipOval(child: SizedBox(width: d, height: d, child: pic))); // oval-ok: नाम का गोला
  }

  Widget _build(BuildContext context, AppState st, ProfileLook? look) {
    final s = st.s;
    if (Plain.on) return _plain(context);
    final lite = GfxScope.lite(context);
    final tier = data.tier;
    final tc = look?.frameColors ?? tierColors(tier);
    final hexStyle = look?.hexStyle ?? 'hx_solid';
    final w = PlayerBadge.hexWidth(size);
    final h = w * 1.08;
    final pad = size == PlayerBadgeSize.large ? 3.0 : 2.2;
    final inner = w - pad * 2;
    final fallback = data.photo ?? Integrations.avatar(level: data.levelIndex, size: inner, equipped: data.equipped, animate: false);
    final pic = data.isMe
        ? MyPhotoOr(size: inner, fallback: fallback)
        : (data.friendPhoto && data.uid != null ? FriendPhotoOr(uid: data.uid!, size: inner, fallback: fallback) : PersonPhotoOr(uid: data.uid, size: inner, fallback: fallback));
    final tagText = size == PlayerBadgeSize.small ? s.f('ga_lv', {'n': data.levelNo}) : s.f('plb_level', {'n': data.levelNo});
    final tagSize = switch (size) { PlayerBadgeSize.large => 10.5, PlayerBadgeSize.medium => 8.5, PlayerBadgeSize.small => 7.5 };
    // large: टैग षट्कोण के नीचे (अलग जगह); medium/small: षट्कोण के निचले किनारे पर चढ़ा (पट्टी पतली रहे)
    final tagBelow = size == PlayerBadgeSize.large ? 9.0 : 4.0;
    return SizedBox(
      width: w + 2,
      height: h + (showLevel ? tagBelow : 0),
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        _HexFrame(
          width: w,
          height: h,
          pad: pad,
          colors: tc,
          glowColor: tc[1],
          hexStyle: hexStyle,
          // चमक-लूप केवल बड़े बैज पर (गति-बजट: PlayerBar हर पन्ने पर है)
          loop: hexStyle == 'hx_glow' && size == PlayerBadgeSize.large && !GfxScope.still(context),
          lite: lite,
          small: size == PlayerBadgeSize.small,
          child: ClipPath(clipper: const PlayerHexClip(), child: ColoredBox(color: G.s1, child: FittedBox(fit: BoxFit.cover, child: SizedBox(width: inner, height: inner, child: pic)))),
        ),
        if (showLevel)
          Positioned(
            bottom: 0,
            child: Container(
              key: levelKey,
              padding: EdgeInsets.symmetric(horizontal: size == PlayerBadgeSize.small ? 4 : 6, vertical: .5),
              decoration: ShapeDecoration(shape: const SlantBorder(slant: 4), gradient: OpLinear(colors: [tc[0], tc[1]])),
              child: Text(tagText,
                  maxLines: 1,
                  style: TextStyle(fontFamily: 'Mukta', fontFamilyFallback: const ['SpaceGrotesk', 'OPrepSymbols'], fontWeight: FontWeight.w800, fontSize: tagSize, color: const Duo(0xFF1B1405, 0xFF1B1405, 0xFFFFFFFF), height: 1.25)),
            ),
          ),
      ]),
    );
  }
}

/// षट्कोण फ़्रेम: धातु-gradient + चमक; [hexStyle] 'hx_double' = अंदर दूसरी पतली रेखा, 'hx_glow' = तेज़ चमक
/// ([loop] = धीमी धड़कन; "एनिमेशन बंद"/lite पर स्थिर)
class _HexFrame extends StatefulWidget {
  const _HexFrame({
    required this.width,
    required this.height,
    required this.pad,
    required this.colors,
    required this.glowColor,
    required this.hexStyle,
    required this.loop,
    required this.lite,
    required this.small,
    required this.child,
  });
  final double width, height, pad;
  final List<Color> colors;
  final Color glowColor;
  final String hexStyle;
  final bool loop, lite, small;
  final Widget child;
  @override
  State<_HexFrame> createState() => _HexFrameState();
}

class _HexFrameState extends State<_HexFrame> with SingleTickerProviderStateMixin {
  AnimationController? _c;

  void _sync() {
    if (widget.loop) {
      _c ??= AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);
    } else {
      _c?.dispose();
      _c = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_HexFrame old) {
    super.didUpdateWidget(old);
    if (old.loop != widget.loop) _sync();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  Widget _frame(double pulse) {
    final w = widget;
    final glow = w.hexStyle == 'hx_glow';
    final blur = (w.small ? 6.0 : 12.0) * (glow ? 1.5 + pulse : 1);
    Widget inner = w.child;
    if (w.hexStyle == 'hx_double') {
      inner = Stack(fit: StackFit.passthrough, children: [
        inner,
        Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _HexLine(color: w.colors[0], width: w.small ? 1.2 : 1.8)))),
      ]);
    }
    return Container(
      width: w.width,
      height: w.height,
      padding: EdgeInsets.all(w.pad),
      decoration: ShapeDecoration(
        shape: const PlayerHexShape(),
        gradient: OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: w.colors),
        shadows: w.lite ? null : [OpGlow(color: w.glowColor.withValues(alpha: glow ? .75 : .6), blurRadius: blur, spreadRadius: glow ? 1 + pulse * 2 : 0)],
      ),
      child: inner,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return _frame(widget.hexStyle == 'hx_glow' ? .5 : 0);
    return RepaintBoundary(child: AnimatedBuilder(animation: c, builder: (_, _) => _frame(c.value)));
  }
}

class _HexLine extends CustomPainter {
  _HexLine({required this.color, required this.width});
  final Color color;
  final double width;
  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(width * 1.6);
    canvas.drawPath(hexPath(r.size).shift(r.topLeft), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color.withValues(alpha: .9));
  }

  @override
  bool shouldRepaint(_HexLine o) => o.color != color || o.width != width;
}

/// रैंक-नाम की तिरछी धातु-पट्टी (ब्रॉन्ज़/सिल्वर/गोल्ड… रंग में)
class PlayerRankChip extends StatelessWidget {
  const PlayerRankChip({super.key, required this.text, required this.tier, this.height = 20});
  final String text;
  final LevelInfo tier;
  final double height;
  @override
  Widget build(BuildContext context) {
    if (Plain.on) {
      return Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: const ShapeDecoration(shape: SlantBorder(), color: Plain.tint),
        child: Center(widthFactor: 1, child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: height * .6, color: Plain.navy, height: 1.1)))),
      );
    }
    final tc = tierColors(tier);
    return Container(
      height: height,
      padding: EdgeInsets.symmetric(horizontal: height * .4),
      decoration: ShapeDecoration(
        shape: const ChamferShape(cut: 5),
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tc[0], tc[1], tc[2]], stops: const [0, .55, 1]),
      ),
      // समीक्षा 13 🟠7: hi-320 पर "प्लैटि…" — रैंक का नाम कटे नहीं, जगह कम हो तो अक्षर छोटे (FittedBox)
      child: Center(
        widthFactor: 1,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text,
              maxLines: 1,
              style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: height * .58, color: const Duo(0xFF1B1405, 0xFF1B1405, 0xFFFFFFFF), height: 1.1)),
        ),
      ),
    );
  }
}

/// षट्कोण आकार (फ़्रेम)
class PlayerHexShape extends ShapeBorder {
  const PlayerHexShape();
  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => hexPath(rect.size).shift(rect.topLeft);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}
  @override
  ShapeBorder scale(double t) => this;
}

/// षट्कोण में काटने वाला clipper (फ़ोटो/अवतार)
class PlayerHexClip extends CustomClipper<Path> {
  const PlayerHexClip();
  @override
  Path getClip(Size size) => hexPath(size);
  @override
  bool shouldReclip(PlayerHexClip o) => false;
}

/// पूरा नाम एक पंक्ति में: [size] से [min] तक छोटा, फिर भी न आए तो "…"; सफ़ेद→सुनहरा। [glow] = साइड पैनल जैसी धीमी चमक।
class _FitName extends StatelessWidget {
  const _FitName(this.text, {required this.size, required this.min, this.glow = false});
  final String text;
  final double size, min;
  final bool glow;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        var f = size;
        TextStyle style(double x) => TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: x, color: C.hi, height: 1.15, letterSpacing: .2);
        if (box.maxWidth.isFinite) {
          while (f > min) {
            final tp = TextPainter(
              text: TextSpan(text: text, style: style(f)),
              textDirection: TextDirection.ltr,
              textScaler: MediaQuery.textScalerOf(context),
              maxLines: 1,
            )..layout(maxWidth: box.maxWidth);
            if (!tp.didExceedMaxLines) break;
            f -= .5;
          }
        }
        if (glow) return GoldHeading(text, size: f, bracket: false, padding: EdgeInsets.zero);
        return ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => const OpLinear(colors: [G.hi, Duo(0xFFFFE27A, 0xFF6B4500, 0xFF1457B8), Duo(0xFFFFB300, 0xFF9A5C00, 0xFF1457B8)], stops: [0, .55, 1]).createShader(r),
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style(f)),
        );
      });
}
