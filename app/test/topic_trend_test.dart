// "एग्ज़ाम ट्रेंड एंड एनालिसिस" (निदेशक, 26 दिसंबर 2026): स्टडी नोट के ऊपर बटन; हर टॉपिक का विश्लेषण।
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/topic_trend.dart';
import 'package:oprep/engine/study_pick.dart';
import 'package:oprep/screens/topic_trend.dart';
import 'package:oprep/widgets/topic_picker.dart';

import 'aaj_feedback_test.dart' show fonts;
import 'screens_test.dart' show seeded, app, loadImages, teardown;

StudyPick _pick(Manifest m, String id) {
  for (final s in m.subjects) {
    for (final c in s.chapters) {
      for (final t in c.topics) {
        if (t.id == id) return StudyPick(subject: s, chapter: c, topic: t, scope: PickScope.topic, tab: 0);
      }
    }
  }
  throw StateError(id);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await t.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(fonts);

  testWidgets('हर दिखने वाली परीक्षा का हर टॉपिक विश्लेषण में है; जोड़ आपस में मिलते हैं', (t) async {
    expect(TopicTrends.exams, containsAll(allExams));
    final st = await seeded(t);
    for (final e in allExams) {
      final all = TopicTrends.parse(File('assets/guru/topics/$e.json.gz').readAsBytesSync()).topics;
      final m = (await t.runAsync(() => st.repo.manifest(e)))!;
      final ids = {for (final s in m.subjects) for (final c in s.chapters) for (final x in c.topics) x.id};
      expect(all.keys.toSet(), ids, reason: e);
      for (final MapEntry(key: id, value: d) in all.entries) {
        final why = '$e $id';
        expect(d.years.values.fold(0, (a, b) => a + b), d.total, reason: why);
        expect(d.inPapers, lessThanOrEqualTo(d.papers), reason: why);
        expect(d.subs.fold(0, (a, x) => a + x.old + x.now), lessThanOrEqualTo(d.total), reason: why);
        expect(d.forms.fold(0, (a, x) => a + x.$2), lessThanOrEqualTo(d.total), reason: why);
        expect(d.level == 0, d.total == 0, reason: why);
        expect(d.rank, lessThanOrEqualTo(d.of), reason: why);
        for (final x in [...d.subs.map((x) => x.en), ...d.never.map((x) => x.en)]) {
          expect(x.contains(RegExp('[ऀ-ॿ]')), isFalse, reason: '$why $x');
        }
        expect(d.what?.contains(RegExp('पढ़ाएँ|MQ-|(?<!द)वाएँ|शिक्षक|परत|[▲▼★●]')) ?? false, isFalse, reason: '$why ${d.what}');
      }
    }
    await teardown(t);
  });

  for (final (lang, w) in const [('hi', 320.0), ('hi', 360.0), ('en', 360.0)]) {
    testWidgets('$lang ${w.toInt()}: बटन स्टडी नोट के ऊपर; पन्ना, सूची और बिना पूछा टॉपिक', (t) async {
      t.view.physicalSize = Size(w, 2600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final st = await seeded(t, lang: lang);
      for (final (exam, id) in const [('sipahi', 'history-1-1'), ('sscgd', 'mb-bio-gen-02'), ('agniveer', 'mb-his-anc-01')]) {
        final m = (await t.runAsync(() => st.repo.manifest(exam)))!;
        final pick = _pick(m, id);
        await t.pumpWidget(app(st, Scaffold(body: SingleChildScrollView(child: StudyActions(exam: exam, pick: pick)))));
        await _settle(t);
        final b = find.byKey(const ValueKey('study_go_trend'));
        expect(t.widget<ActionStrip>(b).label, lang == 'en' ? 'Exam Trend & Analysis' : 'एग्ज़ाम ट्रेंड एंड एनालिसिस');
        expect(t.getBottomLeft(b).dy, lessThanOrEqualTo(t.getTopLeft(find.byKey(const ValueKey('study_go_notes'))).dy));
        await t.tap(b);
        await _settle(t);
        expect(find.byKey(const ValueKey('tt_level')), findsOneWidget);
        expect(find.byKey(const ValueKey('study_go_notes')), findsOneWidget);
        expect(find.byKey(const ValueKey('study_go_trend')), findsNothing);
        await loadImages(t);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/topic_trend/${lang}_${w.toInt()}_$exam.png'));
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(app(st, TopicTrendScreen(key: UniqueKey(), exam: exam, pick: StudyPick(subject: pick.subject, chapter: pick.chapter, scope: PickScope.chapter, tab: 0))));
        await _settle(t);
        final row = find.byKey(ValueKey('tt_topic_$id'), skipOffstage: false);
        await t.scrollUntilVisible(row, 900);
        expect(row, findsOneWidget);
        await t.drag(find.byKey(const ValueKey('topic_trend')), const Offset(0, 20000));
        await _settle(t);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/topic_trend/${lang}_${w.toInt()}_${exam}_list.png'));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }
      await teardown(t);
    });
  }
}
