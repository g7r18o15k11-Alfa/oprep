// v0.3.6 "हर हिस्सा अपने डिब्बे में" (निदेशक, 1 दिसंबर 2026 — ux_simplify/PLAN.md):
//   • जानकारी का हर हिस्सा अपने डिब्बे में: अलग रंगीन भराव + दिखने वाला किनारा (≥3:1) + गोल कोने।
//   • हर खंड-शीर्षक सुनहरी पट्टी पर (गहरे अक्षर, 7.6:1 से ज़्यादा) — सिर्फ़ सुनहरे अक्षर नहीं।
//   • गेम जैसी चमक बनी रहे (पट्टी पर धीमी लकीर), पर साफ़ पढ़ना पहले। lite/कम-एनिमेशन में स्थिर।
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import 'ds.dart' show ts;
import 'fx.dart';
import 'game.dart' show ChamferShape;

/// डिब्बों के एक जैसे नाप (हर स्क्रीन पर वही)
class Bx {
  static const radius = 14.0;
  static const pad = EdgeInsets.fromLTRB(12, 10, 12, 12);
  static const gap = 12.0;
  static const edgeWidth = 1.4;

  /// रंग वाले डिब्बे का भराव (रंग 9% — पाठ 12.9:1, muted 6.4:1)
  static Color fill(Color tone) => Color.alphaBlend(tone.withValues(alpha: .09), C.boxFill);

  /// रंग वाले डिब्बे का किनारा (रंग 70% — हर अर्थ-रंग पर पन्ने से ≥4.1:1)
  static Color edge(Color tone) => Color.alphaBlend(tone.withValues(alpha: .70), C.boxFill);

  /// डिब्बे के अंदर पंक्तियों के बीच पतली रेखा
  static const divider = Color(0x3366718A);
}

/// सुनहरी पट्टी वाली हेडिंग ("रिबन")। पट्टी पाठ जितनी चौड़ी (पूरी लाइन नहीं), ताकि दाईं ओर का
/// trailing (जैसे "2/7 पूरे") पन्ने पर साफ़ पढ़ा जाए।
class GoldStrip extends StatelessWidget {
  const GoldStrip(this.text, {super.key, this.icon, this.size = 16.5, this.offset = 0, this.maxLines = 2});
  final String text;
  final IconData? icon;
  final double size;
  final double offset;
  final int maxLines;

  static const shape = ChamferBorder(cut: 9, corners: [true, false, true, false]);

  @override
  Widget build(BuildContext context) {
    final lite = GfxScope.lite(context);
    return Semantics(
      header: true,
      child: ShimmerSweep(
        shape: shape,
        strength: .45,
        offset: offset,
        period: const Duration(milliseconds: 3600),
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.fromLTRB(10, 5, 14, 5),
          decoration: ShapeDecoration(
            shape: shape,
            gradient: const LinearGradient(colors: [Color(0xFFD99A1E), Color(0xFFF5C451), Color(0xFFFFE6A3), Color(0xFFF5C451)], stops: [0, .35, .7, 1]),
            shadows: lite ? null : [BoxShadow(color: C.gold.withValues(alpha: .22), blurRadius: 10, spreadRadius: -3)],
          ),
          // बहुत कम जगह हो (320 dp + बड़े अक्षर + trailing) तो आइकन छोड़ें — कभी overflow नहीं
          child: LayoutBuilder(
            builder: (context, c) => Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null && c.maxWidth >= 90) ...[Icon(icon, size: size + 1, color: C.onGold), const SizedBox(width: 6)],
              Flexible(
                child: Text(text, maxLines: maxLines, overflow: TextOverflow.ellipsis, style: ts(size, w: FontWeight.w800, c: C.onGold, h: 1.2)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// सुनहरी पट्टी + दाईं ओर कुछ (गिनती, toggle…) — डिब्बे के बाहर वाली हेडिंग
class StripRow extends StatelessWidget {
  const StripRow(this.text, {super.key, this.icon, this.trailing, this.size = 16.5, this.offset = 0});
  final String text;
  final IconData? icon;
  final Widget? trailing;
  final double size, offset;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        // trailing 70% से ज़्यादा न ले — 320 dp + बड़े अक्षर पर भी पट्टी के लिए जगह रहे
        builder: (context, c) => Row(children: [
          Expanded(child: Align(alignment: Alignment.centerLeft, child: GoldStrip(text, icon: icon, size: size, offset: offset))),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            ConstrainedBox(constraints: BoxConstraints(maxWidth: c.maxWidth.isFinite ? c.maxWidth * .7 : double.infinity), child: trailing!),
          ],
        ]),
      );
}

/// खंड का डिब्बा: ऊपर सुनहरी पट्टी वाली हेडिंग (+ trailing), नीचे सामग्री — सब एक किनारे के अंदर।
class SectionBox extends StatelessWidget {
  const SectionBox({
    super.key,
    this.title,
    this.icon,
    this.trailing,
    this.sub,
    required this.child,
    this.tone = C.gold,
    this.padding = Bx.pad,
    this.margin = const EdgeInsets.only(top: Bx.gap),
    this.onTap,
    this.offset = 0,
    this.glow = false,
    this.titleSize = 16.5,
  });
  final String? title;
  final double titleSize;
  final IconData? icon;
  final Widget? trailing;

  /// हेडिंग के नीचे एक छोटी पंक्ति ("यहाँ आपकी … दिखती है")
  final String? sub;
  final Widget child;
  final Color tone;
  final EdgeInsets padding, margin;
  final VoidCallback? onTap;
  final double offset;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final lite = GfxScope.lite(context);
    final r = BorderRadius.circular(Bx.radius);
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (title != null)
        Padding(
          padding: EdgeInsets.fromLTRB(padding.left - 4, 10, padding.right - 2, sub == null ? 2 : 0),
          child: StripRow(title!, icon: icon, trailing: trailing, offset: offset, size: titleSize),
        ),
      if (sub != null) Padding(padding: EdgeInsets.fromLTRB(padding.left, 6, padding.right, 0), child: Text(sub!, style: ts(13, c: C.muted, h: 1.3))),
      Padding(padding: padding, child: child),
    ]);
    return Padding(
      padding: margin,
      child: Material(
        color: Bx.fill(tone),
        // गेम-रूप (19 दिसं): कटे कोने (बाएँ-ऊपर, दाएँ-नीचे)
        shape: ChamferShape(cut: 12, side: BorderSide(color: Bx.edge(tone), width: Bx.edgeWidth)),
        clipBehavior: Clip.antiAlias,
        shadowColor: Colors.transparent,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: r,
            boxShadow: glow && !lite ? [BoxShadow(color: tone.withValues(alpha: .22), blurRadius: 18, spreadRadius: -6)] : null,
          ),
          child: onTap == null ? body : InkWell(onTap: onTap, child: body),
        ),
      ),
    );
  }
}

/// बिना हेडिंग का डिब्बा — अकेला पाठ/सूचना पन्ने पर "तैरता" न रहे
class InfoBox extends StatelessWidget {
  const InfoBox({super.key, required this.child, this.tone, this.padding = const EdgeInsets.fromLTRB(12, 10, 12, 10), this.margin = EdgeInsets.zero, this.onTap});
  final Widget child;

  /// null = सादा (धूसर किनारा)
  final Color? tone;
  final EdgeInsets padding, margin;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final t = tone;
    return Padding(
      padding: margin,
      child: Material(
        color: t == null ? C.boxFill : Bx.fill(t),
        shape: ChamferShape(cut: 9, side: BorderSide(color: t == null ? C.fieldLine : Bx.edge(t), width: 1.2)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// डिब्बे के अंदर पंक्तियाँ, बीच में पतली रेखा
class BoxRows extends StatelessWidget {
  const BoxRows({super.key, required this.children, this.indent = 0});
  final List<Widget> children;
  final double indent;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, indent: indent, color: Bx.divider),
          children[i],
        ],
      ]);
}

/// सुनहरा पैनल (आज का हेडर: अवतार, नाम, सिक्के) — गहरा सुनहरा भराव, सुनहरी किनार
class GoldPanel extends StatelessWidget {
  const GoldPanel({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(4, 6, 6, 6)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final lite = GfxScope.lite(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Bx.radius + 2),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Duo(0xFF3A2B0B, 0xFFF9F2E1), Duo(0xFF241B09, 0xFFF8F1E2), Duo(0xFF33270C, 0xFFF8F1E2)]),
        border: Border.all(color: Bx.edge(C.gold), width: 1.5),
        boxShadow: lite ? null : [BoxShadow(color: C.gold.withValues(alpha: .18), blurRadius: 16, spreadRadius: -6)],
      ),
      child: child,
    );
  }
}
