import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../drill/match.dart';
import '../strings.dart';
import '../ui/fx.dart';
import '../ui/theme.dart';

/// The question with its blank drawn as a visible "____" box; after an answer the blank is
/// filled (green when right; the right answer in green after a wrong tap too).
class BlankText extends StatelessWidget {
  const BlankText({super.key, required this.text, this.reasoning = false, this.fill, this.style, this.align = TextAlign.center, this.maxLines});
  final String text;
  final bool reasoning;

  /// Word to show inside the blank (null = empty blank).
  final String? fill;
  final TextStyle? style;
  final TextAlign align;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final st = style ?? h2;
    final parts = text.split('____');
    final spans = <InlineSpan>[];
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) spans.addAll(codeSpans(parts[i], reasoning: reasoning) ?? [TextSpan(text: parts[i])]);
      if (i < parts.length - 1) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
              constraints: const BoxConstraints(minWidth: 54),
              decoration: BoxDecoration(
                color: fill == null ? const Duo(0x22C9F24D, 0x224D6407, 0x221457B8) : const Duo(0xFF14361F, 0xFFE5F5EA, 0xFFE6F4EB),
                borderRadius: opRadius(8),
                border: Border(bottom: BorderSide(color: fill == null ? AC.lime : AC.green, width: 3)),
              ),
              child: Text(
                fill ?? ' ',
                textAlign: TextAlign.center,
                style: st.copyWith(color: AC.green, fontWeight: FontWeight.w800, height: 1.25),
              ),
            ),
          ),
        );
      }
    }
    return Text.rich(
      TextSpan(children: spans, style: st),
      textAlign: align,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}

/// Big 0–9 keypad for the number-pad variant (keys answer on press-down).
class NumPadView extends StatelessWidget {
  const NumPadView({super.key, required this.onDigit, required this.onBack, this.enabled = true, this.keyHeight = 54});
  final ValueChanged<int> onDigit;
  final VoidCallback onBack;
  final bool enabled;
  final double keyHeight;

  @override
  Widget build(BuildContext context) {
    Widget key(String label, VoidCallback? f, {Color color = const Duo(0xFF1D2533, 0xFFF4EBD3, 0xFFF3F6FA), Color fg = AC.text, IconData? icon}) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: SizedBox(
          height: keyHeight,
          child: PressButton(
            onDown: enabled ? f : null,
            color: color,
            radius: 14,
            padding: EdgeInsets.zero,
            semanticsLabel: label,
            child: Center(
              child: icon != null ? Icon(icon, color: fg, size: 26) : Text(label, style: numStyle(26, color: fg)),
            ),
          ),
        ),
      ),
    );
    Widget row(List<int> ds) => Row(children: [for (final d in ds) key('$d', () => onDigit(d))]);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row([1, 2, 3]),
        row([4, 5, 6]),
        row([7, 8, 9]),
        Row(
          children: [
            const Expanded(child: SizedBox()),
            key('0', () => onDigit(0)),
            key('⌫', onBack, color: const Duo(0xFF2A2230, 0xFFF4EBD3, 0xFFF3F6FA), fg: AC.orange, icon: Icons.backspace_rounded),
          ],
        ),
      ],
    );
  }
}

/// "जोड़ी मिलाओ": List-I fixed on the left, List-II cards on the right.
///
/// Interaction choice (360 dp): reorderable cards, not line drawing. Lines between two
/// narrow columns of Hindi text cross and hide each other, need precise drags and give no
/// room for a spare item; cards keep every pair on one readable row. Long-press-drag a card
/// onto another to swap them, or tap two cards (accessible alternative).
class MatchBoardView extends StatelessWidget {
  const MatchBoardView({
    super.key,
    required this.spec,
    required this.order,
    required this.lang,
    required this.onSwap,
    this.selected,
    this.onSelect,
    this.results,
    this.locked = false,
    this.rowHeight = 62,
  });
  final MatchSpec spec;

  /// order[slot] = List-II index shown in that slot.
  final List<int> order;
  final String lang;
  final void Function(int a, int b) onSwap;
  final int? selected;
  final ValueChanged<int>? onSelect;

  /// Per-row result after "जाँचें" (null before).
  final List<bool>? results;
  final bool locked;
  final double rowHeight;

  @override
  Widget build(BuildContext context) {
    final s = ArcadeStrings(lang);
    final rows = spec.l1.length;
    final slots = order.length;
    const gap = 8.0;
    final spareTop = rows * rowHeight + (slots > rows ? 26 : 0);
    double topOf(int slot) => slot < rows ? slot * rowHeight : spareTop + (slot - rows) * rowHeight;
    final height = topOf(slots - 1) + rowHeight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                spec.h1 ?? s.t('mt.list1'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tiny.copyWith(color: AC.blue, fontWeight: FontWeight.w800).pg,
              ),
            ),
            const SizedBox(width: gap),
            Expanded(
              child: Text(
                spec.h2 ?? s.t('mt.list2'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tiny.copyWith(color: AC.pink, fontWeight: FontWeight.w800).pg,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, c) {
            final half = (c.maxWidth - gap) / 2;
            return SizedBox(
              height: height,
              child: Stack(
                children: [
                  for (var r = 0; r < rows; r++)
                    Positioned(
                      left: 0,
                      top: topOf(r),
                      width: half,
                      height: rowHeight - 6,
                      child: _Card(label: spec.l1[r].$1, text: spec.l1[r].$2, color: AC.blue, state: _rowState(r)),
                    ),
                  if (slots > rows)
                    Positioned(
                      left: 0,
                      top: rows * rowHeight + 2,
                      right: 0,
                      child: Text(
                        s.t('mt.spare'),
                        textAlign: TextAlign.right,
                        style: tiny.copyWith(color: AC.muted, fontWeight: FontWeight.w800).pg,
                      ),
                    ),
                  for (var slot = 0; slot < slots; slot++)
                    AnimatedPositioned(
                      key: ValueKey('l2-${order[slot]}'),
                      duration: const Duration(milliseconds: 380),
                      curve: Curves.easeOutBack,
                      left: half + gap,
                      top: topOf(slot),
                      width: half,
                      height: rowHeight - 6,
                      child: _slotCard(slot),
                    ),
                  for (var r = 0; r < rows; r++)
                    Positioned(
                      left: half - 6,
                      top: topOf(r) + (rowHeight - 6) / 2 - 10,
                      width: gap + 12,
                      height: 20,
                      child: Icon(
                        results == null ? Icons.drag_indicator_rounded : (results![r] ? Icons.check_circle_rounded : Icons.cancel_rounded),
                        size: 20,
                        color: results == null ? AC.faint : (results![r] ? AC.green : AC.red),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  _CardState _rowState(int r) => results == null ? _CardState.idle : (results![r] ? _CardState.right : _CardState.wrong);

  Widget _slotCard(int slot) {
    final i = order[slot];
    final row = slot < spec.l1.length ? slot : null;
    final st = row != null && results != null ? _rowState(row) : (selected == slot ? _CardState.selected : _CardState.idle);
    final card = _Card(label: spec.l2[i].$1, text: spec.l2[i].$2, color: AC.pink, state: st, spare: row == null);
    if (locked) return card;
    return DragTarget<int>(
      onWillAcceptWithDetails: (d) => d.data != slot,
      onAcceptWithDetails: (d) => onSwap(d.data, slot),
      builder: (context, cand, _) => LongPressDraggable<int>(
        data: slot,
        feedback: Material(
          color: Colors.transparent,
          child: SizedBox(width: 150, height: 52, child: card),
        ),
        childWhenDragging: Opacity(opacity: 0.35, child: card),
        child: OpGesture(
          onTap: () => onSelect?.call(slot),
          child: cand.isNotEmpty
              ? DecoratedBox(
                  decoration: ShapeDecoration(shape: ChamferShape(cut: 10), shadows: const [OpGlow(color: Duo(0x88FF8FC7, 0x88FF8FC7, 0x881457B8), blurRadius: 12)]),
                  child: card,
                )
              : card,
        ),
      ),
    );
  }
}

enum _CardState { idle, selected, right, wrong }

class _Card extends StatelessWidget {
  const _Card({required this.label, required this.text, required this.color, required this.state, this.spare = false});
  final String label;
  final String text;
  final Color color;
  final _CardState state;
  final bool spare;
  @override
  Widget build(BuildContext context) {
    final border = switch (state) {
      _CardState.right => AC.green,
      _CardState.wrong => AC.red,
      _CardState.selected => AC.yellow,
      _CardState.idle => color.withValues(alpha: spare ? 0.3 : 0.55),
    };
    final bg = switch (state) {
      _CardState.right => AC.greenBg,
      _CardState.wrong => AC.redBg,
      _CardState.selected => AC.yellowBg,
      _CardState.idle => spare ? AC.card2 : AC.card,
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
      decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: border, width: state == _CardState.idle ? 1.4 : 2.2)), color: bg,
        
        
        shadows: state == _CardState.right ? const [OpGlow(color: Duo(0x554ADE80, 0x554ADE80, 0x55157A3C), blurRadius: 10)] : null),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.18), shape: BoxShape.circle), // oval-ok: क्रमांक-गोला
            child: Text(
              label,
              maxLines: 1,
              style: tiny.copyWith(color: color, fontWeight: FontWeight.w800, fontSize: label.length > 2 ? 9 : 12),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: small.copyWith(color: AC.text, fontWeight: FontWeight.w700, height: 1.2),
            ),
          ),
        ],
      ),
    );
  }
}
