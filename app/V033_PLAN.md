# OPrep v0.3.3+12 — काम की योजना (lead engineer)

क्रम = APK तक पहुँचने का सुरक्षित रास्ता। हर क़दम के बाद `flutter analyze` + उस हिस्से के टेस्ट।

1. **Today रीडिज़ाइन merge** — `today_audit/today_redesign.patch` (patch -p2), 3 webp, `today_essentials.dart`,
   27 strings, `today_redesign_test.dart`। v0.3.2 का ExamSwitchSheet/“बदलें” बना रहे। home goldens फिर से + देखना।
2. **CA विषय-टैग** — `tools/content_pack`/feeds: CA one-liner/MCQ पर `subj` (issue की अपनी category से + keyword
   नियम + हाथ से जाँच)। मॉडल में `subject`, dropdown उसी से छाने; बिना टैग = "सभी विषय"। तथ्य-पाठ नहीं बदलता।
3. **चुनौती (सिर्फ़ मित्र)** — `cloud/challenge_service.dart` (+ logic), `screens/challenges.dart` (inbox, बनाना,
   3-2-1, नतीजा, बदला लें), entry points: profile card, friend sheet, खेल के बाद, Community + drawer (badge)।
   ग़ैर-मित्र = दोस्ती-निवेदन + चुनौती-इरादा (मंज़ूरी पर चुनौती अपने-आप)। Firestore `challenges/{id}` नियम + emulator टेस्ट।
   एक ही सेट: MCQ = प्रश्न-ids + displayPaper seed; गणित/व्याकरण = seed से बने items (doc में जमे)। 48 घंटे, मना, जोड़ी में ≤3 खुली।
4. **सूचनाएँ** — Firestore listeners (ऐप खुला/ज़िंदा) → फ़ोन की सूचना (मौजूदा native `notify`, अलग channel हर प्रकार),
   हर प्रकार का toggle, Android 13 अनुमति सही समय पर पूरे वाक्य के कारण के साथ। FCM client (token निजी doc में,
   sign-out/delete पर हटे) + `firebase/functions` (TypeScript) + DEPLOY.md — deploy नहीं।
5. **शेयर-कार्ड** — RepaintBoundary → PNG 1080×1350 और 1080×1920; username/अवतार, उपलब्धि, watermark, oprep.in; share_plus।
6. **पहली बार का मार्गदर्शन + आवाज़** — onboarding में हर field के नीचे "क्यों पूछते हैं"; हर मुख्य स्क्रीन पर
   2–4 coach marks (spotlight, आगे/छोड़ें/mute), AppTts से hi-IN/en-IN; settings में "फिर से दिखाएँ" + आवाज़ switch।
7. **खेल रिकॉर्डिंग + face-cam** — Kotlin MediaProjection (foreground service type mediaProjection) + MediaRecorder
   H.264 720p/30 + AAC; camera package का गोल bubble (Flutter UI में, इसलिए रिकॉर्डिंग में); watermark overlay;
   3 मिनट; MediaStore Movies/OPrep; शेयर। अनुमतियाँ सिर्फ़ बटन दबाने पर। निजता-पाठ अपडेट।
8. (समय बचे) ExamBadge 320 dp, गणित-gym stages।
9. **गुणवत्ता** — analyze साफ़, सब टेस्ट, नए goldens देखे, `npm test`।
10. **रिलीज़** — 0.3.3+12, split + universal, apksigner/zipalign/16 KB/permissions, `/home/claude/out/oprep-v0.3.3/`।

## स्थिति (रिलीज़ के समय)
1 ✅ Today merge (patch साफ़ लगा; ExamSwitchSheet/"बदलें" बना रहा) · 2 ✅ CA टैग (tools/content_pack/ca_tags.py +
ca_tag_overrides.json, 31 हाथ के सुधार) · 3 ✅ चुनौती + नियम (16 नए emulator टेस्ट) · 4 ✅ सूचनाएँ + FCM client + functions
(deploy नहीं) · 5 ✅ शेयर-कार्ड · 6 ✅ मार्गदर्शन + आवाज़ (onboarding के "क्यों" वाक्य पूरे किए) · 7 ✅ रिकॉर्डिंग (emulator
नहीं — KVM/system-image नहीं; Dart टेस्ट + हाथ की जाँच-सूची) · 8a ✅ ExamBadge 320 dp · 8b ⏸ गणित-gym stages (अगली बार)।
