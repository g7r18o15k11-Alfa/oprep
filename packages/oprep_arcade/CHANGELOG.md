## Unreleased (no version bump)

* `PracticeQuestion.recall` (OPrep v0.3.1 integration): recall cards (Essential Kit quick test) play with the short
  fact timer instead of the exam pace; the start page hides the pace picker when a set has no exam-type items.
* Study drills that play like games, all learning (count as study), always open and free:
  शब्द-बारिश / Word Rain (English 15 levels incl. mixed + irregular-verb trainer, हिंदी व्याकरण 5 levels;
  306 + 160 authored gap sentences, checked by a grammar checker for exactly one fitting option; learn card
  before each level; rule book in pause; full sentence spoken via host TTS), गणित-बारिश / Math Rain (Math
  Gym levels as falling answers or number pad) and फ़ास्ट-फ़ायर / Fast-Fire (any deck: rain, monster wave,
  rocket race; options or number pad).
* Generic drill engine: `DrillItem`, `DrillSource`, adapters (`CardDeckSource`, `ClozeSource`,
  `ListDrillSource`, `GymLevelSource`, `PracticeQuestion`), fixed-step streak scoring, adaptive tiers,
  shields per round, easy finish, redemption round, records, spaced mastery, power-ups.
* Game-mode practice for app MCQs: `ArcadePractice.open` (प्रश्न-बारिश, static arena for long/complex items,
  hands-on match board), exam pace × qtype × speed level, `PracticeMode.exam` hands off to the app runner.
* शब्द-बारिश additions: falling sentence-builder (type b) levels from वाक्य बनाओ sentences, with a 3-second
  "शब्द क्रम से चुनो" demo before every type-b round; English comparatives, voice, narration, one-word
  substitution; हिंदी काल and शुद्ध वर्तनी; Hindi titles (English grammar terms with a Hindi gloss).
* `ArcadeStudyHooks` (speech, mistakes, per-question results, mastery, active minutes, decks, exam pace,
  power-ups, question builder, lite effects). Richer synthesized sounds. See INTEGRATION_v2.md.

## 0.1.0

* First version of OP आर्केड for OPrep v0.2 (ALFA Academy).
* Learning games (count as study, no daily cap): गणित-शाला / Math Gym (10 tracks × 5–6 levels, learn → practice →
  test, exam tricks, spaced review, progress), वाक्य बनाओ / Sentence Builder (10 grammar levels, 200 sentences,
  learn cards, relaxed + falling-words test, synthesized applause), शब्द-भंडार / Vocab Builder (~300 English +
  ~300 Hindi items, flip cards, match pairs, timed test, Leitner review; content `reviewed: false`).
* Fun games (energy per play, daily cap, not study): गणित दौड़ / Math Dash, गणित-सुडोकू / Math Grid (unique-solution
  KenKen 4×4 / 6×6), योद्धा बनाम राक्षस / Warrior vs Monsters (cartoon study-enemy monsters, host question source).
* `ArcadeHome` hub with subject/kind filters, unlock + energy + fun-time rules, mission card, single `onNeedMore`
  hook (fallback sheet when absent), Pro / `trialAllFree` = 0 coins.
* `ArcadeProgress` (JSON), `LevelRules`, `ArcadeRules`, `ArcadeTimeRules`, `ArcadeMissionTask`, `ArcadeLauncher`,
  `MathSkill`, `ArcadeQuestionSource`, `ArcadeResult`.
* All art in `CustomPainter`, all sound synthesized (`SfxSynth`), hi/en strings with a parity test, 135 tests,
  60 goldens at 360×640.
