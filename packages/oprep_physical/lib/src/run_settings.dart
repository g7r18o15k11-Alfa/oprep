// The student's own choices for the running watch. Kept by the host as one small JSON map; unknown or missing values
// fall back to the defaults, so older stored data always loads.

/// How the stopwatch looks.
enum WatchLook { classic, digital, track, racing }

class RunSettings {
  const RunSettings({this.voice = true, this.cheer = true, this.track = false, this.sun = true, this.buzz = true, this.look = WatchLook.classic, this.every = 200});

  /// The distances the runner may choose between.
  static const everyChoices = [100, 200, 400];

  /// The coach speaks about the pace every so many metres: 100 = one of three short lines, 200 = the full line,
  /// 400 = at the end of each lap only.
  final int every;

  /// The coach speaks. Off = silent; everything stays on the screen.
  final bool voice;

  /// Encouragement between the 200 m lines.
  final bool cheer;

  /// Running on a measured 400 m track (see run_track.dart).
  final bool track;

  /// Bright-sunlight screen while running: ink on white.
  final bool sun;

  /// The phone vibrates with every line of the coach.
  final bool buzz;
  final WatchLook look;

  RunSettings copyWith({bool? voice, bool? cheer, bool? track, bool? sun, bool? buzz, WatchLook? look, int? every}) =>
      RunSettings(voice: voice ?? this.voice, cheer: cheer ?? this.cheer, track: track ?? this.track, sun: sun ?? this.sun, buzz: buzz ?? this.buzz, look: look ?? this.look, every: every ?? this.every);

  Map<String, dynamic> toJson() => {'voice': voice, 'cheer': cheer, 'track': track, 'sun': sun, 'buzz': buzz, 'look': look.name, 'every': every};

  factory RunSettings.fromJson(Object? j) {
    if (j is! Map) return const RunSettings();
    return RunSettings(
      voice: j['voice'] != false,
      cheer: j['cheer'] != false,
      track: j['track'] == true,
      sun: j['sun'] != false,
      buzz: j['buzz'] != false,
      look: WatchLook.values.asNameMap()[j['look']] ?? WatchLook.classic,
      every: everyChoices.contains(j['every']) ? j['every'] as int : 200,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RunSettings && other.voice == voice && other.cheer == cheer && other.track == track && other.sun == sun && other.buzz == buzz && other.look == look && other.every == every;
  @override
  int get hashCode => Object.hash(voice, cheer, track, sun, buzz, look, every);
}
