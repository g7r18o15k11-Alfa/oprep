# OPrep — ऐप बंद होने पर भी सूचना (Cloud Functions) · एक बार का काम

**कब:** जब Firebase प्रोजेक्ट `oprep-c9bea` पर **Blaze plan** चालू हो जाए। उससे पहले कुछ नहीं करना है —
ऐप बिना इनके भी पूरा चलता है (ऐप खुला हो या पीछे चल रहा हो, तब सूचनाएँ ऐप ख़ुद दिखाता है)।

**क्या करते हैं:** कोई चुनौती दे/स्वीकार करे/खेल ले, दोस्ती का निवेदन आए या माना जाए, कोई "साथ पढ़ें" या
Coin Loot में बुलाए, या स्टडी ग्रुप में जोड़े — तो उस छात्र के फ़ोन पर सूचना, **ऐप बंद होने पर भी**।
- सूचना में सिर्फ़ username और खेल/टॉपिक का नाम। कोई अंक, असली नाम, फ़ोन नंबर नहीं। Analytics नहीं।
- छात्र ने सेटिंग में जो प्रकार बंद किया, वह नहीं भेजा जाता। बेकार (पुराने) token अपने-आप हटते हैं।
- क्षेत्र: `asia-south1` (मुंबई) — Firestore वहीं है। 256 MB, अधिकतम 5 instance (छोटा ख़र्च)।

## कदम (कंप्यूटर पर, एक बार — लगभग 10 मिनट)

1. Node.js 22 लगाएँ (https://nodejs.org → "22 LTS")।
2. यह folder (`functions/` वाला zip) खोलें; उसके **ऊपर वाले** folder में `firebase.json` होना चाहिए
   (zip में साथ है)। Terminal / Command Prompt उसी ऊपर वाले folder में खोलें।
3. Firebase का औज़ार लगाएँ और अपने Google खाते से जुड़ें (वही खाता जिससे Firebase console खुलता है):
   ```
   npm install -g firebase-tools
   firebase login
   ```
4. प्रोजेक्ट चुनें:
   ```
   firebase use oprep-c9bea
   ```
5. Functions की ज़रूरी चीज़ें और deploy:
   ```
   cd functions
   npm install
   npm test            (बस जाँच — "pass 5" दिखना चाहिए)
   cd ..
   firebase deploy --only functions
   ```
   पहली बार Firebase कुछ Google Cloud API (Cloud Functions, Cloud Build, Artifact Registry, Eventarc, Pub/Sub)
   चालू करने को पूछ सकता है — "Yes / y" दें। 3–8 मिनट लगते हैं। अंत में 6 functions दिखेंगे:
   `duelWritten, friendCreated, friendUpdated, togetherInvite, lootInvite, groupMembers`।
   (v0.3.6: पुराने `challengeCreated, challengeUpdated` हटाने को CLI पूछेगा — "y"। विवरण: ../../challenge_audit/DEPLOY.md)
6. जाँच: दो फ़ोन पर दो अलग Google खातों से login करें, दोस्त बनें, फिर एक फ़ोन का OPrep पूरी तरह बंद करें
   (हाल के ऐप से हटा दें) और दूसरे फ़ोन से चुनौती दें — बंद वाले फ़ोन पर सूचना आनी चाहिए।

## ध्यान दें
- **Firestore नियम** (`firestore.rules`) अलग से Firebase console → Firestore → Rules में paste करके Publish करें
  (Blaze का इंतज़ार नहीं — अभी ही)। Functions नियमों से नहीं रुकते (Admin SDK), इसलिए इनमें हर जाँच अपनी है।
- `functions/` में कोई पासवर्ड/चाबी नहीं है; Firebase login से ही अनुमति मिलती है।
- बंद करना हो: `firebase functions:delete duelWritten friendCreated friendUpdated togetherInvite lootInvite groupMembers --region asia-south1`
- ख़र्च: Blaze में Cloud Functions के हर महीने 20 लाख बुलावे मुफ़्त हैं; इतने छात्रों के लिए आम तौर पर ₹0।
  Google Cloud console → Billing में बजट-चेतावनी (जैसे ₹100) ज़रूर लगाएँ।

---
## English (short)
After enabling **Blaze**: install Node 22 → `npm i -g firebase-tools` → `firebase login` → `firebase use oprep-c9bea` →
`cd functions && npm install && npm test && cd ..` → `firebase deploy --only functions` (region asia-south1, 6 functions; v0.3.6 removes challengeCreated/challengeUpdated, adds duelWritten).
The app works fully without these (in-app listeners show notifications while the app is alive). Tokens live in
`users/{uid}/private/push` (owner-only by the existing rules); the app removes them on logout and account deletion.
