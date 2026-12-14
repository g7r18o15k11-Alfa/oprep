import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/master/master_repo.dart' show MasterFetcher;
import 'package:oprep/media/topic_media.dart';

class _Fake implements MasterFetcher {
  _Fake(this.files);
  final Map<String, List<int>> files;
  int calls = 0;
  @override
  Future<Uint8List> get(Uri url) async {
    calls++;
    final b = files[url.path.split('/media/').last];
    if (b == null) throw const HttpException('404');
    return Uint8List.fromList(b);
  }
}

void main() {
  test('catalog, ऑडियो डाउनलोड + sha जाँच + cache', () async {
    final dir = await Directory.systemTemp.createTemp('tm');
    final audio = utf8.encode('mp3-bytes');
    final cat = {
      'schema': 1,
      'topics': {
        'sipahi/bio-1-1': {'audio': {'p': 'audio/a.mp3', 'sha': crypto.sha256.convert(audio).toString(), 'b': 9}, 'video': {'p': 'video/v.mp4'}},
        'sipahi/bio-1-2': {},
      }
    };
    final f = _Fake({'catalog.json': utf8.encode(json.encode(cat)), 'audio/a.mp3': audio});
    final tm = TopicMedia(fetcher: f, cacheDir: dir, baseUrl: 'https://x/media');
    final e = await tm.entry('sipahi', 'bio-1-1');
    expect(e!.audio, isNotNull);
    expect(e.video!.path, 'video/v.mp4');
    expect(await tm.entry('sipahi', 'bio-1-2'), isNull); // खाली = नहीं
    expect(await tm.entry('daroga', 'bio-1-1'), isNull); // दूसरी परीक्षा = नहीं
    final file = await tm.audioFile(e.audio!);
    expect(await file.readAsBytes(), audio);
    final before = f.calls;
    await tm.audioFile(e.audio!); // दोबारा इंटरनेट नहीं
    expect(f.calls, before);
  });

  test('गलत sha पर फ़ाइल सहेजी नहीं जाती; इंटरनेट बंद → पुराना व्यवहार', () async {
    final dir = await Directory.systemTemp.createTemp('tm');
    final f = _Fake({'audio/a.mp3': utf8.encode('bad')});
    final tm = TopicMedia(fetcher: f, cacheDir: dir, baseUrl: 'https://x/media');
    await expectLater(tm.audioFile(MediaFile('audio/a.mp3', 'deadbeef', 3)), throwsA(isA<FormatException>()));
    expect(File('${dir.path}/audio_a.mp3').existsSync(), isFalse);
    expect(await tm.entry('sipahi', 'bio-1-1'), isNull); // catalog न मिला
  });
}
