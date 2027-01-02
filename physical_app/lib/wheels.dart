// जन्मतिथि, लंबाई, वज़न: लिखना नहीं, घुमाकर चुनना। नीचे की शीट, बीच की सुनहरी पट्टी पर जो है वही चुना।
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart' show ActionBtn, PC;
import 'package:oprep_style/oprep_style.dart';

import 'app_state.dart';
import 'ui.dart';

const _monthsHi = ['जनवरी', 'फ़रवरी', 'मार्च', 'अप्रैल', 'मई', 'जून', 'जुलाई', 'अगस्त', 'सितंबर', 'अक्टूबर', 'नवंबर', 'दिसंबर'];
const _monthsEn = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

String dobText(AppState st, DateTime d) => '${d.day} ${(st.lang == 'en' ? _monthsEn : _monthsHi)[d.month - 1]} ${d.year}';

/// "168 cm (5 फ़ीट 6 इंच)"
String heightText(AppState st, double cm) {
  final inch = (cm / 2.54).round();
  return st.s('${_num(cm)} से.मी. (${inch ~/ 12} फ़ीट ${inch % 12} इंच)', '${_num(cm)} cm (${inch ~/ 12} ft ${inch % 12} in)');
}

String weightText(AppState st, double kg) => st.s('${_num(kg)} किलो', '${_num(kg)} kg');
String _num(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

Future<DateTime?> pickDob(BuildContext context, AppState st, DateTime? now) {
  final today = st.now, first = today.year - 60, last = today.year - 10;
  final start = now ?? DateTime(today.year - 20, 1, 1);
  return _sheet<DateTime>(context, st, st.s('जन्मतिथि', 'Date of birth'), [
    (items: [for (var d = 1; d <= 31; d++) '$d'], at: start.day - 1, flex: 2),
    (items: st.lang == 'en' ? _monthsEn : _monthsHi, at: start.month - 1, flex: 4),
    (items: [for (var y = first; y <= last; y++) '$y'], at: (start.year - first).clamp(0, last - first), flex: 3),
  ], (at) {
    final y = first + at[2], m = at[1] + 1, days = DateTime(y, m + 1, 0).day;
    return DateTime(y, m, (at[0] + 1).clamp(1, days));
  }, (d) => dobText(st, d));
}

Future<double?> pickHeight(BuildContext context, AppState st, double? now) => _sheet<double>(
    context, st, st.s('लंबाई', 'Height'), [(items: [for (var c = 120; c <= 215; c++) '$c'], at: ((now ?? 168).round() - 120).clamp(0, 95), flex: 1)], (at) => 120.0 + at[0], (v) => heightText(st, v));

Future<double?> pickWeight(BuildContext context, AppState st, double? now) => _sheet<double>(
    context, st, st.s('वज़न', 'Weight'), [(items: [for (var k = 60; k <= 300; k++) _num(k / 2)], at: (((now ?? 60) * 2).round() - 60).clamp(0, 240), flex: 1)], (at) => (60 + at[0]) / 2, (v) => weightText(st, v));

typedef _Wheel = ({List<String> items, int at, int flex});

Future<T?> _sheet<T>(BuildContext context, AppState st, String title, List<_Wheel> wheels, T Function(List<int>) value, String Function(T) text) =>
    showAppSheet<T>(context, title: title, builder: (c) => _Wheels<T>(wheels: wheels, value: value, text: text, ok: st.s('ठीक है', 'OK')));

class _Wheels<T> extends StatefulWidget {
  const _Wheels({super.key, required this.wheels, required this.value, required this.text, required this.ok});
  final List<_Wheel> wheels;
  final T Function(List<int>) value;
  final String Function(T) text;
  final String ok;
  @override
  State<_Wheels<T>> createState() => _WheelsState<T>();
}

class _WheelsState<T> extends State<_Wheels<T>> {
  late final List<int> _at = [for (final w in widget.wheels) w.at];
  late final _ctl = [for (final w in widget.wheels) FixedExtentScrollController(initialItem: w.at)];

  @override
  void dispose() {
    for (final c in _ctl) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final row = MediaQuery.textScalerOf(context).scale(20) * 1.3 + 14;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(widget.text(widget.value(_at)), key: const ValueKey('wheel_value'), textAlign: TextAlign.center, style: tTitle.copyWith(fontSize: 20, color: Plain.title(G.gold1))),
      const SizedBox(height: 6),
      SizedBox(
        height: row * 4.4,
        child: Stack(alignment: Alignment.center, children: [
          Container(
            height: row,
            decoration: ShapeDecoration(
                gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.goldA, G.goldB]), shape: const SlantBorder(slant: 7)),
          ),
          Row(children: [
            for (final (i, w) in widget.wheels.indexed)
              Expanded(
                flex: w.flex,
                child: ListWheelScrollView.useDelegate(
                  key: ValueKey('wheel_$i'),
                  controller: _ctl[i],
                  itemExtent: row,
                  diameterRatio: 2.2,
                  physics: const FixedExtentScrollPhysics(),
                  onSelectedItemChanged: (x) {
                    HapticFeedback.selectionClick();
                    setState(() => _at[i] = x);
                  },
                  childDelegate: ListWheelChildBuilderDelegate(
                    childCount: w.items.length,
                    builder: (context, x) {
                      final on = x == _at[i];
                      return Center(
                        child: Fit(w.items[x],
                            align: Alignment.center, style: tBody.copyWith(fontSize: on ? 21 : 18, height: 1.2, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: on ? G.onGold : PC.muted)),
                      );
                    },
                  ),
                ),
              ),
          ]),
        ]),
      ),
      const SizedBox(height: 10),
      ActionBtn(key: const ValueKey('wheel_ok'), label: widget.ok, icon: Icons.check_rounded, onTap: () => Navigator.of(context).pop(widget.value(_at))),
    ]);
  }
}
