import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../master/master_repo.dart' show MasterFetcher, HttpMasterFetcher;

const kMindMapBase = 'https://oprep-packs.web.app/mindmap';

/// फ़ोन में पूरी तरह उतरा सुधार: [catalog] = नई सूची (JSON), [ids] = जिन अध्यायों का पाठ APK वाले से अलग है
typedef MindMapUpdate = ({String catalog, List<String> ids});

class _Chap {
  const _Chap(this.file, this.sha, this.gz);
  final String file, sha, gz;
}

/// माइंड मैप का पाठ (सातों विषय, 209 टॉपिक) APK में है और बिना इंटरनेट चलता है। बाद के सुधार बिना नई APK के:
/// Hosting की mindmap/catalog.json का संस्करण बड़ा हो तो केवल बदले अध्याय उतरते हैं, sha256 से जाँचे जाते हैं,
/// और सब पूरे होने पर ही नई सूची सहेजी जाती है (आधा सुधार कभी नहीं दिखता)। नई सूची अगली बार मैप खोलने पर लगती है।
/// इंटरनेट न हो, सूची न मिले या फ़ाइल ख़राब हो: चुपचाप APK वाली प्रति।
class MindMapRepo {
  MindMapRepo({this._bundle, MasterFetcher? fetcher, this._dir}) : _fetcher = fetcher ?? HttpMasterFetcher(timeout: const Duration(seconds: 45));

  /// ऐप में एक ही (टेस्ट बदल सकते हैं)
  static MindMapRepo instance = MindMapRepo();

  final AssetBundle? _bundle;
  final MasterFetcher _fetcher;
  Directory? _dir;
  bool _asked = false;
  Map<String, _Chap> _live = const {}; // ready() ने जो सूची दी, उसी की फ़ाइलें

  static const _js = 'window.ALFA_CAT=';
  static final _fileRe = RegExp(r'^f/[a-z]{3}-[a-z]{3}\.[0-9a-f]{12}\.json\.gz$');

  Future<Directory> _disk() async => _dir ??= Directory('${(await getApplicationSupportDirectory()).path}/mindmap');

  static (int, Map<String, _Chap>) _parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final m = <String, _Chap>{};
    for (final s in j['subjects'] as List) {
      for (final c in (s as Map)['ch'] as List) {
        final h = c as Map, f = h['f'] as String;
        if (!_fileRe.hasMatch(f)) throw FormatException('mindmap file', f);
        m[h['id'] as String] = _Chap(f, h['sha'] as String, h['gz'] as String);
      }
    }
    if (m.isEmpty) throw const FormatException('mindmap: ख़ाली सूची');
    return ((j['v'] as num).toInt(), m);
  }

  Future<(int, Map<String, _Chap>)> _apk() async {
    final s = (await (_bundle ?? rootBundle).loadString('assets/mindmap/www/data/catalog.js', cache: false)).trim();
    return _parse(s.substring(_js.length, s.length - 1)); // window.ALFA_CAT={…};
  }

  static List<String> _changed(Map<String, _Chap> apk, Map<String, _Chap> now) => [
        for (final e in now.entries)
          if (apk[e.key]?.sha != e.value.sha) e.key,
      ];

  File _file(Directory d, _Chap c) => File('${d.path}/${c.file.substring(2)}');

  Future<bool> _good(File f, _Chap c) async => await f.exists() && crypto.sha256.convert(await f.readAsBytes()).toString() == c.gz;

  /// फ़ोन में रखा पूरा सुधार; null = APK वाली प्रति ही ताज़ा है
  Future<MindMapUpdate?> ready() async {
    _live = const {};
    try {
      final d = await _disk(), f = File('${d.path}/catalog.json');
      if (!await f.exists()) return null;
      final raw = await f.readAsString();
      final (av, apk) = await _apk();
      final (v, now) = _parse(raw);
      if (v <= av) return null; // नई APK में सुधार आ चुका
      final ids = _changed(apk, now);
      for (final id in ids) {
        if (!await _good(_file(d, now[id]!), now[id]!)) return null;
      }
      _live = now;
      return (catalog: raw, ids: ids);
    } catch (_) {
      return null;
    }
  }

  /// अध्याय का JSON (केवल ready() की सूची वाला)
  Future<String> chapter(String id) async {
    final c = _live[id];
    if (c == null) throw StateError('mindmap: $id');
    final b = await _file(await _disk(), c).readAsBytes();
    if (crypto.sha256.convert(b).toString() != c.gz) throw StateError('sha');
    return utf8.decode(gzip.decode(b));
  }

  /// इंटरनेट से नया सुधार (ऐप चालू रहने तक एक सफल बार)। true = नया सुधार पूरा उतर गया
  Future<bool> refresh() async {
    if (_asked) return false;
    _asked = true;
    try {
      final raw = utf8.decode(await _fetcher.get(Uri.parse('$kMindMapBase/catalog.json')));
      final (v, now) = _parse(raw);
      final (av, apk) = await _apk();
      if (v <= av) return false;
      final d = await _disk(), out = File('${d.path}/catalog.json');
      if (await out.exists()) {
        try {
          if (_parse(await out.readAsString()).$1 >= v && await ready() != null) return false;
        } catch (_) {} // सहेजी सूची ख़राब: नई से बदलो
      }
      await d.create(recursive: true);
      final keep = <String>{'catalog.json'};
      for (final id in _changed(apk, now)) {
        final c = now[id]!, f = _file(d, c);
        keep.add(f.uri.pathSegments.last);
        if (await _good(f, c)) continue;
        final b = await _fetcher.get(Uri.parse('$kMindMapBase/${c.file}'));
        if (crypto.sha256.convert(b).toString() != c.gz) throw StateError('sha');
        final tmp = File('${f.path}.tmp');
        await tmp.writeAsBytes(b, flush: true);
        await tmp.rename(f.path);
      }
      final tmp = File('${out.path}.tmp');
      await tmp.writeAsString(raw, flush: true);
      await tmp.rename(out.path);
      // खुला मैप अभी पुरानी सूची की फ़ाइलें पढ़ रहा हो सकता है: वे अगली सफ़ाई में जाएँ
      keep.addAll(_live.values.map((c) => c.file.substring(2)));
      await for (final e in d.list()) {
        if (e is File && !keep.contains(e.uri.pathSegments.last)) await e.delete();
      }
      return true;
    } catch (_) {
      _asked = false; // बिना इंटरनेट: अगली बार मैप खोलने पर फिर
      return false;
    }
  }
}
