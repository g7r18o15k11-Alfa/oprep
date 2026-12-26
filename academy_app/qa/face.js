// चेहरे से हाज़िरी: दो छात्रों की फ़ोटो (फ़ाइलें FA, FB), कैमरे में पहले वाले का चेहरा (y4m). पहचान सही की हो, दूसरे की नहीं
const Q = require('./phone.js'), { chromium } = require('playwright'), { mk } = require('./t2.js'), fs = require('fs');
(async () => {
  await Q.serve(); const br = await chromium.launch({ args: ['--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream', '--use-file-for-fake-video-capture=' + process.env.CAM] }), F = Q.fake(); mk(F);
  const a = await Q.phone(br, F, { time: '2027-01-09T05:50:00+05:30' }); await a.login(); const im = [process.env.FA, process.env.FB].map(f => 'data:image/jpeg;base64,' + fs.readFileSync(f).toString('base64'));
  await a.ev(([x, y]) => { PH.add('STUKEY1001', x); PH.add('STUKEY1002', y); commit(); }, im); await a.a('scan'); const t0 = Date.now(); await a.p.waitForFunction(() => D.att.m.STUKEY1001 || D.att.m.STUKEY1002, null, { timeout: 80000 }).catch(() => 0);
  await a.p.waitForTimeout(1500); await a.p.screenshot({ path: '/tmp/face.png' }); const r = await a.ev(() => [!!D.att.m.STUKEY1001, !!D.att.m.STUKEY1002, FACE.n()]); console.log(r[0] && !r[1] && r[2] === 2 ? 'PASS' : 'FAIL', r, Math.round((Date.now() - t0) / 1000) + ' s', a.errs); process.exit();
})();
