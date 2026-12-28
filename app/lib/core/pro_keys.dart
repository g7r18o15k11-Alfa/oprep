/// PRO की पर्ची जाँचने वाली सार्वजनिक चाबियाँ (Ed25519, hex)। इनसे पर्ची बनाई नहीं जा सकती, इसलिए ये छिपी नहीं हैं।
///
/// [kProRelayKey] = पे-रिले v7 की, जो VM पर पहली बार चलते ही वहीं बनती है और `/pay/health` के "pub" में दिखती है। ख़ाली हो तो
/// Direct का बिल्ड रुकता है (.github/workflows/build-aab.yml)।
/// [kProSpareKey] = अतिरिक्त: VM ही चला जाए तो नई VM पर इसी की निजी चाबी (repo से बाहर, निदेशक के निजी फ़ोल्डर में) रखें, ऐप बदलना नहीं पड़ेगा।
const kProRelayKey = '26940cd7dc8f54797218d98c4b81fcb9bc1b2f89ae6d0faf4cd05bbc347b0f30';
const kProSpareKey = 'd98619fd2ed38988ab3a756656f444cd6ba45125b390ec54989f90e98af3d932';
