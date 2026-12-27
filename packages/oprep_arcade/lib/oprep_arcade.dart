/// OP Arcade for OPrep (ALFA Academy): learning games (Math Gym, Sentence Builder, Vocab
/// Builder) and fun games (Math Dash, Warrior vs Monsters, Math Grid). The host owns coins,
/// levels, unlocks, time limits and storage; this package exposes screens and callbacks.
library;

export 'package:oprep_avatar/oprep_avatar.dart' show WarriorLevel;

export 'src/audio/arcade_sound.dart';
export 'src/audio/game_music.dart';
export 'src/audio/music_synth.dart';
export 'src/audio/oma.dart';
export 'src/audio/sfx_synth.dart' show Sfx, SfxSynth, thumpFor, jingleFor;
export 'src/core/catalog.dart';
export 'src/core/hooks.dart';
export 'src/core/mission.dart';
export 'src/core/models.dart';
export 'src/core/progress.dart';
export 'src/core/rules.dart';
export 'src/drill/drill.dart';
export 'src/drill/drill_sources.dart';
export 'src/drill/engine.dart';
export 'src/drill/match.dart';
export 'src/drill/mcq_prefs.dart';
export 'src/drill/numpad.dart';
export 'src/drill/pace.dart';
export 'src/drill/resume.dart';
export 'src/games/course.dart' show CourseLevel, CourseSpec, MixedSource, wordRainCourse, mathRainCourse;
export 'src/games/drill_play.dart' show DrillPlayConfig, DrillPlayPage, DrillTimerMode;
export 'src/games/practice.dart';
export 'src/kenken/kenken.dart';
export 'src/math/curriculum.dart' show GymTrack, GymLevel, GymSheet, kGymTracks, gymTrack, sheetFacts, sheetPages;
export 'src/math/facts.dart' show MathFact, MathFacts, kDecimalFractions, decimalOf;
export 'src/math/skill.dart';
export 'src/math/tricks.dart';
export 'src/math/values.dart';
export 'src/sentences/sentence_data.dart';
export 'src/sentences/sentence_logic.dart';
export 'src/strings.dart';
export 'src/ui/count_stepper.dart';
export 'src/ui/progress_hue.dart';
export 'src/ui/rough_panel.dart';
export 'src/ui/hub.dart' show ArcadeHome, showArcadeNeedFallback;
export 'src/ui/launcher.dart';
export 'src/ui/theme.dart' show arcadeTheme;
export 'src/vocab/vocab.dart';
export 'src/wordrain/rain_course.dart';
export 'src/wordrain/rain_model.dart';
