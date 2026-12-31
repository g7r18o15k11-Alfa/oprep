// प्रोफ़ाइल फ़ोटो: अपनी फ़ोटो लगाई हो तो वही, वरना कार्टून-अवतार, अपने हर पन्ने पर एक जैसा (निदेशक, 25 दिसं)।
// 18+ छात्र की फ़ोटो उसके आपसी मित्रों को भी ([PhotoPolicy], cloud/photo_service.dart); अनजान छात्रों को हमेशा कार्टून।
// जिसने 18+ नहीं चुना उसकी फ़ोटो केवल उसके अपने फ़ोन में (core/profile_look.dart)।
import 'package:oprep_style/plain.dart';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute, listEquals;
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';

import '../cloud/photo_service.dart';
import '../core/app_state.dart';
import '../core/profile_look.dart';
import 'gfx/game.dart' show ChamferShape, GameBtn, GameBtnKind;
import 'common.dart';

export '../cloud/photo_service.dart' show PhotoPolicy;

/// मेरी फ़ोटो (हो तो) — नहीं तो [fallback]। केवल अपने पन्नों पर लगाएँ।
class MyPhotoOr extends StatelessWidget {
  const MyPhotoOr({super.key, required this.size, required this.fallback});
  final double size;
  final Widget fallback;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final look = ProfileLook.of(st);
    final ps = st.cloud.signedIn ? PhotoService.of(st.cloud) : null;
    return ListenableBuilder(
      listenable: Listenable.merge([look, ?ps]),
      builder: (context, _) {
        // इसी फ़ोन की फ़ोटो पहले; पुरानी (v0.3.7) upload की फ़ोन-प्रति बाद में
        final b = look.photo ?? ps?.mine;
        return b == null ? fallback : Image.memory(b, key: const ValueKey('my_photo'), width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true);
      },
    );
  }
}

/// किसी भी छात्र के लिए (लीडरबोर्ड, ग्रुप, कमरा, उत्तर): अपना = [MyPhotoOr], आपसी मित्र = उसकी फ़ोटो, अनजान = [fallback]
class PersonPhotoOr extends StatelessWidget {
  const PersonPhotoOr({super.key, required this.uid, required this.size, required this.fallback});
  final String? uid;
  final double size;
  final Widget fallback;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final u = uid;
    if (u == null || !st.cloud.signedIn) return fallback;
    if (u == st.cloud.uid) return MyPhotoOr(size: size, fallback: fallback);
    final ps = PhotoService.of(st.cloud);
    return ListenableBuilder(
      listenable: ps,
      builder: (context, _) => ps.mutual.contains(u) ? FriendPhotoOr(uid: u, size: size, fallback: fallback) : fallback,
    );
  }
}

/// आपसी मित्र की फ़ोटो (नियम दूसरों को मना करते हैं) — न हो/छिपाई हो तो [fallback]। सिर्फ़ दोस्तों वाली जगहों पर लगाएँ।
class FriendPhotoOr extends StatefulWidget {
  const FriendPhotoOr({super.key, required this.uid, required this.size, required this.fallback});
  final String uid;
  final double size;
  final Widget fallback;
  @override
  State<FriendPhotoOr> createState() => _FriendPhotoOrState();
}

class _FriendPhotoOrState extends State<FriendPhotoOr> {
  Future<Uint8List?>? _f;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    if (!st.cloud.signedIn || !PhotoPolicy.friendShare) return widget.fallback;
    final ps = PhotoService.of(st.cloud);
    return ListenableBuilder(
      listenable: ps,
      builder: (context, _) {
        _f = ps.photoOf(widget.uid);
        return FutureBuilder<Uint8List?>(
          future: _f,
          builder: (context, snap) {
            final b = snap.data;
            if (b == null) return widget.fallback;
            return ClipOval(child: Image.memory(b, width: widget.size, height: widget.size, fit: BoxFit.cover, gaplessPlayback: true)); // oval-ok: गोल अवतार-फ़ोटो
          },
        );
      },
    );
  }
}

/// अपनी फ़ोटो की हालत
class MyPhotoState {
  MyPhotoState._(this.has, this.shared, this.canShare);
  factory MyPhotoState.of(AppState st) {
    final local = ProfileLook.of(st).photo;
    final up = st.cloud.signedIn ? PhotoService.of(st.cloud).mine : null;
    return MyPhotoState._(local != null || up != null, up != null && (local == null || listEquals(local, up)), PhotoPolicy.canShare(st));
  }

  /// फ़ोटो लगी है · वही फ़ोटो दोस्तों को दिख रही है · दोस्तों को दिखाने की छूट है
  final bool has, shared, canShare;

  /// फ़ोटो किसे दिखती है, एक पंक्ति (l10n key)
  String get noteKey => shared
      ? 'gp_ph_note_shared'
      : canShare
          ? (has ? 'gp_ph_note_notyet' : 'gp_ph_note_adult')
          : 'gp_ph_local';
}

/// इसी फ़ोन की फ़ोटो दोस्तों को भी (18+)। null = ठीक; वरना l10n key
Future<String?> shareMyPhoto(AppState st) async {
  final b = ProfileLook.of(st).photo;
  if (b == null || !PhotoPolicy.canShare(st)) return 'cl_not_signed';
  return PhotoService.of(st.cloud).setMine(b);
}

/// फ़ोटो हटाकर हर जगह कार्टून। दोस्तों को दिख रही हो तो पहले वहाँ से हटे (नेट न हो तो कुछ न बदले, ताकि "हटी" झूठ न हो)।
Future<void> removeMyPhoto(BuildContext context) async {
  final st = AppScope.read(context);
  final look = ProfileLook.of(st);
  final ps = st.cloud.signedIn ? PhotoService.of(st.cloud) : null;
  final e = ps?.mine != null ? await ps!.removeMine() : null;
  if (e == null) look.removePhoto();
  if (context.mounted) toast(context, st.s.t(e ?? 'gp_ph_now_cartoon'));
}

/// "मेरी फ़ोटो" (साथी पन्ना / अपना प्रोफ़ाइल): फ़ोटो चुनें (काटें) / हटाएँ, और 18+ हों तो दोस्तों को दिखाना/हटाना।
class MyPhotoBox extends StatefulWidget {
  const MyPhotoBox({super.key, required this.fallback, this.pick});
  final Widget fallback;

  /// टेस्ट: picker की जगह
  final Future<Uint8List?> Function()? pick;
  @override
  State<MyPhotoBox> createState() => _MyPhotoBoxState();
}

class _MyPhotoBoxState extends State<MyPhotoBox> {
  bool busy = false;

  Future<void> _run(Future<void> Function() f) async {
    setState(() => busy = true);
    try {
      await f();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final look = ProfileLook.of(st);
    final ps = st.cloud.signedIn ? PhotoService.of(st.cloud) : null;
    return ListenableBuilder(
      listenable: Listenable.merge([look, ?ps]),
      builder: (context, _) {
        final ph = MyPhotoState.of(st);
        final has = ph.has, shared = ph.shared, canShare = ph.canShare;
        return InfoBox(
          key: const ValueKey('my_photo_box'),
          tone: C.ol,
          child: Row(children: [
            ClipPath(clipper: const _Hex(), child: MyPhotoOr(size: 52, fallback: widget.fallback)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('s7_ph_title'), style: ts(14.5, w: FontWeight.w800)),
                Text(s.t(ph.noteKey), key: const ValueKey('ph_privacy'), style: ts(12.5, c: C.muted, h: 1.25)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  GameBtn(
                      key: const ValueKey('ph_pick'), label: s.t(has ? 's7_ph_change' : 's7_ph_pick'), kind: GameBtnKind.accent, color: const Duo(0xFF0E86C7, 0xFF0E86C7, 0xFF1457B8),
                      icon: Icons.add_a_photo_rounded, expand: false, height: Plain.h(38), fontSize: 13,
                      onTap: busy ? null : () => _run(() => pickAndSetMyPhoto(context, pick: widget.pick))),
                  if (has)
                    GameBtn(key: const ValueKey('ph_remove'), label: s.t('s7_ph_remove'), kind: GameBtnKind.dark, color: C.red, icon: Icons.delete_outline_rounded, expand: false, height: 38, fontSize: 13, onTap: busy ? null : () => _run(() => removeMyPhoto(context))),
                  if (canShare && look.photo != null && !shared)
                    GameBtn(key: const ValueKey('ph_share'), label: s.t('gp_ph_share'), kind: GameBtnKind.dark, color: C.ol, icon: Icons.group_rounded, expand: false, height: 38, fontSize: 13,
                        onTap: busy ? null : () => _run(() async {
                              final e = await shareMyPhoto(st);
                              if (context.mounted) toast(context, s.t(e ?? 's7_ph_saved'));
                            })),
                  // फ़ोटो केवल अपने फ़ोन पर रखनी हो: दोस्तों से हटाने का रास्ता हमेशा
                  if (shared && look.photo != null)
                    GameBtn(key: const ValueKey('ph_unshare'), label: s.t('gp_ph_unshare'), kind: GameBtnKind.danger, icon: Icons.cloud_off_rounded, expand: false, height: 38, fontSize: 13,
                        onTap: busy ? null : () => _run(() async {
                              final e = await ps!.removeMine();
                              if (context.mounted) toast(context, s.t(e ?? 'gp_ph_unshared'));
                            })),
                ]),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

class _Hex extends CustomClipper<Path> {
  const _Hex();
  @override
  Path getClip(Size size) => hexPath(size);
  @override
  bool shouldReclip(_Hex o) => false;
}

/// टेस्ट: सिस्टम picker की जगह (null = असली Photo Picker)
Future<Uint8List?> Function()? debugPhotoPicker;

/// फ़ोटो चुनें → काटें (षट्कोण-झलक, खिसकाएँ/ज़ूम) → 256×256 JPEG → इसी फ़ोन में। true = लगी।
Future<bool> pickAndSetMyPhoto(BuildContext context, {Future<Uint8List?> Function()? pick}) async {
  final st = AppScope.read(context);
  final s = st.s;
  final raw = await (pick ?? debugPhotoPicker ?? pickGalleryPhoto)();
  if (raw == null || !context.mounted) return false;
  final prep = await compute(prepareForCrop, raw);
  if (!context.mounted) return false;
  if (prep == null) {
    toast(context, s.t('qa_photo_fail'));
    return false;
  }
  final job = await showPhotoCrop(context, prep.$1, prep.$2, prep.$3);
  if (job == null || !context.mounted) return false;
  final jpg = await compute(cropAvatarSquare, job);
  if (!context.mounted) return false;
  if (jpg == null) {
    toast(context, s.t('qa_photo_fail'));
    return false;
  }
  ProfileLook.of(st).setPhoto(jpg);
  // 18+: वही फ़ोटो दोस्तों को भी (काटने के पन्ने पर यह लिखा था)
  if (!PhotoPolicy.canShare(st)) {
    toast(context, s.t('gp_ph_saved'));
    return true;
  }
  final e = await shareMyPhoto(st);
  if (context.mounted) toast(context, s.t(e == null ? 's7_ph_saved' : 'gp_ph_saved_wait'));
  return true;
}

/// फ़ोटो काटने का पन्ना: चौकोर खिड़की में षट्कोण-रेखा; उँगली से खिसकाएँ/ज़ूम। null = रद्द।
Future<CropJob?> showPhotoCrop(BuildContext context, Uint8List bytes, int w, int h) =>
    showDialog<CropJob>(context: context, builder: (_) => PhotoCropDialog(bytes: bytes, width: w, height: h));

class PhotoCropDialog extends StatefulWidget {
  const PhotoCropDialog({super.key, required this.bytes, required this.width, required this.height});
  final Uint8List bytes;
  final int width, height;
  @override
  State<PhotoCropDialog> createState() => _PhotoCropDialogState();
}

class _PhotoCropDialogState extends State<PhotoCropDialog> {
  final _ctrl = TransformationController();
  double? _v;

  int get _m => widget.width < widget.height ? widget.width : widget.height;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// खिड़की [v] में दिखता चौकोर → मूल चित्र के pixel
  CropJob _job(double v) {
    final m = _ctrl.value;
    final sc = m.getMaxScaleOnAxis();
    final t = m.getTranslation();
    final k = _m / v; // child-इकाई → pixel
    final side = (v / sc * k).round();
    return CropJob(widget.bytes, left: (-t.x / sc * k).round(), top: (-t.y / sc * k).round(), side: side);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final v = (MediaQuery.sizeOf(context).width - 96).clamp(180.0, 300.0);
    final cw = v * widget.width / _m, ch = v * widget.height / _m;
    if (_v != v) {
      _v = v;
      _ctrl.value = Matrix4.translationValues(-(cw - v) / 2, -(ch - v) / 2, 0);
    }
    return Dialog(
      key: const ValueKey('photo_crop'),
      backgroundColor: const Duo(0xFF111631, 0xFFFFFDF6, 0xFFFFFFFF),
      shape: const ChamferShape(cut: 12, side: BorderSide(color: Duo(0xFFFFC233, 0xFF7C5803, 0xFF1457B8), width: 1.4)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(s.t('gp_crop_t'), style: ts(17, w: FontWeight.w800, c: const Duo(0xFFFFD45C, 0xFF775903, 0xFF1457B8))),
          const SizedBox(height: 2),
          Text(s.t(PhotoPolicy.canShare(AppScope.of(context)) ? 'gp_ph_note_adult' : 'gp_ph_local'),
              key: const ValueKey('crop_who'), textAlign: TextAlign.center, style: ts(12.5, c: C.greenText, w: FontWeight.w700, h: 1.2)),
          const SizedBox(height: 2),
          Text(s.t('gp_crop_s'), textAlign: TextAlign.center, style: ts(12.5, c: C.muted, h: 1.2)),
          const SizedBox(height: 10),
          SizedBox(
            width: v,
            height: v,
            child: Stack(children: [
              ClipRect(
                child: InteractiveViewer(
                  key: const ValueKey('crop_viewer'),
                  transformationController: _ctrl,
                  constrained: false,
                  minScale: 1,
                  maxScale: 4,
                  boundaryMargin: EdgeInsets.zero,
                  child: SizedBox(width: cw, height: ch, child: Image.memory(widget.bytes, fit: BoxFit.fill, gaplessPlayback: true)),
                ),
              ),
              IgnorePointer(child: CustomPaint(size: Size(v, v), painter: _CropMask())),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: GameBtn(key: const ValueKey('crop_cancel'), label: s.t('cancel'), kind: GameBtnKind.dark, onTap: () => Navigator.pop(context))),
            const SizedBox(width: 8),
            Expanded(child: GameBtn(key: const ValueKey('crop_ok'), label: s.t('gp_crop_ok'), icon: Icons.check_rounded, onTap: () => Navigator.pop(context, _job(v)))),
          ]),
        ]),
      ),
    );
  }
}

/// षट्कोण के बाहर धुंधला + सुनहरी षट्कोण-रेखा
class _CropMask extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final hw = size.height / 1.08;
    final r = Rect.fromLTWH((size.width - hw) / 2, 0, hw, size.height);
    final hex = hexPath(r.size).shift(r.topLeft);
    final outside = Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), hex);
    canvas.drawPath(outside, Paint()..color = const Color(0x99000000));
    canvas.drawPath(hex, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = const Duo(0xFFFFC233, 0xFF7C5803, 0xFF1457B8));
    canvas.drawRect((Offset.zero & size).deflate(.5), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Duo(0x55FFFFFF, 0x5514192E, 0x5517212F));
  }

  @override
  bool shouldRepaint(_CropMask o) => false;
}

/// सिस्टम Photo Picker (कोई अनुमति नहीं)
Future<Uint8List?> pickGalleryPhoto() async {
  final p = ImagePickerPlatform.instance;
  if (p is ImagePickerAndroid) p.useAndroidPhotoPicker = true;
  final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024, imageQuality: 90);
  return f?.readAsBytes();
}

/// दोस्त की फ़ोटो (हो तो) + "शिकायत करें और छिपाएँ"
class FriendPhotoActions extends StatelessWidget {
  const FriendPhotoActions({super.key, required this.uid, required this.username});
  final String uid, username;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    if (!st.cloud.signedIn) return const SizedBox.shrink();
    final ps = PhotoService.of(st.cloud);
    return ListenableBuilder(
      listenable: ps,
      builder: (context, _) {
        // नीति बंद: दोस्तों की फ़ोटो दिखती ही नहीं, तो शिकायत-बटन भी नहीं (छिपाई हुई को वापस दिखाने का बटन भी नहीं)
        if (!PhotoPolicy.friendShare) return const SizedBox.shrink();
        if (ps.hidden.contains(uid)) {
          return TextButton.icon(
            onPressed: () => ps.unhide(uid),
            icon: const Icon(Icons.visibility_rounded, size: 18),
            label: Text(s.t('s7_ph_unhide')),
          );
        }
        return FutureBuilder<Uint8List?>(
          future: ps.photoOf(uid),
          builder: (context, snap) {
            if (snap.data == null) return const SizedBox.shrink();
            return Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('ph_report'),
                onPressed: () async {
                  final ok = await confirm(context, s.t('s7_ph_report_q'), s.t('s7_ph_report_b'), s.t('s7_ph_report'));
                  if (!ok) return;
                  await ps.reportAndHide(uid, username);
                  if (context.mounted) toast(context, s.t('s7_ph_reported'));
                },
                icon: const Icon(Icons.flag_outlined, size: 18, color: C.redText),
                label: Text(s.t('s7_ph_report'), style: const TextStyle(color: C.redText)),
              ),
            );
          },
        );
      },
    );
  }
}
