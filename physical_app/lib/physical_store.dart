import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:oprep_physical/oprep_physical.dart';

import 'safe_notifier.dart';
import 'store.dart';

/// oprep_physical के models (PET टेस्ट, GPS दौड़, वज़न, शरीर, रिकॉर्ड, फ़ोटो के पते), इसी फ़ोन में JSON।
/// app/lib/core/physical_store.dart की प्रति; PET का स्कोर कभी नहीं सहेजा जाता (PetEngine.score से निकलता है)।
class PhysicalStore extends ChangeNotifier with SafeNotifier {
  PhysicalStore(this._store);
  final Store _store;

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

  /// पहले पन्ने पर अभी चुनी परीक्षा (PetExam.id)। null = अभी चुनी नहीं
  String? petExam;

  /// रनिंग घड़ी पर लिखा नाम। null = कभी बदला नहीं (तब प्रोफ़ाइल का), '' = बिना नाम
  String? coachName;

  /// रनिंग घड़ी पर चुना लक्ष्य (सेकंड): RunTarget.keyOf → सेकंड
  Map<String, int> runTargets = {};

  /// रनिंग घड़ी की सेटिंग: आवाज़, हौसला, ट्रैक, धूप, घड़ी का रूप। पुराने डेटा में न हो तो शुरुआती मान
  RunSettings runSettings = const RunSettings();

  /// ख़ुद नापे ट्रैक, नया पहले
  List<MyTrack> tracks = [];

  void load() {
    final j = _store.read(Store.logKey);
    if (j != null) _from(j);
  }

  static List<T> _list<T>(Map<String, dynamic> j, String k, T Function(Map<String, dynamic>) f) =>
      [for (final e in (j[k] as List? ?? const [])) f((e as Map).cast<String, dynamic>())];

  /// बैकअप की फ़ाइल जाँचना: एक भी पंक्ति ख़राब हो तो त्रुटि (कुछ बदलने से पहले)। लौटाता है: (नापें, दौड़ें, फ़ोटो)
  static (int, int, int) check(Map<String, dynamic> j) {
    final pet = _list(j, 'pet', PetTestEntry.fromJson), runs = _list(j, 'runs', RunSession.fromJson), photos = _list(j, 'photos', PhotoRef.fromJson);
    _list(j, 'weights', WeightEntry.fromJson);
    _list(j, 'records', PhysicalRecord.fromJson);
    if (j['body'] case final Map b) BodyProfile.fromJson(b.cast<String, dynamic>());
    return (pet.length, runs.length, photos.length);
  }

  void _from(Map<String, dynamic> j) {
    try {
      pet = _list(j, 'pet', PetTestEntry.fromJson);
      runs = _list(j, 'runs', RunSession.fromJson);
      weights = _list(j, 'weights', WeightEntry.fromJson);
      records = _list(j, 'records', PhysicalRecord.fromJson);
      final b = j['body'];
      body = b is Map ? BodyProfile.fromJson(b.cast<String, dynamic>()) : null;
    } catch (_) {/* ख़राब डेटा: जितना पढ़ा गया उतना */}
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
    tracks = [
      if (j['tracks'] case final List l)
        for (final x in l)
          if (x case {'name': final String n, 'm': final int m}) (name: n, meters: m),
    ];
  }

  Map<String, dynamic> toJson() => {
        'pet': [for (final e in pet) e.toJson()],
        'runs': [for (final e in runs) e.toJson()],
        'weights': [for (final e in weights) e.toJson()],
        'records': [for (final e in records.take(200)) e.toJson()],
        'body': body?.toJson(),
        if (photos.isNotEmpty) 'photos': [for (final p in photos) p.toJson()],
        if (pendingPhoto != null) 'photoPending': pendingPhoto!.toJson(),
        'notif': notifAsked,
        'petExam': ?petExam,
        'coachName': ?coachName,
        if (runTargets.isNotEmpty) 'runTargets': runTargets,
        if (tracks.isNotEmpty) 'tracks': [for (final t in tracks) {'name': t.name, 'm': t.meters}],
        if (runSettings != const RunSettings()) 'runSettings': runSettings.toJson(),
      };

  void _save() {
    unawaited(_store.write(Store.logKey, toJson()));
    notifyListeners();
  }

  /// बैकअप से: सब कुछ बदलें (सूचना की अनुमति इसी फ़ोन की रहती है)
  void replace(Map<String, dynamic> j) {
    final asked = notifAsked;
    _clear();
    _from(j);
    pendingPhoto = null;
    notifAsked = asked;
    _save();
  }

  /// उसी दिन + परीक्षा की entry हो तो उसी में मिले (दोहराव नहीं, दूसरी स्पर्धाएँ नहीं मिटतीं)
  void addPet(PetTestEntry e) {
    pet = mergePetEntry(pet, e).entries;
    _save();
  }

  void removePet(PetTestEntry e) {
    pet = removePetEntry(pet, e);
    _save();
  }

  void removeRun(RunSession r) {
    runs = [for (final x in runs) if (x.startedAt != r.startedAt) x];
    _save();
  }

  void addRun(RunSession r) {
    runs = [...runs, r];
    _save();
  }

  void addWeight(WeightEntry w) {
    weights = [...weights, w];
    _save();
  }

  void addRecord(PhysicalRecord r) {
    records = [r, ...records];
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

  void setCoachName(String? name) {
    coachName = name;
    _save();
  }

  void setRunTarget(String key, int seconds) {
    runTargets = {...runTargets, key: seconds};
    _save();
  }

  void setTracks(List<MyTrack> x) {
    tracks = x;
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

  void _clear() {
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
    tracks = [];
    runSettings = const RunSettings();
  }

  Future<void> wipe() async {
    _clear();
    await _store.remove(Store.logKey);
    notifyListeners();
  }
}
