#!/usr/bin/env python3
"""सिपाही की मूल PDF से चित्र निकालता है (लोगो 226×228 और smask छोड़कर) → dia/<topic>/<n>.jpg
चलाना: python3 -I extract_diagrams.py img.json dia"""
import json, sys, subprocess, tempfile, glob, os
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
rows = json.load(open(sys.argv[1])); out = sys.argv[2]
def one(r):
    tid, want, imgs, pdf = r[:4]
    if not pdf or not want: return None
    if len(glob.glob(f'{out}/{tid}/*.jpg')) == want: return None
    keep = [i for i, (_, w, h, t) in enumerate(imgs) if t == 'image' and (w, h) != (226, 228)]
    with tempfile.TemporaryDirectory() as d:
        subprocess.run(['pdfimages', pdf, d + '/i'], check=True)
        fs = sorted(glob.glob(d + '/i-*.p*m'))
        assert len(fs) == len(imgs), tid
        os.makedirs(f'{out}/{tid}', exist_ok=True)
        for n, i in enumerate(keep, 1):
            im = Image.open(fs[i]).convert('RGB')
            if im.width > 1200: im = im.resize((1200, round(im.height * 1200 / im.width)), Image.LANCZOS, reducing_gap=2)
            im.save(f'{out}/{tid}/{n}.jpg', quality=80, subsampling=0)
    return None if len(keep) == want else (tid, want, len(keep))
with ThreadPoolExecutor(4) as ex: bad = [x for x in ex.map(one, rows) if x]
print('चित्र', len(glob.glob(out + '/*/*.jpg')), 'मेल नहीं', bad)
