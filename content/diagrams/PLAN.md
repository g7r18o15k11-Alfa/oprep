# OPrep explanation-diagram library — PLAN

Goal: add a picture to an MCQ explanation only where a picture teaches better than text (structures, ray paths, cycles, flows, timelines, formula sheets with figures).

## How the list was chosen

1. Read `sipahi/manifest.json` + `sipahi/topic_index.csv` (topic ids) and `daroga/manifest.json`.
2. Counted questions per topic in `sipahi/questions.jsonl` (17,664) and `daroga/questions.jsonl` (5,843). Sipahi questions carry **no topic id** (only `subject` + `topic_name_hi`), daroga questions do — but daroga ids collide with sipahi ids (e.g. daroga `physics-1-1` = विद्युत, sipahi `physics-1-1` = मात्रक). So every diagram stores ids per exam (`topics_by_exam`) and a keyword list for keyword matching.
3. Picked topics with high question volume where the concept is spatial/visual (organs, optics, circuits, earth/space, government structure, timelines, geometry, clock/direction/dice). Pure memory lists (awards, days, books) were left out.
4. 'Matched Qs' below = questions in sipahi+daroga+ntpc+sscgd that the README rule attaches the diagram to (topic id, or same subject + ≥2 keywords). It is a guide to value, not an exact count.

Maps of India/states are deliberately **not** used anywhere (boundary depiction is legally sensitive); river/state/border topics were skipped for that reason.

## जीव विज्ञान (Biology) — 20

| id | चित्र | sipahi topics | daroga topics | matched Qs | why a picture |
|---|---|---|---|---|---|
| `bio-heart` | मानव हृदय: चार कक्ष, कपाट और रक्त-प्रवाह | bio-1-1 | bio-1-10, bio-1-11, bio-1-15 | 58 | दायाँ भाग अशुद्ध रक्त, बायाँ भाग शुद्ध रक्त; बाएँ निलय की दीवार सबसे मोटी। |
| `bio-double-circulation` | दोहरा परिसंचरण (Double Circulation) | bio-1-1 | bio-1-11 | 61 | एक चक्कर में रक्त दो बार हृदय से गुजरता है: फेफड़ों वाला और शरीर वाला परिपथ। |
| `bio-blood-groups` | ABO रक्त समूह: प्रतिजन, प्रतिरक्षी और आधान | bio-1-1 | bio-1-22, bio-1-10 | 30 | O सर्वदाता, AB सर्वग्राही; RBC पर प्रतिजन, प्लाज़्मा में प्रतिरक्षी। |
| `bio-blood-components` | रक्त के घटक: प्लाज़्मा, RBC, WBC, प्लेटलेट्स | bio-1-1 | bio-1-10 | 53 | रक्त ≈ 55% प्लाज़्मा + 45% कणिकाएँ; RBC ऑक्सीजन, WBC रक्षा, प्लेटलेट्स थक्का। |
| `bio-eye` | मानव नेत्र की संरचना | bio-1-4, physics-2-4 | bio-1-9, bio-1-35 | 47 | लेंस रेटिना पर वास्तविक और उल्टा प्रतिबिंब बनाता है; दृक् तंत्रिका संकेत मस्तिष्क तक ले जाती है। |
| `bio-ear` | मानव कर्ण (कान) की संरचना | bio-1-4, physics-4-3 | bio-1-35, bio-1-15 | 23 | कर्णपटह → मैलियस → इन्कस → स्टेपीज़ → कॉक्लिया; अर्धवृत्ताकार नलिकाएँ संतुलन बनाती हैं। |
| `bio-digestive` | पाचन तंत्र: अंग, पाचक रस और एंजाइम | bio-1-6 | bio-1-4, bio-1-3 | 141 | मुख से गुदा तक भोजन का मार्ग; हर भाग में कौन-सा पाचक रस/एंजाइम क्या पचाता है। |
| `bio-kidney-nephron` | उत्सर्जन तंत्र और नेफ्रॉन | bio-1-7 | bio-1-26, bio-1-15 | 46 | नेफ्रॉन वृक्क की इकाई है: बोमन संपुट में छनन, नलिकाओं में पुनः अवशोषण, संग्राहक नलिका से मूत्र। |
| `bio-brain` | मानव मस्तिष्क के भाग और उनके कार्य | bio-1-4 | bio-1-17 | 46 | प्रमस्तिष्क सोचने-याद रखने, अनुमस्तिष्क संतुलन, मेडुला अनैच्छिक क्रियाओं का केंद्र। |
| `bio-cell-plant-animal` | पादप कोशिका बनाम जंतु कोशिका | bio-3-1, bio-3-2 | bio-1-5 | 159 | कोशिका भित्ति, हरितलवक और बड़ी रिक्तिका पादप में; तारककाय जंतु कोशिका में। |
| `bio-organelles` | कोशिकांग: उपनाम और कार्य | bio-3-2 | bio-1-5 | 95 | माइटोकॉन्ड्रिया बिजलीघर, लाइसोसोम आत्मघाती थैली, राइबोसोम प्रोटीन की फैक्ट्री। |
| `bio-joints` | संधियों (जोड़ों) के प्रकार और उदाहरण | bio-1-3 | bio-1-21, bio-1-15 | 67 | कंदुक-खल्लिका: कंधा-कूल्हा; कब्ज़ा: कोहनी-घुटना; धुराग्र: गर्दन; अचल: खोपड़ी। |
| `bio-endocrine-glands` | अंतःस्रावी ग्रंथियाँ और उनके हार्मोन | bio-1-5 | bio-1-8, bio-1-27 | 130 | पीयूष मास्टर ग्रंथि; थायरॉइड से थायरॉक्सिन; अग्न्याशय से इंसुलिन; अधिवृक्क से एड्रीनलीन। |
| `bio-respiratory` | श्वसन तंत्र: श्वासनली से कूपिका तक | bio-1-2 | bio-1-24 | 43 | गैसों का आदान-प्रदान फेफड़ों की कूपिकाओं में होता है; डायाफ्राम साँस लेने में मदद करता है। |
| `bio-photosynthesis` | प्रकाश संश्लेषण: क्या अंदर, क्या बाहर | bio-5-1 | bio-1-19, bio-1-1 | 106 | CO₂ + जल + सूर्य-प्रकाश + क्लोरोफिल → ग्लूकोस + O₂; निकलने वाली O₂ जल से आती है। |
| `bio-vitamins` | विटामिन: रासायनिक नाम, कमी से रोग और स्रोत | bio-2-1 | bio-1-3 | 113 | A-रतौंधी, B1-बेरी-बेरी, C-स्कर्वी, D-रिकेट्स, K-रक्त का थक्का न जमना; A, D, E, K वसा में घुलनशील। |
| `bio-five-kingdoms` | व्हिटेकर का पाँच जगत वर्गीकरण और वर्गिकी पदानुक्रम | bio-4-3, bio-4-6 | bio-1-18, bio-1-28 | 34 | मोनेरा, प्रोटिस्टा, कवक, पादप, जंतु (1969); जगत → संघ → वर्ग → गण → कुल → वंश → जाति। |
| `bio-dna` | DNA की द्विकुंडलित संरचना और क्षार-युग्म | bio-4-1 | bio-1-13 | 35 | A हमेशा T से, G हमेशा C से जुड़ता है; RNA में T की जगह U (यूरैसिल)। |
| `bio-mendel-cross` | मेंडल का एकसंकर क्रॉस (3:1) | bio-4-1 | bio-1-13 | 23 | Tt × Tt से F₂ में लक्षण प्रारूप 3 लंबा : 1 बौना, जीन प्रारूप 1 : 2 : 1। |
| `bio-diseases-pathogens` | रोग और उनके रोगाणु: जीवाणु, विषाणु, प्रोटोज़ोआ, कवक | bio-2-3, bio-2-4 | bio-1-2, bio-1-6 | 178 | मलेरिया-प्लाज़्मोडियम (मादा एनोफ़िलीज़), कालाज़ार-लीशमैनिया (बालू मक्खी), डेंगू-विषाणु (एडीज़)। |

## भौतिकी (Physics) — 21

| id | चित्र | sipahi topics | daroga topics | matched Qs | why a picture |
|---|---|---|---|---|---|
| `phy-convex-lens` | उत्तल लेंस: प्रतिबिंब बनना (किरण आरेख) | physics-2-2 | physics-1-2, physics-1-29 | 82 | वस्तु 2F₁ से परे हो तो प्रतिबिंब F₂ और 2F₂ के बीच — वास्तविक, उल्टा, छोटा। |
| `phy-concave-lens` | अवतल लेंस: प्रतिबिंब हमेशा आभासी, सीधा, छोटा | physics-2-2 | physics-1-2, physics-1-29 | 75 | अवतल (अपसारी) लेंस हर स्थिति में आभासी, सीधा और छोटा प्रतिबिंब बनाता है — निकट दृष्टि दोष में उपयोग। |
| `phy-concave-mirror` | अवतल दर्पण: प्रतिबिंब बनना (किरण आरेख) | physics-2-1 | physics-1-2, physics-1-29 | 94 | वस्तु C से परे हो तो प्रतिबिंब F और C के बीच — वास्तविक, उल्टा, छोटा; R = 2f। |
| `phy-convex-mirror` | उत्तल दर्पण: पीछे का दृश्य दिखाने वाला दर्पण | physics-2-1 | physics-1-2, physics-1-29 | 61 | उत्तल दर्पण हमेशा आभासी, सीधा, छोटा प्रतिबिंब बनाता है और बड़ा दृष्टि-क्षेत्र देता है। |
| `phy-refraction-slab` | प्रकाश का अपवर्तन: काँच की पट्टी से | physics-2-2 | physics-1-2, physics-1-29 | 38 | विरल से सघन माध्यम में किरण अभिलंब की ओर मुड़ती है; निर्गत किरण आपतित किरण के समानांतर। |
| `phy-total-internal-reflection` | पूर्ण आंतरिक परावर्तन और क्रांतिक कोण | physics-2-2, physics-2-3 | physics-1-2, physics-1-29 | 45 | सघन से विरल में जाते समय आपतन कोण क्रांतिक कोण से अधिक हो तो प्रकाश पूरा परावर्तित होता है। |
| `phy-prism-dispersion` | प्रिज़्म द्वारा श्वेत प्रकाश का वर्ण-विक्षेपण (VIBGYOR) | physics-2-3 | physics-1-2, physics-1-29 | 59 | बैंगनी सबसे अधिक और लाल सबसे कम मुड़ता है; इंद्रधनुष भी वर्ण-विक्षेपण से बनता है। |
| `phy-eye-defects` | दृष्टि दोष: निकट दृष्टि और दूर दृष्टि तथा उनका सुधार | physics-2-4, bio-1-4 | bio-1-9, physics-1-2 | 49 | निकट दृष्टि: प्रतिबिंब रेटिना के आगे → अवतल लेंस; दूर दृष्टि: रेटिना के पीछे → उत्तल लेंस। |
| `phy-series-parallel` | श्रेणीक्रम और समांतरक्रम परिपथ | physics-3-1 | physics-1-1 | 101 | श्रेणी में R = R₁+R₂+R₃ और धारा समान; समांतर में 1/R = 1/R₁+1/R₂+1/R₃ और विभवांतर समान। |
| `phy-electricity-units` | विद्युत: ओम का नियम, शक्ति और मात्रक | physics-3-1, physics-3-2, physics-3-4 | physics-1-1 | 112 | V = IR; शक्ति P = VI; 1 यूनिट = 1 kWh = 3.6 × 10⁶ J; अमीटर श्रेणी में, वोल्टमीटर समांतर में। |
| `phy-magnetic-field-lines` | छड़ चुंबक की चुंबकीय क्षेत्र रेखाएँ | physics-3-3 | physics-1-13 | 21 | क्षेत्र रेखाएँ बाहर N से S की ओर, आपस में कभी नहीं काटतीं; ध्रुवों पर घनी = क्षेत्र प्रबल। |
| `phy-levers` | उत्तोलक (लीवर) के तीन वर्ग और उदाहरण | physics-1-4 | physics-1-42, physics-1-6 | 13 | प्रथम: आलंब बीच में (कैंची); द्वितीय: भार बीच में (सरौता); तृतीय: प्रयास बीच में (चिमटा)। |
| `phy-newton-laws` | न्यूटन के गति के तीन नियम — उदाहरण सहित | physics-1-2 | physics-1-10, physics-1-23, physics-1-33, physics-1-5 | 87 | पहला नियम जड़त्व, दूसरा F = ma (संवेग परिवर्तन की दर), तीसरा क्रिया-प्रतिक्रिया। |
| `phy-si-units` | SI मूल मात्रक और प्रमुख व्युत्पन्न मात्रक | physics-1-1 | physics-1-3, physics-1-20, physics-1-43 | 145 | 7 मूल मात्रक: मीटर, किलोग्राम, सेकंड, एम्पियर, केल्विन, मोल, कैंडेला। |
| `phy-waves-sound` | तरंगें और ध्वनि: अनुप्रस्थ, अनुदैर्ध्य और आवृत्ति-परास | physics-4-3, physics-4-4 | physics-1-9, physics-1-24, physics-1-35 | 110 | ध्वनि अनुदैर्ध्य तरंग है, निर्वात में नहीं चलती; श्रव्य परास 20 Hz–20 kHz। |
| `phy-em-spectrum` | विद्युत-चुंबकीय स्पेक्ट्रम: रेडियो से गामा तक | physics-5-4, physics-2-3 | physics-1-32, physics-1-2 | 48 | रेडियो → सूक्ष्म → अवरक्त → दृश्य → पराबैंगनी → X → गामा: तरंगदैर्ध्य घटता, आवृत्ति-ऊर्जा बढ़ती। |
| `phy-temperature-scales` | ताप के पैमाने: सेल्सियस, फ़ारेनहाइट, केल्विन | physics-4-2 | physics-1-8 | 32 | C/5 = (F − 32)/9 = (K − 273)/5; −40° पर सेल्सियस और फ़ारेनहाइट बराबर। |
| `phy-heat-transfer` | ऊष्मा का स्थानांतरण: चालन, संवहन, विकिरण | physics-4-1 | physics-1-8 | 42 | ठोस में चालन, द्रव-गैस में संवहन, विकिरण को माध्यम नहीं चाहिए (सूर्य की ऊष्मा)। |
| `phy-archimedes-floatation` | आर्किमिडीज़ का सिद्धांत और प्लवन | physics-1-6 | physics-1-19, physics-1-17, physics-1-25 | 28 | उत्प्लावन बल = विस्थापित द्रव का भार; वस्तु का घनत्व द्रव से कम हो तो तैरती है। |
| `phy-radioactivity` | रेडियोधर्मिता: α, β, γ किरणें — भेदन क्षमता और आवेश | physics-5-3 | physics-1-7, physics-1-26 | 50 | α कागज़ से रुकती, β एल्युमिनियम से, γ मोटे सीसे से घटती; γ पर कोई आवेश नहीं। |
| `phy-solar-system` | सौरमंडल: ग्रहों का क्रम और मुख्य तथ्य | physics-5-1, geography-3-2 | physics-1-4, geo-phy-2, geo-phy-5, gs-1-2 | 94 | बुध, शुक्र, पृथ्वी, मंगल, बृहस्पति, शनि, अरुण, वरुण — आकार पैमाने पर नहीं। |

## रसायन (Chemistry) — 10

| id | चित्र | sipahi topics | daroga topics | matched Qs | why a picture |
|---|---|---|---|---|---|
| `chem-states-of-matter` | पदार्थ की अवस्थाएँ और अवस्था-परिवर्तन | chemistry-1-1 | physics-1-14, chemistry-1-21 | 76 | ठोस ⇄ द्रव (गलन/हिमीकरण), द्रव ⇄ गैस (वाष्पन/संघनन), ठोस → गैस (ऊर्ध्वपातन: कपूर, नैफ़्थलीन)। |
| `chem-ph-scale` | pH पैमाना: अम्ल, उदासीन और क्षार (उदाहरण सहित) | chemistry-2-1 | chemistry-1-26, chemistry-1-1 | 136 | pH 7 से कम अम्लीय, 7 उदासीन (शुद्ध जल), 7 से अधिक क्षारीय; रक्त ≈ 7.4। |
| `chem-periodic-table-20` | आवर्त सारणी: पहले 20 तत्व | chemistry-1-3 | chemistry-1-5, chemistry-1-12 | 56 | परमाणु क्रमांक 1 (H) से 20 (Ca) तक; समूह 1 क्षार धातु, 17 हैलोजन, 18 उत्कृष्ट गैसें। |
| `chem-atom-structure` | परमाणु की संरचना: नाभिक और कोश (बोर मॉडल) | chemistry-1-2 | chemistry-1-2, physics-1-16, physics-1-41 | 155 | नाभिक में प्रोटॉन + न्यूट्रॉन, बाहर कोशों (K, L, M) में इलेक्ट्रॉन; कोश में अधिकतम 2n² इलेक्ट्रॉन। |
| `chem-carbon-allotropes` | कार्बन के अपरूप: हीरा, ग्रेफ़ाइट, फ़ुलेरीन | chemistry-3-1, chemistry-3-3 | chemistry-1-19 | 37 | हीरा: हर C चार से जुड़ा, सबसे कठोर, विद्युत कुचालक; ग्रेफ़ाइट: परतें, सुचालक, स्नेहक; फ़ुलेरीन C₆₀ फ़ुटबॉल जैसा। |
| `chem-hydrocarbons` | हाइड्रोकार्बन: ऐल्केन, ऐल्कीन, ऐल्काइन | chemistry-3-1, chemistry-3-4 | chemistry-1-7, chemistry-1-16 | 78 | ऐल्केन CₙH₂ₙ₊₂ (एकल बंध), ऐल्कीन CₙH₂ₙ (द्वि-बंध), ऐल्काइन CₙH₂ₙ₋₂ (त्रि-बंध)। |
| `chem-reactivity-series` | धातुओं की सक्रियता श्रेणी | chemistry-4-1, chemistry-5-2 | chemistry-1-3, chemistry-1-6 | 85 | K > Na > Ca > Mg > Al > Zn > Fe > Pb > [H] > Cu > Hg > Ag > Au; ऊपर वाली धातु नीचे वाली को लवण से हटाती है। |
| `chem-common-names-formulae` | सामान्य नाम और रासायनिक सूत्र | chemistry-2-3, chemistry-2-2 | chemistry-1-15, chemistry-1-4, chemistry-1-24 | 72 | बेकिंग सोडा NaHCO₃, धावन सोडा Na₂CO₃·10H₂O, विरंजक चूर्ण CaOCl₂, प्लास्टर ऑफ़ पेरिस CaSO₄·½H₂O। |
| `chem-alloys` | प्रमुख मिश्रधातुएँ और उनके घटक | chemistry-4-3 | chemistry-1-23 | 30 | पीतल = ताँबा + जस्ता; काँसा = ताँबा + टिन; स्टेनलेस स्टील = लोहा + क्रोमियम + निकेल + कार्बन। |
| `chem-separation-methods` | मिश्रणों के पृथक्करण की विधियाँ | chemistry-1-5, chemistry-1-6 | chemistry-1-20 | 40 | आसवन, प्रभाजी आसवन, क्रोमैटोग्राफ़ी, ऊर्ध्वपातन, अपकेंद्रण, क्रिस्टलीकरण — किससे क्या अलग होता है। |

## भूगोल (Geography) — 11

| id | चित्र | sipahi topics | daroga topics | matched Qs | why a picture |
|---|---|---|---|---|---|
| `geo-earth-interior` | पृथ्वी की आंतरिक संरचना: परतें और असंबद्धताएँ | geography-1-6, geography-3-6 | geo-phy-12, geo-phy-15 | 12 | भूपर्पटी → मेंटल (2900 किमी तक) → बाह्य क्रोड (तरल) → आंतरिक क्रोड (ठोस); केंद्र ≈ 6371 किमी। |
| `geo-atmosphere-layers` | वायुमंडल की परतें | geography-3-3 | geo-phy-3 | 40 | क्षोभमंडल (मौसम) → समतापमंडल (ओज़ोन, जेट विमान) → मध्यमंडल (उल्का जलते) → तापमंडल/आयनमंडल → बहिर्मंडल। |
| `geo-latitude-longitude` | अक्षांश और देशांतर: प्रमुख रेखाएँ | geography-3-2 | geo-phy-1, geo-india-13, geo-world-6 | 52 | विषुवत 0°, कर्क 23½°N, मकर 23½°S, आर्कटिक 66½°N; प्रधान याम्योत्तर 0° (ग्रीनविच)। |
| `geo-time-longitude` | देशांतर और समय की गणना | geography-3-2 | geo-phy-1 | 24 | 360° = 24 घंटे, 15° = 1 घंटा, 1° = 4 मिनट; पूर्व में समय आगे; IST = GMT + 5:30। |
| `geo-seasons-revolution` | पृथ्वी की परिक्रमा और ऋतुएँ: अयनांत और विषुव | geography-3-2 | geo-phy-2, geo-phy-12 | 31 | 21 जून: सूर्य कर्क रेखा पर लंबवत (उ. गोलार्ध में सबसे लंबा दिन); 22 दिसंबर: मकर रेखा पर; 21 मार्च व 23 सितंबर: विषुव। |
| `geo-eclipses` | सूर्य ग्रहण और चंद्र ग्रहण | geography-3-2, physics-2-5 | geo-phy-2, physics-1-4 | 35 | सूर्य ग्रहण: सूर्य-चंद्रमा-पृथ्वी (अमावस्या); चंद्र ग्रहण: सूर्य-पृथ्वी-चंद्रमा (पूर्णिमा)। |
| `geo-tides` | ज्वार-भाटा: दीर्घ ज्वार और लघु ज्वार | geography-3-2, geography-3-4 | geo-phy-11, geo-phy-13 | 12 | सूर्य-चंद्रमा-पृथ्वी एक रेखा में (अमावस्या/पूर्णिमा) → दीर्घ ज्वार; समकोण पर (अष्टमी) → लघु ज्वार। |
| `geo-water-cycle` | जल चक्र | geography-1-5, general_science-1-4 | geo-phy-10, geo-phy-18 | 6 | वाष्पन, वाष्पोत्सर्जन, संघनन (बादल), वर्षण, अपवाह और अंतःस्यंदन — जल लगातार घूमता रहता है। |
| `geo-pressure-belts-winds` | वायुदाब पेटियाँ और स्थायी पवनें | geography-3-3 | geo-phy-3, geo-phy-6, geo-world-21 | 27 | विषुवतीय निम्न, 30° उपोष्ण उच्च, 60° उपध्रुवीय निम्न, ध्रुवीय उच्च; व्यापारिक, पछुआ, ध्रुवीय पवनें। |
| `geo-rock-cycle` | शैल चक्र: आग्नेय, अवसादी, कायांतरित चट्टानें | geography-1-6 | geo-phy-4 | 35 | मैग्मा ठंडा → आग्नेय; अपरदन-निक्षेपण → अवसादी; ताप-दाब → कायांतरित (चूना पत्थर → संगमरमर)। |
| `geo-earthquake-waves` | भूकंप: उद्गम केंद्र, अधिकेंद्र और भूकंपीय तरंगें | geography-1-6 | geo-phy-7, geo-phy-15 | 11 | उद्गम केंद्र भीतर, अधिकेंद्र ठीक ऊपर सतह पर; P सबसे तेज़, S केवल ठोस में, L (सतही) सबसे विनाशकारी। |

## राजव्यवस्था (Polity) — 11

| id | चित्र | sipahi topics | daroga topics | matched Qs | why a picture |
|---|---|---|---|---|---|
| `pol-three-organs` | सरकार के तीन अंग: विधायिका, कार्यपालिका, न्यायपालिका | polity-1-2, polity-3-1, polity-3-3, polity-4-1 | polity-union-1, polity-union-2, polity-union-3 | 128 | विधायिका कानून बनाती, कार्यपालिका लागू करती, न्यायपालिका व्याख्या करती — शक्तियों का पृथक्करण। |
| `pol-parliament-structure` | भारतीय संसद की संरचना: लोकसभा और राज्यसभा | polity-3-3 | polity-union-2, polity-union-8 | 348 | संसद = राष्ट्रपति + लोकसभा + राज्यसभा; लोकसभा 543 निर्वाचित, राज्यसभा 245 (233 + 12 मनोनीत)। |
| `pol-schedules` | संविधान की 12 अनुसूचियाँ | polity-1-4 | polity-const-3, polity-const-12 | 144 | मूल संविधान में 8 अनुसूचियाँ थीं, अब 12; 7वीं में संघ-राज्य-समवर्ती सूचियाँ, 8वीं में 22 भाषाएँ। |
| `pol-constitution-parts` | संविधान के प्रमुख भाग और अनुच्छेद | polity-1-4 | polity-const-12, polity-const-13 | 140 | भाग III मौलिक अधिकार (12–35), भाग IV नीति-निदेशक तत्व (36–51), भाग IVA मौलिक कर्तव्य (51A)। |
| `pol-fundamental-rights` | छह मौलिक अधिकार और उनके अनुच्छेद | polity-2-1, polity-2-2, polity-2-3, polity-2-4 | polity-const-1 | 173 | समता 14–18, स्वतंत्रता 19–22, शोषण के विरुद्ध 23–24, धर्म 25–28, संस्कृति-शिक्षा 29–30, संवैधानिक उपचार 32। |
| `pol-seventh-schedule-lists` | सातवीं अनुसूची: संघ, राज्य और समवर्ती सूची | polity-3-5 | polity-const-5, polity-const-16 | 96 | रक्षा-रेल-विदेश संघ सूची में; पुलिस-लोक व्यवस्था-कृषि राज्य सूची में; शिक्षा-वन समवर्ती में (42वाँ संशोधन)। |
| `pol-emergency-provisions` | आपातकालीन उपबंध: अनुच्छेद 352, 356, 360 | polity-2-4, polity-1-4 | polity-const-2 | 143 | 352 राष्ट्रीय आपातकाल (3 बार), 356 राष्ट्रपति शासन, 360 वित्तीय आपातकाल (कभी नहीं लगा)। |
| `pol-panchayati-raj` | पंचायती राज: त्रिस्तरीय व्यवस्था | polity-3-6 | polity-state-1, polity-state-7 | 133 | ग्राम पंचायत (गाँव) → पंचायत समिति (प्रखंड) → ज़िला परिषद (ज़िला); 73वाँ संशोधन 1992, लागू 24 अप्रैल 1993। |
| `pol-judiciary-writs` | न्यायपालिका का ढाँचा और पाँच रिटें | polity-4-1, polity-4-2, polity-4-3 | polity-union-3 | 251 | सर्वोच्च न्यायालय → उच्च न्यायालय → ज़िला न्यायालय; रिट: बंदी प्रत्यक्षीकरण, परमादेश, प्रतिषेध, उत्प्रेषण, अधिकार-पृच्छा। |
| `pol-president-election` | राष्ट्रपति और उपराष्ट्रपति का निर्वाचन | polity-3-1 | polity-union-1 | 197 | राष्ट्रपति: संसद के दोनों सदनों + राज्य विधानसभाओं (दिल्ली, पुडुचेरी सहित) के निर्वाचित सदस्य; मनोनीत सदस्य नहीं। |
| `pol-amendment-procedure` | संविधान संशोधन की प्रक्रिया (अनुच्छेद 368) | polity-1-5 | polity-const-4 | 200 | तीन तरीके: साधारण बहुमत, विशेष बहुमत, और विशेष बहुमत + आधे राज्यों का अनुसमर्थन। |

## इतिहास (History) — 7

| id | चित्र | sipahi topics | daroga topics | matched Qs | why a picture |
|---|---|---|---|---|---|
| `his-magadha-dynasties` | मगध के राजवंश: हर्यक से पाल तक (समयरेखा) | history-1-3, history-1-4, history-1-5, bihar_gk-1-2, bihar_gk-1-3 | history-anc-7, history-anc-8, history-anc-1, history-anc-4, history-anc-5 | 214 | हर्यक → शिशुनाग → नंद → मौर्य → शुंग → कण्व → गुप्त → पाल; राजधानी राजगृह, फिर पाटलिपुत्र। |
| `his-freedom-struggle-1857-1919` | स्वतंत्रता संग्राम समयरेखा: 1857 से 1919 | history-3-3, history-3-6, history-4-1 | history-mod-1, history-mod-4, history-mod-13 | 238 | 1857 विद्रोह, 1885 कांग्रेस, 1905 बंग-भंग, 1906 मुस्लिम लीग, 1917 चंपारण, 1919 जलियाँवाला बाग। |
| `his-freedom-struggle-1920-1947` | स्वतंत्रता संग्राम समयरेखा: 1920 से 1947 | history-4-2, history-4-3, history-4-4 | history-mod-1, history-mod-2, history-mod-11, history-mod-20 | 264 | असहयोग 1920, दांडी 1930, गांधी-इरविन 1931, भारत छोड़ो 1942, कैबिनेट मिशन 1946, स्वतंत्रता 15 अगस्त 1947। |
| `his-gandhi-movements` | गांधीजी के प्रमुख आंदोलन | history-4-2, bihar_gk-1-5 | history-mod-2 | 179 | चंपारण 1917 → खेड़ा 1918 → असहयोग 1920 → सविनय अवज्ञा 1930 → व्यक्तिगत सत्याग्रह 1940 → भारत छोड़ो 1942। |
| `his-buddha-life-councils` | बुद्ध के जीवन की घटनाएँ और बौद्ध संगीतियाँ | history-1-3, bihar_gk-1-2 | history-anc-2 | 136 | जन्म लुंबिनी, ज्ञान बोधगया, पहला उपदेश सारनाथ, महापरिनिर्वाण कुशीनगर; पहली संगीति राजगृह, दूसरी वैशाली। |
| `his-delhi-sultanate-mughals` | दिल्ली सल्तनत के वंश और मुगल शासक (क्रम) | history-2-1, history-2-3, history-2-4 | history-med-1, history-med-2, history-med-14, history-med-17 | 222 | गुलाम → खिलजी → तुगलक → सैयद → लोदी (1206–1526); बाबर → हुमायूँ → अकबर → जहाँगीर → शाहजहाँ → औरंगज़ेब। |
| `his-indus-sites` | सिंधु घाटी सभ्यता के प्रमुख स्थल | history-1-1 | history-anc-3 | 80 | हड़प्पा (रावी, 1921), मोहनजोदड़ो (सिंधु, विशाल स्नानागार), लोथल (गोदीवाड़ा), कालीबंगा (जुते खेत), धोलावीरा (जल प्रबंधन)। |

## अर्थव्यवस्था (Economy) — 3

| id | चित्र | sipahi topics | daroga topics | matched Qs | why a picture |
|---|---|---|---|---|---|
| `eco-sectors-economy` | अर्थव्यवस्था के क्षेत्रक: प्राथमिक, द्वितीयक, तृतीयक | economy-2-3 | economy-1-8 | 18 | प्राथमिक: प्रकृति से सीधे (कृषि, खनन); द्वितीयक: विनिर्माण; तृतीयक: सेवाएँ (बैंक, परिवहन)। |
| `eco-demand-supply` | माँग और पूर्ति वक्र: संतुलन कीमत | economy-2-5 | economy-1-14, economy-1-35, economy-1-21 | 59 | माँग वक्र नीचे ढलता (कीमत ↑ माँग ↓), पूर्ति वक्र ऊपर उठता; दोनों के कटान पर संतुलन कीमत। |
| `eco-rbi-monetary-tools` | RBI की मौद्रिक नीति के उपकरण: रेपो, रिवर्स रेपो, CRR, SLR | economy-3-1, economy-3-3 | economy-1-18, economy-1-1, economy-1-17 | 90 | रेपो: RBI बैंकों को उधार देता; CRR: बैंक की नकदी RBI के पास; SLR: बैंक अपने पास तरल संपत्ति रखते। |

## पर्यावरण (Environment) — 3

| id | चित्र | sipahi topics | daroga topics | matched Qs | why a picture |
|---|---|---|---|---|---|
| `env-food-chain-pyramid` | खाद्य शृंखला, पोषी स्तर और 10% ऊर्जा नियम | general_science-1-1 | geo-env-1 | 57 | उत्पादक → प्राथमिक → द्वितीयक → तृतीयक उपभोक्ता; हर स्तर पर केवल ≈10% ऊर्जा आगे जाती है (लिंडमैन)। |
| `env-greenhouse-ozone` | ग्रीनहाउस प्रभाव और ओज़ोन परत क्षरण | general_science-1-2 | geo-env-4, geo-env-6, gs-1-11, geo-env-8 | 58 | CO₂, मीथेन आदि लौटती अवरक्त ऊष्मा रोकते हैं; CFC समतापमंडल की ओज़ोन परत को पतला करते हैं। |
| `env-carbon-nitrogen-cycle` | कार्बन चक्र और नाइट्रोजन चक्र | general_science-1-1, general_science-1-4 | geo-env-1 | 19 | प्रकाश संश्लेषण CO₂ सोखता, श्वसन-दहन लौटाता; दलहनी पौधों की जड़ों में राइज़ोबियम नाइट्रोजन स्थिर करता। |

## सामान्य ज्ञान (GK) — 1

| id | चित्र | sipahi topics | daroga topics | matched Qs | why a picture |
|---|---|---|---|---|---|
| `gk-computer-basics` | कंप्यूटर के भाग और मेमोरी | misc-4-5 | misc-computer-2, misc-computer-6, misc-computer-7 | 46 | इनपुट → CPU (ALU + CU + मेमोरी) → आउटपुट; RAM अस्थायी, ROM स्थायी; 1 बाइट = 8 बिट। |

## गणित (Maths) — 12

| id | चित्र | sipahi topics | daroga topics | matched Qs | why a picture |
|---|---|---|---|---|---|
| `math-triangle-types` | त्रिभुज के प्रकार और मुख्य सूत्र | maths-5-1, maths-5-4 | maths-1-6, maths-1-2 | 64 | भुजाओं से: समबाहु, समद्विबाहु, विषमबाहु; कोणों से: न्यूनकोण, समकोण, अधिककोण; कोणों का योग 180°। |
| `math-pythagoras` | पाइथागोरस प्रमेय: कर्ण² = लंब² + आधार² | maths-5-4, maths-5-1 | maths-1-6, maths-1-2 | 36 | समकोण त्रिभुज में 3² + 4² = 5²; प्रमुख त्रिक: (3,4,5), (5,12,13), (8,15,17), (7,24,25)। |
| `math-circle-parts` | वृत्त के भाग और सूत्र | maths-5-2, maths-5-4 | maths-1-2, maths-1-6 | 80 | केंद्र, त्रिज्या, व्यास (= 2r), जीवा, चाप, त्रिज्यखंड, वृत्तखंड, स्पर्शरेखा; परिधि 2πr, क्षेत्रफल πr²। |
| `math-area-perimeter-2d` | क्षेत्रफल और परिमाप: वर्ग, आयत, समांतर चतुर्भुज, समचतुर्भुज, समलंब | maths-5-1 | maths-1-2, maths-1-31 | 63 | वर्ग a², आयत l×b, समांतर चतुर्भुज आधार×ऊँचाई, समचतुर्भुज ½d₁d₂, समलंब ½(a+b)h। |
| `math-3d-solids` | घन, घनाभ, बेलन, शंकु, गोला: आयतन और पृष्ठीय क्षेत्रफल | maths-5-3 | maths-1-2 | 51 | बेलन πr²h, शंकु ⅓πr²h, गोला 4⁄3πr³, अर्धगोला 2⁄3πr³; गोले का पृष्ठ 4πr²। |
| `math-number-system` | संख्या पद्धति: वास्तविक संख्याओं का वर्गीकरण | maths-1-4, maths-1-2 | maths-1-1, maths-1-12 | 46 | प्राकृत ⊂ पूर्ण ⊂ पूर्णांक ⊂ परिमेय; परिमेय + अपरिमेय = वास्तविक; 0 पूर्ण संख्या है, प्राकृत नहीं। |
| `math-fraction-percent` | भिन्न ↔ प्रतिशत तालिका (पट्टियों के साथ) | maths-3-1, maths-1-4 | maths-1-9, maths-1-12 | 36 | 1/2 = 50%, 1/3 = 33⅓%, 1/4 = 25%, 1/5 = 20%, 1/6 = 16⅔%, 1/8 = 12.5% — प्रतिशत के प्रश्न तेज़ी से हल करें। |
| `math-profit-loss-discount` | लाभ-हानि और छूट: क्रय मूल्य, विक्रय मूल्य, अंकित मूल्य | maths-3-2, maths-3-3, maths-3-4 | maths-1-3 | 105 | लाभ% हमेशा क्रय मूल्य पर, छूट% हमेशा अंकित मूल्य पर; SP = CP × (100 + लाभ%)/100। |
| `math-trig-ratios-values` | त्रिकोणमितीय अनुपात और मानक कोणों के मान | maths-5-5 | maths-1-5 | 63 | sin = लंब/कर्ण, cos = आधार/कर्ण, tan = लंब/आधार; sin 30° = ½, cos 60° = ½, tan 45° = 1। |
| `math-angles-parallel-lines` | कोणों के प्रकार और समांतर रेखाएँ-तिर्यक रेखा | maths-5-4 | maths-1-6 | 17 | संगत कोण बराबर, एकांतर कोण बराबर, एक ही ओर के अंतः कोणों का योग 180°; शीर्षाभिमुख कोण बराबर। |
| `math-speed-distance-time` | चाल, दूरी, समय — रेलगाड़ी और नाव के सूत्र | maths-4-6 | maths-1-13 | 70 | दूरी = चाल × समय; km/h × 5/18 = m/s; धारा के अनुकूल u + v, प्रतिकूल u − v। |
| `math-simple-compound-interest` | साधारण ब्याज बनाम चक्रवृद्धि ब्याज | maths-3-5, maths-3-6 | maths-1-8, maths-1-17 | 93 | SI = PRT/100 हर वर्ष समान; CI में ब्याज पर भी ब्याज; 2 वर्ष का अंतर = P(R/100)²। |

## तर्कशक्ति (Reasoning) — 7

| id | चित्र | sipahi topics | daroga topics | matched Qs | why a picture |
|---|---|---|---|---|---|
| `rea-clock-angles` | घड़ी: सुइयों के बीच कोण और दर्पण प्रतिबिंब | — | reasoning-1-23, reasoning-1-30, reasoning-1-31, reasoning-1-32 | 9 | कोण θ = |30H − 5.5M|; मिनट सुई 6°/मिनट, घंटा सुई 0.5°/मिनट; दर्पण समय = 11:60 − दिया समय। |
| `rea-direction-compass` | दिशा ज्ञान: 8 दिशाएँ, मुड़ना और छाया | — | reasoning-1-9, reasoning-1-33, reasoning-1-31 | 27 | दाएँ मुड़ना = घड़ी की दिशा में 90°; सुबह छाया पश्चिम में, शाम को पूर्व में; ईशान, आग्नेय, नैऋत्य, वायव्य। |
| `rea-venn-diagrams` | वेन आरेख: संबंधों के 6 सामान्य प्रकार | — | reasoning-1-34, reasoning-1-5 | 11 | एक के अंदर दूसरा, सभी अलग, दो अलग पर एक बड़े में, आंशिक प्रतिच्छेद — उदाहरण सहित पहचानें। |
| `rea-dice-cube` | पासा और घन: विपरीत फलक और रंगे घन की गिनती | — | reasoning-1-10, reasoning-1-17 | 8 | मानक पासे में विपरीत फलकों का योग 7; n×n×n रंगे घन में 3 फलक रंगे = 8, 2 फलक = 12(n−2), 1 फलक = 6(n−2)², कोई नहीं = (n−2)³। |
| `rea-blood-relations` | रक्त संबंध: पारिवारिक वृक्ष के चिह्न और रिश्तों के नाम | — | reasoning-1-4 | 34 | + पुरुष, − महिला, = पति-पत्नी, खड़ी रेखा पीढ़ी; पिता का भाई चाचा, माँ का भाई मामा, पिता की बहन बुआ। |
| `rea-calendar-odd-days` | कैलेंडर: विषम दिन और लीप वर्ष के नियम | — | reasoning-1-8 | 9 | सामान्य वर्ष = 1 विषम दिन, लीप वर्ष = 2; 100 वर्ष = 5, 200 = 3, 300 = 1, 400 = 0 विषम दिन। |
| `rea-mirror-water-image` | दर्पण प्रतिबिंब और जल प्रतिबिंब | — | reasoning-1-23, reasoning-1-18 | 4 | दर्पण प्रतिबिंब में बायाँ-दायाँ उलटता है, जल प्रतिबिंब में ऊपर-नीचे; A H I M O T U V W X Y दर्पण में नहीं बदलते। |

## Skipped (and why)

- India / Bihar physical maps, rivers, borders, national parks, monsoon map — **no maps** policy (boundary depiction).
- Current-affairs topics (office-holders, schemes, rates, budgets) — facts change; an image would go stale. RBI diagram shows tools only, no current rates.
- 7th-schedule *current* entry counts — sources disagree after 101st Amendment renumbering; only the original 97/66/47 counts are shown, labelled as original.
- Hindi/English grammar topics — text explanations work better than pictures.
- No Wikimedia or other third-party image was used; everything is original SVG, so no licence questions arise.
