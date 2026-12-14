import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../master/master_repo.dart' show MasterFetcher, HttpMasterFetcher;

/// टॉपिक-वार वन-लाइनर ऑडियो/वीडियो (और MCQ वीडियो) का स्रोत।
/// अपलोड (निदेशक की "हाँ" के बाद): Firebase Hosting site "oprep-packs" → `<base>/catalog.json`, `<base>/<path>`।
/// catalog: {"schema":1,"v":"…","topics":{"sipahi/bio-1-1":{"audio":{"p","sha","b"},"video":{"p","sha","b"},"mcq_video":{…}}}}
/// वीडियो का तरीका एक जगह बदलता है: [videoAsLink] true = ब्राउज़र/प्लेयर में लिंक खुले (अभी), बाद में ऐप के अंदर प्लेयर लगे तो यहीं से।
const kMediaBaseUrl = 'https://oprep-packs.web.app/media';
const videoAsLink = true;

class MediaFile {
  MediaFile(this.path, this.sha, this.bytes);
  final String path, sha;
  final int bytes;
  static MediaFile? from(Object? j) => j is Map && j['p'] is String ? MediaFile('${j['p']}', '${j['sha'] ?? ''}', (j['b'] as num?)?.toInt() ?? 0) : null;
}

class TopicMediaEntry {
  TopicMediaEntry({this.audio, this.video, this.mcqVideo});
  final MediaFile? audio, video, mcqVideo;
  bool get isEmpty => audio == null && video == null && mcqVideo == null;
  static TopicMediaEntry fromJson(Map j) => TopicMediaEntry(audio: MediaFile.from(j['audio']), video: MediaFile.from(j['video']), mcqVideo: MediaFile.from(j['mcq_video']));
}

class TopicMedia {
  TopicMedia({MasterFetcher? fetcher, Directory? cacheDir, this.baseUrl = kMediaBaseUrl})
      : _fetcher = fetcher ?? HttpMasterFetcher(),
        _dir = cacheDir;
  static final TopicMedia instance = TopicMedia();

  final MasterFetcher _fetcher;
  final String baseUrl;
  Directory? _dir;
  Map<String, TopicMediaEntry>? _catalog;
  Future<Map<String, TopicMediaEntry>>? _loading;

  Future<Directory> _cache() async => _dir ??= await (() async {
        final d = Directory('${(await getApplicationSupportDirectory()).path}/topic_media');
        await d.create(recursive: true);
        return d;
      })();

  Map<String, TopicMediaEntry> _parse(String s) {
    final j = json.decode(s) as Map;
    if (j['schema'] != 1) return {};
    return {
      for (final e in ((j['topics'] as Map?) ?? const {}).entries)
        if (e.value is Map) '${e.key}': TopicMediaEntry.fromJson(e.value as Map),
    };
  }

  /// catalog: इंटरनेट से; न मिले तो पिछली सहेजी प्रति; वह भी न हो तो खाली (तब पुराना व्यवहार — कुछ टूटता नहीं)
  Future<Map<String, TopicMediaEntry>> _load() async {
    final dir = await _cache();
    final f = File('${dir.path}/catalog.json');
    try {
      final bytes = await _fetcher.get(Uri.parse('$baseUrl/catalog.json'));
      final text = utf8.decode(bytes);
      final c = _parse(text);
      await f.writeAsString(text);
      return c;
    } catch (_) {
      try {
        if (await f.exists()) return _parse(await f.readAsString());
      } catch (_) {}
      return {};
    }
  }

  Future<TopicMediaEntry?> entry(String exam, String topicId) async {
    try {
      _catalog ??= await (_loading ??= _load());
    } catch (_) {
      _loading = null;
      return null; // कैश-फ़ोल्डर/इंटरनेट की कोई भी गड़बड़ = पुराना व्यवहार, ऐप नहीं टूटता
    }
    final e = _catalog!['$exam/$topicId'];
    return e == null || e.isEmpty ? null : e;
  }

  void resetForTest() {
    _catalog = null;
    _loading = null;
  }

  /// ऑडियो फ़ाइल फ़ोन में (पहली बार डाउनलोड, sha256 जाँच के बाद ही सहेजी; आधी फ़ाइल कभी नहीं)
  Future<File> audioFile(MediaFile m) async {
    final dir = await _cache();
    final f = File('${dir.path}/${m.path.replaceAll('/', '_')}');
    if (await f.exists() && (m.sha.isEmpty || crypto.sha256.convert(await f.readAsBytes()).toString() == m.sha)) return f;
    final bytes = await _fetcher.get(Uri.parse('$baseUrl/${m.path}'));
    if (m.sha.isNotEmpty && crypto.sha256.convert(bytes).toString() != m.sha) throw const FormatException('sha256 नहीं मिला');
    final tmp = File('${f.path}.part');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(f.path);
    return f;
  }

  Uri fileUri(MediaFile m) => Uri.parse('$baseUrl/${m.path}');

  @visibleForTesting
  String get cachePathForTest => _dir?.path ?? '';
}
