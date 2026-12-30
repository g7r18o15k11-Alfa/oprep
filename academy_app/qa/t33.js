// 1.2.0: निजी पन्नों (टू-डू, नोटबुक, डायरी, पासवर्ड) का दरवाज़ा; खाता बदलते समय लीड के बिना भेजे बदलाव; दूसरा खाता सीधे कोच रूप में
const Q = require('./phone.js'), { chromium } = require('playwright'), { mk } = require('./t2.js'); let ok = 0, no = 0; const t = (n, c, x) => { if (c) ok++; else { no++; console.log('✗', n, x === undefined ? '' : JSON.stringify(x).slice(0, 700)); } }, eq = (n, a, b) => t(n, JSON.stringify(a) === JSON.stringify(b), a);
const OUT = process.env.SHOT || '/tmp/t33'; require('fs').mkdirSync(OUT, { recursive: true });
const pic = (p, n) => p.p.waitForTimeout(280).then(() => p.p.screenshot({ path: `${OUT}/${n}.png` }));
const inj = has => { window.GATE = []; window.OPENED = []; window.Android.mineGate = on => { GATE.push(on); return has; }; window.Android.mineOpen = r => { OPENED.push(r); return GATE[GATE.length - 1] === true; }; };
const cfg = { sheetId: 'TEST', ver: 'qa' }, time = '2027-01-08T10:30:00+05:30', vp = { width: 360, height: 800 };
(async () => {
  await Q.serve(); const br = await chromium.launch(), F = Q.fake(); mk(F);
  const go = async (o, has) => { const a = await Q.phone(br, F, { time, vp, dsf: 2, ...o, cfg: { ...cfg, ...(o || {}).cfg } }); await a.p.addInitScript(inj, has); await a.p.reload(); await a.p.waitForSelector('.lgn,main'); return a; }, side = a => a.ev(() => { S.stack = []; A.side(); draw(); return $('.side').innerText; });
  const a = await go({}, true); eq('खाता चुनने से पहले दरवाज़ा बंद', await a.ev(() => GATE), [false]); await a.login(); eq('मालिक का खाता: खुला, एक ही बार कहा', await a.ev(() => { draw(); draw(); return GATE; }), [false, true]);
  let r = await side(a); t('चारों बटन', ['टू-डू', 'नोटबुक', 'मेरी डायरी', 'पासवर्ड'].every(x => r.includes(x)), r); await a.p.locator('.mine').scrollIntoViewIfNeeded(); await pic(a, '1-पैनल');
  await a.p.locator('.mine .chip', { hasText: 'मेरी डायरी' }).click(); eq('एक टैप में सही पन्ना', await a.ev(() => [OPENED, S.stack.length]), [['/diary'], 0]);
  await a.a('mine', '/settings'); await a.a('mine', 'x'); eq('सूची से बाहर कुछ नहीं', await a.ev(() => OPENED.length), 1);
  for (const [m, w, h] of [[[0, 0], 320, 640], [[1, 1], 320, 640], [[1, 0], 360, 800], [[0, 1], 360, 800]]) { await a.p.setViewportSize({ width: w, height: h }); await a.ev(m => { S.stack = []; S.en = m[0]; S.dark = m[1]; A.side(); draw(); document.querySelector('.mine').scrollIntoView(); }, m); await pic(a, `2-${w}-${m}`); eq(`${w} ${m}: कुछ कटा या बाहर नहीं`, await a.ev(() => [...document.querySelectorAll('.side *')].filter(e => { const b = e.getBoundingClientRect(); return b.width && b.right > innerWidth + 1; }).length + [...document.querySelectorAll('.mine .chip')].filter(e => e.scrollWidth > e.clientWidth + 1).length), 0); }
  await a.ev(() => { S.en = 0; S.dark = 0; }); await a.p.setViewportSize(vp);
  // कोच रूप
  await a.ev(() => { S.stack = []; }); await a.a('coachOn'); await a.ev(() => { S.f.pin = '4321'; }); await a.a('pinOk'); await a.p.waitForTimeout(300); eq('कोच रूप: उसी पल बंद', await a.ev(() => [S.coach, GATE[GATE.length - 1], MINE.on()]), [1, false, false]); r = await side(a); t('पैनल में नाम तक नहीं', !/टू-डू|नोटबुक|डायरी|पासवर्ड/.test(r), r); await a.a('mine', '/pm'); eq('कोच रूप से नहीं खुलता', await a.ev(() => OPENED.length), 1);
  await a.ev(() => { S.stack = []; A.coachOff(); S.f.pin = '4321'; }); await a.a('pinOk'); await a.p.waitForTimeout(300); eq('निदेशक रूप: फिर खुला', await a.ev(() => [S.coach, GATE[GATE.length - 1], MINE.on()]), [0, true, true]);
  t('निजी पन्नों का कुछ फ़ोन की प्रति या शीट में नहीं', !(await a.ev(() => JSON.stringify(localStorage))).includes('/pm') && !JSON.stringify(F.G).includes('/pm'));
  // PIN लगा फ़ोन, दूसरा खाता
  await a.ev(() => { window.Android.pickAccount = k => setTimeout(() => window.__nb(k, JSON.stringify({ ok: true, email: 'coach@example.com' })), 5); S.stack = []; }); await a.a('signin'); await a.p.waitForTimeout(300); eq('PIN वाला फ़ोन भी दूसरे खाते पर कोच रूप में', await a.ev(() => [!!S.pin, S.coach, OWNER(), GATE[GATE.length - 1]]), [true, 1, false, false]);
  await a.ev(() => { A.coachOff(); S.f.pin = '4321'; }); await a.a('pinOk'); await a.p.waitForTimeout(200); eq('PIN डालने पर भी निजी पन्ने नहीं', await a.ev(() => [OWNER(), MINE.on(), GATE[GATE.length - 1]]), [false, false, false]);
  // ये पन्ने जिस APK में न हों
  const b = await go({}, false); await b.login(); r = await side(b); t('APK में न हों तो बटन भी नहीं', !/टू-डू|नोटबुक|पासवर्ड/.test(r), r); await b.a('mine', '/pm'); eq('और न खुलते हैं', await b.ev(() => OPENED.length), 0);
  t('पन्ने की ग़लती नहीं', !a.errs.concat(b.errs).length, a.errs.concat(b.errs)); console.log(`t33: ${ok} PASS, ${no} FAIL`); await br.close(); Q.stop(); process.exit(no ? 1 : 0);
})().catch(e => { console.log(e); process.exit(1); });
