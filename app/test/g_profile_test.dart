// खंड G (फ़ोन-जाँच 3, निदेशक 20 दिसं) — MY PROFILE: बीच में बड़ा "MY PROFILE", अपनी फ़ोटो (काटकर, 18+ हों तो दोस्तों को भी),
// सज्जा (फ़्रेम/षट्कोण-शैली/बैनर/कार्ड-रंग/उपाधि/पसंदीदा विषय/परीक्षा) जो लेवल या सिक्कों से खुले, पूर्णता-मीटर,
// साझा प्रोफ़ाइल पन्ने (person_sheet) में भी वही। निजता: सज्जा कभी server पर नहीं; फ़ोटो केवल 18+ की और केवल आपसी दोस्तों को।
// चलाएँ: flutter test test/g_profile_test.dart   (goldens: --update-goldens → test/goldens/g_profile/, gitignored)
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/photo_service.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile_look.dart';
import 'package:oprep/screens/onboarding.dart' show ProfileEditScreen;
import 'package:oprep/screens/my_profile.dart' show MyProfileBar;
import 'package:oprep/screens/person_sheet.dart';
import 'package:oprep/widgets/common.dart' show navigatorKey, page;
import 'package:oprep/widgets/photo_avatar.dart';
import 'package:oprep/widgets/player/player.dart';

import 'screens_test.dart' show seeded, app, settle, teardown, loadImages;
import 'support/test_fonts.dart';

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
  await loadAppFonts();
}

void _phone(WidgetTester t, {double w = 360, double h = 640}) {
  addTearDown(t.view.reset);
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Finder _k(String k) => find.byKey(ValueKey(k));

/// MY PROFILE की सूची का अपना Scrollable (उपाधि के TextField वाला नहीं)
Finder _list() => find.descendant(of: _k('profile_list'), matching: find.byType(Scrollable)).first;

Future<void> _shot(WidgetTester t, String name) async {
  await loadImages(t);
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/g_profile/$name.png'));
}

/// रंगीन परीक्षण-चित्र (बायाँ आधा लाल, दायाँ नीला) — JPEG
Uint8List _photo({int w = 900, int h = 600}) {
  final im = img.Image(width: w, height: h);
  for (final p in im) {
    final left = p.x < w ~/ 2;
    p
      ..r = left ? 230 : 30
      ..g = 60 + (p.y * 100 ~/ h)
      ..b = left ? 40 : 220;
  }
  return Uint8List.fromList(img.encodeJpg(im, quality: 92));
}

/// Google से जुड़ा खाता — server (MemoryDocStore) पर क्या गया, जाँच सकें
Future<(AppState, MemoryDocStore)> _signed(WidgetTester t, {String lang = 'hi'}) async {
  late MemoryDocStore db;
  final st = await seeded(t, lang: lang, cloud: (c) => CloudService(store: db = MemoryDocStore(now: c.now), auth: MemoryAuth(nextUid: 'u_me')));
  await t.runAsync(() async {
    await st.cloud.signIn();
    await st.cloud.createAccount('aarav_bihar');
  });
  return (st, db);
}

/// isolate (compute) वाले काम के लिए असली समय चलाएँ, जब तक [f] न दिखे
Future<void> _waitFor(WidgetTester t, Finder f, {int tries = 80}) async {
  for (var i = 0; i < tries && f.evaluate().isEmpty; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pump(const Duration(milliseconds: 50));
  }
  expect(f, findsWidgets);
}

Future<void> _waitUntil(WidgetTester t, bool Function() ok, {int tries = 80}) async {
  for (var i = 0; i < tries && !ok(); i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pump(const Duration(milliseconds: 50));
  }
  expect(ok(), isTrue);
}

Future<void> _tap(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) {
    // सूची में ऊपर से नीचे खोजें (lazy ListView)
    await t.drag(_list(), const Offset(0, 6000));
    await settle(t);
    await t.scrollUntilVisible(f, 200, scrollable: _list());
  }
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await settle(t);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('oprep/device'),
      (call) async => call.method == 'simCountry' ? 'in' : true,
    );
    await _fonts();
  });
  tearDown(() {
    debugPhotoPicker = null;
    PhotoPolicy.friendShare = true;
  });

  group('सज्जा का नियम', () {
    testWidgets('लेवल/सिक्कों से खुले; ख़रीद बचे सिक्कों से (रैंक नहीं घटती); उपाधि ≤ 30; इसी फ़ोन में सहेजी', (t) async {
      final st = await seeded(t);
      final look = ProfileLook.of(st);
      expect(look.frameColors, isNull, reason: 'डिफ़ॉल्ट = रैंक-रंग');
      expect(look.pick(LookGroup.frame, 'fr_gold'), isFalse, reason: 'बिना ख़रीदे नहीं');
      st.coins.spendFor('t', st.coins.balance); // बचे सिक्के 0 (कमाए 1780 = सिल्वर, index 1)
      expect(look.buy(LookGroup.frame, 'fr_gold'), 'gp_need_coins');
      expect(look.selected(LookGroup.frame), 'fr_tier');
      st.coins.earn('study5', 1000, popup: false); // कमाए 2780 → गोल्ड (index 2)
      final rank = st.coins.rankEarned;
      expect(look.buy(LookGroup.frame, 'fr_gold'), isNull);
      expect(st.coins.balance, 900);
      expect(st.coins.rankEarned, rank, reason: 'लेवल/रैंक नहीं घटे');
      expect(look.selected(LookGroup.frame), 'fr_gold');
      expect(look.frameColors, isNotNull);
      // ख़रीदा हुआ दोबारा मुफ़्त
      expect(look.pick(LookGroup.frame, 'fr_tier'), isTrue);
      expect(look.pick(LookGroup.frame, 'fr_gold'), isTrue);
      expect(st.coins.balance, 900);
      // लेवल वाला: माणिक लेवल 4 (प्लैटिनम, index 3) से; नियॉन (index 2) अब ख़रीद-योग्य
      expect(look.stateOf(LookGroup.frame, LookCatalog.find('fr_ruby')!), LookState.needLevel);
      expect(look.buy(LookGroup.frame, 'fr_ruby'), 'gp_need_level');
      expect(look.stateOf(LookGroup.frame, LookCatalog.find('fr_neon')!), LookState.buy);
      // उपाधि: एक पंक्ति, 30 अक्षर
      look.setTagline('  वर्दी\nमेरा   सपना ${'क' * 40}');
      expect(look.tagline.contains('\n'), isFalse);
      expect(look.tagline.characters.length, lessThanOrEqualTo(30));
      expect(look.tagline.startsWith('वर्दी मेरा सपना'), isTrue);
      look.pick(LookGroup.subject, 'sj_polity');
      final j = st.store.read(ProfileLook.lookKey)!;
      expect((j['sel'] as Map)['frame'], 'fr_gold');
      expect((j['sel'] as Map)['subject'], 'sj_polity');
      expect(j['owned'], contains('fr_gold'));
      // पूर्णता: उपाधि + विषय + सज्जा हो गए
      final (_, left) = look.completeness();
      expect(left, isNot(contains('gp_c_tagline')));
      expect(left, isNot(contains('gp_c_subject')));
      expect(left, isNot(contains('gp_c_look')));
      look.resetLook();
      expect(look.selected(LookGroup.frame), 'fr_tier');
      expect(look.owned, contains('fr_gold'), reason: 'ख़रीदा बना रहे');
      await teardown(t);
    });

    test('फ़ोटो काटना: चुना चौकोर → 256×256, ≤ 60 KB; बिना चुनाव बीच से', () {
      final src = _photo();
      final prep = prepareForCrop(src)!;
      expect((prep.$2, prep.$3), (900, 600));
      // बायाँ ऊपरी 300 px (लाल)
      final red = img.decodeJpg(cropAvatarSquare(CropJob(prep.$1, left: 0, top: 0, side: 300))!)!;
      expect((red.width, red.height), (256, 256));
      final p = red.getPixel(128, 128);
      expect(p.r, greaterThan(180));
      expect(p.b, lessThan(90));
      // दायाँ (नीला)
      final blue = img.decodeJpg(cropAvatarSquare(CropJob(prep.$1, left: 600, top: 0, side: 300))!)!;
      expect(blue.getPixel(128, 128).b, greaterThan(180));
      final mid = cropAvatarSquare(CropJob(prep.$1))!;
      expect(mid.length, lessThanOrEqualTo(61440));
      // बड़ा चित्र 1024 तक छोटा
      final big = prepareForCrop(_photo(w: 2400, h: 1200))!;
      expect((big.$2, big.$3), (1024, 512));
      expect(prepareForCrop(Uint8List.fromList([1, 2, 3])), isNull);
    });
  });

  group('निजता / नाबालिग-सुरक्षा', () {
    testWidgets('18+ न चुना हो: फ़ोटो केवल इसी फ़ोन में, server पर नहीं; साझा करने का बटन नहीं', (t) async {
      _phone(t);
      final (st, db) = await _signed(t);
      ProfileLook.of(st).setPhoto(cropAvatarSquare(CropJob(prepareForCrop(_photo())!.$1))!);
      Future<void> no(String why) async {
        expect(PhotoPolicy.canShare(st), isFalse, reason: why);
        expect(await shareMyPhoto(st), isNotNull, reason: why);
        expect(db.docs.keys.where((k) => k.startsWith('photo/')), isEmpty, reason: why);
      }

      st.adult = null;
      await no('पूछा ही नहीं');
      st.answerAdult(false);
      await no('"18 से कम" चुना');
      st.answerAdult(true);
      st.profile.dob = '2010-01-01';
      await no('जन्मतिथि 18 से कम');
      await t.pumpWidget(app(st, Scaffold(body: MyPhotoBox(fallback: const SizedBox()))));
      await settle(t);
      expect(_k('my_photo'), findsWidgets);
      expect(_k('ph_share'), findsNothing);
      expect(find.text(st.s.t('gp_ph_local')), findsOneWidget);
      st.profile.dob = null;
      expect(PhotoPolicy.canShare(st), isTrue);
      PhotoPolicy.friendShare = false;
      expect(PhotoPolicy.canShare(st), isFalse);
      await teardown(t);
    });

    testWidgets('18+: दोस्तों को फ़ोटो, अनजान का कार्टून; हटाएँ तो सब जगह से; 18 से कम हुए तो server से भी हटे', (t) async {
      _phone(t);
      final (st, db) = await _signed(t);
      st.answerAdult(true);
      final look = ProfileLook.of(st);
      final jpg = cropAvatarSquare(CropJob(prepareForCrop(_photo())!.$1))!;
      look.setPhoto(jpg);
      final ps = PhotoService.of(st.cloud);
      expect(MyPhotoState.of(st).shared, isFalse, reason: 'पहले से लगी फ़ोटो अपने-आप नहीं जाती');
      expect(await shareMyPhoto(st), isNull);
      expect(db.docs.containsKey('photo/u_me'), isTrue);
      expect(MyPhotoState.of(st).shared, isTrue);
      // u_b = आपसी मित्र, u_x = अनजान (दोनों की फ़ोटो server पर है)
      db.docs['photo/u_b'] = {'b': jpg, 'at': DateTime(2026)};
      db.docs['photo/u_x'] = {'b': jpg, 'at': DateTime(2026)};
      db.docs['friends/u_me/list/u_b'] = {'status': 'ok', 'username': 'priya', 'at': DateTime(2026)};
      db.docs['friends/u_me/list/u_x'] = {'status': 'out', 'username': 'xyz', 'at': DateTime(2026)};
      await t.runAsync(() => st.cloud.friends());
      expect(ps.mutual, {'u_b'});
      Widget all() => app(
            st,
            const Scaffold(
              body: Column(children: [
                PersonPhotoOr(uid: 'u_me', size: 60, fallback: SizedBox(key: ValueKey('fb_me'))),
                PersonPhotoOr(uid: 'u_b', size: 60, fallback: SizedBox(key: ValueKey('fb_friend'))),
                PersonPhotoOr(uid: 'u_x', size: 60, fallback: SizedBox(key: ValueKey('fb_x'))),
                FriendPhotoActions(uid: 'u_b', username: 'priya'),
              ]),
            ),
          );
      await t.pumpWidget(all());
      await settle(t);
      expect(_k('my_photo'), findsOneWidget);
      expect(_k('fb_friend'), findsNothing);
      expect(_k('fb_x'), findsOneWidget, reason: 'अनजान = कार्टून');
      expect(_k('ph_report'), findsOneWidget, reason: 'शिकायत का रास्ता बना रहे');
      // हटाएँ
      await removeMyPhoto(t.element(_k('fb_x')));
      await settle(t);
      expect(db.docs.containsKey('photo/u_me'), isFalse);
      expect(_k('fb_me'), findsOneWidget);
      expect(MyPhotoState.of(st).has, isFalse);
      await t.pump(const Duration(seconds: 4));
      // दोबारा भेजी, फिर जन्मतिथि से 18 से कम: अगली बार ऐप खुलते ही server से हटे, अपने फ़ोन में रहे
      look.setPhoto(jpg);
      expect(await shareMyPhoto(st), isNull);
      st.profile.dob = '2010-01-01';
      await ps.syncMine();
      expect(db.docs.containsKey('photo/u_me'), isFalse);
      expect(look.photo, isNotNull);
      await teardown(t);
    });

    testWidgets('नया फ़ोन: अपनी भेजी फ़ोटो वापस आए (एक ही बार पूछकर)', (t) async {
      final (st, db) = await _signed(t);
      st.answerAdult(true);
      final jpg = cropAvatarSquare(CropJob(prepareForCrop(_photo())!.$1))!;
      db.docs['photo/u_me'] = {'b': jpg, 'at': DateTime(2026)};
      final ps = PhotoService.of(st.cloud);
      expect(ps.mine, isNull);
      await ps.syncMine();
      expect(ps.mine, jpg);
      expect(MyPhotoState.of(st).shared, isTrue);
      await teardown(t);
    });

    testWidgets('बिना Google खाते: फ़ोटो लगे और PlayerBadge(isMe) में दिखे; दूसरे का बैज कार्टून', (t) async {
      _phone(t);
      final st = await seeded(t);
      ProfileLook.of(st).setPhoto(cropAvatarSquare(CropJob(prepareForCrop(_photo())!.$1))!);
      await t.pumpWidget(app(
        st,
        Scaffold(
          body: Column(children: [
            PlayerBadge(data: PlayerBadgeData.me(st), size: PlayerBadgeSize.large),
            const PlayerBadge(data: PlayerBadgeData(name: 'priya', username: 'priya', uid: 'u_b', level: 2), size: PlayerBadgeSize.small),
          ]),
        ),
      ));
      await settle(t);
      expect(_k('my_photo'), findsOneWidget, reason: 'केवल अपने बैज में');
      await teardown(t);
    });
  });

  group('MY PROFILE पन्ना', () {
    testWidgets('शीर्षक बीच में; फ़ोटो चुनें → काटें → लगी (server पर नहीं); पट्टियाँ एक समय एक; ख़रीद; उपाधि झलक में', (t) async {
      _phone(t);
      final (st, db) = await _signed(t);
      final b0 = st.coins.balance;
      debugPhotoPicker = () async => _photo();
      await t.pumpWidget(app(st, const ProfileEditScreen()));
      await settle(t);
      // शीर्षक: "MY PROFILE", बीच में
      expect(find.text('MY PROFILE'), findsOneWidget);
      final c = t.getRect(find.text('MY PROFILE')).center.dx;
      expect((c - 180).abs(), lessThan(3));
      // फ़ोटो
      await t.tap(_k('gp_photo'));
      await _waitFor(t, _k('photo_crop'));
      await t.drag(_k('crop_viewer'), const Offset(60, 0));
      await t.pump();
      await t.tap(_k('crop_ok'));
      final look = ProfileLook.of(st);
      await _waitUntil(t, () => look.photo != null);
      await settle(t);
      expect(_k('my_photo'), findsWidgets);
      expect(db.docs.keys.where((k) => k.startsWith('photo/')), isEmpty, reason: '18+ नहीं चुना: फ़ोटो कहीं upload नहीं');
      // 18+ चुना: बटन आए, दबाने पर दोस्तों को भी, और पंक्ति यही कहे
      st.answerAdult(true);
      await settle(t);
      await t.pump(const Duration(seconds: 4));
      await t.tap(_k('gp_photo_share'));
      await settle(t);
      expect(db.docs.containsKey('photo/u_me'), isTrue);
      expect(find.text(st.s.t('gp_ph_note_shared')), findsOneWidget);
      expect(_k('gp_photo_share'), findsNothing);
      await t.pump(const Duration(seconds: 4));
      expect(_k('gp_photo_remove'), findsOneWidget);
      // पट्टियाँ: एक समय एक
      await _tap(t, _k('gp_sec_frame'));
      expect(_k('gp_panel_frame'), findsOneWidget);
      await _tap(t, _k('gp_sec_banner'));
      expect(_k('gp_panel_frame'), findsNothing);
      expect(_k('gp_panel_banner'), findsOneWidget);
      // लेवल वाला बंद → संदेश
      await _tap(t, _k('gp_opt_bn_fire'));
      expect(look.selected(LookGroup.banner), 'bn_night');
      expect(find.text(st.s.f('gp_need_level', {'n': 4})), findsOneWidget);
      await t.pump(const Duration(seconds: 4)); // संदेश हटे
      // सिक्कों से ख़रीद (पुष्टि के साथ)
      await _tap(t, _k('gp_opt_bn_ocean'));
      expect(find.text(st.s.f('gp_buy_q', {'n': 250})), findsOneWidget);
      await t.tap(find.text(st.s.t('gp_buy')).last);
      await settle(t);
      expect(look.selected(LookGroup.banner), 'bn_ocean');
      expect(st.coins.balance, b0 - 250);
      await t.pump(const Duration(seconds: 4)); // संदेश हटे
      // उपाधि
      await _tap(t, _k('gp_sec_tagline'));
      await t.enterText(_k('gp_tagline'), 'वर्दी मेरा सपना');
      await settle(t);
      expect(look.tagline, 'वर्दी मेरा सपना');
      await t.drag(_list(), const Offset(0, 4000)); // ऊपर की झलक
      await settle(t);
      expect(_k('gp_tagline_view'), findsOneWidget);
      // परीक्षा छिपाएँ
      expect(_k('gp_exam_view'), findsOneWidget);
      await _tap(t, _k('gp_sec_exam'));
      await _tap(t, _k('gp_exam_hide'));
      expect(look.showExam, isFalse);
      await t.drag(_list(), const Offset(0, 4000));
      await settle(t);
      expect(_k('gp_exam_view'), findsNothing);
      // सार्वजनिक प्रोफ़ाइल में सज्जा का कोई खाना नहीं (नियम मना करते हैं)
      final pub = db.docs['users/u_me'] ?? const {};
      for (final k in ['look', 'tagline', 'banner', 'frame', 'photo']) {
        expect(pub.containsKey(k), isFalse, reason: k);
      }
      await teardown(t);
    });
  });

  testWidgets('फ़ॉर्म में नाम बदलकर ऊपर सज्जा तक जाएँ — बदलाव न खोए, सहेजने पर जाँच भी चले', (t) async {
    _phone(t);
    final st = await seeded(t);
    await t.pumpWidget(app(st, const Scaffold()));
    navigatorKey.currentState!.push(page(const ProfileEditScreen()));
    await settle(t);
    await t.scrollUntilVisible(_k('pf_name'), 300, scrollable: _list());
    await t.enterText(_k('pf_name'), 'नया नाम');
    await t.drag(_list(), const Offset(0, 6000)); // सबसे ऊपर
    await settle(t);
    await _tap(t, _k('gp_sec_frame'));
    await t.tap(_k('prof_save'));
    await settle(t);
    expect(st.profile.name, 'नया नाम');
    expect(find.byType(ProfileEditScreen), findsNothing);
    await teardown(t);
  });

  // ============================================================== goldens (प्रमाण-चित्र)
  for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
    final tag = '${lang}_${w.toInt()}';
    testWidgets('$tag MY PROFILE — goldens', (t) async {
      _phone(t, w: w);
      final (st, _) = await _signed(t, lang: lang);
      st.answerAdult(true);
      st.coins.earn('study5', 2400, popup: false);
      final look = ProfileLook.of(st);
      await t.runAsync(() async => look.setPhoto(cropAvatarSquare(CropJob(prepareForCrop(_photo())!.$1, left: 150, top: 0, side: 600))!));
      look
        ..buy(LookGroup.frame, 'fr_tiranga')
        ..buy(LookGroup.banner, 'bn_army')
        ..buy(LookGroup.hexStyle, 'hx_glow')
        ..pick(LookGroup.subject, 'sj_polity')
        ..setTagline(st.s.t('gp_tag_p1'));
      await t.pumpWidget(app(st, const ProfileEditScreen()));
      await settle(t);
      await _shot(t, '${tag}_1_top');
      await _tap(t, _k('gp_sec_frame'));
      await t.scrollUntilVisible(_k('gp_panel_frame'), 200, scrollable: _list());
      await t.drag(_list(), const Offset(0, -60));
      await _shot(t, '${tag}_2_custom');
      if (tag == 'hi_360') {
        await _tap(t, _k('gp_sec_tagline'));
        // ऊपर की खुली पट्टी बंद हुई — नई खुली पट्टी ऊपर छिपे नहीं
        expect(t.getRect(_k('gp_sec_tagline')).top, greaterThanOrEqualTo(MyProfileBar.height - 1));
        await _shot(t, '${tag}_3_tagline');
        // बिना सज्जा (नया छात्र) — डिफ़ॉल्ट रूप
        look.resetLook();
        look.removePhoto();
        await t.pumpWidget(const SizedBox());
        await t.pump();
        await t.pumpWidget(app(st, const ProfileEditScreen()));
        await settle(t);
        await _shot(t, '${tag}_4_default');
        // काटने का पन्ना
        debugPhotoPicker = () async => _photo();
        await t.tap(_k('gp_photo'));
        await _waitFor(t, _k('photo_crop'));
        await _shot(t, '${tag}_5_crop');
        await t.tap(_k('crop_cancel'));
        await settle(t);
      }
      await teardown(t);
    });
  }

  testWidgets('hi_360 साझा प्रोफ़ाइल पन्ना (अपना) — वही सज्जा, golden', (t) async {
    _phone(t);
    final (st, _) = await _signed(t);
    st.coins.earn('study5', 2400, popup: false);
    final look = ProfileLook.of(st);
    await t.runAsync(() async => look.setPhoto(cropAvatarSquare(CropJob(prepareForCrop(_photo())!.$1))!));
    look
      ..buy(LookGroup.frame, 'fr_sky')
      ..buy(LookGroup.banner, 'bn_ocean')
      ..pick(LookGroup.subject, 'sj_history')
      ..setTagline(st.s.t('gp_tag_p3'));
    final d = PersonData(profile: PublicProfile(uid: 'u_me', username: 'aarav_bihar', district: 'पूर्णिया', state: 'बिहार', exams: const ['sipahi'], level: st.coins.levelIndex, earned: 2400, streak: 6));
    await t.pumpWidget(app(st, PlayerProfilePage(uid: 'u_me', data: d)));
    await settle(t);
    expect(_k('gp_tagline_view'), findsOneWidget);
    expect(_k('ps_edit_profile'), findsOneWidget);
    expect(_k('ps_photo_local'), findsOneWidget);
    await _shot(t, 'hi_360_6_person_me');
    await _tap(t, _k('ps_edit_profile'));
    expect(find.byType(ProfileEditScreen), findsOneWidget);
    await teardown(t);
  });
}
