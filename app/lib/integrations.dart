import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_avatar/oprep_avatar.dart';
import 'package:oprep_physical/oprep_physical.dart' hide fmtClock;

import 'package:oprep_style/plain.dart';
import 'core/app_state.dart' show appExams;
import 'core/tts.dart';
import 'engine/schedule.dart';
import 'physical/physical_photos.dart';
import 'physical/physical_share.dart';
import 'screens/arcade.dart';
import 'widgets/common.dart';
import 'widgets/player/player_badge.dart' show PlainInitial;
import 'widgets/voice_button.dart';

/// दूसरे agents के packages (oprep_physical, oprep_avatar) से जुड़ाव।
/// सिक्के, समय और रिकॉर्ड मुख्य ऐप रखता है; package सिर्फ़ callback देते हैं।
class Integrations {
  static const physicalReady = true;
  static const avatarReady = true;

  /// OP आर्केड (oprep_arcade) — package तैयार होने पर true; तब तक hub में "जल्द" + खेलों की सूची
  static const arcadeReady = true;
  static Widget arcadeScreen(BuildContext context) => const ArcadeScreen();

  /// PET वाली परीक्षाएँ (NTPC में PET नहीं)
  static const petExams = {'sipahi', 'daroga', 'sscgd', 'agniveer'};

  /// जो ऐप की पढ़ाई वाली परीक्षा नहीं, केवल फ़िज़िकल पन्ने पर हमेशा चुनी जा सकती है (PetExam.id)
  static const physicalOnlyExams = {'homeguard'};

  static Widget physicalScreen(BuildContext context, {required String exam, required String lang, required String gender}) =>
      const PhysicalScreen();

  /// कार्टून योद्धा — सबके लिए एक ही; लेवल के साथ armour/gear
  /// सादे (लाइट) रूप में सूची के छोटे चेहरे: नाम का पहला अक्षर, नाम न हो तो व्यक्ति का चिह्न। योद्धा केवल उसकी अपनी दुकान में।
  static Widget avatar({required int level, required double size, Set<String> equipped = const {}, bool animate = true, String? name}) => Plain.on
      ? PlainInitial(name ?? '', size: size)
      : WarriorAvatar(level: WarriorLevel.values[level.clamp(0, WarriorLevel.values.length - 1)], equipped: equipped, size: size, animate: animate);
}

/// फ़िज़िकल टैब (oprep_physical.PhysicalHome) — डेटा ऐप की storage में, सिक्के ऐप के खाते में।
class PhysicalScreen extends StatefulWidget {
  const PhysicalScreen({super.key, this.showAppBar = true});

  /// नीचे के "फ़िज़िकल" टैब में false (ऊपर शेल का शीर्षक है)
  final bool showAppBar;
  @override
  State<PhysicalScreen> createState() => _PhysicalScreenState();
}

class _PhysicalScreenState extends State<PhysicalScreen> {
  /// फ़ोटो का folder; मिलने तक फ़ोटो-हिस्सा छिपा रहता है
  String? _docs;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _askNotifications();
      _openPhotos();
    });
  }

  Future<void> _openPhotos() async {
    final p = AppScope.read(context).physical;
    try {
      final d = await PhysicalPhotoFiles.documents();
      if (mounted) setState(() => _docs = d.path);
    } catch (_) {
      return; /* टेस्ट */
    }
    await PhysicalPhotos(p).recover();
  }

  /// Android 13+: GPS दौड़ की foreground-service सूचना दिखे, इसलिए पहली बार POST_NOTIFICATIONS माँगें
  Future<void> _askNotifications() async {
    final st = AppScope.read(context);
    if (st.physical.notifAsked) return;
    st.physical.markNotifAsked();
    try {
      await const MethodChannel('oprep/device').invokeMethod<bool>('requestNotifications');
    } catch (_) {/* पुराने Android / टेस्ट */}
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final p = st.physical;
    // पन्ने पर चुनी परीक्षा → ऐप की परीक्षा → प्रोफ़ाइल की पहली PET परीक्षा → सिपाही (एक-परीक्षा वाले ऐप में केवल वही); होमगार्ड हर रूप में, सबसे नीचे
    final exams = [
      for (final e in PetExam.values) if (Integrations.petExams.contains(e.id) && appExams.contains(e.id)) e.id,
      ...Integrations.physicalOnlyExams,
    ];
    final exam = [?p.petExam, st.exam, ...st.profile.exams].firstWhere(exams.contains, orElse: () => 'sipahi');
    final age = st.profile.ageOn(st.now);
    final dob = st.profile.dob;
    var months = 0;
    if (dob != null) {
      final b = DateTime.parse(dob);
      months = (st.now.year - b.year) * 12 + st.now.month - b.month - (st.now.day < b.day ? 1 : 0);
    }
    final body = p.body ?? BodyProfile(heightCm: st.profile.heightCm, ageYears: age, ageMonths: months % 12);
    final gender = PetGender.fromId(st.profile.gender == 'M' ? 'male' : 'female');
    final docs = _docs, photos = PhysicalPhotos(p);
    return PhysicalHome(
      exam: PetExam.fromId(exam),
      exams: [for (final e in exams) PetExam.fromId(e)],
      onExamChanged: (e) => p.setPetExam(e.id),
      now: st.now,
      gender: gender,
      lang: st.lang,
      petHistory: p.pet,
      runHistory: p.runs,
      weightLog: p.weights,
      profile: body,
      petTestOpen: Schedule.isPetDay(st.now), // नाप हर दिन; 'pet_test' सिक्के केवल सोमवार (रविवार आराम)
      onPetTestSaved: p.addPet,
      onPetTestDeleted: p.removePet,
      onShareReport: (e, format) => PhysicalShare.share(
          context,
          ReportInput(
            exam: e,
            gender: gender,
            entries: p.pet,
            runs: p.runs,
            studentName: st.profile.name,
            lang: st.lang,
            date: st.now,
            // थर्ड जेंडर पर महिला वर्ग के नियम लगते हैं, पर सबके सामने जाने वाली रिपोर्ट में "महिला" न लिखें
            showGender: st.profile.gender != 'T',
          ),
          format),
      photos: docs == null ? const [] : [for (final x in p.photos) x.withPath('$docs/${x.path}')],
      onAddPhoto: docs == null ? null : (e, ev) => photos.add(context, e, ev, day: st.now, lang: st.lang),
      onDeletePhoto: (x) => photos.delete(x.withPath(x.path.substring(docs!.length + 1))),
      onSharePhoto: (x) => PhysicalPhotos.share(context, x, st.lang),
      onRunSaved: p.addRun,
      onShareRun: (r) => PhysicalShare.shareRun(context, r,
          history: p.runs, studentName: st.profile.name, lang: st.lang, showGender: st.profile.gender != 'T'),
      onRunDeleted: p.removeRun,
      onAnnounce: (line) {
        if (st.soundOn) Speaker.instance.speak(line, st.lang);
      },
      onWeightSaved: p.addWeight,
      onProfileChanged: p.setBody,
      onCoins: (c, reason) => st.coins.earn('physical', c, ref: reason),
      onRecord: p.addRecord,
      // रनिंग कोच इसी नाम से पुकारता है: दौड़ के पन्ने पर लिखा नाम, नहीं तो प्रोफ़ाइल के नाम का पहला शब्द
      coachName: p.coachName ?? (st.profile.name.trim().isEmpty ? null : st.profile.name.trim().split(RegExp(r'\s+')).first),
      onCoachNameChanged: p.setCoachName,
      runTargets: p.runTargets,
      onRunTargetChanged: p.setRunTarget,
      runSettings: p.runSettings,
      onRunSettingsChanged: p.setRunSettings,
      // ऐप की परीक्षा में दौड़ है या पहले यहाँ चुनी जा चुकी: सूची अपने-आप नहीं खुलती
      examChosen: p.petExam != null || exams.contains(st.exam),
      showAppBar: widget.showAppBar,
      // आवाज़ से मार्गदर्शन: रनिंग घड़ी पर 🔊 (पहली बार एक बार अपने-आप)
      guideButton: (id) => VoiceReplayButton(id, intro: true, size: 34),
    );
  }
}

/// अवतार दुकान (oprep_avatar.AvatarShopScreen) — props से बनती है; हर callback पर ऐप सहेजता है
class ShopRoute extends StatelessWidget {
  const ShopRoute({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final c = st.coins;
    return AvatarShopScreen(
      lang: st.lang,
      coinsSpendable: c.balance,
      totalEarned: c.rankEarned,
      owned: c.owned,
      equipped: c.equippedSet,
      powerUpCounts: c.powerUps,
      onBuy: (id, price) => c.spend(id, price),
      onEquip: (id, wear, newEquipped) => c.setEquipped(newEquipped),
    );
  }
}
