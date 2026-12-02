"""Static GK, Bihar GK, Geography, History and Computer Essential Kits."""
from build_common import Deck, ALL

UN = 'United Nations — International Days list: https://www.un.org/en/observances/list-days-weeks'
BRIT_FLAG = 'Encyclopaedia Britannica, "flag of India" — https://www.britannica.com/topic/flag-of-India'
BRIT_JGM = 'Encyclopaedia Britannica, "Jana-Gana-Mana" — https://www.britannica.com/topic/Jana-Gana-Mana'
BRIT_KOSI = 'Encyclopaedia Britannica, "Kosi River" — https://www.britannica.com/place/Kosi-River'
BRIT_SON = 'Encyclopaedia Britannica, "Son River" — https://www.britannica.com/place/Son-River'
BRIT_DS = 'Encyclopaedia Britannica, "Delhi sultanate" — https://www.britannica.com/place/Delhi-sultanate'
BRIT_MAU = 'Encyclopaedia Britannica, "Mauryan Empire" — https://www.britannica.com/place/Mauryan-Empire'
BRIT_GUP = 'Encyclopaedia Britannica, "Gupta dynasty" — https://www.britannica.com/topic/Gupta-dynasty'
BIH1 = 'बिहार सरकार (आधिकारिक वेबसाइट), State Profile — https://betastate.bihar.gov.in/statebiharprofile'
BIH2 = 'बिहार सरकार, योजना एवं विकास विभाग, State Profile — https://betastate.bihar.gov.in/planning/stateprofile'
BIH3 = 'बिहार सरकार, Districts of Bihar — https://betastate.bihar.gov.in/districtofbihar.aspx'
COI = 'भारत का संविधान (1 मई 2024 तक अद्यतन) — https://cdnbbsr.s3waas.gov.in/s380537a945c7aaa788ccfcdf1b99b5d8f/uploads/2024/07/20240716890312078.pdf'
N = lambda k: f'NIOS माध्यमिक सामाजिक विज्ञान (213), पाठ {k} — https://digital.nios.ac.in/content/213en/Lesson-{k:02d}.pdf'
WN = 'WordNet 3.0, Princeton University — https://wordnet.princeton.edu/'
NIST = 'NIST, Prefixes for binary multiples — https://physics.nist.gov/cuu/Units/binary.html'
MS = 'Microsoft Support, Keyboard shortcuts in Windows — https://support.microsoft.com/en-us/windows/keyboard-shortcuts-in-windows-dcc61a57-8ff0-cffe-9796-cb9706c75eec'
T = '2026-11-29'


def build():
    decks = []
    # ---------------- Static GK
    d = Deck('gk-international-days', 'gk', 'महत्वपूर्ण अंतरराष्ट्रीय दिवस (UN सूची से)', 'Important international days (UN list)', 'beginner', ALL,
             'दिवस वाले ~270 PYQ; 8 मार्च, 5 जून, 7 अप्रैल, 21 जून, 1 दिसंबर सबसे ज़्यादा।', 4, 'table', UN,
             note_hi='केवल संयुक्त राष्ट्र की आधिकारिक सूची के दिवस रखे गए। भारतीय राष्ट्रीय दिवस (शिक्षक दिवस, हिंदी दिवस आदि) का आधिकारिक स्रोत आज नहीं खुल सका, इसलिए वे इस डेक में नहीं हैं।')
    for day, hi, en, ev in [('8 मार्च', 'अंतरराष्ट्रीय महिला दिवस', "International Women's Day", "International Women's Day 08 Mar"),
                            ('7 अप्रैल', 'विश्व स्वास्थ्य दिवस', 'World Health Day', 'World Health Day [WHO] ( WHA/A.2/Res.35 ) 07 Apr'),
                            ('5 जून', 'विश्व पर्यावरण दिवस', 'World Environment Day', 'World Environment Day ( A/RES/2994 (XXVII) ) 05 Jun'),
                            ('21 जून', 'अंतरराष्ट्रीय योग दिवस', 'International Day of Yoga', 'International Day of Yoga ( A/RES/69/131 ) 21 Jun'),
                            ('1 दिसंबर', 'विश्व एड्स दिवस', 'World AIDS Day', 'World AIDS Day 01 Dec'),
                            ('10 दिसंबर', 'मानवाधिकार दिवस', 'Human Rights Day', 'Human Rights Day ( A/RES/423 (V) ) 10 Dec'),
                            ('11 जुलाई', 'विश्व जनसंख्या दिवस', 'World Population Day', 'World Population Day ( A/RES/45/216 ) 11 Jul'),
                            ('16 अक्टूबर', 'विश्व खाद्य दिवस', 'World Food Day', 'World Food Day [FAO] ( A/RES/35/70 ) 16 Oct'),
                            ('8 सितंबर', 'अंतरराष्ट्रीय साक्षरता दिवस', 'International Literacy Day', 'International Literacy Day [UNESCO] ( 14 C/Resolution 1.441 ) 08 Sep'),
                            ('22 अप्रैल', 'अंतरराष्ट्रीय मातृ पृथ्वी दिवस (पृथ्वी दिवस)', 'International Mother Earth Day', 'International Mother Earth Day ( A/RES/63/278 ) 22 Apr'),
                            ('22 मार्च', 'विश्व जल दिवस', 'World Water Day', 'World Water Day ( A/RES/47/193 ) 22 Mar'),
                            ('21 फ़रवरी', 'अंतरराष्ट्रीय मातृभाषा दिवस', 'International Mother Language Day', 'International Mother Language Day ( A/RES/56/262 ) 21 Feb'),
                            ('16 सितंबर', 'ओज़ोन परत संरक्षण दिवस', 'International Day for the Preservation of the Ozone Layer', 'Preservation of the Ozone Layer ( A/RES/49/114 ) 16 Sep'),
                            ('3 मार्च', 'विश्व वन्यजीव दिवस', 'World Wildlife Day', 'World Wildlife Day ( A/RES/68/205 ) 03 Mar'),
                            ('24 मार्च', 'विश्व क्षयरोग (टीबी) दिवस', 'World Tuberculosis Day', 'World Tuberculosis Day [WHO] 24 Mar'),
                            ('22 मई', 'अंतरराष्ट्रीय जैव विविधता दिवस', 'International Day for Biological Diversity', 'Biological Diversity ( A/RES/55/201 ) 22 May'),
                            ('12 अगस्त', 'अंतरराष्ट्रीय युवा दिवस', 'International Youth Day', 'International Youth Day ( A/RES/54/120 ) 12 Aug'),
                            ('14 जून', 'विश्व रक्तदाता दिवस', 'World Blood Donor Day', 'World Blood Donor Day [WHO] ( WHA Resolution 58.13 ) 14 Jun'),
                            ('3 मई', 'विश्व प्रेस स्वतंत्रता दिवस', 'World Press Freedom Day', 'World Press Freedom Day ( UNESCO 26 C/Resolution 4.3 ) 03 May'),
                            ('1 अक्टूबर', 'अंतरराष्ट्रीय वृद्धजन दिवस', 'International Day of Older Persons', 'International Day of Older Persons ( A/RES/45/106 ) 01 Oct'),
                            ('27 सितंबर', 'विश्व पर्यटन दिवस', 'World Tourism Day', 'World Tourism Day [UN Tourism] 27 Sep'),
                            ('9 दिसंबर', 'अंतरराष्ट्रीय भ्रष्टाचार-विरोधी दिवस', 'International Anti-Corruption Day', 'International Anti-Corruption Day ( A/RES/58/4 ) 09 Dec')]:
        d.card(f'{hi} कब मनाया जाता है?', day, f'When is {en}?', day, tags=['दिवस'], evidence=ev, changeable=True)
    decks.append(d)

    d = Deck('gk-national-symbols', 'gk', 'राष्ट्रीय प्रतीक (राष्ट्रगान, ध्वज, गीत)', 'National symbols (anthem, flag, song)', 'beginner', ALL,
             'राष्ट्रीय प्रतीक वाले PYQ (राष्ट्रीय चिह्न 21, पंचांग 14, ध्वज 9, गीत 8)। आधिकारिक "Know India" पोर्टल आज नहीं खुला; पशु/पक्षी/पुष्प आदि अगली जाँच के बाद जुड़ेंगे।', 4, 'flash', BRIT_FLAG)
    for fh, bh, src, ev in [('राष्ट्रीय ध्वज की चौड़ाई : लंबाई', '2 : 3', BRIT_FLAG, "The flag's width-to-length ratio is 2 to 3."),
                            ('राष्ट्रीय ध्वज के बीच के चक्र में तीलियाँ (spokes)', '24 (नीले रंग का चक्र)', BRIT_FLAG, 'a 24-spoked blue chakra (wheel) in the centre'),
                            ('राष्ट्रीय ध्वज की पट्टियाँ (ऊपर से नीचे)', 'केसरिया, सफ़ेद, हरा', BRIT_FLAG, 'horizontally striped deep saffron (muted orange)–white–green'),
                            ('राष्ट्रगान "जन गण मन" के रचयिता', 'रवींद्रनाथ टैगोर', BRIT_JGM, 'polymath and Nobel laureate Rabindranath Tagore'),
                            ('"जन गण मन" को राष्ट्रगान के रूप में संविधान सभा ने कब अपनाया?', '24 जनवरी 1950', BRIT_JGM, 'national anthem on January 24, 1950'),
                            ('"जन गण मन" मूल रूप से किस भाषा में लिखा गया?', 'बांग्ला (संस्कृतनिष्ठ "साधु भाषा")', BRIT_JGM, 'Sanskritized form of Bengali (called Sadhubhasa)'),
                            ('"वंदे मातरम्" के रचयिता', 'बंकिम चंद्र चटर्जी (चट्टोपाध्याय)', BRIT_JGM, 'Bankim Chandra Chatterjee wrote it')]:
        d.card(fh, bh, tags=['राष्ट्रीय प्रतीक'], source=src, evidence=ev, webfetch=True)
    decks.append(d)

    # ---------------- Bihar GK
    d = Deck('bihar-at-a-glance', 'bihar', 'बिहार एक नज़र में (प्रशासन और भूगोल)', 'Bihar at a glance', 'beginner', ['sipahi', 'daroga'],
             'बिहार GK सिपाही पेपर का ~9% है; ज़िले/प्रमंडल/सीमाएँ हर साल पूछे जाते हैं (PYQ में "प्रमंडलों की संख्या 9" भी)।', 5, 'table', BIH2)
    rows = [('बिहार का गठन (अलग प्रांत) कब हुआ? (बिहार दिवस)', '22 मार्च 1912', BIH1, 'Formation 22 March 1912', False),
            ('बिहार की राजधानी', 'पटना', BIH1, 'Capital Patna', False),
            ('बिहार में प्रमंडल (Divisions)', '9', BIH2, 'Divisions 9', True), ('बिहार में ज़िले', '38', BIH2, 'Districts 38', True),
            ('बिहार में अनुमंडल (Sub-divisions)', '101', BIH2, 'Sub-Divisions 101', True), ('बिहार में सामुदायिक विकास प्रखंड (CD Blocks)', '534', BIH2, 'CD Blocks 534', True),
            ('बिहार का कुल क्षेत्रफल', '94,163 वर्ग किमी', BIH2, 'Total Area 94,163.00 sq. kms', True),
            ('बिहार का विधानमंडल', 'द्विसदनीय (विधानसभा + विधान परिषद)', BIH1, 'Legislature Bicameral', True),
            ('बिहार का उच्च न्यायालय', 'पटना उच्च न्यायालय', BIH1, 'High Court Patna High Court', False),
            ('बिहार की राजभाषा (राज्य प्रोफ़ाइल के अनुसार)', 'हिंदी', BIH1, 'Official Language Hindi', True),
            ('बिहार के उत्तर में', 'नेपाल', BIH2, 'bounded by Nepal in the north', False), ('बिहार के दक्षिण में', 'झारखंड', BIH2, 'by Jharkhand in the south', False),
            ('बिहार के पूर्व में', 'पश्चिम बंगाल', BIH2, 'humid West Bengal in the east', False), ('बिहार के पश्चिम में', 'उत्तर प्रदेश', BIH2, 'sub humid Uttar Pradesh in the west', False),
            ('क्या बिहार समुद्र से जुड़ा है?', 'नहीं — पूरी तरह स्थलरुद्ध (land-locked) राज्य', BIH2, 'entirely land–locked state', False),
            ('बिहार के मैदान को दो असमान भागों में कौन बाँटती है?', 'गंगा नदी (पश्चिम से पूर्व बहती है)', BIH2, 'divided into two unequal halves by the river Ganga', False),
            ('बिहार की सामान्य वार्षिक वर्षा', '1,205 मिमी', BIH2, 'Normal Rainfall 1,205 mm', True)]
    for fh, bh, src, ev, ch in rows:
        d.card(fh, bh, tags=['बिहार'], source=src, evidence=ev, changeable=ch)
    decks.append(d)

    d = Deck('bihar-census-2011', 'bihar', 'बिहार: जनगणना 2011 के ज़िला-स्तरीय रिकॉर्ड', 'Bihar: Census 2011 district records', 'intermediate', ['sipahi', 'daroga'],
             'PYQ में जनगणना 2011 के 9+ प्रश्न (सबसे घनी/कम आबादी वाला ज़िला, साक्षरता)।', 4, 'table', BIH1,
             note_hi='केवल वही तथ्य जिन पर बिहार सरकार के दोनों प्रोफ़ाइल पेज सहमत हैं। कुल जनसंख्या, घनत्व, लिंगानुपात और साक्षरता के आँकड़े दोनों पेजों पर अलग हैं (अंतिम बनाम अनंतिम), इसलिए छोड़े गए।')
    for fh, bh, ev1, ev2 in [('सबसे अधिक जनसंख्या घनत्व वाला ज़िला', 'शिवहर', 'Highest Density Sheohar', 'Highest Density Sheohar'),
                             ('सबसे कम जनसंख्या घनत्व वाला ज़िला', 'कैमूर (488 प्रति वर्ग किमी)', 'Lowest Density Kaimur – 488', 'Lowest Density Kaimur, 488'),
                             ('सबसे अधिक जनसंख्या वाला ज़िला', 'पटना', 'Most Populous District Patna', 'Most Populous District Patna'),
                             ('सबसे कम जनसंख्या वाला ज़िला', 'शेखपुरा', 'Least Populous District Sheikhpura', 'Least Populous District Sheikhpura'),
                             ('सबसे अधिक लिंगानुपात वाला ज़िला', 'गोपालगंज', 'Highest Sex Ratio Gopalganj', 'Highest Ratio (Gopalganj)'),
                             ('सबसे अधिक साक्षरता वाला ज़िला', 'रोहतास', 'Highest Literacy Rohtas', 'Highest Literacy Rate Rohtas'),
                             ('सबसे कम साक्षरता वाला ज़िला', 'पूर्णिया', 'Lowest Literacy Purnia', 'Lowest Literacy Rate Purnia')]:
        d.card(fh, bh, tags=['बिहार', 'जनगणना 2011'], source=f'{BIH1}; {BIH2}', evidence=[ev1, ev2])
    d.card('2001–2011 में सबसे अधिक दशकीय जनसंख्या वृद्धि वाला ज़िला', 'मधेपुरा', tags=['बिहार', 'जनगणना 2011'], source=BIH2, evidence='Highest Decadal Growth at Madhepura District')
    d.card('2001–2011 में सबसे कम दशकीय वृद्धि वाला ज़िला', 'गोपालगंज', tags=['बिहार', 'जनगणना 2011'], source=BIH2, evidence='Lowest Decadal Growth at Gopalganj District')
    decks.append(d)

    d = Deck('bihar-rivers', 'bihar', 'बिहार की नदियाँ', 'Rivers of Bihar', 'intermediate', ['sipahi', 'daroga'],
             'बिहार की नदियाँ PYQ में बहुत आती हैं: गंगा (165 बार ज़िक्र), सोन (46), कोसी (29), गंडक (18)।', 4, 'flash', BRIT_KOSI)
    for fh, bh, src, ev, wf in [
        ('"बिहार का शोक" किस नदी को कहते हैं?', 'कोसी — विनाशकारी बाढ़ के कारण', BRIT_KOSI, 'notorious for its devastating floods', True),
        ('कोसी की कुछ उद्गम-धाराएँ कहाँ से निकलती हैं?', 'नेपाल की सीमा के पार तिब्बत से', BRIT_KOSI, 'Some of its headstreams rise beyond the Nepalese border in Tibet', True),
        ('कोसी गंगा में कहाँ मिलती है?', 'पूर्णिया के दक्षिण में', BRIT_KOSI, 'which it enters south of Purnea', True),
        ('कोसी का मार्ग बार-बार क्यों बदलता है?', 'भारी गाद (मलबा) जमा होने से उसका कोई स्थायी मार्ग नहीं', BRIT_KOSI, 'the Kosi has no permanent channel', True),
        ('सोन नदी कहाँ से निकलती है?', 'मध्य प्रदेश से', BRIT_SON, 'rising in Madhya Pradesh state', True),
        ('सोन गंगा की कैसी सहायक नदी है और कहाँ मिलती है?', 'गंगा की मुख्य दक्षिणी सहायक नदी; पटना से ऊपर (पहले) गंगा में मिलती है', BRIT_SON, 'joins the Ganges above Patna', True),
        ('गया ज़िले की प्रमुख नदी (बिहार सरकार की ज़िला सूची)', 'फल्गु', BIH3, 'Rivers Phalgu. Samastipur', False),
        ('किशनगंज ज़िले की नदी (बिहार सरकार की ज़िला सूची)', 'महानंदा', BIH3, 'Rivers Mahananda. Vaishali', False),
        ('कैमूर ज़िले की नदियाँ (बिहार सरकार की ज़िला सूची)', 'कर्मनाशा, दुर्गावती', BIH3, 'Rivers Karmnasha, Durgawati', False),
        ('पटना ज़िले की नदियाँ (बिहार सरकार की ज़िला सूची)', 'गंगा, सोन और पुनपुन', BIH3, 'Rivers Ganga, Sone and Punpun', False),
        ('सीतामढ़ी ज़िले की नदी (बिहार सरकार की ज़िला सूची)', 'बागमती', BIH3, 'Rivers Bagmati. Katihar', False),
        ('मुज़फ़्फ़रपुर ज़िले की नदियाँ (बिहार सरकार की ज़िला सूची)', 'बागमती और बूढ़ी गंडक', BIH3, 'Rivers Baghmati and Budhi Gandak', False),
        ('नालंदा ज़िले का मुख्यालय', 'बिहारशरीफ़', BIH3, 'Biharsharif', False),
        ('पूर्वी चंपारण ज़िले का मुख्यालय', 'मोतिहारी', BIH3, 'Motihari', False)]:
        d.card(fh, bh, tags=['बिहार', 'नदी'], source=src, evidence=ev, webfetch=wf)
    decks.append(d)

    d = Deck('bihar-history-links', 'bihar', 'इतिहास में बिहार (महत्वपूर्ण तथ्य)', 'Bihar in history', 'intermediate', ['sipahi', 'daroga'],
             'प्राचीन बिहार, 1857 और चंपारण — सिपाही PYQ के "बिहार GK" के बड़े हिस्से।', 4, 'flash', N(1))
    for fh, bh, k, ev in [('महावीर का जन्म-स्थान (NIOS)', 'कुंडग्राम, वैशाली के पास (बिहार)', 1, 'Kundagram near Vaishali'),
                          ('मौर्य साम्राज्य की राजधानी', 'पाटलिपुत्र (आज का पटना)', 0, 'centred at Pataliputra (later Patna)'),
                          ('गांधीजी का भारत में पहला सत्याग्रह', 'चंपारण (बिहार), 1917', 8, 'His first experiment in Satyagraha began at Champaran in Bihar in 1917'),
                          ('1857 के विद्रोह में आरा (बिहार) से नेतृत्व', 'कुँवर सिंह', 7, 'in Arrah, Kunwar Singh led the revolt'),
                          ('बक्सर का युद्ध', '1764', 5, 'Buxar (1764)'),
                          ('बंगाल और बिहार में स्थायी बंदोबस्त किसने और कब लागू किया?', 'लॉर्ड कॉर्नवालिस, 1793', 5, 'Permanent Settlement in Bengal and Bihar in 1793'),
                          ('प्राचीन भारत के शिक्षा केंद्र जो बिहार में थे', 'नालंदा और विक्रमशिला', 1, 'Taxila, Nalanda, Vikramshila')]:
        d.card(fh, bh, tags=['बिहार', 'इतिहास'], source=(BRIT_MAU if k == 0 else N(k)), evidence=ev, webfetch=(k == 0))
    decks.append(d)

    # ---------------- Geography
    d = Deck('geography-india-basics', 'geography', 'भारत का भूगोल: आधारभूत तथ्य', 'India geography basics', 'beginner', ALL,
             'नदी (~290 PYQ), राज्य/राजधानी (~155) और भारत की स्थिति के प्रश्न हर परीक्षा में।', 4, 'flash', N(9),
             note_hi='एवरेस्ट की ऊँचाई (8848 बनाम 8848.86 मी) और तटरेखा (6100 किमी मुख्य भूमि बनाम 7516.6 किमी द्वीपों सहित) स्रोतों में अलग हैं, इसलिए नहीं रखीं।')
    for fh, bh, ev in [('क्षेत्रफल के आधार पर भारत का विश्व में स्थान', '7वाँ', 'India is the seventh largest country in the world'),
                       ('भारत का क्षेत्रफल (लगभग)', '32.8 लाख वर्ग किमी (3.28 मिलियन वर्ग किमी)', '3.28 million square kilometer'),
                       ('विश्व के कुल क्षेत्रफल में भारत का हिस्सा', 'लगभग 2.42%', '2.42 percent of the total geographical area'),
                       ('भारत की स्थल सीमा की लंबाई', '15,200 किमी', 'land boundaries of 15,200 km'),
                       ('भारत के बीच से गुज़रने वाली अक्षांश रेखा', 'कर्क रेखा (23°30′ उत्तर)', 'The Tropic of Cancer (23°30′ North) passes through the centre of the country'),
                       ('भारत की मानक याम्योत्तर (Standard Meridian)', '82°30′ पूर्व देशांतर', '82°30′ East longitude passes almost from the middle of the country'),
                       ('पश्चिमी घाट का दूसरा नाम', 'सह्याद्रि', 'Western Ghats or Sahyadris'),
                       ('पश्चिमी घाट की सबसे ऊँची चोटी', 'अनाइमुडी (2695 मी)', 'The highest peak in this region is Anaimudi (2695m.)'),
                       ('8000 मी से ऊँची हिमालय की कुछ चोटियाँ', 'एवरेस्ट, कंचनजंगा, मकालू, धौलागिरि, नंगा पर्बत', 'Mt. Everest, Kanchenjunga, Makalu, Dhaulagiri, Nanga Parbat'),
                       ('हिमालय के कुछ दर्रे', 'बारालाचा-ला, शिपकी-ला, नाथू-ला, ज़ोजी-ला, बोमडी-ला', 'Bara Lacha-La, Shipki-La, Nathu-La, Zoji-La')]:
        d.card(fh, bh, tags=['भारत भूगोल'], evidence=ev)
    for fh, bh, ev in [('भारत में सर्दियों में उत्तर-पश्चिम में हल्की वर्षा किससे होती है?', 'पश्चिमी विक्षोभ (Western disturbances)', 'light rainfall in this region due to Western disturbances'),
                       ('सर्दियों में भारत पर कौन-सी हवाएँ चलती हैं?', 'उत्तर-पूर्वी व्यापारिक पवनें', 'North-East trade winds prevail over India')]:
        d.card(fh, bh, tags=['जलवायु'], source=N(10), evidence=ev)
    decks.append(d)

    # ---------------- History
    d = Deck('history-ancient', 'history', 'प्राचीन भारत: ज़रूरी तथ्य', 'Ancient India essentials', 'beginner', ALL,
             'इतिहास सिपाही पेपर का सबसे बड़ा विषय (~13%); वंश/संस्थापक वाले ~240 PYQ।', 4, 'flash', N(1),
             note_hi='गुप्त वंश का संस्थापक (NIOS: श्रीगुप्त; Britannica: पहला शासक चंद्रगुप्त प्रथम), मौर्य स्थापना-वर्ष (322 बनाम c. 321 ई.पू.) और कलिंग युद्ध का वर्ष (NIOS 260 बनाम ALFA 261 ई.पू.) स्रोतों में अलग, इसलिए नहीं रखे।')
    for fh, bh, src, ev, wf in [
        ('हड़प्पा सभ्यता के सबसे पहले खोदे गए स्थल', 'हड़प्पा और मोहनजोदड़ो (1920 के दशक में)', N(1), 'The first sites to be excavated were Harappa and Mohenjo-Daro', False),
        ('लोथल और धोलावीरा किस राज्य में?', 'गुजरात', N(1), 'Lothal (Gujarat)', False), ('कालीबंगा किस राज्य में?', 'राजस्थान', N(1), 'Kalibangan (Rajasthan)', False),
        ('राखीगढ़ी और बनावली किस राज्य में?', 'हरियाणा', N(1), 'Banawali and Rakhigarhi (Haryana)', False),
        ('सबसे पहले रचा गया वेद', 'ऋग्वेद', N(1), 'Rig Veda, which was the first Veda to be composed', False),
        ('जैन धर्म के प्रथम तीर्थंकर', 'ऋषभनाथ', N(1), 'Rishabhanath, the first Tirthankara', False),
        ('महावीर कौन-से तीर्थंकर थे? (23वें कौन?)', '24वें; 23वें पार्श्वनाथ', N(1), 'Vardhamana Mahavira was the 24th Tirthankara of this sect, Parshvanath being the 23rd', False),
        ('गौतम बुद्ध का जन्म-स्थान', 'लुंबिनी (भारत-नेपाल सीमा के पास)', N(1), 'born in 563 BC at Lumbini', False),
        ('मौर्य साम्राज्य के संस्थापक', 'चंद्रगुप्त मौर्य (नंद वंश को हराकर)', BRIT_MAU, 'Chandragupta (or Chandragupta Maurya), its dynastic founder', True),
        ('चंद्रगुप्त मौर्य ने अंत में कौन-सा धर्म अपनाया?', 'जैन धर्म (भद्रबाहु के प्रभाव में)', N(1), 'He embraced Jainism under the influence of Bhadrabahu', False),
        ('बिंदुसार का दूसरा नाम', 'अमित्रघात / मित्रघात ("शत्रुओं का संहारक")', N(1), 'Mitraghata (slayer of enemies)', False),
        ('अशोक के किस शिलालेख में कलिंग युद्ध का उल्लेख है?', '13वाँ शिलालेख (Rock Edict XIII)', N(1), 'mentioned in his Rock Edict XIII', False),
        ('कलिंग युद्ध के बाद अशोक ने कौन-सा धर्म अपनाया?', 'बौद्ध धर्म', N(1), 'Ashoka, embraced Buddhism', False),
        ('कुषाण वंश का सबसे महान शासक', 'कनिष्क', N(1), 'The greatest ruler of the Kushana dynasty was Kanishka', False),
        ('"विक्रमादित्य" उपाधि किस गुप्त शासक ने ली?', 'चंद्रगुप्त द्वितीय', N(1), 'Chandragupta II (380-415 AD) who assumed the title of Vikramaditya', False),
        ('समुद्रगुप्त किसके पुत्र थे?', 'चंद्रगुप्त प्रथम', BRIT_GUP, 'His son, the celebrated Samudra Gupta', True),
        ('गुप्त काल में आया चीनी यात्री', 'फाह्यान (Fa-hien)', N(1), 'Fa-hien, the Chinese traveler', False),
        ('प्राचीन भारत के प्रसिद्ध गणितज्ञ-खगोलशास्त्री', 'आर्यभट और वराहमिहिर', N(1), 'Aryabhatta and Varahamihira were famous mathematicians-astronomers', False),
        ('प्राचीन भारत के महान चिकित्सक', 'चरक और सुश्रुत', N(1), 'Charaka and Sushruta were great physicians', False)]:
        d.card(fh, bh, tags=['प्राचीन इतिहास'], source=src, evidence=ev, webfetch=wf)
    decks.append(d)

    d = Deck('history-medieval-modern', 'history', 'मध्यकाल से 1857 तक', 'Medieval to 1857', 'intermediate', ALL, 'सल्तनत, मुग़ल, प्लासी-बक्सर और 1857 — हर परीक्षा में।', 4, 'flash', BRIT_DS)
    for fh, bh, src, ev, wf in [
        ('ख़िलजी वंश का शासनकाल', '1290–1320', BRIT_DS, 'Khaljī dynasty (1290–1320)', True), ('सैयद वंश का शासनकाल', 'लगभग 1414–1451', BRIT_DS, 'Sayyid dynasty (c. 1414–51)', True),
        ('लोदी (अफ़ग़ान) वंश का शासनकाल', '1451–1526', BRIT_DS, 'Lodī (Afghan) dynasty (1451–1526)', True),
        ('दिल्ली सल्तनत का अंत कैसे हुआ?', 'बाबर ने पानीपत की पहली लड़ाई (21 अप्रैल 1526) में', BRIT_DS, 'First Battle of Panipat on April 21, 1526', True),
        ('मुहम्मद बिन तुग़लक़ का शासनकाल', '1325–1351', BRIT_DS, 'Muḥammad ibn Tughluq (reigned 1325–51)', True),
        ('प्लासी का युद्ध', '1757', N(5), 'Plassey (1757)', False), ('बक्सर का युद्ध', '1764', N(5), 'Buxar (1764)', False),
        ('अंतिम (तीसरा) आंग्ल-मराठा युद्ध', '1817–19', N(5), 'Third Anglo-Maratha War (1817-19)', False),
        ('1857 का विद्रोह कब और कहाँ शुरू हुआ?', '10 मई 1857, मेरठ', N(7), 'started on 10th May when the Company’s Indian soldiers at Meerut rebelled', False),
        ('1857 में खुले विद्रोह करने वाला पहला सिपाही', 'मंगल पांडे — बैरकपुर, 29 मार्च 1857', N(7), 'Mangal Pandey was the first soldier who openly disobeyed orders', False),
        ('1857: लखनऊ से नेतृत्व', 'बेगम हज़रत महल', N(7), 'At Lucknow, Begum Hazrat Mahal', False), ('1857: झाँसी से नेतृत्व', 'रानी लक्ष्मीबाई', N(7), 'In Jhansi, Rani Lakshmi Bai', False),
        ('1857: बरेली से नेतृत्व', 'ख़ान बहादुर ख़ान', N(7), 'Khan Bahadur Khan was the leader in Bareilly', False),
        ('नील विद्रोह की अवधि', '1859–1862', N(7), 'The Indigo Rebellion (1859-1862)', False),
        ('मुंडा विद्रोह के सबसे प्रमुख नेता', 'बिरसा मुंडा', N(7), 'The most prominent leader of this rebellion was Birsa Munda', False),
        ('अलीगढ़ में मोहम्मडन एंग्लो-ओरिएंटल कॉलेज की स्थापना', '1875 (सर सैयद अहमद ख़ान)', N(6), 'Aligarh in 1875', False)]:
        d.card(fh, bh, tags=['इतिहास'], source=src, evidence=ev, webfetch=wf)
    decks.append(d)

    d = Deck('history-freedom-movement', 'history', 'स्वतंत्रता आंदोलन: घटनाएँ और वर्ष', 'Freedom movement: events & years', 'beginner', ALL,
             'आंदोलन/सत्याग्रह वाले ~270 PYQ; वर्ष रटना सबसे काम का।', 5, 'table', N(8))
    for fh, bh, ev in [('भारतीय राष्ट्रीय कांग्रेस की स्थापना (और संस्थापक)', '1885 — ए. ओ. ह्यूम', 'The Indian National Congress was founded by Allan Octavian Hume in 1885'),
                       ('बंगाल विभाजन', '1905 (लॉर्ड कर्ज़न)', 'PARTITION OF BENGAL (1905)'), ('मुस्लिम लीग का गठन', '1906 (ढाका)', 'FORMATION OF THE MUSLIM LEAGUE (1906)'),
                       ('कांग्रेस-लीग का लखनऊ समझौता', '1916', 'signed the Lucknow Pact'), ('गांधीजी दक्षिण अफ़्रीका से भारत लौटे', '1915', 'He returned to India in 1915'),
                       ('चंपारण सत्याग्रह', '1917', 'Champaran in Bihar in 1917'), ('मोंटेग्यू-चेम्सफ़ोर्ड सुधार (प्रांतों में द्वैध शासन)', '1919', 'Montague- Chelmsford Reform came in 1919'),
                       ('जलियाँवाला बाग़ हत्याकांड', '13 अप्रैल 1919 (अमृतसर, बैसाखी)', 'On 13th April, 1919 on the occasion of Baisakhi'),
                       ('असहयोग आंदोलन', '1920–22', 'The Non-Cooperation Movement (1920-22)'), ('असहयोग आंदोलन किस घटना के बाद वापस लिया गया?', 'चौरी-चौरा कांड (गोरखपुर, उ.प्र.), 1922', 'Gandhiji suspended his non-cooperation movement after Chauri Chaura incident'),
                       ('स्वराज पार्टी का गठन', '1 जनवरी 1923 (सी. आर. दास, मोतीलाल नेहरू)', 'They formed the Swaraj Party on January 01, 1923'),
                       ('काकोरी षड्यंत्र', '1925', 'Kakori Conspiracy was planned'), ('साइमन कमीशन की नियुक्ति', '1927', 'In 1927, British government appointed a commission under the chairmanship of Sir John Simon'),
                       ('हिंदुस्तान सोशलिस्ट रिपब्लिकन एसोसिएशन का गठन', '1928', 'In 1928, Hindustan Socialist Republican Association was formed'),
                       ('भगत सिंह-बटुकेश्वर दत्त का केंद्रीय असेंबली में बम', '8 अप्रैल 1929', 'Central Legislative Assembly on 8th April, 1929'),
                       ('लाहौर अधिवेशन: पूर्ण स्वराज की माँग', '1929', 'annual session of Congress in Lahore in 1929'), ('पहला "स्वतंत्रता दिवस" (पूर्ण स्वराज दिवस) मनाया गया', '26 जनवरी 1930', 'On January 26, 1930, the Congress celebrated'),
                       ('दांडी मार्च (साबरमती से दांडी)', 'मार्च–अप्रैल 1930', 'During March-April, 1930, Gandhi marched from his Sabarmati Ashram to Dandi'),
                       ('गांधी-इरविन समझौता; दूसरा गोलमेज़ सम्मेलन', '1931', 'Gandhi-Irwin Pact in 1931'), ('सांप्रदायिक पंचाट (Communal Award)', '1932', 'The Communal Award of 1932'),
                       ('क्रिप्स मिशन भारत आया', 'मार्च 1942', 'In March, 1942, Sir Stafford Cripps came to India'),
                       ('भारत छोड़ो प्रस्ताव पारित (बंबई अधिवेशन)', '8 अगस्त 1942', 'passed on 8th August at the Bombay session'),
                       ('माउंटबेटन योजना (विभाजन सहित)', 'जून 1947', 'He put up his plan in June 1947')]:
        d.card(fh, bh, tags=['स्वतंत्रता आंदोलन'], evidence=ev)
    decks.append(d)

    # ---------------- Computer
    d = Deck('computer-basics', 'computer', 'कंप्यूटर: मूल शब्द और मेमोरी', 'Computer basics & memory', 'beginner', ['ntpc', 'sipahi'],
             'NTPC सिलेबस में "Basics of Computers"; हमारे बैंक में कंप्यूटर के ~680 प्रश्न (Windows, MS Office, शॉर्टकट, RAM/ROM सबसे ज़्यादा)।', 4, 'flash', WN)
    for fh, bh, w, ev in [('1 बाइट = कितने बिट?', '8 बिट', 'byte', 'a sequence of 8 bits'),
                          ('RAM क्या है?', 'रैंडम एक्सेस मेमोरी — काम के दौरान प्रोग्राम/डेटा रखने वाली मुख्य मेमोरी; किसी भी क्रम में पढ़ी-लिखी जा सकती है', 'random-access_memory', 'stored or accessed in any order'),
                          ('ROM क्या है?', 'रीड ओनली मेमोरी — जिसकी सामग्री पढ़ी जा सकती है पर बदली नहीं जा सकती', 'read-only_memory', 'cannot be changed'),
                          ('CPU का काम', 'सेंट्रल प्रोसेसिंग यूनिट — ज़्यादातर डेटा प्रोसेसिंग यही करता है', 'central_processing_unit', 'does most of the data processing'),
                          ('ऑपरेटिंग सिस्टम क्या है?', 'वह सॉफ़्टवेयर जो दूसरे प्रोग्रामों के चलने को नियंत्रित करता है', 'operating_system', 'software that controls the execution of computer programs'),
                          ('कंपाइलर क्या करता है?', 'उच्च-स्तरीय भाषा के निर्देशों को निम्न-स्तरीय (असेंबली) प्रोग्राम में बदलता है', 'compiler', 'instructions written in a higher order language'),
                          ('ब्राउज़र किसके लिए?', 'HTML वेब-पेज देखने का प्रोग्राम', 'browser', 'a program used to view HTML documents'),
                          ('URL क्या है?', 'वर्ल्ड वाइड वेब पर किसी वेब-पेज का पता', 'URL', 'the address of a web page'),
                          ('LAN क्या है?', 'लोकल एरिया नेटवर्क — पास-पास के कंप्यूटरों (जैसे एक दफ़्तर) का नेटवर्क', 'LAN', 'a local computer network'),
                          ('WAN क्या है?', 'वाइड एरिया नेटवर्क — LAN से बड़े क्षेत्र में फैला नेटवर्क', 'wide_area_network', 'spans a wider area than does a local area network'),
                          ('मॉडेम का पूरा रूप और काम', 'MOdulator-DEModulator; टेलीफ़ोन लाइन से कंप्यूटर जोड़ता है', 'modem', 'MOdulate and DEModulate'),
                          ('फ़ायरवॉल क्या है?', 'हार्डवेयर-सॉफ़्टवेयर से बनी सुरक्षा प्रणाली जो नेटवर्क पर हमलों से बचाती है', 'firewall', 'security system'),
                          ('पिक्सेल क्या है?', 'स्क्रीन पर चित्र का सबसे छोटा भाग (रंगीन बिंदु)', 'pixel', 'the smallest discrete component of an image'),
                          ('बैंडविड्थ क्या है?', 'डेटा भेजने की दर — चैनल पर प्रति सेकंड अधिकतम बिट', 'bandwidth', 'a data transmission rate'),
                          ('स्प्रेडशीट क्या है?', 'स्क्रीन पर (वित्तीय) आँकड़े तालिका में रखने का प्रोग्राम (जैसे Excel)', 'spreadsheet', 'lay out financial data on the screen')]:
        d.card(fh, bh, tags=['कंप्यूटर'], evidence=ev, wordnet_check={'word': w, 'keywords': [ev]})
    for fh, bh, ev in [('1 KiB (किबिबाइट) = ?', '1024 बाइट (2¹⁰)', 'kibi'), ('1 MiB (मेबिबाइट) = ?', '1024 KiB (2²⁰ बाइट)', 'mebi'), ('1 GiB (गिबिबाइट) = ?', '1024 MiB (2³⁰ बाइट)', 'gibi')]:
        d.card(fh, bh, tags=['मेमोरी इकाई'], source=NIST, evidence=ev, calc={'fn': 'binary_prefix', 'args': [fh.split()[1]]})
    decks.append(d)
    d.d['note_hi'] = 'NIST के अनुसार बाइनरी गुणकों के आधिकारिक नाम KiB/MiB/GiB हैं; परीक्षाओं में KB/MB/GB इन्हीं अर्थों (1024) में पूछे जाते हैं।'

    d = Deck('computer-shortcuts', 'computer', 'Windows कीबोर्ड शॉर्टकट', 'Windows keyboard shortcuts', 'intermediate', ['ntpc', 'sipahi'],
             'शॉर्टकट/Ctrl वाले ~130 PYQ (ज़्यादातर NTPC)।', 4, 'table', MS)
    for k, hi, ev in [('Ctrl + X', 'चुना हुआ कट करना', 'Cut the selected text'), ('Ctrl + C', 'चुना हुआ कॉपी करना', 'Copy the selected text'), ('Ctrl + V', 'क्लिपबोर्ड से पेस्ट करना', 'Paste the last item from the clipboard'),
                      ('Ctrl + Z', 'पिछला काम पूर्ववत (Undo)', 'Undo the previous action'), ('Ctrl + Y', 'Undo किया काम दोबारा (Redo)', 'Redo an action'), ('Ctrl + A', 'सब चुनना (Select all)', 'Select all items in a window'),
                      ('Alt + F4', 'सक्रिय विंडो बंद करना', 'Close the active window'), ('Ctrl + Esc', 'स्टार्ट मेनू खोलना', 'Open the Start menu'), ('F5', 'सक्रिय विंडो रिफ़्रेश करना', 'Refresh the active window'),
                      ('Windows + D', 'डेस्कटॉप दिखाना/छिपाना', 'Display and hide the desktop'), ('Windows + E', 'फ़ाइल एक्सप्लोरर खोलना', 'Open File Explorer'), ('Windows + L', 'कंप्यूटर लॉक करना', 'Lock the computer'),
                      ('Ctrl + Shift + Esc', 'टास्क मैनेजर खोलना', 'Open Task Manager'), ('Alt + Tab', 'खुली विंडो के बीच बदलना', 'Switch between open windows')]:
        d.card(f'{k} से क्या होता है?', hi, f'What does {k} do?', ev, tags=['शॉर्टकट'], evidence=ev, webfetch=True)
    decks.append(d)
    return [x.out() for x in decks]
