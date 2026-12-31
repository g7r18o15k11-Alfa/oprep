// काँच जैसा साइड मेनू (REPORT §8, निदेशक का फ़ैसला; गेम-रूप चरण A — मॉकअप ⑧)। ☰ से खुलता है; back या बाहर छूने पर बंद — ऐप नहीं।
// blur 14 + 80% पारदर्शी गहरा पैनल + सुनहरी बारीक किनार; "हल्के इफ़ेक्ट" में blur नहीं, ठोस 96% पैनल।
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../master/master_screens.dart';
import '../cloud/live_service.dart';
import '../screens/challenges.dart';
import '../screens/cloud_ui.dart' show googleLogin;
import 'ai_trio.dart';
import 'coach_marks.dart';
import 'voice_button.dart';


import '../engine/schedule.dart';
import '../core/exam_shelf.dart' show sampleExams;
import '../core/flavor.dart';
import '../integrations.dart';
import '../core/version.dart' show appVersion;
import '../screens/about.dart';
import '../screens/app_info_screen.dart';
import '../screens/shell.dart' show HomeShellState;
import 'gfx/game.dart';
import 'player/player.dart' show PlayerBadge, PlayerBadgeData, PlayerBadgeSize;
import '../screens/arcade.dart';
import '../screens/coins_hub.dart';
import '../screens/current_affairs.dart';
import '../screens/diary.dart' show DiaryScreen;
import '../screens/eligibility.dart';
import '../screens/favorites.dart';
import '../screens/essentials.dart';
import '../screens/job_info.dart';
import '../screens/syllabus.dart';
import '../screens/coinloot.dart' show openCoinLoot;
import '../screens/home.dart' show pickExam, telegramUrl;
import '../screens/jobs.dart';
import '../screens/onboarding.dart' show ProfileEditScreen;
import '../screens/papers.dart';
import '../screens/qfilter_sheet.dart';
import '../screens/privacy.dart';
import '../screens/settings.dart';
import '../screens/study.dart' show showPyqPicker;
import 'topic_picker.dart' show openStudyKind;
import 'common.dart';
import '../core/record_prefs.dart' show alfaLine;
import '../screens/record_flow.dart' show startAppRecording;
import '../screens/news.dart' show NewsScreen;
import '../core/payment.dart' show PaymentProviders, proExpText;
import '../core/premium.dart' show Premium;
import '../core/pro_access.dart';
import '../core/trial.dart';
import 'premium_gate.dart' show PremiumScreen, trialDate;

import 'package:oprep_arcade/oprep_arcade.dart' show ArcadeGames, ArcadeStrings;

/// साइड पैनल (गेम-रूप चरण A, मॉकअप ⑧): ऊपर षट्कोण-फ़ोटो + चमकता नाम + ID + लेवल; हर हिस्सा अपनी रंगीन तिरछी पट्टी में
/// खुलता-बंद होता है (▾/▸, 200 ms; इस सत्र भर याद), अंदर पतली पंक्तियाँ — रंगीन बायाँ किनारा + चमकदार ढाल वाला आइकन।
/// गति-बजट: लगातार चमक सिर्फ़ नाम और पैनल का किनारा (lite में स्थिर)।
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  /// इस सत्र में कौन-से हिस्से खुले हैं (ऐप बंद होने तक याद; पहले से "पढ़ाई का सामान" और "सीखने वाले खेल")
  static final Set<String> _open = {'material', 'games.learn'};
  static bool isOpen(String id) => _open.contains(id);

  /// निदेशक (19 दिसं): एक समय में एक ही ड्रॉअर — नया खोलते ही उसी स्तर का पहला अपने-आप बंद
  /// (ऊपरी हिस्से आपस में; "games.learn" जैसे उप-हिस्से अपने ही परिवार में)।
  static final ValueNotifier<int> sections = ValueNotifier(0);
  static String _parent(String id) => id.contains('.') ? id.substring(0, id.lastIndexOf('.')) : '';
  static void setOpen(String id, bool v) {
    if (v) {
      final p = _parent(id);
      _open.removeWhere((o) => o != id && _parent(o) == p);
      _open.add(id);
    } else {
      _open.remove(id);
    }
    sections.value++;
  }

  /// टेस्ट: सारे हिस्से खुले (हर पंक्ति ढूँढी जा सके)
  @visibleForTesting
  static void openAll() => _open.addAll(const ['material', 'tests', 'jobs', 'games', 'games.learn', 'games.fun', 'games.friends', 'coins', 'app', 'help']);

  /// टेस्ट: शुरू वाली हालत
  @visibleForTesting
  static void resetSections() => _open
    ..clear()
    ..addAll(const ['material', 'games.learn']);

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final exam = st.exam;
    final avail = st.examAvailable(exam);
    final now = st.now;
    final missed = avail
        ? Schedule.missedSundays(
            now,
            st.profile.createdAt.isEmpty ? now : DateTime.parse(st.profile.createdAt),
            (wk) => st.progress.mockForWeek(exam, wk) != null,
          ).length
        : 0;
    final openJobs = openJobsFor(st).length;
    final mistakes = st.progress.openMistakes(exam).length;
    // मेनू बंद होते ही इसका context हट जाता है — आगे का काम (sheet के बाद test शुरू करना आदि) टिकाऊ context से
    // (पहले ग़लती-डायरी/PYQ में filter चुनने के बाद कुछ नहीं होता था, क्योंकि drawer का context जा चुका था)
    BuildContext host() {
      final h = HomeShellState.current;
      if (h != null && h.mounted) return h.context;
      final n = navigatorKey.currentContext;
      return n != null && n.mounted ? n : context;
    }

    void go(Widget w) {
      final nav = Navigator.of(context);
      nav.pop();
      nav.push(page(w));
    }

    void run(void Function(BuildContext c) f) {
      final c = host();
      Navigator.pop(context);
      f(c);
    }

    void study(int kind, {String? title}) => run((c) => openStudyKind(c, kind, pageTitle: title));
    // पढ़ाई का सामान — OP Essential Kit सबसे ऊपर, सुनहरा
    final material = <Widget>[
      if (st.news.visible) _Item(Icons.campaign_rounded, G.gold2, s.t('nw_page'), key: const ValueKey('dr_news'), sub: s.t('nw_sub'), gold: true, onTap: () => go(const NewsScreen())),
      _Item(Icons.inventory_2_rounded, G.gold2, s.t('ess_title'),
          key: const ValueKey('dr_ess'), sub: s.t('c8_dr_ess_s'), gold: true, onTap: () => run((c) => openEssentials(c))),
      _Item(Icons.menu_book_rounded, G.notes, s.t('t7_dr_notes'), key: const ValueKey('dr_notes'), onTap: () => study(0)),
      _Item(Icons.edit_note_rounded, G.gold2, s.t('dy_t'), key: const ValueKey('dr_diary'), sub: s.t('dy_s'), onTap: () => go(const DiaryScreen())),
      _Item(Icons.star_rounded, G.gold2, s.t('fv_t'), key: const ValueKey('dr_fav'), sub: s.t('fv_s'), onTap: () => go(const FavoritesScreen())),
      _Item(Icons.bolt_rounded, G.oneLiner, s.t('t7_dr_ol'), key: const ValueKey('dr_ol'), onTap: () => study(1)),
      _Item(Icons.task_alt_rounded, G.mcq, s.t('t7_dr_mcq'), key: const ValueKey('dr_mcq'), onTap: () => study(2, title: s.t('t7_dr_mcq'))),
      // F1 (निदेशक, फ़ोन-जाँच 3: "बहुत इंपॉर्टेंट चीज़ है"): पढ़ाई टैब के MasterSpotlight जैसा — सुनहरा किनारा + चमक-लकीर +
      // आगे-पीछे हिलती उँगली (साझा ShimmerSweep / DropArrow; "एनिमेशन बंद" पर स्थिर)
      _MasterSpot(title: s.t('mb_entry_title'), key: const ValueKey('dr_master'), onTap: () => go(const MasterHomeScreen())),
      _Item(Icons.newspaper_rounded, G.ca, s.t('dr_ca_all'),
          key: const ValueKey('dr_ca'), badge: st.feeds.ca != null ? s.t('dr_new') : null, onTap: () => go(const CurrentAffairsScreen())),
    ];
    final tests = <Widget>[
      if (avail) ...[
        _Item(Icons.description_rounded, G.pyq, s.t('dr_papers'),
            key: const ValueKey('dr_papers'), badge: missed > 0 ? '$missed' : null, onTap: () => go(PapersScreen(exam: exam))),
        // असली पेपर न छपते हों (अग्निवीर) तो यही बटन सेना के नमूना पेपर खोले, ख़ाली सूची नहीं
        sampleExams.contains(exam)
            ? _Item(Icons.history_edu_rounded, G.pyq, s.t('army_papers'), key: const ValueKey('dr_pyq'), onTap: () => go(PapersScreen(exam: exam, samples: true)))
            : _Item(Icons.history_edu_rounded, G.pyq, s.t('pyq_practice'), key: const ValueKey('dr_pyq'), onTap: () => run((c) => showPyqPicker(c, exam))),
      ],
    ];
    final jobs = <Widget>[
      // सूचना → पूरी जानकारी → योग्यता जाँच → फ़िज़िकल टेस्ट → सिलेबस
      _Item(Icons.work_rounded, G.orange, s.t('c8_dr_jobs'), key: const ValueKey('dr_jobs'), badge: openJobs > 0 ? '$openJobs' : null, onTap: () => go(const JobsScreen())),
      _Item(Icons.fact_check_rounded, G.green, s.t('c8_dr_jobinfo'), key: const ValueKey('dr_jobinfo'), onTap: () => go(const JobInfoScreen())),
      _Item(Icons.verified_rounded, G.orange, s.t('c8_dr_elig'), key: const ValueKey('dr_elig'), onTap: () => go(const EligibilityScreen())),
      // सबके लिए: चुनी परीक्षा में दौड़ न हो तब भी पन्ने पर होमगार्ड और बाकी परीक्षाएँ हैं (निदेशक को 27 दिसं को होमगार्ड नहीं दिखा था)
      _Item(Icons.directions_run_rounded, G.cyan, s.t('c8_dr_pet'),
          key: const ValueKey('dr_physical'), onTap: () => go(Integrations.physicalScreen(context, exam: exam, lang: st.lang, gender: st.profile.gender))),
      _Item(Icons.list_alt_rounded, G.amber, s.t('c8_dr_syllabus'), key: const ValueKey('dr_syllabus'), onTap: () => go(const SyllabusScreen())),
    ];
    // खेल का नाम = खेल के पन्ने का शीर्षक, हूबहू (समीक्षा 06: "गणित जिम"/"गणित-शाला" जैसे बेमेल नाम)।
    // हिंदी में सिर्फ़ हिंदी नाम; English में नाम + छोटा अर्थ ("Math Gym — mental maths")
    final ag = ArcadeStrings(st.lang == 'en' ? 'en' : 'hi');
    final en = st.lang == 'en';
    Widget game(String id, IconData icon, Color color) => _Item(icon, color, ag.t('g.$id'),
        key: ValueKey('dr_game_$id'), meaning: en ? s.t('dr2_gs_$id') : null, onTap: () => run((c) => openArcadeGame(c, id)));
    final games = <Widget>[
      _Item(Icons.sports_esports_rounded, G.violet, s.t('dr_arcade'), key: const ValueKey('dr_arcade'), onTap: () => go(const ArcadeScreen())),
      _SubGroup(
        id: 'games.learn',
        title: s.t('c8_dr_g_learn'),
        color: G.violet,
        key: const ValueKey('dr_sub_learn'),
        children: [
          game(ArcadeGames.mathGym, Icons.fitness_center_rounded, G.mcq),
          game(ArcadeGames.mathRain, Icons.calculate_rounded, G.green),
          game(ArcadeGames.wordRain, Icons.text_fields_rounded, G.orange),
          game(ArcadeGames.sentenceBuilder, Icons.short_text_rounded, G.ca),
          game(ArcadeGames.vocabBuilder, Icons.translate_rounded, G.amber),
          game(ArcadeGames.fastFire, Icons.bolt_rounded, G.special2),
          // दौर 7 (निदेशक): "प्रश्न-बारिश" हटा — वही MCQ पन्ना "पढ़ाई का सामान → MCQ अभ्यास" में है
        ],
      ),
      _SubGroup(
        id: 'games.fun',
        title: s.t('c8_dr_g_fun'),
        color: G.violet,
        key: const ValueKey('dr_sub_fun'),
        children: [
          game(ArcadeGames.mathGrid, Icons.grid_on_rounded, G.cyan),
          game(ArcadeGames.mathDash, Icons.directions_run_rounded, G.violet),
          game(ArcadeGames.monsterBattle, Icons.shield_moon_rounded, G.red),
        ],
      ),
      _SubGroup(
        id: 'games.friends',
        title: s.t('c8_dr_g_friends'),
        color: G.violet,
        key: const ValueKey('dr_sub_friends'),
        children: [
          _Item(Icons.sports_kabaddi_rounded, G.special2, s.t('ch_title'),
              key: const ValueKey('dr_challenges'),
              badge: st.cloud.social && LiveService.of(st.cloud).badge > 0 ? '${LiveService.of(st.cloud).badge}' : null,
              onTap: st.cloud.isMinor ? () => run((c) => toast(c, s.t('cl_minor'))) : () => go(const PlayFriendsScreen())),
          _Item(Icons.flash_on_rounded, G.gold2, s.t('coinloot_t'), key: const ValueKey('dr_loot'), onTap: () => run((c) => st.cloud.isMinor ? toast(c, s.t('cl_minor')) : openCoinLoot(c))),
        ],
      ),
    ];
    final coins = <Widget>[
      _Item(Icons.toll_rounded, G.gold2, s.t('coin_hub_title'), key: const ValueKey('dr_hub'), onTap: () => run((c) => openCoinHub(c))),
      _Item(Icons.shield_rounded, G.amber, s.t('dr_shop'), key: const ValueKey('dr_shop'), onTap: () => go(const ShopRoute())),
    ];
    final app = <Widget>[
      // "मेरी प्रोफ़ाइल" और "परीक्षा बदलें" सिर्फ़ ऊपर (नाम-पट्टी और परीक्षा-बिल्ला) — नीचे दोहराई पंक्तियाँ हटीं (समीक्षा 06)
      _Item(Icons.settings_rounded, G.muted, s.t('dr_settings'), key: const ValueKey('dr_settings'), onTap: () => go(const SettingsScreen())),
      _Item(Icons.lock_rounded, G.muted, s.t('dr_privacy'),
          key: const ValueKey('dr_privacy'), onTap: () => run((c) => openPrivacy(c))), // दौर 2: sheet नहीं, नया पन्ना
    ];
    final help = <Widget>[
      _Item(Icons.support_agent_rounded, G.cyan, s.t('dr_help'), key: const ValueKey('dr_help'), onTap: () => run((c) => openLink(c, telegramUrl))),
      _Item(Icons.tour_rounded, G.cyan, s.t('tour_again'), key: const ValueKey('dr_tour'), onTap: () => run((c) => restartTour(c))),
    ];
    // दो पंक्ति वाली पट्टियाँ: बड़े अक्षरों पर थोड़ी ऊँची
    final stripH = MediaQuery.textScalerOf(context).scale(40).clamp(40.0, 50.0);
    return _GlowEdge(
      child: ClipRRect(
        borderRadius: BorderRadius.horizontal(right: opCorner(18)),
        child: Glass(
          blur: true,
          chamfer: true,
          cut: 0,
          accent: C.goldDeep,
          fill: const Duo(0xFF0D1120, 0xFFFFFDF6, 0xFFFFFFFF),
          padding: EdgeInsets.zero,
          child: SafeArea(
            child: ListView(
              key: const ValueKey('drawer_list'),
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 20),
              children: [
                _DrawerHeader(
                  data: PlayerBadgeData.me(st),
                  // निदेशक (दूसरा फ़ीडबैक): जिसका यूज़र नेम नहीं बना, उसे ख़ाली जगह की जगह छोटा बटन — वही Google-login → यूज़र नेम रास्ता
                  makeUsername: s.t('aaj2_make_username'),
                  onMakeUsername: () => run((c) => googleLogin(c)),
                  onProfile: () => go(const ProfileEditScreen()),
                  onClose: () => Navigator.pop(context),
                  closeTip: s.t('close'),
                  examBadge: Flavor.isConstable
                      ? ExamBadge(st.examName(exam), key: const ValueKey('drawer_exam'), compact: true, label: s.t('my_exam'))
                      : ExamBadge(
                          st.examName(exam),
                          key: const ValueKey('drawer_exam'),
                          compact: true,
                          label: s.t('exam_sheet_title'),
                          // तंग फ़ोन: "बदलें" की जगह परीक्षा का पूरा नाम (▾ रहता है)
                          hint: MediaQuery.sizeOf(context).width < 350 ? null : s.t('exam_change_hint'),
                          onTap: () => run((c) => pickExam(c)),
                        ),
                ),
                const SizedBox(height: 4),
                // निदेशक (19 दिसं): "ग़लतियाँ और सुधार" हमारा सबसे तगड़ा फ़ीचर — साइड पैनल में सबसे ऊपर, अलग से
                if (avail)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 0, 2, 4),
                    child: GameStrip(
                      key: const ValueKey('dr_mistakes'),
                      color: G.red,
                      height: stripH,
                      title: s.t('dr_mistakes_top'),
                      sub: mistakes > 0 ? s.f('dr_mistakes_left', {'n': mistakes}) : s.t('mk_empty_t'),
                      lead: const Icon(Icons.gps_fixed_rounded, color: G.red, size: 22),
                      trailing: StripGo(color: G.red, label: mistakes > 0 ? s.t('dr_mistakes_go') : null),
                      onTap: () => run((c) => startMistakes(c, exam)),
                    ),
                  ),
                // निदेशक (19 दिसं): AI टीचर भी सबसे ऊपर, "ग़लतियाँ और सुधार" के ठीक नीचे — टीचर के असली चेहरे के साथ, स्पेशल रंग
                // 25 दिसं (निदेशक): पट्टी बीच से आधी — बाएँ AI स्टडी टीचर, दाएँ ALFA Study Bot (नीचे सूची में दोहराव हटा)
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 0, 2, 0),
                  child: AiTrioStrip(id: 'dr', open: go),
                ),
                // 25 दिसं (निदेशक): क़ीमत वाला पन्ना फ़्री महीने में भी खुले। केवल वहाँ, जहाँ ख़रीद है
                if (ProAccess.enforced && PaymentProviders.canBuyInApp)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 4, 2, 0),
                    child: GameStrip(
                      key: const ValueKey('dr_pro'),
                      color: G.gold2,
                      height: stripH,
                      lead: const Icon(Icons.workspace_premium_rounded, size: 20, color: G.gold1),
                      title: s.t('pr_dr'),
                      sub: ProAccess.paid
                          ? s.f('pr_on_s', {'d': proExpText(Premium.instance.exp, st.lang)})
                          : ProAccess.inTrial
                          ? (Trial.instance.daysLeft == 0 ? s.t('tri_last') : s.f('tri_until', {'d': trialDate(s)}))
                          : null,
                      trailing: const StripGo(color: G.gold2),
                      onTap: () => go(const PremiumScreen()),
                    ),
                  ),
                _Section(id: 'material', icon: Icons.auto_stories_rounded, title: s.t('dr_g_material'), color: G.green, children: material),
                if (tests.isNotEmpty) _Section(id: 'tests', icon: Icons.edit_note_rounded, title: s.t('dr_g_tests'), color: G.blue, children: tests),
                _Section(id: 'jobs', icon: Icons.work_rounded, title: s.t('dr_g_jobs'), color: G.orange, children: jobs),
                _Section(id: 'games', icon: Icons.sports_esports_rounded, title: s.t('dr2_g_games'), color: G.violet, children: games),
                _Section(id: 'coins', icon: Icons.toll_rounded, title: s.t(Flavor.shop ? 'dr2_g_coins' : 'dr2_g_coins_p'), color: G.amber, children: coins),
                // ऐप-वीडियो — अलग चमकीली लाल पट्टी (निदेशक: रिकॉर्डिंग को उभारें)
                _Strip(
                  key: const ValueKey('dr_video'),
                  icon: Icons.videocam_rounded,
                  title: s.t('dr_video'),
                  colors: const [G.danger2, G.danger1],
                  tag: s.t('dr2_rec'),
                  onTap: () => run((c) => startAppRecording(navigatorKey.currentContext ?? c)),
                ),
                _Section(id: 'app', icon: Icons.tune_rounded, title: s.t('dr2_g_app'), color: const Duo(0xFF64748B, 0xFF64748B, 0xFF56657A), children: app),
                _Section(id: 'help', icon: Icons.support_agent_rounded, title: s.t('dr_g_help'), color: G.cyan, children: help),
                const SizedBox(height: 6),
                // निदेशक (30 दिसं): "ऐप के बारे में", संस्करण पट्टी पर ही दिखे
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 0, 2, 6),
                  child: GameStrip(
                    key: const ValueKey('dr_appinfo'),
                    color: G.cyan,
                    height: 36,
                    lead: const Icon(Icons.info_rounded, size: 20, color: G.cyan),
                    title: s.t('ai_t'),
                    trailing: Padding(padding: const EdgeInsets.only(right: 8), child: Text(appVersion, key: const ValueKey('dr_appinfo_v'), style: numStyle(14, color: G.text))),
                    onTap: () => go(const AppInfoScreen()),
                  ),
                ),
                // सबसे आख़िर में: "ALFA Academy के बारे में"
                _AlfaCard(title: s.t('about'), sub: s.t('dr_about_s'), onTap: () => go(const AboutScreen())),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(alfaLine, key: const ValueKey('dr_alfa_line'), maxLines: 1, style: ts(11.5, c: C.muted, w: FontWeight.w700, h: 1.3)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// F1: "मास्टर बैंक सारी परीक्षाएँ" — साइड पैनल की ख़ास पंक्ति (पढ़ाई टैब के MasterSpotlight का रूप: सुनहरी तिरछी किनार,
/// चमक, बाईं ओर पंक्ति की ओर इशारा करती, आगे-पीछे हिलती उँगली)। ऊँचाई 44 dp।
class _MasterSpot extends StatelessWidget {
  const _MasterSpot({super.key, required this.title, required this.onTap});
  final String title;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    const inner = ChamferShape(cut: 9);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          customBorder: inner,
          child: Container(
            height: Plain.h(40),
            decoration: ShapeDecoration(
              shape: const ChamferShape(cut: 10, side: BorderSide(color: G.gold1, width: 1.6)),
              gradient: const OpLinear(colors: [Duo(0xFF4A3508, 0xFFFBF2E0, 0xFFFFFFFF), Duo(0xFF1A1630, 0xFFF4EBD3, 0xFFFFFFFF)], stops: [0, .7]),
              shadows: [OpGlow(color: G.gold2.withValues(alpha: .45), blurRadius: 10)],
            ),
            child: ShimmerSweep(
              period: const Duration(milliseconds: 3600),
              strength: .3,
              color: G.gold1,
              shape: inner,
              child: Row(children: [
                // उँगली: touch_app ऊपर इशारा करता है → 90° घुमाकर दाईं ओर (पंक्ति की ओर); DropArrow की उछाल अब आगे-पीछे
                const SizedBox(
                  key: ValueKey('dr_master_finger'),
                  width: 34,
                  child: Center(
                    child: RotatedBox(quarterTurns: 1, child: DropArrow(icon: Icons.touch_app_rounded, size: 24, color: G.gold1)),
                  ),
                ),
                const _GlossTile(Icons.account_tree_rounded, G.gold2, size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(title,
                        maxLines: 1,
                        style: ts(15, w: FontWeight.w900, c: G.gold1, h: 1.1).copyWith(shadows: [OpTextGlow(color: G.gold2.withValues(alpha: .6), blurRadius: 8)])),
                  ),
                ),
                const Padding(padding: EdgeInsets.only(right: 8), child: StripGo(color: G.gold2)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// चमकदार ढाल वाला छोटा आइकन-टाइल (सादे आइकन की जगह)
class _GlossTile extends StatelessWidget {
  const _GlossTile(this.icon, this.color, {this.size = 26});
  final IconData icon;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Plain.on
      ? Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: Plain.pale(color), borderRadius: opRadius(4)),
          child: Icon(icon, size: size * .66, color: Plain.snap(color)),
        )
      : Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: opRadius(size * .28),
          gradient: OpLinear(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [opShade(color, Colors.white, .35), color, opShade(color, Colors.black, .35)],
            stops: const [0, .5, 1],
          ),
          border: Border.all(color: C.hi.withValues(alpha: .25), width: .8),
          boxShadow: [OpGlow(color: color.withValues(alpha: .35), blurRadius: 6, spreadRadius: -1)],
        ),
        child: Stack(children: [
          // ऊपर की चमक (काँच जैसा)
          Positioned(
            left: 2,
            right: 2,
            top: 1.5,
            height: size * .38,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: opRadius(size * .22),
                gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: .45), Colors.white.withValues(alpha: 0)]),
              ),
            ),
          ),
          Center(child: Icon(icon, size: size * .6, color: Colors.white, shadows: const [OpTextGlow(color: Duo(0x66000000, 0x00000000), blurRadius: 2, offset: Offset(0, 1))])),
        ]),
      );
}

/// खंड की पंक्तियाँ दो-दो साथ (निदेशक, 27 दिसं 2026: "साइड पैनल के स्ट्रिप की हाइट कम … कॉम्पैक्ट"): छूने की जगह वही 44,
/// पैनल की ऊँचाई लगभग आधी। उप-समूह और ख़ास पंक्तियाँ पूरी चौड़ाई में; अकेली बची पंक्ति भी।
List<Widget> _twoUp(List<Widget> all) {
  final out = <Widget>[];
  for (var i = 0; i < all.length; i++) {
    if (all[i] is _Item && i + 1 < all.length && all[i + 1] is _Item) {
      out.add(Row(children: [Expanded(child: all[i]), const SizedBox(width: 4), Expanded(child: all[i + 1])]));
      i++;
    } else {
      out.add(all[i]);
    }
  }
  return out;
}

/// खंड के अंदर का बटन: रंगीन बायाँ किनारा + चमकदार आइकन + नाम (दो पंक्ति तक, कटता नहीं)। दिखने में 40, छूने में 44।
class _Item extends StatelessWidget {
  const _Item(this.icon, this.color, this.title, {super.key, required this.onTap, this.badge, this.sub, this.meaning, this.gold = false});
  final IconData icon;
  final Color color;
  final String title;
  final String? badge;

  /// सुनहरी पंक्ति (OP Essential Kit — "शुरुआती छात्र सबसे पहले इसे करें")
  final bool gold;

  /// एक पंक्ति का मतलब: TalkBack के लिए और देर तक दबाने पर (जगह बचाने को स्क्रीन पर नहीं)
  final String? sub;

  /// English में खेल का छोटा अर्थ ("Math Gym — mental maths")
  final String? meaning;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final edge = gold ? G.gold2 : color;
    final hint = sub ?? meaning;
    final item = InkWell(
      onTap: onTap,
      child: SizedBox(
        height: Plain.h(44),
        child: Center(
          child: Container(
            height: Plain.on && MediaQuery.sizeOf(context).width >= 340 ? 36 : 40,
            padding: EdgeInsets.fromLTRB(6, Plain.on ? 0 : 2, 5, Plain.on ? 0 : 2),
            decoration: Plain.on
                ? BoxDecoration(border: Border.all(color: Plain.line), borderRadius: opRadius(Plain.corner))
                : BoxDecoration(
              gradient: OpLinear(
                colors: gold ? const [Duo(0xFF3A2B0B, 0xFFF9F2E1, 0xFFFFFFFF), Duo(0xFF1E170A, 0xFFF6F0E4, 0xFFFFFFFF)] : [G.deep(color, .16), const Duo(0xFF111628, 0xFFFFFDF6, 0xFFFFFFFF)],
              ),
              border: Border(left: BorderSide(color: edge, width: 3)),
              borderRadius: BorderRadius.horizontal(right: opCorner(8)),
            ),
            child: Row(children: [
              _GlossTile(icon, edge, size: 24),
              const SizedBox(width: 7),
              Expanded(child: FitTwoLines(title, style: ts(14, w: FontWeight.w700, h: 1.12, c: gold ? G.gold1 : C.text))),
              if (badge != null)
                Container(
                  constraints: const BoxConstraints(minWidth: 20),
                  height: 18,
                  margin: const EdgeInsets.only(left: 3),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: const ShapeDecoration(color: G.red, shape: SlantBorder(slant: 5)),
                  child: Text(badge!, style: ts(11, w: FontWeight.w800, c: Colors.white, h: 1.1)),
                ),
            ]),
          ),
        ),
      ),
    );
    return Material(type: MaterialType.transparency, child: hint == null ? item : Tooltip(message: hint, child: item));
  }
}

/// खुलने-बंद होने वाला हिस्सा: रंगीन तिरछी पट्टी (▾ खुला / ▸ बंद) + अंदर की पंक्तियाँ, बाएँ से थोड़ी अंदर
class _Section extends StatefulWidget {
  const _Section({required this.id, required this.icon, required this.title, required this.color, required this.children});
  final String id;
  final IconData icon;
  final String title;
  final Color color;
  final List<Widget> children;
  @override
  State<_Section> createState() => _SectionState();
}

class _SectionState extends State<_Section> {
  bool get open => AppDrawer.isOpen(widget.id);
  void _toggle() => AppDrawer.setOpen(widget.id, !open);
  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    AppDrawer.sections.addListener(_changed);
  }

  @override
  void dispose() {
    AppDrawer.sections.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.color;
    const shape = SlantBorder(slant: 10, both: false);
    return Padding(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          header: true,
          button: true,
          expanded: open,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey('dr_sec_${widget.id}'),
              onTap: _toggle,
              child: SizedBox(
                height: Plain.h(40),
                child: Center(
                  child: Container(
                    key: ValueKey('dr_band_${widget.title}'),
                    height: Plain.on ? Plain.strip : 36,
                    padding: const EdgeInsets.fromLTRB(8, 0, 16, 0),
                    decoration: Plain.on
                        ? const BoxDecoration(color: Plain.greenTint, border: Border(left: BorderSide(color: Plain.green, width: 3)))
                        : ShapeDecoration(
                      shape: shape,
                      gradient: OpLinear(colors: [opShade(c, Colors.white, .08), G.deep(c, .55), G.deep(c, .3)], stops: const [0, .7, 1]),
                      shadows: GfxScope.lite(context) ? null : [OpGlow(color: c.withValues(alpha: .3), blurRadius: 10, spreadRadius: -3)],
                    ),
                    child: Row(children: [
                      if (Plain.on) Icon(widget.icon, size: 18, color: Plain.green) else _GlossTile(widget.icon, c, size: 24),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(widget.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(Plain.on ? 14.5 : 15, w: FontWeight.w800, c: const Duo(0xFFFFFFFF, 0xFF14192E, 0xFF0F7036), h: 1.1)),
                      ),
                      AnimatedRotation(
                        turns: open ? 0 : -.25,
                        duration: const Duration(milliseconds: 200),
                        child: DropArrow(icon: Icons.expand_more_rounded, color: const Duo(0xFFFFFFFF, 0xFF14192E, 0xFF1457B8), size: 22),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
        ClipRect(
          child: AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: open
                ? Padding(
                    key: ValueKey('dr_body_${widget.id}'),
                    padding: const EdgeInsets.only(left: 6, bottom: 2),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: _twoUp(widget.children)),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ),
      ]),
    );
  }
}

/// हिस्से के अंदर का उप-समूह (सीखने वाले खेल / मज़ेदार खेल / दोस्तों के साथ) — ख़ुद भी खुलता-बंद होता है
class _SubGroup extends StatefulWidget {
  const _SubGroup({super.key, required this.id, required this.title, required this.color, required this.children});
  final String id, title;
  final Color color;
  final List<Widget> children;
  @override
  State<_SubGroup> createState() => _SubGroupState();
}

class _SubGroupState extends State<_SubGroup> {
  bool get open => AppDrawer.isOpen(widget.id);
  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    AppDrawer.sections.addListener(_changed);
  }

  @override
  void dispose() {
    AppDrawer.sections.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey('dr_subsec_${widget.id}'),
              onTap: () => AppDrawer.setOpen(widget.id, !open),
              child: SizedBox(
                height: Plain.h(38),
                child: Row(children: [
                  AnimatedRotation(
                    turns: open ? 0 : -.25,
                    duration: const Duration(milliseconds: 200),
                    child: DropArrow(icon: Icons.expand_more_rounded, color: widget.color, size: 20),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(widget.title.toUpperCase(),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13, w: FontWeight.w800, c: Plain.title(G.lift(widget.color, .35)), h: 1.1)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Container(height: 1, color: widget.color.withValues(alpha: .35))),
                ]),
              ),
            ),
          ),
          ClipRect(
            child: AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: open
                  ? Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: _twoUp(widget.children)),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ),
        ]),
      );
}

/// सीधी पट्टी (AI टीचर, वीडियो): छूते ही खुलती है — ▸
class _Strip extends StatelessWidget {
  const _Strip({super.key, required this.icon, required this.title, required this.colors, required this.onTap, this.tag});
  final IconData icon;
  final String title;
  final List<Color> colors;
  final VoidCallback onTap;

  /// दाएँ छोटा बिल्ला (जैसे लाल "● REC")
  final String? tag;
  @override
  Widget build(BuildContext context) {
    const shape = SlantBorder(slant: 10, both: false);
    return Padding(
      padding: EdgeInsets.zero,
      child: Semantics(
        button: true,
        label: title,
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: Plain.h(40),
              child: Center(
                child: Container(
                  height: Plain.h(36),
                  padding: const EdgeInsets.fromLTRB(8, 0, 14, 0),
                  decoration: ShapeDecoration(
                    shape: shape,
                    gradient: OpLinear(colors: [colors.first, G.deep(colors.last, .6)]),
                    shadows: GfxScope.lite(context) ? null : [OpGlow(color: colors.last.withValues(alpha: .4), blurRadius: 12, spreadRadius: -3)],
                  ),
                  child: Row(children: [
                    _GlossTile(icon, colors.last, size: 24),
                    const SizedBox(width: 9),
                    Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, w: FontWeight.w800, c: C.hi, h: 1.1))),
                    if (tag != null)
                      Container(
                        margin: const EdgeInsets.only(left: 4, right: 2),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: const Duo(0xFFFFFFFF, 0xFFFFE3DD, 0xFFFDEBEA), borderRadius: opRadius(4)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(width: 7, height: 7, decoration: const BoxDecoration(color: G.danger2, shape: BoxShape.circle /* oval-ok: REC-बिंदु */)),
                          const SizedBox(width: 3),
                          Text(tag!, style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 10.5, color: G.danger2, height: 1)),
                        ]),
                      ),
                    Icon(Icons.chevron_right_rounded, color: C.hi, size: 22),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// पैनल के बाहरी (दाएँ) किनारे और कोनों पर धीमे धड़कती सुनहरी/नियॉन चमक; lite में स्थिर
class _GlowEdge extends StatefulWidget {
  const _GlowEdge({required this.child});
  final Widget child;
  @override
  State<_GlowEdge> createState() => _GlowEdgeState();
}

class _GlowEdgeState extends State<_GlowEdge> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (GfxScope.still(context)) {
      _a.stop();
      _a.value = .6;
    } else if (!_a.isAnimating) {
      _a.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Plain.on
      ? DecoratedBox(
          key: const ValueKey('drawer_glow'),
          position: DecorationPosition.foreground,
          decoration: const BoxDecoration(border: Border(right: BorderSide(color: Plain.line))),
          child: widget.child,
        )
      : CustomPaint(key: const ValueKey('drawer_glow'), foregroundPainter: _EdgePainter(_a), child: widget.child);
}

class _EdgePainter extends CustomPainter {
  _EdgePainter(this.t) : super(repaint: t);
  final Animation<double> t;
  @override
  void paint(Canvas canvas, Size s) {
    const r = 18.0;
    final p = Path()
      ..moveTo(s.width - r - 30, 0.75)
      ..lineTo(s.width - r, 0.75)
      ..arcToPoint(Offset(s.width - .75, r), radius: const Radius.circular(r))
      ..lineTo(s.width - .75, s.height - r)
      ..arcToPoint(Offset(s.width - r, s.height - .75), radius: const Radius.circular(r))
      ..lineTo(s.width - r - 30, s.height - .75);
    final k = .45 + .55 * t.value;
    if (!Plain.on) canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = C.gold.withValues(alpha: .22 * k)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..shader = OpLinear(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            C.goldLight.withValues(alpha: .9 * k),
            const Duo(0xFF22D3EE, 0xFF096876, 0xFF1457B8).withValues(alpha: .55 * k),
            C.gold.withValues(alpha: .9 * k),
          ],
        ).createShader(Offset.zero & s),
    );
  }

  @override
  bool shouldRepaint(_EdgePainter o) => false;
}


/// ऊपर का कार्ड: षट्कोण-फ़्रेम में फ़ोटो/अवतार (नीचे LV), चमकता नाम, सुनहरा ID-टैग, लेवल + सिक्के, परीक्षा-बिल्ला
class _DrawerHeader extends StatelessWidget {
  const _DrawerHeader({
    required this.data,
    required this.onProfile,
    required this.onClose,
    required this.closeTip,
    required this.examBadge,
    required this.makeUsername,
    required this.onMakeUsername,
  });
  final PlayerBadgeData data;
  final String closeTip;
  final VoidCallback onProfile, onClose, onMakeUsername;
  final Widget examBadge;
  final String makeUsername;
  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('drawer_header'),
      decoration: const ShapeDecoration(
        shape: ChamferShape(cut: 14, side: BorderSide(color: G.gold2, width: 1.4)),
        gradient: OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Duo(0xFF1C2244, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF0E1226, 0xFFFFFDF6, 0xFFFFFFFF), Duo(0xFF231A06, 0xFFFAF2E1, 0xFFFFFFFF)]),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 2, 1),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: InkWell(
                key: const ValueKey('drawer_profile_head'),
                borderRadius: opRadius(12),
                onTap: onProfile,
                // साझा PlayerBadge (large) — हर जगह यही बैज (निदेशक, दूसरा फ़ीडबैक भाग 2: "स्थायी नियम" 7)
                child: PlayerBadge(
                  data: data,
                  size: PlayerBadgeSize.large,
                  nameKey: const ValueKey('drawer_name'),
                  idKey: const ValueKey('drawer_id'),
                  levelKey: const ValueKey('drawer_lv'),
                  idFallback: _MakeUsernameBtn(label: makeUsername, onTap: onMakeUsername),
                ),
              ),
            ),
            // बंद करें (🔊 नीचे; मेनू पहली बार खुलने पर एक बार अपने-आप बोलता है)
            IconButton(tooltip: closeTip, onPressed: onClose, icon: const Icon(Icons.close_rounded, color: C.muted)),
          ]),
          // 25 दिसं: 🔊 परीक्षा की ही पंक्ति में (पहले ✕ के नीचे — बिल्ले के नीचे ख़ाली जगह बनती थी)
          Row(children: [
            Expanded(child: Align(alignment: Alignment.centerLeft, child: examBadge)),
            // डार्क/लाइट एक टैप में
            Builder(builder: (c) {
              final st = AppScope.of(c);
              return IconButton(
                  key: const ValueKey('dr_look'),
                  tooltip: st.s.t(Duo.light ? 'look_to_dark' : 'look_to_light'),
                  visualDensity: VisualDensity.compact,
                  constraints: BoxConstraints(minWidth: 40, minHeight: Plain.h(40)),
                  padding: EdgeInsets.zero,
                  onPressed: () => st.setLook(Duo.light ? 'dark' : st.lightLook),
                  icon: Icon(Duo.light ? Icons.dark_mode_rounded : Icons.light_mode_rounded, color: G.gold1));
            }),
            const VoiceReplayButton('menu', intro: true, size: 32),
          ]),
        ]),
      ),
    );
  }
}

/// "यूज़र नेम बनाएँ" — छोटा तिरछा नीला बटन (दिखने में 26dp, छूने की जगह 40dp)
class _MakeUsernameBtn extends StatelessWidget {
  const _MakeUsernameBtn({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: OpGesture(
          key: const ValueKey('drawer_make_username'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            height: 34,
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1,
              child: Container(
                height: 26,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: const ShapeDecoration(shape: SlantBorder(slant: 5), color: Duo(0xFF1D4ED8, 0xFF1D4ED8, 0xFF1457B8)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.alternate_email_rounded, size: 15, color: Colors.white),
                  const SizedBox(width: 4),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label, maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12.5, color: Colors.white, height: 1.1)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// आख़िरी item: "ALFA Academy के बारे में" — सुनहरी किनार वाला कार्ड (स्थिर; गति-बजट नाम + किनारे पर ख़र्च)
class _AlfaCard extends StatelessWidget {
  const _AlfaCard({required this.title, required this.sub, required this.onTap});
  final String title, sub;
  final VoidCallback onTap;
  static const shape = ChamferBorder(cut: 14, gradient: OpLinear(colors: [Duo(0xFFFFE6A3, 0xFFFFE6A3, 0xFF1457B8), Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8), Duo(0xFFD99A1E, 0xFFD99A1E, 0xFF1457B8)]), width: 1.6);
  @override
  Widget build(BuildContext context) {
    // "ALFA" सुनहरी ढाल में, बाक़ी सफ़ेद
    final i = title.indexOf('ALFA');
    final pre = i < 0 ? '' : title.substring(0, i);
    final post = i < 0 ? title : title.substring(i + 4);
    return Material(
      key: const ValueKey('dr_about'),
      color: Colors.transparent,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: const BoxDecoration(
            gradient: OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Duo(0xFF2A2210, 0xFFF5F0E5, 0xFFF3F6FA), Duo(0xFF121826, 0xFFFFFDF6, 0xFFFFFFFF), Duo(0xFF2A2210, 0xFFF5F0E5, 0xFFF3F6FA)]),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
            child: Row(children: [
              const _GlossTile(Icons.school_rounded, G.gold2, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text.rich(
                    TextSpan(children: [
                      if (pre.isNotEmpty) TextSpan(text: pre),
                      if (i >= 0)
                        WidgetSpan(
                          alignment: PlaceholderAlignment.baseline,
                          baseline: TextBaseline.alphabetic,
                          child: ShaderMask(
                            blendMode: BlendMode.srcIn,
                            shaderCallback: (r) => const OpLinear(colors: [Duo(0xFFFFE6A3, 0xFF5E3C00, 0xFF1457B8), Duo(0xFFF5C451, 0xFF7F5200, 0xFF1457B8), Duo(0xFFD99A1E, 0xFF9A5C00, 0xFF1457B8)]).createShader(r),
                            child: Text('ALFA', style: ts(16, w: FontWeight.w800, c: C.hi, h: 1.2)),
                          ),
                        ),
                      TextSpan(text: post),
                    ]),
                    maxLines: 2,
                    style: ts(15, w: FontWeight.w800, h: 1.2),
                  ),
                  Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12, c: C.muted, h: 1.25)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: C.gold),
            ]),
          ),
        ),
      ),
    );
  }
}
