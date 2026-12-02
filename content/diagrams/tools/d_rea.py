from lib import *
import math


@diagram(id="rea-clock-angles", title_hi="घड़ी: सुइयों के बीच कोण और दर्पण प्रतिबिंब", title_en="Clock: angle between hands and mirror image",
         caption_hi="कोण θ = |30H − 5.5M|; मिनट सुई 6°/मिनट, घंटा सुई 0.5°/मिनट; दर्पण समय = 11:60 − दिया समय।",
         caption_en="Angle θ = |30H − 5.5M|; minute hand 6°/min, hour hand 0.5°/min; mirror time = 11:60 − given time.",
         topics=[], topics_daroga=["reasoning-1-23", "reasoning-1-30", "reasoning-1-31", "reasoning-1-32"],
         keywords_hi=["घड़ी", "सुइयाँ", "सुई", "घंटे की सुई", "मिनट की सुई", "कोण", "दर्पण में", "समकोण बनाती", "संपाती", "विपरीत दिशा", "बजकर"],
         subjects=["reasoning", "maths"])
def clock():
    d = D(1250)
    d.header("घड़ी (Clock) — कोण के प्रश्न", "उदाहरण: 3:40 पर सुइयों के बीच कोण")
    cx, cy, R = 300, 440, 230
    d.circle(cx, cy, R, fill=CARD, stroke=WHITE, sw=5)
    for k in range(60):
        a = math.radians(k * 6 - 90)
        r1 = R - (22 if k % 5 == 0 else 10)
        d.line(cx + r1 * math.cos(a), cy + r1 * math.sin(a), cx + (R - 4) * math.cos(a), cy + (R - 4) * math.sin(a), WHITE if k % 5 == 0 else DIM, 3 if k % 5 == 0 else 1.5)
    for h in range(1, 13):
        a = math.radians(h * 30 - 90)
        d.text(cx + (R - 50) * math.cos(a), cy + (R - 50) * math.sin(a) + 10, str(h), 28, WHITE, 800, "middle")
    H, M = 3, 40
    ah = math.radians((H % 12) * 30 + 0.5 * M - 90)
    am = math.radians(6 * M - 90)
    d.path(f"M {cx} {cy} L {cx+70*math.cos(am):.1f} {cy+70*math.sin(am):.1f} A 70 70 0 0 0 {cx+70*math.cos(ah):.1f} {cy+70*math.sin(ah):.1f} Z", fill=LIME, stroke="none", opacity=0.35)
    d.line(cx, cy, cx + 120 * math.cos(ah), cy + 120 * math.sin(ah), ORANGE, 10)
    d.line(cx, cy, cx + 190 * math.cos(am), cy + 190 * math.sin(am), CYAN, 6)
    d.circle(cx, cy, 10, fill=WHITE, stroke="none")
    d.text(cx - 40, cy + 120, "130°", 30, LIME, 800, "middle")
    d.rect(580, 190, 460, 470, fill=CARD, r=16)
    d.text(600, 235, "सूत्र", 26, LIME, 800)
    d.text(810, 295, "θ = |30H − 5.5M|", 34, WHITE, 800, "middle")
    d.mtext(600, 350, "3:40 → |30×3 − 5.5×40|\n= |90 − 220| = 130°\n\n• मिनट सुई: 6° प्रति मिनट\n• घंटा सुई: 0.5° प्रति मिनट\n• दो अंकों के बीच: 30°\n• कोण 180° से अधिक आए\n  तो 360° में से घटाएँ", 22, WHITE, maxw=420)
    rows = [["स्थिति", "12 घंटे में", "24 घंटे (1 दिन) में"],
            ["सुइयाँ संपाती (0°)", "11 बार", "22 बार"],
            ["विपरीत / सीधी रेखा (180°)", "11 बार", "22 बार"],
            ["समकोण (90°)", "22 बार", "44 बार"],
            ["सीधी रेखा (0° या 180°)", "22 बार", "44 बार"]]
    y = d.table(40, 700, [440, 260, 300], rows, size=22, pad=9, colors=[WHITE, LIME, LIME], weights=[600, 800, 800])
    d.rect(40, y + 25, 1000, 150, fill=CARD2, r=14)
    d.mtext(64, y + 68, "दर्पण प्रतिबिंब: 11:60 में से घटाएँ → 3:40 का दर्पण समय = 8:20\n"
                        "(11:00 और 12:59 के बीच के समय को 23:60 में से घटाएँ) · सुइयाँ हर 65⁵⁄₁₁ मिनट में मिलती हैं", 21, WHITE, maxw=960)
    d.h = y + 240
    d.footer()
    return d


@diagram(id="rea-direction-compass", title_hi="दिशा ज्ञान: 8 दिशाएँ, मुड़ना और छाया", title_en="Directions: 8 directions, turns and shadows",
         caption_hi="दाएँ मुड़ना = घड़ी की दिशा में 90°; सुबह छाया पश्चिम में, शाम को पूर्व में; ईशान, आग्नेय, नैऋत्य, वायव्य।",
         caption_en="Right turn = 90° clockwise; morning shadow falls west, evening shadow east; NE, SE, SW, NW names.",
         topics=[], topics_daroga=["reasoning-1-9", "reasoning-1-33", "reasoning-1-31"],
         keywords_hi=["दिशा", "उत्तर", "दक्षिण", "पूर्व", "पश्चिम", "उत्तर-पूर्व", "दक्षिण-पश्चिम", "बाएँ मुड़", "दाएँ मुड़", "बाएं मुड़", "दाएं मुड़", "छाया", "सूर्योदय", "ईशान", "आग्नेय", "नैऋत्य", "वायव्य", "चलता है"],
         subjects=["reasoning"])
def compass():
    d = D(1240)
    d.header("दिशा ज्ञान (Direction Sense)", "मानचित्र नियम: ऊपर उत्तर, दाएँ पूर्व")
    cx, cy, R = 330, 470, 250
    d.circle(cx, cy, R, fill=CARD, stroke=DIM, sw=3)
    dirs = [(0, "उत्तर (N)", LIME, 30), (90, "पूर्व (E)", ORANGE, 30), (180, "दक्षिण (S)", CYAN, 30), (270, "पश्चिम (W)", PINK, 30),
            (45, "उत्तर-पूर्व · ईशान", WHITE, 19), (135, "दक्षिण-पूर्व · आग्नेय", WHITE, 19), (225, "दक्षिण-पश्चिम · नैऋत्य", WHITE, 19), (315, "उत्तर-पश्चिम · वायव्य", WHITE, 19)]
    for ang, t, col, sz in dirs:
        a = math.radians(ang - 90)
        main = ang % 90 == 0
        L = R - 20 if main else R - 70
        d.poly([(cx + L * math.cos(a), cy + L * math.sin(a)), (cx + 18 * math.cos(a + 1.57), cy + 18 * math.sin(a + 1.57)),
                (cx + 18 * math.cos(a - 1.57), cy + 18 * math.sin(a - 1.57))], fill=col if main else DIM, stroke=BG, sw=2, opacity=1 if main else 0.8)
        tx, ty = cx + (R + 40) * math.cos(a), cy + (R + 40) * math.sin(a) + 9
        anchor = "middle" if ang in (0, 180) else ("end" if ang == 90 else "start")
        if ang == 90:
            tx, ty = cx + R - 10, cy - 30
        if ang == 270:
            tx, ty = cx - R + 10, cy - 30
        if not main:
            tx, ty = cx + (R - 40) * math.cos(a) + (20 if 0 < ang < 180 else -20), cy + (R - 40) * math.sin(a) + (30 if ang in (135, 225) else -14)
        d.text(tx, ty, t, sz, col, 800, anchor)
    d.circle(cx, cy, 12, fill=WHITE, stroke="none")
    d.arrow_path(f"M {cx+60} {cy+150} A 160 160 0 0 1 {cx-60} {cy+150}", LIME, 4)
    d.text(cx, cy + 205, "घड़ी की दिशा = दाएँ मुड़ना", 17, LIME, 700, "middle")
    d.rect(660, 180, 380, 560, fill=CARD2, r=16)
    d.text(680, 225, "याद रखें", 26, LIME, 800)
    d.mtext(680, 275, "• दाएँ मुड़ना = 90° घड़ी की दिशा में\n• बाएँ मुड़ना = 90° घड़ी की उल्टी दिशा में\n"
                      "• उत्तर की ओर मुँह: दायाँ हाथ पूर्व\n• दक्षिण की ओर मुँह: दायाँ हाथ पश्चिम\n\n"
                      "• सूर्योदय पूर्व में → सुबह छाया पश्चिम की ओर\n• शाम को छाया पूर्व की ओर\n• दोपहर 12 बजे लगभग छाया नहीं\n\n"
                      "• न्यूनतम दूरी: पाइथागोरस\n  √(पूर्व-पश्चिम² + उत्तर-दक्षिण²)", 21, WHITE, maxw=350)
    d.rect(40, 790, 1000, 400, fill=CARD, r=16)
    d.text(64, 835, "हल किया उदाहरण", 25, LIME, 800)
    d.mtext(64, 875, "राम 4 km उत्तर चला, फिर दाएँ मुड़कर 3 km चला। अब वह आरंभ बिंदु से कितनी दूर और किस दिशा में है?", 22, WHITE, maxw=600)
    ox, oy, s = 820, 1120, 55
    d.circle(ox, oy, 8, fill=WHITE, stroke="none"); d.text(ox - 14, oy + 6, "आरंभ", 18, GREY, 600, "end")
    d.arrow(ox, oy, ox, oy - 4 * s, CYAN, 5); d.text(ox - 12, oy - 2 * s, "4 km उत्तर", 19, CYAN, 700, "end")
    d.arrow(ox, oy - 4 * s, ox + 3 * s, oy - 4 * s, ORANGE, 5); d.text(ox + 1.5 * s, oy - 4 * s - 12, "3 km", 19, ORANGE, 700, "middle")
    d.line(ox, oy, ox + 3 * s, oy - 4 * s, LIME, 3, dash="8 6")
    d.text(ox + 2.0 * s, oy - 1.4 * s, "5 km", 22, LIME, 800)
    d.mtext(64, 1000, "दाएँ मुड़ा → अब पूर्व की ओर।\nदूरी = √(4² + 3²) = √25 = 5 km\nदिशा: उत्तर-पूर्व (ईशान)", 23, LIME, 700)
    d.footer()
    return d


@diagram(id="rea-venn-diagrams", title_hi="वेन आरेख: संबंधों के 6 सामान्य प्रकार", title_en="Venn diagrams: six common relationship types",
         caption_hi="एक के अंदर दूसरा, सभी अलग, दो अलग पर एक बड़े में, आंशिक प्रतिच्छेद — उदाहरण सहित पहचानें।",
         caption_en="Inside one another, all separate, two separate inside a larger one, partial overlap — identify with examples.",
         topics=[], topics_daroga=["reasoning-1-34", "reasoning-1-5"],
         keywords_hi=["वेन आरेख", "वेन", "आरेख", "संबंध दर्शाता", "सर्वोत्तम ढंग", "सबसे अच्छा दर्शाता", "वर्ग", "सम्बन्ध"],
         subjects=["reasoning"])
def venn():
    d = D(1260)
    d.header("वेन आरेख (Venn Diagram)", "सही आकृति चुनने के लिए पहले संबंध पहचानें")
    panels = [("1. एक के अंदर दूसरा", "पटना, बिहार, भारत", "nested"),
              ("2. तीनों अलग-अलग", "पेन, मेज़, केला", "sep3"),
              ("3. दो अलग, दोनों एक बड़े में", "पुरुष, महिला, मनुष्य", "two_in"),
              ("4. आंशिक प्रतिच्छेद (दो)", "शिक्षक, गायक", "overlap2"),
              ("5. दो अलग, तीसरा दोनों को काटे", "पुरुष, महिला, डॉक्टर", "two_cut"),
              ("6. एक अंदर, तीसरा दोनों को काटे", "माँ ⊂ महिला, डॉक्टर", "nest_cut")]
    for i, (t, ex, kind) in enumerate(panels):
        x = 40 + (i % 2) * 510
        y = 170 + (i // 2) * 340
        d.rect(x, y, 490, 320, fill=CARD, r=16)
        d.text(x + 20, y + 40, t, 23, LIME, 800)
        d.text(x + 20, y + 300, "उदा.: " + ex, 20, GREY, 600)
        cx, cy = x + 245, y + 160
        S = dict(fill="none", sw=3)
        if kind == "nested":
            d.circle(cx, cy, 105, stroke=CYAN, **S); d.circle(cx, cy + 25, 70, stroke=ORANGE, **S); d.circle(cx, cy + 50, 38, stroke=PINK, **S)
            d.text(cx, cy - 75, "भारत", 18, CYAN, 700, "middle"); d.text(cx, cy - 10, "बिहार", 18, ORANGE, 700, "middle"); d.text(cx, cy + 57, "पटना", 18, PINK, 700, "middle")
        elif kind == "sep3":
            for k, (col, lb) in enumerate([(CYAN, "पेन"), (ORANGE, "मेज़"), (PINK, "केला")]):
                d.circle(cx - 140 + k * 140, cy, 55, stroke=col, **S); d.text(cx - 140 + k * 140, cy + 7, lb, 19, col, 700, "middle")
        elif kind == "two_in":
            d.ellipse(cx, cy, 190, 105, stroke=CYAN, **S); d.text(cx, cy - 75, "मनुष्य", 18, CYAN, 700, "middle")
            d.circle(cx - 70, cy + 10, 55, stroke=ORANGE, **S); d.text(cx - 70, cy + 17, "पुरुष", 18, ORANGE, 700, "middle")
            d.circle(cx + 70, cy + 10, 55, stroke=PINK, **S); d.text(cx + 70, cy + 17, "महिला", 18, PINK, 700, "middle")
        elif kind == "overlap2":
            d.circle(cx - 55, cy, 85, stroke=CYAN, **S); d.circle(cx + 55, cy, 85, stroke=ORANGE, **S)
            d.text(cx - 85, cy + 7, "शिक्षक", 18, CYAN, 700, "middle"); d.text(cx + 85, cy + 7, "गायक", 18, ORANGE, 700, "middle")
        elif kind == "two_cut":
            d.circle(cx - 95, cy, 70, stroke=CYAN, **S); d.circle(cx + 95, cy, 70, stroke=PINK, **S)
            d.ellipse(cx, cy, 120, 45, stroke=YELLOW, **S)
            d.text(cx - 125, cy - 30, "पुरुष", 18, CYAN, 700, "middle"); d.text(cx + 125, cy - 30, "महिला", 18, PINK, 700, "middle"); d.text(cx, cy + 7, "डॉक्टर", 18, YELLOW, 700, "middle")
        else:
            d.circle(cx - 50, cy, 105, stroke=PINK, **S); d.circle(cx - 70, cy + 20, 50, stroke=ORANGE, **S)
            d.ellipse(cx + 40, cy + 10, 130, 45, stroke=YELLOW, **S)
            d.text(cx - 100, cy - 70, "महिला", 18, PINK, 700, "middle"); d.text(cx - 103, cy + 33, "माँ", 18, ORANGE, 700, "middle"); d.text(cx + 115, cy + 17, "डॉक्टर", 18, YELLOW, 700, "middle")
    d.h = 1290
    d.footer("नियम: पूरा समूह दूसरे में शामिल → अंदर; कोई सदस्य साझा नहीं → अलग; कुछ साझा → आंशिक प्रतिच्छेद")
    return d


@diagram(id="rea-dice-cube", title_hi="पासा और घन: विपरीत फलक और रंगे घन की गिनती", title_en="Dice and cube: opposite faces and painted-cube counting",
         caption_hi="मानक पासे में विपरीत फलकों का योग 7; n×n×n रंगे घन में 3 फलक रंगे = 8, 2 फलक = 12(n−2), 1 फलक = 6(n−2)², कोई नहीं = (n−2)³।",
         caption_en="On a standard die opposite faces add to 7; for an n×n×n painted cube: 3 faces = 8, 2 faces = 12(n−2), 1 face = 6(n−2)², none = (n−2)³.",
         topics=[], topics_daroga=["reasoning-1-10", "reasoning-1-17"],
         keywords_hi=["पासा", "पासे", "घन", "फलक", "विपरीत फलक", "रंगा", "रंगे", "छोटे घन", "टुकड़े", "सतह", "विपरीत"],
         subjects=["reasoning"])
def dice():
    d = D(1240)
    d.header("पासा (Dice) और घन (Cube)", "मानक पासा: 1–6, 2–5, 3–4 आमने-सामने (योग 7)")
    s, x0, y0 = 110, 120, 200
    net = {(1, 0): "2", (0, 1): "3", (1, 1): "1", (2, 1): "4", (3, 1): "6", (1, 2): "5"}
    cols = {"1": LIME, "6": LIME, "2": CYAN, "5": CYAN, "3": ORANGE, "4": ORANGE}
    for (c, r), v in net.items():
        d.rect(x0 + c * s, y0 + r * s, s, s, fill=CARD, stroke=cols[v], sw=3, r=6)
        d.text(x0 + c * s + s / 2, y0 + r * s + s / 2 + 18, v, 50, cols[v], 800, "middle")
    d.text(x0 + 2 * s, y0 + 3 * s + 50, "खुला पासा (जाल) — एक ही रंग = विपरीत फलक", 21, WHITE, 700, "middle")
    d.mtext(620, 230, "जाल में विपरीत फलक पहचानें:\n• एक पंक्ति में बीच के एक खाने को\n  छोड़कर आने वाले खाने विपरीत\n  (3–4, 1–6, 2–5)\n• सटे हुए खाने कभी विपरीत नहीं\n\nदो स्थितियों में एक फलक\nसमान हो तो बाकी फलकों को\nउसी क्रम से मिलाएँ", 21, WHITE, maxw=420)
    # painted cube 4x4x4
    cx, cy, a = 230, 820, 55
    n = 4
    dx, dy = a * 0.5, -a * 0.45
    for i in range(n):
        for j in range(n):
            x = cx + j * a; y = cy + i * a
            kind = (i in (0, n - 1)) + (j in (n - 1,))
            col = {0: "#2E4566"}.get(0)
            d.rect(x, y, a, a, fill="#2E4566", stroke=BG, sw=2, r=0)
    for i in range(n):
        for j in range(n):
            x = cx + j * a + i * dx; y = cy - (n - i) * (-dy) + 0
            d.poly([(cx + j * a + i * dx, cy + i * dy), (cx + (j + 1) * a + i * dx, cy + i * dy), (cx + (j + 1) * a + (i + 1) * dx, cy + (i + 1) * dy), (cx + j * a + (i + 1) * dx, cy + (i + 1) * dy)], fill="#3D5A80", stroke=BG, sw=2)
            d.poly([(cx + n * a + i * dx, cy + j * a + i * dy), (cx + n * a + (i + 1) * dx, cy + j * a + (i + 1) * dy), (cx + n * a + (i + 1) * dx, cy + (j + 1) * a + (i + 1) * dy), (cx + n * a + i * dx, cy + (j + 1) * a + i * dy)], fill="#1E2F48", stroke=BG, sw=2)
    # mark corner, edge, face-centre on front face
    d.circle(cx + a / 2, cy + a / 2, 12, fill=RED, stroke="none")
    d.circle(cx + 1.5 * a, cy + a / 2, 12, fill=ORANGE, stroke="none")
    d.circle(cx + 1.5 * a, cy + 1.5 * a, 12, fill=YELLOW, stroke="none")
    d.text(cx + 2 * a, cy + n * a + 45, "4 × 4 × 4 = 64 छोटे घन (बाहर से रंगा)", 21, WHITE, 700, "middle")
    rows = [["रंगे फलक", "सूत्र", "n = 4"],
            ["3 फलक (कोने) ●", "8", "8"],
            ["2 फलक (किनारे) ●", "12 (n − 2)", "24"],
            ["1 फलक (सतह के बीच) ●", "6 (n − 2)²", "24"],
            ["कोई नहीं (अंदर)", "(n − 2)³", "8"],
            ["कुल", "n³", "64"]]
    d.table(560, 700, [230, 140, 110], rows, size=21, pad=9, colors=[WHITE, LIME, YELLOW], weights=[600, 800, 800])
    d.circle(578, 790, 0.1, fill=BG)
    d.h = 1180
    d.footer("चित्र: लाल = कोना (3 फलक) · नारंगी = किनारा (2 फलक) · पीला = सतह का बीच (1 फलक)")
    return d


@diagram(id="rea-blood-relations", title_hi="रक्त संबंध: पारिवारिक वृक्ष के चिह्न और रिश्तों के नाम", title_en="Blood relations: family-tree symbols and relation names",
         caption_hi="+ पुरुष, − महिला, = पति-पत्नी, खड़ी रेखा पीढ़ी; पिता का भाई चाचा, माँ का भाई मामा, पिता की बहन बुआ।",
         caption_en="+ male, − female, = married couple, vertical line for generation; father's brother chacha, mother's brother mama.",
         topics=[], topics_daroga=["reasoning-1-4"],
         keywords_hi=["रक्त संबंध", "संबंध है", "का पिता", "की माँ", "का भाई", "की बहन", "चाचा", "मामा", "बुआ", "मौसी", "दादा", "नाना", "भतीजा", "भांजा", "भाभी", "जीजा", "साला"],
         subjects=["reasoning"])
def blood():
    d = D(1260)
    d.header("रक्त संबंध (Blood Relations)", "पहले वृक्ष बनाएँ, फिर उत्तर पढ़ें")
    sym = [("+", "पुरुष"), ("−", "महिला"), ("=", "पति-पत्नी"), ("—", "भाई-बहन"), ("|", "अगली पीढ़ी")]
    for i, (s, t) in enumerate(sym):
        x = 40 + i * 202
        d.rect(x, 170, 186, 100, fill=CARD, r=12)
        d.text(x + 40, 235, s, 40, LIME, 800, "middle")
        d.text(x + 72, 230, t, 21, WHITE, 700)

    def node(x, y, name, male=True, me=False):
        d.rect(x - 75, y - 28, 150, 56, fill=CARD2 if not me else LIME, stroke=CYAN if male else PINK, sw=3, r=12)
        d.text(x, y + 9, (("+ " if male else "− ") + name), 21, WHITE if not me else BG, 800, "middle")
    # gen1
    node(300, 340, "दादा", True); node(520, 340, "दादी", False); d.line(375, 340, 445, 340, WHITE, 3); d.text(410, 330, "=", 22, WHITE, 800, "middle")
    node(760, 340, "नाना", True); node(960, 340, "नानी", False); d.line(835, 340, 885, 340, WHITE, 3)
    d.line(410, 340, 410, 400, WHITE, 3); d.line(860, 340, 860, 400, WHITE, 3)
    d.line(200, 400, 560, 400, WHITE, 3); d.line(760, 400, 960, 400, WHITE, 3)
    # gen2
    node(200, 460, "बुआ", False); node(380, 460, "चाचा", True); node(560, 460, "पिता", True)
    node(760, 460, "माँ", False); node(960, 460, "मामा", True)
    for x in (200, 380, 560, 760, 960):
        d.line(x, 400, x, 432, WHITE, 3)
    d.line(635, 460, 685, 460, WHITE, 3); d.text(660, 450, "=", 22, WHITE, 800, "middle")
    d.line(660, 460, 660, 580, WHITE, 3); d.line(560, 580, 760, 580, WHITE, 3)
    node(560, 640, "मैं", True, True); node(760, 640, "बहन", False)
    d.line(560, 580, 560, 612, WHITE, 3); d.line(760, 580, 760, 612, WHITE, 3)
    rows = [["संबंध", "नाम", "संबंध", "नाम"],
            ["पिता का भाई", "चाचा / ताऊ", "माँ का भाई", "मामा"],
            ["पिता की बहन", "बुआ", "माँ की बहन", "मौसी"],
            ["पिता का पिता", "दादा", "माँ का पिता", "नाना"],
            ["भाई का पुत्र", "भतीजा", "बहन का पुत्र", "भांजा"],
            ["भाई की पत्नी", "भाभी", "बहन का पति", "जीजा"],
            ["पत्नी का भाई", "साला", "पति की बहन", "ननद"],
            ["चाचा का पुत्र", "चचेरा भाई", "मामा का पुत्र", "ममेरा भाई"]]
    y = d.table(40, 710, [270, 230, 270, 230], rows, size=22, pad=9, colors=[WHITE, LIME, WHITE, LIME], weights=[400, 800, 400, 800])
    d.h = y + 60
    d.footer()
    return d


@diagram(id="rea-calendar-odd-days", title_hi="कैलेंडर: विषम दिन और लीप वर्ष के नियम", title_en="Calendar: odd days and leap-year rules",
         caption_hi="सामान्य वर्ष = 1 विषम दिन, लीप वर्ष = 2; 100 वर्ष = 5, 200 = 3, 300 = 1, 400 = 0 विषम दिन।",
         caption_en="Ordinary year = 1 odd day, leap year = 2; 100 years = 5, 200 = 3, 300 = 1, 400 = 0 odd days.",
         topics=[], topics_daroga=["reasoning-1-8"],
         keywords_hi=["कैलेंडर", "विषम दिन", "लीप वर्ष", "अधिवर्ष", "सप्ताह का कौन-सा दिन", "कौन सा दिन", "सोमवार", "रविवार", "जनवरी", "तारीख"],
         subjects=["reasoning"])
def calendar():
    d = D(1240)
    d.header("कैलेंडर (Calendar)", "विषम दिन = पूरे सप्ताह निकालने के बाद बचे दिन (7 से भाग का शेषफल)")
    cards = [("सामान्य वर्ष", "365 दिन = 52 सप्ताह + 1 दिन", "1 विषम दिन", CYAN),
             ("लीप वर्ष", "366 दिन = 52 सप्ताह + 2 दिन", "2 विषम दिन", ORANGE)]
    for i, (t, a, b, c) in enumerate(cards):
        x = 40 + i * 510
        d.rect(x, 170, 490, 170, fill=CARD, stroke=c, sw=3, r=16)
        d.text(x + 245, 215, t, 28, c, 800, "middle")
        d.text(x + 245, 260, a, 22, WHITE, 600, "middle")
        d.text(x + 245, 310, b, 30, LIME, 800, "middle")
    rows = [["अवधि", "विषम दिन"], ["100 वर्ष", "5"], ["200 वर्ष", "3"], ["300 वर्ष", "1"], ["400 वर्ष", "0"]]
    d.table(40, 370, [300, 190], rows, size=23, pad=10, colors=[WHITE, LIME], weights=[600, 800])
    rows2 = [["महीना", "दिन", "विषम दिन"], ["31 दिन वाले", "31", "3"], ["30 दिन वाले", "30", "2"], ["फ़रवरी (सामान्य)", "28", "0"], ["फ़रवरी (लीप)", "29", "1"]]
    d.table(550, 370, [220, 120, 150], rows2, size=23, pad=10, hfill=CYAN, colors=[WHITE, WHITE, LIME], weights=[600, 600, 800])
    codes = ["रवि", "सोम", "मंगल", "बुध", "गुरु", "शुक्र", "शनि"]
    d.text(40, 680, "विषम दिन → सप्ताह का दिन (गणना का कोड)", 24, LIME, 800)
    for i, c in enumerate(codes):
        x = 40 + i * 143
        d.rect(x, 700, 130, 100, fill=CARD, r=12)
        d.text(x + 65, 745, str(i), 34, LIME, 800, "middle")
        d.text(x + 65, 783, c, 21, WHITE, 700, "middle")
    d.h = 1150
    d.rect(40, 830, 1000, 260, fill=CARD2, r=16)
    d.mtext(64, 875, "• लीप वर्ष: 4 से विभाज्य वर्ष; शताब्दी वर्ष तभी जब 400 से विभाज्य हो (2000 लीप, 1900 नहीं)।\n"
                     "• एक ही तारीख़ अगले वर्ष: सामान्य वर्ष बीता तो दिन +1, लीप वर्ष (29 फ़रवरी शामिल) बीता तो +2।\n\n"
                     "उदाहरण: 15 अगस्त 2025 शुक्रवार था, तो 15 अगस्त 2026?\n"
                     "बीच में 2026 सामान्य वर्ष (29 फ़रवरी नहीं) → +1 → शनिवार।\n\n"
                     "• किसी महीने की 1 तारीख़ और 29 तारीख़ (7 × 4 = 28 दिन बाद) का दिन एक ही होता है।", 22, WHITE, maxw=960)
    d.footer()
    return d


@diagram(id="rea-mirror-water-image", title_hi="दर्पण प्रतिबिंब और जल प्रतिबिंब", title_en="Mirror image and water image",
         caption_hi="दर्पण प्रतिबिंब में बायाँ-दायाँ उलटता है, जल प्रतिबिंब में ऊपर-नीचे; A H I M O T U V W X Y दर्पण में नहीं बदलते।",
         caption_en="A mirror image swaps left and right, a water image swaps top and bottom; A H I M O T U V W X Y look the same in a mirror.",
         topics=[], topics_daroga=["reasoning-1-23", "reasoning-1-18"],
         keywords_hi=["दर्पण प्रतिबिंब", "दर्पण", "जल प्रतिबिंब", "पानी में", "प्रतिबिंब", "दर्पण छवि", "जल छवि", "उल्टा"],
         subjects=["reasoning"])
def mirror():
    d = D(1180)
    d.header("दर्पण प्रतिबिंब बनाम जल प्रतिबिंब", "मूल शब्द: ALFA 2026")
    word = "ALFA 2026"
    # original
    d.rect(40, 180, 1000, 140, fill=CARD, r=16)
    d.text(80, 265, "मूल", 24, GREY, 700)
    d.text(560, 280, word, 70, WHITE, 800, "middle")
    # mirror (vertical mirror on right): flip horizontally
    d.rect(40, 350, 1000, 200, fill=CARD, r=16)
    d.text(80, 400, "दर्पण प्रतिबिंब", 24, CYAN, 800)
    d.text(80, 430, "(दाईं ओर खड़ा दर्पण)", 19, GREY)
    d.add(f'<g transform="translate(1120,0) scale(-1,1)"><text x="560" y="500" font-family="Mukta" font-size="70" font-weight="800" fill="{CYAN}" text-anchor="middle">{word}</text></g>')
    d.line(1000, 370, 1000, 535, CYAN, 4, dash="8 6")
    d.text(80, 525, "बायाँ ↔ दायाँ उलटा", 21, CYAN, 700)
    # water: flip vertically
    d.rect(40, 580, 1000, 220, fill=CARD, r=16)
    d.text(80, 630, "जल प्रतिबिंब", 24, BLUE, 800)
    d.text(80, 660, "(नीचे पानी की सतह)", 19, GREY)
    d.text(560, 700, word, 60, WHITE, 800, "middle")
    d.line(320, 712, 800, 712, BLUE, 3, dash="8 6")
    d.add(f'<g transform="translate(0,1424) scale(1,-1)"><text x="560" y="700" font-family="Mukta" font-size="60" font-weight="800" fill="{BLUE}" text-anchor="middle" opacity="0.85">{word}</text></g>')
    d.text(80, 780, "ऊपर ↕ नीचे उलटा", 21, BLUE, 700)
    rows = [["", "दर्पण में न बदलने वाले", "जल में न बदलने वाले"],
            ["अंग्रेज़ी बड़े अक्षर", "A H I M O T U V W X Y", "B C D E H I K O X"],
            ["अंक", "0 8 (1 लगभग)", "0 3 8"]]
    y = d.table(40, 830, [260, 380, 360], rows, size=24, pad=12, colors=[WHITE, CYAN, BLUE], weights=[600, 800, 800])
    d.mtext(40, y + 40, "दर्पण प्रतिबिंब को ऊपर-नीचे और जल प्रतिबिंब को बाएँ-दाएँ से कभी न उलटें · घड़ी के दर्पण समय के लिए 11:60 में से घटाएँ", 21, GREY, maxw=1000)
    d.h = y + 120
    d.footer()
    return d
