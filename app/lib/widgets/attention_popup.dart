// v0.3.6 "ध्यान-popup" — किसी भी पन्ने के ऊपर खुलने वाला, न छूटने वाला popup (निदेशक)। आम component: दोस्त का लाइव
// चैलेंज, Coin Loot / साथ-पढ़ाई का न्योता — और आगे "नई भर्ती जिसके आप योग्य हैं" जैसे संदेश भी इसी से।
//
// कैसे इस्तेमाल करें:
//   1) ऐप में एक बार: MaterialApp.builder में `AttentionHost(navigatorKey: navigatorKey, gate: () => st.onboarded, child: …)`
//      (main.dart में लगा है)। gate false = अभी न दिखाएँ (जैसे onboarding चल रहा हो)।
//   2) कहीं से भी: `AttentionQueue.instance.show(AttentionItem(id: 'job:123', title: …, primaryLabel: …, onPrimary: (c) {…}))`।
//      वही id दोबारा = पुराना बदल जाता है (दोहराव नहीं)। `remove(id)` = हटाएँ (दिख रहा हो तो बंद भी हो जाता है)।
//   3) एक समय पर एक ही popup: सबसे ऊँची priority, बराबर हो तो सबसे नया। बंद होते ही अगला।
// बटन: बड़ा primary, छोटा secondary, ऊपर × (बंद = बाद में; कुछ मिटता नहीं), नीचे एक वैकल्पिक link ("और 2 चैलेंज")।
// वैकल्पिक countdown: [remainingMs] 0 होते ही popup अपने-आप बंद ([onExpire])। हर callback popup बंद होने के *बाद* चलता है
// (navigator का साफ़ context मिलता है — नया पन्ना खोलना सुरक्षित)।
import 'package:oprep_style/plain.dart';
import '../core/safe_notifier.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'common.dart';

typedef AttentionAction = FutureOr<void> Function(BuildContext context);

class AttentionItem {
  AttentionItem({
    required this.id,
    required this.title,
    required this.primaryLabel,
    this.body,
    this.leading,
    this.details = const [],
    this.onPrimary,
    this.primaryIcon,
    this.secondaryLabel,
    this.onSecondary,
    this.onClose,
    this.linkLabel,
    this.onLink,
    this.remainingMs,
    this.totalMs,
    this.onExpire,
    this.priority = 0,
    this.accent = C.green,
    this.closeTooltip,
    this.content,
  }) : order = _seq++;
  static int _seq = 0;

  /// पहचान (वही id = वही popup)
  final String id;
  final String title, primaryLabel;
  final String? body, secondaryLabel, linkLabel, closeTooltip;

  /// ऊपर चित्र/अवतार
  final Widget? leading;

  /// छोटी पंक्तियाँ (खेल, विषय, संख्या…)
  final List<Widget> details;
  final IconData? primaryIcon;
  final AttentionAction? onPrimary, onSecondary, onClose, onLink, onExpire;

  /// countdown: बचा समय (ms) और कुल (घेरा भरने को)
  final int Function()? remainingMs;
  final int? totalMs;

  /// ऊँचा पहले (जैसे 2 मिनट वाला लाइव चैलेंज 30, Coin Loot 20, साथ-पढ़ाई 10)
  final int priority;
  final Color accent;

  /// जोड़ने का क्रम (बराबर priority में नया पहले)
  final int order;

  /// अपना पूरा रूप (जैसे गेम-रूप वाला वैकेंसी कार्ड) — दिया हो तो सामान्य Glass-रूप की जगह यही दिखता है।
  /// [close] को 'primary' / 'secondary' / 'link' / 'close' देकर बंद करें (वही callbacks चलते हैं)।
  final Widget Function(BuildContext context, void Function(String result) close)? content;
}

/// popups की कतार (पूरे ऐप में एक)
class AttentionQueue extends ChangeNotifier with SafeNotifier {
  AttentionQueue();
  static AttentionQueue instance = AttentionQueue();

  final Map<String, AttentionItem> _items = {};
  List<AttentionItem> get items => _items.values.toList();
  bool contains(String id) => _items.containsKey(id);

  /// जोड़ें / बदलें
  void show(AttentionItem item) {
    _items[item.id] = item;
    notifyListeners();
  }

  void remove(String id) {
    if (_items.remove(id) != null) notifyListeners();
  }

  void clear() {
    _items.clear();
    notifyListeners();
  }

  /// अगला दिखने वाला
  AttentionItem? get next {
    AttentionItem? best;
    for (final x in _items.values) {
      if (best == null || x.priority > best.priority || (x.priority == best.priority && x.order > best.order)) best = x;
    }
    return best;
  }
}

/// कतार देखकर popup दिखाने वाला (MaterialApp.builder में, Navigator के ऊपर)
class AttentionHost extends StatefulWidget {
  const AttentionHost({super.key, required this.navigatorKey, required this.child, this.gate, this.queue});
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  /// false = अभी नहीं (onboarding आदि)
  final bool Function()? gate;
  final AttentionQueue? queue;
  @override
  State<AttentionHost> createState() => _AttentionHostState();
}

class _AttentionHostState extends State<AttentionHost> {
  AttentionQueue get q => widget.queue ?? AttentionQueue.instance;
  String? _showing;
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    q.addListener(_check);
    _check();
  }

  @override
  void didUpdateWidget(AttentionHost old) {
    super.didUpdateWidget(old);
    _check();
  }

  @override
  void dispose() {
    q.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (_showing != null || _scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) _open();
    });
    // post-frame अपने-आप frame नहीं माँगता — कतार बदली हो पर स्क्रीन स्थिर हो तब भी popup खुले
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _open() async {
    if (_showing != null) return;
    if (!(widget.gate?.call() ?? true)) return;
    final item = q.next;
    final nav = widget.navigatorKey.currentState;
    if (item == null || nav == null) return;
    _showing = item.id;
    final res = await showGeneralDialog<String>(
      context: nav.overlay!.context,
      barrierDismissible: false,
      barrierColor: const Color(0xCC000000),
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (c, a, _, w) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .94, end: 1.0).animate(a), child: w)),
      pageBuilder: (c, _, _) => AttentionPopup(item: item, queue: q),
    );
    _showing = null;
    q.remove(item.id);
    final ctx = widget.navigatorKey.currentContext;
    if (ctx != null && ctx.mounted) {
      final AttentionAction? act = switch (res) {
        'primary' => item.onPrimary,
        'secondary' => item.onSecondary,
        'link' => item.onLink,
        'expired' => item.onExpire,
        'gone' => null,
        _ => item.onClose,
      };
      if (act != null) await act(ctx);
    }
    if (mounted) _check();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// popup का रूप (अलग से भी इस्तेमाल हो सकता है — goldens)
class AttentionPopup extends StatefulWidget {
  const AttentionPopup({super.key, required this.item, this.queue});
  final AttentionItem item;
  final AttentionQueue? queue;
  @override
  State<AttentionPopup> createState() => _AttentionPopupState();
}

class _AttentionPopupState extends State<AttentionPopup> {
  Timer? _t;
  bool _done = false;
  AttentionItem get it => widget.item;

  @override
  void initState() {
    super.initState();
    widget.queue?.addListener(_queueChanged);
    if (it.remainingMs != null) {
      _t = Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (!mounted) return;
        if (it.remainingMs!() <= 0) {
          _close('expired');
        } else {
          setState(() {});
        }
      });
    }
  }

  /// बाहर से हटाया (जैसे न्योता दूसरी जगह स्वीकार/समाप्त) — popup भी बंद
  void _queueChanged() {
    if (!(widget.queue?.contains(it.id) ?? true)) _close('gone');
  }

  void _close(String r) {
    if (_done || !mounted) return;
    _done = true;
    closeOwnPage(context, r);
  }

  @override
  void dispose() {
    _t?.cancel();
    widget.queue?.removeListener(_queueChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    if (it.content != null) {
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Material(
              key: ValueKey('attn_${it.id}'),
              type: MaterialType.transparency,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: SingleChildScrollView(child: it.content!(context, _close))),
            ),
          ),
        ),
      );
    }
    final left = it.remainingMs?.call();
    final secs = left == null ? 0 : (left / 1000).ceil().clamp(0, 99999);
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Material(
            key: ValueKey('attn_${it.id}'),
            type: MaterialType.transparency,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Glass(
                accent: it.accent,
                glow: true,
                solid: true,
                fill: C.card,
                padding: const EdgeInsets.fromLTRB(18, 10, 10, 16),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      key: const ValueKey('attn_close'),
                      tooltip: it.closeTooltip ?? s.t('close'),
                      constraints: BoxConstraints(minWidth: 48, minHeight: Plain.h(48)),
                      onPressed: () => _close('close'),
                      icon: const Icon(Icons.close_rounded, color: C.muted, size: 26),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (it.leading != null || left != null)
                        Center(
                          child: Stack(alignment: Alignment.center, children: [
                            if (left != null && it.totalMs != null)
                              SizedBox(
                                width: 104,
                                height: 104,
                                child: CircularProgressIndicator(value: (left / it.totalMs!).clamp(0.0, 1.0), strokeWidth: 4, color: it.accent, backgroundColor: C.card2),
                              ),
                            ?it.leading,
                          ]),
                        ),
                      if (left != null) ...[
                        const SizedBox(height: 6),
                        Text('${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}', key: const ValueKey('attn_clock'), textAlign: TextAlign.center, style: numStyle(22, color: it.accent)),
                      ],
                      const SizedBox(height: 10),
                      Text(it.title, key: const ValueKey('attn_title'), textAlign: TextAlign.center, style: ts(19, w: FontWeight.w800, h: 1.3)),
                      if (it.body != null) ...[
                        const SizedBox(height: 6),
                        Text(it.body!, textAlign: TextAlign.center, style: ts(14.5, c: C.muted, h: 1.4)),
                      ],
                      if (it.details.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: it.details),
                      ],
                      const SizedBox(height: 18),
                      SizedBox(
                        height: Plain.on ? 36 : 56,
                        child: FilledButton.icon(
                          key: const ValueKey('attn_primary'),
                          style: FilledButton.styleFrom(backgroundColor: it.accent, foregroundColor: C.onAccent, textStyle: ts(Plain.on ? 15 : 18, w: FontWeight.w800), shape: RoundedRectangleBorder(borderRadius: opRadius(16))),
                          onPressed: () => _close('primary'),
                          icon: Icon(it.primaryIcon ?? Icons.check_rounded),
                          label: Text(it.primaryLabel),
                        ),
                      ),
                      if (it.secondaryLabel != null) ...[
                        const SizedBox(height: 6),
                        SizedBox(
                          height: Plain.h(48),
                          child: TextButton(key: const ValueKey('attn_secondary'), onPressed: () => _close('secondary'), child: Text(it.secondaryLabel!, style: ts(15, w: FontWeight.w700, c: C.muted))),
                        ),
                      ],
                      if (it.linkLabel != null)
                        SizedBox(
                          height: Plain.h(44),
                          child: TextButton(
                            key: const ValueKey('attn_link'),
                            onPressed: () => _close('link'),
                            child: Text(it.linkLabel!, style: ts(14.5, w: FontWeight.w800, c: it.accent)),
                          ),
                        ),
                    ]),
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

/// popup की छोटी पंक्ति (चिप): चिह्न + पाठ
class AttentionChip extends StatelessWidget {
  const AttentionChip({super.key, required this.icon, required this.text, this.color = C.muted});
  final IconData icon;
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: C.tint(color, .14), borderRadius: opRadius(20), border: Border.all(color: color.withValues(alpha: .5))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 5),
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13.5, w: FontWeight.w700))),
        ]),
      );
}
