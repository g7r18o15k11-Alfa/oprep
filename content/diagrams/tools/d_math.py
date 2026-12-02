from lib import *
import math


def formula_cards(d, y, cards, cols=2, h=None, size=24):
    w = (1000 - (cols - 1) * 20) / cols
    for i, (t, lines, col) in enumerate(cards):
        x = 40 + (i % cols) * (w + 20)
        yy = y + (i // cols) * (h + 20)
        d.rect(x, yy, w, h, fill=CARD, stroke=col, sw=2, r=14)
        d.text(x + 20, yy + 40, t, 24, col, 800)
        ly = yy + 80
        for ln in lines:
            d.text(x + 20, ly, ln, size, WHITE, 600)
            ly += size * 1.45
    return y + math.ceil(len(cards) / cols) * (h + 20)


# ---------------------------------------------------------------- triangles
@diagram(id="math-triangle-types", title_hi="त्रिभुज के प्रकार और मुख्य सूत्र", title_en="Types of triangles and key formulas",
         caption_hi="भुजाओं से: समबाहु, समद्विबाहु, विषमबाहु; कोणों से: न्यूनकोण, समकोण, अधिककोण; कोणों का योग 180°।",
         caption_en="By sides: equilateral, isosceles, scalene; by angles: acute, right, obtuse; angles sum to 180°.",
         topics=["maths-5-1", "maths-5-4"], topics_daroga=["maths-1-6", "maths-1-2"],
         keywords_hi=["त्रिभुज", "समबाहु", "समद्विबाहु", "विषमबाहु", "समकोण", "न्यूनकोण", "अधिककोण", "हीरोन", "बाह्य कोण", "कोणों का योग", "क्षेत्रफल"],
         subjects=["maths"])
def triangles():
    d = D(1180)
    d.header("त्रिभुज (Triangle) के प्रकार", "किसी भी त्रिभुज के तीनों कोणों का योग = 180°")
    shapes = [("समबाहु", "तीनों भुजाएँ बराबर; हर कोण 60°", [(0, 1), (0.5, 1 - 0.866), (1, 1)], CYAN),
              ("समद्विबाहु", "दो भुजाएँ बराबर; उनके सामने के कोण बराबर", [(0.15, 1), (0.5, 0.05), (0.85, 1)], GREEN),
              ("विषमबाहु", "तीनों भुजाएँ अलग", [(0, 1), (0.7, 0.2), (1, 1)], ORANGE),
              ("न्यूनकोण", "तीनों कोण 90° से कम", [(0.05, 1), (0.45, 0.1), (0.95, 1)], CYAN),
              ("समकोण", "एक कोण = 90°", [(0.1, 1), (0.1, 0.1), (0.95, 1)], LIME),
              ("अधिककोण", "एक कोण 90° से अधिक", [(0, 1), (0.25, 0.55), (1, 1)], PINK)]
    for i, (nm, desc, pts, col) in enumerate(shapes):
        x = 40 + (i % 3) * 340
        y = 170 + (i // 3) * 340
        d.rect(x, y, 320, 320, fill=CARD, r=16)
        P = [(x + 50 + px * 220, y + 30 + py * 170) for px, py in pts]
        d.poly(P, fill="#22344A", stroke=col, sw=4)
        if nm == "समकोण":
            d.path(f"M {P[1][0]} {P[1][1]+24} L {P[1][0]+24} {P[1][1]+24} L {P[1][0]+24} {P[1][1]}", stroke=WHITE, sw=2)
        if nm in ("समबाहु", "समद्विबाहु"):
            for a, b in ([(0, 1), (1, 2), (2, 0)] if nm == "समबाहु" else [(0, 1), (1, 2)]):
                mx, my = (P[a][0] + P[b][0]) / 2, (P[a][1] + P[b][1]) / 2
                d.line(mx - 6, my - 6, mx + 6, my + 6, WHITE, 3)
        d.text(x + 160, y + 250, nm, 27, col, 800, "middle")
        d.mtext(x + 160, y + 284, desc, 19, GREY, 400, "middle", maxw=290)
    y = formula_cards(d, 870, [("क्षेत्रफल", ["½ × आधार × ऊँचाई", "हीरोन: √[s(s−a)(s−b)(s−c)], s = (a+b+c)/2"], LIME),
                               ("याद रखें", ["समबाहु क्षेत्रफल = (√3/4) a²", "बाह्य कोण = दोनों अंतः सम्मुख कोणों का योग"], YELLOW)], 2, 170, 21)
    d.h = y + 40
    d.footer()
    return d


# ---------------------------------------------------------------- Pythagoras
@diagram(id="math-pythagoras", title_hi="पाइथागोरस प्रमेय: कर्ण² = लंब² + आधार²", title_en="Pythagoras theorem: hypotenuse² = perpendicular² + base²",
         caption_hi="समकोण त्रिभुज में 3² + 4² = 5²; प्रमुख त्रिक: (3,4,5), (5,12,13), (8,15,17), (7,24,25)।",
         caption_en="In a right triangle 3² + 4² = 5²; common triples: (3,4,5), (5,12,13), (8,15,17), (7,24,25).",
         topics=["maths-5-4", "maths-5-1"], topics_daroga=["maths-1-6", "maths-1-2"],
         keywords_hi=["पाइथागोरस", "कर्ण", "लंब", "आधार", "समकोण त्रिभुज", "पाइथागोरियन त्रिक", "विकर्ण", "सीढ़ी"],
         subjects=["maths"])
def pyth():
    d = D(1180)
    d.header("पाइथागोरस प्रमेय", "समकोण त्रिभुज में: कर्ण² = लंब² + आधार²")
    u = 70
    A = (280, 680)          # right angle
    B = (280 + 4 * u, 680)  # base 4
    C = (280, 680 - 3 * u)  # perpendicular 3

    def square(p, q, col, n):
        (x1, y1), (x2, y2) = p, q
        dx, dy = x2 - x1, y2 - y1
        nx, ny = dy, -dx  # outward normal (choose per call by order)
        pts = [p, q, (x2 + nx, y2 + ny), (x1 + nx, y1 + ny)]
        d.poly(pts, fill=col, stroke=WHITE, sw=2, opacity=0.35)
        for k in range(1, n):
            t = k / n
            d.line(x1 + dx * t, y1 + dy * t, x1 + dx * t + nx, y1 + dy * t + ny, WHITE, 1, opacity=0.5)
            d.line(x1 + nx * t, y1 + ny * t, x2 + nx * t, y2 + ny * t, WHITE, 1, opacity=0.5)
        return (x1 + x2 + nx) / 2 + 0, (y1 + y2 + ny) / 2
    c1 = square(B, A, CYAN, 4)      # below base
    c2 = square(A, C, ORANGE, 3)    # left of perpendicular
    c3 = square(C, B, PINK, 5)      # on hypotenuse (outward)
    d.poly([A, B, C], fill="#22344A", stroke=LIME, sw=4)
    d.path(f"M {A[0]} {A[1]-22} L {A[0]+22} {A[1]-22} L {A[0]+22} {A[1]}", stroke=WHITE, sw=2)
    d.text(c1[0], c1[1] + 10, "4² = 16", 26, CYAN, 800, "middle")
    d.text(c2[0], c2[1] + 10, "3² = 9", 26, ORANGE, 800, "middle")
    d.text(c3[0], c3[1] + 10, "5² = 25", 28, PINK, 800, "middle")
    d.text((A[0] + B[0]) / 2 + 20, A[1] - 14, "आधार 4", 21, CYAN, 800, "middle")
    d.text(A[0] + 12, A[1] - 90, "लंब 3", 21, ORANGE, 800, "start")
    d.text((B[0] + C[0]) / 2 - 2, (B[1] + C[1]) / 2 + 30, "कर्ण 5", 21, PINK, 800, "middle")
    d.text(910, 400, "9 + 16 = 25", 40, LIME, 800, "middle")
    d.text(910, 445, "कर्ण = समकोण के", 21, GREY, 600, "middle")
    d.text(910, 505, "भुजा", 21, GREY, 600, "middle")
    d.text(910, 475, "सामने की, सबसे लंबी", 21, GREY, 600, "middle")
    rows = [["पाइथागोरियन त्रिक", "जाँच"],
            ["3, 4, 5", "9 + 16 = 25"], ["5, 12, 13", "25 + 144 = 169"], ["8, 15, 17", "64 + 225 = 289"],
            ["7, 24, 25", "49 + 576 = 625"], ["20, 21, 29", "400 + 441 = 841"], ["9, 40, 41", "81 + 1600 = 1681"]]
    y = d.table(40, 1000, [480, 520], rows, size=22, pad=8, colors=[LIME, WHITE], weights=[800, 400])
    d.text(40, y + 36, "त्रिक के गुणज भी त्रिक होते हैं: (6, 8, 10), (9, 12, 15) · वर्ग का विकर्ण = a√2", 21, GREY)
    d.h = y + 90
    d.footer()
    return d


# ---------------------------------------------------------------- circle
@diagram(id="math-circle-parts", title_hi="वृत्त के भाग और सूत्र", title_en="Parts of a circle and formulas",
         caption_hi="केंद्र, त्रिज्या, व्यास (= 2r), जीवा, चाप, त्रिज्यखंड, वृत्तखंड, स्पर्शरेखा; परिधि 2πr, क्षेत्रफल πr²।",
         caption_en="Centre, radius, diameter (= 2r), chord, arc, sector, segment, tangent; circumference 2πr, area πr².",
         topics=["maths-5-2", "maths-5-4"], topics_daroga=["maths-1-2", "maths-1-6"],
         keywords_hi=["वृत्त", "त्रिज्या", "व्यास", "परिधि", "जीवा", "चाप", "त्रिज्यखंड", "वृत्तखंड", "स्पर्श रेखा", "स्पर्शरेखा", "अर्धवृत्त", "πr²", "2πr", "22/7"],
         subjects=["maths"])
def circle():
    d = D(1200)
    d.header("वृत्त (Circle) के भाग", "π ≈ 22/7 ≈ 3.1416")
    cx, cy, R = 340, 470, 230
    # sector shading
    a1, a2 = math.radians(-20), math.radians(-75)
    d.path(f"M {cx} {cy} L {cx+R*math.cos(a1):.1f} {cy+R*math.sin(a1):.1f} A {R} {R} 0 0 0 {cx+R*math.cos(a2):.1f} {cy+R*math.sin(a2):.1f} Z", fill=ORANGE, stroke="none", opacity=0.35)
    # segment shading
    b1, b2 = math.radians(110), math.radians(170)
    p1 = (cx + R * math.cos(b1), cy + R * math.sin(b1)); p2 = (cx + R * math.cos(b2), cy + R * math.sin(b2))
    d.path(f"M {p1[0]:.1f} {p1[1]:.1f} A {R} {R} 0 0 1 {p2[0]:.1f} {p2[1]:.1f} Z", fill=VIOLET, stroke="none", opacity=0.45)
    d.line(*p1, *p2, VIOLET, 3)
    d.circle(cx, cy, R, stroke=WHITE, sw=4)
    d.circle(cx, cy, 6, fill=LIME, stroke="none")
    d.text(cx - 10, cy + 30, "O", 22, LIME, 800, "end")
    d.line(cx, cy, cx + R * math.cos(math.radians(60)), cy + R * math.sin(math.radians(60)), CYAN, 4)
    d.line(cx - R, cy, cx + R, cy, YELLOW, 3, dash="10 6") if False else None
    q1 = (cx + R * math.cos(math.radians(200)), cy + R * math.sin(math.radians(200)))
    q2 = (cx + R * math.cos(math.radians(20)), cy + R * math.sin(math.radians(20)))
    d.line(*q1, *q2, YELLOW, 3)
    # tangent at angle -110 (top-left)
    t = math.radians(-125)
    tp = (cx + R * math.cos(t), cy + R * math.sin(t))
    dv = (-math.sin(t), math.cos(t))
    d.line(tp[0] - dv[0] * 170, tp[1] - dv[1] * 170, tp[0] + dv[0] * 170, tp[1] + dv[1] * 170, GREEN, 3)
    d.line(cx, cy, *tp, GREEN, 2, dash="6 6")
    d.callout(tp[0] + dv[0] * 120, tp[1] + dv[1] * 120, 640, 225, "स्पर्शरेखा (Tangent)", "स्पर्श बिंदु पर त्रिज्या के लंबवत", GREEN, s1=23, s2=19)
    d.callout(cx + 120, cy - 120, 640, 330, "त्रिज्यखंड (Sector)", "दो त्रिज्याओं के बीच (नारंगी)", ORANGE, s1=23, s2=19)
    d.callout(cx + 0.6 * R * math.cos(math.radians(20)), cy + 0.6 * R * math.sin(math.radians(20)), 640, 440, "व्यास = 2r", "केंद्र से गुज़रने वाली सबसे बड़ी जीवा", YELLOW, s1=23, s2=19)
    d.callout(cx + 0.6 * R * math.cos(math.radians(60)), cy + 0.6 * R * math.sin(math.radians(60)), 640, 560, "त्रिज्या (r)", "केंद्र से परिधि तक", CYAN, s1=23, s2=19)
    d.callout((p1[0] + p2[0]) / 2, (p1[1] + p2[1]) / 2, 40, 745, "जीवा और वृत्तखंड", "जीवा से कटा भाग (बैंगनी)", VIOLET, s1=23, s2=19)
    y = formula_cards(d, 820, [("परिधि और क्षेत्रफल", ["परिधि = 2πr = πd", "क्षेत्रफल = πr²", "अर्धवृत्त परिमाप = πr + 2r"], LIME),
                               ("θ कोण वाले त्रिज्यखंड", ["चाप की लंबाई = (θ/360) × 2πr", "क्षेत्रफल = (θ/360) × πr²", "अर्धवृत्त में बना कोण = 90°"], ORANGE)], 2, 220, 22)
    d.h = y + 40
    d.footer()
    return d


# ---------------------------------------------------------------- 2D areas
@diagram(id="math-area-perimeter-2d", title_hi="क्षेत्रफल और परिमाप: वर्ग, आयत, समांतर चतुर्भुज, समचतुर्भुज, समलंब", title_en="Area and perimeter of 2-D shapes",
         caption_hi="वर्ग a², आयत l×b, समांतर चतुर्भुज आधार×ऊँचाई, समचतुर्भुज ½d₁d₂, समलंब ½(a+b)h।",
         caption_en="Square a², rectangle l×b, parallelogram base×height, rhombus ½d₁d₂, trapezium ½(a+b)h.",
         topics=["maths-5-1"], topics_daroga=["maths-1-2", "maths-1-31"],
         keywords_hi=["क्षेत्रफल", "परिमाप", "वर्ग", "आयत", "समांतर चतुर्भुज", "समचतुर्भुज", "समलंब", "विकर्ण", "चतुर्भुज", "क्षेत्रमिति"],
         subjects=["maths"])
def areas():
    d = D(1250)
    d.header("समतल आकृतियाँ: क्षेत्रफल और परिमाप", "a, b = भुजाएँ · h = ऊँचाई · d = विकर्ण")
    items = [("वर्ग", ["क्षेत्रफल = a²", "परिमाप = 4a", "विकर्ण = a√2"], CYAN, "sq"),
             ("आयत", ["क्षेत्रफल = l × b", "परिमाप = 2(l + b)", "विकर्ण = √(l² + b²)"], GREEN, "rect"),
             ("समांतर चतुर्भुज", ["क्षेत्रफल = आधार × ऊँचाई", "परिमाप = 2(a + b)"], ORANGE, "par"),
             ("समचतुर्भुज", ["क्षेत्रफल = ½ × d₁ × d₂", "परिमाप = 4a", "विकर्ण परस्पर लंब समद्विभाजक"], PINK, "rh"),
             ("समलंब चतुर्भुज", ["क्षेत्रफल = ½ (a + b) × h", "a, b = समांतर भुजाएँ"], VIOLET, "tr"),
             ("त्रिभुज", ["क्षेत्रफल = ½ × b × h", "परिमाप = a + b + c"], YELLOW, "tri")]
    for i, (nm, lines, col, kind) in enumerate(items):
        x = 40 + (i % 2) * 510
        y = 170 + (i // 2) * 330
        d.rect(x, y, 490, 310, fill=CARD, r=16)
        sx, sy = x + 30, y + 70
        if kind == "sq":
            d.rect(sx, sy, 160, 160, fill="#22344A", stroke=col, sw=4, r=0); d.line(sx, sy + 160, sx + 160, sy, col, 2, dash="6 5")
            d.text(sx + 80, sy + 190, "a", 22, WHITE, 700, "middle")
        elif kind == "rect":
            d.rect(sx, sy + 30, 200, 120, fill="#22344A", stroke=col, sw=4, r=0); d.line(sx, sy + 150, sx + 200, sy + 30, col, 2, dash="6 5")
            d.text(sx + 100, sy + 180, "l", 22, WHITE, 700, "middle"); d.text(sx - 12, sy + 98, "b", 22, WHITE, 700, "end")
        elif kind == "par":
            P = [(sx, sy + 150), (sx + 60, sy + 20), (sx + 230, sy + 20), (sx + 170, sy + 150)]
            d.poly(P, fill="#22344A", stroke=col, sw=4); d.line(sx + 60, sy + 20, sx + 60, sy + 150, WHITE, 2, dash="6 5")
            d.text(sx + 70, sy + 95, "h", 22, WHITE, 700); d.text(sx + 85, sy + 180, "आधार", 20, WHITE, 700, "middle")
        elif kind == "rh":
            c = (sx + 110, sy + 90)
            P = [(c[0], c[1] - 90), (c[0] + 110, c[1]), (c[0], c[1] + 90), (c[0] - 110, c[1])]
            d.poly(P, fill="#22344A", stroke=col, sw=4)
            d.line(c[0], c[1] - 90, c[0], c[1] + 90, WHITE, 2, dash="6 5"); d.line(c[0] - 110, c[1], c[0] + 110, c[1], WHITE, 2, dash="6 5")
            d.text(c[0] + 8, c[1] - 40, "d₁", 20, WHITE, 700); d.text(c[0] + 50, c[1] - 8, "d₂", 20, WHITE, 700)
        elif kind == "tr":
            P = [(sx, sy + 150), (sx + 60, sy + 20), (sx + 170, sy + 20), (sx + 230, sy + 150)]
            d.poly(P, fill="#22344A", stroke=col, sw=4); d.line(sx + 60, sy + 20, sx + 60, sy + 150, WHITE, 2, dash="6 5")
            d.text(sx + 115, sy + 10, "a", 22, WHITE, 700, "middle"); d.text(sx + 115, sy + 180, "b", 22, WHITE, 700, "middle"); d.text(sx + 68, sy + 95, "h", 22, WHITE, 700)
        else:
            P = [(sx, sy + 150), (sx + 80, sy + 10), (sx + 220, sy + 150)]
            d.poly(P, fill="#22344A", stroke=col, sw=4); d.line(sx + 80, sy + 10, sx + 80, sy + 150, WHITE, 2, dash="6 5")
            d.text(sx + 88, sy + 95, "h", 22, WHITE, 700); d.text(sx + 110, sy + 180, "b", 22, WHITE, 700, "middle")
        d.text(x + 280, y + 50, nm, 26, col, 800)
        ly = y + 100
        for ln in lines:
            d.mtext(x + 280, ly, ln, 21, WHITE, 600, maxw=200)
            ly += 62
    d.h = 1230
    d.footer()
    return d


# ---------------------------------------------------------------- 3D solids
@diagram(id="math-3d-solids", title_hi="घन, घनाभ, बेलन, शंकु, गोला: आयतन और पृष्ठीय क्षेत्रफल", title_en="Cube, cuboid, cylinder, cone, sphere: volume and surface area",
         caption_hi="बेलन πr²h, शंकु ⅓πr²h, गोला 4⁄3πr³, अर्धगोला 2⁄3πr³; गोले का पृष्ठ 4πr²।",
         caption_en="Cylinder πr²h, cone ⅓πr²h, sphere 4⁄3πr³, hemisphere 2⁄3πr³; sphere surface 4πr².",
         topics=["maths-5-3"], topics_daroga=["maths-1-2"],
         keywords_hi=["आयतन", "पृष्ठीय क्षेत्रफल", "वक्र पृष्ठ", "घन", "घनाभ", "बेलन", "शंकु", "गोला", "गोलार्ध", "अर्धगोला", "तिर्यक ऊँचाई", "सम्पूर्ण पृष्ठ"],
         subjects=["maths"])
def solids():
    d = D(1280)
    d.header("ठोस आकृतियाँ (Mensuration 3-D)", "आयतन (V) · वक्र पृष्ठ (CSA) · संपूर्ण पृष्ठ (TSA)")
    items = [("घन (Cube)", ["V = a³", "TSA = 6a²", "विकर्ण = a√3"], CYAN, "cube"),
             ("घनाभ (Cuboid)", ["V = l × b × h", "TSA = 2(lb + bh + hl)", "विकर्ण = √(l²+b²+h²)"], GREEN, "cuboid"),
             ("बेलन (Cylinder)", ["V = πr²h", "CSA = 2πrh", "TSA = 2πr(r + h)"], ORANGE, "cyl"),
             ("शंकु (Cone)", ["V = ⅓ πr²h", "CSA = πrl, l = √(r²+h²)", "TSA = πr(l + r)"], PINK, "cone"),
             ("गोला (Sphere)", ["V = 4⁄3 πr³", "पृष्ठ = 4πr²"], VIOLET, "sph"),
             ("अर्धगोला (Hemisphere)", ["V = 2⁄3 πr³", "CSA = 2πr² · TSA = 3πr²"], YELLOW, "hemi")]
    for i, (nm, lines, col, kind) in enumerate(items):
        x = 40 + (i % 2) * 510
        y = 170 + (i // 2) * 340
        d.rect(x, y, 490, 320, fill=CARD, r=16)
        cx, cy = x + 120, y + 170
        F = "#22344A"
        if kind in ("cube", "cuboid"):
            w, h, dp = (110, 110, 50) if kind == "cube" else (150, 90, 50)
            x0, y0 = cx - w / 2 - 20, cy - h / 2 + 20
            d.poly([(x0, y0), (x0 + w, y0), (x0 + w + dp, y0 - dp), (x0 + dp, y0 - dp)], fill="#2E4566", stroke=col, sw=3)
            d.poly([(x0 + w, y0), (x0 + w + dp, y0 - dp), (x0 + w + dp, y0 + h - dp), (x0 + w, y0 + h)], fill="#1B2C44", stroke=col, sw=3)
            d.rect(x0, y0, w, h, fill=F, stroke=col, sw=3, r=0)
        elif kind == "cyl":
            d.rect(cx - 70, cy - 70, 140, 150, fill=F, r=0)
            d.ellipse(cx, cy + 80, 70, 20, fill=F, stroke=col, sw=3)
            d.line(cx - 70, cy - 70, cx - 70, cy + 80, col, 3); d.line(cx + 70, cy - 70, cx + 70, cy + 80, col, 3)
            d.ellipse(cx, cy - 70, 70, 20, fill="#2E4566", stroke=col, sw=3)
            d.line(cx, cy - 70, cx + 70, cy - 70, WHITE, 2); d.text(cx + 30, cy - 78, "r", 20, WHITE, 700)
            d.text(cx + 80, cy + 10, "h", 20, WHITE, 700)
        elif kind == "cone":
            d.poly([(cx, cy - 100), (cx - 75, cy + 80), (cx + 75, cy + 80)], fill=F, stroke="none")
            d.ellipse(cx, cy + 80, 75, 20, fill=F, stroke=col, sw=3)
            d.line(cx, cy - 100, cx - 75, cy + 80, col, 3); d.line(cx, cy - 100, cx + 75, cy + 80, col, 3)
            d.line(cx, cy - 100, cx, cy + 80, WHITE, 2, dash="5 5"); d.line(cx, cy + 80, cx + 75, cy + 80, WHITE, 2)
            d.text(cx - 14, cy + 10, "h", 20, WHITE, 700, "end"); d.text(cx + 30, cy + 74, "r", 20, WHITE, 700); d.text(cx + 48, cy - 20, "l", 22, col, 800)
        elif kind == "sph":
            d.circle(cx, cy, 90, fill=F, stroke=col, sw=3)
            d.ellipse(cx, cy, 90, 24, stroke=col, sw=1.5, dash="5 5")
            d.line(cx, cy, cx + 90, cy, WHITE, 2); d.text(cx + 40, cy - 8, "r", 20, WHITE, 700)
        else:
            d.path(f"M {cx-90} {cy+20} A 90 90 0 0 1 {cx+90} {cy+20} Z", fill=F, stroke=col, sw=3)
            d.ellipse(cx, cy + 20, 90, 24, fill="#2E4566", stroke=col, sw=3)
            d.line(cx, cy + 20, cx + 90, cy + 20, WHITE, 2); d.text(cx + 40, cy + 12, "r", 20, WHITE, 700)
        d.text(x + 260, y + 50, nm, 24, col, 800)
        ly = y + 105
        for ln in lines:
            d.text(x + 260, ly, ln, 21, WHITE, 600)
            ly += 52
    d.footer("शंकु का आयतन = समान आधार व ऊँचाई वाले बेलन का ⅓ · गोले का आयतन = समान त्रिज्या/ऊँचाई (2r) वाले बेलन का ⅔")
    return d


# ---------------------------------------------------------------- number system
@diagram(id="math-number-system", title_hi="संख्या पद्धति: वास्तविक संख्याओं का वर्गीकरण", title_en="Number system: classification of real numbers",
         caption_hi="प्राकृत ⊂ पूर्ण ⊂ पूर्णांक ⊂ परिमेय; परिमेय + अपरिमेय = वास्तविक; 0 पूर्ण संख्या है, प्राकृत नहीं।",
         caption_en="Natural ⊂ whole ⊂ integers ⊂ rational; rational + irrational = real; 0 is whole but not natural.",
         topics=["maths-1-4", "maths-1-2"], topics_daroga=["maths-1-1", "maths-1-12"],
         keywords_hi=["प्राकृत संख्या", "पूर्ण संख्या", "पूर्णांक", "परिमेय", "अपरिमेय", "वास्तविक संख्या", "अभाज्य", "भाज्य", "सम संख्या", "विषम संख्या", "संख्या रेखा", "सह-अभाज्य"],
         subjects=["maths"])
def numsys():
    d = D(1220)
    d.header("संख्या पद्धति (Number System)", "बड़ा डिब्बा अपने अंदर के सभी समूहों को शामिल करता है")
    boxes = [(40, 170, 1000, 640, "वास्तविक संख्याएँ (Real)", WHITE),
             (60, 220, 640, 570, "परिमेय (Rational) — p/q, q ≠ 0 · सांत या आवर्ती दशमलव", CYAN),
             (80, 300, 600, 470, "पूर्णांक (Integers) — …, −2, −1, 0, 1, 2, …", GREEN),
             (100, 380, 560, 370, "पूर्ण संख्याएँ (Whole) — 0, 1, 2, 3, …", ORANGE),
             (120, 460, 520, 270, "प्राकृत संख्याएँ (Natural) — 1, 2, 3, …", LIME)]
    for x, y, w, h, t, c in boxes:
        d.rect(x, y, w, h, fill="#000", stroke=c, sw=3, r=16, opacity=1) if False else d.rect(x, y, w, h, fill=CARD if c == WHITE else "none", stroke=c, sw=3, r=16)
        d.text(x + 20, y + 38, t, 22 if c != WHITE else 26, c, 800)
    d.mtext(140, 540, "अभाज्य: 2, 3, 5, 7, 11 …\n(2 अकेली सम अभाज्य)\nभाज्य: 4, 6, 8, 9 …\n1 न अभाज्य, न भाज्य", 21, WHITE, 600)
    d.rect(720, 220, 300, 570, fill="none", stroke=PINK, sw=3, r=16)
    d.text(740, 258, "अपरिमेय (Irrational)", 22, PINK, 800)
    d.mtext(740, 310, "√2, √3, π, e\n\nअसांत और\nअनावर्ती दशमलव\n\np/q रूप में\nनहीं लिख सकते\n\n(22/7 परिमेय है,\nπ का सन्निकटन)", 21, WHITE, 600)
    # number line
    y = 900
    d.arrow(80, y, 1010, y, LINE, 3, both=True)
    for k in range(-4, 5):
        x = 545 + k * 110
        d.line(x, y - 12, x, y + 12, WHITE, 3)
        d.text(x, y + 42, str(k).replace("-", "−"), 22, WHITE, 700, "middle")
    for val, lab, col in [(0.5, "½", CYAN), (math.sqrt(2), "√2", PINK), (math.pi, "π", PINK), (-1.5, "−1.5", CYAN)]:
        x = 545 + val * 110
        d.circle(x, y, 8, fill=col, stroke=BG, sw=2)
        d.text(x, y - 22, lab, 22, col, 800, "middle")
    d.text(545, y - 60, "संख्या रेखा — हर बिंदु एक वास्तविक संख्या", 21, GREY, 600, "middle")
    d.rect(40, 1000, 1000, 160, fill=CARD2, r=14)
    d.mtext(64, 1042, "• 1 से 100 तक अभाज्य संख्याएँ: 25 · 0 सम संख्या है · शून्य से भाग परिभाषित नहीं।\n"
                      "• सह-अभाज्य: जिनका म.स. (HCF) 1 हो, जैसे (8, 15) · म.स. × ल.स. = दोनों संख्याओं का गुणनफल।\n"
                      "• परिमेय + अपरिमेय = अपरिमेय · दो अपरिमेय का योग परिमेय भी हो सकता है (√2 + (−√2) = 0)।", 21, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- fraction-percent
@diagram(id="math-fraction-percent", title_hi="भिन्न ↔ प्रतिशत तालिका (पट्टियों के साथ)", title_en="Fraction ↔ percentage table with bars",
         caption_hi="1/2 = 50%, 1/3 = 33⅓%, 1/4 = 25%, 1/5 = 20%, 1/6 = 16⅔%, 1/8 = 12.5% — प्रतिशत के प्रश्न तेज़ी से हल करें।",
         caption_en="1/2 = 50%, 1/3 = 33⅓%, 1/4 = 25%, 1/5 = 20%, 1/6 = 16⅔%, 1/8 = 12.5% — speeds up percentage sums.",
         topics=["maths-3-1", "maths-1-4"], topics_daroga=["maths-1-9", "maths-1-12"],
         keywords_hi=["प्रतिशत", "भिन्न", "33⅓", "16⅔", "12.5%", "दशमलव", "प्रतिशत में", "% वृद्धि", "% कमी", "भिन्न को प्रतिशत"],
         subjects=["maths"])
def fracpct():
    d = D(1320)
    d.header("भिन्न ↔ प्रतिशत", "भिन्न × 100 = प्रतिशत · ये मान याद हों तो गणना आधी हो जाती है")
    fr = [(2, "50%"), (3, "33⅓%"), (4, "25%"), (5, "20%"), (6, "16⅔%"), (7, "14²⁄₇%"), (8, "12½%"),
          (9, "11¹⁄₉%"), (10, "10%"), (11, "9¹⁄₁₁%"), (12, "8⅓%"), (16, "6¼%"), (20, "5%"), (25, "4%")]
    y0 = 175
    cols = [CYAN, GREEN, ORANGE, PINK, VIOLET, YELLOW, LIME]
    for i, (n, p) in enumerate(fr):
        y = y0 + i * 66
        d.text(120, y + 40, f"1/{n}", 30, WHITE, 800, "end")
        bx, bw = 150, 600
        d.rect(bx, y + 10, bw, 40, fill=CARD2, r=6)
        seg = bw / n
        col = cols[i % len(cols)]
        d.rect(bx, y + 10, seg, 40, fill=col, r=6)
        if n <= 12:
            for k in range(1, n):
                d.line(bx + k * seg, y + 10, bx + k * seg, y + 50, BG, 2)
        d.text(1040, y + 42, p, 30, col, 800, "end")
    y = y0 + len(fr) * 66 + 20
    d.rect(40, y, 1000, 160, fill=CARD, r=14)
    d.mtext(64, y + 44, "उदाहरण: किसी संख्या का 37.5% = 3/8 (क्योंकि 12.5% = 1/8)\n"
                        "x% की वृद्धि फिर y% की वृद्धि = (x + y + xy/100)% · समान % बढ़कर फिर घटे तो हमेशा (x²/100)% की कमी\n"
                        "A, B से x% अधिक हो तो B, A से [x/(100+x)] × 100 % कम", 21, WHITE, maxw=960)
    d.h = y + 220
    d.footer()
    return d


# ---------------------------------------------------------------- profit loss
@diagram(id="math-profit-loss-discount", title_hi="लाभ-हानि और छूट: क्रय मूल्य, विक्रय मूल्य, अंकित मूल्य", title_en="Profit, loss and discount: CP, SP and marked price",
         caption_hi="लाभ% हमेशा क्रय मूल्य पर, छूट% हमेशा अंकित मूल्य पर; SP = CP × (100 + लाभ%)/100।",
         caption_en="Profit % is always on cost price, discount % always on marked price; SP = CP × (100 + P%)/100.",
         topics=["maths-3-2", "maths-3-3", "maths-3-4"], topics_daroga=["maths-1-3"],
         keywords_hi=["लाभ", "हानि", "क्रय मूल्य", "विक्रय मूल्य", "अंकित मूल्य", "छूट", "बट्टा", "लाभ प्रतिशत", "हानि प्रतिशत", "क्रमागत छूट", "दुकानदार"],
         subjects=["maths"])
def profit():
    d = D(1240)
    d.header("लाभ-हानि और छूट", "CP = क्रय मूल्य · SP = विक्रय मूल्य · MP = अंकित मूल्य")
    d.label_box(40, 190, 280, "क्रय मूल्य (CP)", 26, CARD, CYAN, 800, stroke=CYAN, sub="दुकानदार ने ख़रीदा", subsize=19, subcolor=WHITE, h=120)
    d.label_box(400, 190, 280, "अंकित मूल्य (MP)", 26, CARD, ORANGE, 800, stroke=ORANGE, sub="वस्तु पर छपा मूल्य", subsize=19, subcolor=WHITE, h=120)
    d.label_box(760, 190, 280, "विक्रय मूल्य (SP)", 26, CARD, LIME, 800, stroke=LIME, sub="ग्राहक ने दिया", subsize=19, subcolor=WHITE, h=120)
    d.arrow(322, 250, 398, 250, LINE, 4); d.text(360, 235, "+ ऊपर", 18, GREY, 600, "middle")
    d.arrow(682, 250, 758, 250, LINE, 4); d.text(720, 235, "− छूट", 18, ORANGE, 700, "middle")
    d.path("M 180 312 Q 540 420 900 312", stroke=DIM, sw=3, dash="8 6")
    d.text(540, 395, "SP > CP → लाभ · SP < CP → हानि", 23, WHITE, 700, "middle")
    y = formula_cards(d, 450, [("लाभ / हानि", ["लाभ = SP − CP, हानि = CP − SP", "लाभ% = (लाभ / CP) × 100", "हानि% = (हानि / CP) × 100"], LIME),
                              ("SP और CP निकालना", ["SP = CP × (100 + लाभ%) / 100", "SP = CP × (100 − हानि%) / 100", "CP = SP × 100 / (100 + लाभ%)"], CYAN),
                              ("छूट (Discount)", ["छूट = MP − SP", "छूट% = (छूट / MP) × 100", "SP = MP × (100 − छूट%) / 100"], ORANGE),
                              ("क्रमागत छूट a% और b%", ["कुल छूट = (a + b − ab/100)%", "उदा. 20% व 10% → 28% (30% नहीं)"], PINK)], 2, 220, 21)
    d.rect(40, y + 10, 1000, 150, fill=CARD2, r=14)
    d.mtext(64, y + 52, "• दो वस्तुएँ समान SP पर, एक पर x% लाभ और दूसरी पर x% हानि → सदा (x²/100)% हानि।\n"
                        "• बेईमान दुकानदार: 1000 g की जगह 900 g तौले → लाभ% = (100/900) × 100 = 11⅑%।", 21, WHITE, maxw=960)
    d.h = y + 220
    d.footer()
    return d


# ---------------------------------------------------------------- trig
@diagram(id="math-trig-ratios-values", title_hi="त्रिकोणमितीय अनुपात और मानक कोणों के मान", title_en="Trigonometric ratios and values at standard angles",
         caption_hi="sin = लंब/कर्ण, cos = आधार/कर्ण, tan = लंब/आधार; sin 30° = ½, cos 60° = ½, tan 45° = 1।",
         caption_en="sin = perpendicular/hypotenuse, cos = base/hypotenuse, tan = perpendicular/base; sin 30° = ½, cos 60° = ½, tan 45° = 1.",
         topics=["maths-5-5"], topics_daroga=["maths-1-5"],
         keywords_hi=["sin", "cos", "tan", "त्रिकोणमिति", "त्रिकोणमितीय", "ज्या", "कोज्या", "स्पर्शज्या", "cosec", "sec", "cot", "ऊँचाई और दूरी", "उन्नयन कोण", "अवनमन कोण"],
         subjects=["maths"])
def trig():
    d = D(1240)
    d.header("त्रिकोणमिति (Trigonometry)", "समकोण त्रिभुज में कोण θ के लिए")
    A, B, C = (80, 520), (420, 520), (420, 260)
    d.poly([A, B, C], fill="#22344A", stroke=LIME, sw=4)
    d.path(f"M {B[0]-24} {B[1]} L {B[0]-24} {B[1]-24} L {B[0]} {B[1]-24}", stroke=WHITE, sw=2)
    d.path(f"M {A[0]+60} {A[1]} A 60 60 0 0 0 {A[0]+60*math.cos(math.atan2(260,340)):.1f} {A[1]-60*math.sin(math.atan2(260,340)):.1f}", stroke=YELLOW, sw=3)
    d.text(A[0] + 72, A[1] - 16, "θ", 26, YELLOW, 800)
    d.text(250, 552, "आधार (B)", 22, CYAN, 800, "middle")
    d.text(432, 395, "लंब (P)", 22, ORANGE, 800)
    d.text(220, 370, "कर्ण (H)", 22, PINK, 800, "end")
    defs = [("sin θ = P / H", "cosec θ = H / P"), ("cos θ = B / H", "sec θ = H / B"), ("tan θ = P / B", "cot θ = B / P")]
    for i, (a, b) in enumerate(defs):
        y = 220 + i * 100
        d.rect(560, y, 480, 84, fill=CARD, r=12)
        d.text(585, y + 52, a, 27, LIME, 800)
        d.text(1020, y + 52, b, 22, GREY, 700, "end")
    d.text(560, 560, "याद: 'लाल / कला / लाआ' → sin = लं/क, cos = आ/क, tan = लं/आ", 19, GREY, 600)
    rows = [["कोण", "0°", "30°", "45°", "60°", "90°"],
            ["sin", "0", "1/2", "1/√2", "√3/2", "1"],
            ["cos", "1", "√3/2", "1/√2", "1/2", "0"],
            ["tan", "0", "1/√3", "1", "√3", "अपरिभाषित"]]
    y = d.table(40, 610, [160, 160, 160, 160, 160, 200], rows, size=26, pad=12, colors=[LIME, WHITE, WHITE, WHITE, WHITE, WHITE], weights=[800, 700, 700, 700, 700, 700], aligns=["start"] + ["middle"] * 5)
    y = formula_cards(d, y + 30, [("सर्वसमिकाएँ", ["sin²θ + cos²θ = 1", "1 + tan²θ = sec²θ", "1 + cot²θ = cosec²θ"], CYAN),
                                  ("पूरक कोण", ["sin(90° − θ) = cos θ", "tan(90° − θ) = cot θ", "sec(90° − θ) = cosec θ"], ORANGE)], 2, 200, 22)
    d.h = y + 40
    d.footer()
    return d


# ---------------------------------------------------------------- angles & parallel lines
@diagram(id="math-angles-parallel-lines", title_hi="कोणों के प्रकार और समांतर रेखाएँ-तिर्यक रेखा", title_en="Types of angles; parallel lines and a transversal",
         caption_hi="संगत कोण बराबर, एकांतर कोण बराबर, एक ही ओर के अंतः कोणों का योग 180°; शीर्षाभिमुख कोण बराबर।",
         caption_en="Corresponding angles equal, alternate angles equal, co-interior angles sum to 180°; vertically opposite angles equal.",
         topics=["maths-5-4"], topics_daroga=["maths-1-6"],
         keywords_hi=["कोण", "न्यून कोण", "अधिक कोण", "समकोण", "ऋजु कोण", "प्रतिवर्ती", "संगत कोण", "एकांतर कोण", "शीर्षाभिमुख", "पूरक कोण", "संपूरक कोण", "तिर्यक रेखा", "समांतर रेखाएँ", "बहुभुज"],
         subjects=["maths"])
def angles():
    d = D(1260)
    d.header("कोण और समांतर रेखाएँ", "रेखागणित के प्रश्नों की नींव")
    kinds = [("न्यून", "0°–90°", 50), ("समकोण", "= 90°", 90), ("अधिक", "90°–180°", 130), ("ऋजु", "= 180°", 180), ("प्रतिवर्ती", "180°–360°", 250)]
    for i, (nm, rng, a) in enumerate(kinds):
        x = 40 + i * 202
        d.rect(x, 170, 186, 220, fill=CARD, r=14)
        ox, oy = x + 93, 300
        d.line(ox, oy, ox + 70, oy, WHITE, 3)
        ex, ey = ox + 70 * math.cos(math.radians(a)), oy - 70 * math.sin(math.radians(a))
        d.line(ox, oy, ex, ey, WHITE, 3)
        large = 1 if a > 180 else 0
        d.path(f"M {ox+28} {oy} A 28 28 0 {large} 0 {ox+28*math.cos(math.radians(a)):.1f} {oy-28*math.sin(math.radians(a)):.1f}", stroke=LIME, sw=3)
        d.text(x + 93, 350, nm, 23, LIME, 800, "middle")
        d.text(x + 93, 378, rng, 19, GREY, 600, "middle")
    # parallel lines
    y1, y2 = 520, 700
    d.line(80, y1, 640, y1, CYAN, 4); d.line(80, y2, 640, y2, CYAN, 4)
    d.text(650, y1 + 8, "l", 24, CYAN, 800); d.text(650, y2 + 8, "m", 24, CYAN, 800)
    t0, t1 = (220, 430), (500, 790)
    d.line(*t0, *t1, ORANGE, 4)
    d.text(510, 800, "तिर्यक रेखा", 20, ORANGE, 700)

    def X(y): return t0[0] + (t1[0] - t0[0]) * (y - t0[1]) / (t1[1] - t0[1])
    labels = {1: (-1, -1), 2: (1, -1), 3: (-1, 1), 4: (1, 1)}
    for yy, base in ((y1, 0), (y2, 4)):
        xx = X(yy)
        for k, (sx, sy) in labels.items():
            d.text(xx + sx * 34 + (8 if sx > 0 else -8), yy + sy * 28 + 8, str(base + k), 22, YELLOW if (base + k) in (3, 6) else WHITE, 800, "middle")
    rows = [["संबंध", "जोड़े (चित्र अनुसार)", "नियम"],
            ["संगत कोण", "1–5, 2–6, 3–7, 4–8", "बराबर"],
            ["एकांतर अंतः कोण", "3–6, 4–5", "बराबर"],
            ["एक ही ओर के अंतः कोण", "3–5, 4–6", "योग 180°"],
            ["शीर्षाभिमुख कोण", "1–4, 2–3, 5–8, 6–7", "बराबर"]]
    d.table(690, 450, [190, 0.1, 160][0:1] + [0] if False else [150, 0], [[r[0], ""] for r in rows], size=1) if False else None
    yb = d.table(40, 830, [330, 420, 250], rows, size=22, pad=9, colors=[LIME, WHITE, YELLOW], weights=[700, 600, 700])
    d.rect(700, 440, 340, 340, fill=CARD, r=14)
    d.mtext(720, 485, "पूरक कोण: योग 90°\nसंपूरक कोण: योग 180°\nरैखिक युग्म: योग 180°\n\nn भुजा वाले बहुभुज:\nअंतः कोणों का योग\n= (n − 2) × 180°\nसम बहुभुज का प्रत्येक\nबाह्य कोण = 360°/n", 21, WHITE, 600)
    d.h = yb + 60
    d.footer()
    return d


# ---------------------------------------------------------------- speed distance
@diagram(id="math-speed-distance-time", title_hi="चाल, दूरी, समय — रेलगाड़ी और नाव के सूत्र", title_en="Speed, distance, time — train and boat formulas",
         caption_hi="दूरी = चाल × समय; km/h × 5/18 = m/s; धारा के अनुकूल u + v, प्रतिकूल u − v।",
         caption_en="Distance = speed × time; km/h × 5/18 = m/s; downstream u + v, upstream u − v.",
         topics=["maths-4-6"], topics_daroga=["maths-1-13"],
         keywords_hi=["चाल", "दूरी", "समय", "रेलगाड़ी", "ट्रेन", "प्लेटफॉर्म", "खंभे", "नाव", "धारा", "धारा के अनुकूल", "धारा के प्रतिकूल", "औसत चाल", "सापेक्ष चाल", "5/18", "किमी/घंटा"],
         subjects=["maths"])
def speed():
    d = D(1260)
    d.header("चाल, दूरी और समय", "मात्रक एक जैसे रखें: km–h या m–s")
    cx, cy = 230, 360
    d.poly([(cx, cy - 170), (cx - 190, cy + 140), (cx + 190, cy + 140)], fill=CARD2, stroke=LIME, sw=4)
    d.line(cx - 95, cy - 15, cx + 95, cy - 15, LIME, 4); d.line(cx, cy - 15, cx, cy + 140, LIME, 4)
    d.text(cx, cy - 50, "D", 56, WHITE, 800, "middle"); d.text(cx - 70, cy + 95, "S", 56, WHITE, 800, "middle"); d.text(cx + 70, cy + 95, "T", 56, WHITE, 800, "middle")
    d.text(cx, cy + 190, "D = S × T · S = D/T · T = D/S", 22, LIME, 700, "middle")
    d.rect(480, 190, 560, 200, fill=CARD, stroke=ORANGE, sw=2, r=14)
    d.text(760, 245, "km/h → m/s : × 5/18", 32, ORANGE, 800, "middle")
    d.text(760, 300, "m/s → km/h : × 18/5", 32, ORANGE, 800, "middle")
    d.text(760, 350, "उदा. 72 km/h = 72 × 5/18 = 20 m/s", 21, WHITE, 600, "middle")
    d.rect(480, 410, 560, 130, fill=CARD, stroke=CYAN, sw=2, r=14)
    d.text(760, 455, "औसत चाल (समान दूरी, x व y चाल)", 21, CYAN, 800, "middle")
    d.text(760, 505, "= 2xy / (x + y)", 32, WHITE, 800, "middle")
    y = formula_cards(d, 590, [("रेलगाड़ी (लंबाई L)", ["खंभा/व्यक्ति पार: समय = L / चाल", "प्लेटफ़ॉर्म पार: (L + प्लेटफ़ॉर्म) / चाल", "विपरीत दिशा: सापेक्ष चाल = S₁ + S₂", "एक ही दिशा: सापेक्ष चाल = S₁ − S₂"], PINK),
                              ("नाव (शांत जल में u, धारा v)", ["धारा के अनुकूल = u + v", "धारा के प्रतिकूल = u − v", "u = (अनुकूल + प्रतिकूल) / 2", "v = (अनुकूल − प्रतिकूल) / 2"], CYAN)], 2, 260, 21)
    d.h = y + 40
    d.footer()
    return d


# ---------------------------------------------------------------- SI vs CI
@diagram(id="math-simple-compound-interest", title_hi="साधारण ब्याज बनाम चक्रवृद्धि ब्याज", title_en="Simple interest vs compound interest",
         caption_hi="SI = PRT/100 हर वर्ष समान; CI में ब्याज पर भी ब्याज; 2 वर्ष का अंतर = P(R/100)²।",
         caption_en="SI = PRT/100, same every year; CI earns interest on interest; 2-year difference = P(R/100)².",
         topics=["maths-3-5", "maths-3-6"], topics_daroga=["maths-1-8", "maths-1-17"],
         keywords_hi=["साधारण ब्याज", "चक्रवृद्धि ब्याज", "मूलधन", "मिश्रधन", "ब्याज दर", "चक्रवृद्धि", "PRT/100", "छमाही", "वार्षिक", "अंतर"],
         subjects=["maths"])
def interest():
    d = D(1240)
    d.header("साधारण बनाम चक्रवृद्धि ब्याज", "उदाहरण: मूलधन P = ₹1000, दर R = 10% वार्षिक")
    data = [(0, 1000, 1000), (1, 1100, 1100), (2, 1200, 1210), (3, 1300, 1331)]
    ox, oy = 120, 700
    sc = 0.7
    d.line(ox, oy, 1010, oy, LINE, 3)
    for i, (yr, si, ci) in enumerate(data):
        x = ox + 60 + i * 225
        hs, hc = (si - 700) * sc, (ci - 700) * sc
        d.rect(x, oy - hs, 80, hs, fill=CYAN, r=6)
        d.rect(x + 90, oy - hc, 80, hc, fill=ORANGE, r=6)
        d.text(x + 40, oy - hs - 12, f"{si}", 21, CYAN, 800, "middle")
        d.text(x + 130, oy - hc - 12, f"{ci}", 21, ORANGE, 800, "middle")
        d.text(x + 85, oy + 36, f"{yr} वर्ष", 21, WHITE, 700, "middle")
    d.rect(140, 165, 24, 24, fill=CYAN, r=4); d.text(174, 185, "साधारण (हर वर्ष +100)", 22, WHITE)
    d.rect(560, 165, 24, 24, fill=ORANGE, r=4); d.text(594, 185, "चक्रवृद्धि (ब्याज पर भी ब्याज)", 22, WHITE)
    d.text(ox - 10, oy + 6, "₹700", 16, GREY, 400, "end")
    d.text(560, 770, "ऊँचाई ₹700 से ऊपर दिखाई गई है (अंतर स्पष्ट करने हेतु)", 18, GREY, 400, "middle")
    y = formula_cards(d, 800, [("साधारण ब्याज (SI)", ["SI = P × R × T / 100", "मिश्रधन A = P + SI"], CYAN),
                              ("चक्रवृद्धि ब्याज (CI)", ["A = P (1 + R/100)ᵀ", "CI = A − P"], ORANGE)], 2, 160, 23)
    d.rect(40, y + 10, 1000, 200, fill=CARD2, r=14)
    d.mtext(64, y + 52, "• CI − SI (2 वर्ष) = P (R/100)² → यहाँ 1000 × 0.01 = ₹10 ✓\n"
                        "• CI − SI (3 वर्ष) = P (R/100)² (3 + R/100) → 1000 × 0.01 × 3.1 = ₹31 ✓\n"
                        "• छमाही चक्रवृद्धि: दर R/2 और समय 2T लें · पहले वर्ष में SI = CI (वार्षिक चक्रवृद्धि पर)", 21, WHITE, maxw=960)
    d.h = y + 270
    d.footer()
    return d
