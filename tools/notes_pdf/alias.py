"""टॉपिक जिनका अपना नोट नहीं पर ऐप साझा (मास्टर) नोट दिखाता है: {टॉपिक: मूल PDF की कुंजी}। notes.dart के _masterAlfa/_findNcert जैसा ही नियम।"""
import gzip,json,re,sys
def alias(tree,content,have):
    t=json.load(gzip.open(tree)); by={}
    for s in t['subjects']:
        for c in s['chapters']:
            for tp in c['topics']: by[tp['code']]=tp
    al={}; rep={}
    for ex in ('sipahi','daroga','ntpc','sscgd','agniveer'):
        m=json.load(gzip.open(f'{content}/{ex}/manifest.json.gz')); r=rep[ex]={'own':0,'alfa':0,'ncert':0,'nopdf':[],'none':[]}
        for s in m['subjects']:
            for c in s['chapters']:
                for tp in c['topics']:
                    k=f"{ex}/{tp['id']}"
                    if k in have: r['own']+=1; continue
                    nk=tp.get('nk') or []; ns=(by.get(tp.get('mt')) or {}).get('nt',[])
                    a=next((n['id'] for n in ns if n['k']=='alfa'),None) if 'alfa' in nk else None
                    g=a and re.match(r'alfa-(sipahi|daroga|ntpc|sscgd|agniveer)-(.+)$',a)
                    if g and f'{g[1]}/{g[2]}' in have: al[k]=f'{g[1]}/{g[2]}'; r['alfa']+=1
                    elif any(n['k']=='ncert' and 'ncert/'+n['id'][6:] in have for n in ns) and 'ncert' in nk: r['ncert']+=1
                    elif nk or tp.get('notes'): r['nopdf'].append((tp['id'],nk,tp.get('mt'),a))
                    else: r['none'].append(tp['id'])
    return al,rep
if __name__=='__main__':
    ix=json.load(open('/tmp/np/index.json'))['files']; al,rep=alias(sys.argv[1],sys.argv[2],ix); print(len(al))
    for e,r in rep.items(): print(e,'अपना',r['own'],'साझा ALFA',r['alfa'],'केवल NCERT',r['ncert'],'नोट है पर PDF नहीं',len(r['nopdf']),r['nopdf'][:3],'बिना नोट',len(r['none']),r['none'][:4])
