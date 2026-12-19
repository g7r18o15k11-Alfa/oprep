import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue;
import 'package:oprep_style/oprep_style.dart' show G, SlantBorder;

import '../../core/theme.dart';
import 'fill_bar.dart';
import 'stats.dart';

/// निदेशक (19 दिसं, APK v0.5.0): प्रगति-टैब के कार्ड नीचे — हर खाना पतला तिरछा चिप (56 dp),
/// आइकन · बड़ा मान · छोटा नाम, नीचे ज़रूरत हो तो ProgressHue रेखा (लाल→…→आसमानी)। छूते ही संबंधित पन्ना।
class StatChip extends StatelessWidget {
  const StatChip({super.key, required this.icon, required this.color, required this.value, required this.label, this.progress, this.onTap, this.valueColor});
  final IconData icon;
  final Color color;
  final String value, label;

  /// 0..1 — रेखा ProgressHue रंग में; null = रेखा नहीं
  final double? progress;
  final VoidCallback? onTap;
  final Color? valueColor;

  static const height = 56.0;

  @override
  Widget build(BuildContext context) {
    final p = progress?.clamp(0.0, 1.0).toDouble();
    final chip = Container(
      height: height,
      decoration: ShapeDecoration(
        shape: SlantBorder(slant: 8, side: BorderSide(color: color.withValues(alpha: .45), width: 1)),
        gradient: LinearGradient(colors: [G.deep(color, .62), const Color(0xFF111629)], stops: const [0, .8]),
      ),
      child: LayoutBuilder(
        // 320 dp पर (चिप ~94 dp) आइकन पीछे हल्का निशान बनता है, ताकि नाम पूरा दिखे
        builder: (context, box) {
          final narrow = box.maxWidth < 104;
          return Stack(children: [
            if (narrow) Positioned(right: 6, top: 6, child: Icon(icon, size: 20, color: color.withValues(alpha: .45))),
            Padding(
              padding: EdgeInsets.fromLTRB(narrow ? 8 : 10, 0, narrow ? 6 : 8, 3),
              child: Row(children: [
                if (!narrow) ...[Icon(icon, size: 18, color: color), const SizedBox(width: 6)],
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: EdgeInsets.only(right: narrow ? 20 : 0),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(value, maxLines: 1, style: numStyle(16, color: valueColor ?? Colors.white)),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(label, maxLines: 1, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: C.muted, height: 1.15)),
                    ),
                  ]),
                ),
              ]),
            ),
        if (p != null)
          Positioned(
            left: 10,
            right: 12,
            bottom: 5,
            child: Container(
              height: 3,
              color: Colors.white.withValues(alpha: .10),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: p,
                heightFactor: 1,
                child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: ProgressHue.gradient(p)))),
              ),
            ),
          ),
          ]);
        },
      ),
    );
    return Semantics(
      button: onTap != null,
      label: '$label: $value',
      excludeSemantics: true,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: chip),
    );
  }
}

/// चिपों की सघन ग्रिड: [cols] कॉलम, पंक्तियों में (ListView के अंदर GridView नहीं — ऊँचाई तय)
class ChipGrid extends StatelessWidget {
  const ChipGrid({super.key, required this.children, this.cols = 3, this.gap = 6});
  final List<Widget> children;
  final int cols;
  final double gap;
  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += cols) {
      if (i > 0) rows.add(SizedBox(height: gap));
      rows.add(Row(children: [
        for (var j = 0; j < cols; j++) ...[
          if (j > 0) SizedBox(width: gap),
          Expanded(child: i + j < children.length ? children[i + j] : const SizedBox()),
        ],
      ]));
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }
}

/// विषय-वार प्रगति का सघन खाना (52 dp): नाम · % (ProgressHue रंग) · भरती रेखा। छूते ही वह विषय।
class SubjectTile extends StatelessWidget {
  const SubjectTile({super.key, required this.cov, required this.name, required this.pctLabel, this.onTap, this.delay = Duration.zero});
  final SubjectCoverage cov;
  final String name, pctLabel;
  final VoidCallback? onTap;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final f = cov.fraction;
    final hue = ProgressHue.at(f);
    final active = cov.active;
    return Semantics(
      button: true,
      label: '$name, $pctLabel',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 52,
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
          decoration: ShapeDecoration(
            shape: SlantBorder(slant: 7, both: false, side: BorderSide(color: (active ? hue : C.faint).withValues(alpha: .35))),
            color: const Color(0xFF121829),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisAlignment: MainAxisAlignment.center, children: [
            Row(children: [
              Expanded(
                child: Text(name,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, height: 1.15, color: active ? Colors.white : C.muted)),
              ),
              const SizedBox(width: 4),
              Text(pctLabel, style: numStyle(12.5, color: active ? hue : C.faint)),
            ]),
            RevealFillBar(id: 'sub_${cov.subject.id}', value: f, graded: true, height: 5, delay: delay),
          ]),
        ),
      ),
    );
  }
}
