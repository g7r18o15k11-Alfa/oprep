#!/usr/bin/env python3
"""content/sipahi/notes/*.md के जो नोट ऐप के पैक में नहीं हैं, उन्हें पैक करता है (दोबारा चलाने पर 0 बदलाव)।

25 दिसं 2026: Drive पर 14 और 24 दिसं को आईं 81 Student-Mobile PDF (गणित 30, विज्ञान 50, हिंदी 1) के नोट ऐप में नहीं थे।
PDF से पाठ निकालने के औज़ार: /mnt/project-files/oprep_redesign/sipahi_pdf_notes/ (pdfsrc*.py, mkmd.py, writemd.py)।
पहले से पैक में मौजूद नोट को यह नहीं छूता; केवल content/fixes/sipahi_pdf_notes.json वाले 78 टॉपिक देखता है (3 PDF दूसरे भाग के रूप में जुड़ीं)। English न हो तो ऐप साफ़ बताता है।
"""
import json, os, re, sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from add_study_notes import CONTENT, ROOT, read, write  # noqa: E402

SRC = os.path.join(ROOT, 'content', 'sipahi', 'notes')


def main():
    ids = json.load(open(os.path.join(ROOT, 'content', 'fixes', 'sipahi_pdf_notes.json'), encoding='utf-8'))
    mp = os.path.join(CONTENT, 'sipahi', 'manifest.json.gz')
    man = read(mp)
    nodes = {t['id']: t for s in man['subjects'] for c in s['chapters'] for t in c['topics']}
    changed = 0
    for tid in ids:
        text = open(os.path.join(SRC, f'{tid}.md'), encoding='utf-8').read()
        head, md = re.match(r'---\n(.*?)\n---\n\n?(.*)$', text, re.S).groups()
        out = os.path.join(CONTENT, 'sipahi', 'notes', f'{tid}.json.gz')
        new = {'topic': tid, 'title': nodes[tid]['hi'], 'kind': 'alfa', 'source': re.search(r'^source: (.*)$', head, re.M)[1], 'md': md}
        old = read(out) if os.path.exists(out) else {}
        if old.get('md') == md:  # हिंदी वही है तो जुड़ी English बनी रहे
            new.update({k: old[k] for k in ('md_en', 'title_en') if k in old})
        changed += write(out, new)
        nodes[tid]['notes'] = True
    man['counts']['notes'] = sum(1 for t in nodes.values() if t.get('notes'))
    print('नोट', len(ids), 'बदले', changed, 'manifest', write(mp, man), man['counts'])


if __name__ == '__main__':
    main()
