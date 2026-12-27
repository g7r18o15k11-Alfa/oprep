#!/usr/bin/env python3
"""सफ़ेद थीम: कोड के रंग/ढाल/चमक/गोलाई को oprep_style/plain.dart के टुकड़ों में बदलता है।

Duo(डार्क, लाइट, सफ़ेद): डार्क और लाइट का कोई मान नहीं बदलता, केवल तीसरा (सफ़ेद) जुड़ता है। बार-बार चलाना सुरक्षित है: दूसरी शाखा मिलाने के बाद फिर चलाएँ।
    python3 tools/plain_light.py          बदलो
    python3 tools/plain_light.py --check  केवल गिनो (कुछ छूटा हो तो exit 1)
"""
import colorsys, glob, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# भुगतान का पन्ना हमेशा अपने पास हुए रूप में; चित्रकार वाले पात्र/राक्षस widget-स्तर पर संभाले जाते हैं
SKIP = ('report_paint.dart', 'pay_screen.dart', 'pay_receipt.dart', 'pay_ui.dart', 'pro_plan_detail.dart', 'teacher_interest.dart', 'warrior_painter.dart', 'monster_painter.dart',
        'packages/oprep_style/lib/src/plain.dart', 'packages/oprep_style/lib/src/duo.dart')
PAL = dict(white=0xFFFFFF, grey=0xF3F6FA, line=0xD5DCE6, edge=0xB9C4D3, ink=0x17212F, muted=0x56657A, faint=0x66758A,
           blue=0x1457B8, navy=0x123F86, tint=0xE6EEFA, tint2=0xDBE7F8, green=0x157A3C, greenInk=0x0F7036, greenTint=0xE6F4EB,
           red=0xC62828, redInk=0xC02020, redTint=0xFDEBEA, black=0x000000)
VALS = set(PAL.values()) | {0x7FA3DA, 0x4A7CCB, 0xB9CDEB, 0x7D8CA1}  # आख़िरी चार: चार्ट के हल्के-गहरे नीले


def hls(v):
    h, l, s = colorsys.rgb_to_hls((v >> 16 & 255) / 255, (v >> 8 & 255) / 255, (v & 255) / 255)
    return h * 360, l, s


def tone(h, l):
    r, g = h >= 350 or h <= 14, 95 <= h <= 160
    if l > .85:
        return 'redTint' if r else 'greenTint' if g else 'tint'
    return ('redInk' if l < .45 else 'red') if r else ('greenInk' if l < .3 else 'green') if g else 'blue'


def lite(v):
    """लाइट (क्रीम-सुनहरी) का मान → सफ़ेद थीम की सूची"""
    a, v = v & 0xFF000000, v & 0xFFFFFF
    if v in VALS:
        return a | v
    h, l, s = hls(v)
    cream = 25 <= h <= 62 and l > .55
    if cream and (s < .98 and l > .8 or l > .94) or l > .97:
        n = 'white' if l > .93 else 'grey'
    elif cream and s < .5:
        n = 'line' if l > .65 else 'edge'
    elif 25 <= h <= 62 and s < .3:
        n = 'edge' if l > .4 else 'muted'
    elif s < .3 and 200 <= h <= 260:
        n = 'line' if l > .75 else 'edge' if l > .6 else 'faint' if l > .43 else 'muted' if l > .24 else 'ink'
    elif s < .12:
        n = 'grey' if l > .9 else 'line' if l > .75 else 'edge' if l > .6 else 'muted' if l > .24 else 'ink'
    elif l < .15:
        n = 'ink'
    else:
        n = tone(h, l)
    return a | PAL[n]


def raw(v):
    """तीनों रूपों में एक रहा अकेला रंग (गहरे पन्ने के लिए चुना हुआ) → सफ़ेद का मान"""
    a, c = v & 0xFF000000, v & 0xFFFFFF
    if c in VALS or a == 0:
        return v
    if c == 0x14192E:
        return a | PAL['ink']  # पुरानी लाइट की स्याही
    h, l, s = hls(c)
    if a != 0xFF000000 and l < .12:
        return v  # परदा
    if l < .2 or l > .88:
        n = 'white'
    elif s < .3:
        n = 'line' if l > .75 else 'edge' if l > .45 else 'muted'
    else:
        n = tone(h, min(l, .8))
    return a | PAL[n]


HEX = r'0x([0-9A-Fa-f]{8})'
SUBS = [(r'\bLinearGradient\(', 'OpLinear('), (r'\bRadialGradient\(', 'OpRadial('), (r'\bSweepGradient\(', 'OpSweep('),
        (r'\bBoxShadow\(', 'OpGlow('), (r'(?<![\w.])Shadow\(', 'OpTextGlow('), (r'\bBorderRadius\.circular\(', 'opRadius(')]


def convert(s, new_raw):
    def duo(m):
        # जिस पंक्ति पर plain-ok है (भुगतान पन्ना, पढ़ने के रंग) उसे न छुओ
        i, j = s0.rfind('\n', 0, m.start()) + 1, s0.find('\n', m.end())
        if 'plain-ok' in s0[i:j if j >= 0 else None]:
            return m[0]
        w = int(m[3] or m[2], 16)
        return m[0] if lite(w) == w else 'Duo(0x%s, 0x%s, 0x%08X)' % (m[1], m[2], lite(w))
    s0 = s
    s = re.sub(r'\bDuo\(\s*' + HEX + r',\s*' + HEX + r'(?:,\s*' + HEX + r')?\s*\)', duo, s)

    def rw(m):
        v = int(m[1], 16)
        r = raw(v)
        if r == v:
            return m[0]
        new_raw.append(v)
        return 'Duo(0x%s, 0x%s, 0x%08X)' % (m[1], m[1], r)
    s = '\n'.join(l if 'plain-ok' in l else re.sub(r'(?<![\w.])Color\(' + HEX + r'\)', rw, l) for l in s.split('\n'))
    for a, b in SUBS:
        s = '\n'.join(l if 'plain-ok' in l else re.sub(a, b, l) for l in s.split('\n'))
    return s


def main():
    check, left = '--check' in sys.argv, 0
    files = [f for p in ('app/lib', 'packages/*/lib') for f in glob.glob(f'{ROOT}/{p}/**/*.dart', recursive=True)]
    for f in sorted(files):
        rel = os.path.relpath(f, ROOT)
        if rel.endswith(SKIP):
            continue
        old = open(f, encoding='utf-8').read()
        s = convert(old, [])
        if s == old:
            continue
        left += 1
        if check:
            print('बाकी:', rel)
            continue
        need = re.search(r'\b(Duo|OpLinear|OpRadial|OpSweep|OpGlow|OpTextGlow|opRadius)\(', s)
        if need and 'oprep_style/plain.dart' not in s and 'packages/oprep_style/lib/' not in rel and not re.search(r'^part of', s, re.M):
            i = re.search(r'^import ', s, re.M)
            s = s[:i.start()] + "import 'package:oprep_style/plain.dart';\n" + s[i.start():]
        if 'packages/oprep_style/lib/src/' in rel and need and "'plain.dart'" not in s:
            i = re.search(r'^import ', s, re.M)
            s = s[:i.start()] + "import 'plain.dart';\n" + s[i.start():]
        open(f, 'w', encoding='utf-8').write(s)
    print(('बदलने को बाकी' if check else 'बदली फ़ाइलें') + f': {left}')
    sys.exit(1 if check and left else 0)


main()
