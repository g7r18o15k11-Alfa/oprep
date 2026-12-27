import 'package:oprep_style/plain.dart';
import 'dart:math' as math;

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import 'catalog.dart';
import 'colors.dart';
import 'icons.dart';
import 'levels.dart';
import 'strings.dart';
import 'warrior_avatar.dart';
import 'warrior_painter.dart' show AvatarFraming;

/// Shows the full-screen level-up celebration. Completes when the student taps the button.
///
/// ```dart
/// if (LevelSystem.didLevelUp(before, after)) {
///   await showLevelUp(context, level: LevelSystem.levelFor(after),
///       from: LevelSystem.levelFor(before), equipped: equipped, lang: lang);
/// }
/// ```
Future<void> showLevelUp(
  BuildContext context, {
  required WarriorLevel level,
  WarriorLevel? from,
  Set<String> equipped = const {},
  String lang = 'hi',
  int legendStars = 0,
  bool haptic = true,
}) {
  if (haptic) HapticFeedback.mediumImpact();
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Plain.on ? Plain.white : Colors.black.withValues(alpha: 0.82),
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (ctx, _, _) => LevelUpCelebration(
      level: level,
      from: from,
      equipped: equipped,
      lang: lang,
      legendStars: legendStars,
      onClose: () => Navigator.of(ctx).pop(),
    ),
    transitionBuilder: (_, anim, _, child) => FadeTransition(opacity: anim, child: child),
  );
}

/// The celebration content (can also be embedded directly).
class LevelUpCelebration extends StatefulWidget {
  const LevelUpCelebration({
    super.key,
    required this.level,
    this.from,
    this.equipped = const {},
    this.lang = 'hi',
    this.legendStars = 0,
    this.onClose,
    this.animate = true,
  });

  final WarriorLevel level;

  /// Previous level; used to list newly unlocked shop items.
  final WarriorLevel? from;
  final Set<String> equipped;
  final String lang;
  final int legendStars;
  final VoidCallback? onClose;

  /// false = final frame, no motion (tests / reduced motion).
  final bool animate;

  @override
  State<LevelUpCelebration> createState() => _LevelUpCelebrationState();
}

class _LevelUpCelebrationState extends State<LevelUpCelebration> with TickerProviderStateMixin {
  AnimationController? _intro;
  AnimationController? _loop;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.animate && !reduce && _intro == null) {
      _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();
      _loop = AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat();
    }
  }

  @override
  void dispose() {
    _intro?.dispose();
    _loop?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listen = Listenable.merge([if (_intro != null) _intro, if (_loop != null) _loop]);
    return AnimatedBuilder(animation: listen, builder: (context, _) => _content(context));
  }

  Widget _content(BuildContext context) {
    final s = AvatarStrings(widget.lang);
    final info = LevelSystem.info(widget.level);
    final intro = _intro?.value ?? 1.0;
    final loop = _loop?.value ?? 0.08;
    double seg(double a, double b, [Curve curve = Curves.easeOutBack]) =>
        curve.transform(((intro - a) / (b - a)).clamp(0.0, 1.0));
    final unlocked = widget.from == null ? const <ShopItem>[] : ShopCatalog.newlyUnlocked(widget.from!, widget.level);

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!Plain.on) CustomPaint(painter: _RaysPainter(color: info.bright, turn: loop, intro: seg(0, 0.5, Curves.easeOut))),
          if (!Plain.on) CustomPaint(painter: _ConfettiPainter(t: loop, intro: intro)),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.scale(
                      scale: 0.3 + 0.7 * seg(0, 0.35, Curves.elasticOut),
                      child: Opacity(
                        opacity: seg(0, 0.15, Curves.linear),
                        child: ShaderMask(
                          shaderCallback: (r) => OpLinear(
                            colors: Plain.on ? const [Plain.blue, Plain.blue, Plain.blue] : [Colors.white, info.color, AvatarColors.gold],
                          ).createShader(r),
                          child: Text(
                            s.t('level_up'),
                            textAlign: TextAlign.center,
                            style: AvatarText.num(44, color: G.hi).copyWith(letterSpacing: 1.5),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Opacity(
                      opacity: seg(0.15, 0.4, Curves.linear),
                      child: LevelBadge(level: widget.level, size: 64, showName: true, lang: widget.lang, legendStars: widget.legendStars),
                    ),
                    const SizedBox(height: 4),
                    Transform.scale(
                      scale: 0.5 + 0.5 * seg(0.2, 0.6),
                      child: Opacity(
                        opacity: seg(0.2, 0.35, Curves.linear),
                        child: WarriorAvatar(
                          level: widget.level,
                          equipped: widget.equipped,
                          size: 230,
                          framing: AvatarFraming.full,
                          legendStars: widget.legendStars,
                          lang: widget.lang,
                          animate: widget.animate,
                        ),
                      ),
                    ),
                    Opacity(
                      opacity: seg(0.45, 0.7, Curves.linear),
                      child: Text(
                        s.f('now_you_are', {'level': info.name(widget.lang)}),
                        textAlign: TextAlign.center,
                        style: AvatarText.t(22, weight: FontWeight.w800),
                      ),
                    ),
                    if (unlocked.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Opacity(
                        opacity: seg(0.6, 0.85, Curves.linear),
                        child: Column(
                          children: [
                            Text(s.t('new_unlocked'), style: AvatarText.t(15, color: AvatarColors.muted)),
                            const SizedBox(height: 8),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: [for (final it in unlocked) _UnlockChip(item: it, lang: widget.lang)],
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    Opacity(
                      opacity: seg(0.7, 1.0, Curves.linear),
                      child: SizedBox(
                        width: 240,
                        height: Plain.on ? 36 : 56,
                        child: FilledButton(
                          onPressed: widget.onClose,
                          style: FilledButton.styleFrom(
                            backgroundColor: AvatarColors.lime,
                            foregroundColor: AvatarColors.bg,
                            shape: RoundedRectangleBorder(borderRadius: opRadius(16)),
                            textStyle: AvatarText.t(19, weight: FontWeight.w800),
                          ),
                          child: Text(s.t('great')),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnlockChip extends StatelessWidget {
  const _UnlockChip({required this.item, required this.lang});
  final ShopItem item;
  final String lang;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
        decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: AvatarColors.line)), color: AvatarColors.card),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: opRadius(10),
              child: ColoredBox(color: AvatarColors.card2, child: ItemPreview(itemId: item.id, width: 44, height: 40)),
            ),
            const SizedBox(width: 8),
            Text(item.name(lang), style: AvatarText.t(14, weight: FontWeight.w700)),
          ],
        ),
      );
}

class _RaysPainter extends CustomPainter {
  _RaysPainter({required this.color, required this.turn, required this.intro});
  final Color color;
  final double turn;
  final double intro;

  @override
  void paint(Canvas c, Size s) {
    final o = Offset(s.width / 2, s.height * 0.42);
    final r = math.max(s.width, s.height) * 0.9 * intro;
    c.drawCircle(o, r * 0.45, Paint()
      ..shader = OpRadial(colors: [color.withValues(alpha: 0.45), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: o, radius: r * 0.45)));
    const n = 14;
    final paint = Paint()
      ..shader = OpRadial(colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: o, radius: r));
    for (var i = 0; i < n; i++) {
      final a = turn * 2 * math.pi + i * 2 * math.pi / n;
      final path = Path()
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + r * math.cos(a - 0.09), o.dy + r * math.sin(a - 0.09))
        ..lineTo(o.dx + r * math.cos(a + 0.09), o.dy + r * math.sin(a + 0.09))
        ..close();
      c.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.turn != turn || old.intro != intro || old.color != color;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.t, required this.intro});
  final double t;
  final double intro;

  static const _colors = [Duo(0xFFC9F24D, 0xFFC9F24D, 0xFF1457B8), Duo(0xFFF5C542, 0xFFF5C542, 0xFF1457B8), Duo(0xFF6CB6FF, 0xFF6CB6FF, 0xFF1457B8), Duo(0xFFFF7A7A, 0xFFFF7A7A, 0xFFC62828), Duo(0xFFB394FF, 0xFFB394FF, 0xFF1457B8), G.hi];

  @override
  void paint(Canvas c, Size s) {
    final rnd = math.Random(7);
    const n = 46;
    for (var i = 0; i < n; i++) {
      final x0 = rnd.nextDouble();
      final speed = 0.6 + rnd.nextDouble() * 0.8;
      final phase = rnd.nextDouble();
      final y = ((t * 3 * speed + phase) % 1.0) * (s.height + 40) - 20;
      final x = x0 * s.width + math.sin((t * 6 + phase) * math.pi * 2) * 14;
      final rot = (t * 8 + phase) * math.pi * 2 * (i.isEven ? 1 : -1);
      final col = _colors[i % _colors.length];
      c.save();
      c.translate(x, y);
      c.rotate(rot);
      final w = 5.0 + (i % 3) * 2;
      c.drawRect(
        Rect.fromCenter(center: Offset.zero, width: w, height: w * 0.5 * (0.4 + 0.6 * math.cos(rot).abs())),
        Paint()..color = col.withValues(alpha: 0.9 * intro.clamp(0.0, 1.0)),
      );
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t || old.intro != intro;
}
