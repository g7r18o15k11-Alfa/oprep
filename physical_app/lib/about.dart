import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart' show PC;
import 'package:oprep_style/oprep_style.dart';

import 'app_state.dart';
import 'ui.dart';
import 'version.dart';

/// (चिह्न, हिंदी, English): केवल वही जो ऐप सच में करता है
const features = [
  (Icons.directions_run_rounded, 'GPS रनिंग घड़ी: दूरी, समय और रास्ता; स्क्रीन बंद हो तब भी चलती है', 'GPS running watch: distance, time and route, even with the screen off'),
  (Icons.record_voice_over_rounded, 'दौड़ते समय बोलने वाला कोच, आपके चुने लक्ष्य के हिसाब से', 'A coach that speaks while you run, set to your target'),
  (Icons.fact_check_rounded, 'दौड़, ऊँची कूद, लंबी कूद और गोला: परीक्षा के मानक से तुरंत अंक', 'Run, high jump, long jump and shot put scored at once by your exam’s standards'),
  (Icons.show_chart_rounded, 'हर स्पर्धा का ग्राफ़, रिकॉर्ड और अगला लक्ष्य', 'A graph, records and the next goal for every event'),
  (Icons.photo_library_rounded, 'कूद और गोले की फ़ोटो डायरी, पहले और अब की तुलना', 'A photo diary for jumps and throws, before and now'),
  (Icons.ios_share_rounded, 'प्रगति रिपोर्ट चित्र या PDF में शेयर', 'Share your progress report as a picture or PDF'),
  (Icons.monitor_weight_rounded, 'BMI, वज़न, लंबाई के मानक और अभ्यास के सुझाव', 'BMI, weight, height standards and workout tips'),
  (Icons.lock_rounded, 'सारा डेटा इसी फ़ोन में; ऐप बिना इंटरनेट और बिना login चलता है', 'All data stays on this phone; no internet and no login needed'),
];

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return AppPage(
      title: st.s('ऐप के बारे में', 'About the app'),
      child: ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 20), children: [
        OpCard(
          edge: G.gold2,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Fit(st.s('ALFA फ़िज़िकल', 'ALFA Physical'), style: tTitle.copyWith(fontSize: 21, color: Plain.title(G.gold1)))),
              const SizedBox(width: 8),
              OpTag('v$kAppVersion', fg: G.gold1, size: 13),
            ]),
            const SizedBox(height: 2),
            Text(st.s('भर्ती परीक्षाओं के फ़िज़िकल टेस्ट की तैयारी का रिकॉर्ड, हर परीक्षा के अपने मानक से।', 'A practice record for the physical tests of recruitment exams, by each exam’s own standards.'),
                style: tBody.copyWith(fontWeight: FontWeight.w400)),
          ]),
        ),
        const SizedBox(height: 8),
        OpCard(
          pad: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(st.s('क्या-क्या है', 'What it does'), style: tBody.copyWith(fontWeight: FontWeight.w800, color: Plain.title(G.gold1))),
            for (final (icon, hi, en) in features)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(icon, size: 19, color: G.gold2),
                  const SizedBox(width: 9),
                  Expanded(child: Text(st.s(hi, en), style: tBody.copyWith(fontSize: 14, height: 1.3))),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        OpCard(
          color: PC.yellowBg,
          pad: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Text(st.s('अंक अभ्यास का अनुमान हैं, सरकारी नतीजा नहीं', 'Marks are practice estimates, not an official result'), style: tBody.copyWith(fontSize: 14, color: PC.yellowText)),
        ),
        const SizedBox(height: 14),
        Center(child: Text('ALFA ACADEMY', style: tTitle.copyWith(letterSpacing: 1.5, color: Plain.title(G.gold1.pg)))),
        Center(child: Text('alfaacademy.in', style: tSmall.copyWith(fontSize: 14, color: PC.muted.pg))),
      ]),
    );
  }
}
