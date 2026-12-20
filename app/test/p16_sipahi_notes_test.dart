// PR 16 (सिपाही ALFA स्टडी नोट्स मास्टर टॉपिक पन्नों पर) + गेमिंग शाखा का मिलान-सबूत:
// उप-टॉपिक पन्ने का "ALFA स्टडी नोट्स (सिपाही)" स्लॉट → (कई नोट हों तो) चुनने की सूची → साझा e-book रीडर (MasterBookReader,
// खंड D1) → हिं/EN: ALFA नोट का English नहीं, इसलिए "जल्द" पट्टी (NoteLangSoonStrip) → "[चित्र: …]" पंक्ति पढ़ने में नहीं।
// ProAccess (खंड H): बंद मास्टर-टॉपिक (तीसरा+) पर 🔒 PRO और ताले-पन्ना — ALFA नोट वाले टॉपिक पर भी।
// नोट-फ़ाइलें Hosting (mb12.3) से आती हैं; यहाँ tools/master_pack/link_sipahi_notes.py से बनाकर नकली इंटरनेट में।
// चलाएँ: flutter test --update-goldens test/p16_sipahi_notes_test.dart → PNG test/goldens/P16_notes/
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/l10n.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/master/master_models.dart';
import 'package:oprep/master/master_screens.dart';
import 'package:oprep/screens/master_note_reader.dart';
import 'package:oprep/widgets/paged_reader.dart';
import 'package:oprep/widgets/premium_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'master_pack_test.dart' show FakeFetcher, repo;
import 'screens_test.dart' show app, settle, testNow;
import 'support/test_fonts.dart';

const _out = 'goldens/P16_notes';
final Map<String, Uint8List> _files = {};

void _phone(WidgetTester t, double w, {double h = 720}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _until(WidgetTester t, Finder f, {int n = 80}) async {
  for (var i = 0; i < n && f.evaluate().isEmpty; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump();
  }
  await settle(t);
}

Future<AppState> _seed(WidgetTester t, String lang) async {
  late AppState st;
  await t.runAsync(() async {
    SharedPreferences.setMockInitialValues({});
    st = await AppState.create(
      repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400),
      clock: Clock(testNow),
      master: repo(fetcher: FakeFetcher(_files)),
    );
    st.lang = lang;
    st.onboarded = true;
    st.profile = Profile()
      ..name = 'आरव'
      ..exams = ['sipahi']
      ..createdAt = '2026-11-28';
    st.currentExam = 'sipahi';
    await st.master.init();
    await st.master.registry();
    await st.master.tree();
  });
  return st;
}

Future<void> _shot(WidgetTester t, String name) async {
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/$name.png'));
}

Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
  Flavor.debugOverride = null;
  ProAccess.debugEnforce = null;
  ProAccess.debugPaid = null;
}

List<NoteRef> _alfa(MSub s) {
  final out = <NoteRef>[];
  for (final n in [...s.notes, ...s.topic.notes]) {
    if (n.kind == 'alfa' && !out.any((x) => x.id == n.id)) out.add(n);
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadAppFonts();
    // PR का पैक-औज़ार: tree + notes/alfa + catalog (mb12.3); app की catalog से sha मेल खाना ज़रूरी (MasterRepo जाँचता है)
    final dir = Directory.systemTemp.createTempSync('p16_');
    final r = Process.runSync('python3', ['-I', '../tools/master_pack/link_sipahi_notes.py', dir.path, '--base-v', 'mb12.2', '--v', 'mb12.3']);
    expect(r.exitCode, 0, reason: '${r.stdout}\n${r.stderr}');
    for (final f in Directory('${dir.path}/notes/alfa').listSync().whereType<File>()) {
      _files['mb12.3/notes/alfa/${f.uri.pathSegments.last}'] = f.readAsBytesSync();
    }
    expect(_files.length, 201);
  });

  for (final (lang, w) in const [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
    final tag = '${lang}_${w.toInt()}';
    testWidgets('उप-टॉपिक → ALFA (सिपाही) स्लॉट → चुनने की सूची → साझा रीडर, English "जल्द" पट्टी $tag', (t) async {
      _phone(t, w);
      final st = await _seed(t, lang);
      final s = lang == 'hi' ? const S('hi') : const S('en');
      late MSub sub;
      late ExamProfile prof;
      await t.runAsync(() async {
        final tree = await st.master.tree();
        prof = await st.master.profile('sipahi');
        // भारत की संस्कृति (BHR-CUL-01): पहला टॉपिक (मुफ़्त), APK starter में, कई सिपाही नोट
        final tp = tree.topicByCode['BHR-CUL-01']!;
        sub = tp.subs.firstWhere((x) => prof.has(x.code));
      });
      final notes = _alfa(sub);
      expect(notes.length, greaterThan(1));
      for (final n in notes) {
        expect(RegExp(r'^\d+\.\d+ \S').hasMatch(n.title), isTrue, reason: n.title);
      }

      await t.pumpWidget(app(st, MasterSubtopicScreen(exam: st.master.registryIfLoaded!.exam('sipahi')!, profile: prof, sub: sub)));
      await _until(t, find.byKey(const ValueKey('master_note_alfa')));
      expect(find.text(s.t('mb_notes_alfa')), findsOneWidget);
      expect(find.text(s.f('mb_notes_n', {'n': notes.length})), findsOneWidget);
      // खंड E: MCQ + वन-लाइनर बटन बने रहें
      expect(find.byKey(const ValueKey('master_practice')), findsOneWidget);
      await _shot(t, '01_sub_$tag');

      await t.tap(find.byKey(const ValueKey('master_note_alfa')));
      await settle(t);
      for (final n in notes) {
        expect(find.byKey(ValueKey('master_note_pick_${n.id}')), findsOneWidget);
      }
      await _shot(t, '02_pick_$tag');

      await t.tap(find.byKey(ValueKey('master_note_pick_${notes.first.id}')));
      await _until(t, find.byType(PagedReader));
      expect(find.byType(MasterBookReader), findsOneWidget);
      expect(find.byKey(const ValueKey('notes_gold_bar')), findsOneWidget); // D1 साझा रीडर-पट्टी
      expect(find.textContaining('[चित्र:'), findsNothing);
      expect(find.textContaining('मूल PDF देखें'), findsNothing);
      if (lang == 'en') {
        expect(find.byKey(const ValueKey('notes_lang_soon')), findsOneWidget);
      } else {
        expect(find.byKey(const ValueKey('notes_lang_soon')), findsNothing);
      }
      await _shot(t, '03_reader_$tag');

      if (lang == 'hi') {
        // नीचे दाएँ हिं/EN → English: ALFA नोट का English नहीं → हिंदी पाठ + "जल्द" पट्टी
        await t.tap(find.byKey(const ValueKey('reader_lang')).first);
        await _until(t, find.byKey(const ValueKey('notes_lang_soon')));
        expect(st.lang, 'en');
        expect(find.byKey(const ValueKey('notes_lang_soon')), findsOneWidget);
        await _shot(t, '04_reader_en_soon_$tag');
      }
      await _end(t);
    });
  }

  testWidgets('ProAccess: ALFA नोट वाला बंद मास्टर-टॉपिक → 🔒 PRO + ताले-पन्ना (नोट नहीं खुलता)', (t) async {
    _phone(t, 360);
    final st = await _seed(t, 'hi');
    late MSubject subj;
    late MTopic locked;
    late ExamProfile prof;
    await t.runAsync(() async {
      final tree = await st.master.tree();
      prof = await st.master.profile('sipahi');
      subj = tree.subjects.firstWhere((x) => x.code == 'BHR');
      locked = [
        for (final c in subj.chapters)
          for (final tp in c.topics)
            if (subj.topicRank(tp) >= 2 && tp.notes.any((n) => n.kind == 'alfa') && prof.forTopic(tp).q + prof.forTopic(tp).facts > 0) tp
      ].first;
    });
    Flavor.debugOverride = Flavor.direct;
    ProAccess.debugEnforce = true;
    ProAccess.debugPaid = false;
    expect(ProAccess.masterTopicOpen(subj.topicRank(locked)), isFalse);
    await t.pumpWidget(app(st, MasterSubjectScreen(exam: st.master.registryIfLoaded!.exam('sipahi')!, profile: prof, subject: subj)));
    final strip = find.byKey(ValueKey('master_topic_${locked.code}'));
    await _until(t, find.byKey(const ValueKey('master_topic_BHR-CUL-01')));
    await t.scrollUntilVisible(strip, 200);
    await settle(t);
    expect(find.descendant(of: strip, matching: find.byType(ProLockTag)), findsOneWidget);
    await _shot(t, '05_lock_list_hi_360');
    await t.tap(strip);
    await _until(t, find.byKey(const ValueKey('pro_lock_screen')));
    expect(find.byKey(const ValueKey('pro_lock_screen')), findsOneWidget);
    expect(find.byType(MasterTopicScreen), findsNothing);
    await _shot(t, '06_lock_screen_hi_360');
    await _end(t);
  });
}
