# oprep_arcade — OP आर्केड

OPrep's arcade (ALFA Academy): six original games that teach. Hindi + English everywhere (`lang: 'hi' | 'en'`).
No image, audio or font assets — all art is drawn with `CustomPainter`, all sound is synthesized in code.

| Game | Kind | Subject | What it teaches |
|---|---|---|---|
| गणित-शाला / **Math Gym** | learning | Maths | 10 tracks (जोड़ … BODMAS + exam tricks), 5–6 levels each: सीखें → अभ्यास → परीक्षा |
| वाक्य बनाओ / **Sentence Builder** | learning | English | 10 grammar levels, 200 sentences with Hindi meanings |
| शब्द-भंडार / **Vocab Builder** | learning | English · Hindi | synonyms, antonyms, one-word, idioms, confusing words, spelling; पर्यायवाची, विलोम, एक शब्द, मुहावरे, वर्तनी |
| गणित दौड़ / **Math Dash** | fun | Maths | endless runner, a question at every hurdle |
| गणित-सुडोकू / **Math Grid** | fun | Reasoning · Maths | KenKen-style 4×4 / 6×6 with + and × cages, unique solution |
| योद्धा बनाम राक्षस / **Warrior vs Monsters** | fun | Maths · GK | turn-based battle vs. आलस / नींद / मोबाइल / डर monsters + 4 bosses |

**The host owns coins, levels, unlocks, the daily fun-time limit and all storage.** The package shows
screens, applies the rules in one tested place (`ArcadeRules`, `LevelRules`) and calls your callbacks.

```dart
import 'package:oprep_arcade/oprep_arcade.dart';
```

---

## 1. `ArcadeHome`

```dart
ArcadeHome(
  lang: 'hi',
  level: LevelSystem.levelFor(wallet.totalEarned),   // WarriorLevel (re-exported from oprep_avatar)
  spendableCoins: wallet.spendable,
  unlocked: wallet.arcadeUnlocked,                   // Set<String> of game ids
  playMinutesToday: arcade.funMinutesToday,          // FUN games only (learning games are study)
  funCapMinutes: null,                               // base cap; default 10 (free) / 60 (Pro)
  bonusMinutesEarned: ArcadeRules.bonusMinutesFor(studyMinutes: today.studyMin, missionItemsDone: today.missionItems),
  progress: arcadeProgress,                          // ArcadeProgress (persist it)
  onProgress: (p) => store.save('arcade', p.toJson()),
  onUnlock: (gameId, price) { /* deduct price (0 for Pro/trial), add to unlocked, setState */ },
  onStartPlay: (gameId, energyCost) async { /* deduct energy; return false to cancel */ return true; },
  onPlayEnded: (gameId, ArcadeResult r) { /* badges, study time if r.countsAsStudy, fun minutes otherwise */ },
  onNeedMore: (ArcadeNeed need) { /* show the app's "study to earn more" popup */ },
  questionSource: weakTopicSource,                   // optional ArcadeQuestionSource (Warrior vs Monsters)
  equipped: wallet.equippedItems, avatarLevel: null, // the player's warrior (oprep_avatar)
  isPro: user.isPro,
  trialAllFree: true,                                // current trial: everything playable without spending
  showProOffer: false,                               // only used by the fallback message
  onEarnCoins: openStudy, onOpenPro: openPro,        // only used by the fallback message
  missionTask: missionPending ? ArcadeMissionTask.forDay(arcadeProgress, DateTime.now()) : null,
  missionDoneToday: false,
)
```

Layout: warrior bust + coins → today's fun-time strip ("आज का खेल-समय: 10 + 5 (पढ़ाई से) मिनट", used/cap bar)
→ optional Pro/trial chip → optional mission card → filter chips
**सभी · गणित · अंग्रेज़ी · हिंदी · तर्कशक्ति | सीखने वाले · मज़ेदार** → game cards → footer
"खेल से सिक्के नहीं मिलते · मज़ेदार खेलों का समय पढ़ाई में नहीं गिना जाता" + "सीखने वाले खेल … पढ़ाई में गिने जाते हैं".

Each card: code-drawn icon, subject chip, kind chip (सीखने वाला / मज़ेदार), short description, status
(खुला · "बस X सिक्के और!" · "🔒 सिल्वर पर खुलेगा" · "X सिक्कों में खोलें" · "आज का समय पूरा"), energy
("15 सिक्के / खेल", "5–10 सिक्के", or "मुफ़्त"), best score (fun) or total stars (learning), and
"पढ़ाई में गिना" for learning games. Prices are coins only — never money.

Filter chips carry keys `ValueKey('arcade_filter_<all|math|english|hindi|reasoning|learning|fun>')`.

### Tap behaviour → callbacks

| Card state | Tap does |
|---|---|
| level too low | `onNeedMore(ArcadeNeed(reason: level, levelNeeded: idx))` |
| coins short for unlock / for one play | `onNeedMore(ArcadeNeed(reason: coins, coinsShort: n))` |
| can unlock | confirm dialog → `onUnlock(gameId, price)` |
| fun game, today's fun time used | `onNeedMore(ArcadeNeed(reason: timeCap))` |
| playable | fun: `onStartPlay(id, energy)` then the game opens · learning: the game opens; each mode charges when started |

**`onNeedMore` is the single hook** for "can't play more". It also fires *after* a fun session that ran out of
time: the current round is finished, the result card says "आज का खेल-समय पूरा — अब पढ़ाई पर चलें", the play is
reported with `timeUp: true`, and when the student leaves the game the hook fires with `reason: timeCap`.
Math Grid shows "आज का खेल-समय पूरा — यह पहेली पूरी कर लें" and allows up to 2 more minutes to finish the current puzzle.
Inside a learning game, a mode the student can't afford fires `onNeedMore(coins, coinsShort)`.

Without `onNeedMore`, a small fallback sheet appears: "सिक्के कम हैं — पढ़ाई करके सिक्के कमाएँ" (+ "बस X सिक्के और
चाहिए") or "आज के 10 मिनट पूरे" + "पढ़ाई करें → +5 मिनट खेल", a **पढ़ाई करें** button (`onEarnCoins`) and, only
with `showProOffer: true`, "या Pro में सारे खेल बिना सिक्कों के" / "Pro में 60 मिनट रोज़" (`onOpenPro`).

---

## 2. Rules (const tables, all tested)

### Catalog — `kArcadeCatalog` in `lib/src/core/catalog.dart`

| Game | id | Kind | Unlock | Energy |
|---|---|---|---|---|
| Math Gym | `math_gym` | learning | Bronze, 150 | learn 5 · practice 5 · test 10 |
| Sentence Builder | `sentence_builder` | learning | Bronze, 150 | learn 5 · practice 5 · test 10 |
| Vocab Builder | `vocab_builder` | learning | Bronze, 150 | learn 5 · practice 5 · test 10 |
| Math Grid | `math_grid` | fun | Silver, 300 | 10 / play |
| Math Dash | `math_dash` | fun | Silver, 300 | 15 / play |
| Warrior vs Monsters | `monster_battle` | fun | Gold, 600 | 20 / play |

Level names/order are oprep_avatar's `WarriorLevel` (Bronze … OP Legend).

### Who pays what — `ArcadeRules`

* **Learning games** (`countsAsStudy = true`): no daily cap; the host adds the minutes to study time / the 4-hour goal.
* **Fun games**: spend energy per play, capped per day, **not** study time.
* **Pro** (`isPro: true`): every game, every mode and every unlock costs **0** coins. Unlock levels still apply.
* **`trialAllFree: true`**: same as Pro for coins (everything playable without spending); fun caps still apply.
* **Mission mode**: learning session is free (0 coins) for everyone until the mission rule is met.
* There is no Pro-only game and no per-game premium gating.

### Fun-time cap — `ArcadeTimeRules`

| | minutes |
|---|---|
| Free base | 10 |
| Bonus | +5 for every 30 min of study **or** every completed mission item |
| Free total, at most | 30 |
| Pro | 60 |

```dart
ArcadeRules.bonusMinutesFor(studyMinutes: 65, missionItemsDone: 1);        // 15
ArcadeRules.funCapMinutes(isPro: false, bonusMinutes: 15);                 // 25
ArcadeRules.funCapMinutes(isPro: true);                                    // 60
ArcadeRules.gate(info, level:, spendable:, unlocked:, funMinutesUsed:, funCapMinutes:, isPro:, trialAllFree:)
//   → GameGate(state: lockedLevel|canUnlock|needCoinsToUnlock|timeCap|needCoinsToPlay|playable, unlockCost, playCost, coinsShort)
ArcadeRules.energyCost(info, mode, isPro:, trialAllFree:, mission:)
```

### Levels, stars, unlock — `LevelRules`

* Pass = accuracy **≥ 80 %** AND average seconds per question **≤ the level's target** (Sentence Builder: accuracy only).
* Stars: pass → ★; ≥ 90 % → ★★; 100 % and ≤ 75 % of the target time → ★★★. Best stars are kept.
* Passing level *n* unlocks *n + 1*.

### Spaced review (in `ArcadeProgress`)

* Math facts (`gym:<track>:<op>|args`) and sentences (`sent:<id>`): a miss comes back in the **next session**
  and leaves the queue after **2 correct answers** (each in a later session).
* Vocab (`voc:<item>`): Leitner boxes 0 → 1 → 2 → out; box *b* is due after *b+1* sessions; a miss → box 0.
* A session is the calendar day the student plays (`ArcadeProgress.beginSession(now)`).

---

## 3. `ArcadeResult`

| field | meaning |
|---|---|
| `gameId`, `score`, `correct`, `wrong` | per play (fun) / per session (learning) |
| `durationSeconds` | active seconds (pauses and background excluded) |
| `isBest` | beat the stored best |
| `countsAsStudy` | `true` for learning games |
| `missionDone` | mission session that met the rule (1 level test or 10 active minutes) |
| `timeUp` | ended because the daily fun time ran out |
| `detail` | e.g. `distance`, `maxStreak` (Dash) · `defeated`, `stageReached`, `won` (Battle) · `size`, `seconds`, `mistakes`, `solved` (Grid) · `activities: [{mode, track/topic, level, correct, total, stars, passed}]` (learning) |

Games never award coins. Use the result for badges, study time and fun minutes.

---

## 4. `ArcadeProgress` — persist it

```dart
final p = ArcadeProgress.fromJson(jsonDecode(stored));   // or ArcadeProgress()
... ArcadeHome(progress: p, onProgress: (p) => save(jsonEncode(p.toJson())))
```

Holds per-track `TrackProgress` (unlocked level, stars per level, tests, questions, correct, totalMs, bestScore),
the review queue, best scores (`best['math_dash']`, `best['math_grid.6']` …), how-to-seen flags and the sound toggle.
Track ids: `gym.<add|sub|mul|div|frac|dec|pct|sqcube|mixed|tricks>`, `sent`, `voc.<en.syn|en.ant|en.ows|en.idm|en.conf|en.spel|hi.par|hi.vil|hi.ek|hi.muh|hi.var>`.

### `MathSkill` (for the fun games)

`MathSkill.fromProgress(progress)` = unlocked Math Gym levels + review facts. `MathQuestionPicker(skill:)`
`.next(difficulty 1..10)` draws from the student's unlocked levels (newer ones more often) and, 25 % of the time,
a fact from the review queue. With no progress it follows a default ladder that ramps with difficulty.
Math Dash raises difficulty with distance; Warrior vs Monsters with the stage. Math Grid suggests 6×6 once
multiplication level 3 is open. `MathSkill` has `toJson/fromJson` if the host wants to pass it around.

---

## 5. Daily mission — `ArcadeMissionTask`

```dart
final task = ArcadeMissionTask.forDay(progress, DateTime.now());
task.gameId; task.trackId; task.level; task.title('hi');   // "गणित-शाला · भिन्न · लेवल 2"
await ArcadeLauncher.openMission(context, task, config);   // free session; result.missionDone when met
```

Rotation: Mon/Thu Math Gym, Tue/Fri Sentence Builder, Wed/Sat Vocab Builder, Sun the weakest game.
Inside the game: the weakest track (lowest accuracy; never-played = 0.5; due reviews make it weaker).
Mission rule: **one level test or 10 active minutes**. Mission sessions open even if the game isn't unlocked yet
(it's study). After the mission is met, further modes in that session follow the normal energy table.

## 6. Opening games directly — `ArcadeLauncher`

```dart
await ArcadeLauncher.open(context, ArcadeGames.mathGym, ArcadeConfig(
  lang: 'hi', level: lvl, spendableCoins: coins, progress: p,
  onStartPlay: (id, cost) async => true, onResult: (id, r) {}, onProgress: save, onNeedMore: popup,
  isPro: false, trialAllFree: true, funSecondsLeft: 600, questionSource: src, equipped: eq));
```

Fun games: one play's energy is spent before opening; `funSecondsLeft <= 0` → `onNeedMore(timeCap)` instead.

## 7. `ArcadeQuestionSource` (Warrior vs Monsters)

```dart
class WeakTopicSource implements ArcadeQuestionSource {
  @override
  Future<List<ArcadeQuestion>> fetch({required int count, required String lang}) async =>
      engine.weakTopicMcqs(count, lang).map((q) => ArcadeQuestion(
          text: q.text, options: q.options, answerIndex: q.answer, explanation: q.explanation, topic: q.topic)).toList();
}
```

2–4 options, unique, non-empty, valid answer index — anything else is dropped (`ArcadeQuestion.isValid`), so flagged
or broken questions never appear. On error or when empty, the built-in math generator takes over. After a wrong
answer the correct one (and the explanation) is shown.

---

## 8. Content

### Math Gym (`kGymTracks`, `lib/src/math/curriculum.dart`)

Each level: **सीखें** (memorise sheet with Sheet / Flashcards / "छुपाओ और बोलो" self-check, or a method card with two
worked examples) → **अभ्यास** (untimed, "संकेत" step hint, steps shown after every answer, e.g.
`7 × 8 = 7 × (10 − 2) = 70 − 14 = 56`) → **परीक्षा** (timed 4-option taps, close distractors: ±a, ±b, swapped digits,
classic mistakes such as left-to-right BODMAS or adding denominators).

| Track | L1 (learn sheet) | L2 | L3 | L4 | L5 |
|---|---|---|---|---|---|
| जोड़ | bonds 10/20/100 | 1-digit | 2d + 2d | 3-digit | 4d + 3d |
| घटाना | from 10/20 | 1-digit | 2d − 2d | 3-digit | 4d − 3d |
| गुणा | tables 2–20 | 1d × 1d | 2d × 1d | 2d × 2d | tables 21–30 · 3d × 1d |
| भाग | division facts | 1-digit divisor (exact) | 2d ÷ 1d (exact) | 3d ÷ 1d (exact) | with remainder |
| भिन्न | fraction ↔ % table | same denominators | different denominators | lowest terms | fraction of a number |
| दशमलव | fraction ↔ decimal table | add | subtract | × whole | × decimal |
| प्रतिशत | % ↔ fraction table | 10/25/50 % | x % of y | % change | reverse % |
| वर्ग-घन | squares & cubes 1–30 | squares 11–30 | cubes 2–15 | √ | ∛ · squares 31–50 |
| मिश्रित | BODMAS | a + b×c | brackets, ÷ | a×b − c×d | longer with brackets |
| तरकीबें | ×11 | ×5 | ×25 | squares ending 5 | near 100 · % shortcuts |

All answers are exact (`IntV`, `FracV` in lowest terms, `DecV` scaled integers, `RemV`, `PctChangeV`) — no floating point.
Every trick is implemented the way a student does it and property-tested against plain multiplication.

### Sentence Builder — word-order rule

* **R1** Tiles are lowercase (except "I", days, months, place names), so the first word is not given away; the capital
  and the final "." / "?" are added automatically to the last tile.
* **R2** The only accepted alternative order is **fronting the final time/place/reason phrase** listed in
  `kMovablePhrases` (yesterday, every day, in the morning, at night, due to rain, all over the world …). Such
  sentences store `front: n` and **both** orders are accepted ("I went to the market yesterday." / "Yesterday I went
  to the market."). Questions never front.
* **R3** Sentences are written so no other order is natural English: no floating adverbs (sometimes, often, here,
  soon, always), no "A and B" pairs, and no subject noun phrase together with a second determiner + noun phrase.
* **R4** Tests enforce it: every tile set rebuilds its exact text; accepted orders are exactly canonical (+ fronted);
  every statement ending in a movable phrase declares `front`; a determiner/floating-word lint; random permutations
  are rejected and the hint points at the first wrong tile.

Semantically absurd swaps (e.g. "I put the table on the book") are not accepted; the "अर्थ देखें" button shows the
intended Hindi meaning. Wrong order → gentle shake + first wrong tile in red + "सब हटाएँ"; correct → synthesized
applause, confetti and the Hindi meaning. Missed sentences go to the review queue.

### Vocab Builder

~307 English and ~305 Hindi items in `lib/src/vocab/vocab_en.dart` / `vocab_hi.dart`, 10 per level (set).
सीखें = flip cards ("याद है / फिर से"), अभ्यास = match-the-pairs board (blank/spelling categories practise as untimed
MCQs), परीक्षा = timed 4-option taps. **`kVocabReviewed = false`: ALFA teachers must review the whole set before public
release** (the screen shows "नमूना सामग्री — ALFA शिक्षकों की जाँच बाकी"). Tests check: no duplicates, the answer is never
a distractor, distractors differ, every item has a Hindi meaning/explanation, and — using our own data as a thesaurus —
no synonym distractor is listed as a synonym and no antonym distractor as an antonym.

---

## 9. Quality

* 3-step how-to card on first open of every game (re-open from the pause menu of fun games).
* Pause on app background (clock, timers, runner); time limits count active time only.
* Haptics: light on correct, medium on wrong (`HapticFeedback`, no permission).
* Sound toggle on every game screen, stored in `ArcadeProgress.soundOn`. Sounds: tap, correct, wrong, jump, stumble,
  knowledge beam, monster whoosh, poof, applause, win, tick — `SfxSynth`, played from memory with `audioplayers`.
* Accessibility: buttons ≥ 44 px (answer tiles ≥ 56 px), no flashing (single soft fades, star twinkle < 0.2 Hz),
  idle animations stop under reduced motion while **timers keep real time** (`AnimationBehavior.preserve`).
* No overflow at 360 × 640 (every golden is rendered at that size and fails on any layout exception).

## 10. Tests and screenshots

```
flutter test                      # 135 tests
flutter test --update-goldens     # regenerate test/goldens/*.png (needs the app's fonts at ../../app/assets/fonts)
```

`math_test` (every track/level × 300 samples: exact answers, ranges, exact division, lowest terms, decimals, percent,
4 unique options, hints; trick property tests; skill picker ramp) · `kenken_test` (unique solution, 60 seeds × 2 sizes) ·
`sentences_test` · `vocab_test` · `rules_test` · `progress_test` · `mission_test` · `strings_test` (hi/en parity) ·
`flows_test` (hub lock/unlock/cap, `onNeedMore` reasons and amounts, fallback, filters, energy, mission, time-up,
Math Gym pass/unlock, Sentence Builder clap) · `golden_test` (30 screens × hi/en).

Screenshots in `test/goldens/` (`hi_*.png`, `en_*.png`, 360×640 @1.5×): `00_hub`, `01_hub_states`, `10_gym_map`,
`11_gym_track`, `12_gym_learn_tables`, `13_gym_hide_say`, `14_gym_practice_hint`, `15_gym_test`, `16_gym_trick`,
`17_gym_progress`, `18_gym_frac_wrong`, `20_sb_levels`, `21_sb_learn`, `22_sb_practice_hint`, `23_sb_correct`,
`24_sb_falling`, `30_vb_home`, `31_vb_learn`, `32_vb_match`, `33_vb_test`, `40_dash_question`, `41_dash_run`,
`50_battle`, `51_battle_beam`, `52_battle_boss_wrong`, `60_grid6`, `61_grid4`, `62_grid_picker`, `70_howto`, `71_result`.
