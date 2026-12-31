#!/usr/bin/env python3
"""जनरेटर-डेटा → Hosting-पैक: एक-एक JSON gzip (compact) + manifest.json (sha256)।
उपयोग: pack_data.py <papergen_app/web/www/data> <आउटपुट-फ़ोल्डर>
अपलोड (निदेशक की हाँ के बाद): आउटपुट-फ़ोल्डर की सामग्री → Firebase Hosting site oprep-packs, पथ /papergen/ ।
study.json ऐप में नहीं चाहिए (सब्जेक्टिव प्रश्न OPrep में नहीं)।"""
import gzip, hashlib, json, os, sys, time

src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
files = {}
names = sorted(f for f in os.listdir(src) if f.endswith('.json') and f != 'study.json')
for f in names:
    raw = json.dumps(json.load(open(os.path.join(src, f), encoding='utf-8')), ensure_ascii=False, separators=(',', ':')).encode()
    gz = gzip.compress(raw, 9, mtime=0)
    name = f + '.gz'
    open(os.path.join(out, name), 'wb').write(gz)
    files[name] = {'sha256': hashlib.sha256(gz).hexdigest(), 'size': len(gz)}
meta = json.load(open(os.path.join(src, 'meta.json'), encoding='utf-8'))
man = {'schema': 1, 'version': meta.get('built', '') + '-' + time.strftime('%Y%m%d%H%M'), 'files': files}
json.dump(man, open(os.path.join(out, 'manifest.json'), 'w'), indent=1)
tot = sum(v['size'] for v in files.values())
print(f'{len(files)} फ़ाइलें, gzip कुल {tot/1e6:.1f} MB  → {out}')
