// v0.3.6 दोस्तों के साथ लाइव मैच — Firestore से बात। नियम: firebase/firestore.rules §duel। शुद्ध हिसाब: live_logic.dart।
//
// • duel/{a}_{b}            मैच (भेजने वाला a बनाता है; एक दिशा में एक ही — spam नहीं)
// • duel/{id}/p/{uid}       "मैं हूँ" (हर 4 s, सर्वर-समय) — 15 s तक नहीं आया = ग़ायब, दूसरा जीतता है
// • duel/{id}/ans/{seed}_{i}_{uid}   उत्तर (सर्वर-समय; एक बार; बदल नहीं सकता)
// • clock/{uid}             घड़ी-मिलान का नमूना (serverTimestamp लिखकर पढ़ना)
// शुरुआत का समय (startAt) Cloud Function `duelWritten` लिखता है (सर्वर-समय + 4 s); Function न हो/देर करे तो फ़ोन ख़ुद
// लिखता है और नियम जाँचते हैं कि वह सर्वर-समय के +2…8 s के बीच हो।
// निजता: सिर्फ़ आपसी मित्र; सिर्फ़ खेल के अंक (इसी फ़ोन में), मॉक/टेस्ट के अंक कभी नहीं। कोई सिक्का दाँव पर नहीं।
import '../core/safe_notifier.dart';
import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/app_state.dart';
import '../core/flavor.dart';
import '../core/storage.dart';
import '../engine/shuffle.dart';
import 'clock_sync.dart';
import 'cloud_service.dart';
import 'doc_store.dart';
import 'live_logic.dart';
import 'ticker_service.dart';

final _inst = Expando<LiveService>();

/// पिछले मैच का सार (इसी फ़ोन में)
class LiveHistory {
  const LiveHistory({required this.id, required this.other, required this.otherName, required this.title, required this.kind, required this.n,
      required this.mine, required this.theirs, required this.outcome, required this.forfeit, required this.atMs});
  final String id, other, otherName, title;
  final LiveKind kind;
  final int n, mine, theirs, atMs;
  final LiveOutcome outcome;
  final bool forfeit;

  Map<String, Object?> toJson() =>
      {'id': id, 'o': other, 'on': otherName, 't': title, 'k': kind.name, 'n': n, 'm': mine, 'th': theirs, 'r': outcome.name, 'f': forfeit, 'at': atMs};
  static LiveHistory? fromJson(Object? j) => j is Map
      ? LiveHistory(
          id: '${j['id']}',
          other: '${j['o'] ?? ''}',
          otherName: '${j['on'] ?? ''}',
          title: '${j['t'] ?? ''}',
          kind: liveKindFrom('${j['k'] ?? 'mcq'}'),
          n: (j['n'] as num? ?? 0).toInt(),
          mine: (j['m'] as num? ?? 0).toInt(),
          theirs: (j['th'] as num? ?? 0).toInt(),
          outcome: LiveOutcome.values.firstWhere((o) => o.name == j['r'], orElse: () => LiveOutcome.tie),
          forfeit: j['f'] == true,
          atMs: (j['at'] as num? ?? 0).toInt())
      : null;
}

/// भेजने वाले की आख़िरी पसंद (अगली बार पहले से भरी)
class LiveChoice {
  const LiveChoice({this.kind = LiveKind.mcq, this.subject, this.topic, this.level, this.n = 10, this.friend, this.friendName});
  final LiveKind kind;
  final String? subject, topic, level, friend, friendName;
  final int n;
  Map<String, Object?> toJson() => {'k': kind.name, 's': ?subject, 't': ?topic, 'l': ?level, 'n': n, 'f': ?friend, 'fn': ?friendName};
  static LiveChoice fromJson(Object? j) => j is Map
      ? LiveChoice(
          kind: liveKindFrom('${j['k'] ?? 'mcq'}'),
          subject: j['s'] as String?,
          topic: j['t'] as String?,
          level: j['l'] as String?,
          n: liveCounts.contains(j['n']) ? (j['n'] as num).toInt() : 10,
          friend: j['f'] as String?,
          friendName: j['fn'] as String?)
      : const LiveChoice();
}

class LiveService extends ChangeNotifier with SafeNotifier {
  LiveService._(this.cloud);
  static LiveService of(CloudService c) => _inst[c] ??= LiveService._(c);
  final CloudService cloud;
  AppState get st => cloud.st;
  DocStore get db => cloud.store!;
  String? get me => cloud.uid;

  /// टेस्ट: फ़ोन का समय बदला जा सकता है (असली = monotonic)
  static LocalNow? localNowOverride;

  /// टेस्ट/golden: अपने-आप timers नहीं (tick() हाथ से)
  static bool autoTimers = true;
  static final MonoClock _mono = MonoClock();

  /// सिमुलेशन: हर फ़ोन की अपनी (आगे-पीछे) घड़ी
  LocalNow? localNowFn;
  int localNow() => (localNowFn ?? localNowOverride ?? _mono.now)();

  late final ClockSyncService clock = ClockSyncService(probe: _probe, localNow: localNow);

  Future<int> _probe(void Function() onAck) async {
    final p = 'clock/$me';
    await db.commit([WriteOp.set(p, {'t': const ServerTime()})]);
    onAck();
    final d = await db.get(p);
    final t = d?['t'];
    if (t is! DateTime) throw const CloudError('other', 'no server time');
    return t.millisecondsSinceEpoch;
  }

  int serverNow() => clock.serverNow();

  static String _p(String a, [String? b, String? c, String? d]) => [a, ?b, ?c, ?d].join('/');
  static String _cut(String s, int n) => s.length > n ? s.substring(0, n) : s;

  // ------------------------------------------------------------ इस फ़ोन में (खाते के हिसाब से)
  static const localKey = 'oprep_live_v1';
  static String keyFor(String? uid) => '$localKey.${uid ?? ''}';
  Map<String, dynamic> get _local => st.store.read(keyFor(me)) ?? {};
  void _save(Map<String, dynamic> m) => st.store.write(keyFor(me), m);

  List<LiveHistory> get history => [for (final x in (_local['h'] as List? ?? const [])) ?LiveHistory.fromJson(x)];
  LiveChoice get lastChoice => LiveChoice.fromJson(_local['last']);
  void rememberChoice(LiveChoice c) => _save({..._local, 'last': c.toJson()});
  Set<String> get _awarded => {for (final x in (_local['won'] as List? ?? const [])) '$x'};

  /// नया seed
  int seed() => newLiveSeed(Random(localNow() ^ (me?.hashCode ?? 0) ^ Random().nextInt(1 << 30)));

  // ------------------------------------------------------------ आए न्योते (NotifyService का listener भरता है)
  List<LiveMatch> _incoming = const [];
  Timer? _expiryTimer;
  final Set<String> _dismissed = {};

  /// अभी खुले न्योते (नया पहले)
  List<LiveMatch> get invites {
    final now = serverNow();
    return [for (final x in _incoming) if (x.b == me && x.inviteOpenAt(now) && !_dismissed.contains('${x.id}:${x.seed}')) x]
      ..sort((x, y) => (y.at ?? 0).compareTo(x.at ?? 0));
  }

  int get badge => cloud.signedIn ? invites.length : 0;

  void applyIncoming(List<Doc> ds) {
    _incoming = [for (final d in ds) LiveMatch.from(d.id, d.data)];
    _armExpiry();
    notifyListeners();
  }

  /// "अभी नहीं" (सिर्फ़ इस फ़ोन में छिपे; दोस्त को मना भी भेजा जाता है)
  void dismiss(LiveMatch m) {
    _dismissed.add('${m.id}:${m.seed}');
    notifyListeners();
  }

  void _armExpiry() {
    _expiryTimer?.cancel();
    if (!autoTimers) return;
    final now = serverNow();
    final next = [for (final x in _incoming) if (x.inviteOpenAt(now)) x.at! + liveInviteMs].fold<int?>(null, (a, b) => a == null || b < a ? b : a);
    if (next == null) return;
    _expiryTimer = Timer(Duration(milliseconds: max(50, next - now + 50)), () {
      _armExpiry();
      notifyListeners();
    });
  }

  /// login के बाद: घड़ी मिलान (पीछे से)
  Future<void> warmUp() async {
    if (!cloud.signedIn || me == null || cloud.store == null) return;
    await clock.ensure(samples: 4);
    _armExpiry();
    notifyListeners();
  }

  // ------------------------------------------------------------ चालू मैच (भेजा हुआ न्योता या खेल)
  LiveMatch? cur;
  String? curId;
  List<LiveAnswer> answers = const [];
  Map<String, int?> seen = {};

  /// प्रश्न (दिखने के क्रम में, विकल्प-क्रम दोनों फ़ोन पर एक) और सही विकल्प
  List<Question>? questions;
  List<int> keys = const [];
  String? loadError;

  /// मेरे दबाए उत्तर (सर्वर-समय आने से पहले भी दिखें)
  final Map<int, int> myPicks = {};
  final List<StreamSubscription<Object?>> _subs = [];
  Timer? _timer, _beat;
  int? _beatT0, _beatT1, _beatSeen;
  final Map<String, int> _tried = {};
  String? _resultFor;
  LiveResult? result;

  List<LiveSlot> get slots {
    final m = cur;
    if (m == null || m.startAt == null) return const [];
    return liveSchedule(startAt: m.startAt!, n: m.n, a: m.a, b: m.b, answers: answers);
  }

  LiveMoment get moment => liveMomentAt(cur?.startAt, slots, serverNow());

  /// दोस्त अभी मौजूद? (कमरे में "दोस्त जुड़ गया ✓")
  bool get otherHere {
    final m = cur;
    if (m == null || me == null) return false;
    final o = m.other(me!);
    final s = seen[o];
    return s != null && !liveIsGone(liveLastSign(o, seen: s, answers: answers), serverNow());
  }

  /// मैंने यह प्रश्न दबा दिया?
  int? myPick(int i) {
    final real = answers.where((x) => x.uid == me && x.i == i).firstOrNull;
    return real?.c ?? myPicks[i];
  }

  /// दोस्त ने उत्तर दे दिया (विकल्प नहीं दिखाते)
  bool otherAnswered(int i) {
    final m = cur;
    if (m == null || me == null) return false;
    final o = m.other(me!);
    return answers.any((x) => x.uid == o && x.i == i);
  }

  LiveTotals totals(String uid) {
    final m = cur;
    if (m == null) return const LiveTotals();
    return liveTotals(uid: uid, a: m.a, s: slots, keys: keys, serverNow: serverNow());
  }

  Future<void> open(String id, {LiveMatch? initial}) async {
    if (curId == id && _subs.isNotEmpty) return;
    await close();
    curId = id;
    cur = initial;
    result = null;
    _resultFor = null;
    myPicks.clear();
    answers = const [];
    seen = {};
    questions = null;
    keys = const [];
    loadError = null;
    _preparing = false;
    _beatT0 = _beatT1 = _beatSeen = null;
    void onErr(Object e) => logCloudError('live.listen', e);
    _subs.add(db.watchDoc(_p('duel', id)).listen(_onMatch, onError: onErr));
    _subs.add(db.watch(Q(_p('duel', id, 'ans'), limit: 80)).listen(_onAnswers, onError: onErr));
    _subs.add(db.watch(Q(_p('duel', id, 'p'), limit: 4)).listen(_onPresence, onError: onErr));
    if (autoTimers) _beat = Timer.periodic(const Duration(milliseconds: liveHeartbeatMs), (_) => heartbeat());
    unawaited(heartbeat(force: true));
    notifyListeners();
  }

  Future<void> close() async {
    _timer?.cancel();
    _beat?.cancel();
    _timer = _beat = null;
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    curId = null;
    cur = null;
    _tried.clear();
    notifyListeners();
  }

  void _onMatch(Map<String, dynamic>? d) {
    if (d == null || curId == null) {
      cur = null;
      notifyListeners();
      return;
    }
    final m = LiveMatch.from(curId!, d);
    final newGame = cur == null || cur!.seed != m.seed;
    cur = m;
    if (newGame) {
      myPicks.clear();
      questions = null;
    }
    // प्रश्न पहले से तैयार (शुरुआत से पहले, दोनों फ़ोन पर)
    if (questions == null && loadError == null && !_preparing) unawaited(prepare());
    tick();
  }

  void _onAnswers(List<Doc> ds) {
    final seed = cur?.seed;
    answers = [for (final d in ds) ?LiveAnswer.from(d.data, seed: seed)];
    tick();
  }

  void _onPresence(List<Doc> ds) {
    final seed = cur?.seed;
    final out = <String, int?>{};
    for (final d in ds) {
      if (seed != null && (d.data['g'] as num?)?.toInt() != seed) continue;
      final s = d.data['seen'];
      out[d.id] = s is DateTime ? s.millisecondsSinceEpoch : null;
    }
    // अपना "मैं हूँ" सर्वर से लौटा: घड़ी का एक और नमूना (सबसे छोटा round-trip ही गिना जाता है)
    final mine = out[me];
    if (mine != null && mine != _beatSeen && _beatT0 != null && _beatT1 != null) {
      clock.sync.addIfPlausible(ClockSample(_beatT0!, _beatT1!, mine));
      _beatT0 = _beatT1 = null;
    }
    _beatSeen = mine;
    seen = out;
    tick();
  }

  /// "मैं हूँ" (हर 4 s; नियम: कम-से-कम 2 s की दूरी)
  Future<void> heartbeat({bool force = false}) async {
    final m = cur, u = me;
    if (m == null || u == null || m.closed || !cloud.signedIn) return;
    if (m.state == 'invite' && m.a != u) return; // न्योता पाने वाला स्वीकार से पहले कमरे में नहीं
    final t0 = localNow();
    _beatT0 = _beatT1 = null;
    try {
      await db.commit([WriteOp.set(_p('duel', m.id, 'p', u), {'g': m.seed, 'seen': const ServerTime()})]);
      _beatT0 = t0;
      _beatT1 = localNow();
    } on CloudError catch (e) {
      logCloudError('live.beat', e);
    }
  }

  /// हर बदलाव/समय पर: ज़रूरी काम (शुरुआत, ग़ायब, अंत, नतीजा) और अगला पल तय
  void tick() {
    final m = cur, u = me;
    if (m == null || u == null) {
      notifyListeners();
      return;
    }
    final now = serverNow();
    final other = m.other(u);
    // भेजने वाला: 2 मिनट पूरे
    if (m.state == 'invite' && m.a == u && m.at != null && now >= m.at! + liveInviteMs) {
      _try('expire', () => db.commit([WriteOp.update(_p('duel', m.id), {'state': 'expired'})]));
    }
    // शुरुआत (Cloud Function न लिखे तो)
    if (m.state == 'accepted' && m.startAt == null && m.acceptedAt != null) {
      final wait = u == m.b ? liveStartFallbackB : liveStartFallbackA;
      if (now >= m.acceptedAt! + wait && seen[other] != null && otherHere) {
        _try('start', () => db.commit([WriteOp.update(_p('duel', m.id), {'state': 'live', 'startAt': DateTime.fromMillisecondsSinceEpoch(now + liveStartLeadMs)})]));
      }
    }
    // ग़ायब (15 s) — दूसरे का "मैं हूँ" पता हो तभी (listener अभी आया न हो तो नहीं)
    if ((m.state == 'accepted' || m.state == 'live') && seen.containsKey(other) && !otherHere) {
      _try('gone', () => db.commit([
            WriteOp.update(_p('duel', m.id), {'state': 'done', 'why': 'left', 'gone': other, 'endAt': const ServerTime()}),
          ]));
    }
    final s = slots;
    // अंत
    if (m.state == 'live' && m.startAt != null && now >= liveMatchEnd(s, m.startAt!)) {
      _try('finish', () => db.commit([WriteOp.update(_p('duel', m.id), {'state': 'done', 'why': 'end', 'endAt': const ServerTime()})]));
    }
    // नतीजा (एक बार) — सिक्के, इतिहास
    final r = liveResult(m: m, me: u, s: s, keys: keys, serverNow: now);
    if (r != null && (keys.isNotEmpty || r.forfeit)) _record(m, r);
    _schedule();
    notifyListeners();
  }

  void _try(String what, Future<void> Function() f) {
    final now = localNow();
    final last = _tried[what];
    if (last != null && now - last < 3000) return;
    _tried[what] = now;
    unawaited(f().catchError((Object e) => logCloudError('live.$what', e)));
  }

  void _schedule() {
    _timer?.cancel();
    if (!autoTimers) return;
    final m = cur;
    if (m == null || m.closed && result != null) return;
    final until = moment.until;
    // अगला पल (सर्वर-समय → इस फ़ोन का समय); कुछ न हो तो 1 s बाद फिर देखें (ग़ायब/अंत के लिए)
    final wait = until == null ? 1000 : (clock.localAt(until) - localNow()).clamp(0, 1000);
    _timer = Timer(Duration(milliseconds: wait), tick);
  }

  /// एक मैच की पहचान (एक ही दोस्त के साथ बार-बार खेलें तो भी अलग)
  static String matchKey(LiveMatch m) => '${m.id}:${m.seed}:${m.at ?? 0}';

  void _record(LiveMatch m, LiveResult r) {
    final key = matchKey(m);
    if (_resultFor == key) return;
    _resultFor = key;
    result = r;
    if (history.any((h) => h.id == key)) return;
    final u = me!;
    final h = LiveHistory(
        id: key, other: m.other(u), otherName: m.otherName(u), title: m.title, kind: m.kind, n: m.n, mine: r.mine.score, theirs: r.theirs.score,
        outcome: r.outcome, forfeit: r.forfeit, atMs: st.now.millisecondsSinceEpoch);
    final l = _local;
    final list = [h.toJson(), ...[for (final x in history) x.toJson()]].take(20).toList();
    var won = _awarded;
    final day = dayKey(st.now);
    var today = l['wd'] == day ? (l['wn'] as num? ?? 0).toInt() : 0;
    if (r.outcome == LiveOutcome.win && !won.contains(key) && today < liveWinsPerDay) {
      today++;
      won = {...won, key};
      st.coins.challengeWin(liveWinCoins, ref: key);
      unawaited(TickerService.of(cloud).post('win'));
    }
    _save({...l, 'h': list, 'won': won.toList().reversed.take(100).toList(), 'wd': day, 'wn': today});
  }

  /// इस मैच में जीत का बोनस मिला?
  bool bonusFor(LiveMatch m) => _awarded.contains(matchKey(m));

  // ------------------------------------------------------------ प्रश्न (दोनों फ़ोन पर पहले से तैयार)
  bool _preparing = false;

  Future<void> prepare() async {
    final m = cur;
    if (m == null) return;
    _preparing = true;
    try {
      final qs = await loadLiveQuestions(st, m);
      if (cur?.seed != m.seed) return;
      if (qs == null) {
        loadError = 'lv_missing';
      } else {
        questions = qs;
        keys = [for (final q in qs) q.answer];
      }
    } catch (_) {
      loadError = 'lv_missing';
    } finally {
      _preparing = false;
    }
    tick();
  }

  // ------------------------------------------------------------ भेजना (a)
  /// null = भेजा (cur = यह मैच, "मैं हूँ" चालू); वरना l10n key
  Future<String?> send({required FriendRow f, required LiveMatch draft}) async {
    if (cloud.isMinor) return 'cl_minor';
    if (!cloud.signedIn || me == null) return 'lv_need_login';
    if (f.uid == me) return 'fr_self';
    if (f.status != 'ok') return 'lv_friends_only';
    lastErrorDetail = null;
    await clock.ensure(samples: 4);
    final id = liveId(me!, f.uid);
    try {
      final old = await _existing(id);
      if (old != null) {
        final o = LiveMatch.from(id, old);
        final now = serverNow();
        final busy = (o.state == 'invite' && o.inviteOpenAt(now)) ||
            ((o.state == 'accepted' || o.state == 'live') && o.at != null && now - o.at! < const Duration(hours: 2).inMilliseconds);
        if (busy) return 'lv_busy';
        // पिछले मैच के उत्तर/"मैं हूँ" साफ़
        final olds = [
          for (final c in ['ans', 'p'])
            for (final d in await db.query(Q(_p('duel', id, c), limit: 80))) _p('duel', id, c, d.id),
        ];
        if (olds.isNotEmpty) await db.commit([for (final p in olds) WriteOp.delete(p)]);
      }
      final m = LiveMatch(
          id: id, a: me!, b: f.uid, an: cloud.username ?? '', bn: f.username, kind: draft.kind, title: _cut(draft.title, 60), sub: _cut(draft.sub, 60),
          exam: draft.exam, ref: _cut(draft.ref, 60), att: _cut(draft.attempt, 40), seed: draft.seed, n: draft.n, ids: draft.ids, items: draft.items);
      await db.commit([
        WriteOp.set(_p('duel', id), {...m.toInviteJson(), 'at': const ServerTime()}),
        WriteOp.set(_p('duel', id, 'p', me), {'g': m.seed, 'seen': const ServerTime()}),
      ]);
      await open(id, initial: m);
      unawaited(TickerService.of(cloud).post('live', otherUid: f.uid, otherName: f.username));
      return null;
    } on CloudError catch (e) {
      return _fail('live.send', e);
    }
  }

  /// v0.3.7 — production का असली कारण (v0.3.6 "सर्वर ने अनुमति नहीं दी"): पहली बार किसी दोस्त को भेजते समय
  /// duel/{मैं}_{दोस्त} अभी है ही नहीं; उसका `get` नियम `resource.data.a` पढ़ता है, जो न-मौजूद दस्तावेज़ पर null है —
  /// इसलिए पढ़ना ही permission-denied, और न्योता कभी बना ही नहीं (दोस्त को popup भी नहीं)। id = "{मैं}_{दोस्त}" है,
  /// इसलिए वह दस्तावेज़ हो तो उसमें a = मैं और मैं उसे पढ़ सकता हूँ — इनकार का मतलब "नहीं है"। (नियम v0.3.7 भी
  /// न-मौजूद पढ़ना मानते हैं, पर ऐप पुराने नियमों पर भी चले।)
  Future<Map<String, dynamic>?> _existing(String id) async {
    try {
      return await db.get(_p('duel', id));
    } on CloudError catch (e) {
      if (e.code == 'permission-denied') return null;
      rethrow;
    }
  }

  /// आख़िरी विफलता की छोटी तकनीकी पंक्ति (हमारे लिए; छात्र को सादा संदेश) — "live.send · commit set duel/… · permission-denied"
  String? lastErrorDetail;

  String _fail(String where, CloudError e) {
    logCloudError(where, e);
    lastErrorDetail = cloudErrorDetail(where, e);
    return cloudErrorKey(e);
  }

  /// भेजने वाला: वापस लें
  Future<void> cancel() async {
    final m = cur;
    if (m == null || m.a != me || m.state != 'invite') return;
    try {
      await db.commit([WriteOp.update(_p('duel', m.id), {'state': 'cancelled'})]);
    } on CloudError catch (e) {
      logCloudError('live.cancel', e);
    }
  }

  // ------------------------------------------------------------ पाने वाला (b): एक छुअन
  Future<String?> accept(LiveMatch m) async {
    if (cloud.isMinor) return 'cl_minor';
    if (!cloud.signedIn || me == null) return 'lv_need_login';
    lastErrorDetail = null;
    await clock.ensure(samples: 3);
    if (!m.inviteOpenAt(serverNow())) return 'lv_inv_gone';
    // प्रश्न इस फ़ोन में हों (ऐप का पुराना संस्करण?) — नहीं तो स्वीकार ही नहीं
    final qs = await loadLiveQuestions(st, m);
    if (qs == null) return 'lv_missing';
    try {
      await db.commit([
        WriteOp.update(_p('duel', m.id), {'state': 'accepted', 'acceptedAt': const ServerTime()}),
        WriteOp.set(_p('duel', m.id, 'p', me), {'g': m.seed, 'seen': const ServerTime()}),
      ]);
    } on CloudError catch (e) {
      final k = _fail('live.accept', e);
      return e.code == 'permission-denied' ? 'lv_inv_gone' : k;
    }
    _incoming = [for (final x in _incoming) if (x.id != m.id) x];
    await open(m.id, initial: m);
    questions = qs;
    keys = [for (final q in qs) q.answer];
    notifyListeners();
    return null;
  }

  /// id से (सूचना के "स्वीकार करें" से — ऐप अभी खुला)
  Future<String?> acceptById(String id) async {
    if (cloud.isMinor) return 'cl_minor';
    if (!cloud.signedIn || me == null) return 'lv_need_login';
    lastErrorDetail = null;
    try {
      final d = await _existing(id);
      if (d == null) return 'lv_inv_gone';
      final m = LiveMatch.from(id, d);
      if (m.b != me) return 'lv_inv_gone';
      if (m.state == 'accepted' || m.state == 'live') {
        await open(id, initial: m);
        return null;
      }
      return await accept(m);
    } on CloudError catch (e) {
      return _fail('live.acceptById', e);
    }
  }

  Future<void> decline(LiveMatch m) async {
    dismiss(m);
    try {
      await db.commit([WriteOp.update(_p('duel', m.id), {'state': 'declined'})]);
    } on CloudError catch (e) {
      logCloudError('live.decline', e);
    }
  }

  // ------------------------------------------------------------ खेल
  /// उत्तर (हर प्रश्न पर एक बार, सिर्फ़ उसके खुले रहने तक)
  Future<void> answer(int i, int c) async {
    final m = cur, u = me;
    if (m == null || u == null || m.state != 'live') return;
    final mo = moment;
    if (mo.phase != LivePhase.question || mo.i != i || myPick(i) != null) return;
    myPicks[i] = c;
    notifyListeners();
    try {
      await db.commit([
        WriteOp.set(_p('duel', m.id, 'ans', liveAnswerId(m.seed, i, u)), {'uid': u, 'i': i, 'c': c, 'g': m.seed, 'at': const ServerTime()}),
      ]);
    } on CloudError catch (e) {
      logCloudError('live.answer', e);
    }
  }

  /// बीच में छोड़ना = हार (दोस्त को तुरंत पता चलता है)
  Future<void> resign() async {
    final m = cur, u = me;
    if (m == null || u == null) return;
    try {
      if (m.state == 'invite' && m.a == u) {
        await cancel();
      } else if (m.state == 'accepted' || m.state == 'live') {
        await db.commit([WriteOp.update(_p('duel', m.id), {'state': 'done', 'why': 'left', 'gone': u, 'endAt': const ServerTime()})]);
      }
    } on CloudError catch (e) {
      logCloudError('live.resign', e);
    }
  }

  // ------------------------------------------------------------ दोस्ती ख़त्म / खाता मिटाना
  /// उस व्यक्ति के साथ के मैच (दोनों दिशा) मिटें
  Future<void> removeWith(String other) async {
    final u = me;
    if (u == null) return;
    for (final id in [liveId(u, other), liveId(other, u)]) {
      await _deleteMatch(db, id);
    }
    _incoming = [for (final x in _incoming) if (x.a != other) x];
    notifyListeners();
  }

  static Future<void> _deleteMatch(DocStore db, String id) async {
    try {
      final paths = [
        for (final c in ['ans', 'p'])
          for (final d in await db.query(Q(_p('duel', id, c), limit: 100))) _p('duel', id, c, d.id),
        _p('duel', id),
      ];
      await db.commit([for (final p in paths) WriteOp.delete(p)]);
    } on CloudError catch (e) {
      logCloudError('live.delete', e);
    }
  }

  /// खाता मिटाना: मेरे सारे मैच (दोनों तरफ़), घड़ी-नमूना, और पुरानी (v0.3.3–0.3.5) चुनौतियाँ
  static Future<void> deleteMine(DocStore db, String uid) async {
    for (final side in ['a', 'b']) {
      final ds = await db.query(Q('duel', where: [Where(side, '==', uid)], limit: 200));
      for (final d in ds) {
        await _deleteMatch(db, d.id);
      }
      final old = await db.query(Q('challenges', where: [Where(side, '==', uid)], limit: 200));
      if (old.isNotEmpty) await db.commit([for (final d in old) WriteOp.delete('challenges/${d.id}')]);
    }
    try {
      await db.commit([WriteOp.delete('clock/$uid')]);
    } on CloudError {/* नहीं था */}
  }
}

/// मैच के प्रश्न — दिखने के क्रम में; MCQ में विकल्प-क्रम displayPaper (attemptId एक) से, इसलिए दोनों फ़ोन पर एक जैसा।
/// कोई प्रश्न इस फ़ोन में न मिले = null।
Future<List<Question>?> loadLiveQuestions(AppState st, LiveMatch m) async {
  if (m.kind != LiveKind.mcq) {
    if (m.items.length != m.n || m.n == 0) return null;
    return [
      for (final (i, it) in m.items.indexed)
        Question(
            id: 'lv:${m.seed}:$i', subject: it.subject ?? 'math', type: 'mcq', qHi: it.prompt, qEn: it.prompt, oHi: it.options, oEn: it.options,
            answer: it.answer, xHi: it.explanation, xEn: it.explanation, origin: 'game'),
    ];
  }
  if (m.ids.length != m.n || m.n == 0) return null;
  // सिपाही-ऐप में दूसरी परीक्षा की सामग्री है ही नहीं (मुख्य-ऐप वाले मित्र का दरोगा/NTPC मैच) = "प्रश्न इस फ़ोन में नहीं"
  if (Flavor.lockedExam != null && m.exam != Flavor.lockedExam) return null;
  final man = await st.repo.manifest(m.exam);
  final bySubject = <String, Map<String, Question>>{};
  final out = <Question>[];
  for (final stored in m.ids) {
    final sid = subjectOf(stored);
    final sub = man.subjects.where((x) => x.id == sid).firstOrNull;
    if (sid == null || sub == null) return null;
    final map = bySubject[sid] ??= {for (final q in await st.repo.subjectQuestions(m.exam, sub)) q.id: q};
    final q = map[qidOf(stored)];
    if (q == null) return null;
    out.add(q);
  }
  return displayPaper(out, m.attempt);
}
