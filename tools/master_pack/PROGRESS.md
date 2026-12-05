# मास्टर-पैक काम की प्रगति (5 दिसंबर 2026)

## चरण
- [x] 0. Toolchain: Flutter 3.50.1 `/home/claude/flutter`, SDK `/home/claude/sdk`, `. /home/claude/env.sh`, gradle init.d + in-process kotlin
- [x] 1. डेटा-जाँच: q12 ऐप-योग्य 89,994; occ11; sb12; tree 1,259; papers तैयार (3,114 पेपर, 263 पूर्ण)
- [x] 2. अग्निवीर सिलेबस (Composio SERPER, joinindianarmy.nic.in के PDF snippets): GK, General Science (Physics/Chemistry/Biology), Maths, Logical Reasoning; 15/15/15/5 = 50 प्रश्न। PDF ख़ुद नहीं खुली (nic.in proxy/tunnel error)।
- [x] 3. build.py → out_packs/ (742+ फ़ाइलें, ~19.5 MB gzip; starter 1.8 MB → app/assets/master + pubspec)
- [x] 4. validate.py — 0 ग़लती (89,994 प्रश्न, 55,883 तथ्य, 57,106 कड़ियाँ)
- [x] 5. SCHEMA.md, upload.sh (सिर्फ़ तैयारी; deploy नहीं), report_tables.py
- [x] 6. ऐप: lib/master/ (models, repo, strings, screens), AppState.master/masterExam, Study-टैब कार्ड, ☰ आइटम, परीक्षा-शीट बटन; test/master_pack_test.dart (8 पास) + goldens/master
- [x] 7. analyze साफ़; tests: पूरा suite 794 पास + बदले goldens दोबारा बने और 10 प्रभावित फ़ाइलें (369) पास; v037_social hi_360 पहले से विफल। संस्करण 0.4.0+18। **APK नहीं** — google-services.json नहीं (Drive में भी नहीं)
- [x] 8. REPORT.md (tools/master_pack/REPORT.md); upload.sh से /home/claude/out/master_hosting/ तैयार — deploy नहीं

## नोट्स
- UP Police (UPPRPB) / RRB Group-D / ALP के बैंक में सिर्फ़ वन-लाइनर रूप वाले PYQ (विकल्प नहीं) → ऐप-योग्य=नहीं। इनकी PYQ-आवृत्ति सारे occurrences (वन-लाइनर समेत) से; प्रश्न दूसरी परीक्षाओं से।

- समन्वयक का अनुरोध (5 दिसंबर): अग्निवीर आधिकारिक डेटा → gen_info.py app चलाया (jobs/syllabus), c8_info_test की 4 पंक्तियाँ; oprep_physical: bmi (169/162/ST 48, JIA चार्ट, महिला MP 162), pet_rules (महिला MP PFT, टेक/क्लर्क सिर्फ़ पास वाला नोट, 9/7 फ़ीट), strings; physical 67 tests पास, analyze साफ़। रजिस्टर में अग्निवीर के विषय ई-बुक 22.1 से (ECO/ENV/STC हटे; गणित में त्रिकोणमिति/3D/श्रेढ़ी/सांख्यिकी/स्टॉक बाहर)।
- बेसलाइन (बदलाव से पहले) ऐप-टेस्ट: 3 विफल — feeds_test ×2 (/home/claude/web_import गायब → symlink बनाया), v037_social hi_360 shell (पहले से)।
