import { h, render } from 'preact';
import htm from 'htm';
import * as U from './lib.js';
import * as D from './data.js';
const { A, nb, kv, kvs, T, LG, key, tel, pretty } = U, { G, Y: _y } = D; void _y;
const X = htm.bind(h);
const YY = () => D.Y;

// ================= पर्दे की स्थिति =================
const S = { tab: 'r', seg: 't', q: '', dial: '', st: [], toast: '', busy: '', max: 60, look: (A.kvGet('look') || '0,1,1').split(',').map(Number), sim: +(A.kvGet('sim') || 1), sf: 'on', bf: '', lf: 'open' };
let raf = 0;
const draw = () => { if (!raf) raf = requestAnimationFrame(() => { raf = 0; paint(); }); };
const set = o => { Object.assign(S, o); draw(); };
G.redraw = draw;
const top = () => S.st[S.st.length - 1] || {};
const open = (n, o) => set({ st: S.st.concat(Object.assign({ n }, o)) });       // ऊपर एक और बॉक्स
const go = (n, o) => set({ st: [Object.assign({ n }, o)] });                    // बाकी बंद करके यही
const back = () => set({ st: S.st.slice(0, -1) });
const close = () => set({ st: [] });
const up = o => { Object.assign(top(), o); draw(); };
let tt = 0; const say = (t, ms = 2600) => { clearTimeout(tt); set({ toast: t }); tt = setTimeout(() => set({ toast: '' }), ms); };
const busy = t => set({ busy: t || '' });
window.alfaBack = () => { if (S.busy) return 1; if (S.st.length) { const t = top(); if (t.n === 'note') noteKeep(); back(); return 1; } if (S.setup) { S.setup = 0; draw(); return 1; } if (S.q) { set({ q: '' }); return 1; } if (S.tab !== 'r') { set({ tab: 'r' }); return 1; } return 0; };

function look() {
  const [th, d, sz] = S.look, v = U.theme(th, d, sz), e = document.documentElement; S.v = v;
  for (const k in v) e.style.setProperty('--' + k, v[k]); e.lang = LG.en ? 'en' : 'hi'; e.classList.toggle('nar', innerWidth / v.z < 335); document.body.style.background = v.pg; A.bars(v.pg, v.pg, !d);
}
const setLook = (i, x) => { S.look[i] = x; A.kvSet('look', S.look.join(',')); look(); draw(); };

// ================= चिह्न =================
const I = {
  call: 'M6.6 10.8a15 15 0 0 0 6.6 6.6l2.2-2.2c.3-.3.7-.4 1-.2 1.1.4 2.3.6 3.6.6.6 0 1 .4 1 1V20c0 .6-.4 1-1 1C10.6 21 3 13.4 3 4c0-.6.4-1 1-1h3.5c.6 0 1 .4 1 1 0 1.3.2 2.5.6 3.6.1.4 0 .8-.2 1z',
  wa: 'M12 2a10 10 0 0 0-8.600 15L2 22l5.200-1.400A10 10 0 1 0 12 2zM8.700 7.200c.3 0 .5 0 .7.5l.8 1.900c.1.3 0 .5-.1.7l-.7.8c.8 1.500 2 2.600 3.600 3.400l.9-1c.2-.3.5-.3.8-.2l1.900.9c.3.2.5.3.4.7-.2 1.300-1.300 2-2.400 2-3.700-.3-7.400-3.900-7.700-7.200 0-1.300.8-2.400 1.800-2.500z',
  tg: 'M21.800 3.300L2.700 10.700c-.9.4-.9 1.600.1 1.900l4.700 1.500 1.800 5.600c.3.8 1.200 1 1.800.4l2.600-2.500 4.700 3.500c.7.5 1.600.1 1.800-.7l3-15.700c.2-1-.6-1.700-1.400-1.400zM9 13.700l8.700-5.700-7 6.700-.3 2.900z',
  sms: 'M4 3h16a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H9l-5 4v-4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM6 8v2h12V8zM6 12v2h8v-2z',
};
const Sv = (d, w = 25, sw = 2.3) => X`<svg aria-hidden="true" width=${w} height=${w} viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width=${sw} stroke-linecap="round" stroke-linejoin="round"><path d=${d}/></svg>`;
const Fl = (d, w = 24) => X`<svg aria-hidden="true" width=${w} height=${w} viewBox="0 0 24 24" fill="currentColor"><path fill-rule="evenodd" d=${d}/></svg>`;
const IC = { send: 'M22 2L11 13M22 2l-7 20-4-9-9-4z', note: 'M5 3h14v18l-4-3H5zM9 8h6M9 12h6', bell: 'M12 7v5l3 2M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18z', copy: 'M9 9h11v12H9zM5 15H4V3h11v2', pen: 'M4 20l1-5L16 4l4 4L9 19zM14 6l4 4', user: 'M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM4 21c0-4 3.500-6 8-6s8 2 8 6', hist: 'M12 7v5l3 2M21 12a9 9 0 1 1-3-6.700M21 3v5h-5', ban: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM6 6l12 12', plus: 'M12 5v14M5 12h14', bin: 'M4 7h16M9 7V4h6v3M6 7l1 14h10l1-14', cam: 'M3 7h12v11H3zM15 11l6-3v9l-6-3', star: 'M12 3l2.800 5.800 6.200.9-4.500 4.400 1.100 6.300L12 17.400 6.400 20.400l1.100-6.300L3 9.700l6.200-.9z', rs: 'M7 4h11M7 9h11M7 4c8 0 8 9 0 9l8 8', ok: 'M5 12.500l4.500 4.500L19 7.500', go: 'M9 5l7 7-7 7', upi: 'M13 3l8 9-8 9V3zM4 6l5 6-5 6' };
const Close = f => X`<button aria-label=${T('बंद करें', 'Close')} onClick=${f || back} class="ic">${Sv('M6 6l12 12M18 6L6 18')}</button>`;
const Hd = (t, r, f) => X`<div class="hd"><h2>${t}</h2>${r}${Close(f)}</div>`;
const Sheet = (body, c = '', st) => X`<div class="shade"><button class="x" aria-label=${T('बंद करें', 'Close')} onClick=${back}></button><section class=${'sheet ' + c} style=${st}>${body}</section></div>`;
const Kv = l => X`<dl class="kv">${l.filter(x => x && x[1]).map(([k, v]) => X`<div><dt>${k}</dt><dd>${v}</dd></div>`)}</dl>`;

// ================= व्यक्ति =================
const PAL = ['#3d62a8', '#a8551f', '#5b57b5', '#64742a', '#2f7d92', '#94506f'], colr = p => D.COL[p.kind] || (p.unk || !p.name ? '#5c5560' : PAL[[...p.name].reduce((a, c) => a * 31 + c.charCodeAt(0) >>> 0, 7) % PAL.length]);
const seg = typeof Intl.Segmenter === 'function' ? new Intl.Segmenter('hi', { granularity: 'grapheme' }) : null;
const ini = p => { const n = (p.name || '').trim(); if (p.unk && !p.kind || !n || /^[\d+]/.test(n)) return '?'; return (seg ? [...seg.segment(n)][0].segment : [...n][0]).toUpperCase(); };
function pic(p) { if (p.x && G.ph[p.x.key]) return D.photoUrl(p.x); if (p.cid && p.ph) { D.thumb(p); return G.thumbs[p.cid] || ''; } return ''; }
const Av = (p, w) => { const u = pic(p); return X`<span class="av" style=${{ backgroundColor: colr(p), ...(w ? { width: w + 'px', height: w + 'px', fontSize: w * .42 + 'px' } : {}) }}>${u ? X`<img src=${u} alt=${T('फ़ोटो', 'Photo')}/>` : ini(p)}</span>`; };
/** नाम के साथ बैच और हॉस्टल का निशान; छोटी सूची में हॉस्टल केवल घर का चित्र */
const Tag = (g, full) => g && X`${g.t && X`<span class="bt">${g.t}</span>`}${g.hos && X`<span class="ho" role="img" aria-label=${T('हॉस्टल', 'Hostel')}>${Sv('M4 11l8-7 8 7M6 9.500V20h12V9.500M10 20v-5h4v5', 13, 2.6)}${full && X`<span>${T('हॉस्टल', 'Hostel')}</span>`}</span>`}`;
const Nm = (n, c) => X`<span class="nm" style=${c ? { color: c } : {}}>${n}</span>`;
/** दूसरी पंक्ति: बैच का निशान पहले, फिर ब्योरा; नाम को पूरी चौड़ाई मिलती है */
const Sub = (g, t, c = 'sub') => X`<span class="nl">${Tag(g)}<span class=${c} style="min-width:0">${t}</span></span>`;
const num1 = p => p.nums[0] || '';
const fresh = p => G.by.get(p.id) || (p.nums.length ? D.who(p.nums[0]) : p);
const person = (p, n) => go('s', { p, num: n || num1(p) });
function dial(num, sim) { if (!num) return say(T('नंबर छिपा हुआ है', 'Number is hidden')); A.place(num, sim === undefined ? S.sim : sim); close(); }
const wa = (num, t) => { if (!A.whatsapp(num, t || '')) say(T('WhatsApp फ़ोन में नहीं मिला', 'WhatsApp not found')); };
const fillN = (t, p) => t.replace('{नाम}', p.name);
/** खिसकने और दबाकर रखने वाली पंक्ति: दाएँ = कॉल, बाएँ = SMS, दबाकर रखना = विकल्प। हरकतें नीचे एक ही जगह से चलती हैं */
const Swp = (p, num, body, k) => X`<div class=${num ? 'sw' : ''} key=${k} ref=${e => { if (e) e._a = { p, num }; }}>${num && X`<button class="sl" tabindex="-1" aria-hidden="true" onClick=${() => { swReset(); dial(num); }}>${Fl(I.call, 23)}<span>${T('कॉल', 'Call')}</span></button><button class="sr" tabindex="-1" aria-hidden="true" onClick=${() => { swReset(); A.sms(num, ''); }}><span>SMS</span>${Fl(I.sms, 23)}</button>`}<div class="si line">${body}</div></div>`;
const Row = (p, sub, r) => Swp(p, num1(p), X`<button class="row" style="flex:1;min-width:0" onClick=${() => person(p)}>${Av(p)}<span class="main">${Nm(p.name)}${Sub(p.tag, sub === undefined ? p.info : sub)}</span></button>${r}`, p.id);
const more = l => e => { const b = e.currentTarget; if (S.max < l && b.scrollTop + b.clientHeight > b.scrollHeight - 700) set({ max: S.max + 80 }); };

// ================= नोट =================
const NoteBox = (p, ht) => { const t = D.noteOf(p), f = () => noteOpen(p); return X`<div class="nt"><div class="nb" tabindex="0" aria-label=${T('नोट', 'Note')} style=${{ height: ht + 'px' }} onClick=${f}>${t || T('छूकर लिखिए', 'Tap to write')}</div><button aria-label=${T('नोट पूरे पन्ने पर', 'Open note full page')} onClick=${f} class="ic" style="width:44px;color:var(--nti)">${Sv('M14 4h6v6M20 4l-7 7M10 20H4v-6M4 20l7-7', 22)}</button></div>`; };
const nkey = p => key(p.nums.find(n => G.db.note[key(n)]) || num1(p));
const pre = () => new Date().getDate() + ' ' + U.mon(new Date().getMonth()) + ': ';
function noteOpen(p) { if (!num1(p)) return say(T('छिपे नंबर पर नोट नहीं बनता', 'No note for a hidden number')); const o = D.noteOf(p); open('note', { p, t: pre() + (o ? '\n' + o : ''), pos: pre().length }); }
function noteKeep() { const t = top(), q = pre(); let v = t.t; if (v === q.trim() || v === q || v.startsWith(q + '\n')) v = v.slice(q.length).trim(); v = v.trim(); if (v === D.noteOf(t.p)) return 0; const c = D.noteClean(v); A.noteSet(nkey(t.p), c); D.readDb(); return c === v ? 1 : 2; }
const Note = t => Sheet(X`${Hd(t.p.name + ': ' + T('नोट', 'Note'), null, () => { noteKeep(); back(); })}
<textarea aria-label=${T('नोट', 'Note')} value=${t.t} onInput=${e => { t.t = e.target.value; }} ref=${e => { if (e && !t.foc) { t.foc = 1; e.focus(); e.setSelectionRange(t.pos, t.pos); e.scrollTop = 0; } t.el = e; }} placeholder=${T('जैसे: सोमवार को पिता के साथ आएँगे', 'e.g. Coming on Monday with father')} style="flex:1;min-height:0;width:100%;box-sizing:border-box;margin-top:4px;padding:12px;border:0;border-radius:12px;background:var(--nt);color:var(--nti);font-size:18px;line-height:1.65;resize:none;user-select:text;-webkit-user-select:text;outline:0"></textarea>
${(t.p.x || t.p.of || t.p.lead) && !D.priv(t.p) && X`<p class="mut" style="flex:none;margin-top:6px;font-size:14px">${T('कॉल के बाद नोट की पहली पंक्ति अकादमी के रोजनामचा में भी जाती है।', 'After a call, the first line of this note also goes to the academy diary.')}</p>`}
<div class="bar" style="flex:none;margin:8px -14px 0;padding:4px 14px 2px">${[T('फिर फ़ोन करना है', 'Call again'), T('फ़ोन नहीं उठाया', 'Did not answer'), T('फ़ीस पर बात हुई', 'Talked about fees'), T('कल आएँगे', 'Coming tomorrow'), T('अभिभावक से बात हुई', 'Spoke to guardian'), T('पता भेजना है', 'Send address')].map(w => X`<button class="chip n sm" style="min-height:44px" onClick=${() => { const e = t.el, i = e ? e.selectionStart : t.pos, a = t.t.slice(0, i), g = (a && !/\s$/.test(a) ? ', ' : '') + w; t.t = a + g + t.t.slice(i); t.pos = i + g.length; draw(); setTimeout(() => { if (t.el) t.el.setSelectionRange(t.pos, t.pos); }, 40); }}>${w}</button>`)}</div>
<div class="g2" style="flex:none;margin-top:10px"><button class="chip big sm" onClick=${async () => { const r = await nb('speak'); if (r.ok) { const e = t.el, i = e ? e.selectionStart : t.pos; t.t = t.t.slice(0, i) + r.v + ' ' + t.t.slice(i); draw(); } else if (r.code === 'NONE') say(T('फ़ोन में आवाज़ से लिखने की सुविधा नहीं मिली', 'Speech input not available')); }}>${T('बोलकर लिखें', 'Speak')}</button><button class="chip big a" onClick=${() => { const k = noteKeep(); back(); say(k === 2 ? T('नोट सहेजा। आधार जैसा 12 अंक का नंबर हटा दिया, वह कहीं नहीं रखा जाता।', 'Note saved. A 12-digit Aadhaar-like number was removed; it is never stored.') : T('नोट सहेजा', 'Note saved'), k === 2 ? 4500 : undefined); }}>${T('सहेजें', 'Save')}</button></div>`, 'fix', 'height:100%;max-height:100%');

// ================= व्यक्ति का बॉक्स: चार विकल्प =================
function Person(t) {
  const p = t.p = fresh(t.p), n = t.num, fav = D.favOf(p), blk = p.nums.some(z => G.blocked.includes(key(z))), at = D.schOf(p), two = (G.info.sims || []).length > 1;
  const act = [[T('कॉल', 'Call'), '#0b7a3e', I.call, () => dial(n)], ['WhatsApp', '#0f6b5c', I.wa, () => wa(n)], ['Telegram', '#1b6fa3', I.tg, () => { if (!A.telegram(n)) say(T('Telegram फ़ोन में नहीं मिला', 'Telegram not found')); }], ['SMS', '#a34a08', I.sms, () => A.sms(n, '')]];
  const hn = histOf(p).length, mini = (t, d, f, c = '', o) => X`<button class=${'mini ' + c} aria-pressed=${o} onClick=${f}>${Sv(d, 23, 2.1)}<span>${t}</span></button>`;
  return Sheet(X`<div class="hd" style="gap:12px;margin-bottom:12px">${Av(p, 56)}<div class="main"><h2 class="nm" style="font-size:22px">${p.name}</h2>${p.tag && (p.tag.t || p.tag.hos) && X`<span class="nl">${Tag(p.tag, 1)}</span>`}${p.name !== pretty(n) && X`<span class="num" style="font-size:17px;font-weight:600">${pretty(n)}</span>`}${p.info !== pretty(n) && X`<span class="sub">${p.info}</span>`}</div>${Close()}</div>
${p.nums.length > 1 && X`<div class="g3" style="margin-bottom:10px">${p.nums.slice(0, 6).map(z => X`<button class=${'chip sm num ' + (z === n ? 'a' : '')} style="min-height:44px;font-size:16px" onClick=${() => up({ num: z })}>${pretty(z)}</button>`)}</div>`}
<div class="g4 four">${act.map(([l, b, d, f]) => X`<button class="tile" onClick=${f} disabled=${!n}><span style=${{ backgroundColor: b }}>${Fl(d, 29)}</span><span>${l}</span></button>`)}</div>
<button class="chip w big a ib" style="margin-top:12px" disabled=${!n} onClick=${() => sendOpen(p, n)}>${Sv(IC.send, 22, 2.2)}${T('लिंक भेजें', 'Send links')}</button>
${p.x && Fee(p.x)}${p.of && p.of.slice(0, 3).map(x => Fee(x, 1))}
${NoteBox(p, 76)}
${at > 0 && X`<button class="lnk" style="padding:0;display:block" onClick=${() => remOpen(p, n)}>${T('शेड्यूल: ', 'Scheduled: ') + U.when(at)}</button>`}
${p.x && X`<button class="chip w" style="margin-top:9px" onClick=${() => open('rec', { k: p.x.key })}>${T('छात्र का पूरा रिकॉर्ड', 'Full student record')}</button>`}
${p.of && p.of.slice(0, 3).map(x => X`<button class="chip w" style="margin-top:9px" onClick=${() => open('rec', { k: x.key })}>${x.name + T(' का रिकॉर्ड', "'s record")}</button>`)}
${p.lead && LeadBar(p.lead)}${p.lead && p.lead.note && X`<p class="mut" style="margin-top:6px;font-size:14px;line-height:1.5">${T('लीड्स का नोट: ', 'Leads note: ') + p.lead.note.slice(0, 200)}</p>`}${p.lead && X`<button class="chip w a" style="margin-top:8px" onClick=${() => admit(p)}>${T('दाख़िला करें', 'Admit student')}</button>`}
${!p.x && !p.of && !p.lead && X`<div class="g4 nr" style="margin-top:8px">${['नया छात्र', 'अभिभावक', 'सप्लायर', 'निजी'].map(k => X`<button class=${'chip sm ' + (p.kind === k ? 'a' : '')} style="padding:3px 2px" onClick=${() => { p.nums.forEach(z => A.metaSet(z, 'kind', p.kind === k ? '' : k)); D.readDb(); D.build(); D.soon(); draw(); }}>${D.kindT(k)}</button>`)}</div>`}
${(p.x || p.of || p.lead) && X`<button class=${'chip w sm ' + (D.priv(p) ? 'a' : '')} aria-pressed=${D.priv(p)} style="margin-top:8px" onClick=${() => { const on = !D.priv(p); p.nums.forEach(z => A.metaSet(z, 'kind', on ? 'निजी' : '')); D.readDb(); D.build(); draw(); say(on ? T('निजी रखा, इसकी कॉल अकादमी की शीट में नहीं जाएगी', 'Personal. Calls will not go to the academy sheet') : T('निजी हटाया', 'No longer personal')); }}>${D.priv(p) ? T('निजी है, हटाएँ', 'Personal, remove') : T('निजी रखें', 'Keep personal')}</button>`}
<div class="g4 nr" style="margin-top:10px">${mini(T('वीडियो', 'Video'), IC.cam, () => open('vid', { p, num: n }))}${mini(T('शेड्यूल', 'Schedule'), IC.bell, () => remOpen(p, n))}${mini(T('इतिहास', 'History'), IC.hist, () => hn ? open('his', { p }) : say(T('इनसे अभी कोई कॉल दर्ज नहीं है', 'No calls with them yet')))}${mini(T('पसंदीदा', 'Favourite'), IC.star, () => { p.nums.forEach(z => A.metaSet(z, 'fav', fav ? '0' : '1')); D.readDb(); draw(); }, fav ? 'on' : '', !!fav)}
${mini('UPI', IC.rs, () => open('upi', { num: n }))}${mini(T('कॉपी', 'Copy'), IC.copy, () => copyN(n))}${mini(p.cid || p.x ? T('बदलें', 'Edit') : T('नाम सहेजें', 'Save name'), p.cid || p.x ? IC.pen : IC.user, () => p.x ? open('adm', { f: formOf(p.x) }) : edit(p))}${mini(blk ? T('ब्लॉक हटाएँ', 'Unblock') : T('ब्लॉक', 'Block'), IC.ban, () => blockGo(p, n, blk), 'bd')}</div>
${two && X`<div class="g2" role="group" aria-label=${T('कॉल किस SIM से', 'SIM for calls')} style="margin-top:10px">${[1, 2].map(i => X`<button aria-pressed=${S.sim === i} class=${'chip ' + (S.sim === i ? 'a' : '')} onClick=${() => { A.kvSet('sim', String(i)); set({ sim: i }); }}>${'SIM ' + i}</button>`)}</div>`}`);
}

const copyN = n => { A.copy(n); say(T('नंबर कॉपी हुआ', 'Number copied')); };
async function blockGo(p, n, blk) { for (const z of p.nums) await nb('block', z, !blk); await D.readBlocked(); say(G.blocked.includes(key(n)) ? T('ब्लॉक हुआ, अब इसकी घंटी नहीं बजेगी', 'Blocked. It will not ring any more') : blk ? T('ब्लॉक हट गया', 'Unblocked') : T('ब्लॉक करने के लिए पहले यह ऐप डायलर बनाइए', 'Make this app the default dialer first')); }

// ---------- फ़ीस: केवल दिखती है, जुड़ती अकादमी ऐप में है ----------
function feeOpen(x) {
  const r = +A.openFee(x.key); S.feeAt = r ? Date.now() : 0;
  if (r === 1) { A.copy(x.name); say(T('अकादमी ऐप खुला है। नाम कॉपी है, वहाँ खोज में चिपकाइए।', 'Academy app opened. The name is copied, paste it in search there.'), 5000); }
  else if (!r) say(T('ALFA अकादमी ऐप फ़ोन में नहीं मिला', 'ALFA Academy app not found'), 4000);
}
const sd = d => U.dhi(d).replace(' ' + new Date().getFullYear(), '');
const feeMsg = (x, f) => D.tpl('tpl_fee') + '\n' + T('छात्र: ', 'Student: ') + x.name + '\n' + T('बाकी: ', 'Due: ') + D.rs(f.due);
function Fee(x, nm) {
  const f = G.fees[x.key], due = f && f.due > 0, st = !f || f.due == null ? '' : due ? 'due' : 'ok', n = D.guards(x)[0] || D.stuNum(x), rem = due && n && !D.priv(D.who(n));
  const l = f ? [[due && f.next && f.next < U.iso() ? T('तारीख़ बीती', 'Was due on') : T('अगली तारीख़', 'Next date'), sd(f.next)], [T('महीने की फ़ीस', 'Monthly fee'), D.rs(f.mon)], [T('आख़िरी जमा', 'Last paid'), [D.rs(f.last), sd(f.lastAt)].filter(Boolean).join(', ')], [T('अब तक जमा', 'Paid so far'), D.rs(f.paid)], [T('योजना', 'Plan'), f.plan]].filter(z => z[1]) : [];
  return X`<section class=${'fee ' + st} aria-label=${T('फ़ीस', 'Fees')}><div style="display:flex;align-items:baseline;gap:10px"><b>${D.feeT(x)}</b><span class="mut" style="flex:1;min-width:0;text-align:right;font-size:14px;font-weight:600">${nm ? x.name + T(' की फ़ीस', "'s fees") : T('फ़ीस', 'Fees')}</span></div>${l.length > 0 && X`<dl>${l.map(([a, b]) => X`<div><dt>${a}</dt><dd>${b}</dd></div>`)}</dl>`}
<div class="g2" style=${{ marginTop: '11px', ...(rem ? {} : { display: 'block' }) }}>${rem && X`<button class="chip" onClick=${() => wa(n, feeMsg(x, f))}>${T('याद भेजें', 'Send reminder')}</button>`}<button class="chip w a ib" onClick=${() => feeOpen(x)}>${Sv(IC.plus, 19, 2.8)}${T('फ़ीस जोड़ें', 'Add fee')}</button></div></section>`;
}

// ---------- दबाकर रखने पर विकल्प ----------
function Menu(t) {
  const p = t.p = fresh(t.p), n = t.num, o = (l, d, f, fl) => X`<button class="op" style="box-shadow:none" onClick=${f}><i>${fl ? Fl(d, 20) : Sv(d, 21, 2.1)}</i><span style="min-width:0">${l}</span></button>`;
  return Sheet(X`<div class="hd" style="gap:12px;margin-bottom:10px">${Av(p, 46)}<div class="main"><h2 class="nm" style="font-size:20px">${p.name}</h2><span class="sub">${n ? pretty(n) : T('नंबर छिपा हुआ है', 'Number is hidden')}</span></div>${Close()}</div>
${n ? X`<div class="in2 g2" style="gap:0;padding:5px 0">${o(T('कॉल करें', 'Call'), I.call, () => dial(n), 1)}${o(T('SMS लिखें', 'Write SMS'), I.sms, () => { A.sms(n, ''); close(); }, 1)}${o('WhatsApp', I.wa, () => { wa(n); close(); }, 1)}${o(T('लिंक भेजें', 'Send links'), IC.send, () => sendOpen(p, n))}
${o(T('नोट लिखें', 'Write note'), IC.note, () => noteOpen(p))}${o(T('शेड्यूल', 'Schedule'), IC.bell, () => remOpen(p, n))}${o(T('कॉल इतिहास', 'Call history'), IC.hist, () => histOf(p).length ? open('his', { p }) : say(T('इनसे अभी कोई कॉल दर्ज नहीं है', 'No calls with them yet')))}${o(T('नंबर कॉपी', 'Copy'), IC.copy, () => { copyN(n); close(); })}
${o(p.cid || p.x ? T('नाम बदलें', 'Edit name') : T('नाम सहेजें', 'Save name'), p.cid || p.x ? IC.pen : IC.user, () => p.x ? open('adm', { f: formOf(p.x) }) : edit(p))}${o(T('सब विकल्प', 'All options'), IC.go, () => person(p, n))}</div>` : X`<p class="no">${T('नंबर छिपा है, इसलिए कोई विकल्प नहीं।', 'The number is hidden, so there is nothing to do.')}</p>`}`);
}
// ---------- एक व्यक्ति की सारी कॉल ----------
const histOf = p => { const k = new Set(p.nums.map(key)); return G.calls.filter(c => k.has(key(c.n))); };
const His = t => { const l = histOf(t.p), s = l.reduce((a, c) => a + (c.d || 0), 0), ms = l.filter(c => c.t === 3 || c.t === 5).length; return Sheet(X`${Hd(t.p.name + ': ' + T('कॉल इतिहास', 'call history'))}
<div class="g3" style="flex:none;margin:6px 0 10px">${[[l.length, T('कॉल', 'calls')], [s ? U.dur(s) : '0', T('कुल बात', 'talk time')], [ms, T('छूटी', 'missed')]].map(([a, b]) => X`<div class="fee" style="margin:0;padding:9px 6px;text-align:center"><div class="num" style="font-size:18px;line-height:1.4">${a}</div><div class="mut" style="font-size:14px">${b}</div></div>`)}</div>
<div class="sc"><div class="in2">${l.slice(0, 100).map(c => X`<div class="line" style="min-height:52px;padding:4px 14px;gap:10px;justify-content:space-between"><span style=${{ fontWeight: 600, color: c.t === 3 || c.t === 5 ? 'var(--badi)' : 'var(--ink)' }}>${CT(c)}${c.d ? X`<span class="mut" style="font-weight:500;font-size:14px">${', ' + U.dur(c.d)}</span>` : ''}</span><span class="mut" style="font-size:15px">${U.when(c.at).replace(' बजे', '')}</span></div>`)}</div></div>`, 'fix'); };

// ---------- पसंदीदा लिंक भेजना ----------
const sendOpen = (p, num) => open('snd', { p, num, sel: {} });
const LIC = u => /wa\.me|whatsapp/i.test(u) ? [I.wa, '#0f6b5c'] : /t\.me|telegram/i.test(u) ? [I.tg, '#1b6fa3'] : /youtu/i.test(u) ? ['M8 5l11 7-11 7z', '#b3201b'] : /instagram/i.test(u) ? ['M7 3h10a4 4 0 0 1 4 4v10a4 4 0 0 1-4 4H7a4 4 0 0 1-4-4V7a4 4 0 0 1 4-4zM12 7.500a4.500 4.500 0 1 0 0 9 4.500 4.500 0 0 0 0-9zm0 2a2.500 2.500 0 1 1 0 5 2.500 2.500 0 0 1 0-5z', '#a81f6d'] : /facebook|fb\./i.test(u) ? ['M14 21v-8h3l.5-3.500H14V7.500c0-1 .4-1.700 1.800-1.700h1.800V2.700C17.200 2.600 16.200 2.500 15.200 2.500c-2.900 0-4.700 1.700-4.700 4.700v2.300H7.500V13h3v8z', '#2350a8'] : /maps|goo\.gl/i.test(u) ? ['M12 2a7 7 0 0 0-7 7c0 5 7 13 7 13s7-8 7-13a7 7 0 0 0-7-7zm0 4.500a2.500 2.500 0 1 1 0 5 2.500 2.500 0 0 1 0-5z', '#0b7a3e'] : ['M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM4 12c0-1 .2-1.900.5-2.700L9 14v1.500l2 2v2.400A8 8 0 0 1 4 12zm13.900 5.300c-.3-.8-1-1.300-1.900-1.300h-1v-3H9v-2h2V9h3l2-2.500A8 8 0 0 1 17.900 17.300z', '#4b4f63'];
function Snd(t) {
  const l = D.links(), pk = l.filter(z => t.sel[z.id]), k = pk.length, need = f => k ? f(D.linkMsg(pk)) : say(T('पहले एक या ज़्यादा लिंक चुनिए', 'Choose one or more links first'));
  const form = id => X`<div class="pk" style="padding:10px 12px 12px;display:grid;gap:8px"><input class="fi" aria-label=${T('नाम', 'Name')} placeholder=${T('नाम, जैसे: दरोगा बैच का ग्रुप', 'Name, e.g. Daroga batch group')} value=${t.f.n} onInput=${e => { t.f.n = e.target.value; }}/><textarea class="fi" rows="2" style="resize:none;line-height:1.45" aria-label=${T('लिंक या संदेश', 'Link or message')} placeholder=${T('लिंक या संदेश', 'Link or message')} value=${t.f.u} onInput=${e => { t.f.u = e.target.value; }}></textarea>
<div class="g3">${id ? X`<button class="chip bd sm" onClick=${() => { const z = l.find(q => q.id === id); D.linkDel(id); delete t.sel[id]; up({ f: null }); say(D.linkN(z) + T(' हटाया', ' removed')); }}>${T('हटाएँ', 'Delete')}</button>` : X`<button class="chip sm" onClick=${async () => { const r = await nb('clip'); if (r.v) { t.f.u = r.v.trim().slice(0, 600); draw(); } else say(T('कॉपी किया हुआ कुछ नहीं मिला', 'Nothing copied')); }}>${T('चिपकाएँ', 'Paste')}</button>`}<button class="chip sm" onClick=${() => up({ f: null })}>${T('रुकें', 'Cancel')}</button><button class="chip a sm" onClick=${() => { if (!t.f.n.trim() || !t.f.u.trim()) return say(T('नाम और लिंक दोनों लिखिए', 'Enter both a name and a link')); const i = D.linkPut(id, t.f.n, t.f.u); up({ f: null, sel: Object.assign({}, t.sel, { [i]: 1 }) }); }}>${T('सहेजें', 'Save')}</button></div></div>`;
  return Sheet(X`${Hd(LG.en ? 'Send to ' + t.p.name : t.p.name + ' को भेजें')}
<div class="sc" style="margin:6px -14px 0;padding:4px 14px 12px"><div class="in2">${l.map(z => { if (t.f && t.f.id === z.id) return form(z.id); const [d, c] = LIC(z.u), on = !!t.sel[z.id]; return X`<div class="pk" key=${z.id} style="display:flex;align-items:center"><button class="pick" style="flex:1;min-width:0;box-shadow:none" role="checkbox" aria-checked=${on} onClick=${() => up({ sel: Object.assign({}, t.sel, { [z.id]: on ? 0 : 1 }) })}><span class=${'tk ' + (on ? 'on' : '')}>${Sv(IC.ok, 17, 3.4)}</span><span class="av" style=${{ width: '36px', height: '36px', backgroundColor: c }}>${Fl(d, 19)}</span><span class="main"><span style="font-size:16.5px;font-weight:600;line-height:1.35;overflow:hidden;text-overflow:ellipsis;white-space:nowrap">${D.linkN(z)}</span><span class="sub" style="font-size:13px">${z.u.replace(/^https?:\/\/(www\.)?/, '')}</span></span></button><button class="ic" aria-label=${D.linkN(z) + T(' बदलें', ' edit')} style="color:var(--mut)" onClick=${() => up({ f: { id: z.id, n: D.linkN(z), u: z.u } })}>${Sv(IC.pen, 20, 2)}</button></div>`; })}
${t.f && !t.f.id ? form() : X`<button class="op" style="color:var(--ac)" onClick=${() => up({ f: { n: '', u: '' } })}><i>${Sv(IC.plus, 21, 2.6)}</i>${T('नया लिंक जोड़ें', 'Add a new link')}</button>`}</div></div>
${!t.f && X`<div style="flex:none;display:grid;grid-template-columns:1fr 1.25fr 2.1fr;gap:7px;padding-top:4px"><button class="chip big or sm" onClick=${() => need(m => { A.sms(t.num, m); close(); })}>SMS</button><button class="chip big te sm" onClick=${() => need(m => { A.copy(m); if (A.telegram(t.num)) { close(); say(T('संदेश कॉपी है, Telegram में चिपकाइए', 'Message copied, paste it in Telegram'), 4500); } else say(T('Telegram फ़ोन में नहीं मिला', 'Telegram not found')); })}>Telegram</button><button class="chip big wa ib" style="gap:6px;font-size:17px;white-space:nowrap" onClick=${() => need(m => { wa(t.num, m); close(); })}>${Fl(I.wa, 22)}${'WhatsApp' + (k ? ' (' + k + ')' : '')}</button></div>`}`, 'fix');
}

// ---------- नाम सहेजना / बदलना ----------
function edit(p) { open('edit', { p, name: p.cid || p.lead || p.of ? p.name : (p.unk && /^[\d+]/.test(p.name) ? '' : p.name), nums: p.nums.length ? p.nums.slice() : [''], cid: p.cid }); }
const Edit = t => Sheet(X`${Hd(t.cid ? T('कॉन्टैक्ट बदलें', 'Edit contact') : T('नया कॉन्टैक्ट', 'New contact'))}
<label class="lb">${T('नाम', 'Name')}<input class="fi" value=${t.name} onInput=${e => { t.name = e.target.value; }} ref=${e => { if (e && !t.foc) { t.foc = 1; if (!t.name) e.focus(); } }}/></label>
${t.nums.map((n, i) => X`<label class="lb" style="margin-top:6px">${T('नंबर', 'Number') + (t.nums.length > 1 ? ' ' + (i + 1) : '')}<input class="fi" type="tel" value=${n} onInput=${e => { t.nums[i] = e.target.value; }}/></label>`)}
<button class="lnk" style="padding:0" onClick=${() => { t.nums.push(''); draw(); }}>${T('एक और नंबर', 'Add another number')}</button>
<button class="chip w big a" style="margin-top:6px" onClick=${() => editSave(t)}>${T('सहेजें', 'Save')}</button>`);
async function editSave(t) {
  const name = t.name.trim(), nums = t.nums.map(s => s.trim()).filter(s => U.dig(s).length > 2);
  if (!name) return say(T('नाम लिखिए', 'Enter a name')); if (!nums.length) return say(T('नंबर लिखिए', 'Enter a number'));
  const r = t.cid ? await nb('updateContact', String(t.cid), name, JSON.stringify(nums)) : await nb('saveContacts', JSON.stringify([{ name, nums }]), YY().st.email || '');
  if (!r.ok) return say(/ermission|denied/i.test(r.msg || '') ? T('कॉन्टैक्ट की अनुमति दीजिए: साइड पैनल, "फ़ोन की अनुमतियाँ"', 'Allow contacts: side panel, "Phone permissions"') : r.msg || T('नहीं सहेजा गया', 'Not saved'), 4000);
  await D.reload('phone'); person(D.who(nums[0])); say(T('सहेजा', 'Saved'));
}

// ---------- छूटी कॉल का जवाब ----------
function Reply(t) {
  const l = D.replies(), c = l.find(z => z.k === t.i) || l[0], go1 = f => { D.replied(t.num); f(c.t); close(); };
  const ed = (k, own) => X`<div style="display:grid;gap:8px;padding:10px;border-radius:18px;background:var(--sf);box-shadow:var(--s1)"><textarea class="fi" rows="3" style="resize:none;line-height:1.45" aria-label=${T('जवाब', 'Reply')} placeholder=${T('अपना जवाब लिखिए', 'Write your reply')} ref=${e => { if (e && !t.foc) { t.foc = 1; e.focus(); } }} value=${t.v} onInput=${e => { t.v = e.target.value; }}></textarea><div class="g3">${k ? X`<button class=${'chip sm ' + (own ? 'bd' : '')} onClick=${() => { D.replyDel(k); up({ e: '' }); }}>${own ? T('हटाएँ', 'Delete') : T('पहले जैसा', 'Reset')}</button>` : X`<button class="chip sm" onClick=${async () => { const r = await nb('speak'); if (r.ok) { t.v = (t.v + ' ' + r.v).trim(); draw(); } }}>${T('बोलकर', 'Speak')}</button>`}<button class="chip sm" onClick=${() => up({ e: '' })}>${T('रुकें', 'Cancel')}</button><button class="chip sm a" onClick=${() => { if (!t.v.trim()) return say(T('पहले जवाब लिखिए', 'Write the reply first')); up({ i: D.replyPut(k, t.v), e: '' }); }}>${T('सहेजें', 'Save')}</button></div></div>`;
  return Sheet(X`${Hd(LG.en ? 'Reply to ' + t.p.name : t.p.name + ' को जवाब')}
<div class="sc" style="margin:4px -14px 0;padding:4px 14px 12px;display:grid;gap:9px;align-content:start">${l.map(z => t.e === z.k ? ed(z.k, z.own) : X`<div class=${'ans ' + (z === c ? 'on' : '')} key=${z.k}><button aria-pressed=${z === c} onClick=${() => up({ i: z.k })}>${z.t}</button><button class="ic" aria-label=${T('यह जवाब बदलें', 'Edit this reply')} style="color:var(--mut)" onClick=${() => up({ e: z.k, v: z.t, foc: 0 })}>${Sv(IC.pen, 20, 2)}</button></div>`)}
${t.e === 'new' ? ed('') : X`<button class="chip w ib" style="color:var(--ac)" onClick=${() => up({ e: 'new', v: '', foc: 0 })}>${Sv(IC.plus, 20, 2.6)}${T('नया जवाब जोड़ें', 'Add a new reply')}</button>`}</div>
${!t.e && X`<div class="g12" style="flex:none;padding-top:4px"><button class="chip big or" onClick=${() => go1(m => A.sms(t.num, m))}>SMS</button><button class="chip big wa ib" onClick=${() => go1(m => wa(t.num, m))}>${Fl(I.wa, 22)}${T('WhatsApp में खोलें', 'Open in WhatsApp')}</button></div>
<p class="mut" style="flex:none;margin-top:8px;font-size:14px;text-align:center">${T('भेजने का बटन आप ख़ुद दबाएँगे', 'You press send yourself')}</p>`}`, 'fix');
}

// ---------- शेड्यूल ----------
function remOpen(p, n) { p = fresh(p); if (!num1(p)) return say(T('छिपे नंबर पर शेड्यूल नहीं होता', 'Cannot schedule a hidden number')); const at = D.schOf(p), d = at > Date.now() ? new Date(at) : null; open('rem', { p, tel: D.full(n || num1(p)), d: d ? U.iso(d) : '', h: d ? U.hm(d) : '' }); }
function presets() { const f = (n, H) => { const d = new Date(); d.setDate(d.getDate() + n); d.setHours(H, 0, 0, 0); return d; }, now = new Date().getHours(); return [now < 18 ? f(0, 18) : f(1, 18), f(1, 10), f(3, 10)]; }
const Rem = t => { const had = D.schOf(t.p), v = t.d && t.h ? +new Date(t.d + 'T' + t.h) : 0; return Sheet(X`${Hd(t.p.name + ': ' + T('कॉल शेड्यूल', 'schedule call'))}
<div class="g3" style="margin-top:4px">${presets().map(d => X`<button class=${'chip sm ' + (+d === v ? 'a' : '')} onClick=${() => up({ d: U.iso(d), h: U.hm(d) })}>${U.when(+d)}</button>`)}</div>
<div class="g2" style="gap:10px;margin-top:8px"><label class="lb">${T('तारीख़', 'Date')}<input class="fi" type="date" min=${U.iso()} value=${t.d} onInput=${e => up({ d: e.target.value, h: t.h || '10:00' })}/></label><label class="lb">${T('समय', 'Time')}<input class="fi" type="time" value=${t.h} onInput=${e => up({ h: e.target.value, d: t.d || U.iso() })}/></label></div>
${NoteBox(t.p, 88)}
<div class="g12" style="margin-top:10px"><button class="chip big bd" onClick=${() => { t.p.nums.forEach(n => A.schDel(key(n))); D.readDb(); back(); say(had ? T('शेड्यूल हटाया', 'Schedule removed') : T('कोई शेड्यूल नहीं था', 'Nothing was scheduled')); }}>${T('हटाएँ', 'Remove')}</button><button class="chip big a" onClick=${() => { if (!v) return say(T('पहले तारीख़ और समय चुनिए', 'Choose a date and time first')); if (v < Date.now()) return say(T('यह समय बीत चुका है', 'That time has passed')); t.p.nums.forEach(n => A.schDel(key(n))); A.schSet(t.tel || num1(t.p), t.p.name, String(v)); D.readDb(); back(); say(T('शेड्यूल: ', 'Scheduled: ') + U.when(v)); }}>${had ? T('नया समय सहेजें', 'Save new time') : T('शेड्यूल करें', 'Schedule')}</button></div>`); };
const Sch = () => { const l = Object.values(G.db.sch).sort((a, b) => a.at - b.at); return Sheet(X`${Hd(T('शेड्यूल की हुई कॉल', 'Scheduled calls'))}<div class="sc">
${l.map(s => { const p = D.who(s.tel || s.num), q = p.unk ? Object.assign({}, p, { name: s.name || p.name }) : p; return X`<div style="display:flex;align-items:center;gap:8px;min-height:62px;border-top:1px solid var(--ln)"><button onClick=${() => person(p, s.tel)} style="flex:1;min-width:0;display:flex;align-items:center;gap:8px">${Av(q)}<span class="main">${Nm(q.name)}<span style="font-size:15px;color:var(--ac);font-weight:600">${U.when(s.at)}</span></span></button><button class="chip n" onClick=${() => remOpen(q, s.tel)}>${T('बदलें', 'Change')}</button></div>`; })}
${!l.length && X`<p style="padding:18px 4px;font-size:17px">${T('कोई कॉल शेड्यूल नहीं है।', 'No calls scheduled.')}</p>`}</div>
<button class="chip w big a" style="flex:none;margin-top:10px" onClick=${() => { set({ st: [], tab: 'c', q: '' }); say(T('नाम छुएँ, फिर "शेड्यूल" दबाएँ', 'Tap a name, then "Schedule"')); }}>${T('नई कॉल शेड्यूल करें', 'Schedule a new call')}</button>`, 'fix'); };

// ---------- वीडियो, UPI ----------
const meetNew = () => A.open('https://meet.google.com/new');
const Vid = t => Sheet(X`${Hd(LG.en ? 'Video call to ' + t.p.name : t.p.name + ' को वीडियो कॉल')}<div style="display:grid;gap:9px;margin-top:4px">
<button class="chip big wa" style="min-height:58px;font-size:19px" onClick=${() => { if (A.waVideo(t.num)) close(); else { say(T('सीधी वीडियो कॉल नहीं खुली, इसलिए चैट खोल रहे हैं। वहाँ ऊपर कैमरे वाला बटन दबाइए।', 'Direct video did not open, opening the chat. Tap the camera button there.'), 4500); setTimeout(() => wa(t.num), 900); } }}>${T('WhatsApp वीडियो', 'WhatsApp video')}</button>
<button class="chip big" style="min-height:58px;font-size:19px;background:#1b6fa3;color:#fff" onClick=${() => open('grp', { sel: { [t.p.id]: 1 }, q: '' })}>${T('Google Meet वीडियो', 'Google Meet video')}</button>
<button class="chip big" onClick=${() => open('grp', { sel: { [t.p.id]: 1 }, q: '' })}>${T('और लोगों को जोड़कर ग्रुप कॉल', 'Group call with more people')}</button></div>`);
const mlink = s => (/(?:https:\/\/)?meet\.google\.com\/[a-z]{3}-[a-z]{4}-[a-z]{3}/.exec(s || '') || [''])[0].replace(/^(?!https)(?=.)/, 'https://');
function Grp(t) {
  const n = Object.keys(t.sel).filter(k => t.sel[k]).length;
  if (t.go) {
    const link = mlink(t.link), l = G.people.filter(p => t.sel[p.id]);
    return Sheet(X`${Hd(T('Meet का लिंक भेजें', 'Send the Meet link'))}
<p class="mut" style="font-size:15px;line-height:1.45">${T('Meet खोलकर लिंक कॉपी कीजिए और यहाँ चिपकाइए। फिर हर नाम के आगे "भेजें" दबाइए।', 'Open Meet, copy the link and paste it here. Then press "Send" for each person.')}</p>
<div class="g2" style="margin-top:8px"><button class="chip" style="background:#1b6fa3;color:#fff" onClick=${meetNew}>${T('नया Meet खोलें', 'Open new Meet')}</button><button class="chip a" onClick=${async () => { const r = await nb('clip'), m = mlink(r.v); if (m) { kvs('meet', m); up({ link: m }); } else say(T('कॉपी किए हुए में Meet का लिंक नहीं मिला', 'No Meet link in what you copied')); }}>${T('लिंक चिपकाएँ', 'Paste link')}</button></div>
<input class="fi" style="margin-top:8px" value=${t.link} placeholder="https://meet.google.com/abc-defg-hij" onInput=${e => up({ link: e.target.value })}/>
<div class="sc" style="margin-top:8px">${l.map(p => X`<div style="display:flex;align-items:center;gap:10px;min-height:56px;border-top:1px solid var(--ln)">${Av(p, 38)}<span class="nm" style="flex:1;min-width:0">${p.name}</span><button class=${'chip n ' + ((t.sent || {})[p.id] ? '' : 'wa')} onClick=${() => { if (!link) return say(T('पहले Meet का लिंक चिपकाइए', 'Paste the Meet link first')); wa(num1(p), D.tpl('tpl_meet').replace('{लिंक}', link)); up({ sent: Object.assign({}, t.sent, { [p.id]: 1 }) }); }}>${(t.sent || {})[p.id] ? T('फिर भेजें', 'Send again') : T('भेजें', 'Send')}</button></div>`)}</div>
<button class="chip w big gr" style="flex:none;margin-top:10px" onClick=${() => link ? A.open(link) : say(T('पहले Meet का लिंक चिपकाइए', 'Paste the Meet link first'))}>${T('कॉल में जाएँ', 'Join the call')}</button>`, 'fix');
  }
  const hit = t.q.trim() ? U.finder(t.q) : () => 1, l = G.people.filter(p => p.nums.length && hit(p)).sort((a, b) => !!t.sel[b.id] - !!t.sel[a.id]).slice(0, 80);
  return Sheet(X`${Hd(T('ग्रुप वीडियो कॉल', 'Group video call'))}<p class="mut" style="font-size:15px">${T('लोग चुनिए। Meet का एक लिंक WhatsApp से जाएगा।', 'Choose people. One Meet link goes to them on WhatsApp.')}</p>
<input class="fi" style="margin:8px 0" value=${t.q} placeholder=${T('नाम खोजें', 'Search name')} onInput=${e => up({ q: e.target.value })}/>
<div class="sc">${l.map(p => X`<button key=${p.id} aria-pressed=${!!t.sel[p.id]} onClick=${() => up({ sel: Object.assign({}, t.sel, { [p.id]: t.sel[p.id] ? 0 : 1 }) })} style="display:flex;align-items:center;gap:12px;width:100%;min-height:52px;border-top:1px solid var(--ln)">${Av(p, 38)}<span class="nm" style="flex:1;min-width:0">${p.name}</span><span style=${{ flex: 'none', fontSize: '15px', fontWeight: 600, padding: '5px 10px', background: t.sel[p.id] ? 'var(--ac)' : 'var(--sf2)', color: t.sel[p.id] ? 'var(--aci)' : 'var(--ink)' }}>${t.sel[p.id] ? T('चुना', 'Chosen') : T('चुनें', 'Choose')}</span></button>`)}</div>
<button class="chip w big a" style="flex:none;margin-top:10px" onClick=${() => n ? open('grp', { sel: t.sel, go: 1, link: '', sent: {} }) : say(T('पहले लोग चुनिए', 'Choose people first'))}>${n ? T(n + ' लोगों को लिंक भेजें', 'Send link to ' + n) : T('पहले लोग चुनिए', 'Choose people first')}</button>`, 'fix');
}
const Upi = t => { const l = JSON.parse(A.upiApps()); return Sheet(X`${Hd(T('UPI ऐप खोलें', 'Open UPI app'))}<p class="mut" style="font-size:15px;line-height:1.45;margin-bottom:8px">${T('नंबर कॉपी हो जाएगा। UPI ऐप में चिपकाइए, पैसा आप ही भेजेंगे।', 'The number is copied. Paste it in the UPI app; you send the money yourself.')}</p>
<div class="g2">${l.map(a => X`<button class="chip big sm" onClick=${() => { A.copy(key(t.num)); A.openApp(a.p); close(); }}>${a.n}</button>`)}</div>${!l.length && X`<p class="no">${T('फ़ोन में कोई UPI ऐप नहीं मिला।', 'No UPI app found.')}</p>`}`); };

// ================= हाल की कॉल =================
function recents() {
  const o = []; for (const c of G.calls) { const l = o[o.length - 1], m = c.t === 3 || c.t === 5; if (l && l.k === key(c.n) && l.m === m && U.iso(new Date(l.c.at)) === U.iso(new Date(c.at))) l.x++; else o.push({ c, k: key(c.n), m, x: 1 }); } return o;
}
const CT = c => c.t === 2 ? T('गई', 'Outgoing') : c.t === 3 ? T('छूटी कॉल', 'Missed') : c.t === 5 ? T('काटी', 'Declined') : c.t === 6 ? T('ब्लॉक', 'Blocked') : T('आई', 'Incoming');
const kindIn = p => p.x || p.of ? 's' : p.lead || p.kind === 'नया छात्र' ? 'l' : p.unk && !p.kind ? 'u' : '';
function Recent() {
  const all = recents(), F = [['', T('सब', 'All')], ['m', T('छूटी', 'Missed')], ['s', T('छात्र', 'Students')], ['l', T('पूछताछ', 'Leads')], ['u', T('अनजान', 'Unknown')]], q = S.rf || '', l = q ? all.filter(r => q === 'm' ? r.m : kindIn(D.who(r.c.n)) === q) : all, fv = G.people.filter(D.favOf).slice(0, 8), days = [];
  for (const r of l.slice(0, S.max)) { const d = U.iso(new Date(r.c.at)), z = days[days.length - 1]; if (z && z.d === d) z.l.push(r); else days.push({ d, l: [r] }); }
  return X`<div class="scroll" onScroll=${more(l.length)}>
${fv.length > 0 && X`<div class="card g4" style="gap:4px;padding:12px 6px 8px">${fv.map(p => X`<button onClick=${() => person(p)} style="display:flex;flex-direction:column;align-items:center;gap:4px;min-height:74px;min-width:0">${Av(p, 50)}<span style="font-size:14px;font-weight:600;max-width:100%;overflow:hidden;text-overflow:ellipsis;white-space:nowrap">${p.name.split(' ')[0]}</span></button>`)}</div>`}
${all.length > 0 && X`<div class="bar">${F.map(([k, t]) => X`<button class=${'chip sm n ' + (q === k ? 'a' : '')} style="min-height:44px" aria-pressed=${q === k} onClick=${() => set({ rf: k, max: 60 })}>${t}</button>`)}</div>`}
${days.map(g => X`<div key=${g.d}><p class="day">${U.day(g.l[0].c.at)}</p><div class="card">${g.l.map(r => { const p = D.who(r.c.n), miss = r.m, c = r.c, rp = miss && r.k && D.repAt(c.n) > c.at; return Swp(p, c.n, X`<button class="row" style="flex:1;min-width:0" onClick=${() => person(p, c.n)}>${Av(p)}<span class="main">${Nm(p.name + (r.x > 1 ? ' (' + r.x + ')' : ''), miss ? 'var(--badi)' : '')}<span class="nl"><span role="img" aria-label=${CT(c)} style=${{ color: miss ? 'var(--badi)' : c.t === 2 ? 'var(--ac)' : c.t === 6 ? 'var(--mut)' : 'var(--oki)' }}>${Sv(miss ? 'M21 6l-8 8-7-7M5 14V6h8' : c.t === 2 ? 'M7 17L18 6M9 6h9v9' : c.t === 6 ? IC.ban : 'M17 7L6 18M15 18H6V9', 16, 2.8)}</span><span class="sub" style="flex:none">${U.clk(c.at).replace(' बजे', '')}</span>${Tag(p.tag)}<span class="sub" style="min-width:0">${[c.d ? U.dur(c.d) : miss || c.t === 2 ? '' : CT(c), c.s ? 'SIM ' + c.s : ''].filter(Boolean).join(', ')}</span></span></span></button>
${miss && r.k ? X`<button onClick=${() => go('m', { p, num: c.n })} class=${'chip n sm ' + (rp ? '' : 'gr')} style=${{ minHeight: '44px', marginRight: '12px', padding: '0 12px', ...(rp ? { color: 'var(--oki)' } : {}) }}>${rp ? T('जवाब दिया', 'Replied') : T('जवाब दें', 'Reply')}</button>` : r.k ? X`<button aria-label=${T('कॉल करें', 'Call')} onClick=${() => dial(c.n)} class="orb s" style="margin-right:12px">${Fl(I.call, 21)}</button>` : ''}`, c.at + r.k); })}</div></div>`)}
${!l.length && X`<p class="no">${!G.loaded ? T('कॉल-सूची आ रही है…', 'Loading calls…') : G.info.perms ? q ? T('इस तरह की कोई कॉल नहीं है।', 'No calls of this kind.') : T('अभी कोई कॉल नहीं है।', 'No calls yet.') : T('कॉल-सूची की अनुमति बाकी है।', 'Call log permission is pending.')}${G.loaded && !G.info.perms ? X`<button class="chip w a" style="margin-top:12px" onClick=${() => set({ setup: 1 })}>${T('अनुमतियाँ देखें', 'See permissions')}</button>` : ''}</p>`}</div>`;
}
function List() {
  const q = S.q.trim(), l = q ? G.people.filter(U.finder(q)) : G.people, k = key(q);
  return X`<div class="scroll" onScroll=${more(l.length)}>
${!q && X`<div style="display:flex;align-items:center;padding:4px 12px 10px 20px"><span class="mut" style="flex:1;font-size:15px;font-weight:600">${G.people.length + T(' नाम', ' names')}</span><button class="chip n a" onClick=${() => go('edit', { p: { nums: [] }, name: '', nums: [''] })}>${T('नया कॉन्टैक्ट', 'New contact')}</button></div>`}
${l.length > 0 && X`<div class="card">${l.slice(0, S.max).map(p => Row(p))}</div>`}
${!l.length && X`<p class="no">${!G.loaded ? T('सूची आ रही है…', 'Loading…') : T('इस नाम या नंबर का कोई नहीं मिला।', 'No one found with this name or number.')}${/^[\d+ ]{7,}$/.test(q) && k ? X`<button class="chip w gr" style="margin-top:12px" onClick=${() => person(D.who(q))}>${pretty(q) + T(' के विकल्प', ' options')}</button>` : ''}</p>`}</div>`;
}

// ================= कीपैड =================
const KEYS = [['1', ''], ['2', 'ABC'], ['3', 'DEF'], ['4', 'GHI'], ['5', 'JKL'], ['6', 'MNO'], ['7', 'PQRS'], ['8', 'TUV'], ['9', 'WXYZ'], ['*', ''], ['0', '+'], ['#', '']];
let hold = 0;
function Pad() {
  const d = S.dial, emg = d.length > 2 && A.emergency(d), m = d.length && !emg ? G.people.filter(p => U.t9hit(p, d)).slice(0, 40) : [], two = (G.info.sims || []).length > 1;
  const press = n => { A.vib(); set({ dial: (S.dial + n).slice(0, 20) }); }, call = s => S.dial ? (A.place(S.dial, s), set({ dial: '' })) : (() => { const c = G.calls.find(z => z.t === 2 && z.n); c ? set({ dial: c.n }) : say(T('पहले नंबर लिखिए', 'Enter a number first')); })();
  return X`<div style="flex:1;min-height:0;display:flex;flex-direction:column"><div class="scroll">${m.length > 0 && X`<div class="card">${m.map(p => Row(p, p.nums.map(pretty).join(', ')))}</div>`}
${!d && X`<p class="mut" style="padding:14px 18px;line-height:1.5">${T('नंबर लिखिए, या नाम के अक्षर दबाइए। जैसे रवि के लिए 7284।', 'Dial a number, or press the letters of a name. For Ravi, press 7284.')}</p>`}
${emg && X`<p class="box no" style="margin:10px 14px;font-weight:600">${T('आपातकालीन नंबर। कॉल तुरंत लगेगी।', 'Emergency number. The call goes at once.')}</p>`}
${d.length > 6 && !m.length && !emg && X`<button class="row" onClick=${() => person(D.who(d))}><span class="main"><span class="nm">${pretty(d)}</span><span class="sub">${T('चार विकल्प और नाम सहेजना', 'Four options and save name')}</span></span></button>`}</div>
<div style="flex:none;display:flex;align-items:center;height:54px;margin:0 12px 8px;padding:0 4px;border-radius:20px;background:var(--sf);box-shadow:var(--s1)"><button aria-label=${T('चिपकाएँ', 'Paste')} class="ic" onClick=${async () => { const r = await nb('clip'), v = (r.v || '').replace(/[^\d+*#०-९]/g, ''); v ? set({ dial: v.slice(0, 20) }) : say(T('कॉपी किया हुआ नंबर नहीं मिला', 'No copied number found')); }}>${Sv('M9 4h6v3H9zM9 5H6v15h12V5h-3', 24, 2)}</button><button onClick=${() => d && person(D.who(d))} aria-label=${T('इस नंबर के चार विकल्प', 'Four options for this number')} class="num" style=${{ flex: 1, minWidth: 0, height: '54px', textAlign: 'center', fontSize: d.length > 13 ? '24px' : '32px', letterSpacing: '1px', whiteSpace: 'nowrap', overflow: 'hidden' }}>${d || '\u00a0'}</button>
<button aria-label=${T('एक अंक मिटाएँ', 'Delete one digit')} class="ic" onClick=${() => set({ dial: d.slice(0, -1) })} onContextMenu=${e => { e.preventDefault(); set({ dial: '' }); }}>${Sv('M9 5h11v14H9l-6-7zM12 9.5l5 5M17 9.5l-5 5', 26, 2)}</button></div>
<div style="flex:none;display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:9px;padding:0 12px">${KEYS.map(([n, l]) => X`<button onClick=${() => { if (hold === 2) { hold = 0; return; } press(n); }} onContextMenu=${e => { e.preventDefault(); if (n === '0') { hold = 2; press('+'); setTimeout(() => { hold = 0; }, 900); } }} class="key"><span class="num" style="display:block;font-size:26px;font-weight:600">${n}</span><span class="mut" style="display:block;font-size:12px;min-height:13px">${l}</span></button>`)}</div>
<div style="flex:none;display:flex;gap:9px;padding:11px 12px 6px">${emg ? X`<button class="chip big" style="flex:1;background:#b3261e;color:#fff" onClick=${() => call(0)}>${T('अभी कॉल करें', 'Call now')}</button>` : two ? [1, 2].map(i => X`<button class=${'chip big ib ' + (i === 1 ? 'gr' : 'te')} style="flex:1" onClick=${() => call(i)}>${Fl(I.call, 21)}${T('SIM ' + i + ' से कॉल', 'Call with SIM ' + i)}</button>`) : X`<button class="chip big gr ib" style="flex:1" onClick=${() => call(0)}>${Fl(I.call, 22)}${T('कॉल करें', 'Call')}</button>`}</div></div>`;
}

// ================= अकादमी =================
function Aca() {
  const ld = D.leadList();
  return X`<div class="seg">${[['t', T('आज', 'Today')], ['l', T('पूछताछ ', 'Leads ') + ld.length], ['s', T('छात्र', 'Students')]].map(([k, t]) => X`<button aria-pressed=${S.seg === k} onClick=${() => set({ seg: k, max: 60 })}>${t}</button>`)}</div>
${S.seg === 't' ? Today() : S.seg === 'l' ? Leads(ld) : Students()}`;
}
function Today() {
  const l = D.today(), n = l.filter(r => !r.done).length;
  return X`<div class="scroll"><div class="card" style="padding:14px 18px;display:flex;align-items:baseline;gap:10px"><span style="font-size:42px;line-height:1;font-weight:700;color:var(--ac)">${n}</span><h1 style="font-size:19px;font-weight:600;font-family:inherit">${T('लोगों को आज फ़ोन करना है', 'people to call today')}</h1></div>
${l.length > 0 && X`<div class="card">${l.slice(0, 80).map(r => Swp(r.p, r.n, X`<button aria-label=${T('हो गया', 'Done')} aria-pressed=${r.done} class="ic" style="margin-left:6px" onClick=${() => { A.doneSet(r.k, !r.done); D.readDb(); draw(); }}><span style=${{ width: '26px', height: '26px', borderRadius: '8px', border: '2px solid var(--ac)', background: r.done ? 'var(--ac)' : 'transparent', color: r.done ? 'var(--aci)' : 'transparent', boxSizing: 'border-box', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>${Sv('M5 12.5l4.500 4.500L19 7.500', 18, 3.4)}</span></button>
<button class="row" style=${{ flex: 1, minWidth: 0, paddingLeft: '6px', opacity: r.done ? .5 : 1 }} onClick=${() => person(r.p, r.n)}><span class="main">${Nm(r.p.name)}<span class="nl" style="flex-wrap:wrap;gap:2px 6px"><span class="mut" style="font-size:15px">${r.why}</span>${Tag(r.p.tag)}</span></span></button><button aria-label=${T('कॉल करें', 'Call')} class="orb s" style="margin-right:12px" onClick=${() => dial(r.n)}>${Fl(I.call, 21)}</button>`, r.k))}</div>`}
${!l.length && X`<p class="no">${T('आज के लिए कोई फ़ोन बाकी नहीं है।', 'No calls pending for today.')}</p>`}</div>`;
}
/** पूछताछ की स्थिति: वही सूची जो लीड्स और अकादमी ऐप में है */
const StSel = l => X`<select class="fi" aria-label=${T('स्थिति', 'Stage')} value=${l.st} style="font-weight:600" onChange=${e => { D.leadSet(l.num, { st: e.target.value }); say(T('स्थिति: ', 'Stage: ') + D.leadStT(e.target.value)); }}>${(D.leadSts().some(z => z[0] === l.st) ? [] : [[l.st, l.st]]).concat(D.leadSts()).map(([k, t]) => X`<option value=${k}>${t}</option>`)}</select>`;
const plus = n => { const d = new Date(); d.setDate(d.getDate() + n); return U.iso(d); };
const NxSel = l => { const o = [['', T('फ़ोन तय नहीं', 'No call set')], [plus(0), T('आज फ़ोन', 'Call today')], [plus(1), T('कल फ़ोन', 'Tomorrow')], [plus(2), T('परसों फ़ोन', 'In 2 days')], [plus(7), T('हफ़्ते बाद', 'In a week')]]; return X`<select class="fi" aria-label=${T('अगला फ़ोन', 'Next call')} value=${l.next} onChange=${e => D.leadSet(l.num, { next: e.target.value })}>${(o.some(z => z[0] === l.next) ? [] : [[l.next, U.dhi(l.next).replace(/ \d{4}$/, '') + T(' को फ़ोन', ' call')]]).concat(o).map(([k, t]) => X`<option value=${k}>${t}</option>`)}</select>`; };
const LeadBar = l => X`<div class="g2" style="gap:6px;margin-top:6px">${StSel(l)}${l.ws && NxSel(l)}</div>`;
function Leads(ld) {
  const td = U.iso(), F = [['open', T('सब खुली', 'All open'), () => 1], ['due', T('आज फ़ोन', 'Call today'), l => l.next && l.next <= td], ['new', T('नई', 'New'), l => l.step === 0], ['hot', T('आने वाले', 'Likely to join'), l => l.step >= 2]].map(f => f.concat(ld.filter(f[2]).length)), f = F.find(z => z[0] === S.lf) || F[0], l0 = ld.filter(f[2]), w = D.leadWait();
  return X`<div class="scroll" onScroll=${more(l0.length)}>${SyncBar()}${G.leadErr && X`<p class="box no" style="margin:8px 12px">${T('पूछताछ की सूची: ', 'Leads: ') + G.leadErr}</p>`}
<div class="bar">${F.map(z => X`<button class=${'chip sm n ' + (z === f ? 'a' : '')} aria-pressed=${z === f} style="min-height:44px" onClick=${() => set({ lf: z[0], max: 60 })}>${z[1] + ' ' + z[3]}</button>`)}</div>${w > 0 && X`<p class="mut" style="padding:0 14px 6px;font-size:14px">${T(w + ' बदलाव लीड्स शीट में जाने बाकी', w + ' changes waiting to reach the leads sheet')}</p>`}
${l0.slice(0, S.max).map(l => { const p = D.who(l.num); return X`<div key=${l.num} class="card" style="padding:9px 13px 13px"><div style="display:flex;align-items:center;gap:8px"><button class="main" style="min-height:46px" onClick=${() => person(p)}><span class="nm">${p.name}</span><span class="sub">${[l.exam && D.val(l.exam), l.zila, l.src, l.first ? U.day(l.first) : ''].filter(Boolean).join(', ') || pretty(l.num)}</span></button><button class="chip n a" onClick=${() => admit(p)}>${T('दाख़िला करें', 'Admit')}</button></div>${LeadBar(l)}</div>`; })}
${!l0.length && X`<p class="no">${ld.length ? T('इसमें कोई पूछताछ नहीं है।', 'No enquiries here.') : D.linked() ? T('कोई पूछताछ बाकी नहीं। नई पूछताछ यहाँ आएगी।', 'No open enquiries. New ones will appear here.') : T('Google खाता जोड़ते ही पूछताछ यहाँ आएगी।', 'Leads appear here once your Google account is linked.')}</p>`}</div>`;
}
const left = x => { const m = D.missing(x).length, p = !(G.ph[x.key] || x.photo); return p && m ? T('फ़ोटो और ' + m + ' खाने बाकी', 'Photo and ' + m + ' fields left') : p ? T('फ़ोटो बाकी', 'Photo left') : m ? T(m + ' खाने बाकी', m + ' fields left') : ''; };
function Students() {
  const L = YY().list, F = [['on', T('अभी के', 'Active'), x => D.active(x)], ['ph', T('फ़ोटो बाकी', 'Photo left'), x => D.active(x) && !(G.ph[x.key] || x.photo)], ['miss', T('अधूरे', 'Incomplete'), x => D.active(x) && D.missing(x).length > 0], ['old', T('पुराने', 'Old'), x => x.status === 'पुराना'], ['sel', T('चयनित', 'Selected'), x => x.status === 'चयनित'], ['out', T('छोड़ा', 'Left'), x => x.status === 'छोड़ा']].map(f => f.concat(L.filter(f[2]).length));
  const f = F.find(z => z[0] === S.sf) || F[0], base = L.filter(f[2]), oth = [...new Set(base.map(x => D.batch(x).own).filter(Boolean))];
  const B = [['', T('सब', 'All')], ...D.BF.map(z => [z[0], T(z[1], z[2])]), ...oth.map(o => ['=' + o, o]), ['no', T('बैच दर्ज नहीं', 'Batch not entered')]].map(z => [...z, z[0] ? base.filter(x => D.inBatch(x, z[0])).length : base.length]), bf = B.find(z => z[0] === S.bf) || B[0];
  const l = (bf[0] ? base.filter(x => D.inBatch(x, bf[0])) : base.slice()).sort((a, b) => U.rollN(b.roll) - U.rollN(a.roll) || (b.at || 0) - (a.at || 0));
  return X`<div class="scroll" onScroll=${more(l.length)}><div style="display:flex;align-items:center;gap:8px;padding:9px 12px"><span style="flex:1;font-size:17px;font-weight:600">${l.length + T(' छात्र', ' students')}</span><button class="chip n a" onClick=${() => admNew()}>${T('नया फ़ॉर्म', 'New form')}</button><button class="chip n gr" onClick=${() => pick('.xlsx,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', xlOpen)}>${T('Excel से', 'From Excel')}</button></div>${SyncBar()}
<div class="bar">${F.filter(z => z[3] || z[0] === 'on').map(z => X`<button class=${'chip sm n ' + (z === f ? 'a' : '')} style="min-height:44px" onClick=${() => set({ sf: z[0], max: 60 })}>${z[1] + ' ' + z[3]}</button>`)}</div>
<div role="group" aria-label=${T('बैच', 'Batch')} class="bar" style="padding-top:0">${B.filter(z => z[2] || !z[0] || D.BF.some(b => b[0] === z[0])).map(z => X`<button class=${'chip sm n ' + (z === bf ? 'te' : '')} aria-pressed=${z === bf} style="min-height:44px;padding:4px 10px" onClick=${() => set({ bf: z[0], max: 60 })}>${z[1] + (z[0] ? ' ' + z[2] : '')}</button>`)}</div>
${l.length > 0 && X`<div class="card">${l.slice(0, S.max).map(x => { const fe = G.fees[x.key], p = { id: x.key, x, name: x.name, kind: 'छात्र', nums: [D.stuNum(x)], info: '' }, lf = D.done(x) ? left(x) : ''; return Swp(D.stuNum(x) ? D.who(D.stuNum(x)) : p, D.stuNum(x), X`<button class="row" style="flex:1;min-width:0" onClick=${() => D.stuNum(x) && D.who(D.stuNum(x)).x === x ? person(D.who(D.stuNum(x))) : go('rec', { k: x.key })}>${Av(p)}<span class="main">${Nm(x.name)}${Sub(D.tagOf([x]), [D.val(x.target).replace(/^बिहार (पुलिस )?/, ''), lf || x.dist].filter(Boolean).join(', ') || pretty(D.stuNum(x)))}</span></button>
<span style="flex:none;display:flex;flex-direction:column;align-items:flex-end;gap:3px;padding-right:13px">${x.roll ? X`<span class="num" style="flex:none;font-size:17px;color:var(--ac)">${x.roll}</span>` : D.done(x) ? X`<span class="mut" style="flex:none;font-size:14px;font-weight:600">${T('रोल बाकी', 'Roll pending')}</span>` : X`<button class="chip n hi" onClick=${() => go('adm', { f: formOf(x) })}>${T('फ़ॉर्म भरें', 'Fill form')}</button>`}${fe && fe.due > 0 && D.active(x) && X`<span class="pill due">${D.rs(fe.due) + T(' बाकी', ' due')}</span>`}</span>`, x.key); })}</div>`}
${!l.length && X`<p class="no">${L.length ? bf[0] === 'hos' ? T('अभी किसी छात्र के फ़ॉर्म में हॉस्टल "हाँ" नहीं है। अकादमी ऐप में या यहाँ के फ़ॉर्म में भरते ही वह यहाँ आएगा।', 'No student has Hostel marked Yes yet. Mark it in the academy app or in the form here and it will show up.') : T('यहाँ कोई छात्र नहीं है।', 'No students here.') : T('Google खाता जोड़ते ही जनरेटर वाले सब छात्र यहाँ आ जाएँगे।', 'Link your Google account and all students from the generator will appear here.')}</p>`}</div>`;
}

// ---------- साझा सूची की स्थिति ----------
async function linkGo(same) { busy(T('शीट से जुड़ रहा है…', 'Connecting to the sheet…')); try { await D.link(same); busy(); say(T('साझा सूची से जुड़ गया', 'Linked to the shared list')); } catch (e) { busy(); if (e.code !== 'CANCELLED') open('ask', { t: T('शीट नहीं जुड़ी', 'Sheet not linked'), s: D.why(e) }); } }
async function syncGo() { try { await D.sync(true); say(T('सूची ताज़ा है', 'List is up to date')); } catch (e) { say(D.why(e), 4500); } }
function SyncBar() {
  const y = YY(); if (!y.sheet) return ''; const st = y.st, b = (t, f) => X`<button class="chip w a" style="margin-top:8px" onClick=${f}>${t}</button>`, w = c => X`<div class="box in" style="margin:8px 12px">${c}</div>`;
  if (!D.linked()) return w(X`<b>${T('साझा छात्र-सूची से जोड़िए।', 'Link the shared student list.')}</b> ${T('तब जनरेटर के छात्र और पूछताछ यहाँ अपने-आप आएँगे।', 'Students from the generator and leads then appear on their own.')}${b(T('Google खाता जोड़ें', 'Link Google account'), () => linkGo())}`);
  const n = y.list.filter(x => x._new || x._nr || x._d).length, q = y.list.filter(x => x._hold);
  if (q.length) return w(X`<b>${q.length + T(' फ़ॉर्म पर एक सवाल:', ' form(s) need an answer:')}</b> ${T('इनका नंबर किसी और छात्र से मिलता है।', 'The number matches another student.')}${b(T('देखें', 'See'), holdAsk)}`);
  if (st.err && st.code !== 'OFFLINE') return X`<div class="box no" style="margin:8px 12px">${D.why({ code: st.code, message: st.err })}<div class="g2" style="margin-top:8px"><button class="chip a" onClick=${() => /NEED_CONSENT/.test(st.code) ? linkGo(1) : syncGo()}>${/NEED_CONSENT/.test(st.code) ? T('अनुमति दें', 'Allow') : T('फिर मिलाएँ', 'Try again')}</button><button class="chip" onClick=${() => linkGo()}>${T('खाता बदलें', 'Change account')}</button></div></div>`;
  return X`<div style="display:flex;align-items:center;gap:8px;padding:2px 6px 2px 14px;font-size:14px" class="mut"><span style="flex:1">${y.busy ? T('शीट से मिल रहा है…', 'Syncing…') : st.code === 'OFFLINE' ? T('इंटरनेट नहीं है', 'No internet') + (n ? T(', ' + n + ' बदलाव बाद में जाएँगे', ', ' + n + ' changes waiting') : '') : n ? T(n + ' बदलाव भेजने बाकी', n + ' changes to send') : T('साझा सूची ताज़ा है', 'Shared list is up to date') + (st.at ? ', ' + U.clk(st.at) : '')}</span>${y.busy ? X`<span class="spin" style="margin:12px"></span>` : X`<button class="lnk" onClick=${syncGo}>${T('मिलाएँ', 'Sync')}</button>`}</div>`;
}
function holdAsk() { const y = YY(), x = y.list.find(z => z._hold); if (!x) return close(); const hs = x._hold.map(k => y.list.find(z => z.key === k)).filter(Boolean); if (!hs.length) { delete x._hold; y.save(); return holdAsk(); } go('dup', { f: x, hits: hs, cb: k => { y.answer(x, k); D.build(); D.soon(100); y.list.some(z => z._hold) ? holdAsk() : close(); } }); }

// ================= छात्र का रिकॉर्ड =================
const isoF = ['dob', 'date'];
function Rec(t) {
  const x = YY().list.find(z => z.key === t.k); if (!x) return ''; const g = D.guards(x), m = D.missing(x), n = D.stuNum(x);
  return Sheet(X`<div class="hd" style="gap:12px;margin-bottom:8px"><button aria-label=${T('फ़ोटो बदलें', 'Change photo')} onClick=${() => photoPick(s => D.photoPut(x.key, s, 1))}>${Av({ name: x.name, x, kind: 'छात्र', nums: [] }, 62)}</button><div class="main"><h2 class="nm" style="font-size:22px">${x.name}</h2><span class="nl">${Tag(D.tagOf([x]), 1)}</span><span class="num" style="font-size:19px;color:var(--ac)">${x.roll || (D.done(x) ? T('रोल नंबर इंटरनेट आने पर', 'Roll number once online') : T('फ़ॉर्म बाकी', 'Form pending'))}</span></div>${Close()}</div>
<div class="sc">${m.length + !(G.ph[x.key] || x.photo) > 0 && X`<p class="box in" style="margin-bottom:8px"><b>${left(x)}</b>${m.length ? ': ' + m.map(D.fl).join(', ') : ''}</p>`}
${Fee(x)}<div style="height:10px"></div>${Kv([...D.FL.filter(z => !['name', 'cat'].includes(z[0]) && x[z[0]]).map(z => [T(z[1], z[2]), z[0] === 'batch' ? D.batchT(x) : isoF.includes(z[0]) ? U.dhi(x[z[0]]) : z[4] === 'tel' ? pretty(x[z[0]]) : D.val(x[z[0]])]), [T('अभिभावक का दूसरा नंबर', 'Second guardian number'), x.pmobile2 && pretty(x.pmobile2)], [T('माँ का नाम', "Mother's name"), x.mother], [T('पुराना बैच', 'Earlier batch'), x.school_batch], [T('पुराना रोल', 'Old roll'), x.old_roll], [T('जन्मतिथि जाँचनी है', 'Check date of birth'), x.dob_check && T('हाँ', 'Yes')]])}
<label class="lb" style="margin-top:8px">${T('स्थिति', 'Status')}<select class="fi" value=${x.status || 'सक्रिय'} onChange=${e => { YY().fill(x, { status: e.target.value }, true); YY().save(); D.build(); D.soon(); draw(); say(T('स्थिति बदली', 'Status changed')); }}>${D.ST.map(s => X`<option value=${s}>${LG.en ? D.STE[s] : s}</option>`)}</select></label></div>
<div class="g2" style="flex:none;margin-top:10px"><button class="chip gr" disabled=${!n} onClick=${() => dial(n)}>${T('छात्र को कॉल', 'Call student')}</button><button class="chip te" disabled=${!g.length} onClick=${() => dial(g[0])}>${g.length ? T('अभिभावक को कॉल', 'Call guardian') : T('अभिभावक का नंबर नहीं', 'No guardian number')}</button><button class="chip" onClick=${() => open('adm', { f: formOf(x) })}>${D.done(x) ? T('फ़ॉर्म बदलें', 'Edit form') : T('फ़ॉर्म भरें', 'Fill form')}</button><button class="chip wa" disabled=${!n} onClick=${() => go('new', { k: x.key, wel: 1 })}>${T('स्वागत संदेश', 'Welcome message')}</button></div>`, 'fix');
}

// ================= एडमिशन फ़ॉर्म =================
const formOf = x => { const f = { key: x.key }; for (const z of D.FL) f[z[0]] = x[z[0]] || ''; if (!f.date) f.date = U.iso(); if (!f.mobile && x.wa) f.mobile = x.wa; return f; };
const admNew = f => go('adm', { f: Object.assign({ date: U.iso() }, f) });
function admit(p) { const l = p.lead || {}, e = l.exam || ''; admNew({ name: /^[\d+]/.test(p.name) ? '' : p.name, mobile: key(num1(p)), wa: key(num1(p)), dist: l.zila || '', target: /दरोगा|daroga|\bSI\b/i.test(e) ? 'बिहार पुलिस दरोगा' : /home|होम/i.test(e) ? 'बिहार होमगार्ड' : /sipahi|सिपाही|constable/i.test(e) ? 'बिहार पुलिस सिपाही' : D.FL.find(z => z[0] === 'target')[4].find(z => z === e) || '' }); }
function Adm(t) {
  const f = t.f, ms = D.missing(f), cur = f.key && YY().list.find(z => z.key === f.key), ph = t.ph || (cur ? D.photoUrl(cur) : ''), OT = D.FL.find(z => z[0] === 'target')[4];
  const field = ([k, l, e, req, ty, w]) => { const a = Array.isArray(ty), v = f[k] || '', oth = k === 'target' && v && !OT.includes(v), s = z => { f[k] = z; draw(); }; return X`<label class=${'lb ' + (t.bad && ms.includes(k) ? 'er ' : '') + (w ? 'w' : '')}>${T(l, e) + (req ? ' *' : '')}${a ? X`<select class="fi" name=${k} value=${oth ? 'अन्य' : v} onChange=${z => s(z.target.value)}><option value="">${T('चुनें', 'Choose')}</option>${ty.map(o => X`<option value=${o}>${D.val(o)}</option>`)}</select>${k === 'target' && (oth || v === 'अन्य') ? X`<input class="fi" style="margin-top:6px" placeholder=${T('परीक्षा का नाम लिखें', 'Type the exam name')} value=${oth ? v : ''} onInput=${z => s(z.target.value || 'अन्य')}/>` : ''}` : X`<input class="fi" name=${k} type=${ty === 'tel' || ty === 'pin' ? 'tel' : ty || 'text'} maxlength=${ty === 'tel' ? 14 : ty === 'pin' ? 6 : 200} value=${v} onInput=${z => s(z.target.value)}/>`}</label>`; };
  return Sheet(X`<div class="hd" style="padding:4px 4px 4px 14px"><h2 style="font-size:24px">${T('एडमिशन फ़ॉर्म', 'Admission form')}</h2><span class="num" style="color:var(--ac);font-size:18px">${cur ? cur.roll : ''}</span>${Close(() => { if (t.dirty || !Object.keys(f).some(k => !['date', 'key'].includes(k) && f[k]) || f.key) return back(); open('ask', { t: T('फ़ॉर्म छोड़ें?', 'Leave the form?'), s: T('भरी हुई जानकारी मिट जाएगी।', 'What you filled will be lost.'), y: T('छोड़ें', 'Leave'), f: close }); })}</div>
<div class="sc" style="padding:0 14px 12px"><button onClick=${() => photoPick(s => { t.ph = s; draw(); })} style="display:flex;align-items:center;gap:12px;width:100%;min-height:64px;padding:5px 12px;background:var(--sf2)">${ph && X`<span class="av" style="width:54px;height:54px"><img src=${ph} alt=""/></span>`}<span class="main"><span style="font-size:17px;font-weight:600">${ph ? T('फ़ोटो लग गई', 'Photo added') : T('फ़ोटो लगाएँ', 'Add photo')}</span><span class="mut" style="font-size:14px">${ph ? T('बदलने के लिए छुएँ', 'Tap to change') : T('कैमरा या गैलरी से, बाद में भी लगा सकते हैं', 'Camera or gallery, can be added later')}</span></span></button>
${D.FORM.map(([a, b, l]) => X`<p class="h" style="padding:10px 0 2px">${T(a, b)}</p><div class="g2" style="gap:8px 10px">${l.map(field)}</div>`)}</div>
<div style="flex:none;padding:9px 14px 12px;border-top:1px solid var(--ln)"><button class="chip w big a" onClick=${() => admSave(t)}>${T('सहेजें', 'Save') + (ms.length ? T(' (' + ms.length + ' खाने बाकी)', ' (' + ms.length + ' left)') : '')}</button></div>`, 'fix tall', 'padding:0');
}
async function admSave(t, same) {
  const f = t.f, ms = D.missing(f), bad = D.check(f); let old = f.key && YY().list.find(z => z.key === f.key);
  if (f.target === 'अन्य') bad.push(T('परीक्षा का नाम', 'Exam name'));
  if (bad.length) { t.bad = 1; draw(); return say(T('ठीक कीजिए: ', 'Please fix: ') + bad.slice(0, 2).join(', '), 3500); }
  if (ms.length && !(old && D.done(old))) { t.bad = 1; draw(); return say(T('बाकी: ', 'Left: ') + ms.slice(0, 2).map(D.fl).join(', ') + (ms.length > 2 ? T(' आदि', ' etc.') : ''), 3500); }
  const was = old && D.done(old), r = D.saveForm(f, same);
  if (r.ask) return open('dup', { f, hits: r.ask, cb: k => { back(); admSave(t, k); } });
  const x = r.x; if (t.ph) await D.photoPut(x.key, t.ph, 1);
  D.leadJoin(tel(f.mobile), tel(f.pmobile), tel(f.wa));                      // उसी नंबर की पूछताछ लीड्स शीट में "जुड़ गया"
  D.build(); go(was ? 'rec' : 'new', { k: x.key }); say(T('सहेजा', 'Saved'));
  if (D.linked()) { busy(x.roll ? '' : T('रोल नंबर लिया जा रहा है…', 'Getting the roll number…')); try { await D.sync(true); } catch (e) { say(D.why(e), 4000); } busy(); if (YY().list.some(z => z._hold)) holdAsk(); }
}
const Dup = t => Sheet(X`<h2 style="font-size:22px;line-height:1.4;margin-bottom:10px">${LG.en ? 'The number of ' + (t.f.name || '') + ' already belongs to' : (t.f.name || '') + ' का नंबर पहले से इनका है'}</h2><div style="display:grid;gap:8px">${t.hits.map(x => X`<button class="chip a" style="min-height:56px" onClick=${() => t.cb(x.key)}>${T('यही छात्र है: ', 'Same student: ') + x.name + (x.roll ? ' (' + x.roll + ')' : '')}</button>`)}<button class="chip te" style="min-height:56px" onClick=${() => t.cb('')}>${T('दूसरा छात्र है (भाई या बहन), अलग जोड़ें', 'Different student (brother or sister), add separately')}</button><button class="chip" onClick=${back}>${t.f.key && t.f._hold ? T('बाद में', 'Later') : T('नंबर बदलें', 'Change number')}</button></div>`);
const New = t => {
  const x = YY().list.find(z => z.key === t.k); if (!x) return ''; const n = D.stuNum(x), p = { name: x.name, x, kind: 'छात्र', nums: [n] };
  return Sheet(X`<div class="hd" style="gap:12px">${Av(p, 56)}<div class="main"><span style="font-size:15px;font-weight:600;color:var(--oki)">${t.wel ? T('स्वागत संदेश', 'Welcome message') : T('दाख़िला हो गया', 'Admission done')}</span><h2 class="nm" style="font-size:24px">${x.name}</h2></div>${Close()}</div>
${!t.wel && X`<div style="margin-top:8px">${Kv([[T('रोल नंबर', 'Roll number'), x.roll || (!D.linked() ? T('खाता जोड़ने पर', 'Once linked') : YY().st.err && YY().st.code !== 'OFFLINE' ? T('अभी रुका है', 'On hold') : T('इंटरनेट आने पर', 'Once online'))], [T('मोबाइल', 'Mobile'), pretty(n)], [T('अभिभावक', 'Guardian'), D.guards(x).map(pretty).join(', ')], [T('लक्ष्य', 'Target'), D.val(x.target)]])}</div><p class="box ok" style="margin-top:8px;font-size:15px">${T('छात्र और अभिभावक, दोनों नंबर इस ऐप के कॉन्टैक्ट में जुड़ गए।', 'Student and guardian numbers are both in this app\'s contacts.')}</p>`}
<p style="margin:10px 0 6px;font-size:15px;font-weight:600;color:var(--ac)">${T('WhatsApp पर तीन छोटे संदेश, एक-एक करके', 'Three short WhatsApp messages, one by one')}</p>
<div class="g3">${['tpl_w1', 'tpl_w2', 'tpl_w3'].map((k, i) => X`<button class=${'chip sm ' + ((t.ok || {})[i] ? '' : 'wa')} style="min-height:52px" onClick=${() => { wa(n, fillN(D.tpl(k), x)); up({ ok: Object.assign({}, t.ok, { [i]: 1 }) }); }}>${[T('नमस्ते और पता', 'Address'), 'Instagram', T('दो सवाल', 'Two questions')][i]}</button>`)}</div>
<div class="g3" style="margin-top:10px"><button class="chip gr" onClick=${() => dial(n)}>${T('कॉल', 'Call')}</button><button class="chip sm" onClick=${() => go('rec', { k: x.key })}>${T('पूरा रिकॉर्ड', 'Full record')}</button><button class="chip" onClick=${back}>${T('ठीक है', 'OK')}</button></div>`);
};

// ---------- फ़ोटो: चुनना, खिसकाना, काटना (480 × 600) ----------
function pick(accept, f) { const e = document.createElement('input'); e.type = 'file'; e.accept = accept; e.style.display = 'none'; e.onchange = () => { if (e.files[0]) f(e.files[0]); e.remove(); }; document.body.append(e); e.click(); }
function photoPick(cb) { pick('image/*', async f => { try { const b = await createImageBitmap(f, { imageOrientation: 'from-image' }); open('crop', { b, z: 1, x: 0, y: 0, cb }); } catch (e) { say(T('यह फ़ोटो नहीं खुली। दूसरी चुनिए।', 'This photo did not open. Choose another.')); } }); }
function cropDraw(t) { const c = t.c, g = c.getContext('2d'), s = Math.max(480 / t.b.width, 600 / t.b.height) * t.z, W = t.b.width * s, H = t.b.height * s, lx = (W - 480) / 2, ly = (H - 600) / 2; t.x = Math.max(-lx, Math.min(lx, t.x)); t.y = Math.max(-ly, Math.min(ly, t.y)); g.fillStyle = '#fff'; g.fillRect(0, 0, 480, 600); g.imageSmoothingQuality = 'high'; g.drawImage(t.b, (480 - W) / 2 + t.x, (600 - H) / 2 + t.y, W, H); }
const Crop = t => Sheet(X`${Hd(T('फ़ोटो ठीक कीजिए', 'Adjust photo'))}<p class="mut" style="font-size:15px">${T('चेहरा और कंधे बीच में रखें। उँगली से खिसकाएँ, पट्टी से बड़ा करें।', 'Keep face and shoulders in the middle. Drag to move, use the slider to zoom.')}</p>
<canvas width="480" height="600" ref=${c => { if (c && t.c !== c) { t.c = c; cropDraw(t); } }} onPointerDown=${e => { t.p = [e.clientX, e.clientY]; e.currentTarget.setPointerCapture(e.pointerId); }} onPointerUp=${() => { t.p = null; }} onPointerMove=${e => { if (!t.p) return; const k = 480 / t.c.getBoundingClientRect().width; t.x += (e.clientX - t.p[0]) * k; t.y += (e.clientY - t.p[1]) * k; t.p = [e.clientX, e.clientY]; cropDraw(t); }} style="display:block;width:min(240px,64vw);aspect-ratio:4/5;margin:8px auto;touch-action:none;border:2px solid var(--hi)"></canvas>
<input type="range" min="100" max="350" value=${t.z * 100} aria-label=${T('आकार', 'Zoom')} style="width:100%;min-height:44px;accent-color:var(--ac)" onInput=${e => { t.z = e.target.value / 100; cropDraw(t); }}/>
<div class="g12" style="margin-top:6px"><button class="chip big" onClick=${back}>${T('रुकें', 'Cancel')}</button><button class="chip big a" onClick=${() => { const s = t.c.toDataURL('image/jpeg', .86); back(); t.cb(s); }}>${T('यही रखें', 'Use this')}</button></div>`);

// ================= Excel =================
async function xlOpen(f) {
  busy(T('Excel पढ़ी जा रही है…', 'Reading Excel…'));
  try { const rows = await window.ALFAXL.read(await f.arrayBuffer()), map = D.xlMap(rows); busy(); if (!map.some(m => m.f === 'Student Name')) throw new Error(T('इसमें छात्रों के नाम वाला कॉलम नहीं मिला', 'No student name column found')); go('xl', { rows, map, P: D.xlPlan(rows, map) }); }
  catch (e) { busy(); go('ask', { t: T('Excel नहीं खुली', 'Excel did not open'), s: e.message }); }
}
const Xl = t => { const P = t.P, ch = (m, f) => { t.map.forEach(z => { if (f && z !== m && z.f === f) z.f = ''; }); m.f = f; t.P = D.xlPlan(t.rows, t.map); draw(); }; return Sheet(X`${Hd(T('Excel के कॉलम मिलाइए', 'Match Excel columns'))}<p class="mut" style="font-size:15px;margin-bottom:6px">${T('ऐप ने ख़ुद मिलाए हैं। ग़लत हो तो बदलिए। आधार का कॉलम पढ़ा ही नहीं जाता।', 'Matched automatically. Change if wrong. The Aadhaar column is never read.')}</p>
<div class="sc">${t.map.map(m => X`<div style="display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1.15fr);gap:8px;align-items:center;min-height:54px;border-top:1px solid var(--ln)"><span class="main"><span style="font-weight:600;overflow:hidden;text-overflow:ellipsis;white-space:nowrap">${m.x}</span><span class="sub">${m.e}</span></span><select class="fi" aria-label=${m.x} style=${{ color: m.f ? 'var(--oki)' : 'var(--mut)', fontWeight: 600, fontSize: '15px' }} value=${m.f} onChange=${e => ch(m, e.target.value)}>${D.XC.map(c => X`<option value=${c[0]}>${T(c[1], c[2])}</option>`)}</select></div>`)}
<div class="box ok" style="margin-top:8px">${[P.fresh.length && T(P.fresh.length + ' पुराने छात्र बिना रोल नंबर के जुड़ेंगे।', P.fresh.length + ' old students will be added without a roll number.'), P.fill.length && T(P.fill.length + ' छात्र पहले से हैं, उनके केवल ख़ाली खाने भरेंगे।', P.fill.length + ' students are already here; only their empty fields are filled.'), P.wait && T(P.wait + ' अभी के छात्र सूची में नहीं मिले। उन्हें रोल नंबर के साथ जनरेटर ऐप से जोड़िए।', P.wait + ' active students are not in the list. Add them with roll numbers from the generator app.')].filter(Boolean).join(' ') || T('जोड़ने लायक कुछ नया नहीं मिला।', 'Nothing new to add.')}</div>
${P.cut > 0 && X`<p class="box no" style="margin-top:8px">${T(P.cut + ' छात्रों के खाने से 12 अंक का नंबर हटाया (आधार नहीं रखा जाता)।', 'Removed a 12-digit number from ' + P.cut + ' students (Aadhaar is never kept).')}</p>`}</div>
<div class="g12" style="flex:none;margin-top:10px"><button class="chip big" onClick=${back}>${T('रुकें', 'Cancel')}</button><button class="chip big gr" disabled=${!P.fresh.length && !P.fill.length} onClick=${() => { if (!D.linked()) return say(T('पहले Google खाता जोड़िए, ताकि कोई छात्र दो बार न जुड़े', 'Link your Google account first, so no student is added twice'), 4000); const r = D.xlDo(P); set({ st: [], tab: 'a', seg: 's' }); say(T(r.add + ' छात्र जुड़े, ' + r.n + ' में ख़ाली खाने भरे', r.add + ' added, ' + r.n + ' filled'), 4000); }}>${P.fresh.length ? T(P.fresh.length + ' छात्र जोड़ें', 'Add ' + P.fresh.length + ' students') : T('ख़ाली खाने भरें', 'Fill empty fields')}</button></div>`, 'fix tall'); };

// ================= औज़ार =================
const TL = (a, b, r, bar) => X`<div style="display:flex;align-items:center;gap:10px;min-height:58px;border-top:1px solid var(--ln)"><span class="main"><span class="nm">${a}</span>${bar !== undefined && X`<span style="display:block;height:10px;margin:2px 0 7px;background:var(--sf2);border-radius:5px"><span style=${{ display: 'block', height: '10px', width: Math.max(bar, 1) + '%', background: 'var(--ac)', borderRadius: '5px' }}></span></span>`}<span class="mut" style="font-size:15px;line-height:1.4">${b}</span></span>${r}</div>`;
const CallB = n => n ? X`<button class="chip n gr" onClick=${() => dial(n)}>${T('कॉल', 'Call')}</button>` : '';
const TOOLS = {
  age: [() => T('आयु से भर्ती मिलान', 'Age match for recruitment'), () => T('कौन फ़ॉर्म भर सकता है', 'Who can apply')],
  bd: [() => T('जन्मदिन', 'Birthdays'), () => { const b = D.bdays()[0]; return b ? T('अगला: ', 'Next: ') + b.x.name + ', ' + (b.n ? U.day(+b.d) : T('आज', 'today')) : T('सुबह 8 बजे याद आएगी', 'Reminder at 8 am'); }],
  vil: [() => T('गाँव और प्रखंड', 'Villages and blocks'), () => T('कहाँ से कितने छात्र', 'How many students from where')],
  sel: [() => T('चयनित छात्र', 'Selected students'), () => T('जिनकी नौकरी लग गई', 'Those who got the job')],
  ret: [() => T('लौटने वाले छात्र', 'Students who may return'), () => T('जो छोड़ गए, नई भर्ती पर फ़ोन', 'Left earlier; call on new vacancies')],
  wk: [() => T('दाख़िले का हिसाब', 'Admission count'), () => T('इस हफ़्ते', 'This week')],
};
function Tool(t) {
  const Lx = YY().list, [nm] = TOOLS[t.k]; let sub = '', body, foot = '';
  if (t.k === 'bd') { sub = T('जन्मदिन की सुबह 8 बजे याद आएगी।', 'You get a reminder at 8 am on the day.'); const l = D.bdays(); body = l.slice(0, 60).map(({ x, d, n }) => TL(x.name, d.getDate() + ' ' + U.mon(d.getMonth()) + ', ' + (n ? T(n + ' दिन बाद', 'in ' + n + ' days') : T('आज', 'today')), D.stuNum(x) ? X`<button class="chip n wa" onClick=${() => wa(D.stuNum(x), D.tpl('tpl_bday'))}>${T('बधाई दें', 'Greet')}</button>` : '')); if (!l.length) body = X`<p class="no">${T('किसी की जन्मतिथि दर्ज नहीं है।', 'No dates of birth entered.')}</p>`; }
  if (t.k === 'vil') { sub = T('जहाँ से कोई नहीं, प्रचार वहाँ कीजिए।', 'Promote where there is no one yet.'); const v = D.villages(), mx = Math.max(1, ...v.map(z => z[1].length)); body = v.map(([k, l]) => TL(k, l.length ? l.length + T(' छात्र', ' students') : T('कोई छात्र नहीं', 'No students'), l.length ? X`<button class="chip n" onClick=${() => open('tool', { k: 'one', nm: k, l })}>${T('देखें', 'See')}</button>` : '', l.length / mx * 100)); }
  if (t.k === 'one') body = t.l.map(x => TL(x.name, x.addr || pretty(D.stuNum(x)), CallB(D.stuNum(x))));
  if (t.k === 'sel' || t.k === 'ret') { sub = t.k === 'sel' ? T('नई पूछताछ वालों से इनकी बात करवाइए।', 'Let new enquiries talk to them.') : T('नई भर्ती आने पर इन्हें फिर फ़ोन कीजिए।', 'Call them again when a new vacancy comes.'); const l = Lx.filter(x => t.k === 'sel' ? x.status === 'चयनित' : ['छोड़ा', 'पुराना'].includes(x.status)); body = l.slice(0, S.max + 40).map(x => TL(x.name, [[D.batchT(x), D.batch(x).hos && T('हॉस्टल', 'Hostel')].filter(Boolean).join(', '), pretty(D.stuNum(x))].filter(Boolean).join(', '), CallB(D.stuNum(x)))); if (!l.length) body = X`<p class="no">${T('छात्र के रिकॉर्ड में "स्थिति" बदलते ही वह यहाँ आएगा।', 'Change "Status" in a student record and they appear here.')}</p>`; else sub += ' (' + l.length + ')'; }
  if (t.k === 'wk') { sub = T('इस हफ़्ते, सोमवार से अब तक।', 'This week, since Monday.'); const w = D.week(), p = n => w.all ? Math.min(100, n / w.all * 100) : 0; body = [TL(T(w.all + ' पूछताछ आई', 'Enquiries: ' + w.all), T(w.all - w.ans + ' अभी बिना जवाब', w.all - w.ans + ' not answered yet'), '', w.all ? 100 : 0), TL(T(w.ans + ' से बात हुई', 'Talked to: ' + w.ans), T(w.all + ' में से ' + w.ans, w.ans + ' of ' + w.all), '', p(w.ans)), TL(T(w.adm + ' का दाख़िला हुआ', 'Admissions: ' + w.adm), T('इस हफ़्ते भरे गए फ़ॉर्म', 'Forms filled this week'), '', p(w.adm))]; }
  if (t.k === 'age') {
    const rs = kv('rules', []), r = rs[t.i || 0]; sub = T('हर भर्ती का नियम विज्ञापन देखकर आप भरेंगे।', 'Enter each recruitment\'s rule from its notice.');
    const max = x => +r.max + (+(r.rx || {})[x.cat] || 0) + (x.gender === 'महिला' ? +(r.rx || {}).F || 0 : 0), l = r ? Lx.filter(D.active).map(x => ({ x, a: U.ageOn(x.dob, r.on) })) : [], ok = l.filter(z => z.a >= +r.min && z.a <= max(z.x)).sort((a, b) => (max(a.x) - a.a) - (max(b.x) - b.a));
    body = X`${rs.length > 0 && X`<div style="display:flex;gap:6px;overflow-x:auto;scrollbar-width:none;padding-bottom:6px">${rs.map((z, i) => X`<button class=${'chip sm n ' + (i === (t.i || 0) ? 'a' : '')} onClick=${() => up({ i })}>${z.nm}</button>`)}</div>`}${r && X`<p class="box in">${U.dhi(r.on) + T(' को ', ': ') + r.min + T(' से ', ' to ') + r.max + T(' वर्ष', ' years')}. ${ok.length + T(' छात्र भर सकते हैं', ' students can apply')}${l.some(z => z.a < 0) ? T(', ' + l.filter(z => z.a < 0).length + ' की जन्मतिथि नहीं है', ', ' + l.filter(z => z.a < 0).length + ' without date of birth') : ''}.<button class="lnk" onClick=${() => open('rule', { r: JSON.parse(JSON.stringify(r)), i: t.i || 0 })}>${T('नियम बदलें', 'Edit rule')}</button></p>`}
${ok.slice(0, 200).map(({ x, a }) => TL(x.name, a + T(' वर्ष, ', ' years, ') + (max(x) - a < 1 ? T('इस साल आख़िरी मौक़ा', 'last chance this year') : T('भर सकते हैं', 'can apply')), CallB(D.stuNum(x))))}${!r && X`<p class="no">${T('अभी कोई नियम नहीं भरा है।', 'No rule entered yet.')}</p>`}`;
    foot = X`<button class="chip w big a" style="flex:none;margin-top:10px" onClick=${() => open('rule', { r: { rx: {} }, i: -1 })}>${T('नई भर्ती का नियम भरें', 'Add a recruitment rule')}</button>`;
  }
  return Sheet(X`${Hd(t.nm || nm())}<p class="mut" style="font-size:15px;line-height:1.45;margin-bottom:6px">${sub}</p><div class="sc">${body}</div>${foot}`, 'fix');
}
TOOLS.one = [() => ''];
const Rule = t => { const r = t.r, f = (k, l, ty, o = r) => X`<label class="lb">${l}<input class="fi" type=${ty} value=${o[k] || ''} onInput=${e => { o[k] = e.target.value; }}/></label>`; r.rx = r.rx || {}; return Sheet(X`${Hd(T('भर्ती का आयु-नियम', 'Recruitment age rule'))}${f('nm', T('भर्ती का नाम', 'Recruitment name'), 'text')}<div class="g3" style="margin-top:6px">${f('on', T('किस तारीख़ को', 'As on date'), 'date')}${f('min', T('कम से कम', 'Minimum age'), 'number')}${f('max', T('ज़्यादा से ज़्यादा', 'Maximum age'), 'number')}</div>
<p class="h" style="padding:10px 0 2px">${T('कितने वर्ष की छूट', 'Relaxation in years')}</p><div class="g3">${['OBC', 'EBC', 'SC', 'ST'].map(c => f(c, c, 'number', r.rx))}${f('F', T('महिला (और)', 'Women (extra)'), 'number', r.rx)}</div>
<div class="g12" style="margin-top:12px"><button class="chip big bd" onClick=${() => { const l = kv('rules', []); if (t.i >= 0) l.splice(t.i, 1); kvs('rules', l); back(); up({ i: 0 }); }}>${T('हटाएँ', 'Remove')}</button><button class="chip big a" onClick=${() => { if (!r.nm || !r.on || !(+r.min > 0) || !(+r.max >= +r.min)) return say(T('नाम, तारीख़ और दोनों आयु भरिए', 'Fill name, date and both ages')); const l = kv('rules', []); if (t.i >= 0) l[t.i] = r; else l.unshift(r); kvs('rules', l); back(); up({ i: Math.max(0, t.i) }); }}>${T('सहेजें', 'Save')}</button></div>`); };

// ================= फ़ोन वाले पन्ने =================
const Tpl = t => t.e ? Sheet(X`${Hd(T(D.TPL[t.e][0], D.TPL[t.e][1]))}<textarea class="fi" rows="7" style="line-height:1.5;resize:none" onInput=${e => { t.v = e.target.value; }} value=${t.v}></textarea>${/\{/.test(D.TPL[t.e][2]) && X`<p class="mut" style="font-size:14px;margin-top:4px">${/नाम/.test(D.TPL[t.e][2]) ? T('{नाम} की जगह छात्र का नाम आएगा।', '{नाम} is replaced by the student name.') : T('{लिंक} की जगह Meet का लिंक आएगा।', '{लिंक} is replaced by the Meet link.')}</p>`}<div class="g12" style="margin-top:10px"><button class="chip big sm" onClick=${() => { D.tplSet(t.e, ''); back(); }}>${T('पहले जैसा', 'Reset')}</button><button class="chip big a" onClick=${() => { D.tplSet(t.e, t.v); back(); say(T('सहेजा', 'Saved')); }}>${T('सहेजें', 'Save')}</button></div>`)
  : Sheet(X`${Hd(T('तैयार संदेश', 'Ready messages'))}<div class="sc">${Object.keys(D.TPL).map(k => X`<button onClick=${() => open('tpl', { e: k, v: D.tpl(k) })} style="display:block;width:100%;padding:9px 0;border-top:1px solid var(--ln)"><span style="display:block;font-weight:600;font-size:17px">${T(D.TPL[k][0], D.TPL[k][1])}</span><span class="mut" style="display:block;font-size:15px;line-height:1.4;overflow:hidden;max-height:42px">${D.tpl(k)}</span></button>`)}</div>`, 'fix');
const Blk = () => Sheet(X`${Hd(T('ब्लॉक किए नंबर', 'Blocked numbers'))}<div class="sc">${G.blocked.map(n => TL(D.who(n).name, pretty(n), X`<button class="chip n" onClick=${async () => { await nb('block', n, false); await D.readBlocked(); draw(); }}>${T('हटाएँ', 'Unblock')}</button>`))}${!G.blocked.length && X`<p class="no">${T('कोई नंबर ब्लॉक नहीं है।', 'No blocked numbers.')}</p>`}</div>`, 'fix');
const Ask = t => Sheet(X`<h2 style="font-size:21px;line-height:1.4">${t.t}</h2>${t.s && X`<p style="margin-top:6px;font-size:16px;line-height:1.5;white-space:pre-line">${t.s}</p>`}<div class=${t.f ? 'g12' : ''} style="margin-top:14px">${t.f ? X`<button class="chip big" onClick=${back}>${T('रुकें', 'Cancel')}</button><button class="chip big a" onClick=${t.f}>${t.y}</button>` : X`<button class="chip w big a" onClick=${back}>${T('ठीक है', 'OK')}</button>`}</div>`);
function Bak(t) {
  const b = G.back; if (!t.l && D.linked() && !t.ld) { t.ld = 1; D.backups().then(l => up({ l })).catch(e => up({ l: [], er: D.why(e) })); }
  return Sheet(X`${Hd(T('Google Drive बैकअप', 'Google Drive backup'))}<p style="font-size:16px;line-height:1.5">${T('कॉन्टैक्ट, नोट, शेड्यूल और सेटिंग दिन में एक बार केवल आपके अपने Google खाते में जाते हैं।', 'Contacts, notes, schedules and settings go once a day to your own Google account only.')}</p>
<p class=${'box ' + (b.err ? 'no' : 'in')} style="margin-top:8px">${b.err || (b.at ? T('पिछला बैकअप: ', 'Last backup: ') + U.when(b.at) : T('अभी कोई बैकअप नहीं बना', 'No backup yet'))}</p>
${D.linked() ? X`<div class="g2" style="margin-top:10px"><button class=${'chip big sm ' + (b.on ? 'a' : '')} onClick=${() => { b.on = b.on ? 0 : 1; kvs('back', b); draw(); }}>${b.on ? T('रोज़ बैकअप: चालू', 'Daily backup: on') : T('रोज़ बैकअप: बंद', 'Daily backup: off')}</button><button class="chip big sm gr" onClick=${async () => { busy(T('बैकअप बन रहा है…', 'Backing up…')); b.on = 1; try { await D.backup(1); say(T('बैकअप बन गया', 'Backup done')); up({ l: null, ld: 0 }); } catch (e) { say(D.why(e), 4000); } busy(); }}>${T('अभी बैकअप लें', 'Back up now')}</button></div>
<p class="h" style="padding:12px 0 2px">${T('पुराने बैकअप से वापस लाएँ', 'Restore from a backup')}</p>${!t.l ? X`<span class="spin" style="display:block;margin:12px"></span>` : t.l.length ? t.l.slice(0, 6).map(f => TL(U.dhi((/\d{4}-\d\d-\d\d/.exec(f.name) || [''])[0]), T('जो फ़ोन में नहीं है, केवल वही जुड़ेगा', 'Only what is missing is added'), X`<button class="chip n" onClick=${async () => { busy(T('वापस आ रहा है…', 'Restoring…')); try { const o = await D.restore(f.id); say(T(o.c + ' कॉन्टैक्ट और ' + o.n + ' नोट वापस आए', o.c + ' contacts and ' + o.n + ' notes restored'), 4000); } catch (e) { say(D.why(e), 4000); } busy(); }}>${T('वापस लाएँ', 'Restore')}</button>`)) : X`<p class="mut" style="padding:8px 0">${t.er || T('Drive में अभी कोई बैकअप नहीं है।', 'No backup in Drive yet.')}</p>`}` : X`<button class="chip w big a" style="margin-top:10px" onClick=${() => linkGo()}>${T('Google खाता जोड़ें', 'Link Google account')}</button>`}`);
}
// ---------- नाम लाना ----------
const unq = s => s.replace(/=([0-9A-F]{2})/gi, '%$1');
function vcf(s) { return s.replace(/=\r?\n/g, '').replace(/\r?\n[ \t]/g, '').split(/BEGIN:VCARD/i).slice(1).map(c => { const g = r => [...c.matchAll(r)].map(m => { let v = m[2]; if (/QUOTED-PRINTABLE/i.test(m[1])) try { v = decodeURIComponent(unq(v)); } catch (e) { } return v.trim(); }); return { name: (g(/^(?:item\d+\.)?FN([^:\r\n]*):(.*)$/gim)[0] || (g(/^N([;:][^:\r\n]*)?:(.*)$/gim)[0] || '').split(';').filter(Boolean).reverse().join(' ')).replace(/\\,/g, ',').trim(), nums: g(/^(?:item\d+\.)?TEL([^:\r\n]*):(.*)$/gim) }; }); }
function csv(s) { const rows = []; let r = [], v = '', q = 0; for (let i = 0; i < s.length; i++) { const c = s[i]; if (q) { if (c === '"') { if (s[i + 1] === '"') { v += '"'; i++; } else q = 0; } else v += c; } else if (c === '"') q = 1; else if (c === ',' || c === ';' || c === '\t') { r.push(v); v = ''; } else if (c === '\n') { r.push(v); rows.push(r); r = []; v = ''; } else if (c !== '\r') v += c; } if (v || r.length) { r.push(v); rows.push(r); } return rows.map(x => { const n = x.filter(z => /^[+\d][\d\s\-()]{9,16}$/.test(z.trim()) && tel(z)), nm = x.find(z => z.trim() && !/\d{5}/.test(z) && !/@/.test(z)); return { name: (nm || '').trim(), nums: n.map(z => z.trim()) }; }); }
const newOnes = l => { const seen = new Set(G.phone.flatMap(p => p.nums.map(key))), o = []; for (const c of l) { const n = c.nums.filter(z => key(z) && !seen.has(key(z))); if (!c.name || !n.length) continue; n.forEach(z => seen.add(key(z))); o.push({ name: c.name, nums: n }); } return o; };
function impShow(l, src) { const n = newOnes(l); open('ask', n.length ? { t: T(n.length + ' नए नाम मिले', n.length + ' new names found'), s: src + '\n' + n.slice(0, 6).map(c => c.name).join(', ') + (n.length > 6 ? T(' और ' + (n.length - 6), ' and ' + (n.length - 6) + ' more') : ''), y: T('कॉन्टैक्ट में जोड़ें', 'Add to contacts'), f: async () => { busy(T('नाम जुड़ रहे हैं…', 'Adding names…')); const r = await nb('saveContacts', JSON.stringify(n), YY().st.email || ''); await D.reload('phone'); busy(); close(); say(r.ok ? r.v + T(' नाम जुड़े', ' names added') : r.msg, 4000); } } : { t: T('कोई नया नाम नहीं मिला', 'No new names found'), s: T('जो नाम मिले, वे पहले से कॉन्टैक्ट में हैं।', 'All names found are already in contacts.') }); }
const Imp = () => Sheet(X`${Hd(T('नाम लाएँ', 'Bring names'))}<p style="line-height:1.5;margin-bottom:8px">${T('फ़ोन के ' + G.phone.length + ' कॉन्टैक्ट यहाँ पहले से दिखते हैं। और नाम इन जगहों से आ सकते हैं:', 'Your ' + G.phone.length + ' phone contacts already show here. More names can come from:')}</p><div style="display:grid;gap:8px">
<button class="chip big" onClick=${() => { const m = new Map(); G.calls.forEach(c => { if (c.c && key(c.n) && !m.has(key(c.n))) m.set(key(c.n), { name: c.c, nums: [c.n] }); }); impShow([...m.values()], T('कॉल-सूची में दर्ज नाम:', 'Names in the call log:')); }}>${T('कॉल-सूची के नाम', 'Names in the call log')}</button>
<button class="chip big" onClick=${() => pick('*/*', async f => { const s = await f.text(); /BEGIN:VCARD/i.test(s) ? impShow(vcf(s), f.name) : /\.xlsx$/i.test(f.name) ? say(T('छात्रों की Excel "छात्र" वाले पन्ने से जोड़िए', 'Add the student Excel from the Students page')) : impShow(csv(s), f.name); })}>${T('फ़ाइल से (.vcf या .csv)', 'From a file (.vcf or .csv)')}</button></div>`);

// ================= साइड पैनल =================
function Side() {
  const g = (hd, l) => X`<p class="day">${hd}</p><div class="card">${l.map(([t, s, v, f]) => X`<button class="row" style="min-height:56px;padding:5px 16px;box-shadow:inset 0 -1px 0 var(--ln)" onClick=${f}><span class="main"><span style="font-size:17px;font-weight:600">${t}</span><span class="mut" style="font-size:14px">${s}</span></span><span style="flex:none;font-size:16px;font-weight:600;color:var(--ac)">${v}</span></button>`)}</div>`;
  const on = b => b ? T('चालू', 'On') : T('बंद', 'Off'), cls = A.kvGet('cls') === '1', Lx = YY().list, n = { bd: D.bdays().filter(b => b.n < 8).length, vil: D.villages().filter(v => v[1].length).length, sel: Lx.filter(x => x.status === 'चयनित').length, ret: Lx.filter(x => ['छोड़ा', 'पुराना'].includes(x.status)).length, wk: D.week().adm, age: kv('rules', []).length };
  const c2 = (i, l, st = {}) => l.map(([t, k, f]) => X`<button class=${'chip ' + (S.look[i] === k ? 'a' : '')} style=${{ fontSize: f, ...st }} onClick=${() => setLook(i, k)}>${t}</button>`);
  return X`<div class="shade" style="align-items:stretch"><button class="x" aria-label=${T('बंद करें', 'Close')} onClick=${back}></button><aside aria-label=${T('साइड पैनल', 'Side panel')} style="position:relative;width:88%;max-width:340px;background:var(--pg);border-radius:0 28px 28px 0;box-shadow:18px 0 44px -14px rgba(0,0,0,.5);overflow-y:auto;scrollbar-width:none;animation:side .28s cubic-bezier(.2,1,.3,1)">
<div style="display:flex;align-items:center;padding:12px 8px 6px 20px"><h2 style="flex:1;font-size:25px">ALFA फ़ोन</h2>${Close()}</div>
<div class="card" style="padding:13px"><div class="g2">${['हिंदी', 'English'].map((t, i) => X`<button class=${'chip ' + (+LG.en === i ? 'a' : '')} onClick=${() => lang(i)}>${t}</button>`)}${c2(1, [[T('लाइट', 'Light'), 0], [T('डार्क', 'Dark'), 1]])}</div>
<div style="display:grid;grid-template-columns:repeat(6,minmax(0,1fr));gap:4px;margin-top:10px">${U.TH.map((t, i) => X`<button aria-label=${T('थीम ', 'Theme ') + T(t[0], t[1])} aria-pressed=${S.look[0] === i} onClick=${() => setLook(0, i)} style="min-height:60px;text-align:center;font-size:13px;font-weight:600"><span class="av" style=${{ margin: '0 auto 3px', width: '36px', height: '36px', background: 'linear-gradient(120deg,' + t[2] + ' 50%,' + t[4] + ' 50%)', fontSize: '17px', borderRadius: '50%' }}>${S.look[0] === i ? '✓' : ''}</span>${T(t[0], t[1])}</button>`)}</div>
<div class="g3" style="margin-top:8px;gap:6px">${c2(2, [[T('छोटा', 'Small'), 0, '14px'], [T('मध्यम', 'Medium'), 1, '16px'], [T('बड़ा', 'Large'), 2, '19px']])}</div></div>
${g(T('वीडियो', 'Video'), [[T('वीडियो कॉल', 'Video call'), T('कॉन्टैक्ट चुनकर', 'Choose a contact'), '', () => { set({ st: [], tab: 'c', q: '' }); say(T('नाम छुएँ, फिर "वीडियो" दबाएँ', 'Tap a name, then "Video"')); }], [T('ग्रुप वीडियो कॉल', 'Group video call'), T('Google Meet के लिंक से', 'With a Google Meet link'), '', () => go('grp', { sel: {}, q: '' })]])}
${g(T('अकादमी', 'Academy'), [[T('एडमिशन फ़ॉर्म', 'Admission form'), T('17 खाने, सीधे साझा छात्र-सूची में', '17 fields, straight to the shared list'), '', () => admNew()], ...['age', 'bd', 'vil', 'sel', 'ret', 'wk'].map(k => [TOOLS[k][0](), TOOLS[k][1](), n[k] || '', () => go('tool', { k })])])}
${g(T('फ़ोन', 'Phone'), [[T('शेड्यूल की हुई कॉल', 'Scheduled calls'), T('समय पर बॉक्स अपने-आप खुलेगा', 'A box opens at the time'), Object.keys(G.db.sch).length || '', () => go('sch')],
    [T('साझा छात्र-सूची', 'Shared student list'), D.linked() ? YY().st.email : T('Google खाता जोड़ना बाकी', 'Google account not linked'), on(D.linked()), () => D.linked() ? go('ask', { t: T('साझा छात्र-सूची', 'Shared student list'), s: YY().st.email + '\n' + T('यह सूची जनरेटर ऐप के साथ साझा है।', 'This list is shared with the generator app.') + (YY().st.at ? '\n' + T('पिछला मिलान: ', 'Last sync: ') + U.when(YY().st.at) : ''), y: T('खाता बदलें', 'Change account'), f: () => { close(); linkGo(); } }) : (close(), linkGo())],
    [T('क्लास मोड', 'Class mode'), T('केवल पसंदीदा नंबर बजेंगे; बाकी की सूचना से SMS', 'Only favourites ring; text the rest from the alert'), on(cls), () => { A.kvSet('cls', cls ? '0' : '1'); draw(); }],
    [T('Google Drive बैकअप', 'Google Drive backup'), T('केवल आपके अपने खाते में', 'Only in your own account'), on(G.back.on && D.linked()), () => go('bak')], [T('नाम लाएँ', 'Bring names'), T('कॉल-सूची या फ़ाइल से', 'From call log or a file'), '', () => go('imp')], [T('ब्लॉक किए नंबर', 'Blocked numbers'), T('घंटी नहीं बजती', 'They do not ring'), G.blocked.length || '', () => go('blk')], [T('तैयार संदेश', 'Ready messages'), T('छूटी कॉल, फ़ीस, पता, बधाई, स्वागत', 'Missed call, fees, address, greetings, welcome'), '', () => go('tpl')],
    [T('फ़ोन की अनुमतियाँ', 'Phone permissions'), T('और मूल डायलर पर लौटना', 'And going back to the original dialer'), steps().every(s => s[2]) ? '✓' : T('बाकी', 'Pending'), () => set({ st: [], setup: 1 })]])}
<p class="mut" style="padding:14px;font-size:14px">${T('संस्करण ', 'Version ') + (G.info.version || '')}</p></aside></div>`;
}
function lang(i) { LG.en = !!i; A.kvSet('lang', i ? 'en' : 'hi'); D.tplPush(); look(); D.build(); draw(); }

// ================= पहली बार की अनुमतियाँ, मूल डायलर पर लौटना =================
const steps = () => { const i = G.info, xm = i.xm ? [['xm', T('पीछे से पर्दा खोलना', 'Open screens from background'), i.xm === 2, T('Xiaomi में: "Display pop-up windows while running in the background" और "Show on Lock screen" चालू करें', 'On Xiaomi: turn on "Display pop-up windows while running in the background" and "Show on Lock screen"')]] : []; return [['role', T('डायलर बनाएँ', 'Make it the dialer'), i.role, T('कॉल का पर्दा इसी ऐप का आएगा', 'Calls will open in this app')], ['perms', T('कॉन्टैक्ट, कॉल-सूची, कॉल', 'Contacts, call log, calls'), i.perms, T('नाम और हाल की कॉल दिखाने के लिए', 'To show names and recent calls')], ['notif', T('सूचना', 'Notifications'), i.notif, T('लॉक स्क्रीन पर कॉल दिखने के लिए', 'To show calls on the lock screen')], ['overlay', T('दूसरे ऐप के ऊपर', 'Show over other apps'), i.overlay, T('कॉल का पॉपअप और शेड्यूल का बॉक्स', 'Call popup and schedule box')], ...xm, ['battery', T('बैटरी की रोक हटाएँ', 'Remove battery limits'), i.battery, T('ताकि शेड्यूल समय पर बजे', 'So schedules fire on time')], ['acc', T('Google खाता', 'Google account'), D.linked(), T('छात्र, पूछताछ और बैकअप', 'Students, leads and backup')]]; };
function Setup() {
  const l = steps(), nx = l.find(s => !s[2]);
  return X`<div class="full"><div style="flex:none;display:flex;align-items:center;padding:10px 8px 6px 18px"><h2 style="flex:1;font-size:24px">${T('फ़ोन की अनुमतियाँ', 'Phone permissions')}</h2>${Close(() => { A.kvSet('seen', '1'); set({ setup: 0 }); })}</div><div class="scroll">
${G.info.safe && X`<p class="box no" style="margin:10px 12px 0">${T('कॉल का पर्दा दो बार बंद हुआ था, इसलिए अभी कॉल फ़ोन के मूल डायलर में जा रही है। यह ऐप फिर चालू करने के लिए "फिर चालू करें" दबाइए।', 'The call screen closed twice, so calls now go to the phone\'s original dialer. Press "Turn on again" to use this app.')}<button class="chip w a" style="margin-top:8px" onClick=${() => A.setup('role')}>${T('फिर चालू करें', 'Turn on again')}</button></p>`}
${l.map(([k, t, ok, s], i) => X`<div style="display:flex;align-items:center;gap:12px;min-height:66px;padding:4px 12px 4px 14px;border-bottom:1px solid var(--ln)"><span class="av num" style=${{ width: '40px', height: '40px', background: ok ? '#0b7a3e' : 'var(--sf2)', color: ok ? '#fff' : 'var(--ink)' }}>${ok ? '✓' : i + 1}</span><span class="main"><span style="font-size:17px;font-weight:600">${t}</span><span class="mut" style="font-size:14px">${s}</span></span>${!ok && X`<button class=${'chip n ' + (nx && nx[0] === k ? 'a' : '')} onClick=${() => k === 'acc' ? linkGo() : A.setup(k)}>${T('दें', 'Allow')}</button>`}</div>`)}
${(!G.info.role || !G.info.overlay) && X`<p class="box in" style="margin:10px 12px">${T('"डायलर बनाएँ" या "दूसरे ऐप के ऊपर" में ऐप न दिखे या रोक आए, तो पहले "ऐप की जानकारी" खोलिए, ऊपर दाएँ तीन बिंदु छूकर "Allow restricted settings" दबाइए।', 'If this app is blocked or missing when you press Allow, open "App info", tap the three dots at the top right and choose "Allow restricted settings".')}<button class="chip w" style="margin-top:8px;background:var(--sf)" onClick=${() => A.setup('app')}>${T('ऐप की जानकारी खोलें', 'Open App info')}</button></p>`}
<p class="h">${T('मूल डायलर पर लौटना', 'Going back to the original dialer')}</p><p style="padding:0 14px;font-size:15.5px;line-height:1.5">${T('जब चाहें, इस बटन से खुलने वाले पन्ने में "फ़ोन ऐप" पर फ़ोन का पुराना डायलर चुन लीजिए। आपके कॉन्टैक्ट और कॉल-सूची वहीं रहेंगे।', 'Any time, press this button and pick your old dialer under "Phone app". Your contacts and call log stay as they are.')}</p>
<div style="padding:10px 12px 20px"><button class="chip w big" onClick=${() => A.setup('back')}>${T('मूल डायलर चुनें', 'Choose the original dialer')}</button></div></div>
<div style="flex:none;padding:9px 12px 12px;border-top:1px solid var(--ln)"><button class="chip w big a" onClick=${() => { if (nx) nx[0] === 'acc' ? linkGo() : A.setup(nx[0]); else { A.kvSet('seen', '1'); set({ setup: 0 }); } }}>${nx ? T('अगला: ', 'Next: ') + nx[1] : T('सब तैयार है', 'All set')}</button></div></div>`;
}

// ================= पूरा पर्दा =================
const SH = { s: Person, note: Note, edit: Edit, m: Reply, hm: Menu, his: His, snd: Snd, rem: Rem, sch: Sch, vid: Vid, grp: Grp, upi: Upi, rec: Rec, adm: Adm, dup: Dup, new: New, crop: Crop, xl: Xl, tool: Tool, rule: Rule, tpl: Tpl, blk: Blk, ask: Ask, bak: Bak, imp: Imp, side: Side };
const TABS = [['r', 'हाल की', 'Recent', 'M12 7v5l3 2M21 12a9 9 0 1 1-3-6.700M21 3v5h-5'], ['c', 'कॉन्टैक्ट', 'Contacts', 'M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM4 21c0-4 3.500-6 8-6s8 2 8 6'], ['k', 'कीपैड', 'Keypad', 'M6 5h.01M12 5h.01M18 5h.01M6 12h.01M12 12h.01M18 12h.01M6 19h.01M12 19h.01M18 19h.01'], ['a', 'अकादमी', 'Academy', 'M2 9l10-5 10 5-10 5zM6 11.500V17c3 2.500 9 2.500 12 0v-5.500M22 9v6']];
function App() {
  const d = S.look[1], tab = S.q.trim() ? 'c' : S.tab, t = top();
  return X`<div id="app"><header style="flex:none;padding:10px 10px 8px;display:flex;gap:6px;align-items:center"><button aria-label=${T('साइड पैनल खोलें', 'Open side panel')} onClick=${() => go('side')} class="ic">${Sv('M4 7h16M4 12h10M4 17h16', 26, 2.4)}</button>
<label class="find"><span class="mut">${Sv('M11 18a7 7 0 1 0 0-14 7 7 0 0 0 0 14zM16.500 16.500L21 21', 20, 2.4)}</span><input id="q" aria-label=${T('खोजें', 'Search')} value=${S.q} onInput=${e => set({ q: e.target.value, max: 60 })} placeholder=${T('नाम या नंबर खोजें', 'Search name or number')} style="flex:1;min-width:0;border:0;outline:0;background:none;font-size:16px;user-select:text;-webkit-user-select:text"/>${S.q && X`<button aria-label=${T('खोज साफ़ करें', 'Clear search')} style="min-width:40px;min-height:46px;display:flex;align-items:center;justify-content:center" onClick=${() => set({ q: '' })}>${Sv('M6 6l12 12M18 6L6 18', 18)}</button>`}</label>
<button aria-label=${T('लाइट या डार्क बदलें', 'Switch light or dark')} onClick=${() => setLook(1, d ? 0 : 1)} class="ic">${Sv(d ? 'M12 4V2M12 22v-2M4 12H2M22 12h-2M6 6L4.500 4.500M19.500 19.500L18 18M18 6l1.500-1.500M4.500 19.500L6 18M12 16a4 4 0 1 0 0-8 4 4 0 0 0 0 8z' : 'M20 14.500A8.500 8.500 0 0 1 9.500 4 8.500 8.500 0 1 0 20 14.500z', 25, 2.2)}</button></header>
${G.info.safe && X`<button class="box no" style="margin:0 10px 8px;font-weight:600;font-size:15px" onClick=${() => set({ setup: 1 })}>${T('कॉल अभी फ़ोन के मूल डायलर में जा रही है। छूकर देखिए।', 'Calls are going to the original dialer. Tap to see.')}</button>`}
${!G.info.safe && G.info.role && !G.info.overlay && X`<button class="box no" style="margin:0 10px 8px;font-weight:600;font-size:15px;display:flex;align-items:center;gap:10px;text-align:left" onClick=${() => A.setup('overlay')}><span style="flex:1">${T('कॉल का नोट दूसरे ऐप के ऊपर नहीं दिखेगा, अनुमति बाकी है।', 'Call notes cannot show over other apps yet.')}</span><span class="chip n a" style="flex:none;display:flex;align-items:center;justify-content:center;min-height:40px">${T('चालू करें', 'Turn on')}</span></button>`}
${tab === 'r' ? Recent() : tab === 'c' ? List() : tab === 'k' ? Pad() : Aca()}
<nav class=${'nav' + (tab === 'k' ? '' : ' ov')}>${TABS.map(([k, a, b, p]) => X`<button aria-current=${tab === k ? 'page' : undefined} onClick=${() => { if (k === 'r') A.seen(); set({ tab: k, q: '', max: 60 }); }}>${Sv(p, 23, 2.2)}<span>${T(a, b)}</span></button>`)}</nav>
${S.setup ? Setup() : ''}
${t.n ? X`<div key=${S.st.length + t.n + (t.k || t.e || '')} style="display:contents">${SH[t.n](t)}</div>` : ''}
${S.busy && X`<div class="shade" style="align-items:center;justify-content:center;z-index:8"><div style="display:flex;align-items:center;gap:14px;background:var(--sh);padding:18px 22px;border-radius:22px;box-shadow:var(--s2);font-size:17px;font-weight:600;max-width:80%"><span class="spin"></span>${S.busy}</div></div>`}
<div aria-live="polite" class="toast">${S.toast && X`<span>${S.toast}</span>`}</div></div>`;
}
const root = document.getElementById('root');
// ---------- उँगली की हरकतें: पंक्ति खिसकाना, दबाकर रखना, तख़्ती नीचे खींचना ----------
let gs = null, swOpen = null, eat = 0;
const swMove = (el, x, an) => { const i = el.querySelector('.si'); i.style.transition = an ? 'transform .22s cubic-bezier(.2,1,.3,1)' : 'none'; i.style.transform = x ? `translateX(${x}px)` : ''; el.classList.toggle('L', x > 0); el.classList.toggle('R', x < 0); };
function swReset() { if (swOpen) { swMove(swOpen, 0, 1); swOpen.classList.remove('far'); swOpen = null; } }
const menuFor = el => { const a = el && el._a; if (!a || S.st.length) return; A.vib(); swReset(); go('hm', { p: a.p, num: a.num }); };
root.addEventListener('touchstart', e => {
  const c = e.touches[0], el = e.target.closest('.sw'), sh = !el && e.target.closest('.sheet'); eat = 0;
  if (swOpen && !(el === swOpen && e.target.closest('.sl,.sr'))) { swReset(); }
  if (gs) clearTimeout(gs.h); gs = null; if (e.touches.length > 1) return;
  if (el && !e.target.closest('.sl,.sr')) { gs = { el, x: c.clientX, y: c.clientY, d: 0 }; const g = gs; g.h = setTimeout(() => { if (gs === g && !g.on) { eat = 1; gs = null; menuFor(el); } }, 480); }
  else if (sh && !e.target.closest('input,textarea,select') && c.clientY - sh.getBoundingClientRect().top < 64) gs = { sh, x: c.clientX, y: c.clientY, d: 0 };
}, { passive: true });
root.addEventListener('touchmove', e => {
  if (!gs) return; const c = e.touches[0], z = S.v.z, dx = (c.clientX - gs.x) / z, dy = (c.clientY - gs.y) / z;
  if (gs.sh) { gs.d = Math.max(0, dy); if (gs.d > 6) { gs.sh.style.animation = 'none'; gs.sh.style.transform = `translateY(${gs.d}px)`; if (e.cancelable) e.preventDefault(); } return; }
  if (!gs.on) { if (Math.abs(dy) > 9 && Math.abs(dy) > Math.abs(dx)) { clearTimeout(gs.h); gs = null; return; } if (Math.abs(dx) < 12) return; if (Math.abs(dx) < Math.abs(dy) * 1.3) { clearTimeout(gs.h); gs = null; return; } gs.on = 1; clearTimeout(gs.h); }
  if (e.cancelable) e.preventDefault(); gs.d = dx; const far = Math.abs(dx) > gs.el.offsetWidth * .55; if (far !== !!gs.far) { gs.far = far; if (far) A.vib(); gs.el.classList.toggle('far', far); } swMove(gs.el, dx, 0);
}, { passive: false });
const gend = ok => () => {
  const g = gs; gs = null; if (!g) return; clearTimeout(g.h);
  if (g.sh) { if (g.d > 6) eat = 1; if (ok && g.d > 90) { if (top().n === 'note') noteKeep(); g.sh.style.transform = ''; back(); } else { g.sh.style.transition = 'transform .2s'; g.sh.style.transform = ''; } return; }
  if (!g.on) return; eat = 1; const a = g.el._a;
  if (ok && g.far) { swMove(g.el, 0, 1); g.el.classList.remove('far'); if (g.d > 0) dial(a.num); else A.sms(a.num, ''); }
  else if (ok && Math.abs(g.d) > 48) { swOpen = g.el; swMove(g.el, g.d > 0 ? 112 : -112, 1); } else swMove(g.el, 0, 1);
};
root.addEventListener('touchend', gend(1)); root.addEventListener('touchcancel', gend(0));
root.addEventListener('click', e => { if (eat) { eat = 0; e.stopPropagation(); e.preventDefault(); } }, true);
root.addEventListener('contextmenu', e => { const el = e.target.closest('.sw'); if (!el) return; e.preventDefault(); if (!eat && !S.st.length) menuFor(el); });
root.addEventListener('scroll', swReset, { passive: true, capture: true });
function paint() { try { render(App(), root); } catch (e) { console.error('paint ' + (e && e.stack || e)); if (S.st.length) { S.st = []; setTimeout(draw, 50); } } }

// ================= शुरुआत, बाहर से आया काम =================
window.alfaIntent = async o => {
  const p = () => D.who(o.num || ''); if (!G.loaded) await start; S.q = ''; S.busy = ''; S.setup = 0;      // अनुमति वाला पन्ना खुला हो तो उसके पीछे न छिपे
  switch (o.act) {
    case 'dial': set({ tab: 'k', dial: (o.num || '').replace(/[^\d+*#]/g, ''), st: [] }); break;
    case 'pad': set({ tab: 'k', dial: '', st: [] }); break;
    case 'recent': set({ tab: 'r', st: [] }); break;
    case 'reply': S.tab = 'r'; go('m', { p: p(), num: o.num }); break;
    case 'rem': S.st = []; remOpen(p(), o.num); break;
    case 'note': S.st = []; noteOpen(p()); break;
    case 'save': S.st = []; edit(p()); break;
    case 'open': person(p()); break;
    case 'vid': S.st = []; open('vid', { p: p(), num: o.num }); break;
    case 'bday': go('tool', { k: 'bd' }); break;
    default:
  }
};
window.alfaEvt = k => {
  if (!G.loaded) return;
  if (k === 'resume') { D.reload('db', 'calls'); if (S.feeAt) { S.feeAt = 0; D.soon(2500); return; } if (D.linked() && Date.now() - (YY().st.at || 0) > 180e3) D.soon(600); }
  else if (k === 'calls') { D.reload('db', 'calls'); D.soon(130e3); } else if (k === 'contacts') D.reload('phone'); else if (k === 'setup') D.reload('phone', 'calls', 'blocked', 'db');
};
window.addEventListener('online', () => D.soon(800));
look(); D.initSync(); D.tplPush(); G.info = JSON.parse(A.info()); D.readDb(); D.build(); if (!G.info.role && !A.kvGet('seen')) S.setup = 1; paint();
const start = D.reload('phone', 'calls', 'blocked', 'db').then(() => { G.loaded = 1; draw(); D.soon(1500); });
start.then(() => A.ready());
window.ALFA = { S, G, D, set, go, nb };                                       // जाँच के लिए

// पुराना WebView (Chrome 84 से पहले) flex में gap नहीं मानता: वहाँ बीच की दूरी margin से
export function gapFix(root = document.body) {
  for (const el of root.querySelectorAll('*')) {
    const c = getComputedStyle(el); if (!/flex/.test(c.display)) continue; const col = /column/.test(c.flexDirection), g = parseFloat(col ? c.rowGap : c.columnGap); if (!(g > 0)) continue;
    for (const k of [...el.children].slice(1)) if (!k.dataset.g) { k.dataset.g = 1; const p = col ? 'marginTop' : 'marginLeft'; k.style[p] = (parseFloat(getComputedStyle(k)[p]) || 0) + g + 'px'; }
  }
}
{
  const t = document.createElement('div'); t.style.cssText = 'display:flex;flex-direction:column;row-gap:1px;position:absolute;visibility:hidden'; t.append(document.createElement('i'), document.createElement('i')); document.body.append(t); const ok = t.scrollHeight === 1; t.remove();
  if (!ok) { let w = 0; new MutationObserver(() => { if (!w) w = requestAnimationFrame(() => { w = 0; gapFix(); }); }).observe(document.body, { childList: true, subtree: true }); }
}
