import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import '../media/topic_media.dart';
import 'common.dart';
import 'gfx/game.dart';

/// टॉपिक का ऑडियो (इसी स्क्रीन में चलता है, पहली बार डाउनलोड) + वीडियो का बटन। "सब सुनें" (फ़ोन की मशीनी आवाज़) की जगह।
class TopicMediaBar extends StatefulWidget {
  const TopicMediaBar({super.key, required this.entry, this.media, this.topicRef});
  final TopicMediaEntry entry;

  /// 'exam|topicId' — गुरुजी के हिसाब (कितना सुना / वीडियो दबा) के लिए; null = हिसाब नहीं
  final String? topicRef;
  final TopicMedia? media;
  @override
  State<TopicMediaBar> createState() => _TopicMediaBarState();
}

enum _St { idle, loading, playing, paused }

class _TopicMediaBarState extends State<TopicMediaBar> {
  AudioPlayer? _p;
  _St _st = _St.idle;
  Duration _pos = Duration.zero, _dur = Duration.zero;
  final _subs = <StreamSubscription<dynamic>>[];
  Duration _reported = Duration.zero; // इस प्ले में जितना गुरुजी को बताया जा चुका
  bool _counted = false; // इस प्ले की गिनती (audioPlays) हो चुकी
  late final _guru = AppScope.read(context).guru;

  /// जहाँ सुनना छोड़ा था वहीं से ([ReadSpots]); पूरा सुन लिया = अगली बार शुरू से
  late final _spots = AppScope.read(context).spots;
  String get _spot => 'audio|${widget.topicRef ?? widget.entry.audio?.path}';
  int _saved = 0;
  void _keep(Duration at, {bool now = false}) {
    if (!now && (at.inSeconds - _saved).abs() < 3) return;
    _saved = at.inSeconds;
    _spots.put(_spot, '', at.inSeconds, _dur.inSeconds);
  }
  TopicMedia get _m => widget.media ?? TopicMedia.instance;

  @override
  void initState() {
    super.initState();
    _spots;
    _guru; // dispose में context नहीं मिलता — यहीं पकड़ लें
  }

  /// जितना नया सुना गया वह गुरुजी को बताएँ (रुकने/ख़त्म होने/स्क्रीन बंद होने पर)
  void _report({bool completed = false}) {
    final t = widget.topicRef;
    if (t == null) return;
    final d = (_pos - _reported).inSeconds;
    if (d <= 0 && !completed) return;
    _guru.addAudio(t, listenedSec: d < 0 ? 0 : d, completed: completed, newPlay: !_counted);
    _counted = true;
    _reported = _pos;
  }

  @override
  void dispose() {
    if (_st == _St.playing || _st == _St.paused) _report();
    for (final s in _subs) {
      s.cancel();
    }
    _p?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    final s = AppScope.read(context).s;
    final a = widget.entry.audio;
    if (a == null) return;
    if (_st == _St.playing) {
      await _p?.pause();
      _report();
      if (mounted) setState(() => _st = _St.paused);
      return;
    }
    if (_st == _St.paused) {
      await _p?.resume();
      if (mounted) setState(() => _st = _St.playing);
      return;
    }
    if (_st == _St.loading) return;
    setState(() => _st = _St.loading);
    try {
      final f = await _m.audioFile(a);
      final p = _p ??= AudioPlayer();
      if (_subs.isEmpty) {
        _subs
          ..add(p.onPositionChanged.listen((d) {
            if (!mounted) return;
            setState(() => _pos = d);
            _keep(d);
          }))
          ..add(p.onDurationChanged.listen((d) => mounted ? setState(() => _dur = d) : null))
          ..add(p.onPlayerComplete.listen((_) {
            if (_dur > Duration.zero) _pos = _dur;
            _report(completed: true);
            _keep(Duration.zero, now: true);
            _reported = Duration.zero;
            _counted = false;
            if (mounted) setState(() => _st = _St.idle);
          }));
      }
      final at = _spots.read(_spot)?.i ?? 0;
      _reported = Duration(seconds: at); // पहले सुना हुआ दोबारा न गिने
      await p.play(DeviceFileSource(f.path), position: at > 3 ? Duration(seconds: at) : null);
      if (mounted) setState(() => _st = _St.playing);
    } catch (_) {
      if (mounted) {
        setState(() => _st = _St.idle);
        toast(context, s.t('tm_fail'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final e = widget.entry;
    final on = _st == _St.playing;
    final frac = _dur.inMilliseconds > 0 ? (_pos.inMilliseconds / _dur.inMilliseconds).clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // v0.3.9 (निदेशक): दो साफ़ रंगीन बटन — 🎧 ऑडियो (फ़िरोज़ी) · ▶ वीडियो (लाल), एक पंक्ति में
        Row(children: [
          if (e.audio != null)
            Expanded(
              child: GameBtn(
                key: const ValueKey('tm_audio'),
                label: _st == _St.loading ? s.t('tm_audio_loading') : (on ? s.t('tm_audio_stop') : s.t('ol2_audio')),
                kind: GameBtnKind.accent,
                color: G.cyan,
                height: Plain.h(40),
                // दौर 2 (निदेशक): एक ही बटन, केवल "ऑडियो नोट्स" — उसी टॉपिक का पूरा रिकॉर्ड किया ऑडियो
                icon: on ? Icons.pause_rounded : Icons.headphones_rounded,
                onTap: _toggle,
              ),
            ),
          if (e.audio != null && e.video != null) const SizedBox(width: 10),
          if (e.video != null)
            Expanded(
              child: GameBtn(
                key: const ValueKey('tm_video'),
                label: s.t('tm_video_btn'),
                icon: Icons.play_arrow_rounded,
                kind: GameBtnKind.danger,
                height: Plain.h(40),
                onTap: () {
                  final t = widget.topicRef;
                  if (t != null) _guru.addVideoTap(t);
                  openLink(context, _m.fileUri(e.video!).toString());
                },
              ),
            ),
        ]),
        if (_st != _St.idle && e.audio != null) ...[
          const SizedBox(height: 6),
          LinearProgressIndicator(value: frac, minHeight: 4, color: C.ol, backgroundColor: C.line),
        ],
      ]),
    );
  }
}
