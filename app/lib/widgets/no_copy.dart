// लिखे हुए पर देर तक दबाने पर उँगली के ऊपर छोटा popup: "टेक्स्ट कॉपी नहीं कर सकते" (निदेशक, 25 दिसं)।
// पूरे ऐप पर एक जगह से (main.dart)। केवल सुनता है, किसी बटन/स्क्रोल/खेल का स्पर्श नहीं रोकता।
import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show Duo;

import 'common.dart' show AppScope;
import 'gfx/game.dart' show ChamferShape;

class NoCopyHint extends StatefulWidget {
  const NoCopyHint({super.key, required this.child});
  final Widget child;

  static const hold = Duration(milliseconds: 600);

  /// इससे छोटा पाठ (बटन, अंक, नाम) पढ़ने की सामग्री नहीं
  static const minChars = 20;

  @override
  State<NoCopyHint> createState() => _NoCopyHintState();
}

class _NoCopyHintState extends State<NoCopyHint> {
  Timer? _press, _hide;
  int? _pointer;
  Offset _from = Offset.zero;
  Offset? _at;

  @override
  void dispose() {
    _press?.cancel();
    _hide?.cancel();
    super.dispose();
  }

  void _cancel() {
    _press?.cancel();
    _press = null;
    _pointer = null;
  }

  void _down(PointerDownEvent e) {
    final second = _pointer != null;
    _cancel();
    if (second) return; // दो उँगलियाँ = ज़ूम
    _pointer = e.pointer;
    _from = e.position;
    _press = Timer(NoCopyHint.hold, () => _held(e.position, e.viewId));
  }

  void _held(Offset at, int viewId) {
    _cancel();
    if (!mounted || !_onText(at, viewId)) return;
    HapticFeedback.selectionClick();
    setState(() => _at = at);
    _hide?.cancel();
    _hide = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _at = null);
    });
  }

  /// उँगली के नीचे पढ़ने का पाठ है, और वहाँ देर तक दबाने का अपना काम (चैट की शिकायत आदि) या लिखने का खाना नहीं
  static bool _onText(Offset at, int viewId) {
    final r = HitTestResult();
    WidgetsBinding.instance.hitTestInView(r, at, viewId);
    var text = false;
    for (final h in r.path) {
      final o = h.target;
      if (o is RenderEditable) return false;
      if (o is RenderSemanticsGestureHandler && o.onLongPress != null) return false;
      if (o is RenderParagraph && o.text.toPlainText(includePlaceholders: false).trim().length >= NoCopyHint.minChars) text = true;
    }
    return text;
  }

  @override
  Widget build(BuildContext context) {
    final at = _at;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _down,
      onPointerMove: (e) {
        if (e.pointer == _pointer && (e.position - _from).distance > 12) _cancel();
      },
      onPointerUp: (e) => _cancel(),
      onPointerCancel: (e) => _cancel(),
      child: Stack(fit: StackFit.expand, children: [
        widget.child,
        if (at != null)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomSingleChildLayout(delegate: _Above(at, MediaQuery.paddingOf(context).top), child: const _Bubble(key: ValueKey('no_copy'))),
            ),
          ),
      ]),
    );
  }
}

/// उँगली के ऊपर; ऊपर जगह न हो तो नीचे; किनारों से बाहर नहीं
class _Above extends SingleChildLayoutDelegate {
  _Above(this.at, this.top);
  final Offset at;
  final double top;
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) => BoxConstraints(maxWidth: c.maxWidth - 24);
  @override
  Offset getPositionForChild(Size s, Size c) {
    final y = at.dy - c.height - 36;
    return Offset((at.dx - c.width / 2).clamp(12.0, s.width - c.width - 12), y < top + 8 ? at.dy + 36 : y);
  }

  @override
  bool shouldRelayout(_Above o) => o.at != at || o.top != top;
}

class _Bubble extends StatelessWidget {
  const _Bubble({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: DecoratedBox(
          decoration: const ShapeDecoration(
            color: Duo(0xF2111631, 0xF2FFFDF6, 0xF2FFFFFF),
            shape: ChamferShape(cut: 9, side: BorderSide(color: Duo(0xFFFFC233, 0xFF7C5803, 0xFF1457B8), width: 1.4)),
            shadows: [OpGlow(color: Color(0x99000000), blurRadius: 14, offset: Offset(0, 4))],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock_rounded, size: 17, color: Duo(0xFFFFD45C, 0xFF775903, 0xFF1457B8)),
              const SizedBox(width: 7),
              Flexible(
                child: Text(AppScope.of(context).s.t('no_copy'),
                    style: const TextStyle(
                        fontFamily: 'Mukta', fontFamilyFallback: ['OPrepSymbols'], fontSize: 14.5, height: 1.2, fontWeight: FontWeight.w700, color: Duo(0xFFFFF3D0, 0xFF775A03, 0xFF1457B8), decoration: TextDecoration.none)),
              ),
            ]),
          ),
        ),
      );
}
