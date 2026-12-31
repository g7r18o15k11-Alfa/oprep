import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show Duo;

import '../core/catalog.dart';
import '../ui/common.dart';
import '../ui/confetti.dart';
import '../ui/env.dart';
import '../ui/theme.dart';

/// Pause card for fun games.
class PauseOverlay extends StatelessWidget {
  const PauseOverlay({super.key, required this.env, required this.onResume, required this.onHowTo, required this.onExit});
  final ArcadeEnv env;
  final VoidCallback onResume;
  final VoidCallback onHowTo;
  final VoidCallback onExit;
  @override
  Widget build(BuildContext context) {
    final s = env.s;
    return ColoredBox(
      color: const Duo(0xD90B0E14, 0xD90B0E14, 0xD9FFFFFF),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Panel(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.pause_circle_filled_rounded, color: AC.lime, size: 48),
                const SizedBox(height: 6),
                Text(s.t('paused'), textAlign: TextAlign.center, style: h2),
                const SizedBox(height: 14),
                PillButton(label: s.t('btn.resume'), icon: Icons.play_arrow_rounded, onTap: onResume),
                const SizedBox(height: 8),
                GhostButton(label: s.t('btn.howTo'), icon: Icons.help_outline_rounded, onTap: onHowTo),
                const SizedBox(height: 8),
                GhostButton(label: s.t('btn.exit'), icon: Icons.logout_rounded, color: AC.muted, onTap: onExit),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// End-of-play card (score, best, correct/wrong, play again / exit).
class FunResultOverlay extends StatelessWidget {
  const FunResultOverlay({super.key, required this.env, required this.win, required this.onAgain, required this.onExit, this.headline, this.extra = const []});
  final ArcadeEnv env;
  final bool win;
  final String? headline;
  final List<(String, String)> extra;
  final VoidCallback? onAgain;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final prev = env.progress.best[env.gameId] ?? env.previousBest;
    final isBest = env.lastResult?.isBest ?? (env.score > prev);
    final timeUp = env.timeUp;
    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: Duo(0xE00B0E14, 0xE00B0E14, 0xE0FFFFFF))),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Panel(
              padding: const EdgeInsets.all(18),
              border: (win ? AC.lime : AC.orange).withValues(alpha: 0.6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    timeUp ? Icons.timer_off_rounded : (win ? Icons.emoji_events_rounded : Icons.sports_score_rounded),
                    color: win ? AC.gold : AC.orange,
                    size: 54,
                  ),
                  const SizedBox(height: 6),
                  Text(timeUp ? s.t('res.timeUp') : (headline ?? s.t(win ? 'res.great' : 'res.over')), textAlign: TextAlign.center, style: h2),
                  const SizedBox(height: 10),
                  Text(s.t('res.score'), textAlign: TextAlign.center, style: small),
                  Text(
                    '${env.score}',
                    textAlign: TextAlign.center,
                    style: numStyle(48, color: AC.lime),
                  ),
                  if (isBest)
                    Center(
                      child: Chip2(s.t('res.best'), color: AC.gold, icon: Icons.workspace_premium_rounded),
                    )
                  else
                    Text(s.f('res.bestWas', {'n': prev}), textAlign: TextAlign.center, style: tiny),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      StatBox(label: s.t('res.correct'), value: '${env.correct}', color: AC.green),
                      const SizedBox(width: 8),
                      StatBox(label: s.t('res.wrong'), value: '${env.wrong}', color: AC.redText),
                      for (final (l, v) in extra) ...[const SizedBox(width: 8), StatBox(label: l, value: v)],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(s.t('res.noCoins'), textAlign: TextAlign.center, style: tiny),
                  const SizedBox(height: 12),
                  if (onAgain != null && !timeUp) ...[
                    PillButton(label: s.t('btn.playAgain'), icon: Icons.replay_rounded, onTap: onAgain, trailing: _cost()),
                    const SizedBox(height: 8),
                  ],
                  GhostButton(label: s.t('btn.exit'), icon: Icons.logout_rounded, onTap: onExit),
                ],
              ),
            ),
          ),
        ),
        if (win) const Positioned.fill(child: ConfettiBurst(trigger: 1, autoPlay: true)),
      ],
    );
  }

  String? _cost() {
    final c = env.chargePreview?.call(ArcadePlayMode.play) ?? env.info.energyPlay;
    return c == 0 ? env.s.t('cost.free') : env.s.f('cost.n', {'n': c});
  }
}

/// Heart row for Math Dash.
class Hearts extends StatelessWidget {
  const Hearts(this.n, {super.key, this.max = 3});
  final int n;
  final int max;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [for (var i = 0; i < max; i++) Icon(i < n ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: (i < n ? AC.red : AC.faint).pg, size: 24)],
  );
}
