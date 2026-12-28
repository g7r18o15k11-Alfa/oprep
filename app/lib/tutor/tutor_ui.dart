// शिक्षक के ग्रुप के पन्नों के छोटे साझा टुकड़े (तीनों थीम, पतली पट्टियाँ, तिरछे किनारे)
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../screens/news.dart' show newsDate;
import '../widgets/common.dart';
import '../widgets/community_ui.dart' show CommSection, CommSheetTitle, showCommSheet;
import '../widgets/gfx/game.dart';
import 'tutor_text.dart';

TextStyle tuText(double size, {Color color = C.hi, FontWeight w = FontWeight.w700, double h = 1.2}) =>
    TextStyle(fontFamily: 'Mukta', fontWeight: w, fontSize: size, color: color, height: h);

const tuSoft = Duo(0xFFA9B2D6, 0xFF555E7A, 0xFF56657A);

/// 75+ हरा, 50+ सुनहरा, नीचे लाल
Color tuMark(int pct) => pct >= 75 ? G.green : (pct >= 50 ? G.orange : G.danger1);

/// "28 दिसं, रात 11:59" की जगह केवल दिन: आज, कल, या तारीख़
String tuDay(AppState st, DateTime d) {
  final n = st.now, x = DateTime(d.year, d.month, d.day).difference(DateTime(n.year, n.month, n.day)).inDays;
  final t = TutorText.of(st);
  return x == 0 ? t.t('d0') : (x == 1 ? t.t('d1') : newsDate(st, d));
}

/// चुनने का छोटा तिरछा बटन: दिखे 32, छूने की जगह 44; चुना हुआ सुनहरा
class TuChip extends StatelessWidget {
  const TuChip(this.label, {super.key, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        label: label,
        excludeSemantics: true,
        child: OpGesture(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 7, side: BorderSide(color: on ? G.gold2 : tuSoft.withValues(alpha: .55), width: on ? 1.4 : 1)),
                gradient: on ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.headGrad) : null,
                color: on ? null : const Duo(0xCC101428, 0xFFFFFDF6, 0xFFFFFFFF),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: tuText(13.5, color: on ? G.onGold : C.hi, h: 1.1))),
              ]),
            ),
          ),
        ),
      );
}

class TuChips<T> extends StatelessWidget {
  const TuChips({super.key, required this.items, required this.value, required this.label, required this.onPick});
  final List<T> items;
  final T? value;
  final String Function(T) label;
  final ValueChanged<T> onPick;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, children: [for (final x in items) TuChip(label(x), key: ValueKey(x), on: x == value, onTap: () => onPick(x))]);
}

/// नाम, अंक की पट्टी, प्रतिशत; छूने पर ब्योरा
class TuBar extends StatelessWidget {
  const TuBar({super.key, required this.name, this.pct, this.note, this.onTap});
  final String name;
  final int? pct;

  /// अंक न हों तो दाईं ओर यह लिखा दिखे
  final String? note;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final p = pct, k = p == null ? tuSoft : tuMark(p);
    return Semantics(
      button: onTap != null,
      label: [name, if (p != null) '$p%', ?note].join(', '),
      excludeSemantics: true,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 5, 8, 5),
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 7, both: false, side: BorderSide(color: k.withValues(alpha: .55))),
                color: const Duo(0xCC101428, 0xFFFFFDF6, 0xFFFFFFFF),
              ),
              child: Row(children: [
                Expanded(flex: 5, child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: tuText(14))),
                const SizedBox(width: 8),
                if (p != null) ...[
                  Expanded(
                    flex: 4,
                    child: Container(
                      height: 7,
                      color: tuSoft.withValues(alpha: .25),
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(widthFactor: (p / 100).clamp(0, 1), heightFactor: 1, child: ColoredBox(color: k)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(width: 42, child: Text('$p%', textAlign: TextAlign.right, style: numStyle(14, color: G.readable(k)))),
                ],
                if (note != null) Padding(padding: const EdgeInsets.only(left: 6), child: Text(note!, style: tuText(12, color: p == null ? G.readable(G.danger1) : tuSoft))),
                if (onTap != null) const Icon(Icons.chevron_right_rounded, size: 20, color: tuSoft),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// तीन संख्याओं की पंक्ति
class TuStats extends StatelessWidget {
  const TuStats(this.items, {super.key});
  final List<(String, String, Color)> items;
  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, x) in items.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: ShapeDecoration(shape: SlantBorder(slant: 7, side: BorderSide(color: x.$3.withValues(alpha: .7), width: 1.2)), color: const Duo(0xCC101428, 0xFFFFFDF6, 0xFFFFFFFF)),
              child: Column(children: [
                Text(x.$1, style: numStyle(18, color: G.readable(x.$3))),
                Text(x.$2, textAlign: TextAlign.center, style: tuText(12, color: tuSoft, w: FontWeight.w600)),
              ]),
            ),
          ),
        ],
      ]);
}

class TuNote extends StatelessWidget {
  const TuNote(this.text, {super.key, this.color = tuSoft, this.center = false, this.card = false});
  final String text;
  final Color color;
  final bool center;

  /// हल्की पट्टी या शीट पर है; नहीं तो सीधे पन्ने पर (लाइट थीम में पन्ना गहरा रहता है, इसलिए `.pg`)
  final bool card;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6), child: Text(text, textAlign: center ? TextAlign.center : null, style: tuText(13, color: card ? color : color.pg, w: FontWeight.w600, h: 1.35)));
}

/// छोटी कड़ी जैसा बटन (हटाएँ, छोड़ें, शिकायत): मुख्य काम से अलग, शांत
class TuLink extends StatelessWidget {
  const TuLink(this.label, {super.key, required this.icon, required this.onTap, this.color = tuSoft});
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: OpGesture(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 17, color: color.pg),
              const SizedBox(width: 6),
              Flexible(child: Text(label, style: tuText(13.5, color: color.pg))),
            ]),
          ),
        ),
      );
}

/// एक चुनने की सूची: ऊपर नाम, नीचे भागों के साथ पट्टियाँ; स्क्रीन के 70% से ऊँची नहीं
Future<T?> tuPick<T>(BuildContext context, String title, List<(String?, T)> items, String Function(T) name, {String Function(T)? sub}) => showCommSheet<T>(
      context,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * .7),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CommSheetTitle(title),
            Flexible(
              child: ListView(padding: const EdgeInsets.fromLTRB(14, 0, 14, 14), shrinkWrap: true, children: [
                for (final (head, x) in items) ...[
                  if (head != null) CommSection(head, color: G.orange),
                  Padding(padding: const EdgeInsets.only(bottom: 4), child: GameStrip(color: G.orange, height: sub == null ? 36 : 42, titleLines: 2, title: name(x), sub: sub?.call(x), onTap: () => Navigator.pop(c, x))),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
