import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_style/oprep_style.dart';

import 'app_state.dart';
import 'device.dart';
import 'logo.dart';
import 'menu.dart';
import 'onboarding.dart' show LangButtons;
import 'photos.dart';
import 'share.dart';
import 'ui.dart';
import 'voice.dart';

const lookIcons = {'dark': Icons.dark_mode_rounded, 'light': Icons.light_mode_rounded, 'white': Icons.contrast_rounded};

/// पतली शीर्ष पट्टी + package का पूरा PhysicalHome। सब callback OPrep के PhysicalScreen (app/lib/integrations.dart) जैसे।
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
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          _Header(st: st),
          Expanded(child: _physical(st)),
        ]),
      ),
    );
  }

  Widget _physical(AppState st) {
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
      profile: p.body ?? const BodyProfile(),
      onPetTestSaved: p.addPet,
      onPetTestDeleted: p.removePet,
      onShareReport: (e, format) => PhysicalShare.share(
          context,
          ReportInput(exam: e, gender: gender, entries: p.pet, runs: p.runs, studentName: st.name, lang: st.lang, date: st.now, showGender: showGender),
          format),
      photos: docs == null ? const [] : [for (final x in p.photos) x.withPath('$docs/${x.path}')],
      onAddPhoto: docs == null ? null : (e, ev) => photos.add(context, e, ev, day: st.now, lang: st.lang),
      onDeletePhoto: (x) => photos.delete(x.withPath(x.path.substring(docs!.length + 1))),
      onSharePhoto: (x) => PhysicalPhotos.share(context, x, st.lang),
      onRunSaved: p.addRun,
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
      runTargets: p.runTargets,
      onRunTargetChanged: p.setRunTarget,
      runSettings: p.runSettings,
      onRunSettingsChanged: p.setRunSettings,
      // एक ही परीक्षा हो तो पूछना नहीं
      examChosen: p.petExam != null || st.myExams.length == 1,
      panel: _panel,
      guideButton: GuideButton.new,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.st});
  final AppState st;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Duo(0x66FFB300, 0x66FFB300, 0xFFD5DCE6), width: 1.2))),
        child: Row(children: [
          BoxIcon(key: const ValueKey('hd_menu'), icon: Icons.menu_rounded, label: st.s('मेनू', 'Menu'), onTap: () => Scaffold.of(context).openDrawer()),
          const SizedBox(width: 6),
          Expanded(child: Wordmark(lang: st.lang)),
          const SizedBox(width: 6),
          LangButtons(st: st),
          const SizedBox(width: 2),
          BoxIcon(key: const ValueKey('hd_look'), icon: lookIcons[st.look]!, label: st.s('थीम बदलें', 'Change theme'), onTap: st.nextLook),
        ]),
      );
}
