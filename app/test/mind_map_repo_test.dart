// माइंड मैप के सुधार बिना नई APK: केवल बदले अध्याय, sha जाँच, आधा सुधार कभी नहीं
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/mind_map_repo.dart';
import 'package:oprep/master/master_repo.dart' show MasterFetcher;

final Map<String, Uint8List> _net = {};

Map<String, Object> _chap(String id, String text) {
  final b = utf8.encode(text), g = Uint8List.fromList(gzip.encode(b)), sha = sha256.convert(b).toString();
  final f = 'f/$id.${sha.substring(0, 12)}.json.gz';
  _net[f] = g;
  return {'id': id, 'f': f, 'sha': sha, 'gz': sha256.convert(g).toString()};
}

String _cat(int v, Map<String, String> chaps) => jsonEncode({
      'v': v,
      'subjects': [
        {
          'id': 'pol',
          'ch': [for (final e in chaps.entries) _chap(e.key, e.value)],
        },
      ],
    });

class _Apk extends CachingAssetBundle {
  _Apk(this.catalog);
  String catalog;
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(utf8.encode('window.ALFA_CAT=$catalog;\n'));
}

class _Net implements MasterFetcher {
  final List<String> asked = [];
  bool offline = false;
  @override
  Future<Uint8List> get(Uri url) async {
    if (offline) throw const SocketException('बंद');
    final p = url.path.substring('/mindmap/'.length);
    asked.add(p);
    return _net[p] ?? (throw HttpException('404', uri: url));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late _Net net;
  const old = {'pol-con': '{"t":"पुराना"}', 'pol-uni': '{"t":"वही"}'};
  late _Apk apk;
  MindMapRepo repo() => MindMapRepo(bundle: apk, fetcher: net, dir: dir);

  setUp(() {
    _net.clear();
    dir = Directory.systemTemp.createTempSync('mm');
    net = _Net();
    apk = _Apk(_cat(1, old));
  });
  tearDown(() => dir.deleteSync(recursive: true));

  void publish(int v, Map<String, String> c) => _net['catalog.json'] = utf8.encode(_cat(v, c));

  test('नया संस्करण: केवल बदला अध्याय उतरे, अगली बार खोलने पर लगे', () async {
    publish(2, {...old, 'pol-con': '{"t":"नया सुधार"}'});
    final r = repo();
    expect(await r.ready(), isNull);
    expect(await r.refresh(), isTrue);
    expect(net.asked.length, 2, reason: 'सूची + 1 अध्याय');
    final u = await r.ready();
    expect(u!.ids, ['pol-con']);
    expect(jsonDecode(u.catalog)['v'], 2);
    expect(await r.chapter('pol-con'), '{"t":"नया सुधार"}');
    expect(await r.refresh(), isFalse, reason: 'ऐप चलते दोबारा नहीं पूछता');
    // अगली बार ऐप खुले: दोबारा नहीं उतरता
    net.asked.clear();
    final r2 = repo();
    expect((await r2.ready())!.ids, ['pol-con']);
    expect(await r2.refresh(), isFalse);
    expect(net.asked, ['catalog.json']);
  });

  test('वही संस्करण, बिना इंटरनेट, या सूची ही न हो: APK वाली प्रति', () async {
    publish(1, {...old, 'pol-con': '{"t":"x"}'});
    expect(await repo().refresh(), isFalse);
    _net.remove('catalog.json');
    expect(await repo().refresh(), isFalse);
    net.offline = true;
    expect(await repo().refresh(), isFalse);
    expect(await repo().ready(), isNull);
    expect(dir.listSync(), isEmpty);
  });

  test('एक अध्याय ख़राब या अधूरा: पूरा सुधार रुका, बाद में पूरा होने पर ही लगे', () async {
    publish(2, {'pol-con': '{"t":"क"}', 'pol-uni': '{"t":"ख"}'});
    final k = _net.keys.lastWhere((k) => k.startsWith('f/pol-uni')), good = _net[k]!;
    _net[k] = Uint8List.fromList([1, 2, 3]);
    final r = repo();
    expect(await r.refresh(), isFalse);
    expect(await r.ready(), isNull);
    _net[k] = good;
    expect(await r.refresh(), isTrue);
    expect((await r.ready())!.ids, ['pol-con', 'pol-uni']);
  });

  test('फ़ोन में रखी फ़ाइल बिगड़ जाए: APK वाली प्रति, और अगली जाँच में दोबारा उतरे', () async {
    publish(2, {...old, 'pol-con': '{"t":"नया"}'});
    final r = repo();
    await r.refresh();
    dir.listSync().whereType<File>().firstWhere((f) => f.path.contains('pol-con')).writeAsBytesSync([0]);
    final r2 = repo();
    expect(await r2.ready(), isNull);
    await expectLater(r2.chapter('pol-con'), throwsStateError);
    expect(await r2.refresh(), isTrue);
    expect(await r2.ready(), isNotNull);
  });

  test('नई APK में सुधार आ चुका: सहेजी पुरानी सूची नहीं चलती; पुरानी फ़ाइलें हटती हैं', () async {
    publish(2, {...old, 'pol-con': '{"t":"दो"}'});
    await repo().refresh();
    apk.catalog = _cat(3, {...old, 'pol-con': '{"t":"तीन"}'});
    apk.clear();
    expect(await repo().ready(), isNull);
    publish(4, {...old, 'pol-uni': '{"t":"चार"}', 'pol-con': '{"t":"तीन"}'});
    expect(await repo().refresh(), isTrue);
    expect(dir.listSync().length, 2, reason: 'सूची + pol-uni');
  });

  test('सूची में गड़बड़ फ़ाइल-नाम (फ़ोल्डर से बाहर) नहीं माना जाता', () async {
    _net['catalog.json'] = utf8.encode(_cat(2, old).replaceFirst('f/pol-con', '../pol-con'));
    expect(await repo().refresh(), isFalse);
    expect(await repo().ready(), isNull);
  });

  test('असली APK सूची पढ़ी जाती है', () async {
    net.offline = true;
    final r = MindMapRepo(fetcher: net, dir: dir);
    File('${dir.path}/catalog.json').writeAsStringSync(
        (await rootBundle.loadString('assets/mindmap/www/data/catalog.js')).trim().replaceFirst('window.ALFA_CAT=', '').replaceFirst(RegExp(r';$'), '').replaceFirst(RegExp(r'"v":\d+'), '"v":999'));
    expect((await r.ready())!.ids, isEmpty);
  });
}
