# The running coach's recorded Hindi voice

- `plan.py` → `clips.json`: every clip, as the coach writes it (`text`) and as the model reads it (`say`).
- `generate.py`: records what is missing into `packages/oprep_coach_voice/assets/coach/hi/` (a package of its own: only an app that depends on it carries the files) and writes `manifest.json`. Run it again to go on after a
  quota stop (the free tier gave 10 requests a day, 24 clips each). Another tone: `--voice`, `--style`, `--model`, `--force` with `--only`,
  or a new `--out` folder. `--recut` cuts the saved answers again without a request.
- `"extra": true` in `clips.json` (laps, countdown, vehicle, "not a 400 m track"): the coach manages without them until they are
  recorded, so they do not count as `missing`. As soon as `lap_1` … are in the manifest the app says the lap line by itself.
- `check.py`: loudness, silence and edges of the clips; with `--whisper <folder>` (sherpa-onnx, on this computer) also what they say.
  `test/coach_audit_test.dart` lists every Hindi line that is not fully recorded.
- The silence between two clips is set in `lib/src/coach_clips.dart` (80 ms in a phrase, 160 after a comma, 300 after a sentence, as
  heard: `pre` and `post` of the manifest are the clips' own silence).
- `full_run.sh <file.mp3>`: a condensed run on a track and the list of its lines.
- `samples.sh <folder>`: MP3s joined by the app's own code. Names are not in them: the phone says the name.
- `flutter test test/coach_clips_test.dart`: every sentence of the coach = its clips. After a change of a `v_…` text in
  `strings.dart` this test names the sentence; add the clip in `plan.py` and record it.

No name and nothing about a student is ever sent: only the texts of `clips.json`.
English has no clips; the phone's voice reads it.
