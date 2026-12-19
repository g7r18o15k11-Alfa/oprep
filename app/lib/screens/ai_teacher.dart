// AI टीचर — अभी "जल्द आ रहा है" पन्ना (गेम-रूप चरण A, साइड पैनल से)। असली AI टीचर दूसरा thread बना रहा है;
// वह इसी AiTeacherScreen को बदल देगा (route का नाम वही रहे)।
import 'package:material_ui/material_ui.dart';

import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/topic_picker.dart' show openStudyKind;

class AiTeacherScreen extends StatelessWidget {
  const AiTeacherScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    Widget point(IconData icon, Color c, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: G.s1,
              border: Border(left: BorderSide(color: c, width: 3)),
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(8)),
            ),
            child: Row(children: [
              Icon(icon, size: 20, color: c),
              const SizedBox(width: 10),
              Expanded(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w700, h: 1.2))),
            ]),
          ),
        );
    return Scaffold(
      key: const ValueKey('ai_teacher_screen'),
      backgroundColor: G.bg,
      appBar: AppBar(title: GameTitle(s.t('ai_soon_t'), size: 19)),
      body: Aurora(
        colors: const [G.special1, G.special2, C.ol],
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 24, 20, 28), children: [
          Center(
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [G.special1, G.special2]),
                boxShadow: GfxScope.lite(context) ? null : [BoxShadow(color: G.special2.withValues(alpha: .5), blurRadius: 24)],
              ),
              child: const Icon(Icons.smart_toy_rounded, size: 52, color: Colors.white),
            ),
          ),
          const SizedBox(height: 16),
          Center(child: GoldTag(s.t('ai_soon'), key: const ValueKey('ai_soon'), size: 14, colors: const [G.special1, G.special2])),
          const SizedBox(height: 10),
          Text(s.t('ai_soon_s'), textAlign: TextAlign.center, style: ts(15, c: C.text, h: 1.4)),
          const SizedBox(height: 18),
          point(Icons.keyboard_voice_rounded, G.special2, s.t('ai_soon_p1')),
          point(Icons.photo_camera_rounded, G.cyan, s.t('ai_soon_p2')),
          point(Icons.replay_rounded, G.red, s.t('ai_soon_p3')),
          const SizedBox(height: 14),
          GameBtn(
            key: const ValueKey('ai_soon_mcq'),
            label: s.t('ai_soon_btn'),
            kind: GameBtnKind.gold,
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
