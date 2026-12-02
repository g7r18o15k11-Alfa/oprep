# INTEGRATION_v2 — पढ़ाई को खेल बनाना (oprep_arcade)

यह फ़ाइल ऐप-टीम के लिए है। package में कोई ऐप-फ़ाइल नहीं बदली गई। नीचे के कदम `app/lib` में करने हैं।
नियम वही: सिक्के और समय ऐप रखता है; package सिर्फ़ callbacks देता है। **कोई version bump नहीं, कोई नई
native dependency नहीं, कोई asset नहीं।**

---

## 0. क्या नया है (एक नज़र में)

| चीज़ | कहाँ | ऐप के लिए |
|---|---|---|
| **शब्द-बारिश** (Word Rain) | catalog `word_rain` — अंग्रेज़ी व्याकरण 23 लेवल (4 "वाक्य-क्रम" sentence-builder लेवल सहित) + हिंदी व्याकरण 7 लेवल | hub में अपने-आप दिखता है |
| **गणित-बारिश** (Math Rain) | catalog `math_rain` — गणित-शाला के जोड़/घटाव/गुणा/भाग/वर्ग-घन/प्रतिशत के सब लेवल + मिश्रित; विकल्प या नंबर-पैड | hub में |
| **फ़ास्ट-फ़ायर** (Fast-Fire) | catalog `fast_fire` — किसी भी डेक पर: बारिश / योद्धा-लहर / रॉकेट-रेस; विकल्प या नंबर-पैड | hub में; ऐप के डेक `drillSources` से |
| **प्रश्न-बारिश** (game-mode MCQ) | `ArcadePractice.open(...)` | अभ्यास-स्क्रीनों से बुलाएँ (§4) |
| `ArcadeStudyHooks` | `ArcadeConfig.hooks` और `ArcadeHome.hooks` | speech, गलती-डायरी, महारत, minutes, exam pace, power-ups, question widget |

तीनों नए खेल `alwaysOpen: true` हैं: **कभी ताला नहीं, कभी energy नहीं, फिर खेलना हमेशा मुफ़्त** (पढ़ाई कभी
रोकी नहीं जाती)। ये learning games हैं → `ArcadeResult.countsAsStudy == true`।

---

## 1. `ArcadeStudyHooks` — एक ही जगह जोड़ें

`lib/screens/arcade.dart` में `arcadeConfig(...)` और `ArcadeScreen` (`ArcadeHome`) दोनों में यही object दें:

```dart
ArcadeStudyHooks arcadeHooks(BuildContext context, AppState st) => ArcadeStudyHooks(
  speak: (text, lang) => AppTts.speak(text, lang),           // §2
  onMistake: (m) => _arcadeMistake(st, m),                    // §3
  onQuestionResult: (r) => _arcadeAnswer(st, r),              // §3
  onMastered: (m) => _arcadeMastered(st, m),                  // §3
  onActiveMinute: (gameId, minutes) => st.tracker.liveTick('arcade'), // सिर्फ़ live display (§3.4)
  drillSources: essentialDrillSources(st),                    // §5
  examPace: examPaceFor(st),                                  // §6
  qtypeTimes: const QTypeTimes(),                             // §6 (defaults; चाहें तो बदलें)
  powerUps: st.coins.powerUps,                                // §7
  onUsePowerUp: (p) async => st.coins.usePowerUp(p.name),     // §7
  questionBuilder: (ctx, item, lang) => item.body is Question // §4.3
      ? QuestionBody(q: item.body! as Question, lang: (item.body! as Question).showLang(lang))
      : null,
  liteEffects: st.settings.liteEffects,                       // सस्ते फ़ोन पर कम particles
);
```

`ArcadeConfig(..., hooks: arcadeHooks(context, st))` और `ArcadeHome(..., hooks: arcadeHooks(context, st))`।

---

## 2. आवाज़ (TTS) — `speak(text, lang)`

ऐप में `flutter_tts` पहले से है (`screens/exam_info.dart`)। एक छोटा singleton बनाएँ, जैसे
`lib/core/tts.dart`:

```dart
class AppTts {
  static FlutterTts? _t;
  static Future<void> speak(String text, String lang) async {
    final t = _t ??= FlutterTts();
    await t.awaitSpeakCompletion(true);   // ज़रूरी: package बोलना पूरा होने तक अगला प्रश्न रोकता है
    await t.setLanguage(lang);            // 'en-IN' या 'hi-IN'
    await t.setSpeechRate(0.45);
    await t.speak(text);
  }
}
```

- शब्द-बारिश: सही उत्तर पर पूरा वाक्य (`en-IN` या `hi-IN`), फिर "सही!" / "Correct!" (UI भाषा में)।
  package 7 सेकंड के बाद आगे बढ़ जाता है, भले आवाज़ न लौटे।
- प्रश्न-बारिश: 🔊 बटन प्रश्न पढ़ता है (रिक्त स्थान = "रिक्त स्थान" / "blank")। static arena में विकल्प
  **सिर्फ़ long-press** पर बोले जाते हैं (tap = उत्तर)।
- mute (🔈 बटन, `ArcadeProgress.soundOn`) आवाज़ भी बंद करता है। subtitles हमेशा दिखते हैं — खेल बिना आवाज़ के
  पूरा चलता है।

---

## 3. गलती-डायरी, महारत, सिक्के — पहले जैसे

### 3.1 हर उत्तर: `onQuestionResult(DrillQuestionResult r)`

`r.itemId` / `r.ref` = प्रश्न-id (MCQ में ऐप का `Question.id`; Essential कार्ड में card-id),
`r.correct`, `r.chosenIndex` (**ऐप के दिए विकल्प-क्रम में**; `null` = समय ख़त्म), `r.ms`, `r.allottedMs`,
सुमेलन में `r.matchPairsRight / matchPairsTotal`, `r.skin`।

```dart
void _arcadeAnswer(AppState st, DrillQuestionResult r) {
  final q = questionsById[r.ref];                  // उसी सेट का map (या ऐप का कोई id-lookup)
  if (q != null) st.progress.answer(st.exam, q, r.correct, save: false); // TestScreen जैसा (test_runner.dart:177)
}
```

### 3.2 हर गलती: `onMistake(ArcadeMistake m)`

`m.itemId, m.ref, m.prompt, m.answer, m.chosen (null = समय), m.explanation, m.subject, m.deckId, m.gameId`।
MCQ की गलती `progress.answer(...)` से ही डायरी में जाती है; शब्द-बारिश/तथ्य-ड्रिल की गलतियाँ (id `wr:en.pres.03`,
`gym:mul|7|8`, card-id) ऐप की **1/3/7-दिन spaced review** सूची में डालें। Redemption round ("ग़लतियाँ
सुधारें") के उत्तर `onQuestionResult` में आते हैं पर दोबारा `onMistake` नहीं बनते।

### 3.3 महारत: `onMastered(ArcadeMastered m)`

package नियम (`MasteryRules`): **3 अलग-अलग दिनों में सही + तेज़** (समय-सीमा के 60% के अंदर) → एक बार callback।
ऐप इसे "पक्का" निशान / कार्ड-सिक्के (`KitPrices.cardPakka`) के लिए इस्तेमाल करे।

### 3.4 पढ़ाई का समय — दोहरी गिनती नहीं

- catalog खेल (शब्द-बारिश, गणित-बारिश, फ़ास्ट-फ़ायर): पहले की तरह **सिर्फ़** `onResult` → `r.countsAsStudy` →
  `st.tracker.creditStudy(r.durationSeconds, 'arcade')` (arcade.dart में पहले से)।
- `onActiveMinute` हर पूरे सक्रिय मिनट पर आता है — सिर्फ़ live "आज का 4-घंटे लक्ष्य" दिखाने के लिए। इससे
  समय **मत** जोड़ें।
- `ArcadePractice` (§4) `onResult` नहीं भेजता; ऐप की अभ्यास-स्क्रीन (StudyZone) पहले से समय गिनती है।

---

## 4. हर अभ्यास-MCQ अब खेल है — `ArcadePractice`

### 4.1 सबसे साफ़ जोड़: `startTest` में एक शाखा

`lib/screens/test_runner.dart` का `startTest(context, build)` सब अभ्यास खोलता है। `spec` बनने के बाद:

```dart
const gameKinds = {'topic', 'daily_quiz', 'mission_quiz', 'mistakes', 'weak', 'ca_quiz', 'pyq_practice', 'subject', 'ess_quick'};
if (!spec.examMode && gameKinds.contains(spec.kind) && st.settings.gameMode /* default true */) {
  final out = await ArcadePractice.open(
    context,
    config: arcadeConfig(context, st),
    request: PracticeRequest(
      id: '${spec.kind}:${spec.ref ?? spec.title}',
      titleHi: spec.title,
      questions: [for (final q in spec.displayed(...).questions) practiceQuestion(q)],
      mode: PracticeMode.game,
    ),
    openExamRunner: () => Navigator.push(context, page(TestScreen(spec: spec))),
  );
  if (out != null) recordGameRun(st, spec, out);   // §4.4
  return;
}
await Navigator.push(context, page(TestScreen(spec: spec)));
```

`PracticeMode.exam` देने पर package कुछ नहीं दिखाता, सिर्फ़ `openExamRunner` बुलाता है — इसलिए कोई भी
प्रश्न-सेट "खेल" या "परीक्षा" में खोला जा सकता है (`spec.examMode == true` → हमेशा exam)।

### 4.2 `Question` → `PracticeQuestion` (एक बार)

```dart
PracticeQuestion practiceQuestion(Question q) => PracticeQuestion(
  id: q.id,
  textHi: q.qHi, textEn: q.qEn,
  optionsHi: q.oHi, optionsEn: q.oEn,
  answer: q.answer,                       // displayQuestion के बाद वाला क्रम ही दें
  explanationHi: q.xHi, explanationEn: q.xEn,
  qtype: q.qt,                            // simple | negative | numeric | statement | assertion | sequence | match
  ml: q.ml, mle: q.mle,                   // सुमेलन layout (build.py / qlayout.dart)
  subject: q.subject,
  body: q,                                // static arena में ऐप का QuestionBody इसी से बनता है
);
```

भाषा-fallback ऐप जैसा: `lang == 'en'` में English न हो तो हिंदी; `ml`/`mle` उसी पाठ का लिया जाता है।

### 4.3 skin अपने-आप — पहले पढ़ने लायक, फिर मज़ेदार

| प्रश्न | skin |
|---|---|
| छोटे विकल्प (≤ 28 अक्षर), simple/negative/numeric, रिक्त-स्थान (`____`, `......`, `…`) | **प्रश्न-बारिश**: प्रश्न नीचे स्थिर, 4 विकल्प ऊपर से धीरे गिरते हैं और **ठीक समय ख़त्म होने पर ज़मीन छूते हैं** |
| कोई विकल्प > 28 अक्षर, या statement / assertion / sequence, या `ml` हो पर कूट साफ़ न टूटे | **static arena**: विकल्प चमकते कार्ड (A–D), प्रश्न ऐप के `QuestionBody` से (`questionBuilder`) |
| `qt == 'match'` + `ml` + उत्तर-कूट हर List-I को बिना शक जोड़ता है | **जोड़ी मिलाओ** board (§4.5) |

तीनों में वही timer-ring, धमाका (particles + गहरा haptic + संगीत-sting), तारीफ़ ("शाबाश!", "कमाल!",
"धमाकेदार!"), लड़ी-बोनस। ग़लत/समय-समाप्त: हल्की buzz, सही विकल्प हरा, एक पंक्ति का explanation, फिर अगला।

### 4.4 परिणाम — `PracticeOutcome`

`out.results` (हर प्रश्न), `out.correct`, `out.wrong`, `out.bestScore`, `out.rounds`, `out.seconds`।
`recordGameRun` में वही करें जो `TestScreen` परिणाम पर करता है (test_runner.dart:196–246): `progress.commit()`,
`addTest(record)`, `markTask('quiz')` (मिशन-क्विज़), `recordTopicQuiz(...)`, सिक्के। सलाह: TestScreen के
finish-कोड को `recordRun(spec, answers)` फ़ंक्शन में निकालें और दोनों जगह से बुलाएँ।

### 4.5 जोड़ी मिलाओ (सुमेलन)

- List-I बाएँ स्थिर; List-II दाएँ कार्ड। **लंबा दबाकर खींचें** (दूसरे कार्ड पर छोड़ें = अदला-बदली) या **दो कार्ड
  छूकर अदला-बदली** (accessible)। List-II लंबी हो (5 बनाम 4) तो नीचे "बचा हुआ" खाना।
- लकीर खींचने के बजाय कार्ड क्यों: 360 dp पर दो पतले स्तंभों में हिंदी पाठ के ऊपर लकीरें एक-दूसरे को काटतीं और
  पाठ ढकतीं, उँगली से सटीक खींचना कठिन है, और "बचा हुआ" के लिए जगह नहीं बचती। कार्ड-पंक्ति में हर जोड़ी एक
  पढ़ने लायक पंक्ति में रहती है।
- "जाँचें": हर जोड़ी हरी/लाल + snap आवाज़ + haptic; सब सही = पूरा धमाका + लड़ी; आंशिक = सही जोड़ियाँ अपनी जगह
  खिसककर दिखती हैं। **अंक तभी जब सारी जोड़ियाँ सही।** परिणाम उसी question-id से (`matchPairsRight/Total`)।
- शुरुआत हमेशा shuffled, कभी सही क्रम नहीं।
- कूट-प्रारूप (सब pack में मिले): `a-2, b-1…`, `(a)-(iv) (b)-(ii)…`, `A – 3…`, `1-D…`, `i-Q…`, `1-ख…`,
  `A-iii…`, `1 4 2 3`, `3, 4, 1, 2`, `2143`। मेल न बैठे → static arena (4 कूट-विकल्प)।
- **परीक्षा-मोड (daily paper, weekly mock) में कुछ नहीं बदलता** — वहाँ 4 कूट-विकल्प ही, जैसे असली परीक्षा में।

### 4.6 किन स्क्रीनों में game-mode (default)

| स्क्रीन / kind | फ़ाइल | मोड |
|---|---|---|
| टॉपिक MCQ टैब (`topic`, `weak`, `subject`, `pyq_practice`) | `screens/topic.dart`, `screens/subject.dart`, `screens/launchers.dart` (`topic`, `weakPractice`, `pyqPractice`, `filtered`) | **खेल** |
| दैनिक क्विज़ (`daily_quiz`) | `launchers.dart:9` | **खेल** |
| मिशन क्विज़ (मिशन-काम "quiz") | `engine/mission.dart` → daily_quiz | **खेल** (परिणाम पर `markTask('quiz')` पहले जैसा) |
| गलतियाँ दोहराएँ (`mistakes`, ResultScreen का "fix mistakes") | `launchers.dart:76`, `test_runner.dart:1024` | **खेल** |
| Essentials तेज़-परीक्षा | `screens/essentials.dart` (quick test) | **खेल** — कार्डों को `CardDeckSource`/`PracticeQuestion` से |
| करंट-अफ़ेयर्स अभ्यास (`ca_quiz`, `track: false`) | `screens/current_affairs.dart:218` | **खेल** (track false → डायरी में नहीं, जैसा अभी) |
| दैनिक पेपर (`daily_paper`), साप्ताहिक मॉक (`weekly_mock`), पूरा पेपर (`full_paper`), boss | `launchers.dart:15,36,58,67` | **परीक्षा** (timer, palette, negative marking — असली परीक्षा जैसा) |
| **Placement (स्तर-जाँच)** | `screens/placement.dart` | **स्थिर रखें** — नीचे कारण |

**Placement स्थिर क्यों:** यह छात्र का स्तर *मापता* है। खेल-मोड में adaptive tiers, redemption round, 50-50/
समय-रोक power-ups, लड़ी-बोनस और गिरते विकल्पों का दबाव माप को बदल देते हैं (वही छात्र खेल और स्थिर में अलग
अंक लाएगा) और परिणाम असली परीक्षा-प्रारूप से तुलनीय नहीं रहता। Placement एक बार का है, तो वहाँ "मज़ा" से ज़्यादा
"सटीक माप" ज़रूरी है। Placement के *बाद* सुझाए अभ्यास खेल-मोड में खुलें।

---

## 5. Essential Kit और वन-लाइनर → फ़ास्ट-फ़ायर डेक

```dart
List<DrillSource> essentialDrillSources(AppState st) {
  final cat = st.repo.essentialsIfLoaded(st.exam);
  return [
    for (final d in cat.decks.values)
      if (d.cards.length >= 4)
        CardDeckSource(
          id: 'ess:${d.id}',
          titleHi: d.hi, titleEn: d.en,
          subject: d.kit.replaceAll('-essential-kit', ''),
          cards: [for (final c in d.cards) DrillCard(id: c.id, front: c.front(st.lang), back: c.back(st.lang))],
        ),
    // वन-लाइनर: उत्तर-शब्द चिह्नित करें (group = एक ही तरह के उत्तर, जैसे राजधानी/नदी/वर्ष)
    // ClozeSource(id: 'ol:${topic}', titleHi: ..., subject: ..., lines: [DrillCloze(id, text, answer, group)]),
    // MCQ-सेट: ListDrillSource(id: 'mcq:${topic}', titleHi: ..., subject: ..., list: [for (q) practiceQuestion(q).toDrillItem(st.lang)!]),
  ];
}
```

- `CardDeckSource` ग़लत विकल्प उसी डेक के दूसरे कार्डों के छोटे उत्तर से बनाता है (संख्या के साथ संख्या, मिलती
  लंबाई पहले); `back` में `  (नोट)` / ` — अर्थ` हो तो छोटा उत्तर विकल्प बनता है और पूरा पाठ explanation।
  सब उत्तर पूर्णांक हों तो **नंबर-पैड** भी।
- **एक ही उत्तर वाले कार्ड** (जैसे कई प्रश्नों का उत्तर "पटना") डेक में हों तो विकल्प फिर भी अलग रहते हैं, पर
  अर्थ से दो सही हो सकते हैं — ऐसे डेक (`polity-numbers`, `bihar-census`) को पहले देख लें।
- तथ्य-डेक (`DrillKind.fact`) छोटे recall-timer पर चलते हैं (8 से → 3 से, स्तर के साथ); exam-MCQ
  (`DrillKind.exam`) परीक्षा-गति पर।

---

## 6. समय = असली परीक्षा की गति

package कोई परीक्षा-आँकड़ा नहीं रखता। ऐप `info.json` से दे:

```dart
ExamPace? examPaceFor(AppState st) {
  final i = st.repo.infoIfLoaded(st.exam);          // कुल प्रश्न, अवधि (मिनट)
  if (i == null) return null;
  return ExamPace.fromPattern(questions: i.totalQ, minutes: i.durationMin, examNameHi: i.nameHi, examNameEn: i.nameEn, examId: st.exam);
}
```

समन्वयक की सत्यापित तालिका: sipahi 72 से · daroga 72 से · ntpc 54 से (CBT-1 default) · sscgd 45 से ·
agniveer 72 से।

- **default timer = ठीक परीक्षा-गति** × प्रश्न-प्रकार गुणक (`QTypeTimes`, ऐप बदल सकता है):
  simple/negative 1.0 · numeric 1.25 · statement/assertion/sequence 1.5 · match 1.75।
  हर प्रश्न की शुरुआत में चिप: "सुमेलन: 2 मि 6 से"।
- गति-स्तर (start-page पर): **परीक्षा-गति 100%** (default) · **तेज़ 75%** · **टॉपर-गति 50%**। लेबल:
  "दरोगा परीक्षा की गति: 72 सेकंड प्रति प्रश्न"। तेज़ खुलता है परीक्षा-गति पर ≥10 प्रश्न, ≥80% सही, औसत
  गति के अंदर; टॉपर तेज़ पर वही करके (`ArcadeProgress.best['pace.unlocked']`)।
- अंत में: "आपका औसत 38 सेकंड — परीक्षा-गति 72 सेकंड से तेज़" (✓ चिह्न)।
- गिरते विकल्पों की गति timer से बँधी है: विकल्प ठीक समय ख़त्म होने पर ज़मीन पर पहुँचते हैं।

---

## 7. Power-ups (50-50, समय-रोक, लड़ी-रक्षक)

package में तैयार: एक राउंड में अधिकतम 3। **सिर्फ़ पढ़ाई से कमाए सिक्कों से** ऐप में खरीदें, पैसे से कभी नहीं।
ऐप `powerUps: {PowerUp.fiftyFifty: n, ...}` दे और `onUsePowerUp(p)` में एक घटाकर `true` लौटाए। खाली map =
बटन नहीं दिखते। (ऐप में दुकान-UI और कीमत अभी बनानी है।)

---

## 8. Android / feel / performance

- **कोई permission नहीं।** haptics `HapticFeedback.*` (View.performHapticFeedback) से — VIBRATE permission नहीं
  चाहिए। अगर कभी *custom vibration patterns* (vibration plugin) चाहिए हों तो तभी
  `<uses-permission android:name="android.permission.VIBRATE"/>` लगेगा; अभी नहीं।
- सब आवाज़ें code में synthesize (नई: गहरा thump ×5 pitch, धीमी buzz, arpeggio, धमाका-sting, snap, orb, boost)
  — हर एक < 0.6 s, 22 kHz mono, memory से।
- particles एक `Ticker` + एक `CustomPainter` (कोई widget rebuild नहीं); `liteEffects` = कम particles, बारिश की
  लकीरें बंद; OS "Remove animations" (reduced motion) = विकल्प स्थिर grid में, timer-ring चलता रहता है, कोई
  झटका/उड़ान नहीं।
- tap **दबाते ही** (press-down) गिना जाता है; सारे feel-समय `FeelTimings` में (spark 0, burst 80 ms, count-up
  140 ms, सब 400 ms में; banner 200 ms; बटन 100 ms / 4 px)।
- APK असर (अनुमान): + ~0.4–0.6 MB Dart AOT (सामग्री ~470 वाक्य + engine)। कोई asset/native lib नहीं।

---

## 9. Tests में

- `ArcadeStudyHooks(speak: (_, _) async {})` fake; `sound: const SilentArcadeSound()`; `haptics: false`।
- Goldens के लिए `DrillPlayPage(debug: DrillDebug(...))` (package के test देखें)।

---

## 10. सामग्री-जाँच (ज़रूरी)

`kWordRainReviewed = false`। 306 English + 160 हिंदी वाक्य package के अपने व्याकरण-checker से जाँचे गए हैं (हर
रिक्त स्थान में ठीक एक विकल्प — allow-lists: क्रिया-रूप/frames, preposition allow-lists, pronoun roles,
a/an ध्वनि-सूचियाँ, हिंदी संज्ञा-लिंग/वचन, परसर्ग-licence)। फिर भी **सार्वजनिक रिलीज़ से पहले ALFA शिक्षक एक बार
पढ़ें**: `lib/src/wordrain/rain_en.dart`, `rain_hi.dart`। मानक हिंदी माना गया है (जैसे "तीन किताबें", "चार गायें")।

---

## 11. अभी बाकी (TODO, अगला चरण)

1. Power-up दुकान (ऐप): कीमतें सिक्कों में, अधिकतम/दिन।
2. Settings: "खेल-मोड में अभ्यास" स्विच (default on), "हल्के effects" स्विच।
3. GK/reasoning के लिए `CourseSpec` (वही level-map + सीखें-कार्ड engine) — `wordRainCourse` / `mathRainCourse`
   जैसा एक और builder।
4. हिंदी "वाक्य-क्रम" (sentence-builder) — अभी सिर्फ़ अंग्रेज़ी (वाक्य बनाओ के 200 वाक्य)।

**हो चुका (इस चरण में):** falling sentence-builder (type-b, हर round से पहले 3-सेकंड "शब्द क्रम से चुनो" demo),
English: comparatives, voice, narration, one-word substitution; हिंदी: काल, शुद्ध वर्तनी; हिंदी-मोड में सब
लेवल/डेक शीर्षक हिंदी में (अंग्रेज़ी व्याकरण-शब्द हिंदी अर्थ के साथ)।

### Narration के बारे में
Indirect speech में काल-परिवर्तन (am → was, will → would…) **परीक्षा-नियम** है ("said" भूतकाल में हो तो काल
एक कदम पीछे)। असली अंग्रेज़ी में कभी-कभी काल नहीं बदलता; checker इसी परीक्षा-नियम को allow-list मानता है।
