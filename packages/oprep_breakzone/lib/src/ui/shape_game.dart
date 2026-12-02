import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../logic/shape_match.dart';
import '../strings.dart';
import 'bz_ui.dart';
import 'shape_painter.dart';

/// आकार मिलाओ — रंगीन आकार को खींचकर (या छूकर) उसके जैसे ख़ाली खाँचे में रखें।
class ShapeGame extends StatefulWidget {
  const ShapeGame({super.key, required this.s, required this.random});
  final BzStrings s;
  final Random random;

  @override
  State<ShapeGame> createState() => ShapeGameState();
}

class ShapeGameState extends State<ShapeGame> {
  late ShapeRound round;
  int roundNo = 1;
  ShapeKind? picked; // छूकर चुना गया टुकड़ा
  ShapeKind? shaking; // ग़लत जगह — हिलाकर वापस
  int shakeTick = 0;

  @override
  void initState() {
    super.initState();
    round = ShapeRound.random(widget.random);
  }

  void _next() => setState(() {
        round = ShapeRound.random(widget.random);
        roundNo++;
        picked = null;
      });

  /// टुकड़े को खाँचे पर रखें (drag या tap दोनों यहीं आते हैं)।
  void drop(ShapeKind piece, ShapeKind target) {
    setState(() {
      if (round.tryPlace(piece, target)) {
        picked = null;
      } else if (!round.isPlaced(piece)) {
        shaking = piece;
        shakeTick++;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return LayoutBuilder(builder: (context, c) {
      final n = round.targets.length;
      final slot = ((c.maxWidth - 12.0 * (n - 1)) / n).clamp(56.0, 84.0);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('shapes_rule'), style: bzSmall),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('${s.t('round')}: ', style: bzBody.copyWith(color: BzColors.muted)),
          Text('$roundNo', style: bzNum(22, color: BzColors.lime)),
        ]),
        const SizedBox(height: 12),
        BzBox(
          color: BzColors.card2,
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [for (final t in round.targets) _target(t, slot)],
          ),
        ),
        const SizedBox(height: 10),
        const Center(child: Icon(Icons.keyboard_double_arrow_up, color: BzColors.faint, size: 28)),
        const SizedBox(height: 10),
        SizedBox(
          height: slot + 16,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [for (final p in round.pieces) _piece(p, slot)],
          ),
        ),
        const SizedBox(height: 14),
        if (round.isComplete)
          BzWinBanner(title: s.t('well_done'), body: s.t('shapes_solved'), action: s.t('next_round'), onAction: _next)
        else
          BzButton(label: s.t('new_game'), icon: Icons.refresh, outline: true, height: 46, onPressed: _next),
      ]);
    });
  }

  Widget _target(ShapeKind t, double size) {
    final done = round.isPlaced(t);
    return DragTarget<ShapeKind>(
      onWillAcceptWithDetails: (d) => !done,
      onAcceptWithDetails: (d) => drop(d.data, t),
      builder: (context, cand, rej) {
        final hover = cand.isNotEmpty;
        return GestureDetector(
          key: ValueKey('target_${t.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: picked == null || done ? null : () => drop(picked!, t),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: size,
            height: size,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: hover ? BzColors.limeDark : Colors.transparent,
              border: Border.all(color: hover ? BzColors.lime : Colors.transparent, width: 1.5),
            ),
            child: done
                ? TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.4, end: 1),
                    duration: const Duration(milliseconds: 520),
                    curve: Curves.elasticOut,
                    builder: (_, sc, child) => Transform.scale(scale: sc, child: child),
                    child: CustomPaint(painter: ShapePainter(t, color: shapeColor(t), glow: true)),
                  )
                : CustomPaint(painter: ShapePainter(t, color: picked != null ? BzColors.text : BzColors.muted, filled: false)),
          ),
        );
      },
    );
  }

  Widget _piece(ShapeKind p, double size) {
    final placed = round.isPlaced(p);
    final isPicked = picked == p;
    final shape = SizedBox(
      width: size,
      height: size,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: CustomPaint(painter: ShapePainter(p, color: shapeColor(p), glow: isPicked)),
      ),
    );
    if (placed) {
      // रखा जा चुका टुकड़ा: जगह ख़ाली छोड़ें ताकि बाक़ी अपनी जगह रहें।
      return AnimatedOpacity(
        opacity: 0,
        duration: const Duration(milliseconds: 200),
        child: SizedBox(width: size, height: size),
      );
    }
    Widget child = AnimatedScale(
      scale: isPicked ? 1.12 : 1,
      duration: const Duration(milliseconds: 160),
      child: shape,
    );
    if (shaking == p) {
      child = TweenAnimationBuilder<double>(
        key: ValueKey('shake_$shakeTick'),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 420),
        builder: (_, v, ch) => Transform.translate(offset: Offset(sin(v * pi * 6) * 10 * (1 - v), 0), child: ch),
        child: child,
      );
    }
    return Draggable<ShapeKind>(
      data: p,
      feedback: Transform.scale(scale: 1.15, child: shape),
      childWhenDragging: Opacity(opacity: 0.25, child: shape),
      onDragStarted: () => setState(() => picked = null),
      child: GestureDetector(
        key: ValueKey('piece_${p.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => picked = isPicked ? null : p),
        child: child,
      ),
    );
  }
}
