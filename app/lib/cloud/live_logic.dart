// v0.3.6 दोस्तों के साथ लाइव मैच — शुद्ध हिसाब (नेटवर्क नहीं, टेस्ट आसान)। पुराना 48 घंटे वाला "बाद में खेलें"
// (challenges/) पूरी तरह हटा; अब सिर्फ़ आमने-सामने, एक ही पल में।
//
// duel/{a}_{b}: a = भेजने वाला (सब कुछ वही चुनता है: खेल, विषय/टॉपिक, 10/20/30 प्रश्न), b = दोस्त (बस स्वीकार/मना)।
// स्थितियाँ: invite (2 मिनट) → accepted → live (startAt = सर्वर-समय + 4 s) → done;  या declined / cancelled / expired।
//
// समय-सारिणी (हर फ़ोन यही हिसाब करता है, सिर्फ़ साझा सर्वर-डेटा से — इसलिए दोनों एक ही पल पर रहते हैं):
//   Q0 = startAt।  प्रश्न i:  Qi से 20 s (समय-सीमा Di = Qi + 20 s)।
//   उत्तर गिना जाए अगर उसका सर्वर-समय Qi − 0.3 s … Di + 1.5 s के बीच हो (नेटवर्क की छूट)।
//   Ei = दोनों के गिने उत्तर हों तो दोनों में बाद वाले का सर्वर-समय; नहीं तो Di + 1.5 s।
//   Q(i+1) = Ei + 2.5 s   (2 s सही उत्तर दिखाना + 0.5 s मिलान की छूट)।   मैच का अंत = E(n−1) + 2.5 s।
// कोई फ़ोन अपनी तरफ़ से आगे नहीं जा सकता: अगला प्रश्न सिर्फ़ दोनों के उत्तरों के सर्वर-समय (या समय-सीमा) से बनता है।
// अंक: हर सही +10, जल्दी पर +0…5 (20 s में जितना जल्दी)। ग़लत/बिना उत्तर = 0। सिर्फ़ खेल के अंक — मॉक/टेस्ट कभी नहीं।
import 'dart:math';

/// न्योता कितनी देर खुला
const liveInviteMs = 120000;

/// हर प्रश्न का लाइव समय
const liveQuestionMs = 20000;

/// सही उत्तर दिखाना
const liveRevealMs = 2000;

/// दोनों फ़ोन तक आख़िरी उत्तर पहुँचने की छूट (दिखाने के बाद अगले प्रश्न से पहले)
const liveSyncBufferMs = 500;
const liveGapMs = liveRevealMs + liveSyncBufferMs;

/// समय-सीमा के बाद भी इतनी देर तक पहुँचा उत्तर गिना जाता है (फ़ोन ने समय के अंदर दबाया, नेटवर्क धीमा)
const liveLateGraceMs = 1500;

/// प्रश्न दिखने से ज़रा पहले का उत्तर (घड़ी-मिलान की छोटी ग़लती)
const liveEarlyTolMs = 300;

/// दोनों आ गए → इतनी देर बाद पहला प्रश्न (3-2-1 इसी में)
const liveStartLeadMs = 4000;

/// कोई इतनी देर से ग़ायब = दूसरा जीतता है
const liveGoneMs = 15000;

/// "मैं हूँ" हर 4 s
const liveHeartbeatMs = 4000;

/// Cloud Function शुरुआत न लिखे (अभी deploy नहीं) तो इतनी देर बाद फ़ोन ख़ुद (नियम सर्वर-समय +2…8 s जाँचते हैं)
const liveStartFallbackB = 3500;
const liveStartFallbackA = 5500;

/// प्रश्नों की गिनती (भेजने वाला चुनता है)
const liveCounts = [10, 20, 30];

/// जीत का बोनस (बचे सिक्कों में; लेवल/रैंक/लीडरबोर्ड में नहीं) · दिन में अधिकतम
const liveWinCoins = 10;
const liveWinsPerDay = 3;

enum LiveKind { mcq, math, grammar }

LiveKind liveKindFrom(String s) => LiveKind.values.firstWhere((k) => k.name == s, orElse: () => LiveKind.mcq);

/// गणित/व्याकरण का एक item (doc में जमा; बाद में नहीं बदलता)
class LiveItem {
  const LiveItem({required this.prompt, required this.options, required this.answer, this.explanation, this.subject = 'math'});
  final String prompt;
  final List<String> options;
  final int answer;
  final String? explanation, subject;
  Map<String, Object?> toJson() => {'p': prompt, 'o': options, 'a': answer, if (explanation != null) 'x': explanation, if (subject != null) 's': subject};
  static LiveItem? fromJson(Object? j) {
    if (j is! Map) return null;
    final o = [for (final x in (j['o'] as List? ?? const [])) '$x'];
    final a = (j['a'] as num?)?.toInt() ?? -1;
    if (o.length < 2 || a < 0 || a >= o.length) return null;
    return LiveItem(prompt: '${j['p'] ?? ''}', options: o, answer: a, explanation: j['x'] as String?, subject: j['s'] as String?);
  }
}

int? _ms(Object? v) => v is DateTime ? v.millisecondsSinceEpoch : (v is num ? v.toInt() : null);

/// duel/{id}
class LiveMatch {
  const LiveMatch({
    required this.id,
    required this.a,
    required this.b,
    required this.an,
    required this.bn,
    required this.kind,
    required this.title,
    required this.seed,
    required this.n,
    this.sub = '',
    this.exam = '',
    this.ref = '',
    this.att = '',
    this.ids = const [],
    this.items = const [],
    this.state = 'invite',
    this.at,
    this.acceptedAt,
    this.startAt,
    this.endAt,
    this.why,
    this.gone,
  });
  final String id, a, b, an, bn, title, sub, exam, ref, att, state;
  final LiveKind kind;
  final int seed, n;
  final List<String> ids;
  final List<LiveItem> items;

  /// सर्वर-समय (ms)
  final int? at, acceptedAt, startAt, endAt;
  final String? why, gone;

  String get attempt => att.isEmpty ? 'lv-$seed' : att;
  bool get started => startAt != null;
  bool get isDone => state == 'done';
  bool get closed => const {'done', 'declined', 'cancelled', 'expired'}.contains(state);
  String other(String me) => me == a ? b : a;
  String otherName(String me) => me == a ? bn : an;

  /// न्योता अभी खुला (2 मिनट के अंदर)?
  bool inviteOpenAt(int serverNow) => state == 'invite' && at != null && serverNow < at! + liveInviteMs;

  /// न्योते के बचे ms (0 = समय पूरा)
  int inviteLeft(int serverNow) => at == null ? liveInviteMs : max(0, at! + liveInviteMs - serverNow);

  /// प्रश्नों की ids (MCQ: `विषय|प्रश्न-id` से प्रश्न-id; items: `lv:seed:i`)
  List<String> get setIds => kind == LiveKind.mcq ? [for (final x in ids) qidOf(x)] : [for (var i = 0; i < items.length; i++) 'lv:$seed:$i'];

  Map<String, Object?> toInviteJson() => {
        'a': a,
        'b': b,
        'an': an,
        'bn': bn,
        'kind': kind.name,
        'title': title,
        if (sub.isNotEmpty) 'sub': sub,
        'exam': exam,
        'ref': ref,
        'att': attempt,
        'seed': seed,
        'n': n,
        if (kind == LiveKind.mcq) 'ids': ids else 'items': [for (final i in items) i.toJson()],
        'state': 'invite',
      };

  static LiveMatch from(String id, Map<String, dynamic> d) => LiveMatch(
        id: id,
        a: '${d['a'] ?? ''}',
        b: '${d['b'] ?? ''}',
        an: '${d['an'] ?? ''}',
        bn: '${d['bn'] ?? ''}',
        kind: liveKindFrom('${d['kind'] ?? 'mcq'}'),
        title: '${d['title'] ?? ''}',
        sub: '${d['sub'] ?? ''}',
        exam: '${d['exam'] ?? ''}',
        ref: '${d['ref'] ?? ''}',
        att: '${d['att'] ?? ''}',
        seed: (d['seed'] as num? ?? 0).toInt(),
        n: (d['n'] as num? ?? 0).toInt(),
        ids: [for (final x in (d['ids'] as List? ?? const [])) '$x'],
        items: [for (final x in (d['items'] as List? ?? const [])) ?LiveItem.fromJson(x)],
        state: '${d['state'] ?? 'invite'}',
        at: _ms(d['at']),
        acceptedAt: _ms(d['acceptedAt']),
        startAt: _ms(d['startAt']),
        endAt: _ms(d['endAt']),
        why: d['why'] as String?,
        gone: d['gone'] as String?,
      );
}

/// MCQ की जमा id `विषय|प्रश्न-id` → प्रश्न-id
String qidOf(String stored) {
  final i = stored.indexOf('|');
  return i < 0 ? stored : stored.substring(i + 1);
}

/// MCQ की जमा id → विषय (null = विषय नहीं लिखा)
String? subjectOf(String stored) {
  final i = stored.indexOf('|');
  return i < 0 ? null : stored.substring(0, i);
}

/// seed से प्रश्न चुनना (MCQ): ids को क्रम में लगाकर उसी seed से फेंटें, पहले [n]
List<String> pickIds(List<String> all, int seed, int n) {
  final sorted = [...{...all}]..sort();
  sorted.shuffle(Random(seed));
  return sorted.take(n).toList();
}

/// नया seed (int, 31 bit — नियम int माँगते हैं)
int newLiveSeed(Random r) => r.nextInt(1 << 31);

/// doc-id: एक दिशा में एक ही मैच (spam नहीं)
String liveId(String a, String b) => '${a}_$b';

/// उत्तर-doc की id (seed से — पिछले मैच के उत्तर कभी नहीं मिलते)
String liveAnswerId(int seed, int i, String uid) => '${seed}_${i}_$uid';

/// एक उत्तर (duel/{id}/ans/{seed}_{i}_{uid}); [at] = सर्वर-समय
class LiveAnswer {
  const LiveAnswer({required this.uid, required this.i, required this.c, required this.at});
  final String uid;
  final int i, c, at;
  static LiveAnswer? from(Map<String, dynamic> d, {int? seed}) {
    final at = _ms(d['at']);
    if (at == null) return null; // सर्वर-समय अभी नहीं आया (लिखा जा रहा)
    if (seed != null && (d['g'] as num?)?.toInt() != seed) return null;
    return LiveAnswer(uid: '${d['uid']}', i: (d['i'] as num? ?? -1).toInt(), c: (d['c'] as num? ?? -1).toInt(), at: at);
  }
}

// ================================================================ समय-सारिणी

class LiveSlot {
  const LiveSlot({required this.i, required this.start, required this.deadline, required this.end, required this.next, required this.closedEarly, this.a, this.b});
  final int i;

  /// प्रश्न दिखने का सर्वर-समय
  final int start;

  /// 20 s की सीमा
  final int deadline;

  /// उत्तर-दौर का अंत (दोनों के उत्तर हों तो बाद वाला; नहीं तो सीमा + छूट)
  final int end;

  /// अगला प्रश्न (या अंतिम: मैच का अंत)
  final int next;

  /// दोनों ने समय से पहले उत्तर दे दिया
  final bool closedEarly;

  /// गिने गए उत्तर
  final LiveAnswer? a, b;

  /// उत्तर देना कब तक खुला (इसके बाद सही उत्तर दिखता है)
  int get lockAt => min(deadline, end);
  LiveAnswer? of(String uid, String ua) => uid == ua ? a : b;
}

/// हर खिलाड़ी का हर प्रश्न पर पहला गिना जाने लायक उत्तर
LiveAnswer? _counted(Iterable<LiveAnswer> answers, String uid, int i, int start, int deadline) {
  LiveAnswer? best;
  for (final x in answers) {
    if (x.uid != uid || x.i != i) continue;
    if (x.at < start - liveEarlyTolMs || x.at > deadline + liveLateGraceMs) continue;
    if (best == null || x.at < best.at) best = x;
  }
  return best;
}

/// पूरी सारिणी — सिर्फ़ startAt और उत्तरों से (दोनों फ़ोन पर एक जैसी)
List<LiveSlot> liveSchedule({required int startAt, required int n, required String a, required String b, required Iterable<LiveAnswer> answers}) {
  final out = <LiveSlot>[];
  var q = startAt;
  for (var i = 0; i < n; i++) {
    final dl = q + liveQuestionMs;
    final xa = _counted(answers, a, i, q, dl);
    final xb = _counted(answers, b, i, q, dl);
    final both = xa != null && xb != null;
    final end = both ? max(q, max(xa.at, xb.at)) : dl + liveLateGraceMs;
    final next = end + liveGapMs;
    out.add(LiveSlot(i: i, start: q, deadline: dl, end: end, next: next, closedEarly: both && end <= dl, a: xa, b: xb));
    q = next;
  }
  return out;
}

/// मैच कब ख़त्म (सर्वर-समय)
int liveMatchEnd(List<LiveSlot> s, int startAt) => s.isEmpty ? startAt : s.last.next;

// ================================================================ अभी क्या दिखे

enum LivePhase {
  /// दोस्त का इंतज़ार / शुरुआत का समय अभी तय नहीं
  room,

  /// 3-2-1
  countdown,

  /// प्रश्न खुला
  question,

  /// सही उत्तर दिख रहा
  reveal,

  /// मैच पूरा
  done,
}

class LiveMoment {
  const LiveMoment(this.phase, {this.i = -1, this.slot, this.left = 0, this.until});
  final LivePhase phase;

  /// प्रश्न-क्रमांक (question/reveal)
  final int i;
  final LiveSlot? slot;

  /// इस दौर के बचे ms (countdown: पहले प्रश्न तक; question: समय-सीमा तक)
  final int left;

  /// अगला बदलाव (सर्वर-समय) — इसी पल पर फ़ोन फिर से देखता है
  final int? until;
}

/// [serverNow] पर क्या दिखे — शुद्ध
LiveMoment liveMomentAt(int? startAt, List<LiveSlot> s, int serverNow) {
  if (startAt == null) return const LiveMoment(LivePhase.room);
  if (serverNow < startAt) return LiveMoment(LivePhase.countdown, left: startAt - serverNow, until: startAt);
  for (final x in s) {
    if (serverNow < x.start) return LiveMoment(LivePhase.reveal, i: x.i - 1, slot: s[x.i - 1], until: x.start);
    if (serverNow < x.lockAt) return LiveMoment(LivePhase.question, i: x.i, slot: x, left: x.deadline - serverNow, until: x.lockAt);
    if (serverNow < x.next) return LiveMoment(LivePhase.reveal, i: x.i, slot: x, until: x.next);
  }
  return const LiveMoment(LivePhase.done);
}

// ================================================================ अंक

class LiveTotals {
  const LiveTotals({this.score = 0, this.correct = 0, this.ms = 0, this.answered = 0});
  final int score, correct, ms, answered;
}

/// एक उत्तर के अंक: सही +10, जल्दी पर +0…5
int livePoints(LiveAnswer x, LiveSlot s, int key) {
  if (x.c != key) return 0;
  final used = (x.at - s.start).clamp(0, liveQuestionMs);
  return 10 + (5 * (1 - used / liveQuestionMs)).round().clamp(0, 5);
}

/// [uid] के अंक — सिर्फ़ उन प्रश्नों के जिनका सही उत्तर [serverNow] तक दिख चुका (नहीं तो दोस्त का सही/ग़लत पहले ही पता चल जाता)
LiveTotals liveTotals({required String uid, required String a, required List<LiveSlot> s, required List<int> keys, int? serverNow}) {
  var score = 0, correct = 0, ms = 0, answered = 0;
  for (final x in s) {
    if (serverNow != null && serverNow < x.lockAt) break;
    final ans = uid == a ? x.a : x.b;
    if (ans == null) {
      ms += liveQuestionMs;
      continue;
    }
    answered++;
    ms += (ans.at - x.start).clamp(0, liveQuestionMs);
    final k = x.i < keys.length ? keys[x.i] : -1;
    final p = livePoints(ans, x, k);
    score += p;
    if (p > 0) correct++;
  }
  return LiveTotals(score: score, correct: correct, ms: ms, answered: answered);
}

enum LiveOutcome { win, lose, tie }

/// [mine] के नज़रिए से: अंक → सही उत्तर → कम समय
LiveOutcome compareTotals(LiveTotals mine, LiveTotals theirs) {
  int c = mine.score.compareTo(theirs.score);
  if (c == 0) c = mine.correct.compareTo(theirs.correct);
  if (c == 0) c = theirs.ms.compareTo(mine.ms);
  return c > 0 ? LiveOutcome.win : (c < 0 ? LiveOutcome.lose : LiveOutcome.tie);
}

/// मैच का नतीजा मेरे लिए (null = मैच शुरू ही नहीं हुआ / अभी चल रहा)
class LiveResult {
  const LiveResult({required this.outcome, required this.mine, required this.theirs, this.forfeit = false});
  final LiveOutcome outcome;
  final LiveTotals mine, theirs;

  /// कोई 15 s से ज़्यादा जुड़ा नहीं रहा
  final bool forfeit;
}

LiveResult? liveResult({required LiveMatch m, required String me, required List<LiveSlot> s, required List<int> keys, required int serverNow}) {
  final start = m.startAt;
  if (start == null) return null;
  final other = m.other(me);
  if (m.state == 'done' && m.why == 'left' && m.gone != null) {
    // ग़ायब होने से पहले तक के अंक (दिखाने को); जीत उसी की जो रहा
    final upto = m.endAt ?? serverNow;
    final mine = liveTotals(uid: me, a: m.a, s: s, keys: keys, serverNow: upto);
    final theirs = liveTotals(uid: other, a: m.a, s: s, keys: keys, serverNow: upto);
    if (upto < start) return null; // शुरू होने से पहले ही — कोई नतीजा नहीं
    return LiveResult(outcome: m.gone == me ? LiveOutcome.lose : LiveOutcome.win, mine: mine, theirs: theirs, forfeit: true);
  }
  // 'done' (अंत) भी तभी माना जाता है जब सारिणी के हिसाब से मैच सच में पूरा हो (कोई पहले "ख़त्म" लिखकर आगे न रहे)
  if (serverNow < liveMatchEnd(s, start)) return null;
  final mine = liveTotals(uid: me, a: m.a, s: s, keys: keys);
  final theirs = liveTotals(uid: other, a: m.a, s: s, keys: keys);
  return LiveResult(outcome: compareTotals(mine, theirs), mine: mine, theirs: theirs);
}

// ================================================================ ग़ायब (15 s)

/// किसी खिलाड़ी की आख़िरी ख़बर (सर्वर-समय): "मैं हूँ" या उसका कोई उत्तर
int? liveLastSign(String uid, {int? seen, required Iterable<LiveAnswer> answers}) {
  var best = seen;
  for (final x in answers) {
    if (x.uid == uid && (best == null || x.at > best)) best = x.at;
  }
  return best;
}

bool liveIsGone(int? lastSign, int serverNow) => lastSign == null || serverNow - lastSign > liveGoneMs;
