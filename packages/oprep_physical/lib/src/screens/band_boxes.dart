import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show G, OpCard;

import '../format.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../strings.dart';
import '../theme.dart';
import 'home_widgets.dart' show PFit;

/// Rich text from a strings.dart template: `{key}` places are replaced by [parts], the rest keeps the base style.
TextSpan templateSpan(String template, Map<String, TextSpan> parts) {
  final out = <InlineSpan>[];
  template.splitMapJoin(
    RegExp(r'\{(\w+)\}'),
    onMatch: (m) {
      out.add(parts[m[1]] ?? TextSpan(text: m[0]));
      return '';
    },
    onNonMatch: (t) {
      if (t.isNotEmpty) out.add(TextSpan(text: t));
      return '';
    },
  );
  return TextSpan(children: out);
}

/// One result box: a band of the exam's rule, or everything short of the last band ([fail]).
class RunBand {
  const RunBand({required this.template, this.time = '', required this.result, this.fail = false});

  /// "{v} से कम" / "{v} तक" / "{v} से ज़्यादा"; jumps, throws and reps: the whole text ("कम-से-कम 4 फ़ीट 8 इंच").
  final String template;
  final String time;

  /// "50 अंक", "पास", "फ़ेल"
  final String result;
  final bool fail;

  String get limitText => template.replaceAll('{v}', time);
}

/// The boxes of an event's [rule], best first; the last is the fail box (or 0 marks where the exam has no pass mark).
/// Numbers come only from the rule.
List<RunBand> runBands(PStrings s, EventRule rule) {
  if (!rule.lowerIsBetter) {
    return [
      for (final b in rule.bands) RunBand(template: bandText(s, rule, b), result: rule.scored ? s.f('marks_n', {'n': b.marks}) : s.t('pass')),
      RunBand(template: zeroBandText(s, rule), result: rule.zeroBelow ? s.f('marks_n', {'n': 0}) : s.t('h_fail'), fail: !rule.zeroBelow),
    ];
  }
  return [
      for (final b in rule.bands)
        RunBand(
          template: s.t(b.inclusive ? 'band_le' : 'band_lt'),
          time: fmtClock(b.limit),
          result: rule.scored ? s.f('marks_n', {'n': b.marks}) : s.t('pass'),
        ),
      RunBand(
        template: s.t(rule.passBand.inclusive ? 'band_gt' : 'band_ge'),
        time: fmtClock(rule.passBand.limit),
        result: s.t('h_fail'),
        fail: true,
      ),
    ];
}

/// Index in [runBands] of the box that [score] falls in.
int runBandIndex(EventScore score) => score.bandIndex ?? score.rule.bands.length;

/// All result boxes: big (before the run) or one compact row ([strip], during and after the run).
class RunBandBoxes extends StatelessWidget {
  const RunBandBoxes({super.key, required this.s, required this.rule, this.lit, this.strip = false, this.paper = false});
  final PStrings s;
  final EventRule rule;

  /// The box to light up; null = none.
  final int? lit;
  final bool strip;

  /// धूप वाला सफ़ेद पन्ना: डार्क थीम में भी डिब्बे हल्के
  final bool paper;

  @override
  Widget build(BuildContext context) {
    final bands = runBands(s, rule);
    // अंक का रंग वही जो सूची में: पूरे = आसमानी, अच्छे = हरा, बाकी = पीला
    Color grade(int i) => i >= rule.bands.length
        ? (rule.zeroBelow ? PC.muted : PC.redText)
        : !rule.scored
            ? PC.greenText
            : (i == 0 ? G.cyan : (rule.bands[i].marks / rule.maxMarks >= .6 ? PC.greenText : PC.yellowText));
    Widget box(int i, _BoxLook look) =>
        RunBandBox(grade: grade(i), paper: paper, key: ValueKey('rw_band_$i'), band: bands[i], lit: lit == i, dim: lit != null && lit != i, look: look);
    Widget row(List<Widget> boxes, double gap) => IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, b) in boxes.indexed) ...[if (i > 0) SizedBox(width: gap), Expanded(child: b)],
          ]),
        );
    if (strip) return row([for (var i = 0; i < bands.length; i++) box(i, _BoxLook.strip)], 5);
    return LayoutBuilder(builder: (context, c) {
      // छोटा फ़ोन या बड़े अक्षर: एक के नीचे एक
      // या लंबा लिखा ("कम-से-कम 4 फ़ीट 8 इंच")
      final narrow = c.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 270 || bands.any((b) => b.time.isEmpty && b.limitText.length > _halfText);
      final step = narrow ? 1 : 2;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < bands.length; i += step) ...[
          if (i > 0) const SizedBox(height: PS.tight),
          // अकेला बचा डिब्बा पूरी चौड़ाई में, एक पंक्ति का
          if (narrow || i + 1 == bands.length) box(i, _BoxLook.line) else row([box(i, _BoxLook.big), box(i + 1, _BoxLook.big)], 6),
        ],
      ]);
    });
  }
}

/// इससे लंबा लिखा आधी चौड़ाई के डिब्बे में छोटा पड़ जाता है
const _halfText = 12;

/// एक पंक्ति के डिब्बे में भी ज़्यादा जगह माँगने वाला लिखा
const _longText = 19;

enum _BoxLook { big, line, strip }

class RunBandBox extends StatelessWidget {
  const RunBandBox({super.key, required this.band, required this.lit, required this.dim, required this._look, this.grade = PC.text, this.paper = false});
  final RunBand band;
  final bool lit, dim, paper;
  final Color grade;
  final _BoxLook _look;

  @override
  Widget build(BuildContext context) {
    final fail = band.fail;
    final Color fg, resultFg, edge;
    Color on(Duo c) => paper && !Duo.light ? Color(c.lite) : c;
    if (lit) {
      fg = resultFg = fail ? Colors.white : G.onGold;
      edge = fail ? PC.red : G.gold1;
    } else if (dim) {
      fg = resultFg = on(PC.muted);
      edge = on(PC.line);
    } else {
      fg = on(PC.text);
      resultFg = _look == _BoxLook.strip ? (fail ? on(PC.redText) : fg) : grade;
      edge = fail ? on(PC.red) : on(PC.line);
    }
    final words = TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, color: fg, height: 1.15);
    // तय ऊँचाई: सब डिब्बों की पंक्तियाँ सीध में, और सिकुड़ने पर भी नाप पक्की
    Widget fit(Widget w, double height, [Alignment a = Alignment.center]) => PFit(w, lineHeight: height, alignment: a);
    Widget limit(double num, double word) => Text.rich(
          TextSpan(children: [
            // अंक बड़े, शब्द छोटे
            for (final m in RegExp(r'[\d:–]+|[^\d:–]+').allMatches(band.limitText))
              TextSpan(text: m[0], style: RegExp(r'^\d').hasMatch(m[0]!) ? numStyle(num, color: fg) : null),
          ]),
          style: words.copyWith(fontSize: word),
          maxLines: 1,
        );
    Widget result(double size) => Text(band.result, maxLines: 1, style: numStyle(size, color: resultFg));

    final Widget child;
    switch (_look) {
      case _BoxLook.big:
        child = Row(children: [
          Expanded(flex: 11, child: fit(limit(17, 13), 24, Alignment.centerLeft)),
          const SizedBox(width: 6),
          Expanded(flex: 8, child: fit(result(17), 24, Alignment.centerRight)),
        ]);
      case _BoxLook.line:
        child = Row(children: [
          // लंबे लिखे ("15 फ़ीट से ज़्यादा, 16 फ़ीट तक") को ज़्यादा जगह
          Expanded(flex: band.limitText.length > _longText ? 5 : 3, child: fit(limit(17, 14), 24, Alignment.centerLeft)),
          const SizedBox(width: 8),
          Expanded(flex: 2, child: fit(result(17), 24, Alignment.centerRight)),
        ]);
      case _BoxLook.strip:
        // संख्या और "से कम / तक" अलग पंक्तियों में, भाषा के क्रम से
        final time = fit(Text(band.time, maxLines: 1, style: numStyle(18, color: fg)), 20);
        final word = fit(Text(band.template.replaceAll('{v}', '').trim(), maxLines: 1, style: words.copyWith(fontSize: 12.5)), 16);
        child = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (band.template.startsWith('{v}')) ...[time, word] else ...[word, time],
          const SizedBox(height: 2),
          fit(result(16.5), 21),
        ]);
    }
    return Semantics(
      selected: lit,
      label: '${band.limitText}, ${band.result}',
      excludeSemantics: true,
      child: OpCard(
        cut: _look == _BoxLook.strip ? 6 : 9,
        edge: edge,
        edgeWidth: lit ? 2 : 1.2,
        glow: lit,
        fill: lit
            ? OpLinear(
                begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fail ? const [G.danger2, Duo(0xFFB01722, 0xFFB01722, 0xFFC02020)] : const [G.goldA, G.goldB])
            : null,
        color: Plain.on && lit ? (fail ? Plain.red : Plain.blue) : fail && !dim ? on(PC.redBg) : (paper && !Duo.light ? const Color(0xFFFFFFFF) : null),
        pad: switch (_look) {
          _BoxLook.big => const EdgeInsets.fromLTRB(10, 5, 10, 5),
          _BoxLook.line => const EdgeInsets.fromLTRB(12, 5, 12, 5),
          _BoxLook.strip => const EdgeInsets.fromLTRB(4, 6, 4, 6),
        },
        child: child,
      ),
    );
  }
}
