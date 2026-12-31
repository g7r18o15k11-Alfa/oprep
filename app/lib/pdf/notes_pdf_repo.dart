import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../master/master_repo.dart' show MasterFetcher, HttpMasterFetcher;

/// नोट की एक PDF: Drive की फ़ाइल [drive], (हो तो) Hosting का दूसरा पता [path], जाँच [sha256], आकार [bytes]
class NotesPdfFile {
  const NotesPdfFile({required this.drive, required this.path, required this.sha256, required this.bytes});
  final String? drive, path;
  final String sha256;
  final int bytes;

  static NotesPdfFile? of(Object? j) {
    if (j is! Map || j['s'] is! String || (j['d'] == null && j['p'] == null)) return null;
    return NotesPdfFile(drive: j['d'] as String?, path: j['p'] as String?, sha256: j['s'] as String, bytes: (j['n'] as num?)?.toInt() ?? 0);
  }

  /// पहले Drive, वह न दे (सीमा/बंद) तो Hosting
  List<Uri> get urls => [
        if (drive != null) ...[
          Uri.https('drive.google.com', '/uc', {'export': 'download', 'id': drive}), // यही ढंग ऐप की बाकी Drive फ़ाइलों में चल रहा है
          Uri.https('drive.usercontent.google.com', '/download', {'id': drive, 'export': 'download', 'confirm': 't'}),
        ],
        if (path != null) Uri.parse('$kNotesPdfBase/$path'),
      ];
}

const kNotesPdfBase = 'https://oprep-packs.web.app/notes_pdf';

/// स्टडी नोट्स की PDF (निदेशक, 25 दिसं): सूची APK में (assets/notes_pdf/index.json) और इंटरनेट से नई, इसलिए नई PDF बिना नई APK
/// के जुड़ती है। फ़ाइल एक बार उतरती है, sha256 से जाँची जाती है और ऐप की निजी जगह में रहती है (बाद में बिना इंटरनेट)।
class NotesPdfRepo {
  NotesPdfRepo({this._bundle, MasterFetcher? fetcher, this._dir})
      : _fetcher = fetcher ?? HttpMasterFetcher(timeout: const Duration(seconds: 45));

  /// ऐप में एक ही (टेस्ट बदल सकते हैं)
  static NotesPdfRepo instance = NotesPdfRepo();

  final AssetBundle? _bundle;
  final MasterFetcher _fetcher;
  Directory? _dir;
  Map<String, dynamic> _files = const {};
  int _v = 0;
  Future<void>? _init;
  bool _fresh = false;
  final Map<String, Future<File>> _inflight = {};

  static String examKey(String exam, String topic) => '$exam/$topic';

  /// मास्टर नोट 'ncert-PHY-MEC-01' → 'ncert/PHY-MEC-01'
  static String ncertKey(String noteId) => 'ncert/${noteId.startsWith('ncert-') ? noteId.substring(6) : noteId}';

  /// मास्टर रीडर: NCERT नोट, या 'alfa-<परीक्षा>-<टॉपिक>' वाला ALFA नोट। null = इस ढंग की PDF नहीं
  static String? masterKey(String kind, String id) {
    if (kind == 'ncert') return ncertKey(id);
    final m = RegExp(r'^alfa-(sipahi|daroga|ntpc|sscgd|agniveer|bssc|ssc_chsl|ssc_cgl|capf|rpf|alp|rrb_groupd|ntpc_cbt2|ssc_mts|ssc_cpo|bpsc|bpsc_ldc|bpsc_aedo|bihar_civil_court|nda|cds|upsc_prelims|vidhan_parishad|patna_high_court|bihar_fireman_homeguard|bssc_office_attendant|bssc_field_assistant|bssc_ldc_welfare|ssc_matric|ssc_steno)-(.+)$').firstMatch(id);
    return m == null ? null : examKey(m[1]!, m[2]!);
  }

  Future<Directory> _disk() async => _dir ??= Directory('${(await getApplicationSupportDirectory()).path}/notes_pdf');

  /// नई सूची तभी अपनाएँ जब उसका संस्करण चालू से पुराना न हो
  bool _take(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final v = (j['v'] as num).toInt();
    if (v < _v) return false;
    _files = j['files'] as Map<String, dynamic>;
    _v = v;
    return true;
  }

  Future<void> init() => _init ??= () async {
        try {
          _take(await (_bundle ?? rootBundle).loadString('assets/notes_pdf/index.json', cache: false));
        } catch (_) {}
        try {
          final f = File('${(await _disk()).path}/index.json');
          if (await f.exists()) _take(await f.readAsString());
        } catch (_) {}
        unawaited(refresh());
      }();

  /// इंटरनेट से नई सूची (हर बार ऐप खुलने पर एक बार)। true = मिली
  Future<bool> refresh() async {
    if (_fresh) return true;
    try {
      final raw = utf8.decode(await _fetcher.get(Uri.parse('$kNotesPdfBase/index.json')));
      if (!_take(raw)) return false;
      _fresh = true;
      final d = await _disk();
      await d.create(recursive: true);
      final tmp = File('${d.path}/index.json.tmp');
      await tmp.writeAsString(raw, flush: true);
      await tmp.rename('${d.path}/index.json');
      return true;
    } catch (_) {
      return false; // बिना इंटरनेट: पुरानी सूची
    }
  }

  /// इस नोट की PDF: चुनी भाषा वाली, वह न हो तो हिंदी। null = PDF नहीं
  Future<({NotesPdfFile file, String lang})?> find(String key, String lang) async {
    await init();
    final m = _files[key];
    if (m is! Map) return null;
    for (final l in {lang, 'hi'}) {
      final f = NotesPdfFile.of(m[l]);
      if (f != null) return (file: f, lang: l);
    }
    return null;
  }

  Future<File> load(String key, String lang, NotesPdfFile f) =>
      _inflight[f.sha256] ??= _load(key, lang, f).whenComplete(() {
        // मान न लौटाएँ: लौटा future यही होता और इंतज़ार कभी ख़त्म न होता
        _inflight.remove(f.sha256);
      });

  /// रखी PDF की कुल सीमा: इससे ऊपर जाने पर सबसे पुरानी पढ़ी PDF हटती है (फिर खोलने पर दोबारा उतरेगी)
  static int maxBytes = 300 * 1024 * 1024;
  Future<void> _trim(Directory d, String keep) async {
    try {
      final l = <(File, FileStat)>[
        await for (final e in d.list())
          if (e is File && e.path.endsWith('.pdf')) (e, await e.stat()),
      ]..sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
      var sum = l.fold(0, (n, e) => n + e.$2.size);
      for (final (f, st) in l) {
        if (sum <= maxBytes) return;
        if (f.path == keep) continue;
        await f.delete();
        sum -= st.size;
      }
    } catch (_) {} // जगह की सफ़ाई न हो पाए तो भी PDF खुलती है
  }

  Future<File> _load(String key, String lang, NotesPdfFile f) async {
    final d = await _disk();
    final stem = '${key.replaceAll('/', '_')}.$lang';
    final out = File('${d.path}/$stem.${f.sha256.substring(0, 12)}.pdf');
    if (await out.exists()) {
      if (crypto.sha256.convert(await out.readAsBytes()).toString() == f.sha256) {
        unawaited(out.setLastModified(DateTime.now()).then((_) {}, onError: (_) {})); // हाल में पढ़ी = आख़िर में हटे
        return out;
      }
    }
    Object? err;
    for (final u in f.urls) {
      try {
        final b = await _fetcher.get(u);
        if (crypto.sha256.convert(b).toString() != f.sha256) throw StateError('sha');
        await d.create(recursive: true);
        final tmp = File('${out.path}.tmp');
        await tmp.writeAsBytes(b, flush: true);
        await tmp.rename(out.path);
        // इसी नोट की पुरानी PDF हटे
        await for (final e in d.list()) {
          if (e is File && e.path != out.path && e.uri.pathSegments.last.startsWith('$stem.')) await e.delete();
        }
        await _trim(d, out.path);
        return out;
      } catch (e) {
        err = e;
      }
    }
    throw err ?? StateError('no url');
  }
}
