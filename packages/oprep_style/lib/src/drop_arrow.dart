import 'plain.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'duo.dart';

/// ड्रॉप-डाउन / खुलने वाली पंक्ति का तीर: लूप में हल्का उछलता और चमकता है,
/// ताकि बच्चे का ध्यान जाए कि "यहाँ छूना है"। पूरे ऐप में हर ड्रॉप-डाउन तीर यही हो।
///
/// सभी तीर एक ही घड़ी पर चलते हैं (एक साथ धड़कते हैं)। `MediaQuery.disableAnimations`
/// या `animate: false` पर स्थिर रहता है।
class DropArrow extends StatefulWidget {
  const DropArrow({super.key, this.color, this.size = 22, this.open = false, this.animate = true, this.icon});

  /// न दें तो आसपास के IconTheme का रंग।
  final Color? color;
  final double size;

  /// खुला हो तो तीर ऊपर की ओर (और ऊपर की ओर ही उछलता है)।
  final bool open;
  final bool animate;

  /// अलग आइकन चाहिए (जैसे arrow_drop_down) तो। डिफ़ॉल्ट: expand_more / expand_less।
  final IconData? icon;

  @override
  State<DropArrow> createState() => _DropArrowState();
}

class _DropArrowState extends State<DropArrow> with SingleTickerProviderStateMixin {
  static const _periodMs = 1500;
  late final Ticker _tick;
  final ValueNotifier<double> _t = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    // पहले 40% में दो छोटी उछाल, फिर विराम (ध्यान खींचे पर थकाए नहीं); विराम में मान वही 0 = कोई काम नहीं
    _tick = createTicker((_) {
      final b = (SchedulerBinding.instance.currentFrameTimeStamp.inMilliseconds % _periodMs) / _periodMs / .4;
      _t.value = b >= 1 ? 0 : (b < .5 ? b * 2 : (1 - b) * 2);
    });
    if (widget.animate) _tick.start();
  }

  @override
  void didUpdateWidget(DropArrow old) {
    super.didUpdateWidget(old);
    if (widget.animate && !_tick.isActive) _tick.start();
    if (!widget.animate && _tick.isActive) _tick.stop();
  }

  @override
  void dispose() {
    _tick.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = Plain.on || !widget.animate || MediaQuery.maybeOf(context)?.disableAnimations == true;
    final icon = widget.icon ?? (widget.open ? Icons.expand_less_rounded : Icons.expand_more_rounded);
    final color = widget.color ?? IconTheme.of(context).color ?? const Duo(0xFFFFFFFF, 0xFF14192E, 0xFF17212F);
    final dir = widget.open ? -1.0 : 1.0;
    // चित्र एक बार बनता है; हर फ़्रेम केवल उसकी जगह बदलती है (पहले चमक का blur और अक्षर हर फ़्रेम दोबारा बनते थे: स्क्रोल अटकता था)
    final arrow = Icon(icon, size: widget.size, color: color, shadows: [OpTextGlow(color: color.withValues(alpha: .45), blurRadius: 6)]);
    if (still) return arrow;
    return RepaintBoundary(
      child: ValueListenableBuilder<double>(
        valueListenable: _t,
        builder: (_, v, child) => Transform.translate(offset: Offset(0, dir * v * widget.size * .22), child: child),
        child: RepaintBoundary(child: arrow),
      ),
    );
  }
}

/// ExpansionTile जैसे खुलने वाले widget के लिए: खुला/बंद की स्थिति रखता है ताकि [DropArrow] सही दिशा में हो।
class OpenBuilder extends StatefulWidget {
  const OpenBuilder({super.key, this.initial = false, required this.builder});
  final bool initial;
  final Widget Function(BuildContext context, bool open, ValueChanged<bool> setOpen) builder;

  @override
  State<OpenBuilder> createState() => _OpenBuilderState();
}

class _OpenBuilderState extends State<OpenBuilder> {
  late bool _open = widget.initial;

  @override
  Widget build(BuildContext context) => widget.builder(context, _open, (v) => setState(() => _open = v));
}
