// नया पहला पन्ना और दौड़ का पन्ना: एक ही छूने में शुरू, याद रखे चुनाव, आवाज़ का बटन, संकेत का रंग, घड़ी की सुइयाँ, रोकना, GPS का जाना।
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/run_cue.dart';
import 'package:oprep_physical/src/run_coach.dart' show PaceVerdict;
import 'package:oprep_physical/src/widgets/watch_faces.dart';
import 'package:oprep_physical/src/widgets/watch_ui.dart';

import 'run_flow_test.dart' show Host, f, m, neat, theme;
import 'support.dart';

Finder _key(String k) => find.byKey(ValueKey(k));
bool? _on(WidgetTester t, String k) => t.widget<Tap>(_key(k)).selected;

void main() {
  setUpAll(loadFonts);
  tearDown(() => theme('dark'));

  group('पहला पन्ना', () {
    testWidgets('रोज़ का छात्र: एक ही छूना, और दौड़ याद रखे लक्ष्य, घड़ी और सेटिंग के साथ अपने आप शुरू', (t) async {
      final h = Host(t, settings: const RunSettings(look: WatchLook.racing, cheer: false))..targets = {'sipahi_male': 340};
      await h.open();
      expect((_on(t, 'rw_target_340'), _on(t, 'rw_target_300')), (true, false));
      expect((_on(t, 'rd_look_racing'), _on(t, 'rd_look_classic')), (true, false));
      await h.tap(_key('rd_start')); // the only touch
      for (var i = 0; i < 3; i++) {
        h.ms += 1000;
        await t.pump(const Duration(seconds: 1));
      }
      await t.pump();
      expect((h.tracker.state, h.tracker.elapsedMs), (RunState.running, 0));
      expect(t.widget<WatchView>(_key('rw_watch')).look, WatchLook.racing);
      expect(t.widget<Text>(_key('rw_left')).data, '5:40.0');
      await h.end();
    });

    testWidgets('पहली बार: सूची खुली और बटन बंद; हर परीक्षा अपनी दूरी और सीमा के साथ; चुनाव और लक्ष्य host को मिलते हैं', (t) async {
      final h = Host(t, chosen: false);
      await h.open();
      await t.tap(_key('rd_start'), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(RunWatchScreen), findsNothing);
      for (final e in [PetExam.sipahi, PetExam.daroga, PetExam.sscgd, PetExam.agniveer, PetExam.homeguard]) {
        final r = PetEngine.rules(e, m).run!;
        expect(find.descendant(of: _key('rd_exam_${e.id}'), matching: find.text('${fmtClock(r.passBand.limit)} तक')), findsOneWidget, reason: e.id);
      }
      expect(_key('rd_exam_ntpc'), findsNothing); // no running rule we can vouch for
      await h.tap(_key('rd_exam_sscgd'));
      expect((h.exam, h.chosen), (PetExam.sscgd, true));
      expect(t.widget<ActionBtn>(_key('rd_start')).onTap, isNotNull);
      expect(t.widget<Text>(_key('rd_fact')).data, startsWith('5 कि.मी. · 24:00'));
      await h.tap(_key('rw_target_1380'));
      expect(h.targets, {'sscgd_male': 1380});
      // the strip opens the list again, and closes it without a change
      await h.tap(_key('ph_exam'));
      expect(_key('rd_exams'), findsOneWidget);
      await h.tap(_key('ph_exam'));
      expect(_key('rd_exams'), findsNothing);
      expect(h.exam, PetExam.sscgd);
      await h.end();
    });

    testWidgets('360×800: शुरू का बटन बिना खिसकाए; हर छूने की जगह 44 या ज़्यादा; सब थीम, दोनों भाषाएँ', (t) async {
      for (final x in ['dark', 'light', 'white']) {
        for (final lang in ['hi', 'en']) {
          theme(x);
          final h = Host(t, lang: lang);
          await h.open();
          expect(t.getRect(_key('rd_start')).bottom, lessThan(800 - 60));
          expect(t.getRect(_key('rd_progress')).bottom, lessThan(800));
          for (final k in ['rd_menu', 'rd_voice', 'rd_gear']) {
            final o = t.getSize(_key(k));
            expect(o.width >= 40 && o.height >= 40, isTrue, reason: '$k $o'); // TouchReach gives the rest
          }
          await h.end();
        }
      }
    });

    testWidgets('साइड पैनल: पुराने पन्ने की हर चीज़ वहीं से खुलती है', (t) async {
      final h = Host(t);
      await h.open();
      Future<void> go(String id, Type page) async {
        await h.tap(_key('rd_menu'));
        await h.tap(_key('rd_p_$id'));
        await t.pumpAndSettle();
        expect(find.byType(page), findsOneWidget, reason: id);
        Navigator.of(t.element(find.byType(page))).pop();
        await t.pumpAndSettle();
      }

      await go('history', RunHistoryScreen);
      await go('rules', PetRulesScreen);
      await go('workout', WorkoutsScreen);
      await go('bmi', BmiScreen);
      await go('full_test', PetEntryScreen);
      await h.tap(_key('rd_menu'));
      await h.tap(_key('rd_p_events'));
      await t.pumpAndSettle();
      expect(_key('ph_open_sipahi'), findsOneWidget); // high jump, ready to be filled in
      expect(find.text('नतीजा लिखें'), findsOneWidget);
      await t.drag(pageList, const Offset(0, 5000));
      await t.pumpAndSettle();
      await h.tap(_key('rd_menu'));
      await h.tap(_key('rd_p_settings'));
      await t.pumpAndSettle();
      expect(_key('rd_settings_sheet'), findsOneWidget);
      await h.end();
    });

    testWidgets('OPrep के टैब में: न शीर्षक, न दूसरा ☰; आवाज़, सेटिंग और सूची लक्ष्य की पंक्ति में', (t) async {
      final h = Host(t, h: 600)..bar = false;
      await h.open();
      expect(find.text('फ़िज़िकल'), findsNothing);
      expect(find.byIcon(Icons.menu_rounded), findsNothing);
      for (final k in ['rd_voice', 'rd_gear', 'rd_menu', 'rd_start']) {
        expect(_key(k), findsOneWidget, reason: k);
      }
      expect(t.getRect(_key('rd_start')).bottom, lessThan(600));
      neat(t, 'tab');
      await h.end();
    });
  });

  group('आवाज़ का बटन', () {
    testWidgets('पहले पन्ने पर बंद → गिनती और दौड़ चुप, कोच की बात पर्दे पर; दौड़ते हुए चालू → बोलता है; फिर बंद → तुरंत चुप', (t) async {
      final h = Host(t);
      await h.open();
      await h.tap(_key('rd_voice'));
      expect(h.settings.voice, isFalse);
      expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
      await h.start();
      await h.go(405, 5.0);
      expect(h.voice.said, isEmpty);
      expect(t.widget<Text>(_key('rw_say')).data, contains('5 मिनट 22 सेकंड'));
      await h.tap(_key('rw_voice'));
      expect(h.settings.voice, isTrue);
      await h.go(605, 5.0);
      expect(h.voice.said.where((x) => x.startsWith('600 मीटर')), hasLength(1));
      final n = h.voice.said.length, stops = h.voice.stops;
      await h.tap(_key('rw_voice'));
      expect(h.settings.voice, isFalse);
      expect(h.voice.stops, stops + 1); // the sentence being spoken is cut
      await h.go(1010, 5.0);
      expect(h.voice.said.length, n);
      expect(h.tracker.state, RunState.running); // the button does nothing to the run
      await h.end();
    });

    testWidgets('पहले पन्ने पर बंद करके फिर चालू: गिनती बोली जाती है', (t) async {
      final h = Host(t);
      await h.open();
      await h.tap(_key('rd_voice'));
      await h.tap(_key('rd_voice'));
      expect(h.settings.voice, isTrue);
      await h.tap(_key('rd_start'));
      expect(h.voice.said, ['तीन']);
      await h.end();
    });
  });

  group('गिनती', () {
    testWidgets('छूने पर तुरंत शुरू, घड़ी शून्य से; पीछे जाने पर दौड़ शुरू नहीं होती', (t) async {
      final h = Host(t);
      await h.open();
      await h.tap(_key('rd_start'));
      h.ms = 1500;
      await h.tap(_key('rw_count'));
      expect(h.tracker.elapsedMs, 0);
      await h.end();

      final b = Host(t);
      await b.open();
      await b.tap(_key('rd_start'));
      await t.binding.handlePopRoute();
      await t.pump();
      await t.pump(const Duration(seconds: 5));
      await t.pump();
      expect(find.byType(RunWatchScreen), findsNothing);
      expect(b.voice.said, ['तीन']);
      await b.end();
    });

    testWidgets('GPS तैयार न हो तो छोटी सूचना; मिलते ही गिनती अपने आप; अनुमति मना हो तो वहीं से माँगते हैं', (t) async {
      final h = Host(t);
      await h.open();
      await h.fix(60);
      await h.tap(_key('rd_start'));
      expect(_key('rw_waiting'), findsOneWidget);
      expect(_key('rw_count'), findsNothing);
      neat(t, 'weak');
      await h.fix(5);
      expect(_key('rw_count'), findsOneWidget);
      await h.end();

      final d = Host(t)..gps.access = LocationAccess.denied;
      await d.open();
      await d.tap(_key('rd_start'));
      expect(_key('rw_blocked'), findsOneWidget);
      neat(t, 'denied');
      d.gps.afterAsking = LocationAccess.granted;
      await d.tap(find.text('लोकेशन की अनुमति दें'));
      expect(_key('rw_blocked'), findsNothing);
      await d.fix();
      expect(_key('rw_count'), findsOneWidget);
      await d.end();
    });
  });

  group('संकेत', () {
    test('कोच का फ़ैसला → रंग', () {
      RunCue of(PaceVerdict v, {PaceZone zone = PaceZone.inside, bool meets = true}) => cueOfVerdict(v, zone: zone, meets: meets);
      expect(of(PaceVerdict.cut), RunCue.faster);
      expect(of(PaceVerdict.tooFast), RunCue.slower);
      expect((of(PaceVerdict.onPlan), of(PaceVerdict.keep)), (RunCue.onPace, RunCue.onPace));
      // the coach says nothing: only the goal decides, and nobody who is making up time is told to hurry
      expect(of(PaceVerdict.none), RunCue.onPace);
      expect(of(PaceVerdict.none, meets: false, zone: PaceZone.faster), RunCue.onPace);
      expect(of(PaceVerdict.none, meets: false, zone: PaceZone.slower), RunCue.faster);
    });

    test('रंग कम-से-कम 4 सेकंड टिकता है; रुकने पर तुरंत हटता है', () {
      final k = CueKeeper();
      expect(k.show(RunCue.faster, 1000), RunCue.faster);
      expect(k.show(RunCue.onPace, 3000), RunCue.faster);
      expect(k.show(RunCue.faster, 4000), RunCue.faster);
      expect(k.show(RunCue.onPace, 4999), RunCue.faster);
      expect(k.show(RunCue.onPace, 5000), RunCue.onPace);
      expect(k.show(RunCue.slower, 6000), RunCue.onPace);
      expect(k.show(RunCue.none, 6100), RunCue.none);
      expect(k.show(RunCue.slower, 6200), RunCue.slower);
    });

    testWidgets('डगमगाती चाल पर भी रंग 4 सेकंड से पहले नहीं बदलता', (t) async {
      final h = Host(t);
      await h.open();
      await h.start();
      var last = RunCue.none, since = 0, changes = 0;
      while (h.meters < 1500 && h.tracker.state == RunState.running) {
        await h.go(h.meters + 1, 5.35 + .5 * math.sin(h.meters / 11));
        final c = h.run.cue;
        if (c == last) continue;
        if (last != RunCue.none && c != RunCue.none) {
          changes++;
          expect(h.tracker.elapsedMs - since, greaterThanOrEqualTo(CueKeeper.holdMs));
        }
        last = c;
        since = h.tracker.elapsedMs;
      }
      expect(changes, greaterThan(0));
      await h.end();
    });

    testWidgets('200 मीटर की हर पंक्ति और रंग एक ही बात कहते हैं', (t) async {
      for (final v in [4.6, 5.0, 5.5, 5.7, 6.4]) {
        final h = Host(t);
        await h.open();
        await h.start();
        var heard = 0, checked = 0;
        while (h.meters < 1250) {
          await h.go(h.meters + 1, v);
          if (h.voice.said.length == heard) continue;
          heard = h.voice.said.length;
          final x = h.voice.said.last;
          if (!RegExp(r'^\d+ मीटर।').hasMatch(x) || h.meters < 250) continue;
          checked++;
          if (x.contains('कम, तो')) expect(h.run.cue, RunCue.faster, reason: '$v: $x');
          if (x.contains('लय ठीक है')) expect(h.run.cue, RunCue.onPace, reason: '$v: $x');
          if (x.contains('लक्ष्य से तेज़')) expect(h.run.cue, RunCue.slower, reason: '$v: $x');
        }
        expect(checked, greaterThan(2));
        await h.end();
      }
    });
  });

  group('घड़ी', () {
    test('सुइयों के कोण और अंक', () {
      const turn = 2 * math.pi;
      expect([for (final s in [0.0, 15.0, 30.0, 45.0, 60.0, 75.5]) secondAngle(s)], [for (final x in [0, .25, .5, .75, 0, 15.5 / 60]) closeTo(x * turn, 1e-9)]);
      expect([for (final s in [0.0, 300.0, 450.0, 900.0]) minuteAngle(s)], [for (final x in [0, 1 / 3, .5, 0]) closeTo(x * turn, 1e-9)]);
      expect([for (final s in [0.0, 59.99, 60.0, 151.19, 3600.0]) watchDigits(s)], ['0:00.0', '0:59.9', '1:00.0', '2:31.1', '60:00.0']);
    });

    testWidgets('घड़ी दौड़ की घड़ी से चलती है; डायल एक ही बार बनता है, केवल सुइयाँ फिर बनती हैं', (t) async {
      for (final look in WatchLook.values) {
        final h = Host(t, settings: RunSettings(look: look));
        await h.open();
        await h.start();
        await h.go(405, 5.0);
        expect(h.run.watch.value.sec, h.tracker.elapsedMs / 1000);
        expect(h.run.watch.value.meters, closeTo(h.tracker.distance, .01));
        final st = t.state<WatchViewState>(_key('rw_watch'));
        final before = st.dials;
        await h.go(605, 5.0);
        expect((before, st.dials), (1, 1), reason: look.name);
        await h.end();
      }
    });
  });

  testWidgets('रोकना: घड़ी और दूरी ठहरते हैं, संकेत हटता है, साफ़ लिखा रहता है; फिर वहीं से आगे', (t) async {
    final h = Host(t);
    await h.open();
    await h.start();
    await h.go(605, 5.0);
    await h.tap(_key('rw_pause'));
    final at = h.tracker.elapsedMs, d = h.tracker.distance;
    expect(_key('rw_paused'), findsOneWidget);
    expect(_key('rw_cue_none'), findsOneWidget);
    for (var i = 0; i < 20; i++) {
      h.ms += 1000;
      await h.fix();
      await t.pump(const Duration(milliseconds: 500));
    }
    expect((h.tracker.elapsedMs, h.run.watch.value.sec), (at, at / 1000));
    expect(h.tracker.distance, d);
    expect(t.widget<Text>(_key('rw_say')).data, isNot(contains('GPS')));
    await h.tap(_key('rw_pause'));
    expect(_key('rw_paused'), findsNothing);
    await h.go(805, 5.0);
    expect(h.tracker.distance, closeTo(800, 12));
    expect(h.run.cue, RunCue.faster);
    await h.end();
  });

  testWidgets('GPS चला जाए तो लिखा आता है, लौटते ही हटता है; घड़ी चलती रहती है', (t) async {
    final h = Host(t);
    await h.open();
    await h.start();
    await h.go(505, 5.0);
    String say() => t.widget<Text>(_key('rw_say')).data!;
    expect(say(), isNot(contains('GPS नहीं')));
    for (var i = 0; i < 10; i++) {
      h.ms += 1000;
      await t.pump(const Duration(seconds: 1));
    }
    expect(say(), 'GPS नहीं मिल रहा। खुले में दौड़ते रहें।');
    expect(h.run.watch.value.sec, h.tracker.elapsedMs / 1000);
    neat(t, 'lost');
    h.meters += 50;
    await h.fix();
    await t.pump(const Duration(milliseconds: 600));
    expect(say(), isNot(contains('GPS नहीं')));
    await h.end();
  });

  for (final x in ['dark', 'light', 'white']) {
    for (final lang in ['hi', 'en']) {
      testWidgets('320×640, अक्षर 1.3, $x $lang: पहली बार, तैयार, सूची, सेटिंग, गिनती, दौड़, रुका, नतीजा: कुछ कटता नहीं', (t) async {
        theme(x);
        for (final (e, g, sun) in [(PetExam.sipahi, m, true), (PetExam.agniveer, m, false), (PetExam.sscgd, m, true), (PetExam.daroga, f, false)]) {
          String at(String what) => '${e.id} $what';
          final n = Host(t, lang: lang, w: 320, h: 640, scale: 1.3, exam: e, gender: g, chosen: false, settings: RunSettings(sun: sun));
          await n.open();
          neat(t, at('first'));
          await n.tap(_key('rd_exam_${e.id}'));
          neat(t, at('ready'));
          await n.tap(_key('rd_menu'));
          neat(t, at('menu'));
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
          await n.tap(_key('rd_gear'));
          for (final k in ['rd_name_row', 'rd_look_row', 'rd_fb_row']) {
            await t.ensureVisible(_key(k));
            await n.tap(_key(k));
            neat(t, at(k));
          }
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
          await press(t, _key('rd_start'));
          for (var i = 0; i < 3; i++) {
            await t.pump(const Duration(milliseconds: 200));
          }
          neat(t, at('count'));
          await n.tap(_key('rw_count'));
          await n.go(700, 4.4);
          neat(t, at('live'));
          await n.tap(_key('rw_pause'));
          neat(t, at('paused'));
          await n.tap(_key('rw_pause'));
          await n.go(5100, 5.9);
          neat(t, at('result'));
          await n.end();
        }
      });
    }
  }

  test('सेटिंग: JSON में जाकर वैसी ही लौटती है; पुराना या टूटा JSON = पहले वाली सेटिंग', () {
    const x = RunSettings(voice: false, cheer: false, track: true, sun: false, look: WatchLook.track);
    expect(RunSettings.fromJson(jsonDecode(jsonEncode(x.toJson()))), x);
    for (final old in [null, const <String, dynamic>{}, 'x', 7, {'look': 'sundial', 'voice': 3}]) {
      expect(RunSettings.fromJson(old), const RunSettings(), reason: '$old');
    }
    expect((const RunSettings().voice, const RunSettings().cheer, const RunSettings().track), (true, true, false));
  });
}
