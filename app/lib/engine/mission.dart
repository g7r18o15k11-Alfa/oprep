import '../core/coins.dart';
import 'progress.dart';
import 'schedule.dart';

class MissionItem {
  MissionItem(this.id, this.progress, this.target, {this.optional = false});
  final String id; // notes | ol | quiz | paper | room | arcade | ca | ess | pet
  final int progress, target;
  final bool optional; // पूरे-मिशन बोनस में नहीं गिना जाता
  bool get done => progress >= target;
}

/// आज का मिशन (निदेशक के फ़ैसले): रोज़ कम-से-कम 2 नोट्स · 50 वन-लाइनर · 40–50 प्रश्न मिक्स क्विज़ ·
/// परीक्षा का पूरा पेपर (उलटी गिनती) · स्टडी रूम · PET दिवस (सोमवार) पर फ़िज़िकल।
/// [essentialsToday] — शुरुआत-स्तर के छात्र के आज दोहराए Essential कार्ड (null = यह सुझाव नहीं)
const essentialsDailyCards = 20;

/// [caToday] — करंट अफ़ेयर्स का अंक मौजूद हो तो "आज के करंट अफ़ेयर्स पढ़ें" (निदेशक, 1 दिसंबर 2026: ज़रूरी काम,
/// पूरे-मिशन बोनस में गिना; पूरा = 10 समाचार-कार्ड या CA-क्विज़ — current_affairs.dart / test_runner.dart)
List<MissionItem> buildMission(DateTime now, Progress p, {required bool petExam, required bool physicalReady, int? essentialsToday, bool caToday = false}) {
  final t = p.tasksToday;
  return [
    MissionItem('notes', p.notesToday.clamp(0, 2), 2),
    MissionItem('ol', p.olToday.clamp(0, 50), 50),
    MissionItem('quiz', t.contains('quiz') ? 1 : 0, 1),
    MissionItem('paper', t.contains('paper') ? 1 : 0, 1),
    MissionItem('room', t.contains('room') ? 1 : 0, 1),
    MissionItem('arcade', t.contains('arcade') ? 1 : 0, 1), // आज एक सीखने वाला खेल (OP आर्केड, मुफ़्त)
    if (caToday) MissionItem('ca', t.contains('ca') ? 1 : 0, 1),
    if (essentialsToday != null) MissionItem('ess', essentialsToday.clamp(0, essentialsDailyCards), essentialsDailyCards, optional: true),
    if (petExam && Schedule.isPetDay(now)) MissionItem('pet', t.contains('pet') ? 1 : 0, 1, optional: !physicalReady),
  ];
}

/// जो काम अभी पूरे हुए उनके सिक्के दें; सारे पूरे हों तो बोनस (दिन में एक बार)। Progress.markTask
/// एक काम को एक ही बार गिनता है।
void settleMission(List<MissionItem> items, Progress p) {
  for (final i in items) {
    if (i.done && (i.id == 'notes' || i.id == 'ol')) p.markTask(i.id);
  }
  final required = items.where((i) => !i.optional);
  if (required.every((i) => i.done)) p.markTask('mission_all', coins: CoinRules.missionAll);
}
