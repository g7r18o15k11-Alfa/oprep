#!/usr/bin/env python3
"""शक वाले 98 उत्तरों पर फ़ैसला (प्रश्न-पत्र जनरेटर थ्रेड, 25 दिसं 2026): content/fixes/verdicts_*.json

act: F = सुधारो (उत्तर, प्रश्न-पाठ या विकल्प), K = उत्तर वही, टिप्पणी जोड़ो, P = टिप्पणी जोड़ो और प्रश्न केवल असली पेपर में रहे
(अभ्यास, टॉपिक-टेस्ट और बने मॉक से हटाना hide_questions.py का काम)। "छिपाओ" वाले hidden_questions.json में हैं।
टिप्पणी ही व्याख्या बनती है: इन प्रश्नों की व्याख्या जानबूझकर ख़ाली रखी गई थी। दोबारा चलाने पर 0 बदलाव।
"""
import collections, glob, json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, ROOT, layout, read, write  # noqa: E402


def load():
    rows = []
    for f in sorted(glob.glob(os.path.join(ROOT, 'content', 'fixes', 'verdicts_*.json'))):
        rows += json.load(open(f, encoding='utf-8'))
    return {r['id']: r for r in rows}


def paper_only():
    return {i for i, r in load().items() if r['act'] == 'P'}


def new_options(r):
    o = list(r['o'])
    for k, (hi, en) in r.get('opt', {}).items():
        o[int(k)] = hi if any('ऀ' <= c <= 'ॿ' for c in ''.join(r['o'])) else en
    return o


def put(q, r):
    """एक प्रश्न पर फ़ैसला; बदला तो True, विकल्प या पाठ न मिले तो None"""
    main = 'o' if q.get('o') else 'oe'
    if q[main] not in (r['o'], new_options(r)) or q['a'] not in (r['a_old'], r['a']) or 'q' in r and q['q'] not in (r['q_old'], r['q']):
        return None
    was = json.dumps(q, ensure_ascii=False)
    for k, (hi, en) in r.get('opt', {}).items():
        if q.get('o'):
            q['o'][int(k)] = hi
        if q.get('oe') and en:
            q['oe'][int(k)] = en
    if 'q' in r:
        q['q'] = r['q']
    q['a'], q['x'] = r['a'], r['x']
    if r.get('xe'):
        q['xe'] = r['xe']
    if q.get('qt') == 'match':
        layout(q)
    return json.dumps(q, ensure_ascii=False) != was


def main():
    todo, seen, bad, c = load(), set(), [], collections.Counter()
    for p in sorted(glob.glob(f'{PACK}/*/q/*/*.json.gz') + glob.glob(f'{PACK}/*/mocks/*.json.gz')):
        if p.endswith('index.json.gz'):
            continue
        doc, hit = read(p), False
        for q in doc['questions'] if isinstance(doc, dict) else doc:
            r = todo.get(q['id'])
            if r is None:
                continue
            seen.add(q['id'])
            done = put(q, r)
            if done is None:
                bad.append(q['id'])
            elif done:
                hit = True
                c[r['act']] += 1
        if hit:
            write(p, doc)
    print('फ़ैसले:', dict(c) or 0, '| नहीं मिले:', sorted(set(todo) - seen), '| मेल नहीं:', bad)
    return 1 if bad or set(todo) - seen else 0


if __name__ == '__main__':
    sys.exit(main())
