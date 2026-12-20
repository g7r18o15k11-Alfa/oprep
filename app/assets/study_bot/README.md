# OPrep Study Bot 🤖 — WebView-स्लॉट (खंड SB)

`site/` = `/mnt/project-files/study_bot/site/` की **हूबहू प्रति** (index.html, app.js, engine.js, data/*.json)। इसमें कभी हाथ से बदलाव नहीं।
यह README `site/` के बाहर है और bundle में नहीं जाता।

## अंतिम/नया पैकेज आने पर
1. `rm -rf app/assets/study_bot/site && cp -r /mnt/project-files/study_bot/site app/assets/study_bot/` (`diff -r` से मिलान करें)।
2. `flutter test test/study_bot_slot_test.dart` — "डिस्क की हर फ़ाइल bundle में" वाला test खुद बताएगा कि कोई नया उप-फ़ोल्डर pubspec में नहीं है।
3. **केवल तब**: `pubspec.yaml` में `- assets/study_bot/site/data/` के नीचे उसी ढंग से नया फ़ोल्डर जोड़ें
   (जैसे `    - assets/study_bot/site/img/`; Flutter उप-फ़ोल्डर अपने-आप नहीं लेता)। Dart कोड नहीं बदलना पड़ता।

## खोल (lib/screens/study_bot.dart) क्या करता है
- पैकेज `new Worker('engine.js')` + worker में `fetch('data/…')` से बैंक लेता है — `file://` पर दोनों विफल। इसलिए ऐप का अपना लोकल
  सर्वर (केवल `127.0.0.1`, तय पोर्ट 47391 ताकि localStorage बचे, हर बार नया गुप्त token-पथ, केवल GET/HEAD, केवल `site/` की फ़ाइलें
  + ऐप के Mukta फ़ॉन्ट `__oprep/fonts/`)। Android: `res/xml/network_security_config.xml` में केवल 127.0.0.1/localhost पर cleartext।
- शिम: `window.Android.openUrl` (बाहरी लिंक → url_launcher), `window.alfaBack` (शीट → ☰ पैनल → सहेजी चैट → स्क्रीन बंद), Mukta @font-face।
- textZoom 100, pinch-ज़ूम बंद, overscroll नहीं; ऊपर Flutter का PageTitle "OPrep Study Bot 🤖"।
- पैकेज नए `window.*` हुक माँगे (जैसे `OPrepSTT`, `alfaBack`) तो शिम में जोड़ें — पैकेज नहीं।
