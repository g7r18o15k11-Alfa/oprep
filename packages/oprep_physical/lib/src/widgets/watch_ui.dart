import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../screens/home_widgets.dart' show PFit;
import '../strings.dart';
import '../theme.dart';
import 'emboss.dart';

// Pieces shared by the ready page, the settings sheet, the side panel and the running screen.

/// Surfaces and accents of these pages. White theme: only the approved white, blue, green and red.
abstract final class WC {
  static const row = Duo(0xFF1B2447, 0xFFFFFDF6, 0xFFFFFFFF);
  static const box = Duo(0xFF161D38, 0xFFFFF6DC, 0xFFFFFFFF);
  static const boxLine = Duo(0xFF3A4570, 0xFFCDBF95, 0xFFB9C4D3);
  static const picked = Duo(0xFF3A2C0A, 0xFFFFE9A8, 0xFFE6EEFA);
  static const title = Duo(0xFFFFE27A, 0xFF7F5200, 0xFF157A3C);
  static const teal = Duo(0xFF2DD4BF, 0xFF0E6B66, 0xFF1457B8);

  // badges and coloured edges
  static const blue = Duo(0xFF1F47B8, 0xFF1F47B8, 0xFF1457B8);
  static const orange = Duo(0xFF9A4A0A, 0xFF9A4A0A, 0xFF1457B8);
  static const tealBadge = Duo(0xFF0E6B66, 0xFF0E6B66, 0xFF1457B8);
  static const violet = Duo(0xFF5B2FB0, 0xFF5B2FB0, 0xFF1457B8);
  static const red = Duo(0xFFB3261E, 0xFFB3261E, 0xFF1457B8);
  static const green = Duo(0xFF13694A, 0xFF13694A, 0xFF1457B8);
  static const slate = Duo(0xFF4A5470, 0xFF4A5470, 0xFF56657A);
  static const badges = [blue, red, green, orange, violet, tealBadge];
}

/// Heading and number sizes of the new pages.
const wTitle = TextStyle(fontFamily: 'Mukta', fontSize: 20, fontWeight: FontWeight.w600, color: PC.text, height: 1.35, leadingDistribution: TextLeadingDistribution.even);
const wRow = TextStyle(fontFamily: 'Mukta', fontSize: 16, fontWeight: FontWeight.w600, color: PC.text, height: 1.3, leadingDistribution: TextLeadingDistribution.even);
const wSmall = TextStyle(fontFamily: 'Mukta', fontSize: 15, color: PC.text, height: 1.35, leadingDistribution: TextLeadingDistribution.even);
const wTiny = TextStyle(fontFamily: 'Mukta', fontSize: 15, fontWeight: FontWeight.w600, color: PC.text, height: 1.3, leadingDistribution: TextLeadingDistribution.even);

/// Night sky with a warm light in the corner; plain white in the white theme.
class PageBack extends StatelessWidget {
  const PageBack({super.key, required this.child, this.stadium = false});
  final Widget child;

  /// The running track at night behind the page.
  final bool stadium;
  @override
  Widget build(BuildContext context) => Plain.on ? ColoredBox(color: PC.page, child: child) : CustomPaint(
          painter: const _Back(),
          child: !stadium
              ? child
              : DecoratedBox(
                  decoration: const BoxDecoration(
                    image: DecorationImage(image: stadiumArt, fit: BoxFit.cover, alignment: Alignment.topCenter),
                  ),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x8C060A18), Color(0x40060A18), Color(0xB3060A18)])),
                    child: child,
                  ),
                ));

  static const stadiumArt = AssetImage('assets/art/stadium.webp', package: 'oprep_physical');
}

class _Back extends CustomPainter {
  const _Back();
  @override
  void paint(Canvas c, Size z) {
    final r = Offset.zero & z;
    c.drawRect(r, Paint()..shader = const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0C1020), Color(0xFF070A14)]).createShader(r));
    void light(Alignment a, double rad, Color col) => c.drawRect(r, Paint()..shader = OpRadial(center: a, radius: rad, colors: [col, col.withValues(alpha: 0)]).createShader(r));
    light(const Alignment(.9, -1.05), .95, const Color(0x73B07A1C));
    light(const Alignment(-1.1, .2), .7, const Color(0x2E7A3B12));
    light(const Alignment(1.1, .9), .8, const Color(0x332A3FA0));
    // faint sparks along the edges: x as a share of the width, y as a share of the height
    const spots = [
      (.54, .018, 1.6), (.66, .043, 1.1), (.77, .009, 1.8), (.87, .013, 1.2), (.97, .01, 1.6), (.98, .12, 1.4), (.02, .19, 1.5), (.98, .27, 1.2), //
      (.02, .375, 1.8), (.98, .5, 1.6), (.017, .59, 1.2), (.98, .7, 1.8), (.02, .8, 1.5), (.98, .91, 1.4), //
    ];
    for (final (i, (x, y, k)) in spots.indexed) {
      final col = i.isEven ? const Color(0xFFFFC98A) : const Color(0xFFB9B4FF), o = Offset(x * z.width, y * z.height);
      c.drawCircle(o, k * 2.6, Paint()..color = col.withValues(alpha: .12));
      c.drawCircle(o, k, Paint()..color = col.withValues(alpha: .6));
    }
  }

  @override
  bool shouldRepaint(_Back o) => false;
}

/// A tap with a short buzz and a screen-reader label.
class Tap extends StatelessWidget {
  const Tap({super.key, required this.onTap, required this.child, this.label, this.selected, this.toggled});
  final VoidCallback? onTap;
  final Widget child;

  /// null = the texts inside are read.
  final String? label;
  final bool? selected, toggled;
  @override
  Widget build(BuildContext context) {
    final f = onTap == null
        ? null
        : () {
            HapticFeedback.selectionClick();
            onTap!();
          };
    return Semantics(
      button: true,
      enabled: f != null,
      selected: selected,
      toggled: toggled,
      label: label,
      excludeSemantics: label != null,
      onTap: f,
      child: OpGesture(behavior: HitTestBehavior.opaque, onTap: f, child: child),
    );
  }
}

/// Square icon button, 40 visible.
class SquareBtn extends StatelessWidget {
  const SquareBtn({super.key, required this.icon, required this.label, required this.onTap, this.gold = false, this.toggled, this.paper = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Filled gold (menu, or something that is on).
  final bool gold;
  final bool? toggled;

  /// On the white running screen, whatever the theme.
  final bool paper;
  @override
  Widget build(BuildContext context) {
    final off = toggled == false;
    final fg = gold ? G.onGold : (paper ? const Color(0xFF434A5C) : (off ? PC.muted : G.gold1));
    final edge = gold ? (paper ? const Color(0xFF7A4600) : G.gold2) : (paper ? const Color(0xFF434A5C) : WC.boxLine);
    return Tap(
      onTap: onTap,
      label: label,
      toggled: toggled,
      child: Container(
        width: 40,
        height: 40,
        decoration: ShapeDecoration(
          color: gold ? null : (paper ? const Color(0xFFFFFFFF) : WC.row),
          gradient: gold ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.goldA, G.goldB]) : null,
          shape: ChamferShape(cut: 8, side: BorderSide(color: edge, width: 1.2)),
        ),
        child: CustomPaint(
          painter: const Emboss(ChamferShape(cut: 8), light: .4),
          child: Icon(icon, size: 26, color: fg, shadows: const [OpTextGlow(color: Color(0x99000000), offset: Offset(0, 1.5), blurRadius: 1)]),
        ),
      ),
    );
  }
}

/// The one-tap voice switch of the ready page and the running screen.
class VoiceBtn extends StatelessWidget {
  const VoiceBtn({super.key, required this.s, required this.on, required this.onChanged, this.paper = false});
  final PStrings s;
  final bool on, paper;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => SquareBtn(
        icon: on ? Icons.volume_up_rounded : Icons.volume_off_rounded,
        label: s.t(on ? 'rd_voice_on' : 'rd_voice_off'),
        gold: on,
        toggled: on,
        paper: paper,
        onTap: () => onChanged(!on),
      );
}

enum ActTone { gold, blue, red, green }

/// The main button: 48 high with a lip.
class ActionBtn extends StatelessWidget {
  const ActionBtn({super.key, required this.label, required this.icon, required this.onTap, this.tone = ActTone.gold, this.big = false, this.tight = false});
  final String label;
  final IconData icon;

  /// null = off
  final VoidCallback? onTap;
  final ActTone tone;

  /// Larger words; [tight] = three in a row.
  final bool big, tight;

  static const _off = [Duo(0xFF2B3147, 0xFFE4DCC4, 0xFFF3F6FA), Duo(0xFF1C2133, 0xFFD8CFB4, 0xFFF3F6FA)];
  (List<Color>, Color, Color) get _look => switch (tone) {
        // white theme: green is "start"
        ActTone.gold => (const [Duo(0xFFFFE27A, 0xFFFFE27A, 0xFF157A3C), Duo(0xFFFFB300, 0xFFFFB300, 0xFF157A3C), Duo(0xFFE07B00, 0xFFE07B00, 0xFF157A3C)], const Color(0xFFA85A00), G.onGold),
        ActTone.blue => (const [Duo(0xFF3D68E0, 0xFF3D68E0, 0xFF1457B8), Duo(0xFF2449B8, 0xFF2449B8, 0xFF1457B8)], const Color(0xFF162E78), const Color(0xFFFFFFFF)),
        ActTone.red => (const [Duo(0xFFD93434, 0xFFD93434, 0xFFC62828), Duo(0xFFB01722, 0xFFB01722, 0xFFC62828)], const Color(0xFF6E0D14), const Color(0xFFFFFFFF)),
        ActTone.green => (const [Duo(0xFF1B8A4B, 0xFF1B8A4B, 0xFF157A3C), Duo(0xFF116335, 0xFF116335, 0xFF157A3C)], const Color(0xFF0A3D20), const Color(0xFFFFFFFF)),
      };

  @override
  Widget build(BuildContext context) {
    final (fill, lip, ink) = _look;
    final on = onTap != null, fg = on ? ink : PC.muted;
    return Padding(
      padding: EdgeInsets.only(bottom: Plain.on ? 0 : 4),
      child: Tap(
        onTap: onTap,
        child: Container(
          height: 48,
          decoration: ShapeDecoration(
            shape: const SlantBorder(slant: 10),
            gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: on ? fill : _off),
            shadows: on ? [OpGlow(color: lip, offset: const Offset(-1, 4))] : null,
          ),
          child: CustomPaint(
            painter: on ? const Emboss(SlantBorder(slant: 10), depth: 4) : null,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: tight ? 9 : 12),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: big ? 32 : (tight ? 22 : 24), color: fg),
                SizedBox(width: tight ? 3 : 8),
                Flexible(child: PFit(Text(label, style: wRow.copyWith(color: fg, fontSize: big ? 22 : 17, fontWeight: FontWeight.w700)), alignment: Alignment.center)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class RowBadge extends StatelessWidget {
  const RowBadge(this.icon, this.color, {super.key, this.size = 28});
  final IconData icon;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: Plain.on ? [color, color] : [Color.lerp(color.pg, const Color(0xFFFFFFFF), .28)!, color.pg]),
        shape: const ChamferShape(cut: 7),
        shadows: const [OpGlow(color: Color(0x80000000), offset: Offset(0, 2), blurRadius: 3)],
      ),
      child: CustomPaint(
        painter: const Emboss(ChamferShape(cut: 7), depth: 2),
        child: Icon(icon, size: size * .66, color: const Color(0xFFFFFFFF), shadows: const [OpTextGlow(color: Color(0x80000000), offset: Offset(0, 1.5), blurRadius: 1)]),
      ));
}

class _Edge extends CustomPainter {
  const _Edge(this.color);
  final Color color;
  @override
  void paint(Canvas c, Size z) =>
      c.drawPath(Path()..addPolygon(Plain.on ? [Offset.zero, const Offset(4, 0), Offset(4, z.height), Offset(0, z.height)] : [const Offset(8, 0), const Offset(13, 0), Offset(5, z.height), Offset(0, z.height)], true),
          Paint()..color = color);
  @override
  bool shouldRepaint(_Edge o) => o.color != color;
}

/// A strip with a coloured edge, a badge and what stands at its end; [line] = the thin gold line below, filled up to [fill].
class LineRow extends StatelessWidget {
  const LineRow({super.key, required this.icon, required this.color, required this.label, this.end, this.onTap, this.height = 40, this.line = false, this.fill, this.sub, this.toggled, this.semantics});
  final IconData icon;
  final Color color;
  final String label;
  final String? sub;
  final Widget? end;
  final VoidCallback? onTap;
  final double height;
  final bool line;
  final double? fill;
  final bool? toggled;
  final String? semantics;

  static const next = Icon(Icons.chevron_right_rounded, size: 24, color: G.gold1);
  static Widget fold(bool open) => Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 24, color: G.gold1);

  @override
  Widget build(BuildContext context) {
    final body = Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: Duo.golden || Plain.on ? WC.row : null,
        gradient: Duo.golden || Plain.on ? null : const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A3668), Color(0xFF151C3A)]),
        shape: SlantBorder(slant: 8, side: Plain.on ? const BorderSide(color: PC.line) : BorderSide.none),
      ),
      child: CustomPaint(
        painter: _Edge(color),
        foregroundPainter: const Emboss(SlantBorder(slant: 8), depth: 2.5, light: .28, gloss: .05),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 14, 0),
          child: Row(children: [
            RowBadge(icon, color),
            const SizedBox(width: 12),
            Expanded(
              child: PFit(Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: wRow),
                if (sub != null) Text(sub!, style: wTiny.copyWith(fontWeight: FontWeight.w400, color: PC.muted)),
              ])),
            ),
            if (end != null) ...[const SizedBox(width: 8), end!],
          ]),
        ),
      ),
    );
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (onTap == null) body else Tap(onTap: onTap, toggled: toggled, label: semantics, child: body),
      if (line) ...[
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: SizedBox(
            height: 2.5,
            child: ColoredBox(
              color: G.gold2.pg.withValues(alpha: .25),
              child: fill == null ? null : FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: fill!.clamp(0.0, 1.0), child: ColoredBox(color: G.gold1.pg)),
            ),
          ),
        ),
      ],
    ]);
  }
}

/// A small notice that takes little room: one picture, one or two lines, and what can be done.
class PopCard extends StatelessWidget {
  const PopCard({super.key, required this.icon, required this.text, this.sub, this.color = PC.orange, this.actions = const []});
  final IconData icon;
  final String text;
  final String? sub;
  final Color color;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: ShapeDecoration(color: WC.row, shape: ChamferShape(cut: 10, side: BorderSide(color: color, width: 1.5))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 24, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(text, style: wRow.copyWith(fontSize: 16)),
                if (sub != null) Text(sub!, style: pSmall),
              ]),
            ),
          ]),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 6),
            if (actions.length > 1 && MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) < 310)
              for (final (i, a) in actions.indexed) ...[if (i > 0) const SizedBox(height: 6), a]
            else
              Row(children: [for (final (i, a) in actions.indexed) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: a)]]),
          ],
        ]),
      );
}
