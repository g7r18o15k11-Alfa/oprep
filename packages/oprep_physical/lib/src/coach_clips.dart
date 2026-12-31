// The coach's recorded sentences: which clips make up a line, and one WAV out of them.
//
// The clips are found by the text of the finished line itself, not by a second list beside it: the texts of the clips,
// joined, are the line (test/coach_clips_test.dart), so what is heard and what is written cannot drift apart. A line
// with anything that was not recorded gives null, and the phone's own voice reads it.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'run_coach.dart' show speechMs;

/// One clip of a line and the silence put after it; below 0 = so much of the clip's own silence is cut off.
typedef ClipPart = ({String key, String text, int gapMs});

/// [name]: said first by the phone's own voice; it is in no clip.
typedef ClipLine = ({String? name, List<ClipPart> parts});

class CoachClips {
  CoachClips(this.clips, {required this.rate, required this.missing, required this.read});

  /// key → the text it says, its length, and the silence it has itself before and after the voice.
  final Map<String, ({String text, int ms, int pre, int post})> clips;
  final int rate;

  /// How many clips of the list are not recorded yet.
  final int missing;

  /// The WAV file of a clip.
  final Future<ByteData> Function(String key) read;

  /// The clips live in their own package, so only an app that depends on `oprep_coach_voice` carries them; without
  /// it [load] throws and the phone's own voice speaks.
  static const dir = 'packages/oprep_coach_voice/assets/coach';

  /// Throws if there are no clips for [lang].
  static Future<CoachClips> load(String lang, {AssetBundle? bundle}) async {
    final b = bundle ?? rootBundle;
    return fromManifest(await b.loadString('$dir/$lang/manifest.json', cache: false), (k) => b.load('$dir/$lang/$k.wav'));
  }

  static CoachClips fromManifest(String json, Future<ByteData> Function(String key) read) {
    final m = jsonDecode(json) as Map<String, dynamic>;
    return CoachClips(
      {for (final MapEntry(:key, :value) in (m['clips'] as Map<String, dynamic>).entries) key: (text: value['text'] as String, ms: value['ms'] as int, pre: value['pre'] as int? ?? 30, post: value['post'] as int? ?? 40)},
      rate: m['rate'] as int,
      missing: m['missing'] as int,
      read: read,
    );
  }

  /// Silence that is heard after a full stop, a comma, and between two clips of one phrase: from the end of one voice
  /// to the start of the next, whatever silence the clips have themselves.
  static const stopMs = 300, commaMs = 160, joinMs = 80;

  /// The numbers of the countdown ("count_3" …) start one second after each other.
  static const beatMs = 1000;

  /// Silence before the first clip (an earphone may swallow the first moment) and after the last one.
  static const leadMs = 100, tailMs = 60;

  /// Until the player has started.
  static const startMs = 150;

  late final _byText = clips.entries.toList()..sort((a, b) => b.value.text.length - a.value.text.length);

  /// Longest clip first; a shorter one is tried when the rest of the line does not work out.
  List<ClipPart>? _parts(String line, int from) {
    if (from >= line.length) return const [];
    for (final MapEntry(:key, :value) in _byText) {
      final text = value.text;
      if (!line.startsWith(text, from)) continue;
      var end = from + text.length;
      var mark = text[text.length - 1];
      if (end < line.length && '।,!'.contains(line[end])) mark = line[end++];
      if (end < line.length && line[end] != ' ') continue; // in the middle of a word
      final rest = _parts(line, end + 1);
      if (rest == null) continue;
      final gap = rest.isEmpty ? 0 : _gap(value, clips[rest.first.key]!, key.startsWith('count_') ? null : switch (mark) { '।' || '!' => stopMs, ',' => commaMs, _ => joinMs });
      return [(key: key, text: text, gapMs: gap), ...rest];
    }
    return null;
  }

  /// [heard] null = one beat from voice to voice.
  static int _gap(({String text, int ms, int pre, int post}) a, ({String text, int ms, int pre, int post}) b, int? heard) =>
      heard == null ? beatMs + a.pre - a.ms - b.pre : heard - a.post - b.pre;

  static const _word = r'(\p{L}[\p{L}\p{M}\u200C\u200D]*)';

  /// "मनोज, …" at the start of a sentence; "शाबाश मनोज। …"
  static final _calls = [RegExp('(?<=^|। )$_word, ', unicode: true), RegExp('(?<=^शाबाश) $_word(?=[।,])', unicode: true)];

  /// The clips of [line]; null = not everything in it is recorded.
  ClipLine? lineOf(String line) {
    if (_parts(line, 0) case final p?) return (name: null, parts: p);
    for (final call in _calls) {
      for (final m in call.allMatches(line)) {
        if (_parts(line.replaceRange(m.start, m.end, ''), 0) case final p?) return (name: m[1], parts: p);
      }
    }
    return null;
  }

  /// Length of the recording alone (without the name).
  int msOf(ClipLine line) => leadMs + tailMs + line.parts.fold(0, (a, p) => a + clips[p.key]!.ms + p.gapMs);

  /// Length of the whole line; [named] = the phone says the name first.
  int lineMs(ClipLine line, {bool named = true}) =>
      startMs + msOf(line) + (named && line.name != null ? speechMs(line.name!, 'hi') : 0);

  /// All clips of [line] as one WAV file. Throws if one cannot be read.
  Future<Uint8List> wavOf(ClipLine line) async {
    final data = await Future.wait([for (final p in line.parts) read(p.key)]);
    return joinWav([for (final (i, p) in line.parts.indexed) (pcmOf(data[i], rate), p.gapMs)], rate, leadMs: leadMs, tailMs: tailMs);
  }
}

/// The samples of a 16-bit mono WAV file of [rate] Hz.
Uint8List pcmOf(ByteData wav, int rate) {
  String tag(int at) => String.fromCharCodes(wav.buffer.asUint8List(wav.offsetInBytes + at, 4));
  if (wav.lengthInBytes < 44 || tag(0) != 'RIFF' || tag(8) != 'WAVE') throw const FormatException('not a WAV file');
  for (var at = 12; at + 8 <= wav.lengthInBytes;) {
    final size = wav.getUint32(at + 4, Endian.little);
    if (tag(at) == 'fmt ' &&
        (wav.getUint16(at + 8, Endian.little), wav.getUint16(at + 10, Endian.little), wav.getUint32(at + 12, Endian.little), wav.getUint16(at + 22, Endian.little)) != (1, 1, rate, 16)) {
      throw const FormatException('not 16-bit mono PCM of the expected rate');
    }
    if (tag(at) == 'data') return wav.buffer.asUint8List(wav.offsetInBytes + at + 8, size);
    at += 8 + size + size % 2;
  }
  throw const FormatException('no samples');
}

/// 16-bit mono samples one after the other, each followed by its silence, as a WAV file. A gap below 0 cuts the end
/// off, with a fade of 5 ms.
Uint8List joinWav(List<(Uint8List pcm, int gapMs)> parts, int rate, {int leadMs = 0, int tailMs = 0}) {
  int silence(int ms) => rate * ms ~/ 1000 * 2;
  parts = [for (final (pcm, gap) in parts) gap < 0 ? (_cut(pcm, silence(-gap), rate), 0) : (pcm, gap)];
  final size = parts.fold(silence(leadMs) + silence(tailMs), (a, p) => a + p.$1.length + silence(p.$2));
  final out = Uint8List(44 + size), h = ByteData.sublistView(out);
  void tag(int at, String s) => out.setAll(at, s.codeUnits);
  tag(0, 'RIFF');
  h.setUint32(4, 36 + size, Endian.little);
  tag(8, 'WAVEfmt ');
  h.setUint32(16, 16, Endian.little);
  h.setUint16(20, 1, Endian.little);
  h.setUint16(22, 1, Endian.little);
  h.setUint32(24, rate, Endian.little);
  h.setUint32(28, rate * 2, Endian.little);
  h.setUint16(32, 2, Endian.little);
  h.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  h.setUint32(40, size, Endian.little);
  var at = 44 + silence(leadMs);
  for (final (pcm, gap) in parts) {
    out.setAll(at, pcm);
    at += pcm.length + silence(gap);
  }
  return out;
}

Uint8List _cut(Uint8List pcm, int bytes, int rate) {
  final out = Uint8List.fromList(Uint8List.sublistView(pcm, 0, (pcm.length - bytes).clamp(0, pcm.length)));
  final h = ByteData.sublistView(out), n = out.length ~/ 2, fade = (rate ~/ 200).clamp(0, n);
  for (var i = 0; i < fade; i++) {
    final at = (n - 1 - i) * 2;
    h.setInt16(at, h.getInt16(at, Endian.little) * i ~/ fade, Endian.little);
  }
  return out;
}
