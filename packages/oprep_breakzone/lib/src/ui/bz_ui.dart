import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

/// OPrep के रंग (मुख्य ऐप की `lib/ui.dart` वाले ही) — package अलग है, इसलिए यहाँ प्रति।
class BzColors {
  static const bg = Color(0xFF0B0E14);
  static const card = Color(0xFF151A23);
  static const card2 = Color(0xFF0F131A);
  static const line = Color(0xFF2A3140);
  static const lime = Color(0xFFC9F24D);
  static const limeDark = Color(0xFF1C2410);
  static const text = Color(0xFFF2F4F7);
  static const muted = Color(0xFFA7AFBC);
  static const faint = Color(0xFF7F8796);
  static const green = Color(0xFF4ADE80);
  static const greenText = Color(0xFF7EE2A0);
  static const greenBg = Color(0xFF0F1F15);
  static const yellow = Color(0xFFFACC15);
  static const red = Color(0xFFF87171);
  static const redText = Color(0xFFFF9A9A);
  static const redBg = Color(0xFF220E10);
  static const orange = Color(0xFFFFB36B);
  static const sky = Color(0xFF60A5FA);
  static const pink = Color(0xFFF472B6);
  static const violet = Color(0xFFA78BFA);
  static const teal = Color(0xFF2DD4BF);
}

const _mukta = 'Mukta';

TextStyle bzNum(double size, {Color color = BzColors.text}) => TextStyle(
      fontFamily: 'SpaceGrotesk',
      fontFamilyFallback: const [_mukta],
      fontSize: size,
      fontWeight: FontWeight.w700,
      fontVariations: const [FontVariation('wght', 700)],
      color: color,
      height: 1.1,
    );

const bzH1 = TextStyle(fontFamily: _mukta, fontSize: 24, fontWeight: FontWeight.w800, color: BzColors.text, height: 1.2);
const bzH2 = TextStyle(fontFamily: _mukta, fontSize: 18, fontWeight: FontWeight.w800, color: BzColors.text, height: 1.25);
const bzBody = TextStyle(fontFamily: _mukta, fontSize: 16, fontWeight: FontWeight.w600, color: BzColors.text, height: 1.35);
const bzSmall = TextStyle(fontFamily: _mukta, fontSize: 13.5, color: BzColors.muted, height: 1.35);

/// कार्ड — 19 दिसं 2026 (निदेशक): कटे कोने (oprep_style का ChamferShape), गोल नहीं; छूने पर लहर।
/// [radius] अब कोने की कटान का अंदाज़ा है (बड़ा कार्ड 10, छोटा खाना ~6)।
class BzBox extends StatelessWidget {
  const BzBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.color = BzColors.card,
    this.border = BzColors.line,
    this.radius = 18,
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final Color? border;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = ChamferShape(cut: radius >= 16 ? 10 : radius * .5, side: border == null ? BorderSide.none : BorderSide(color: border!, width: 1.2));
    return Material(
      color: color,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// चुनाव वाला बटन — तिरछा आयताकार (ओवल नहीं), दिखने में 40, छूने में 44।
class BzChoice extends StatelessWidget {
  const BzChoice({super.key, required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? BzColors.bg : BzColors.text;
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            heightFactor: 1,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 8, side: selected ? BorderSide.none : const BorderSide(color: BzColors.line, width: 1.2)),
                gradient: selected
                    ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDDFF7A), BzColors.lime, Color(0xFF9CC22A)])
                    : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B2242), G.s1]),
                shadows: selected ? const [BoxShadow(color: Color(0xFF4E6410), offset: Offset(0, 3))] : null,
              ),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icon != null) ...[Icon(icon, size: 17, color: fg), const SizedBox(width: 5)],
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(fontFamily: _mukta, fontSize: 14.5, fontWeight: selected ? FontWeight.w800 : FontWeight.w700, color: fg, height: 1.15),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// बटन — तिरछा आयताकार, पतला (डिफ़ॉल्ट 42; छूने में 48)। भरा = नींबू-हरा + नीचे गहरा होंठ; [outline] = गहरा + किनार।
class BzButton extends StatelessWidget {
  const BzButton({super.key, required this.label, required this.onPressed, this.outline = false, this.icon, this.height = 42});
  final String label;
  final VoidCallback? onPressed;
  final bool outline;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final fg = outline ? BzColors.text : BzColors.bg;
    final body = Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: ShapeDecoration(
        shape: SlantBorder(slant: 9, side: outline ? const BorderSide(color: Color(0xFF3A4677), width: 1.2) : BorderSide.none),
        gradient: outline
            ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF222A4D), G.s2])
            : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDDFF7A), BzColors.lime, Color(0xFF9CC22A)]),
        shadows: [BoxShadow(color: outline ? const Color(0xFF0B0F22) : const Color(0xFF4E6410), offset: const Offset(0, 3))],
      ),
      child: Row(mainAxisSize: MainAxisSize.max, mainAxisAlignment: MainAxisAlignment.center, children: [
        if (icon != null) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 6)],
        Flexible(
          child: Text(label,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: _mukta, fontSize: 15, fontWeight: FontWeight.w800, color: fg, height: 1.15)),
        ),
      ]),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : .45,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: Center(heightFactor: 1, child: body)),
        ),
      ),
    );
  }
}

/// "शाबाश!" वाली पट्टी — हल्का उछलकर आती है।
class BzWinBanner extends StatelessWidget {
  const BzWinBanner({super.key, required this.title, required this.body, required this.action, required this.onAction});
  final String title;
  final String body;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.85, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.elasticOut,
      builder: (context, s, child) => Transform.scale(scale: s, child: child),
      child: BzBox(
        color: BzColors.greenBg,
        border: BzColors.green.withValues(alpha: 0.5),
        child: Row(children: [
          const Icon(Icons.celebration, color: BzColors.lime, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: bzH2.copyWith(color: BzColors.lime)),
              Text(body, style: bzSmall.copyWith(color: BzColors.greenText)),
            ]),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 112,
            child: BzButton(label: action, onPressed: onAction, height: 40),
          ),
        ]),
      ),
    );
  }
}
