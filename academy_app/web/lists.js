/* ड्रॉप-डाउन की सूचियाँ शीट के "सूचियाँ" टैब में, और पते से गाँव/प्रखंड। live.js से पहले लोड होता है।
 * टैब में हर सूची का अपना खाना (कॉलम) है: ऊपर नाम, नीचे मान। शीट में जोड़ा या मिटाया नाम अगले मिलान पर ऐप में भी जुड़ता या हटता है;
 * जो नाम किसी छात्र या ख़र्च में लिखा है, वह मिटाने पर भी लौट आता है। ऐप केवल नीचे जोड़ता है, लिखा हुआ कभी नहीं बदलता */
'use strict';
const LT = (() => {
  const TAB = 'सूचियाँ', BLK = ['बहादुरगंज', 'दिघलबैंक', 'किशनगंज', 'कोचाधामन', 'पोठिया', 'टेढ़ागाछ', 'ठाकुरगंज'], MUST = ['सैलरी', 'निजी निकासी'];
  const uq = l => [...new Set(l.map(v => String(v || '').trim()).filter(Boolean))], us = f => () => uq(D.S.map(f));
  const C = { target: ['परीक्षा', () => TG, us(s => s.target)], qual: ['योग्यता', () => OPT.qual, us(s => s.qual)], dist: ['ज़िला', () => Object.values(DIST), us(s => inB(s) ? distN(s.dist) : '')], blk: ['प्रखंड', () => BLK, us(s => inB(s) ? s.blk : '')], panchayat: ['पंचायत', () => [], us(s => inB(s) ? s.panchayat : '')], vil: ['गाँव', () => [], us(s => s.vil)], head: ['ख़र्च की मद', () => HEADS, () => uq(D.cash.filter(e => e.dir === 'out' && !e.del).map(e => e.head))] };
  let d = N.get('lists', null), nw = N.get('lists_n', {}); const G = { err: '' }, API = 'https://sheets.googleapis.com/v4/spreadsheets/', colA = i => i > 25 ? colA(Math.floor(i / 26) - 1) + String.fromCharCode(65 + i % 26) : String.fromCharCode(65 + i);
  /** मेन्यू के नाम: शीट का क्रम, फिर जो कहीं लिखे हैं */
  G.get = k => uq((d && d.l[k] || C[k][1]()).concat(k === 'head' ? MUST : [], nw[k] || [], C[k][2]()));
  G.add = (k, v) => { v = wash(String(v || '').trim()).slice(0, 40); if (!v) return ''; const o = G.get(k).find(x => vkey(x) === vkey(v)); if (o) return o; nw[k] = (nw[k] || []).concat(v); N.put('lists_n', nw); syncSoon(); return v; };
  /** शीट में किस सूची में क्या जोड़ना है; मिलती वर्तनी वाला पहले से हो तो नहीं */
  const want = k => { const h = new Set((d.l[k] || []).map(vkey)); return uq((nw[k] || []).concat(C[k][2]())).map(wash).filter(v => { const x = vkey(v); if (!x || h.has(x)) return false; h.add(x); return true; }); };
  const U = p => API + encodeURIComponent(CFG.sheetId) + p, J1 = b => ({ method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(b) });
  async function read() {
    let v; const rd = async () => ((await Y.http(U('/values:batchGet?majorDimension=ROWS&valueRenderOption=FORMATTED_VALUE&ranges=' + encodeURIComponent(`'${TAB}'!A1:Z`)))).valueRanges || [{}])[0].values || [];
    try { v = await rd(); } catch (e) { if (e.code !== 'HTTP400') throw e; try { await Y.http(U(':batchUpdate'), J1({ requests: [{ addSheet: { properties: { title: TAB, gridProperties: { rowCount: 2000, columnCount: 26, frozenRowCount: 1 } } } }] })); } catch (x) { if (x.code !== 'HTTP400') throw x; } v = await rd(); }
    const H = (v[0] || []).map(x => String(x).trim()), l = {}, at = {}, len = {}; for (const k in C) { const i = H.indexOf(C[k][0]); if (i < 0) continue; const c = v.slice(1).map(r => String(r[i] == null ? '' : r[i]).trim()); at[k] = i; let n = c.length; while (n && !c[n - 1]) n--; len[k] = n; l[k] = uq(c); }
    return { l, at, len, w: H.length };
  }
  G.sync = async () => {
    if (!Y.st.email || S.coach) return false; const stale = !d || Date.now() - d.t > 3e5; if (!stale && !Object.keys(C).some(k => want(k).length)) return false; const was = d && J(d.l), r = await read(), data = []; d = { l: r.l, t: Date.now() };
    for (const k in C) { const neu = !(k in r.at); if (neu) { r.at[k] = r.w++; r.len[k] = 0; d.l[k] = []; data.push({ range: `'${TAB}'!${colA(r.at[k])}1`, values: [[C[k][0]]] }); d.l[k] = uq(C[k][1]()); } const a = want(k), put = neu ? d.l[k].concat(a) : a; if (put.length) { const c = colA(r.at[k]); data.push({ range: `'${TAB}'!${c}${r.len[k] + 2}:${c}${r.len[k] + 1 + put.length}`, values: put.map(x => [x]) }); } d.l[k] = uq(d.l[k].concat(a)); }
    if (data.length) await Y.http(U('/values:batchUpdate'), J1({ valueInputOption: 'RAW', data })); nw = {}; N.put('lists_n', nw); N.put('lists', d); return was !== J(d.l);
  };
  return G;
})();
const heads = () => LT.get('head');

/* ---------- पते से गाँव और प्रखंड: अंदाज़ा, इसलिए vg = 1; हाथ से लिखते ही वही पक्का ---------- */
const PLACE = (() => {
  const BK = [[/\bbahadur ?ganj\b/i, 'बहादुरगंज'], [/\bdig?h?al ?bank\b/i, 'दिघलबैंक'], [/\bko.?h?a? ?dhama?n?\b/i, 'कोचाधामन'], [/\bpothiy?a\b/i, 'पोठिया'], [/\bte[dr]h?a ?ga?chh?i?\b/i, 'टेढ़ागाछ'], [/\bthakur ?ganj\b/i, 'ठाकुरगंज'], [/बहादुरगंज/, 'बहादुरगंज'], [/दिघलबैंक/, 'दिघलबैंक'], [/कोचाधामन/, 'कोचाधामन'], [/पोठिया/, 'पोठिया'], [/टेढ़ागाछ|टेढ़ागाछ/, 'टेढ़ागाछ'], [/ठाकुरगंज/, 'ठाकुरगंज']];
  const MARK = /\b(iti|school|college|mandir|masjid|hospital|road|near|station|bank|office)\b|स्कूल|कॉलेज|मंदिर|मस्जिद|अस्पताल|रोड/i, OUT = new RegExp('(^|[\\s-])(' + Object.keys(DIST).concat(Object.values(DIST), ['bihar', 'west bengal', 'w ?b', 'बिहार', 'uttar dinajpur', 'chhapra', 'india']).join('|') + ')\\d*(?=$|[\\s-])', 'gi');
  const parts = a => String(a || '').normalize('NFC').replace(/\b[sdwc] ?\/ ?o\b/gi, ' ').replace(/\b\d{6}\b/g, ' ').replace(/\s\.\s|\.\s*,/g, ',').split(/[,;\/\n।]+/).map(t => { let b = ''; for (const [re, n] of BK) if (re.test(t)) { b = n; t = t.replace(re, ','); break; } t = t.split(',')[0]; t = t.replace(/(^|\s)(panchayat|पंचायत).*$/i, ' ').replace(/(ward|वार्ड)\s*(no\.?|न\.?|नं\.?)?[\s.:-]*\d*/gi, ' ').replace(/^\s*(add(ress)?|vill(age)?|at|post|p\.?o\.?|ग्राम|गाँव|पोस्ट)\b[\s.:-]*/i, '').replace(OUT, '$1').replace(OUT, '$1').replace(/[.\-:()]+/g, ' ').replace(/\s+/g, ' ').trim(); return { t, b }; });
  const cap = t => t.replace(/[a-z]+/gi, w => w[0].toUpperCase() + w.slice(1).toLowerCase()), first = p => (p.find(x => x.t.length > 2 && !MARK.test(x.t)) || p.find(x => x.t.length > 2) || { t: '' }).t, cache = new Map(); let known = [];
  return {
    /** जो नाम कहीं अल्पविराम से अलग लिखे हैं; "मोजाबारी डेरामारी" जैसे जुड़े पते में पहला नाम इन्हीं से पहचानते हैं */
    learn(l) { const k = [...new Set(l.filter(a => String(a || '').includes(',')).map(a => cap(first(parts(a)))).filter(t => t && !t.includes(' ')))].sort(); if (k.join() !== known.join()) { known = k; cache.clear(); } },
    of(a) { a = String(a || ''); if (!a) return { vil: '', blk: '' }; if (!cache.has(a)) { const p = parts(a); let v = cap(first(p)); if (v.includes(' ') && !a.includes(',')) { const w = v.split(' ')[0]; if (known.includes(w)) v = w; } cache.set(a, { vil: v.slice(0, 30), blk: (p.find(x => x.b) || { b: '' }).b }); } return cache.get(a); },
  };
})();
