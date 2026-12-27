import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'plain.dart';

/// लाइट के पतले बटन (28–36) छूने में [min] (44) के: पूरे ऐप के ऊपर एक बार (main.dart का builder)।
///
/// अपनी पट्टी से बाहर की छूअन बटन तक पहुँचती ही नहीं (हर ऊपर वाला डिब्बा अपने नाप के बाहर मना कर देता है), इसलिए
/// यहाँ ऊपर से देखते हैं: उँगली ख़ाली जगह पर पड़ी और [min] के दायरे में कोई पतला बटन है, तो वही दबे।
/// जिस चीज़ पर उँगली सीधे पड़ी, वह हमेशा पहले; दो बटनों के बीच में सबसे पास वाला। डार्क में कुछ नहीं बदलता।
class TouchReach extends SingleChildRenderObjectWidget {
  const TouchReach({super.key, super.child, this.min = 44});
  final double min;
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTouchReach(min);
  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderTouchReach).min = min;
}

class _RenderTouchReach extends RenderProxyBox {
  _RenderTouchReach(this.min);
  double min;

  /// सबसे पतली चीज़ 24 की: ऊपर-नीचे 10 तक
  static const _far = 10;
  static const _dirs = [Offset(0, 1), Offset(0, -1), Offset(1, 0), Offset(-1, 0)];

  static bool _tap(HitTestTarget t) =>
      t is RenderSemanticsGestureHandler && t.onTap != null || t is RenderSemanticsAnnotations && t.properties.onTap != null;

  /// छूने पर कुछ करने वाली चीज़ (बटन, खिसकने वाली सूची, लिखने का पन्ना, पाठ की कड़ी)
  static bool _live(HitTestTarget t) => t is RenderPointerListener && t.onPointerDown != null || t is TextSpan && t.recognizer != null || _tap(t);

  /// सूची को खिसकाने वाला डिब्बा: उसका ख़ाली हिस्सा पास के बटन को नहीं रोकता
  static bool _scroller(HitTestTarget t) {
    RenderObject? o = t is RenderPointerListener ? t : null;
    while (o != null && o is! RenderAbstractViewport) {
      RenderObject? next;
      var n = 0;
      o.visitChildren((c) {
        n++;
        next = c;
      });
      o = n == 1 ? next : null;
    }
    return o != null;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final box = child;
    if (box == null) return false;
    if (!Plain.on) return box.hitTest(result, position: position);
    final direct = BoxHitTestResult();
    final hit = box.hitTest(direct, position: position);
    final under = {for (final e in direct.path) e.target};
    final live = under.where((o) => _live(o) && !_scroller(o)).toList();
    for (var d = 1; d <= _far; d++) {
      for (final dir in _dirs) {
        final at = position + dir * d.toDouble();
        if (!size.contains(at)) continue;
        final near = BoxHitTestResult();
        if (!box.hitTest(near, position: at)) continue;
        final path = {for (final e in near.path) e.target};
        final button = path.where(_tap).firstOrNull;
        // वही चीज़ जो उँगली के नीचे है, या उँगली किसी और काम की चीज़ पर है
        if (button is! RenderBox || under.contains(button) || !live.every(path.contains)) continue;
        final side = dir.dx == 0 ? button.size.height : button.size.width;
        if (d > (min - side) / 2) continue;
        box.hitTest(result, position: at);
        return true;
      }
    }
    return hit && box.hitTest(result, position: position);
  }
}
