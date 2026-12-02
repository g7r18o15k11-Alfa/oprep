# v0.3.6 लाइव मैच — deploy नोट्स (निदेशक की "हाँ" के बाद ही)

कुछ भी deploy नहीं किया गया है। क्रम: **1) Firestore नियम → 2) Cloud Functions → 3) APK**।

## 1) Firestore नियम (console → Firestore → Rules → paste → Publish)
- फ़ाइल: `challenge_audit/OPrep-firestore-rules-v0.3.6.txt` (= `firebase/firestore.rules`)।
- नया: `duel/{a}_{b}` (+ `p/{uid}` "मैं हूँ", `ans/{seed}_{i}_{uid}` उत्तर) और `clock/{uid}` (घड़ी-मिलान)। बाकी नियम वैसे ही
  (पुराना `challenges/` भी — सिर्फ़ पुराने दस्तावेज़ पढ़ने/मिटाने को)।
- emulator tests: `cd firebase && npm test` → **99/99 pass** (पुराने 83 + नए 16, `tests/live.test.mjs`)।
- नियम पहले न लगें तो नया ऐप चैलेंज भेजते समय "सर्वर ने अनुमति नहीं दी" (cl_rules) दिखाएगा।
- कोई नया index नहीं चाहिए (सिर्फ़ `where b ==` / `where a ==`)।

## 2) Cloud Functions (asia-south1, Node 22)
```
cd firebase/functions && npm install && npm test      # 5/5 pass (text + duel)
cd .. && firebase deploy --only functions --project oprep-c9bea
```
| function | बदलाव |
|---|---|
| `duelWritten` | **नया** (`duel/{mid}` onDocumentWritten): नया न्योता → b को data-only high-priority push (ttl = बचा समय ≤ 2 मिनट; ऐप उस पर "स्वीकार करें" बटन बनाता है); स्वीकार → transaction में `startAt = सर्वर-समय + 4 s` (भेजने वाला 15 s के अंदर मौजूद हो तो, वरना मैच बंद)। |
| `lootInvite` | बदला: push में `data.open = "loot"` (सूचना छूने पर Coin Loot खुलता है)। |
| `challengeCreated`, `challengeUpdated` | **हटाए** (पुराना 48 घंटे वाला तरीक़ा)। deploy के समय CLI पूछेगा "delete these functions?" → **y** (या `--force`)। |
| `friendCreated`, `friendUpdated`, `togetherInvite`, `groupMembers` | बदलाव नहीं (shared `notify()` helper का अंदरूनी ढाँचा बदला)। |

Functions के बिना भी ऐप चलता है: शुरुआत फ़ोन लिखता है (नियम सर्वर-समय से जाँचते हैं), ऐप खुला/पीछे ज़िंदा हो तो सूचना ऐप ख़ुद दिखाता है; सिर्फ़ ऐप पूरी तरह बंद होने पर push नहीं आएगा।

## 3) APK (v0.3.6 — version आप बढ़ाएँगे)
- Android: नया `LiveInvite.kt` (receiver + सूचना), `MainActivity.kt` (launch intent → Dart, foreground flag, `oprep_live` channel — IMPORTANCE_HIGH), manifest में एक `<receiver>` (`android:permission` = c2dm SEND; यह uses-permission नहीं)। **अनुमतियाँ वही 15 रहनी चाहिए** — build के बाद `aapt2 dump permissions` से जाँचें।
- Kotlin इस session में compile नहीं हुआ (Gradle मना था) — पहला build देखें।

## 4) दो-फ़ोन जाँच (deploy के बाद)
1. दोनों फ़ोन की घड़ी अलग कर दें (एक 5 मिनट आगे) — फिर भी प्रश्न एक साथ दिखें।
2. फ़ोन B का OPrep पूरी तरह बंद (recent से हटाएँ) → A से चैलेंज → B पर सूचना "स्वीकार करें" बटन के साथ → दबाते ही ऐप सीधे मैच-रूम में।
3. B ऐप खुला (किसी भी पन्ने पर) → popup (2:00, स्वीकार / अभी नहीं / ×)।
4. 2 मिनट तक कुछ न करें → A पर "आपका दोस्त अभी उपलब्ध नहीं है — फिर से भेजें"।
5. मैच के बीच B का internet बंद → 15 s बाद A पर "आप जीत गए" (कारण के साथ)।
