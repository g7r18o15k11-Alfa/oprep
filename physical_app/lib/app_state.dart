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

/// इस लिंग के लिए जिन परीक्षाओं में फ़िज़िकल है (package और नियम-फ़ाइल से; नई परीक्षा अपने-आप आ जाती है)।
/// [states] दिए हों तो केवल उन राज्यों की और केंद्र की।
List<PetExam> examsFor(String gender, [List<String>? states]) => [
      for (final e in PetExam.values)
        if (PetEngine.rules(e, petGenderOf(gender)).available && (states == null || [central, ...states].contains(regionOf(e)))) e,
    ];

const central = 'central';

/// 'central' या राज्य; नियम-फ़ाइल न पढ़ी गई हो तो भी बिहार की परीक्षाएँ बिहार में
String regionOf(PetExam e) => RuleBook.of(e)?.region ?? (const [PetExam.sipahi, PetExam.daroga, PetExam.homeguard].contains(e) ? 'bihar' : central);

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
  List<String> exams = [], states = const ['bihar'];
  bool sound = true, onboarded = false, langChosen = false;

  /// शुरुआत के बाकी पन्ने हो चुके: रास्ता, मेरी जानकारी, अभी का हाल, फ्रेंडली/कोच। पुराने संस्करण वाले भी एक बार देखते हैं।
  Set<String> steps = {};
  static const allSteps = ['path', 'details', 'level', 'talk'];

  /// अगला बाकी पन्ना; null = घर
  String? get nextStep => !langChosen ? 'lang' : allSteps.where((x) => !steps.contains(x)).firstOrNull;

  /// पहले टेस्ट से पहले तकनीक और वार्म-अप दिख चुके
  bool warmed = false;

  DateTime? dob;

  /// आज की उम्र (साल, महीने); जन्मतिथि न दी हो तो null
  (int, int)? get age {
    final d = dob;
    if (d == null) return null;
    final m = (now.year - d.year) * 12 + now.month - d.month - (now.day < d.day ? 1 : 0);
    return m < 0 ? null : (m ~/ 12, m % 12);
  }

  /// उम्र जन्मतिथि से अपने-आप बढ़ती है
  BodyProfile get body {
    final b = physical.body ?? const BodyProfile();
    return switch (age) { (final y, final m) => BodyProfile(heightCm: b.heightCm, ageYears: y, ageMonths: m), _ => b };
  }

  double? get weight => physical.weights.isEmpty ? null : (List.of(physical.weights)..sort((a, b) => a.date.compareTo(b.date))).last.kg;

  /// "अभी का हाल": (मीटर, सेकंड); सेकंड null = एक बार में इतना दौड़ लेता है
  ({int meters, int? seconds})? level;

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
    steps = {if (j['steps'] case final List l) for (final x in l) '$x'};
    if (!onboarded) steps.remove('details');
    warmed = j['warmed'] == true;
    states = [if (j['states'] case final List l) for (final x in l) '$x'];
    if (states.isEmpty) states = const ['bihar'];
    dob = DateTime.tryParse(pick(j['dob'], ''));
    level = switch (j['level']) { {'m': final int m, 's': final int? s} => (meters: m, seconds: s), _ => null };
  }

  Map<String, dynamic> toJson() => {
        'name': name, 'gender': gender, 'exams': exams, 'lang': lang, 'look': look, 'sound': sound,
        'heard': heard.toList(), 'onboarded': onboarded, 'steps': steps.toList(), 'warmed': warmed, 'states': states,
        if (dob != null) 'dob': dayKey(dob!), if (level case final l?) 'level': {'m': l.meters, 's': l.seconds},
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

  void stepDone(String id) {
    steps = {...steps, id};
    _save();
  }

  void setLevel(({int meters, int? seconds})? l) {
    level = l;
    stepDone('level');
  }

  void markWarmed() {
    warmed = true;
    _save();
  }

  void setProfile({required String name, required String gender, required List<String> exams, List<String>? states, DateTime? dob, double? heightCm, double? weightKg}) {
    // नाम बदला तो कोच भी नए नाम से पुकारे
    if (name.trim() != this.name && physical.coachName != null) physical.setCoachName(null);
    this.name = name.trim();
    this.gender = gender;
    this.exams = exams;
    this.states = states ?? this.states;
    this.dob = dob ?? this.dob;
    onboarded = true;
    if (heightCm != null || dob != null) physical.setBody(body.copyWith(heightCm: heightCm));
    if (weightKg != null && weightKg != weight) physical.addWeight(WeightEntry(date: now, kg: weightKg));
    _save();
  }

  /// चुनी परीक्षाएँ, package के क्रम में; इस लिंग में किसी का फ़िज़िकल न हो तो वह नहीं
  List<PetExam> get myExams {
    final all = examsFor(gender), mine = [for (final e in all) if (exams.contains(e.id)) e];
    return mine.isEmpty ? all : mine;
  }

  PetExam get exam => myExams.firstWhere((e) => e.id == physical.petExam, orElse: () => myExams.first);

  /// जिस परीक्षा का लक्ष्य ख़ुद नहीं चुना, उसका सुझाया लक्ष्य: आज की क्षमता (ताज़ा दौड़, नहीं तो "अभी का हाल") से अगला तेज़ वाला
  Map<String, int> get runTargets {
    final g = petGenderOf(gender);
    return {
      for (final e in myExams)
        if (PetEngine.rules(e, g).run case final r?)
          if (_ability(e, g, r.distanceMeters!) case final sec?) RunTarget.keyOf(e, g): RunTarget.next(RunTarget.choices(e, g, r), sec).seconds,
      ...physical.runTargets,
    };
  }

  double? _ability(PetExam e, PetGender g, double meters) {
    for (final r in physical.runs.reversed) {
      if (r.exam == e && r.gender == g && r.reachedTarget && !r.vehicle && r.targetTimeMs != null) return r.targetTimeMs! / 1000;
    }
    final l = level;
    if (l == null) return null;
    return l.seconds == null ? double.infinity : RunTarget.predict(l.meters.toDouble(), l.seconds!.toDouble(), meters);
  }

  /// कोच इसी नाम से पुकारता है: रनिंग घड़ी पर लिखा, नहीं तो नाम का पहला शब्द
  String? get coachName => physical.coachName ?? (name.isEmpty ? null : name.split(RegExp(r'\s+')).first);

  /// बैकअप से सब कुछ (जाँच पहले हो चुकी)
  void restore(Map<String, dynamic> profile, Map<String, dynamic> log) {
    final h = heard, used = fullRuns, paid = proUntil, done = steps;
    _from(profile);
    langChosen = true;
    fullRuns = used > fullRuns ? used : fullRuns;
    proUntil = paid;
    heard = {...heard, ...h};
    steps = {...done, ...steps, if (onboarded) 'details'};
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
