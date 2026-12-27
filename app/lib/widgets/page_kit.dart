// साझा "पन्ना-किट" (दौर 2, P एजेंट, 20 दिसं 2026) — जाँच-रिपोर्ट (oprep_audit) की तालिका #2 और #18–21 के लिए।
//
// (1) [AsyncBody] — हर FutureBuilder का एक ही पक्का ढाँचा: लोडिंग (चक्र) / त्रुटि (साफ़ संदेश + तिरछा "दोबारा कोशिश") /
//     ख़ाली (साफ़ संदेश)। असली कारण जिससे यह बना: कई पन्नों में `if (!snap.hasData) return Loading()` था और त्रुटि की
//     कोई शाखा नहीं — सामग्री न खुले (पुराने APK में फ़ाइल नहीं, टूटी फ़ाइल) तो चक्र हमेशा घूमता। ऊपर से future `build`
//     में बनता था, इसलिए हर rebuild पर दोबारा माँगा जाता। यहाँ future State में एक बार बनता है, [timeout] के बाद त्रुटि,
//     और "दोबारा कोशिश" नया future बनाता है। पढ़ाई टैब का `StudyBody` (study.dart) इसी पैटर्न का पहला रूप है।
// (2) [KitHead] / [KitRow] / [KitPanel] / [KitNote] — पुराने बड़े कार्ड वाले पन्नों (सेटिंग, प्रोफ़ाइल, गोपनीयता, पेपर,
//     परीक्षा-जानकारी, योग्यता) का नया कॉम्पैक्ट रूप: साइड पैनल जैसी एक-रंग पट्टियाँ (निदेशक को पसंद), तिरछे कटे कोने,
//     छोटा शीर्षक, ओवल कहीं नहीं।
import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'gfx/game.dart';

/// [load] का नतीजा दिखाए — लोडिंग / त्रुटि + "दोबारा कोशिश" / ख़ाली / [builder]।
/// कुंजियाँ (टेस्ट): `<id>_loading`, `<id>_error`, `<id>_retry`, `<id>_empty`, `<id>_back`।
class AsyncBody<T> extends StatefulWidget {
  const AsyncBody({
    super.key,
    required this.id,
    required this.load,
    required this.builder,
    this.isEmpty,
    this.emptyText,
    this.emptyIcon = Icons.inventory_2_outlined,
    this.errorText,
    this.onBack,
    this.frame,
    this.timeout = const Duration(seconds: 20),
  });

  /// कुंजियों का उपसर्ग
  final String id;
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;

  /// सच = ख़ाली-हालत ([emptyText] के साथ)
  final bool Function(T data)? isEmpty;
  final String? emptyText;
  final IconData emptyIcon;

  /// त्रुटि का उप-पाठ (null = आम "फ़ाइल नहीं मिली…")
  final String? errorText;

  /// त्रुटि/ख़ाली पर "वापस" बटन भी (पूरे-पन्ने वाले रास्ते)
  final VoidCallback? onBack;

  /// लोडिंग/त्रुटि/ख़ाली को किसमें लपेटें (जैसे अपना Scaffold+शीर्ष-पट्टी, जब [builder] ख़ुद पूरा पन्ना देता है)
  final Widget Function(BuildContext context, Widget child)? frame;

  /// इतनी देर में न खुले तो त्रुटि (सामग्री फ़ोन में है — सामान्य हालत में पल भर)
  final Duration? timeout;

  @override
  State<AsyncBody<T>> createState() => AsyncBodyState<T>();
}

class AsyncBodyState<T> extends State<AsyncBody<T>> {
  Future<T>? _f;

  Future<T> _future() {
    final t = widget.timeout;
    return _f ??= t == null ? widget.load() : widget.load().timeout(t);
  }

  /// दोबारा कोशिश — नया future
  void retry() => setState(() => _f = null);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future(),
      builder: (context, snap) {
        Widget wrap(Widget w) => widget.frame == null ? w : widget.frame!(context, w);
        if (snap.hasError) {
          debugPrint('AsyncBody(${widget.id}): ${snap.error}');
          return wrap(AsyncStateCard.error(id: widget.id, text: widget.errorText, onRetry: retry, onBack: widget.onBack));
        }
        if (snap.connectionState != ConnectionState.done) {
          return wrap(Padding(key: ValueKey('${widget.id}_loading'), padding: const EdgeInsets.only(top: 8), child: const Loading()));
        }
        final T data = snap.data as T;
        if (widget.isEmpty?.call(data) ?? false) {
          return wrap(AsyncStateCard.empty(id: widget.id, text: widget.emptyText, icon: widget.emptyIcon, onBack: widget.onBack));
        }
        return widget.builder(context, data);
      },
    );
  }
}

/// त्रुटि (लाल किनार + "दोबारा कोशिश") या ख़ाली (धूसर किनार) का कॉम्पैक्ट तिरछा डिब्बा — ऊपर टिका, कहीं भी रखा जा सके
class AsyncStateCard extends StatelessWidget {
  const AsyncStateCard.error({super.key, required this.id, this.text, required VoidCallback this.onRetry, this.onBack})
      : error = true,
        icon = Icons.cloud_off_rounded;
  const AsyncStateCard.empty({super.key, required this.id, this.text, this.icon = Icons.inventory_2_outlined, this.onBack})
      : error = false,
        onRetry = null;

  final String id;
  final String? text;
  final bool error;
  final IconData icon;
  final VoidCallback? onRetry, onBack;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final edge = error ? G.red : G.line;
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        key: ValueKey(error ? '${id}_error' : '${id}_empty'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: ShapeDecoration(
            shape: ChamferShape(cut: 10, side: BorderSide(color: edge.withValues(alpha: .75), width: 1.4)),
            color: error ? const Duo(0xFF1C1217, 0xFFF1E9ED, 0xFFE6EEFA) : const Duo(0xFF111628, 0xFFFFFDF6, 0xFFFFFFFF),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(icon, color: error ? G.red : G.muted, size: 24),
              const SizedBox(width: 10),
              Expanded(child: Text(s.t(error ? 'pz_err_t' : 'pz_empty_t'), style: ts(16, w: FontWeight.w800, h: 1.25))),
            ]),
            const SizedBox(height: 4),
            Text(text ?? s.t(error ? 'pz_err_s' : 'pz_empty_s'), style: ts(13.5, c: C.muted, h: 1.35)),
            if (onRetry != null) ...[
              const SizedBox(height: 10),
              GameBtn(key: ValueKey('${id}_retry'), label: s.t('aaj_retry'), icon: Icons.refresh_rounded, kind: GameBtnKind.danger, height: 42, onTap: onRetry),
            ],
            if (onBack != null) ...[
              const SizedBox(height: 8),
              GameBtn(key: ValueKey('${id}_back'), label: s.t('aaj_back'), icon: Icons.arrow_back_rounded, kind: GameBtnKind.dark, height: 42, onTap: onBack),
            ],
          ]),
        ),
      ),
    );
  }
}

/// कॉम्पैक्ट खंड-शीर्षक: छोटा सुनहरा तिरछा निशान + पाठ (+ दाएँ गिनती आदि)। ऊँचाई ~30।
class KitHead extends StatelessWidget {
  const KitHead(this.text, {super.key, this.trailing, this.color = G.gold2});
  final String text;
  final Widget? trailing;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 5),
        child: Row(children: [
          if (Duo.golden)
            // लाइट: सुनहरी तिरछी पट्टी पर काला शीर्षक (गहरे पन्ने और हल्के डिब्बे, दोनों पर साफ़)
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(11, 2, 16, 2),
                  decoration: const ShapeDecoration(shape: SlantBorder(slant: 6), gradient: OpLinear(colors: [Duo(0xFFD99A1E, 0xFFD99A1E, 0xFF1457B8), Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8), Duo(0xFFFFE6A3, 0xFFFFE6A3, 0xFF1457B8)])),
                  child: Semantics(
                    header: true,
                    child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w800, c: G.onGold, h: 1.15)),
                  ),
                ),
              ),
            )
          else ...[
          Container(width: 10, height: 14, decoration: ShapeDecoration(shape: const SlantBorder(slant: 4), color: Plain.on ? Plain.green : color)),
          const SizedBox(width: 7),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w800, c: Plain.title(G.lift(color, .35)), h: 1.15)),
            ),
          ),
          ],
          ?trailing,
        ]),
      );
}

/// छोटा चमकदार आइकन-खाना (कटे कोने) — [KitRow] के बाएँ
class KitIcon extends StatelessWidget {
  const KitIcon(this.icon, this.color, {super.key, this.size = 30});
  final IconData icon;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          shape: ChamferShape(cut: 6, side: BorderSide(color: color.withValues(alpha: .55), width: 1)),
          gradient: OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [G.deep(color, .45), G.deep(color, .2)]),
        ),
        child: Icon(icon, size: size * .6, color: G.readable(G.lift(color, .2))),
      );
}

/// साइड पैनल जैसी एक-रंग पट्टी: बाएँ रंगीन किनार · आइकन · शीर्षक (+ छोटी उप-पंक्ति) · दाएँ [trailing] / ›।
/// दिखने में ~40 dp, छूने का क्षेत्र ≥ 44 dp; दायाँ निचला कोना तिरछा कटा। लंबा शीर्षक 2 पंक्ति तक (320 पर भी न कटे)।
class KitRow extends StatelessWidget {
  const KitRow({
    super.key,
    required this.icon,
    required this.title,
    this.sub,
    this.color = G.gold2,
    this.onTap,
    this.trailing,
    this.danger = false,
    this.subLines = 1,
    this.titleLines = 2,
    this.below,
    this.plain = false,
  });
  final IconData icon;
  final String title;
  final String? sub;
  final Color color;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool danger;
  final int subLines, titleLines;

  /// उप-पंक्ति के नीचे छोटा टुकड़ा (टैग आदि)
  final Widget? below;

  /// शीर्षक = वाक्य/अनुच्छेद (हल्का, थोड़ा छोटा) — सूचना-पंक्तियाँ
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final edge = danger ? G.red : color;
    final row = Container(
      constraints: BoxConstraints(minHeight: Plain.h(42)),
      decoration: ShapeDecoration(
        shape: const ChamferShape(cut: 8),
        color: Color.alphaBlend(edge.withValues(alpha: .10), const Duo(0xFF111628, 0xFFFFFDF6, 0xFFFFFFFF)),
      ),
      child: Stack(fit: StackFit.passthrough, children: [
        Positioned(left: 0, top: 0, bottom: 0, child: Container(width: 3, color: edge)),
        Padding(
          padding: const EdgeInsets.fromLTRB(9, 5, 8, 5),
          child: Row(children: [
            KitIcon(icon, edge),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, maxLines: titleLines, overflow: TextOverflow.ellipsis, style: plain ? ts(13.5, c: C.text, h: 1.35) : ts(14.5, w: FontWeight.w700, c: danger ? C.redText : C.text, h: 1.18)),
                if (sub != null) Text(sub!, maxLines: subLines, overflow: TextOverflow.ellipsis, style: ts(12, c: G.muted, h: 1.25)),
                if (below != null) Padding(padding: const EdgeInsets.only(top: 3), child: below!),
              ]),
            ),
            if (trailing != null) ...[const SizedBox(width: 6), trailing!] else if (onTap != null) const Icon(Icons.chevron_right_rounded, color: G.muted, size: 20),
          ]),
        ),
      ]),
    );
    if (onTap == null) return Padding(padding: const EdgeInsets.only(bottom: 4), child: row);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        type: MaterialType.transparency,
        shape: const ChamferShape(cut: 8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: row),
      ),
    );
  }
}

/// switch-समूह का पतला डिब्बा (कटे कोने, पतली किनार)
class KitPanel extends StatelessWidget {
  const KitPanel({super.key, required this.child, this.pad = const EdgeInsets.symmetric(horizontal: 8, vertical: 2), this.edge = G.line});
  final Widget child;
  final EdgeInsets pad;
  final Color edge;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: DecoratedBox(
          decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: edge, width: 1.1)), color: const Duo(0xFF0F1426, 0xFFFFFDF6, 0xFFFFFFFF)),
          child: Padding(padding: pad, child: child),
        ),
      );
}

/// एक पंक्ति की हल्की सूचना (डिब्बा नहीं): आइकन + छोटा धूसर पाठ
class KitNote extends StatelessWidget {
  const KitNote(this.text, {super.key, this.icon = Icons.info_outline_rounded, this.color = G.muted});
  final String text;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 16, color: color.pg)),
          const SizedBox(width: 7),
          Expanded(child: Text(text, style: ts(12.5, c: G.muted.pg, h: 1.35))),
        ]),
      );
}
