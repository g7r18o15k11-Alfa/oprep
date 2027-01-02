const APPS=[["/oprep","OPrep","/img/app-oprep.png"],["/gurukul","ALFA गुरुकुल","https://static.wixstatic.com/media/0d8e50_9e3e63bda5cb40b0b5c30bcc6718b0db~mv2.png/v1/fill/w_96,h_96,al_c/gurukul.png"],["/physical","ALFA Physical","https://static.wixstatic.com/media/0d8e50_8da8f2b477b5426eb737dd3f4d8bd9fa~mv2.png/v1/fill/w_96,h_96,al_c/physical.png"]];
const links=(pics,cur)=>APPS.map(a=>`<a href="${a[0]}" data-n="${a[1]}"${a[0]===cur?' aria-current="page"':''}>${pics?`<img src="${a[2]}" width="30" height="30" alt="" loading="lazy">`:""}<span>${a[1]}</span></a>`).join("");
const dd=(c,label,cur)=>`<details class="apd ${c}${cur&&c==="apd-t"?" on":""}"><summary>${label}</summary><div class="apd-p" data-apps>${links(true,cur)}</div></details>`;
function tr(t,path){
  if(/^oprep\/index/.test(path)||!/"\/oprep"/.test(t))return t;
  const cur={"oprep.html":"/oprep","gurukul.html":"/gurukul","physical.html":"/physical"}[path]||"";
  const A='(?: aria-current="page")?';
  t=t.replace(new RegExp(`<a href="/oprep"${A}>ऐप डाउनलोड</a><a href="/gurukul"${A}>गुरुकुल</a>`,"g"),()=>dd("apd-t","ऐप्स",cur));
  t=t.replace(new RegExp(`<a href="/oprep"${A}>📱 ऐप डाउनलोड</a><a href="/gurukul"${A}>🎓 ALFA गुरुकुल</a><a href="/physical"${A}>🏃 ALFA Physical</a>`,"g"),()=>dd("apd-s","<span>📱 ऐप्स</span>",cur));
  t=t.replace(new RegExp(`<a href="/oprep"${A}>ऐप डाउनलोड</a><a href="/gurukul"${A}>ALFA गुरुकुल</a><a href="/physical"${A}>ALFA Physical</a>`,"g"),(m,i)=>{
    const b=t.slice(0,i);
    return b.lastIndexOf('class="mnu-p')>b.lastIndexOf('class="ft3-n')?dd("apd-m","<span>ऐप्स</span>",cur):`<span class="apf" data-apps>${links(false,cur)}</span>`;});
  if(/data-apps/.test(t)&&!/apps-menu\.css/.test(t))t=t.replace(/<\/head>/i,'<link rel="stylesheet" href="/css/apps-menu.css">\n<script src="/js/apps-menu.js" defer></script>\n</head>');
  return t;
}
function undo(t,path){
  const cur={"oprep.html":"/oprep","gurukul.html":"/gurukul","physical.html":"/physical"}[path]||"";
  const L=(n)=>n.map(a=>`<a href="${a[0]}"${a[0]===cur?' aria-current="page"':''}>${a[1]}</a>`).join("");
  const o3=L([["/oprep","ऐप डाउनलोड"],["/gurukul","ALFA गुरुकुल"],["/physical","ALFA Physical"]]);
  const r=(x,y)=>{t=t.split(x).join(y)};
  r(dd("apd-t","ऐप्स",cur),L([["/oprep","ऐप डाउनलोड"],["/gurukul","गुरुकुल"]]));
  r(dd("apd-s","<span>📱 ऐप्स</span>",cur),L([["/oprep","📱 ऐप डाउनलोड"],["/gurukul","🎓 ALFA गुरुकुल"],["/physical","🏃 ALFA Physical"]]));
  r(dd("apd-m","<span>ऐप्स</span>",cur),o3);
  r(`<span class="apf" data-apps>${links(false,cur)}</span>`,o3);
  r('<link rel="stylesheet" href="/css/apps-menu.css">\n<script src="/js/apps-menu.js" defer></script>\n</head>','</head>');
  return t;
}
function trV2(s){
  const o=`'<a href="/oprep">ऐप डाउनलोड</a><a href="/gurukul">ALFA गुरुकुल</a><a href="/physical">ALFA Physical</a>'`;
  if(s.split(o).length!==2)throw new Error("v2 menu");
  s=s.replace(o,()=>`'${dd("apd-m","<span>ऐप्स</span>","")}'`);
  const k=`    if (app) w.insertBefore(d, app); else w.appendChild(d);\n`;
  if(s.split(k).length!==2)throw new Error("v2 insert");
  return s.replace(k,()=>k+`    if (!playPage) {\n      if (!document.querySelector('link[href="/css/apps-menu.css"]')) { var c = document.createElement("link"); c.rel = "stylesheet"; c.href = "/css/apps-menu.css"; document.head.appendChild(c); }\n      if (window.alfaAppsPaint) window.alfaAppsPaint();\n      else if (!document.querySelector('script[src="/js/apps-menu.js"]')) { var j = document.createElement("script"); j.src = "/js/apps-menu.js"; document.head.appendChild(j); }\n    }\n`);
}
if(typeof module!=="undefined")module.exports={tr,trV2,undo};
