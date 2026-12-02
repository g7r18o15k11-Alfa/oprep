import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// खुलते ही: "OPrep" + "Powered by ALFA Academy" (निदेशक, 28 नवंबर 2026)
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: C.bg,
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _Logo(),
          SizedBox(height: 18),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: 'O', style: TextStyle(color: C.lime)),
              TextSpan(text: 'Prep', style: TextStyle(color: C.text)),
            ]),
            style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 52, fontWeight: FontWeight.w700, fontVariations: [FontVariation('wght', 700)], letterSpacing: -1.5, decoration: TextDecoration.none),
          ),
          SizedBox(height: 6),
          Text('Powered by ALFA Academy',
              style: TextStyle(fontFamily: 'Mukta', fontSize: 16, fontWeight: FontWeight.w600, color: C.muted, decoration: TextDecoration.none)),
          SizedBox(height: 40),
          SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: C.lime)),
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
        decoration: BoxDecoration(color: C.lime, borderRadius: BorderRadius.circular(26)),
        alignment: Alignment.center,
        child: const Text('OP',
            style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 40, fontWeight: FontWeight.w700, fontVariations: [FontVariation('wght', 700)], color: C.bg, decoration: TextDecoration.none)),
      );
}
