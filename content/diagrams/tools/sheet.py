import sys
from PIL import Image
# usage: sheet.py out.png id1 id2 ... (2 columns, each 700px wide)
out, ids = sys.argv[1], sys.argv[2:]
ims = [Image.open(f"/home/claude/oprep/content/diagrams/img/{i}.webp").convert("RGB") for i in ids]
W = 760
ims = [im.resize((W, int(im.height * W / im.width))) for im in ims]
cols = 2
rows = [ims[i:i + cols] for i in range(0, len(ims), cols)]
H = sum(max(im.height for im in r) for r in rows)
sheet = Image.new("RGB", (W * cols + 10, H + 10 * len(rows)), "#000")
y = 0
for r in rows:
    x = 0
    for im in r:
        sheet.paste(im, (x, y)); x += W + 10
    y += max(im.height for im in r) + 10
sheet.save(out)
