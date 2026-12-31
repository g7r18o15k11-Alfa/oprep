import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_style/oprep_style.dart';

import 'app_state.dart';
import 'voice.dart';

/// सबसे पहला पन्ना, एक ही काम: भाषा। छूते ही आगे।
class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return Scaffold(
      backgroundColor: G.page,
      body: PageBack(
        stadium: true,
        child: SafeArea(
          child: Stack(children: [
            const Positioned(right: 10, top: 8, child: GuideSwitch('welcome')),
            LayoutBuilder(
              builder: (context, b) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: b.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 60, 20, 24),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const BigTitle(),
                      SizedBox(height: b.maxHeight > 700 ? 64 : 30),
                      const GoldHead('अपनी भाषा चुनिए  |  Choose your language', size: 19),
                      const SizedBox(height: 14),
                      _LangCard(id: 'hi', letter: 'अ', name: 'हिंदी', colors: const [Color(0xFFFFB347), Color(0xFFE0590A), Color(0xFF8A2C00)], onTap: () => st.chooseLang('hi')),
                      const SizedBox(height: 14),
                      _LangCard(id: 'en', letter: 'A', name: 'English', colors: const [Color(0xFF6F92FF), Color(0xFF2647C8), Color(0xFF12226B)], onTap: () => st.chooseLang('en')),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// ऐप का नाम, बड़े सुनहरे अक्षरों में
class BigTitle extends StatelessWidget {
  const BigTitle({super.key});
  static const _gold = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF7CF), Color(0xFFFFD34D), Color(0xFFE08A00), Color(0xFFFFE27A)], stops: [0, .42, .6, 1]);
  static const _shadow = [Shadow(color: Color(0xE6000000), offset: Offset(0, 5), blurRadius: 3), Shadow(color: Color(0x99FF9900), blurRadius: 26)];
  @override
  Widget build(BuildContext context) {
    Widget gold(String t, double size, {String family = 'Mukta', double space = 0}) => Stack(alignment: Alignment.center, children: [
          Text(t, style: TextStyle(fontFamily: family, fontSize: size, fontWeight: FontWeight.w800, fontVariations: const [FontVariation('wght', 700)], letterSpacing: space, height: 1.12, color: const Color(0xFF5A2E00), shadows: _shadow)),
          if (!Plain.on)
            ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: _gold.createShader,
              child: Text(t, style: TextStyle(fontFamily: family, fontSize: size, fontWeight: FontWeight.w800, fontVariations: const [FontVariation('wght', 700)], letterSpacing: space, height: 1.12, color: const Color(0xFFFFFFFF))),
            ),
        ]);
    return Semantics(
      header: true,
      label: 'ALFA PET कोच',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          gold('ALFA', 34, family: 'SpaceGrotesk', space: 14),
          gold('PET कोच', 68),
          const Text('Run. Score. Uniform.', style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 2, color: Duo(0xFFEAF0FF, 0xFF2B2410, 0xFF17222E))),
        ]),
      ),
    );
  }
}

class _LangCard extends StatelessWidget {
  const _LangCard({required this.id, required this.letter, required this.name, required this.colors, required this.onTap});
  final String id, letter, name;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const shape = SlantBorder(slant: 14, side: BorderSide(color: Color(0xFFFFE9A8), width: 2));
    return Semantics(
      button: true,
      label: name,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        key: ValueKey('lang_$id'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 84,
          decoration: ShapeDecoration(
            shape: shape,
            gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
            shadows: const [OpGlow(color: Color(0xB3000000), offset: Offset(0, 7), blurRadius: 4)],
          ),
          child: CustomPaint(
            foregroundPainter: const Emboss(shape, depth: 5, light: .55, gloss: .2),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26),
              child: Row(children: [
                Text(letter, style: const TextStyle(fontFamily: 'Mukta', fontSize: 46, fontWeight: FontWeight.w800, height: 1.2, color: Color(0xFFFFFFFF), shadows: [Shadow(color: Color(0x99000000), offset: Offset(0, 3), blurRadius: 2)])),
                const SizedBox(width: 22),
                Expanded(
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(name, style: const TextStyle(fontFamily: 'Mukta', fontSize: 32, fontWeight: FontWeight.w800, height: 1.2, color: Color(0xFFFFFFFF), shadows: [Shadow(color: Color(0x99000000), offset: Offset(0, 3), blurRadius: 2)])))),
                const Icon(Icons.arrow_forward_rounded, size: 34, color: Color(0xFFFFFFFF)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
