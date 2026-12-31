import '../core/coins.dart';
import 'progress.dart';

class MissionItem {
  MissionItem(this.id, this.progress, this.target, {this.optional = false});
  final String id; // रोज़: ca | ess | room | ol | quiz | paper · हफ़्ता: pyq | loot | wfix
  final int progress, target;
  final bool optional; // पूरे-मिशन बोनस में नहीं गिना जाता
  bool get done => progress >= target;
}

const essentialsDailyCards = 20;

/// इतने टॉपिक के नोट्स पूरे पढ़े (कहीं से भी) = स्टडी रूम वाला मिशन भी पूरा (पहले यह अलग मिशन था)
const roomNotes = 2;

/// आज के मिशन: केवल निदेशक के 6 काम, इसी क्रम में (28 दिसंबर 2026, 14:11): करंट अफ़ेयर्स → एसेंशियल किट → स्टडी नोट्स →
/// 50 वन-लाइनर्स → MCQ गेम → मॉक टेस्ट। इनके अलावा कुछ न जोड़ें। छहों हमेशा दिखते हैं और सब पूरे = बोनस; जिसकी सामग्री
/// इस फ़ोन में अभी खुली ही नहीं ([caReady]/[essentialsToday] null), वह बोनस नहीं रोकता।
List<MissionItem> buildMission(DateTime now, Progress p, {bool caReady = false, int? essentialsToday}) {
  final t = p.tasksToday;
  MissionItem one(String id, {bool optional = false, bool? done}) => MissionItem(id, (done ?? t.contains(id)) ? 1 : 0, 1, optional: optional);
  return [
    one('ca', optional: !caReady),
    MissionItem('ess', t.contains('ess') ? essentialsDailyCards : (essentialsToday ?? 0).clamp(0, essentialsDailyCards), essentialsDailyCards, optional: essentialsToday == null),
    one('room', done: t.contains('room') || p.notesToday >= roomNotes),
    MissionItem('ol', p.olToday.clamp(0, 50), 50),
    one('quiz'),
    one('paper'),
  ];
}

/// जो काम अभी पूरे हुए उनके सिक्के दें; सारे पूरे हों तो बोनस (दिन में एक बार)। Progress.markTask
/// एक काम को एक ही बार गिनता है।
void settleMission(List<MissionItem> items, Progress p) {
  for (final i in items) {
    if (i.done && const {'ol', 'ess', 'room'}.contains(i.id)) p.markTask(i.id);
  }
  final required = items.where((i) => !i.optional);
  if (required.every((i) => i.done)) p.markTask('mission_all', coins: CoinRules.missionAll);
}

/// पूरा असली पेपर न हो तो इतने PYQ एक बार में
const weekPyqTarget = 20;

/// "Coin Loot खेलो, रिकॉर्ड और शेयर करो": मैच खेला ([lootMatch]) + उस मैच वाला वीडियो शेयर किया ([lootShare])
const weekLootSteps = 2;
const lootMatch = 'match', lootShare = 'share';

/// इस हफ़्ते के काम (सोम से रवि, हर हफ़्ते नए): केवल निदेशक के 3, इसी क्रम में (28 दिसंबर 2026, 14:11): पिछले वर्षों का पेपर →
/// दोस्त के साथ Coin Loot → अपनी ग़लतियाँ। कोई खुली ग़लती न हो तो तीसरा काम इनाम नहीं रोकता।
/// [loot] = दोस्ती की सुविधा इस छात्र के लिए खुली है (18 से कम पर बंद)।
List<MissionItem> buildWeek(Progress p, {required bool loot, required bool hasMistakes}) {
  MissionItem of(String id, {int target = 1, bool optional = false}) => MissionItem(id, p.weekCount(id).clamp(0, target), target, optional: optional);
  return [
    of('pyq'),
    if (loot || p.weekCount('loot') > 0) of('loot', target: weekLootSteps),
    of('wfix', optional: !hasMistakes),
  ];
}

/// हफ़्ते के सारे दिखने वाले काम पूरे → बड़ा इनाम और हफ़्ते का बैज (हफ़्ते में एक बार)
void settleWeek(List<MissionItem> items, Progress p) {
  final need = items.where((i) => !i.optional);
  if (need.isEmpty || !need.every((i) => i.done)) return;
  if (p.weekCount('all') > 0) return;
  p.weeksWon++;
  p.markWeek('all', 'w', coins: CoinRules.weekAll);
}
