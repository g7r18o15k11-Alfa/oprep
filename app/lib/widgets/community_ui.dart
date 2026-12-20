// कम्युनिटी (साथी) के सभी पन्नों का साझा रूप — निदेशक, 20 दिसं 2026:
// "कम्युनिटी में आते ही ख़ुशी आनी चाहिए — हाँ, मैं अपनी कम्युनिटी में आ गया।"
//
// ढाँचा (हर पन्ना): [PlayerBar] → [बड़ा, बीच का, कम ऊँचा पन्ना-शीर्षक] → [🔊 🔔 भाषा की पंक्ति] → सामग्री।
// नियम (/channel_private/oprep-global-ui-rules.md): क्षैतिज तिरछी पट्टियाँ (ओवल/पिल नहीं), बटन 40–44dp,
// पट्टी पर केवल शीर्षक, निर्देश 1–2 पंक्ति (ज़्यादा हो तो अलग छोटी पट्टियाँ), रंग = अर्थ, 2D सपाट बैज नहीं।
// गति-बजट: पीछे का एक धीमा लूप (CommBackdrop) + सबसे ज़रूरी बटन की चमक; बाकी स्थिर। lite/कम-एनिमेशन में सब स्थिर।
//
// PlayerBar और PageTitle गेमिंग-थ्रेड के साझा विजेट हैं; जब तक वे शाखा में नहीं आते, यहाँ [CommPlayerBar] और
// [CommTitle] उनकी जगह रखते हैं — आते ही केवल इन दो की देह बदलनी है, कोई पन्ना नहीं।
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../integrations.dart';
import '../screens/inbox.dart' show NotifyBell;
import '../screens/home.dart' show LangDropChip;
import 'common.dart';
import 'gfx/game.dart';
import 'photo_avatar.dart';
import 'sensitive.dart';
import 'voice_button.dart';

// ------------------------------------------------------------------ रूप (थीम)

/// कम्युनिटी के तीन प्रस्तावित रूप (निदेशक इनमें से एक चुनेंगे; बाकी फिर हटेंगे)।
enum CommLook {
  /// "साथियों का उत्सव" — गर्म सुनहरा-नारंगी-गुलाबी, ऊपर उठती रोशनी की बूँदें (दीये/मेले जैसा अपनापन)
  utsav,

  /// "नियॉन स्क्वॉड" — आसमानी-बैंगनी नियॉन, आगे सरकती रोशनी-ज़मीन (गेम-लॉबी जैसा)
  neon,

  /// "तारामंडल" — गहरा अंतरिक्ष, टिमटिमाते तारे, साथियों को जोड़ती रेखाएँ (हम सब जुड़े हैं)
  tara,
}

/// अभी चुना रूप। (टेस्ट/नमूना इसे बदलते हैं; निदेशक का फ़ैसला आने पर एक ही रहेगा।)
CommLook commLook = CommLook.utsav;

class CommPalette {
  const CommPalette({
    required this.top,
    required this.bottom,
    required this.glows,
    required this.accent,
    required this.accent2,
    required this.titleGrad,
    required this.strips,
    required this.cardEdge,
  });
  final Color top, bottom, accent, accent2, cardEdge;
  final List<Color> glows, titleGrad;

  /// कम्युनिटी की 5 पट्टियों के रंग (दोस्त, खेल, ग्रुप, सिक्का लूट, सवाल-जवाब) — रंग = काम
  final List<Color> strips;

  static CommPalette of([CommLook? l]) => switch (l ?? commLook) {
        CommLook.utsav => const CommPalette(
            top: Color(0xFF1E0F26),
            bottom: Color(0xFF0B0710),
            glows: [Color(0xFFFFB300), Color(0xFFFF3DAE), Color(0xFFFF6A1A)],
            accent: Color(0xFFFFB300),
            accent2: Color(0xFFFF4FA3),
            titleGrad: [Color(0xFFFFF3C4), Color(0xFFFFC23D), Color(0xFFFF8A3D)],
            strips: [Color(0xFF3DB8FF), Color(0xFFFF4F7B), Color(0xFF2FD08A), Color(0xFFFFB300), Color(0xFFB86BFF)],
            cardEdge: Color(0xFFFFB300),
          ),
        CommLook.neon => const CommPalette(
            top: Color(0xFF060A1E),
            bottom: Color(0xFF0C0322),
            glows: [Color(0xFF22E1FF), Color(0xFFB04DFF), Color(0xFF3D6BFF)],
            accent: Color(0xFF22E1FF),
            accent2: Color(0xFFD14DFF),
            titleGrad: [Color(0xFFE6FDFF), Color(0xFF5CF0FF), Color(0xFFC77DFF)],
            strips: [Color(0xFF22E1FF), Color(0xFFFF3D8B), Color(0xFF3DFFB0), Color(0xFFFFC933), Color(0xFFB86BFF)],
            cardEdge: Color(0xFF22E1FF),
          ),
        CommLook.tara => const CommPalette(
            top: Color(0xFF070A24),
            bottom: Color(0xFF0D0626),
            glows: [Color(0xFF8C5CFF), Color(0xFFFF5CC8), Color(0xFF3D8BFF)],
            accent: Color(0xFFB79CFF),
            accent2: Color(0xFFFF7AD9),
            titleGrad: [Color(0xFFFFFFFF), Color(0xFFD9C9FF), Color(0xFFFF9BE3)],
            strips: [Color(0xFF6FA8FF), Color(0xFFFF6FA8), Color(0xFF4FE0C0), Color(0xFFFFC94D), Color(0xFFC08CFF)],
            cardEdge: Color(0xFFB79CFF),
          ),
      };
}

// ------------------------------------------------------------------ पीछे का जीवंत दृश्य (एक ही लूप)

/// पूरे पन्ने के पीछे का धीमा, जीवंत दृश्य। ~15 fps केवल repaint, RepaintBoundary में; छिपे पन्ने (TickerMode) में रुका;
/// lite/कम-एनिमेशन में स्थिर। [phase] दें तो स्थिर फ़्रेम (screenshot)।
class CommBackdrop extends StatefulWidget {
  const CommBackdrop({super.key, required this.child, this.phase, this.look});
  final Widget child;
  final double? phase;
  final CommLook? look;
  @override
  State<CommBackdrop> createState() => _CommBackdropState();
}

class _CommBackdropState extends State<CommBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  final _tick = ValueNotifier<double>(.35);
  int _last = 0;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      final ms = DateTime.now().millisecondsSinceEpoch;
      if (ms - _last < 66) return; // ~15 fps
      _last = ms;
      _tick.value = _c.value;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = widget.phase != null || GfxScope.still(context);
    if (still) {
      _c.stop();
      _tick.value = widget.phase ?? .35;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look ?? commLook;
    final lite = GfxScope.lite(context);
    return Stack(children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: CustomPaint(painter: _BackPainter(look: look, t: _tick, lite: lite)),
        ),
      ),
      widget.child,
    ]);
  }
}

class _BackPainter extends CustomPainter {
  _BackPainter({required this.look, required this.t, required this.lite}) : super(repaint: t);
  final CommLook look;
  final ValueNotifier<double> t;
  final bool lite;

  // एक बार बने कण (हर फ़्रेम नए नहीं)
  static final List<List<double>> _p = () {
    final r = math.Random(7);
    return [for (var i = 0; i < 90; i++) [r.nextDouble(), r.nextDouble(), r.nextDouble(), r.nextDouble(), r.nextDouble()]];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final pal = CommPalette.of(look);
    final w = size.width, h = size.height;
    final v = t.value;
    final tau = math.pi * 2;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [pal.top, pal.bottom]).createShader(Offset.zero & size),
    );
    // तीन रंगीन रोशनी-बादल (धीरे खिसकते)
    void glow(Offset c, double r, Color col, double a) {
      canvas.drawCircle(
        c,
        r,
        Paint()..shader = RadialGradient(colors: [col.withValues(alpha: a), col.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    final s1 = math.sin(v * tau), c1 = math.cos(v * tau);
    switch (look) {
      case CommLook.utsav:
        glow(Offset(w * (.12 + .05 * s1), h * (.10 + .03 * c1)), w * .75, pal.glows[0], .26);
        glow(Offset(w * (.95 - .05 * c1), h * (.38 + .04 * s1)), w * .65, pal.glows[1], .20);
        glow(Offset(w * (.30 + .06 * c1), h * (.88 - .03 * s1)), w * .70, pal.glows[2], .17);
        if (lite) break;
        // ऊपर उठती रोशनी की बूँदें (दीये की लौ/मेले की रोशनी)
        for (final q in _p.take(26)) {
          final speed = .4 + q[2] * .8;
          final y = (q[1] - v * speed * 2) % 1.0;
          final x = q[0] + .015 * math.sin((v * 3 + q[3]) * tau);
          final r = 1.8 + q[4] * 6.5;
          final col = pal.glows[(q[3] * 3).floor() % 3];
          final a = (.10 + q[4] * .22) * (y < .12 ? y / .12 : 1);
          canvas.drawCircle(Offset(x * w, y * h), r * 2.4, Paint()..color = col.withValues(alpha: a * .25));
          canvas.drawCircle(Offset(x * w, y * h), r, Paint()..color = col.withValues(alpha: a));
        }
        // छोटे चमकते तारे
        for (final q in _p.skip(30).take(30)) {
          final a = .15 + .35 * (.5 + .5 * math.sin((v * 4 + q[2]) * tau));
          canvas.drawCircle(Offset(q[0] * w, q[1] * h), .9 + q[3], Paint()..color = const Color(0xFFFFF1C4).withValues(alpha: a));
        }
      case CommLook.neon:
        glow(Offset(w * .5, h * .60), w * .95, pal.glows[1], .22);
        glow(Offset(w * (.10 + .05 * s1), h * .12), w * .6, pal.glows[0], .16);
        glow(Offset(w * (.92 - .04 * c1), h * .30), w * .5, pal.glows[2], .14);
        // आगे सरकती रोशनी-ज़मीन (perspective जाली)
        final hz = h * .62;
        final line = Paint()
          ..color = pal.glows[0].withValues(alpha: .22)
          ..strokeWidth = 1;
        final vp = Offset(w * .5, hz);
        for (var i = -8; i <= 8; i++) {
          canvas.drawLine(vp, Offset(w * .5 + i * w * .22, h * 1.05), line);
        }
        for (var i = 0; i < 12; i++) {
          final k = ((i + (lite ? 0 : v * 6) % 1) / 12);
          final y = hz + (h - hz) * k * k;
          canvas.drawLine(Offset(0, y), Offset(w, y), line..color = pal.glows[0].withValues(alpha: .08 + .22 * k));
        }
        // क्षितिज की चमकती रेखा
        canvas.drawRect(Rect.fromLTWH(0, hz - 1, w, 2), Paint()..color = pal.glows[1].withValues(alpha: .55));
        if (lite) break;
        // तैरते षट्कोण-रूपरेखा
        final hp = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
        for (final q in _p.take(7)) {
          final y = (q[1] * .55 - v * (.3 + q[2] * .3)) % .58;
          final sz = 14 + q[4] * 22;
          final path = hexPath(Size(sz, sz * 1.1)).shift(Offset(q[0] * w, y * h));
          canvas.drawPath(path, hp..color = pal.glows[(q[3] * 2).floor()].withValues(alpha: .16 + q[4] * .14));
        }
      case CommLook.tara:
        glow(Offset(w * (.85 + .04 * s1), h * .16), w * .7, pal.glows[0], .24);
        glow(Offset(w * (.08 - .04 * c1), h * .58), w * .65, pal.glows[1], .15);
        glow(Offset(w * .6, h * (.95 + .02 * s1)), w * .7, pal.glows[2], .18);
        // टिमटिमाते तारे
        for (final q in _p) {
          final a = lite ? .5 : .18 + .6 * (.5 + .5 * math.sin((v * (3 + q[4] * 4) + q[2]) * tau));
          final r = .6 + q[3] * 1.4;
          canvas.drawCircle(Offset(q[0] * w, q[1] * h), r, Paint()..color = Colors.white.withValues(alpha: a));
        }
        // तारामंडल: कुछ तारों को जोड़ती रेखाएँ + उन पर चलती रोशनी
        final pts = [for (final q in _p.take(8)) Offset((.08 + q[0] * .84) * w, (.05 + q[1] * .9) * h)];
        final lp = Paint()
          ..color = pal.accent.withValues(alpha: .16)
          ..strokeWidth = 1;
        for (var i = 0; i < pts.length - 1; i++) {
          canvas.drawLine(pts[i], pts[i + 1], lp);
          if (!lite) {
            final f = (v * 4 + i * .17) % 1.0;
            canvas.drawCircle(Offset.lerp(pts[i], pts[i + 1], f)!, 2.2, Paint()..color = pal.accent2.withValues(alpha: .55));
          }
        }
        for (final p in pts) {
          canvas.drawCircle(p, 2.6, Paint()..color = Colors.white.withValues(alpha: .85));
          canvas.drawCircle(p, 7, Paint()..color = pal.accent.withValues(alpha: .18));
        }
    }
  }

  @override
  bool shouldRepaint(_BackPainter o) => o.look != look || o.lite != lite;
}

// ------------------------------------------------------------------ षट्कोण अवतार

/// षट्कोण-फ़्रेम में फ़ोटो/अवतार/अक्षर (प्लेयर-बैज जैसा), नीचे वैकल्पिक "LV n", कोने में ऑनलाइन-बिंदु।
class HexAvatar extends StatelessWidget {
  const HexAvatar({super.key, required this.child, this.size = 44, this.ring, this.level, this.online, this.glow = true});
  final Widget child;
  final double size;

  /// फ़्रेम का रंग (null = सुनहरा)
  final Color? ring;
  final int? level;

  /// null = बिंदु नहीं; true = हरा धड़कता; false = धूसर
  final bool? online;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final lite = GfxScope.lite(context);
    final h = size * 1.08;
    final grad = ring == null ? G.goldGrad : [Color.lerp(ring, Colors.white, .45)!, ring!, Color.lerp(ring, Colors.black, .35)!];
    return SizedBox(
      width: size + 2,
      height: h + (level != null ? 6 : 0),
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        Container(
          width: size,
          height: h,
          decoration: ShapeDecoration(
            shape: const _Hex(),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: grad),
            shadows: lite || !glow ? null : [BoxShadow(color: grad[1].withValues(alpha: .55), blurRadius: size * .28)],
          ),
          padding: EdgeInsets.all(size * .06),
          child: ClipPath(clipper: const _HexClip(), child: ColoredBox(color: G.s1, child: FittedBox(fit: BoxFit.cover, child: child))),
        ),
        if (level != null)
          Positioned(bottom: 0, child: GoldTag('LV $level', size: size < 40 ? 8.5 : 9.5)),
        if (online != null)
          Positioned(
            right: size * .02,
            top: size * .06,
            child: online!
                ? Container(
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: G.bg, width: 2)),
                    child: const PulseDot(color: G.green, size: 9),
                  )
                : Container(width: 11, height: 11, decoration: BoxDecoration(color: G.faint, shape: BoxShape.circle, border: Border.all(color: G.bg, width: 2))),
          ),
      ]),
    );
  }
}

class _Hex extends ShapeBorder {
  const _Hex();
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

class _HexClip extends CustomClipper<Path> {
  const _HexClip();
  @override
  Path getClip(Size size) => hexPath(size);
  @override
  bool shouldReclip(_HexClip o) => false;
}

/// नाम का पहला अक्षर (फ़ोटो/अवतार न हो तब) — रंगीन ढाल पर
class LetterFace extends StatelessWidget {
  const LetterFace(this.name, {super.key, this.color = G.blue});
  final String name;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        width: 60,
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(color, Colors.white, .15)!, G.deep(color, .6)])),
        child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
            style: const TextStyle(fontFamily: 'SpaceGrotesk', fontFamilyFallback: ['Mukta'], fontSize: 30, fontWeight: FontWeight.w800, color: Colors.white, height: 1)),
      );
}

/// नाम से स्थिर रंग (हर साथी का अपना)
Color commColorFor(String name) {
  const c = [Color(0xFF3DB8FF), Color(0xFFFF4F7B), Color(0xFF2FD08A), Color(0xFFFFB300), Color(0xFFB86BFF), Color(0xFFFF7A1A), Color(0xFF22E1FF)];
  var h = 0;
  for (final u in name.codeUnits) {
    h = (h * 31 + u) & 0x7fffffff;
  }
  return c[h % c.length];
}

// ------------------------------------------------------------------ ऊपर का हिस्सा

/// (अस्थायी) गेमिंग-थ्रेड के साझा PlayerBar की जगह: षट्कोण-अवतार + LV · नाम · ID · लेवल-धातु · सिक्के — एक कॉम्पैक्ट
/// क्षैतिज पट्टी (52dp)। छूने पर प्रोफ़ाइल। [lead] = ☰ मेनू (टैब) या ← वापस (अंदर के पन्ने)।
class CommPlayerBar extends StatelessWidget {
  const CommPlayerBar({super.key, this.lead, this.onTap});
  final Widget? lead;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final pal = CommPalette.of();
    final name = st.profile.name.isEmpty ? 'OPrep' : st.profile.name;
    final id = st.cloud.signedIn && st.cloud.username != null ? '@${st.cloud.username}' : null;
    const shape = SlantBorder(slant: 12, both: false);
    final bar = Container(
      key: const ValueKey('comm_player_bar'),
      height: 54,
      decoration: ShapeDecoration(
        shape: shape,
        gradient: LinearGradient(colors: [G.deep(pal.accent, .42), const Color(0xF0101428), G.deep(pal.accent2, .30)], stops: const [0, .6, 1]),
        shadows: [BoxShadow(color: pal.accent.withValues(alpha: .25), blurRadius: 14)],
      ),
      child: Stack(children: [
        // ऊपर-नीचे पतली चमकती रेखा
        Positioned(left: 0, right: 12, top: 0, child: Container(height: 1.4, color: pal.accent.withValues(alpha: .8))),
        Positioned(left: 12, right: 0, bottom: 0, child: Container(height: 1.4, color: pal.accent2.withValues(alpha: .6))),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 3, 14, 3),
          child: Row(children: [
            HexAvatar(
              size: 38,
              level: st.coins.levelIndex + 1,
              child: MyPhotoOr(size: 64, fallback: Integrations.avatar(level: st.coins.levelIndex, size: 64, equipped: st.coins.equippedSet, animate: false)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Sensitive(
                  child: ShaderMask(
                    shaderCallback: (r) => LinearGradient(colors: pal.titleGrad).createShader(r),
                    child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: Colors.white, height: 1.1)),
                  ),
                ),
                const SizedBox(height: 2),
                Row(children: [
                  if (id != null) Flexible(child: Sensitive(child: GoldTag(id, size: 9.5))),
                  if (id != null) const SizedBox(width: 5),
                  Flexible(child: MetalBadge(st.coins.levelNameIn(st.lang), metal: Metal.gold, small: true)),
                ]),
              ]),
            ),
            const SizedBox(width: 6),
            CoinShine(text: compactCoins(st.coins.balance, st.lang)),
          ]),
        ),
      ]),
    );
    return Row(children: [
      ?lead,
      if (lead != null) const SizedBox(width: 6),
      Expanded(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: bar)),
    ]);
  }
}

/// (अस्थायी) गेमिंग-थ्रेड के साझा PageTitle की जगह: बड़े अक्षर, बीच में, पर पट्टी कम ऊँची (38dp);
/// दोनों ओर तिरछी चमकती रेखाएँ; अक्षरों पर धीमी चमक (गति-बजट का दूसरा लूप)।
class CommTitle extends StatelessWidget {
  const CommTitle(this.text, {super.key, this.icon});
  final String text;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final pal = CommPalette.of();
    const shape = SlantBorder(slant: 14);
    final label = Row(mainAxisSize: MainAxisSize.min, children: [
      if (icon != null) ...[Icon(icon, size: 22, color: pal.titleGrad[1]), const SizedBox(width: 7)],
      Flexible(
        child: ShaderMask(
          shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: pal.titleGrad).createShader(r),
          child: Text(text,
              key: const ValueKey('comm_title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 24, color: Colors.white, height: 1.05, letterSpacing: .6, shadows: [
                Shadow(color: pal.accent.withValues(alpha: .7), blurRadius: 14),
              ])),
        ),
      ),
    ]);
    Widget strip = Container(
      height: 40,
      decoration: ShapeDecoration(
        shape: shape,
        gradient: LinearGradient(colors: [pal.accent.withValues(alpha: 0), G.deep(pal.accent, .45).withValues(alpha: .85), G.deep(pal.accent2, .40).withValues(alpha: .85), pal.accent2.withValues(alpha: 0)], stops: const [0, .28, .72, 1]),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: label,
    );
    strip = ShimmerSweep(period: const Duration(milliseconds: 4200), strength: .35, shape: shape, child: strip);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Stack(alignment: Alignment.center, children: [
        Positioned(left: 0, right: 0, top: 2, child: _GlowLine(color: pal.accent)),
        Positioned(left: 0, right: 0, bottom: 2, child: _GlowLine(color: pal.accent2)),
        strip,
      ]),
    );
  }
}

class _GlowLine extends StatelessWidget {
  const _GlowLine({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        height: 1.2,
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [color.withValues(alpha: 0), color, color.withValues(alpha: 0)]),
          boxShadow: [BoxShadow(color: color.withValues(alpha: .6), blurRadius: 5)],
        ),
      );
}

/// शीर्षक के नीचे की पंक्ति: बाएँ [left] (जैसे "अभी 17 पढ़ रहे"), दाएँ 🔊 · 🔔 · भाषा — हर पन्ने पर एक जैसी।
class CommToolsRow extends StatelessWidget {
  const CommToolsRow({super.key, this.left, this.voiceId});
  final Widget? left;
  final String? voiceId;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 40,
        child: Row(children: [
          Expanded(child: Align(alignment: Alignment.centerLeft, child: left ?? const SizedBox.shrink())),
          if (voiceId != null) VoiceReplayButton(voiceId!, size: 30, minWidth: 34),
          const NotifyBell(size: 32),
          const SizedBox(width: 2),
          const LangDropChip(compact: true),
        ]),
      );
}

/// ← वापस: तिरछा, छोटा, रंगीन (Material का सादा तीर नहीं)
class CommBack extends StatelessWidget {
  const CommBack({super.key});
  @override
  Widget build(BuildContext context) {
    final pal = CommPalette.of();
    return Semantics(
      button: true,
      label: AppScope.of(context).s.t('back'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.maybePop(context),
        child: SizedBox(
          width: 40,
          height: 48,
          child: Center(
            child: Container(
              width: 36,
              height: 32,
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 6, side: BorderSide(color: pal.accent, width: 1.3)),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(pal.accent, .45), const Color(0xFF0E1226)]),
              ),
              child: Icon(Icons.arrow_back_rounded, size: 19, color: pal.titleGrad[1]),
            ),
          ),
        ),
      ),
    );
  }
}

/// कम्युनिटी का अंदर वाला पन्ना: पीछे जीवंत दृश्य · [← | PlayerBar] · शीर्षक · औज़ार-पंक्ति · सामग्री (सूची)।
/// [bottom] = नीचे टिका पतला मुख्य बटन (जैसे "दोस्त जोड़ें")।
class CommPage extends StatelessWidget {
  const CommPage({super.key, required this.title, required this.children, this.icon, this.voiceId, this.toolsLeft, this.bottom, this.phase, this.padding});
  final String title;
  final IconData? icon;
  final List<Widget> children;
  final String? voiceId;
  final Widget? toolsLeft, bottom;
  final double? phase;
  final EdgeInsets? padding;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: G.bg,
      body: CommBackdrop(
        phase: phase,
        child: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(padding: padding ?? const EdgeInsets.fromLTRB(10, 4, 12, 20), children: [
                const CommPlayerBar(lead: CommBack()),
                CommTitle(title, icon: icon),
                CommToolsRow(left: toolsLeft, voiceId: voiceId),
                ...children,
              ]),
            ),
            if (bottom != null) Padding(padding: const EdgeInsets.fromLTRB(14, 4, 14, 10), child: bottom),
          ]),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ पाठ और खंड

/// निर्देश की छोटी पट्टी: बाएँ रंगीन आइकन, 1–2 पंक्ति। लंबा निर्देश = कई [CommHint] (हर एक में एक बात)।
class CommHint extends StatelessWidget {
  const CommHint(this.text, {super.key, this.icon = Icons.lightbulb_rounded, this.color, this.step});
  final String text;
  final IconData icon;
  final Color? color;

  /// "1", "2"… क्रम (हो तो आइकन की जगह)
  final String? step;
  @override
  Widget build(BuildContext context) {
    final k = color ?? CommPalette.of().accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.fromLTRB(4, 5, 10, 5),
        decoration: ShapeDecoration(
          shape: const SlantBorder(slant: 8, both: false),
          gradient: LinearGradient(colors: [G.deep(k, .32), const Color(0xCC0E1226)], stops: const [0, .5]),
        ),
        child: Row(children: [
          Container(
            width: 24,
            height: 24,
            margin: const EdgeInsets.only(left: 4, right: 8),
            alignment: Alignment.center,
            decoration: ShapeDecoration(shape: const ChamferShape(cut: 5), color: k.withValues(alpha: .22)),
            child: step != null
                ? Text(step!, style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 13, color: Color.lerp(k, Colors.white, .3), height: 1))
                : Icon(icon, size: 15, color: Color.lerp(k, Colors.white, .3)),
          ),
          Expanded(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFFE6EAFF), height: 1.25))),
        ]),
      ),
    );
  }
}

/// खंड का शीर्षक: छोटा तिरछा रंगीन टैग + दाएँ गिनती/कार्य
class CommSection extends StatelessWidget {
  const CommSection(this.title, {super.key, this.color, this.trailing, this.count});
  final String title;
  final Color? color;
  final Widget? trailing;
  final int? count;
  @override
  Widget build(BuildContext context) {
    final k = color ?? CommPalette.of().accent;
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Row(children: [
        Container(width: 4, height: 18, color: k),
        const SizedBox(width: 7),
        Flexible(
          child: Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: Color.lerp(k, Colors.white, .35), height: 1.1, shadows: [Shadow(color: k.withValues(alpha: .5), blurRadius: 8)])),
        ),
        if (count != null) ...[
          const SizedBox(width: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: ShapeDecoration(shape: const SlantBorder(slant: 4), color: k.withValues(alpha: .25)),
            child: Text('$count', style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 12, color: Color.lerp(k, Colors.white, .4))),
          ),
        ],
        const SizedBox(width: 8),
        Expanded(child: Container(height: 1, decoration: BoxDecoration(gradient: LinearGradient(colors: [k.withValues(alpha: .5), k.withValues(alpha: 0)])))),
        if (trailing != null) ...[const SizedBox(width: 6), trailing!],
      ]),
    );
  }
}

/// पतला तिरछा कार्य-बटन (पट्टी के अंदर: "साथ पढ़ें", "चैलेंज", "स्वीकारें") — 30dp दिखता, 44 छूने की जगह
class CommChipBtn extends StatelessWidget {
  const CommChipBtn({super.key, required this.label, required this.color, this.icon, this.onTap, this.filled = true});
  final String label;
  final Color color;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool filled;
  @override
  Widget build(BuildContext context) {
    final fg = filled ? const Color(0xFF06101F) : Color.lerp(color, Colors.white, .3)!;
    final chip = Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: ShapeDecoration(
        shape: SlantBorder(slant: 6, side: filled ? BorderSide.none : BorderSide(color: color, width: 1.3)),
        gradient: filled ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(color, Colors.white, .25)!, color]) : null,
        color: filled ? null : color.withValues(alpha: .14),
        shadows: filled ? [BoxShadow(color: Color.lerp(color, Colors.black, .5)!, offset: const Offset(0, 2))] : null,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 15, color: fg), const SizedBox(width: 4)],
        Text(label, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12.5, color: fg, height: 1.1)),
      ]),
    );
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 44, minWidth: 44), child: Center(widthFactor: 1, child: chip)),
      ),
    );
  }
}

/// दाएँ का "▶" बटन (रंग = पट्टी का काम) — बिल्ला हो तो लाल गिनती
Widget commGo(Color k, {int badge = 0}) => badge > 0
    ? Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: ShapeDecoration(shape: const SlantBorder(slant: 5), color: G.red, shadows: [BoxShadow(color: G.red.withValues(alpha: .6), blurRadius: 8)]),
        child: Text('$badge', style: numStyle(12.5, color: Colors.white)),
      )
    : StripGo(color: k);

/// कम्युनिटी की मुख्य पट्टी का बायाँ आइकन: षट्कोण में रंगीन, 3D (ऊपर चमक, नीचे छाया)
class CommHexIcon extends StatelessWidget {
  const CommHexIcon(this.icon, {super.key, required this.color, this.size = 34});
  final IconData icon;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size * 1.08,
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          shape: const _Hex(),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(color, Colors.white, .35)!, color, G.deep(color, .55)]),
          shadows: [BoxShadow(color: color.withValues(alpha: .5), blurRadius: 10)],
        ),
        child: Icon(icon, size: size * .52, color: Colors.white, shadows: const [Shadow(color: Color(0x88000000), offset: Offset(0, 1), blurRadius: 2)]),
      );
}

// ------------------------------------------------------------------ रूप-वार पट्टी

/// कम्युनिटी की पट्टी = साझा [GameStrip] (वही आकार/झुकाव/रंगीन किनार) + चुने रूप की "आभा":
/// उत्सव = गर्म बाहरी चमक + ऊपर सुनहरी धार · नियॉन = चमकती नियॉन रूपरेखा · तारामंडल = काँच-चमक + छोटे तारे।
class CommStrip extends StatelessWidget {
  const CommStrip({super.key, required this.color, required this.title, this.sub, this.lead, this.trailing, this.onTap, this.height = 46, this.hot = false});
  final Color color;
  final String title;
  final String? sub;
  final Widget? lead, trailing;
  final VoidCallback? onTap;
  final double height;

  /// ज़्यादा उभरी (जैसे ऑनलाइन दोस्त, नया न्योता)
  final bool hot;
  @override
  Widget build(BuildContext context) {
    final strip = GameStrip(color: color, title: title, sub: sub, lead: lead, trailing: trailing, height: height, tilt: false);
    return commAura(context, strip, color, height: height, hot: hot, onTap: onTap, label: sub == null ? title : '$title, $sub');
  }
}

/// किसी भी तिरछी पट्टी (SlantBorder slant 10, केवल दायाँ) पर रूप की आभा + हल्का 3D झुकाव।
Widget commAura(BuildContext context, Widget strip, Color k, {required double height, bool hot = false, VoidCallback? onTap, String? label}) {
  final lite = GfxScope.lite(context);
  const shape = SlantBorder(slant: 10, both: false);
  final look = commLook;
  final layers = <Widget>[];
  switch (look) {
    case CommLook.utsav:
      if (!lite) layers.add(Positioned.fill(child: DecoratedBox(decoration: ShapeDecoration(shape: shape, shadows: [BoxShadow(color: k.withValues(alpha: hot ? .45 : .28), blurRadius: hot ? 16 : 11, offset: const Offset(0, 2))]))));
      layers.add(strip);
      // ऊपर सुनहरी-गर्म धार
      layers.add(Positioned(left: 5, right: 12, top: 0, child: IgnorePointer(child: Container(height: 1.3, decoration: BoxDecoration(gradient: LinearGradient(colors: [const Color(0xFFFFE7A0), k.withValues(alpha: .2)]))))));
    case CommLook.neon:
      if (!lite) layers.add(Positioned.fill(child: DecoratedBox(decoration: ShapeDecoration(shape: shape, shadows: [BoxShadow(color: k.withValues(alpha: hot ? .75 : .5), blurRadius: hot ? 14 : 9)]))));
      layers.add(strip);
      layers.add(Positioned.fill(child: IgnorePointer(child: DecoratedBox(decoration: ShapeDecoration(shape: SlantBorder(slant: 10, both: false, side: BorderSide(color: k.withValues(alpha: .95), width: 1.2)))))));
    case CommLook.tara:
      layers.add(strip);
      layers.add(Positioned.fill(
          child: IgnorePointer(
              child: DecoratedBox(
                  decoration: ShapeDecoration(
                      shape: SlantBorder(slant: 10, both: false, side: BorderSide(color: Colors.white.withValues(alpha: .16), width: 1)),
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: .12), Colors.white.withValues(alpha: 0)], stops: const [0, .5]))))));
      if (!lite) {
        layers.add(Positioned(left: 4, top: 2, child: IgnorePointer(child: _Star(size: 4, color: k))));
        layers.add(Positioned(right: 16, bottom: 1, child: IgnorePointer(child: _Star(size: 3, color: Colors.white.withValues(alpha: .8)))));
      }
  }
  Widget w = Stack(children: layers);
  w = Transform(alignment: Alignment.centerLeft, transform: Matrix4.identity()..setEntry(3, 2, .0012)..rotateY(-.10), child: w);
  if (onTap == null) return w;
  return Semantics(button: true, label: label, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: w));
}

class _Star extends StatelessWidget {
  const _Star({required this.size, required this.color});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size * 2,
        height: size * 2,
        child: CustomPaint(painter: _StarPainter(color)),
      );
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero), r = s.width / 2;
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r);
    canvas.drawCircle(c, r * 1.2, Paint()..color = color.withValues(alpha: .25));
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_StarPainter o) => o.color != color;
}

/// उत्सव-रूप की झालर (रंगीन बल्बों की लटकती लड़ी) — "साथी" कार्ड के ऊपर; स्थिर (गति-बजट में नहीं)
class CommGarland extends StatelessWidget {
  const CommGarland({super.key, this.height = 14});
  final double height;
  @override
  Widget build(BuildContext context) => SizedBox(height: height, child: CustomPaint(painter: _GarlandPainter(lite: GfxScope.lite(context)), size: Size.infinite));
}

class _GarlandPainter extends CustomPainter {
  _GarlandPainter({required this.lite});
  final bool lite;
  static const _c = [Color(0xFFFFD54A), Color(0xFFFF4F7B), Color(0xFF3DB8FF), Color(0xFF2FD08A), Color(0xFFFF8A3D), Color(0xFFB86BFF)];
  @override
  void paint(Canvas canvas, Size s) {
    final n = (s.width / 26).floor();
    final seg = s.width / n;
    final wire = Paint()
      ..color = const Color(0x99FFE7A0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < n; i++) {
      final a = Offset(i * seg, 1), b = Offset((i + 1) * seg, 1);
      final m = Offset((a.dx + b.dx) / 2, s.height * .55);
      canvas.drawPath(Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(m.dx, m.dy * 1.3, b.dx, b.dy), wire);
      final col = _c[i % _c.length];
      final p = Offset(m.dx, m.dy * .98 + 2);
      if (!lite) canvas.drawCircle(p, 6, Paint()..color = col.withValues(alpha: .30));
      canvas.drawCircle(p, 2.8, Paint()..color = col);
      canvas.drawCircle(p.translate(-.8, -.8), 1, Paint()..color = Colors.white.withValues(alpha: .8));
    }
  }

  @override
  bool shouldRepaint(_GarlandPainter o) => o.lite != lite;
}
