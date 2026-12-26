// v0.3.7 साथी-हिस्से (Coin Loot, सवाल-जवाब, घंटी) के छोटे, एक-जैसे हिस्से — निदेशक के नियम (ux_simplify/PLAN.md):
//   • चुनाव = dropdown (DropField → नीचे से सूची, चुना हुआ ✓) · संख्या = − [मान] + (सिर्फ़ मान्य मान)
//   • बटन साफ़ भराव + किनारा + आइकन + पूरी ऊँचाई; काम के हिसाब से रंग (छोड़ें लाल, चालू करें हरा)
import 'package:material_ui/material_ui.dart';

import 'common.dart';

/// नीचे से खुलने वाली चुनाव-सूची (dropdown) — सुनहरी पट्टी पर शीर्षक, हर विकल्प अपनी पंक्ति, चुना हुआ ✓
Future<T?> pickFromList<T>(BuildContext context, {required String title, required List<(T, String)> items, T? current, IconData? icon}) =>
    showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * .7),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
            GoldStrip(title, icon: icon),
            const SizedBox(height: 10),
            for (final (v, label) in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InfoBox(
                  key: ValueKey('pick_$v'),
                  tone: v == current ? C.gold : C.line,
                  onTap: () => Navigator.pop(c, v),
                  child: Row(children: [
                    Expanded(child: Text(label, style: ts(16, w: v == current ? FontWeight.w800 : FontWeight.w600, c: v == current ? C.goldLight : C.text))),
                    if (v == current) const Icon(Icons.check_circle_rounded, color: C.gold, size: 22),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );

/// dropdown-खाना: ऊपर पूरा वाक्य, नीचे चुना मान ⌄ — छूने पर [pickFromList]
class DropChoice<T> extends StatelessWidget {
  const DropChoice({super.key, required this.label, required this.value, required this.items, required this.onChanged, this.icon, this.accent = C.gold});
  final String label;
  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onChanged;
  final IconData? icon;
  final Color accent;

  String get _text => items.where((e) => e.$1 == value).map((e) => e.$2).firstOrNull ?? '$value';

  @override
  Widget build(BuildContext context) => DropField(
        label: label,
        value: _text,
        icon: icon,
        accent: accent,
        onTap: () async {
          final v = await pickFromList<T>(context, title: label, items: items, current: value, icon: icon);
          if (v != null && v != value) onChanged(v);
        },
      );
}

/// − [मान] + — सिर्फ़ मान्य मानों पर चलता है (जैसे 20 · 40 · 80)। [enabled] = कौन-सा मान अभी चुना जा सकता है।
class ValueStepper extends StatelessWidget {
  const ValueStepper({super.key, required this.label, required this.values, required this.value, required this.onChanged, this.format, this.enabled, this.accent = C.gold, this.icon});
  final String label;
  final List<int> values;
  final int value;
  final ValueChanged<int> onChanged;
  final String Function(int)? format;
  final bool Function(int)? enabled;
  final Color accent;
  final IconData? icon;

  int? _step(int dir) {
    var i = values.indexOf(value);
    while (true) {
      i += dir;
      if (i < 0 || i >= values.length) return null;
      if (enabled?.call(values[i]) ?? true) return values[i];
    }
  }

  @override
  Widget build(BuildContext context) {
    final down = _step(-1), up = _step(1);
    Widget btn(IconData ic, int? v, String key) => Semantics(
          button: true,
          label: key == 'minus' ? '−' : '+',
          child: Material(
            color: v == null ? C.card2 : C.tint(accent, .22),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: v == null ? C.line : accent, width: 1.4)),
            child: InkWell(
              key: ValueKey('${label.hashCode}_$key'),
              borderRadius: BorderRadius.circular(12),
              onTap: v == null ? null : () => onChanged(v),
              child: SizedBox(width: 48, height: 44, child: Icon(ic, color: v == null ? C.faint : accent, size: 26)),
            ),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 18),
        child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12.5, c: C.muted, w: FontWeight.w700, h: 1.2)),
      ),
      const SizedBox(height: 2),
      Row(children: [
        btn(Icons.remove_rounded, down, 'minus'),
        Expanded(
          child: Container(
            height: 44,
            margin: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: C.fieldFill, borderRadius: BorderRadius.circular(12), border: Border.all(color: accent.withValues(alpha: .55))),
            child: LayoutBuilder(
              builder: (context, box) => Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null && box.maxWidth >= 64) ...[Icon(icon, size: 18, color: accent), const SizedBox(width: 4)],
                Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(format?.call(value) ?? '$value', style: numStyle(18, color: C.text)))),
              ]),
            ),
          ),
        ),
        btn(Icons.add_rounded, up, 'plus'),
      ]),
    ]);
  }
}

/// काम के रंग वाला भरा बटन (52 dp, आइकन, किनारा) — "चैलेंज चालू करें" हरा, "छोड़ें" लाल
class ActionBtn extends StatelessWidget {
  const ActionBtn(this.label, {super.key, required this.color, required this.icon, this.onPressed, this.filled = true, this.height = 52});
  final String label;
  final Color color;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool filled;
  final double height;
  @override
  Widget build(BuildContext context) {
    final on = onPressed != null;
    final fg = filled ? (on ? C.onAccent : C.muted) : (on ? color : C.muted);
    return Semantics(
      button: true,
      enabled: on,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: filled ? (on ? color : C.card2) : C.tint(color, on ? .16 : .06),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: on ? color : C.line, width: 1.6)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onPressed,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, color: fg, size: 22),
                const SizedBox(width: 6),
                Flexible(child: Text(label, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: ts(15, w: FontWeight.w800, c: fg, h: 1.15))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// गेम जैसा चुनाव-कार्ड (Coin Loot का मोड): बड़ा आइकन-गोला, नाम, एक पंक्ति; चुना = सुनहरी चमक + ✓
class GameModeCard extends StatelessWidget {
  const GameModeCard({super.key, required this.title, required this.sub, required this.icon, required this.color, required this.selected, required this.onTap});
  final String title, sub;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(16);
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $sub',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: r,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
            decoration: BoxDecoration(
              borderRadius: r,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: selected ? [C.tint(color, .42), C.tint(color, .14)] : [C.tint(color, .14), C.card2],
              ),
              border: Border.all(color: selected ? color : color.withValues(alpha: .45), width: selected ? 2.2 : 1.4),
              boxShadow: selected && !GfxScope.lite(context) ? [BoxShadow(color: color.withValues(alpha: .35), blurRadius: 16, spreadRadius: -4)] : null,
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Stack(clipBehavior: Clip.none, children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle, // oval-ok: सजावटी आइकन-गोला (बटन नहीं)
                    gradient: RadialGradient(colors: [color, Color.lerp(color, C.bg, .45)!]),
                    border: Border.all(color: C.goldLight.withValues(alpha: selected ? .9 : .3), width: 2),
                  ),
                  child: Icon(icon, color: C.onAccent, size: 28),
                ),
                if (selected) const Positioned(right: -8, top: -6, child: Icon(Icons.check_circle_rounded, color: C.gold, size: 22)),
              ]),
              const SizedBox(height: 6),
              Text(title, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: ts(15.5, w: FontWeight.w800, c: selected ? C.goldLight : C.text, h: 1.15)),
              const SizedBox(height: 2),
              Text(sub, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: ts(12, c: C.muted, h: 1.2)),
            ]),
          ),
        ),
      ),
    );
  }
}
