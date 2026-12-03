# OPrep Constable आइकन: वही नींबू-हरा पृष्ठभूमि + गहरा "OP", उसके नीचे छोटा "BPC" (Bihar Police Constable)।
# उपयोग: python3 tools/make_icon_bpc.py <SpaceGrotesk-Variable.ttf> <res-folder> <playstore-512.png>
# res-folder = app/android/app/src/constable/res (सिर्फ़ constable flavor में लगता है)।
import os, sys
from PIL import Image, ImageDraw, ImageFont
FONT = sys.argv[1]; RES = sys.argv[2]; OUT = sys.argv[3]
LIME = (0xC9, 0xF2, 0x4D, 255); DARK = (0x0B, 0x0E, 0x14, 255)
OPW = 0.92  # box की चौड़ाई में OP का हिस्सा


def font(px, weight):
    f = ImageFont.truetype(FONT, max(1, int(px))); f.set_variation_by_axes([weight]); return f


def glyph(size_px, box_px, color):
    """box_px (adaptive-icon का safe area) के अंदर: ऊपर बड़ा "OP", नीचे छोटा "BPC" — 4x पर बनाकर छोटा।"""
    k = 4; S = size_px * k; B = box_px * k
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    # "OP": पूरी चौड़ाई (box का OPW), ऊँचाई का ~62% (v2: निदेशक — "OP full size बड़ा")
    fo = font(B * 0.70, 700); bo = d.textbbox((0, 0), "OP", font=fo)
    wo, ho = bo[2] - bo[0], bo[3] - bo[1]
    s = B * OPW / wo
    fo = font(B * 0.70 * s, 700); bo = d.textbbox((0, 0), "OP", font=fo); wo, ho = bo[2] - bo[0], bo[3] - bo[1]
    # "BPC": "OP" की पूरी चौड़ाई तक फैला (v2: "BPC को extend करो") — अक्षरों के बीच फ़ासला बढ़ाकर
    fb = font(ho * 0.30, 700)
    letters = "BPC"; lw = [d.textbbox((0, 0), c, font=fb) for c in letters]
    hb = max(b[3] for b in lw) - min(b[1] for b in lw); top_b = min(b[1] for b in lw)
    widths = [b[2] - b[0] for b in lw]; space = (wo - sum(widths)) / (len(letters) - 1)
    gap = ho * 0.13; total = ho + gap + hb; top = (S - total) / 2
    d.text(((S - wo) / 2 - bo[0], top - bo[1]), "OP", font=fo, fill=color)
    x = (S - wo) / 2; yb = top + ho + gap - top_b
    for c, b, w in zip(letters, lw, widths):
        d.text((x - b[0], yb), c, font=fb, fill=color); x += w + space
    return im.resize((size_px, size_px), Image.LANCZOS)


def rounded(size_px, radius_ratio, fill):
    k = 4; S = size_px * k
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(im).rounded_rectangle((0, 0, S - 1, S - 1), radius=int(S * radius_ratio), fill=fill)
    return im.resize((size_px, size_px), Image.LANCZOS)


def circle(size_px, fill):
    k = 4; S = size_px * k
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(im).ellipse((0, 0, S - 1, S - 1), fill=fill)
    return im.resize((size_px, size_px), Image.LANCZOS)


dens = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
for dn, s in dens.items():
    p = os.path.join(RES, f"mipmap-{dn}"); os.makedirs(p, exist_ok=True)
    fg_px = round(108 * s)
    glyph(fg_px, round(57 * s), DARK).save(os.path.join(p, "ic_launcher_foreground.png"))
    glyph(fg_px, round(57 * s), (255, 255, 255, 255)).save(os.path.join(p, "ic_launcher_monochrome.png"))
    lp = round(48 * s); inner = round(44 * s); o = (lp - inner) // 2
    leg = Image.new("RGBA", (lp, lp), (0, 0, 0, 0)); leg.alpha_composite(rounded(inner, 0.22, LIME), (o, o))
    leg.alpha_composite(glyph(inner, round(inner * 0.76), DARK), (o, o)); leg.save(os.path.join(p, "ic_launcher.png"))
    rd = Image.new("RGBA", (lp, lp), (0, 0, 0, 0)); rd.alpha_composite(circle(inner, LIME), (o, o))
    rd.alpha_composite(glyph(inner, round(inner * 0.70), DARK), (o, o)); rd.save(os.path.join(p, "ic_launcher_round.png"))

ps = Image.new("RGBA", (512, 512), LIME); ps.alpha_composite(glyph(512, 420, DARK))
ps.convert("RGB").save(OUT)
# झलक: पुराना बनाम नया, गोल मास्क में तीन आकार — जाँच के लिए
prev = Image.new("RGBA", (660, 230), (0x0B, 0x0E, 0x14, 255))
for i, sz in enumerate([192, 144, 96]):
    m = Image.new("RGBA", (sz, sz), (0, 0, 0, 0)); m.alpha_composite(circle(sz, LIME))
    m.alpha_composite(glyph(sz, int(sz * 0.62), DARK))
    prev.alpha_composite(m, (20 + [0, 220, 400][i], (230 - sz) // 2))
prev.save(os.path.join(os.path.dirname(OUT), "icon_bpc_preview.png"))
print("ok")
