from lib import *
import math


# ================================================================ ECONOMY
@diagram(id="eco-sectors-economy", title_hi="अर्थव्यवस्था के क्षेत्रक: प्राथमिक, द्वितीयक, तृतीयक", title_en="Sectors of the economy: primary, secondary, tertiary",
         caption_hi="प्राथमिक: प्रकृति से सीधे (कृषि, खनन); द्वितीयक: विनिर्माण; तृतीयक: सेवाएँ (बैंक, परिवहन)।",
         caption_en="Primary: directly from nature (farming, mining); secondary: manufacturing; tertiary: services (banking, transport).",
         topics=["economy-2-3"], topics_daroga=["economy-1-8"],
         keywords_hi=["प्राथमिक क्षेत्र", "द्वितीयक क्षेत्र", "तृतीयक क्षेत्र", "सेवा क्षेत्र", "क्षेत्रक", "विनिर्माण", "चतुर्थक", "GDP में योगदान", "रोज़गार", "प्रच्छन्न बेरोजगारी"],
         subjects=["economy"])
def sectors():
    d = D(1120)
    d.header("अर्थव्यवस्था के क्षेत्रक", "आर्थिक गतिविधियों का वर्गीकरण")
    secs = [("प्राथमिक", "Primary", GREEN, "प्राकृतिक संसाधनों का सीधा उपयोग", "कृषि, पशुपालन, मत्स्य पालन, वानिकी, खनन"),
            ("द्वितीयक", "Secondary", ORANGE, "कच्चे माल से वस्तुएँ बनाना (विनिर्माण)", "कपड़ा मिल, चीनी उद्योग, निर्माण कार्य, बिजली उत्पादन"),
            ("तृतीयक", "Tertiary / सेवा", CYAN, "सेवाएँ — अन्य क्षेत्रकों को सहारा", "बैंकिंग, बीमा, परिवहन, व्यापार, शिक्षा, स्वास्थ्य, IT")]
    for i, (nm, en, col, what, ex) in enumerate(secs):
        x = 40 + i * 340
        d.rect(x, 170, 320, 480, fill=CARD, stroke=col, sw=3, r=16)
        d.circle(x + 160, 250, 52, fill=col, stroke="none")
        d.text(x + 160, 266, str(i + 1), 46, BG, 800, "middle")
        d.text(x + 160, 345, nm, 32, col, 800, "middle")
        d.text(x + 160, 378, en, 20, GREY, 400, "middle")
        d.mtext(x + 160, 430, what, 21, WHITE, 700, "middle", maxw=290)
        d.mtext(x + 160, 530, ex, 20, GREY, 400, "middle", maxw=290)
        if i < 2:
            d.arrow(x + 322, 250, x + 338, 250, LINE, 3)
    d.h = 970
    d.rect(40, 680, 1000, 230, fill=CARD2, r=16)
    d.mtext(64, 725, "• भारत के GDP में सबसे बड़ा हिस्सा: तृतीयक (सेवा) क्षेत्रक।\n"
                     "• सबसे अधिक रोज़गार: प्राथमिक क्षेत्रक (कृषि) — यहीं प्रच्छन्न (छिपी) बेरोज़गारी सबसे अधिक।\n"
                     "• चतुर्थक क्षेत्रक: ज्ञान-आधारित (अनुसंधान, IT परामर्श) — तृतीयक का उप-भाग माना जाता है।\n"
                     "• संगठित बनाम असंगठित; सार्वजनिक बनाम निजी — क्षेत्रकों के अन्य वर्गीकरण।\n"
                     "• विकास के साथ सामान्यतः प्राथमिक का हिस्सा घटता और सेवा का बढ़ता है।", 22, WHITE, maxw=960)
    d.footer()
    return d


@diagram(id="eco-demand-supply", title_hi="माँग और पूर्ति वक्र: संतुलन कीमत", title_en="Demand and supply curves: equilibrium price",
         caption_hi="माँग वक्र नीचे ढलता (कीमत ↑ माँग ↓), पूर्ति वक्र ऊपर उठता; दोनों के कटान पर संतुलन कीमत।",
         caption_en="The demand curve slopes down, supply slopes up; they cross at the equilibrium price.",
         topics=["economy-2-5"], topics_daroga=["economy-1-14", "economy-1-35", "economy-1-21"],
         keywords_hi=["माँग", "मांग", "पूर्ति", "आपूर्ति", "माँग का नियम", "मांग का नियम", "संतुलन", "कीमत", "वक्र", "गिफेन", "विलासिता", "पूरक वस्तु", "स्थानापन्न"],
         subjects=["economy"])
def dsupply():
    d = D(1150)
    d.header("माँग और पूर्ति (Demand & Supply)", "बाज़ार में कीमत कैसे तय होती है")
    ox, oy, W_, H_ = 140, 740, 560, 520
    d.arrow(ox, oy, ox, oy - H_ - 20, LINE, 3)
    d.arrow(ox, oy, ox + W_ + 30, oy, LINE, 3)
    d.text(ox - 20, oy - H_ - 30, "कीमत (P)", 22, WHITE, 700, "start")
    d.text(ox + W_ + 30, oy + 40, "मात्रा (Q)", 22, WHITE, 700, "end")
    d.path(f"M {ox+60} {oy-H_+40} Q {ox+220} {oy-200} {ox+W_-20} {oy-50}", stroke=CYAN, sw=6)
    d.path(f"M {ox+60} {oy-50} Q {ox+300} {oy-200} {ox+W_-20} {oy-H_+40}", stroke=ORANGE, sw=6)
    d.text(ox + W_ - 10, oy - 70, "D (माँग)", 24, CYAN, 800, "end")
    d.text(ox + W_ - 10, oy - H_ + 30, "S (पूर्ति)", 24, ORANGE, 800, "end")
    ex, ey = ox + 268, oy - 228
    d.line(ox, ey, ex, ey, LIME, 2, dash="6 6")
    d.line(ex, ey, ex, oy, LIME, 2, dash="6 6")
    d.circle(ex, ey, 11, fill=LIME, stroke=BG, sw=3)
    d.text(ex + 30, ey + 8, "E (संतुलन)", 22, LIME, 800)
    d.text(ox - 12, ey + 8, "P*", 22, LIME, 800, "end")
    d.text(ex, oy + 32, "Q*", 22, LIME, 800, "middle")
    notes = [("माँग का नियम", "अन्य बातें समान रहें तो कीमत बढ़ने पर माँग घटती है (विपरीत संबंध)।", CYAN),
             ("पूर्ति का नियम", "कीमत बढ़ने पर पूर्ति बढ़ती है (सीधा संबंध)।", ORANGE),
             ("संतुलन", "जहाँ माँग = पूर्ति; कीमत ऊपर हो तो अतिरिक्त पूर्ति, नीचे हो तो अतिरिक्त माँग।", LIME)]
    y = 190
    for t, s, c in notes:
        _, _, _, h = d.label_box(740, y, 300, t, 23, CARD, c, 800, sub=s, subsize=19, subcolor=WHITE, anchor="start")
        y += h + 16
    d.h = 1040
    d.rect(40, 800, 1000, 190, fill=CARD2, r=16)
    d.mtext(64, 845, "• अपवाद: गिफ़ेन वस्तुएँ (घटिया अनाज), प्रतिष्ठा/वेबलन वस्तुएँ (हीरा) — कीमत बढ़ने पर भी माँग बढ़ सकती है।\n"
                     "• स्थानापन्न वस्तुएँ: चाय-कॉफ़ी · पूरक वस्तुएँ: कार-पेट्रोल, पेन-स्याही।\n"
                     "• आय बढ़ने पर माँग वक्र दाईं ओर खिसकता है (सामान्य वस्तु के लिए)।\n"
                     "• माँग की लोच: कीमत में परिवर्तन से माँग में परिवर्तन का माप; आवश्यक वस्तुओं (नमक) की माँग बेलोचदार।", 22, WHITE, maxw=960)
    d.footer()
    return d


@diagram(id="eco-rbi-monetary-tools", title_hi="RBI की मौद्रिक नीति के उपकरण: रेपो, रिवर्स रेपो, CRR, SLR", title_en="RBI monetary policy tools: repo, reverse repo, CRR, SLR",
         caption_hi="रेपो: RBI बैंकों को उधार देता; CRR: बैंक की नकदी RBI के पास; SLR: बैंक अपने पास तरल संपत्ति रखते।",
         caption_en="Repo: RBI lends to banks; CRR: bank cash kept with RBI; SLR: liquid assets banks keep themselves.",
         topics=["economy-3-1", "economy-3-3"], topics_daroga=["economy-1-18", "economy-1-1", "economy-1-17"],
         keywords_hi=["रेपो", "रिवर्स रेपो", "CRR", "SLR", "नकद आरक्षित अनुपात", "सांविधिक तरलता", "बैंक दर", "मौद्रिक नीति", "रिज़र्व बैंक", "रिजर्व बैंक", "RBI", "मुद्रास्फीति", "खुले बाज़ार"],
         subjects=["economy"])
def rbi():
    d = D(1200)
    d.header("RBI के मौद्रिक उपकरण", "उद्देश्य: मुद्रास्फीति (महँगाई) नियंत्रण और विकास में संतुलन")
    d.label_box(60, 200, 360, "भारतीय रिज़र्व बैंक (RBI)", 26, CARD, LIME, 800, stroke=LIME, h=120)
    d.label_box(660, 200, 360, "वाणिज्यिक बैंक", 26, CARD, CYAN, 800, stroke=CYAN, h=120)
    d.arrow(430, 235, 650, 235, ORANGE, 5)
    d.text(540, 222, "रेपो दर: RBI → बैंक को उधार", 20, ORANGE, 700, "middle")
    d.arrow(650, 290, 430, 290, VIOLET, 5)
    d.text(540, 345, "रिवर्स रेपो / SDF: बैंक → RBI में जमा", 20, VIOLET, 700, "middle")
    rows = [["उपकरण", "अर्थ", "बढ़ाने पर असर"],
            ["रेपो दर", "RBI बैंकों को अल्पकालीन ऋण (प्रतिभूतियों के बदले) जिस दर पर देता है", "ऋण महँगा → मुद्रा आपूर्ति घटती → महँगाई घटती"],
            ["रिवर्स रेपो", "बैंक अपनी अतिरिक्त राशि RBI के पास जिस दर पर रखते हैं (2022 से निचली सीमा SDF)", "बैंक RBI में अधिक रखते → बाज़ार में मुद्रा घटती"],
            ["CRR (नकद आरक्षित अनुपात)", "बैंक की जमा का वह भाग जो नकद रूप में RBI के पास रखना अनिवार्य", "उधार देने हेतु कम पैसा"],
            ["SLR (सांविधिक तरलता अनुपात)", "जमा का वह भाग जो बैंक स्वयं नकद, सोना या सरकारी प्रतिभूतियों में रखते", "उधार देने हेतु कम पैसा"],
            ["बैंक दर", "दीर्घकालीन ऋण पर RBI की दर (बिना प्रतिभूति के)", "ऋण महँगा"],
            ["खुले बाज़ार की क्रियाएँ (OMO)", "RBI द्वारा सरकारी प्रतिभूतियों की ख़रीद-बिक्री", "बेचने पर मुद्रा घटती"]]
    y = d.table(40, 390, [280, 430, 290], rows, size=20, pad=9, colors=[LIME, WHITE, GREY], weights=[700, 400, 400])
    d.mtext(40, y + 36, "RBI की स्थापना: 1 अप्रैल 1935 (हिल्टन यंग आयोग) · राष्ट्रीयकरण: 1949 · मुख्यालय: मुंबई · रेपो दर मौद्रिक नीति समिति (MPC) तय करती है। (वर्तमान दरें समाचार से देखें)", 21, GREY, maxw=1000)
    d.h = y + 120
    d.footer()
    return d


# ================================================================ ENVIRONMENT
@diagram(id="env-food-chain-pyramid", title_hi="खाद्य शृंखला, पोषी स्तर और 10% ऊर्जा नियम", title_en="Food chain, trophic levels and the 10% energy law",
         caption_hi="उत्पादक → प्राथमिक → द्वितीयक → तृतीयक उपभोक्ता; हर स्तर पर केवल ≈10% ऊर्जा आगे जाती है (लिंडमैन)।",
         caption_en="Producer → primary → secondary → tertiary consumer; only about 10% of energy passes to the next level (Lindeman).",
         topics=["general_science-1-1"], topics_daroga=["geo-env-1"],
         keywords_hi=["खाद्य शृंखला", "खाद्य श्रृंखला", "आहार शृंखला", "खाद्य जाल", "पोषी स्तर", "उत्पादक", "उपभोक्ता", "अपघटक", "10%", "दस प्रतिशत", "लिंडमैन", "पारितंत्र", "पारिस्थितिकी तंत्र", "पिरामिड", "जैव आवर्धन"],
         subjects=["environment", "bio"])
def foodchain():
    d = D(1200)
    d.header("खाद्य शृंखला और ऊर्जा पिरामिड", "ऊर्जा का प्रवाह एकदिशीय — सूर्य से उत्पादक, फिर उपभोक्ता")
    chain = [("घास", "उत्पादक", GREEN), ("टिड्डा", "प्राथमिक उपभोक्ता (शाकाहारी)", YELLOW), ("मेंढक", "द्वितीयक उपभोक्ता", ORANGE),
             ("साँप", "तृतीयक उपभोक्ता", PINK), ("बाज़", "शीर्ष उपभोक्ता", RED)]
    for i, (nm, role, col) in enumerate(chain):
        x = 40 + i * 205
        d.rect(x, 180, 180, 130, fill=CARD, stroke=col, sw=3, r=14)
        d.text(x + 90, 235, nm, 30, col, 800, "middle")
        d.mtext(x + 90, 270, role, 17, GREY, 600, "middle", maxw=165)
        if i < 4:
            d.arrow(x + 182, 245, x + 203, 245, LINE, 3)
    levels = [("तृतीयक उपभोक्ता", "10 J", 240, PINK), ("द्वितीयक उपभोक्ता", "100 J", 440, ORANGE),
              ("प्राथमिक उपभोक्ता", "1,000 J", 640, YELLOW), ("उत्पादक (पौधे)", "10,000 J", 840, GREEN)]
    for i, (nm, e, w, col) in enumerate(levels):
        y = 380 + i * 105
        d.rect(540 - w / 2, y, w, 92, fill=col, r=10, opacity=0.9)
        d.text(540, y + 42, nm, 24, BG, 800, "middle")
        d.text(540, y + 74, e, 21, BG, 700, "middle")
    d.text(540, 830, "↑ हर स्तर पर लगभग 90% ऊर्जा श्वसन/ऊष्मा में खो जाती है", 22, LIME, 700, "middle")
    d.rect(40, 870, 1000, 290, fill=CARD, r=16)
    d.mtext(64, 915, "• 10% नियम: लिंडमैन (1942)।\n"
                     "• अपघटक (जीवाणु, कवक) मृत जीवों को तोड़कर पोषक तत्व मिट्टी में लौटाते हैं।\n"
                     "• जैव आवर्धन: DDT जैसे अपघटित न होने वाले रसायन ऊँचे पोषी स्तर पर सबसे अधिक जमा होते हैं।\n"
                     "• ऊर्जा का पिरामिड हमेशा सीधा; तालाब में जैवभार का पिरामिड उल्टा हो सकता है।\n"
                     "• कई खाद्य शृंखलाएँ आपस में जुड़कर खाद्य जाल बनाती हैं।", 22, WHITE, maxw=960)
    d.footer()
    return d


@diagram(id="env-greenhouse-ozone", title_hi="ग्रीनहाउस प्रभाव और ओज़ोन परत क्षरण", title_en="Greenhouse effect and ozone depletion",
         caption_hi="CO₂, मीथेन आदि लौटती अवरक्त ऊष्मा रोकते हैं; CFC समतापमंडल की ओज़ोन परत को पतला करते हैं।",
         caption_en="CO₂, methane etc. trap outgoing infrared heat; CFCs thin the stratospheric ozone layer.",
         topics=["general_science-1-2"], topics_daroga=["geo-env-4", "geo-env-6", "gs-1-11", "geo-env-8"],
         keywords_hi=["ग्रीनहाउस", "हरितगृह", "ग्लोबल वार्मिंग", "वैश्विक तापन", "ओजोन", "ओज़ोन", "CFC", "क्लोरोफ्लोरो", "मीथेन", "मॉन्ट्रियल", "क्योटो", "पेरिस समझौता", "पराबैंगनी", "ओजोन छिद्र"],
         subjects=["environment"])
def greenhouse():
    d = D(1180)
    d.header("ग्रीनहाउस प्रभाव और ओज़ोन परत", "दो अलग समस्याएँ — अक्सर भ्रम होता है")
    d.rect(40, 170, 1000, 560, fill="#14243A", r=16)
    d.circle(120, 250, 50, fill=YELLOW, stroke="none")
    d.rect(40, 300, 1000, 26, fill=CYAN, r=0, opacity=0.35)
    d.text(1020, 320, "ओज़ोन परत (समतापमंडल)", 19, CYAN, 800, "end")
    d.rect(40, 470, 1000, 70, fill="#556070", r=0, opacity=0.45)
    d.text(730, 498, "ग्रीनहाउस गैसें:", 19, WHITE, 700)
    d.text(730, 526, "CO_{2}, CH_{4}, N_{2}O, जलवाष्प, CFC", 19, WHITE, 700)
    d.rect(40, 660, 1000, 70, fill="#3D5A2E", r=0)
    d.text(540, 705, "पृथ्वी की सतह", 22, WHITE, 800, "middle")
    d.arrow(160, 290, 330, 655, YELLOW, 5)
    d.text(210, 600, "सूर्य का प्रकाश", 20, YELLOW, 700, "end")
    d.arrow(250, 280, 300, 318, "#B266FF", 4)
    d.text(320, 285, "UV — ओज़ोन सोख लेती", 19, "#B266FF", 700)
    d.arrow_path("M 420 655 Q 470 560 520 480", RED, 5)
    d.arrow_path("M 520 480 Q 570 560 620 655", RED, 4, dash="8 6")
    d.text(490, 440, "अवरक्त ऊष्मा लौटती, गैसें रोक लेती हैं", 20, RED, 700, "middle")
    d.arrow(680, 655, 690, 340, RED, 3)
    d.text(700, 410, "कुछ ऊष्मा अंतरिक्ष में", 18, GREY, 600, "start")
    rows = [["", "ग्रीनहाउस प्रभाव", "ओज़ोन क्षरण"],
            ["स्थान", "क्षोभमंडल (निचला वायुमंडल)", "समतापमंडल (≈15–35 किमी)"],
            ["मुख्य कारण", "CO_{2} (सबसे अधिक योगदान), मीथेन, N_{2}O", "CFC (क्लोरोफ़्लोरोकार्बन), हैलोन"],
            ["परिणाम", "वैश्विक तापन, हिमनद पिघलना, समुद्र स्तर बढ़ना", "अधिक UV: त्वचा कैंसर, मोतियाबिंद"],
            ["समझौता", "क्योटो प्रोटोकॉल (1997), पेरिस समझौता (2015)", "वियना (1985), मॉन्ट्रियल प्रोटोकॉल (1987)"]]
    y = d.table(40, 760, [180, 410, 410], rows, size=21, pad=9, colors=[LIME, WHITE, WHITE], weights=[700, 400, 400])
    d.mtext(40, y + 36, "ओज़ोन (O_{3}) की मोटाई डॉबसन इकाई (DU) में · ओज़ोन छिद्र सबसे अधिक अंटार्कटिका के ऊपर · विश्व ओज़ोन दिवस: 16 सितंबर", 21, GREY, maxw=1000)
    d.h = y + 110
    d.footer()
    return d


@diagram(id="env-carbon-nitrogen-cycle", title_hi="कार्बन चक्र और नाइट्रोजन चक्र", title_en="Carbon cycle and nitrogen cycle",
         caption_hi="प्रकाश संश्लेषण CO₂ सोखता, श्वसन-दहन लौटाता; दलहनी पौधों की जड़ों में राइज़ोबियम नाइट्रोजन स्थिर करता।",
         caption_en="Photosynthesis absorbs CO₂, respiration and burning return it; Rhizobium in legume roots fixes nitrogen.",
         topics=["general_science-1-1", "general_science-1-4"], topics_daroga=["geo-env-1"],
         keywords_hi=["कार्बन चक्र", "नाइट्रोजन चक्र", "नाइट्रोजन स्थिरीकरण", "राइजोबियम", "राइज़ोबियम", "दलहनी", "नाइट्रीकरण", "विनाइट्रीकरण", "जैव-भू-रासायनिक", "अपघटन", "जीवाश्म ईंधन"],
         subjects=["environment", "bio"])
def cycles():
    d = D(1240)
    d.header("जैव-भू-रासायनिक चक्र", "पदार्थ घूमते रहते हैं — ऊर्जा नहीं")
    # carbon
    d.rect(40, 170, 1000, 470, fill=CARD, r=16)
    d.text(64, 214, "कार्बन चक्र", 28, LIME, 800)
    d.label_box(390, 240, 300, "वायुमंडल में CO₂", 24, CARD2, WHITE, 800, stroke=LINE)
    nodes = [(80, 430, "पौधे", GREEN), (420, 520, "जंतु", ORANGE), (760, 430, "जीवाश्म ईंधन (कोयला, तेल)", "#8D6E63"), (760, 300, "महासागर (घुली CO₂)", BLUE)]
    for x, y, t, c in nodes:
        d.label_box(x, y, 240, t, 22, CARD2, c, 800, stroke=c)
    d.arrow(420, 310, 220, 425, GREEN, 4); d.text(250, 350, "प्रकाश संश्लेषण", 19, GREEN, 700, "end")
    d.arrow(320, 470, 415, 525, ORANGE, 4); d.text(320, 520, "भोजन", 19, ORANGE, 700, "end")
    d.arrow(540, 515, 540, 315, WHITE, 4); d.text(552, 420, "श्वसन", 19, WHITE, 700)
    d.arrow(820, 425, 650, 312, RED, 4); d.text(700, 410, "दहन", 19, RED, 700, "end")
    d.arrow(695, 270, 755, 300, BLUE, 3, both=True)
    d.text(560, 610, "अपघटक मृत जीवों का कार्बन लौटाते · लाखों वर्षों में दबे जीव → जीवाश्म ईंधन", 19, GREY, 600, "middle")
    # nitrogen
    d.rect(40, 660, 1000, 540, fill=CARD, r=16)
    d.text(64, 704, "नाइट्रोजन चक्र", 28, LIME, 800)
    steps = [("वायु में N₂ (≈78%)", WHITE), ("नाइट्रोजन स्थिरीकरण", GREEN), ("मृदा में अमोनिया / नाइट्रेट", YELLOW), ("पौधे → जंतु (प्रोटीन)", ORANGE),
             ("अपघटन → अमोनिया", "#8D6E63"), ("विनाइट्रीकरण → N₂ वापस", CYAN)]
    cx, cy, R = 540, 950, 190
    pts = []
    for i, (t, c) in enumerate(steps):
        a = -math.pi / 2 + i * 2 * math.pi / 6
        x, y = cx + R * 1.35 * math.cos(a), cy + R * 0.95 * math.sin(a)
        pts.append((x, y))
        d.label_box(x - 140, y - 32, 280, t, 21, CARD2, c, 800, stroke=c, h=64)
    for i in range(6):
        (x1, y1), (x2, y2) = pts[i], pts[(i + 1) % 6]
        mx1, my1 = x1 + (x2 - x1) * 0.28, y1 + (y2 - y1) * 0.35
        mx2, my2 = x1 + (x2 - x1) * 0.72, y1 + (y2 - y1) * 0.65
        d.arrow(mx1, my1, mx2, my2, LIME, 3)
    d.mtext(cx, cy - 20, "राइज़ोबियम (दलहनी जड़-ग्रंथिकाएँ),\nनील-हरित शैवाल, बिजली कड़कना", 18, GREY, 600, "middle")
    d.footer()
    return d


# ================================================================ GK: computer
@diagram(id="gk-computer-basics", title_hi="कंप्यूटर के भाग और मेमोरी", title_en="Computer parts and memory",
         caption_hi="इनपुट → CPU (ALU + CU + मेमोरी) → आउटपुट; RAM अस्थायी, ROM स्थायी; 1 बाइट = 8 बिट।",
         caption_en="Input → CPU (ALU + CU + memory) → output; RAM is volatile, ROM non-volatile; 1 byte = 8 bits.",
         topics=["misc-4-5"], topics_daroga=["misc-computer-2", "misc-computer-6", "misc-computer-7"],
         keywords_hi=["कंप्यूटर", "CPU", "ALU", "RAM", "ROM", "मेमोरी", "इनपुट", "आउटपुट", "बाइट", "बिट", "किलोबाइट", "गीगाबाइट", "कैश", "हार्ड डिस्क", "प्रोसेसर", "चार्ल्स बैबेज"],
         subjects=["gk"])
def computer():
    d = D(1220)
    d.header("कंप्यूटर: मूल भाग और मेमोरी", "जनक: चार्ल्स बैबेज · कंप्यूटर का 'मस्तिष्क' = CPU")
    d.label_box(40, 200, 250, "इनपुट डिवाइस", 25, CARD, CYAN, 800, stroke=CYAN, sub="कीबोर्ड, माउस, स्कैनर, माइक्रोफ़ोन", subsize=19, subcolor=WHITE, h=170)
    d.rect(340, 180, 400, 330, fill=CARD, stroke=LIME, sw=3, r=16)
    d.text(540, 225, "CPU (केंद्रीय प्रसंस्करण इकाई)", 23, LIME, 800, "middle")
    d.label_box(365, 250, 170, "ALU", 26, CARD2, ORANGE, 800, sub="गणितीय व तार्किक क्रियाएँ", subsize=16, subcolor=WHITE, h=120)
    d.label_box(545, 250, 170, "CU", 26, CARD2, ORANGE, 800, sub="नियंत्रण इकाई — निर्देश चलाती", subsize=16, subcolor=WHITE, h=120)
    d.label_box(365, 390, 350, "मेमोरी (रजिस्टर, कैश, RAM)", 21, CARD2, YELLOW, 800, h=90)
    d.label_box(790, 200, 250, "आउटपुट डिवाइस", 25, CARD, PINK, 800, stroke=PINK, sub="मॉनिटर, प्रिंटर, स्पीकर, प्रोजेक्टर", subsize=19, subcolor=WHITE, h=170)
    d.arrow(292, 285, 338, 285, LINE, 4); d.arrow(742, 285, 788, 285, LINE, 4)
    d.text(540, 560, "मेमोरी की गति: रजिस्टर > कैश > RAM > हार्ड डिस्क/SSD (ऊपर तेज़, नीचे अधिक क्षमता)", 21, GREY, 600, "middle")
    rows = [["", "RAM", "ROM"],
            ["पूरा नाम", "Random Access Memory", "Read Only Memory"],
            ["प्रकृति", "अस्थायी (Volatile) — बिजली जाने पर डेटा मिटता", "स्थायी (Non-volatile)"],
            ["उपयोग", "चल रहे प्रोग्राम/डेटा", "BIOS जैसे स्टार्ट-अप निर्देश"]]
    y = d.table(40, 600, [200, 420, 380], rows, size=21, pad=9, colors=[LIME, WHITE, WHITE], weights=[700, 400, 400])
    units = [("1 निबल", "4 बिट"), ("1 बाइट", "8 बिट"), ("1 KB", "1024 बाइट"), ("1 MB", "1024 KB"), ("1 GB", "1024 MB"), ("1 TB", "1024 GB")]
    y += 30
    for i, (a, b) in enumerate(units):
        x = 40 + (i % 3) * 340
        yy = y + (i // 3) * 90
        d.rect(x, yy, 320, 78, fill=CARD, r=12)
        d.text(x + 20, yy + 50, a, 26, LIME, 800)
        d.text(x + 300, yy + 50, "= " + b, 23, WHITE, 700, "end")
    d.h = y + 260
    d.footer("बिट = 0 या 1 (बाइनरी अंक) · इनपुट और आउटपुट दोनों: टचस्क्रीन")
    return d
