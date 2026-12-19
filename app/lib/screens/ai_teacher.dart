// AI टीचर — अभी "जल्द खुलेगा" पन्ना (साइड पैनल से)। असली AI टीचर दूसरा thread बना रहा है;
// वह इसी AiTeacherScreen को बदल देगा (route का नाम वही रहे)।
// समीक्षा 06: रोबोट-चिह्न और बटन जैसी दिखती पर काम न करने वाली पंक्तियाँ हटीं — निदेशक का चुना असली चेहरा,
// एक ईमानदार पंक्ति, और एक असली बटन।
import 'package:material_ui/material_ui.dart';

import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/topic_picker.dart' show openStudyKind;

/// AI टीचर का असली चेहरा (assets/ai_teacher/)
const aiTeacherFace = 'assets/ai_teacher/avatar_128.png';

class AiTeacherScreen extends StatelessWidget {
  const AiTeacherScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Scaffold(
      key: const ValueKey('ai_teacher_screen'),
      backgroundColor: G.bg,
      appBar: AppBar(title: GameTitle(s.t('ai_soon_t'), size: 19)),
      body: Aurora(
        colors: const [G.special1, G.special2, C.ol],
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 28, 20, 28), children: [
          Center(
            child: Container(
              key: const ValueKey('ai_teacher_face'),
              width: 120,
              height: 120,
              padding: const EdgeInsets.all(3),
              decoration: ShapeDecoration(
                shape: const ChamferShape(cut: 18),
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [G.gold1, G.gold2]),
                shadows: GfxScope.lite(context) ? null : [BoxShadow(color: G.special2.withValues(alpha: .45), blurRadius: 22)],
              ),
              child: ClipPath(
                clipper: const ShapeBorderClipper(shape: ChamferShape(cut: 16)),
                child: Image.asset(aiTeacherFace, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Center(child: GoldTag(s.t('ai_soon'), key: const ValueKey('ai_soon'), size: 14, colors: const [G.special1, G.special2])),
          const SizedBox(height: 10),
          Text(s.t('ai_soon_s'), textAlign: TextAlign.center, style: ts(15.5, c: C.text, h: 1.4)),
          const SizedBox(height: 20),
          GameBtn(
            key: const ValueKey('ai_soon_mcq'),
            label: s.t('ai_soon_btn'),
            kind: GameBtnKind.gold,
            height: 44,
            onTap: () {
              Navigator.pop(context);
              openStudyKind(context, 2);
            },
          ),
        ]),
      ),
    );
  }
}
