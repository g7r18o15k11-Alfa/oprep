# alfaacademy.in: वेबसाइट डेटा की पूरी सूची (OPrep के लिए)

तारीख़: 28 नवंबर 2026 · live साइट से पढ़कर बनाई (साइट पर कुछ नहीं बदला)।
**भंडारण:** साइट Wix Headless पर static फ़ाइलों से चलती है। **कोई Wix CMS collection इस्तेमाल नहीं होता।** सारा डेटा JSON फ़ाइलों या HTML/JS में है, जो https://www.alfaacademy.in/<path> पर सार्वजनिक खुलती हैं। बड़ी फ़ाइलें (PDF, फ़ोटो, स्लाइड) Wix Media पर। फ़ॉर्म Wix Forms में।

| # | सामग्री | कितना | कहाँ रखा है (साइट path) | आख़िरी अपडेट | export में |
|---|---|---|---|---|---|
| 1 | PYQ पेपर (tests.html) | 2 पूरे पेपर: सिपाही 3-8-2025 (96, हिंदी+अंग्रेज़ी), सिपाही 28-8-2024 (97, सूची में नहीं जुड़ा); 6 नमूने 25 तक प्रश्न: सिपाही 16, 20, 23 जुलाई 2025, दारोगा 17-12-2023 (द्वितीय पाली) और 25-02-2024 (मुख्य), मद्य निषेध सिपाही 17-06-2026 शिफ़्ट 1. कुल 338 प्रश्न | JSON: data/quiz2/index.json, data/quiz2/pyq/*.json, data/quiz2/en/BPC-20250803.json, data/quiz/pyq/*.json; JS js/quiz2c.js | 2026-11-26 (सूची), अंग्रेज़ी 2026-11-27 | questions/ (origin=pyq) |
| 2 | विषय-वार क्विज़ (tests.html#sub) | 11 विषय × 25 = 275 प्रश्न, व्याख्या सहित (इतिहास, बिहार GK, राजव्यवस्था, भूगोल, अर्थव्यवस्था, जीव, भौतिकी, रसायन, सामान्य ज्ञान, गणित, हिंदी) | JSON: data/quiz/sub/*.json | 2026-11-23 | questions/ (origin=quiz) |
| 3 | आज के 10 प्रश्न (होमपेज) | 300 प्रश्न = 30 दिन × 10, 24-11-2026 से 23-12-2026; तारीख़ से अपने-आप बदलते हैं (IST)। स्रोत: Drive का मास्टर प्रश्न-बैंक, पहला महीना बिहार GK + बिहार करंट अफ़ेयर्स; बदलने वाले तथ्य पर जाँच की तारीख़ | JSON: data/daily/manifest.json + data/daily/m1/c1–c6.json; JS js/v2.js | 2026-11-23 (जाँच), शुरू 2026-11-24 | questions/ (origin=daily) |
| 4 | PET अंक कैलकुलेटर (pet.html) | 4 परीक्षा: सिपाही (पुरुष/महिला/ट्रांसजेंडर, 3 इवेंट, 100 अंक), दारोगा (3 लिंग, 4 इवेंट, सिर्फ़ पास), अग्निवीर (पुरुष, 4 इवेंट, 100 अंक), SSC GD (पुरुष/महिला/लद्दाख, दौड़, सिर्फ़ पास); हर एक का आधिकारिक स्रोत | JS में: js/pet.js (EX object) | 2026-11-27 | pet/pet-tables.json |
| 5 | परीक्षा विश्लेषण (analysis.html, analysis-daroga.html) | सिपाही 33 पेपर, 3,191 प्रश्न, 15 विषय × 12 वर्ष, 45 स्लाइड; दारोगा 31 पेपर, 3,240 प्रश्न, 12 विषय × 5 मुख्य पेपर + टॉप टॉपिक, 82 स्लाइड | HTML के अंदर JS (var Y, D); स्लाइड Wix Media पर webp शीट; मूल PPTX Drive पर | 2026-11-26 | analysis/ (CSV, JSON, METHOD.md, slide-sheets.json) |
| 6 | सिलेबस (syllabus.html) | 10 परीक्षा, 3 योग्यता समूह (मैट्रिक: SSC GD, ग्रुप D, MTS; इंटर: सिपाही, NTPC 12वीं, CHSL; स्नातक: दारोगा, NTPC, CGL, BPSC TRE) | JSON: data/syllabus.json; JS js/syllabus.js | 2026-11-26 (डेटा), 2026-11-27 (डिज़ाइन) | syllabus/syllabus.md + .json |
| 7 | आवेदन कैसे करें (apply.html) | 3 परीक्षा पूरे चरणों के साथ (सिपाही CSBC 01/2025, दारोगा BPSSC 05/2025, SSC GD 2026); 3 "शीघ्र" (RRB NTPC, अग्निवीर, BPSC TRE) | JSON: data/apply.json; JS js/apply.js | 2026-11-27 | apply/apply.md + .json |
| 8 | नौकरी सूचना (jobs.html, job.html) | 15 सूचनाएँ (अधिकतम 40) | JSON: data/jobs.json; JS js/jobs.js | 2026-11-28 (रोज़ 8:43 IST) | jobs/jobs.json + HOW-IT-WORKS.md |
| 9 | करंट अफ़ेयर्स साप्ताहिक (ca.html) | 1 अंक (PRAHAR अंक 11, 16–22 नवंबर 2026): 50 fact cards (कुल 105), 75 one-liner, 80 MCQ; पूरा PDF Drive पर | JSON: data/ca-cards/index.json, data/ca-cards/2026-11-22.json; अभ्यास फ़ाइल Wix Media (usrfiles …0d8e50_2d15e60d….json); JS js/cacards.js | 2026-11-26 | current-affairs/ |
| 10 | चयनित विद्यार्थी (selected.html) | 7 विद्यार्थी (2025 बिहार पुलिस, सिर्फ़ पहला नाम), 7 फ़ोटो, 1 वीडियो क्लिप | JSON: data/students.json; फ़ोटो/वीडियो Wix Media | 2026-11-26 | **नहीं भेजा**: अनुमति की पुष्टि बाकी (selected/PENDING.md) |
| 11 | पुस्तकें और demo (books.html, demo.html) | 6 पुस्तकें (सब इतिहास), हर एक का 20 पृष्ठ का demo PDF; बाकी 7 विषय "शीघ्र" | HTML: books.html; demo PDF Wix Media (usrfiles), map demo.html में; पूरी पुस्तक Drive Ebooks में (निजी) | 2026-11-26 | books/books.md + books-page.md |
| 12 | कैंपस, फ़ीस, WhatsApp संदेश (campus.html, होमपेज) | फ़ीस 3 (₹1000 / ₹1000 / ₹1200 प्रति माह), सुविधाएँ, निदेशक, पता; 10 पहले से भरे WhatsApp संदेश | HTML: campus.html, index.html; JS js/alfa-forms.js, js/jobs.js, js/syllabus.js; पूछताछ Wix Forms | पृष्ठ पर तारीख़ नहीं (होमपेज 2026-11-26) | campus/campus.md + campus-page.md |
| 13 | निजता नीति (privacy.html) | 1 पृष्ठ | HTML: privacy.html | 2026-11-22 (पेज पर लिखा) | privacy/privacy.md + privacy.html |

**अन्य जो सूची में नहीं था:** विद्यार्थियों की बात (होमपेज की दीवार, data/reviews.json) और फ़ॉर्म की प्रविष्टियाँ: विद्यार्थियों का निजी डेटा, **export में नहीं**। Drive पर साइट की स्रोत-कॉपी: फ़ोल्डर 1jf9vO42X_E_c-ab7yeUIf4StYWKzgLXN (23-11-2026 की, पुरानी)।

**ज्ञात गलतियाँ:** KNOWN-ERRORS.md (13 बिंदु, साइट पर सुधारी नहीं गईं)।
