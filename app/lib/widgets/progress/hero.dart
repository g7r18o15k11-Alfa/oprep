
import 'package:material_ui/material_ui.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../fx/fx.dart';
import '../fx/reveal.dart';
import 'achievements.dart';
import 'fill_bar.dart';
import '../sensitive.dart';

/// हीरो कार्ड के लिए सब मान (असली डेटा से — progress.dart भरता है)
class HeroData {
  const HeroData({
    required this.name,
    required this.levelName,
    required this.levelColor,
    required this.levelColorDark,
    required this.fraction,
    required this.coinsToNext,
    required this.nextLevelName,
    required this.earned,
    required this.wallet,
    required this.streak,
    required this.badgesEarned,
    required this.badgesTotal,
    this.rank,
    this.next,
    this.levelUpPlay = 0,
  });
  final String name, levelName;
  final Color levelColor, levelColorDark;
  final double fraction;
  final int? coinsToNext;
  final String? nextLevelName;
  final int earned, wallet, streak, badgesEarned, badgesTotal;

  /// इस सप्ताह की लीडरबोर्ड रैंक (सिर्फ़ जब पहले से आई हुई हो)
  final int? rank;
  final BadgeStatus? next;

  /// नया लेवल — कण-विस्फोट
  final int levelUpPlay;
}

/// सबसे ऊपर का HUD कार्ड: अवतार, लेवल, खाँचेदार XP पट्टी, "अगले लेवल तक X सिक्के", स्ट्रीक की लौ, रैंक, अगला बिल्ला
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.d, required this.s, required this.avatar, this.onCoins, this.onNext, this.onRank});
  final HeroData d;
  final S s;
  final Widget avatar;
  final VoidCallback? onCoins, onNext, onRank;

  @override
  Widget build(BuildContext context) {
    final lite = FxScope.lite(context);
    return Stack(clipBehavior: Clip.none, children: [
      GlassCard(
        accent: d.levelColor,
        chamfer: true,
        glow: true,
        fill: Color.lerp(PX.glass1, d.levelColorDark, .10),
        highlight: d.levelColor,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            // अवतार — पीछे गोल आभा + पतला घेरा
            SizedBox(
              width: 92,
              height: 92,
              child: Stack(alignment: Alignment.center, children: [
                Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [d.levelColor.withValues(alpha: .45), d.levelColor.withValues(alpha: .05), Colors.transparent], stops: const [0, .7, 1]),
                  ),
                ),
                Container(
                  width: 86,
                  height: 86,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: d.levelColor.withValues(alpha: .55), width: 1.5)),
                ),
                avatar,
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Sensitive(child: Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: PX.gold, height: 1.15))),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  _LevelChip(name: d.levelName, c: d.levelColor, dark: d.levelColorDark),
                  if (d.rank != null)
                    _Pod(icon: Icons.leaderboard_rounded, color: PX.blue, text: '#${d.rank}', onTap: onRank),
                ]),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          // XP पट्टी
          Reveal(
            id: 'hero_xp',
            value: d.fraction,
            duration: const Duration(milliseconds: 1100),
            builder: (context, p, from, to) {
              final f = from + (to - from) * fillT(p);
              return SizedBox(
                height: 14,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: HudBarPainter(f, 20, d.levelColor, d.nextLevelColor(context), lite, edgeGlow: p > 0 && p < fillShare ? 1 : 0),
                ),
              );
            },
          ),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: d.coinsToNext == null
                  ? Text(s.t('pg_max_level'), style: const TextStyle(fontSize: 13, color: C.muted, fontWeight: FontWeight.w700))
                  : CountUp(
                      id: 'hero_tonext',
                      value: d.coinsToNext!.toDouble(),
                      format: (v) => s.f('pg_to_next', {'n': v.round(), 'l': d.nextLevelName ?? ''}),
                      style: const TextStyle(fontSize: 13.5, color: C.text, fontWeight: FontWeight.w700),
                    ),
            ),
            Text(s.f('pg_xp_total', {'n': d.earned}), style: numStyle(12, color: C.faint)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _StatPod(icon: Icons.local_fire_department_rounded, color: PX.orange, value: '${d.streak}', label: s.t('pg_streak_days'), flame: d.streak > 0)),
            const SizedBox(width: 8),
            Expanded(child: _StatPod(icon: Icons.monetization_on_rounded, color: PX.gold, value: '${d.wallet}', label: s.t('pg_wallet'), onTap: onCoins)),
            // v0.3.8 (निदेशक): बिल्ले प्रगति-पन्ने पर नहीं दिखते
          ]),
        ]),
      ),
      Positioned(left: -24, top: -30, child: ParticleBurst(play: d.levelUpPlay, color: d.levelColor, size: 150)),
    ]);
  }
}

extension on HeroData {
  Color nextLevelColor(BuildContext context) => Color.lerp(levelColor, Colors.white, .35)!;
}

class _LevelChip extends StatelessWidget {
  const _LevelChip({required this.name, required this.c, required this.dark});
  final String name;
  final Color c, dark;
  @override
  Widget build(BuildContext context) => Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: ShapeDecoration(
          shape: const ChamferBorder(cut: 7, corners: [true, true, true, true]),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(c, Colors.white, .45)!, c, dark]),
          shadows: [BoxShadow(color: c.withValues(alpha: .35), blurRadius: 10)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.shield_rounded, size: 15, color: Color(0xFF1B1405)),
          const SizedBox(width: 4),
          Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF1B1405), height: 1.1)),
        ]),
      );
}

class _Pod extends StatelessWidget {
  const _Pod({required this.icon, required this.color, required this.text, this.onTap});
  final IconData icon;
  final Color color;
  final String text;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(color: PX.tint(color, .18), borderRadius: BorderRadius.circular(99), border: Border.all(color: color.withValues(alpha: .6))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 4),
            Text(text, style: numStyle(13, color: color)),
          ]),
        ),
      );
}

class _StatPod extends StatelessWidget {
  const _StatPod({required this.icon, required this.color, required this.value, required this.label, this.onTap, this.flame = false});
  final IconData icon;
  final Color color;
  final String value, label;
  final VoidCallback? onTap;
  final bool flame;
  @override
  Widget build(BuildContext context) {
    final lite = FxScope.lite(context);
    final base = Icon(icon, size: 22, color: color);
    Widget ic = base;
    if (flame && !lite) {
      // लौ: धीरे-धीरे "साँस" लेती (घड़ी से, 2.4 सेकंड)
      ic = ClockBuilder<int>(
        select: (t) => ((t % 2.4) / 2.4 * 12).floor(),
        still: 6,
        builder: (context, k) {
          final a = (k < 6 ? k : 12 - k) / 6;
          return Container(
            decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: color.withValues(alpha: .25 + .25 * a), blurRadius: 10 + 6 * a)]),
            child: Transform.scale(scale: 1 + .06 * a, child: base),
          );
        },
      );
    }
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: Colors.black.withValues(alpha: .22),
          border: Border.all(color: color.withValues(alpha: .28)),
        ),
        child: Row(children: [
          ic,
          const SizedBox(width: 6),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: numStyle(16, color: C.text))),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: C.muted, height: 1.15)),
            ]),
          ),
        ]),
      ),
    );
  }
}
