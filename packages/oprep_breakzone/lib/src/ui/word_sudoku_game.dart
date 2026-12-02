import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/word_pairs.dart';
import '../logic/word_sudoku.dart';
import '../strings.dart';
import 'bz_ui.dart';

/// शब्द-सुडोकू खेल (4×4)।
class WordSudokuGame extends StatefulWidget {
  const WordSudokuGame({super.key, required this.s, required this.random});
  final BzStrings s;
  final Random random;

  @override
  State<WordSudokuGame> createState() => WordSudokuGameState();
}

class WordSudokuGameState extends State<WordSudokuGame> {
  late WordSudoku game;
  int? selected;
  bool showPairs = false;

  @override
  void initState() {
    super.initState();
    _new();
  }

  void _new() {
    game = WordSudoku.generate(pairsFor(widget.s.lang), widget.random);
    selected = null;
    showPairs = false;
  }

  /// परीक्षण/screenshot के लिए: एक खाने में अर्थ रखें।
  void debugPlace(int cell, int value) => setState(() => game.place(cell, value));

  /// परीक्षण/screenshot के लिए: खाना चुनें।
  void debugSelect(int? cell) => setState(() => selected = cell);

  void _pick(int v) {
    final i = selected;
    if (i == null || game.isGiven(i)) return;
    setState(() {
      game.place(i, v);
      // अगला ख़ाली खाना अपने-आप चुनें — तेज़ खेल।
      final next = [for (var k = 1; k <= 16; k++) (i + k) % 16].where((j) => game.cells[j] == WordSudoku.empty);
      selected = next.isEmpty ? null : next.first;
      if (game.isSolved) selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final conflicts = game.conflicts();
    final solved = game.isSolved;
    final canPick = selected != null && !game.isGiven(selected!) && !solved;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s.t('sudoku_rule'), style: bzSmall),
      const SizedBox(height: 12),
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: AspectRatio(aspectRatio: 1, child: _grid(conflicts, solved)),
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 22,
        child: conflicts.isNotEmpty
            ? Text(s.t('sudoku_conflict'), textAlign: TextAlign.center, style: bzSmall.copyWith(color: BzColors.redText))
            : null,
      ),
      if (solved) ...[
        BzWinBanner(
          title: s.t('well_done'),
          body: s.t('sudoku_solved'),
          action: s.t('new_game'),
          onAction: () => setState(_new),
        ),
        const SizedBox(height: 12),
        _pairsCard(),
      ] else ...[
        Text(s.t('sudoku_pick'), style: bzSmall.copyWith(color: canPick ? BzColors.text : BzColors.faint)),
        const SizedBox(height: 6),
        Row(children: [
          for (var v = 0; v < 4; v++) ...[
            Expanded(child: _pickButton(v, canPick)),
            const SizedBox(width: 6),
          ],
          SizedBox(
            width: 48,
            height: 48,
            child: IconButton(
              tooltip: s.t('sudoku_clear'),
              onPressed: canPick && game.cells[selected!] != WordSudoku.empty
                  ? () => setState(() => game.clear(selected!))
                  : null,
              icon: const Icon(Icons.backspace_outlined),
              color: BzColors.text,
              disabledColor: BzColors.line,
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: BzButton(
              label: showPairs ? s.t('sudoku_hide') : s.t('sudoku_hint'),
              icon: showPairs ? Icons.visibility_off_outlined : Icons.lightbulb_outline,
              outline: true,
              height: 46,
              onPressed: () => setState(() => showPairs = !showPairs),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: BzButton(
              label: s.t('new_game'),
              icon: Icons.refresh,
              outline: true,
              height: 46,
              onPressed: () => setState(_new),
            ),
          ),
        ]),
        if (showPairs) ...[const SizedBox(height: 10), _pairsCard()],
      ],
    ]);
  }

  Widget _pairsCard() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final p in game.pairs)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: BzColors.card2,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: BzColors.line),
            ),
            child: Text('${p.word} = ${p.synonym}', style: bzBody.copyWith(fontSize: 15)),
          ),
      ],
    );
  }

  Widget _pickButton(int v, bool enabled) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: BzBox(
        onTap: enabled ? () => _pick(v) : null,
        radius: 12,
        color: BzColors.limeDark,
        border: BzColors.lime.withValues(alpha: 0.5),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: SizedBox(
          height: 48,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                game.pairs[v].synonym,
                key: ValueKey('pick_$v'),
                style: bzBody.copyWith(color: BzColors.lime, fontWeight: FontWeight.w800, fontSize: 17),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _grid(Set<int> conflicts, bool solved) {
    const cellGap = 4.0;
    const boxGap = 10.0;
    Widget cell(int i) {
      final given = game.isGiven(i);
      final label = game.labelAt(i);
      final isSel = selected == i;
      final bad = conflicts.contains(i);
      final bg = bad
          ? BzColors.redBg
          : given
              ? BzColors.card
              : solved
                  ? BzColors.greenBg
                  : BzColors.card2;
      final border = bad
          ? BzColors.red
          : isSel
              ? BzColors.lime
              : given
                  ? BzColors.line
                  : const Color(0xFF222938);
      final fg = given ? BzColors.lime : (bad ? BzColors.redText : BzColors.text);
      return GestureDetector(
        key: ValueKey('cell_$i'),
        behavior: HitTestBehavior.opaque,
        onTap: given || solved ? null : () => setState(() => selected = i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border, width: isSel || bad ? 2 : 1),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          child: label == null
              ? null
              : TweenAnimationBuilder<double>(
                  key: ValueKey('lbl_${i}_$label'),
                  tween: Tween(begin: given ? 1 : 0.6, end: 1),
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutBack,
                  builder: (_, sc, child) => Transform.scale(scale: sc, child: child),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: bzBody.copyWith(
                        fontSize: 19,
                        color: fg,
                        fontWeight: given ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  ),
                ),
        ),
      );
    }

    Widget box(int br, int bc) {
      return Expanded(
        child: Column(children: [
          for (var r = 0; r < 2; r++) ...[
            if (r == 1) const SizedBox(height: cellGap),
            Expanded(
              child: Row(children: [
                for (var c = 0; c < 2; c++) ...[
                  if (c == 1) const SizedBox(width: cellGap),
                  Expanded(child: cell((br * 2 + r) * 4 + bc * 2 + c)),
                ],
              ]),
            ),
          ],
        ]),
      );
    }

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: BzColors.bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: solved ? BzColors.green : BzColors.line, width: solved ? 2 : 1),
      ),
      child: Column(children: [
        for (var br = 0; br < 2; br++) ...[
          if (br == 1) const SizedBox(height: boxGap),
          Expanded(
            child: Row(children: [
              box(br, 0),
              const SizedBox(width: boxGap),
              box(br, 1),
            ]),
          ),
        ],
      ]),
    );
  }
}
