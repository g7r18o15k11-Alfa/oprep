import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// One confetti frame at [t] (0..1). Deterministic for a given [seed].
class ConfettiPainter extends CustomPainter {
  ConfettiPainter({required this.t, this.seed = 1, this.count = 70, this.origin = const Alignment(0, -0.2)});
  final double t;
  final int seed;
  final int count;
  final Alignment origin;
  static const _colors = [AC.lime, AC.pink, AC.blue, AC.yellow, AC.teal, AC.orange, AC.purple];

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final rnd = math.Random(seed);
    final o = origin.alongSize(size);
    final p = Paint();
    for (var i = 0; i < count; i++) {
      final ang = -math.pi / 2 + (rnd.nextDouble() - 0.5) * math.pi * 1.6;
      final speed = (0.45 + rnd.nextDouble() * 0.7) * size.shortestSide;
      final spin = (rnd.nextDouble() - 0.5) * 14;
      final w = 5 + rnd.nextDouble() * 6, h = 3 + rnd.nextDouble() * 5;
      final x = o.dx + math.cos(ang) * speed * t;
      final y = o.dy + math.sin(ang) * speed * t + 0.9 * size.height * t * t;
      final fade = t < 0.75 ? 1.0 : (1 - t) / 0.25;
      p.color = _colors[i % _colors.length].withValues(alpha: fade);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(spin * t);
      if (i % 3 == 0) {
        canvas.drawCircle(Offset.zero, w / 2.4, p);
      } else {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: h), const Radius.circular(1.5)), p);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter old) => old.t != t;
}

/// Plays one burst each time [trigger] increases. Ignores pointer events.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key, required this.trigger, this.staticT, this.autoPlay = false, this.origin = const Alignment(0, -0.85)});
  final int trigger;
  final Alignment origin;

  /// Play once as soon as it appears.
  final bool autoPlay;

  /// Fixed frame for goldens.
  final double? staticT;
  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void initState() {
    super.initState();
    if (widget.autoPlay && widget.staticT == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) _c.forward(from: 0);
      });
    }
  }

  @override
  void didUpdateWidget(ConfettiBurst old) {
    super.didUpdateWidget(old);
    if (widget.trigger > old.trigger && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: widget.staticT != null
          ? CustomPaint(
              painter: ConfettiPainter(t: widget.staticT!, seed: widget.trigger + 1, origin: widget.origin),
              size: Size.infinite,
            )
          : AnimatedBuilder(
              animation: _c,
              builder: (_, _) => CustomPaint(
                painter: ConfettiPainter(t: _c.value, seed: widget.trigger + 1, origin: widget.origin),
                size: Size.infinite,
              ),
            ),
    ),
  );
}
