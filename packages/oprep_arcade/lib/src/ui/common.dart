import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'progress_hue.dart';
import 'theme.dart';

/// Big lime button (≥ 52 px).
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color = AC.lime,
    this.fg = AC.bg,
    this.dense = false,
    this.trailing,
    this.expand = true,
  });
  final bool expand;
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color color;
  final Color fg;
  final bool dense;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: enabled ? color : AC.line,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            width: expand ? double.infinity : null,
            constraints: BoxConstraints(minHeight: dense ? 46 : 54),
            padding: EdgeInsets.symmetric(horizontal: dense ? 14 : 18, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[Icon(icon, size: dense ? 18 : 20, color: enabled ? fg : AC.muted), const SizedBox(width: 8)],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: (dense ? body : h3).copyWith(color: enabled ? fg : AC.muted, fontWeight: FontWeight.w800),
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: fg.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      trailing!,
                      style: tiny.copyWith(color: enabled ? fg : AC.muted, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Outline button.
class GhostButton extends StatelessWidget {
  const GhostButton({super.key, required this.label, required this.onTap, this.icon, this.color = AC.text});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AC.line, width: 1.4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 18, color: color), const SizedBox(width: 6)],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: body.copyWith(color: color, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 48 px round icon button.
class RoundIcon extends StatelessWidget {
  const RoundIcon({super.key, required this.icon, required this.onTap, required this.label, this.color = AC.text, this.bg = AC.card});
  final IconData icon;
  final VoidCallback? onTap;
  final String label;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Material(
      color: bg,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: 46, height: 46, child: Icon(icon, color: color, size: 22)),
      ),
    ),
  );
}

/// Screen shell used by every arcade screen: dark gradient + compact top bar.
class ArcadeScaffold extends StatelessWidget {
  const ArcadeScaffold({super.key, required this.title, required this.body, this.actions = const [], this.onBack, this.accent = AC.lime, this.subtitle, this.titleWidget});
  final String title;

  /// v0.3.8: e.g. a gold strip "MCQ टेस्ट" in place of the plain title
  final Widget? titleWidget;
  final String? subtitle;
  final Widget body;
  final List<Widget> actions;
  final VoidCallback? onBack;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AC.bg,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(center: const Alignment(0.9, -1.1), radius: 1.3, colors: [accent.withValues(alpha: 0.10), AC.bg]),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 2),
                child: Row(
                  children: [
                    RoundIcon(icon: Icons.arrow_back_rounded, label: 'back', bg: Colors.transparent, onTap: onBack ?? () => Navigator.of(context).maybePop()),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          titleWidget ?? Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: h2),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tiny.copyWith(color: AC.muted),
                            ),
                        ],
                      ),
                    ),
                    ...actions,
                  ],
                ),
              ),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sound toggle (stores the choice in progress via [onToggle]).
class SoundButton extends StatelessWidget {
  const SoundButton({super.key, required this.on, required this.onToggle, required this.labelOn, required this.labelOff});
  final bool on;
  final VoidCallback onToggle;
  final String labelOn;
  final String labelOff;
  @override
  Widget build(BuildContext context) => RoundIcon(
    icon: on ? Icons.volume_up_rounded : Icons.volume_off_rounded,
    label: on ? labelOn : labelOff,
    color: on ? AC.lime : AC.muted,
    bg: Colors.transparent,
    onTap: onToggle,
  );
}

enum OptionState { idle, correct, wrong, dim }

/// Big answer tile (≥ 56 px).
class OptionTile extends StatelessWidget {
  const OptionTile({super.key, required this.text, required this.onTap, this.state = OptionState.idle, this.index, this.big = false, this.numeric = false});
  final String text;
  final VoidCallback? onTap;
  final OptionState state;
  final int? index;
  final bool big;
  final bool numeric;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (state) {
      OptionState.correct => (AC.greenBg, AC.green, AC.green),
      OptionState.wrong => (AC.redBg, AC.red, AC.redText),
      OptionState.dim => (AC.card2, AC.line, AC.faint),
      OptionState.idle => (AC.card, AC.line, AC.text),
    };
    final style = numeric ? numStyle(big ? 26 : 20, color: fg) : (big ? h3 : body).copyWith(color: fg);
    return Semantics(
      button: true,
      label: text,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: big ? 68 : 56),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border, width: state == OptionState.idle ? 1.4 : 2.2),
              boxShadow: state == OptionState.idle ? [const BoxShadow(color: Color(0x33000000), offset: Offset(0, 3), blurRadius: 0)] : null,
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (state == OptionState.correct)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Icon(Icons.check_circle_rounded, color: AC.green, size: 20),
                  ),
                if (state == OptionState.wrong)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Icon(Icons.cancel_rounded, color: AC.red, size: 20),
                  ),
                Flexible(
                  child: Text(text, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: style),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 0–3 stars.
class StarRow extends StatelessWidget {
  const StarRow(this.stars, {super.key, this.size = 18, this.max = 3});
  final int stars;
  final double size;
  final int max;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < max; i++) Icon(i < stars ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: i < stars ? AC.gold : AC.line),
    ],
  );
}

/// Small rounded label.
class Chip2 extends StatelessWidget {
  const Chip2(this.text, {super.key, this.color = AC.muted, this.bg, this.icon});
  final String text;
  final Color color;
  final Color? bg;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: bg ?? color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(20)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 3)],
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tiny.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

/// Horizontal shrinking bar (timer / energy).
class Meter extends StatelessWidget {
  const Meter({super.key, required this.value, this.color = AC.lime, this.height = 10, this.bg = AC.line, this.graded = false});
  final double value;

  /// true = प्रगति के साथ रंग बदले (लाल→नारंगी→पीला→हरा→आसमानी); [color] अनदेखा
  final bool graded;
  final Color color;
  final double height;
  final Color bg;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height),
    child: SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(child: ColoredBox(color: bg)),
          Positioned.fill(
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: value.clamp(0.0, 1.0),
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: graded ? null : color,
                  gradient: graded ? LinearGradient(colors: ProgressHue.gradient(value)) : null,
                  borderRadius: BorderRadius.circular(height),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Shakes its child horizontally each time [trigger] changes (gentle, 3 swings).
class Shake extends StatefulWidget {
  const Shake({super.key, required this.trigger, required this.child});
  final int trigger;
  final Widget child;
  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, child) => Transform.translate(offset: Offset(math.sin(_c.value * math.pi * 6) * 9 * (1 - _c.value), 0), child: child),
    child: widget.child,
  );
}

/// Card container.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.color = AC.card, this.border = AC.line, this.radius = 18});
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final Color border;
  final double radius;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: border),
    ),
    child: child,
  );
}

/// The 3-step how-to-play card (shown on first open of each game).
class HowToCard extends StatelessWidget {
  const HowToCard({super.key, required this.title, required this.gameTitle, required this.steps, required this.button, required this.onDone, this.icon});
  final String title;
  final String gameTitle;
  final List<String> steps;
  final String button;
  final VoidCallback onDone;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    const colors = [AC.lime, AC.blue, AC.pink];
    return ColoredBox(
      color: const Color(0xE60B0E14),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Panel(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            border: AC.lime.withValues(alpha: 0.5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (icon != null) ...[SizedBox(width: 48, height: 48, child: icon), const SizedBox(width: 10)],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: tiny.copyWith(color: AC.lime, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                          ),
                          Text(gameTitle, style: h2),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (var i = 0; i < steps.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colors[i % 3].withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                            border: Border.all(color: colors[i % 3], width: 1.6),
                          ),
                          child: Text('${i + 1}', style: numStyle(15, color: colors[i % 3])),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(steps[i], style: body),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),
                PillButton(label: button, icon: Icons.play_arrow_rounded, onTap: onDone),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Big stat for result screens.
class StatBox extends StatelessWidget {
  const StatBox({super.key, required this.label, required this.value, this.color = AC.text});
  final String label;
  final String value;
  final Color color;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: AC.card2,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AC.line),
      ),
      child: Column(
        children: [
          FittedBox(
            child: Text(value, style: numStyle(22, color: color)),
          ),
          const SizedBox(height: 2),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: tiny),
        ],
      ),
    ),
  );
}

/// v0.3.7: सुनहरी पट्टी वाली हेडिंग (ऐप के GoldStrip जैसी) — गहरे अक्षर, सुनहरा भराव, कटे कोने।
/// "प्रश्न 3 / 10", "कितने प्रश्न करने हैं?" जैसी हेडिंग इसी पर।
class GoldRibbon extends StatelessWidget {
  const GoldRibbon(this.text, {super.key, this.icon, this.size = 16, this.trailing});
  final String text;
  final IconData? icon;
  final double size;

  /// पट्टी के अंदर दाईं ओर (जैसे भाषा बदलने का बटन) — null = कुछ नहीं
  final Widget? trailing;

  static const ink = Color(0xFF1A1205);
  static const shape = BeveledRectangleBorder(
    borderRadius: BorderRadius.only(topLeft: Radius.circular(9), bottomRight: Radius.circular(9)),
  );

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Container(
      constraints: const BoxConstraints(minHeight: 30),
      padding: const EdgeInsets.fromLTRB(10, 4, 12, 4),
      decoration: const ShapeDecoration(
        shape: shape,
        gradient: LinearGradient(colors: [Color(0xFFC9962A), AC.gold, Color(0xFFFFE08A), AC.gold], stops: [0, .35, .7, 1]),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: size + 1, color: ink), const SizedBox(width: 6)],
          Flexible(
            child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: h3.copyWith(fontSize: size, color: ink, height: 1.2)),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    ),
  );
}

/// v0.4 (निदेशक): "प्रश्न 2 / 12" की बड़ी सुनहरी तिरछी पट्टी — नए बच्चे को तुरंत दिखे कि प्रश्न यहाँ है।
/// सुनहरा ढाल, गहरे अक्षर, दाईं ओर तिरछा किनारा; सिर्फ़ इसी पट्टी पर लगातार सुनहरी चमक (still = बंद)
/// और हर नए प्रश्न पर एक बार ~300 ms का प्रवेश (slide + scale)।
class QuestionBand extends StatefulWidget {
  const QuestionBand(this.text, {super.key, this.still = false, this.size = 18, this.icon = Icons.help_center_rounded});
  final String text;
  final bool still;
  final double size;
  final IconData? icon;

  static const ink = Color(0xFF1A1205);

  @override
  State<QuestionBand> createState() => _QuestionBandState();
}

class _QuestionBandState extends State<QuestionBand> with TickerProviderStateMixin {
  late final AnimationController _shine = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  late final AnimationController _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));

  @override
  void initState() {
    super.initState();
    _sync();
  }

  void _sync() {
    if (widget.still) {
      _shine.stop();
      _enter.value = 1;
    } else {
      if (!_shine.isAnimating) _shine.repeat();
      _enter.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(QuestionBand old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text || old.still != widget.still) _sync();
  }

  @override
  void dispose() {
    _shine.dispose();
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final band = ClipPath(
      clipper: const _SlantClip(),
      child: CustomPaint(
        foregroundPainter: widget.still ? null : _ShinePainter(_shine),
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.fromLTRB(10, 4, 22, 4),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFE9A8), AC.gold, Color(0xFFC9962A)],
              stops: [0, .55, 1],
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[Icon(widget.icon, size: widget.size + 1, color: QuestionBand.ink), const SizedBox(width: 5)],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(widget.text, maxLines: 1, style: h3.copyWith(fontSize: widget.size, color: QuestionBand.ink, fontWeight: FontWeight.w900, height: 1.15)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Semantics(
      header: true,
      child: AnimatedBuilder(
        animation: _enter,
        child: band,
        builder: (_, child) {
          final t = Curves.easeOutBack.transform(_enter.value);
          return Opacity(
            opacity: _enter.value.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(-18 * (1 - t), 0),
              child: Transform.scale(scale: 0.82 + 0.18 * t, alignment: Alignment.centerLeft, child: child),
            ),
          );
        },
      ),
    );
  }
}

class _SlantClip extends CustomClipper<Path> {
  const _SlantClip();
  @override
  Path getClip(Size s) {
    const cut = 12.0;
    return Path()
      ..moveTo(0, 0)
      ..lineTo(s.width, 0)
      ..lineTo(s.width - cut, s.height)
      ..lineTo(0, s.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> old) => false;
}

class _ShinePainter extends CustomPainter {
  _ShinePainter(this.anim) : super(repaint: anim);
  final Animation<double> anim;

  @override
  void paint(Canvas canvas, Size size) {
    // चमक पहले 60% समय में पार होती है, फिर थोड़ा विराम
    final p = (anim.value / 0.6).clamp(0.0, 1.0);
    if (p >= 1) return;
    final w = size.height * 1.6;
    final x = -w + (size.width + 2 * w) * p;
    final rect = Rect.fromLTWH(x - w / 2, 0, w, size.height);
    final paint = Paint()
      ..shader = LinearGradient(
        colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: 0.6), Colors.white.withValues(alpha: 0)],
        transform: const GradientRotation(0.35),
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _ShinePainter old) => false;
}
