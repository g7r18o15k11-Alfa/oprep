# INTEGRATION — oprep_breakzone (CORE के लिए)

## 1. pubspec.yaml (मुख्य ऐप)
```yaml
dependencies:
  oprep_breakzone:
    path: ../packages/oprep_breakzone
```
यह package अपने साथ लाता है: `audioplayers ^6.8.1` (Android: `audioplayers_android 5.3.0`), `clock ^1.1.3`, `material_ui ^1.11.1` (ऐप वाला ही)।
Fonts: package कोई font नहीं रखता — ऐप के `Mukta` और `SpaceGrotesk` family नाम से ही इस्तेमाल होते हैं (ऐप की pubspec में पहले से हैं)। Material Icons: `uses-material-design: true` (पहले से)।

## 2. Android
- **कोई permission नहीं चाहिए।** आवाज़ memory से बजती है (कोई फ़ाइल/इंटरनेट नहीं), `AndroidManifest.xml` में कुछ नहीं जोड़ना।
- `audioplayers_android 5.3.0`: `compileSdk 36`, minSdk 19 (ऐप का minSdk 24 ठीक है — `BytesSource` को API 23+ चाहिए), Kotlin JVM target 17 — ऐप का Gradle/AGP Java 17 पर हो (Flutter 3.50 का template पहले से है)।
- Audio focus: audioplayers डिफ़ॉल्ट रूप से focus लेता है, यानी ब्रेक की आवाज़ शुरू होने पर किसी और ऐप का गाना रुक सकता है — ब्रेक के लिए यह ठीक है।
- Release build में R8/proguard के लिए अलग नियम ज़रूरी नहीं (plugin अपने consumer rules देता है)।
- APK पर असर: लगभग नगण्य (कोई audio asset नहीं; बस plugin का छोटा native code)।

## 3. ताला — "1 घंटे में 1 बार" (CORE का काम)
- ब्रेक **खोलते समय** `lastBreakAt = now` सहेजें (onFinished पर नहीं — वरना छात्र बीच में बंद करके दोबारा खोल सकेगा)।
- `now - lastBreakAt < 60 min` हो तो स्क्रीन न खोलें, संदेश: "अभी X मिनट बाद खुलेगा" (X = 60 − बीते मिनट, ऊपर गोल)। यह पाठ ऐप की `l10n.dart` में रखें।
- ब्रेक का समय **पढ़ाई-समय में न जोड़ें**, और **कोई सिक्के नहीं**।

## 4. Callbacks
| Callback | कब |
|---|---|
| `onFinished()` | उलटी गिनती 0 पर — सिर्फ़ एक बार; "ब्रेक पूरा — चलिए वापस पढ़ाई पर" कार्ड दिखता है, आवाज़ रुकती है। |
| `onBackToStudy()` | अंत-कार्ड का "पढ़ाई पर लौटें" या ऊपर का ✕ (जल्दी बंद)। आमतौर पर `Navigator.pop`। न दें तो स्क्रीन ख़ुद `maybePop` करती है। |

स्क्रीन हटते ही (dispose) आवाज़ बंद हो जाती है; ऐप background में जाए तो pause, लौटे तो resume।

## 5. Tests में
Widget tests में असली audio plugin न चलाएँ — `soundPlayer:` में नक़ली `NatureSoundPlayer` दें (उदाहरण: `test/screen_test.dart` का `FakePlayer`)। Timer `package:clock` से चलता है, इसलिए `tester.pump(Duration(seconds: 301))` से अंत-कार्ड तक पहुँचा जा सकता है।
