import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import 'essentials.dart';
import 'models.dart';

/// सामग्री कहाँ से आती है। अभी: APK के अंदर (assets)। आगे: Firebase ([RemoteContentSource])।
abstract class ContentSource {
  /// `sipahi/manifest.json.gz` जैसे relative path के gzip bytes
  Future<Uint8List> load(String path);
  bool get isLocal;
}

class AssetContentSource implements ContentSource {
  const AssetContentSource({this.bundle, this.root = 'assets/content'});
  final AssetBundle? bundle;
  final String root;

  @override
  bool get isLocal => true;

  @override
  Future<Uint8List> load(String path) async {
    final data = await (bundle ?? rootBundle).load('$root/$path');
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }
}

/// TODO(firebase): Firebase Storage/Firestore से नई सामग्री। अभी इस्तेमाल नहीं होता —
/// v0.2 ट्रायल पूरी तरह offline (APK की सामग्री)।
class RemoteContentSource implements ContentSource {
  RemoteContentSource(this.baseUrl);
  final String baseUrl;
  @override
  bool get isLocal => false;
  @override
  Future<Uint8List> load(String path) => throw UnimplementedError('Firebase जुड़ने पर');
}

/// खोली गई (remote) सामग्री फ़ोन में सेव — दोबारा जल्दी खुले (निदेशक: "जो सामग्री बच्चा खोले
/// वह फ़ोन में सेव हो")। Android पर Directory.systemTemp = ऐप की cache directory।
class DiskCache {
  DiskCache([Directory? dir]) : _dir = dir ?? Directory('${Directory.systemTemp.path}/oprep_content');
  final Directory _dir;

  File _file(String path) => File('${_dir.path}/${path.replaceAll('/', '__')}');

  Future<Uint8List?> get(String path) async {
    try {
      final f = _file(path);
      return await f.exists() ? await f.readAsBytes() : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> put(String path, Uint8List bytes) async {
    try {
      await _dir.create(recursive: true);
      await _file(path).writeAsBytes(bytes, flush: false);
    } catch (_) {/* cache न लिख पाए तो कोई बात नहीं */}
  }
}

/// gzip → JSON. बड़ी फ़ाइलें isolate में (UI न अटके)।
Object? _gunzipJson(Uint8List bytes) => jsonDecode(utf8.decode(gzip.decode(bytes)));

typedef Decoder = Future<Object?> Function(Uint8List bytes);

Future<Object?> isolateDecoder(Uint8List bytes) =>
    bytes.length > 24 * 1024 ? compute(_gunzipJson, bytes) : Future.value(_gunzipJson(bytes));
Future<Object?> syncDecoder(Uint8List bytes) async => _gunzipJson(bytes);

/// चित्र (DIAGRAM agent की फ़ाइलें, build.py बंडल करता है): शीर्षक + स्रोत/लाइसेंस
class Diagram {
  Diagram({required this.id, required this.image, required this.captionHi, this.captionEn, this.source, this.licence, this.inQuestion = false});
  final String id, captionHi;

  /// चित्र प्रश्न का ही हिस्सा है (बिना उसके हल नहीं): प्रश्न के साथ दिखे। वरना व्याख्या के साथ, उत्तर के बाद।
  final bool inQuestion;
  final String? captionEn, source, licence;
  final ImageProvider image;
  String caption(String lang) => lang == 'en' && captionEn != null ? captionEn! : captionHi;
  String? get credit {
    // "original" + licence ("Original work by …") दोहराव — तब सिर्फ़ licence
    final parts = [if (source != null && source!.toLowerCase() != 'original') source!, ?licence];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

/// सामग्री का भंडार: lazy load + isolate decode + memory LRU (+ remote के लिए disk cache)।
class ContentRepo {
  ContentRepo(this.source, {Decoder? decoder, DiskCache? disk, this.memoryEntries = 40})
      : _decode = decoder ?? isolateDecoder,
        _disk = source.isLocal ? null : (disk ?? DiskCache());

  final ContentSource source;
  final Decoder _decode;
  final DiskCache? _disk;
  final int memoryEntries;
  final LinkedHashMap<String, Object> _mem = LinkedHashMap();
  final Map<String, Future<Object?>> _inflight = {};

  Future<Object?> _json(String path) {
    final hit = _mem.remove(path);
    if (hit != null) {
      _mem[path] = hit; // LRU: सबसे नया अंत में
      return Future.value(hit);
    }
    return _inflight[path] ??= () async {
      try {
        Uint8List? bytes = await _disk?.get(path);
        if (bytes == null) {
          bytes = await source.load(path);
          await _disk?.put(path, bytes);
        }
        final v = await _decode(bytes);
        if (v != null) {
          _mem[path] = v;
          while (_mem.length > memoryEntries) {
            _mem.remove(_mem.keys.first);
          }
        }
        return v;
      } finally {
        _inflight.remove(path);
      }
    }();
  }

  Future<Object?> _tryJson(String path) async {
    try {
      return await _json(path);
    } catch (_) {
      return null;
    }
  }

  // ---- चित्र
  final Map<String, Diagram> _diagrams = {};
  Diagram? diagram(String id) => _diagrams[id];
  void registerDiagram(Diagram d) => _diagrams[d.id] = d;

  /// diagrams/index.json.gz (न हो तो कुछ नहीं) — build.py लिखता है
  Future<void> loadDiagrams() async {
    final j = await _tryJson('diagrams/index.json.gz');
    if (j is! List) return;
    for (final d in j) {
      if (d is! Map || d['id'] is! String || d['file'] is! String) continue;
      _diagrams[d['id'] as String] = Diagram(
        id: d['id'] as String,
        image: AssetImage('assets/content/diagrams/${d['file']}'),
        captionHi: (d['caption_hi'] as String?) ?? (d['caption_en'] as String?) ?? '',
        captionEn: d['caption_en'] as String?,
        source: d['source'] as String?,
        licence: d['licence'] as String?,
        inQuestion: d['use'] == 'question',
      );
    }
  }

  /// OP Essentials (हो तो) — build.py सिर्फ़ VALIDATE PASS होने पर bundle करता है
  final Map<String, EssentialsCatalog> _essentials = {};

  /// `exam/essentials.json.gz` (न हो तो empty = "जल्द")
  Future<EssentialsCatalog> essentials(String exam) async =>
      _essentials[exam] ??= EssentialsCatalog.fromJson(await _tryJson('$exam/essentials.json.gz'));
  EssentialsCatalog essentialsIfLoaded(String exam) => _essentials[exam] ?? EssentialsCatalog.empty;

  // ---- typed API (छोटी चीज़ों के parsed रूप भी याद रखते हैं)
  final Map<String, Manifest> _manifests = {};
  final Map<String, ExamInfo> _infos = {};

  Future<List<ExamEntry>> index() async =>
      [for (final e in (await _json('index.json.gz') as List)) ExamEntry.fromJson(e as Map<String, dynamic>)];

  Future<Manifest> manifest(String exam) async {
    final hit = _manifests[exam];
    if (hit != null) return hit;
    try {
      return _manifests[exam] = Manifest.fromJson(await _json('$exam/manifest.json.gz') as Map<String, dynamic>);
    } catch (_) {
      _missing.add(exam);
      rethrow;
    }
  }

  /// 19 दिसं 2026 (निदेशक का सीधा APK): index.json में "उपलब्ध" परीक्षा की सामग्री इस build में न हो (pubspec के
  /// flavor-assets में वह रूप छूटा हो) तो उसका manifest खुलता ही नहीं। ऐसी परीक्षा यहाँ याद रहती है ताकि "आज" का
  /// मिशन उसे छोड़कर सामग्री वाली परीक्षा चुने — कोई बटन चुपचाप बेकार न रहे।
  final Set<String> _missing = {};

  /// manifest खोलने की कोशिश में यह परीक्षा नहीं मिली? (अभी न आज़माई हो तो false)
  bool missingIfKnown(String exam) => _missing.contains(exam);

  /// इस परीक्षा की सामग्री सच में खुलती है? (manifest लोड करके; नतीजा याद रहता है)
  Future<bool> examLoads(String exam) async {
    try {
      await manifest(exam);
      return true;
    } catch (_) {
      return false;
    }
  }

  Manifest? manifestIfLoaded(String exam) => _manifests[exam];

  Future<ExamInfo> info(String exam) async =>
      _infos[exam] ??= ExamInfo(await _json('$exam/info.json.gz') as Map<String, dynamic>);

  ExamInfo? infoIfLoaded(String exam) => _infos[exam];

  Future<Blueprint?> blueprint(String exam) async {
    final j = await _tryJson('$exam/blueprint.json.gz');
    if (j is! Map<String, dynamic>) return null;
    final b = Blueprint.fromJson(j);
    return b.totalQ > 0 && b.counts.isNotEmpty ? b : null;
  }

  Future<Note?> note(String exam, String topic) async {
    final j = await _tryJson('$exam/notes/$topic.json.gz');
    return j is Map<String, dynamic> ? Note.fromJson(j) : null;
  }

  Future<List<OneLiner>> oneliners(String exam, String subject) async {
    final j = await _tryJson('$exam/ol/$subject.json.gz');
    return j is List ? [for (final e in j) OneLiner.fromJson(e as Map<String, dynamic>)] : const [];
  }

  Future<List<Question>> questionPart(String exam, String subject, int part) async {
    final j = await _tryJson('$exam/q/$subject/$part.json.gz');
    return j is List ? [for (final e in j) Question.fromJson(e as Map<String, dynamic>)] : const [];
  }

  /// करंट अफेयर्स किसी परीक्षा में अलग विषय है, किसी में सामान्य जागरूकता का हिस्सा
  static const gkNames = ['current_affairs', 'general_awareness'];

  /// "+" वाले मॉक में दूसरी परीक्षा के बैंक से आए प्रश्न (practice_pool.py): ID का पहला शब्द उसी परीक्षा का नाम। लौटते समय विषय [subject]।
  Future<List<Question>> lentQuestions(String exam, String subject, Set<String> ids) async {
    final want = {...ids}, out = <Question>[];
    for (final x in {for (final id in ids) id.split('-').first}.intersection(const {'sipahi', 'ssc_mts', 'ssc_chsl', 'bssc', 'capf', 'ntpc'})..remove(exam)) {
      final man = await manifest(x);
      for (final name in gkNames.contains(subject) ? gkNames : [subject]) {
        final parts = man.subject(name)?.parts ?? 0;
        for (var p = 0; p < parts && want.any((id) => id.startsWith('$x-')); p++) {
          for (final q in await questionPart(x, name, p)) {
            if (want.remove(q.id)) out.add(q.inSubject(subject));
          }
        }
      }
    }
    return out;
  }

  Future<List<Question>> subjectQuestions(String exam, Subject s) async {
    final out = <Question>[];
    for (var p = 0; p < s.parts; p++) {
      out.addAll(await questionPart(exam, s.id, p));
    }
    return out;
  }

  Future<List<Question>> topicQuestions(String exam, Topic t) async {
    final out = <Question>[];
    for (final p in t.parts) {
      out.addAll((await questionPart(exam, t.chapter.subject.id, p)).where((q) => q.topic == t.id));
    }
    return out;
  }

  Future<List<Question>> chapterQuestions(String exam, Chapter c) async {
    final parts = <int>{for (final t in c.topics) ...t.parts};
    if (parts.isEmpty) parts.addAll(List.generate(c.subject.parts, (i) => i));
    final out = <Question>[];
    for (final p in parts.toList()..sort()) {
      out.addAll((await questionPart(exam, c.subject.id, p)).where((q) => q.chapter == c.id));
    }
    return out;
  }

  /// "+" वाले अभ्यास मॉक की छँटी सूची (tools/content_pack/practice_pool.py); न हो तो null
  Future<Map<String, dynamic>?> practicePool(String exam) async {
    final j = await _tryJson('$exam/practice.json.gz');
    return j is Map<String, dynamic> && (j['q'] as List? ?? const []).isNotEmpty ? j : null;
  }

  Future<List<MockMeta>> mocks(String exam) async {
    final j = await _tryJson('$exam/mocks/index.json.gz');
    if (j is! List) return const [];
    // असली पेपर-आकार (blueprint) से: 80% से कम बचे पेपर सूची में नहीं; बाकी का समय असली आकार के अनुपात में
    final full = (await blueprint(exam))?.totalQ;
    return [
      for (final e in j)
        if (MockMeta.fromJson(e as Map<String, dynamic>) case final m when m.usable(full)) m.scaledTo(full),
    ];
  }

  Future<Mock?> mock(String exam, String id) async {
    final j = await _tryJson('$exam/mocks/$id.json.gz');
    if (j is! Map<String, dynamic>) return null;
    final rows = j['questions'] as List;
    // बिल्ड में (tools/ci/slim_mocks.py) प्रश्न की जगह उसका पता होता है: "विषय/हिस्सा/क्रम", या {"@": पता, अलग खाने}
    String? at(Object? e) => e is String ? e : (e as Map<String, dynamic>)['@'] as String?;
    final need = {for (final e in rows) if (at(e) case final a?) a.substring(0, a.lastIndexOf('/'))}.toList();
    final parts = <String, List>{};
    for (var i = 0; i < need.length; i += 4) {
      final some = need.skip(i).take(4).toList();
      final got = await Future.wait([for (final p in some) _tryJson('$exam/q/$p.json.gz')]);
      for (final (k, v) in got.indexed) {
        if (v is! List) return null; // प्रश्न-फ़ाइल न खुले तो अधूरा पेपर नहीं
        parts[some[k]] = v;
      }
    }
    Map<String, dynamic> row(Object? e) {
      final a = at(e);
      if (a == null) return e as Map<String, dynamic>;
      final c = a.lastIndexOf('/');
      final base = parts[a.substring(0, c)]![int.parse(a.substring(c + 1))] as Map<String, dynamic>;
      return e is String ? base : ({...base, ...e as Map<String, dynamic>}..removeWhere((k, v) => v == null || k == '@'));
    }

    return Mock(MockMeta.fromJson(j), [for (final e in rows) Question.fromJson(row(e))]);
  }
}
