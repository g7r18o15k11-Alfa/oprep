// 0.5.8 के छोटे सुझाव: (1) पाठ पर देर तक दबाना → "टेक्स्ट कॉपी नहीं कर सकते", (2) शर्तें बदलने की एक बार वाली सूचना,
// (3) Settings में सबसे नीचे "पुराना PRO कोड है?" (केवल Direct)।
// (3) PRO की पर्ची टेस्ट की चाबी से (support/pro_sign.dart)
import 'dart:io';

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/core/ai_teacher_api.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/core/trial.dart' show AccountClock;
import 'package:oprep/screens/settings.dart';
import 'package:oprep/widgets/legal_notice.dart';
import 'package:oprep/widgets/no_copy.dart';

import 'screens_test.dart' show seeded, app, settle;
import 'support/pro_sign.dart';
import 'support/test_fonts.dart';

class _Auth extends MemoryAuth implements AccountClock {
  _Auth(this.accountCreatedAt) : super(nextUid: 'u_me');
  @override
  final DateTime? accountCreatedAt;
  @override
  Future<DateTime?> serverNow() async => null;
}

Finder _k(String k) => find.byKey(ValueKey(k));

void _phone(WidgetTester t, [double w = 360]) {
  addTearDown(t.view.reset);
  t.view.physicalSize = Size(w * 3, 640 * 3);
  t.view.devicePixelRatio = 3;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    for (final (f, l) in [('Mukta', ['Regular', 'SemiBold', 'ExtraBold'])]) {
      final fl = FontLoader(f);
      for (final x in l) {
        fl.addFont(rootBundle.load('assets/fonts/$f-$x.ttf'));
      }
      await fl.load();
    }
    final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter';
    await (FontLoader('MaterialIcons')..addFont(File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytes().then(ByteData.sublistView))).load();
    await loadAppFonts();
  });
  tearDown(() => Flavor.debugOverride = null);

  testWidgets('पाठ पर देर तक दबाना: popup आए, ख़ुद हटे; टैप, स्क्रोल, लिखने का खाना, अपना long-press, छोटे बटन पर नहीं', (t) async {
    _phone(t);
    final st = await seeded(t);
    var taps = 0, longs = 0;
    const long = 'भारत का संविधान 26 जनवरी 1950 को पूरे देश में लागू हुआ था';
    await t.pumpWidget(app(
      st,
      NoCopyHint(
        child: Scaffold(
          body: ListView(children: [
            const SizedBox(height: 120),
            GestureDetector(onTap: () => taps++, child: const Text(long, key: ValueKey('txt'))),
            GestureDetector(onLongPress: () => longs++, child: const Text('$long चैट', key: ValueKey('chat'))),
            const Text('जाँचें', key: ValueKey('short')),
            TextField(key: const ValueKey('field'), controller: TextEditingController(text: long)),
            const SizedBox(height: 900),
          ]),
        ),
      ),
    ));
    await settle(t);
    final hint = _k('no_copy');
    Future<void> hold(Finder f, [int ms = 700]) async {
      final g = await t.startGesture(t.getCenter(f));
      await t.pump(Duration(milliseconds: ms));
      await g.up();
      await t.pump();
    }

    await hold(_k('txt'));
    expect(hint, findsOneWidget);
    expect(find.text('टेक्स्ट कॉपी नहीं कर सकते'), findsOneWidget);
    final r = t.getRect(hint);
    expect(r.bottom, lessThan(t.getCenter(_k('txt')).dy), reason: 'उँगली के ऊपर');
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(360));
    await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/fb058/no_copy.png'));
    await t.pump(const Duration(seconds: 2));
    expect(hint, findsNothing);

    taps = 0;
    await hold(_k('txt'), 100);
    expect(hint, findsNothing);
    expect(taps, 1, reason: 'सामान्य टैप वैसा ही');
    await hold(_k('chat'));
    expect(hint, findsNothing);
    expect(longs, 1, reason: 'जहाँ long-press का अपना काम है');
    for (final k in ['short', 'field']) {
      await hold(_k(k));
      expect(hint, findsNothing, reason: k);
    }
    // स्क्रोल
    final g = await t.startGesture(t.getCenter(_k('txt')));
    await t.pump(const Duration(milliseconds: 200));
    await g.moveBy(const Offset(0, -60));
    await t.pump(const Duration(milliseconds: 800));
    await g.up();
    await t.pump();
    expect(hint, findsNothing);
    st.setLang('en');
    await settle(t);
    await hold(_k('txt'));
    expect(find.text('Text cannot be copied'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('शर्तें बदलने की सूचना: 28 दिसं से पहले के खाते को एक ही बार, नए को नहीं; दोनों link', (t) async {
    for (final (made, due) in [(DateTime.utc(2026, 12, 20), true), (DateTime.utc(2026, 12, 27, 6), true), (DateTime.utc(2026, 12, 28, 6), false), (null, false)]) {
      final st = await seeded(t, cloud: (c) => CloudService(store: MemoryDocStore(now: c.now), auth: _Auth(made)));
      expect(legalNoticeDue(st), due, reason: '$made');
    }
    for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 320.0)]) {
      _phone(t, w);
      Flavor.debugOverride = Flavor.direct;
      final st = await seeded(t, lang: lang, cloud: (c) => CloudService(store: MemoryDocStore(now: c.now), auth: _Auth(DateTime.utc(2026, 12, 20))));
      await t.pumpWidget(app(st, const Scaffold(key: ValueKey('host'))));
      final f = maybeShowLegalNotice(t.element(_k('host')));
      await settle(t);
      expect(_k('legal_terms'), findsOneWidget);
      expect(_k('legal_privacy'), findsOneWidget);
      expect(t.takeException(), isNull);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/fb058/legal_${lang}_${w.toInt()}.png'));
      await t.tap(_k('legal_ok'));
      await settle(t);
      expect(await f, isTrue);
      expect(legalNoticeDue(st), isFalse);
      expect(await maybeShowLegalNotice(t.element(_k('host'))), isFalse, reason: 'एक ही बार');
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Settings: पुराना PRO कोड वाली पंक्ति Play में नहीं; Direct में सबसे नीचे, सही कोड से PRO खुले', (t) async {
    _phone(t, 320);
    final st = await seeded(t);
    await t.pumpWidget(app(st, const SettingsScreen()));
    await settle(t);
    final list = find.byType(Scrollable).first;
    await t.scrollUntilVisible(_k('settings_version'), 400, scrollable: list);
    expect(_k('old_code_row'), findsNothing, reason: 'Play में नहीं');

    Premium.debugKeys = [testPub()];
    addTearDown(() => Premium.debugKeys = null);
    Flavor.debugOverride = Flavor.direct;
    await t.pumpWidget(const SizedBox());
    await t.runAsync(() => Premium.instance.init(st.store.prefs));
    await t.pumpWidget(app(st, const SettingsScreen()));
    await settle(t);
    await t.scrollUntilVisible(_k('old_code_row'), 400, scrollable: list);
    await settle(t);
    expect(t.getRect(_k('old_code_row')).top, greaterThan(t.getRect(_k('settings_version')).bottom - 1));
    await t.tap(_k('old_code_row'));
    await settle(t);
    final all = [for (final e in find.byType(RichText).evaluate()) (e.widget as RichText).text.toPlainText()].join(' ');
    for (final w in ['UPI', 'WhatsApp', '₹']) {
      expect(all.contains(w), isFalse, reason: w);
    }
    await t.enterText(_k('old_code_field'), 'ABCD');
    await t.tap(_k('old_code_go'));
    await settle(t);
    expect(find.text(st.s.t('oc_bad')), findsOneWidget);
    await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/fb058/old_code.png'));
    // डाउट का कोड (नया फ़ोन लेने पर अकादमी देती है): रिले से जाँच, PRO नहीं खुलता
    final sent = <String>[];
    var reply = const AitResp(200, '{"ok":false,"reason":"used"}');
    AitApi.defaultHttp = (m, u, h, b, d) async {
      if (u.host == 'drive.google.com') return const AitResp(200, '{"base":"https://relay.test"}');
      sent.add('${u.path} ${h['X-App-Id']} $b');
      return reply;
    };
    addTearDown(() => AitApi.defaultHttp = defaultAitHttp);
    await t.enterText(_k('old_code_field'), 'tb-261227-1-ABCD-EFGH');
    for (final (r, k) in [(reply, 'oc_used'), (const AitResp(200, '{"ok":false,"reason":"bad"}'), 'oc_bad'), (const AitResp(0, ''), 'oc_net')]) {
      reply = r;
      await t.tap(_k('old_code_go'));
      await settle(t);
      expect(find.text(st.s.t(k)), findsOneWidget, reason: k);
    }
    expect(sent.first, allOf(startsWith('/redeem ${Premium.instance.appId}'), contains('tb-261227-1-ABCD-EFGH')));
    reply = const AitResp(200, '{"ok":true,"added":40}');
    await t.tap(_k('old_code_go'));
    await settle(t);
    expect(_k('old_code_dialog'), findsNothing);
    expect(find.text(st.s.f('ait_added', {'n': 40})), findsOneWidget);
    expect(Premium.instance.exp, '', reason: 'डाउट के कोड से PRO नहीं');
    await t.pump(const Duration(seconds: 5));
    await settle(t);
    await t.tap(_k('old_code_row'));
    await settle(t);
    // पुराना PRO-कोड (0.6.3 तक) कभी नहीं चलता, रिले से पूछे बिना
    sent.clear();
    await t.enterText(_k('old_code_field'), '280101-ABCD-EFGH');
    await t.tap(_k('old_code_go'));
    await settle(t);
    expect(find.text(st.s.t('oc_old')), findsOneWidget);
    expect(sent, isEmpty);
    // अकादमी का नया कोड: पूरा WhatsApp संदेश चिपकाने पर भी; एक ही बार, इसी खाते में
    Premium.instance
      ..setAccount('u_1')
      ..idToken = () async => 'tok';
    addTearDown(() => Premium.instance
      ..setAccount(null)
      ..idToken = null);
    await t.enterText(_k('old_code_field'), 'OPrep PRO कोड: pa-261227-1-abcd-efgh ऐप में डालें');
    reply = const AitResp(200, '{"ok":false,"reason":"used"}');
    await t.tap(_k('old_code_go'));
    await settle(t);
    expect(find.text(st.s.t('oc_used')), findsOneWidget);
    expect(Premium.instance.exp, '');
    reply = AitResp(200, jsonEncode({'ok': true, 'lease': testLease(Premium.instance.appId, 'u_1', '991231', '991231')}));
    await t.tap(_k('old_code_go'));
    await settle(t);
    expect(sent.last, allOf(startsWith('/code '), contains('pa-261227-1-abcd-efgh"'), contains('"id_token":"tok"')));
    expect(_k('old_code_dialog'), findsNothing);
    expect(Premium.instance.active(), isTrue, reason: 'PRO चालू');
    await t.pump(const Duration(seconds: 5));
  });
}
