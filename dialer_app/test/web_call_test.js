/* कॉल की लिखाई से "जाँचें" वाले मसौदे, और कॉलर ID की सेटिंग। सब नाम, नंबर, बातचीत नकली */
const E = require('./web_env.js'), fs = require('fs'); const out = process.env.OUT || '/tmp/dweb'; fs.mkdirSync(out, { recursive: true });
let bad = 0, n = 0; const ok = (c, t, x) => { n++; if (!c) { bad++; console.log('FAIL', t, x === undefined ? '' : JSON.stringify(x).slice(0, 900)); } }, eq = (t, a, b) => ok(JSON.stringify(a) === JSON.stringify(b), t, [a, b]);
const fn = (num, minAgo, nm) => { const d = new Date(Date.now() - minAgo * 6e4 + 198e5).toISOString().replace(/\D/g, '').slice(0, 14); return `Phone2_${nm || 'Naam'} (0091${num})_${d}.mp3`; }, row = (f, t) => ['01/01/2027', '10:00', 'Phone2 (call)', f, t, ''];
const T1 = '- Hello sir, mera naam Faizan Raza hai.\n- Haan boliye, kahan se?\n- Araria zila se hain sir. Bihar police sipahi ki taiyari karni hai.\n- Physical aur written dono ka batch hai, running aur padhai saath.\n- Hostel milega? hostel ki fees kitni hai?\n- Kal papa ke saath aayenge admission ke liye.';
(async () => {
  const v = await E.env({ dsf: 2, cfg: { sheetId: 'TESTSTU', leadsId: 'TESTLEAD', callsId: 'TESTCALL' } }), { p, F, errs, b } = v; E.seed(F, v.cs);
  const S = (f, x) => p.evaluate(f, x), txt = async () => { await p.waitForTimeout(90); return (await p.locator('#app').innerText()).replace(/\s+/g, ' '); }, shot = async k => { await S(() => { ALFA.S.toast = ''; ALFA.set({}); }); await p.waitForTimeout(380); await p.screenshot({ path: `${out}/${k}.png` }); eq('कुछ कटा नहीं ' + k, await E.fit(p), []); };
  const rows = num => { const h = F.G['App_Actions'][0]; return F.G['App_Actions'].filter(x => String(x[0]).split('.')[0] === '91' + num).map(r => Object.fromEntries(h.map((c, i) => [c, r[i] || '']).filter(x => x[1]))); }, sync = () => S(async () => { let e = ''; try { await ALFA.D.sync(true); } catch (x) { e = x.code || x.message; } await new Promise(r => setTimeout(r, 120)); return e; });
  const btn = (s, i = 0) => p.locator('#app button', { hasText: s }).nth(i);
  F.C = [['Date', 'Time', 'Phone', 'File', 'Transcript', 'Topics'], ...Array.from({ length: 5 }, (_, i) => row(`Phone1_2027010${i}.mp3`, 'mic')), row(fn('9876500001', 90), T1), row(fn('9000000302', 80), 'Ji main Shabnam bol rahi hoon. Coaching ki padhai kab se hai sir? Ghar Kishanganj zila mein hai. Kal papa se puch kar admission lenge.'), row(fn('9000000201', 70), T1), row(fn('9000000105', 60), 'Kal doodh le aana, ghar mein mehman hain. Theek hai, sham ko baat karte hain bhai.'), row(fn('9000000106', 50), T1), row(fn('9876500009', 60 * 24 * 9), T1)];
  await S(() => { __st.meta['9000000106'] = { num: '9000000106', kind: 'निजी', fav: 0, name: '', at: 1 }; localStorage.setItem('__st', JSON.stringify(__st)); return ALFA.D.reload('db'); });
  await S(() => ALFA.D.link()); await p.waitForTimeout(400); eq('मिलान', await sync(), ''); await sync();
  // ---- मसौदे ----
  let d = await S(() => ALFA.D.drafts().map(x => x.num).sort()); eq('मसौदे केवल नई पूछताछ और लीड के; छात्र, निजी, घरेलू बात, पुरानी कॉल नहीं', d, ['9000000302', '9876500001']);
  const q = await S(() => ALFA.D.draftOf('9876500001')); eq('निकला हुआ', [q.name, q.zila, q.who, q.aim, q.neu], ['Faizan Raza', 'अररिया', ['कॉम्बो', 'हॉस्टल'], 'सिपाही', 1]); ok(/papa/.test(q.note), 'कॉल की बात', q.note);
  eq('छुए बिना शीट में कुछ नहीं', rows('9876500001').length, 0); ok(!JSON.stringify(rows('9000000302')).includes('papa'), 'लीड में भी नहीं');
  const s2 = await S(() => ALFA.D.draftOf('9000000302')); ok(!s2.q.name && !s2.q.zila, 'जो लीड में पहले से भरा है वह नहीं बदलता', s2);
  ok(!await S(() => (ALFA.D.backData() + JSON.stringify(window.__idx)).includes('Faizan')), 'मसौदा बैकअप या कॉल के कार्ड में नहीं'); ok(!await S(() => Object.keys(localStorage).some(k => /Hello sir/.test(localStorage.getItem(k)))), 'पूरी लिखाई फ़ोन में नहीं रखी');
  const c0 = F.callN; await sync(); ok(F.callN - c0 <= 2, 'हर मिलान पर शीट बार-बार नहीं', F.callN - c0);
  await S(() => ALFA.set({ tab: 'a', seg: 'l', lf: 'chk', st: [] })); ok(/जाँचें 2/.test(await txt()), 'सूची में गिनती', (await txt()).slice(0, 300)); await shot('c1_जाँचें');
  await S(() => ALFA.set({ tab: 'r', st: [] })); ok(/जाँचें/.test(await txt()), 'हाल की सूची में निशान'); await shot('c2_हाल');
  await S(() => ALFA.go('s', { p: ALFA.D.who('9876500001'), num: '9876500001' })); ok(/नई लीड लगती है/.test(await txt()), 'व्यक्ति के पन्ने पर कार्ड', (await txt()).slice(0, 500)); await shot('c3_व्यक्ति');
  await btn('बदलें').click(); await p.waitForTimeout(250); await shot('c4_फ़ॉर्म'); ok(await S(() => [...document.querySelectorAll('.sheet .pill')].filter(e => e.textContent === 'जाँचें').length === 5 && document.querySelector('[name=name]').value === 'Faizan Raza'), 'फ़ॉर्म में हर खाने पर जाँचें'); await S(() => ALFA.set({ st: ALFA.S.st.slice(0, 1) }));
  await btn('सही है, लीड बनाएँ').click(); await p.waitForTimeout(700); await sync(); let r = rows('9876500001');
  ok(r.length === 1 && r[0].Naam === 'Faizan Raza' && r[0].Zila === 'अररिया' && r[0].Pariksha === 'सिपाही' && /किसके लिए: कॉम्बो, हॉस्टल/.test(r[0].AppNote) && r[0].Source === 'फ़ोन कॉल', 'एक छूने पर शीट में पूरी लीड', r);
  await sync(); await sync(); r = rows('9876500001'); eq('दोहरी पंक्ति या नोट नहीं', [r.length, r[0].AppNote.split('किसके लिए').length], [1, 2]); eq('वही मसौदा फिर नहीं आता', await S(() => ALFA.D.draftOf('9876500001')), null);
  eq('शीट से वापस पढ़ा', await S(() => { const l = ALFA.D.who('9876500001').lead; return [l.who, ALFA.D.leadForm('9876500001').who]; }), [['कॉम्बो', 'हॉस्टल'], ['कॉम्बो', 'हॉस्टल']]);
  await S(() => ALFA.set({ st: [] })); await S(() => ALFA.go('s', { p: ALFA.D.who('9000000302'), num: '9000000302' })); await p.locator('[aria-label="यह जानकारी हटाएँ"]').click(); await sync(); eq('हटाया तो लीड जस की तस', [await S(() => ALFA.D.draftOf('9000000302')), /papa/.test(JSON.stringify(rows('9000000302')))], [null, false]);
  // नई कॉल: वही लिखाई-शीट आगे बढ़ी; फिर पंक्तियाँ हटीं
  F.C.push(row(fn('9876500055', 2), T1.replace('Faizan Raza', 'Rehan Alam'))); await S(() => ALFA.D.callNow()); ok(await S(() => !!ALFA.D.draftOf('9876500055')), 'नई पंक्ति पढ़ी'); eq('निपटाई हुई नहीं लौटी', await S(() => ALFA.D.draftOf('9876500001')), null);
  F.C.splice(1, 3); F.C.push(row(fn('9876500056', 1), T1)); await S(() => ALFA.D.callNow()); ok(await S(() => !!ALFA.D.draftOf('9876500056')), 'शीट से पंक्तियाँ हटीं तो शुरू से पढ़ी');
  const keep = F.C; F.C = null; await S(() => ALFA.D.callNow()); await S(() => ALFA.set({ tab: 'a', seg: 'l', lf: '', st: [] })); ok(/नहीं खुली/.test(await txt()), 'शीट न खुले तो साफ़ लिखा'); F.C = keep;
  // ---- कॉलर ID ----
  const inf = async o => { await S(o => { Object.assign(__st.info, o); ALFA.G.info = JSON.parse(Android.info()); ALFA.set({ st: [], tab: 'r' }); __log.length = 0; }, o); };
  await inf({ cid: false, phone: false, role: false, overlay: true }); ok(/नोट का कार्ड अभी बंद है/.test(await txt()), 'कार्ड बंद हो तो बताया'); await shot('c8_बंद'); await S(() => ALFA.go('side')); await shot('c8b_पैनल'); await btn('कॉलर ID और कॉल का कार्ड').click(); eq('एक छूने पर कॉलर ID', await S(() => __log.filter(x => x[0] === 'setup')), [['setup', 'cid']]);
  await inf({ cid: true, phone: true, overlay: false }); await S(() => ALFA.go('side')); await btn('कॉलर ID और कॉल का कार्ड').click(); eq('फिर ओवरले', await S(() => __log.filter(x => x[0] === 'setup')), [['setup', 'overlay']]);
  await inf({ overlay: true }); ok(!/कार्ड अभी बंद|अनुमति बाकी/.test(await txt()), 'सब चालू हो तो पट्टी नहीं');
  await inf({ role: true }); await S(() => ALFA.set({ setup: 1 })); let t = await txt(); ok(/रिकॉर्ड/.test(t) && /फ़ोन का अपना डायलर चुनें/.test(t), 'हमारा डायलर डिफ़ॉल्ट हो तो चेतावनी', t.slice(0, 400)); await shot('c9_डिफ़ॉल्ट'); await inf({ role: false }); await S(() => ALFA.set({ setup: 1 })); await shot('c10_कदम'); ok(!/डायलर बनाएँ/.test(await txt()), 'डायलर बनाने को कहीं नहीं कहता'); await S(() => ALFA.set({ setup: 0 }));
  eq('ऐप के कोड में डायलर की भूमिका माँगने का रास्ता नहीं', /डायलर बनाएँ|setup\(['"]role/.test(fs.readFileSync(__dirname + '/../web/src/ui.js', 'utf8')), false);
  eq('console', errs.filter(e => !/ERR_|403/.test(e)), []); console.log(n - bad + '/' + n + ' ठीक'); await b.close(); process.exit(bad ? 1 : 0);
})().catch(e => { console.log('FAIL रुका', e); process.exit(1); });
