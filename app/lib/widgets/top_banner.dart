// v0.3.7 ऊपर का छोटा पत्ता (toast banner) और "+N सिक्के" — हर पन्ने के ऊपर (main.dart → FriendInviteBridge)।
// • पत्ता: ऊपर से खिसककर आता है, ~3 s रुककर ऊपर चला जाता है; आधा-पारदर्शी; छूने पर सही पन्ना। एक समय पर एक, बाकी
//   कतार में (अधिकतम 4)। सिर्फ़ उस छात्र से जुड़ी घटनाएँ — दूसरे छात्रों की गतिविधि नाम से सबको कभी नहीं (doc 06)।
// • "+N सिक्के": सिक्के बढ़ते ही हेडर के सिक्का-pill से उठता सुनहरा "+N" (खेल जैसा) — ऐप में कहीं भी।
import 'package:oprep_style/plain.dart';
import '../core/safe_notifier.dart';
import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import 'common.dart';
import 'package:oprep_style/oprep_style.dart' show SlantBorder;

class TopBanner {
  TopBanner({required this.text, this.sub, this.icon = Icons.notifications_active_rounded, this.color = C.gold, this.onTap, this.group});
  final String text;
  final String? sub;
  final IconData icon;
  final Color color;

  /// छूने पर (navigator का context)
  final FutureOr<void> Function(BuildContext context)? onTap;

  /// एक ही [group] का पत्ता कतार में पहले से हो तो नया नहीं जुड़ता
  final String? group;
}

/// पत्तों की कतार (पूरे ऐप में एक)
class TopBanners extends ChangeNotifier with SafeNotifier {
  TopBanners._();
  static final instance = TopBanners._();

  /// कितनी देर दिखे — v0.3.8 (निदेशक): कम-से-कम 2 s, ~3 s बेहतर (टेस्ट छोटा कर सकते हैं)
  static Duration hold = const Duration(milliseconds: 3000);
  static const slide = Duration(milliseconds: 260);

  final Queue<TopBanner> _q = Queue();
  TopBanner? current;
  Timer? _t;

  void show(TopBanner b) {
    if (b.group != null && (current?.group == b.group || _q.any((x) => x.group == b.group))) return;
    if (_q.length >= 4) _q.removeFirst();
    _q.add(b);
    if (current == null) _next();
  }

  void _next() {
    _t?.cancel();
    current = _q.isEmpty ? null : _q.removeFirst();
    notifyListeners();
    if (current != null) _t = Timer(hold + slide, () => _hide());
  }

  bool visible = false;
  void _hide() {
    visible = false;
    notifyListeners();
    _t = Timer(slide, _next);
  }

  /// छूने/खिसकाने पर तुरंत हटे
  void dismiss() {
    if (current == null) return;
    _t?.cancel();
    _hide();
  }

  @visibleForTesting
  void reset() {
    _t?.cancel();
    _q.clear();
    current = null;
    visible = false;
  }
}

/// पत्ता + "+N सिक्के" की परत — [child] (पूरा ऐप) के ऊपर
class TopBannerLayer extends StatefulWidget {
  const TopBannerLayer({super.key, required this.child, this.navigatorKey});
  final Widget child;
  final GlobalKey<NavigatorState>? navigatorKey;
  @override
  State<TopBannerLayer> createState() => _TopBannerLayerState();
}

class _TopBannerLayerState extends State<TopBannerLayer> {
  final _b = TopBanners.instance;

  @override
  void initState() {
    super.initState();
    _b.addListener(_changed);
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    // नया पत्ता: अगले frame पर नीचे खिसके (slide-in)
    if (_b.current != null && !_b.visible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _b.current == null) return;
        _b.visible = true;
        setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _b.removeListener(_changed);
    super.dispose();
  }

  BuildContext? get _navCtx {
    final nav = (widget.navigatorKey ?? navigatorKey).currentState;
    return nav?.overlay?.context ?? nav?.context;
  }

  @override
  Widget build(BuildContext context) {
    final cur = _b.current;
    final top = MediaQuery.paddingOf(context).top;
    return Stack(children: [
      widget.child,
      if (cur != null)
        Positioned(
          key: const ValueKey('banner_slot'),
          left: 10,
          right: 10,
          top: top + 6,
          child: AnimatedSlide(
            offset: _b.visible ? Offset.zero : const Offset(0, -1.6),
            duration: TopBanners.slide,
            curve: Curves.easeOutCubic,
            child: AnimatedOpacity(
              opacity: _b.visible ? 1 : 0,
              duration: TopBanners.slide,
              child: _BannerCard(
                b: cur,
                onTap: () {
                  _b.dismiss();
                  final c = _navCtx;
                  if (c != null && cur.onTap != null) cur.onTap!(c);
                },
              ),
            ),
          ),
        ),
      // key: पत्ता आने/जाने पर "+N" की परत (और उसकी चलती गिनती) बदले नहीं
      const Positioned.fill(key: ValueKey('coin_slot'), child: IgnorePointer(child: CoinGainLayer())),
    ]);
  }
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({required this.b, required this.onTap});
  final TopBanner b;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        button: b.onTap != null,
        label: [b.text, ?b.sub].join('. '),
        excludeSemantics: true,
        child: Material(
          key: const ValueKey('top_banner'),
          color: Colors.transparent,
          child: GestureDetector(
            onVerticalDragEnd: (d) {
              if ((d.primaryVelocity ?? 0) < 0) TopBanners.instance.dismiss();
            },
            child: InkWell(
              borderRadius: opRadius(16),
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 9, 12, 9),
                decoration: BoxDecoration(
                  color: const Duo(0xE6141A25, 0xFFFFFDF6, 0xE6FFFFFF),
                  borderRadius: opRadius(16),
                  border: Border.all(color: b.color.withValues(alpha: .8), width: 1.4),
                  boxShadow: const [OpGlow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 4))],
                ),
                child: Row(children: [
                  Container(
                    width: 36,
                    height: Plain.h(36),
                    decoration: BoxDecoration(shape: BoxShape.circle, color: C.tint(b.color, .3), border: Border.all(color: b.color)), // oval-ok: सूचना-आइकन का गोला (बटन नहीं)
                    child: Icon(b.icon, color: b.color, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(b.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w800, h: 1.2)),
                      if (b.sub != null && b.sub!.isNotEmpty) Text(b.sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, c: C.muted, h: 1.2)),
                    ]),
                  ),
                  if (b.onTap != null) Icon(Icons.chevron_right_rounded, color: b.color),
                ]),
              ),
            ),
          ),
        ),
      );
}

// ------------------------------------------------------------ "+N सिक्के"

/// सिक्के बढ़ते ही हेडर के सिक्का-pill (coinChipKey) से — वह न दिखे तो ऊपर-दाएँ — उठता "+N सिक्के" (1.4 s)
class CoinGainLayer extends StatefulWidget {
  const CoinGainLayer({super.key});

  /// टेस्ट: बिना देर के दिखाएँ
  static bool immediate = false;
  @override
  State<CoinGainLayer> createState() => _CoinGainLayerState();
}

class _Gain {
  _Gain(this.n, this.id);
  final int n, id;
}

class _CoinGainLayerState extends State<CoinGainLayer> with TickerProviderStateMixin {
  AppState? _st;
  int? _last;
  final List<(_Gain, AnimationController)> _live = [];
  int _id = 0;
  final _born = DateTime.now();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final st = AppScope.read(context);
    if (!identical(st, _st)) {
      _st?.coins.removeListener(_onCoins);
      _st = st;
      _last = st.coins.balance;
      st.coins.addListener(_onCoins);
    }
  }

  void _onCoins() {
    final st = _st;
    if (st == null || !mounted) return;
    final b = st.coins.balance;
    final d = b - (_last ?? b);
    _last = b;
    // ऐप खुलते/login-बहाली की बड़ी छलाँग पर नहीं — सिर्फ़ असली कमाई
    if (d <= 0 || d > 2000) return;
    if (!CoinGainLayer.immediate && DateTime.now().difference(_born) < const Duration(seconds: 3)) return;
    // preserve: कम-एनिमेशन में भी पूरे 1.4 s दिखे (हलचल नहीं, बस दिखे)
    final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400), animationBehavior: AnimationBehavior.preserve);
    final g = _Gain(d, _id++);
    setState(() => _live.add((g, c)));
    c.forward().whenComplete(() {
      if (!mounted) return;
      setState(() => _live.removeWhere((x) => x.$1.id == g.id));
      c.dispose();
    });
  }

  @override
  void dispose() {
    _st?.coins.removeListener(_onCoins);
    for (final x in _live) {
      x.$2.dispose();
    }
    super.dispose();
  }

  /// सिक्का-pill का स्थान (परत के हिसाब से) — नहीं तो ऊपर-दाएँ
  Offset _anchor(Size size) {
    final ro = coinChipKey.currentContext?.findRenderObject();
    final me = context.findRenderObject();
    if (ro is RenderBox && ro.attached && ro.hasSize && me is RenderBox && me.attached) {
      final p = ro.localToGlobal(ro.size.center(Offset.zero), ancestor: me);
      if (p.dx > 0 && p.dy > 0 && p.dy < size.height / 3) return p;
    }
    return Offset(size.width - 92, MediaQuery.paddingOf(context).top + 34);
  }

  @override
  Widget build(BuildContext context) {
    if (_live.isEmpty) return const SizedBox.expand();
    final s = AppScope.read(context).s;
    final still = GfxScope.still(context);
    return LayoutBuilder(builder: (context, box) {
      final a = _anchor(box.biggest);
      return Stack(children: [
        for (final (g, c) in _live)
          AnimatedBuilder(
            animation: c,
            builder: (context, child) {
              final t = c.value;
              final rise = still ? 0.0 : Curves.easeOutCubic.transform(t) * 46;
              final pop = still ? 1.0 : (t < .18 ? .6 + .4 * Curves.elasticOut.transform(t / .18) : 1.0);
              final fade = t < .75 ? 1.0 : 1 - (t - .75) / .25;
              return Positioned(
                left: math.max(4, a.dx - 60),
                top: a.dy + 14 - rise,
                width: 120,
                child: Opacity(opacity: fade.clamp(0, 1), child: Transform.scale(scale: pop, child: child)),
              );
            },
            child: Center(
              child: Container(
                key: ValueKey('coin_gain_${g.id}'),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: ShapeDecoration(
                  gradient: const OpLinear(colors: [Duo(0xFFFFE6A3, 0xFFFFE6A3, 0xFF1457B8), Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8), Duo(0xFFD99A1E, 0xFFD99A1E, 0xFF1457B8)]),
                  shape: const SlantBorder(slant: 7, side: BorderSide(color: Duo(0xFFFFF3C4, 0xFF725C03, 0xFF1457B8), width: 1.2)),
                  shadows: [OpGlow(color: C.gold.withValues(alpha: .55), blurRadius: 12, spreadRadius: -2)],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.toll_rounded, size: 16, color: C.onGold),
                  const SizedBox(width: 3),
                  Text(s.f('s7_coin_gain', {'n': g.n}), style: ts(14, w: FontWeight.w900, c: C.onGold, h: 1.1)),
                ]),
              ),
            ),
          ),
      ]);
    });
  }
}

// ------------------------------------------------------------ ग़लती का संदेश (छात्र को सादा + हमारे लिए छोटी तकनीकी पंक्ति)

/// [msg] छात्र के लिए; [detail] (जैसे "live.send · get duel/ab12…_cd34… · permission-denied") छोटे धूसर अक्षरों में —
/// निदेशक screenshot भेजें तो असली कारण दिखे।
void errorToast(BuildContext context, String msg, {String? detail}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      duration: Duration(seconds: detail == null ? 4 : 7),
      content: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(msg),
        if (detail != null) ...[
          const SizedBox(height: 4),
          Text(detail, key: const ValueKey('err_detail'), style: const TextStyle(fontSize: 11.5, color: Duo(0xFFB8BFCC, 0xFF555E7A, 0xFF56657A), fontFamily: 'monospace', height: 1.25)),
        ],
      ]),
    ));
}
