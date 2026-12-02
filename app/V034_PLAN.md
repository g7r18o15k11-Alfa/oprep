# OPrep v0.3.4+13: काम की योजना (lead engineer)

लक्ष्य: छात्र अपनी खेल-परफ़ॉर्मेंस रिकॉर्ड करके शेयर करने को उत्सुक हों, और ऐप-भर की रिकॉर्डिंग ("वीडियो बनाएँ") भी हो।
क्रम वही रखा है जो APK तक सबसे सुरक्षित पहुँचाए। हर क़दम के बाद analyze और उस हिस्से के टेस्ट चलते हैं।

## 1. Native रिकॉर्डिंग pipeline (E, B-pause, I का आधार), Kotlin
- `RecordService.kt` नया लिखा: MediaCodec H.264 (surface input) + AAC MediaCodec + MediaMuxer। MediaRecorder हटाया।
  - आकार-क्रम: सामान्य 720→540→480, promo 1080→720→540→480 (चौड़ाई 16 के गुणज में, अनुपात स्क्रीन जैसा)।
  - ऑडियो: Android 10+ पर AudioPlaybackCapture (सिर्फ़ अपना UID; USAGE_GAME/MEDIA/UNKNOWN) और माइक (AudioRecord),
    दीवार-घड़ी पर चलने वाला mixer (FIFO, non-blocking reads, कमी होने पर शांति भरना, 0.5 s से ज़्यादा जमा हो तो पुराना हटाना)।
    Android 8–9 पर सिर्फ़ माइक। माइक बंद हो तो सिर्फ़ खेल की आवाज़। कोई स्रोत न हो तो बिना audio track का वीडियो।
  - रोकें/फिर शुरू: VirtualDisplay का surface हटाते हैं, रुकने के समय के encoded frames छोड़ देते हैं, आगे के PTS से कुल
    रुका समय घटाते हैं, resume पर sync-frame माँगते हैं। ऑडियो की घड़ी भी रुकी रहती है। अधिकतम-समय में रुका समय नहीं गिनता।
  - अधिकतम: खेल 3 मिनट, ऐप-वीडियो 10 मिनट (native timer + Dart की सुरक्षा)।
- `RecMath.kt`: शुद्ध helpers (PauseClock, AudioClock/FrameScheduler, Fifo, mix/soft-clip, आकार-क्रम) + JVM unit tests।
- `MusicTrack.kt`: पृष्ठभूमि-संगीत का native player (AudioTrack USAGE_GAME, stream mode)। परतें (layers) sample-accurate
  loop होती हैं, हर परत का gain धीरे-धीरे बदलता है (intensity), duck का ramp है, फ़ोन silent हो या दूसरा ऐप संगीत बजा रहा
  हो तो चुप रहता है। Channel `oprep/music`।
- Manifest: `allowAudioPlaybackCapture=true`, WhatsApp/Instagram/YouTube के लिए `<queries>`। **कोई नई अनुमति नहीं, कोई नया
  FGS type नहीं।** माइक तभी चलता है जब ऐप स्क्रीन पर हो; पीछे जाने पर रिकॉर्डिंग रुक जाती है, इसलिए FGS type microphone
  की ज़रूरत नहीं।

## 2. oprep_arcade: रिकॉर्ड hooks + संगीत + नई आवाज़ें (A, B, G)
- `ArcadeRecordHooks` (ArcadeStudyHooks.record में): start-screen बटन बनाने वाला, `beforePlay` (await होता है: popup,
  sheet, consent, intro), `onPlayEnd(summary)` (outro → stop → share), `onPlayLeave`, बाहर से pause (`ValueListenable<bool>`),
  और `onGamePause(bool)` (खेल का अपना pause रिकॉर्डर को भी रोकता है)।
- DrillPlayPage (प्रश्न-बारिश / गणित-बारिश / शब्द-बारिश / फ़ास्ट-फ़ायर / चुनौती / CA-खेल, सब यहीं चलते हैं): पहला सवाल
  और "फिर खेलें" beforePlay के बाद आते हैं। Pause दोनों तरफ़ से जुड़ा है।
- रिकॉर्ड बटन इन start screens पर: PracticeStartPage, CourseHome, CourseLessonPage, FastFireHome।
- नई Sfx: `jingle0..4` (सही, ≈0.7 s, लड़ी के साथ सुर ऊँचा), `jingleBig` (combo/पड़ाव), `afsos` (ग़लत, ≈0.7 s, उतरता,
  नरम), `fanfare` (जीत/लेवल-अप)। ऐप के CueSynth में भी यही।
- `MusicSynth` (शुद्ध Dart, deterministic): 3 शैलियाँ (दौड़ 120 BPM, पीछा 128, पहेली 112), हर एक में 3 परतें
  (base: bass+kick+pad · drive: arp+hats · peak: 16th hats+clap+lead), 4 bar का loop जो wrap-around render होता है ताकि
  seam बिना click के रहे। Isolate में बनता है। 22.05 kHz mono int16, हर शैली ≈1 MB।
- `GameMusic` (port पर टिका): intensity = लड़ी + timer का कम बचना। ग़लत पर intensity गिरती है। stinger पर duck होता है।

## 3. Dart रिकॉर्डिंग core (app)
- `core/recorder.dart`: port में pause/resume/start(options) जोड़े। Controller में mode (game/app/promo), रोका गया
  समय, 2:45 / 9:30 की चेतावनी, अधिकतम-समय।
- `core/record_prefs.dart`: पसंद (theme, intro line, ज़िला, गोला चालू/आकार/रंग/कोना, माइक, खेल की आवाज़, संगीत,
  स्पर्श-घेरे, username पट्टी, promo) याद रहती है। Popup गिनती (पहले 3 खेल + बड़ी उपलब्धि के बाद अगला खेल + "दोबारा न दिखाएँ")।
- `core/promo.dart`: SHA-256 allowlist (constant में 2 hash, plain email कहीं नहीं) + Firestore `config/promo.h`।
- `core/sensitive.dart`: `Sensitive(child:)`। रिकॉर्डिंग के दौरान blur और ताला दिखता है। नाम, जन्मतिथि, ईमेल, drawer का
  नाम, onboarding के नाम वाले field और AccountCard का ईमेल इसमें लिपटे हैं। दूसरों के संदेश वाली स्क्रीनों पर एक बार सूचना।
- `paper_access.dart`: `recordingBlocked` flag (default false)। true होने पर रिकॉर्डिंग शुरू ही नहीं होती।

## 4. UI (A–D, F, I)
- Popup (पहले 3 खेल / उपलब्धि के बाद), customise sheet (खेल / ऐप / promo), intro (2 s) और outro (3.5 s, नतीजा +
  CTA + QR) 4 themes में: सुनहरा, नियॉन, आग, पुलिस-नीला। ऊपर पतली पट्टी (लाल बिंदु icon, समय, रोकें, बंद करें),
  नीचे पट्टी "@username · ज़िला · OPrep · oprep.in"।
- ऐप-वीडियो: root Overlay पर खिसकाने लायक छोटा controller (आधा-पारदर्शी; Flutter की एक ही surface होने के कारण वीडियो
  से छिपाना संभव नहीं) और स्पर्श-घेरे (root Listener)।
- Share screen: thumbnail + play, WhatsApp / Instagram / YouTube Shorts / और ऐप्स (package वाला ACTION_SEND, ऐप न हो तो
  system sheet), caption अपने-आप copy, गैलरी में देखें, फिर से खेलें।
- Drawer: "वीडियो बनाएँ"। Settings: "खेल का संगीत", "आवाज़ें (सही/ग़लत)", रिकॉर्डिंग वाली पंक्ति।
- H: रिकॉर्ड-pill हटाया (top bar उसकी जगह)। CA tab label 320 dp पर पूरा दिखे।

## 5. गुणवत्ता और रिलीज़
- नए टेस्ट: popup आवृत्ति, pause/resume (नक़ली channel), पसंद याद रहना, intro/outro (सब themes, hi+en), share intents,
  caption, संगीत (deterministic, seam, peak ≤ −1 dBFS, WAV + समीक्षा-नोट), settings switches, Sensitive, 10-मिनट सीमा,
  promo hash, drawer entry, floating controller, touch ring। Rules: `config/promo` (पढ़ना = signed-in, लिखना = कोई नहीं)।
- Goldens 360×800 hi+en, हर एक को देखा जाएगा।
- 0.3.4+13, split + universal, apksigner / zipalign / 16 KB / permissions diff / आकार, `/home/claude/out/oprep-v0.3.4/`।

## 6. Branding (निदेशक, बाद में जोड़ा)
- नाम हमेशा "ALFA" लिखा जाएगा, बड़े अक्षरों में।
- Promo: "Powered by ALFA Academy" और "Enquiry: 9955150786" पूरी रिकॉर्डिंग में कोने/नीचे के badge में दिखेंगे, और intro
  व outro पर बड़े अक्षरों में। outro पर oprep.in और QR भी रहेंगे।
- सामान्य रिकॉर्डिंग: सिर्फ़ outro पर, download CTA के नीचे "Powered by ALFA Academy · Enquiry: 9955150786"।
  खेल वाली पट्टी में नंबर नहीं जाएगा। हिंदी में भी यही अंग्रेज़ी पंक्ति रहेगी (नंबर दोनों में एक जैसा रहे)। टेस्ट जाँचेगा कि
  नंबर ठीक "9955150786" है।
- Promo allowlist में 2 hash हैं (dcabihar + निदेशक का login ईमेल)। plain email repo में कहीं नहीं है। जाँच वाला टेस्ट
  ईमेल env var `OPREP_PROMO_EMAILS` से पढ़ता है; var न हो तो skip होता है।

## 7. J: Drawer का नया रूप (निदेशक, बाद में जोड़ा)
- हर section का heading सुनहरी पट्टी पर (gradient, धीमी shimmer, गहरा अक्षर, icon, HUD कटा कोना)। हल्के इफ़ेक्ट में यह पट्टी
  स्थिर रहती है।
- हर item के नीचे पतली रेखा (icon के बाद से शुरू), section के आख़िरी item के नीचे नहीं। पंक्तियाँ पहले जितनी पतली रहें।
- Drawer पैनल के बाहरी किनारे पर धीमे-धीमे धड़कती सुनहरी/नियॉन चमक (lite में स्थिर)।
- Header: aurora card, रोशनी के कण, अवतार के चारों ओर level-रंग का चमकता घेरा, नाम पर सुनहरी shimmer, 320 dp पर भी
  पूरा पढ़ने लायक।
- सबसे आख़िर में "ALFA Academy के बारे में" वाला premium card (shimmer sweep, glow), उसके नीचे
  "Powered by ALFA Academy · Enquiry: 9955150786"। बीच वाला About item हटाया (दोहराव नहीं)।
- "वीडियो बनाएँ" (I) "ऐप" section में।

## 8. आवाज़ की समीक्षा (G)
WAV फ़ाइलें `packages/oprep_arcade/build/v034_audio/` में बनती हैं (टेस्ट `v034_audio_record_test.dart`)। नाप (numpy) और
बनावट के आधार पर:

| आवाज़ | लंबाई | peak | RMS | कैसी लगती है |
|---|---|---|---|---|
| jingle0 (सही) | 0.72 s | −2.9 dBFS | −16.0 | नरम kick, उसके बाद C5–E5–G5–C6 घंटी जैसे सुर (55 ms के अंतर पर), ऊपर हल्की चमक। साफ़ "जीत" वाला अहसास |
| jingle4 (लड़ी 10+) | 0.72 s | −2.9 | −15.7 | वही धुन +8 सुर ऊपर (centroid 853 → 1357 Hz)। लड़ी बढ़ने के साथ धुन ऊँची होती जाती है |
| jingleBig (पड़ाव) | 1.05 s | −2.2 | −17.2 | 6 सुरों की तेज़ दौड़, फिर D-major chord देर तक बजता है |
| afsos (ग़लत) | 0.74 s | −7.5 | −15.4 | G4 → E4 → D#4 नीचे उतरते नरम सुर, धीमा vibrato और low-pass (centroid 528 Hz)। सहानुभूति वाली, buzzer जैसी नहीं, jingle से धीमी |
| fanfare (जीत/लेवल-अप) | 1.65 s | −1.9 | −18.8 | brass जैसे filtered-saw chords (I–IV–V–I) और timpani जैसा kick, अंत में घंटियों की चमक |
| संगीत: दौड़ / पीछा / पहेली | 8.0 / 7.5 / 8.6 s loop | सब परतें साथ −1.9 | −18.8 / −18.1 / −19.2 | 120/128/112 BPM, minor key। base = kick + 8th-note bass + pad (centroid ≈700 Hz)। drive = 16th arpeggio + offbeat hats। peak = 16th hats, 2 और 4 पर clap, ऊँची lead |

- peak सब जगह −1 dBFS से नीचे है (टेस्ट जाँचता है)। native mixer 0.8 के बाद soft-clip करता है, इसलिए duck या परतों के बदलाव में
  कभी clipping नहीं होती।
- loop का जोड़: wrap-around render होता है। seam पर एक sample से अगले का उछाल 0.027–0.032 है, जबकि loop के अंदर p99 0.13–0.14
  है, यानी जोड़ पर click नहीं (टेस्ट: जोड़ का उछाल ≤ loop के अंदर का सबसे बड़ा उछाल)।
- पहली render में hi-hats ज़्यादा तीखे थे (centroid 3.9 kHz), इसलिए उनका स्तर घटाया गया (अब 3.6 kHz)। afsos का RMS jingle से
  ज़्यादा था, उसे −2.3 dB नीचे किया गया।
- यह पूरी समीक्षा नाप पर टिकी है, क्योंकि यहाँ कान से सुनना संभव नहीं था। अंतिम फ़ैसला फ़ोन पर सुनकर
  (MANUAL_TEST_CHECKLIST भाग H) होना चाहिए।

## स्थिति (रिलीज़ के समय)
1 ✅ native pipeline (RecordService.kt नया, RecMath.kt, MusicMix.kt, MusicTrack.kt) + 7 JVM tests · 2 ✅ arcade hooks, संगीत,
नई धुनें · 3 ✅ Dart core (recorder, record_prefs, promo, sensitive) · 4 ✅ UI (popup, sheet, intro/outro 4 themes, पट्टियाँ,
floating controller, स्पर्श-घेरे, शेयर-स्क्रीन, drawer J, settings) · 5 ✅ tests/goldens/release · 6 ✅ branding · 7 ✅ drawer।
Coin Loot परीक्षा-शैली का है (QuestionView, खेल नहीं), इसलिए उसमें रिकॉर्ड का बटन नहीं है। emulator नहीं था, इसलिए native हिस्से की
जाँच MANUAL_TEST_CHECKLIST.md से होगी।
