// "अपना ट्रैक नापें": walk a road once, mark start and finish, run there every day.
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../run_tracker.dart';
import '../services.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/game.dart';
import '../widgets/watch_ui.dart';
import 'home_widgets.dart' show PFit, showPSheet;
import 'practice_screen.dart';

typedef MyTrack = ({String name, int meters});

class MeasureScreen extends StatefulWidget {
  const MeasureScreen({super.key, required this.s, this.walked, this.accuracy, this.tracks = const [], this.onStart, this.onEnd, this.onTrack});

  /// A saved track was touched.
  final ValueChanged<MyTrack>? onTrack;
  final PStrings s;

  /// Metres walked since the start mark; null = not started.
  final double? walked;
  final int? accuracy;
  final List<MyTrack> tracks;
  final ValueChanged<int>? onStart;
  final VoidCallback? onEnd;
  @override
  State<MeasureScreen> createState() => _MeasureScreenState();
}

class _MeasureScreenState extends State<MeasureScreen> {
  int _m = 1600;
  PStrings get s => widget.s;

  @override
  Widget build(BuildContext context) {
    final w = widget.walked, left = math.max(0, _m - (w ?? 0).round());
    return themed(Scaffold(
      appBar: pAppBar(context, s.t('mt_title')),
      body: PageBack(
        stadium: true,
        child: SafeArea(
          top: false,
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 8), children: [
                GoldHead(s.t(w == null ? 'mt_dist' : 'mt_walk'), size: 18),
                const SizedBox(height: 8),
                if (w == null) DistanceGrid(s: s, value: _m, onPick: (m) => setState(() => _m = m)),
                const SizedBox(height: 14),
                SizedBox(height: 190, child: CustomPaint(key: const ValueKey('mt_road'), painter: _Road((w ?? 0) / _m), child: Align(
                  alignment: const Alignment(0, -1),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('${(w ?? 0).round()}', style: numStyle(64, color: PC.text.pg).copyWith(height: 1.05, shadows: Plain.on ? null : const [Shadow(color: Color(0xCC000000), offset: Offset(0, 4), blurRadius: 3)])),
                    Text('/ $_m ${s.t('rn_m')}', style: numStyle(20, color: WC.title.pg)),
                  ]),
                ))),
                const SizedBox(height: 10),
                if (w != null && left > 0) Center(child: Text(s.f('mt_left', {'n': '$left'}), style: numStyle(26, color: PC.greenText.pg))),
                const SizedBox(height: 6),
                if (widget.accuracy case final a?) Center(child: Text('${s.t('rd_gps')} ±$a ${s.t('rn_m')}', style: wRow.copyWith(fontSize: 15, color: PC.greenText.pg))),
                Text(s.t('mt_note'), textAlign: TextAlign.center, style: wSmall.copyWith(fontSize: 15, color: PC.text.pg)),
                if (w == null && widget.tracks.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  GoldHead(s.t('mt_saved'), size: 18),
                  const SizedBox(height: 6),
                  for (final (i, t) in widget.tracks.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: LineRow(icon: Icons.route_rounded, color: WC.badges[i % WC.badges.length], label: t.name, height: 46, end: PFit(Text('${t.meters} ${s.t('rn_m')}', style: wRow.copyWith(color: WC.title))), onTap: () => widget.onTrack?.call(t)),
                    ),
                ],
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: ActionBtn(
                  key: const ValueKey('mt_go'),
                  label: s.t(w == null ? 'mt_start' : 'mt_end'),
                  icon: w == null ? Icons.place_rounded : Icons.sports_score_rounded,
                  tone: w == null ? ActTone.gold : ActTone.green,
                  onTap: w == null ? () => widget.onStart?.call(_m) : widget.onEnd),
            ),
          ]),
        ),
      ),
    ));
  }
}

/// Measuring with GPS: marks the start, adds up the walk, keeps the track under a name.
class MeasureFlow extends StatefulWidget {
  const MeasureFlow({super.key, required this.s, required this.source, required this.tracks, required this.onTracks, required this.onUse, this.clock});
  final PStrings s;
  final RunLocationSource source;
  final List<MyTrack> tracks;
  final ValueChanged<List<MyTrack>> onTracks;

  /// Run on this one.
  final ValueChanged<MyTrack> onUse;
  final Duration Function()? clock;
  @override
  State<MeasureFlow> createState() => _MeasureFlowState();
}

class _MeasureFlowState extends State<MeasureFlow> {
  PStrings get s => widget.s;
  late List<MyTrack> _tracks = widget.tracks;
  StreamSubscription<RunFix>? _sub;
  RunTracker? _walk;
  RunFix? _fix;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _listen() async {
    final a = await widget.source.request();
    if (!mounted) return;
    if (a != LocationAccess.granted) {
      pToast(context, s.t(a == LocationAccess.serviceOff ? 'gps_off' : 'perm_denied'));
      return;
    }
    _sub?.cancel();
    _sub = widget.source.fixes(foreground: _walk != null, notificationTitle: s.t('notif_title'), notificationText: s.t('notif_text'), channelName: s.t('notif_channel')).listen((f) {
      _walk?.addFix(f);
      if (mounted) setState(() => _fix = f);
    }, onError: (_) {});
  }

  void _start(int _) {
    final f = _fix;
    if (f == null || f.accuracy > 25) {
      pToast(context, s.t('mt_wait'));
      if (_sub == null) _listen();
      return;
    }
    setState(() => _walk = RunTracker(targetMeters: 100000, clock: widget.clock)
      ..start()
      ..addFix(f));
    _listen();
  }

  Future<void> _end() async {
    final m = _walk!.distance.round();
    if (m < 20) return pToast(context, s.t('mt_short'));
    final name = await showPSheet<String>(context, (_) => _TrackName(s: s, meters: m));
    if (name == null || !mounted) return;
    setState(() {
      _walk = null;
      _tracks = [(name: name, meters: m), ..._tracks];
    });
    widget.onTracks(_tracks);
    _listen();
  }

  Future<void> _open(MyTrack t) async {
    final use = await showPSheet<bool>(
        context,
        (c) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              GoldHead('${t.name} · ${t.meters} ${s.t('rn_m')}', size: 19),
              const SizedBox(height: 14),
              ActionBtn(key: const ValueKey('mt_use'), label: s.t('mt_use'), icon: Icons.directions_run_rounded, tone: ActTone.green, onTap: () => Navigator.of(c).pop(true)),
              const SizedBox(height: 10),
              ActionBtn(key: const ValueKey('mt_del'), label: s.t('mt_del'), icon: Icons.delete_outline_rounded, tone: ActTone.red, onTap: () => Navigator.of(c).pop(false)),
              const SizedBox(height: 8),
            ]));
    if (use == null || !mounted) return;
    if (use) return widget.onUse(t);
    setState(() => _tracks = [for (final x in _tracks) if (!identical(x, t) && x != t) x]);
    widget.onTracks(_tracks);
  }

  @override
  Widget build(BuildContext context) => MeasureScreen(s: s, walked: _walk?.distance, accuracy: _fix?.accuracy.round(), tracks: _tracks, onStart: _start, onEnd: _end, onTrack: _open);
}

class _TrackName extends StatefulWidget {
  const _TrackName({required this.s, required this.meters});
  final PStrings s;
  final int meters;
  @override
  State<_TrackName> createState() => _TrackNameState();
}

class _TrackNameState extends State<_TrackName> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GoldHead('${widget.meters} ${s.t('rn_m')}', size: 26),
      const SizedBox(height: 12),
      TextField(
        key: const ValueKey('mt_name'),
        controller: _name,
        textAlign: TextAlign.center,
        maxLength: 24,
        style: wTitle.copyWith(fontSize: 18, color: PC.text),
        decoration: InputDecoration(labelText: s.t('mt_name'), hintText: s.t('mt_name_hint'), counterText: ''),
      ),
      const SizedBox(height: 14),
      ActionBtn(
          key: const ValueKey('mt_save'),
          label: s.t('mt_save'),
          icon: Icons.check_rounded,
          tone: ActTone.green,
          onTap: () => Navigator.of(context).pop(_name.text.trim().isEmpty ? '${widget.meters} ${s.t('rn_m')}' : _name.text.trim())),
      const SizedBox(height: 8),
    ]);
  }
}

/// A road from the start mark to the flag, with the part already walked in gold.
class _Road extends CustomPainter {
  _Road(this.part);
  final double part;
  @override
  void paint(Canvas c, Size z) {
    final p = Path()
      ..moveTo(26, z.height - 22)
      ..cubicTo(z.width * .36, z.height - 6, z.width * .42, z.height - 66, z.width * .62, z.height - 44)
      ..cubicTo(z.width * .78, z.height - 28, z.width * .82, z.height - 70, z.width - 26, z.height - 62);
    Paint line(Color x, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w
      ..color = x;
    c.drawPath(p.shift(const Offset(0, 5)), line(const Color(0x80000000), 26));
    c.drawPath(p, line(const Color(0xFFE9EDF8), 26));
    c.drawPath(p, line(const Color(0xFF3A4157), 21));
    final m = p.computeMetrics().single, at = m.length * part.clamp(0, 1);
    for (var x = 6.0; x < m.length; x += 22) {
      c.drawPath(m.extractPath(x, x + 10), line(const Color(0x99FFFFFF), 2.5));
    }
    if (part > 0) {
      c.drawPath(m.extractPath(0, at), line(const Color(0x66FFB300), 24));
      c.drawPath(m.extractPath(0, at), line(const Color(0xFFFFB300), 9));
    }
    void mark(Offset o, IconData i, Color k) {
      final t = TextPainter(text: TextSpan(text: String.fromCharCode(i.codePoint), style: TextStyle(fontFamily: i.fontFamily, fontSize: 38, color: k, shadows: const [Shadow(color: Color(0xCC000000), offset: Offset(0, 3), blurRadius: 3)])), textDirection: TextDirection.ltr)..layout();
      t.paint(c, o - Offset(t.width / 2, t.height - 2));
      t.dispose();
    }

    mark(m.getTangentForOffset(0)!.position, Icons.place_rounded, const Color(0xFF3BD07B));
    mark(m.getTangentForOffset(m.length)!.position, Icons.sports_score_rounded, const Color(0xFFFFE27A));
    if (part > 0) mark(m.getTangentForOffset(at)!.position + const Offset(0, 4), Icons.directions_walk_rounded, const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(_Road old) => old.part != part;
}
