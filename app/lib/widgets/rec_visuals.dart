// v0.3.4 रिकॉर्डिंग के दृश्य — सब ऐप के अंदर Flutter में बनते हैं, इसलिए स्क्रीन-रिकॉर्डिंग में अपने-आप आते हैं
// (कोई post-processing / FFmpeg नहीं)।
//  • RecIntro (2 s): "देखिए" → अवतार → @username → ज़िला, राज्य → परीक्षा · खेल → छात्र की पंक्ति (ऐप/promo के अपने रूप)
//  • RecOutro (3–4 s): नतीजा (खेल के अंक, सही/कुल, समय, सबसे लंबी लड़ी + कमाई हुई तारीफ़) → CTA (QR, oprep.in, ALFA)
//  • 4 मौलिक themes: सुनहरा · नियॉन · आग · पुलिस-नीला (कोई झंडा, पुलिस-चिह्न/लोगो नहीं)
//  • RecTopBar (खेल): लाल बिंदु + समय · रोकें · बंद करें; RecFloatingBar (ऐप-वीडियो): खिसकाने लायक छोटा controller
//  • RecStrip: "@username · ज़िला · OPrep · oprep.in" (promo: "Powered by ALFA Academy · Enquiry: 9955150786")
//  • TouchRings: उँगली जहाँ छुए वहाँ चमकता घेरा (ट्यूटोरियल के लिए)
import 'package:oprep_style/plain.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

import '../core/l10n.dart';
import '../core/record_prefs.dart';
import '../core/recorder.dart';
import '../screens/friends.dart' show friendAvatar;
import 'common.dart';
import 'package:oprep_style/oprep_style.dart' show SlantBorder;

/// एक theme के रंग
class RecStyle {
  const RecStyle({required this.bg, required this.accent, required this.accent2, required this.ink, this.redHead = false});
  final List<Color> bg;
  final Color accent, accent2;

  /// चमकीली पट्टी पर गहरा अक्षर
  final Color ink;

  /// सफ़ेद थीम में शीर्षक हरा होता है (नीला कभी नहीं); "आग" वाले रूप में लाल
  final bool redHead;
  Color get head => Plain.title(accent, bad: redHead);

  static RecStyle of(RecTheme t) => switch (t) {
        RecTheme.gold => const RecStyle(bg: [Duo(0xFF231A06, 0xFFFAF2E1, 0xFFFFFFFF), Duo(0xFF0B0E14, 0xFFFFFDF6, 0xFFFFFFFF)], accent: Duo(0xFFF5C451, 0xFF875800, 0xFF157A3C), accent2: Duo(0xFFFFE6A3, 0xFF6B4500, 0xFF1457B8), ink: Duo(0xFF1A1205, 0xFFFFFFFF, 0xFFFFFFFF)),
        RecTheme.neon => const RecStyle(bg: [Duo(0xFF120A2E, 0xFFFFFDF6, 0xFFFFFFFF), Duo(0xFF05040F, 0xFFF3ECDA, 0xFFF3F6FA)], accent: Duo(0xFF22D3EE, 0xFF096876, 0xFF1457B8), accent2: Duo(0xFFE879F9, 0xFFA208B9, 0xFF157A3C), ink: Duo(0xFF041218, 0xFFE0F2FA, 0xFFFFFFFF)),
        RecTheme.fire => const RecStyle(bg: [Duo(0xFF2E0E04, 0xFFFBE6E0, 0xFFFDEBEA), Duo(0xFF0C0503, 0xFFF8E7E2, 0xFFFDEBEA)], accent: Duo(0xFFFF7A1A, 0xFF9A4304, 0xFFC62828), accent2: Duo(0xFFFFD166, 0xFF7C5803, 0xFF1457B8), ink: Duo(0xFF1F0A02, 0xFFFBE7E0, 0xFFFFFFFF), redHead: true),
        RecTheme.police => const RecStyle(bg: [Duo(0xFF08183A, 0xFFFFFDF6, 0xFFFFFFFF), Duo(0xFF030814, 0xFFF3ECDA, 0xFFF3F6FA)], accent: Duo(0xFF3B82F6, 0xFF3B82F6, 0xFF123F86), accent2: Duo(0xFFDCE8FF, 0xFF3A425E, 0xFF157A3C), ink: Duo(0xFF030B1C, 0xFFFFFDF6, 0xFFFFFFFF)),
      };

  LinearGradient get shine => OpLinear(colors: [accent, accent2, accent]);
}

// ============================================================ पृष्ठभूमि (theme के हिसाब से, t = 0…1)

class RecBackdrop extends StatelessWidget {
  const RecBackdrop({super.key, required this.theme, required this.t});
  final RecTheme theme;
  final double t;
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _BackdropPainter(theme, t), size: Size.infinite);
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.theme, this.t);
  final RecTheme theme;
  final double t;
  @override
  void paint(Canvas canvas, Size s) {
    if (Plain.on) {
      canvas.drawRect(Offset.zero & s, Paint()..color = Plain.white);
      return;
    }
    final st = RecStyle.of(theme);
    final rect = Offset.zero & s;
    canvas.drawRect(rect, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, s.height), st.bg));
    final c = Offset(s.width / 2, s.height * .36);
    switch (theme) {
      case RecTheme.gold:
        // धीमी घूमती सुनहरी किरणें
        for (var i = 0; i < (Plain.on ? 0 : 12); i++) {
          final a = i * math.pi / 6 + t * .6;
          final r = s.longestSide;
          final p = Path()
            ..moveTo(c.dx, c.dy)
            ..lineTo(c.dx + math.cos(a - .07) * r, c.dy + math.sin(a - .07) * r)
            ..lineTo(c.dx + math.cos(a + .07) * r, c.dy + math.sin(a + .07) * r)
            ..close();
          canvas.drawPath(p, Paint()..shader = ui.Gradient.radial(c, r * .7, [st.accent.withValues(alpha: .16), st.accent.withValues(alpha: 0)]));
        }
      case RecTheme.neon:
        // नियॉन जाल + क्षितिज
        final g = Paint()
          ..color = st.accent.withValues(alpha: .16)
          ..strokeWidth = 1;
        final horizon = s.height * .72;
        for (var i = -10; i <= 10; i++) {
          canvas.drawLine(Offset(s.width / 2 + i * 18.0, horizon), Offset(s.width / 2 + i * 90.0, s.height), g);
        }
        for (var k = 0; k < 8; k++) {
          final y = horizon + math.pow((k + (t * 2) % 1) / 8, 2) * (s.height - horizon);
          canvas.drawLine(Offset(0, y), Offset(s.width, y), g);
        }
        canvas.drawRect(Rect.fromLTWH(0, horizon - 2, s.width, 3), Paint()..color = st.accent2.withValues(alpha: .7));
      case RecTheme.fire:
        // उठते अंगारे (deterministic)
        final rnd = math.Random(7);
        for (var i = 0; i < 46; i++) {
          final x = rnd.nextDouble() * s.width;
          final sp = .4 + rnd.nextDouble();
          final y = s.height - ((rnd.nextDouble() + t * sp) % 1) * s.height * 1.1;
          final r = 1.2 + rnd.nextDouble() * 2.6;
          canvas.drawCircle(Offset(x, y), r, Paint()..color = Color.lerp(st.accent, st.accent2, rnd.nextDouble())!.withValues(alpha: .55));
        }
        canvas.drawRect(Rect.fromLTWH(0, s.height * .6, s.width, s.height * .4),
            Paint()..shader = ui.Gradient.linear(Offset(0, s.height * .6), Offset(0, s.height), [st.accent.withValues(alpha: 0), st.accent.withValues(alpha: .28)]));
      case RecTheme.police:
        // नीली-सफ़ेद तिरछी रोशनी-पट्टियाँ (कोई चिह्न नहीं)
        for (var i = 0; i < 6; i++) {
          final x = ((i / 6 + t * .5) % 1) * (s.width + 200) - 100;
          final col = i.isEven ? st.accent : st.accent2;
          final p = Path()
            ..moveTo(x, 0)
            ..lineTo(x + 40, 0)
            ..lineTo(x - 80, s.height)
            ..lineTo(x - 120, s.height)
            ..close();
          canvas.drawPath(p, Paint()..color = col.withValues(alpha: .07));
        }
    }
    if (!Plain.on) canvas.drawCircle(c, s.shortestSide * .42, Paint()..shader = ui.Gradient.radial(c, s.shortestSide * .42, [st.accent.withValues(alpha: .22), st.accent.withValues(alpha: 0)]));
  }

  @override
  bool shouldRepaint(_BackdropPainter o) => o.t != t || o.theme != theme;
}

/// theme की चमक वाले अक्षर (shimmer: [t] के साथ चलती लकीर)
class ShineText extends StatelessWidget {
  const ShineText(this.text, {super.key, required this.style, required this.size, this.t = .5, this.maxLines = 1, this.w = FontWeight.w800});
  final String text;
  final RecStyle style;
  final double size, t;
  final int maxLines;
  final FontWeight w;
  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) {
          final x = (t * 1.6 - .3).clamp(0.0, 1.0);
          return OpLinear(
            colors: [style.head, style.head, Duo.light ? style.head : Colors.white, Plain.on ? style.head : style.accent2, style.head],
            stops: [0, (x - .15).clamp(0.0, 1.0), x, (x + .15).clamp(0.0, 1.0), 1],
          ).createShader(r);
        },
        child: Text(text, textAlign: TextAlign.center, maxLines: maxLines, overflow: TextOverflow.ellipsis, style: ts(size, w: w, c: C.hi, h: 1.15)),
      );
}

// ============================================================ QR (qr package; चित्र हम बनाते हैं)

class QrBox extends StatelessWidget {
  const QrBox({super.key, this.data = 'https://oprep.in', this.size = 112});
  final String data;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('rec_qr'),
        width: size,
        height: size,
        padding: EdgeInsets.all(size * .07),
        decoration: BoxDecoration(color: const Color(0xFFFFFFFF), borderRadius: opRadius(10)),
        child: CustomPaint(painter: _QrPainter(data)),
      );
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.data);
  final String data;
  static final Map<String, QrImage> _cache = {};
  @override
  void paint(Canvas canvas, Size s) {
    final img = _cache[data] ??= QrImage(QrCode(payload: QrPayload.fromString(data), errorCorrectLevel: QrErrorCorrectLevel.medium));
    final n = img.moduleCount;
    final m = s.shortestSide / n;
    final p = Paint()..color = const Color(0xFF0B0E14); // plain-ok: QR हमेशा काला, वरना स्कैन नहीं होता
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (img.isDark(r, c)) canvas.drawRect(Rect.fromLTWH(c * m, r * m, m + .3, m + .3), p);
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter o) => o.data != data;
}

// ============================================================ intro

/// intro में क्या दिखे
class RecIntroData {
  const RecIntroData({
    required this.mode,
    required this.theme,
    this.username = '',
    this.name = '',
    this.place = '',
    this.examGame = '',
    this.line = '',
    this.level = 0,
    this.equipped = const [],
    this.photo = false,
  });

  /// अपनी फ़ोटो दिखाएँ? (18+ और पहचान दिखाना चुना हो; वरना कार्टून)
  final bool photo;
  final RecMode mode;
  final RecTheme theme;

  /// '' = नहीं दिखाना (छात्र ने बंद किया / खाता नहीं)
  final String username, place, examGame, line;

  /// v0.3.7: छात्र ने "मेरा नाम दिखाएँ" चुना (प्रोफ़ाइल का नाम) — '' = username ही
  final String name;

  /// intro/पट्टी में दिखने वाली पहचान: नाम या @username
  String get identity => name.trim().isNotEmpty ? name.trim() : (username.isEmpty ? '' : '@$username');
  final int level;
  final List<String> equipped;
}

/// v0.3.7 (निदेशक): intro (नाम/username वाला कार्ड) 1 सेकंड ज़्यादा रुके — हलचल 2 s, फिर पूरा कार्ड 1 s और
const introAnimDuration = Duration(milliseconds: 2000);
const introDuration = Duration(milliseconds: 3000);

/// [t] null = अपने-आप 2 s में चले (फिर 1 s रुका रहे); goldens में तय t (1 = सब दिखे)
class RecIntro extends StatefulWidget {
  const RecIntro({super.key, required this.data, this.t});
  final RecIntroData data;
  final double? t;
  @override
  State<RecIntro> createState() => _RecIntroState();
}

class _RecIntroState extends State<RecIntro> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: introAnimDuration);
  @override
  void initState() {
    super.initState();
    if (widget.t == null) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// [a]…[b] के बीच 0→1 (ease-out)
  static double win(double t, double a, double b) => Curves.easeOutBack.transform(((t - a) / (b - a)).clamp(0.0, 1.0)).clamp(0.0, 1.15);

  @override
  Widget build(BuildContext context) {
    if (widget.t != null) return _frame(context, widget.t!);
    return AnimatedBuilder(animation: _c, builder: (c, _) => _frame(c, _c.value));
  }

  Widget _appear(double v, Widget w, {double dy = 14}) => Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, (1 - v.clamp(0.0, 1.0)) * dy), child: w),
      );

  Widget _frame(BuildContext context, double t) {
    final s = AppScope.of(context).s;
    final d = widget.data;
    final st = RecStyle.of(d.theme);
    final promo = d.mode == RecMode.promo;
    final app = d.mode == RecMode.app;
    final children = <Widget>[];
    if (promo) {
      children.addAll([
        _appear(win(t, 0, .25), ShineText(s.t('ri_presents'), style: st, size: 24, t: t)),
        const SizedBox(height: 18),
        _appear(win(t, .15, .45), Text('OPrep', style: ts(64, w: FontWeight.w800, c: st.accent2, h: 1))),
        const SizedBox(height: 18),
        _appear(win(t, .35, .6), Text(alfaPowered, key: const ValueKey('ri_powered'), textAlign: TextAlign.center, style: ts(26, w: FontWeight.w800, c: C.hi, h: 1.2))),
        const SizedBox(height: 10),
        _appear(win(t, .45, .7), _EnquiryPill(style: st, big: true)),
        if (d.line.isNotEmpty) ...[const SizedBox(height: 18), _appear(win(t, .6, .85), _LineBand(text: d.line, style: st))],
      ]);
    } else {
      children.addAll([
        _appear(win(t, 0, .22), ShineText(s.t(app ? 'ri_app_watch' : 'ri_watch'), style: st, size: 40, t: t), dy: -10),
        const SizedBox(height: 14),
        Transform.scale(
          scale: win(t, .12, .35),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
                shape: BoxShape.circle, border: Border.all(color: st.accent, width: 3), boxShadow: [OpGlow(color: st.accent.withValues(alpha: .55), blurRadius: 26)]), // oval-ok: गोल अवतार (वीडियो-परिचय)
            child: friendAvatar(d.level, d.equipped, 140, mine: d.photo),
          ),
        ),
        const SizedBox(height: 14),
        if (d.identity.isNotEmpty)
          _appear(
              win(t, .3, .5),
              Container(
                key: const ValueKey('ri_username'),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(gradient: st.shine, borderRadius: opRadius(10), boxShadow: [OpGlow(color: st.accent.withValues(alpha: .5), blurRadius: 18)]),
                child: Text(app ? s.f('ri_app_by', {'u': d.identity}) : d.identity,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(app ? 24 : 34, w: FontWeight.w800, c: st.ink, h: 1.15)),
              )),
        if (d.identity.isEmpty && app) _appear(win(t, .3, .5), ShineText(s.t('ri_app_noname'), style: st, size: 24, t: t)),
        if (d.place.isNotEmpty) ...[
          const SizedBox(height: 10),
          _appear(
              win(t, .42, .6),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.place_rounded, color: st.accent2, size: 24),
                const SizedBox(width: 4),
                Flexible(child: Text(d.place, key: const ValueKey('ri_place'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(22, w: FontWeight.w700, c: C.hi))),
              ])),
        ],
        if (d.examGame.isNotEmpty) ...[
          const SizedBox(height: 8),
          _appear(win(t, .52, .7), Text(d.examGame, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(19, w: FontWeight.w700, c: st.accent2, h: 1.25))),
        ],
        if (d.line.isNotEmpty) ...[const SizedBox(height: 16), _appear(win(t, .64, .85), _LineBand(text: d.line, style: st))],
      ]);
    }
    return Material(
      key: const ValueKey('rec_intro_card'),
      color: Colors.black,
      child: Stack(fit: StackFit.expand, children: [
        RecBackdrop(theme: d.theme, t: t),
        SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(width: 316, child: Column(mainAxisSize: MainAxisSize.min, children: children)),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _LineBand extends StatelessWidget {
  const _LineBand({required this.text, required this.style});
  final String text;
  final RecStyle style;
  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('ri_line'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: ShapeDecoration(
          color: style.accent.withValues(alpha: .14),
          shape: ChamferBorder(cut: 10, gradient: neonEdge(style.accent), width: 1.6),
        ),
        child: Text('“$text”', textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(22, w: FontWeight.w800, c: C.hi, h: 1.3)),
      );
}

class _EnquiryPill extends StatelessWidget {
  const _EnquiryPill({required this.style, this.big = false});
  final RecStyle style;
  final bool big;
  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('ri_enquiry'),
        padding: EdgeInsets.symmetric(horizontal: big ? 16 : 10, vertical: big ? 8 : 4),
        decoration: ShapeDecoration(color: style.accent, shape: const SlantBorder(slant: 6)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.call_rounded, color: style.ink, size: big ? 22 : 15),
          const SizedBox(width: 6),
          Text(alfaEnquiry, style: ts(big ? 22 : 14, w: FontWeight.w800, c: style.ink, h: 1.1)),
        ]),
      );
}

// ============================================================ outro

/// outro में क्या दिखे (खेल का नतीजा — सिर्फ़ खेल के अंक; मॉक/टेस्ट के अंक कभी नहीं)
class RecOutroData {
  const RecOutroData({required this.mode, required this.theme, this.points, this.correct, this.total, this.seconds, this.bestStreak});
  final RecMode mode;
  final RecTheme theme;
  final int? points, correct, total, seconds, bestStreak;
  bool get hasResult => mode == RecMode.game && correct != null && total != null && total! > 0;
  double get accuracy => hasResult ? correct! / total! : 0;
}

/// v0.3.8 (निदेशक: "यह हमारा प्रचार है"): दोनों outro-पर्दे 3-3 s — खेल: 3 s नतीजा + 3 s CTA; ऐप/promo: 3 s CTA
Duration outroDuration(RecOutroData d) => d.hasResult ? const Duration(seconds: 6) : const Duration(seconds: 3);

class RecOutro extends StatefulWidget {
  const RecOutro({super.key, required this.data, this.t});
  final RecOutroData data;

  /// goldens: 0…0.49 = नतीजा, 0.5…1 = CTA
  final double? t;
  @override
  State<RecOutro> createState() => _RecOutroState();
}

class _RecOutroState extends State<RecOutro> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: outroDuration(widget.data));
  @override
  void initState() {
    super.initState();
    if (widget.t == null) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.t != null) return _frame(context, widget.t!);
    return AnimatedBuilder(animation: _c, builder: (c, _) => _frame(c, _c.value));
  }

  Widget _frame(BuildContext context, double t) {
    final d = widget.data;
    final showResult = d.hasResult && t < .5;
    final local = d.hasResult ? (showResult ? t / .5 : (t - .5) / .5) : t;
    return Material(
      key: const ValueKey('rec_outro_card'),
      color: Colors.black,
      child: Stack(fit: StackFit.expand, children: [
        RecBackdrop(theme: d.theme, t: t),
        SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: 320,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    child: showResult ? _ResultCard(key: const ValueKey('ro_result'), d: d, t: local) : _CtaCard(key: const ValueKey('ro_cta'), d: d, t: local),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({super.key, required this.d, required this.t});
  final RecOutroData d;
  final double t;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final st = RecStyle.of(d.theme);
    Widget stat(IconData icon, String label, String value, Color c) => Expanded(
          child: Container(
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
            decoration: ShapeDecoration(color: const Duo(0xCC0B0E14, 0xFFFFFDF6, 0xCCFFFFFF), shape: ChamferBorder(cut: 8, gradient: neonEdge(c), width: 1.4)),
            child: Column(children: [
              Icon(icon, color: c, size: 28),
              const SizedBox(height: 2),
              FittedBox(fit: BoxFit.scaleDown, child: Text(value, maxLines: 1, style: numStyle(30, color: C.hi))),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, c: C.muted, w: FontWeight.w700)),
            ]),
          ),
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      ShineText(s.t(praiseKey(d.accuracy)), key: const ValueKey('ro_praise'), style: st, size: 36, t: t, maxLines: 2),
      const SizedBox(height: 18),
      Row(children: [
        stat(Icons.bolt_rounded, s.t('ro_points'), '${d.points ?? 0}', C.gold),
        stat(Icons.check_circle_rounded, s.t('ro_correct'), '${d.correct}/${d.total}', C.easy),
      ]),
      Row(children: [
        stat(Icons.timer_rounded, s.t('ro_time'), s.f('ro_secs', {'n': d.seconds ?? 0}), C.ca),
        stat(Icons.local_fire_department_rounded, s.t('ro_streak'), '${d.bestStreak ?? 0}', C.physical),
      ]),
    ]);
  }
}

class _CtaCard extends StatelessWidget {
  const _CtaCard({super.key, required this.d, required this.t});
  final RecOutroData d;
  final double t;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final st = RecStyle.of(d.theme);
    final promo = d.mode == RecMode.promo;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      ShineText(s.t(d.mode == RecMode.game ? 'ro_beat_me' : (promo ? 'ro_promo_head' : 'ro_app_head')), style: st, size: promo ? 26 : 32, t: t, maxLines: 3),
      const SizedBox(height: 8),
      Text(s.t(d.mode == RecMode.game ? 'ro_download_play' : 'ro_download'), textAlign: TextAlign.center, style: ts(19, w: FontWeight.w700, c: C.hi, h: 1.3)),
      const SizedBox(height: 14),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const QrBox(size: 132),
        const SizedBox(width: 14),
        Flexible(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text('oprep.in', style: ts(30, w: FontWeight.w800, c: st.accent2, h: 1.1))),
            const SizedBox(height: 4),
            Text(s.t('ro_scan'), maxLines: 3, style: ts(13.5, c: C.muted, w: FontWeight.w700, h: 1.25)),
          ]),
        ),
      ]),
      const SizedBox(height: 14),
      Text('OPrep · ALFA Academy', style: ts(18, w: FontWeight.w800, c: st.accent)),
      const SizedBox(height: 8),
      if (promo) ...[
        Text(alfaPowered, key: const ValueKey('ro_powered'), textAlign: TextAlign.center, style: ts(24, w: FontWeight.w800, c: C.hi, h: 1.2)),
        const SizedBox(height: 8),
        _EnquiryPill(style: st, big: true),
      ] else
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(alfaLine, key: const ValueKey('ro_alfa_line'), maxLines: 1, style: ts(15, w: FontWeight.w700, c: C.hi, h: 1.3)),
        ),
    ]);
  }
}

// ============================================================ पट्टियाँ

/// ऊपर की सुनहरी पट्टी की ऊँचाई (खेल-रिकॉर्डिंग में ऐप की सामग्री इतना नीचे खिसकती है — HUD नहीं ढकता)
const recTopBarHeight = 46.0;

/// चेहरे का खाना पट्टी के अंदर हो तब (27 दिसं 2026): दो पंक्ति की पट्टी, दाईं ओर कैमरा
const recTopBarDocked = 84.0;

/// नीचे की पट्टी की ऊँचाई: सामान्य (दो पंक्तियाँ: पहचान · ज़िला · oprep.in / Powered by ALFA Academy) / promo
double recStripHeight(RecMode m) => m == RecMode.promo ? 40 : 38;

/// v0.3.7 (निदेशक): पूरे रिकॉर्डिंग-पर्दे के चारों ओर सुनहरा किनारा
const recFrameWidth = 3.0;

/// सुनहरी पट्टी का भराव
const recGold = OpLinear(colors: [Duo(0xFFD99A1E, 0xFFD99A1E, 0xFF1457B8), Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8), Duo(0xFFFFE6A3, 0xFFFFE6A3, 0xFF1457B8), Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8)], stops: [0, .35, .7, 1]);
const recInk = Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF);

/// लाल बिंदु (icon, emoji नहीं) — धड़कता; रुकने पर पीला ⏸
class RecDot extends StatefulWidget {
  const RecDot({super.key, this.paused = false, this.size = 14});
  final bool paused;
  final double size;
  @override
  State<RecDot> createState() => _RecDotState();
}

class _RecDotState extends State<RecDot> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (GfxScope.still(context)) {
      _a.value = 1;
    } else if (!_a.isAnimating) {
      _a.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.paused
      ? Icon(Icons.pause_circle_filled_rounded, color: C.yellow, size: widget.size + 2)
      : FadeTransition(
          opacity: Tween(begin: .45, end: 1.0).animate(_a),
          child: Icon(Icons.fiber_manual_record_rounded, color: const Duo(0xFFFF3B3B, 0xFFFF3B3B, 0xFFC62828), size: widget.size),
        );
}

/// समय-पाठ: "1:05 / 3:00", रुका = "रुका है · 1:05", चेतावनी के बाद लाल (सुनहरी पट्टी पर गहरे अक्षर)
class _Clock extends StatelessWidget {
  const _Clock({required this.rc, this.size = 14});
  final RecordingController rc;
  final double size;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final warn = rc.warned && !rc.paused;
    final txt = rc.state == RecState.saving
        ? (rc.savingPercent == null ? s.t('rec_saving') : s.f('rec_saving_p', {'p': rc.savingPercent!}))
        : rc.paused
            ? s.f('rec_paused_at', {'t': mmss(rc.elapsed)})
            : rc.long
                ? mmss(rc.elapsed)
                : '${mmss(rc.elapsed)} / ${mmss(rc.maxSeconds)}';
    return Text(txt, key: const ValueKey('rec_clock'), maxLines: 1, style: numStyle(size, color: rc.paused || warn ? const Duo(0xFF8A1010, 0xFF8A1010, 0xFFC02020) : recInk));
  }
}

/// v0.3.7 (निदेशक): रोकें / बंद करें — साफ़ बटन (आइकन + पाठ), गहरा भराव, सुनहरी पट्टी पर
class _BarBtn extends StatelessWidget {
  const _BarBtn({super.key, required this.icon, required this.label, required this.color, required this.onTap, this.small = false, this.fill});
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final bool small;

  /// null = गहरा (रोकें); लाल = बंद करें
  final Color? fill;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: fill ?? const Duo(0xFF1B1408, 0xFFF7F0E3, 0xFFF3F6FA),
          shape: SlantBorder(slant: 6, side: BorderSide(color: fill == null ? recInk : const Duo(0xFF7A0E0E, 0xFFF6C1C1, 0xFFFDEBEA), width: 1.4)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              constraints: BoxConstraints(minHeight: small ? 30 : 34, minWidth: small ? 56 : 72),
              padding: EdgeInsets.symmetric(horizontal: small ? 8 : 12),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, color: color, size: small ? 17 : 20),
                const SizedBox(width: 4),
                Text(label, maxLines: 1, style: ts(small ? 12.5 : 14, w: FontWeight.w800, c: fill == null ? C.hi : Colors.white, h: 1.1)),
              ]),
            ),
          ),
        ),
      );
}

/// खेल-रिकॉर्डिंग की ऊपर वाली सुनहरी पट्टी: ● समय · [⏸ रोकें] [■ बंद करें]
class RecTopBar extends StatelessWidget {
  const RecTopBar({super.key, required this.rc, required this.onStop, this.docked = false, this.onCamera});
  final RecordingController rc;
  final VoidCallback onStop;

  /// चेहरे का खाना इसी पट्टी के दाएँ सिरे पर बैठा है
  final bool docked;

  /// कैमरा बंद हो तो उसे चालू करने का बटन (null = बटन नहीं)
  final VoidCallback? onCamera;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final saving = rc.state == RecState.saving;
    final clock = <Widget>[
      Container(
        padding: const EdgeInsets.all(2),
        decoration: const BoxDecoration(color: recInk, shape: BoxShape.circle), // oval-ok: REC-बिंदु
        child: RecDot(paused: rc.paused, size: 13),
      ),
      const SizedBox(width: 7),
      Expanded(child: FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: _Clock(rc: rc, size: 16))),
    ];
    final buttons = <Widget>[
      if (onCamera != null) ...[CamButton(onTap: onCamera!), const SizedBox(width: 6)],
      _BarBtn(
        key: const ValueKey('rec_pause'),
        icon: rc.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
        label: s.t(rc.paused ? 'rec_resume' : 'rec_pause'),
        color: rc.paused ? C.easy : C.yellow,
        onTap: rc.paused ? rc.resume : rc.pause,
      ),
      const SizedBox(width: 6),
      _BarBtn(key: const ValueKey('rec_stop'), icon: Icons.stop_rounded, label: s.t('rec_stop'), color: Colors.white, fill: const Duo(0xFFD92B2B, 0xFFD92B2B, 0xFFC62828), onTap: onStop),
    ];
    return Material(
      key: const ValueKey('rec_bar'),
      type: MaterialType.transparency,
      child: Container(
        height: docked ? recTopBarDocked : recTopBarHeight,
        decoration: const BoxDecoration(
          gradient: recGold,
          border: Border(bottom: BorderSide(color: Duo(0xFF7A5A12, 0xFF7A5A12, 0xFF1457B8), width: 1.4)),
        ),
        padding: docked ? const EdgeInsets.fromLTRB(10, 5, recTopBarDocked + 6, 5) : const EdgeInsets.fromLTRB(10, 5, 8, 5),
        child: docked
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Row(children: clock)),
                if (!saving) FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Row(children: buttons)),
              ])
            : Row(children: [...clock, if (!saving) ...buttons]),
      ),
    );
  }
}

/// रिकॉर्डिंग के बीच कैमरा फिर चालू करने का छोटा बटन
class CamButton extends StatelessWidget {
  const CamButton({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Semantics(
      button: true,
      label: s.t('rec_cam_on'),
      excludeSemantics: true,
      child: Material(
        color: const Duo(0xFF1B1408, 0xFFF7F0E3, 0xFFF3F6FA),
        shape: const SlantBorder(slant: 6, side: BorderSide(color: recInk, width: 1.4)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('rec_cam_on'),
          onTap: onTap,
          child: const SizedBox(width: 40, height: 34, child: Icon(Icons.videocam_off_rounded, color: C.yellow, size: 20)),
        ),
      ),
    );
  }
}

/// ऐप-वीडियो का छोटा, खिसकाने लायक controller (सुनहरा — Flutter की एक ही surface में है, इसलिए वीडियो
/// से छिपाया नहीं जा सकता; छोटा रखा है)
class RecFloatingBar extends StatelessWidget {
  const RecFloatingBar({super.key, required this.rc, required this.onStop, this.onCamera});
  final VoidCallback? onCamera;
  final RecordingController rc;
  final VoidCallback onStop;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final saving = rc.state == RecState.saving;
    return Opacity(
      opacity: .9,
      child: Material(
        key: const ValueKey('rec_float'),
        type: MaterialType.transparency,
        child: Container(
          decoration: const ShapeDecoration(gradient: recGold, shape: SlantBorder(slant: 8, side: BorderSide(color: Duo(0xFF7A5A12, 0xFF7A5A12, 0xFF1457B8), width: 1.4))),
          padding: const EdgeInsets.fromLTRB(4, 3, 4, 3),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.drag_indicator_rounded, color: recInk, size: 16),
            Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(color: recInk, shape: BoxShape.circle), // oval-ok: REC-बिंदु
              child: RecDot(paused: rc.paused, size: 11),
            ),
            const SizedBox(width: 5),
            _Clock(rc: rc, size: 13),
            if (!saving) ...[
              const SizedBox(width: 5),
              if (onCamera != null) ...[CamButton(onTap: onCamera!), const SizedBox(width: 4)],
              _BarBtn(
                key: const ValueKey('rec_pause'),
                small: true,
                icon: rc.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                label: s.t(rc.paused ? 'rec_resume' : 'rec_pause'),
                color: rc.paused ? C.easy : C.yellow,
                onTap: rc.paused ? rc.resume : rc.pause,
              ),
              const SizedBox(width: 4),
              _BarBtn(key: const ValueKey('rec_stop'), small: true, icon: Icons.stop_rounded, label: s.t('rec_stop'), color: Colors.white, fill: const Duo(0xFFD92B2B, 0xFFD92B2B, 0xFFC62828), onTap: onStop),
            ],
          ]),
        ),
      ),
    );
  }
}

/// नीचे की पट्टी (v0.3.7, निदेशक): पहली पंक्ति "@username (या नाम) · ज़िला · oprep.in",
/// दूसरी "Powered by ALFA Academy" / promo: ALFA badge
class RecStrip extends StatelessWidget {
  const RecStrip({super.key, required this.mode, this.username = '', this.district = '', this.name = ''});
  final RecMode mode;
  final String username, district;

  /// "मेरा नाम दिखाएँ" चुना हो तो प्रोफ़ाइल का नाम ('' = @username)
  final String name;
  @override
  Widget build(BuildContext context) => Material(type: MaterialType.transparency, child: _strip());

  Widget _strip() {
    if (mode == RecMode.promo) {
      return Container(
        key: const ValueKey('rec_strip_promo'),
        height: recStripHeight(mode),
        color: const Duo(0xE60B0E14, 0xFFFFFDF6, 0xE6FFFFFF),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(gradient: const OpLinear(colors: [Duo(0xFFD99A1E, 0xFFD99A1E, 0xFF1457B8), Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8), Duo(0xFFFFE6A3, 0xFFFFE6A3, 0xFF1457B8)]), borderRadius: opRadius(6)),
            child: Text('OPrep', style: ts(13, w: FontWeight.w800, c: const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF), h: 1.1)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              alignment: Alignment.centerLeft,
              fit: BoxFit.scaleDown,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(alfaPowered, style: ts(12.5, w: FontWeight.w800, c: C.hi, h: 1.15)),
                Text(alfaEnquiry, style: ts(12.5, w: FontWeight.w800, c: C.goldLight, h: 1.15)),
              ]),
            ),
          ),
          Text('oprep.in', style: ts(13, w: FontWeight.w800, c: C.gold)),
        ]),
      );
    }
    final who = recIdentity(realName: name.trim().isNotEmpty, name: name, username: username);
    final parts = [if (who.isNotEmpty) who, if (district.isNotEmpty) district, 'oprep.in'];
    return Container(
      key: const ValueKey('rec_watermark'),
      height: recStripHeight(mode),
      decoration: const BoxDecoration(color: Duo(0xE60B0E14, 0xFFFFFDF6, 0xE6FFFFFF), border: Border(top: BorderSide(color: Duo(0x99F5C451, 0x99795707, 0x991457B8)))),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(parts.join(' · '), key: const ValueKey('rec_strip_line1'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, w: FontWeight.w800, c: C.goldLight, h: 1.15)),
        Text(alfaPowered, key: const ValueKey('rec_strip_powered'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11.5, w: FontWeight.w700, c: C.hi, h: 1.15)),
      ]),
    );
  }
}

// ============================================================ स्पर्श के घेरे

/// उँगली छूने/खींचने पर छोटा चमकता घेरा (ऊपर बनता है — इसलिए वीडियो में आता है)। [enabled] = false → कुछ नहीं।
class TouchRings extends StatefulWidget {
  const TouchRings({super.key, required this.enabled, required this.child});
  final bool enabled;
  final Widget child;
  @override
  State<TouchRings> createState() => TouchRingsState();
}

class TouchRingsState extends State<TouchRings> with SingleTickerProviderStateMixin {
  static const life = Duration(milliseconds: 520);
  final List<(Offset, Duration)> rings = [];
  late final Ticker _ticker = createTicker(_tick);
  Duration _now = Duration.zero;
  Duration _lastMove = Duration.zero;

  void _tick(Duration d) {
    _now = d;
    rings.removeWhere((r) => _now - r.$2 > life);
    if (rings.isEmpty) _ticker.stop();
    setState(() {});
  }

  void add(Offset p, {bool move = false}) {
    if (!widget.enabled) return;
    if (move && _now - _lastMove < const Duration(milliseconds: 45)) return;
    _lastMove = _now;
    if (!_ticker.isActive) {
      _now = Duration.zero;
      _lastMove = Duration.zero;
      _ticker.start();
    }
    rings.add((p, _now));
    if (rings.length > 24) rings.removeAt(0);
    setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (e) => add(e.localPosition),
        onPointerMove: (e) => add(e.localPosition, move: true),
        child: Stack(children: [
          widget.child,
          if (widget.enabled && rings.isNotEmpty)
            Positioned.fill(child: IgnorePointer(child: CustomPaint(key: const ValueKey('touch_rings'), painter: _RingPainter([...rings], _now)))),
        ]),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.rings, this.now);
  final List<(Offset, Duration)> rings;
  final Duration now;
  @override
  void paint(Canvas canvas, Size size) {
    for (final (p, at) in rings) {
      final k = ((now - at).inMilliseconds / TouchRingsState.life.inMilliseconds).clamp(0.0, 1.0);
      final r = 14 + 16 * k;
      final a = (1 - k);
      canvas.drawCircle(p, r, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = C.gold.withValues(alpha: .9 * a)
        ..maskFilter = Plain.on ? null : const MaskFilter.blur(BlurStyle.solid, 3));
      canvas.drawCircle(p, 9 * (1 - k * .5), Paint()..color = C.hi.withValues(alpha: .35 * a));
    }
  }

  @override
  bool shouldRepaint(_RingPainter o) => true;
}

/// intro का "बिहार पुलिस सिपाही · प्रश्न-बारिश"
String examGameLine(String examName, String game) => [examName, game].where((x) => x.isNotEmpty).join(' · ');

/// intro का "किशनगंज, बिहार"
String placeLine(S s, String district, String domicile) {
  final state = s.has('st_$domicile') ? s.t('st_$domicile') : '';
  return [district.trim(), state].where((x) => x.isNotEmpty).join(', ');
}
