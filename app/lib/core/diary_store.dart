// "मेरी डायरी" का एक ही भंडार (निदेशक, 27 दिसं 2026): नोट्स, NCERT, वन-लाइनर, MCQ, नतीजा, PDF, हर जगह का रफ़/नोट यहीं।
//
// • हर पन्ने की पहचान: id, विषय, टॉपिक, प्रश्न-id, फ़ोल्डर, समय; सामग्री = टाइप किया पाठ + कलम की रेखाएँ ([RoughPage]; चित्र नहीं,
//   इसलिए बहुत छोटी)।
// • फ़ोन में अपनी अलग फ़ाइल (SharedPreferences में नहीं: वह पूरी हर बार लिखी जाती है)। लिखना: नई फ़ाइल बनाकर नाम बदलना, ताकि बीच
//   में फ़ोन बंद हो तो पुरानी डायरी साबुत रहे।
// • Google खाते में: users/{uid}/progress/dy* (वही जगह और वही नियम जो प्रगति के; केवल छात्र ख़ुद पढ़-लिख सकता है), दबाकर।
//   दो फ़ोन: हर पन्ने का जो रूप बाद का हो वही।
// • export कहीं नहीं (निदेशक): न शेयर, न PDF, न फ़ाइल।
// • मिटाया पन्ना 30 दिन "हाल में मिटाए" में; फिर केवल मिटने का निशान (दूसरे फ़ोन से वापस न आ जाए)।
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show RoughPage, RoughStore;
import 'package:path_provider/path_provider.dart' show getApplicationSupportDirectory;

import 'safe_notifier.dart';
import 'storage.dart' show Clock;

class DiaryNote {
  DiaryNote(this.id, {this.kind = 'free', this.exam, this.subject, this.subjectName, this.topic, this.topicName, this.qid, this.about, this.folder, this.title = '', this.data = '', this.at = 0, this.deleted});
  final String id;

  /// q प्रश्न · note नोट्स · ol वन-लाइनर · pdf · free अपना पन्ना
  String kind;
  String? exam, subject, subjectName, topic, topicName, qid;

  /// प्रश्न की पहली पंक्ति (सूची में पहचान, खोज)
  String? about;

  /// अपना फ़ोल्डर (null = केवल विषय में)
  String? folder;
  String title;

  /// [RoughPage] का JSON
  String data;
  int at;
  int? deleted;

  RoughPage get page => RoughPage.decode(data.isEmpty ? null : data);
  String get text => page.text.trim();
  int get size => data.length + title.length + 200;

  Map<String, Object?> toJson() => {
        'k': kind,
        'e': ?exam,
        's': ?subject,
        'sn': ?subjectName,
        't': ?topic,
        'tn': ?topicName,
        'q': ?qid,
        'a': ?about,
        'f': ?folder,
        if (title.isNotEmpty) 'h': title,
        if (data.isNotEmpty) 'd': data,
        'at': at,
        'x': ?deleted,
      };

  static DiaryNote? from(String id, Object? v) {
    if (v is! Map) return null;
    String? s(String k) => v[k] is String && (v[k] as String).isNotEmpty ? v[k] as String : null;
    int? n(String k) => v[k] is num ? (v[k] as num).toInt() : null;
    return DiaryNote(id,
        kind: s('k') ?? 'free', exam: s('e'), subject: s('s'), subjectName: s('sn'), topic: s('t'), topicName: s('tn'), qid: s('q'), about: s('a'), folder: s('f'), title: s('h') ?? '', data: s('d') ?? '', at: n('at') ?? 0, deleted: n('x'));
  }
}

class DiaryFolder {
  DiaryFolder(this.id, this.name, this.at, [this.deleted = false]);
  final String id;
  String name;
  int at;
  bool deleted;
}

class DiaryStore extends ChangeNotifier with SafeNotifier implements RoughStore {
  DiaryStore(this._clock);
  final Clock _clock;

  /// एक छात्र की कुल सीमा (अक्षर, दबाने से पहले); दबकर खाते में लगभग एक चौथाई
  static const maxChars = 3000000;
  static const keepDeleted = Duration(days: 30), keepMark = Duration(days: 120);
  static const fileName = 'diary_v1.json';

  final Map<String, DiaryNote> _n = {};
  final Map<String, DiaryFolder> _f = {};
  int _chars = 0;
  bool _loaded = false;
  Timer? _timer;
  File? _file;
  Future<void> _writing = Future.value();

  bool get loaded => _loaded;

  /// सीमा भर गई: नया लिखा नहीं सहेजा जाएगा (पन्ना लाल पंक्ति में बताता है)
  bool get full => _chars >= maxChars;

  int get _now => _clock.now().millisecondsSinceEpoch;

  /// फ़ोन में लिखना अभी नाकाम (जगह ख़त्म): पन्ना लाल पंक्ति में बताता है; अगली सफल लिखाई पर अपने-आप हटता है
  bool get saveFailed => _saveFailed;
  bool _saveFailed = false;

  /// फ़ोन की फ़ाइल पढ़ें; [dir] टेस्ट के लिए। मुख्य फ़ाइल बिगड़ी या ग़ायब हो तो पिछली साबुत प्रति (.new / .bak)
  Future<void> load({Directory? dir}) async {
    try {
      final d = dir ?? await getApplicationSupportDirectory();
      final f = _file = File('${d.path}/$fileName');
      for (final x in [f, File('${f.path}.new'), File('${f.path}.bak')]) {
        if (!await x.exists()) continue;
        try {
          final j = jsonDecode(await x.readAsString());
          if (j is! Map) throw const FormatException('diary');
          _apply(j);
          break;
        } catch (e) {
          debugPrint('diary load ${x.path}: $e');
          // बिगड़ी फ़ाइल: मिटाते नहीं, अलग नाम से रख देते हैं
          if (x.path == f.path) await x.copy('${f.path}.bad');
        }
      }
    } catch (e) {
      debugPrint('diary load: $e');
    }
    _loaded = true;
    _purge();
    notifyListeners();
  }

  void _recount() => _chars = _n.values.fold(0, (a, n) => a + n.size);

  /// मिलाना: हर पन्ने/फ़ोल्डर का बाद वाला रूप। कुछ बदला तो true
  bool _apply(Object? j) {
    if (j is! Map) return false;
    var changed = false;
    final n = j['n'];
    if (n is Map) {
      n.forEach((k, v) {
        final r = DiaryNote.from('$k', v);
        final o = _n['$k'];
        if (r != null && (o == null || r.at > o.at)) {
          _n['$k'] = r;
          changed = true;
        }
      });
    }
    final f = j['f'];
    if (f is Map) {
      f.forEach((k, v) {
        if (v is! Map) return;
        final at = v['at'] is num ? (v['at'] as num).toInt() : 0;
        final o = _f['$k'];
        if (o == null || at > o.at) {
          _f['$k'] = DiaryFolder('$k', '${v['h'] ?? ''}', at, v['x'] == true);
          changed = true;
        }
      });
    }
    _recount();
    return changed;
  }

  Map<String, Object?> toJson() => {
        'v': 1,
        'n': {for (final e in _n.values) e.id: e.toJson()},
        'f': {for (final e in _f.values) e.id: {'h': e.name, 'at': e.at, if (e.deleted) 'x': true}},
      };

  void _purge() {
    final now = _now;
    _n.removeWhere((_, n) => n.deleted != null && now - n.deleted! > keepMark.inMilliseconds);
    for (final n in _n.values) {
      if (n.deleted != null && now - n.deleted! > keepDeleted.inMilliseconds) {
        n
          ..data = ''
          ..title = ''
          ..about = null;
      }
    }
    _recount();
  }

  void _changed() {
    _recount();
    notifyListeners();
    _timer?.cancel();
    if (_file == null) return;
    _timer = Timer(const Duration(milliseconds: 1200), () => unawaited(flush()));
  }

  /// फ़ाइल में लिखें (ऐप पीछे जाते ही भी; main.dart)
  Future<void> flush() {
    _timer?.cancel();
    _timer = null;
    final f = _file;
    if (f == null || !_loaded) return Future.value();
    return _writing = _writing.then((_) async {
      try {
        final t = File('${f.path}.new');
        await t.writeAsString(jsonEncode(toJson()), flush: true);
        if (await f.exists()) await f.rename('${f.path}.bak');
        await t.rename(f.path);
        _setFailed(false);
      } catch (e) {
        debugPrint('diary write: $e');
        _setFailed(true);
      }
    });
  }

  void _setFailed(bool v) {
    if (v == _saveFailed) return;
    _saveFailed = v;
    notifyListeners();
  }

  // ------------------------------------------------------------ पढ़ना
  bool _live(DiaryNote n) => n.deleted == null && (n.data.isNotEmpty || n.title.isNotEmpty);
  DiaryNote? note(String id) => _n[id]?.deleted == null ? _n[id] : null;
  List<DiaryNote> _sorted(Iterable<DiaryNote> l) => l.toList()..sort((a, b) => b.at.compareTo(a.at));
  List<DiaryNote> get all => _sorted(_n.values.where(_live));
  List<DiaryNote> get trash => _sorted(_n.values.where((n) => n.deleted != null && (n.data.isNotEmpty || n.title.isNotEmpty)));
  List<DiaryNote> inFolder(String id) => _sorted(_n.values.where((n) => _live(n) && n.folder == id));

  /// विषय → (नाम, गिनती), ज़्यादा पन्नों वाला पहले। समूह [nameOf] के नाम से बनता है ('' = बिना विषय): मास्टर बैंक का "इतिहास"
  /// और परीक्षा का "इतिहास" एक ही पंक्ति में। [id] = परीक्षा वाला विषय-id (केवल मास्टर बैंक के नोट हों तो वही)
  List<({String id, String name, int count})> subjects(String Function(DiaryNote n) nameOf) {
    final c = <String, int>{}, ids = <String, String>{};
    for (final n in all) {
      final s = nameOf(n), id = n.subject ?? '';
      c[s] = (c[s] ?? 0) + 1;
      final had = ids[s];
      if (had == null || had.isEmpty || had.startsWith('mb:') && id.isNotEmpty) ids[s] = id;
    }
    return [for (final e in c.entries) (id: ids[e.key]!, name: e.key, count: e.value)]..sort((a, b) => b.count.compareTo(a.count));
  }

  List<DiaryFolder> get folders => _f.values.where((f) => !f.deleted).toList()..sort((a, b) => a.name.compareTo(b.name));
  DiaryFolder? folder(String? id) => id == null || _f[id]?.deleted != false ? null : _f[id];

  /// खोज: पाठ, शीर्षक, प्रश्न, विषय, टॉपिक, फ़ोल्डर
  List<DiaryNote> search(String q) {
    final words = q.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return all;
    return [
      for (final n in all)
        if (() {
          final hay = '${n.title} ${n.text} ${n.about ?? ''} ${n.subjectName ?? ''} ${n.topicName ?? ''} ${folder(n.folder)?.name ?? ''}'.toLowerCase();
          return words.every(hay.contains);
        }())
          n,
    ];
  }

  // ------------------------------------------------------------ RoughStore (हर पढ़ाई-पन्ने का हत्था)
  @override
  String? read(String id) {
    final d = note(id)?.data;
    return d == null || d.isEmpty ? null : d;
  }

  @override
  void write(String id, String? data, {Map<String, String> meta = const {}}) {
    var n = _n[id];
    if (data == null) {
      // पन्ना पूरा ख़ाली किया: हल्का निशान रहे, ताकि दूसरे फ़ोन की पुरानी प्रति वापस न आए
      if (n == null || n.deleted != null || n.data.isEmpty) return;
      n
        ..data = ''
        ..at = _after(n.at);
      return _changed();
    }
    if (full && data.length > (n?.data.length ?? 0)) return;
    if (n == null || n.deleted != null) {
      // इसी टॉपिक/प्रश्न का पुराना नोट "हाल में मिटाए" में हो: वह वहीं रहे (नई पहचान से), नया लिखा उसे न दबाए
      final old = n;
      if (old != null && (old.data.isNotEmpty || old.title.isNotEmpty)) {
        final k = _newId('x');
        _n[k] = DiaryNote.from(k, old.toJson())!;
      }
      n = _n[id] = DiaryNote(id,
          kind: meta['kind'] ?? 'free', exam: meta['exam'], subject: meta['subject'], subjectName: meta['subjectName'], topic: meta['topic'], topicName: meta['topicName'], qid: meta['qid'], about: meta['about'], folder: meta['folder'], at: old?.at ?? 0);
    }
    n
      ..data = data
      ..at = _after(n.at);
    _changed();
  }

  // ------------------------------------------------------------ बदलना
  /// बदलाव का समय हमेशा पिछले रूप से आगे: दूसरे फ़ोन की घड़ी आगे हो तब भी यहाँ का नया लिखा पुराने से न हारे
  int _after(int at) => _now > at ? _now : at + 1;

  String _newId(String p) {
    var t = _now;
    while (_n.containsKey('$p$t') || _f.containsKey('$p$t')) {
      t++;
    }
    return '$p$t';
  }

  /// नया पन्ना; भंडार में तभी आता है जब उसमें कुछ लिखा या बदला जाए (खोलकर लौट आए = कुछ नहीं बना)
  DiaryNote create({String? folder, String? subject, String? subjectName}) => DiaryNote(_newId('f'), folder: folder, subject: subject, subjectName: subjectName);

  /// [n] की जगह भंडार वाला रूप बदलता है: खुला पन्ना इस बीच खाते से मिलकर नया बना हो सकता है
  void edit(DiaryNote n, void Function(DiaryNote n) f) {
    final cur = _n.putIfAbsent(n.id, () => n);
    f(cur);
    cur.at = _after(cur.at);
    _changed();
  }

  void delete(DiaryNote n) => edit(n, (n) => n.deleted = _now);
  void restore(DiaryNote n) => edit(n, (n) => n.deleted = null);
  void deleteForever(DiaryNote n) => edit(n, (n) => n
    ..data = ''
    ..title = ''
    ..about = null);

  DiaryFolder addFolder(String name) {
    final f = DiaryFolder(_newId('d'), name.trim(), _now);
    _f[f.id] = f;
    _changed();
    return f;
  }

  void renameFolder(DiaryFolder f, String name) {
    f
      ..name = name.trim()
      ..at = _after(f.at);
    _changed();
  }

  /// फ़ोल्डर हटे, उसके पन्ने नहीं (वे अपने विषय में रहते हैं)
  void deleteFolder(DiaryFolder f) {
    f
      ..deleted = true
      ..at = _after(f.at);
    for (final n in _n.values) {
      if (n.folder == f.id) {
        n
          ..folder = null
          ..at = _after(n.at);
      }
    }
    _changed();
  }

  /// "सारा डेटा मिटाएँ" / खाता हटाया
  Future<void> wipe() async {
    _timer?.cancel();
    _n.clear();
    _f.clear();
    _recount();
    notifyListeners();
    await flush();
    // पुरानी/बिगड़ी प्रतियाँ भी: अगला खाता पिछले छात्र की डायरी कभी न देखे
    final f = _file;
    if (f == null) return;
    for (final x in const ['bak', 'bad', 'new']) {
      try {
        final o = File('${f.path}.$x');
        if (await o.exists()) await o.delete();
      } catch (_) {}
    }
  }

  // ------------------------------------------------------------ खाता
  /// खाते में रखने लायक पाठ (दबाकर)
  String pack() => base64Encode(gzip.encode(utf8.encode(jsonEncode(toJson()))));

  /// खाते से आया रूप मिलाएँ; true = इस फ़ोन में कुछ ऐसा है जो खाते में नहीं (ऊपर भेजना है)। खाते का रूप पढ़ा न जाए तो true
  bool merge(String packed) {
    try {
      final j = jsonDecode(utf8.decode(gzip.decode(base64Decode(packed)))) as Map;
      final c = _apply(j);
      int at(String part, String id) => switch ((j[part] as Map?)?[id]) { {'at': final num a} => a.toInt(), _ => -1 };
      final more = _n.values.any((n) => n.at > at('n', n.id)) || _f.values.any((f) => f.at > at('f', f.id));
      if (c) {
        _purge();
        notifyListeners();
        unawaited(flush());
      }
      return more;
    } catch (e) {
      debugPrint('diary merge: $e');
      return true;
    }
  }

  /// बदलाव का अंक: खाते में रखे रूप से मिलाने के लिए (0 = डायरी कभी इस्तेमाल नहीं हुई)। सबका जोड़, ताकि किसी भी एक पन्ने का
  /// बदलना दिखे, चाहे दूसरा पन्ना आगे की घड़ी वाले फ़ोन से आया हो
  int get revision => _n.values.fold(0, (a, n) => a + n.at) + _f.values.fold(0, (a, f) => a + f.at);

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
