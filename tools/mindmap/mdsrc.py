"""app के सुधरे NCERT नोट (content/master_notes/ncert[_en]/*.md) → खंड/ब्लॉक, ताकि JSON पर ताज़ा पाठ चढ़े।"""
import re
def cells(l):
    l=l.strip()
    if l.startswith('|'): l=l[1:]
    if l.endswith('|') and not l.endswith('\\|'): l=l[:-1]
    return [c.replace('\\|','|').strip() for c in re.split(r'(?<!\\)\|',l)]
def parse(md):
    secs=[];cur=None;blk=None
    for l in md.split('\n'):
        if l.startswith('## '):
            cur={'h':l[3:].strip(),'blocks':[],'p':[]};secs.append(cur);blk=None;continue
        if cur is None: continue
        s=l.rstrip()
        if not s.strip(): blk=None if blk and blk['t']!='box' else blk; continue
        if s.startswith('|'):
            if blk is None or blk['t']!='table': blk={'t':'table','rows':[]};cur['blocks'].append(blk)
            if re.fullmatch(r'\|[\s:|-]+\|?',s) : continue
            blk['rows'].append(cells(s))
        elif s.startswith('>'):
            if blk is None or blk['t']!='box' : blk={'t':'box','items':[]};cur['blocks'].append(blk)
            blk['items'].append(s[1:].strip())
        elif re.match(r'^\s*[-*] ',s):
            if blk is None or blk['t']!='bullets': blk={'t':'bullets','items':[]};cur['blocks'].append(blk)
            blk['items'].append(re.sub(r'^\s*[-*] ','',s))
        else: cur['p'].append(s); blk=None
    return secs
