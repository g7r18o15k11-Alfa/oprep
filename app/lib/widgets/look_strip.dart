import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/plain.dart';
import 'package:oprep_style/oprep_style.dart' show G, OpGesture, SlantBorder;

import '../widgets/common.dart';
import '../core/theme.dart';
import '../core/theme_mode.dart';

/// सेटिंग की थीम-पट्टी: डार्क · लाइट · सफ़ेद · फ़ोन जैसा, चारों एक ही पतली पंक्ति में, हर नाम के आगे उसी थीम का छोटा नमूना
class LookStrip extends StatelessWidget {
  const LookStrip({super.key});

  /// दिखने वाली ऊँचाई; छूने की जगह 44
  static const double height = 32;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return Row(children: [
      Padding(padding: const EdgeInsets.only(right: 6), child: Text(s.t('set_look'), maxLines: 1, softWrap: false, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: C.hi.pg, height: 1.1))),
      for (final (i, l) in kLooks.indexed) ...[
        if (i > 0) const SizedBox(width: 4),
        Expanded(
          // "फ़ोन जैसा" लंबा नाम है
          flex: l == 'system' ? 13 : 10,
          child: _seg(s.t('look_$l'), l, st.look == l, () => st.setLook(l)),
        ),
      ],
    ]);
  }

  Widget _seg(String label, String look, bool on, VoidCallback tap) => Semantics(
        button: true,
        selected: on,
        label: label,
        excludeSemantics: true,
        child: OpGesture(
          key: ValueKey('set_look_$look'),
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Container(
                height: height,
                padding: const EdgeInsets.symmetric(horizontal: 7),
                decoration: ShapeDecoration(
                  shape: SlantBorder(slant: 6, side: BorderSide(color: on ? (Plain.on ? Plain.blue : G.goldLip) : (Plain.on ? Plain.edge : C.line), width: 1.2)),
                  gradient: on && !Plain.on ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad) : null,
                  color: on ? (Plain.on ? Plain.blue : null) : C.card2,
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(width: 13, height: 13, child: CustomPaint(painter: _LookSample(look))),
                      const SizedBox(width: 5),
                      Text(label, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, height: 1.1, color: on ? (Plain.on ? Plain.white : G.onGold) : C.text)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// थीम का नन्हा नमूना: पृष्ठभूमि और दो पट्टियाँ, हर थीम में उसी के असली रंग (चालू थीम से नहीं बदलते)
class _LookSample extends CustomPainter {
  const _LookSample(this.look);
  final String look;

  static const _dark = Color(0xFF0B0E14); // plain-ok: थीम का नमूना
  static const _of = {
    'dark': (_dark, Color(0xFFFFB300), Color(0xFF3A4366)), // plain-ok: थीम का नमूना
    'light': (_dark, Color(0xFFFFE27A), Color(0xFFC9D9F7)), // plain-ok: थीम का नमूना
    'white': (Color(0xFFFFFFFF), Color(0xFF1457B8), Color(0xFF157A3C)), // plain-ok: थीम का नमूना
  };

  @override
  void paint(Canvas canvas, Size s) {
    void tile(String k, Rect clip) {
      final (bg, a, b) = _of[k]!;
      canvas.save();
      canvas.clipRect(clip);
      canvas.drawRect(Offset.zero & s, Paint()..color = bg);
      canvas.drawRect(Rect.fromLTWH(2, 3, s.width - 4, 3), Paint()..color = a);
      canvas.drawRect(Rect.fromLTWH(2, 8, s.width - 4, 3), Paint()..color = b);
      canvas.restore();
    }

    if (look == 'system') {
      tile('dark', Rect.fromLTWH(0, 0, s.width / 2, s.height));
      tile('light', Rect.fromLTWH(s.width / 2, 0, s.width / 2, s.height));
    } else {
      tile(look, Offset.zero & s);
    }
    canvas.drawRect((Offset.zero & s).deflate(.5), Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = const Color(0xFF7D8CA1)); // plain-ok: थीम का नमूना
  }

  @override
  bool shouldRepaint(_LookSample o) => o.look != look;
}
