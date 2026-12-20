// P12_login (20 दिसं): login अनिवार्य (निदेशक) — पर छात्र कभी अटके नहीं।
// हर विफलता (इंटरनेट नहीं / Google-सेटिंग (SHA) / Play-सेवा नहीं / Google खाता नहीं / नेटवर्क अटका) पर: साफ़ कारण +
// वही बटन दोबारा दबाने लायक; पहले से login किया खाता बिना इंटरनेट भी खुलता है। "छोड़ें" का रास्ता नहीं।
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/firebase_store.dart' show gsiErrorCode;
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/screens/login_gate.dart';
import 'package:oprep/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_fonts.dart';

/// पहली कोशिशें [fails] के codes से विफल, फिर असली login
class FlakyAuth extends MemoryAuth {
  FlakyAuth(this.fails, {super.nextUid});
  final List<String> fails;
  int calls = 0;
  @override
  Future<String?> signInWithGoogle() async {
    calls++;
    if (fails.isNotEmpty) throw CloudError(fails.removeAt(0));
    return super.signInWithGoogle();
  }
}

/// इंटरनेट नहीं: हर पढ़ाई/लिखाई 'unavailable'
class OfflineStore extends MemoryDocStore {
  @override
  Future<Map<String, dynamic>?> get(String path) async => throw const CloudError('unavailable');
}

/// नेटवर्क अटका: get कभी पूरा नहीं होता
class HangingStore extends MemoryDocStore {
  @override
  Future<Map<String, dynamic>?> get(String path) => Completer<Map<String, dynamic>?>().future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);

  group('विफलता के कारण (शुद्ध)', () {
    test('google_sign_in का कारण → CloudError code', () {
      // Play build पर Play App Signing का SHA Firebase में न हो: Credential Manager "[28444] Developer console is not set up correctly"
      expect(gsiErrorCode('unknownError', '[28444] Developer console is not set up correctly.'), 'gsi-config');
      expect(gsiErrorCode('clientConfigurationError', 'serverClientId must be provided on Android'), 'gsi-config');
      expect(gsiErrorCode('unknownError', 'com.google.android.gms.common.api.ApiException: 10: '), 'gsi-config');
      expect(gsiErrorCode('providerConfigurationError', 'Credential Manager not supported.'), 'gsi-no-provider');
      expect(gsiErrorCode('unknownError', 'No credential available: no accounts'), 'gsi-no-account');
      expect(gsiErrorCode('unknownError', 'A network error occurred'), 'network-request-failed');
      expect(gsiErrorCode('uiUnavailable', null), 'gsi-ui');
      expect(gsiErrorCode('unknownError', 'something odd'), 'other');
    });

    test('CloudError code → गेट का संदेश, और हर संदेश का संकेत hi+en दोनों में', () {
      expect(CloudService.loginErrorKey('network-request-failed'), 'cl_offline');
      expect(CloudService.loginErrorKey('unavailable'), 'cl_offline');
      expect(CloudService.loginErrorKey('deadline-exceeded'), 'cl_offline');
      expect(CloudService.loginErrorKey('gsi-config'), 'lg_err_config');
      expect(CloudService.loginErrorKey('gsi-no-provider'), 'lg_err_gms');
      expect(CloudService.loginErrorKey('gsi-no-account'), 'lg_err_account');
      expect(CloudService.loginErrorKey('gsi-ui'), 'cl_failed');
      expect(CloudService.loginErrorKey('user-disabled'), 'cl_failed');
      expect(loginHintKey('cl_offline'), 'lg_need_net');
      expect(loginHintKey('lg_err_config'), 'lg_err_config_h');
      expect(loginHintKey('cl_failed'), 'lg_fail_hint');
    });
  });

  group('LoginGate: कोई गतिरोध नहीं', () {
    Future<AppState> make(WidgetTester t, CloudService c) async {
      SharedPreferences.setMockInitialValues({});
      final st = await t.runAsync(() => AppState.create(repo: ContentRepo(const AssetContentSource()), clock: Clock(DateTime(2026, 12, 20, 10)), cloud: c));
      st!.answerAdult(true);
      await t.pumpWidget(AppScope(notifier: st, child: MaterialApp(theme: buildTheme(), home: const LoginGate())));
      await t.pump();
      return st;
    }

    for (final (code, msg, hint, retry) in const [
      ('network-request-failed', 'cl_offline', 'lg_need_net', false),
      ('gsi-config', 'lg_err_config', 'lg_err_config_h', true),
      ('gsi-no-provider', 'lg_err_gms', 'lg_err_gms_h', true),
      ('gsi-no-account', 'lg_err_account', 'lg_err_account_h', true),
      ('other', 'cl_failed', 'lg_fail_hint', true),
    ]) {
      testWidgets('$code: "$msg" + संकेत, बटन फिर से चलता है और दूसरी बार login हो जाता है', (t) async {
        final auth = FlakyAuth([code], nextUid: 'u_new');
        final st = await make(t, CloudService(store: MemoryDocStore(), auth: auth, requireLogin: true));
        await t.tap(find.byKey(const ValueKey('google_login')));
        await t.pump(const Duration(milliseconds: 50));
        expect(find.text(st.s.t(msg == 'cl_offline' ? 'lg_err_offline' : msg)), findsOneWidget);
        expect(find.text(st.s.t(hint)), findsOneWidget);
        expect(find.text(st.s.t(retry ? 'lg_retry' : 'lg_btn')), findsOneWidget);
        expect(st.cloud.busy, isFalse); // बटन बंद नहीं
        expect(st.cloud.restoring, isFalse); // घूमता चक्र नहीं
        expect(st.cloud.gateOpen, isFalse); // login अनिवार्य बना रहे
        for (final w in ['छोड़ें', 'Skip', 'बाद में', 'Later']) {
          expect(find.textContaining(w), findsNothing);
        }
        await t.tap(find.byKey(const ValueKey('google_login')));
        await t.pump(const Duration(milliseconds: 50));
        expect(auth.calls, 2);
        expect(st.cloud.status, CloudStatus.needsUsername);
        expect(find.byKey(const ValueKey('un_field')), findsOneWidget);
      });
    }

    testWidgets('नेटवर्क अटका (get पूरा नहीं होता): 25 सेकंड बाद "इंटरनेट नहीं" + बटन, अनंत चक्र नहीं', (t) async {
      final st = await make(t, CloudService(store: HangingStore(), auth: MemoryAuth(), requireLogin: true));
      await t.tap(find.byKey(const ValueKey('google_login')));
      await t.pump(const Duration(milliseconds: 50));
      expect(st.cloud.restoring, isTrue);
      expect(find.text(st.s.t('lg_restoring')), findsOneWidget);
      await t.pump(CloudService.restoreTimeout + const Duration(seconds: 1));
      await t.pump();
      expect(st.cloud.restoring, isFalse);
      expect(find.text(st.s.t('lg_err_offline')), findsOneWidget);
      expect(find.byKey(const ValueKey('google_login')), findsOneWidget);
    });

    testWidgets('पहले से login (खाता इस फ़ोन में सहेजा) + बिना इंटरनेट: गेट खुला, ऐप चलता है', (t) async {
      SharedPreferences.setMockInitialValues({
        'oprep_cloud_v1': '{"username":"aarav"}',
      });
      final auth = MemoryAuth()..uid = 'u_aarav';
      final st = await t.runAsync(() => AppState.create(repo: ContentRepo(const AssetContentSource()), cloud: CloudService(store: OfflineStore(), auth: auth, requireLogin: true)));
      expect(st!.cloud.status, CloudStatus.signedIn);
      expect(st.cloud.gateOpen, isTrue);
    });

    testWidgets('Google में login पर फ़ोन का डेटा मिटा + बिना इंटरनेट: खोज विफल → login बटन + "नेट चाहिए", अटकाव नहीं', (t) async {
      SharedPreferences.setMockInitialValues({});
      final auth = MemoryAuth()..uid = 'u_aarav';
      final st = await t.runAsync(() => AppState.create(repo: ContentRepo(const AssetContentSource()), cloud: CloudService(store: OfflineStore(), auth: auth, requireLogin: true)));
      st!.answerAdult(true);
      expect(st.cloud.status, CloudStatus.needsUsername);
      await t.pumpWidget(AppScope(notifier: st, child: MaterialApp(theme: buildTheme(), home: const LoginGate())));
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(st.cloud.restoring, isFalse);
      expect(find.byKey(const ValueKey('google_login')), findsOneWidget);
      expect(find.text(st.s.t('lg_need_net')), findsOneWidget);
      expect(find.byKey(const ValueKey('un_field')), findsNothing); // ग़लत खाता न बने
    });
  });

  group('proof PNG (login-gate)', () {
    setUpAll(loadAppFonts);
    for (final (lang, w, err) in const [('hi', 360.0, null), ('hi', 320.0, null), ('en', 360.0, null), ('hi', 360.0, 'gsi-config'), ('hi', 320.0, 'network-request-failed'), ('en', 360.0, 'gsi-config')]) {
      testWidgets('login_gate $lang ${w.toInt()} ${err ?? 'start'}', (t) async {
        t.view.physicalSize = Size(w * 3, 640 * 3);
        t.view.devicePixelRatio = 3.0;
        addTearDown(t.view.reset);
        SharedPreferences.setMockInitialValues({});
        final st = await t.runAsync(() => AppState.create(
            repo: ContentRepo(const AssetContentSource()),
            cloud: CloudService(store: MemoryDocStore(), auth: FlakyAuth([?err]), requireLogin: true)));
        st!.answerAdult(true);
        st.setLang(lang);
        await t.pumpWidget(AppScope(notifier: st, child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: const LoginGate())));
        await t.pump();
        if (err != null) {
          await t.tap(find.byKey(const ValueKey('google_login')));
          await t.pump(const Duration(milliseconds: 50));
        }
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/p12_login/${lang}_${w.toInt()}_${err ?? 'start'}.png'));
      });
    }
    testWidgets('login_gate hi 360 age', (t) async {
      t.view.physicalSize = const Size(360 * 3, 640 * 3);
      t.view.devicePixelRatio = 3.0;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      final st = await t.runAsync(() => AppState.create(repo: ContentRepo(const AssetContentSource()), cloud: CloudService(store: MemoryDocStore(), auth: MemoryAuth(), requireLogin: true)));
      await t.pumpWidget(AppScope(notifier: st!, child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: const LoginGate())));
      await t.pump();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/p12_login/hi_360_age.png'));
    });
  });
}
