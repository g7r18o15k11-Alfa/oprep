/* 1.2.1: बटन रंगे हुए, चिह्न सहित, हर थीम में पढ़ने लायक (4.5:1), 320×640 पर एक नज़र में; "ऐप के बारे में" */
const E = require('./web_env.js'); let n = 0, bad = 0; const ok = (c, t, x) => { n++; if (!c) { bad++; console.log('FAIL', t, x === undefined ? '' : JSON.stringify(x).slice(0, 700)); } };
const SEL = '.mini,.kd,.ft,.ft b,.tt,.chip,.key,.nav button,.seg button,.vl';
/** हर बटन के अक्षर और उसकी पृष्ठभूमि के हर रंग का फ़र्क़; सबसे कम वाला */
const low = p => p.evaluate(sel => {
  const px = s => { const m = s.match(/[\d.]+/g).map(Number); return [m[0], m[1], m[2], m[3] === undefined ? 1 : m[3]]; }, over = (a, b) => [0, 1, 2].map(i => a[i] * a[3] + b[i] * (1 - a[3])).concat(1);
  const L = c => { const f = c.slice(0, 3).map(v => (v /= 255) <= .03928 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4); return .2126 * f[0] + .7152 * f[1] + .0722 * f[2]; }, K = (a, b) => { a = L(a); b = L(b); return (Math.max(a, b) + .05) / (Math.min(a, b) + .05); };
  const base = e => { for (; e; e = e.parentElement) { const c = px(getComputedStyle(e).backgroundColor); if (c[3] === 1) return c; } return [255, 255, 255, 1]; };
  const out = []; for (const e of document.querySelectorAll(sel)) { const s = getComputedStyle(e), r = e.getBoundingClientRect(); if (!r.width || !e.textContent.trim() || s.opacity < .9 || e.disabled) continue; const b = base(e), st = (s.backgroundImage.match(/rgba?\([^)]*\)/g) || ['rgba(0,0,0,0)']).map(x => over(px(x), b)); out.push([+Math.min(...st.map(x => K(px(s.color), x))).toFixed(2), e.className, e.textContent.trim().slice(0, 24)]); }
  return out.sort((a, b) => a[0] - b[0]).slice(0, 4);
}, SEL);
(async () => {
  for (const [w, h, sizes] of [[360, 740, [1]], [320, 640, [1]], [390, 800, [2]]]) {
    const v = await E.env({ dsf: 1, w, h }), { p } = v; E.seed(v.F, v.cs); const S = (f, x) => p.evaluate(f, x);
    await S(() => ALFA.D.link()); await p.waitForTimeout(400); await S(() => ALFA.D.sync(true)); await S(() => ALFA.go('s', { p: ALFA.D.who('9876500001') })); await p.waitForTimeout(400);
    const u = await S(() => { const q = s => [...document.querySelectorAll('.sheet ' + s)], bg = e => getComputedStyle(e).backgroundColor, s = document.querySelector('.sheet'); return { kd: q('.kd').map(e => [e.textContent, !!e.querySelector('svg')]), mi: q('.mini').map(e => [e.textContent, bg(e), !!e.querySelector('svg')]), over: s.scrollHeight - s.clientHeight }; });
    ok(u.kd.length === 5 && u.kd.every(x => x[1]) && u.kd.map(x => x[0]).join() === 'लीड,नया छात्र,अभिभावक,सप्लायर,निजी', 'लीड और चार पहचान-बटन, चिह्न सहित, उसी क्रम में', u.kd);
    ok(u.mi.map(x => x[0]).join() === 'वीडियो,नोट,शेड्यूल,इतिहास,पसंदीदा,तस्वीर,नाम सहेजें,कॉपी,UPI,शेयर,लॉग हटाएँ,ब्लॉक' && u.mi.every(x => x[2]) && new Set(u.mi.map(x => x[1])).size === 11 && u.mi[11][1] === 'rgb(197, 40, 31)', 'बारह बटन, अलग रंग (हटाना और ब्लॉक दोनों लाल)', u.mi);
    ok(u.over <= 1, `अनजान नंबर का पन्ना ${w}×${h} पर बिना खिसकाए पूरा`, u.over);
    if (w !== 320) for (let th = 0; th < 6; th++) for (const d of [0, 1]) for (const z of sizes) {
      await S(([a, b, c]) => { ALFA.set({ st: [] }); ALFA.S.look = [a, b, c]; ALFA.look(); ALFA.set({}); }, [th, d, z]);
      for (const [k, f] of [['अनजान', () => ALFA.go('s', { p: ALFA.D.who('9876500001') })], ['लीड', () => ALFA.go('s', { p: ALFA.D.who('9000000304') })], ['हाल', () => ALFA.set({ st: [], tab: 'r' })], ['कीपैड', () => ALFA.set({ st: [], tab: 'k' })], ['छात्र', () => ALFA.set({ st: [], tab: 'a', seg: 's' })], ['पूछताछ', () => ALFA.set({ st: [], tab: 'a', seg: 'l' })], ['पैनल', () => ALFA.go('side', {})], ['नोट', () => ALFA.go('note', { p: ALFA.D.who('9000000101'), t: 'x', pos: 1 })], ['शेड्यूल', () => ALFA.go('rem', { p: ALFA.D.who('9000000101'), d: '', h: '' })]]) {
        await S(f); await p.waitForTimeout(40); const l = await low(p); ok(l.length && l[0][0] >= 4.5, `पढ़ने लायक: थीम ${th} ${d ? 'गहरा' : 'हल्का'} आकार ${z} ${k}`, l); await S(() => ALFA.set({ st: [] }));
      }
    }
    // "ऐप के बारे में": पन्ना निजी config से; न हो तब भी संस्करण दिखे और ऐप न गिरे
    await S(() => ALFA.go('side', {})); await p.waitForTimeout(400); const t = await S(() => document.querySelector('aside').innerText), ver = await S(() => JSON.parse(Android.info()).version); ok(t.includes('ऐप के बारे में') && t.split(ver).length > 2, 'साइड पैनल में पंक्ति, और संस्करण दो जगह', [ver, t.slice(0, 80)]);
    await S(() => { window.__ab = 0; window.ALFAAbout = { open: () => { window.__ab++; } }; }); await p.locator('aside .row', { hasText: 'ऐप के बारे में' }).click(); ok(await S(() => window.__ab) === 1, 'पंक्ति छूने पर पन्ना खुला');
    ok(!v.errs.length, 'कोई JS ग़लती नहीं', v.errs.slice(0, 3)); await v.b.close();
  }
  console.log(`${n - bad}/${n} ठीक`); process.exit(bad ? 1 : 0);
})();
