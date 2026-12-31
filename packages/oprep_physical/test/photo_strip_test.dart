// फ़ोटो डायरी: कब दिखे, तुलना, callbacks, हटाना, फ़ाइल न मिले तो, और छोटे फ़ोन पर कोई overflow नहीं। शेयर की शीट भी।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_style/oprep_style.dart' show Duo;

import 'support.dart';

const m = PetGender.male;
final today = DateTime(2026, 12, 27, 9);

final entries = [
  for (final (d, run, hj, sp) in [(13, 352, 48, 198), (15, 338, 49, 206), (18, 343, 50, 210), (21, 333, 51, 214), (24, 322, 52, 221), (26, 316, 53, 224)])
    PetTestEntry(date: DateTime(2026, 12, d), exam: PetExam.sipahi, gender: m, results: PetResults(runSeconds: run.toDouble(), highJumpInches: hj, shotPutInches: sp)),
];
PhotoRef photo(int day, {PetEvent e = PetEvent.highJump, PetExam x = PetExam.sipahi, int n = 1}) =>
    PhotoRef(exam: x, event: e, date: DateTime(2026, 12, day), path: '/none/${x.id}_${e.id}_${day}_$n.jpg');

/// बना हुआ नमूना चित्र: दिन के हिसाब से आसमान और छलाँग की ऊँचाई अलग
class _Scene extends CustomPainter {
  _Scene(this.day);
  final int day;
  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height, r = Offset.zero & z;
    final sky = [Colors.indigo, Colors.deepOrange, Colors.teal, Colors.blue][day % 4];
    c.drawRect(r, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [sky.shade700, Colors.orange.shade200]).createShader(r));
    c.drawCircle(Offset(w * .78, h * .3), w * .1, Paint()..color = Colors.white70);
    c.drawRect(Rect.fromLTWH(0, h * .72, w, h), Paint()..color = Colors.brown.shade700);
    final bar = h * (.62 - day * .005);
    final post = Paint()
      ..color = Colors.white
      ..strokeWidth = w * .02;
    c.drawLine(Offset(w * .15, bar - 8), Offset(w * .15, h * .76), post);
    c.drawLine(Offset(w * .85, bar - 8), Offset(w * .85, h * .76), post);
    c.drawLine(Offset(w * .15, bar), Offset(w * .85, bar), post..color = Colors.red);
    final body = Paint()
      ..color = Colors.black87
      ..strokeWidth = w * .07
      ..strokeCap = StrokeCap.round;
    final o = Offset(w * .48, bar - h * .13);
    c.drawCircle(o + Offset(w * .16, -h * .08), w * .055, body);
    c.drawLine(o, o + Offset(w * .13, -h * .04), body);
    c.drawLine(o, o + Offset(-w * .2, h * .02), body);
    c.drawLine(o, o + Offset(-w * .1, h * .07), body);
  }

  @override
  bool shouldRepaint(_Scene o) => o.day != day;
}

Widget sample(BuildContext c, PhotoRef p, BoxFit fit) => SizedBox.expand(child: CustomPaint(painter: _Scene(p.date.day)));

void size(WidgetTester t, double w, double h) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

Widget app(Widget home, {double scale = 1}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: physicalTheme(),
      builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true), child: w!),
      home: home,
    );

void main() {
  setUpAll(loadFonts);

  final added = <(PetExam, PetEvent)>[];
  final deleted = <PhotoRef>[], shared = <PhotoRef>[];
  setUp(() {
    added.clear();
    deleted.clear();
    shared.clear();
  });

  Widget home(List<PhotoRef> photos, {bool on = true, String lang = 'hi', PhotoBuilder? builder = sample, List<PetTestEntry>? log}) => PhysicalHome(
        exam: PetExam.sipahi,
        gender: m,
        lang: lang,
        now: today,
        showAppBar: true,
        petHistory: log ?? entries,
        onShareReport: (_, _) {},
        photos: photos,
        onAddPhoto: on ? (e, ev) => added.add((e, ev)) : null,
        onDeletePhoto: on ? deleted.add : null,
        onSharePhoto: on ? shared.add : null,
        photoBuilder: builder,
      );

  Future<void> open(WidgetTester t, [PetEvent e = PetEvent.highJump]) async {
    final head = find.byKey(ValueKey('ph_striphead_sipahi_${e.id}'));
    await t.scrollUntilVisible(head, 150, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(head);
    await t.pumpAndSettle();
    await press(t, head);
    await t.pumpAndSettle();
  }

  Finder section([PetEvent e = PetEvent.highJump]) => find.byKey(ValueKey('ph_photos_sipahi_${e.id}'));
  final compare = find.byKey(const ValueKey('ph_compare'));
  String line(WidgetTester t) => t.widget<Text>(find.byKey(const ValueKey('ph_compare_line'))).data!;

  testWidgets('callback न हो तो हिस्सा नहीं; दौड़ में कभी नहीं', (t) async {
    size(t, 360, 2600);
    await pumpHome(t, app(home([photo(13), photo(26)], on: false)));
    await open(t);
    expect(find.text('फ़ोटो डायरी'), findsNothing);
    await pumpHome(t, app(home([photo(13), photo(26)])));
    await t.pumpAndSettle();
    expect(section(), findsOneWidget);
    await open(t, PetEvent.run);
    expect(find.text('फ़ोटो डायरी'), findsNothing);
  });

  testWidgets('0, 1, 3 फ़ोटो: तुलना दो से; नई पहले; केवल इसी स्पर्धा और परीक्षा की', (t) async {
    size(t, 420, 2800);
    await pumpHome(t, app(home([photo(20, e: PetEvent.shotPut), photo(20, x: PetExam.daroga)])));
    await open(t);
    expect(section(), findsOneWidget);
    expect(find.byKey(const ValueKey('ph_add_photo')), findsOneWidget);
    expect(find.byWidgetPredicate((w) => '${w.key}'.contains('ph_photo_')), findsNothing);
    expect(compare, findsNothing);
    expect(find.textContaining('फ़ोटो इसी फ़ोन में रहती है'), findsOneWidget);
    await press(t, find.byKey(const ValueKey('ph_add_photo')));
    expect(added, [(PetExam.sipahi, PetEvent.highJump)]);

    await pumpHome(t, app(home([photo(13)])));
    expect(compare, findsNothing);
    expect(find.byKey(ValueKey('ph_photo_${photo(13).path}')), findsOneWidget);

    await pumpHome(t, app(home([photo(13), photo(26), photo(21)])));
    await t.pumpAndSettle();
    expect(compare, findsOneWidget);
    expect(line(t), '13 दिन में 5 इंच ज़्यादा');
    double x(int d) => t.getTopLeft(find.byKey(ValueKey('ph_photo_${photo(d).path}'))).dx;
    expect(x(26) < x(21), isTrue);
    await golden(section(), 'P_section');
  });

  testWidgets('तुलना सच बोलती है: कम, बराबर, बिना नाप, एक ही दिन', (t) async {
    size(t, 360, 2800);
    PetTestEntry e(int d, int hj) => PetTestEntry(date: DateTime(2026, 12, d), exam: PetExam.sipahi, gender: m, results: PetResults(highJumpInches: hj));
    Future<void> show(List<PetTestEntry> log, List<PhotoRef> p) async {
      await pumpHome(t, app(home(p, log: log)));
      await t.pumpAndSettle();
    }

    await show([e(10, 53), e(20, 50)], [photo(10), photo(20)]);
    await open(t);
    expect(line(t), '10 दिन में 3 इंच कम');
    await show([e(10, 53), e(20, 53)], [photo(10), photo(20)]);
    expect(line(t), '10 दिन में कोई बदलाव नहीं');
    await show([e(10, 53)], [photo(10), photo(20)]);
    expect(line(t), 'दोनों दिन की नाप दर्ज हो, तब फ़र्क दिखेगा');
    expect(find.text('नाप दर्ज नहीं'), findsNWidgets(2)); // तुलना और पट्टी
    await show([e(20, 53)], [photo(20), photo(20, n: 2)]);
    expect(line(t), 'दोनों फ़ोटो एक ही दिन की हैं');
  });

  testWidgets('पूरी फ़ोटो: शेयर, हटाने से पहले वहीं पूछना', (t) async {
    size(t, 320, 640);
    await pumpHome(t, app(home([photo(13), photo(26)]), scale: 1.3));
    await open(t);
    final tile = find.byKey(ValueKey('ph_photo_${photo(26).path}'));
    await t.ensureVisible(tile);
    await t.pumpAndSettle();
    await press(t, tile);
    await t.pumpAndSettle();
    expect(find.text('ऊँची कूद · 26 दिस'), findsOneWidget);
    expect(find.text('4 फ़ीट 5 इंच'), findsOneWidget);
    await golden(find.byType(MaterialApp), 'P_full');
    await press(t, find.text('Drive में सहेजें / शेयर'));
    expect(shared, [photo(26)]);
    await press(t, find.text('फ़ोटो हटाएँ'));
    await t.pumpAndSettle();
    await press(t, find.text('रहने दें'));
    await t.pumpAndSettle();
    expect(deleted, isEmpty);
    await press(t, find.text('फ़ोटो हटाएँ'));
    await t.pumpAndSettle();
    await press(t, find.text('हटाएँ'));
    await t.pumpAndSettle();
    expect(deleted, [photo(26)]);
    expect(find.text('ऊँची कूद · 26 दिस'), findsNothing);
  });

  testWidgets('फ़ाइल न मिले: सादी जगह, शेयर नहीं, हटा सकते हैं', (t) async {
    size(t, 360, 900);
    await pumpHome(t, app(home([photo(26)], builder: null)));
    await open(t);
    final tile = find.byKey(ValueKey('ph_photo_${photo(26).path}'));
    await t.ensureVisible(tile);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pumpAndSettle();
    expect(find.descendant(of: tile, matching: find.byIcon(Icons.image_not_supported_outlined)), findsOneWidget);
    await press(t, tile);
    await t.pumpAndSettle();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pumpAndSettle();
    expect(find.textContaining('यह फ़ोटो फ़ोन में नहीं मिली'), findsOneWidget);
    expect(find.text('Drive में सहेजें / शेयर'), findsNothing);
    await press(t, find.text('फ़ोटो हटाएँ'));
    await t.pumpAndSettle();
    await press(t, find.text('हटाएँ'));
    await t.pumpAndSettle();
    expect(deleted, [photo(26)]);
  });

  for (final light in [false, true]) {
    for (final lang in ['hi', 'en']) {
      testWidgets('320×640 @1.3 ${light ? 'लाइट' : 'डार्क'} $lang: कोई overflow नहीं', (t) async {
        size(t, 320, 640);
        Duo.light = light;
        addTearDown(() => Duo.light = false);
        await pumpHome(t, app(home([photo(13), photo(21), photo(26)], lang: lang), scale: 1.3));
        for (final e in [PetEvent.shotPut, PetEvent.highJump]) {
          await open(t, e);
          await t.ensureVisible(section(e));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        }
        if (lang == 'hi' && !light) await golden(find.byType(MaterialApp), 'P_320');
        if (lang == 'hi' && light) await golden(find.byType(MaterialApp), 'P_320_light');
      });
    }
  }

  for (final light in [false, true]) {
    testWidgets('चित्र: फ़ोटो डायरी 360×800 ${light ? 'लाइट' : 'डार्क'}', (t) async {
      size(t, 360, 800);
      Duo.light = light;
      addTearDown(() => Duo.light = false);
      await pumpHome(t, app(home([photo(13), photo(21), photo(26)])));
      await open(t);
      await t.ensureVisible(section());
      await t.pumpAndSettle();
      await golden(find.byType(MaterialApp), light ? 'P_light' : 'P_dark');
    });
  }

  testWidgets('शेयर की शीट: दो रास्ते', (t) async {
    for (final (w, h, scale, name) in [(360.0, 800.0, 1.0, 'P_share'), (320.0, 640.0, 1.3, 'P_share_320')]) {
      size(t, w, h);
      await pumpHome(t, app(home(const []), scale: scale));
      await t.scrollUntilVisible(find.text('शेयर'), 150, scrollable: find.byType(Scrollable).first);
      await t.pumpAndSettle();
      await press(t, find.text('शेयर'));
      await t.pumpAndSettle();
      expect(find.text('चित्र (PNG)'), findsOneWidget);
      expect(find.text('PDF'), findsOneWidget);
      await golden(find.byType(MaterialApp), name);
      Navigator.of(t.element(find.text('PDF'))).pop();
      await t.pumpAndSettle();
    }
  });

  testWidgets('कैमरा/गैलरी चुनना', (t) async {
    size(t, 320, 640);
    final got = <bool?>[];
    await t.pumpWidget(app(Builder(
        builder: (c) => Scaffold(body: TextButton(onPressed: () async => got.add(await showPhotoSourceSheet(c, lang: 'hi', date: today)), child: const Text('x')))),
        scale: 1.3));
    for (final l in ['कैमरा', 'गैलरी']) {
      await press(t, find.text('x'));
      await t.pumpAndSettle();
      if (l == 'कैमरा') await golden(find.byType(MaterialApp), 'P_source');
      await press(t, find.text(l));
      await t.pumpAndSettle();
    }
    expect(got, [true, false]);
  });

  test('PhotoRef JSON', () => expect(PhotoRef.fromJson(photo(26).toJson()), photo(26)));
}
