
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show SlantBorder;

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

/// सबसे ऊपर का गेम-जैसा प्रोफ़ाइल-हेडर (निदेशक 19 दिसं, v0.5.0: कम ऊँचा, इंटरैक्टिव):
/// अवतार · नाम · लेवल-चिप · रैंक · स्ट्रीक की लौ; नीचे सुनहरी XP पट्टी + "अगले लेवल तक X" + बटुआ।
/// छूना: कार्ड/बटुआ → [onCoins] (सिक्का-हब), रैंक → [onRank], स्ट्रीक → [onStreak]। केवल असली डेटा।
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.d, required this.s, required this.avatar, this.onCoins, this.onNext, this.onRank, this.onStreak});
  final HeroData d;
  final S s;
  final Widget avatar;
  final VoidCallback? onCoins, onNext, onRank, onStreak;

  @override
  Widget build(BuildContext context) {
    final lite = FxScope.lite(context);
    return Stack(clipBehavior: Clip.none, children: [
      GlassCard(
        key: const ValueKey('pg_hero'),
        accent: PX.gold,
        chamfer: true,
        glow: true,
        fill: Color.lerp(PX.glass1, d.levelColorDark, .10),
        highlight: d.levelColor,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        onTap: onCoins,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            // अवतार — पीछे गोल आभा + पतला घेरा
            SizedBox(
              width: 58,
              height: 58,
              child: Stack(alignment: Alignment.center, children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [d.levelColor.withValues(alpha: .45), d.levelColor.withValues(alpha: .05), Colors.transparent], stops: const [0, .7, 1]),
                    border: Border.all(color: d.levelColor.withValues(alpha: .55), width: 1.5),
                  ),
                ),
                avatar,
              ]),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Sensitive(child: Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: PX.gold, height: 1.15))),
                const SizedBox(height: 4),
                Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  _LevelChip(name: d.levelName, c: d.levelColor, dark: d.levelColorDark),
                  if (d.rank != null) _Pod(key: const ValueKey('pg_rank'), icon: Icons.leaderboard_rounded, color: PX.gold, text: '#${d.rank}', onTap: onRank),
                ]),
              ]),
            ),
            const SizedBox(width: 6),
            _Flame(key: const ValueKey('pg_streak'), streak: d.streak, label: s.t('pg_streak_days'), onTap: onStreak),
          ]),
          const SizedBox(height: 8),
          // XP पट्टी — हमेशा सुनहरी (रंग-अर्थ: सुनहरा = सिक्के/रैंक)
          Reveal(
            id: 'hero_xp',
            value: d.fraction,
            duration: const Duration(milliseconds: 1100),
            builder: (context, p, from, to) {
              final f = from + (to - from) * fillT(p);
              return SizedBox(
                height: 12,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: HudBarPainter(f, 20, PX.goldDeep, PX.goldLight, lite, edgeGlow: p > 0 && p < fillShare ? 1 : 0),
                ),
              );
            },
          ),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(
              child: d.coinsToNext == null
                  ? Text(s.t('pg_max_level'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: C.muted, fontWeight: FontWeight.w700))
                  : CountUp(
                      id: 'hero_tonext',
                      value: d.coinsToNext!.toDouble(),
                      format: (v) => s.f('pg_to_next', {'n': v.round(), 'l': d.nextLevelName ?? ''}),
                      style: const TextStyle(fontSize: 12.5, color: C.text, fontWeight: FontWeight.w700, height: 1.2),
                    ),
            ),
            const SizedBox(width: 6),
            _Pod(key: const ValueKey('pg_wallet'), icon: Icons.monetization_on_rounded, color: PX.gold, text: '${d.wallet}', onTap: onCoins),
          ]),
        ]),
      ),
      Positioned(left: -24, top: -30, child: ParticleBurst(play: d.levelUpPlay, color: d.levelColor, size: 150)),
    ]);
  }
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
  const _Pod({super.key, required this.icon, required this.color, required this.text, this.onTap});
  final IconData icon;
  final Color color;
  final String text;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: ShapeDecoration(shape: SlantBorder(slant: 6, side: BorderSide(color: color.withValues(alpha: .6))), color: PX.tint(color, .18)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 4),
            Text(text, style: numStyle(13, color: color)),
          ]),
        ),
      );
}

/// स्ट्रीक: लौ + दिन (धीरे "साँस" लेती लौ — पन्ने का अकेला लगातार लूप; lite में स्थिर)
class _Flame extends StatelessWidget {
  const _Flame({super.key, required this.streak, required this.label, this.onTap});
  final int streak;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final lite = FxScope.lite(context);
    const color = PX.orange;
    final on = streak > 0;
    final base = Icon(Icons.local_fire_department_rounded, size: 22, color: on ? color : C.faint);
    Widget ic = base;
    if (on && !lite) {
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
    return Semantics(
      button: onTap != null,
      label: '$streak $label',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 52, maxWidth: 76),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: ShapeDecoration(shape: SlantBorder(slant: 6, side: BorderSide(color: color.withValues(alpha: on ? .5 : .2))), color: Colors.black.withValues(alpha: .22)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [ic, const SizedBox(width: 2), Text('$streak', style: numStyle(16, color: on ? Colors.white : C.muted))]),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: C.muted, height: 1.1)),
          ]),
        ),
      ),
    );
  }
}
