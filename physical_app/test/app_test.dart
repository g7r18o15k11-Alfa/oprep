import 'dart:convert';
import 'dart:io';

import 'package:alfa_physical/about.dart';
import 'package:alfa_physical/app_state.dart';
import 'package:alfa_physical/backup.dart';
import 'package:alfa_physical/home.dart';
import 'package:alfa_physical/onboarding.dart';
import 'package:alfa_physical/photos.dart';
import 'package:alfa_physical/profile_form.dart';
import 'package:alfa_physical/share.dart';
import 'package:alfa_physical/store.dart';
import 'package:alfa_physical/version.dart';
import 'package:alfa_physical/voice.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_style/oprep_style.dart' show Duo, OpBtn;
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

class _Speaker extends Speaker {
  final said = <String>[];
  @override
  Future<void> speak(String text, String lang) async => said.add(text);
  @override
  Future<void> stop() async {}
}

/// लाल 1×1 PNG: फ़ोटो की जगह
final pixel = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg==');

void main() {
  setUpApp();
  setUp(() => Speaker.instance = _Speaker());

  PhysicalHome home(WidgetTester t) => t.widget<PhysicalHome>(find.byType(PhysicalHome));

  testWidgets('पहली बार: एक पन्ना, लिंग और परीक्षा के बाद ही आगे, फिर सीधे घर; दोबारा खोलने पर घर', (t) async {
    final st = await open();
    await show(t, st);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    // package में फ़िज़िकल वाली हर परीक्षा, होमगार्ड समेत
    for (final e in PetExam.values) {
      expect(key('exam_${e.id}'), PetEngine.rules(e, PetGender.male).available ? findsOneWidget : findsNothing);
    }
    expect(key('exam_homeguard'), findsOneWidget);
    expect(t.widget<OpBtn>(key('pf_save')).onTap, isNull);
    await t.enterText(key('pf_name'), ' मनोज कुमार ');
    await tap(t, key('slab_M'));
    expect(t.widget<OpBtn>(key('pf_save')).onTap, isNull);
    await tap(t, key('exam_homeguard'));
    await tap(t, key('exam_sipahi'));
    await tap(t, key('pf_save'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect([st.name, st.gender, st.exams], ['मनोज कुमार', 'M', ['sipahi', 'homeguard']]);
    expect(home(t).exams, [PetExam.sipahi, PetExam.homeguard]);
    expect((home(t).coachName, home(t).gender), ('मनोज', PetGender.male));

    await show(t, await open());
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('भाषा के बटन पहले पन्ने पर भी', (t) async {
    final st = await open();
    await show(t, st);
    expect(find.text('हिंदी'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    await tap(t, find.text('English'));
    expect(find.text('Start'), findsOneWidget);
    await tap(t, find.text('हिंदी'));
    expect(find.text('शुरू करें'), findsOneWidget);
  });

  test('सब कुछ सहेजा रहता है', () async {
    final a = await open();
    fill(a, lang: 'en', look: 'white');
    a
      ..setSound(false)
      ..markHeard('run');
    a.physical
      ..setCoachName('Raju')
      ..addRecord(PhysicalRecord(kind: 'run_time', exam: PetExam.sipahi, value: 308, previous: 316, date: DateTime(2026, 12, 30)))
      ..addPhoto(PhotoRef(exam: PetExam.sipahi, event: PetEvent.highJump, date: DateTime(2026, 12, 29), path: 'physical_photos/sipahi/high_jump/2026-12-29_1.jpg'));
    final b = await open();
    expect(jsonEncode(b.toJson()), jsonEncode(a.toJson()));
    expect(jsonEncode(b.physical.toJson()), jsonEncode(a.physical.toJson()));
    expect((b.name, b.look, b.lang, b.sound, b.exams.length, b.onboarded), ('Rahul Kumar', 'white', 'en', false, 4, true));
    expect([b.physical.pet.length, b.physical.runs.length, b.physical.photos.length, b.physical.weights.length, b.physical.runTargets], [4, 1, 1, 1, {'sipahi_male': 290}]);
    expect(b.coachName, 'Raju');
  });

  test('ट्रांसजेंडर: महिला वर्ग के नियम; नाम बदलने पर कोच नया नाम ले', () async {
    final st = await open();
    fill(st);
    st.physical.setCoachName('पहलवान');
    st.setProfile(name: 'अमित राय', gender: 'T', exams: ['sipahi']);
    expect((petGenderOf(st.gender), st.coachName), (PetGender.female, 'अमित'));
  });

  testWidgets('घर: OPrep वाले सब callback जुड़े; नतीजा बोला जाता है, आवाज़ बंद हो तो नहीं', (t) async {
    final st = await open();
    fill(st);
    await show(t, st);
    final h = home(t);
    expect([
      h.onExamChanged, h.onPetTestSaved, h.onPetTestDeleted, h.onRunDeleted, h.onAnnounce, h.onShareReport, h.onAddPhoto, h.onDeletePhoto, h.onSharePhoto, h.onRunSaved, //
      h.onWeightSaved, h.onProfileChanged, h.onRecord, h.onCoachNameChanged, h.onRunTargetChanged, h.onShareRun, h.guideButton,
    ].every((x) => x != null), isTrue);
    expect([h.petHistory.length, h.runHistory.length, h.runTargets], [4, 1, {'sipahi_male': 290}]);

    h.onExamChanged!(PetExam.daroga);
    await settle(t);
    expect((st.physical.petExam, home(t).exam), ('daroga', PetExam.daroga));
    h.onRunSaved!(run(31, 300));
    h.onRunTargetChanged!('daroga_male', 380);
    h.onCoachNameChanged!('सोनू');
    h.onWeightSaved!(WeightEntry(date: DateTime(2026, 12, 31), kg: 60));
    h.onPetTestDeleted!(st.physical.pet.first);
    expect((st.physical.runs.length, st.physical.runTargets.length, st.coachName, st.physical.weights.length, st.physical.pet.length), (2, 2, 'सोनू', 2, 3));
    h.onRunDeleted!(run(31, 300));
    expect(st.physical.runs.length, 1);

    final said = (Speaker.instance as _Speaker).said;
    h.onAnnounce!('शाबाश');
    st.setSound(false);
    h.onAnnounce!('चुप');
    expect(said, ['शाबाश']);
    await settle(t);
  });

  testWidgets('दौड़ की सेटिंग फ़ोन में रहती है; पुराना डेटा बिना उसके भी खुलता है', (t) async {
    final st = await open();
    fill(st);
    expect(st.physical.runSettings, const RunSettings());
    expect(st.physical.toJson(), isNot(contains('runSettings')));
    await show(t, st);
    await tap(t, key('rd_look_digital'));
    await tap(t, key('rd_voice'));
    const want = RunSettings(voice: false, look: WatchLook.digital);
    expect((st.physical.runSettings, home(t).runSettings), (want, want));
    final old = jsonDecode(jsonEncode(st.physical.toJson())) as Map<String, dynamic>;
    final again = (await open()).physical;
    expect((again.runSettings, again.pet.length), (want, st.physical.pet.length));
    old.remove('runSettings');
    expect(old.length, st.physical.toJson().length - 1);
    await Store(await SharedPreferences.getInstance()).write(Store.logKey, old);
    final before = (await open()).physical;
    expect((before.runSettings, before.pet.length), (const RunSettings(), st.physical.pet.length));
  });

  testWidgets('एक ही ☰: दौड़ वाले पन्ने की सब चीज़ें इसी मेनू में', (t) async {
    final st = await open();
    fill(st);
    await show(t, st);
    expect(find.byIcon(Icons.menu_rounded), findsOneWidget);
    expect(key('rd_menu'), findsNothing);
    await tap(t, key('hd_menu'));
    for (final id in ['progress', 'events', 'history', 'rules', 'workout', 'bmi', 'full_test', 'settings']) {
      expect(key('m_p_$id'), findsOneWidget, reason: id);
    }
    await tap(t, key('m_p_rules'));
    expect(find.byType(PetRulesScreen), findsOneWidget);
  });

  testWidgets('रनिंग घड़ी खुलती है और उसमें 🔊 मार्गदर्शन का बटन है; आवाज़ की फ़ाइलें मौजूद', (t) async {
    final st = await open();
    fill(st);
    await show(t, st);
    await tap(t, find.text(const PStrings('hi').t('start_run')).first);
    expect(find.byType(RunWatchScreen), findsOneWidget);
    expect(key('voice_replay'), findsOneWidget);
    await tap(t, key('voice_replay'));
    expect(t.takeException(), isNull);
    for (final l in ['hi', 'en']) {
      expect((await rootBundle.load('assets/voice/$l/run.mp3')).lengthInBytes, greaterThan(50000));
    }
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('शीर्ष पट्टी: भाषा और थीम', (t) async {
    final st = await open();
    fill(st);
    await show(t, st);
    await tap(t, key('lang_en'));
    expect([st.lang, find.text('Physical')], ['en', findsWidgets]);
    await tap(t, key('hd_look'));
    expect((st.look, Duo.light, Duo.simple), ('light', true, false));
    await tap(t, key('hd_look'));
    expect((st.look, Duo.light, Duo.simple), ('white', true, true));
    await tap(t, key('hd_look'));
    expect((st.look, Duo.light), ('dark', false));
  });

  testWidgets('मेनू: हर चीज़', (t) async {
    final st = await open();
    fill(st);
    await show(t, st);
    Future<void> menu() => tap(t, key('hd_menu'));
    await menu();
    expect(find.text('v$kAppVersion'), findsOneWidget);
    await tap(t, find.descendant(of: key('m_look'), matching: key('slab_light')));
    expect(st.look, 'light');
    await tap(t, find.descendant(of: key('m_lang'), matching: key('slab_en')));
    expect(st.lang, 'en');
    await tap(t, find.descendant(of: key('m_lang'), matching: key('slab_hi')));
    await tap(t, find.descendant(of: key('m_sound'), matching: key('slab_false')));
    expect(st.sound, isFalse);

    await tap(t, key('m_me'));
    expect(find.byType(ProfileScreen), findsOneWidget);
    await t.enterText(key('pf_name'), 'सुनील');
    await tap(t, key('exam_daroga'));
    await tap(t, key('pf_save'));
    expect([find.byType(ProfileScreen), st.name, st.exams.contains('daroga')], [findsNothing, 'सुनील', false]);
    expect(home(t).exams, isNot(contains(PetExam.daroga)));

    await menu();
    await tap(t, key('m_about'));
    expect(find.byType(AboutScreen), findsOneWidget);
    expect(find.text('v$kAppVersion'), findsOneWidget);
    expect(find.text('अंक अभ्यास का अनुमान हैं, सरकारी नतीजा नहीं'), findsOneWidget);
    for (final f in features) {
      expect(find.text(f.$2, skipOffstage: false), findsOneWidget);
    }
    await t.scrollUntilVisible(find.text('alfaacademy.in'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('ALFA ACADEMY'), findsOneWidget);
    // न फ़ोन नंबर, न डाउनलोड का पता
    for (final x in t.widgetList<Text>(find.byType(Text, skipOffstage: false))) {
      expect(RegExp(r'\d{6,}|http|\.apk').hasMatch(x.data ?? ''), isFalse, reason: x.data);
    }
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await settle(t);

    await menu();
    await tap(t, key('m_backup'));
    expect(key('bk_export'), findsOneWidget);
    expect(key('bk_import'), findsOneWidget);
    await t.tapAt(const Offset(180, 40));
    await settle(t);

    // मिटाना: "नहीं" पर कुछ नहीं, "हाँ" पर सब
    await menu();
    await tap(t, key('m_wipe'));
    await tap(t, key('confirm_no'));
    expect(st.physical.pet.length, 4);
    File('${tmp.path}/ALFA_Physical_sipahi_x.png').writeAsStringSync('x');
    await menu();
    await tap(t, key('m_wipe'));
    await t.tap(key('confirm_yes'));
    await real(t, () => !File('${tmp.path}/ALFA_Physical_sipahi_x.png').existsSync());
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect([st.physical.pet, st.name, st.exams, st.look], [isEmpty, '', isEmpty, 'light']);
    expect(st.store.read(Store.logKey), isNull);
  });

  testWidgets('बैकअप: भेजना → सब मिटाना → वापस लाना = सब जैसा था; ग़लत फ़ाइल और "नहीं" पर कुछ न बदले', (t) async {
    final st = await open();
    fill(st, look: 'light');
    st.setSound(false);
    const rel = 'physical_photos/sipahi/high_jump/2026-12-29_1.jpg';
    File('${tmp.path}/$rel')
      ..createSync(recursive: true)
      ..writeAsBytesSync(pixel);
    st.physical.addPhoto(PhotoRef(exam: PetExam.sipahi, event: PetEvent.highJump, date: DateTime(2026, 12, 29), path: rel));
    final before = (jsonEncode(st.toJson()), jsonEncode(st.physical.toJson()));
    await show(t, st);

    Future<void> backup(String which) async {
      await tap(t, key('hd_menu'));
      await tap(t, key('m_backup'));
      await t.tap(key(which));
      await t.pump();
    }

    await backup('bk_export');
    await real(t, () => shared.isNotEmpty);
    final sent = shared.single.$1.single;
    expect((sent.path.split('/').last, sent.mimeType), ('ALFA_Physical_backup_2026-12-31.json', 'application/json'));
    final kept = File('${tmp.path}/मेरा बैकअप.json')..writeAsBytesSync(File(sent.path).readAsBytesSync());

    // ग़लत फ़ाइलें: न चले, न कुछ बदले
    final good = jsonDecode(kept.readAsStringSync()) as Map<String, dynamic>;
    final bad = [
      'कुछ और',
      '{}',
      jsonEncode({...good, 'app': 'x'}),
      jsonEncode({...good, 'format': 9}),
      jsonEncode({...good, 'log': {...good['log'] as Map, 'pet': [{'date': 'कल'}]}}),
      jsonEncode({...good, 'files': [{'path': '../shared_prefs/x.jpg', 'data': ''}]}),
    ];
    for (final (i, b) in bad.indexed) {
      final f = File('${tmp.path}/bad$i.json')..writeAsStringSync(b);
      await t.runAsync(() async => expectLater(Backup.read(f.path), throwsA(anything), reason: '$i'));
    }
    Backup.pick = () async => XFile('${tmp.path}/bad1.json');
    await backup('bk_import');
    await real(t, () => find.textContaining('सही बैकअप फ़ाइल नहीं').evaluate().isNotEmpty);
    expect(jsonEncode(st.physical.toJson()), before.$2);
    await t.pump(const Duration(seconds: 6));
    await settle(t);

    // सब मिटाया
    await t.runAsync(st.wipe);
    await settle(t);
    expect(File('${tmp.path}/$rel').existsSync(), isFalse);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    // दूसरा डेटा, फिर वापस लाना
    st.setProfile(name: 'कोई और', gender: 'F', exams: ['agniveer']);
    await settle(t);
    Backup.pick = () async => XFile(kept.path);
    await backup('bk_import');
    await real(t, () => key('confirm_yes').evaluate().isNotEmpty);
    expect(find.textContaining('4 दिन का अभ्यास, 1 दौड़, 1 फ़ोटो'), findsOneWidget);
    await tap(t, key('confirm_no'));
    expect(st.name, 'कोई और');
    await backup('bk_import');
    await real(t, () => key('confirm_yes').evaluate().isNotEmpty);
    await t.tap(key('confirm_yes'));
    await real(t, () => st.name == 'राहुल कुमार' && !Directory('${tmp.path}/restore_old').existsSync());
    Map<String, dynamic> noNotif(String s) => (jsonDecode(s) as Map<String, dynamic>)..remove('notif');
    expect(jsonEncode(st.toJson()), before.$1);
    expect(noNotif(jsonEncode(st.physical.toJson())), noNotif(before.$2));
    expect(File('${tmp.path}/$rel').readAsBytesSync(), pixel);
    // दोबारा खोलने पर भी, और पन्ने पर भी
    expect(jsonEncode((await open()).toJson()), before.$1);
    expect((home(t).exam, home(t).petHistory.length, home(t).photos.length), (PetExam.sipahi, 4, 1));
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('शेयर: रिपोर्ट PNG और PDF, दौड़ का चित्र; साथ का पाठ ALFA फ़िज़िकल का', (t) async {
    final st = await open();
    fill(st);
    await show(t, st);
    final h = home(t);
    Future<List<int>> go(void Function() f, String name, String mime) async {
      shared.clear();
      f();
      await real(t, () => shared.isNotEmpty);
      final x = shared.single.$1.single;
      expect((x.path.split('/').last, x.mimeType), (name, mime));
      expect(shared.single.$2, allOf(contains('ALFA फ़िज़िकल'), isNot(contains('OPrep'))));
      return File(x.path).readAsBytesSync();
    }

    final png = await go(() => h.onShareReport!(PetExam.sipahi, ReportFormat.png), 'ALFA_Physical_sipahi_2026-12-31.png', 'image/png');
    expect(png.take(4), [0x89, 0x50, 0x4E, 0x47]);
    final pdf = await go(() => h.onShareReport!(PetExam.sipahi, ReportFormat.pdf), 'ALFA_Physical_sipahi_2026-12-31.pdf', 'application/pdf');
    expect(latin1.decode(pdf.sublist(0, 8)), '%PDF-1.4');
    final card = await go(() => h.onShareRun!(st.physical.runs.single), 'ALFA_Run_sipahi_2026-12-30.png', 'image/png');
    final d = ByteData.sublistView(Uint8List.fromList(card));
    expect((d.getUint32(16), d.getUint32(20)), (1080, 1920));

    // गड़बड़ी: कुछ शेयर नहीं, संदेश दिखे
    PhysicalShare.tempDir = () async => throw const FileSystemException('x');
    shared.clear();
    h.onShareRun!(st.physical.runs.single);
    await real(t, () => find.text(const PStrings('hi').t('rc_failed')).evaluate().isNotEmpty);
    expect(shared, isEmpty);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('फ़ोटो: कैमरा, रद्द, मना, शेयर, हटाना, बीच में बंद हुआ कैमरा', (t) async {
    final st = await open();
    fill(st);
    final p = st.physical;
    File shot(String n) => File('${tmp.path}/$n.jpg')..writeAsBytesSync(pixel);
    p.setPendingPhoto(PhotoRef(exam: PetExam.sipahi, event: PetEvent.highJump, date: DateTime(2026, 12, 18), path: ''));
    PhysicalPhotos.lost = () async => XFile(shot('lost').path);
    await show(t, st);
    await real(t, () => p.photos.length == 1);
    expect((p.pendingPhoto, p.photos.single.path), (null, 'physical_photos/sipahi/high_jump/2026-12-18_1.jpg'));

    Future<void> add(String from) async {
      home(t).onAddPhoto!(PetExam.sipahi, PetEvent.highJump);
      await settle(t);
      await tap(t, find.text(from));
    }

    PhysicalPhotos.pick = (_) async => null;
    await add('कैमरा');
    expect((p.photos.length, p.pendingPhoto), (1, null));
    PhysicalPhotos.pick = (_) async => throw PlatformException(code: 'camera_access_denied');
    await add('कैमरा');
    expect(find.textContaining('कैमरा नहीं खुला'), findsOneWidget);
    ImageSource? asked;
    PhysicalPhotos.pick = (s) async {
      asked = s;
      return XFile(shot('new').path);
    };
    await add('गैलरी');
    await real(t, () => p.photos.length == 2);
    await real(t, () => !File('${tmp.path}/new.jpg').existsSync());
    expect(asked, ImageSource.gallery);
    final mine = home(t).photos.last;
    expect(File(mine.path).existsSync(), isTrue);
    home(t).onSharePhoto!(mine);
    await settle(t);
    expect(shared.single.$1.single.path, mine.path);
    home(t).onDeletePhoto!(mine);
    await real(t, () => !File(mine.path).existsSync());
    expect(p.photos.length, 1);
    await t.pump(const Duration(seconds: 6));
  });
}
