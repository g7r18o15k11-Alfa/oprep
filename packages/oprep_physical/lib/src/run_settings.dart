// The student's own choices for the running watch. Kept by the host as one small JSON map; unknown or missing values
// fall back to the defaults, so older stored data always loads.

/// How the stopwatch looks.
enum WatchLook { classic, digital, track, racing }

/// friend = "तू", teasing and loud; coach = "आप", professional, few words. Safety words are the same in both.
enum TalkMode { friend, coach }

class RunSettings {
  const RunSettings({this.voice = true, this.cheer = true, this.track = false, this.sun = true, this.buzz = true, this.look = WatchLook.classic, this.every = 200, this.talk = TalkMode.coach, this.alone = false, this.man});

  /// The distances the runner may choose between.
  static const everyChoices = [100, 200, 400];

  /// The coach speaks about the pace every so many metres: 100 = one of three short lines, 200 = the full line,
  /// 400 = at the end of each lap only.
  final int every;

  final TalkMode talk;

  /// Nobody to catch on the track: the coach speaks of the runner's own time instead.
  final bool alone;

  /// Whose voice coaches: true = a man's, false = a woman's, null = not chosen (a woman's for a man and the other way).
  final bool? man;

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

  RunSettings copyWith({bool? voice, bool? cheer, bool? track, bool? sun, bool? buzz, WatchLook? look, int? every, TalkMode? talk, bool? alone, bool? man}) =>
      RunSettings(voice: voice ?? this.voice, cheer: cheer ?? this.cheer, track: track ?? this.track, sun: sun ?? this.sun, buzz: buzz ?? this.buzz, look: look ?? this.look, every: every ?? this.every, talk: talk ?? this.talk, alone: alone ?? this.alone, man: man ?? this.man);

  Map<String, dynamic> toJson() => {'voice': voice, 'cheer': cheer, 'track': track, 'sun': sun, 'buzz': buzz, 'look': look.name, 'every': every, 'talk': talk.name, 'alone': alone, if (man != null) 'man': man};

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
      talk: TalkMode.values.asNameMap()[j['talk']] ?? TalkMode.coach,
      alone: j['alone'] == true,
      man: j['man'] is bool ? j['man'] as bool : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RunSettings && other.voice == voice && other.cheer == cheer && other.track == track && other.sun == sun && other.buzz == buzz && other.look == look && other.every == every && other.talk == talk && other.alone == alone && other.man == man;
  @override
  int get hashCode => Object.hash(voice, cheer, track, sun, buzz, look, every, talk, alone, man);
}
