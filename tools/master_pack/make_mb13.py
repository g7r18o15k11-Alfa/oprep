#!/usr/bin/env python3
"""मास्टर पैक mb12.3 → mb13: 107वाँ संविधान संशोधन, जगह पर ही (build.py से पूरा पैक दोबारा नहीं बनता; उससे प्रश्न घटते हैं)।

उपयोग: python3 -I tools/master_pack/make_mb13.py <backup out_packs (mb12.1)> <आउट-फ़ोल्डर> [107-पैकेज का फ़ोल्डर]
backup: Drive "Master Study Bank/99 — workspace बैकअप (6 दिसं 2026)/packs.part00-02" जोड़कर खोलें।

1. mb12.3 दोबारा बनाता है (backup + ऐप के tree/catalog + 201 ALFA + 209 NCERT नोट) और हर फ़ाइल का sha256 catalog से मिलाता है।
2. apply107.py --dir + अध्ययन-बैंक v1.4 के वे 2 तथ्य जो पैक में पुराने थे + ताज़ा रेपो दर (apply_rates.py)।
   फिर ऐप के पैक वाले प्रश्न-फ़ैसले (master_questions.py)।
3. <आउट>/full = पूरा mb13; <आउट>/changed = केवल बदली फ़ाइलें + catalog.json (tools/hosting/bump_master_version.py के लिए)।
4. ऐप में साथ जाने वाली प्रति (app/assets/master) की बदली फ़ाइलें और catalog।
चढ़ाना इसमें नहीं है: Hosting और APK दोनों निदेशक की हाँ पर, एक साथ।
"""
import gzip, hashlib, io, json, os, re, shutil, subprocess, sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'content_pack'))
from apply_rates import rules  # noqa: E402
from tidy_powers import walk as powers  # noqa: E402
from clean_text import strip_ad  # noqa: E402

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import master_questions  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
BACKUP, OUT = map(os.path.abspath, sys.argv[1:3])
PKG = sys.argv[3] if len(sys.argv) > 3 else '/mnt/project-files/oprep_107_package'
OLD, NEW, BUILT = 'mb12.3', 'mb14', '2026-12-25'  # mb13 (बिना master_en) 25 दिसं को Hosting पर चढ़ चुका
APP = f'{ROOT}/app/assets/master'
FACTS = {  # अध्ययन-बैंक v1.4 (संदिग्ध-जाँच, 16 दिसं)
    'PHY-MOD-04-01-T038': 'परीक्षा-सूचियों में विद्युत (बिजली) की खोज का श्रेय बेंजामिन फ्रैंकलिन को दिया जाता है; वास्तव में फ्रैंकलिन ने (1752) सिद्ध किया कि तड़ित विद्युत ही है और तड़ित-चालक बनाया।',
    'PHY-ELE-02-01-T031': "अभ्रक (माइका) विद्युत का कुचालक है; वैज्ञानिक रूप से यह ऊष्मा का भी कुचालक (ऊष्मा-रोधी) है, पर कुछ परीक्षा-पुस्तकों में 'विद्युत का कुचालक किंतु ऊष्मा का सुचालक' प्रश्न का उत्तर अभ्रक दिया गया है।",
    'ECO-FIN-05-01-T087': 'केंद्रीय बजट सुबह 11 बजे पेश करने की परंपरा 1999 में शुरू हुई।',
}
NCERT_HI = {'ECO-FIN-05', 'POL-BOD-03'}  # हिंदी नोट जो 107 के बाद content/master_notes में सुधरे (बजट 11 बजे: 1999; नीति आयोग के उपाध्यक्ष)


def gz(o):
    b = io.BytesIO()
    with gzip.GzipFile(filename='', fileobj=b, mode='wb', compresslevel=9, mtime=0) as g:
        g.write(json.dumps(o, ensure_ascii=False, separators=(',', ':')).encode('utf-8'))
    return b.getvalue()


def rd(p):
    with gzip.open(p, 'rt', encoding='utf-8') as f:
        return json.load(f)


def put(p, b):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, 'wb') as f:
        f.write(b)


def raw(p):
    with open(p, 'rb') as f:
        return f.read()



def add_english(full, files):
    """content/fixes/master_en.json.gz ({id: [q, o, qe, oe]}): ऐप के पैक में हूबहू उसी प्रश्न और विकल्पों की English।
    हिंदी पाठ ज़रा भी बदला हो तो नहीं लगती।"""
    en, done = rd(f'{ROOT}/content/fixes/master_en.json.gz'), set()
    for p in files:
        if not p.startswith(('subjects/', 'papers/')) or p.endswith('index.json.gz'):
            continue
        d, hit = rd(f'{full}/{p}'), False
        for q in d['q'] if 'q' in d else d['questions']:
            r = en.get(q['id'])
            if r and r[:2] == [q['q'], q['o']]:
                q.setdefault('qe', r[2])
                q['oe'] = r[3]
                done.add(q['id'])
                hit = True
        if hit:
            put(f'{full}/{p}', gz(d))
    return f'{len(done)} प्रश्न, पाठ बदला {len(en) - len(done)}'


RUPEE = re.compile(r"(?:`\s*)+(?=\.?\d|_|(?:में|लाख|करोड़|[xyzKP])(?![\wऀ-ॿ'’`]))")


def rupee(full, files):
    """पुस्तकों के पुराने फ़ॉन्ट का "`" = ₹ ("` 1,600", "(` में)"); उद्धरण वाला "`" और चिह्न-बदलो वाले प्रश्न जस के तस"""
    n = 0

    def walk(v):
        nonlocal n
        if isinstance(v, str):
            new = v if "‘`’" in v else RUPEE.sub('₹', v)
            n += new != v
            return new
        if isinstance(v, list):
            return [walk(a) for a in v]
        return {k: walk(a) for k, a in v.items()} if isinstance(v, dict) else v

    for p in files:
        if p.startswith(('subjects/', 'papers/')) and not p.endswith('index.json.gz'):
            d, was = rd(f'{full}/{p}'), n
            d = walk(d)
            if n != was:
                put(f'{full}/{p}', gz(d))
    return n


def app_notes(full):
    """सिपाही के ALFA नोट: ऐप के पैक का सुधरा हिंदी पाठ और English (मास्टर की प्रति 20 दिसं की थी, केवल हिंदी)"""
    tmp, c = f'{OUT}/_alfa', 0
    subprocess.run([sys.executable, '-I', f'{ROOT}/tools/master_pack/link_sipahi_notes.py', tmp], check=True, stdout=subprocess.DEVNULL)
    names = sorted(os.listdir(f'{full}/notes/alfa'))
    assert names == sorted(os.listdir(f'{tmp}/notes/alfa'))
    for fn in names:
        old, new = rd(f'{full}/notes/alfa/{fn}'), rd(f'{tmp}/notes/alfa/{fn}')
        assert new.get('md_en') and all(old[k] == new[k] for k in ('id', 'codes', 'title')), fn
        c += old['md'] != new['md']
        shutil.copyfile(f'{tmp}/notes/alfa/{fn}', f'{full}/notes/alfa/{fn}')
    shutil.rmtree(tmp)
    return f'{len(names)} English सहित, हिंदी सुधरी {c}'


def main():
    shutil.rmtree(OUT, ignore_errors=True)
    full, tmp = f'{OUT}/full', f'{OUT}/_src'
    subprocess.run(f'mkdir -p "{tmp}" && git -C "{ROOT}" archive 5caf2a9 app/assets/master app/assets/content/sipahi/notes content/master_notes '
                   f'content/sipahi/_topic_links tools/master_pack | tar x -C "{tmp}"', shell=True, check=True)
    shutil.copytree(BACKUP, full)
    for junk in ('build_report.json', 'VALIDATION.md'):
        if os.path.exists(f'{full}/{junk}'):
            os.remove(f'{full}/{junk}')
    subprocess.run([sys.executable, '-I', f'{tmp}/tools/master_pack/link_sipahi_notes.py', f'{tmp}/alfa'], check=True)
    shutil.copytree(f'{tmp}/alfa/notes', f'{full}/notes', dirs_exist_ok=True)
    shutil.copytree(f'{tmp}/app/assets/master', full, dirs_exist_ok=True)
    os.remove(f'{full}/starter.json')
    nd = f'{tmp}/content/master_notes'
    for fn in sorted(os.listdir(f'{nd}/ncert')):
        code, md = fn[:-3], raw(f'{nd}/ncert/{fn}').decode('utf-8')
        r = {'id': f'ncert-{code}', 'kind': 'ncert', 'codes': [code], 'title': (re.match(r'#\s*(.+)', md) or [None, code])[1], 'lang': 'hi', 'md': md}
        if os.path.exists(f'{nd}/ncert_en/{fn}'):
            r['md_en'] = raw(f'{nd}/ncert_en/{fn}').decode('utf-8')
        put(f'{full}/notes/ncert/ncert-{code}.json.gz', gz(r))
    shutil.rmtree(tmp)
    cat = json.loads(raw(f'{full}/catalog.json'))
    assert cat['v'] == OLD
    bad = [p for p, m in cat['files'].items() if not os.path.exists(f'{full}/{p}') or hashlib.sha256(raw(f'{full}/{p}')).hexdigest() != m['sha256']]
    if bad:
        sys.exit(f'रुका: {OLD} हूबहू नहीं बना, {len(bad)} फ़ाइलें अलग: {bad[:5]}')
    print(f'{OLD}: {len(cat["files"])} फ़ाइलें हूबहू')

    subprocess.run([sys.executable, '-I', f'{PKG}/tools/apply107.py', '--dir', full, '--log', f'{OUT}/log107.json'], check=True)
    # apply107 --dir नोट-JSON में केवल हिंदी "md" छूता है; English उसी शाखा के सुधरे content/master_notes से (run_all.sh के बाद)
    for p in cat['files']:
        if p.startswith('notes/ncert/'):
            d = rd(f'{full}/{p}')
            code = d['codes'][0]
            hi = raw(f'{ROOT}/content/master_notes/ncert/{code}.md').decode('utf-8')
            assert (d['md'] != hi) == (code in NCERT_HI), f'{code}: हिंदी नोट स्रोत से अलग'
            en = raw(f'{ROOT}/content/master_notes/ncert_en/{code}.md').decode('utf-8')
            if (d['md'], d.get('md_en')) != (hi, en):
                d.update(md=hi, md_en=en)
                put(f'{full}/{p}', gz(d))
    left = dict(FACTS)
    for p in cat['files']:
        if not p.startswith(('subjects/PHY/', 'subjects/ECO/')):
            continue
        d, hit = rd(f'{full}/{p}'), False
        for t in d['f']:
            if t['id'] in left:
                t['x'], hit = left.pop(t['id']), True
        if hit:
            put(f'{full}/{p}', gz(d))
    assert not left, left

    # व्याख्या में चिपका विज्ञापन हटाना (सब विषय);
    # रेपो, SDF, MSF और बैंक दर की ताज़ा दरें: ऐप के पैक वाले ही नियम (content/fixes/rates_*.json); असली पेपर के प्रश्न जस के तस
    fix, question, _, n = rules()
    for p in cat['files']:
        if not p.startswith(('subjects/', 'notes/alfa/')):
            continue
        d = rd(f'{full}/{p}')
        for q in d.get('q', ()):
            for k in ('x', 'xe'):
                if q.get(k) and strip_ad(q[k]) != q[k]:
                    q[k] = strip_ad(q[k])
                    n['विज्ञापन/शीर्षक'] += 1
        new = {**d, 'q': [question(q) for q in d['q']], 'f': fix(d['f'])} if 'q' in d else {**d, 'md': fix(d['md']).replace('**J**\n\n**K ⁻ ¹ mol ¹**', '**J K⁻¹ mol⁻¹**')}
        new = powers(new)[0]  # "10 ⁻ ²³" → "10⁻²³", "⁺ H" → "H⁺"
        if new != rd(f'{full}/{p}'):
            put(f'{full}/{p}', gz(new))
    print('दरें और विज्ञापन:', dict(n))
    print('प्रश्न-फ़ैसले:', master_questions.apply(full, list(cat['files']), rd, lambda p, d: put(f'{full}/{p}', gz(d))))
    print('मिली English:', add_english(full, cat['files']))
    print('` से ₹:', rupee(full, cat['files']), 'पाठ')

    print('सिपाही नोट:', app_notes(full))

    changed = []
    for p, m in cat['files'].items():
        b = raw(f'{full}/{p}')
        h = hashlib.sha256(b).hexdigest()
        if h != m['sha256']:
            changed.append(p)
            cat['files'][p] = {'bytes': len(b), 'sha256': h}
    for pk in cat['packs'].values():
        pk['bytes'] = sum(cat['files'][p]['bytes'] for p in pk['files'])
    cat.update(v=NEW, built=BUILT)
    cb = json.dumps(cat, ensure_ascii=False, separators=(',', ':')).encode('utf-8')
    put(f'{full}/catalog.json', cb)
    put(f'{OUT}/changed/catalog.json', cb)
    for p in changed:
        put(f'{OUT}/changed/{p}', raw(f'{full}/{p}'))
    put(f'{APP}/catalog.json', cb)
    app = [p for p in changed if os.path.exists(f'{APP}/{p}')]
    for p in app:
        put(f'{APP}/{p}', raw(f'{full}/{p}'))
    print(f'{NEW}: बदली फ़ाइलें {len(changed)} (ऐप की प्रति में {len(app)}), कुल {len(cat["files"])}')


if __name__ == '__main__':
    main()
