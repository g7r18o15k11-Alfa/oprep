#!/usr/bin/env python3
"""वन-लाइनर और तथ्य की पंक्ति बदलता या हटाता है, और manifest में वन-लाइनर की गिनती मिलाता है।

content/fixes/oneliners_*.json: [{hi, new, new_en?}]   new = null हो तो पंक्ति हटे। मिलान केवल अक्षर-अंक देखकर (apply_english.canon)।
हिंदी बदले तो पुरानी English हटती है; new_en दी हो तो वही लगती है। दोबारा चलाने पर 0 बदलाव।
python3 -I tools/content_pack/fix_oneliners.py   (apply_english.py से पहले)
"""
import collections, glob, json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_english import PACK, ROOT, canon, read, split_star, star_en, write  # noqa: E402


def facts(o, fix):
    """तथ्यों की सूची f और उसकी English fe, पंक्ति-दर-पंक्ति"""
    f = o.get('f')
    if not isinstance(f, list) or not any(canon(a) in fix for a in f):
        return 0
    fe = o['fe'] if isinstance(o.get('fe'), list) and len(o['fe']) == len(f) else [None] * len(f)
    rows = []
    for a, e in zip(f, fe):
        r = fix.get(canon(a))
        if r is None:
            rows.append((a, e))
        elif r['new']:
            rows.append((r['new'], r.get('new_en')))
    for k in ('f', 'fe'):
        o.pop(k, None)
    if rows:
        o['f'] = [a for a, _ in rows]
        if all(e for _, e in rows):
            o['fe'] = [e for _, e in rows]
    return 1


def main():
    fix = {}
    for p in sorted(glob.glob(os.path.join(ROOT, 'content', 'fixes', 'oneliners_*.json'))):
        with open(p, encoding='utf-8') as f:
            fix.update({canon(r['hi']): r for r in json.load(f) if r['new'] is None or canon(r['new']) != canon(r['hi'])})
    c = collections.Counter()
    for exam in sorted(os.listdir(PACK)):
        base = os.path.join(PACK, exam)
        if not os.path.exists(f'{base}/manifest.json.gz'):
            continue
        for p in sorted(glob.glob(f'{base}/q/*/*.json.gz') + glob.glob(f'{base}/mocks/*.json.gz')):
            d = read(p)
            n = sum(facts(q, fix) for q in (d['questions'] if isinstance(d, dict) else d))
            if n:
                write(p, d)
                c['प्रश्न के तथ्य'] += n
        by = {}
        for p in sorted(glob.glob(f'{base}/ol/*.json.gz')):
            old = read(p)
            out, hit = [], 0
            for o in old:
                h, star = split_star(o['x'])
                r = fix.get(canon(h))
                if r and not r['new']:
                    hit += 1
                    c['वन-लाइनर हटे'] += 1
                    continue
                if r:
                    o['x'], hit = f"{r['new']} {star}".strip(), hit + 1
                    o.pop('xe', None)
                    if r.get('new_en'):
                        o['xe'] = f"{r['new_en']} {star_en(star)}".strip()
                    c['वन-लाइनर बदले'] += 1
                n = facts(o, fix)
                c['वन-लाइनर के तथ्य'] += n
                hit += n
                out.append(o)
            if hit:
                write(p, out)
            by[os.path.basename(p)[:-8]] = out
        man = read(f'{base}/manifest.json.gz')
        was, all_ol = json.dumps(man), [o for rows in by.values() for o in rows]
        topic = collections.Counter(o.get('t') for o in all_ol)
        for s in man['subjects']:
            s['ol'] = len(by.get(s['id'], ()))
            for ch in s['chapters']:
                for t in ch['topics']:
                    t['ol'] = topic[t['id']]
        man['counts']['ol'] = len(all_ol)
        if json.dumps(man) != was:
            write(f'{base}/manifest.json.gz', man)
            c['manifest'] += 1
    print('बदलाव:', dict(+c) or 0)


if __name__ == '__main__':
    main()
