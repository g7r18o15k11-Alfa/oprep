// कम्युनिटी के तीन रूप (उत्सव / नियॉन / तारामंडल) — कम्युनिटी टैब + मेरे दोस्त, 360×800, हिंदी।
// चलाएँ: flutter test --update-goldens test/comm/comm_looks_shots_test.dart  → test/comm/goldens/
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/sync_logic.dart';
import 'package:oprep/cloud/together_service.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/engine/progress.dart';
import 'package:oprep/screens/community.dart';
import 'package:oprep/screens/friends.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/community_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_fonts.dart';

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  final mukta = FontLoader('Mukta')
    ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf'));
  await mukta.load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
}

final testNow = DateTime(2026, 12, 20, 10);
final double scale = double.tryParse(Platform.environment['SHOT_DPR'] ?? '') ?? 2.0;

void _phone(WidgetTester t, {double w = 360, double h = 800}) {
  t.view.physicalSize = Size(w * scale, h * scale);
  t.view.devicePixelRatio = scale;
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
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> shot(WidgetTester t, String name) async {
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/$name.png'));
}

Future<AppState> make(WidgetTester t, {String lang = 'hi'}) async {
  late AppState st;
  await t.runAsync(() async {
    SharedPreferences.setMockInitialValues({});
    final clock = Clock(testNow);
    final db = MemoryDocStore(now: clock.now);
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
      ..exams = ['sipahi']
      ..createdAt = '2026-11-28';
    st.currentExam = 'sipahi';
    await st.repo.manifest('sipahi');
    for (var i = 0; i < 140; i++) {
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
  return st;
}

const friends = [
  FriendRow(uid: 'f1', username: 'priya_sipahi', status: 'ok'),
  FriendRow(uid: 'f2', username: 'rohit_bpsc', status: 'ok'),
  FriendRow(uid: 'f3', username: 'neha_2026', status: 'ok'),
  FriendRow(uid: 'f4', username: 'aman_gd', status: 'ok'),
  FriendRow(uid: 'f5', username: 'sunil_daroga', status: 'in', challenge: true),
  FriendRow(uid: 'f6', username: 'kajal_ntpc', status: 'in'),
  FriendRow(uid: 'f7', username: 'vikas_123', status: 'out'),
];

Map<String, FriendStatus> statuses(DateTime now) => {
      'f1': FriendStatus(studying: true, lastActive: now.subtract(const Duration(minutes: 1)), subj: 'इतिहास', subjEn: 'History', todayMin: 70, day: dayKey(now)),
      'f2': FriendStatus(studying: true, lastActive: now.subtract(const Duration(minutes: 2)), subj: 'गणित', subjEn: 'Maths', todayMin: 40, day: dayKey(now)),
      'f3': FriendStatus(todayMin: 85, day: dayKey(now), lastActive: now.subtract(const Duration(hours: 1))),
      'f4': FriendStatus(lastActive: now.subtract(const Duration(days: 2))),
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });
  final only = Platform.environment['LOOK'];
  for (final look in CommLook.values) {
    if (only != null && only != look.name) continue;
    testWidgets('${look.name} community + friends', (t) async {
      commLook = look;
      _phone(t);
      final st = await make(t);
      final sq = [for (final f in friends.where((f) => f.status == 'ok')) (f, statuses(st.now)[f.uid])];
      await t.pumpWidget(app(st, Scaffold(backgroundColor: const Color(0xFF07090F), body: SafeArea(child: CommunityTab(phase: .35, squad: sq)))));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await shot(t, '${look.name}_01_community');
      await t.pumpWidget(app(st, FriendsScreen(initial: friends, initialStatus: statuses(st.now), phase: .35)));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await shot(t, '${look.name}_02_friends');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    });
  }
}
