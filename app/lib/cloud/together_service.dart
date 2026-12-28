// v0.3.2 (निदेशक): "दोस्त बना लिया, अब साथ पढ़ें कैसे?" — मित्र-पत्रक (friend sheet) और "साथ पढ़ाई"।
//
// • friendStatus/{uid} — सिर्फ़ आपसी मित्र पढ़ सकते हैं (नियम: उनकी मित्र-सूची में मैं 'ok'): अभी पढ़ रहा/नहीं,
//   विषय का नाम (सेटिंग "दोस्तों को दिखाएँ कि मैं क्या पढ़ रहा हूँ" बंद = ख़ाली), आज के मिनट, लगातार दिन,
//   आख़िरी बार, साथ-पढ़ाई का ग्रुप + उसके मिनट। कोई अंक/प्रतिशत नहीं। presence के साथ ही लिखा जाता है
//   (हर 4 मिनट, सिर्फ़ जब पढ़ाई गिनी जा रही हो) — Spark का बजट वही।
// • साथ पढ़ाई = 2 लोगों का स्टडी-ग्रुप (पहले से हो तो वही; नहीं तो नया) + groups/{gid}/together/s (टॉपिक, स्थिति) +
//   मित्र को न्योता togetherInv/{uid}/list/{gid} (Coin Loot के lootInv जैसा; सिर्फ़ आपसी मित्र भेज सकें)।
//   दोनों Study Room में एक-दूसरे का टाइमर देखते हैं (मित्र के friendStatus से; बीच का समय अनुमान से बढ़ता),
//   चैट = ग्रुप की मौजूदा चैट (2 मिनट में 1 संदेश)।
import '../core/safe_notifier.dart';
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/storage.dart';
import 'cloud_service.dart';
import 'doc_store.dart';
import 'sync_logic.dart';
import 'ticker_service.dart';

/// मित्र की "अभी" वाली जानकारी (friendStatus) — सिर्फ़ आपसी मित्रों को
class FriendStatus {
  const FriendStatus({this.subj = '', this.subjEn = '', this.studying = false, this.todayMin = 0, this.day = '', this.lastActive, this.tg = '', this.tgMin = 0, this.streak = 0});
  final String subj, subjEn, day, tg;
  final bool studying;
  final int todayMin, tgMin, streak;
  final DateTime? lastActive;

  static FriendStatus from(Map<String, dynamic> d) => FriendStatus(
        subj: '${d['subj'] ?? ''}',
        subjEn: '${d['subjE'] ?? ''}',
        studying: d['studying'] == true,
        todayMin: (d['todayMin'] as num? ?? 0).toInt(),
        day: '${d['day'] ?? ''}',
        lastActive: d['lastActive'] as DateTime?,
        tg: '${d['tg'] ?? ''}',
        tgMin: (d['tgMin'] as num? ?? 0).toInt(),
        streak: (d['streak'] as num? ?? 0).toInt(),
      );

  /// "अभी पढ़ रहा है" — आख़िरी heartbeat presence-खिड़की (6 मिनट) के अंदर
  bool liveAt(DateTime now) => studying && lastActive != null && now.difference(lastActive!) <= CloudBudget.presenceWindow;

  /// आज के मिनट (दूसरे दिन का पुराना आँकड़ा = 0)
  int todayAt(DateTime now) => day == dayKey(now) ? todayMin : 0;

  String subject(String lang) => lang == 'en' && subjEn.isNotEmpty ? subjEn : subj;
}

/// मित्र-पत्रक का पूरा रूप
class FriendCard {
  const FriendCard({required this.row, this.level = 0, this.district = '', this.equipped = const [], this.status, this.myWeek, this.theirWeek});
  final FriendRow row;
  final int level;
  final String district;
  final List<String> equipped;
  final FriendStatus? status;

  /// इस सप्ताह के सिक्के (लीडरबोर्ड की entry से; null = नहीं मिली)
  final int? myWeek, theirWeek;
}

class TogetherInvite {
  const TogetherInvite({required this.gid, required this.from, required this.name, required this.topic, required this.topicId, required this.exam, this.at});
  final String gid, from, name, topic, topicId, exam;
  final DateTime? at;
}

/// चालू/पिछली साथ-पढ़ाई (इस फ़ोन में याद)
class TogetherSession {
  const TogetherSession({required this.gid, required this.partner, required this.partnerName, required this.topic, required this.topicId, required this.exam,
      required this.host, required this.startMs, required this.startStudySec, this.state = 'invited'});
  final String gid, partner, partnerName, topic, topicId, exam, state;
  final bool host;
  final int startMs, startStudySec;

  Map<String, Object?> toJson() => {
        'g': gid, 'p': partner, 'pn': partnerName, 't': topic, 'ti': topicId, 'e': exam, 'h': host, 's': startMs, 'ss': startStudySec, 'st': state,
      };
  static TogetherSession? fromJson(Object? j) => j is Map
      ? TogetherSession(
          gid: '${j['g']}',
          partner: '${j['p']}',
          partnerName: '${j['pn'] ?? ''}',
          topic: '${j['t'] ?? ''}',
          topicId: '${j['ti'] ?? ''}',
          exam: '${j['e'] ?? ''}',
          host: j['h'] == true,
          startMs: (j['s'] as num? ?? 0).toInt(),
          startStudySec: (j['ss'] as num? ?? 0).toInt(),
          state: '${j['st'] ?? 'invited'}')
      : null;
  TogetherSession copyWith({String? state}) => TogetherSession(
      gid: gid, partner: partner, partnerName: partnerName, topic: topic, topicId: topicId, exam: exam, host: host, startMs: startMs, startStudySec: startStudySec, state: state ?? this.state);
}

/// साथ-पढ़ाई का सार (दोनों को)
class TogetherSummary {
  const TogetherSummary({required this.partnerName, required this.topic, required this.myMin, required this.partnerMin, required this.totalMin});
  final String partnerName, topic;
  final int myMin, partnerMin, totalMin;
}

final _inst = Expando<TogetherService>();

class TogetherService extends ChangeNotifier with SafeNotifier {
  TogetherService._(this.cloud);
  static TogetherService of(CloudService c) => _inst[c] ??= TogetherService._(c);
  final CloudService cloud;
  AppState get st => cloud.st;
  DocStore get db => cloud.store!;
  String? get me => cloud.uid;
  DateTime get _now => st.now;
  String _p(String a, [String? b, String? c, String? d, String? e]) => [a, ?b, ?c, ?d, ?e].join('/');

  /// न्योते कितनी देर मान्य
  static const inviteLife = Duration(hours: 2);

  /// न्योता-डिब्बा कितनी बार देखें (presence जैसा)
  static const inboxEvery = Duration(minutes: 4);

  // ------------------------------------------------------------ इस फ़ोन में
  static const localKey = 'oprep_together_v1';

  /// खाते के हिसाब से अलग (एक फ़ोन पर दूसरा Google खाता = अलग साथी/सत्र)
  static String keyFor(String? uid) => '$localKey.${uid ?? ''}';
  Map<String, dynamic> get _local => st.store.read(keyFor(me)) ?? {};
  void _save(Map<String, dynamic> m) => st.store.write(keyFor(me), m);

  TogetherSession? get session => TogetherSession.fromJson(_local['cur']);
  bool get active => session != null && session!.state != 'done';
  Set<String> get blocked => {for (final x in (_local['bl'] as List? ?? const [])) '$x'};

  /// इस सत्र में मेरे मिनट
  int get myMin {
    final s = session;
    if (s == null) return 0;
    return ((st.tracker.totalSeconds - s.startStudySec).clamp(0, 1 << 30)) ~/ 60;
  }

  // ------------------------------------------------------------ मेरी "अभी" वाली जानकारी (friendStatus)
  /// अभी जिस विषय पर हूँ (आख़िरी खुला टॉपिक) — (हिंदी, English)
  (String, String) _currentSubject() {
    final lt = st.progress.lastTopic?.split('|');
    if (lt == null || lt.length < 2) return ('', '');
    final t = st.repo.manifestIfLoaded(lt[0])?.topicById[lt[1]];
    if (t == null) return ('', '');
    final sub = t.chapter.subject;
    return (sub.name('hi'), sub.name('en'));
  }

  Map<String, Object?> statusDoc({required bool studying}) {
    final (hi, en) = st.shareStudying ? _currentSubject() : ('', '');
    final s = session;
    return {
      'subj': hi.length > 40 ? hi.substring(0, 40) : hi,
      'subjE': en.length > 40 ? en.substring(0, 40) : en,
      'studying': studying,
      'todayMin': (st.tracker.todaySeconds ~/ 60).clamp(0, 1440),
      'day': dayKey(_now),
      'streak': st.streak.clamp(0, 5000),
      // ख़त्म होने के बाद भी आख़िरी सत्र का ग्रुप + अंतिम मिनट (मित्र के सार के लिए) — नया सत्र आने तक
      'tg': s?.gid ?? '',
      'tgMin': s == null ? 0 : (s.state == 'done' ? ((_local['fm'] as num?)?.toInt() ?? 0) : myMin).clamp(0, 1440),
      'lastActive': const ServerTime(),
    };
  }

  DateTime? _lastStatusWrite, _lastInbox;

  /// CloudService.tick से (हर 30 s): पढ़ाई गिनी जा रही हो तो हर 4 मिनट एक लिखाई; न्योते हर 4 मिनट
  Future<void> tick({required bool studying}) async {
    if (!cloud.signedIn || me == null) return;
    if (studying && (_lastStatusWrite == null || _now.difference(_lastStatusWrite!) >= CloudBudget.presenceEvery)) {
      await writeStatus(studying: true);
    }
    if (_lastInbox == null || _now.difference(_lastInbox!) >= inboxEvery) {
      await checkInbox();
    }
    if (active) await refreshSession();
    watchHostSession(); // ऐप दोबारा खुला और न्योता अभी बाकी — सुनना फिर से
  }

  Future<String?> writeStatus({bool studying = true}) async {
    if (!cloud.signedIn || me == null) return 'cl_not_signed';
    _lastStatusWrite = _now;
    try {
      await db.commit([WriteOp.set(_p('friendStatus', me!), statusDoc(studying: studying))]);
      return null;
    } on CloudError catch (e) {
      logCloudError('together.status', e);
      return cloudErrorKey(e);
    }
  }

  // ------------------------------------------------------------ मित्र की जानकारी
  Future<FriendStatus?> statusOf(String uid) async {
    try {
      final d = await db.get(_p('friendStatus', uid));
      return d == null ? null : FriendStatus.from(d);
    } on CloudError {
      return null;
    }
  }

  /// सूची की हर पंक्ति के लिए (सिर्फ़ 'ok' मित्र; एक-एक read)
  Future<Map<String, FriendStatus>> statuses(List<FriendRow> rows) async {
    final out = <String, FriendStatus>{};
    for (final f in rows.where((f) => f.status == 'ok')) {
      final s = await statusOf(f.uid);
      if (s != null) out[f.uid] = s;
    }
    return out;
  }

  Future<FriendCard> card(FriendRow f) async {
    Map<String, dynamic>? u;
    try {
      u = await db.get(_p('users', f.uid));
    } on CloudError {
      u = null;
    }
    final status = f.status == 'ok' ? await statusOf(f.uid) : null;
    final week = weekKeyIST(_now);
    final exams = [st.exam, for (final x in (u?['exams'] as List? ?? const [])) '$x'];
    int? mine, theirs;
    for (final ex in exams.toSet()) {
      try {
        final t = await db.get(_p('boards', boardWeekly(ex, week), 'entries', f.uid));
        if (t == null) continue;
        theirs = (t['coins'] as num?)?.toInt();
        final m = await db.get(_p('boards', boardWeekly(ex, week), 'entries', me!));
        mine = (m?['coins'] as num?)?.toInt() ?? 0;
        break;
      } on CloudError {
        break;
      }
    }
    if (theirs == null) {
      theirs = 0;
      mine = cloud.weekCoins(weekKeyIST(_now));
    }
    return FriendCard(
      row: f,
      level: (u?['level'] as num? ?? 0).toInt(),
      district: '${u?['district'] ?? ''}',
      equipped: [for (final x in (u?['equipped'] as List? ?? const [])) '$x'],
      status: status,
      myWeek: mine,
      theirWeek: theirs,
    );
  }

  // ------------------------------------------------------------ साथ पढ़ाई शुरू (मेज़बान)
  /// 2 लोगों का ग्रुप (पहले से हो तो वही; मेरा कोई ग्रुप जिसमें जगह हो तो उसमें मित्र जोड़ें; नहीं तो नया)
  Future<(String?, String?)> _groupWith(FriendRow f) async {
    final groups = await cloud.loadGroups();
    for (final g in groups) {
      if (g.members.length == 2 && g.members.contains(f.uid) && g.members.contains(me)) return (g.id, null);
    }
    for (final g in groups) {
      if (g.members.contains(f.uid) && g.members.contains(me)) return (g.id, null);
    }
    final name = '@${cloud.username ?? ''} + @${f.username}';
    final e = await cloud.createGroup(name.length > 40 ? name.substring(0, 40) : name, topic: '');
    if (e != null) return (null, e);
    final mine = cloud.groups.where((g) => g.host == me && g.name == (name.length > 40 ? name.substring(0, 40) : name) && g.members.length == 1);
    if (mine.isEmpty) return (null, 'cl_failed_code:group');
    final g = mine.last;
    final ie = await cloud.inviteByUsername(g, f.username);
    if (ie != null) return (null, ie);
    return (g.id, null);
  }

  /// null = न्योता भेजा, सत्र शुरू; वरना l10n key
  Future<String?> start(FriendRow f, {required String topic, required String topicId, required String exam}) async {
    if (cloud.isMinor) return 'cl_minor';
    if (!cloud.signedIn || me == null) return 'cl_not_signed';
    if (f.status != 'ok') return 'tg_need_friend';
    final (gid, e) = await _groupWith(f);
    if (gid == null) return e;
    try {
      await db.commit([
        WriteOp.set(_p('groups', gid, 'together', 's'), {
          'host': me, 'guest': f.uid, 'topic': _cut(topic, 60), 'topicId': _cut(topicId, 60), 'exam': exam, 'state': 'invited', 'at': const ServerTime(),
        }),
        WriteOp.set(_p('togetherInv', f.uid, 'list', gid), {
          'from': me, 'name': cloud.username ?? '', 'topic': _cut(topic, 60), 'topicId': _cut(topicId, 60), 'exam': exam, 'exp': _now.add(inviteLife), 'at': const ServerTime(),
        }),
      ]);
    } on CloudError catch (e) {
      logCloudError('together.start', e);
      return e.code == 'permission-denied' ? 'cl_rules' : cloudErrorKey(e);
    }
    _begin(TogetherSession(gid: gid, partner: f.uid, partnerName: f.username, topic: topic, topicId: topicId, exam: exam, host: true,
        startMs: _now.millisecondsSinceEpoch, startStudySec: st.tracker.totalSeconds, state: 'invited'));
    unawaited(writeStatus(studying: true));
    unawaited(TickerService.of(cloud).post('tg', otherUid: f.uid, otherName: f.username));
    watchHostSession();
    return null;
  }

  // ------------------------------------------------------------ v0.3.7 मेज़बान: दोस्त के "जुड़ें" पर तुरंत वही नोट्स
  /// सत्र 'live' होते ही (दोस्त ने स्वीकारा) — invite_popups.dart उसी टॉपिक के नोट्स खोलता है
  static void Function(TogetherSession s)? onLive;
  StreamSubscription<Map<String, dynamic>?>? _hostSub;
  String? _hostFor;

  /// मेज़बान का सत्र 'invited' हो तो सत्र-दस्तावेज़ सुनें (एक read/बदलाव; live/done होते ही बंद)
  void watchHostSession() {
    final s = session;
    if (s == null || !s.host || s.state != 'invited' || !cloud.signedIn) {
      _stopHost();
      return;
    }
    if (_hostFor == s.gid && _hostSub != null) return;
    _stopHost();
    _hostFor = s.gid;
    _hostSub = db.watchDoc(_p('groups', s.gid, 'together', 's')).listen((d) {
      final cur = session;
      if (cur == null || cur.gid != s.gid) return _stopHost();
      final state = '${d?['state'] ?? 'done'}';
      if (state == 'live' && cur.state == 'invited') {
        final live = cur.copyWith(state: 'live');
        _save({..._local, 'cur': live.toJson()});
        notifyListeners();
        _stopHost();
        onLive?.call(live);
      } else if (state == 'done') {
        _stopHost();
      }
    }, onError: (Object e) => logCloudError('together.hostWatch', e));
  }

  void _stopHost() {
    unawaited(_hostSub?.cancel());
    _hostSub = null;
    _hostFor = null;
  }

  void _begin(TogetherSession s) {
    _save({..._local, 'cur': s.toJson()});
    _summary = null;
    notifyListeners();
  }

  // ------------------------------------------------------------ न्योते (मित्र)
  List<TogetherInvite> invites = const [];

  Future<List<TogetherInvite>> checkInbox() async {
    if (!cloud.signedIn || me == null) return const [];
    _lastInbox = _now;
    try {
      final ds = await db.query(Q(_p('togetherInv', me!, 'list'), limit: 10));
      final fresh = [
        for (final d in ds)
          if (((d.data['exp'] as DateTime?)?.isAfter(_now) ?? false) && !blocked.contains('${d.data['from']}'))
            TogetherInvite(
                gid: d.id, from: '${d.data['from']}', name: '${d.data['name'] ?? ''}', topic: '${d.data['topic'] ?? ''}', topicId: '${d.data['topicId'] ?? ''}',
                exam: '${d.data['exam'] ?? ''}', at: d.data['at'] as DateTime?),
      ];
      final seen = {for (final x in (_local['seenInv'] as List? ?? const [])) '$x'};
      final newOnes = fresh.where((i) => !seen.contains('${i.gid}|${i.at?.millisecondsSinceEpoch}')).toList();
      invites = fresh;
      if (newOnes.isNotEmpty) {
        _save({..._local, 'seenInv': [...seen, for (final i in newOnes) '${i.gid}|${i.at?.millisecondsSinceEpoch}'].take(50).toList()});
        for (final i in newOnes) {
          unawaited(notifyInvite(i));
        }
      }
      notifyListeners();
      return fresh;
    } on CloudError catch (e) {
      logCloudError('together.inbox', e);
      return invites;
    }
  }

  /// फ़ोन की सूचना — सिर्फ़ तब जब छात्र सूचनाएँ पहले से दे चुका हो (कोई नई अनुमति नहीं माँगते)
  static Future<void> Function(String title, String body) notifier = _nativeNotify;
  static Future<void> _nativeNotify(String title, String body) async {
    try {
      await const MethodChannel('oprep/device').invokeMethod<bool>('notify', {'title': title, 'body': body});
    } catch (_) {/* पुराना Android / टेस्ट */}
  }

  /// v0.3.3: आख़िरी न्योते का tag (FCM वाली सूचना से मेल — एक ही सूचना दिखे)
  static String? lastTag;
  Future<void> notifyInvite(TogetherInvite i) {
    lastTag = 'tg:${i.gid}';
    return notifier(st.s.f('tg_inv_title', {'u': i.name}), st.s.f('tg_inv_body', {'t': i.topic}));
  }

  /// न्योता स्वीकार: सत्र चालू, उसी टॉपिक पर
  Future<String?> accept(TogetherInvite i) async {
    if (cloud.isMinor) return 'cl_minor';
    if (!cloud.signedIn || me == null) return 'cl_not_signed';
    try {
      await db.commit([
        WriteOp.update(_p('groups', i.gid, 'together', 's'), {'state': 'live', 'liveAt': const ServerTime()}),
        WriteOp.delete(_p('togetherInv', me!, 'list', i.gid)),
      ]);
    } on CloudError catch (e) {
      logCloudError('together.accept', e);
      return e.code == 'permission-denied' ? 'cl_rules' : cloudErrorKey(e);
    }
    invites = [for (final x in invites) if (x.gid != i.gid) x];
    _begin(TogetherSession(gid: i.gid, partner: i.from, partnerName: i.name, topic: i.topic, topicId: i.topicId, exam: i.exam, host: false,
        startMs: _now.millisecondsSinceEpoch, startStudySec: st.tracker.totalSeconds, state: 'live'));
    unawaited(writeStatus(studying: true));
    return null;
  }

  Future<void> decline(TogetherInvite i) async {
    invites = [for (final x in invites) if (x.gid != i.gid) x];
    notifyListeners();
    try {
      await db.commit([WriteOp.delete(_p('togetherInv', me!, 'list', i.gid))]);
    } on CloudError {/* अगली बार */}
  }

  // ------------------------------------------------------------ चालू सत्र
  FriendStatus? partner;
  DateTime? _partnerAt;
  TogetherSummary? _summary;
  TogetherSummary? get summary => _summary;

  /// सत्र-दस्तावेज़ + मित्र की स्थिति (Study Room खुला हो तो हर ~60 s; वरना tick के साथ)
  Future<void> refreshSession({bool force = false}) async {
    final s = session;
    if (s == null || s.state == 'done') return;
    if (!force && _partnerAt != null && _now.difference(_partnerAt!) < const Duration(seconds: 55)) return;
    _partnerAt = _now;
    try {
      final d = await db.get(_p('groups', s.gid, 'together', 's'));
      partner = await statusOf(s.partner);
      final state = '${d?['state'] ?? 'done'}';
      if (state != s.state) {
        if (state == 'done') {
          _finishLocal();
        } else {
          _save({..._local, 'cur': s.copyWith(state: state).toJson()});
        }
      }
      notifyListeners();
    } on CloudError catch (e) {
      logCloudError('together.refresh', e);
    }
  }

  /// मित्र के इस सत्र के मिनट — आख़िरी heartbeat + उसके बाद का बीता समय (अगर अभी पढ़ रहा है)
  int partnerMin() {
    final p = partner;
    final s = session;
    if (p == null || s == null || p.tg != s.gid) return 0;
    var m = p.tgMin;
    if (p.liveAt(_now) && p.lastActive != null) m += _now.difference(p.lastActive!).inMinutes.clamp(0, CloudBudget.presenceWindow.inMinutes);
    return m;
  }

  /// "ख़त्म करें" — दोनों को सार (दूसरा अगली जाँच पर 'done' देखता है)
  Future<TogetherSummary?> finish() async {
    final s = session;
    if (s == null) return null;
    try {
      await db.commit([WriteOp.update(_p('groups', s.gid, 'together', 's'), {'state': 'done', 'endAt': const ServerTime()})]);
      if (s.host) await db.commit([WriteOp.delete(_p('togetherInv', s.partner, 'list', s.gid))]);
    } on CloudError catch (e) {
      logCloudError('together.finish', e);
    }
    return _finishLocal();
  }

  TogetherSummary _finishLocal() {
    final s = session!;
    final mine = myMin;
    final sum = TogetherSummary(partnerName: s.partnerName, topic: s.topic, myMin: mine, partnerMin: partnerMin(), totalMin: ((_now.millisecondsSinceEpoch - s.startMs) ~/ 60000).clamp(0, 1 << 20));
    _summary = sum;
    _save({..._local, 'cur': s.copyWith(state: 'done').toJson(), 'fm': mine, 'last': {'p': sum.partnerName, 't': sum.topic, 'm': sum.myMin, 'pm': sum.partnerMin, 'tm': sum.totalMin}});
    unawaited(writeStatus(studying: st.tracker.counting));
    notifyListeners();
    return sum;
  }

  void clearSummary() {
    _summary = null;
    _save({..._local}..remove('cur'));
    notifyListeners();
  }

  // ------------------------------------------------------------ रोकें
  Future<void> block(FriendRow f, {bool report = false}) async {
    final bl = {...blocked, f.uid};
    _save({..._local, 'bl': bl.toList()});
    await cloud.removeFriend(f);
    if (report) await cloud.report(kind: 'friend', target: f.uid, text: '@${f.username}');
    notifyListeners();
  }

  /// रोक हटाना: उसके संदेश फिर दिखें (दोस्ती अपने-आप वापस नहीं आती)
  void unblock(String uid) {
    _save({..._local, 'bl': blocked.where((x) => x != uid).toList()});
    notifyListeners();
  }

  static String _cut(String s, int n) => s.length > n ? s.substring(0, n) : s;
}
