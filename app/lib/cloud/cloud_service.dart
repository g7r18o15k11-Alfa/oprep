import '../core/safe_notifier.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/favorites.dart' show Favorites;
import '../core/flavor.dart';
import '../core/read_spots.dart';
import '../core/storage.dart';
import 'coinloot_service.dart';
import 'doc_store.dart';
import 'find_service.dart';
import 'live_service.dart';
import 'notify_service.dart';
import 'photo_service.dart';
import 'push_service.dart';
import 'qa_service.dart';
import 'chat_room.dart';
import 'sync_logic.dart';
import '../tutor/tutor_service.dart';
import 'ticker_service.dart';
import 'together_service.dart';
import '../widgets/progress/achievements.dart' show evaluateBadges, AchInput;

/// Firebase चरण 1 — Google login, सार्वजनिक/निजी प्रोफ़ाइल, लीडरबोर्ड, "अभी पढ़ रहे", ग्रुप-चैट, मित्र, backup, खाता मिटाना।
/// ऐप बिना login और बिना इंटरनेट पूरा चलता है; यहाँ की हर विफलता चुपचाप (UI "इंटरनेट नहीं" दिखाता है)।
/// डेटा-ढाँचा: FIREBASE.md। सुरक्षा-नियम: firebase/firestore.rules।
enum CloudStatus { unavailable, signedOut, needsUsername, signedIn }

class BoardRow {
  const BoardRow({required this.uid, required this.username, this.district, this.level = 0, this.equipped = const [], required this.coins, this.studyMin = 0, required this.rank});
  final String uid, username;
  final String? district;
  final int level, coins, studyMin, rank;
  final List<String> equipped;
}

class BoardView {
  const BoardView({required this.boardId, required this.rows, this.myRank, this.myCoins = 0, this.lastWeekRank, this.isFinal = false, required this.fetchedAt});
  final String boardId;
  final List<BoardRow> rows;
  final int? myRank, lastWeekRank;
  final int myCoins;
  final bool isFinal;
  final DateTime fetchedAt;
  int? get delta => rankDelta(lastWeekRank, myRank);
}

class GroupInfo {
  const GroupInfo({required this.id, required this.name, required this.host, required this.exam, required this.members, this.topic = '', required this.code});
  final String id, name, host, exam, topic, code;
  final List<String> members;
  static GroupInfo from(String id, Map<String, dynamic> d) => GroupInfo(
        id: id,
        name: '${d['name'] ?? ''}',
        host: '${d['host'] ?? ''}',
        exam: '${d['exam'] ?? ''}',
        members: [for (final m in (d['members'] as List? ?? const [])) '$m'],
        topic: '${d['topic'] ?? ''}',
        code: '${d['code'] ?? ''}',
      );
}

class ChatMsg {
  const ChatMsg({required this.id, required this.uid, required this.name, required this.text, this.at, this.q});
  final String id, uid, name, text;

  /// "ग्रुप में पूछो" से आया MCQ (प्रश्न और विकल्प, उत्तर नहीं)
  final String? q;
  final DateTime? at;
  bool get deletedUser => uid == 'deleted';
}

class FriendRow {
  const FriendRow({required this.uid, required this.username, required this.status, this.challenge = false});
  final String uid, username, status; // out | in | ok

  /// v0.3.3: निवेदन के साथ चुनौती भी ("दोस्ती का निवेदन + चुनौती")
  final bool challenge;
}

class MemberRow {
  const MemberRow({required this.uid, required this.username, this.level = 0, this.online = false, this.todayMin = 0});
  final String uid, username;
  final int level;
  final bool online;

  /// आज कितने मिनट पढ़ा (presence से; दूसरे दिन का पुराना = 0) — "ग्रुप की आज की आग"
  final int todayMin;
}

class CloudService extends ChangeNotifier with SafeNotifier {
  CloudService({this.store, this.auth, this.requireLogin = false});

  /// v0.5.2 (निदेशक, 19 दिसं): Google login अनिवार्य — बिना login ऐप की कोई सुविधा नहीं (LoginGate, screens/login_gate.dart)।
  /// टेस्ट/पुराने रूप में false: ऐप बिना login चलता है।
  final bool requireLogin;

  /// login के बाद खाते की प्रगति उतर रही है — तब तक गेट खुला नहीं (वरना onboarding की झलक आती)
  bool restoring = false;

  /// ऐप का मुख्य हिस्सा खुल सकता है? (login अनिवार्य हो तो: login + username + प्रगति-बहाली पूरी)
  bool get gateOpen => !requireLogin || (status == CloudStatus.signedIn && !restoring);

  // ------------------------------------------------------------ एक खाता, एक फ़ोन
  // निदेशक, 27 दिसं 2026: "एक फ़ोन में लॉगिन होते ही दूसरे से लॉगआउट"। users/{uid}/private/session में लिखा रहता है कि खाता किस
  // फ़ोन पर चालू है: {phone, at}। जिस फ़ोन पर Google login सबसे नया (सर्वर का समय), वही चालू। पुराना फ़ोन यह देखते ही बची प्रगति ऊपर
  // भेजता है और बाहर निकलता है; उसकी फ़ाइलें वहीं रहती हैं, इसलिए कुछ नहीं मिटता।

  /// खाता दूसरे फ़ोन पर खुला, इसलिए इस फ़ोन से बाहर (गेट यही संदेश दिखाता है)
  bool get movedAway => status == CloudStatus.signedOut && _held.isNotEmpty;

  /// इस फ़ोन में किसकी पढ़ाई रखी है (uid; '' = किसी की नहीं)
  String get _held => '${_local['held'] ?? ''}';

  /// उसकी आख़िरी पढ़ाई खाते में पहुँच चुकी थी? (नहीं तो हटाने से पहले साफ़ चेतावनी)
  bool get heldSafe => _local['heldOk'] == true;

  /// चालू फ़ोन बदलने की ख़बर main.dart को: PRO की पर्ची और डाउट यहाँ आएँ
  void Function()? onSeat;

  static const phoneKey = 'oprep_phone_v1';
  StreamSubscription<Map<String, dynamic>?>? _seatSub;
  String? _seatUid;
  int? _seatAt, _bye;
  bool _leaving = false, _seating = false;

  /// इस इंस्टॉल का यादृच्छिक नाम (फ़ोन की कोई असली पहचान नहीं); "सारा डेटा मिटाएँ" से नहीं बदलता
  String get _phone {
    final p = st.store.prefs, old = p.getString(phoneKey) ?? '';
    if (old.isNotEmpty) return old;
    final g = Random.secure(), n = [for (var i = 0; i < 16; i++) g.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
    p.setString(phoneKey, n);
    return n;
  }

  /// यह फ़ोन अपनी जगह ले और नज़र रखे। login के बाद, ऐप खुलने पर, और नेट न मिला हो तो हर 30 सेकंड में फिर।
  Future<void> takeSeat() async {
    final id = uid;
    if (!requireLogin || !signedIn || id == null || _seating || _leaving || _seatUid == id) return;
    _seating = true;
    try {
      final at = await auth!.loginAt();
      if (at == null || !signedIn || uid != id) return;
      await _dropSeat();
      _seatUid = id;
      _seatAt = at;
      _seatSub = store!.watchDoc(_p('users', id, 'private', _seatDoc)).listen(_onSession, onError: (_) => _dropSeat());
      onSeat?.call();
    } finally {
      _seating = false;
    }
  }

  Future<void> _dropSeat() async {
    final s = _seatSub;
    _seatSub = null;
    _seatUid = null;
    _bye = null;
    await s?.cancel();
  }

  void _onSession(Map<String, dynamic>? d) {
    if (_leaving || _seatUid == null || _seatUid != uid) return;
    final mine = _phone, at = _seatAt!;
    final phone = '${d?['phone'] ?? ''}', other = (d?['at'] as num?)?.toInt() ?? 0;
    if (phone == mine && other == at) {
      // पुराने फ़ोन ने जाते-जाते बची प्रगति ऊपर रखी: वह भी यहाँ उतरे
      final bye = (d?['bye'] as num?)?.toInt();
      if (bye != null && bye != _bye) {
        _bye = bye;
        unawaited(firstMerge().then((r) => r == null || _seatUid == null ? null : _writeSeat()));
      }
      return;
    }
    if (phone.isNotEmpty && phone != mine && (other > at || other == at && phone.compareTo(mine) > 0)) {
      unawaited(moveAway());
      return;
    }
    unawaited(_writeSeat());
  }

  /// OPrep Constable अलग ऐप है: एक ही फ़ोन पर दोनों हों तो एक-दूसरे को बाहर न करें
  static String get _seatDoc => Flavor.isConstable ? 'session_c' : 'session';

  Future<void> _writeSeat() async {
    try {
      await store!.commit([WriteOp.set(_p('users', _seatUid!, 'private', _seatDoc), {'phone': _phone, 'at': _seatAt})]);
    } catch (e) {
      logCloudError('cloud.session', e);
    }
  }

  /// खाता दूसरे फ़ोन पर खुल गया: बची प्रगति ऊपर, फिर बाहर। [resetAll] नहीं: सब कुछ इसी फ़ोन में भी रहता है।
  Future<void> moveAway() async {
    final id = uid;
    if (!signedIn || id == null || _leaving) return;
    _leaving = true;
    try {
      st.store.flush();
      await st.diary.flush();
      var ok = false;
      try {
        final sent = await backupNow().timeout(const Duration(seconds: 12));
        if (sent == null) {
          ok = true;
          await store!.commit([WriteOp.update(_p('users', id, 'private', _seatDoc), {'bye': DateTime.now().millisecondsSinceEpoch})]).timeout(const Duration(seconds: 5));
        }
      } catch (_) {/* नेट टूटा: प्रगति इस फ़ोन में रखी है, यहाँ दोबारा login पर मिल जाएगी */}
      _saveLocal({..._local, 'held': id, 'heldOk': ok});
      await signOut();
    } finally {
      _leaving = false;
      notifyListeners();
    }
  }

  /// इस फ़ोन में दूसरे खाते की पढ़ाई रखी थी और छात्र ने उसे हटाकर अपना खाता खोलना चुना (गेट पूछ चुका है)
  Future<String?> dropHeld() async {
    await st.resetAll();
    return uid == null ? null : resolveAccount();
  }

  /// null = Firebase नहीं (टेस्ट/शुरू न हो सका) — सब ऑफ़लाइन
  final DocStore? store;
  final AuthPort? auth;
  late AppState st;
  bool _attached = false;

  CloudStatus status = CloudStatus.unavailable;
  String? username;
  bool busy = false;
  String? lastError; // l10n key
  Map<String, dynamic>? _me; // users/{uid} का आख़िरी ज्ञात रूप
  final Map<String, Map<String, dynamic>?> _entries = {}; // boardId → मेरी entry (आख़िरी ज्ञात)
  final Map<String, BoardView> _boards = {};

  /// हर बोर्ड-cache किस `top` (limit) से भरा गया — छोटी झलक (Home, top 3) का cache पूरे लीडरबोर्ड (top 50) को न मिले
  final Map<String, int> _boardTop = {};
  int? _presenceCount;
  DateTime? _presenceAt, _lastPresenceWrite, _lastPush, _lastMessageAt;
  Timer? _tick;
  StreamSubscription<String?>? _authSub;
  Set<String> _metaBoards = {}, _metaGroups = {};

  bool get available => store != null && auth != null;
  bool get signedIn => status == CloudStatus.signedIn;

  /// 18 से कम (AppState.isMinor): चैट, चैलेंज, साथ खेलना, ग्रुप, Coin Loot, सवाल-जवाब बंद; दोस्ती केवल अपने आयु-वर्ग में (नियम `minor` फ़ील्ड); लीडरबोर्ड पर प्रदर्शन दिखता है
  bool get isMinor => st.isMinor;

  /// समुदाय की बातचीत/दोस्ती की सुविधाएँ चालू? (login हो और 18+)
  bool get social => signedIn && !isMinor;
  String? get minorBlock => isMinor ? 'cl_minor' : null;
  String? get uid => auth?.uid;
  String? get email => auth?.email;
  DateTime get _now => st.now;

  // ------------------------------------------------------------ स्थानीय (इस फ़ोन में)
  static const _key = 'oprep_cloud_v1';
  Map<String, dynamic> get _local => st.store.read(_key) ?? {};
  void _saveLocal(Map<String, dynamic> m) => st.store.write(_key, m);
  DateTime? get lastBackupAt => (_local['backupAt'] as num?) == null ? null : DateTime.fromMillisecondsSinceEpoch((_local['backupAt'] as num).toInt());

  void attach(AppState s) {
    st = s;
    if (_attached) return;
    _attached = true;
    if (!available) return;
    status = auth!.uid == null ? CloudStatus.signedOut : CloudStatus.signedIn;
    username = _local['username'] as String?;
    if (auth!.uid != null && username == null) status = CloudStatus.needsUsername;
    _authSub = auth!.changes.listen((u) {
      if (u == null && status != CloudStatus.unavailable) {
        status = CloudStatus.signedOut;
        notifyListeners();
      }
    });
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => tick());
    unawaited(takeSeat());
  }

  @override
  void dispose() {
    _tick?.cancel();
    _authSub?.cancel();
    _seatSub?.cancel();
    super.dispose();
  }

  String _p(String a, [String? b, String? c, String? d]) => [a, ?b, ?c, ?d].join('/');

  Future<T?> _safe<T>(Future<T> Function() f, {String err = 'cl_offline'}) async {
    try {
      lastError = null;
      return await f();
    } on CloudError catch (e) {
      logCloudError('cloud', e);
      // v0.3.2: सिर्फ़ नेटवर्क की ग़लती "इंटरनेट नहीं"; अनुमति = cl_denied (सीमा/नियम); बाकी असली code के साथ
      lastError = switch (e.code) {
        'permission-denied' => 'cl_denied',
        'requires-recent-login' => 'cl_relogin',
        'unavailable' || 'network' || 'network-request-failed' || 'deadline-exceeded' => err,
        _ => cloudErrorKey(e),
      };
      return null;
    } catch (e) {
      logCloudError('cloud', e);
      lastError = 'cl_failed_code:other';
      return null;
    }
  }

  // ------------------------------------------------------------ login

  /// null = ठीक; वरना कारण (l10n key)
  Future<String?> signIn() async {
    if (!available) return 'cl_unavailable';
    final age = st.profile.ageOn(_now);
    if (age != null && age < minAppAge) return underAgeKey;
    if (age != null && age < 18 && !st.profile.guardianConsent) return 'cl_need_consent';
    busy = true;
    notifyListeners();
    try {
      final id = await auth!.signInWithGoogle();
      if (id == null) return 'cl_cancelled';
      return await _afterAuth(id);
    } on CloudError catch (e) {
      return loginErrorKey(e.code);
    } on TimeoutException {
      return 'cl_offline';
    } catch (_) {
      return 'cl_failed';
    } finally {
      busy = false;
      restoring = false;
      notifyListeners();
    }
  }

  /// Google पहचान मिल गई ([id] = Firebase uid): खाता (users/{uid}) है तो उसकी सारी प्रगति और जानकारी फ़ोन पर बहाल,
  /// नहीं तो needsUsername। null = ठीक; वरना l10n key (नेटवर्क की विफलता पर 'cl_offline' — तब कुछ नहीं बदलता)
  Future<String?> _afterAuth(String id) async {
    // इस फ़ोन में किसी और खाते की पढ़ाई रखी है: वह इस खाते में न मिले, और बिना पूछे मिटे भी नहीं
    if (_held.isNotEmpty && _held != id) {
      status = CloudStatus.signedOut;
      return 'lg_held';
    }
    restoring = true;
    notifyListeners();
    final me = await store!.get(_p('users', id)).timeout(restoreTimeout);
    if (me == null) {
      status = CloudStatus.needsUsername;
      return null;
    }
    final dob = await _accountDob(id);
    if (st.profile.dob == null) st.profile.dob = dob;
    _me = me;
    username = me['username'] as String?;
    _saveLocal({..._local, 'username': username});
    status = CloudStatus.signedIn;
    await _loadMeta();
    final r = await firstMerge();
    if (r == null) {
      // बहाली नहीं हो सकी (नेटवर्क टूटा) — खाते को आधा-अधूरा खुलने न दें
      if (requireLogin) {
        status = CloudStatus.signedOut;
        username = null;
        _me = null;
        return lastError == 'cl_offline' || lastError == null ? 'cl_offline' : 'cl_failed';
      }
    }
    if (dob != null && st.profile.dob == null) {
      st.profile.dob = dob;
      st.save();
    }
    if (_held.isNotEmpty) _saveLocal(_local..remove('held')..remove('heldOk'));
    unawaited(takeSeat());
    return null;
  }

  /// Play (18+): खाते में लिखी जन्मतिथि, ताकि फ़ोन से जन्मतिथि हटाकर ("फिर से चुनें") 18 से कम वाला उसी खाते से अंदर न आए और
  /// खाते की जन्मतिथि ख़ाली से न दबे। न पढ़ी जा सके (नेट टूटा) तो login पूरा नहीं होता: गलत खुलने से दोबारा दबाना अच्छा।
  Future<String?> _accountDob(String id) async {
    if (Flavor.isDirect || !requireLogin) return null;
    final p = await store!.get(_p('users', id, 'private', 'profile')).timeout(restoreTimeout);
    final d = p?['dob'];
    return d is String && d.isNotEmpty ? d : null;
  }

  /// ऐप पहले से Google में login है (पिछली बार से) पर इस फ़ोन में खाते की जानकारी नहीं (डेटा मिटा/नया इंस्टॉल):
  /// खाता देखकर बहाल करें, नहीं तो username का चरण। null = ठीक
  Future<String?> resolveAccount() async {
    if (!available || auth!.uid == null) return 'cl_failed';
    busy = true;
    notifyListeners();
    try {
      return await _afterAuth(auth!.uid!);
    } on CloudError catch (e) {
      return loginErrorKey(e.code);
    } on TimeoutException {
      return 'cl_offline';
    } catch (_) {
      return 'cl_failed';
    } finally {
      busy = false;
      restoring = false;
      notifyListeners();
    }
  }

  /// login/बहाली की विफलता (CloudError.code) → login-gate का l10n key। इंटरनेट = 'cl_offline' (गेट "नेट चालू करें" कहता है);
  /// ऐप-सेटिंग (SHA) / Play-सेवा / Google खाता नहीं = अलग साफ़ संदेश (lg_err_*), ताकि छात्र बेवजह दोहराता न रहे
  static String loginErrorKey(String code) => switch (code) {
        'unavailable' || 'network' || 'network-request-failed' || 'deadline-exceeded' => 'cl_offline',
        'gsi-config' => 'lg_err_config',
        'gsi-no-provider' => 'lg_err_gms',
        'gsi-no-account' => 'lg_err_account',
        _ => 'cl_failed',
      };

  /// नेटवर्क अटका हो तो खाते की पढ़ाई (users/{uid}) अनंत तक न रुके — गेट का घूमता चक्र वापस "फिर कोशिश करें" बने
  static const restoreTimeout = Duration(seconds: 25);

  /// [wipe] = इस फ़ोन का डेटा भी हटे (login अनिवार्य हो तो हमेशा): पहले ताज़ा backup — न हो सके (इंटरनेट नहीं) तो बाहर
  /// नहीं निकलते (प्रगति न खोए)। null = ठीक; वरना l10n key
  Future<String?> signOut({bool wipe = false}) async {
    if (!available) return null;
    if (wipe && signedIn) {
      final e = await backupNow();
      if (e != null) return e == 'cl_offline' ? 'cl_signout_offline' : e;
    }
    await _dropSeat();
    // v0.3.3: इस फ़ोन का सूचना-token पहले हटे (logout के बाद अनुमति नहीं रहती)
    await PushService.instance.signOut().timeout(const Duration(seconds: 6), onTimeout: () {});
    await _safe(() => auth!.signOut());
    status = CloudStatus.signedOut;
    _diarySeen = false;
    username = null;
    _me = null;
    _boards.clear();
    _boardTop.clear();
    _entries.clear();
    final l = _local..remove('username');
    _saveLocal(l);
    if (wipe) {
      await st.resetAll();
    }
    notifyListeners();
    return null;
  }

  /// username उपलब्ध? (null = पता नहीं/ऑफ़लाइन)
  Future<bool?> usernameFree(String u) async => _safe(() async => (await store!.get(_p('usernames', u))) == null);

  Map<String, Object?> _publicFields() => {
        'username': username,
        if ((st.profile.district ?? '').isNotEmpty) 'district': st.profile.district,
        'state': st.profile.domicile,
        'exams': st.profile.exams.take(6).toList(),
        'level': st.coins.levelIndex,
        'equipped': st.coins.equippedSet.take(12).toList(),
        'achievements': publicBadges(st),
        'streak': st.streak.clamp(0, 5000),
        'minor': isMinor,
        'updatedAt': const ServerTime(),
      };

  Map<String, Object?> _privateFields() {
    final p = st.profile;
    final age = p.ageOn(_now);
    return {
      'dob': p.dob, 'gender': p.gender, 'category': p.category, 'domicile': p.domicile, 'education': p.education,
      'heightCm': p.heightCm, 'chestCm': p.chestCm, 'weightKg': p.weightKg, 'exams': p.exams, 'level': p.level,
      // 18 से कम: अभिभावक-सहमति (स्व-घोषणा) का रिकॉर्ड
      if (age != null && age < 18) 'consentAt': p.consentDate ?? st.today,
      if (age != null && age < 18) 'consentBy': 'self-declared',
      'updatedAt': const ServerTime(),
    };
  }

  /// पहली बार: username आरक्षित + सार्वजनिक/निजी प्रोफ़ाइल। null = ठीक; वरना l10n key
  /// v0.3.2 "मेरी प्रोफ़ाइल": username बदलना — नया नाम उसी batch में आरक्षित, पुराना छोड़ा (नियम: usernameOwned)
  Future<String?> changeUsername(String name) async {
    if (!signedIn || uid == null) return 'cl_not_signed';
    final u = name.trim().toLowerCase();
    if (u == username) return null;
    final bad = usernameError(u);
    if (bad != null) return bad;
    final old = username;
    final r = await _safe(() async {
      if ((await store!.get(_p('usernames', u))) != null) return 'un_taken';
      await store!.commit([
        WriteOp.set(_p('usernames', u), {'uid': uid}),
        WriteOp.update(_p('users', uid!), {'username': u, 'updatedAt': const ServerTime()}),
        if (old != null) WriteOp.delete(_p('usernames', old)),
      ]);
      return 'ok';
    });
    if (r != 'ok') return r ?? (lastError == 'cl_denied' ? 'un_taken' : lastError);
    username = u;
    _me = null;
    _saveLocal({..._local, 'username': u});
    notifyListeners();
    unawaited(syncNow(force: true));
    unawaited(FindService.of(this).refreshQuiet());
    return null;
  }

  Future<String?> createAccount(String name, {String? district}) async {
    final u = name.trim().toLowerCase();
    final bad = usernameError(u);
    if (bad != null) return bad;
    final id = auth?.uid;
    if (id == null) return 'cl_failed';
    busy = true;
    notifyListeners();
    try {
      if ((await store!.get(_p('usernames', u))) != null) return 'un_taken';
      if (district != null) st.profile.district = district.trim().isEmpty ? null : district.trim();
      st.save();
      username = u;
      final coins = min(st.coins.rankEarned, CoinRulesCloud.importCap);
      await store!.commit([
        WriteOp.set(_p('usernames', u), {'uid': id}),
        WriteOp.set(_p('users', id), {
          ..._publicFields(),
          'earnedCoins': coins,
          'dayCoins': 0,
          'dayStart': const ServerTime(),
          'coinsAt': const ServerTime(),
        }),
        WriteOp.set(_p('users', id, 'private', 'profile'), _privateFields()),
        WriteOp.merge(_p('users', id, 'private', 'meta'), {'boards': const ArrayUnion([]), 'groups': const ArrayUnion([])}),
      ]);
      _me = await store!.get(_p('users', id));
      _saveLocal({..._local, 'username': u});
      status = CloudStatus.signedIn;
      await firstMerge();
      unawaited(takeSeat());
      return null;
    } on CloudError catch (e) {
      username = null;
      logCloudError('cloud.username', e);
      return e.code == 'permission-denied' ? 'un_taken' : cloudErrorKey(e);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// प्रोफ़ाइल (नाम/परीक्षा/ज़िला/श्रेणी/सहमति…) खाते पर: onboarding पूरी होने या "प्रोफ़ाइल बदलें" के बाद। चुपचाप; असफल हो तो
  /// अगली बार (और backup में प्रोफ़ाइल वैसे भी जाती है)।
  Future<void> pushProfile() async {
    if (!signedIn || uid == null || username == null) return;
    await _safe(() async {
      await store!.commit([
        WriteOp.update(_p('users', uid!), _publicFields()),
        WriteOp.merge(_p('users', uid!, 'private', 'profile'), _privateFields()),
      ]);
      _me = null;
    });
    await FindService.of(this).refreshQuiet();
    // onboarding के तुरंत बाद पहला backup (उससे पहले ख़ाली फ़ोन ऊपर कुछ नहीं रखता)
    if (backupDirty) await backupNow();
  }

  Future<void> _loadMeta() async {
    final m = await _safe(() => store!.get(_p('users', uid!, 'private', 'meta')));
    _metaBoards = {for (final x in (m?['boards'] as List? ?? const [])) '$x'};
    _metaGroups = {for (final x in (m?['groups'] as List? ?? const [])) '$x'};
  }

  Future<void> _remember({String? board, String? group}) async {
    if (board != null && _metaBoards.add(board)) {
      await _safe(() => store!.commit([WriteOp.merge(_p('users', uid!, 'private', 'meta'), {'boards': ArrayUnion([board])})]));
    }
    if (group != null && _metaGroups.add(group)) {
      await _safe(() => store!.commit([WriteOp.merge(_p('users', uid!, 'private', 'meta'), {'groups': ArrayUnion([group])})]));
    }
  }

  // ------------------------------------------------------------ backup / restore

  /// पहली login पर: नया/ख़ाली फ़ोन हो तो खाते की सारी प्रगति उतरती है; पहले से चलता फ़ोन हो तो हर key में जो ज़्यादा आगे/नई हो
  /// (देखें [decideRestoreKey])। null = बहाली हो ही न सकी (इंटरनेट/नियम) — तब कुछ ऊपर भी नहीं भेजा जाता।
  Future<({int up, int down})?> firstMerge() async {
    final r = await _restoreRaw();
    if (r == null) return null;
    await backupNow(pull: false);
    notifyListeners();
    return r;
  }

  /// खाते की प्रगति में से जो बदलने लायक है वह चुपचाप बदल देना हो तो true (पिछले backup के बाद कुछ बदला?)
  bool get backupDirty {
    final done = (_local['backupMt'] as num?)?.toInt();
    if (done == null || diaryDirty) return true;
    return _latestMtime() > done;
  }

  /// backup वाली keys में सबसे ताज़ा "बदलने का समय" (फ़ोन की असली घड़ी, Store._touch वाली) — घड़ी-स्वतंत्र "कुछ बदला?" के लिए
  int _latestMtime() {
    final mt = st.store.mtimes;
    var m = 0;
    for (final k in Store.backupKeys) {
      final v = mt[k] ?? 0;
      if (v > m) m = v;
    }
    return m;
  }

  /// [pull] = ऊपर भेजने से पहले खाते की नई चीज़ें उतारें (दूसरे फ़ोन/बिल्ड की प्रगति को पुरानी फ़ाइल से दबने न दें)
  Future<String?> backupNow({bool pull = true}) async {
    if (!signedIn) return 'cl_not_signed';
    // नया/ख़ाली फ़ोन (onboarding नहीं हुआ) अपनी ख़ाली फ़ाइलें खाते पर कभी नहीं रखता
    if (!st.onboarded) return null;
    if (pull) {
      final r = await _restoreRaw();
      if (r == null) {
        notifyListeners();
        return lastError ?? 'cl_offline';
      }
    }
    final res = await _safe(() async {
      final mt = st.store.mtimes;
      final payload = <String, Object?>{};
      for (final k in Store.backupKeys) {
        final v = st.store.raw(k);
        if (v != null) payload[k] = {'v': v, 't': mt[k] ?? 0};
      }
      final parts = chunkText(jsonEncode(payload));
      final old = await store!.get(_p('users', uid!, 'progress', 'meta'));
      final oldN = (old?['n'] as num?)?.toInt() ?? 0;
      await store!.commit([
        for (var i = 0; i < parts.length; i++) WriteOp.set(_p('users', uid!, 'progress', 'c$i'), {'i': i, 'd': parts[i]}),
        for (var i = parts.length; i < oldN; i++) WriteOp.delete(_p('users', uid!, 'progress', 'c$i')),
        WriteOp.set(_p('users', uid!, 'progress', 'meta'), {
          'n': parts.length,
          'v': 1,
          'savedAt': const ServerTime(),
          'keys': {for (final e in payload.entries) e.key: (e.value as Map)['t']},
        }),
      ]);
      _saveLocal({..._local, 'backupAt': _now.millisecondsSinceEpoch, 'backupMt': _latestMtime()});
      return true;
    });
    final diaryOk = res != true || await syncDiary();
    notifyListeners();
    return res == true && diaryOk ? null : (lastError ?? 'cl_offline');
  }

  /// डायरी में खाते के बाद कुछ बदला?
  bool get diaryDirty => st.diary.loaded && st.diary.revision != ((_local['dyAt'] as num?)?.toInt() ?? 0);

  /// इस बार ऐप खुलने के बाद खाते की डायरी एक बार देख ली?
  bool _diarySeen = false;

  /// "मेरी डायरी" ↔ खाता: users/{uid}/progress/dymeta + dy0…  पहले खाते का रूप मिलता है, फिर (कुछ बचा हो तो) ऊपर जाता है।
  /// कुछ न बदला हो तो एक भी read/write नहीं।
  Future<bool> syncDiary() async {
    final d = st.diary;
    if (!signedIn || !d.loaded || (_diarySeen && !diaryDirty)) return true;
    final ok = await _safe(() async {
      final meta = await store!.get(_p('users', uid!, 'progress', 'dymeta'));
      final n = (meta?['n'] as num?)?.toInt() ?? 0;
      final mark = (meta?['m'] as num?)?.toInt() ?? 0;
      var up = n == 0 ? d.revision != 0 : diaryDirty;
      // ऐप खुलने के बाद पहली बार ऊपर भेजने से पहले खाते का रूप हमेशा मिलता है, निशान वही हो तब भी: फ़ोन की डायरी-फ़ाइल टूटी या
      // खोई हो तो ख़ाली डायरी खाते की अच्छी प्रति को कभी न दबाए
      if (n > 0 && (mark != ((_local['dyMark'] as num?)?.toInt() ?? 0) || (up && !_diarySeen))) {
        final buf = StringBuffer();
        for (var i = 0; i < n; i++) {
          final c = (await store!.get(_p('users', uid!, 'progress', 'dy$i')))?['d'];
          // टुकड़ा न मिला (पढ़ते-पढ़ते दूसरे फ़ोन ने बदल दिया): इस बार कुछ ऊपर नहीं, अगली बार फिर
          if (c is! String) throw const CloudError('unavailable', null, 'diary');
          buf.write(c);
        }
        if (((await store!.get(_p('users', uid!, 'progress', 'dymeta')))?['m'] as num?)?.toInt() != meta?['m']) throw const CloudError('unavailable', null, 'diary');
        up = d.merge(buf.toString());
      }
      var m = mark;
      final rev = d.revision;
      if (up) {
        final parts = chunkText(d.pack());
        m = max(_now.millisecondsSinceEpoch, mark + 1);
        await store!.commit([
          for (var i = 0; i < parts.length; i++) WriteOp.set(_p('users', uid!, 'progress', 'dy$i'), {'i': i, 'd': parts[i]}),
          for (var i = parts.length; i < n; i++) WriteOp.delete(_p('users', uid!, 'progress', 'dy$i')),
          WriteOp.set(_p('users', uid!, 'progress', 'dymeta'), {'n': parts.length, 'v': 1, 'm': m, 'savedAt': const ServerTime()}),
        ]);
      }
      _saveLocal({..._local, 'dyAt': rev, 'dyMark': m});
      _diarySeen = true;
      return true;
    });
    return ok == true;
  }

  /// [merge] = जो खाते में ज़्यादा आगे/नई हो वही उतरे; वरना सब खाते से
  Future<({int up, int down})> restore({bool merge = true}) async {
    final r = await _restoreRaw(merge: merge);
    notifyListeners();
    return r ?? (up: 0, down: 0);
  }

  Future<({int up, int down})?> _restoreRaw({bool merge = true}) async {
    if (!signedIn) return null;
    return _safe<({int up, int down})>(() async {
      final meta = await store!.get(_p('users', uid!, 'progress', 'meta'));
      if (meta == null) return (up: 0, down: 0);
      final n = (meta['n'] as num?)?.toInt() ?? 0;
      final buf = StringBuffer();
      for (var i = 0; i < n; i++) {
        final c = await store!.get(_p('users', uid!, 'progress', 'c$i'));
        if (c == null) return (up: 0, down: 0); // अधूरा backup — कुछ न बदलें
        buf.write(c['d']);
      }
      final remote = (jsonDecode(buf.toString()) as Map).cast<String, dynamic>();
      final mt = st.store.mtimes;
      final fresh = !st.onboarded;
      var down = 0, up = 0;
      for (final k in Store.backupKeys) {
        final rv = remote[k] as Map?;
        // पढ़ने की जगहें: पूरी फ़ाइल में से एक नहीं चुनते, दोनों मिलती हैं (दो फ़ोन, या login से पहले पढ़ा हुआ)
        if (merge && (k == Store.favKey || Store.placeKeys.contains(k)) && rv != null && rv['v'] is String) {
          final mine = st.store.raw(k);
          final rt = (rv['t'] as num?)?.toInt() ?? 0, lt = mt[k] ?? 0;
          if (mine != null && mine != rv['v']) {
            final both = k == Store.favKey ? Favorites.union(mine, rv['v'] as String) : ReadSpots.union(k, mine, rv['v'] as String, newerLocal: lt >= rt);
            if (both != mine) {
              await st.store.putRaw(k, both, max(lt, rt));
              down++;
            }
            up++;
            continue;
          }
        }
        final act = merge
            ? decideRestoreKey(k,
                fresh: fresh,
                localRaw: st.store.raw(k),
                localMtime: mt[k],
                remoteRaw: rv?['v'] as String?,
                remoteMtime: (rv?['t'] as num?)?.toInt())
            : (rv == null ? KeyAction.keep : KeyAction.download);
        if (act == KeyAction.download && rv != null) {
          await st.store.putRaw(k, rv['v'] as String, (rv['t'] as num).toInt());
          down++;
        } else if (act == KeyAction.upload) {
          up++;
        }
      }
      if (down > 0) await st.reloadLocal();
      return (up: up, down: down);
    });
  }

  // ------------------------------------------------------------ सिक्के + लीडरबोर्ड

  /// इस फ़ोन के हिसाब से सप्ताह के (रैंक वाले) सिक्के — मित्र-मुक़ाबले में अपनी entry न मिले तो
  int weekCoins(String week) => _weekCoins(week);

  int _weekCoins(String week) {
    final days = weekDayKeys(week).toSet();
    return days.fold(0, (a, d) => a + st.coins.rankOn(d));
  }

  int _weekStudyMin(String week) {
    final days = weekDayKeys(week).toSet();
    return st.tracker.secondsByDay.entries.where((e) => days.contains(e.key)).fold(0, (a, e) => a + e.value) ~/ 60;
  }

  /// सिक्के और बोर्ड-entries ऊपर भेजें (नियम-सीमाओं के भीतर; बाकी अगली बार)
  Future<void> syncNow({bool force = false}) async {
    if (!signedIn || uid == null) return;
    if (!force && _lastPush != null && _now.difference(_lastPush!) < CloudBudget.coinSyncEvery) return;
    _lastPush = _now;
    await _safe(() async {
      _me ??= await store!.get(_p('users', uid!));
      final me = _me;
      if (me == null) return;
      final ops = <WriteOp>[];
      final plan = planCoinPush(
        serverCoins: (me['earnedCoins'] as num).toInt(),
        dayCoins: (me['dayCoins'] as num? ?? 0).toInt(),
        dayStart: me['dayStart'] as DateTime? ?? _now,
        lastAt: me['coinsAt'] as DateTime? ?? _now,
        local: st.coins.rankEarned,
        now: _now,
      );
      final badges = publicBadges(st);
      final streak = st.streak.clamp(0, 5000);
      final pub = {
        'level': st.coins.levelIndex,
        'equipped': st.coins.equippedSet.take(12).toList(),
        // v0.3.2: लीडरबोर्ड का प्रोफ़ाइल-कार्ड — कमाए बिल्ले (≤ 30) और लगातार दिन (सार्वजनिक प्रोफ़ाइल में)
        'achievements': badges,
        'streak': streak,
        'minor': isMinor,
        'updatedAt': const ServerTime(),
      };
      final pubChanged = (me['minor'] == true) != isMinor || me['level'] != st.coins.levelIndex || me['streak'] != streak || (me['achievements'] as List? ?? const []).join(',') != badges.join(',');
      if (plan != null) {
        ops.add(WriteOp.update(_p('users', uid!), {
          ...pub,
          'earnedCoins': plan.coins,
          'dayCoins': plan.dayCoins,
          if (plan.newDay) 'dayStart': const ServerTime(),
          'coinsAt': const ServerTime(),
        }));
      } else if (pubChanged) {
        ops.add(WriteOp.update(_p('users', uid!), pub));
      }
      // बोर्ड: इस सप्ताह + कुल (+ पिछला सप्ताह, जब तक "अंतिम" न हुआ हो)
      final exam = st.exam;
      final week = weekKeyIST(_now);
      final prev = previousWeekKey(week);
      final boards = <(String, int, int, bool)>[
        (boardWeekly(exam, week), _weekCoins(week), _weekStudyMin(week), true),
        (boardOverall(exam), st.coins.rankEarned, st.tracker.allSeconds ~/ 60, false),
        if (!weekIsFinal(prev, _now)) (boardWeekly(exam, prev), _weekCoins(prev), _weekStudyMin(prev), true),
      ];
      for (final (id, coins, study, weekly) in boards) {
        if (!st.boardVisible) {
          // सेटिंग "लीडरबोर्ड में मेरा नाम दिखाएँ" बंद: अपनी entry नहीं लिखते; पहले की हो तो हटाते हैं
          if (!_entries.containsKey(id)) _entries[id] = await store!.get(_p('boards', id, 'entries', uid!));
          if (_entries[id] != null) {
            ops.add(WriteOp.delete(_p('boards', id, 'entries', uid!)));
            _entries[id] = null;
          }
          continue;
        }
        if (coins <= 0 && study <= 0) continue;
        if (!_entries.containsKey(id)) _entries[id] = await store!.get(_p('boards', id, 'entries', uid!));
        final e = _entries[id];
        final p = planBoardPush(
          serverCoins: (e?['coins'] as num?)?.toInt(),
          serverStudyMin: (e?['studyMin'] as num?)?.toInt(),
          lastAt: e?['at'] as DateTime?,
          localCoins: coins,
          localStudyMin: study,
          now: _now,
          weekly: weekly,
        );
        if (p == null) continue;
        ops.add(WriteOp.set(_p('boards', id, 'entries', uid!), {
          'username': username,
          if ((st.profile.district ?? '').isNotEmpty) 'district': st.profile.district,
          'level': st.coins.levelIndex,
          'equipped': st.coins.equippedSet.take(12).toList(),
          'coins': p.coins,
          'studyMin': p.studyMin,
          'at': const ServerTime(),
        }));
        await _remember(board: id);
      }
      if (ops.isEmpty) return;
      try {
        await store!.commit(ops);
      } on CloudError {
        // सर्वर का रूप अलग था (दूसरा फ़ोन/घड़ी) — अगली बार ताज़ा पढ़कर
        _me = null;
        _entries.clear();
        rethrow;
      }
      // जो लिखा उसका स्थानीय रूप (सर्वर-समय ≈ अभी)
      _me = await store!.get(_p('users', uid!));
      for (final o in ops.where((o) => o.path.startsWith('boards/'))) {
        _entries[o.path.split('/')[1]] = o.kind == WriteKind.delete ? null : {...?o.data, 'at': _now};
      }
    });
  }

  /// हर 30 सेकंड: पढ़ाई-स्क्रीन खुली हो तो presence; सिक्के बदले हों तो (10 मिनट में) sync
  Future<void> tick() async {
    if (!signedIn) return;
    unawaited(takeSeat());
    if (st.tracker.counting) {
      if (_lastPresenceWrite == null || _now.difference(_lastPresenceWrite!) >= CloudBudget.presenceEvery) {
        _lastPresenceWrite = _now;
        await _safe(() => store!.commit([
              WriteOp.set(_p('presence', uid!), {'lastActive': const ServerTime(), 'studying': true, 'exam': st.exam}),
            ]));
      }
    }
    // v0.3.2: मित्रों के लिए "अभी क्या पढ़ रहा" (उसी 4-मिनट ताल पर) + साथ-पढ़ाई के न्योते/सत्र
    await TogetherService.of(this).tick(studying: st.tracker.counting);
    // v0.3.7: "अभी क्या हो रहा" + आपकी परीक्षा के नए सवाल (योग्य छात्र) — घंटी/पत्ता
    await NotifyService.of(st).tickPolls();
    if (_me != null && (_me!['earnedCoins'] as num).toInt() < st.coins.rankEarned) await syncNow();
    // लंबे सत्र में भी प्रगति सुरक्षित (ऐप अचानक बंद हो तो भी) — बदलाव हो तो 30 मिनट में एक बार
    await _autoBackup(const Duration(minutes: 30));
  }

  Future<void> _autoBackup(Duration gap) async {
    if (!signedIn || !st.onboarded) return;
    final last = lastBackupAt;
    if (last != null && _now.difference(last) < gap) return;
    if (!backupDirty) return;
    await backupNow();
  }

  /// ऐप पीछे गया: sync + (दिन में एक बार) backup
  Future<void> onPause() async {
    if (!signedIn) return;
    if (_lastPush == null || _now.difference(_lastPush!) >= CloudBudget.pauseSyncGap) await syncNow(force: true);
    await _autoBackup(CloudBudget.autoBackupEvery);
  }

  /// "अभी N छात्र पढ़ रहे हैं" (count(), 5 मिनट cache)
  Future<int?> studyingNow({bool refresh = false}) async {
    if (!signedIn) return null;
    if (!refresh && _presenceAt != null && _now.difference(_presenceAt!) < CloudBudget.presenceCountTtl) return _presenceCount;
    final n = await _safe(() => store!.count(Q('presence', where: [Where('lastActive', '>', _now.subtract(CloudBudget.presenceWindow))])));
    if (n != null) {
      _presenceCount = n;
      _presenceAt = _now;
    }
    return _presenceCount;
  }

  BoardView? cachedBoard(String boardId) => _boards[boardId];

  /// लीडरबोर्ड: top-N + मेरी रैंक (count) + पिछले सप्ताह की रैंक (एक बार, फिर फ़ोन में याद)
  Future<BoardView?> board({required String exam, bool weekly = true, int top = CloudBudget.commTopN, Duration ttl = CloudBudget.commBoardTtl}) async {
    if (!signedIn) return null;
    final week = weekKeyIST(_now);
    final id = weekly ? boardWeekly(exam, week) : boardOverall(exam);
    final c = _boards[id];
    // 20 दिसं 2026 मूल कारण: पहले शर्त `rows.length >= min(top, rows.length)` हमेशा सच थी — Home की top-3 झलक का cache
    // लीडरबोर्ड (top 50) को लौट आता था ("मेरा ज़िला" में 2 ही नाम, अपनी पंक्ति ग़ायब)। अब cache तभी जब वह इतने या ज़्यादा
    // limit से भरा हो, या बोर्ड में उतने लोग ही न हों (limit से कम पंक्तियाँ आईं = पूरा बोर्ड)।
    final ct = _boardTop[id] ?? 0;
    if (c != null && _now.difference(c.fetchedAt) < ttl && (ct >= top || c.rows.length < ct)) return c;
    final v = await _safe(() async {
      final docs = await store!.query(Q(_p('boards', id, 'entries'), orderBy: 'coins', desc: true, limit: top));
      final rows = <BoardRow>[
        for (final (i, d) in docs.indexed)
          BoardRow(
            uid: d.id,
            username: '${d.data['username'] ?? ''}',
            district: d.data['district'] as String?,
            level: (d.data['level'] as num? ?? 0).toInt(),
            equipped: [for (final x in (d.data['equipped'] as List? ?? const [])) '$x'],
            coins: (d.data['coins'] as num? ?? 0).toInt(),
            studyMin: (d.data['studyMin'] as num? ?? 0).toInt(),
            rank: i + 1,
          ),
      ];
      final mine = rows.where((r) => r.uid == uid).firstOrNull;
      final myCoins = mine?.coins ?? (_entries[id]?['coins'] as num?)?.toInt() ?? 0;
      int? myRank = mine?.rank;
      if (myRank == null && myCoins > 0) {
        myRank = 1 + await store!.count(Q(_p('boards', id, 'entries'), where: [Where('coins', '>', myCoins)]));
      }
      int? lastRank;
      if (weekly) lastRank = await _lastWeekRank(exam, previousWeekKey(week));
      return BoardView(boardId: id, rows: rows, myRank: myRank, myCoins: myCoins, lastWeekRank: lastRank, fetchedAt: _now);
    });
    if (v != null) {
      _boards[id] = v;
      _boardTop[id] = top;
    }
    notifyListeners();
    return v ?? c;
  }

  /// पिछले सप्ताह की मेरी रैंक — "अंतिम" होने के बाद एक बार गिनकर फ़ोन में
  Future<int?> _lastWeekRank(String exam, String week) async {
    final id = boardWeekly(exam, week);
    final saved = (_local['ranks'] as Map?)?[id];
    if (saved is num) return saved.toInt();
    if (!weekIsFinal(week, _now)) return null;
    final e = await store!.get(_p('boards', id, 'entries', uid!));
    final coins = (e?['coins'] as num?)?.toInt();
    if (coins == null) return null;
    final r = 1 + await store!.count(Q(_p('boards', id, 'entries'), where: [Where('coins', '>', coins)]));
    _saveLocal({..._local, 'ranks': {...((_local['ranks'] as Map?) ?? const {}), id: r}});
    return r;
  }

  // ------------------------------------------------------------ ग्रुप

  List<GroupInfo> groups = [];

  Future<List<GroupInfo>> loadGroups() async {
    if (!social) return const [];
    final r = await _safe(() => store!.query(Q('groups', where: [Where('members', 'array-contains', uid)], limit: 20)));
    if (r != null) groups = [for (final d in r) GroupInfo.from(d.id, d.data)];
    notifyListeners();
    return groups;
  }

  /// सूचना-सेवा का listener यही सूची पहले से पढ़ रहा है: वही यहाँ, अलग से पढ़ने का ख़र्च नहीं
  void applyGroups(List<Doc> ds) {
    groups = [for (final d in ds) GroupInfo.from(d.id, d.data)];
    notifyListeners();
  }

  GroupInfo? groupById(String id) => groups.where((g) => g.id == id).firstOrNull;

  /// null = ठीक; वरना l10n key
  Future<String?> createGroup(String name, {String topic = ''}) async => (await newGroup(name, topic: topic)).$2;

  /// नया ग्रुप + चुने दोस्त। (ग्रुप, null) या (null, l10n key)। नियम एक बार में एक ही सदस्य जोड़ने देते हैं।
  Future<(GroupInfo?, String?)> newGroup(String name, {String topic = '', List<FriendRow> friends = const []}) async {
    final (gid, e) = await _createGroup(name, topic);
    if (gid == null) return (null, e);
    var g = groupById(gid);
    if (g == null) return (null, 'cl_offline');
    if (friends.isNotEmpty) await addFriends(g, friends);
    return (groupById(gid) ?? g, null);
  }

  Future<(String?, String?)> _createGroup(String name, String topic) async {
    if (isMinor) return (null, 'cl_minor');
    if (!signedIn) return (null, 'cl_not_signed');
    final n = name.trim();
    if (n.isEmpty || n.length > 40) return (null, 'gr_name_bad');
    final gid = store!.newId();
    final code = makeGroupCode(Random(_now.microsecondsSinceEpoch));
    final ok = await _safe(() async {
      await store!.commit([
        WriteOp.set(_p('groups', gid), {
          'name': n, 'host': uid, 'exam': st.exam, 'members': [uid], 'topic': topic.trim(), 'code': code, 'createdAt': const ServerTime(),
        }),
        WriteOp.set(_p('groupCodes', code), {'gid': gid, 'host': uid}),
        WriteOp.set(_p('groups', gid, 'members', uid!), {'lastMessageAt': DateTime.fromMillisecondsSinceEpoch(0, isUtc: true), 'joinedAt': const ServerTime()}),
      ]);
      await _remember(group: gid);
      return true;
    });
    if (ok == true) await loadGroups();
    return ok == true ? (gid, null) : (null, lastError == 'cl_denied' ? (await banKey() ?? lastError) : lastError ?? 'cl_offline');
  }

  Future<void> _ensureMember(String gid) async {
    final m = await store!.get(_p('groups', gid, 'members', uid!));
    if (m == null) {
      await store!.commit([
        WriteOp.set(_p('groups', gid, 'members', uid!), {'lastMessageAt': DateTime.fromMillisecondsSinceEpoch(0, isUtc: true), 'joinedAt': const ServerTime()}),
      ]);
    } else {
      _lastMessageAt = m['lastMessageAt'] as DateTime?;
    }
  }

  Future<String?> joinByCode(String raw) async {
    if (isMinor) return 'cl_minor';
    if (!signedIn) return 'cl_not_signed';
    final code = raw.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(code)) return 'gr_code_bad';
    final ok = await _safe(() async {
      final c = await store!.get(_p('groupCodes', code));
      if (c == null) return 'gr_code_bad';
      final gid = '${c['gid']}';
      await store!.commit([WriteOp.update(_p('groups', gid), {'members': ArrayUnion([uid]), 'lastJoinCode': code})]);
      await _ensureMember(gid);
      await _remember(group: gid);
      return 'ok';
    });
    if (ok == 'ok') {
      await loadGroups();
      return null;
    }
    return ok ?? (lastError == 'cl_denied' ? (await banKey() ?? 'gr_full') : lastError);
  }

  /// मेज़बान: username से जोड़ें। केवल दोस्त को सीधे जोड़ा जा सकता है (किसी को बिना उसकी हाँ के ग्रुप में न डालें);
  /// बाकी सब कोड से ख़ुद जुड़ते हैं।
  Future<String?> inviteByUsername(GroupInfo g, String name) async {
    if (isMinor) return 'cl_minor';
    final u = name.trim().toLowerCase();
    final r = await _safe(() async {
      final m = await store!.get(_p('usernames', u));
      if (m == null) return 'un_not_found';
      return await _addOne(g, '${m['uid']}', u) ?? 'ok';
    });
    if (r == 'ok') {
      await loadGroups();
      return null;
    }
    return r ?? lastError;
  }

  Future<String?> _addOne(GroupInfo g, String other, String name) async {
    if (g.members.length >= 10) return 'gr_full';
    final f = await store!.get(_p('friends', uid!, 'list', other));
    if (f?['status'] != 'ok') return 'gc_need_friend';
    await store!.commit([WriteOp.update(_p('groups', g.id), {'members': ArrayUnion([other])})]);
    unawaited(TickerService.of(this).post('grp', otherUid: other, otherName: name));
    return null;
  }

  /// चुने हुए दोस्त एक-एक करके। null = सब जुड़े; वरना पहली अड़चन
  Future<String?> addFriends(GroupInfo g, List<FriendRow> l) async {
    if (isMinor) return 'cl_minor';
    String? err;
    var cur = g.members.length;
    for (final f in l) {
      if (g.members.contains(f.uid)) continue;
      if (cur >= 10) {
        err ??= 'gr_full';
        break;
      }
      final r = await _safe(() async => await _addOne(g, f.uid, f.username) ?? 'ok');
      r == 'ok' ? cur++ : err ??= r ?? lastError;
    }
    await loadGroups();
    return err;
  }

  /// हटाना + नया कोड एक साथ: हटाया हुआ छात्र पुराने कोड से वापस नहीं आ सकता
  Future<String?> removeMember(GroupInfo g, String member) async {
    final r = await _safe(() async {
      final code = _freshCode();
      await store!.commit([
        WriteOp.update(_p('groups', g.id), {'members': ArrayRemove([member]), 'code': code}),
        ..._codeOps(g, code),
        WriteOp.delete(_p('groups', g.id, 'members', member)),
      ]);
      return true;
    });
    await loadGroups();
    return r == true ? null : lastError;
  }

  String _freshCode() => makeGroupCode(Random(_now.microsecondsSinceEpoch ^ uid.hashCode));
  List<WriteOp> _codeOps(GroupInfo g, String code) => [
        WriteOp.set(_p('groupCodes', code), {'gid': g.id, 'host': uid}),
        if (g.code.isNotEmpty && g.code != code) WriteOp.delete(_p('groupCodes', g.code)),
      ];

  /// कोड ग़लत जगह फैल गया: नया कोड, पुराना उसी पल बेकार
  Future<String?> newGroupCode(GroupInfo g) async {
    final r = await _safe(() async {
      final code = _freshCode();
      await store!.commit([WriteOp.update(_p('groups', g.id), {'code': code}), ..._codeOps(g, code)]);
      return true;
    });
    await loadGroups();
    return r == true ? null : lastError;
  }

  Future<String?> renameGroup(GroupInfo g, String name, String topic) async {
    final n = name.trim();
    if (n.isEmpty || n.length > 40) return 'gr_name_bad';
    final r = await _safe(() async {
      await store!.commit([WriteOp.update(_p('groups', g.id), {'name': n, 'topic': topic.trim()})]);
      return true;
    });
    await loadGroups();
    return r == true ? null : lastError;
  }

  // "ग्रुप की आज की आग": हर सदस्य के अपने दस्तावेज़ में आज के मिनट (केवल ग्रुप के लोग पढ़ सकते हैं)
  final Map<String, DateTime> _dayAt = {};

  /// ग्रुप खुला: मेरा दस्तावेज़ हो, और आज के मिनट 10 मिनट में एक बार से ज़्यादा न लिखें
  Future<void> _touchDay(String gid) async {
    final min = (st.tracker.todaySeconds ~/ 60).clamp(0, 1440);
    final last = _dayAt[gid];
    if (min == 0 || (last != null && _now.difference(last) < const Duration(minutes: 10))) return;
    _dayAt[gid] = _now;
    await store!.commit([WriteOp.update(_p('groups', gid, 'members', uid!), {'day': dayKey(_now), 'min': min})]);
  }

  /// uid → आज के मिनट (एक query, अधिकतम 10 दस्तावेज़)
  Future<Map<String, int>> groupToday(GroupInfo g) async {
    final r = await _safe(() async {
      await _ensureMember(g.id);
      await _touchDay(g.id);
      return store!.query(Q(_p('groups', g.id, 'members'), limit: 10));
    });
    return {for (final d in r ?? const <Doc>[]) d.id: d.data['day'] == dayKey(_now) ? (d.data['min'] as num? ?? 0).toInt() : 0};
  }

  /// छोड़ें: मेज़बान हो तो मेज़बानी अगले सदस्य को; अकेला हो तो ग्रुप मिटे
  Future<String?> leaveGroup(GroupInfo g) async {
    final r = await _safe(() => _leave(g));
    await loadGroups();
    return r == true ? null : lastError;
  }

  Future<bool> _leave(GroupInfo g) async {
    final others = g.members.where((m) => m != uid).toList();
    if (g.host == uid) {
      if (others.isEmpty) {
        final msgs = await store!.query(Q(_p('groups', g.id, 'messages'), limit: 500));
        final mem = await store!.query(Q(_p('groups', g.id, 'members'), limit: 20));
        await store!.commit([
          for (final m in msgs) WriteOp.delete(_p('groups', g.id, 'messages', m.id)),
          for (final m in mem) WriteOp.delete(_p('groups', g.id, 'members', m.id)),
          WriteOp.delete(_p('groupCodes', g.code)),
          WriteOp.delete(_p('groups', g.id)),
        ]);
        return true;
      }
      await store!.commit([WriteOp.update(_p('groups', g.id), {'host': others.first})]);
      // अब मैं साधारण सदस्य — ख़ुद को हटाएँ (code-दस्तावेज़ पुराने मेज़बान के नाम है; नया मेज़बान नया code नहीं बनाता)
    }
    await store!.commit([
      WriteOp.delete(_p('groups', g.id, 'members', uid!)),
      WriteOp.update(_p('groups', g.id), {'members': ArrayRemove([uid])}),
    ]);
    return true;
  }

  /// सदस्य + "ऑनलाइन" बिंदु (presence ≤ CloudBudget.presenceWindow)
  Future<List<MemberRow>> members(GroupInfo g) async {
    final today = await groupToday(g);
    final r = await _safe(() async {
      final out = <MemberRow>[];
      for (final m in g.members) {
        final p = await store!.get(_p('users', m));
        final pr = await store!.get(_p('presence', m));
        final last = pr?['lastActive'] as DateTime?;
        out.add(MemberRow(
          uid: m,
          username: '${p?['username'] ?? '—'}',
          level: (p?['level'] as num? ?? 0).toInt(),
          online: last != null && _now.difference(last) <= CloudBudget.presenceWindow,
          todayMin: today[m] ?? 0,
        ));
      }
      return out;
    });
    return r ?? const [];
  }

  // ------------------------------------------------------------ चैट (साधारण ग्रुप और शिक्षक का ग्रुप, दोनों इसी से)

  static ChatMsg _msg(Doc d) =>
      ChatMsg(id: d.id, uid: '${d.data['uid']}', name: '${d.data['name'] ?? ''}', text: '${d.data['text'] ?? ''}', at: d.data['at'] as DateTime?, q: d.data['q'] as String?);

  /// चैट-स्क्रीन खुली रहने तक (listener): सबसे नए [CloudBudget.chatPage] संदेश, नया पहले
  Stream<List<ChatMsg>> roomMessages(ChatRoom r) {
    if (!signedIn) return const Stream.empty();
    if (r.isGroup) unawaited(_safe(() => _ensureMember(r.id)));
    return store!.watch(Q('${r.path}/messages', orderBy: 'at', desc: true, limit: CloudBudget.chatPage)).map((ds) => [for (final d in ds) _msg(d)]);
  }

  /// [before] से पुराने संदेश (नया पहले); null = पढ़े नहीं जा सके
  Future<List<ChatMsg>?> olderMessages(ChatRoom r, DateTime before) async {
    final ds = await _safe(() => store!.query(Q('${r.path}/messages', where: [Where('at', '<', before)], orderBy: 'at', desc: true, limit: CloudBudget.chatPage)));
    return ds == null ? null : [for (final d in ds) _msg(d)];
  }

  /// अपना संदेश, या ग्रुप-एडमिन/शिक्षक किसी का भी (नियम भी यही जाँचते हैं)। null = हटा दिया
  Future<String?> deleteMessage(ChatRoom r, String mid) async {
    final ok = await _safe(() async {
      await store!.commit([WriteOp.delete('${r.path}/messages/$mid')]);
      return true;
    });
    return ok == true ? null : lastError;
  }

  Stream<List<ChatMsg>> messages(GroupInfo g) => roomMessages(ChatRoom.group(g));

  int secondsToNextMessage() => secondsUntilNextMessage(_lastMessageAt, _now);

  /// सर्वर ने मना किया: क्या इस खाते पर संचालक की रोक है? (तब "फिर कोशिश करें" कहना ग़लत होगा) null = रोक नहीं
  Future<String?> banKey() async {
    final denied = lastError;
    final u = (await _safe(() => store!.get('bans/$uid')))?['until'];
    lastError = denied;
    return u is DateTime && u.isAfter(_now) ? 'md_you' : null;
  }

  Future<void>? _sendQueue;

  Future<String?> send(GroupInfo g, String raw) => sendTo(ChatRoom.group(g), raw);

  /// null = भेजा; वरना l10n key। v0.3.8: कोई इंतज़ार-सीमा नहीं — बहुत जल्दी भेजे संदेश कतार में (1 s की छिपी दूरी, नियम)।
  /// [q] = साथ जाने वाला MCQ
  Future<String?> sendTo(ChatRoom g, String raw, {String? q}) async {
    if (isMinor) return 'cl_minor';
    // लंबी संख्या या लिंक वाला प्रश्न: अंक छिपाने से प्रश्न ग़लत हो जाएगा, इसलिए भेजते ही नहीं
    if (q != null && (q.length > 1200 || maskMessage(q).phone)) return 'ag_no';
    final m = maskMessage(raw);
    if (m.text.isEmpty) return 'ch_empty';
    if (m.text.length > 300) return 'ch_long';
    if (!g.canWrite(uid)) return 'gc_read_only';
    final prev = _sendQueue;
    final done = Completer<void>();
    _sendQueue = done.future;
    try {
      if (prev != null) await prev;
      Future<bool?> once() async {
        final last = _lastMessageAt;
        final left = last == null ? 0 : CloudBudget.messageGap.inMilliseconds - _now.difference(last).inMilliseconds;
        if (left > 0) await Future<void>.delayed(Duration(milliseconds: left.clamp(0, CloudBudget.messageGap.inMilliseconds) + 80));
        return _safe(() async {
          await store!.commit([
            // साधारण ग्रुप में घड़ी सदस्य-दस्तावेज़ में है; शिक्षक के ग्रुप में अलग clock/ (शिक्षक का सदस्य-दस्तावेज़ नहीं होता)
            g.isGroup
                ? WriteOp.update(_p('groups', g.id, 'members', uid!), {'lastMessageAt': const ServerTime()})
                : WriteOp.set('${g.path}/clock/$uid', {'lastMessageAt': const ServerTime()}),
            WriteOp.set('${g.path}/messages/${store!.newId()}', {'uid': uid, 'name': g.myName ?? username ?? '', 'text': m.text, 'at': const ServerTime(), 'q': ?q}),
          ]);
          _lastMessageAt = _now;
          return true;
        });
      }

      var r = await once();
      // घड़ी का छोटा अंतर (सर्वर ने 1 s पूरा नहीं माना) — एक बार फिर, चुपचाप
      if (r != true && lastError == 'cl_denied') {
        await Future<void>.delayed(const Duration(milliseconds: 1200));
        r = await once();
      }
      if (r == true) return null;
      return lastError == 'cl_denied' ? (await banKey() ?? 's8_ch_retry') : lastError;
    } finally {
      done.complete();
    }
  }

  /// शिकायत। [why] = कारण का छोटा कोड, [img] = सबूत (ऐप का स्क्रीनशॉट, ≤ 60 KB JPEG) — निदेशक (20 दिसं): रिपोर्ट बिना
  /// कारण और सबूत के नहीं (कई लोग मिलकर किसी को झूठी रिपोर्ट से ब्लॉक न करा सकें)।
  Future<bool> report({required String kind, required String target, String? gid, String? mid, String text = '', String? why, Uint8List? img}) async =>
      (await _safe(() async {
        await store!.commit([
          WriteOp.set(_p('reports', store!.newId()), {
            'reporter': uid, 'kind': kind, 'target': target, 'gid': ?gid, 'mid': ?mid,
            if (text.isNotEmpty) 'text': text.length > 500 ? text.substring(0, 500) : text, 'why': ?why, 'img': ?img, 'at': const ServerTime(),
          }),
        ]);
        return true;
      })) ==
      true;

  // ------------------------------------------------------------ मित्र (दोनों की हाँ)

  Future<List<FriendRow>> friends() async {
    if (!signedIn) return const [];
    final r = await _safe(() => store!.query(Q(_p('friends', uid!, 'list'), limit: 100)));
    final rows = [for (final d in r ?? const <Doc>[]) friendRowOf(d)];
    if (r != null && signedIn) PhotoService.of(this).noteMutual([for (final f in rows) if (f.status == 'ok') f.uid]);
    return rows;
  }

  static FriendRow friendRowOf(Doc d) =>
      FriendRow(uid: d.id, username: '${d.data['username'] ?? ''}', status: '${d.data['status']}', challenge: d.data['ch'] == true);

  /// [withChallenge]: v0.3.3 — ग़ैर-मित्र को चुनौती = निवेदन पर `ch: true` (दूसरी तरफ़ "दोस्ती + चुनौती" दिखे)
  Future<String?> requestFriend(String name, {bool withChallenge = false}) async {
    if (isMinor) withChallenge = false; // 18 से कम: चुनौती बंद, केवल दोस्ती (अपने आयु-वर्ग में)
    final u = name.trim().toLowerCase();
    if (u == username) return 'fr_self';
    final r = await _safe(() async {
      final m = await store!.get(_p('usernames', u));
      if (m == null) return 'un_not_found';
      final other = '${m['uid']}';
      final op = await store!.get(_p('users', other));
      if ((op?['minor'] == true) != isMinor) return 'cl_age_group';
      final (quota, full) = await FindService.of(this).quota(other);
      if (full) return 'ff_limit';
      await store!.commit([
        WriteOp.set(_p('friends', uid!, 'list', other), {'status': 'out', 'username': u, 'at': const ServerTime(), if (withChallenge) 'ch': true}),
        WriteOp.set(_p('friends', other, 'list', uid!), {'status': 'in', 'username': username, 'at': const ServerTime(), if (withChallenge) 'ch': true}),
        ?quota,
      ]);
      return 'ok';
    });
    return r == 'ok' ? null : (r ?? lastError);
  }

  Future<bool> acceptFriend(FriendRow f) async =>
      (await _safe(() async {
        await store!.commit([
          WriteOp.update(_p('friends', uid!, 'list', f.uid), {'status': 'ok', 'username': f.username, 'at': const ServerTime()}),
          WriteOp.update(_p('friends', f.uid, 'list', uid!), {'status': 'ok', 'username': username, 'at': const ServerTime()}),
        ]);
        unawaited(TickerService.of(this).post('fr', otherUid: f.uid, otherName: f.username));
        return true;
      })) ==
      true;

  Future<bool> removeFriend(FriendRow f) async {
    // उस व्यक्ति के साथ के लाइव मैच भी (मित्र न रहे तो चैलेंज भी नहीं)
    await LiveService.of(this).removeWith(f.uid);
    return (await _safe(() async {
          await store!.commit([WriteOp.delete(_p('friends', uid!, 'list', f.uid)), WriteOp.delete(_p('friends', f.uid, 'list', uid!))]);
          return true;
        })) ==
        true;
  }

  // ------------------------------------------------------------ खाता और डेटा मिटाना

  /// क्रम: संदेश गुमनाम → ग्रुप छोड़ें → मित्र-कड़ियाँ → सवाल-जवाब गुमनाम/फ़ोटो → बोर्ड/presence/प्रगति/निजी/प्रोफ़ाइल/username → Auth user → फ़ोन का डेटा।
  /// null = पूरा; वरना l10n key (जो मिट चुका वह मिटा रहता है; दोबारा चलाने पर बाकी)
  Future<String?> deleteAccount() async {
    if (!available || uid == null) {
      await st.resetAll();
      return null;
    }
    busy = true;
    notifyListeners();
    try {
      final me = uid!;
      await _dropSeat();
      await _loadMeta();
      // 1) ग्रुप: अपने संदेश गुमनाम, फिर छोड़ें
      final mine = await store!.query(Q('groups', where: [Where('members', 'array-contains', me)], limit: 50));
      final gids = {..._metaGroups, for (final d in mine) d.id};
      for (final gid in gids) {
        final msgs = await store!.query(Q(_p('groups', gid, 'messages'), where: [Where('uid', '==', me)], limit: 500));
        if (msgs.isNotEmpty) {
          await store!.commit([for (final m in msgs) WriteOp.update(_p('groups', gid, 'messages', m.id), {'uid': 'deleted', 'name': ''})]);
        }
      }
      for (final d in mine) {
        await _leave(GroupInfo.from(d.id, d.data));
      }
      // 1b) शिक्षक के ग्रुप: मेरे बनाए और जिनमें मैं छात्र हूँ (सुविधा बंद हो तो कुछ नहीं लिखा, इसलिए कुछ नहीं पढ़ना)
      if (tutorOn) await TutorService.deleteMine(store!, me);
      // 2) मित्र-कड़ियाँ (दोनों तरफ़)
      final fr = await store!.query(Q(_p('friends', me, 'list'), limit: 200));
      if (fr.isNotEmpty) {
        await store!.commit([
          for (final f in fr) ...[WriteOp.delete(_p('friends', me, 'list', f.id)), WriteOp.delete(_p('friends', f.id, 'list', me))],
        ]);
      }
      // 2b) सवाल-जवाब: मेरे सवाल/जवाब गुमनाम, फ़ोटो मिटें; Coin Loot के न्योते
      await deleteMyQaData(store!, me);
      await deleteMyLootData(store!, me);
      // 2c) लाइव मैच + पुरानी चुनौतियाँ (दोनों तरफ़), घड़ी-नमूना और सूचना-token (users/{me}/private/push)
      await LiveService.deleteMine(store!, me);
      await PushService.instance.forget(store!, me);
      // 2d) v0.3.7: "अभी क्या हो रहा" की मेरी घटनाएँ, दोस्तों वाली फ़ोटो
      await TickerService.purge(store!, me);
      await PhotoService.deleteMine(store!, me);
      // 3) बाकी दस्तावेज़
      final prog = await store!.query(Q(_p('users', me, 'progress'), limit: 50));
      final pub = await store!.get(_p('users', me));
      final week = weekKeyIST(_now);
      final boards = {
        ..._metaBoards,
        for (final e in st.profile.exams) ...[boardOverall(e), boardWeekly(e, week), boardWeekly(e, previousWeekKey(week))],
      };
      final inSearch = await FindService.of(this).purgeOps(me);
      await store!.commit([
        for (final b in boards) WriteOp.delete(_p('boards', b, 'entries', me)),
        WriteOp.delete(_p('presence', me)),
        WriteOp.delete(_p('friendStatus', me)),
        for (final p in prog) WriteOp.delete(_p('users', me, 'progress', p.id)),
        WriteOp.delete(_p('users', me, 'private', 'profile')),
        WriteOp.delete(_p('users', me, 'private', 'meta')),
        WriteOp.delete(_p('users', me, 'private', 'push')),
        for (final x in const ['session', 'session_c']) WriteOp.delete(_p('users', me, 'private', x)),
        WriteOp.delete(_p('users', me)),
        ...inSearch,
        if (pub?['username'] != null) WriteOp.delete(_p('usernames', '${pub!['username']}')),
      ]);
      // 4) Google/Firebase खाता (हाल का login चाहिए हो तो दोबारा)
      try {
        await auth!.deleteUser();
      } on CloudError catch (e) {
        if (e.code != 'requires-recent-login') rethrow;
        if (!await auth!.reauthenticate()) return 'cl_relogin';
        await auth!.deleteUser();
      }
      // 5) फ़ोन
      status = CloudStatus.signedOut;
      username = null;
      _me = null;
      await st.resetAll();
      return null;
    } on CloudError catch (e) {
      logCloudError('cloud.delete', e);
      return e.code == 'requires-recent-login' ? 'cl_relogin' : cloudErrorKey(e);
    } catch (e) {
      logCloudError('cloud.delete', e);
      return 'cl_failed_code:other';
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}


/// कमाए बिल्लों के id (सार्वजनिक प्रोफ़ाइल, ≤ 30) — इसी फ़ोन के असली डेटा से
List<String> publicBadges(AppState st) {
  try {
    return [for (final b in evaluateBadges(AchInput.fromApp(st))) if (b.earned) b.def.id].take(30).toList();
  } catch (_) {
    return const [];
  }
}
