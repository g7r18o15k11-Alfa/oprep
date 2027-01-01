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
                      if (b.maxHeight > 700) const SizedBox(height: 70),
                      const BigTitle(),
                      SizedBox(height: b.maxHeight > 700 ? 56 : 30),
                      const GoldHead('अपनी भाषा चुनिए  |  Choose your language', size: 20),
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
          Text(t, style: TextStyle(fontFamily: family, fontSize: size, fontWeight: FontWeight.w800, fontVariations: const [FontVariation('wght', 700)], letterSpacing: space, height: 1.12, color: Plain.on ? const Color(0xFF1457B8) : const Color(0xFF5A2E00), shadows: Plain.on ? null : _shadow)),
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
        ]),
      ),
    );
  }
}

class _LangCard extends StatelessWidget {
  const _LangCard({required this.id, this.letter, this.icon, this.sub, required this.name, required this.colors, required this.onTap});
  final String id, name;
  final String? letter, sub;
  final IconData? icon;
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
                if (icon != null) Icon(icon, size: 46, color: const Color(0xFFFFFFFF), shadows: const [Shadow(color: Color(0x99000000), offset: Offset(0, 3), blurRadius: 2)]),
                if (letter != null) Text(letter!, style: const TextStyle(fontFamily: 'Mukta', fontSize: 46, fontWeight: FontWeight.w800, height: 1.2, color: Color(0xFFFFFFFF), shadows: [Shadow(color: Color(0x99000000), offset: Offset(0, 3), blurRadius: 2)])),
                const SizedBox(width: 22),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(name,
                            style: TextStyle(
                                fontFamily: 'Mukta', fontSize: sub == null ? 32 : 25, fontWeight: FontWeight.w800, height: 1.2, color: const Color(0xFFFFFFFF), shadows: const [Shadow(color: Color(0x99000000), offset: Offset(0, 3), blurRadius: 2)]))),
                    if (sub != null) FittedBox(fit: BoxFit.scaleDown, child: Text(sub!, style: const TextStyle(fontFamily: 'Mukta', fontSize: 16, fontWeight: FontWeight.w600, height: 1.25, color: Color(0xFFFFFFFF)))),
                  ]),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_rounded, size: 34, color: Color(0xFFFFFFFF)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// दूसरा पन्ना: किसलिए दौड़ रहे हैं। "रनिंग" वाला रास्ता अगले संस्करण में इसी जगह जुड़ेगा।
class PathScreen extends StatelessWidget {
  const PathScreen({super.key, required this.onExam, this.onRunner});
  final VoidCallback onExam;
  final VoidCallback? onRunner;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return Scaffold(
      backgroundColor: G.page,
      body: PageBack(
        stadium: true,
        child: SafeArea(
          child: Stack(children: [
            const Positioned(right: 10, top: 8, child: GuideSwitch('path')),
            LayoutBuilder(
              builder: (context, b) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: b.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 60, 20, 24),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      GoldHead(st.s('किसकी तैयारी है?', 'What are you training for?'), size: 28),
                      const SizedBox(height: 22),
                      _LangCard(
                          id: 'exam',
                          icon: Icons.local_police_rounded,
                          name: st.s('भर्ती परीक्षा', 'Recruitment exam'),
                          sub: st.s('सिपाही, दरोगा, SSC GD, होमगार्ड', 'Constable, SI, SSC GD, Home Guard'),
                          colors: const [Color(0xFF6F92FF), Color(0xFF2647C8), Color(0xFF12226B)],
                          onTap: onExam),
                      const SizedBox(height: 16),
                      _LangCard(
                          id: 'runner',
                          icon: Icons.directions_run_rounded,
                          name: st.s('रनिंग', 'Running'),
                          sub: onRunner == null ? st.s('जल्द आ रहा है', 'Coming soon') : st.s('100 मी. से मैराथन तक', '100 m to marathon'),
                          colors: onRunner == null ? const [Color(0xFF5B6B63), Color(0xFF34423A), Color(0xFF18211C)] : const [Color(0xFF4FD68A), Color(0xFF168A48), Color(0xFF08401F)],
                          onTap: onRunner ?? () {}),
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
