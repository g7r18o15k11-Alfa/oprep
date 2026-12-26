const E = require('./web_env.js'), fs = require('fs'); const out = process.env.OUT || '/tmp/dweb'; fs.mkdirSync(out, { recursive: true });
let bad = 0, n = 0; const ok = (c, t, x) => { n++; if (!c) { bad++; console.log('FAIL', t, x === undefined ? '' : JSON.stringify(x).slice(0, 400)); } };
(async () => {
  let v = await E.env(), { p, F, tap, errs } = v; E.seed(F, v.cs);
  const S = f => p.evaluate(f), txt = async () => { await p.waitForTimeout(70); return p.locator('#app').innerText(); }, log = () => S(() => window.__log.map(x => x.slice()).pop()), nav = t => p.locator('nav button', { hasText: t }).click();
  // ---- जुड़ना ----
  await nav('अकादमी'); await tap('छात्र', { exact: true }); ok(/साझा छात्र-सूची से जोड़िए/.test(await txt()), 'जोड़ने का बटन');
  await tap('Google खाता जोड़ें'); await p.waitForFunction(() => ALFA.D.linked() && !ALFA.S.busy, null, { timeout: 9000 }).catch(() => 0); await p.waitForTimeout(500);
  ok(await S(() => ALFA.D.Y.list.length === 20), 'शीट से 20 छात्र', await S(() => [ALFA.D.Y.list.length, ALFA.D.Y.st.err, ALFA.S.toast])); ok(await S(() => ALFA.G.leads.length === 3), 'पूछताछ आई', await S(() => ALFA.G.leadErr));
  ok(Object.values(F.D).some(d => /बैकअप 20/.test(d.name)), 'बैकअप बना', await S(() => ALFA.G.back)); ok(await S(() => window.__idx.length > 30 && window.__idx.every(r => r.num && r.name && !JSON.stringify(r).includes('OBC'))), 'कॉल का सूचकांक, श्रेणी नहीं');
  await tap(/^पूछताछ/); ok(/Karan Lal/.test(await txt()) && !/Purana/.test(await txt()), 'खुली पूछताछ');
  // ---- हाल की ----
  await nav('हाल की'); let t = await txt(); ok(/Ravi Kumar \(2\)/.test(t), 'छूटी कॉल जुड़ी', t.slice(0, 300)); ok(/छिपा हुआ नंबर/.test(t), 'छिपा नंबर');
  await tap('जवाब दें'); await p.keyboard.press('Escape'); await S(() => window.alfaBack());
  await p.locator('button', { hasText: 'जवाब दें' }).first().click(); ok(/को WhatsApp जवाब/.test(await txt()), 'जवाब बॉक्स'); await tap('WhatsApp में खोलें'); ok((await log())[0] === 'wa', 'जवाब WhatsApp', await log());
  // ---- व्यक्ति ----
  await p.locator('.row', { hasText: 'Ravi Kumar' }).first().click(); t = await txt(); for (const k of ['कॉल', 'WhatsApp', 'Telegram', 'SMS', 'वीडियो', 'शेड्यूल', 'UPI', 'पसंदीदा', 'ब्लॉक']) ok(t.includes(k), 'विकल्प ' + k);
  await tap('कॉल', { exact: true }); ok((await log()).join() === 'place,9000000201,1', 'SIM 1 से कॉल', await log());
  await p.locator('.row', { hasText: 'Ravi Kumar' }).first().click(); await tap('SIM 2', { exact: true }); await tap('पसंदीदा'); await tap('Telegram'); ok((await log())[0] === 'tg', 'Telegram');
  // नोट
  await p.locator('.nb').last().click(); await p.waitForTimeout(80); await p.keyboard.type('सोमवार को आएँगे'); await tap('सहेजें', { exact: true }); ok(await S(() => /सोमवार को आएँगे/.test(__st.note['9000000201'].txt)), 'नोट', await S(() => __st.note)); 
  await p.locator('.nb').last().click(); await S(() => window.alfaBack()); ok(await S(() => __st.note['9000000201'].txt.split('\n').length === 1), 'बिना लिखे नोट नहीं बदला', await S(() => __st.note));
  await p.locator('.nb').last().click(); await tap('बोलकर लिखें'); await tap('सहेजें', { exact: true }); ok(await S(() => /बोला हुआ/.test(__st.note['9000000201'].txt)), 'बोलकर नोट');
  // शेड्यूल
  await tap('शेड्यूल', { exact: true }); await p.locator('.sheet .g3 .chip').nth(1).click(); await tap('शेड्यूल करें'); ok(await S(() => __st.sch['9000000201'].at > Date.now()), 'शेड्यूल बना'); ok(/शेड्यूल: कल/.test(await txt()), 'शेड्यूल दिखा', (await txt()).slice(-300));
  await S(() => window.alfaBack()); ok(await S(() => ALFA.S.st.length === 0), 'पीछे से बंद'); ok(/Ravi\b/.test(await txt()), 'पसंदीदा पंक्ति');
  // ब्लॉक
  await p.locator('.row', { hasText: 'डॉ' }).first().click().catch(() => 0); await nav('कॉन्टैक्ट').catch(() => 0);
  await p.fill('#q', 'farhan'); await p.waitForTimeout(80); ok(/फ़रहान/.test(await txt()), 'farhan से फ़रहान'); await p.locator('.row', { hasText: 'फ़रहान' }).click(); await tap('ब्लॉक', { exact: true }); ok(await S(() => __st.blocked.length === 1), 'ब्लॉक'); await tap('ब्लॉक हटाएँ'); ok(await S(() => __st.blocked.length === 0), 'ब्लॉक हटा');
  await tap('बदलें', { exact: true }); await p.locator('.sheet input').first().fill('डॉ. फ़रहान आलम'); await tap('सहेजें', { exact: true }); await p.waitForTimeout(150); ok(await S(() => __st.phone.some(c => c.name === 'डॉ. फ़रहान आलम')), 'कॉन्टैक्ट बदला'); await S(() => ALFA.set({ st: [] }));
  for (const [q, w] of [['रवि', 'Ravi Kumar'], ['sharma', 'रवि शर्मा'], ['zakir', 'ज़ाकिर'], ['पूजा', 'Pooja'], ['9000000204', 'Amit']]) { await p.fill('#q', q); await p.waitForTimeout(60); ok((await txt()).includes(w), 'खोज ' + q, (await txt()).slice(0, 200)); } await p.fill('#q', '');
  // ---- कीपैड ----
  await nav('कीपैड'); const pad = async s => { for (const c of s) await p.locator('button', { has: p.locator('span.num', { hasText: new RegExp('^' + c + '$') }) }).first().click(); };
  await pad('7284'); await p.waitForTimeout(80); ok(/Ravi Kumar/.test(await txt()) && /रवि शर्मा/.test(await txt()), 'T9 रवि', (await txt()).slice(0, 200)); await S(() => ALFA.set({ dial: '' }));
  await pad('112'); ok(/आपातकालीन नंबर/.test(await txt()), '112'); await tap('अभी कॉल करें'); ok((await log()).join() === 'place,112,0', '112 कॉल', await log());
  await pad('9000000999'); await tap('SIM 2 से कॉल'); ok((await log()).join() === 'place,9000000999,2', 'SIM 2 कॉल', await log());
  // ---- दाख़िला ----
  await nav('अकादमी'); await tap(/^पूछताछ/); await tap('दाख़िला करें'); t = await p.locator('[name=mobile]').inputValue(); ok(/^900000030/.test(t), 'पूछताछ से नंबर भरा', t);
  await p.locator('[name=name]').fill('Karan Lal'); await p.locator('[name=mobile]').fill('9000000301'); await tap(/^सहेजें/); ok(/बाकी:/.test(await txt()), 'अधूरा फ़ॉर्म रुका');
  for (const [k, x] of Object.entries({ father: 'Mohan Lal', addr: 'Pothia', dist: 'Kishanganj', pin: '855107', pmobile: '9000000466', dob: '2004-05-06', date: '2026-12-26' })) await p.locator(`[name=${k}]`).fill(x);
  for (const [k, x] of Object.entries({ gender: 'पुरुष', cat: 'OBC', qual: '12वीं', target: 'बिहार पुलिस दरोगा', batch: 'दोनों', hostel: 'ना' })) await p.locator(`[name=${k}]`).selectOption(x);
  await tap(/^सहेजें/); await p.waitForFunction(() => /ALFA-\d+/.test(document.querySelector('.sheet')?.innerText || '') && !ALFA.S.busy, null, { timeout: 9000 }).catch(() => 0); t = await p.locator('.sheet').innerText(); ok(/दाख़िला हो गया/.test(t) && /ALFA-02\d/.test(t), 'दाख़िला, रोल', t); ok(F.G['छात्र'].length === 22, 'शीट में पंक्ति', F.G['छात्र'].length);
  await tap('नमस्ते और पता'); ok(/नमस्ते Karan Lal जी/.test((await log())[2]), 'स्वागत संदेश', await log()); await tap('ठीक है'); await tap(/^पूछताछ/); ok(!/Karan Lal/.test(await txt()), 'दाख़िले के बाद पूछताछ से हटा');
  // दोहरा नंबर
  await tap('छात्र', { exact: true }); await tap('नया फ़ॉर्म'); for (const [k, x] of Object.entries({ name: 'Alag Naam', father: 'X Y', addr: 'A', dist: 'B', pin: '855107', mobile: '9000000202', pmobile: '9000000467', dob: '2004-05-06' })) await p.locator(`[name=${k}]`).fill(x);
  for (const [k, x] of Object.entries({ gender: 'पुरुष', cat: 'OBC', qual: '12वीं', target: 'SSC GD', batch: 'दोनों', hostel: 'ना' })) await p.locator(`[name=${k}]`).selectOption(x); await tap(/^सहेजें/); ok(/पहले से इनका है/.test(await txt()), 'दोहरे नंबर का सवाल', (await txt()).slice(-300)); await tap('नंबर बदलें'); await p.locator('[name=mobile]').fill('9000000299'); await tap(/^सहेजें/); await p.waitForTimeout(700); ok(F.G['छात्र'].length === 23, 'अलग छात्र', F.G['छात्र'].length);
  // फ़ोटो
  await S(() => ALFA.go('rec', { k: 'k000000002' })); const [fc] = await Promise.all([p.waitForEvent('filechooser'), tap('फ़ोटो बदलें')]); const im = await p.evaluate(() => { const c = document.createElement('canvas'); c.width = 900; c.height = 700; const g = c.getContext('2d'); g.fillStyle = '#268'; g.fillRect(0, 0, 900, 700); g.fillStyle = '#fb8'; g.fillRect(350, 150, 200, 300); return c.toDataURL('image/jpeg').split(',')[1]; }); await fc.setFiles({ name: 'a.jpg', mimeType: 'image/jpeg', buffer: Buffer.from(im, 'base64') }); await p.waitForTimeout(300); await tap('यही रखें'); await p.waitForTimeout(3500); ok(await S(() => !!ALFA.G.ph['k000000002'] && !!__ph['k000000002']), 'फ़ोटो लगी'); ok(F.G['छात्र'][2][v.cs.indexOf('photo')], 'फ़ोटो Drive में');
  // स्थिति, नियम, औज़ार
  await p.locator('.sheet select').selectOption('चयनित'); await S(() => ALFA.go('tool', { k: 'sel' })); ok(/Suman Kumari/.test(await txt()), 'चयनित सूची');
  await S(() => ALFA.go('tool', { k: 'age' })); await tap('नई भर्ती का नियम भरें'); const li = p.locator('.sheet input'); await li.nth(0).fill('होमगार्ड'); await li.nth(1).fill('2026-01-01'); await li.nth(2).fill('19'); await li.nth(3).fill('40'); await tap('सहेजें', { exact: true }); ok(/छात्र भर सकते हैं/.test(await txt()), 'आयु नियम', (await txt()).slice(-300));
  for (const k of ['bd', 'vil', 'ret', 'wk']) { await S(`ALFA.go('tool',{k:'${k}'})`); await p.waitForTimeout(40); ok(await p.locator('.sheet').count(), 'औज़ार ' + k); }
  // ग्रुप वीडियो
  await S(() => ALFA.go('grp', { sel: {}, q: '' })); await p.locator('.sheet .sc button').nth(0).click(); await p.locator('.sheet .sc button').nth(3).click(); await tap(/लोगों को लिंक भेजें/); await S(() => { __clip = 'जुड़िए https://meet.google.com/abc-defg-hij?x=1'; }); await tap('लिंक चिपकाएँ'); await p.locator('.sheet .wa').first().click(); ok(/abc-defg-hij/.test((await log())[2]), 'Meet लिंक गया', await log());
  // भाषा, थीम
  await S(() => ALFA.set({ st: [] })); await tap('साइड पैनल खोलें'); await tap('English'); t = await txt(); ok(!/[\u0900-\u097f]/.test((await p.locator('aside').innerText()).replace(/हिंदी|ALFA फ़ोन/g, '')), 'साइड पैनल पूरा English', (await p.locator('aside').innerText()).match(/.*[\u0900-\u097f].*/g)); await S(() => ALFA.set({ st: [] }));
  await nav('Recent'); ok(/Missed/.test(await txt()), 'English हाल की'); await tap('Open side panel'); await tap('हिंदी'); await S(() => ALFA.set({ st: [] }));
  // बैकअप से वापसी
  await S(() => { __st.note = {}; __st.phone = __st.phone.slice(0, 2); }); const L = Object.keys(F.D).filter(k => /बैकअप 20/.test(F.D[k].name)); await S(() => ALFA.D.backup(1).catch(e => e.message)); ok(Object.keys(F.D).filter(k => /बैकअप 20/.test(F.D[k].name)).length === 1, 'दिन की एक ही फ़ाइल', L);
  // रोजनामचा: टैब न हो तो चुप, हो तो केवल छात्र/पूछताछ की कॉल
  F.G['रोजनामचा'] = [['id', 'समय', 'ऐप', 'प्रकार', 'key', 'नंबर', 'नाम', 'विवरण', 'रकम', 'अवधि', 'नोट', 'बदला']]; await S(() => { localStorage.setItem('kv_diary0', '1000'); return ALFA.D.sync(true).catch(e => e.message); }); const dr = F.G['रोजनामचा'].slice(1); ok(dr.length >= 4 && dr.every(r => /^90000002|^90000003|^90000004/.test(r[5])), 'रोजनामचा केवल अकादमी के नंबर', dr.map(r => r[5])); await S(() => ALFA.D.sync(true).catch(e => e.message)); ok(F.G['रोजनामचा'].length === dr.length + 1, 'रोजनामचा दोहरा नहीं');
  F.G['फ़ीस_सार'] = [['key', 'बाकी', 'अगली तारीख़', 'हिसाब_कब'], ['k000000001', '1500', '2026-12-20', '']]; await S(() => ALFA.D.sync(true).catch(e => e.message)); ok(await S(() => /1,500 बाकी/.test(ALFA.D.feeT(ALFA.D.Y.list.find(x => x.key === 'k000000001')))), 'फ़ीस पढ़ी'); ok(await S(() => ALFA.D.today().some(r => /फ़ीस/.test(r.why) || r.k === '9000000401')), 'आज में फ़ीस');
  // बाहर से खुलना
  for (const [a, w] of [['reply', 'जवाब'], ['rem', 'शेड्यूल'], ['vid', 'वीडियो'], ['save', 'कॉन्टैक्ट'], ['note', 'नोट'], ['bday', 'जन्मदिन']]) { await S(`window.alfaIntent({act:'${a}',num:'9876500001'})`); await p.waitForTimeout(80); ok((await p.locator('.sheet').last().innerText()).includes(w), 'intent ' + a); } await S(`window.alfaIntent({act:'dial',num:'+91 98765-00001'})`); await p.waitForTimeout(60); ok(await S(() => ALFA.S.dial === '+919876500001' && ALFA.S.tab === 'k'), 'intent dial');
  // इंटरनेट नहीं
  F.online = false; const m0 = await S(() => ALFA.D.sync(true).then(() => 'ok', e => e.code)); ok(m0 === 'OFFLINE', 'ऑफ़लाइन', m0); F.online = true;
  // दोबारा खुलना
  await p.reload(); await p.waitForFunction(() => window.ALFA && ALFA.G.loaded); ok(await S(() => ALFA.D.Y.list.length === 22 && ALFA.D.linked()), 'दोबारा खोलने पर सूची', await S(() => ALFA.D.Y.list.length));
  ok(!errs.filter(x => !/ERR_FAILED/.test(x)).length, 'console', errs); await v.ctx.close();
  // ---- हर पन्ना, हर रूप में: कटना/छोटा बटन ----
  for (const [w, h] of [[360, 740], [390, 952]]) for (const [lang, look] of [['hi', '0,1,1'], ['en', '5,0,2'], ['hi', '3,0,2'], ['en', '1,1,0']]) {
    const F2 = undefined, e = await E.env({ browser: v.b, w, h, F: F2, kv: { lang, look } }); E.seed(e.F, e.cs); const q = e.p; await q.evaluate(() => ALFA.D.link().catch(x => x.message)); await q.evaluate(() => { Android.noteSet('9000000201', 'पहली पंक्ति\nदूसरी\nतीसरी\nचौथी\nपाँचवीं\nछठी'); Android.schSet('9000000201', 'Ravi Kumar', String(Date.now() + 864e5)); Android.metaSet('9000000201', 'fav', '1'); ALFA.D.readDb(); });
    const P = "ALFA.D.who('9000000201')", V = { recent: "set({st:[],tab:'r'})", list: "set({tab:'c'})", pad: "set({tab:'k',dial:'728'})", emg: "set({dial:'112'})", today: "set({tab:'a',seg:'t'})", leads: "set({seg:'l'})", stu: "set({seg:'s'})", person: `go('s',{p:${P},num:'9000000201'})`, multi: "go('s',{p:ALFA.D.who('9000000106'),num:'9000000106'})", reply: `go('m',{p:${P},num:'9000000201'})`, rem: `go('rem',{p:${P},d:'',h:''})`, note: `go('note',{p:${P},t:'नोट',pos:0})`, edit: `go('edit',{p:${P},name:'A',nums:['9000000201']})`, sch: "go('sch')", vid: `go('vid',{p:${P},num:'9000000201'})`, grp: "go('grp',{sel:{},q:''})", grp2: "go('grp',{sel:{'9000000201':1},go:1,link:'',sent:{}})", upi: "go('upi',{num:'9000000201'})", rec: "go('rec',{k:'k000000001'})", adm: "go('adm',{f:{date:'2026-12-26'},bad:1})", nw: "go('new',{k:'k000000001'})", dup: "go('dup',{f:{name:'Alag'},hits:ALFA.D.Y.list.slice(0,2),cb(){}})", age: "go('tool',{k:'age'})", bd: "go('tool',{k:'bd'})", vil: "go('tool',{k:'vil'})", wk: "go('tool',{k:'wk'})", rule: "go('rule',{r:{rx:{}},i:-1})", tpl: "go('tpl')", tple: "go('tpl',{e:'tpl_w1',v:'x'})", blk: "go('blk')", ask: "go('ask',{t:'क?',s:'ख',y:'हाँ',f(){}})", bak: "go('bak')", imp: "go('imp')", side: "go('side')", setup: "set({st:[],setup:1})" };
    for (const k in V) { await q.evaluate(`ALFA.${V[k]}`); await q.waitForTimeout(k === 'bak' ? 250 : 60); const f = await E.fit(q); ok(!f.length, `${w} ${lang} ${look} ${k}`, f); await q.waitForTimeout(160); await q.screenshot({ path: `${out}/${w}_${lang}_${look.replace(/,/g, '')}_${k}.png` });
      if (lang === 'en' && !['note', 'ask', 'side'].includes(k)) { const h2 = (await q.evaluate(() => { const c = (document.querySelector('.shade .sheet,.shade aside') || document.querySelector('#app')).cloneNode(true); c.querySelectorAll('.nt,.nm,.av,[style*=ellipsis]').forEach(e => e.remove()); return c.innerText + [...c.querySelectorAll('[placeholder],[aria-label]')].map(e => (e.placeholder || '') + ' ' + (e.getAttribute('aria-label') || '')).join('\n'); })).replace(/हिंदी or English|\{नाम\}|\{लिंक\}/g, '').match(/.*[\u0900-\u097f].*/g); ok(!h2, 'English में हिंदी ' + k, h2); } }
    ok(!e.errs.length, 'console ' + w + lang, e.errs); await e.ctx.close();
  }
  await v.b.close(); console.log(`${n - bad}/${n} ठीक`); process.exit(bad ? 1 : 0);
})().catch(e => { console.log('रुका', e.stack.slice(0, 900)); process.exit(2); });
