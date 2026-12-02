// "दिखते ही भरो" — पट्टियाँ/अंक/चार्ट स्क्रीन पर आते ही 0 से अपने मान तक चलते हैं, फिर स्थिर।
// दोबारा सिर्फ़ तब: टैब फिर खोला गया (नई "visit") या डेटा बदला। स्क्रॉल के हिलने-डुलने पर नहीं।
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// एक टैब-visit का हिसाब: कौन-सी चीज़ किस मान तक दिखाई जा चुकी।
class RevealController extends ChangeNotifier {
  RevealController({this.reduce = false});

  /// reduced-motion: सब सीधे अंतिम रूप में
  bool reduce;

  /// "हल्के इफ़ेक्ट": 30 fps सीमा
  bool lite = false;

  /// टैब दिख रहा है? (छिपे टैब में कुछ नहीं चलता)
  bool active = false;

  /// हर नई visit पर +1
  int epoch = 0;

  /// id → इस visit में आख़िरी बार जिस मान तक पूरा दिखाया
  final Map<String, double> shown = {};

  /// स्क्रॉल वाले हिस्से की चौखट (दिखने की जाँच इसी से)
  final GlobalKey viewportKey = GlobalKey(debugLabel: 'revealViewport');

  final Set<RevealState> _pending = {};
  bool _checkQueued = false;

  /// नई visit — सब फिर से 0 से
  void begin() {
    epoch++;
    shown.clear();
    active = true;
    notifyListeners();
    scheduleCheck();
  }

  void pause() => active = false;

  void scheduleCheck() {
    if (_checkQueued) return;
    _checkQueued = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _checkQueued = false;
      checkNow();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  /// अभी स्क्रीन पर कौन-से रुके हुए हिस्से आ गए — उन्हें चलाओ
  void checkNow() {
    if (!active || _pending.isEmpty) return;
    final vp = viewportKey.currentContext?.findRenderObject();
    if (vp is! RenderBox || !vp.attached || !vp.hasSize) return;
    final vr = vp.localToGlobal(Offset.zero) & vp.size;
    for (final s in _pending.toList()) {
      s._maybeStart(vr);
    }
  }
}

class RevealScope extends InheritedWidget {
  const RevealScope({super.key, required this.controller, required super.child});
  final RevealController controller;
  static RevealController? maybeOf(BuildContext c) => c.getInheritedWidgetOfExactType<RevealScope>()?.controller;
  @override
  bool updateShouldNotify(RevealScope old) => old.controller != controller;
}

/// [builder] को p (0..1, देरी के बाद चलने का हिस्सा), पुराना मान [from] और नया [to] मिलते हैं।
/// p=1 = स्थिर अंतिम रूप। बिना RevealScope (या reduce में) सीधे p=1।
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    required this.id,
    required this.value,
    required this.builder,
    this.duration = const Duration(milliseconds: 900),
    this.delay = Duration.zero,
    this.onDone,
  });
  final String id;
  final double value;
  final Duration duration, delay;
  final Widget Function(BuildContext context, double p, double from, double to) builder;

  /// पूरा चलने पर (जैसे haptic)
  final VoidCallback? onDone;
  @override
  State<Reveal> createState() => RevealState();
}

class RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _ac = AnimationController(vsync: this, duration: widget.delay + widget.duration, value: 1);
  RevealController? _rc;
  double _from = 0, _to = 0;

  /// test: controller का मान (1 = स्थिर अंतिम रूप)
  @visibleForTesting
  double get debugValue => _ac.value;

  @override
  void initState() {
    super.initState();
    _to = widget.value;
    _from = widget.value;
    _stepped = _Stepped(_ac, () => (widget.delay + widget.duration).inMilliseconds);
    _ac.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone?.call();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rc = RevealScope.maybeOf(context);
    if (rc != _rc) {
      _rc?.removeListener(_onEpoch);
      _rc?._pending.remove(this);
      _rc = rc?..addListener(_onEpoch);
      _sync();
    }
  }

  @override
  void didUpdateWidget(Reveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value || oldWidget.id != widget.id) _sync();
  }

  void _onEpoch() {
    if (mounted) setState(_sync);
  }

  void _sync() {
    final rc = _rc;
    final v = widget.value;
    if (rc == null || rc.reduce) {
      rc?._pending.remove(this);
      _from = _to = v;
      _ac.value = 1;
      return;
    }
    final seen = rc.shown[widget.id];
    if (seen == v) {
      // इस visit में इसी मान तक पहले ही चला — स्थिर (जैसे स्क्रॉल से फिर बना widget)
      rc._pending.remove(this);
      if (!_ac.isAnimating) {
        _from = _to = v;
        _ac.value = 1;
      }
      return;
    }
    if (rc._pending.contains(this) && _to == v) return;
    _from = seen ?? 0;
    _to = v;
    _ac.value = 0;
    rc._pending.add(this);
    rc.scheduleCheck();
  }

  void _maybeStart(Rect viewport) {
    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return;
    final r = ro.localToGlobal(Offset.zero) & ro.size;
    final overlap = math.min(r.bottom, viewport.bottom) - math.max(r.top, viewport.top);
    final need = math.min(r.height * .35, 40.0);
    if (overlap < need) return;
    _rc!._pending.remove(this);
    _rc!.shown[widget.id] = _to;
    _ac.forward(from: 0);
  }

  @override
  void dispose() {
    _rc?.removeListener(_onEpoch);
    _rc?._pending.remove(this);
    _stepped.dispose();
    _ac.dispose();
    super.dispose();
  }

  double get _p {
    final total = (widget.delay + widget.duration).inMicroseconds;
    if (total == 0) return 1;
    final d = widget.delay.inMicroseconds / total;
    return ((_ac.value - d) / (1 - d)).clamp(0.0, 1.0);
  }

  /// "हल्के इफ़ेक्ट": ~30 fps — हर 33 ms में ही दोबारा बनता है
  late final _Stepped _stepped;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _rc?.lite == true ? _stepped : _ac,
        builder: (context, _) => widget.builder(context, _p, _from, _to),
      );
}

/// controller के मान को 33 ms के क़दमों में बाँटकर ही सूचना (30 fps सीमा)
class _Stepped extends ChangeNotifier {
  _Stepped(this.ac, this.totalMs) {
    ac.addListener(_on);
  }
  final AnimationController ac;
  final int Function() totalMs;
  int _last = -1;
  void _on() {
    final step = ac.value >= 1 ? 1 << 30 : (ac.value * totalMs() / 33).floor();
    if (step != _last) {
      _last = step;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    ac.removeListener(_on);
    super.dispose();
  }
}

/// गिनती बढ़ती संख्या — "50% पढ़ लिया" जैसे लेबल के लिए [format]
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.id, required this.value, required this.format, this.style, this.delay = Duration.zero, this.duration = const Duration(milliseconds: 900), this.textAlign});
  final String id;
  final double value;
  final String Function(double v) format;
  final TextStyle? style;
  final Duration delay, duration;
  final TextAlign? textAlign;
  @override
  Widget build(BuildContext context) => Reveal(
        id: id,
        value: value,
        delay: delay,
        duration: duration,
        builder: (context, p, from, to) =>
            Text(format(from + (to - from) * Curves.easeOutCubic.transform(p)), style: style, textAlign: textAlign, maxLines: 1, overflow: TextOverflow.ellipsis),
      );
}
