import 'safe_notifier.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';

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
  bool notifAsked = false;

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
    notifAsked = j['notif'] == true;
  }

  void _save() {
    _store.write(key, {
      'pet': [for (final e in pet) e.toJson()],
      'runs': [for (final e in runs) e.toJson()],
      'weights': [for (final e in weights) e.toJson()],
      'records': [for (final e in records.take(200)) e.toJson()],
      'body': body?.toJson(),
      'notif': notifAsked,
    });
    notifyListeners();
  }

  void addPet(PetTestEntry e) {
    pet.add(e);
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
    notifAsked = false;
    notifyListeners();
  }
}
