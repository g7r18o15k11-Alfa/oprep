# v0.3.8 साथी-हिस्सा — deploy नोट्स (निदेशक की "हाँ" के बाद ही)

कुछ भी deploy नहीं किया गया। v0.3.7 के नियम/Functions पहले से लगे न हों तो पहले `DEPLOY-v0.3.7.md` (उसके सब बदलाव इस फ़ाइल में भी शामिल हैं)।

## Firestore नियम (console → Firestore → Rules → paste → Publish)
फ़ाइल: `challenge_audit/OPrep-firestore-rules-v0.3.8.txt` (= `firebase/firestore.rules`)। emulator tests **109/109 pass**।

| जगह | बदलाव |
|---|---|
| `groups/{gid}/members/{uid}` update | संदेशों के बीच की दूरी **120 s → 1 s** (निदेशक: चैट में कोई इंतज़ार नहीं)। 1 s एक छिपी सुरक्षा है (एक छात्र ≈ 60 संदेश/मिनट से ज़्यादा नहीं — spam/मुफ़्त सीमा)। ऐप जल्दी-जल्दी भेजे संदेश ख़ुद कतार में रखकर भेजता है, छात्र को कभी "रुकें" नहीं दिखता। लंबाई ≤ 300, फ़ोन/लिंक/गाली छिपाना वैसे ही। |

**नियम लगने से पहले** (नया ऐप + पुराने नियम): 2 मिनट के अंदर दूसरा संदेश सर्वर मना करेगा → "संदेश नहीं गया — एक पल बाद फिर भेजें" (पाठ वापस डिब्बे में)। इसलिए APK से पहले नियम publish करें।

## Cloud Functions (asia-south1)
```
cd firebase/functions && npm install && npm test      # 8/8 pass
cd .. && firebase deploy --only functions:groupMessage --project oprep-c9bea
```
| function | बदलाव |
|---|---|
| `groupMessage` | ऐप बंद होने पर ग्रुप-संदेश की सूचना: शीर्षक सिर्फ़ **"@username"**, पाठ = संदेश (≤ 80 अक्षर) — कोई "…ने ग्रुप में संदेश भेजा" वाक्य नहीं, ग्रुप का नाम भी नहीं (छूने पर वही चैट — data `gid` से)। कोड: `src/text.ts` (`group_msg`)। |

बाकी Functions वैसे ही (v0.3.7 वाले)। v0.3.7 के Functions अभी deploy नहीं हुए हों तो `--only functions` से सब एक साथ (`lootInvite`/`togetherInvite` हटाने पर "y")।
