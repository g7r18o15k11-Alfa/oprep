import json,random,sys
sys.path.insert(0,'/mnt/project-files/physical_app/athlete_mode/coach_report')
from live_cues import cues
P=json.load(open("/mnt/project-files/physical_app/pacing_research/pacing_data.json"));A8=P["female"]["sipahi_1000"]["at_800"]
random.seed(11); out=[]
for _ in range(1500):
    kind=random.choice(["boy1600","girl1600","boy2400","girl1000","hg"]); girl=not kind.startswith("boy")
    dist=800 if kind=="hg" else int(kind[-4:]); L=135 if kind=="hg" else random.randint(90,105) if dist==1000 else random.randint(68,130)
    sp=random.uniform(.9,1.15); clock={}; t=0
    for m in range(100,dist,100): t+=L/4*sp*random.uniform(.93,1.12); clock[m]=round(t,3)
    laps=dist//400; goal=L*dist/400+20; limit=300 if kind=="hg" else goal+random.choice([15,40,90]); every=random.choice([100,200,400])
    k=dict(solo=random.random()<.4,record=random.random()<.5,pain=random.random()<.1,shin=random.random()<.2,race_no=random.randint(0,3))
    o=cues(dist,girl,L,clock,goal,limit,every=every,exam="homeguard_800" if kind=="hg" else None,plan_last=L*(laps-1),at_800=A8,**k)
    out.append(dict(dist=dist,girl=girl,lap=L,goal=goal,limit=limit,hg=kind=="hg",every=every,clock={str(a):b for a,b in clock.items()},**k,
      cues=[[a,b,{x:y for x,y in c.items() if x!='need' or b.startswith('takeover')}] for a,b,c in o]))
json.dump(out,open(sys.argv[1],'w'),separators=(',',':'))
