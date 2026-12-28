// OPrep "गेम-रूप" साझा डिज़ाइन-सिस्टम (19 दिसं 2026, निदेशक का फ़ीडबैक; रिपोर्ट
// /mnt/project-files/oprep_redesign/रिपोर्ट_01_योजना.md §3)।
//
// नियम: कम शब्द · पतले कार्ड/बटन (40–44dp, छूने का क्षेत्र 44dp) · रंग = अर्थ
// (सुनहरा = सिक्के/रैंक/मुख्य बटन, लाल = ग़लती/ख़तरा, बैंगनी-गुलाबी = स्पेशल) ·
// तिरछे/कटे कोने · गति-बजट: हर स्क्रीन पर लगातार लूप केवल 1–2 चीज़ (सिक्के की चमक +
// सबसे ज़रूरी बटन); बाकी प्रभाव घटना पर। lite/कम-एनिमेशन में सब स्थिर (GfxScope.still)।
//
// हर स्क्रीन यही टुकड़े इस्तेमाल करे — अपना अलग रूप न बनाए।
import 'package:oprep_style/plain.dart';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue;
import 'package:oprep_style/oprep_style.dart';

export 'package:oprep_style/oprep_style.dart';

import '../../core/flavor.dart';
import 'fx.dart';

// रंग G, SlantBorder, ChamferShape अब साझा package oprep_style में (packages भी वही इस्तेमाल करते हैं)।

/// सुनहरी किनार वाला गेम-कार्ड (कटे कोने)। पतला: अंदर की जगह [pad]।
class GameCard extends StatelessWidget {
  const GameCard({super.key, required this.child, this.pad = const EdgeInsets.fromLTRB(10, 8, 10, 8), this.border = G.gold2, this.fill, this.cut = 10});
  final Widget child;
  final EdgeInsets pad;
  final Color border;
  final Gradient? fill;
  final double cut;
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: cut, side: Plain.on ? const BorderSide(color: Plain.line) : BorderSide(color: border, width: 1.5)),
        color: Plain.on ? Plain.white : null,
        gradient: Plain.on ? null : fill ?? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF151A33, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF0D1122, 0xFFFFFDF6, 0xFFFFFFFF)]),
        shadows: [OpGlow(color: border.withValues(alpha: .18), blurRadius: 12)],
      ),
      child: Padding(padding: pad, child: child),
    );
  }
}

/// light = लाइट थीम वाले पन्ने (भुगतान) का दूसरा बटन; [GameBtn.color] = किनार
enum GameBtnKind { gold, danger, dark, accent, light }

/// गेम-बटन: तिरछा, gradient, नीचे गहरा "होंठ" (3D), दबाने पर 2dp नीचे।
/// [loop] = लगातार चमक (स्क्रीन का सबसे ज़रूरी बटन ही) · [pulse] = हल्की धड़कन।
class GameBtn extends StatefulWidget {
  const GameBtn({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.kind = GameBtnKind.gold,
    this.color,
    this.height = 42,
    this.loop = false,
    this.pulse = false,
    this.fontSize = 14,
    this.trailing,
    this.expand = true,
    this.vivid = false,
    this.fixed = false,
  });

  /// भुगतान का पन्ना: दोनों थीम में वही पास हुआ सुनहरा रूप
  final bool fixed;

  /// 25 दिसं (निदेशक: बटनों की ऊँचाई और बीच की दूरी कम): दिखने में ज़्यादा से ज़्यादा 38 + 3 का होंठ, छूने की जगह 44।
  /// इसलिए लगातार बटनों के बीच अलग से 0–4 dp ही काफ़ी है।
  static const double maxHeight = 38, touch = 44;

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final GameBtnKind kind;

  /// बंद हो तब भी पूरा रंग (छूने पर कुछ नहीं होता)
  final bool vivid;

  /// kind = accent का रंग (या dark की किनार)
  final Color? color;
  final double height, fontSize;
  final bool loop, pulse, expand;
  final Widget? trailing;
  @override
  State<GameBtn> createState() => _GameBtnState();
}

class _GameBtnState extends State<GameBtn> with SingleTickerProviderStateMixin {
  bool _down = false;
  AnimationController? _p;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = GfxScope.still(context);
    if (widget.pulse && !still) {
      _p ??= AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
    } else {
      _p?.stop();
    }
  }

  @override
  void dispose() {
    _p?.dispose();
    super.dispose();
  }

  /// सादा रूप: भरा नीला/लाल/हरा, या सफ़ेद + किनारी; ढाल, 3D, चमक नहीं
  Widget _plain(BuildContext context) {
    final w = widget;
    final enabled = w.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: w.label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled || w.vivid ? 1 : .45,
        child: PlainTap(
          onTap: enabled
              ? () {
                  HapticFeedback.selectionClick();
                  w.onTap!();
                }
              : null,
          child: PlainBtnFace(
            label: w.label.replaceAll('▶', '').trim(),
            icon: w.icon,
            trailing: w.trailing,
            expand: w.expand,
            fontSize: w.fontSize,
            tone: switch (w.kind) {
              GameBtnKind.gold => PlainTone.blue,
              GameBtnKind.danger => PlainTone.red,
              GameBtnKind.accent => plainTone(w.color ?? G.blue),
              GameBtnKind.dark || GameBtnKind.light => PlainTone.line,
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    if (Plain.on && !w.fixed) return _plain(context);
    final enabled = w.onTap != null;
    late final List<Color> grad;
    late final Color fg, lip;
    Color? edge;
    switch (w.kind) {
      case GameBtnKind.gold:
        grad = G.fixGrad;
        fg = G.fixInk;
        lip = G.fixLip;
      case GameBtnKind.danger:
        grad = const [G.danger1, G.danger2];
        fg = Colors.white;
        lip = G.dangerLip;
      case GameBtnKind.accent:
        final c = w.color ?? G.blue;
        grad = [opShade(c, Colors.white, .12), c, opShade(c, Colors.black, .25)];
        fg = Colors.white;
        lip = opShade(c, Colors.black, .55);
      case GameBtnKind.dark:
        // लाइट: अपने रंग की हल्की ढाल और काले अक्षर (प्रगति पन्ने की पट्टियों जैसी)
        final tint = Duo.golden && w.color != null;
        grad = tint ? [G.deep(w.color!, .34), G.deep(w.color!, .60)] : const [Duo(0xFF222A4D, 0xFFF4EBD3, 0xFFF3F6FA), G.s2];
        fg = tint ? G.hi : const Duo(0xFFDFE5FF, 0xFF3A425E, 0xFF56657A);
        lip = const Duo(0xFF0B0F22, 0xFFCDBF95, 0xFFD5DCE6);
        edge = w.color ?? const Duo(0xFF3A4677, 0xFFCDBF95, 0xFFD5DCE6);
      case GameBtnKind.light: // केवल भुगतान का पन्ना
        grad = const [Colors.white, Color(0xFFF4EBD3)]; // plain-ok
        fg = const Color(0xFF14192E); // plain-ok
        lip = const Color(0xFFBFAF80); // plain-ok
        edge = w.color ?? const Color(0xFFCDBF95); // plain-ok
    }
    final shape = SlantBorder(slant: 9, fixed: w.fixed, side: edge == null ? BorderSide.none : BorderSide(color: edge, width: 1.2));
    final lipH = _down ? 1.0 : 3.0;
    Widget body = Container(
      height: math.min(w.height, GameBtn.maxHeight),
      decoration: ShapeDecoration(
        shape: shape,
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: grad), // plain-ok
        shadows: [BoxShadow(color: lip, offset: Offset(0, lipH), blurRadius: 0)], // plain-ok
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        mainAxisSize: w.expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (w.icon != null) ...[Icon(w.icon, size: w.fontSize + 3, color: fg), const SizedBox(width: 6)],
          Flexible(
            child: GoLabel(w.label,
                style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: w.fontSize, color: fg, height: 1.1,
                    shadows: w.kind == GameBtnKind.gold || w.kind == GameBtnKind.light ? null : const [OpTextGlow(color: Duo(0x66000000, 0x00000000), offset: Offset(0, 1), blurRadius: 2)])),
          ),
          if (w.trailing != null) ...[const SizedBox(width: 6), w.trailing!],
        ],
      ),
    );
    if (w.loop) body = ShimmerSweep(period: const Duration(milliseconds: 2600), strength: .45, shape: shape, child: body);
    if (_p != null && w.pulse) {
      body = RepaintBoundary(child: AnimatedBuilder(
        animation: _p!,
        builder: (_, c) => DecoratedBox(
          decoration: ShapeDecoration(shape: shape, shadows: [OpGlow(color: grad[1].withValues(alpha: .25 + .45 * _p!.value), blurRadius: 6 + 12 * _p!.value)]),
          child: c,
        ),
        child: RepaintBoundary(child: body),
      ));
    }
    return Semantics(
      button: true,
      enabled: enabled,
      label: w.label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled || w.vivid ? 1 : .45,
        child: OpGesture(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: () => setState(() => _down = false),
          onTapUp: enabled ? (_) => setState(() => _down = false) : null,
          onTap: enabled
              ? () {
                  HapticFeedback.selectionClick();
                  w.onTap!();
                }
              : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: GameBtn.touch),
            child: Center(
              heightFactor: 1,
              child: AnimatedSlide(offset: Offset(0, _down ? .05 : 0), duration: const Duration(milliseconds: 80), child: body),
            ),
          ),
        ),
      ),
    );
  }
}

/// तिरछी 3D रंगीन पट्टी (मिशन, सूची, मेनू)। बाएँ मोटी रंगीन किनार, नीचे भरती प्रगति-बार।
class GameStrip extends StatelessWidget {
  const GameStrip({
    super.key,
    required this.color,
    required this.title,
    this.sub,
    this.lead,
    this.trailing,
    this.progress,
    this.done = false,
    this.onTap,
    this.height = 42,
    // 25 दिसं: झुकाव से दायाँ किनारा डिब्बों की सीध से अंदर रह जाता था — अब डिफ़ॉल्ट सीधा
    this.tilt = false,
    this.titleLines = 1,
  });
  final Color color;
  final String title;

  /// समीक्षा 12 🟠5: लंबा शीर्षक "…" से न कटे — 2 पर शीर्षक दूसरी पंक्ति में जाता है और पट्टी
  /// [height] से ज़रूरत भर ही ऊँची होती है (छोटे शीर्षक पर ऊँचाई वही)
  final int titleLines;
  final String? sub;

  /// बाएँ (क्रम-संख्या/आइकन)
  final Widget? lead;
  final Widget? trailing;

  /// 0–1, null = बार नहीं
  final double? progress;
  final bool done, tilt;
  final VoidCallback? onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final k = Plain.on ? Plain.snap(color) : color;
    final scale = MediaQuery.textScalerOf(context).scale;
    // दो पंक्तियाँ बड़े अक्षर में भी पट्टी के भीतर रहें
    final need = sub == null || titleLines > 1 ? 0.0 : scale(14) * 1.1 + scale(11.5) * 1.15 + (Plain.on && progress == null ? 2 : 6);
    final height = math.max(need, Plain.on ? math.min(this.height, sub == null ? 34.0 : (scale(10) > 11 ? 48.0 : 40.0)) : this.height);
    final content = Row(children: [
      if (lead != null) ...[lead!, const SizedBox(width: 8)],
      Expanded(
        child: Column(mainAxisSize: titleLines > 1 ? MainAxisSize.min : MainAxisSize.max, mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, maxLines: titleLines, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: G.hi, height: 1.1)),
          if (sub != null)
            Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w600, fontSize: 11.5, color: Plain.on ? Plain.muted : G.lift(k, .25), height: 1.15)),
        ]),
      ),
      if (trailing != null) ...[const SizedBox(width: 6), trailing!],
    ]);
    final multi = titleLines > 1;
    Widget strip = Container(
      height: multi ? null : height,
      constraints: multi ? BoxConstraints(minHeight: height) : null,
      decoration: ShapeDecoration(
        shape: Plain.on ? const SlantBorder(side: BorderSide(color: Plain.line)) : const SlantBorder(slant: 10, both: false),
        color: Plain.on ? Plain.white : null,
        gradient: Plain.on ? null : OpLinear(colors: [G.deep(k, .55), const Duo(0xFF121730, 0xFFFFFDF6, 0xFFFFFFFF)], stops: const [0, .55]),
      ),
      child: Stack(fit: StackFit.passthrough, children: [
        Positioned(left: 0, top: 0, bottom: 0, child: Plain.on ? Container(width: 3, decoration: BoxDecoration(color: done ? Plain.green : k, borderRadius: const BorderRadius.horizontal(left: Radius.circular(Plain.corner)))) : Container(width: 5, color: k)),
        if (multi)
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Center(heightFactor: 1, child: Padding(padding: const EdgeInsets.fromLTRB(13, 4, 14, 7), child: content)),
          )
        else
          Padding(padding: EdgeInsets.fromLTRB(13, 0, 14, Plain.on && progress == null ? 0 : 4), child: content),
        if (progress != null)
          Positioned(
            left: 5,
            right: 14,
            bottom: 3,
            child: ClipRect(
              child: Container(
                height: 3,
                color: G.hi.withValues(alpha: .10),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: progress!.clamp(0, 1).toDouble(),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: OpLinear(colors: ProgressHue.gradient(progress!)),
                      boxShadow: [OpGlow(color: ProgressHue.at(progress!), blurRadius: 5)],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
    if (done) strip = Opacity(opacity: .6, child: strip);
    if (tilt && !Plain.on) {
      // हल्का 3D झुकाव: दायाँ हिस्सा थोड़ा पीछे
      strip = Transform(alignment: Alignment.centerLeft, transform: Matrix4.identity()..setEntry(3, 2, .0012)..rotateY(-.10), child: strip);
    }
    if (onTap == null) return strip;
    return Semantics(
      button: true,
      label: sub == null ? title : '$title, $sub',
      child: OpGesture(behavior: HitTestBehavior.opaque, onTap: onTap, child: strip),
    );
  }
}

/// पट्टी के दाएँ "चलो ▶" / "✓" छोटा बटन
class StripGo extends StatelessWidget {
  const StripGo({super.key, required this.color, this.label, this.done = false});
  final Color color;
  final String? label;
  final bool done;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: ShapeDecoration(shape: const SlantBorder(slant: 5), color: Plain.on ? (done ? Plain.green : Plain.snap(color)) : color),
        child: done
            ? const Icon(Icons.check_rounded, size: 15, color: Duo(0xFF06101F, 0xFFFFFFFF))
            : GoLabel(label ?? '', style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 11.5, color: Duo(0xFF06101F, 0xFFFFFFFF), height: 1.2)),
      );
}

/// "चलो ▶" जैसा पाठ, जिसमें तीर आइकन से बनता है। ▶ अक्षर कई फ़ोन पर नीले डिब्बे वाला इमोजी बन जाता था।
/// [text] के आगे/पीछे का ▶ हटाकर आइकन लगता है; ख़ाली पाठ = केवल तीर।
class GoLabel extends StatelessWidget {
  const GoLabel(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;
  @override
  Widget build(BuildContext context) {
    final t = text.replaceAll('▶', '').trim();
    final icon = Icon(Icons.play_arrow_rounded, size: (style.fontSize ?? 12) + 3.5, color: style.color);
    if (t.isEmpty) return icon;
    final label = FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1, style: style)); // बड़े अक्षर: छोटा हो, कटे नहीं
    if (!text.contains('▶')) return label;
    return Row(mainAxisSize: MainAxisSize.min, children: [Flexible(child: label), icon]);
  }
}

/// बटन का नाम: एक पंक्ति में आए तो एक, नहीं तो बीच के पास वाले शब्द से दो पंक्ति;
/// फिर भी न समाए (320 dp + बड़े अक्षर) तो थोड़ा छोटा — "…" से कभी नहीं कटता।
class FitTwoLines extends StatelessWidget {
  const FitTwoLines(this.text, {super.key, required this.style, this.center = false, this.always = false});
  final String text;
  final TextStyle style;
  final bool center;

  /// नाम में दो शब्द हों तो हमेशा दो पंक्ति। IntrinsicHeight के भीतर यही चाहिए (वहाँ LayoutBuilder नहीं चलता)।
  final bool always;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    double width(String t) {
      final tp = TextPainter(text: TextSpan(text: t, style: style), textDirection: TextDirection.ltr, textScaler: scaler, maxLines: 1)..layout();
      final w = tp.width;
      tp.dispose();
      return w;
    }

    Widget fit(double maxWidth) {
      var shown = text;
      final words = text.split(' ');
      if (words.length > 1 && width(text) > maxWidth) {
        var best = double.infinity;
        for (var i = 1; i < words.length; i++) {
          final a = words.take(i).join(' '), b = words.skip(i).join(' ');
          final w = math.max(width(a), width(b));
          if (w < best) {
            best = w;
            shown = '$a\n$b';
          }
        }
      }
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: center ? Alignment.center : Alignment.centerLeft,
        child: Text(shown, maxLines: 2, textAlign: center ? TextAlign.center : TextAlign.start, style: style),
      );
    }

    return always ? fit(0) : LayoutBuilder(builder: (context, box) => fit(box.maxWidth));
  }
}

/// गोल सुनहरा सिक्का (चमकदार)
class GoldCoin extends StatelessWidget {
  const GoldCoin({super.key, this.size = 20, this.onFill});
  final double size;

  /// सफ़ेद थीम में भरी पट्टी (इसी रंग) पर रखा सिक्का: सफ़ेद गोला, पट्टी के रंग का निशान
  final Color? onFill;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle, // oval-ok: सिक्का
          color: Plain.on ? (onFill == null ? Plain.blue : Plain.white) : null,
          gradient: Plain.on ? null : const OpRadial(center: Alignment(-.3, -.4), colors: [Duo(0xFFFFF6C2, 0xFFFFF6C2, 0xFFFFFFFF), G.goldB, Duo(0xFFA35A00, 0xFFA35A00, 0xFF1457B8)], stops: [0, .45, 1]),
          boxShadow: [OpGlow(color: G.gold2.withValues(alpha: .8), blurRadius: size * .4)],
        ),
        alignment: Alignment.center,
        // Play में तारा: जाँचने वाला खेल के सिक्के को असली रुपया न समझे (सिक्का केवल पढ़ाई से मिलता है, बिकता नहीं)
        child: Flavor.isDirect
            ? Text('₹', style: TextStyle(fontSize: size * .52, fontWeight: FontWeight.w900, color: _ink, height: 1))
            : Icon(Icons.star_rounded, size: size * .66, color: _ink),
      );

  Color? get _ink => Plain.on && onFill != null ? onFill : const Duo(0xFF6B3A00, 0xFF6B3A00, 0xFFFFFFFF);
}

/// सिक्कों की सुनहरी पट्टी — हमेशा लगातार चमक-लूप (गति-बजट की पहली चीज़)।
class CoinShine extends StatelessWidget {
  const CoinShine({super.key, required this.text, this.onTap, this.big = false, this.border = G.gold2});
  final String text;
  final VoidCallback? onTap;
  final bool big;
  final Color border;
  @override
  Widget build(BuildContext context) {
    final h = big ? 32.0 : 28.0;
    final shape = SlantBorder(slant: 7, side: BorderSide(color: border, width: 1.5));
    Widget chip = Container(
      height: h,
      padding: const EdgeInsets.fromLTRB(5, 0, 11, 0),
      decoration: ShapeDecoration(shape: shape, gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF3A2A00, 0xFFFFFDF6, 0xFFFFFFFF), Duo(0xFF1D1500, 0xFFFBF0D2, 0xFFF3F6FA)])),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        GoldCoin(size: h - 9),
        const SizedBox(width: 5),
        Text(text, style: TextStyle(fontFamily: 'SpaceGrotesk', fontFamilyFallback: const ['Mukta', 'OPrepSymbols'], fontWeight: FontWeight.w700, fontSize: big ? 16 : 14, color: G.gold1, height: 1)),
      ]),
    );
    chip = ShimmerSweep(period: const Duration(milliseconds: 2400), strength: .55, shape: shape, child: chip);
    if (onTap == null) return chip;
    return Semantics(
      button: true,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(constraints: BoxConstraints(minHeight: Plain.h(44)), child: Center(widthFactor: 1, child: chip)),
      ),
    );
  }
}

/// छोटा तिरछा सुनहरा टैग (ID, लेवल, "इस हफ़्ते")
class GoldTag extends StatelessWidget {
  const GoldTag(this.text, {super.key, this.size = 11, this.colors = const [G.goldA, G.goldB]});
  final String text;
  final double size;
  final List<Color> colors;
  @override
  Widget build(BuildContext context) => Plain.on
      ? Text(text, maxLines: 1, style: TextStyle(fontFamily: 'SpaceGrotesk', fontFamilyFallback: const ['Mukta', 'OPrepSymbols'], fontWeight: FontWeight.w600, fontSize: size + .5, color: Plain.muted, height: 1.25))
      : Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
        decoration: ShapeDecoration(shape: const SlantBorder(slant: 5), gradient: OpLinear(colors: colors)),
        child: Text(text, maxLines: 1, style: TextStyle(fontFamily: 'SpaceGrotesk', fontFamilyFallback: const ['Mukta', 'OPrepSymbols'], fontWeight: FontWeight.w700, fontSize: size, color: colors.first.computeLuminance() + colors.last.computeLuminance() > .5 ? G.onGold : Colors.white, height: 1.25)),
      );
}

/// चमकती सुनहरी विभाजक-रेखा
class GoldDivider extends StatelessWidget {
  const GoldDivider({super.key, this.margin = const EdgeInsets.symmetric(vertical: 8, horizontal: 4)});
  final EdgeInsets margin;
  @override
  Widget build(BuildContext context) => Plain.on
      ? Padding(padding: margin, child: const SizedBox(height: 1, child: ColoredBox(color: Plain.line)))
      : Padding(
        padding: margin,
        child: Container(
          height: 2,
          decoration: BoxDecoration(
            gradient: OpLinear(colors: [G.gold2.withValues(alpha: 0), G.goldB, G.goldA, G.goldB, G.gold2.withValues(alpha: 0)]),
            boxShadow: [OpGlow(color: G.gold2.withValues(alpha: .6), blurRadius: 6)],
          ),
        ),
      );
}

/// चमकता "☰ मेनू" बटन (हर स्क्रीन पर एक जैसा) — सादा तीन-लाइन नहीं।
class MenuGlowButton extends StatelessWidget {
  const MenuGlowButton({super.key, required this.onTap, this.label, this.badge = false});
  final VoidCallback onTap;

  /// null = केवल आइकन (तंग जगह)
  final String? label;
  final bool badge;
  @override
  Widget build(BuildContext context) {
    const shape = SlantBorder(slant: 6);
    Widget b = Container(
      height: 32,
      padding: EdgeInsets.symmetric(horizontal: label == null ? 8 : 9),
      decoration: ShapeDecoration(shape: shape, gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad), shadows: [
        OpGlow(color: G.gold2.withValues(alpha: .55), blurRadius: 10),
        const OpGlow(color: G.goldLip, offset: Offset(0, 2.5)),
      ]),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.menu_rounded, size: 19, color: G.onGold),
        if (label != null) ...[
          const SizedBox(width: 3),
          Text(label!, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12.5, color: G.onGold, height: 1)),
        ],
      ]),
    );
    if (Plain.on) b = const SizedBox(width: 34, height: 32, child: Icon(Icons.menu_rounded, size: 24, color: Plain.ink));
    b = ShimmerSweep(period: const Duration(milliseconds: 5000), strength: .5, shape: shape, child: b);
    return Semantics(
      button: true,
      label: label ?? 'menu',
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(
          height: Plain.h(48),
          child: Center(
            widthFactor: 1,
            child: Stack(clipBehavior: Clip.none, children: [
              b,
              if (badge)
                Positioned(right: -2, top: -3, child: Container(width: 9, height: 9, decoration: BoxDecoration(color: G.red, shape: BoxShape.circle, border: Border.all(color: G.bg, width: 1.5)))), // oval-ok: सूचना-बिंदु
            ]),
          ),
        ),
      ),
    );
  }
}

/// गेम-शीर्षक (मोटा, सफ़ेद→सुनहरा), पूरा बाएँ
class GameTitle extends StatelessWidget {
  const GameTitle(this.text, {super.key, this.size = 21, this.icon});
  final String text;
  final double size;
  final String? icon;
  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) => OpLinear(colors: [Plain.title(G.hi.pg), Plain.title(G.gold1.pg)]).createShader(r),
        child: Text(icon == null ? text : '$icon $text',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: size, color: G.hi.pg, height: 1.15, letterSpacing: .3)),
      );
}

/// STEP 1 / STEP 2 छोटा तिरछा बिल्ला + शीर्षक (+ हल्की उप-पंक्ति)
class StepHead extends StatelessWidget {
  const StepHead({super.key, required this.step, required this.title, this.hint});
  final String step, title;
  final String? hint;
  @override
  Widget build(BuildContext context) => Padding(
        padding: Plain.on ? const EdgeInsets.only(top: 5, bottom: 2) : const EdgeInsets.only(top: 8, bottom: 5),
        child: Row(children: [
          GoldTag(step, size: 10.5),
          const SizedBox(width: 7),
          Flexible(flex: 2, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(title, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: Plain.title(G.hi), height: 1.1)))),
          if (hint != null && MediaQuery.sizeOf(context).width >= 350) ...[
            const SizedBox(width: 6),
            Flexible(child: Text(hint!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontSize: 11.5, color: G.muted, height: 1.1))),
          ],
        ]),
      );
}
