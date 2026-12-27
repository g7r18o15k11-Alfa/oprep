// SMS भेजने की अनुमति के बिना वाली APK (info.sms = false): हर SMS रास्ता फ़ोन के SMS ऐप में लिखा हुआ खुले, अपने-आप कुछ न जाए
const Q = require('./phone.js'), { chromium } = require('playwright'), { mk, seed } = require('./t2.js'); let ok = 0, no = 0; const t = (n, c, x) => { if (c) ok++; else { no++; console.log('✗', n, x === undefined ? '' : JSON.stringify(x).slice(0, 500)); } };
const K = i => 'STUKEY' + (1000 + i);
(async () => {
  await Q.serve(); const br = await chromium.launch(), F = Q.fake(); mk(F); const a = await Q.phone(br, F, { time: '2027-01-08T10:30:00+05:30', vp: { width: 360, height: 640 } }); let r;
  await a.ev(() => localStorage.setItem('qa_nosms', '1')); await a.p.reload(); await a.p.waitForFunction(() => typeof A !== 'undefined' && document.querySelector('.lgn,main')); await a.login(); await seed(a); await a.sync();
  t('पहचाना कि अनुमति नहीं', await a.ev(() => smsHand())); await a.ev(() => { window.asked = []; const q = N.ask; N.ask = (m, ...x) => { asked.push(m); return q(m, ...x); }; });
  // बकाया
  await a.a('remind'); await a.a('mch', 'sms'); const sel = await a.ev(() => tops().sel.map(k => [k, numOf(by(k), 'stu')])); t('बटन पर "SMS से भेजें"', /SMS से भेजें/.test(await a.ev(() => document.querySelector('.sheet').innerText))); await a.p.screenshot({ path: '/tmp/s7a.png' });
  await a.a('dueGo'); t('एक-एक वाली क़तार', await a.ev(() => tops().t) === 'queue'); r = await a.ev(() => document.querySelector('.sheet').innerText); t('केवल SMS का बटन', /SMS ऐप खोलें/.test(r) && !/WhatsApp खोलें/.test(r), r); await a.p.screenshot({ path: '/tmp/s7b.png' });
  await a.a('qGo', 'SMS'); t('SMS ऐप सही नंबर और संदेश से', a.sms.length === 1 && a.sms[0][0] === 'app' && a.sms[0][1] === sel[0][1] && /फ़ीस/.test(a.sms[0][2]) && !/[{}]/.test(a.sms[0][2]), a.sms); t('उसी पर "SMS भेजा", अगला आया', await a.ev(k => S.rem[k] && S.rem[k].c === 'SMS' && tops().i === 1, sel[0][0]));
  a.smsFail = 1; await a.a('qGo', 'SMS'); t('SMS ऐप न खुले तो भेजा नहीं गिना', await a.ev(k => tops().i === 1 && !(S.rem[k] && S.rem[k].d === T), sel[1][0])); a.smsFail = 0;
  // अनुपस्थिति, स्वागत, बैच के लिंक
  await a.ev(() => { S.stack = []; }); r = await a.ev(() => untold('m').length); await a.a('absent', 'm'); let n = a.sms.length; await a.a('qGo', 'SMS'); t('अनुपस्थिति: SMS ऐप', a.sms.length === n + 1 && a.sms[n][0] === 'app' && /क्लास में नहीं आए/.test(a.sms[n][2]) && await a.ev(() => untold('m').length) === r - 1, a.sms.slice(n));
  await a.ev(() => { S.stack = []; }); await a.a('welcome', K(1)); await a.a('mch', 'sms'); n = a.sms.length; await a.a('welGo'); t('स्वागत: SMS ऐप, "चला गया" नहीं कहा', a.sms.length === n + 1 && a.sms[n][0] === 'app' && !/चला गया/.test(await a.ev(() => document.body.innerText)), a.sms.slice(n));
  await a.ev(() => { S.stack = []; }); await a.a('bulk'); await a.a('bulkGo', 'sms'); n = a.sms.length; await a.a('qGo', 'SMS'); t('बैच को लिंक: SMS ऐप', a.sms.length === n + 1 && /https:/.test(a.sms[n][2]), a.sms.slice(n));
  t('अनुमति कभी नहीं माँगी, ख़ुद SMS नहीं भेजा', !(await a.ev(() => asked.some(m => m === 'askSms' || m === 'sendSms')))); await a.ev(() => { S.stack = []; S.en = 1; draw(); }); await a.a('remind'); await a.a('mch', 'sms'); await a.a('dueGo'); t('English में भी', /Open the SMS app/.test(await a.ev(() => document.querySelector('.sheet').innerText)));
  t('कोई गड़बड़ी नहीं', !a.errs.length, a.errs); console.log(`${ok} PASS, ${no} FAIL`); await br.close(); Q.stop();
})();
