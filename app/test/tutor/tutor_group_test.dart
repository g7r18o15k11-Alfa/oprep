// शिक्षक का ग्रुप: ग्रुप बनाना → कोड → जुड़ना → काम → नतीजा, दोनों ओर के पन्ने; चित्र: SHOTS=1 हो तो build/tutor_shots/ में
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/premium.dart' show proAccount;
import 'package:oprep/screens/community.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/tutor/tutor_chat.dart';
import 'package:oprep/tutor/tutor_group.dart';
import 'package:oprep/tutor/tutor_home.dart';
import 'package:oprep/tutor/tutor_service.dart';
import 'package:oprep/tutor/tutor_student.dart';
import 'package:oprep/tutor/tutor_text.dart';
import 'package:oprep/widgets/chat_view.dart' show ChatViewState, ChatView;
import 'package:oprep/widgets/shot_share.dart' show ShotFrame;
import 'package:oprep_style/plain.dart' show Duo;

import '../comm/comm_support.dart';

final shots = Platform.environment['SHOTS'] != null;

Future<void> snap(WidgetTester t, String name) async {
  await settle(t);
  if (!shots) return;
  await t.runAsync(() async {
    final b = t.renderObject(find.byType(MaterialApp).first);
    RenderObject? r = b;
    while (r != null && r is! RenderRepaintBoundary) {
      r = r.parent;
    }
    final img = r == null ? null : await (r as RenderRepaintBoundary).toImage(pixelRatio: 2);
    final d = await img?.toByteData(format: ui.ImageByteFormat.png);
    if (d == null) return;
    File('build/tutor_shots/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(d.buffer.asUint8List());
  });
}

Widget host(AppState st, Widget w) => RepaintBoundary(key: UniqueKey(), child: app(st, w));

/// नया पन्ना नए सिरे से (पिछला रास्ता न बचे)
Future<void> open(WidgetTester t, Widget w) async {
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(w);
}

Future<void> io(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 60));
  }
}

const names = ['अंजलि कुमारी', 'रोहित यादव', 'मो. आसिफ़', 'प्रिया सिंह', 'सूरज पासवान', 'नेहा भारती', 'विकास मंडल', 'काजल राय'];

void plan(DateTime now, {int days = 3, int cap = 10}) => commDb.docs['tutors/${proAccount('u_me')}'] = {'cap': cap, 'kids': 12, 'until': now.add(Duration(days: days))};

/// शिक्षक का भरा ग्रुप: 8 बच्चे, 3 काम
Future<Batch> full(WidgetTester t, AppState st) async {
  plan(st.now, days: 24);
  late Batch b;
  await t.runAsync(() async {
    final m = await st.repo.manifest('sipahi');
    final tp = [for (final x in m.subjects.expand((s) => s.topics)) if (x.q >= 20) x].take(3).toList();
    commDb.docs['tutorSeats/${proAccount('u_me')}'] = {'n': 8, 'ever': [for (var i = 0; i < 8; i++) 'k$i'], 'last': ['b1', 'k7']};
    commDb.docs['batches/b1'] = {'owner': 'u_me', 'tname': 'राजेश सर', 'name': 'सुबह का बैच', 'exam': 'sipahi', 'code': 'K7Q2ZP', 'open': true, 'ban': <String>[]};
    commDb.docs['batchCodes/K7Q2ZP'] = {'bid': 'b1', 'owner': 'u_me', 'tname': 'राजेश सर', 'name': 'सुबह का बैच', 'exam': 'sipahi'};
    final picks = <String, List<String>>{};
    for (final (i, x) in tp.indexed) {
      final id = 't$i';
      commDb.docs['batches/b1/tasks/$id'] = {'kind': 'mcq', 'title': '${x.chapter.subject.hi} · ${x.hi}', 'exam': 'sipahi', 'ref': x.id, 'n': 20, 'due': st.now.add(Duration(days: i - 1, hours: 13)), 'at': st.now.subtract(Duration(days: 2 - i))};
      picks[id] = [for (final q in pickForTask(id, await st.repo.topicQuestions('sipahi', x), 20)) q.id];
    }
    for (final (i, n) in names.indexed) {
      commDb.docs['batches/b1/members/k$i'] = {
        'name': n,
        'r': {
          for (final (j, id) in ['t0', 't1', 't2'].indexed)
            if (!(id == 't2' && i > 4) && !(id == 't1' && i == 7))
              id: {'s': 19 - i * 2 - j, 'n': 20, 'sec': 540 + i * 40, 'w': picks[id]!.take(1 + i * 2 + j).toList(), 'at': st.now.subtract(const Duration(hours: 3))},
        },
      };
    }
    await TutorService.of(st.cloud).load();
    b = TutorService.of(st.cloud).mine.single;
  });
  return b;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('oprep/device'), (c) async => c.method == 'simCountry' ? 'in' : true);
    await commFonts();
  });

  tearDown(() => Duo.light = Duo.simple = false);

  Future<void> done(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  }

  test('हर शब्द दोनों भाषाओं में; हर key मौजूद; दाम कहीं नहीं', () {
    final keys = {for (final e in TutorText.all) e.$1};
    for (final (k, hi, en) in TutorText.all) {
      expect(hi.trim().isNotEmpty && en.trim().isNotEmpty, isTrue, reason: k);
      expect(RegExp(r'\{\w+\}').allMatches(hi).map((m) => m[0]).toSet(), RegExp(r'\{\w+\}').allMatches(en).map((m) => m[0]).toSet(), reason: k);
      expect('$hi$en'.contains('₹'), isFalse);
    }
    for (final f in Directory('lib/tutor').listSync().whereType<File>().where((f) => f.path.contains('tutor_'))) {
      for (final m in RegExp(r"\bt\.t\('([a-z0-9_]+)'").allMatches(f.readAsStringSync())) {
        expect(keys, contains(m[1]), reason: f.path);
      }
    }
  });

  testWidgets('पट्टी: स्विच बंद हो तो कुछ नहीं, चालू हो तो एक पट्टी', (t) async {
    commPhone(t);
    final st = await make(t);
    await open(t, host(st, const Scaffold(body: CommunityTab(phase: .3, squad: []))));
    await settle(t);
    expect(find.byKey(const ValueKey('cm_tutor')), tutorOn ? findsOneWidget : findsNothing);
    await snap(t, '00_community');
    await open(t, host(st, const Scaffold(body: TutorDoor(on: true))));
    await t.tap(find.byKey(const ValueKey('cm_tutor')));
    await io(t);
    expect(find.byType(TutorHome), findsOneWidget);
    // अनुमति नहीं: ग्रुप बनाने का बटन नहीं, जुड़ने का है
    expect(find.byKey(const ValueKey('tu_new')), findsNothing);
    expect(find.byKey(const ValueKey('tu_join')), findsOneWidget);
    // Play वाले रूप में भुगतान का रास्ता नहीं
    expect(find.byKey(const ValueKey('tu_ask')), findsNothing);
    await snap(t, '01_home_student');
    await done(t);
  });

  testWidgets('शिक्षक: ग्रुप बनाना, कोड, काम देना', (t) async {
    commPhone(t);
    final st = await make(t);
    plan(st.now);
    await open(t, host(st, const TutorHome(phase: .3)));
    await io(t);
    await t.tap(find.byKey(const ValueKey('tu_new')));
    await settle(t);
    await t.enterText(find.byKey(const ValueKey('tu_name')), 'सुबह का बैच');
    await t.enterText(find.byKey(const ValueKey('tu_tname')), 'OPrep सर');
    await t.ensureVisible(find.byKey(const ValueKey('tu_make')));
    await t.tap(find.byKey(const ValueKey('tu_make')));
    await io(t);
    expect(TutorService.of(st.cloud).mine, isEmpty, reason: 'ब्रांड का नाम नहीं');
    await t.enterText(find.byKey(const ValueKey('tu_tname')), 'राजेश सर');
    await t.pump(const Duration(seconds: 5));
    await t.tap(find.byKey(const ValueKey('tu_exam')));
    await settle(t);
    await t.tap(find.text(st.examName('daroga')));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('tu_exam')));
    await settle(t);
    await t.tap(find.text(st.examName('sipahi')).last);
    await settle(t);
    await snap(t, '02_new_group');
    await t.tap(find.byKey(const ValueKey('tu_make')));
    await io(t);
    final b = TutorService.of(st.cloud).mine.single;
    expect(find.byType(InviteScreen), findsOneWidget);
    expect(find.text(b.code), findsOneWidget);
    expect(commDb.docs['batchCodes/${b.code}'], {'bid': b.id, 'owner': 'u_me', 'name': 'सुबह का बैच', 'tname': 'राजेश सर', 'exam': 'sipahi'});
    await snap(t, '03_invite');

    await open(t, host(st, BatchScreen(b: b, phase: .3)));
    await io(t);
    await t.tap(find.byKey(const ValueKey('tu_give')));
    await io(t);
    await t.tap(find.byKey(const ValueKey('tu_topic')));
    await settle(t);
    await snap(t, '04b_topics');
    await t.tap(find.descendant(of: find.byType(ListView).last, matching: find.byWidgetPredicate((w) => w.runtimeType.toString() == 'GameStrip')).first);
    await io(t);
    await snap(t, '04_assign');
    await t.tap(find.byKey(const ValueKey('tu_assign')));
    await io(t);
    final task = commDb.docs.entries.singleWhere((e) => e.key.startsWith('batches/${b.id}/tasks/')).value;
    expect(task.keys.toSet(), {'kind', 'title', 'exam', 'ref', 'n', 'due', 'at'});
    expect((task['due'] as DateTime).isAfter(commDb.docs['tutors/${proAccount('u_me')}']!['until'] as DateTime), isFalse);
    await done(t);
  });

  testWidgets('शिक्षक: ग्रुप, नतीजा, एक बच्चा, रिपोर्ट की तस्वीर', (t) async {
    commPhone(t);
    final st = await make(t);
    final b = await full(t, st);
    await open(t, host(st, const TutorHome(phase: .3)));
    await io(t);
    await snap(t, '05_home_teacher');
    await t.tap(find.byKey(const ValueKey('tu_b_b1')));
    await io(t);
    await snap(t, '06_group_work');
    await t.tap(find.byKey(const ValueKey('tu_tab_kids')));
    await snap(t, '07_group_kids');
    await t.tap(find.byKey(const ValueKey('tu_door')));
    await io(t);
    expect(commDb.docs['batches/b1']!['open'], isFalse);
    await t.tap(find.byKey(const ValueKey('tu_tab_work')));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('tu_t_t2')));
    await io(t);
    await snap(t, '08_result');
    await t.drag(find.byType(Scrollable).last, const Offset(0, -900));
    await snap(t, '08b_result_bottom');
    final v = (await t.runAsync(() => TutorService.of(st.cloud).view(b)))!;
    await open(t, host(st, KidScreen(v: v, k: v.kids.firstWhere((k) => k.uid == 'k4'), phase: .3)));
    await io(t);
    expect(find.byKey(const ValueKey('tu_weak')), findsOneWidget);
    await snap(t, '09_kid');

    final dir = Directory.systemTemp.createTempSync();
    ShotFrame.tempDir = () async => dir;
    await open(t, host(st, ReportScreen(b: b, title: v.tasks.first.title, rows: [for (var i = 0; i < 30; i++) ('छात्र ${i + 1}', 90 - i * 2, null)], phase: .3)));
    await io(t);
    await snap(t, '10_report');
    await t.runAsync(() => t.state<ReportScreenState>(find.byType(ReportScreen)).share());
    final p = t.state<ReportScreenState>(find.byType(ReportScreen)).lastPath;
    expect(p, isNotNull);
    await t.runAsync(() async {
      final img = await decodeImageFromList(File(p!).readAsBytesSync());
      expect(img.height, greaterThan(30 * 44 * 2), reason: 'सारे 30 नाम तस्वीर में');
      if (shots) File(p).copySync('build/tutor_shots/10b_report_file.png');
    });
    await done(t);
  });

  testWidgets('पैक ख़त्म: काम देना बंद, रिपोर्ट रुकी, साफ़ लिखा कि कुछ मिटा नहीं', (t) async {
    commPhone(t);
    final st = await make(t);
    final b = await full(t, st);
    plan(st.now, days: -1);
    commDb.failCode = 'permission-denied';
    commDb.failPaths.add('batches/b1/members');
    await open(t, host(st, const TutorHome(phase: .3)));
    await io(t);
    expect(find.byKey(const ValueKey('tu_new')), findsNothing);
    await snap(t, '11_expired_home');
    await open(t, host(st, BatchScreen(b: b, phase: .3)));
    await io(t);
    expect(find.byKey(const ValueKey('tu_give')), findsNothing);
    expect(find.text(TutorText.of(st).t('plan_end')), findsOneWidget);
    await done(t);
  });

  testWidgets('छात्र: कोड, हाँ, काम, नतीजा एक बार; बिना नेट रुका नतीजा बाद में', (t) async {
    commPhone(t);
    final st = await make(t);
    await full(t, st);
    commDb.docs.remove('tutors/${proAccount('u_me')}');
    for (final d in ['batches/b1', 'batchCodes/K7Q2ZP']) {
      commDb.docs[d]!['owner'] = 'teach';
    }
    commDb.docs['tutorSeats/${proAccount('teach')}'] = commDb.docs.remove('tutorSeats/${proAccount('u_me')}')!;
    await open(t, host(st, const TutorHome(phase: .3)));
    await io(t);
    await t.tap(find.byKey(const ValueKey('tu_join')));
    await settle(t);
    await t.enterText(find.byKey(const ValueKey('comm_field_0')), 'k7q2zp');
    await t.tap(find.byKey(const ValueKey('comm_input_ok')));
    await io(t);
    expect(commDb.docs['batches/b1/members/u_me'], isNull, reason: 'हाँ से पहले नहीं जुड़ता');
    final sv = TutorService.of(st.cloud), b1 = Batch(id: 'b1', owner: 'teach', tname: 'x', name: 'x', exam: 'sipahi', code: 'K7Q2ZP');
    for (final bad in ['सर 9876543210', '९८७६५ ४३२१०', '9876 543 210', 'wa.me/x']) {
      expect(await sv.join(b1, bad), 'e_contact', reason: bad);
      expect(await sv.create(bad, 'राजेश सर', 'sipahi'), 'e_contact', reason: bad);
      expect(await sv.create('शाम का बैच', bad, 'sipahi'), 'e_contact', reason: bad);
    }
    for (final ok in ['शाम का बैच', 'SSC GD 2025-26', 'Batch A (6:30 - 7:30)', 'BPSC 71वीं 2026', 'अमित कु. सिंह']) {
      expect(await sv.create(ok, ok, 'sipahi'), 'e_plan', reason: ok);
    }
    await snap(t, '12_join_consent');
    await t.ensureVisible(find.byKey(const ValueKey('tu_yes')));
    await t.tap(find.byKey(const ValueKey('tu_yes')));
    await io(t);
    expect(commDb.docs['batches/b1/members/u_me'], isNull, reason: 'सर्वर पर PRO नहीं');
    expect(find.text(TutorText.of(st).t('e_pro')), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    commDb.docs['proUsers/${proAccount('u_me')}'] = {'until': st.now.add(const Duration(days: 20))};
    await t.tap(find.byKey(const ValueKey('tu_yes')));
    await io(t);
    expect(commDb.docs['batches/b1/members/u_me']!['ok'], isTrue);
    expect(commDb.docs['tutorSeats/${proAccount('teach')}']!['n'], 9);
    expect(commDb.docs['tutorSeats/${proAccount('teach')}']!['last'], ['b1', 'u_me']);
    expect(find.byType(MyBatchScreen), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await snap(t, '13_student_work');

    await t.tap(find.byKey(const ValueKey('tu_start_t2')));
    await io(t);
    final s = t.state<TestScreenState>(find.byType(TestScreen));
    expect(s.spec.examMode, isTrue);
    expect(s.qs.length, 20);
    for (var i = 0; i < 12; i++) {
      s.answers[i] = i < 9 ? s.qs[i].answer : (s.qs[i].answer + 1) % 4;
    }
    await snap(t, '14_student_test');
    // बिना नेट जमा
    commDb.failCode = 'unavailable';
    s.submit();
    await io(t);
    expect((commDb.docs['batches/b1/members/u_me']!['r'] as Map), isEmpty);
    expect(TutorService.of(st.cloud).waiting('b1'), isTrue);
    commDb.failCode = null;
    await t.runAsync(() => TutorService.of(st.cloud).load());
    final r = (commDb.docs['batches/b1/members/u_me']!['r'] as Map)['t2'] as Map;
    expect(r.keys.toSet(), {'s', 'n', 'sec', 'w', 'at'});
    expect((r['s'], r['n'], (r['w'] as List).length), (9, 20, 11));
    expect(commDb.docs['batches/b1/members/u_me']!['last'], 't2');
    expect(TutorService.of(st.cloud).waiting('b1'), isFalse);
    final b = TutorService.of(st.cloud).joined.single;
    await open(t, host(st, MyBatchScreen(b: b, phase: .3)));
    await io(t);
    expect(find.byKey(const ValueKey('tu_start_t2')), findsNothing, reason: 'एक काम एक ही बार');
    await snap(t, '15_student_done');
    await t.runAsync(() => TutorService.of(st.cloud).leave(b));
    expect(commDb.docs['batches/b1/members/u_me'], isNull);
    expect(commDb.docs['tutorSeats/${proAccount('teach')}']!['n'], 8);
    await done(t);
  });

  testWidgets('चैट: शिक्षक और छात्र लिखें, नंबर छिपे, "केवल शिक्षक" और पैक ख़त्म पर लिखने का खाना बंद', (t) async {
    commPhone(t);
    final st = await make(t);
    final b = await full(t, st);
    for (final (i, m) in [('k0', 'सर, वैदिक काल के प्रश्न कल तक कर दूँगी।'), ('u_me', 'ठीक है। पहले नोट्स पढ़ लीजिए।'), ('k1', 'जी सर, मैंने कर लिया।')].indexed) {
      commDb.docs['batches/b1/messages/m$i'] = {'uid': m.$1, 'name': m.$1 == 'u_me' ? 'राजेश सर' : names[int.parse(m.$1.substring(1))], 'text': m.$2, 'at': st.now.subtract(Duration(minutes: 30 - i * 5))};
    }
    await open(t, host(st, BatchScreen(b: b, phase: .3)));
    await io(t);
    await t.tap(find.byKey(const ValueKey('tu_chat')));
    await io(t);
    expect(find.byType(TutorChatScreen), findsOneWidget);
    for (final x in [find.text(st.s.t('ok')), find.text('ठीक है'), find.text('समझ गया')]) {
      if (x.evaluate().isNotEmpty) await t.tap(x.first);
    }
    await settle(t);
    final v = t.state<ChatViewState>(find.byType(ChatView));
    expect(v.widget.room.canWrite('u_me'), isTrue);
    await t.runAsync(() => st.cloud.sendTo(v.widget.room, 'कल शाम 6 बजे टेस्ट होगा, 9876543210'));
    await io(t);
    final m = commDb.docs.entries.where((e) => e.key.startsWith('batches/b1/messages/') && !e.key.endsWith('/m0') && !e.key.endsWith('/m1') && !e.key.endsWith('/m2')).single.value;
    expect((m['name'], m['uid'], '${m['text']}'.contains('9876543210')), ('राजेश सर', 'u_me', false));
    expect(commDb.docs['batches/b1/clock/u_me'], isNotNull);
    await snap(t, '16_chat_teacher');

    await open(t, host(st, BatchScreen(b: b, phase: .3, kidsTab: true)));
    await io(t);
    await t.tap(find.byKey(const ValueKey('tu_say')));
    await io(t);
    expect(commDb.docs['batches/b1']!['say'], 'owner');
    // छात्र की ओर से वही ग्रुप
    final kid = Batch(id: 'b1', owner: 'teach', tname: 'राजेश सर', name: 'सुबह का बैच', exam: 'sipahi', code: 'K7Q2ZP', say: 'owner');
    await open(t, host(st, TutorChatScreen(b: kid, myName: 'आरव कुमार', phase: .3)));
    await io(t);
    expect(find.byKey(const ValueKey('chat_locked')), findsOneWidget);
    await snap(t, '17_chat_owner_only');
    // शिक्षक का पैक ख़त्म: पुरानी चैट दिखे, लिखना बंद
    plan(st.now, days: -1);
    await t.runAsync(() => TutorService.of(st.cloud).load());
    await open(t, host(st, TutorChatScreen(b: b, myName: 'राजेश सर', phase: .3)));
    await io(t);
    expect(find.byKey(const ValueKey('chat_locked')), findsOneWidget);
    await done(t);
  });

  testWidgets('सबको वही प्रश्न: बैंक में कुछ प्रश्न जुड़ें तो भी सेट लगभग वही', (t) async {
    final st = await make(t);
    await t.runAsync(() async {
      final m = await st.repo.manifest('sipahi');
      final x = m.subjects.expand((s) => s.topics).firstWhere((x) => x.q >= 60);
      final qs = await st.repo.topicQuestions('sipahi', x);
      final a = pickForTask('t1', qs, 20).map((q) => q.id).toList();
      expect(pickForTask('t1', qs.reversed.toList(), 20).map((q) => q.id), a);
      expect(pickForTask('t2', qs, 20).map((q) => q.id).toList(), isNot(a));
      expect(pickForTask('t1', qs.skip(5).toList(), 20).where((q) => a.contains(q.id)).length, greaterThanOrEqualTo(15));
    });
    await done(t);
  });

  testWidgets('खाता मिटाना: पैक ख़त्म शिक्षक और छात्र, दोनों का कुछ न बचे', (t) async {
    final st = await make(t);
    await full(t, st);
    commDb.docs['batches/z'] = {'owner': 'teach', 'code': 'AAAAAA'};
    commDb.docs['batches/z/members/u_me'] = {'name': 'x', 'r': <String, Object>{}};
    commDb.docs['tutorSeats/${proAccount('teach')}'] = {'n': 1, 'ever': ['u_me'], 'last': ['z', 'u_me']};
    commDb.docs['users/u_me/private/meta'] = {'batches': ['z'], 'tutorChats': ['z', 'left']};
    commDb.docs['batches/b1/messages/m'] = {'uid': 'k1', 'name': 'रोहित', 'text': 'x', 'at': st.now};
    commDb.docs['batches/left/messages/m'] = {'uid': 'u_me', 'name': 'आरव', 'text': 'x', 'at': st.now};
    await t.runAsync(() => TutorService.deleteMine(_NoList(commDb), 'u_me'));
    expect(commDb.docs.keys.where((k) => k.startsWith('batches/b1') || k.startsWith('batchCodes') || k == 'batches/z/members/u_me'), isEmpty);
    expect(commDb.docs['tutorSeats/${proAccount('teach')}']!['n'], 0);
    expect(commDb.docs['batches/left/messages/m']!['uid'], 'deleted');
    expect(commDb.docs['batches/left/messages/m']!['name'], '');
    await done(t);
  });

  testWidgets('तीनों थीम, English और छोटा फ़ोन: कुछ नहीं कटता', (t) async {
    for (final look in ['light', 'white', 'dark']) {
      for (final lang in ['hi', 'en']) {
        commPhone(t, w: 320, h: 600);
        final st = await make(t, lang: lang);
        Duo.light = look != 'dark';
        Duo.simple = look == 'white';
        final b = await full(t, st);
        final v = (await t.runAsync(() => TutorService.of(st.cloud).view(b)))!;
        for (final (n, w) in <(String, Widget)>[
          ('home', const TutorHome(phase: .3)),
          ('group', BatchScreen(b: b, phase: .3)),
          ('kids', BatchScreen(b: b, phase: .3, kidsTab: true)),
          ('assign', AssignScreen(b: b, topic: st.repo.manifestIfLoaded('sipahi')!.topicById[v.tasks.first.ref], phase: .3)),
          ('result', TaskResultScreen(v: v, w: v.tasks.first, phase: .3)),
          ('kid', KidScreen(v: v, k: v.kids[2], phase: .3)),
          ('invite', InviteScreen(b: b, phase: .3)),
          ('mine', MyBatchScreen(b: b, phase: .3)),
          ('chat', TutorChatScreen(b: b, myName: 'राजेश सर', phase: .3)),
        ]) {
          await open(t, host(st, w));
          await io(t);
          expect(t.takeException(), isNull, reason: '$look $lang $n');
          await snap(t, 'x_${look}_${lang}_$n');
          await t.pumpWidget(const SizedBox());
        }
      }
    }
    await done(t);
  });
}

/// नियम जैसा: पैक ख़त्म शिक्षक सदस्य-सूची नहीं पढ़ सकता
class _NoList implements DocStore {
  _NoList(this.d);
  final DocStore d;
  @override
  Future<List<Doc>> query(Q q) async => q.collection.endsWith('/members') ? throw const CloudError('permission-denied') : await d.query(q);
  @override
  Future<Map<String, dynamic>?> get(String path) => d.get(path);
  @override
  Future<void> commit(List<WriteOp> ops) => d.commit(ops);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
