/* पूरा ब्योरा, केवल पढ़ने के लिए। लीड: "Alfa Leads" के Untitled, App_Actions, App_Calls और Chat_Log; छात्र: साझा शीट के फ़ीस, हाज़िरी और ऐप_डेटा।
   यहाँ से किसी शीट में कुछ नहीं लिखा जाता। सब कुछ फ़ोन के उसी एन्क्रिप्टेड भंडार में रहता है जिसमें छात्र-सूची; बैकअप में नहीं जाता (शीट में है ही)। */
import { T, key } from './lib.js';

const p2 = n => String(n).padStart(2, '0'), s1 = v => String(v == null ? '' : v).trim();
/** "17/12/2026 11:04:05" (भारत का समय) → ms */
export const ts = s => { const m = /^\s*(\d{1,2})[/.-](\d{1,2})[/.-](\d{4})(?:[ ,T]+(\d{1,2}):(\d{2})(?::(\d{2}))?)?/.exec(s1(s)); return m ? Date.UTC(+m[3], m[2] - 1, +m[1], +(m[4] || 0), +(m[5] || 0), +(m[6] || 0)) - 198e5 : Date.parse(s) || 0; };
/** लीड्स ऐप वाली ही पहचान: 91 + 10 अंक */
const lk = s => { let n = s1(s).replace(/\D/g, ''); if (n.length === 11 && n[0] === '0') n = n.slice(1); if (n.length === 10 && /^[6-9]/.test(n)) return '91' + n; return n.length >= 11 && n.length <= 15 ? n : ''; };
const phoneLike = s => /^[+\d\s()-]{8,}$/.test(s), nmK = s => 'N:' + s1(s).toLowerCase().replace(/\s+/g, ' ');
const num10 = k => /^91[6-9]\d{9}$/.test(k) ? k.slice(2) : k;
const none = s => !s || /^(\.\.|-|—)$/.test(s) || /^\(?(abhi|chunaav|चुनाव|zila) ?(nahi|baaki|बाकी)/i.test(s);

// ================= लीड =================
/** लीड्स ऐप के 0–99 वाले ही नियम */
const NEAR = /kishanganj|किशनगंज|purnia|purnea|पूर्णिया|araria|अररिया|katihar|कटिहार|kochadhaman|bahadurganj|thakurganj|pothia|terhagachh|dighalbank/i;
const SIG = [[/fee|fees|फ़ीस|फीस|shulk|शुल्क/i, 12], [/demo|डेमो/i, 12], [/join|admission|एडमिशन|दाख़िला|dakhila|jud(na|ne)|जुड़/i, 25], [/hostel|हॉस्टल|रहने/i, 8], [/pata|address|पता|location|jagah|जगह|kab aa|samay|समय|timing/i, 8], [/physical|maanak|मानक|fitness|daud|दौड़/i, 5]];
const STS = { 'Naya': 0, 'Call kiya': 30, 'Pragati mein': 40, 'Ichchhuk': 60, 'Join karna': 75, 'Demo tay': 70, 'Demo aaya': 80, 'Pakka': 90 };
export function score(l, d, now = Date.now()) {
  if (l.step < 0 || l.step >= 5) return null; const nw = l.st === 'Naya'; let sc = nw ? 20 : STS[l.st] == null ? 20 : STS[l.st];
  const tx = [d.q, d.int, d.inote, d.task].join(' '); for (const [re, w] of SIG) if (re.test(tx)) sc += nw ? w : Math.round(w / 2);
  sc += Math.min(12, 3 * String(d.q || '').split(',').map(s1).filter(x => x && !/^abhi|^more info|^\.\.$/i.test(x)).length);
  if (l.zila && NEAR.test(l.zila)) sc += 8; else if (l.zila && l.zila.length > 2 && !none(l.zila)) sc -= 5;
  if (/instagram/i.test((l.src || '') + d.int)) sc += 5; if (d.hot) sc += 15; if (d.rows > 1) sc += 6; if (l.name) sc += 3;
  if (l.first && now - l.first < 864e5) sc += 8; else if (l.first && nw && now - l.first > 5 * 864e5) sc -= 10;
  return Math.max(1, Math.min(99, Math.round(sc)));
}
export const heat = s => s == null ? null : s >= 70 ? ['due', T('गर्म', 'Hot')] : s >= 45 ? ['hi', T('गुनगुनी', 'Warm')] : ['', T('ठंडी', 'Cold')];
/** विज्ञापन दबाने पर WhatsApp यही वाक्य अपने-आप लिख देता है */
const ADT = /can i get more info on this/i;

export function makeLeads({ id, http, get, put, clean }) {
  const API = 'https://sheets.googleapis.com/v4/spreadsheets/' + encodeURIComponent(id);
  let M = get('lx', null) || { d: {}, calls: {}, at: 0 }, C = get('lchat', null) || { n: 0, id: '', from: 0, by: {} }, busy = null, last = 0, sum = null; const O = { err: '', cerr: '' };
  const batch = async rs => ((await http(API + '/values:batchGet?majorDimension=ROWS&valueRenderOption=FORMATTED_VALUE&' + rs.map(r => 'ranges=' + encodeURIComponent(r)).join('&'))).valueRanges || []).map(v => v.values || []);
  /** शीट के खाने शीर्षक से; Untitled लीड्स ऐप की तरह जगह से */
  function parse(wa, act, cl) {
    const g = new Map(), d = {}, H = (act[0] || []).map(s1), nn = {};
    wa.slice(1).forEach((r, i) => { const c = j => s1(r[j]); if (!r.some(s1)) return; const ph = lk(c(2)) || (phoneLike(c(1)) ? lk(c(1)) : ''), k = ph || 'ROW:' + (i + 2); if (!g.has(k)) g.set(k, []); g.get(k).push({ at: ts(c(0)), nm: c(1), src: c(3), int: c(4), ai: c(5), last: ts(c(6)), h: c(7), inote: c(8), zila: c(9), real: c(10), q: c(11), task: c(12) }); });
    for (const [k, l] of g) {
      l.sort((a, b) => b.at - a.at); const pick = f => (l.find(x => x[f]) || {})[f] || '', nm = l.map(x => x.nm).find(b => b && !phoneLike(b)) || '';
      d[k] = { int: pick('int'), ai: pick('ai'), inote: pick('inote'), q: pick('q'), task: pick('task'), src: pick('src'), zila: pick('zila'), nm, name: none(pick('real')) ? nm : pick('real'), first: Math.min(...l.map(x => x.at).filter(Boolean)) || 0, last: Math.max(0, ...l.map(x => x.last || x.at)), rows: l.length, st: pick('h') };
      if (/^ROW:/.test(k) && nm) nn[nmK(nm)] = nmK(nm) in nn ? '' : k;                      // एक ही नाम के दो लोग हों तो नाम से चैट नहीं जोड़ते
    }
    for (const r of act.slice(1)) { const a = {}; H.forEach((h, i) => { if (h && !(h in a)) a[h] = s1(r[i]); }); if (!a.Key) continue; const o = d[a.Key] = d[a.Key] || { rows: 0 };
      Object.assign(o, { alt: num10(lk(a.AltNumber)), pata: a.Pata || '', hot: /^(1|true|yes|haan|हाँ)$/i.test(a.Hot || '') ? 1 : 0, called: ts(a.LastCalled), wa: ts(a.LastWA), fc: ts(a.FirstContact), fu: a.FollowUpDate || '', ft: a.FollowUpTime || '', org: a.Origin || '', st: a.AppStatus || o.st || '', nts: [...new Set((o.nts || []).concat(String(a.AppNote || '').split('\n').map(s1).filter(Boolean)))] }); if (!o.first) o.first = ts(a.PehliTareekh); }
    const calls = {}, h = (cl[0] || []).map(s1);
    for (const r of cl.slice(1)) { const c = {}; h.forEach((x, i) => { if (x) c[x] = s1(r[i]); }); if (!c.Id || !c.Key) continue; let tr = [], dt = {}; try { tr = JSON.parse(c.Transcript || '[]'); } catch (e) { } try { dt = JSON.parse(c.Data || '{}') || {}; } catch (e) { }
      (calls[c.Key] = calls[c.Key] || []).push({ at: ts(c.DialedAt) || ts(c.RequestedAt), st: c.Status || 'queued', dur: +c.Duration || 0, out: c.Outcome || '', sum: clean(c.Summary || ''), feel: c.Sentiment || '', sug: c.Suggest || '', err: c.Error || '', why: s1(dt.why), dnc: dt.dnc ? 1 : 0, tr: (Array.isArray(tr) ? tr : []).map(x => { const [w, s, ...t] = String(x).split('|'); return [w === 'A' ? 'a' : 's', +s || 0, clean(t.join('|'))]; }) }); }
    for (const k in calls) calls[k].sort((a, b) => b.at - a.at);
    for (const k in d) for (const f of ['ai', 'q', 'inote', 'int', 'pata']) if (d[k][f]) d[k][f] = clean(d[k][f]);
    M = { d, calls, nn, at: Date.now() }; put('lx', M);
  }
  /** हर बार पूरी शीट नहीं: पिछली पढ़ी पंक्ति वही मिली तो केवल उसके बाद के संदेश; नहीं तो पूरी दोबारा */
  async function chat(full) {
    const inc = !full && C.n > 1, [h, r] = await batch(["'Chat_Log'!A1:F1", `'Chat_Log'!A${inc ? C.n : 2}:F`]), H = (h[0] || []).map(x => s1(x).toLowerCase()), i = n => H.indexOf(n);
    const it = i('samay'), nu = i('number'), wh = i('kaun'), tx = i('sandesh'), ty = i('type'), mi = i('msgid'); if ([it, nu, wh, tx].some(x => x < 0)) throw Object.assign(new Error(), { code: 'CHEAD' });
    const mark = x => x && (mi >= 0 && s1(x[mi]) || x.map(s1).join('|').slice(0, 200)) || '';
    if (inc && mark(r[0]) !== C.id) return chat(1); const by = inc ? C.by : {}, rows = inc ? r.slice(1) : r; if (inc && !rows.length) return;
    let from = inc ? C.from : 0;
    for (const x of rows) { const t = s1(x[tx]), n = s1(x[nu]); if (!t || !n) continue; const at = ts(x[it]), k = lk(n) ? key(n) : nmK(n), w = /^(chh|stu|user)/i.test(s1(x[wh])) ? 's' : /^(boss|admin|sir|johar)/i.test(s1(x[wh])) ? 'b' : 'a', y = ty < 0 ? '' : s1(x[ty]); if (at && (!from || at < from)) from = at; (by[k] = by[k] || []).push([at, w, clean(t)].concat(y && y !== 'text' ? [y] : [])); }
    for (const k in by) if (by[k].some((x, j) => j && by[k][j - 1][0] > x[0])) by[k].sort((a, b) => a[0] - b[0]);
    const e = inc ? C.n + rows.length : 1 + rows.length; C = { n: e, id: rows.length ? mark(rows[rows.length - 1]) : '', from, by }; sum = null; put('lchat', C);
  }
  /** लौटाता है: कुछ बदला या नहीं */
  O.pull = force => busy || (busy = (async () => {
    if (Date.now() - last < (force ? 15e3 : 24e4)) return false; const was = M.at + '|' + C.n; let e1 = '', e2 = '';
    const names = ((await http(API + '?fields=sheets.properties')).sheets || []).map(s => s.properties.title), has = n => names.includes(n);
    const say = e => { if (['OFFLINE', 'NEED_CONSENT', 'AUTH', 'HTTP401'].includes(e.code)) throw e; return T('अभी नहीं खुला, फिर कोशिश होगी', 'Could not open just now, will retry'); };
    try { const rs = [has('Untitled') && "'Untitled'!A1:M", has('App_Actions') && "'App_Actions'!A1:Z", has('App_Calls') && "'App_Calls'!A1:X"], v = await batch(rs.filter(Boolean)), nx = z => z ? v.shift() || [] : []; parse(nx(rs[0]), nx(rs[1]), nx(rs[2])); } catch (e) { e1 = say(e); }
    if (has('Chat_Log')) try { await chat(); } catch (e) { e2 = e.code === 'CHEAD' ? T('चैट वाले टैब के शीर्षक बदले हुए हैं', 'The chat tab headings were changed') : say(e); } else e2 = T('शीट में चैट का टैब नहीं मिला', 'The chat tab was not found');
    O.err = e1; O.cerr = e2; last = Date.now(); return was !== M.at + '|' + C.n;
  })().finally(() => { busy = null; }));
  O.ready = () => M.at > 0; O.chatFrom = () => C.from; O.chatOn = () => C.n > 0;
  const K = l => l.ws ? l.ws.slice(3) : l.row || lk(l.num);
  O.det = l => M.d[K(l)] || {}; O.calls = l => M.calls[K(l)] || [];
  O.chat = nums => { const l = nums.map(n => C.by[key(n)]).filter(Boolean); return l.length > 1 ? [].concat(...new Set(l)).sort((a, b) => a[0] - b[0]) : l[0] || []; };
  O.chatL = l => { if (l.num) return O.chat([l.num]); const d = O.det(l), k = d.nm && nmK(d.nm); return k && (M.nn || {})[k] === K(l) && C.by[k] || []; };
  /** विज्ञापन से: रुचि में लिखा हो, या पहला संदेश विज्ञापन वाला वाक्य हो */
  O.ad = l => { const d = O.det(l), m = O.chatL(l); return /\bad\b|instagram|vigyapan|विज्ञापन/i.test((d.int || '') + ' ' + (l.src || '')) || !!(m[0] && ADT.test(m[0][2])); };
  /** जिनका नंबर चैट में है और अकादमी ने जवाब भी दिया, पर लीड्स की सूची में नाम नहीं चढ़ा। बैंक-लोन जैसे विज्ञापनों को जवाब नहीं गया, इसलिए वे नहीं आते */
  O.only = () => sum || (sum = Object.keys(C.by).filter(k => /^[6-9]\d{9}$/.test(k) && !M.d['91' + k] && C.by[k].some(x => x[1] === 'a') && C.by[k].some(x => x[1] === 's')).map(k => { const l = C.by[k], s = l.filter(x => x[1] === 's').map(x => x[2]).join(' '); return { num: k, first: l[0][0], ad: ADT.test(l[0][2]) ? 1 : 0, src: ADT.test(l[0][2]) ? 'WhatsApp विज्ञापन' : 'WhatsApp', exam: /home\s*guard|होम\s*गार्ड|homegard/i.test(s) ? 'बिहार होमगार्ड' : /daroga|दरोगा|दारोगा/i.test(s) ? 'बिहार पुलिस दरोगा' : /sipahi|सिपाही|bihar police|बिहार पुलिस|constable/i.test(s) ? 'बिहार पुलिस सिपाही' : /agniveer|अग्निवीर/i.test(s) ? 'अग्निवीर' : '' }; }));
  /** नंबर नहीं, केवल WhatsApp का नाम: लीड्स ऐप इन्हें दिखाता है */
  O.named = () => Object.keys(M.d).filter(k => /^ROW:/.test(k) && M.d[k].name && M.d[k].rows).map(k => ({ row: k, num: '', name: M.d[k].name, src: M.d[k].src || '', zila: none(M.d[k].zila) ? '' : M.d[k].zila, first: M.d[k].first, st: M.d[k].st || '' }));
  O.none = none; O.flush = () => { sum = null; }; return O;
}

// ================= छात्र =================
const SN = { 'सुबह': 0, 'शाम': 1, 'रात': 2 };
export const sesT = i => [T('सुबह', 'morning'), T('शाम', 'evening'), T('रात', 'night')][i];
/** रसीदें, हाज़िरी, बेड, नोट, अंक: { key: {...} }। नियम अकादमी ऐप वाले: वही id एक बार; "बदला" वाली रसीद नहीं गिनती; हाज़िरी में बाद की लिखाई चलती है */
export function students(fee, att, doc) {
  const D = {}, o = {}, one = k => o[k] = o[k] || { pay: [], att: [], nt: [], pt: [], wt: [], res: [] };
  for (const r of doc.slice(1)) { let v; try { v = JSON.parse(r[5]); } catch (e) { continue; } const k = r[3] + '|' + r[4], st = r[1] + '|' + r[0]; if (!D[k] || st >= D[k].st) D[k] = { st, v }; }
  const K = k => { for (let i = 0; i < 9 && D['alias|' + k]; i++) k = D['alias|' + k].v; return k; }, seen = new Set(), dead = new Set(fee.slice(1).map(r => r[10]).filter(Boolean));
  for (const r of fee.slice(1)) { if (!r[0] || r[10] || dead.has(r[0]) || seen.has(r[0])) continue; seen.add(r[0]); one(K(r[3])).pay.push({ no: s1(r[1]), at: s1(r[2]), amt: +r[4] || 0, disc: +r[5] || 0, mode: s1(r[7]) }); }
  const A = new Map(); for (const r of att.slice(1)) { const d = s1(r[1]), s = SN[s1(r[2])]; if (s == null || !/^\d{4}-\d\d-\d\d$/.test(d)) continue; const k = K(r[3]), i = k + '|' + d + '|' + s, a = A.get(i); if (!a || a.w <= s1(r[9])) A.set(i, { w: s1(r[9]), k, d, s, t: s1(r[6]) }); }
  for (const a of A.values()) if (a.t) one(a.k).att.push([a.d, a.s, a.t]);
  const seats = (D['set|seats'] || {}).v || {}, B = +seats.b || 5;
  for (const id in D) { const v = D[id].v, i = id.indexOf('|'), kind = id.slice(0, i), rest = id.slice(i + 1); if (v == null) continue;
    if (kind === 's' && v.bed) { const [r, b] = String(v.bed).split('-').map(Number); if (r && b) one(K(rest)).bed = [(r - 1) * B + b, r, v.bedD || '']; }
    else if (kind === 'n' && Array.isArray(v)) one(K(rest)).nt.push(...v.map(n => [s1(n.d), s1(n.t), s1(n.x)]).filter(n => n[2]));
    else if (kind === 'x' && v.res) one(K(rest)).res.push(...v.res.map(r => [s1(r.d), [r.n, r.st].filter(Boolean).join(', '), s1(r.r), s1(r.m)]));
    else if (kind === 'r' && v.d) one(K(rest)).rem = [v.d, s1(v.c)];
    else if (kind === 'mp') { const [k, d] = rest.split('|'); one(K(k)).pt.push([d, v]); } else if (kind === 'mw' && v.max) { const [k, d, ...n] = rest.split('|'); one(K(k)).wt.push([d, n.join('|'), v.got, v.max]); } }
  for (const k in o) { const x = o[k], dn = f => (a, b) => f(a) < f(b) ? 1 : -1; x.pay.sort(dn(z => z.at)); x.att.sort(dn(z => z[0] + z[1])); for (const f of ['nt', 'pt', 'wt', 'res']) x[f].sort(dn(z => z[0] + (f === 'nt' ? z[1] : ''))); }
  return o;
}
/** फ़िज़िकल के अंक पढ़ने लायक */
const EV = { run: ['दौड़', 'Run', v => Math.floor(v / 60) + ':' + p2(Math.round(v % 60))], hj: ['ऊँची कूद', 'High jump', 1], lj: ['लंबी कूद', 'Long jump', 1], shot: ['गोला', 'Shot put', v => v + T(' फ़ीट', ' ft')], pull: ['पुल-अप', 'Pull-ups', v => v], ditch: ['गड्ढा', 'Ditch', 2], zz: ['ज़िग-ज़ैग', 'Zig-zag', 2] };
export const petT = v => Object.keys(v).filter(k => EV[k] && v[k] != null && v[k] !== '').map(k => T(EV[k][0], EV[k][1]) + ' ' + (EV[k][2] === 1 ? Math.floor(v[k] / 12) + T(' फ़ीट ', ' ft ') + (v[k] % 12) + T(' इंच', ' in') : EV[k][2] === 2 ? (v[k] ? T('पास', 'pass') : T('फ़ेल', 'fail')) : EV[k][2](v[k]))).join(', ');
