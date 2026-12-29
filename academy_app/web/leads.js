/* लीड्स ऐप की शीट ("Alfa Leads") से सीधा जोड़। live.js से पहले लोड होता है।
 * पढ़ना: Untitled (WhatsApp से आई पूछताछ; यहाँ कभी नहीं लिखते), App_Actions (लीड बैंक), App_Config (स्थितियों और परीक्षाओं के नाम)।
 * लिखना: केवल App_Actions, और उसमें भी केवल वही खाने जो यहाँ बदले। पहले बदलाव फ़ोन में "भेजनी बाकी" में जाता है, तब पर्दे पर; इसलिए बिना इंटरनेट भी नहीं खोता।
 * हर बार लिखने से ठीक पहले शीट दोबारा पढ़ी जाती है, इसलिए जवाब खो जाए तो भी पंक्ति या नोट दोहरा नहीं होता।
 * दो फ़ोन: लिखा हुआ बदलाव (op.sent) कतार में तब तक रहता है जब तक बाद की पढ़ाई में शीट पर दिख न जाए; दूसरे फ़ोन ने उसी पल ऊपर से लिख दिया हो तो फिर भेजा जाता है।
 * बिना इंटरनेट लिखा पुराना बदलाव शीट की उससे नई स्थिति, तारीख़, नाम या परीक्षा को नहीं दबाता (op.old = बदलते समय फ़ोन ने क्या देखा था); नोट हर हाल में जुड़ता है */
'use strict';
/** लीड्स शीट के नोट में हर बात एक पंक्ति में होती है (लीड्स ऐप वैसे ही पढ़ता है), इसलिए लिखने वाले का Enter इस निशान से जाता है और यहाँ फिर पंक्ति बनकर दिखता है */
const LNL = ' ⏎ ';
const LD = (() => {
  const API = 'https://sheets.googleapis.com/v4/spreadsheets/', TB = 'App_Actions', APPN = 'ALFA अकादमी ऐप', OWN0 = 60;
  const ST0 = [['Naya', 'नया', 0], ['Call kiya', 'बात हुई', 1], ['Pragati mein', 'बात चल रही', 1], ['Ichchhuk', 'इच्छुक', 2], ['Join karna', 'जॉइन करना चाहता', 3], ['Demo tay', 'डेमो तय', 3], ['Demo aaya', 'डेमो आया', 3], ['Pakka', 'पक्का, आएगा ही', 4], ['Joined', 'जुड़ गया', 5], ['Cold', 'इच्छुक नहीं', -1], ['Number galat/spam', 'ग़लत नंबर / स्पैम', -1], ['Dusre shehar', 'दूसरा शहर (दूर)', -1]];
  const EN0 = { 'Naya': 'New', 'Call kiya': 'Talked', 'Pragati mein': 'In progress', 'Ichchhuk': 'Interested', 'Join karna': 'Wants to join', 'Demo tay': 'Demo fixed', 'Demo aaya': 'Came for demo', 'Pakka': 'Confirmed', 'Joined': 'Joined', 'Cold': 'Not interested', 'Number galat/spam': 'Wrong number / spam', 'Dusre shehar': 'Another city (far)' };
  const EX0 = [['होमगार्ड', 'home guard,homeguard,होमगार्ड,होम गार्ड,junoon,जुनून'], ['सिपाही', 'sipahi,सिपाही,constable,कांस्टेबल,police,पुलिस'], ['दरोगा', 'daroga,दरोगा,दारोगा,sub inspector,bpssc'], ['SSC', 'ssc,cgl,chsl,mts'], ['रेलवे', 'railway,rrb,ntpc,group d,रेलवे'], ['अग्निवीर', 'agniveer,अग्निवीर,army,सेना']];
  /** लीड्स ऐप का छोटा नाम → दाख़िले के फ़ॉर्म वाला पूरा नाम। "SSC" और "रेलवे" में कई परीक्षाएँ हैं, इसलिए वे वैसे ही रहते हैं */
  const FULL = { 'सिपाही': 'बिहार पुलिस सिपाही', 'दरोगा': 'बिहार पुलिस दरोगा', 'होमगार्ड': 'बिहार होमगार्ड' };
  let d = N.get('ld', null) || { l: [], st: null, ex: null, at: 0 }, q = N.get('ld_q', []), busy = null; const G = { err: '', get at() { return d.at; }, get n() { return q.filter(o => !o.sent).length; }, on: () => !!CFG.leadsId && !S.coach };
  const keep = () => N.put('ld_q', q), sts = () => d.st || ST0, stX = k => sts().find(x => x[0] === k), step = k => { const x = stX(k), n = x ? x[2] : 1; return n < 0 ? 9 : n; };
  G.stT = k => { const x = stX(k); return L(x ? x[1] : k, EN0[k] || (x ? x[1] : k)); }; G.sts = sts; G.step = step; G.exT = e => FULL[e] || e || '';
  const key = s => { let n = String(s || '').replace(/\D/g, ''); if (n.length === 11 && n[0] === '0') n = n.slice(1); if (n.length === 10 && /^[6-9]/.test(n)) return '91' + n; return n.length >= 11 && n.length <= 15 ? n : ''; }, n10 = k => /^91[6-9]\d{9}$/.test(k) ? k.slice(2) : k; G.key = key;
  const pts = s => { const m = /^\s*(\d{1,2})[\/\-.](\d{1,2})[\/\-.](\d{4})(?:[ ,T]+(\d{1,2}):(\d{2}))?/.exec(String(s || '')); if (m) return `${m[3]}-${p2(+m[2])}-${p2(+m[1])}T${m[4] ? p2(+m[4]) + ':' + m[5] : '00:00'}`; const t = Date.parse(s); return isNaN(t) ? '' : ALFASync.ist(t).slice(0, 16); };
  const dmy = x => `${x.slice(8, 10)}/${x.slice(5, 7)}/${x.slice(0, 4)}`, stamp = () => { const n = nowT(); return dmy(n) + ' ' + n.slice(11, 19); };
  const exam = t => { t = ' ' + String(t || '').toLowerCase() + ' '; let b = '', bi = 1e9; for (const [n, kw] of d.ex || EX0) for (const k of String(kw || '').toLowerCase().split(',').map(x => x.trim()).filter(Boolean)) { const i = t.indexOf(k); if (i >= 0 && i < bi) { bi = i; b = n; } } return b; };
  /** फ़ॉर्म वाला पूरा नाम → लीड्स ऐप का नाम, ताकि दोनों ऐप के फ़िल्टर एक ही शब्द देखें */
  G.short = v => { const f = Object.keys(FULL).find(k => FULL[k] === v); return f && (d.ex || EX0).some(x => x[0] === f) ? f : v; };

  /* ---------- पढ़ना ---------- */
  /** दो फ़ोन ने एक ही पल एक ही नंबर जोड़ा तो दो पंक्तियाँ: बाद वाली चलती है (लीड्स ऐप भी वही पढ़ता है), पहली के नोट और भरे खाने उसमें जुड़कर दिखें */
  const twin = (a, b) => { const o = { ...b }; for (const k in a) if (k !== '_r' && !o[k] && a[k] && !(k in b && /^FollowUp/.test(k))) o[k] = a[k]; let at = ''; o.AppNote = [...new Set((a.AppNote + '\n' + b.AppNote).split('\n').filter(Boolean))].map((x, i) => [at = noteAt(x) || at, i, x]).sort((x, y) => x[0] && y[0] && x[0] !== y[0] ? x[0] < y[0] ? -1 : 1 : x[1] - y[1]).map(x => x[2]).join('\n'); return o; };
  const noteAt = x => { const m = /^\[([^\]]*)\]/.exec(x); return m ? pts(m[1]) : ''; };
  const rows = (r, h) => { const H = (r[0] || []).map(x => String(x).trim()), m = {}; r.slice(1).forEach((x, i) => { const o = { _r: i + 2 }; H.forEach((k, j) => { if (k && !(k in o)) o[k] = x[j] == null ? '' : String(x[j]).trim(); }); if (o.Key) m[o.Key] = m[o.Key] ? twin(m[o.Key], o) : o; }); return { H, m }; };
  const get = async rs => ((await Y.http(API + encodeURIComponent(CFG.leadsId) + '/values:batchGet?majorDimension=ROWS&valueRenderOption=FORMATTED_VALUE&' + rs.map(r => 'ranges=' + encodeURIComponent(r)).join('&'))).valueRanges || []).map(v => v.values || []);
  const phoneLike = s => /^[+\d\s()-]{8,}$/.test(s);
  function parse(wa1, wa2, act) {
    const g = new Map(), out = [], { m } = rows(act);
    for (let i = 1; i < Math.max(wa1.length, wa2.length); i++) { const c = j => String((wa1[i] || [])[j] == null ? '' : wa1[i][j]).trim(), e = j => String((wa2[i] || [])[j] == null ? '' : wa2[i][j]).trim(), k = key(c(2)) || (phoneLike(c(1)) ? key(c(1)) : ''); if (!k) continue; if (!g.has(k)) g.set(k, []); g.get(k).push({ t: pts(c(0)), A: c(0), B: c(1), D: c(3), E: c(4), H: e(0), I: e(1), J: e(2), K: e(3), L: e(4) }); }
    const make = (k, a, bk, first, st0, ask, last) => { const ed = String(a.Edited || '').split(','), v = f => ed.includes(f) ? a[f] || '' : bk[f] || a[f] || '', num = n10(ed.includes('Number') ? key(a.Number) : bk.Number || key(a.Number) || key(k)); let nm0 = v('Naam'); if (phoneLike(nm0)) nm0 = ''; if (!num && !nm0) return;
      out.push({ k, num, name: nm0, exam: v('Pariksha'), zila: /abhi|\.\.|chunaav/i.test(v('Zila')) ? '' : v('Zila'), src: v('Source'), at: first || pts(a.PehliTareekh) || pts(a.UpdatedAt), st: a.AppStatus || st0 || 'Naya', fu: a.FollowUpDate ? pts(a.FollowUpDate).slice(0, 10) : '', nt: String(a.AppNote || '').split('\n').filter(Boolean).slice(-12), ask: ask || '', last: last || '', called: pts(a.LastCalled), up: a.UpdatedAt || '', fc: a.FirstContact ? 1 : 0, new: a._r ? 0 : 1, bk: a._r ? undefined : bk }); };
    for (const [k, l] of g) { l.sort((a, b) => a.t < b.t ? 1 : -1); const p = f => (l.find(x => x[f]) || {})[f] || '', f = l.map(x => x.t).filter(Boolean).sort()[0] || ''; make(k, m[k] || {}, { Naam: p('K') || (l.map(x => x.B).find(b => b && !phoneLike(b)) || ''), Number: k, Pariksha: exam([p('E'), p('L'), p('I')].join(' ')), Zila: p('J'), Source: p('D') + (/instagram/i.test(p('E')) ? ' (Instagram ad)' : ''), PehliTareekh: f ? dmy(f) + ' ' + f.slice(11) + ':00' : p('A') }, f, p('H'), p('L') || p('I'), l[0].t); delete m[k]; }
    for (const k in m) make(k, m[k], {}, '', '', ''); return out;
  }
  async function pull() {
    let r; const base = [`'${TB}'!A1:Z`, "'App_Config'!A1:E"];
    try { r = await get(base.concat(["'Untitled'!A1:E", "'Untitled'!H1:L"])); } catch (e) { if (e.code !== 'HTTP400') throw e; try { r = await get(base); } catch (x) { if (x.code !== 'HTTP400') throw x; r = await get([base[0]]); } }
    const [act, cf, w1, w2] = r, C = t => (cf || []).slice(1).filter(x => String(x[0] || '').trim().toLowerCase() === t && x[1]); if (act.length && !act[0].map(x => String(x).trim()).includes('Key')) throw Object.assign(new Error(), { code: 'LDHEAD' });
    const s = C('status').map(x => { const o = ST0.find(y => y[0] === x[1]), n = String(x[4] == null ? '' : x[4]).trim(); return [x[1], String(x[2] || (o ? o[1] : x[1])).replace(/[\u{1F000}-\u{1FFFF}\u2600-\u27BF\uFE0F]/gu, '').trim(), /^-?\d$/.test(n) ? +n : o ? o[2] : 1]; }), e = C('exam').map(x => [x[1], x[2] || '']);
    if (S.coach) return;   // खिंचते-खिंचते कोच रूप चालू हुआ: प्रति फ़ोन में न लौटे
    d = { l: parse(w1 || [], w2 || [], act), st: s.length ? s : null, ex: e.length ? e : null, at: Date.now() }; N.put('ld', d);
  }

  /* ---------- लिखना ---------- */
  const colA = i => i > 25 ? colA(Math.floor(i / 26) - 1) + String.fromCharCode(65 + i % 26) : String.fromCharCode(65 + i);
  /** एक नोट = एक पंक्ति; वही पंक्ति पहले से हो तो दोबारा नहीं */
  const addN = (o, n) => { const l = String(o || '').split('\n').filter(Boolean); return l.includes(n) ? l.join('\n') : l.concat(n).join('\n'); };
  /** मिनट नहीं, सेकंड तक का समय, ताकि दो फ़ोन में से बाद वाला पता चले */
  const sec = x => { const m = /:\d{2}:(\d{2})\s*$/.exec(String(x || '')), t = pts(x); return t ? t + ':' + (m ? m[1] : '00') : ''; }, same = (k, v) => k === 'FollowUpDate' ? pts(v).slice(0, 10) : String(v || '');
  /** यह बदलाव शीट की पंक्ति a में अब क्या-क्या लिखेगा। ops दें तो भेजे जा चुके बदलाव के वे खाने छूटते हैं जिन्हें इसी फ़ोन का बाद वाला बदलाव लिखता है */
  const roll = (a, op, ops) => {
    const f = { ...op.set }, up = sec(a.UpdatedAt), newer = up > sec(op.at), here = !op.sent || a._r, ed = new Set(op.ed || []), skip = k => { delete f[k]; ed.delete(k); if (k === 'FollowUpDate') delete f.FollowUpTime; };
    if (op.sent && ops) for (const o of ops.slice(ops.indexOf(op) + 1)) if (o.k === op.k) for (const k in o.set) skip(k);
    if (here) for (const k in op.old || {}) { if (!(k in f)) continue; const cur = same(k, a[k]), n = same(k, f[k]), o = same(k, op.old[k]); if (cur === n || !cur && k !== 'FollowUpDate') continue;
      if (op.sent ? cur !== o || newer && up > ALFASync.ist(op.sent + 3e4).slice(0, 19) : cur !== o && newer) { skip(k); if (k === 'AppStatus' && op.set.FollowUpDate === '') skip('FollowUpDate'); } }
    for (const k of ['LastCalled', 'LastWA']) if (f[k] && sec(a[k]) > sec(f[k])) delete f[k]; if (a.FirstContact) delete f.FirstContact;
    if (op.bank) for (const k in op.bank) if (!a[k] && !(k in f)) f[k] = op.bank[k]; if (op.idle) for (const k in op.idle) { const x = op.idle[k]; if ((a[k] || x[1]) === x[1]) f[k] = x[0]; } if (op.nt) f.AppNote = addN(a.AppNote, op.nt); if (ed.size) f.Edited = [...new Set(String(a.Edited || '').split(',').filter(Boolean).concat(...ed))].join(','); return f; };
  /** लौटाता है: शीट में कुछ लिखा या नहीं */
  async function flush() {
    q = q.filter(o => !o.sent || Date.now() - o.sent < 864e5); if (!q.length) return false; const ops = q.slice(), [v] = await get([`'${TB}'!A1:Z`]), { H, m } = rows(v), need = ['Key', 'AppStatus', 'FollowUpDate', 'AppNote', 'Naam', 'Number']; if (need.some(x => !H.includes(x))) throw Object.assign(new Error(), { code: 'LDHEAD' });
    const data = [], neu = new Map(), ch = new Map(), done = new Set(), wrote = [], seen = [];
    /* भेजे 2 मिनट हो गए और पंक्ति पर अब भी हमारी ही मुहर है (या पंक्ति हटा दी गई): किसी फ़ोन ने नहीं दबाया, फ़र्क़ है तो हाथ का सुधार है, उसे न पलटें */
    for (const op of ops) { let a = m[op.k]; if (op.sent && Date.now() - op.sent >= 12e4 && (!a || op.mk && a.UpdatedAt === op.mk && a.UpdatedBy === APPN)) { done.add(op.id); continue; } if (!a) { a = neu.get(op.k); if (!a) neu.set(op.k, a = { Key: op.k }); } const f = roll(a, op, ops), x = Object.keys(f).filter(k => H.includes(k) && same(k, a[k]) !== same(k, f[k]));
      if (!x.length && a._r) { if (!op.sent) wrote.push(op); else if (Date.now() - op.sent >= 2e4) done.add(op.id); else seen.push(op); continue; }
      for (const k of x) { a[k] = f[k]; if (a._r) { if (!ch.has(op.k)) ch.set(op.k, new Set()); ch.get(op.k).add(k); } } if (!(sec(a.UpdatedAt) > sec(op.at))) { a.UpdatedAt = op.at; a.UpdatedBy = APPN; } wrote.push(op); }
    for (const [k, c] of ch) for (const f of [...c, 'UpdatedAt', 'UpdatedBy']) { const i = H.indexOf(f); if (i >= 0) data.push({ range: `'${TB}'!${colA(i)}${m[k]._r}`, values: [[String(m[k][f] || '')]] }); }
    const J1 = b => ({ method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(b) }), U = API + encodeURIComponent(CFG.leadsId);
    if (data.length) await Y.http(U + '/values:batchUpdate', J1({ valueInputOption: 'RAW', data }));
    if (neu.size) await Y.http(U + '/values/' + encodeURIComponent(`'${TB}'!A1:${colA(H.length - 1)}1`) + ':append?valueInputOption=RAW&insertDataOption=INSERT_ROWS', { once: 1, ...J1({ majorDimension: 'ROWS', values: [...neu.values()].map(a => H.map(h => a[h] == null ? '' : String(a[h]))) }) });
    const mk = o => { o.mk = (m[o.k] || neu.get(o.k)).UpdatedAt; }; for (const o of wrote) { o.sent = Date.now(); mk(o); } seen.forEach(mk); q = q.filter(o => !done.has(o.id)); keep(); if (!wrote.length) return false; d.at = 0; setTimeout(syncSoon, 25e3); return true;
  }
  /** पहले भेजना, फिर पढ़ना। force: पन्ना खोलते ही ताज़ा */
  G.sync = force => busy || (busy = (async () => { if (!G.on() || !Y.st.email) return false; const was = J([d.l, G.err]); try { const sent = await flush(); if (sent || Date.now() - d.at > (force ? 2e4 : 3e5)) await pull(); G.err = ''; } catch (e) { if (['OFFLINE', 'NEED_CONSENT', 'AUTH', 'HTTP401'].includes(e.code)) throw e; G.err = e.code === 'LDHEAD' ? L('लीड्स शीट के शीर्षक बदले हुए हैं', 'The leads sheet headings were changed') : e.code === 'HTTP403' || e.code === 'HTTP404' ? L('लीड्स की शीट खोलने की अनुमति नहीं मिली', 'No access to the leads sheet') : L('लीड्स की शीट अभी नहीं खुली', 'The leads sheet did not open just now'); } return was !== J([d.l, G.err]); })().finally(() => { busy = null; }));

  /* ---------- पर्दे की सूची ---------- */
  const push = op => { op = { id: uid('q'), at: stamp(), ...op }; for (const k in op.set || {}) op.set[k] = wash(op.set[k]); if (op.nt) op.nt = wash(op.nt).replace(/\s*\n\s*/g, LNL); q.push(op); keep(); };
  const show = l => { const o = { id: 'ws:' + l.k, ws: l.k, name: l.name || l.num || L('नया नंबर', 'New number'), nn: l.name ? 0 : 1, num: l.num, want: G.exT(l.exam), zila: l.zila, src: l.src, st: l.st, step: step(l.st), fu: l.fu, day: l.at.slice(0, 10), at: l.at.slice(11, 16) || '00:00', nt: l.nt, note: (l.nt.filter(x => !/^\[[^\]]*\] (स्टेटस:|✏️|💬|📞)/.test(x)).pop() || '').replace(/^\[[^\]]*\] /, ''), ask: l.ask, called: l.called, fc: l.fc };
    /* आज का काम: जिस दिन फ़ोन करना तय हुआ; या पिछले 3 दिन में आई नई पूछताछ, जिससे अभी बात नहीं हुई (पुराने नंबर ने दोबारा पूछा तो भी) */
    o.next = o.fu || (o.st === 'Naya' && !o.called && (l.last || l.at).slice(0, 10) >= FEE.addD(T, -3) ? (l.last || l.at).slice(0, 10) : ''); return o; };
  function live() {
    const m = new Map(d.l.map(l => [l.k, l]));
    for (const op of q) { let l = m.get(op.k); l = l ? { ...l, nt: l.nt.slice() } : { k: op.k, num: n10(key(op.k)), name: '', exam: '', zila: '', src: '', at: '', st: 'Naya', fu: '', nt: [], ask: '', called: '', fc: 0 }; m.set(op.k, l); const s = roll({ AppStatus: l.st, FollowUpDate: l.fu && dmy(l.fu), AppNote: l.nt.join('\n'), Naam: l.name, Number: l.num, Pariksha: l.exam, Zila: l.zila, Source: l.src, PehliTareekh: l.at, FirstContact: l.fc ? 'x' : '', UpdatedAt: l.up, _r: 1 }, op, q); if (sec(op.at) > sec(l.up)) l.up = op.at;
      if ('AppStatus' in s) l.st = s.AppStatus; if ('FollowUpDate' in s) l.fu = s.FollowUpDate ? pts(s.FollowUpDate).slice(0, 10) : ''; if (s.AppNote) l.nt = s.AppNote.split('\n').slice(-12); if (s.Naam) l.name = s.Naam; if ('Pariksha' in s) l.exam = s.Pariksha; if (s.Zila) l.zila = s.Zila; if (s.Source) l.src = s.Source; if (s.PehliTareekh) l.at = pts(s.PehliTareekh); if (s.LastCalled && pts(s.LastCalled) > (l.called || '')) l.called = pts(s.LastCalled); if (s.FirstContact) l.fc = 1; }
    return [...m.values()].map(show);
  }
  /** इस ऐप में लिखी या कॉल से बनी पूछताछ को शीट वाली सूची में मिलाना; नंबर वहाँ न हो तो जोड़ना। हर नंबर एक ही बार दिखे */
  G.mix = own => {
    if (!G.on() || !(d.at || d.l.length || q.length)) return own; const done = N.get('ld_own', {}), nums = new Set(Y.list.flatMap(s => [s.mobile, s.pmobile, s.wa]).filter(Boolean)), has = new Map(d.l.map(l => [l.k, l])), rest = []; let ch = 0;
    for (const o of own) { const k = key(o.num); if (!k) { rest.push(o); continue; } if (done[o.id]) { if (!has.has(k) && !q.some(x => x.k === k)) rest.push(o); continue; }
      const st = o.st || (ST0.find(x => x[2] === o.step) || ['Cold'])[0], line = o.note ? `[${dmy(o.day)} ${o.at}] ${o.note}` : '', old = o.day < FEE.addD(T, -OWN0) || o.step >= 5;
      if (has.has(k)) { const l = has.get(k); if (!old && (line && !l.nt.includes(line) || o.step && l.st === 'Naya')) push({ k, set: {}, bank: { ...(l.bk ? { ...l.bk, Origin: 'WhatsApp AI' } : {}), ...(o.next > T && !l.fu ? { FollowUpDate: dmy(o.next), FollowUpTime: '10:00' } : {}) }, ...(o.step ? { idle: { AppStatus: [st, 'Naya'] } } : {}), nt: line }); }
      else if (old || nums.has(o.num)) { rest.push(o); continue; }
      else push({ k, set: {}, bank: { AppStatus: st, Naam: ['नया नंबर', 'New number'].includes(o.name) || o.name === o.num ? '' : o.name, Number: k, Pariksha: G.short(o.want), Source: o.src === 'call' ? 'फ़ोन कॉल' : 'अकादमी', PehliTareekh: `${dmy(o.day)} ${o.at}:00`, Origin: APPN, FollowUpDate: o.next ? dmy(o.next) : '', FollowUpTime: o.next ? '10:00' : '' }, ed: ['Naam', 'Number', 'Pariksha', 'Source'], nt: line });
      done[o.id] = k; ch = 1; }
    if (ch) N.put('ld_own', done);
    const l = live(); for (const x of l) if (x.step < 5 && nums.has(x.num)) { x.step = 5; x.st = 'Joined'; } return l.concat(rest);
  };
  /** c = { st, next, name, want, note, call, wa } में से जो बदला */
  G.set = (l, c) => {
    const was = l.ws && (d.l.find(x => x.k === l.ws) || {}), set = {}, ed = [], t = stamp(); let nt = '';
    if (!l.ws) { if (c.st) { l.st = c.st; l.step = step(c.st); } if ('next' in c) l.next = c.next || l.next; if (c.name) l.name = c.name; if ('want' in c) l.want = c.want; if (c.note) l.note = [l.note, c.note].filter(Boolean).join('; '); return; }
    if (c.st && c.st !== l.st) { set.AppStatus = c.st; nt = 'स्टेटस: ' + (stX(c.st) || [0, c.st])[1]; if (step(c.st) >= 5) set.FollowUpDate = set.FollowUpTime = ''; }
    if ('next' in c && c.next !== l.fu) { set.FollowUpDate = c.next ? dmy(c.next) : ''; set.FollowUpTime = c.next ? '10:00' : ''; }
    if (c.name && c.name !== l.name) { set.Naam = c.name; ed.push('Naam'); } if ('want' in c && c.want !== l.want) { set.Pariksha = G.short(c.want); ed.push('Pariksha'); }
    if (c.call) { set.LastCalled = t; if (!l.fc) set.FirstContact = t; } if (c.wa) { set.LastWA = t; if (!l.fc) set.FirstContact = t; }
    if (!Object.keys(set).length && !c.note) return; const seen = { AppStatus: l.st, FollowUpDate: l.fu ? dmy(l.fu) : '', Naam: l.nn ? '' : l.name, Pariksha: G.short(l.want) }, old = {}; for (const k in seen) if (k in set) old[k] = seen[k]; const op = { k: l.ws, set, old, at: t, ...(ed.length ? { ed } : {}), ...(was.bk ? { bank: { ...was.bk, Origin: 'WhatsApp AI' } } : {}) };
    if (nt) push({ ...op, nt: `[${t.slice(0, 16)}] ${nt}` }); else if (Object.keys(set).length) push(op); if (c.note) push({ k: l.ws, set: {}, at: t, nt: `[${t.slice(0, 16)}] ${c.note}`, ...(op.bank ? { bank: op.bank } : {}) }); G.redo(); syncSoon();
  };
  /** ऐप की अपनी पूछताछ शीट में जाने के बाद भी उसी पहचान से मिले */
  G.own = id => N.get('ld_own', {})[id];
  /** कोच मोड: पूछताछ के नाम-नंबर इस फ़ोन की प्रति से हटें। जो बदलाव शीट में नहीं गए, वे कतार में रहते हैं (गिनती लौटाता है) */
  G.wipe = () => { d = { l: [], st: d.st, ex: d.ex, at: 0 }; N.put('ld', null); D.leads = D.leads.filter(l => !l.ws); return G.n; };
  G.redo = () => { const own = D.leads.filter(x => !x.ws); D.leads = G.mix(own); };
  /** दाख़िला हुआ: उसी नंबर की खुली पूछताछ "जुड़ गया" */
  G.join = (...nums) => { for (const l of D.leads.filter(x => x.num && nums.includes(x.num))) if (l.ws ? (live().find(x => x.ws === l.ws) || {}).step < 5 : l.step < 5) G.set({ ...l, st: '' }, { st: 'Joined' }), l.ws || (l.step = 5); };
  return G;
})();

/* ---------- पन्ने ---------- */
Object.assign(S, { lf: S.lf || { w: 'today', e: '', s: 'due' } }); const ldOn = () => LD.on(), isDue = l => l.step < 5 && !!l.num && !!l.next && l.next <= T, ldBy = id => D.leads.find(x => x.id === id) || D.leads.find(x => x.ws && x.ws === LD.own(id));
const LW = () => [['today', L('आज फ़ोन करना है', 'Call today'), isDue], ['open', L('सब खुली', 'All open'), l => l.step < 5], ['new', L('नई, बात नहीं हुई', 'New, not contacted'), l => l.step === 0], ['hot', L('आने वाले', 'Likely to join'), l => l.step >= 2 && l.step < 5], ['done', L('जुड़ गए', 'Joined'), l => l.step === 5], ['shut', L('बंद', 'Closed'), l => l.step > 5], ['all', L('सब', 'All'), () => 1]];
const LSRT = () => [['due', L('फ़ोन की तारीख़', 'Call date'), (a, b) => (a.next || '9') < (b.next || '9') ? -1 : 1], ['new', L('नई पहले', 'Newest first'), (a, b) => a.day + a.at < b.day + b.at ? 1 : -1], ['st', L('स्थिति', 'Stage'), (a, b) => (b.step > 5 ? -1 : b.step) - (a.step > 5 ? -1 : a.step)], ['name', L('नाम', 'Name'), (a, b) => a.name.localeCompare(b.name, 'hi')]];
const ldList = () => { const f = S.lf, w = LW().find(x => x[0] === f.w), s = LSRT().find(x => x[0] === f.s), q = (f.q || '').trim().toLowerCase(), n = dig(q); return D.leads.filter(l => q ? (l.name + ' ' + l.want + ' ' + (l.zila || '')).toLowerCase().includes(q) || n.length > 2 && String(l.num).includes(n) : w[2](l) && (!f.e || (l.want || '') === f.e)).sort(s[2]); };
const ldWhen = l => l.step === 5 ? `<b class="gn">${L('जुड़ गए', 'Joined')}</b>` : l.step > 5 ? '' : isDue(l) ? `<b class="r">${l.fu && l.fu < T ? dt(l.fu) + L(' से बाकी फ़ोन', ' call pending') : L('आज फ़ोन करें', 'Call today')}</b>` : l.next ? `<b class="ac">${dt(l.next)}${L(' को फ़ोन', ' call')}</b>` : '';
const ldSrc = l => l.ws ? esc(l.src || 'WhatsApp') : l.src === 'call' ? L('कॉल से', 'From a call') : L('हाथ से', 'By hand'), ldSt = l => l.ws || l.st ? LD.stT(l.st) : LD.stT((LD.sts().find(x => x[2] === l.step) || ['Cold'])[0]);
function ldRows() { const l = ldList(), n = S.lf.n || 60; return h24(l.length + L(' पूछताछ', ' enquiries'), LD.err ? `<span class="r">${esc(LD.err)}</span>` : LD.on() && LD.at ? L('लीड्स ऐप से जुड़ा, ', 'Linked to Leads, ') + agoT(LD.at) : '') + (l.slice(0, n).map(x => `<div class="row ldr"><button style="display:contents" ${act1('leadEd', x.id)}><span class="tx"><span class="ld1"><b class="nm">${esc(x.name)}</b><i>${ldWhen(x)}</i></span><span class="ld2">${[esc(ldSt(x)), x.want ? esc(X(x.want)) : '', x.zila ? esc(x.zila) : '', x.note ? esc(x.note.split(LNL).join(' ').replace(/\n+/g, ' ')) : ldSrc(x) + ', ' + dt(x.day)].filter(Boolean).join(', ')}</span></span></button>${x.num && x.step < 5 ? `<button class="chip go ldc" aria-label="${esc(x.name)}, ${L('कॉल', 'call')}" ${act1('leadCall', x.id)}>${ic('call', 18)}</button>` : ''}</div>`).join('') || none(S.lf.q ? L('इस नाम या नंबर की पूछताछ नहीं मिली।', 'No enquiry matches that name or number.') : S.lf.w === 'today' ? L('आज किसी को फ़ोन नहीं करना है।', 'No calls due today.') : L('यहाँ कोई पूछताछ नहीं है।', 'No enquiries here.'))) + (l.length > n ? `<div class="pad">${btn('leadMore', '', L('और दिखाएँ', 'Show more') + ' (' + (l.length - n) + ')', '', 'style="width:100%"')}</div>` : ''); }
SH.leads = () => { const f = S.lf, w = LW().find(x => x[0] === f.w), s = LSRT().find(x => x[0] === f.s); return page(`<h2>${L('पूछताछ (लीड)', 'Enquiries (leads)')}</h2><button class="hb" ${act1('leadNew')}>+ ${L('नई', 'New')}</button>`, `<div class="pad g3" style="background:var(--sf2);grid-template-columns:1.35fr 1fr 1.1fr">${dd(w[1], '', 'leadW', '', f.w === 'today' ? '' : 'set')}${dd(f.e ? esc(X(f.e)) : L('सब परीक्षा', 'All exams'), '', 'leadX', '', f.e ? 'set' : '')}${dd(s[1], '', 'leadS')}</div><div class="pad" style="padding-top:5px;background:var(--sf2)"><input class="fi" id="lq" type="search" placeholder="${L('नाम, नंबर या ज़िला खोजें', 'Search name, number or district')}" aria-label="${L('खोजें', 'Search')}" value="${esc(f.q || '')}"></div><div id="ldl">${ldRows()}</div>`); };
document.querySelector('#ph').addEventListener('input', e => { if (e.target.id !== 'lq') return; S.lf.q = e.target.value; S.lf.n = 0; $('#ldl').innerHTML = ldRows(); });
SH.leadEd = o => { const l = ldBy(o.k); if (!l) return page('<h2></h2>', none(L('यह पूछताछ सूची में नहीं है।', 'This enquiry is not on the list.'))); const f = S.f, open = l.step < 5;
  return page(`<h2>${esc(l.name)}</h2>`, `<div class="pad g2" style="background:var(--sf2)">${dd(esc(ldSt(l)), L('स्थिति', 'Stage'), 'leadSt', l.id, open ? '' : 'set')}${dd(l.next && open ? (isDue(l) ? L('आज', 'Today') : dt(l.next)) : L('तय नहीं', 'Not set'), L('फ़ोन', 'Call'), 'leadF', l.id, l.next ? '' : 'none')}</div>${l.num ? kv(L('मोबाइल', 'Mobile'), esc(l.num)) : ''}${l.zila ? kv(L('ज़िला', 'District'), esc(l.zila)) : ''}${kv(L('कहाँ से', 'Source'), ldSrc(l) + ', ' + dt(l.day, 1))}${l.ask ? kv(L('क्या पूछा', 'Asked about'), esc(l.ask.slice(0, 160))) : ''}${l.called ? kv(L('पिछला फ़ोन', 'Last call'), dt(l.called.slice(0, 10)) + ', ' + tm(l.called.slice(11, 16))) : ''}${h24(L('बदलें', 'Edit'))}<div class="pad g2">${fld('lname', L('नाम', 'Name'), 'text', { w: 1 })}${fld('lwant', L('किस परीक्षा के लिए', 'For which exam'), TG, { w: 1 })}${fld('lnote', L('नया नोट', 'New note'), 'area', { w: 1 })}${btn('leadSv', l.id, L('सहेजें', 'Save'), '', 'style="grid-column:1/-1"')}</div>${l.ws ? l.nt.length ? h24(L('पहले की बातें', 'History')) + l.nt.slice().reverse().map(x => { const m = /^\[([^\]]*)\] ?(.*)$/.exec(x); return `<div class="row"><span class="tx"><span class="nm wrap" style="font-weight:500">${esc((m ? m[2] : x).split(LNL).join('\n'))}</span>${m ? `<span class="sub">${esc(m[1])}</span>` : ''}</span></div>`; }).join('') : '' : l.note ? h24(L('नोट', 'Note')) + `<p class="pad wrap">${esc(l.note)}</p>` : ''}`,
    open ? `<div class="g3">${btn('leadCall', l.id, ic('call', 18) + L('कॉल', 'Call'), 'go', l.num ? '' : 'disabled')}${btn('leadWa', l.id, ic('wa', 18) + 'WhatsApp', 'wa', l.num ? '' : 'disabled')}${btn('leadAdm', l.id, L('दाख़िला', 'Admit'), 'pri')}</div>` : ''); };
SH.leadD = o => wrap(L('किस दिन फ़ोन करना है', 'Call on which day'), `<div class="pad"><input class="fi" type="date" id="ldd" min="${T}" value="${FEE.addD(T, 1)}"></div>`, btn('leadDOk', o.k, L('तय करें', 'Set'), 'pri big'));
Object.assign(A, {
  leads: v => { S.lf = { w: v || (D.leads.some(isDue) ? 'today' : 'open'), e: '', s: v === 'open' ? 'new' : 'due' }; open('leads'); if (LD.on()) LD.sync(1).then(c => { if (c) { fold(); calm(); } }, () => { }); },
  leadW: () => menu(LW().map(([k, t, f]) => [k, t, String(D.leads.filter(f).length), k === S.lf.w ? 'on' : '']), v => { S.lf.w = v; S.lf.n = 0; S.lf.q = ''; }, { w: 60 }), leadS: () => menu(LSRT().map(([k, t]) => [k, t, '', k === S.lf.s ? 'on' : '']), v => { S.lf.s = v; }, { w: 48 }),
  leadX: () => { const m = {}, w = LW().find(x => x[0] === S.lf.w)[2]; D.leads.filter(w).forEach(l => { m[l.want || ''] = (m[l.want || ''] || 0) + 1; }); menu([['', L('सब परीक्षा', 'All exams'), '', S.lf.e ? '' : 'on']].concat(Object.keys(m).filter(Boolean).sort((a, b) => m[b] - m[a]).map(k => [k, esc(X(k)), String(m[k]), k === S.lf.e ? 'on' : ''])), v => { S.lf.e = v; S.lf.n = 0; }, { w: 56 }); },
  leadMore: () => { S.lf.n = (S.lf.n || 60) + 60; draw(); },
  leadEd: k => { const l = ldBy(k); if (!l) return; S.f = { lname: l.nn ? '' : l.name, lwant: l.want, lnote: '' }; open('leadEd', { k }); }, leadSv: k => { const l = ldBy(k), f = S.f; if (!l) return; LD.set(l, { name: (f.lname || '').trim(), want: f.lwant || '', note: (f.lnote || '').trim() }); f.lnote = ''; draw(); say(L('सहेजा', 'Saved')); },
  leadSt: k => { const l = ldBy(k); menu(LD.sts().map(([s]) => [s, esc(LD.stT(s)), '', ldSt(l) === LD.stT(s) ? 'on' : LD.step(s) > 5 ? 'bad' : '']), v => { LD.set(ldBy(k), { st: v }); say(L('स्थिति: ', 'Stage: ') + LD.stT(v)); }, { w: 58 }); },
  leadF: k => menu([[T, L('आज', 'Today')], [FEE.addD(T, 1), L('कल', 'Tomorrow')], [FEE.addD(T, 2), L('परसों', 'Day after')], [FEE.addD(T, 7), L('एक हफ़्ते बाद', 'In a week')]].map(([d, t]) => [d, t, dt(d)]).concat([['x', L('और दिन चुनें', 'Pick another day')], ['', L('फ़ोन नहीं करना', 'No call needed')]]), v => { if (v === 'x') return open('leadD', { k }); LD.set(ldBy(k), { next: v }); }, { w: 58 }),
  leadDOk: k => { const v = $('#ldd').value; if (!v || v < T) return say(L('आज या आगे की तारीख़ चुनिए', 'Choose today or a later date')); S.stack.pop(); LD.set(ldBy(k), { next: v }); draw(1); },
  leadCall: k => { const l = ldBy(k); if (!l || !l.num) return; LD.set(l, { call: 1 }); draw(); N.run('call', String(l.num)); }, leadWa: k => { const l = ldBy(k); if (!l || !l.num) return; if (String(l.num).length === 10 && A.waOpen(l.num, '') !== false) LD.set(l, { wa: 1 }); draw(); },
  leadAdm: k => { const l = ldBy(k); if (!l) return; S.bad = 0; S.f = { date: T, name: l.nn || ['नया नंबर', 'New number'].includes(l.name) ? '' : l.name, mobile: l.num, target: TG.includes(l.want) ? l.want : '', dist: Object.values(DIST).includes(distN(l.zila)) ? distN(l.zila) : '', lead: k, lead_key: k }; open('adm'); },
});
