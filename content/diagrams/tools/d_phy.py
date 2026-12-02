from lib import *
import math


def _axis(d, x0, x1, y, labels):
    d.line(x0, y, x1, y, GREY, 2, dash="10 6")
    for x, t in labels:
        d.circle(x, y, 5, fill=WHITE, stroke="none")
        d.text(x, y + 32, t, 22, WHITE, 700, "middle")


def _ray(d, pts, col=LIME, sw=3, dashed_from=None):
    for i in range(len(pts) - 1):
        (x1, y1), (x2, y2) = pts[i], pts[i + 1]
        d.line(x1, y1, x2, y2, col, sw)
        if math.hypot(x2 - x1, y2 - y1) > 80:
            d.mid_arrow(x1, y1, x2, y2, col, sw, 0.5, 12)


def _obj(d, x, y0, y1, col=ORANGE, label="वस्तु"):
    d.arrow(x, y0, x, y1, col, 6)
    d.text(x - 12, (y0 + y1) / 2 + 8, label, 22, col, 700, "end")


def _clip(p, q, x0=50, x1=1030, y0=150, y1=650):
    """extend ray from p through q until it leaves the box; return end point"""
    (px, py), (qx, qy) = p, q
    dx, dy = qx - px, qy - py
    ts = []
    if dx > 0: ts.append((x1 - px) / dx)
    if dx < 0: ts.append((x0 - px) / dx)
    if dy > 0: ts.append((y1 - py) / dy)
    if dy < 0: ts.append((y0 - py) / dy)
    t = min(t for t in ts if t > 0)
    return (px + dx * t, py + dy * t)


def _extend(p, q, x):
    """point on line pq at abscissa x"""
    (x1, y1), (x2, y2) = p, q
    return (x, y1 + (y2 - y1) * (x - x1) / (x2 - x1))


# ---------------------------------------------------------------- convex lens
@diagram(id="phy-convex-lens", title_hi="उत्तल लेंस: प्रतिबिंब बनना (किरण आरेख)", title_en="Convex lens: image formation (ray diagram)",
         caption_hi="वस्तु 2F₁ से परे हो तो प्रतिबिंब F₂ और 2F₂ के बीच — वास्तविक, उल्टा, छोटा।",
         caption_en="Object beyond 2F₁ gives a real, inverted, diminished image between F₂ and 2F₂.",
         topics=["physics-2-2"], topics_daroga=["physics-1-2", "physics-1-29"],
         keywords_hi=["उत्तल लेंस", "अभिसारी", "फोकस", "फोकस दूरी", "प्रतिबिंब", "वास्तविक", "आभासी", "आवर्धक", "2F", "प्रकाशिक केंद्र", "लेंस"],
         subjects=["physics"])
def convex_lens():
    d = D(1300)
    d.header("उत्तल लेंस (Convex Lens)", "अभिसारी लेंस — समानांतर किरणें F₂ पर मिलती हैं")
    LX, AY, f = 560, 420, 130
    u, h = -340, 120
    v = 1 / (1 / f + 1 / u)
    m = v / u
    hi = h * m
    ox, oy = LX + u, AY - h
    ix, iy = LX + v, AY - hi
    _axis(d, 60, 1030, AY, [(LX - 2 * f, "2F₁"), (LX - f, "F₁"), (LX + f, "F₂"), (LX + 2 * f, "2F₂")])
    d.text(LX + 12, AY + 32, "O", 22, WHITE, 700)
    d.ellipse(LX, AY, 26, 175, fill="#22344A", stroke=CYAN, sw=4)
    d.arrow(LX, AY - 170, LX, AY - 182, CYAN, 3); d.arrow(LX, AY + 170, LX, AY + 182, CYAN, 3)
    _obj(d, ox, AY, oy)
    # ray 1: parallel then through F2
    _ray(d, [(ox, oy), (LX, oy), _extend((LX, oy), (LX + f, AY), ix + 120)], LIME)
    # ray 2: through centre
    _ray(d, [(ox, oy), _extend((ox, oy), (LX, AY), ix + 120)], YELLOW)
    # ray 3: through F1 then parallel
    p = _extend((ox, oy), (LX - f, AY), LX)
    _ray(d, [(ox, oy), p, (ix + 120, p[1])], PINK)
    d.arrow(ix, AY, ix, iy, RED, 6)
    d.text(ix - 30, iy + 75, "प्रतिबिंब", 22, RED, 700, "end")
    d.text(ix - 30, iy + 101, "वास्तविक, उल्टा, छोटा", 20, GREY, 400, "end")
    rows = [["वस्तु की स्थिति", "प्रतिबिंब की स्थिति", "प्रकृति और आकार"],
            ["अनंत पर", "F₂ पर", "वास्तविक, उल्टा, बिंदु जैसा"],
            ["2F₁ से परे", "F₂ और 2F₂ के बीच", "वास्तविक, उल्टा, छोटा"],
            ["2F₁ पर", "2F₂ पर", "वास्तविक, उल्टा, समान आकार"],
            ["F₁ और 2F₁ के बीच", "2F₂ से परे", "वास्तविक, उल्टा, बड़ा"],
            ["F₁ पर", "अनंत पर", "वास्तविक, उल्टा, बहुत बड़ा"],
            ["F₁ और O के बीच", "वस्तु की ओर ही", "आभासी, सीधा, बड़ा (आवर्धक लेंस)"]]
    y = d.table(40, 690, [300, 300, 400], rows, size=23, pad=10, colors=[LIME, WHITE, WHITE], weights=[700, 400, 400])
    d.text(40, y + 40, "किरण-नियम: ① अक्ष के समानांतर → F₂ से होकर  ② O से होकर → बिना मुड़े  ③ F₁ से होकर → समानांतर", 21, GREY)
    d.text(40, y + 72, "क्षमता P = 1/f (मीटर में), मात्रक डायोप्टर (D); उत्तल लेंस की क्षमता धनात्मक", 21, GREY)
    d.h = y + 130
    d.footer()
    return d


# ---------------------------------------------------------------- concave lens
@diagram(id="phy-concave-lens", title_hi="अवतल लेंस: प्रतिबिंब हमेशा आभासी, सीधा, छोटा", title_en="Concave lens: image always virtual, erect, diminished",
         caption_hi="अवतल (अपसारी) लेंस हर स्थिति में आभासी, सीधा और छोटा प्रतिबिंब बनाता है — निकट दृष्टि दोष में उपयोग।",
         caption_en="A concave (diverging) lens always forms a virtual, erect, diminished image; used for myopia.",
         topics=["physics-2-2"], topics_daroga=["physics-1-2", "physics-1-29"],
         keywords_hi=["अवतल लेंस", "अपसारी", "फोकस", "आभासी", "सीधा", "निकट दृष्टि", "लेंस", "ऋणात्मक"],
         subjects=["physics"])
def concave_lens():
    d = D(1000)
    d.header("अवतल लेंस (Concave Lens)", "अपसारी लेंस — समानांतर किरणें F₁ से आती हुई प्रतीत होती हैं")
    LX, AY, f = 600, 420, 160
    u, h = -380, 130
    v = 1 / (1 / (-f) + 1 / u)
    hi = h * v / u
    ox, oy = LX + u, AY - h
    ix, iy = LX + v, AY - hi
    _axis(d, 60, 1030, AY, [(LX - 2 * f, "2F₁"), (LX - f, "F₁"), (LX + f, "F₂"), (LX + 2 * f, "2F₂")])
    d.path(f"M {LX-22} {AY-175} L {LX+22} {AY-175} Q {LX+4} {AY} {LX+22} {AY+175} L {LX-22} {AY+175} Q {LX-4} {AY} {LX-22} {AY-175} Z",
           fill="#22344A", stroke=CYAN, sw=4)
    _obj(d, ox, AY, oy)
    # ray 1: parallel, diverges as if from F1
    q = _clip((LX, oy), _extend((LX - f, AY), (LX, oy), LX + 100))
    _ray(d, [(ox, oy), (LX, oy), q], LIME)
    d.line(LX, oy, LX - f, AY, LIME, 2, dash="8 6")
    # ray 2: through centre
    _ray(d, [(ox, oy), _clip((ox, oy), (LX, AY))], YELLOW)
    d.arrow(ix, AY, ix, iy, RED, 5)
    d.text(ix - 10, iy - 16, "प्रतिबिंब", 22, RED, 700, "end")
    d.h = 960
    d.rect(40, 660, 1000, 240, fill=CARD, r=16)
    d.mtext(64, 685, "• वस्तु कहीं भी हो: प्रतिबिंब F₁ और O के बीच, वस्तु की ओर ही।\n"
                     "• प्रकृति: आभासी, सीधा, वस्तु से छोटा।\n"
                     "• फोकस दूरी और क्षमता ऋणात्मक (−) मानी जाती है।\n"
                     "• उपयोग: निकट दृष्टि दोष (Myopia) का चश्मा, दरवाज़े की 'पीप-होल'।\n"
                     "• धराशायी रेखा = आभासी किरण (पीछे की ओर बढ़ाई गई)।", 24, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- concave mirror
@diagram(id="phy-concave-mirror", title_hi="अवतल दर्पण: प्रतिबिंब बनना (किरण आरेख)", title_en="Concave mirror: image formation (ray diagram)",
         caption_hi="वस्तु C से परे हो तो प्रतिबिंब F और C के बीच — वास्तविक, उल्टा, छोटा; R = 2f।",
         caption_en="Object beyond C gives a real, inverted, diminished image between F and C; R = 2f.",
         topics=["physics-2-1"], topics_daroga=["physics-1-2", "physics-1-29"],
         keywords_hi=["अवतल दर्पण", "दर्पण", "वक्रता केंद्र", "फोकस", "ध्रुव", "परावर्तन", "प्रतिबिंब", "शेविंग", "हेडलाइट", "R = 2f", "वक्रता त्रिज्या"],
         subjects=["physics"])
def concave_mirror():
    d = D(1300)
    d.header("अवतल दर्पण (Concave Mirror)", "अभिसारी दर्पण — वक्रता त्रिज्या R = 2f")
    MX, AY, f = 900, 420, 150
    u, h = -400, 115
    v = 1 / (1 / (-f) - 1 / u)   # mirror: 1/v + 1/u = 1/f, f negative
    hi = -h * v / u
    ox, oy = MX + u, AY - h
    ix, iy = MX + v, AY - hi
    _axis(d, 40, MX, AY, [(MX - 2 * f, "C"), (MX - f, "F"), (MX, "")])
    d.text(MX - 26, AY + 32, "P", 22, WHITE, 700, "middle")
    d.path(f"M {MX-14} {AY-190} Q {MX+16} {AY} {MX-14} {AY+190}", stroke=CYAN, sw=6)
    for k in range(9):
        yy = AY - 170 + k * 42
        d.line(MX + 4, yy, MX + 20, yy - 12, DIM, 2)
    _obj(d, ox, AY, oy)
    _ray(d, [(ox, oy), (MX, oy), _clip((MX, oy), (MX - f, AY))], LIME)
    _ray(d, [(ox, oy), (MX, AY), _clip((MX, AY), (ox, 2 * AY - oy))], YELLOW)
    pF = _extend((ox, oy), (MX - f, AY), MX)
    _ray(d, [(ox, oy), pF, (60, pF[1])], PINK)
    d.arrow(ix, AY, ix, iy, RED, 6)
    d.text(ix, iy + 60, "प्रतिबिंब", 22, RED, 700, "middle")
    rows = [["वस्तु की स्थिति", "प्रतिबिंब की स्थिति", "प्रकृति और आकार"],
            ["अनंत पर", "F पर", "वास्तविक, उल्टा, बिंदु जैसा"],
            ["C से परे", "F और C के बीच", "वास्तविक, उल्टा, छोटा"],
            ["C पर", "C पर", "वास्तविक, उल्टा, समान आकार"],
            ["C और F के बीच", "C से परे", "वास्तविक, उल्टा, बड़ा"],
            ["F पर", "अनंत पर", "वास्तविक, उल्टा, बहुत बड़ा"],
            ["P और F के बीच", "दर्पण के पीछे", "आभासी, सीधा, बड़ा"]]
    y = d.table(40, 690, [300, 300, 400], rows, size=23, pad=10, colors=[LIME, WHITE, WHITE], weights=[700, 400, 400])
    d.mtext(40, y + 40, "उपयोग: दाढ़ी बनाने का दर्पण, दंत चिकित्सक, टॉर्च/हेडलाइट का परावर्तक, सौर भट्टी", 22, GREY, maxw=1000)
    d.h = y + 110
    d.footer()
    return d


# ---------------------------------------------------------------- convex mirror
@diagram(id="phy-convex-mirror", title_hi="उत्तल दर्पण: पीछे का दृश्य दिखाने वाला दर्पण", title_en="Convex mirror: the rear-view mirror",
         caption_hi="उत्तल दर्पण हमेशा आभासी, सीधा, छोटा प्रतिबिंब बनाता है और बड़ा दृष्टि-क्षेत्र देता है।",
         caption_en="A convex mirror always gives a virtual, erect, diminished image and a wide field of view.",
         topics=["physics-2-1"], topics_daroga=["physics-1-2", "physics-1-29"],
         keywords_hi=["उत्तल दर्पण", "पश्च दृश्य", "रियर व्यू", "दर्पण", "आभासी", "अपसारी", "दृष्टि-क्षेत्र", "स्ट्रीट लाइट"],
         subjects=["physics"])
def convex_mirror():
    d = D(1000)
    d.header("उत्तल दर्पण (Convex Mirror)", "अपसारी दर्पण — F और C दर्पण के पीछे")
    MX, AY, f = 560, 420, 160
    u, h = -380, 130
    v = 1 / (1 / f - 1 / u)
    hi = -h * v / u
    ox, oy = MX + u, AY - h
    ix, iy = MX + v, AY - hi
    _axis(d, 60, 1030, AY, [(MX, ""), (MX + f, "F"), (MX + 2 * f, "C")])
    d.text(MX - 30, AY + 32, "P", 22, WHITE, 700, "middle")
    d.path(f"M {MX+14} {AY-190} Q {MX-16} {AY} {MX+14} {AY+190}", stroke=CYAN, sw=6)
    for k in range(9):
        yy = AY - 170 + k * 42
        d.line(MX + 8, yy, MX + 26, yy - 12, DIM, 2)
    _obj(d, ox, AY, oy)
    # parallel ray reflects as if from F
    back = _clip((MX, oy), _extend((MX + f, AY), (MX, oy), MX - 100))
    _ray(d, [(ox, oy), (MX, oy), back], LIME)
    d.line(MX, oy, MX + f, AY, LIME, 2, dash="8 6")
    # ray towards C reflects back
    pC = _extend((ox, oy), (MX + 2 * f, AY), MX)
    _ray(d, [(ox, oy), pC], YELLOW)
    d.line(pC[0], pC[1], MX + 2 * f, AY, YELLOW, 2, dash="8 6")
    d.arrow(ix, AY, ix, iy, RED, 5)
    d.text(ix + 16, iy - 10, "आभासी प्रतिबिंब", 21, RED, 700)
    d.h = 900
    d.rect(40, 660, 1000, 180, fill=CARD, r=16)
    d.mtext(64, 685, "• प्रतिबिंब सदैव: दर्पण के पीछे P और F के बीच; आभासी, सीधा, छोटा।\n"
                     "• दृष्टि-क्षेत्र बड़ा होता है, इसलिए वाहनों में पश्च-दृश्य (Rear-view) दर्पण।\n"
                     "• अन्य उपयोग: सड़क के अंधे मोड़, दुकानों में सुरक्षा दर्पण।\n"
                     "• समतल दर्पण: प्रतिबिंब आभासी, सीधा, समान आकार, पार्श्व-परिवर्तित।", 24, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- refraction slab
@diagram(id="phy-refraction-slab", title_hi="प्रकाश का अपवर्तन: काँच की पट्टी से", title_en="Refraction of light through a glass slab",
         caption_hi="विरल से सघन माध्यम में किरण अभिलंब की ओर मुड़ती है; निर्गत किरण आपतित किरण के समानांतर।",
         caption_en="Light bends towards the normal entering a denser medium; the emergent ray is parallel to the incident ray.",
         topics=["physics-2-2"], topics_daroga=["physics-1-2", "physics-1-29"],
         keywords_hi=["अपवर्तन", "अपवर्तनांक", "अभिलंब", "सघन", "विरल", "स्नेल", "आपतन कोण", "अपवर्तन कोण", "काँच की पट्टी", "पार्श्व विस्थापन"],
         subjects=["physics"])
def refraction():
    d = D(1180)
    d.header("प्रकाश का अपवर्तन (Refraction)", "काँच की आयताकार पट्टी — अपवर्तनांक n ≈ 1.5")
    top, bot, x0, x1 = 360, 640, 180, 900
    d.rect(x0, top, x1 - x0, bot - top, fill="#22344A", stroke=CYAN, sw=3, r=4)
    d.text(x1 - 20, bot - 20, "काँच (सघन)", 24, CYAN, 700, "end")
    d.text(x1 - 20, top - 20, "वायु (विरल)", 24, GREY, 700, "end")
    d.text(x0 + 20, bot + 40, "वायु (विरल)", 24, GREY, 700, "start")
    i = math.radians(45)
    r = math.asin(math.sin(i) / 1.5)
    ax = 420
    sx, sy = ax - 210 * math.tan(i), top - 210
    bx = ax + (bot - top) * math.tan(r)
    ex, ey = bx + 200 * math.tan(i), bot + 200
    _ray(d, [(sx, sy), (ax, top)], LIME, 4)
    _ray(d, [(ax, top), (bx, bot)], YELLOW, 4)
    _ray(d, [(bx, bot), (ex, ey)], LIME, 4)
    # normals
    d.line(ax, top - 170, ax, top + 150, WHITE, 2, dash="8 6")
    d.line(bx, bot - 150, bx, bot + 170, WHITE, 2, dash="8 6")
    # undeviated extension and lateral shift
    ux, uy = ax + 380 * math.tan(i), top + 380
    d.line(ax, top, ux, uy, GREY, 2, dash="4 6")
    # angles arcs
    d.path(f"M {ax} {top-80} A 80 80 0 0 0 {ax-80*math.sin(i):.1f} {top-80*math.cos(i):.1f}", stroke=LIME, sw=3)
    d.text(ax - 30, top - 95, "i", 28, LIME, 800, "middle")
    d.path(f"M {ax} {top+90} A 90 90 0 0 0 {ax+90*math.sin(r):.1f} {top+90*math.cos(r):.1f}", stroke=YELLOW, sw=3)
    d.text(ax + 22, top + 120, "r", 28, YELLOW, 800, "middle")
    d.callout((sx + ax) / 2, (sy + top) / 2, 60, 200, "आपतित किरण", "(Incident ray)", LIME, s1=22, s2=18)
    d.callout((ax + bx) / 2 + 4, (top + bot) / 2, 600, 470, "अपवर्तित किरण", "अभिलंब की ओर मुड़ी", YELLOW, s1=22, s2=18)
    d.callout((bx + ex) / 2, (bot + ey) / 2, 700, 830, "निर्गत किरण", "आपतित किरण के समानांतर", LIME, s1=22, s2=18)
    d.callout(ax, top - 150, 470, 230, "अभिलंब (Normal)", None, WHITE, s1=22)
    sdir = (math.sin(i), math.cos(i))
    nrm = (math.cos(i), -math.sin(i))
    dist = (bx - ax) * nrm[0] + (bot - top) * nrm[1]
    qx, qy = ax + sdir[0] * 450, top + sdir[1] * 450
    px_, py_ = qx + nrm[0] * dist, qy + nrm[1] * dist
    d.arrow(qx, qy, px_, py_, ORANGE, 3, both=True)
    d.text(qx + 30, qy + 10, "पार्श्व विस्थापन", 22, ORANGE, 700)
    d.text(qx + 30, qy + 36, "(Lateral shift)", 18, GREY)
    d.h = 1130
    d.rect(40, 880, 1000, 190, fill=CARD, r=16)
    d.mtext(64, 925, "• विरल → सघन: अभिलंब की ओर (r < i)   • सघन → विरल: अभिलंब से दूर।\n"
                     "• स्नेल का नियम: n = sin i / sin r ;   n = c / v (निर्वात में चाल / माध्यम में चाल)\n"
                     "• उदाहरण: पानी में पेंसिल मुड़ी दिखना, तालाब का उथला दिखना, तारों का टिमटिमाना।\n"
                     "• हीरे का अपवर्तनांक ≈ 2.42 (बहुत अधिक); प्रकाश की चाल निर्वात में 3 × 10⁸ m/s।", 23, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- total internal reflection
@diagram(id="phy-total-internal-reflection", title_hi="पूर्ण आंतरिक परावर्तन और क्रांतिक कोण", title_en="Total internal reflection and critical angle",
         caption_hi="सघन से विरल में जाते समय आपतन कोण क्रांतिक कोण से अधिक हो तो प्रकाश पूरा परावर्तित होता है।",
         caption_en="Going from denser to rarer medium, light is totally reflected when the angle exceeds the critical angle.",
         topics=["physics-2-2", "physics-2-3"], topics_daroga=["physics-1-2", "physics-1-29"],
         keywords_hi=["पूर्ण आंतरिक परावर्तन", "क्रांतिक कोण", "प्रकाशिक तंतु", "ऑप्टिकल फाइबर", "मरीचिका", "हीरा", "चमक", "सघन", "विरल"],
         subjects=["physics"])
def tir():
    d = D(1120)
    d.header("पूर्ण आंतरिक परावर्तन (TIR)", "शर्तें: प्रकाश सघन → विरल माध्यम में जाए और आपतन कोण > क्रांतिक कोण")
    SY = 500
    d.rect(40, SY, 1000, 330, fill="#1D3550", r=0)
    d.text(60, SY + 40, "जल (सघन)", 24, CYAN, 700, "start")
    d.text(60, SY - 20, "वायु (विरल)", 24, GREY, 700, "start")
    d.line(40, SY, 1040, SY, CYAN, 3)
    src = (420, 720)
    d.circle(*src, 12, fill=YELLOW, stroke="none")
    d.text(src[0], src[1] + 45, "प्रकाश स्रोत", 22, YELLOW, 700, "middle")
    n = 1.33
    c = math.asin(1 / n)
    dep = src[1] - SY
    # case 1: i < C (to the left)
    a1 = math.radians(25)
    hx = src[0] - dep * math.tan(a1)
    rr = math.asin(n * math.sin(a1))
    _ray(d, [src, (hx, SY)], LIME, 4)
    _ray(d, [(hx, SY), (hx - 230 * math.tan(rr), SY - 230)], LIME, 4)
    d.line(hx, SY - 150, hx, SY + 150, WHITE, 2, dash="8 6")
    d.text(hx - 60, SY - 250, "i < C: अपवर्तन (वायु में)", 22, LIME, 700, "middle")
    # case 2: i = C
    hx = src[0] + dep * math.tan(c)
    _ray(d, [src, (hx, SY)], ORANGE, 4)
    _ray(d, [(hx, SY), (hx + 250, SY - 2)], ORANGE, 4)
    d.line(hx, SY - 150, hx, SY + 150, WHITE, 2, dash="8 6")
    d.text(hx + 20, SY - 40, "i = C: अपवर्तित किरण सतह के साथ (90°)", 22, ORANGE, 700, "start")
    # case 3: i > C
    a3 = math.radians(62)
    hx = src[0] + dep * math.tan(a3)
    _ray(d, [src, (hx, SY)], RED, 4)
    ex = 1030
    _ray(d, [(hx, SY), (ex, SY + (ex - hx) / math.tan(a3))], RED, 4)
    d.text(1020, SY + 300, "i > C: पूर्ण आंतरिक परावर्तन", 22, RED, 700, "end")
    d.text(540, 200, "जल के लिए क्रांतिक कोण C ≈ 48.8° · काँच ≈ 42° · हीरा ≈ 24.4°", 24, WHITE, 700, "middle")
    d.text(540, 236, "sin C = 1 / n", 26, LIME, 800, "middle")
    d.rect(40, 860, 1000, 190, fill=CARD, r=16)
    d.mtext(64, 905, "उदाहरण:\n• हीरे का चमकना (क्रांतिक कोण बहुत कम)\n• प्रकाशिक तंतु (Optical fibre) — संचार, एंडोस्कोपी\n"
                     "• मरीचिका (Mirage) — गर्म रेगिस्तान/सड़क पर पानी का भ्रम", 23, WHITE, maxw=960)
    d.h = 1120
    d.footer()
    return d


# ---------------------------------------------------------------- prism dispersion
@diagram(id="phy-prism-dispersion", title_hi="प्रिज़्म द्वारा श्वेत प्रकाश का वर्ण-विक्षेपण (VIBGYOR)", title_en="Dispersion of white light by a prism (VIBGYOR)",
         caption_hi="बैंगनी सबसे अधिक और लाल सबसे कम मुड़ता है; इंद्रधनुष भी वर्ण-विक्षेपण से बनता है।",
         caption_en="Violet bends the most and red the least; rainbows also form by dispersion.",
         topics=["physics-2-3"], topics_daroga=["physics-1-2", "physics-1-29"],
         keywords_hi=["प्रिज़्म", "प्रिज्म", "वर्ण-विक्षेपण", "विक्षेपण", "स्पेक्ट्रम", "इंद्रधनुष", "बैंगनी", "लाल", "VIBGYOR", "न्यूटन", "तरंगदैर्ध्य", "प्रकीर्णन"],
         subjects=["physics"])
def prism():
    d = D(1180)
    d.header("प्रिज़्म से वर्ण-विक्षेपण (Dispersion)", "श्वेत प्रकाश सात रंगों में बँट जाता है — न्यूटन ने दिखाया")
    A, B, C = (470, 190), (240, 640), (700, 640)
    d.poly([A, B, C], fill="#22344A", stroke=CYAN, sw=4)
    # white ray
    entry = (340, 445)
    d.line(60, 520, entry[0], entry[1], WHITE, 7)
    d.mid_arrow(60, 520, entry[0], entry[1], WHITE, 3, 0.5, 16)
    d.text(70, 560, "श्वेत प्रकाश", 26, WHITE, 800)
    cols = [("लाल", "#FF4D4D"), ("नारंगी", "#FF9A3C"), ("पीला", "#FFE14D"), ("हरा", "#5CDB6A"),
            ("नीला", "#3D8BFF"), ("जामुनी", "#5B4BFF"), ("बैंगनी", "#B266FF")]
    for k, (nm, col) in enumerate(cols):
        yy = 420 + k * 9
        ex = (A[0] + (yy - A[1]) * (C[0] - A[0]) / (C[1] - A[1]), yy)
        d.line(entry[0], entry[1], ex[0], ex[1], col, 3)
        end = (950, 470 + k * 50)
        d.line(ex[0], ex[1], end[0], end[1], col, 6)
        d.text(962, end[1] + 8, nm, 22, col, 700)
    d.text(470, 700, "काँच का प्रिज़्म", 24, CYAN, 700, "middle")
    d.text(780, 405, "सबसे कम मुड़ा: लाल", 21, "#FF4D4D", 700, "middle")
    d.text(780, 830, "सबसे अधिक मुड़ा: बैंगनी", 21, "#B266FF", 700, "middle")
    rows = [["रंग", "तरंगदैर्ध्य", "विचलन"],
            ["लाल (Red)", "सबसे अधिक", "सबसे कम"],
            ["बैंगनी (Violet)", "सबसे कम", "सबसे अधिक"]]
    y = d.table(40, 870, [340, 330, 330], rows, size=23, pad=10, colors=[WHITE, WHITE, WHITE])
    d.mtext(40, y + 40, "• रंगों का क्रम याद रखें: VIBGYOR / बैं-जा-नी-ह-पी-ना-ला\n"
                        "• इंद्रधनुष: वर्षा की बूँदों में अपवर्तन + पूर्ण आंतरिक परावर्तन + वर्ण-विक्षेपण; सूर्य की विपरीत दिशा में दिखता है।\n"
                        "• आकाश नीला और सूर्योदय-सूर्यास्त लाल: प्रकाश का प्रकीर्णन (Scattering)।", 22, GREY, maxw=1000)
    d.h = y + 190
    d.footer()
    return d


# ---------------------------------------------------------------- eye defects
@diagram(id="phy-eye-defects", title_hi="दृष्टि दोष: निकट दृष्टि और दूर दृष्टि तथा उनका सुधार", title_en="Eye defects: myopia and hypermetropia and their correction",
         caption_hi="निकट दृष्टि: प्रतिबिंब रेटिना के आगे → अवतल लेंस; दूर दृष्टि: रेटिना के पीछे → उत्तल लेंस।",
         caption_en="Myopia: image before the retina → concave lens; hypermetropia: behind the retina → convex lens.",
         topics=["physics-2-4", "bio-1-4"], topics_daroga=["bio-1-9", "physics-1-2"],
         keywords_hi=["दृष्टि दोष", "निकट दृष्टि", "दूर दृष्टि", "मायोपिया", "हाइपरमेट्रोपिया", "जरा-दूरदर्शिता", "प्रेसबायोपिया", "दृष्टिवैषम्य", "बेलनाकार", "द्विफोकसी", "चश्मा", "मोतियाबिंद"],
         subjects=["physics", "bio"])
def eye_defects():
    d = D(1260)
    d.header("दृष्टि दोष और सुधार", "लाल बिंदु = जहाँ किरणें मिलती हैं (फोकस)")

    def eye(cx, cy, focus_dx, lens=None, near=False, title="", sub="", col=WHITE):
        R = 95
        d.circle(cx, cy, R, fill="#232B3A", stroke=LINE, sw=4)
        d.path(f"M {cx+R*math.cos(math.radians(-130)):.1f} {cy+R*math.sin(math.radians(-130)):.1f} A {R-8} {R-8} 0 1 1 "
               f"{cx+R*math.cos(math.radians(130)):.1f} {cy+R*math.sin(math.radians(130)):.1f}", stroke=PINK, sw=5)
        lx = cx - R + 28
        d.ellipse(lx, cy, 14, 42, fill="#2F4F6F", stroke=WHITE, sw=3)
        retina = cx + R - 6
        fx = retina + focus_dx
        sx = cx - 330
        if lens:
            Lx = cx - 170
            if lens == "concave":
                d.path(f"M {Lx-14} {cy-70} L {Lx+14} {cy-70} Q {Lx+2} {cy} {Lx+14} {cy+70} L {Lx-14} {cy+70} Q {Lx-2} {cy} {Lx-14} {cy-70} Z",
                       fill="#22344A", stroke=CYAN, sw=3)
            else:
                d.ellipse(Lx, cy, 14, 70, fill="#22344A", stroke=CYAN, sw=3)
        for s in (-1, 1):
            y0 = cy + s * 34
            if near and not lens:
                ox = sx + 40
                d.line(ox, cy, lx, y0, LIME, 2.5)
                if fx <= retina:
                    d.line(lx, y0, fx, cy, LIME, 2.5)
                else:
                    ry = cy + s * 34 * (fx - retina + 2) / (fx - lx)
                    d.line(lx, y0, retina - 2, ry, LIME, 2.5)
                    d.line(retina - 2, ry, fx, cy, LIME, 2, dash="5 5")
            elif near and lens:
                ox = sx + 40
                Lx = cx - 170
                yl = cy + s * 22
                d.line(ox, cy, Lx, yl, LIME, 2.5)
                d.line(Lx, yl, lx, y0, LIME, 2.5)
                d.line(lx, y0, retina, cy, LIME, 2.5)
            elif lens:
                Lx = cx - 170
                d.line(sx, cy + s * 26, Lx, cy + s * 26, LIME, 2.5)
                d.line(Lx, cy + s * 26, lx, y0, LIME, 2.5)
                d.line(lx, y0, retina, cy, LIME, 2.5)
            else:
                d.line(sx, y0, lx, y0, LIME, 2.5)
                if fx <= retina:
                    d.line(lx, y0, fx, cy, LIME, 2.5)
                    d.line(fx, cy, retina - 4, cy - s * 34 * (retina - fx) / (fx - lx), LIME, 2.5)
                else:
                    d.line(lx, y0, retina - 2, cy + s * 34 * (fx - retina + 2) / (fx - lx), LIME, 2.5)
        if near:
            d.arrow(sx + 40, cy + 40, sx + 40, cy - 40, ORANGE, 4)
            d.text(sx + 40, cy + 72, "निकट वस्तु", 18, ORANGE, 600, "middle")
        d.circle(fx if not lens else retina, cy, 7, fill=RED, stroke="none")
        if fx > retina and not lens:
            d.circle(fx, cy, 7, fill="none", stroke=RED, sw=2, dash="3 3")
        d.text(cx - 330, cy - 120, title, 25, col, 800)
        d.text(cx - 330, cy - 92, sub, 19, GREY)

    eye(380, 330, -60, None, False, "निकट दृष्टि दोष (Myopia)", "दूर की वस्तु: प्रतिबिंब रेटिना के आगे", RED)
    eye(900, 330, 0, "concave", False, "सुधार: अवतल लेंस", "किरणें फैलकर रेटिना पर", GREEN)
    eye(380, 700, 50, None, True, "दूर दृष्टि दोष (Hypermetropia)", "निकट वस्तु: प्रतिबिंब रेटिना के पीछे", RED)
    eye(900, 700, 0, "convex", True, "सुधार: उत्तल लेंस", "किरणें सिकुड़कर रेटिना पर", GREEN)
    rows = [["दोष", "कारण", "सुधार"],
            ["निकट दृष्टि (Myopia)", "नेत्र-गोलक लंबा / लेंस की क्षमता अधिक", "अवतल लेंस"],
            ["दूर दृष्टि (Hypermetropia)", "नेत्र-गोलक छोटा / फोकस दूरी अधिक", "उत्तल लेंस"],
            ["जरा-दूरदर्शिता (Presbyopia)", "उम्र के साथ समंजन क्षमता घटना", "द्विफोकसी लेंस"],
            ["दृष्टिवैषम्य (Astigmatism)", "कॉर्निया की वक्रता असमान", "बेलनाकार लेंस"]]
    y = d.table(40, 870, [330, 450, 220], rows, size=22, pad=10, colors=[LIME, WHITE, YELLOW], weights=[700, 400, 700])
    d.h = y + 70
    d.footer()
    return d


# ---------------------------------------------------------------- circuits
def _resistor(d, x, y, vertical=False, col=ORANGE, lab=None):
    if vertical:
        pts = [(x, y - 40), (x, y - 28)] + [(x + (14 if k % 2 == 0 else -14), y - 24 + k * 8) for k in range(7)] + [(x, y + 28), (x, y + 40)]
    else:
        pts = [(x - 40, y), (x - 28, y)] + [(x - 24 + k * 8, y + (14 if k % 2 == 0 else -14)) for k in range(7)] + [(x + 28, y), (x + 40, y)]
    d.poly(pts, stroke=col, sw=4, closed=False)
    if lab:
        if vertical:
            d.text(x + 26, y + 8, lab, 22, col, 800)
        else:
            d.text(x, y - 24, lab, 22, col, 800, "middle")


def _battery(d, x, y, vertical=False):
    if vertical:
        d.line(x - 26, y - 6, x + 26, y - 6, WHITE, 4); d.line(x - 14, y + 6, x + 14, y + 6, WHITE, 7)
        d.text(x + 34, y - 4, "+", 22, WHITE, 800); d.text(x + 34, y + 20, "−", 22, WHITE, 800)
    else:
        d.line(x - 6, y - 26, x - 6, y + 26, WHITE, 4); d.line(x + 6, y - 14, x + 6, y + 14, WHITE, 7)
        d.text(x - 20, y - 30, "+", 22, WHITE, 800, "middle"); d.text(x + 20, y - 30, "−", 22, WHITE, 800, "middle")


@diagram(id="phy-series-parallel", title_hi="श्रेणीक्रम और समांतरक्रम परिपथ", title_en="Series and parallel circuits",
         caption_hi="श्रेणी में R = R₁+R₂+R₃ और धारा समान; समांतर में 1/R = 1/R₁+1/R₂+1/R₃ और विभवांतर समान।",
         caption_en="Series: R = R₁+R₂+R₃ with the same current; parallel: 1/R = Σ1/R with the same voltage.",
         topics=["physics-3-1"], topics_daroga=["physics-1-1"],
         keywords_hi=["श्रेणीक्रम", "श्रेणी क्रम", "समांतरक्रम", "समानांतर क्रम", "समांतर क्रम", "प्रतिरोध", "तुल्य प्रतिरोध", "परिपथ", "धारा", "विभवांतर", "ओम"],
         subjects=["physics"])
def circuits():
    d = D(1180)
    d.header("श्रेणीक्रम बनाम समांतरक्रम", "प्रतिरोधों (Resistors) को जोड़ने के दो तरीके")
    # series
    d.rect(40, 165, 490, 560, fill=CARD, r=16)
    d.text(285, 210, "श्रेणीक्रम (Series)", 28, LIME, 800, "middle")
    y1, y2 = 300, 560
    d.path(f"M 100 {y1} L 470 {y1} L 470 {y2} L 100 {y2} Z", stroke=LINE, sw=3)
    d.rect(150, y1 - 20, 290, 40, fill=CARD, r=0)
    for k, x in enumerate([180, 285, 390]):
        _resistor(d, x, y1, lab=f"R_{{{k+1}}}")
    d.rect(250, y2 - 30, 70, 60, fill=CARD, r=0)
    _battery(d, 285, y2)
    d.arrow(470, 400, 470, 460, LIME, 3)
    d.text(482, 440, "I", 26, LIME, 800)
    d.text(285, 640, "R = R_{1} + R_{2} + R_{3}", 30, WHITE, 800, "middle")
    d.text(285, 685, "सबमें धारा समान; विभवांतर बँटता है", 21, GREY, 400, "middle")
    # parallel
    d.rect(550, 165, 490, 560, fill=CARD, r=16)
    d.text(795, 210, "समांतरक्रम (Parallel)", 28, LIME, 800, "middle")
    xl, xr = 660, 930
    ys = [270, 360, 450]
    d.line(xl, ys[0], xl, 560, LINE, 3); d.line(xr, ys[0], xr, 560, LINE, 3)
    for k, y in enumerate(ys):
        d.line(xl, y, xr, y, LINE, 3)
        d.rect(745, y - 20, 100, 40, fill=CARD, r=0)
        _resistor(d, 795, y, lab=f"R_{{{k+1}}}")
        d.circle(xl, y, 5, fill=WHITE, stroke="none"); d.circle(xr, y, 5, fill=WHITE, stroke="none")
    d.line(xl, 560, xr, 560, LINE, 3)
    d.rect(760, 530, 70, 60, fill=CARD, r=0)
    _battery(d, 795, 560)
    d.text(795, 640, "1/R = 1/R_{1} + 1/R_{2} + 1/R_{3}", 28, WHITE, 800, "middle")
    d.text(795, 685, "सब पर विभवांतर समान; धारा बँटती है", 21, GREY, 400, "middle")
    rows = [["", "श्रेणीक्रम", "समांतरक्रम"],
            ["तुल्य प्रतिरोध", "सबसे बड़े प्रतिरोध से भी अधिक", "सबसे छोटे प्रतिरोध से भी कम"],
            ["एक बल्ब फ्यूज़ हो जाए", "पूरा परिपथ बंद", "बाकी जलते रहते हैं"],
            ["उपयोग", "फ्यूज़, सजावटी झालर", "घरेलू वायरिंग"]]
    y = d.table(40, 750, [260, 370, 370], rows, size=22, pad=10, colors=[LIME, WHITE, WHITE], weights=[700, 400, 400])
    d.text(40, y + 40, "उदाहरण: 6 Ω और 3 Ω — श्रेणी में 9 Ω, समांतर में 2 Ω (6×3 / (6+3))", 22, GREY)
    d.h = y + 100
    d.footer()
    return d


# ---------------------------------------------------------------- electricity quantities
@diagram(id="phy-electricity-units", title_hi="विद्युत: ओम का नियम, शक्ति और मात्रक", title_en="Electricity: Ohm's law, power and units",
         caption_hi="V = IR; शक्ति P = VI; 1 यूनिट = 1 kWh = 3.6 × 10⁶ J; अमीटर श्रेणी में, वोल्टमीटर समांतर में।",
         caption_en="V = IR; P = VI; 1 unit = 1 kWh = 3.6 × 10⁶ J; ammeter in series, voltmeter in parallel.",
         topics=["physics-3-1", "physics-3-2", "physics-3-4"], topics_daroga=["physics-1-1"],
         keywords_hi=["ओम का नियम", "प्रतिरोध", "विभवांतर", "वोल्ट", "एम्पियर", "ओम", "वाट", "किलोवाट घंटा", "यूनिट", "अमीटर", "वोल्टमीटर", "फ्यूज", "फ्यूज़", "विद्युत धारा", "कूलॉम"],
         subjects=["physics"])
def elec_units():
    d = D(1200)
    d.header("ओम का नियम और विद्युत मात्रक", "ताप स्थिर रहे तो V ∝ I")
    # triangle
    cx, cy = 270, 400
    d.poly([(cx, cy - 190), (cx - 200, cy + 150), (cx + 200, cy + 150)], fill=CARD2, stroke=LIME, sw=4)
    d.line(cx - 100, cy - 20, cx + 100, cy - 20, LIME, 4)
    d.line(cx, cy - 20, cx, cy + 150, LIME, 4)
    d.text(cx, cy - 55, "V", 64, WHITE, 800, "middle")
    d.text(cx - 75, cy + 100, "I", 64, WHITE, 800, "middle")
    d.text(cx + 75, cy + 100, "R", 64, WHITE, 800, "middle")
    d.text(cx, cy + 200, "V = I × R · I = V / R · R = V / I", 24, LIME, 700, "middle")
    rows = [["राशि", "मात्रक", "मापक यंत्र"],
            ["धारा (I)", "एम्पियर (A)", "अमीटर — श्रेणी में"],
            ["विभवांतर (V)", "वोल्ट (V)", "वोल्टमीटर — समांतर में"],
            ["प्रतिरोध (R)", "ओम (Ω)", "—"],
            ["आवेश (Q)", "कूलॉम (C)", "Q = I × t"],
            ["शक्ति (P)", "वाट (W)", "P = VI = I²R = V²/R"],
            ["विद्युत ऊर्जा", "किलोवाट-घंटा (kWh)", "1 kWh = 3.6 × 10⁶ J"]]
    d.table(500, 200, [170, 170, 200], rows, size=21, pad=9, colors=[LIME, WHITE, GREY], weights=[700, 600, 400])
    d.h = 1100
    d.rect(40, 690, 1000, 350, fill=CARD, r=16)
    d.text(64, 735, "याद रखें", 26, LIME, 800)
    d.mtext(64, 780, "• 1 यूनिट बिजली = 1 kWh (1000 W का उपकरण 1 घंटा)।\n"
                     "• फ्यूज़ तार: कम गलनांक (टिन + सीसा), परिपथ में श्रेणी में; अधिक धारा पर पिघलकर परिपथ तोड़ देता है।\n"
                     "• बल्ब का तंतु: टंगस्टन (उच्च गलनांक); हीटर का तार: नाइक्रोम।\n"
                     "• प्रतिरोध ∝ लंबाई; प्रतिरोध ∝ 1/अनुप्रस्थ काट का क्षेत्रफल।\n"
                     "• भारत में घरेलू AC: लगभग 220–230 V, आवृत्ति 50 Hz।\n"
                     "• अर्थ (भूसंपर्क) तार: हरा; विद्युन्मय (Live): लाल/भूरा; उदासीन: काला/नीला।", 23, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- magnet field lines
@diagram(id="phy-magnetic-field-lines", title_hi="छड़ चुंबक की चुंबकीय क्षेत्र रेखाएँ", title_en="Magnetic field lines of a bar magnet",
         caption_hi="क्षेत्र रेखाएँ बाहर N से S की ओर, आपस में कभी नहीं काटतीं; ध्रुवों पर घनी = क्षेत्र प्रबल।",
         caption_en="Field lines run N to S outside, never cross, and crowd near the poles where the field is strongest.",
         topics=["physics-3-3"], topics_daroga=["physics-1-13"],
         keywords_hi=["चुंबक", "चुंबकीय क्षेत्र", "क्षेत्र रेखाएँ", "उत्तरी ध्रुव", "दक्षिणी ध्रुव", "दिक्सूचक", "कम्पास", "चुंबकत्व", "प्रतिकर्षण", "आकर्षण", "विद्युत चुंबक"],
         subjects=["physics"])
def magnet():
    d = D(1120)
    d.header("छड़ चुंबक का चुंबकीय क्षेत्र", "क्षेत्र रेखाएँ: बाहर N → S, चुंबक के अंदर S → N")
    cx, cy = 540, 480
    N = (cx - 150, cy)
    S = (cx + 150, cy)

    def field(x, y):
        bx = by = 0
        for (px, py), q in ((N, 1), (S, -1)):
            dx, dy = x - px, y - py
            r3 = (dx * dx + dy * dy) ** 1.5 + 1e-6
            bx += q * dx / r3
            by += q * dy / r3
        return bx, by

    d.defs.append('<clipPath id="fieldclip"><rect x="0" y="150" width="1080" height="680"/></clipPath>')
    d.add('<g clip-path="url(#fieldclip)">')
    for k in range(1, 16):
        a = math.pi * k / 16
        for sgn in (1, -1):
            x, y = N[0] + 22 * math.cos(math.pi - a), N[1] + sgn * 22 * math.sin(a)
            pts = [(x, y)]
            for _ in range(20000):
                bx, by = field(x, y)
                m = math.hypot(bx, by)
                stp = 2.5 if (60 < x < 1020 and 160 < y < 820) else 12
                x += stp * bx / m
                y += stp * by / m
                pts.append((x, y))
                if math.hypot(x - S[0], y - S[1]) < 20 or abs(x - cx) > 4000 or abs(y - cy) > 4000:
                    break
            if len(pts) > 5:
                d.poly(pts, stroke="#7FA7D9", sw=2.5, closed=False, opacity=0.95)
                vis = [i for i, (px, py) in enumerate(pts) if 160 < py < 810 and 30 < px < 1050]
                # arrowhead at the visible point farthest from both poles
                if vis:
                    j = max(vis, key=lambda i: min(math.hypot(pts[i][0] - N[0], pts[i][1] - N[1]), math.hypot(pts[i][0] - S[0], pts[i][1] - S[1])))
                    if 0 < j < len(pts) - 1:
                        d.mid_arrow(pts[j - 1][0], pts[j - 1][1], pts[j + 1][0], pts[j + 1][1], LIME, 2, 0.5, 11)
    d.add('</g>')
    d.rect(cx - 190, cy - 45, 190, 90, fill="#C0392B", stroke=WHITE, sw=3, r=6)
    d.rect(cx, cy - 45, 190, 90, fill="#2E6BD8", stroke=WHITE, sw=3, r=6)
    d.text(cx - 95, cy + 18, "N", 50, WHITE, 800, "middle")
    d.text(cx + 95, cy + 18, "S", 50, WHITE, 800, "middle")
    d.rect(40, 850, 1000, 230, fill=CARD, r=16)
    d.mtext(64, 895, "• क्षेत्र रेखाएँ बंद वक्र हैं, कभी एक-दूसरे को नहीं काटतीं।\n"
                     "• जहाँ रेखाएँ घनी (ध्रुवों पर), वहाँ क्षेत्र प्रबल।\n"
                     "• समान ध्रुव प्रतिकर्षित, असमान आकर्षित करते हैं; प्रतिकर्षण चुंबकत्व की पक्की पहचान।\n"
                     "• दिक्सूचक की सुई का N भौगोलिक उत्तर की ओर — पृथ्वी का चुंबकीय दक्षिणी ध्रुव भौगोलिक उत्तर के पास है।\n"
                     "• चुंबकीय क्षेत्र का SI मात्रक: टेस्ला (T)।", 22, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- levers
@diagram(id="phy-levers", title_hi="उत्तोलक (लीवर) के तीन वर्ग और उदाहरण", title_en="Three classes of levers with examples",
         caption_hi="प्रथम: आलंब बीच में (कैंची); द्वितीय: भार बीच में (सरौता); तृतीय: प्रयास बीच में (चिमटा)।",
         caption_en="Class 1: fulcrum in the middle (scissors); class 2: load in the middle (nutcracker); class 3: effort in the middle (tongs).",
         topics=["physics-1-4"], topics_daroga=["physics-1-42", "physics-1-6"],
         keywords_hi=["उत्तोलक", "लीवर", "आलंब", "आयास", "प्रयास", "भार", "कैंची", "सरौता", "चिमटा", "यांत्रिक लाभ", "सरल मशीन", "प्रथम श्रेणी", "द्वितीय श्रेणी", "तृतीय श्रेणी"],
         subjects=["physics"])
def levers():
    d = D(1240)
    d.header("उत्तोलक (Lever) के तीन वर्ग", "आलंब (F) · भार (L) · आयास/प्रयास (E) — जो बीच में, उसी से वर्ग पहचानें")
    classes = [("प्रथम वर्ग", "आलंब बीच में", ("L", "F", "E"), "कैंची, सी-सॉ, प्लास, संडासी, शीश-झूला, हैंडपंप का हत्था", "MA 1 से कम, बराबर या अधिक"),
               ("द्वितीय वर्ग", "भार बीच में", ("F", "L", "E"), "सरौता (नटक्रैकर), एक-पहिया ठेला, बोतल खोलने वाला ओपनर, नींबू निचोड़क", "MA सदैव 1 से अधिक"),
               ("तृतीय वर्ग", "आयास बीच में", ("F", "E", "L"), "चिमटा, फ़ॉरसेप्स, मछली पकड़ने की छड़, मनुष्य का अग्रबाहु (हाथ)", "MA सदैव 1 से कम")]
    for i, (nm, rule, order, ex, ma) in enumerate(classes):
        y = 170 + i * 320
        d.rect(40, y, 1000, 300, fill=CARD, r=16)
        d.text(64, y + 46, nm, 30, LIME, 800)
        d.text(230, y + 46, "— " + rule, 26, WHITE, 700)
        bx0, bx1, by = 90, 560, y + 195
        d.rect(bx0, by - 9, bx1 - bx0, 18, fill="#C8A36A", r=6)
        xs = [bx0 + 30, (bx0 + bx1) / 2, bx1 - 30]
        for x, role in zip(xs, order):
            if role == "F":
                d.poly([(x, by + 9), (x - 34, by + 70), (x + 34, by + 70)], fill=CYAN, stroke=CYAN, sw=2)
                d.text(x, by + 96, "आलंब", 22, CYAN, 700, "middle")
            elif role == "L":
                d.rect(x - 34, by - 69, 68, 60, fill=ORANGE, r=8)
                d.text(x, by - 31, "भार", 22, BG, 800, "middle")
            else:
                d.arrow(x, by - 95, x, by - 14, LIME, 6)
                d.text(x, by - 104, "आयास", 22, LIME, 700, "middle")
        d.mtext(610, y + 110, "उदाहरण: " + ex, 23, WHITE, maxw=400)
        d.text(610, y + 270, ma, 21, GREY, 600)
    d.rect(40, 1135, 1000, 70, fill=CARD2, r=14)
    d.text(64, 1180, "यांत्रिक लाभ (MA) = भार / आयास = आयास भुजा / भार भुजा", 24, WHITE, 700)
    d.footer()
    return d


# ---------------------------------------------------------------- Newton's laws
@diagram(id="phy-newton-laws", title_hi="न्यूटन के गति के तीन नियम — उदाहरण सहित", title_en="Newton's three laws of motion with examples",
         caption_hi="पहला नियम जड़त्व, दूसरा F = ma (संवेग परिवर्तन की दर), तीसरा क्रिया-प्रतिक्रिया।",
         caption_en="First law: inertia; second: F = ma (rate of change of momentum); third: action–reaction.",
         topics=["physics-1-2"], topics_daroga=["physics-1-10", "physics-1-23", "physics-1-33", "physics-1-5"],
         keywords_hi=["न्यूटन", "जड़त्व", "गति का नियम", "गति के नियम", "क्रिया", "प्रतिक्रिया", "संवेग", "बल", "त्वरण", "F = ma", "रॉकेट"],
         subjects=["physics"])
def newton():
    d = D(1230)
    d.header("न्यूटन के गति के नियम", "बल (Force) का SI मात्रक: न्यूटन (N) = kg·m/s²")
    laws = [("पहला नियम — जड़त्व का नियम", "कोई वस्तु अपनी विराम या एकसमान गति की अवस्था तब तक नहीं बदलती, जब तक उस पर बाहरी असंतुलित बल न लगे।",
             "बस अचानक रुके तो यात्री आगे झुकते हैं · कंबल झाड़ने पर धूल गिरती है", CYAN),
            ("दूसरा नियम — F = m × a", "संवेग परिवर्तन की दर लगाए गए बल के बराबर होती है। संवेग p = m × v",
             "क्रिकेट खिलाड़ी गेंद पकड़ते समय हाथ पीछे खींचता है (समय बढ़ता, बल घटता)", ORANGE),
            ("तीसरा नियम — क्रिया-प्रतिक्रिया", "हर क्रिया के बराबर और विपरीत प्रतिक्रिया होती है (दो अलग वस्तुओं पर)।",
             "रॉकेट का उड़ना · बंदूक चलाने पर पीछे धक्का · तैरना · नाव से कूदने पर नाव पीछे", PINK)]
    for i, (t, stmt, ex, col) in enumerate(laws):
        y = 170 + i * 330
        d.rect(40, y, 1000, 310, fill=CARD, r=16)
        d.rect(40, y, 10, 310, fill=col, r=4)
        ix, iy = 170, y + 170
        if i == 0:
            d.rect(ix - 100, iy - 20, 200, 70, fill="#3A4660", r=14)
            d.circle(ix - 60, iy + 55, 18, fill=DIM); d.circle(ix + 60, iy + 55, 18, fill=DIM)
            d.circle(ix + 20, iy - 75, 16, fill=WHITE)
            d.line(ix + 20, iy - 60, ix + 45, iy - 20, WHITE, 6)
            d.arrow(ix + 45, iy - 90, ix + 95, iy - 90, col, 4)
            d.text(ix, iy + 105, "ब्रेक → यात्री आगे", 19, GREY, 600, "middle")
        elif i == 1:
            d.rect(ix - 60, iy - 40, 90, 80, fill="#3A4660", r=10)
            d.text(ix - 15, iy + 10, "m", 30, WHITE, 800, "middle")
            d.arrow(ix + 40, iy, ix + 120, iy, col, 6)
            d.text(ix + 80, iy - 16, "F", 26, col, 800, "middle")
            d.arrow(ix - 70, iy + 70, ix + 20, iy + 70, LIME, 3)
            d.text(ix - 25, iy + 100, "a", 24, LIME, 800, "middle")
        else:
            d.path(f"M {ix} {iy-100} L {ix+30} {iy-50} L {ix+30} {iy+40} L {ix-30} {iy+40} L {ix-30} {iy-50} Z", fill="#3A4660", stroke=WHITE, sw=2)
            d.arrow(ix, iy + 50, ix, iy + 115, col, 6)
            d.arrow(ix + 60, iy + 20, ix + 60, iy - 70, LIME, 5)
            d.text(ix + 72, iy - 30, "प्रतिक्रिया", 19, LIME, 700)
            d.text(ix + 12, iy + 112, "गैस (क्रिया)", 19, col, 700)
        d.text(330, y + 50, t, 28, col, 800)
        e = d.mtext(330, y + 95, stmt, 23, WHITE, maxw=680)
        d.mtext(330, e + 38, "उदाहरण: " + ex, 21, GREY, maxw=680)
    d.footer()
    return d


# ---------------------------------------------------------------- SI units
@diagram(id="phy-si-units", title_hi="SI मूल मात्रक और प्रमुख व्युत्पन्न मात्रक", title_en="SI base units and key derived units",
         caption_hi="7 मूल मात्रक: मीटर, किलोग्राम, सेकंड, एम्पियर, केल्विन, मोल, कैंडेला।",
         caption_en="Seven base units: metre, kilogram, second, ampere, kelvin, mole, candela.",
         topics=["physics-1-1"], topics_daroga=["physics-1-3", "physics-1-20", "physics-1-43"],
         keywords_hi=["मात्रक", "SI", "मूल मात्रक", "व्युत्पन्न", "मीटर", "किलोग्राम", "केल्विन", "कैंडेला", "मोल", "न्यूटन", "जूल", "पास्कल", "वाट", "हर्ट्ज", "प्रकाश वर्ष", "पारसेक", "अश्वशक्ति"],
         subjects=["physics"])
def si_units():
    d = D(1240)
    d.header("SI मात्रक (International System)", "7 मूल (Base) मात्रक — बाकी सब इन्हीं से बनते हैं")
    base = [("लंबाई", "मीटर", "m"), ("द्रव्यमान", "किलोग्राम", "kg"), ("समय", "सेकंड", "s"), ("विद्युत धारा", "एम्पियर", "A"),
            ("ताप", "केल्विन", "K"), ("पदार्थ की मात्रा", "मोल", "mol"), ("ज्योति तीव्रता", "कैंडेला", "cd")]
    for i, (q, u, sym) in enumerate(base):
        col = i % 4
        row = i // 4
        x = 40 + col * 252
        y = 170 + row * 170
        d.rect(x, y, 236, 150, fill=CARD, stroke=LIME, sw=2, r=14)
        d.text(x + 118, y + 66, sym, 46, LIME, 800, "middle")
        d.text(x + 118, y + 104, u, 24, WHITE, 700, "middle")
        d.text(x + 118, y + 134, q, 20, GREY, 400, "middle")
    d.rect(40 + 3 * 252, 340, 236, 150, fill=CARD2, r=14)
    d.mtext(40 + 3 * 252 + 118, 395, "पूरक: रेडियन (rad),\nस्टेरेडियन (sr)", 20, GREY, 600, "middle")
    rows = [["व्युत्पन्न राशि", "मात्रक", "मूल मात्रकों में"],
            ["बल", "न्यूटन (N)", "kg·m/s²"],
            ["कार्य / ऊर्जा", "जूल (J)", "N·m"],
            ["शक्ति", "वाट (W)", "J/s"],
            ["दाब", "पास्कल (Pa)", "N/m²"],
            ["आवृत्ति", "हर्ट्ज़ (Hz)", "1/s"],
            ["आवेश", "कूलॉम (C)", "A·s"],
            ["विभवांतर", "वोल्ट (V)", "J/C"]]
    y = d.table(40, 530, [380, 320, 300], rows, size=23, pad=9, colors=[WHITE, LIME, GREY], weights=[600, 700, 400])
    d.rect(40, y + 25, 1000, 190, fill=CARD, r=14)
    d.text(64, y + 68, "बड़ी दूरियाँ और अन्य", 25, LIME, 800)
    d.mtext(64, y + 108, "• प्रकाश वर्ष: दूरी का मात्रक (प्रकाश द्वारा 1 वर्ष में तय दूरी ≈ 9.46 × 10¹⁵ m)\n"
                         "• पारसेक ≈ 3.26 प्रकाश वर्ष · खगोलीय इकाई (AU) ≈ पृथ्वी-सूर्य की औसत दूरी\n"
                         "• 1 अश्वशक्ति (HP) ≈ 746 W · 1 नॉटिकल मील = 1852 m", 22, WHITE, maxw=960)
    d.h = y + 270
    d.footer()
    return d


# ---------------------------------------------------------------- waves & sound
@diagram(id="phy-waves-sound", title_hi="तरंगें और ध्वनि: अनुप्रस्थ, अनुदैर्ध्य और आवृत्ति-परास", title_en="Waves and sound: transverse, longitudinal and frequency ranges",
         caption_hi="ध्वनि अनुदैर्ध्य तरंग है, निर्वात में नहीं चलती; श्रव्य परास 20 Hz–20 kHz।",
         caption_en="Sound is a longitudinal wave that cannot travel in vacuum; audible range is 20 Hz–20 kHz.",
         topics=["physics-4-3", "physics-4-4"], topics_daroga=["physics-1-9", "physics-1-24", "physics-1-35"],
         keywords_hi=["तरंग", "ध्वनि", "अनुप्रस्थ", "अनुदैर्ध्य", "तरंगदैर्ध्य", "आयाम", "आवृत्ति", "शृंग", "गर्त", "संपीडन", "विरलन", "पराश्रव्य", "अवश्रव्य", "श्रव्य", "हर्ट्ज", "डेसीबल", "प्रतिध्वनि", "सोनार"],
         subjects=["physics"])
def waves():
    d = D(1300)
    d.header("तरंगें और ध्वनि", "तरंग = ऊर्जा का स्थानांतरण, माध्यम के कण अपनी जगह कंपन करते हैं")
    # transverse
    d.text(40, 200, "अनुप्रस्थ तरंग (Transverse)", 27, CYAN, 800)
    d.text(470, 200, "कण-कंपन ⟂ तरंग की दिशा · उदा. प्रकाश, जल-सतह की तरंग", 20, GREY)
    y0, A, lam = 400, 80, 360
    pts = [(80 + x, y0 - A * math.sin(2 * math.pi * x / lam)) for x in range(0, 900, 4)]
    d.line(70, y0, 1000, y0, DIM, 2, dash="6 6")
    d.poly(pts, stroke=CYAN, sw=4, closed=False)
    cx = 80 + lam / 4
    d.text(cx, y0 - A - 14, "शृंग (Crest)", 21, WHITE, 700, "middle")
    d.text(80 + 3 * lam / 4, y0 + A + 34, "गर्त (Trough)", 21, WHITE, 700, "middle")
    d.arrow(cx, y0 - A - 50 + 40, cx + lam, y0 - A - 50 + 40, LIME, 3, both=True) if False else None
    d.arrow(cx, y0 - A - 44, cx + lam, y0 - A - 44, LIME, 3, both=True)
    d.text(cx + lam / 2, y0 - A - 54, "तरंगदैर्ध्य λ", 21, LIME, 700, "middle")
    d.arrow(cx + lam + 40, y0, cx + lam + 40, y0 - A, ORANGE, 3, both=True)
    d.text(cx + lam + 52, y0 - A / 2 + 8, "आयाम (A)", 21, ORANGE, 700)
    # longitudinal
    d.text(40, 580, "अनुदैर्ध्य तरंग (Longitudinal)", 27, PINK, 800)
    d.text(470, 580, "कण-कंपन ∥ तरंग की दिशा · उदा. ध्वनि, स्प्रिंग", 20, GREY)
    xs = []
    x = 80
    while x < 1000:
        xs.append(x)
        x += 8 + 14 * (1 + math.sin(2 * math.pi * (x - 80) / 240)) / 2 * 1.6
    for x in xs:
        d.line(x, 610, x, 700, PINK, 3)
    d.text(80 + 240 * 0.75 + 10, 732, "संपीडन", 20, WHITE, 700, "middle")
    d.text(80 + 240 * 0.25 + 10, 732, "विरलन", 20, WHITE, 700, "middle")
    # frequency ranges bar
    y = 800
    d.text(40, y, "आवृत्ति के आधार पर ध्वनि", 27, LIME, 800)
    segs = [("अवश्रव्य (Infrasonic)", "< 20 Hz", "हाथी, भूकंप, व्हेल", BLUE, 250),
            ("श्रव्य (Audible)", "20 Hz – 20,000 Hz", "मनुष्य सुन सकता है", LIME, 400),
            ("पराश्रव्य (Ultrasonic)", "> 20,000 Hz", "चमगादड़, डॉल्फ़िन, सोनार, अल्ट्रासाउंड", ORANGE, 350)]
    x = 40
    for nm, rng, ex, col, w in segs:
        d.rect(x, y + 25, w - 8, 60, fill=col, r=10)
        d.text(x + (w - 8) / 2, y + 64, rng, 22, BG, 800, "middle")
        d.text(x + 4, y + 120, nm, 21, col, 700)
        d.mtext(x + 4, y + 150, ex, 19, GREY, maxw=w - 20)
        x += w
    d.h = 1260
    d.rect(40, 1010, 1000, 200, fill=CARD, r=16)
    d.mtext(64, 1052, "• ध्वनि को माध्यम चाहिए — निर्वात में नहीं चलती।\n"
                      "• चाल: ठोस > द्रव > गैस; वायु में लगभग 330–345 m/s (ताप बढ़ने पर बढ़ती)।\n"
                      "• v = f × λ (चाल = आवृत्ति × तरंगदैर्ध्य)\n"
                      "• तारत्व (Pitch) आवृत्ति पर, प्रबलता (Loudness) आयाम पर निर्भर; प्रबलता का मात्रक डेसीबल (dB)।\n"
                      "• प्रतिध्वनि सुनने के लिए न्यूनतम दूरी ≈ 17 m (ध्वनि-संवेदन 0.1 s तक)।", 22, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- EM spectrum
@diagram(id="phy-em-spectrum", title_hi="विद्युत-चुंबकीय स्पेक्ट्रम: रेडियो से गामा तक", title_en="Electromagnetic spectrum: radio to gamma",
         caption_hi="रेडियो → सूक्ष्म → अवरक्त → दृश्य → पराबैंगनी → X → गामा: तरंगदैर्ध्य घटता, आवृत्ति-ऊर्जा बढ़ती।",
         caption_en="Radio → microwave → IR → visible → UV → X-ray → gamma: wavelength falls, frequency and energy rise.",
         topics=["physics-5-4", "physics-2-3"], topics_daroga=["physics-1-32", "physics-1-2"],
         keywords_hi=["विद्युत चुंबकीय", "विद्युत-चुंबकीय", "स्पेक्ट्रम", "पराबैंगनी", "अवरक्त", "इन्फ्रारेड", "एक्स किरण", "X-किरण", "गामा", "माइक्रोवेव", "सूक्ष्म तरंग", "रेडियो तरंग", "दृश्य प्रकाश"],
         subjects=["physics"])
def em_spectrum():
    d = D(1180)
    d.header("विद्युत-चुंबकीय स्पेक्ट्रम", "सभी निर्वात में प्रकाश की चाल (3 × 10⁸ m/s) से चलती हैं; किसी को माध्यम नहीं चाहिए")
    bands = [("रेडियो", "Radio", "#7A8BA8", "रेडियो, टीवी प्रसारण"),
             ("सूक्ष्म तरंग", "Microwave", "#5B9BFF", "माइक्रोवेव ओवन, रडार, मोबाइल"),
             ("अवरक्त", "Infrared", "#FF6B6B", "TV रिमोट, ऊष्मा, रात्रि-दृष्टि"),
             ("दृश्य", "Visible", None, "आँखें देख पाती हैं (≈400–700 nm)"),
             ("पराबैंगनी", "Ultraviolet", "#A78BFA", "जीवाणु नाश; ओज़ोन सोखती है"),
             ("X-किरणें", "X-rays", "#4FD1C5", "हड्डी का चित्र (रोंटजन)"),
             ("गामा", "Gamma", "#C9F24D", "कैंसर उपचार; नाभिक से उत्पन्न")]
    x0, w = 40, 1000 / 7
    y = 200
    # wave with decreasing wavelength
    pts = []
    xx = 0.0
    phase = 0.0
    while xx <= 1000:
        lam = 260 * math.exp(-xx / 230) + 10
        phase += 2 * math.pi * 3 / lam
        pts.append((x0 + xx, y + 70 - 45 * math.sin(phase)))
        xx += 3
    d.poly(pts, stroke=WHITE, sw=3, closed=False)
    for i, (hn, en, col, use) in enumerate(bands):
        x = x0 + i * w
        if col:
            d.rect(x + 3, y + 150, w - 6, 90, fill=col, r=10)
        else:
            for k, c in enumerate(["#FF4D4D", "#FF9A3C", "#FFE14D", "#5CDB6A", "#3D8BFF", "#5B4BFF", "#B266FF"]):
                d.rect(x + 3 + k * (w - 6) / 7, y + 150, (w - 6) / 7 + 0.5, 90, fill=c, r=0)
        d.text(x + w / 2, y + 205, hn if col else "", 22, BG, 800, "middle")
        d.text(x + w / 2, y + 275, hn if not col else en, 20, WHITE if not col else GREY, 700 if not col else 400, "middle")
        d.mtext(x + w / 2, y + 315, use, 18, WHITE, 400, "middle", maxw=w - 10)
    d.arrow(60, 640, 1020, 640, ORANGE, 4)
    d.text(540, 625, "आवृत्ति और ऊर्जा बढ़ती →", 24, ORANGE, 800, "middle")
    d.arrow(1020, 700, 60, 700, CYAN, 4)
    d.text(540, 735, "← तरंगदैर्ध्य बढ़ता", 24, CYAN, 800, "middle")
    d.rect(40, 780, 1000, 210, fill=CARD, r=16)
    d.mtext(64, 825, "• दृश्य प्रकाश: बैंगनी (≈400 nm) से लाल (≈700 nm) तक।\n"
                     "• अवरक्त = ऊष्मा किरणें; ग्रीनहाउस प्रभाव में धरती से निकली अवरक्त किरणें फँसती हैं।\n"
                     "• पराबैंगनी किरणें त्वचा में विटामिन D बनाती हैं, अधिक मात्रा हानिकारक।\n"
                     "• X-किरणों की खोज: रोंटजन (1895)।\n"
                     "• ध्वनि विद्युत-चुंबकीय तरंग नहीं है (यांत्रिक तरंग है)।", 23, WHITE, maxw=960)
    d.h = 1050
    d.footer()
    return d


# ---------------------------------------------------------------- temperature scales
@diagram(id="phy-temperature-scales", title_hi="ताप के पैमाने: सेल्सियस, फ़ारेनहाइट, केल्विन", title_en="Temperature scales: Celsius, Fahrenheit, Kelvin",
         caption_hi="C/5 = (F − 32)/9 = (K − 273)/5; −40° पर सेल्सियस और फ़ारेनहाइट बराबर।",
         caption_en="C/5 = (F − 32)/9 = (K − 273)/5; Celsius and Fahrenheit are equal at −40°.",
         topics=["physics-4-2"], topics_daroga=["physics-1-8"],
         keywords_hi=["सेल्सियस", "फ़ारेनहाइट", "फारेनहाइट", "केल्विन", "ताप", "तापमान", "पैमाना", "परम शून्य", "−40", "-40", "शरीर का ताप", "क्वथनांक", "हिमांक"],
         subjects=["physics"])
def temp_scales():
    d = D(1180)
    d.header("ताप के पैमाने", "एक ही ताप को तीन तरह से लिखना")
    marks = [("जल का क्वथनांक", 100, 212, 373.15, RED),
             ("शरीर का सामान्य ताप", 37, 98.6, 310.15, ORANGE),
             ("जल का हिमांक", 0, 32, 273.15, CYAN),
             ("C और F बराबर", -40, -40, 233.15, VIOLET),
             ("परम शून्य", -273.15, -459.67, 0, GREY)]
    ytop, ybot = 220, 820

    def ypos(c):  # piecewise to keep labels readable
        order = [100, 37, 0, -40, -273.15]
        ys = [ytop, ytop + 150, ytop + 300, ytop + 430, ybot]
        for (a, b), (ya, yb) in zip(zip(order, order[1:]), zip(ys, ys[1:])):
            if b <= c <= a:
                return ya + (a - c) / (a - b) * (yb - ya)
        return ybot
    cols = [("सेल्सियस (°C)", 380), ("फ़ारेनहाइट (°F)", 620), ("केल्विन (K)", 860)]
    for nm, x in cols:
        d.rect(x - 22, ytop - 30, 44, ybot - ytop + 60, fill=CARD2, stroke=LINE, sw=3, r=22)
        d.circle(x, ybot + 60, 40, fill=RED, stroke=LINE, sw=3)
        d.text(x, ytop - 50, nm, 24, LIME, 800, "middle")
    d.rect(380 - 10, ypos(37), 20, ybot + 40 - ypos(37), fill=RED, r=6)
    d.rect(620 - 10, ypos(37), 20, ybot + 40 - ypos(37), fill=RED, r=6)
    d.rect(860 - 10, ypos(37), 20, ybot + 40 - ypos(37), fill=RED, r=6)
    for nm, c, f, k, col in marks:
        y = ypos(c)
        d.line(150, y, 960, y, col, 2, dash="6 6")
        d.text(40, y - 8, nm, 21, col, 700)
        for val, x in ((c, 380), (f, 620), (k, 860)):
            t = (f"{val:g}" if not isinstance(val, str) else val)
            d.rect(x + 30, y - 22, 120, 36, fill=BG, r=8)
            d.text(x + 36, y + 4, t, 22, WHITE, 800)
    d.h = 1130
    d.rect(40, 940, 1000, 150, fill=CARD, r=16)
    d.text(540, 995, "C / 5  =  (F − 32) / 9  =  (K − 273) / 5", 32, LIME, 800, "middle")
    d.mtext(64, 1045, "• −40° पर °C और °F बराबर · केल्विन में कभी ऋणात्मक मान नहीं (परम शून्य = 0 K)\n"
                      "• ताप का SI मात्रक: केल्विन · थर्मामीटर में पारा प्रयोग होता है", 22, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- heat transfer
@diagram(id="phy-heat-transfer", title_hi="ऊष्मा का स्थानांतरण: चालन, संवहन, विकिरण", title_en="Heat transfer: conduction, convection, radiation",
         caption_hi="ठोस में चालन, द्रव-गैस में संवहन, विकिरण को माध्यम नहीं चाहिए (सूर्य की ऊष्मा)।",
         caption_en="Conduction in solids, convection in fluids, radiation needs no medium (heat from the Sun).",
         topics=["physics-4-1"], topics_daroga=["physics-1-8"],
         keywords_hi=["चालन", "संवहन", "विकिरण", "ऊष्मा", "थर्मस", "थर्मस फ्लास्क", "स्थल समीर", "समुद्र समीर", "सुचालक", "कुचालक", "ऊष्मा का संचरण"],
         subjects=["physics"])
def heat():
    d = D(1180)
    d.header("ऊष्मा के स्थानांतरण की तीन विधियाँ", "ऊष्मा हमेशा अधिक ताप से कम ताप की ओर बहती है")
    # pot on flame
    px, py = 330, 520
    d.path(f"M {px-150} {py-170} L {px+150} {py-170} L {px+130} {py+30} L {px-130} {py+30} Z", fill="#2E3A4F", stroke=LINE, sw=4)
    d.rect(px - 140, py - 150, 270, 170, fill="#1D3550", r=0, opacity=0.9)
    d.line(px + 150, py - 150, px + 330, py - 190, "#C8A36A", 12)
    # convection loops
    for s in (-1, 1):
        d.arrow_path(f"M {px+s*20} {py} C {px+s*20} {py-100} {px+s*90} {py-150} {px+s*100} {py-80} C {px+s*110} {py-30} {px+s*60} {py} {px+s*30} {py-10}", CYAN, 3)
    # flame
    for k in range(5):
        fx = px - 80 + k * 40
        d.path(f"M {fx-16} {py+110} Q {fx} {py+40} {fx} {py+50} Q {fx+20} {py+80} {fx+16} {py+110} Z", fill=ORANGE, stroke=YELLOW, sw=2)
    # conduction arrows along handle
    for k in range(3):
        x = px + 180 + k * 50
        d.arrow(x, py - 175 - k * 11, x + 35, py - 182 - k * 11, RED, 3)
    # radiation from flame sideways (wavy)
    for k in range(3):
        yy = py + 70 + k * 18 - 18
        d.path(f"M {px-170} {yy} q -15 -10 -30 0 q -15 10 -30 0 q -15 -10 -30 0", stroke=YELLOW, sw=3)
    d.callout(px + 260, py - 185, 610, 220, "चालन (Conduction)", "गर्म बर्तन से हत्था गर्म होना", RED, s1=24, s2=20)
    d.callout(px + 92, py - 110, 640, 470, "संवहन (Convection)", "गर्म पानी ऊपर, ठंडा नीचे — धाराएँ", CYAN, s1=24, s2=20)
    d.callout(px - 250, py + 70, 60, 720, "विकिरण (Radiation)", "आग के पास बैठने पर गर्मी", YELLOW, s1=24, s2=20)
    rows = [["विधि", "माध्यम", "उदाहरण"],
            ["चालन", "ठोस में (कण स्थान नहीं छोड़ते)", "धातु का चम्मच गर्म होना; धातु सुचालक, लकड़ी कुचालक"],
            ["संवहन", "द्रव और गैस (कण स्वयं चलते)", "समुद्र समीर-स्थल समीर, पवनें, पानी उबलना"],
            ["विकिरण", "माध्यम की आवश्यकता नहीं", "सूर्य से पृथ्वी तक ऊष्मा; सबसे तेज़ (प्रकाश की चाल)"]]
    y = d.table(40, 780, [170, 360, 470], rows, size=22, pad=10, colors=[LIME, WHITE, GREY], weights=[700, 400, 400])
    d.mtext(40, y + 40, "थर्मस फ्लास्क: निर्वात (चालन-संवहन रोकता) + चमकदार दीवार (विकिरण रोकती) · काली सतह अच्छी अवशोषक व उत्सर्जक", 21, GREY, maxw=1000)
    d.h = y + 120
    d.footer()
    return d


# ---------------------------------------------------------------- Archimedes
@diagram(id="phy-archimedes-floatation", title_hi="आर्किमिडीज़ का सिद्धांत और प्लवन", title_en="Archimedes' principle and floatation",
         caption_hi="उत्प्लावन बल = विस्थापित द्रव का भार; वस्तु का घनत्व द्रव से कम हो तो तैरती है।",
         caption_en="Buoyant force equals the weight of liquid displaced; an object less dense than the liquid floats.",
         topics=["physics-1-6"], topics_daroga=["physics-1-19", "physics-1-17", "physics-1-25"],
         keywords_hi=["आर्किमिडीज", "आर्किमिडीज़", "उत्प्लावन", "उत्प्लावकता", "प्लवन", "तैरना", "डूबना", "घनत्व", "विस्थापित", "आपेक्षिक घनत्व", "बर्फ", "जहाज"],
         subjects=["physics"])
def archimedes():
    d = D(1150)
    d.header("आर्किमिडीज़ का सिद्धांत", "द्रव में डूबी वस्तु पर ऊपर की ओर बल = वस्तु द्वारा हटाए गए द्रव का भार")
    for i, (title, sub, depth, col) in enumerate([("डूबती है", "घनत्व > द्रव", 1.0, RED), ("तैरती है (कुछ भाग डूबा)", "घनत्व < द्रव", 0.55, GREEN), ("बीच में लटकी", "घनत्व = द्रव", 1.0, CYAN)]):
        x = 40 + i * 340
        d.rect(x, 170, 320, 520, fill=CARD, r=16)
        wx0, wx1, wy = x + 40, x + 280, 330
        d.rect(wx0, wy, wx1 - wx0, 300, fill="#1D3550", r=0)
        d.path(f"M {wx0} 250 L {wx0} 630 L {wx1} 630 L {wx1} 250", stroke=LINE, sw=4)
        bw = 90
        if i == 0:
            by = 630 - bw - 4
        elif i == 1:
            by = wy - bw * (1 - depth)
        else:
            by = wy + 80
        bx = (wx0 + wx1) / 2 - bw / 2
        d.rect(bx, by, bw, bw, fill="#6B4A1F" if i != 1 else "#8A6A3A", stroke=ORANGE, sw=3, r=6)
        cxm = bx + bw / 2
        d.arrow(cxm - 18, by + bw / 2, cxm - 18, by + bw / 2 + (40 if i == 0 else 80), RED, 5)
        d.arrow(cxm + 18, by + bw / 2, cxm + 18, by + bw / 2 - (25 if i == 0 else 80), LIME, 5)
        d.text(x + 160, 215, title, 25, col, 800, "middle")
        d.text(x + 160, 660, sub, 22, WHITE, 700, "middle")
    d.rect(40, 710, 22, 22, fill=RED, r=4); d.text(72, 729, "भार (नीचे)", 22, WHITE)
    d.rect(260, 710, 22, 22, fill=LIME, r=4); d.text(292, 729, "उत्प्लावन बल (ऊपर)", 22, WHITE)
    d.h = 1060
    d.rect(40, 760, 1000, 250, fill=CARD2, r=16)
    d.mtext(64, 805, "• उत्प्लावन बल = विस्थापित द्रव का भार (आर्किमिडीज़)।\n"
                     "• प्लवन का नियम: तैरती वस्तु अपने भार के बराबर द्रव विस्थापित करती है।\n"
                     "• बर्फ (घनत्व ≈ 0.92 g/cm³) पानी पर तैरती है — लगभग 9/10 भाग डूबा रहता है।\n"
                     "• लोहे का जहाज तैरता है क्योंकि खोखली बनावट अधिक पानी हटाती है।\n"
                     "• समुद्री (खारे) पानी में तैरना आसान — घनत्व अधिक।\n"
                     "• दूध की शुद्धता: लैक्टोमीटर; द्रव का घनत्व: हाइड्रोमीटर।", 23, WHITE, maxw=960)
    d.footer()
    return d


# ---------------------------------------------------------------- radioactivity
@diagram(id="phy-radioactivity", title_hi="रेडियोधर्मिता: α, β, γ किरणें — भेदन क्षमता और आवेश", title_en="Radioactivity: alpha, beta, gamma — penetration and charge",
         caption_hi="α कागज़ से रुकती, β एल्युमिनियम से, γ मोटे सीसे से घटती; γ पर कोई आवेश नहीं।",
         caption_en="Alpha is stopped by paper, beta by aluminium, gamma is reduced by thick lead; gamma has no charge.",
         topics=["physics-5-3"], topics_daroga=["physics-1-7", "physics-1-26"],
         keywords_hi=["रेडियोधर्मिता", "रेडियोसक्रियता", "अल्फा", "बीटा", "गामा", "α", "β", "γ", "भेदन", "बेकरेल", "क्यूरी", "अर्धायु", "नाभिक", "विखंडन", "संलयन"],
         subjects=["physics"])
def radio():
    d = D(1180)
    d.header("रेडियोधर्मिता (Radioactivity)", "अस्थिर नाभिक से स्वतः विकिरण निकलना — खोज: हेनरी बेकरेल (1896)")
    sx, sy = 120, 330
    d.rect(sx - 60, sy - 60, 80, 120, fill="#3A4660", stroke=LINE, sw=3, r=10)
    d.text(sx - 20, sy + 95, "स्रोत", 22, WHITE, 700, "middle")
    barriers = [(380, "कागज़", "#EDE6D6", 10), (560, "एल्युमिनियम", "#9AA4B2", 26), (760, "सीसा (Lead)", "#5D6778", 60)]
    for x, nm, col, w in barriers:
        d.rect(x, 190, w, 290, fill=col, r=4)
        d.text(x + w / 2, 515, nm, 22, WHITE, 700, "middle")
    rays = [("α", RED, 380, sy - 70), ("β", ORANGE, 560, sy), ("γ", LIME, 1000, sy + 70)]
    for sym, col, stop, y in rays:
        d.line(sx + 20, sy, sx + 80, y, col, 4)
        d.line(sx + 80, y, stop - 4, y, col, 4)
        d.mid_arrow(sx + 80, y, stop - 4, y, col, 3, 0.5, 14)
        d.text(sx + 110, y - 12, sym, 30, col, 800)
    d.text(1010, sy + 105, "मोटा सीसा भी पूरा नहीं रोकता", 18, GREY, 600, "end")
    rows = [["", "अल्फा (α)", "बीटा (β)", "गामा (γ)"],
            ["प्रकृति", "हीलियम नाभिक (2p + 2n)", "तीव्र गति के इलेक्ट्रॉन", "विद्युत-चुंबकीय तरंग"],
            ["आवेश", "+2", "−1", "शून्य"],
            ["भेदन क्षमता", "सबसे कम", "मध्यम", "सबसे अधिक"],
            ["आयनन क्षमता", "सबसे अधिक", "मध्यम", "सबसे कम"],
            ["विद्युत क्षेत्र में", "ऋण प्लेट की ओर मुड़ती", "धन प्लेट की ओर (अधिक)", "नहीं मुड़ती"]]
    y = d.table(40, 560, [220, 270, 260, 250], rows, size=22, pad=10, colors=[LIME, RED, ORANGE, LIME], weights=[700, 400, 400, 400])
    d.mtext(40, y + 40, "• मैरी क्यूरी व पियरे क्यूरी: रेडियम, पोलोनियम · अर्धायु: आधे नाभिकों के विघटन का समय\n"
                        "• नाभिकीय विखंडन: परमाणु रिएक्टर, परमाणु बम · नाभिकीय संलयन: सूर्य की ऊर्जा, हाइड्रोजन बम", 21, GREY, maxw=1000)
    d.h = y + 140
    d.footer()
    return d


# ---------------------------------------------------------------- solar system
@diagram(id="phy-solar-system", title_hi="सौरमंडल: ग्रहों का क्रम और मुख्य तथ्य", title_en="Solar system: order of planets and key facts",
         caption_hi="बुध, शुक्र, पृथ्वी, मंगल, बृहस्पति, शनि, अरुण, वरुण — आकार पैमाने पर नहीं।",
         caption_en="Mercury, Venus, Earth, Mars, Jupiter, Saturn, Uranus, Neptune — sizes not to scale.",
         topics=["physics-5-1", "geography-3-2"], topics_daroga=["physics-1-4", "geo-phy-2", "geo-phy-5", "gs-1-2"],
         keywords_hi=["सौरमंडल", "सौर मंडल", "ग्रह", "बुध", "शुक्र", "मंगल", "बृहस्पति", "शनि", "अरुण", "वरुण", "यूरेनस", "नेप्च्यून", "प्लूटो", "लाल ग्रह", "सबसे बड़ा ग्रह", "क्षुद्रग्रह", "उपग्रह"],
         subjects=["physics", "geography"])
def solar():
    d = D(1250)
    d.header("सौरमंडल (Solar System)", "सूर्य से दूरी के क्रम में 8 ग्रह — आकार और दूरी पैमाने पर नहीं")
    d.circle(-260, 420, 330, fill="#FFB347", stroke=YELLOW, sw=4)
    d.text(30, 425, "सूर्य", 30, BG, 800, "middle")
    planets = [("बुध", "Mercury", 10, "#B5B5B5"), ("शुक्र", "Venus", 17, "#E8C27A"), ("पृथ्वी", "Earth", 18, "#4FA3FF"),
               ("मंगल", "Mars", 13, "#E05A3A"), ("बृहस्पति", "Jupiter", 52, "#D9A066"), ("शनि", "Saturn", 44, "#E6CF8B"),
               ("अरुण", "Uranus", 28, "#7FDBDB"), ("वरुण", "Neptune", 27, "#4C6FFF")]
    xs = [120, 195, 275, 350, 470, 640, 800, 940]
    for (hn, en, r, col), x in zip(planets, xs):
        d.circle(x, 420, r, fill=col, stroke="none")
        if en == "Saturn":
            d.ellipse(x, 420, r * 1.8, r * 0.45, stroke="#F2E2A8", sw=4, rot=-15)
        d.text(x, 420 + max(r, 20) + 38, hn, 22, WHITE, 800, "middle")
        d.text(x, 420 + max(r, 20) + 62, en, 17, GREY, 400, "middle")
    for k in range(40):
        x = 395 + (k * 37) % 30
        y = 330 + (k * 53) % 180
        d.circle(x + 5, y, 2, fill=GREY, stroke="none")
    d.text(400, 300, "क्षुद्रग्रह पट्टी", 18, GREY, 600, "middle")
    d.text(400, 560, "(मंगल-बृहस्पति के बीच)", 16, GREY, 400, "middle")
    d.line(395, 600, 395, 640, DIM, 2)
    d.text(235, 650, "← पार्थिव / आंतरिक ग्रह (चट्टानी)", 20, CYAN, 700, "middle")
    d.text(740, 650, "बाह्य / गैसीय ग्रह →", 20, ORANGE, 700, "middle")
    facts = [("सबसे बड़ा", "बृहस्पति"), ("सबसे छोटा, सूर्य के निकटतम", "बुध"), ("सबसे गर्म", "शुक्र"),
             ("सबसे चमकीला (भोर/सांझ का तारा)", "शुक्र"), ("लाल ग्रह", "मंगल"), ("नीला ग्रह", "पृथ्वी"),
             ("सबसे कम घनत्व (जल से कम)", "शनि"), ("सबसे अधिक घनत्व", "पृथ्वी"),
             ("पूर्व से पश्चिम घूर्णन (उल्टा)", "शुक्र, अरुण"), ("अधिक झुका अक्ष — 'लेटा ग्रह'", "अरुण"),
             ("सूर्य से सबसे दूर", "वरुण"), ("बौना ग्रह (2006 से)", "प्लूटो")]
    y = 700
    for i, (q, a) in enumerate(facts):
        col = i % 2
        row = i // 2
        x = 40 + col * 510
        yy = y + row * 74
        d.rect(x, yy, 490, 64, fill=CARD, r=12)
        d.text(x + 18, yy + 41, q, 21, GREY, 600)
        d.text(x + 472, yy + 41, a, 23, LIME, 800, "end")
    d.h = y + 6 * 74 + 60
    d.footer()
    return d
