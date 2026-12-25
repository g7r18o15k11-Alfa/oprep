# OPrep Study Bot 🤖 — WebView-स्लॉट (खंड SB)

`site/` = Study Bot v5 (25 दिसं 2026) का पैकेज। स्रोत-प्रति: `/mnt/project-files/study_bot/site_v5/` (v4 का पास हुआ पैकेज `study_bot/site/` में जस का तस रखा है)।
यह README `site/` के बाहर है और bundle में नहीं जाता।

## v5 में क्या बदला (एक नज़र में)
- बॉट अब ऐप के जाँचे हुए हिंदी+English पैक (`assets/content/<exam>/`) पर चलता है, इसलिए भाषा, परीक्षा, विषय और Pro का ताला ऐप जैसा ही रहता है।
- `pack.js` (Web Worker): पैक पढ़ना, वन-लाइनर/MCQ/PYQ की सूची, टॉपिक-खोज, टाइप किए सवाल का जवाब। भाषा कभी नहीं मिलाता: English अधूरी हो तो वह पंक्ति छोड़ता है और गिनती बताता है।
- `guide.js` (app.js के बाद लोड): विषय › अध्याय › टॉपिक के बटन, "इस टॉपिक पर क्या चाहिए?" (नोट्स, वन-लाइनर, MCQ, PYQ), नीचे से खुलने वाला मेन्यू, भाषा/परीक्षा बदलना, लिखे हुए आदेश ("change subject to biology")।
- `engine.js` + `data/` (v4 का बड़ा हिंदी बैंक, 3 विषय) अब पहली ज़रूरत पर ही खुलता है: केवल देवनागरी सवाल जो पैक में नहीं मिले, और "दरोगा में बौद्ध धर्म के प्रश्न" जैसे परीक्षा-टैग वाले सवाल।
- जवाब के नियम: शब्द मिलने भर से जवाब नहीं। क्रम-शब्द (प्रथम/first), सबसे-वाले शब्द, उप/vice, अंक, अकेले अक्षर (विटामिन C), कब/कौन/कहाँ का मेल और शब्दों की निकटता जाँची जाती है; शक हो तो "नहीं मिला" और टॉपिक के बटन।

## खोल और पैकेज के बीच का अनुबंध
- खोल `<head>` में `window.OPREP = {v:1, lang, exam, pro, free, exams, content:'__content/'}` डालता है (`studyBotConfigJs`)।
- लोकल सर्वर का नया रास्ता `/<token>/__content/<exam>/<path>.json` → asset `assets/content/<exam>/<path>.json.gz`, `Content-Encoding: gzip` के साथ (`studyBotResolve`)।
- बॉट → ऐप: `OPrepStudyBot.postMessage('{"t":"open","k":"notes"|"pro","exam":…,"topic":…}')`; ऐप → बॉट: `window.__oprepPro(bool)`।
- `window.OPREP` न हो (सादा ब्राउज़र) तो पैकेज पुराने v4 ढंग से चलता है।

## जाँच
- `flutter test test/study_bot_v5_test.dart test/study_bot_slot_test.dart test/study_bot_voice_test.dart` (नई checkout में golden के लिए `--update-goldens`)।
- ब्राउज़र में छात्र की तरह: `/mnt/project-files/study_bot/dev_v5/serve.js` (पोर्ट 8765; `?lang=en&exam=daroga&pro=1`) और `pw2.js` (360×740 पर लिखे हुए कदम)।
- नया उप-फ़ोल्डर जुड़े तो ही `pubspec.yaml` बदलें; v5 में कोई नया फ़ोल्डर नहीं जुड़ा।

## खोल (lib/screens/study_bot.dart) क्या करता है
- पैकेज `new Worker('pack.js')` / `new Worker('engine.js')` + worker में `fetch(…)` से सामग्री लेता है — `file://` पर दोनों विफल। इसलिए ऐप का अपना लोकल
  सर्वर (केवल `127.0.0.1`, तय पोर्ट 47391 ताकि localStorage बचे, हर बार नया गुप्त token-पथ, केवल GET/HEAD, केवल `site/` की फ़ाइलें
  + ऐप के Mukta फ़ॉन्ट `__oprep/fonts/`)। Android: `res/xml/network_security_config.xml` में केवल 127.0.0.1/localhost पर cleartext।
- शिम: `window.Android.openUrl` (बाहरी लिंक → url_launcher), `window.alfaBack` (शीट → ☰ पैनल → सहेजी चैट → स्क्रीन बंद), Mukta @font-face।
- textZoom 100, pinch-ज़ूम बंद, overscroll नहीं; ऊपर Flutter का PageTitle "OPrep Study Bot 🤖"।
- पैकेज नए `window.*` हुक माँगे (जैसे `OPrepSTT`, `alfaBack`) तो शिम में जोड़ें — पैकेज नहीं।
