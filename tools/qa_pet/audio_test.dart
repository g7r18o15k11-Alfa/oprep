// QA (केवल runner पर): असली ऐप, असली plugins: आवाज़ परखें, फिर एक दौड़। drive.py साथ-साथ फ़ोन की audio-सूची छापता है।
import 'package:alfa_physical/app_state.dart';
import 'package:alfa_physical/home.dart';
import 'package:alfa_physical/main.dart' as app;
import 'package:alfa_physical/onboarding.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:integration_test/integration_test.dart';

// ignore: avoid_print
void say(String s) => print('QA $s');
Finder k(String x) => find.byKey(ValueKey(x));
Future<void> wait(WidgetTester t, int ms) async {
  final w = Stopwatch()..start();
  while (w.elapsedMilliseconds < ms) {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await t.pump();
  }
}

Future<void> tap(WidgetTester t, String key) async {
  final f = k(key);
  if (f.evaluate().isEmpty) return say('BLOCKED $key');
  await t.ensureVisible(f.first);
  await wait(t, 300);
  await t.tap(f.first, warnIfMissed: false);
  say('TAP $key');
  await wait(t, 300);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('audio', (t) async {
    AudioLogger.logLevel = AudioLogLevel.info;
    final tts = FlutterTts();
    try {
      say('TTS engines ${await tts.getEngines} default ${await tts.getDefaultEngine} hi ${await tts.isLanguageAvailable('hi-IN')} en ${await tts.isLanguageAvailable('en-IN')}');
    } catch (e) {
      say('TTS error $e');
    }
    await app.main();
    await wait(t, 3000);
    final o = find.byType(OnboardingScreen);
    if (o.evaluate().isNotEmpty) {
      final st = AppScope.read(o.evaluate().first);
      st.physical.markNotifAsked();
      st.setProfile(name: 'राहुल कुमार', gender: 'M', exams: ['sipahi']);
    }
    await wait(t, 4000);
    say('home ${find.byType(HomeScreen).evaluate().length}');
    await tap(t, 'rd_gear');
    await wait(t, 800);
    await tap(t, 'rd_fb_row');
    await tap(t, 'rw_voice_test');
    await wait(t, 9000);
    final said = k('rw_voice_said').evaluate();
    say('SAID ${said.isEmpty ? '-' : (said.first.widget as Text).data}');
    await t.tapAt(const Offset(200, 60));
    await wait(t, 1000);
    await tap(t, 'rd_start');
    String? last;
    for (var i = 0; i < 1300; i++) {
      await wait(t, 100);
      final e = k('rw_say').evaluate(), c = k('rw_count').evaluate().isNotEmpty;
      final now = e.isEmpty ? (c ? 'COUNT' : (k('rw_waiting').evaluate().isNotEmpty ? 'WAITING' : '-')) : 'LIVE ${(e.first.widget as Text).data}';
      if (now != last) say('SCREEN ${last = now}');
    }
    say('DONE');
  }, timeout: const Timeout(Duration(minutes: 8)));
}
