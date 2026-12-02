// v0.3.7 (निदेशक): "कितने प्रश्न करने हैं?" — एक ही widget हर जगह।
// असली widget oprep_arcade में है (खेल का शुरू-पन्ना भी वही दिखाता है — हर MCQ-अभ्यास वहीं से शुरू होता है);
// ऐप में भी (रिकॉर्डिंग की शीट) यही इस्तेमाल होता है, ताकि रूप और नियम (1…उपलब्ध, पहले से 10) एक जैसे रहें।
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ArcadeStrings, CountStepper, defaultQuestionCount;

import 'common.dart';

export 'package:oprep_arcade/oprep_arcade.dart' show CountStepper, defaultQuestionCount;

/// ऐप की भाषा में बना-बनाया stepper ("कितने प्रश्न करने हैं?" · − [10] + · "उपलब्ध: N")
class QuestionCountStepper extends StatelessWidget {
  const QuestionCountStepper({super.key, required this.value, required this.max, required this.onChanged, this.showTitle = true});
  final int value, max;
  final ValueChanged<int> onChanged;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final a = ArcadeStrings(AppScope.of(context).lang);
    return CountStepper(
      value: value.clamp(max < 1 ? 0 : 1, max < 1 ? 0 : max),
      max: max,
      onChanged: onChanged,
      title: a.t('cnt.title'),
      showTitle: showTitle,
      availableLabel: a.f('cnt.avail', {'n': max}),
      hint: a.t('cnt.hint'),
      decrementLabel: a.t('cnt.less'),
      incrementLabel: a.t('cnt.more'),
      accent: C.gold,
    );
  }
}

/// पहले से चुनी गिनती (10, या कम उपलब्ध हों तो उतने)
int startCount(int available) => defaultQuestionCount(available);
