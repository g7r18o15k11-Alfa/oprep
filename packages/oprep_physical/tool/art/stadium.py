"""Night stadium behind the watch, made here (no photo, no third-party picture). python3 stadium.py <out.webp>"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
W, H = 1080, 2160
HZ = 900  # horizon
rng = np.random.default_rng(7)
y, x = np.mgrid[0:H, 0:W].astype(np.float32)
img = np.zeros((H, W, 3), np.float32)
# sky
t = np.clip(y / HZ, 0, 1)[..., None]
img += (1 - t) * np.array([5, 9, 26]) + t * np.array([26, 44, 88])
# haze at the horizon
g = np.exp(-((y - HZ) / 150) ** 2)[..., None]
img += g * np.array([70, 62, 54])
# ground: running track in true perspective
d = np.clip(y - HZ, 1, None)
z = 520.0 / d              # distance
u = (x - W / 2) / d        # metres to the side (scaled)
ground = y > HZ
near = np.clip(1.25 - z * .16, .18, 1.25)
noise = rng.normal(0, 1, (H, W)).astype(np.float32)
fine = np.asarray(Image.fromarray(((noise * 30) + 128).clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.8)), np.float32) - 128
red = np.stack([150 + fine * 1.6, 46 + fine * .8, 34 + fine * .7], -1) * near[..., None]
grass = np.stack([18 + fine * .8, 62 + fine * 1.4, 34 + fine * .8], -1) * near[..., None]
lane = .36
half = lane * 4
track = np.abs(u) < half
g0 = np.where(track[..., None], red, grass)
# lane lines, thinner with the distance
f = np.abs((u + half) / lane - np.round((u + half) / lane)) * lane * d
line = np.clip(1.4 + d * .0055 - f, 0, 1) * (np.abs(u) < half + .02)
g0 = g0 * (1 - line[..., None] * .82) + np.array([238, 236, 228]) * (line * .82 * np.clip(near, 0, 1))[..., None]
# wet shine of the lights on the track
shine = np.exp(-(u / .55) ** 2) * np.exp(-d / 420)
g0 += shine[..., None] * np.array([120, 88, 44])
side = np.exp(-((np.abs(u) - 1.15) / .3) ** 2) * np.exp(-d / 330)
g0 += side[..., None] * np.array([70, 58, 36])
img = np.where(ground[..., None], g0, img)
base = Image.fromarray(img.clip(0, 255).astype(np.uint8))
# stands with a crowd of tiny lights
dr = ImageDraw.Draw(base)
for s in (-1, 1):
    c = W / 2
    pts = [(c + s * 40, HZ + 2), (c + s * 40, HZ - 34), (c + s * 620, HZ - 330), (c + s * 620, HZ + 60)]
    dr.polygon(pts, fill=(12, 17, 38))
    roof = [(c + s * 60, HZ - 48), (c + s * 620, HZ - 420), (c + s * 620, HZ - 372), (c + s * 60, HZ - 40)]
    dr.polygon(roof, fill=(32, 42, 78))
    for _ in range(2600):
        k = rng.random() ** .6
        px = c + s * (44 + k * 560)
        lo, hi = HZ - 2 + k * 40, HZ - 34 - k * 280
        py = lo + (hi - lo) * (.12 + .84 * rng.random())
        b = int(40 + 90 * rng.random() ** 3)
        r = .5 + 1.6 * k
        tint = [(b + 26, b + 14, b), (b, b + 8, b + 34), (b + 34, b, b)][rng.integers(3)]
        dr.ellipse((px - r, py - r, px + r, py + r), fill=tint)
# far stand
dr.polygon([(W / 2 - 44, HZ + 2), (W / 2 - 44, HZ - 36), (W / 2 + 44, HZ - 36), (W / 2 + 44, HZ + 2)], fill=(16, 22, 46))
light = np.asarray(base, np.float32)
glow = Image.new('RGB', (W, H))
gd = ImageDraw.Draw(glow)
core = Image.new('RGB', (W, H))
cd = ImageDraw.Draw(core)
for s in (-1, 1):
    for dx, top, sz in ((455, 230, 1.0), (285, 470, .62), (180, 620, .38)):
        cx = W / 2 + s * dx
        w, h = 120 * sz, 78 * sz
        dr2 = ImageDraw.Draw(base)
        dr2.line((cx, top + h / 2, cx, HZ - 60 - 200 * sz), fill=(44, 54, 92), width=max(2, int(9 * sz)))
        for i in range(5):
            for j in range(3):
                lx, ly = cx - w / 2 + w * i / 4, top - h / 2 + h * j / 2
                r = 10 * sz
                cd.ellipse((lx - r, ly - r, lx + r, ly + r), fill=(255, 246, 222))
                gd.ellipse((lx - r * 1.6, ly - r * 1.6, lx + r * 1.6, ly + r * 1.6), fill=(255, 208, 128))
light = np.asarray(base, np.float32)
gl = sum(np.asarray(glow.filter(ImageFilter.GaussianBlur(b)), np.float32) * k for b, k in ((14, .9), (60, 1.3), (190, 2.4)))
out = light + gl + np.asarray(core.filter(ImageFilter.GaussianBlur(1.2)), np.float32)
# beams
beam = Image.new('L', (W, H)); bd = ImageDraw.Draw(beam)
for s in (-1, 1):
    bd.polygon([(W / 2 + s * 455, 230), (W / 2 - s * 260, HZ + 700), (W / 2 + s * 260, HZ + 900)], fill=26)
out += np.asarray(beam.filter(ImageFilter.GaussianBlur(46)), np.float32)[..., None] * np.array([.9, .8, .6])
# vignette, and the bottom quiet for the buttons
v = 1 - .55 * np.clip(((x - W / 2) / (W * .72)) ** 2 + ((y - H * .47) / (H * .66)) ** 2, 0, 1)
v *= np.where(y > H * .72, 1 - .5 * np.clip((y - H * .72) / (H * .28), 0, 1), 1)
out = out * v[..., None] + rng.normal(0, 1.6, (H, W, 1))
Image.fromarray(out.clip(0, 255).astype(np.uint8)).resize((900, 1800), Image.LANCZOS).save(sys.argv[1], quality=78, method=6)
