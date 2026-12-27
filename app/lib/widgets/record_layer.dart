// v0.3.4 रिकॉर्डिंग की परत (MaterialApp.builder में — हर route और dialog के ऊपर, Navigator के बाहर):
// • intro / outro पूरी स्क्रीन पर (RecordSession)।
// • खेल-रिकॉर्डिंग: ऊपर पतली पट्टी (लाल बिंदु + समय · रोकें · बंद करें) — ऐप की सामग्री उतना नीचे खिसकती है, इसलिए
//   खेल का शीर्षक/HUD कभी नहीं ढकता (v0.3.3 की pill वाली दिक़्क़त ख़त्म)।
// • ऐप-वीडियो: खिसकाने लायक छोटा controller + स्पर्श-घेरे।
// • नीचे पट्टी "@username · ज़िला · OPrep · oprep.in" (promo: ALFA badge), चेहरे का गोला (आगे का कैमरा)।
// • सहेजते ही शेयर-स्क्रीन; गड़बड़ी पर छोटा संदेश।
import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../core/record_prefs.dart';
import '../core/recorder.dart';
import '../screens/record_flow.dart';
import 'common.dart';
import 'package:oprep_style/oprep_style.dart' show SlantBorder;
import 'rec_visuals.dart';

/// आगे का कैमरा (गोले के लिए)। टेस्ट में [enabled] = false → सिर्फ़ चिह्न वाला गोला।
class FaceCam {
  FaceCam._();
  static final instance = FaceCam._();
  static bool enabled = true;
  CameraController? controller;

  /// true = चालू हुआ; false = कैमरा नहीं / किसी और ऐप में व्यस्त / अनुमति नहीं
  Future<bool> open() async {
    if (!enabled) return true;
    if (controller?.value.isInitialized == true) return true;
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) return false;
      final front = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.front, orElse: () => cams.first);
      // छोटा खाना, लंबी रिकॉर्डिंग: 15 चित्र/सेकंड काफ़ी; 30 पर धीमे फ़ोन की याद घंटे भर में भर जाती थी
      for (final fps in const [15, null]) {
        final c = CameraController(front, ResolutionPreset.medium, enableAudio: false, fps: fps);
        try {
          await c.initialize();
          controller = c;
          return true;
        } catch (_) {
          try {
            await c.dispose();
          } catch (_) {}
        }
      }
      return false;
    } catch (_) {
      await close();
      return false;
    }
  }

  Future<void> close() async {
    final c = controller;
    controller = null;
    try {
      await c?.dispose();
    } catch (_) {}
  }
}

class RecordLayer extends StatefulWidget {
  const RecordLayer({super.key, required this.child, this.controller});
  final Widget child;
  final RecordingController? controller;
  @override
  State<RecordLayer> createState() => _RecordLayerState();
}

class _RecordLayerState extends State<RecordLayer> with WidgetsBindingObserver {
  RecordingController get rc => widget.controller ?? RecordingController.instance;
  RecordSession get ses => RecordSession.instance;
  RecordingController? _bound;
  RecordSession? _boundSes;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bind();
  }

  /// लंबा वीडियो पीछे जाने पर केवल रुकता है: तब कैमरा छोड़ें (दूसरे ऐप को मिले), लौटने पर फिर खोलें
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!rc.recording || !rc.cameraOn) return;
    if (state == AppLifecycleState.paused) unawaited(FaceCam.instance.close());
    if (state == AppLifecycleState.resumed && FaceCam.enabled && FaceCam.instance.controller == null) unawaited(_openCam());
  }

  /// कैमरा चालू (पट्टी का बटन / लौटने पर)। न खुले तो रिकॉर्डिंग बिना चेहरे चलती रहे
  Future<void> _openCam({bool ask = false}) async {
    final st = AppScope.maybeOf(context);
    if (ask && (await rc.port.permissions(const ['camera']))['camera'] != true) {
      final c = navigatorKey.currentContext;
      if (c != null && c.mounted && st != null) toast(c, st.s.t('rec_cam_denied'));
      return;
    }
    final ok = await FaceCam.instance.open();
    if (!mounted) return;
    if (!rc.recording) {
      unawaited(FaceCam.instance.close());
      return;
    }
    rc.setCamera(ok);
    setState(() {});
    final c = navigatorKey.currentContext;
    if (!ok && c != null && c.mounted && st != null) toast(c, st.s.t('rec_cam_busy'));
  }

  void _closeCam() {
    rc.setCamera(false);
    unawaited(FaceCam.instance.close());
  }

  @override
  void didUpdateWidget(RecordLayer old) {
    super.didUpdateWidget(old);
    _bind();
  }

  void _bind() {
    if (_bound != rc) {
      _bound?.removeListener(_changed);
      _bound = rc..addListener(_changed);
    }
    if (_boundSes != ses) {
      _boundSes?.removeListener(_changed);
      _boundSes = ses..addListener(_changed);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bound?.removeListener(_changed);
    _boundSes?.removeListener(_changed);
    super.dispose();
  }

  RecState? _was;
  bool _warnedShown = false;
  RecordResult? _shownFor, _heldFor;

  void _changed() {
    if (!mounted) return;
    if (_bound != rc || _boundSes != ses) _bind();
    final now = rc.state;
    if (_was == RecState.recording && now != RecState.recording) {
      unawaited(FaceCam.instance.close());
      // चेहरे के खाने का आकार, नाप और जगह अगली बार के लिए याद
      final st = AppScope.maybeOf(context);
      if (st != null) {
        RecordStore(st)
          ..prefs = rc.prefs
          ..save();
      }
    }
    if (now == RecState.recording && _was != RecState.recording) _warnedShown = false;
    // 2:45 / 9:30 पर एक बार
    if (rc.recording && rc.warned && !_warnedShown) {
      _warnedShown = true;
      final c = navigatorKey.currentContext;
      final st = AppScope.maybeOf(context);
      if (c != null && st != null) toast(c, st.s.t(rc.mode == RecMode.game ? 'rec_warn_game' : 'rec_warn_app'));
    }
    // सहेजा → शेयर-स्क्रीन; असफल → संदेश
    if (_was != now && (now == RecState.saved || now == RecState.failed) && rc.last != _shownFor) {
      if (now == RecState.saved && rc.shareHeld) {
        // लाइव मैच / मॉक के बीच शेयर-पन्ना ऊपर न आए; ख़त्म होते ही मिलेगा
        if (_heldFor != rc.last) {
          _heldFor = rc.last;
          final c = navigatorKey.currentContext;
          final st = AppScope.maybeOf(context);
          if (c != null && st != null) toast(c, st.s.t('rec_share_after'));
        }
        setState(() {});
        return;
      }
      _shownFor = rc.last;
      final r = rc.last;
      final mode = rc.mode;
      final summary = ses.lastSummary;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final nav = navigatorKey.currentState;
        final st = AppScope.maybeOf(context);
        if (nav == null || st == null) return;
        if (now == RecState.saved && r != null) {
          if (r.reason == 'space') toast(nav.context, st.s.t('rec_space_stop'));
          if (r.reason == 'memory') toast(nav.context, st.s.t('rec_mem_stop'));
          nav.push(page(RecordShareScreen(result: r, mode: mode, summary: mode == RecMode.game ? summary : null)));
        } else {
          toast(nav.context, st.s.t(rc.error ?? 'rec_err_empty'));
          rc.dismiss();
        }
      });
    }
    _was = now;
    setState(() {});
  }

  Widget _topBar(MediaQueryData mq, bool docked, VoidCallback onStop) {
    final slim = docked && recDockSlim(mq);
    final bar = RecTopBar(rc: rc, onStop: onStop, docked: docked && !slim, onCamera: rc.cameraOn ? null : () => unawaited(_openCam(ask: true)));
    if (!slim) return bar;
    // छोटा फ़ोन: एक पंक्ति की पट्टी, दाएँ सिरे पर कैमरे की जगह
    return Row(children: [
      Expanded(child: MediaQuery.withNoTextScaling(child: bar)),
      Container(
        width: recTopBarHeight + 6,
        height: recTopBarHeight,
        decoration: BoxDecoration(color: recGold.colors.last, border: const Border(bottom: BorderSide(color: Duo(0xFF7A5A12, 0xFF7A5A12, 0xFF1457B8), width: 1.4))),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.maybeOf(context);
    final live = (rc.state == RecState.recording || rc.state == RecState.saving) && rc.phase != RecPhase.intro && ses.outro == null;
    final game = rc.mode == RecMode.game;
    final mq = MediaQuery.of(context);
    final p = rc.prefs;
    final stripH = recStripHeight(rc.mode);
    final cam = rc.cameraOn && rc.phase == RecPhase.live;
    // खाना अपनी शुरू की जगह (ऊपर की पट्टी के अंदर) हो तो प्रश्न, विकल्प या बटन कभी नहीं ढकता
    final docked = game && cam && rc.bubble == null;
    final topH = live && game ? (docked ? recDockHeight(mq) : recTopBarHeight) : 0.0;
    final botH = live ? stripH : 0.0;
    Widget content = widget.child;
    if (topH > 0 || botH > 0) {
      // ऐप की सामग्री पट्टियों के बीच — SafeArea वाले सब पन्ने अपने-आप खिसकते हैं
      content = MediaQuery(
        data: mq.copyWith(
          // छोटा फ़ोन + बड़े अक्षर: पट्टियों से घटी जगह में विकल्प न कटें
          textScaler: game && recDockSlim(mq) ? mq.textScaler.clamp(maxScaleFactor: 1.1) : null,
          padding: mq.padding.copyWith(top: mq.padding.top + topH, bottom: mq.padding.bottom + botH),
          viewPadding: mq.viewPadding.copyWith(top: mq.viewPadding.top + topH, bottom: mq.viewPadding.bottom + botH),
        ),
        child: content,
      );
    }
    void stopNow() => unawaited(finishWithOutro());
    final user = st?.cloud.username ?? '';
    final district = st?.profile.district ?? '';
    final realName = p.showRealName && (game || p.strip) ? (st?.profile.name ?? '') : '';
    final touches = live && !game && p.touches;
    return TouchRings(
      enabled: touches,
      child: Stack(children: [
        content,
        if (live && st != null) ...[
          Positioned(
            left: 0,
            right: 0,
            bottom: mq.padding.bottom,
            child: IgnorePointer(
              // पट्टी की ऊँचाई पक्की है: फ़ोन के बड़े अक्षर में भी दोनों पंक्तियाँ पूरी दिखें (वीडियो में सबका एक-सा)
              child: MediaQuery.withNoTextScaling(child: RecStrip(
                mode: rc.mode,
                username: rc.mode == RecMode.promo || (game ? !p.showName : !p.strip) ? '' : user,
                name: rc.mode == RecMode.promo || (game && !p.showName) ? '' : realName,
                district: game && p.showDistrict ? district : '',
              )),
            ),
          ),
          if (cam && !docked) FaceBox(key: const ValueKey('rec_face_box'), rc: rc, onClose: _closeCam), // पट्टी और तैरते बटन इसके ऊपर रहें; key: पट्टी से बाहर खींचते समय वही उँगली चलती रहे
          if (game) Positioned(top: mq.padding.top, left: 0, right: 0, child: _topBar(mq, docked, stopNow)) else _Floating(key: const ValueKey('rec_float_box'), rc: rc, onStop: stopNow, onCamera: rc.cameraOn ? null : () => unawaited(_openCam(ask: true))),
          if (cam && docked) FaceBox(key: const ValueKey('rec_face_box'), rc: rc, docked: true, onClose: _closeCam),
          // v0.3.7 (निदेशक): पूरे रिकॉर्डिंग-पर्दे के चारों ओर सुनहरा किनारा (वीडियो में भी आता है)
          const Positioned.fill(child: IgnorePointer(child: RecFrame())),
        ],
        if (ses.intro != null && st != null) Positioned.fill(child: RecIntro(key: const ValueKey('rec_intro_overlay'), data: ses.intro!)),
        if (ses.outro != null && st != null) Positioned.fill(child: RecOutro(key: const ValueKey('rec_outro_overlay'), data: ses.outro!)),
      ]),
    );
  }
}

/// ऐप-वीडियो का controller — कहीं भी खिसकाएँ
class _Floating extends StatefulWidget {
  const _Floating({super.key, required this.rc, required this.onStop, this.onCamera});
  final VoidCallback? onCamera;
  final RecordingController rc;
  final VoidCallback onStop;
  @override
  State<_Floating> createState() => _FloatingState();
}

class _FloatingState extends State<_Floating> {
  Offset? pos;
  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // पहली जगह: नीचे बाएँ (नीचे की पट्टी और बटनों से ऊपर) — खिसका सकते हैं
    final p = pos ?? Offset(8, mq.size.height - mq.padding.bottom - 132);
    return Positioned(
      left: p.dx,
      top: p.dy,
      child: GestureDetector(
        key: const ValueKey('rec_float_drag'),
        onPanUpdate: (d) => setState(() {
          final n = p + d.delta;
          pos = Offset(n.dx.clamp(0, mq.size.width - 120), n.dy.clamp(mq.padding.top, mq.size.height - 60));
        }),
        child: RecFloatingBar(rc: widget.rc, onStop: widget.onStop, onCamera: widget.onCamera),
      ),
    );
  }
}

/// v0.3.7: सुनहरा किनारा — पूरी स्क्रीन के चारों ओर (स्पर्श नहीं रोकता)
class RecFrame extends StatelessWidget {
  const RecFrame({super.key});
  @override
  // (छाया नहीं — पूरे पर्दे जितने डिब्बे की छाया सारी स्क्रीन रंग देती है) बाहर सुनहरी धार, अंदर पतली गहरी रेखा
  Widget build(BuildContext context) => DecoratedBox(
        key: const ValueKey('rec_frame'),
        decoration: BoxDecoration(border: Border.all(color: C.gold, width: recFrameWidth)),
        child: Padding(
          padding: const EdgeInsets.all(recFrameWidth),
          child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: const Duo(0x99241B09, 0x99F8F1E2, 0x99F3F6FA), width: 1))),
        ),
      );
}

/// कैमरा पट्टी में बैठा हो तब पट्टी की ऊँचाई: सामान्य फ़ोन पर दो पंक्ति, छोटे फ़ोन पर एक ही पंक्ति, ताकि प्रश्न और विकल्प
/// को जगह मिले
double recDockHeight(MediaQueryData mq) => recDockSlim(mq) ? recTopBarHeight : recTopBarDocked;
bool recDockSlim(MediaQueryData mq) => mq.size.height - mq.padding.vertical < 680;

/// चेहरे के खाने की नाप (27 दिसं 2026): गोल / चौकोर / 2:3 आयत, [scale] गुना; आधी चौड़ाई और 40% ऊँचाई से बड़ा कभी नहीं
Size faceBoxSize(FaceShape shape, double scale, Size screen) {
  final b = shape == FaceShape.tall ? const Size(84, 126) : const Size(100, 100);
  final k = [scale, screen.width * .5 / b.width, screen.height * .4 / b.height].reduce((a, c) => a < c ? a : c);
  return b * k;
}

/// चेहरे का खाना: छूते ही आकार बदले (गोल → चौकोर → आयत), उँगली से खिसके, दो उँगलियों से छोटा-बड़ा, छोटा ✕ केवल
/// कैमरा बंद करे (रिकॉर्डिंग चलती रहे)। [docked] = ऊपर की पट्टी के अंदर; वहाँ वापस खिसकाने पर फिर वहीं बैठ जाता है।
class FaceBox extends StatefulWidget {
  const FaceBox({super.key, required this.rc, required this.onClose, this.docked = false});
  final RecordingController rc;
  final VoidCallback onClose;
  final bool docked;
  @override
  State<FaceBox> createState() => _FaceBoxState();
}

class _FaceBoxState extends State<FaceBox> {
  RecordingController get rc => widget.rc;
  Timer? _hide;
  bool _x = true;
  double _s0 = 1;
  int _fingers = 0;

  @override
  void initState() {
    super.initState();
    _wake(first: true);
  }

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  /// ✕ कुछ सेकंड दिखे, फिर हटे (वीडियो साफ़ रहे)
  void _wake({bool first = false}) {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _x = false);
    });
    if (!first && !_x) setState(() => _x = true);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final mq = MediaQuery.of(context);
    final scr = mq.size;
    final p = rc.prefs;
    final game = rc.mode == RecMode.game;
    final dock = recDockHeight(mq);
    var box = faceBoxSize(p.faceShape, p.faceScale, scr);
    if (widget.docked) box = box * ((dock - 6) / box.height);
    final at = rc.bubble ?? const Offset(.8, .2);
    // पट्टियाँ ("बंद करें" और नीचे पहचान) कभी न ढकें
    final minTop = mq.padding.top + (game ? recTopBarHeight : 0) + 6;
    final maxTop = (scr.height - mq.padding.bottom - recStripHeight(rc.mode) - box.height - 6).clamp(minTop, double.infinity);
    final left = widget.docked
        ? scr.width - 8 - (dock - 6 + box.width) / 2
        : (at.dx * scr.width - box.width / 2).clamp(6.0, (scr.width - box.width - 6).clamp(6.0, double.infinity));
    final top = widget.docked
        ? mq.padding.top + 3
        : (at.dy * scr.height - box.height / 2).clamp(minTop, maxTop);
    // लाइट में पहले से चुनी (सुनहरी) किनारी नीली; छात्र ने बदली हो तो उसी का रंग
    final ring = Plain.on && p.ring == 0 ? Plain.blue : Color(ringColors[p.ring.clamp(0, ringColors.length - 1)]);
    final c = FaceCam.instance.controller;
    final Widget view = c != null && c.value.isInitialized
        ? FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: box.width, height: box.width * c.value.aspectRatio, child: CameraPreview(c)))
        : ColoredBox(color: C.card, child: Center(child: Icon(Icons.person_rounded, color: C.muted, size: box.width * .6)));
    final side = BorderSide(color: ring, width: 3);
    final ShapeBorder shape = p.faceShape == FaceShape.circle ? CircleBorder(side: side) : RoundedRectangleBorder(borderRadius: opRadius(p.faceShape == FaceShape.square ? 12 : 14), side: side); // oval-ok: चेहरे का गोल खाना (निदेशक, 27 दिसं)
    // ✕: दिखने में छोटा, छूने की जगह 40; गोल खाने में गोले की किनारी पर
    final tiny = widget.docked && recDockSlim(mq); // 40 का खाना: ✕ छोटा, ताकि बाकी खाना छूने पर कैमरा बंद न हो
    final off = tiny ? -2.0 : (p.faceShape == FaceShape.circle ? box.width * .146 - 14 : -6.0);
    return Positioned(
      left: left - 12,
      top: top - 12,
      width: box.width + 24,
      height: box.height + 24,
      child: Stack(children: [
        Positioned(
          left: 12,
          top: 12,
          width: box.width,
          height: box.height,
          child: Semantics(
            label: s.t('rec_face_a11y'),
            button: true,
            child: GestureDetector(
              key: const ValueKey('rec_bubble'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                rc.nextShape();
                _wake();
              },
              onScaleStart: (d) {
                _s0 = p.faceScale;
                _fingers = d.pointerCount;
                _wake();
                if (widget.docked) rc.moveBubble(Offset((left + box.width / 2) / scr.width, (top + box.height / 2) / scr.height));
              },
              onScaleUpdate: (d) {
                if (d.pointerCount != _fingers) {
                  _fingers = d.pointerCount;
                  _s0 = p.faceScale / d.scale;
                }
                if (d.pointerCount > 1) rc.scaleFace(_s0 * d.scale);
                final b = rc.bubble ?? at;
                rc.moveBubble(Offset((b.dx * scr.width + d.focalPointDelta.dx) / scr.width, (b.dy * scr.height + d.focalPointDelta.dy) / scr.height));
              },
              onScaleEnd: (_) {
                final b = rc.bubble;
                if (game && b != null && b.dy * scr.height < mq.padding.top + dock) rc.moveBubble(null);
              },
              child: Container(
                foregroundDecoration: ShapeDecoration(shape: shape),
                decoration: ShapeDecoration(shape: shape, shadows: [OpGlow(color: ring.withValues(alpha: .4), blurRadius: 10)]),
                child: ClipPath(clipper: ShapeBorderClipper(shape: shape), child: SizedBox.expand(child: view)),
              ),
            ),
          ),
        ),
        if (_x)
          Positioned(
            right: 12 + off - 6,
            top: 12 + off - 6,
            child: Semantics(
              button: true,
              label: s.t('rec_cam_close'),
              excludeSemantics: true,
              child: OpGesture(
                key: const ValueKey('rec_face_x'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onClose,
                child: SizedBox(
                  width: tiny ? 28 : 40,
                  height: tiny ? 28 : 40,
                  child: Center(
                    child: Container(
                      width: tiny ? 18 : 24,
                      height: tiny ? 18 : 24,
                      decoration: const ShapeDecoration(color: Duo(0xFFD92B2B, 0xFFD92B2B, 0xFFC62828), shape: SlantBorder(slant: 4, side: BorderSide(color: Colors.white, width: 1.4))),
                      child: Icon(Icons.close_rounded, size: tiny ? 13 : 17, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// पहली बार: पूरा समझाने वाला पन्ना + सुरक्षा-सलाह → "आगे" (फिर customise sheet)
class RecordIntroSheet extends StatelessWidget {
  const RecordIntroSheet({super.key, this.full = true, this.app = false});
  final bool full;
  final bool app;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(key: const ValueKey('rec_intro'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(s.t(app ? 'rec_intro_t_app' : 'rec_intro_t'), style: ts(19, w: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(s.t(app ? 'rec_intro_1_app' : 'rec_intro_1'), style: ts(14.5, h: 1.45)),
          const SizedBox(height: 6),
          Text(s.t(app ? 'rec_intro_2_app' : 'rec_intro_2'), style: ts(14.5, h: 1.45)),
          const SizedBox(height: 6),
          Text(s.t('rec_intro_mask'), style: ts(14.5, h: 1.45)),
          const SizedBox(height: 10),
          Container(
            key: const ValueKey('rec_safety'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: C.yellowBg, borderRadius: opRadius(12), border: Border.all(color: C.yellow.withValues(alpha: .6))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.shield_rounded, color: C.yellowText),
              const SizedBox(width: 10),
              Expanded(child: Text(s.t('rec_safety'), style: ts(14, w: FontWeight.w700, c: C.yellowText, h: 1.4))),
            ]),
          ),
          const SizedBox(height: 14),
          PrimaryBtn(s.t('rec_next'), key: const ValueKey('rec_next'), icon: Icons.arrow_forward_rounded, onPressed: () => Navigator.pop(context, true)),
        ]),
      ),
    );
  }
}
