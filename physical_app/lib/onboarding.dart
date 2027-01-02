import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';

import 'app_state.dart';
import 'language.dart';
import 'profile_form.dart';
import 'voice.dart';

/// पहली बार का रास्ता, एक बार: भाषा → किसकी तैयारी → मेरी जानकारी → अभी का हाल → फ्रेंडली या कोच → घर।
/// ऐप बीच में बंद हो तो वहीं से चलता है; पुराने संस्करण वाले को अपनी जानकारी भरी हुई मिलती है।
class StartFlow extends StatelessWidget {
  const StartFlow({super.key, required this.step});
  final String step;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context), s = PStrings(st.lang), p = st.physical;
    return switch (step) {
      'lang' => const LanguageScreen(),
      'path' => PathScreen(onExam: () => st.stepDone('path')),
      'details' => const DetailsScreen(first: true),
      'level' => LevelScreen(s: s, onDone: st.setLevel, actions: const [GuideSwitch('level')]),
      _ => TalkModeScreen(
          s: s,
          runner: petGenderOf(st.gender),
          actions: const [GuideSwitch('talk')],
          // आवाज़ के नमूने छूने पर सुनाई दें
          onHear: (mode, voice) => st.sound ? unawaited(Guide.instance.play('talk_${mode.name}_${voice.name}', st.lang)) : null,
          onDone: (mode, voice) {
            hush();
            p.setRunSettings(p.runSettings.copyWith(talk: mode, man: voice == PetGender.male));
            st.stepDone('talk');
          },
        ),
    };
  }
}
