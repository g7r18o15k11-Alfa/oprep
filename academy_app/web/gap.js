/* पुराने हाज़िरी ऐप के काम: लगातार न आने वाले, अकादमी बंद के दिन, दिन की सूची, Excel (CSV), परीक्षा का नतीजा (drafts.js के बाद, live.js से पहले लोड होता है) */
'use strict';
Object.assign(S, { offs: [], gp: {}, gapD: [3, 7, 30], rb: '' });

/* ---------- अकादमी बंद ---------- */
/** इस दिन अकादमी बंद थी? { id, a, b, w } या undefined */
const offOf = d => S.offs.find(o => o.a <= d && d <= o.b), offT = o => dt(o.a, 1) + (o.b !== o.a ? L(' से ', ' to ') + dt(o.b, 1) : '');
const offNt = d => { const o = offOf(d); return o ? `<div class="fl1 nt" style="margin:0"><span class="tx"><b>${L('अकादमी बंद', 'Academy closed')}${o.w ? ': ' + esc(o.w) : ''}</b></span>${S.coach ? '' : btn('off', '', L('बदलें', 'Change'), '', 'style="flex:none"')}</div>` : ''; };

/* ---------- किस छात्र के लिए कौन-सा दिन गिना जाए ---------- */
/** हर बार पर्दा बनने पर नया: दिन → { m: [इस सत्र में आए बैच], e } */
let HC = {}; const hcClr = () => { HC = {}; };
const batOn = d => { if (HC[d]) return HC[d]; const K0 = HC.k = HC.k || new Map(D.S.map(s => [s.key, s.batch || ''])), a = ATT.d[d] || { m: {}, e: {} }, g = q => { const x = new Set(); for (const k in a[q]) if (K0.has(k)) x.add(K0.get(k)); return x; }; return HC[d] = { m: g('m'), e: g('e') }; };
/** उस दिन इस छात्र की हाज़िरी लगी थी? आया हो, हाथ से "नहीं आए" लिखा हो, या उसके सत्र में उसी के बैच का कोई आया हो। जिस बैच की हाज़िरी लगी ही नहीं, उसके छात्र ग़ैर-हाज़िर नहीं */
const heldS = (s, d) => { if (!ATT.held(d)) return !offOf(d) && ['m', 'e'].some(k => abOf(d, k)[s.key]); if (attended(s, d)) return true; const l = ['m', 'e'].filter(k => inSes(s, k)); if (l.some(k => abOf(d, k)[s.key])) return true; const g = batOn(d); return l.some(k => s.batch ? g[k].has(s.batch) : g[k].size > 0); };
/** लगातार कितने क्लास के दिन से नहीं आया: { n, last }; बंद के दिन और बताकर ली छुट्टी नहीं गिनती */
const gapOf = s => { const c = HC.g = HC.g || new Map(); if (c.has(s.key)) return c.get(s.key); const ds = HC.ds = HC.ds || [...new Set(Object.keys(ATT.d).concat(Object.keys(S.ab || {})))].filter(d => d <= T).sort().reverse(), from = dOf(s), r = { n: 0, last: '' }; for (const d of ds) { if (d < from) break; if (attended(s, d)) { r.last = d; break; } if (d === T && sesSt('e') < 2 || onLeave(s, d) || !heldS(s, d)) continue; r.n++; } c.set(s.key, r); return r; };
/** 1, 2, 3 = कौन-सी सीमा पार; 0 = कोई नहीं */
const gapLv = s => { const n = gapOf(s).n; return S.gapD.filter(x => n >= x).length; }, gapL = v => act().filter(s => (+v ? gapLv(s) === +v : gapLv(s))).sort((a, b) => gapOf(b).n - gapOf(a).n || (rollK(a) < rollK(b) ? -1 : 1));
const gapR = i => { const [a, b, c] = S.gapD; return i === 3 ? c + '+' : i === 2 ? (b === c - 1 ? b : b + '–' + (c - 1)) : a === b - 1 ? a : a + '–' + (b - 1); }, gapT = () => [1, 2, 3].map(i => [i, gapL(i).length]).filter(x => x[1]).map(([i, n]) => gapR(i) + L(' दिन: ', ' days: ') + n).join(', ');
/** घर संदेश गए तीन दिन नहीं हुए हों तो दोबारा नहीं */
const gapNew = l => l.filter(s => !(S.gp[s.key] && S.gp[s.key].d > FEE.addD(T, -3)));
const gapRow = () => { const n = gapL(0).length; return n ? `<button class="fl1" ${act1('ls', 'gap~0')}><span class="tx"><b class="r">${L('लगातार नहीं आए', 'Absent in a row')}</b> <span class="mut">${gapT()}</span></span>${ic('fwd')}</button>` : ''; };

LS.gap = v => { const l = gapL(v), nw = gapNew(l).filter(s => numOf(s, 'par')); return [L('लगातार नहीं आए', 'Absent in a row'), String(l.length),
  l.map(s => { const g = gapOf(s), m = S.gp[s.key]; return `<div class="row"><button style="display:contents" ${act1('stu', s.key)}>${av(s)}<span class="tx"><span class="nm">${esc(s.name)}</span><span class="sub">${g.last ? dS(g.last) + L(' तक आए', ' last seen') : L('दाख़िले के बाद नहीं आए', 'Never since admission')}${m ? L(', घर बताया ', ', parent told ') + dS(m.d) : ', ' + exT(s)}</span></span><span class="amt r">${g.n}<small>${L('दिन', 'days')}</small></span></button>${btn('dial', s.key, ic('call'), '', `style="flex:none" aria-label="${L('कॉल', 'Call')}, ${esc(s.name)}"`)}${gapLv(s) === 3 && !S.coach ? btn('stat', s.key, L('स्थिति', 'Status'), '', 'style="flex:none"') : ''}</div>`; }),
  l.length ? btn('gapGo', '', nw.length ? ic('wa') + L('अभिभावकों को संदेश (', 'Message parents (') + nw.length + ')' : L('सबके घर संदेश जा चुका है', 'All parents already told'), 'wa big', nw.length ? '' : 'disabled') : '',
  `<div class="pad g4">${[0, 1, 2, 3].map(i => btn('gapV', i, i ? gapR(i) + L(' दिन', ' days') : L('सब', 'All'), +v === i ? 'on' : '')).join('')}</div>`]; };

/* ---------- एक दिन की सूची, काग़ज़ पर ---------- */
const atT = (s, d) => { const q = ATT.d[d] || { m: {}, e: {} }; return ['m', 'e'].filter(k => q[k][s.key]).map(k => X(SES[k][0]) + ' ' + tm(q[k][s.key])).join(', '); };
const dayL = (d, b) => { const a = act().filter(s => dOf(s) <= d && (!b || s.batch === b)).sort((x, y) => rollK(x) < rollK(y) ? -1 : 1), y = a.filter(s => attended(s, d)), lv = a.filter(s => !attended(s, d) && onLeave(s, d)), n = a.filter(s => !attended(s, d) && !onLeave(s, d) && heldS(s, d)); return { y, n, lv, no: a.length - y.length - n.length - lv.length }; };
OUT.oday = o => { const { y, n, lv, no } = dayL(o.d, o.b), R = [L('रोल', 'Roll'), 2, '', 1], N0 = [L('नाम', 'Name'), 4.6];
  return ['plain', { title: L('हाज़िरी, ', 'Attendance, ') + dt(o.d, 1), date: wn(o.d) + L('वार', '') + (o.b ? ', ' + X(o.b) : ''), blocks: [{ k: 'tiles', l: [[L('आए', 'Present'), String(y.length), '#0a6332'], [L('नहीं आए', 'Absent'), String(n.length), '#a01b14'], [L('छुट्टी', 'On leave'), String(lv.length)]] },
    n.length && { k: 'h', t: L('नहीं आए', 'Absent') }, n.length && { k: 'tab', main: 1, cols: [R, N0, [L('लगातार', 'In a row'), 1.8, 'r', 1]], rows: n.map(s => ({ c: [rollT(s), s.name, o.d === T && gapOf(s).n ? gapOf(s).n + L(' दिन', ' days') : ''], col: '#a01b14' })) },
    lv.length && { k: 'h', t: L('छुट्टी पर', 'On leave') }, lv.length && { k: 'tab', main: 1, cols: [R, N0, [L('कारण', 'Reason'), 2.6, 'r']], rows: lv.map(s => ({ c: [rollT(s), s.name, lvOf(s, o.d).w || ''] })) },
    y.length && { k: 'h', t: L('आए', 'Present') }, y.length && { k: 'tab', main: 1, cols: [R, N0, [L('समय', 'Time'), 3.6, 'r']], rows: y.map(s => ({ c: [rollT(s), s.name, atT(s, o.d)], col: '#0a6332' })) },
    no && { k: 'note', t: L(no + ' छात्रों के बैच की हाज़िरी इस दिन नहीं लगी।', 'Attendance was not taken for the batch of ' + no + ' students.') }] }]; };

/* ---------- महीने की हाज़िरी, Excel के लिए ---------- */
/** = + - @ से शुरू लिखा हुआ Excel में सूत्र न बने */
const csvC = v => { v = String(v == null ? '' : v); return '"' + (/^[=+\-@\t]/.test(v) ? "'" : '') + v.replace(/"/g, '""') + '"'; };
function csvM(ym, b) {
  const nd = new Date(+ym.slice(0, 4), +ym.slice(5), 0).getDate(), ds = [...Array(nd)].map((_, i) => ym + '-' + p2(i + 1)).filter(d => d <= T), C = { p: 'P', a: 'A', h2: L('छुट्टी', 'Leave'), o: L('बंद', 'Closed') };
  const hd = [L('रोल', 'Roll'), L('नाम', 'Name'), L('बैच', 'Batch'), L('परीक्षा', 'Exam'), L('पिता', 'Father')].concat(S.coach ? [] : [L('मोबाइल', 'Mobile'), L('अभिभावक का मोबाइल', "Parent's mobile")], [L('आए (दिन)', 'Present (days)'), L('नहीं आए (दिन)', 'Absent (days)'), L('हाज़िरी %', 'Attendance %'), L('आख़िरी बार', 'Last seen'), L('लगातार नहीं आए (दिन)', 'Absent in a row (days)')], ds.map(d => dt(d)));
  const l = act().filter(s => !b || s.batch === b).sort((x, y) => rollK(x) < rollK(y) ? -1 : 1).map(s => { const [p, n] = attOf(s, ym), g = gapOf(s); return [s.roll, s.name, X(s.batch), X(s.target), s.father].concat(S.coach ? [] : [s.mobile, s.pmobile], [p, n - p, n ? Math.round(p / n * 100) : '', g.last, g.n], ds.map(d => C[dayC(s, d)] || '')); });
  return '\ufeff' + [hd, ...l].map(r => r.map(csvC).join(',')).join('\r\n');
}
const b64T = t => { const a = new TextEncoder().encode(t); let s = ''; for (let i = 0; i < a.length; i += 8192) s += String.fromCharCode(...a.subarray(i, i + 8192)); return btoa(s); };

/* ---------- परीक्षा का नतीजा ---------- */
const RST = ['लिखित', 'फ़िज़िकल', 'मेडिकल', 'दस्तावेज़', 'अंतिम चयन'], RRS = ['पास', 'फ़ेल', 'इंतज़ार'];
Object.assign(EN, { 'मेडिकल': 'Medical', 'दस्तावेज़': 'Documents', 'अंतिम चयन': 'Final selection', 'पास': 'Pass', 'फ़ेल': 'Fail', 'इंतज़ार': 'Awaited' });
const vRes = s => h24(L('असली परीक्षा का नतीजा', 'Real exam results'), S.coach ? '' : `<button ${act1('res', s.key + '~-1')}>+ ${L('जोड़ें', 'Add')}</button>`) + (s.res || []).map((r, i) => [r, i]).sort((a, b) => a[0].d < b[0].d ? 1 : -1).map(([r, i]) => `<button class="row" ${S.coach ? '' : act1('res', s.key + '~' + i)}><span class="tx"><span class="nm">${esc(X(r.n))}, ${X(r.st)}</span><span class="sub">${dt(r.d, 1)}${r.m ? ', ' + esc(r.m) : ''}</span></span><span class="${r.r === 'पास' ? 'gn' : r.r === 'फ़ेल' ? 'r' : 'mut'}" style="flex:none;font-weight:600">${X(r.r)}</span></button>`).join('');

Object.assign(SH, {
  off: () => { const l = S.offs.slice().sort((a, b) => a.a < b.a ? 1 : -1), f = S.f, n = offHit(f); return wrap(L('अकादमी बंद का दिन', 'Academy closed days'), `<div class="pad g2">${fld('oa', L('कब से', 'From'), 'date', { r: 1 })}${fld('ob', L('कब तक', 'Until'), 'date', { r: 1 })}${fld('ow', L('कारण, जैसे गणतंत्र दिवस', 'Reason, e.g. Republic Day'), 'text', { w: 1 })}</div><p class="nt">${n ? `<b class="r">${n}${L(' दिन की हाज़िरी लगी हुई है।', ' of these days already have attendance.')}</b> ${L('वह मिटेगी नहीं, पर बंद रहने तक गिनी नहीं जाएगी।', 'It is kept but not counted while the day stays closed.')}` : L('बंद के दिन किसी की ग़ैर-हाज़िरी, प्रतिशत और लगातार की गिनती में नहीं आते। रविवार लिखने की ज़रूरत नहीं।', 'Closed days never count as absence, in the percentage or in a row. Sundays need not be added.')}</p>${l.map(o => `<div class="row"><span class="tx"><span class="nm">${offT(o)}</span><span class="sub">${esc(o.w || '')}</span></span>${btn('offNo', o.id, L('हटाएँ', 'Remove'), 'bad', 'style="flex:none"')}</div>`).join('')}`, btn('offOk', '', L('बंद लिखें', 'Save as closed'), 'pri big', 'style="width:100%"')); },
  oday: o => wrap(L('दिन की सूची', 'Day list'), `<div class="pad" style="padding-bottom:0">${dd(o.b ? esc(X(o.b)) : L('सब बैच', 'All batches'), '', 'odayB', '', o.b ? 'set' : '')}</div>` + shot(), btn('print', '', L('सहेजें या भेजें', 'Save or send'), 'pri big', 'style="width:100%"')),
  res: o => { const s = by(o.k), f = S.f; return wrap(L('परीक्षा का नतीजा, ', 'Exam result, ') + esc(s.name), `<div class="pad g2">${fld('rn', L('परीक्षा', 'Exam'), LT.get('target').length ? LT.get('target') : TG, { w: 1 })}${fld('rs', L('चरण', 'Stage'), RST, { r: 1 })}${fld('rr', L('नतीजा', 'Result'), RRS, { r: 1 })}${fld('rd', L('तारीख़', 'Date'), 'date', { r: 1 })}${fld('rm', L('अंक या रैंक', 'Marks or rank'), 'text')}</div>${f.rs === 'अंतिम चयन' && f.rr === 'पास' && s.status === 'सक्रिय' && !S.coach ? `<p class="nt">${L('बधाई! अब आना बंद हो तो "और काम" में स्थिति "चयनित" कर दीजिए, फ़ीस रुक जाएगी।', 'Congratulations! If they stop coming, set the status to Selected under More, which stops fees.')}</p>` : ''}`, `<div class="${o.i < 0 ? '' : 'g2'}">${o.i < 0 ? '' : btn('resNo', '', L('हटाएँ', 'Remove'), 'bad big')}${btn('resOk', '', L('सहेजें', 'Save'), 'pri big', o.i < 0 ? 'style="width:100%"' : '')}</div>`); },
});
/** लिखी जा रही तारीख़ों में कितने दिन हाज़िरी लगी है */
const offHit = f => f.oa && f.ob && f.oa <= f.ob ? Object.keys(ATT.d).filter(d => d >= f.oa && d <= f.ob && ['m', 'e'].some(k => Object.keys(ATT.d[d][k]).length)).length : 0;
const offJot = (o, t) => D.notes.push({ id: uid('note:'), date: T, time: D.NOW, text: t + offT(o) + (o.w ? ', ' + o.w : ''), pic: '' });
Object.assign(A, {
  off: () => { const d = S.tab === 'att' ? aD() : T; S.f = { oa: d, ob: d, ow: '' }; open('off'); },
  offOk: () => { const f = S.f, w = (f.ow || '').trim(); if (!f.oa || !f.ob || f.oa > f.ob) return say(L('तारीख़ देखिए', 'Check the dates')); if (Date.parse(f.ob) - Date.parse(f.oa) > 60 * 864e5) return say(L('एक बार में 60 दिन तक', 'Up to 60 days at a time')); if (S.offs.some(o => o.a <= f.ob && f.oa <= o.b)) return say(L('इनमें से कोई दिन पहले से बंद लिखा है', 'One of these days is already closed')); const o = { id: uid('off'), a: f.oa, b: f.ob, w }; S.offs.push(o); offJot(o, L('अकादमी बंद: ', 'Academy closed: ')); close(); say(L('बंद लिखा, ग़ैर-हाज़िरी नहीं गिनेंगे', 'Saved, no absence will be counted')); },
  offNo: id => { const o = S.offs.find(x => x.id === id); if (!o) return; S.offs = S.offs.filter(x => x !== o); offJot(o, L('बंद का दिन हटाया: ', 'Closed day removed: ')); draw(); },
  gapV: i => { tops().w = 'gap~' + i; draw(); },
  gapGo: () => { const l = gapL(tops().w.split('~')[1]), nw = gapNew(l), ok = nw.filter(s => numOf(s, 'par')); if (!ok.length) return; const f = c => s => fill(txtOf(tplFor('gap', c)), s); startSend({ kind: 'gap', c: 'wa', to: 'par', list: ok.map(s => s.key), txt: f('wa'), sms: f('sms') }); if (nw.length > ok.length) say(nw.length - ok.length + L(' छात्रों के अभिभावक का नंबर नहीं है', ' students have no parent number')); },
  oday: d => open('oday', { d, b: '' }), odayB: () => menu([['', L('सब बैच', 'All batches'), '', tops().b ? '' : 'on']].concat(S.bt.map(b => [b.n, esc(X(b.n)), '', tops().b === b.n ? 'on' : ''])), v => { tops().b = v; }, { w: 50 }),
  repB: () => menu([['', L('सब बैच', 'All batches'), String(act().length), S.rb ? '' : 'on']].concat(S.bt.map(b => [b.n, esc(X(b.n)), String(act().filter(s => s.batch === b.n).length), S.rb === b.n ? 'on' : ''])), v => { S.rb = v; }, { w: 50 }),
  csv: async () => { if (!repAct().length) return say(L('इस बैच में कोई छात्र नहीं', 'No students in this batch')); const r = await N.ask('makeFile', fname(['ALFA', L('हाज़िरी', 'Attendance'), ymT(S.mon), S.rb && X(S.rb)].filter(Boolean).join(' ')) + '.csv', b64T(csvM(S.mon, S.rb))); if (!r.ok) return say(L('फ़ाइल नहीं बनी: ', 'File failed: ') + why(nerr(r))); open('out', { files: [r.file], pdf: 0 }); },
  res: v => { const [k, i] = v.split('~'), s = by(k), r = (s.res || [])[+i]; S.f = r ? { rn: r.n, rs: r.st, rr: r.r, rd: r.d, rm: r.m } : { rn: s.target || '', rs: RST[0], rr: RRS[0], rd: T }; open('res', { k, i: +i }); },
  resOk: () => { const o = tops(), s = by(o.k), f = S.f; if (!f.rn || !f.rs || !f.rr || !f.rd || f.rd > T) return say(L('परीक्षा, चरण, नतीजा और तारीख़ देखिए', 'Check the exam, stage, result and date')); const r = { d: f.rd, n: f.rn, st: f.rs, r: f.rr, m: (f.rm || '').trim() }; s.res = (s.res || []).slice(); if (o.i < 0) s.res.push(r); else s.res[o.i] = r; close(); say(L('नतीजा सहेजा', 'Result saved')); },
  resNo: () => { const o = tops(), s = by(o.k); s.res = s.res.filter((_, i) => i !== o.i); close(); },
});
