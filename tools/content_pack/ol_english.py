#!/usr/bin/env python3
"""वन-लाइनर की English (`xe`) — बने हुए ऐप-पैक पर, हिंदी पाठ से मिलान करके (ID से नहीं, इसलिए हिंदी बदले तो पुरानी English नहीं लगती)।

  python3 -I tools/content_pack/ol_english.py seed       # दरोगा/सिपाही की पहले से बनी English (exam_oneliners) → भंडार
  python3 -I tools/content_pack/ol_english.py translate [workers] [batch]   # बाकी Gemini (मुफ़्त key, proxy से) — दोबारा चलाना सुरक्षित
  python3 -I tools/content_pack/ol_english.py apply      # भंडार → app/assets/content/*/ol/*.json.gz (केवल xe जोड़ता है)
  python3 -I tools/content_pack/ol_english.py report

भंडार: content/ol_en/en.jsonl {"hi","en","src"}; जाँच में अटके: content/ol_en/failed.jsonl।
हिंदी विषय (व्याकरण/साहित्य) के वन-लाइनर जानबूझकर हिंदी में ही रहते हैं — उनका अनुवाद नहीं।
"★ 2021, मद्य 2022" पूँछ अनुवाद में नहीं जाती; नियम से बदलती है (मद्य → Excise …)।
exam_coverage.py / build.py चलाने के बाद apply दोबारा चलाएँ।"""
import collections, glob, gzip, json, os, re, sys, threading, time, unicodedata, urllib.error, urllib.request
ROOT = os.environ.get('OPREP_ROOT') or os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.environ.get('EXAM_OL_DIR', '/mnt/project-files/exam_oneliners')
DIR = f'{ROOT}/content/ol_en'; STORE = f'{DIR}/en.jsonl'; FAILED = f'{DIR}/failed.jsonl'
EXAMS = ['sipahi', 'ntpc', 'sscgd', 'agniveer', 'daroga']
SKIP = {'hindi'}
MODELS = ['gemini-3.5-flash-lite', 'gemini-3.1-flash-lite']
DEV = re.compile('[\u0900-\u097F]')
TAIL = {'मद्य': 'Excise', 'वन': 'Forest', 'अग्नि': 'Fire', 'होमगार्ड': 'Home Guard', 'पर्यावरण': 'Environment', 'और': 'and'}
DIG = str.maketrans('०१२३४५६७८९', '0123456789')

def split(x):
    i = x.find('★')
    return (x.strip(), '') if i < 0 else (x[:i].strip(), x[i:].strip())
def key(s): return re.sub(r'\s+', ' ', unicodedata.normalize('NFC', s)).strip()
def tail_en(t): return re.sub('[\u0900-\u097F]+', lambda m: TAIL[m.group(0)], t)
def files(ex): return sorted(glob.glob(f'{ROOT}/app/assets/content/{ex}/ol/*.gz'))
def rd(p): return json.loads(gzip.open(p).read())
def store():
    D = {}
    if os.path.exists(STORE):
        for l in open(STORE, encoding='utf-8'):
            if l.strip(): o = json.loads(l); D[o['hi']] = o
    return D
def nums(s): return collections.Counter(re.findall(r'\d+', re.sub(r'(?<=\d),(?=\d)', '', s.translate(DIG))))
SUP = re.compile('[⁰¹²³⁴⁵⁶⁷⁸⁹⁻⁺₀₁₂₃₄₅₆₇₈₉°√π₹]')
def ok(hi, en):
    """गड़बड़ का नाम, ठीक हो तो None"""
    if not en.strip() or DEV.search(en): return 'देवनागरी/ख़ाली'
    if re.search(r'\$|\\[a-z]|OL:|\bnull\b', en): return 'निशान'
    if nums(re.sub('(?<=[\u0900-\u097F])0', '', hi)) - nums(en): return 'अंक'
    if collections.Counter(SUP.findall(hi)) - collections.Counter(SUP.findall(en)) : return 'सुपरस्क्रिप्ट'
    if hi.count('→') != en.count('→'): return 'तीर'
    if 'करोड़' in hi and 'crore' not in en.lower(): return 'करोड़'
    if re.search(r'\d\s*लाख', hi) and 'lakh' not in en.lower(): return 'लाख'
    if 'नहीं' in hi and not re.search(r"\b(no|not|never|cannot|none|without|neither|nor|non|un\w+|in\w+|except|false|lacks?|absent|nothing)\b|n't", en.lower()): return 'नहीं'
    if len(hi) > 60 and len(en) < .45 * len(hi): return 'छोटा'
    return None

def pending():
    D = store(); out = collections.OrderedDict()
    for ex in EXAMS:
        for f in files(ex):
            for r in rd(f):
                if r.get('xe') or r['s'] in SKIP: continue
                h = key(split(r['x'])[0])
                if h and h not in D and h not in out: out[h] = (ex, r['s'])
    return out

def seed():
    D = store(); n = 0
    for p in glob.glob(f'{SRC}/*/*.oprep.json'):
        for st in json.load(open(p, encoding='utf-8')).get('subtopics', []):
            for it in st['items']:
                h = key(it.get('hi') or ''); e = (it.get('en') or '').strip()
                if h and e and h not in D: D[h] = {'hi': h, 'en': e, 'src': 'exam_oneliners'}; n += 1
    want = {key(split(r['x'])[0]) for ex in EXAMS for f in files(ex) for r in rd(f) if not r.get('xe')}
    D = {h: o for h, o in D.items() if h in want}
    os.makedirs(DIR, exist_ok=True); save(D); print('भंडार', len(D))

def save(D):
    with open(STORE + '.tmp', 'w', encoding='utf-8') as f:
        for h in sorted(D): f.write(json.dumps(D[h], ensure_ascii=False) + '\n')
    os.replace(STORE + '.tmp', STORE)

def translate(W=4, B=50):
    style = open(f'{SRC}/translate_dar/STYLE_EN.md', encoding='utf-8').read()
    sysm = style + ('\n\nExtra rules for these one-line exam facts (Bihar Police Constable, Railway NTPC, SSC GD, Agniveer):\n'
        '- Some units are "question? → answer". Keep exactly one "→" for each "→" in the Hindi, question before it, answer after it. Keep " — " where the Hindi has it.\n'
        '- If the Hindi already gives an English term in brackets, use that term once; do not repeat it.\n'
        '- Plain simple English for school-level students.\n'
        '- The unit gives "s" (subject) only as context.\n'
        'You receive a JSON array of units {id, s, hi}. Return ONLY a JSON array of {id, en}, one per unit, same order, same ids. Translate every unit completely.')
    P = list(pending().items()); D = store(); L = threading.Lock(); dead = {}; bad = {}; tries = collections.Counter()
    print('बाकी', len(P), flush=True)
    Q = collections.deque(P[i:i + B] for i in range(0, len(P), B)); calls = collections.Counter(); last = [0.0]
    def call(batch):
        body = json.dumps({'systemInstruction': {'parts': [{'text': sysm}]},
            'contents': [{'role': 'user', 'parts': [{'text': json.dumps([{'id': str(i), 's': s, 'hi': h} for i, (h, (_, s)) in enumerate(batch)], ensure_ascii=False)}]}],
            'generationConfig': {'temperature': 0.2, 'responseMimeType': 'application/json', 'responseSchema': {'type': 'ARRAY', 'items': {'type': 'OBJECT',
                'properties': {'id': {'type': 'STRING'}, 'en': {'type': 'STRING'}}, 'required': ['id', 'en']}}}}).encode()
        for a in range(10):
            m = next((m for m in MODELS if m not in dead), None)
            if not m: return None
            with L:
                wait = max(0, last[0] + 4.2 - time.time()); last[0] = time.time() + wait
            time.sleep(wait)
            try:
                rq = urllib.request.Request(f'https://generativelanguage.googleapis.com/v1beta/models/{m}:generateContent', body, {'Content-Type': 'application/json', 'x-goog-api-key': 'dummy'})
                d = json.load(urllib.request.urlopen(rq, timeout=180)); calls[m] += 1
                return {r['id']: r['en'] for r in json.loads(d['candidates'][0]['content']['parts'][0]['text'])}
            except urllib.error.HTTPError as e:
                msg = e.read().decode('utf-8', 'ignore')
                if e.code == 429 and 'per day' in msg.lower(): dead[m] = 1; print('दैनिक सीमा', m, dict(calls), flush=True); continue
                calls[f'e{e.code}'] += 1; time.sleep(min(60, 6 * 2 ** min(a, 3)))
            except Exception as e:
                calls[type(e).__name__] += 1; time.sleep(6)
        return {}
    def work():
        while True:
            with L:
                if not Q: return
                b = Q.popleft()
            got = call(b)
            if got is None: return
            with L:
                again = []
                for i, (h, m) in enumerate(b):
                    e = re.sub(r'\s+', ' ', got.get(str(i), '')).strip(); why = ok(h, e) if e else 'नहीं आया'
                    if why is None: D[h] = {'hi': h, 'en': e, 'src': 'gemini-lite'}; bad.pop(h, None)
                    else:
                        bad[h] = {'hi': h, 'en': e, 'why': why, 'ex': m[0], 's': m[1]}; tries[h] += 1
                        if tries[h] < 3: again.append((h, m))
                if again: Q.append(again)
                save(D)
                with open(FAILED, 'w', encoding='utf-8') as f:
                    for o in bad.values(): f.write(json.dumps(o, ensure_ascii=False) + '\n')
                print(time.strftime('%H:%M:%S'), 'भंडार', len(D), 'अटके', len(bad), 'क़तार', len(Q), dict(calls), flush=True)
    T = [threading.Thread(target=work) for _ in range(W)]
    [t.start() for t in T]; [t.join() for t in T]; print('समाप्त', len(D), 'अटके', len(bad), dict(calls))

def apply():
    D = store()
    for ex in EXAMS:
        n = add = 0
        for p in files(ex):
            L = rd(p); ch = 0
            for r in L:
                n += 1
                if r.get('xe'): continue
                b, t = split(r['x']); o = D.get(key(b))
                if o:
                    new = collections.OrderedDict()
                    for k, v in r.items():
                        new[k] = v
                        if k == 'x': new['xe'] = (o['en'] + (' ' + tail_en(t) if t else '')).strip()
                    r.clear(); r.update(new); ch += 1
            if ch:
                raw = json.dumps(L, ensure_ascii=False, separators=(',', ':')).encode()
                with open(p, 'wb') as f:
                    with gzip.GzipFile(fileobj=f, mode='wb', compresslevel=9, mtime=0, filename='') as g: g.write(raw)
            add += ch
        print(ex, n, 'नई English', add)
    report()

def report():
    for ex in EXAMS:
        c = collections.Counter()
        for p in files(ex):
            for r in rd(p): c['सब'] += 1; c['English' if r.get('xe') else ('हिंदी-विषय' if r['s'] in SKIP else 'बाकी')] += 1
        print(ex, dict(c))

if __name__ == '__main__':
    cmd = sys.argv[1]; a = [int(x) for x in sys.argv[2:]]
    {'seed': seed, 'translate': translate, 'apply': apply, 'report': report}[cmd](*a)
