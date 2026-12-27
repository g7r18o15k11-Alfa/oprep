"""sync.py <mp4> <csv>: काले खाने की सफ़ेद चमक और 1 kHz की बीप का अंतर, पूरे वीडियो में।"""
import json, subprocess, sys
import numpy as np
p, out = sys.argv[1:3]
j = json.loads(subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v", "-show_entries", "stream=width,height:packet=pts_time", "-of", "json", p], capture_output=True, text=True).stdout)
W, H = j["streams"][0]["width"], j["streams"][0]["height"]
pts = np.sort(np.array([float(x["pts_time"]) for x in j["packets"] if "pts_time" in x]))
# खाना: बाएँ-नीचे, 60 dp ऊपर (स्क्रीन 411 dp चौड़ी); बीच का छोटा हिस्सा
dp = W / 411
c = f"crop={int(30*dp)}:{int(200*dp)}:{int(25*dp)}:{int(H-230*dp)},scale=1:50,format=gray"
v = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-an", "-fps_mode", "passthrough", "-vf", c, "-f", "rawvideo", "-"], capture_output=True).stdout, np.uint8).reshape(-1, 50)
n = min(len(v), len(pts)); v, pts = v[:n].astype(int), pts[:n]
best = max(range(50), key=lambda r: np.sum(np.abs(np.diff(v[:, r])) > 60) if v[:, r].min() < 40 else 0)
s = v[:, best] > max(70, v[:, best].max() * .6)
ft = pts[1:][s[1:] & ~s[:-1]]
a = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-vn", "-af", "aresample=async=1:min_hard_comp=0.05:first_pts=0", "-ac", "1", "-ar", "8000", "-f", "s16le", "-"], capture_output=True).stdout, np.int16).astype(np.float32)
b = 40; m = len(a) // b; t = np.arange(b) / 8000
x = a[:m * b].reshape(m, b)
e = np.hypot(x @ np.cos(2 * np.pi * 1000 * t), x @ np.sin(2 * np.pi * 1000 * t)) / b
r = np.sqrt((x ** 2).mean(1)) + 1
on = (e > max(200, np.percentile(e, 99.9) * .3)) & (e / r > .4)
bt = np.array([i for i in range(20, m) if on[i] and not on[i - 20:i].any()]) * b / 8000
rows = []
for f in ft:
    d = bt - f
    d = d[(d > -4) & (d < 2)]
    if len(d): rows.append((f, d[np.argmin(abs(d))] * 1000))
rows = np.array(rows)
print(f"चमक={len(ft)} बीप={len(bt)} जोड़ी={len(rows)} सबसे लंबा frame-अंतर={np.diff(pts).max():.2f}s")
if len(rows):
    np.savetxt(out, rows, "%.2f", ",")
    for a0 in np.arange(0, rows[-1, 0], max(60, rows[-1, 0] / 12)):
        w = rows[(rows[:, 0] >= a0) & (rows[:, 0] < a0 + max(60, rows[-1, 0] / 12)), 1]
        if len(w): print(f"  {a0/60:5.1f} मिनट से: बीच का अंतर {np.median(w):6.0f} ms (10–90%: {np.percentile(w,10):.0f}…{np.percentile(w,90):.0f}, n={len(w)})")
