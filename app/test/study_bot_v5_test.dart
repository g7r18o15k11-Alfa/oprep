// Study Bot v5 (25 दिसं 2026): बॉट ऐप की जाँची हुई द्विभाषी सामग्री से चलता है।
// खोल की जाँच: `__content/` पथ → gzip असेट, ऐप की भाषा/परीक्षा/ताला window.OPREP में, पैकेज का "नोट्स/प्रो खोलो" संदेश, पैकेज की फ़ाइलें।
// चलाएँ: flutter test test/study_bot_v5_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/core/app_state.dart' show allExams;
import 'package:oprep/core/premium.dart' show kFreeTopicsPerSubject;
import 'package:oprep/screens/study_bot.dart';

/// flutter_test हर HttpClient को नकली (400) बना देता है — सर्वर-जाँच के लिए असली client
class _RealHttp extends HttpOverrides {}

Map<String, dynamic> _cfg(String js) {
  final m = RegExp(r'^window\.OPREP = (\{.*\});\n$', dotAll: true).firstMatch(js);
  expect(m, isNotNull, reason: js);
  return jsonDecode(m!.group(1)!) as Map<String, dynamic>;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('सामग्री का पथ', () {
    test('__content/<परीक्षा>/…json → assets/content/…json.gz', () {
      const j = 'application/json; charset=utf-8';
      expect(studyBotResolve('/t0k/__content/daroga/manifest.json', 't0k'), (asset: 'assets/content/daroga/manifest.json.gz', mime: j));
      expect(studyBotResolve('/t0k/__content/sipahi/ol/history.json', 't0k'), (asset: 'assets/content/sipahi/ol/history.json.gz', mime: j));
      expect(studyBotResolve('/t0k/__content/ntpc/q/general_awareness/3.json', 't0k'), (asset: 'assets/content/ntpc/q/general_awareness/3.json.gz', mime: j));
      expect(studyBotResolve('/t0k/__content/daroga/notes/history-anc-1.json', 't0k')?.asset, 'assets/content/daroga/notes/history-anc-1.json.gz');
    });

    test('बाहर का, अधूरा या टेढ़ा पथ = 404', () {
      for (final p in [
        '/t0k/__content/manifest.json',
        '/t0k/__content/daroga/',
        '/t0k/__content/daroga/manifest.json.gz',
        '/t0k/__content/daroga/manifest.txt',
        '/t0k/__content/daroga/../../../pubspec.json',
        '/t0k/__content/daroga/.hidden.json',
        '/t0k/__content/Daroga/manifest.json',
        '/t0k/__content/daroga/q/history.json/0.json',
        '/t0k/__content/daroga/q//0.json',
        '/x/__content/daroga/manifest.json',
      ]) {
        expect(studyBotResolve(p, 't0k'), isNull, reason: p);
      }
      // %2e%2e को Uri ख़ुद हटा देता है: नतीजा कभी सामग्री-फ़ोल्डर से बाहर या ".." वाला नहीं
      final esc = studyBotResolve('/t0k/__content/%2e%2e/study_bot/site/data/meta.json', 't0k');
      expect(esc == null || (esc.asset.startsWith(kStudyBotRoot) && !esc.asset.contains('..')), isTrue, reason: '$esc');
    });

    test('हर परीक्षा का manifest असेट में है और gzip है', () async {
      for (final e in allExams) {
        final r = studyBotResolve('/t0k/__content/$e/manifest.json', 't0k');
        expect(r, isNotNull, reason: e);
        final d = await rootBundle.load(r!.asset);
        final b = d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
        expect(b.sublist(0, 2), [0x1f, 0x8b], reason: '$e: gzip');
        final m = jsonDecode(utf8.decode(gzip.decode(b))) as Map;
        expect((m['subjects'] as List).isNotEmpty, isTrue, reason: e);
      }
    });

    test('सर्वर: Content-Encoding gzip, खुलने पर वही JSON; बॉट की अपनी फ़ाइलें बिना gzip', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final srv = StudyBotServer.instance;
        final url = await srv.acquire();
        final tok = url.pathSegments.first;
        final raw = HttpClient()..autoUncompress = false;
        final r = await (await raw.getUrl(url.replace(path: '/$tok/__content/daroga/manifest.json'))).close();
        final b = await r.fold<List<int>>(<int>[], (a, x) => a..addAll(x));
        expect(r.statusCode, 200);
        expect(r.headers.value(HttpHeaders.contentEncodingHeader), 'gzip');
        expect(r.headers.contentType?.mimeType, 'application/json');
        expect(r.contentLength, b.length);
        final m = jsonDecode(utf8.decode(gzip.decode(b))) as Map;
        expect(m['exam'], 'daroga');
        final r2 = await (await raw.getUrl(url.replace(path: '/$tok/pack.js'))).close();
        await r2.drain<void>();
        expect(r2.statusCode, 200);
        expect(r2.headers.value(HttpHeaders.contentEncodingHeader), isNull);
        final r3 = await (await raw.getUrl(url.replace(path: '/$tok/__content/daroga/nope.json'))).close();
        await r3.drain<void>();
        expect(r3.statusCode, 404);
        raw.close(force: true);
        await srv.release();
      }, _RealHttp());
    });
  });

  group('ऐप की सेटिंग → window.OPREP', () {
    test('भाषा, परीक्षा, ताला, मुफ़्त टॉपिक, परीक्षाओं की सूची', () {
      final c = _cfg(studyBotConfigJs(lang: 'en', exam: 'daroga', pro: false));
      expect(c['lang'], 'en');
      expect(c['exam'], 'daroga');
      expect(c['pro'], false);
      expect(c['free'], kFreeTopicsPerSubject);
      expect(c['exams'], allExams);
      expect(c['content'], '__content/');
      final h = _cfg(studyBotConfigJs(lang: 'hi', exam: 'sipahi', pro: true));
      expect(h['lang'], 'hi');
      expect(h['pro'], true);
    });

    test('अनजान भाषा = हिंदी, अनजान परीक्षा = पहली; </script> जैसी चीज़ कभी नहीं', () {
      final c = _cfg(studyBotConfigJs(lang: 'xx', exam: '</script><script>alert(1)', pro: true));
      expect(c['lang'], 'hi');
      expect(c['exam'], allExams.first);
      expect(studyBotConfigJs(lang: 'en', exam: '</script>', pro: true), isNot(contains('</script>')));
    });

    test('सर्वर index.html में OPREP आवाज़-शिम और app.js दोनों से पहले रखता है', () {
      const html = '<!DOCTYPE html><html><head><title>x</title></head><body><script src="app.js"></script><script src="guide.js"></script></body></html>';
      final out = studyBotInjectHead(html, '${studyBotConfigJs(lang: 'en', exam: 'ntpc', pro: true)}${studyBotVoiceShimJs(stt: true)}');
      expect(out.indexOf('window.OPREP'), greaterThan(0));
      expect(out.indexOf('window.OPREP'), lessThan(out.indexOf('__oprepVoice')));
      expect(out.indexOf('__oprepVoice'), lessThan(out.indexOf('src="app.js"')));
    });
  });

  group('पैकेज → ऐप: नोट्स / प्रो खोलो', () {
    test('सही संदेश', () {
      expect(parseStudyBotOpen('{"t":"open","k":"notes","exam":"daroga","topic":"history-anc-1"}'), (k: 'notes', exam: 'daroga', topic: 'history-anc-1'));
      expect(parseStudyBotOpen('{"t":"open","k":"pro","exam":"sipahi","topic":""}'), (k: 'pro', exam: 'sipahi', topic: ''));
      expect(parseStudyBotOpen('{"t":"open","k":"pro","exam":"sipahi"}')?.topic, '');
    });

    test('ग़लत संदेश = null', () {
      for (final bad in [
        'nope',
        '{"t":"url","u":"https://t.me/x"}',
        '{"t":"open","k":"settings","exam":"daroga","topic":"a"}',
        '{"t":"open","k":"notes","exam":"upsc","topic":"a"}',
        '{"t":"open","k":"notes","exam":"daroga","topic":""}',
        '{"t":"open","k":"notes","exam":"daroga"}',
        '{"t":"open","k":"notes","exam":"daroga","topic":"../x"}',
        '{"t":"open","k":"notes","exam":"daroga","topic":"A B"}',
      ]) {
        expect(parseStudyBotOpen(bad), isNull, reason: bad);
      }
      // पुराने संदेश पहले जैसे
      expect(parseStudyBotMessage('{"t":"open","k":"notes","exam":"daroga","topic":"a"}'), isNull);
      expect(parseStudyBotMessage('{"t":"hush"}')?.t, 'hush');
    });
  });

  group('पैकेज v5 की फ़ाइलें', () {
    test('index.html: app.js के बाद guide.js; pack.js मौजूद; बॉट ऐप की सामग्री __content/ से माँगता है', () async {
      final html = await rootBundle.loadString(kStudyBotAsset);
      expect(html.indexOf('src="app.js"'), greaterThan(0));
      expect(html.indexOf('src="guide.js"'), greaterThan(html.indexOf('src="app.js"')));
      final guide = await rootBundle.loadString('${kStudyBotRoot}guide.js');
      expect(guide, contains("new Worker('pack.js')"));
      expect(guide, contains("'__content/'"));
      expect(guide, contains("t: 'open', k: 'notes'"));
      expect(guide, contains('window.__oprepPro'));
      final pack = await rootBundle.loadString('${kStudyBotRoot}pack.js');
      expect(pack, contains("'/manifest.json'"));
      // भाषा कभी मिली-जुली नहीं: English में वही पंक्ति जिसकी English पूरी है
      expect(pack, contains('never mix'));
    });

    test('पैकेज जिन परीक्षाओं के नाम जानता है = ऐप की परीक्षाएँ', () async {
      final guide = await rootBundle.loadString('${kStudyBotRoot}guide.js');
      for (final e in allExams) {
        expect(guide, contains('$e: ['), reason: e);
      }
    });
  });
}
