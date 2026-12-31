// v0.3.3 सूचनाएँ — ऐप खुला/पीछे ज़िंदा हो तब Firestore listeners से फ़ोन की सूचना; ऐप बंद हो तब FCM (push_service.dart,
// Cloud Functions firebase/functions — Blaze के बाद)। दोनों एक ही "tag" से सूचना बनाते हैं, इसलिए Android एक ही दिखाता है।
// • प्रकार: चुनौती · दोस्ती · साथ पढ़ाई · स्टडी ग्रुप · Coin Loot — हर प्रकार का अपना switch (सेटिंग), बंद = न
//   फ़ोन की सूचना, न push (push-doc के `off` में भी)।
// • Android 13+ अनुमति (POST_NOTIFICATIONS) सिर्फ़ सही मौक़े पर (पहला निवेदन/चुनौती, या सेटिंग का बटन), पूरे वाक्य के
//   कारण के साथ। मना = ऐप पहले जैसा चलता है, बस फ़ोन की सूचना नहीं।
// • पहले देखी सूचनाएँ इसी फ़ोन में याद (seen) — दोबारा नहीं; 48 घंटे से पुरानी घटना पर सूचना नहीं।
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show ValueNotifier, visibleForTesting;
import 'package:flutter/widgets.dart' show WidgetsBinding, AppLifecycleState;

import '../core/app_state.dart';
import '../core/l10n.dart' show S;
import 'cloud_service.dart';
import 'coinloot_service.dart';
import 'doc_store.dart';
import 'inbox_service.dart';
import 'live_logic.dart';
import 'live_service.dart';
import 'mod_service.dart';
import 'qa_service.dart';
import 'ticker_service.dart';
import 'together_service.dart';

/// सूचना के प्रकार (= Android channel, = सेटिंग switch, = push-doc `off` के नाम)
const notifyTypes = ['challenge', 'friend', 'together', 'group', 'loot'];

/// फ़ोन तक सूचना पहुँचाने वाला (असली = MethodChannel; टेस्ट = नक़ली)
abstract class NotifyPort {
  /// [live] = दोस्त का लाइव चैलेंज: ऊँची प्राथमिकता, "स्वीकार करें" बटन सीधे सूचना पर, [expiresMs] बाद अपने-आप हटे
  Future<bool> post({required String type, required String tag, required String title, required String body, LiveNotice? live, Map<String, String>? go});

  /// 'granted' | 'denied' | 'ask' (अभी पूछा नहीं, Android 13+) | 'na' (Android 12 या पुराना — अनुमति नहीं चाहिए)
  Future<String> permission();
  Future<void> request();
}

class ChannelNotifyPort implements NotifyPort {
  const ChannelNotifyPort();
  static const _ch = MethodChannel('oprep/device');
  @override
  Future<bool> post({required String type, required String tag, required String title, required String body, LiveNotice? live, Map<String, String>? go}) async {
    try {
      return await _ch.invokeMethod<bool>('notify', {
            'type': type, 'tag': tag, 'title': title, 'body': body, ...?go,
            if (live != null) ...{'live': live.matchId, 'accept': live.acceptLabel, 'timeout': live.timeoutMs},
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String> permission() async {
    try {
      return await _ch.invokeMethod<String>('notifStatus') ?? 'na';
    } catch (_) {
      return 'na';
    }
  }

  @override
  Future<void> request() async {
    try {
      await _ch.invokeMethod<bool>('requestNotifications');
    } catch (_) {}
  }
}

/// लाइव चैलेंज की सूचना के अतिरिक्त खाने
class LiveNotice {
  const LiveNotice({required this.matchId, required this.acceptLabel, required this.timeoutMs});
  final String matchId, acceptLabel;
  final int timeoutMs;
}

class FakeNotifyPort implements NotifyPort {
  final List<(String, String, String, String)> posted = [];
  final List<LiveNotice?> lives = [];
  String perm = 'granted';
  int requests = 0;
  final List<Map<String, String>?> gos = [];
  @override
  Future<bool> post({required String type, required String tag, required String title, required String body, LiveNotice? live, Map<String, String>? go}) async {
    gos.add(go);
    posted.add((type, tag, title, body));
    lives.add(live);
    return true;
  }

  @override
  Future<String> permission() async => perm;
  @override
  Future<void> request() async => requests++;
}

class NotifyService {
  NotifyService._(this.st);
  static NotifyService? _i;
  static NotifyService of(AppState st) => (_i != null && identical(_i!.st, st)) ? _i! : (_i = NotifyService._(st));
  final AppState st;
  static NotifyPort port = const ChannelNotifyPort();

  CloudService get cloud => st.cloud;
  DateTime get _now => st.now;
  static const recent = Duration(hours: 48);

  // ------------------------------------------------------------ सेटिंग (इसी फ़ोन में)
  static const key = 'oprep_notify_v1';
  Map<String, dynamic> get _local => st.store.read(key) ?? {};
  void _save(Map<String, dynamic> m) => st.store.write(key, m);
  Set<String> get off => {for (final x in (_local['off'] as List? ?? const [])) '$x'};
  bool enabled(String type) => !off.contains(type);
  bool get asked => _local['asked'] == true;

  void setEnabled(String type, bool on) {
    final o = off;
    on ? o.remove(type) : o.add(type);
    _save({..._local, 'off': o.toList()});
    unawaited(PushServiceHook.onPrefs?.call(o.toList()));
  }

  Set<String> get _seen => {for (final x in (_local['seen'] as List? ?? const [])) '$x'};
  void _markSeen(String k) {
    final s = [..._seen.where((x) => x != k), k];
    _save({..._local, 'seen': s.length > 300 ? s.sublist(s.length - 300) : s});
  }

  /// एक घटना → (नई हो, प्रकार चालू हो, हाल की हो) फ़ोन की सूचना। true = दिखाई गई
  Future<bool> event(String type, String eventKey, String title, String body, {DateTime? at, LiveNotice? live, Map<String, String>? go}) async {
    if (_seen.contains(eventKey)) return false;
    _markSeen(eventKey);
    if (at != null && _now.difference(at) > recent) return false;
    if (!enabled(type)) return false;
    return port.post(type: type, tag: eventKey, title: title, body: body, live: live, go: go);
  }

  /// ऐप सामने खुला है? (तब फ़ोन की सूचना नहीं — ऊपर से खिसकता पत्ता दिखता है)। टेस्ट बदल सकते हैं।
  static bool Function() foreground = () => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  // ------------------------------------------------------------ अनुमति (Android 13+)
  /// पूछना चाहिए? (Android 13+, अभी नहीं दी, पहले नहीं पूछा)
  Future<bool> shouldAsk() async => !asked && await port.permission() == 'ask';
  Future<void> request() async {
    _save({..._local, 'asked': true});
    await port.request();
  }

  void markAsked() => _save({..._local, 'asked': true});

  // ------------------------------------------------------------ listeners
  final List<StreamSubscription<Object?>> _subs = [];
  String? _for;
  Set<String> _myGroups = {};
  bool _groupsBaseline = false;

  /// login के बाद / ऐप खुलने पर (दोबारा बुलाना सुरक्षित)
  void start() {
    final me = cloud.uid;
    if (!cloud.social || me == null || cloud.store == null) {
      stop();
      return;
    }
    if (_for == me && _subs.isNotEmpty) return;
    stop();
    _for = me;
    final db = cloud.store!;
    final live = LiveService.of(cloud);
    unawaited(live.warmUp());
    // साथ-पढ़ाई के न्योते (TogetherService का अपना 4-मिनट poll) भी इसी रास्ते — switch + एक ही tag
    TogetherService.notifier = (t, b) async {
      final tag = TogetherService.lastTag ?? 'tg:${t.hashCode}:${dayKeyNow()}';
      if (foreground()) {
        _markSeen(tag);
        return;
      }
      await event('together', tag, t, b);
    };
    void onErr(Object e) => logCloudError('notify.listen', e);
    _watchReports(db, onErr);
    // v0.3.6 लाइव चैलेंज: आए न्योते → ऊपर का पत्ता (ऐप खुला) या "स्वीकार करें" वाली सूचना (ऐप पीछे)
    _subs.add(db.watch(Q('duel', where: [Where('b', '==', me)], limit: 20)).listen((ds) {
      live.applyIncoming(ds);
      final now = live.serverNow();
      for (final d in ds) {
        final m = LiveMatch.from(d.id, d.data);
        if (!m.inviteOpenAt(now)) continue;
        final tag = 'lv:${m.id}:${m.at}';
        // v0.3.7 घंटी (popup अलग से दिखता है — इसलिए ऊपर का पत्ता नहीं)
        inbox.add(
            InboxItem(id: tag, kind: InboxKind.live, title: st.s.f('nt_lv_new', {'u': m.an}), body: st.s.f('nt_lv_new_b', {'t': m.title, 'n': m.n}),
                atMs: m.at ?? _now.millisecondsSinceEpoch, go: {'open': 'live', 'mid': m.id}),
            banner: false);
        if (foreground()) {
          _markSeen(tag);
          continue;
        }
        unawaited(event('challenge', tag, st.s.f('nt_lv_new', {'u': m.an}), st.s.f('nt_lv_new_b', {'t': m.title, 'n': m.n}),
            live: LiveNotice(matchId: m.id, acceptLabel: st.s.t('lv_accept'), timeoutMs: m.inviteLeft(now))));
      }
    }, onError: onErr));
    _frPrev = null;
    _subs.add(db.watch(Q('friends/$me/list', limit: 100)).listen((ds) async {
      final prev = _frPrev;
      _frPrev = {for (final d in ds) d.id: '${d.data['status']}'};
      for (final d in ds) {
        final f = CloudService.friendRowOf(d);
        final at = d.data['at'] as DateTime?;
        final atMs = at?.millisecondsSinceEpoch ?? _now.millisecondsSinceEpoch;
        // v0.3.7 घंटी: आया निवेदन (48 घंटे तक) · मेरा भेजा निवेदन माना गया (out → ok, सिर्फ़ अभी का बदलाव)
        if (f.status == 'in' && (at == null || _now.difference(at) <= recent)) {
          inbox.add(
              InboxItem(id: 'fr:${f.uid}:in:${at?.millisecondsSinceEpoch}', kind: InboxKind.friend, title: st.s.f(f.challenge ? 'nt_fr_ch' : 'nt_fr_new', {'u': f.username}),
                  body: st.s.t('s7_in_fr_b'), atMs: atMs, go: {'open': 'friends'}),
              banner: prev != null);
        }
        if (f.status == 'ok' && prev != null && prev[f.uid] == 'out') {
          inbox.add(InboxItem(id: 'fr:${f.uid}:ok', kind: InboxKind.friend, title: st.s.f('nt_fr_ok', {'u': f.username}), body: st.s.t('nt_fr_ok_b'), atMs: atMs, go: {'open': 'friends'}));
        }
        if (f.status == 'in') {
          unawaited(event('friend', 'fr:${f.uid}:in:${at?.millisecondsSinceEpoch}', st.s.f(f.challenge ? 'nt_fr_ch' : 'nt_fr_new', {'u': f.username}),
              st.s.t(f.challenge ? 'nt_fr_ch_b' : 'nt_fr_new_b'), at: at));
        }
        if (f.status == 'ok') unawaited(event('friend', 'fr:${f.uid}:ok', st.s.f('nt_fr_ok', {'u': f.username}), st.s.t('nt_fr_ok_b'), at: at));
      }
    }, onError: onErr));
    _subs.add(db.watch(Q('lootInv/$me/list', limit: 10)).listen((ds) {
      CoinLootService.of(cloud).applyInvites(ds);
      for (final d in ds) {
        final at = d.data['at'] as DateTime?;
        final exp = d.data['exp'] as DateTime?;
        if (exp == null || exp.isAfter(_now)) {
          // "फिर याद दिलाएँ" = नया at = नई पंक्ति
          inbox.add(
              InboxItem(id: 'loot:${d.id}:${at?.millisecondsSinceEpoch}', kind: InboxKind.loot, title: st.s.f('nt_loot', {'u': '${d.data['name'] ?? ''}'}),
                  body: st.s.f('lv_loot_entry', {'e': d.data['entry'] ?? 0}), atMs: at?.millisecondsSinceEpoch ?? _now.millisecondsSinceEpoch,
                  go: {'open': 'loot', 'code': '${d.data['code'] ?? ''}', 'rid': d.id}),
              banner: false);
        }
        // ऐप सामने खुला = ध्यान-popup (invite_popups.dart); फ़ोन की सूचना नहीं
        if (foreground()) {
          _markSeen('loot:${d.id}');
          continue;
        }
        unawaited(event('loot', 'loot:${d.id}', st.s.f('nt_loot', {'u': '${d.data['name'] ?? ''}'}), st.s.t('nt_loot_b'), at: at,
            go: {'open': 'loot', 'code': '${d.data['code'] ?? ''}'}));
      }
    }, onError: onErr));
    // v0.3.6 साथ-पढ़ाई के न्योते तुरंत (पहले 4 मिनट का poll) — popup/सूचना TogetherService से
    _subs.add(db.watch(Q('togetherInv/$me/list', limit: 10)).listen((ds) {
      for (final d in ds) {
        final at = d.data['at'] as DateTime?;
        final exp = d.data['exp'] as DateTime?;
        if (exp != null && !exp.isAfter(_now)) continue;
        inbox.add(
            InboxItem(id: 'tg:${d.id}:${at?.millisecondsSinceEpoch}', kind: InboxKind.together, title: st.s.f('tg_inv_title', {'u': '${d.data['name'] ?? ''}'}),
                body: st.s.f('tg_inv_body', {'t': '${d.data['topic'] ?? ''}'}), atMs: at?.millisecondsSinceEpoch ?? _now.millisecondsSinceEpoch,
                go: {'open': 'together', 'gid': d.id}),
            banner: false);
      }
      if (ds.isNotEmpty) unawaited(TogetherService.of(cloud).checkInbox());
    }, onError: onErr));
    _groupsBaseline = false;
    _subs.add(db.watch(Q('groups', where: [Where('members', 'array-contains', me)], limit: 20)).listen((ds) {
      final now = {for (final d in ds) d.id};
      if (_groupsBaseline) {
        for (final d in ds.where((d) => !_myGroups.contains(d.id) && '${d.data['host']}' != me)) {
          unawaited(event('group', 'gr:${d.id}', st.s.f('nt_group', {'g': '${d.data['name'] ?? ''}'}), st.s.t('nt_group_b')));
          inbox.add(InboxItem(id: 'gr:${d.id}', kind: InboxKind.group, title: st.s.f('nt_group', {'g': '${d.data['name'] ?? ''}'}), body: st.s.t('nt_group_b'),
              atMs: _now.millisecondsSinceEpoch, go: {'open': 'group', 'gid': d.id}));
        }
      }
      _myGroups = now;
      _groupsBaseline = true;
      cloud.applyGroups(ds);
      _watchGroupMessages(db, me, {for (final d in ds) d.id: '${d.data['name'] ?? ''}'});
    }, onError: onErr));
  }

  /// केवल संचालक के फ़ोन पर: नई रिपोर्ट → घंटी, ऊपर का पत्ता, और ऐप पीछे हो तो फ़ोन की सूचना
  void _watchReports(DocStore db, void Function(Object) onErr) {
    if (!ModService.allowed(cloud)) return;
    unawaited(ModService(cloud).registerForPush());
    _subs.add(db.watch(const Q('reports', orderBy: 'at', desc: true, limit: 10)).listen((ds) {
      final open = [for (final d in ds) ModReport.from(d)].where((r) => r.done == null && r.at != null && _now.difference(r.at!) < recent).toList();
      for (final r in open) {
        final title = st.s.t('md_new'), body = modWhy(st.s, r), tag = 'rp:${r.id}';
        final added = inbox.add(InboxItem(id: tag, kind: InboxKind.report, title: title, body: body, atMs: r.at!.millisecondsSinceEpoch, go: const {'open': 'mod'}),
            banner: foreground() && r == open.first);
        if (added && !foreground()) unawaited(event('group', tag, title, body, at: r.at, go: const {'open': 'mod'}));
      }
    }, onError: onErr));
  }

  String dayKeyNow() => '${_now.year}-${_now.month}-${_now.day}';

  InboxService get inbox => InboxService.of(st);
  Map<String, String>? _frPrev;

  // ------------------------------------------------------------ v0.3.7 स्टडी-ग्रुप के संदेश (हर ग्रुप का सबसे नया एक)
  final Map<String, StreamSubscription<Object?>> _msgSubs = {};
  final Map<String, String?> _lastMsg = {};

  /// अभी खुली ग्रुप-चैट (वहाँ के संदेश पर पत्ता नहीं — छात्र देख ही रहा है)
  static String? openChatGid;

  /// ग्रुप-सूची के लिए: सबसे नया संदेश और बिना पढ़ी गिनती (बदले तो [groupTick] बढ़ता है)
  static final ValueNotifier<int> groupTick = ValueNotifier(0);
  final Map<String, ChatMsg> lastMsg = {};
  final Map<String, int> _unread = {};
  int unreadIn(String gid) => _unread[gid] ?? 0;
  int get unreadGroups => _unread.entries.where((e) => !muted(e.key)).fold(0, (a, e) => a + e.value);

  Map<String, dynamic> get _gseen => Map<String, dynamic>.from(_local['gseen'] as Map? ?? const {});

  /// चैट खुली/बंद हुई: यहाँ तक सब पढ़ा
  void markGroupSeen(String gid) {
    final at = (lastMsg[gid]?.at ?? _now).millisecondsSinceEpoch;
    if (_gseen[gid] == at && unreadIn(gid) == 0) return;
    _save({..._local, 'gseen': {..._gseen, gid: at}});
    _unread.remove(gid);
    groupTick.value++;
  }

  // ग्रुप की घंटी बंद (इसी फ़ोन में): न पत्ता, न फ़ोन की सूचना; गिनती ग्रुप-सूची में दिखती रहती है
  Set<String> get _muted => {for (final x in (_local['gmute'] as List? ?? const [])) '$x'};
  bool muted(String gid) => _muted.contains(gid);
  void setMuted(String gid, bool on) {
    final m = _muted;
    on ? m.add(gid) : m.remove(gid);
    _save({..._local, 'gmute': m.toList()});
    groupTick.value++;
  }

  Set<String> get _blocked => {...TogetherService.of(cloud).blocked, ...QaService.of(cloud).blocked};

  Future<void> _countUnread(DocStore db, String gid, DateTime last) async {
    final seen = _gseen[gid] as int?;
    if (seen == null) {
      // इस फ़ोन पर पहली बार: पुरानी बातें "नई" न दिखें
      _save({..._local, 'gseen': {..._gseen, gid: last.millisecondsSinceEpoch}});
      return;
    }
    if (last.millisecondsSinceEpoch <= seen) return;
    try {
      _unread[gid] = await db.count(Q('groups/$gid/messages', where: [Where('at', '>', DateTime.fromMillisecondsSinceEpoch(seen + 1))]));
      groupTick.value++;
    } catch (e) {
      logCloudError('notify.count', e);
    }
  }

  void _watchGroupMessages(DocStore db, String me, Map<String, String> groups) {
    for (final gid in _msgSubs.keys.where((g) => !groups.containsKey(g)).toList()) {
      unawaited(_msgSubs.remove(gid)!.cancel());
      _lastMsg.remove(gid);
      lastMsg.remove(gid);
      _unread.remove(gid);
    }
    for (final e in groups.entries.take(10)) {
      if (_msgSubs.containsKey(e.key)) continue;
      final gid = e.key;
      _msgSubs[gid] = db.watch(Q('groups/$gid/messages', orderBy: 'at', desc: true, limit: 1)).listen((ds) {
        final d = ds.firstOrNull;
        final first = !_lastMsg.containsKey(gid);
        if (d == null) {
          if (lastMsg.remove(gid) != null) groupTick.value++;
          _lastMsg[gid] = null; // ख़ाली ग्रुप भी आधार — पहला संदेश छूटे नहीं
          return;
        }
        final before = lastMsg[gid]?.at;
        final when = d.data['at'] as DateTime?;
        final own = '${d.data['uid']}' == me;
        lastMsg[gid] = ChatMsg(id: d.id, uid: '${d.data['uid']}', name: '${d.data['name'] ?? ''}', text: '${d.data['text'] ?? ''}', at: when);
        groupTick.value++;
        if (_lastMsg[gid] == d.id) return;
        _lastMsg[gid] = d.id;
        if (first && when != null && !own) unawaited(_countUnread(db, gid, when));
        // सबसे नया संदेश हटाया गया तो उससे पुराना "नया" बनकर आता है: सूचना नहीं
        if (!first && before != null && when != null && when.isBefore(before)) return;
        // पहली झलक (पुराना संदेश) पर नहीं; अपना संदेश नहीं; सर्वर-समय अभी नहीं आया तो भी (अपना ही होता है)
        final at = d.data['at'] as DateTime?;
        if (first || '${d.data['uid']}' == me || at == null) return;
        onGroupMessage(gid, groups[gid] ?? '', d.id, '${d.data['name'] ?? ''}', '${d.data['text'] ?? ''}', at, uid: '${d.data['uid']}');
      }, onError: (Object e) => logCloudError('notify.msgs', e));
    }
  }

  /// नया संदेश (दूसरे का): घंटी + ऊपर का पत्ता (चैट खुली न हो तो) + ऐप पीछे हो तो फ़ोन की सूचना
  void onGroupMessage(String gid, String gname, String mid, String name, String text, DateTime at, {String uid = ''}) {
    final open = openChatGid == gid;
    if (_blocked.contains(uid)) return;
    open ? markGroupSeen(gid) : _unread[gid] = unreadIn(gid) + 1;
    groupTick.value++;
    final quiet = muted(gid);
    final short = text.length > 80 ? '${text.substring(0, 79)}…' : text;
    // v0.3.8 (निदेशक): पत्ते पर सिर्फ़ "@username: संदेश" (कोई "…ने ग्रुप में लिखा" वाक्य नहीं); घंटी में नीचे ग्रुप का नाम
    inbox.add(
        InboxItem(id: 'gm:$gid:$mid', kind: InboxKind.group, title: st.s.f('s8_gm_line', {'u': name, 't': short}), body: gname, atMs: at.millisecondsSinceEpoch,
            read: open || quiet, go: {'open': 'group', 'gid': gid}),
        banner: !open && !quiet && foreground());
    if (!quiet && !foreground()) unawaited(event('group', 'gm:$gid:$mid', st.s.f('s7_gm_title', {'u': name, 'g': gname}), short, at: at, go: {'open': 'group', 'gid': gid}));
  }

  // ------------------------------------------------------------ v0.3.7 समय-समय की जाँच (CloudService.tick से, हर ~30 s)
  DateTime? _qaAt;
  bool _purged = false;

  Future<void> tickPolls() async {
    if (!cloud.signedIn || cloud.uid == null) return;
    final tk = TickerService.of(cloud);
    if (!st.boardVisible) {
      if (!_purged) {
        _purged = true;
        await TickerService.purge(cloud.store!, cloud.uid!);
      }
    } else {
      _purged = false;
    }
    if (foreground()) await tk.poll();
    await pollQa();
  }

  /// आपकी परीक्षा में नए सवाल — सिर्फ़ जवाब देने के योग्य छात्र को; 10 मिनट में एक बार, कई हों तो एक ही पंक्ति
  Future<int> pollQa({bool force = false}) async {
    final qa = QaService.of(cloud);
    if (!qa.eligible) return 0;
    if (!force && _qaAt != null && _now.difference(_qaAt!) < const Duration(minutes: 10)) return 0;
    _qaAt = _now;
    final exam = st.exam;
    final l = await qa.list(exam: exam, refresh: true);
    if (l == null) return 0;
    final key = 'qaSeen.$exam';
    final seen = (_local[key] as num?)?.toInt();
    final me = cloud.uid;
    final newest = l.map((q) => q.at?.millisecondsSinceEpoch ?? 0).fold<int>(0, (a, b) => b > a ? b : a);
    _save({..._local, key: newest > (seen ?? 0) ? newest : seen ?? 0});
    if (seen == null) return 0; // पहली बार: आधार, सूचना नहीं
    final fresh = [for (final q in l) if (q.uid != me && !q.ok && (q.at?.millisecondsSinceEpoch ?? 0) > seen) q];
    if (fresh.isEmpty) return 0;
    final n = fresh.length;
    inbox.add(InboxItem(
        id: 'qa:$exam:$newest', kind: InboxKind.qa, title: st.s.f(n == 1 ? 's7_qa_new1' : 's7_qa_new', {'n': n, 'e': st.examName(exam)}),
        body: fresh.first.text.length > 80 ? '${fresh.first.text.substring(0, 79)}…' : fresh.first.text, atMs: newest,
        go: n == 1 ? {'open': 'qa', 'qid': fresh.first.id, 'exam': exam} : {'open': 'qa', 'exam': exam}));
    return n;
  }

  void stop() {
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _subs.clear();
    for (final s in _msgSubs.values) {
      unawaited(s.cancel());
    }
    _msgSubs.clear();
    _lastMsg.clear();
    lastMsg.clear();
    _unread.clear();
    _for = null;
  }

  bool get listening => _subs.isNotEmpty;

  @visibleForTesting
  void resetPolls() => _qaAt = null;
}

/// push_service.dart यहाँ जुड़ता है (cyclic import से बचने के लिए)
class PushServiceHook {
  static Future<void> Function(List<String> off)? onPrefs;
}

/// रिपोर्ट का कारण, छात्र के चुने शब्दों में
String modWhy(S s, ModReport r) {
  final k = switch (r.kind) { 'message' || 'friend' => 'rb_why_', 'qa_q' || 'qa_a' => 'qa_why_', _ => '' };
  final w = r.why ?? RegExp(r'^\[(\w+)\]').firstMatch(r.text)?.group(1);
  if (k.isNotEmpty && w != null && s.has('$k$w')) return s.t('$k$w');
  return s.t('md_k_${r.kind}');
}
