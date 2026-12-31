import 'package:oprep_style/plain.dart';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../physical_log.dart';
import '../practice_result.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import 'event_fields.dart';
import 'pet_widgets.dart';

// फ़िज़िकल के पहले पन्ने के टुकड़े।

/// एक पंक्ति जो जगह कम हो तो छोटी हो जाती है ("…" कभी नहीं)।
class PFit extends StatelessWidget {
  const PFit(this.child, {super.key, this.alignment = Alignment.centerLeft, this.lineHeight});
  final Widget child;

  /// Fixed row height (before text scaling), so neighbours line up even when one of them shrinks.
  final double? lineHeight;
  final Alignment alignment;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: lineHeight == null ? null : MediaQuery.textScalerOf(context).scale(lineHeight!),
        child: FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child),
      );
}

/// दो बराबर आधे। दोनों में पंक्तियों की ऊँचाई तय है, इसलिए बिना नापे सीध में रहते हैं।
Widget pPair(Widget a, Widget? b) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: a),
      if (b != null) ...[const SizedBox(width: 8), Expanded(child: b)],
    ]);

/// अंक का रंग: फ़ेल लाल → पीला → हरा → पूरे अंक आसमानी (केवल-पास वाली परीक्षा: लाल/हरा)।
Color gradeColor(EventScore e) {
  if (!e.entered) return PC.faint;
  if (!e.passed) return PC.redText;
  if (!e.rule.scored) return PC.greenText;
  final f = e.marks / e.maxMarks;
  return f >= 1 ? G.cyan : (f >= .6 ? PC.greenText : PC.yellowText);
}

/// कुल का रंग: कोई स्पर्धा फ़ेल = लाल, फिर अंकों के हिसाब से।
Color totalColor(PetScore s) {
  if (s.failed.isNotEmpty) return PC.redText;
  if (!s.scored) return PC.greenText;
  final f = s.total / s.maxTotal;
  return f >= 1 ? G.cyan : (f >= .6 ? PC.greenText : PC.yellowText);
}

/// "40/50" (अंक वाली) या "पास" / "फ़ेल"।
String verdictText(PStrings s, EventScore e) =>
    !e.passed ? s.t('h_fail') : (e.rule.scored ? '${e.marks}/${e.maxMarks}' : s.t('pass'));

/// "पास 6:00 तक · पूरे अंक 5:00 से कम"
String passLine(PStrings s, EventRule r) => [
      s.f('h_pass', {'t': bandText(s, r, r.passBand)}),
      if (r.scored) s.f('h_full', {'t': bandText(s, r, r.bands.first)}),
    ].join(' · ');

/// तिरछी पट्टी-बटन: [PS.slab] दिखे, 44 छूने में; चुना = सुनहरा, बाकी धुँधले; लंबा नाम छोटा होकर पूरा दिखे।
class PSlab extends StatelessWidget {
  const PSlab({super.key, required this.label, required this.onTap, this.icon, this.selected = false, this.expand = false, this.height, this.touch, this.tone});
  final String label;

  /// लाइट में पट्टी का हल्का रंग (null = क्रीम)
  final Color? tone;
  final IconData? icon;
  final bool selected;
  final bool expand;
  /// दिखने वाली ऊँचाई (null = [PS.slab])
  final double? height;

  /// ऊपर-नीचे की ख़ाली जगह मिलाकर कुल ऊँचाई; null = पट्टियों के बीच [PS.tight]
  final double? touch;

  /// null = बंद (धुँधला)
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final onTap = this.onTap;
    final height = Plain.on ? math.min(this.height ?? PS.slab, PS.slab) : this.height ?? PS.slab;
    final fg = onTap == null ? G.faint : (selected ? G.onGold : (Duo.golden && tone != null ? G.hi : G.text));
    final tap = onTap == null
        ? null
        : () {
            HapticFeedback.selectionClick();
            onTap();
          };

    return Semantics(
      button: true,
      enabled: tap != null,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: tap,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: touch == null ? PS.tight / 2 : math.max(0, (touch! - height) / 2)),
          child: Container(
            height: height,
            padding: EdgeInsets.symmetric(horizontal: expand ? 8 : 12),
            decoration: ShapeDecoration(
              shape: SlantBorder(slant: 8, side: selected ? BorderSide.none : BorderSide(color: Duo.golden ? tone ?? G.line : G.line, width: 1.2)),
              gradient: OpLinear(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: selected ? const [G.goldA, G.goldB] : (Duo.golden && tone != null ? [G.deep(tone!, .34), G.deep(tone!, .60)] : const [G.s2, G.s1]),
              ),
            ),
            child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              if (icon != null) ...[Icon(icon, size: 18, color: selected || onTap == null ? fg : (Duo.golden && tone != null ? G.hi : G.gold1)), const SizedBox(width: 6)],
              Flexible(
                child: PFit(
                  Text(label,
                      style: TextStyle(fontFamily: 'Mukta', fontSize: 15, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: fg, height: 1.2)),
                  alignment: Alignment.center,
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "नतीजा शेयर करें": अभी पूरी हुई और सहेजी दौड़, दोनों पर एक ही बटन।
class RunShareButton extends StatelessWidget {
  const RunShareButton({super.key, required this.s, required this.onTap});
  final PStrings s;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PButton(key: const ValueKey('rc_share'), label: s.t('rc_share'), icon: Icons.share_rounded, onPressed: onTap);
}

/// नीचे से खुलने वाली शीट: कटे कोने, keyboard के ऊपर रहती है, छोटे फ़ोन पर स्क्रोल होती है।
Future<T?> showPSheet<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PC.card,
      shape: const ChamferShape(cut: 14, side: BorderSide(color: G.gold2, width: 1.2)),
      builder: (c) => themed(Builder(
        builder: (c) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(14, 12, 14, 12 + MediaQuery.viewInsetsOf(c).bottom),
            child: Material(type: MaterialType.transparency, child: builder(c)),
          ),
        ),
      )),
    );

/// "ब्लूटूथ ईयरफ़ोन लगा लें" वाली छोटी पंक्ति (पहला पन्ना और रनिंग घड़ी)।
class EarphoneLine extends StatelessWidget {
  const EarphoneLine(this.s, {super.key, this.center = false});
  final PStrings s;
  final bool center;

  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
        const Icon(Icons.headset_rounded, size: 17, color: G.gold2),
        const SizedBox(width: 6),
        Flexible(child: Text(s.t('rw_earphone'), style: pSmall.copyWith(color: PC.text, fontWeight: FontWeight.w600))),
      ]);
}

/// एक स्पर्धा की नाप भरने की शीट; Navigator से मान लौटाती है।
class QuickEntrySheet extends StatefulWidget {
  const QuickEntrySheet({super.key, required this.rule, required this.s, this.previous, this.initial, this.title});
  final EventRule rule;
  final PStrings s;
  final num? previous;

  /// पुरानी नाप सुधारते समय: खाने इसी से भरे मिलते हैं; [title] = किस दिन की
  final num? initial;
  final String? title;

  @override
  State<QuickEntrySheet> createState() => _QuickEntrySheetState();
}

class _QuickEntrySheetState extends State<QuickEntrySheet> {
  late final _fields = EventFields(widget.rule, () => setState(() {
            _error = null;
            _asking = false;
          }), initial: widget.initial);
  String? _error;

  /// "क्या यह सही है?" का जवाब बाकी
  bool _asking = false;

  @override
  void dispose() {
    _fields.dispose();
    super.dispose();
  }

  num? _tryValue() {
    try {
      return _fields.value();
    } on FormatException {
      return null;
    }
  }

  void _save() {
    final v = _tryValue();
    if (v == null) {
      HapticFeedback.mediumImpact();
      setState(() => _error = widget.s.t('invalid'));
    } else if (!_asking && looksWrong(widget.rule, v)) {
      HapticFeedback.mediumImpact();
      setState(() => _asking = true);
    } else {
      HapticFeedback.lightImpact();
      Navigator.of(context).pop(v);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, r = widget.rule, v = _tryValue();
    final sc = v == null ? null : PetEngine.scoreEvent(r, v);
    final implement = r.implementKey == null ? '' : ' · ${s.t(r.implementKey!)}';
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PFit(Text('${eventName(s, r.event)}$implement', style: pH2.copyWith(color: Plain.title(PC.text)))),
      if (widget.title != null) Text(widget.title!, style: pSmall),
      if (widget.previous != null) Text(s.f('h_prev', {'v': fmtEventValue(s, r.event, widget.previous, wholeFeet: r.wholeFeet)}), style: pSmall),
      const SizedBox(height: 12),
      _fields.row(s, autofocus: true),
      const SizedBox(height: 6),
      // तय ऊँचाई: लिखते समय बटन ऊपर-नीचे न हो
      if (!_asking || v == null)
        PFit(
            _error != null
                ? Text(_error!, style: pH2.copyWith(color: PC.redText))
                : sc == null
                    ? Text(passLine(s, r), style: pBody.copyWith(color: PC.muted))
                    : Text.rich(TextSpan(children: [
                        TextSpan(text: verdictText(s, sc), style: numStyle(nLead, color: gradeColor(sc))),
                        TextSpan(text: ' ${s.t('est_tag')}', style: pSmall),
                      ])),
            lineHeight: 28,
            alignment: Alignment.center),
      const SizedBox(height: 2),
      if (_asking && v != null)
        SanityQuestion(s: s, values: [(r, v)], onYes: _save, onFix: () => setState(() => _asking = false))
      else
        PButton(label: s.t('save'), icon: Icons.check_rounded, onPressed: _save),
    ]);
  }
}

/// प्रगति का ग्राफ़: कुल अंक या एक स्पर्धा ([metric]); ऊपर = हमेशा बेहतर।
class ProgressGraph extends StatelessWidget {
  const ProgressGraph({
    super.key,
    required this.log,
    required this.s,
    required this.today,
    required this.metric,
    required this.week,
    required this.bars,
    required this.onWeek,
    required this.onBars,
  });

  final PhysicalLog log;
  final PStrings s;
  final DateTime today;

  /// null = कुल अंक
  final PetEvent? metric;
  final bool week;

  /// true = डंडी वाला ग्राफ़, false = रेखा वाला
  final bool bars;
  final ValueChanged<bool> onWeek, onBars;

  static const minPoints = 3;

  @override
  Widget build(BuildContext context) {
    final m = metric;
    final rule = m == null ? null : log.rules.rule(m)!;
    final from = DateTime(today.year, today.month, today.day - 6);
    final pts = [
      for (final x in m == null ? log.totals : log.samples(m))
        if (!week || !x.day.isBefore(from)) PetSample(x.at, rule == null ? x.value : PetEngine.normalize(rule, x.value)),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(flex: 8, child: PSlab(label: s.t('g_week'), selected: week, expand: true, onTap: () => onWeek(true))),
          const SizedBox(width: 2),
          Expanded(flex: 4, child: PSlab(label: s.t('g_all'), selected: !week, expand: true, onTap: () => onWeek(false))),
          const SizedBox(width: 12),
          Expanded(flex: 5, child: PSlab(label: s.t('g_bars'), selected: bars, expand: true, onTap: () => onBars(true))),
          const SizedBox(width: 2),
          Expanded(flex: 5, child: PSlab(label: s.t('g_line'), selected: !bars, expand: true, onTap: () => onBars(false))),
        ]),
        const SizedBox(height: 4),
        if (pts.length < minPoints) ..._few(m, pts) else ..._chart(m, rule, pts),
      ]);
  }

  Widget _said(IconData i, String text, Color c, TextStyle style) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(i, size: 18, color: c == PC.text ? PC.lime : c),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: style.copyWith(color: c, height: 1.25))),
      ]);

  String _value(PetEvent? m, num v) => m == null ? s.f('marks_d', {'d': v}) : fmtEventValue(s, m, v, wholeFeet: log.rules.rule(m)!.wholeFeet);

  List<Widget> _few(PetEvent? m, List<PetSample> pts) => [
        Row(children: [
          // तीन खाने: कितने अभ्यास हो गए
          for (var i = 0; i < minPoints; i++)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: SizedBox(
                  width: 18,
                  height: 8,
                  child: DecoratedBox(
                      decoration: ShapeDecoration(
                          color: i < pts.length ? PC.green : null, shape: SlantBorder(slant: 4, side: BorderSide(color: i < pts.length ? PC.green : PC.muted, width: 1.2))))),
            ),
          const SizedBox(width: 4),
          Expanded(child: Text(s.f('g_need3', {'n': pts.length}), style: pSmall)),
        ]),
        for (final p in pts)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              Expanded(child: Text(fmtDate(s, p.at), style: pSmall)),
              Text(_value(m, p.value), style: numStyle(nRow)),
            ]),
          ),
      ];

  List<Widget> _chart(PetEvent? m, EventRule? rule, List<PetSample> pts) {
    final steps = switch (m) {
      PetEvent.run => const [5.0, 10.0, 15.0, 30.0, 60.0, 120.0, 300.0, 600.0],
      PetEvent.shotPut when rule!.wholeFeet => const [12.0, 24.0, 36.0, 60.0, 120.0],
      PetEvent.highJump || PetEvent.longJump || PetEvent.shotPut => const [1.0, 2.0, 3.0, 6.0, 12.0, 24.0, 60.0],
      _ => const [1.0, 2.0, 5.0, 10.0, 20.0, 25.0, 50.0],
    };
    String yl(double v) => switch (m) {
          PetEvent.run => fmtClock(v),
          PetEvent.highJump || PetEvent.longJump || PetEvent.shotPut => fmtFtInShort(v),
          _ => '${v.round()}',
        };
    final refs = <ChartRef>[];
    if (rule == null) {
      // कुल का कोई अलग "पास" नहीं; यह वह न्यूनतम है जो हर स्पर्धा पास करने पर बनता ही है
      final min = log.rules.events.fold(0, (a, e) => a + (e.scored && !e.zeroBelow ? e.passBand.marks : 0));
      if (min > 0) refs.add(ChartRef(min.toDouble(), s.f('g_min_total', {'v': min}), PC.orange));
      refs.add(ChartRef(log.rules.maxTotal.toDouble(), s.f('g_full', {'v': log.rules.maxTotal}), G.cyan));
    } else {
      // "20 फ़ीट से ज़्यादा" वाली सीमा पर ">20'": ठीक 20' पर वह अंक नहीं मिलता
      String at(Band b) => '${!rule.lowerIsBetter && !b.inclusive ? '>' : ''}${yl(b.limit)}';
      refs.add(ChartRef(
          rule.passBand.limit,
          rule.zeroBelow ? s.f('g_first', {'m': rule.passBand.marks, 'v': at(rule.passBand)}) : s.f('g_pass', {'v': yl(rule.passBand.limit)}),
          PC.orange));
      if (rule.scored && rule.bands.length > 1) {
        refs.add(ChartRef(rule.bands.first.limit, s.f('g_full', {'v': at(rule.bands.first)}), G.cyan));
      }
    }
    final d = pts.last.value - pts.first.value;
    final better = rule?.lowerIsBetter == true ? d < 0 : d > 0;
    return [
      if (bars)
        BarChartView(
          points: [for (final p in pts) ChartPoint(fmtDate(s, p.at), p.value.toDouble())],
          colors: [for (final p in pts) rule == null ? totalColor(log.days.firstWhere((d) => d.$1 == p.day).$2) : gradeColor(PetEngine.scoreEvent(rule, p.value))],
          // समय कभी असली से तेज़ न दिखे
          valueLabel: (v) => m == PetEvent.run ? fmtClock(v.ceil()) : yl(v),
          yLabel: yl,
          height: 200,
          lowerIsBetter: rule?.lowerIsBetter ?? false,
          refs: refs,
          steps: steps,
        )
      else
        LineChartView(
          points: [for (final p in pts) ChartPoint(fmtDate(s, p.at), p.value.toDouble())],
          yLabel: yl,
          height: 180,
          lowerIsBetter: rule?.lowerIsBetter ?? false,
          refs: refs,
          steps: steps,
        ),
      const SizedBox(height: 4),
      // पहले क्या बदला (रंग में), फिर कितना बाकी: दो छोटी पंक्तियाँ, बीच में टूटता वाक्य नहीं
      Column(key: const ValueKey('ph_graph_line'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _said(d == 0 ? Icons.trending_flat_rounded : (better ? Icons.trending_up_rounded : Icons.trending_down_rounded), graphChange(s, log.rules, m, pts).$1,
            d == 0 ? PC.muted : (better ? PC.greenText : PC.redText), pH3),
        _said(Icons.flag_rounded, graphGoal(s, log.rules, m, pts.last.value), PC.text, pBody),
      ]),
    ];
  }
}

/// ग्राफ़ के नीचे का एक वाक्य: "2 हफ़्ते में 14 सेकंड तेज़; पूरे अंक के लिए 11 सेकंड और।"
/// [pts] = उसी स्पर्धा (null = कुल) की नापें, पुरानी पहले।
String graphLine(PStrings s, ExamPetRules rules, PetEvent? m, List<PetSample> pts) => '${graphChange(s, rules, m, pts).$1}; ${graphGoal(s, rules, m, pts.last.value)}';

String _graphDelta(PStrings s, ExamPetRules rules, PetEvent? m, num v) =>
    m == null ? s.f('marks_d', {'d': v}) : fmtDelta(s, m, v, wholeFeet: rules.rule(m)!.wholeFeet);

/// पहली से आख़िरी नाप का बदलाव ("13 दिन में 5 इंच ज़्यादा") और उसकी दिशा: 1 बेहतर, -1 कमज़ोर, 0 बराबर।
/// [exactDays]: दो महीने तक हफ़्तों की जगह दिन गिने जाएँ (रिपोर्ट, फ़ोटो की तुलना)।
(String, int) graphChange(PStrings s, ExamPetRules rules, PetEvent? m, List<PetSample> pts, {bool exactDays = false}) {
  final rule = m == null ? null : rules.rule(m)!;
  num shown(num v) => m == PetEvent.run ? v.round() : v;
  final days = DateTime.utc(pts.last.day.year, pts.last.day.month, pts.last.day.day)
      .difference(DateTime.utc(pts.first.day.year, pts.first.day.month, pts.first.day.day))
      .inDays;
  final (key, n) = days == 0 ? ('g_tries', pts.length) : (days < (exactDays ? 61 : 7) ? ('g_days', days) : ('g_weeks', (days / 7).round()));
  final span = (n == 1 ? singularAfterCount(s.t(key), en: s.en) : s.t(key)).replaceAll('{n}', '$n');

  final d = shown(pts.last.value) - shown(pts.first.value);
  final up = rule?.lowerIsBetter == true ? d < 0 : d > 0;
  final change = d == 0
      ? s.f('g_same', {'span': span})
      : s.f(m == PetEvent.run ? (up ? 'g_run_up' : 'g_run_down') : (up ? 'g_up' : 'g_down'), {'span': span, 'd': _graphDelta(s, rules, m, d.abs())});
  return (change, d == 0 ? 0 : (up ? 1 : -1));
}

/// [last] के बाद कितना बाकी: "पूरे अंक के लिए 11 सेकंड और।"
String graphGoal(PStrings s, ExamPetRules rules, PetEvent? m, num last) {
  final rule = m == null ? null : rules.rule(m)!;
  String delta(num v) => _graphDelta(s, rules, m, v);
  final String goal;
  if (rule == null) {
    goal = last >= rules.maxTotal ? s.t('g_is_full') : s.f('g_to_full', {'d': delta(rules.maxTotal - last)});
  } else {
    final sc = PetEngine.scoreEvent(rule, last);
    if (!sc.passed) {
      goal = s.f('g_to_pass', {'d': delta(sc.tip!.delta)});
    } else if (!rule.scored) {
      goal = sc.tip!.delta == 0 ? s.t('g_is_pass') : s.f('g_margin', {'d': delta(sc.tip!.delta)});
    } else if (sc.marks == rule.maxMarks) {
      goal = s.t('g_is_full');
    } else {
      final t = PetEngine.gapTo(rule, last, rule.bands.first);
      goal = s.f('g_to_full', {'d': delta(t)});
    }
  }
  return goal;
}
