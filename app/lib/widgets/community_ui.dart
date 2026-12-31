// कम्युनिटी (साथी) के सभी पन्नों का साझा रूप — निदेशक, 20 दिसं 2026:
// "कम्युनिटी में आते ही ख़ुशी आनी चाहिए — हाँ, मैं अपनी कम्युनिटी में आ गया।"
//
// ढाँचा (हर पन्ना): [PlayerBar] → [बड़ा, बीच का, कम ऊँचा पन्ना-शीर्षक] → [🔊 🔔 भाषा की पंक्ति] → सामग्री।
// नियम (/channel_private/oprep-global-ui-rules.md): क्षैतिज तिरछी पट्टियाँ (ओवल/पिल नहीं), बटन 40–44dp,
// पट्टी पर केवल शीर्षक, निर्देश 1–2 पंक्ति (ज़्यादा हो तो अलग छोटी पट्टियाँ), रंग = अर्थ, 2D सपाट बैज नहीं।
// गति-बजट: पीछे का एक धीमा लूप (CommBackdrop) + सबसे ज़रूरी बटन की चमक; बाकी स्थिर। lite/कम-एनिमेशन में सब स्थिर।
//
// PlayerBar और PageTitle गेमिंग-थ्रेड के साझा विजेट हैं (widgets/player/): मुख्य टैब पर HomeShell लगाता है, अंदर के
// पन्नों पर [CommPage] ([CommTopBar] = ← + PlayerBar, फिर PageTitle)।
import 'package:oprep_style/plain.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'ai_teacher_button.dart' show AiTeacherButton;
import 'player/player.dart' show PlayerBar, PageTitle;
import '../screens/inbox.dart' show NotifyBell;
import '../screens/home.dart' show LangDropChip;
import 'common.dart';
import 'gfx/game.dart';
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
CommLook commLook = CommLook.neon;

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

  /// कम्युनिटी की 5 पट्टियों के रंग (दोस्त, खेल, ग्रुप, Coin Loot, सवाल-जवाब) — रंग = काम
  final List<Color> strips;

  static CommPalette of([CommLook? l]) => switch (l ?? commLook) {
        CommLook.utsav => const CommPalette(
            top: Duo(0xFF1E0F26, 0xFFF0E5F5, 0xFFE6EEFA),
            bottom: Duo(0xFF0B0710, 0xFFECE6F4, 0xFFE6EEFA),
            glows: [Duo(0xFFFFB300, 0xFF7C5803, 0xFF1457B8), Duo(0xFFFF3DAE, 0xFFFF3DAE, 0xFF1457B8), Duo(0xFFFF6A1A, 0xFFA43C04, 0xFF1457B8)],
            accent: Duo(0xFFFFB300, 0xFF7C5803, 0xFF1457B8),
            accent2: Duo(0xFFFF4FA3, 0xFFFF4FA3, 0xFF1457B8),
            titleGrad: [Duo(0xFFFFF3C4, 0xFF725C03, 0xFF1457B8), Duo(0xFFFFC23D, 0xFF7C5603, 0xFF1457B8), Duo(0xFFFF8A3D, 0xFF9F4204, 0xFF1457B8)],
            strips: [Duo(0xFF3DB8FF, 0xFF04639A, 0xFF1457B8), Duo(0xFFFF4F7B, 0xFFFF4F7B, 0xFF1457B8), Duo(0xFF2FD08A, 0xFF186C48, 0xFF1457B8), Duo(0xFFFFB300, 0xFF7C5803, 0xFF1457B8), Duo(0xFFB86BFF, 0xFFB86BFF, 0xFF1457B8)],
            cardEdge: Duo(0xFFFFB300, 0xFF7C5803, 0xFF1457B8),
          ),
        CommLook.neon => const CommPalette(
            top: Duo(0xFF060A1E, 0xFFFFFDF6, 0xFFFFFFFF),
            bottom: Duo(0xFF0C0322, 0xFFFFFDF6, 0xFFFFFFFF),
            glows: [Duo(0xFF22E1FF, 0xFF036877, 0xFF1457B8), Duo(0xFFB04DFF, 0xFFB04DFF, 0xFF1457B8), Duo(0xFF3D6BFF, 0xFF3D6BFF, 0xFF1457B8)],
            accent: Duo(0xFF22E1FF, 0xFF036877, 0xFF1457B8),
            accent2: Duo(0xFFD14DFF, 0xFFD14DFF, 0xFF1457B8),
            titleGrad: [Duo(0xFFE6FDFF, 0xFF036972, 0xFF1457B8), Duo(0xFF5CF0FF, 0xFF036872, 0xFF1457B8), Duo(0xFFC77DFF, 0xFF8206E0, 0xFF1457B8)],
            strips: [Duo(0xFF22E1FF, 0xFF036877, 0xFF1457B8), Duo(0xFFFF3D8B, 0xFFFF3D8B, 0xFF1457B8), Duo(0xFF3DFFB0, 0xFF036D42, 0xFF1457B8), Duo(0xFFFFC933, 0xFF775903, 0xFF1457B8), Duo(0xFFB86BFF, 0xFFB86BFF, 0xFF1457B8)],
            cardEdge: Duo(0xFF22E1FF, 0xFF036877, 0xFF1457B8),
          ),
        CommLook.tara => const CommPalette(
            top: Duo(0xFF070A24, 0xFFFFFDF6, 0xFFFFFFFF),
            bottom: Duo(0xFF0D0626, 0xFFFFFDF6, 0xFFFFFFFF),
            glows: [Duo(0xFF8C5CFF, 0xFF8C5CFF, 0xFF1457B8), Duo(0xFFFF5CC8, 0xFFB30578, 0xFF1457B8), Duo(0xFF3D8BFF, 0xFF3D8BFF, 0xFF1457B8)],
            accent: Duo(0xFFB79CFF, 0xFF3A425E, 0xFF56657A),
            accent2: Duo(0xFFFF7AD9, 0xFFB30581, 0xFF1457B8),
            titleGrad: [Duo(0xFFFFFFFF, 0xFF14192E, 0xFF17212F), Duo(0xFFD9C9FF, 0xFF3A425E, 0xFF56657A), Duo(0xFFFF9BE3, 0xFFB30582, 0xFF1457B8)],
            strips: [Duo(0xFF6FA8FF, 0xFF0556D1, 0xFF1457B8), Duo(0xFFFF6FA8, 0xFFBD054E, 0xFF1457B8), Duo(0xFF4FE0C0, 0xFF126855, 0xFF1457B8), Duo(0xFFFFC94D, 0xFF7C5803, 0xFF1457B8), Duo(0xFFC08CFF, 0xFF6806E0, 0xFF1457B8)],
            cardEdge: Duo(0xFFB79CFF, 0xFF3A425E, 0xFF56657A),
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
      if (ScrollQuiet.on || ms - _last < 66) return; // ~15 fps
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
    if (Plain.on) return Material(color: Plain.white, child: widget.child);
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
      Paint()..shader = OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [pal.top.pg, pal.bottom.pg]).createShader(Offset.zero & size),
    );
    // तीन रंगीन रोशनी-बादल (धीरे खिसकते)
    void glow(Offset c, double r, Color col, double a) {
      canvas.drawCircle(
        c,
        r,
        Paint()..shader = OpRadial(colors: [col.withValues(alpha: a), col.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    final s1 = math.sin(v * tau), c1 = math.cos(v * tau);
    switch (look) {
      case CommLook.utsav:
        glow(Offset(w * (.12 + .05 * s1), h * (.10 + .03 * c1)), w * .75, pal.glows[0].pg, .26);
        glow(Offset(w * (.95 - .05 * c1), h * (.38 + .04 * s1)), w * .65, pal.glows[1].pg, .20);
        glow(Offset(w * (.30 + .06 * c1), h * (.88 - .03 * s1)), w * .70, pal.glows[2].pg, .17);
        if (lite) break;
        // ऊपर उठती रोशनी की बूँदें (दीये की लौ/मेले की रोशनी)
        for (final q in _p.take(26)) {
          final speed = .4 + q[2] * .8;
          final y = (q[1] - v * speed * 2) % 1.0;
          final x = q[0] + .015 * math.sin((v * 3 + q[3]) * tau);
          final r = 1.8 + q[4] * 6.5;
          final col = pal.glows[(q[3] * 3).floor() % 3].pg;
          final a = (.10 + q[4] * .22) * (y < .12 ? y / .12 : 1);
          canvas.drawCircle(Offset(x * w, y * h), r * 2.4, Paint()..color = col.withValues(alpha: a * .25));
          canvas.drawCircle(Offset(x * w, y * h), r, Paint()..color = col.withValues(alpha: a));
        }
        // छोटे चमकते तारे
        for (final q in _p.skip(30).take(30)) {
          final a = .15 + .35 * (.5 + .5 * math.sin((v * 4 + q[2]) * tau));
          canvas.drawCircle(Offset(q[0] * w, q[1] * h), .9 + q[3], Paint()..color = const Duo(0xFFFFF1C4, 0xFFFFF1C4, 0xFF1457B8).withValues(alpha: a));
        }
      case CommLook.neon:
        glow(Offset(w * .5, h * .60), w * .95, pal.glows[1].pg, .22);
        glow(Offset(w * (.10 + .05 * s1), h * .12), w * .6, pal.glows[0].pg, .16);
        glow(Offset(w * (.92 - .04 * c1), h * .30), w * .5, pal.glows[2].pg, .14);
        // आगे सरकती रोशनी-ज़मीन (perspective जाली)
        final hz = h * .62;
        final line = Paint()
          ..color = pal.glows[0].pg.withValues(alpha: .22)
          ..strokeWidth = 1;
        final vp = Offset(w * .5, hz);
        for (var i = -8; i <= 8; i++) {
          canvas.drawLine(vp, Offset(w * .5 + i * w * .22, h * 1.05), line);
        }
        for (var i = 0; i < 12; i++) {
          final k = ((i + (lite ? 0 : v * 6) % 1) / 12);
          final y = hz + (h - hz) * k * k;
          canvas.drawLine(Offset(0, y), Offset(w, y), line..color = pal.glows[0].pg.withValues(alpha: .08 + .22 * k));
        }
        // क्षितिज की चमकती रेखा
        canvas.drawRect(Rect.fromLTWH(0, hz - 1, w, 2), Paint()..color = pal.glows[1].pg.withValues(alpha: .55));
        if (lite) break;
        // तैरते षट्कोण-रूपरेखा
        final hp = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
        for (final q in _p.take(7)) {
          final y = (q[1] * .55 - v * (.3 + q[2] * .3)) % .58;
          final sz = 14 + q[4] * 22;
          final path = hexPath(Size(sz, sz * 1.1)).shift(Offset(q[0] * w, y * h));
          canvas.drawPath(path, hp..color = pal.glows[(q[3] * 2).floor()].pg.withValues(alpha: .16 + q[4] * .14));
        }
      case CommLook.tara:
        glow(Offset(w * (.85 + .04 * s1), h * .16), w * .7, pal.glows[0].pg, .24);
        glow(Offset(w * (.08 - .04 * c1), h * .58), w * .65, pal.glows[1].pg, .15);
        glow(Offset(w * .6, h * (.95 + .02 * s1)), w * .7, pal.glows[2].pg, .18);
        // टिमटिमाते तारे
        for (final q in _p) {
          final a = lite ? .5 : .18 + .6 * (.5 + .5 * math.sin((v * (3 + q[4] * 4) + q[2]) * tau));
          final r = .6 + q[3] * 1.4;
          canvas.drawCircle(Offset(q[0] * w, q[1] * h), r, Paint()..color = C.hi.pg.withValues(alpha: a));
        }
        // तारामंडल: कुछ तारों को जोड़ती रेखाएँ + उन पर चलती रोशनी
        final pts = [for (final q in _p.take(8)) Offset((.08 + q[0] * .84) * w, (.05 + q[1] * .9) * h)];
        final lp = Paint()
          ..color = pal.accent.pg.withValues(alpha: .16)
          ..strokeWidth = 1;
        for (var i = 0; i < pts.length - 1; i++) {
          canvas.drawLine(pts[i], pts[i + 1], lp);
          if (!lite) {
            final f = (v * 4 + i * .17) % 1.0;
            canvas.drawCircle(Offset.lerp(pts[i], pts[i + 1], f)!, 2.2, Paint()..color = pal.accent2.pg.withValues(alpha: .55));
          }
        }
        for (final p in pts) {
          canvas.drawCircle(p, 2.6, Paint()..color = C.hi.pg.withValues(alpha: .85));
          canvas.drawCircle(p, 7, Paint()..color = pal.accent.pg.withValues(alpha: .18));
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
    final grad = ring == null ? G.goldGrad : [opShade(ring!, Colors.white, .45), ring!, opShade(ring!, Colors.black, .35)];
    return SizedBox(
      width: size + 2,
      height: h + (level != null ? 6 : 0),
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        Container(
          width: size,
          height: h,
          decoration: ShapeDecoration(
            shape: const _Hex(),
            gradient: OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: grad),
            shadows: lite || !glow ? null : [OpGlow(color: grad[1].withValues(alpha: .55), blurRadius: size * .28)],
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
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: G.bg, width: 2)), // oval-ok: ऑनलाइन बिंदु (अवतार का हिस्सा), बटन नहीं
                    child: const PulseDot(color: G.green, size: 9),
                  )
                : Container(width: 11, height: 11, decoration: BoxDecoration(color: G.faint, shape: BoxShape.circle, border: Border.all(color: G.bg, width: 2))), // oval-ok: ऑफ़लाइन बिंदु (अवतार का हिस्सा)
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
        decoration: BoxDecoration(gradient: OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [opShade(color, Colors.white, .15), G.deep(color, .6)])),
        child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
            style: const TextStyle(fontFamily: 'SpaceGrotesk', fontFamilyFallback: ['Mukta', 'OPrepSymbols'], fontSize: 30, fontWeight: FontWeight.w800, color: C.hi, height: 1)),
      );
}

/// नाम से स्थिर रंग (हर साथी का अपना)
Color commColorFor(String name) {
  const c = [Duo(0xFF3DB8FF, 0xFF04639A, 0xFF1457B8), Duo(0xFFFF4F7B, 0xFFFF4F7B, 0xFF1457B8), Duo(0xFF2FD08A, 0xFF186C48, 0xFF1457B8), Duo(0xFFFFB300, 0xFF7C5803, 0xFF1457B8), Duo(0xFFB86BFF, 0xFFB86BFF, 0xFF1457B8), Duo(0xFFFF7A1A, 0xFF9A4304, 0xFF1457B8), Duo(0xFF22E1FF, 0xFF036877, 0xFF1457B8)];
  var h = 0;
  for (final u in name.codeUnits) {
    h = (h * 31 + u) & 0x7fffffff;
  }
  return c[h % c.length];
}

// ------------------------------------------------------------------ ऊपर का हिस्सा

/// शीर्षक के नीचे की पंक्ति: बाएँ [left] (जैसे "अभी 17 पढ़ रहे"), दाएँ 🔊 · 🔔 · भाषा — हर पन्ने पर एक जैसी।
class CommToolsRow extends StatelessWidget {
  const CommToolsRow({super.key, this.left, this.voiceId, this.voiceIntro = false, this.aiTeacher = false});
  final Widget? left;
  final String? voiceId;

  /// पहली बार पन्ना खुलते ही आवाज़ अपने-आप (VoiceReplayButton.intro)
  final bool voiceIntro;

  /// मुख्य टैब (निदेशक, 19 दिसं): AI टीचर का चेहरा-बटन भी इसी पंक्ति में
  final bool aiTeacher;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => SizedBox(
          height: aiTeacher ? 48 : 40,
          child: Row(children: [
            // बाएँ का चिप (जैसे "अभी 17 छात्र पढ़ रहे") तंग जगह/अंग्रेज़ी में थोड़ा छोटा हो, overflow नहीं
            Expanded(child: Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: left ?? const SizedBox.shrink()))),
            if (aiTeacher) AiTeacherButton(label: box.maxWidth >= 340, height: 32),
            if (voiceId != null) VoiceReplayButton(voiceId!, intro: voiceIntro, size: 30, minWidth: 34),
            const NotifyBell(size: 32),
            const SizedBox(width: 2),
            const LangDropChip(),
          ]),
        ),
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
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.maybePop(context),
        child: SizedBox(
          width: 40,
          height: Plain.h(48),
          child: Center(
            child: Container(
              width: 36,
              height: 32,
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 6, side: BorderSide(color: pal.accent, width: 1.3)),
                gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(pal.accent, .45), const Duo(0xFF0E1226, 0xFFFFFDF6, 0xFFFFFFFF)]),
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
/// अंदर के पन्नों का सबसे ऊपरी हिस्सा: ← वापस + साझा [PlayerBar] (गेमिंग-थ्रेड का; ☰ केवल मुख्य टैब पर)
class CommTopBar extends StatelessWidget {
  const CommTopBar({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(bottom: 4),
        child: Row(children: [CommBack(), Expanded(child: PlayerBar(coinTarget: false))]),
      );
}

class CommPage extends StatelessWidget {
  const CommPage({super.key, required this.title, required this.children, this.icon, this.voiceId, this.voiceIntro = false, this.toolsLeft, this.bottom, this.phase, this.padding});
  final String title;
  final IconData? icon;
  final List<Widget> children;
  final String? voiceId;
  final bool voiceIntro;
  final Widget? toolsLeft, bottom;
  final double? phase;
  final EdgeInsets? padding;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: G.page,
      body: CommBackdrop(
        phase: phase,
        child: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(padding: padding ?? const EdgeInsets.fromLTRB(10, 4, 12, 20), children: [
                const CommTopBar(),
                PageTitle(title),
                CommToolsRow(left: toolsLeft, voiceId: voiceId, voiceIntro: voiceIntro),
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
        constraints: BoxConstraints(minHeight: Plain.h(36)),
        padding: const EdgeInsets.fromLTRB(4, 5, 10, 5),
        decoration: ShapeDecoration(
          shape: const SlantBorder(slant: 8, both: false),
          gradient: OpLinear(colors: [G.deep(k, .32), const Duo(0xCC0E1226, 0xFFFFFDF6, 0xCCFFFFFF)], stops: const [0, .5]),
        ),
        child: Row(children: [
          Container(
            width: 24,
            height: 24,
            margin: const EdgeInsets.only(left: 4, right: 8),
            alignment: Alignment.center,
            decoration: ShapeDecoration(shape: const ChamferShape(cut: 5), color: k.withValues(alpha: .22)),
            child: step != null
                ? Text(step!, style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 13, color: G.readable(G.lift(k, .3)), height: 1))
                : Icon(icon, size: 15, color: G.readable(G.lift(k, .3))),
          ),
          Expanded(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w600, fontSize: 13, color: Duo(0xFFE6EAFF, 0xFF3A425E, 0xFF56657A), height: 1.25))),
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
    final sheet = Duo.light && !Plain.on && CommOnSheet.of(context);
    final on = sheet ? G.readable(k) : k.pg; // सीधे गहरे पन्ने पर चमकीला, हल्की शीट पर गहरा
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Row(children: [
        Container(width: 4, height: 18, color: Plain.title(on, bad: Plain.snap(k) == Plain.red)),
        const SizedBox(width: 7),
        // शीर्षक को पहली जगह (पहले Expanded रेखा आधी चौड़ाई ले लेती थी → "…"); बहुत लंबा हो तो थोड़ा छोटा, कटे नहीं
        Flexible(
          flex: 6,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(title,
                maxLines: 1,
                style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: Plain.on ? Plain.title(k, bad: Plain.snap(k) == Plain.red) : (sheet ? on : Color.lerp(on, Colors.white, .35)), height: 1.1, shadows: Duo.light ? null : [OpTextGlow(color: k.withValues(alpha: .5), blurRadius: 8)])),
          ),
        ),
        if (count != null) ...[
          const SizedBox(width: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: ShapeDecoration(shape: const SlantBorder(slant: 4), color: k.withValues(alpha: .25)),
            child: Text('$count', style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 12, color: sheet ? on : G.liftPg(k, .4))),
          ),
        ],
        const SizedBox(width: 8),
        Expanded(child: Container(height: 1, decoration: BoxDecoration(gradient: OpLinear(colors: [k.withValues(alpha: .5), k.withValues(alpha: 0)])))),
        if (trailing != null) ...[const SizedBox(width: 6), trailing!],
      ]),
    );
  }
}

/// पतला तिरछा कार्य-बटन (पट्टी के अंदर: "साथ पढ़ें", "चैलेंज", "स्वीकारें") — 30dp दिखता, 44 छूने की जगह
class CommChipBtn extends StatelessWidget {
  const CommChipBtn({super.key, required this.label, required this.color, this.icon, this.onTap, this.filled = true, this.tooltip});
  final String label;

  /// केवल-आइकन चिप (label ख़ाली) के लिए पढ़ने वाला नाम
  final String? tooltip;
  final Color color;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool filled;
  @override
  Widget build(BuildContext context) {
    final fg = filled ? G.onFill(color) : G.readable(G.lift(color, .3));
    final chip = Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: ShapeDecoration(
        shape: SlantBorder(slant: 6, side: filled ? BorderSide.none : BorderSide(color: color, width: 1.3)),
        gradient: filled ? OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [opShade(color, Colors.white, .25), color]) : null,
        color: filled ? null : G.soft(color, .14),
        shadows: filled ? [OpGlow(color: opShade(color, Colors.black, .5), offset: const Offset(0, 2))] : null,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) Icon(icon, size: 15, color: fg),
        if (icon != null && label.isNotEmpty) const SizedBox(width: 4),
        if (label.isNotEmpty) Text(label, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12.5, color: fg, height: 1.1)),
      ]),
    );
    return Semantics(
      button: true,
      label: label.isEmpty ? tooltip : label,
      excludeSemantics: true,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(constraints: BoxConstraints(minHeight: Plain.h(44), minWidth: 44), child: Center(widthFactor: 1, child: chip)),
      ),
    );
  }
}

/// दाएँ का "▶" बटन (रंग = पट्टी का काम) — बिल्ला हो तो लाल गिनती
Widget commGo(Color k, {int badge = 0}) => badge > 0
    ? Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: ShapeDecoration(shape: const SlantBorder(slant: 5), color: G.red, shadows: [OpGlow(color: G.red.withValues(alpha: .6), blurRadius: 8)]),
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
          gradient: OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [opShade(color, Colors.white, .35), color, G.deep(color, .55)]),
          shadows: [OpGlow(color: color.withValues(alpha: .5), blurRadius: 10)],
        ),
        child: Icon(icon, size: size * .52, color: Colors.white, shadows: const [OpTextGlow(color: Duo(0x88000000, 0x00000000), offset: Offset(0, 1), blurRadius: 2)]),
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

/// किसी भी तिरछी पट्टी (SlantBorder slant 10, केवल दायाँ) पर रूप की आभा। 25 दिसं: 3D झुकाव हटा — उससे दायाँ किनारा ऊपर के डिब्बों से अंदर रह जाता था।
Widget commAura(BuildContext context, Widget strip, Color k, {required double height, bool hot = false, VoidCallback? onTap, String? label}) {
  final lite = GfxScope.lite(context);
  const shape = SlantBorder(slant: 10, both: false);
  final look = commLook;
  final layers = <Widget>[];
  switch (look) {
    case CommLook.utsav:
      if (!lite) layers.add(Positioned.fill(child: DecoratedBox(decoration: ShapeDecoration(shape: shape, shadows: [OpGlow(color: k.withValues(alpha: hot ? .45 : .28), blurRadius: hot ? 16 : 11, offset: const Offset(0, 2))]))));
      layers.add(strip);
      // ऊपर सुनहरी-गर्म धार
      layers.add(Positioned(left: 5, right: 12, top: 0, child: IgnorePointer(child: Container(height: 1.3, decoration: BoxDecoration(gradient: OpLinear(colors: [const Duo(0xFFFFE7A0, 0xFFFFE7A0, 0xFF1457B8), k.withValues(alpha: .2)]))))));
    case CommLook.neon:
      if (!lite) layers.add(Positioned.fill(child: DecoratedBox(decoration: ShapeDecoration(shape: shape, shadows: [OpGlow(color: k.withValues(alpha: hot ? .75 : .5), blurRadius: hot ? 14 : 9)]))));
      layers.add(strip);
      layers.add(Positioned.fill(child: IgnorePointer(child: DecoratedBox(decoration: ShapeDecoration(shape: SlantBorder(slant: 10, both: false, side: BorderSide(color: k.withValues(alpha: .95), width: 1.2)))))));
    case CommLook.tara:
      layers.add(strip);
      layers.add(Positioned.fill(
          child: IgnorePointer(
              child: DecoratedBox(
                  decoration: ShapeDecoration(
                      shape: SlantBorder(slant: 10, both: false, side: BorderSide(color: C.hi.withValues(alpha: .16), width: 1)),
                      gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: .12), Colors.white.withValues(alpha: 0)], stops: const [0, .5]))))));
      if (!lite) {
        layers.add(Positioned(left: 4, top: 2, child: IgnorePointer(child: _Star(size: 4, color: k))));
        layers.add(Positioned(right: 16, bottom: 1, child: IgnorePointer(child: _Star(size: 3, color: C.hi.withValues(alpha: .8)))));
      }
  }
  final w = Stack(children: layers);
  if (onTap == null) return w;
  return Semantics(button: true, label: label, child: OpGesture(behavior: HitTestBehavior.opaque, onTap: onTap, child: w));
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
  static const _c = [Duo(0xFFFFD54A, 0xFF725903, 0xFF1457B8), Duo(0xFFFF4F7B, 0xFFFF4F7B, 0xFF1457B8), Duo(0xFF3DB8FF, 0xFF04639A, 0xFF1457B8), Duo(0xFF2FD08A, 0xFF186C48, 0xFF1457B8), Duo(0xFFFF8A3D, 0xFF9F4204, 0xFF1457B8), Duo(0xFFB86BFF, 0xFFB86BFF, 0xFF1457B8)];
  @override
  void paint(Canvas canvas, Size s) {
    final n = (s.width / 26).floor();
    final seg = s.width / n;
    final wire = Paint()
      ..color = const Duo(0x99FFE7A0, 0x99775A03, 0x991457B8)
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
      canvas.drawCircle(p.translate(-.8, -.8), 1, Paint()..color = C.hi.withValues(alpha: .8));
    }
  }

  @override
  bool shouldRepaint(_GarlandPainter o) => o.lite != lite;
}

/// कम्युनिटी-कार्ड: पारदर्शी गहरा भराव + रूप/अर्थ के रंग की पतली किनार (कटे कोने) — पीछे का जीवंत दृश्य झलकता रहे
class CommCard extends StatelessWidget {
  const CommCard({super.key, required this.child, this.color, this.pad = const EdgeInsets.fromLTRB(10, 8, 10, 8)});
  final Widget child;
  final Color? color;
  final EdgeInsets pad;
  @override
  Widget build(BuildContext context) {
    final k = color ?? CommPalette.of().cardEdge;
    return Container(
      padding: pad,
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: 10, side: BorderSide(color: k.withValues(alpha: .75), width: 1.2)),
        gradient: OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [G.deep(k, .30).withValues(alpha: Duo.golden ? 1 : .80), const Duo(0xB30B0F1E, 0xFFFFFDF6, 0xB3FFFFFF)]),
        shadows: [OpGlow(color: k.withValues(alpha: .15), blurRadius: 14)],
      ),
      child: child,
    );
  }
}

/// समय की पतली पट्टी (न्योते की उलटी गिनती) — भरी = बचा समय; कम बचे तो रंग लाल की ओर
class CommTimeBar extends StatelessWidget {
  const CommTimeBar({super.key, required this.value, this.label});
  final double value;
  final String? label;
  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    final c = Color.lerp(G.red, G.green, v)!;
    return Row(children: [
      Expanded(
        child: Container(
          height: 6,
          decoration: ShapeDecoration(shape: const SlantBorder(slant: 3), color: C.hi.withValues(alpha: .10)),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: v,
            child: Container(decoration: ShapeDecoration(shape: const SlantBorder(slant: 3), color: c, shadows: [OpGlow(color: c.withValues(alpha: .7), blurRadius: 6)])),
          ),
        ),
      ),
      if (label != null) ...[const SizedBox(width: 8), Text(label!, style: numStyle(14, color: c))],
    ]);
  }
}

/// कम्युनिटी की हर नीचे वाली शीट एक जैसी: गहरा भराव, ऊपर नियॉन किनार (कटे कोने), पतला तिरछा हैंडल
Future<T?> showCommSheet<T>(BuildContext context, {required WidgetBuilder builder, bool dismissible = true, bool scroll = true}) {
  final pal = CommPalette.of();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: scroll,
    isDismissible: dismissible,
    enableDrag: dismissible,
    backgroundColor: const Duo(0xF20B1030, 0xF2FFFDF6, 0xF2FFFFFF),
    shape: ChamferShape(cut: 16, side: BorderSide(color: pal.accent.withValues(alpha: .8), width: 1.3)),
    builder: (c) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(
        child: Container(
          width: 46,
          height: 5,
          margin: const EdgeInsets.only(top: 9, bottom: 10),
          decoration: ShapeDecoration(shape: const SlantBorder(slant: 3), color: pal.accent.withValues(alpha: .7), shadows: [OpGlow(color: pal.accent.withValues(alpha: .6), blurRadius: 6)]),
        ),
      ),
      Flexible(child: CommOnSheet(child: Builder(builder: builder))),
    ]),
  );
}

/// इसके भीतर सब कुछ हल्की शीट पर है, गहरे पन्ने पर नहीं: लाइट थीम में अक्षर गहरे रंग के रहें (`.pg` नहीं)
class CommOnSheet extends InheritedWidget {
  const CommOnSheet({super.key, required super.child});
  static bool of(BuildContext c) => c.getInheritedWidgetOfExactType<CommOnSheet>() != null;
  @override
  bool updateShouldNotify(CommOnSheet old) => false;
}

/// शीट का शीर्षक: बीच में, चमकते अक्षर, कम ऊँचा
class CommSheetTitle extends StatelessWidget {
  const CommSheetTitle(this.text, {super.key, this.icon, this.color});
  final String text;
  final IconData? icon;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final pal = CommPalette.of();
    final k = color ?? pal.accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (icon != null) ...[Icon(icon, size: 20, color: Plain.title(k, bad: Plain.snap(k) == Plain.red)), const SizedBox(width: 6)],
        Flexible(
          child: ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (r) => OpLinear(colors: [for (final c in pal.titleGrad) Plain.title(c)]).createShader(r),
            child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 19, color: Colors.white, height: 1.1, shadows: Duo.light ? null : [OpTextGlow(color: k.withValues(alpha: .6), blurRadius: 10)])),
          ),
        ),
      ]),
    );
  }
}

/// चुनाव-टैग (विषय, गिनती): तिरछा, 34dp; चुना = भरा रंग + ✓
class CommPick extends StatelessWidget {
  const CommPick({super.key, required this.label, required this.selected, this.onTap, this.color, this.icon, this.maxWidth = 150});

  /// लंबे नाम (परीक्षा) के लिए बड़ा रखें (न समाए तो अक्षर छोटे होते हैं, कटते नहीं)
  final double maxWidth;
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Color? color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final k = color ?? CommPalette.of().accent;
    final fg = selected ? G.onFill(k) : const Duo(0xFFDCE2FF, 0xFF3A425E, 0xFF56657A);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: ShapeDecoration(
            shape: SlantBorder(slant: 7, side: BorderSide(color: selected ? k : k.withValues(alpha: .45), width: 1.2)),
            gradient: selected ? OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [opShade(k, Colors.white, .25), k]) : null,
            color: selected ? null : const Duo(0xCC111633, 0xFFF4EBD3, 0xCCF3F6FA),
            shadows: selected ? [OpGlow(color: k.withValues(alpha: .5), blurRadius: 8)] : null,
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (selected) ...[Icon(Icons.check_rounded, size: 15, color: fg), const SizedBox(width: 3)] else if (icon != null) ...[Icon(icon, size: 15, color: k), const SizedBox(width: 4)],
            ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: fg, height: 1.1)))),
          ]),
        ),
      ),
    );
  }
}

/// इनपुट-शीट का एक खाना
class CommField {
  const CommField(this.label, {this.prefix, this.maxLength, this.caps = false, this.initial});
  final String label;

  /// पहले से भरा पाठ (जैसे clipboard में मिला कमरे का कोड)
  final String? initial;
  final String? prefix;
  final int? maxLength;
  final bool caps;
}

/// एक-दो खानों वाली शीट (दोस्त जोड़ें, ग्रुप बनाएँ, कोड से जुड़ें, बुलाएँ) — लौटाती है भरे पाठ (रद्द = null)
Future<List<String>?> showCommInput(BuildContext context, {required String title, IconData? icon, required List<CommField> fields, required String button, IconData? buttonIcon}) =>
    showCommSheet<List<String>>(context, builder: (c) => _CommInputSheet(title: title, icon: icon, fields: fields, button: button, buttonIcon: buttonIcon));

class _CommInputSheet extends StatefulWidget {
  const _CommInputSheet({required this.title, this.icon, required this.fields, required this.button, this.buttonIcon});
  final String title, button;
  final IconData? icon, buttonIcon;
  final List<CommField> fields;
  @override
  State<_CommInputSheet> createState() => _CommInputSheetState();
}

class _CommInputSheetState extends State<_CommInputSheet> {
  late final _c = [for (final f in widget.fields) TextEditingController(text: f.initial)];
  @override
  void dispose() {
    for (final c in _c) {
      c.dispose();
    }
    super.dispose();
  }

  void _done() => Navigator.pop(context, [for (final c in _c) c.text]);

  @override
  Widget build(BuildContext context) {
    final pal = CommPalette.of();
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 14 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CommSheetTitle(widget.title, icon: widget.icon),
        for (final (i, f) in widget.fields.indexed) ...[
          TextField(
            key: ValueKey('comm_field_$i'),
            controller: _c[i],
            autofocus: i == 0,
            maxLength: f.maxLength,
            textCapitalization: f.caps ? TextCapitalization.characters : TextCapitalization.none,
            textInputAction: i == widget.fields.length - 1 ? TextInputAction.done : TextInputAction.next,
            onSubmitted: i == widget.fields.length - 1 ? (_) => _done() : null,
            style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 16, color: C.hi),
            decoration: InputDecoration(
              prefixText: f.prefix,
              prefixStyle: TextStyle(fontWeight: FontWeight.w800, color: pal.accent, fontSize: 16),
              labelText: f.label,
              labelStyle: const TextStyle(color: Duo(0xFFA9B2D6, 0xFF555E7A, 0xFF56657A)),
              counterStyle: const TextStyle(color: Duo(0xFF7A84A8, 0xFF7A84A8, 0xFF66758A), fontSize: 11),
              isDense: true,
              filled: true,
              fillColor: const Duo(0xFF111633, 0xFFF4EBD3, 0xFFF3F6FA),
              border: OutlineInputBorder(borderSide: BorderSide(color: pal.accent.withValues(alpha: .35))),
              enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: pal.accent.withValues(alpha: .35))),
              focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: pal.accent, width: 1.5)),
            ),
          ),
          const SizedBox(height: 8),
        ],
        GameBtn(key: const ValueKey('comm_input_ok'), label: widget.button, icon: widget.buttonIcon, height: 42, onTap: _done),
      ]),
    );
  }
}

/// छोटा तिरछा टैग (22dp) — विषय, "सत्यापित", परीक्षा-नाम; गोल/पिल नहीं
class CommTag extends StatelessWidget {
  const CommTag(this.text, {super.key, required this.color, this.icon, this.solid = false});
  final String text;
  final Color color;
  final IconData? icon;
  final bool solid;
  @override
  Widget build(BuildContext context) {
    final fg = solid ? G.onFill(color) : G.readable(G.lift(color, .35));
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: ShapeDecoration(
        shape: SlantBorder(slant: 5, side: solid ? BorderSide.none : BorderSide(color: color.withValues(alpha: .7))),
        color: solid ? color : color.withValues(alpha: .16),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: fg), const SizedBox(width: 3)],
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 11.5, color: fg, height: 1.1))),
      ]),
    );
  }
}

/// गहरा, तिरछे किनारे वाला लिखने का डिब्बा (कम्युनिटी के सब पन्नों में एक जैसा)
InputDecoration commInputDeco(String hint, {Color? color, String? counter}) {
  final k = color ?? CommPalette.of().accent;
  OutlineInputBorder b(Color c, [double w = 1.2]) => OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: c, width: w));
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(fontFamily: 'Mukta', color: Duo(0xFF7A84A8, 0xFF7A84A8, 0xFF66758A), fontSize: 14),
    counterText: counter,
    counterStyle: const TextStyle(color: Duo(0xFF7A84A8, 0xFF7A84A8, 0xFF66758A), fontSize: 11),
    isDense: true,
    filled: true,
    fillColor: const Duo(0xE6101532, 0xFFFFFDF6, 0xE6FFFFFF),
    contentPadding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
    border: b(k.withValues(alpha: .45)),
    enabledBorder: b(k.withValues(alpha: .45)),
    focusedBorder: b(k, 1.6),
  );
}

/// लाल चेतावनी-पट्टी (ब्लॉक/रिपोर्ट): तेज़ लाल किनार + चमक, सफ़ेद मोटे अक्षर
class CommRedWarning extends StatelessWidget {
  const CommRedWarning(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
        decoration: ShapeDecoration(
          shape: SlantBorder(slant: 8, side: BorderSide(color: G.red.withValues(alpha: .9), width: 1.3)),
          gradient: OpLinear(colors: [G.deep(G.red, .55), const Duo(0xF0200A10, 0xF0F6E4E9, 0xF0E6EEFA)]),
          shadows: [OpGlow(color: G.red.withValues(alpha: .35), blurRadius: 10)],
        ),
        child: Row(children: [
          const Icon(Icons.warning_amber_rounded, color: Duo(0xFFFFB4B4, 0xFFBD0505, 0xFFC02020), size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13.5, color: C.hi, height: 1.25))),
        ]),
      );
}
