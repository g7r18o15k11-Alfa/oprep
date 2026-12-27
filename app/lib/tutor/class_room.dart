import 'package:livekit_client/livekit_client.dart' show VideoTrackRenderer, VideoViewFit;
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../widgets/markdown.dart';
import 'class_board.dart';
import 'class_link.dart';

/// नोट → एक जैसे पन्ने (हर फ़ोन में वही टुकड़े, वही क्रम): नया शीर्षक या ~420 अक्षर पर नया पन्ना
List<List<MdBlock>> classPages(String md) {
  final out = <List<MdBlock>>[];
  var size = 0;
  int weigh(MdBlock b) => switch (b) {
        MdHeading(:final text) => text.length + 30,
        MdPara(:final text) => text.length + 20,
        MdBullet(:final text) => text.length + 20,
        MdQuote(:final text) => text.length + 40,
        MdTable(:final rows) => rows.length * 60,
        _ => 0,
      };
  for (final b in parseMarkdown(md)) {
    if (b is MdRule) continue;
    final w = weigh(b);
    if (out.isEmpty || (size > 0 && size + w > 420) || (b is MdHeading && size > 200)) {
      out.add([]);
      size = 0;
    }
    out.last.add(b);
    size += w;
  }
  return out;
}

const _inks = [0xFFFFD54A, 0xFFFF5A6A, 0xFF4DD0FF];

/// लाइव क्लास: ऊपर शिक्षक का नाम, बीच में सबके फ़ोन पर एक ही पन्ना, नीचे चार-पाँच बड़े बटन।
class ClassRoom extends StatefulWidget {
  const ClassRoom({super.key, required this.link, required this.title, required this.teacherName, required this.pages});
  final ClassLink link;
  final String title, teacherName;
  final List<List<MdBlock>> pages;
  @override
  State<ClassRoom> createState() => _ClassRoomState();
}

class _ClassRoomState extends State<ClassRoom> {
  ClassLink get k => widget.link;
  ClassBoard get b => k.board;
  bool pen = false, hand = false;
  int color = 0, _n = 0;
  InkLine? _line;
  final List<int> _wait = [];
  DateTime _sent = DateTime(2000);

  void _down(Offset o) {
    _line = InkLine('${k.uid}-${DateTime.now().millisecondsSinceEpoch}-${_n++}', _inks[color], 12);
    _add(o);
  }

  void _add(Offset o) {
    final l = _line;
    if (l == null) return;
    _wait.addAll([(o.dx * 4).round().clamp(-400, 4000), (o.dy * 4).round().clamp(-400, 4000)]);
    // हर बिंदु पर अलग संदेश नहीं: ~12 बार प्रति सेकंड
    if (DateTime.now().difference(_sent).inMilliseconds > 80) _flush();
  }

  void _flush() {
    final l = _line;
    if (l == null || _wait.isEmpty) return;
    _sent = DateTime.now();
    k.tell(b.stroke(l, List.of(_wait)));
    _wait.clear();
  }

  void _up() {
    _flush();
    _line = null;
  }

  Widget _btn(String id, IconData icon, String label, VoidCallback? tap, {bool on = false, Color? tint}) {
    final c = tint ?? (on ? const Color(0xFFFFC93C) : const Color(0xFF9FB3D9));
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(
          key: Key(id),
          color: on ? c.withValues(alpha: .22) : const Color(0xFF141C33),
          shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(7), side: BorderSide(color: c.withValues(alpha: tap == null ? .25 : .9))),
          child: InkWell(
            onTap: tap,
            child: SizedBox(
              height: 46,
              child: Opacity(
                opacity: tap == null ? .4 : 1,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(icon, size: 19, color: c),
                  FittedBox(child: Text(label, style: TextStyle(fontSize: 11.5, height: 1.15, fontWeight: FontWeight.w700, color: c))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// पन्ना चौड़ाई भर; जितना हिस्सा शिक्षक को दिखे उतना ही सबको। कलम बंद हो तो शिक्षक उँगली से सरकाए।
  Widget _page() => LayoutBuilder(builder: (context, box) {
        var scale = box.maxWidth / classPageW;
        final span = (box.maxHeight / scale).clamp(60.0, classPageH);
        if (k.teacher) {
          // अपनी स्क्रीन की ऊँचाई बदली (चेहरा बड़ा-छोटा) तो बच्चों को भी बताओ
          if ((span.round() - b.span).abs() > 1) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? k.tell(b.show(span: span.round(), top: b.top.clamp(0, (classPageH - span).round()))) : null);
        } else if (b.span > span) {
          scale = box.maxHeight / b.span;
        }
        return ClipRect(
          child: Stack(children: [
            Positioned(
              left: (box.maxWidth - classPageW * scale) / 2,
              top: -b.top * scale,
              width: classPageW * scale,
              height: classPageH * scale,
              child: FittedBox(child: _sheet(span)),
            ),
          ]),
        );
      });

  double _drag = 0;
  void _scroll(double dy, double span) {
    _drag -= dy;
    if (DateTime.now().difference(_sent).inMilliseconds < 60) return;
    _sent = DateTime.now();
    final y = (b.top + _drag).clamp(0, classPageH - span).round();
    _drag = 0;
    if (y != b.top) k.tell(b.show(top: y));
  }

  Widget _sheet(double span) => MediaQuery(
        // फ़ोन की अपनी अक्षर-नाप यहाँ नहीं लगती, वरना पंक्तियाँ अलग टूटें और रेखा ग़लत शब्द पर दिखे
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling, boldText: false),
        child: SizedBox(
          width: classPageW,
          height: classPageH,
          child: ColoredBox(
            color: b.rough ? const Color(0xFF10251C) : const Color(0xFF0E1428),
            child: Stack(fit: StackFit.expand, children: [
              const Center(
                child: RotatedBox(quarterTurns: 3, child: Text('ALFA ACADEMY', style: TextStyle(fontSize: 54, fontWeight: FontWeight.w900, color: Color(0x12FFFFFF)))),
              ),
              if (!b.rough)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: classPageW - 28,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final x in widget.pages[b.page]) MdBlockView(x)]),
                    ),
                  ),
                ),
              CustomPaint(painter: _InkPainter([for (final l in b.lines) (l, l.pts.length)])),
              if (k.teacher)
                GestureDetector(
                  key: const Key('ink_area'),
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (d) => pen ? _down(d.localPosition) : _drag = 0,
                  onPanUpdate: (d) => pen ? _add(d.localPosition) : _scroll(d.delta.dy, span),
                  onPanEnd: (_) => pen ? _up() : null,
                  onPanCancel: () => pen ? _up() : null,
                ),
            ]),
          ),
        ),
      );

  Widget _face() {
    final t = k.faceTrack;
    return ColoredBox(
      color: Colors.black,
      child: Stack(fit: StackFit.expand, children: [
        if (t != null) VideoTrackRenderer(t, fit: k.backCamera ? VideoViewFit.contain : VideoViewFit.cover),
        // शिक्षक का नाम और हमारा निशान वीडियो पर हमेशा
        Positioned(
          left: 10, bottom: 8,
          child: Text(widget.teacherName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white, shadows: [Shadow(blurRadius: 4)])),
        ),
        const Positioned(right: 10, top: 8, child: Text('ALFA ACADEMY', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0x99FFFFFF), shadows: [Shadow(blurRadius: 3)]))),
      ]),
    );
  }

  Widget _stage() => switch (b.face) {
        Face.hidden => _page(),
        Face.full => _face(),
        Face.quarter => Column(children: [Expanded(child: _face()), Expanded(flex: 3, child: _page())]),
        Face.half => Column(children: [Expanded(child: _face()), Expanded(child: _page())]),
      };

  void _people() => showModalBottomSheet<void>(
        context: context,
        backgroundColor: const Color(0xFF10172B),
        builder: (_) => ListenableBuilder(
          listenable: k,
          builder: (_, _) => ListView(shrinkWrap: true, padding: const EdgeInsets.all(12), children: [
            Row(children: [
              _btn('mute_all', Icons.mic_off, 'सबका माइक बंद', () => k.allowMic('*', false), tint: const Color(0xFFFF6B6B)),
            ]),
            for (final p in k.queue)
              ListTile(
                onLongPress: () => k.kick(p.identity),
                dense: true,
                leading: Icon(k.hands.contains(p.identity) ? Icons.back_hand : Icons.person, color: k.hands.contains(p.identity) ? const Color(0xFFFFC93C) : const Color(0xFF9FB3D9)),
                title: Text(p.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                trailing: Switch(value: k.canSpeak(p), onChanged: (v) => k.allowMic(p.identity, v)),
              ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: k,
        builder: (context, _) {
          if (k.ended) return const Scaffold(body: Center(child: Text('क्लास पूरी हुई', key: Key('ended'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800))));
          final t = k.teacher;
          return Scaffold(
            backgroundColor: const Color(0xFF090D1A),
            body: SafeArea(
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x99FFB300)))),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(widget.teacherName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, height: 1.2, fontWeight: FontWeight.w800, color: Color(0xFFFFE27A))),
                        Text('${widget.title} · OPrep ऐप पर पढ़ा रहे हैं', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: Color(0xFF9FB3D9))),
                      ]),
                    ),
                    Icon(k.weak ? Icons.signal_wifi_bad : Icons.graphic_eq, color: k.weak ? C.red : const Color(0xFF5BE584), size: 20),
                    const SizedBox(width: 6),
                    Text(k.weak ? 'नेट कमज़ोर' : '${k.others.length + 1}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  ]),
                ),
                Expanded(child: _stage()),
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (t) ...[
                      Row(children: [
                        _btn('prev', Icons.chevron_left, 'पीछे', b.rough || b.page == 0 ? null : () => k.tell(b.show(page: b.page - 1))),
                        _btn('pen', Icons.edit, 'कलम', () => setState(() => pen = !pen), on: pen, tint: pen ? Color(_inks[color]) : null),
                        _btn('undo', Icons.undo, 'मिटाओ', b.lines.isEmpty ? null : () => k.tell(b.undo())),
                        _btn('rough', Icons.dashboard, b.rough ? 'नोट' : 'रफ़ पन्ना', () => k.tell(b.show(rough: !b.rough)), on: b.rough),
                        _btn('next', Icons.chevron_right, '${b.page + 1}/${b.pages} आगे', b.rough || b.page + 1 >= b.pages ? null : () => k.tell(b.show(page: b.page + 1))),
                      ]),
                      const SizedBox(height: 6),
                    ],
                    Row(children: [
                      _btn('mic', k.micOn ? Icons.mic : Icons.mic_off, k.micOn ? 'माइक चालू' : 'माइक बंद', k.micAllowed ? () => k.setMic(!k.micOn) : null, on: k.micOn),
                      if (t) ...[
                        _btn('face', Icons.face, const ['चेहरा छिपा', 'चेहरा ¼', 'चेहरा आधा', 'चेहरा पूरा'][b.face.index],
                            () => k.setFace(Face.values[(b.face.index + 1) % Face.values.length]), on: b.face != Face.hidden),
                        _btn('people', Icons.groups, k.hands.isEmpty ? 'बच्चे ${k.others.length}' : '✋ ${k.hands.length}', _people, on: k.hands.isNotEmpty),
                        _btn('end', Icons.call_end, 'क्लास ख़त्म', k.endForAll, tint: const Color(0xFFFF6B6B)),
                      ] else ...[
                        _btn('hand', Icons.back_hand, k.micAllowed ? 'अब बोलिए' : (hand ? 'हाथ उठा है' : 'सवाल पूछना है'), k.micAllowed
                            ? null
                            : () {
                                setState(() => hand = !hand);
                                final want = hand;
                                k.raiseHand(want).catchError((Object _) {
                                  if (mounted && hand == want) setState(() => hand = !want); // सर्वर तक न पहुँचा तो झूठा निशान न रहे
                                });
                              }, on: hand && !k.micAllowed),
                        _btn('leave', Icons.logout, 'बाहर', () => Navigator.maybePop(context), tint: const Color(0xFFFF6B6B)),
                      ],
                    ]),
                  ]),
                ),
              ]),
            ),
          );
        },
      );
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.lines);

  /// (रेखा, तब तक के बिंदु) — वही सूची आगे बढ़ती है, इसलिए गिनती साथ रखी है
  final List<(InkLine, int)> lines;
  @override
  void paint(Canvas canvas, Size size) {
    for (final (l, n) in lines) {
      final p = Paint()
        ..color = Color(l.color)
        ..strokeWidth = l.width / 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (n < 2) continue;
      final path = Path()..moveTo(l.pts[0] / 4, l.pts[1] / 4);
      for (var i = 2; i + 1 < n; i += 2) {
        path.lineTo(l.pts[i] / 4, l.pts[i + 1] / 4);
      }
      if (n == 2) path.lineTo(l.pts[0] / 4 + .1, l.pts[1] / 4);
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(_InkPainter old) {
    if (old.lines.length != lines.length) return true;
    for (var i = 0; i < lines.length; i++) {
      if (!identical(old.lines[i].$1, lines[i].$1) || old.lines[i].$2 != lines[i].$2) return true;
    }
    return false;
  }
}
