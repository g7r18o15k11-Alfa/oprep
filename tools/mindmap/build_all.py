#!/usr/bin/env python3
"""NCERT मास्टर नोट (सातों विषय) → माइंड मैप के अध्याय: data/<id>.js + data/catalog.js + data/search.js, और Hosting के लिए .json.gz
उपयोग: build_all.py <oprep_text_en> <master_notes (ncert, ncert_en)> <names dir (assets/master)> <पुराना data.js (जीव अ.1 के MCQ/लिंक/चित्र)> <out www> <out hosting> [--v N]
पाठ का स्रोत JSON; app में बाद में हुए सुधार master_notes/*.md से स्थिति-वार चढ़ते हैं (overlay)। छात्र-आउटपुट में कोई ID/fact-कोड नहीं।"""
import json,re,sys,os,glob,gzip,hashlib,unicodedata
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from icons import SUBJ,IC,COLORS
from mdsrc import parse
a=[x for x in sys.argv[1:] if not x.startswith('--')]
SRC,MD,NAMES,OLD,OUT,HOST=a[:6]
VER=int(sys.argv[sys.argv.index('--v')+1]) if '--v' in sys.argv else 1
BOLD=re.compile(r'\*\*(.+?)\*\*'); LET=re.compile(r'[A-Za-z\u0900-\u097F]')
BOXI={"trick":"💡","remember":"⭐","confusion":"⚖️","example":"🧮","formula":"📐"}
BOXN={"trick":("ट्रिक","Trick"),"remember":("याद रखें","Remember"),"confusion":("भ्रम से बचें","Avoid confusion"),"example":("हल किए उदाहरण","Solved examples"),"formula":("सूत्र","Formulas")}

def itx(i): return i['text'] if isinstance(i,dict) else i
def loose(s):
    s=unicodedata.normalize('NFKC',s or ''); return re.sub(r'[^\w\u0900-\u097f]|_','',s)
TAG=re.compile(r'\s*\((?:[^()]|\([^()]*\))*(?:19|20)\d\d(?: \+\d+)?\)\s*$')
TAG2=re.compile(r'\s*\(((?:[^()]|\([^()]*\))*(?:19|20)\d\d(?: \+\d+)?|(?:बिहार|SSC|CPO|CHSL|CGL|MTS|RRB|BPSC|UPSC|UPPSC|BSSC|Bihar|NTPC)(?:[^()]|\([^()]*\))*)\)\s*$')
OVL=[]
def newtxt(old,md,exams,dev=False):
    """md का पाठ सच में बदला है? तो परीक्षा-सूची हटाकर वही; नहीं तो None"""
    if not md or '\n' in old: return None
    m=md.replace('\\|','|').replace('\\_','_').strip()
    if loose(old)==loose(m): return None
    if exams is not None:
        g=TAG2.search(m); c=TAG2.sub('',m).strip() if g else m
        if g and loose(old)==loose(c):
            if not exams and dev: exams+=[x.strip() for x in re.split(r',\s*(?![^()]*\))',g[1])]   # JSON में छूटी परीक्षा-सूची
            return None
        if exams: m=c
    if loose(old)==loose(m): return None
    return m
def overlay(d,key):
    for lang,suf in(('ncert',''),('ncert_en','_en')):
        S=parse(open(f'{MD}/{lang}/{key}.md').read()); assert len(S)==len(d['sections']),key
        for si,(m,s) in enumerate(zip(S,d['sections'])):
            mt=[q for q in m['blocks'] if q['t']=='table']; mb=[x for q in m['blocks'] if q['t']=='bullets' for x in q['items']]; mx=[x[2:] for q in m['blocks'] if q['t']=='box' for x in q['items'] if x.startswith('- ')]
            jt=[b for b in s['blocks'] if b['t']=='table']; jb=[i for b in s['blocks'] if b['t']=='bullets' for i in b['items']]; jx=[(b,i) for b in s['blocks'] if b['t']=='box' for i in range(len(b['items'+suf]))]
            def log(w,o,n): OVL.append((lang,key,si+1,w,o,n))
            if len(mt)==len(jt):
                for t,j in zip(mt,jt):
                    if len(t['rows'])!=len(j['rows'])+1: continue
                    for r,jr in zip(t['rows'][1:],j['rows']):
                        c=jr['cells'+suf]
                        if len(r)!=len(c) or any('|' in x for x in c): continue
                        for ci in range(len(c)):
                            n=newtxt(c[ci],r[ci],jr['exams'] if ci==len(c)-1 else None,not suf)
                            if n and not TAG.fullmatch(' '+n): log('cell',c[ci],n); c[ci]=n
            if len(mb)==len(jb):
                for x,j in zip(mb,jb):
                    n=newtxt(j['text'+suf],x,j['exams'],not suf)
                    if n and '-->' not in j['text'+suf]: log('bul',j['text'+suf],n); j['text'+suf]=n
            elif loose(''.join(mb)): OVL.append((lang,key,si+1,'COUNT-bul',len(jb),len(mb)))
            if len(mx)==len(jx):
                for x,(b,i) in zip(mx,jx):
                    o=itx(b['items'+suf][i]); n=newtxt(o,x,None)
                    if n and not (TAG.search(n) and loose(TAG.sub('',n))==loose(o)): log('box',o,n); b['items'+suf][i]=n
            else: OVL.append((lang,key,si+1,'COUNT-box',len(jx),len(mx)))
            # बक्से का शीर्षक
            ti=[re.sub(r'^\*\*|\*\*$','',x) for q in m['blocks'] if q['t']=='box' for x in q['items'] if not x.startswith('- ') and x]
            bx=[b for b in s['blocks'] if b['t']=='box']
            if len(ti)==len(bx):
                for x,b in zip(ti,bx):
                    o=b.get('title'+suf) or ''; x2=re.sub(r'^[^\w\u0900-\u097f(‘“\'"]*(?:याद रखें|ट्रिक|भ्रम|Remember|Trick|Confusion|Avoid confusion)\s*:\s*','',x)
                    if o and re.findall(r'\d+',o)!=re.findall(r'\d+',x2): log('title',o,x2); b['title'+suf]=x2
FIX=[('at 0 v ct or 0\x00C','at 0°C')]   # अनुवाद में टूटा चिह्न, हिंदी मूल: 0°C पर
def tidy(s):
    for a,b in FIX: s=s.replace(a,b)
    assert not re.search(r'[\x00-\x08\x0b-\x1f\ufffd]',s),repr(s)
    s=re.sub(r'\s*\n\s*',' ',s).replace('\\*','*').replace('\\|','|')
    s=re.sub(r'-*\s*-+>|—>',lambda m:' → ' if m[0].strip().startswith('--')==False else '→',s) if '->' in s else s
    s=s.replace("5'→3'","5'→3'")
    if s.count('**')%2: k=s.rindex('**'); s=s[:k]+s[k+2:]   # अकेला बचा मोटा-चिह्न
    return re.sub(r'[ \t]+',' ',s.replace('--(','—(')).strip()
def tidyp(s): return '\n\n'.join(tidy(x) for x in re.split(r'\n\s*\n',s))
ITAL=re.compile(r'(?<![\w*])\*([^\s*](?:[^*]*[^\s*])?)\*(?![\w*])')
def plain(s): return ITAL.sub(r'\1',tidy(s).replace('**','')).replace('**','')
def cut(s,n=34):
    s=re.sub(r'\s+',' ',s).strip().strip(' :：;,।.').strip()
    if len(s)<=n: return s
    c=s[:n-1]; k=c.rfind(' ')
    if k>=n*0.5: c=c[:k]
    return re.sub(r'[\s:;,।(–—\-÷×=+/]+$','',c)+'…'
NEG=re.compile(r'(नहीं|(?<!\w)न (?=\w)|\bnot\b|\bnever\b|\bcannot\b)')
def lead(p,n=58):
    """बिंदु के शुरुआती शब्द; ठीक बाद आता "नहीं" कटने से अर्थ न उलटे, इसलिए उसे नाम में रखा जाता है"""
    c=cut(p,n)
    if not c.endswith('…'): return c
    k=len(c)-1; m=NEG.search(p[k:k+22])
    if m and not re.search(r'[।;]',p[k:k+m.start()]):
        e=re.compile(r'\s|$').search(p,k+m.end()).start(); return cut(p[:e],99)+('…' if e<len(p)-1 else '')
    return c
LATW=re.compile(r'[a-z][a-z\- ]{3,}$')   # हिंदी नोट में कोष्ठक वाला अंग्रेज़ी शब्द (domestication): शाखा का नाम हिंदी शब्द से
def cands(t,hi=False):
    """शाखा के नाम के विकल्प: पहले मोटे शब्द, फिर बिंदु के शुरुआती शब्द"""
    o=[]
    for m in BOLD.finditer(t):
        b=plain(m[1]).strip()
        if len(LET.findall(b))>=3 and not b[:1].isdigit(): o.append(cut(b))
    if hi:
        late=[x for x in o if LATW.match(x)]; o=[x for x in o if x not in late]
    p=re.sub(r'^[^\w\u0900-\u097f(‘“\'"√∝]+','',plain(t)).strip()
    f=re.split(r'(?<!\d)[:;।]|\s[–—=]\s',p)[0].strip()
    o.append(f if 6<=len(f)<=58 else lead(p)); o.append(lead(p)); o.append(lead(p,80))
    return [x for x in o if x]
def cap(s): return s[:1].upper()+s[1:] if re.match(r'(?!(?:sin|cos|tan|log|ln)\b)[a-z]{2,}(?![A-Z²³\d])|a [a-z]',s) else s
def pick(cs,used,pre=''):
    for c in cs:
        if (pre+c).lower() not in used: used.add((pre+c).lower()); return pre+c
    k=2
    while f'{pre}{cs[0]} ({k})'.lower() in used: k+=1
    x=f'{pre}{cs[0]} ({k})'; used.add(x.lower()); return x
def sy(s): return re.sub(r'^[^\w\u0900-\u097f(‘“\'"√Δ]+','',s)
def leaves(blocks):
    out=[];uh=set();ue=set()
    for bi,b in enumerate(blocks):
        if b['t']=='bullets':
            for ii,it in enumerate(b['items']):
                out.append({'k':pick(cands(it['text'],True),uh),'k_en':pick([cap(c) for c in cands(it['text_en'])],ue),'b':bi,'i':ii})
        elif b['t']=='table':
            def tc(cols): cols=[plain(c) for c in cols if c.strip()] or ['']; return [cut(' · '.join(cols[:2]),32)]+[cut(' · '.join([cols[0]]+cols[j:j+1]),32) for j in range(2,len(cols))]
            r0=lambda k:cut(plain(b['rows'][0][k][0]),30)
            out.append({'k':pick(tc(b['cols'])+[r0('cells')],uh,'📊 '),'k_en':pick([cap(c) for c in tc(b['cols_en'])]+[cap(r0('cells_en'))],ue,'📊 '),'b':bi,'i':-1})
        else:
            ic=BOXI[b['kind']]+' '
            out.append({'k':pick([cut(sy(plain(b['title']))) or BOXN[b['kind']][0],cut(plain(b['items'][0]))],uh,ic),'k_en':pick([cap(cut(sy(plain(b['title_en'])))) or BOXN[b['kind']][1],cap(cut(plain(b['items_en'][0])))],ue,ic),'b':bi,'i':-1})
    return out
def block(b):
    if b['t']=='bullets': return {'t':'bullets','items':[{'text':tidy(i['text']),'text_en':tidy(i['text_en']),**({'exams':i['exams']} if i['exams'] else {})} for i in b['items']]}
    if b['t']=='table':
        n=len(b['cols'])   # मूल में कहीं खाने स्तंभों से ज़्यादा हैं: बचे खाने आख़िरी स्तंभ में, ताकि कुछ बिना शीर्षक न रहे
        for r in b['rows']:
            for u in('cells','cells_en'):
                if len(r[u])>n: r[u]=r[u][:n-1]+['; '.join(r[u][n-1:])]
    if b['t']=='table': return {'t':'table','cols':[tidy(c) for c in b['cols']],'cols_en':[tidy(c) for c in b['cols_en']],'rows':[{'cells':[tidy(c) for c in r['cells']],'cells_en':[tidy(c) for c in r['cells_en']],**({'exams':r['exams']} if r['exams'] else {})} for r in b['rows']]}
    if b['t']=='box': return {'t':'box','kind':b['kind'],'title':tidy(sy(b.get('title') or '') or BOXN[b['kind']][0]),'title_en':tidy(sy(b.get('title_en') or '') or BOXN[b['kind']][1]),'items':[tidy(itx(i)) for i in b['items']],'items_en':[tidy(itx(i)) for i in b['items_en']]}
    raise SystemExit(b['t'])
def main():
    tree=json.load(gzip.open(NAMES+'/tree.json.gz')); en=json.load(open(NAMES+'/names_en.json'))
    nm={};
    for s in tree['subjects']:
        for c in s['chapters']:
            nm[c['code']]=c['hi']
            for t in c['topics']: nm[t['code']]=t['hi']
    o=open(OLD).read(); OD=json.loads(o[o.index('=')+1:].rstrip().rstrip(';')); old={t['note_title']:t for t in OD['topics']}
    os.makedirs(OUT+'/data',exist_ok=True); [os.remove(f) for f in glob.glob(OUT+'/data/*')]
    os.makedirs(HOST+'/f',exist_ok=True); [os.remove(f) for f in glob.glob(HOST+'/f/*')]
    cat={'v':VER,'subjects':[]};search=[];ntot=[0,0,0]
    for sid,code,hi,enn,ic,units in SUBJ:
        S={'id':sid,'hi':hi,'en':enn,'ic':ic,'ch':[]}
        for ci,u in enumerate(units,1):
            uc=f'{code}-{u}'; ics=IC[uc].split(' '); files=sorted(glob.glob(f'{SRC}/*/{uc}-*.oprep.json'))
            if uc=='BIO-HUM': # पहले से चल रहा क्रम (1.1 रक्त … 1.8 जनन) बना रहे, ताकि छात्रों के पुराने निशान सही जगह रहें
                order=['03','02','07','05','06','01','04','08','09']; files=[next(f for f in files if f'-{x}.' in f) for x in order]
            C={'id':f'{sid}-{u.lower()}','subject':hi,'subject_en':enn,'num':str(ci),'title':nm[uc],'title_en':en[nm[uc]],'topics':[]}
            KEYS=[]   # मास्टर नोट की पहचान, केवल सूची में: ताला और MCQ अभ्यास ऐप इसी से जोड़ता है; पन्ने पर कभी नहीं दिखती
            for ti,f in enumerate(files,1):
                d=json.load(open(f)); k=d['key']; overlay(d,k); num=f'{ci}.{ti}'
                sh=nm[k]; she=en[sh]; od=old.get(d['title']) if uc=='BIO-HUM' else None
                nte=d['title_en'] if len(d['title_en'])<=60 and 'Part A' not in d['title_en'] else she
                t={'num':num,'title':od['title'] if od else sh,'title_en':she,'note_title':d['title'] if len(d['title'])<=60 else sh,'note_title_en':nte,
                   'color':COLORS[(ti-1)%len(COLORS)] if not od else od['color'],'icon':ics[int(k[-2:])],'intro':tidyp(d['intro']),'intro_en':tidyp(d['intro_en']),'sections':[],
                   'mcq':od['mcq'] if od else [],'links':od['links'] if od else {}}
                for si,s in enumerate(d['sections'],1):
                    bl=[block(b) for b in s['blocks']]
                    h=re.sub(r'^\d+\.\s*','',s['h']).strip(); he=re.sub(r'^\d+\.\s*','',s['h_en']).strip()
                    t['sections'].append({'n':f'{num}.{si}','h':tidy(h),'h_en':tidy(he),'intro':tidyp(s['intro']),'intro_en':tidyp(s['intro_en']),'blocks':bl,'img':(od['sections'][si-1]['img'] if od else []),'leaves':leaves(bl)})
                C['topics'].append(t); KEYS.append(k)
            js=json.dumps(C,ensure_ascii=False,separators=(',',':'))
            m=re.search(r'(BIO|HIS|GEO|POL|ECO|PHY|CHE)-[A-Z]{3}-\d|fact_id|web_sources|sipahi-q|daroga-q',js); assert not m,(C['id'],m)
            raw=js.encode(); sha=hashlib.sha256(raw).hexdigest(); gz=gzip.compress(raw,9,mtime=0)
            open(f'{OUT}/data/{C["id"]}.js','w').write('alfaChap('+js+');\n')
            fn=f'f/{C["id"]}.{sha[:12]}.json.gz'; open(f'{HOST}/{fn}','wb').write(gz)
            tp=[{'num':t['num'],'k':key,'hi':t['title'],'en':t['title_en'],'ic':t['icon'],'c':t['color'],'s':len(t['sections']),'p':sum(len(s['leaves']) for s in t['sections'])} for t,key in zip(C['topics'],KEYS)]
            S['ch'].append({'id':C['id'],'num':C['num'],'hi':C['title'],'en':C['title_en'],'ic':ics[0],'f':fn,'sha':sha,'gz':hashlib.sha256(gz).hexdigest(),'n':len(gz),'t':tp})
            for ti,t in enumerate(C['topics']): search.append([C['id'],ti,[[s['h'],s['h_en']] for s in t['sections']]])
            ntot[0]+=len(tp);ntot[1]+=sum(x['s'] for x in tp);ntot[2]+=sum(x['p'] for x in tp)
        cat['subjects'].append(S)
    js=json.dumps(cat,ensure_ascii=False,separators=(',',':'))
    open(OUT+'/data/catalog.js','w').write('window.ALFA_CAT='+js+';\n'); open(HOST+'/catalog.json','w').write(js)
    open(OUT+'/data/search.js','w').write('window.ALFA_SEARCH='+json.dumps(search,ensure_ascii=False,separators=(',',':'))+';\n')
    json.dump(OVL,open(os.path.join(os.path.dirname(HOST.rstrip('/')) or '.','overlay_log.json'),'w'),ensure_ascii=False)
    sz=lambda d:sum(os.path.getsize(f) for f in glob.glob(d))
    print('टॉपिक',ntot[0],'उप-टॉपिक',ntot[1],'शाखाएँ',ntot[2],'| js KB',sz(OUT+'/data/*')//1024,'| gz KB',sz(HOST+'/f/*')//1024,'| overlay',len(OVL))
if __name__=='__main__': main()
