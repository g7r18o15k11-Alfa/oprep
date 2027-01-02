import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'photos.dart' show PhysicalPhotoFiles;
import 'physical_store.dart';
import 'safe_notifier.dart';
import 'share.dart' show PhysicalShare;
import 'store.dart';

/// 'M' / 'F' / 'T'। थर्ड जेंडर पर महिला वर्ग के नियम लगते हैं (OPrep जैसा), पर रिपोर्ट में लिंग नहीं लिखा जाता।
PetGender petGenderOf(String g) => g == 'M' ? PetGender.male : PetGender.female;

/// इस लिंग के लिए जिन परीक्षाओं में फ़िज़िकल है (package से; नई परीक्षा अपने-आप आ जाती है)
List<PetExam> examsFor(String gender) => [
      for (final e in PetExam.values) if (PetEngine.rules(e, petGenderOf(gender)).available) e,
    ];

/// PRO अनुभव वाली फ़्री दौड़ें
const kFreeRuns = 3;

/// तीन थीम
const kLooks = ['dark', 'light', 'white'];

/// पूरे ऐप की स्थिति: छात्र, भाषा, थीम, आवाज़, और अभ्यास ([physical])
class AppState extends ChangeNotifier with SafeNotifier {
  AppState(this.store, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    physical = PhysicalStore(store)..load();
    _from(store.read(Store.profileKey) ?? const {});
    physical.addListener(notifyListeners);
    _recover();
  }

  /// पिछली बार दौड़ के बीच ऐप बंद हो गया था: वहाँ तक की दौड़ (एक बार बताने के लिए)
  RunSession? recovered;

  void _recover() {
    final j = store.read(Store.liveKey);
    if (j == null) return;
    unawaited(store.remove(Store.liveKey));
    try {
      final r = RunSession.fromJson(j);
      if (physical.runs.any((x) => x.startedAt == r.startedAt)) return;
      physical.addRun(recovered = r);
    } catch (_) {}
  }

  static Future<AppState> create() async => AppState(Store(await SharedPreferences.getInstance()));

  final Store store;
  final DateTime Function() _clock;
  late final PhysicalStore physical;
  DateTime get now => _clock();

  String name = '', gender = '', lang = 'hi', look = 'dark';
  List<String> exams = [];
  bool sound = true, onboarded = false, langChosen = false;

  /// पूरी हुई दौड़ें (PRO अनुभव की पहली [kFreeRuns] फ़्री); बीच में छोड़ी दौड़ नहीं गिनी जाती
  int fullRuns = 0;

  /// PRO कब तक
  DateTime? proUntil;
  bool get pro => proUntil != null && now.isBefore(proUntil!);
  int get freeLeft => fullRuns >= kFreeRuns ? 0 : kFreeRuns - fullRuns;
  bool get locked => !pro && freeLeft == 0;

  /// एक बार अपने-आप सुनाया जा चुका मार्गदर्शन
  Set<String> heard = {};

  /// बैकअप लौटाने या मिटाने पर बढ़ता है: पहला पन्ना अपनी पुरानी प्रति छोड़कर नए सिरे से बने
  int epoch = 0;

  String s(String hi, String en) => lang == 'en' ? en : hi;

  void _from(Map<String, dynamic> j) {
    T pick<T>(Object? v, T other) => v is T ? v : other;
    name = pick(j['name'], '');
    gender = const ['M', 'F', 'T'].contains(j['gender']) ? j['gender'] as String : '';
    lang = j['lang'] == 'en' ? 'en' : 'hi';
    look = kLooks.contains(j['look']) ? j['look'] as String : 'dark';
    sound = j['sound'] != false;
    heard = {if (j['heard'] case final List l) for (final x in l) '$x'};
    final known = {for (final e in PetExam.values) e.id};
    exams = [if (j['exams'] case final List l) for (final x in l) if (known.contains(x)) x as String];
    langChosen = j['langChosen'] == true;
    fullRuns = pick(j['fullRuns'], 0);
    proUntil = DateTime.tryParse(pick(j['proUntil'], ''));
    onboarded = j['onboarded'] == true && gender.isNotEmpty && exams.isNotEmpty;
  }

  Map<String, dynamic> toJson() => {
        'name': name, 'gender': gender, 'exams': exams, 'lang': lang, 'look': look, 'sound': sound,
        'heard': heard.toList(), 'onboarded': onboarded,
        'langChosen': langChosen, 'fullRuns': fullRuns, if (proUntil != null) 'proUntil': proUntil!.toIso8601String(), //
      };

  void _save() {
    unawaited(store.write(Store.profileKey, toJson()));
    notifyListeners();
  }

  void setLang(String l) {
    lang = l;
    _save();
  }

  /// पहला पन्ना: भाषा चुनी और आगे
  void chooseLang(String l) {
    langChosen = true;
    setLang(l);
  }

  void countRun(RunSession r) {
    if (!r.reachedTarget || r.vehicle) return;
    fullRuns++;
    _save();
  }

  void setLook(String l) {
    look = l;
    _save();
  }

  void nextLook() => setLook(kLooks[(kLooks.indexOf(look) + 1) % kLooks.length]);

  void setSound(bool on) {
    sound = on;
    _save();
  }

  void markHeard(String id) {
    heard = {...heard, id};
    _save();
  }

  void setProfile({required String name, required String gender, required List<String> exams}) {
    // नाम बदला तो कोच भी नए नाम से पुकारे
    if (name.trim() != this.name && physical.coachName != null) physical.setCoachName(null);
    this.name = name.trim();
    this.gender = gender;
    this.exams = exams;
    onboarded = true;
    _save();
  }

  /// चुनी परीक्षाएँ, package के क्रम में; इस लिंग में किसी का फ़िज़िकल न हो तो वह नहीं
  List<PetExam> get myExams {
    final all = examsFor(gender), mine = [for (final e in all) if (exams.contains(e.id)) e];
    return mine.isEmpty ? all : mine;
  }

  PetExam get exam => myExams.firstWhere((e) => e.id == physical.petExam, orElse: () => myExams.first);

  /// कोच इसी नाम से पुकारता है: रनिंग घड़ी पर लिखा, नहीं तो नाम का पहला शब्द
  String? get coachName => physical.coachName ?? (name.isEmpty ? null : name.split(RegExp(r'\s+')).first);

  /// बैकअप से सब कुछ (जाँच पहले हो चुकी)
  void restore(Map<String, dynamic> profile, Map<String, dynamic> log) {
    final h = heard, used = fullRuns, paid = proUntil;
    _from(profile);
    langChosen = true;
    fullRuns = used > fullRuns ? used : fullRuns;
    proUntil = paid;
    heard = {...heard, ...h};
    epoch++;
    physical.replace(log);
    _save();
  }

  /// सारा डेटा: छात्र, अभ्यास, फ़ोटो और शेयर की अस्थायी फ़ाइलें। भाषा और थीम रहती हैं।
  Future<void> wipe() async {
    final l = lang, k = look, used = fullRuns, paid = proUntil;
    _from(const {});
    langChosen = true;
    fullRuns = used;
    proUntil = paid;
    lang = l;
    look = k;
    epoch++;
    await physical.wipe();
    await store.write(Store.profileKey, toJson());
    await PhysicalPhotoFiles.wipe();
    await PhysicalShare.wipe();
    notifyListeners();
  }

  @override
  void dispose() {
    physical.removeListener(notifyListeners);
    physical.dispose();
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState super.notifier, required super.child});
  static AppState of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
  static AppState read(BuildContext c) => c.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
