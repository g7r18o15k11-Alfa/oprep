# OPrep आइकन: नींबू-हरा पृष्ठभूमि + गहरे रंग में "OP" (Space Grotesk Bold)
import os, sys
from PIL import Image, ImageDraw, ImageFont
FONT = sys.argv[1]; RES = sys.argv[2]; OUT = sys.argv[3]
LIME = (0xC9, 0xF2, 0x4D, 255); DARK = (0x0B, 0x0E, 0x14, 255)

def glyph(size_px, box_px, color):
    """box_px के अंदर बीच में "OP" — 4x पर बनाकर छोटा (साफ़ किनारे)।"""
    k = 4; S = size_px * k
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    fs = int(box_px * k * 0.62)
    f = ImageFont.truetype(FONT, fs); f.set_variation_by_axes([700])
    bb = d.textbbox((0, 0), "OP", font=f)
    w, h = bb[2] - bb[0], bb[3] - bb[1]
    scale = min(box_px * k * 0.86 / w, 1.0)
    if scale < 1.0:
        f = ImageFont.truetype(FONT, int(fs * scale)); f.set_variation_by_axes([700])
        bb = d.textbbox((0, 0), "OP", font=f); w, h = bb[2] - bb[0], bb[3] - bb[1]
    d.text(((S - w) / 2 - bb[0], (S - h) / 2 - bb[1]), "OP", font=f, fill=color)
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
for d, s in dens.items():
    p = os.path.join(RES, f"mipmap-{d}"); os.makedirs(p, exist_ok=True)
    fg_px = round(108 * s)
    glyph(fg_px, round(60 * s), DARK).save(os.path.join(p, "ic_launcher_foreground.png"))
    glyph(fg_px, round(60 * s), (255, 255, 255, 255)).save(os.path.join(p, "ic_launcher_monochrome.png"))
    lp = round(48 * s); inner = round(44 * s); o = (lp - inner) // 2
    leg = Image.new("RGBA", (lp, lp), (0, 0, 0, 0)); leg.alpha_composite(rounded(inner, 0.22, LIME), (o, o))
    leg.alpha_composite(glyph(inner, round(inner * 0.72), DARK), (o, o)); leg.save(os.path.join(p, "ic_launcher.png"))
    rd = Image.new("RGBA", (lp, lp), (0, 0, 0, 0)); rd.alpha_composite(circle(inner, LIME), (o, o))
    rd.alpha_composite(glyph(inner, round(inner * 0.66), DARK), (o, o)); rd.save(os.path.join(p, "ic_launcher_round.png"))

ps = Image.new("RGBA", (512, 512), LIME); ps.alpha_composite(glyph(512, 300, DARK))
ps.convert("RGB").save(OUT)
# सुंदर झलक (गोल मास्क) — जाँच के लिए
prev = Image.new("RGBA", (640, 220), (0x0B, 0x0E, 0x14, 255))
for i, sz in enumerate([192, 144, 96]):
    m = Image.new("RGBA", (sz, sz), (0, 0, 0, 0)); m.alpha_composite(circle(sz, LIME)); m.alpha_composite(glyph(sz, int(sz * 0.6), DARK))
    prev.alpha_composite(m, (20 + [0, 220, 400][i], (220 - sz) // 2))
prev.save(os.path.join(os.path.dirname(OUT), "icon_preview.png"))
print("ok")
