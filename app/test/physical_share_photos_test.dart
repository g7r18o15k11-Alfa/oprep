// फ़िज़िकल: रिपोर्ट की असली PNG/PDF फ़ाइल, फ़ोटो की फ़ाइलें और PhysicalStore में उनका हिसाब।
// नीचे के नाम और आँकड़े केवल टेस्ट के लिए हैं।
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/physical_store.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/integrations.dart';
import 'package:oprep/pdf/pdf_file.dart';
import 'package:oprep/physical/physical_photos.dart';
import 'package:oprep/physical/physical_share.dart';
import 'package:oprep/widgets/share_card.dart' as sc;
import 'package:oprep_physical/oprep_physical.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show seeded, app, settle, teardown;
import 'support/test_fonts.dart';

final day = DateTime(2026, 12, 26);
final entries = [
  for (final (d, run, hj, sp) in [(13, 352, 48, 198), (18, 343, 50, 210), (24, 322, 52, 221), (26, 316, 53, 224)])
    PetTestEntry(
        date: DateTime(2026, 12, d), exam: PetExam.sipahi, gender: PetGender.male, results: PetResults(runSeconds: run.toDouble(), highJumpInches: hj, shotPutInches: sp)),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  final shared = <(List<XFile>, String)>[];
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('oprep/device'), (c) async => true);
    await loadAppFonts();
  });
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('phys');
    final docs = PhysicalPhotoFiles.documents, pick = PhysicalPhotos.pick, lost = PhysicalPhotos.lost, temp = PhysicalShare.tempDir, share = sc.shareFiles;
    PhysicalPhotoFiles.documents = () async => tmp;
    PhysicalShare.tempDir = () async => tmp;
    shared.clear();
    sc.shareFiles = (f, t) async => shared.add((f, t));
    addTearDown(() {
      PhysicalPhotoFiles.documents = docs;
      PhysicalPhotos.pick = pick;
      PhysicalPhotos.lost = lost;
      PhysicalShare.tempDir = temp;
      sc.shareFiles = share;
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });
  });

  Future<Store> store([Map<String, Object> data = const {}]) async {
    SharedPreferences.setMockInitialValues(data);
    return Store(await SharedPreferences.getInstance());
  }

  PhotoRef ref(int d, [String? path]) => PhotoRef(exam: PetExam.sipahi, event: PetEvent.highJump, date: DateTime(2026, 12, d), path: path ?? 'physical_photos/sipahi/high_jump/2026-12-${d}_1.jpg');

  test('PhysicalStore: फ़ोटो जोड़ना, हटाना, दोबारा पढ़ना', () async {
    final s = await store();
    PhysicalStore again() => PhysicalStore(s)..load();
    final p = PhysicalStore(s)
      ..addPet(entries.first)
      ..addPhoto(ref(13))
      ..addPhoto(ref(26))
      ..setPendingPhoto(ref(26, ''));
    expect(again().photos, [ref(13), ref(26)]);
    expect(again().pendingPhoto, ref(26, ''));
    p
      ..removePhoto(ref(13).path)
      ..setPendingPhoto(null);
    expect(again().photos, [ref(26)]);
    expect(again().pendingPhoto, isNull);
    expect(again().pet.length, 1);
  });

  test('पुराना JSON (बिना फ़ोटो) और ख़राब फ़ोटो-पंक्ति: अभ्यास बचा रहता है', () async {
    final old = {'pet': [for (final e in entries) e.toJson()], 'runs': <Object>[], 'weights': <Object>[], 'records': <Object>[], 'notif': true, 'petExam': 'sipahi'};
    var p = PhysicalStore(await store({PhysicalStore.key: jsonEncode(old)}))..load();
    expect((p.pet.length, p.photos.length, p.petExam, p.notifAsked), (4, 0, 'sipahi', true));
    p = PhysicalStore(await store({PhysicalStore.key: jsonEncode({...old, 'photos': [{'exam': 'zzz'}, 5, ref(26).toJson()]})}))..load();
    expect(p.pet.length, 4);
    expect(p.photos, [ref(26)]);
  });

  test('फ़ाइलें: एक दिन की कई फ़ोटो, हटाना; "सारा डेटा मिटाएँ" पर सब, दोबारा पढ़ने पर नहीं', () async {
    final src = File('${tmp.path}/a.jpg')..writeAsBytesSync([1, 2, 3]);
    Future<String> save() => PhysicalPhotoFiles.save(src, PetExam.sipahi, PetEvent.highJump, day);
    final a = await save(), b = await save();
    expect([a, b], ['physical_photos/sipahi/high_jump/2026-12-26_1.jpg', 'physical_photos/sipahi/high_jump/2026-12-26_2.jpg']);
    expect(File('${tmp.path}/$b').readAsBytesSync(), [1, 2, 3]);
    await PhysicalPhotoFiles.delete(a);
    expect(File('${tmp.path}/$a').existsSync(), isFalse);
    await PhysicalPhotoFiles.delete(a); // दोबारा: कोई गड़बड़ी नहीं
    final s = await store();
    final p = PhysicalStore(s)..addPhoto(ref(26, b));
    p.reset();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(File('${tmp.path}/$b').existsSync(), isTrue);
    await s.clearAll();
    p.reset();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(Directory('${tmp.path}/physical_photos').existsSync(), isFalse);
  });

  testWidgets('रिपोर्ट की असली PNG और PDF फ़ाइल', (t) async {
    await t.runAsync(() async {
      final d = ReportInput(exam: PetExam.sipahi, gender: PetGender.male, entries: entries, studentName: 'राहुल कुमार', date: DateTime(2026, 12, 27));
      final png = await PhysicalShare.build(d, ReportFormat.png);
      expect(png.path.split('/').last, 'ALFA_Physical_sipahi_2026-12-27.png');
      expect(png.readAsBytesSync().take(4), [0x89, 0x50, 0x4E, 0x47]);
      final pdf = await PhysicalShare.build(d, ReportFormat.pdf);
      expect(pdf.path.split('/').last, 'ALFA_Physical_sipahi_2026-12-27.pdf');
      final pages = PdfPages.open(pdf)!;
      expect(pages.count, 2);
      final im = pages.image(1);
      expect((im.w, im.h, inflateRgba(im.z).length), (1240, 1754, 1240 * 1754 * 4));
      // हाथ से जाँचने के लिए: PHYS_OUT=<folder>
      final out = Platform.environment['PHYS_OUT'];
      if (out != null) pdf.copySync('$out/${pdf.path.split('/').last}');
    });
  });

  testWidgets('दौड़ के नतीजे का चित्र: फ़ाइल का नाम, असली PNG 1080×1920; शेयर में जाता है; गड़बड़ी पर संदेश', (t) async {
    final run = RunSession(
        startedAt: DateTime(2026, 12, 27, 6, 15),
        exam: PetExam.sipahi,
        gender: PetGender.male,
        targetMeters: 1609.344,
        distanceMeters: 1609.344,
        elapsedMs: 306420,
        reachedTarget: true,
        lapsMs: const [72000, 147000, 226000, 306000],
        targetSec: 300);
    await t.runAsync(() async {
      final png = await PhysicalShare.buildRun(run, history: [run], studentName: 'मनोज कुमार', lang: 'hi');
      expect(png.path.split('/').last, 'ALFA_Run_sipahi_2026-12-27.png');
      final b = png.readAsBytesSync();
      expect(b.take(4), [0x89, 0x50, 0x4E, 0x47]);
      final bd = ByteData.sublistView(b);
      expect((bd.getUint32(16), bd.getUint32(20)), (1080, 1920));
    });
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    }))));
    Future<void> go() => PhysicalShare.shareRun(ctx, run, history: [run], studentName: '', lang: 'hi');
    await t.runAsync(go);
    await t.pump();
    expect(shared.length, 1);
    expect((shared.single.$1.single.path.split('/').last, shared.single.$1.single.mimeType, shared.single.$2), ('ALFA_Run_sipahi_2026-12-27.png', 'image/png', PStrings('hi').t('rc_text')));
    // गड़बड़ी: फ़ोल्डर नहीं मिला → कुछ शेयर नहीं होता, छात्र को संदेश दिखता है
    PhysicalShare.tempDir = () async => throw const FileSystemException('x');
    shared.clear();
    await t.runAsync(go);
    await t.pump();
    expect(shared, isEmpty);
    expect(find.text(PStrings('hi').t('rc_failed')), findsOneWidget);
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('पन्ना: शेयर की शीट से PNG; फ़ोटो जोड़ना, रद्द, मना, हटाना, बीच में बंद हुआ कैमरा', (t) async {
    addTearDown(t.view.reset);
    t.view.physicalSize = const Size(360, 3200);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final st = await seeded(t);
    st.profile.exams = ['sipahi'];
    st.currentExam = 'sipahi';
    final p = st.physical..pet = entries;
    p.setPendingPhoto(ref(18, ''));
    File shot(String n) => File('${tmp.path}/$n.jpg')..writeAsBytesSync(File('assets/icon/icon.png').existsSync() ? File('assets/icon/icon.png').readAsBytesSync() : [1]);
    PhysicalPhotos.lost = () async => XFile(shot('lost').path);

    Future<void> real() async {
      for (var i = 0; i < 14; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await t.pump(const Duration(milliseconds: 300));
      }
    }

    await t.pumpWidget(app(st, const PhysicalScreen()));
    await settle(t);
    await real();
    expect(p.pendingPhoto, isNull);
    expect([for (final x in p.photos) x.path], ['physical_photos/sipahi/high_jump/2026-12-18_1.jpg']);

    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.pump();
      await t.tap(f);
      await real();
    }

    await tap(find.byKey(const ValueKey('rd_progress')));
    await tap(find.byKey(const ValueKey('ph_striphead_sipahi_high_jump')));
    Future<void> add(String from) async {
      await tap(find.byKey(const ValueKey('ph_add_photo')));
      await tap(find.text(from));
    }

    PhysicalPhotos.pick = (_) async => null; // रद्द
    await add('कैमरा');
    expect((p.photos.length, p.pendingPhoto), (1, null));
    PhysicalPhotos.pick = (_) async => throw PlatformException(code: 'camera_access_denied');
    await add('कैमरा');
    expect(p.photos.length, 1);
    expect(find.textContaining('कैमरा नहीं खुला'), findsOneWidget);
    ImageSource? asked;
    PhysicalPhotos.pick = (s) async {
      asked = s;
      return XFile(shot('new').path);
    };
    await add('गैलरी');
    expect(asked, ImageSource.gallery);
    expect(p.photos.length, 2);
    final mine = p.photos.last;
    expect(File('${tmp.path}/${mine.path}').existsSync(), isTrue);
    expect(File('${tmp.path}/new.jpg').existsSync(), isFalse); // अस्थायी प्रति नहीं बचती
    expect(find.byKey(const ValueKey('ph_compare')), findsOneWidget);

    await tap(find.byKey(ValueKey('ph_photo_${tmp.path}/${mine.path}')));
    await tap(find.text('Drive में सहेजें / शेयर'));
    expect(shared.single.$1.single.path, '${tmp.path}/${mine.path}');
    expect(shared.single.$2, isNotEmpty);
    await tap(find.text('फ़ोटो हटाएँ'));
    await tap(find.text('हटाएँ'));
    expect(p.photos.length, 1);
    expect(File('${tmp.path}/${mine.path}').existsSync(), isFalse);

    shared.clear();
    await tap(find.text('शेयर').first);
    await tap(find.text('चित्र (PNG)'));
    for (var i = 0; i < 20 && shared.isEmpty; i++) {
      await real();
    }
    expect(shared.single.$1.single.path, contains('ALFA_Physical_sipahi_'));
    expect(shared.single.$1.single.path, endsWith('.png'));
    expect(t.takeException(), isNull);
    await teardown(t);
  });
}
