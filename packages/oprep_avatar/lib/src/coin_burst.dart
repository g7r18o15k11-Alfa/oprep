import 'package:oprep_style/plain.dart';
import 'dart:math' as math;

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'icons.dart';

/// "+10" coin animation: coins pop out of [from] and fly into the coin counter.
///
/// ```dart
/// final counterKey = GlobalKey();           // put on the top-bar coin counter
/// CoinBurst.show(context, targetKey: counterKey, amount: 10,
///     onArrive: () => state.addCoins(10));   // host updates its own numbers
/// ```
class CoinBurst {
  CoinBurst._();

  static const defaultDuration = Duration(milliseconds: 1500);

  /// Shows the burst in the nearest [Overlay]. Returns the entry (already removing
  /// itself when done). [from] is a global position (default: screen centre).
  /// [onArrive] fires once, when the first coin reaches the counter.
  static OverlayEntry? show(
    BuildContext context, {
    GlobalKey? targetKey,
    Offset? to,
    Offset? from,
    int amount = 10,
    int coinCount = 8,
    VoidCallback? onArrive,
    VoidCallback? onDone,
    bool haptic = true,
    Duration duration = defaultDuration,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return null;
    final overlayBox = overlay.context.findRenderObject() as RenderBox?;
    if (overlayBox == null || !overlayBox.hasSize) return null;

    Offset toLocal(Offset global) => overlayBox.globalToLocal(global);
    var target = to != null ? toLocal(to) : Offset(overlayBox.size.width - 40, 40);
    final tBox = targetKey?.currentContext?.findRenderObject() as RenderBox?;
    if (tBox != null && tBox.hasSize) target = toLocal(tBox.localToGlobal(tBox.size.center(Offset.zero)));
    final origin = from != null ? toLocal(from) : overlayBox.size.center(Offset.zero);

    if (haptic) HapticFeedback.lightImpact();
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _CoinBurstRunner(
        from: origin,
        to: target,
        amount: amount,
        coinCount: coinCount,
        duration: duration,
        onArrive: onArrive,
        onDone: () {
          if (entry.mounted) entry.remove();
          onDone?.call();
        },
      ),
    );
    overlay.insert(entry);
    return entry;
  }
}

class _CoinBurstRunner extends StatefulWidget {
  const _CoinBurstRunner({
    required this.from,
    required this.to,
    required this.amount,
    required this.coinCount,
    required this.duration,
    required this.onDone,
    this.onArrive,
  });
  final Offset from, to;
  final int amount, coinCount;
  final Duration duration;
  final VoidCallback onDone;
  final VoidCallback? onArrive;

  @override
  State<_CoinBurstRunner> createState() => _CoinBurstRunnerState();
}

class _CoinBurstRunnerState extends State<_CoinBurstRunner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);
  bool _arrived = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      if (!_arrived && _c.value >= CoinBurstView.firstArrival(widget.coinCount)) {
        _arrived = true;
        widget.onArrive?.call();
        HapticFeedback.selectionClick();
      }
    });
    _c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => CoinBurstView(
            progress: _c.value,
            from: widget.from,
            to: widget.to,
            amount: widget.amount,
            coinCount: widget.coinCount,
          ),
        ),
      );
}

/// One frame of the coin burst (pure; used by [CoinBurst] and for previews/tests).
class CoinBurstView extends StatelessWidget {
  const CoinBurstView({
    super.key,
    required this.progress,
    required this.from,
    required this.to,
    this.amount = 10,
    this.coinCount = 8,
    this.coinSize = 22,
  });

  final double progress;
  final Offset from, to;
  final int amount, coinCount;
  final double coinSize;

  static const _burstEnd = 0.3;
  static const _flyStart = 0.3;
  static const _stagger = 0.045;
  static const _fly = 0.38;

  /// Progress at which the first coin lands on the counter.
  static double firstArrival(int n) => _flyStart + _fly;

  @override
  Widget build(BuildContext context) {
    final p = progress.clamp(0.0, 1.0);
    // Label: fades in fast, floats up, fades out.
    final labelOpacity = p < 0.08 ? p / 0.08 : (p > 0.62 ? (1 - (p - 0.62) / 0.3).clamp(0.0, 1.0) : 1.0);
    final labelRise = Curves.easeOut.transform((p / 0.7).clamp(0.0, 1.0)) * 54;
    final labelScale = 0.6 + 0.4 * Curves.elasticOut.transform((p / 0.3).clamp(0.0, 1.0));
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _BurstPainter(p: p, from: from, to: to, n: coinCount, coinSize: coinSize),
          ),
        ),
        Positioned(
          left: from.dx - 80,
          top: from.dy - 24 - labelRise,
          width: 160,
          child: Opacity(
            opacity: labelOpacity,
            child: Transform.scale(
              scale: labelScale,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '+$amount',
                    style: AvatarText.num(34, color: AvatarColors.lime).copyWith(
                      shadows: const [OpTextGlow(color: Colors.black, blurRadius: 8, offset: Offset(0, 2))],
                    ),
                  ),
                  const SizedBox(width: 6),
                  const CoinIcon(size: 28),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({required this.p, required this.from, required this.to, required this.n, required this.coinSize});
  final double p;
  final Offset from, to;
  final int n;
  final double coinSize;

  @override
  void paint(Canvas c, Size size) {
    // Flash at origin.
    if (p < 0.25 && !Plain.on) {
      final a = 1 - p / 0.25;
      c.drawCircle(from, 20 + 60 * p, Paint()
        ..color = AvatarColors.gold.withValues(alpha: 0.45 * a)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
      c.drawCircle(from, 10 + 110 * p, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = AvatarColors.lime.withValues(alpha: 0.7 * a));
    }
    // Arrival ping on the counter.
    final arrive = CoinBurstView.firstArrival(n);
    if (p > arrive) {
      final q = ((p - arrive) / (1 - arrive)).clamp(0.0, 1.0);
      c.drawCircle(to, 10 + 22 * q, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * (1 - q) + 0.5
        ..color = AvatarColors.gold.withValues(alpha: 0.8 * (1 - q)));
    }
    for (var i = 0; i < n; i++) {
      final spread = n == 1 ? 0.0 : (i / (n - 1) - 0.5);
      final angle = -math.pi / 2 + spread * 2 * math.pi * (n - 1) / n + 0.35;
      final dist = 70.0 + 16 * ((i * 7) % 3);
      final burst = from + Offset(math.cos(angle), math.sin(angle)) * dist;
      final b = Curves.easeOutBack.transform((p / CoinBurstView._burstEnd).clamp(0.0, 1.0));
      final start = CoinBurstView._flyStart + i * CoinBurstView._stagger;
      final f = ((p - start) / CoinBurstView._fly).clamp(0.0, 1.0);
      if (f >= 1) continue;
      final fe = Curves.easeInCubic.transform(f);
      final pBurst = Offset.lerp(from, burst, b)!;
      // Quadratic curve to the counter.
      final ctrl = Offset(pBurst.dx + (to.dx - pBurst.dx) * 0.2 + spread * 60, math.min(pBurst.dy, to.dy) - 60);
      final pos = f == 0 ? pBurst : _quad(pBurst, ctrl, to, fe);
      final scale = (p < 0.06 ? p / 0.06 : 1.0) * (1 - 0.45 * fe);
      final s = coinSize * scale;
      final spin = math.cos(p * math.pi * 6 + i).abs();
      c.save();
      c.translate(pos.dx - s / 2, pos.dy - s / 2);
      CoinPainter(spin: 0.3 + 0.7 * spin).paint(c, Size(s, s));
      c.restore();
    }
  }

  Offset _quad(Offset a, Offset b, Offset c, double t) {
    final u = 1 - t;
    return a * (u * u) + b * (2 * u * t) + c * (t * t);
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.p != p || old.from != from || old.to != to;
}
