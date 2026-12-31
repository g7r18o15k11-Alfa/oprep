// खंड SB2_voice: Study Bot में 🎙 बोलकर पूछना (window.OPrepSTT पुल → फ़ोन की बोली-पहचान), "▶ सुनिए" (speechSynthesis →
// फ़ोन TTS) और FLAG_SECURE (केवल इसी पन्ने पर)। नक़ली recognizer / Speaker / channel से protocol-जाँच।
// चलाएँ: flutter test test/study_bot_voice_test.dart
// headless Chromium वाली जाँच के लिए शिम फ़ाइल में: SB2_DUMP=/tmp/sb2 flutter test test/study_bot_voice_test.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/core/secure_screen.dart';
import 'package:oprep/core/stt.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/screens/study_bot.dart';
import 'package:oprep/widgets/common.dart' show navigatorKey, page;

import 'screens_test.dart' show seeded, app, settle, teardown;

class _RealHttp extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final secureCalls = <String>[];
  late FakeSpeechInput stt;
  late FakeSpeaker speaker;
  final js = <String>[];

  setUpAll(() {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), (call) async => false);
    m.setMockMethodCallHandler(SecureScreen.channel, (call) async {
      secureCalls.add(call.method);
      return true;
    });
    final dump = Platform.environment['SB2_DUMP'];
    if (dump != null) {
      Directory(dump).createSync(recursive: true);
      File('$dump/voice_shim_on.js').writeAsStringSync(studyBotVoiceShimJs(stt: true));
      File('$dump/voice_shim_off.js').writeAsStringSync(studyBotVoiceShimJs(stt: false));
      File('$dump/shell_shim.js').writeAsStringSync(studyBotShimJs());
      final html = File('assets/study_bot/site/index.html').readAsStringSync();
      File('$dump/index_on.html').writeAsStringSync(studyBotInjectHead(html, studyBotVoiceShimJs(stt: true)));
      File('$dump/index_off.html').writeAsStringSync(studyBotInjectHead(html, studyBotVoiceShimJs(stt: false)));
    }
  });

  setUp(() {
    secureCalls.clear();
    js.clear();
    SecureScreen.debugReset();
    StudyBotScreen.sttUnavailable = false;
    stt = FakeSpeechInput();
    SpeechInput.instance = stt;
    speaker = FakeSpeaker();
    Speaker.instance = speaker;
    RecordingController.instance = RecordingController(port: FakeRecorderPort());
    StudyBotScreen.debugWebOverride = (_) => const ColoredBox(key: ValueKey('sb_web_stub'), color: kStudyBotBg);
    StudyBotScreen.debugJs = js.add;
  });
  tearDown(() {
    StudyBotScreen.debugWebOverride = null;
    StudyBotScreen.debugJs = null;
    StudyBotScreen.sttUnavailable = false;
  });

  group('संदेश + शिम (शुद्ध)', () {
    test('JS संदेश पढ़ना', () {
      expect(parseStudyBotMessage('{"t":"stt_start","id":3,"lang":"hi-IN"}'), (t: 'stt_start', id: 3, text: '', lang: 'hi-IN'));
      expect(parseStudyBotMessage('{"t":"stt_stop","id":3}')?.t, 'stt_stop');
      expect(parseStudyBotMessage('{"t":"say","id":2,"text":"नमस्ते","lang":"hi-IN"}'), (t: 'say', id: 2, text: 'नमस्ते', lang: 'hi-IN'));
      expect(parseStudyBotMessage('{"t":"hush"}')?.t, 'hush');
      expect(parseStudyBotMessage('{"t":"url","u":"https://t.me/x"}')?.text, 'https://t.me/x');
      for (final bad in ['nope', '{"t":"url"}', '{"t":"stt_start"}', '{"t":"say","text":"x"}', '{"t":"eval","id":1}', '[1]']) {
        expect(parseStudyBotMessage(bad), isNull, reason: bad);
      }
      expect(parseStudyBotUrlMessage('{"t":"url","u":"https://t.me/x"}'), 'https://t.me/x', reason: 'पुराना URL-संदेश भी');
    });

    test('भाषा + गड़बड़ी के संदेश (हर key hi+en)', () {
      expect(studyBotSttLocale('hi-IN'), 'hi-IN');
      expect(studyBotSttLocale('hi_IN'), 'hi-IN');
      expect(studyBotSttLocale(''), 'hi-IN');
      expect(studyBotSttLocale('x";alert(1)'), 'hi-IN');
      expect(studyBotSpeakLang('en-IN'), 'en');
      expect(studyBotSpeakLang('hi-IN'), 'hi');
      expect(sttErrorCode('error_language_not_supported'), 'lang');
      expect(sttErrorCode('error_language_unavailable'), 'lang');
      expect(sttErrorCode('error_permission'), 'denied');
      expect(sttErrorCode('error_network_timeout'), 'network');
      expect(sttErrorCode('error_no_match'), 'nomatch');
      expect(sttErrorCode('error_speech_timeout'), 'nomatch');
      expect(sttErrorCode('error_busy'), 'busy');
      expect(sttErrorCode('error_client'), 'error');
      final hi = File('lib/core/strings_hi.dart').readAsStringSync(), en = File('lib/core/strings_en.dart').readAsStringSync();
      for (final c in ['denied', 'unavailable', 'lang', 'network', 'nomatch', 'rec', 'busy', 'error']) {
        final k = studyBotSttMessageKey(c)!;
        expect(hi, contains("'$k':"), reason: k);
        expect(en, contains("'$k':"), reason: k);
      }
      expect(hi, contains("'sb_tts_none':"));
      expect(en, contains("'sb_tts_none':"));
    });

    test('आवाज़-शिम: OPrepSTT/__oprepSttEvt/speechSynthesis; बंद हो तो OPrepSTT नहीं; webkit हमेशा हटे', () {
      final on = studyBotVoiceShimJs(stt: true), off = studyBotVoiceShimJs(stt: false);
      for (final k in ['window.OPrepSTT = {', "t:'stt_start'", "t:'stt_stop'", 'window.__oprepSttEvt', "'partial'", "'final'", "'end'", "'denied'", "'unavailable'",
        "getElementById('mic')", "kill('webkitSpeechRecognition')", "kill('SpeechRecognition')", "'speechSynthesis'", "'SpeechSynthesisUtterance'",
        "t:'say'", "t:'hush'", 'window.__oprepSaid', 'onerror', 'onend', '$kStudyBotChannel.postMessage']) {
        expect(on, contains(k), reason: k);
      }
      expect(on, contains('if (true) window.OPrepSTT'));
      expect(off, contains('if (false) window.OPrepSTT'));
      expect(off, contains("kill('webkitSpeechRecognition')"));
    });

    test('<head> में app.js से पहले; </script> टूटे नहीं', () {
      const html = '<!DOCTYPE html>\n<html lang="hi">\n<head>\n<meta charset="utf-8"></head><body><script src="app.js"></script></body></html>';
      final out = studyBotInjectHead(html, 'var a = "</script>";');
      expect(out.indexOf('<script>'), greaterThan(out.indexOf('<head>')));
      expect(out.indexOf('<script>'), lessThan(out.indexOf('<meta charset')));
      expect(out.indexOf('<script>'), lessThan(out.indexOf('app.js')));
      expect(out, contains(r'var a = "<\/script>";'));
      expect(studyBotInjectHead('<p>x</p>', 'y'), '<script>y</script><p>x</p>');
      expect(studyBotInjectHead('<HEAD class="a">', 'y'), '<HEAD class="a"><script>y</script>');
    });
  });

  group('लोकल सर्वर index.html में शिम', () {
    test('index.html: शिम app.js से पहले, लंबाई सही; बाक़ी फ़ाइलें जस की तस', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final srv = StudyBotServer.instance;
        srv.headScript = () => studyBotVoiceShimJs(stt: true);
        final url = await srv.acquire();
        final c = HttpClient();
        Future<(int, int?, String)> get(String p) async {
          final r = await (await c.getUrl(url.replace(path: p))).close();
          final b = await r.fold<List<int>>(<int>[], (a, x) => a..addAll(x));
          return (r.statusCode, r.contentLength, utf8.decode(b));
        }

        final tok = url.pathSegments.first;
        final (s, len, body) = await get('/$tok/index.html');
        expect(s, 200);
        expect(len, utf8.encode(body).length);
        expect(body.indexOf('window.OPrepSTT'), greaterThan(0));
        expect(body.indexOf('window.OPrepSTT'), lessThan(body.indexOf('src="app.js"')));
        final (_, _, appJs) = await get('/$tok/app.js');
        expect(appJs, isNot(contains('__oprepVoice')));
        expect(appJs, contains('window.OPrepSTT'), reason: 'पैकेज ख़ुद पुल देखता है');
        srv.headScript = null;
        final (_, _, raw) = await get('/$tok/index.html');
        expect(raw, isNot(contains('__oprepVoice')));
        await srv.release();
        c.close(force: true);
      }, _RealHttp());
    });
  });

  Future<StudyBotScreenState> open(WidgetTester t) async {
    final st = await seeded(t);
    await t.pumpWidget(app(st, const Scaffold(body: SizedBox())));
    await settle(t);
    navigatorKey.currentState!.push(page(const StudyBotScreen()));
    await settle(t);
    return t.state<StudyBotScreenState>(find.byType(StudyBotScreen));
  }

  Future<void> close(WidgetTester t) async {
    navigatorKey.currentState?.popUntil((r) => r.isFirst);
    await settle(t);
    await teardown(t);
  }

  List<String> evts() => js.where((j) => j.contains('__oprepSttEvt(')).map((j) => j.substring(j.indexOf('__oprepSttEvt(') + 14)).toList();

  group('🎙 STT पुल (नक़ली recognizer)', () {
    testWidgets('partial → final → end; hi-IN; ऐप की आवाज़ पहले रुके', (t) async {
      final s = await open(t);
      await s.handleMessage('{"t":"stt_start","id":1,"lang":"hi-IN"}');
      expect(stt.locales, ['hi-IN']);
      expect(s.sttActive, isTrue);
      expect(speaker.stops, greaterThan(0), reason: 'फ़ोन-TTS बोल रहा हो तो रुके');
      expect(js.any((j) => j.contains('__oprepHush')), isTrue);
      stt.partial('हड़प्पा सभ्यता');
      stt.finalText('हड़प्पा सभ्यता की खोज किसने की');
      stt.end();
      await t.pump();
      expect(evts(), ['1, "partial", "हड़प्पा सभ्यता")', '1, "final", "हड़प्पा सभ्यता की खोज किसने की")', '1, "end", null)']);
      expect(s.sttActive, isFalse);
      expect(find.byType(SnackBar), findsNothing);
      await close(t);
    });

    testWidgets('stop: छात्र ने माइक फिर दबाया → recognizer.stop, अंतिम पाठ फिर भी आए', (t) async {
      final s = await open(t);
      await s.handleMessage('{"t":"stt_start","id":4,"lang":"hi-IN"}');
      await s.handleMessage('{"t":"stt_stop","id":3}');
      expect(stt.stops, 0, reason: 'पुराना id अनदेखा');
      await s.handleMessage('{"t":"stt_stop","id":4}');
      expect(stt.stops, 1);
      stt.finalText('प्लासी');
      stt.end();
      await t.pump();
      expect(evts(), ['4, "final", "प्लासी")', '4, "end", null)']);
      await close(t);
    });

    testWidgets('अनुमति-अस्वीकार: error denied (शिम माइक छिपाए) + साफ़ संदेश; इस पन्ने पर आगे OPrepSTT नहीं', (t) async {
      final s = await open(t);
      expect(s.headScript(), contains('if (true) window.OPrepSTT'));
      stt.result = SttStart.denied;
      await s.handleMessage('{"t":"stt_start","id":1,"lang":"hi-IN"}');
      await t.pump();
      expect(evts(), ['1, "error", "denied")', '1, "end", null)']);
      expect(find.text('माइक की अनुमति नहीं मिली — टाइप करके पूछिए। (चाहें तो फ़ोन की सेटिंग → ऐप → OPrep → अनुमतियाँ में माइक चालू करें)'), findsOneWidget);
      expect(s.headScript(), contains('if (false) window.OPrepSTT'), reason: 'पन्ना फिर लोड हो तो भी माइक छिपा');
      expect(StudyBotScreen.sttUnavailable, isFalse, reason: 'अगली बार पन्ना खोलने पर फिर पूछ सकते हैं');
      js.clear();
      await s.handleMessage('{"t":"stt_start","id":2,"lang":"hi-IN"}');
      expect(stt.locales.length, 1, reason: 'दोबारा recognizer नहीं');
      expect(evts(), ['2, "error", "denied")']);
      await close(t);
    });

    testWidgets('फ़ोन में पहचान-सेवा नहीं: unavailable → माइक छिपे, आगे के पन्नों में भी शुरू से छिपा', (t) async {
      final s = await open(t);
      stt.result = SttStart.unavailable;
      await s.handleMessage('{"t":"stt_start","id":1,"lang":"hi-IN"}');
      await t.pump();
      expect(evts().first, '1, "error", "unavailable")');
      expect(find.text('इस फ़ोन में बोलकर लिखने की सुविधा नहीं मिली — टाइप करके पूछिए।'), findsOneWidget);
      expect(StudyBotScreen.sttUnavailable, isTrue);
      expect(s.headScript(), contains('if (false) window.OPrepSTT'));
      await close(t);
    });

    testWidgets('बीच की गड़बड़ी (हिंदी नहीं): error lang + संदेश, माइक बना रहे', (t) async {
      final s = await open(t);
      await s.handleMessage('{"t":"stt_start","id":1,"lang":"hi-IN"}');
      stt.end('lang');
      await t.pump();
      expect(evts(), ['1, "error", "lang")', '1, "end", null)']);
      expect(find.text('फ़ोन की बोली-पहचान में हिंदी नहीं मिली — Google ऐप में हिंदी जोड़ें, या टाइप करके पूछिए।'), findsOneWidget);
      expect(s.headScript(), contains('if (true) window.OPrepSTT'));
      await close(t);
    });

    testWidgets('स्क्रीन बंद (back) पर सुनना रुके; बाद के नतीजे कहीं न जाएँ', (t) async {
      final s = await open(t);
      await s.handleMessage('{"t":"stt_start","id":1,"lang":"hi-IN"}');
      await t.binding.handlePopRoute();
      await settle(t);
      expect(find.byType(StudyBotScreen), findsNothing);
      expect(stt.cancels, greaterThan(0));
      expect(stt.listening, isFalse);
      js.clear();
      stt.partial('देर से');
      await t.pump();
      expect(evts(), isEmpty);
      await close(t);
    });

    testWidgets('ऐप पीछे गया (paused): सुनना रुके + पैकेज को end; inactive (अनुमति-खिड़की) पर नहीं', (t) async {
      final s = await open(t);
      await s.handleMessage('{"t":"stt_start","id":7,"lang":"hi-IN"}');
      s.didChangeAppLifecycleState(AppLifecycleState.inactive);
      await t.pump();
      expect(s.sttActive, isTrue);
      expect(stt.cancels, 0);
      s.didChangeAppLifecycleState(AppLifecycleState.paused);
      await t.pump();
      expect(s.sttActive, isFalse);
      expect(stt.cancels, 1);
      expect(evts(), ['7, "end", null)']);
      await close(t);
    });

    testWidgets('अनुमति-खिड़की के बीच छात्र ने रोका/ऐप पीछे गया: start लौटने पर recognizer बंद', (t) async {
      final s = await open(t);
      stt.hold = Completer<void>();
      final f = s.handleMessage('{"t":"stt_start","id":1,"lang":"hi-IN"}');
      await t.pump();
      s.didChangeAppLifecycleState(AppLifecycleState.paused);
      stt.hold!.complete();
      await f;
      expect(stt.cancels, greaterThanOrEqualTo(2));
      expect(s.sttActive, isFalse);
      await close(t);
    });

    testWidgets('खेल-रिकॉर्डिंग चल रही हो तो माइक नहीं (टकराव नहीं): error rec + संदेश', (t) async {
      final s = await open(t);
      RecordingController.instance.state = RecState.recording;
      await s.handleMessage('{"t":"stt_start","id":1,"lang":"hi-IN"}');
      await t.pump();
      expect(stt.locales, isEmpty);
      expect(evts(), ['1, "error", "rec")', '1, "end", null)']);
      expect(find.text('रिकॉर्डिंग चलते समय माइक से पूछना बंद है — टाइप करके पूछिए।'), findsOneWidget);
      RecordingController.instance.state = RecState.idle;
      await close(t);
    });
  });

  group('▶ सुनिए (speechSynthesis → Speaker)', () {
    testWidgets('say → फ़ोन TTS (पुरुष, hi), पूरा होने पर __oprepSaid(id,true); en पाठ en में', (t) async {
      final s = await open(t);
      await s.handleMessage('{"t":"say","id":5,"text":"नमस्ते! मैं ओप्रेप स्टडी बॉट हूँ।","lang":"hi-IN"}');
      expect(speaker.said.single, ('नमस्ते! मैं ओप्रेप स्टडी बॉट हूँ।', 'hi'));
      expect(speaker.voices.single, 'm');
      expect(js.last, 'window.__oprepSaid && window.__oprepSaid(5, true)');
      await s.handleMessage('{"t":"say","id":6,"text":"Hello!","lang":"en-IN"}');
      expect(speaker.said.last, ('Hello!', 'en'));
      final before = speaker.stops;
      await s.handleMessage('{"t":"hush"}');
      expect(speaker.stops, before + 1, reason: 'बटन का टॉगल: speaking → cancel');
      await close(t);
    });

    testWidgets('पुरुष आवाज़ नहीं: __oprepSaid(id,false) (onerror+onend → बटन लौटे) + संदेश', (t) async {
      final s = await open(t);
      speaker.missing.add('m');
      await s.handleMessage('{"t":"say","id":9,"text":"नमस्ते","lang":"hi-IN"}');
      await t.pump();
      expect(speaker.said, isEmpty);
      expect(js.last, 'window.__oprepSaid && window.__oprepSaid(9, false)');
      expect(find.text('फ़ोन में पुरुष आवाज़ नहीं मिली — संदेश पढ़िए।'), findsOneWidget);
      await close(t);
    });

    testWidgets('बोलते समय माइक सुन रहा हो तो पहले वह रुके', (t) async {
      final s = await open(t);
      await s.handleMessage('{"t":"stt_start","id":1,"lang":"hi-IN"}');
      await s.handleMessage('{"t":"say","id":2,"text":"नमस्ते","lang":"hi-IN"}');
      expect(stt.cancels, 1);
      expect(s.sttActive, isFalse);
      await close(t);
    });
  });

  group('🔒 FLAG_SECURE (केवल Study Bot पर)', () {
    testWidgets('पन्ना खुलते ही on, छोड़ते ही off; दोहरा पन्ना = एक ही on/off (गिनती)', (t) async {
      final st = await seeded(t);
      await t.pumpWidget(app(st, const Scaffold(body: SizedBox())));
      await settle(t);
      expect(secureCalls, isEmpty, reason: 'बाक़ी ऐप में स्क्रीनशॉट चलते रहें');
      navigatorKey.currentState!.push(page(const StudyBotScreen()));
      await settle(t);
      expect(secureCalls, ['on']);
      expect(SecureScreen.refs, 1);
      navigatorKey.currentState!.push(page(const StudyBotScreen()));
      await settle(t);
      expect(secureCalls, ['on'], reason: 'घोंसलेदार: दोबारा on नहीं');
      expect(SecureScreen.refs, 2);
      navigatorKey.currentState!.pop();
      await settle(t);
      expect(secureCalls, ['on'], reason: 'एक पन्ना अभी खुला है');
      navigatorKey.currentState!.pop();
      await settle(t);
      expect(secureCalls, ['on', 'off']);
      expect(SecureScreen.refs, 0);
      await teardown(t);
    });

    test('release बिना acquire: कुछ नहीं; channel न हो तो चुप', () async {
      SecureScreen.release();
      expect(secureCalls, isEmpty);
      final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      m.setMockMethodCallHandler(SecureScreen.channel, null);
      SecureScreen.acquire();
      SecureScreen.release();
      await Future<void>.delayed(Duration.zero);
      expect(SecureScreen.refs, 0);
      m.setMockMethodCallHandler(SecureScreen.channel, (call) async {
        secureCalls.add(call.method);
        return true;
      });
    });

    test('MainActivity: "oprep/secure" on/off = FLAG_SECURE (main source set, सब flavors)', () {
      final kt = File('android/app/src/main/kotlin/com/alfaacademy/oprep/MainActivity.kt').readAsStringSync();
      expect(kt, contains('"oprep/secure"'));
      expect(kt, contains('window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)'));
      expect(kt, contains('window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)'));
      for (final f in ['oprep', 'direct', 'constable']) {
        final d = Directory('android/app/src/$f/kotlin/com/alfaacademy/oprep');
        if (!d.existsSync()) continue;
        for (final e in d.listSync().whereType<File>()) {
          expect(e.readAsStringSync(), isNot(contains('FLAG_SECURE')), reason: '${e.path}: केवल main में');
        }
      }
      final man = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(man, contains('android.permission.RECORD_AUDIO'), reason: 'पहले से (खेल-रिकॉर्डिंग) — नई अनुमति नहीं');
      expect(man, contains('android.speech.RecognitionService'));
      expect(man, isNot(contains('BLUETOOTH')));
    });
  });
}
