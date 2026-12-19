# INTEGRATION — oprep_breakzone (CORE के लिए)

## 1. pubspec.yaml (मुख्य ऐप)
```yaml
dependencies:
  oprep_breakzone:
    path: ../packages/oprep_breakzone
```
यह package अपने साथ लाता है: `clock ^1.1.3`, `material_ui ^1.11.1` (ऐप वाला ही), और साझा `oprep_style` (path)। 19 दिसं 2026 से कोई संगीत/आवाज़ नहीं — `audioplayers` की ज़रूरत नहीं।
Fonts: package कोई font नहीं रखता — ऐप के `Mukta` और `SpaceGrotesk` family नाम से ही इस्तेमाल होते हैं (ऐप की pubspec में पहले से हैं)। Material Icons: `uses-material-design: true` (पहले से)।

## 2. Android
- **कोई permission या native plugin नहीं।**

## 3. ताला — "1 घंटे में 1 बार" (CORE का काम)
- ब्रेक **खोलते समय** `lastBreakAt = now` सहेजें (onFinished पर नहीं — वरना छात्र बीच में बंद करके दोबारा खोल सकेगा)।
- `now - lastBreakAt < 60 min` हो तो स्क्रीन न खोलें, संदेश: "अभी X मिनट बाद खुलेगा" (X = 60 − बीते मिनट, ऊपर गोल)। यह पाठ ऐप की `l10n.dart` में रखें।
- ब्रेक का समय **पढ़ाई-समय में न जोड़ें**, और **कोई सिक्के नहीं**।

## 4. Callbacks
| Callback | कब |
|---|---|
| `onFinished()` | उलटी गिनती 0 पर — सिर्फ़ एक बार; "ब्रेक पूरा — चलिए वापस पढ़ाई पर" कार्ड दिखता है। |
| `onBackToStudy()` | अंत-कार्ड का "पढ़ाई पर लौटें" या ऊपर का ✕ (जल्दी बंद)। आमतौर पर `Navigator.pop`। न दें तो स्क्रीन ख़ुद `maybePop` करती है। |


## 5. Tests में
Timer `package:clock` से चलता है, इसलिए `tester.pump(Duration(seconds: 301))` से अंत-कार्ड तक पहुँचा जा सकता है।
