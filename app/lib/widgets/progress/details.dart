// प्रगति पन्ने का "पहले डेटा, फिर रास्ता" डिब्बा (निदेशक, 27 दिसं 2026): किसी भी पट्टी को छूते ही वह अपनी जगह पर
// खुलती है, अंदर उसके असली आँकड़े, उनके नीचे एक ही बटन (बचा काम) या "सब पूरा"। सीधे दूसरे पन्ने पर कुछ नहीं भेजता।
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show G;

import '../../core/theme.dart';
import '../fx/fx.dart' show PX;
import '../gfx/game.dart' show GameBtn, GameBtnKind;
import 'pg_charts.dart' show PgT;
import 'sheet.dart' show StatCell, StatCells;

/// डिब्बे की एक पंक्ति: आइकन + पाठ (हुआ = हरा, बाकी = सादा)
class PgLine {
  const PgLine(this.icon, this.text, {this.color});
  final IconData icon;
  final String text;
  final Color? color;
}

/// एक पट्टी के भीतर का डेटा
class PgDetailData {
  const PgDetailData({this.cells = const [], this.coins = false, this.charts = const [], this.lines = const [], this.empty, this.done, this.action, this.actionIcon = Icons.arrow_forward_rounded, this.onAction});

  /// बड़े आँकड़े (नाम, मान, रंग); एक पंक्ति में ज़्यादा से ज़्यादा 3
  final List<(String value, String label, Color color)> cells;
  /// [cells] के मान सिक्कों में हैं
  final bool coins;

  /// चार्ट (आँकड़ों के नीचे, पंक्तियों से ऊपर)
  final List<Widget> charts;
  final List<PgLine> lines;

  /// अभी कुछ नहीं हुआ: साफ़ वाक्य (आँकड़ों की जगह)
  final String? empty;

  /// सब पूरा: बटन की जगह हरा वाक्य
  final String? done;
  final String? action;
  final IconData actionIcon;
  final VoidCallback? onAction;
}

class PgDetail extends StatelessWidget {
  const PgDetail({super.key, required this.id, required this.color, required this.d});
  final String id;
  final Color color;
  final PgDetailData d;

  @override
  Widget build(BuildContext context) {
    Widget line(PgLine l) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 1.5), child: Icon(l.icon, size: 14, color: l.color ?? C.muted)),
        const SizedBox(width: 6),
        Expanded(child: Text(l.text, style: const TextStyle(fontFamily: 'Mukta', fontSize: PgT.body, fontWeight: FontWeight.w700, color: C.text, height: 1.3))),
      ]),
    );
    return Container(
      key: ValueKey('pgd_$id'),
      margin: const EdgeInsets.fromLTRB(6, 0, 6, 4),
      padding: const EdgeInsets.fromLTRB(9, 8, 9, 8),
      decoration: BoxDecoration(
        color: const Duo(0xFF10162A, 0xFFFFFDF6, 0xFFFFFFFF),
        border: Border(
          left: BorderSide(color: color, width: 2.5),
          right: BorderSide(color: color.withValues(alpha: .35)),
          bottom: BorderSide(color: color.withValues(alpha: .35)),
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (d.empty != null) Text(d.empty!, key: ValueKey('pgd_empty_$id'), style: const TextStyle(fontFamily: 'Mukta', fontSize: 13, fontWeight: FontWeight.w800, color: C.text, height: 1.3)),
        for (var i = 0; i < d.cells.length; i += 3) ...[
          if (i > 0) const SizedBox(height: 5),
          StatCells(gap: 5, cells: [for (final (v, l, c) in d.cells.skip(i).take(3)) StatCell(value: v, label: l, color: c, coin: d.coins)]),
        ],
        ...d.charts,
        for (final l in d.lines) line(l),
        if (d.done != null) ...[
          const SizedBox(height: 8),
          Row(key: ValueKey('pgd_done_$id'), mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.verified_rounded, size: 17, color: PX.easy),
            const SizedBox(width: 6),
            Flexible(child: Text(d.done!, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Mukta', fontSize: 13, fontWeight: FontWeight.w800, color: G.readable(PX.easy), height: 1.25))),
          ]),
        ],
        if (d.action != null) ...[
          PgGo(key: ValueKey('pgd_go_$id'), label: d.action!, icon: d.actionIcon, onTap: d.onAction),
        ],
      ]),
    );
  }
}

/// प्रगति पन्ने का एक ही बटन-नाप (निदेशक, 27 दिसं: "छोटा दीजिए, उसकी हाइट भी कम कीजिए"): दिखने में 28, छूने में 44
class PgGo extends StatelessWidget {
  const PgGo({super.key, required this.label, required this.icon, this.onTap, this.kind = GameBtnKind.gold});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final GameBtnKind kind;
  @override
  Widget build(BuildContext context) => GameBtn(label: label, icon: icon, kind: kind, height: 28, fontSize: 12.5, expand: false, onTap: onTap);
}
