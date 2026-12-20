# OPrep — नई चैट/नए workspace के लिए हस्तांतरण (30 नवंबर 2026, v0.3.5+14)

पहले project doc "00 - START HERE" और "04 - OPrep ऐप - विकास स्थिति" पढ़ें। फ़ैसलों का पूरा लॉग doc 04 में है।

## ★ बहाली अब GitHub से (2 दिसंबर 2026 से — zip की ज़रूरत नहीं)
Repository: **https://github.com/g7r18o15k11-Alfa/oprep** (private, branch `main`)। नई चैट में:
1. चैट में repository जोड़ें (add_repo, owner `g7r18o15k11-Alfa`, repo `oprep`, access push) → `git clone https://github.com/g7r18o15k11-Alfa/oprep /home/claude/oprep` (बड़ा है — 10 मिनट timeout)।
2. `ln -s /home/claude/oprep/web_import /home/claude/web_import` (build.py पुराना path पढ़ता है)।
3. Flutter 3.50.1 + Android SDK (नीचे §1–2), `. /home/claude/env.sh`।
4. **गोपनीय फ़ाइलें repository में नहीं हैं** — Drive "🔐 सारी Keys → OPrep (in.oprep.app)" (id 1lIVs9GCc7dma9qVbsg8V7zgbiSPOM5aP) से: `oprep-upload.jks` → `app/android/app/`, `key.properties` → `app/android/`; `google-services.json` → Firebase console या पुरानी zip।
5. **Goldens repository में नहीं हैं** — `flutter test --update-goldens` (app + हर package) से बनाएँ, फिर `flutter test`।
6. हर काम के बाद commit + push (`git -c push.negotiate=true push`), commit संदेश के अंत में attribution पंक्तियाँ। हर चैट सिर्फ़ अपने फ़ोल्डर में लिखे: build-चैट `app/ packages/ firebase/ tools/`, स्टडी-बैंक चैट `bank/`, विश्लेषण-चैट `analysis/`।

## 1. Workspace बहाल करना (zip निदेशक चैट में डालेंगे — /mnt/user-data/uploads/)
```
mkdir -p /home/claude/oprep && cd /home/claude/oprep
unzip -q /mnt/user-data/uploads/OPrep-v0.3.5-code.zip           # app/ packages/ firebase/ tools/ HANDOVER.md
unzip -q /mnt/user-data/uploads/OPrep-v0.3.5-content-sipahi.zip  # content/sipahi
unzip -q /mnt/user-data/uploads/OPrep-v0.3.5-content-other.zip   # content/ बाकी (daroga, ntpc, sscgd, tags, _gaps, essentials, diagrams…)
unzip -q /mnt/user-data/uploads/OPrep-v0.3.5-design.zip          # design_assets/ (वैकल्पिक)
```
Goldens zip में नहीं हैं (230 MB)। पहली बार: हर package और app में `flutter test --update-goldens` चलाएँ, फिर `flutter test` — सब पास होने चाहिए (ऐप 681, arcade 370, avatar 65, physical 66; ब्रेक ज़ोन package दिसं 2026 में हटा)।

## 2. Toolchain
- Flutter 3.50.1 stable (revision ae9b586f34): `git clone -b 3.50.1 --depth 1 https://github.com/flutter/flutter.git /home/claude/flutter`; `export PATH=/home/claude/flutter/bin:$PATH`।
- Android SDK `/home/claude/sdk`: cmdline-tools 23.0, platforms android-36 (+35, 34), build-tools 35.0.0 और 36.1.0, NDK 28.2.13676358, CMake 3.22.1; licenses स्वीकार; `flutter config --android-sdk /home/claude/sdk`।
- Gradle: `app/android/gradle.properties` में `-Xmx3g` पहले से। Maven 429 दे तो `tools/gradle/mirror-all.init.gradle` (`--init-script`)।
- **(30 नवंबर 2026, बहाली में सीखा)** `flutter build` पर init-script के लिए: `mirror-all.init.gradle` और `mirror-strict.init.gradle` दोनों `~/.gradle/init.d/` में रखें। strict वाला Maven Central हटाता है, क्योंकि उसके 429 पर Gradle `io.flutter` engine फ़ाइल तक नहीं पहुँचता। `~/.gradle/gradle.properties` में `kotlin.compiler.execution.strategy=in-process` रखें, क्योंकि अलग Kotlin daemon से 7.8 GB का workspace OOM हो जाता है। build से पहले पुराने daemon बंद करें (`./gradlew --stop`)।
- `flutter` root पर चले तो `git config --global --add safe.directory /home/claude/flutter`। PATH के लिए `. /home/claude/env.sh`।
- **web_import:** निदेशक के पास अलग zip `OPrep-v0.3.5-web_import.zip` है (0.8 MB)। उसे `unzip -q -o <zip> -d /home/claude` से खोलें, तो `/home/claude/web_import/` बनता है (data/ + work/)। सामग्री-पैक बनाते समय हमेशा `PYTHONHASHSEED=0 python3 tools/content_pack/build.py` चलाएँ। बिना seed के "जुड़े तथ्य" में बराबर अंक वाले तथ्यों का क्रम/चुनाव हर बार बदल जाता है (30 नवंबर को 2 प्रश्नों में दिखा)।
- **ध्यान (पुराना नोट): `/home/claude/web_import/` code zip में नहीं है।** वेबसाइट के प्रश्न (`data/questions/questions.jsonl`), `work/new_ids.json` और `work/enrich_patch.jsonl` उसी में थे। ये न हों तो `build.py` **चुपचाप** वेबसाइट-daily (152/परीक्षा) और व्याख्या-संवर्धन छोड़ देता है, और app के 2 tests (feeds_test "enrich", "web daily") विफल होते हैं। इन्हें बहाल किए बिना सामग्री-पैक दोबारा न बनाएँ।
- Node 22 + `npm i -g firebase-tools` (Functions deploy के लिए)।

## 3. Signing key (zip में नहीं — जानबूझकर)
Drive: `OPrep-Signing-Key-CONFIDENTIAL.zip` (file id `1YvSX0NUT2QsW9RB-RytbXk0cE4LBetSE`, "02. OPrep App" फ़ोल्डर; ~5 KB)। उसमें `oprep-upload.jks` + `key.properties`।
- `oprep-upload.jks` → `app/android/app/oprep-upload.jks`; `key.properties` → `app/android/key.properties` (`storeFile=oprep-upload.jks`, alias `oprep`)।
- जाँच: build के बाद `apksigner verify --print-certs` का SHA-256 = `67:A0:40:3D:97:19:E0:59:CD:47:E1:66:C3:F0:5B:F3:E9:25:44:75:FC:9C:E0:4C:71:BF:73:75:38:51:D5:B8`। अलग हो तो रुकें — ग़लत key से बना APK पुराने ऐप के ऊपर install नहीं होगा।
- पासवर्ड कभी चैट में न छापें। ("ALFA-Signing-Key-CONFIDENTIAL.zip" पुराने WebView ऐप की है — OPrep की नहीं।)
- `google-services.json` code.zip में है (app/android/app/ और firebase/google-services.v2.json)। constable flavor का अलग: `app/android/app/src/constable/google-services.json` (Firebase console, Android app in.oprep.constable)।

## 4. Build और रिलीज़
- Version `app/pubspec.yaml` (अभी 0.3.5+14) → `python3 -I tools/gen_version.py` (lib/core/version.dart) → `test/arcade_integration_test.dart` में version-expect बदलें → settings/about goldens दोबारा।
- **दो ऐप (Android flavors, 3 दिसंबर 2026):** `oprep` = `in.oprep.app` "OPrep" (सारी परीक्षाएँ; pubspec `default-flavor: oprep`, यानी बिना `--flavor` के यही) और `constable` = `in.oprep.constable` "OPrep Constable" (Play पर "OPrep Bihar Police Constable", सिर्फ़ बिहार पुलिस सिपाही, परीक्षा चुनने/बदलने का कोई विकल्प नहीं)। एक ही code, एक ही upload key, एक ही Firebase प्रोजेक्ट। Dart: `lib/core/flavor.dart` (`Flavor.isConstable`, `Flavor.lockedExam`, test में `Flavor.debugOverride`); परीक्षा-सूचियाँ `appExams` (app_state.dart) पढ़ें। दूसरी परीक्षाओं की सामग्री pubspec में `flavors: [oprep]` (build.py अपने-आप लिखता है), इसलिए constable में सिर्फ़ सिपाही + साझा (diagrams, index, info)।
  - `google-services.json`: oprep → `app/android/app/google-services.json`; constable → `app/android/app/src/constable/google-services.json` (इसमें दोनों package के client)। दोनों gitignored।
  - constable का अलग launcher icon ("OP" + छोटा "BPC"): `app/android/app/src/constable/res/mipmap-*/` (main के adaptive XML इन्हीं नामों को लेते हैं); Play 512: `design_assets/icon/OPrep-Constable-PlayStore-Icon-512.png`; generator `tools/make_icon_bpc.py`।
  - Build: `flutter build appbundle --release --flavor constable` (Play) · `flutter build apk --release --split-per-abi --flavor oprep` (मुख्य ऐप)। output: `build/app/outputs/bundle/constableRelease/app-constable-release.aab`, `build/app/outputs/flutter-apk/app-arm64-v8a-oprep-release.apk`। दोनों का version pubspec से साझा।
- `flutter build apk --release --split-per-abi` और `flutter build apk --release` (= flavor oprep)। versionCode: arm64 = 2000+n, armv7 = 1000+n, x86_64 = 4000+n, universal = n।
- जाँच: apksigner cert, `zipalign -c -P 16 4`, .so LOAD ≥ 0x4000, `aapt2 dump permissions` (अभी 15 अनुमतियाँ), analytics/ads/AD_ID नहीं।
- निदेशक को सिर्फ़ arm64 APK + (बदले हों तो) rules फ़ाइल।

## 5. Firebase (प्रोजेक्ट oprep-c9bea, Blaze, Firestore asia-south1)
- Rules: `firebase/firestore.rules`; emulator tests `cd firebase && npm install && npm test` (83)। rules बदलें तो निदेशक console → Firestore → Rules में paste करते हैं (हम deploy नहीं करते)।
- Functions (7, asia-south1, Node 22) **deployed 30 नवंबर 2026**: challengeCreated, challengeUpdated, friendCreated, friendUpdated, togetherInvite, lootInvite, groupMembers। Deploy: `cd firebase/functions && npm install && npm test && cd .. && firebase deploy --only functions --project oprep-c9bea` — **हमेशा निदेशक की साफ़ "हाँ" के बाद**।
- CLI login (नए workspace में): `node tools/firebase_login/start.js` → URL निदेशक को दें (dcabihar@gmail.com से sign-in, code लौटाएँ) → `node tools/firebase_login/finish.js '<code>'`।
- Budget "Oprep Monthly" ₹200 (सिर्फ़ ईमेल-चेतावनी)।

## 6. code का नक्शा (मुख्य)
- `app/lib/screens/` — home (आज), study_finder, test_runner (CBT), game_practice (प्रश्न-बारिश), arcade, oneliners, current_affairs, jobs, challenges, person_sheet, friends, coinloot, qa, shell (टैब + TabHeader), app_drawer (साइड-मेनू)।
- `app/lib/core/` — tts.dart (Speaker + SpeechStopObserver), recorder.dart, feedback.dart, version.dart। `app/lib/widgets/` — gfx (design system), today/, record_layer, share_card, coach_marks।
- `app/lib/engine/shuffle.dart` — displayPaper (उत्तर-स्थान संतुलन)।
- `app/android/.../RecordService.kt` — MediaCodec रिकॉर्डिंग; `MainActivity.kt` — channels, notify।
- `packages/oprep_arcade` — सारे खेल, संगीत-synth, hooks (speak/stopSpeech/music/record)।
- `tools/content_pack/build.py` — सामग्री-पैक (qlayout, facts, topic_links, ca_tags)। `content/` — कच्ची सामग्री, tags, _gaps।

## 6a. आवाज़ से मार्गदर्शन (Voice guide, 4 दिसंबर 2026)
- **आवाज़:** AI Awaaz **Ananya – Bright Friendly Host**, voice_id `AIA-9D8Q-E3A2-6X6H`, model **v3**, speed 1.0; हिंदी `hi-IN`, English `en-IN` (निदेशक का फ़ैसला — Mahesh/Girish नहीं)। v3 में `[warm]` जैसे tag नहीं — सादा पाठ। आवाज़ स्त्री है: हिंदी में "बताऊँगी"।
- **क्लिप:** `app/assets/voice/<hi|en>/<id>.mp3` (mono 44.1 kHz, 64 kbps, EBU R128 −16 LUFS / −1.5 dBTP, आगे-पीछे ~0.15 s मौन) — ids: `welcome_oprep`, `welcome_constable`, `today`, `study`, `room`, `community`, `progress`, `leaderboard` (6 टैब), `menu` (☰), `notes`, `mcq` (MCQ टेस्ट का शुरू-पन्ना, oprep_arcade), `mock` (घड़ी वाला परीक्षा-टेस्ट), `run` (रनिंग घड़ी, oprep_physical), `loot`, `live` (दोस्तों के साथ खेलें), `qa`। pubspec में `assets/voice/hi/` + `assets/voice/en/` (दोनों flavors)।
- **पाठ:** `tools/voice/scripts.json` (भेजा गया हूबहू पाठ) → `python3 -I tools/voice/scripts_md.py` → `tools/voice/SCRIPTS.md` (हिंदी+English साथ)। स्क्रीन का पाठ बदले तो क्लिप भी बदलें (बटन के नाम हूबहू)।
- **क्लिप दोबारा बनाना:** (1) AI Awaaz MCP `generate_speech(text=<scripts.json का पाठ>, voice_id=AIA-9D8Q-E3A2-6X6H, model=v3, language=hi-IN|en-IN, speed=1, title="OPrep voice – <id> – hi|en")` → मिला link (24 घंटे) एक JSON में `{"hi/<id>": "<link>", …}` (repository के बाहर, जैसे `/home/claude/out/voice/urls.json`); (2) `python3 -I tools/voice/process.py --urls <json> --raw /home/claude/out/voice/raw [--only hi/<id>]` (192 kbps मूल raw में — **कभी commit नहीं**); (3) `pip install --break-system-packages faster-whisper` → `python3 -I tools/voice/verify.py` (medium, CPU; हर क्लिप का STT, WER ≤ 15 %, ≤ 25 s → `tools/voice/VERIFY.md`); (4) `flutter test test/voice_guide_test.dart`।
- **Code:** `lib/core/voice_guide.dart` (`VoiceGuide.instance`: `play`, `playOnce`, `stop`, `toggle`, सेटिंग `enabled`, "सुना" `oprep_voice_v1` में; `VoicePlayer`/`FakeVoicePlayer`; `VoiceStopObserver`), `lib/widgets/voice_button.dart` (🔊/⏹, key `voice_replay`; `intro: true` = स्क्रीन पहली बार खुलते ही एक बार)। टैबों का परिचय `HomeShell` (`_tabIntro`; पहला "आज" स्वागत पूरा होने के बाद)। packages में सिर्फ़ hook: `ArcadeStudyHooks.guideButton`, `PhysicalHome.guideButton` → `RunWatchScreen.guideAction`।
- **नियम:** onboarding का पहला चरण "अपनी भाषा चुनें / Choose your language" (कार्ड छूते ही भाषा + उसी भाषा में flavor वाला स्वागत + अगला चरण); पुराने छात्र को यह पन्ना कभी नहीं। अपने-आप बोलना नहीं: सेटिंग "आवाज़ से मार्गदर्शन" बंद, रिकॉर्डिंग चल रही/तैयार, फ़ोन silent/vibrate (तब "सुना" भी नहीं माना जाता); 🔊 हमेशा चलता है। एक समय में एक क्लिप; नई स्क्रीन (PageRoute)/टैब बदलना/ऐप पीछे/भाषा बदलना = बंद; फ़ोन की आवाज़ (`Speaker`) और यह साथ नहीं; बजते समय खेल-संगीत रुका। "मार्गदर्शन फिर से दिखाएँ" = क्लिप भी फिर। flutter test में `VoiceGuide.autoPlay` बंद (टेस्ट ख़ुद चालू करते हैं)।

## 7. ज्ञात बाकी काम
- निदेशक की फ़ोन-जाँच: v0.3.5 रिकॉर्डिंग (MANUAL_TEST_CHECKLIST — doc 04 में सार), ऐप-बंद सूचना की दो-फ़ोन जाँच।
- अगले हफ़्ते: सिपाही के 107 टॉपिक के संकलित नोट्स (सिर्फ़ हिंदी), मास्टर स्टडी बैंक (doc 07)।
- 79 सिपाही PYQ व्याख्याओं के अक्षर key से मेल नहीं — web से जाँचकर सुधारना (निदेशक से जाँच न करवाएँ)।
- माथ-जिम के चरण; Pro/Billing (Trader खाता बाद में); Play closed test (15–20 Gmail)।

## 8. नियम (संक्षेप)
**APK (निदेशक, 1 दिसंबर 2026): APK तभी बनाएँ जब निदेशक साफ़ "हाँ" कहें — काम पूरा होने पर पहले पूछें।**

हिंदी (उर्दू नहीं), पूरे वाक्य वाले लेबल; "ALFA" हमेशा बड़े अक्षर; सिक्के कभी बिकें नहीं; analytics/ads नहीं; मॉक-अंक दूसरों को नहीं; नक़ली डेटा नहीं; भारत/राज्य-सीमा वाले नक्शे नहीं; NCERT/प्रकाशक का हूबहू पाठ नहीं; बदलने वाले तथ्य web से जाँचें; Drive में कुछ मिटाने से पहले निदेशक से पूछें; छोटे सुधार सीधे (agent सिर्फ़ बड़े काम के लिए — token बचत)।
