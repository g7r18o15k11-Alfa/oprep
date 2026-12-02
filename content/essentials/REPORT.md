# OP Essentials — शोध रिपोर्ट (रटने लायक ज़रूरी तथ्य)

**तारीख़:** 29 नवंबर 2026 · **फ़ोल्डर:** `content/essentials/` · **कुल:** 11 Essential Kit, 79 डेक, 1,980 कार्ड

ऐप के अध्ययन-भाग का नाम **OP Essentials** है और हर विषय का सेट एक **Essential Kit** है, जैसे "Maths Essential Kit" (गणित Essential Kit) और "Reasoning Essential Kit"। `essentials.json` में हर डेक पर `kit` फ़ील्ड है (जैसे `maths-essential-kit`), और ऊपर `kits[]` सूची में हर किट के डेक दिए हैं।

---

## 1. काम कैसे हुआ (तरीक़ा)

### 1.1 PYQ-आवृत्ति (हमारे अपने प्रश्न-बैंक से)
- **स्क्रिप्ट:** `tools/pyq_freq.py` → `pyq_freq.json`
- **डेटा:** `questions.jsonl` की वे पंक्तियाँ जिनमें `origin = "pyq"` है। हर परीक्षा में दोहराए गए प्रश्न एक ही बार गिने गए।

| परीक्षा | गिने गए PYQ |
|---|---|
| सिपाही | 4,072 |
| दारोगा | 3,241 |
| NTPC | 18,558 |
| SSC GD | 0 (बैंक में असली PYQ नहीं, केवल 198 मॉक/क्विज़ प्रश्न; ये अलग कॉलम `sscgd_mock` में गिने गए) |

- **विधि:** हर प्रश्न का पाठ (हिंदी + अंग्रेज़ी प्रश्न + सभी विकल्प) लिया गया। हर "परिवार" (जैसे ब्याज, घड़ी, विटामिन, अनुच्छेद) के लिए केस-असंवेदी regex चलाया गया, और कुछ परिवारों को उनके विषय तक सीमित रखा गया। एक प्रश्न एक परिवार में एक ही बार गिना गया।
- **मद-स्तर गिनती:** अनुच्छेद संख्या, अनुसूची, संशोधन, विटामिन, यंत्र, नदी, दिवस आदि हर मद अलग से गिने गए।
- **सीमा:** regex मोटा पैमाना है। उदाहरण के लिए, "अक्षर-श्रृंखला" परिवार में अंग्रेज़ी के कोई भी 3+ बड़े अक्षर गिने जाते हैं। इसलिए संख्याएँ **प्राथमिकता तय करने के लिए** हैं, सटीक टॉपिक-गिनती नहीं।
- **हिंदी/अंग्रेज़ी:** इनके लिए सिपाही बैंक के `topic_name_hi` टैग भी देखे गए। NTPC में अंग्रेज़ी/हिंदी विषय नहीं है।

### 1.2 सिलेबस
- **परीक्षाओं की `info.json`:** सिपाही (CSBC, कक्षा 9–10 स्तर), दारोगा (मुख्य पेपर-1 सामान्य हिंदी; पेपर-2 GS + गणित + मानसिक क्षमता), NTPC (GA 40/गणित 30/तर्क 30; GA में "Basics of Computers"), SSC GD (तर्क/GK/गणित/अंग्रेज़ी-हिंदी, 20-20)।
- **विषय-भार:** `blueprint.json` से।
- **वेबसाइट:** `web_import/data/syllabus/syllabus.json` भी देखी गई।
- **अग्निवीर:** `info.json` में आधिकारिक विषय-सूची "not found" है। इसलिए गणित/तर्क/विज्ञान/GK डेक पर `agniveer` टैग **अनुमान** है; आधिकारिक पुष्टि बाकी है।

### 1.3 सटीकता के नियम
- **गणना वाले कार्ड (1,054):**
  - सब Python से बने हैं, एक भी अंक हाथ से नहीं लिखा गया।
  - हर कार्ड पर `calc` फ़ील्ड है।
  - `VALIDATE.py` बिल्डर का कोड इस्तेमाल किए बिना, अपने स्वतंत्र कोड से हर उत्तर दोबारा निकालता है।
- **तथ्य वाले कार्ड:**
  - हर कार्ड पर `source` (URL) लिखा है।
  - 694 कार्डों पर `evidence` है, यानी स्रोत का छोटा उद्धरण।
  - `tools/verify_sources.py` ने आज (29-11-2026) उतारे गए स्रोत-पाठ में हर उद्धरण खोजा: **694/694 मिले, 0 नहीं मिले** (`verify_sources_log.txt`)।
  - Cambridge Dictionary के पन्नों पर 30/30 Preposition जोड़े भी मिले।
- **WebFetch वाले 35 कार्ड** (Britannica, Microsoft): इनके उद्धरण सारांश-टूल से मिले थे। ये लॉग में "WEBFETCH" लिखकर दर्ज हैं और ऑफ़लाइन दोबारा नहीं जाँचे जा सकते।
- **बदल सकने वाले तथ्य** (ज़िले-प्रमंडल की संख्या, संसद की सदस्य-संख्या, अनुसूचियों/भाषाओं की संख्या, UN दिवस आदि): `changeable: true` और `checked_on: 2026-11-29`।
- **पदधारी (मुख्यमंत्री, राज्यपाल आदि):** बिल्कुल नहीं रखे गए, "पहले व्यक्ति" वाले प्रश्न भी नहीं।
- **कॉपीराइट:** NCERT/प्रकाशक का पाठ नहीं उतारा गया। सब तथ्य अपने छोटे शब्दों में लिखे गए। अंग्रेज़ी उद्धरण केवल `evidence` फ़ील्ड में (छात्र को नहीं दिखेंगे)।
- **भाषा:** हिंदी देवनागरी में है। `VALIDATE.py` जाँचता है कि कहीं अरबी/उर्दू लिपि का अक्षर न हो।

### 1.4 प्रयुक्त स्रोत (आज खोले/उतारे गए)

| स्रोत | किन डेकों के लिए |
|---|---|
| भारत का संविधान (द्विभाषी, **1 मई 2024 तक अद्यतन**, विधायी विभाग), [PDF](https://cdnbbsr.s3waas.gov.in/s380537a945c7aaa788ccfcdf1b99b5d8f/uploads/2024/07/20240716890312078.pdf) | सारे राजव्यवस्था डेक |
| बिहार सरकार की आधिकारिक साइट: [State Profile](https://betastate.bihar.gov.in/statebiharprofile), [योजना विभाग प्रोफ़ाइल](https://betastate.bihar.gov.in/planning/stateprofile), [Districts](https://betastate.bihar.gov.in/districtofbihar.aspx) | बिहार GK |
| NIOS माध्यमिक सामाजिक विज्ञान (213), पाठ 1–27 (digital.nios.ac.in) | इतिहास, भूगोल, स्वतंत्रता आंदोलन |
| कामताप्रसाद गुरु, *हिंदी व्याकरण* (नागरी प्रचारिणी सभा; सार्वजनिक पाठ, hi.wikisource) | संधि, समास, वर्ण |
| McGregor, *Oxford Hindi-English Dictionary* (DSAL, शिकागो विश्वविद्यालय) | पर्यायवाची, विलोम, मुहावरे, तत्सम-तद्भव, एक शब्द, रिश्तों के शब्द |
| BIPM SI Brochure (9th ed.) | SI मात्रक |
| PubChem (NIH) | रासायनिक सूत्र (नाम → आणविक सूत्र API से मिलान) |
| WordNet 3.0 (Princeton) | यंत्र, अंग्रेज़ी शब्द-भंडार, कंप्यूटर शब्द, pH, अम्ल |
| Merck Manual (Consumer), MedlinePlus (NIH), NCI SEER, American Red Cross, NobelPrize.org | विटामिन, मानव शरीर, रक्त समूह |
| [UN International Days list](https://www.un.org/en/observances/list-days-weeks) | अंतरराष्ट्रीय दिवस |
| NIST (binary prefixes) | मेमोरी इकाइयाँ |
| Microsoft Support (Windows shortcuts) | कंप्यूटर शॉर्टकट |
| Wiktionary (irregular verbs, WordNet अपवाद-सूची से मिलाया) | अनियमित क्रियाएँ |
| Cambridge Dictionary व Cambridge Grammar | Articles, Narration, Passive, Preposition |
| Britannica | ध्वज, राष्ट्रगान, कोसी, सोन, दिल्ली सल्तनत, मौर्य, गुप्त |

---

## 2. पहले 2 हफ़्ते के लिए ज़रूरी डेक (नए छात्र — Beginner)

ये 18 डेक (~760 कार्ड) पहले 14 दिन में पक्के कराएँ। रोज़ लगभग 55 कार्ड; पहाड़े रोज़ दोहराएँ।

| दिन | डेक |
|---|---|
| 1–3 | `maths-tables-1-10`, `maths-squares-1-25`, `maths-frac-pct-basic`, `maths-pct-frac`, `reasoning-alphabet-forward`, `reasoning-alphabet-anchors` (EJOTY), `reasoning-opposite-letters` |
| 4–6 | `maths-tables-11-20`, `maths-cubes-1-15`, `maths-divisibility`, `maths-units`, `maths-speed-table`, `reasoning-direction`, `reasoning-relations` |
| 7–10 | `science-vitamins`, `science-human-body`, `science-si-units`, `science-instruments`, `polity-numbers`, `polity-schedules`, `polity-articles-beginner` |
| 11–14 | परीक्षा के अनुसार: सिपाही/दारोगा → `hindi-sandhi`, `hindi-samas`, `bihar-at-a-glance`, `history-freedom-movement`; SSC GD/सिपाही अंग्रेज़ी → `english-irregular-verbs`, `english-articles` |

**परीक्षा के अनुसार ज़ोर:**
- **सिपाही:** विज्ञान + इतिहास + हिंदी + बिहार GK के डेक (गणित केवल ~7%, तर्क ~1%)।
- **दारोगा:** इतिहास, भूगोल, राजव्यवस्था, गणित (~9%), तर्क (~13%), और मुख्य पेपर-1 के लिए सामान्य हिंदी।
- **NTPC:** गणित 30% और तर्क 30%, इसलिए पूरी Maths व Reasoning Kit, फिर GA (विज्ञान, राजव्यवस्था, कंप्यूटर)।
- **SSC GD:** गणित, तर्क, GK और अंग्रेज़ी या हिंदी (एक चुनना होता है)।

---

## 3. विषय-वार: क्या रटना है, और क्यों (PYQ प्रमाण के साथ)

संकेत: "PYQ" = सिपाही + दारोगा + NTPC के असली PYQ में उस परिवार वाले प्रश्नों की गिनती।

### 3.1 Maths Essential Kit (गणित Essential Kit) — 22 डेक, 715 कार्ड (B 391 · I 324)
**PYQ प्रमाण:**

| परिवार | PYQ |
|---|---|
| प्रतिशत | 1,531 |
| लाभ-हानि-छूट | 748 |
| त्रिकोणमिति | 735 |
| अनुपात | 572 |
| वर्ग/वर्गमूल | 571 |
| घात | 571 |
| औसत | 564 |
| क्षेत्रमिति | 505 |
| भिन्न/दशमलव | 501 |
| ब्याज | 434 |
| समय-कार्य | 359 |
| किमी/घं ↔ मी/से | 315 |
| विभाज्यता/शेषफल | 220 |
| घन/घनमूल | 181 |
| LCM-HCF | 170 |
| अभाज्य | 59 |
| सीधे भिन्न-प्रतिशत मान (12.5%, 33⅓% …) | 46 |

सिपाही में सबसे बड़े गणित टॉपिक (टैग से) बीजगणित 70, संख्या पद्धति 38, क्षेत्रमिति 37 और लाभ-हानि 31 हैं।

- **Beginner:**
  - पहाड़े 1–20
  - वर्ग 1–25
  - घन 1–15
  - भिन्न↔प्रतिशत (1/2…1/10, 1/20) और उलटा
  - 2–7 की घातें
  - अभाज्य 1–100
  - विभाज्यता (2, 3, 4, 5, 6, 8, 9, 10, 11, 12, 15, 25)
  - किमी/घं↔मी/से तालिका
  - मात्रक रूपांतरण
  - संख्या-तथ्य (1 लाख/करोड़/मिलियन, इकाई अंक चक्र)
- **Intermediate:**
  - पहाड़े 21–30
  - वर्ग 26–50
  - घन 16–30
  - वर्गमूल/घनमूल पहचान
  - √2…√13 (3 दशमलव)
  - 1/7, 1/9, 1/11…1/19 के प्रतिशत
  - 39 सूत्र, हर एक हल किए उदाहरण के साथ (ब्याज, लाभ-हानि, औसत, चाल, कार्य, क्षेत्रमिति, बहुभुज, AP)
  - त्रिकोणमितीय मान व सर्वसमिकाएँ
  - बीजगणित सर्वसमिकाएँ
- **Advanced:** अलग डेक नहीं। Intermediate पूरा हो तो वही उन्नत अभ्यास है।
- **परीक्षाएँ:** सभी 5। त्रिकोणमिति/बीजगणित केवल सिपाही, दारोगा, NTPC के लिए।

### 3.2 Reasoning Essential Kit (तर्कशक्ति Essential Kit) — 11 डेक, 198 कार्ड (B 128 · I 70)
**PYQ प्रमाण** (लगभग सब NTPC से; सिपाही में तर्क लगभग नहीं):

| परिवार | PYQ |
|---|---|
| अक्षर-आधारित प्रश्न | 5,409 |
| संख्या-श्रृंखला | 1,133 |
| रक्त-संबंध | 810 |
| कोडिंग-डिकोडिंग | 621 |
| गणितीय संक्रिया | 587 |
| सादृश्य | 544 |
| कथन-निष्कर्ष | 342 |
| दिशा | 299 |
| वर्गीकरण | 114 |
| कैलेंडर | 33 |
| घड़ी | 17 |
| वेन | 7 |

- **Beginner:**
  - A=1…Z=26
  - उल्टा स्थान (27 − n)
  - EJOTY और 3/4 के गुणज वाले अक्षर
  - स्वरों के स्थान
  - विपरीत जोड़े (योग 27)
  - दिशा-मोड़ तालिका (90°/45°/180°)
  - रिश्तों के 23 शब्द (हिंदी→अंग्रेज़ी)
  - वेन की मूल स्थितियाँ
- **Intermediate:**
  - कोडिंग के पैटर्न (shift, विपरीत, स्थान-योग, उल्टा)
  - 16 श्रृंखला-पैटर्न
  - विषम दिन व लीप वर्ष (असली तारीख़ों के दिन Python `datetime` से)
  - घड़ी: सूत्र, कोण, दिन में सुइयों के मिलन/विपरीत/समकोण की संख्या (सिमुलेशन से), दर्पण-समय
- **परीक्षाएँ:** दारोगा, NTPC, SSC GD, अग्निवीर। सिपाही में तर्क का भार लगभग शून्य है।

### 3.3 English Essential Kit — 9 डेक, 309 कार्ड (B 130 · I 179)
**PYQ प्रमाण (सिपाही टैग):**

| टॉपिक | PYQ |
|---|---|
| Fill in the blanks | 68 |
| Parts of speech | 23 |
| Voice | 21 |
| Idioms | 19 |
| Synonyms | 19 |
| Narration | 15 |
| Antonyms | 15 |
| One-word | 11 |

Regex से: narration 32, preposition-विकल्प 19।

- **Beginner:**
  - 124 अनियमित क्रियाएँ, हिंदी अर्थ सहित। रूप Wiktionary से लिए और WordNet अपवाद-सूची से मिलाए। अप्रचलित/बोली वाले रूप हटाए गए।
  - Articles के 6 नियम (Cambridge)
- **Intermediate:**
  - 60 One-word (हर एक WordNet परिभाषा से जाँचा गया)
  - 23 Synonyms और 25 Antonyms (केवल वे जोड़े जो WordNet में पर्याय/विलोम-संबंध से जुड़े हैं)
  - 15 Confusing words
  - 30 fixed prepositions (Cambridge पन्नों पर मिलान)
  - Narration के 19 बदलाव
  - Passive के 7 ढाँचे
- **परीक्षाएँ:** सिपाही, SSC GD (अंग्रेज़ी चुनने वाले)। दारोगा पेपर-2 और NTPC में अंग्रेज़ी नहीं है।

### 3.4 Hindi Essential Kit (हिंदी Essential Kit) — 8 डेक, 240 कार्ड (B 85 · I 155)
**PYQ प्रमाण (सिपाही टैग):**

| टॉपिक | PYQ |
|---|---|
| हिंदी साहित्य | 95 |
| पर्यायवाची | 32 |
| संधि | 23 |
| समास | 20 |
| विलोम | 20 |
| अनेक शब्दों के लिए एक शब्द | 17 |
| मुहावरे | 15 |
| वर्णमाला | 11 |
| लिंग | 9 |
| तत्सम-तद्भव | 6 |
| लोकोक्ति | 6 |

- **Beginner:**
  - संधि के 39 कार्ड: भेद, नियम, और दीर्घ/गुण/वृद्धि/यण/अयादि/व्यंजन/विसर्ग के उदाहरण। हर उदाहरण गुरु के व्याकरण के पृष्ठ पर मिलाया गया।
  - समास के 30 कार्ड
  - उच्चारण-स्थान व प्रयत्न के 16 कार्ड
- **Intermediate:**
  - तत्सम↔तद्भव के 33 जोड़े, दोनों दिशाओं में (हर तद्भव की व्युत्पत्ति McGregor कोश से मिलाई गई)
  - 27 पर्यायवाची समूह
  - 19 विलोम
  - 19 मुहावरे
  - 24 एक-शब्द
- **परीक्षाएँ:** सिपाही, दारोगा (मुख्य पेपर-1, अर्हक 30%), SSC GD (हिंदी चुनने वाले)।
- **कमी:** लिंग/वचन/कारक/उपसर्ग-प्रत्यय/अलंकार के डेक नहीं बने (देखें §5)।

### 3.5 General Science Essential Kit (सामान्य विज्ञान Essential Kit) — 10 डेक, 170 कार्ड (B 135 · I 35)
**PYQ प्रमाण:**
- यंत्र 172; मद-स्तर पर: बैरोमीटर 11, दूरदर्शी 11, थर्मामीटर 10
- प्रकाश/लेंस/दर्पण 139
- रोग 110
- रासायनिक नाम/सूत्र 109; मद-स्तर पर: मार्श गैस/मीथेन 33, सिरका 29, चूना पत्थर 28, नमक 19, बेकिंग सोडा 15
- मात्रक 92; मद-स्तर पर: वोल्ट 73, न्यूटन 48, वाट 31, जूल 30
- मानव शरीर 59
- विटामिन 51; मद-स्तर पर: C 20, A 17, D 15; स्कर्वी 8, रिकेट्स 7, रतौंधी 6

**डेक:**
- **Beginner:**
  - SI मात्रक: 7 मूल + 13 व्युत्पन्न + लीटर/हेक्टेयर/टन/प्रकाश वर्ष/डायोप्टर/डेसिबल
  - 40 तत्वों के प्रतीक व परमाणु क्रमांक (1–30 और Ag, Sn, I, Ba, W, Pt, Au, Hg, Pb, U), `periodictable` से गणना
  - pH व प्राकृतिक अम्ल
  - विटामिन व कमी से रोग
  - मानव शरीर
  - रक्त समूह
  - 23 यंत्र
  - वायु के तथ्य
- **Intermediate:**
  - 31 रासायनिक सूत्र, हर एक PubChem आणविक सूत्र से मिलाया गया
  - लेंस के मूल तथ्य
- **परीक्षाएँ:** सभी। सिपाही पेपर में विज्ञान ~24% है।

### 3.6 Static GK Essential Kit (स्थैतिक GK) — 2 डेक, 29 कार्ड
**PYQ प्रमाण:**
- दिवस 267; मद-स्तर पर: 26 जनवरी 19, 8 मार्च 16, बिहार दिवस 15, 2 अक्टूबर 15, मज़दूर दिवस 14, 5 जून 12
- राष्ट्रीय प्रतीक 32; मद-स्तर पर: राजचिह्न 21, पंचांग 14

**डेक:**
- 22 अंतरराष्ट्रीय दिवस, केवल UN की आधिकारिक सूची से (`changeable`)
- ध्वज/राष्ट्रगान/राष्ट्रगीत के 7 कार्ड (Britannica)

**कमी:** भारतीय राष्ट्रीय दिवस, राष्ट्रीय पशु/पक्षी/पुष्प, राज्य-राजधानी और संगठन-मुख्यालय नहीं बने, क्योंकि आधिकारिक स्रोत आज नहीं खुले (देखें §5)।

### 3.7 Bihar GK Essential Kit (बिहार GK) — 4 डेक, 47 कार्ड
**PYQ प्रमाण:**
- ज़िला/प्रमंडल वाले प्रश्न 188
- सिपाही बिहार-GK टॉपिक: वन-अभयारण्य 20, नदियाँ 11, गठन 10
- नदियों के ज़िक्र: गंगा 165, सोन 46, कोसी 29, गंडक 18

**डेक:**
- गठन 22-3-1912, राजधानी, 9 प्रमंडल, 38 ज़िले, 101 अनुमंडल, 534 प्रखंड, क्षेत्रफल 94,163 वर्ग किमी, सीमाएँ (सब `changeable` जहाँ लागू)
- जनगणना 2011 के ज़िला-रिकॉर्ड: केवल वे जिन पर बिहार सरकार के दोनों पन्ने सहमत हैं
- नदियाँ: कोसी "बिहार का शोक", सोन; ज़िलों की नदियाँ बिहार सरकार की ज़िला-सूची से
- इतिहास के बिहार-तथ्य: चंपारण 1917, कुँवर सिंह, बक्सर 1764, स्थायी बंदोबस्त 1793, नालंदा-विक्रमशिला

**परीक्षाएँ:** सिपाही (~9%), दारोगा।

### 3.8 Polity Essential Kit (राजव्यवस्था) — 7 डेक, 170 कार्ड (B 75 · I 81 · A 14)
**PYQ प्रमाण:**
- अनुच्छेद 408; सबसे ज़्यादा ज़िक्र:

| अनुच्छेद | 21 | 19 | 32 | 14 | 5 | 39 | 15 | 226 | 44 | 42 | 356 | 370 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| ज़िक्र | 27 | 27 | 24 | 17 | 15 | 15 | 14 | 13 | 13 | 13 | 12 | 12 |

- संशोधन 241: 42वाँ 33, 44वाँ 19, 73वाँ 13, 52वाँ 12, 74वाँ 12, 86वाँ 10
- भाग 194
- अनुसूची 125: 8वीं 21, 5वीं 13, 11वीं 12, 10वीं 12

**डेक:**
- अनुच्छेद 3 स्तरों में:
  - मूल: 22 अनुच्छेद, दोनों दिशाओं में = 44 कार्ड
  - आगे के: 39
  - उन्नत: 14
- 25 भाग (भाग VII हटाया; गिनती संविधान-पाठ से गणना)
- 12 अनुसूचियाँ + 8वीं की 22 भाषाएँ (पाठ से गणना)
- 15 प्रमुख संशोधन, वर्ष सहित
- 16 ज़रूरी संख्याएँ (आयु, कार्यकाल, सदस्य, 14 दिन, 15%, 26-11-1949)

हर English शीर्षक संविधान के आधिकारिक पाठ में मिलाया गया।

**परीक्षाएँ:** सभी।

### 3.9 Geography Essential Kit (भूगोल) — 1 डेक, 12 कार्ड
**PYQ प्रमाण:** नदी 293, राज्य/राजधानी 155।

**डेक (NIOS से):** भारत का क्षेत्रफल/स्थान/2.42%, स्थल-सीमा 15,200 किमी, कर्क रेखा, मानक याम्योत्तर 82°30′, पश्चिमी घाट/अनाइमुडी, हिमालय की चोटियाँ और दर्रे, शीतकालीन पवनें।

**कमी:** मिट्टी, नदियों के उद्गम, राज्य-राजधानी अभी बाकी।

### 3.10 History Essential Kit (इतिहास) — 3 डेक, 58 कार्ड
**PYQ प्रमाण:** वंश/संस्थापक 241, आंदोलन 269।

**डेक:**
- प्राचीन (19): हड़प्पा स्थल, वेद, तीर्थंकर, बुद्ध, मौर्य, कलिंग शिलालेख, कुषाण, गुप्त, फाह्यान
- मध्य-आधुनिक (16): सल्तनत काल-क्रम, पानीपत 1526, प्लासी/बक्सर, 1857 के नेता, नील/मुंडा विद्रोह
- स्वतंत्रता आंदोलन (23 घटनाएँ, वर्ष सहित): 1885 से जून 1947 तक

### 3.11 Computer Essential Kit (कंप्यूटर) — 2 डेक, 32 कार्ड
- **सिलेबस में:** NTPC ("Basics of Computers"); सिपाही बैंक में GK के अध्याय 4.5/4.6।
- **PYQ प्रमाण:** कंप्यूटर वाले 678 प्रश्न (621 NTPC) — Windows 187, MS Office 178, शॉर्टकट 130, RAM/ROM 122।

**डेक:**
- 15 मूल शब्द (WordNet), KiB/MiB/GiB (NIST)
- 14 Windows शॉर्टकट (Microsoft)

---

## 4. सभी डेक (किट, स्तर, कार्ड, प्राथमिकता)

स्तर: B = Beginner, I = Intermediate, A = Advanced

| किट | डेक id | शीर्षक | स्तर | कार्ड | प्राथमिकता | mode | परीक्षाएँ |
|---|---|---|---|---|---|---|---|
| Maths | `maths-tables-1-10` | पहाड़े 1 से 10 तक | B | 100 | 5 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-tables-11-20` | पहाड़े 11 से 20 तक | B | 100 | 5 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-tables-21-30` | पहाड़े 21 से 30 तक | I | 100 | 3 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-squares-1-25` | वर्ग 1 से 25 तक | B | 25 | 5 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-squares-26-50` | वर्ग 26 से 50 तक | I | 25 | 4 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-cubes-1-15` | घन 1 से 15 तक | B | 15 | 4 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-cubes-16-30` | घन 16 से 30 तक | I | 15 | 3 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-sqrt-perfect` | पूर्ण वर्गों के वर्गमूल (√1 से √2500) | I | 50 | 4 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-cbrt-perfect` | पूर्ण घनों के घनमूल (∛1 से ∛27000) | I | 30 | 3 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-surds` | अपरिमेय वर्गमूल (3 दशमलव तक) | I | 10 | 4 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-frac-pct-basic` | भिन्न ↔ प्रतिशत (मूल) | B | 19 | 5 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-frac-pct-advanced` | भिन्न ↔ प्रतिशत (आगे के) | I | 23 | 4 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-pct-frac` | प्रतिशत → भिन्न (उलटा अभ्यास) | B | 25 | 5 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-powers` | 2, 3, 4, 5, 6, 7 की घातें | B | 37 | 4 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-primes-100` | 1 से 100 तक अभाज्य संख्याएँ | B | 16 | 4 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-divisibility` | विभाज्यता के नियम | B | 12 | 4 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-formulas` | ज़रूरी सूत्र (उदाहरण सहित) | I | 39 | 5 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-speed-table` | किमी/घंटा ↔ मीटर/सेकंड तालिका | B | 9 | 4 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-trig` | त्रिकोणमितीय मान और सर्वसमिकाएँ | I | 22 | 4 | table | sipahi, daroga, ntpc |
| Maths | `maths-algebra-identities` | बीजगणित की सर्वसमिकाएँ | I | 10 | 4 | flash | sipahi, daroga, ntpc |
| Maths | `maths-number-facts` | संख्या पद्धति के तथ्य | B | 20 | 4 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| Maths | `maths-units` | मात्रकों के रूपांतरण | B | 13 | 4 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Reasoning | `reasoning-alphabet-forward` | अक्षरों का स्थान: A = 1 से Z = 26 | B | 26 | 5 | table | daroga, ntpc, sscgd, agniveer |
| Reasoning | `reasoning-alphabet-reverse` | उल्टा स्थान: A = 26 से Z = 1 | B | 26 | 4 | table | daroga, ntpc, sscgd, agniveer |
| Reasoning | `reasoning-alphabet-anchors` | EJOTY, स्वर और पहचान-बिंदु | B | 16 | 5 | flash | daroga, ntpc, sscgd, agniveer |
| Reasoning | `reasoning-opposite-letters` | विपरीत अक्षर-जोड़े (A↔Z, B↔Y …) | B | 13 | 5 | table | daroga, ntpc, sscgd, agniveer |
| Reasoning | `reasoning-coding-basics` | कोडिंग-डिकोडिंग के मूल पैटर्न | I | 13 | 4 | flash | daroga, ntpc, sscgd, agniveer |
| Reasoning | `reasoning-number-series` | संख्या-श्रृंखला के आम पैटर्न | I | 16 | 4 | flash | daroga, ntpc, sscgd, agniveer |
| Reasoning | `reasoning-calendar` | कैलेंडर: विषम दिन और लीप वर्ष | I | 24 | 3 | flash | daroga, ntpc, sscgd, agniveer |
| Reasoning | `reasoning-clock` | घड़ी: कोण और सुइयों के नियम | I | 17 | 3 | flash | daroga, ntpc, sscgd, agniveer |
| Reasoning | `reasoning-direction` | दिशा: मुड़ने के नियम | B | 18 | 4 | table | daroga, ntpc, sscgd, agniveer |
| Reasoning | `reasoning-relations` | रक्त-संबंध के शब्द (हिंदी-अंग्रेज़ी) | B | 23 | 4 | table | daroga, ntpc, sscgd, agniveer |
| Reasoning | `reasoning-venn` | वेन आरेख: तीन मूल स्थितियाँ | B | 6 | 2 | flash | daroga, ntpc, sscgd, agniveer |
| English | `english-irregular-verbs` | अनियमित क्रियाएँ (V1 – V2 – V3) | B | 124 | 5 | table | sipahi, sscgd |
| English | `english-one-word` | One Word Substitution (एक शब्द) | I | 60 | 4 | flash | sipahi, sscgd |
| English | `english-synonyms` | Synonyms (पर्यायवाची) | I | 23 | 3 | flash | sipahi, sscgd |
| English | `english-antonyms` | Antonyms (विलोम) | I | 25 | 3 | flash | sipahi, sscgd |
| English | `english-confusing-words` | मिलते-जुलते शब्द (Confusing words) | I | 15 | 3 | flash | sipahi, sscgd |
| English | `english-fixed-prepositions` | निश्चित Preposition वाले शब्द | I | 30 | 4 | table | sipahi, sscgd |
| English | `english-articles` | Articles (a, an, the) के नियम | B | 6 | 4 | flash | sipahi, sscgd |
| English | `english-narration` | Direct → Indirect: काल और शब्दों के बदलाव | I | 19 | 5 | table | sipahi, sscgd |
| English | `english-passive` | Passive Voice: हर काल का ढाँचा | I | 7 | 5 | table | sipahi, sscgd |
| Hindi | `hindi-sandhi` | संधि: भेद, नियम और उदाहरण | B | 39 | 5 | flash | sipahi, daroga, sscgd |
| Hindi | `hindi-samas` | समास: भेद और पहचान | B | 30 | 5 | flash | sipahi, daroga, sscgd |
| Hindi | `hindi-varn-uchcharan` | वर्ण-विचार: उच्चारण स्थान और प्रयत्न | B | 16 | 4 | table | sipahi, daroga, sscgd |
| Hindi | `hindi-tatsam-tadbhav` | तत्सम → तद्भव (आम जोड़े) | I | 66 | 3 | table | sipahi, daroga, sscgd |
| Hindi | `hindi-paryayvachi` | पर्यायवाची (परीक्षा में बार-बार) | I | 27 | 5 | table | sipahi, daroga, sscgd |
| Hindi | `hindi-vilom` | विलोम शब्द (परीक्षा में बार-बार) | I | 19 | 5 | table | sipahi, daroga, sscgd |
| Hindi | `hindi-muhavare` | मुहावरे (अर्थ सहित) | I | 19 | 4 | flash | sipahi, daroga, sscgd |
| Hindi | `hindi-ek-shabd` | अनेक शब्दों के लिए एक शब्द | I | 24 | 4 | flash | sipahi, daroga, sscgd |
| General Science | `science-si-units` | SI मात्रक (मूल और व्युत्पन्न) | B | 27 | 5 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| General Science | `science-elements` | तत्व: परमाणु क्रमांक और प्रतीक | B | 40 | 4 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| General Science | `science-chemical-formulas` | आम रासायनिक नाम और सूत्र | I | 31 | 4 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| General Science | `science-acids-ph` | अम्ल, क्षार और pH | B | 8 | 4 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| General Science | `science-vitamins` | विटामिन, खनिज और कमी से रोग | B | 14 | 5 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| General Science | `science-human-body` | मानव शरीर: ज़रूरी संख्याएँ और तथ्य | B | 14 | 5 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| General Science | `science-blood-groups` | रक्त समूह | B | 3 | 3 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| General Science | `science-instruments` | यंत्र और उनका काम | B | 23 | 5 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| General Science | `science-lens-mirror` | प्रकाश: लेंस के मूल तथ्य | I | 4 | 4 | flash | sipahi, daroga, ntpc |
| General Science | `science-everyday-facts` | वायु और तत्वों के आम तथ्य | B | 6 | 3 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| Static GK | `gk-international-days` | महत्वपूर्ण अंतरराष्ट्रीय दिवस (UN सूची से) | B | 22 | 4 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Static GK | `gk-national-symbols` | राष्ट्रीय प्रतीक (राष्ट्रगान, ध्वज, गीत) | B | 7 | 4 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| Bihar GK | `bihar-at-a-glance` | बिहार एक नज़र में (प्रशासन और भूगोल) | B | 17 | 5 | table | sipahi, daroga |
| Bihar GK | `bihar-census-2011` | बिहार: जनगणना 2011 के ज़िला-स्तरीय रिकॉर्ड | I | 9 | 4 | table | sipahi, daroga |
| Bihar GK | `bihar-rivers` | बिहार की नदियाँ | I | 14 | 4 | flash | sipahi, daroga |
| Bihar GK | `bihar-history-links` | इतिहास में बिहार (महत्वपूर्ण तथ्य) | I | 7 | 4 | flash | sipahi, daroga |
| Polity | `polity-articles-beginner` | संविधान के प्रमुख अनुच्छेद (मूल) | B | 44 | 5 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| Polity | `polity-articles-intermediate` | संविधान के प्रमुख अनुच्छेद (आगे के) | I | 39 | 4 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| Polity | `polity-articles-advanced` | संविधान के प्रमुख अनुच्छेद (उन्नत) | A | 14 | 2 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| Polity | `polity-parts` | संविधान के भाग (Parts) | I | 27 | 4 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Polity | `polity-schedules` | संविधान की 12 अनुसूचियाँ | B | 15 | 5 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Polity | `polity-amendments` | प्रमुख संविधान संशोधन | I | 15 | 4 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| Polity | `polity-numbers` | संविधान की ज़रूरी संख्याएँ (आयु, कार्यकाल, सदस्य) | B | 16 | 5 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Geography | `geography-india-basics` | भारत का भूगोल: आधारभूत तथ्य | B | 12 | 4 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| History | `history-ancient` | प्राचीन भारत: ज़रूरी तथ्य | B | 19 | 4 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| History | `history-medieval-modern` | मध्यकाल से 1857 तक | I | 16 | 4 | flash | sipahi, daroga, ntpc, sscgd, agniveer |
| History | `history-freedom-movement` | स्वतंत्रता आंदोलन: घटनाएँ और वर्ष | B | 23 | 5 | table | sipahi, daroga, ntpc, sscgd, agniveer |
| Computer | `computer-basics` | कंप्यूटर: मूल शब्द और मेमोरी | B | 18 | 4 | flash | ntpc, sipahi |
| Computer | `computer-shortcuts` | Windows कीबोर्ड शॉर्टकट | I | 14 | 4 | table | ntpc, sipahi |

---

## 5. छोड़े गए (संदेह) और अभी बाकी

### 5.1 छोड़े गए: स्रोत आपस में असहमत
| तथ्य | असहमति | फ़ैसला |
|---|---|---|
| समास के कुल भेद | कामताप्रसाद गुरु: 4 मुख्य भेद (कर्मधारय, द्विगु तत्पुरुष के उपभेद); परीक्षा-पुस्तकें: 6 | हर भेद का कार्ड रखा; "कुल कितने भेद" का कार्ड नहीं |
| हिंदी वर्णमाला में स्वर/व्यंजन की कुल संख्या | पुस्तकों में अलग-अलग गिनती | गिनती का कार्ड नहीं |
| विरंजक चूर्ण का सूत्र | CaOCl₂ (स्कूली) बनाम Ca(OCl)₂ (PubChem: calcium hypochlorite) | छोड़ा |
| गुप्त वंश का संस्थापक | NIOS व ALFA: श्रीगुप्त; Britannica: पहला शासक चंद्रगुप्त प्रथम | छोड़ा |
| मौर्य साम्राज्य की स्थापना का वर्ष | NIOS/ALFA 322 ई.पू.; Britannica c. 321 ई.पू. | केवल संस्थापक रखा |
| कलिंग युद्ध का वर्ष | NIOS 260 ई.पू.; ALFA 261 ई.पू. | केवल "13वाँ शिलालेख" रखा |
| चौरी-चौरा कांड की तारीख़ | NIOS 9 फ़रवरी 1922; ALFA 5 फ़रवरी 1922 (आम तौर पर 4 फ़रवरी भी लिखा मिलता है) | केवल "असहयोग आंदोलन वापसी का कारण, 1922" रखा |
| एवरेस्ट की ऊँचाई | NIOS 8848 मी; ALFA 8848.86 मी (2020 का नया मान) | छोड़ा |
| भारत की तटरेखा | NIOS 6100 किमी (मुख्य भूमि); अन्य 7516.6 किमी (द्वीपों सहित) | छोड़ा |
| बिहार की कुल जनसंख्या, घनत्व, लिंगानुपात, साक्षरता, पंचायतें, पुलिस ज़िले | बिहार सरकार के दो पन्नों पर अलग आँकड़े (जनगणना अंतिम बनाम अनंतिम; पंचायतें 8,053 बनाम 8,471; पुलिस ज़िले 43 बनाम 44) | छोड़े |
| "अपना उल्लू सीधा करना" | PYQ-उत्तर "अपना काम निकालना"; McGregor: "उल्लू बनाना" (धोखा देना) | छोड़ा |
| "चाची" का अर्थ | McGregor में "पिता की छोटी बहन" भी लिखा; आम प्रयोग "चाचा की पत्नी" | छोड़ा |
| अंग्रेज़ी जोड़े frugality-economy, malice-ill will, shy-coy, coincidence-chance, instigate-provoke, exterminate-destroy, enormous-huge, ancient-modern, praise-criticism, profit-loss, implicate-exonerate, arrival-departure | WordNet में पर्याय/विलोम-संबंध नहीं मिला | हटाए |

### 5.2 छोड़े गए: आज आधिकारिक स्रोत नहीं खुला या पुष्टि नहीं हुई
- **बंद रहीं साइटें:** NCERT (ncert.nic.in), Know India, बिहार सरकार के विभागीय पोर्टल, nios.ac.in (मुख्य साइट) — ये इस वातावरण से नहीं खुले।
- **अधूरे डेक (स्रोत के बिना नहीं बनाए):**
  - राष्ट्रीय पशु/पक्षी/पुष्प/वृक्ष/फल/नदी/जलीय जीव/विरासत पशु, राजचिह्न, राष्ट्रीय पंचांग
  - भारतीय राष्ट्रीय दिवस (शिक्षक दिवस, हिंदी दिवस, राष्ट्रीय खेल दिवस, मज़दूर दिवस आदि)
  - राज्य-राजधानी (आंध्र प्रदेश की राजधानी वैसे भी विवादित है), संगठन-मुख्यालय, पूर्ण रूप, पुस्तक-लेखक
- **सिपाही/दारोगा के लिए ज़रूरी विषय जो बाकी हैं:**
  - लिंग, वचन, कारक, उपसर्ग-प्रत्यय, अलंकार-रस-छंद, हिंदी साहित्यकार-रचनाएँ। गुरु के व्याकरण में स्रोत-पाठ है, पर समय पर पूरे नहीं हुए। अगला काम यही है।
- **ऐसे तथ्य जिनका आधिकारिक उद्धरण नहीं मिला:**
  - AB सर्वग्राही (Red Cross पन्ने पर "universal recipient" का साफ़ कथन नहीं)
  - दुग्धमापी/लैक्टोमीटर (WordNet में नहीं)
  - टार्टरिक अम्ल–इमली, ऑक्सैलिक अम्ल–टमाटर (स्रोत में केवल "कई फल/पौधे")
  - सबसे छोटी हड्डी स्टेपीज़ (स्रोत में केवल नाम)
  - दिल्ली सल्तनत के वंशों के संस्थापक (Britannica पन्ना अधूरा मिला)
  - लेंस/दर्पण सूत्र (1/f = 1/v + 1/u; केवल WordNet वाले तथ्य रखे)
- **पदधारी:** नियम के अनुसार कोई कार्ड नहीं ("पहले राष्ट्रपति/मुख्यमंत्री" भी नहीं)।

---

## 6. ALFA की मौजूदा सामग्री से तुलना (sipahi/notes व oneliners.jsonl)

**मिलान हुआ** (ALFA और स्रोत एक जैसे):
- 9 प्रमंडल, 38 ज़िले, 101 अनुमंडल, 534 प्रखंड
- बिहार दिवस 22 मार्च 1912
- क्षेत्रफल 94,163 वर्ग किमी
- 206 हड्डियाँ
- 32/20 दाँत
- 37°C (98.6°F)
- RBC का जीवन 120 दिन
- उच्च न्यायालय 62 / सर्वोच्च न्यायालय 65 वर्ष
- 8वीं अनुसूची में 22 भाषाएँ, मैथिली 92वें संशोधन (2003) से
- 42वाँ (समाजवादी, पंथनिरपेक्ष, अखंडता), 52वाँ (दसवीं अनुसूची), 61वाँ (18 वर्ष), 86वाँ (21A) संशोधन
- 25 भाग
- कर्क रेखा, 82°30′ पूर्व
- स्थल-सीमा 15,200 किमी
- जलियाँवाला बाग़ 13-4-1919
- कोसी "बिहार का शोक"
- विटामिन-रोग के जोड़े (A-रतौंधी, B1-बेरी-बेरी, B3-पेलाग्रा, C-स्कर्वी, D-रिकेट्स)
- नाइट्रोजन 78% / ऑक्सीजन 21%
- फ़ीमर सबसे लंबी हड्डी

**असहमति या अधूरापन, जिसे सुधारना चाहिए:**
1. **कलिंग युद्ध:** ALFA में "261 ई.पू." (one-liner और नोट्स), NIOS में 260 ई.पू.। दोनों में से किसी एक को सही मानने से पहले पक्का स्रोत चाहिए; तब तक ALFA में "लगभग 261/260 ई.पू." लिखना सुरक्षित है।
2. **चौरी-चौरा:** ALFA "5 फ़रवरी 1922", NIOS "9 फ़रवरी 1922"। तारीख़ पर स्रोत-विरोध है।
3. **सर्वदाता:** ALFA में केवल "O" लिखा है; Red Cross के अनुसार **O नेगेटिव** लाल रक्त कणिकाओं का सार्वत्रिक दाता है (और प्लाज़्मा का सार्वत्रिक दाता AB)। ALFA one-liner में "O−" लिखना ज़्यादा सही है।
4. **गुप्त वंश का संस्थापक:** ALFA "श्रीगुप्त" (NIOS से मेल), पर Britannica पहला शासक चंद्रगुप्त प्रथम मानता है। परीक्षा-उत्तर में भ्रम संभव है; नोट में दोनों बातें लिखी जाएँ।
5. **बदलने वाले तथ्य:** ALFA one-liners में पदधारी (राज्यपाल, मंत्री) और "अभी" वाले आँकड़े (राज्यसभा 245 सदस्य) हैं। ये बदलते रहते हैं, इसलिए इन पर जाँच-तारीख़ ज़रूरी है। संविधान के अनुसार राज्यसभा अधिकतम 238 + 12 = 250, जो ALFA से मेल खाता है।

---

## 7. फ़ाइलें

| फ़ाइल | क्या है |
|---|---|
| `essentials.json` | 11 किट, 79 डेक, 1,980 कार्ड (`section: "OP Essentials"`) |
| `REPORT.md` | यह रिपोर्ट |
| `VALIDATE.py` | स्वतंत्र जाँच। चलाएँ: `python3 -W ignore VALIDATE.py` |
| `VALIDATE_log.txt` | आख़िरी रन: decks=79, cards=1980, computed_cards_rechecked=1054, **errors=0** |
| `verify_sources_log.txt` | स्रोत-उद्धरण जाँच: 694/694 मिले; Cambridge 30/30; WebFetch उद्धरण 35 |
| `pyq_freq.json` | PYQ-आवृत्ति के आँकड़े व विधि |
| `tools/build_all.py` | सारा JSON दोबारा बनाता है |
| `tools/build_*.py` | हर विषय का बिल्डर |
| `tools/pyq_freq.py` | आवृत्ति-विश्लेषण |
| `tools/verify_sources.py` | स्रोत-जाँच (इसके लिए /tmp/src के स्नैपशॉट चाहिए) |
| `tools/sources/` | छोटे स्रोत-अंश: संविधान के भाग व 8वीं अनुसूची, PubChem जाँच, Wiktionary क्रिया-सूची, संविधान अनुच्छेद-शीर्षक |

**दोबारा बनाने की ज़रूरतें:** `nltk` + WordNet 3.0 डेटा, `periodictable`। `VALIDATE.py` को केवल `periodictable` चाहिए। एक बार जानबूझकर 4 कार्ड बिगाड़कर भी जाँचा गया: `VALIDATE.py` ने चारों ग़लतियाँ पकड़ीं।

### कार्ड-ढाँचा (SCHEMA के अनुसार)
- **डेक:** `id, kit, kit_name_hi, kit_name_en, subject, title_hi, title_en, level, exams[], why_hi, priority, mode, source, cards[]` (कुछ में `note_hi`)
- **कार्ड:** `id, front_hi, back_hi, front_en, back_en, tags, source, changeable, checked_on`
- **अतिरिक्त फ़ील्ड:** `calc`/`computed` (गणना), `evidence` (स्रोत-उद्धरण), `webfetch`, `wordnet_check`, `pubchem`, `cambridge_check`। ऐप इन्हें अनदेखा कर सकता है।
- **हिंदी-केवल डेक** (संधि, समास आदि) में `front_en/back_en` खाली (null) हैं।
