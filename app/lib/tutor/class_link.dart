import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';

import 'class_board.dart';

/// सर्वर ने मना किया: no_minutes | wait_teacher | full | teacher_only …
class ClassDenied implements Exception {
  const ClassDenied(this.code);
  final String code;
  @override
  String toString() => 'ClassDenied($code)';
}

/// लाइव क्लास की कड़ी: आवाज़ (WebRTC) + साझा पन्ना (उसी कड़ी का data-रास्ता, अलग Firestore ख़र्च नहीं)।
/// शिक्षक का संदेश ही पन्ना बदलता है; छात्र केवल हाथ उठा सकता है।
class ClassLink extends ChangeNotifier {
  ClassLink({required this.server, required this.classId, required this.uid, required this.name, required this.board});
  final Uri server;
  final String classId, uid, name;
  final ClassBoard board;

  late final Room room = Room(
    roomOptions: const RoomOptions(
      // 24 kbps, बिना दोहरी प्रति: नापा हुआ ~15 MB/घंटा (SDK का अपना डिफ़ॉल्ट संगीत वाला है, उससे कहीं भारी)
      defaultAudioPublishOptions: AudioPublishOptions(encoding: AudioEncoding(maxBitrate: 24000), dtx: true, red: false),
    ),
  );
  late final EventsListener<RoomEvent> _ev = room.createListener();
  bool teacher = false, ended = false;
  String _teacherUid = '';
  double left = 0;
  final Set<String> hands = {};

  bool get live => room.connectionState == ConnectionState.connected;
  bool get weak => room.connectionState == ConnectionState.reconnecting;
  bool get micAllowed => teacher || (room.localParticipant?.permissions.canPublish ?? false);
  bool get micOn => room.localParticipant?.isMicrophoneEnabled() ?? false;
  Iterable<RemoteParticipant> get others => room.remoteParticipants.values;
  bool canSpeak(RemoteParticipant p) => p.permissions.canPublish;

  Future<Map<String, dynamic>> _post(String path, [Map<String, Object?> body = const {}]) async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final q = await c.postUrl(server.resolve(path));
      q.headers.contentType = ContentType.json;
      q.write(jsonEncode({'class': classId, 'uid': uid, 'name': name, ...body}));
      final r = await q.close().timeout(const Duration(seconds: 15));
      final j = jsonDecode(await utf8.decodeStream(r)) as Map<String, dynamic>;
      if (r.statusCode != 200) throw ClassDenied('${j['err']}');
      return j;
    } finally {
      c.close(force: true);
    }
  }

  Future<void> join() async {
    final j = await _post('/join');
    teacher = j['role'] == 'teacher';
    _teacherUid = '${j['teacher']}';
    left = (j['left'] as num).toDouble();
    _ev
      ..on<DataReceivedEvent>((e) => _onData(e.participant?.identity, ClassBoard.decode(e.data)))
      ..on<ParticipantConnectedEvent>((e) {
        if (teacher) _welcome(e.participant.identity);
      })
      ..on<ParticipantDisconnectedEvent>((e) => hands.remove(e.participant.identity))
      ..on<ParticipantPermissionsUpdatedEvent>((e) async {
        // अनुमति हटते ही माइक भी बंद (सर्वर पहले ही रोक चुका होता है)
        if (e.participant == room.localParticipant && !micAllowed) await room.localParticipant?.setMicrophoneEnabled(false);
        notifyListeners();
      })
      ..on<RoomDisconnectedEvent>((_) {
        ended = true;
        notifyListeners();
      })
      ..on<RoomEvent>((_) => notifyListeners());
    await room.connect('${j['url']}', '${j['token']}');
    notifyListeners();
  }

  void _onData(String? from, Object? m) {
    if (m is! Map) return;
    if (m['t'] == 'hand' && teacher && from != null) {
      m['up'] == true ? hands.add(from) : hands.remove(from);
      notifyListeners();
    } else if (from == _teacherUid && board.apply(m)) {
      notifyListeners();
    }
  }

  Future<void> _send(Map<String, Object?> m, {List<String>? to}) async =>
      room.localParticipant?.publishData(ClassBoard.encode(m), reliable: true, destinationIdentities: to);

  Future<void> _welcome(String who) async {
    for (final m in board.snapshot()) {
      await _send(m, to: [who]);
    }
  }

  /// शिक्षक: अपने फ़ोन पर तुरंत, बाकी सब पर उसी पल
  Future<void> tell(Map<String, Object> m) async {
    if (!teacher || !board.apply(m)) return;
    notifyListeners();
    await _send(m);
  }

  Future<void> setMic(bool on) async {
    if (on && !micAllowed) return;
    await room.localParticipant?.setMicrophoneEnabled(on);
    notifyListeners();
  }

  Future<void> raiseHand(bool up) => _send({'t': 'hand', 'up': up}, to: [_teacherUid]);

  /// शिक्षक: किसी एक का माइक खोलना/बंद, या who='*' से सबका
  Future<void> allowMic(String who, bool on) async {
    await _post('/mic', {'who': who, 'on': on});
    who == '*' ? hands.clear() : hands.remove(who);
    notifyListeners();
  }

  Future<void> endForAll() => _post('/end');

  @override
  Future<void> dispose() async {
    super.dispose();
    await _ev.dispose();
    await room.disconnect();
    await room.dispose();
  }
}
