// संचालक (निदेशक) का काम (28 दिसं 2026): आई रिपोर्ट पढ़ना, सबूत मिलाना, संदेश हटाना, लिखने पर रोक लगाना/हटाना।
// यहाँ की पहचान केवल पन्ना दिखाने के लिए है। असली अधिकार firestore.rules का isMod() जाँचता है (Google का जाँचा हुआ ईमेल)।
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../core/promo.dart' show emailHash;
import 'cloud_service.dart';
import 'doc_store.dart';

/// संचालक के ईमेल का SHA-256। firestore.rules के isMod() में हूबहू यही सूची (टेस्ट दोनों को मिलाता है)।
const modHashes = {
  '6843c04af5d47eaf089ea82366bbe7ec7036939e35b3df97e931e346f5011302',
  '0fa2a13ecd22ba48941b1bcb6c9d6e8d0e2970ab84fcdffe5fe8c8e39d9de8cc',
};

class ModReport {
  const ModReport({required this.id, required this.reporter, required this.kind, required this.target, this.gid, this.mid, this.text = '', this.why, this.img, this.at, this.done});

  factory ModReport.from(Doc d) {
    final m = d.data;
    final b = m['img'];
    return ModReport(
      id: d.id,
      reporter: '${m['reporter'] ?? ''}',
      kind: '${m['kind'] ?? ''}',
      target: '${m['target'] ?? ''}',
      gid: m['gid'] as String?,
      mid: m['mid'] as String?,
      text: '${m['text'] ?? ''}',
      why: m['why'] as String?,
      img: b is Uint8List ? b : (b is List<int> ? Uint8List.fromList(b) : null),
      at: m['at'] as DateTime?,
      done: m['st'] as String?,
    );
  }

  final String id, reporter, kind, target, text;
  final String? gid, mid, why;
  final Uint8List? img;
  final DateTime? at;

  /// null = फ़ैसला बाकी; del | ban | both | none
  final String? done;

  /// रिपोर्ट किसी छात्र पर है (AI के जवाब पर नहीं)
  bool get onPerson => kind != 'ai';
  bool get canRemove => const {'message', 'photo', 'qa_q', 'qa_a'}.contains(kind);
}

/// सर्वर पर अभी असल में क्या है। छात्र की लिखी नकल पर अकेले भरोसा नहीं: झूठी रिपोर्ट यहीं पकड़ में आती है।
class ModProof {
  const ModProof({this.path, this.author, this.name, this.text, this.q, this.photo, this.reporter, this.bannedUntil});

  /// हटाने लायक चीज़ का पता (null = अब सर्वर पर नहीं)
  final String? path;

  /// असली लेखक
  final String? author, name, text;

  /// संदेश के साथ का MCQ
  final String? q;
  final Uint8List? photo;

  /// रिपोर्ट करने वाले का username
  final String? reporter;
  final DateTime? bannedUntil;
}

class BanRow {
  const BanRow(this.uid, this.name, this.until);
  final String uid, name;
  final DateTime until;
}

class ModService {
  ModService(this.cloud);
  final CloudService cloud;

  static const page = 30;

  /// "हमेशा" की रोक
  static final forever = DateTime.utc(2100);
  static bool isForever(DateTime d) => d.year >= 2099;

  @visibleForTesting
  static final testHashes = <String>{};

  static bool allowed(CloudService c) => c.signedIn && c.email != null && {...modHashes, ...testHashes}.contains(emailHash(c.email!));

  DocStore get _db => cloud.store!;

  Future<List<ModReport>> reports() async => [for (final d in await _db.query(const Q('reports', orderBy: 'at', desc: true, limit: page))) ModReport.from(d)];

  Future<List<BanRow>> bans() async {
    final now = cloud.st.now;
    return [
      for (final d in await _db.query(const Q('bans', limit: 100)))
        if (d.data['until'] case final DateTime u when u.isAfter(now)) BanRow(d.id, '${d.data['name'] ?? ''}', u),
    ];
  }

  Future<String?> _name(String uid) async => (await _db.get('users/$uid'))?['username'] as String?;

  Future<ModProof> proof(ModReport r) async {
    String? path;
    Map<String, dynamic>? d;
    Uint8List? photo;
    final gid = r.gid, mid = r.mid;
    switch (r.kind) {
      case 'message' when gid != null && mid != null:
        // साधारण ग्रुप, फिर शिक्षक का ग्रुप
        for (final col in const ['groups', 'batches']) {
          path = '$col/$gid/messages/$mid';
          d = await _getOrNull(path);
          if (d != null) break;
        }
      case 'qa_q' when gid != null:
        d = await _db.get(path = 'qa/$gid');
      case 'qa_a' when gid != null && mid != null:
        d = await _db.get(path = 'qa/$gid/ans/$mid');
      case 'photo':
        d = await _db.get(path = 'photo/${r.target}');
        final b = d?['b'];
        photo = b is Uint8List ? b : (b is List<int> ? Uint8List.fromList(b) : null);
    }
    final gone = d == null || d['hidden'] == true;
    final author = d?['uid'] as String? ?? (r.onPerson ? r.target : null);
    final ban = author == null || author == 'deleted' ? null : (await _db.get('bans/$author'))?['until'] as DateTime?;
    final q = d?['q'];
    return ModProof(
      path: gone ? null : path,
      author: author,
      name: author == null || author == 'deleted' ? null : await _name(author),
      text: d == null || photo != null ? null : '${d['text'] ?? ''}',
      q: q is String ? q : null,
      photo: photo,
      reporter: await _name(r.reporter),
      bannedUntil: ban != null && ban.isAfter(cloud.st.now) ? ban : null,
    );
  }

  /// शिक्षक के ग्रुप वाले नियम न चढ़े हों तो "अनुमति नहीं" = नहीं मिला
  Future<Map<String, dynamic>?> _getOrNull(String path) async {
    try {
      return await _db.get(path);
    } on CloudError catch (e) {
      if (e.code == 'permission-denied') return null;
      rethrow;
    }
  }

  /// फ़ैसला एक ही बार में लिखा जाता है: हटाना, रोक और रिपोर्ट का निशान साथ, या कुछ भी नहीं। null = हो गया
  Future<String?> decide(ModReport r, ModProof p, {bool remove = false, DateTime? banUntil, bool banReporter = false}) async {
    final del = remove && p.path != null;
    // झूठी रिपोर्ट: रोक रिपोर्ट करने वाले पर
    final who = banReporter ? r.reporter : p.author;
    final ban = banUntil != null && who != null;
    return _write([
      if (del) r.kind.startsWith('qa_') ? WriteOp.update(p.path!, {'hidden': true}) : WriteOp.delete(p.path!),
      if (ban) _ban(who, (banReporter ? p.reporter : p.name) ?? '', banUntil),
      WriteOp.update('reports/${r.id}', {'st': del && ban ? 'both' : del ? 'del' : ban ? 'ban' : 'none', 'by': cloud.uid, 'doneAt': const ServerTime()}),
    ]);
  }

  WriteOp _ban(String uid, String name, DateTime until) => WriteOp.set('bans/$uid', {'until': until, 'name': name, 'at': const ServerTime(), 'by': cloud.uid});

  Future<String?> unban(String uid) => _write([WriteOp.delete('bans/$uid')]);

  Future<String?> _write(List<WriteOp> ops) async {
    try {
      await _db.commit(ops);
      return null;
    } on CloudError catch (e) {
      logCloudError('mod', e);
      return cloudErrorKey(e);
    }
  }

  /// ऐप बंद हो तब भी सूचना जाए: सर्वर को संचालक का खाता बताना (एक फ़ोन पर एक बार)
  static const _key = 'oprep_mod_v1';
  Future<void> registerForPush() async {
    final me = cloud.uid;
    if (me == null || cloud.st.store.read(_key)?['uid'] == me) return;
    if (await _write([WriteOp.set('mods/$me', {'at': const ServerTime()})]) == null) cloud.st.store.write(_key, {'uid': me});
  }
}
