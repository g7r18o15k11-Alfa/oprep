import 'package:material_ui/material_ui.dart';

import '../screens/ai_teacher.dart' show AiTeacherScreen;
import '../screens/mind_map.dart' show MindMapScreen;
import '../screens/study_bot.dart' show StudyBotScreen;
import 'ai_teacher_button.dart' show AiPartBtn;

/// AI टीचर | Study Bot | माइंड मैप एक ही पतली पट्टी में (निदेशक, 27 दिसं): साइड पैनल और स्टडी एरिया, दोनों में यही।
/// [open] तय करता है कि पन्ना कैसे खुले (साइड पैनल पहले ख़ुद बंद होता है)।
class AiTrioStrip extends StatelessWidget {
  const AiTrioStrip({super.key, required this.id, required this.open});

  /// बटनों की key का आगे का हिस्सा ('dr' = साइड पैनल, 'study' = स्टडी एरिया)
  final String id;
  final void Function(Widget screen) open;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: AiPartBtn.teacher(key: ValueKey('${id}_ai_teacher'), onTap: () => open(const AiTeacherScreen()))),
        const SizedBox(width: 4),
        Expanded(child: AiPartBtn.bot(key: ValueKey('${id}_studybot'), onTap: () => open(const StudyBotScreen()))),
        const SizedBox(width: 4),
        Expanded(child: AiPartBtn.map(key: ValueKey('${id}_mindmap'), onTap: () => open(const MindMapScreen()))),
      ]);
}
