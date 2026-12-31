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
  /// ऊपर के हिस्से में: नई नाप और ग्राफ़ खुले दिखें
  static const _at = Alignment(0, -.56);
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
    // पन्ना ज़रा मद्धम: सुनहरी पट्टी नीचे के सुनहरे बटन में न घुले
    Widget dim(double f, Widget child) => ColoredBox(color: Colors.black.withValues(alpha: .58 * f), child: child);
    return IgnorePointer(
      child: widget.still
          ? dim(1, Align(alignment: _at, child: banner))
          : AnimatedBuilder(
              animation: _c,
              child: banner,
              builder: (_, child) {
                final t = _c.value;
                final pop = Curves.easeOutBack.transform((t / .2).clamp(0.0, 1.0));
                final fade = 1 - ((t - .82) / .18).clamp(0.0, 1.0);
                return dim(math.min(fade, (t / .1).clamp(0.0, 1.0)), CustomPaint(
                  key: const ValueKey('ph_burst'),
                  painter: _BurstPainter(t),
                  child: Align(
                    alignment: _at,
                    child: Opacity(opacity: fade, child: Transform.scale(scale: .7 + .3 * pop, child: child)),
                  ),
                ));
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
              shape: SlantBorder(slant: 12, side: BorderSide(color: Plain.on ? Plain.greenInk : const Color(0xFFFFF3C4), width: 1.5)), // plain-ok
              gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.headGrad),
              shadows: [const OpGlow(color: G.headLip, offset: Offset(0, 3)), OpGlow(color: Colors.black.withValues(alpha: .5), blurRadius: 18, offset: const Offset(0, 6))],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 26, 8),
              child: Material(
                type: MaterialType.transparency,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.emoji_events_rounded, size: 32, color: G.onGold),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      FittedBox(fit: BoxFit.scaleDown, child: Text(widget.title, style: pH1.copyWith(color: G.onGold, height: 1.15))),
                      if (widget.sub != null) FittedBox(fit: BoxFit.scaleDown, child: Text(widget.sub!, style: pH3.copyWith(color: G.onGold, height: 1.2))),
                    ]),
                  ),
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
      for (var i = 0; i < 64; i++)
        (
          angle: r.nextDouble() * 2 * math.pi,
          speed: .35 + r.nextDouble() * .65,
          size: 5 + r.nextDouble() * 6,
          spin: (r.nextDouble() - .5) * 14,
          color: const [G.goldA, G.goldB, Duo(0xFF22C1E8, 0xFF22C1E8, 0xFF1457B8), Duo(0xFF2ECC71, 0xFF2ECC71, 0xFF157A3C), Duo(0xFFFF4D4D, 0xFFFF4D4D, 0xFFC62828), Color(0xFFFFFFFF)][i % 6],
        ),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final o = Offset(size.width / 2, size.height * .22);
    final reach = size.shortestSide * .7;
    final out = Curves.easeOutCubic.transform(t);
    final alpha = 1 - ((t - .6) / .4).clamp(0.0, 1.0);

    // किरणें: नोक पर पतली, पट्टी के पीछे से निकलकर जल्दी मिटती हुई
    if (t < .5) {
      final k = t / .5, ray = Paint()..color = G.headB.withValues(alpha: .55 * (1 - k));
      for (var i = 0; i < 14; i++) {
        final d = Offset.fromDirection(i * math.pi / 7 + .12), n = Offset(-d.dy, d.dx);
        final a = o + d * reach * (.3 + .35 * out), b = o + d * reach * (.42 + .5 * out);
        canvas.drawPath(
            Path()
              ..moveTo(a.dx + n.dx * 2.5, a.dy + n.dy * 2.5)
              ..lineTo(b.dx, b.dy)
              ..lineTo(a.dx - n.dx * 2.5, a.dy - n.dy * 2.5)
              ..close(),
            ray);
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
