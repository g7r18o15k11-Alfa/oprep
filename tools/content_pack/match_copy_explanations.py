#!/usr/bin/env python3
"""ख़ाली या केवल-दोहराव वाली व्याख्याओं के लिए, उसी प्रश्न की अच्छी व्याख्या दूसरी परीक्षा के पैक (या मास्टर बैंक के
तथ्य-वाक्य) से ढूँढता है। लिखता है content/fixes/explanations_copy.json.gz (apply_copy_explanations.py लगाता है) और
जहाँ स्रोत आपस में टकराएँ, content/fixes/explanations_copy_conflicts.tsv (वहाँ कुछ नहीं भरता)।

मिलान कड़ा है: प्रश्न का पाठ, सारे विकल्प और सही विकल्प का पाठ एक (अंक, दशमलव, घात और गणित-चिह्न सहित); चित्र हो तो वही।
विकल्पों का क्रम अलग हो तो अक्षर/क्रमांक लिखने वाली व्याख्या नहीं ली जाती। model कुछ नहीं लिखता।
python3 -I tools/content_pack/match_copy_explanations.py <प्रश्न-बैंक का ऐप-डेटा फ़ोल्डर>
"""
import collections, difflib, glob, gzip, hashlib, json, os, re, sys, unicodedata

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_english import ROOT, canon, read, write  # noqa: E402
from explain_kind import kind, norm, words  # noqa: E402
from match_explanations import DOUBT, key, signs  # noqa: E402

PACK = os.path.join(ROOT, 'app', 'assets', 'content')
HAS_107 = os.path.exists(os.path.join(ROOT, 'content', 'fixes', 'text_2026-12-25z_107.json'))
# विकल्प का अक्षर या क्रमांक बताने वाली बात: क्रम बदलने पर ग़लत हो जाती है
LETTER = re.compile(r'[\(\[]\s*(?:[a-eA-E1-5]|[अबसदकखगघ]|i{1,3}|iv)\s*[\)\]]|(?:विकल्प|कूट|[Oo]ption|[Cc]ode|Ans(?:wer)?\.?)\s*[-–:]?\s*[\(\[]?(?:[A-Ea-e1-5]|[अबसद])(?![\w\u0900-\u097f])'
                    r'|(?:पहला|दूसरा|तीसरा|चौथा|पहले|दूसरे|तीसरे|चौथे|अंतिम|first|second|third|fourth|last)\s+(?:विकल्प|option)')
# विकल्प जो दूसरे विकल्प की जगह पर टिका हो ("a और b दोनों", "उपर्युक्त सभी")
POSITIONAL = re.compile(r'उपर्युक्त|उपरोक्त|इनमें|above|these|(?<![\w\u0900-\u097f])[\(\[]?[a-dA-D][\)\]]?\s*(?:और|तथा|एवं|and|&)\s*[\(\[]?[a-dA-D](?![\w\u0900-\u097f])')
JUNK = re.compile(r'YCT|प्रकाशक|प्रिय छात्र|टिप्पणी:|Note:|दी गई (?:कुंजी|उत्तर)|आयोग ने|विकल्पों में.{0,20}(?:नहीं|ग़लत|त्रुटि)|प्रश्न (?:ग़लत|त्रुटिपूर्ण)|�')
DEV = re.compile(r'[\u0900-\u097f]')
# स्रोत की अपनी परीक्षा या कुंजी की बात, जो दूसरी परीक्षा में बेमेल लगे
META = re.compile(r'कुंजी|यही प्रश्न|आया था|भी आ चुका|में भी आ|GK खंड|पूछा (?:गया|जा)|परीक्षा में|कहीं-कहीं|होमगार्ड\s*20\d\d|answer key|this question', re.I)


def exact(s):
    """canon के साथ वे चीज़ें भी जो वह छोड़ देता है: दशमलव वाली संख्याएँ, घात/पाद और गणित-चिह्न"""
    s = str(s or '')
    return (canon(s), tuple(re.findall(r'\d+(?:\.\d+)?', unicodedata.normalize('NFKC', s))),
            tuple(re.findall(r'[⁰-₟²³¹]', s)), str(signs(s)))


def views(r):
    """(भाषा, प्रश्न-कुंजी, विकल्प-क्रम) — जिस भाषा में प्रश्न और विकल्प दोनों हों"""
    for lang, qk, ok in (('hi', 'q', 'o'), ('en', 'qe', 'oe')):
        q, o = r.get(qk), r.get(ok)
        if q and o and 0 <= r['a'] < len(o):
            co = [exact(z) for z in o]
            if len(set(co)) == len(co) and canon(q):
                yield lang, (lang, exact(q), tuple(sorted(co)), co[r['a']]), co


def usable(x):
    return bool(x) and not DOUBT.search(x) and not JUNK.search(x) and not META.search(x) and (HAS_107 or not re.search('107व[ाे]', x))


def order_safe(x, r, src_order, order):
    if src_order == order:
        return True
    return not LETTER.search(x) and not any(POSITIONAL.search(str(z)) for z in (r.get('o') or []) + (r.get('oe') or []))


def extra_numbers(x, r):
    """व्याख्या की वे संख्याएँ जो प्रश्न और सही उत्तर में नहीं"""
    base = ' '.join(str(r.get(k) or '') for k in ('q', 'qe'))
    for k in ('o', 'oe'):
        if r.get(k):
            base += ' ' + str(r[k][r['a']])
    return set(words(x)[1]) - set(words(base)[1])


def clash(texts, r):
    """दो स्रोत टकराते हैं: दोनों में अपनी-अपनी ऐसी संख्या जो दूसरे में नहीं (वर्ष, मान)।
    गणित/तर्क में हल के तरीके अलग हो सकते हैं, इसलिए वहाँ केवल तब जब कोई हल सही उत्तर तक न पहुँचे।"""
    if r['_s'] in ('maths', 'reasoning'):
        ans = words(str((r.get('o') or r.get('oe'))[r['a']]))[1]
        return bool(ans) and any(not set(ans) <= set(words(t)[1]) for t in texts) and len(texts) > 1
    nums = [extra_numbers(t, r) for t in texts]
    return any(a - b and b - a for i, a in enumerate(nums) for b in nums[i + 1:])


def better(c):
    """पहले ऐप की व्याख्या, फिर English साथ वाली, फिर ज़्यादा भरी"""
    return (c['app'], bool(c['xe']), min(c['new'], 40), -len(c['x']), c['id'])


def load_rows():
    rows = []
    for p in sorted(glob.glob(os.path.join(PACK, '*', 'q', '*', '*.json.gz'))):
        parts = p.split(os.sep)
        for r in read(p):
            r['_e'], r['_s'] = parts[-4], parts[-2]
            rows.append(r)
    return rows


def bank_rows(folder):
    for p in sorted(glob.glob(os.path.join(folder, '*.jsonl.gz'))):
        with gzip.open(p, 'rt', encoding='utf-8') as f:
            for ln in f:
                b = json.loads(ln)
                o = [b[f'विकल्प {z}'] for z in 'abcde' if b.get(f'विकल्प {z}')]
                fact = (b.get('तथ्य-वाक्य') or '').strip()
                if len(fact) >= 15 and '…' not in fact and b.get('उत्तर') in tuple('abcde') and DEV.search(fact):
                    a = 'abcde'.index(b['उत्तर'])
                    if a < len(o):
                        yield {'id': b['Q_ID'], 'q': b.get('प्रश्न'), 'qe': b.get('Question (English)'), 'o': o, 'oe': o if b.get('Question (English)') and not any(DEV.search(z) for z in o) else None, 'a': a, 'x': fact}


def build(rows, bank):
    index = collections.defaultdict(list)
    for app, source in ((True, rows), (False, bank)):
        for r in source:
            if not usable((r.get('x') or '').strip()) or (app and kind(r)[0] != 'ok'):
                continue
            for lang, k, order in views(r):
                index[k].append((app, r, order))
    out, conflicts, c = {}, [], collections.Counter()
    for r in rows:
        now = kind(r)[0]
        if now == 'ok':
            continue
        found = {}
        for lang, k, order in views(r):
            for app, s, src_order in index.get(k, ()):
                if s['id'] == r['id'] or (app and (s.get('img') or r.get('img')) and s.get('img') != r.get('img')):
                    continue
                x = s['x'].strip()
                xe = (s.get('xe') or '').strip()
                if not usable(x) or not order_safe(x, r, src_order, order):
                    continue
                old_x = (r.get('x') or '').strip()
                # "कथन 2 गलत" बताने वाली व्याख्या के बदले ऐसी न आए जो कथन का नंबर ही न बताए
                if re.search(r'कथन\s*\(?[0-9IVX]|[Ss]tatement\s*[0-9IVX]', old_x) and not re.search(r'कथन\s*\(?[0-9IVX]|[Ss]tatement\s*[0-9IVX]', x):
                    continue
                if not app and old_x and len(x) <= len(old_x):  # बैंक का वाक्य पुराने से छोटा हो तो लाभ नहीं
                    continue
                k_, new = kind(r, x)
                # दोहराव हटाकर वैसी ही पतली पंक्ति न आए: बदलने के लिए (और बैंक से) कम से कम तीन नए शब्द या हल
                if k_ != 'ok' or ((now == 'rep' or not app) and len(new) == 2):
                    continue
                if xe and (DEV.search(xe) and not DEV.search(r.get('qe') or '') or not usable(xe) or not order_safe(xe, r, src_order, order)):
                    xe = ''
                n = 40 if new and new[0].startswith('=') else len(new)
                found.setdefault(norm(x), {'id': s['id'], 'x': x, 'xe': xe, 'app': app, 'new': n, 'order': src_order == order})
        if not found:
            c[r['_e'], now, 'बाकी'] += 1
            continue
        cands = sorted(found.values(), key=better, reverse=True)
        if clash([z['x'] for z in cands], r):
            conflicts.append((r['id'], r['_e'], r['_s'], [(z['id'], z['x']) for z in cands[:3]]))
            c[r['_e'], now, 'टकराव'] += 1
            continue
        best = cands[0]
        old = (r.get('x') or '').strip()
        xe = best['xe'] if not (r.get('xe') or '').strip() or (kind(r, r['xe'])[0] != 'ok' and best['xe']) else ''
        out[r['id']] = {'k': key(r), 'old': digest(old), 'x': best['x'], **({'xe': xe, 'olde': digest((r.get('xe') or '').strip())} if xe else {}),
                        'o': digest(json.dumps(r.get('o') or r.get('oe'), ensure_ascii=False)), 'src': best['id']}
        c[r['_e'], now, 'ऐप' if best['app'] else 'बैंक'] += 1
    return out, conflicts, c


def digest(s):
    return hashlib.sha1(s.encode('utf-8')).hexdigest()[:12]


def main(bank):
    rows = load_rows()
    out, conflicts, c = build(rows, list(bank_rows(bank)))
    write(os.path.join(ROOT, 'content', 'fixes', 'explanations_copy.json.gz'), out)
    with open(os.path.join(ROOT, 'content', 'fixes', 'explanations_copy_conflicts.tsv'), 'w', encoding='utf-8') as f:
        f.write('प्रश्न ID\tपरीक्षा\tविषय\tस्रोत 1\tव्याख्या 1\tस्रोत 2\tव्याख्या 2\n')
        for i, e, s, cands in conflicts:
            f.write('\t'.join([i, e, s] + [' '.join(str(v).split()) for z in cands[:2] for v in z]) + '\n')
    tot = collections.Counter()
    for (e, now, how), n in c.items():
        tot[now, how] += n
    print('भरेंगी:', len(out), '| टकराव (नहीं भरीं):', len(conflicts), '|', dict(sorted(tot.items())))


if __name__ == '__main__':
    main(sys.argv[1])
