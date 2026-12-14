import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import '../media/topic_media.dart';
import 'common.dart';

/// टॉपिक का ऑडियो (इसी स्क्रीन में चलता है, पहली बार डाउनलोड) + वीडियो का बटन। "सब सुनें" (फ़ोन की मशीनी आवाज़) की जगह।
class TopicMediaBar extends StatefulWidget {
  const TopicMediaBar({super.key, required this.entry, this.media});
  final TopicMediaEntry entry;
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
  TopicMedia get _m => widget.media ?? TopicMedia.instance;

  @override
  void dispose() {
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
          ..add(p.onPositionChanged.listen((d) => mounted ? setState(() => _pos = d) : null))
          ..add(p.onDurationChanged.listen((d) => mounted ? setState(() => _dur = d) : null))
          ..add(p.onPlayerComplete.listen((_) => mounted ? setState(() => _st = _St.idle) : null));
      }
      await p.play(DeviceFileSource(f.path));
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
        Wrap(spacing: 8, runSpacing: 6, children: [
          if (e.audio != null)
            TonalBtn(
              _st == _St.loading ? s.t('tm_audio_loading') : (on ? s.t('tm_audio_stop') : s.t('tm_audio')),
              key: const ValueKey('tm_audio'),
              color: C.ol,
              expand: false,
              icon: on ? Icons.pause_rounded : Icons.headphones_rounded,
              onPressed: _toggle,
            ),
          if (e.video != null)
            TonalBtn(s.t('tm_video'),
                key: const ValueKey('tm_video'),
                color: C.gold,
                expand: false,
                icon: Icons.play_circle_rounded,
                onPressed: () => openLink(context, _m.fileUri(e.video!).toString())),
        ]),
        if (_st != _St.idle && e.audio != null) ...[
          const SizedBox(height: 6),
          LinearProgressIndicator(value: frac, minHeight: 4, color: C.ol, backgroundColor: C.line),
        ],
      ]),
    );
  }
}
