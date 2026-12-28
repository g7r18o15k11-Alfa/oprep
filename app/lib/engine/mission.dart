import '../core/coins.dart';
import 'progress.dart';

class MissionItem {
  MissionItem(this.id, this.progress, this.target, {this.optional = false});
  final String id; // रोज़: news | ca | fix | ess | room | ol | quiz | paper · हफ़्ता: pyq | mock | loot | wtest | rec | wfix | pet
  final int progress, target;
  final bool optional; // पूरे-मिशन बोनस में नहीं गिना जाता
  bool get done => progress >= target;
}

const essentialsDailyCards = 20;

/// इतने टॉपिक के नोट्स पूरे पढ़े (कहीं से भी) = स्टडी रूम वाला मिशन भी पूरा (पहले यह अलग मिशन था)
const roomNotes = 2;

/// आज के मिशन, निदेशक के क्रम में (27 दिसंबर 2026): आज का समाचार → करंट अफ़ेयर्स → अपनी ग़लतियाँ → फ़्लैश कार्ड →
/// स्टडी नोट्स (स्टडी रूम) → वन-लाइनर → MCQ → पूरा पेपर। यही 8, और कुछ नहीं (28 दिसं); PET टेस्ट [buildWeek] में। जो आज लागू नहीं
/// (समाचार नहीं आया, कोई ग़लती नहीं) वह सूची में आता ही नहीं, इसलिए गिनती और बोनस दिखने वाले मिशनों पर ही चलते हैं।
/// पूरा पेपर बोनस है: न करने पर भी दिन पूरा। साप्ताहिक टेस्ट अब [buildWeek] में।
List<MissionItem> buildMission(DateTime now, Progress p,
    {bool newsToday = false, bool caToday = false, bool hasMistakes = false, int? essentialsToday, bool essOptional = false}) {
  final t = p.tasksToday;
  MissionItem one(String id, {bool optional = false, bool? done}) => MissionItem(id, (done ?? t.contains(id)) ? 1 : 0, 1, optional: optional);
  return [
    if (newsToday) one('news'),
    if (caToday) one('ca'),
    if (hasMistakes || t.contains('fix')) one('fix'),
    if (essentialsToday != null) MissionItem('ess', essentialsToday.clamp(0, essentialsDailyCards), essentialsDailyCards, optional: essOptional),
    one('room', done: t.contains('room') || p.notesToday >= roomNotes),
    MissionItem('ol', p.olToday.clamp(0, 50), 50),
    one('quiz'),
    one('paper', optional: true),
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

/// हफ़्ते के काम में कितने मॉक (किसी भी परीक्षा के)
const weekMockTarget = 2;

/// पूरा असली पेपर न हो तो इतने PYQ एक बार में
const weekPyqTarget = 20;

/// इस हफ़्ते के काम (सोम से रवि, हर हफ़्ते नए; निदेशक, 27 दिसंबर 2026)। नया काम = यहाँ एक पंक्ति + today_tasks में उसका बटन।
/// एक टेस्ट दो जगह नहीं गिना जाता: असली पुराना पेपर केवल 'pyq', बना हुआ मॉक केवल 'mock' (test_runner.dart)।
List<MissionItem> buildWeek(Progress p, {required bool loot, required bool hasMistakes, bool pet = false}) {
  MissionItem of(String id, [int target = 1]) => MissionItem(id, p.weekCount(id).clamp(0, target), target);
  return [
    // क्रम निदेशक का (27 दिसं 2026): ग़लतियाँ → साप्ताहिक टेस्ट → Coin Loot → 2 मॉक → रिकॉर्ड → बाकी
    // हफ़्ता पूरा हो चुका हो तो नई ग़लती उसे दोबारा अधूरा न दिखाए
    if (p.weekCount('wfix') > 0 || (hasMistakes && p.weekCount('all') == 0)) of('wfix'),
    of('wtest'),
    if (loot || p.weekCount('loot') > 0) of('loot'),
    of('mock', weekMockTarget),
    of('rec'),
    of('pyq'),
    // फ़िज़िकल वाली परीक्षा: हफ़्ते में एक PET टेस्ट, किसी भी दिन (28 दिसं; पहले सोमवार की रोज़ वाली सूची में था)
    if (p.weekCount('pet') > 0 || (pet && p.weekCount('all') == 0)) of('pet'),
  ];
}

/// हफ़्ते के सारे दिखने वाले काम पूरे → बड़ा इनाम और हफ़्ते का बैज (हफ़्ते में एक बार)
void settleWeek(List<MissionItem> items, Progress p) {
  if (items.isEmpty || !items.every((i) => i.done)) return;
  if (p.weekCount('all') > 0) return;
  p.weeksWon++;
  p.markWeek('all', 'w', coins: CoinRules.weekAll);
}
