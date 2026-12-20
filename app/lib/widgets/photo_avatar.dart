// v0.3.7 दोस्तों वाली प्रोफ़ाइल फ़ोटो (cloud/photo_service.dart) — सिर्फ़ ख़ुद को और आपसी मित्रों को। बाकी हर जगह कार्टून-अवतार।
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';

import '../cloud/photo_service.dart';
import 'common.dart';

/// मेरी फ़ोटो (हो तो) — नहीं तो [fallback]
class MyPhotoOr extends StatelessWidget {
  const MyPhotoOr({super.key, required this.size, required this.fallback});
  final double size;
  final Widget fallback;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    if (!st.cloud.signedIn) return fallback;
    final ps = PhotoService.of(st.cloud);
    return ListenableBuilder(
      listenable: ps,
      builder: (context, _) {
        final b = ps.mine;
        return b == null ? fallback : Image.memory(b, key: const ValueKey('my_photo'), width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true);
      },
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
    if (!st.cloud.signedIn) return widget.fallback;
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

/// "मेरी फ़ोटो — सिर्फ़ दोस्तों को दिखती है": चुनें (सिस्टम Photo Picker) / हटाएँ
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

  Future<void> _set() async {
    final st = AppScope.read(context);
    final s = st.s;
    final raw = await (widget.pick ?? pickGalleryPhoto)();
    if (raw == null || !mounted) return;
    setState(() => busy = true);
    final jpg = await compute(compressAvatar, raw);
    final e = jpg == null ? 'qa_photo_fail' : await PhotoService.of(st.cloud).setMine(jpg);
    if (!mounted) return;
    setState(() => busy = false);
    toast(context, s.t(e ?? 's7_ph_saved'));
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final ps = PhotoService.of(st.cloud);
    return ListenableBuilder(
      listenable: ps,
      builder: (context, _) {
        final has = ps.mine != null;
        return InfoBox(
          key: const ValueKey('my_photo_box'),
          tone: C.ol,
          child: Row(children: [
            ClipOval(child: MyPhotoOr(size: 52, fallback: widget.fallback)), // oval-ok: गोल अवतार-फ़ोटो
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('s7_ph_title'), style: ts(14.5, w: FontWeight.w800)),
                Text(s.t('s7_ph_sub'), style: ts(12.5, c: C.muted, h: 1.25)),
                const SizedBox(height: 6),
                Row(children: [
                  Flexible(
                    child: TonalBtn(s.t(has ? 's7_ph_change' : 's7_ph_pick'),
                        key: const ValueKey('ph_pick'), color: C.ol, icon: Icons.add_a_photo_rounded, expand: false, onPressed: busy || !st.cloud.signedIn ? null : _set),
                  ),
                  if (has) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: TonalBtn(s.t('s7_ph_remove'), key: const ValueKey('ph_remove'), color: C.red, icon: Icons.delete_outline_rounded, expand: false, onPressed: () async {
                        final e = await ps.removeMine();
                        if (context.mounted) toast(context, s.t(e ?? 's7_ph_removed'));
                      }),
                    ),
                  ],
                ]),
              ]),
            ),
          ]),
        );
      },
    );
  }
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
    final ps = PhotoService.of(st.cloud);
    return ListenableBuilder(
      listenable: ps,
      builder: (context, _) {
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
