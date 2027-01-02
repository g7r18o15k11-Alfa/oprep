// रसीद का काग़ज़: बेतरतीब फ़ीस, अग्रिम, छूट, "बदलें" (कई बार) और हटाना; हर नई रसीद पर दाम, दिया, छूट, बाकी आपस में, पन्ने से और खाते से मिले (QA दौर 2, 27 दिसंबर 2026)
const Q = require('./phone.js'), { chromium } = require('playwright'), { mk } = require('./t2.js'); let ok = 0, no = 0; const t = (n, c, x) => { if (c) ok++; else if (++no < 9) console.log('✗', n, x === undefined ? '' : JSON.stringify(x).slice(0, 900)); };
(async () => {
  await Q.serve(); const br = await chromium.launch(), F = Q.fake(); mk(F); const a = await Q.phone(br, F, { time: (process.env.DAY || '2027-01-08') + 'T10:00:00+05:30' }); await a.login();
  const n0 = +process.env.N || 60, res = await a.ev(([seed, N]) => {
    let sd = seed, made = 0, edits = 0, covs = 0; const R = n => (sd = (sd * 1103515245 + 12345) % 2147483648) % n, bad = [], ks = D.S.filter(s => s.status === 'सक्रिय').map(s => s.key), g = s => { const m = /₹([\d,]+)/.exec(String(s || '')); return m ? +m[1].replace(/,/g, '') : 0; };
    for (let n = 0; n < N; n++) {
      const aft = R(3) === 0, k = ks[n % ks.length], s = by(k), ty = ['single', 'combo', 'single'][R(3)]; s.batch = ty === 'combo' ? 'दोनों' : 'फ़िज़िकल'; s.hostel = 'ना'; s.chk = 0; s.fee = { from: '2027-01-01', plans: [{ from: '2027-01-01', type: ty, ...(aft ? { after: 1 } : {}) }], seen: paysOf(k).map(p => p.no), ...(R(2) ? { noAdm: 1 } : {}), ...(R(3) ? {} : { extra: [{ id: 'z' + n, name: 'ट्रैक सूट', amt: 700, from: '2027-01-02' }] }) }; const log = [ty + (aft ? '+महीने के बाद' : '') + (s.fee.noAdm ? '' : '+दाख़िला') + (s.fee.extra ? '+सूट' : '')];
      for (let i = 0; i < 6; i++) {
        const mine = paysOf(k).filter(p => !p.void && !seen(s, p)), ed = mine.length && R(5) < 2 && mine[R(mine.length)]; if (mine.length && !ed && R(7) === 0) { const p = mine[R(mine.length)]; p.void = 'जाँच'; log.push('हटाई ' + p.no); continue; }
        S.stack = []; if (ed) { A.rcEdit(ed.no); edits++; } else A.take(k); const f = TF(), q0 = takeCalc(tops()), step = [ed ? 'बदली ' + ed.no : 'नई'];
        if (R(4) === 0) { nwAdd({ id: 'g' + n + '_' + i, name: 'सामान ' + i, amt: 100 * (1 + R(9)) }); step.push('+सामान'); } if (R(3) === 0) { f.mn = 1 + R(4); step.push('महीने ' + f.mn); } if (R(4) === 0) { f.disc = ''; const l = takeCalc(tops()).lines; if (l.length) { const x = l[R(l.length)]; (f.ln = f.ln || {})[x.k] = { ...(f.ln[x.k] || {}), d: String(Math.min(x.price, 100 * (1 + R(3)))) }; step.push('छूट'); } }
        if (R(3)) { f.ty = 1; f.amt = String(100 * (1 + R(30))); step.push(f.amt); } f.mode = R(2) ? 'UPI' : 'नकद'; f.utr = '';
        const q = takeCalc(tops()), m = D.pays.length, o = tops(); A.takeOk(); if (D.pays.length === m && o.dw) A.takeOk(); if (D.pays.length === m) { log.push('नहीं बनी'); continue; }
        const p = D.pays[D.pays.length - 1], z = payRows(p), T0 = Object.fromEntries(z.tot.map(x => [x[0].split(',')[0], g(x[1])])), L4 = led(s), rows = z.rows.map(r => ({ v: g(r[1]), pr: g(r[3]), d: g(r[4]), l: g(r[5]) })), sum = c => rows.reduce((x, r) => x + r[c], 0), adv = T0['अग्रिम'] || 0, cov = T0['दूसरी रसीद के अग्रिम से'] || 0, oth = (T0['पहले का और बाकी'] || 0) + (T0['दाख़िला फ़ीस बाकी'] || 0), rest = T0['बाकी'] || 0; made++; if (cov) covs++; log.push(step.join(' ') + ' → ' + p.no);
        const e = []; if (sum('pr') !== q.price) e.push('दाम पन्ने से अलग'); if (rows.some(r => r.pr < r.v + r.d)) e.push('दाम दिए से कम'); if (T0['कुल फ़ीस'] !== sum('pr')) e.push('कुल फ़ीस'); if (T0['कुल जमा (Total Paid)'] !== p.amt || sum('v') + adv !== p.amt) e.push('कुल जमा'); if (sum('pr') - sum('v') - sum('d') - cov !== sum('l')) e.push('पंक्ति का बाकी'); if (!adv && rest !== sum('l') + oth) e.push('अंत का बाकी'); if (adv !== q.over) e.push('अग्रिम पन्ने से अलग'); const fut = p.it.some(x => /^\d{4}-/.test(x.k) && x.k > (aft ? FEE.addM(CUR, -1) : CUR)); if (!fut && rest !== L4.bal) e.push('खाते का बाकी ' + L4.bal); if (rest !== (adv ? rest : q.left)) e.push('पन्ने का बाकी ' + q.left); if (z.rest !== rest && !adv) e.push('rest');
        if (e.length) { bad.push([e, log.slice(), z.rows, z.tot, q.price, q.left, q.cov, q.over]); break; }
      }
    }
    S.stack = []; draw(); commit(); return { bad, made, edits, covs };
  }, [+process.env.SEED || 5, n0]);
  res.bad.forEach(b => t('काग़ज़', 0, b)); t('हर तरह की रसीद बनी', res.made > 2 * n0 && res.edits > n0 / 2 && res.covs > 0, [res.made, res.edits, res.covs]); ok += res.made - res.bad.length; const y = await a.sync(); t('मिलान साफ़', y === '||', y); t('गड़बड़ी नहीं', !a.errs.length, a.errs);
  console.log(`t16: ${ok} PASS, ${no} FAIL (${res.made} रसीदें, ${res.edits} बदली, ${res.covs} में दूसरी रसीद का अग्रिम)`); await br.close(); Q.stop(); process.exit(no ? 1 : 0);
})().catch(e => { console.log('रुका', e.stack.slice(0, 900)); process.exit(1); });
