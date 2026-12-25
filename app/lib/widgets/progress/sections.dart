import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show G, SlantBorder;

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../fx/fx.dart';
import '../fx/reveal.dart';
import 'fill_bar.dart';
import 'stats.dart';

/// विषयों के रंग (बारी-बारी)
const subjectHues = [PX.violet, PX.blue, PX.teal, PX.pink, PX.orange, PX.gold, PX.easy, PX.rose];

// ------------------------------------------------------------------ आज / इस हफ़्ते
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.id, required this.icon, required this.color, required this.label, required this.value, required this.format, this.sub, this.ring, this.delay = Duration.zero});
  final String id, label;
  final IconData icon;
  final Color color;
  final double value;
  final String Function(double v) format;
  final String? sub;

  /// 0..1 — छोटा घेरा (जैसे 4 घंटे के लक्ष्य का हिस्सा)
  final double? ring;
  final Duration delay;

  @override
  Widget build(BuildContext context) => GlassCard(
        accent: color,
        radius: 16,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            HexBadgeIcon(icon: icon, color: color),
            const Spacer(),
            if (ring != null)
              Reveal(
                id: '${id}_ring',
                value: ring!,
                delay: delay,
                builder: (context, p, from, to) => SizedBox(
                  width: 30,
                  height: 30,
                  child: CustomPaint(painter: _RingPainter(from + (to - from) * Curves.easeOutCubic.transform(p), color)),
                ),
              ),
          ]),
          const SizedBox(height: 8),
          CountUp(id: id, value: value, format: format, delay: delay, style: numStyle(21, color: C.text)),
          const SizedBox(height: 2),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: C.muted, height: 1.2)),
          if (sub != null) Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: color.withValues(alpha: .9), fontWeight: FontWeight.w700, height: 1.3)),
        ]),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.c);
  final double v;
  final Color c;
  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromLTWH(2, 2, s.width - 4, s.height - 4);
    canvas.drawArc(r, 0, 2 * math.pi, false, Paint()..style = PaintingStyle.stroke..strokeWidth = 4..color = Colors.white.withValues(alpha: .09));
    if (v > 0) {
      canvas.drawArc(
          r,
          -math.pi / 2,
          2 * math.pi * v.clamp(0.0, 1.0),
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round
            ..shader = ui.Gradient.sweep(r.center, [c, Color.lerp(c, Colors.white, .5)!, c], const [0, .5, 1]));
    }
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v;
}

/// षट्कोण में चमकता चिह्न (ux_audit HexIcon जैसा)
class HexBadgeIcon extends StatelessWidget {
  const HexBadgeIcon({super.key, required this.icon, required this.color, this.size = 34});
  final IconData icon;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size * 1.08,
        child: CustomPaint(
          painter: _HexPainter(color, FxScope.lite(context)),
          child: Center(child: Icon(icon, size: size * .52, color: Color.lerp(color, Colors.white, .35))),
        ),
      );
}

class _HexPainter extends CustomPainter {
  _HexPainter(this.c, this.lite);
  final Color c;
  final bool lite;
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final p = Path()
      ..moveTo(w * .5, 0)
      ..lineTo(w, h * .25)
      ..lineTo(w, h * .75)
      ..lineTo(w * .5, h)
      ..lineTo(0, h * .75)
      ..lineTo(0, h * .25)
      ..close();
    if (!lite) canvas.drawPath(p, Paint()..color = c.withValues(alpha: .30)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.drawPath(p, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(w, h), [c.withValues(alpha: .40), const Color(0xFF0E1420)]));
    canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..shader = ui.Gradient.linear(Offset.zero, Offset(w, h), [c, c.withValues(alpha: .2)]));
  }

  @override
  bool shouldRepaint(_HexPainter o) => o.c != c || o.lite != lite;
}

// ------------------------------------------------------------------ विषय-वार तैयारी
/// एक विषय: नाम, "50% पढ़ लिया" (गिनती), भरने वाली पट्टी, टॉपिक-बिंदु (हर टॉपिक एक), महारत %
class SubjectPrepRow extends StatelessWidget {
  const SubjectPrepRow({super.key, required this.cov, required this.name, required this.color, required this.s, this.onTap, this.delay = Duration.zero});
  final SubjectCoverage cov;
  final String name;
  final Color color;
  final S s;
  final VoidCallback? onTap;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final m = cov.mastery;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RevealFillBar(
            id: 'sub_${cov.subject.id}',
            value: cov.fraction,
            graded: true,
            height: 11,
            delay: delay,
            leading: Row(children: [
              Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.2))),
              if (m != null) ...[
                const SizedBox(width: 6),
                _MasteryChip(pct: (m * 100).round(), s: s),
              ],
            ]),
            label: (f) => Text(s.f('pg_read_pct', {'p': (f * 100).round()}), style: numStyle(13, color: color)),
          ),
          const SizedBox(height: 4),
          TopicDots(states: cov.states, color: color),
          const SizedBox(height: 4),
          Row(children: [
            for (final (i, (ic, c)) in const [(Icons.menu_book_rounded, PX.blue), (Icons.bolt_rounded, PX.teal), (Icons.task_alt_rounded, PX.violet)].indexed)
              if (cov.tracks[i].$2 > 0) ...[
                Icon(ic, size: 14, color: cov.tracks[i].$1 > 0 ? c : C.faint),
                const SizedBox(width: 3),
                Text('${cov.tracks[i].$1}/${cov.tracks[i].$2}', style: numStyle(11.5, color: cov.tracks[i].$1 > 0 ? c : C.faint)),
                const SizedBox(width: 10),
              ],
            const Spacer(),
            if (cov.done > 0) ...[
              const Icon(Icons.star_rounded, size: 14, color: PX.gold),
              const SizedBox(width: 2),
              Text(s.f('pg_full_n', {'n': cov.done}), style: const TextStyle(fontSize: 11.5, color: PX.gold, fontWeight: FontWeight.w700)),
            ],
          ]),
        ]),
      ),
    );
  }
}

class _MasteryChip extends StatelessWidget {
  const _MasteryChip({required this.pct, required this.s});
  final int pct;
  final S s;
  @override
  Widget build(BuildContext context) {
    final c = pct >= 80 ? PX.easy : (pct >= 60 ? C.lime : (pct >= 40 ? PX.medium : PX.hard));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: PX.tint(c, .16), borderRadius: BorderRadius.circular(6), border: Border.all(color: c.withValues(alpha: .5))),
      child: Text(s.f('pg_correct_pct', {'p': pct}), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c, height: 1.2)),
    );
  }
}

/// टॉपिक-बिंदु: हर टॉपिक एक गोला — पूरा (सारे ⭐) = भरा, कुछ किया = आधा, बाकी = खाली
class TopicDots extends StatelessWidget {
  const TopicDots({super.key, required this.states, required this.color});
  final List<int> states;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final d = states.length > 48 ? 7.0 : 9.0;
    return CustomPaint(
      painter: _DotsPainter(states, color, d, FxScope.lite(context)),
      child: LayoutBuilder(builder: (context, box) {
        final per = math.max(1, ((box.maxWidth + 3) / (d + 3.5)).floor());
        final rows = (states.length / per).ceil();
        return SizedBox(height: rows * (d + 3.5), width: double.infinity);
      }),
    );
  }
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.st, this.c, this.d, this.lite);
  final List<int> st;
  final Color c;
  final double d;
  final bool lite;
  @override
  void paint(Canvas canvas, Size s) {
    final step = d + 3.5;
    final per = math.max(1, ((s.width + 3) / step).floor());
    for (var i = 0; i < st.length; i++) {
      final o = Offset((i % per) * step + d / 2, (i ~/ per) * step + d / 2 + 1);
      final r = d / 2;
      switch (st[i]) {
        case 2:
          if (!lite) canvas.drawCircle(o, r + 1.5, Paint()..color = c.withValues(alpha: .35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
          canvas.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o.translate(-r * .3, -r * .3), r * 1.6, [Color.lerp(c, Colors.white, .45)!, c]));
        case 1:
          canvas.drawCircle(o, r - .6, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.3..color = c);
          canvas.drawCircle(o, r * .42, Paint()..color = c);
        default:
          canvas.drawCircle(o, r - .6, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = Colors.white.withValues(alpha: .16));
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPainter o) => o.st != st || o.c != c;
}

// ------------------------------------------------------------------ मॉक रुझान
/// neon रेखा-चार्ट: दिखते ही बाएँ से दाएँ खिंचती है; आख़िरी बिंदु चमकता
class NeonLineChart extends StatelessWidget {
  const NeonLineChart({super.key, required this.id, required this.values, required this.labels, this.height = 170});
  final String id;
  final List<double> values;
  final List<String> labels;
  final double height;
  @override
  Widget build(BuildContext context) {
    final lite = FxScope.lite(context);
    return Reveal(
      id: id,
      value: values.fold(0.0, (a, b) => a + b) + values.length * 1000,
      duration: const Duration(milliseconds: 1100),
      builder: (context, p, from, to) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _NeonLinePainter(values, labels, Curves.easeInOutCubic.transform(p), lite)),
      ),
    );
  }
}

class _NeonLinePainter extends CustomPainter {
  _NeonLinePainter(this.v, this.labels, this.p, this.lite);
  final List<double> v;
  final List<String> labels;
  final double p;
  final bool lite;

  TextPainter _tp(String s, double size, Color c, {FontWeight w = FontWeight.w700}) =>
      TextPainter(text: TextSpan(text: s, style: TextStyle(fontFamily: 'SpaceGrotesk', fontFamilyFallback: const ['Mukta', 'OPrepSymbols'], fontSize: size, color: c, fontWeight: w)), textDirection: TextDirection.ltr)
        ..layout();

  @override
  void paint(Canvas canvas, Size size) {
    const left = 30.0, bottom = 20.0, top = 20.0, right = 14.0;
    final w = size.width - left - right, h = size.height - bottom - top;
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: .06)
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = top + h * i / 4;
      canvas.drawLine(Offset(left, y), Offset(size.width - right, y), grid);
      _tp('${100 - 25 * i}', 10, C.faint).paint(canvas, Offset(0, y - 6));
    }
    if (v.isEmpty) return;
    Offset pt(int i) => Offset(left + (v.length == 1 ? w / 2 : w * i / (v.length - 1)), top + h * (1 - (v[i] / 100).clamp(0.0, 1.0)));
    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < v.length; i++) {
      final a = pt(i - 1), b = pt(i);
      final mx = (a.dx + b.dx) / 2;
      path.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }
    final clipW = left + (w + right) * p;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, v.length == 1 ? size.width : clipW, size.height));
    final fill = Path.from(path)
      ..lineTo(pt(v.length - 1).dx, top + h)
      ..lineTo(pt(0).dx, top + h)
      ..close();
    canvas.drawPath(fill, Paint()..shader = ui.Gradient.linear(Offset(0, top), Offset(0, top + h), [PX.violet.withValues(alpha: .30), PX.violet.withValues(alpha: 0)]));
    if (!lite) {
      canvas.drawPath(
          path,
          Paint()
            ..color = PX.pink.withValues(alpha: .5)
            ..strokeWidth = 6
            ..style = PaintingStyle.stroke
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    }
    canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(Offset(left, 0), Offset(left + w, 0), const [PX.blue, PX.violet, PX.pink], const [0, .5, 1])
          ..strokeWidth = 2.8
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round);
    canvas.restore();
    var best = 0;
    for (var i = 1; i < v.length; i++) {
      if (v[i] > v[best]) best = i;
    }
    for (var i = 0; i < v.length; i++) {
      final o = pt(i);
      if (v.length > 1 && o.dx > clipW + 1) continue;
      final last = i == v.length - 1;
      if (last) {
        canvas.drawCircle(o, 9, Paint()..color = PX.pink.withValues(alpha: .25));
        canvas.drawCircle(o, 5.5, Paint()..color = Colors.white);
        canvas.drawCircle(o, 3.5, Paint()..color = PX.pink);
      } else {
        canvas.drawCircle(o, 4, Paint()..color = PX.violet);
        canvas.drawCircle(o, 2, Paint()..color = C.bg);
      }
      if (last || i == best || v.length <= 6) {
        final t = _tp('${v[i].round()}%', 10.5, last ? Colors.white : C.muted);
        t.paint(canvas, Offset((o.dx - t.width / 2).clamp(0, size.width - t.width), o.dy - 19));
      }
      if (i < labels.length && (v.length <= 6 || i % (v.length / 6).ceil() == 0 || last)) {
        final t = _tp(labels[i], 9.5, C.faint, w: FontWeight.w500);
        t.paint(canvas, Offset((o.dx - t.width / 2).clamp(left - 4, size.width - t.width), top + h + 5));
      }
    }
  }

  @override
  bool shouldRepaint(_NeonLinePainter o) => o.p != p || o.v != v;
}

// ------------------------------------------------------------------ छोटे हिस्से
/// छोटा आँकड़ा (मान + नाम) — कार्ड के भीतर
class MiniStat extends StatelessWidget {
  const MiniStat({super.key, required this.value, required this.label, this.color = C.text, this.icon});
  final String value, label;
  final Color color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) Icon(icon, size: 17, color: color),
          Flexible(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: numStyle(17, color: color))),
        ]),
        const SizedBox(height: 1),
        Text(label, maxLines: 2, style: const TextStyle(fontSize: 11.5, color: C.muted, height: 1.2)),
      ]);
}

/// प्रोत्साहन वाली ख़ाली अवस्था
class EmptyHint extends StatelessWidget {
  const EmptyHint({super.key, required this.icon, required this.text, this.color = PX.violet, this.action, this.onAction});
  final IconData icon;
  final String text;
  final Color color;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Row(children: [
        HexBadgeIcon(icon: icon, color: color, size: 38),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 15, color: C.text, height: 1.4, fontWeight: FontWeight.w600))),
        if (action != null) ...[
          const SizedBox(width: 8),
          NeonButton(label: action!, color: color, onTap: onAction, compact: true),
        ],
      ]);
}

/// चमकता बटन (CTA)
class NeonButton extends StatelessWidget {
  const NeonButton({super.key, required this.label, this.color = PX.violet, this.onTap, this.icon, this.compact = false});
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final lite = FxScope.lite(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        // दौर 2 (निदेशक): कहीं भी ओवल/पिल बटन नहीं — तिरछे किनारे वाला आयत
        customBorder: const SlantBorder(slant: 8),
        child: Container(
          constraints: BoxConstraints(minHeight: compact ? 40 : 44),
          padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 20),
          decoration: ShapeDecoration(
            shape: const SlantBorder(slant: 8),
            gradient: LinearGradient(colors: [Color.lerp(color, Colors.white, .25)!, color, Color.lerp(color, Colors.black, .2)!]),
            shadows: lite ? null : [BoxShadow(color: color.withValues(alpha: .40), blurRadius: 16, spreadRadius: -3, offset: const Offset(0, 3))],
          ),
          child: Row(mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max, mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) ...[Icon(icon, size: 19, color: C.bg), const SizedBox(width: 6)],
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: compact ? 14 : 16, fontWeight: FontWeight.w800, color: C.bg))),
          ]),
        ),
      ),
    );
  }
}

/// छोटी चिप-जैसी टॉगल (7 दिन | हफ़्ते)
class SegToggle extends StatelessWidget {
  const SegToggle({super.key, required this.labels, required this.index, required this.onChanged});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Container(
        height: 34,
        padding: const EdgeInsets.all(3),
        // समीक्षा 12 🟠8(ख): ओवल कैप्सूल नहीं — तिरछा आयताकार (बाक़ी बटनों जैसा)
        decoration: ShapeDecoration(
          color: Colors.black.withValues(alpha: .3),
          shape: SlantBorder(slant: 8, side: BorderSide(color: Colors.white.withValues(alpha: .10))),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < labels.length; i++)
            GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  shape: const SlantBorder(slant: 6),
                  // निदेशक (20 दिसं): चुना = सुनहरा, बाक़ी = डिम
                  gradient: i == index ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.gold1, G.gold2]) : null,
                ),
                child: Text(labels[i], style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: i == index ? G.onGold : C.muted, height: 1.1)),
              ),
            ),
        ]),
      );
}

// ------------------------------------------------------------------ सूचना (toast)
/// ऊपर से उतरने वाली छोटी सूचना ("नया रिकॉर्ड!")
class FactToast extends StatelessWidget {
  const FactToast({super.key, required this.text, required this.icon, required this.color, this.onTap});
  final String text;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Material(
          type: MaterialType.transparency,
          child: GlassCard(
            accent: color,
            glow: true,
            chamfer: true,
            solid: true,
            fill: Color.lerp(PX.glass1, color, .14),
            padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
            child: Row(children: [
              HexBadgeIcon(icon: icon, color: color, size: 32),
              const SizedBox(width: 10),
              Expanded(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.3, color: C.text))),
            ]),
          ),
        ),
      );
}

(IconData, Color) factLook(Fact f) => switch (f.kind) {
      'newbadge' => (Icons.military_tech_rounded, PX.gold),
      'record' => (Icons.emoji_events_rounded, PX.gold),
      'goal' => (Icons.track_changes_rounded, PX.easy),
      'week' => (Icons.trending_up_rounded, PX.teal),
      'subject' => (Icons.flag_rounded, PX.violet),
      'badge' => (Icons.workspace_premium_rounded, PX.pink),
      'level' => (Icons.shield_rounded, PX.blue),
      'levelup' => (Icons.shield_rounded, PX.gold),
      _ => (Icons.local_fire_department_rounded, PX.orange),
    };
