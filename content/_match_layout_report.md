# सुमेलन (match) प्रश्न — दो-स्तंभ लेआउट की कवरेज

build.py (tools/content_pack/qlayout.py) हर `qt: match` प्रश्न के पाठ से सूची-I/सूची-II निकालता है और pack में
`ml` (हिंदी पाठ) / `mle` (English पाठ) जोड़ता है: `{s: प्रश्न-वाक्य, h1, h2: शीर्षक, l1, l2: [[लेबल, पाठ]…], t: बाद की पंक्ति}`।
जो साफ़ न टूटे (failed / ambiguous) उसका `ml` नहीं — ऐप मूल पाठ पंक्ति-विराम के साथ दिखाता है (अनुमान नहीं)।

| परीक्षा | match प्रश्न | हिंदी: बने | हिंदी: failed | हिंदी: ambiguous | हिंदी पाठ नहीं | English: बने | English: failed | English: ambiguous | English पाठ अलग नहीं |
|---|---|---|---|---|---|---|---|---|---|
| sipahi | 971 | 968 | 3 | 0 | 0 | 752 | 1 | 3 | 215 |
| daroga | 273 | 265 | 6 | 2 | 0 | 105 | 0 | 0 | 168 |
| ntpc | 6 | 0 | 0 | 0 | 6 | 5 | 1 | 0 | 0 |
| **कुल** | **1250** | **1233** | **9** | **2** | **6** | **862** | **2** | **3** | **383** |

"English पाठ अलग नहीं" = प्रश्न का English पाठ हिंदी जैसा/नहीं है; EN toggle पर हिंदी वाला लेआउट दिखता है।
"हिंदी पाठ नहीं" = सिर्फ़ English पाठ है (जैसे NTPC); हिंदी में भी वही English लेआउट दिखता है।

## जो नहीं बने (अधिकतम 30)

कारण: `no_lists` सूचियों के लेबल क्रम से नहीं मिले · `dup` एक ही लेबल दो बार (जैसे "D. C. Khanduri") · `codes_mismatch` विकल्प-कूट सूची के लेबलों से मेल नहीं · `broken_text` PDF से टूटा/मिला पाठ · `header_in_item` शीर्षक आइटम में घुसा।

- `sipahi-q-003355` (hi, failed: broken_text) — निम्नलिखित को सुमेलित कीजिए: वाहनों में पश्च दृश्य के A. अवतल दर्पण i. लिए उपयोगी B. अवतल लेंस ii. सूक्ष्मदर्शियों में प्रयुक्त निकट दृष्टिता के लिए C. उत्तल दर्पण iii. प्रयुक्त D. उत्तल लेंस iv. टार्च प्रकाश में प्रयुक्त
- `sipahi-q-004797` (en, ambiguous: dup) — Match List-I (Person) with List-II (Link with the Reserve Bank): ⏎ List-I ⏎ A. Osborne Smith ⏎ B. D. Deshmukh ⏎ C. Sanjay Malhotra ⏎ D. Manmohan Singh ⏎ List-II ⏎ 1. 26th Governor ⏎ 2. Governor, later Prime Minister ⏎ 3. First Governor ⏎ 4. First Indian Governor
- `sipahi-q-008634` (hi, failed: no_lists) — सूची-I को सूची-II से सुमेलित कीजिए। ⏎ A. मीथेन; B. एथीन; C. एथाइन; D. प्रोपेन
- `sipahi-q-008639` (hi, failed: no_lists) — सूची-I को सूची-II से सुमेलित कीजिए। ⏎ A. ऐल्केन; B. ऐल्कीन; C. ऐल्काइन; D. बेंजीन
- `sipahi-q-009164` (en, ambiguous: dup) — Match the Governor of Bihar with the identification: ⏎ List-I ⏎ A. Jairamdas Daulatram ⏎ B. Nityanand Kanungo ⏎ C. R. D. Bhandare ⏎ D. Arif Mohammad Khan ⏎ List-II ⏎ 1. At the time of the 1975 Emergency ⏎ 2. First Governor in independent India ⏎ 3. At the time of the first President's Rule ⏎ 4. 42nd Governor
- `sipahi-q-009658` (en, ambiguous: dup) — Match List-I (Person) with List-II (Date of death): ⏎ List-I ⏎ A. Asha Bhosle ⏎ B. Dharmendra ⏎ C. Ajit Pawar ⏎ D. C. Khanduri ⏎ List-II ⏎ 1. 28 January 2026 ⏎ 2. 19 May 2026 ⏎ 3. 12 April 2026 ⏎ 4. 24 November 2025
- `sipahi-q-010046` (en, failed: no_lists) — Match List-I (Bihar project) with List-II (Date): ⏎ List-I ⏎ A. Kachchi Dargah–Raghopur section (phase 1) ⏎ B. Aunta–Simaria six-lane bridge ⏎ C. Purnia Airport (interim terminal) ⏎ D. Patna Metro first service ⏎ List-II ⏎ 1. 6 October 2025 ⏎ 2. 15 September 2025 ⏎ 3. 22 August 2025 ⏎ 4. 23 June 2025
- `daroga-q-000676` (hi, ambiguous: dup) — निम्न का मिलान करें– (i) प्रथम पंचवर्षीय योजना (A) 1966–69 (ii) वार्षिक योजना (B) 1951–56 (iii) चतुर्थ पंचवर्षीय योजना (C) 1978–79 (iv) रोलिंग प्लान (D) 1969–74 कूट : (i) (ii) (iii) (iv)
- `daroga-q-001046` (hi, failed: no_lists) — सूची–I को सूची–II से मेल कीजिए और कूट में से सही उत्तर को चुनिए– सूची–I सूची–II (संवैधानिक प्रावधान) (स्रोत) A. मौलिक अधिकार 1. ब्रिटिश संविधान B. राज्य की नीति निर्देशक 2. कनाडा का संविधान तत्व C. संसदीय सरकार 3. आइरिश संविधान D. केन्द्र-राज्य संबंध 4. अमेरिका का अधिकार पत्र A B C D
- `daroga-q-001080` (hi, failed: no_lists) — निम्नलिखित को सुमेलित कीजिए– आश्रम आयु A. ब्रह्मचर्य i. जन्म से 25 वर्ष B. गृहस्थ ii. 25 से 50 वर्ष C. वानप्रस्थ iii. 50 से 75 वर्ष D. संन्यास iv. 75 से 100 वर्ष
- `daroga-q-001191` (hi, ambiguous: dup) — सूची–I को सूची–II से सुमेलित कीजिए तथा नीचे दिए गए कूट से सही उत्तर चुनिए– सूची–I सूची–II (विशेषताएँ) (जानवर) 1. पर रहित कीड़ा A. कीवी 2. उड़ान रहित पक्षी B. सिल्वर फिश 3. अंग रहित रेंगने वाला C. मछली 4. अंग रहित पशु D. साँप कूटः (1) (2) (3) (4)
- `daroga-q-002470` (hi, failed: no_lists) — निम्नलिखित का मिलान कीजिए– (A) कोण के सामने वाली भुजा θ (i) tanθ कर्ण (B) कोण के आसन्न भुजा θ (ii) sinθ कर्ण (C) कोण के सामने वाली भुजा θ (iii) cosθ कोण के आसन्न भुजा θ (iv) secθ
- `daroga-q-002912` (hi, failed: no_lists) — Match List I with List II and select the correct answer by using the codes given below the lists. सूची I का सूची II से मिलान कीजिए और दिए गए कूटों में से सही उत्तर का चयन कीजिए। List I/ सूची I List II/ सूची II A. Formation of Gram 1. Article 50/ Panchayat/ग्राम पंचायत का अनुच्छेद गठन 50 B. Uniform Civil Code/ 2. Article 48/ एकसमान नागरिक संहिता अनुच्छेद 48 C. Agriculture and Animal 3. Article 40/ …
- `daroga-q-002939` (hi, failed: no_lists) — Match List I with List II/ सूची I को सूची II से सुमेलित कीजिए। List I/ सूची I List II/सूची II A. Kalibanga/कालीबंगा 1. Bhuj- Kachchh/भुज-कच्छ B. Surkotada/सुरकोटदा 2. Sindh/सिंध C. Kot Diji/कोट दीजी 3. Rajasthan/राजस्थान D. Banawali/बनावली 4. Haryana/हरियाणा
- `daroga-q-004744` (hi, failed: no_lists) — भारत के प्रमुख पर्वतीय दरों और राज्यों को सुमेलित कीजिए: . नाथू ला 1. उत्तराखंड ⏎ b. बोमडिला 2. सिक्किम ⏎ c. लिपुलेख 3. हिमाचल प्रदेश ⏎ d. रोहतांग 4. अरुणाचल प्रदेश
- `ntpc-q-009898` (en, failed: broken_text) — The following frequency table gives the marks obtained by 48 students in a class test. Marks Frequenc y 7 12 8 13 9 12 10 11 With reference to the frequency table, match the following statements: (Values are rounded off to three decimal places.) Column P Column Q i. The mean of the 1. 8.485 distribution ii. The standard 2. 1.207 deviation of the distribution iii. The variance of the 3. 1.099 distr…
