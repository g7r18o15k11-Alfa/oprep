import 'dart:io';

import 'package:alfa_physical/app_state.dart';
import 'package:alfa_physical/main.dart';
import 'package:alfa_physical/menu.dart';
import 'package:alfa_physical/photos.dart';
import 'package:alfa_physical/share.dart';
import 'package:alfa_physical/store.dart';
import 'package:alfa_physical/voice.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_style/oprep_style.dart' show Duo;
import 'package:share_plus/share_plus.dart' show XFile;
import 'package:shared_preferences/shared_preferences.dart';

/// "आज" (टेस्ट की घड़ी)
final today = DateTime(2026, 12, 31, 7, 30);

/// असली फ़ॉन्ट, ताकि नाप और चित्र ऐप जैसे हों
Future<void> loadFonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(file('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(file('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(file('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(file('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final artifacts = File(Platform.resolvedExecutable).parent.parent.parent.path;
  await (FontLoader('MaterialIcons')..addFont(file('$artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
}

/// हर टेस्ट का अपना folder; शेयर की चीज़ें [shared] में
late Directory tmp;
final shared = <(List<XFile>, String)>[];

class _Quiet extends Guide {
  @override
  Future<void> play(String id, String lang) async {}
  @override
  Future<void> stop() async {}
}

void setUpApp() {
  setUpAll(loadFonts);
  setUpAll(() => RuleBook.load(File('assets/rules/pet_rules.json').readAsStringSync()));
  setUp(() {
    Guide.instance = _Quiet();
    tmp = Directory.systemTemp.createTempSync('alfa_physical');
    PhysicalPhotoFiles.documents = () async => tmp;
    PhysicalShare.tempDir = () async => tmp;
    shared.clear();
    shareFiles = (f, t) async => shared.add((f, t));
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() {
    Duo.light = false;
    Duo.simple = false;
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });
}

/// नई शुरुआत जैसा: वही सहेजा डेटा दोबारा पढ़ना
Future<AppState> open() async => AppState(Store(await SharedPreferences.getInstance()), clock: () => today);

RunSession run(int day, int sec) => RunSession(
    startedAt: DateTime(2026, 12, day, 6, 15),
    exam: PetExam.sipahi,
    gender: PetGender.male,
    targetMeters: 1609.344,
    distanceMeters: 1609.344,
    elapsedMs: sec * 1000,
    reachedTarget: true,
    lapsMs: [for (var i = 1; i <= 4; i++) sec * 250 * i],
    targetSec: 300);

/// नाम और आँकड़े केवल टेस्ट के लिए
void fill(AppState st, {String lang = 'hi', String look = 'dark'}) {
  st
    ..chooseLang(lang)
    ..setLook(look)
    ..setProfile(name: lang == 'en' ? 'Rahul Kumar' : 'राहुल कुमार', gender: 'M', exams: ['sipahi', 'daroga', 'sscgd', 'homeguard']);
  for (final (d, r, hj, lj, sp) in [(13, 352, 48, 140, 198), (18, 343, 50, 146, 210), (24, 322, 52, 150, 221), (29, 316, 53, 153, 224)]) {
    st.physical.addPet(PetTestEntry(
        date: DateTime(2026, 12, d),
        exam: PetExam.sipahi,
        gender: PetGender.male,
        results: PetResults(runSeconds: r.toDouble(), highJumpInches: hj, longJumpInches: lj, shotPutInches: sp)));
  }
  st.physical
    ..addRun(run(30, 308))
    ..addWeight(WeightEntry(date: DateTime(2026, 12, 20), kg: 61))
    ..setBody(const BodyProfile(heightCm: 171, ageYears: 20))
    ..setRunTarget('sipahi_male', 290)
    ..setPetExam('sipahi')
    ..markNotifAsked();
  for (final x in AppState.allSteps) {
    st.stepDone(x);
  }
  st.markWarmed();
}

Future<void> show(WidgetTester t, AppState st, {double w = 360, double h = 800, double scale = 1}) async {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  await t.pumpWidget(AlfaPhysical(key: UniqueKey(), st: st));
  await settle(t);
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// असली फ़ाइल/चित्र का काम पूरा होने दें
Future<void> real(WidgetTester t, bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump(const Duration(milliseconds: 100));
  }
  expect(done(), isTrue);
  await settle(t);
}

Finder key(String k) => find.byKey(ValueKey(k));

Future<void> tap(WidgetTester t, Finder f) async {
  // मेनू लंबा है: नीचे की पट्टियाँ खिसकाने पर ही बनती हैं
  final menu = find.descendant(of: find.byType(AppMenu), matching: find.byType(Scrollable));
  if (f.evaluate().isEmpty && menu.evaluate().isNotEmpty) await t.scrollUntilVisible(f, 150, scrollable: menu.first);
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await settle(t);
}

/// कोई overflow नहीं, कोई अक्षर कटा या "…" नहीं, चौड़ाई से बाहर कुछ नहीं
void expectClean(WidgetTester t, String what, {Finder? within}) {
  expect(t.takeException(), isNull, reason: what);
  final w = t.view.physicalSize.width;
  final all = within == null ? find.byType(RichText) : find.descendant(of: within, matching: find.byType(RichText));
  expect(all, findsWidgets, reason: what);
  for (final e in all.evaluate()) {
    final p = e.renderObject! as RenderParagraph;
    final text = p.text.toPlainText();
    expect(p.didExceedMaxLines, isFalse, reason: '$what: $text');
    expect(text.endsWith('…'), isFalse, reason: '$what: $text');
    final r = MatrixUtils.transformRect(p.getTransformTo(null), Offset.zero & p.size);
    expect(r.left >= -1 && r.right <= w + 1, isTrue, reason: '$what: $text $r');
  }
}
