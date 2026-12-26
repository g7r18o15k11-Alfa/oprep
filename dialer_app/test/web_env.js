/* पन्ने की जाँच का माहौल: नकली Android पुल + नकली Google (याद में)। सब नाम-नंबर नकली */
const fs = require('fs'), path = require('path'), { chromium } = require('playwright');
const FAKE = process.env.FAKE || '/mnt/project-files/papergen_app/v1.9/qa/sync/fake.js', DIST = path.join(__dirname, '../web/dist');
exports.COLS = null;
const NM = ['Ravi Kumar', 'Suman Kumari', 'Pooja Kumari', 'Amit Kumar', 'Md Arif', 'Neha Kumari', 'Vikash Yadav', 'Raju Das', 'Sonu Kumar', 'Priya Singh', 'Karan Lal', 'Anjali Roy', 'Deepak Sah', 'Rina Devi', 'Mohan Lal', 'Sweta Kumari', 'Gautam Kumar', 'Imran Alam', 'Khushi Kumari', 'Rohit Raj'];
const ago = m => Date.now() - m * 6e4;
exports.phone = [['रवि शर्मा', '+919000000101'], ['सुमन दूध वाले', '90000 00102'], ['Alok Bhai', '09000000103'], ['ज़ाकिर हुसैन बिजली मिस्त्री किशनगंज', '9000000104'], ['डॉ. फ़रहान', '9000000105'], ['Bank', '1800112211'], ['घर', '9000000106', '9000000107']].map((r, i) => ({ id: i + 1, name: r[0], nums: r.slice(1), star: 0, ph: false }));
exports.calls = [['9000000201', 3, 12, 0], ['9000000201', 3, 15, 0], ['+919000000101', 1, 40, 125], ['9000000301', 2, 70, 610], ['9876500001', 3, 95, 0], ['', 3, 130, 0], ['9000000102', 2, 1500, 44], ['9000000401', 1, 1600, 3800], ['9000000501', 6, 3000, 0], ['8000000009', 1, 5000, 30]].map(([n, t, m, d], i) => ({ n, t, at: ago(m), d, s: i % 2 + 1, c: n === '8000000009' ? 'Naya Naam' : undefined }));
exports.env = async (o = {}) => {
  const b = o.browser || await chromium.launch(), ctx = await b.newContext({ viewport: { width: o.w || 360, height: o.h || 740 }, deviceScaleFactor: o.dsf || 1, hasTouch: true, isMobile: true, timezoneId: 'Asia/Kolkata', locale: 'hi-IN' }), p = await ctx.newPage(), errs = [];
  p.on('pageerror', e => errs.push('pageerror ' + e.message)); p.on('console', m => { if (m.type() === 'error' && !/status of 404/.test(m.text())) errs.push(m.text().slice(0, 400)); });
  const cs = exports.COLS || (exports.COLS = await (async () => { const q = await b.newPage(); await q.setContent('<p>'); await q.addScriptTag({ path: DIST + '/sync.js' }); const c = await q.evaluate(() => window.ALFASync.COLS); await q.close(); return c; })());
  const F = o.F || require(FAKE)(cs.slice());
  if (!F.up) { F.up = 1; const base = F.http; F.tabsOff = []; F.media = {}; F.mt = {};
    F.G['App_Actions'] = [['Key', 'Number', 'Naam', 'Pariksha', 'Zila', 'Source', 'PehliTareekh', 'UpdatedAt', 'AppStatus', 'LastCalled'],
      ['L1', '9000000301', 'Karan Lal', 'Bihar Police SI', 'Kishanganj', 'Instagram', '24/12/2026 10:00', '', 'Naya', ''], ['L2', '9000000302', 'Shabnam', 'बिहार होमगार्ड', 'Araria', 'Website', '20/12/2026 11:00', '', 'Call kiya', '20/12/2026 12:00'], ['L3', '9000000303', 'Purana', 'SSC GD', '', 'Poster', '01/11/2026', '', 'Joined', '']];
    F.http = async (url, opt = {}) => {
      const u = new URL(url), P = decodeURIComponent(u.pathname); if (!F.online) return { status: 0 };
      if (/spreadsheets\/[^/]+$/.test(P) && (opt.method || 'GET') === 'GET') return { status: 200, json: { sheets: Object.keys(F.G).map((t, i) => ({ properties: { title: t, sheetId: i, gridProperties: { columnCount: 60, rowCount: 1000 } } })) } };
      if (/spreadsheets\/[^/]+:batchUpdate$/.test(P)) return { status: 200, json: {} };
      let m = /\/values\/'?([^'!]+)'?![A-Z]+\d+(:[A-Z]+\d*)?$/.exec(P); if (m && (opt.method || 'GET') === 'GET') return F.G[m[1]] ? { status: 200, json: { values: F.G[m[1]] } } : { status: 400, json: { error: { message: 'Unable to parse range' } } };
      m = /drive\/v3\/files\/([^/]+)$/.exec(P); if (m && u.searchParams.get('alt') === 'media') return F.D[m[1]] ? { status: 200, json: JSON.parse(F.D[m[1]].b) } : { status: 404, json: {} };
      if (/drive\/v3\/files$/.test(P) && /contains/.test(u.searchParams.get('q') || '')) return { status: 200, json: { files: Object.keys(F.D).filter(k => !F.D[k].dir && /बैकअप \d/.test(F.D[k].name)).map(k => ({ id: k, name: F.D[k].name })).sort((a, b) => b.name.localeCompare(a.name)) } };
      if (/upload\/drive/.test(P) && /alfa_bk/.test(opt.headers['Content-Type'] || opt.headers['content-type'] || '')) { const q = /files\/([^/]+)$/.exec(P), x = opt.body.split('--alfa_bk'), g = s => s.slice(s.indexOf('\r\n\r\n') + 4).trim(), k = q ? q[1] : 'b' + Object.keys(F.D).length; F.D[k] = { name: q ? F.D[k].name : JSON.parse(g(x[1])).name, b: g(x[2]) }; return { status: 200, json: { id: k } }; }
      const pq = /^'([^']+)' in parents/.exec(u.searchParams.get('q') || ''); if (/drive\/v3\/files$/.test(P) && pq) return { status: 200, json: { files: Object.keys(F.D).filter(k => (F.D[k].parents || []).includes(pq[1])).map(k => ({ id: k, modifiedTime: F.mt[k] || '1' })) } };
      const res = await base(url, opt); if (/upload\/drive/.test(P) && res.json && res.json.id) { const k = res.json.id; F.mt[k] = String(+(F.mt[k] || 0) + 1); res.json.modifiedTime = F.mt[k]; }
      return res;
    }; }
  await p.route('**/*', async r => {
    const q = r.request(), u = new URL(q.url());
    if (u.host === 'appassets.androidplatform.net') {
      if (u.pathname.startsWith('/photo/')) return r.fulfill({ status: 200, contentType: 'image/jpeg', body: Buffer.from(await p.evaluate(k => window.__ph[k] || '', u.pathname.slice(7, -4)), 'base64') });
      if (u.pathname.endsWith('/config.js')) return r.fulfill({ contentType: 'text/javascript', body: `window.ALFA_CFG=${JSON.stringify(o.cfg || { sheetId: 'TESTSTU', leadsId: 'TESTLEAD' })}` });
      const f = path.join(DIST, u.pathname.replace('/assets/www/', '')); return fs.existsSync(f) ? r.fulfill({ path: f }) : r.fulfill({ status: 404 });
    }
    if (/googleapis\.com$/.test(u.host)) { const h = q.headers(); if (q.method() === 'OPTIONS') return r.fulfill({ status: 204, headers: { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' } });
      const a = await F.http(q.url(), { method: q.method(), headers: Object.assign(h, { 'Content-Type': h['content-type'] || '' }), body: q.postData() }); return a.status ? r.fulfill({ status: a.status, headers: { 'access-control-allow-origin': '*' }, contentType: 'application/json', body: JSON.stringify(a.json || {}) }) : r.abort(); }
    return r.abort();
  });
  await p.addInitScript(o => {
    const ls = k => localStorage.getItem(k), L = window.__log = [], st = window.__st = JSON.parse(ls('__st') || 'null') || { phone: o.phone, calls: o.calls, note: {}, meta: {}, sch: {}, done: {}, blocked: [], info: Object.assign({ version: '1.0', sdk: 34, role: true, perms: true, notif: true, overlay: true, battery: true, safe: false, sims: ['Jio', 'Airtel'] }, o.info) };
    const keep = () => localStorage.setItem('__st', JSON.stringify(st)); window.__ph = {}; window.__clip = '';
    for (const k in o.kv || {}) if (ls('kv_' + k) === null) localStorage.setItem('kv_' + k, o.kv[k]);
    const key = s => { const x = String(s).replace(/\D/g, ''); return x.length >= 10 ? x.slice(-10) : x; }, cb = (id, v, ex) => setTimeout(() => window.__nb(id, JSON.stringify(Object.assign({ ok: true, v }, ex))), 5), log = (...a) => { L.push(a); return true; };
    window.Android = {
      ready() { log('ready'); }, info: () => JSON.stringify(st.info), setup(k) { log('setup', k); }, storeGet: n => ls('s_' + n) || '', storePut(n, v) { localStorage.setItem('s_' + n, v); return true; }, kvGet: k => ls('kv_' + k) || '', kvSet(k, v) { localStorage.setItem('kv_' + k, v); },
      db: () => JSON.stringify({ note: Object.values(st.note), meta: Object.values(st.meta), sch: Object.values(st.sch), done: Object.values(st.done) }),
      noteSet(n, t) { n = key(n); if (t) st.note[n] = { num: n, txt: t, at: Date.now() }; else delete st.note[n]; keep(); }, metaSet(n, c, v) { n = key(n); st.meta[n] = Object.assign({ num: n, kind: '', fav: 0, name: '' }, st.meta[n], { [c]: c === 'fav' ? +v : v, at: Date.now() }); keep(); }, schSet(n, name, at) { const tel = n; n = key(n); st.sch[n] = { num: n, tel, name, at: +at }; delete st.done[n]; keep(); }, schDel(n) { delete st.sch[key(n)]; keep(); }, doneSet(n, on) { n = key(n); if (on) st.done[n] = { num: n }; else delete st.done[n]; keep(); },
      idxPut(id, j) { window.__idx = JSON.parse(j); cb(id, 1); }, contacts(id) { cb(id, st.phone); }, thumb(id) { cb(id, ''); }, calls(id) { cb(id, st.calls); },
      saveContacts(id, j) { const a = JSON.parse(j); a.forEach(c => st.phone.push({ id: st.phone.length + 100, name: c.name, nums: c.nums, ph: false })); keep(); cb(id, a.length); }, updateContact(id, c, name, nums) { Object.assign(st.phone.find(p => String(p.id) === c), { name, nums: JSON.parse(nums) }); keep(); cb(id, 1); },
      place(n, s) { log('place', n, s); }, emergency: n => ['112', '100', '911'].includes(n), seen() { log('seen'); }, blocked(id) { cb(id, st.blocked); }, block(id, n, on) { st.blocked = st.blocked.filter(x => key(x) !== key(n)); if (on) st.blocked.push(n); keep(); cb(id, 1); },
      whatsapp: (n, t) => log('wa', n, t), telegram: n => log('tg', n), sms: (n, t) => log('sms', n, t), waVideo: n => log('wavid', n), open: u => log('open', u), upiApps: () => JSON.stringify([{ p: 'a.b', n: 'BHIM' }, { p: 'c.d', n: 'PhonePe' }]), openApp: a => log('app', a), copy(t) { window.__clip = t; log('copy', t); }, clip(id) { cb(id, window.__clip); }, speak(id) { cb(id, 'बोला हुआ'); },
      photoPut(k, b) { window.__ph[k] = b; return true; }, photoDel(k) { delete window.__ph[k]; }, pickAccount(id) { cb(id, null, { email: 'test@example.com' }); }, getToken(id, e) { cb(id, null, { token: 'T', email: e }); }, clearToken() { }, vib() { }, bars(...a) { window.__bars = a; },
    };
  }, { phone: o.phone || exports.phone, calls: o.calls || exports.calls, info: o.info, kv: Object.assign({ seen: '1' }, o.kv) });
  await p.goto('https://appassets.androidplatform.net/assets/www/index.html'); await p.waitForFunction(() => window.ALFA && window.ALFA.G.loaded, null, { timeout: 8000 }).catch(async e => { console.log('न खुला', errs); throw e; });
  return { b, ctx, p, F, errs, cs, tap: async (t, o2) => { await p.locator('#app').getByRole('button', Object.assign({ name: t }, o2)).last().click({ timeout: 4000 }); await p.waitForTimeout(60); } };
};
/** नकली छात्र शीट में */
exports.seed = (F, cs, n = 20) => { let rn = 0; for (let i = 0; i < n; i++) { const o = { key: 'k' + String(i + 1).padStart(9, '0'), roll: 'ALFA-' + String(++rn).padStart(3, '0'), name: NM[i % 20] + (i > 19 ? ' ' + i : ''), father: 'Pita ' + (i + 1), dob: 2000 + i % 8 + '-' + String(i % 12 + 1).padStart(2, '0') + '-1' + i % 9, gender: i % 3 ? 'पुरुष' : 'महिला', cat: ['OBC', 'Gen', 'EBC', 'SC'][i % 4], qual: '12वीं', mobile: '90000002' + String(i + 1).padStart(2, '0'), pmobile: '90000004' + String(i + 1).padStart(2, '0'), wa: '', addr: ['Kochadhaman, Kishanganj', 'Bahadurganj', 'Araria', 'Thakurganj'][i % 4], dist: 'Kishanganj', pin: '855107', target: ['बिहार पुलिस सिपाही', 'बिहार होमगार्ड'][i % 2], batch: 'दोनों', hostel: 'ना', date: '2026-12-01', status: i % 9 === 8 ? 'चयनित' : 'सक्रिय', form_at: '2026-12-01 10:00', source: 'जनरेटर' }; F.G['छात्र'].push(cs.map(c => o[c] || '')); if (o.roll) F.G['रोल'].push([o.key, '2026-12-01 10:00', 'जनरेटर', o.roll]); } };
/** कटे/ऊपर चढ़े/छोटे बटन */
exports.fit = p => p.evaluate(() => { const W = innerWidth, z = +getComputedStyle(document.documentElement).getPropertyValue('--z') || 1, o = [], cv = document.querySelector('.shade:last-of-type .sheet,.shade aside') || document.querySelector('#app'); if (document.documentElement.scrollWidth > W + 1) o.push('चौड़ा पन्ना'); for (const e of cv.querySelectorAll('button,input,select,textarea,h2,label,p,dd,span')) { const r = e.getBoundingClientRect(); if (!r.width || !r.height) continue; const tx = (e.getAttribute('aria-label') || e.innerText || e.name || '').slice(0, 30); let a = e, sc = 0; while ((a = a.parentElement)) { const x = getComputedStyle(a).overflowX; if (x === 'auto' || x === 'hidden' || x === 'scroll') { sc = 1; break; } } if (!sc && (r.right > W + 1 || r.left < -1)) o.push('बाहर: ' + tx); if (e.tagName === 'BUTTON' && r.height / z < 43 && e.className !== 'x') o.push('छोटा ' + Math.round(r.height / z) + ': ' + tx); if (/chip/.test(e.className) && e.scrollWidth > e.clientWidth + 1) o.push('कटा: ' + tx); if (/chip/.test(e.className) && e.scrollHeight > e.clientHeight + 2) o.push('ऊँचाई कटी: ' + tx); } return [...new Set(o)]; });
