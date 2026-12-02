# v0.3.7 साथी-हिस्सा — deploy नोट्स (निदेशक की "हाँ" के बाद ही)

कुछ भी deploy नहीं किया गया है। क्रम: **1) Firestore नियम → 2) Cloud Functions → 3) APK**।

## मूल कारण (लाइव चैलेंज "सर्वर ने अनुमति नहीं दी")
ऐप भेजने से पहले `duel/{मैं}_{दोस्त}` पढ़ता था ("पिछला मैच है?")। पहली बार उस दोस्त को भेजते समय वह दस्तावेज़ था ही नहीं;
नियम `allow get: if isA() || isB()` में `resource.data.a` पढ़ा जाता है, जो न-मौजूद दस्तावेज़ पर `null` है → पढ़ना
permission-denied → न्योता कभी बना ही नहीं → दोस्त को popup/push भी नहीं। emulator tests सीधे `setDoc` करते थे (पहले पढ़ते
नहीं थे), इसलिए पास होते रहे। अब: `firebase/tests/v037.test.mjs` v0.3.6 के नियमों पर यही विफलता दोहराता है।
- **ऐप (v0.3.7) पुराने नियमों पर भी ठीक चलेगा** (इनकार = "नहीं है" माना जाता है) — यानी चैलेंज का सुधार नियम deploy किए बिना भी काम करेगा।
- नियम v0.3.7 भी न-मौजूद पढ़ना मानते हैं (`resource == null`) — इससे कुछ पता नहीं चलता।

## 1) Firestore नियम (console → Firestore → Rules → paste → Publish)
फ़ाइल: `challenge_audit/OPrep-firestore-rules-v0.3.7.txt` (= `firebase/firestore.rules`)। emulator tests: **109/109 pass**
(पुराने 99 + नए 10, `tests/v037.test.mjs`; Coin Loot "शुरू" वाला test नए नियम के हिसाब से बदला)।

| जगह | बदलाव |
|---|---|
| `duel/{mid}` get | न-मौजूद दस्तावेज़ पढ़ना भी (`signedIn() && (resource == null \|\| player())`) |
| `loot/{rid}` शुरू | **कोई भी खिलाड़ी** (सिर्फ़ host नहीं); 2 या 4 खिलाड़ी (4 वाले कमरे में 2 भी, 1 बनाम 1); बाकी वही (सब तैयार, टीमें बराबर) |
| `lootInv/{uid}/list/{rid}` | update की अनुमति = "दोस्त को फिर याद दिलाएँ" (वही भेजने वाला, नया `at`, 20 s में एक) |
| `ticker/{uid}_{k}` | **नया** — "अभी क्या हो रहा" (username से; अपने ही username से लिखें; 5 मिनट में एक; सब login पढ़ें; अपना मिटाएँ) |
| `photo/{uid}` | **नया** — दोस्तों वाली फ़ोटो (≤ 60 KB bytes); पढ़ें सिर्फ़ ख़ुद + आपसी मित्र; list नहीं |

नियम पहले न लगें तो (नया ऐप, पुराने नियम): Coin Loot में दोस्त (non-host) "चालू करें" दबाए तो इनकार; 4 वाले कमरे में 2 से
शुरू नहीं; "फिर याद दिलाएँ" = "थोड़ा रुककर…"; ticker/फ़ोटो नहीं लिखे जाते। बाकी (लाइव चैलेंज भी) चलता है।
कोई नया index नहीं (ticker: सिर्फ़ `orderBy at` — एक-field index अपने-आप)।

## 2) Cloud Functions (asia-south1, Node 22)
```
cd firebase/functions && npm install && npm test      # 8/8 pass (text + duel + social)
cd .. && firebase deploy --only functions --project oprep-c9bea
```
| function | बदलाव |
|---|---|
| `groupMessage` | **नया** (`groups/{gid}/messages/{mid}` onCreate) — लेखक को छोड़कर हर सदस्य को push "@u ने "ग्रुप" में लिखा" + संदेश का अंश (80 अक्षर); tag `gm:{gid}`; सेटिंग "स्टडी ग्रुप" बंद = नहीं; छूने पर वही चैट |
| `lootInviteW` | **नया नाम** (onWritten): नया न्योता **या "फिर याद दिलाएँ"** पर push; data `{open: loot, code}` → छूते ही सीधे कमरे में |
| `togetherInviteW` | **नया नाम** (onWritten): नया/दोबारा न्योता पर push; data `{open: together, gid}` |
| `lootInvite`, `togetherInvite` | **हटाने हैं** (trigger का प्रकार created → written उसी नाम पर नहीं बदलता)। CLI पूछेगा "delete?" → **y** |
| `duelWritten`, `friendCreated`, `friendUpdated`, `groupMembers` | बदलाव नहीं |

## 3) APK (v0.3.7+16 — version आप बढ़ाएँगे)
- `MainActivity.kt`: सूचना छूने पर सही पन्ना (`open` = loot/group/together/friends/qa + code/gid…; हर सूचना का अपना PendingIntent)।
  `main.dart` में एक पंक्ति: `open` → `screens/inbox.dart openPushTarget`। **कोई नई अनुमति नहीं** (कैमरा: image_picker का
  ACTION_IMAGE_CAPTURE पहले से घोषित CAMERA अनुमति माँगता है; गैलरी = सिस्टम Photo Picker) — build के बाद `aapt2 dump permissions` = 15।
- Kotlin इस session में compile नहीं हुआ (Gradle नहीं चलाया) — पहला build देखें।

## 4) दो-फ़ोन जाँच (deploy के बाद)
1. A → नए दोस्त B को पहली बार लाइव चैलेंज → भेजा जाए, B पर popup (ऐप खुला) / सूचना (ऐप बंद)।
2. साथ पढ़ें: A टॉपिक चुनकर भेजे → B popup पर "जुड़ें" → **B पर वही नोट्स खुलें, A पर भी अपने-आप** (A पर ऊपर पत्ता "@B जुड़ गए")।
3. Coin Loot: A कमरा बनाए → "दोस्त को बुलाएँ" → B popup "जुड़ें (20 सिक्के)" → B सीधे कमरे में, दोनों "तैयार" → **B भी** "चैलेंज चालू करें" दबा सके।
   B न आए तो A पर "@B को फिर याद दिलाएँ" (B को फिर push)।
4. ग्रुप में B लिखे → A पर ऊपर पत्ता + घंटी में; A का ऐप बंद हो तो push (groupMessage)।
5. घंटी: हर टैब में लाल गिनती; सूची की पंक्ति छूकर सही पन्ना; "सब पढ़ लिया"।
6. फ़ोटो: A "मेरी फ़ोटो" लगाए → B (आपसी दोस्त) को मित्र-सूची/पत्रक में दिखे; C (अनजान) को लीडरबोर्ड में कार्टून ही।
