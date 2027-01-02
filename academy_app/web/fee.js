/* ALFA अकादमी ऐप: फ़ीस का हिसाब। DOM नहीं छूता, इसलिए अलग से जाँचा जा सकता है (../qa/fee_test.js)।
 * छात्र का फ़ीस-रिकॉर्ड: fee = { from:'2026-12-05', plans:[{from:'2026-12-05', type:'single', amt?}], open?, waive?:[{from:'2026-12', to:'2027-11', why}], end? }
 * plans.type: single (फ़िज़िकल या पढ़ाई) · combo (दोनों) · hostel (पैकेज) · hg (होमगार्ड एकमुश्त, दाख़िला उसी में)
 * पैकेज या लाइफ़टाइम = { type:'hg', amt:0, pk:1, name, tot?, till? }: v1.0.2 भी इसे "मासिक फ़ीस नहीं" ही पढ़ता है
 * plan.after = 1: फ़ीस महीना पूरा होने पर (अगले महीने की 5 तक), नहीं तो महीने से पहले। plan.wait = 1 (साथ में pk): महीने की फ़ीस अभी शुरू नहीं, पर दाख़िला लगता है
 * fee.ask = 1: दूसरे ऐप से आया, बैच और फ़ीस पक्की होनी बाकी
 * R.was में { before:'2027-01-01', combo:1200 } = इस तारीख़ से पहले दाख़िल छात्रों का दाम हमेशा यही; नए दाख़िले नए दाम पर
 * openDue = पुराने बकाए की तारीख़; R.was = [{till:'2027-01', single:1000}] यानी दाम बदलने पर पुराने महीने पुराने दाम पर ही रहते हैं
 * जमा: pays = [{ key, no, date, amt, mode, utr?, disc?, why?, void?, it? }]   disc = छूट, void = रद्द रसीद (मिटती नहीं)
 * it = [{ k, amt }]: रसीद में हाथ से चुने मद (k = ck(देनदारी))। it न हो तो पैसा सबसे पुराने में पहले, जैसा पहले से है
 * extra = [{ id?, from, name, amt, every:'once'|'month', end?, bt?, ex? }]: सामान, दूसरी फ़ीस, और अतिरिक्त बैच (bt:1, ex = परीक्षा)
 */
(function (G) {
  'use strict';
  const RULES = { adm: 1000, single: 1000, combo: 1200, hostel: 5000, hg: 5000, mode: 'cal', last: 5, grace: 10, hfrom: '2027-01' };   // hfrom: हॉस्टल पैकेज इससे पहले के किसी महीने में नहीं
  const pad = n => String(n).padStart(2, '0');
  const dim = (y, m) => new Date(y, m, 0).getDate();                     // महीने के दिन (m = 1..12)
  const addM = (ym, n) => { let [y, m] = ym.split('-').map(Number); m += n; y += Math.floor((m - 1) / 12); m = ((m - 1) % 12 + 12) % 12 + 1; return y + '-' + pad(m); };
  const addD = (d, n) => { const [y, m, x] = d.split('-').map(Number), t = new Date(y, m - 1, x + n); return t.getFullYear() + '-' + pad(t.getMonth() + 1) + '-' + pad(t.getDate()); };
  const onDay = (ym, day) => { const [y, m] = ym.split('-').map(Number); return ym + '-' + pad(Math.min(day, dim(y, m))); };
  const planAt = (f, d) => f.plans.filter(p => p.from <= d).pop() || f.plans[0];
  const waived = (f, ym) => (f.waive || []).find(w => w.from <= ym && ym <= w.to);

  /** किस महीने का दाम। R.was = बदलाव, जिस क्रम में हुए: { till } = सब पर बदला, उस महीने तक पुराना दाम; { before } = केवल नए दाख़िलों पर बदला,
   *  उस तारीख़ से पहले दाख़िल (और noAdm यानी पुराने) छात्रों का दाम वही रहता है; उस दिन या बाद वाले पर यही बदलाव आख़िरी है, इससे पहले के बदलाव नहीं देखे जाते। f = छात्र का फ़ीस-रिकॉर्ड */
  const rate = (R, k, ym, f) => { let v = R[k]; const W = R.was || []; for (let i = W.length - 1; i >= 0; i--) { const x = W[i]; if (x[k] == null) continue; if (x.before) { if (f && (f.noAdm || f.from < x.before)) v = x[k]; else break; } else if (ym <= x.till) v = x[k]; else break; } return v; };

  /** महीने की फ़ीस की आख़िरी तारीख़: उसी महीने की 5; इसके बाद जुड़ा हो तो जुड़ने का दिन */
  const by5 = (d, R) => { const x = d.slice(0, 7) + '-' + pad(R.last); return d > x ? d : x; };
  /** आज तक की सारी देनदारी, पुरानी पहले */
  function charges(f, today, R) {
    R = Object.assign({}, RULES, R); const out = [], end = f.end && f.end < today ? f.end : today;
    if (f.open) out.push({ k: 'open', d: f.from, due: f.openDue || f.from, amt: f.open });
    if (!f.noAdm && (f.plans[0].type !== 'hg' || f.plans[0].wait)) out.push({ k: 'adm', d: f.from, due: f.from, amt: rate(R, 'adm', f.from.slice(0, 7), f) });
    const day = +f.from.slice(8), hg = new Set();
    for (let i = 0; i < 600; i++) {
      const ym = addM(f.from.slice(0, 7), i), cal = R.mode === 'cal', d = i === 0 ? f.from : cal ? ym + '-01' : onDay(ym, day);
      if (d > end) break;
      let p = planAt(f, cal ? onDay(ym, 31) : d);                        // महीने के बीच बदला प्लान उसी महीने से
      if (p.type === 'hostel' && ym < R.hfrom) { p = f.plans.filter(q => q.type !== 'hostel' && q.from <= onDay(ym, 31)).pop(); if (!p) continue; }   // हॉस्टल शुरू होने से पहले: पुराना प्लान हो तो वही, वरना कुछ नहीं
      if (p.pk) continue;                                                // पैकेज या लाइफ़टाइम: जो बाकी है वह open में, आगे कुछ नहीं जुड़ता
      if (p.type === 'hg') { if (!hg.has(p.from)) { hg.add(p.from); out.push({ k: 'hg', d: p.from, due: p.from, amt: p.amt != null ? p.amt : rate(R, 'hg', p.from.slice(0, 7), f) }); } continue; }
      const was = f.plans[f.plans.indexOf(p) - 1], st = was && was.pk && p.from.slice(0, 7) === ym ? p.from : d; if (st > end) continue;      // रुकी हुई फ़ीस बीच महीने से शुरू: उसी तारीख़ से
      const w = waived(f, ym), nx = addM(ym, 1), at = p.after ? cal ? nx + '-01' : onDay(nx, day) : ''; if (at && at > today && !(f.end && f.end < today)) continue;      // "महीना पूरा होने पर": महीना बीतने से पहले बाकी में नहीं
      out.push({ k: ym, d: st, ...(at ? { at } : {}), due: at ? cal ? nx + '-' + pad(R.last) : addD(at, R.grace) : cal ? by5(st, R) : i === 0 || st !== d ? st : addD(d, R.grace), type: p.type, name: p.name, amt: w ? 0 : p.amt != null ? p.amt : rate(R, p.type, ym, f), w: w ? w.why : '' });
    }
    for (const x of f.extra || []) for (let i = 0; i < (x.every === 'month' ? 600 : 1); i++) {      // अलग फ़ीस-श्रेणी: एक बार या हर महीने
      const d = i ? addM(x.from.slice(0, 7), i) + '-01' : x.from; if (d > end || (x.end && d > x.end)) break; const nx = x.after && x.every === 'month' ? addM(d.slice(0, 7), 1) : ''; if (nx && nx + '-01' > today && !(f.end && f.end < today)) break; out.push({ k: 'x', id: x.id, bt: x.bt, ym: x.every === 'month' ? d.slice(0, 7) : '', d, due: nx ? nx + '-' + pad(R.last) : x.every === 'month' ? by5(d, R) : d, name: x.name, amt: x.amt, h: x.h, less: x.less });
    }
    return out.sort((a, b) => a.d < b.d ? -1 : a.d > b.d ? 1 : 0);
  }
  const isM = k => /^\d{4}-\d\d$/.test(k);
  /** देनदारी की पक्की पहचान, जिससे रसीद का मद उससे जुड़ता है */
  const ck = c => c.k === 'x' ? 'x:' + (c.id || c.name + '@' + c.d) + (c.id && c.ym ? '@' + c.ym : '') : c.k === 'hg' ? 'hg:' + c.d : c.k;
  /** महीने की फ़ीस किस तारीख़ से किस तारीख़ तक की है: [से, तक] */
  function span(c, R) { const ym = isM(c.k) ? c.k : c.ym; if (!ym) return null; return [c.d, !R || (R.mode || 'cal') === 'cal' || c.k === 'x' ? onDay(ym, 31) : addD(onDay(addM(ym, 1), +c.d.slice(8)), -1)]; }
  /** पूरा खाता: रसीद में मद चुने हों तो पैसा वहीं, बाक़ी सब सबसे पुरानी देनदारी में पहले; it में मद की रक़म छूट मिलाकर है। आगे के महीने का चुना हुआ पैसा उसी महीने के लिए रुका रहता है (hold) */
  function ledger(f, pays, today, R) {
    const ch = charges(f, today, R).map(c => Object.assign({ got: 0 }, c)), ok = pays.filter(p => !p.void), by = new Map(ch.map(c => [ck(c), c])), hold = {}, now = today.slice(0, 7);
    const paid = ok.reduce((a, p) => a + p.amt, 0), disc = ok.reduce((a, p) => a + (p.disc || 0), 0), total = ch.reduce((a, c) => a + c.amt, 0); let pool = 0;
    for (const p of ok) { let left = p.amt + (p.disc || 0);
      for (const x of p.it || []) { const n = Math.min(x.amt, left), c = by.get(x.k); if (!(n > 0)) continue; if (c) { const g = Math.min(n, c.amt - c.got); c.got += g; left -= g; } else if (isM(x.k) && (x.k > now || x.k === now && planAt(f, onDay(now, 31)).after) && !(f.end && x.k > f.end.slice(0, 7))) { hold[x.k] = (hold[x.k] || 0) + n; left -= n; } }
      pool += left; }
    for (const c of ch) { const g = Math.min(c.amt - c.got, pool); c.got += g; pool -= g; c.left = c.amt - c.got; }
    const late = ch.filter(c => c.left && c.due < today), held = Object.values(hold).reduce((a, n) => a + n, 0);
    return { ch, paid, disc, total, bal: ch.reduce((a, c) => a + c.left, 0), adv: pool + held, hold, late: late.reduce((a, c) => a + c.left, 0), since: late.length ? late[0].due : '' };
  }
  /** लिखी रक़म किस मद में कितनी जाएगी, सबसे पुराना पहले: [{ c, k, amt }], बचा हुआ = अग्रिम */
  function split(ch, amt) { const it = []; for (const c of ch) { const n = Math.min(c.left, amt); if (n > 0) { it.push({ c, k: ck(c), amt: n }); amt -= n; } } return { it, over: amt }; }
  /** आगे के वे महीने जिनका पैसा पहले से लिया जा सकता है */
  function ahead(f, pays, today, R, n) { const t = addM(today.slice(0, 7), n || 12) + '-28', now = today.slice(0, 7), l = ledger(f, pays, t, R); return l.ch.filter(c => isM(c.k) && (c.at ? c.at > today : c.k > now) && c.left > 0); }
  /** जमा के बाद अगला वह महीना जिसका पैसा अभी नहीं मिला (after के बाद का): { k, d, due } या null */
  function nextDue(f, pays, after, R) {
    const l = ledger(f, pays, addM(after.slice(0, 7), 60) + '-28', R).ch; return l.find(c => c.type && (c.at || c.d) > after && c.left) || null;
  }
  /** रसीद और फ़ीस के पन्ने के लिए: जो महीने किसी रसीद में ख़ुद चुने गए, उनके बाद की फ़ीस कब (next), और चुने हुए आगे के महीनों में से जिनका कुछ रह गया (part) */
  function nextPlan(f, pays, after, R) {
    const own = new Set(pays.filter(p => !p.void).flatMap(p => (p.it || []).filter(x => x.amt > 0).map(x => x.k)));
    const l = ledger(f, pays, addM(after.slice(0, 7), 60) + '-28', R).ch.filter(c => c.type && (c.at || c.d) > after && c.left);
    return { part: l.filter(c => own.has(ck(c))), next: l.find(c => !own.has(ck(c))) || null };
  }
  /** फ़ॉर्म से फ़ीस का प्लान */
  const suggest = a => a.hostel === 'हाँ' ? 'hostel' : a.batch === 'दोनों' ? 'combo' : 'single';
  G.FEE = { RULES, planAt, charges, ledger, split, ahead, ck, span, nextDue, nextPlan, suggest, addM, addD, onDay, rate };
  if (typeof module !== 'undefined') module.exports = G.FEE;
})(typeof window !== 'undefined' ? window : globalThis);
