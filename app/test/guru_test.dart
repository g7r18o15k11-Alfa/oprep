// गुरुजी चरण 1 (डेटा की नींव): GuruStore (5 नई चीज़ें), GuruRecord (एक छात्र का पूरा रिकॉर्ड), सिपाही ट्रेंड asset,
// Study Bot सार। चलाएँ: flutter test test/guru_test.dart
// proof-शॉट: flutter test --update-goldens test/guru_test.dart  → test/goldens/guru/
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/guru_record.dart';
import 'package:oprep/core/guru_store.dart';
import 'package:oprep/core/guru_trend.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/screens/guru_record.dart';
import 'package:oprep/screens/study_bot.dart' show parseStudyBotState;
import 'package:oprep/widgets/study_zone.dart' show guruFeatureForZone;
import 'package:shared_preferences/shared_preferences.dart';

import 'aaj_feedback_test.dart' show fonts;
import 'screens_test.dart' show seeded, app, settle, teardown, testNow;

Future<GuruStore> _fresh(Clock clock, {Map<String, Object>? prefs}) async {
  SharedPreferences.setMockInitialValues(prefs ?? {});
  final s = Store(await SharedPreferences.getInstance());
  return GuruStore(s, clock)..load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
  });

  group('GuruStore', () {
    test('टॉपिक-वार समय जुड़ता है; टॉपिक के बिना स्क्रीन कुछ नहीं जोड़ती', () async {
      final g = await _fresh(Clock(testNow));
      g.addTopicSeconds('sipahi|HIS-1', 'notes', 90);
      g.addTopicSeconds('sipahi|HIS-1', 'oneliners', 30);
      g.addTopicSeconds(null, 'notes', 500);
      g.addTopicSeconds('sipahi|HIS-2', 'notes', 0);
      expect(g.topicSeconds('sipahi', 'HIS-1'), 120);
      expect(g.topicSec['sipahi|HIS-1']!['notes'], 90);
      expect(g.topicSec.length, 1);
    });

    test('400 टॉपिक की सीमा: सबसे कम समय वाला हटता है', () async {
      final g = await _fresh(Clock(testNow));
      for (var i = 0; i < 400; i++) {
        g.addTopicSeconds('e|t$i', 'notes', 10 + i);
      }
      g.addTopicSeconds('e|new', 'notes', 5);
      expect(g.topicSec.length, 400);
      expect(g.topicSec.containsKey('e|t0'), isFalse); // सबसे कम (10 सेकंड) गया
      expect(g.topicSec.containsKey('e|new'), isTrue);
    });

    test('नोट पूरा: पहली बार का दिन/समय रहता है, दोबारा पर again बढ़ता है', () async {
      final clock = Clock(DateTime(2026, 12, 3, 21, 45));
      final g = await _fresh(clock);
      g.addTopicSeconds('sipahi|HIS-1', 'notes', 300);
      g.markNoteDone('sipahi', 'HIS-1');
      clock.set(DateTime(2026, 12, 5, 8, 0));
      g.markNoteDone('sipahi', 'HIS-1');
      final d = g.noteDone['sipahi|HIS-1']!;
      expect(d.day, '2026-12-03');
      expect(d.atMin, 21 * 60 + 45);
      expect(d.secAtDone, 300);
      expect(d.again, 1);
    });

    test('ऑडियो/वीडियो का हिसाब', () async {
      final g = await _fresh(Clock(testNow));
      g.addAudio('sipahi|HIS-1', listenedSec: 40);
      g.addAudio('sipahi|HIS-1', listenedSec: 20, completed: true, newPlay: false);
      g.addVideoTap('sipahi|HIS-1');
      final m = g.media['sipahi|HIS-1']!;
      expect((m.audioPlays, m.audioSec, m.audioDone, m.videoTaps), (1, 60, 1, 1));
      expect(g.touched('audio'), isTrue);
      expect(g.touched('video'), isTrue);
    });

    test('फ़ीचर की पहली छुअन: पहली तारीख़ नहीं बदलती; अनछुए सूची में', () async {
      final clock = Clock(DateTime(2026, 12, 3));
      final g = await _fresh(clock);
      expect(g.untouched, GuruStore.features);
      g.touchFeature('notes');
      clock.set(DateTime(2026, 12, 9));
      g.touchFeature('notes');
      expect(g.firstTouch['notes'], '2026-12-03');
      expect(g.untouched.contains('notes'), isFalse);
      expect(guruFeatureForZone('essentials'), 'essentials');
      expect(guruFeatureForZone('other'), isNull);
      for (final k in ['notes', 'oneliners', 'test', 'essentials']) {
        expect(GuruStore.features, contains(guruFeatureForZone(k)));
      }
    });

    test('परीक्षा-तारीख़: बचे दिन; बीती/ग़लत तारीख़ = null', () async {
      final g = await _fresh(Clock(DateTime(2026, 12, 21, 15)));
      g.setExamDate('sipahi', '2027-01-04');
      expect(g.daysToExam('sipahi'), 14);
      g.setExamDate('sipahi', '2026-12-21');
      expect(g.daysToExam('sipahi'), 0);
      g.setExamDate('sipahi', '2026-12-01');
      expect(g.daysToExam('sipahi'), isNull);
      g.setExamDate('sipahi', 'ग़लत');
      expect(g.daysToExam('sipahi'), isNull);
      expect(g.daysToExam('daroga'), isNull);
      g.setExamDate('sipahi', null);
      expect(g.examDate.containsKey('sipahi'), isFalse);
    });

    test('ग़ायब दिन: पिछली बार से कितने दिन बाद खुला; एक दिन में दोबारा नहीं गिनता', () async {
      final clock = Clock(DateTime(2026, 12, 10, 9));
      final g = await _fresh(clock);
      g.noteOpen();
      expect(g.lastGapDays, 0);
      clock.set(DateTime(2026, 12, 10, 20));
      g.noteOpen();
      expect(g.openDays.length, 1);
      clock.set(DateTime(2026, 12, 14, 7));
      g.noteOpen();
      expect(g.lastGapDays, 4);
      expect(g.openDays, ['2026-12-10', '2026-12-14']);
    });

    test('रोज़ का समय: सीमा के भीतर रखा जाता है', () async {
      final g = await _fresh(Clock(testNow));
      g.setDailyPlan(atMin: 2000, minutes: 3);
      expect((g.dailyAtMin, g.dailyMinutes), (1439, 10));
    });

    test('फ़ोन में लिखकर दोबारा पढ़ने पर सब वही (round trip)', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = Store(prefs);
      final clock = Clock(DateTime(2026, 12, 3, 10, 5));
      final a = GuruStore(store, clock)..load();
      a.addTopicSeconds('sipahi|HIS-1', 'notes', 77);
      a.markNoteDone('sipahi', 'HIS-1');
      a.addAudio('sipahi|HIS-1', listenedSec: 9);
      a.touchFeature('mindmap');
      a.setExamDate('sipahi', '2027-02-01');
      a.setDailyPlan(atMin: 360, minutes: 120);
      a.noteOpen();
      a.setStudyBot({'streak': 3, 'today': 2});
      store.flush();
      final b = GuruStore(Store(prefs), clock)..load();
      expect(b.topicSeconds('sipahi', 'HIS-1'), 77);
      expect(b.noteDone['sipahi|HIS-1']!.atMin, 10 * 60 + 5);
      expect(b.media['sipahi|HIS-1']!.audioSec, 9);
      expect(b.firstTouch['mindmap'], '2026-12-03');
      expect(b.examDate['sipahi'], '2027-02-01');
      expect((b.dailyAtMin, b.dailyMinutes), (360, 120));
      expect(b.openDays, ['2026-12-03']);
      expect(b.studyBot, {'streak': 3, 'today': 2});
    });

    test('ख़राब/अधूरा JSON से ऐप नहीं गिरता', () async {
      final g = await _fresh(Clock(testNow), prefs: {'oprep_guru_v1': '{"ts":{"a":5},"nd":"x"}'});
      expect(g.topicSec, isEmpty);
    });

    test('बैकअप और "सब मिटाएँ" दोनों में guru की key', () {
      expect(Store.keys, contains(GuruStore.key));
      expect(Store.backupKeys, contains(GuruStore.key));
    });
  });

  group('सिपाही ट्रेंड asset', () {
    late GuruTrend t;
    setUpAll(() => t = GuruTrend.parse(File('assets/guru/sipahi_trend.json').readAsStringSync()));

    test('गिनती स्रोत से मिलती है (47 पाली, 4,591 प्रश्न, 962 उप-टॉपिक)', () {
      expect((t.exam, t.papers, t.questions), ('sipahi', 47, 4591));
      expect(t.subjects.fold<int>(0, (a, s) => a + s.questions), 4591);
      expect(t.subtopics.length, 962);
      expect(t.subtopics.map((s) => s.id).toSet().length, 962);
      expect(t.subtopics.every((s) => const {'A', 'B', 'C'}.contains(s.tier)), isTrue);
    });

    test('ताज़ा (2024–26) बनाम पहले: प्रश्न-बैंक v1.3 से, जोड़ पूरे से मिलता है', () {
      expect((t.recent.from, t.recent.to, t.recent.papers, t.recent.questions), (2024, 2026, 15, 1500));
      expect((t.before.papers, t.before.questions), (32, 3091));
      expect(t.recent.papers + t.before.papers, t.papers);
      expect(t.recent.questions + t.before.questions, t.questions);
      expect(t.recent.subjects.fold<int>(0, (a, s) => a + s.questions), 1500);
      // योजना-doc (QA PASS) की संख्याएँ
      expect(t.per100('इतिहास'), 12.9);
      expect(t.per100('जीव विज्ञान'), 11.5);
      expect(t.per100Before('इतिहास'), 10.0);
      expect(t.per100Before('बिहार सामान्य ज्ञान'), 2.8);
      expect(t.recent.subjects.first.name, 'इतिहास');
    });

    test('"100 में इतने" और टॉप उप-टॉपिक', () {
      expect(t.per100('इतिहास'), 12.9);
      expect(t.per100('कुछ नहीं'), 0);
      final top = t.topSubtopics('इतिहास', n: 3);
      expect(top.length, 3);
      expect(top[0].score >= top[1].score && top[1].score >= top[2].score, isTrue);
      // सारे विषयों की हिस्सेदारी लगभग 100 (रेखा-गोल की वजह से 100.1 तक)
      expect(t.subjects.fold<double>(0, (a, s) => a + s.sharePct), closeTo(100, .5));
    });
  });

  group('Study Bot सार', () {
    test('केवल संख्याएँ और केवल जाने-पहचाने नाम', () {
      final m = parseStudyBotState(jsonEncode({
        't': 'sb_state',
        'n': {'streak': 4, 'today': 3, 'wrong': 2, 'bookmarks': 9, 'chat': 51, 'secret': 99, 'files': -5, 'queue': 'x'},
      }));
      expect(m, {'streak': 4, 'today': 3, 'wrong': 2, 'bookmarks': 9, 'chat': 51, 'files': 0});
    });
    test('ग़लत संदेश = null', () {
      expect(parseStudyBotState('नहीं JSON'), isNull);
      expect(parseStudyBotState('{"t":"url","u":"x"}'), isNull);
      expect(parseStudyBotState('{"t":"sb_state","n":{}}'), isNull);
      expect(parseStudyBotState('{"t":"sb_state","n":{"zzz":1}}'), isNull);
    });
  });

  group('GuruRecord (एक छात्र का पूरा रिकॉर्ड)', () {
    testWidgets('ख़ाली छात्र: सब शून्य, सारे फ़ीचर अनछुए, JSON बनता है', (t) async {
      final st = await seeded(t);
      // seeded में भरा-पूरा ट्रायल छात्र है — guru की अपनी चीज़ें अब भी ख़ाली
      final r = GuruRecord.build(st);
      expect(r.json['v'], 1);
      expect(jsonDecode(r.toJsonString()), isA<Map>());
      expect(r.daysToExam, isNull);
      expect(r.notesDone, 0);
      expect(r.daysAway, 0);
      expect(r.examMix, isEmpty); // ट्रेंड नहीं दिया
      await teardown(t);
    });

    testWidgets('असली घटनाएँ रिकॉर्ड में दिखती हैं: समय, नोट, ऑडियो, तारीख़, Study Bot, ट्रेंड', (t) async {
      final st = await seeded(t);
      final trend = GuruTrend.parse(File('assets/guru/sipahi_trend.json').readAsStringSync());
      final ex = st.exam;
      final tid = st.repo.manifestIfLoaded(ex)!.topicById.keys.first;
      // टॉपिक-वार समय सीधे StudyTracker से (असली रास्ता: tracker → guru)
      st.tracker.enter('notes', topic: '$ex|$tid');
      st.tracker.touch();
      st.clock.advance(const Duration(seconds: 90));
      st.tracker.touch();
      st.tracker.tick();
      st.tracker.exit('notes');
      expect(st.guru.topicSeconds(ex, tid), inInclusiveRange(89, 90));
      st.guru.markNoteDone(ex, tid);
      st.guru.addAudio('$ex|$tid', listenedSec: 120);
      st.guru.addVideoTap('$ex|$tid');
      st.guru.setExamDate(ex, '2027-01-31');
      st.guru.setDailyPlan(atMin: 6 * 60, minutes: 180);
      st.guru.setStudyBot({'streak': 5});
      final r = GuruRecord.build(st, trend: trend);
      expect(r.notesDone, 1);
      expect(r.daysToExam, DateTime(2027, 1, 31).difference(DateTime(testNow.year, testNow.month, testNow.day)).inDays);
      final media = r.json['media'] as Map;
      expect((media['audioPlays'], media['audioMin'], media['videoTaps']), (1, 2, 1));
      expect(r.touched, containsAll(['studybot', 'notes']));
      expect(r.untouched, isNot(contains('studybot')));
      expect(r.topTopics.first['topic'], tid);
      expect(r.topTopics.first['notesDone'], true);
      if (ex == 'sipahi') {
        expect(r.examMix.first['subject'], 'इतिहास');
        expect(r.examMix.first['per100'], 12.9);
        expect(r.examMix.length, 5);
        expect(r.examMix.any((m) => m['subject'] == 'अंग्रेज़ी'), isFalse); // सिपाही में अंग्रेज़ी नहीं
      }
      // दायरा: अभ्यास चालू परीक्षा का (agg 'exam|s:')
      var solved = 0;
      st.progress.agg.forEach((k, a) {
        if (k.startsWith('$ex|s:')) solved += a.attempted;
      });
      expect(r.answered, solved);
      expect(r.pakka, st.progress.mistakes.values.where((m) => m.exam == ex && m.pakka).length);
      expect((r.json['goal'] as Map)['dailyMinutes'], 180);
      // प्रगति के असली स्टोर से मेल
      expect(r.mistakesOpen, st.progress.openMistakes(ex).length);
      await teardown(t);
    });
  });

  group('एक-पन्ना स्क्रीन', () {
    // FontLoader असली async माँगता है — testWidgets (fake async) के अंदर अटक जाता है, इसलिए यहाँ
    setUpAll(() async => fonts());
    Future<void> phone(WidgetTester t, double w, {double h = 640}) async {
      t.view.physicalSize = Size(w * 3, h * 3);
      t.view.devicePixelRatio = 3.0;
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    }

    // (चौड़ाई, ऊँचाई, नाम): 360/320 = आम फ़ोन; 360x1720 = पूरा पन्ना एक तस्वीर में (निदेशक को दिखाने के लिए)
    for (final (w, h, tag) in [(360.0, 640.0, '360'), (320.0, 640.0, '320'), (360.0, 1720.0, 'full_360'), (320.0, 1800.0, 'full_320')]) {
      testWidgets('खुलता है, कोई overflow नहीं ($tag)', (t) async {
        await phone(t, w, h: h);
        final st = await seeded(t);
        final man = st.repo.manifestIfLoaded(st.exam)!;
        final ids = man.topicById.keys.toList();
        st.guru.setExamDate(st.exam, '2027-01-31');
        st.guru.setDailyPlan(minutes: 180);
        st.guru.addTopicSeconds('${st.exam}|${ids[0]}', 'notes', 600);
        st.guru.addTopicSeconds('${st.exam}|${ids[1]}', 'oneliners', 240);
        st.guru.addTopicSeconds('${st.exam}|unknown-id', 'notes', 900); // सूची में नहीं — पन्ने पर नहीं दिखना चाहिए
        st.guru.markNoteDone(st.exam, ids[0]);
        st.guru.addAudio('${st.exam}|${ids[0]}', listenedSec: 260, completed: true);
        st.guru.setStudyBot({'streak': 2, 'today': 4});
        final trend = GuruTrend.parse(File('assets/guru/sipahi_trend.json').readAsStringSync());
        await t.pumpWidget(app(st, GuruRecordScreen(trend: trend)));
        await settle(t);
        expect(t.takeException(), isNull);
        expect(find.text('गुरुजी: मेरा रिकॉर्ड'), findsOneWidget);
        expect(find.text('परीक्षा तक'), findsOneWidget);
        expect(find.text('पढ़ाई का समय'), findsOneWidget);
        expect(find.textContaining('unknown-id'), findsNothing); // आंतरिक ID छात्र को कभी नहीं
        expect(find.textContaining(ids[0]), findsNothing);
        // QA दौर 2: "7 दिन में खुला" कभी "लगातार दिन" से कम नहीं (openDays नया स्टोर है)
        final rh = GuruRecord.build(st, trend: trend).json['rhythm'] as Map;
        expect(rh['openDays7'] as int, greaterThanOrEqualTo((rh['streak'] as int).clamp(0, 7)));
        expect(find.text('7 दिन में खुला'), findsOneWidget);
        if (tag.startsWith('full')) {
          expect(find.text(man.topicById[ids[0]]!.hi), findsOneWidget);
          // "समय वाले टॉपिक" = जितने दिखते हैं (unknown-id नहीं गिना)
          expect((GuruRecord.build(st, trend: trend).json['study'] as Map)['topicsTimed'], 2);
          expect(find.text('लक्ष्य/दिन'), findsOneWidget);
          expect(find.text('3 घं. 0 मि.'), findsOneWidget); // छात्र का अपना 180 मिनट = एक ही लक्ष्य
          expect(find.textContaining('फ़ाइलों'), findsNothing); // अंदर की बात छात्र को नहीं
        }
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/guru/record_$tag.png'));
        await teardown(t);
      });
    }
  });
}
