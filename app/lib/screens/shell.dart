import 'package:oprep_style/plain.dart';
import '../core/app_state.dart';
import '../integrations.dart';
import 'dart:async';

import '../cloud/photo_service.dart';
import '../core/tts.dart' show Speaker;
import '../core/voice_guide.dart';

import 'package:flutter/services.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../widgets/legal_notice.dart';
import '../widgets/coach_marks.dart';

import '../widgets/app_drawer.dart';
import '../widgets/common.dart';
import '../widgets/community_ui.dart' show CommBackdrop;
import '../widgets/gfx/game.dart';
import '../widgets/player/player.dart';
import '../widgets/rewards.dart';
import '../widgets/today/job_alerts.dart';
import 'community.dart';
import 'home.dart';
import 'leaderboard.dart';
import 'news.dart' show maybeShowNews;
import 'progress.dart';
import 'room.dart';
import 'study.dart';

/// नीचे के टैब: आज · पढ़ाई · स्टडी रूम · साथी · मेरी प्रगति — हर टैब का अपना रंग और चलती रोशनी (aurora)।
/// बाकी सब काँच जैसे साइड मेनू (☰) में (REPORT §8)।
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  /// किसी भी context से (popup/navigator के ऊपर के context से भी — v0.3.7: पहले वहाँ से कुछ नहीं होता था)
  static void goTab(BuildContext context, int index) => (context.findAncestorStateOfType<HomeShellState>() ?? HomeShellState.current)?.setTab(index);

  /// किसी भी टैब के हेडर का ☰
  static void openMenu(BuildContext context) => (context.findAncestorStateOfType<HomeShellState>() ?? HomeShellState.current)?.openMenu();

  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> {
  /// हर टैब (index 0…5: आज, पढ़ाई, रूम, कम्युनिटी, प्रगति, लीडरबोर्ड) का बड़ा शीर्षक
  static const tabTitleKeys = ['plb_t_today', 'plb_t_study', 'plb_t_room', 'plb_t_comm', 'plb_t_progress', 'plb_t_rank', 'plb_t_physical'];

  /// "फ़िज़िकल" टैब (निदेशक, 27 दिसं: "फ़िज़िकल वाला पार्ट हमने एकदम दबा दिया"): जिस परीक्षा में दौड़ है उसमें नीचे
  /// "रैंक" की जगह; वहाँ रैंक प्रगति पन्ने में सबसे ऊपर से खुलती है (index 5 वही रहता है, पट्टी पर "प्रगति" चुना दिखता है)
  static const physicalTab = 6;
  static bool hasPhysical(AppState st) => Integrations.petExams.contains(st.exam);

  /// फ़िज़िकल पन्ना पहली बार छूने पर ही बने (बनते ही सूचना की अनुमति माँगता है)
  bool _physicalSeen = false;

  /// अभी का shell (navigator के ऊपर के context — popup, सूचना — से टैब बदलने को)
  static HomeShellState? current;
  int _index = 0;
  int get index => _index;
  ValueNotifier<int>? _roomDone;
  final scaffoldKey = GlobalKey<ScaffoldState>();

  void setTab(int i) {
    final changed = i != _index;
    // टैब बदलते ही चल रही आवाज़ (फ़ोन की और मार्गदर्शक की) बंद
    if (changed) {
      unawaited(Speaker.instance.stop());
      unawaited(VoiceGuide.instance.stop());
    }
    setState(() {
      _index = i;
      if (i == physicalTab) _physicalSeen = true;
    });
    if (changed && i < VoiceGuide.tabIds.length) _tabIntro();
  }

  /// आवाज़ से मार्गदर्शन: यह टैब पहली बार दिखा = एक बार उसका परिचय (मेनू खुला हो या ऊपर दूसरी स्क्रीन हो तो नहीं)।
  /// [afterCurrent] = चल रही क्लिप (onboarding का स्वागत) पूरी होने के बाद, उसके ऊपर नहीं।
  final List<Timer> _timers = [];
  void _tabIntro({bool afterCurrent = false}) {
    if (!VoiceGuide.autoPlay) return;
    final i = _index;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _timers.add(Timer(VoiceGuide.introDelay, () {
        if (!_tabShown(i)) return;
        unawaited(VoiceGuide.instance.playOnce(VoiceGuide.tabIds[i], waitForCurrent: afterCurrent, stillWanted: () => _tabShown(i)));
      }));
    });
  }

  bool _tabShown(int i) => mounted && _index == i && !menuOpen && (ModalRoute.of(context)?.isCurrent ?? true);

  void openMenu() => scaffoldKey.currentState?.openDrawer();
  bool get menuOpen => scaffoldKey.currentState?.isDrawerOpen ?? false;

  bool _exitOpen = false;

  /// "आज" टैब पर back: पहले पूछें, फिर ही ऐप बंद। [रुकें] मुख्य (पहले से चुना) बटन।
  Future<void> confirmExit() async {
    if (_exitOpen) return;
    _exitOpen = true;
    final close = await showDialog<bool>(
      context: context,
      builder: (c) {
      final s = AppScope.of(c).s;
      return AlertDialog(
        title: Text(s.t('exit_q'), style: h2),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: C.muted, minimumSize: const Size(64, 48)),
            onPressed: () => Navigator.pop(c, true),
            child: Text(s.t('exit_close'), style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          FilledButton(
            autofocus: true,
            style: FilledButton.styleFrom(backgroundColor: C.lime, foregroundColor: C.onAccent, minimumSize: const Size(88, 48)),
            onPressed: () => Navigator.pop(c, false),
            child: Text(s.t('exit_stay'), style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      );
    },
    );
    _exitOpen = false;
    if (close == true) await SystemNavigator.pop();
  }

  /// नई भर्ती popup (v0.3.6): नौकरी-feed या दिन बदलने पर ही फिर जाँचें
  Object? _jobsSeen;
  void _jobAlerts() {
    final st = AppScope.read(context);
    final key = (st.feeds.jobs, st.today, st.profile.education, st.profile.dob);
    if (key == _jobsSeen) return;
    _jobsSeen = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) JobAlerts.check(AppScope.read(context));
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AppScope.of(context); // feed/दिन बदलने पर फिर चले
    _jobAlerts();
    // आज का समाचार: घर वाला पन्ना सामने आते ही (खेल/टेस्ट से लौटने पर भी यहीं से), दिन में एक बार
    if (ModalRoute.of(context)?.isCurrent ?? true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) maybeShowNews(context);
      });
    }
    final n = AppScope.read(context).roomCompleted;
    if (_roomDone != n) {
      _roomDone?.removeListener(_onRoomDone);
      _roomDone = n..addListener(_onRoomDone);
    }
  }

  @override
  void initState() {
    super.initState();
    current = this;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _streakCheck();
      if (mounted) PhotoService.of(AppScope.read(context).cloud).syncMine().ignore();
    });
    _tabIntro(afterCurrent: true);
  }

  /// लगातार दिनों का पड़ाव (3/7/14/30/50/100) — एक बार पूरी स्क्रीन का जश्न
  void _streakCheck() {
    if (!mounted) return;
    final st = AppScope.read(context);
    final n = st.streak;
    final hit = streakMilestones.where((m) => m <= n && m > st.streakCelebrated).fold<int>(0, (a, b) => b > a ? b : a);
    if (hit == 0) {
      maybeShowLegalNotice(context).ignore(); // जश्न हो तो सूचना अगली बार
      return;
    }
    st.markStreakCelebrated(hit);
    showStreakCelebration(context, hit);
  }

  @override
  void dispose() {
    if (identical(current, this)) current = null;
    for (final t in _timers) {
      t.cancel();
    }
    _roomDone?.removeListener(_onRoomDone);
    super.dispose();
  }

  /// स्टडी रूम का लक्ष्य पूरा: सार-popup (मिनट · सिक्के · टॉपिक · +5 मिनट / अगला टॉपिक)
  void _onRoomDone() {
    if (!mounted) return;
    final sum = AppScope.read(context).room.lastSummary;
    if (sum != null) showRoomSummary(context, sum);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final w = MediaQuery.sizeOf(context).width;
    final pet = hasPhysical(st);
    if (_index == physicalTab && !pet) _index = 0; // परीक्षा बदली, जिसमें दौड़ नहीं
    // v0.3.3 पहली बार का मार्गदर्शन — इस टैब का (पुराने छात्र को कभी नहीं; टेस्ट में बंद)
    if (_index < 6) maybeShowTour(context, const ['today', 'study', 'room', 'community', 'progress', 'leaderboard'][_index]);
    // v0.3.7: 6वाँ टैब लीडरबोर्ड (index 5 — पुराने index 0…4 वैसे ही; पट्टी पर "साथी" के बाद दिखता है)
    final tabs = [const TodayTab(), const StudyTab(), const RoomTab(), const CommunityTab(backdrop: false), const ProgressTab(), const LeaderboardTab(), _physicalSeen && pet ? const PhysicalScreen(key: ValueKey('tab_physical'), showAppBar: false) : const SizedBox.shrink()];
    // back: मेनू खुला हो तो सिर्फ़ मेनू बंद; दूसरे टैब से पहले "आज" पर; "आज" पर पुष्टि-संवाद
    // (ऐप कभी सीधे बंद नहीं; टेस्ट/क्विज़ अपनी route पर ख़ुद पूछते हैं)
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (menuOpen) {
          scaffoldKey.currentState?.closeDrawer();
        } else if (_index != 0) {
          setTab(_index == 5 && hasPhysical(AppScope.read(context)) ? 4 : 0); // रैंक प्रगति के भीतर से खुली
        } else {
          confirmExit();
        }
      },
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: C.page,
        drawer: SizedBox(width: math.min(w * .89, 380), child: const AppDrawer()),
        drawerScrimColor: const Color(0x99000000),
        // बाएँ किनारे से खींचना Android के back-gesture से टकराता है — सिर्फ़ 3-बटन navigation पर
        drawerEnableOpenDragGesture: MediaQuery.systemGestureInsetsOf(context).left == 0,
        // 25 दिसं (निदेशक): रैंक जैसा चलता पीछे का दृश्य (तैरते रोशनी-कण) आज, पढ़ाई, प्रगति पर भी। सेल्फ़ स्टडी (घड़ी) शांत।
        // कम्युनिटी का अपना नियॉन दृश्य अब पूरी स्क्रीन के पीछे (पहले शीर्षक के नीचे से रंग कटा दिखता था); तब Aurora रुकी रहती है।
        body: Aurora(
          colors: _index < Hues.tabs.length ? Hues.tabs[_index] : const [C.gold, C.mock, C.physical],
          particles: const {0, 1, 4, 5}.contains(_index),
          phase: _index == 3 ? .15 : null,
          child: Stack(fit: StackFit.expand, children: [
            if (_index == 3) const CommBackdrop(key: ValueKey('comm_backdrop'), child: SizedBox.expand()),
            SafeArea(
            key: const ValueKey('shell_body'),
            bottom: false,
            // निदेशक (दूसरा फ़ीडबैक भाग 2, "स्थायी नियम" 1): हर मुख्य टैब पर एक जैसा ऊपरी हिस्सा —
            // PlayerBar (☰ · षट्कोण-अवतार · लेवल · ID · सिक्के) → बड़ा बीच का PageTitle → औज़ार-पंक्ति → पन्ना।
            // पन्ने इन्हें अलग से नहीं लगाते (पुराना TabHeader अब केवल अपनी अतिरिक्त पंक्ति दिखाता है)।
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PlayerBar(onMenu: openMenu),
              const SizedBox(height: 4),
              // "आज" की एक ही सुनहरी पट्टी "आज का मिशन 1/6" मिशन-सूची के ठीक ऊपर है (निदेशक, 27 दिसं: "डबल डबल" नहीं)
              if (_index == 0)
                const PageToolsRow(voiceId: 'today', streak: true)
              else
                PageTitle(
                  s.t(tabTitleKeys[_index]),
                  key: ValueKey('page_title_$_index'),
                  trailingRow: PageToolsRow(voiceId: _index < VoiceGuide.tabIds.length ? VoiceGuide.tabIds[_index] : null, aiTeacher: _index != 1),
                ),
              Expanded(
                child: IndexedStack(
                  index: _index,
                  children: [
                    // छिपे टैब की हलचल (aurora, चमक) रुकी — CPU/बैटरी बचे
                    for (var i = 0; i < tabs.length; i++) TickerMode(enabled: i == _index, child: tabs[i]),
                  ],
                ),
              ),
            ]),
          ),
          ]),
        ),
        bottomNavigationBar: GameNavBar(
          index: pet && _index == 5 ? 4 : _index,
          onTap: setTab,
          items: [
            (0, Icons.wb_sunny_outlined, Icons.wb_sunny_rounded, s.t('s7_nav_today')),
            (1, Icons.menu_book_outlined, Icons.menu_book_rounded, s.t('s7_nav_study')),
            (2, Icons.timer_outlined, Icons.timer_rounded, s.t('s7_nav_room')),
            (3, Icons.forum_outlined, Icons.forum_rounded, s.t('s7_nav_comm')),
            if (pet)
              (physicalTab, Icons.directions_run_outlined, Icons.directions_run_rounded, s.t('s7_nav_physical'))
            else
              (5, Icons.emoji_events_outlined, Icons.emoji_events_rounded, s.t('s7_nav_rank')),
            (4, Icons.insights_outlined, Icons.insights_rounded, s.t('s7_nav_progress')),
          ],
        ),
      ),
    );
  }
}

/// नीचे की पट्टी (68 dp) — 20 दिसं 2026 (निदेशक, APK v0.5.0 फ़ीडबैक): "एकदम अंधेरे में डार्क, अक्षर भी डार्क — चमकदार,
/// हाई-क्वालिटी बनाइए, जैसे 'आज' के ऊपर नाम-प्रोफ़ाइल-ID सुनहरे-काले में है; जो बटन चुना जाए वह सुनहरा, बाक़ी डिम"।
/// काली पृष्ठभूमि + ऊपर सुनहरी किनार; चुना टैब = पूरे खाने में तिरछा आयताकार गहरा-सुनहरा हाइलाइट (सुनहरी किनार + चमक),
/// सुनहरे भराव वाला आयताकार आइकन-खाना, सुनहरे मोटे अक्षर और उसी पर एक धीमी चमक-लकीर (पूरी पट्टी का एक ही लूप; "कम
/// एनिमेशन"/lite में स्थिर)। बाक़ी टैब: हल्के सलेटी-सफ़ेद (सुनहरे नहीं) पर पठनीय — कंट्रास्ट ≥ 4.5:1 (test/u_tabbar_test.dart)।
/// कोई ओवल नहीं। 320 dp पर लंबे नाम ("सेल्फ़ स्टडी") दो पंक्ति में, कटे नहीं।
class GameNavBar extends StatelessWidget {
  const GameNavBar({super.key, required this.index, required this.onTap, required this.items, this.badges = const {}});
  final int index;
  final ValueChanged<int> onTap;

  /// (टैब का index, आइकन, चुना आइकन, नाम) — पट्टी पर दिखने के क्रम में
  final List<(int, IconData, IconData, String)> items;

  /// टैब का index → सूचना-गिनती (0 = कुछ नहीं) — तिरछा लाल बिल्ला
  final Map<int, int> badges;

  /// पट्टी की पृष्ठभूमि (ऊपर → नीचे): गहरा काला, हल्की सुनहरी झलक
  static const barTop = Duo(0xFF17130A, 0xFFF4F0E6, 0xFFF3F6FA);
  static const barBottom = Duo(0xFF07080C, 0xFFF3ECDA, 0xFFF3F6FA);

  /// चुने खाने का भराव (ऊपर → नीचे) और उसके अक्षर/आइकन
  static const selTop = Duo(0xFF3D2C05, 0xFFFBF2E0, 0xFFFFFFFF);
  static const selBottom = Duo(0xFF1A1303, 0xFFFBF2E0, 0xFFFFFFFF);
  static const goldInk = G.gold1;

  /// बाक़ी (डिम) टैब के अक्षर/आइकन — सुनहरे नहीं, पर काली पट्टी पर साफ़ पढ़े जाएँ
  static const dimInk = Duo(0xFFB9C0D4, 0xFF555E7A, 0xFF56657A);

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    if (Plain.on) {
      return Container(
        decoration: const BoxDecoration(color: Plain.white, border: Border(top: BorderSide(color: Plain.line))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: Plain.nav,
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final it in items) Expanded(child: _PlainNavItem(item: it, selected: it.$1 == index, badge: badges[it.$1] ?? 0, onTap: onTap)),
            ]),
          ),
        ),
      );
    }
    return Container(
      decoration: const BoxDecoration(
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [barTop, barBottom]),
        border: Border(top: BorderSide(color: G.gold2, width: 1.5)),
        boxShadow: [OpGlow(color: Duo(0x55FFB300, 0x55FFB300, 0x551457B8), blurRadius: 10, offset: Offset(0, -1)), OpGlow(color: Color(0xAA000000), blurRadius: 14, offset: Offset(0, -3))],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              for (var k = 0; k < items.length; k++) ...[
                if (k > 0)
                  Container(
                    width: 1,
                    margin: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      gradient: OpLinear(
                          begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [dimInk.withValues(alpha: 0), dimInk.withValues(alpha: .22), dimInk.withValues(alpha: 0)]),
                    ),
                  ),
                Expanded(child: _NavItem(item: items[k], selected: items[k].$1 == index, narrow: narrow, badge: badges[items[k].$1] ?? 0, onTap: onTap)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// सादे रूप का टैब: चुना = हल्का नीला खाना, ऊपर 3 की नीली रेखा, नीले अक्षर
class _PlainNavItem extends StatelessWidget {
  const _PlainNavItem({required this.item, required this.selected, required this.badge, required this.onTap});
  final (int, IconData, IconData, String) item;
  final bool selected;
  final int badge;
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) {
    final ink = selected ? Plain.blue : Plain.muted;
    return Semantics(
      selected: selected,
      button: true,
      label: badge > 0 ? '${item.$4} · $badge' : item.$4,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('nav_${item.$1}'),
        onTap: () => onTap(item.$1),
        child: Container(
          key: selected ? const ValueKey('nav_sel') : null,
          decoration: BoxDecoration(color: selected ? Plain.tint : null, border: Border(top: BorderSide(color: selected ? Plain.blue : Plain.white, width: 3))),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Badge(
              key: badge > 0 ? ValueKey('nav_badge_${item.$1}') : null,
              isLabelVisible: badge > 0,
              backgroundColor: Plain.red,
              textColor: Plain.white,
              label: Text(badge > 99 ? '99+' : '$badge'),
              child: Icon(selected ? item.$3 : item.$2, key: ValueKey('nav_icon_${item.$1}'), size: 20, color: ink),
            ),
            FittedBox(fit: BoxFit.scaleDown, child: Text(item.$4, maxLines: 1, style: ts(11.5, w: selected ? FontWeight.w800 : FontWeight.w600, c: ink, h: 1.2))),
          ]),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.item, required this.selected, required this.narrow, required this.badge, required this.onTap});
  final (int, IconData, IconData, String) item;
  final bool selected, narrow;
  final int badge;
  final ValueChanged<int> onTap;

  static const _selShape = SlantBorder(slant: 5, side: BorderSide(color: G.gold2, width: 1.3));

  @override
  Widget build(BuildContext context) {
    final ink = selected ? GameNavBar.goldInk : GameNavBar.dimInk;
    // आयताकार चयन-आइकन खाना (पहले से तय): चुना = सुनहरा भराव + गहरा आइकन; बाक़ी = खाली, डिम आइकन
    Widget icon = AnimatedContainer(
      key: ValueKey('nav_icon_${item.$1}'),
      duration: const Duration(milliseconds: 200),
      width: narrow ? 38 : 46,
      height: 26,
      decoration: ShapeDecoration(
        shape: const SlantBorder(slant: 5),
        gradient: selected ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad) : null,
        shadows: selected ? const [OpGlow(color: Duo(0x99FFB300, 0x99FFB300, 0x991457B8), blurRadius: 10, spreadRadius: -1)] : null,
      ),
      child: Icon(selected ? item.$3 : item.$2, color: selected ? G.onGold : ink, size: 21),
    );
    if (badge > 0) {
      icon = Stack(clipBehavior: Clip.none, children: [
        icon,
        Positioned(
          top: -5,
          right: -10,
          child: Container(
            key: ValueKey('nav_badge_${item.$1}'),
            constraints: const BoxConstraints(minWidth: 18),
            height: 15,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            alignment: Alignment.center,
            decoration: const ShapeDecoration(color: G.danger2, shape: SlantBorder(slant: 4, side: BorderSide(color: Duo(0xFF07080C, 0xFFF3ECDA, 0xFFF3F6FA), width: 1.2))),
            child: Text(badge > 99 ? '99+' : '$badge', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Duo(0xFFFFFFFF, 0xFF14192E, 0xFFFFFFFF), height: 1)),
          ),
        ),
      ]);
    }
    final body = Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        icon,
        const SizedBox(height: 3),
        // "सेल्फ़ स्टडी" जैसे नाम 6 टैब में 320 dp पर दो पंक्ति में (कटे नहीं)
        Padding(
          // चुने तिरछे खाने की किनारों से अक्षर न टकराएँ — लंबा नाम उससे पहले दूसरी पंक्ति में
          padding: EdgeInsets.symmetric(horizontal: narrow ? 7 : 5),
          // एक शब्द ("Progress") बीच से न टूटे — ज़रूरत हो तो थोड़ा छोटा; दो शब्द दो पंक्ति में
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
            narrow || item.$4.length > 7 ? item.$4.replaceFirst(' ', '\n') : item.$4,
            maxLines: 2,
            textAlign: TextAlign.center,
            style: ts(narrow ? 11 : 12, w: selected ? FontWeight.w900 : FontWeight.w700, c: ink, h: 1.0)
                .copyWith(shadows: selected ? const [OpTextGlow(color: Duo(0x66FFB300, 0x66FFB300, 0x661457B8), blurRadius: 4)] : null),
          )),
        ),
      ]),
    );
    return Semantics(
      selected: selected,
      button: true,
      label: badge > 0 ? '${item.$4} · $badge' : item.$4,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('nav_${item.$1}'),
        customBorder: const SlantBorder(slant: 7),
        onTap: () => onTap(item.$1),
        child: Stack(children: [
          if (selected)
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(1, 5, 1, 4),
                // चुना खाना: तिरछा आयताकार गहरा-सुनहरा हाइलाइट + एक धीमी चमक-लकीर (पट्टी का एकमात्र लूप)
                child: ShimmerSweep(
                  key: const ValueKey('nav_sel_shine'),
                  period: const Duration(milliseconds: 3200),
                  strength: .35,
                  color: G.gold1,
                  shape: _selShape,
                  child: Container(
                    key: const ValueKey('nav_sel'),
                    decoration: const ShapeDecoration(
                      shape: _selShape,
                      gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [GameNavBar.selTop, GameNavBar.selBottom]),
                      shadows: [OpGlow(color: Duo(0x66FFB300, 0x66FFB300, 0x661457B8), blurRadius: 12, spreadRadius: -3)],
                    ),
                  ),
                ),
              ),
            ),
          body,
        ]),
      ),
    );
  }
}

/// पुराना टैब-हेडर — 20 दिसं 2026 (निदेशक, दूसरा फ़ीडबैक भाग 2) से ☰, शीर्षक, 🔊, AI टीचर, घंटी और भाषा HomeShell के
/// साझा ऊपरी हिस्से (PlayerBar → PageTitle → PageToolsRow) में हैं, इसलिए यहाँ दोहराए नहीं जाते। पन्ने जब तक इसे हटाएँ,
/// यह केवल अपनी अतिरिक्त पंक्ति दिखाता है: [exam] (परीक्षा-चुनाव) · [trailing] · [below] (जैसे उलटी-गिनती)।
/// [title], [voiceId], [sub], [aiTeacher] अब अनदेखे (निदेशक: पट्टी पर केवल शीर्षक, विवरण नहीं)।
class TabHeader extends StatelessWidget {
  const TabHeader({super.key, required this.title, this.trailing, this.sub, this.below, this.voiceId, this.exam, this.aiTeacher = true});
  final String title;
  final bool aiTeacher;
  final String? voiceId;
  final String? sub;
  final Widget? trailing;
  final Widget? exam;
  final Widget? below;
  @override
  Widget build(BuildContext context) {
    final row = exam != null || trailing != null
        ? SizedBox(
            height: Plain.h(46),
            child: Row(children: [
              // दोनों हों: परीक्षा अपने नाम जितनी (पंक्ति के आधे तक), बाक़ी चौड़ाई [trailing] की
              if (exam != null && trailing != null)
                ConstrainedBox(constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .42), child: exam)
              else if (exam != null)
                Expanded(child: Align(alignment: Alignment.centerLeft, child: exam))
              else
                const Spacer(),
              if (exam != null && trailing != null) const SizedBox(width: 8),
              if (trailing != null) Expanded(child: trailing!),
            ]),
          )
        : null;
    if (row == null && below == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ?row,
        if (below != null) Center(child: below!),
      ]),
    );
  }
}

/// हेडर-पंक्ति का परीक्षा-चुनाव: सुनहरी किनार वाला तिरछा dropdown-खाना (नाम … ▾)। [onTap] null = सिर्फ़ नाम (सिपाही-ऐप)।
class HeaderExamField extends StatelessWidget {
  const HeaderExamField({super.key, required this.name, this.onTap, this.label, this.wide = false});
  final String name;

  /// पूरी चौड़ाई की पट्टी: नाम बाएँ, तीर दाएँ किनारे
  final bool wide;
  final VoidCallback? onTap;

  /// स्क्रीन-रीडर के लिए ("मेरी परीक्षा")
  final String? label;
  @override
  Widget build(BuildContext context) {
    const shape = SlantBorder(slant: 7, side: BorderSide(color: G.gold2, width: 1.4));
    final field = Container(
      height: 34,
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
      decoration: const ShapeDecoration(
        shape: shape,
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF2A2108, 0xFFF9F3E1, 0xFFF3F6FA), Duo(0xFF15110A, 0xFFF3EFE7, 0xFFF3F6FA)]),
      ),
      child: Row(mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min, children: [
        // बहुत छोटे फ़ोन पर ढाल का चिह्न हटे, ताकि नाम पढ़ने लायक़ रहे
        if (MediaQuery.sizeOf(context).width >= 350) ...const [Icon(Icons.shield_rounded, color: G.gold2, size: 15), SizedBox(width: 5)],
        Flexible(
          fit: wide ? FlexFit.tight : FlexFit.loose,
          // नाम कभी न कटे ("Bihar Da…"): जगह कम हो तो थोड़ा सिकुड़े
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(name, maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: G.gold1, height: 1.1)),
          ),
        ),
        if (onTap != null) DropArrow(icon: Icons.arrow_drop_down_rounded, color: G.gold2, size: 20),
      ]),
    );
    return Semantics(
      button: onTap != null,
      label: label,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(height: Plain.h(48), child: Align(alignment: Alignment.centerLeft, widthFactor: wide ? null : 1, child: field)),
      ),
    );
  }
}
