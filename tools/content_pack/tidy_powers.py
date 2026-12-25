#!/usr/bin/env python3
"""घात के ऋण/धन चिह्न के आसपास की फ़ालतू जगह हटाता है: "10 ⁻ ¹¹" → "10⁻¹¹", "[MLT ⁻ ²]" → "[MLT⁻²]", "⁺ H" → "H⁺", "H ⁺" → "H⁺"; और "सीटेंस्थिर" → "सीटें स्थिर"। दोबारा चलाने पर 0 बदलाव।"""
import glob, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, read, write  # noqa: E402

D = '⁰¹²³⁴⁵⁶⁷⁸⁹'
AFTER = re.compile(f'([⁻⁺]) +(?=[{D}])')
BEFORE = re.compile(f'(?<=[0-9A-Za-z{D}]) +(?=[⁻⁺][{D}])')
MORE = [(re.compile(f'\\*\\* *([⁻⁺]) *\\*\\*(?=[{D}])'), r'\1'),       # "10** ⁻ **¹¹"
        (re.compile(r'(?<=[A-Za-z₀-₉])\*\* ([⁻⁺]) \*\*(?=[^\s⁰-⁹])'), r'\1 '),  # "**Na** ⁺ **का"
        (re.compile(f'(?<=[⁻⁺][{D}]) +(?=[{D}])'), ''),                 # "10⁻¹ ⁰"
        (re.compile(r'(?<![0-9A-Za-z₀-₉⁰-⁹])⁺ H(?![A-Za-z0-9₀-₉])'), 'H⁺'), (re.compile(r'(?<![0-9A-Za-z₀-₉⁰-⁹])⁻ OH(?![A-Za-z])'), 'OH⁻'),
        (re.compile('(?<=[A-Za-z₀-₉]) +(?=[⁻⁺](?:[^0-9A-Za-z₀-₉ ]| (?![A-Z])|$))'), ''),  # "H ⁺", "H₃O ⁺"
        (re.compile(r'(?<=[⁻⁺]) +(?=[)\],])'), ''),
        (re.compile('सीटें(?=[कजथसच])'), 'सीटें ')]


def walk(o):
    if isinstance(o, dict):
        r = {k: walk(v) for k, v in o.items()}
        return {k: v[0] for k, v in r.items()}, sum(v[1] for v in r.values())
    if isinstance(o, list):
        r = [walk(v) for v in o]
        return [v[0] for v in r], sum(v[1] for v in r)
    if isinstance(o, str) and ('⁻' in o or '⁺' in o or 'सीटें' in o):
        t = BEFORE.sub('', AFTER.sub(r'\1', o))
        for p, r in MORE:
            t = p.sub(r, t)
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
