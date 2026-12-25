# OPrep v0.3.4 (versionName 0.3.4, versionCode 13) — ALFA Academy (खेल-रिकॉर्डिंग + शेयर · ऐप-वीडियो · खेल-संगीत · नया drawer)

v0.3.4 योजना और फ़ैसले: `V034_PLAN.md`। पिछला: `V033_PLAN.md`।

Flutter 3.50.1 · applicationId `in.oprep.app` · minSdk 24 · release signing from `android/key.properties` (not in source control).
Version: one source — `pubspec.yaml` `version: 0.3.4+13` → `python3 -I ../tools/gen_version.py` writes `lib/core/version.dart`
(`appVersionLabel`, shown in About and Settings; `test/arcade_integration_test.dart` fails if they drift).
versionCodes: universal 13; `--split-per-abi` adds the ABI offset ×1000: armeabi-v7a 1013 · arm64-v8a 2013 · x86_64 4013.

## दो संस्करण: Play और Direct (एक ही कोड)

OPrep हमेशा दो रूपों में बनता है। कोई "OPrep बिल्ड" माँगे तो पहले तय करो कौन-सा।

| | Play संस्करण | Direct संस्करण |
|---|---|---|
| किसके लिए | Google Play Store | सीधा APK (sideload) |
| flavor | `oprep` | `direct` |
| applicationId | `in.oprep.app` | `in.alfaacademy.oprep.direct` |
| बिल्ड | `flutter build appbundle --release --flavor oprep` | `flutter build apk --release --flavor direct --dart-define=OPREP_UNLOCK_SECRET=…` |
| भुगतान | Play Billing | UPI + अनलॉक-कोड (`lib/core/premium.dart`) |
| signing | upload key, `android/key.properties` पूरा होना ज़रूरी | upload key; CI में Secrets अधूरे हों तो debug key से बनता है और बाँटने से पहले upload key से दोबारा sign होता है |

- दोनों का नाम "OPrep", एक ही upload key, एक ही Firebase project; `google-services.json` में दोनों package होने चाहिए।
- package अलग हैं, इसलिए दोनों एक फ़ोन में साथ-साथ इंस्टॉल होते हैं और एक का डेटा दूसरे में नहीं जाता।
- संस्करण-नंबर (`pubspec.yaml`) दोनों में एक ही रहता है।
- GitHub पर: Actions → "Build signed AAB/APK" (`.github/workflows/build-aab.yml`), inputs `flavor` और `kind`।
- तीसरा flavor `constable` (`in.oprep.constable`) कोड में है, पर इन दो में नहीं गिना जाता।

## Build
```
export PATH=/home/claude/flutter/bin:$PATH
python3 -I ../tools/content_pack/build.py     # content → assets/content/<exam>/*.json.gz (+ pubspec asset list)
flutter test                                   # engine unit tests + hi/en screenshots (test/goldens/)
flutter build apk --release
flutter build apk --release --split-per-abi
```
Maven Central sometimes answers 429. If so, wait and retry, or run Gradle with the mirror init script:
`cd android && ./gradlew --init-script ../../tools/gradle/mirror-all.init.gradle assembleRelease`.
**This build machine has ~7 GB RAM and 2 cores:** `android/gradle.properties` uses `org.gradle.jvmargs=-Xmx3g`
(8G made the daemon swap/die). Split build ≈ 3.5 min, universal ≈ 1.5 min after that.
Checks before release: `aapt2 dump permissions`, `apksigner verify --print-certs` (SHA-256 67:A0:40:3D:…:51:D5:B8),
`zipalign -c -P 16 -v 4` and `readelf -lW lib/<64-bit>/*.so` (LOAD align ≥ 0x4000 for 16 KB pages).
Tests: `flutter test` here and in each of `../packages/*`; Firestore rules: `cd ../firebase && npm test` (emulator).

## Layout
- `lib/core/` theme, l10n (`strings_hi.dart` / `strings_en.dart`, same keys — a test checks), storage, AppState, profile,
  coins (`CoinRules` table; levels from `oprep_avatar` `kLevelTable`, computed from EARNED coins excluding 2x bonus),
  study-time tracker (only study screens, idle stop 3 min), study room, physical store.
- `lib/content/` `ContentSource` (AssetContentSource now, RemoteContentSource = TODO Firebase), `ContentRepo`
  (lazy load, gzip+JSON decode in an isolate, memory LRU, disk cache for remote content).
- `lib/engine/` progress (mastery, spaced repetition 1/3/7 days, पक्का after 2 correct), paper (scoring with negative
  marking, blueprint composition), builder (daily quiz/paper/one-liners using weak topics + mistakes), mission,
  schedule (Sunday mock till 23:00, Monday PET, Monday 18:00 leaderboard), eligibility (info.json rules).
- `lib/integrations.dart` — `oprep_physical`, `oprep_avatar` packages.

## Android permissions (each one and why)
| Permission | Why | Feature |
|---|---|---|
| `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` | GPS distance for the running watch, only while the app is in use | oprep_physical RunWatch |
| `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_LOCATION` | keep measuring when the screen turns off during a run (Android 14+ needs the typed one) | oprep_physical (geolocator service, type `location`) |
| `WAKE_LOCK` | GPS updates must not stop with the screen off | oprep_physical |
| `POST_NOTIFICATIONS` | Android 13+: show the "run in progress" notification; asked once when the physical screen is first opened | oprep_physical |
| `INTERNET` | Google login, leaderboard, groups, backup (Firebase, v0.3.0) and the alfaacademy.in feeds | cloud, feeds |
| `ACCESS_NETWORK_STATE`, `com.google.android.providers.gsf.permission.READ_GSERVICES` | added by the Firebase / Google sign-in libraries (connectivity, Play services) | cloud |
| `in.oprep.app.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` | app-private signature permission AndroidX generates for non-exported runtime receivers (Android 13+) | AndroidX core |
| `CAMERA` (v0.3.3) | front camera for the optional face bubble — asked only when the student taps "Record" and leaves "show my face" on | game recording |
| `RECORD_AUDIO` (v0.3.3) | optional voice commentary — asked only when recording with "record my voice" on; v0.3.4: also needed by Android for capturing OPrep's own game sounds into the video (AudioPlaybackCapture, Android 10+), even with the mic off. SB2_voice: also used by Study Bot's 🎙 ask-by-voice (the phone's own speech recognizer via speech_to_text; asked on the first mic tap; audio goes to the phone's recognition service, never to OPrep servers) | game / app recording; Study Bot voice question |
| `FOREGROUND_SERVICE_MEDIA_PROJECTION` (v0.3.3) | Android 14+ type for the screen-recording service (`RecordService`, type `mediaProjection`; Android asks consent every session) | game recording |
| `WRITE_EXTERNAL_STORAGE` maxSdk 28 (v0.3.3) | Android 7–9 only: put the finished video in the gallery (Movies/OPrep); Android 10+ uses MediaStore with no permission | game recording |
| `RECEIVE_BOOT_COMPLETED` (Dec 2026) | set the daily study reminder again after the phone restarts (`StudyReminder.kt`; inexact alarm, so no exact-alarm permission) | study reminder |
| `com.google.android.c2dm.permission.RECEIVE` (v0.3.3) | added by firebase_messaging — receive FCM push when the app is closed | notifications |

Final release list (v0.3.3 and unchanged in v0.3.4, `aapt2 dump permissions`): the 15 entries above — nothing else. `AD_ID` explicitly removed.
v0.3.4 adds **no** permission and **no** new foreground-service type: the MediaCodec pipeline mixes the mic and OPrep's own playback inside the existing `mediaProjection` service; recording runs only while OPrep is on screen (it stops on background), so the mic is always used by the foreground app and the `microphone` FGS type is not required. `android:allowAudioPlaybackCapture="true"` (no permission) and `<queries>` for WhatsApp / Instagram / YouTube + `SEND`/`VIEW video/*` (package visibility for the share buttons) were added.
Dec 2026 adds `RECEIVE_BOOT_COMPLETED` (16 entries). `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` is deliberately **not** used: Google Play allows a direct exemption request only when the app's core function breaks without it, so OPrep only opens its App info page.
**Removed with `tools:node="remove"`:** `USE_BIOMETRIC`, `USE_FINGERPRINT`, and (v0.3.1) `READ_EXTERNAL_STORAGE`,
`READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, `READ_MEDIA_VISUAL_USER_SELECTED`, `com.google.android.gms.permission.AD_ID` (v0.3.3: `CAMERA` is now declared for recording).
Q&A photo: `qa.dart` `usePhotoPicker()` sets `ImagePickerAndroid.useAndroidPhotoPicker = true` → the system Photo Picker
(Android 13+, and 11–12 through the Play-services backport the plugin declares); on phones without it AndroidX
`PickVisualMedia` falls back to the documents UI (`ACTION_OPEN_DOCUMENT`) — no storage permission in any case. "Camera"
hands off to the phone's camera app (`ACTION_IMAGE_CAPTURE`); because `CAMERA` is not declared, Android asks nothing.
No analytics, ads, Crashlytics or measurement classes in the dex (checked with `dexdump`).

No `ACCESS_BACKGROUND_LOCATION` (director's decision). Links (Telegram, WhatsApp, website, email, phone) open in other apps.
**No `VIBRATE`** (v0.3.1 decision kept): the right/wrong/combo/reward feedback uses Flutter `HapticFeedback`
(light/medium/heavy impact and selection click, chained with short delays for patterns), which goes through
`View.performHapticFeedback` and needs no permission; it also respects the phone's own "touch vibration" switch.
The v0.3.1 "lite effects" check (`ActivityManager.isLowRamDevice` / total RAM < 3 GB) needs no permission either.
`<queries>`: https VIEW, mailto, tel DIAL (About page), `TTS_SERVICE` (flutter_tts, Android 11+ package visibility).

Play Console notes (not done here): foreground-service (location) declaration; Data safety — precise location used
on-device only; content rating — cartoon toy blaster at rest, no violence; coins never purchasable.

## v0.3.1 UI/UX (ux_audit/REPORT.md)
- **Design system** `lib/widgets/gfx/` (`fx.dart` effects, `ds.dart` controls; exported by `widgets/common.dart`):
  meaning colours in `C` (lime = the one primary CTA; gold = headings/coins; blue notes, teal one-liners/room,
  violet MCQ, rose papers/leaderboard, magenta games, orange PET/streak, green/amber/red = easy/medium/hard),
  `GoldHeading`, `ExamBadge`, `PrimaryBtn` 48 / `TonalBtn` 40 / `ChipX` 32 (48 hit), `DropField` 44, `TopicTabs` 44,
  `TopicBar` 36, MCQ `OptionRow` 46 with 6 gaps and a 3D press edge, `Aurora` per tab, `Glass`, `HudBar`, `HexIcon`,
  `MetalBadge`, `ShimmerSweep`, `LightRays`, `Sparkles`. **Lite effects** (`GfxScope`): Settings switch, automatic on
  low-RAM phones — no blur, no glow, no moving lights. The phone's "remove animations" setting freezes all motion
  (looks stay). Hidden tabs run under `TickerMode(false)`; the aurora repaints at ~15 fps without rebuilding.
- **Study model** "one topic, three ways": `lib/engine/study_pick.dart` (pure logic) + `lib/widgets/topic_picker.dart`
  (subject ▾ → part ▾ → topic ▾ sheet with ✓/●/🔥 marks, "important only" switch, "whole part" row; 3 coloured tabs;
  sticky topic bar on readers). Shared by the Study tab and the Study Room. `SubjectScreen` is no longer on the study
  path (My Progress still opens it). Selection per exam in `AppState.studyFinder` (`FinderSel`, JSON backward compatible).
- **Side drawer** `lib/widgets/app_drawer.dart` (☰ on every tab header; back closes it, never the app).
- **Rewards** `lib/widgets/rewards.dart`: notes-complete popup (REPORT §6.2 rule in `study_pick.dart`), one-liner
  milestones + set-complete, streak milestones 3/7/14/30/50/100, Study Room summary + surprise chest.
- **Feedback** `lib/core/feedback.dart`: `CueFeedback` (sound + haptics, Settings switches), the same synthesised sounds as the games
  (`CueSynth`, WAV via `oprep_arcade`'s `SfxSynth.encodeWav`), played with `audioplayers` (already in the tree).
- **Text-to-speech** `lib/core/tts.dart` (`Speaker`, fakeable): 🔊 on every one-liner, "listen to all", 🔊 on facts.
- **One-liner connected facts**: `tools/content_pack/build.py` writes `f`/`fe` on one-liners using `facts.py`
  `FactIndex.pick(require_ans=True)` (answer's main words must be in the fact, plus one of the two rarest question
  words; max 3). Sample for review: `tools/content_pack/out/_ol_facts_sample.md`. Never fabricated.
- **New coin rules** (`CoinRules`, both credited to the bonus ledger `CoinLedger.bonusReason`: wallet yes, level/rank no):
  combo step bonus in practice (3 in a row +5, 5 → +10, 10 → +20, then every 5 → +20; wrong = streak restarts, nothing
  deducted; not in exam mode/mocks/feeds); Study Room surprise chest (≥25 counted minutes, 50% chance, 5–20 coins,
  max once a day). Notes/one-liner/quiz/study-minute rates unchanged.
- **Leaderboard** opt-out: Settings › "Show my name on the leaderboard" (off = the app deletes and stops writing its
  board entries).
- Goldens: `test/goldens/v31/` (360×800 and 320 wide, Hindi + English) from `test/ui_v031_test.dart`; all other
  goldens now render at 360×800.

## v0.3.1 integration (पढ़ाई को खेल बनाना — `packages/oprep_arcade/INTEGRATION_v2.md`)
- **Practice = game.** `screens/game_practice.dart`: `startTest` sends non-exam kinds `topic`, `weak`, `subject`,
  `pyq_practice`, `daily_quiz` (= mission quiz), `mistakes` (also ResultScreen "ग़लतियाँ सुधारें"), `ca_quiz` to
  `ArcadePractice.open` (प्रश्न-बारिश / static arena with the app's `QuestionBody` / match board); Essentials quick test
  (`openEssQuickGame`, recall timer). Exam runner (TestScreen) keeps `daily_paper`, `weekly_mock`, `full_paper`, `boss`
  and anything with `examMode`. Placement stays static. Mapper `practiceQuestion(q)` keeps qtype, `ml`/`mle`, both languages.
- **Recorded once.** `recordRun(...)` in `test_runner.dart` is the single finish path (TestScreen and games): score,
  TestRecord, quiz coins, combo bonus (bonus ledger), 2x, mission task, topic/boss record, settle. In a game only the first
  answer per question counts (replays / redemption round don't re-count mastery or coins). Study time = StudyTracker zone
  while the game is open (no `creditStudy`, so no double time).
- **Hooks** (`screens/arcade.dart` `arcadeHooks`, used by `ArcadeConfig` and `ArcadeHome`): speak → `Speaker` (flutter_tts,
  hi-IN/en-IN, awaitSpeakCompletion; silent when Settings sound is off); mistakes → MCQ diary (via progress.answer) or the
  games' 1/3/7-day review (`ArcadeStore.reviews`, shown as Fast-Fire deck "आज की दोहराई"); results → progress.answer /
  Essentials Leitner; mastery → `ArcadeStore.mastered`; decks → Essential Kit `CardDeckSource` + one-liner `ClozeSource`;
  exam pace → info.json (`ExamPace.fromPattern`; agniveer 50/60 fallback): sipahi 72 s, daroga 72 s, ntpc 54 s, sscgd 45 s,
  agniveer 72 s × qtype (1 / 1.25 / 1.5 / 1.75); power-ups 50-50, समय-रोक, लड़ी-रक्षक from the avatar shop (study coins only;
  streak shield now 200); `liteEffects` from GfxScope/settings.
- **New games findable**: strip on top of OP आर्केड + side drawer (शब्द-बारिश, गणित-बारिश, फ़ास्ट-फ़ायर); count as study time and
  complete the "one learning game" mission (≥ 10 answers or 10 active minutes).
- **One sound set**: `CueSynth` plays the package's `SfxSynth` sounds (combo = arp, level-up = sting, coin = chime, right =
  thump, wrong = buzz). Settings sound/vibration switches govern app cues, arcade games (`SilentArcadeSound`, `haptics`) and speech.
- Goldens: `test/goldens/v31/*_21_mcq_tab_game_start`, `*_22_question_rain`, `*_22_static_arena`, `*_23_arcade_hub(_2)`
  from `test/arcade_integration_test.dart`.
