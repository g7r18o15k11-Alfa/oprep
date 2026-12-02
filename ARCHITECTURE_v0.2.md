# OPrep v0.2 — निर्माण-ढाँचा (सभी coding agents के लिए)

## स्रोत-दस्तावेज़ (पहले पढ़ें)
- **पूरी तय योजना:** `/home/claude/out/memory/project-04-oprep-app.md`. निदेशक के सारे फ़ैसले यहीं हैं। नीचे का "v0.2 — उपयोगकर्ता की माँगें" वाला भाग अंत तक पढ़ें। बाद के फ़ैसले पहले वालों को बदलते हैं, जैसे "मैं" टैब का नाम अब "My Progress" है, सिपाही-अवतार की जगह universal योद्धा है, वगैरह।
- **v0.1 का code (आधार):** `/home/claude/oprep/app/`. Flutter 3.50.1 (`/home/claude/flutter/bin`), Dart 3.14। Material के लिए **`package:material_ui/material_ui.dart`** इस्तेमाल होता है, `flutter/material` नहीं। रंग, फ़ॉन्ट (Mukta, SpaceGrotesk) और widgets `lib/ui.dart` में हैं, भाषा-पाठ `lib/l10n.dart` में।
- **निकाली गई सामग्री:** `/home/claude/oprep/content/<exam>/`. ढाँचा `content/SCHEMA.md` में है, रिपोर्ट `REPORT*.md` में।
- **परीक्षा-जानकारी:** `content/<exam>/info.json`. इसमें PET नियम, पैटर्न और negative marking हैं, हर तथ्य के स्रोत के साथ।

## मूल नियम (सबके लिए)
1. **रूप वही रहेगा:** गहरा `#0B0E14`, नींबू-हरा `#C9F24D`, Mukta और SpaceGrotesk फ़ॉन्ट। निदेशक को यही थीम पसंद है।
2. **कोई शब्द सीधे code में नहीं।** सारा पाठ हिंदी + English भाषा-map से आए। Package अपना छोटा `strings.dart` रखें, जिसमें `hi` और `en` दोनों हों।
3. **ईमानदारी:** नक़ली छात्र, नक़ली रैंक या नक़ली ऑनलाइन-गिनती **कभी नहीं**। जो हिस्सा backend (Firebase) के बिना नहीं चल सकता, वह साफ़ "Firebase जुड़ने पर / जल्द" दिखाए। नमूना-सामग्री पर "नमूना" लिखा हो।
4. **तथ्य:** परीक्षा-नियम सिर्फ़ `info.json` से लें, अंदाज़े से कुछ न भरें। `flag` वाले, `answer: null` वाले, और चित्र-आधारित (जिनका पाठ या विकल्प ख़ाली है) प्रश्न ऐप में न दिखें।
5. **बटन आसानी से दबें:** हर बटन कम-से-कम 44 px। Android 7 (minSdk 24) पर चले।
6. Flutter commands चलाने से पहले `export PATH=/home/claude/flutter/bin:$PATH`। `flutter analyze` 0 issue रहे, और tests लिखें।
7. **बाहरी सामग्री नहीं:** कॉपीराइट वाली कोई चीज़ नहीं, न images, न आवाज़, न fonts। चित्र CustomPainter से बनाएँ। आवाज़ code से synthesize करें, या पूरी तरह मुक्त लाइसेंस (CC0) वाली हो और लाइसेंस साथ में लिखा हो।
8. **Drive और Play Console को न छुएँ।** सिर्फ़ अपनी दी गई directory में काम करें।

## बँटवारा (हर agent सिर्फ़ अपनी directory में लिखे)
| Agent | Directory | क्या देगा |
|---|---|---|
| CORE | `/home/claude/oprep/app/` (मुख्य ऐप) + `/home/claude/oprep/tools/content_pack/` | ऐप का ढाँचा, सामग्री-loader, इंजन, सारी मुख्य स्क्रीनें, packages जोड़ना, APK |
| PHYSICAL | `/home/claude/oprep/packages/oprep_physical/` | परीक्षा-वार PET, GPS रनिंग घड़ी, BMI और लंबाई-वज़न, workout सुझाव |
| AVATAR | `/home/claude/oprep/packages/oprep_avatar/` | कार्टून योद्धा (8 लेवल + दुकान की चीज़ें), लेवल-बिल्ला, सिक्के उड़ने का animation |
| BREAKZONE | `/home/claude/oprep/packages/oprep_breakzone/` | 3 छोटे खेल, सुकून की आवाज़ें, 5 मिनट का ब्रेक-timer |

- हर package एक अलग Flutter package होगा (`flutter create --template=package` से), जिसका अपना `pubspec.yaml` और tests हों। मुख्य ऐप उसे `path:` dependency से जोड़ेगा।
- **सिर्फ़ CORE** मुख्य ऐप की `pubspec.yaml` और `AndroidManifest.xml` बदलेगा। Package agents अपनी ज़रूरतें, जैसे Android permissions या manifest की पंक्तियाँ, `INTEGRATION.md` में लिखें।
- हर package की **सार्वजनिक API** उसकी `lib/<package>.dart` से export हो, और `README.md` में साफ़ लिखी हो। इसमें बताएँ कि कौन-सा widget या class, कौन-से parameters, और कौन-से callbacks हैं (जैसे `onCoinsEarned(int)`, `onStudySeconds(int)`)। सिक्के, समय और पढ़ाई का हिसाब मुख्य ऐप रखेगा; package सिर्फ़ callback देगा।
- भाषा: हर package के widget में `lang` parameter हो (`'hi'` या `'en'`)।

## सामग्री ऐप में कैसे जाएगी (CORE)
ट्रायल के लिए सामग्री **APK के अंदर** रहेगी, gzip किए हुए JSON chunks के रूप में (`assets/content/<exam>/…`)। माप: सिपाही के प्रश्न gzip के बाद लगभग 4.2 MB, दरोगा लगभग 0.95 MB, NTPC लगभग 2.2 MB। एक बार खुली हुई सामग्री फ़ोन में cache होगी।

आगे Firebase से नई सामग्री आएगी, इसलिए loader को एक `ContentSource` interface के पीछे रखें: `AssetContentSource` अभी, और `RemoteContentSource` बाद में।
