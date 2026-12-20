// कम्युनिटी के तीन रूप (उत्सव / नियॉन / तारामंडल) — कम्युनिटी टैब + मेरे दोस्त, 360×800, हिंदी।
// चलाएँ: flutter test --update-goldens test/comm/comm_looks_shots_test.dart  → test/comm/goldens/
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/screens/community.dart';
import 'package:oprep/screens/friends.dart';
import 'package:oprep/widgets/community_ui.dart';

import 'comm_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await commFonts();
  });
  final only = Platform.environment['LOOK'];
  for (final look in CommLook.values) {
    if (only != null && only != look.name) continue;
    testWidgets('${look.name} community + friends', (t) async {
      commLook = look;
      commPhone(t);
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
