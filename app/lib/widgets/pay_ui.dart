// भुगतान पन्नों की लाइट थीम (निदेशक, 25 दिसं 2026: रसीद वाला रूप पसंद आया, "इसी थीम में ये सारे पेज"; PRO प्लान और AI टीचर
// अलग-अलग बॉर्डर वाले बॉक्स, हेडिंग पूरी चौड़ाई की पट्टी में बीच में)। रंग = अर्थ: सुनहरा PRO, नीला-हरा AI टीचर, गहरा नीला बाकी।
// हर पाठ-रंग का कंट्रास्ट काग़ज़ पर ≥ 4.5।
import 'package:oprep_style/plain.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import 'gfx/game.dart';

class PayInk {
  PayInk._();
  static const bg = Duo(0xFFF3ECDA, 0xFFFFFFFF), paper = Duo(0xFFFFFDF6, 0xFFFFFFFF), pick = Duo(0xFFFFEFBF, 0xFF1457B8);
  static const ink = Duo(0xFF14192E, 0xFF17212F), soft = Duo(0xFF555E7A, 0xFF56657A), line = Duo(0xFFCDBF95, 0xFF1457B8), rule = Duo(0xFFE3D6B0, 0xFF1457B8);
  static const gold = Duo(0xFFB57A0A, 0xFF1457B8), goldInk = Duo(0xFF875800, 0xFF1457B8);
  static const green = Duo(0xFF14753B, 0xFF0F7036), red = Duo(0xFFB3261E, 0xFFC02020), amber = Duo(0xFF8F5600, 0xFF1457B8), teal = Duo(0xFF0A6C80, 0xFF1457B8), navy = Duo(0xFF26315F, 0xFF1457B8);

  /// लाइट पन्ने पर ऊपर की घड़ी/बैटरी गहरे रंग में
  static const overlay = SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.dark, statusBarBrightness: Brightness.light);
}

TextStyle payText(double size, {Color color = PayInk.ink, FontWeight w = FontWeight.w700, double h = 1.25}) =>
    TextStyle(fontFamily: 'Mukta', fontFamilyFallback: const ['SpaceGrotesk', 'OPrepSymbols'], fontSize: size, fontWeight: w, color: color, height: h);
TextStyle payNum(double size, {Color color = PayInk.ink}) => TextStyle(fontFamily: 'SpaceGrotesk', fontSize: size, fontWeight: FontWeight.w700, color: color, height: 1.05);

enum PayBand { gold, teal, navy }

/// एक खंड = एक बॉक्स: पूरी चौड़ाई की पट्टी में बीच में हेडिंग, नीचे सामग्री, चारों ओर उसी रंग का बॉर्डर
class PayBox extends StatelessWidget {
  const PayBox({super.key, required this.title, required this.icon, required this.children, this.band = PayBand.navy, this.pad = const EdgeInsets.fromLTRB(8, 8, 8, 8)});
  final String title;
  final IconData icon;
  final PayBand band;
  final EdgeInsets pad;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final (edge, fg, grad) = switch (band) {
      PayBand.gold => (PayInk.gold, G.onGold, G.goldGrad),
      PayBand.teal => (PayInk.teal, Colors.white, const [Duo(0xFF12859C, 0xFF1457B8), Duo(0xFF085766, 0xFF1457B8)]),
      PayBand.navy => (PayInk.navy, Colors.white, const [Duo(0xFF38467F, 0xFF1457B8), Duo(0xFF1D264C, 0xFF1457B8)]),
    };
    const cut = 12.0;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        shape: const ChamferShape(cut: cut),
        color: PayInk.paper,
        shadows: [OpGlow(color: edge.withValues(alpha: .22), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      foregroundDecoration: ShapeDecoration(shape: ChamferShape(cut: cut, side: BorderSide(color: edge, width: 1.8))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 5, 16, 4),
          decoration: BoxDecoration(gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: grad)),
          child: Semantics(
            header: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 19, color: fg),
                const SizedBox(width: 7),
                Text(title, maxLines: 1, style: payText(17, color: fg, w: FontWeight.w800)),
              ]),
            ),
          ),
        ),
        Padding(padding: pad, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
      ]),
    );
  }
}

/// सादा काग़ज़-कार्ड (स्थिति, भुगतान की पंक्ति, शिकायत)
class PayCard extends StatelessWidget {
  const PayCard({super.key, required this.child, this.border = PayInk.line, this.color = PayInk.paper, this.pad = const EdgeInsets.fromLTRB(10, 8, 10, 8), this.width = 1.4});
  final Widget child;
  final Color border, color;
  final EdgeInsets pad;
  final double width;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: ShapeDecoration(
          shape: ChamferShape(cut: 9, side: BorderSide(color: border, width: width)),
          color: color,
          shadows: const [OpGlow(color: Duo(0x1A5B4410, 0x1A1457B8), blurRadius: 5, offset: Offset(0, 1.5))],
        ),
        child: Padding(padding: pad, child: child),
      );
}

/// छोटी तिरछी चिप (हालत, TEST)
class PayTag extends StatelessWidget {
  const PayTag(this.text, {super.key, required this.color, this.icon, this.size = 12});
  final String text;
  final Color color;
  final IconData? icon;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(10, 2, 10, 2),
        decoration: ShapeDecoration(shape: SlantBorder(slant: 6, side: BorderSide(color: color, width: 1)), color: Color.lerp(color, Colors.white, .88)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: size + 2, color: color), const SizedBox(width: 4)],
          Text(text, maxLines: 1, style: payText(size, color: color, w: FontWeight.w800, h: 1.2)),
        ]),
      );
}
