"""OPrep Bihar Police Constable — Play Store feature graphic (1024×500, 24-bit PNG, बिना alpha)।

चलाना (repo की जड़ से):
  python3 -I tools/make_feature_graphic.py app/assets/fonts design_assets/icon/OPrep-Constable-PlayStore-Icon-512.png \
      design_assets/play/OPrep-Constable-Feature-Graphic-1024x500.png

नियम (Play की नीति): कोई सरकारी चिह्न/लोगो नहीं, "सबसे अच्छा/#1" जैसे दावे नहीं, साफ़ लिखा हो कि यह
तैयारी का ऐप है (ALFA Academy का), सरकारी नहीं। देवनागरी के संयुक्ताक्षर के लिए Pillow में raqm ज़रूरी।
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont, features

LIME = (0xC9, 0xF2, 0x4D)
DARK = (0x0B, 0x0E, 0x14)
PANEL = (0x14, 0x19, 0x22)
MUTED = (0x9A, 0xA4, 0xB2)
GOLD = (0xE8, 0xC5, 0x6A)
W, H = 1024, 500


def main(font_dir: str, icon_path: str, out_path: str) -> None:
    if not features.check("raqm"):
        raise SystemExit("raqm नहीं है — देवनागरी ग़लत जुड़ेगी")
    fd = Path(font_dir)
    mukta_xb = str(fd / "Mukta-ExtraBold.ttf")
    mukta_sb = str(fd / "Mukta-SemiBold.ttf")
    grotesk = str(fd / "SpaceGrotesk-Variable.ttf")

    def f(path, size, wght=None):
        ft = ImageFont.truetype(path, size, layout_engine=ImageFont.Layout.RAQM)
        if wght is not None:
            try:
                ft.set_variation_by_axes([wght])
            except Exception:
                pass
        return ft

    im = Image.new("RGB", (W, H), DARK)
    d = ImageDraw.Draw(im)

    # पृष्ठभूमि: हल्की lime चमक (बाएँ, icon के पीछे) + बारीक तिरछी रेखाएँ
    glow = Image.new("L", (W, H), 0)
    ImageDraw.Draw(glow).ellipse((-40, 40, 480, 560), fill=70)
    glow = glow.filter(ImageFilter.GaussianBlur(90))
    im.paste(Image.new("RGB", (W, H), LIME), (0, 0), glow)
    d = ImageDraw.Draw(im)
    for x in range(-H, W, 34):
        d.line((x, H, x + H, 0), fill=(0x12, 0x16, 0x1E), width=1)

    # icon (Play वाला, गोल कोने)
    icon = Image.open(icon_path).convert("RGBA").resize((300, 300), Image.LANCZOS)
    m = Image.new("L", (300, 300), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, 299, 299), radius=66, fill=255)
    shadow = Image.new("L", (W, H), 0)
    ImageDraw.Draw(shadow).rounded_rectangle((78, 112, 378, 412), radius=66, fill=150)
    shadow = shadow.filter(ImageFilter.GaussianBlur(18))
    im.paste(Image.new("RGB", (W, H), (0, 0, 0)), (0, 0), shadow)
    ix, iy = 70, 100
    im.paste(icon.convert("RGB"), (ix, iy), m)
    d = ImageDraw.Draw(im)

    # दायाँ भाग: शीर्षक, उप-शीर्षक, बिंदु, पट्टी
    x0 = 430
    d.rounded_rectangle((x0, 78, x0 + 6, 196), radius=3, fill=LIME)
    t1 = f(mukta_xb, 64)
    d.text((x0 + 24, 70), "बिहार पुलिस सिपाही", font=t1, fill=(255, 255, 255))
    t2 = f(mukta_sb, 34)
    d.text((x0 + 24, 148), "लिखित परीक्षा + PET की तैयारी", font=t2, fill=LIME)

    chips = ["नोट्स", "क्विज़", "मॉक टेस्ट", "PET घड़ी", "रोज़ का मिशन"]
    cf = f(mukta_sb, 25)
    cx, cy = x0 + 24, 232
    for c in chips:
        tw = d.textlength(c, font=cf)
        bw = int(tw) + 30
        if cx + bw > W - 36:
            cx, cy = x0 + 24, cy + 56
        d.rounded_rectangle((cx, cy, cx + bw, cy + 44), radius=22, fill=PANEL, outline=(0x2A, 0x33, 0x40), width=2)
        d.text((cx + 15, cy + 22), c, font=cf, fill=(235, 238, 242), anchor="lm")
        cx += bw + 12

    # नीचे की पट्टी: brand + सरकारी नहीं
    d.line((x0 + 24, 372, W - 40, 372), fill=(0x2A, 0x33, 0x40), width=2)
    bf = f(grotesk, 30, 700)
    d.text((x0 + 24, 420), "OPrep", font=bf, fill=(255, 255, 255), anchor="ls")
    ow = d.textlength("OPrep", font=bf)
    sf = f(mukta_sb, 24)
    d.text((x0 + 24 + ow + 14, 420), "by ALFA Academy, किशनगंज", font=sf, fill=GOLD, anchor="ls")
    nf = f(mukta_sb, 20)
    d.text((x0 + 24, 438), "तैयारी का निजी ऐप — सरकारी ऐप नहीं", font=nf, fill=MUTED)

    Path(out_path).parent.mkdir(parents=True, exist_ok=True)
    im.save(out_path, "PNG", optimize=True)
    chk = Image.open(out_path)
    assert chk.size == (W, H) and chk.mode == "RGB", (chk.size, chk.mode)
    print("ok", out_path, chk.size, chk.mode, Path(out_path).stat().st_size, "bytes")


if __name__ == "__main__":
    main(*sys.argv[1:4])
