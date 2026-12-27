// v1.0.4 का तर्क, दो फ़ोन और नकली शीट: कई मद वाली रसीद, रसीद हटाना, छात्र मिटाना/लौटाना, किसी भी दिन की हाज़िरी
const Q = require('./phone.js'), { chromium } = require('playwright'), { mk, seed } = require('./t2.js'); let ok = 0, no = 0;
const eq = (n, g, w) => { if (JSON.stringify(g) === JSON.stringify(w)) ok++; else { no++; console.log('✗', n, '\n   मिला', JSON.stringify(g), '\n   चाहिए', JSON.stringify(w)); } };
const part = async (n, f) => { try { await f(); } catch (e) { no++; console.log('✗ रुका:', n, String(e.stack).slice(0, 500)); } };
const K = i => 'STUKEY' + (1000 + i);
(async () => {
  await Q.serve(); const br = await chromium.launch(), F = Q.fake(); mk(F); const o = { time: '2027-01-08T10:30:00+05:30' }, a = await Q.phone(br, F, o), b = await Q.phone(br, F, { time: '2027-01-08T10:31:00+05:30' });
  await a.login(); await seed(a); await a.sync(); await b.login(); const both = async () => { for (const x of [a, b, a, b]) await x.sync(); }, clean = async n => { for (const p of [a, b]) eq(n + ': जाँच साफ़', await p.ev(() => audit().bad), []); };
  const bal = (p, k) => p.ev(k => { const l = led(by(k)); return [l.bal, l.adv]; }, k);
  await part('कई मद', async () => {
    await a.ev(k => { const s = by(k); s.chk = 0; s.fee = { from: '2027-01-01', noAdm: 1, open: 3100, plans: [{ from: '2027-01-01', type: 'single' }], extra: [{ id: 'g1', date: '2027-01-08', name: 'स्किपिंग रोप', amt: 150 }] }; commit(); }, K(4)); await both(); const b0 = await bal(a, K(4));
    const no0 = await a.ev(k => { const s = by(k), l = led(s), it = FEE.split(l.ch, 2650); D.pays.push({ id: uid('pay:'), no: 'R-' + S.next, key: k, date: T, time: D.NOW, amt: 2650, mode: 'UPI', utr: '', it: it.it }); const p = D.pays[D.pays.length - 1]; p.rc = rcSnap(p); commit(); draw(); return p.no; }, K(4)); await both();
    for (const p of [a, b]) { eq('बाकी', await bal(p, K(4)), [b0[0] - 2650, 0]); eq('रसीद के मद', await p.ev(n => rcptD(D.pays.find(p => p.no === n)).rows.map(r => r.slice(0, 2)), no0), await a.ev(n => rcptD(D.pays.find(p => p.no === n)).rows.map(r => r.slice(0, 2)), no0)); }
    console.log(JSON.stringify(await b.ev(n => { const r = rcptD(D.pays.find(p => p.no === n)); return [r.rows, r.bal, r.next]; }, no0))); await clean('मद');
    await b.a('voidOk', no0 + '~छात्र कम पैसे दे रहा है'); await both(); for (const p of [a, b]) eq('हटाने पर फिर बाकी', await bal(p, K(4)), b0); eq('नंबर दोबारा नहीं', await a.ev(n => 'R-' + S.next !== n, no0), true); await clean('रसीद हटी');
  });
  await part('छात्र मिटाना', async () => {
    const k = K(5), n0 = await a.ev(() => [D.S.length, act().length, D.pays.length]); await a.a('stuDelOk', k); await both();
    for (const p of [a, b]) eq('मिटा', await p.ev(k => [D.S.length, act().length, D.pays.length, !!by(k), by(k).status, D.gone.map(s => s.key)], k), [n0[0] - 1, n0[1] - 1, n0[2], true, 'छोड़ा', [k]]); await clean('मिटा');
    await b.a('stuBack', k); await both(); for (const p of [a, b]) eq('लौटा', await p.ev(k => [D.S.length, act().length, by(k).status, D.gone.length], k), [n0[0], n0[1], 'सक्रिय', 0]); await clean('लौटा');
  });
  await part('किसी भी दिन की हाज़िरी', async () => {
    const k = K(6), d = '2027-01-05', n0 = F.G['हाज़िरी'].length; await a.a('ses', 'm'); await a.a('attDay', d); const was = await a.ev(([k, d]) => !!ATT.day(d).m[k], [k, d]); await a.a('mkSet', k + '~' + (was ? 0 : 1)); await both();
    for (const p of [a, b]) eq('पुराने दिन की', await p.ev(([k, d]) => !!ATT.day(d).m[k], [k, d]), !was); eq('शीट में एक ही पंक्ति', F.G['हाज़िरी'].length - n0, 1); eq('तारीख़ सही', F.G['हाज़िरी'][n0][1], d);
    await a.a('mkSet', k + '~' + (was ? 1 : 0)); await both(); for (const p of [a, b]) eq('वापस', await p.ev(([k, d]) => !!ATT.day(d).m[k], [k, d]), was); eq('रोजनामचे में लिखा', F.G['रोजनामचा'].filter(r => /हाज़िरी बाद में बदली/.test(JSON.stringify(r))).length, 2);
    await a.a('attDay', '2027-01-20'); eq('आगे का दिन नहीं', await a.ev(() => aD()), d); await a.a('attDay', '2027-01-08'); await a.a('ses', 'e'); await a.a('mkSet', k + '~1'); await both(); eq('शाम का सत्र शुरू होने से पहले भी', await b.ev(k => !!ATT.day(T).e[k], k), true); await clean('हाज़िरी');
  });
  eq('कोई त्रुटि नहीं', [a.errs, b.errs], [[], []]); console.log(ok + ' PASS, ' + no + ' FAIL'); await br.close(); Q.stop();
})();
