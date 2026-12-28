import 'package:oprep_style/plain.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../theme.dart';

/// धमाका: ~1.2 सेकंड, सब पन्नों के ऊपर, छूना नहीं रोकता। animation बंद हो तो केवल स्थिर सुनहरी पट्टी।
void showCelebration(BuildContext context, {required String title, String? sub}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  HapticFeedback.heavyImpact();
  final still = MediaQuery.disableAnimationsOf(context);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => themed(CelebrationBurst(title: title, sub: sub, still: still, onDone: () => entry.remove())),
  );
  overlay.insert(entry);
}

class CelebrationBurst extends StatefulWidget {
  const CelebrationBurst({super.key, required this.title, this.sub, this.still = false, required this.onDone});
  final String title;
  final String? sub;
  final bool still;
  final VoidCallback onDone;

  static const duration = Duration(milliseconds: 1200);

  /// स्थिर पट्टी पढ़ने भर का समय
  static const stillDuration = Duration(milliseconds: 1800);

  @override
  State<CelebrationBurst> createState() => _CelebrationBurstState();
}

class _CelebrationBurstState extends State<CelebrationBurst> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: CelebrationBurst.duration);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.still) {
      _timer = Timer(CelebrationBurst.stillDuration, widget.onDone);
    } else {
      _c.forward().whenComplete(widget.onDone);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banner = _banner();
    return IgnorePointer(
      child: widget.still
          ? Align(alignment: const Alignment(0, -.3), child: banner)
          : AnimatedBuilder(
              animation: _c,
              child: banner,
              builder: (_, child) {
                final t = _c.value;
                final pop = Curves.easeOutBack.transform((t / .22).clamp(0.0, 1.0));
                final fade = 1 - ((t - .82) / .18).clamp(0.0, 1.0);
                return CustomPaint(
                  key: const ValueKey('ph_burst'),
                  painter: _BurstPainter(t),
                  child: Align(
                    alignment: const Alignment(0, -.3),
                    child: Opacity(opacity: fade, child: Transform.scale(scale: .5 + .5 * pop, child: child)),
                  ),
                );
              },
            ),
    );
  }

  Widget _banner() => Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: const SlantBorder(slant: 14),
              gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad),
              shadows: [OpGlow(color: G.goldB.withValues(alpha: .45), blurRadius: 24)],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(30, 10, 30, 10),
              child: Material(
                type: MaterialType.transparency,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  FittedBox(child: Text(widget.title, style: pH1.copyWith(color: G.onGold))),
                  if (widget.sub != null)
                    FittedBox(child: Text(widget.sub!, style: pBody.copyWith(color: G.onGold, fontWeight: FontWeight.w800))),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t);
  final double t;

  static final _bits = () {
    final r = math.Random(7);
    return [
      for (var i = 0; i < 90; i++)
        (
          angle: r.nextDouble() * 2 * math.pi,
          speed: .35 + r.nextDouble() * .65,
          size: 5 + r.nextDouble() * 7,
          spin: (r.nextDouble() - .5) * 14,
          color: const [G.goldA, G.goldB, Duo(0xFF22C1E8, 0xFF22C1E8, 0xFF1457B8), Duo(0xFF2ECC71, 0xFF2ECC71, 0xFF157A3C), Duo(0xFFFF4D4D, 0xFFFF4D4D, 0xFFC62828), Color(0xFFFFFFFF)][i % 6],
        ),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final o = Offset(size.width / 2, size.height * .35);
    final reach = size.shortestSide * .75;
    final out = Curves.easeOutCubic.transform(t);
    final alpha = 1 - ((t - .6) / .4).clamp(0.0, 1.0);

    // धमाके की लहर
    if (t < .45) {
      final k = t / .45;
      canvas.drawCircle(
          o,
          reach * Curves.easeOut.transform(k),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 10 * (1 - k) + 1
            ..color = G.goldA.withValues(alpha: .6 * (1 - k)));
    }
    // किरणें
    final ray = Paint()
      ..strokeWidth = 3
      ..color = G.goldB.withValues(alpha: (.7 * (1 - t * 1.6)).clamp(0.0, 1.0));
    if (t < .62) {
      for (var i = 0; i < 16; i++) {
        final d = Offset.fromDirection(i * math.pi / 8 + .1);
        canvas.drawLine(o + d * reach * out * .55, o + d * reach * out * .85, ray);
      }
    }
    // तिरछे काग़ज़ के टुकड़े, गिरते हुए
    for (final b in _bits) {
      final p = o + Offset.fromDirection(b.angle, reach * b.speed * out) + Offset(0, 260 * t * t);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(b.angle + b.spin * t);
      final w = b.size, h = b.size * .6;
      canvas.drawPath(
          Path()
            ..moveTo(-w / 2 + h * .4, -h / 2)
            ..lineTo(w / 2, -h / 2)
            ..lineTo(w / 2 - h * .4, h / 2)
            ..lineTo(-w / 2, h / 2)
            ..close(),
          Paint()..color = b.color.withValues(alpha: alpha));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}
