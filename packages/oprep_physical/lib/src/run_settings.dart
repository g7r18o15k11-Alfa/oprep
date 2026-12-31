// The student's own choices for the running watch. Kept by the host as one small JSON map; unknown or missing values
// fall back to the defaults, so older stored data always loads.

/// How the stopwatch looks.
enum WatchLook { classic, digital, track, racing }

class RunSettings {
  const RunSettings({this.voice = true, this.cheer = true, this.track = false, this.sun = true, this.look = WatchLook.classic});

  /// The coach speaks. Off = silent; everything stays on the screen.
  final bool voice;

  /// Encouragement between the 200 m lines.
  final bool cheer;

  /// Running on a measured 400 m track (see run_track.dart).
  final bool track;

  /// Bright-sunlight screen while running: ink on white.
  final bool sun;
  final WatchLook look;

  RunSettings copyWith({bool? voice, bool? cheer, bool? track, bool? sun, WatchLook? look}) =>
      RunSettings(voice: voice ?? this.voice, cheer: cheer ?? this.cheer, track: track ?? this.track, sun: sun ?? this.sun, look: look ?? this.look);

  Map<String, dynamic> toJson() => {'voice': voice, 'cheer': cheer, 'track': track, 'sun': sun, 'look': look.name};

  factory RunSettings.fromJson(Object? j) {
    if (j is! Map) return const RunSettings();
    return RunSettings(
      voice: j['voice'] != false,
      cheer: j['cheer'] != false,
      track: j['track'] == true,
      sun: j['sun'] != false,
      look: WatchLook.values.asNameMap()[j['look']] ?? WatchLook.classic,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RunSettings && other.voice == voice && other.cheer == cheer && other.track == track && other.sun == sun && other.look == look;
  @override
  int get hashCode => Object.hash(voice, cheer, track, sun, look);
}
