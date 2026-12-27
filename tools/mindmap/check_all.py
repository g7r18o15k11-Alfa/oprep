#!/usr/bin/env python3
"""जाँच: मूल नोट का हर शीर्षक, परिचय, बिंदु, तालिका-खाना और बक्सा (हिंदी+English) मैप में ठीक उसी जगह एक बार है; भाषा शुद्ध; कोई आंतरिक कोड नहीं।
उपयोग: check_all.py <oprep_text_en> <www> [ovl_log.json]"""
import json,re,sys,glob,unicodedata,collections
SRC,WWW=sys.argv[1:3]; DEV=re.compile(r'[\u0900-\u0963\u0966-\u097f]')
key=lambda s:re.sub(r'[\s*\\→\->—–⟶]','',unicodedata.normalize('NFKC',s or ''))
src={}
for f in glob.glob(SRC+'/*/*.oprep.json'): d=json.load(open(f)); src[d['key']]=d
sig=collections.defaultdict(list)
for k,d in src.items(): sig[tuple(key(re.sub(r'^\d+\.\s*','',s['h'])) for s in d['sections'])].append(k)
bad=collections.Counter(); ex=[]; n=collections.Counter(); seen=set(); chg=[]
def B(t,*a): bad[t]+=1; ex.append((t,)+a) if bad[t]<=6 else None
def cmp(a,b,w):
    n['पाठ-टुकड़े']+=1
    if key(a)!=key(b): chg.append((w,a,b))
for f in sorted(glob.glob(WWW+'/data/*-*.js')):
    raw=open(f).read(); d=json.loads(raw[9:-3])
    if re.search(r'\b(?:BIO|HIS|GEO|POL|ECO|PHY|CHE)-[A-Z]{3}-\d|fact_id|web_sources|\b[NF]\d{5,}\b|AE-\d',raw): B('कोड',f)
    for t in d['topics']:
        ks=sig.get(tuple(key(s['h']) for s in t['sections']),[])
        if len(ks)!=1 or ks[0] in seen: B('टॉपिक-मेल',t['num'],t['title'],ks); continue
        k=ks[0]; seen.add(k); o=src[k]; n['टॉपिक']+=1
        cmp(o['intro'],t['intro'],k); cmp(o['intro_en'],t['intro_en'],k)
        for f2 in('title_en','note_title_en','intro_en'):
            if DEV.search(t[f2]): B('English में देवनागरी',k,f2,t[f2][:80])
        for si,(a,b) in enumerate(zip(o['sections'],t['sections'])):
            w=(k,si+1); n['उप-टॉपिक']+=1
            cmp(re.sub(r'^\d+\.\s*','',a['h_en']),b['h_en'],w); cmp(a['intro'],b['intro'],w); cmp(a['intro_en'],b['intro_en'],w)
            if len(a['blocks'])!=len(b['blocks']): B('खंड-गिनती',w); continue
            exp=[]
            for bi,(x,y) in enumerate(zip(a['blocks'],b['blocks'])):
                if x['t']!=y['t']: B('खंड-प्रकार',w); continue
                if x['t']=='bullets':
                    if len(x['items'])!=len(y['items']): B('बिंदु-गिनती',w)
                    for ii,(p,q) in enumerate(zip(x['items'],y['items'])):
                        cmp(p['text'],q['text'],w); cmp(p['text_en'],q['text_en'],w); exp.append((bi,ii)); n['बिंदु']+=1
                        if (p['exams'] or [])!=(q.get('exams') or []): chg.append((w,'परीक्षा',str(q.get('exams'))))
                elif x['t']=='table':
                    exp.append((bi,-1)); n['तालिका']+=1
                    if len(x['rows'])!=len(y['rows']): B('पंक्ति-गिनती',w)
                    for u in('cols','cols_en'): [cmp(p,q,w) for p,q in zip(x[u],y[u])]
                    for p,q in zip(x['rows'],y['rows']):
                        for u in('cells','cells_en'):
                            m=len(y['cols'])
                            if len(p[u])>m: p[u]=p[u][:m-1]+['; '.join(p[u][m-1:])]
                            if len(p[u])!=len(q[u]) or len(q[u])!=len(y['cols']): B('खाना-गिनती',w,len(p[u]),len(q[u]),len(y['cols']))
                            [cmp(g,h,w) for g,h in zip(p[u],q[u])]
                else:
                    exp.append((bi,-1)); n['बक्सा']+=1
                    if len(x['items'])!=len(y['items']) or len(x['items_en'])!=len(y['items_en']): B('बक्सा-गिनती',w)
                    for p,q in zip(x['items'],y['items']): cmp(p['text'] if isinstance(p,dict) else p,q,w)
                    for p,q in zip(x['items_en'],y['items_en']): cmp(p,q,w)
            L=[(l['b'],l['i']) for l in b['leaves']]
            if L!=exp: B('शाखा छूटी/दोहराई',w,L[:4],exp[:4])
            n['शाखाएँ']+=len(L)
            for u in('k','k_en'):
                c=collections.Counter(l[u] for l in b['leaves'])
                if max(c.values(),default=1)>1: B('एक जैसे नाम',w,c.most_common(1))
                for l in b['leaves']:
                    if not l[u].strip() or not re.search(r'\w',l[u]): B('ख़ाली नाम',w)
            for l in b['leaves']:
                if DEV.search(l['k_en']): B('English में देवनागरी',w,l['k_en'])
                if not DEV.search(l['k']) and re.match(r'(?:📊 |⭐ |💡 |⚖️ |🧮 |📐 )?[A-Za-z][a-z]+ [a-z]+ [a-z]+',l['k']): B('हिंदी शाखा में English वाक्य',w,l['k'])
            def en(o):
                if isinstance(o,dict): [en(v) if not isinstance(v,str) else (DEV.search(v) and B('English में देवनागरी',w,v[:90])) for q,v in o.items() if q.endswith('_en') or q=='rows' or(q=='items' and y0['t']=='bullets')]
                elif isinstance(o,list): [en(v) if not isinstance(v,str) else (DEV.search(v) and B('English में देवनागरी',w,v[:90])) for v in o]
            for y0 in b['blocks']: en(y0)
            if not DEV.search(b['h']): B('शीर्षक हिंदी में नहीं',w,b['h'])
            if DEV.search(b['h_en']): B('English में देवनागरी',w,b['h_en'])
print(dict(n)); print('छूटे टॉपिक:',set(src)-seen); print('मूल से अलग पाठ (सुधार):',len(chg)); print('दोष:',dict(bad)); [print(' ',*e) for e in ex]
ov=set((l[1],l[2]) for l in json.load(open(sys.argv[3]))) if len(sys.argv)>3 else set()
un=[c for c in chg if tuple(c[0]) not in ov]; print('बिना वजह अलग:',len(un)); [print('  ',c[0],'|',str(c[1])[-90:],'|',str(c[2])[-90:]) for c in un[:15]]
