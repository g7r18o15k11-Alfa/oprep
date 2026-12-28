// दोस्त-खोज (निदेशक, 28 दिसं 2026): नाम, username, ज़िला और परीक्षा से।
//  * search/{uid} केवल तब बनता है जब छात्र ख़ुद खोज चालू करे (लिंग चुनकर, यह पढ़कर कि दूसरों को क्या दिखेगा)
//  * पुरुष को केवल पुरुष, महिला को केवल महिला: सर्वर के नियम भी यही रोकते हैं (firestore.rules match /search)
//  * 18 से कम और "अन्य" किसी सूची में नहीं; "मुझे खोज में न दिखाएँ" = on:false
//  * एक पन्ना = 20; रोज़ (24 घंटे में) 20 अनुरोध (friendQuota/{uid}, नियम भी जाँचता है)
import 'dart:async';
import 'dart:convert';

import '../core/app_state.dart';
import '../engine/name_key.dart';
import 'cloud_service.dart';
import 'doc_store.dart';
import 'together_service.dart';

/// खोज में मिला एक छात्र (सर्वर से केवल इतना ही आता है)
class FoundPerson {
  const FoundPerson({required this.uid, required this.username, this.name = '', this.district = '', this.exams = const [], this.level = 0, this.equipped = const []});
  final String uid, username, name, district;
  final List<String> exams, equipped;
  final int level;

  static FoundPerson from(Doc d) => FoundPerson(
        uid: d.id,
        username: '${d.data['u'] ?? ''}',
        name: '${d.data['n'] ?? ''}',
        district: '${d.data['d'] ?? ''}',
        exams: [for (final k in (d.data['ex'] as Map? ?? const {}).keys) '$k'],
        level: (d.data['lv'] as num? ?? 0).toInt(),
        equipped: [for (final x in (d.data['eq'] as List? ?? const [])) '$x'],
      );
}

/// क्या खोजना है: [text] नाम या username का टुकड़ा, [district] जैसा लिखा/चुना, [exam] परीक्षा-id
class FindQuery {
  const FindQuery({this.text = '', this.district = '', this.exam});
  final String text, district;
  final String? exam;

  bool get hasText => nameQueryKey(text) != null || userQueryKey(text) != null;
  bool get hasDistrict => districtKey(district).isNotEmpty;

  /// नाम के कम-से-कम दो अक्षर या ज़िला; केवल परीक्षा से पूरी सूची नहीं
  bool get ready => hasDistrict && text.trim().isEmpty || hasText;
}

class FindPage {
  const FindPage(this.rows, {this.next});
  final List<FoundPerson> rows;

  /// अगला पन्ना यहाँ से (null = और नहीं)
  final String? next;
}

class FindService {
  FindService._(this.cloud);
  static final _inst = Expando<FindService>();
  static FindService of(CloudService c) => _inst[c] ??= FindService._(c);
  final CloudService cloud;

  static const pageSize = 20;
  static const dailyRequests = 20;

  AppState get _st => cloud.st;
  DocStore get _db => cloud.store!;

  String? _for; // किस खाते का नीचे वाला हाल है
  Map<String, dynamic>? _me;

  /// मेरा लिंग खोज में: 'M' / 'F' / 'T'; null = अभी चुना नहीं
  String? get gender => _for == cloud.uid ? (_me?['g'] as String?) : null;
  bool get visible => _for == cloud.uid && _me?['on'] == true;

  /// नाम-सूची वाली खोज चल सकती है?
  bool get canList => !cloud.isMinor && (gender == 'M' || gender == 'F');

  /// मेरा दस्तावेज़ एक बार पढ़ें। विफल हो तो CloudError।
  Future<void> load({bool force = false}) async {
    final id = cloud.uid;
    if (id == null || (!force && _for == id)) return;
    final d = await _db.get('search/$id');
    _me = d;
    _for = id;
    // नाम/ज़िला/परीक्षा किसी और फ़ोन या पन्ने से बदले हों तो खोज में भी ताज़ा
    if (d != null) await refresh();
  }

  Map<String, Object?> _doc(String g, bool on) {
    final p = _st.profile;
    final name = publicName(p.name);
    final d = publicName(p.district ?? '');
    return {
      'u': cloud.username,
      'n': name,
      if (d.isNotEmpty) 'd': d,
      if (d.isNotEmpty) 'dk': districtKey(d),
      'ex': {for (final e in p.exams.take(6)) e: true},
      'lv': _st.coins.levelIndex.clamp(0, 20),
      'eq': _st.coins.equippedSet.take(12).toList(),
      'k': searchKeys(name: name, username: cloud.username ?? ''),
      'g': g,
      'on': on && g != 'T' && !cloud.isMinor,
    };
  }

  static String _sig(Map<String, Object?> d) => jsonEncode({for (final k in (d.keys.toList()..sort())) if (k != 'at') k: d[k] is Map ? ((d[k] as Map).keys.toList()..sort()) : d[k]});

  Future<void> _write(Map<String, Object?> d) async {
    await _db.commit([WriteOp.set('search/${cloud.uid}', {...d, 'at': const ServerTime()})]);
    _me = {...d};
    _for = cloud.uid;
  }

  /// पहली बार: लिंग चुनकर खोज चालू। लिंग बाद में यहाँ से नहीं बदलता।
  Future<String?> start(String g) => _try(() async {
        await load();
        await _write(_doc(gender ?? g, true));
      });

  /// "मुझे खोज में दिखाएँ" चालू/बंद
  Future<String?> setVisible(bool on) => _try(() => _write(_doc(gender!, on)));

  /// नाम, username, ज़िला, परीक्षा या लेवल बदला हो तो खोज में भी वही (खोज चालू न की हो तो कुछ नहीं)
  Future<void> refresh() async {
    if (_for != cloud.uid) return load(); // load ख़ुद refresh बुलाता है
    final g = gender;
    if (g == null || !cloud.signedIn || cloud.username == null) return;
    final d = _doc(g, visible);
    if (_sig(d) != _sig(_me!.cast<String, Object?>())) await _write(d);
  }

  /// पीछे से चलने वाला [refresh]: विफल हो तो चुप, अगली बार फिर
  Future<void> refreshQuiet() async {
    try {
      await refresh();
    } on CloudError catch (e) {
      logCloudError('find.refresh', e);
    }
  }

  Future<String?> _try(Future<void> Function() f) async {
    try {
      await f();
      return null;
    } on CloudError catch (e) {
      logCloudError('find', e);
      return cloudErrorKey(e);
    }
  }

  // ------------------------------------------------------------ खोज

  /// एक पन्ना। विफल हो तो CloudError।
  Future<FindPage> search(FindQuery q, {String? after}) async {
    final g = gender;
    if (!canList || g == null || !q.ready) return const FindPage([]);
    final base = [
      const Where('on', '==', true),
      Where('g', '==', g),
      if (q.hasDistrict) Where('dk', '==', districtKey(q.district)),
      if (q.exam != null) Where('ex.${q.exam}', '==', true),
    ];
    final hide = {cloud.uid, ...TogetherService.of(cloud).blocked};
    final out = <String, FoundPerson>{};
    void take(Iterable<Doc> l, [bool Function(FoundPerson)? ok]) {
      for (final d in l) {
        final p = FoundPerson.from(d);
        if (!hide.contains(p.uid) && (ok == null || ok(p))) out[p.uid] ??= p;
      }
    }

    // username: केवल पहले पन्ने पर, सबसे ऊपर
    final uk = userQueryKey(q.text);
    if (after == null && uk != null) {
      final l = await _db.query(Q('search', where: [...base, Where('k', 'array-contains', uk)], byId: true, limit: pageSize));
      take(l);
      // पूरा username लिखा हो तो वही सबसे ऊपर
      final exact = out.values.where((p) => '@${p.username}' == uk).firstOrNull;
      if (exact != null) {
        final rest = {...out}..remove(exact.uid);
        out
          ..clear()
          ..[exact.uid] = exact
          ..addAll(rest);
      }
    }
    final nk = nameQueryKey(q.text);
    if (q.text.trim().isNotEmpty && nk == null) return FindPage(out.values.toList());
    String? cur = after;
    // एक पन्ने में सब छँट जाएँ (जैसे दूसरा शब्द न मिले) तो आगे के, अधिकतम चार
    for (var i = 0; i < 4; i++) {
      final l = await _db.query(Q('search', where: [...base, if (nk != null) Where('k', 'array-contains', nk)], byId: true, after: cur, limit: pageSize + 1));
      final more = l.length > pageSize;
      final part = more ? l.sublist(0, pageSize) : l;
      take(part, nk == null ? null : (p) => nameMatches(p.name, q.text));
      cur = more ? part.last.id : null;
      if (cur == null || out.length >= 5) break;
    }
    return FindPage(out.values.toList(), next: cur);
  }

  // ------------------------------------------------------------ रोज़ की गिनती

  /// [other] को अनुरोध के साथ उसी batch में जाने वाली गिनती। null = गिनती नहीं चाहिए (खोज चालू नहीं की)। (op, भरी हुई?)
  Future<(WriteOp?, bool)> quota(String other) async {
    try {
      await load();
    } on CloudError {
      return (null, false); // पुराने नियम/नेट: अनुरोध अपना नतीजा ख़ुद बताएगा
    }
    if (gender == null) return (null, false);
    final path = 'friendQuota/${cloud.uid}';
    final d = await _db.get(path);
    final from = d?['from'] as DateTime?;
    final n = (d?['n'] as num? ?? 0).toInt();
    if (from == null || !_st.now.isBefore(from.add(const Duration(hours: 24)))) {
      return (WriteOp.set(path, {'n': 1, 'from': const ServerTime(), 'at': const ServerTime(), 'to': other}), false);
    }
    if (n >= dailyRequests) return (null, true);
    return (WriteOp.update(path, {'n': n + 1, 'at': const ServerTime(), 'to': other}), false);
  }

  /// "लिंग ग़लत चुन लिया": ALFA टीम को (छात्र ख़ुद नहीं बदल सकता)
  Future<bool> askGenderFix() => cloud.report(kind: 'gender', target: cloud.uid!, text: '@${cloud.username} g=$gender');

  /// खाता मिटाने पर (users/{uid} मिटने वाले batch में)
  Future<List<WriteOp>> purgeOps(String uid) async {
    try {
      if (await _db.get('search/$uid') == null) return const [];
    } on CloudError catch (e) {
      if (e.code != 'permission-denied') rethrow; // नेट टूटा: अधूरा न मिटे
      return const [];
    }
    return [WriteOp.delete('search/$uid'), WriteOp.delete('friendQuota/$uid')];
  }
}
