import '../core/safe_notifier.dart';
import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/app_state.dart';
import '../core/flavor.dart';
import '../core/coins.dart';
import '../engine/shuffle.dart';
import 'clock_sync.dart';
import 'cloud_service.dart';
import 'coinloot_logic.dart';
import 'doc_store.dart';
import 'ticker_service.dart';

/// Coin Loot — Firestore पर कमरा, लॉबी, खेल, हिसाब। Cloud Functions नहीं: host/पूछने वाले का फ़ोन खेल चलाता है,
/// नियम (firestore.rules) बाँधते हैं। ढाँचा: FIREBASE.md §12। शुद्ध नियम: coinloot_logic.dart।
/// v0.3.6 समय (लाइव मैच वाला ही engine — clock_sync.dart): हर घड़ी सर्वर-समय पर चलती है, फ़ोन पर सवाल पहुँचने के पल
/// पर नहीं। सवाल सब फ़ोन पर q.at + 1 s (सर्वर-समय) पर दिखता है, Fastest Finger के विकल्प q.at + 3 s पर, उत्तर-घड़ी q.at से,
/// सही उत्तर closedAt से 2.5 s — इसलिए किसी फ़ोन पर सवाल आगे/पीछे नहीं।
class LootRoom {
  const LootRoom({
    required this.id,
    required this.host,
    required this.code,
    required this.mode,
    required this.size,
    required this.entry,
    required this.nq,
    required this.exam,
    required this.subj,
    required this.sname,
    required this.players,
    required this.pot,
    required this.state,
    this.exp,
    this.pay = const {},
    this.endAt,
    this.why,
    this.gone,
  });
  final String id, host, code, exam, subj, sname, state;
  final LootMode mode;
  final int size, entry, nq, pot;
  final List<String> players;
  final DateTime? exp, endAt;
  final Map<String, int> pay;
  final String? why, gone;
  bool get full => players.length >= size;

  static LootRoom from(String id, Map<String, dynamic> d) => LootRoom(
        id: id,
        host: '${d['host'] ?? ''}',
        code: '${d['code'] ?? ''}',
        mode: lootModeFrom('${d['mode']}'),
        size: (d['size'] as num? ?? 2).toInt(),
        entry: (d['entry'] as num? ?? 20).toInt(),
        nq: (d['nq'] as num? ?? 10).toInt(),
        exam: '${d['exam'] ?? 'sipahi'}',
        subj: '${d['subj'] ?? 'mix'}',
        sname: '${d['sname'] ?? ''}',
        players: [for (final p in (d['players'] as List? ?? const [])) '$p'],
        pot: (d['pot'] as num? ?? 0).toInt(),
        state: '${d['state'] ?? 'lobby'}',
        exp: d['exp'] as DateTime?,
        pay: {for (final e in ((d['pay'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toInt()},
        endAt: d['endAt'] as DateTime?,
        why: d['why'] as String?,
        gone: d['gone'] as String?,
      );
}

class LootPlayer {
  const LootPlayer({required this.uid, required this.name, required this.team, required this.paid, required this.ready, this.seen});
  final String uid, name, team;
  final int paid;
  final bool ready;
  final DateTime? seen;
  static LootPlayer from(String uid, Map<String, dynamic> d) => LootPlayer(
        uid: uid,
        name: '${d['name'] ?? ''}',
        team: '${d['team'] ?? 'A'}',
        paid: (d['paid'] as num? ?? 0).toInt(),
        ready: d['ready'] == true,
        seen: d['seen'] as DateTime?,
      );
}

/// पूछने वाले का कार्ड: क्रम बदले विकल्पों वाला प्रश्न (उत्तर समेत — सिर्फ़ पूछने वाले के फ़ोन में)
class LootCard {
  const LootCard(this.q, this.payload, this.ref);
  final Question q;
  final Map<String, dynamic> payload, ref;
}

/// न्योता (मित्र से)
class LootInvite {
  const LootInvite({required this.rid, required this.from, required this.name, required this.code, required this.mode, required this.entry});
  final String rid, from, name, code;
  final LootMode mode;
  final int entry;
}

/// ख़त्म चैलेंज का नतीजा (इस फ़ोन में)
class LootResult {
  const LootResult({required this.pay, required this.paid, required this.mine, required this.why, required this.steps, this.mismatch = false});
  final Map<String, int> pay;

  /// हर खिलाड़ी ने कितने दिए (entry)
  final int paid;

  /// मुझे कितने मिले (इसी फ़ोन में जुड़े)
  final int mine;
  final String why;
  final List<LootStep> steps;

  /// host के हिसाब और इस फ़ोन के हिसाब में अंतर (तब यह फ़ोन अपना हिसाब मानता है; Report करें)
  final bool mismatch;
  int get net => mine - paid;
}

final _inst = Expando<CoinLootService>();

class CoinLootService extends ChangeNotifier with SafeNotifier {
  CoinLootService._(this.cloud);

  /// हर CloudService के साथ एक (AppState नहीं बदलना पड़ता)
  static CoinLootService of(CloudService c) => _inst[c] ??= CoinLootService._(c);
  final CloudService cloud;
  AppState get st => cloud.st;
  DocStore get db => cloud.store!;
  String? get me => cloud.uid;
  DateTime get _now => st.now;

  /// टेस्ट/golden: खेल अपने-आप न चले (timers नहीं)
  bool autoDrive = true;
  Random rnd = Random.secure();

  String _p(String a, [String? b, String? c, String? d]) => [a, ?b, ?c, ?d].join('/');

  // ------------------------------------------------------------ इस फ़ोन का हिसाब (entry दिए, नतीजा जुड़ा, उत्तर के ताले)
  static const localKey = 'oprep_loot_v1';
  Map<String, dynamic> get _local => st.store.read(localKey) ?? {};
  Map<String, dynamic> _rooms() => ((_local['rooms'] as Map?) ?? const {}).cast<String, dynamic>();
  Map<String, dynamic> localRoom(String rid) => ((_rooms()[rid] as Map?) ?? const {}).cast<String, dynamic>();

  void _putRoom(String rid, Map<String, dynamic> v) {
    final l = _local;
    final rooms = {..._rooms(), rid: v};
    // सबसे पुराने हटें (30 तक)
    if (rooms.length > 30) {
      final ks = rooms.keys.toList()..sort((a, b) => ((rooms[a] as Map)['at'] as num? ?? 0).compareTo((rooms[b] as Map)['at'] as num? ?? 0));
      for (final k in ks.take(rooms.length - 30)) {
        rooms.remove(k);
      }
    }
    st.store.write(localKey, {...l, 'rooms': rooms});
  }

  /// पिछली बार चुनी सेटिंग (मोड/खिलाड़ी/विषय/सिक्के/प्रश्न) — अगला चैलेंज एक टैप में (निदेशक: "कम से कम इनपुट")
  Map<String, dynamic> get lastSetup => ((_local['last'] as Map?) ?? const {}).cast<String, dynamic>();
  void saveSetup(Map<String, Object?> m) => st.store.write(localKey, {..._local, 'last': m});

  int gamesToday() => _local['day'] == st.today ? (_local['n'] as num? ?? 0).toInt() : 0;

  void _countGame() {
    final l = _local;
    st.store.write(localKey, {...l, 'day': st.today, 'n': gamesToday() + 1});
  }

  /// पिछले नतीजे (नया पहले): {rid, at, mode, entry, got, net}
  List<Map<String, dynamic>> history() => [for (final h in (_local['hist'] as List? ?? const [])) (h as Map).cast<String, dynamic>()];

  void _addHistory(Map<String, dynamic> h) {
    final l = _local;
    final list = [h, ...history().where((x) => x['rid'] != h['rid'])].take(10).toList();
    st.store.write(localKey, {...l, 'hist': list});
  }

  String? lastError;

  /// v0.3.2: unavailable → 'cl_offline'; permission-denied → 'lt_denied'; बाकी 'cl_failed_code:<code>' (log में असली)
  /// v0.3.7: आख़िरी विफलता की तकनीकी पंक्ति (हमारे लिए; छात्र को सादा संदेश)
  String? lastErrorDetail;

  String _err(CloudError e) {
    logCloudError('loot', e);
    lastErrorDetail = cloudErrorDetail('loot', e);
    return e.code == 'permission-denied' ? 'lt_denied' : cloudErrorKey(e);
  }

  /// शुरू करने/जुड़ने से पहले: login, सिक्के (बचे), आज की गिनती
  String? precheck(int entry) {
    if (!cloud.signedIn || me == null) return 'cl_not_signed';
    if (st.coins.balance < entry) return 'lt_need_coins';
    if (st.coins.rankEarned < entry) return 'lt_need_earned';
    if (gamesToday() >= LootRules.gamesPerDay) return 'lt_day_cap';
    return null;
  }

  void _paid(String rid, int entry, {required bool host, required String code}) {
    st.coins.spendFor(CoinLedger.lootReason, entry, ref: rid);
    _countGame();
    _putRoom(rid, {'paid': entry, 'host': host, 'code': code, 'at': _now.millisecondsSinceEpoch, 'credited': false, 'keys': <String, Object?>{}});
  }

  // ------------------------------------------------------------ कमरा बनाना / जुड़ना / छोड़ना
  Future<String?> create({required LootMode mode, required int size, required int entry, required int nq, required String subj, required String sname}) async {
    if (cloud.isMinor) return 'cl_minor';
    final pre = precheck(entry);
    if (pre != null) return pre;
    for (var attempt = 0; attempt < 3; attempt++) {
      final id = db.newId();
      final code = makeLootCode(rnd);
      final exp = _now.add(LootRules.roomLife);
      try {
        await db.commit([
          WriteOp.set(_p('loot', id), {
            'host': me, 'code': code, 'mode': lootModeId(mode), 'size': size, 'entry': entry, 'nq': nq, 'exam': st.exam,
            'subj': subj, 'sname': sname.length > 60 ? sname.substring(0, 60) : sname, 'players': [me], 'pot': entry,
            'state': 'lobby', 'createdAt': const ServerTime(), 'exp': exp,
          }),
          WriteOp.set(_p('lootCodes', code), {'rid': id, 'host': me, 'exp': exp}),
          WriteOp.set(_p('loot', id, 'lootP', me), {'name': cloud.username ?? '', 'team': 'A', 'paid': entry, 'ready': false, 'seen': const ServerTime(), 'exp': exp}),
        ]);
      } on CloudError catch (e) {
        // कोड पहले से किसी कमरे का (बहुत कम) — नया कोड
        if (e.code == 'permission-denied' && attempt < 2) continue;
        // सिक्कों की जाँच ऊपर (precheck) हो चुकी — यहाँ का इनकार = सर्वर के नियम (नए नियम लगे नहीं)
        logCloudError('loot.create', e);
        lastErrorDetail = cloudErrorDetail('loot.create', e);
        return e.code == 'permission-denied' ? 'cl_rules' : _err(e);
      }
      _paid(id, entry, host: true, code: code);
      _seenWrite = _now;
      await open(id);
      await _autoReady(id);
      return null;
    }
    return 'cl_failed';
  }

  /// कोड से कमरा (जुड़ने से पहले दिखाने को) — null = नहीं मिला
  Future<LootRoom?> peek(String raw) async {
    final code = raw.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(code)) return null;
    peekError = null;
    try {
      final c = await db.get(_p('lootCodes', code));
      if (c == null) return null;
      final r = await db.get(_p('loot', '${c['rid']}'));
      return r == null ? null : LootRoom.from('${c['rid']}', r);
    } on CloudError catch (e) {
      // v0.3.2: नेटवर्क/नियम की ग़लती "ग़लत कोड" न बने
      peekError = e.code == 'permission-denied' ? 'cl_rules' : _err(e);
      return null;
    }
  }

  /// आख़िरी [peek] का कारण (null = ठीक या कोड नहीं मिला)
  String? peekError;

  Future<String?> joinByCode(String raw) async {
    if (cloud.isMinor) return 'cl_minor';
    if (!cloud.signedIn) return 'cl_not_signed';
    final code = raw.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(code)) return 'lt_code_bad';
    final r = await peek(code);
    if (r == null) return peekError ?? 'lt_code_bad';
    return joinRoom(r);
  }

  Future<String?> joinRoom(LootRoom r) async {
    if (cloud.isMinor) return 'cl_minor';
    if (r.players.contains(me)) {
      await open(r.id);
      return null;
    }
    if (r.state != 'lobby') return 'lt_started';
    if (r.full) return 'lt_full';
    final pre = precheck(r.entry);
    if (pre != null) return pre;
    try {
      var team = 'B';
      if (r.size == 4) {
        // v0.3.7: कम खिलाड़ियों वाली टीम में (2 लोग हों तो आमने-सामने — 4 वाले कमरे में भी 1 बनाम 1 शुरू हो सके)
        final ps = await db.query(Q(_p('loot', r.id, 'lootP'), limit: 4));
        final a = ps.where((d) => d.data['team'] == 'A').length;
        final b = ps.length - a;
        team = a < b ? 'A' : 'B';
      }
      await db.commit([
        WriteOp.set(_p('loot', r.id, 'lootP', me), {'name': cloud.username ?? '', 'team': team, 'paid': r.entry, 'ready': false, 'seen': const ServerTime(), 'exp': r.exp}),
        WriteOp.update(_p('loot', r.id), {'players': ArrayUnion([me]), 'pot': Increment(r.entry)}),
      ]);
    } on CloudError catch (e) {
      lastErrorDetail = cloudErrorDetail('loot.join', e);
      return e.code == 'permission-denied' ? 'lt_join_denied' : _err(e);
    }
    _paid(r.id, r.entry, host: false, code: r.code);
    _seenWrite = _now;
    await open(r.id);
    await _autoReady(r.id);
    pending = [for (final x in pending) if (x.rid != r.id) x];
    notifyListeners();
    return null;
  }

  /// v0.3.7 (निदेशक): "मैं तैयार हूँ" का अलग क़दम नहीं — कमरे में आते ही तैयार (अलग लिखावट: पुराने नियम भी मानते हैं)
  Future<void> _autoReady(String id) async {
    try {
      await db.commit([WriteOp.update(_p('loot', id, 'lootP', me), {'ready': true})]);
    } on CloudError catch (e) {
      logCloudError('loot.autoReady', e);
    }
  }

  /// लॉबी छोड़ना (host नहीं) — entry वापस
  Future<String?> leave() async {
    final r = room;
    if (r == null || me == null) return null;
    if (r.state != 'lobby' || r.host == me) return 'lt_cant_leave';
    try {
      await db.commit([
        WriteOp.delete(_p('loot', r.id, 'lootP', me)),
        WriteOp.update(_p('loot', r.id), {'players': ArrayRemove([me]), 'pot': Increment(-r.entry)}),
      ]);
    } on CloudError catch (e) {
      return _err(e);
    }
    _credit(r.id, r.entry);
    await close();
    return null;
  }

  /// host: लॉबी में रद्द — सबको entry वापस
  Future<String?> cancel() async {
    final r = room;
    if (r == null || r.state != 'lobby' || r.host != me) return null;
    try {
      await db.commit([
        WriteOp.update(_p('loot', r.id), {'state': 'done', 'pay': lootRefund(r.players, r.entry), 'endAt': const ServerTime(), 'why': 'cancel'}),
      ]);
    } on CloudError catch (e) {
      return _err(e);
    }
    return null;
  }

  Future<String?> setReady(bool v) => _updateMe({'ready': v});
  // v0.3.7: टीम बदलते ही फिर भी तैयार (अलग "तैयार" क़दम नहीं)
  Future<String?> setTeam(String t) => _updateMe({'team': t, 'ready': true});

  Future<String?> _updateMe(Map<String, Object?> m) async {
    final r = room;
    if (r == null || me == null) return null;
    try {
      await db.commit([WriteOp.update(_p('loot', r.id, 'lootP', me), m)]);
      return null;
    } on CloudError catch (e) {
      return _err(e);
    }
  }

  /// v0.3.7: कोई भी खिलाड़ी (सिर्फ़ host नहीं) — कम-से-कम 2 मौजूद, दोनों टीमें बराबर, सब तैयार → शुरू
  Future<String?> start() async {
    final r = room;
    if (r == null || me == null || !r.players.contains(me)) return null;
    if (!canStart) return 'lt_not_ready';
    try {
      await db.commit([WriteOp.update(_p('loot', r.id), {'state': 'live', 'startAt': const ServerTime()})]);
      return null;
    } on CloudError catch (e) {
      return _err(e);
    }
  }

  /// शुरू हो सकता है? 2 या 4 खिलाड़ी (4 वाले कमरे में 2 भी), दोनों टीमें बराबर, सब तैयार (आते ही अपने-आप)
  bool get canStart => startBlock == null;

  /// क्यों नहीं (null = शुरू कर सकते हैं): 'wait' (दोस्त नहीं आया) · 'odd' (3 खिलाड़ी/टीमें बराबर नहीं) · 'ready' (कोई तैयार नहीं)
  String? get startBlock {
    final r = room;
    if (r == null || r.state != 'lobby') return 'wait';
    if (r.players.length < 2) return 'wait';
    if (r.players.length != 2 && r.players.length != 4) return 'odd';
    final ps = [for (final u in r.players) players[u]];
    if (ps.any((p) => p == null)) return 'wait';
    final a = ps.where((p) => p!.team == 'A').length;
    if (a * 2 != ps.length) return 'odd';
    if (ps.any((p) => !p!.ready)) return 'ready';
    return null;
  }

  /// किसे बुलाया (इसी फ़ोन में, कमरे के हिसाब से) — "फिर याद दिलाएँ" के लिए
  Map<String, String> invitedIn(String rid) => {for (final e in ((localRoom(rid)['inv'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'};

  /// बुलाए गए पर अभी कमरे में नहीं / तैयार नहीं
  Map<String, String> get waitingFor {
    final r = room;
    if (r == null) return const {};
    return {
      for (final e in invitedIn(r.id).entries)
        if (!r.players.contains(e.key) || players[e.key]?.ready != true) e.key: e.value,
    };
  }

  /// "फिर याद दिलाएँ": उसी न्योते का समय नया (नियम v0.3.7: 20 s में एक; push फिर से — lootInviteW)
  Future<String?> remind(String uid, String name) => invite(uid, name: name, again: true);

  // ------------------------------------------------------------ न्योता
  Future<String?> invite(String uid, {String? name, bool again = false}) async {
    if (cloud.isMinor) return 'cl_minor';
    final r = room;
    if (r == null || r.host != me) return 'lt_host_only';
    try {
      await db.commit([
        WriteOp.set(_p('lootInv', uid, 'list', r.id), {
          'from': me, 'name': cloud.username ?? '', 'code': r.code, 'mode': lootModeId(r.mode), 'entry': r.entry, 'exp': r.exp, 'at': const ServerTime(),
        }),
      ]);
    } on CloudError catch (e) {
      logCloudError(again ? 'loot.remind' : 'loot.invite', e);
      return e.code == 'permission-denied' ? (again ? 's7_lt_remind_wait' : 'lt_inv_friends') : _err(e);
    }
    final lr = localRoom(r.id);
    _putRoom(r.id, {...lr, 'inv': {...invitedIn(r.id), uid: name ?? ''}});
    if (!again) unawaited(TickerService.of(cloud).post('loot', otherUid: uid, otherName: name));
    notifyListeners();
    return null;
  }

  Future<List<LootInvite>> invites() async {
    if (!cloud.signedIn || me == null) return const [];
    try {
      final ds = await db.query(Q(_p('lootInv', me, 'list'), limit: 10));
      return [
        for (final d in ds)
          if ((d.data['exp'] as DateTime?)?.isAfter(_now) ?? false)
            LootInvite(rid: d.id, from: '${d.data['from']}', name: '${d.data['name']}', code: '${d.data['code']}', mode: lootModeFrom('${d.data['mode']}'), entry: (d.data['entry'] as num).toInt()),
      ];
    } on CloudError {
      return const [];
    }
  }

  /// v0.3.6: NotifyService का listener भरता है — ध्यान-popup (ऐप खुला हो तो सीधे सामने)
  List<LootInvite> pending = const [];
  void applyInvites(List<Doc> ds) {
    pending = [
      for (final d in ds)
        if ((d.data['exp'] as DateTime?)?.isAfter(_now) ?? false)
          LootInvite(rid: d.id, from: '${d.data['from']}', name: '${d.data['name']}', code: '${d.data['code']}', mode: lootModeFrom('${d.data['mode']}'), entry: (d.data['entry'] as num? ?? 0).toInt()),
    ];
    notifyListeners();
  }

  Future<void> dropInvite(String rid) async {
    pending = [for (final x in pending) if (x.rid != rid) x];
    notifyListeners();
    try {
      await db.commit([WriteOp.delete(_p('lootInv', me, 'list', rid))]);
    } on CloudError {/* कोई बात नहीं */}
  }

  // ------------------------------------------------------------ चालू कमरा (listeners सिर्फ़ इसी पर)
  String? rid;
  LootRoom? room;
  Map<String, LootPlayer> players = {};
  List<LootQ> qs = [];
  List<LootA> as = [];
  final List<StreamSubscription<Object?>> _subs = [];
  Timer? _tick;
  DateTime? _seenWrite;

  /// घड़ी-मिलान: सर्वर − फ़ोन (कई नमूने, सबसे छोटा round-trip; "मैं हूँ" भी नमूना बनता है)
  late final ClockSyncService clock = ClockSyncService(probe: _probe, localNow: () => _now.millisecondsSinceEpoch);
  int? _beatT0, _beatT1;

  Future<int> _probe(void Function() onAck) async {
    final p = _p('clock', me);
    await db.commit([WriteOp.set(p, {'t': const ServerTime()})]);
    onAck();
    final t = (await db.get(p))?['t'];
    if (t is! DateTime) throw const CloudError('other', 'no server time');
    return t.millisecondsSinceEpoch;
  }

  Duration get serverOffset => Duration(milliseconds: clock.sync.offsetMs);
  DateTime get serverNow => _now.add(serverOffset);

  /// सवाल सब फ़ोन पर इसी पल (सर्वर-समय q.at + 1 s) दिखे — धीमे नेटवर्क वाला फ़ोन भी तब तक पा लेता है
  static const showLead = Duration(milliseconds: 1000);

  /// यह सवाल अभी दिखे? (मेरी टीम ने पूछा हो तो तुरंत — हम उत्तर नहीं देते)
  bool shown(LootQ q) {
    if (q.revealed) return true;
    if (room?.mode == LootMode.qa && q.team == myTeam) return true;
    final at = q.at;
    return at != null && !serverNow.isBefore(at.add(showLead));
  }
  LootResult? result;
  List<LootCard> cards = [];
  int? cardsFor;
  DateTime? cardsAt;
  bool _acting = false;

  LootPlayer? get mine => me == null ? null : players[me];
  String get myTeam => mine?.team ?? 'A';
  bool get isHost => room?.host == me;

  List<LootSeat> get seats => [for (final u in room?.players ?? const <String>[]) LootSeat(u, players[u]?.team ?? 'A')];

  LootView get view {
    final v = lootView(
      state: room?.state ?? 'lobby',
      mode: room?.mode ?? LootMode.qa,
      nq: room?.nq ?? 0,
      me: me ?? '',
      myTeam: myTeam,
      qs: [for (final q in qs) if (shown(q)) q],
      as: as,
      teams: {for (final p in players.values) p.uid: p.team},
    );
    // सवाल-जवाब: सही उत्तर कुछ देर दिखाकर अगली बारी (मेरी टीम → कार्ड; सामने वाली → इंतज़ार)
    if (v.phase == LootPhase.revealed && room?.mode == LootMode.qa && v.current != null) {
      final since = v.current!.closedAt;
      if (since != null && serverNow.difference(since) >= LootRules.showReveal) {
        return LootView(v.askTeam == myTeam ? LootPhase.myTurnAsk : LootPhase.waitAsk, current: v.current, nextIndex: v.nextIndex, askTeam: v.askTeam);
      }
    }
    return v;
  }

  /// हिसाब में गिने जाने वाले सवाल (हिसाब के समय तक खुले)
  List<LootQ> get _countedQs {
    final end = room?.endAt;
    return [for (final q in qs) if (q.revealed && (end == null || q.closedAt == null || !q.closedAt!.isAfter(end))) q];
  }

  LootTally get tally {
    final r = room!;
    return tallyLoot(mode: r.mode, seats: seats, entry: r.entry, nq: r.nq, qs: _countedQs, as: as);
  }

  Future<void> open(String id) async {
    if (rid == id) return;
    await close();
    rid = id;
    result = null;
    _beatT0 = _beatT1 = null;
    _subs.add(db.watchDoc(_p('loot', id)).listen(_onRoom, onError: (_) {}));
    _subs.add(db.watch(Q(_p('loot', id, 'lootP'), limit: 4)).listen(_onPlayers, onError: (_) {}));
    _subs.add(db.watch(Q(_p('loot', id, 'lootQ'), limit: 60)).listen(_onQs, onError: (_) {}));
    _subs.add(db.watch(Q(_p('loot', id, 'lootA'), limit: 250)).listen(_onAs, onError: (_) {}));
    if (autoDrive) _tick = Timer.periodic(const Duration(milliseconds: 250), (_) => _drive());
    unawaited(clock.ensure(samples: 4).catchError((Object _) {}));
    notifyListeners();
  }

  Future<void> close() async {
    _tick?.cancel();
    _tick = null;
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    final r = room;
    rid = null;
    room = null;
    players = {};
    qs = [];
    as = [];
    cards = [];
    cardsFor = null;
    // host: ख़त्म कमरा थोड़ी देर बाद मिटे (sweep) — बाकी फ़ोन नतीजा पढ़ लें
    if (r != null && r.state == 'done') _markDone(r.id);
  }

  void _onRoom(Map<String, dynamic>? d) {
    if (d == null) {
      room = null;
      notifyListeners();
      return;
    }
    room = LootRoom.from(rid!, d);
    if (room!.state == 'done') _onDone();
    notifyListeners();
    _drive();
  }

  void _onPlayers(List<Doc> ds) {
    final before = mine?.seen;
    players = {for (final d in ds) d.id: LootPlayer.from(d.id, d.data)};
    final after = mine?.seen;
    // अपना ही "मैं हूँ" सर्वर से लौटा: घड़ी का एक और नमूना (भेजने से "हाँ" तक का समय पता है)
    if (after != null && after != before && _beatT0 != null && _beatT1 != null) {
      clock.sync.addIfPlausible(ClockSample(_beatT0!, _beatT1!, after.millisecondsSinceEpoch));
      _beatT0 = _beatT1 = null;
    }
    notifyListeners();
    _drive();
  }

  void _onQs(List<Doc> ds) {
    qs = [for (final d in ds) LootQ.from(d.id, d.data)]..sort((a, b) => a.i.compareTo(b.i));
    notifyListeners();
    _drive();
  }

  void _onAs(List<Doc> ds) {
    as = [for (final d in ds) ?LootA.from(d.data)];
    notifyListeners();
    _drive();
  }

  // ------------------------------------------------------------ खेल चलाना (host / पूछने वाला)
  /// टेस्ट: driver का एक क़दम (autoDrive बंद हो तब भी) और उसका काम पूरा होने तक रुकें
  @visibleForTesting
  Future<void> driveOnce() async {
    _drive(force: true);
    await _pending;
  }

  Future<Object?>? _pending;

  void _drive({bool force = false}) {
    if ((!autoDrive && !force) || _acting) return;
    final r = room;
    final u = me;
    if (r == null || u == null || !r.players.contains(u)) return;
    _heartbeat();
    if (r.state != 'live') return;
    if (_checkGone()) return;
    final v = view;
    final last = qs.isEmpty ? null : qs.last;
    // खुला सवाल मेरा: पहला उत्तर आया (उसके सर्वर-समय से थोड़ा रुककर) या समय पूरा (q.at से) → खोलें
    if (last != null && !last.revealed && last.by == u) {
      final at = last.at;
      if (at == null) return; // सर्वर-समय अभी नहीं लौटा
      final first = firstAnswer(as.where((a) => a.i == last.i && (r.mode == LootMode.fff || players[a.uid]?.team != last.team)));
      final limit = r.mode == LootMode.fff ? LootRules.fffCountdown + LootRules.fffWindow : LootRules.qaWindow;
      final now = serverNow;
      if ((first != null && now.difference(first.at) >= LootRules.fffGrace) || now.difference(at) >= limit + const Duration(seconds: 1)) {
        _act(() => reveal(last.i));
      }
      return;
    }
    // सही उत्तर सब फ़ोन पर closedAt (सर्वर-समय) से 2.5 s दिखे, फिर अगला
    final since = last?.closedAt;
    final ready = last == null || (since != null && serverNow.difference(since) >= LootRules.showReveal);
    if (v.phase == LootPhase.settling) {
      if (ready && _isSettler(const {})) _act(() => settle('end'));
      return;
    }
    if (!ready) return;
    if (r.mode == LootMode.fff) {
      if (r.host == u && (last == null || last.revealed)) _act(() async => _postFff(v.nextIndex));
      return;
    }
    // सवाल-जवाब: मेरी टीम की बारी → कार्ड; 30 सेकंड में न चुना तो पहला कार्ड अपने-आप
    if ((last == null || last.revealed) && v.nextIndex < r.nq && qaAskTeam(v.nextIndex) == myTeam) {
      if (cardsFor != v.nextIndex) {
        _act(() => dealCards(v.nextIndex));
      } else if (cards.isNotEmpty && cardsAt != null && _now.difference(cardsAt!) >= LootRules.qaPickTime) {
        _act(() => sendCard(cards.first));
      }
    }
  }

  void _act(Future<Object?> Function() f) {
    _acting = true;
    _pending = Future<Object?>(() async {
      try {
        return await f();
      } catch (_) {
        return null;
      }
    }).whenComplete(() {
      _acting = false;
      notifyListeners();
    });
  }

  void _heartbeat() {
    final r = room;
    if (r == null || r.state == 'done' || me == null || players[me] == null) return;
    if (_seenWrite != null && _now.difference(_seenWrite!) < LootRules.heartbeat) return;
    _seenWrite = _now;
    final t0 = _now.millisecondsSinceEpoch;
    _beatT0 = _beatT1 = null;
    db.commit([WriteOp.update(_p('loot', r.id, 'lootP', me), {'seen': const ServerTime()})]).then((_) {
      _beatT0 = t0;
      _beatT1 = _now.millisecondsSinceEpoch;
    }).catchError((Object _) {});
  }

  /// आख़िरी ख़बर (सर्वर-समय)
  Map<String, DateTime?> lastSeen() => {
        for (final u in room?.players ?? const <String>[]) u: lastSign(u, seen: players[u]?.seen, qs: qs, as: as),
      };

  /// 60 सेकंड से बाहर (यह फ़ोन ख़ुद कभी नहीं — वह तो चल रहा है)
  Set<String> get gone => room?.state == 'live' ? (gonePlayers(lastSeen(), serverNow)..remove(me)) : const {};

  /// हिसाब कौन लिखे: host; host ग़ायब हो तो बचे हुओं में सबसे छोटा uid
  bool _isSettler(Set<String> goneSet) {
    final r = room!;
    if (!goneSet.contains(r.host)) return r.host == me;
    final present = r.players.where((p) => !goneSet.contains(p)).toList()..sort();
    return present.isNotEmpty && present.first == me;
  }

  DateTime? _goneTriedAt;

  /// 60 सेकंड का नियम — true = खेल ख़त्म किया जा रहा
  bool _checkGone() {
    final r = room!;
    // पिछली कोशिश नियमों ने नहीं मानी (घड़ी का अंतर?) — 20 सेकंड तक खेल चलने दें
    if (_goneTriedAt != null && _now.difference(_goneTriedAt!) < const Duration(seconds: 20)) return false;
    final g = gone;
    if (g.isEmpty) return false;
    final last = qs.isEmpty ? null : qs.last;
    final d = goneDecision(mode: r.mode, seats: seats, gone: g, host: r.host, pendingRevealBy: last != null && !last.revealed ? last.by : null);
    if (d == LootGoneAction.carryOn) return false;
    if (_isSettler(g)) {
      // नियम p.seen देखते हैं — वही ग़ायब बताएँ जिसका "मैं हूँ" 60 सेकंड से पुराना है
      final who = g.firstWhere((u) => players[u]?.seen == null || serverNow.difference(players[u]!.seen!) > LootRules.goneAfter, orElse: () => g.first);
      _act(() async {
        final e = await settle('left', gone: who);
        if (e != null) _goneTriedAt = _now;
        return e;
      });
    }
    return true;
  }

  // ------------------------------------------------------------ सवाल चुनना (ऐप चुनता है — छूकर भेजें, लिखना नहीं)
  Future<List<Question>> _pool(String exam, String subj) async {
    if (Flavor.lockedExam != null && exam != Flavor.lockedExam) return const []; // सिपाही-ऐप: दूसरी परीक्षा की सामग्री नहीं
    final man = await st.repo.manifest(exam);
    var subjects = man.subjects.where((s) => s.q > 0).toList();
    if (subj != 'mix') subjects = subjects.where((s) => s.id == subj).toList();
    if (subjects.isEmpty) return const [];
    final s = subjects[rnd.nextInt(subjects.length)];
    return st.repo.subjectQuestions(exam, s);
  }

  Set<String> get _used => {for (final q in qs) '${q.payload['id']}'};

  Future<LootCard?> _card(Set<String> avoid) async {
    final r = room!;
    for (var tries = 0; tries < 4; tries++) {
      final pool = (await _pool(r.exam, r.subj)).where((q) {
        final n = q.options(st.lang).length;
        return n >= 2 && n <= 5 && q.text(st.lang).trim().isNotEmpty && !avoid.contains(q.id) && q.answer >= 0 && q.answer < n;
      }).toList();
      if (pool.isEmpty) continue;
      final q = pool[rnd.nextInt(pool.length)];
      return cardFor(q);
    }
    return null;
  }

  /// विकल्पों का क्रम बदलकर कार्ड (जहाँ क्रम बदलना ठीक हो — shuffle.dart)
  LootCard cardFor(Question q) {
    final n = (q.oHi ?? q.oEn ?? const []).length;
    final perm = optionPermutation(n, questionLock(q), rnd.nextInt(1 << 30));
    final p = q.permuted(perm);
    final t = <String, dynamic>{
      'id': p.id, 's': p.subject, 'c': ?p.chapter, 't': ?p.topic, 'q': ?p.qHi, 'qe': ?p.qEn, 'o': ?p.oHi, 'oe': ?p.oEn,
      'qt': p.qt, 'df': p.df, 'img': ?p.img, if (p.timeSensitive) 'ts': 1, 'ml': ?p.ml, 'mle': ?p.mle, 'or': p.origin,
      'pl': ?p.pyqLabel, 'y': ?p.year,
    };
    return LootCard(p, t, {'e': room?.exam ?? st.exam, 'id': q.id, 'p': perm});
  }

  Future<void> dealCards(int i) async {
    cardsFor = i;
    cardsAt = _now;
    final out = <LootCard>[];
    final avoid = {..._used};
    for (var k = 0; k < LootRules.cards; k++) {
      final c = await _card(avoid);
      if (c == null) break;
      avoid.add(c.q.id);
      out.add(c);
    }
    cards = out;
    notifyListeners();
  }

  Future<void> _postFff(int i) async {
    final r = room!;
    if (i >= r.nq) return;
    final c = await _card(_used);
    if (c == null) return;
    await _post(i, c, 'H');
  }

  /// सवाल-जवाब: पूछने वाले ने कार्ड छुआ
  Future<String?> sendCard(LootCard c) async {
    final v = view;
    if (room == null || cardsFor == null || v.nextIndex != cardsFor) return null;
    final e = await _post(cardsFor!, c, myTeam);
    if (e == null) {
      cards = [];
    } else {
      // किसी और (साथी) ने पहले भेज दिया — कोई बात नहीं
      cards = [];
    }
    return e;
  }

  Future<String?> _post(int i, LootCard c, String team) async {
    final r = room!;
    final salt = lootSalt(rnd);
    final k = c.q.answer;
    // ताला पहले फ़ोन में (ऐप बंद-खुले तो भी खोल सकें)
    final lr = localRoom(r.id);
    _putRoom(r.id, {...lr, 'keys': {...((lr['keys'] as Map?) ?? const {}), '$i': [k, salt]}});
    try {
      await db.commit([
        WriteOp.set(_p('loot', r.id, 'lootQ', '$i'), {
          'by': me, 'team': team, 'h': lootHash(r.id, i, k, salt), 't': c.payload, 'ref': c.ref, 'at': const ServerTime(), 'exp': r.exp,
        }),
      ]);
      return null;
    } on CloudError catch (e) {
      return _err(e);
    }
  }

  Future<String?> reveal(int i) async {
    final r = room!;
    final key = (localRoom(r.id)['keys'] as Map?)?['$i'] as List?;
    if (key == null) return 'cl_failed';
    try {
      await db.commit([
        WriteOp.update(_p('loot', r.id, 'lootQ', '$i'), {'k': (key[0] as num).toInt(), 'salt': '${key[1]}', 'closedAt': const ServerTime()}),
      ]);
      return null;
    } on CloudError catch (e) {
      return _err(e);
    }
  }

  /// उत्तर छूना (एक बार)
  Future<String?> answer(int i, int choice) async {
    final r = room;
    if (r == null || me == null) return null;
    if (as.any((a) => a.i == i && a.uid == me)) return null;
    // Fastest Finger: घड़ी-मिलान की छोटी ग़लती से सर्वर पर 3 s से पहले न पहुँचे (नियम मना कर देते)
    final q = qs.where((x) => x.i == i).firstOrNull;
    if (r.mode == LootMode.fff && q?.at != null) {
      final early = q!.at!.add(LootRules.fffCountdown + const Duration(milliseconds: 200)).difference(serverNow);
      if (early > Duration.zero && early < const Duration(seconds: 1)) await Future<void>.delayed(early);
    }
    try {
      await db.commit([
        WriteOp.set(_p('loot', r.id, 'lootA', '${i}_$me'), {'uid': me, 'i': i, 'c': choice, 'at': const ServerTime(), 'exp': r.exp}),
      ]);
      return null;
    } on CloudError catch (e) {
      return e.code == 'permission-denied' ? 'lt_too_late' : _err(e);
    }
  }

  /// Fastest Finger: विकल्प कब खुलें — सवाल के सर्वर-समय + 3 s (नियम भी यही जाँचते हैं), सब फ़ोन पर एक ही पल
  Duration fffWait(int i) {
    final s = qs.where((q) => q.i == i).firstOrNull?.at;
    if (s == null) return LootRules.fffCountdown;
    final left = LootRules.fffCountdown - serverNow.difference(s);
    return left.isNegative ? Duration.zero : left;
  }

  /// उत्तर की बची घड़ी (सवाल के सर्वर-समय से)
  Duration timeLeft(LootQ q) {
    final s = q.at ?? serverNow;
    final total = room?.mode == LootMode.fff ? LootRules.fffCountdown + LootRules.fffWindow : LootRules.qaWindow;
    final left = total - serverNow.difference(s);
    return left.isNegative ? Duration.zero : left;
  }

  Duration get pickLeft {
    if (cardsAt == null) return LootRules.qaPickTime;
    final left = LootRules.qaPickTime - _now.difference(cardsAt!);
    return left.isNegative ? Duration.zero : left;
  }

  // ------------------------------------------------------------ हिसाब (एक बार; नियम जोड़ = पॉट जाँचते हैं)
  Future<String?> settle(String why, {String? gone}) async {
    final r = room!;
    if (r.state != 'live') return null;
    final pay = lootPayout(seats, tally);
    if (!payoutConserves(pay, r.pot)) return 'cl_failed';
    try {
      await db.commit([
        WriteOp.update(_p('loot', r.id), {'state': 'done', 'pay': pay, 'endAt': const ServerTime(), 'why': why, 'gone': ?gone}),
      ]);
      return null;
    } on CloudError catch (e) {
      return _err(e);
    }
  }

  void _credit(String id, int amount) {
    final lr = localRoom(id);
    if (lr['credited'] == true) return;
    final paid = (lr['paid'] as num? ?? 0).toInt();
    st.coins.lootPayout(amount, paid, ref: id);
    _putRoom(id, {...lr, 'credited': true, 'got': amount});
  }

  /// ख़त्म: इस फ़ोन का हिसाब (एक बार)। host का हिसाब अलग हो तो सवाल/उत्तर फिर से पढ़कर दोबारा; फिर भी अलग → अपना हिसाब + चेतावनी
  String? _doneFor;

  Future<void> _onDone() async {
    final r = room!;
    if (_doneFor == r.id) return;
    _doneFor = r.id;
    final lr = localRoom(r.id);
    final paid = (lr['paid'] as num? ?? r.entry).toInt();
    final st0 = seats;
    var mismatch = false;
    var mineGets = r.pay[me] ?? 0;
    var steps = const <LootStep>[];
    if (r.why != 'cancel') {
      LootTally calc(List<LootQ> qq, List<LootA> aa) => tallyLoot(
          mode: r.mode, seats: st0, entry: r.entry, nq: r.nq, as: aa,
          qs: [for (final q in qq) if (q.revealed && (r.endAt == null || q.closedAt == null || !q.closedAt!.isAfter(r.endAt!))) q]);
      var t = calc(qs, as);
      var own = lootPayout(st0, t);
      if (!_samePay(own, r.pay)) {
        try {
          final qd = await db.query(Q(_p('loot', r.id, 'lootQ'), limit: 60));
          final ad = await db.query(Q(_p('loot', r.id, 'lootA'), limit: 250));
          final qq = [for (final d in qd) LootQ.from(d.id, d.data)]..sort((a, b) => a.i.compareTo(b.i));
          final aa = [for (final d in ad) ?LootA.from(d.data)];
          if (rid == r.id) {
            qs = qq;
            as = aa;
          }
          t = calc(qq, aa);
          own = lootPayout(st0, t);
        } on CloudError {/* जो है उसी से */}
      }
      steps = t.steps;
      if (!_samePay(own, r.pay)) {
        mismatch = true;
        mineGets = own[me] ?? 0;
      }
    }
    if (lr['credited'] != true && lr.isNotEmpty) {
      _credit(r.id, mineGets);
      _addHistory({'rid': r.id, 'at': _now.millisecondsSinceEpoch, 'mode': lootModeId(r.mode), 'entry': r.entry, 'got': mineGets, 'net': mineGets - paid, 'why': r.why});
    }
    if (rid == r.id) result = LootResult(pay: r.pay, paid: paid, mine: mineGets, why: r.why ?? 'end', steps: steps, mismatch: mismatch);
    notifyListeners();
  }

  static bool _samePay(Map<String, int> a, Map<String, int> b) => a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  void _markDone(String id) {
    final lr = localRoom(id);
    if (lr.isEmpty) return;
    _putRoom(id, {...lr, 'doneAt': lr['doneAt'] ?? _now.millisecondsSinceEpoch});
  }

  // ------------------------------------------------------------ सफ़ाई (Coin Loot खुलने पर)
  /// host: ख़त्म कमरे 30 मिनट बाद मिटें। जिनका कमरा ग़ायब हो गया (समय बीता) और नतीजा नहीं जुड़ा — entry वापस।
  Future<void> sweep() async {
    if (!cloud.signedIn || me == null) return;
    for (final e in _rooms().entries) {
      final lr = (e.value as Map).cast<String, dynamic>();
      final at = DateTime.fromMillisecondsSinceEpoch((lr['at'] as num? ?? 0).toInt());
      final done = lr['credited'] == true;
      final age = _now.difference(at);
      if (done && lr['host'] != true) continue;
      if (done && lr['cleaned'] == true) continue;
      if (!done && age < const Duration(minutes: 30)) continue;
      try {
        final d = await db.get(_p('loot', e.key));
        if (d == null) {
          if (!done) _credit(e.key, (lr['paid'] as num? ?? 0).toInt()); // कमरा मिट गया, नतीजा नहीं मिला
          _putRoom(e.key, {...localRoom(e.key), 'cleaned': true});
          continue;
        }
        final r = LootRoom.from(e.key, d);
        if (r.state == 'done' && !done) {
          // ऐप बंद था जब खेल ख़त्म हुआ — सर्वर का हिसाब (जोड़ = पॉट, नियम जाँच चुके)
          final got = r.pay[me] ?? 0;
          _credit(e.key, got);
          _addHistory({'rid': r.id, 'at': _now.millisecondsSinceEpoch, 'mode': lootModeId(r.mode), 'entry': r.entry, 'got': got,
            'net': got - (lr['paid'] as num? ?? r.entry).toInt(), 'why': r.why});
        }
        if (lr['host'] == true && r.state == 'done' && (r.endAt == null || _now.difference(r.endAt!) >= const Duration(minutes: 30))) {
          await cleanup(r);
        } else if (r.exp != null && r.exp!.isBefore(_now)) {
          await cleanup(r);
        }
      } on CloudError {
        continue;
      }
    }
  }

  /// कमरे के सब दस्तावेज़ मिटाएँ (host, ख़त्म होने के बाद; या समय बीतने पर कोई भी)
  Future<void> cleanup(LootRoom r) async {
    try {
      final docs = <String>[];
      for (final c in ['lootQ', 'lootA', 'lootP']) {
        for (final d in await db.query(Q(_p('loot', r.id, c), limit: 250))) {
          docs.add(_p('loot', r.id, c, d.id));
        }
      }
      await db.commit([for (final p in docs) WriteOp.delete(p), WriteOp.delete(_p('lootCodes', r.code)), WriteOp.delete(_p('loot', r.id))]);
      _putRoom(r.id, {...localRoom(r.id), 'cleaned': true});
    } on CloudError {/* अगली बार */}
  }
}

/// खाता मिटाते समय: मेरे Coin Loot न्योते (मेरे नाम के कमरे समय बीतने पर अपने-आप मिटते हैं)
Future<void> deleteMyLootData(DocStore db, String uid) async {
  final inv = await db.query(Q('lootInv/$uid/list', limit: 100));
  if (inv.isNotEmpty) await db.commit([for (final d in inv) WriteOp.delete('lootInv/$uid/list/${d.id}')]);
}
