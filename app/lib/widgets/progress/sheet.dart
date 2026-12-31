// प्रोग्रेस रिपोर्ट — गेम की "प्लेयर-स्टैट्स / कैरेक्टर-शीट" के टुकड़े (निदेशक, दूसरा फ़ीडबैक भाग 2):
//  • [PgSection]  साइड पैनल जैसी ढहने वाली (collapsible) रंगीन तिरछी पट्टी + अंदर की सामग्री
//  • [StatRow]    टेबल की एक पंक्ति: तिरछी 3D चमकती क्षैतिज पट्टी — बायाँ कॉलम नाम, दायाँ मान (गिनती चढ़ती)
//  • [PgIntro]    खुलते ही क्रमवार उभरना (ऊपर से नीचे, एक के बाद एक)
// गति-बजट: पीछे का aurora (एक) + पट्टियों पर एक धीमी चमक-लहर (साझा FxClock, एक ही ticker)। lite/reduce/still में सब स्थिर।
import 'dart:math' as math;

import 'package:oprep_style/plain.dart';
import 'package:oprep_style/oprep_style.dart' show DropArrow;
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue;
import 'package:oprep_style/oprep_style.dart' show G, SlantBorder;

import '../../core/theme.dart';
import '../gfx/game.dart' show GoldCoin;
import '../fx/fx.dart';
import '../fx/reveal.dart';

/// चमकदार छोटा आइकन-टाइल (साइड पैनल जैसा), हल्के कटे कोने — गोल नहीं
class PgGloss extends StatelessWidget {
  const PgGloss(this.icon, this.color, {super.key, this.size = 26});
  final IconData icon;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Plain.on
      ? SizedBox(width: size, height: size, child: Icon(icon, size: size * .76, color: Plain.snap(color)))
      : Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: opRadius(size * .24),
          gradient: OpLinear(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [opShade(color, Colors.white, .35), color, opShade(color, Colors.black, .35)],
            stops: const [0, .5, 1],
          ),
          border: Border.all(color: C.hi.withValues(alpha: .25), width: .8),
        ),
        child: Center(child: Icon(icon, size: size * .67, color: Colors.white, shadows: const [OpTextGlow(color: Duo(0x66000000, 0x00000000), blurRadius: 2, offset: Offset(0, 1))])),
      );
}

/// ढहने वाला खंड: 34 dp की रंगीन तिरछी पट्टी (40 dp छूने का क्षेत्र) — चमकदार आइकन · शीर्षक · (बंद हो तो) छोटा सार-मान · ▾।
/// खुली/बंद हालत पन्ना ख़ुद रखता है ([open] + [onToggle]) — याद नहीं रखी जाती (हर visit पर डिफ़ॉल्ट)।
class PgSection extends StatelessWidget {
  const PgSection({
    super.key,
    required this.id,
    required this.icon,
    required this.title,
    required this.color,
    required this.open,
    required this.onToggle,
    required this.child,
    this.titleColor = G.gold1,
    this.summary,
    this.summaryColor,
  });
  final String id, title;
  final IconData icon;
  final Color color;

  /// शीर्षक का रंग — सुनहरा (कमज़ोर टॉपिक में लाल)
  final Color titleColor;
  final bool open;
  final VoidCallback onToggle;

  /// बंद पट्टी के दाएँ एक छोटा मान (जैसे "8 घं 0 मि") — खोले बिना झलक
  final String? summary;
  final Color? summaryColor;
  final Widget child;

  static double get bandHeight => Plain.on ? 32 : 34;

  @override
  Widget build(BuildContext context) {
    final c = color;
    final lite = FxScope.lite(context);
    final bad = Plain.snap(c) == Plain.red; // सफ़ेद: ग़लतियों वाला खंड लाल, बाकी शीर्षक हरे
    const shape = SlantBorder(slant: 10, both: false);
    final band = Container(
      key: ValueKey('pg_band_$id'),
      height: bandHeight,
      padding: const EdgeInsets.fromLTRB(8, 0, 16, 0),
      decoration: Plain.on
          ? BoxDecoration(color: bad ? Plain.redTint : Plain.greenTint, border: Border(left: BorderSide(color: Plain.title(c, bad: bad), width: 3)))
          : ShapeDecoration(
        shape: shape,
        gradient: OpLinear(colors: [opShade(c, Colors.white, Duo.golden ? .34 : .06), G.deep(c, .5), G.deep(c, .28)], stops: const [0, .62, 1]),
        shadows: lite ? null : [OpGlow(color: c.withValues(alpha: .32), blurRadius: 10, spreadRadius: -3)],
      ),
      child: Row(children: [
        PgGloss(icon, c, size: 24),
        const SizedBox(width: 9),
        Expanded(
          child: Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Mukta', fontSize: 13.5, fontWeight: FontWeight.w800, color: Plain.on ? (bad ? Plain.redInk : Plain.greenInk) : (Duo.golden && titleColor == G.gold1 ? G.hi : titleColor), height: 1.1, shadows: const [OpTextGlow(color: Duo(0x99000000, 0x00000000), blurRadius: 3, offset: Offset(0, 1))])),
        ),
        if (summary != null && !open) ...[
          const SizedBox(width: 6),
          Flexible(
            flex: 0,
            child: Container(
              key: ValueKey('pg_sum_$id'),
              height: 21,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              alignment: Alignment.center,
              decoration: ShapeDecoration(shape: const SlantBorder(slant: 5), color: const Duo(0x59000000, 0xCCFFFDF6, 0xCCFFFFFF)),
              child: Text(summary!, maxLines: 1, style: numStyle(12.5, color: summaryColor ?? C.hi)),
            ),
          ),
        ],
        const SizedBox(width: 4),
        AnimatedRotation(
          turns: open ? 0 : -.25,
          duration: const Duration(milliseconds: 200),
          child: DropArrow(icon: Icons.expand_more_rounded, color: C.hi, size: 22),
        ),
      ]),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 1),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          header: true,
          button: true,
          expanded: open,
          label: title,
          excludeSemantics: true,
          child: OpGesture(
            key: ValueKey('pg_sec_$id'),
            behavior: HitTestBehavior.opaque,
            onTap: onToggle,
            child: SizedBox(height: Plain.h(40), child: Center(child: band)),
          ),
        ),
        _body(context),
      ]),
    );
  }
}

extension on PgSection {
  Widget _body(BuildContext context) {
    final body = open
        ? Padding(key: ValueKey('pg_body_$id'), padding: EdgeInsets.symmetric(vertical: Plain.on ? 2 : 4), child: child)
        : const SizedBox(width: double.infinity);
    // reduce-motion: AnimatedSize नहीं (शून्य अवधि वाला AnimatedSize layout के भीतर ख़ुद को बदलता है) — सीधे खुला/बंद
    if (FxScope.reduce(context)) return body;
    return ClipRect(
      child: AnimatedSize(duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic, alignment: Alignment.topCenter, child: body),
    );
  }
}

/// टेबल की पंक्ति — तिरछी 3D चमकती पट्टी (एक ठोस रंग, गहरी पृष्ठभूमि पर हल्का पाठ):
/// बाएँ चमकदार आइकन + नाम · खड़ी रेखा · दाएँ बड़ा मान (0 से गिनती चढ़ती)। [progress] = नीचे ProgressHue रेखा।
class StatRow extends StatelessWidget {
  const StatRow({
    super.key,
    required this.id,
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.format,
    this.progress,
    this.valueColor,
    this.onTap,
    this.index = 0,
    this.height = 34,
    this.open,
    this.coin = false,
  });

  /// मान सिक्कों में है: आइकन और मान, दोनों के साथ ऐप वाला सुनहरा सिक्का (निदेशक, 27 दिसं)
  final bool coin;

  /// अपनी जगह पर खुलने वाली पट्टी: दाएँ तीर (null = तीर नहीं)
  final bool? open;
  final String id;
  final IconData icon;
  final Color color;
  final String label;

  /// गिनती का अंतिम मान ([format] उसे पाठ बनाता है — "1 घं 30 मि", "18 · 67%")
  final double value;
  final String Function(double v) format;
  final double? progress;
  final Color? valueColor;
  final VoidCallback? onTap;

  /// क्रम (गिनती की देरी और चमक-लहर का अंतर)
  final int index;
  final double height;

  @override
  Widget build(BuildContext context) {
    final lite = FxScope.lite(context);
    final p = progress?.clamp(0.0, 1.0).toDouble();
    const shape = SlantBorder(slant: 10);
    final body = Container(
      height: Plain.on ? math.min(height, 32) : height,
      decoration: Plain.on
          ? const ShapeDecoration(color: Plain.white, shape: SlantBorder(side: BorderSide(color: Plain.line)))
          : ShapeDecoration(
        shape: shape,
        // 3D: ऊपर हल्का, नीचे गहरा (एक ही रंग का)
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(color, .62), G.deep(color, .40), G.deep(color, .30)], stops: const [0, .55, 1]),
        shadows: lite
            ? null
            : [OpGlow(color: color.withValues(alpha: .30), blurRadius: 9, spreadRadius: -2), const OpGlow(color: Color(0x88000000), offset: Offset(0, 2), blurRadius: 2)],
      ),
      child: Stack(children: [
        // ऊपर की चमकती किनार (bevel)
        if (!Plain.on) Positioned(left: 10, right: 10, top: 1, child: Container(height: 1.2, color: C.hi.withValues(alpha: .28))),
        Positioned.fill(child: _Sheen(index: index)),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
          child: Row(children: [
            PgGloss(icon, color, size: 21),
            const SizedBox(width: 8),
            Expanded(
              flex: 11,
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Mukta', fontSize: 13.5, fontWeight: FontWeight.w800, color: C.hi, height: 1.1)),
            ),
            Container(width: 1.2, height: height - 14, margin: const EdgeInsets.symmetric(horizontal: 8), color: Plain.on ? Plain.line : C.hi.withValues(alpha: .22)),
            Expanded(
              flex: 9,
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (coin) const Padding(padding: EdgeInsets.only(right: 5), child: GoldCoin(size: 16)),
                    CountUp(
                      key: ValueKey('pg_val_$id'),
                      id: 'row_$id',
                      value: value,
                      format: format,
                      delay: Duration(milliseconds: 120 + 90 * index),
                      duration: const Duration(milliseconds: 850),
                      style: numStyle(13.5, color: valueColor ?? C.hi),
                    ),
                  ]),
                ),
              ),
            ),
            if (open != null) ...[
              const SizedBox(width: 4),
              AnimatedRotation(turns: open! ? 0 : -.25, duration: const Duration(milliseconds: 200), child: DropArrow(icon: Icons.expand_more_rounded, color: C.hi, size: 20)),
            ],
          ]),
        ),
        if (p != null)
          Positioned(
            left: 12,
            right: 14,
            bottom: 3,
            child: Container(
              height: 3,
              color: const Duo(0x59000000, 0xCCFFFDF6, 0xFFE6EEFA),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: p,
                heightFactor: 1,
                child: DecoratedBox(decoration: BoxDecoration(gradient: OpLinear(colors: ProgressHue.gradient(p)))),
              ),
            ),
          ),
      ]),
    );
    return Semantics(
      button: onTap != null,
      expanded: open,
      label: '$label: ${format(value)}',
      excludeSemantics: true,
      child: OpGesture(behavior: HitTestBehavior.opaque, onTap: onTap, child: Padding(padding: EdgeInsets.symmetric(vertical: Plain.on ? 2 : 3), child: body)), // दिखने में 34, छूने में 40
    );
  }
}

/// पट्टी पर तिरछी चमक की धीमी लहर (हर पंक्ति थोड़ी देर से) — साझा FxClock; lite/reduce में कुछ नहीं
class _Sheen extends StatelessWidget {
  const _Sheen({required this.index});
  final int index;
  static const period = 4.2;
  @override
  Widget build(BuildContext context) => ClockBuilder<int>(
        still: -1,
        select: (t) {
          final x = ((t - index * .16) % period) / period; // 0..1
          return x < .38 ? (x / .38 * 30).floor() : -1; // 30 क़दम, बाक़ी समय कोई काम नहीं
        },
        builder: (context, k) {
          if (k < 0) return const SizedBox.shrink();
          final pos = -0.3 + 1.6 * k / 30;
          return IgnorePointer(
            child: ClipPath(
              clipper: const ShapeBorderClipper(shape: SlantBorder(slant: 10)),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: OpLinear(
                    begin: const Alignment(-1, -.6),
                    end: const Alignment(1, .6),
                    colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: .16), Colors.white.withValues(alpha: 0)],
                    stops: [(pos - .12).clamp(0.0, 1.0), pos.clamp(0.0, 1.0), (pos + .12).clamp(0.0, 1.0)],
                  ),
                ),
              ),
            ),
          );
        },
      );
}

/// पंक्तियों की टेबल (बीच की जगह पंक्तियों के छूने के हिस्से में ही है)
class StatTable extends StatelessWidget {
  const StatTable({super.key, required this.rows, this.gap = 0});
  final List<Widget> rows;
  final double gap;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final (i, r) in rows.indexed) ...[if (i > 0) SizedBox(height: gap), r],
      ]);
}

/// छोटा आँकड़ा-खाना (ग्राफ़ के नीचे): तिरछा, रंगीन किनार, बड़ा मान + छोटा नाम
class StatCell extends StatelessWidget {
  const StatCell({super.key, required this.value, required this.label, this.color = PX.violet, this.coin = false});
  final String value, label;

  /// मान सिक्कों में: साथ में सुनहरा सिक्का
  final bool coin;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        height: 38 * (MediaQuery.textScalerOf(context).scale(10) / 10).clamp(1.0, 1.4), // बड़े अक्षर: खाना भी ऊँचा
        padding: const EdgeInsets.fromLTRB(9, 3, 7, 3),
        decoration: ShapeDecoration(
          shape: SlantBorder(slant: 7, side: BorderSide(color: color.withValues(alpha: .55))),
          gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(color, .45), G.deep(color, .22)]),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (coin) const Padding(padding: EdgeInsets.only(right: 4), child: GoldCoin(size: 13)),
            Text(value, maxLines: 1, style: numStyle(13, color: G.lift(color, .35))),
          ])),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(label, maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontSize: 10.5, fontWeight: FontWeight.w700, color: C.hi, height: 1.1)),
          ),
        ]),
      );
}

/// कोशिकाओं की पंक्ति (बराबर चौड़ाई)
class StatCells extends StatelessWidget {
  const StatCells({super.key, required this.cells, this.gap = 6});
  final List<Widget> cells;
  final double gap;
  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, c) in cells.indexed) ...[if (i > 0) SizedBox(width: gap), Expanded(child: c)],
      ]);
}

/// क्रमवार उभरना: [index] के हिसाब से देर से, नीचे से हल्का ऊपर सरकते हुए दिखे। reduce/बिना RevealScope = सीधे दिखे।
class PgIntro extends StatelessWidget {
  const PgIntro({super.key, required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) => Reveal(
        id: 'intro_$index',
        value: 1,
        delay: Duration(milliseconds: 70 * index),
        duration: const Duration(milliseconds: 380),
        builder: (context, p, from, to) {
          // ढाँचा हमेशा एक जैसा (अंदर की पट्टियों की हालत न खोए)
          final e = Curves.easeOutCubic.transform(p.clamp(0.0, 1.0));
          return Opacity(opacity: e, child: Transform.translate(offset: Offset(0, 14 * (1 - e)), child: child));
        },
      );
}
