import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../logic/sliding_puzzle.dart';
import '../strings.dart';
import 'bz_ui.dart';

/// 3×3 स्लाइडिंग पहेली — टाइल छूने पर फिसलकर ख़ाली जगह में जाती है।
class SlidingGame extends StatefulWidget {
  const SlidingGame({super.key, required this.s, required this.random});
  final BzStrings s;
  final Random random;

  @override
  State<SlidingGame> createState() => SlidingGameState();
}

class SlidingGameState extends State<SlidingGame> {
  late SlidingPuzzle puzzle;

  @override
  void initState() {
    super.initState();
    puzzle = SlidingPuzzle.shuffled(widget.random);
  }

  /// परीक्षण के लिए।
  void debugSet(List<int> tiles) => setState(() => puzzle = SlidingPuzzle(tiles));

  void _tap(int value) {
    if (puzzle.isSolved) return;
    final pos = puzzle.positionOf(value);
    if (puzzle.move(pos)) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final solved = puzzle.isSolved;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s.t('slide_rule'), style: bzSmall),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('${s.t('moves')}: ', style: bzBody.copyWith(color: BzColors.muted)),
        Text('${puzzle.moves}', key: const ValueKey('moves'), style: bzNum(22, color: BzColors.lime)),
      ]),
      const SizedBox(height: 10),
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: AspectRatio(aspectRatio: 1, child: _board(solved)),
        ),
      ),
      const SizedBox(height: 14),
      if (solved)
        BzWinBanner(
          title: s.t('well_done'),
          body: s.f('slide_solved', {'n': puzzle.moves}),
          action: s.t('new_game'),
          onAction: () => setState(() => puzzle = SlidingPuzzle.shuffled(widget.random)),
        )
      else
        BzButton(
          label: s.t('new_game'),
          icon: Icons.shuffle,
          outline: true,
          height: 46,
          onPressed: () => setState(() => puzzle = SlidingPuzzle.shuffled(widget.random)),
        ),
    ]);
  }

  Widget _board(bool solved) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: BzColors.card2,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: solved ? BzColors.green : BzColors.line, width: solved ? 2 : 1),
      ),
      child: LayoutBuilder(builder: (context, c) {
        const gap = 6.0;
        final side = (c.maxWidth - gap * 2) / 3;
        return Stack(children: [
          for (var v = 1; v <= 8; v++) _tile(v, side, gap, solved),
        ]);
      }),
    );
  }

  Widget _tile(int value, double side, double gap, bool solved) {
    final pos = puzzle.positionOf(value);
    final row = pos ~/ 3, col = pos % 3;
    final home = pos == value - 1;
    final movable = puzzle.canMove(pos) && !solved;
    return AnimatedPositioned(
      key: ValueKey('tile_$value'),
      duration: const Duration(milliseconds: 170),
      curve: Curves.easeOutCubic,
      left: col * (side + gap),
      top: row * (side + gap),
      width: side,
      height: side,
      child: GestureDetector(
        onTap: () => _tap(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          decoration: BoxDecoration(
            color: solved ? BzColors.lime : (home ? BzColors.limeDark : BzColors.card),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: solved
                  ? BzColors.lime
                  : home
                      ? BzColors.lime.withValues(alpha: 0.7)
                      : movable
                          ? BzColors.lime.withValues(alpha: 0.4)
                          : BzColors.line,
              width: movable ? 2 : 1,
            ),
            boxShadow: movable
                ? [BoxShadow(color: BzColors.lime.withValues(alpha: 0.10), blurRadius: 12, spreadRadius: 1)]
                : null,
          ),
          alignment: Alignment.center,
          child: Text('$value', style: bzNum(side * 0.38, color: solved ? BzColors.bg : (home ? BzColors.lime : BzColors.text))),
        ),
      ),
    );
  }
}
