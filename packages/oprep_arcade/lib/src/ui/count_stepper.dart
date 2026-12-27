// v0.3.7 (निदेशक, 1 दिसंबर 2026): "कितने प्रश्न करने हैं?" — हर जगह जहाँ MCQ शुरू होते हैं, एक ही चुनाव।
// पहले से 10 (या जितने उपलब्ध हों), − और + बटन, बीच में लिखने लायक संख्या, नीचे "उपलब्ध: N"।
// संख्या हमेशा 1…उपलब्ध के बीच रहती है। ऐप (lib/widgets/count_stepper.dart) भी यही widget लेता है।
import 'package:oprep_style/plain.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show Duo;

import 'theme.dart';

/// पहले से चुनी गिनती: 10, या कम उपलब्ध हों तो उतने
int defaultQuestionCount(int available) => available <= 0 ? 0 : (available < 10 ? available : 10);

class CountStepper extends StatefulWidget {
  const CountStepper({
    super.key,
    required this.value,
    required this.max,
    required this.onChanged,
    required this.title,
    required this.availableLabel,
    this.hint,
    this.min = 1,
    this.accent = AC.gold,
    this.showTitle = true,
    this.decrementLabel = '−',
    this.incrementLabel = '+',
    this.showFooter = true,
  });

  /// नीचे की "उपलब्ध: N · संकेत" पंक्ति (दौर 2: MCQ-खिड़की पर नहीं — "N उपलब्ध" हेडिंग की पंक्ति में)
  final bool showFooter;

  final int value, min, max;
  final ValueChanged<int> onChanged;

  /// "कितने प्रश्न करने हैं?"
  final String title;

  /// "उपलब्ध: 70"
  final String availableLabel;

  /// "− / + दबाएँ या संख्या लिखें" (null = नहीं)
  final String? hint;
  final Color accent;
  final bool showTitle;

  /// स्क्रीन-रीडर के लिए बटनों के नाम
  final String decrementLabel, incrementLabel;

  @override
  State<CountStepper> createState() => _CountStepperState();
}

class _CountStepperState extends State<CountStepper> {
  late final TextEditingController _c = TextEditingController(text: '${widget.value}');
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit(_c.text);
    });
  }

  @override
  void didUpdateWidget(CountStepper old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && _c.text != '${widget.value}') _c.text = '${widget.value}';
  }

  @override
  void dispose() {
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  int _clamp(int v) => widget.max < widget.min ? widget.max : v.clamp(widget.min, widget.max);

  void _set(int v) {
    final n = _clamp(v);
    if (_c.text != '$n') {
      _c.value = TextEditingValue(text: '$n', selection: TextSelection.collapsed(offset: '$n'.length));
    }
    if (n != widget.value) widget.onChanged(n);
  }

  void _commit(String t) => _set(int.tryParse(t.trim()) ?? widget.value);

  @override
  Widget build(BuildContext context) {
    final a = widget.accent;
    final canDown = widget.value > widget.min;
    final canUp = widget.value < widget.max;
    Widget btn(IconData icon, String label, bool on, VoidCallback tap, Key key) => Semantics(
      button: true,
      enabled: on,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Plain.on ? Plain.white : on ? Color.alphaBlend(a.withValues(alpha: .18), AC.card) : AC.card2,
        shape: RoundedRectangleBorder(
          borderRadius: opRadius(14),
          side: BorderSide(color: Plain.on ? Plain.line : on ? a : AC.line, width: Plain.on ? 1 : 1.6),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: key,
          onTap: on ? tap : null,
          child: SizedBox(width: Plain.on ? 44 : 52, height: Plain.on ? 36 : 52, child: Icon(icon, size: Plain.on ? 22 : 28, color: on ? a : AC.faint)),
        ),
      ),
    );
    return Column(
      key: const ValueKey('count_stepper'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showTitle) ...[
          Text(widget.title, style: h3.copyWith(fontSize: 16.5, color: AC.text)),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            btn(Icons.remove_rounded, widget.decrementLabel, canDown, () => _set(widget.value - 1), const ValueKey('count_minus')),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: Plain.on ? 36 : 52,
                child: TextField(
                  key: const ValueKey('count_field'),
                  controller: _c,
                  focusNode: _focus,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                  style: numStyle(Plain.on ? 19 : 26, color: AC.text, weight: FontWeight.w800),
                  cursorColor: a,
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: const Duo(0xFF1A2130, 0xFFF4EBD3, 0xFFF3F6FA),
                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: Plain.on ? 6 : 10),
                    suffixIcon: Icon(Icons.edit_rounded, size: 18, color: a.withValues(alpha: .9)),
                    suffixIconConstraints: const BoxConstraints(minWidth: 34),
                    prefixIconConstraints: const BoxConstraints(minWidth: 34),
                    prefixIcon: const SizedBox(width: 34),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: opRadius(14),
                      borderSide: BorderSide(color: const Duo(0xFF66718A, 0xFF66718A, 0xFFB9C4D3), width: Plain.on ? 1 : 1.5),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: opRadius(14),
                      borderSide: BorderSide(color: a, width: 2),
                    ),
                  ),
                  onChanged: (t) {
                    final v = int.tryParse(t);
                    if (v != null && v >= widget.min && v <= widget.max && v != widget.value) widget.onChanged(v);
                  },
                  onSubmitted: _commit,
                  onTapOutside: (_) => _focus.unfocus(),
                ),
              ),
            ),
            const SizedBox(width: 10),
            btn(Icons.add_rounded, widget.incrementLabel, canUp, () => _set(widget.value + 1), const ValueKey('count_plus')),
          ],
        ),
        if (widget.showFooter) const SizedBox(height: 6),
        if (widget.showFooter)
        Row(
          children: [
            Text(widget.availableLabel, key: const ValueKey('count_avail'), style: small.copyWith(color: AC.text, fontWeight: FontWeight.w700)),
            if (widget.hint != null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: Text(widget.hint!, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: small.copyWith(color: AC.muted)),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
