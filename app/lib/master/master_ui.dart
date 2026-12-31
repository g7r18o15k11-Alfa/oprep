// मास्टर बैंक के गेम-रूप टुकड़े (19 दिसं 2026, निदेशक-फ़ीडबैक घ): कटे कोने, पतली पट्टियाँ, तिरछे बटन, रंग = अर्थ।
// हर गहराई (होम › विषय › अध्याय › टॉपिक › उप-टॉपिक) यही इस्तेमाल करे।
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/common.dart' show AppScope;
import '../widgets/gfx/fx.dart' show ShimmerSweep;
import '../widgets/gfx/game.dart';

/// सुनहरा तिरछा खंड-शीर्षक ("विषय", अध्याय का नाम) + दाएँ गिनती/टैग
class MbSecHead extends StatelessWidget {
  const MbSecHead(this.text, {super.key, this.trailing, this.top = 14});
  final String text;
  final Widget? trailing;
  final double top;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 6),
        child: Row(children: [
          Expanded(
            child: Align(alignment: Alignment.centerLeft, child: Container(
              padding: const EdgeInsets.fromLTRB(10, 3, 16, 3),
              decoration: const ShapeDecoration(
                shape: SlantBorder(slant: 8, both: false),
                gradient: OpLinear(colors: [G.headB, G.headA]),
              ),
              child: Text(text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: G.onGold, height: 1.2)),
            )),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ]),
      );
}

/// छोटा तिरछा क्रमांक-बिल्ला (पट्टी के बाएँ)
class MbIndex extends StatelessWidget {
  const MbIndex(this.label, {super.key, required this.color, this.icon});
  final String label;
  final Color color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
        width: Plain.on ? 26 : 31,
        height: Plain.on ? 24 : 28,
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          shape: const SlantBorder(slant: 6),
          gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [opShade(color, Colors.white, .15), color]),
          shadows: [OpGlow(color: opShade(color, Colors.black, .55), offset: const Offset(0, 2))],
        ),
        child: icon != null
            ? Icon(icon, size: 17, color: G.onFill(color, Colors.white))
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 14, color: G.onFill(color, Colors.white), height: 1)),
              ),
      );
}

/// गेम-पट्टी (विषय/अध्याय/टॉपिक/उप-टॉपिक/पेपर): बाएँ रंगीन किनार + क्रमांक, शीर्षक (2 पंक्ति तक), नीचे छोटी
/// आँकड़ा-पंक्ति, दाएँ तिरछा "▶"। ऊँचाई कम (≈50dp), पूरी पट्टी छूने लायक।
class MbStrip extends StatelessWidget {
  const MbStrip({super.key, required this.color, required this.title, this.lead, this.stats = const [], this.trailing, this.onTap, this.titleSize = 15, this.dim = false});
  final Color color;
  final String title;
  final Widget? lead;
  final List<Widget> stats;
  final Widget? trailing;
  final VoidCallback? onTap;
  final double titleSize;
  final bool dim;
  @override
  Widget build(BuildContext context) {
    final k = color;
    const shape = ChamferShape(cut: 9);
    final body = Container(
      constraints: BoxConstraints(minHeight: Plain.h(50)),
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: 9, side: BorderSide(color: Plain.on ? Plain.line : k.withValues(alpha: .55), width: 1.1)),
        gradient: OpLinear(colors: [G.deep(k, .42), const Duo(0xFF111630, 0xFFFFFDF6, 0xFFFFFFFF)], stops: const [0, .6]),
      ),
      child: Stack(fit: StackFit.passthrough, children: [
        Positioned(left: 0, top: Plain.on ? 0 : 9, bottom: 0, child: Container(width: Plain.on ? 3 : 4, color: k)),
        Padding(
          padding: Plain.on ? const EdgeInsets.fromLTRB(10, 3, 8, 4) : const EdgeInsets.fromLTRB(11, 6, 8, 6),
          child: Row(children: [
            if (lead != null) ...[lead!, const SizedBox(width: 8)],
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: titleSize, color: G.hi, height: 1.2)),
                if (stats.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Wrap(spacing: 4, runSpacing: 3, children: stats),
                ],
              ]),
            ),
            const SizedBox(width: 4),
            trailing ?? (onTap == null ? const SizedBox.shrink() : Icon(Icons.chevron_right_rounded, size: 22, color: G.lift(k, .3))),
          ]),
        ),
      ]),
    );
    Widget w = dim ? Opacity(opacity: .55, child: body) : body;
    if (onTap == null) return w;
    return Material(
      type: MaterialType.transparency,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(customBorder: shape, onTap: onTap, child: w),
    );
  }
}

/// छोटा आँकड़ा-टैग (पट्टी के अंदर): रंग = अर्थ
Widget mbStat(String text, {Color fg = G.muted, IconData? icon}) => OpTag(text, fg: fg, icon: icon, size: 11);

/// 🔥 PYQ-आवृत्ति टैग (आग = नारंगी)
Widget mbFire(String text) => OpTag(text, fg: const Duo(0xFFFFB36B, 0xFF954B04, 0xFF1457B8), bg: const Duo(0x33FF7A1A, 0x339A4304, 0x331457B8), icon: Icons.local_fire_department_rounded, size: 11);

/// "पिछले वर्षों के पूरे पेपर हर पाली में" — लाल चमकती पट्टी (निदेशक: बहुत ज़रूरी)। स्क्रीन का एक ही लूप
/// (ShimmerSweep; GfxScope.still में स्थिर)।
class MbPapersBand extends StatelessWidget {
  const MbPapersBand({super.key, required this.title, required this.count, required this.onTap});
  final String title, count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    if (Plain.on) {
      return Semantics(
        button: true,
        label: '$title, $count',
        excludeSemantics: true,
        child: PlainTap(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
            decoration: BoxDecoration(color: Plain.blue, borderRadius: opRadius(Plain.corner)),
            child: Row(children: [
              const Icon(Icons.description_rounded, color: Plain.white, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 14, color: Plain.white, height: 1.15))),
              const SizedBox(width: 6),
              Text(count, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12.5, color: Plain.white, height: 1.2)),
              const Icon(Icons.chevron_right_rounded, size: 18, color: Plain.white),
            ]),
          ),
        ),
      );
    }
    const shape = SlantBorder(slant: 12);
    Widget band = Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.fromLTRB(16, 6, 14, 6),
      decoration: const ShapeDecoration(
        shape: shape,
        gradient: OpLinear(colors: [Duo(0xFFB0101E, 0xFFB0101E, 0xFFC02020), G.danger2, Duo(0xFFFF4D3D, 0xFFFF4D3D, 0xFFC62828)], stops: [0, .55, 1]),
        shadows: [OpGlow(color: Duo(0x88FF2A2A, 0x88FF2A2A, 0x88C62828), blurRadius: 14), OpGlow(color: G.dangerLip, offset: Offset(0, 3.5))],
      ),
      child: Row(children: [
        const Icon(Icons.local_fire_department_rounded, color: Duo(0xFFFFE27A, 0xFFFFE27A, 0xFF1457B8), size: 24),
        const SizedBox(width: 8),
        Expanded(
          child: Text(title,
              maxLines: 3, // 320 / English में नाम पूरा दिखे
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: MediaQuery.sizeOf(context).width < 350 ? 13 : 15, color: Colors.white, height: 1.15,
                  shadows: const [OpTextGlow(color: Duo(0x88000000, 0x00000000), offset: Offset(0, 1), blurRadius: 2)])),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: const ShapeDecoration(shape: SlantBorder(slant: 5), color: Colors.white),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(count, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: G.danger2, height: 1.2)),
            const SizedBox(width: 2),
            const Icon(Icons.play_arrow_rounded, size: 15, color: G.danger2),
          ]),
        ),
      ]),
    );
    band = ShimmerSweep(period: const Duration(milliseconds: 2600), strength: .55, shape: shape, child: band);
    return Semantics(
      button: true,
      label: '$title, $count',
      excludeSemantics: true,
      child: OpGesture(behavior: HitTestBehavior.opaque, onTap: onTap, child: band),
    );
  }
}

/// त्रुटि/ऑफ़लाइन: "यह भाग अभी नहीं खुल सका" + तिरछा "दोबारा कोशिश" बटन
class MbOffline extends StatelessWidget {
  const MbOffline({super.key, required this.onRetry});
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: OpCard(
          key: const ValueKey('master_offline'),
          edge: G.red.withValues(alpha: .7),
          glow: true,
          pad: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 52,
              height: Plain.h(46),
              decoration: ShapeDecoration(shape: const SlantBorder(slant: 9), gradient: const OpLinear(colors: [G.danger1, G.danger2])),
              child: const Icon(Icons.wifi_off_rounded, color: Colors.white, size: 26),
            ),
            const SizedBox(height: 10),
            Text(s.t('mbd_off_h'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 18, color: G.hi, height: 1.2)),
            const SizedBox(height: 4),
            Text(s.t('mbd_off_s'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontSize: 13.5, color: G.muted, height: 1.35)),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OpBtn(key: const ValueKey('master_retry'), label: s.t('mbd_retry'), icon: Icons.refresh_rounded, onTap: onRetry, height: 42),
            ],
          ]),
        ),
      ),
    );
  }
}

/// लोड हो रहा है — शांत (सुनहरा घूमता चक्र)
class MbLoading extends StatelessWidget {
  const MbLoading({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: Padding(padding: EdgeInsets.all(28), child: SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3, color: G.gold2))));
}
