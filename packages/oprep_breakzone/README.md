# oprep_breakzone — ब्रेक ज़ोन (OPrep v0.2)

Students take a 5-minute break here when they are tired. The screen has three small games and calming nature sounds made in code. A visible countdown runs, and when it ends a card says **"ब्रेक पूरा — चलिए वापस पढ़ाई पर"**.

The director's rules and who handles each one:

| Rule | Who handles it |
|---|---|
| Break zone opens only once per hour, with the warning "अभी X मिनट बाद खुलेगा" | **Host app** (CORE). This package only provides the screen and its callbacks. |
| No coins in the break zone | This package has no coin callbacks at all. |
| Break time does not count as study time | Host app: do not add this time to study time. |
| 5-minute limit, then the "back to study" card | This package (`durationSeconds`, `onFinished`, `onBackToStudy`). |

## Public API (`package:oprep_breakzone/oprep_breakzone.dart`)

```dart
BreakZoneScreen(
  lang: 'hi',                 // 'hi' | 'en'
  durationSeconds: 300,       // default 5 minutes
  onFinished: () {},          // countdown reached 0 (called once). Not called on early close.
  onBackToStudy: () {},       // "पढ़ाई पर लौटें" button on the finish card, or the ✕ in the header.
                              // If null, the screen calls Navigator.maybePop().
  // optional:
  initialGame: BreakGame.wordSudoku,     // wordSudoku | sliding | shapes
  initialSound: NatureSound.waterfall,   // waterfall | stream | rain
  autoPlaySound: true,                   // start the sound as soon as the screen opens
  initialVolume: 0.5,                    // 0..1
  soundPlayer: null,                     // NatureSoundPlayer; default SynthNatureSoundPlayer (audioplayers)
  seed: null,                            // fixed game shuffles (tests/screenshots)
)
```

Typical host use:

```dart
if (!state.breakZoneUnlocked) { toast(context, s.f('break_wait', {'m': state.breakMinutesLeft})); return; }
state.markBreakUsed(DateTime.now());           // record the lock as soon as the screen opens
Navigator.push(context, MaterialPageRoute(builder: (_) => BreakZoneScreen(
  lang: state.lang,
  onFinished: () {},                            // optional, e.g. analytics
  onBackToStudy: () => Navigator.pop(context),
)));
```

Other exports, all pure Dart and testable:
- `WordSudoku`: 4×4 word sudoku (generate, solution count, conflicts, isSolved).
- `SlidingPuzzle`: 3×3 board (`shuffled` gives only solvable boards, `isSolvable`, `move`, `moves`).
- `ShapeRound` / `ShapeKind`: logic for the shape-match game.
- `BreakCountdown`: wall-clock countdown and the `mm:ss` format.
- `NatureSynth` / `NatureSound`: generate WAV bytes (`NatureSynth.wav(sound)`).
- `NatureSoundPlayer` (interface) / `SynthNatureSoundPlayer`.
- `WordPair`, `hindiPairs` (60), `englishPairs` (60), `pairsFor(lang)`.
- `BzStrings`: every text string (hi/en), in `lib/src/strings.dart`.

## The three games

1. **Word Sudoku (शब्द-सुडोकू).** A 4×4 grid built on 4 synonym pairs. Every row, column and 2×2 box must contain each meaning exactly once. Given cells show the **word** in lime, for example "जल". The student fills empty cells with the **synonym**, for example "पानी". So the student must know that जल = पानी, otherwise the same meaning gets repeated and that cell turns red. Each puzzle has exactly one solution, and the word of every meaning appears at least once among the given cells. The "जोड़ियाँ देखें" button reveals the pairs, and the pairs also show after the puzzle is solved. There are 60 standard synonym pairs for Hindi and 60 for English. No word appears twice anywhere in a list, which the tests check.
2. **Sliding puzzle (स्लाइडिंग).** A 3×3 board with tiles 1–8. Only solvable shuffles are produced: the inversion parity is checked, and a BFS over all 181,440 reachable states confirms this in the tests. It has a move counter and a sliding animation. Tiles in their correct place get a lime tint, and tiles that can move get a light lime border.
3. **Shape match (आकार मिलाओ).** Four colourful shapes, drawn with CustomPainter, must be dragged onto matching grey outlines. Students can also tap a shape and then tap its outline. A wrong drop shakes the shape back, and a correct one pops into place with an elastic animation. A new round follows.

## Sounds (no audio files)

`NatureSynth` builds an 8-second loop of 16-bit mono PCM at 22,050 Hz (about 350 KB). It is generated in a separate isolate, kept in memory, and looped with `audioplayers` `BytesSource`.
- **Waterfall (झरना):** brown noise plus low-passed pink noise, with a slow, breath-like swell.
- **Stream (बहता पानी):** a light rustle plus small water "bubbles" (short rising sine chirps).
- **Rain (बारिश):** high hiss, many small drops, and a faint rumble.

The end of the loop is crossfaded into its start (equal-power), so the loop has no click; a test checks the seam. A volume slider is included. The sound stops when the screen closes or the break ends, and it pauses while the app is in the background.

## Tests

```
export PATH=/home/claude/flutter/bin:$PATH
flutter test                                   # 41 tests
flutter test --update-goldens test/screen_test.dart   # regenerate the screenshots
```
The screenshots are in `test/goldens/`: `hi_*` / `en_*` (sudoku, solved, sliding, shapes, finished) and `hi_06_small_phone` (360×640). The tests load fonts from the main app at `/home/claude/oprep/app/assets/fonts`.
