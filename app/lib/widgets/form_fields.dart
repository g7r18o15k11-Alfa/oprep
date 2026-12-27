// v0.3.6 फ़ॉर्म (निदेशक, 1 दिसंबर 2026 — ux_simplify/PLAN.md §7): "नाम कहाँ लिखें, पता ही नहीं चलता"।
//   • हर सवाल: पूरा वाक्य वाला लेबल **खाने के ऊपर** · साफ़ भरा हुआ खाना (theme: C.fieldFill + 1.5 px C.fieldLine) ·
//     focus पर सुनहरी चमक · "यह क्यों पूछा? ▾" छोटा और बाद में · ग़लती उसी खाने पर लाल।
//   • खंड SectionBox में (सुनहरी पट्टी वाली हेडिंग) — boxes.dart।
import 'package:oprep_style/plain.dart';
import 'package:oprep_style/oprep_style.dart' show DropArrow;
import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'package:oprep_style/oprep_style.dart' show SlantBorder, ChamferShape;

/// एक सवाल: लेबल (+ वैकल्पिक) · खाना · क्यों पूछा (तह) · ग़लती
class FieldBlock extends StatefulWidget {
  const FieldBlock({super.key, required this.label, required this.child, this.optional = false, this.why, this.helper, this.error});
  final String label;
  final Widget child;
  final bool optional;

  /// "यह क्यों पूछा?" दबाने पर खुलता है
  final String? why;

  /// हमेशा दिखने वाली छोटी पंक्ति (जैसे "यह नाम दूसरे छात्रों को नहीं दिखता")
  final String? helper;
  final String? error;

  @override
  State<FieldBlock> createState() => _FieldBlockState();
}

class _FieldBlockState extends State<FieldBlock> {
  bool _why = false;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(widget.label, style: ts(14.5, w: FontWeight.w800, h: 1.3))),
          if (widget.optional) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: const ShapeDecoration(shape: SlantBorder(slant: 5, side: BorderSide(color: C.fieldLine))),
              child: Text(s.t('optional_short'), style: ts(12.5, c: C.muted, w: FontWeight.w700)),
            ),
          ],
        ]),
        const SizedBox(height: 6),
        widget.child,
        if (widget.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.error_outline_rounded, color: C.redText, size: 18),
              const SizedBox(width: 6),
              Expanded(child: Text(widget.error!, style: ts(13, c: C.redText, w: FontWeight.w700))),
            ]),
          ),
        if (widget.helper != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(widget.helper!, style: ts(12.5, c: C.muted, h: 1.3))),
        if (widget.why != null)
          Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
              borderRadius: opRadius(8),
              onTap: () => setState(() => _why = !_why),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: Plain.h(36)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.help_outline_rounded, size: 16, color: C.muted),
                    const SizedBox(width: 4),
                    Text(s.t('ob_why'), style: ts(12.5, c: C.muted, w: FontWeight.w700)),
                    DropArrow(open: _why, size: 18, color: C.muted),
                  ]),
                ),
              ),
            ),
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 160),
          alignment: Alignment.topLeft,
          child: _why && widget.why != null ? Text(widget.why!, style: ts(12.5, c: C.muted, h: 1.35)) : const SizedBox(width: double.infinity),
        ),
      ]),
    );
  }
}

/// focus होते ही खाने के चारों ओर हल्की सुनहरी चमक (lite/कम-एनिमेशन में सिर्फ़ सुनहरा किनारा — theme)
class GlowFocus extends StatefulWidget {
  const GlowFocus({super.key, required this.child});
  final Widget child;
  @override
  State<GlowFocus> createState() => _GlowFocusState();
}

class _GlowFocusState extends State<GlowFocus> {
  bool _on = false;
  @override
  Widget build(BuildContext context) {
    final still = GfxScope.still(context);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (v) => setState(() => _on = v),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        // दौर 2: चमक भी खाने जैसे कटे कोनों में (पहले गोल 14)
        decoration: ShapeDecoration(
          shape: const ChamferShape(cut: 8),
          shadows: _on && !still ? [OpGlow(color: C.gold.withValues(alpha: .35), blurRadius: 14, spreadRadius: -2)] : const [],
        ),
        child: widget.child,
      ),
    );
  }
}

/// dropdown का डिब्बा — TextField जैसा ही (भराव + किनारा, कटे कोने — दौर 2, पहले गोल 14)
ShapeDecoration fieldBox({bool error = false}) => ShapeDecoration(
      color: C.fieldFill,
      shape: ChamferShape(cut: 8, side: BorderSide(color: error ? C.hard : C.fieldLine, width: error ? 2 : 1.5)),
    );
