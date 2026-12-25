#!/usr/bin/env python3
"""घात के ऋण/धन चिह्न के आसपास की फ़ालतू जगह हटाता है: "10 ⁻ ¹¹" → "10⁻¹¹", "[MLT ⁻ ²]" → "[MLT⁻²]"। दोबारा चलाने पर 0 बदलाव।"""
import glob, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, read, write  # noqa: E402

D = '⁰¹²³⁴⁵⁶⁷⁸⁹'
AFTER = re.compile(f'([⁻⁺]) +(?=[{D}])')
BEFORE = re.compile(f'(?<=[0-9A-Za-z{D}]) +(?=[⁻⁺][{D}])')


def walk(o):
    if isinstance(o, dict):
        r = {k: walk(v) for k, v in o.items()}
        return {k: v[0] for k, v in r.items()}, sum(v[1] for v in r.values())
    if isinstance(o, list):
        r = [walk(v) for v in o]
        return [v[0] for v in r], sum(v[1] for v in r)
    if isinstance(o, str) and ('⁻' in o or '⁺' in o):
        t = BEFORE.sub('', AFTER.sub(r'\1', o))
        return t, int(t != o)
    return o, 0


def main():
    n = 0
    for p in sorted(glob.glob(f'{PACK}/**/*.json.gz', recursive=True)):
        doc, k = walk(read(p))
        if k:
            write(p, doc)
            n += k
    print('घात की जगह ठीक:', n)


if __name__ == '__main__':
    main()
