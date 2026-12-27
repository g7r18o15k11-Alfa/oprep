/* ALFA अकादमी ऐप: फ़ीस का हिसाब। DOM नहीं छूता, इसलिए अलग से जाँचा जा सकता है (../qa/fee_test.js)।
 * छात्र का फ़ीस-रिकॉर्ड: fee = { from:'2026-12-05', plans:[{from:'2026-12-05', type:'single', amt?}], open?, waive?:[{from:'2026-12', to:'2027-11', why}], end? }
 * plans.type: single (फ़िज़िकल या पढ़ाई) · combo (दोनों) · hostel (पैकेज) · hg (होमगार्ड एकमुश्त, दाख़िला उसी में)
 * पैकेज या लाइफ़टाइम = { type:'hg', amt:0, pk:1, name, tot?, till? }: v1.0.2 भी इसे "मासिक फ़ीस नहीं" ही पढ़ता है
 * openDue = पुराने बकाए की तारीख़; R.was = [{till:'2027-01', single:1000}] यानी दाम बदलने पर पुराने महीने पुराने दाम पर ही रहते हैं
 * जमा: pays = [{ key, no, date, amt, mode, utr?, disc?, why?, void? }]   disc = छूट, void = रद्द रसीद (मिटती नहीं)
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

  const rate = (R, k, ym) => { const w = (R.was || []).find(x => ym <= x.till && x[k] != null); return w ? w[k] : R[k]; };   // was: till के क्रम में

  /** आज तक की सारी देनदारी, पुरानी पहले */
  function charges(f, today, R) {
    R = Object.assign({}, RULES, R); const out = [], end = f.end && f.end < today ? f.end : today;
    if (f.open) out.push({ k: 'open', d: f.from, due: f.openDue || f.from, amt: f.open });
    if (!f.noAdm && f.plans[0].type !== 'hg') out.push({ k: 'adm', d: f.from, due: f.from, amt: rate(R, 'adm', f.from.slice(0, 7)) });
    const day = +f.from.slice(8), hg = new Set();
    for (let i = 0; i < 600; i++) {
      const ym = addM(f.from.slice(0, 7), i), cal = R.mode === 'cal', d = i === 0 ? f.from : cal ? ym + '-01' : onDay(ym, day);
      if (d > end) break;
      let p = planAt(f, cal ? onDay(ym, 31) : d);                        // महीने के बीच बदला प्लान उसी महीने से
      if (p.type === 'hostel' && ym < R.hfrom) { p = f.plans.filter(q => q.type !== 'hostel' && q.from <= onDay(ym, 31)).pop(); if (!p) continue; }   // हॉस्टल शुरू होने से पहले: पुराना प्लान हो तो वही, वरना कुछ नहीं
      if (p.pk) continue;                                                // पैकेज या लाइफ़टाइम: जो बाकी है वह open में, आगे कुछ नहीं जुड़ता
      if (p.type === 'hg') { if (!hg.has(p.from)) { hg.add(p.from); out.push({ k: 'hg', d: p.from, due: p.from, amt: p.amt != null ? p.amt : rate(R, 'hg', p.from.slice(0, 7)) }); } continue; }
      const w = waived(f, ym);
      out.push({ k: ym, d, due: i === 0 ? d : cal ? ym + '-' + pad(R.last) : addD(d, R.grace), type: p.type, name: p.name, amt: w ? 0 : p.amt != null ? p.amt : rate(R, p.type, ym), w: w ? w.why : '' });
    }
    for (const x of f.extra || []) for (let i = 0; i < (x.every === 'month' ? 600 : 1); i++) {      // अलग फ़ीस-श्रेणी: एक बार या हर महीने
      const d = i ? addM(x.from.slice(0, 7), i) + '-01' : x.from; if (d > end || (x.end && d > x.end)) break; out.push({ k: 'x', ym: x.every === 'month' ? d.slice(0, 7) : '', d, due: d, name: x.name, amt: x.amt, h: x.h, less: x.less });
    }
    return out.sort((a, b) => a.d < b.d ? -1 : a.d > b.d ? 1 : 0);
  }
  /** पूरा खाता: जमा और छूट सबसे पुरानी देनदारी में पहले लगते हैं */
  function ledger(f, pays, today, R) {
    const ch = charges(f, today, R).map(c => Object.assign({ got: 0 }, c)), ok = pays.filter(p => !p.void);
    const paid = ok.reduce((a, p) => a + p.amt, 0), disc = ok.reduce((a, p) => a + (p.disc || 0), 0), total = ch.reduce((a, c) => a + c.amt, 0);
    let left = paid + disc; for (const c of ch) { c.got = Math.min(c.amt, left); left -= c.got; c.left = c.amt - c.got; }
    const late = ch.filter(c => c.left && c.due < today);
    return { ch, paid, disc, total, bal: Math.max(0, total - paid - disc), adv: left, late: late.reduce((a, c) => a + c.left, 0), since: late.length ? late[0].due : '' };
  }
  /** जमा के बाद अगला वह महीना जिसका पैसा अभी नहीं मिला (after के बाद का): { k, d, due } या null */
  function nextDue(f, pays, after, R) {
    const l = ledger(f, pays, addM(after.slice(0, 7), 60) + '-28', R).ch; return l.find(c => c.type && c.d > after && c.left) || null;
  }
  /** फ़ॉर्म से फ़ीस का प्लान */
  const suggest = a => a.hostel === 'हाँ' ? 'hostel' : a.batch === 'दोनों' ? 'combo' : 'single';
  G.FEE = { RULES, planAt, charges, ledger, nextDue, suggest, addM, addD, onDay, rate };
  if (typeof module !== 'undefined') module.exports = G.FEE;
})(typeof window !== 'undefined' ? window : globalThis);
