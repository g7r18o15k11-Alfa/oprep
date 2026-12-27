// 🔊 आवाज़ से मार्गदर्शन का छोटा बटन (हर लक्षित स्क्रीन के हेडर/पट्टी में): दबाएँ = इस स्क्रीन की बात फिर सुनें,
// बजते समय ⏹ (दबाएँ = रोकें)। [intro] = यह बटन बनते ही (स्क्रीन पहली बार खुलने पर) एक बार अपने-आप बोले —
// टैबों में नहीं (वहाँ HomeShell तय करता है कि कौन-सा टैब दिख रहा है)।
import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show ChamferShape;

import '../core/voice_guide.dart';
import 'common.dart';

class VoiceReplayButton extends StatefulWidget {
  const VoiceReplayButton(this.id,
      {super.key = const ValueKey('voice_replay'), this.intro = false, this.size = 36, this.onGold = false, this.minWidth = 40, this.minHeight = 48});

  /// क्लिप (VoiceGuide.allIds में से)
  final String id;

  /// स्क्रीन खुलते ही एक बार अपने-आप (इस फ़ोन पर पहली बार)
  final bool intro;

  /// गोले का नाप (छूने की जगह फिर भी ≥ 40×48)
  final double size;

  /// सुनहरी पट्टी पर (गहरा रंग)
  final bool onGold;

  /// छूने की जगह (हेडर में जगह कम हो तो थोड़ी छोटी)
  final double minWidth, minHeight;

  @override
  State<VoiceReplayButton> createState() => _VoiceReplayButtonState();
}

class _VoiceReplayButtonState extends State<VoiceReplayButton> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    if (widget.intro) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _t = Timer(VoiceGuide.introDelay, () {
          if (!_visible()) return;
          unawaited(VoiceGuide.instance.playOnce(widget.id, stillWanted: _visible));
        });
      });
    }
  }

  /// यह स्क्रीन अभी सबसे ऊपर है?
  bool _visible() => mounted && (ModalRoute.of(context)?.isCurrent ?? true);

  @override
  void dispose() {
    _t?.cancel();
    // अपने परिचय वाली स्क्रीन (जैसे मेनू) बंद = उसकी क्लिप भी बंद
    // (dispose के बीच पेड़ "बंद" होता है — रोकना ठीक बाद, microtask में)
    if (widget.intro) {
      final id = widget.id;
      scheduleMicrotask(() {
        if (VoiceGuide.instance.isPlaying(id)) unawaited(VoiceGuide.instance.stop());
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final g = VoiceGuide.instance;
    return ListenableBuilder(
      listenable: g,
      builder: (context, _) {
        final on = g.isPlaying(widget.id);
        final label = s.t(on ? 'vg_stop' : 'vg_replay');
        final ink = widget.onGold ? C.onGold : (on ? C.gold : C.goldLight);
        return Tooltip(
          message: label,
          child: Semantics(
            button: true,
            label: label,
            excludeSemantics: true,
            child: InkWell(
              customBorder: const ChamferShape(cut: 8),
              onTap: () => unawaited(g.toggle(widget.id)),
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: widget.minWidth, minHeight: widget.minHeight),
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: widget.size,
                    height: widget.size,
                    // समीक्षा 12 🟠8(घ): गोला नहीं — बाक़ी बटनों जैसा कटे-कोने वाला चौकोर
                    decoration: ShapeDecoration(
                      color: widget.onGold ? (on ? const Color(0x33000000) : const Color(0x14000000)) : (on ? C.tint(C.gold, .24) : const Duo(0xFF151C2A, 0xFFFFFDF6, 0xFFFFFFFF)),
                      shape: ChamferShape(
                        cut: widget.size * .24,
                        side: BorderSide(color: widget.onGold ? C.onGold.withValues(alpha: .55) : (on ? C.gold : C.line)),
                      ),
                    ),
                    child: Icon(on ? Icons.stop_rounded : Icons.volume_up_rounded, color: ink, size: widget.size * .56),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
