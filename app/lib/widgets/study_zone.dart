import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'invite_snack.dart';
import 'share_card.dart';
import 'gfx/game.dart';

import 'package:oprep_avatar/oprep_avatar.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue;

import '../core/coins.dart';
import '../core/room.dart';
import 'common.dart';

/// इस widget के अंदर की स्क्रीन "पढ़ाई" मानी जाती है (नोट्स, वन-लाइनर, क्विज़, टेस्ट)।
/// स्टडी रूम सत्र चालू हो तो ऊपर पतली पट्टी: स्थिति 🟢/🟡 + सत्र का समय।
/// StudyZone का प्रकार → गुरुजी का फ़ीचर-नाम (GuruStore.features); पहचान न हो तो null
@visibleForTesting
String? guruFeatureForZone(String kind) => switch (kind) {
      'notes' => 'notes',
      'oneliners' => 'oneliners',
      'test' => 'test',
      'essentials' => 'essentials',
      _ => null,
    };

class StudyZone extends StatefulWidget {
  const StudyZone({super.key, required this.kind, required this.child, this.topic, this.banner = true});
  final String kind;
  final Widget child;

  /// स्टडी रूम की हरी पट्टी दिखे? (नोट्स की फुल स्क्रीन में नहीं — सिर्फ़ पाठ)
  final bool banner;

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
    _tracker.enter(widget.kind, topic: widget.topic);
    final st = AppScope.read(context);
    if (widget.topic != null) st.room.noteTopic(widget.topic!);
    // गुरुजी: फ़ीचर की पहली छुअन (नोट्स/वन-लाइनर/टेस्ट/एसेंशियल)
    final f = guruFeatureForZone(widget.kind);
    if (f != null) st.guru.touchFeature(f);
  }

  @override
  void didUpdateWidget(StudyZone old) {
    super.didUpdateWidget(old);
    if (old.topic != widget.topic && old.kind == widget.kind) _tracker.retopic(widget.kind, widget.topic);
  }

  @override
  void dispose() {
    _tracker.exit(widget.kind);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    // banner बदलने पर भी child की जगह (Column > Expanded) वही रहती है — अंदर का पाठक (PagedReader) अपना पन्ना न खोए
    final show = st.room.active && widget.banner;
    if (!st.room.active) return widget.child;
    return Column(children: [
      if (show) const _RoomBanner(),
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
      decoration: BoxDecoration(gradient: OpLinear(colors: [C.tint(C.easy, .30), C.tint(C.easy, .12)])),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 12, 2),
          child: Row(children: [
            StatusDot(color, size: 9),
            const SizedBox(width: 7),
            Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(st.s.t('room_banner'), maxLines: 1, style: const TextStyle(fontSize: 13, color: C.easy, fontWeight: FontWeight.w800)))),
            StudyClock(
              size: 14,
              millis: () => st.room.clockMs,
              running: () => st.room.active && !st.room.paused,
            ),
            const SizedBox(width: 6),
            Text('/ ${StudyClock.ms(r.goalSec)}', style: numStyle(12.5, color: C.easy)),
          ]),
        ),
        Container(
          height: 3,
          color: C.hi.withValues(alpha: .08),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: v,
            heightFactor: 1,
            child: DecoratedBox(decoration: BoxDecoration(gradient: OpLinear(colors: ProgressHue.gradient(v)))),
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
      InviteSnack.show(c2, SnackBar(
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
          color: const Duo(0xFF2A2210, 0xFFF5F0E5, 0xFFF3F6FA),
          borderRadius: opRadius(999),
          border: Border.all(color: C.gold, width: 1.5),
          boxShadow: [OpGlow(color: C.gold.withValues(alpha: .35), blurRadius: 18)],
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

/// स्टॉप-वॉच (दौर 2, निदेशक 19 दिसं रात): असली बीता समय [millis] (मिली-सेकंड) से — कोई अंदाज़ा नहीं।
/// रूप: बड़े **सुनहरे** अंक, कोई डिब्बा/सुनहरी किनार नहीं (पीछे पहले से काला)। शुरू में तीन हिस्से `MM:SS.mmm`
/// (जैसे 07:42.318); एक घंटा पूरा होने पर ही घंटा जुड़ता है `H:MM:SS.mmm`। अंक दो Text: 'MM:SS' ([study_clock_main])
/// और '.mmm' ([study_clock_cs])।
/// चलती हो ([running]) तो हर फ़्रेम (Ticker — छिपे टैब में TickerMode से अपने-आप रुका); रुकी हो तो 0.4 s में एक बार
/// देखती है कि फिर चली या नहीं। मिली-सेकंड "कम एनिमेशन" में भी चलते हैं — यह घड़ी का काम है, सजावट नहीं।
class StudyClock extends StatefulWidget {
  const StudyClock({super.key, required this.millis, required this.running, this.size = 18, this.icon, this.dim = false});

  /// अभी का असली समय (मिली-सेकंड) — हर फ़्रेम पढ़ा जाता है, इसलिए सस्ता होना चाहिए
  final int Function() millis;

  /// गिनती चल रही है? (तभी हर फ़्रेम नया अंक)
  final bool Function() running;
  final double size;
  final Widget? icon;

  /// बंद घड़ी (धुँधले अंक)
  final bool dim;

  static String _two(int v) => v.toString().padLeft(2, '0');

  static String hms(int sec) {
    final h = sec ~/ 3600, m = (sec % 3600) ~/ 60, x = sec % 60;
    return '${_two(h)}:${_two(m)}:${_two(x)}';
  }

  /// 'MM:SS' (≥1 घंटा हो तो 'H:MM:SS')
  static String ms(int sec) {
    final h = sec ~/ 3600, m = (sec % 3600) ~/ 60, x = sec % 60;
    return h > 0 ? '$h:${_two(m)}:${_two(x)}' : '${_two(m)}:${_two(x)}';
  }

  /// '.mmm'
  static String frac(int millis) => '.${(millis % 1000).toString().padLeft(3, '0')}';

  /// पूरा पाठ: 'MM:SS.mmm' / 'H:MM:SS.mmm'
  static String full(int millis) => '${ms(millis ~/ 1000)}${frac(millis)}';

  @override
  State<StudyClock> createState() => _StudyClockState();
}

class _StudyClockState extends State<StudyClock> with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  Timer? _slow;

  @override
  void initState() {
    super.initState();
    _slow = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (!mounted) return;
      _sync();
      if (_ticker?.isActive != true) setState(() {});
    });
    _sync();
  }

  void _sync() {
    final want = widget.running();
    if (want && _ticker?.isActive != true) {
      _ticker ??= createTicker((_) {
        if (mounted) setState(() {});
      });
      _ticker!.start();
    } else if (!want && _ticker?.isActive == true) {
      _ticker!.stop();
    }
  }

  @override
  void didUpdateWidget(StudyClock old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _slow?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ms = widget.millis().clamp(0, 1 << 52);
    // लाइट: अंक हमेशा लाल (निदेशक, 27 दिसं 2026)
    final color = Duo.light ? const Duo(0xFFC81E1E, 0xFFC81E1E, 0xFFC62828) : (widget.dim ? G.muted : G.gold1);
    final big = TextStyle(
        fontFamily: 'SpaceGrotesk',
        fontWeight: FontWeight.w700,
        fontSize: widget.size,
        height: 1,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
        shadows: widget.dim || Duo.golden ? null : [OpTextGlow(color: G.gold2.withValues(alpha: .45), blurRadius: 6)]);
    final fracS = big.copyWith(fontSize: widget.size * .8);
    return Semantics(
      label: StudyClock.full(ms),
      excludeSemantics: true,
      child: Padding(
        key: const ValueKey('study_clock'),
        padding: EdgeInsets.symmetric(horizontal: widget.size * .2, vertical: widget.size * .12),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            if (widget.icon != null) ...[widget.icon!, SizedBox(width: widget.size * .35)],
            Text(StudyClock.ms(ms ~/ 1000), key: const ValueKey('study_clock_main'), maxLines: 1, style: big),
            Text(StudyClock.frac(ms), key: const ValueKey('study_clock_cs'), maxLines: 1, style: fracS),
          ]),
        ),
      ),
    );
  }
}
