import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../theme.dart';
import '../widgets/watch_ui.dart';
import 'home_widgets.dart' show PFit;

/// One entry of the side panel.
typedef PanelItem = ({String id, IconData icon, Color color, String label, VoidCallback open});

/// Slides in from the left; an entry closes it and opens its page.
Future<void> showSidePanel(BuildContext context, {required String title, required String close, required List<PanelItem> items}) async {
  final still = MediaQuery.disableAnimationsOf(context);
  final pick = await showGeneralDialog<PanelItem>(
    context: context,
    barrierDismissible: true,
    barrierLabel: close,
    barrierColor: const Color(0xCC04060C),
    transitionDuration: still ? Duration.zero : const Duration(milliseconds: 200),
    transitionBuilder: (_, a, _, child) => SlideTransition(position: CurvedAnimation(parent: a, curve: Curves.easeOut).drive(Tween(begin: const Offset(-1, 0), end: Offset.zero)), child: child),
    pageBuilder: (c, _, _) => themed(Align(
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: (MediaQuery.sizeOf(c).width * .84).clamp(0.0, 300.0),
        height: double.infinity,
        child: Material(
          type: MaterialType.transparency,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF1B2140, 0xFF1B2140, 0xFFFFFFFF), Duo(0xFF0C1122, 0xFF0C1122, 0xFFFFFFFF)]),
              border: Border(right: BorderSide(color: G.gold2.pg, width: 2)),
            ),
            child: SafeArea(
              child: ListView(key: const ValueKey('rd_panel'), padding: const EdgeInsets.fromLTRB(16, 12, 14, 12), children: [
                Row(children: [
                  Expanded(child: PFit(Text(title, style: wTitle.copyWith(fontSize: 22, color: WC.title.pg)))),
                  Tap(label: close, onTap: () => Navigator.of(c).pop(), child: SizedBox(width: 40, height: 40, child: Icon(Icons.close_rounded, size: 24, color: PC.text.pg))),
                ]),
                const SizedBox(height: 12),
                for (final x in items) ...[
                  LineRow(key: ValueKey('rd_p_${x.id}'), icon: x.icon, color: x.color, label: x.label, end: LineRow.next, line: true, onTap: () => Navigator.of(c).pop(x)),
                  const SizedBox(height: 8),
                ],
              ]),
            ),
          ),
        ),
      ),
    )),
  );
  pick?.open();
}
