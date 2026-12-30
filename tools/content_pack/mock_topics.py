#!/usr/bin/env python3
"""मॉक में एक ही टॉपिक के कई प्रश्न न आएँ (छात्र की शिकायत, 30 दिसंबर 2026)।

स्रोत: content/fixes/mock_topics.json
  mocks:   {मॉक-id: [[प्रश्न-id, टॉपिक], ...]} पूरे मॉक का क्रम। करंट अफेयर्स: [id, घटना, क्षेत्र]; गणित-तर्क: [id]
  new:     नए प्रश्नों के पूरे रिकॉर्ड;  options: जिन प्रश्नों के हिंदी विकल्प छूटे थे
  swap:    {मॉक-id: {पुराना प्रश्न: अभ्यास-बैंक का नया प्रश्न}} जिस मॉक में एक ही खेल/विषय ज़्यादा था (सिपाही A1007: 12 में 5 क्रिकेट)
  untagged: 30 दिसंबर 2026 से पहले के मॉक जिन पर टॉपिक नहीं लिखे। इसमें नया नाम न जोड़ें: नए मॉक के टॉपिक ऊपर लिखें।
नियम: करंट अफेयर्स में एक घटना से एक ही प्रश्न; दरोगा मुख्य (BDM) में क्षेत्रों का कोटा QUOTA; बाकी विषयों में एक
संकीर्ण टॉपिक से अधिकतम 2। असली पेपर (pyq_paper) पर नियम नहीं, वे जैसे हुए वैसे ही रहते हैं।
नियम टूटे तो exit 1, इसलिए run_fixes.sh वहीं रुक जाता है।
python3 -I tools/content_pack/mock_topics.py [--check]   (बिना झंडे: लगाना + जाँच; --check: केवल जाँच)
"""
import collections, glob, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, ROOT, read, write  # noqa: E402

SRC = os.path.join(ROOT, 'content', 'fixes', 'mock_topics.json')
QUOTA = {'पुरस्कार': 2, 'दिवस/उत्सव/जयंती/रिकॉर्ड': 2, 'पर्यावरण': 1, 'खेल/साहसिक': 1, 'कंपनी/तकनीक/अर्थव्यवस्था': 1,
         'रक्षा/अंतरिक्ष': 1, 'अंतरराष्ट्रीय': 1, 'बिहार': 1, 'व्यक्ति/पुस्तक/नियुक्ति या योजना': 1}
MAX_TOPIC = 2
FREE = ('maths', 'reasoning', 'english', 'hindi')  # इनमें टॉपिक नहीं, प्रश्न का प्रकार दोहरता है


def paths():
    for p in sorted(glob.glob(f'{PACK}/*/mocks/index.json.gz')):
        for m in read(p):
            yield m['id'], m['kind'], os.path.join(os.path.dirname(p), m['id'] + '.json.gz'), p


def apply(src):
    new, n = {q['id']: q for q in src['new']}, 0
    for mid, kind, p, index in paths():
        rows = src['mocks'].get(mid)
        if not rows:
            continue
        d = read(p)
        have = {q['id']: q for q in d['questions']}
        gone = [r[0] for r in rows if r[0] not in new and r[0] not in have]
        if gone:
            sys.exit(f'{mid}: सूची के प्रश्न पैक में नहीं: {gone}')
        n += sum(r[0] in new for r in rows)
        d['questions'] = [dict(new[r[0]]) if r[0] in new else have[r[0]] for r in rows]
        meta = dict(n=len(rows), dropped=d['total_q'] - len(rows), complete=len(rows) == d['total_q'], duration_min=d['orig_duration_min'])
        d.update(meta)
        write(p, d)
        idx = read(index)
        next(m for m in idx if m['id'] == mid).update(meta)
        write(index, idx)
    for mid, kind, p, index in paths():
        swap = src['swap'].get(mid, {})
        d = read(p) if swap else {'questions': []}
        if any(q['id'] in swap for q in d['questions']):
            bank = {q['id']: q for f in glob.glob(f"{PACK}/{p[len(PACK) + 1:].split('/')[0]}/q/*/*.json.gz") for q in read(f)}
            keys = ('id', 's', 'q', 'o', 'a', 'x', 'or', 'df', 'qe', 'xe', 'oe')
            d['questions'] = [{k: {**bank[swap[q['id']]], 's': q['s']}[k] for k in keys} if q['id'] in swap else q for q in d['questions']]
            write(p, d)
    for p in glob.glob(f'{PACK}/daroga/q/*/*.json.gz') + glob.glob(f'{PACK}/daroga/mocks/*.json.gz'):
        d = read(p)
        if p.endswith('index.json.gz'):
            continue
        hit = [q for q in (d['questions'] if isinstance(d, dict) else d) if q['id'] in src['options'] and not q.get('o')]
        for q in hit:
            q['o'] = src['options'][q['id']]
        if hit:
            write(p, d)
    print(f'मॉक-टॉपिक: {len(src["mocks"])} मॉक, {n} नए प्रश्न')


def problems(src):
    """नियम कहाँ टूटा, उसकी सूची (ख़ाली = सब ठीक)"""
    bad, place, text = [], {}, {}
    fresh = {q['id'] for q in src['new']}
    for mid, kind, p, index in paths():
        if kind == 'pyq_paper':
            continue
        rows = src['mocks'].get(mid)
        if mid in src['swap']:
            have = collections.Counter(q['id'] for q in read(p)['questions'])
            bad += [f'{mid}: {a} की जगह {b} नहीं लगा' for a, b in src['swap'][mid].items() if have[a] or have[b] != 1]
        if rows is None:
            if mid not in src['untagged']:
                bad.append(f'{mid}: नए मॉक के प्रश्नों पर टॉपिक नहीं लिखे (content/fixes/mock_topics.json)')
            continue
        d = read(p)
        qs, tag = d['questions'], {r[0]: r[1:] for r in rows}
        if [q['id'] for q in qs] != [r[0] for r in rows]:
            bad.append(f'{mid}: मॉक के प्रश्न सूची से अलग हैं')
            continue
        if not d['n'] == len(qs) == d['total_q'] or not d['complete']:
            bad.append(f'{mid}: {len(qs)} प्रश्न, चाहिए {d["total_q"]}')
        events, areas, topics = collections.Counter(), collections.Counter(), collections.Counter()
        for k, q in enumerate(qs, 1):
            t = tag[q['id']]
            if q['s'] == 'current_affairs' and len(t) == 2:
                events[t[0]] += 1
                areas[t[1]] += 1
            elif q['s'] == 'current_affairs' or not t and q['s'] not in FREE:
                bad.append(f'{mid} प्रश्न {k} ({q["id"]}): टॉपिक नहीं लिखा')
            elif t:
                topics[t[0]] += 1
            if q['id'] in place:
                bad.append(f'{q["id"]}: {place[q["id"]]} और {mid} दोनों में')
            place[q['id']] = mid
            key = re.sub(r'\W', '', q['q'])
            if key in text and fresh & {q['id'], text[key]}:
                bad.append(f'{q["id"]} और {text[key]}: एक ही प्रश्न दो मॉक में')
            text[key] = q['id']
            if not (len(q.get('o') or ()) == len(q.get('oe') or ()) == 4 and 0 <= q['a'] < 4 and all(q.get(f) for f in ('q', 'qe', 'x', 'xe'))):
                bad.append(f'{mid} प्रश्न {k} ({q["id"]}): विकल्प, व्याख्या या अनुवाद अधूरा')
        bad += [f'{mid}: "{e}" से {c} प्रश्न, एक घटना से एक ही' for e, c in events.items() if c > 1]
        bad += [f'{mid}: "{t}" से {c} प्रश्न, अधिकतम {MAX_TOPIC}' for t, c in topics.items() if c > MAX_TOPIC]
        if '-bdm' in mid and dict(areas) != QUOTA:
            bad.append(f'{mid}: करंट अफेयर्स का कोटा टूटा: {dict(areas)}')
    return bad


if __name__ == '__main__':
    src = json.load(open(SRC, encoding='utf-8'))
    if '--check' not in sys.argv:
        apply(src)
    bad = problems(src)
    print('\n'.join(bad) or 'मॉक-टॉपिक जाँच: ठीक')
    sys.exit(1 if bad else 0)
