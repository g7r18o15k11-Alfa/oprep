#!/usr/bin/env python3
"""manifest के छूटे खाने भरता है: नोट्स का जोड़, English नाम, PDF से आई टूटी वर्तनी।

content/fixes/<exam>_topic_mt.json  {पैक-टॉपिक: मास्टर टॉपिक-कोड}  जिस टॉपिक में अपना नोट नहीं, वहाँ NCERT मास्टर नोट
content/fixes/names_en.json         {हिंदी नाम: English नाम}       अध्याय/टॉपिक के English नाम (केवल ख़ाली खाने)
चलाना: python3 -I tools/content_pack/apply_manifest.py   (exam_coverage.py के बाद; दोबारा चलाने पर 0 बदलाव)
"""
import collections, glob, gzip, io, json, os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
ASSETS = os.path.join(ROOT, 'app', 'assets')
FIX = os.path.join(ROOT, 'content', 'fixes')
SPELL = {'बहु लक': 'बहुलक', 'बहु व्रीहि': 'बहुव्रीहि', 'निर्दे शांक': 'निर्देशांक'}


def read(p):
    with gzip.open(p, 'rt', encoding='utf-8') as f:
        return json.load(f)


def write(p, d):
    buf = io.BytesIO()
    with gzip.GzipFile(filename='', fileobj=buf, mode='wb', compresslevel=9, mtime=0) as g:
        g.write(json.dumps(d, ensure_ascii=False, separators=(',', ':')).encode('utf-8'))
    with open(p, 'wb') as f:
        f.write(buf.getvalue())


def load(name):
    p = os.path.join(FIX, name)
    return json.load(open(p, encoding='utf-8')) if os.path.exists(p) else {}


def devanagari(s):
    return any('\u0900' <= ch <= '\u097f' for ch in s or '')


def main():
    tree = read(os.path.join(ASSETS, 'master', 'tree.json.gz'))
    kinds = {t['code']: {n['k'] for n in t.get('nt') or []} for s in tree['subjects'] for c in s['chapters'] for t in c['topics']}
    names = load('names_en.json')
    subj = {s['hi']: s['en'] for s in tree['subjects']}
    for p in sorted(glob.glob(os.path.join(ASSETS, 'content', '*', 'manifest.json.gz'))):
        exam, man, c = p.split(os.sep)[-2], read(p), collections.Counter()
        links = load(f'{exam}_topic_mt.json')
        for s in man['subjects']:
            for ch in s['chapters']:
                for node in [ch, *ch['topics']]:
                    for a, b in SPELL.items():
                        if a in node['hi']:
                            node['hi'] = node['hi'].replace(a, b)
                            c['वर्तनी'] += 1
                    if not node.get('en') or devanagari(node['en']):
                        head, _, tail = node['hi'].rpartition(' · ')  # "इतिहास · प्राचीन भारत"
                        en = names.get(node['hi']) or (tail in names and head in subj and f'{subj[head]} · {names[tail]}') or None
                        if not en and not devanagari(node['hi']):
                            en = node['hi']
                        if en and en != node.get('en'):
                            node['en'] = en
                            c['English नाम'] += 1
                        elif not en:
                            c['English नाम बाकी'] += 1
                for t in ch['topics']:
                    mt = links.get(t['id'])
                    if mt and not t.get('notes') and not t.get('nk'):
                        assert 'ncert' in kinds[mt], mt
                        t['mt'], t['nk'] = mt, ['ncert']
                        c['नोट्स जुड़े'] += 1
        if set(c) - {'English नाम बाकी'}:
            man['counts']['master_notes'] = sum(1 for s in man['subjects'] for ch in s['chapters'] for t in ch['topics'] if t.get('nk'))
            write(p, man)
        print(exam, dict(c))


if __name__ == '__main__':
    main()
