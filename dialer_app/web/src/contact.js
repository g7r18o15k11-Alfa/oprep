/* फ़ोन का कॉन्टैक्ट: पूरा बदलना, तस्वीर, पुराने कॉन्टैक्ट में नंबर जोड़ना, कॉल-सूची से हटाना।
   नियम: केवल वही पंक्ति भेजी जाती है जो बदली; जो जानकारी यहाँ नहीं दिखती उसे People.java छूता ही नहीं। */
export const FL = { phone: ['v', 't', 'l'], email: ['v', 't', 'l'], addr: ['v', 'city', 'st', 'pin', 't', 'l'], org: ['v', 'title', 'dept'], date: ['v', 't', 'l'], web: ['v'], nick: ['v'], rel: ['v', 't', 'l'], note: ['v'] };
const TX = { addr: ['v', 'city', 'st', 'pin'], org: ['v', 'title', 'dept'] }, NP = ['pre', 'giv', 'mid', 'fam', 'suf'];
const DT = { phone: 2, email: 1, addr: 1, date: 3, rel: 5 };
const snap = (k, r) => JSON.stringify(FL[k].map(f => r[f] === undefined ? '' : r[f]));
const blank = (k, r) => !(TX[k] || ['v']).some(f => String(r[f] || '').trim());
const joinN = n => NP.map(f => (n[f] || '').trim()).filter(Boolean).join(' ');
/** पूरा नाम बदला: जहाँ तक हो पुराने हिस्से (उपाधि, उपनाम) अपनी जगह रहें, नहीं तो सब पहले नाम में, ताकि फ़ोन नाम का क्रम न पलटे */
export function splitN(full, o) {
  let w = full.trim().replace(/\s+/g, ' '); const r = { pre: '', giv: '', mid: '', fam: '', suf: '' }; if (!o) return Object.assign(r, { giv: w });
  if (o.pre && w.startsWith(o.pre + ' ')) { r.pre = o.pre; w = w.slice(o.pre.length + 1); }
  if (o.suf && w.endsWith(' ' + o.suf)) { r.suf = o.suf; w = w.slice(0, -o.suf.length - 1); }
  const a = w.split(' '), c = f => (o[f] || '').trim() ? o[f].trim().split(/\s+/).length : 0, g = c('giv'), m = c('mid'), f = c('fam');
  if (g && a.length === g + m + f) { r.giv = a.slice(0, g).join(' '); r.mid = a.slice(g, g + m).join(' '); r.fam = a.slice(g + m).join(' '); }
  else if (f && a.length > 1) { r.fam = a.pop(); r.giv = a.join(' '); } else r.giv = w;
  return r;
}
export function dateIn(r) { const m = /^(\d{4}|-)-(\d\d)-(\d\d)(?:$|T)/.exec(r.v || ''); if (m) { r.y = m[1] === '-' ? '' : m[1]; r.m = +m[2]; r.d = +m[3]; } else if (r.v) r.raw = 1; return r; }
/** '' = ठीक, वरना ग़लती */
export function dateOut(r) {
  if (r.raw) return ''; if (!r.d && !r.m && !r.y) { r.v = ''; return ''; } if (!r.d || !r.m) return 'dm';
  const y = String(r.y || '').trim(); if (y && !/^(1[89]|20)\d\d$/.test(y)) return 'y'; const q = new Date(Date.UTC(+(y || 2000), r.m - 1, r.d)); if (q.getUTCMonth() !== r.m - 1) return 'd';
  r.v = (y || '-') + '-' + String(r.m).padStart(2, '0') + '-' + String(r.d).padStart(2, '0'); return '';
}
/** फ़ोन से आया कॉन्टैक्ट → पन्ने की स्थिति */
export function stateOf(g) {
  const t = { cid: g.cid || 0, raw: g.raw || 0, acc: g.acc || null, n0: (g.name || [])[0] || null, R: {}, gr: (g.gr || []).slice(), gr0: (g.gr || []).slice(), G: g.G || [], gNew: [], star0: g.star || 0, star: g.star || 0, ring0: g.ring || 'def', ring: g.ring || 'def', ringN: g.ringN || '', photo: g.photo || '' };
  t.name = Object.assign({ pre: '', giv: '', mid: '', fam: '', suf: '' }, t.n0 && Object.fromEntries(NP.map(f => [f, t.n0[f] || '']))); t.full = t.fb = joinN(t.name);       // fb: जिस पूरे नाम के हिस्से t.name में सही हैं
  for (const k in FL) t.R[k] = (g[k] || []).map(r => { const x = Object.assign({ k }, r); if (k === 'date') dateIn(x); x.o = snap(k, x); return x; });
  return t;
}
/** पन्ने की स्थिति → केवल बदली हुई चीज़ें */
export function diff(t) {
  const o = { cid: t.cid || 0, raw: t.raw || 0, acc: t.acc || { t: '', n: '' }, set: [] }, nm = {}, n1 = t.parts || t.full.trim() === t.fb ? t.name : splitN(t.full, t.n0);
  NP.forEach(f => { nm[f] = (n1[f] || '').trim(); }); const neu = !t.raw, was = t.n0 || {};
  if (NP.some(f => nm[f] !== (was[f] || '').trim()) || neu && joinN(nm)) o.set.push(joinN(nm) ? Object.assign({ k: 'name', ids: neu ? [] : was.ids || [] }, nm) : { k: 'name', ids: neu ? [] : was.ids || [], del: 1 });
  for (const k in FL) for (const r of t.R[k]) {
    if (r.ro) continue; const ids = neu ? [] : r.ids || [], e = r.del || blank(k, r); if (e && !ids.length) continue; if (e) { o.set.push({ k, ids, del: 1 }); continue; } if (ids.length && snap(k, r) === r.o) continue;
    const x = { k, ids }; FL[k].forEach(f => { x[f] = r[f] === undefined ? '' : r[f]; }); if (DT[k] && !x.t && !String(x.l).trim()) { x.t = DT[k]; x.l = ''; } o.set.push(x);
  }
  o.gAdd = t.gr.filter(i => neu || !t.gr0.includes(i)); o.gDel = neu ? [] : t.gr0.filter(i => !t.gr.includes(i) && t.G.some(g => g.id === i)); o.gNew = t.gNew.slice();
  if (neu && !t.cid || t.star !== t.star0) o.star = t.star ? 1 : 0; if (neu && !t.cid || t.ring !== t.ring0) o.ring = t.ring; if (t.np !== undefined) o.photo = t.np;
  o.same = !(o.set.length || o.gAdd.length || o.gDel.length || o.gNew.length || o.star !== undefined || o.ring !== undefined || o.photo !== undefined);
  return o;
}

export default function (E) {
  const { X, S, U, D, G, A, nb, kv, kvs, T, LG, key, pretty, IC, CL, I, In, Sv, Fl, tn, Sheet, Close, Av, Nm, draw, open, back, close, up, say, busy, photoPick, person, fresh, num1, email, pic, fldOf, formOf } = E;
  const perm = r => say(/ermission|denied/i.test(r.msg || '') ? T('कॉन्टैक्ट की अनुमति दीजिए: साइड पैनल, "फ़ोन की अनुमतियाँ"', 'Allow contacts: side panel, "Phone permissions"') : r.msg || T('नहीं सहेजा गया', 'Not saved'), 4500);
  const KT = () => ({
    phone: [[2, T('मोबाइल', 'Mobile')], [1, T('घर', 'Home')], [3, T('काम', 'Work')], [12, T('मुख्य', 'Main')], [7, T('दूसरा', 'Other')]], email: [[1, T('घर', 'Home')], [2, T('काम', 'Work')], [4, T('मोबाइल', 'Mobile')], [3, T('दूसरा', 'Other')]], addr: [[1, T('घर', 'Home')], [2, T('काम', 'Work')], [3, T('दूसरा', 'Other')]],
    date: [[3, T('जन्मदिन', 'Birthday')], [1, T('सालगिरह', 'Anniversary')], [2, T('दूसरी तारीख़', 'Other date')]], rel: [[5, T('पिता', 'Father')], [8, T('माता', 'Mother')], [14, T('पति/पत्नी', 'Spouse')], [2, T('भाई', 'Brother')], [13, T('बहन', 'Sister')], [3, T('बेटा/बेटी', 'Child')], [9, T('अभिभावक', 'Parent')], [6, T('दोस्त', 'Friend')], [12, T('रिश्तेदार', 'Relative')]],
  });
  // [नाम, चिह्न, रंग, जोड़ने के बटन पर शब्द, एक से ज़्यादा?]
  const SEC = () => ({ phone: [T('नंबर', 'Numbers'), IC.tel, CL.call, T('एक और नंबर', 'Add another number'), 1], email: [T('ईमेल', 'Email'), IC.mail, CL.sms, T('एक और ईमेल', 'Another email'), 1], addr: [T('पता', 'Address'), IC.pin, CL.no, T('एक और पता', 'Another address'), 1], org: [T('कंपनी, पद', 'Company'), IC.job, CL.nm], date: [T('जन्मदिन, तारीख़', 'Birthday, dates'), IC.cake, CL.fav, T('एक और तारीख़', 'Another date'), 1], web: [T('वेबसाइट', 'Website'), IC.link, CL.tg, T('एक और वेबसाइट', 'Another website'), 1], nick: [T('उपनाम', 'Nickname'), IC.user, CL.vid], rel: [T('रिश्तेदार', 'Relatives'), IC.duo, CL.his, T('एक और रिश्तेदार', 'Another relative'), 1], note: [T('कॉन्टैक्ट का नोट', 'Contact note'), IC.note, CL.note] });
  const mk = k => k === 'date' ? { k, t: DT[k], l: '', v: '', y: '', m: 0, d: 0 } : DT[k] ? { k, t: DT[k], l: '', v: '' } : { k, v: '' };
  const accOf = async () => { const r = await nb('accounts'), l = r.ok && r.v.length ? r.v : [{ t: '', n: '', l: T('केवल इस फ़ोन में', 'This phone only') }], w = kv('acc', ''), m = email(); return [l, l.find(a => a.t + '|' + a.n === w) || l.find(a => m && a.n === m) || l.find(a => a.t === 'com.google') || l[l.length - 1]]; };
  const grpOf = async a => { const r = await nb('groups', a.t, a.n); return r.ok ? r.v : []; };

  /** x: { num: जोड़ने वाला नंबर, pick: खुलते ही तस्वीर चुनें }
   *  छात्र पर यही एक पन्ना दोनों बदलता है: अकादमी का रिकॉर्ड (t.F) और फ़ोन का कॉन्टैक्ट। ऊपर वाला नाम वही है जो ऐप दिखाता है।
   *  फ़ोन में सहेजा न हो तो उसका कॉन्टैक्ट केवल t.pc चालू करने पर बनता है। */
  async function edit(p, x = {}) {
    { const q = fresh(p); if (!p.x || q.x === p.x) p = q; } let t; const st = p.x;
    if (p.cid) { const r = await nb('contactGet', String(p.cid)); if (!r.ok) return perm(r); t = stateOf(r.v); if (!t.star) t.star = t.star0 = D.favOf(p) ? 1 : 0; }
    else { t = stateOf({}); t.full = p.name && !st && !(p.unk && /^[\d+]/.test(p.name)) && !(p.of && !p.x) ? p.name : ''; t.R.phone = (p.nums.length ? p.nums : ['']).map(v => Object.assign(mk('phone'), { v })); if (p.nums.length && D.favOf(p)) t.star = 1; }
    if (!t.raw) { [t.accs, t.acc] = await accOf(); t.G = await grpOf(t.acc); }
    if (st) { t.F = formOf(st); t.F0 = Object.assign({}, t.F); if (!t.cid) t.name = splitN(st.name); t.full = t.fb = st.name; t.sph = D.photoUrl(st); t.pc = t.cid ? 1 : 0; }
    t.R.phone.forEach(r => { r.k0 = key(r.v); });
    if (!t.R.phone.length) t.R.phone.push(mk('phone'));
    if (x.num && !t.R.phone.some(r => key(r.v) === key(x.num))) { t.R.phone.push(Object.assign(mk('phone'), { v: x.num })); t.dirty = 1; }
    open('edit', Object.assign(t, { p })); if (x.pick) pickP(t);
  }
  const quit = () => { const t = S.st[S.st.length - 1]; if (t && (t.n === 'edit' || t.n === 'lead') && t.dirty) open('ask', { t: T('बदलाव छोड़ दें?', 'Discard changes?'), s: T('अभी जो बदला है वह सहेजा नहीं गया है।', 'What you changed has not been saved.'), y: T('छोड़ें', 'Discard'), f: () => { t.dirty = 0; S.st = S.st.filter(z => z !== t && z.n !== 'ask'); draw(); } }); else back(); };

  function TypeSel(t, k, r) {
    const l = KT()[k], own = r.t === 0, kn = l.some(z => z[0] === r.t);
    return X`<select class="fi ty" aria-label=${T('प्रकार', 'Type')} value=${String(r.t)} onChange=${e => { r.t = +e.target.value; if (r.t) r.l = ''; t.dirty = 1; draw(); }}>${!kn && !own && X`<option value=${String(r.t)}>${r.tl || T('दूसरा', 'Other')}</option>`}${l.map(([v, n]) => X`<option value=${String(v)}>${n}</option>`)}<option value="0">${own && r.l ? r.l : T('अपना नाम…', 'Custom…')}</option></select>`;
  }
  function RowEd(t, k, r, i, many) {
    const inp = (f, ph, o = {}) => X`<input class="fi" placeholder=${ph} aria-label=${ph} value=${r[f] || ''} ...${o} ref=${e => { if (e && r.foc === f) { r.foc = 0; e.focus(); } }} onInput=${e => { r[f] = e.target.value; t.dirty = 1; }}/>`;
    const x = X`<button class="ic xx" aria-label=${T('यह हटाएँ', 'Remove this')} onClick=${() => { r.del = 1; if (!(r.ids || []).length) t.R[k].splice(t.R[k].indexOf(r), 1); if (k === 'phone' && !t.R.phone.some(z => !z.del && !z.ro)) t.R.phone.push(mk('phone')); t.dirty = 1; draw(); }}>${Sv('M6 6l12 12M18 6L6 18', 17, 2.6)}</button>`;
    if (r.ro) return X`<div class="er" key=${k + i}><span class="fi ro">${pretty(r.v)}</span><span class="mut" style="flex:none;font-size:14px;padding:0 6px">${T(r.ro + ' में है', 'in ' + r.ro)}</span></div>`;
    const own = r.t === 0 && DT[k] && X`<div class="er"><input class="fi" placeholder=${T('अपना नाम, जैसे: दुकान', 'Your label, e.g. Shop')} aria-label=${T('अपना नाम', 'Label')} value=${r.l || ''} onInput=${e => { r.l = e.target.value; t.dirty = 1; }}/></div>`;
    let b;
    if (k === 'phone') b = X`<div class="er">${TypeSel(t, k, r)}${inp('v', T('नंबर', 'Number'), { type: 'tel' })}${x}</div>`;
    else if (k === 'email') b = X`<div class="er">${TypeSel(t, k, r)}${inp('v', T('ईमेल पता', 'Email address'), { type: 'email', autocapitalize: 'none' })}${x}</div>`;
    else if (k === 'web') b = X`<div class="er">${inp('v', 'https://', { type: 'url', autocapitalize: 'none' })}${x}</div>`;
    else if (k === 'nick') b = X`<div class="er">${inp('v', T('उपनाम', 'Nickname'))}${x}</div>`;
    else if (k === 'rel') b = X`<div class="er">${TypeSel(t, k, r)}${inp('v', T('नाम', 'Name'))}${x}</div>`;
    else if (k === 'org') b = X`<div class="er">${inp('v', T('कंपनी, स्कूल या दुकान', 'Company, school or shop'))}${x}</div><div class="er g">${inp('title', T('पद', 'Title'))}${inp('dept', T('विभाग', 'Department'))}</div>`;
    else if (k === 'note') b = X`<div class="er"><textarea class="fi" rows="3" style="resize:none;line-height:1.45" placeholder=${T('कॉन्टैक्ट के साथ रहने वाली बात', 'Kept with the contact')} aria-label=${T('कॉन्टैक्ट का नोट', 'Contact note')} value=${r.v} ref=${e => { if (e && r.foc) { r.foc = 0; e.focus(); } }} onInput=${e => { r.v = e.target.value; t.dirty = 1; }}></textarea>${x}</div>`;
    else if (k === 'addr') b = X`<div class="er">${TypeSel(t, k, r)}${inp('v', T('गाँव/मोहल्ला, सड़क', 'Street, locality'))}${x}</div><div class="er g3">${inp('city', T('शहर/ज़िला', 'City'))}${inp('st', T('राज्य', 'State'))}${inp('pin', T('पिन कोड', 'PIN code'), { inputmode: 'numeric' })}</div>`;
    else b = X`<div class="er">${TypeSel(t, k, r)}${r.raw ? inp('v', T('तारीख़', 'Date')) : X`<select class="fi" aria-label=${T('दिन', 'Day')} value=${String(r.d || 0)} onChange=${e => { r.d = +e.target.value; t.dirty = 1; draw(); }}><option value="0">${T('दिन', 'Day')}</option>${Array.from({ length: 31 }, (_, j) => X`<option value=${String(j + 1)}>${j + 1}</option>`)}</select>`}${x}</div>${!r.raw && X`<div class="er g"><select class="fi" aria-label=${T('महीना', 'Month')} value=${String(r.m || 0)} onChange=${e => { r.m = +e.target.value; t.dirty = 1; draw(); }}><option value="0">${T('महीना', 'Month')}</option>${Array.from({ length: 12 }, (_, j) => X`<option value=${String(j + 1)}>${U.mon(j)}</option>`)}</select>${inp('y', T('साल (न पता हो तो ख़ाली)', 'Year (optional)'), { inputmode: 'numeric', maxlength: 4 })}</div>`}`;
    return X`<div key=${k + i} class=${many ? 'erb' : ''}>${b}${own}</div>`;
  }
  const add = (t, k, f) => { t.R[k].push(Object.assign(mk(k), { foc: f || 'v' })); t.dirty = 1; draw(); };
  const Line = (d, c, t, s, f) => X`<button class="op" onClick=${f}><i style=${{ '--c': c }}>${Sv(d, 20, 2.1)}</i><span class="main" style="text-align:left"><span>${t}</span><span class="mut" style="font-size:14px;font-weight:500;overflow-wrap:anywhere">${s}</span></span>${Sv(IC.go, 18, 2.4)}</button>`;

  function Edit(t) {
    const sc = SEC(), live = k => t.R[k].filter(r => !r.del), ph = t.ns || t.sph || (t.np !== undefined ? t.np : t.photo), neu = !t.cid && !t.F, con = !t.F || t.pc, off = Object.keys(sc).filter(k => k !== 'phone' && !live(k).length);
    const Sec = k => { const l = live(k), [n, d, c, m, many] = sc[k]; return X`<div class="es" key=${k}><div class="eh"><i style=${{ '--c': c }}>${Sv(d, 16, 2.3)}</i><b>${n}</b>${many && X`<button class="chip sm n ib tt" style=${tn(c)} aria-label=${m} onClick=${() => add(t, k)}>${In(IC.plus, T('और', 'More'), 15)}</button>`}</div>${l.map((r, i) => RowEd(t, k, r, t.R[k].indexOf(r), l.length > 1))}</div>`; };
    const nmI = (f, l) => X`<input class="fi" placeholder=${l} aria-label=${l} value=${t.name[f]} onInput=${e => { t.name[f] = e.target.value; t.dirty = 1; }}/>`;
    return Sheet(X`<div class="hd" style="flex:none"><h2>${neu ? T('नया कॉन्टैक्ट', 'New contact') : T('कॉन्टैक्ट बदलें', 'Edit contact')}</h2>${Close(quit)}</div>
<div class="sc ed" ref=${e => { if (e && t.sy) { e.scrollTop = t.sy; t.sy = 0; } }} onScroll=${e => { t.y = e.currentTarget.scrollTop; }}>
<div class="ep"><button class="av" aria-label=${ph ? T('तस्वीर बदलें', 'Change picture') : T('तस्वीर लगाएँ', 'Add picture')} onClick=${() => pickP(t)} style=${{ width: '78px', height: '78px', backgroundColor: ph ? 'transparent' : 'var(--sf)', color: 'var(--ac)' }}>${ph ? X`<img src=${ph} alt=""/>` : Sv(IC.pho, 32, 1.9)}</button>
<div class="main" style="gap:7px"><button class="chip sm ib tt" style=${tn(CL.pho)} onClick=${() => pickP(t)}>${In(IC.pho, ph ? T('तस्वीर बदलें', 'Change picture') : T('तस्वीर लगाएँ', 'Add picture'), 18)}</button>
<div class="g2" style="gap:7px">${ph && !t.sph && !t.ns ? X`<button class="chip sm ib tt" style=${tn(CL.no)} onClick=${() => { t.np = t.photo ? '' : undefined; t.dirty = 1; draw(); }}>${In(IC.bin, T('हटाएँ', 'Remove'), 17)}</button>` : ''}<button class=${'chip sm ib tt ' + (t.star ? 'on' : '')} aria-pressed=${!!t.star} style=${tn(CL.fav, ph && !t.sph && !t.ns ? {} : { gridColumn: '1/-1' })} onClick=${() => { t.star = t.star ? 0 : 1; t.dirty = 1; draw(); }}>${t.star ? Fl(IC.star, 17) : Sv(IC.star, 17, 2.2)}<span>${T('पसंदीदा', 'Favourite')}</span></button></div></div></div>
<div class="es"><div class="eh"><i style=${{ '--c': CL.nm }}>${Sv(IC.user, 16, 2.3)}</i><b>${T('नाम', 'Name')}</b>${!t.F && X`<button class="chip sm n ib tt" style=${tn(CL.nm)} aria-pressed=${!!t.parts} onClick=${() => { if (t.parts) t.full = t.fb = joinN(t.name); else if (t.full.trim() !== t.fb) t.name = splitN(t.full, t.n0); t.parts = !t.parts; draw(); }}>${t.parts ? T('एक साथ', 'One field') : T('अलग-अलग', 'Split')}</button>`}</div>
${t.parts ? X`<div class="er g">${nmI('pre', T('उपाधि: श्री, डॉ.', 'Prefix'))}${nmI('giv', T('पहला नाम', 'First name'))}</div><div class="er g">${nmI('mid', T('बीच का नाम', 'Middle name'))}${nmI('fam', T('अंतिम नाम', 'Last name'))}</div><div class="er g">${nmI('suf', T('नाम के बाद: जूनियर', 'Suffix'))}<span></span></div>` : X`<div class="er"><input class="fi" aria-label=${T('नाम', 'Name')} placeholder=${T('पूरा नाम', 'Full name')} value=${t.full} onInput=${e => { t.full = e.target.value; t.dirty = 1; }} ref=${e => { if (e && !t.foc) { t.foc = 1; if (!t.full && neu) e.focus({ preventScroll: true }); } }}/></div>`}</div>
${con && Sec('phone')}
${neu && live('phone').some(r => U.dig(r.v).length > 6) && G.phone.length > 0 && X`<button class="chip w sm ib tt" style=${tn(CL.his, { marginTop: '9px' })} onClick=${() => open('ato', { num: live('phone')[0].v, q: '' })}>${In(IC.user, T('पहले से बने कॉन्टैक्ट में जोड़ें', 'Add to an existing contact'), 18)}</button>`}
${con && Object.keys(sc).filter(k => k !== 'phone' && live(k).length).map(Sec)}
${con && off.length > 0 && X`<div class="es"><p class="mut" style="font-size:14px;font-weight:600;margin:0 2px 7px">${T('और जोड़ें', 'Add more')}</p><div class="wr">${off.map(k => X`<button key=${k} class="chip sm ib tt" style=${tn(sc[k][2])} onClick=${() => add(t, k)}>${In(sc[k][1], sc[k][0], 17)}</button>`)}</div></div>`}
${t.F && Stu(t)}
${t.F && !t.cid && X`<div class="in2" style="margin-top:12px"><button class="op" role="switch" aria-checked=${!!t.pc} onClick=${() => { t.pc = t.pc ? 0 : 1; t.dirty = 1; draw(); }}><i style=${{ '--c': t.pc ? CL.call : CL.nm }}>${Sv(t.pc ? IC.ok : IC.user, 20, 2.3)}</i><span class="main" style="text-align:left"><span>${T('फ़ोन के कॉन्टैक्ट में भी सहेजें', 'Also save to phone contacts')}</span><span class="mut" style="font-size:14px;font-weight:500">${t.pc ? T('हाँ, सहेजते ही बनेगा', 'Yes, on saving') : T('अभी केवल अकादमी के रिकॉर्ड में है', 'Now only in the academy record')}</span></span></button></div>`}
${con && X`<div class="in2" style="margin-top:12px">${Line(IC.duo, CL.his, T('ग्रुप', 'Groups'), t.G.filter(g => t.gr.includes(g.id)).map(g => g.n).concat(t.gNew).join(', ') || T('किसी ग्रुप में नहीं', 'In no group'), () => { t.go = !t.go; draw(); })}
${t.go && X`<div style="padding:4px 12px 12px"><div class="wr">${t.G.map(g => { const on = t.gr.includes(g.id); return X`<button key=${g.id} class=${'chip sm n tt ' + (on ? 'on' : '')} aria-pressed=${on} style=${tn(CL.his)} onClick=${() => { t.gr = on ? t.gr.filter(i => i !== g.id) : t.gr.concat(g.id); t.dirty = 1; draw(); }}>${g.n}</button>`; })}${t.gNew.map(n => X`<button key=${'n' + n} class="chip sm n tt on" aria-pressed="true" style=${tn(CL.his)} onClick=${() => { t.gNew = t.gNew.filter(z => z !== n); draw(); }}>${n}</button>`)}</div>
<div class="er" style="margin-top:8px"><input class="fi" placeholder=${T('नए ग्रुप का नाम', 'New group name')} aria-label=${T('नए ग्रुप का नाम', 'New group name')} value=${t.gq || ''} onInput=${e => { t.gq = e.target.value; }}/><button class="chip n sm a" style="min-height:48px" onClick=${() => { const n = (t.gq || '').trim(), g = t.G.find(z => z.n === n); if (!n) return say(T('ग्रुप का नाम लिखिए', 'Enter a group name')); if (g) { if (!t.gr.includes(g.id)) t.gr.push(g.id); } else if (!t.gNew.includes(n)) t.gNew.push(n); t.gq = ''; t.dirty = 1; draw(); }}>${T('जोड़ें', 'Add')}</button></div></div>`}
${Line(IC.bell2, CL.sch, T('रिंगटोन', 'Ringtone'), t.ring === 'def' ? T('फ़ोन वाली ही', 'Phone default') : t.ring === 'sil' ? T('कोई आवाज़ नहीं', 'Silent') : t.ringN || T('अलग रिंगटोन', 'Custom tone'), async () => { const r = await nb('pickTone', t.ring); if (r.ok) { if (r.v !== t.ring) t.dirty = 1; t.ring = r.v; t.ringN = r.name || ''; draw(); } else if (r.code === 'NONE') say(T('फ़ोन का रिंगटोन चुनने वाला पन्ना नहीं खुला', 'The ringtone picker did not open')); })}
${t.raw ? X`<div class="op"><i style=${{ '--c': CL.cp }}>${Sv(IC.cloud, 20, 2.1)}</i><span class="main"><span>${T('कहाँ सहेजा है', 'Saved in')}</span><span class="mut" style="font-size:14px;font-weight:500;overflow-wrap:anywhere">${t.acc.l}</span></span></div>`
    : X`<label class="op"><i style=${{ '--c': CL.cp }}>${Sv(IC.cloud, 20, 2.1)}</i><span class="main"><span>${T('कहाँ सहेजें', 'Save in')}</span><select class="fi" style="min-height:44px;margin:2px 0 6px" aria-label=${T('कहाँ सहेजें', 'Save in')} value=${t.acc.t + '|' + t.acc.n} onChange=${async e => { t.acc = t.accs.find(a => a.t + '|' + a.n === e.target.value); t.gr = []; t.gNew = []; kvs('acc', e.target.value); t.G = await grpOf(t.acc); draw(); }}>${t.accs.map(a => X`<option value=${a.t + '|' + a.n}>${a.l}</option>`)}</select></span></label>`}</div>`}
${t.cid > 0 && X`<button class="chip w sm ib tt" style=${tn(CL.no, { marginTop: '12px' })} onClick=${() => delC(t)}>${In(IC.bin, T('कॉन्टैक्ट हटाएँ', 'Delete contact'), 18)}</button>`}</div>
<button class="chip w big a ib" style="flex:none;margin-top:8px" onClick=${() => save(t)}>${In(IC.ok, T('सहेजें', 'Save'), 21)}</button>`, 'fix tall', '');
  }
  /** छात्र का अकादमी रिकॉर्ड: एडमिशन फ़ॉर्म के वही खाने (नाम ऊपर है) */
  const Stu = t => X`${D.FORM.map(([a, b, l], i) => X`<div class="es" key=${'f' + i}><div class="eh"><i style=${{ '--c': D.COL['छात्र'] }}>${Sv([IC.cap, IC.pin, IC.doc][i], 16, 2.3)}</i><b>${i ? T(a, b) : T('छात्र की जानकारी', 'Student details')}${!i && t.p.x.roll ? X`<span class="mut" style="font-weight:600">${', ' + t.p.x.roll}</span>` : ''}</b></div><div class="g2" style="gap:8px 10px">${l.filter(z => z[0] !== 'name').map(z => fldOf(t, z))}</div></div>`)}
${!D.done(t.p.x) && X`<button class="chip w sm ib tt" style=${tn(D.COL['छात्र'], { marginTop: '10px' })} onClick=${() => open('adm', { f: Object.assign({}, t.F, { name: t.full }) })}>${In(IC.cap, T('फ़ॉर्म पूरा करें, रोल नंबर लें', 'Complete form, get roll number'), 18)}</button>`}`;
  /** नंबर एक जगह बदला तो दूसरी जगह भी, अगर पहले दोनों एक ही थे */
  function pair(t) {
    const F = t.F, F0 = t.F0, was = Object.assign({}, F);
    for (const r of t.R.phone) { if (r.del || r.ro || !r.k0) continue; const k = key(r.v); if (k !== r.k0) { if (U.dig(r.v).length > 9) for (const f of ['mobile', 'wa', 'pmobile']) if (was[f] === F0[f] && key(F0[f]) === r.k0) F[f] = k; } else if (was.mobile !== F0.mobile && key(F0.mobile) === r.k0 && U.dig(was.mobile).length > 9) r.v = key(was.mobile); }
  }
  const pickP = t => { t.sy = t.y || 0; photoPick(s => { t[t.F ? 'ns' : 'np'] = s; t.dirty = 1; draw(); }, !t.F); };
  async function put(o) { busy(T('सहेजा जा रहा है…', 'Saving…')); let r; try { r = await nb('contactPut', JSON.stringify(o)); } finally { busy(); } if (r.ok) { D.thumbDrop(o.cid, r.v); await D.reload('phone'); } return r; }
  async function save(t) {
    if (t.sav) return; const live = k => t.R[k].filter(r => !r.del); if (t.gq && t.gq.trim()) { t.gNew.push(t.gq.trim()); t.gq = ''; }
    let ch = null; const pc = !t.F || t.pc;
    if (t.F) {
      t.full = t.full.trim(); if (!t.full) return say(T('नाम लिखिए', 'Enter a name')); pair(t); ch = {}; if (t.full !== t.p.x.name) ch.name = t.full;
      for (const z of D.FL) { const k = z[0], v = String(t.F[k] || '').trim(); if (k === 'name' || v === String(t.F0[k] || '').trim()) continue; if (!v) return say(D.fl(k) + T(': ख़ाली नहीं हो सकता, सही जानकारी लिखिए', ': cannot be empty, enter the correct value'), 3500); ch[k] = v; }
      if (ch.target === 'अन्य') return say(T('परीक्षा का नाम लिखिए', 'Enter the exam name')); const bad = D.check(ch, t.F); if (bad.length) return say(T('ठीक कीजिए: ', 'Please fix: ') + bad.slice(0, 2).join(', '), 3500);
    }
    if (pc) for (const r of live('date')) { const e = dateOut(r); if (e) return say(e === 'dm' ? T('तारीख़ में दिन और महीना दोनों चुनिए', 'Choose both day and month') : e === 'y' ? T('साल चार अंकों में लिखिए, जैसे 1998', 'Write the year in four digits, e.g. 1998') : T('यह तारीख़ उस महीने में नहीं होती', 'That date does not exist'), 3500); }
    if (pc) for (const r of live('phone')) if (!r.ro && r.v.trim() && U.dig(r.v).length < 3) return say(T('नंबर अधूरा है: ', 'Number is incomplete: ') + r.v);
    if (pc) for (const r of live('email')) if (r.v.trim() && !/^\S+@\S+\.\S+$/.test(r.v.trim()) && snapE(r)) return say(T('ईमेल ठीक नहीं है: ', 'Email looks wrong: ') + r.v, 3500);
    const nm = t.parts ? joinN(t.name) : t.full.trim(), nums = live('phone').filter(r => U.dig(r.v).length > 2); if (!nm && !live('org').some(r => r.v.trim())) return say(T('नाम लिखिए', 'Enter a name')); if (pc && !nums.length) return say(T('नंबर लिखिए', 'Enter a number'));
    let cut = 0; for (const r of live('note')) if (snap('note', r) !== r.o) { const c = D.noteClean(r.v); if (c !== r.v) { r.v = c; cut = 1; } }
    const o = diff(t), wr = pc && !o.same, sx = t.F && t.p.x; if (!wr && !(ch && Object.keys(ch).length) && !t.ns && t.star === t.star0) { t.dirty = 0; return back(); }
    t.sav = 1; if (wr) { const r = await put(o); if (!r.ok) { t.sav = 0; return perm(r); } }
    if (sx) {
      if (Object.keys(ch).length) D.stuEdit(sx, ch); if (t.ns) await D.photoPut(sx.key, t.ns, 1); t.sav = 0;
      if (t.star !== t.star0) t.p.nums.forEach(z => A.metaSet(z, 'fav', t.star ? '1' : '0')); D.readDb(); D.build(); t.dirty = 0; const n = D.stuNum(sx) || num1(t.p); person(D.who(n), n); return say(T('सहेजा', 'Saved'));
    }
    t.sav = 0;
    if (t.star !== t.star0 || !t.cid && t.star) nums.forEach(z => A.metaSet(z.v, 'fav', t.star ? '1' : '0')); D.readDb(); D.build(); t.dirty = 0; person(D.who(nums[0].v), nums[0].v); say(cut ? T('सहेजा। आधार जैसा 12 अंक का नंबर हटा दिया, वह कहीं नहीं रखा जाता।', 'Saved. A 12-digit Aadhaar-like number was removed; it is never stored.') : T('सहेजा', 'Saved'), cut ? 4500 : undefined);
  }
  const snapE = r => snap('email', r) !== r.o;
  const delC = t => open('ask', { t: T('यह कॉन्टैक्ट हटाएँ?', 'Delete this contact?'), s: (t.full || pretty(num1(t.p))) + '\n' + T('फ़ोन और उससे जुड़े खाते, दोनों से हटेगा और यहाँ से वापस नहीं आएगा। नोट, कॉल-लॉग और अकादमी की जानकारी बनी रहेगी।', 'It will be removed from the phone and its linked account and cannot be brought back here. Notes, call log and academy data stay.'), y: T('हटाएँ', 'Delete'), bad: 1, f: async () => { const r = await nb('contactDel', String(t.cid)); if (!r.ok) { back(); return perm(r); } t.dirty = 0; close(); await D.reload('phone'); say(T('कॉन्टैक्ट हटाया', 'Contact deleted')); } });

  // ---------- तस्वीर ----------
  async function photoSave(p, s) { const g = await nb('contactGet', String(p.cid)); if (!g.ok) return perm(g); const t = stateOf(g.v); if (!t.raw) t.acc = (await accOf())[1]; t.np = s; const r = await put(diff(t)); if (!r.ok) return perm(r); S.st = S.st.filter(z => z.n !== 'pho'); draw(); say(s ? T('तस्वीर लग गई', 'Picture saved') : T('तस्वीर हटाई', 'Picture removed')); }
  /** तस्वीर हो तो बड़ी दिखे, न हो तो सीधे चुनने का पन्ना */
  const has = p => p.x && G.ph[p.x.key] ? 2 : p.cid && p.ph ? 1 : 0;
  function pickFor(p) { if (p.x) return photoPick(async s => { await D.photoPut(p.x.key, s, 1); S.st = S.st.filter(z => z.n !== 'pho'); draw(); say(T('तस्वीर लग गई', 'Picture saved')); }); if (!p.cid) return edit(p, { pick: 1 }); photoPick(s => photoSave(p, s), 1); }
  function photoFor(p) { const q = fresh(p); p = p.x && q.x !== p.x ? p : q; if (has(p)) open('pho', { p }); else pickFor(p); }
  const Pho = t => { const q = fresh(t.p), p = t.p = t.p.x && q.x !== t.p.x ? t.p : q, h = has(p), r = h === 2 ? .8 : 1, w = Math.min(innerWidth / S.v.z - 28, 460, (innerHeight / S.v.z - 190) * r); return Sheet(X`<div class="hd"><h2 class="nm">${p.name}</h2>${Close()}</div><div class="phb" style=${{ width: w + 'px', height: w / r + 'px' }}>${pic(p, 1) && X`<img src=${pic(p, 1)} alt=${p.name}/>`}</div>
<div class=${h === 2 ? '' : 'g2'}>${h !== 2 && X`<button class="chip big ib tt" style=${tn(CL.no)} onClick=${() => photoSave(p, '')}>${In(IC.bin, T('हटाएँ', 'Remove'), 20)}</button>`}<button class="chip w big a ib" onClick=${() => pickFor(p)}>${In(IC.pho, T('बदलें', 'Change'), 21)}</button></div>`); };

  // ---------- पहले से बने कॉन्टैक्ट में नंबर जोड़ना ----------
  function Ato(t) {
    const hit = t.q.trim() ? U.finder(t.q) : () => 1, l = G.people.filter(p => p.cid && hit(p)).slice(0, 80);
    return Sheet(X`<div class="hd"><h2>${pretty(t.num)}</h2>${Close()}</div><p class="mut" style="font-size:15px">${T('किस कॉन्टैक्ट में जोड़ना है?', 'Which contact should get it?')}</p><input class="fi" style="flex:none;margin:8px 0" value=${t.q} aria-label=${T('नाम खोजें', 'Search name')} placeholder=${T('नाम खोजें', 'Search name')} onInput=${e => up({ q: e.target.value })}/>
<div class="sc"><div class="in2">${l.map(p => X`<button class="pick" key=${p.id} onClick=${() => { S.st = S.st.filter(z => z.n !== 'ato' && z.n !== 'edit'); edit(p, { num: t.num }); }}>${Av(p, 38)}<span class="main">${Nm(p.name)}<span class="sub">${p.nums.map(pretty).join(', ')}</span></span></button>`)}</div>${!l.length && X`<p class="no">${T('इस नाम का कोई नहीं मिला।', 'No one found.')}</p>`}</div>`, 'fix tall');
  }

  // ---------- कॉल-सूची से हटाना ----------
  const CT = E.CT, ofNum = n => { const k = key(n); return k ? G.calls.filter(c => key(c.n) === k) : []; };
  function delOpen(p, n, ids) { const all = ofNum(n); if (!all.length && !(ids || []).length) return say(T('कॉल-लॉग में इनकी कोई कॉल नहीं है', 'No calls with them in the call log')); open('del', { p, num: n, ids: ids || [] }); }
  function Del(t) {
    const all = ofNum(t.num), one = G.calls.filter(c => t.ids.includes(c.i)), k = one.length, c = one[0], go = async (ids, num, ms) => {
      if (t.sav) return; t.sav = 1; const r = await nb('callsDel', JSON.stringify(ids), num); t.sav = 0;
      if (!r.ok) return say(r.code === 'PERM' ? T('कॉल-लॉग बदलने की अनुमति नहीं मिली', 'Permission to change the call log was not given') : r.msg || T('नहीं हटी', 'Not removed'), 4000);
      S.st = S.st.filter(z => z.n !== 'del' && z.n !== 'hm'); await D.reload('calls', 'db'); say(r.v ? ms(r.v) : T('यह कॉल पहले ही हट चुकी है', 'Already removed'));
    }, m = n => T(n + ' कॉल हटाई', n + (n > 1 ? ' calls removed' : ' call removed'));
    return Sheet(X`<div class="hd"><h2>${T('कॉल-लॉग से हटाएँ', 'Remove from call log')}</h2>${Close()}</div><p style="font-size:17px;font-weight:600;line-height:1.4">${t.p.name}</p><p class="mut" style="font-size:15px;line-height:1.45;margin:2px 0 12px">${T('केवल कॉल की सूची से हटेगा, और वापस नहीं आएगा। नोट, पूछताछ और कॉन्टैक्ट बने रहेंगे।', 'Only the call log changes, and it cannot be undone. Notes, leads and the contact stay.')}</p><div style="display:grid;gap:9px">
${k > 0 && X`<button class="chip big ib tt" style=${tn(CL.no, { justifyContent: 'flex-start', padding: '8px 16px', textAlign: 'left' })} onClick=${() => go(t.ids, '', m)}>${Sv(IC.bin, 21, 2.2)}<span class="main"><span>${k > 1 ? T('ये ' + k + ' कॉल', 'These ' + k + ' calls') : T('यह एक कॉल', 'This one call')}</span><span style="font-size:14px;font-weight:500">${CT(c) + ', ' + U.when(c.at)}</span></span></button>`}
${all.length > 0 && all.length > k && X`<button class="chip big ib rd" style="justify-content:flex-start;padding:8px 16px;text-align:left" onClick=${() => go([], t.num, m)}>${Sv(IC.bin, 21, 2.2)}<span class="main"><span>${T('इस नंबर की सारी कॉल (' + all.length + ')', 'All calls of this number (' + all.length + ')')}</span><span style="font-size:14px;font-weight:500">${pretty(t.num)}</span></span></button>`}
<button class="chip big" onClick=${back}>${T('रहने दें', 'Keep')}</button></div>`);
  }
  return { edit, Edit, quit, photoFor, Pho, Ato, delOpen, Del };
}
