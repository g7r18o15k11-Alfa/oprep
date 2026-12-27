// प्रोग्रेस रिपोर्ट के चार्ट (निदेशक, 27 दिसं 2026: "प्रोग्रेस रिपोर्ट में चार्ट्स और बार्स … थोड़ा वैरायटी लेके आइए … टच करे तो इंटरेक्टिव")।
// हर चार्ट असली सहेजे डेटा से; रंग के साथ संख्या भी लिखी; छूने पर सही मान नीचे की पंक्ति में।
//  • [PgRing] लक्ष्य का छल्ला   • [PgDonut] हिस्सों का गोल चार्ट   • [PgCols] खड़ी डंडियाँ (पिछली से तुलना / हिस्सों वाली भी)
//  • [PgBars] आड़ी डंडियाँ (छूने पर अंदर की डंडियाँ)   • [PgStack] एक पट्टी में सारे हिस्से   • [PgTrend] रेखा (पास/औसत की रेखा सहित)
//  • [PgDays] दिनों के खाने (स्ट्रीक)
import 'package:oprep_style/plain.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../fx/fx.dart' show PX, fxHaptic;
import '../fx/reveal.dart';
import '../gfx/game.dart' show GoldCoin;

/// पट्टियों के भीतर के अक्षर: पूरे पन्ने पर यही तीन नाप
abstract final class PgT {
  /// पंक्तियाँ और नाम
  static const double body = 12;

  /// चार्ट के नीचे के छोटे नाम
  static const double small = 10.5;

  /// आँकड़े
  static const double value = 13;

  static TextStyle text([Color c = C.text, FontWeight w = FontWeight.w700]) => TextStyle(fontFamily: 'Mukta', fontSize: body, fontWeight: w, color: c, height: 1.25);
  static TextStyle tiny([Color c = C.muted]) => TextStyle(fontFamily: 'Mukta', fontSize: small, fontWeight: FontWeight.w700, color: c, height: 1.15);
  static TextStyle num([double size = body, Color c = C.hi]) => numStyle(size, color: c);
}

/// सही / ग़लत / छोड़े: हर चार्ट में एक ही रंग (लाल को गहरा रखा है ताकि रंग न पहचानने वाले को भी फ़र्क़ दिखे)
abstract final class PgC {
  static const right = PX.easy;
  static const wrong = Duo(0xFFD9363E, 0xFFC62828);
  static const skip = Duo(0xFF7F8AA3, 0xFF7A8299, 0xFF66758A);

  /// स्रोतों के रंग, तय क्रम में (रंग-अंधता जाँच पास); इससे ज़्यादा हों तो "अन्य" [skip] रंग में
  static const source = [Duo(0xFF3987E5, 0xFF2A6FCB, 0xFF1457B8), Duo(0xFFD95926, 0xFFC2521B, 0xFF7FA3DA), Duo(0xFF199E70, 0xFF14815B, 0xFF17212F), Duo(0xFFC98500, 0xFF9A6700, 0xFFB9CDEB), Duo(0xFF9085E9, 0xFF7A5AD8, 0xFF4A7CCB)];
  static const track = Duo(0x1FFFFFFF, 0x1F14192E, 0x1F17212F);
}

/// चार्ट का एक हिस्सा
class PgPart {
  const PgPart(this.label, this.value, this.color);
  final String label;
  final int value;
  final Color color;
}

/// 0 से मान तक एक बार भरना
class _Grow extends StatelessWidget {
  const _Grow({required this.id, required this.value, required this.builder});
  final String id;
  final double value;
  final Widget Function(double t) builder;
  @override
  Widget build(BuildContext context) =>
      Reveal(id: 'pgc_$id', value: value, duration: const Duration(milliseconds: 650), builder: (_, p, _, _) => builder(Curves.easeOutCubic.transform(p.clamp(0.0, 1.0))));
}

/// चार्ट का छोटा शीर्षक + (दाएँ) उसका एक मान
class PgChartHead extends StatelessWidget {
  const PgChartHead(this.title, {super.key, this.trailing, this.coin = false});

  /// सिक्कों का चार्ट: शीर्षक से पहले सुनहरा सिक्का
  final bool coin;
  final String title;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 9, bottom: 3),
        child: Row(children: [
          if (coin) const Padding(padding: EdgeInsets.only(right: 5), child: GoldCoin(size: 14)),
          Expanded(child: Text(title, style: PgT.text(C.muted))),
          ?trailing,
        ]),
      );
}

/// छूने पर बदलने वाली पंक्ति (चुनी डंडी का सही मान)
class _Caption extends StatelessWidget {
  const _Caption(this.id, this.text);
  final String id, text;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(top: 3), child: Text(text, key: ValueKey('pgcap_$id'), textAlign: TextAlign.center, style: PgT.text(C.hi)));
}

class PgLegend extends StatelessWidget {
  const PgLegend(this.items, {super.key, this.center = true});
  final List<(String, Color)> items;
  final bool center;
  @override
  Widget build(BuildContext context) => Wrap(alignment: center ? WrapAlignment.center : WrapAlignment.start, spacing: 10, runSpacing: 2, children: [
        for (final (t, c) in items)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 8, height: 8, color: c),
            const SizedBox(width: 4),
            Flexible(child: Text(t, style: PgT.tiny())),
          ]),
      ]);
}

// ------------------------------------------------------------------ छल्ला और गोल चार्ट
/// गोल चार्ट का नाप: बड़े अक्षर हों तो बीच का पाठ भी समाए
double _dial(BuildContext c, double d) => d * (MediaQuery.textScalerOf(c).scale(10) / 10).clamp(1.0, 1.25);

/// लक्ष्य का छल्ला: कितना पूरा; बीच में मान
class PgRing extends StatelessWidget {
  const PgRing({super.key, required this.id, required this.value, required this.big, required this.small, required this.color});
  final String id, big, small;

  /// 0..1 (1 से ऊपर = पूरा भरा)
  final double value;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final d = _dial(context, 88);
    return Semantics(
      label: '$big, $small',
      excludeSemantics: true,
      child: _Grow(
        id: id,
        value: value,
        builder: (t) => SizedBox.square(
          dimension: d,
          child: CustomPaint(
            painter: _ArcPainter([(value.clamp(0.0, 1.0) * t, color)], 9),
            child: _dialText(d, big, small),
          ),
        ),
      ),
    );
  }
}

Widget _dialText(double d, String big, String small) => Center(
      child: SizedBox(
        width: d - 28,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(big, maxLines: 1, style: PgT.num(15))),
          const SizedBox(height: 1),
          FittedBox(fit: BoxFit.scaleDown, child: Text(small, maxLines: 1, style: PgT.tiny())),
        ]),
      ),
    );

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.arcs, this.w, {this.sel, this.gap = 0});

  /// (पूरे घेरे का हिस्सा, रंग)
  final List<(double, Color)> arcs;
  final double w, gap;
  final int? sel;
  @override
  void paint(Canvas canvas, Size s) {
    final r = (Offset.zero & s).deflate(w / 2 + 2);
    canvas.drawArc(r, 0, 2 * math.pi, false, Paint()..style = PaintingStyle.stroke..strokeWidth = w..color = PgC.track);
    var a = -math.pi / 2;
    for (final (i, (f, c)) in arcs.indexed) {
      if (f <= 0) continue;
      final sweep = 2 * math.pi * f;
      final g = f >= .999 ? 0.0 : math.min(gap, sweep * .4);
      canvas.drawArc(
          r,
          a + g / 2,
          sweep - g,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = i == sel ? w + 4 : w
            ..color = c);
      a += sweep;
    }
  }

  @override
  bool shouldRepaint(_ArcPainter o) => o.sel != sel || '${o.arcs}' != '$arcs';
}

/// हिस्सों का गोल चार्ट + बग़ल में नाम, गिनती, %। हिस्सा या नाम छूने पर बीच में वही।
class PgDonut extends StatefulWidget {
  const PgDonut({super.key, required this.id, required this.parts, required this.center});
  final String id;
  final List<PgPart> parts;

  /// कुछ न चुना हो तो बीच में: (मान, नाम)
  final (String, String) center;
  @override
  State<PgDonut> createState() => _PgDonutState();
}

class _PgDonutState extends State<PgDonut> {
  int? _sel;
  void _pick(int i) {
    fxHaptic();
    setState(() => _sel = _sel == i ? null : i);
  }

  @override
  Widget build(BuildContext context) {
    final parts = widget.parts;
    final sum = math.max(1, parts.fold(0, (a, p) => a + p.value));
    final sel = _sel == null || _sel! >= parts.length ? null : _sel;
    final (big, small) = sel == null ? widget.center : ('${parts[sel].value}', parts[sel].label);
    final d = _dial(context, 96);
    void tapArc(Offset at) {
      final v = at - Offset(d / 2, d / 2);
      if (v.distance < d * .2) return;
      var x = (math.atan2(v.dy, v.dx) + math.pi / 2) / (2 * math.pi);
      if (x < 0) x += 1;
      for (final (i, p) in parts.indexed) {
        x -= p.value / sum;
        if (x <= 0) return _pick(i);
      }
    }

    return Row(children: [
      GestureDetector(
        key: ValueKey('pgdonut_${widget.id}'),
        behavior: HitTestBehavior.opaque,
        onTapUp: (e) => tapArc(e.localPosition),
        child: _Grow(
          id: widget.id,
          value: sum.toDouble(),
          builder: (t) => SizedBox.square(
            dimension: d,
            child: CustomPaint(painter: _ArcPainter([for (final p in parts) (p.value / sum * t, p.color)], 12, sel: sel, gap: .05), child: _dialText(d, big, small)),
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, p) in parts.indexed)
            Semantics(
              button: true,
              label: '${p.label}: ${p.value}',
              excludeSemantics: true,
              child: OpGesture(
                key: ValueKey('pgpart_${widget.id}_$i'),
                behavior: HitTestBehavior.opaque,
                onTap: () => _pick(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  color: i == sel ? p.color.withValues(alpha: .18) : null,
                  child: Row(children: [
                    Container(width: 9, height: 9, color: p.color),
                    const SizedBox(width: 6),
                    Expanded(child: Text(p.label, style: PgT.text())),
                    Text('${p.value}', style: PgT.num(PgT.value)),
                    SizedBox(width: _dial(context, 38), child: Text('${(p.value * 100 / sum).round()}%', textAlign: TextAlign.right, style: PgT.num(PgT.small, C.muted))),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    ]);
  }
}

// ------------------------------------------------------------------ खड़ी डंडियाँ
class PgCol {
  const PgCol({required this.label, this.value = 0, this.before, this.parts, this.top, required this.note, this.color});

  /// नीचे का नाम ('' = ख़ाली)
  final String label;
  final int value;

  /// पिछली बार का मान (बग़ल में फीकी डंडी)
  final int? before;

  /// हिस्सों वाली डंडी (नीचे से ऊपर); value = इनका जोड़
  final List<(int, Color)>? parts;

  /// डंडी के ऊपर लिखा मान
  final String? top;

  /// छूने पर नीचे की पंक्ति
  final String note;
  final Color? color;
}

/// खड़ी डंडियाँ। [goal] = टूटी सुनहरी रेखा। छूने (या उँगली सरकाने) पर उस डंडी का सही मान।
class PgCols extends StatefulWidget {
  const PgCols({super.key, required this.id, required this.cols, required this.color, required this.hint, this.goal, this.height = 74, this.selected, this.labels});
  final String id, hint;
  final List<PgCol> cols;
  final Color color;
  final int? goal;
  final double height;

  /// शुरू में चुनी डंडी
  final int? selected;

  /// डंडियों के नामों की जगह बराबर दूरी के निशान (घंटे: रात 12, सुबह 6…)
  final List<String>? labels;
  @override
  State<PgCols> createState() => _PgColsState();
}

class _PgColsState extends State<PgCols> {
  late int? _sel = widget.selected;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final n = w.cols.length;
    final maxV = math.max(1, w.cols.fold(w.goal ?? 0, (a, c) => math.max(a, math.max(c.value, c.before ?? 0))));
    final sel = _sel == null || _sel! >= n ? null : _sel;
    final head = w.cols.any((c) => c.top != null) ? 14.0 * MediaQuery.textScalerOf(context).scale(10) / 10 : 4.0;
    void at(double x, double width) {
      final i = (x / (width / n)).floor().clamp(0, n - 1);
      if (i != _sel) {
        fxHaptic();
        setState(() => _sel = i);
      }
    }

    Widget bar(PgCol c, int i, double t, double colW) {
      final two = c.before != null;
      final bw = two ? math.min(colW * .34, 13.0) : math.min(colW * .66, 20.0);
      double h(int v) => v <= 0 ? 0 : math.max(2, w.height * v / maxV * t);
      const r = BorderRadius.only(topLeft: Radius.circular(3), topRight: Radius.circular(3));
      final Widget main = c.parts == null
          ? Container(width: bw, height: h(c.value), decoration: BoxDecoration(color: c.color ?? w.color, borderRadius: r))
          : ClipRRect(
              borderRadius: r,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final (v, k) in c.parts!.reversed)
                  if (v > 0) Container(width: bw, height: w.height * v / maxV * t, decoration: BoxDecoration(color: k, border: Border(bottom: BorderSide(color: const Duo(0xFF10162A, 0xFFFFFDF6, 0xFFFFFFFF), width: w.height * v / maxV > 4 ? 1 : 0)))),
              ]),
            );
      return Container(
        color: i == sel ? C.hi.withValues(alpha: .08) : null,
        alignment: Alignment.bottomCenter,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (c.top != null)
            SizedBox(height: head, width: colW, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.bottomCenter, child: Text(c.top!, maxLines: 1, style: PgT.num(PgT.small)))),
          Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (two) ...[
              Container(width: bw, height: h(c.before!), decoration: const BoxDecoration(color: PgC.skip, borderRadius: r)),
              const SizedBox(width: 2),
            ],
            main,
          ]),
        ]),
      );
    }

    return LayoutBuilder(builder: (context, box) {
      final colW = box.maxWidth / n;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Semantics(
          label: [for (final c in w.cols) if (c.value > 0) c.note].join(', '),
          excludeSemantics: true,
          child: GestureDetector(
            key: ValueKey('pgcols_${w.id}'),
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => at(d.localPosition.dx, box.maxWidth),
            onHorizontalDragUpdate: (d) => at(d.localPosition.dx, box.maxWidth),
            child: _Grow(
              id: w.id,
              value: w.cols.fold(0.0, (a, c) => a + c.value),
              builder: (t) => SizedBox(
                height: w.height + head,
                child: CustomPaint(
                  painter: _BasePainter(goal: w.goal == null ? null : w.goal! / maxV, plot: w.height),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final (i, c) in w.cols.indexed) Expanded(child: bar(c, i, t, colW))]),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 3),
        if (w.labels != null)
          Row(children: [for (final l in w.labels!) Expanded(child: Text(l, style: PgT.tiny()))])
        else
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, c) in w.cols.indexed)
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: Text(c.label, maxLines: 1, style: PgT.tiny(i == sel ? C.hi : C.muted)))),
          ]),
        _Caption(w.id, sel == null ? w.hint : w.cols[sel].note),
      ]);
    });
  }
}

/// आधार-रेखा और लक्ष्य की टूटी रेखा
class _BasePainter extends CustomPainter {
  _BasePainter({required this.goal, required this.plot});
  final double? goal;
  final double plot;
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawLine(Offset(0, s.height), Offset(s.width, s.height), Paint()..color = C.hi.withValues(alpha: .25));
    if (goal != null) _dash(canvas, s.height - plot * goal!, 0, s.width, PX.gold);
  }

  @override
  bool shouldRepaint(_BasePainter o) => o.goal != goal || o.plot != plot;
}

void _dash(Canvas canvas, double y, double x0, double x1, Color c) {
  final p = Paint()
    ..color = c
    ..strokeWidth = 1.3;
  for (var x = x0; x < x1; x += 8) {
    canvas.drawLine(Offset(x, y), Offset(math.min(x + 5, x1), y), p);
  }
}

// ------------------------------------------------------------------ आड़ी डंडियाँ
class PgBar {
  const PgBar({required this.id, required this.label, required this.value, required this.text, this.parts, this.color, this.onTap, this.open, this.child, this.coin = false});
  final String id, label;

  /// मान सिक्कों में
  final bool coin;

  /// 0..1
  final double value;

  /// दाएँ लिखा मान
  final String text;

  /// हिस्सों वाली डंडी: (0..1, रंग)
  final List<(double, Color)>? parts;
  final Color? color;
  final VoidCallback? onTap;

  /// तीर (null = नहीं); खुला हो तो नीचे [child]
  final bool? open;
  final Widget? child;
}

/// आड़ी डंडियाँ: ऊपर नाम और मान, नीचे डंडी। लंबा नाम कटता नहीं, दूसरी पंक्ति में जाता है।
class PgBars extends StatelessWidget {
  const PgBars({super.key, required this.id, required this.bars, required this.color, this.thick = 8});
  final String id;
  final List<PgBar> bars;
  final Color color;
  final double thick;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [for (final b in bars) _row(b)]);

  Widget _row(PgBar b) {
    final parts = b.parts ?? [(b.value, b.color ?? color)];
    final on = b.open ?? false;
    final body = Container(
      padding: EdgeInsets.fromLTRB(4, b.onTap == null ? 2 : 4, 4, b.onTap == null ? 3 : 6),
      color: on ? C.hi.withValues(alpha: .07) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(b.label, style: PgT.text(on ? C.hi : C.text))),
          const SizedBox(width: 6),
          if (b.coin) const Padding(padding: EdgeInsets.only(right: 4), child: GoldCoin(size: 13)),
          Text(b.text, style: PgT.num(PgT.body)),
          if (b.open != null) Icon(on ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 16, color: C.muted),
        ]),
        const SizedBox(height: 2),
        _Grow(
          id: '${id}_${b.id}',
          value: b.value,
          builder: (t) => SizedBox(height: thick, child: CustomPaint(painter: _HPainter([for (final (v, c) in parts) (v * t, c)]))),
        ),
      ]),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Semantics(
        button: b.onTap != null,
        expanded: b.open,
        label: '${b.label}: ${b.text}',
        excludeSemantics: true,
        child: OpGesture(
          key: ValueKey('pgbar_${id}_${b.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: b.onTap == null
              ? null
              : () {
                  fxHaptic();
                  b.onTap!();
                },
          child: body,
        ),
      ),
      if (on && b.child != null)
        Container(
          margin: const EdgeInsets.only(left: 8, bottom: 4),
          padding: const EdgeInsets.only(left: 6),
          decoration: BoxDecoration(border: Border(left: BorderSide(color: color, width: 1.5))),
          child: b.child,
        ),
    ]);
  }
}

class _HPainter extends CustomPainter {
  _HPainter(this.parts);
  final List<(double, Color)> parts;
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = PgC.track);
    var x = 0.0;
    for (final (v, c) in parts) {
      if (v <= 0) continue;
      final w = math.min(math.max(2.0, s.width * v), s.width - x);
      if (w <= 0) break;
      canvas.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(x, 0, math.max(1, w - (parts.length > 1 ? 1 : 0)), s.height), topRight: const Radius.circular(3), bottomRight: const Radius.circular(3)), Paint()..color = c);
      x += w;
    }
  }

  @override
  bool shouldRepaint(_HPainter o) => '${o.parts}' != '$parts';
}

/// काम: जितने काम उतने खाने, पूरे हुए भरे
class PgSteps extends StatelessWidget {
  const PgSteps({super.key, required this.title, required this.done, required this.total});
  final String title;
  final int done, total;
  @override
  Widget build(BuildContext context) => Semantics(
        label: '$title: $done/$total',
        excludeSemantics: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          PgChartHead(title, trailing: Text('$done/$total', style: PgT.num(PgT.body))),
          Row(children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(child: Container(height: 8, color: i < done ? PgC.right : PgC.track)),
            ],
          ]),
        ]),
      );
}

// ------------------------------------------------------------------ एक पट्टी में सब हिस्से
class PgStack extends StatefulWidget {
  const PgStack({super.key, required this.id, required this.parts, this.prefix = '', this.coin = false});
  final String id, prefix;
  final bool coin;
  final List<PgPart> parts;
  @override
  State<PgStack> createState() => _PgStackState();
}

class _PgStackState extends State<PgStack> {
  int? _sel;
  @override
  Widget build(BuildContext context) {
    final parts = widget.parts;
    final sum = math.max(1, parts.fold(0, (a, p) => a + p.value));
    void pick(int i) {
      fxHaptic();
      setState(() => _sel = _sel == i ? null : i);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        key: ValueKey('pgstack_${widget.id}'),
        height: 18,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, p) in parts.indexed)
            if (p.value > 0)
              Expanded(
                // बहुत छोटा हिस्सा भी दिखे
                flex: math.max(p.value * 1000 ~/ sum, 15),
                child: OpGesture(
                  onTap: () => pick(i),
                  child: Container(margin: const EdgeInsets.only(right: 2), color: p.color.withValues(alpha: _sel == null || _sel == i ? 1 : .4)),
                ),
              ),
        ]),
      ),
      const SizedBox(height: 4),
      for (final (i, p) in parts.indexed)
        OpGesture(
          key: ValueKey('pgpart_${widget.id}_$i'),
          behavior: HitTestBehavior.opaque,
          onTap: () => pick(i),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            color: i == _sel ? p.color.withValues(alpha: .2) : null,
            child: Row(children: [
              Container(width: 9, height: 9, color: p.color),
              const SizedBox(width: 6),
              Expanded(child: Text(p.label, style: PgT.text())),
              if (widget.coin) const Padding(padding: EdgeInsets.only(right: 4), child: GoldCoin(size: 13)),
              Text('${widget.prefix}${p.value}', style: PgT.num(PgT.body)),
              SizedBox(width: _dial(context, 38), child: Text('${(p.value * 100 / sum).round()}%', textAlign: TextAlign.right, style: PgT.num(PgT.small, C.muted))),
            ]),
          ),
        ),
    ]);
  }
}

// ------------------------------------------------------------------ रेखा
/// रेखा-चार्ट: [lines] = आड़ी टूटी रेखाएँ (पास, औसत, लक्ष्य)। बिंदु छूने पर सही मान।
class PgTrend extends StatefulWidget {
  const PgTrend({super.key, required this.id, required this.values, required this.notes, required this.color, required this.max, this.first = '', this.last = '', this.lines = const [], this.height = 86, this.fmt});
  final String id;
  final List<double> values;

  /// हर बिंदु की पूरी बात
  final List<String> notes;
  final Color color;
  final double max;

  /// अक्ष के दोनों सिरों के नाम
  final String first, last;
  final List<(double, Color)> lines;
  final double height;

  /// चुने बिंदु के ऊपर का मान
  final String Function(double v)? fmt;
  @override
  State<PgTrend> createState() => _PgTrendState();
}

class _PgTrendState extends State<PgTrend> {
  int? _sel;
  @override
  Widget build(BuildContext context) {
    final w = widget;
    final n = w.values.length;
    final sel = _sel == null || _sel! >= n ? n - 1 : _sel!;
    void at(double x, double width) {
      final i = n == 1 ? 0 : ((x - _LinePainter.pad) / ((width - 2 * _LinePainter.pad) / (n - 1))).round().clamp(0, n - 1);
      if (i != _sel) {
        fxHaptic();
        setState(() => _sel = i);
      }
    }

    return LayoutBuilder(
      builder: (context, box) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Semantics(
          label: w.notes.join(', '),
          excludeSemantics: true,
          child: GestureDetector(
            key: ValueKey('pgtrend_${w.id}'),
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => at(d.localPosition.dx, box.maxWidth),
            onHorizontalDragUpdate: (d) => at(d.localPosition.dx, box.maxWidth),
            child: _Grow(
              id: w.id,
              value: w.values.fold(0.0, (a, b) => a + b) + n,
              builder: (t) => SizedBox(
                height: w.height,
                child: CustomPaint(
                  painter: _LinePainter(w.values, w.color, w.max, w.lines, sel, t, w.fmt?.call(w.values[sel]) ?? '', MediaQuery.textScalerOf(context)),
                ),
              ),
            ),
          ),
        ),
        if (n > 1) Row(children: [Expanded(child: Text(w.first, style: PgT.tiny())), Text(w.last, style: PgT.tiny())]),
        _Caption(w.id, w.notes[sel]),
      ]),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.v, this.color, this.max, this.lines, this.sel, this.t, this.label, this.scaler);
  final List<double> v;
  final Color color;
  final double max, t;
  final List<(double, Color)> lines;
  final int sel;
  final String label;
  final TextScaler scaler;
  static const pad = 14.0;

  @override
  void paint(Canvas canvas, Size s) {
    final top = 4 + scaler.scale(15), h = s.height - top - 5;
    double y(double x) => top + h * (1 - (x / max).clamp(0.0, 1.0));
    Offset pt(int i) => Offset(v.length == 1 ? s.width / 2 : pad + (s.width - 2 * pad) * i / (v.length - 1), y(v[i]));
    canvas.drawLine(Offset(0, y(0)), Offset(s.width, y(0)), Paint()..color = C.hi.withValues(alpha: .25));
    for (final (x, c) in lines) {
      _dash(canvas, y(x), 0, s.width, c);
    }
    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < v.length; i++) {
      path.lineTo(pt(i).dx, pt(i).dy);
    }
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, s.width * t, s.height));
    if (v.length > 1) {
      final fill = Path.from(path)
        ..lineTo(pt(v.length - 1).dx, y(0))
        ..lineTo(pt(0).dx, y(0))
        ..close();
      canvas.drawPath(fill, Paint()..shader = ui.Gradient.linear(Offset(0, top), Offset(0, y(0)), [color.withValues(alpha: .35), color.withValues(alpha: .04)]));
      canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..strokeWidth = 2
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round);
    }
    for (var i = 0; i < v.length; i++) {
      canvas.drawCircle(pt(i), i == sel ? 6 : 4, Paint()..color = const Duo(0xFF10162A, 0xFFFFFDF6, 0xFFFFFFFF));
      canvas.drawCircle(pt(i), i == sel ? 4.5 : 2.8, Paint()..color = i == sel ? C.hi : color);
    }
    canvas.restore();
    if (label.isNotEmpty && t >= 1) {
      final tp = TextPainter(text: TextSpan(text: label, style: PgT.num(PgT.body)), textDirection: TextDirection.ltr, textScaler: scaler)..layout();
      final o = pt(sel);
      tp.paint(canvas, Offset((o.dx - tp.width / 2).clamp(0.0, math.max(0.0, s.width - tp.width)), math.max(0, o.dy - tp.height - 7)));
    }
  }

  @override
  bool shouldRepaint(_LinePainter o) => o.t != t || o.sel != sel || o.label != label || '${o.v}' != '$v' || o.scaler != scaler;
}

// ------------------------------------------------------------------ दिनों के खाने
/// पिछले 4 हफ़्ते: एक खाना = एक दिन; पढ़ा = भरा। नए छात्र को ख़ाली खाने दिखते हैं (कुछ मनगढ़ंत नहीं)।
class PgDays extends StatelessWidget {
  const PgDays({super.key, required this.heads, required this.on, required this.color, required this.today});
  final List<String> heads;

  /// सोमवार से, हफ़्ता-दर-हफ़्ता; null = अभी आया नहीं
  final List<bool?> on;
  final Color color;
  final int today;
  @override
  Widget build(BuildContext context) => Column(children: [
        Row(children: [for (final h in heads) Expanded(child: Text(h, textAlign: TextAlign.center, style: PgT.tiny()))]),
        for (var r = 0; r < on.length; r += 7)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Row(children: [
              for (var i = r; i < r + 7; i++)
                Expanded(
                  child: Container(
                    height: 16,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: on[i] == null ? null : (on[i]! ? color : PgC.track),
                      border: i == today ? Border.all(color: C.hi, width: 1.4) : (on[i] == null ? Border.all(color: PgC.track) : null),
                    ),
                    child: on[i] ?? false ? const Icon(Icons.check_rounded, size: 12, color: C.onAccent) : null,
                  ),
                ),
            ]),
          ),
      ]);
}
