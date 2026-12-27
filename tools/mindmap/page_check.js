// हर टॉपिक का पूरा नोट + हर शाखा-कार्ड असली पन्ने में: पाठ मौजूद, कटा नहीं
const {chromium}=require('playwright');const fs=require('fs');(async()=>{const [,,w,lang,part]=process.argv;const b=await chromium.launch({args:['--allow-file-access-from-files']});
const cat=JSON.parse(fs.readFileSync('www/data/catalog.js','utf8').slice(16,-2));let ids=cat.subjects.flatMap(s=>s.ch.map(c=>c.id));ids=ids.filter((x,i)=>i%3==+part);
let tot={topics:0,leaves:0,bad:0,maxBuild:0,maxLeaf:0},ex=[];
const p=await b.newPage({viewport:{width:+w,height:640}});p.on('pageerror',e=>{ex.push('ERR '+e.message)});
await p.goto('file://'+require('path').resolve('www/index.html')+'?pro=1&lang='+lang);await p.addStyleTag({content:'*{transition:none!important;animation:none!important}'});
for(const id of ids){const r=await p.evaluate(async([id,lang])=>{const A=__alfa;await new Promise(r=>A.loadChap(id,r));A.bind(id);const D=A.D,out={t:0,l:0,bad:[],h:0};
 const nz=s=>s.replace(/[\s*_^{}()\\]/g,''),pick=(o,k)=>lang=='en'?o[k+'_en']||o[k]:o[k];
 A.openMap();const body=document.querySelector('#shBody');const t0=performance.now();
 for(const t of D.topics){A.openFull(t);out.t++;const txt=nz(body.textContent);const chk=s=>{for(const q of String(s).split(/\n\n+/))if(!txt.includes(nz(q)))out.bad.push([t.num,'नहीं दिखा',q.slice(0,70)])};
  chk(pick(t,'intro'));for(const s of t.sections){chk(pick(s,'h'));if(s.intro)chk(pick(s,'intro'));for(const b of s.blocks){if(b.t=='bullets')b.items.forEach(i=>chk(pick(i,'text')));else if(b.t=='table'){pick(b,'cols').forEach(chk);b.rows.forEach(r=>pick(r,'cells').forEach(chk))}else{chk(pick(b,'title'));pick(b,'items').forEach(chk)}}}
  if(body.scrollWidth>body.clientWidth+1)out.bad.push([t.num,'नोट चौड़ा',body.scrollWidth]);
  body.querySelectorAll('.n-h span,li,.n-p,h4').forEach(e=>{if(e.scrollWidth>e.clientWidth+2&&getComputedStyle(e).display!='inline')out.bad.push([t.num,'कटा',e.textContent.slice(0,50)])});
  if(/\*\*|\[object/.test(body.textContent))out.bad.push([t.num,'कच्चा चिह्न',(body.textContent.match(/.{25}(\*\*|\[object).{20}/)||[])[0]]);}
 document.querySelector('[data-act=closeSheet]').click();const R=A.map.root;
 for(const tn of R.children){tn.open=true;tn.make&&(tn.make(),tn.make=null);for(const sn of tn.children)if(sn.type=='sec'){sn.make&&(sn.make(),sn.make=null);for(const l of sn.children){l.make&&(l.make(),l.make=null)}}}
 A.map.nodes.forEach(n=>n.wrap.classList.remove('hide'));
 for(const n of A.map.nodes){if(n.type=='leaf'){out.l++;const sp=n.box.querySelector('span');if(sp.scrollHeight>sp.clientHeight+3||sp.scrollWidth>sp.clientWidth+2)out.bad.push([n.s.n,'शाखा-नाम कटा',sp.textContent])}
  if(n.type=='exp'){if(n.box.scrollWidth>n.box.clientWidth+1)out.bad.push([n.s.n,'कार्ड चौड़ा',n.box.scrollWidth,n.box.clientWidth,n.lf.k]);out.h=Math.max(out.h,n.box.offsetHeight)}
  if(n.type=='sec'){const sp=n.box.querySelector('.st');if(sp.scrollWidth>sp.clientWidth+2)out.bad.push([n.s.n,'उप-टॉपिक कटा',sp.textContent])}
  if(n.type=='topic'){const sp=n.box.querySelector('.tx b');if(sp.scrollWidth>sp.clientWidth+2||sp.scrollHeight>sp.clientHeight+4)out.bad.push([n.t.num,'टॉपिक कटा',sp.textContent])}}
 out.nodes=A.map.nodes.length;return out},[id,lang]);
 tot.topics+=r.t;tot.leaves+=r.l;tot.bad+=r.bad.length;tot.maxLeaf=Math.max(tot.maxLeaf,r.h);r.bad.slice(0,4).forEach(x=>ex.push(id+' '+x.join(' | ')))}
console.log(w,lang,part,JSON.stringify(tot));ex.slice(0,24).forEach(x=>console.log('  ',x));await b.close()})()
