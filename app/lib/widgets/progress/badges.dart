import 'package:oprep_style/plain.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import '../share_card.dart';
import '../gfx/ds.dart' show TonalBtn;

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../fx/fx.dart';
import 'achievements.dart';
import 'package:oprep_style/oprep_style.dart' show Duo, G;

/// tier के धातु-रंग: [चमक, मुख्य, गहरा, किनार]
List<Color> tierMetal(BadgeTier t) => switch (t) {
      BadgeTier.bronze => const [Duo(0xFFFFD9B0, 0xFFFFD9B0, 0xFF1457B8), Duo(0xFFD98E4A, 0xFFD98E4A, 0xFF1457B8), Duo(0xFF6E3A12, 0xFF6E3A12, 0xFF1457B8), Duo(0xFFF0B27A, 0xFFF0B27A, 0xFF1457B8)],
      BadgeTier.silver => const [Color(0xFFFFFFFF), Duo(0xFFC9D1DC, 0xFFC9D1DC, 0xFFD5DCE6), Duo(0xFF5E6878, 0xFF5E6878, 0xFF56657A), Duo(0xFFE6EBF2, 0xFFE6EBF2, 0xFFFFFFFF)],
      BadgeTier.gold => const [Duo(0xFFFFF1B8, 0xFFFFF1B8, 0xFF1457B8), Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8), Duo(0xFF8A5A00, 0xFF8A5A00, 0xFF1457B8), Duo(0xFFFFE08A, 0xFFFFE08A, 0xFF1457B8)],
      BadgeTier.diamond => const [Duo(0xFFE6FBFF, 0xFFE6FBFF, 0xFFFFFFFF), Duo(0xFF6CD4FF, 0xFF6CD4FF, 0xFF1457B8), Duo(0xFF1D4E9E, 0xFF1D4E9E, 0xFF1457B8), Duo(0xFFB8F0FF, 0xFFB8F0FF, 0xFF1457B8)],
    };

/// tier का भीतरी रंग (रत्न)
List<Color> tierCore(BadgeTier t) => switch (t) {
      BadgeTier.bronze => const [Duo(0xFFB8682F, 0xFFB8682F, 0xFF1457B8), Duo(0xFF4A230A, 0xFF4A230A, 0xFFFFFFFF)],
      BadgeTier.silver => const [Duo(0xFF7D8AA3, 0xFF7D8AA3, 0xFFB9C4D3), Duo(0xFF232A38, 0xFF232A38, 0xFFFFFFFF)],
      BadgeTier.gold => const [Duo(0xFFE0A21C, 0xFFE0A21C, 0xFF1457B8), Duo(0xFF4F3200, 0xFF4F3200, 0xFFFFFFFF)],
      BadgeTier.diamond => const [Duo(0xFF4F8CFF, 0xFF4F8CFF, 0xFF1457B8), Duo(0xFF1A1450, 0xFF1A1450, 0xFFFFFFFF)],
    };

String tierKey(BadgeTier t) => 'pg_tier_${t.name}';

/// बिल्ले का चित्र: षट्कोण ढाल, धातु की किनार, भीतर रत्न-रंग, ऊपर चमक, बीच में चिह्न।
/// earned = पूरा रंग (+ कभी-कभी चमक की लकीर); progress = नीचे से [fraction] तक रंग, बाक़ी धूसर; locked = धुंधली छाया + 🔒
class BadgeMedal extends StatelessWidget {
  const BadgeMedal({super.key, required this.def, required this.state, this.fraction = 0, this.size = 58, this.shineOffset = 0, this.shine = true});
  final BadgeDef def;
  final BadgeState state;
  final double fraction;
  final double size;

  /// अलग बिल्ले अलग समय चमकें
  final double shineOffset;
  final bool shine;

  static const _cycle = 7.0, _sweep = 1.1;

  @override
  Widget build(BuildContext context) {
    final lite = FxScope.lite(context);
    Widget paint(double sh) => CustomPaint(
          size: Size(size, size * 1.1),
          painter: BadgePainter(def: def, state: state, fraction: fraction, lite: lite, shine: sh),
        );
    if (state != BadgeState.earned || !shine) return RepaintBoundary(child: paint(-1));
    return RepaintBoundary(
      child: ClockBuilder<int>(
        select: (t) {
          final ph = (t + shineOffset) % _cycle;
          return ph > _sweep ? -1 : (ph / _sweep * 30).round();
        },
        still: -1,
        builder: (context, step) => paint(step < 0 ? -1 : step / 30),
      ),
    );
  }
}

Path badgeHex(Rect r) {
  final w = r.width, h = r.height, x = r.left, y = r.top;
  return Path()
    ..moveTo(x + w * .5, y)
    ..lineTo(x + w * .94, y + h * .24)
    ..lineTo(x + w * .94, y + h * .70)
    ..lineTo(x + w * .5, y + h)
    ..lineTo(x + w * .06, y + h * .70)
    ..lineTo(x + w * .06, y + h * .24)
    ..close();
}

class BadgePainter extends CustomPainter {
  BadgePainter({required this.def, required this.state, required this.fraction, required this.lite, this.shine = -1});
  final BadgeDef def;
  final BadgeState state;
  final double fraction;
  final bool lite;

  /// -1 = कोई चमक नहीं; 0..1 = चमक की लकीर की जगह
  final double shine;

  /// सादा रूप: मिला = भरा नीला गोला, चल रहा = चारों ओर नीली रेखा, बंद = स्लेटी घेरा
  void _plain(Canvas canvas, Size s, bool earned, bool locked) {
    final c = s.center(Offset.zero), r = s.shortestSide * .43;
    canvas.drawCircle(c, r, Paint()..color = earned ? Plain.blue : (locked ? Plain.grey : Plain.tint));
    if (!earned) {
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s.width * .05
        ..color = Plain.line;
      canvas.drawCircle(c, r, line);
      final f = fraction.clamp(0.0, 1.0);
      if (!locked && f > 0) canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 2 * math.pi * f, false, line..color = Plain.blue);
    }
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(def.icon.codePoint),
        style: TextStyle(fontFamily: def.icon.fontFamily, package: def.icon.fontPackage, fontSize: s.width * .42, color: earned ? Plain.white : (locked ? Plain.edge : Plain.blue)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size s) {
    final metal = tierMetal(def.tier);
    final core = tierCore(def.tier);
    final earned = state == BadgeState.earned;
    final locked = state == BadgeState.locked;
    if (Plain.on) {
      _plain(canvas, s, earned, locked);
      return;
    }
    final outer = Rect.fromLTWH(s.width * .04, s.height * .03, s.width * .92, s.height * .92);
    final outerP = badgeHex(outer);
    final rim = s.width * .085;
    final inner = outer.deflate(rim);
    final innerP = badgeHex(inner);

    // 1) बाहर की आभा (सिर्फ़ मिले हुए)
    if (earned && !lite) {
      canvas.drawPath(outerP, Paint()..color = metal[1].withValues(alpha: .42)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    }
    // 2) धातु की किनार
    if (locked) {
      // धुंधली छाया — पर किनार पर tier का हल्का रंग (क्या मिल सकता है, इसकी झलक)
      canvas.drawPath(outerP, Paint()..shader = ui.Gradient.linear(outer.topCenter, outer.bottomCenter, [Color.lerp(const Duo(0xFF1B212C, 0xFF1B212C, 0xFFFFFFFF), metal[1], .16)!, const Duo(0xFF151A23, 0xFF151A23, 0xFFFFFFFF)]));
      canvas.drawPath(
          outerP,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3
            ..color = metal[1].withValues(alpha: .32));
    } else {
      final cols = earned ? [metal[0], metal[1], metal[2], metal[3], metal[1]] : const [Duo(0xFF9AA3B2, 0xFF9AA3B2, 0xFFB9C4D3), Duo(0xFF5B6372, 0xFF5B6372, 0xFF56657A), Duo(0xFF2B313C, 0xFF2B313C, 0xFF56657A), Duo(0xFF7D8696, 0xFF7D8696, 0xFFB9C4D3), Duo(0xFF5B6372, 0xFF5B6372, 0xFF56657A)];
      canvas.drawPath(
          outerP,
          Paint()
            ..shader = ui.Gradient.sweep(outer.center, cols, const [0, .3, .55, .8, 1], TileMode.clamp, -math.pi / 2, 3 * math.pi / 2));
      // किनार पर बारीक धार
      canvas.drawPath(
          outerP,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = Colors.white.withValues(alpha: earned ? .55 : .2));
    }
    // 3) भीतर: रत्न
    if (locked) {
      canvas.drawPath(innerP, Paint()..color = const Duo(0xFF10141B, 0xFF10141B, 0xFFFFFFFF));
    } else {
      // धूसर आधार
      canvas.drawPath(innerP, Paint()..shader = ui.Gradient.radial(inner.center.translate(0, -inner.height * .2), inner.width * .8, const [Duo(0xFF4A5160, 0xFF4A5160, 0xFF56657A), Duo(0xFF1A1F28, 0xFF1A1F28, 0xFFFFFFFF)]));
      final f = earned ? 1.0 : fraction.clamp(0.0, 1.0);
      if (f > 0) {
        canvas.save();
        canvas.clipPath(innerP);
        final fillTop = inner.bottom - inner.height * f;
        canvas.clipRect(Rect.fromLTRB(inner.left, fillTop, inner.right, inner.bottom));
        canvas.drawPath(
            innerP,
            Paint()
              ..shader = ui.Gradient.radial(inner.center.translate(-inner.width * .15, -inner.height * .25), inner.width * .95,
                  [opShade(core[0], Colors.white, .25), core[0], core[1]], [0, .45, 1]));
        if (!earned) {
          // तरल की सतह — चमकती रेखा
          canvas.drawLine(Offset(inner.left, fillTop), Offset(inner.right, fillTop), Paint()..color = metal[0].withValues(alpha: .8)..strokeWidth = 1.4);
        }
        canvas.restore();
      }
      // भीतर की किनार-छाया
      canvas.drawPath(
          innerP,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = Colors.black.withValues(alpha: .45));
      // 4) ऊपर की चमक (काँच)
      canvas.save();
      canvas.clipPath(innerP);
      canvas.drawOval(
          Rect.fromLTWH(inner.left - inner.width * .1, inner.top - inner.height * .35, inner.width * 1.2, inner.height * .75),
          Paint()
            ..shader = ui.Gradient.linear(inner.topCenter, inner.center,
                [Colors.white.withValues(alpha: earned ? .30 : .12), Colors.white.withValues(alpha: 0)]));
      // 5) चमक की लकीर
      if (earned && shine >= 0) {
        final x = inner.left - inner.width * .6 + inner.width * 2.2 * shine;
        final band = Path()
          ..moveTo(x, inner.top - 4)
          ..lineTo(x + inner.width * .22, inner.top - 4)
          ..lineTo(x - inner.width * .18, inner.bottom + 4)
          ..lineTo(x - inner.width * .40, inner.bottom + 4)
          ..close();
        canvas.drawPath(band, Paint()..color = Colors.white.withValues(alpha: .42));
      }
      canvas.restore();
    }
    // 6) चिह्न
    final iconSize = s.width * .40;
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(def.icon.codePoint),
        style: TextStyle(
          fontFamily: def.icon.fontFamily,
          package: def.icon.fontPackage,
          fontSize: iconSize,
          color: locked ? Colors.white.withValues(alpha: .16) : (earned ? Colors.white : const Duo(0xFFC6CCD6, 0xFFC6CCD6, 0xFFD5DCE6)),
          shadows: earned ? [OpTextGlow(color: core[1], blurRadius: 4, offset: const Offset(0, 1.5))] : null,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, inner.center - Offset(tp.width / 2, tp.height / 2 + inner.height * .02));
    // 7) tier के रत्न-बिंदु (नीचे के कोने पर)
    if (!locked) {
      final pips = def.tier.index + 1;
      final y = outer.bottom - s.height * .11;
      for (var k = 0; k < pips; k++) {
        final x = outer.center.dx + (k - (pips - 1) / 2) * s.width * .1;
        final d = Path()
          ..moveTo(x, y - 3)
          ..lineTo(x + 2.6, y)
          ..lineTo(x, y + 3)
          ..lineTo(x - 2.6, y)
          ..close();
        canvas.drawPath(d, Paint()..color = earned ? metal[0] : Colors.white.withValues(alpha: .35));
      }
    }
    // 8) ताला
    if (locked) {
      final c = Offset(outer.right - s.width * .14, outer.bottom - s.height * .16);
      final r = s.width * .13;
      canvas.drawCircle(c, r, Paint()..color = const Duo(0xFF2A3140, 0xFF2A3140, 0xFF56657A));
      canvas.drawCircle(
          c,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = Colors.white.withValues(alpha: .25));
      final lk = TextPainter(
        text: TextSpan(
            text: String.fromCharCode(Icons.lock_rounded.codePoint),
            style: TextStyle(fontFamily: Icons.lock_rounded.fontFamily, fontSize: r * 1.25, color: const Duo(0xFFA7AFBC, 0xFFA7AFBC, 0xFFB9C4D3))),
        textDirection: TextDirection.ltr,
      )..layout();
      lk.paint(canvas, c - Offset(lk.width / 2, lk.height / 2));
    }
  }

  @override
  bool shouldRepaint(BadgePainter o) => o.shine != shine || o.state != state || o.fraction != fraction || o.def != def || o.lite != lite;
}

/// "2 दिसंबर" जैसा छोटा दिन
String shortDate(S s, String day) {
  final d = DateTime.tryParse(day);
  if (d == null) return day;
  final m = s.t('mo_${d.month}');
  return '${d.day} ${m.length > 4 && s.lang == 'en' ? m.substring(0, 3) : m}';
}

/// बिल्लों की गैलरी (सब बिल्ले हमेशा दिखते हैं — मिले, अधूरे, बंद)
class BadgeGallery extends StatelessWidget {
  const BadgeGallery({super.key, required this.badges, required this.s, required this.onTap});
  final List<BadgeStatus> badges;
  final S s;
  final void Function(BadgeStatus b) onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth < 300 ? 3 : 4;
      const gap = 8.0;
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(spacing: gap, runSpacing: 14, children: [
        for (final (i, b) in badges.indexed)
          SizedBox(
            width: w,
            child: _BadgeCell(b: b, s: s, index: i, onTap: () => onTap(b)),
          ),
      ]);
    });
  }
}

class _BadgeCell extends StatelessWidget {
  const _BadgeCell({required this.b, required this.s, required this.index, required this.onTap});
  final BadgeStatus b;
  final S s;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final metal = tierMetal(b.def.tier);
    final st = b.state;
    final status = switch (st) {
      BadgeState.earned => Row(mainAxisSize: MainAxisSize.min, children: [
          if (b.date == null) ...[Icon(Icons.check_circle_rounded, size: 12, color: metal[1]), const SizedBox(width: 3)],
          Flexible(
            child: Text(b.date == null ? s.t('pg_earned') : shortDate(s, b.date!),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: metal[1], height: 1.1), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ]),
      BadgeState.progress => Text(b.countLabel, style: numStyle(11.5, color: PX.violet)),
      BadgeState.locked => Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.lock_rounded, size: 11, color: C.faint),
          const SizedBox(width: 2),
          Flexible(child: Text(s.t('pg_bq_${b.def.id}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: C.faint, height: 1.1))),
        ]),
    };
    return Semantics(
      button: true,
      label: '${s.t('pg_b_${b.def.id}')}, ${s.t(tierKey(b.def.tier))}',
      child: InkWell(
        borderRadius: opRadius(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            BadgeMedal(def: b.def, state: st, fraction: b.fraction, size: 56, shineOffset: index * 1.7),
            const SizedBox(height: 4),
            SizedBox(
              height: 30,
              child: Text(s.t('pg_b_${b.def.id}'),
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, height: 1.2, fontWeight: FontWeight.w700, color: st == BadgeState.locked ? C.faint : C.text)),
            ),
            const SizedBox(height: 2),
            status,
          ]),
        ),
      ),
    );
  }
}

/// बिल्ले पर छूने से: बड़ा चित्र, कैसे मिलेगा, अभी की प्रगति
Future<void> showBadgePopup(BuildContext context, BadgeStatus b, S s) {
  final fx = FxScope.maybeOf(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: s.t('ok'),
    barrierColor: Colors.black.withValues(alpha: .72),
    transitionDuration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ? Duration.zero : const Duration(milliseconds: 320),
    pageBuilder: (c, a1, a2) => fx == null ? BadgePopup(b: b, s: s) : FxScope(liteMode: fx.liteMode, reduceMotion: fx.reduceMotion, clock: fx.clock, child: BadgePopup(b: b, s: s)),
    transitionBuilder: (c, a, a2, child) => FadeTransition(
      opacity: a,
      child: ScaleTransition(scale: Tween(begin: .86, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: child),
    ),
  );
}

class BadgePopup extends StatelessWidget {
  const BadgePopup({super.key, required this.b, required this.s});
  final BadgeStatus b;
  final S s;

  @override
  Widget build(BuildContext context) {
    final metal = tierMetal(b.def.tier);
    final st = b.state;
    final accent = st == BadgeState.locked ? C.muted : G.readable(metal[1]);
    final statusText = switch (st) {
      BadgeState.earned => b.date == null ? s.t('pg_earned') : s.f('pg_earned_on', {'d': shortDate(s, b.date!)}),
      BadgeState.progress => s.f('pg_progress_n', {'c': b.countLabel}),
      BadgeState.locked => s.t('pg_locked'),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Material(
            type: MaterialType.transparency,
            child: GlassCard(
              accent: accent,
              chamfer: true,
              glow: true,
              solid: true,
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  _TierChip(tier: b.def.tier, s: s),
                  const Spacer(),
                  IconButton(
                    tooltip: s.t('ok'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: C.muted),
                  ),
                ]),
                SizedBox(
                  height: 168,
                  child: Stack(alignment: Alignment.center, children: [
                    if (st == BadgeState.earned)
                      Container(
                        width: 170,
                        height: 170,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle, // oval-ok: बिल्ले के पीछे की गोल आभा (बटन नहीं)
                          gradient: OpRadial(colors: [metal[1].withValues(alpha: .35), metal[1].withValues(alpha: 0)]),
                        ),
                      ),
                    BadgeMedal(def: b.def, state: st, fraction: b.fraction, size: 132),
                    if (st == BadgeState.earned) ParticleBurst(play: 1, color: metal[1], size: 200),
                  ]),
                ),
                const SizedBox(height: 6),
                Text(s.t('pg_b_${b.def.id}'),
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: st == BadgeState.locked || Duo.light ? C.text : metal[0], height: 1.2)),
                const SizedBox(height: 4),
                Text(statusText, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: accent)),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: G.hi.withValues(alpha: .04), borderRadius: opRadius(12), border: Border.all(color: G.hi.withValues(alpha: .08))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.t('pg_how_earn'), style: const TextStyle(fontSize: 12.5, color: C.faint, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(s.t('pg_bh_${b.def.id}'), style: const TextStyle(fontSize: 15.5, color: C.text, height: 1.4, fontWeight: FontWeight.w600)),
                  ]),
                ),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: opRadius(99), // oval-ok: प्रगति-पट्टी
                      child: SizedBox(
                        height: 10,
                        child: CustomPaint(painter: HudBarPainter(b.fraction, 12, st == BadgeState.earned ? metal[1] : PX.violet, st == BadgeState.earned ? metal[0] : PX.pink, FxScope.lite(context))),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  st == BadgeState.earned ? Icon(Icons.check_circle_rounded, color: accent, size: 22) : Text(b.countLabel, style: numStyle(15, color: accent)),
                ]),
                // v0.3.3 कमाया बिल्ला → शेयर-कार्ड
                if (st == BadgeState.earned) ...[
                  const SizedBox(height: 12),
                  TonalBtn(s.t('sc_share'), key: const ValueKey('badge_share'), color: accent, icon: Icons.share_rounded, onPressed: () {
                    Navigator.pop(context);
                    shareAchievement(context, ShareAch.badge(name: s.t('pg_b_${b.def.id}')));
                  }),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _TierChip extends StatelessWidget {
  const _TierChip({required this.tier, required this.s});
  final BadgeTier tier;
  final S s;
  @override
  Widget build(BuildContext context) {
    final m = tierMetal(tier);
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: ShapeDecoration(
        shape: const ChamferBorder(cut: 6, corners: [true, true, true, true]),
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [m[0], m[1], m[2]]),
      ),
      alignment: Alignment.center,
      child: Text(s.t(tierKey(tier)), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Plain.on ? G.onFill(m[1]) : const Duo(0xFF1B1405, 0xFF1B1405, 0xFF17212F))),
    );
  }
}
