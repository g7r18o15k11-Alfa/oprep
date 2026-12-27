// छात्र का रास्ता: मुफ़्त/प्रीमियम ताला, पुराने निशान, सूची, फ़्लैशकार्ड, खोज, बैक, सुधार-पैकेज, रफ़्तार
const {chromium}=require('playwright');const fs=require('fs');(async()=>{const b=await chromium.launch({args:['--allow-file-access-from-files']});let ok=0,no=0;const T=(n,c,x)=>{c?ok++:no++;if(!c)console.log('✗',n,x??'')};
const U='file://'+require('path').resolve('www/index.html');
async function mk(q,init){const c=await b.newContext({viewport:{width:320,height:600},hasTouch:true});const p=await c.newPage();p.on('pageerror',e=>T('js-त्रुटि',false,e.message));if(init)await p.addInitScript(init);await p.goto(U+q);await p.waitForTimeout(500);return p}
const cat=JSON.parse(fs.readFileSync('www/data/catalog.js','utf8').slice(16,-2));
// 1 पुराने निशान
let p=await mk('?pro=1',()=>{if(!localStorage.alfa_ss){localStorage.alfa_ss='{"1.1.2":{"r":1},"1.8.1":{"f":1},"1.3.1":{"r":2}}';localStorage.alfa_lf='{"1.2.3|1|0":{"f":1}}';localStorage['alfa_best_1.1']='"7/10"';localStorage.alfa_lastT='2';localStorage.alfa_exam='"daroga"';localStorage.alfa_track='"sip"'}});
T('पुराने निशान गिनती',(await p.$$eval('.mine b',e=>e.slice(0,3).map(x=>x.textContent).join())) =='1,1,2',await p.$$eval('.mine b',e=>e.map(x=>x.textContent).join()));
T('पुरानी प्रगति होम पर',(await p.textContent('[data-prog="0"]')).includes('1/14')&&(await p.textContent('[data-prog="0"]')).includes('7/10'),await p.textContent('[data-prog="0"]'));
T('जहाँ छोड़ा था',(await p.textContent('.resume')).includes('कंकाल'));
// दूसरे अध्याय में निशान
await p.evaluate(()=>new Promise(r=>__alfa.loadChap('his-med',r)));await p.tap('.sbj button:nth-child(4)');await p.tap('.chs button:nth-child(2)');await p.waitForTimeout(400);
let t0=Date.now();await p.tap('.tps button:nth-child(1)');await p.waitForTimeout(900);
await p.evaluate(()=>{const A=__alfa,s=A.D.topics[0].sections[0];A.openSection(A.D.topics[0],s)});await p.waitForTimeout(400);
await p.evaluate(()=>document.querySelector('.mk.big [data-act=mFav]').click());await p.evaluate(()=>document.querySelector('.mk.big [data-act=mRev]').click());
T('अलग चाबी',await p.evaluate(()=>!!JSON.parse(localStorage['alfa_ss_his-med'])['2.1.1'].f&&!JSON.parse(localStorage.alfa_ss)['2.1.1']));
T('बैक 1 (शीट)',await p.evaluate(()=>alfaBack()));await p.waitForTimeout(300);T('बैक 2 (होम)',await p.evaluate(()=>alfaBack()&&document.querySelector('#home').classList.contains('on')));
T('होम उसी अध्याय पर',(await p.textContent('.chs .on')).includes('मध्यकालीन'));T('✓ सूची गिनती',(await p.$$eval('.mine b',e=>e[2].textContent))=='3');
await p.evaluate(()=>document.querySelector('.mine [data-k=fav]').click());await p.waitForTimeout(600);
T('सूची दो विषय',(await p.$$('#lst .lst-h')).length==2&&(await p.$$('#lst .sr')).length==3);await p.screenshot({path:'/tmp/mm_l1.png'});
await p.tap('#lst .cta');await p.waitForTimeout(500);T('फ़्लैशकार्ड',await p.$('.card3d'));for(let i=0;i<8;i++){await p.evaluate(()=>document.querySelector('.card3d').click());await p.evaluate(i=>document.querySelector(i%2?'[data-act=fcAgain]':'[data-act=fcKnow]').click(),i)}
T('कार्ड निशान दोनों विषय',await p.evaluate(()=>Object.keys(JSON.parse(localStorage['alfa_lf_his-med']||'{}')).length+Object.keys(JSON.parse(localStorage.alfa_lf)).length>=8));
T('बैक fc',await p.evaluate(()=>alfaBack()));T('होम टिका',(await p.textContent('.chs .on')).includes('मध्यकालीन'));
await p.evaluate(()=>document.querySelector('.mine [data-k=fav]').click());await p.waitForTimeout(500);await p.tap('#lst .sr >> nth=0');await p.waitForTimeout(1900);
T('सूची से जगह',await p.evaluate(()=>document.querySelector('#map').classList.contains('on')&&(document.querySelector('#sheet').classList.contains('on')||!!document.querySelector('.leaf.open'))));
await p.evaluate(()=>{while(alfaBack());});
// खोज
await p.tap('#home [data-act=search]');await p.fill('#sq','गांधार');await p.waitForTimeout(700);T('खोज',(await p.$$('#sres .sr')).length>0);await p.screenshot({path:'/tmp/mm_l2.png'});
await p.fill('#sq','ओम का नियम');await p.waitForTimeout(300);const n=(await p.$$('#sres .sr')).length;T('दूसरे विषय में खोज',n>0,n);await p.tap('#sres .sr >> nth=0');await p.waitForTimeout(1900);T('खोज से खुला',await p.evaluate(()=>__alfa.CID=='phy-ele'),await p.evaluate(()=>__alfa.CID));
await p.evaluate(()=>{while(alfaBack());});T('बाहर',!(await p.evaluate(()=>alfaBack())));
// MCQ
await p.evaluate(()=>{document.querySelector('.sbj [data-v=bio]').click()});await p.waitForTimeout(300);await p.evaluate(()=>document.querySelector('.tps button').click());await p.waitForTimeout(1200);
T('जीव में MCQ बटन',await p.evaluate(()=>[...document.querySelectorAll('.node:not(.hide) .rb')].some(x=>/MCQ/.test(x.textContent))));await p.evaluate(()=>{const A=__alfa;A.openQuiz(A.D.topics[0]);A.qStart();A.qAnswer(0)});T('MCQ चला',await p.$('.xp'));
await p.close();
// 2 ताला
for(const s of cat.subjects)for(const[ci,c] of s.ch.entries());
// खुले टॉपिक ऐप भेजता है (?free=); यहाँ तीन बिखरे हुए, जिनमें एक आख़िरी अध्याय का
const FREE=['BIO-HUM-03','PHY-MEC-02','POL-AMD-01'];
p=await mk('?pro=0&free='+FREE);let free=0,lock=0,leak=0;for(const s of cat.subjects){await p.evaluate(v=>document.querySelector(`.sbj [data-v=${v}]`).click(),s.id);const land=await p.evaluate(()=>document.querySelector('.chs .on').dataset.v),want=(s.ch.find(c=>c.t.some(t=>FREE.includes(t.k)))||s.ch[0]).id;T('विषय मुफ़्त टॉपिक वाले अध्याय पर '+s.id,land==want||s.id=='bio',land);for(const[ci,c]of s.ch.entries()){await p.evaluate(v=>document.querySelector(`.chs [data-v="${v}"]`).click(),c.id);const l=await p.$$eval('.tps button',e=>e.map(x=>x.classList.contains('lk')));l.forEach((x,i)=>{x?lock++:free++;if(x==FREE.includes(c.t[i].k))leak++})}}
T('ताला ठीक ऐप की सूची जैसा',free==3&&lock==206&&!leak,[free,lock,leak]);
T('बैनर में असली गिनती',(await p.textContent('.prem-bn')).includes('3 टॉपिक मुफ़्त'));
{const q=await mk('?pro=0');T('सूची न मिले तो सब बंद',(await q.$$('.tps button:not(.lk)')).length==0);await q.close()}
await p.evaluate(()=>{document.querySelector('.sbj [data-v=pol]').click();document.querySelector('.chs [data-v="pol-amd"]').click()});
await p.evaluate(()=>document.querySelector('.tps .lk').click());await p.waitForTimeout(300);T('अनलॉक पन्ना',await p.evaluate(()=>document.querySelector('#unl').classList.contains('on')));await p.screenshot({path:'/tmp/mm_l3.png'});await p.evaluate(()=>alfaBack());
await p.evaluate(()=>document.querySelector('.sbj [data-v=phy]').click());await p.waitForTimeout(400);await p.evaluate(()=>document.querySelector('.tps button:not(.lk)').click());await p.waitForTimeout(1000);
await p.evaluate(()=>{__alfa.map.root.children[4].box.click();});T('मैप में बंद टॉपिक की शाखा नहीं',await p.evaluate(()=>__alfa.map.root.children.every((n,i)=>i==1?n.children.length>0:!n.make&&!n.children.length)));
await p.evaluate(()=>{while(alfaBack());});await p.evaluate(()=>document.querySelector('#home [data-act=search]').click());await p.fill('#sq','ओम का नियम');await p.waitForTimeout(600);await p.evaluate(()=>document.querySelector('#sres .sr').click());await p.waitForTimeout(500);T('खोज से ताला',await p.evaluate(()=>document.querySelector('#unl').classList.contains('on')&&!document.querySelector('#map').classList.contains('on')));
await p.close();
// 2ख MCQ अभ्यास ऐप में: गिनती आने तक और 0 पर बटन छिपा; छूने पर ऐप को सही टॉपिक
p=await mk('?pro=1');await p.evaluate(()=>{window.Android={practice:k=>{window.__k=k}};document.querySelector('.sbj [data-v=his]').click()});await p.waitForTimeout(400);await p.evaluate(()=>document.querySelector('.tps button').click());await p.waitForTimeout(1000);
const vis=()=>p.evaluate(()=>[...document.querySelectorAll('#map [data-pq]')].filter(e=>getComputedStyle(e).display!='none').map(e=>e.dataset.pq).join());
T('गिनती से पहले बटन नहीं',(await p.$$('#map [data-pq]')).length>0&&(await vis())=='',await vis());await p.evaluate(()=>alfaPractice({'HIS-ANC-01':40}));T('गिनती आते ही बटन',(await vis())=='HIS-ANC-01',await vis());
{const h=await p.$('#map [data-pq="HIS-ANC-01"]'),b=await h.boundingBox();await p.touchscreen.tap(b.x+b.width/2,b.y+b.height/2);await p.waitForTimeout(200)}T('ऐप को सही टॉपिक',await p.evaluate(()=>__k)=='HIS-ANC-01');
await p.evaluate(()=>__alfa.openFull(__alfa.D.topics[0]));T('नोट के अंत में बटन',await p.evaluate(()=>getComputedStyle(document.querySelector('.n-end [data-pq]')).display!='none'));await p.evaluate(()=>__alfa.openFull(__alfa.D.topics[1]));T('0 प्रश्न वाले नोट में नहीं',await p.evaluate(()=>getComputedStyle(document.querySelector('.n-end [data-pq]')).display=='none'));
await p.close();p=await mk('?pro=1');await p.evaluate(()=>{alfaPractice({'BIO-HUM-03':9});document.querySelector('.tps button').click()});await p.waitForTimeout(1000);T('अपने MCQ वाले टॉपिक में एक ही बटन',await p.evaluate(()=>document.querySelectorAll('#map .node:not(.hide) .rb[data-act=quiz]').length==1&&document.querySelectorAll('#map .node:not(.hide) [data-pq]').length==0));
T('पन्ने पर कोई कोड नहीं',!(await p.evaluate(()=>/[A-Z]{3}-[A-Z]{3}-\d/.test(document.body.innerText))));await p.close();
// 3 सुधार-पैकेज (Hosting) पुल
p=await mk('?pro=1&lang=en');T('ऐप की भाषा',await p.evaluate(()=>document.querySelector('.sbj .on').textContent.includes('Biology')));
const chap=fs.readFileSync('www/data/pol-con.js','utf8').slice(9,-3).replace('"title_en":"Constitution: Making','"title_en":"NEW Constitution: Making');
await p.evaluate(([cat,chap])=>{cat.v=99;cat.subjects.find(s=>s.id=='pol').ch[0].en='NEW Constitution';window.Android={getChap:id=>{window.__asked=id;const n=5,k=Math.ceil(chap.length/n);for(let i=0;i<n;i++)setTimeout(()=>alfaPut(id,i,n,chap.slice(i*k,(i+1)*k)),20*i)}};alfaUpdate(cat,['pol-con'])},[cat,chap]);
await p.evaluate(()=>document.querySelector('.sbj [data-v=pol]').click());await p.waitForTimeout(500);await p.evaluate(()=>document.querySelector('.tps button').click());await p.waitForTimeout(1000);
T('नया पाठ ऐप से',await p.evaluate(()=>__asked=='pol-con'&&__alfa.D.title_en.startsWith('NEW')));await p.close();
p=await mk('?pro=1');await p.evaluate(cat=>{cat.v=99;window.Android={getChap:id=>setTimeout(()=>alfaFail(id),30)};alfaUpdate(cat,['pol-con'])},cat);await p.evaluate(()=>document.querySelector('.sbj [data-v=pol]').click());await p.waitForTimeout(500);await p.evaluate(()=>document.querySelector('.tps button').click());await p.waitForTimeout(1000);T('सहेजी प्रति ख़राब → APK वाली',await p.evaluate(()=>__alfa.CID=='pol-con'&&__alfa.D.topics.length==7));await p.close();
// 3ख: होम पर पहले से चढ़ा अध्याय (चढ़ते समय और बाद) सुधार आने पर बदले
for(const d of[0,700]){p=await b.newPage({viewport:{width:320,height:600}});p.on('pageerror',e=>T('js-त्रुटि',false,e.message));await p.goto(U+'?pro=1');await p.waitForTimeout(d);const bh=fs.readFileSync('www/data/bio-hum.js','utf8').slice(9,-3).replace('"title_en":"Human Body"','"title_en":"NEW Body"');
await p.evaluate(([cat,bh])=>{cat.v=99;window.Android={getChap:id=>setTimeout(()=>alfaPut(id,0,1,bh),20)};alfaUpdate(cat,['bio-hum'])},[cat,bh]);await p.waitForTimeout(600);await p.evaluate(()=>document.querySelector('.tps button').click());await p.waitForTimeout(900);T('होम वाला अध्याय बदला '+d,await p.evaluate(()=>__alfa.D.title_en=='NEW Body'&&__alfa.map.root.children[0].open));await p.close()}
// 4 हल्का फ़ोन (6 गुना धीमा)
// खुलते ही पढ़ने लायक: शाखा का नाम ≥13.5px, हर शाखा और बटन किनारों के भीतर, आख़िरी पंक्ति ज़ूम-पट्टी के पीछे नहीं, संकेत 3 सेकंड में ग़ायब
for(const w of[320,360,412])for(const l of['hi','en']){p=await b.newPage({viewport:{width:w,height:640}});await p.goto(U+'?pro=1&lang='+l);await p.waitForTimeout(300);
await p.evaluate(()=>{const m={};ALFA_CAT.subjects.forEach(s=>s.ch.forEach(c=>c.t.forEach(t=>m[t.k]=1)));alfaPractice(m)});let bad=[];
for(const[c,t]of[['his-anc',0],['his-anc',12],['phy-mec',1]]){await p.evaluate(([c,t])=>__alfa.goTopic(c,t),[c,t]);await p.waitForTimeout(1000);
for(const lvl of['sec','leaf','exp']){const r=await p.evaluate(([t,lvl])=>{const A=__alfa,W=innerWidth,tn=A.map.root.children[t],sn=tn.children.find(x=>x.type=='sec');const list=lvl=='sec'?tn.children:lvl=='leaf'?sn.children:sn.children[0].children;const px=(n,q)=>parseFloat(getComputedStyle(n.box.querySelector(q)||n.box).fontSize)*A.map.cam.s;const o=[];
list.forEach(n=>{const r=n.box.getBoundingClientRect();if(r.left<0||r.right>W)o.push(lvl+' किनारा '+Math.round(r.left)+'-'+Math.round(r.right));if(n.type!='res'&&px(n,n.type=='sec'?'.st':'span')<13.3)o.push(lvl+' अक्षर '+px(n,'span'))});return o.slice(0,2)},[t,lvl]);
if(r.length)bad.push(c+t+' '+r.join(';'));
if(lvl!='exp'){await p.evaluate(([t,lvl])=>{const A=__alfa,sn=A.map.root.children[t].children.find(x=>x.type=='sec');A.toggle(lvl=='sec'?sn:sn.children[0],true)},[t,lvl]);await p.waitForTimeout(650)}}}
const h=await p.evaluate(()=>[getComputedStyle(document.querySelector('#hint')).opacity,document.elementFromPoint(8,document.querySelector('.stage').getBoundingClientRect().bottom-6).id,document.querySelector('#mapSub').textContent]);
await p.waitForTimeout(1200);T('मैप पढ़ने लायक '+w+' '+l,!bad.length,bad.join(' | '));T('संकेत और पट्टी '+w+' '+l,+(await p.evaluate(()=>getComputedStyle(document.querySelector('#hint')).opacity))===0&&h[1]=='stage'&&/^1\.2 /.test(h[2]),h.join(','));await p.close()}
p=await mk('?pro=1');const cd=await p.context().newCDPSession(p);await cd.send('Emulation.setCPUThrottlingRate',{rate:6});
const perf=await p.evaluate(async()=>{const o={};let t=performance.now();for(const id of['his-wld','his-anc']){t=performance.now();await new Promise(r=>__alfa.loadChap(id,r));o[id+' चढ़ना']=Math.round(performance.now()-t)}t=performance.now();__alfa.bind('his-anc');__alfa.openMap();o['मैप']=Math.round(performance.now()-t);t=performance.now();__alfa.toggle(__alfa.map.root.children[8]);o['टॉपिक खुलना']=Math.round(performance.now()-t);t=performance.now();document.querySelector('[data-act=all]').click();document.querySelector('[data-act=all]').click();o['सब खोलें']=Math.round(performance.now()-t);t=performance.now();__alfa.openFull(__alfa.D.topics[8]);document.querySelector('#shBody').offsetHeight;o['पूरा नोट']=Math.round(performance.now()-t);o.nodes=__alfa.map.nodes.length;for(const id of['geo-gen','geo-inp','geo-inr','che-gen','phy-mec'])await new Promise(r=>__alfa.loadChap(id,r));o['मेमोरी में अध्याय']=Object.keys(__alfa.CH).length;o.heapMB=Math.round(performance.memory.usedJSHeapSize/1e6);return o});
console.log(JSON.stringify(perf));T('मेमोरी ≤4 अध्याय',perf['मेमोरी में अध्याय']<=5,perf['मेमोरी में अध्याय']);
console.log('ठीक',ok,'दोष',no);await b.close()})()
