import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show SlantBorder, G;

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../gfx/game.dart' show GoldCoin;
import '../fx/fx.dart';
import '../fx/reveal.dart';
import '../player/player.dart';
import 'achievements.dart';
import 'fill_bar.dart';

/// छात्र-कार्ड के लिए सब मान (असली डेटा से — progress.dart भरता है)
class HeroData {
  const HeroData({
    required this.fraction,
    required this.coinsToNext,
    required this.nextLevelName,
    required this.wallet,
    required this.streak,
    required this.levelColor,
    this.rank,
    this.next,
    this.levelUpPlay = 0,
  });
  final double fraction;
  final int? coinsToNext;
  final String? nextLevelName;
  final int wallet, streak;
  final Color levelColor;

  /// इस सप्ताह की लीडरबोर्ड रैंक (सिर्फ़ जब पहले से आई हुई हो)
  final int? rank;
  final BadgeStatus? next;

  /// नया लेवल — कण-विस्फोट
  final int levelUpPlay;
}

/// प्रोग्रेस रिपोर्ट का "छात्र-कार्ड" (कैरेक्टर-शीट का सिर): साझा [PlayerBadge] (large — षट्कोण अवतार, "लेवल N", नाम बड़ा,
/// ID, रैंक) बीच में · दाएँ स्ट्रीक की आग + संगीत बटन · नीचे सुनहरी XP पट्टी (0 से भरती) + "अगले लेवल तक X" + बटुआ + रैंक।
/// छूना: बैज → [onProfile], बटुआ/XP → [onCoins], रैंक → [onRank], आग → [onStreak]। ऊपरी नाम/सिक्के शेल की PlayerBar में
/// भी हैं, पर यहाँ बड़ा बैज कार्ड का हिस्सा है (निदेशक: "प्रोग्रेस रिपोर्ट का ऊपरी कार्ड" = PlayerBadge large)।
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.d,
    required this.s,
    required this.badge,
    this.onCoins,
    this.onRank,
    this.onStreak,
    this.onProfile,
  });
  final HeroData d;
  final S s;
  final PlayerBadgeData badge;
  final VoidCallback? onCoins, onRank, onStreak, onProfile;

  @override
  Widget build(BuildContext context) {
    final lite = FxScope.lite(context);
    return Stack(clipBehavior: Clip.none, children: [
      GlassCard(
        key: const ValueKey('pg_hero'),
        accent: PX.gold,
        chamfer: true,
        glow: true,
        fill: Plain.on ? Plain.white : Color.lerp(PX.glass1, d.levelColor, .10),
        highlight: d.levelColor,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(
              child: Center(
                child: PlayerBadge(
                  key: const ValueKey('pg_badge'),
                  data: badge,
                  size: PlayerBadgeSize.large,
                  showCoins: false,
                  onTap: onProfile,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Column(mainAxisSize: MainAxisSize.min, children: [
              _Flame(key: const ValueKey('pg_streak'), streak: d.streak, label: s.t('pg_streak_days'), onTap: onStreak),
            ]),
          ]),
          const SizedBox(height: 6),
          // XP पट्टी — हमेशा सुनहरी (रंग-अर्थ: सुनहरा = सिक्के/रैंक)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onCoins,
            child: Reveal(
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
          ),
          const SizedBox(height: 4),
          Row(children: [
            if (d.coinsToNext != null) const Padding(padding: EdgeInsets.only(right: 5), child: GoldCoin(size: 14)),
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
            if (d.rank != null) ...[
              _Pod(key: const ValueKey('pg_rank'), icon: Icons.leaderboard_rounded, color: PX.gold, text: '#${d.rank}', onTap: onRank),
              const SizedBox(width: 5),
            ],
            _Pod(key: const ValueKey('pg_wallet'), icon: Icons.monetization_on_rounded, color: PX.gold, text: '${d.wallet}', onTap: onCoins, coin: true),
          ]),
        ]),
      ),
      Positioned(left: -24, top: -30, child: IgnorePointer(child: ParticleBurst(play: d.levelUpPlay, color: d.levelColor, size: 150))),
    ]);
  }
}

/// संगीत चालू/बंद — छोटा तिरछा बटन (40 dp छूने का क्षेत्र)
class MusicToggle extends StatelessWidget {
  const MusicToggle({super.key, required this.on, required this.onTap, required this.label});
  final bool on;
  final VoidCallback onTap;
  final String label;
  @override
  Widget build(BuildContext context) {
    final fg = on ? C.hi : C.text;
    return Semantics(
      button: true,
      toggled: on,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            widthFactor: 1,
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 8, side: BorderSide(color: (on ? PX.violet : C.faint).withValues(alpha: .9), width: 1.2)),
                gradient: on ? OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(PX.violet, .7), G.deep(PX.violet, .35)]) : null,
                color: on ? null : const Duo(0xFF1A2130, 0xFFF3F6FA),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(on ? Icons.music_note_rounded : Icons.music_off_rounded, size: 17, color: fg),
                  const SizedBox(width: 5),
                  Text(label, maxLines: 1, style: TextStyle(fontSize: 13, height: 1.1, fontWeight: FontWeight.w800, color: fg)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Pod extends StatelessWidget {
  const _Pod({super.key, required this.icon, required this.color, required this.text, this.onTap, this.coin = false});
  final IconData icon;

  /// आइकन की जगह ऐप वाला सुनहरा सिक्का (निदेशक, 27 दिसं)
  final bool coin;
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
            if (coin) const GoldCoin(size: 14) else Icon(icon, size: 15, color: color),
            const SizedBox(width: 4),
            Text(text, style: numStyle(13, color: color)),
          ]),
        ),
      );
}

/// स्ट्रीक: लौ + दिन (धीरे "साँस" लेती लौ — साझा घड़ी; lite/reduce में स्थिर)
class _Flame extends StatelessWidget {
  const _Flame({super.key, required this.streak, required this.label, this.onTap});
  final int streak;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    const color = PX.orange;
    final on = streak > 0;
    final base = Icon(Icons.local_fire_department_rounded, size: 22, color: on ? color : C.faint);
    Widget ic = base;
    if (on) {
      ic = ClockBuilder<int>(
        select: (t) => ((t % 2.4) / 2.4 * 12).floor(),
        still: 6,
        builder: (context, k) {
          final a = (k < 6 ? k : 12 - k) / 6;
          return Transform.scale(scale: 1 + .08 * a, child: Icon(Icons.local_fire_department_rounded, size: 22, color: Color.lerp(color, G.gold1, .35 * a)));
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
          width: 52,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          decoration: ShapeDecoration(
            shape: SlantBorder(slant: 6, side: BorderSide(color: color.withValues(alpha: on ? .6 : .2))),
            gradient: on ? OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(color, .5), G.deep(color, .22)]) : null,
            color: on ? null : Colors.black.withValues(alpha: .22),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [ic, const SizedBox(width: 1), Text('$streak', style: numStyle(16, color: on ? C.hi : C.muted))])),
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: const TextStyle(fontSize: 10, color: C.muted, height: 1.1))),
          ]),
        ),
      ),
    );
  }
}
