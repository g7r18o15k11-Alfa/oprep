import 'dart:async';

import '../core/tts.dart' show Speaker;
import '../core/voice_guide.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/coach_marks.dart';

import '../widgets/app_drawer.dart';
import '../widgets/common.dart';
import '../widgets/rewards.dart';
import '../widgets/voice_button.dart';
import '../widgets/today/job_alerts.dart';
import 'community.dart';
import 'home.dart';
import 'inbox.dart' show NotifyBell;
import 'leaderboard.dart';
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
    setState(() => _index = i);
    if (changed) _tabIntro();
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
    final s = AppScope.read(context).s;
    final close = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.t('exit_q'), style: h2),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: C.muted, minimumSize: const Size(64, 48)),
            onPressed: () => Navigator.pop(c, true),
            child: Text(s.t('exit_close'), style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          FilledButton(
            autofocus: true,
            style: FilledButton.styleFrom(backgroundColor: C.lime, foregroundColor: C.bg, minimumSize: const Size(88, 48)),
            onPressed: () => Navigator.pop(c, false),
            child: Text(s.t('exit_stay'), style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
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
    WidgetsBinding.instance.addPostFrameCallback((_) => _streakCheck());
    _tabIntro(afterCurrent: true);
  }

  /// लगातार दिनों का पड़ाव (3/7/14/30/50/100) — एक बार पूरी स्क्रीन का जश्न
  void _streakCheck() {
    if (!mounted) return;
    final st = AppScope.read(context);
    final n = st.streak;
    final hit = streakMilestones.where((m) => m <= n && m > st.streakCelebrated).fold<int>(0, (a, b) => b > a ? b : a);
    if (hit == 0) return;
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
    // v0.3.3 पहली बार का मार्गदर्शन — इस टैब का (पुराने छात्र को कभी नहीं; टेस्ट में बंद)
    maybeShowTour(context, const ['today', 'study', 'room', 'community', 'progress', 'leaderboard'][_index]);
    // v0.3.7: 6वाँ टैब लीडरबोर्ड (index 5 — पुराने index 0…4 वैसे ही; पट्टी पर "साथी" के बाद दिखता है)
    final tabs = [const TodayTab(), const StudyTab(), const RoomTab(), const CommunityTab(), const ProgressTab(), const LeaderboardTab()];
    // back: मेनू खुला हो तो सिर्फ़ मेनू बंद; दूसरे टैब से पहले "आज" पर; "आज" पर पुष्टि-संवाद
    // (ऐप कभी सीधे बंद नहीं; टेस्ट/क्विज़ अपनी route पर ख़ुद पूछते हैं)
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (menuOpen) {
          scaffoldKey.currentState?.closeDrawer();
        } else if (_index != 0) {
          setTab(0);
        } else {
          confirmExit();
        }
      },
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: C.bg,
        drawer: SizedBox(width: w * .8 > 320 ? 320 : w * .8, child: const AppDrawer()),
        drawerScrimColor: const Color(0x99000000),
        // बाएँ किनारे से खींचना Android के back-gesture से टकराता है — सिर्फ़ 3-बटन navigation पर
        drawerEnableOpenDragGesture: MediaQuery.systemGestureInsetsOf(context).left == 0,
        body: Aurora(
          colors: _index < Hues.tabs.length ? Hues.tabs[_index] : const [C.gold, C.mock, C.physical],
          particles: _index == 5,
          child: SafeArea(
            bottom: false,
            child: IndexedStack(
              index: _index,
              children: [
                // छिपे टैब की हलचल (aurora, चमक) रुकी — CPU/बैटरी बचे
                for (var i = 0; i < tabs.length; i++) TickerMode(enabled: i == _index, child: tabs[i]),
              ],
            ),
          ),
        ),
        bottomNavigationBar: GameNavBar(
          index: _index,
          onTap: setTab,
          items: [
            (0, Icons.wb_sunny_outlined, Icons.wb_sunny_rounded, s.t('s7_nav_today')),
            (1, Icons.menu_book_outlined, Icons.menu_book_rounded, s.t('s7_nav_study')),
            (2, Icons.timer_outlined, Icons.timer_rounded, s.t('s7_nav_room')),
            (3, Icons.forum_outlined, Icons.forum_rounded, s.t('s7_nav_comm')),
            (5, Icons.emoji_events_outlined, Icons.emoji_events_rounded, s.t('s7_nav_rank')),
            (4, Icons.insights_outlined, Icons.insights_rounded, s.t('s7_nav_progress')),
          ],
        ),
      ),
    );
  }
}

/// नीचे की पट्टी (68 dp) — v0.3.7 (निदेशक): 6 टैब, टैबों के बीच सुनहरी खड़ी रेखाएँ, गहरी ढाल वाली पृष्ठभूमि (ऊपर सुनहरी किनार),
/// हर टैब का अपना अर्थ-रंग (आज सोना, पढ़ाई नीला, रूम फ़िरोज़ी, साथी गुलाबी, रैंक नारंगी, प्रगति बैंगनी) — चुना टैब: रंगीन गोली +
/// ऊपर चमकती लकीर + मोटे अक्षर; बाकी आइकन भी अपने रंग में (हल्के)। 320 dp पर छोटे नाम (s7_nav_*)।
class GameNavBar extends StatelessWidget {
  const GameNavBar({super.key, required this.index, required this.onTap, required this.items});
  final int index;
  final ValueChanged<int> onTap;

  /// (टैब का index, आइकन, चुना आइकन, नाम) — पट्टी पर दिखने के क्रम में
  final List<(int, IconData, IconData, String)> items;

  static const colors = {0: C.gold, 1: C.notes, 2: C.ol, 3: C.mock, 4: C.mcq, 5: C.physical};

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A1626), Color(0xFF0A0D14)]),
        border: Border(top: BorderSide(color: C.goldDeep, width: 1.4)),
        boxShadow: [BoxShadow(color: Color(0x88000000), blurRadius: 12, offset: Offset(0, -2))],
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
                    width: 1.2,
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [C.gold.withValues(alpha: 0), C.gold.withValues(alpha: .85), C.gold.withValues(alpha: 0)]),
                    ),
                  ),
                Expanded(child: _NavItem(item: items[k], selected: items[k].$1 == index, color: colors[items[k].$1] ?? C.gold, narrow: narrow, onTap: onTap)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.item, required this.selected, required this.color, required this.narrow, required this.onTap});
  final (int, IconData, IconData, String) item;
  final bool selected, narrow;
  final Color color;
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        label: item.$4,
        excludeSemantics: true,
        child: InkWell(
          key: ValueKey('nav_${item.$1}'),
          onTap: () => onTap(item.$1),
          child: Stack(children: [
            if (selected)
              Positioned(
                top: 0,
                left: 8,
                right: 8,
                child: Container(height: 3, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3), boxShadow: [BoxShadow(color: color, blurRadius: 8)])),
              ),
            Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: narrow ? 40 : 48,
                  height: 28,
                  decoration: BoxDecoration(
                    color: selected ? C.tint(color, .32) : null,
                    borderRadius: BorderRadius.circular(999),
                    border: selected ? Border.all(color: color.withValues(alpha: .8)) : null,
                  ),
                  child: Icon(selected ? item.$3 : item.$2, color: selected ? color : color.withValues(alpha: .62), size: 22),
                ),
                const SizedBox(height: 2),
                // "सेल्फ़ स्टडी" जैसे नाम 6 टैब में 320 dp पर दो पंक्ति में (कटे नहीं)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Text(
                    item.$4,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: ts(narrow ? 11 : 12, w: selected ? FontWeight.w900 : FontWeight.w600, c: selected ? color : C.muted, h: 1.0),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      );
}

/// हर टैब का हेडर: ☰ + सुनहरी शीर्षक + दाएँ कुछ (परीक्षा-बिल्ला, सिक्के…)
class TabHeader extends StatelessWidget {
  const TabHeader({super.key, required this.title, this.trailing, this.sub, this.below, this.voiceId});
  final String title;

  /// आवाज़ से मार्गदर्शन की क्लिप (🔊 बटन; परिचय HomeShell चलाता है)
  final String? voiceId;
  final String? sub;
  final Widget? trailing;

  /// शीर्षक के नीचे (जैसे परीक्षा-बिल्ला) — 320 dp पर भी पूरी चौड़ाई, हिं/EN दाएँ ऊपर ही रहे
  final Widget? below;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          MenuButton(onTap: () => HomeShell.openMenu(context), tooltip: s.t('menu')),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 320 dp पर भी पूरा शीर्षक (🔊 · घंटी · हिं/EN के साथ): पहले अक्षर 24 → 18 तक छोटे, फिर भी न आए तो दो पंक्ति
                LayoutBuilder(builder: (context, box) {
                  bool fits(double size) => !(TextPainter(
                    text: TextSpan(text: title, style: DefaultTextStyle.of(context).style.merge(ts(size, w: FontWeight.w800, h: 1.2))),
                    textDirection: TextDirection.ltr,
                    textScaler: MediaQuery.textScalerOf(context),
                    maxLines: 1,
                  )..layout(maxWidth: box.maxWidth))
                      .didExceedMaxLines;
                  var size = 24.0;
                  while (size > 18 && !fits(size)) {
                    size -= 1;
                  }
                  return fits(size) ? GoldText(title, size: size) : GoldText(title, size: 20, maxLines: 2);
                }),
                if (sub != null) Text(sub!, maxLines: 2, style: small),
                if (below != null) ...[const SizedBox(height: 2), below!],
              ],
            ),
          ),
          if (trailing != null)
            Flexible(
              flex: 4,
              child: Align(alignment: Alignment.centerRight, child: trailing),
            ),
          // आवाज़ से मार्गदर्शन: 🔊 फिर सुनें / ⏹ रोकें
          if (voiceId != null) VoiceReplayButton(voiceId!, size: 34, minWidth: 38),
          // v0.3.7: घंटी (सूचनाएँ) — हर टैब में
          const NotifyBell(size: 38),
          // v0.3.2: हर टैब के ऊपर-दाएँ हिं/EN (Home के हेडर जैसा)
          const LangPill(),
        ],
      ),
    );
  }
}
