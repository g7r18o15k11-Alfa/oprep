// चलाना: node apps_menu/apply.js  (gurukul.py और physical.py के बाद) → out/final/*.html + out/final/apps.json, यही साइट पर जाए
const fs=require('fs'),path=require('path'),{tr,undo}=require('./tr.js');const R=path.join(__dirname,'..'),O=R+'/out/final';fs.mkdirSync(O,{recursive:true});
for(const p of ['gurukul/gurukul.html','physical/physical.html']){const f=path.basename(p),t=fs.readFileSync(R+'/out/'+p,'utf8'),n=tr(t,f);if(n===t||undo(n,f)!==t)throw new Error('menu '+f);fs.writeFileSync(O+'/'+f,n)}
const src=JSON.parse(fs.readFileSync(R+'/apps.json')).apps,m=JSON.parse(fs.readFileSync(__dirname+'/w/data/apps.json'));
for(const e of m.apps){const a=src.find(x=>x.id===e.id);if(a)for(const k of Object.keys(e))if(!['icon','page','menu'].includes(k)&&a[k]!==undefined)e[k]=a[k]}
fs.writeFileSync(O+'/apps.json',JSON.stringify(m,null,1));console.log(fs.readdirSync(O));
