// पहली बार का मार्गदर्शन (coach marks)। v0.3.7 (निदेशक): सिर्फ़ पाठ — कोई आवाज़ नहीं; छोटा बुलबुला; परदा लगभग
// पारदर्शी (पीछे का पन्ना और बताया गया बटन साफ़ दिखे), लक्ष्य के चारों ओर बस एक नरम सुनहरा घेरा; सिर्फ़ ज़रूरी क़दम —
// "आज", "पढ़ाई" और "सेल्फ़ स्टडी रूम" पर अधिकतम 2-2। "छोड़ें" हर क़दम पर; सेटिंग/मेनू में "मार्गदर्शन फिर से दिखाएँ"।
// • पुराना छात्र (v0.3.3 से पहले onboarding कर चुका) — कभी नहीं रोका जाता। सब इसी फ़ोन में याद।
// • लक्ष्य-widget को उसकी मौजूदा ValueKey से ढूँढते हैं (स्क्रीन का कोड नहीं बदलना पड़ता); न मिले तो बीच में संदेश।
import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/voice_guide.dart';
import 'common.dart';
import 'gfx/game.dart' show OpBtn, OpBtnKind, G, ChamferShape, SlantBorder;

/// एक क़दम: [target] = उस widget की ValueKey का मान (null = बिना रोशनी, बीच में)
class TourStep {
  const TourStep(this.text, {this.target});
  final String text;
  final String? target;
}

/// स्क्रीन → क़दम (l10n keys) — v0.3.7: पन्ने अब सरल हैं, इसलिए सिर्फ़ तीन टैब, हर टैब पर अधिकतम 2 क़दम
const tours = <String, List<TourStep>>{
  'today': [
    TourStep('t7_tour_today_1', target: 'mission_list'),
    TourStep('t7_tour_today_2', target: 'menu_button'),
  ],
  'study': [
    TourStep('t7_tour_study_1', target: 'finder_picker'),
    TourStep('t7_tour_study_2', target: 'study_actions'),
  ],
  'room': [
    TourStep('rmL_tour_1', target: 'room_step1'),
    TourStep('t7_tour_room_2', target: 'room_start'),
  ],
};

/// इसी फ़ोन में: देखे गए मार्गदर्शन, आवाज़ चालू/बंद
class TourStore {
  static const key = 'oprep_tour_v1';

  /// ऐप शुरू होते ही (main.dart): पहली बार v0.3.3 — पहले से onboarded छात्र के लिए सब "देखा"
  static void init(AppState st) {
    if (st.store.read(key) != null) return;
    st.store.write(key, {'new': !st.onboarded, 'seen': <String>[]});
  }

  static Map<String, dynamic> _m(AppState st) => st.store.read(key) ?? const {};

  /// चालू? (key ही न हो — जैसे टेस्ट — या पुराना छात्र = नहीं)
  static bool active(AppState st) => _m(st)['new'] == true;
  static bool seen(AppState st, String id) => {for (final x in (_m(st)['seen'] as List? ?? const [])) '$x'}.contains(id);

  static void markSeen(AppState st, String id) {
    final m = Map<String, dynamic>.from(_m(st));
    m['seen'] = {...?(m['seen'] as List?)?.map((e) => '$e'), id}.toList();
    st.store.write(key, m);
  }

  /// "मार्गदर्शन फिर से दिखाएँ"
  static void restart(AppState st) => st.store.write(key, {'new': true, 'seen': <String>[]});
}

/// मेनू: सब फिर से + तुरंत आज वाले टैब का
Future<void> restartTour(BuildContext context) async {
  final st = AppScope.read(context);
  TourStore.restart(st);
  // आवाज़ से मार्गदर्शन भी: हर स्क्रीन फिर एक बार बोलेगी
  VoiceGuide.instance.resetHeard();
  toast(context, st.s.t('tour_again_done'));
}

OverlayEntry? _current;

/// अभी मार्गदर्शन दिख रहा है? (तब दूसरे popup नहीं)
bool get tourShowing => _current != null;

/// पहली बार हो तो दिखाएँ। [root] = जहाँ लक्ष्य ढूँढना है (टैब का subtree); null = पूरी स्क्रीन।
void maybeShowTour(BuildContext context, String id, {BuildContext? root}) {
  final st = AppScope.read(context);
  if (!TourStore.active(st) || TourStore.seen(st, id) || _current != null) return;
  final steps = tours[id];
  if (steps == null || steps.isEmpty) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    // थोड़ा रुककर — स्क्रीन बन जाए (animation पूरी)
    Timer(const Duration(milliseconds: 450), () {
      if (!context.mounted || _current != null || TourStore.seen(st, id)) return;
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) return;
      final overlay = Overlay.maybeOf(context, rootOverlay: true);
      if (overlay == null) return;
      TourStore.markSeen(st, id);
      late OverlayEntry e;
      e = OverlayEntry(
        builder: (_) => AppScope(
          notifier: st,
          child: TourOverlay(
            steps: steps,
            root: root ?? context,
            onDone: () {
              e.remove();
              _current = null;
            },
          ),
        ),
      );
      _current = e;
      overlay.insert(e);
    });
  });
}

/// ValueKey से widget का स्क्रीन पर आयत (न मिले/न दिखे = null)
Rect? rectOfKey(BuildContext root, String key) {
  final k = ValueKey(key);
  Element? found;
  void visit(Element e) {
    if (found != null) return;
    if (e.widget.key == k) {
      found = e;
      return;
    }
    e.visitChildElements(visit);
  }

  if (root is Element) {
    root.visitChildElements(visit);
  }
  final ro = found?.renderObject;
  if (ro is! RenderBox || !ro.attached || !ro.hasSize) return null;
  final r = ro.localToGlobal(Offset.zero) & ro.size;
  return r.width <= 0 || r.height <= 0 ? null : r;
}

class TourOverlay extends StatefulWidget {
  const TourOverlay({super.key, required this.steps, required this.root, required this.onDone});
  final List<TourStep> steps;
  final BuildContext root;
  final VoidCallback onDone;
  @override
  State<TourOverlay> createState() => TourOverlayState();
}

class TourOverlayState extends State<TourOverlay> {
  int i = 0;
  Rect? _rect;

  /// पहला क़दम: लक्ष्य का आयत build के बाद ही (element-tree बन जाए)
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _enter();
      setState(() => _ready = true);
    });
  }

  void _enter() {
    final step = widget.steps[i];
    _rect = step.target == null || !widget.root.mounted ? null : rectOfKey(widget.root, step.target!);
  }

  void next() {
    if (i >= widget.steps.length - 1) {
      widget.onDone();
      return;
    }
    i++;
    _enter();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SizedBox.shrink();
    final st = AppScope.of(context);
    final s = st.s;
    final mq = MediaQuery.of(context);
    final r = _rect?.inflate(6);
    final last = i == widget.steps.length - 1;
    // छोटा बुलबुला: लक्ष्य नीचे के आधे में हो तो उसके ऊपर, वरना नीचे; बिना लक्ष्य = बीच में
    final below = r == null || r.center.dy < mq.size.height * .55;
    // निदेशक-फ़ीडबैक 19 दिसं (घ): सादा डिब्बा नहीं — अलर्ट-जैसा गेम-बुलबुला: सुनहरी शीर्षक-पट्टी (क़दम i/n),
    // बड़ा हेडिंग, सुनहरा "आगे" मुख्य बटन और "छोड़ें" दूसरा दर्जा (गहरा)।
    final bubble = Material(
      color: Colors.transparent,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Container(
            key: const ValueKey('tour_bubble'),
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: ShapeDecoration(
              shape: const ChamferShape(cut: 12, side: BorderSide(color: G.gold2, width: 1.6)),
              gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFA1A2042, 0xFAF4EBD3, 0xFAF3F6FA), Duo(0xFA0D1122, 0xFAFFFDF6, 0xFAFFFFFF)]),
              shadows: [OpGlow(color: G.gold2.withValues(alpha: .35), blurRadius: 16), const OpGlow(color: Color(0x88000000), blurRadius: 12)],
            ),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                height: 28,
                margin: const EdgeInsets.fromLTRB(10, 0, 60, 0),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: const ShapeDecoration(shape: SlantBorder(slant: 8), gradient: OpLinear(colors: G.goldGrad)),
                child: Row(children: [
                  const Icon(Icons.lightbulb_rounded, size: 16, color: G.onGold),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(s.f('tour_step', {'i': i + 1, 'n': widget.steps.length}),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: G.onGold, height: 1.1)),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                child: Text(s.t(widget.steps[i].text),
                    key: const ValueKey('tour_text'),
                    style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 17.5, color: C.hi, height: 1.3)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
                child: Row(children: [
                  Expanded(
                    flex: 2,
                    child: OpBtn(key: const ValueKey('tour_skip'), label: s.t('tour_skip'), kind: OpBtnKind.dark, height: 38, fontSize: 14, onTap: widget.onDone),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: OpBtn(
                        key: const ValueKey('tour_next'),
                        label: s.t(last ? 'tour_done' : 'tour_next'),
                        icon: last ? Icons.check_rounded : null,
                        trailing: last ? null : const Icon(Icons.arrow_forward_rounded, size: 18, color: G.onGold),
                        height: Plain.h(40),
                        fontSize: 15,
                        onTap: next),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
    return Stack(children: [
      // पीछे छूने से कुछ न खुले; छूने पर अगला क़दम (परदा लगभग पारदर्शी)
      Positioned.fill(
        child: OpGesture(
          behavior: HitTestBehavior.opaque,
          onTap: next,
          child: CustomPaint(key: const ValueKey('tour_scrim'), painter: SpotlightPainter(r)),
        ),
      ),
      if (r == null)
        Positioned.fill(child: Center(child: bubble))
      else if (below)
        Positioned(left: 0, right: 0, top: (r.bottom + 10).clamp(0, mq.size.height - 140), child: bubble)
      else
        Positioned(left: 0, right: 0, bottom: (mq.size.height - r.top + 10).clamp(0, mq.size.height - 140), child: bubble),
    ]);
  }
}

/// निदेशक 20 दिसं: गहरा परदा — सिर्फ़ जिसकी बात हो रही है वही रोशन, बाकी पूरी स्क्रीन डिम + सुनहरा घेरा
class SpotlightPainter extends CustomPainter {
  SpotlightPainter(this.hole);
  final Rect? hole;
  static const dimColor = Color(0xC7000000);
  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = dimColor;
    final all = Path()..addRect(Offset.zero & size);
    if (hole == null) {
      canvas.drawPath(all, dim);
      return;
    }
    final rr = RRect.fromRectAndRadius(hole!, Radius.circular(Plain.on ? Plain.corner : 14));
    canvas.drawPath(Path.combine(PathOperation.difference, all, Path()..addRRect(rr)), dim);
    if (!Plain.on) canvas.drawRRect(
        rr.inflate(2),
        Paint()
          ..color = C.gold.withValues(alpha: .45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    canvas.drawRRect(
        rr,
        Paint()
          ..color = C.gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5);
  }

  @override
  bool shouldRepaint(SpotlightPainter o) => o.hole != hole;
}
