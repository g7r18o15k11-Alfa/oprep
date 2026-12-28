import 'safe_notifier.dart';
import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show Duo;
import 'package:shared_preferences/shared_preferences.dart';

import '../content/models.dart';
import '../content/repo.dart';
import '../engine/qfilter.dart';
import '../engine/builder.dart';
import '../engine/mission.dart';
import '../engine/progress.dart';
import '../integrations.dart';
import '../master/master_repo.dart';
import 'arcade_store.dart';
import '../cloud/cloud_service.dart';
import 'coins.dart';
import 'diary_store.dart';
import 'essentials_store.dart';
import 'favorites.dart';
import 'news_store.dart';
import 'guru_store.dart';
import 'feedback.dart';
import 'feed_service.dart';
import 'exam_shelf.dart';
import 'flavor.dart';
import 'l10n.dart';
import 'physical_store.dart';
import 'profile.dart';
import 'room.dart';
import 'read_spots.dart';
import 'storage.dart';
import 'study_time.dart';

/// चालू परीक्षाएँ, बिहार की पहले (निदेशक, 26 दिसंबर 2026)। नई परीक्षा: exam_shelf.dart में ready के साथ यहाँ भी।
const allExams = ['sipahi', 'daroga', 'bssc', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court', 'ntpc', 'ntpc_cbt2', 'rrb_groupd', 'rpf', 'alp', 'ssc_cgl', 'ssc_chsl', 'ssc_mts', 'ssc_cpo', 'sscgd', 'agniveer', 'capf'];

/// इस ऐप-रूप की परीक्षाएँ: मुख्य ऐप में सब, सिपाही-ऐप (flavor constable) में सिर्फ़ 'sipahi' (core/flavor.dart)।
/// परीक्षा चुनने/दिखाने वाली हर सूची यही पढ़े।
List<String> get appExams => Flavor.lockedExam == null ? allExams : [Flavor.lockedExam!];
const supportedCountries = ['IN', 'NP', 'BD', 'OT'];

/// ऐप की पूरी स्थिति। v0.2 ट्रायल: सब कुछ इसी फ़ोन में।
/// TODO(firebase): Google login + Firestore (asia-south1 मुंबई) — तब profile/सिक्के/प्रगति sync।
class AppState extends ChangeNotifier with SafeNotifier {
  AppState({required this.store, required this.repo, Clock? clock, HttpGet? http, CloudService? cloud, MasterRepo? master})
      : clock = clock ?? Clock(),
        cloud = cloud ?? CloudService(),
        master = master ?? MasterRepo() {
    feeds = FeedService(store.prefs, this.clock, http: http)..lang = (() => lang);
    coins = CoinLedger(store, this.clock);
    tracker = StudyTracker(store, this.clock, coins);
    progress = Progress(store, this.clock, coins);
    room = RoomSession(store, this.clock, tracker);
    builder = StudyBuilder(repo, progress);
    physical = PhysicalStore(store);
    arcade = ArcadeStore(store, this.clock)
      ..onMusic = (on) {
        if (on != musicOn) setMusic(on);
      };
    ess = EssentialsStore(store, this.clock, coins);
    guru = GuruStore(store, this.clock);
    fav = Favorites(store, this.clock);
    diary = DiaryStore(this.clock);
    tracker.onSeconds = guru.addTopicSeconds;
    this.cloud.attach(this);
    news = NewsStore(store, this.clock);
    for (final l in [coins, tracker, progress, room, physical, feeds, news, arcade, ess, guru, fav, this.cloud]) {
      l.addListener(_child);
    }
  }

  static const _key = 'oprep_state_v2';
  final Store store;
  final ContentRepo repo;

  /// मास्टर-पैक (ALFA मास्टर बैंक, सारी परीक्षाएँ — lib/master/) — पुराने परीक्षा-पैक ([repo]) के साथ-साथ
  final MasterRepo master;

  /// मास्टर बैंक में चुनी परीक्षा (null = पुरानी चुनी परीक्षा [exam] ही)
  String? masterExamId;
  final Clock clock;
  late final CoinLedger coins;
  late final StudyTracker tracker;
  late final Progress progress;
  late final RoomSession room;
  late final StudyBuilder builder;
  late final PhysicalStore physical;
  late final ArcadeStore arcade;
  late final EssentialsStore ess;

  /// ⭐ पसंदीदा: प्रश्न, वन-लाइनर, नोट्स (core/favorites.dart)
  late final Favorites fav;

  /// "मेरी डायरी" (core/diary_store.dart)। हर अक्षर पर बदलती है, इसलिए इसे सुनने वाले पन्ने ख़ुद सुनते हैं (AppState से पूरा ऐप नहीं बनता)
  late final DiaryStore diary;

  /// पढ़ने-सुनने की जगह: "जहाँ छोड़ा था वहीं से", हर रास्ते से एक (core/read_spots.dart)
  late final ReadSpots spots = ReadSpots(store, clock);

  /// गुरुजी की नींव: टॉपिक-वार समय, नोट-पूरा, ऑडियो/वीडियो, फ़ीचर-छुअन, परीक्षा-तारीख़ (core/guru_store.dart)
  late final GuruStore guru;

  /// Firebase (Google login, लीडरबोर्ड, ग्रुप…) — बिना login/इंटरनेट के ऐप पूरा चलता है
  final CloudService cloud;
  late final FeedService feeds;

  /// "आज का समाचार"
  late final NewsStore news;

  bool onboarded = false;
  String lang = 'hi';
  String country = 'IN';
  Profile profile = Profile();
  String? currentExam; // पढ़ाई टैब में चुनी परीक्षा
  List<ExamEntry> exams = [];

  /// स्टडी रूम का लक्ष्य पूरा होने पर UI को बताने के लिए
  final ValueNotifier<int> roomCompleted = ValueNotifier(0);

  S get s => S(lang);
  DateTime get now => clock.now();
  String get today => dayKey(now);
  String get exam => Flavor.lockedExam ?? currentExam ?? (profile.exams.isNotEmpty ? profile.exams.first : 'sipahi');

  /// सिपाही-ऐप: प्रोफ़ाइल की परीक्षा हमेशा सिर्फ़ सिपाही (cloud से लौटी पुरानी प्रोफ़ाइल में दूसरी हों तो भी)
  void _lockExam() {
    final l = Flavor.lockedExam;
    if (l == null) return;
    if (profile.exams.length != 1 || profile.exams.first != l) profile.exams = [l];
    currentExam = l;
  }

  static Future<AppState> create(
      {SharedPreferences? prefs, ContentRepo? repo, Clock? clock, HttpGet? http, CloudService? cloud, MasterRepo? master}) async {
    final st = AppState(
      store: Store(prefs ?? await SharedPreferences.getInstance()),
      repo: repo ?? ContentRepo(const AssetContentSource()),
      clock: clock,
      http: http,
      cloud: cloud,
      master: master,
    );
    await st.load();
    return st;
  }

  Future<void> load() async {
    final j = store.read(_key);
    if (j != null) {
      _applyState(j);
    } else {
      await _detectCountry();
    }
    _lockExam();
    coins.load();
    tracker.load();
    progress.load();
    room.load();
    physical.load();
    arcade.load();
    _oneMusic();
    ess.load();
    guru.load();
    guru.noteOpen();
    try {
      await repo.loadDiagrams();
    } catch (_) {}
    await feeds.load();
    news.load();
    await _warmExams();
    _useStreakShield();
  }

  /// परीक्षा-सूची और चुनी परीक्षाओं के छोटे manifest पहले से (Home के कार्ड नाम दिखा सकें)
  Future<void> _warmExams() async {
    try {
      exams = await repo.index();
      // चुनी परीक्षाओं के manifest पहले से (छोटे) — Home के कार्ड नाम दिखा सकें
      for (final e in profile.exams) {
        if (examAvailable(e)) await repo.manifest(e);
        try {
          await repo.info(e); // खेल-अभ्यास की परीक्षा-गति (प्रश्न ÷ अवधि)
        } catch (_) {}
        try {
          await repo.essentials(e);
        } catch (_) {}
      }
    } catch (_) {
      exams = exams.isEmpty ? [] : exams;
    }
  }

  /// स्ट्रीक कवच (दुकान का पावर-अप): कल कुछ नहीं पढ़ा पर परसों पढ़ा था → एक कवच ख़र्च, कल गिना जाए
  void _useStreakShield() {
    final y = dayKey(now.subtract(const Duration(days: 1)));
    final y2 = dayKey(now.subtract(const Duration(days: 2)));
    final days = activeDays;
    if (!days.contains(y) && days.contains(y2) && !progress.shieldedDays.contains(y) && coins.usePowerUp('pu_streak_shield')) {
      progress.shieldDay(y);
    }
  }

  /// देश: SIM/नेटवर्क से (Android, बिना permission), फिर फ़ोन की भाषा-सेटिंग से। देश भारत न हो तो
  /// English भाषा पहले से चुनी रहती है।
  Future<void> _detectCountry() async {
    String? cc;
    try {
      cc = await const MethodChannel('oprep/device').invokeMethod<String>('simCountry');
    } catch (_) {
      cc = null;
    }
    if (cc == null || cc.isEmpty) cc = WidgetsBinding.instance.platformDispatcher.locale.countryCode;
    cc = cc?.toUpperCase();
    if (cc != null && cc.isNotEmpty) country = supportedCountries.contains(cc) ? cc : 'OT';
    final lc = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    if (country != 'IN' && lc == 'en') lang = 'en';
  }

  Map<String, Object?> _json() => {
        'onboarded': onboarded,
        'lang': lang,
        'country': country,
        'exam': currentExam,
        if (masterExamId != null) 'mx': masterExamId,
        'mcqLang': mcqLang,
        'qf': qFilters.map((k, v) => MapEntry(k, v.toJson())),
        'sf': studyFinder,
        if (levelPromptDay != null) 'lpd': levelPromptDay,
        'fx': {'snd': soundOn, 'hap': hapticOn, if (!musicOn) 'mus': false, if (liteFx != null) 'lite': liteFx},
        if (look != 'dark') 'look': look,
        if (lightLook == 'white') 'lightLook': lightLook,
        if (!boardVisible) 'bv': false,
        if (!shareStudying) 'shs': false,
        if (caTag != null) 'cat': caTag,
        if (readSize != ReadSize.defaultIndex) 'rsz2': readSize,
        if (readFontChosen) 'rfont': readFont,
        if (readPick != null) 'rth': readPick!.name,
        if (readDim > 0) 'rdim': readDim,
        if (noteSource != 'alfa') 'nsrc': noteSource,
        if (streakCelebrated > 0) 'sc': streakCelebrated,
        if (adult != null) 'a18': adult,
        'profile': profile.toJson(),
      };

  void save() {
    store.write(_key, _json());
    notifyListeners();
  }

  /// PRO पीछे से चालू हुआ (PayWatch): ताले वाले पन्ने फिर बनें
  void payChanged() => notifyListeners();

  void _child() {
    // स्टडी रूम: लक्ष्य पूरा
    if (room.active && room.goalReached) {
      finishRoom();
      progress.markTask('room');
      roomCompleted.value++;
    }
    notifyListeners();
  }

  /// स्टडी रूम का टाइमर ख़त्म/रोका: सार बनता है; ≥25 असली मिनट के बाद कभी-कभी "सरप्राइज़ बक्सा"
  /// (CoinRules.surprise*, बोनस खाते में, दिन में अधिकतम 1)। [rnd] टेस्ट के लिए।
  RoomSummary? finishRoom({math.Random? rnd}) {
    if (!room.active) return null;
    // खंड A (20 दिसं): लक्ष्य पूरा था पर घड़ी का सेकंड-टिक (tickClock → _child) अभी नहीं आया — जैसे फ़ोन सोकर जागा और
    // सीधे "समाप्त" छुआ — तब भी मिशन "सेल्फ़ स्टडी" ✔ (markTask एक ही बार गिनता है)
    if (room.goalReached) progress.markTask('room');
    final mins = room.studiedSec ~/ 60;
    final r = rnd ?? math.Random(room.startMs);
    var bonus = 0;
    if (mins >= CoinRules.surpriseMinMinutes && room.surpriseDay != today && r.nextDouble() < CoinRules.surpriseChance) {
      bonus = CoinRules.surpriseMin + r.nextInt(CoinRules.surpriseMax - CoinRules.surpriseMin + 1);
      room.surpriseDay = today;
    }
    room.stop(surprise: bonus);
    if (bonus > 0) coins.earn(CoinLedger.bonusReason, bonus, ref: 'surprise', popup: false);
    return room.lastSummary;
  }

  /// सार के सिक्के: टाइमर के बीच कमाए (ledger से; ख़र्च नहीं गिने)
  int coinsBetween(int fromMs, int toMs) => coins.recent.where((e) => e.ts >= fromMs && e.ts <= toMs && e.amount > 0).fold(0, (a, e) => a + e.amount);

  /// लीडरबोर्ड पर मेरा नाम दिखे? (सेटिंग; बंद = cloud अपनी entry नहीं लिखता, पुरानी हटाता है)
  bool boardVisible = true;
  void setBoardVisible(bool v) {
    boardVisible = v;
    save();
  }

  /// v0.3.2: पढ़ने का अक्षर-नाप (नोट्स, वन-लाइनर सूची) — [ReadSize.steps] का index; सब पाठकों में एक
  int readSize = ReadSize.defaultIndex;
  double get readScale => ReadSize.scaleOf(readSize);

  /// वन-लाइनर: नोट्स से 2 नाप बड़ा (पहले से 17 — पहले जैसा)
  double get oneLinerScale => ReadSize.scaleOf(readSize + ReadSize.oneLinerOffset);

  /// चरण A (पाठक-सेटिंग): फ़ॉन्ट ([ReadFont.ids]), रंग-थीम, और ऐप के अंदर की रोशनी घटाने वाली परत (0 = पूरी रोशनी)
  String readFont = ReadFont.defaultId;

  /// छात्र ने फ़ॉन्ट-मेनू से ख़ुद चुना (तभी 'rfont' सहेजा जाता है; डिफ़ॉल्ट बदलने पर उसकी पसंद नहीं बदलती)
  bool readFontChosen = false;

  /// 🎨 पढ़ने का रंग: छात्र का चुना, नहीं तो ऐप की थीम जैसा (डार्क ऐप = गहरा, लाइट ऐप = हल्का)
  ReadTheme? readPick;
  ReadTheme get readTheme => readPick ?? (Duo.light ? ReadTheme.light : ReadTheme.dark);
  double readDim = 0;
  void setReadFont(String id) {
    if (!ReadFont.ids.contains(id) || (id == readFont && readFontChosen)) return;
    readFont = id;
    readFontChosen = true;
    save();
  }

  /// v0.4 (निदेशक): नोट्स-पाठक में आख़िरी चुना स्रोत — 'alfa' (ALFA स्टडी नोट्स) | 'ncert' (NCERT नोट्स)
  String noteSource = 'alfa';
  void setNoteSource(String v) {
    if (v != 'alfa' && v != 'ncert' || v == noteSource) return;
    noteSource = v;
    save();
  }

  void setReadTheme(ReadTheme t) {
    if (t == readTheme) return;
    readPick = t;
    save();
  }

  /// स्लाइडर खिसकाते समय [persist] = false (सिर्फ़ दिखे), छोड़ने पर true
  void setReadDim(double v, {bool persist = true}) {
    readDim = v.clamp(0, ReadTheme.maxDim).toDouble();
    if (persist) {
      save();
    } else {
      notifyListeners();
    }
  }

  /// A− / A+ — सीमा पर रुकता है; true = बदला
  bool stepReadSize(int d) {
    final n = ReadSize.clamp(readSize + d);
    if (n == readSize) return false;
    readSize = n;
    save();
    notifyListeners();
    return true;
  }

  /// v0.3.2: करंट अफ़ेयर्स का चुना विषय (null = सभी विषय) — याद रहता है
  String? caTag;
  void setCaTag(String? t) {
    caTag = t;
    save();
    notifyListeners();
  }

  /// v0.3.2: दोस्तों को दिखाएँ कि मैं क्या पढ़ रहा हूँ (विषय का नाम; सिर्फ़ आपसी मित्र) — बंद = ख़ाली विषय
  bool shareStudying = true;
  void setShareStudying(bool v) {
    shareStudying = v;
    save();
  }

  /// लगातार दिनों का कौन-सा पड़ाव मनाया जा चुका (3/7/14/30/50/100)
  int streakCelebrated = 0;

  /// "क्या आप 18+ हैं?" का उत्तर (LoginGate की पहली स्क्रीन; स्व-घोषणा): true/false, null = अभी पूछा नहीं। खाते के साथ बहाल होता है
  bool? adult;
  void answerAdult(bool yes) {
    adult = yes;
    save();
  }

  /// 18 से कम? जन्मतिथि भरी हो तो वही (वही पक्की); वरना ऊपर का उत्तर ("नहीं" = कम)। 18 से कम पर समुदाय की बातचीत/दोस्ती बंद
  /// (लीडरबोर्ड पर प्रदर्शन दिखता है) — निदेशक, 20 दिसं।
  bool get isMinor {
    final a = profile.ageOn(now);
    return a != null ? a < 18 : adult == false;
  }

  /// Play वाला रूप केवल 18+ (निदेशक, 28 दिसं 2026): 18 से कम, या आयु अभी बताई ही नहीं → पूरे ऐप की जगह गेट।
  /// पहले से login वाले पर भी लागू। सीधे APK में हमेशा false।
  bool get ageStop {
    if (Flavor.isDirect || !cloud.requireLogin) return false;
    return isMinor || (adult == null && profile.ageOn(now) == null);
  }

  /// उत्तर ग़लती से दबा था: सवाल फिर से। (बिना खाते के इस फ़ोन में पड़ी जन्मतिथि भी हटती है, वरना यहीं अटके रहते)
  void askAdultAgain() {
    adult = null;
    if (cloud.uid == null) profile.dob = null;
    save();
  }

  void markStreakCelebrated(int days) {
    streakCelebrated = days;
    save();
  }

  /// इस फ़ोन पर छात्र की चुनी भाषा (25 दिसं, निदेशक: "हिंदी चुना था, login के बाद सब English") — खाते से लौटी पुरानी सेटिंग इसे
  /// नहीं दबाती। अलग key में, क्योंकि बहाली पूरी 'oprep_state_v2' बदल देती है।
  static const langPickKey = 'oprep_lang_pick_v1';

  /// ऐप की भाषा। MCQ की अलग से चुनी भाषा भी यहीं से दोबारा शुरू होती है (एक ही स्रोत; MCQ में बाद में बदली जा सकती है)
  void setLang(String l) {
    if (l != lang) mcqLang.clear();
    lang = l;
    store.prefs.setString(langPickKey, l);
    save();
  }

  /// बहाली के बाद: इस फ़ोन पर चुनी भाषा वापस
  void _keepPickedLang() {
    final l = store.prefs.getString(langPickKey);
    if (l == null || l == lang) return;
    lang = l;
    mcqLang.clear();
    store.write(_key, _json());
  }

  // ---- v0.3.1 सेटिंग: आवाज़ · कंपन · हल्के इफ़ेक्ट (REPORT §6.4, §11.2)
  bool soundOn = true;
  bool hapticOn = true;

  /// पृष्ठभूमि का संगीत (परीक्षा, नोट्स और वन-लाइनर में कभी नहीं बजता)। निदेशक (27 दिसं 2026): पूरे ऐप में एक ही सेटिंग:
  /// प्रोग्रेस पन्ने का बटन, सेटिंग का switch, खेल और फ़्लैश-कार्ड का 🎵 सब यही बदलते हैं (पहले तीन अलग-अलग थे)।
  bool musicOn = true;

  /// 0.6.2 तक प्रोग्रेस पन्ने की अलग पसंद इस key में थी
  static const oldPageMusicKey = 'oprep_pg_music_v1';

  /// पुरानी तीन पसंदों में से कोई एक भी बंद थी = छात्र को संगीत नहीं चाहिए था → सब जगह बंद
  void _oneMusic() {
    if (musicOn && arcade.progress.studyMusicOn && store.read(oldPageMusicKey)?['on'] != false) return;
    musicOn = false;
    arcade.progress.studyMusicOn = false;
  }

  /// थीम: 'dark' (पहले से) · 'light' (सुनहरा) · 'white' (सादा सफ़ेद) · 'system' (फ़ोन जैसा) — core/theme_mode.dart
  String look = 'dark';

  /// साइड-पैनल का एक-टैप बटन डार्क से इसी उजली थीम पर लौटता है
  String lightLook = 'light';
  void setLook(String v) {
    if (v == look) return;
    look = v;
    if (v == 'light' || v == 'white') lightLook = v;
    readPick = null; // नोट्स भी नई थीम में खुलें
    save();
  }

  /// छात्र का चुनाव (null = अपने-आप: low-RAM फ़ोन पर चालू)
  bool? liteFx;

  /// low-RAM / 3 GB से कम RAM (main.dart platform channel से पूछता है; टेस्ट में false)
  bool autoLite = false;
  bool get liteEffects => liteFx ?? autoLite;

  /// सही/ग़लत/combo/पूरा — कंपन + आवाज़ (सेटिंग के हिसाब से)
  late final CueFeedback fb = CueFeedback(soundOn: () => soundOn, hapticOn: () => hapticOn);

  void setSound(bool v) {
    soundOn = v;
    save();
  }

  void setMusic(bool v) {
    musicOn = v;
    store.prefs.remove(oldPageMusicKey);
    if (arcade.progress.studyMusicOn != v) arcade.setProgress(arcade.progress..studyMusicOn = v);
    save();
  }

  void setHaptic(bool v) {
    hapticOn = v;
    save();
  }

  void setLiteFx(bool v) {
    liteFx = v;
    save();
  }

  /// MCQ स्क्रीन की भाषा (हिं | EN) — हर परीक्षा के लिए आख़िरी चुनाव; ऐप की भाषा नहीं बदलती
  Map<String, String> mcqLang = {};
  String mcqLangFor(String exam) => mcqLang[exam] ?? lang;
  void setMcqLang(String exam, String l) {
    mcqLang[exam] = l;
    save();
  }

  /// "प्रश्न कैसे चाहिए?" — हर परीक्षा का आख़िरी चुनाव
  Map<String, QFilter> qFilters = {};
  QFilter qFilterFor(String exam) => qFilters[exam] ?? const QFilter();
  void setQFilter(String exam, QFilter f) {
    qFilters[exam] = f;
    save();
  }

  /// पढ़ाई टैब के ऊपर वाले चुनाव (विषय · सामग्री · स्तर · पढ़ने का तरीक़ा) — हर परीक्षा के लिए
  Map<String, Map<String, Object?>> studyFinder = {};
  void setStudyFinder(String exam, Map<String, Object?> v) {
    studyFinder[exam] = v;
    save();
  }

  /// छात्र का स्तर (प्रोफ़ाइल) — न चुना हो तो मध्यम
  StudentLevel get level => levelFromId(profile.level);
  void setLevel(StudentLevel l) {
    profile.level = l.name;
    levelPromptDay = null;
    save();
  }

  /// "अगले स्तर पर चलें?" — आख़िरी बार कब दिखा/टाला (7 दिन बाद फिर)
  String? levelPromptDay;
  bool get levelUpSuggested {
    if (level == StudentLevel.advanced || profile.level == null) return false;
    if (levelPromptDay != null && DateTime.parse(levelPromptDay!).isAfter(now.subtract(const Duration(days: 7)))) return false;
    return levelUpDue(progress.levelDays(levelDf(level)), now);
  }

  void dismissLevelPrompt() {
    levelPromptDay = today;
    save();
  }

  void setExam(String e) {
    if (Flavor.lockedExam != null && e != Flavor.lockedExam) return; // सिपाही-ऐप: परीक्षा नहीं बदलती
    currentExam = e;
    save();
    _preloadEssentials([e]);
  }

  /// मास्टर बैंक की परीक्षा: सिपाही-ऐप में हमेशा सिपाही; वरना चुनी हुई, नहीं तो पुरानी परीक्षा (ID एक जैसी)
  String get masterExam => Flavor.lockedExam ?? (masterExamId != null && examShown(masterExamId!) ? masterExamId! : exam);

  /// मास्टर बैंक में परीक्षा चुनना। पुराने पैक वाली परीक्षा (सिपाही, दरोगा, NTPC, SSC GD, अग्निवीर) हो तो पूरा ऐप उसी पर।
  void setMasterExam(String id) {
    if (Flavor.lockedExam != null || !examShown(id)) return;
    masterExamId = id;
    if (appExams.contains(id) && id != exam) {
      if (!profile.exams.contains(id)) profile.exams = [...profile.exams, id];
      setExam(id);
      return;
    }
    save();
  }

  /// OP Essentials (छोटे gz) पहले से — सिक्के-hub/मिशन तुरंत "तैयार" दिखें
  void _preloadEssentials(Iterable<String> exams) {
    for (final e in exams) {
      repo.essentials(e).then((_) => notifyListeners(), onError: (_) {});
      repo.info(e).then((_) {}, onError: (_) {});
    }
  }

  void completeOnboarding(Profile p) {
    profile = p;
    if (profile.createdAt.isEmpty) profile.createdAt = today;
    if (!profile.exams.contains(currentExam)) currentExam = profile.exams.isEmpty ? null : profile.exams.first;
    _lockExam();
    onboarded = true;
    save();
    _preloadEssentials(profile.exams);
    unawaited(cloud.pushProfile());
  }

  void updateProfile(Profile p) {
    profile = p;
    if (!profile.exams.contains(currentExam)) currentExam = profile.exams.isEmpty ? null : profile.exams.first;
    _lockExam();
    save();
    unawaited(cloud.pushProfile());
  }

  ExamEntry? examEntry(String id) {
    for (final e in exams) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// सिपाही-ऐप में दूसरी परीक्षा कभी "उपलब्ध" नहीं (उसकी सामग्री इस ऐप में है ही नहीं — मित्र का न्योता/मैच भी नहीं खुलता)
  bool examAvailable(String id) => (Flavor.lockedExam == null || id == Flavor.lockedExam) && (examEntry(id)?.available ?? false);
  String examName(String id) {
    final e = examEntry(id);
    if (e == null) return id;
    return s.t('exam_$id');
  }

  /// चुनी परीक्षाओं में से किसी में PET है? (मिशन में सोमवार का फ़िज़िकल)
  bool get anyPetExam => profile.exams.any(Integrations.petExams.contains);

  /// टेस्ट: सबसे भरे दिन की सूची
  @visibleForTesting
  static List<MissionItem>? debugMission;

  List<MissionItem> mission([String? forExam]) => debugMission ?? buildMission(now, progress,
      petExam: Integrations.petExams.contains(forExam ?? exam),
      physicalReady: Integrations.physicalReady,
      newsToday: news.today != null,
      caToday: feeds.ca != null,
      // आज की नई ग़लतियाँ कल के मिशन में: पूरा हुआ दिन बीच में दोबारा अधूरा न दिखे
      hasMistakes: progress.openMistakes(forExam ?? exam).any((m) => m.firstWrong.compareTo(today) < 0),
      // "फ़्लैश कार्ड": 20 ज़रूरी कार्ड (हर स्तर पर)
      essentialsToday: repo.essentialsIfLoaded(forExam ?? exam).ready ? ess.reviewedToday : null);

  /// इस हफ़्ते के ग़लत प्रश्न, जो अभी पक्के नहीं
  List<Mistake> weekMistakes([String? forExam]) {
    final w = progress.week;
    return progress.openMistakes(forExam ?? exam).where((m) => m.firstWrong.compareTo(w) >= 0).toList();
  }

  List<MissionItem> weekItems([String? forExam]) => buildWeek(progress,
      loot: cloud.social || (profile.ageOn(now) ?? 0) >= 18, // बिना लॉगिन: जन्मतिथि भरी हो और 18+; पन्ना ख़ुद लॉगिन माँगता है
      hasMistakes: weekMistakes(forExam).isNotEmpty);

  /// मिशन के काम पूरे होते ही सिक्के (UI build के बाद बुलाता है)
  void settle() {
    settleMission(mission(), progress);
    settleWeek(weekItems(), progress);
  }

  Set<String> get activeDays => {
        ...tracker.secondsByDay.entries.where((e) => e.value >= 60).map((e) => e.key),
        ...progress.doneByDay.keys,
        ...progress.shieldedDays,
      };

  int get streak => progress.streak(activeDays);

  /// फ़ोन में लिखी ऐप-स्थिति (भाषा, परीक्षा, सेटिंग, प्रोफ़ाइल, onboarded…) लगाएँ — शुरुआत में और खाते से बहाली के बाद
  void _applyState(Map<String, dynamic> j) {
    onboarded = j['onboarded'] == true;
    lang = (j['lang'] as String?) ?? 'hi';
    country = (j['country'] as String?) ?? 'IN';
    currentExam = j['exam'] as String?;
    masterExamId = j['mx'] as String?;
    mcqLang = Map<String, String>.from((j['mcqLang'] as Map?) ?? const {});
    qFilters.clear();
    studyFinder.clear();
    (j['qf'] as Map? ?? const {}).forEach((k, v) => qFilters['$k'] = QFilter.fromJson(v));
    (j['sf'] as Map? ?? const {}).forEach((k, v) => studyFinder['$k'] = Map<String, Object?>.from(v as Map));
    levelPromptDay = j['lpd'] as String?;
    final fx = j['fx'];
    if (fx is Map) {
      soundOn = fx['snd'] != false;
      hapticOn = fx['hap'] != false;
      musicOn = fx['mus'] != false;
      liteFx = fx['lite'] as bool?;
    }
    look = switch (j['look']) { 'light' => 'light', 'white' => 'white', 'system' => 'system', _ => 'dark' };
    lightLook = j['lightLook'] == 'white' || look == 'white' ? 'white' : 'light';
    boardVisible = j['bv'] != false;
    shareStudying = j['shs'] != false;
    caTag = j['cat'] as String?;
    // चरण A: नाप-सूची में 3 छोटे नाप आगे जुड़े — पुराना 'rsz' (पुरानी सूची का index) +3 पर मिलता है
    final rsz2 = (j['rsz2'] as num?)?.toInt();
    final rszOld = (j['rsz'] as num?)?.toInt();
    readSize = ReadSize.clamp(rsz2 ?? (rszOld == null ? ReadSize.defaultIndex : rszOld + ReadSize.legacyShift));
    readFontChosen = ReadFont.ids.contains(j['rfont']);
    readFont = readFontChosen ? j['rfont'] as String : ReadFont.defaultId;
    readPick = ReadTheme.values.asNameMap()[j['rth']];
    readDim = ((j['rdim'] as num?)?.toDouble() ?? 0).clamp(0, ReadTheme.maxDim).toDouble();
    noteSource = j['nsrc'] == 'ncert' ? 'ncert' : 'alfa';
    streakCelebrated = (j['sc'] as num?)?.toInt() ?? 0;
    adult = j['a18'] as bool?;
    final pj = j['profile'];
    if (pj is Map<String, dynamic>) profile = Profile.fromJson(pj);
  }

  /// सारा डेटा मिटाएँ (सेटिंग)
  /// restore के बाद: फ़ोन में लिखा डेटा फिर से पढ़ें
  Future<void> reloadLocal() async {
    coins.reset();
    tracker.reset();
    progress.reset();
    room.reset();
    physical.reset();
    arcade.reset();
    ess.reset();
    guru.reset();
    final j = store.read(_key);
    if (j != null) _applyState(j);
    _keepPickedLang();
    _lockExam();
    coins.load();
    tracker.load();
    progress.load();
    room.load();
    physical.load();
    arcade.load();
    _oneMusic();
    ess.load();
    guru.load();
    fav.load();
    notifyListeners();
    // खाते से आई प्रोफ़ाइल की परीक्षाओं की सामग्री-सूची (नए फ़ोन पर पहली बार)
    await _warmExams();
    notifyListeners();
  }

  Future<void> resetAll() async {
    await store.clearAll();
    onboarded = false;
    profile = Profile();
    currentExam = null;
    _lockExam();
    coins.reset();
    tracker.reset();
    progress.reset();
    room.reset();
    physical.reset();
    arcade.reset();
    arcade.progress.studyMusicOn = musicOn;
    ess.reset();
    guru.reset();
    news.reset();
    fav.load();
    await diary.wipe();
    notifyListeners();
  }

  @override
  void dispose() {
    tracker.dispose();
    room.dispose();
    diary.dispose();
    super.dispose();
  }
}


/// पढ़ने के अक्षर का नाप (v0.3.2, निदेशक: छोटा भी करना है) — मुख्य पाठ का sp; बीच वाला = अब तक का नाप (17)।
/// शीर्षक उसी अनुपात में (TextScaler)। 12 पर भी पढ़ने लायक (Mukta, पंक्ति-ऊँचाई अनुपात वही)।
class ReadSize {
  ReadSize._();
  /// चरण A (निदेशक): 3 और छोटे नाप (10 से शुरू) — छोटे फ़ोन पर ज़्यादा पाठ
  static const steps = [10.0, 11.0, 12.0, 13.5, 15.0, 17.0, 19.0, 21.0, 23.0, 25.0];
  /// v0.3.8 (निदेशक): नोट्स पहले से 2 नाप छोटे (13.5) — वन-लाइनर अपने पुराने नाप पर ([oneLinerOffset])
  static const defaultIndex = 3;

  /// पुरानी सूची (12 से शुरू) का index नई सूची में इतना आगे
  static const legacyShift = 3;

  /// वन-लाइनर सूची नोट्स से इतने नाप बड़ी (A−/A+ दोनों पर साथ-साथ लगते हैं)
  static const oneLinerOffset = 2;
  static const base = 17.0;
  static int clamp(int i) => i.clamp(0, steps.length - 1);
  static double scaleOf(int i) => steps[clamp(i)] / base;
  static bool canSmaller(int i) => i > 0;
  static bool canBigger(int i) => i < steps.length - 1;
}

/// नोट्स-पाठक के फ़ॉन्ट (सब OFL; pubspec में दर्ज)। डिफ़ॉल्ट = [defaultId] (Tiro, किताब जैसा — निदेशक, दौर 2)।
class ReadFont {
  ReadFont._();
  static const defaultId = 'TiroDevanagariHindi';
  static const ids = ['TiroDevanagariHindi', 'Mukta', 'Hind', 'Poppins', 'Martel'];
  static const names = {'Mukta': 'मुक्ता', 'Hind': 'हिन्द', 'Poppins': 'पॉपिन्स', 'Martel': 'मार्टेल', 'TiroDevanagariHindi': 'टीरो'};
  static const namesEn = {'Mukta': 'Mukta', 'Hind': 'Hind', 'Poppins': 'Poppins', 'Martel': 'Martel (serif)', 'TiroDevanagariHindi': 'Tiro (book)'};
  static String name(String id, String lang) => (lang == 'en' ? namesEn : names)[id] ?? id;
}

/// नोट्स-पाठक का रंग — क्रम = 🎨 पत्रक का क्रम: गहरा काला (AMOLED) · गहरा नीला (डिफ़ॉल्ट) · स्लेटी · रात का हरा ·
/// सेपिया · सफ़ेद। सहेजा नाम (.name) से जाता है, क्रम से नहीं — पुराने नाम (dark/amoled/sepia/light) वैसे ही चलते हैं।
enum ReadTheme {
  amoled,
  dark,
  slate,
  green,
  sepia,
  light;

  /// रोशनी-परत की अधिकतम गहराई
  static const maxDim = .7;
}
