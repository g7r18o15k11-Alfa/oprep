import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../engine/papergen/pg_engine.dart';
import '../master/master_repo.dart' show MasterFetcher, HttpMasterFetcher;
import 'repo.dart' show isolateDecoder, Decoder;

/// प्रश्न-पत्र जनरेटर का डेटा। APK में नहीं (≈47 MB, v1.5 में 79 MB): Firebase Hosting (site "oprep-packs") से
/// विषय-वार gzip फ़ाइलें उतरकर फ़ोन में सहेजी जाती हैं; उसके बाद ऑफ़लाइन।
/// अपलोड (निदेशक की "हाँ" के बाद): tools/papergen/pack_data.py → `<base>/manifest.json` + `<base>/<फ़ाइल>.json.gz`
const kPapergenBaseUrl = 'https://oprep-packs.web.app/papergen';

class PapergenUnavailable implements Exception {
  PapergenUnavailable(this.what);
  final String what;
  @override
  String toString() => 'PapergenUnavailable($what)';
}

/// manifest.json: {"version": "...", "files": {"q_POL.json.gz": {"sha256": "...", "size": n}, ...}}
class PapergenRepo {
  PapergenRepo({MasterFetcher? fetcher, Directory? cacheDir, this.baseUrl = kPapergenBaseUrl, Decoder? decoder, this.useDisk = true})
      : _fetcher = fetcher ?? HttpMasterFetcher(timeout: const Duration(seconds: 40)),
        _dir = cacheDir,
        _decode = decoder ?? isolateDecoder;

  final MasterFetcher _fetcher;
  final Decoder _decode;
  final String baseUrl;
  final bool useDisk;
  Directory? _dir;
  bool _dirTried = false;
  Map<String, dynamic>? _manifest;
  PgData? _data;
  final Map<String, Future<void>> _loading = {};

  PgData? get data => _data;

  Future<Directory?> _disk() async {
    if (!useDisk) return null;
    if (_dir != null || _dirTried) return _dir;
    _dirTried = true;
    try {
      final base = await getApplicationSupportDirectory();
      _dir = Directory('${base.path}/papergen');
      await _dir!.create(recursive: true);
    } catch (_) {
      _dir = null;
    }
    return _dir;
  }

  Future<Map<String, dynamic>?> _loadManifest() async {
    if (_manifest != null) return _manifest;
    final d = await _disk();
    final f = d == null ? null : File('${d.path}/manifest.json');
    try {
      final bytes = await _fetcher.get(Uri.parse('$baseUrl/manifest.json'));
      final m = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      if (m['files'] is Map) {
        _manifest = m;
        try {
          await f?.writeAsBytes(bytes, flush: true);
        } catch (_) {}
        return _manifest;
      }
    } catch (_) {/* इंटरनेट नहीं — सहेजा manifest */}
    try {
      if (f != null && await f.exists()) {
        final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        if (m['files'] is Map) return _manifest = m;
      }
    } catch (_) {}
    return null;
  }

  /// एक फ़ाइल के bytes: फ़ोन में सहेजी (sha मिलने पर) → नहीं तो इंटरनेट (जाँचकर सहेजना)
  Future<Uint8List> _bytes(String name) async {
    final m = await _loadManifest();
    final info = (m?['files'] as Map?)?[name] as Map?;
    final want = info?['sha256'] as String?;
    final d = await _disk();
    final f = d == null ? null : File('${d.path}/$name');
    if (f != null && await f.exists()) {
      try {
        final b = await f.readAsBytes();
        if (want == null || crypto.sha256.convert(b).toString() == want) return b;
      } catch (_) {}
    }
    if (m == null) throw PapergenUnavailable(name);
    Uint8List b;
    try {
      b = await _fetcher.get(Uri.parse('$baseUrl/$name'));
    } catch (_) {
      throw PapergenUnavailable(name);
    }
    if (want != null && crypto.sha256.convert(b).toString() != want) throw PapergenUnavailable('$name (जाँच विफल)');
    try {
      await f?.writeAsBytes(b, flush: true);
    } catch (_) {}
    return b;
  }

  Future<Object?> _json(String name) async => _decode(await _bytes(name));

  /// परीक्षाएँ + वर्गीकरण (छोटी फ़ाइलें)
  Future<PgData> core() async {
    if (_data != null) return _data!;
    final exams = await _json('exams.json.gz');
    final tax = await _json('tax.json.gz');
    final meta = await _json('meta.json.gz');
    return _data ??= PgData.fromJson(exams as List, tax as Map, meta as Map);
  }

  /// इस परीक्षा के सब विषय-फ़ाइलें; [onProgress](हुए, कुल)
  Future<PgData> ensureExam(PgExam exam, {void Function(int done, int total)? onProgress}) async {
    final d = await core();
    final need = [for (final n in exam.subjects.keys) if (d.byName[n] != null && !d.q.containsKey(d.byName[n])) d.byName[n]!];
    // भाषा-अदला-बदली वाली परीक्षा में अंग्रेज़ी भी चाहिए (अंग्रेज़ी/हिंदी विषय-नाम shares() में हैं ही)
    for (final n in const ['अंग्रेज़ी']) {
      final c = d.byName[n];
      if (exam.swapLang && c != null && !d.q.containsKey(c) && !need.contains(c)) need.add(c);
    }
    var done = 0;
    onProgress?.call(0, need.length);
    await Future.wait([
      for (final code in need)
        _loading.putIfAbsent(code, () async {
          final j = await _json('q_$code.json.gz');
          d.q[code] = [for (final r in (j as List)) (r as List)];
        }).then((_) {
          onProgress?.call(++done, need.length);
        }, onError: (Object e) {
          _loading.remove(code);
          throw e;
        }),
    ]);
    return d;
  }
}
