import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../audio/music_synth.dart';
import 'common.dart';
import 'env.dart';
import 'theme.dart';

/// v0.5.1 (निदेशक: "फ़्लैश कार्ड में म्यूज़िक दीजिए… तेज़ वाले MCQ में कोई म्यूज़िक नहीं"): पढ़ाई-पन्ने का पृष्ठभूमि-संगीत।
/// पन्ना खुलते ही [start], पन्ना छोड़ते ही [stop] (dispose में); 🎵 बटन [toggle] = `progress.studyMusicOn` (याद रहता है)।
/// संगीत code से बना (MusicSynth) — कोई फ़ाइल नहीं; ऐप की "खेल का संगीत" सेटिंग/silent फ़ोन पर GameMusic ख़ुद चुप रहता है।
class StudyMusic {
  StudyMusic(this.env, this.style);
  final ArcadeEnv env;
  final MusicStyle style;

  bool get on => env.progress.studyMusicOn;
  bool get available => env.hooks.music != null;

  void start() {
    if (on) unawaited(env.hooks.music?.start(style, owner: this));
  }

  void stop() => env.hooks.music?.stop(owner: this);

  void toggle() {
    env.progress.studyMusicOn = !on;
    env.commit();
    on ? start() : stop();
  }
}

/// 🎵 / 🔇 — पन्ने के ऊपर-दाएँ
class MusicToggle extends StatelessWidget {
  const MusicToggle({super.key, required this.music, required this.onChanged});
  final StudyMusic music;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) {
    final on = music.on;
    return RoundIcon(
      key: const ValueKey('music_toggle'),
      icon: on ? Icons.music_note_rounded : Icons.music_off_rounded,
      label: music.env.s.t(on ? 'mus.on' : 'mus.off'),
      color: on ? AC.lime : AC.muted,
      bg: Colors.transparent,
      onTap: () {
        music.toggle();
        onChanged();
      },
    );
  }
}
