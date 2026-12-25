// निदेशक, 25 दिसं 2026: सूचना की अनुमति (पहले फ़ायदा), रोज़ पढ़ाई की याद, "ऐप बंद न हो" (केवल फ़ोन की सेटिंग खोलना)।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/notify_service.dart';
import 'package:oprep/core/study_nudge.dart';
import 'package:oprep/screens/settings.dart';
import 'package:oprep/widgets/attention_popup.dart';
import 'package:oprep/widgets/common.dart' show navigatorKey;
import 'package:oprep/widgets/study_nudge_popup.dart';

import 'screens_test.dart' show seeded, app, teardown;
import 'support/test_fonts.dart';

class _Port extends NudgePort {
  _Port();
  final calls = <String>[];
  Map<String, Object>? last;
  bool? free = false;
  @override
  Future<void> reminder(Map<String, Object> args) async => last = args;
  @override
  Future<bool?> batteryFree() async => free;
  @override
  Future<bool> openSettings(String page) async {
    calls.add(page);
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadAppFonts);
  late _Port port;
  late FakeNotifyPort nt;
  setUp(() {
    StudyNudge.port = port = _Port();
    NotifyService.port = nt = FakeNotifyPort()..perm = 'ask';
    AttentionQueue.instance = AttentionQueue();
  });

  testWidgets('क्रम: पहले सूचना, फिर बैटरी; 3 दिन का अंतर, कुल 3 बार; सब ठीक हो तो कुछ नहीं', (t) async {
    final st = await seeded(t);
    final n = StudyNudge(st);
    expect(await n.next(), NudgeKind.notify);
    n.markShown(NudgeKind.notify);
    expect(await n.next(), NudgeKind.battery);
    n.markShown(NudgeKind.battery);
    expect(await n.next(), isNull);
    Map<String, dynamic> back(int k) => {...st.store.read(StudyNudge.key)!, 'notify.at': st.now.subtract(const Duration(days: 4)).millisecondsSinceEpoch, 'notify.n': k};
    st.store.write(StudyNudge.key, back(1));
    expect(await n.next(), NudgeKind.notify);
    st.store.write(StudyNudge.key, back(3));
    expect(await n.next(), isNull, reason: '3 बार के बाद नहीं');
    st.store.write(StudyNudge.key, {});
    nt.perm = 'granted';
    port.free = true;
    expect(await n.next(), isNull);
    port.free = null;
    expect(await n.next(), isNull);
    await teardown(t);
  });

  testWidgets('याद: डिफ़ॉल्ट शाम 7 बजे, समय बदले, बंद हो; आज के मिशन बाकी → skipToday false', (t) async {
    final st = await seeded(t);
    final n = StudyNudge(st);
    await n.sync();
    expect(port.last, {'on': true, 'h': 19, 'm': 0, 'title': 'पढ़ाई का समय हो गया', 'body': 'बिहार सिपाही: आज के मिशन अभी बाकी हैं। अभी शुरू करें।', 'skipToday': false});
    expect(n.timeText, 'शाम 7:00 बजे');
    await n.setReminder(h: 6, m: 5);
    expect(n.timeText, 'सुबह 6:05 बजे');
    expect(port.last!['h'], 6);
    st.setLang('en');
    expect(n.timeText, '6:05 AM');
    await n.setReminder(on: false);
    expect(port.last, {'on': false});
    await teardown(t);
  });

  for (final (w, lang) in [(320.0, 'hi'), (360.0, 'en')]) {
    testWidgets('popup और सेटिंग $w $lang', (t) async {
      t.view.physicalSize = Size(w * 3, 700 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final st = await seeded(t, lang: lang);
      final n = StudyNudge(st);
      await t.pumpWidget(app(st, AttentionHost(navigatorKey: navigatorKey, child: const Scaffold(body: SizedBox.expand()))));
      Future<void> tick() async {
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 200));
        }
      }

      for (final (k, name) in [(NudgeKind.notify, 'notify'), (NudgeKind.battery, 'battery')]) {
        AttentionQueue.instance.show(studyNudgeItem(n, k));
        await tick();
        expect(find.text(st.s.t(k == NudgeKind.notify ? 'nud_nt_t' : 'nud_bt_t')), findsOneWidget);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/nudge/${name}_${lang}_${w.toInt()}.png'));
        await t.tap(find.text(st.s.t(k == NudgeKind.notify ? 'nud_nt_yes' : 'nud_bt_yes')));
        await tick();
      }
      expect(nt.requests, 1);
      expect(port.calls, ['app']);
      // दोबारा: Android का सवाल एक ही बार → अब सेटिंग
      await n.allowNotifications();
      expect(nt.requests, 1);
      expect(port.calls, ['app', 'notif']);
      await t.pumpWidget(app(st, const Scaffold(body: SingleChildScrollView(padding: EdgeInsets.all(12), child: ReminderSettings()))));
      await tick();
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/nudge/settings_${lang}_${w.toInt()}.png'));
      expect(t.takeException(), isNull);
      await teardown(t);
    });
  }
}
