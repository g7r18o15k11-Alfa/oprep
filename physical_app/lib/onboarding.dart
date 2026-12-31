import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart' show PC;
import 'package:oprep_style/oprep_style.dart';

import 'app_state.dart';
import 'logo.dart';
import 'profile_form.dart';
import 'ui.dart';

/// पहली बार: एक ही पन्ना, फिर सीधे काम
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return Scaffold(
      backgroundColor: G.page,
      body: SafeArea(
        child: Align(
          alignment: const Alignment(0, -.6),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Wordmark(lang: st.lang, size: 25)),
                const SizedBox(width: 10),
                LangButtons(st: st),
              ]),
              const SizedBox(height: 6),
              Text(st.s('दौड़, कूद और गोले का रिकॉर्ड, हर परीक्षा के हिसाब से', 'Your running, jump and shot put record, exam by exam'),
                  style: tSmall.copyWith(fontSize: 14, color: PC.muted.pg)),
              ProfileForm(action: st.s('शुरू करें', 'Start'), onDone: () {}),
            ]),
          ),
        ),
      ),
    );
  }
}

/// हमेशा ठीक यही दो नाम: "हिंदी" और "English"
class LangButtons extends StatelessWidget {
  const LangButtons({super.key, required this.st});
  final AppState st;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (final (l, name) in const [('hi', 'हिंदी'), ('en', 'English')]) ...[
          if (l == 'en') const SizedBox(width: 2),
          Slab(key: ValueKey('lang_$l'), label: name, selected: st.lang == l, onTap: () => st.setLang(l), height: 32, fontSize: 13.5, expand: false),
        ],
      ]);
}
