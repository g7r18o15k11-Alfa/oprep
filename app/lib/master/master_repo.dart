import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../content/repo.dart' show isolateDecoder, Decoder;
import 'master_models.dart';

/// मास्टर-पैक कहाँ से आते हैं। अपलोड (निदेशक की स्वीकृति के बाद): tools/master_pack/upload.sh →
/// Firebase Hosting (प्रोजेक्ट oprep-c9bea, अलग site "oprep-packs"): `<base>/catalog.json` और `<base>/<v>/<path>`।
const kMasterBaseUrl = 'https://oprep-packs.web.app/master';

/// नेटवर्क से bytes (टेस्ट में नकली)
abstract class MasterFetcher {
  Future<Uint8List> get(Uri url);
}

class HttpMasterFetcher implements MasterFetcher {
  HttpMasterFetcher({this.timeout = const Duration(seconds: 20)});
  final Duration timeout;
  @override
  Future<Uint8List> get(Uri url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(url).timeout(timeout);
      final res = await req.close().timeout(timeout);
      if (res.statusCode != 200) {
        await res.drain<void>();
        throw HttpException('HTTP ${res.statusCode}', uri: url);
      }
      final out = <int>[];
      await for (final chunk in res.timeout(timeout)) {
        out.addAll(chunk);
      }
      return Uint8List.fromList(out);
    } finally {
      client.close(force: true);
    }
  }
}

/// फ़ाइल न APK में है, न फ़ोन में, न इंटरनेट से आ सकी
class MasterUnavailable implements Exception {
  MasterUnavailable(this.path);
  final String path;
  @override
  String toString() => 'MasterUnavailable($path)';
}

enum FileState { bundled, saved, remote }

/// मास्टर-पैक loader: APK का starter (assets/master) → फ़ोन में सहेजी फ़ाइल → इंटरनेट (Firebase Hosting)।
/// हर फ़ाइल catalog के sha256 से जाँची जाती है; डाउनलोड पूरी जाँच के बाद ही सहेजी जाती है (आधी फ़ाइल कभी नहीं)।
/// इंटरनेट न हो तो पुरानी सहेजी/APK वाली प्रति चलती है।
class MasterRepo {
  MasterRepo({
    AssetBundle? assetBundle,
    this.assetRoot = 'assets/master',
    Directory? cacheDir,
    MasterFetcher? fetcher,
    this.baseUrl = kMasterBaseUrl,
    Decoder? decoder,
    this.memoryEntries = 24,
    this.useDisk = true,
  })  : _bundle = assetBundle,
        _dir = cacheDir,
        _fetcher = fetcher ?? HttpMasterFetcher(),
        _decode = decoder ?? isolateDecoder;

  final AssetBundle? _bundle;
  final String assetRoot, baseUrl;
  final MasterFetcher _fetcher;
  final Decoder _decode;
  final int memoryEntries;
  final bool useDisk;
  Directory? _dir;
  bool _dirTried = false;

  MasterCatalog? _bundledCatalog, _catalog;
  Set<String> _starter = {};
  Future<void>? _init;
  final Map<String, Object> _mem = {};
  final Map<String, Future<Object?>> _inflight = {};

  /// चालू catalog (APK वाला या इंटरनेट से आया नया)
  MasterCatalog? get catalog => _catalog;
  bool get ready => _catalog != null;

  AssetBundle get _b => _bundle ?? rootBundle;

  Future<Directory?> _disk() async {
    if (!useDisk) return null;
    if (_dir != null || _dirTried) return _dir;
    _dirTried = true;
    try {
      final base = await getApplicationSupportDirectory();
      _dir = Directory('${base.path}/master');
    } catch (_) {
      _dir = null; // टेस्ट/असमर्थित platform: सिर्फ़ memory
    }
    return _dir;
  }

  Future<void> init() => _init ??= _doInit();

  Future<void> _doInit() async {
    try {
      final raw = await _b.loadString('$assetRoot/catalog.json', cache: false);
      _bundledCatalog = MasterCatalog.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      final st = jsonDecode(await _b.loadString('$assetRoot/starter.json', cache: false)) as Map<String, dynamic>;
      _starter = {for (final p in (st['files'] as List)) '$p'};
      MasterNames.en = (jsonDecode(await _b.loadString('$assetRoot/names_en.json', cache: false)) as Map).cast<String, String>();
    } catch (_) {/* starter नहीं — सिर्फ़ इंटरनेट */}
    _catalog = _bundledCatalog;
    // पहले उतरा नया catalog (जाँचा हुआ) फ़ोन में हो तो वही
    final d = await _disk();
    if (d != null) {
      try {
        final f = File('${d.path}/catalog.json');
        if (await f.exists()) {
          final c = MasterCatalog.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
          if (c.schema == 1 && c.files.isNotEmpty) _catalog = c;
        }
      } catch (_) {}
    }
  }

  /// इंटरनेट से नया catalog देखें। बदला हो तो अपनाएँ (पुरानी जाँची फ़ाइलें sha मिलें तो काम आती रहेंगी)।
  /// true = नया संस्करण आया
  Future<bool> refreshCatalog() async {
    await init();
    try {
      final bytes = await _fetcher.get(Uri.parse('$baseUrl/catalog.json'));
      final j = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      final c = MasterCatalog.fromJson(j);
      if (c.schema != 1 || c.files.isEmpty) return false;
      final changed = c.version != _catalog?.version;
      _catalog = c;
      if (changed) _mem.clear();
      final d = await _disk();
      if (d != null) {
        await d.create(recursive: true);
        final tmp = File('${d.path}/catalog.json.tmp');
        await tmp.writeAsBytes(bytes, flush: true);
        await tmp.rename('${d.path}/catalog.json');
      }
      return changed;
    } catch (_) {
      return false;
    }
  }

  static String _sha(Uint8List b) => crypto.sha256.convert(b).toString();

  File _file(Directory d, String path) => File('${d.path}/files/$path');

  Future<Uint8List?> _bundled(String path) async {
    if (!_starter.contains(path)) return null;
    try {
      final data = await _b.load('$assetRoot/$path');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } catch (_) {
      return null;
    }
  }

  /// फ़ाइल अभी (बिना इंटरनेट) खुल सकती है?
  Future<FileState> state(String path) async {
    await init();
    final want = _catalog?.files[path]?.sha256;
    final d = await _disk();
    if (d != null) {
      final f = _file(d, path);
      if (await f.exists() && (want == null || _sha(await f.readAsBytes()) == want)) return FileState.saved;
    }
    if (_starter.contains(path) && (want == null || want == _bundledCatalog?.files[path]?.sha256)) return FileState.bundled;
    return FileState.remote;
  }

  /// कच्चे gzip bytes: जाँची सहेजी → APK (उसी sha) → इंटरनेट (जाँच + सहेजना) → कोई भी पुरानी प्रति → त्रुटि
  Future<Uint8List> bytes(String path, {bool retried = false}) async {
    await init();
    final want = _catalog?.files[path]?.sha256;
    final d = await _disk();
    Uint8List? stale;
    if (d != null) {
      try {
        final f = _file(d, path);
        if (await f.exists()) {
          final b = await f.readAsBytes();
          if (want == null || _sha(b) == want) return b;
          stale = b;
        }
      } catch (_) {}
    }
    final bundled = await _bundled(path);
    if (bundled != null && (want == null || _sha(bundled) == want)) return bundled;
    stale ??= bundled;
    if (want != null) {
      try {
        final b = await _fetcher.get(Uri.parse('$baseUrl/${_catalog!.version}/$path'));
        if (_sha(b) != want) throw const FormatException('sha256 बेमेल');
        if (d != null) {
          try {
            final f = _file(d, path);
            await f.parent.create(recursive: true);
            final tmp = File('${f.path}.tmp');
            await tmp.writeAsBytes(b, flush: true);
            await tmp.rename(f.path);
          } catch (_) {}
        }
        return b;
      } catch (_) {
        // सर्वर पर नया संस्करण (पुराना फ़ोल्डर हट गया) — catalog एक बार ताज़ा करके दोबारा
        if (!retried && await refreshCatalog()) return bytes(path, retried: true);
      }
    }
    if (stale != null) return stale;
    throw MasterUnavailable(path);
  }

  Future<Object?> json(String path) {
    final hit = _mem.remove(path);
    if (hit != null) {
      _mem[path] = hit;
      return Future.value(hit);
    }
    return _inflight[path] ??= () async {
      try {
        final v = await _decode(await bytes(path));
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

  // ---- typed API
  MasterRegistry? _registry;
  MasterTree? _tree;
  final Map<String, ExamProfile> _profiles = {};

  Future<MasterRegistry> registry() async => _registry ??= await _loadRegistry();

  /// सर्वर का पुराना पैक ऐप में नई जुड़ी परीक्षा (RPF, ALP) को न छिपाए: जो केवल APK वाली सूची में है, वह भी जोड़ें
  Future<MasterRegistry> _loadRegistry() async {
    const path = 'registry.json.gz';
    final j = {...await json(path) as Map<String, dynamic>};
    final b = await _bundled(path);
    final own = b == null ? null : await _decode(b) as Map<String, dynamic>?;
    final list = [...(j['exams'] as List? ?? const [])], have = {for (final e in list) (e as Map)['id']};
    j['exams'] = [...list, for (final e in (own?['exams'] as List? ?? const [])) if (!have.contains((e as Map)['id'])) e];
    return MasterRegistry.fromJson(j);
  }

  MasterRegistry? get registryIfLoaded => _registry;
  Future<MasterTree> tree() async => _tree ??= MasterTree.fromJson(await json('tree.json.gz') as Map<String, dynamic>);
  Future<ExamProfile> profile(String exam) async =>
      _profiles[exam] ??= ExamProfile.fromJson(await json('exams/$exam.json.gz') as Map<String, dynamic>);
  Future<TopicPack> topic(MTopic t) async {
    if (t.file == null) return TopicPack(t.code, const [], const []);
    return TopicPack.fromJson(await json(t.file!) as Map<String, dynamic>);
  }

  Future<MasterNote> note(NoteRef n) async => MasterNote.fromJson(await json(n.path) as Map<String, dynamic>);
  Future<List<MasterPaperMeta>> papers(String exam) async {
    if (!(_catalog?.files.containsKey('papers/$exam/index.json.gz') ?? false)) return const [];
    return [for (final m in (await json('papers/$exam/index.json.gz') as List)) MasterPaperMeta((m as Map).cast<String, dynamic>())];
  }

  Future<List<MQuestion>> paper(String exam, String id) async {
    final j = await json('papers/$exam/$id.json.gz') as Map<String, dynamic>;
    return [for (final q in (j['questions'] as List)) MQuestion((q as Map).cast<String, dynamic>())];
  }

  /// पूरा विषय फ़ोन में (catalog का `subject:<कोड>` पैक)। लौटाता है: (उतरीं/पहले से, विफल)
  Future<({int ok, int failed})> downloadPack(String pack, {void Function(int done, int total)? onProgress}) async {
    await init();
    final files = _catalog?.packs[pack] ?? const [];
    var ok = 0, failed = 0;
    for (var i = 0; i < files.length; i++) {
      try {
        await bytes(files[i]);
        ok++;
      } catch (_) {
        failed++;
      }
      onProgress?.call(i + 1, files.length);
    }
    return (ok: ok, failed: failed);
  }
}
