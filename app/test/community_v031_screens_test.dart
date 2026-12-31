// v0.3.1 समुदाय के screenshots (golden), हिंदी और English: समुदाय टैब (नया क्रम), Coin Loot (घर/बनाना/लॉबी/खेल/नतीजा),
// सवाल-जवाब (सूची/पूछना/सवाल+जवाब)। चलाएँ: flutter test --update-goldens test/community_v031_screens_test.dart
import 'dart:io';
import 'support/test_fonts.dart';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/coinloot_logic.dart';
import 'package:oprep/cloud/coinloot_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/qa_service.dart';
import 'package:oprep/cloud/sync_logic.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/engine/progress.dart';
import 'package:oprep/screens/coinloot.dart';
import 'package:oprep/screens/community.dart';
import 'package:oprep/screens/qa.dart';
import 'package:oprep/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  final mukta = FontLoader('Mukta')
    ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf'));
  await mukta.load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
}

final testNow = DateTime(2026, 12, 2, 10);

void _phone(WidgetTester t) {
  // SHOT_360=1: ठीक 360×800 (2x) — निदेशक के लिए चित्र; वरना 393×852 (3x)
  final s360 = Platform.environment['SHOT_360'] == '1';
  t.view.physicalSize = s360 ? const Size(720, 1600) : const Size(1179, 2556);
  t.view.devicePixelRatio = s360 ? 2.0 : 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Widget app(AppState st, Widget home) => AppScope(
      notifier: st,
      child: Builder(builder: (context) {
        AppScope.of(context);
        return MaterialApp(theme: buildTheme(), debugShowCheckedModeBanner: false, navigatorKey: navigatorKey, home: home);
      }),
    );

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> shot(WidgetTester t, String name) async {
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/$name.png'));
}

Future<void> teardown(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 2));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });

  for (final lang in ['hi', 'en']) {
    String n(int i, String s) => '${lang}_${i.toString().padLeft(2, '0')}_$s';

    /// login किया छात्र (aarav_kne) + कुछ लीडरबोर्ड; [eligible] = 60%+ सही, 120 प्रश्न
    Future<(AppState, MemoryDocStore)> make(WidgetTester t, {bool eligible = true}) async {
      late AppState st;
      late MemoryDocStore db;
      await t.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        final clock = Clock(testNow);
        db = MemoryDocStore(now: clock.now);
        st = await AppState.create(
          repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400),
          clock: clock,
          cloud: CloudService(store: db, auth: MemoryAuth(nextUid: 'u_me', nextEmail: 'aarav.k@gmail.com')),
        );
        st.lang = lang;
        st.onboarded = true;
        st.profile = Profile()
          ..name = lang == 'hi' ? 'आरव कुमार' : 'Aarav Kumar'
          ..dob = '2005-06-15'
          ..gender = 'M'
          ..domicile = 'BR'
          ..exams = ['sipahi', 'daroga']
          ..createdAt = '2026-11-28';
        st.currentExam = 'sipahi';
        for (final e in ['sipahi', 'daroga']) {
          await st.repo.manifest(e);
        }
        for (var i = 0; i < (eligible ? 140 : 30); i++) {
          st.progress.qa['q$i'] = QStat(1, i % 10 < 7 ? 1 : 0, i % 10 < 7);
        }
        st.coins.earn('study5', 1400, popup: false);
        st.coins.earn('quiz', 380, popup: false);
        await st.cloud.signIn();
        await st.cloud.createAccount('aarav_kne', district: lang == 'hi' ? 'किशनगंज' : 'Kishanganj');
        final week = weekKeyIST(st.now);
        const names = ['priya_sipahi', 'rohit_bpsc', 'neha_2026'];
        for (var i = 0; i < names.length; i++) {
          db.docs['boards/sipahi_$week/entries/x$i'] = {'username': names[i], 'level': 5 - i, 'coins': 2400 - i * 230, 'studyMin': 600, 'at': st.now};
        }
        db.docs['boards/sipahi_$week/entries/u_me'] = {'username': 'aarav_kne', 'level': 3, 'coins': 1100, 'studyMin': 420, 'at': st.now};
        for (var i = 0; i < 17; i++) {
          db.docs['presence/p$i'] = {'lastActive': st.now.subtract(Duration(seconds: 20 + i * 5)), 'studying': true, 'exam': 'sipahi'};
        }
      });
      return (st, db);
    }

    testWidgets('$lang community tab — new order', (t) async {
      _phone(t);
      final (st, _) = await make(t);
      await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: CommunityTab()))));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      // v0.3.6 क्रम: छोटा लीडरबोर्ड → दोस्त → दोस्तों के साथ खेलें → ग्रुप → Coin Loot → सवाल-जवाब (Telegram मेनू में)
      final ys = [for (final k in ['cm_friends', 'cm_challenges', 'cm_groups', 'cm_loot', 'cm_qa']) t.getTopLeft(find.byKey(ValueKey(k))).dy];
      expect(ys, [...ys]..sort());
      // नियॉन स्क्वॉड (20 दिसं): पट्टी पर केवल छोटा शीर्षक; आख़िर में "दोस्त को ALFA में बुलाओ"
      expect(find.text(st.s.t('cx_loot')), findsOneWidget);
      expect(t.getTopLeft(find.byKey(const ValueKey('cm_invite'))).dy, ys.last);
      // 25 दिसं: एक पंक्ति में दो बटन — तीन पंक्तियाँ, सब बराबर चौड़े, छहों पहली स्क्रीन में
      expect(ys.toSet(), hasLength(3));
      final rs = [for (final k in ['cm_friends', 'cm_challenges', 'cm_groups', 'cm_loot', 'cm_qa', 'cm_invite']) t.getRect(find.byKey(ValueKey(k)))];
      expect(rs.map((r) => r.width).toSet(), hasLength(1));
      expect(rs.last.bottom, lessThan(640));
      expect(rs[1].right, t.getRect(find.byKey(const ValueKey('lb_card'))).right, reason: 'दायाँ किनारा ऊपर के डिब्बे की सीध में');
      expect(find.byIcon(Icons.casino_rounded), findsNothing);
      await shot(t, n(60, 'community'));
      await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await settle(t);
      expect(find.byKey(const ValueKey('cm_telegram')), findsNothing);
      await shot(t, n(60, 'community_2'));
      expect(t.takeException(), isNull);
      await teardown(t);
    });

    // ---------------------------------------------------------------- Coin Loot
    testWidgets('$lang coin loot home + create', (t) async {
      _phone(t);
      final (st, _) = await make(t);
      final svc = CoinLootService.of(st.cloud)..autoDrive = false;
      st.store.write(CoinLootService.localKey, {
        'hist': [
          {'rid': 'h1', 'at': st.now.millisecondsSinceEpoch, 'mode': 'fff', 'entry': 40, 'got': 58, 'net': 18, 'why': 'end'},
          {'rid': 'h2', 'at': st.now.millisecondsSinceEpoch, 'mode': 'qa', 'entry': 20, 'got': 12, 'net': -8, 'why': 'end'},
        ],
      });
      expect(svc.history().length, 2);
      await t.pumpWidget(app(st, const CoinLootScreen()));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await shot(t, n(61, 'loot_home'));
      await t.pumpWidget(app(st, const CreateLootScreen()));
      await settle(t);
      await shot(t, n(62, 'loot_create'));
      await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await shot(t, n(62, 'loot_create_2'));
      expect(t.takeException(), isNull);
      await teardown(t);
    });

    /// कमरा: host = मैं (A), सामने @priya_sipahi (B)
    Future<(AppState, MemoryDocStore, CoinLootService, String)> room(WidgetTester t, {LootMode mode = LootMode.qa, int nq = 10, bool live = true}) async {
      final (st, db) = await make(t);
      final svc = CoinLootService.of(st.cloud)..autoDrive = false;
      svc.rnd = Random(11);
      late String rid;
      await t.runAsync(() async {
        await svc.create(mode: mode, size: 2, entry: 40, nq: nq, subj: 'polity', sname: lang == 'hi' ? 'राजव्यवस्था' : 'Polity');
        rid = svc.rid!;
        final r = db.docs['loot/$rid']!;
        db.docs['loot/$rid'] = {...r, 'code': 'K7Q2ZP', 'players': ['u_me', 'u_b'], 'pot': 80};
        db.docs['loot/$rid/lootP/u_b'] = {'name': 'priya_sipahi', 'team': 'B', 'paid': 40, 'ready': true, 'seen': st.now, 'exp': r['exp']};
        await svc.close();
        await st.repo.subjectQuestions('sipahi', st.repo.manifestIfLoaded('sipahi')!.subject('polity')!);
      });
      return (st, db, svc, rid);
    }

    testWidgets('$lang coin loot lobby', (t) async {
      _phone(t);
      final (st, db, svc, rid) = await room(t);
      await t.pumpWidget(app(st, LootRoomScreen(rid: rid)));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await settle(t);
      expect(find.text('K7Q2ZP'), findsOneWidget);
      // v0.3.7: आते ही तैयार (host भी) — दोनों मौजूद, कोई भी चालू कर सकता है
      expect(svc.canStart, isTrue);
      await shot(t, n(63, 'loot_lobby'));
      expect(t.takeException(), isNull);
      await teardown(t);
    });

    testWidgets('$lang coin loot game — my turn cards, answer, reveal', (t) async {
      _phone(t);
      final (st, db, svc, rid) = await room(t);
      final exp = db.docs['loot/$rid']!['exp'];
      db.docs['loot/$rid'] = {...db.docs['loot/$rid']!, 'state': 'live', 'startAt': st.now};
      await t.pumpWidget(app(st, LootRoomScreen(rid: rid)));
      await t.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await svc.dealCards(0);
      });
      await settle(t);
      expect(svc.view.phase, LootPhase.myTurnAsk);
      await shot(t, n(64, 'loot_cards'));
      // मेरा कार्ड गया, सामने वाले ने ग़लत उत्तर दिया, फिर उसने प्रश्न 1 पूछा — मैं उत्तर दूँ
      late LootCard c0;
      await t.runAsync(() async {
        c0 = svc.cards[1];
        await svc.sendCard(c0);
        await db.commit([WriteOp.set('loot/$rid/lootA/0_u_b', {'uid': 'u_b', 'i': 0, 'c': (c0.q.answer + 1) % c0.q.options(lang).length, 'at': st.now, 'exp': exp})]);
        await svc.reveal(0);
        final pool = await st.repo.subjectQuestions('sipahi', st.repo.manifestIfLoaded('sipahi')!.subject('polity')!);
        final c1 = svc.cardFor(pool[40]);
        await db.commit([
          // v0.3.6: सवाल सब फ़ोन पर सर्वर-समय q.at + 1 s पर दिखता है — 1 s पहले पूछा गया
          WriteOp.set('loot/$rid/lootQ/1', {'by': 'u_b', 'team': 'B', 'h': lootHash(rid, 1, c1.q.answer, 'x' * 32), 't': c1.payload, 'ref': c1.ref, 'at': st.now.subtract(CoinLootService.showLead), 'exp': exp}),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await settle(t);
      expect(svc.view.phase, LootPhase.answer);
      await shot(t, n(65, 'loot_answer'));
      // प्रश्न 0 का खुला रूप (सामने वाले का ग़लत उत्तर → आधा हिस्सा पॉट में)
      await t.runAsync(() async {
        await db.commit([WriteOp.delete('loot/$rid/lootQ/1')]);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await settle(t);
      expect(svc.view.phase, LootPhase.revealed);
      await shot(t, n(66, 'loot_reveal'));
      expect(t.takeException(), isNull);
      await teardown(t);
    });

    testWidgets('$lang coin loot fastest finger countdown', (t) async {
      _phone(t);
      final (st, db, svc, rid) = await room(t, mode: LootMode.fff, nq: 20);
      db.docs['loot/$rid'] = {...db.docs['loot/$rid']!, 'state': 'live', 'startAt': st.now};
      await t.pumpWidget(app(st, LootRoomScreen(rid: rid)));
      await t.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await svc.driveOnce(); // host प्रश्न 0 भेजे
        await Future<void>.delayed(const Duration(milliseconds: 50));
        st.clock.advance(CoinLootService.showLead); // v0.3.6: सब फ़ोन पर एक साथ (q.at + 1 s)
      });
      await settle(t);
      expect(svc.view.phase, LootPhase.answer);
      await shot(t, n(65, 'loot_fff_countdown'));
      expect(t.takeException(), isNull);
      await teardown(t);
    });

    testWidgets('$lang coin loot result', (t) async {
      _phone(t);
      final (st, db, svc, rid) = await room(t);
      final exp = db.docs['loot/$rid']!['exp'];
      db.docs['loot/$rid'] = {...db.docs['loot/$rid']!, 'state': 'live', 'startAt': st.now};
      await t.pumpWidget(app(st, LootRoomScreen(rid: rid)));
      await t.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        final pool = await st.repo.subjectQuestions('sipahi', st.repo.manifestIfLoaded('sipahi')!.subject('polity')!);
        // 10 प्रश्न: बारी-बारी; मेरे पूछे पर सामने वाला, उसके पूछे पर मैं
        for (var i = 0; i < 10; i++) {
          final c = svc.cardFor(pool[100 + i * 7]);
          final mine = qaAskTeam(i) == 'A';
          final by = mine ? 'u_me' : 'u_b';
          await db.commit([WriteOp.set('loot/$rid/lootQ/$i', {'by': by, 'team': qaAskTeam(i), 'h': 'h', 't': c.payload, 'ref': c.ref, 'at': st.now, 'exp': exp})]);
          final who = mine ? 'u_b' : 'u_me';
          final right = mine ? i % 4 == 0 : i % 3 != 0;
          await db.commit([WriteOp.set('loot/$rid/lootA/${i}_$who', {'uid': who, 'i': i, 'c': right ? c.q.answer : (c.q.answer + 1) % c.q.options(lang).length, 'at': st.now, 'exp': exp})]);
          await db.commit([WriteOp.update('loot/$rid/lootQ/$i', {'k': c.q.answer, 'salt': 's' * 32, 'closedAt': st.now})]);
        }
      });
      await settle(t); // listeners (परीक्षण-क्षेत्र) तक बदलाव पहुँचें
      expect(svc.view.phase, LootPhase.settling);
      await t.runAsync(() => svc.settle('end'));
      await settle(t);
      expect(svc.result, isNotNull);
      expect(payoutConserves(svc.result!.pay, 80), isTrue);
      await shot(t, n(67, 'loot_result'));
      await t.drag(find.byType(Scrollable).first, const Offset(0, -700));
      await shot(t, n(67, 'loot_result_2'));
      expect(t.takeException(), isNull);
      await teardown(t);
    });

    // ---------------------------------------------------------------- सवाल-जवाब
    List<QaQuestion> sampleQs() {
      final now = testNow;
      return [
        QaQuestion(id: 'q1', uid: 'x1', name: 'priya_sipahi', exam: 'sipahi', subj: 'polity', text: lang == 'hi' ? 'अनुच्छेद 21 और 21A में क्या अंतर है? परीक्षा में दोनों से प्रश्न आते हैं।' : 'What is the difference between Article 21 and 21A? Both come up in the exam.', at: now.subtract(const Duration(minutes: 12)), ans: 3, ok: true),
        QaQuestion(id: 'q2', uid: 'x2', name: 'rohit_bpsc', exam: 'sipahi', subj: 'history', text: lang == 'hi' ? 'इस चित्र में दिखाया गया स्तूप किस राजवंश के समय बना?' : 'Which dynasty built the stupa shown in this photo?', img: true, at: now.subtract(const Duration(hours: 2)), ans: 1),
        QaQuestion(id: 'q3', uid: 'x3', name: 'neha_2026', exam: 'sipahi', subj: 'bihar_gk', text: lang == 'hi' ? 'बिहार का सबसे बड़ा ज़िला (क्षेत्रफल में) कौन-सा है?' : 'Which is the largest district of Bihar by area?', at: now.subtract(const Duration(days: 1)), ans: 0),
      ];
    }

    testWidgets('$lang qa list (eligible) + gate (not eligible)', (t) async {
      _phone(t);
      final (st, _) = await make(t);
      expect(QaService.of(st.cloud).eligible, isTrue);
      await t.pumpWidget(app(st, QaScreen(initial: sampleQs())));
      await shot(t, n(68, 'qa_list'));
      final (st2, _) = await make(t, eligible: false);
      expect(QaService.of(st2.cloud).eligible, isFalse);
      await t.pumpWidget(app(st2, QaScreen(key: const ValueKey('gate'), initial: sampleQs())));
      await shot(t, n(68, 'qa_list_gate'));
      expect(t.takeException(), isNull);
      await teardown(t);
    });

    Uint8List samplePhoto() {
      final im = img.Image(width: 400, height: 300);
      for (final p in im) {
        p
          ..r = 40 + p.x ~/ 4
          ..g = 60 + p.y ~/ 3
          ..b = 120;
      }
      img.fillCircle(im, x: 200, y: 150, radius: 80, color: img.ColorRgb8(230, 200, 90));
      return Uint8List.fromList(img.encodeJpg(im, quality: 80));
    }

    testWidgets('$lang qa ask', (t) async {
      _phone(t);
      final (st, _) = await make(t);
      final photo = samplePhoto();
      await t.pumpWidget(app(
          st,
          QaAskScreen(
            exam: 'sipahi',
            subj: 'history',
            initialText: lang == 'hi' ? 'इस चित्र में दिखाया गया स्तूप किस राजवंश के समय बना?' : 'Which dynasty built the stupa shown in this photo?',
            initialPhoto: photo,
          )));
      await t.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await shot(t, n(69, 'qa_ask'));
      expect(t.takeException(), isNull);
      await teardown(t);
    });

    testWidgets('$lang qa question + answers (verified, votes, asker)', (t) async {
      _phone(t);
      final (st, _) = await make(t);
      final q = sampleQs()[1];
      final answers = [
        QaAnswer(uid: 'x7', name: 'amit_kne', text: lang == 'hi' ? 'यह साँची का स्तूप है — मौर्य काल (अशोक) में बना, बाद में शुंग काल में बड़ा किया गया।' : 'This is the Sanchi stupa — built in the Mauryan period (Ashoka), enlarged under the Shungas.', at: testNow.subtract(const Duration(minutes: 50)), votes: 3, ok: true),
        QaAnswer(uid: 'x8', name: 'sana_patna', text: lang == 'hi' ? 'गुप्त काल' : 'Gupta period', at: testNow.subtract(const Duration(minutes: 30)), votes: 0),
      ];
      final photo = samplePhoto();
      await t.pumpWidget(app(st, QaQuestionScreen(q: q, initialAnswers: answers, initialPhoto: photo)));
      await settle(t);
      expect(find.byType(Image), findsOneWidget);
      await t.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await shot(t, n(70, 'qa_question'));
      // पूछने वाला (मेरा प्रश्न, फ़ोटो नहीं खुली) — "यही सही है" बटन
      final myQ = QaQuestion(id: 'q9', uid: 'u_me', name: 'aarav_kne', exam: 'sipahi', subj: 'polity', text: sampleQs()[0].text, img: true, at: testNow.subtract(const Duration(minutes: 5)), ans: 2);
      await t.pumpWidget(app(st, QaQuestionScreen(key: const ValueKey('mine'), q: myQ, initialAnswers: answers.reversed.toList())));
      await settle(t);
      expect(find.byKey(const ValueKey('qa_photo_tap')), findsOneWidget);
      await shot(t, n(70, 'qa_question_asker'));
      final (st2, _) = await make(t, eligible: false);
      await t.pumpWidget(app(st2, QaQuestionScreen(key: const ValueKey('gate'), q: q, initialAnswers: answers)));
      await settle(t);
      await shot(t, n(70, 'qa_question_gate'));
      expect(t.takeException(), isNull);
      await teardown(t);
    });
  }
}
