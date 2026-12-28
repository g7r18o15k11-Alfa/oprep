import 'dart:async';

import 'core/pay_watch.dart';
import 'core/theme_mode.dart';
import 'core/payment.dart' show ProSeat, proExpText;
import 'core/premium.dart';
import 'package:oprep_style/oprep_style.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:firebase_core/firebase_core.dart';

import 'cloud/cloud_service.dart';
import 'cloud/notify_service.dart';
import 'cloud/push_service.dart';
import 'cloud/firebase_store.dart';
import 'core/app_state.dart';
import 'core/flavor.dart';
import 'screens/coins_hub.dart';
import 'screens/login_gate.dart';
import 'screens/onboarding.dart';
import 'screens/shell.dart';
import 'screens/splash.dart';
import 'widgets/invite_snack.dart';
import 'widgets/no_copy.dart';
import 'widgets/common.dart';
import 'widgets/coach_marks.dart';
import 'widgets/premium_gate.dart' show proPageGuard;
import 'widgets/record_layer.dart';
import 'widgets/study_zone.dart';
import 'core/recorder.dart';
import 'core/tts.dart' show Speaker, SpeechStopObserver;
import 'core/listen_bridge.dart';
import 'core/voice_guide.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ArcadeCalls;

import 'core/feedback.dart' show PhoneSound;
import 'screens/arcade.dart' show pauseGameMusic, pauseGameMusicIfPlaying, resumeAppMusic, resumeGameMusic;
import 'screens/record_flow.dart' show RecordSession, recoverLongRecording;
import 'screens/challenges.dart' show handleLiveLaunch;
import 'screens/inbox.dart' show openPushTarget;
import 'screens/invite_popups.dart' show FriendInviteBridge;
import 'core/study_nudge.dart';
import 'core/trial.dart';
import 'widgets/attention_popup.dart' show AttentionHost;
import 'widgets/study_nudge_popup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0x00000000),
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: C.nav,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  CoinChip.openHub = openCoinHub;
  runApp(const Bootstrap());
}

/// google-services.json का web (client_type 3) OAuth client — Google login से idToken के लिए
const webClientId = '260367280002-afcovcu9q1ire4sksp5466lblck45f0f.apps.googleusercontent.com';

/// Firebase (oprep-c9bea, Firestore मुंबई)। शुरू न हो सके (जैसे पुराना फ़ोन/टेस्ट) तो ऐप बिना cloud के।
/// Analytics/Crashlytics नहीं — निजता नीति।
Future<CloudService> startCloud() async {
  try {
    await Firebase.initializeApp();
    return CloudService(
      store: FirebaseDocStore(),
      auth: FirebaseAuthPort(serverClientId: webClientId),
      requireLogin: true,
    );
  } catch (_) {
    // Firebase शुरू ही न हो सका: login अनिवार्य है इसलिए ऐप खुलेगा नहीं, गेट संदेश दिखाएगा (lg_unavailable)
    return CloudService(requireLogin: true);
  }
}

/// पहले splash ("OPrep · Powered by ALFA Academy"), फिर डेटा लोड होते ही ऐप।
class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key, this.minSplash = const Duration(milliseconds: 1200)});
  final Duration minSplash;
  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> with WidgetsBindingObserver {
  AppState? _st;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PhoneSound.watchCalls((on) {
      ArcadeCalls.on.value = on;
      if (on) {
        pauseGameMusic();
        if (!ListenBridge.active) unawaited(Speaker.instance.stop());
      } else {
        resumeAppMusic();
      }
    });
    _init();
  }

  Future<void> _init() async {
    final cloud = await startCloud();
    final results = await Future.wait([AppState.create(cloud: cloud), Future<void>.delayed(widget.minSplash)]);
    final st = results.first as AppState;
    await st.diary.load();
    // सीधे APK का प्रीमियम (Play build में बंद)
    try {
      await Premium.instance.init(st.store.prefs);
    } catch (_) {}
    // PRO खाते के साथ चलता है: login/logout पर उसी खाते की पर्ची
    Premium.instance.idToken = cloud.auth?.idToken;
    Premium.instance.setAccount(cloud.uid);
    // पहला महीना सब फ़्री (trial.dart; स्विच बंद = बेअसर)
    Trial.instance.init(st.store.prefs);
    void syncTrial() => unawaited(Trial.instance.sync(cloud.auth));
    cloud.addListener(syncTrial);
    syncTrial();
    // कटा हुआ पैसा कभी न अटके: खुलते ही और हर बार लौटने पर ख़ुद जाँच (Play में बेअसर)
    _payWatch = PayWatch(st.store.prefs, onPaid: (r) {
      st.payChanged();
      final d = proExpText(Premium.instance.exp, st.lang);
      _tell(r.both && !r.packWait
          ? st.s.f('rzp_back_both', {'d': d, 'n': r.added})
          : !r.has(pack: false)
              ? st.s.f('rzp_back_ai', {'n': r.added})
              : st.s.f('rzp_back_ok', {'d': d}));
    }, onSeat: (seat) {
      if (seat == ProSeat.other) unawaited(cloud.moveAway());
      if (seat == ProSeat.tooMany && !_toldMany) {
        _toldMany = true;
        _tell(st.s.t('mv_many'));
      }
      st.payChanged();
    });
    unawaited(_payWatch!.check());
    // खाता बदला या इस फ़ोन ने अपनी जगह ली: PRO और ख़रीदे डाउट तुरंत यहाँ आएँ
    cloud.onSeat = () => unawaited(_payWatch!.seat(now: true));
    Premium.instance.refresh = () => _payWatch!.seat(now: true);
    cloud.addListener(() {
      if (Premium.instance.setAccount(cloud.uid)) st.payChanged();
    });
    // खंड H: बंद टॉपिक के नोट्स/वन-लाइनर की जगह ताले-पन्ना (Play build में ताले नहीं → बेअसर)
    pageGuard = proPageGuard;
    // "हल्के इफ़ेक्ट" अपने-आप: low-RAM / 3 GB से कम RAM वाला फ़ोन (Android ActivityManager)
    try {
      st.autoLite = await const MethodChannel('oprep/device').invokeMethod<bool>('lowRam') ?? false;
    } catch (_) {}
    // v0.3.3 सूचनाएँ: login हो तो listeners (ऐप खुला/पीछे ज़िंदा) + FCM token (ऐप बंद — Functions deploy होने पर)
    PushService.instance.port = cloud.available ? FirebasePushPort() : null;
    void syncNotify() {
      final n = NotifyService.of(st);
      if (cloud.signedIn && cloud.uid != null && cloud.store != null) {
        n.start();
        unawaited(PushService.instance.register(cloud.store!, cloud.uid!, lang: st.lang, off: n.off.toList()));
      } else {
        n.stop();
      }
    }

    cloud.addListener(syncNotify);
    syncNotify();
    // v0.3.3 मार्गदर्शन: पहले से onboarded छात्र के लिए सब "देखा" (कभी न रोकें)
    TourStore.init(st);
    // आवाज़ से मार्गदर्शन (AI Awaaz की रिकॉर्ड की गई क्लिप): भाषा/सेटिंग/"सुना" AppState से; रिकॉर्डिंग चल रही या अगले खेल
    // पर तैयार हो तो अपने-आप नहीं बोलती; बजते समय खेल-संगीत रुका
    VoiceGuide.instance
      ..recordingActive = (() => RecordingController.instance.busy || RecordSession.instance.armed)
      ..pauseMusic = pauseGameMusicIfPlaying
      ..resumeMusic = resumeGameMusic
      ..bind(st);
    if (mounted) setState(() => _st = st);
    unawaited(recoverLongRecording(st));
    // v0.3.6: सूचना से ऐप खुला ("स्वीकार करें" = सीधे मैच-रूम) — पहली बार यहाँ, बाद में MainActivity ख़ुद बताता है
    const device = MethodChannel('oprep/device');
    device.setMethodCallHandler((call) async {
      if (call.method == 'launch' && call.arguments is Map) _launch((call.arguments as Map).cast<String, Object?>());
      return null;
    });
    try {
      final l = await device.invokeMethod<Map<Object?, Object?>>('takeLaunch');
      if (l != null) _launch(l.cast<String, Object?>());
    } catch (_) {/* पुराना Android / टेस्ट */}
    unawaited(StudyNudge(st).sync());
    _nudgeTimer = Timer.periodic(const Duration(seconds: 15), (_) => _nudge(st));
    // alfaacademy.in feeds — पीछे से, 6 घंटे में एक बार; असफल हो तो कुछ नहीं बदलता
    unawaited(st.feeds.refresh());
    st.news.appId = Premium.instance.appId;
    unawaited(st.news.refresh());
  }

  Timer? _nudgeTimer;
  PayWatch? _payWatch;
  bool _toldMany = false;

  /// ऊपर कोई पन्ना न खुला हो (ऐप अभी खुल रहा है) तो थोड़ा रुककर
  Future<void> _tell(String msg) async {
    for (var i = 0; i < 20; i++) {
      final c = navigatorKey.currentContext;
      if (c != null && c.mounted) return toast(c, msg);
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }

  /// "सूचनाएँ चालू करें" / "ऐप बंद न हो" की याद: मुख्य पन्ने पर हों, कोई मार्गदर्शन/दूसरी स्क्रीन/रिकॉर्डिंग न हो; एक बार खुलने में एक ही
  Future<void> _nudge(AppState st) async {
    final shell = HomeShellState.current;
    if (!mounted || shell == null || !shell.mounted || shell.menuOpen || tourShowing || RecordingController.instance.busy) return;
    if (!(ModalRoute.of(shell.context)?.isCurrent ?? false)) return;
    _nudgeTimer?.cancel();
    await showStudyNudge(StudyNudge(st));
  }

  /// सूचना का इशारा: {live: matchId, accept: bool} या {open: 'loot'}
  void _launch(Map<String, Object?> l) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // login/listeners तैयार होने का थोड़ा इंतज़ार (ठंडी शुरुआत)
      for (var i = 0; i < 20 && !(_st?.cloud.signedIn ?? false); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      final live = l['live'];
      if (live is String && live.isNotEmpty) {
        await handleLiveLaunch(live, accept: l['accept'] == true);
      } else if (l['open'] is String) {
        // v0.3.7: loot (कोड हो तो सीधे कमरे में) · group · together · friends · qa — screens/inbox.dart
        openPushTarget(l);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _st?.store.flush();
      unawaited(_st?.diary.flush());
    }
    if (state == AppLifecycleState.paused) Trial.instance.touch();
    if (state == AppLifecycleState.resumed) unawaited(Trial.instance.sync(_st?.cloud.auth));
    if (state == AppLifecycleState.paused) {
      unawaited(_st?.cloud.onPause());
      if (_st case final st?) unawaited(StudyNudge(st).sync());
      // v0.3.3: ऐप पीछे गया → रिकॉर्डिंग रुके (दूसरे ऐप/सूचनाएँ वीडियो में न आएँ)
      RecordingController.instance.onAppPaused();
      // v0.3.4: खेल-संगीत भी रुके
      pauseGameMusic();
      // बोलती आवाज़ (प्रश्न सुनें आदि) भी रुके; वन-लाइनर का "ऑडियो सुनिए" स्क्रीन बंद होने पर भी चलता है (ListenBridge)
      if (!ListenBridge.active) unawaited(Speaker.instance.stop());
    }
    if (state == AppLifecycleState.resumed) {
      unawaited(PhoneSound.refresh());
      unawaited(_st?.news.refresh());
      unawaited(_payWatch?.check());
      resumeAppMusic();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _nudgeTimer?.cancel();
    _payWatch?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = _st;
    if (st == null) return const Directionality(textDirection: TextDirection.ltr, child: SplashView());
    return AppScope(notifier: st, child: LookScope(st: st, child: const OPrepApp()));
  }
}

/// पूरे ऐप का एक observer — स्क्रीन बदलते ही आवाज़ बंद
final speechStopObserver = SpeechStopObserver();

/// नई पूरी स्क्रीन पर मार्गदर्शक आवाज़ भी बंद
final voiceStopObserver = VoiceStopObserver();

class OPrepApp extends StatelessWidget {
  const OPrepApp({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return MaterialApp(
      title: Flavor.isConstable ? 'OPrep Constable' : 'OPrep',
      navigatorKey: navigatorKey,
      navigatorObservers: [speechStopObserver, voiceStopObserver, InviteSnack.observer],
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      themeAnimationDuration: Duration.zero, // थीम (डार्क/लाइट) तुरंत बदले
      // GfxScope: "हल्के इफ़ेक्ट" (सेटिंग/low-RAM) — blur, glow, चलती रोशनी बंद; "कम एनिमेशन" भी माना जाता है
      // RecordLayer (v0.3.4): intro/outro, रिकॉर्डिंग-पट्टी/controller, चेहरे का गोला, नीचे की पट्टी, स्पर्श-घेरे — हर route के ऊपर
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: lookOverlay(),
        // लाइट के पतले बटन छूने में 44 के (डार्क में कुछ नहीं)
        child: TouchReach(child: !st.cloud.gateOpen || st.ageStop
          // login अनिवार्य (निदेशक, 19 दिसं): खाता/login पूरा होने तक पूरे ऐप की जगह सिर्फ़ गेट; Play में 18 से कम पर भी (अपनी Overlay में, ताकि TextField चले)
          ? Overlay(initialEntries: [OverlayEntry(builder: (_) => const LoginGate())])
          : GfxScope(
        liteMode: st.liteEffects,
        plain: Plain.on,
        // v0.3.6 ध्यान-popup (दोस्तों के न्योते आदि) — onboarding पूरा होने के बाद, हर पन्ने के ऊपर, एक समय पर एक
        child: AttentionHost(
          navigatorKey: navigatorKey,
          gate: () => st.onboarded,
          child: FriendInviteBridge(child: AppOverlay(child: RecordLayer(child: NoCopyHint(child: ScrollQuiet.listen(child ?? const SizedBox()))))),
        ),
      ))),
      home: st.onboarded ? const HomeShell() : const OnboardingFlow(),
    );
  }
}
