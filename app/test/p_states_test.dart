// दौर 2 (P एजेंट, 20 दिसं 2026) — जाँच-रिपोर्ट (oprep_audit) #2 "अनंत लोडिंग" और #17–21 "पुराने रूप"।
//
// बग: papers.dart:25, exam_info.dart:66, eligibility.dart:33, oneliners.dart:36, onboarding.dart:827 में
// `if (!snap.hasData) return Loading()` था — त्रुटि की कोई शाखा नहीं (सामग्री न खुले तो चक्र अनंत), और future `build` में
// बनता था (हर rebuild पर दोबारा)। अब साझा `AsyncBody` (widgets/page_kit.dart): लोडिंग / त्रुटि + "दोबारा कोशिश" / ख़ाली।
// ये टेस्ट पुराने कोड पर fail होते: टूटी info.json पर `exam_info_error` नहीं, केवल घूमता चक्र; ख़ाली पेपर/वन-लाइनर पर कोई
// संदेश नहीं (ख़ाली सूची / ख़ाली pager)।
//
// PNG: flutter test --update-goldens test/p_states_test.dart → test/goldens/p/  (PSHOT_DIR=before → goldens/p_before/)
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/screens/eligibility.dart';
import 'package:oprep/screens/exam_info.dart';
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/screens/papers.dart';
import 'package:oprep/widgets/page_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show seeded, app, settle, teardown;
import 'support/test_fonts.dart';

const _dir = String.fromEnvironment('PSHOT_DIR', defaultValue: '');
String get _out => Platform.environment['PSHOT_DIR'] ?? (_dir.isEmpty ? 'p' : _dir);

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
}

void _phone(WidgetTester t, {double w = 360, double h = 640}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _wait(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await settle(t);
  }
}

Future<void> _shot(WidgetTester t, String name) async {
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/$_out/$name.png'));
}

/// [failPaths] की फ़ाइलें न खुलें (पुराने APK जैसा) — [fail] false करते ही ठीक
class _FlakySource implements ContentSource {
  _FlakySource(this.failPaths);
  final Set<String> failPaths;
  bool fail = true;
  @override
  bool get isLocal => true;
  @override
  Future<Uint8List> load(String path) {
    if (fail && failPaths.contains(path)) throw FlutterError('Unable to load asset: $path');
    return const AssetContentSource().load(path);
  }
}

Future<AppState> _flaky(WidgetTester t, _FlakySource src, {String lang = 'hi'}) async {
  late AppState st;
  await t.runAsync(() async {
    SharedPreferences.setMockInitialValues({});
    st = await AppState.create(repo: ContentRepo(src, decoder: syncDecoder));
    st.onboarded = true;
    st.lang = lang;
    st.profile.name = 'आरव';
    st.profile.exams = ['sipahi'];
    st.currentExam = 'sipahi';
    st.streakCelebrated = 1000;
  });
  return st;
}

const _sizes = [('hi', 360.0, 'hi360'), ('hi', 320.0, 'hi320'), ('en', 360.0, 'en360')];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });

  // ---- (1) AsyncBody अपने-आप: लोडिंग → त्रुटि → दोबारा कोशिश → डेटा; ख़ाली; future एक ही बार
  testWidgets('AsyncBody: त्रुटि पर "दोबारा कोशिश", फिर डेटा; future हर rebuild पर दोबारा नहीं', (t) async {
    _phone(t);
    final st = await seeded(t, onboarded: false);
    var calls = 0;
    var failNext = true;
    Future<List<int>> load() async {
      calls++;
      if (failNext) throw StateError('x');
      return [1, 2];
    }

    final key = GlobalKey();
    await t.pumpWidget(app(st, Scaffold(body: _Probe(key: key, load: load))));
    await _wait(t, 2);
    expect(find.byKey(const ValueKey('t_error')), findsOneWidget);
    expect(find.byKey(const ValueKey('t_loading')), findsNothing);
    expect(calls, 1);
    // rebuild → future दोबारा नहीं
    (key.currentState! as _ProbeState).bump();
    await _wait(t, 2);
    expect(calls, 1);
    failNext = false;
    await t.tap(find.byKey(const ValueKey('t_retry')));
    await _wait(t, 2);
    expect(calls, 2);
    expect(find.byKey(const ValueKey('t_error')), findsNothing);
    expect(find.text('2 items'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('AsyncBody: timeout पर त्रुटि (अनंत चक्र नहीं)', (t) async {
    _phone(t);
    final st = await seeded(t, onboarded: false);
    final never = Completer<List<int>>();
    await t.pumpWidget(app(st, Scaffold(body: _Probe(load: () => never.future, timeout: const Duration(seconds: 2)))));
    await t.pump();
    expect(find.byKey(const ValueKey('t_loading')), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    await t.pump();
    expect(find.byKey(const ValueKey('t_error')), findsOneWidget);
    await teardown(t);
  });

  // ---- (2) परीक्षा-जानकारी: info.json न खुले → त्रुटि + दोबारा कोशिश → ठीक
  for (final (lang, w, tag) in _sizes) {
    testWidgets('परीक्षा-जानकारी: टूटी फ़ाइल → त्रुटि + दोबारा कोशिश ($tag)', (t) async {
      _phone(t, w: w);
      final src = _FlakySource({'sipahi/info.json.gz'});
      final st = await _flaky(t, src, lang: lang);
      await t.pumpWidget(app(st, const ExamInfoScreen(exam: 'sipahi')));
      await _wait(t);
      expect(find.byKey(const ValueKey('exam_info_loading')), findsNothing, reason: 'चक्र अनंत न घूमे');
      expect(find.byKey(const ValueKey('exam_info_error')), findsOneWidget);
      await _shot(t, 'exam_info_error_$tag');
      src.fail = false;
      await t.tap(find.byKey(const ValueKey('exam_info_retry')));
      await _wait(t);
      expect(find.byKey(const ValueKey('exam_info_error')), findsNothing);
      expect(find.byKey(const ValueKey('exam_info_head')), findsOneWidget);
      expect(t.takeException(), isNull);
      await teardown(t);
    });
  }

  // ---- (3) ख़ाली हालतें: पेपर / योग्यता / वन-लाइनर
  for (final (lang, w, tag) in _sizes) {
    testWidgets('पूरे पेपर: न पेपर-सूची खुले, न नए मॉक की सूची → साफ़ ख़ाली संदेश ($tag)', (t) async {
      _phone(t, w: w);
      final st = await _flaky(t, _FlakySource({'sipahi/mocks/index.json.gz', 'sipahi/practice.json.gz'}), lang: lang);
      await t.pumpWidget(app(st, const PapersScreen(exam: 'sipahi')));
      await _wait(t);
      expect(find.byKey(const ValueKey('papers_loading')), findsNothing);
      expect(find.byKey(const ValueKey('papers_empty')), findsOneWidget);
      expect(find.text(st.s.t('pz_papers_empty')), findsOneWidget);
      await _shot(t, 'papers_empty_$tag');
      await teardown(t);
    });

    testWidgets('योग्यता-जाँच: किसी परीक्षा के नियम न खुलें → ख़ाली संदेश ($tag)', (t) async {
      _phone(t, w: w);
      final src = _FlakySource({for (final e in appExams) '$e/info.json.gz'});
      final st = await _flaky(t, src, lang: lang);
      await t.pumpWidget(app(st, const EligibilityScreen()));
      await _wait(t);
      expect(find.byKey(const ValueKey('elig_loading')), findsNothing);
      expect(find.byKey(const ValueKey('elig_empty')), findsOneWidget);
      await _shot(t, 'elig_empty_$tag');
      await teardown(t);
    });

    testWidgets('वन-लाइनर (विषय): फ़ाइल नहीं → ख़ाली संदेश + वापस ($tag)', (t) async {
      _phone(t, w: w);
      final src = _FlakySource({});
      final st = await _flaky(t, src, lang: lang);
      final m = (await t.runAsync(() => st.repo.manifest('sipahi')))!;
      final subj = m.subject('bio')!;
      src.failPaths.add('sipahi/ol/bio.json.gz'); // फ़ाइल नहीं (पुराने APK जैसा)
      await t.pumpWidget(app(st, OneLinersScreen(exam: 'sipahi', subject: subj)));
      await _wait(t);
      expect(find.byKey(const ValueKey('ol_topic_loading')), findsNothing);
      expect(find.byKey(const ValueKey('ol_topic_empty')), findsOneWidget);
      expect(find.byKey(const ValueKey('ol_topic_back')), findsOneWidget);
      await _shot(t, 'ol_topic_empty_$tag');
      await teardown(t);
    });
  }

}

/// AsyncBody की जाँच के लिए छोटा पन्ना (पुराने कोड पर यह टेस्ट नहीं चलता — AsyncBody नहीं था)
class _Probe extends StatefulWidget {
  const _Probe({super.key, required this.load, this.timeout});
  final Future<List<int>> Function() load;
  final Duration? timeout;
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  int n = 0;
  void bump() => setState(() => n++);
  @override
  Widget build(BuildContext context) => _probeBody(widget.load, widget.timeout, n);
}

Widget _probeBody(Future<List<int>> Function() load, Duration? timeout, int n) => AsyncBody<List<int>>(
      id: 't',
      load: load,
      timeout: timeout,
      isEmpty: (l) => l.isEmpty,
      builder: (context, l) => Text('${l.length} items'),
    );
