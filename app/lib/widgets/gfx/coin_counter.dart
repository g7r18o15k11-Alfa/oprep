// F1 (फ़ोन-जाँच 3): ऊपर के सिक्के — बिना अलग डिब्बे, घूमता सिक्का + बड़ी गिनती (PlayerBar, CoinChip.wallet)
import 'package:oprep_style/plain.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show Duo;

import 'fx.dart' show GfxScope;
import 'game.dart' show GoldCoin, G;

// ============================================================ F1 (फ़ोन-जाँच 3): ऊपर के सिक्के — बिना अलग डिब्बे
/// F1 (निदेशक: "सिक्कों के लिए अलग रेक्टेंगुलर पट्टी मत दीजिए, बड़ी पट्टी में है ही; बस आइकन और गिनती बड़ा कीजिए, कुछ
/// इफ़ेक्ट लगातार चलता रहे"): घूमता सुनहरा सिक्का + बड़ी चमकती गिनती, कोई फ़्रेम/पट्टी नहीं। PlayerBar और
/// `CoinChip.wallet` (हर पन्ने के ऊपर का बटुआ) यही दिखाते हैं। "एनिमेशन बंद"/हल्के इफ़ेक्ट पर स्थिर।
class CoinCounter extends StatelessWidget {
  const CoinCounter({super.key, required this.text, this.onTap, this.coinSize = 28, this.fontSize = 21});
  final String text;
  final VoidCallback? onTap;
  final double coinSize, fontSize;
  @override
  Widget build(BuildContext context) {
    final inBar = Plain.on && context.findAncestorWidgetOfExactType<AppBar>() != null; // नीली पट्टी पर सफ़ेद
    final row = Row(mainAxisSize: MainAxisSize.min, children: [
      if (inBar) Icon(Icons.toll_rounded, key: const ValueKey('coin_spin'), size: coinSize * .85, color: Plain.white) else SpinCoin(key: const ValueKey('coin_spin'), size: coinSize),
      SizedBox(width: coinSize * .2),
      Text(
        text,
        key: const ValueKey('coin_count'),
        maxLines: 1,
        style: TextStyle(
          fontFamily: 'SpaceGrotesk',
          fontFamilyFallback: const ['Mukta', 'OPrepSymbols'],
          fontWeight: FontWeight.w800,
          fontSize: fontSize,
          color: inBar ? Plain.white : G.gold1,
          height: 1,
          shadows: [OpTextGlow(color: G.gold2.withValues(alpha: .75), blurRadius: 8), const OpTextGlow(color: Duo(0xAA000000, 0x00000000), offset: Offset(0, 1.5), blurRadius: 1)],
        ),
      ),
    ]);
    if (onTap == null) return row;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 44), child: Center(widthFactor: 1, child: row)),
      ),
    );
  }
}

/// लगातार हल्का प्रभाव: हर 3.6 s में सिक्का एक बार अपनी धुरी पर घूमता है (पहले ~1 s), फिर चमक धीरे-धीरे साँस लेती है।
/// गति-बजट: एक ही ticker, RepaintBoundary; GfxScope.still (एनिमेशन बंद / हल्के इफ़ेक्ट) में सादा [GoldCoin]।
class SpinCoin extends StatefulWidget {
  const SpinCoin({super.key, this.size = 28});
  final double size;
  @override
  State<SpinCoin> createState() => _SpinCoinState();
}

class _SpinCoinState extends State<SpinCoin> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));
  bool _run = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run = !GfxScope.still(context);
    if (_run) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final coin = GoldCoin(size: widget.size);
    if (!_run) return coin;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        child: coin,
        builder: (context, child) {
          final t = _c.value;
          // पहले 28%: एक पूरा घुमाव (चौड़ाई cos से), बाक़ी: चमक की साँस
          final spin = t < .28 ? t / .28 : 0.0;
          final sx = spin == 0 ? 1.0 : (_cos(spin * 2 * 3.141592653589793)).abs().clamp(.12, 1.0);
          final breathe = .5 + .5 * _cos((t - .28).clamp(0.0, 1.0) / .72 * 2 * 3.141592653589793 + 3.141592653589793);
          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
              // पीछे की चमक (साँस लेती)
              IgnorePointer(
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle, // oval-ok: सिक्के की चमक
                    boxShadow: [OpGlow(color: G.gold1.withValues(alpha: .25 + .45 * breathe), blurRadius: widget.size * (.35 + .35 * breathe), spreadRadius: widget.size * .04 * breathe)],
                  ),
                ),
              ),
              Transform(alignment: Alignment.center, transform: Matrix4.diagonal3Values(sx, 1, 1), child: child),
            ]),
          );
        },
      ),
    );
  }

  static double _cos(double x) => math.cos(x);
}
