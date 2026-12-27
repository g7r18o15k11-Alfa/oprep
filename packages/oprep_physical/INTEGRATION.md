# oprep_physical — मुख्य ऐप (CORE) में जोड़ने के लिए

## 1. pubspec.yaml (app)
```yaml
dependencies:
  oprep_physical:
    path: ../packages/oprep_physical
```
Package की अपनी dependencies (अपने-आप आएँगी):
| package | version | क्यों |
|---|---|---|
| `material_ui` | ^1.11.1 | v0.1 की तरह Material widgets (app का `^1.1.0` इसी से resolve होगा) |
| `geolocator` | ^14.1.2 (geolocator_android 5.2.1) | GPS + Android foreground service (type `location`) |
| `flutter_tts` | ^4.2.5 | हर कि.मी./रफ़्तार घटने पर आवाज़ |

Fonts: package `Mukta` और `SpaceGrotesk` family नाम इस्तेमाल करता है — app की pubspec में ये पहले से हैं; कुछ नहीं करना।
`uses-material-design: true` app में पहले से है (Icons के लिए)।

## 2. AndroidManifest.xml (`android/app/src/main/AndroidManifest.xml`)
`<manifest>` के सीधे अंदर:
```xml
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION" />
<uses-permission android:name="android.permission.WAKE_LOCK" />
<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
```
- **`ACCESS_BACKGROUND_LOCATION` मत जोड़ें** — निदेशक का फ़ैसला: केवल foreground location।
- `FOREGROUND_SERVICE_LOCATION` Android 14+ पर location-type foreground service के लिए ज़रूरी है। geolocator का README कहता है
  कि plugin इसे खुद merge करता है, पर 5.2.1 के plugin manifest में यह पंक्ति नहीं मिली — इसलिए app में ख़ुद लिखें (दोहराव से नुकसान नहीं)।
- `WAKE_LOCK`: package `enableWakeLock: true` रखता है ताकि स्क्रीन बंद होने पर GPS updates रुकें नहीं।
- `POST_NOTIFICATIONS` (Android 13+): इसके बिना भी service चलती है, पर notification drawer में नहीं दिखती।
  Package इसे runtime पर नहीं माँगता; चाहें तो CORE पहली दौड़ से पहले माँगे (जैसे `permission_handler` से)।

Service declaration: geolocator का अपना manifest इसे merge कर देता है, अलग से लिखने की ज़रूरत नहीं:
```xml
<service android:name="com.baseflow.geolocator.GeolocatorLocationService"
         android:enabled="true" android:exported="false"
         android:foregroundServiceType="location" />
```

flutter_tts (Android 11+, package visibility) — `<manifest>` के अंदर:
```xml
<queries>
  <intent>
    <action android:name="android.intent.action.TTS_SERVICE" />
  </intent>
</queries>
```

## 3. SDK / build
- **minSdk 24** (Android 7) — flutter_tts 4.2.5 का minSdk 24 है; ARCHITECTURE के नियम से मेल। geolocator `flutter.minSdkVersion` लेता है।
- **compileSdk 36** — flutter_tts 4.2.5 `compileSdk 36` से बनता है; app का compileSdk भी 36 (या `flutter.compileSdkVersion` अगर वह ≥36 है)।
- flutter_tts Kotlin 2.2.20 plugin और Java/JVM target 11 इस्तेमाल करता है; geolocator Google Play Services Location 21.2.0।
- Linux पर यहाँ APK build नहीं की गई (केवल `flutter analyze` + `flutter test`)। पहली APK build पर Kotlin/AGP version मेल जाँचें।

## 4. Play Console (निदेशक/CORE के लिए नोट — Play Console को इस agent ने नहीं छुआ)
- Foreground service (type location) इस्तेमाल करने वाले ऐप को Play Console में **Foreground service permissions declaration**
  भरना होता है (क्या काम, user-initiated है या नहीं; अक्सर छोटा video माँगा जाता है)। यहाँ: "user एक दौड़ शुरू करता है; स्क्रीन बंद होने पर भी
  दूरी नापने के लिए location FGS, दौड़ ख़त्म होते ही बंद"।
- **Data safety**: Precise location — app functionality; package इसे कहीं नहीं भेजता (route host को `RunSession.route` में मिलता है,
  स्थानीय मीटर में, lat/lon नहीं)। अगर CORE बाद में Firebase पर भेजे तो Data safety बदलें।
- Privacy policy में GPS दौड़ का उल्लेख जोड़ें।

## 5. ऐप में इस्तेमाल
```dart
PhysicalHome(
  exam: PetExam.fromId(state.examId),
  gender: PetGender.fromId(state.gender),
  lang: state.lang,
  petTestOpen: DateTime.now().weekday == DateTime.monday, // सोमवार टेस्ट-दिवस (रविवार आराम), केवल 'pet_test' सिक्कों के लिए
  petHistory: state.petTests, runHistory: state.runs, weightLog: state.weights, profile: state.body,
  onExamChanged: state.setPetExam,
  onPetTestSaved: state.addPetTest, // mergePetEntry से: उसी दिन की entry बदले, दोहराए नहीं
  onRunSaved: state.addRun,
  onWeightSaved: state.addWeight, onProfileChanged: state.setBody,
  onCoins: (c, reason) => state.addCoins(c, reason),
  onRecord: state.addRecord,
)
```
- सब models `toJson()/fromJson()` से SharedPreferences/Firebase में रखें। PET का स्कोर store न करें — `PetEngine.score` से निकालें।
- Leaderboard (सोमवार शाम 6 बजे, फ़िज़िकल रैंक अलग) के लिए सिपाही का `PetEngine.score(...).total` और बाकी परीक्षाओं का `qualified` + दौड़ का समय काम आएगा
  — यह हिस्सा Firebase के बाद, CORE में।
- RunWatchScreen खुला रहने पर back-button live दौड़ में बंद है (`PopScope`)। दौड़ चलते समय ऐप को kill करने पर दौड़ खो जाती है
  (foreground-only डिज़ाइन; background isolate नहीं)।
