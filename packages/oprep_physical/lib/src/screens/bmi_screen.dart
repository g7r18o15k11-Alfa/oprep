import 'package:oprep_style/plain.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../bmi.dart';
import '../format.dart';
import '../models.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/charts.dart';

/// BMI (WHO; separate boys/girls charts under 20), exam height–weight standards, monthly weight graph.
class BmiScreen extends StatefulWidget {
  const BmiScreen({
    super.key,
    required this.exam,
    required this.gender,
    required this.lang,
    this.profile = const BodyProfile(),
    this.weightLog = const [],
    this.onProfileChanged,
    this.onWeightSaved,
    this.onCoins,
    this.coinRules = const PhysicalCoinRules(),
    this.now,
  });

  final PetExam exam;
  final PetGender gender;
  final String lang;
  final BodyProfile profile;
  final List<WeightEntry> weightLog;
  final ValueChanged<BodyProfile>? onProfileChanged;
  final ValueChanged<WeightEntry>? onWeightSaved;
  final void Function(int coins, String reason)? onCoins;
  final PhysicalCoinRules coinRules;

  /// "Today" override (tests).
  final DateTime? now;

  @override
  State<BmiScreen> createState() => _BmiScreenState();
}

class _BmiScreenState extends State<BmiScreen> {
  PStrings get s => PStrings(widget.lang);
  late final _h = TextEditingController(text: _fmt(widget.profile.heightCm));
  late final _w = TextEditingController(text: _fmt(_lastWeight));
  late final _ay = TextEditingController(text: widget.profile.ageYears?.toString() ?? '');
  late final _am = TextEditingController(text: widget.profile.ageYears == null ? '' : widget.profile.ageMonths.toString());
  late List<WeightEntry> _log = List.of(widget.weightLog);

  double? get _lastWeight {
    if (widget.weightLog.isEmpty) return null;
    final l = List.of(widget.weightLog)..sort((a, b) => a.date.compareTo(b.date));
    return l.last.kg;
  }

  /// मानक की संख्या दो दशमलव तक (162.56 को 162.6 न दिखाए)
  static String _fmtStd(double? v) => v == null ? '' : v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  static String _fmt(double? v) => v == null ? '' : (v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1));

  @override
  void initState() {
    super.initState();
    for (final c in [_h, _w, _ay, _am]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [_h, _w, _ay, _am]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _d(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));
  int? _i(TextEditingController c) => int.tryParse(c.text.trim());

  double? get _height {
    final v = _d(_h);
    return v == null || v < 100 || v > 230 ? null : v;
  }

  double? get _weight {
    final v = _d(_w);
    return v == null || v < 20 || v > 250 ? null : v;
  }

  int? get _ageMonths {
    final y = _i(_ay);
    if (y == null || y < 5 || y > 80) return null;
    final m = (_i(_am) ?? 0).clamp(0, 11);
    return y * 12 + m;
  }

  void _saveProfile() {
    final h = _height;
    final y = _i(_ay);
    widget.onProfileChanged?.call(BodyProfile(heightCm: h, ageYears: y, ageMonths: (_i(_am) ?? 0).clamp(0, 11)));
  }

  void _logWeight() {
    final w = _weight;
    if (w == null) {
      pToast(context, s.t('invalid'));
      return;
    }
    final now = widget.now ?? DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final firstThisMonth = !_log.any((e) => e.date.year == day.year && e.date.month == day.month);
    final e = WeightEntry(date: day, kg: w);
    setState(() {
      _log = [..._log.where((x) => !(x.date == day)), e];
    });
    widget.onWeightSaved?.call(e);
    if (firstThisMonth) widget.onCoins?.call(widget.coinRules.weightLog, 'weight_log');
    _saveProfile();
    pToast(context, s.t('weight_saved'));
  }

  // the label sits above the box and shrinks to fit: a floating label was cut on a 320 dp phone with large text
  Widget _field(TextEditingController c, String label, {bool decimal = true, int maxLen = 5}) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(label, maxLines: 1, style: pSmall.copyWith(color: PC.muted))),
          const SizedBox(height: 4),
          TextField(
            controller: c,
            keyboardType: TextInputType.numberWithOptions(decimal: decimal),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.,]' : r'[0-9]')),
              LengthLimitingTextInputFormatter(maxLen),
            ],
            textAlign: TextAlign.center,
            style: numStyle(18),
            decoration: const InputDecoration(isDense: true),
            onEditingComplete: () {
              FocusScope.of(context).unfocus();
              _saveProfile();
            },
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return themed(Scaffold(
      appBar: AppBar(title: Text(s.t('bmi_title'))),
      // दौर 2 (जाँच-रिपोर्ट #19): कॉम्पैक्ट — कम खाली जगह, छोटे अंक, कटे-कोने खाने (theme)
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
        PBox(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [_field(_h, s.t('height_cm')), const SizedBox(width: 10), _field(_w, s.t('weight_kg'))]),
            const SizedBox(height: 8),
            Row(children: [
              _field(_ay, s.t('age_y'), decimal: false, maxLen: 2),
              const SizedBox(width: 10),
              _field(_am, s.t('age_m'), decimal: false, maxLen: 2),
            ]),
          ]),
        ),
        const SizedBox(height: 8),
        _result(),
        const SizedBox(height: 8),
        _examStandards(),
        const SizedBox(height: 8),
        _weightCard(),
      ]),
    ));
  }

  String _catLabel(BmiCategory c) => s.t('cat_${c.name}');

  Widget _result() {
    final h = _height, w = _weight;
    if (h == null || w == null) return PNote(s.t('enter_hw'));
    final r = Bmi.classify(weightKg: w, heightCm: h, gender: widget.gender, ageMonths: _ageMonths);
    final color = switch (r.category) {
      BmiCategory.normal => Plain.on ? Plain.greenInk : PC.lime,
      BmiCategory.overweight || BmiCategory.underweight || BmiCategory.thinness => PC.yellowText,
      BmiCategory.obesity => PC.redText,
    };
    final (lo, hi) = Bmi.normalWeightRange(heightCm: h, gender: widget.gender, ageMonths: _ageMonths);
    final List<double> cuts;
    final List<Color> colors;
    if (r.method == BmiMethod.whoTeen) {
      final row = r.teenRow!;
      cuts = [row[2].toDouble(), row[4].toDouble(), row[5].toDouble()];
    } else {
      cuts = const [18.5, 25, 30];
    }
    colors = Plain.on ? const [Color(0xFF7FA3DA), Plain.green, Plain.edge, Plain.red] : const [PC.yellow, PC.lime, PC.orange, PC.red]; // plain-ok: कम / सामान्य / ज़्यादा / मोटापा अलग दिखें
    final am = _ageMonths;
    final sex = s.t(widget.gender == PetGender.male ? 'boys' : 'girls');
    return PBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('your_bmi'), style: pSmall),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(fmtNum(r.bmi), style: numStyle(34, color: color)),
          const SizedBox(width: 10),
          Padding(padding: const EdgeInsets.only(bottom: 6), child: PTag(_catLabel(r.category), fg: PC.bg, bg: color)),
        ]),
        const SizedBox(height: 8),
        BmiGauge(value: r.bmi, cuts: cuts, colors: colors),
        const SizedBox(height: 8),
        Text(s.f('normal_range', {'a': fmtNum(lo), 'b': fmtNum(hi)}), style: pBody.copyWith(fontSize: 15)),
        const SizedBox(height: 6),
        Text(
          r.method == BmiMethod.whoTeen
              ? s.f('method_teen', {'sex': sex, 'age': s.f('age_fmt', {'y': am! ~/ 12, 'm': am % 12})})
              : s.t('method_adult'),
          style: pSmall,
        ),
        const SizedBox(height: 4),
        Text(s.t('bmi_disclaimer'), style: pSmall.copyWith(color: PC.faint)),
        Text('${s.t('source')}: WHO — ${r.method == BmiMethod.whoTeen ? Bmi.whoTeenSource : Bmi.whoAdultSource}',
            style: pSmall.copyWith(color: PC.faint, fontSize: 11.5)),
      ]),
    );
  }

  Widget _examStandards() {
    final exam = widget.exam;
    if (exam == PetExam.ntpc) return PNote(s.t('ntpc_std'));
    final children = <Widget>[];
    // Army chart (official, Agniveer notification para 3.2)
    if (exam == PetExam.agniveer && widget.gender == PetGender.male) {
      children.add(_armyCard());
      children.add(const SizedBox(height: 12));
    }
    final std = BodyStandards.forExam(exam, widget.gender);
    if (std != null) children.add(_standardsCard(std));
    if (children.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  Widget _armyCard() {
    final h = _height, w = _weight, am = _ageMonths;
    final row = h == null || am == null ? null : ArmyWeightStandard.lookup(h, am);
    Widget status = const SizedBox.shrink();
    if (row != null && w != null) {
      if (w < row.minKg) {
        status = PTag(s.f('army_low', {'d': fmtNum(row.minKg - w)}), fg: PC.yellowText, bg: PC.yellowBg);
      } else if (w > row.maxKg) {
        status = PTag(s.f('army_high', {'d': fmtNum(w - row.maxKg)}), fg: PC.redText, bg: PC.redBg);
      } else {
        status = PTag(s.t('army_ok'), fg: PC.greenText, bg: PC.greenBg);
      }
    }
    return PBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('army_chart'), style: pH2.copyWith(color: Plain.title(PC.text))),
        const SizedBox(height: 6),
        if (row == null)
          Text(s.t('army_out'), style: pSmall)
        else ...[
          Text(
              s.f('army_row', {
                'h': row.heightCm,
                'min': fmtNum(row.minKg),
                'max': fmtNum(row.maxKg),
                'age': row.ageBand == '17-20' ? '17–20' : '20–30',
              }),
              style: pBody.copyWith(fontSize: 15)),
          const SizedBox(height: 6),
          Align(alignment: Alignment.centerLeft, child: status),
        ],
        const SizedBox(height: 6),
        Text(s.t('army_note'), style: pSmall),
        Text('${s.t('source')}: ${ArmyWeightStandard.source}', style: pSmall.copyWith(color: PC.faint, fontSize: 11.5)),
      ]),
    );
  }

  Widget _standardsCard(BodyStandards std) {
    final h = _height;
    return PBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.f('exam_standards', {'exam': examName(s, widget.exam)}), style: pH2.copyWith(color: Plain.title(PC.text))),
        if (std.secondary) Text('(${s.t('secondary_src')})', style: pSmall.copyWith(color: PC.yellowText)),
        const SizedBox(height: 8),
        for (final r in std.rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t(r.groupKey), style: pBody.copyWith(fontSize: 15)),
                  Text(
                    [
                      if (r.heightCm != null) '${s.t('std_height')} ${_fmtStd(r.heightCm)} ${s.t('u_cm')}',
                      if (r.chestCm != null) '${s.t('std_chest')} ${_fmtStd(r.chestCm)}${r.chestExpandedCm != null ? '/${_fmtStd(r.chestExpandedCm)}' : ''} ${s.t('u_cm')}',
                      if (r.minWeightKg != null) '${s.t('std_min_weight')} ${_fmtStd(r.minWeightKg)} ${s.t('u_kg')}',
                    ].join(' · '),
                    style: pSmall,
                  ),
                ]),
              ),
              _meets(r, h, _weight),
            ]),
          ),
        const SizedBox(height: 4),
        for (final k in std.noteKeys) Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.t(k), style: pSmall)),
        const SizedBox(height: 4),
        // पूरा लंबा पता नहीं — सिर्फ़ साइट का नाम (समीक्षा दौर 3)
        Text('${s.t('source')}: ${Uri.tryParse(std.source)?.host.isNotEmpty == true ? Uri.parse(std.source).host : std.source}',
            style: pSmall.copyWith(color: PC.faint, fontSize: 11.5)),
      ]),
    );
  }

  Widget _meets(BodyStandardRow r, double? h, double? w) {
    final problems = <String>[
      if (h != null && r.heightCm != null && h < r.heightCm!) s.f('short_by', {'d': _fmtStd(r.heightCm! - h)}),
      if (w != null && r.minWeightKg != null && w < r.minWeightKg!) s.f('weight_short', {'d': fmtNum(r.minWeightKg! - w)}),
    ];
    final checked = (h != null && r.heightCm != null) || (w != null && r.minWeightKg != null);
    if (!checked) return const SizedBox.shrink();
    if (problems.isEmpty) return const Icon(Icons.check_circle, color: PC.green, size: 22);
    return Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (final p in problems) Text(p, style: pSmall.copyWith(color: PC.redText)),
    ]);
  }

  Widget _weightCard() {
    final months = monthlyWeights(_log, months: 12, now: widget.now ?? DateTime.now());
    return PBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('weight_log'), style: pH2.copyWith(color: Plain.title(PC.text))),
        Text(s.t('monthly_hint'), style: pSmall),
        const SizedBox(height: 10),
        if (months.length < 2)
          Text(s.t('weight_need2'), style: pSmall.copyWith(color: PC.faint))
        else
          LineChartView(
            points: [for (final m in months) ChartPoint(s.month(m.$1.month), m.$2)],
            yLabel: (v) => v.toStringAsFixed(1),
          ),
        const SizedBox(height: 12),
        PButton(label: s.t('log_weight'), icon: Icons.monitor_weight_outlined, outline: true, onPressed: _logWeight),
      ]),
    );
  }
}

/// Latest weight in each calendar month, oldest first, limited to the last [months] months.
List<(DateTime, double)> monthlyWeights(List<WeightEntry> log, {int months = 12, required DateTime now}) {
  final byMonth = <int, WeightEntry>{};
  for (final e in log) {
    final k = e.date.year * 12 + e.date.month - 1;
    final cur = byMonth[k];
    if (cur == null || !e.date.isBefore(cur.date)) byMonth[k] = e;
  }
  final nowK = now.year * 12 + now.month - 1;
  final keys = byMonth.keys.where((k) => k > nowK - months && k <= nowK).toList()..sort();
  return [for (final k in keys) (DateTime(k ~/ 12, k % 12 + 1), byMonth[k]!.kg)];
}
