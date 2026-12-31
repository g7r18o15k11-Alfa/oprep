# oprep_physical (OPrep v0.2)

ALFA Academy की OPrep ऐप का फ़िज़िकल हिस्सा: परीक्षा-वार PET अंक-इंजन, साप्ताहिक PET टेस्ट, GPS रनिंग घड़ी,
BMI / लंबाई-वज़न, और कमज़ोर स्पर्धा के लिए कसरत सुझाव। रूप v0.1 जैसा (गहरा `#0B0E14`, नींबू-हरा `#C9F24D`,
Mukta + SpaceGrotesk — fonts host ऐप देती है)। हर widget में `lang: 'hi' | 'en'`।

**Storage, coins और records host ऐप के पास हैं।** Package केवल data लेता है और callbacks से लौटाता है।
सारे models में `toJson()` / `fromJson()` हैं।

```dart
import 'package:oprep_physical/oprep_physical.dart';
```

## Widgets

### `PhysicalHome` — फ़िज़िकल टैब
```dart
PhysicalHome(
  exam: PetExam.sipahi,            // sipahi | daroga | sscgd | agniveer | ntpc  (PetExam.fromId('sipahi'))
  gender: PetGender.male,          // male | female
  lang: 'hi',
  region: PetRegion.general,       // SSC GD only: general | ladakh
  petHistory: [...],               // List<PetTestEntry>
  runHistory: [...],               // List<RunSession>
  weightLog: [...],                // List<WeightEntry>
  profile: BodyProfile(heightCm: 168, ageYears: 19, ageMonths: 4),
  exams: [...],                    // optional: selector list; default = every exam with a PET for this gender
  onExamChanged: (PetExam e) {...}, // optional: persist the physical exam chosen on the page
  now: DateTime.now(),             // optional: host clock
  petTestOpen: isMonday,           // entry is open every day; this only allows the 'pet_test' coins
  onPetTestSaved: (PetTestEntry e) {...},
  onRunSaved: (RunSession r) {...},
  onWeightSaved: (WeightEntry w) {...},
  onProfileChanged: (BodyProfile p) {...},
  onCoins: (int coins, String reason) {...},   // 'pet_test' | 'run_finished' | 'personal_best' | 'weight_log'
  onRecord: (PhysicalRecord r) {...},          // personal bests
  coinRules: const PhysicalCoinRules(petTest: 10, runFinished: 10, personalBest: 5, weightLog: 2),
  showAppBar: false,               // true when pushed as its own route
)
```
क्रम: परीक्षा चुनने की पट्टी → दौड़ का कार्ड → परीक्षा का डिब्बा: "कुल" की पट्टी, फिर हर स्पर्धा की खुलने वाली पट्टी (नाप दर्ज, ग्राफ़, अंक-तालिका, अभ्यास की सूची; एक बार में एक खुली) → लिंक।
नाप एक बार सहेजी जाती है, अंक चुनी परीक्षा के नियम से (`PhysicalLog(...).standing`)। दौड़ केवल उसी दूरी (±1 मी.) की गिनी जाती है।
`onPetTestSaved` उस दिन की पूरी (मिली हुई) entry देता है: host उसी तारीख़+परीक्षा+लिंग+क्षेत्र की entry बदले (`mergePetEntry`), जोड़े नहीं।

Coins (डिफ़ॉल्ट, host बदल सकता है): PET टेस्ट-दिवस की पहली नाप पर; GPS दौड़ परीक्षा-दूरी पूरी करने पर;
personal best पर (उसी दिन की नाप सुधारने पर दोबारा नहीं); वज़न महीने में पहली बार।

### दूसरी स्क्रीनें (अलग से भी push कर सकते हैं)
| Widget | काम |
|---|---|
| `PetEntryScreen(exam, gender, lang, onSave, {region, date})` | साप्ताहिक PET टेस्ट: दौड़ (मिनट+सेकंड), ऊँची/लंबी कूद और गोला (फ़ीट+इंच), पुल-अप, गड्ढा/ज़िग-ज़ैग (हाँ/नहीं); भरते-भरते अनुमानित अंक |
| `RunWatchScreen(exam, gender, lang, {region, history, onSaved, onCoins, onRecord, coinRules, locationSource, voice, recordedCoach})` | GPS रनिंग घड़ी |
| `RunHistoryScreen(runs, exam, gender, lang)`, `RunDetailScreen(run, lang)` | दौड़ का रिकॉर्ड, bests, splits, रास्ते का आकार |
| `BmiScreen(exam, gender, lang, {profile, weightLog, onProfileChanged, onWeightSaved, onCoins})` | BMI, परीक्षा के शारीरिक माप, सेना चार्ट, मासिक वज़न ग्राफ़ |
| `WorkoutsScreen(lang, {focus, events})` | कसरत सुझाव (ड्राफ़्ट) |
| `PetRulesScreen(exam, gender, lang, {region})` | PET नियम, अंक-खाँचे, स्रोत |

## PET इंजन (शुद्ध Dart)
```dart
final score = PetEngine.score(PetExam.sipahi, PetGender.male,
    PetResults(runSeconds: 338, highJumpInches: 52, shotPutInches: ftIn(18)));
score.total;      // 30 + 17 + 13 = 60
score.maxTotal;   // 100
score.qualified;  // all events entered and passed
score.events;     // List<EventScore>: marks, passed, bandIndex, tip
score.tips;       // sorted: "to pass" first, then biggest gain
score.weakest;    // PetEvent.run
tipText(PStrings('hi'), score.tips.first);   // "दौड़ में 18 सेकंड कम = +10 अंक"
PetEngine.rules(exam, gender, region: ...);  // ExamPetRules: events, bands, sources, notes
PetEngine.runScore(exam, gender, seconds);   // marks/pass for a run time
```
Units: दौड़ सेकंड में, कूद पूरे इंच में (`ftIn(4, 4)` = 52), पुल-अप गिनती।

**गोला फेंक:** सिपाही में इंच गिने जाते हैं (CSBC विज्ञापन 01/2025 के खाँचे, 27 दिसंबर 2026 से), entry फ़ीट + इंच।
पुरुष: 16 से कम असफल, 16 से 17 तक = 9, 17 से ज़्यादा = 13, 18 से ज़्यादा = 17, 19 से ज़्यादा = 21, 20 से ज़्यादा = 25;
महिला: 12 से कम असफल, 12 से 13 तक = 9, 13 से ज़्यादा = 13, 14 से ज़्यादा = 17, 15 से ज़्यादा = 21, 16 से ज़्यादा = 25
(ठीक 17'0" = 9, 17'1" = 13)। होमगार्ड में भी इंच गिने जाते हैं। केवल दारोगा का गोला पूरे फ़ीट में है (`EventRule.wholeFeet`,
निदेशक का फ़ैसला): entry में सिर्फ़ फ़ीट, और पुरानी entries के इंच score और display में floor (`PetEngine.normalize`)।
JSON में `sp_in` (इंच) रहता है; सिपाही की पुरानी entries नए नियम से गिनी जाती हैं। Tips: "गोला फेंक में 7 इंच ज़्यादा = +4 अंक"।
Tips 1 सेकंड / 1 इंच / 1 पुल-अप की इकाई में ऊपर की ओर गोल होते हैं ("5:00 से कम" = 4:59)।

### नियम कहाँ से (सिर्फ़ `content/<exam>/info.json`, 28 नवंबर 2026 को जाँचा)
| परीक्षा | PET | स्रोत |
|---|---|---|
| सिपाही | दौड़ 50 + ऊँची कूद 25 + गोला 25 = 100; मेधा PET से। पुरुष 1 मील ≤6:00, महिला 1 कि.मी. ≤5:00; गोला 16/12 पाउंड, इंच गिने जाते हैं | CSBC विज्ञापन 01/2025 |
| दरोगा | केवल पास: दौड़ (पु. 1 मील 6:30, म. 1 कि.मी. 6:00), ऊँची कूद 4/3 फ़ीट, लंबी कूद 12/9 फ़ीट, गोला 16/10 फ़ीट | BPSSC विज्ञापन 05/2025 |
| SSC GD | केवल दौड़, केवल पास: पु. 5 कि.मी. 24 मिनट, म. 1.6 कि.मी. 8½ मिनट; लद्दाख: 1.6 कि.मी. 7 मि. / 800 मी. 5 मि. | SSC GD 2026 सूचना |
| अग्निवीर GD (पुरुष) | 1.6 कि.मी. 60/48/36/24, पुल-अप 40/33/27/21/16, 9 फ़ीट गड्ढा व ज़िग-ज़ैग पास | ARO अग्निवीर 2027 (दक्षिणी मैदान) अधिसूचना |
| अग्निवीर महिला | उपलब्ध नहीं — info.json: "विवरण not found" | — |
| RRB NTPC | PET नहीं (secondary स्रोत) | — |

info.json में स्पष्ट न लिखी बातें ऐप में नोट के साथ दिखती हैं: अग्निवीर 6:15 से धीमी दौड़ और 6 से कम पुल-अप
"तालिका में नहीं — असफल माना"; 10 से ज़्यादा पुल-अप = 40 अंक; अग्निवीर नियम बिहार ARO से पुष्ट नहीं।

## GPS रनिंग घड़ी
- परीक्षा और लिंग के हिसाब से लक्ष्य: दूरी, समय-सीमा, अंक-खाँचे।
- शुरू से पहले: हर अंक-खाँचे का बड़ा डिब्बा (`EventRule.bands` से), केवल-पास वाली परीक्षा में पास/फ़ेल के दो डिब्बे।
- live: समय, "इसी रफ़्तार से 5:28 में पूरा · 30 अंक (अनुमान)", अगले खाँचे का फ़ासला, जलता डिब्बा, दूरी, बची दूरी, बचा समय,
  अभी की रफ़्तार (पिछले ~20 सेकंड), औसत रफ़्तार, कि.मी. splits। अनुमान पूरे सेकंड में ऊपर की ओर गिना जाता है।
- आवाज़ (flutter_tts, hi-IN; फ़ोन में हिंदी आवाज़ न हो तो English): शुरू होने पर, हर 400 मीटर पर (अनुमानित समय और अंक), हर कि.मी. पर, जब अनुमानित अंक घटें
  (या पास से असफल हों; कम-से-कम 30 सेकंड का अंतर), और अंत में। दो सूचनाओं में कम-से-कम 8 सेकंड; बीच में पड़ने वाली 400 मीटर की सूचना छूट जाती है।
- परीक्षा-दूरी पर अपने-आप रुकती है; अंतिम समय दो GPS बिंदुओं के बीच interpolate होता है।
- रास्ता बिना नक़्शे के आकार के रूप में (CustomPainter, scale-bar के साथ) — कोई map API/key नहीं।
- केवल GPS (लैप-बटन नहीं)। Pause/Resume है; pause के आर-पार दूरी नहीं जुड़ती।
- स्क्रीन बंद होने पर: geolocator की Android foreground-service (type location) + notification + wake lock।
  केवल "ऐप इस्तेमाल करते समय" वाली अनुमति; background location नहीं माँगी जाती।
- अनुमति न मिले / स्थायी रूप से बंद / GPS बंद: साफ़ संदेश और "अनुमति दें" / "सेटिंग खोलें" / "फिर कोशिश करें"।
- GPS फ़िल्टर: सटीकता 25 मी. से खराब बिंदु छोड़े; अपनी सटीकता से छोटी हलचल (3–10 मी.) नहीं जोड़ी जाती ताकि खड़े रहने पर दूरी न बढ़े;
  10 मी./से. से तेज़ छलाँग glitch मानी जाती है।

**सीमाएँ:** फ़ोन GPS हर बिंदु पर कुछ मीटर भटकता है; पेड़/इमारत/बादल में ज़्यादा। ट्रैक के मोड़ पर छोटे chords
से दूरी थोड़ी कम आ सकती है (≈0.5% तक), शोर से थोड़ी ज़्यादा। स्क्रीन पर यह बात लिखी है; पक्का परीक्षा-समय नापे हुए ट्रैक पर ही।
असली फ़ोन पर field test अभी नहीं हुआ (यहाँ केवल synthetic tests)।

## BMI और लंबाई-वज़न
- 19 साल 0 महीने तक: WHO Growth Reference 2007 BMI-for-age, **लड़कों और लड़कियों की अलग तालिकाएँ** (WHO की आधिकारिक
  xlsx फ़ाइलों से 61–228 महीने की पूरी तालिका `lib/src/data/who_bmi_for_age.dart` में)। −2 SD से कम = दुबलापन, +1 SD से ज़्यादा = ज़्यादा वज़न, +2 SD से ज़्यादा = मोटापा।
  - https://www.who.int/tools/growth-reference-data-for-5to19-years/indicators/bmi-for-age
  - https://cdn.who.int/media/docs/default-source/child-growth/growth-reference-5-19-years/bmi-for-age-(5-19-years)/bmi-boys-z-who-2007-exp.xlsx (और `bmi-girls-...`)
- उसके बाद वयस्क WHO मानक: <18.5 कम वज़न, ≥25 ज़्यादा वज़न, ≥30 मोटापा (पुरुष-महिला दोनों के लिए एक)।
  - https://www.who.int/data/gho/data/themes/topics/topic-details/GHO/body-mass-index
  - https://www.who.int/news-room/fact-sheets/detail/obesity-and-overweight
- सेना (अग्निवीर) लंबाई-वज़न चार्ट: 155–210 से.मी., न्यूनतम वज़न + अधिकतम वज़न (17–20 और 20–30 साल) — info.json में दी गई
  आधिकारिक अग्निवीर 2027 अधिसूचना के पैरा 3.2 से हूबहू (`lib/src/data/army_weight_chart.dart`):
  https://www.telangana.gov.in/wp-content/uploads/2026/02/Recruitment-Notification-for-AGNIVEER-2027.pdf
- परीक्षा के शारीरिक माप (लंबाई/सीना/न्यूनतम वज़न) केवल info.json से; उपयोगकर्ता की लंबाई और वज़न से ✓ / कमी।
  बिहार के अग्निवीर मानक (169 से.मी. आदि) info.json में secondary हैं — स्क्रीन पर "secondary स्रोत" लिखा है।
- मासिक वज़न ग्राफ़: हर महीने का आख़िरी वज़न, पिछले 12 महीने।

## कसरत सुझाव — ड्राफ़्ट
`WorkoutLibrary.draft == true` → स्क्रीन पर "ड्राफ़्ट — निदेशक अंतिम करेंगे"। दौड़ (intervals, लंबी धीमी दौड़, साँस/ढंग),
ऊँची कूद (plyometrics, पैरों की ताक़त, तकनीक), गोला (कंधे-बाँह, कोर, तकनीक), लंबी कूद, पुल-अप। हर एक में पहले वार्म-अप,
sets/reps, कितनी बार, सावधानी। निदेशक के अंतिम करने के बाद `lib/src/workouts.dart` में बदलकर `draft = false` करें।

## Models (सब `toJson`/`fromJson`)
`PetTestEntry{date, exam, gender, region, results}` (स्कोर store नहीं होता — इंजन से निकालें),
`PetResults{runSeconds, highJumpInches, longJumpInches, shotPutInches, pullUps, ditchPassed, zigzagPassed}`,
`RunSession{startedAt, exam, gender, targetMeters, distanceMeters, elapsedMs, targetTimeMs, reachedTarget, splitsMs, splitMeters, route, marks, passed}`,
`WeightEntry{date, kg}`, `BodyProfile{heightCm, ageYears, ageMonths}`,
`PhysicalRecord{kind, exam, value, previous, date}` — kind: `pet_total`, `run_time`, `high_jump`, `long_jump`, `shot_put`, `pull_ups`, `gps_run_time`।

## Tests
`flutter test` — PET इंजन के हर खाँचे की सीमा (+ info.json से cross-check), pace/split/projection/GPS-filter,
BMI/WHO/सेना चार्ट, JSON, और hi/en में स्क्रीनों के goldens (`test/goldens/`)। goldens दोबारा: `flutter test --update-goldens test/screens_test.dart`
(fonts `/home/claude/oprep/app/assets/fonts` से लिए जाते हैं)। Test का data केवल fixture है, ऐप में नहीं जाता।

## कोच की रिकॉर्ड की हुई आवाज़

हिन्दी में कोच रिकॉर्ड की हुई क्लिप जोड़कर बोलता है (`packages/oprep_coach_voice/assets/coach/hi/`; जो ऐप `oprep_coach_voice` जोड़े उसी में, बनाने का तरीक़ा `tool/coach_clips/README.md`)। होस्ट को
कुछ नहीं करना: asset और `audioplayers` पैकेज के साथ आते हैं। नाम फ़ोन की आवाज़ बोलती है। किसी पंक्ति की एक भी क्लिप न हो, भाषा
अंग्रेज़ी हो या आवाज़ न बजे, तो पूरी पंक्ति फ़ोन की आवाज़ (TTS)। हमेशा फ़ोन की आवाज़: `PhysicalHome(recordedCoach: false)` या
`RunWatchScreen(recordedCoach: false)`।
