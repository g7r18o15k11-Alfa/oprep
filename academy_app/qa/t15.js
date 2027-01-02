// सूचियाँ शीट में (lists.js) और पते से गाँव/प्रखंड: टैब बनना, शीट से जोड़ना/मिटाना, नया मान, मिलती वर्तनी, खोया जवाब, दो फ़ोन, बिना इंटरनेट, कोच। सब नाम-पते काल्पनिक
const Q = require('./phone.js'), { chromium } = require('playwright'), { mk } = require('./t2.js'); let ok = 0, no = 0; const t = (n, c, x) => { if (c) ok++; else { no++; console.log('✗', n, x === undefined ? '' : JSON.stringify(x).slice(0, 700)); } }, eq = (n, a, b) => t(n, JSON.stringify(a) === JSON.stringify(b), [a, b]);
const OUT = process.env.SHOT || '/tmp/t15'; require('fs').mkdirSync(OUT, { recursive: true });
const AD = ['Nayabasti, Rampur, Kochadhaman, Kishanganj', 'Nayabasti Rampur Kochadhaman Kishanganj Bihar', 'Ward no. 7, Sonapur, Purani Hat, Kishanganj, Bihar', 'Sonapur Tola, Terhagachh, Kishanganj Bihar', 'Maina ITI/ Phulbari chowk/ Kishanganj/ Bihar', 'Kishanganj', '', 'नयागाँव, वार्ड न. 3, बहादुरगंज, किशनगंज', 'Add-Lalbag ward no-02 Panchayat-Rampur', 'Devpur, Baisa, Purnia', 'Belwari . Belwari hat . Kishanganj. bihar. 855117', 'S/O post Chandpur Kishanganj Bihar-855101', 'Kelabari, Pothia, Kishanganj', 'Harinagar,Thakurganj Kishanganj'];
const WANT = [['Nayabasti', 'कोचाधामन'], ['Nayabasti', 'कोचाधामन'], ['Sonapur', ''], ['Sonapur Tola', 'टेढ़ागाछ'], ['Phulbari Chowk', ''], ['', ''], ['', ''], ['नयागाँव', 'बहादुरगंज'], ['Lalbag', ''], ['Devpur', ''], ['Belwari', ''], ['Chandpur', ''], ['Kelabari', 'पोठिया'], ['Harinagar', 'ठाकुरगंज']];
(async () => {
  await Q.serve(); const br = await chromium.launch(), F = Q.fake(); mk(F);
  const H = F.G['छात्र'][0], ia = H.indexOf('addr'), ik = H.indexOf('key'); F.G['छात्र'].slice(1).forEach((r, i) => { r[ia] = AD[i]; });
  const K = F.G['छात्र'].slice(1).map(r => r[ik]), CFG = { sheetId: 'TEST', ver: 'qa' }; let n = 0; const h0 = F.http; F.http = (u, o) => { if (/%E0%A4%B8%E0%A5%82%E0%A4%9A|सूच/.test(u + ((o || {}).body || ''))) n++; return h0(u, o); };
  const open = async (o = {}) => { const a = await Q.phone(br, F, { time: '2027-01-08T10:30:00+05:30', vp: { width: 360, height: 800 }, dsf: 2, cfg: CFG, ...o }); eq('मिलान', await a.login(), '||'); return a; };
  const col = h => { const g = F.G['सूचियाँ'], i = g[0].indexOf(h); return g.slice(1).map(r => r[i] || '').filter(Boolean); }, put = (h, r, v) => { const g = F.G['सूचियाँ'], i = g[0].indexOf(h); while (g.length <= r) g.push([]); while (g[r].length <= i) g[r].push(''); g[r][i] = v; }, late = a => a.p.clock.fastForward(6 * 60 * 1000), shot = async (a, s) => { await a.p.waitForTimeout(300); await a.p.screenshot({ path: `${OUT}/${s}.png` }); };
  const a = await open(); eq('पते से गाँव और प्रखंड', await a.ev(K => K.map(k => [by(k).vil, by(k).blk]), K), WANT); t('अंदाज़े का निशान', await a.ev(k => by(k).vg === 1, K[0]));
  eq('टैब के खाने', F.G['सूचियाँ'][0], ['परीक्षा', 'योग्यता', 'ज़िला', 'प्रखंड', 'पंचायत', 'गाँव', 'ख़र्च की मद']); eq('मदें', col('ख़र्च की मद'), await a.ev(() => HEADS)); t('परीक्षाएँ', (await a.ev(() => TG)).every(x => col('परीक्षा').includes(x)));
  eq('गाँव हर नाम एक बार', col('गाँव').slice().sort(), [...new Set(WANT.map(x => x[0]).filter(Boolean))].sort());
  const g0 = JSON.stringify(F.G['सूचियाँ']); n = 0; eq('दोबारा मिलान', await a.sync(), '||'); eq('बेकार माँग नहीं', n, 0); await late(a); await a.sync(); eq('कुछ दोबारा नहीं जुड़ा', JSON.stringify(F.G['सूचियाँ']), g0);
  // शीट में हाथ से जोड़ना, क्रम बदलना, मिटाना
  const L0 = col('ख़र्च की मद').length; put('ख़र्च की मद', L0 + 1, 'मैदान का किराया'); put('योग्यता', 4, 'आईटीआई'); put('गाँव', col('गाँव').length + 1, 'Rajbari'); put('ख़र्च की मद', 1, ''); await late(a); eq('मिलान', await a.sync(), '||');
  await a.ev(() => { S.stack = []; A.spend(); }); let tx = await a.ev(() => document.querySelector('#ph').innerText); t('शीट में जोड़ी मद दिखी', tx.includes('मैदान का किराया'), tx); t('मिटाई मद हटी', !tx.split('\n').includes(await a.ev(() => HEADS[0])), tx); t('वेतन और निजी निकासी हमेशा', tx.includes('निजी निकासी')); await shot(a, 'kharch');
  await a.ev(k => { S.stack = []; A.stu(k); A.pfe(k + '~vil'); }, K[2]); await a.p.waitForTimeout(200); tx = await a.ev(() => document.querySelector('.mnu') ? document.querySelector('.mnu').innerText : document.querySelector('#ph').innerText); t('गाँव के मेन्यू में शीट वाला नाम', tx.includes('Rajbari'), tx); await shot(a, 'gaon');
  // हाथ से लिखा गाँव पक्का, पता उसे नहीं बदलता; नया गाँव शीट में
  await a.ev(k => { A.close(); S.stack = []; setF(k, 'vil', 'Haripur'); commit(); }, K[2]); await a.sync(); await a.sync(); eq('हाथ का गाँव', await a.ev(k => [by(k).vil, by(k).vg], K[2]), ['Haripur', 0]); t('नया गाँव शीट में', col('गाँव').includes('Haripur'));
  await a.ev(k => { setF(k, 'addr', 'Kahin Aur, Kishanganj'); commit(); }, K[2]); await a.sync(); eq('पता बदला, गाँव वही', await a.ev(k => by(k).vil, K[2]), 'Haripur');
  await a.ev(k => { setF(k, 'addr', 'Madhopur, Pothia, Kishanganj'); commit(); }, K[8]); await a.sync(); eq('अंदाज़ा नए पते से', await a.ev(k => [by(k).vil, by(k).blk], K[8]), ['Madhopur', 'पोठिया']);
  await a.ev(k => { S.stack = []; A.stu(k); }, K[0]); await shot(a, 'chhatra'); t('पन्ने पर "पते से"', (await a.ev(() => document.querySelector('#ph').innerText)).includes('पते से'));
  // मिलती वर्तनी दोबारा नहीं
  const v0 = col('गाँव').length; await a.ev(k => { setF(k, 'vil', 'Hari pur'); commit(); }, K[3]); await a.sync(); eq('मिलती वर्तनी से सूची नहीं बढ़ी', col('गाँव').length, v0);
  eq('LT.add मिलता नाम लौटाए', await a.ev(() => LT.add('vil', 'HARIPUR')), 'Haripur');
  // खोया जवाब: लिख गया पर फ़ोन को पता नहीं
  await a.ev(() => LT.add('head', 'मरम्मत का सामान')); F.lose = 1; await a.sync(); await a.sync(); eq('खोए जवाब के बाद एक बार', col('ख़र्च की मद').filter(x => x === 'मरम्मत का सामान').length, 1);
  // दूसरा फ़ोन, बिना इंटरनेट
  const b = await open(); t('दूसरे फ़ोन पर मद', (await b.ev(() => heads())).includes('मरम्मत का सामान')); await b.ev(() => { window.offline = true; LT.add('vil', 'Offline Gaon'); }); await b.sync(); t('बिना इंटरनेट मेन्यू में', await b.ev(() => LT.get('vil').includes('Offline Gaon'))); t('शीट में अभी नहीं', !col('गाँव').includes('Offline Gaon')); await b.ev(() => { window.offline = false; }); eq('मिलान', await b.sync(), '||'); eq('अब शीट में एक बार', col('गाँव').filter(x => x === 'Offline Gaon').length, 1);
  // टैब मिट जाए, खाना हट जाए
  delete F.G['सूचियाँ']; await late(a); await a.sync(); t('मिटा टैब फिर बना', !!F.G['सूचियाँ'] && col('गाँव').includes('Haripur'));
  F.G['सूचियाँ'].forEach(r => r.unshift('निदेशक का अपना खाना')); await late(a); await a.sync(); eq('खाने खिसके तो भी सही', F.G['सूचियाँ'][0].filter(x => x === 'गाँव').length, 1);
  await a.ev(() => { S.coach = 1; }); n = 0; await late(a); await a.ev(() => LT.sync()); eq('कोच में शीट नहीं छूता', n, 0); await a.ev(() => { S.coach = 0; });
  t('जाति सूची में नहीं', !JSON.stringify(F.G['सूचियाँ']).includes('OBC')); eq('कोई गड़बड़ी नहीं', a.errs.concat(b.errs).filter(x => !/net|ERR_/.test(x)), []);
  console.log(`${ok} PASS, ${no} FAIL`); await br.close(); Q.stop();
})().catch(e => { console.log('रुका', e.stack); process.exit(1); });
