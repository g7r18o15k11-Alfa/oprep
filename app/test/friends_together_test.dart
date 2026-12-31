// v0.3.2: मित्र-पत्रक + "साथ पढ़ें" (TogetherService) — unit (MemoryDocStore, दो फ़ोन) + goldens (हिं/EN × 360/320)।
// सुरक्षा-नियम: firebase/tests/friends_together.test.mjs (emulator)।
// चलाएँ: flutter test test/friends_together_test.dart  (goldens: --update-goldens)
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/sync_logic.dart';
import 'package:oprep/cloud/together_service.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/screens/friends.dart';
import 'package:oprep/screens/person_sheet.dart';
import 'package:oprep/screens/room.dart';
import 'package:oprep/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime(2026, 12, 2, 10);

Future<AppState> _user(MemoryDocStore db, String uid, String name, {String lang = 'hi'}) async {
  SharedPreferences.setMockInitialValues({});
  final st = await AppState.create(
      repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400), clock: Clock(_now), cloud: CloudService(store: db, auth: MemoryAuth(nextUid: uid)));
  st.lang = lang;
  st.onboarded = true;
  st.profile = Profile()
    ..name = name
    ..dob = '2005-06-15'
    ..gender = 'M'
    ..domicile = 'BR'
    ..district = lang == 'hi' ? 'किशनगंज' : 'Kishanganj'
    ..exams = ['sipahi']
    ..createdAt = '2026-11-28';
  st.currentExam = 'sipahi';
  await st.repo.manifest('sipahi');
  expect(await st.cloud.signIn(), isNull);
  expect(await st.cloud.createAccount(name), isNull);
  return st;
}

void _befriend(MemoryDocStore db, String a, String an, String b, String bn) {
  db.docs['friends/$a/list/$b'] = {'status': 'ok', 'username': bn, 'at': _now};
  db.docs['friends/$b/list/$a'] = {'status': 'ok', 'username': an, 'at': _now};
}

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
}

Widget _app(AppState st, Widget home) => AppScope(
      notifier: st,
      child: Builder(builder: (context) {
        AppScope.of(context);
        return MaterialApp(theme: buildTheme(), debugShowCheckedModeBanner: false, navigatorKey: navigatorKey, home: home);
      }),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
  });

  group('TogetherService (दो फ़ोन, एक MemoryDocStore)', () {
    test('friendStatus: विषय का नाम (या सेटिंग बंद = ख़ाली), आज के मिनट; कोई अंक नहीं', () async {
      final db = MemoryDocStore(now: () => _now);
      final a = await _user(db, 'u_a', 'aarav_kne');
      final m = a.repo.manifestIfLoaded('sipahi')!;
      a.progress.lastTopic = 'sipahi|${m.topicById.keys.firstWhere((k) => k.startsWith('history'))}';
      a.tracker.secondsByDay[dayKey(_now)] = 80 * 60;
      final tg = TogetherService.of(a.cloud);
      expect(await tg.writeStatus(), isNull);
      final d = db.docs['friendStatus/u_a']!;
      expect(d['subj'], 'इतिहास');
      expect(d['subjE'], 'History');
      expect(d['todayMin'], 80);
      expect(d.keys.toSet(), {'subj', 'subjE', 'studying', 'todayMin', 'day', 'streak', 'tg', 'tgMin', 'lastActive'});
      a.setShareStudying(false);
      expect(await tg.writeStatus(), isNull);
      expect(db.docs['friendStatus/u_a']!['subj'], '');
      expect(db.docs['friendStatus/u_a']!['subjE'], '');
      // सेटिंग याद रहती है
      a.save();
      expect(a.shareStudying, isFalse);
    });

    test('पूरा रास्ता: न्योता → स्वीकार → दोनों के टाइमर → ख़त्म → दोनों को सार', () async {
      final db = MemoryDocStore(now: () => _now);
      final a = await _user(db, 'u_a', 'aarav_kne');
      final tga = TogetherService.of(a.cloud);
      final b = await _user(db, 'u_b', 'rahul_bpsc');
      final tgb = TogetherService.of(b.cloud);
      _befriend(db, 'u_a', 'aarav_kne', 'u_b', 'rahul_bpsc');
      final fb = (await a.cloud.friends()).single;
      expect(fb.username, 'rahul_bpsc');
      // मित्र न हो तो नहीं
      expect(await tga.start(const FriendRow(uid: 'u_x', username: 'x', status: 'out'), topic: 'x', topicId: 'x', exam: 'sipahi'), 'tg_need_friend');
      expect(await tga.start(fb, topic: 'मौर्य साम्राज्य', topicId: 'history-1-2', exam: 'sipahi'), isNull);
      final gid = tga.session!.gid;
      expect(db.docs['groups/$gid']!['members'], containsAll(['u_a', 'u_b']));
      expect(db.docs['groups/$gid/together/s']!['state'], 'invited');
      expect(db.docs['togetherInv/u_b/list/$gid']!['topic'], 'मौर्य साम्राज्य');
      // फिर से — वही ग्रुप (नया नहीं)
      expect(await tga.start(fb, topic: 'मौर्य साम्राज्य', topicId: 'history-1-2', exam: 'sipahi'), isNull);
      expect(tga.session!.gid, gid);
      expect(db.docs.keys.where((k) => k.startsWith('groups/') && k.split('/').length == 2).length, 1);
      // मित्र: डिब्बे में न्योता + सूचना (अनुमति हो तभी — native तय करता है)
      final notes = <String>[];
      TogetherService.notifier = (t, body) async => notes.add('$t|$body');
      final inv = await tgb.checkInbox();
      expect(inv.single.name, 'aarav_kne');
      expect(notes.single, contains('aarav_kne'));
      await tgb.checkInbox();
      expect(notes, hasLength(1), reason: 'एक न्योते की सूचना एक बार');
      expect(await tgb.accept(inv.single), isNull);
      expect(db.docs['groups/$gid/together/s']!['state'], 'live');
      expect(db.docs['togetherInv/u_b/list/$gid'], isNull);
      // दोनों पढ़ते हैं — status में सत्र के मिनट
      a.tracker.totalSeconds += 25 * 60;
      b.tracker.totalSeconds += 22 * 60;
      expect(tga.myMin, 25);
      await tga.writeStatus();
      await tgb.writeStatus();
      expect(db.docs['friendStatus/u_a']!['tg'], gid);
      expect(db.docs['friendStatus/u_a']!['tgMin'], 25);
      await tga.refreshSession(force: true);
      expect(tga.session!.state, 'live');
      expect(tga.partnerMin(), 22);
      await tgb.refreshSession(force: true);
      expect(tgb.partnerMin(), 25);
      // ख़त्म (A) → A को सार तुरंत; B को अगली जाँच पर
      final sa = await tga.finish();
      expect((sa!.myMin, sa.partnerMin, sa.partnerName), (25, 22, 'rahul_bpsc'));
      await tgb.refreshSession(force: true);
      expect(tgb.summary!.myMin, 22);
      expect(tgb.summary!.partnerMin, 25);
      expect(tgb.active, isFalse);
      TogetherService.notifier = (t, b) async {};
    });

    test('मित्र-पत्रक का कार्ड: लेवल, ज़िला, स्थिति, इस सप्ताह के सिक्के (मुक़ाबला)', () async {
      final db = MemoryDocStore(now: () => _now);
      final a = await _user(db, 'u_a', 'aarav_kne');
      _befriend(db, 'u_a', 'aarav_kne', 'u_b', 'rahul_bpsc');
      db.docs['users/u_b'] = {'username': 'rahul_bpsc', 'level': 4, 'district': 'पूर्णिया', 'exams': ['sipahi'], 'equipped': []};
      db.docs['friendStatus/u_b'] = {'subj': 'इतिहास', 'subjE': 'History', 'studying': true, 'todayMin': 80, 'day': dayKey(_now), 'streak': 6, 'lastActive': _now.subtract(const Duration(minutes: 2))};
      final week = weekKeyIST(_now);
      db.docs['boards/sipahi_$week/entries/u_b'] = {'username': 'rahul_bpsc', 'coins': 940, 'studyMin': 300, 'at': _now};
      db.docs['boards/sipahi_$week/entries/u_a'] = {'username': 'aarav_kne', 'coins': 900, 'studyMin': 300, 'at': _now};
      final c = await TogetherService.of(a.cloud).card((await a.cloud.friends()).single);
      expect((c.level, c.district, c.myWeek, c.theirWeek), (4, 'पूर्णिया', 900, 940));
      expect(c.status!.liveAt(_now), isTrue);
      expect(friendLine(a, c.row, c.status).$2, 'अभी पढ़ रहा है: इतिहास');
      // 3 घंटे पहले, आज नहीं
      final old = FriendStatus(studying: true, todayMin: 30, day: '2026-12-01', lastActive: _now.subtract(const Duration(hours: 3)));
      expect(friendLine(a, c.row, old).$2, 'आख़िरी बार 3 घंटे पहले');
      final today = FriendStatus(studying: false, todayMin: 80, day: dayKey(_now), lastActive: _now.subtract(const Duration(hours: 1)));
      expect(friendLine(a, c.row, today).$2, 'आज 1 घं 20 मि पढ़ा');
    });

    test('रोकें: मित्रता हटे, उसके न्योते न दिखें; रिपोर्ट भी', () async {
      final db = MemoryDocStore(now: () => _now);
      final a = await _user(db, 'u_a', 'aarav_kne');
      _befriend(db, 'u_a', 'aarav_kne', 'u_b', 'rahul_bpsc');
      db.docs['togetherInv/u_a/list/g9'] = {'from': 'u_b', 'name': 'rahul_bpsc', 'topic': 't', 'topicId': 't', 'exam': 'sipahi', 'exp': _now.add(const Duration(hours: 1)), 'at': _now};
      final tg = TogetherService.of(a.cloud);
      expect(await tg.checkInbox(), hasLength(1));
      await tg.block((await a.cloud.friends()).single, report: true);
      expect(db.docs['friends/u_a/list/u_b'], isNull);
      expect(await tg.checkInbox(), isEmpty);
      expect(db.docs.entries.where((e) => e.key.startsWith('reports/')).single.value['kind'], 'friend');
    });
  });

  group('goldens: मित्र-पत्रक और साथ-पढ़ाई (Study Room)', () {
    setUpAll(_fonts);
    for (final lang in ['hi', 'en']) {
      for (final w in [360.0, 320.0]) {
        final tag = '${lang}_${w.toInt()}';
        void phone(WidgetTester t) {
          t.view.physicalSize = Size(w * 3, 800 * 3);
          t.view.devicePixelRatio = 3.0;
          t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
        }

        testWidgets('$tag friend list + sheet', (t) async {
          phone(t);
          late AppState st;
          late MemoryDocStore db;
          await t.runAsync(() async {
            db = MemoryDocStore(now: () => _now);
            st = await _user(db, 'u_a', 'aarav_kne', lang: lang);
          });
          const rows = [
            FriendRow(uid: 'u_b', username: 'rahul_bpsc', status: 'ok'),
            FriendRow(uid: 'u_c', username: 'neha_2026', status: 'ok'),
            FriendRow(uid: 'u_d', username: 'priya_sipahi', status: 'ok'),
            FriendRow(uid: 'u_e', username: 'rohit_x', status: 'in'),
          ];
          final stat = {
            'u_b': FriendStatus(subj: 'इतिहास', subjEn: 'History', studying: true, todayMin: 80, day: dayKey(_now), streak: 6, lastActive: _now.subtract(const Duration(minutes: 2))),
            'u_c': FriendStatus(studying: false, todayMin: 45, day: dayKey(_now), lastActive: _now.subtract(const Duration(hours: 1))),
            'u_d': FriendStatus(studying: false, todayMin: 20, day: '2026-12-01', lastActive: _now.subtract(const Duration(hours: 3))),
          };
          await t.pumpWidget(_app(st, FriendsScreen(initial: rows, initialStatus: stat)));
          await t.pump(const Duration(milliseconds: 300));
          expect(find.byKey(const ValueKey('fr_together_u_b')), findsOneWidget);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v32/${tag}_friends_list.png'));
          final data = PersonData(
            profile: PublicProfile(uid: 'u_b', username: 'rahul_bpsc', district: lang == 'hi' ? 'पूर्णिया' : 'Purnia', state: 'BR', exams: const ['sipahi'], level: 4, earned: 2140, streak: 6, badges: const ['first_step', 'hours_10', 'streak_3', 'streak_7']),
            friend: rows[0],
            status: stat['u_b'],
            weekCoins: 940,
            myWeekCoins: 900,
          );
          showPersonSheet(navigatorKey.currentContext!, uid: 'u_b', friend: rows[0], data: data);
          for (var i = 0; i < 6; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          await t.ensureVisible(find.byKey(const ValueKey('fs_vs')));
          await t.pump();
          await t.tap(find.byKey(const ValueKey('fs_vs')));
          await t.pump(const Duration(milliseconds: 200));
          expect(find.textContaining('rahul_bpsc'), findsWidgets);
          expect(find.text(st.s.f('fs_vs_behind', {'u': 'rahul_bpsc', 'n': 40})), findsOneWidget);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v32/${tag}_friend_sheet.png'));
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 2));
        });

        testWidgets('$tag together in Study Room', (t) async {
          phone(t);
          late AppState st;
          late MemoryDocStore db;
          await t.runAsync(() async {
            db = MemoryDocStore(now: () => _now);
            st = await _user(db, 'u_a', 'aarav_kne', lang: lang);
            _befriend(db, 'u_a', 'aarav_kne', 'u_b', 'rahul_bpsc');
            db.docs['groups/g1'] = {'name': 'साथ', 'host': 'u_a', 'exam': 'sipahi', 'members': ['u_a', 'u_b'], 'topic': '', 'code': 'ABC234', 'createdAt': _now};
            db.docs['groups/g1/together/s'] = {'host': 'u_a', 'guest': 'u_b', 'topic': 'मौर्य साम्राज्य', 'topicId': 'history-1-2', 'exam': 'sipahi', 'state': 'live', 'at': _now};
            db.docs['friendStatus/u_b'] = {'subj': 'इतिहास', 'subjE': 'History', 'studying': true, 'todayMin': 50, 'day': dayKey(_now), 'tg': 'g1', 'tgMin': 22, 'lastActive': _now};
            st.store.write(TogetherService.keyFor('u_a'), {
              'cur': TogetherSession(gid: 'g1', partner: 'u_b', partnerName: 'rahul_bpsc', topic: lang == 'hi' ? 'मौर्य साम्राज्य' : 'Maurya Empire', topicId: 'history-1-2', exam: 'sipahi',
                      host: true, startMs: _now.millisecondsSinceEpoch, startStudySec: 0, state: 'live')
                  .toJson(),
            });
            st.tracker.totalSeconds = 25 * 60;
            st.room.start(50 * 60);
            await TogetherService.of(st.cloud).refreshSession(force: true);
          });
          await t.pumpWidget(_app(st, const Scaffold(body: SafeArea(child: RoomTab()))));
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          for (var i = 0; i < 6; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          expect(find.byKey(const ValueKey('tg_card')), findsOneWidget);
          final line = t.widget<Text>(find.byKey(const ValueKey('tg_line'))).data!;
          expect(line, contains('25'));
          expect(line, contains('22'));
    
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v32/${tag}_together_room.png'));
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 2));
        });
      }
    }
  });
}
