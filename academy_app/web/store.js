/* फ़ोन की क्षमताएँ (N), असली डेटा का ढाँचा (DEMO की जगह, वही आकार) और फ़ोटो का भंडार (PH)। app.js से पहले लोड होता है। */
'use strict';
const CFG = window.ALFA_CFG || {}, AN = window.Android;
const p2 = n => String(n).padStart(2, '0'), today = () => { const d = new Date(); return d.getFullYear() + '-' + p2(d.getMonth() + 1) + '-' + p2(d.getDate()); }, hhmm = () => { const d = new Date(); return p2(d.getHours()) + ':' + p2(d.getMinutes()); };
const isoT = (d, t) => d + 'T' + (t || '00:00') + ':00+05:30', nowT = () => ALFASync.ist(Date.now()), uidT = { t: 0 }, uid = p => p + (uidT.t = Math.max(Date.now(), uidT.t + 1)).toString(36) + Math.floor(Math.random() * 46656).toString(36).padStart(3, '0');
const START = '2027-01-01';                                               // फ़ीस का नया हिसाब यहाँ से; इससे पहले आए छात्रों का पुराना बकाया निदेशक पक्का करते हैं

/* ---------- खोल से बात ---------- */
const N = (() => {
  const wait = {}; let id = 0; window.__nb = (k, j) => { const f = wait[k]; if (f) { delete wait[k]; f(JSON.parse(j)); } };
  const ask = (m, ...a) => new Promise(ok => { if (!AN || !AN[m]) return ok({ ok: false, code: 'NOAPP' }); const k = 'c' + (++id) + '_' + Date.now().toString(36); wait[k] = ok; try { AN[m](k, ...a); } catch (e) { delete wait[k]; ok({ ok: false, code: 'ERROR', msg: String(e) }); } });
  const run = (m, ...a) => { try { return AN && AN[m] ? AN[m](...a) : undefined; } catch (e) { } };
  /** दोनों प्रतियाँ न खुलें तो "ख़ाली" मानकर नया शुरू नहीं करना: BAD दर्ज, और फिर शीट से पूरा */
  const bad = [], get = (k, d) => { const s = AN ? AN.storeGet(k) : localStorage.getItem('aca_' + k); if (s === '!BAD') { bad.push(k); return d; } if (s == null) return d; try { return JSON.parse(s); } catch (e) { bad.push(k); return d; } };
  const put = (k, v) => { const s = v == null ? null : JSON.stringify(v), r = AN ? AN.storePut(k, s) : (s == null ? localStorage.removeItem('aca_' + k) : localStorage.setItem('aca_' + k, s), true); if (r === false) N.full = 1; return r; };
  const keys = p => (AN ? AN.storeKeys(p) || '' : Object.keys(localStorage).filter(k => k.startsWith('aca_' + p)).map(k => k.slice(4)).join(',')).split(',').filter(Boolean);
  return { ask, run, get, put, keys, bad, info: (() => { try { return JSON.parse(run('info') || '{}'); } catch (e) { return {}; } })(), online: () => AN ? !!run('isOnline') : navigator.onLine };
})();

/* ---------- मालिक का ताला ----------
 * लीड्स, QR की हाल की सूची, "मेरे ऐप" और "Work with Claude" केवल निदेशक के अपने Google खाते पर। निजी config में ईमेल नहीं, उसका SHA-256 (CFG.owner: एक या कई)।
 * निशान न हो, खाता मेल न खाए या कोच रूप हो: न पन्ना बनता है, न शीट पढ़ी जाती है। असली ताला Google की अनुमति है; यह उसके ऊपर दूसरा है */
const SHA = (() => {
  const K = [], H0 = []; for (let n = 2; K.length < 64; n++) { let p = 1; for (let i = 2; i * i <= n; i++) if (n % i === 0) { p = 0; break; } if (p) { const f = x => ((x - Math.floor(x)) * 4294967296) | 0; if (H0.length < 8) H0.push(f(Math.sqrt(n))); K.push(f(Math.cbrt(n))); } }
  return t => { const b = Array.from(new TextEncoder().encode(t)), L8 = b.length * 8, H = H0.slice(), r = (x, n) => x >>> n | x << 32 - n; b.push(128); while (b.length % 64 !== 56) b.push(0); for (let i = 7; i >= 0; i--) b.push(i > 3 ? 0 : L8 >>> i * 8 & 255);
    for (let o = 0; o < b.length; o += 64) { const w = []; for (let i = 0; i < 64; i++) { if (i < 16) w[i] = b[o + i * 4] << 24 | b[o + i * 4 + 1] << 16 | b[o + i * 4 + 2] << 8 | b[o + i * 4 + 3]; else { const x = w[i - 15], y = w[i - 2]; w[i] = w[i - 16] + (r(x, 7) ^ r(x, 18) ^ x >>> 3) + w[i - 7] + (r(y, 17) ^ r(y, 19) ^ y >>> 10) | 0; } }
      let [a, c, d, e, f, g, h, k] = H; for (let i = 0; i < 64; i++) { const t1 = k + (r(f, 6) ^ r(f, 11) ^ r(f, 25)) + (f & g ^ ~f & h) + K[i] + w[i] | 0, t2 = (r(a, 2) ^ r(a, 13) ^ r(a, 22)) + (a & c ^ a & d ^ c & d) | 0; k = h; h = g; g = f; f = e + t1 | 0; e = d; d = c; c = a; a = t1 + t2 | 0; } [a, c, d, e, f, g, h, k].forEach((v, i) => { H[i] = H[i] + v | 0; }); }
    return H.map(x => (x >>> 0).toString(16).padStart(8, '0')).join(''); };
})();
const OWN = (() => { let was = null, ok = false; const G = () => { const e = String(Y.st.email || '').trim().toLowerCase(); if (e !== was) { was = e; ok = !!e && [].concat(CFG.owner || []).includes(SHA(e)); } return ok; }; return G; })(), OWNER = () => !S.coach && OWN();

/* ---------- फ़ोटो: फ़ोन में एन्क्रिप्टेड, पर्दे पर छोटा पता (blob) ---------- */
const PH = (() => {
  const m = new Map(), blob = src => { const [h, b] = src.split(','), s = atob(b), a = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) a[i] = s.charCodeAt(i); return URL.createObjectURL(new Blob([a], { type: (/data:([^;]+)/.exec(h) || [])[1] || 'image/jpeg' })); };
  const set = (k, r) => { const o = m.get(k); if (o) URL.revokeObjectURL(o.url); m.set(k, { ...r, url: blob(r.src) }); }, io = r => ({ src: r.src, at: r.at, up: r.up || 0, mt: r.mt || '', fid: r.fid || '' });
  const P = { m, has: k => m.has(k), url: k => (m.get(k) || {}).url || '', src: k => (m.get(k) || {}).src || '',
    put(k, r) { set(k, r); N.put('ph_' + k, io(r)); }, add(k, src) { P.put(k, { src, at: Date.now(), up: 1 }); },
    ready: null, load() { return P.ready || (P.ready = (async () => { const l = N.keys('ph_'); for (let i = 0; i < l.length; i++) { const r = N.get(l[i], null); if (r && r.src && !m.has(l[i].slice(3))) set(l[i].slice(3), r); if (i % 12 === 11) await new Promise(r => setTimeout(r, 0)); } })()); },
    api: { keys: async () => [...m.keys()], get: async k => m.has(k) ? io(m.get(k)) : null, put: async (k, r) => P.put(k, r) } };
  return P;
})();

/* ---------- हाज़िरी: { तारीख़: { m:{key:'05:40'}, e, n } }, महीने-वार फ़ाइल ---------- */
const ATT = { d: {}, how: {}, day(d) { return this.d[d] = this.d[d] || { m: {}, e: {}, n: {} }; }, load() { for (const f of N.keys('att_')) Object.assign(this.d, N.get(f, {})); }, save(yms) { for (const ym of yms) { const o = {}; for (const d of Object.keys(this.d)) if (d.startsWith(ym)) o[d] = this.d[d]; N.put('att_' + ym, o); } },
  /** उस दिन किसी की भी हाज़िरी लगी थी? जिस दिन लगी ही नहीं, वह दिन किसी की ग़ैर-हाज़िरी नहीं */
  /** यह दिन बदला जाने वाला है: अभी की हालत याद रखो, ताकि commit फ़र्क लिख सके */
  w: {}, watch(d) { if (!this.w[d]) this.w[d] = JSON.parse(JSON.stringify(this.day(d))); return this.day(d); },
  held(d) { const a = this.d[d]; return !!a && !offOf(d) && (Object.keys(a.m).length > 0 || Object.keys(a.e).length > 0); } };

const DEMO = { pays: [], cash: [], recs: [], staff: [], leads: [], calls: [], notes: [], open: { cash: 0, bank: 0 }, get NOW() { return hhmm(); }, get att() { return ATT.day(T); }, get S() { return Y.list.filter(s => !s.del); }, get gone() { return Y.list.filter(s => s.del); } };

/* ---------- Google: token और अनुरोध (जनरेटर वाला जाँचा तरीका) ---------- */
const TOK = { t: '', at: 0, r: '', rat: 0 }, nerr = r => { const e = new Error(r.msg || r.code || ''); e.code = r.code || 'ERROR'; return e; };
async function gTok(ask, read) { const a = read ? 'r' : 't', b = read ? 'rat' : 'at'; if (TOK[a] && Date.now() - TOK[b] < 45 * 6e4) return TOK[a]; const r = await N.ask('getToken', Y.st.email, !!ask, !!read); if (!r.ok) throw nerr(r); TOK[a] = r.token; TOK[b] = Date.now(); return r.token; }
async function gReq(url, opt, read, again) {
  const tok = await gTok(false, read); let r; try { r = await fetch(url, { ...opt, cache: 'no-store', headers: { ...(opt && opt.headers), Authorization: 'Bearer ' + tok } }); } catch (e) { return null; }
  if (r.status === 401 && !again) { N.run('clearToken', tok); TOK[read ? 'r' : 't'] = ''; return gReq(url, opt, read, true); } return r;
}
async function gHttp(url, opt) { const r = await gReq(url, opt); if (!r) return { status: 0 }; let json = null; try { json = await r.json(); } catch (e) { } return { status: r.status, json }; }
/** Drive की फ़ाइल → data-URL, या '' */
async function gFile(id, read) { const r = await gReq('https://www.googleapis.com/drive/v3/files/' + encodeURIComponent(id) + '?alt=media', {}, read); if (!r || !r.ok) return ''; const b = await r.blob(); return new Promise(ok => { const f = new FileReader(); f.onload = () => ok(String(f.result).replace('data:application/octet-stream', 'data:image/jpeg')); f.onerror = () => ok(''); f.readAsDataURL(b); }); }
function why(e) {
  const c = String(e && e.code || ''), m = String(e && e.message || ''), H = (h, x) => typeof S !== 'undefined' && S.en ? x : h;
  if (c === 'OFFLINE' || /network|IOException/i.test(m)) return H('इंटरनेट नहीं है। जुड़ते ही अपने-आप मिल जाएगा।', 'No internet. It will sync by itself once connected.');
  if (/UNREGISTERED_ON_API_CONSOLE|INVALID_CLIENT|unregistered/i.test(m)) return H('Google Cloud में इस ऐप का Android client अभी लागू नहीं हुआ, या उसमें package या SHA-1 अलग लिखा है। नया बना हो तो कुछ देर बाद फिर दबाइए।', 'The Android client for this app is not active in Google Cloud yet, or its package or SHA-1 differs. If just created, try again later.');
  if (/BadUsername|account/i.test(m) && c === 'AUTH') return H('यह Google खाता इस फ़ोन में नहीं मिला। दूसरा खाता चुनिए।', 'This Google account is not on this phone. Choose another.');
  if (c === 'NEED_CONSENT') return H('Google ने अनुमति दोबारा माँगी है। "अनुमति दें" दबाइए।', 'Google needs your permission again. Press "Allow".');
  if (c === 'CANCELLED') return H('खाता नहीं चुना गया या अनुमति नहीं दी गई।', 'No account chosen, or permission was not given.');
  if (c === 'HTTP403' || c === 'HTTP404') return /disabled|has not been used/i.test(m) ? H('Google Cloud में Sheets या Drive API चालू नहीं है।', 'The Sheets or Drive API is off in Google Cloud.') : H('इस खाते को छात्र-शीट खोलने की अनुमति नहीं है।', 'This account cannot open the student sheet.');
  if (c === 'LEDGER') return H('नए रोल नंबर रुके हैं: ', 'New roll numbers are on hold: ') + m;
  if (c === 'GONE') return H(`शीट के "${m}" टैब से पुरानी पंक्तियाँ ग़ायब हैं। फ़ोन की प्रति सुरक्षित है। Google Sheets में File › Version history से पुराना रूप लौटाइए।`, `Old rows are missing from the "${m}" tab. The copy on this phone is safe. In Google Sheets, use File › Version history to restore it.`);
  if (c === 'NOAPP') return H('यह काम केवल फ़ोन वाले ऐप में होता है।', 'This works only in the phone app.');
  return m || H('शीट से नहीं मिल पाया। थोड़ी देर बाद फिर दबाइए।', 'Could not reach the sheet. Try again shortly.');
}
const Y = ALFASync({ sheetId: CFG.sheetId, app: 'अकादमी', http: gHttp, load: N.get, save: N.put, photo: PH.api, moved: (a, b) => window.onMoved && onMoved(a, b) });
Y.list = N.get('adms', []);
window.DEMO = DEMO;

/* पुराने WebView में flex का gap है या नहीं */
(() => { const d = document.createElement('div'); d.style.cssText = 'display:flex;flex-direction:column;row-gap:1px;position:absolute'; d.innerHTML = '<i></i><i></i>'; document.documentElement.appendChild(d); if (!d.scrollHeight) document.documentElement.classList.add('ng'); d.remove(); })();
