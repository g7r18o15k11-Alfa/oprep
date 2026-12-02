/// OPrep ब्रेक ज़ोन — 5 मिनट का आराम: शब्द-सुडोकू, स्लाइडिंग पहेली, आकार मिलाओ,
/// और code से बनी प्राकृतिक आवाज़ें (झरना, बहता पानी, बारिश)।
///
/// मुख्य widget: [BreakZoneScreen]. "1 घंटे में 1 बार" का ताला मुख्य ऐप रखता है।
library;

export 'src/audio/nature_synth.dart' show NatureSound, NatureSynth;
export 'src/audio/sound_player.dart' show NatureSoundPlayer, SynthNatureSoundPlayer;
export 'src/break_zone_screen.dart' show BreakZoneScreen, BreakZoneScreenState, BreakGame;
export 'src/data/word_pairs.dart' show WordPair, hindiPairs, englishPairs, pairsFor;
export 'src/logic/break_timer.dart' show BreakCountdown;
export 'src/logic/shape_match.dart' show ShapeKind, ShapeRound;
export 'src/logic/sliding_puzzle.dart' show SlidingPuzzle;
export 'src/logic/word_sudoku.dart' show WordSudoku;
export 'src/strings.dart' show BzStrings;
