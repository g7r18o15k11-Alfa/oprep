import 'dart:async';

import 'safe_notifier.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';

import '../physical/physical_photos.dart' show PhysicalPhotoFiles;
import 'storage.dart';

/// oprep_physical के models (PET टेस्ट, GPS दौड़, वज़न, शरीर, रिकॉर्ड) — इसी फ़ोन में JSON।
/// PET का स्कोर store नहीं होता — PetEngine.score से निकाला जाता है (package का नियम)।
class PhysicalStore extends ChangeNotifier with SafeNotifier {
  PhysicalStore(this._store);
  final Store _store;
  static const key = 'oprep_physical_v2';

  List<PetTestEntry> pet = [];
  List<RunSession> runs = [];
  List<WeightEntry> weights = [];
  List<PhysicalRecord> records = [];
  BodyProfile? body;

  /// कूद/गोले की अपनी फ़ोटो; path = documents folder के हिसाब से (PhysicalPhotoFiles)
  List<PhotoRef> photos = [];

  /// कैमरा/गैलरी खुली है और फ़ोटो अभी लौटी नहीं (path ख़ाली)
  PhotoRef? pendingPhoto;
  bool notifAsked = false;

  /// फ़िज़िकल पन्ने पर चुनी परीक्षा (PetExam.id); ऐप की पढ़ाई वाली परीक्षा से अलग। null = अभी चुनी नहीं
  String? petExam;

  /// रनिंग कोच छात्र को क्या कहकर बुलाए (केवल इसी फ़ोन में)। null = कभी बदला नहीं (तब प्रोफ़ाइल का नाम), '' = बिना नाम
  String? coachName;

  /// रनिंग घड़ी पर चुना लक्ष्य (सेकंड): "sipahi_male" → 300 (RunTarget.keyOf)। न हो = परीक्षा का अपना
  Map<String, int> runTargets = {};

  /// रनिंग घड़ी की सेटिंग: आवाज़, हौसला, ट्रैक, धूप, घड़ी का रूप। पुराने डेटा में न हो तो शुरुआती मान
  RunSettings runSettings = const RunSettings();

  void load() {
    final j = _store.read(key);
    if (j == null) return;
    List<T> list<T>(String k, T Function(Map<String, dynamic>) f) =>
        [for (final e in (j[k] as List? ?? const [])) f((e as Map).cast<String, dynamic>())];
    try {
      pet = list('pet', PetTestEntry.fromJson);
      runs = list('runs', RunSession.fromJson);
      weights = list('weights', WeightEntry.fromJson);
      records = list('records', PhysicalRecord.fromJson);
      final b = j['body'];
      body = b is Map ? BodyProfile.fromJson(b.cast<String, dynamic>()) : null;
    } catch (_) {/* पुराना/ख़राब डेटा — ख़ाली से शुरू */}
    // फ़ोटो अलग से: एक ख़राब पंक्ति से न बाकी फ़ोटो जाएँ, न अभ्यास
    PhotoRef? photo(Object? v) {
      try {
        return PhotoRef.fromJson((v as Map).cast<String, dynamic>());
      } catch (_) {
        return null;
      }
    }

    photos = [if (j['photos'] case final List l) for (final v in l) ?photo(v)];
    pendingPhoto = photo(j['photoPending']);
    notifAsked = j['notif'] == true;
    petExam = j['petExam'] as String?;
    coachName = j['coachName'] as String?;
    runTargets = {
      if (j['runTargets'] case final Map m)
        for (final MapEntry(:key, :value) in m.entries)
          if (key is String && value is int) key: value,
    };
    runSettings = RunSettings.fromJson(j['runSettings']);
  }

  void _save() {
    _store.write(key, {
      'pet': [for (final e in pet) e.toJson()],
      'runs': [for (final e in runs) e.toJson()],
      'weights': [for (final e in weights) e.toJson()],
      'records': [for (final e in records.take(200)) e.toJson()],
      'body': body?.toJson(),
      if (photos.isNotEmpty) 'photos': [for (final p in photos) p.toJson()],
      if (pendingPhoto != null) 'photoPending': pendingPhoto!.toJson(),
      'notif': notifAsked,
      if (petExam != null) 'petExam': petExam,
      if (coachName != null) 'coachName': coachName,
      if (runTargets.isNotEmpty) 'runTargets': runTargets,
      if (runSettings != const RunSettings()) 'runSettings': runSettings.toJson(),
    });
    notifyListeners();
  }

  /// उसी दिन + परीक्षा की entry हो तो उसी में मिले (दोहराव नहीं, दूसरी स्पर्धाएँ नहीं मिटतीं)
  void addPet(PetTestEntry e) {
    pet = mergePetEntry(pet, e).entries;
    _save();
  }

  /// उस दिन की उसी परीक्षा की entry हटाएँ (दूसरी परीक्षाएँ अछूती)
  void removePet(PetTestEntry e) {
    pet = removePetEntry(pet, e);
    _save();
  }

  void removeRun(RunSession r) {
    runs = [for (final x in runs) if (x.startedAt != r.startedAt) x];
    _save();
  }

  void addRun(RunSession r) {
    runs.add(r);
    _save();
  }

  void addWeight(WeightEntry w) {
    weights.add(w);
    _save();
  }

  void addRecord(PhysicalRecord r) {
    records.insert(0, r);
    _save();
  }

  void setBody(BodyProfile b) {
    body = b;
    _save();
  }

  void addPhoto(PhotoRef p) {
    photos = [...photos, p];
    _save();
  }

  void removePhoto(String path) {
    photos = [for (final x in photos) if (x.path != path) x];
    _save();
  }

  void setPendingPhoto(PhotoRef? p) {
    if (p == pendingPhoto) return;
    pendingPhoto = p;
    _save();
  }

  void setPetExam(String id) {
    petExam = id;
    _save();
  }

  void setCoachName(String name) {
    coachName = name;
    _save();
  }

  void setRunTarget(String key, int seconds) {
    runTargets = {...runTargets, key: seconds};
    _save();
  }

  void setRunSettings(RunSettings x) {
    runSettings = x;
    _save();
  }

  void markNotifAsked() {
    notifAsked = true;
    _save();
  }

  void reset() {
    pet = [];
    runs = [];
    weights = [];
    records = [];
    body = null;
    photos = [];
    pendingPhoto = null;
    notifAsked = false;
    petExam = null;
    coachName = null;
    runTargets = {};
    runSettings = const RunSettings();
    // सारा डेटा मिटाया गया (केवल दोबारा पढ़ना नहीं): फ़ोटो की फ़ाइलें भी हटें
    if (_store.read(key) == null) unawaited(PhysicalPhotoFiles.wipe());
    notifyListeners();
  }
}
