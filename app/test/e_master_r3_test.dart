// फ़ोन-जाँच 20 दिसं (एजेंट E): D2 वन-लाइनर English + मास्टर बैंक › परीक्षा › उप-टॉपिक पन्ना (#11, #12, #13, #15)।
// चलाएँ: flutter test --update-goldens test/e_master_r3_test.dart
// PNG: test/goldens/E_master/ (gitignored)
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/content/qlayout.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/l10n.dart';
import 'package:oprep/engine/builder.dart';
import 'package:oprep/master/master_models.dart';
import 'package:oprep/master/master_screens.dart';
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/question_body.dart';

import 'master_pack_test.dart' show seededMaster;
import 'screens_test.dart' show app, settle, teardown;
import 'support/test_fonts.dart';

void _phone(WidgetTester t, double w, {double h = 640}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _until(WidgetTester t, Finder f, {int n = 60}) async {
  for (var i = 0; i < n && f.evaluate().isEmpty; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump();
  }
  await settle(t);
}

/// APK (starter) का ऐसा उप-टॉपिक जिसकी MCQ-सूची के पहले 10 में pack-लेआउट (`ml`) वाला सुमेलन हो (तथ्य भी हों तो बेहतर)
Future<({MSub sub, ExamProfile prof, MQuestion q, int index})> _matchSub(WidgetTester t, AppState st, String exam) async {
  late ({MSub sub, ExamProfile prof, MQuestion q, int index}) out;
  await t.runAsync(() async {
    final tree = await st.master.tree();
    final prof = await st.master.profile(exam);
    final starter = ((jsonDecode(await rootBundle.loadString('assets/master/starter.json')) as Map)['files'] as List).map((e) => '$e').toSet();
    ({MSub sub, ExamProfile prof, MQuestion q, int index})? best;
    for (final tp in tree.topicByCode.values) {
      if (tp.file == null || !starter.contains(tp.file)) continue;
      final pack = await st.master.topic(tp);
      for (final s in tp.subs) {
        if (!prof.has(s.code)) continue;
        final qs = pack.questionsFor(s.code, prof);
        final i = qs.indexWhere((q) => q.raw['qt'] == 'match' && q.raw['ml'] != null);
        if (i < 1 || i >= 10) continue; // पहला नहीं (पहला अपने-आप खुला) — छूकर खोलना जाँचें
        final c = (sub: s, prof: prof, q: qs[i], index: i);
        best ??= c;
        if (pack.factsFor(s.code, prof).length >= 3) {
          out = c;
          return;
        }
      }
    }
    out = best!;
  });
  return out;
}

const _out = 'goldens/E_master';
const _variants = [('hi', 360.0), ('hi', 320.0), ('en', 360.0), ('en', 320.0)];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadAppFonts);

  group('D2 वन-लाइनर English', () {
    test('जड़-कारण: सिपाही/दरोगा के pack में किसी वन-लाइनर का English पाठ (xe) नहीं — डेटा की कमी, ऐप की नहीं', () {
      final j = OneLiner.fromJson({'id': 'x', 's': 'physics', 'x': 'बल का SI मात्रक? → न्यूटन', 'xe': 'SI unit of force? → newton'});
      expect(j.text('en'), 'SI unit of force? → newton'); // ऐप सही field (xe) पढ़ता है
      expect(j.text('hi'), 'बल का SI मात्रक? → न्यूटन');
    });

    testWidgets('English में, जब pack में English नहीं: ऊपर साफ़ "English जल्द" पट्टी (पहले छोटा टैग)', (t) async {
      _phone(t, 360);
      final st = await seededMaster(t, lang: 'en');
      // 25 दिसं से सिपाही के ज़्यादातर वन-लाइनर में English है; पट्टी उन्हीं पर जाँचें जिनमें अभी नहीं
      final ols = [for (final o in (await t.runAsync(() => st.repo.oneliners('sipahi', 'physics')))!) OneLiner(o.id, o.subject, o.chapter, o.topic, o.hi, null, o.tier)];
      expect(ols, isNotEmpty);
      await t.pumpWidget(app(st, OneLinerPager(exam: 'sipahi', title: 'Physics', items: [for (final o in ols.take(20)) OneLinerItem.ol(o)])));
      await settle(t);
      expect(find.byKey(const ValueKey('ol_en_soon')), findsOneWidget);
      expect(find.text(const S('en').t('olE_en_soon')), findsOneWidget);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/01_वन-लाइनर_English_जल्द_en360.png'));
      // हिंदी में पट्टी नहीं
      st.setLang('hi');
      await settle(t);
      expect(find.byKey(const ValueKey('ol_en_soon')), findsNothing);
      await teardown(t);
    });

    testWidgets('भाषा-बटन सच में लागू: English पाठ हो तो हिं → EN पर English दिखे, पट्टी नहीं', (t) async {
      _phone(t, 360);
      final st = await seededMaster(t, lang: 'hi');
      final o = OneLiner('t1', 'physics', null, null, 'बल का SI मात्रक क्या है? → न्यूटन', 'What is the SI unit of force? → Newton', 3);
      await t.pumpWidget(app(st, OneLinerPager(exam: 'sipahi', title: 'Physics', items: [OneLinerItem.ol(o)])));
      await settle(t);
      expect(find.text('बल का SI मात्रक क्या है?'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('ol_lang')));
      await settle(t);
      await t.tap(find.byKey(const ValueKey('lang_opt_en')).last); // अब सूची से चुनना
      await settle(t);
      expect(st.lang, 'en');
      expect(find.text('What is the SI unit of force?'), findsOneWidget);
      expect(find.byKey(const ValueKey('ol_en_soon')), findsNothing);
      await teardown(t);
    });
  });

  group('मास्टर बैंक उप-टॉपिक (बग: पहले fail, अब pass)', () {
    testWidgets('#11 निर्देश + पहला MCQ खुला · #15 वन-लाइनर बटन MCQ के बग़ल में, सूची बंद → बटन से खुले · #13 नारंगी डिब्बा', (t) async {
      _phone(t, 360, h: 1400);
      final st = await seededMaster(t);
      final c = await _matchSub(t, st, 'sipahi');
      final exam = st.master.registryIfLoaded!.exam('sipahi')!;
      await t.pumpWidget(app(st, MasterSubtopicScreen(exam: exam, profile: c.prof, sub: c.sub)));
      await _until(t, find.byKey(const ValueKey('master_practice')));
      // #11
      expect(find.byKey(const ValueKey('master_q_hint')), findsOneWidget);
      expect(find.text(const S('hi').t('mbE_q_hint')), findsOneWidget);
      final pack = (await t.runAsync(() => st.master.topic(c.sub.topic)))!;
      final qs = pack.questionsFor(c.sub.code, c.prof);
      final first = find.byKey(ValueKey('master_q_${qs.first.id}'));
      expect(find.descendant(of: first, matching: find.textContaining('(a) ')), findsWidgets, reason: 'पहला MCQ खुला');
      final second = find.byKey(ValueKey('master_q_${qs[1].id}'));
      expect(find.descendant(of: second, matching: find.textContaining('(a) ')), findsNothing, reason: 'बाक़ी बंद');
      // #15: एक ही पंक्ति में
      final ol = find.byKey(const ValueKey('master_ol_btn'));
      expect(ol, findsOneWidget);
      expect(t.getCenter(ol).dy, closeTo(t.getCenter(find.byKey(const ValueKey('master_practice'))).dy, 1));
      expect(find.byKey(const ValueKey('master_asked_n')), findsNothing, reason: 'वन-लाइनर सूची बंद');
      await t.tap(ol);
      await settle(t);
      expect(find.byKey(const ValueKey('master_asked_n')), findsWidgets, reason: 'बटन से खुली');
      // #13: नारंगी पाठ, नारंगी किनार
      final box = t.widget<Container>(find.byKey(const ValueKey('master_asked_n')).first);
      final deco = box.decoration! as ShapeDecoration;
      expect(deco.color!.r, greaterThan(deco.color!.b));
      final txt = t.widget<Text>(find.descendant(of: find.byKey(const ValueKey('master_asked_n')).first, matching: find.byType(Text)));
      expect(txt.style!.color, isSameColorAs(const Color(0xFFFFB25C)));
      await t.dragUntilVisible(ol, find.byType(ListView).first, const Offset(0, 300));
      await settle(t);
      await t.tap(ol);
      await settle(t);
      expect(find.byKey(const ValueKey('master_asked_n')), findsNothing);
      await teardown(t);
    });

    testWidgets('#12 सुमेलन: सूची में भी और टेस्ट में भी दोनों स्तंभ आमने-सामने (MatchTable), हर पंक्ति एक ऊँचाई पर', (t) async {
      _phone(t, 360, h: 2400);
      final st = await seededMaster(t);
      final c = await _matchSub(t, st, 'sipahi');
      final exam = st.master.registryIfLoaded!.exam('sipahi')!;
      await t.pumpWidget(app(st, MasterSubtopicScreen(exam: exam, profile: c.prof, sub: c.sub)));
      await _until(t, find.byKey(const ValueKey('master_practice')));
      final tile = find.byKey(ValueKey('master_q_${c.q.id}'));
      await t.scrollUntilVisible(tile, 300);
      expect(find.descendant(of: tile, matching: find.byType(MatchTable)), findsOneWidget, reason: 'सूची में पहले सादा पाठ था');
      await t.tap(tile);
      await settle(t);
      expect(find.descendant(of: tile, matching: find.byType(MatchAnswerWords)), findsOneWidget);
      final q = c.q.toQuestion('sipahi', shiftWord: 'पाली', otherExam: 'दूसरी परीक्षा से');
      final lay = questionLayout(q, 'hi') as MatchLayout;
      // आमने-सामने: सूची-I के हर आइटम का पाठ और उसी पंक्ति का सूची-II पाठ एक ही ऊँचाई पर शुरू हों
      for (var i = 0; i < lay.l1.length && i < lay.l2.length; i++) {
        final a = find.descendant(of: tile, matching: find.text(lay.l1[i].text));
        final b = find.descendant(of: tile, matching: find.text(lay.l2[i].text));
        expect(t.getTopLeft(a.first).dy, closeTo(t.getTopLeft(b.first).dy, 1), reason: 'पंक्ति $i');
        expect(t.getTopLeft(a.first).dx, lessThan(t.getTopLeft(b.first).dx));
      }
      // टेस्ट (master_practice → TestScreen) में वही प्रश्न
      await t.pumpWidget(const SizedBox());
      await t.pump();
      await t.pumpWidget(app(st, TestScreen(spec: TestSpec(kind: 'master_practice', exam: 'sipahi', title: c.sub.hi, questions: [q], track: false))));
      await settle(t);
      expect(find.byType(MatchTable), findsOneWidget);
      for (var i = 0; i < lay.l1.length && i < lay.l2.length; i++) {
        expect(t.getTopLeft(find.text(lay.l1[i].text).first).dy, closeTo(t.getTopLeft(find.text(lay.l2[i].text).first).dy, 1));
      }
      await teardown(t);
    });
  });

  group('proof PNG', () {
    for (final (lang, w) in _variants) {
      final v = '$lang${w.toInt()}';
      testWidgets('$v: उप-टॉपिक — ऊपर (सूची बंद), वन-लाइनर खुले, सुमेलन खुला; टेस्ट में सुमेलन', (t) async {
        _phone(t, w);
        final st = await seededMaster(t, lang: lang);
        final c = await _matchSub(t, st, 'sipahi');
        final exam = st.master.registryIfLoaded!.exam('sipahi')!;
        await t.pumpWidget(app(st, MasterSubtopicScreen(exam: exam, profile: c.prof, sub: c.sub)));
        await _until(t, find.byKey(const ValueKey('master_practice')));
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/02_उप-टॉपिक_ऊपर_$v.png'));
        await t.drag(find.byType(ListView).first, const Offset(0, -330));
        await settle(t);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/03_उप-टॉपिक_पहला_MCQ_खुला_$v.png'));
        await t.drag(find.byType(ListView).first, const Offset(0, 2000));
        await settle(t);
        await t.tap(find.byKey(const ValueKey('master_ol_btn')));
        await settle(t);
        await settle(t);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/04_उप-टॉपिक_वन-लाइनर_खुले_$v.png'));
        await t.dragUntilVisible(find.byKey(const ValueKey('master_ol_btn')), find.byType(ListView).first, const Offset(0, 300));
        await settle(t);
        await t.tap(find.byKey(const ValueKey('master_ol_btn')));
        await settle(t);
        final tile = find.byKey(ValueKey('master_q_${c.q.id}'));
        await t.scrollUntilVisible(tile, 250);
        await t.tap(tile);
        await settle(t);
        await t.ensureVisible(tile);
        await settle(t);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/05_उप-टॉपिक_सुमेलन_खुला_$v.png'));
        final q = c.q.toQuestion('sipahi', shiftWord: 'पाली', otherExam: 'दूसरी परीक्षा से');
        await t.pumpWidget(const SizedBox());
        await t.pump();
        await t.pumpWidget(app(st, TestScreen(spec: TestSpec(kind: 'master_practice', exam: 'sipahi', title: c.sub.hi, questions: [q], track: false))));
        await settle(t);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/06_टेस्ट_सुमेलन_$v.png'));
        await teardown(t);
      });
    }
  });
}
