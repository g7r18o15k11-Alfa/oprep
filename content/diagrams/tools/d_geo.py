from lib import *
import math


# ---------------------------------------------------------------- earth interior
@diagram(id="geo-earth-interior", title_hi="पृथ्वी की आंतरिक संरचना: परतें और असंबद्धताएँ", title_en="Earth's interior: layers and discontinuities",
         caption_hi="भूपर्पटी → मेंटल (2900 किमी तक) → बाह्य क्रोड (तरल) → आंतरिक क्रोड (ठोस); केंद्र ≈ 6371 किमी।",
         caption_en="Crust → mantle (to 2900 km) → liquid outer core → solid inner core; centre at about 6371 km.",
         topics=["geography-1-6", "geography-3-6"], topics_daroga=["geo-phy-12", "geo-phy-15"],
         keywords_hi=["भूपर्पटी", "मेंटल", "क्रोड", "कोर", "सियाल", "सीमा", "निफे", "मोहो", "गुटेनबर्ग", "लेहमन", "असंबद्धता", "आंतरिक संरचना", "पृथ्वी की परत"],
         subjects=["geography"])
def interior():
    d = D(1200)
    d.header("पृथ्वी की आंतरिक संरचना", "अर्ध-काट (पैमाने पर नहीं) — गहराई सतह से")
    cx, cy = 300, 820
    layers = [(470, "#6B4A2E"), (450, "#C0582E"), (260, "#E0A040"), (140, "#F4E06B")]
    for R, col in layers:
        d.path(f"M {cx-R} {cy} A {R} {R} 0 0 1 {cx+R} {cy} Z", fill=col, stroke=BG, sw=2)
    d.path(f"M {cx-470} {cy} A 470 470 0 0 1 {cx+470} {cy}", stroke=GREEN, sw=5)
    d.text(cx, cy - 360, "मेंटल (Mantle)", 26, WHITE, 800, "middle")
    d.text(cx, cy - 330, "≈ 2900 किमी तक · SIMA (Si+Mg)", 19, WHITE, 600, "middle")
    d.text(cx, cy - 190, "बाह्य क्रोड (तरल)", 24, WHITE, 800, "middle")
    d.text(cx, cy - 162, "2900–5150 किमी", 19, WHITE, 600, "middle")
    d.text(cx, cy - 70, "आंतरिक क्रोड (ठोस)", 22, BG, 800, "middle")
    d.text(cx, cy - 44, "5150–6371 किमी · NIFE", 18, BG, 600, "middle")
    items = [(470, 60, "भूपर्पटी (Crust)", "5–70 किमी · SIAL (Si+Al)", "#E0A98C"),
             (466, 45, "मोहो असंबद्धता", "भूपर्पटी | मेंटल", GREEN),
             (450, 30, "गुटेनबर्ग असंबद्धता", "मेंटल | क्रोड (≈2900 किमी)", ORANGE) if False else (260, 30, "गुटेनबर्ग असंबद्धता", "मेंटल | बाह्य क्रोड (≈2900 किमी)", ORANGE),
             (140, 20, "लेहमन असंबद्धता", "बाह्य | आंतरिक क्रोड (≈5150 किमी)", YELLOW)]
    for k, (R, deg, t1, t2, col) in enumerate(items):
        a = math.radians(deg)
        px, py = cx + R * math.cos(a), cy - R * math.sin(a)
        d.callout(px, py, 800, 210 + k * 150, t1, t2, col, s1=23, s2=18)
    d.rect(40, 860, 1000, 290, fill=CARD, r=16)
    d.mtext(64, 905, "• महाद्वीपीय भूपर्पटी मोटी (≈30–70 किमी), महासागरीय पतली (≈5 किमी)।\n"
                     "• भूपर्पटी के ऊपरी व निचले भाग के बीच: कॉनराड असंबद्धता।\n"
                     "• S-तरंगें तरल बाह्य क्रोड से नहीं गुज़रतीं — इसी से क्रोड के तरल होने का पता चला।\n"
                     "• पृथ्वी की त्रिज्या ≈ 6371 किमी; भूपर्पटी में सबसे अधिक तत्व: ऑक्सीजन, फिर सिलिकॉन, एल्युमिनियम।\n"
                     "• मेंटल का ऊपरी भाग 'दुर्बलता मंडल' (Asthenosphere) — मैग्मा का स्रोत।", 22, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- atmosphere
@diagram(id="geo-atmosphere-layers", title_hi="वायुमंडल की परतें", title_en="Layers of the atmosphere",
         caption_hi="क्षोभमंडल (मौसम) → समतापमंडल (ओज़ोन, जेट विमान) → मध्यमंडल (उल्का जलते) → तापमंडल/आयनमंडल → बहिर्मंडल।",
         caption_en="Troposphere (weather) → stratosphere (ozone, jets) → mesosphere (meteors burn) → thermosphere/ionosphere → exosphere.",
         topics=["geography-3-3"], topics_daroga=["geo-phy-3"],
         keywords_hi=["वायुमंडल", "क्षोभमंडल", "समतापमंडल", "मध्यमंडल", "तापमंडल", "आयनमंडल", "बहिर्मंडल", "ओजोन परत", "ओज़ोन परत", "जेट विमान", "रेडियो तरंग", "उल्का"],
         subjects=["geography", "environment"])
def atmosphere():
    d = D(1240)
    d.header("वायुमंडल की परतें", "ऊँचाई लगभग (किमी) — पैमाने पर नहीं")
    bands = [("बहिर्मंडल (Exosphere)", "≈ 500+ किमी", "बहुत विरल वायु; कृत्रिम उपग्रह", "#1A1F3A", 170, 270),
             ("तापमंडल (Thermosphere)", "80 – ≈ 500 किमी", "आयनमंडल (≈80–400 किमी): रेडियो तरंगें परावर्तित; ध्रुवीय ज्योति", "#24284A", 270, 470),
             ("मध्यमंडल (Mesosphere)", "50 – 80 किमी", "उल्काएँ यहीं जलती हैं; सबसे ठंडी परत (ऊपरी भाग)", "#2B3B5C", 470, 620),
             ("समतापमंडल (Stratosphere)", "क्षोभसीमा – 50 किमी", "ओज़ोन परत (≈15–35 किमी); जेट विमान; मौसम नहीं", "#2F5476", 620, 800),
             ("क्षोभमंडल (Troposphere)", "0 – ≈13 किमी (ध्रुव 8, विषुवत 18)", "सारा मौसम, बादल, वर्षा; ऊँचाई के साथ ताप घटता (6.5°C/किमी)", "#376E8C", 800, 1000)]
    for nm, h, f, col, y0, y1 in bands:
        d.rect(40, y0, 1000, y1 - y0, fill=col, r=0)
        d.text(64, y0 + 42, nm, 26, WHITE, 800)
        d.text(64, y0 + 72, h, 20, LIME, 700)
        d.mtext(520, y0 + 42, f, 21, WHITE, maxw=480)
    d.rect(40, 700, 1000, 34, fill=CYAN, r=0, opacity=0.35)
    d.text(1020, 724, "ओज़ोन परत", 20, CYAN, 800, "end")
    for y, t in [(470, "मध्यसीमा"), (620, "समतापसीमा"), (800, "क्षोभसीमा")]:
        d.line(40, y, 1040, y, WHITE, 2, dash="6 6")
        d.text(1030, y - 8, t, 17, GREY, 600, "end")
    d.rect(40, 1000, 1000, 40, fill="#3D5A2E", r=0)
    d.text(540, 1028, "पृथ्वी की सतह", 22, WHITE, 800, "middle")
    d.rect(40, 1060, 1000, 140, fill=CARD, r=14)
    d.mtext(64, 1100, "• वायु के घटक (आयतन): नाइट्रोजन ≈ 78%, ऑक्सीजन ≈ 21%, आर्गन ≈ 0.93%, CO_{2} ≈ 0.04%\n"
                      "• ओज़ोन परत सूर्य की पराबैंगनी किरणें सोखती है; CFC इसे नष्ट करते हैं।", 22, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- lat / long
@diagram(id="geo-latitude-longitude", title_hi="अक्षांश और देशांतर: प्रमुख रेखाएँ", title_en="Latitudes and longitudes: key lines",
         caption_hi="विषुवत 0°, कर्क 23½°N, मकर 23½°S, आर्कटिक 66½°N; प्रधान याम्योत्तर 0° (ग्रीनविच)।",
         caption_en="Equator 0°, Tropic of Cancer 23½°N, Capricorn 23½°S, Arctic Circle 66½°N; Prime Meridian 0° (Greenwich).",
         topics=["geography-3-2"], topics_daroga=["geo-phy-1", "geo-india-13", "geo-world-6"],
         keywords_hi=["अक्षांश", "देशांतर", "विषुवत", "भूमध्य रेखा", "कर्क रेखा", "मकर रेखा", "आर्कटिक", "अंटार्कटिक", "ग्रीनविच", "प्रधान याम्योत्तर", "अंतरराष्ट्रीय तिथि रेखा", "गोलार्ध"],
         subjects=["geography"])
def latlong():
    d = D(1200)
    d.header("अक्षांश और देशांतर", "अक्षांश: विषुवत से उत्तर/दक्षिण कोणीय दूरी · देशांतर: प्रधान याम्योत्तर से पूर्व/पश्चिम")
    cx, cy, R = 330, 560, 270
    d.circle(cx, cy, R, fill="#1D3550", stroke=LINE, sw=4)
    lines = [(66.5, "आर्कटिक वृत्त 66½° उ.", CYAN), (23.5, "कर्क रेखा 23½° उ.", ORANGE), (0, "विषुवत रेखा 0°", RED),
             (-23.5, "मकर रेखा 23½° द.", ORANGE), (-66.5, "अंटार्कटिक वृत्त 66½° द.", CYAN)]
    for lat, nm, col in lines:
        y = cy - R * math.sin(math.radians(lat))
        hw = R * math.cos(math.radians(lat))
        d.ellipse(cx, y, hw, hw * 0.12, stroke=col, sw=4 if lat == 0 else 3)
        d.line(cx + hw + 4, y, 640, y, col, 1.5, dash="4 4")
        d.text(650, y + 8, nm, 24, col, 800)
    for k in (-60, -30, 30, 60):
        rx = R * math.sin(math.radians(abs(k)))
        d.ellipse(cx, cy, rx, R, stroke=DIM, sw=1.5)
    d.line(cx, cy - R, cx, cy + R, LIME, 4)
    d.text(cx, cy - R - 16, "उत्तरी ध्रुव 90° उ.", 22, WHITE, 700, "middle")
    d.text(cx, cy + R + 34, "दक्षिणी ध्रुव 90° द.", 22, WHITE, 700, "middle")
    d.text(cx + 8, cy + R - 40, "प्रधान याम्योत्तर 0°", 19, LIME, 700)
    d.rect(40, 890, 1000, 260, fill=CARD, r=16)
    d.mtext(64, 935, "• कुल अक्षांश रेखाएँ: 181 (विषुवत सहित; 90° पर ध्रुव केवल बिंदु) · कुल देशांतर रेखाएँ: 360\n"
                     "• प्रधान याम्योत्तर (0°) ग्रीनविच (लंदन) से; 180° देशांतर ≈ अंतरराष्ट्रीय तिथि रेखा\n"
                     "• सभी देशांतर रेखाएँ ध्रुवों पर मिलती हैं और बराबर लंबाई की होती हैं\n"
                     "• विषुवत रेखा सबसे बड़ा वृत्त (वृहत् वृत्त); कर्क रेखा भारत के बीच से गुजरती है\n"
                     "• भारतीय मानक समय रेखा: 82½° पूर्व (मिर्ज़ापुर/प्रयागराज के पास)", 22, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- time & longitude
@diagram(id="geo-time-longitude", title_hi="देशांतर और समय की गणना", title_en="Longitude and time calculation",
         caption_hi="360° = 24 घंटे, 15° = 1 घंटा, 1° = 4 मिनट; पूर्व में समय आगे; IST = GMT + 5:30।",
         caption_en="360° = 24 h, 15° = 1 h, 1° = 4 min; time is ahead to the east; IST = GMT + 5:30.",
         topics=["geography-3-2"], topics_daroga=["geo-phy-1"],
         keywords_hi=["देशांतर", "स्थानीय समय", "मानक समय", "ग्रीनविच", "GMT", "IST", "भारतीय मानक समय", "82½", "82.5", "4 मिनट", "समय क्षेत्र", "तिथि रेखा"],
         subjects=["geography"])
def timelong():
    d = D(1100)
    d.header("देशांतर और समय", "पृथ्वी पश्चिम से पूर्व घूमती है — इसलिए पूर्व में सूर्योदय पहले")
    boxes = [("360°", "24 घंटे"), ("15°", "1 घंटा"), ("1°", "4 मिनट"), ("1′ (कला)", "4 सेकंड")]
    for i, (a, b) in enumerate(boxes):
        x = 40 + i * 252
        d.rect(x, 170, 236, 150, fill=CARD, stroke=LIME, sw=2, r=14)
        d.text(x + 118, 235, a, 40, LIME, 800, "middle")
        d.text(x + 118, 290, "= " + b, 26, WHITE, 700, "middle")
    # timeline
    y = 470
    d.line(60, y, 1020, y, LINE, 4)
    pts = [(-90, "90° प."), (0, "0° ग्रीनविच"), (82.5, "82½° पू. (IST)"), (180, "180°")]
    def X(lon): return 140 + (lon + 90) / 270 * 840
    for lon, t in pts:
        x = X(lon)
        d.circle(x, y, 9, fill=WHITE, stroke="none")
        d.text(x, y - 24, t, 21, WHITE, 700, "middle")
    clocks = [(-90, "6:00 AM"), (0, "12:00 दोपहर"), (82.5, "5:30 PM"), (180, "12:00 मध्यरात्रि")]
    for lon, t in clocks:
        d.text(X(lon), y + 46, t, 22, LIME, 800, "middle")
    d.arrow(560, y + 100, 980, y + 100, ORANGE, 4)
    d.text(770, y + 135, "पूर्व की ओर: समय आगे (जोड़ें)", 22, ORANGE, 700, "middle")
    d.arrow(520, y + 100, 100, y + 100, CYAN, 4)
    d.text(310, y + 135, "पश्चिम की ओर: समय पीछे (घटाएँ)", 22, CYAN, 700, "middle")
    d.rect(40, 670, 1000, 380, fill=CARD, r=16)
    d.text(64, 715, "हल किया उदाहरण", 25, LIME, 800)
    d.mtext(64, 760, "प्रश्न: ग्रीनविच में दोपहर 12 बजे हों तो 82½° पूर्व पर समय?\n"
                     "हल: 82.5 × 4 मिनट = 330 मिनट = 5 घंटे 30 मिनट; पूर्व है, इसलिए जोड़ें → शाम 5:30\n\n"
                     "• IST = GMT + 5:30 · भारत में पूर्वी (अरुणाचल) और पश्चिमी (गुजरात) छोर में लगभग 30° देशांतर ≈ 2 घंटे का अंतर\n"
                     "• अंतरराष्ट्रीय तिथि रेखा पार करते ही तारीख़ एक दिन बदलती है", 22, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- seasons
@diagram(id="geo-seasons-revolution", title_hi="पृथ्वी की परिक्रमा और ऋतुएँ: अयनांत और विषुव", title_en="Earth's revolution and seasons: solstices and equinoxes",
         caption_hi="21 जून: सूर्य कर्क रेखा पर लंबवत (उ. गोलार्ध में सबसे लंबा दिन); 22 दिसंबर: मकर रेखा पर; 21 मार्च व 23 सितंबर: विषुव।",
         caption_en="21 June: Sun overhead at Tropic of Cancer (longest day in north); 22 Dec: Capricorn; 21 Mar and 23 Sep: equinoxes.",
         topics=["geography-3-2"], topics_daroga=["geo-phy-2", "geo-phy-12"],
         keywords_hi=["परिक्रमण", "परिक्रमा", "घूर्णन", "ऋतु", "अयनांत", "विषुव", "21 जून", "22 दिसंबर", "21 मार्च", "23 सितंबर", "उपसौर", "अपसौर", "सबसे लंबा दिन", "अक्ष", "झुकाव", "66½"],
         subjects=["geography"])
def seasons():
    d = D(1200)
    d.header("परिक्रमण और ऋतुएँ", "पृथ्वी का अक्ष कक्षा-तल से 66½° झुका (लंबवत से 23½°) — इसी से ऋतुएँ")
    cx, cy, rx, ry = 540, 520, 380, 210
    d.ellipse(cx, cy, rx, ry, stroke=DIM, sw=3, dash="10 8")
    d.circle(cx, cy, 60, fill="#FFB347", stroke=YELLOW, sw=4)
    d.text(cx, cy + 9, "सूर्य", 26, BG, 800, "middle")
    pos = [(cx - rx, cy, "21 जून", "ग्रीष्म अयनांत", "सूर्य कर्क रेखा पर लंबवत", "उत्तरी गोलार्ध: सबसे लंबा दिन", "start"),
           (cx + rx, cy, "22 दिसंबर", "शीत अयनांत", "सूर्य मकर रेखा पर लंबवत", "उत्तरी गोलार्ध: सबसे छोटा दिन", "end"),
           (cx, cy + ry, "23 सितंबर", "शरद विषुव", "सूर्य विषुवत पर लंबवत", "दिन = रात", "middle"),
           (cx, cy - ry, "21 मार्च", "वसंत विषुव", "सूर्य विषुवत पर लंबवत", "दिन = रात", "middle")]
    for x, y, dt, nm, l1, l2, anc in pos:
        r = 36
        d.circle(x, y, r, fill="#2E6BD8", stroke=WHITE, sw=2)
        # axis tilted the same direction always (top towards left = towards sun in June)
        a = math.radians(23.5)
        d.line(x - 55 * math.sin(a), y + 55 * math.cos(a), x + 55 * math.sin(a), y - 55 * math.cos(a), WHITE, 3)
        d.text(x + 55 * math.sin(a) + 4, y - 55 * math.cos(a) - 6, "उ", 16, WHITE, 700)
        # night half shading (away from sun)
        ang = math.atan2(y - cy, x - cx)
        d.path(f"M {x + r*math.cos(ang+math.pi/2):.1f} {y + r*math.sin(ang+math.pi/2):.1f} A {r} {r} 0 0 1 {x + r*math.cos(ang-math.pi/2):.1f} {y + r*math.sin(ang-math.pi/2):.1f} Z",
               fill="#000", stroke="none", opacity=0.55)
        if anc == "middle":
            ty = y + 70 if y > cy else y - 110
            d.text(x, ty, dt + " — " + nm, 23, LIME, 800, "middle")
            d.text(x, ty + 28, l1 + " · " + l2, 19, WHITE, 400, "middle")
        else:
            tx = 40 if anc == "start" else 1040
            d.text(tx, y + 80, dt, 24, LIME, 800, anc)
            d.text(tx, y + 106, nm, 20, WHITE, 700, anc)
            d.text(tx, y + 130, l1, 18, GREY, 400, anc)
            d.text(tx, y + 152, l2, 18, GREY, 400, anc)
    d.arrow_path(f"M {cx+150} {cy+ry-12} Q {cx+300} {cy+ry-40} {cx+rx-40} {cy+90}", ORANGE, 3)
    d.text(cx + 250, cy + ry + 8, "परिक्रमण की दिशा", 18, ORANGE, 600, "middle")
    d.rect(40, 900, 1000, 250, fill=CARD, r=16)
    d.mtext(64, 945, "• परिक्रमण: ≈ 365¼ दिन (इसीलिए हर 4 वर्ष में लीप वर्ष) · घूर्णन: ≈ 24 घंटे (दिन-रात)\n"
                     "• उपसौर (Perihelion, सूर्य के सबसे पास): ≈ 3 जनवरी · अपसौर (Aphelion, सबसे दूर): ≈ 4 जुलाई\n"
                     "• दक्षिणी गोलार्ध में ऋतुएँ उलटी: 22 दिसंबर को वहाँ गर्मी और सबसे लंबा दिन\n"
                     "• दिन-रात को अलग करने वाली रेखा: प्रदीप्ति वृत्त", 22, WHITE, maxw=960)
    d.footer("चित्र में गहरा आधा भाग = रात")
    return d


# ---------------------------------------------------------------- eclipse
@diagram(id="geo-eclipses", title_hi="सूर्य ग्रहण और चंद्र ग्रहण", title_en="Solar and lunar eclipses",
         caption_hi="सूर्य ग्रहण: सूर्य-चंद्रमा-पृथ्वी (अमावस्या); चंद्र ग्रहण: सूर्य-पृथ्वी-चंद्रमा (पूर्णिमा)।",
         caption_en="Solar eclipse: Sun–Moon–Earth (new moon); lunar eclipse: Sun–Earth–Moon (full moon).",
         topics=["geography-3-2", "physics-2-5"], topics_daroga=["geo-phy-2", "physics-1-4"],
         keywords_hi=["ग्रहण", "सूर्य ग्रहण", "चंद्र ग्रहण", "अमावस्या", "पूर्णिमा", "प्रच्छाया", "उपच्छाया", "छाया", "वलयाकार", "युति"],
         subjects=["geography", "physics"])
def eclipse():
    d = D(1120)
    d.header("ग्रहण (Eclipse)", "जब सूर्य, पृथ्वी और चंद्रमा एक सीधी रेखा में आते हैं")

    def scene(y0, title, sub, order):
        d.rect(40, y0, 1000, 380, fill=CARD, r=16)
        d.text(64, y0 + 44, title, 28, LIME, 800)
        d.text(64, y0 + 76, sub, 21, GREY)
        cy = y0 + 230
        sx = 150
        d.circle(sx, cy, 95, fill="#FFB347", stroke=YELLOW, sw=3)
        d.text(sx, cy + 9, "सूर्य", 26, BG, 800, "middle")
        if order == "solar":
            mx, mr, ex, er = 560, 22, 880, 70
        else:
            mx, mr, ex, er = 960, 22, 600, 70
        ox, orr = (mx, mr) if order == "solar" else (ex, er)
        tx = 1030
        # umbra cone from occluder
        d.poly([(ox, cy - orr), (tx, cy - orr * 0.05 - (orr * 0.3 if order == "lunar" else 0)), (tx, cy + orr * 0.05 + (orr * 0.3 if order == "lunar" else 0)), (ox, cy + orr)],
               fill="#000", stroke="none", opacity=0.6) if False else None
        # tangent lines
        for s in (-1, 1):
            d.line(sx, cy + s * 95, ox + 40 * (1 if order == "solar" else 0), cy - s * orr * 0.0 + s * orr, DIM, 1.5)
        if order == "solar":
            d.poly([(mx, cy - mr), (ex - er * 0.2, cy - 8), (ex - er * 0.2, cy + 8), (mx, cy + mr)], fill="#000", stroke=GREY, sw=1, opacity=0.8)
            d.poly([(mx, cy - mr), (ex - 30, cy - 70), (ex - 30, cy + 70), (mx, cy + mr)], fill="#555", stroke="none", opacity=0.35)
            d.circle(ex, cy, er, fill="#2E6BD8", stroke=WHITE, sw=2)
            d.circle(mx, cy, mr, fill="#B5B5B5", stroke=WHITE, sw=2)
            d.text(ex, cy + er + 34, "पृथ्वी", 22, WHITE, 700, "middle")
            d.text(mx, cy + mr + 34, "चंद्रमा", 22, WHITE, 700, "middle")
            d.text(ex - 40, cy - 85, "प्रच्छाया/उपच्छाया पृथ्वी पर", 18, GREY, 600, "middle")
        else:
            d.poly([(ex, cy - er), (1030, cy - 18), (1030, cy + 18), (ex, cy + er)], fill="#000", stroke=GREY, sw=1, opacity=0.8)
            d.circle(ex, cy, er, fill="#2E6BD8", stroke=WHITE, sw=2)
            d.circle(mx, cy, mr, fill="#7A3B2E", stroke=WHITE, sw=2)
            d.text(ex, cy + er + 34, "पृथ्वी", 22, WHITE, 700, "middle")
            d.text(mx, cy + mr + 34, "चंद्रमा", 22, WHITE, 700, "middle")
            d.text(mx - 20, cy - 40, "पृथ्वी की छाया में", 18, GREY, 600, "end")
    scene(170, "सूर्य ग्रहण", "क्रम: सूर्य — चंद्रमा — पृथ्वी · केवल अमावस्या को · चंद्रमा की छाया पृथ्वी पर", "solar")
    scene(570, "चंद्र ग्रहण", "क्रम: सूर्य — पृथ्वी — चंद्रमा · केवल पूर्णिमा को · पृथ्वी की छाया चंद्रमा पर", "lunar")
    d.mtext(40, 1000, "• हर अमावस्या/पूर्णिमा को ग्रहण नहीं होता क्योंकि चंद्रमा की कक्षा ≈ 5° झुकी है।\n"
                      "• वलयाकार सूर्य ग्रहण: चंद्रमा दूर होने पर सूर्य का किनारा 'अंगूठी' जैसा दिखता है। · प्रच्छाया = पूर्ण छाया, उपच्छाया = आंशिक छाया।", 21, GREY, maxw=1000)
    d.h = 1120
    d.footer()
    return d


# ---------------------------------------------------------------- tides
@diagram(id="geo-tides", title_hi="ज्वार-भाटा: दीर्घ ज्वार और लघु ज्वार", title_en="Tides: spring tide and neap tide",
         caption_hi="सूर्य-चंद्रमा-पृथ्वी एक रेखा में (अमावस्या/पूर्णिमा) → दीर्घ ज्वार; समकोण पर (अष्टमी) → लघु ज्वार।",
         caption_en="Sun, Moon and Earth in line (new/full moon) → spring tide; at right angles (quarter moon) → neap tide.",
         topics=["geography-3-2", "geography-3-4"], topics_daroga=["geo-phy-11", "geo-phy-13"],
         keywords_hi=["ज्वार", "भाटा", "ज्वार-भाटा", "दीर्घ ज्वार", "लघु ज्वार", "वृहत् ज्वार", "गुरुत्वाकर्षण", "अमावस्या", "पूर्णिमा", "अष्टमी", "चंद्रमा"],
         subjects=["geography"])
def tides():
    d = D(1140)
    d.header("ज्वार-भाटा (Tides)", "मुख्य कारण: चंद्रमा (और कुछ हद तक सूर्य) का गुरुत्वाकर्षण")
    for i, (title, sub, angle) in enumerate([("दीर्घ (वृहत्) ज्वार — Spring tide", "अमावस्या/पूर्णिमा: सूर्य-चंद्रमा-पृथ्वी एक रेखा में → सबसे ऊँचा ज्वार", 0),
                                              ("लघु ज्वार — Neap tide", "शुक्ल/कृष्ण अष्टमी: सूर्य और चंद्रमा पृथ्वी से समकोण पर → कम ऊँचा ज्वार", 90)]):
        y0 = 170 + i * 420
        d.rect(40, y0, 1000, 400, fill=CARD, r=16)
        d.text(64, y0 + 44, title, 27, LIME, 800)
        d.text(64, y0 + 76, sub, 20, GREY)
        cy = y0 + 240
        d.circle(140, cy, 70, fill="#FFB347", stroke=YELLOW, sw=3)
        d.text(140, cy + 8, "सूर्य", 22, BG, 800, "middle")
        ex = 560
        if angle == 0:
            d.ellipse(ex, cy, 130, 80, fill="#1D5A8C", stroke=CYAN, sw=3, opacity=0.8)
            mx, my = 860, cy
        else:
            d.ellipse(ex, cy, 90, 90, fill="#1D5A8C", stroke=CYAN, sw=3, opacity=0.8) if False else d.ellipse(ex, cy, 85, 115, fill="#1D5A8C", stroke=CYAN, sw=3, opacity=0.8)
            mx, my = ex, cy - 140
        d.circle(ex, cy, 62, fill="#2E6BD8", stroke=WHITE, sw=2)
        d.text(ex, cy + 8, "पृथ्वी", 22, WHITE, 800, "middle")
        d.circle(mx if angle == 0 else 820, my if angle == 0 else cy - 120, 26, fill="#B5B5B5", stroke=WHITE, sw=2)
        if angle == 0:
            d.text(mx, my + 56, "चंद्रमा", 21, WHITE, 700, "middle")
        else:
            d.text(820, cy - 70, "चंद्रमा", 21, WHITE, 700, "middle")
            d.line(ex, cy, 820, cy - 120, DIM, 2, dash="6 6")
        d.text(ex + 150 if angle == 0 else ex + 120, cy + (110 if angle == 0 else 10), "जल का उभार", 19, CYAN, 600, "start" if angle else "middle")
    d.rect(40, 1020, 1000, 80, fill=CARD2, r=14)
    d.text(64, 1070, "प्रतिदिन लगभग 2 ज्वार और 2 भाटा; दो ज्वारों के बीच ≈ 12 घंटे 26 मिनट", 22, WHITE, 600)
    d.footer()
    return d


# ---------------------------------------------------------------- water cycle
@diagram(id="geo-water-cycle", title_hi="जल चक्र", title_en="The water cycle",
         caption_hi="वाष्पन, वाष्पोत्सर्जन, संघनन (बादल), वर्षण, अपवाह और अंतःस्यंदन — जल लगातार घूमता रहता है।",
         caption_en="Evaporation, transpiration, condensation, precipitation, runoff and infiltration keep water moving.",
         topics=["geography-1-5", "general_science-1-4"], topics_daroga=["geo-phy-10", "geo-phy-18"],
         keywords_hi=["जल चक्र", "जलचक्र", "वाष्पन", "वाष्पीकरण", "वाष्पोत्सर्जन", "संघनन", "वर्षण", "अपवाह", "अंतःस्यंदन", "भूजल", "बादल", "ओस"],
         subjects=["geography", "environment"])
def water_cycle():
    d = D(1080)
    d.header("जल चक्र (Water Cycle)", "सूर्य की ऊष्मा जल चक्र को चलाती है")
    d.rect(40, 700, 560, 220, fill="#1D5A8C", r=0)
    d.path("M 600 920 L 600 640 Q 760 560 1040 520 L 1040 920 Z", fill="#3D5A2E")
    d.rect(40, 880, 1000, 60, fill="#2A3A20", r=0)
    d.text(300, 800, "समुद्र / झील", 26, WHITE, 800, "middle")
    d.circle(120, 230, 60, fill=YELLOW, stroke="none")
    for cxx, cyy in [(420, 260), (720, 230)]:
        for dx, r in [(-50, 45), (0, 60), (55, 45)]:
            d.circle(cxx + dx, cyy, r, fill="#CBD5E1", stroke="none")
    for k in range(7):
        x = 680 + k * 22
        d.line(x, 300, x - 12, 340, BLUE, 3)
    # trees
    for tx in (760, 880):
        d.rect(tx - 6, 560, 12, 60, fill="#7A5A3A", r=2)
        d.circle(tx, 545, 36, fill="#3F8A48", stroke="none")
    d.arrow_path("M 260 700 Q 250 520 360 330", ORANGE, 5)
    d.text(160, 560, "वाष्पन", 24, ORANGE, 800, "middle")
    d.text(160, 588, "(Evaporation)", 18, ORANGE, 600, "middle")
    d.arrow_path("M 820 520 Q 790 420 760 310", GREEN, 4)
    d.text(960, 430, "वाष्पोत्सर्जन", 22, GREEN, 800, "middle")
    d.text(960, 456, "(पौधों से)", 18, GREEN, 600, "middle")
    d.arrow(480, 250, 640, 240, WHITE, 4)
    d.text(560, 200, "संघनन → बादल", 23, WHITE, 800, "middle")
    d.text(560, 172, "(Condensation)", 18, GREY, 600, "middle")
    d.text(890, 330, "वर्षण (Precipitation)", 22, BLUE, 800, "start") if False else d.text(860, 320, "वर्षण", 24, BLUE, 800, "start")
    d.text(860, 346, "(वर्षा, हिम, ओले)", 18, BLUE, 600, "start")
    d.arrow_path("M 900 640 Q 760 690 620 690", CYAN, 4)
    d.text(780, 730, "अपवाह (Runoff)", 21, CYAN, 800, "middle")
    d.arrow(960, 700, 960, 860, "#B0BEC5", 4)
    d.text(950, 790, "अंतःस्यंदन → भूजल", 20, "#B0BEC5", 700, "end")
    d.rect(40, 960, 1000, 80, fill=CARD, r=14)
    d.text(64, 1008, "पृथ्वी का ≈ 97% जल महासागरों में (खारा); मीठे जल का सबसे बड़ा भाग हिमनदों/बर्फ़ में", 22, WHITE, 600)
    d.footer()
    return d


# ---------------------------------------------------------------- pressure belts
@diagram(id="geo-pressure-belts-winds", title_hi="वायुदाब पेटियाँ और स्थायी पवनें", title_en="Pressure belts and planetary winds",
         caption_hi="विषुवतीय निम्न, 30° उपोष्ण उच्च, 60° उपध्रुवीय निम्न, ध्रुवीय उच्च; व्यापारिक, पछुआ, ध्रुवीय पवनें।",
         caption_en="Equatorial low, subtropical high (30°), subpolar low (60°), polar high; trade winds, westerlies, polar easterlies.",
         topics=["geography-3-3"], topics_daroga=["geo-phy-3", "geo-phy-6", "geo-world-21"],
         keywords_hi=["वायुदाब", "पवन", "व्यापारिक पवन", "पछुआ", "पछुआ पवन", "ध्रुवीय पवन", "डोलड्रम", "अश्व अक्षांश", "कोरिऑलिस", "कोरियोलिस", "उपोष्ण", "उच्च दाब", "निम्न दाब", "गरजता चालीसा"],
         subjects=["geography"])
def pressure():
    d = D(1200)
    d.header("वायुदाब पेटियाँ और स्थायी पवनें", "कोरिऑलिस बल: उत्तरी गोलार्ध में पवन दाईं ओर, दक्षिणी में बाईं ओर मुड़ती")
    y_of = lambda lat: 610 - lat * 4.6
    belts = [(90, 80, "ध्रुवीय उच्च दाब", "H", BLUE), (60, 0, "उपध्रुवीय निम्न दाब (60°)", "L", ORANGE), (30, 0, "उपोष्ण उच्च दाब (30°) — अश्व अक्षांश", "H", BLUE),
             (0, 0, "विषुवतीय निम्न दाब — डोलड्रम", "L", ORANGE), (-30, 0, "उपोष्ण उच्च दाब (30°)", "H", BLUE),
             (-60, 0, "उपध्रुवीय निम्न दाब (60°)", "L", ORANGE), (-90, 0, "ध्रुवीय उच्च दाब", "H", BLUE)]
    for lat, _, nm, hl, col in belts:
        y = y_of(lat if abs(lat) < 90 else (84 if lat > 0 else -84))
        d.rect(40, y - 20, 1000, 40, fill=col, r=8, opacity=0.25)
        d.text(64, y + 8, hl, 24, col, 800)
        d.text(100, y + 8, nm, 20, WHITE, 700)
        if abs(lat) < 90:
            d.text(1030, y + 8, f"{abs(lat)}°{'उ' if lat > 0 else ('द' if lat < 0 else '')}", 20, GREY, 700, "end")
    winds = [(75, -1, "ध्रुवीय पूर्वी पवनें", CYAN, -1), (45, 1, "पछुआ पवनें (Westerlies)", GREEN, 1), (15, -1, "उत्तर-पूर्वी व्यापारिक पवनें", YELLOW, -1),
             (-15, -1, "दक्षिण-पूर्वी व्यापारिक पवनें", YELLOW, 1), (-45, 1, "पछुआ पवनें — गरजता चालीसा", GREEN, -1), (-75, -1, "ध्रुवीय पूर्वी पवनें", CYAN, 1)]
    for lat, ew, nm, col, ns in winds:
        y = y_of(lat)
        # ew: +1 blows towards east (from west), -1 towards west ; ns: +1 northward, -1 southward motion
        for k in range(3):
            x = 520 + k * 150
            dx = 90 * ew
            dy = -36 * ns
            d.arrow(x - dx / 2, y - dy / 2, x + dx / 2, y + dy / 2, col, 4)
        d.text(470, y + 8, nm, 20, col, 800, "end")
    d.text(540, 1080, "तीर = पवन की दिशा (उ. गोलार्ध में दाईं ओर, द. में बाईं ओर मुड़ी)", 21, GREY, 600, "middle")
    d.text(540, 1120, "पवन का नाम उस दिशा पर जिधर से वह आती है", 21, GREY, 600, "middle")
    d.footer()
    return d


# ---------------------------------------------------------------- rock cycle
@diagram(id="geo-rock-cycle", title_hi="शैल चक्र: आग्नेय, अवसादी, कायांतरित चट्टानें", title_en="Rock cycle: igneous, sedimentary, metamorphic",
         caption_hi="मैग्मा ठंडा → आग्नेय; अपरदन-निक्षेपण → अवसादी; ताप-दाब → कायांतरित (चूना पत्थर → संगमरमर)।",
         caption_en="Magma cools → igneous; erosion and deposition → sedimentary; heat and pressure → metamorphic (limestone → marble).",
         topics=["geography-1-6"], topics_daroga=["geo-phy-4"],
         keywords_hi=["चट्टान", "शैल", "आग्नेय", "अवसादी", "परतदार", "कायांतरित", "रूपांतरित", "ग्रेनाइट", "बेसाल्ट", "संगमरमर", "चूना पत्थर", "स्लेट", "क्वार्ट्जाइट", "शैल चक्र", "जीवाश्म"],
         subjects=["geography"])
def rocks():
    d = D(1200)
    d.header("शैल चक्र (Rock Cycle)", "चट्टानें लगातार एक प्रकार से दूसरे में बदलती रहती हैं")
    nodes = {"ig": (540, 290, "आग्नेय (Igneous)", "प्राथमिक चट्टान · ग्रेनाइट, बेसाल्ट", RED),
             "sed": (230, 620, "अवसादी (Sedimentary)", "परतदार, जीवाश्म · बलुआ पत्थर, चूना पत्थर, शेल", ORANGE),
             "met": (850, 620, "कायांतरित (Metamorphic)", "ताप + दाब से बदली", VIOLET)}
    for k, (x, y, t, s, c) in nodes.items():
        d.label_box(x - 190, y - 70, 380, t, 27, CARD, c, 800, sub=s, subsize=20, subcolor=WHITE, h=140)
    d.label_box(390, 790, 300, "मैग्मा (पिघली चट्टान)", 24, "#5A2416", ORANGE, 800, h=70)
    d.arrow_path("M 540 790 L 540 365", RED, 4)
    d.text(528, 760, "ठंडा होकर जमना", 20, RED, 700, "end")
    d.arrow_path("M 350 300 Q 210 350 220 545", ORANGE, 4)
    d.text(150, 410, "अपक्षय, अपरदन,", 20, ORANGE, 700, "middle")
    d.text(150, 436, "निक्षेपण, संघनन", 20, ORANGE, 700, "middle")
    d.arrow_path("M 425 640 L 655 640", VIOLET, 4)
    d.text(600, 625, "ताप + दाब", 20, VIOLET, 700, "middle")
    d.arrow_path("M 730 300 Q 870 350 860 545", VIOLET, 4)
    d.text(930, 420, "ताप + दाब", 20, VIOLET, 700, "middle")
    d.arrow_path("M 850 695 Q 830 820 695 825", ORANGE, 4)
    d.text(880, 800, "पिघलना", 20, ORANGE, 700)
    rows = [["मूल चट्टान", "→", "कायांतरित रूप"],
            ["चूना पत्थर", "→", "संगमरमर"], ["शेल", "→", "स्लेट"], ["बलुआ पत्थर", "→", "क्वार्ट्ज़ाइट"],
            ["ग्रेनाइट", "→", "नाइस (Gneiss)"], ["कोयला (बिटुमिनस)", "→", "एन्थ्रेसाइट → ग्रेफ़ाइट"]]
    y = d.table(40, 890, [400, 120, 480], rows, size=22, pad=8, colors=[WHITE, LIME, YELLOW], weights=[600, 800, 700], aligns=["start", "middle", "start"])
    d.h = y + 60
    d.footer()
    return d


# ---------------------------------------------------------------- earthquake
@diagram(id="geo-earthquake-waves", title_hi="भूकंप: उद्गम केंद्र, अधिकेंद्र और भूकंपीय तरंगें", title_en="Earthquake: focus, epicentre and seismic waves",
         caption_hi="उद्गम केंद्र भीतर, अधिकेंद्र ठीक ऊपर सतह पर; P सबसे तेज़, S केवल ठोस में, L (सतही) सबसे विनाशकारी।",
         caption_en="Focus lies inside, epicentre directly above at the surface; P is fastest, S only through solids, surface (L) waves most destructive.",
         topics=["geography-1-6"], topics_daroga=["geo-phy-7", "geo-phy-15"],
         keywords_hi=["भूकंप", "अधिकेंद्र", "उद्गम केंद्र", "अवकेंद्र", "भूकंपीय तरंग", "P तरंग", "S तरंग", "L तरंग", "रिक्टर", "सिस्मोग्राफ", "भूकंपलेखी", "सुनामी"],
         subjects=["geography"])
def quake():
    d = D(1140)
    d.header("भूकंप (Earthquake)", "चट्टानों में अचानक ऊर्जा निकलने से धरती का कंपन")
    d.rect(40, 330, 1000, 420, fill="#4A3424", r=0)
    d.rect(40, 300, 1000, 30, fill="#3D5A2E", r=0)
    fx, fy = 540, 620
    for r in (60, 120, 180, 240):
        d.circle(fx, fy, r, stroke=ORANGE, sw=3, opacity=0.8, dash="10 8")
    d.rect(40, 170, 1000, 130, fill=BG, r=0)
    d.circle(fx, fy, 14, fill=RED, stroke=WHITE, sw=2)
    d.line(fx, fy, fx, 300, WHITE, 2, dash="6 6")
    d.poly([(fx, 300), (fx - 16, 272), (fx + 16, 272)], fill=LIME, stroke=LIME, sw=1)
    d.text(fx, 255, "अधिकेंद्र (Epicentre) — सतह पर, सबसे अधिक क्षति", 22, LIME, 800, "middle")
    d.text(fx + 26, fy + 8, "उद्गम केंद्र / अवकेंद्र (Focus)", 22, WHITE, 800)
    d.line(60, 300, 60, 740, GREY, 2); d.text(70, 360, "भूपर्पटी", 20, GREY, 600)
    rows = [["तरंग", "चाल", "किस माध्यम से", "विशेष"],
            ["P (प्राथमिक)", "सबसे तेज़", "ठोस, द्रव, गैस", "सबसे पहले पहुँचती; अनुदैर्ध्य"],
            ["S (द्वितीयक)", "P से धीमी", "केवल ठोस", "तरल बाह्य क्रोड पार नहीं करती; अनुप्रस्थ"],
            ["L (सतही)", "सबसे धीमी", "सतह के साथ", "सबसे विनाशकारी"]]
    y = d.table(40, 780, [200, 170, 230, 400], rows, size=22, pad=9, colors=[LIME, WHITE, WHITE, GREY], weights=[700, 400, 400, 400])
    d.mtext(40, y + 36, "मापन: भूकंपलेखी (सिस्मोग्राफ) · तीव्रता: रिक्टर पैमाना (लघुगणकीय, 1 अंक = ≈ 10 गुना आयाम) · समुद्र तल में भूकंप → सुनामी", 21, GREY, maxw=1000)
    d.h = y + 110
    d.footer()
    return d
