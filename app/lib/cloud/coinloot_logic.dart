import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Coin Loot — शुद्ध नियम (टेस्ट योग्य): पॉट, हिस्सा, नेगेटिव मार्किंग, अंत का बँटवारा (सिक्के न बनें न खोएँ),
/// खेल की स्थिति (किसकी बारी), 60 सेकंड ग़ायब रहने का नियम, उत्तर का ताला (SHA-256 commit–reveal)।
/// डेटा-ढाँचा और सुरक्षा-नियम: FIREBASE.md §12, firebase/firestore.rules (loot…)।
///
/// शब्द (निदेशक): "चैलेंज", "entry सिक्के", "पॉट"। सिक्के सिर्फ़ पढ़ाई से कमाए — कभी पैसे से नहीं, कभी पैसे/इनाम में नहीं।

enum LootMode { qa, fff }

LootMode lootModeFrom(String s) => s == 'fff' ? LootMode.fff : LootMode.qa;
String lootModeId(LootMode m) => m == LootMode.fff ? 'fff' : 'qa';

/// तय सीमाएँ (नियम भी यही जाँचते हैं — firestore.rules)
class LootRules {
  static const entries = [20, 40, 80];
  static const sizes = [2, 4];
  static const qaCounts = [10, 20];
  static const fffCounts = [20, 30, 40, 50];

  /// Fastest Finger: सवाल आने के 3 सेकंड बाद विकल्प खुलते हैं, फिर 20 सेकंड
  static const fffCountdown = Duration(seconds: 3);
  static const fffWindow = Duration(seconds: 20);

  /// पहली छुअन दिखने के बाद इतना रुककर उत्तर खोलें (उससे पहले के सर्वर-समय वाले उत्तर भी पहुँच जाएँ)
  static const fffGrace = Duration(milliseconds: 1200);

  /// सवाल-जवाब मोड: पूछने वाले को 30 सेकंड (फिर ऐप ख़ुद एक कार्ड भेजता है), जवाब देने को 30 सेकंड
  static const qaPickTime = Duration(seconds: 30);
  static const qaWindow = Duration(seconds: 30);

  /// सही उत्तर दिखाकर अगला सवाल
  static const showReveal = Duration(milliseconds: 2500);

  /// इतनी देर कोई ख़बर नहीं = ग़ायब (निदेशक: 60 सेकंड)
  static const goneAfter = Duration(seconds: 60);

  /// "मैं हूँ" (heartbeat) — हर 40 सेकंड (नियम: कम-से-कम 15 सेकंड की दूरी)। 40 < 60, इसलिए मौजूद खिलाड़ी कभी "ग़ायब" नहीं गिना जाता।
  static const heartbeat = Duration(seconds: 40);

  /// कमरा कितनी देर तक (TTL + ऐप की सफ़ाई)
  static const roomLife = Duration(hours: 6);

  /// हर छात्र दिन में अधिकतम इतने चैलेंज (मुफ़्त Firestore सीमा बचाने को — ऐप में; FIREBASE.md §9)
  static const gamesPerDay = 10;

  /// पूछने वाले को एक बार में इतने कार्ड
  static const cards = 3;
}

/// हर सवाल का हिस्सा: पॉट ÷ सवाल (कम-से-कम 1)
int lootShare(int pot0, int nq) => max(1, pot0 ~/ max(1, nq));

/// ग़लत उत्तर पर: उस सवाल के आधे सिक्के (ऊपर की ओर) वापस पॉट में
int lootPenalty(int share) => (share + 1) ~/ 2;

class LootSeat {
  const LootSeat(this.uid, this.team);
  final String uid;
  final String team; // 'A' | 'B'
}

/// एक सवाल (खुलने के बाद) — [k] = सही विकल्प (null = अभी खुला नहीं)
class LootQ {
  const LootQ({required this.i, required this.by, required this.team, required this.h, this.at, this.k, this.salt, this.closedAt, this.payload = const {}, this.ref = const {}});
  final int i;
  final String by, team, h;
  final DateTime? at, closedAt;
  final int? k;
  final String? salt;
  final Map<String, dynamic> payload, ref;
  bool get revealed => k != null;

  static LootQ from(String id, Map<String, dynamic> d) => LootQ(
        i: int.tryParse(id) ?? (d['i'] as num? ?? -1).toInt(),
        by: '${d['by'] ?? ''}',
        team: '${d['team'] ?? ''}',
        h: '${d['h'] ?? ''}',
        at: d['at'] as DateTime?,
        k: (d['k'] as num?)?.toInt(),
        salt: d['salt'] as String?,
        closedAt: d['closedAt'] as DateTime?,
        payload: (d['t'] as Map?)?.cast<String, dynamic>() ?? const {},
        ref: (d['ref'] as Map?)?.cast<String, dynamic>() ?? const {},
      );
}

class LootA {
  const LootA({required this.uid, required this.i, required this.c, required this.at});
  final String uid;
  final int i, c;
  final DateTime at;
  static LootA? from(Map<String, dynamic> d) {
    final at = d['at'] as DateTime?;
    if (at == null) return null; // सर्वर-समय अभी नहीं आया (लिखा जा रहा)
    return LootA(uid: '${d['uid']}', i: (d['i'] as num).toInt(), c: (d['c'] as num).toInt(), at: at);
  }
}

/// एक सवाल का नतीजा
enum LootEvent { none, correct, wrong }

class LootStep {
  const LootStep({required this.i, required this.event, this.uid, this.side, this.choice, this.k, this.moved = 0, this.toSide});
  final int i;
  final LootEvent event;

  /// जिसका उत्तर गिना गया (सबसे पहले वाला)
  final String? uid;

  /// उसकी टीम
  final String? side;
  final int? choice, k;

  /// कितने सिक्के हिले, किस टीम के पास गए (null = पॉट में)
  final int moved;
  final String? toSide;
}

class LootTally {
  LootTally({required this.pot0, required this.pot, required this.wallet, required this.steps, required this.share, required this.penalty});
  final int pot0, share, penalty;

  /// अभी पॉट में
  int pot;

  /// टीम का बटुआ (इस खेल में जीते)
  final Map<String, int> wallet;
  final List<LootStep> steps;
  int get played => steps.length;
}

/// सबसे पहला उत्तर (सर्वर-समय से; बराबर हो तो uid से — सब फ़ोन एक ही नतीजा निकालें)
LootA? firstAnswer(Iterable<LootA> as) {
  LootA? best;
  for (final a in as) {
    if (best == null || a.at.isBefore(best.at) || (a.at == best.at && a.uid.compareTo(best.uid) < 0)) best = a;
  }
  return best;
}

String otherTeam(String t) => t == 'A' ? 'B' : 'A';

/// खुले सवालों ([qs], क्रम से) और उत्तरों ([as]) से पॉट और बटुए — हर फ़ोन यही दोहराता है (नतीजा सबका एक)।
/// नियम:
///  * सवाल-जवाब: जवाब देने वाली टीम का पहला उत्तर गिना जाता है। सही → हिस्सा पॉट से उस टीम को।
///    ग़लत → आधा हिस्सा उस टीम के बटुए से वापस पॉट में (बटुए में जितना हो उतना ही)।
///  * Fastest Finger: सबसे पहली छुअन। सही → हिस्सा उस टीम को। ग़लत → हिस्सा सामने वाली टीम को (अंदाज़े से छूना रुके)।
///  * कोई उत्तर नहीं → कुछ नहीं हिलता। पॉट ख़त्म हो जाए तो जितना बचा उतना ही।
LootTally tallyLoot({required LootMode mode, required List<LootSeat> seats, required int entry, required int nq, required List<LootQ> qs, required List<LootA> as}) {
  final pot0 = entry * seats.length;
  final share = lootShare(pot0, nq);
  final pen = lootPenalty(share);
  final team = {for (final s in seats) s.uid: s.team};
  final t = LootTally(pot0: pot0, pot: pot0, wallet: {'A': 0, 'B': 0}, steps: [], share: share, penalty: pen);
  final sorted = [...qs.where((q) => q.revealed && q.i >= 0 && q.i < nq)]..sort((a, b) => a.i.compareTo(b.i));
  for (final q in sorted) {
    var cand = as.where((a) => a.i == q.i && team.containsKey(a.uid));
    // उत्तर खुलने के बाद का कुछ नहीं गिना (नियम वैसे भी मना करते हैं)
    if (q.closedAt != null) cand = cand.where((a) => !a.at.isAfter(q.closedAt!));
    if (mode == LootMode.qa) cand = cand.where((a) => team[a.uid] != q.team);
    final f = firstAnswer(cand);
    if (f == null) {
      t.steps.add(LootStep(i: q.i, event: LootEvent.none, k: q.k));
      continue;
    }
    final side = team[f.uid]!;
    if (f.c == q.k) {
      final m = min(share, t.pot);
      t.pot -= m;
      t.wallet[side] = t.wallet[side]! + m;
      t.steps.add(LootStep(i: q.i, event: LootEvent.correct, uid: f.uid, side: side, choice: f.c, k: q.k, moved: m, toSide: side));
    } else if (mode == LootMode.fff) {
      final m = min(share, t.pot);
      t.pot -= m;
      final o = otherTeam(side);
      t.wallet[o] = t.wallet[o]! + m;
      t.steps.add(LootStep(i: q.i, event: LootEvent.wrong, uid: f.uid, side: side, choice: f.c, k: q.k, moved: m, toSide: o));
    } else {
      final m = min(pen, t.wallet[side]!);
      t.wallet[side] = t.wallet[side]! - m;
      t.pot += m;
      t.steps.add(LootStep(i: q.i, event: LootEvent.wrong, uid: f.uid, side: side, choice: f.c, k: q.k, moved: m));
    }
  }
  return t;
}

/// अंत का बँटवारा: हर टीम का बटुआ उसके सदस्यों में बराबर (बचा 1 सिक्का पॉट में), फिर पॉट सबमें बराबर;
/// आख़िरी बचे सिक्के बैठने के क्रम (seat 0, 1…) से एक-एक। जोड़ = कुल entry (सिक्के न बनें न खोएँ)।
Map<String, int> lootPayout(List<LootSeat> seats, LootTally t) {
  final out = {for (final s in seats) s.uid: 0};
  var pot = t.pot;
  for (final side in ['A', 'B']) {
    final mem = seats.where((s) => s.team == side).toList();
    final w = t.wallet[side] ?? 0;
    if (mem.isEmpty) {
      pot += w;
      continue;
    }
    final per = w ~/ mem.length;
    for (final m in mem) {
      out[m.uid] = out[m.uid]! + per;
    }
    pot += w - per * mem.length;
  }
  final n = seats.length;
  final base = pot ~/ n;
  final left = pot - base * n;
  for (var j = 0; j < n; j++) {
    out[seats[j].uid] = out[seats[j].uid]! + base + (j < left ? 1 : 0);
  }
  return out;
}

/// नियम-जाँच जैसी: जोड़ = पॉट, कोई ऋणात्मक नहीं
bool payoutConserves(Map<String, int> pay, int pot) => pay.values.every((v) => v >= 0) && pay.values.fold(0, (a, b) => a + b) == pot;

/// लॉबी में रद्द / शुरू से पहले छोड़ना: सबको पूरे entry सिक्के
Map<String, int> lootRefund(List<String> players, int entry) => {for (final p in players) p: entry};

// ---------------------------------------------------------------- उत्तर का ताला (commit–reveal)

/// नियम (firestore.rules) यही जाँचते हैं: sha256("$rid:$i:$k:$salt") का hex == सवाल का h
String lootHash(String rid, int i, int k, String salt) => sha256.convert(utf8.encode('$rid:$i:$k:$salt')).toString();

/// 32 hex अक्षर (128 bit) — अनुमान से उत्तर नहीं निकलता
String lootSalt([Random? r]) {
  final rnd = r ?? Random.secure();
  return [for (var i = 0; i < 16; i++) rnd.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
}

bool lootRevealValid(String rid, LootQ q) => q.k != null && q.salt != null && lootHash(rid, q.i, q.k!, q.salt!) == q.h;

/// कमरे का कोड: 6 अक्षर (0/O, 1/I जैसे उलझन वाले नहीं) — ग्रुप-कोड जैसा
String makeLootCode(Random r) {
  const a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  return [for (var i = 0; i < 6; i++) a[r.nextInt(a.length)]].join();
}

// ---------------------------------------------------------------- खेल की स्थिति (किसकी बारी)

enum LootPhase {
  /// लॉबी (कौन आया, तैयार)
  lobby,

  /// सवाल-जवाब: मेरी टीम को कार्ड भेजना है
  myTurnAsk,

  /// सवाल-जवाब: सामने वाली टीम सवाल चुन रही है
  waitAsk,

  /// सवाल खुला — मैं उत्तर दे सकता हूँ
  answer,

  /// मैंने उत्तर दे दिया / मेरी टीम ने पूछा — उत्तर का इंतज़ार
  waitAnswer,

  /// सही उत्तर दिख रहा, अगला आने वाला
  revealed,

  /// सब सवाल हो गए — हिसाब बाकी
  settling,

  /// ख़त्म (नतीजा)
  done,
}

class LootView {
  const LootView(this.phase, {this.current, this.nextIndex = 0, this.askTeam});
  final LootPhase phase;

  /// अभी वाला सवाल (खुला या बंद)
  final LootQ? current;

  /// अगला सवाल-क्रमांक
  final int nextIndex;

  /// अगला सवाल किस टीम का (सवाल-जवाब)
  final String? askTeam;
}

/// सवाल-जवाब में सवाल i किस टीम का: सम = A, विषम = B (बारी-बारी)
String qaAskTeam(int i) => i.isEven ? 'A' : 'B';

/// कमरे की स्थिति से "मुझे क्या दिखे"
LootView lootView({
  required String state,
  required LootMode mode,
  required int nq,
  required String me,
  required String myTeam,
  required List<LootQ> qs,
  required List<LootA> as,
  Map<String, String> teams = const {},
}) {
  if (state == 'lobby') return const LootView(LootPhase.lobby);
  if (state == 'done') return const LootView(LootPhase.done);
  final sorted = [...qs]..sort((a, b) => a.i.compareTo(b.i));
  final last = sorted.isEmpty ? null : sorted.last;
  if (last != null && !last.revealed) {
    final answered = as.any((a) => a.i == last.i && a.uid == me);
    if (mode == LootMode.qa) {
      final teamAsked = last.team == myTeam;
      // जोड़ी में साथी ने उत्तर दे दिया — टीम का पहला उत्तर ही गिना जाता है
      final teamAnswered = as.any((a) => a.i == last.i && teams[a.uid] == myTeam);
      if (teamAsked || answered || teamAnswered) return LootView(LootPhase.waitAnswer, current: last, nextIndex: last.i + 1);
      return LootView(LootPhase.answer, current: last, nextIndex: last.i + 1);
    }
    return LootView(answered ? LootPhase.waitAnswer : LootPhase.answer, current: last, nextIndex: last.i + 1);
  }
  final next = last == null ? 0 : last.i + 1;
  if (next >= nq) return LootView(LootPhase.settling, current: last, nextIndex: next);
  if (mode == LootMode.qa) {
    final t = qaAskTeam(next);
    if (last != null) return LootView(LootPhase.revealed, current: last, nextIndex: next, askTeam: t);
    return LootView(t == myTeam ? LootPhase.myTurnAsk : LootPhase.waitAsk, nextIndex: next, askTeam: t);
  }
  return LootView(last == null ? LootPhase.waitAsk : LootPhase.revealed, current: last, nextIndex: next);
}

// ---------------------------------------------------------------- 60 सेकंड का नियम

/// किसी खिलाड़ी की आख़िरी ख़बर: heartbeat, उत्तर, सवाल या उत्तर-खोलना — जो सबसे नया
DateTime? lastSign(String uid, {DateTime? seen, required List<LootQ> qs, required List<LootA> as}) {
  DateTime? best = seen;
  void take(DateTime? t) {
    if (t != null && (best == null || t.isAfter(best!))) best = t;
  }

  for (final a in as) {
    if (a.uid == uid) take(a.at);
  }
  for (final q in qs) {
    if (q.by == uid) {
      take(q.at);
      take(q.closedAt);
    }
  }
  return best;
}

/// जो 60 सेकंड से ज़्यादा ग़ायब
Set<String> gonePlayers(Map<String, DateTime?> lastSeen, DateTime now) => {
      for (final e in lastSeen.entries)
        if (e.value == null || now.difference(e.value!) > LootRules.goneAfter) e.key,
    };

enum LootGoneAction { carryOn, endGame }

/// निदेशक का सरल नियम: कोई 60 सेकंड से ज़्यादा ग़ायब —
///  * उसकी टीम का साथी मौजूद हो (जोड़ी) → खेल चलता रहे;
///  * पूरी टीम ग़ायब (1-on-1 में सामने वाला), या जिसके पास खुले सवाल का ताला है वह ग़ायब,
///    या Fastest Finger में खेल चलाने वाला (host) ग़ायब → खेल वहीं ख़त्म।
/// ख़त्म होने पर: जितने सवाल हो चुके उनके सिक्के पक्के, बचा पॉट सबमें बराबर (शुरू से पहले = पूरे entry वापस)।
LootGoneAction goneDecision({required LootMode mode, required List<LootSeat> seats, required Set<String> gone, required String host, String? pendingRevealBy}) {
  if (gone.isEmpty) return LootGoneAction.carryOn;
  for (final side in ['A', 'B']) {
    final mem = seats.where((s) => s.team == side).map((s) => s.uid);
    if (mem.isNotEmpty && mem.every(gone.contains)) return LootGoneAction.endGame;
  }
  if (pendingRevealBy != null && gone.contains(pendingRevealBy)) return LootGoneAction.endGame;
  if (mode == LootMode.fff && gone.contains(host)) return LootGoneAction.endGame;
  return LootGoneAction.carryOn;
}

// ---------------------------------------------------------------- सवाल का पाठ (उत्तर/व्याख्या के बिना)

/// Question.fromJson वाली keys में से वही जो दिखाने को चाहिए — उत्तर ('a'), व्याख्या ('x','xe'), तथ्य ('f') कभी नहीं
const lootPayloadKeys = ['id', 's', 'c', 't', 'q', 'qe', 'o', 'oe', 'qt', 'df', 'img', 'ts', 'ml', 'mle', 'or', 'pl', 'y'];
