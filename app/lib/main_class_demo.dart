// लाइव क्लास का परख-रूप: केवल emulator पर, ऐप में इसका कोई रास्ता नहीं (tools/tutor/emu_test.py इसे चलाता है)।
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:livekit_client/livekit_client.dart' show RemoteVideoTrack;
import 'package:material_ui/material_ui.dart';

import 'content/repo.dart';
import 'core/theme.dart';
import 'tutor/class_board.dart';
import 'tutor/class_link.dart';
import 'tutor/class_room.dart';

const _host = String.fromEnvironment('CLASS_HOST', defaultValue: '10.0.2.2');
const _topic = 'bihar_gk-1-1';

/// मैं शिक्षक हूँ या छात्र: adb reverse से हर emulator का 127.0.0.1:7071 अपने अलग port पर जाता है,
/// ताकि Android activity दोबारा बनाए तब भी वही भूमिका मिले
Future<Map<String, dynamic>> _who() async {
  final c = HttpClient();
  final r = await (await c.getUrl(Uri.parse('http://127.0.0.1:7071/who'))).close();
  return jsonDecode(await utf8.decodeStream(r)) as Map<String, dynamic>;
}

Future<void> _log(Map<String, Object?> m) async {
  final c = HttpClient();
  final q = await c.postUrl(Uri.parse('http://$_host:7071/log'));
  final d = utf8.encode(jsonEncode(m));
  q.contentLength = d.length;
  q.add(d);
  await (await q.close()).drain<void>();
  c.close();
}

/// बटनों की जगह (असली pixel में), ताकि परखने वाला सच में उँगली की तरह दबाए
Map<String, Object> _rects() {
  final out = <String, Object>{};
  final dpr = WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
  void walk(Element e) {
    final k = e.widget.key;
    final r = e.renderObject;
    if (k is ValueKey<String> && r is RenderBox && r.hasSize && r.attached) {
      final a = r.localToGlobal(Offset.zero) * dpr, b = r.localToGlobal(r.size.bottomRight(Offset.zero)) * dpr;
      out[k.value] = [a.dx.round(), a.dy.round(), b.dx.round(), b.dy.round()];
    }
    e.visitChildren(walk);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(walk);
  return out;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final me = await _who();
    final note = await ContentRepo(const AssetContentSource()).note('sipahi', _topic);
    final pages = classPages(note!.md);
    final link = ClassLink(
      server: Uri.parse('http://$_host:7070'),
      classId: 'demo',
      uid: me['uid'] as String,
      name: me['name'] as String,
      board: ClassBoard(pages: pages.length),
      dev: 'emulator-${me['uid']}'.padRight(20, '0'),
    );
    await link.join();
    if (link.teacher) await link.setMic(true);
    runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: ClassRoom(link: link, title: note.title, teacherName: 'राजेश सर', pages: pages),
    ));
    var last = '';
    link.addListener(() {
      final b = link.board;
      final now = '${b.page}|${b.rough}|${b.face.name}|${b.top}|${b.lines.length}|${link.micAllowed}|${link.ended}|${link.hands.length}';
      if (now == last) return;
      last = now;
      unawaited(_log({'uid': link.uid, 'change': now, 'page': b.page, 'face': b.face.name, 'top': b.top, 'rough': b.rough, 'lines': b.lines.length, 'allowed': link.micAllowed, 'ended': link.ended, 'hands': link.hands.length}));
    });
    // हाल हर सेकंड परखने वाले को: पन्ना, रेखाएँ और सच में पहुँची आवाज़
    Timer.periodic(const Duration(seconds: 1), (_) async {
      num fps = 0, vbytes = 0, w = 0, bytes = 0, energy = 0, lost = 0, packets = 0;
      for (final p in link.others) {
        for (final t in p.audioTrackPublications) {
          for (final s in await t.track?.receiver?.getStats() ?? const []) {
            if (s.type != 'inbound-rtp') continue;
            bytes += s.values['bytesReceived'] as num? ?? 0;
            packets += s.values['packetsReceived'] as num? ?? 0;
            lost += s.values['packetsLost'] as num? ?? 0;
            energy += s.values['totalAudioEnergy'] as num? ?? 0;
          }
        }
      }
      final v = link.teacher ? null : link.faceTrack;
      for (final s in v is RemoteVideoTrack ? await v.receiver?.getStats() ?? const [] : const []) {
        if (s.type != 'inbound-rtp') continue;
        fps = s.values['framesPerSecond'] as num? ?? 0;
        vbytes = s.values['bytesReceived'] as num? ?? 0;
        w = s.values['frameWidth'] as num? ?? 0;
      }
      final b = link.board;
      await _log({
        'uid': link.uid, 'teacher': link.teacher, 'live': link.live, 'ended': link.ended, 'page': b.page, 'face': b.face.name, 'top': b.top, 'span': b.span, 'fps': fps, 'vbytes': vbytes, 'w': w, 'pages': b.pages, 'rough': b.rough,
        'lines': b.lines.length, 'pts': [for (final l in b.lines) ...l.pts], 'mic': link.micOn, 'allowed': link.micAllowed,
        'hands': link.hands.length, 'others': link.others.length, 'bytes': bytes, 'packets': packets, 'lost': lost, 'energy': energy, 'at': _rects(),
      });
    });
  } catch (e, s) {
    await _log({'error': '$e', 'stack': '$s'.split('\n').take(6).join(' | ')});
    rethrow;
  }
}
