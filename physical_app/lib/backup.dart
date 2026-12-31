// पूरे डेटा का बैकअप: एक JSON फ़ाइल (छात्र, अभ्यास, दौड़ें, वज़न, फ़ोटो base64 में)। फ़ाइल share sheet से छात्र ख़ुद रखता है
// (Drive, WhatsApp, Files); वापस लाते समय पहले पूरी जाँच, फिर छात्र की हाँ, तब बदलाव।
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

import 'app_state.dart';
import 'photos.dart' show PhysicalPhotoFiles;
import 'physical_store.dart';
import 'share.dart' show PhysicalShare;
import 'store.dart' show dayKey;

class BackupData {
  BackupData(this.profile, this.log, this.files, this.day, this.tests, this.runs);
  final Map<String, dynamic> profile, log;

  /// (documents के अंदर का रास्ता, base64)
  final List<(String, String)> files;

  /// किस दिन का बैकअप
  final String day;
  final int tests, runs;
}

abstract final class Backup {
  static const app = 'alfa_physical', format = 1;

  /// फ़ाइल चुनना (टेस्ट में बदला जा सकता है)। कोई type नहीं: WhatsApp/Drive से आई .json का type अलग-अलग होता है
  static Future<XFile?> Function() pick = openFile;

  static Future<File> write(AppState st) async {
    final file = File('${(await PhysicalShare.tempDir()).path}/${PhysicalShare.prefix}Physical_backup_${dayKey(st.now)}.json');
    final docs = (await PhysicalPhotoFiles.documents()).path;
    final log = st.physical.toJson()..remove('photoPending');
    final photos = [for (final p in st.physical.photos) p.path];
    // एक-एक फ़ोटो लिखी जाती है: सब एक साथ याद में नहीं आतीं
    final out = file.openWrite();
    try {
      out.write('{"app":"$app","format":$format,"day":"${dayKey(st.now)}","profile":${jsonEncode(st.toJson())},"log":${jsonEncode(log)},"files":[');
      var first = true;
      for (final path in photos) {
        final f = File('$docs/$path');
        if (!f.existsSync()) continue;
        if (!first) out.write(',');
        first = false;
        out.write('{"path":${jsonEncode(path)},"data":"${base64Encode(await f.readAsBytes())}"}');
        await out.flush();
      }
      out.write(']}');
      await out.flush();
    } finally {
      await out.close();
    }
    return file;
  }

  /// रास्ता केवल हमारे अपने रूप का: फ़ाइल बाहर से आती है, वह ऐप के folder से बाहर कुछ न लिख सके
  static final _path = RegExp(r'^physical_photos/[a-z_]+/[a-z_]+/\d{4}-\d{2}-\d{2}_\d+\.jpg$');

  static Object? _decode(String path) => jsonDecode(File(path).readAsStringSync());

  /// पढ़ना और जाँचना; हमारी फ़ाइल न हो या कुछ ख़राब हो तो त्रुटि। अभी तक फ़ोन में कुछ नहीं बदलता।
  static Future<BackupData> read(String path) async {
    final j = await compute(_decode, path);
    if (j is! Map<String, dynamic> || j['app'] != app || j['format'] is! int || (j['format'] as int) > format) throw const FormatException('not a backup');
    final profile = (j['profile'] as Map).cast<String, dynamic>(), log = (j['log'] as Map).cast<String, dynamic>();
    if (profile['gender'] is! String || profile['exams'] is! List) throw const FormatException('profile');
    final files = [
      for (final f in j['files'] as List)
        if (f case {'path': final String p, 'data': final String d} when _path.hasMatch(p)) (p, d) else throw const FormatException('file'),
    ];
    final have = {for (final f in files) f.$1};
    // जिस फ़ोटो की फ़ाइल साथ नहीं, उसकी पंक्ति भी नहीं
    if (log['photos'] case final List l) log['photos'] = [for (final x in l) if (x is Map && have.contains(x['path'])) x];
    final (tests, runs, _) = PhysicalStore.check(log);
    return BackupData(profile, log, files, '${j['day'] ?? ''}', tests, runs);
  }

  /// अभी का सब हटाकर [b] लगाएँ। फ़ोटो पहले अलग folder में पूरी लिखी जाती हैं: जगह कम पड़े तो पुराना डेटा वैसा ही रहे।
  static Future<void> restore(AppState st, BackupData b) async {
    final docs = (await PhysicalPhotoFiles.documents()).path;
    const folder = PhysicalPhotoFiles.folder;
    final fresh = Directory('$docs/restore_new'), old = Directory('$docs/restore_old'), live = Directory('$docs/$folder');
    for (final d in [fresh, old]) {
      if (d.existsSync()) await d.delete(recursive: true);
    }
    try {
      await fresh.create();
      for (final (path, data) in b.files) {
        final f = File('${fresh.path}/${path.substring(folder.length + 1)}');
        await f.parent.create(recursive: true);
        await f.writeAsBytes(base64Decode(data), flush: true);
      }
    } catch (_) {
      if (fresh.existsSync()) await fresh.delete(recursive: true);
      rethrow;
    }
    if (live.existsSync()) await live.rename(old.path);
    await fresh.rename(live.path);
    PhysicalPhotoFiles.forgetImages();
    st.restore(b.profile, b.log);
    if (old.existsSync()) await old.delete(recursive: true);
  }
}
