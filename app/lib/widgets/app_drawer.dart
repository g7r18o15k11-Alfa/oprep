// काँच जैसा साइड मेनू (REPORT §8, निदेशक का फ़ैसला)। ☰ से खुलता है; back या बाहर छूने पर बंद — ऐप नहीं।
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

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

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
    void go(Widget w) {
      Navigator.pop(context);
      Navigator.push(context, page(w));
    }

    void run(void Function() f) {
      Navigator.pop(context);
      f();
    }

    final lv = kLevelTable[st.coins.levelIndex.clamp(0, kLevelTable.length - 1)];
    // v0.3.6 (निदेशक, ux_simplify/PLAN.md §6): "आज" से हटी चीज़ें यहाँ — 6 खंड, हर खंड अपने डिब्बे में।
    // मेनू से हटे (दोहराव): रोज़ की क्विज़ ("आज" का काम) · शब्द/गणित-बारिश, फ़ास्ट-फ़ायर (आर्केड की ऊपर वाली पट्टी) ·
    // भाषा (हर टैब का हिं/EN + सेटिंग) · खाता (सेटिंग + साथी)।
    // v0.3.7 (निदेशक): पढ़ने के तीन तरीक़े सीधे यहाँ से — पढ़ाई टैब खुलता है और चुने टॉपिक पर वही तरीक़ा
    void study(int kind) => run(() => openStudyKind(context, kind));
    // v0.3.8 (निदेशक): OP Essential Kit सबसे ऊपर, सुनहरा, "शुरुआती छात्र सबसे पहले इसे करें"; परीक्षा की जानकारी → नौकरी खंड
    final material = <Widget>[
      _Item(Icons.inventory_2_rounded, C.gold, s.t('ess_title'),
          key: const ValueKey('dr_ess'), sub: s.t('c8_dr_ess_s'), gold: true, onTap: () => run(() => openEssentials(context))),
      _Item(Icons.menu_book_rounded, C.notes, s.t('t7_dr_notes'), key: const ValueKey('dr_notes'), sub: s.t('t7_dr_notes_s'), onTap: () => study(0)),
      _Item(Icons.bolt_rounded, C.ol, s.t('t7_dr_ol'), key: const ValueKey('dr_ol'), sub: s.t('t7_dr_ol_s'), onTap: () => study(1)),
      _Item(Icons.task_alt_rounded, C.mcq, s.t('t7_dr_mcq'), key: const ValueKey('dr_mcq'), sub: s.t('t7_dr_mcq_s'), onTap: () => study(2)),
      _Item(Icons.account_tree_rounded, C.gold, st.s.t('mb_entry_title'),
          key: const ValueKey('dr_master'), sub: st.s.t('mb_entry_sub'), onTap: () => go(const MasterHomeScreen())),
      _Item(Icons.newspaper_rounded, C.ca, s.t('dr_ca_all'),
          key: const ValueKey('dr_ca'), badge: st.feeds.ca != null ? s.t('dr_new') : null, onTap: () => go(const CurrentAffairsScreen())),
    ];
    final tests = <Widget>[
      if (avail) ...[
        _Item(
          Icons.description_rounded,
          C.mock,
          s.t('dr_papers'),
          key: const ValueKey('dr_papers'),
          badge: missed > 0 ? '$missed' : null,
          onTap: () => go(PapersScreen(exam: exam)),
        ),
        _Item(Icons.history_edu_rounded, C.mock, s.t('pyq_practice'), onTap: () => run(() => showPyqPicker(context, exam))),
        _Item(
          Icons.replay_rounded,
          C.hard,
          s.t('mistake_diary'),
          badge: mistakes > 0 ? '$mistakes' : null,
          onTap: () => run(() => startMistakes(context, exam)),
        ),
      ],
    ];
    final jobs = <Widget>[
      // v0.3.8 (निदेशक): सूचना → पूरी जानकारी → योग्यता जाँच → फ़िज़िकल टेस्ट → सिलेबस
      _Item(Icons.work_rounded, C.jobs, s.t('c8_dr_jobs'), key: const ValueKey('dr_jobs'), badge: openJobs > 0 ? '$openJobs' : null, onTap: () => go(const JobsScreen())),
      _Item(Icons.fact_check_rounded, C.notes, s.t('c8_dr_jobinfo'),
          key: const ValueKey('dr_jobinfo'), sub: s.t('c8_dr_jobinfo_s'), onTap: () => go(const JobInfoScreen())),
      _Item(Icons.verified_rounded, C.jobs, s.t('c8_dr_elig'), key: const ValueKey('dr_elig'), onTap: () => go(const EligibilityScreen())),
      if (Integrations.petExams.contains(exam))
        _Item(
          Icons.directions_run_rounded,
          C.physical,
          s.t('c8_dr_pet'),
          key: const ValueKey('dr_physical'),
          onTap: () => go(Integrations.physicalScreen(context, exam: exam, lang: st.lang, gender: st.profile.gender)),
        ),
      _Item(Icons.list_alt_rounded, C.ol, s.t('c8_dr_syllabus'),
          key: const ValueKey('dr_syllabus'), sub: s.t('c8_dr_syllabus_s'), onTap: () => go(const SyllabusScreen())),
    ];
    // v0.3.8 (निदेशक): ऐप के सारे खेल अलग-अलग, छोटे रंगीन चिह्न + एक पंक्ति का परिचय; छूते ही वही खेल खुलता है।
    // बंद (locked) खेल openArcadeGame से OP आर्केड पर ले जाता है, जहाँ खोलने का तरीक़ा दिखता है।
    final ag = ArcadeStrings(st.lang);
    Widget game(String id, IconData icon, Color color) =>
        _Item(icon, color, ag.t('g.$id'), key: ValueKey('dr_game_$id'), sub: s.t('c8_gd_$id'), onTap: () => run(() => openArcadeGame(context, id)));
    final games = <Widget>[
      _Item(Icons.sports_esports_rounded, C.games, s.t('dr_arcade'), key: const ValueKey('dr_arcade'), sub: s.t('c8_dr_arcade_s'), onTap: () => go(const ArcadeScreen())),
      _SubStrip(s.t('c8_dr_g_learn'), key: const ValueKey('dr_sub_learn')),
      game(ArcadeGames.mathGym, Icons.fitness_center_rounded, C.mcq),
      game(ArcadeGames.mathRain, Icons.calculate_rounded, C.notes),
      game(ArcadeGames.wordRain, Icons.text_fields_rounded, C.ol),
      game(ArcadeGames.sentenceBuilder, Icons.short_text_rounded, C.ca),
      game(ArcadeGames.vocabBuilder, Icons.translate_rounded, C.kit),
      game(ArcadeGames.fastFire, Icons.bolt_rounded, C.mock),
      _Item(Icons.water_drop_rounded, C.jobs, s.t('lv_kind_mcq'), key: const ValueKey('dr_game_mcq'), sub: s.t('c8_gd_mcq'), onTap: () => study(2)),
      _SubStrip(s.t('c8_dr_g_fun'), key: const ValueKey('dr_sub_fun')),
      game(ArcadeGames.mathGrid, Icons.grid_on_rounded, C.physical),
      game(ArcadeGames.mathDash, Icons.directions_run_rounded, C.games),
      game(ArcadeGames.monsterBattle, Icons.shield_moon_rounded, C.hard),
      _SubStrip(s.t('c8_dr_g_friends'), key: const ValueKey('dr_sub_friends')),
      // v0.3.6 दोस्तों के साथ खेलें (challenge agent का अलग पन्ना)
      _Item(
        Icons.sports_kabaddi_rounded,
        C.mock,
        s.t('ch_title'),
        key: const ValueKey('dr_challenges'),
        sub: s.t('c8_gd_friends'),
        badge: st.cloud.signedIn && LiveService.of(st.cloud).badge > 0 ? '${LiveService.of(st.cloud).badge}' : null,
        onTap: () => go(const PlayFriendsScreen()),
      ),
      _Item(Icons.flash_on_rounded, C.gold, s.t('coinloot_t'), key: const ValueKey('dr_loot'), sub: s.t('c8_gd_loot'), onTap: () => run(() => openCoinLoot(context))),
      _SubStrip(s.t('c8_dr_g_coins'), key: const ValueKey('dr_sub_coins')),
      _Item(Icons.toll_rounded, C.gold, s.t('coin_hub_title'), key: const ValueKey('dr_hub'), sub: s.t('dr_hub_s'), onTap: () => run(() => openCoinHub(context))),
      _Item(Icons.shield_rounded, C.gold, s.t('dr_shop'), key: const ValueKey('dr_shop'), sub: s.t('c8_gd_shop'), onTap: () => go(const ShopRoute())),
    ];
    final app = <Widget>[
      _Item(Icons.badge_rounded, C.notes, s.t('dr_profile'), key: const ValueKey('dr_profile'), onTap: () => go(const ProfileEditScreen())),
      // सिपाही-ऐप: "अपनी परीक्षा बदलें" नहीं
      if (!Flavor.isConstable)
        _Item(
          Icons.shield_rounded,
          C.gold,
          s.t('dr_change_exam'),
          key: const ValueKey('dr_change_exam'),
          sub: st.examName(exam),
          onTap: () => run(() => pickExam(context)),
        ),
      _Item(Icons.settings_rounded, C.muted, s.t('dr_settings'), key: const ValueKey('dr_settings'), sub: s.t('dr_settings_s'), onTap: () => go(const SettingsScreen())),
      // v0.3.4 ऐप-वीडियो
      _Item(
        Icons.videocam_rounded,
        const Color(0xFFFF5A5A),
        s.t('dr_video'),
        key: const ValueKey('dr_video'),
        onTap: () => run(() => startAppRecording(navigatorKey.currentContext ?? context)),
      ),
      _Item(Icons.lock_rounded, C.muted, s.t('dr_privacy'),
          key: const ValueKey('dr_privacy'), onTap: () => run(() => infoSheet(context, s.t('privacy_t'), s.t('privacy_trial'), links: legalLinks(s)))),
    ];
    final help = <Widget>[
      _Item(Icons.support_agent_rounded, C.ol, s.t('dr_help'), onTap: () => run(() => openLink(context, telegramUrl))),
      // v0.3.3 पहली बार वाला मार्गदर्शन फिर से
      _Item(Icons.tour_rounded, C.ol, s.t('tour_again'), key: const ValueKey('dr_tour'), onTap: () => run(() => restartTour(context))),
    ];
    // v0.3.4 (J): हर item के नीचे पतली रेखा (icon के बाद से), section का आख़िरी item बिना रेखा — आगे सुनहरी पट्टी
    // v0.3.6: हर खंड अपने डिब्बे में (भराव + दिखने वाला किनारा)
    List<Widget> section(List<Widget> items) => items.isEmpty
        ? const []
        : [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
              decoration: BoxDecoration(color: C.boxFill.withValues(alpha: .85), borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < items.length; i++) ...[items[i], if (i < items.length - 1 && items[i] is _Item && items[i + 1] is _Item) const _ItemLine()],
              ]),
            ),
          ];
    return _GlowEdge(
      child: ClipRRect(
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(18)),
        child: Glass(
          blur: true,
          chamfer: true,
          cut: 0,
          accent: C.goldDeep,
          fill: const Color(0xFF121826),
          padding: EdgeInsets.zero,
          child: SafeArea(
            child: ListView(
              key: const ValueKey('drawer_list'),
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 20),
              children: [
                // ऊपर: aurora कार्ड — अवतार (level-रंग का चमकता घेरा), नाम (सुनहरी चमक), धातु-बिल्ला, सिक्के, परीक्षा-बिल्ला
                _DrawerHeader(
                  level: lv.color,
                  avatar: Integrations.avatar(level: st.coins.levelIndex, size: 54, equipped: st.coins.equippedSet, animate: false),
                  name: st.profile.name.isEmpty ? 'OPrep' : st.profile.name,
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
                          onTap: () => run(() => pickExam(context)),
                        ),
                ),
                _GoldBand(Icons.menu_book_rounded, s.t('dr_g_material'), offset: 0),
                ...section(material),
                if (tests.isNotEmpty) ...[
                  _GoldBand(Icons.description_rounded, s.t('dr_g_tests'), offset: .15),
                  ...section(tests),
                ],
                _GoldBand(Icons.work_rounded, s.t('dr_g_jobs'), offset: .3),
                ...section(jobs),
                _GoldBand(Icons.sports_esports_rounded, s.t('dr_g_games'), offset: .45),
                ...section(games),
                _GoldBand(Icons.tune_rounded, s.t('dr_g_app'), offset: .6),
                ...section(app),
                _GoldBand(Icons.support_agent_rounded, s.t('dr_g_help'), offset: .75),
                ...section(help),
                const SizedBox(height: 14),
                // सबसे आख़िर में: "ALFA Academy के बारे में" — premium कार्ड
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

class _Item extends StatelessWidget {
  const _Item(this.icon, this.color, this.title, {super.key, required this.onTap, this.badge, this.sub, this.gold = false});
  final IconData icon;
  final Color color;
  final String title;
  final String? badge;

  /// v0.3.8: सुनहरी पंक्ति (OP Essential Kit — "शुरुआती छात्र सबसे पहले इसे करें")
  final bool gold;

  /// छोटी दूसरी पंक्ति (जैसे "अंग्रेज़ी + हिंदी व्याकरण")
  final String? sub;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final row = _row(context);
    if (!gold) return row;
    // सुनहरा: गहरा सुनहरा भराव + सुनहरी किनार + हल्की चमक (lite में बिना चमक)
    return Container(
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3A2B0B), Color(0xFF241B09), Color(0xFF33270C)]),
        border: Border.all(color: Bx.edge(C.gold), width: 1.4),
        boxShadow: GfxScope.lite(context) ? null : [BoxShadow(color: C.gold.withValues(alpha: .22), blurRadius: 12, spreadRadius: -4)],
      ),
      child: Material(type: MaterialType.transparency, child: row),
    );
  }

  Widget _row(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Row(
          children: [
            HexIcon(icon, color: color, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: sub == null
                  ? Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ts(15.5, w: FontWeight.w700, h: 1.2, c: gold ? C.goldLight : C.text),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: ts(15.5, w: gold ? FontWeight.w800 : FontWeight.w700, h: 1.2, c: gold ? C.goldLight : C.text),
                        ),
                        Text(
                          sub!,
                          // v0.3.8: खेलों का परिचय 320 dp पर भी पूरा — 2 पंक्ति तक
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: ts(12.5, c: gold ? C.gold : C.muted, w: gold ? FontWeight.w700 : FontWeight.w600, h: 1.25),
                        ),
                      ],
                    ),
            ),
            if (badge != null)
              Container(
                constraints: const BoxConstraints(minWidth: 24),
                height: 22,
                padding: const EdgeInsets.symmetric(horizontal: 7),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: C.mock, borderRadius: BorderRadius.circular(999)),
                child: Text(
                  badge!,
                  style: ts(12, w: FontWeight.w800, c: C.bg, h: 1.1),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}



/// v0.3.8: खंड के अंदर छोटी सुनहरी उप-पट्टी ("सीखने वाले खेल" …)
class _SubStrip extends StatelessWidget {
  const _SubStrip(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
    child: Align(alignment: Alignment.centerLeft, child: GoldStrip(text, size: 13.5, maxLines: 1)),
  );
}

/// item के नीचे की पतली रेखा (icon के बाद से)
class _ItemLine extends StatelessWidget {
  const _ItemLine();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 48, right: 4),
    child: Container(
      height: 1,
      decoration: BoxDecoration(gradient: LinearGradient(colors: [C.gold.withValues(alpha: .22), Colors.white.withValues(alpha: .06)])),
    ),
  );
}

/// section का सुनहरा पट्टा (HUD कटा कोना, धीमी चमक; lite में स्थिर)
class _GoldBand extends StatelessWidget {
  const _GoldBand(this.icon, this.text, {this.offset = 0});
  final IconData icon;
  final String text;
  final double offset;
  static const shape = ChamferBorder(cut: 10, corners: [true, false, true, false]);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Semantics(
      header: true,
      child: ShimmerSweep(
        shape: shape,
        strength: .45,
        offset: offset,
        period: const Duration(milliseconds: 3600),
        child: Container(
          key: ValueKey('dr_band_$text'),
          constraints: const BoxConstraints(minHeight: 34),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: ShapeDecoration(
            shape: shape,
            gradient: const LinearGradient(colors: [C.goldDeep, C.gold, C.goldLight, C.gold], stops: [0, .35, .7, 1]),
            shadows: GfxScope.lite(context) ? null : [BoxShadow(color: C.gold.withValues(alpha: .25), blurRadius: 10, spreadRadius: -2)],
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: const Color(0xFF1A1205)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(14.5, w: FontWeight.w800, c: const Color(0xFF1A1205), h: 1.15),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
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

/// ऊपर का aurora कार्ड
class _DrawerHeader extends StatelessWidget {
  const _DrawerHeader({
    required this.level,
    required this.avatar,
    required this.name,
    required this.levelName,
    required this.coins,
    required this.onProfile,
    required this.onClose,
    required this.closeTip,
    required this.examBadge,
  });
  final Color level;
  final Widget avatar;
  final String name, levelName, coins, closeTip;
  final VoidCallback onProfile, onClose;
  final Widget examBadge;
  @override
  Widget build(BuildContext context) {
    final lite = GfxScope.lite(context);
    return Container(
      key: const ValueKey('drawer_header'),
      decoration: ShapeDecoration(shape: ChamferBorder(cut: 14, gradient: neonEdge(C.gold), width: 1.3)),
      clipBehavior: Clip.antiAlias,
      child: Aurora(
        colors: [level.withValues(alpha: .55), const Color(0xFF22D3EE).withValues(alpha: .35), C.goldDeep.withValues(alpha: .5)],
        particles: !lite,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 2, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // v0.3.2: अवतार/नाम दबाएँ → "मेरी प्रोफ़ाइल"
                  Expanded(
                    child: InkWell(
                      key: const ValueKey('drawer_profile_head'),
                      borderRadius: BorderRadius.circular(16),
                      onTap: onProfile,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 70,
                            height: 70,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                if (!lite) const Positioned.fill(child: LightRays(rays: 7)),
                                Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: level, width: 2.4),
                                    boxShadow: [BoxShadow(color: level.withValues(alpha: .7), blurRadius: 14, spreadRadius: 1)],
                                  ),
                                  child: ClipOval(child: avatar),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Sensitive(
                                  child: GoldHeading(name, key: const ValueKey('drawer_name'), size: 19, bracket: false, padding: EdgeInsets.zero),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Flexible(child: MetalBadge(levelName, metal: Metal.gold, small: true)),
                                    const SizedBox(width: 6),
                                    const Icon(Icons.toll_rounded, color: C.gold, size: 16),
                                    const SizedBox(width: 2),
                                    Text(coins, style: numStyle(14.5, color: C.gold)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // बंद करें · नीचे 🔊 (मेनू पहली बार खुलने पर एक बार अपने-आप बोलता है)
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: closeTip,
                      onPressed: onClose,
                      icon: const Icon(Icons.close_rounded, color: C.muted),
                    ),
                    const VoiceReplayButton('menu', intro: true, size: 34),
                  ]),
                ],
              ),
              const SizedBox(height: 6),
              // परीक्षा-बिल्ला ख़ुद ▾ वाला बटन है (एक ही छूने की जगह)
              Align(alignment: Alignment.centerLeft, child: examBadge),
            ],
          ),
        ),
      ),
    );
  }
}

/// आख़िरी item: "ALFA Academy के बारे में" — premium कार्ड (सुनहरी sweep, धीमी चमक)
class _AlfaCard extends StatelessWidget {
  const _AlfaCard({required this.title, required this.sub, required this.onTap});
  final String title, sub;
  final VoidCallback onTap;
  static const shape = ChamferBorder(cut: 14, gradient: LinearGradient(colors: [C.goldLight, C.gold, C.goldDeep]), width: 1.8);
  @override
  Widget build(BuildContext context) {
    // "ALFA" सुनहरी चमक में, बाक़ी सफ़ेद
    final i = title.indexOf('ALFA');
    final pre = i < 0 ? '' : title.substring(0, i);
    final post = i < 0 ? title : title.substring(i + 4);
    return Breathe(
      period: const Duration(milliseconds: 3000),
      child: ShimmerSweep(
        shape: shape,
        strength: .32,
        color: C.goldLight,
        child: Material(
          key: const ValueKey('dr_about'),
          color: Colors.transparent,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Ink(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF2A2210), Color(0xFF121826), Color(0xFF2A2210)],
                ),
                boxShadow: GfxScope.lite(context) ? null : [BoxShadow(color: C.gold.withValues(alpha: .3), blurRadius: 16)],
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                child: Row(
                  children: [
                    const HexIcon(Icons.school_rounded, color: C.gold, size: 34),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            TextSpan(
                              children: [
                                if (pre.isNotEmpty) TextSpan(text: pre),
                                if (i >= 0)
                                  WidgetSpan(
                                    alignment: PlaceholderAlignment.baseline,
                                    baseline: TextBaseline.alphabetic,
                                    child: ShaderMask(
                                      blendMode: BlendMode.srcIn,
                                      shaderCallback: (r) => const LinearGradient(colors: [C.goldLight, C.gold, C.goldDeep]).createShader(r),
                                      child: Text(
                                        'ALFA',
                                        style: ts(17, w: FontWeight.w800, c: Colors.white, h: 1.2),
                                      ),
                                    ),
                                  ),
                                TextSpan(text: post),
                              ],
                            ),
                            maxLines: 2,
                            style: ts(16, w: FontWeight.w800, h: 1.2),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            sub,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: ts(12.5, c: C.muted, h: 1.25),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: C.gold),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
