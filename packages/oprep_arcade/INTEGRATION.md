# INTEGRATION — oprep_arcade (CORE के लिए)

## 1. pubspec.yaml (मुख्य ऐप)

```yaml
dependencies:
  oprep_arcade:
    path: ../packages/oprep_arcade
```

यह package साथ लाता है:
- `oprep_avatar` (path `../oprep_avatar`) — योद्धा और `WarriorLevel`; ऐप में पहले से है। Package उसे बदलता नहीं।
- `audioplayers ^6.8.1` — breakzone की वजह से ऐप में पहले से है (`audioplayers_android 5.3.0`)।
- `material_ui ^1.11.1` — ऐप वाला ही।

**कोई नई native dependency नहीं, कोई asset नहीं, कोई font नहीं।** Fonts: ऐप के `Mukta` और `SpaceGrotesk` family-नाम
(पहले से pubspec में)। Material Icons: `uses-material-design: true` (पहले से)।

## 2. Android

- **कोई permission नहीं।** आवाज़ memory से (WAV bytes, `BytesSource`) बजती है; haptics `HapticFeedback` से
  (VIBRATE permission नहीं चाहिए); इंटरनेट/Firebase नहीं।
- `BytesSource` को API 23+ चाहिए — ऐप का minSdk 24 ठीक है। अगर किसी फ़ोन पर आवाज़ fail हो तो खेल चलता रहता है
  (sound errors पकड़े जाते हैं)।
- AndroidManifest में कुछ नहीं जोड़ना। R8/proguard के अलग नियम नहीं।
- Performance: Math Dash एक `Ticker` + सादे shapes वाला `CustomPainter` है; योद्धा `RepaintBoundary` में है और सिर्फ़
  transform होता है (हर frame दोबारा नहीं बनता)। KenKen 6×6 बनाना < 2 ms।
- **APK पर असर (अनुमान, मापा नहीं):** नई native lib शून्य। Dart AOT code (~12.7k पंक्तियाँ) + सामग्री (~165 KB source,
  हिंदी UTF-8) → arm64 APK में लगभग **+0.7 से +1.0 MB**। कोई asset नहीं।

## 3. ऐप को क्या रखना है (host)

| चीज़ | कहाँ से |
|---|---|
| `spendableCoins`, `level` (`LevelSystem.levelFor(totalEarned)`) | wallet |
| `unlocked: Set<String>` | wallet; `onUnlock(id, price)` पर जोड़ें और price काटें (Pro/trial में price 0 आता है) |
| `ArcadeProgress` | `onProgress(p)` → `p.toJson()` सहेजें; खोलते समय `ArcadeProgress.fromJson` |
| `playMinutesToday` | **सिर्फ़ मज़ेदार खेलों** के मिनट: `onPlayEnded` में `!r.countsAsStudy` हो तो `r.durationSeconds` जोड़ें |
| study time | `r.countsAsStudy == true` (गणित-शाला, वाक्य बनाओ, शब्द-भंडार) → 4 घंटे के लक्ष्य और मिशन में गिनें |
| `bonusMinutesEarned` | `ArcadeRules.bonusMinutesFor(studyMinutes: आज की पढ़ाई, missionItemsDone: आज के पूरे मिशन-काम)` |
| `funCapMinutes` | न दें तो 10 (free) / 60 (Pro) |
| `onStartPlay(id, cost)` | सिक्के काटें, `true` लौटाएँ (`false` = रद्द) |
| `onNeedMore(need)` | **ऐप का popup** — "पढ़ाई करें" सुझाव (बचे मिशन, अगला topic, ग़लत प्रश्न, mock) सिक्कों के इनाम के साथ। `need.reason`: `coins` (`need.coinsShort`), `timeCap`, `level` (`need.levelNeeded` = `WarriorLevel` index) |
| `missionTask` | मिशन-काम "आज एक सीखने वाला खेल खेलें" बाकी हो तो `ArcadeMissionTask.forDay(progress, now)`; `r.missionDone == true` आने पर मिशन-काम पूरा |
| `trialAllFree: true` | अभी ट्रायल में — सब बिना सिक्कों के |

सिक्के **कभी** खेल से नहीं मिलते। `ArcadeResult` से बैज दे सकते हैं।

## 4. Play Console — content rating

प्रश्नावली में: **"Cartoon/fantasy violence against non-human creatures only."** "योद्धा बनाम राक्षस" में कार्टून राक्षस
(आलस, नींद, मोबाइल, डर — पढ़ाई के दुश्मन) एक "ज्ञान-किरण" (रोशनी की किरण, किताब से) से हारते हैं: वे चकराते हैं और
चमकती चिंगारियों में "पूफ़" हो जाते हैं। कोई ख़ून, चोट, हथियार से वार या इंसान निशाना नहीं। राक्षस का "वार" एक कार्टून
गोला है जो योद्धा की ऊर्जा घटाता है। योद्धा का खिलौना-ब्लास्टर (oprep_avatar) कभी नहीं चलता। बाकी खेलों में कोई हिंसा
नहीं। कोई चमकती/फ़्लैश करती रोशनी नहीं। कोई जुआ, in-app ख़रीद या पैसा इस package में नहीं।

## 5. Tests में

- असली audio plugin न चलाएँ: `sound: const SilentArcadeSound()` (या अपना fake `ArcadeSound`)।
- `haptics: false`, `now:` और `seed:` से तय golden।
- Fonts ऐप के `assets/fonts` से load होते हैं (`test/helpers.dart` देखें)।

## 6. सामग्री की जाँच

`kVocabReviewed = false` — शब्द-भंडार की पूरी सूची (`lib/src/vocab/vocab_en.dart`, `vocab_hi.dart`) **सार्वजनिक रिलीज़
से पहले ALFA शिक्षक जाँचें**। वाक्य बनाओ के 200 वाक्य (`lib/src/sentences/sentence_data.dart`) भी एक बार देख लें।
