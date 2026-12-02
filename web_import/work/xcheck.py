import json,re,sys,collections,unicodedata
def norm(s):
    s=unicodedata.normalize('NFC',s or '')
    s=s.replace('ं','ँ') # treat anusvara/chandrabindu same
    s=re.sub(r'[\s\.\,\?\!\:\;\-\–\—\'\"\(\)\[\]।|/]+','',s)
    return s.lower()
web=[json.loads(l) for l in open('/home/claude/web_import/data/questions/questions.jsonl',encoding='utf-8')]
bank={}
for ex in ['sipahi','daroga']:
    for l in open(f'/home/claude/oprep/content/{ex}/questions.jsonl',encoding='utf-8'):
        r=json.loads(l); bank.setdefault(norm(r.get('q_hi')),[]).append((ex,r))
print('bank keys',len(bank))
def opttext(r,i):
    o=r.get('options_hi') or []
    return norm(o[i]) if isinstance(i,int) and 0<=i<len(o) else None
stats=collections.Counter(); disagree=[]; new=[]
for w in web:
    k=norm(w['q_hi']); hits=bank.get(k)
    if not hits: stats[(w['origin'],'new')]+=1; new.append(w); continue
    stats[(w['origin'],'match')]+=1
    wa=opttext(w,w['answer'])
    for ex,r in hits:
        a=r.get('answer')
        if a is None: stats['bank_null_answer']+=1; continue
        ba=opttext(r,a)
        if ba!=wa:
            disagree.append((w,ex,r)); break
for k,v in sorted(stats.items(),key=str): print(k,v)
print('DISAGREE',len(disagree))
out=open('/home/claude/web_import/work/disagree.jsonl','w',encoding='utf-8')
for w,ex,r in disagree:
    out.write(json.dumps({'web_id':w['id'],'bank_exam':ex,'bank_id':r.get('id'),'q':w['q_hi'],'web_opts':w['options_hi'],'web_ans':w['answer'],'bank_opts':r.get('options_hi'),'bank_ans':r.get('answer'),'bank_src':r.get('source'),'web_exp':w.get('exp_hi'),'bank_exp':r.get('exp_hi')},ensure_ascii=False)+'\n')
json.dump([w['id'] for w in new],open('/home/claude/web_import/work/new_ids.json','w'))
