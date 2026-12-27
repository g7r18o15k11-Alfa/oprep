import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../core/flavor.dart';

/// खुलते ही: "OPrep" + "Powered by ALFA Academy" (निदेशक, 28 नवंबर 2026)
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: C.page,
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const _Logo(),
          const SizedBox(height: 18),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: 'O', style: TextStyle(color: Plain.on ? Plain.green : C.lime.pg)),
              TextSpan(text: 'Prep', style: TextStyle(color: C.text.pg)),
            ]),
            style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 52, fontWeight: FontWeight.w700, fontVariations: [FontVariation('wght', 700)], letterSpacing: -1.5, decoration: TextDecoration.none),
          ),
          // सिपाही-ऐप (flavor constable): "OPrep · बिहार पुलिस सिपाही"
          if (Flavor.isConstable) ...[
            SizedBox(height: 2),
            Text('बिहार पुलिस सिपाही',
                key: ValueKey('splash_flavor'),
                style: TextStyle(fontFamily: 'Mukta', fontSize: 22, fontWeight: FontWeight.w800, color: C.gold, decoration: TextDecoration.none).pg),
          ],
          const SizedBox(height: 6),
          Text('Powered by ALFA Academy',
              style: TextStyle(fontFamily: 'Mukta', fontSize: 16, fontWeight: FontWeight.w600, color: C.muted.pg, decoration: TextDecoration.none)),
          const SizedBox(height: 40),
          SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: Plain.on ? Plain.green : C.lime.pg)),
        ]),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();
  @override
  Widget build(BuildContext context) => Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(color: C.lime, borderRadius: opRadius(26)),
        alignment: Alignment.center,
        child: const Text('OP',
            style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 40, fontWeight: FontWeight.w700, fontVariations: [FontVariation('wght', 700)], color: C.onAccent, decoration: TextDecoration.none)),
      );
}
