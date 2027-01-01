// "अभी का हाल": what the student runs today, as one of three things they may know. Not knowing is an answer too.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../strings.dart';
import '../theme.dart';
import '../widgets/game.dart';
import '../widgets/watch_faces.dart' show LcdDigits;
import '../widgets/watch_ui.dart';
import 'home_widgets.dart' show PFit;
import 'practice_screen.dart' show LcdBox, metersName;

/// [meters] in [seconds]; seconds null = the distance run in one go.
typedef RunLevel = ({int meters, int? seconds});

class LevelScreen extends StatefulWidget {
  const LevelScreen({super.key, required this.s, required this.onDone, this.actions});
  final PStrings s;

  /// null = "not sure": the first run shows the level.
  final ValueChanged<RunLevel?> onDone;
  final List<Widget>? actions;
  @override
  State<LevelScreen> createState() => _LevelScreenState();
}

class _LevelScreenState extends State<LevelScreen> {
  /// 400, 800, 1600, or 0 = in one go
  int _m = 1600;
  final _sec = {400: 90, 800: 190, 1600: 400};
  int _once = 800;
  PStrings get s => widget.s;

  void _add(int by) {
    HapticFeedback.selectionClick();
    setState(() => _m == 0 ? _once = (_once + by).clamp(100, 42200) : _sec[_m] = (_sec[_m]! + by).clamp(40, 3600));
  }

  @override
  Widget build(BuildContext context) => themed(Scaffold(
        appBar: pAppBar(context, s.t('lv_title'), actions: widget.actions),
        body: PageBack(
          stadium: true,
          child: SafeArea(
            top: false,
            child: Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 26, 16, 8), children: [
                  GoldHead(s.t('lv_ask'), size: 26),
                  const SizedBox(height: 18),
                  for (final row in const [[400, 800], [1600, 0]]) ...[Row(children: [
                    for (final (i, m) in row.indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(child: PlaceBtn(key: ValueKey('lv_$m'), icon: null, label: m == 0 ? s.t('lv_once') : metersName(s, m), on: m == _m, height: 50, onTap: () => setState(() => _m = m))),
                    ],
                  ]), const SizedBox(height: 8)],
                  const SizedBox(height: 18),
                  Row(children: [
                    _pair(s.t(_m == 0 ? 'rn_m' : 'pc_min'), _m == 0 ? 500 : 60),
                    const SizedBox(width: 8),
                    Expanded(
                      child: LcdBox(
                          height: 124,
                          child: _m == 0
                              ? PFit(Text('$_once ${s.t('rn_m')}', style: numStyle(60, color: const Color(0xFF161C12))), alignment: Alignment.center)
                              : LcdDigits(ms: _sec[_m]! * 1000, tenths: false)),
                    ),
                    const SizedBox(width: 8),
                    _pair(s.t(_m == 0 ? 'rn_m' : 'pc_sec'), _m == 0 ? 100 : 5),
                  ]),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: ActionBtn(key: const ValueKey('lv_go'), label: s.t('lv_go'), icon: Icons.arrow_forward_rounded, onTap: () => widget.onDone(_m == 0 ? (meters: _once, seconds: null) : (meters: _m, seconds: _sec[_m]))),
              ),
              Tap(
                key: const ValueKey('lv_unknown'),
                label: s.t('lv_unknown'),
                onTap: () => widget.onDone(null),
                child: SizedBox(height: 50, child: Center(child: PFit(Text(s.t('lv_unknown'), style: wRow.copyWith(fontSize: 16, color: WC.title.pg, decoration: TextDecoration.underline, decorationColor: WC.title.pg)), alignment: Alignment.center))),
              ),
            ]),
          ),
        ),
      ));

  Widget _pair(String label, int by) => Column(children: [
        SquareBtn(icon: Icons.add_rounded, label: '+$by $label', gold: true, onTap: () => _add(by)),
        SizedBox(width: 52, height: 28, child: PFit(Text(_m == 0 ? '$by $label' : label, style: wSmall.copyWith(fontWeight: FontWeight.w700, color: PC.text.pg)), alignment: Alignment.center)),
        SquareBtn(icon: Icons.remove_rounded, label: '-$by $label', gold: true, onTap: () => _add(-by)),
      ]);
}
