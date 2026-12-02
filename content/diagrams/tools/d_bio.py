from lib import *
import math


# ---------------------------------------------------------------- heart
@diagram(id="bio-heart", title_hi="मानव हृदय: चार कक्ष, कपाट और रक्त-प्रवाह",
         title_en="Human heart: four chambers, valves and blood flow",
         caption_hi="दायाँ भाग अशुद्ध रक्त, बायाँ भाग शुद्ध रक्त; बाएँ निलय की दीवार सबसे मोटी।",
         caption_en="Right side carries deoxygenated blood, left side oxygenated; left ventricle has the thickest wall.",
         topics=["bio-1-1"], topics_daroga=["bio-1-10", "bio-1-11", "bio-1-15"],
         keywords_hi=["हृदय", "निलय", "अलिंद", "महाधमनी", "कपाट", "वाल्व", "महाशिरा", "फुफ्फुसीय", "धड़कन", "पेसमेकर", "हृदय गति", "रक्त परिसंचरण"],
         subjects=["bio"])
def heart():
    d = D(1290)
    y0 = d.header("मानव हृदय: कक्ष, कपाट और रक्त-प्रवाह",
                  "सामने से देखने पर — हृदय का दायाँ भाग चित्र में बाईं ओर दिखता है")
    d.g(0, 60)
    BLU, RD = "#2B4C86", "#8A2F3A"
    # vessels (draw first, chambers on top)
    # SVC
    d.rect(280, 205, 46, 140, fill=BLU, stroke=BLUE, sw=3, r=8)
    d.arrow(303, 215, 303, 320, WHITE, 3)
    # IVC
    d.path("M 150 860 L 150 455 L 270 455", stroke=BLUE, sw=44, join="round")
    d.path("M 150 860 L 150 455 L 270 455", stroke=BLU, sw=36, join="round")
    d.arrow_path("M 150 850 L 150 455 L 255 455", WHITE, 3)
    # pulmonary trunk (from RV, going up)
    d.rect(470, 175, 50, 360, fill=BLU, stroke=BLUE, sw=3, r=8)
    d.arrow(495, 500, 495, 190, WHITE, 3)
    # aorta: up and arch to right
    d.path("M 585 540 L 585 250 Q 585 170 680 170 L 900 170 Q 965 170 965 240 L 965 300",
           stroke=RED, sw=50)
    d.path("M 585 540 L 585 250 Q 585 170 680 170 L 900 170 Q 965 170 965 240 L 965 300",
           stroke=RD, sw=42)
    d.arrow_path("M 585 520 L 585 250 Q 585 180 680 180 L 900 180 Q 960 180 963 240 L 963 290", WHITE, 3)
    # pulmonary veins into LA
    for yy in (395, 455):
        d.rect(815, yy - 17, 165, 34, fill=RD, stroke=RED, sw=3, r=8)
        d.arrow(975, yy, 830, yy, WHITE, 3)
    # chambers
    d.rect(255, 330, 210, 170, fill=BLU, stroke=BLUE, sw=4, r=26)          # RA
    d.path("M 255 520 L 530 520 L 530 760 Q 450 860 330 820 Q 255 790 255 720 Z", fill=BLU, stroke=BLUE, sw=4)  # RV
    d.rect(615, 330, 210, 170, fill=RD, stroke=RED, sw=4, r=26)           # LA
    d.path("M 550 520 L 825 520 L 825 700 Q 800 860 560 830 L 550 820 Z", fill=RD, stroke=RED, sw=10)  # LV thick
    d.line(540, 515, 540, 830, LINE, 6)  # septum
    # chamber labels
    d.text(360, 405, "दायाँ अलिंद", 30, WHITE, 800, "middle")
    d.text(360, 440, "(Right Atrium)", 22, GREY, 400, "middle")
    d.text(395, 640, "दायाँ निलय", 30, WHITE, 800, "middle")
    d.text(395, 675, "(Right Ventricle)", 22, GREY, 400, "middle")
    d.text(720, 405, "बायाँ अलिंद", 30, WHITE, 800, "middle")
    d.text(720, 440, "(Left Atrium)", 22, GREY, 400, "middle")
    d.text(690, 640, "बायाँ निलय", 30, WHITE, 800, "middle")
    d.text(690, 675, "(Left Ventricle)", 22, GREY, 400, "middle")
    d.text(690, 760, "सबसे मोटी दीवार", 22, LIME, 600, "middle")
    # valves (lime flaps)
    def flaps(x, y, n):
        for i in range(n):
            cx = x + i * 34
            d.poly([(cx, y), (cx + 26, y), (cx + 13, y + 26)], fill=LIME, stroke=LIME, sw=2)
    flaps(300, 503, 3)   # tricuspid
    flaps(665, 503, 2)   # bicuspid
    d.poly([(478, 540), (512, 540), (495, 520)], fill=LIME, stroke=LIME, sw=2)  # pulmonary semilunar
    d.poly([(568, 545), (602, 545), (585, 525)], fill=LIME, stroke=LIME, sw=2)  # aortic semilunar
    # valve labels inside ventricles
    d.text(380, 565, "त्रिवलनी कपाट (Tricuspid)", 20, LIME, 600, "middle")
    d.text(700, 565, "द्विवलनी कपाट (Mitral)", 20, LIME, 600, "middle")
    d.text(30, 240, "ऊर्ध्व महाशिरा", 24, WHITE, 600)
    d.text(30, 268, "(Superior vena cava)", 20, GREY)
    d.line(220, 250, 278, 250, GREY, 2)
    d.text(20, 905, "निम्न महाशिरा (Inferior vena cava) — शरीर से अशुद्ध रक्त", 22, WHITE, 600)
    d.text(372, 150, "फुफ्फुसीय धमनी (Pulmonary artery)", 22, WHITE, 600, "middle")
    d.text(372, 122, "↑ फेफड़ों की ओर", 22, BLUE, 600, "middle")
    d.text(790, 140, "महाधमनी (Aorta) → पूरे शरीर की ओर", 22, WHITE, 600, "middle")
    d.mtext(850, 515, "फुफ्फुसीय शिरा\n(Pulmonary vein)\n← फेफड़ों से", 20, WHITE, 600)
    d.endg()
    # legend + flow strip
    y = 1000
    d.rect(40, y, 26, 26, fill=BLU, stroke=BLUE, r=6)
    d.text(76, y + 22, "अशुद्ध रक्त (CO_{2} अधिक)", 24, WHITE)
    d.rect(420, y, 26, 26, fill=RD, stroke=RED, r=6)
    d.text(456, y + 22, "शुद्ध रक्त (O_{2} अधिक)", 24, WHITE)
    d.rect(760, y, 26, 26, fill=LIME, r=6)
    d.text(796, y + 22, "कपाट (Valve)", 24, WHITE)
    y = 1050
    d.rect(40, y, 1000, 190, fill=CARD, r=16)
    d.text(64, y + 40, "रक्त-प्रवाह का क्रम", 26, LIME, 800)
    d.mtext(64, y + 80, "शरीर → महाशिरा → दायाँ अलिंद → दायाँ निलय → फुफ्फुसीय धमनी → फेफड़े → "
                        "फुफ्फुसीय शिरा → बायाँ अलिंद → बायाँ निलय → महाधमनी → शरीर", 25, WHITE, 400, maxw=950)
    d.text(64, y + 172, "धमनियों के मुहाने पर अर्धचंद्र कपाट; फुफ्फुसीय धमनी में अशुद्ध, फुफ्फुसीय शिरा में शुद्ध रक्त।", 22, GREY)
    d.footer()
    return d


# ---------------------------------------------------------------- double circulation
@diagram(id="bio-double-circulation", title_hi="दोहरा परिसंचरण (Double Circulation)",
         title_en="Double circulation in humans",
         caption_hi="एक चक्कर में रक्त दो बार हृदय से गुजरता है: फेफड़ों वाला और शरीर वाला परिपथ।",
         caption_en="Blood passes through the heart twice per round: pulmonary and systemic circuits.",
         topics=["bio-1-1"], topics_daroga=["bio-1-11"],
         keywords_hi=["परिसंचरण", "दोहरा", "हृदय", "फेफड़", "धमनी", "शिरा", "ऑक्सीजनित", "विऑक्सीजनित", "शुद्ध रक्त", "अशुद्ध रक्त"],
         subjects=["bio"])
def double_circ():
    d = D(1120)
    d.header("दोहरा परिसंचरण", "मनुष्य में रक्त एक पूरे चक्कर में दो बार हृदय से होकर जाता है")
    BLU, RD = "#2B4C86", "#8A2F3A"
    # lungs box
    d.rect(340, 190, 400, 110, fill=CARD2, stroke=CYAN, sw=3, r=20)
    d.text(540, 245, "फेफड़े (Lungs)", 32, WHITE, 800, "middle")
    d.text(540, 282, "CO_{2} बाहर, O_{2} अंदर", 22, CYAN, 600, "middle")
    # body box
    d.rect(340, 820, 400, 110, fill=CARD2, stroke=ORANGE, sw=3, r=20)
    d.text(540, 875, "शरीर के अंग (Body)", 32, WHITE, 800, "middle")
    d.text(540, 912, "O_{2} दी, CO_{2} ली", 22, ORANGE, 600, "middle")
    # heart 2x2
    hx, hy = 400, 440
    d.rect(hx, hy, 135, 105, fill=BLU, stroke=BLUE, r=14); d.text(hx + 67, hy + 62, "दा. अलिंद", 24, WHITE, 600, "middle")
    d.rect(hx, hy + 115, 135, 115, fill=BLU, stroke=BLUE, r=14); d.text(hx + 67, hy + 180, "दा. निलय", 24, WHITE, 600, "middle")
    d.rect(hx + 145, hy, 135, 105, fill=RD, stroke=RED, r=14); d.text(hx + 212, hy + 62, "बा. अलिंद", 24, WHITE, 600, "middle")
    d.rect(hx + 145, hy + 115, 135, 115, fill=RD, stroke=RED, r=14); d.text(hx + 212, hy + 180, "बा. निलय", 24, WHITE, 600, "middle")
    d.text(540, hy - 18, "हृदय", 26, LIME, 800, "middle")
    # pulmonary circuit: RV -> lungs (blue, left), lungs -> LA (red, right)
    d.arrow_path(f"M {hx} {hy+175} L 250 {hy+175} L 250 245 L 330 245", BLUE, 7)
    d.arrow_path(f"M 750 245 L 830 245 L 830 {hy+50} L {hx+290} {hy+50}", RED, 7)
    # systemic: LV -> body (red, right), body -> RA (blue, left)
    d.arrow_path(f"M {hx+280} {hy+175} L 900 {hy+175} L 900 875 L 750 875", RED, 7)
    d.arrow_path(f"M 330 875 L 160 875 L 160 {hy+50} L {hx-10} {hy+50}", BLUE, 7)
    # labels
    d.mtext(30, 330, "फुफ्फुसीय धमनी\n(अशुद्ध रक्त)", 22, BLUE, 600)
    d.mtext(850, 330, "फुफ्फुसीय शिरा\n(शुद्ध रक्त)", 22, RED, 600)
    d.mtext(915, 760, "महाधमनी\n(शुद्ध रक्त)", 22, RED, 600)
    d.mtext(20, 760, "महाशिरा\n(अशुद्ध रक्त)", 22, BLUE, 600)
    d.pill(540, 335, "फुफ्फुसीय परिपथ (Pulmonary)", 22, CYAN, BG, 800, anchor="middle")
    d.pill(540, 740, "दैहिक परिपथ (Systemic)", 22, ORANGE, BG, 800, anchor="middle")
    d.rect(40, 960, 1000, 120, fill=CARD, r=16)
    d.mtext(64, 1005, "पक्षी और स्तनधारी: 4 कक्ष वाला हृदय, शुद्ध व अशुद्ध रक्त नहीं मिलता। "
                      "मछली: 2 कक्ष (एकल परिसंचरण); मेंढक व अधिकतर सरीसृप: 3 कक्ष।", 24, WHITE, maxw=950)
    d.footer()
    return d


# ---------------------------------------------------------------- blood groups
@diagram(id="bio-blood-groups", title_hi="ABO रक्त समूह: प्रतिजन, प्रतिरक्षी और आधान",
         title_en="ABO blood groups: antigens, antibodies and transfusion",
         caption_hi="O सर्वदाता, AB सर्वग्राही; RBC पर प्रतिजन, प्लाज़्मा में प्रतिरक्षी।",
         caption_en="O is the universal donor, AB the universal recipient; antigens on RBCs, antibodies in plasma.",
         topics=["bio-1-1"], topics_daroga=["bio-1-22", "bio-1-10"],
         keywords_hi=["रक्त समूह", "रक्त वर्ग", "सर्वदाता", "सर्वग्राही", "प्रतिजन", "एंटीजन", "प्रतिरक्षी", "एंटीबॉडी", "लैंडस्टीनर", "Rh", "आधान"],
         subjects=["bio"])
def blood_groups():
    d = D(1180)
    d.header("ABO रक्त समूह", "RBC की सतह पर प्रतिजन (Antigen), प्लाज़्मा में प्रतिरक्षी (Antibody)")
    groups = [("A", ["A"], "एंटी-B (b)", RED), ("B", ["B"], "एंटी-A (a)", BLUE),
              ("AB", ["A", "B"], "कोई नहीं", VIOLET), ("O", [], "a और b दोनों", ORANGE)]
    for i, (g, ag, ab, col) in enumerate(groups):
        cx = 150 + i * 260
        cy = 300
        d.circle(cx, cy, 78, fill="#5A2430", stroke=RED, sw=4)
        d.circle(cx, cy, 34, fill="#6E2C3A", stroke="none")
        # antigens on surface
        n = 10
        for k in range(n):
            a = 2 * math.pi * k / n
            px, py = cx + 90 * math.cos(a), cy + 90 * math.sin(a)
            if not ag:
                continue
            kind = ag[k % len(ag)]
            if kind == "A":
                d.poly([(px, py - 10), (px - 9, py + 7), (px + 9, py + 7)], fill=LIME, stroke=LIME, sw=1)
            else:
                d.rect(px - 8, py - 8, 16, 16, fill=CYAN, r=2)
        d.text(cx, cy + 14, g, 44, WHITE, 800, "middle")
    d.poly([(70, 450), (61, 467), (79, 467)], fill=LIME, stroke=LIME, sw=1)
    d.text(90, 466, "= प्रतिजन A", 24, WHITE)
    d.rect(300, 452, 16, 16, fill=CYAN, r=2)
    d.text(326, 466, "= प्रतिजन B", 24, WHITE)
    d.text(560, 466, "O में कोई प्रतिजन नहीं", 24, GREY)
    rows = [["समूह", "प्रतिजन (RBC पर)", "प्रतिरक्षी (प्लाज़्मा)", "दे सकता है", "ले सकता है"],
            ["A", "A", "एंटी-B", "A, AB", "A, O"],
            ["B", "B", "एंटी-A", "B, AB", "B, O"],
            ["AB", "A और B", "कोई नहीं", "केवल AB", "सभी से (सर्वग्राही)"],
            ["O", "कोई नहीं", "एंटी-A और एंटी-B", "सभी को (सर्वदाता)", "केवल O"]]
    y = d.table(40, 510, [110, 210, 250, 210, 220], rows, size=25,
                colors=[LIME, WHITE, WHITE, WHITE, WHITE], weights=[800, 400, 400, 400, 400])
    d.rect(40, y + 30, 1000, 230, fill=CARD, r=16)
    d.text(64, y + 75, "याद रखें", 26, LIME, 800)
    d.mtext(64, y + 115, "• ABO समूह की खोज: कार्ल लैंडस्टीनर।\n"
                         "• Rh कारक: RBC पर D-प्रतिजन हो तो Rh+, न हो तो Rh−।\n"
                         "• O− सबसे सुरक्षित दाता, AB+ सबसे व्यापक ग्राही।\n"
                         "• Rh− माँ के Rh+ भ्रूण में समस्या: एरिथ्रोब्लास्टोसिस फीटेलिस।", 24, WHITE)
    d.footer()
    return d


# ---------------------------------------------------------------- blood components
@diagram(id="bio-blood-components", title_hi="रक्त के घटक: प्लाज़्मा, RBC, WBC, प्लेटलेट्स",
         title_en="Components of blood",
         caption_hi="रक्त ≈ 55% प्लाज़्मा + 45% कणिकाएँ; RBC ऑक्सीजन, WBC रक्षा, प्लेटलेट्स थक्का।",
         caption_en="Blood is about 55% plasma and 45% cells; RBCs carry oxygen, WBCs defend, platelets clot.",
         topics=["bio-1-1"], topics_daroga=["bio-1-10"],
         keywords_hi=["रक्त", "लाल रक्त कणिका", "RBC", "WBC", "श्वेत रक्त", "प्लेटलेट", "बिंबाणु", "प्लाज़्मा", "प्लाज्मा", "हीमोग्लोबिन", "थक्का", "प्लीहा"],
         subjects=["bio"])
def blood_comp():
    d = D(1160)
    d.header("रक्त के घटक", "अपकेंद्रण (centrifuge) करने पर रक्त दो परतों में बँट जाता है")
    # test tube
    tx, ty, tw, th = 120, 200, 150, 560
    d.rect(tx, ty + th * 0.0, tw, th * 0.55, fill="#C9A227", r=0, opacity=0.85)
    d.rect(tx, ty + th * 0.55, tw, 14, fill="#EEE", r=0)
    d.rect(tx, ty + th * 0.55 + 14, tw, th * 0.45 - 14, fill="#8A1C2A", r=0)
    d.path(f"M {tx} {ty-30} L {tx} {ty+th} Q {tx} {ty+th+60} {tx+tw/2} {ty+th+60} Q {tx+tw} {ty+th+60} {tx+tw} {ty+th} L {tx+tw} {ty-30}",
           stroke=LINE, sw=5)
    d.path(f"M {tx} {ty+th} Q {tx} {ty+th+56} {tx+tw/2} {ty+th+56} Q {tx+tw} {ty+th+56} {tx+tw} {ty+th} Z", fill="#8A1C2A", stroke="none")
    d.text(tx + tw / 2, ty + th * 0.28, "~55%", 32, BG, 800, "middle")
    d.text(tx + tw / 2, ty + th * 0.8, "~45%", 32, WHITE, 800, "middle")
    # labels
    x = 330
    d.line(tx + tw + 5, ty + th * 0.27, x - 10, ty + th * 0.27 - 60, GREY, 2)
    d.label_box(x, 190, 700, "प्लाज़्मा (Plasma)", 30, CARD2, YELLOW, 800,
                sub="हल्का पीला द्रव; लगभग 90% जल + प्रोटीन, ग्लूकोस, लवण, हार्मोन। पोषक व अपशिष्ट पदार्थों का परिवहन।",
                subsize=23, subcolor=WHITE, anchor="start")
    d.line(tx + tw + 5, ty + th * 0.555, x - 10, 440, GREY, 2)
    d.text(x, 450, "सफ़ेद पतली परत = WBC + प्लेटलेट्स", 22, GREY)
    d.line(tx + tw + 5, ty + th * 0.8, x - 10, 560, GREY, 2)
    cells = [("लाल रक्त कणिका — RBC (Erythrocyte)", RED,
              "हीमोग्लोबिन से O_{2} ढोती है; केंद्रक नहीं; जीवन ≈ 120 दिन; लाल अस्थि-मज्जा में बनती; प्लीहा = RBC का कब्रिस्तान"),
             ("श्वेत रक्त कणिका — WBC (Leucocyte)", WHITE,
              "रोगाणुओं से रक्षा (प्रतिरक्षा); केंद्रक होता है; संख्या RBC से बहुत कम"),
             ("प्लेटलेट्स / बिंबाणु (Thrombocyte)", VIOLET,
              "चोट पर रक्त का थक्का बनाने में सहायक; डेंगू में संख्या घटती है")]
    y = 480
    for name, col, desc in cells:
        _, _, _, h = d.label_box(x, y, 700, name, 26, CARD2, col, 800, sub=desc, subsize=22, subcolor=WHITE, anchor="start")
        y += h + 16
    d.rect(40, 940, 1000, 170, fill=CARD, r=16)
    d.mtext(64, 985, "• वयस्क में रक्त ≈ 5–6 लीटर; pH ≈ 7.4 (हल्का क्षारीय)\n"
                     "• थक्का बनने में विटामिन K आवश्यक; हीमोफ़ीलिया में थक्का बहुत देर से बनता\n"
                     "• हीमोग्लोबिन में लौह (Fe) होता है", 24, WHITE)
    d.footer()
    return d


# ---------------------------------------------------------------- eye
@diagram(id="bio-eye", title_hi="मानव नेत्र की संरचना", title_en="Structure of the human eye",
         caption_hi="लेंस रेटिना पर वास्तविक और उल्टा प्रतिबिंब बनाता है; दृक् तंत्रिका संकेत मस्तिष्क तक ले जाती है।",
         caption_en="The lens forms a real, inverted image on the retina; the optic nerve carries signals to the brain.",
         topics=["bio-1-4", "physics-2-4"], topics_daroga=["bio-1-9", "bio-1-35"],
         keywords_hi=["नेत्र", "आँख", "रेटिना", "दृष्टिपटल", "कॉर्निया", "स्वच्छ मंडल", "पुतली", "परितारिका", "आइरिस", "अंध बिंदु", "पीत बिंदु", "दृक् तंत्रिका", "शलाका", "शंकु", "नेत्र लेंस", "सिलियरी"],
         subjects=["bio", "physics"])
def eye():
    d = D(1200)
    d.header("मानव नेत्र (Human Eye)", "प्रकाश बाईं ओर से प्रवेश करता है — क्षैतिज काट (cross-section)")
    cx, cy, R = 560, 560, 250
    # sclera + choroid + retina
    d.circle(cx, cy, R, fill="#232B3A", stroke=LINE, sw=6)                   # sclera (outer)
    d.circle(cx, cy, R - 12, fill="none", stroke="#8C5A3C", sw=8)           # choroid
    # retina: arc on back part (from ~ -125deg to 125deg measured from +x)
    a1, a2 = math.radians(-128), math.radians(128)
    rr = R - 24
    d.path(f"M {cx+rr*math.cos(a1):.1f} {cy+rr*math.sin(a1):.1f} A {rr} {rr} 0 1 1 {cx+rr*math.cos(a2):.1f} {cy+rr*math.sin(a2):.1f}",
           stroke=PINK, sw=8)
    # cornea bulge on the left
    d.path(f"M {cx-R*0.80:.1f} {cy-R*0.60:.1f} Q {cx-R-110:.1f} {cy} {cx-R*0.80:.1f} {cy+R*0.60:.1f}", fill="#22344A", stroke=CYAN, sw=6)
    # aqueous humour region label inside cornea
    # iris (two bars) and pupil gap
    ix = cx - R * 0.74
    d.rect(ix - 8, cy - R * 0.66, 18, R * 0.66 - 45, fill="#6B4F2A", stroke=ORANGE, sw=3, r=6)
    d.rect(ix - 8, cy + 45, 18, R * 0.66 - 45, fill="#6B4F2A", stroke=ORANGE, sw=3, r=6)
    # ciliary bodies
    d.ellipse(ix + 32, cy - R * 0.70, 26, 14, fill="#3F5D3A", stroke=GREEN, sw=3)
    d.ellipse(ix + 32, cy + R * 0.70, 26, 14, fill="#3F5D3A", stroke=GREEN, sw=3)
    # lens
    lx = ix + 60
    d.ellipse(lx, cy, 38, 92, fill="#2F4F6F", stroke=WHITE, sw=4)
    # suspensory ligaments
    for s in (-1, 1):
        for k in range(4):
            d.line(ix + 34 + k * 4, cy + s * (R * 0.70 - 12), lx - 10 + k * 8, cy + s * (78 + k * 3), GREY, 1.5)
    # optic nerve at back (slightly below axis)
    on_y = cy + 55
    d.path(f"M {cx+R-10} {on_y-30} L {cx+R+150} {on_y-22} L {cx+R+150} {on_y+42} L {cx+R-10} {on_y+50} Z",
           fill="#5C4A1E", stroke=YELLOW, sw=3)
    # blind spot & yellow spot
    d.circle(cx + R - 20, on_y + 10, 9, fill=DIM, stroke=WHITE, sw=2)
    d.circle(cx + R - 26, cy - 2, 10, fill=YELLOW, stroke="none")
    # light rays converge on fovea (yellow spot); real inverted image
    fx = cx + R - 30
    for yy in (cy - 30, cy + 30):
        d.line(80, yy, lx, yy, LIME, 2.5, opacity=0.9)
        d.line(lx, yy, fx, cy, LIME, 2.5, opacity=0.9)
    d.mid_arrow(80, cy - 30, lx, cy - 30, LIME, 2, 0.4, 13)
    d.mid_arrow(80, cy + 30, lx, cy + 30, LIME, 2, 0.4, 13)
    d.text(cx + 70, cy - 120, "काचाभ द्रव", 24, GREY, 600, "middle")
    d.text(cx + 70, cy - 92, "(Vitreous humour)", 20, GREY, 400, "middle")
    d.text(ix - 45, cy - 70, "जलीय", 18, GREY, 600, "middle")
    d.text(ix - 45, cy - 48, "द्रव", 18, GREY, 600, "middle")
    # labels
    def lab(px, py, tx, ty, t1, t2, col=WHITE, anchor="start"):
        d.callout(px, py, tx, ty, t1, t2, col, anchor)
    lab(cx - R - 50, cy - 130, 60, 225, "कॉर्निया / स्वच्छ मंडल", "(Cornea) — प्रकाश यहीं से प्रवेश", CYAN)
    lab(ix, cy - 120, 40, 360, "परितारिका (Iris)", "आँख का रंग; पुतली का आकार बदलती", ORANGE)
    lab(ix - 10, cy + 20, 40, 700, "पुतली (Pupil)", "प्रकाश की मात्रा नियंत्रित", WHITE)
    lab(ix + 32, cy + R * 0.70 + 12, 40, 900, "पक्ष्माभी पेशी (Ciliary muscle)", "लेंस की फोकस दूरी बदलती", GREEN)
    lab(lx, cy + 92, 420, 900, "नेत्र लेंस (Lens)", "उत्तल लेंस; रेटिना पर फोकस", WHITE)
    lab(cx + 238 * math.cos(math.radians(-110)), cy + 238 * math.sin(math.radians(-110)), 380, 262, "रक्तक पटल (Choroid)", "रक्त-वाहिकाएँ; गहरी परत", ORANGE)
    lab(cx + 113, cy - 196, 700, 230, "रेटिना / दृष्टिपटल (Retina)", "प्रतिबिंब यहीं बनता है", PINK)
    lab(cx + 205, cy - 143, 860, 322, "दृढ़ पटल (Sclera)", "सफ़ेद बाहरी परत", LINE)
    lab(cx + R - 26, cy - 2, 850, 442, "पीत बिंदु (Yellow spot)", "सबसे स्पष्ट दृष्टि", YELLOW)
    lab(cx + R + 120, on_y + 44, 1050, 730, "दृक् तंत्रिका (Optic nerve)", "संकेत मस्तिष्क तक", YELLOW, "end")
    lab(cx + R - 20, on_y + 10, 700, 890, "अंध बिंदु (Blind spot)", "प्रकाश-संवेदी कोशिका नहीं", WHITE)
    d.rect(40, 990, 1000, 160, fill=CARD, r=16)
    d.mtext(64, 1035, "• रेटिना पर प्रतिबिंब वास्तविक और उल्टा बनता है; मस्तिष्क उसे सीधा समझता है।\n"
                      "• शलाकाएँ (Rods): मंद प्रकाश; शंकु (Cones): रंग पहचान।\n"
                      "• स्वस्थ आँख: निकट बिंदु 25 सेमी, दूर बिंदु अनंत।", 24, WHITE)
    d.footer()
    return d


# ---------------------------------------------------------------- ear
@diagram(id="bio-ear", title_hi="मानव कर्ण (कान) की संरचना", title_en="Structure of the human ear",
         caption_hi="कर्णपटह → मैलियस → इन्कस → स्टेपीज़ → कॉक्लिया; अर्धवृत्ताकार नलिकाएँ संतुलन बनाती हैं।",
         caption_en="Eardrum → malleus → incus → stapes → cochlea; semicircular canals maintain balance.",
         topics=["bio-1-4", "physics-4-3"], topics_daroga=["bio-1-35", "bio-1-15"],
         keywords_hi=["कान", "कर्ण", "कर्णपटह", "कॉक्लिया", "कर्णावर्त", "स्टेपीज", "स्टेपीज़", "मैलियस", "इन्कस", "अर्धवृत्ताकार", "यूस्टेकियन", "संतुलन", "सबसे छोटी हड्डी"],
         subjects=["bio"])
def ear():
    d = D(1180)
    d.header("मानव कर्ण (Ear)", "तीन भाग: बाह्य कर्ण, मध्य कर्ण और आंतरिक कर्ण")
    # region bands
    for x0, x1, name, col in [(40, 430, "बाह्य कर्ण (Outer ear)", CYAN), (430, 625, "मध्य कर्ण", ORANGE),
                              (625, 1040, "आंतरिक कर्ण (Inner ear)", PINK)]:
        d.rect(x0, 170, x1 - x0, 690, fill=CARD, r=0, opacity=0.55)
        d.text((x0 + x1) / 2, 205, name, 24, col, 800, "middle")
    d.line(430, 170, 430, 860, DIM, 2, dash="8 8")
    d.line(625, 170, 625, 860, DIM, 2, dash="8 8")
    # pinna
    d.path("M 150 300 C 40 260 30 420 70 500 C 100 560 60 640 130 690 C 170 715 190 640 170 600 "
           "C 150 560 150 540 160 520", fill="#3A2F35", stroke="#E0A98C", sw=6)
    d.path("M 140 340 C 90 340 85 420 110 470", stroke="#E0A98C", sw=3)
    # canal
    d.path("M 155 455 L 428 440 L 428 520 L 165 540 Z", fill="#2A2F3A", stroke="#E0A98C", sw=4)
    # sound waves
    for k in range(3):
        d.path(f"M {30+k*22} 470 q 10 25 0 50", stroke=LIME, sw=3)
    # eardrum
    d.ellipse(436, 480, 10, 62, fill="#C68B5A", stroke=ORANGE, sw=3)
    # ossicles
    d.path("M 446 455 L 478 440 Q 495 432 500 448 L 488 470 L 452 500 Z", fill="#EDE6D6", stroke=WHITE, sw=2)  # malleus
    d.path("M 500 445 Q 525 430 545 448 L 540 470 L 520 500 L 510 498 L 515 470 Z", fill="#EDE6D6", stroke=WHITE, sw=2)  # incus
    d.path("M 540 468 L 600 455 M 540 476 L 600 505 M 598 450 L 598 510", stroke=WHITE, sw=5)  # stapes
    # oval window
    d.ellipse(626, 480, 7, 30, fill=PINK, stroke=PINK, sw=2)
    # vestibule + semicircular canals
    d.ellipse(700, 470, 60, 45, fill="#3A2440", stroke=PINK, sw=4)
    d.ellipse(700, 330, 48, 95, fill="none", stroke=VIOLET, sw=14)
    d.ellipse(790, 360, 85, 45, fill="none", stroke=VIOLET, sw=14, rot=-25)
    d.ellipse(760, 300, 40, 70, fill="none", stroke=VIOLET, sw=14, rot=40)
    # cochlea spiral
    cx, cy = 760, 640
    pts = []
    for i in range(0, 721):
        t = math.radians(i * 1.5)
        r = 95 * math.exp(-0.17 * t)
        pts.append((cx + r * math.cos(t + 3.2), cy + r * math.sin(t + 3.2)))
    d.poly(pts, stroke=PINK, sw=24, closed=False, opacity=0.9)
    d.poly(pts, stroke="#3A2440", sw=10, closed=False)
    d.path(f"M 700 505 Q 690 560 {pts[0][0]:.0f} {pts[0][1]:.0f}", stroke=PINK, sw=24)
    # auditory nerve
    d.path("M 850 620 C 920 600 950 520 1030 500", stroke=YELLOW, sw=12)
    d.path("M 750 470 C 850 470 900 500 1030 500", stroke=YELLOW, sw=7)
    # eustachian tube
    d.path("M 530 530 C 540 640 600 700 600 840", stroke="#B07A55", sw=22)
    d.path("M 530 530 C 540 640 600 700 600 840", stroke="#2A2F3A", sw=12)
    # labels
    d.callout(60, 380, 60, 800, "कर्ण पल्लव (Pinna)", "ध्वनि इकट्ठी करता", CYAN)
    d.callout(300, 495, 200, 610, "कर्ण नलिका", "(Ear canal)", CYAN)
    d.callout(436, 430, 300, 290, "कर्णपटह (Eardrum)", "कंपन करने वाली झिल्ली", ORANGE)
    d.callout(470, 455, 415, 700, "मैलियस (हथौड़ा)", None, WHITE, s1=21, anchor="end")
    d.callout(525, 462, 415, 745, "इन्कस (निहाई)", None, WHITE, s1=21, anchor="end")
    d.callout(580, 495, 415, 790, "स्टेपीज़ (रकाब)", "सबसे छोटी हड्डी", LIME, s1=21, anchor="end")
    d.callout(588, 800, 700, 830, "यूस्टेकियन नली", "गले से जुड़ी; वायुदाब बराबर", ORANGE)
    d.callout(820, 330, 840, 245, "अर्धवृत्ताकार नलिकाएँ", "शरीर का संतुलन", VIOLET)
    d.callout(760, 730, 880, 760, "कॉक्लिया / कर्णावर्त", "सुनने का अंग (घोंघे जैसी)", PINK)
    d.callout(1000, 505, 860, 430, "श्रवण तंत्रिका", "मस्तिष्क तक संकेत", YELLOW)
    d.rect(40, 890, 1000, 230, fill=CARD, r=16)
    d.text(64, 935, "ध्वनि का मार्ग", 26, LIME, 800)
    d.mtext(64, 975, "ध्वनि तरंग → कर्ण नलिका → कर्णपटह (कंपन) → मैलियस → इन्कस → स्टेपीज़ → "
                     "अंडाकार खिड़की → कॉक्लिया का द्रव → श्रवण तंत्रिका → मस्तिष्क", 24, WHITE, maxw=950)
    d.text(64, 1085, "मनुष्य की श्रव्य सीमा: 20 Hz से 20,000 Hz", 23, GREY)
    d.footer()
    return d


# ---------------------------------------------------------------- digestive
@diagram(id="bio-digestive", title_hi="पाचन तंत्र: अंग, पाचक रस और एंजाइम",
         title_en="Digestive system: organs, juices and enzymes",
         caption_hi="मुख से गुदा तक भोजन का मार्ग; हर भाग में कौन-सा पाचक रस/एंजाइम क्या पचाता है।",
         caption_en="Path of food from mouth to anus with the juice/enzyme acting at each stage.",
         topics=["bio-1-6"], topics_daroga=["bio-1-4", "bio-1-3"],
         keywords_hi=["पाचन", "आमाशय", "छोटी आँत", "क्षुद्रांत्र", "बड़ी आँत", "यकृत", "पित्त", "अग्न्याशय", "लार", "टायलिन", "पेप्सिन", "ट्रिप्सिन", "लाइपेज", "एमाइलेज", "रसांकुर", "ग्रहणी", "HCl"],
         subjects=["bio"])
def digestive():
    d = D(1500)
    d.header("पाचन तंत्र (Digestive System)", "भोजन का मार्ग और हर चरण में होने वाला पाचन")
    steps = [
        ("मुख (Mouth)", CYAN, "लार ग्रंथि → लार: टायलिन (लार एमाइलेज) — स्टार्च → माल्टोस। दाँत भोजन चबाते हैं।"),
        ("ग्रसिका (Oesophagus)", GREY, "कोई पाचन नहीं; क्रमाकुंचन (peristalsis) से भोजन आमाशय तक।"),
        ("आमाशय (Stomach)", ORANGE, "HCl: माध्यम अम्लीय, जीवाणु नष्ट। पेप्सिन: प्रोटीन → पेप्टोन। श्लेष्मा: दीवार की रक्षा।"),
        ("ग्रहणी (Duodenum)", YELLOW, "यकृत से पित्त: वसा का पायसीकरण (एंजाइम नहीं)। अग्न्याशय रस: ट्रिप्सिन (प्रोटीन), एमाइलेज (स्टार्च), लाइपेज (वसा)।"),
        ("क्षुद्रांत्र / छोटी आँत", GREEN, "पाचन पूरा: ग्लूकोस, अमीनो अम्ल, वसा अम्ल + ग्लिसरॉल। रसांकुर (villi) से अवशोषण। आहार नाल का सबसे लंबा भाग।"),
        ("बृहदांत्र / बड़ी आँत", VIOLET, "जल और लवण का अवशोषण। (परिशेषिका/अपेंडिक्स यहीं जुड़ी)"),
        ("मलाशय → गुदा", RED, "अपचित भोजन (मल) का अस्थायी भंडारण और बाहर निकलना।"),
    ]
    y = 175
    x0 = 120
    tops = []
    for name, col, desc in steps:
        lines = wrap(desc, 24, 600)
        h = max(96, 52 + len(lines) * 31)
        tops.append((y, h, col))
        d.rect(200, y, 840, h, fill=CARD, r=14)
        d.rect(200, y, 8, h, fill=col, r=4)
        d.text(228, y + 40, name, 28, col, 800)
        d.mtext(228, y + 76, desc, 24, WHITE, maxw=790)
        y += h + 22
    # canal line with nodes
    d.line(x0, tops[0][0] + 30, x0, tops[-1][0] + 30, DIM, 10)
    for (yy, h, col) in tops:
        d.circle(x0, yy + 30, 22, fill=col, stroke=BG, sw=4)
    for i in range(len(tops) - 1):
        y1 = tops[i][0] + 58
        y2 = tops[i + 1][0] + 2
        d.arrow(x0, y1, x0, y2, LINE, 3)
    d.text(x0, tops[0][0] - 12, "भोजन", 22, LIME, 800, "middle")
    yb = y + 10
    d.h = yb + 230
    d.rect(40, yb, 1000, 170, fill=CARD2, r=16)
    d.text(64, yb + 44, "सहायक ग्रंथियाँ", 26, LIME, 800)
    d.mtext(64, yb + 84, "• यकृत (Liver): सबसे बड़ी ग्रंथि; पित्त बनाता है, पित्ताशय में जमा होता है।\n"
                         "• अग्न्याशय (Pancreas): पाचक रस + इंसुलिन — बहिःस्रावी और अंतःस्रावी दोनों।\n"
                         "• लार ग्रंथियाँ: मुख में लार।", 24, WHITE, maxw=950)
    d.footer()
    return d


# ---------------------------------------------------------------- nephron
@diagram(id="bio-kidney-nephron", title_hi="उत्सर्जन तंत्र और नेफ्रॉन", title_en="Excretory system and the nephron",
         caption_hi="नेफ्रॉन वृक्क की इकाई है: बोमन संपुट में छनन, नलिकाओं में पुनः अवशोषण, संग्राहक नलिका से मूत्र।",
         caption_en="The nephron is the kidney's unit: filtration in Bowman's capsule, reabsorption in tubules, urine via the collecting duct.",
         topics=["bio-1-7"], topics_daroga=["bio-1-26", "bio-1-15"],
         keywords_hi=["वृक्क", "गुर्दा", "किडनी", "नेफ्रॉन", "बोमन", "ग्लोमेरुलस", "हेनले", "मूत्र", "मूत्राशय", "मूत्रवाहिनी", "यूरिया", "उत्सर्जन", "डायलिसिस"],
         subjects=["bio"])
def nephron():
    d = D(1200)
    d.header("उत्सर्जन तंत्र और नेफ्रॉन", "वृक्क (गुर्दा) रक्त को छानकर मूत्र बनाता है")
    # left: urinary system
    d.rect(40, 170, 400, 700, fill=CARD, r=18)
    d.text(240, 210, "मूत्र तंत्र", 26, LIME, 800, "middle")
    for sx in (-1, 1):
        kx = 240 + sx * 95
        d.path(f"M {kx} 270 C {kx+sx*70} 260 {kx+sx*80} 400 {kx} 430 C {kx-sx*30} 420 {kx-sx*20} 380 {kx-sx*30} 350 "
               f"C {kx-sx*20} 320 {kx-sx*30} 280 {kx} 270 Z", fill="#7A3B3B", stroke=RED, sw=4)
        d.path(f"M {kx-sx*25} 350 C {kx-sx*40} 450 {240+sx*30} 540 {240+sx*28} 600", stroke=YELLOW, sw=7)
    d.path("M 180 600 Q 240 560 300 600 Q 330 680 240 700 Q 150 680 180 600 Z", fill="#5C5326", stroke=YELLOW, sw=4)
    d.line(240, 700, 240, 780, YELLOW, 8)
    d.callout(345, 330, 305, 500, "वृक्क (Kidney)", "सेम के बीज जैसा", RED, s1=22, s2=18)
    d.callout(170, 470, 60, 540, "मूत्रवाहिनी", "(Ureter)", YELLOW, s1=22, s2=18)
    d.callout(300, 640, 300, 750, "मूत्राशय", "(Bladder)", YELLOW, s1=22, s2=18)
    d.callout(240, 775, 80, 830, "मूत्रमार्ग (Urethra)", None, YELLOW, s1=22)
    # right: nephron
    d.rect(470, 170, 570, 700, fill=CARD, r=18)
    d.text(755, 210, "नेफ्रॉन (Nephron)", 26, LIME, 800, "middle")
    bx, by = 560, 330
    d.path(f"M {bx-60} {by-30} A 62 62 0 1 0 {bx+20} {by-58}", stroke=CYAN, sw=8)   # capsule cup
    for k in range(7):
        a = k * 0.9
        d.circle(bx - 14 + 18 * math.cos(a), by + 4 + 18 * math.sin(a), 14, stroke=RED, sw=3)
    d.line(bx - 60, by - 105, bx - 25, by - 20, RED, 5)   # afferent
    d.line(bx - 10, by - 20, bx + 15, by - 105, "#C45A5A", 4)  # efferent
    # PCT
    d.path(f"M {bx+20} {by-58} C 640 230 650 330 680 290 S 720 230 740 300 S 760 330 760 360", stroke=GREEN, sw=9)
    # loop of Henle
    d.path("M 760 360 L 760 740 Q 760 790 800 790 Q 840 790 840 740 L 840 420", stroke=ORANGE, sw=9)
    # DCT
    d.path("M 840 420 C 840 360 880 380 890 330 S 930 280 950 320", stroke=VIOLET, sw=9)
    # collecting duct
    d.path("M 980 290 L 980 830", stroke=YELLOW, sw=14)
    d.path("M 950 320 L 975 320", stroke=VIOLET, sw=9)
    d.arrow(980, 790, 980, 850, YELLOW, 4)
    d.callout(bx - 40, by + 47, 480, 610, "बोमन संपुट", "(Bowman's capsule)", CYAN, s1=22, s2=18)
    d.callout(bx - 14, by + 4, 600, 500, "ग्लोमेरुलस: छनन", "केशिकाओं का गुच्छा", RED, s1=22, s2=18)
    d.callout(700, 265, 620, 405, "समीपस्थ नलिका", "(PCT)", GREEN, s1=21, s2=18)
    d.callout(760, 600, 520, 700, "हेनले का लूप", "जल का पुनः अवशोषण", ORANGE, s1=22, s2=18)
    d.callout(900, 320, 845, 248, "दूरस्थ नलिका", "(DCT)", VIOLET, s1=21, s2=18)
    d.callout(980, 650, 966, 540, "संग्राहक", "नलिका → मूत्र", YELLOW, s1=21, s2=18, anchor="end")
    d.h = 1130
    d.rect(40, 900, 1000, 180, fill=CARD2, r=16)
    d.mtext(64, 945, "• नेफ्रॉन = वृक्क की संरचनात्मक और क्रियात्मक इकाई; प्रत्येक वृक्क में लगभग 10 लाख।\n"
                     "• चरण: छनन (ग्लोमेरुलस) → पुनः अवशोषण (नलिकाएँ) → स्रवण → मूत्र।\n"
                     "• मूत्र का मुख्य नाइट्रोजनी अपशिष्ट: यूरिया; रंग: यूरोक्रोम से हल्का पीला।\n"
                     "• वृक्क काम न करे तो कृत्रिम वृक्क से रक्त की सफ़ाई = डायलिसिस।", 24, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- brain
@diagram(id="bio-brain", title_hi="मानव मस्तिष्क के भाग और उनके कार्य", title_en="Parts of the human brain and their functions",
         caption_hi="प्रमस्तिष्क सोचने-याद रखने, अनुमस्तिष्क संतुलन, मेडुला अनैच्छिक क्रियाओं का केंद्र।",
         caption_en="Cerebrum: thinking and memory; cerebellum: balance; medulla: involuntary actions.",
         topics=["bio-1-4"], topics_daroga=["bio-1-17"],
         keywords_hi=["मस्तिष्क", "प्रमस्तिष्क", "अनुमस्तिष्क", "मेडुला", "हाइपोथैलेमस", "थैलेमस", "पॉन्स", "मेरुरज्जु", "तंत्रिका तंत्र", "संतुलन", "प्रतिवर्ती", "न्यूरॉन"],
         subjects=["bio"])
def brain():
    d = D(1420)
    d.header("मानव मस्तिष्क (Brain)", "बगल से दृश्य (चेहरा बाईं ओर) — संख्या के अनुसार नीचे कार्य देखें")
    d.g(40, 0)
    d.path("M 230 560 C 160 430 230 250 420 205 C 570 175 770 200 855 320 C 915 405 905 520 850 568 "
           "C 805 600 730 592 690 572 L 610 560 C 520 600 300 640 230 560 Z", fill="#4A3550", stroke=PINK, sw=5)
    for gp in ["M 300 330 C 340 300 360 360 400 330", "M 470 260 C 500 300 540 250 570 290",
               "M 640 260 C 670 300 700 260 730 300", "M 300 450 C 350 420 380 480 430 450",
               "M 760 380 C 790 420 820 380 840 430", "M 360 520 C 400 500 430 540 470 520",
               "M 600 330 C 620 370 660 340 680 380", "M 470 390 C 500 360 530 410 560 380"]:
        d.path(gp, stroke="#B07AA8", sw=3)
    d.ellipse(800, 640, 100, 62, fill="#3D5A4A", stroke=GREEN, sw=5)
    for k in range(4):
        d.path(f"M {715+k*8} {610+k*14} C 760 {595+k*14} 840 {595+k*14} {885-k*6} {612+k*14}", stroke="#7FC79A", sw=2)
    d.path("M 590 555 L 655 560 C 665 620 668 700 655 760 L 645 860 L 612 860 L 605 760 C 590 700 584 620 590 555 Z",
           fill="#5A4A2E", stroke=ORANGE, sw=4)
    d.ellipse(622, 640, 44, 40, fill="#6E5A35", stroke=ORANGE, sw=3)
    d.rect(613, 860, 30, 120, fill="#5A4A2E", stroke=ORANGE, sw=3, r=6)
    d.ellipse(580, 480, 52, 30, fill="#3B4F7A", stroke=BLUE, sw=3)
    d.ellipse(535, 568, 32, 16, fill="#2F6E6A", stroke=CYAN, sw=3)
    d.line(528, 582, 522, 605, CYAN, 4)
    d.circle(520, 618, 15, fill=YELLOW, stroke="none")
    d.num(330, 380, 1, PINK)
    d.num(580, 480, 2, BLUE)
    d.num(450, 560, 3, CYAN, lx=520, ly=566)
    d.num(450, 640, 4, YELLOW, lx=508, ly=622)
    d.num(800, 640, 5, GREEN)
    d.num(700, 650, 6, ORANGE, lx=650, ly=640)
    d.num(720, 760, 7, ORANGE, lx=640, ly=760)
    d.num(700, 930, 8, ORANGE, lx=630, ly=930)
    d.text(230, 700, "← आगे (चेहरा की ओर)", 22, GREY, 600, "start")
    d.endg()
    rows = [["#", "भाग", "मुख्य कार्य"],
            ["1", "प्रमस्तिष्क (Cerebrum)", "सबसे बड़ा भाग; बुद्धि, स्मृति, सोचना, ऐच्छिक क्रियाएँ, संवेदना"],
            ["2", "थैलेमस (Thalamus)", "संवेदी संकेतों को प्रमस्तिष्क तक पहुँचाना"],
            ["3", "हाइपोथैलेमस", "ताप, भूख, प्यास का नियंत्रण; पीयूष ग्रंथि पर नियंत्रण"],
            ["4", "पीयूष ग्रंथि (Pituitary)", "मास्टर ग्रंथि — कई हार्मोन"],
            ["5", "अनुमस्तिष्क (Cerebellum)", "शरीर का संतुलन, पेशियों में समन्वय"],
            ["6", "पॉन्स (Pons)", "श्वसन-नियंत्रण में सहायता; भागों को जोड़ना"],
            ["7", "मेडुला ऑब्लांगेटा", "अनैच्छिक क्रियाएँ: हृदय-गति, श्वसन, रक्तदाब, खाँसी, छींक, उल्टी"],
            ["8", "मेरुरज्जु (Spinal cord)", "प्रतिवर्ती क्रियाएँ (Reflex), संदेशों का मार्ग"]]
    y = d.table(40, 1000, [60, 330, 610], rows, size=22, pad=9, colors=[LIME, WHITE, WHITE], weights=[800, 600, 400])
    d.text(40, y + 36, "अग्रमस्तिष्क: 1, 2, 3   ·   पश्चमस्तिष्क: 5, 6, 7   ·   मस्तिष्क खोपड़ी (क्रेनियम) में सुरक्षित", 21, GREY)
    d.h = y + 90
    d.footer()
    return d


# ---------------------------------------------------------------- cell
@diagram(id="bio-cell-plant-animal", title_hi="पादप कोशिका बनाम जंतु कोशिका", title_en="Plant cell vs animal cell",
         caption_hi="कोशिका भित्ति, हरितलवक और बड़ी रिक्तिका पादप में; तारककाय जंतु कोशिका में।",
         caption_en="Cell wall, chloroplasts and a large vacuole in plant cells; centrosome in animal cells.",
         topics=["bio-3-1", "bio-3-2"], topics_daroga=["bio-1-5"],
         keywords_hi=["कोशिका", "कोशिका भित्ति", "हरितलवक", "क्लोरोप्लास्ट", "रिक्तिका", "तारककाय", "सेंट्रोसोम", "केंद्रक", "माइटोकॉन्ड्रिया", "लाइसोसोम", "गॉल्जी", "राइबोसोम", "पादप कोशिका", "जंतु कोशिका"],
         subjects=["bio"])
def cell():
    d = D(1400)
    d.header("पादप कोशिका बनाम जंतु कोशिका", "संख्या वाले भागों के नाम नीचे; ● = दोनों में, ◆ = केवल एक में")
    # plant
    d.text(280, 205, "पादप कोशिका", 28, GREEN, 800, "middle")
    d.rect(70, 225, 420, 470, fill="#1C2A20", stroke=GREEN, sw=14, r=22)
    d.rect(84, 239, 392, 442, fill="none", stroke="#A8E6B0", sw=2, r=16)
    d.ellipse(310, 480, 135, 150, fill="#203A55", stroke=CYAN, sw=3)
    d.circle(160, 320, 50, fill="#43365F", stroke=VIOLET, sw=3)
    d.circle(165, 318, 15, fill=VIOLET, stroke="none")
    for (x, y, rot) in [(420, 290, 20), (440, 600, -30), (140, 620, 15), (230, 655, 0)]:
        d.ellipse(x, y, 34, 18, fill="#2F6B35", stroke=GREEN, sw=2, rot=rot)
        d.line(x - 16, y, x + 16, y, "#9BE39F", 2)
    d.ellipse(130, 470, 30, 15, fill="#6B4A1F", stroke=ORANGE, sw=2)
    d.path("M 108 470 l 8 -8 l 8 14 l 8 -14 l 8 14 l 8 -14 l 6 8", stroke=ORANGE, sw=1.5)
    for k in range(4):
        d.path(f"M {110+k*0} {390+k*10} q 30 -12 60 0", stroke=YELLOW, sw=3)
    d.path("M 225 280 q 15 15 0 30 q -15 15 0 30 q 15 15 0 30", stroke="#7AB8FF", sw=3)
    for (x, y) in [(240, 285), (215, 300), (243, 318), (213, 335), (240, 350)]:
        d.circle(x, y, 3.5, fill=WHITE, stroke="none")
    # animal
    d.text(800, 205, "जंतु कोशिका", 28, PINK, 800, "middle")
    d.path("M 800 230 C 960 225 1030 330 1020 450 C 1010 590 930 690 800 690 C 650 690 580 600 585 460 "
           "C 590 320 660 235 800 230 Z", fill="#2A2238", stroke=PINK, sw=4)
    d.circle(800, 440, 72, fill="#43365F", stroke=VIOLET, sw=3)
    d.circle(808, 436, 20, fill=VIOLET, stroke="none")
    d.ellipse(680, 470, 30, 15, fill="#6B4A1F", stroke=ORANGE, sw=2, rot=60)
    d.ellipse(930, 520, 30, 15, fill="#6B4A1F", stroke=ORANGE, sw=2, rot=-20)
    for k in range(4):
        d.path(f"M {770} {590+k*10} q 30 -12 60 0", stroke=YELLOW, sw=3)
    d.path("M 700 330 q 15 15 0 30 q -15 15 0 30", stroke="#7AB8FF", sw=3)
    for (x, y) in [(715, 335), (690, 350), (716, 368), (688, 382)]:
        d.circle(x, y, 3.5, fill=WHITE, stroke="none")
    d.rect(905, 330, 30, 11, fill=LIME, r=3)
    d.rect(944, 318, 11, 30, fill=LIME, r=3)
    for (x, y) in [(660, 580), (890, 620)]:
        d.circle(x, y, 13, fill="#5E3A3A", stroke=RED, sw=2)
    d.circle(940, 420, 16, fill="#203A55", stroke=CYAN, sw=2)
    # numbers
    d.num(70, 250, 1, GREEN)
    d.num(484, 400, 2, WHITE, lx=476, ly=400); d.num(1030, 380, 2, WHITE, lx=1018, ly=420)
    d.num(160, 255, 3, VIOLET, lx=160, ly=272); d.num(800, 350, 3, VIOLET, lx=800, ly=368)
    d.num(470, 255, 4, GREEN, lx=440, ly=283)
    d.num(310, 480, 5, CYAN); d.num(970, 450, 5, CYAN, lx=953, ly=428)
    d.num(130, 515, 6, ORANGE, lx=130, ly=485); d.num(640, 470, 6, ORANGE, lx=660, ly=470)
    d.num(200, 420, 7, YELLOW, lx=172, ly=405); d.num(860, 600, 7, YELLOW, lx=832, ly=600)
    d.num(265, 330, 8, "#7AB8FF", lx=232, ly=320); d.num(740, 320, 8, "#7AB8FF", lx=706, ly=340)
    d.num(970, 300, 9, LIME, lx=950, ly=318)
    d.num(625, 600, 10, RED, lx=650, ly=588)
    names = [("1", "कोशिका भित्ति (Cell wall)", "◆ केवल पादप; सेलुलोस की"),
             ("2", "कोशिका झिल्ली (Plasma membrane)", "● चयनात्मक पारगम्य"),
             ("3", "केंद्रक (Nucleus)", "● DNA; कोशिका का नियंत्रण"),
             ("4", "हरितलवक (Chloroplast)", "◆ केवल पादप; प्रकाश संश्लेषण"),
             ("5", "रिक्तिका (Vacuole)", "पादप में एक बड़ी; जंतु में छोटी"),
             ("6", "माइटोकॉन्ड्रिया", "● ऊर्जा (ATP) — बिजलीघर"),
             ("7", "गॉल्जी काय (Golgi body)", "● पैकेजिंग और स्रावण"),
             ("8", "ER + राइबोसोम (•)", "● परिवहन; प्रोटीन संश्लेषण"),
             ("9", "तारककाय (Centrosome)", "◆ जंतु कोशिका; विभाजन में"),
             ("10", "लयनकाय (Lysosome)", "मुख्यतः जंतु; आत्मघाती थैली")]
    y = 740
    for i, (n, nm, ds) in enumerate(names):
        col = i % 2
        row = i // 2
        x = 40 + col * 510
        yy = y + row * 92
        d.rect(x, yy, 490, 80, fill=CARD, r=12)
        d.num(x + 32, yy + 40, n, LIME, r=19, size=19)
        d.text(x + 64, yy + 34, nm, 23, WHITE, 700)
        d.text(x + 64, yy + 64, ds, 20, GREY)
    yb = y + 5 * 92 + 10
    d.rect(40, yb, 1000, 130, fill=CARD2, r=14)
    d.mtext(64, yb + 44, "खोज: रॉबर्ट हुक (1665, कॉर्क में मृत कोशिकाएँ) · ल्यूवेनहॉक (जीवित कोशिकाएँ) · रॉबर्ट ब्राउन (केंद्रक, 1831) · "
                         "कोशिका सिद्धांत: श्लाइडेन और श्वान", 22, WHITE, maxw=950)
    d.h = yb + 190
    d.footer()
    return d


# ---------------------------------------------------------------- organelles
@diagram(id="bio-organelles", title_hi="कोशिकांग: उपनाम और कार्य", title_en="Cell organelles: nicknames and functions",
         caption_hi="माइटोकॉन्ड्रिया बिजलीघर, लाइसोसोम आत्मघाती थैली, राइबोसोम प्रोटीन की फैक्ट्री।",
         caption_en="Mitochondria: powerhouse; lysosome: suicide bag; ribosome: protein factory.",
         topics=["bio-3-2"], topics_daroga=["bio-1-5"],
         keywords_hi=["कोशिकांग", "माइटोकॉन्ड्रिया", "बिजलीघर", "पावरहाउस", "लाइसोसोम", "आत्मघाती", "राइबोसोम", "गॉल्जी", "हरितलवक", "अंतःप्रद्रव्यी", "केंद्रक", "रिक्तिका"],
         subjects=["bio"])
def organelles():
    d = D(1200)
    d.header("कोशिकांग: उपनाम और कार्य", "परीक्षा में सबसे अधिक पूछे जाने वाले उपनाम")
    rows = [["कोशिकांग", "उपनाम", "मुख्य कार्य"],
            ["माइटोकॉन्ड्रिया", "कोशिका का बिजलीघर (Powerhouse)", "कोशिकीय श्वसन; ATP के रूप में ऊर्जा"],
            ["राइबोसोम", "प्रोटीन की फैक्ट्री", "प्रोटीन संश्लेषण"],
            ["लाइसोसोम (लयनकाय)", "आत्मघाती थैली (Suicide bag)", "पाचक एंजाइम; पुराने भाग नष्ट करना"],
            ["हरितलवक (Chloroplast)", "कोशिका की रसोई", "प्रकाश संश्लेषण (क्लोरोफिल)"],
            ["केंद्रक (Nucleus)", "कोशिका का नियंत्रण कक्ष", "DNA/गुणसूत्र; आनुवंशिक नियंत्रण"],
            ["गॉल्जी काय", "पैकेजिंग व वितरण केंद्र", "पदार्थों का संचय, स्रावण; लाइसोसोम बनाना"],
            ["अंतःप्रद्रव्यी जालिका (ER)", "कोशिका की परिवहन प्रणाली", "खुरदरी ER: प्रोटीन; चिकनी ER: वसा/लिपिड"],
            ["रिक्तिका (Vacuole)", "भंडार थैली", "जल, लवण, अपशिष्ट का संग्रह; पादप में स्फीति"],
            ["कोशिका झिल्ली", "चयनात्मक पारगम्य झिल्ली", "पदार्थों के आने-जाने पर नियंत्रण"]]
    y = d.table(40, 170, [290, 340, 370], rows, size=23, pad=12, colors=[LIME, YELLOW, WHITE], weights=[700, 600, 400])
    d.rect(40, y + 30, 1000, 150, fill=CARD, r=14)
    d.mtext(64, y + 75, "• माइटोकॉन्ड्रिया और हरितलवक में अपना DNA और राइबोसोम होते हैं।\n"
                        "• जीवद्रव्य (Protoplasm) = कोशिकाद्रव्य + केंद्रक (नाम: पुरकिंजे)।\n"
                        "• सबसे बड़ी कोशिका: शुतुरमुर्ग का अंडा; मानव में सबसे लंबी: तंत्रिका कोशिका।", 23, WHITE, maxw=960)
    d.h = y + 240
    d.footer()
    return d


# ---------------------------------------------------------------- joints
@diagram(id="bio-joints", title_hi="संधियों (जोड़ों) के प्रकार और उदाहरण", title_en="Types of joints with examples",
         caption_hi="कंदुक-खल्लिका: कंधा-कूल्हा; कब्ज़ा: कोहनी-घुटना; धुराग्र: गर्दन; अचल: खोपड़ी।",
         caption_en="Ball-and-socket: shoulder, hip; hinge: elbow, knee; pivot: neck; fixed: skull.",
         topics=["bio-1-3"], topics_daroga=["bio-1-21", "bio-1-15"],
         keywords_hi=["संधि", "जोड़", "कंदुक", "खल्लिका", "कब्ज़ा", "कब्जा", "धुराग्र", "हड्डी", "अस्थि", "कंकाल", "स्नायु", "कंडरा", "फीमर", "उपास्थि", "206"],
         subjects=["bio"])
def joints():
    d = D(1240)
    d.header("संधियों (Joints) के प्रकार", "दो हड्डियों के मिलने का स्थान = संधि")
    cards = [("कंदुक-खल्लिका संधि", "Ball & socket", "कंधा, कूल्हा", "सभी दिशाओं में घूमना"),
             ("कब्ज़ा संधि", "Hinge", "कोहनी, घुटना, उँगलियाँ", "केवल एक दिशा में (दरवाज़े जैसी)"),
             ("धुराग्र संधि", "Pivot", "गर्दन: एटलस-एक्सिस", "धुरी पर घूमना (सिर घुमाना)"),
             ("विसर्पी संधि", "Gliding", "कलाई, टखना, कशेरुकाएँ", "हड्डियाँ एक-दूसरे पर फिसलती हैं"),
             ("सैडल संधि", "Saddle", "अँगूठे का आधार", "दो दिशाओं में गति"),
             ("अचल संधि", "Fixed / Immovable", "खोपड़ी की हड्डियाँ", "कोई गति नहीं")]
    BONE, BS = "#E8E1CF", "#B9AE95"
    for i, (hn, en, ex, mv) in enumerate(cards):
        x = 40 + (i % 3) * 340
        y = 170 + (i // 3) * 450
        d.rect(x, y, 320, 430, fill=CARD, r=16)
        cx, cy = x + 160, y + 120
        if i == 0:
            d.path(f"M {cx-70} {cy-30} A 70 70 0 0 0 {cx+70} {cy-30}", stroke=BS, sw=18)
            d.circle(cx, cy - 30, 48, fill=BONE, stroke=BS, sw=3)
            d.rect(cx - 14, cy - 140, 28, 70, fill=BONE, r=8, opacity=1)
            d.rect(cx - 16, cy + 30, 32, 60, fill=BONE, r=8)
            d.path(f"M {cx+90} {cy-60} A 95 95 0 0 1 {cx+60} {cy+40}", stroke=LIME, sw=4)
            d.path(f"M {cx-90} {cy-60} A 95 95 0 0 0 {cx-60} {cy+40}", stroke=LIME, sw=4)
        elif i == 1:
            d.rect(cx - 110, cy - 15, 110, 30, fill=BONE, r=12)
            d.rect(cx - 5, cy - 15, 110, 30, fill=BONE, r=12, opacity=0.35)
            d.add(f'<g transform="rotate(-40 {cx} {cy})"><rect x="{cx-5}" y="{cy-15}" width="110" height="30" rx="12" fill="{BONE}"/></g>')
            d.circle(cx, cy, 16, fill=LIME, stroke=BG, sw=3)
            d.path(f"M {cx+90} {cy-10} A 90 90 0 0 0 {cx+70} {cy-60}", stroke=LIME, sw=4)
        elif i == 2:
            d.rect(cx - 14, cy - 90, 28, 150, fill=BONE, r=10)
            d.ellipse(cx, cy - 40, 60, 20, fill="none", stroke=BS, sw=14)
            d.ellipse(cx, cy + 75, 90, 18, fill="none", stroke=LIME, sw=4, dash="14 8")
        elif i == 3:
            d.rect(cx - 100, cy - 50, 200, 36, fill=BONE, r=10)
            d.rect(cx - 70, cy - 8, 200, 36, fill=BS, r=10)
            d.arrow(cx - 40, cy + 60, cx + 60, cy + 60, LIME, 4, both=True)
        elif i == 4:
            d.path(f"M {cx-80} {cy-20} Q {cx} {cy-80} {cx+80} {cy-20} L {cx+80} {cy-50} L {cx-80} {cy-50} Z", fill=BONE)
            d.path(f"M {cx-80} {cy+10} Q {cx} {cy-50} {cx+80} {cy+10} L {cx+80} {cy+60} L {cx-80} {cy+60} Z", fill=BS)
            d.arrow(cx - 120, cy + 90, cx + 120, cy + 90, LIME, 3, both=True)
            d.arrow(cx + 120, cy - 80, cx + 120, cy + 40, LIME, 3, both=True)
        else:
            d.rect(cx - 120, cy - 60, 240, 130, fill=BONE, r=14)
            pts = [(cx - 120 + k * 20, cy + (-14 if k % 2 else 14)) for k in range(13)]
            d.poly(pts, stroke=BG, sw=5, closed=False)
            d.text(cx, cy + 105, "टाँके (Sutures)", 20, GREY, 600, "middle")
        d.text(x + 160, y + 280, hn, 27, LIME, 800, "middle")
        d.text(x + 160, y + 312, f"({en})", 21, GREY, 400, "middle")
        d.text(x + 160, y + 356, ex, 23, WHITE, 700, "middle")
        d.text(x + 160, y + 392, mv, 20, GREY, 400, "middle")
    d.rect(40, 1080, 1000, 120, fill=CARD2, r=14)
    d.mtext(64, 1122, "वयस्क में 206 हड्डियाँ · सबसे लंबी: फीमर (जाँघ) · सबसे छोटी: स्टेपीज़ (कान)\n"
                      "स्नायु (Ligament): हड्डी-से-हड्डी · कंडरा (Tendon): पेशी-से-हड्डी", 24, WHITE)
    d.h = 1240
    d.footer()
    return d


# ---------------------------------------------------------------- glands
@diagram(id="bio-endocrine-glands", title_hi="अंतःस्रावी ग्रंथियाँ और उनके हार्मोन", title_en="Endocrine glands and their hormones",
         caption_hi="पीयूष मास्टर ग्रंथि; थायरॉइड से थायरॉक्सिन; अग्न्याशय से इंसुलिन; अधिवृक्क से एड्रीनलीन।",
         caption_en="Pituitary is the master gland; thyroid makes thyroxine, pancreas insulin, adrenal adrenaline.",
         topics=["bio-1-5"], topics_daroga=["bio-1-8", "bio-1-27"],
         keywords_hi=["ग्रंथि", "हार्मोन", "हॉर्मोन", "पीयूष", "थायरॉइड", "थायरॉयड", "थायरॉक्सिन", "इंसुलिन", "अग्न्याशय", "अधिवृक्क", "एड्रीनलीन", "एड्रिनलीन", "मास्टर ग्रंथि", "मधुमेह", "घेंघा", "मेलाटोनिन", "अंतःस्रावी"],
         subjects=["bio"])
def glands():
    d = D(1180)
    d.header("अंतःस्रावी ग्रंथियाँ (Endocrine glands)", "नलिकाविहीन ग्रंथियाँ — हार्मोन सीधे रक्त में छोड़ती हैं")
    cx = 540
    SK = "#2C3446"
    d.circle(cx, 250, 80, fill=SK, stroke=LINE, sw=3)
    d.rect(cx - 30, 325, 60, 50, fill=SK, r=6)
    d.path(f"M {cx-150} 380 Q {cx} 360 {cx+150} 380 Q {cx+175} 390 {cx+170} 430 L {cx+150} 700 Q {cx+170} 820 {cx+140} 920 "
           f"L {cx-140} 920 Q {cx-170} 820 {cx-150} 700 L {cx-170} 430 Q {cx-175} 390 {cx-150} 380 Z", fill=SK, stroke=LINE, sw=3)
    d.path(f"M {cx-170} 430 L {cx-215} 700 L {cx-190} 705 L {cx-155} 520", fill=SK, stroke=LINE, sw=3)
    d.path(f"M {cx+170} 430 L {cx+215} 700 L {cx+190} 705 L {cx+155} 520", fill=SK, stroke=LINE, sw=3)
    # glands
    d.circle(cx - 5, 282, 10, fill=YELLOW, stroke="none")          # pituitary
    d.circle(cx + 18, 238, 8, fill=VIOLET, stroke="none")         # pineal
    d.path(f"M {cx-28} 348 Q {cx-30} 368 {cx-6} 366 L {cx+6} 366 Q {cx+30} 368 {cx+28} 348 Q {cx+14} 340 {cx} 356 Q {cx-14} 340 {cx-28} 348 Z", fill=ORANGE)
    for (x, y) in [(cx - 20, 352), (cx + 20, 352)]:
        d.circle(x, y, 4, fill=RED, stroke="none")                 # parathyroid
    d.ellipse(cx, 440, 32, 26, fill=CYAN, stroke="none")           # thymus
    for s in (-1, 1):
        d.ellipse(cx + s * 70, 635, 18, 28, fill="none", stroke=DIM, sw=2)
        d.path(f"M {cx+s*54} 610 Q {cx+s*70} 590 {cx+s*86} 610 Z", fill=GREEN)     # adrenal on top of kidney
    d.path(f"M {cx-60} 690 Q {cx} 670 {cx+90} 680 Q {cx+40} 705 {cx-60} 700 Z", fill=PINK)  # pancreas
    for s in (-1, 1):
        d.ellipse(cx + s * 45, 860, 16, 11, fill=BLUE, stroke="none")
    L, R = 40, 1040
    d.callout(cx - 5, 282, L, 230, "पीयूष ग्रंथि (Pituitary)", "मास्टर ग्रंथि; वृद्धि हार्मोन (GH)", YELLOW, s1=23, s2=19)
    d.callout(cx - 10, 362, L, 360, "थायरॉइड (Thyroid)", "थायरॉक्सिन — आयोडीन आवश्यक\nआयोडीन कमी → घेंघा", ORANGE, s1=23, s2=19)
    d.callout(cx - 20, 440, L, 500, "थाइमस (Thymus)", "थाइमोसिन — प्रतिरक्षा (बचपन में)", CYAN, s1=23, s2=19)
    d.callout(cx - 30, 690, L, 770, "अग्न्याशय (Pancreas)", "लैंगरहैंस द्वीप: इंसुलिन ↓ शर्करा,\nग्लूकागॉन ↑ शर्करा\nइंसुलिन की कमी → मधुमेह", PINK, s1=23, s2=19)
    d.callout(cx + 18, 238, R, 200, "पीनियल (Pineal)", "मेलाटोनिन — सोने-जागने का चक्र", VIOLET, "end", s1=23, s2=19)
    d.callout(cx + 20, 352, R, 330, "पैराथायरॉइड", "पैराथॉर्मोन — रक्त में कैल्शियम", RED, "end", s1=23, s2=19)
    d.callout(cx + 72, 602, R, 540, "अधिवृक्क (Adrenal)", "एड्रीनलीन — 'लड़ो या भागो'\nआपातकालीन हार्मोन", GREEN, "end", s1=23, s2=19)
    d.callout(cx + 45, 860, R, 800, "जनन ग्रंथियाँ", "वृषण: टेस्टोस्टेरॉन\nअंडाशय: एस्ट्रोजन, प्रोजेस्टेरॉन", BLUE, "end", s1=23, s2=19)
    d.h = 1150
    d.rect(40, 960, 1000, 140, fill=CARD, r=14)
    d.mtext(64, 1003, "• थायरॉइड: सबसे बड़ी अंतःस्रावी ग्रंथि (गर्दन में)।  • यकृत: सबसे बड़ी ग्रंथि (बहिःस्रावी)।\n"
                      "• अग्न्याशय: बहिःस्रावी (पाचक रस) + अंतःस्रावी (इंसुलिन) — मिश्रित ग्रंथि।\n"
                      "• पीयूष ग्रंथि को हाइपोथैलेमस नियंत्रित करता है।", 23, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- respiratory
@diagram(id="bio-respiratory", title_hi="श्वसन तंत्र: श्वासनली से कूपिका तक", title_en="Respiratory system: trachea to alveoli",
         caption_hi="गैसों का आदान-प्रदान फेफड़ों की कूपिकाओं में होता है; डायाफ्राम साँस लेने में मदद करता है।",
         caption_en="Gas exchange happens in the alveoli; the diaphragm drives breathing.",
         topics=["bio-1-2"], topics_daroga=["bio-1-24"],
         keywords_hi=["श्वसन", "फेफड़", "फुफ्फुस", "श्वासनली", "कूपिका", "वायुकोष", "डायाफ्राम", "स्वरयंत्र", "श्वसनी", "ब्रोंकाई", "निःश्वसन", "अंतःश्वसन", "साँस"],
         subjects=["bio"])
def respiratory():
    d = D(1240)
    d.header("श्वसन तंत्र (Respiratory System)", "सामने से दृश्य — व्यक्ति का दायाँ फेफड़ा चित्र में बाईं ओर")
    cx = 470
    d.rect(cx - 30, 190, 60, 55, fill="#3A3F55", stroke=CYAN, sw=3, r=10)          # larynx
    d.rect(cx - 20, 245, 40, 210, fill="#2E3A4F", stroke=LINE, sw=3, r=8)            # trachea
    for k in range(8):
        d.line(cx - 18, 262 + k * 24, cx + 18, 262 + k * 24, LINE, 3)
    LUNG = "#5A3344"
    d.path(f"M {cx-40} 470 C {cx-60} 420 {cx-120} 380 {cx-170} 420 C {cx-290} 520 {cx-300} 760 {cx-250} 820 "
           f"C {cx-200} 850 {cx-90} 840 {cx-50} 800 C {cx-40} 700 {cx-35} 560 {cx-40} 470 Z", fill=LUNG, stroke=PINK, sw=4)
    d.path(f"M {cx+40} 470 C {cx+60} 420 {cx+120} 380 {cx+170} 420 C {cx+290} 520 {cx+300} 760 {cx+250} 820 "
           f"C {cx+200} 850 {cx+100} 845 {cx+70} 810 C {cx+110} 760 {cx+60} 720 {cx+45} 690 C {cx+40} 600 {cx+35} 540 {cx+40} 470 Z",
           fill=LUNG, stroke=PINK, sw=4)
    # lobes fissures: right lung (viewer left) 2 fissures -> 3 lobes; left lung 1 fissure -> 2 lobes
    d.path(f"M {cx-270} 590 C {cx-200} 560 {cx-120} 540 {cx-50} 600", stroke="#C46A8A", sw=3)
    d.path(f"M {cx-255} 720 C {cx-200} 680 {cx-120} 660 {cx-60} 680", stroke="#C46A8A", sw=3)
    d.path(f"M {cx+260} 640 C {cx+200} 600 {cx+120} 570 {cx+55} 520", stroke="#C46A8A", sw=3)
    # bronchi tree
    def tree(x, y, ang, ln, depth, w):
        if depth == 0:
            d.circle(x, y, 5, fill=PINK, stroke="none")
            return
        x2, y2 = x + ln * math.cos(ang), y + ln * math.sin(ang)
        d.line(x, y, x2, y2, "#E8C9A0", w)
        tree(x2, y2, ang - 0.45, ln * 0.7, depth - 1, max(1.5, w * 0.65))
        tree(x2, y2, ang + 0.45, ln * 0.7, depth - 1, max(1.5, w * 0.65))
    d.line(cx, 455, cx - 60, 500, "#E8C9A0", 12)
    d.line(cx, 455, cx + 60, 500, "#E8C9A0", 12)
    tree(cx - 60, 500, math.radians(120), 90, 4, 9)
    tree(cx + 60, 500, math.radians(60), 90, 4, 9)
    # diaphragm
    d.path(f"M {cx-330} 900 Q {cx-200} 790 {cx} 840 Q {cx+200} 790 {cx+330} 900", stroke=ORANGE, sw=10)
    # alveoli inset
    ix, iy = 900, 380
    d.circle(ix, iy, 120, fill=CARD, stroke=LIME, sw=3)
    d.line(ix - 20, iy - 100, ix - 5, iy - 30, "#E8C9A0", 6)
    for (dx, dy) in [(-35, 0), (5, -15), (40, 10), (-15, 40), (25, 50), (-50, 45), (0, 15)]:
        d.circle(ix + dx, iy + dy, 26, fill="#7A3E55", stroke=PINK, sw=2)
    d.path(f"M {ix-90} {iy+70} C {ix-40} {iy+110} {ix+40} {iy+100} {ix+90} {iy+60}", stroke=RED, sw=4)
    d.path(f"M {ix-90} {iy-40} C {ix-60} {iy+20} {ix+60} {iy-60} {ix+95} {iy-20}", stroke=BLUE, sw=4)
    d.line(cx + 150, 650, ix - 100, iy + 70, LIME, 2, dash="6 6")
    d.text(ix, iy + 150, "कूपिकाएँ (Alveoli)", 24, LIME, 800, "middle")
    d.text(ix, iy + 178, "O_{2} रक्त में, CO_{2} बाहर", 20, WHITE, 600, "middle")
    d.callout(cx + 30, 215, 640, 180, "स्वरयंत्र (Larynx)", "आवाज़ पैदा करता", CYAN, s1=22, s2=18)
    d.callout(cx - 20, 330, 60, 280, "श्वासनली (Trachea)", "उपास्थि के C-आकार के छल्ले", WHITE, s1=22, s2=18)
    d.callout(cx - 40, 480, 60, 400, "श्वसनी (Bronchi)", "दो शाखाएँ", "#E8C9A0", s1=22, s2=18)
    d.callout(cx - 200, 700, 40, 960, "दायाँ फेफड़ा: 3 पालियाँ", None, PINK, s1=22)
    d.callout(cx + 200, 700, 560, 960, "बायाँ फेफड़ा: 2 पालियाँ (छोटा)", None, PINK, s1=22)
    d.callout(cx + 300, 880, 850, 930, "डायाफ्राम (मध्यपट)", None, ORANGE, s1=22)
    d.rect(40, 1040, 1000, 150, fill=CARD, r=14)
    d.mtext(64, 1082, "• साँस लेना: डायाफ्राम सिकुड़कर चपटा → छाती का आयतन बढ़ता → हवा अंदर।\n"
                      "• मार्ग: नाक → ग्रसनी → स्वरयंत्र → श्वासनली → श्वसनी → श्वसनिकाएँ → कूपिकाएँ।\n"
                      "• कूपिकाओं की पतली दीवार और केशिकाएँ गैस-विनिमय आसान बनाती हैं।", 23, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- photosynthesis
@diagram(id="bio-photosynthesis", title_hi="प्रकाश संश्लेषण: क्या अंदर, क्या बाहर", title_en="Photosynthesis: inputs and outputs",
         caption_hi="CO₂ + जल + सूर्य-प्रकाश + क्लोरोफिल → ग्लूकोस + O₂; निकलने वाली O₂ जल से आती है।",
         caption_en="CO₂ + water + sunlight + chlorophyll → glucose + O₂; the released oxygen comes from water.",
         topics=["bio-5-1"], topics_daroga=["bio-1-19", "bio-1-1"],
         keywords_hi=["प्रकाश संश्लेषण", "प्रकाश-संश्लेषण", "क्लोरोफिल", "पर्णहरित", "रंध्र", "स्टोमेटा", "हरितलवक", "ग्लूकोस", "कार्बन डाइऑक्साइड", "जाइलम", "फ्लोएम", "पत्ती"],
         subjects=["bio"])
def photosyn():
    d = D(1150)
    d.header("प्रकाश संश्लेषण (Photosynthesis)", "हरे पौधे सूर्य के प्रकाश से अपना भोजन बनाते हैं")
    # sun
    sx, sy = 140, 250
    d.circle(sx, sy, 55, fill=YELLOW, stroke="none")
    for k in range(12):
        a = k * math.pi / 6
        d.line(sx + 70 * math.cos(a), sy + 70 * math.sin(a), sx + 95 * math.cos(a), sy + 95 * math.sin(a), YELLOW, 5)
    d.text(sx, sy + 135, "सूर्य का प्रकाश", 24, YELLOW, 700, "middle")
    # leaf
    lx0, ly = 300, 560
    d.path(f"M {lx0} {ly} C 420 360 760 330 920 520 C 760 760 430 770 {lx0} {ly} Z", fill="#2E6B36", stroke=GREEN, sw=5)
    d.path(f"M 250 {ly+30} L {lx0} {ly} C 500 520 700 510 900 520", stroke="#9BE39F", sw=5)
    for k in range(5):
        x = 400 + k * 95
        d.path(f"M {x} {ly-30+k*2} q 40 -50 80 -100", stroke="#6FC27A", sw=2.5)
        d.path(f"M {x} {ly-30+k*2} q 40 50 80 100", stroke="#6FC27A", sw=2.5)
    # stem
    d.path(f"M 250 {ly+30} C 200 700 200 800 220 900", stroke="#7A9A5A", sw=16)
    # light arrows to leaf
    for (x1, y1, x2, y2) in [(200, 300, 430, 470), (230, 270, 560, 450)]:
        d.arrow(x1, y1, x2, y2, YELLOW, 4, dash="12 8")
    # chloroplast bubble
    d.circle(610, 560, 36, fill="#3F8A48", stroke=LIME, sw=3)
    d.text(610, 568, "क्लोरोफिल", 13, WHITE, 700, "middle")
    d.callout(610, 525, 640, 300, "हरितलवक में क्लोरोफिल", "प्रकाश ऊर्जा सोखता है", LIME, s1=22, s2=18)
    # CO2 in
    d.arrow(1020, 360, 820, 470, CYAN, 6)
    d.text(1040, 330, "CO_{2} अंदर", 28, CYAN, 800, "end")
    d.text(1040, 300, "वायु से, रंध्रों द्वारा", 20, GREY, 400, "end")
    # O2 out
    d.arrow(800, 640, 1000, 760, WHITE, 6)
    d.text(1040, 800, "O_{2} बाहर", 28, WHITE, 800, "end")
    d.text(1040, 830, "रंध्रों से वायु में", 20, GREY, 400, "end")
    # water up
    d.arrow(160, 900, 240, 640, BLUE, 6)
    d.text(60, 940, "जल (H_{2}O) — जड़ों से, जाइलम द्वारा", 24, BLUE, 700)
    # glucose
    d.arrow(470, 640, 400, 830, ORANGE, 6)
    d.text(430, 870, "ग्लूकोस → स्टार्च के रूप में भंडारण", 24, ORANGE, 700)
    d.text(430, 900, "भोजन फ्लोएम द्वारा पूरे पौधे में", 20, GREY)
    # equation
    d.rect(40, 960, 1000, 150, fill=CARD, r=16)
    d.text(540, 1015, "6CO_{2} + 12H_{2}O  →  C_{6}H_{12}O_{6} + 6O_{2} + 6H_{2}O", 34, WHITE, 800, "middle")
    d.text(540, 1052, "(सूर्य-प्रकाश और क्लोरोफिल की उपस्थिति में)", 22, LIME, 600, "middle")
    d.text(540, 1088, "प्रकाश ऊर्जा → रासायनिक ऊर्जा · मुक्त O_{2} जल के अपघटन से आती है", 21, GREY, 400, "middle")
    d.footer()
    return d


# ---------------------------------------------------------------- vitamins
@diagram(id="bio-vitamins", title_hi="विटामिन: रासायनिक नाम, कमी से रोग और स्रोत", title_en="Vitamins: chemical names, deficiency diseases and sources",
         caption_hi="A-रतौंधी, B1-बेरी-बेरी, C-स्कर्वी, D-रिकेट्स, K-रक्त का थक्का न जमना; A, D, E, K वसा में घुलनशील।",
         caption_en="A: night blindness, B1: beriberi, C: scurvy, D: rickets, K: poor clotting; A, D, E, K are fat-soluble.",
         topics=["bio-2-1"], topics_daroga=["bio-1-3"],
         keywords_hi=["विटामिन", "रतौंधी", "बेरी-बेरी", "बेरीबेरी", "स्कर्वी", "रिकेट्स", "सूखा रोग", "पेलाग्रा", "एस्कॉर्बिक", "कैल्सिफेरॉल", "रेटिनॉल", "थायमिन", "टोकोफेरॉल", "घुलनशील", "कमी से"],
         subjects=["bio"])
def vitamins():
    d = D(1200)
    d.header("विटामिन (Vitamins)", "हरा = वसा में घुलनशील (A, D, E, K) · नीला = जल में घुलनशील (B, C)")
    rows = [["विटामिन", "रासायनिक नाम", "कमी से रोग", "मुख्य स्रोत"],
            ["A", "रेटिनॉल", "रतौंधी (रात में कम दिखना)", "गाजर, दूध, हरी सब्ज़ी"],
            ["B1", "थायमिन", "बेरी-बेरी", "अनाज, दालें"],
            ["B2", "राइबोफ्लेविन", "होंठ-जीभ फटना (कीलोसिस)", "दूध, अंडा"],
            ["B3", "नियासिन", "पेलाग्रा", "मूँगफली, मांस"],
            ["B9", "फोलिक अम्ल", "रक्ताल्पता (एनीमिया)", "हरी पत्तेदार सब्ज़ी"],
            ["B12", "सायनोकोबालामिन", "घातक रक्ताल्पता", "मांस, दूध (Co युक्त)"],
            ["C", "एस्कॉर्बिक अम्ल", "स्कर्वी (मसूड़ों से खून)", "आँवला, नींबू, संतरा"],
            ["D", "कैल्सिफेरॉल", "रिकेट्स (बच्चे), ऑस्टियोमलेशिया", "धूप, मछली का तेल"],
            ["E", "टोकोफेरॉल", "जनन क्षमता पर प्रभाव (बंध्यता)", "वनस्पति तेल, अंकुरित अनाज"],
            ["K", "फिलोक्विनोन", "रक्त का थक्का न जमना", "हरी पत्तेदार सब्ज़ी"]]
    fat = {"A", "D", "E", "K"}
    y = 170
    colw = [130, 250, 330, 290]
    # draw table manually to colour first column
    y = d.table(40, y, colw, rows, size=23, pad=11, colors=[WHITE, GREY, WHITE, GREY], weights=[800, 400, 600, 400])
    # colour badges over first column
    yy = 170
    # recompute row positions by re-measuring
    hs = []
    for r in rows:
        nl = max(len(wrap(c, 23, colw[i] - 22, 800 if r is rows[0] else 400)) for i, c in enumerate(r))
        hs.append(nl * 23 * 1.25 + 22)
    yy += hs[0]
    for r, h in zip(rows[1:], hs[1:]):
        col = GREEN if r[0] in fat else BLUE
        d.rect(52, yy + h / 2 - 17, 76, 34, fill=col, r=17)
        d.text(90, yy + h / 2 + 8, r[0], 22, BG, 800, "middle")
        yy += h
    d.rect(40, y + 30, 1000, 120, fill=CARD, r=14)
    d.mtext(64, y + 75, "• 'विटामिन' शब्द: कासिमिर फंक · विटामिन D धूप से त्वचा में बनता है\n"
                        "• विटामिन C ताप से नष्ट हो जाता है · B12 में कोबाल्ट होता है", 23, WHITE)
    d.h = y + 210
    d.footer()
    return d


# ---------------------------------------------------------------- five kingdoms
@diagram(id="bio-five-kingdoms", title_hi="व्हिटेकर का पाँच जगत वर्गीकरण और वर्गिकी पदानुक्रम", title_en="Whittaker's five-kingdom classification and taxonomic hierarchy",
         caption_hi="मोनेरा, प्रोटिस्टा, कवक, पादप, जंतु (1969); जगत → संघ → वर्ग → गण → कुल → वंश → जाति।",
         caption_en="Monera, Protista, Fungi, Plantae, Animalia (1969); kingdom → phylum → class → order → family → genus → species.",
         topics=["bio-4-3", "bio-4-6"], topics_daroga=["bio-1-18", "bio-1-28"],
         keywords_hi=["जगत", "मोनेरा", "प्रोटिस्टा", "कवक", "व्हिटेकर", "वर्गीकरण", "द्विनाम", "लिनियस", "वंश", "जाति", "संघ", "प्रोकैरियोट", "यूकैरियोट"],
         subjects=["bio"])
def kingdoms():
    d = D(1200)
    d.header("पाँच जगत वर्गीकरण", "आर. एच. व्हिटेकर (1969)")
    ks = [("मोनेरा", "Monera", CYAN, "प्रोकैरियोटिक, एककोशिकीय", "जीवाणु, नील-हरित शैवाल"),
          ("प्रोटिस्टा", "Protista", VIOLET, "यूकैरियोटिक, एककोशिकीय", "अमीबा, पैरामीशियम, युग्लीना"),
          ("कवक", "Fungi", ORANGE, "परपोषी; भित्ति काइटिन की", "मशरूम, यीस्ट, फफूँद"),
          ("पादप", "Plantae", GREEN, "स्वपोषी; भित्ति सेलुलोस की", "शैवाल से पुष्पी पौधे"),
          ("जंतु", "Animalia", PINK, "परपोषी; कोशिका भित्ति नहीं", "स्पंज से मनुष्य")]
    d.rect(390, 170, 300, 70, fill=LIME, r=35)
    d.text(540, 215, "सजीव (Living)", 28, BG, 800, "middle")
    for i, (hn, en, col, f1, f2) in enumerate(ks):
        x = 40 + i * 202
        d.line(540, 240, x + 91, 300, DIM, 3)
        d.rect(x, 300, 186, 300, fill=CARD, stroke=col, sw=3, r=14)
        d.text(x + 93, 345, hn, 28, col, 800, "middle")
        d.text(x + 93, 375, en, 20, GREY, 400, "middle")
        d.mtext(x + 93, 425, f1, 20, WHITE, 600, "middle", maxw=166)
        d.mtext(x + 93, 515, f2, 20, GREY, 400, "middle", maxw=166)
    d.text(40, 660, "वर्गिकी पदानुक्रम (ऊपर से नीचे)", 28, LIME, 800)
    levels = [("जगत", "Kingdom", "जंतु"), ("संघ", "Phylum", "कॉर्डेटा"), ("वर्ग", "Class", "मैमेलिया (स्तनधारी)"),
              ("गण", "Order", "प्राइमेट्स"), ("कुल", "Family", "होमिनिडी"), ("वंश", "Genus", "होमो"), ("जाति", "Species", "सेपियंस")]
    for i, (hn, en, ex) in enumerate(levels):
        y = 690 + i * 56
        w = 560 - i * 50
        d.rect(40, y, w, 48, fill=CARD2, r=10)
        d.text(60, y + 33, f"{hn} ({en})", 23, WHITE, 700)
        d.text(40 + w - 14, y + 33, ex, 21, LIME, 600, "end")
    d.rect(640, 690, 400, 280, fill=CARD, r=14)
    d.mtext(664, 735, "मनुष्य का वैज्ञानिक नाम", 23, GREY, 600)
    d.text(664, 785, "Homo sapiens", 36, LIME, 800)
    d.mtext(664, 840, "द्विनाम पद्धति: पहला शब्द वंश, दूसरा जाति।\n"
                      "जनक: कैरोलस लिनियस।\n"
                      "जाति = वर्गीकरण की मूल इकाई।", 22, WHITE, maxw=360)
    d.h = 1150
    d.footer()
    return d


# ---------------------------------------------------------------- DNA
@diagram(id="bio-dna", title_hi="DNA की द्विकुंडलित संरचना और क्षार-युग्म", title_en="DNA double helix and base pairing",
         caption_hi="A हमेशा T से, G हमेशा C से जुड़ता है; RNA में T की जगह U (यूरैसिल)।",
         caption_en="A pairs with T and G with C; RNA has uracil (U) instead of thymine.",
         topics=["bio-4-1"], topics_daroga=["bio-1-13"],
         keywords_hi=["DNA", "डीएनए", "RNA", "द्विकुंडली", "वॉटसन", "क्रिक", "एडिनीन", "थाइमीन", "ग्वानीन", "साइटोसीन", "यूरैसिल", "न्यूक्लियोटाइड", "जीन", "गुणसूत्र"],
         subjects=["bio"])
def dna():
    d = D(1150)
    d.header("DNA: द्विकुंडलित संरचना (Double Helix)", "वॉटसन और क्रिक (1953) का मॉडल")
    cx, y0, y1 = 300, 190, 930
    amp = 120
    pairs = [("A", "T"), ("G", "C"), ("T", "A"), ("C", "G"), ("A", "T"), ("G", "C"), ("C", "G"), ("T", "A"),
             ("A", "T"), ("G", "C"), ("T", "A"), ("C", "G"), ("G", "C"), ("A", "T")]
    colors = {"A": RED, "T": ORANGE, "G": BLUE, "C": CYAN}
    n = 160
    pts1 = [(cx + amp * math.sin(2 * math.pi * 2 * k / n), y0 + (y1 - y0) * k / n) for k in range(n + 1)]
    pts2 = [(cx - amp * math.sin(2 * math.pi * 2 * k / n), y0 + (y1 - y0) * k / n) for k in range(n + 1)]
    for i, (b1, b2) in enumerate(pairs):
        t = (i + 0.5) / len(pairs)
        y = y0 + (y1 - y0) * t
        xa = cx + amp * math.sin(2 * math.pi * 2 * t)
        xb = cx - amp * math.sin(2 * math.pi * 2 * t)
        xm = (xa + xb) / 2
        if abs(xa - xb) < 14:
            continue
        d.line(xa, y, xm, y, colors[b1], 9, cap="butt")
        d.line(xm, y, xb, y, colors[b2], 9, cap="butt")
    d.poly(pts1, stroke=LIME, sw=8, closed=False)
    d.poly(pts2, stroke=VIOLET, sw=8, closed=False)
    d.callout(cx + 118, 250, 480, 210, "शर्करा-फॉस्फेट शृंखला", "(डीऑक्सीराइबोज़ शर्करा)", LIME, s1=22, s2=18)
    d.callout(cx + 40, 480, 480, 470, "क्षार-युग्म (Base pair)", "हाइड्रोजन बंध से जुड़े", WHITE, s1=22, s2=18)
    # base pair legend
    x = 560
    y = 590
    d.rect(x, y, 480, 330, fill=CARD, r=16)
    d.text(x + 24, y + 44, "क्षार-युग्मन का नियम", 26, LIME, 800)
    for i, (a, b, hb, an, bn) in enumerate([("A", "T", "2", "एडिनीन", "थाइमीन"), ("G", "C", "3", "ग्वानीन", "साइटोसीन")]):
        yy = y + 90 + i * 110
        d.rect(x + 24, yy, 60, 46, fill=colors[a], r=10); d.text(x + 54, yy + 33, a, 28, BG, 800, "middle")
        d.text(x + 140, yy + 33, "═" if hb == "2" else "≡", 30, WHITE, 800, "middle")
        d.rect(x + 196, yy, 60, 46, fill=colors[b], r=10); d.text(x + 226, yy + 33, b, 28, BG, 800, "middle")
        d.text(x + 276, yy + 22, f"{an} – {bn}", 20, WHITE, 600)
        d.text(x + 276, yy + 48, f"{hb} हाइड्रोजन बंध", 20, GREY)
    d.text(x + 24, y + 310, "प्यूरीन: A, G · पिरिमिडीन: T, C (RNA में U)", 20, GREY)
    d.rect(40, 960, 1000, 140, fill=CARD2, r=14)
    d.mtext(64, 1002, "• DNA = आनुवंशिक पदार्थ; केंद्रक के गुणसूत्रों में (कुछ माइटोकॉन्ड्रिया व हरितलवक में भी)।\n"
                      "• RNA: एकल रज्जु, शर्करा राइबोज़, थाइमीन (T) की जगह यूरैसिल (U)।\n"
                      "• मनुष्य में 23 जोड़ी (46) गुणसूत्र।", 23, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- Mendel
@diagram(id="bio-mendel-cross", title_hi="मेंडल का एकसंकर क्रॉस (3:1)", title_en="Mendel's monohybrid cross (3:1)",
         caption_hi="Tt × Tt से F₂ में लक्षण प्रारूप 3 लंबा : 1 बौना, जीन प्रारूप 1 : 2 : 1।",
         caption_en="Tt × Tt gives F₂ phenotype 3 tall : 1 dwarf and genotype 1 : 2 : 1.",
         topics=["bio-4-1"], topics_daroga=["bio-1-13"],
         keywords_hi=["मेंडल", "एकसंकर", "द्विसंकर", "3:1", "9:3:3:1", "1:2:1", "प्रभावी", "अप्रभावी", "मटर", "जीन प्रारूप", "लक्षण प्रारूप", "आनुवंशिकी"],
         subjects=["bio"])
def mendel():
    d = D(1150)
    d.header("मेंडल का एकसंकर क्रॉस", "मटर (Pisum sativum) — लंबा (T) प्रभावी, बौना (t) अप्रभावी")
    d.label_box(60, 175, 440, "जनक (P): TT लंबा × tt बौना", 25, CARD2, WHITE, 700)
    d.arrow(280, 245, 280, 290, LINE, 3)
    d.label_box(60, 295, 440, "F₁: सभी Tt — लंबे", 25, CARD2, LIME, 700)
    d.arrow(280, 365, 280, 410, LINE, 3)
    d.label_box(60, 415, 440, "स्व-परागण: Tt × Tt", 25, CARD2, WHITE, 700)
    # punnett
    x0, y0, c = 640, 185, 160
    d.text(x0 + 90 + c - 5, y0, "पराग के युग्मक", 21, GREY, 600, "middle")
    d.text(x0 - 22, y0 + 80 + c, "अंड के युग्मक", 21, GREY, 600, "middle", rot=-90)
    for j, g in enumerate("Tt"):
        d.rect(x0 + 90 + j * c, y0 + 10, c - 10, 60, fill=CARD2, r=10)
        d.text(x0 + 90 + j * c + (c - 10) / 2, y0 + 52, g, 30, LIME, 800, "middle")
        d.rect(x0, y0 + 80 + j * c, 80, c - 10, fill=CARD2, r=10)
        d.text(x0 + 40, y0 + 80 + j * c + c / 2 + 8, g, 30, LIME, 800, "middle")
    cells = [["TT", "Tt"], ["Tt", "tt"]]
    for i in range(2):
        for j in range(2):
            g = cells[i][j]
            tall = "T" in g
            x = x0 + 90 + j * c
            y = y0 + 80 + i * c
            d.rect(x, y, c - 10, c - 10, fill="#2E5A34" if tall else "#5A3A2E", stroke=GREEN if tall else ORANGE, sw=3, r=12)
            d.text(x + (c - 10) / 2, y + 68, g, 38, WHITE, 800, "middle")
            d.text(x + (c - 10) / 2, y + 108, "लंबा" if tall else "बौना", 23, GREEN if tall else ORANGE, 700, "middle")
    # plant icons on left
    yb = 600
    for k, tall in enumerate([True, True, True, False]):
        x = 110 + k * 100
        h = 200 if tall else 90
        d.line(x, yb + 230, x, yb + 230 - h, GREEN if tall else ORANGE, 6)
        for m in range(3 if tall else 1):
            yy = yb + 230 - h + 30 + m * 55
            d.ellipse(x - 22, yy, 22, 10, fill="#3F8A48", stroke="none", rot=-25)
            d.ellipse(x + 22, yy + 15, 22, 10, fill="#3F8A48", stroke="none", rot=25)
    d.text(260, yb + 275, "3 लंबे : 1 बौना", 30, LIME, 800, "middle")
    d.rect(560, 620, 480, 280, fill=CARD, r=16)
    d.text(584, 665, "F₂ पीढ़ी का परिणाम", 26, LIME, 800)
    d.mtext(584, 715, "लक्षण प्रारूप (Phenotype):\n3 लंबा : 1 बौना", 24, WHITE)
    d.mtext(584, 810, "जीन प्रारूप (Genotype):\n1 TT : 2 Tt : 1 tt", 24, WHITE)
    d.h = 1090
    d.rect(40, 940, 1000, 110, fill=CARD2, r=14)
    d.mtext(64, 982, "• द्विसंकर क्रॉस (दो लक्षण) का F₂ लक्षण प्रारूप अनुपात: 9 : 3 : 3 : 1।\n"
                     "• मेंडल = 'आनुवंशिकी के जनक'; प्रयोग मटर पर; पृथक्करण और स्वतंत्र अपव्यूहन के नियम।", 23, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- diseases
@diagram(id="bio-diseases-pathogens", title_hi="रोग और उनके रोगाणु: जीवाणु, विषाणु, प्रोटोज़ोआ, कवक", title_en="Diseases by pathogen type",
         caption_hi="मलेरिया-प्लाज़्मोडियम (मादा एनोफ़िलीज़), कालाज़ार-लीशमैनिया (बालू मक्खी), डेंगू-विषाणु (एडीज़)।",
         caption_en="Malaria: Plasmodium via female Anopheles; kala-azar: Leishmania via sandfly; dengue: virus via Aedes.",
         topics=["bio-2-3", "bio-2-4"], topics_daroga=["bio-1-2", "bio-1-6"],
         keywords_hi=["रोग", "जीवाणु", "विषाणु", "वायरस", "प्रोटोजोआ", "प्रोटोज़ोआ", "कवक", "मलेरिया", "कालाजार", "काला-अजार", "डेंगू", "क्षय", "टीबी", "हैजा", "टायफाइड", "पोलियो", "एड्स", "रेबीज", "मच्छर", "बालू मक्खी"],
         subjects=["bio"])
def diseases():
    d = D(1240)
    d.header("रोग और रोगाणु", "कौन-सा रोग किस प्रकार के सूक्ष्मजीव से होता है")
    cols = [("जीवाणु (Bacteria)", CYAN, ["क्षय रोग / TB", "हैजा", "टायफ़ाइड", "टिटनेस", "डिप्थीरिया", "कुष्ठ रोग", "प्लेग", "निमोनिया"]),
            ("विषाणु (Virus)", PINK, ["एड्स (HIV)", "पोलियो", "खसरा", "रेबीज़", "डेंगू", "छोटी माता (Chickenpox)", "हेपेटाइटिस", "कोविड-19", "इन्फ्लुएंज़ा"]),
            ("प्रोटोज़ोआ", ORANGE, ["मलेरिया (प्लाज़्मोडियम)", "कालाज़ार (लीशमैनिया)", "अमीबी पेचिश", "निद्रा रोग (ट्रिपैनोसोमा)"]),
            ("कवक (Fungi)", GREEN, ["दाद (Ringworm)", "एथलीट फुट", "कैंडिडिएसिस"])]
    for i, (hn, col, items) in enumerate(cols):
        x = 40 + i * 252
        d.rect(x, 170, 236, 430, fill=CARD, stroke=col, sw=3, r=14)
        d.rect(x, 170, 236, 60, fill=col, r=14)
        d.rect(x, 210, 236, 20, fill=col, r=0)
        d.text(x + 118, 210, hn, 23, BG, 800, "middle")
        y = 270
        for it in items:
            y = d.mtext(x + 18, y, "• " + it, 21, WHITE, 400, maxw=205) + 26
    rows = [["रोग", "रोगाणु", "वाहक"],
            ["मलेरिया", "प्लाज़्मोडियम (प्रोटोज़ोआ)", "मादा एनोफ़िलीज़ मच्छर"],
            ["डेंगू, चिकनगुनिया", "विषाणु", "एडीज़ मच्छर"],
            ["फाइलेरिया (हाथीपाँव)", "वुचेरेरिया (कृमि)", "क्यूलेक्स मच्छर"],
            ["कालाज़ार", "लीशमैनिया डोनोवानी", "बालू मक्खी (सैंडफ्लाई)"],
            ["प्लेग", "यर्सीनिया पेस्टिस (जीवाणु)", "चूहे का पिस्सू"],
            ["निद्रा रोग", "ट्रिपैनोसोमा", "सी-सी (त्से-त्से) मक्खी"]]
    y = d.table(40, 630, [300, 380, 320], rows, size=22, pad=10, colors=[LIME, WHITE, WHITE], weights=[700, 400, 400])
    d.h = y + 130
    d.footer("टीबी का टीका: BCG · पोलियो के टीके: साल्क (इंजेक्शन) और सेबिन (मुख से)")
    return d
