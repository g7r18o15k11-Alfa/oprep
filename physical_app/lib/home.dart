import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_style/oprep_style.dart';

import 'app_state.dart';
import 'device.dart';
import 'menu.dart';
import 'photos.dart';
import 'pro.dart';
import 'share.dart';
import 'voice.dart';

/// package का पूरा PhysicalHome। सब callback OPrep के PhysicalScreen (app/lib/integrations.dart) जैसे।
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// फ़ोटो का folder; मिलने तक फ़ोटो-हिस्सा छिपा रहता है
  String? _docs;

  /// फ़िज़िकल पन्ने का साइड पैनल इसी ऐप के मेनू में: एक ही ☰
  final _panel = PhysicalPanel();

  late final _phone = AppPhone(AppScope.read(context).store);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final p = AppScope.read(context).physical;
      // Android 13+: GPS दौड़ की सूचना दिखे, इसलिए एक बार अनुमति
      if (!p.notifAsked) {
        p.markNotifAsked();
        Device.requestNotifications();
      }
      _openPhotos();
      final st = AppScope.read(context);
      if (st.recovered case final r?) {
        st.recovered = null;
        final m = r.distanceMeters.round();
        pToast(context, st.s('पिछली दौड़ बीच में रुक गई थी। $m मी. तक इतिहास में सहेजी है।', 'Your last run stopped midway. Saved up to $m m in the history.'));
      }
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

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return Scaffold(
      backgroundColor: G.page,
      drawer: AppMenu(panel: _panel),
      body: Builder(builder: (c) => _physical(st, () => Scaffold.of(c).openDrawer())),
    );
  }

  /// अकादमी का वही नंबर जो वेबसाइट पर है।
  static const academyPhone = '9955150786';

  Future<void> _mentor(MentorWay way, MentorTopic topic, String lang) async {
    final hi = lang == 'hi';
    final text = Uri.encodeComponent(switch (topic) {
      MentorTopic.bounding => hi ? 'नमस्ते जौहर सर, मुझे बाउंडिंग रनिंग सीखनी है।' : 'Hello Jauhar Sir, I want to learn bounding running.',
      MentorTopic.base => hi ? 'नमस्ते जौहर सर, आख़िरी चक्कर में मेरी रफ़्तार गिर जाती है। मुझे एरोबिक बेस बनाना है।' : 'Hello Jauhar Sir, I slow down on the last lap. I want to build my aerobic base.',
    });
    final ok = await Device.open(way == MentorWay.call ? 'tel:+91$academyPhone' : 'https://wa.me/91$academyPhone?text=$text');
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(hi ? 'जौहर सर, ALFA ACADEMY: $academyPhone' : 'Jauhar Sir, ALFA ACADEMY: $academyPhone')));
    }
  }

  Widget _physical(AppState st, VoidCallback menu) {
    final p = st.physical, docs = _docs, photos = PhysicalPhotos(p);
    final gender = petGenderOf(st.gender);
    // थर्ड जेंडर पर महिला वर्ग के नियम लगते हैं, पर सबके सामने जाने वाली रिपोर्ट में "महिला" न लिखें
    final showGender = st.gender != 'T';
    return PhysicalHome(
      key: ValueKey('home_${st.epoch}'),
      exam: st.exam,
      exams: st.myExams,
      onExamChanged: (e) => p.setPetExam(e.id),
      now: st.now,
      gender: gender,
      lang: st.lang,
      petHistory: p.pet,
      runHistory: p.runs,
      weightLog: p.weights,
      profile: st.body,
      onPetTestSaved: p.addPet,
      onPetTestDeleted: p.removePet,
      onShareReport: (e, format) => PhysicalShare.share(
          context,
          ReportInput(exam: e, gender: gender, entries: p.pet, runs: p.runs, studentName: st.name, lang: st.lang, date: st.now, showGender: showGender),
          format),
      photos: docs == null ? const [] : [for (final x in p.photos) x.withPath('$docs/${x.path}')],
      onAddPhoto: docs == null ? null : (e, ev) => photos.add(context, e, ev, day: st.now, lang: st.lang),
      onMentor: (way, topic) => _mentor(way, topic, st.lang),
      onDeletePhoto: (x) => photos.delete(x.withPath(x.path.substring(docs!.length + 1))),
      onSharePhoto: (x) => PhysicalPhotos.share(context, x, st.lang),
      onRunSaved: (r) {
        p.addRun(r);
        st.countRun(r);
      },
      onShareRun: (r) => PhysicalShare.shareRun(context, r, history: p.runs, studentName: st.name, lang: st.lang, showGender: showGender),
      onRunDeleted: p.removeRun,
      onAnnounce: (line) {
        if (st.sound) Speaker.instance.speak(line, st.lang);
      },
      onWeightSaved: p.addWeight,
      onProfileChanged: p.setBody,
      // onCoins नहीं: सिक्के OPrep के खाते की चीज़ हैं; package इनके बिना कुछ नहीं दिखाता
      onRecord: p.addRecord,
      coachName: st.coachName,
      onCoachNameChanged: p.setCoachName,
      runTargets: st.runTargets,
      onRunTargetChanged: p.setRunTarget,
      runSettings: p.runSettings,
      onRunSettingsChanged: p.setRunSettings,
      // एक ही परीक्षा हो तो पूछना नहीं
      examChosen: p.petExam != null || st.myExams.length == 1,
      panel: _panel,
      showAppBar: true,
      onMenu: menu,
      playerName: st.name,
      board: true,
      pro: st.pro ? null : ProGate(locked: st.locked, freeLeft: st.freeLeft, onPro: () => openPro(context)),
      guideButton: GuideButton.new,
      phone: _phone,
      warmUp: !st.warmed,
      onWarmed: st.markWarmed,
      onTrialRun: st.countRun,
      onShareTrial: (r, name) => PhysicalShare.shareRun(context, r, history: const [], studentName: name, lang: st.lang, showGender: true),
      tracks: p.tracks,
      onTracksChanged: p.setTracks,
    );
  }
}
