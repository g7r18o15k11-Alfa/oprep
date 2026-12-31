#!/usr/bin/env python3
"""छपाई में बचे सूत्र और कोड के टुकड़े: "SO\\u2082" → "SO₂", "\\"lub-dub\\"" → ""lub-dub"", "sqrt(625)" → "√625", "ने (1)\\ एक" → "ने (1) / एक"।
जिस व्याख्या में हिंदी का एक भी अक्षर नहीं और English ख़ाली है, वही English में भी दिखती है।

कड़ी का आख़िरी कदम, ताकि पहले के कदमों का पाठ-मिलान (English, व्याख्या) न छूटे। --check: "ext cm", "\\frac" जैसे टुकड़े बचे हों तो रुकता है।
दोबारा चलाने पर 0 बदलाव।   python3 -I tools/content_pack/tidy_tex.py [--check]
"""
import glob, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, read, write  # noqa: E402

RULES = [(re.compile(r'\\u(20[789][0-9a-f])'), lambda m: chr(int(m[1], 16))),
         (re.compile(r'\\"'), '"'),
         (re.compile(r'(?<=\([1-4]\))\\ '), ' / '),
         (re.compile(r'(?<![A-Za-z])sqrt\((\d+|[a-z])\)'), r'√\1'), (re.compile(r'(?<![A-Za-z])sqrt\('), '√(')]
LEFT = re.compile(r'(?<![A-Za-z-])(?:ext(?=[A-Z0-9 ⁰-₟{(]|$)|(?:imes|rac|frac|dfrac|heta|lpha|sqrt|mathrm|ightarrow|leq|geq|neq|pprox|cdot|infty|nfty|overline|riangle)(?![a-z]))'
                  r'|\\(?:text|frac|times|sqrt|left|right|alpha|theta|circ|cdot|div|")|\\u[0-9a-f]{4}|[\x00\x07\x08\x0b\x0c\r]|[\^_]\{')
DEV = re.compile('[ऀ-ॿ]')
KEYS = {'id', 'c', 't', 's', 'mt', 'decks', 'deck', 'img', 'file'}


def walk(o, hits, key=''):
    if isinstance(o, dict):
        r = {k: v if k in KEYS else walk(v, hits, k) for k, v in o.items()}
        if r.get('o') and r.get('x') and not r.get('xe') and not str(r.get('s')).startswith('hindi') and not DEV.search(r['x']):
            r['xe'] = r['x']  # व्याख्या केवल गणना या पहले से English: दोनों भाषाओं में वही (सामग्री थ्रेड, 30 दिसं 2026)
        return r
    if isinstance(o, list):
        return [walk(v, hits, key) for v in o]
    if isinstance(o, str):
        for p, r in RULES:
            o = p.sub(r, o)
        hits += [o[max(0, m.start() - 30):m.end() + 30] for m in LEFT.finditer(o)]
    return o


def main():
    n, bad = 0, []
    for p in sorted(glob.glob(f'{PACK}/**/*.json.gz', recursive=True)):
        old, hits = read(p), []
        new = walk(old, hits)
        bad += [(os.path.relpath(p, PACK), h) for h in hits]
        if new != old:
            n += 1
            if '--check' not in sys.argv:
                write(p, new)
    print('सूत्र के टुकड़े साफ़, फ़ाइलें:', n, '| बचे:', len(bad))
    for b in bad[:20]:
        print('  ', *b)
    if bad or n and '--check' in sys.argv:
        sys.exit(1)


if __name__ == '__main__':
    main()
