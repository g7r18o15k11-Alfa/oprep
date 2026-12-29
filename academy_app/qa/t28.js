// दाख़िला फ़ीस किसी एंट्री को न रोके: अभी, बाद में, पुराना छात्र; दाख़िला, हॉस्टल, कॉम्बो, "फ़ीस लेना", ALFA फ़ोन
const Q = require('./phone.js'), { chromium } = require('playwright'), { mk } = require('./t2.js'), PIC = process.env.PIC; let ok = 0, no = 0; const eq = (n, a, b) => JSON.stringify(a) === JSON.stringify(b) ? ok++ : (no++, console.log('✗', n, JSON.stringify([a, b]))), t = (n, c, x) => c ? ok++ : (no++, console.log('✗', n, JSON.stringify(x)));
(async () => {
  await Q.serve(); const br = await chromium.launch(); let mob = 9123400000;
  const phone = async (day, F) => { const a = await Q.phone(br, F, { time: day + 'T10:30:00+05:30', vp: { width: 360, height: 800 }, ...(PIC ? { dsf: 2 } : {}) }); await a.login(); return a; };
  for (const [day, jan] of [['2026-12-29', 0], ['2027-01-12', 1]]) {
    const F = Q.fake(); mk(F); const a = await phone(day, F), P = a.p, txt = () => a.ev(() => $('#ph').innerText.replace(/\s+/g, ' ')), tap = s => P.locator(s).last().click(), pick = v => tap(`.afp [data-a="afSet|${v}"]`);
    const pic = async n => { if (!PIC) return; await a.ev(() => document.querySelectorAll('.sb').forEach(e => { e.scrollTop = 9999; })); await P.waitForTimeout(3400); await P.screenshot({ path: `${PIC}/${jan ? 'jan' : 'dec'}-${n}.png` }); };
    const form = async (b, x = {}) => { const m = String(++mob); await a.ev(([b, m, x]) => { S.stack = []; A.adm(); A.admS('1'); Object.assign(S.f, { name: 'नमूना ' + m.slice(-3), mobile: m, target: 'SSC GD', ...x }); A.admBt(b); draw(); }, [b, m, x]); return m; };
    const res = m => a.ev(m => { const s = D.S.find(x => x.mobile === m); if (!s) return null; const l = led(s), p = paysOf(s.key).filter(x => !x.void), z = p.length ? payRows(p[p.length - 1]) : null; return { bal: l.bal, due: l.ch.filter(c => c.left).map(c => [c.k, c.left]), hold: l.hold, paid: l.paid, no: s.fee.noAdm || 0, adm: z ? (z.tot.find(x => /दाख़िला फ़ीस बाकी/.test(x[0])) || [])[1] || '' : '', oth: z ? !!z.tot.find(x => /पहले का और बाकी/.test(x[0])) : false, rows: z ? z.rows.map(r => r[0] + ' ' + r[1]) : [] }; }, m);
    const D1 = jan ? '2027-01' : '2027-01';
    for (const [b, fee] of [['हॉस्टल', 5000], ['दोनों', jan ? 1500 : 1200], ['पढ़ाई', 1000], ['फ़िज़िकल', 1000]]) {
      const T0 = `${day} ${b}: `;
      /* बाद में: छूते ही महीने की फ़ीस सामने, रसीद उसी की, ₹1,000 बकाया में */
      let m = await form(b); t(T0 + 'तीन बटन', await a.ev(() => document.querySelectorAll('.afp button').length) === 3); await pick('later'); { const x = await txt(); t(T0 + 'महीने की फ़ीस सामने', x.includes('दाख़िला और ₹' + fee.toLocaleString('en-IN') + ' की रसीद'), x.slice(-300)); t(T0 + 'बाद में लिखा', /दाख़िला फ़ीस, बाद में ₹1,000/.test(x), x.slice(-400)); }
      if (b === 'हॉस्टल') await pic('later'); await tap('[data-a^="admPay"]'); let r = await res(m); eq(T0 + 'बाद में', r && [r.due, r.paid, r.no, r.adm, r.oth, r.rows.length], [[['adm', 1000]], fee, 0, '₹1,000', false, 1]); if (b === 'हॉस्टल' && PIC) { await a.ev(() => { const p = D.pays[D.pays.length - 1]; S.stack = []; open('rcpt', { k: p.no }); }); await pic('receipt'); }
      /* × दबाकर रक़म हाथ से: निदेशक वाला मामला */
      m = await form(b); await tap('[data-a="tkX|adm"]'); await P.fill('#f_amt', ''); await P.type('#f_amt', String(fee)); eq(T0 + '× बाद में गिना', await a.ev(() => S.f.af), 'later'); await tap('[data-a^="admPay"]'); r = await res(m); eq(T0 + '× और हाथ की रक़म', r && [r.due, r.paid], [[['adm', 1000]], fee]);
      /* पहले रक़म, फिर बाद में */
      m = await form(b); await P.fill('#f_amt', String(fee)); await pick('later'); await tap('[data-a^="admPay"]'); r = await res(m); eq(T0 + 'रक़म पहले, बाद में बाद को', r && [r.due, r.paid], [[['adm', 1000]], fee]);
      m = await form(b); await P.fill('#f_amt', String(fee)); await pick('old'); eq(T0 + 'रक़म पहले, फिर पुराना: रक़म वही', await a.ev(() => takeCalc(tops()).amt), fee); await pick(''); eq(T0 + 'वापस अभी: रक़म वही', await a.ev(() => { const q = takeCalc(tops()); return [q.amt, q.lines.find(l => l.k === 'adm').v]; }), [fee, 1000]);
      /* दो महीने की रक़म */
      m = await form(b); await pick('later'); await P.fill('#f_amt', String(fee * 2 + 300)); { const x = await a.ev(() => [document.querySelectorAll('#ivl .iv').length, ($('#ivm') || { hidden: true }).hidden, document.activeElement.id]); eq(T0 + 'लिखते ही महीने जुड़े, कीबोर्ड वहीं', x, [1, true, 'f_amt']); } await tap('[data-a^="admPay"]'); r = await res(m); eq(T0 + 'दो महीने + कुछ', r && [r.due, r.paid, Object.values(r.hold).reduce((x, y) => x + y, 0)], [[['adm', 1000]], fee * 2 + 300, jan ? fee + 300 : fee * 2 + 300]);
      /* आधी दाख़िला फ़ीस */
      m = await form(b); if (!jan) await a.a('tkMon'); await P.fill('[data-h="adm"][data-g="v"]', '500'); await tap('[data-a^="admPay"]'); r = await res(m); eq(T0 + 'आधी', r && [r.due, r.paid], [[['adm', 500]], fee + 500]);
      /* पुराना छात्र, फ़ीस बिना: एक बटन, अगला फ़ॉर्म */
      const old = b === 'दोनों' ? 1200 : fee; m = await form(b); await pick('old'); if (b === 'हॉस्टल') await pic('old'); { const x = await txt(); t(T0 + 'पुराना: दाख़िला पंक्ति नहीं', !/एक ही बार/.test(x.slice(x.indexOf('दाख़िला फ़ीस')))); }
      await tap(jan ? '[data-a^="admLater"]' : '[data-a^="admPay"]'); r = await res(m); eq(T0 + 'पुराना, बिना रसीद', r && [r.due, r.paid, r.no], [jan ? [['2027-01', old]] : [], 0, 1]); eq(T0 + 'अगला फ़ॉर्म, पुराना छात्र याद', await a.ev(() => [tops().t, S.f.af, S.f.name || '']), ['adm', 'old', '']);
      /* पुराना छात्र, महीने की फ़ीस के साथ, पुरानी तारीख़ */
      m = await form(b, { date: '2026-05-10' }); if (!jan) await a.a('tkMon'); t(T0 + 'पुराना दाम', (await txt()).includes('दाख़िला और ₹' + old.toLocaleString('en-IN') + ' की रसीद')); await tap('[data-a^="admPay"]'); r = await res(m); eq(T0 + 'पुराना + फ़ीस', r && [r.due, r.paid, r.adm, r.no], [[], old, '', 1]); eq(T0 + 'दाख़िले की तारीख़ वही', await a.ev(m => D.S.find(x => x.mobile === m).date, m), '2026-05-10');
      /* वापस "अभी" */
      m = await form(b); await pick(''); eq(T0 + 'नया छात्र', await a.ev(() => [S.f.af, S.oldS]), ['', 0]); await tap('[data-a^="admPay"]'); r = await res(m); eq(T0 + 'अभी', r && [r.due, r.paid, r.no], [[], jan ? fee + 1000 : 1000, 0]);
    }
    /* रक़म मिटाई: रास्ता नहीं रुकता */
    { const m = await form('पढ़ाई'); await P.fill('#f_amt', ''); t('बटन बताता है', (await txt()).includes('दाख़िला, फ़ीस बाद में')); await tap('[data-a^="admPay"]'); const r = await res(m); eq('बिना रक़म दाख़िला', r && [r.paid, r.due[0]], [0, ['adm', 1000]]); }
    /* आने पर शुरू (कोई महीना नहीं): फिर भी नहीं रुकता */
    { const m = await form('पढ़ाई'); await a.ev(() => { S.f.st = 'wait'; admRe(); draw(); }); await pick('later'); await P.fill('#f_amt', '1500'); t('वाक्य', (await txt()).includes('₹1,000 हटाई हुई मद में लगे'), (await txt()).slice(-300)); await tap('[data-a^="admPay"]'); const r = await res(m); eq('आने पर शुरू', r && [r.paid, r.bal], [1500, 0]); }
    /* होमगार्ड एकमुश्त: पैकेज में शामिल, बटन नहीं */
    { await form('पढ़ाई', { target: 'बिहार होमगार्ड' }); await a.a('admPl', 'hg'); eq('होमगार्ड: बटन नहीं', await a.ev(() => document.querySelectorAll('.afp').length), 0); }
    /* "फ़ीस लेना" पन्ना, ALFA फ़ोन के रास्ते */
    { const m = await form('दोनों'); await tap('[data-a^="admLater"]'); const k = await a.ev(m => D.S.find(x => x.mobile === m).key, m), go = () => a.ev(k => { S.stack = []; let y = k; Android.feeKey = () => { const v = y; y = null; return v; }; window.Android = Android; alfaFee(); }, k).catch(() => a.ev(k => { S.stack = []; A.take(k); }, k)), f = jan ? 1500 : 1200;
      await go(); eq('फ़ीस का पन्ना', await a.ev(() => [tops().t, document.querySelectorAll('.afp button').length]), ['take', 3]); await pick('later'); await pic('take'); t('महीना सामने', (await txt()).includes(rs(f) + ' की रसीद काटें')); await tap('[data-a^="takeOk"]'); let r = await res(m); eq('बाद में', [r.due, r.paid], [[['adm', 1000]], f]);
      await go(); await tap('[data-a^="takeOk"]'); r = await res(m); eq('बाकी दाख़िला फ़ीस बाद में ली', [r.due, r.paid], [[], f + 1000]); }
    { const m = await form('पढ़ाई'); await tap('[data-a^="admLater"]'); const k = await a.ev(m => D.S.find(x => x.mobile === m).key, m); await a.ev(k => { S.stack = []; A.take(k); }, k); await pick('old'); let r = await res(m); eq('फ़ीस के पन्ने से पुराना छात्र', [r.due.filter(x => x[0] === 'adm'), r.no], [[], 1]); eq('लगाएँ से वापस', await a.ev(() => { A.tkAdm(); return takeCalc(tops()).lines.some(l => l.price === 1000 && l.k === 'x:adm'); }), true); await a.ev(() => { S.stack = []; }); }
    /* बैच और फ़ीस का पन्ना; पहले दी रक़म महीने में गिनी जाए */
    { const m = await form('पढ़ाई'); await P.fill('#f_amt', '700'); await tap('[data-a^="admPay"]'); const k = await a.ev(m => D.S.find(x => x.mobile === m).key, m); await a.ev(k => { S.stack = []; A.planCh(k); }, k); await pic('plan'); await tap('[data-a^="plNo"]'); const r = await res(m); eq('बैच पन्ने से हटाई, पैसा बचा', [r.paid, r.bal], [700, jan ? 300 : 0]); }
    /* ड्राफ़्ट, चौड़ाई */
    { await form('हॉस्टल'); await pick('later'); await a.ev(() => { S.stack = []; draw(); }); await a.ev(() => { A.drGo('adm'); }); eq('ड्राफ़्ट में याद', await a.ev(() => [S.f.af, takeCalc(tops()).amt]), ['later', 5000]); for (const [z, en] of [[0, 0], [2, 0], [2, 1]]) eq('चौड़ाई ' + z + en, await a.ev(([z, en]) => { S.sz = z; S.en = en; draw(); const e = document.querySelector('.sb'), p = document.querySelector('.afp'); const r = [e.scrollWidth <= e.clientWidth, p.scrollWidth <= p.clientWidth]; S.sz = 0; S.en = 0; draw(); return r; }, [z, en]), [true, true]); }
    await a.ev(() => commit()); eq('मिलान', await a.sync(), '||'); eq('त्रुटि', a.errs, []);
  }
  console.log('t28:', ok, 'PASS,', no, 'FAIL'); await br.close(); Q.stop();
})().catch(e => { console.log('रुका', ok, no, e.stack.slice(0, 900)); process.exit(1); });
function rs(n) { return '₹' + n.toLocaleString('en-IN'); }
