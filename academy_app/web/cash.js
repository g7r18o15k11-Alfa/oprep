/* ALFA अकादमी ऐप: कैश बुक और रसीद-मिलान। DOM नहीं छूता (जाँच: ../qa/cash_test.js)।
 * एंट्री: { id, date, time, dir:'in'|'out', amt, acc:'cash'|'bank', head, to, note?, utr?, src, rec?, fix? }   fix = जिस पुरानी एंट्री को इसने सुधारा
 * फ़ीस की रसीदें यहाँ दोबारा नहीं लिखी जातीं: fees() उन्हीं से पंक्ति बनाता है, इसलिए फ़ीस दो बार नहीं गिनती
 */
(function (G) {
  'use strict';
  const accOf = m => m === 'नकद' ? 'cash' : 'bank', day = d => Math.round(Date.parse(d + 'T00:00Z') / 864e5);
  /** रसीद में नकद और UPI कितना-कितना; दोनों साथ हों तो तरीका "नकद 500 + UPI 1000" लिखा रहता है */
  const parts = (mode, amt) => { const m = /^नकद (\d+) \+ UPI (\d+)$/.exec(mode || ''); return m && +m[1] + +m[2] === amt ? { cash: +m[1], bank: +m[2], mix: 1 } : accOf(mode) === 'cash' ? { cash: amt, bank: 0 } : { cash: 0, bank: amt }; }, mixT = (cash, amt) => `नकद ${cash} + UPI ${amt - cash}`;
  const fees = (pays, name) => pays.filter(p => p.amt && !p.void).flatMap(p => { const x = parts(p.mode, p.amt); return ['cash', 'bank'].filter(a => x[a]).map(a => fee1(p, name, x[a], a, x.mix && a === 'bank' ? ':u' : '')); });
  const fee1 = (p, name, amt, acc, sf) => ({ id: 'fee:' + p.no + sf, date: p.date, time: p.time || '', dir: 'in', amt, acc, head: 'फ़ीस', to: name(p.key), utr: acc === 'bank' ? p.utr : '', src: 'fee', no: p.no, key: p.key });
  /** किस एंट्री की जगह अब कौन-सी है: Map(id → एंट्री)। दो फ़ोन एक ही एंट्री बदलें (या एक बदले, दूसरा हटाए) तो जो सबसे बाद में लिखी गई वही चलती है
   *  (at = शीट में लिखने का समय; जो अभी लिखी ही जा रही है उसमें नहीं होता, वह सबसे नई), हर फ़ोन पर वही; हारी हुई भी यहाँ रहती है, इसलिए रक़म दो बार नहीं गिनती */
  const rep = list => {
    const kid = new Map(), by = new Map(), m = new Map(); for (const e of list) if (e.fix) kid.has(e.fix) ? kid.get(e.fix).push(e) : kid.set(e.fix, [e]); if (!kid.size) return m; for (const e of list) by.set(e.id, e);
    const newer = (a, b) => { const x = a.at || '~', y = b.at || '~'; return x !== y ? x > y : !a.del !== !b.del ? !a.del : a.id > b.id; };
    for (const root of kid.keys()) { const r = by.get(root); if (r && r.fix && kid.has(r.fix)) continue; const end = []; let top = null; const go = (id, n) => { let best = null, via = null; for (const c of kid.get(id)) { const t = kid.has(c.id) && n < 500 ? go(c.id, n + 1) : (end.push(c), c); if (!best || newer(t, best)) { best = t; via = c; } } m.set(id, via); return best; }; top = go(root, 0); for (const x of end) if (x !== top) m.set(x.id, top); }
    return m;
  };
  const live = list => { const old = rep(list); return list.filter(e => !old.has(e.id) && !e.del); };   // सुधारी या रद्द की गई पुरानी एंट्री गिनती से बाहर, पर दिखती रहती है; del = रद्द करने वाली ₹0 की पंक्ति
  const sum = (l, dir, acc) => l.reduce((a, e) => a + (e.dir === dir && (!acc || e.acc === acc) ? e.amt : 0), 0);
  /** किसी दिन के अंत का बाकी: शुरुआती रक़म + आया − गया */
  const balance = (open, list, till) => { const l = live(list).filter(e => e.date <= till); return { cash: open.cash + sum(l, 'in', 'cash') - sum(l, 'out', 'cash'), bank: open.bank + sum(l, 'in', 'bank') - sum(l, 'out', 'bank') }; };
  /** अपना ही पैसा इधर से उधर (नकद ⇄ बैंक) या गिनती का फ़र्क: न आमदनी, न ख़र्च */
  const DIFF = 'गिनती का फ़र्क', MOVE = 'नकद ⇄ बैंक', neu = e => e.head === DIFF || e.kind === 'अदला';
  /** रोकड़ बही: a से b तक की पंक्तियाँ, हर एक के बाद बचा हुआ। acc = '' | 'cash' | 'bank'
   *  → { op, inn, out, nt, cl: {cash, bank}, rows: [{ e, bal }] (पुरानी से नई) }; हर खाते में op + inn − out + nt = cl */
  function book(open, list, a, b, acc) {
    const l = live(list), op = balance(open, l.filter(e => e.date < a), '9999'), mk = () => ({ cash: 0, bank: 0 }), inn = mk(), out = mk(), nt = mk(), rows = []; let bal = acc ? op[acc] : op.cash + op.bank;
    l.filter(e => e.date >= a && e.date <= b).map((e, i) => [e, i]).sort(([x, i], [y, j]) => { const p = x.date + (x.time || ''), q = y.date + (y.time || ''); return p < q ? -1 : p > q ? 1 : i - j; }).forEach(([e]) => { const v = e.dir === 'in' ? e.amt : -e.amt; if (neu(e)) nt[e.acc] += v; else (e.dir === 'in' ? inn : out)[e.acc] += e.amt; if (acc && e.acc !== acc) return; bal += v; rows.push({ e, bal }); });
    return { op, inn, out, nt, cl: { cash: op.cash + inn.cash - out.cash + nt.cash, bank: op.bank + inn.bank - out.bank + nt.bank }, rows };
  }
  const words = s => String(s || '').toLowerCase().replace(/[^\p{L}\p{M}\p{N} ]/gu, ' ').split(/\s+/).filter(w => w.length > 2);
  const same = (a, b) => { const x = words(a), y = words(b); return x.some(w => y.includes(w)); };
  const utr = u => String(u || '').replace(/\W/g, '').toUpperCase();
  /** (बिल की फ़ोटो ऐप में हाथ से लगी हो, rec = pic…, तो भी मिलान में रहे: उसी भुगतान की रसीद फ़ोन के फ़ोल्डर से भी आ सकती है)
   *  रसीद की तस्वीर किसी मौजूदा एंट्री की है? → { e, how:'utr'|'name'|'amt' } या null। utr = पक्का, name = लगभग पक्का, amt = पूछना है */
  function match(r, list) {
    const l = live(list).filter(e => (!e.rec || /^pic/.test(e.rec)) && e.dir === (r.dir || 'out')), u = utr(r.utr);
    if (u) { const e = l.find(x => utr(x.utr) === u); if (e) return { e, how: 'utr' }; }
    const near = l.filter(e => e.amt === r.amt && Math.abs(day(e.date) - day(r.date)) <= 2 && !(u && utr(e.utr))).sort((a, b) => Math.abs(day(a.date) - day(r.date)) - Math.abs(day(b.date) - day(r.date)));
    const n = near.find(e => same(e.to + ' ' + e.head + ' ' + (e.note || ''), r.to)); if (n) return { e: n, how: 'name' };
    return near[0] ? { e: near[0], how: 'amt' } : null;
  }
  /** वही रसीद दोबारा आई (दो फ़ोल्डरों से)? */
  const seen = (r, list) => list.some(x => x.file !== r.file && (utr(r.utr) && utr(x.utr) === utr(r.utr)));
  G.CASH = { DIFF, MOVE, neu, book, fees, rep, live, sum, balance, match, seen, accOf, parts, mixT };
  if (typeof module !== 'undefined') module.exports = G.CASH;
})(typeof window !== 'undefined' ? window : globalThis);
