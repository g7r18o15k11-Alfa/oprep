import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'share_card.dart';
import 'gfx/game.dart';

import 'package:oprep_avatar/oprep_avatar.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue;

import '../core/coins.dart';
import '../core/room.dart';
import 'common.dart';

/// इस widget के अंदर की स्क्रीन "पढ़ाई" मानी जाती है (नोट्स, वन-लाइनर, क्विज़, टेस्ट)।
/// स्टडी रूम सत्र चालू हो तो ऊपर पतली पट्टी: स्थिति 🟢/🟡 + सत्र का समय।
class StudyZone extends StatefulWidget {
  const StudyZone({super.key, required this.kind, required this.child, this.topic});
  final String kind;
  final Widget child;

  /// 'exam|topicId' — स्टडी रूम का टाइमर चालू हो तो सार में यह टॉपिक गिना जाए
  final String? topic;

  @override
  State<StudyZone> createState() => _StudyZoneState();
}

class _StudyZoneState extends State<StudyZone> {
  late final _tracker = AppScope.read(context).tracker;

  @override
  void initState() {
    super.initState();
    _tracker.enter(widget.kind);
    if (widget.topic != null) AppScope.read(context).room.noteTopic(widget.topic!);
  }

  @override
  void dispose() {
    _tracker.exit(widget.kind);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    if (!st.room.active) return widget.child;
    return Column(children: [
      const _RoomBanner(),
      Expanded(child: widget.child),
    ]);
  }
}

/// स्टडी रूम चालू हो तो पढ़ाई-स्क्रीन के ऊपर हरी पतली पट्टी = वही स्टॉप-वॉच (19 दिसं 2026, निदेशक: "वहीं स्टॉप वॉच
/// लगाइए"): ● सेल्फ़ स्टडी रूम चालू · MM:SS.cc · / लक्ष्य · नीचे पतली ProgressHue रेखा। अंक [RoomSession.clockMs] से।
class _RoomBanner extends StatefulWidget {
  const _RoomBanner();
  @override
  State<_RoomBanner> createState() => _RoomBannerState();
}

class _RoomBannerState extends State<_RoomBanner> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      AppScope.read(context).room.tickClock();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final r = st.room;
    final color = r.paused ? C.yellow : switch (r.status) { RoomStatus.green => C.green, RoomStatus.yellow => C.yellow, RoomStatus.red => C.red };
    final v = r.progress;
    return Container(
      key: const ValueKey('room_banner'),
      width: double.infinity,
      decoration: BoxDecoration(gradient: LinearGradient(colors: [C.tint(C.easy, .30), C.tint(C.easy, .12)])),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 12, 3),
          child: Row(children: [
            StatusDot(color, size: 9),
            const SizedBox(width: 7),
            Expanded(child: Text(st.s.t('room_banner'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: C.easy, fontWeight: FontWeight.w800))),
            StudyClock(
              size: 14,
              minutesOnly: true,
              millis: () => st.room.clockMs,
              seconds: () => st.room.clockSec,
              running: () => st.room.active && !st.room.paused,
            ),
            const SizedBox(width: 6),
            Text('/ ${StudyClock.ms(r.goalSec)}', style: numStyle(12.5, color: C.easy)),
          ]),
        ),
        Container(
          height: 3,
          color: Colors.white.withValues(alpha: .08),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: v,
            heightFactor: 1,
            child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: ProgressHue.gradient(v)))),
          ),
        ),
      ]),
    );
  }
}

/// ऐप की जड़: हर टच पढ़ाई-घड़ी को बताता है (idle stop के लिए) + सिक्के मिलने पर पॉप-अप
/// (+ हर मिनट सिक्के; हर 5वें मिनट हल्का vibration)।
class AppOverlay extends StatefulWidget {
  const AppOverlay({super.key, required this.child});
  final Widget child;
  @override
  State<AppOverlay> createState() => _AppOverlayState();
}

class _AppOverlayState extends State<AppOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  CoinEntry? _shown;
  ValueNotifier<CoinEntry?>? _src;
  CoinLedger? _ledger;
  int _lastRank = 0;
  int _studyMinutes = 0;
  bool _levelUpShowing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ledger = AppScope.read(context).coins;
    if (_ledger != ledger) {
      _src?.removeListener(_onEarn);
      _ledger?.removeListener(_onLedger);
      _ledger = ledger..addListener(_onLedger);
      _lastRank = ledger.rankEarned;
      _src = ledger.lastEarn..addListener(_onEarn);
    }
  }

  /// हर 1 मिनट की पढ़ाई: oprep_avatar का CoinBurst (सिक्के ऊपर के काउंटर में उड़ते हैं)।
  /// हल्का vibration हर 5वें मिनट पर ही — हर मिनट काँपना परेशान करता और बैटरी खाता।
  /// बाकी कारणों पर छोटा "+N" पॉप-अप।
  void _onEarn() {
    final e = _src?.value;
    if (e == null || !mounted) return;
    final nav = navigatorKey.currentState;
    if ((e.reason == 'study' || e.reason == 'study5') && nav != null) {
      final target = coinChipKey.currentContext?.mounted == true ? coinChipKey : null;
      _studyMinutes++;
      CoinBurst.show(nav.overlay!.context, targetKey: target, amount: e.amount, haptic: _studyMinutes % 5 == 0);
      return;
    }
    setState(() => _shown = e);
    _anim.forward(from: 0);
  }

  /// लेवल बदला → showLevelUp (कुल कमाए, 2x बोनस छोड़कर)
  void _onLedger() {
    final l = _ledger!;
    final before = _lastRank;
    _lastRank = l.rankEarned;
    if (_levelUpShowing || !LevelSystem.didLevelUp(before, l.rankEarned)) return;
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;
    _levelUpShowing = true;
    showLevelUp(ctx,
            level: LevelSystem.levelFor(l.rankEarned),
            from: LevelSystem.levelFor(before),
            equipped: l.equippedSet,
            lang: AppScope.read(context).lang,
            legendStars: LevelSystem.legendStars(l.rankEarned))
        .whenComplete(() {
      _levelUpShowing = false;
      // v0.3.3: "लेवल-अप शेयर करें" (शेयर-कार्ड)
      final c2 = navigatorKey.currentContext;
      if (c2 == null || !mounted || !c2.mounted) return;
      final st = AppScope.read(context);
      final name = LevelSystem.info(LevelSystem.levelFor(l.rankEarned)).name(st.lang);
      ScaffoldMessenger.maybeOf(c2)?.showSnackBar(SnackBar(
        key: const ValueKey('levelup_share'),
        duration: const Duration(seconds: 6),
        content: Text(st.s.f('sc_levelup_snack', {'l': name})),
        action: SnackBarAction(label: st.s.t('sc_share'), onPressed: () => shareAchievement(navigatorKey.currentContext ?? c2, ShareAch.levelUp(level: name))),
      ));
    });
  }

  @override
  void dispose() {
    _src?.removeListener(_onEarn);
    _ledger?.removeListener(_onLedger);
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.read(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => st.tracker.touch(),
      onPointerMove: (_) => st.tracker.touch(),
      child: Stack(children: [
        widget.child,
        if (_shown != null)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 12,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _anim,
                builder: (context, child) {
                  final t = _anim.value;
                  final opacity = t < .15 ? t / .15 : (t > .8 ? (1 - t) / .2 : 1.0);
                  return Opacity(
                    opacity: opacity.clamp(0, 1).toDouble(),
                    child: Transform.translate(offset: Offset(0, -12 * t), child: Transform.scale(scale: .9 + .1 * (t < .15 ? t / .15 : 1), child: child)),
                  );
                },
                child: Center(child: _CoinPop(entry: _shown!)),
              ),
            ),
          ),
      ]),
    );
  }
}

class _CoinPop extends StatelessWidget {
  const _CoinPop({required this.entry});
  final CoinEntry entry;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.read(context).s;
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2210),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: C.gold, width: 1.5),
          boxShadow: [BoxShadow(color: C.gold.withValues(alpha: .35), blurRadius: 18)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.toll_rounded, color: C.gold, size: 22),
          const SizedBox(width: 6),
          Text('+${entry.amount}', style: numStyle(18, color: C.gold)),
          const SizedBox(width: 8),
          Text(s.t('coin_r_${entry.reason}'), style: const TextStyle(color: C.text, fontWeight: FontWeight.w700, fontSize: 14)),
        ]),
      ),
    );
  }
}

/// चरण A (निदेशक, मॉकअप ④/⑫): काला डिब्बा, सुनहरी किनार/चमक, HH:MM:SS.cc — सेकंड [seconds] से (असली पढ़ाई का
/// समय: स्टडी रूम सत्र चालू हो तो उसका, नहीं तो आज की पढ़ाई — StudyTracker), सौवाँ हिस्सा Ticker से टिकता है
/// (सिर्फ़ जब गिनती चल रही हो, [running])। GfxScope.still (lite/कम-एनिमेशन) में सिर्फ़ सेकंड।
/// अंक दो अलग Text: 'HH:MM:SS' और '.cc' (छोटे, नारंगी)।
class StudyClock extends StatefulWidget {
  const StudyClock({super.key, required this.seconds, required this.running, this.size = 18, this.icon, this.dim = false, this.millis, this.minutesOnly = false});

  /// स्टॉप-वॉच रूप (सेल्फ़ स्टडी रूम, 19 दिसं 2026): असली मिली-सेकंड — दिया हो तो सेकंड और सौवाँ इसी से
  /// (Ticker का अंदाज़ा नहीं), और सौवाँ हिस्सा "कम एनिमेशन" में भी चलता है (यह घड़ी का काम है, सजावट नहीं)।
  final int Function()? millis;

  /// 'MM:SS.cc' (घंटा तभी जब ≥1 घं)
  final bool minutesOnly;

  /// अभी के सेकंड (हर फ़्रेम/सेकंड पढ़ा जाता है)
  final int Function() seconds;

  /// गिनती चल रही है? (तभी सौवाँ हिस्सा चलता है)
  final bool Function() running;
  final double size;
  final Widget? icon;

  /// बंद घड़ी (धुँधले अंक)
  final bool dim;

  static String hms(int sec) {
    final h = sec ~/ 3600, m = (sec % 3600) ~/ 60, x = sec % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(h)}:${two(m)}:${two(x)}';
  }

  /// 'MM:SS' (≥1 घंटा हो तो 'H:MM:SS')
  static String ms(int sec) {
    final h = sec ~/ 3600, m = (sec % 3600) ~/ 60, x = sec % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(x)}' : '${two(m)}:${two(x)}';
  }

  @override
  State<StudyClock> createState() => _StudyClockState();
}

class _StudyClockState extends State<StudyClock> with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  Timer? _slow;
  int _lastSec = -1;
  Duration _secStart = Duration.zero;
  Duration _now = Duration.zero;
  bool _still = true;

  @override
  void initState() {
    super.initState();
    // धीमी घड़ी हमेशा (सेकंड बदलें); तेज़ Ticker सिर्फ़ जब गिनती चल रही हो और हलचल की इजाज़त हो (बैटरी)
    _slow = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      _syncTicker();
      if (_ticker?.isActive != true) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = GfxScope.still(context);
    _syncTicker();
  }

  bool get _fine => widget.millis != null;

  void _syncTicker() {
    final want = (!_still || _fine) && widget.running();
    if (want && _ticker?.isActive != true) {
      _ticker ??= createTicker(_onTick);
      _ticker!.start();
    } else if (!want && _ticker?.isActive == true) {
      _ticker!.stop();
      _now = Duration.zero;
      _secStart = Duration.zero;
    }
  }

  void _onTick(Duration d) {
    if (!mounted) return;
    setState(() => _now = d);
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _slow?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ms = widget.millis?.call();
    final sec = ms != null ? ms ~/ 1000 : widget.seconds();
    if (sec != _lastSec) {
      _lastSec = sec;
      _secStart = _now;
    }
    final run = widget.running() && !_still;
    final cs = ms != null ? (ms % 1000) ~/ 10 : (run ? ((_now - _secStart).inMilliseconds ~/ 10).clamp(0, 99) : 0);
    final big = TextStyle(
        fontFamily: 'SpaceGrotesk',
        fontWeight: FontWeight.w700,
        fontSize: widget.size,
        height: 1,
        color: widget.dim ? G.muted : Colors.white,
        fontFeatures: const [FontFeature.tabularFigures()],
        shadows: widget.dim ? null : [Shadow(color: G.gold2.withValues(alpha: .55), blurRadius: 8)]);
    final smallS = big.copyWith(fontSize: widget.size * .62, color: widget.dim ? G.muted : G.orange, shadows: const []);
    return Container(
      key: const ValueKey('study_clock'),
      padding: EdgeInsets.symmetric(horizontal: widget.size * .5, vertical: widget.size * .3),
      decoration: ShapeDecoration(
        color: Colors.black,
        shape: SlantBorder(slant: widget.size * .35, side: const BorderSide(color: G.gold2, width: 1.5)),
        shadows: [BoxShadow(color: G.gold2.withValues(alpha: .35), blurRadius: 10)],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          if (widget.icon != null) ...[widget.icon!, SizedBox(width: widget.size * .35)],
          Text(widget.minutesOnly ? StudyClock.ms(sec) : StudyClock.hms(sec), key: const ValueKey('study_clock_main'), maxLines: 1, style: big),
          if (!_still || _fine) Text(key: const ValueKey('study_clock_cs'), '.${cs.toString().padLeft(2, '0')}', maxLines: 1, style: smallS),
        ]),
      ),
    );
  }
}
