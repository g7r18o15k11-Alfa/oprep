# ALFA Study (Android)
वेबसाइट alfaacademy.in की दुकान, रीडर और क्लास को चलाने वाला ऐप। PDF ऐप के अंदर पेज-पेज खुलती है, फ़ाइल बाहर नहीं जाती, स्क्रीनशॉट चालू है।
- ऐप में कोई चाबी, दाम या ताला नहीं। लॉगिन: Google (Credential Manager)। भुगतान: Razorpay SDK, पक्का सर्वर करता है।
- पन्ने से जोड़: `window.AlfaApp.login(clientId)` → `alfaLogin(token)`, `AlfaApp.pay(options)` → `alfaPaid(true|false)`।
- signed APK केवल निदेशक की हाँ के बाद।
