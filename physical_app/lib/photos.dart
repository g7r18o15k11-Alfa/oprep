// कूद और गोले की अपनी फ़ोटो: फ़ाइलें ऐप के documents folder में (physical_photos/<परीक्षा>/<स्पर्धा>/<तारीख़>_<n>.jpg)।
// app/lib/physical/physical_photos.dart की प्रति। ऐप इन्हें कहीं upload नहीं करता; "Drive में सहेजें" = फ़ोन की share sheet।
import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:path_provider/path_provider.dart';

import 'physical_store.dart';
import 'share.dart' show shareFiles;
import 'store.dart' show dayKey;
import 'ui.dart' show toast;

/// फ़ाइलों का काम। store में रास्ता documents folder के हिसाब से (relative) रहता है।
class PhysicalPhotoFiles {
  static const folder = 'physical_photos';

  /// टेस्ट में बदला जा सकता है
  static Future<Directory> Function() documents = getApplicationDocumentsDirectory;

  /// [from] की प्रति बनाकर relative रास्ता लौटाता है
  static Future<String> save(File from, PetExam exam, PetEvent event, DateTime day) async {
    final rel = '$folder/${exam.id}/${event.id}';
    final docs = (await documents()).path;
    await Directory('$docs/$rel').create(recursive: true);
    var n = 1;
    while (File('$docs/$rel/${dayKey(day)}_$n.jpg').existsSync()) {
      n++;
    }
    final path = '$rel/${dayKey(day)}_$n.jpg';
    await from.copy('$docs/$path');
    return path;
  }

  /// वही नाम आगे दोबारा बन सकता है: याद में पड़ा पुराना चित्र न दिखे
  static void forgetImages() => PaintingBinding.instance.imageCache
    ..clear()
    ..clearLiveImages();

  static Future<void> delete(String rel) async {
    final f = File('${(await documents()).path}/$rel');
    if (f.existsSync()) await f.delete();
    forgetImages();
  }

  /// "सारा डेटा मिटाएँ": सब फ़ोटो भी
  static Future<void> wipe() async {
    try {
      final d = Directory('${(await documents()).path}/$folder');
      if (d.existsSync()) await d.delete(recursive: true);
      forgetImages();
    } catch (_) {/* folder न मिले (टेस्ट) */}
  }
}

/// फ़ोटो-बटन। विफलता पर छोटी सूचना, रद्द करने पर कुछ नहीं।
class PhysicalPhotos {
  PhysicalPhotos(this.store);
  final PhysicalStore store;

  /// टेस्ट में बदला जा सकता है
  static Future<XFile?> Function(ImageSource source) pick = (source) {
    // सिस्टम का Photo Picker: storage की अनुमति नहीं
    final p = ImagePickerPlatform.instance;
    if (p is ImagePickerAndroid) p.useAndroidPhotoPicker = true;
    return ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 80);
  };
  static Future<XFile?> Function() lost = () async => (await ImagePicker().retrieveLostData()).file;
  static bool _busy = false;

  Future<void> add(BuildContext context, PetExam exam, PetEvent event, {required DateTime day, required String lang}) async {
    if (_busy) return;
    _busy = true;
    final s = PStrings(lang);
    var camera = false;
    try {
      final c = await showPhotoSourceSheet(context, lang: lang, date: day);
      if (c == null) return;
      camera = c;
      // कैमरा खुला रहते Android ऐप बंद कर दे तो लौटने पर पता रहे कि फ़ोटो किसकी थी
      store.setPendingPhoto(PhotoRef(exam: exam, event: event, date: day, path: ''));
      final f = await pick(camera ? ImageSource.camera : ImageSource.gallery);
      store.setPendingPhoto(null);
      if (f != null) await _keep(File(f.path), exam, event, day);
    } catch (_) {
      store.setPendingPhoto(null);
      if (context.mounted) toast(context, s.t(camera ? 'ph_cam_fail' : 'ph_add_fail'));
    } finally {
      _busy = false;
    }
  }

  /// पिछली बार कैमरे के बीच ऐप बंद हो गई थी? वह फ़ोटो अब जोड़ें।
  Future<void> recover() async {
    final p = store.pendingPhoto;
    if (p == null || _busy) return;
    store.setPendingPhoto(null);
    try {
      final f = await lost();
      if (f != null) await _keep(File(f.path), p.exam, p.event, p.date);
    } catch (_) {/* नहीं मिली: छात्र दोबारा जोड़ लेगा */}
  }

  Future<void> _keep(File f, PetExam exam, PetEvent event, DateTime day) async {
    final path = await PhysicalPhotoFiles.save(f, exam, event, day);
    store.addPhoto(PhotoRef(exam: exam, event: event, date: day, path: path));
    try {
      await f.delete(); // picker की अस्थायी प्रति
    } catch (_) {}
  }

  /// [p].path = store वाला relative रास्ता
  Future<void> delete(PhotoRef p) async {
    store.removePhoto(p.path);
    try {
      await PhysicalPhotoFiles.delete(p.path);
    } catch (_) {/* फ़ाइल पहले ही नहीं थी */}
  }

  /// [p].path = पूरा रास्ता
  static Future<void> share(BuildContext context, PhotoRef p, String lang) async {
    final s = PStrings(lang);
    try {
      await shareFiles([XFile(p.path, mimeType: 'image/jpeg')], '${eventName(s, p.event)} · ${p.date.day} ${s.month(p.date.month)} ${p.date.year}');
    } catch (_) {
      if (context.mounted) toast(context, s.t('ph_share_fail'));
    }
  }
}
