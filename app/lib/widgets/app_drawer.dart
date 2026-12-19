// काँच जैसा साइड मेनू (REPORT §8, निदेशक का फ़ैसला; गेम-रूप चरण A — मॉकअप ⑧)। ☰ से खुलता है; back या बाहर छूने पर बंद — ऐप नहीं।
// blur 14 + 80% पारदर्शी गहरा पैनल + सुनहरी बारीक किनार; "हल्के इफ़ेक्ट" में blur नहीं, ठोस 96% पैनल।
import 'package:material_ui/material_ui.dart';

import '../master/master_screens.dart';
import '../cloud/live_service.dart';
import '../screens/challenges.dart';
import 'coach_marks.dart';
import 'voice_button.dart';


import '../engine/schedule.dart';
import '../core/flavor.dart';
import '../integrations.dart';
import '../screens/about.dart';
import '../screens/ai_teacher.dart';
import '../screens/shell.dart' show HomeShellState;
import 'gfx/game.dart';
import 'photo_avatar.dart' show MyPhotoOr;
import '../screens/arcade.dart';
import '../screens/coins_hub.dart';
import '../screens/current_affairs.dart';
import '../screens/eligibility.dart';
import '../screens/essentials.dart';
import '../screens/job_info.dart';
import '../screens/syllabus.dart';
import '../screens/coinloot.dart' show openCoinLoot;
import '../screens/home.dart' show pickExam, telegramUrl;
import '../screens/jobs.dart';
import '../screens/onboarding.dart' show ProfileEditScreen;
import '../screens/papers.dart';
import '../screens/qfilter_sheet.dart';
import '../screens/settings.dart';
import '../screens/study.dart' show showPyqPicker;
import 'topic_picker.dart' show openStudyKind;
import 'common.dart';
import 'sensitive.dart';
import '../core/record_prefs.dart' show alfaLine;
import '../screens/record_flow.dart' show startAppRecording;

import 'package:oprep_avatar/oprep_avatar.dart' show kLevelTable;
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

    final lv = kLevelTable[st.coins.levelIndex.clamp(0, kLevelTable.length - 1)];
    void study(int kind, {String? title}) => run((c) => openStudyKind(c, kind, pageTitle: title));
    // पढ़ाई का सामान — OP Essential Kit सबसे ऊपर, सुनहरा
    final material = <Widget>[
      _Item(Icons.inventory_2_rounded, G.gold2, s.t('ess_title'),
          key: const ValueKey('dr_ess'), sub: s.t('c8_dr_ess_s'), gold: true, onTap: () => run((c) => openEssentials(c))),
      _Item(Icons.menu_book_rounded, G.notes, s.t('t7_dr_notes'), key: const ValueKey('dr_notes'), onTap: () => study(0)),
      _Item(Icons.bolt_rounded, G.oneLiner, s.t('t7_dr_ol'), key: const ValueKey('dr_ol'), onTap: () => study(1)),
      _Item(Icons.task_alt_rounded, G.mcq, s.t('t7_dr_mcq'), key: const ValueKey('dr_mcq'), onTap: () => study(2, title: s.t('t7_dr_mcq'))),
      _Item(Icons.account_tree_rounded, G.gold2, s.t('mb_entry_title'), key: const ValueKey('dr_master'), onTap: () => go(const MasterHomeScreen())),
      _Item(Icons.newspaper_rounded, G.ca, s.t('dr_ca_all'),
          key: const ValueKey('dr_ca'), badge: st.feeds.ca != null ? s.t('dr_new') : null, onTap: () => go(const CurrentAffairsScreen())),
    ];
    final tests = <Widget>[
      if (avail) ...[
        _Item(Icons.description_rounded, G.pyq, s.t('dr_papers'),
            key: const ValueKey('dr_papers'), badge: missed > 0 ? '$missed' : null, onTap: () => go(PapersScreen(exam: exam))),
        _Item(Icons.history_edu_rounded, G.pyq, s.t('pyq_practice'), key: const ValueKey('dr_pyq'), onTap: () => run((c) => showPyqPicker(c, exam))),
      ],
    ];
    final jobs = <Widget>[
      // सूचना → पूरी जानकारी → योग्यता जाँच → फ़िज़िकल टेस्ट → सिलेबस
      _Item(Icons.work_rounded, G.orange, s.t('c8_dr_jobs'), key: const ValueKey('dr_jobs'), badge: openJobs > 0 ? '$openJobs' : null, onTap: () => go(const JobsScreen())),
      _Item(Icons.fact_check_rounded, G.green, s.t('c8_dr_jobinfo'), key: const ValueKey('dr_jobinfo'), onTap: () => go(const JobInfoScreen())),
      _Item(Icons.verified_rounded, G.orange, s.t('c8_dr_elig'), key: const ValueKey('dr_elig'), onTap: () => go(const EligibilityScreen())),
      if (Integrations.petExams.contains(exam))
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
          _Item(Icons.water_drop_rounded, G.blue, en ? 'Question Rain' : s.t('dr2_gs_mcq'),
              key: const ValueKey('dr_game_mcq'), meaning: en ? s.t('dr2_gs_mcq') : null, onTap: () => study(2, title: en ? 'Question Rain' : s.t('dr2_gs_mcq'))),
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
              badge: st.cloud.signedIn && LiveService.of(st.cloud).badge > 0 ? '${LiveService.of(st.cloud).badge}' : null,
              onTap: () => go(const PlayFriendsScreen())),
          _Item(Icons.flash_on_rounded, G.gold2, s.t('coinloot_t'), key: const ValueKey('dr_loot'), onTap: () => run((c) => openCoinLoot(c))),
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
          key: const ValueKey('dr_privacy'), onTap: () => run((c) => infoSheet(c, s.t('privacy_t'), s.t('privacy_trial'), links: legalLinks(s)))),
    ];
    final help = <Widget>[
      _Item(Icons.support_agent_rounded, G.cyan, s.t('dr_help'), key: const ValueKey('dr_help'), onTap: () => run((c) => openLink(c, telegramUrl))),
      _Item(Icons.tour_rounded, G.cyan, s.t('tour_again'), key: const ValueKey('dr_tour'), onTap: () => run((c) => restartTour(c))),
    ];
    return _GlowEdge(
      child: ClipRRect(
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(18)),
        child: Glass(
          blur: true,
          chamfer: true,
          cut: 0,
          accent: C.goldDeep,
          fill: const Color(0xFF0D1120),
          padding: EdgeInsets.zero,
          child: SafeArea(
            child: ListView(
              key: const ValueKey('drawer_list'),
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 20),
              children: [
                _DrawerHeader(
                  level: lv.color,
                  levelNo: st.coins.levelIndex + 1,
                  avatar: MyPhotoOr(size: 64, fallback: Integrations.avatar(level: st.coins.levelIndex, size: 64, equipped: st.coins.equippedSet, animate: false)),
                  name: st.profile.name.isEmpty ? 'OPrep' : st.profile.name,
                  id: st.cloud.signedIn && st.cloud.username != null ? '${s.t('dr2_id')} · @${st.cloud.username}' : null,
                  levelName: st.coins.levelNameIn(st.lang),
                  coins: compactCoins(st.coins.balance, st.lang),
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
                          hint: s.t('exam_change_hint'),
                          onTap: () => run((c) => pickExam(c)),
                        ),
                ),
                const SizedBox(height: 4),
                // निदेशक (19 दिसं): "ग़लतियाँ और सुधार" हमारा सबसे तगड़ा फ़ीचर — साइड पैनल में सबसे ऊपर, अलग से
                if (avail)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 2, 6, 6),
                    child: GameStrip(
                      key: const ValueKey('dr_mistakes'),
                      color: G.red,
                      height: 52,
                      title: s.t('dr_mistakes_top'),
                      sub: mistakes > 0 ? s.f('dr_mistakes_left', {'n': mistakes}) : s.t('mk_empty_t'),
                      lead: const Icon(Icons.gps_fixed_rounded, color: G.red, size: 22),
                      trailing: StripGo(color: G.red, label: mistakes > 0 ? s.t('dr_mistakes_go') : null),
                      onTap: () => run((c) => startMistakes(c, exam)),
                    ),
                  ),
                _Section(id: 'material', icon: Icons.auto_stories_rounded, title: s.t('dr_g_material'), color: G.green, children: material),
                if (tests.isNotEmpty) _Section(id: 'tests', icon: Icons.edit_note_rounded, title: s.t('dr_g_tests'), color: G.blue, children: tests),
                _Section(id: 'jobs', icon: Icons.work_rounded, title: s.t('dr_g_jobs'), color: G.orange, children: jobs),
                _Section(id: 'games', icon: Icons.sports_esports_rounded, title: s.t('dr2_g_games'), color: G.violet, children: games),
                // AI टीचर — सीधी पट्टी (अभी "जल्द आ रहा है" पन्ना)
                _Strip(
                  key: const ValueKey('dr_ai_teacher'),
                  icon: Icons.school_rounded,
                  title: s.t('dr2_ai'),
                  colors: const [G.special1, G.special2],
                  onTap: () => go(const AiTeacherScreen()),
                ),
                _Section(id: 'coins', icon: Icons.toll_rounded, title: s.t('dr2_g_coins'), color: G.amber, children: coins),
                // ऐप-वीडियो — अलग चमकीली लाल पट्टी (निदेशक: रिकॉर्डिंग को उभारें)
                _Strip(
                  key: const ValueKey('dr_video'),
                  icon: Icons.videocam_rounded,
                  title: s.t('dr_video'),
                  colors: const [G.danger2, G.danger1],
                  tag: s.t('dr2_rec'),
                  onTap: () => run((c) => startAppRecording(navigatorKey.currentContext ?? c)),
                ),
                _Section(id: 'app', icon: Icons.tune_rounded, title: s.t('dr2_g_app'), color: const Color(0xFF64748B), children: app),
                _Section(id: 'help', icon: Icons.support_agent_rounded, title: s.t('dr_g_help'), color: G.cyan, children: help),
                const SizedBox(height: 12),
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

/// चमकदार ढाल वाला छोटा आइकन-टाइल (सादे आइकन की जगह)
class _GlossTile extends StatelessWidget {
  const _GlossTile(this.icon, this.color, {this.size = 26});
  final IconData icon;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * .28),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(color, Colors.white, .35)!, color, Color.lerp(color, Colors.black, .35)!],
            stops: const [0, .5, 1],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: .25), width: .8),
          boxShadow: [BoxShadow(color: color.withValues(alpha: .35), blurRadius: 6, spreadRadius: -1)],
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
                borderRadius: BorderRadius.circular(size * .22),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: .45), Colors.white.withValues(alpha: 0)]),
              ),
            ),
          ),
          Center(child: Icon(icon, size: size * .6, color: Colors.white, shadows: const [Shadow(color: Color(0x66000000), blurRadius: 2, offset: Offset(0, 1))])),
        ]),
      );
}

/// खंड के अंदर की पतली पंक्ति: रंगीन बायाँ किनारा + चमकदार आइकन + नाम (+ छोटा अर्थ/दूसरी पंक्ति) + गिनती
class _Item extends StatelessWidget {
  const _Item(this.icon, this.color, this.title, {super.key, required this.onTap, this.badge, this.sub, this.meaning, this.gold = false});
  final IconData icon;
  final Color color;
  final String title;
  final String? badge;

  /// सुनहरी पंक्ति (OP Essential Kit — "शुरुआती छात्र सबसे पहले इसे करें")
  final bool gold;

  /// छोटी दूसरी पंक्ति
  final String? sub;

  /// नाम के साथ उसी पंक्ति में " — अर्थ" (खेलों के नाम: "Math Gym — गणित जिम")
  final String? meaning;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final edge = gold ? G.gold2 : color;
    final titleStyle = ts(14.5, w: FontWeight.w700, h: 1.15, c: gold ? G.gold1 : C.text);
    final Widget name = meaning == null
        ? Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle)
        : Text.rich(
            TextSpan(children: [
              TextSpan(text: title, style: titleStyle.copyWith(fontWeight: FontWeight.w800)),
              TextSpan(text: ' — $meaning', style: ts(13, w: FontWeight.w600, c: G.muted, h: 1.15)),
            ]),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          );
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            // दिखने में पतली (~36 dp), छूने का क्षेत्र 44 dp
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              child: Container(
                constraints: const BoxConstraints(minHeight: 36),
                padding: const EdgeInsets.fromLTRB(8, 4, 6, 4),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: gold ? const [Color(0xFF3A2B0B), Color(0xFF1E170A)] : [G.deep(color, .16), const Color(0xFF111628)],
                  ),
                  border: Border(left: BorderSide(color: edge, width: 3)),
                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(8)),
                ),
                child: Row(children: [
                  _GlossTile(icon, edge),
                  const SizedBox(width: 10),
                  Expanded(
                    child: sub == null
                        ? name
                        : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            name,
                            Text(sub!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ts(12, c: gold ? G.gold2 : G.muted, w: gold ? FontWeight.w700 : FontWeight.w600, h: 1.2)),
                          ]),
                  ),
                  if (badge != null)
                    Container(
                      constraints: const BoxConstraints(minWidth: 22),
                      height: 20,
                      margin: const EdgeInsets.only(left: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: G.red, borderRadius: BorderRadius.circular(999)),
                      child: Text(badge!, style: ts(11, w: FontWeight.w800, c: Colors.white, h: 1.1)),
                    ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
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
      padding: const EdgeInsets.only(top: 6),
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
                height: 44,
                child: Center(
                  child: Container(
                    key: ValueKey('dr_band_${widget.title}'),
                    height: 40,
                    padding: const EdgeInsets.fromLTRB(8, 0, 16, 0),
                    decoration: ShapeDecoration(
                      shape: shape,
                      gradient: LinearGradient(colors: [Color.lerp(c, Colors.white, .08)!, G.deep(c, .55), G.deep(c, .3)], stops: const [0, .7, 1]),
                      shadows: GfxScope.lite(context) ? null : [BoxShadow(color: c.withValues(alpha: .3), blurRadius: 10, spreadRadius: -3)],
                    ),
                    child: Row(children: [
                      _GlossTile(widget.icon, c, size: 26),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(widget.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, w: FontWeight.w800, c: Colors.white, h: 1.1)),
                      ),
                      AnimatedRotation(
                        turns: open ? 0 : -.25,
                        duration: const Duration(milliseconds: 200),
                        child: const Icon(Icons.expand_more_rounded, color: Colors.white, size: 22),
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
                    padding: const EdgeInsets.only(left: 10, bottom: 2),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: widget.children),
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
        padding: const EdgeInsets.only(top: 3),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey('dr_subsec_${widget.id}'),
              onTap: () => AppDrawer.setOpen(widget.id, !open),
              child: SizedBox(
                height: 40,
                child: Row(children: [
                  AnimatedRotation(
                    turns: open ? 0 : -.25,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(Icons.expand_more_rounded, color: widget.color, size: 20),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(widget.title.toUpperCase(),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13, w: FontWeight.w800, c: Color.lerp(widget.color, Colors.white, .35)!, h: 1.1)),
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
                      padding: const EdgeInsets.only(left: 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: widget.children),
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
      padding: const EdgeInsets.only(top: 6),
      child: Semantics(
        button: true,
        label: title,
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 44,
              child: Center(
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.fromLTRB(8, 0, 14, 0),
                  decoration: ShapeDecoration(
                    shape: shape,
                    gradient: LinearGradient(colors: [colors.first, G.deep(colors.last, .6)]),
                    shadows: GfxScope.lite(context) ? null : [BoxShadow(color: colors.last.withValues(alpha: .4), blurRadius: 12, spreadRadius: -3)],
                  ),
                  child: Row(children: [
                    _GlossTile(icon, colors.last, size: 26),
                    const SizedBox(width: 9),
                    Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, w: FontWeight.w800, c: Colors.white, h: 1.1))),
                    if (tag != null)
                      Container(
                        margin: const EdgeInsets.only(left: 4, right: 2),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(width: 7, height: 7, decoration: const BoxDecoration(color: G.danger2, shape: BoxShape.circle)),
                          const SizedBox(width: 3),
                          Text(tag!, style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 10.5, color: G.danger2, height: 1)),
                        ]),
                      ),
                    const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 22),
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
  Widget build(BuildContext context) => CustomPaint(key: const ValueKey('drawer_glow'), foregroundPainter: _EdgePainter(_a), child: widget.child);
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
    canvas.drawPath(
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
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            C.goldLight.withValues(alpha: .9 * k),
            const Color(0xFF22D3EE).withValues(alpha: .55 * k),
            C.gold.withValues(alpha: .9 * k),
          ],
        ).createShader(Offset.zero & s),
    );
  }

  @override
  bool shouldRepaint(_EdgePainter o) => false;
}


/// षट्कोण में काटने वाला clipper (फ़ोटो/अवतार)
class _HexClip extends CustomClipper<Path> {
  const _HexClip();
  @override
  Path getClip(Size size) => hexPath(size);
  @override
  bool shouldReclip(_HexClip o) => false;
}

/// ऊपर का कार्ड: षट्कोण-फ़्रेम में फ़ोटो/अवतार (नीचे LV), चमकता नाम, सुनहरा ID-टैग, लेवल + सिक्के, परीक्षा-बिल्ला
class _DrawerHeader extends StatelessWidget {
  const _DrawerHeader({
    required this.level,
    required this.levelNo,
    required this.avatar,
    required this.name,
    required this.id,
    required this.levelName,
    required this.coins,
    required this.onProfile,
    required this.onClose,
    required this.closeTip,
    required this.examBadge,
  });
  final Color level;
  final int levelNo;
  final Widget avatar;
  final String name, levelName, coins, closeTip;
  final String? id;
  final VoidCallback onProfile, onClose;
  final Widget examBadge;
  @override
  Widget build(BuildContext context) {
    final lite = GfxScope.lite(context);
    return Container(
      key: const ValueKey('drawer_header'),
      decoration: const ShapeDecoration(
        shape: ChamferShape(cut: 14, side: BorderSide(color: G.gold2, width: 1.4)),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1C2244), Color(0xFF0E1226), Color(0xFF231A06)]),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 2, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: InkWell(
                key: const ValueKey('drawer_profile_head'),
                borderRadius: BorderRadius.circular(12),
                onTap: onProfile,
                child: Row(children: [
                  // षट्कोण-फ़्रेम: सुनहरा षट्कोण, अंदर फ़ोटो, नीचे "LV n"
                  SizedBox(
                    width: 64,
                    height: 74,
                    child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
                      Container(
                        width: 62,
                        height: 67,
                        decoration: ShapeDecoration(
                          shape: const _HexShape(),
                          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: G.goldGrad),
                          shadows: lite ? null : [BoxShadow(color: level.withValues(alpha: .6), blurRadius: 12)],
                        ),
                        padding: const EdgeInsets.all(3),
                        child: ClipPath(clipper: const _HexClip(), child: ColoredBox(color: G.s1, child: FittedBox(fit: BoxFit.cover, child: avatar))),
                      ),
                      Positioned(bottom: 0, child: GoldTag('LV $levelNo', key: const ValueKey('drawer_lv'), size: 10.5)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Sensitive(child: GoldHeading(name, key: const ValueKey('drawer_name'), size: 18, bracket: false, padding: EdgeInsets.zero)),
                      if (id != null) ...[
                        const SizedBox(height: 3),
                        Sensitive(child: GoldTag(id!, key: const ValueKey('drawer_id'), size: 10.5)),
                      ],
                      const SizedBox(height: 4),
                      Row(children: [
                        Flexible(child: MetalBadge(levelName, metal: Metal.gold, small: true)),
                        const SizedBox(width: 6),
                        const GoldCoin(size: 15),
                        const SizedBox(width: 3),
                        Text(coins, style: numStyle(13.5, color: G.gold1)),
                      ]),
                    ]),
                  ),
                ]),
              ),
            ),
            // बंद करें · नीचे 🔊 (मेनू पहली बार खुलने पर एक बार अपने-आप बोलता है)
            Column(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: closeTip, onPressed: onClose, icon: const Icon(Icons.close_rounded, color: C.muted)),
              const VoiceReplayButton('menu', intro: true, size: 32),
            ]),
          ]),
          const SizedBox(height: 4),
          Align(alignment: Alignment.centerLeft, child: examBadge),
        ]),
      ),
    );
  }
}

/// षट्कोण आकार (सुनहरा फ़्रेम)
class _HexShape extends ShapeBorder {
  const _HexShape();
  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => hexPath(rect.size).shift(rect.topLeft);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}
  @override
  ShapeBorder scale(double t) => this;
}

/// आख़िरी item: "ALFA Academy के बारे में" — सुनहरी किनार वाला कार्ड (स्थिर; गति-बजट नाम + किनारे पर ख़र्च)
class _AlfaCard extends StatelessWidget {
  const _AlfaCard({required this.title, required this.sub, required this.onTap});
  final String title, sub;
  final VoidCallback onTap;
  static const shape = ChamferBorder(cut: 14, gradient: LinearGradient(colors: [C.goldLight, C.gold, C.goldDeep]), width: 1.6);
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
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A2210), Color(0xFF121826), Color(0xFF2A2210)]),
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
                            shaderCallback: (r) => const LinearGradient(colors: [C.goldLight, C.gold, C.goldDeep]).createShader(r),
                            child: Text('ALFA', style: ts(16, w: FontWeight.w800, c: Colors.white, h: 1.2)),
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
