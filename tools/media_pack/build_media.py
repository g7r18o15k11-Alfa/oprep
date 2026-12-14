#!/usr/bin/env python3
"""टॉपिक-वार वन-लाइनर ऑडियो/वीडियो का Hosting-पैक + catalog.json बनाना (दोबारा चलाने लायक)।

फ़ाइल-नाम नियम (निदेशक की बनाई फ़ाइलें): "<अध्याय>.<क्रम> <टॉपिक> - वन-लाइनर.mp3|.mp4" (+ वैकल्पिक "- MCQ.mp4")
जीव विज्ञान: "1.3" → सिपाही का टॉपिक `bio-1-3`। अन्य विषय के लिए --subject (जैसे chem) पर उसका उपसर्ग।
उपयोग:
  python3 tools/media_pack/build_media.py --src /mnt/project-files/audio_sample --out /tmp/media_pack [--subject bio] [--exam sipahi] [--video-from DIR]
  --video-from : छोटे (720p) वीडियो वाला फ़ोल्डर; न दें तो --src के मूल (HD) वीडियो जाएँगे (बड़े, ≈34 MB/टॉपिक)।
आउटपुट: <out>/catalog.json, <out>/audio/*.mp3, <out>/video/*.mp4 (symlink; अपलोड से पहले असली प्रति)।
अपलोड/deploy निदेशक की "हाँ" के बाद ही (tools/master_pack/upload.sh जैसा, site oprep-packs, path media/)।
"""
import argparse, glob, hashlib, json, os, re

ap = argparse.ArgumentParser()
ap.add_argument('--src', required=True)
ap.add_argument('--out', required=True)
ap.add_argument('--subject', default='bio')
ap.add_argument('--exam', default='sipahi')
ap.add_argument('--video-from')
a = ap.parse_args()

def sha(p):
    h = hashlib.sha256()
    with open(p, 'rb') as f:
        for b in iter(lambda: f.read(1 << 20), b''):
            h.update(b)
    return h.hexdigest()

pat = re.compile(r'^(\d+)\.(\d+) (.+) - (वन-लाइनर|MCQ)\.(mp3|mp4)$')
files = glob.glob(f'{a.src}/*') + glob.glob(f'{a.src}/{a.subject}/*')
vfiles = glob.glob(f'{a.video_from}/*') + glob.glob(f'{a.video_from}/{a.subject}/*') if a.video_from else []
os.makedirs(f'{a.out}/audio', exist_ok=True)
os.makedirs(f'{a.out}/video', exist_ok=True)
topics = {}

def put(kind, key, path, sub):
    name = f'{key}-{kind}{os.path.splitext(path)[1]}'
    dst = f'{a.out}/{sub}/{name}'
    if os.path.lexists(dst):
        os.remove(dst)
    os.symlink(os.path.abspath(path), dst)
    return {'p': f'{sub}/{name}', 'sha': sha(path), 'b': os.path.getsize(path)}

for f in sorted(set(files)):
    m = pat.match(os.path.basename(f))
    if not m:
        continue
    ch, n, _title, what, ext = m.groups()
    key = f'{a.subject}-{ch}-{n}'
    ent = topics.setdefault(f'{a.exam}/{key}', {})
    if what == 'वन-लाइनर' and ext == 'mp3':
        ent['audio'] = put('ol', key, f, 'audio')
    elif ext == 'mp4' and not a.video_from:
        ent['video' if what == 'वन-लाइनर' else 'mcq_video'] = put('ol' if what == 'वन-लाइनर' else 'mcq', key, f, 'video')
for f in sorted(set(vfiles)):
    m = pat.match(os.path.basename(f))
    if m and m[5] == 'mp4':
        key = f'{a.subject}-{m[1]}-{m[2]}'
        ent = topics.setdefault(f'{a.exam}/{key}', {})
        ent['video' if m[4] == 'वन-लाइनर' else 'mcq_video'] = put('ol' if m[4] == 'वन-लाइनर' else 'mcq', key, f, 'video')

cat = {'schema': 1, 'v': 'media-1', 'topics': dict(sorted(topics.items()))}
json.dump(cat, open(f'{a.out}/catalog.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
na = sum('audio' in e for e in topics.values()); nv = sum('video' in e for e in topics.values())
tot = sum(x['b'] for e in topics.values() for x in e.values()) / 1e6
print(f'टॉपिक {len(topics)} · ऑडियो {na} · वीडियो {nv} · कुल {tot:.0f} MB → {a.out}/catalog.json')
