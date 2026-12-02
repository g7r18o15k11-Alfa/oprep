from lib import *
import math


# ---------------------------------------------------------------- states of matter
@diagram(id="chem-states-of-matter", title_hi="पदार्थ की अवस्थाएँ और अवस्था-परिवर्तन", title_en="States of matter and changes of state",
         caption_hi="ठोस ⇄ द्रव (गलन/हिमीकरण), द्रव ⇄ गैस (वाष्पन/संघनन), ठोस → गैस (ऊर्ध्वपातन: कपूर, नैफ़्थलीन)।",
         caption_en="Solid ⇄ liquid (melting/freezing), liquid ⇄ gas (vaporisation/condensation), solid → gas (sublimation).",
         topics=["chemistry-1-1"], topics_daroga=["physics-1-14", "chemistry-1-21"],
         keywords_hi=["अवस्था", "ठोस", "द्रव", "गैस", "गलन", "हिमीकरण", "वाष्पन", "संघनन", "ऊर्ध्वपातन", "उर्ध्वपातन", "कपूर", "नैफ्थलीन", "प्लाज्मा", "प्लाज़्मा", "गलनांक", "क्वथनांक", "शुष्क बर्फ"],
         subjects=["chemistry", "physics"])
def states():
    d = D(1200)
    d.header("पदार्थ की अवस्थाएँ", "कणों की व्यवस्था और अवस्था-परिवर्तन के नाम")
    boxes = [("ठोस (Solid)", 160, 330, CYAN), ("द्रव (Liquid)", 540, 640, BLUE), ("गैस (Gas)", 920, 330, ORANGE)]
    for nm, cx, cy, col in boxes:
        d.rect(cx - 130, cy - 110, 260, 220, fill=CARD, stroke=col, sw=3, r=18)
    d.text(160, 428, "ठोस (Solid)", 25, CYAN, 800, "middle")
    d.text(540, 575, "द्रव (Liquid)", 25, BLUE, 800, "middle")
    d.text(920, 428, "गैस (Gas)", 25, ORANGE, 800, "middle")
    for i in range(5):
        for j in range(4):
            d.circle(160 - 80 + i * 40, 250 + j * 40, 15, fill=CYAN, stroke="none")
    import random
    rnd = random.Random(3)
    pts = []
    while len(pts) < 15:
        x, y = 540 + rnd.uniform(-105, 105), 640 + rnd.uniform(-15, 88)
        if all(math.hypot(x - a, y - b) > 31 for a, b in pts):
            pts.append((x, y))
    for x, y in pts:
        d.circle(x, y, 15, fill=BLUE, stroke="none")
    d.line(415, 605, 665, 605, "#7FA7D9", 2, dash="6 5")
    gp = [(850, 250), (990, 260), (900, 320), (1000, 340), (830, 380), (950, 385)]
    for x, y in gp:
        d.circle(x, y, 15, fill=ORANGE, stroke="none")
        d.arrow(x + 16, y - 6, x + 38, y - 16, ORANGE, 2)
    d.arrow_path("M 280 445 Q 330 560 400 600", RED, 5)
    d.text(338, 512, "गलन (Melting)", 22, RED, 700, "start")
    d.arrow_path("M 400 710 Q 200 720 130 450", CYAN, 5)
    d.text(40, 600, "हिमीकरण", 22, CYAN, 700, "start")
    d.text(40, 626, "(Freezing)", 19, CYAN, 600, "start")
    d.arrow_path("M 680 600 Q 750 560 800 445", RED, 5)
    d.text(780, 540, "वाष्पन / क्वथन", 22, RED, 700, "end") if False else d.text(705, 512, "वाष्पन / क्वथन", 22, RED, 700, "end")
    d.arrow_path("M 950 450 Q 900 700 680 710", CYAN, 5)
    d.text(940, 600, "संघनन", 22, CYAN, 700, "start")
    d.text(940, 626, "(Condensation)", 19, CYAN, 600, "start")
    d.arrow_path("M 300 290 Q 540 190 780 290", RED, 5)
    d.text(540, 215, "ऊर्ध्वपातन (Sublimation): ठोस → सीधे गैस", 22, RED, 700, "middle")
    d.arrow_path("M 780 370 Q 540 450 300 370", CYAN, 5)
    d.text(540, 445, "निक्षेपण (Deposition): गैस → ठोस", 22, CYAN, 700, "middle")
    d.rect(30, 775, 22, 22, fill=RED, r=4); d.text(62, 794, "ऊष्मा देने पर", 21, WHITE)
    d.rect(250, 775, 22, 22, fill=CYAN, r=4); d.text(282, 794, "ऊष्मा निकालने पर", 21, WHITE)
    rows = [["गुण", "ठोस", "द्रव", "गैस"],
            ["आकार", "निश्चित", "अनिश्चित (पात्र जैसा)", "अनिश्चित"],
            ["आयतन", "निश्चित", "निश्चित", "अनिश्चित"],
            ["कणों के बीच आकर्षण", "सबसे अधिक", "मध्यम", "सबसे कम"],
            ["संपीड्यता", "लगभग नहीं", "बहुत कम", "बहुत अधिक"]]
    y = d.table(40, 820, [310, 210, 270, 210], rows, size=22, pad=9, colors=[LIME, WHITE, WHITE, WHITE], weights=[700, 400, 400, 400])
    d.mtext(40, y + 36, "ऊर्ध्वपातज: कपूर, नैफ़्थलीन, आयोडीन, अमोनियम क्लोराइड, शुष्क बर्फ (ठोस CO_{2}) · चौथी अवस्था: प्लाज़्मा (सूर्य, तारे) · पाँचवीं: बोस-आइंस्टीन संघनित (BEC)", 21, GREY, maxw=1000)
    d.h = y + 130
    d.footer()
    return d


# ---------------------------------------------------------------- pH scale
@diagram(id="chem-ph-scale", title_hi="pH पैमाना: अम्ल, उदासीन और क्षार (उदाहरण सहित)", title_en="pH scale: acidic, neutral and basic with examples",
         caption_hi="pH 7 से कम अम्लीय, 7 उदासीन (शुद्ध जल), 7 से अधिक क्षारीय; रक्त ≈ 7.4।",
         caption_en="pH below 7 is acidic, 7 neutral (pure water), above 7 basic; blood is about 7.4.",
         topics=["chemistry-2-1"], topics_daroga=["chemistry-1-26", "chemistry-1-1"],
         keywords_hi=["pH", "पीएच", "अम्ल", "क्षार", "क्षारक", "उदासीन", "सूचक", "लिटमस", "फ़िनॉल्फ़थेलिन", "फिनोलफ्थेलिन", "मेथिल ऑरेंज", "जठर रस", "अम्लीय", "क्षारीय"],
         subjects=["chemistry"])
def ph():
    d = D(1200)
    d.header("pH पैमाना (0 – 14)", "pH = हाइड्रोजन आयन सांद्रता का माप · सोरेनसेन ने दिया")
    cols = ["#E53935", "#F4511E", "#FB8C00", "#FFB300", "#FDD835", "#C0CA33", "#7CB342", "#43A047",
            "#00897B", "#00ACC1", "#1E88E5", "#3949AB", "#5E35B1", "#6A1B9A", "#4A148C"]
    x0, w, y0 = 40, 1000 / 15, 330
    for i, c in enumerate(cols):
        d.rect(x0 + i * w, y0, w + 0.5, 90, fill=c, r=0)
        d.text(x0 + i * w + w / 2, y0 + 58, str(i), 28, WHITE if i not in (4, 5) else BG, 800, "middle")
    d.rect(x0, y0, 1000, 90, fill="none", stroke=LINE, sw=2, r=4)
    d.arrow(520, y0 - 30, 60, y0 - 30, RED, 4)
    d.text(290, y0 - 45, "← अधिक अम्लीय", 24, RED, 800, "middle")
    d.arrow(560, y0 - 30, 1020, y0 - 30, VIOLET, 4)
    d.text(790, y0 - 45, "अधिक क्षारीय →", 24, VIOLET, 800, "middle")
    d.text(540, y0 - 90, "7 = उदासीन", 26, GREEN, 800, "middle")
    ex_top = [(1.5, "जठर रस (HCl)"), (2.2, "नींबू रस"), (3, "सिरका"), (4.2, "टमाटर"), (5.5, "कॉफ़ी / अम्लीय वर्षा < 5.6")]
    ex_bot = [(6.6, "दूध"), (7, "शुद्ध जल"), (7.4, "मानव रक्त"), (8.5, "बेकिंग सोडा घोल"), (10.5, "मिल्क ऑफ़ मैग्नीशिया"), (11.5, "अमोनिया घोल"), (13.5, "NaOH (कास्टिक सोडा)")]
    for k, (p, t) in enumerate(ex_top):
        x = x0 + (p + 0.5) * w
        yy = y0 + 120 + (k % 2) * 60
        d.line(x, y0 + 90, x, yy - 22, GREY, 2)
        d.text(x, yy, t, 20, WHITE, 600, "middle")
    for k, (p, t) in enumerate(ex_bot):
        x = x0 + (p + 0.5) * w
        yy = y0 + 270 + (k % 3) * 52
        d.line(x, y0 + 90, x, yy - 22, DIM, 1.5, dash="4 4")
        d.text(x, yy, t, 20, WHITE, 600, "middle")
    rows = [["सूचक (Indicator)", "अम्ल में", "क्षार में"],
            ["लिटमस", "नीला → लाल", "लाल → नीला"],
            ["फ़िनॉल्फ़्थेलिन", "रंगहीन", "गुलाबी"],
            ["मेथिल ऑरेंज", "लाल", "पीला"],
            ["हल्दी", "पीली ही", "लाल-भूरी"]]
    y = d.table(40, 780, [400, 300, 300], rows, size=23, pad=9, colors=[LIME, RED, BLUE], weights=[700, 600, 600])
    d.mtext(40, y + 36, "मान लगभग हैं। अम्ल: खट्टे, नीला लिटमस लाल; क्षार: कड़वे, साबुन जैसे। मधुमक्खी का डंक अम्लीय (बेकिंग सोडा लगाएँ), ततैया का डंक क्षारीय।", 21, GREY, maxw=1000)
    d.h = y + 130
    d.footer()
    return d


# ---------------------------------------------------------------- periodic table first 20
@diagram(id="chem-periodic-table-20", title_hi="आवर्त सारणी: पहले 20 तत्व", title_en="Periodic table: the first 20 elements",
         caption_hi="परमाणु क्रमांक 1 (H) से 20 (Ca) तक; समूह 1 क्षार धातु, 17 हैलोजन, 18 उत्कृष्ट गैसें।",
         caption_en="Atomic numbers 1 (H) to 20 (Ca); group 1 alkali metals, 17 halogens, 18 noble gases.",
         topics=["chemistry-1-3"], topics_daroga=["chemistry-1-5", "chemistry-1-12"],
         keywords_hi=["आवर्त सारणी", "परमाणु क्रमांक", "आवर्त", "समूह", "मेंडलीफ", "मेंडलीव", "मोसले", "हैलोजन", "उत्कृष्ट गैस", "अक्रिय गैस", "क्षार धातु", "संयोजकता", "इलेक्ट्रॉनिक विन्यास"],
         subjects=["chemistry"])
def periodic():
    d = D(1240)
    d.header("आवर्त सारणी — पहले 20 तत्व", "बॉक्स: परमाणु क्रमांक, संकेत, नाम, परमाणु द्रव्यमान (लगभग)")
    E = [(1, "H", "हाइड्रोजन", "1"), (2, "He", "हीलियम", "4"), (3, "Li", "लिथियम", "7"), (4, "Be", "बेरिलियम", "9"),
         (5, "B", "बोरॉन", "11"), (6, "C", "कार्बन", "12"), (7, "N", "नाइट्रोजन", "14"), (8, "O", "ऑक्सीजन", "16"),
         (9, "F", "फ़्लोरीन", "19"), (10, "Ne", "नियॉन", "20"), (11, "Na", "सोडियम", "23"), (12, "Mg", "मैग्नीशियम", "24"),
         (13, "Al", "एल्युमिनियम", "27"), (14, "Si", "सिलिकॉन", "28"), (15, "P", "फ़ॉस्फ़ोरस", "31"), (16, "S", "सल्फ़र", "32"),
         (17, "Cl", "क्लोरीन", "35.5"), (18, "Ar", "आर्गन", "40"), (19, "K", "पोटैशियम", "39"), (20, "Ca", "कैल्शियम", "40")]
    groups = [1, 2, 13, 14, 15, 16, 17, 18]

    def pos(z):
        if z == 1: return 1, 0
        if z == 2: return 1, 7
        if z <= 10: return 2, [0, 1, 2, 3, 4, 5, 6, 7][z - 3]
        if z <= 18: return 3, z - 11
        return 4, z - 19

    def kind(z):
        if z in (3, 11, 19): return ORANGE   # alkali
        if z in (4, 12, 20): return YELLOW   # alkaline earth
        if z in (13,): return "#B0BEC5"      # post-transition metal
        if z in (5, 14): return CYAN         # metalloid
        if z in (9, 17): return GREEN        # halogen
        if z in (2, 10, 18): return VIOLET   # noble
        return BLUE                          # other non-metals (H, C, N, O, P, S)

    cw, ch, x0, y0 = 122, 150, 70, 220
    for gi, g in enumerate(groups):
        d.text(x0 + gi * cw + cw / 2, y0 - 16, f"समूह {g}", 18, GREY, 700, "middle")
    for p in range(1, 5):
        d.text(x0 - 14, y0 + (p - 1) * ch + ch / 2 + 6, f"{p}", 22, GREY, 800, "end")
    d.text(x0 - 40, y0 - 16, "आवर्त", 16, GREY, 700, "middle")
    for z, sym, nm, m in E:
        p, c = pos(z)
        x = x0 + c * cw
        y = y0 + (p - 1) * ch
        col = kind(z)
        d.rect(x + 4, y + 4, cw - 8, ch - 8, fill=CARD, stroke=col, sw=3, r=12)
        d.text(x + 16, y + 32, str(z), 20, col, 800)
        d.text(x + cw / 2, y + 82, sym, 40, WHITE, 800, "middle")
        d.text(x + cw / 2, y + 112, nm, 16 if len(nm) > 8 else 18, GREY, 600, "middle")
        d.text(x + cw / 2, y + 134, m, 16, DIM, 600, "middle")
    legend = [(ORANGE, "क्षार धातु"), (YELLOW, "क्षारीय मृदा धातु"), ("#B0BEC5", "अन्य धातु"), (CYAN, "उपधातु"),
              (BLUE, "अधातु"), (GREEN, "हैलोजन"), (VIOLET, "उत्कृष्ट गैस")]
    for i, (c, t) in enumerate(legend):
        x = 40 + (i % 4) * 255
        y = 850 + (i // 4) * 44
        d.rect(x, y, 26, 26, fill=c, r=6)
        d.text(x + 36, y + 21, t, 21, WHITE)
    d.h = 1180
    d.rect(40, 950, 1000, 180, fill=CARD2, r=14)
    d.mtext(64, 993, "• आधुनिक आवर्त नियम (मोसले): गुण परमाणु क्रमांक के आवर्ती फलन; मेंडलीफ़ ने परमाणु द्रव्यमान लिया था।\n"
                     "• आधुनिक सारणी: 18 समूह, 7 आवर्त, 118 तत्व।\n"
                     "• इलेक्ट्रॉन विन्यास उदाहरण: Na = 2, 8, 1 · Cl = 2, 8, 7 · Ca = 2, 8, 8, 2\n"
                     "• सबसे हल्का तत्व: हाइड्रोजन; सबसे अधिक विद्युत-ऋणी: फ़्लोरीन।", 22, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- atom structure
@diagram(id="chem-atom-structure", title_hi="परमाणु की संरचना: नाभिक और कोश (बोर मॉडल)", title_en="Structure of the atom: nucleus and shells (Bohr model)",
         caption_hi="नाभिक में प्रोटॉन + न्यूट्रॉन, बाहर कोशों (K, L, M) में इलेक्ट्रॉन; कोश में अधिकतम 2n² इलेक्ट्रॉन।",
         caption_en="Protons and neutrons in the nucleus, electrons in shells K, L, M; a shell holds at most 2n² electrons.",
         topics=["chemistry-1-2"], topics_daroga=["chemistry-1-2", "physics-1-16", "physics-1-41"],
         keywords_hi=["परमाणु", "प्रोटॉन", "न्यूट्रॉन", "इलेक्ट्रॉन", "नाभिक", "कोश", "बोर", "रदरफोर्ड", "चैडविक", "टॉमसन", "परमाणु क्रमांक", "द्रव्यमान संख्या", "समस्थानिक", "समभारिक"],
         subjects=["chemistry", "physics"])
def atom():
    d = D(1200)
    d.header("परमाणु की संरचना (बोर मॉडल)", "उदाहरण: सोडियम (Na) — परमाणु क्रमांक 11, द्रव्यमान संख्या 23")
    cx, cy = 330, 470
    import random
    rnd = random.Random(5)
    for k in range(23):
        a = rnd.uniform(0, 2 * math.pi)
        r = 30 * math.sqrt(rnd.uniform(0, 1))
        d.circle(cx + r * math.cos(a), cy + r * math.sin(a), 11, fill=RED if k < 11 else "#9AA4B2", stroke=BG, sw=1.5)
    shells = [(85, 2, "K"), (150, 8, "L"), (215, 1, "M")]
    for R, n, nm in shells:
        d.circle(cx, cy, R, stroke=DIM, sw=2.5)
        for k in range(n):
            a = 2 * math.pi * k / n - math.pi / 2
            d.circle(cx + R * math.cos(a), cy + R * math.sin(a), 10, fill=CYAN, stroke="none")
        d.text(cx + R * 0.72 + 6, cy - R * 0.72 - 4, nm, 24, LIME, 800)
    d.text(cx, cy + 270, "Na: 2, 8, 1", 30, WHITE, 800, "middle")
    rows = [["कण", "आवेश", "स्थान", "खोज"],
            ["प्रोटॉन (p⁺)", "+1", "नाभिक", "रदरफोर्ड"],
            ["न्यूट्रॉन (n)", "0", "नाभिक", "चैडविक (1932)"],
            ["इलेक्ट्रॉन (e⁻)", "−1", "कोश", "जे. जे. टॉमसन"]]
    d.table(600, 230, [150, 70, 90, 130], rows, size=19, pad=8, colors=[WHITE, WHITE, GREY, GREY], weights=[700, 800, 400, 400])
    d.circle(620, 470, 11, fill=RED, stroke="none"); d.text(640, 477, "प्रोटॉन", 21, WHITE)
    d.circle(760, 470, 11, fill="#9AA4B2", stroke="none"); d.text(780, 477, "न्यूट्रॉन", 21, WHITE)
    d.circle(910, 470, 10, fill=CYAN, stroke="none"); d.text(930, 477, "इलेक्ट्रॉन", 21, WHITE)
    d.rect(600, 520, 440, 230, fill=CARD, r=14)
    d.mtext(620, 560, "कोश में अधिकतम e⁻ = 2n²\nK (n=1): 2 · L (n=2): 8\nM (n=3): 18 · N (n=4): 32\nबाहरी कोश में अधिकतम 8", 22, WHITE)
    d.rect(40, 800, 1000, 220, fill=CARD2, r=14)
    d.mtext(64, 845, "• परमाणु क्रमांक (Z) = प्रोटॉन की संख्या · द्रव्यमान संख्या (A) = प्रोटॉन + न्यूट्रॉन\n"
                     "• समस्थानिक (Isotope): Z समान, A भिन्न — जैसे ¹H, ²H (ड्यूटेरियम), ³H (ट्रिटियम)\n"
                     "• समभारिक (Isobar): A समान, Z भिन्न — जैसे ⁴⁰Ar और ⁴⁰Ca\n"
                     "• रदरफोर्ड का α-कण प्रकीर्णन प्रयोग (सोने की पन्नी) → नाभिक की खोज\n"
                     "• न्यूट्रॉन सामान्य हाइड्रोजन (¹H) में नहीं होता।", 22, WHITE, maxw=960)
    d.h = 1070
    d.footer()
    return d


# ---------------------------------------------------------------- carbon allotropes
@diagram(id="chem-carbon-allotropes", title_hi="कार्बन के अपरूप: हीरा, ग्रेफ़ाइट, फ़ुलेरीन", title_en="Allotropes of carbon: diamond, graphite, fullerene",
         caption_hi="हीरा: हर C चार से जुड़ा, सबसे कठोर, विद्युत कुचालक; ग्रेफ़ाइट: परतें, सुचालक, स्नेहक; फ़ुलेरीन C₆₀ फ़ुटबॉल जैसा।",
         caption_en="Diamond: each C bonded to four, hardest, non-conductor; graphite: layers, conducts, lubricant; fullerene C₆₀ is football-shaped.",
         topics=["chemistry-3-1", "chemistry-3-3"], topics_daroga=["chemistry-1-19"],
         keywords_hi=["अपरूप", "हीरा", "ग्रेफाइट", "ग्रेफ़ाइट", "फुलेरीन", "फ़ुलेरीन", "कार्बन", "बकीबॉल", "ग्राफीन", "सबसे कठोर", "स्नेहक", "पेंसिल"],
         subjects=["chemistry"])
def allotropes():
    d = D(1120)
    d.header("कार्बन के अपरूप (Allotropes)", "एक ही तत्व, परमाणुओं की अलग व्यवस्था → अलग गुण")
    panels = [("हीरा (Diamond)", CYAN), ("ग्रेफ़ाइट (Graphite)", GREY), ("फ़ुलेरीन C_{60}", ORANGE)]
    for i, (nm, col) in enumerate(panels):
        x = 40 + i * 340
        d.rect(x, 170, 320, 600, fill=CARD, r=16)
        d.text(x + 160, 215, nm, 26, col, 800, "middle")
    # diamond: tetrahedral network projection
    cx, cy = 200, 400
    nodes = {}
    s = 62
    for i in range(-1, 2):
        for j in range(-1, 2):
            nodes[(i, j, 0)] = (cx + i * s * 1.2, cy + j * s * 1.2)
            nodes[(i, j, 1)] = (cx + i * s * 1.2 + s * 0.6, cy + j * s * 1.2 + s * 0.6)
    for (i, j, l), (x, y) in nodes.items():
        if l == 1:
            for di, dj in [(0, 0), (1, 0), (0, 1), (1, 1)]:
                k = (i + di, j + dj, 0)
                if k in nodes:
                    x2, y2 = nodes[k]
                    d.line(x, y, x2, y2, "#7FDBDB", 4)
    for (i, j, l), (x, y) in nodes.items():
        if abs(x - cx) < 150 and abs(y - cy) < 150:
            d.circle(x, y, 13 if l == 0 else 11, fill=CYAN if l == 0 else "#2C8C8C", stroke=BG, sw=2)
    # graphite: hexagonal layers
    gx, gy = 540, 300
    for layer in range(3):
        yoff = gy + layer * 120
        for k in range(3):
            hx = gx - 100 + k * 88 + (layer % 2) * 44
            pts = [(hx + 38 * math.cos(math.radians(60 * t + 30)), yoff + 20 * math.sin(math.radians(60 * t + 30))) for t in range(6)]
            d.poly(pts, stroke=LINE, sw=3)
            for p in pts:
                d.circle(p[0], p[1], 6, fill=WHITE, stroke="none")
        if layer < 2:
            for k in range(4):
                d.line(gx - 120 + k * 80, yoff + 25, gx - 120 + k * 80 + 20, yoff + 95, DIM, 2, dash="4 5")
    d.text(gx, 690, "परतें कमज़ोर बलों से जुड़ी", 19, GREY, 600, "middle")
    # fullerene (stylised sphere with pentagon pattern)
    fx, fy, R = 880, 420, 110
    d.circle(fx, fy, R, fill="#3A2A14", stroke=ORANGE, sw=3)
    pent = [(fx + 40 * math.cos(math.radians(72 * t - 90)), fy + 40 * math.sin(math.radians(72 * t - 90))) for t in range(5)]
    d.poly(pent, stroke=YELLOW, sw=3)
    for t in range(5):
        a = math.radians(72 * t - 90)
        ox, oy = fx + 40 * math.cos(a), fy + 40 * math.sin(a)
        ex, ey = fx + 80 * math.cos(a), fy + 80 * math.sin(a)
        d.line(ox, oy, ex, ey, YELLOW, 3)
        a2 = math.radians(72 * t - 90 + 36)
        d.line(ex, ey, fx + 95 * math.cos(a2 - 0.25), fy + 95 * math.sin(a2 - 0.25), YELLOW, 3)
        d.line(fx + 95 * math.cos(a2 - 0.25), fy + 95 * math.sin(a2 - 0.25), fx + 95 * math.cos(a2 + 0.25), fy + 95 * math.sin(a2 + 0.25), YELLOW, 3)
        d.line(fx + 95 * math.cos(a2 + 0.25), fy + 95 * math.sin(a2 + 0.25), fx + 80 * math.cos(a + math.radians(72)), fy + 80 * math.sin(a + math.radians(72)), YELLOW, 3)
    d.text(fx, 690, "60 C परमाणु, फ़ुटबॉल जैसा", 19, GREY, 600, "middle")
    facts = [["प्रत्येक C चार C से (चतुष्फलकीय)", "सबसे कठोर प्राकृतिक पदार्थ", "विद्युत का कुचालक", "उपयोग: काँच काटना, आभूषण"],
             ["प्रत्येक C तीन C से (षट्कोणीय परतें)", "मुलायम, चिकना — स्नेहक", "विद्युत का सुचालक", "उपयोग: पेंसिल 'लेड', इलेक्ट्रोड"],
             ["बकमिंस्टर फ़ुलेरीन / बकीबॉल", "1985 में खोज", "षट्भुज + पंचभुज वलय", "नैनो-प्रौद्योगिकी में उपयोग"]]
    for i, fl in enumerate(facts):
        x = 40 + i * 340
        d.rect(x, 790, 320, 290, fill=CARD2, r=14)
        y = 830
        for f in fl:
            y = d.mtext(x + 18, y, "• " + f, 20, WHITE, maxw=290) + 30
    d.h = 1120
    d.footer()
    return d


# ---------------------------------------------------------------- hydrocarbons
@diagram(id="chem-hydrocarbons", title_hi="हाइड्रोकार्बन: ऐल्केन, ऐल्कीन, ऐल्काइन", title_en="Hydrocarbons: alkanes, alkenes, alkynes",
         caption_hi="ऐल्केन CₙH₂ₙ₊₂ (एकल बंध), ऐल्कीन CₙH₂ₙ (द्वि-बंध), ऐल्काइन CₙH₂ₙ₋₂ (त्रि-बंध)।",
         caption_en="Alkanes CₙH₂ₙ₊₂ (single bonds), alkenes CₙH₂ₙ (double), alkynes CₙH₂ₙ₋₂ (triple).",
         topics=["chemistry-3-1", "chemistry-3-4"], topics_daroga=["chemistry-1-7", "chemistry-1-16"],
         keywords_hi=["हाइड्रोकार्बन", "मेथेन", "मीथेन", "एथेन", "एथीन", "एथिलीन", "एसिटिलीन", "एथाइन", "ऐल्केन", "एल्केन", "ऐल्कीन", "ऐल्काइन", "संतृप्त", "असंतृप्त", "LPG", "CNG", "मार्श गैस", "ब्यूटेन"],
         subjects=["chemistry"])
def hydrocarbons():
    d = D(1180)
    d.header("हाइड्रोकार्बन (केवल C और H)", "संरचना सूत्र — रेखाएँ = सहसंयोजक बंध")

    def atom(x, y, s, col):
        d.circle(x, y, 26, fill=col, stroke=BG, sw=3)
        d.text(x, y + 10, s, 26, BG, 800, "middle")

    def bond(x1, y1, x2, y2, n=1):
        dx, dy = x2 - x1, y2 - y1
        L = math.hypot(dx, dy)
        nx, ny = -dy / L, dx / L
        offs = [0] if n == 1 else ([-6, 6] if n == 2 else [-10, 0, 10])
        for o in offs:
            d.line(x1 + nx * o, y1 + ny * o, x2 + nx * o, y2 + ny * o, LINE, 4)
    panels = [("मेथेन CH_{4}", "ऐल्केन — एकल बंध", 40, 170), ("एथेन C_{2}H_{6}", "ऐल्केन — एकल बंध", 550, 170),
              ("एथीन C_{2}H_{4}", "ऐल्कीन — द्वि-बंध (C=C)", 40, 520), ("एथाइन C_{2}H_{2}", "ऐल्काइन — त्रि-बंध (C≡C)", 550, 520)]
    for nm, sub, x, y in panels:
        d.rect(x, y, 490, 330, fill=CARD, r=16)
        d.text(x + 24, y + 46, nm, 28, LIME, 800)
        d.text(x + 24, y + 78, sub, 20, GREY)
    # methane
    cx, cy = 285, 360
    for dx, dy in [(0, -90), (0, 90), (-90, 0), (90, 0)]:
        bond(cx, cy, cx + dx, cy + dy); atom(cx + dx, cy + dy, "H", WHITE)
    atom(cx, cy, "C", ORANGE)
    # ethane
    c1, c2, cy = (735, 360), (855, 360), 360
    bond(*c1, *c2)
    for c, s in ((c1, -1), (c2, 1)):
        for dx, dy in [(0, -85), (0, 85), (s * 85, 0)]:
            bond(c[0], c[1], c[0] + dx, c[1] + dy); atom(c[0] + dx, c[1] + dy, "H", WHITE)
    atom(*c1, "C", ORANGE); atom(*c2, "C", ORANGE)
    # ethene
    c1, c2 = (225, 710), (345, 710)
    bond(*c1, *c2, 2)
    for c, s in ((c1, -1), (c2, 1)):
        for ang in (150, 210) if s < 0 else (30, -30):
            hx, hy = c[0] + 85 * math.cos(math.radians(ang)), c[1] - 85 * math.sin(math.radians(ang))
            bond(c[0], c[1], hx, hy); atom(hx, hy, "H", WHITE)
    atom(*c1, "C", ORANGE); atom(*c2, "C", ORANGE)
    # ethyne
    c1, c2 = (735, 710), (855, 710)
    bond(*c1, *c2, 3)
    bond(c1[0], c1[1], c1[0] - 90, c1[1]); atom(c1[0] - 90, c1[1], "H", WHITE)
    bond(c2[0], c2[1], c2[0] + 90, c2[1]); atom(c2[0] + 90, c2[1], "H", WHITE)
    atom(*c1, "C", ORANGE); atom(*c2, "C", ORANGE)
    rows = [["वर्ग", "सामान्य सूत्र", "प्रकृति", "उदाहरण/उपयोग"],
            ["ऐल्केन", "CₙH₂ₙ₊₂", "संतृप्त", "मेथेन: CNG, मार्श गैस, बायोगैस"],
            ["ऐल्कीन", "CₙH₂ₙ", "असंतृप्त", "एथीन (एथिलीन): फल पकाना"],
            ["ऐल्काइन", "CₙH₂ₙ₋₂", "असंतृप्त", "एथाइन (एसिटिलीन): वेल्डिंग"]]
    y = d.table(40, 870, [180, 210, 190, 420], rows, size=22, pad=9, colors=[LIME, WHITE, GREY, WHITE], weights=[700, 700, 400, 400])
    d.text(40, y + 38, "LPG का मुख्य घटक: ब्यूटेन (+ प्रोपेन); गंध के लिए एथिल मरकैप्टन मिलाते हैं", 21, GREY)
    d.h = y + 100
    d.footer()
    return d


# ---------------------------------------------------------------- reactivity series
@diagram(id="chem-reactivity-series", title_hi="धातुओं की सक्रियता श्रेणी", title_en="Reactivity series of metals",
         caption_hi="K > Na > Ca > Mg > Al > Zn > Fe > Pb > [H] > Cu > Hg > Ag > Au; ऊपर वाली धातु नीचे वाली को लवण से हटाती है।",
         caption_en="K > Na > Ca > Mg > Al > Zn > Fe > Pb > [H] > Cu > Hg > Ag > Au; a higher metal displaces a lower one.",
         topics=["chemistry-4-1", "chemistry-5-2"], topics_daroga=["chemistry-1-3", "chemistry-1-6"],
         keywords_hi=["सक्रियता श्रेणी", "सक्रिय", "विस्थापन", "पोटैशियम", "सोडियम", "किरोसिन", "मिट्टी का तेल", "उत्कृष्ट धातु", "सोना", "प्लेटिनम", "धातु"],
         subjects=["chemistry"])
def reactivity():
    d = D(1200)
    d.header("धातुओं की सक्रियता श्रेणी", "ऊपर से नीचे: सक्रियता घटती है")
    metals = [("K", "पोटैशियम"), ("Na", "सोडियम"), ("Ca", "कैल्शियम"), ("Mg", "मैग्नीशियम"), ("Al", "एल्युमिनियम"),
              ("Zn", "जस्ता (ज़िंक)"), ("Fe", "लोहा"), ("Pb", "सीसा"), ("H", "हाइड्रोजन (तुलना हेतु)"), ("Cu", "ताँबा"),
              ("Hg", "पारा"), ("Ag", "चाँदी"), ("Au", "सोना")]
    y0 = 170
    for i, (sym, nm) in enumerate(metals):
        y = y0 + i * 66
        t = i / (len(metals) - 1)
        w = 520 - t * 300
        col = RED if i < 3 else (ORANGE if i < 8 else (DIM if sym == "H" else YELLOW))
        d.rect(40, y, w, 56, fill=col, r=12, opacity=0.9 if sym != "H" else 0.6)
        d.text(64, y + 39, sym, 28, BG, 800)
        d.text(130, y + 38, nm, 22, BG, 700)
    d.arrow(600, 200, 600, 1000, LIME, 5)
    d.text(580, 600, "सक्रियता घटती है", 24, LIME, 800, "middle", rot=-90)
    notes = [("बहुत सक्रिय (K, Na, Ca)", "ठंडे जल से तेज़ अभिक्रिया; K, Na को केरोसिन (मिट्टी के तेल) में रखते हैं", RED),
             ("मध्यम (Mg से Pb)", "तनु अम्ल से H_{2} गैस निकालती हैं", ORANGE),
             ("हाइड्रोजन से नीचे (Cu, Hg, Ag, Au)", "तनु अम्ल से H_{2} नहीं निकालतीं; Au, Pt उत्कृष्ट धातुएँ — संक्षारण नहीं", YELLOW)]
    y = 200
    for t, s, c in notes:
        _, _, _, h = d.label_box(660, y, 380, t, 23, CARD, c, 800, sub=s, subsize=20, subcolor=WHITE, anchor="start")
        y += h + 20
    d.rect(660, y + 10, 380, 230, fill=CARD2, r=14)
    d.mtext(680, y + 50, "विस्थापन अभिक्रिया:\nFe + CuSO_{4} → FeSO_{4} + Cu\n(लोहा, ताँबे को हटाता है — नीला घोल हरा होता है)", 21, WHITE, maxw=340)
    d.h = 1120
    d.footer("प्लेटिनम (Pt) सोने से भी कम सक्रिय · कमरे के ताप पर द्रव धातु: पारा")
    return d


# ---------------------------------------------------------------- common names
@diagram(id="chem-common-names-formulae", title_hi="सामान्य नाम और रासायनिक सूत्र", title_en="Common names and chemical formulae",
         caption_hi="बेकिंग सोडा NaHCO₃, धावन सोडा Na₂CO₃·10H₂O, विरंजक चूर्ण CaOCl₂, प्लास्टर ऑफ़ पेरिस CaSO₄·½H₂O।",
         caption_en="Baking soda NaHCO₃, washing soda Na₂CO₃·10H₂O, bleaching powder CaOCl₂, plaster of Paris CaSO₄·½H₂O.",
         topics=["chemistry-2-3", "chemistry-2-2"], topics_daroga=["chemistry-1-15", "chemistry-1-4", "chemistry-1-24"],
         keywords_hi=["बेकिंग सोडा", "खाने का सोडा", "धोने का सोडा", "धावन सोडा", "विरंजक चूर्ण", "ब्लीचिंग पाउडर", "प्लास्टर ऑफ पेरिस", "जिप्सम", "बिना बुझा चूना", "बुझा चूना", "नीला थोथा", "हरा कसीस", "लाफिंग गैस", "शुष्क बर्फ", "कास्टिक सोडा", "नौसादर", "रासायनिक सूत्र", "सूत्र"],
         subjects=["chemistry"])
def common_names():
    d = D(1300)
    d.header("सामान्य नाम ↔ रासायनिक सूत्र", "परीक्षा में बार-बार पूछे जाने वाले यौगिक")
    rows = [["सामान्य नाम", "रासायनिक नाम", "सूत्र"],
            ["खाने का सोडा (बेकिंग सोडा)", "सोडियम बाइकार्बोनेट", "NaHCO_{3}"],
            ["धोने का सोडा", "सोडियम कार्बोनेट (दशजलीय)", "Na_{2}CO_{3}·10H_{2}O"],
            ["कास्टिक सोडा", "सोडियम हाइड्रॉक्साइड", "NaOH"],
            ["साधारण नमक", "सोडियम क्लोराइड", "NaCl"],
            ["विरंजक चूर्ण (ब्लीचिंग पाउडर)", "कैल्शियम ऑक्सीक्लोराइड", "CaOCl_{2}"],
            ["प्लास्टर ऑफ़ पेरिस", "कैल्शियम सल्फेट अर्धहाइड्रेट", "CaSO_{4}·½H_{2}O"],
            ["जिप्सम", "कैल्शियम सल्फेट डाइहाइड्रेट", "CaSO_{4}·2H_{2}O"],
            ["बिना बुझा चूना", "कैल्शियम ऑक्साइड", "CaO"],
            ["बुझा चूना", "कैल्शियम हाइड्रॉक्साइड", "Ca(OH)_{2}"],
            ["चूना पत्थर / संगमरमर", "कैल्शियम कार्बोनेट", "CaCO_{3}"],
            ["नीला थोथा", "कॉपर सल्फेट पंचहाइड्रेट", "CuSO_{4}·5H_{2}O"],
            ["हरा कसीस", "फ़ेरस सल्फेट", "FeSO_{4}·7H_{2}O"],
            ["नौसादर", "अमोनियम क्लोराइड", "NH_{4}Cl"],
            ["हँसाने वाली गैस (लाफ़िंग गैस)", "नाइट्रस ऑक्साइड", "N_{2}O"],
            ["शुष्क बर्फ (ड्राई आइस)", "ठोस कार्बन डाइऑक्साइड", "CO_{2} (ठोस)"],
            ["फिटकरी", "पोटैश ऐलम", "K_{2}SO_{4}·Al_{2}(SO_{4})_{3}·24H_{2}O"]]
    y = d.table(40, 170, [380, 330, 290], rows, size=22, pad=9, colors=[LIME, WHITE, YELLOW], weights=[700, 400, 700])
    d.h = y + 70
    d.footer()
    return d


# ---------------------------------------------------------------- alloys
@diagram(id="chem-alloys", title_hi="प्रमुख मिश्रधातुएँ और उनके घटक", title_en="Important alloys and their components",
         caption_hi="पीतल = ताँबा + जस्ता; काँसा = ताँबा + टिन; स्टेनलेस स्टील = लोहा + क्रोमियम + निकेल + कार्बन।",
         caption_en="Brass = copper + zinc; bronze = copper + tin; stainless steel = iron + chromium + nickel + carbon.",
         topics=["chemistry-4-3"], topics_daroga=["chemistry-1-23"],
         keywords_hi=["मिश्रधातु", "मिश्र धातु", "पीतल", "काँसा", "कांसा", "स्टेनलेस", "सोल्डर", "टाँका", "जर्मन सिल्वर", "ड्यूरालुमिन", "अमलगम", "गन मेटल", "इस्पात", "स्टील"],
         subjects=["chemistry"])
def alloys():
    d = D(1100)
    d.header("मिश्रधातुएँ (Alloys)", "दो या अधिक धातुओं (या धातु + अधातु) का समांगी मिश्रण")
    rows = [["मिश्रधातु", "घटक", "उपयोग"],
            ["पीतल (Brass)", "ताँबा + जस्ता", "बर्तन, वाद्य यंत्र"],
            ["काँसा (Bronze)", "ताँबा + टिन", "मूर्तियाँ, पदक, सिक्के"],
            ["स्टेनलेस स्टील", "लोहा + क्रोमियम + निकेल + कार्बन", "बर्तन, सर्जिकल उपकरण; जंग नहीं"],
            ["सोल्डर (टाँका)", "सीसा + टिन", "तार जोड़ना (कम गलनांक)"],
            ["जर्मन सिल्वर", "ताँबा + जस्ता + निकेल", "बर्तन, आभूषण (चाँदी नहीं होती)"],
            ["ड्यूरालुमिन", "एल्युमिनियम + ताँबा + मैग्नीशियम + मैंगनीज़", "विमान के ढाँचे (हल्का, मज़बूत)"],
            ["गन मेटल", "ताँबा + टिन + जस्ता", "बंदूक, गियर, बेयरिंग"],
            ["अमलगम", "पारा + कोई अन्य धातु", "दाँत भरना (सिल्वर अमलगम)"],
            ["इस्पात (Steel)", "लोहा + कार्बन (कम मात्रा)", "भवन निर्माण, मशीनें"]]
    y = d.table(40, 170, [250, 420, 330], rows, size=22, pad=10, colors=[LIME, WHITE, GREY], weights=[700, 600, 400])
    d.rect(40, y + 30, 1000, 140, fill=CARD, r=14)
    d.mtext(64, y + 72, "• 24 कैरेट = शुद्ध सोना; 22 कैरेट आभूषणों में सोना + ताँबा/चाँदी।\n"
                        "• मिश्रधातु का गलनांक प्रायः घटक धातुओं से कम और कठोरता अधिक होती है।", 22, WHITE, maxw=960)
    d.h = y + 230
    d.footer()
    return d


# ---------------------------------------------------------------- separation methods
@diagram(id="chem-separation-methods", title_hi="मिश्रणों के पृथक्करण की विधियाँ", title_en="Methods of separating mixtures",
         caption_hi="आसवन, प्रभाजी आसवन, क्रोमैटोग्राफ़ी, ऊर्ध्वपातन, अपकेंद्रण, क्रिस्टलीकरण — किससे क्या अलग होता है।",
         caption_en="Distillation, fractional distillation, chromatography, sublimation, centrifugation, crystallisation — what each separates.",
         topics=["chemistry-1-5", "chemistry-1-6"], topics_daroga=["chemistry-1-20"],
         keywords_hi=["पृथक्करण", "आसवन", "प्रभाजी आसवन", "क्रोमैटोग्राफी", "क्रोमैटोग्राफ़ी", "अपकेंद्रण", "क्रिस्टलीकरण", "निस्यंदन", "छानना", "ऊर्ध्वपातन", "पृथक्कारी कीप", "मिश्रण", "कोलॉइड", "विलयन", "निलंबन"],
         subjects=["chemistry"])
def separation():
    d = D(1240)
    d.header("मिश्रणों का पृथक्करण", "विधि चुनें: घटकों के किस गुण में अंतर है?")
    rows = [["विधि", "आधार", "उदाहरण"],
            ["निस्यंदन (Filtration)", "अघुलनशील ठोस को द्रव से", "चाय पत्ती छानना, मटमैला जल"],
            ["वाष्पीकरण", "घुला ठोस, द्रव उड़ा दें", "समुद्र जल से नमक"],
            ["आसवन (Distillation)", "क्वथनांक में बड़ा अंतर", "जल से नमक-रहित शुद्ध जल"],
            ["प्रभाजी आसवन", "क्वथनांक में कम अंतर", "पेट्रोलियम के अंश, वायु से गैसें"],
            ["ऊर्ध्वपातन", "एक घटक ऊर्ध्वपातज", "नमक + कपूर / अमोनियम क्लोराइड"],
            ["क्रोमैटोग्राफ़ी", "अवशोषण/घुलनशीलता का अंतर", "स्याही के रंग, रक्त में ड्रग्स"],
            ["अपकेंद्रण (Centrifugation)", "घनत्व अंतर, तेज़ घुमाव", "दूध से क्रीम, रक्त-जाँच"],
            ["पृथक्कारी कीप", "न मिलने वाले द्रव", "तेल + जल"],
            ["क्रिस्टलीकरण", "शुद्ध ठोस क्रिस्टल", "फिटकरी/चीनी शुद्ध करना"],
            ["चुंबकीय पृथक्करण", "चुंबकीय गुण", "लोहे का बुरादा + रेत"]]
    y = d.table(40, 170, [330, 330, 340], rows, size=22, pad=10, colors=[LIME, WHITE, GREY], weights=[700, 400, 400])
    rows2 = [["", "विलयन", "कोलॉइड", "निलंबन"],
             ["कण आकार", "सबसे छोटे", "मध्यम", "बड़े"],
             ["टिंडल प्रभाव", "नहीं", "हाँ", "हाँ"],
             ["उदाहरण", "नमक-जल, चीनी-जल", "दूध, धुआँ, कोहरा", "कीचड़-जल, चॉक-जल"]]
    y = d.table(40, y + 30, [220, 260, 260, 260], rows2, size=22, pad=9, hfill=CYAN, colors=[LIME, WHITE, WHITE, WHITE], weights=[700, 400, 400, 400])
    d.h = y + 70
    d.footer()
    return d
