import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';

import 'class_board.dart';
import 'voice_consent.dart';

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
  final VoiceConsent voice = VoiceConsent();

  /// रिकॉर्डर बच्चों की आवाज़ अभी मिलाए या नहीं (शिक्षक के फ़ोन पर)
  bool get mixStudents => voice.mixNow([for (final p in others) if (canSpeak(p)) p.identity]);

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
      ..on<ParticipantDisconnectedEvent>((e) {
        hands.remove(e.participant.identity);
        voice.answer(e.participant.identity, false); // लौटने पर फिर पूछा जाएगा
      })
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
    } else if (m['t'] == 'voice' && teacher && from != null) {
      voice.answer(from, m['ok'] == true);
      notifyListeners();
    } else if (m['t'] == 'rec' && from == _teacherUid) {
      // पहले से चल रही रिकॉर्डिंग की दोबारा सूचना (net लौटने पर) बच्चे का जवाब न मिटाए
      if (m['on'] == true && !voice.recording) voice.start();
      if (m['on'] != true) voice.stop();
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
    if (voice.recording) await _send({'t': 'rec', 'on': true}, to: [who]);
  }

  /// शिक्षक: रिकॉर्डिंग शुरू/बंद; सबके फ़ोन पर लाल निशान और आवाज़ वाला सवाल
  Future<void> setRecording(bool on) async {
    if (!teacher) return;
    on ? voice.start() : voice.stop();
    notifyListeners();
    await _send({'t': 'rec', 'on': on});
  }

  /// बच्चा: "मेरी आवाज़ रिकॉर्डिंग में जाए?" का जवाब, कभी भी बदल सकता है
  Future<void> answerVoice(bool yes) async {
    voice.answer(uid, yes);
    notifyListeners();
    await _send({'t': 'voice', 'ok': yes}, to: [_teacherUid]);
  }

  /// शिक्षक: अपने फ़ोन पर तुरंत, बाकी सब पर उसी पल
  Future<void> tell(Map<String, Object> m) async {
    if (!teacher || !board.apply(m)) return;
    notifyListeners();
    await _send(m);
  }

  bool _back = false;
  bool get backCamera => _back;

  VideoTrack? get faceTrack {
    final Participant? p = teacher ? room.localParticipant : room.remoteParticipants[_teacherUid];
    for (final t in p?.videoTrackPublications ?? const <TrackPublication>[]) {
      if (t.track != null && !t.muted) return t.track as VideoTrack?;
    }
    return null;
  }

  /// चेहरा जितना छोटा दिखे, वीडियो उतना हल्का जाए। छिपा = कैमरा सच में बंद, ख़र्च केवल आवाज़ का।
  static (int w, int h, int fps, int bps) faceSize(Face f, {bool back = false}) => switch (f) {
        // कॉपी/ब्लैकबोर्ड: लिखावट पढ़ी जाए, इसलिए बड़ा चित्र और कम फ़्रेम
        _ when back => (960, 540, 8, 450000),
        Face.full => (640, 360, 15, 350000),
        Face.half => (480, 270, 15, 220000),
        _ => (320, 180, 15, 120000),
      };

  /// शिक्षक: चेहरे का आकार; back = पीछे वाला कैमरा (कॉपी या ब्लैकबोर्ड)
  Future<void> setFace(Face f, {bool? back}) async {
    if (!teacher) return;
    final cam = back ?? _back;
    final same = faceTrack != null && f != Face.hidden && cam == _back && faceSize(f, back: cam) == faceSize(board.face, back: _back);
    _back = cam;
    await tell(board.show(face: f));
    if (same) return;
    final me = room.localParticipant;
    for (final t in [...?me?.videoTrackPublications]) {
      await me?.removePublishedTrack(t.sid);
    }
    if (f != Face.hidden) {
      final (w, h, fps, bps) = faceSize(f, back: cam);
      final track = await LocalVideoTrack.createCameraTrack(CameraCaptureOptions(
        cameraPosition: cam ? CameraPosition.back : CameraPosition.front,
        params: VideoParameters(dimensions: VideoDimensions(w, h), encoding: VideoEncoding(maxFramerate: fps, maxBitrate: bps)),
      ));
      await me?.publishVideoTrack(track,
          publishOptions: VideoPublishOptions(simulcast: false, videoCodec: 'vp8', videoEncoding: VideoEncoding(maxFramerate: fps, maxBitrate: bps)));
    }
    notifyListeners();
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
