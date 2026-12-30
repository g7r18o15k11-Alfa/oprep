/* छोटे औज़ार: भाषा, नंबर, तारीख़, हिंदी ⇄ English खोज, T9 */
export const A = window.Android;
let n = 0; const P = {};
window.__nb = (i, j) => { const f = P[i]; delete P[i]; f && f(JSON.parse(j)); };
export const nb = (m, ...a) => new Promise(r => { const i = 'c' + (++n); P[i] = r; try { A[m](i, ...a); } catch (e) { delete P[i]; r({ ok: false, code: 'ERROR', msg: String(e) }); } });
export const kv = (k, d) => { const v = A.kvGet(k); if (!v) return d; try { return JSON.parse(v); } catch (e) { return d; } };
export const kvs = (k, v) => A.kvSet(k, JSON.stringify(v));

export const LG = { en: A.kvGet('lang') === 'en' };
export const T = (h, e) => LG.en ? e : h;

export const { tel, nameKey, rollN } = window.ALFASync;
const D = s => String(s == null ? '' : s).replace(/[०-९]/g, c => c.charCodeAt(0) - 0x966);
export const dig = s => D(s).replace(/\D/g, '');
/** Db.key जैसा ही: 10 अंक की पहचान */
export const key = s => { const x = D(s).replace(/[^\d*#]/g, ''); return x.length >= 10 && !/[*#]/.test(x) ? x.slice(-10) : x; };
const mob = d => /^0[7-9]/.test(d);                                    // 0 के बाद 6 से शुरू: बिहार के लैंडलाइन (06456…) भी ऐसे ही हैं
/** भारतीय नंबर 5-5 में; विदेशी और 0 वाला लैंडलाइन जैसा है वैसा, ताकि पहचान में धोखा न हो */
export const pretty = s => { const k = key(s), d = dig(s), t = String(s || '').trim(); if (d.length > 10 && !/^(0?91|0091)[6-9]\d{9}$/.test(d) && !mob(d)) return t; return /^[2-9]\d{9}$/.test(k) ? k.slice(0, 5) + ' ' + k.slice(5) : String(s || ''); };

// ---------- तारीख़ ----------
const MH = 'जनवरी फ़रवरी मार्च अप्रैल मई जून जुलाई अगस्त सितंबर अक्टूबर नवंबर दिसंबर'.split(' '), ME = 'January February March April May June July August September October November December'.split(' ');
export const mon = i => (LG.en ? ME : MH)[i];
const p2 = x => String(x).padStart(2, '0');
export const iso = (d = new Date()) => d.getFullYear() + '-' + p2(d.getMonth() + 1) + '-' + p2(d.getDate());
export const hm = d => p2(d.getHours()) + ':' + p2(d.getMinutes());
export const dhi = s => { const m = /^(\d{4})-(\d\d)-(\d\d)/.exec(s || ''); return m ? +m[3] + ' ' + mon(m[2] - 1) + ' ' + m[1] : s || ''; };
const dd = d => Math.round((new Date(iso(d) + 'T00:00') - new Date(iso() + 'T00:00')) / 864e5);
export const day = t => { const d = new Date(t), k = dd(d); return k === 0 ? T('आज', 'Today') : k === 1 ? T('कल', 'Tomorrow') : k === -1 ? T('बीता कल', 'Yesterday') : d.getDate() + ' ' + mon(d.getMonth()); };
export const clk = t => { const d = new Date(t), h = d.getHours(), m = d.getMinutes(), k = h % 12 || 12, mm = m ? ':' + p2(m) : ''; return LG.en ? k + mm + (h < 12 ? ' am' : ' pm') : (h < 4 ? 'रात' : h < 12 ? 'सुबह' : h < 16 ? 'दोपहर' : h < 19 ? 'शाम' : 'रात') + ' ' + k + mm + ' बजे'; };
export const when = t => day(t) + (LG.en ? ', ' : ' ') + clk(t);
export const dur = s => s >= 3600 ? Math.floor(s / 3600) + T(' घंटे ', ' h ') + Math.floor(s / 60 % 60) + T(' मिनट', ' min') : s >= 60 ? Math.floor(s / 60) + T(' मिनट', ' min') : s + T(' सेकंड', ' sec');
export const ageOn = (dob, on) => { const a = /^(\d{4})-(\d\d)-(\d\d)$/.exec(dob || ''), b = /^(\d{4})-(\d\d)-(\d\d)$/.exec(on || ''); if (!a || !b) return -1; return b[1] - a[1] - (b[2] + b[3] < a[2] + a[3] ? 1 : 0); };

// ---------- लिखावट: "रवि" ⇄ "ravi" ----------
const CN = { क: 'k', ख: 'kh', ग: 'g', घ: 'gh', ङ: 'n', च: 'ch', छ: 'chh', ज: 'j', झ: 'jh', ञ: 'n', ट: 't', ठ: 'th', ड: 'd', ढ: 'dh', ण: 'n', त: 't', थ: 'th', द: 'd', ध: 'dh', न: 'n', प: 'p', फ: 'ph', ब: 'b', भ: 'bh', म: 'm', य: 'y', र: 'r', ल: 'l', व: 'v', श: 'sh', ष: 'sh', स: 's', ह: 'h' };
const NK = { क: 'q', ख: 'kh', ग: 'g', ज: 'z', ड: 'r', ढ: 'rh', फ: 'f' };
const VW = { अ: 'a', आ: 'aa', इ: 'i', ई: 'ee', उ: 'u', ऊ: 'oo', ऋ: 'ri', ए: 'e', ऐ: 'ai', ओ: 'o', औ: 'au', ऑ: 'o', ऍ: 'e' };
const MT = { 'ा': 'aa', 'ि': 'i', 'ी': 'ee', 'ु': 'u', 'ू': 'oo', 'ृ': 'ri', 'े': 'e', 'ै': 'ai', 'ो': 'o', 'ौ': 'au', 'ॉ': 'o', 'ॅ': 'e' };
export function latin(s) {
  return String(s || '').normalize('NFD').toLowerCase().replace(/[\u200b-\u200d]/g, '').split(/(\s+)/).map(w => {
    if (!/[\u0900-\u097f]/.test(w)) return w;
    const u = []; const c = [...w];                                      // u: [व्यंजन, स्वर, छिपा हुआ 'अ' है?]
    for (let i = 0; i < c.length; i++) {
      const x = c[i];
      if (CN[x]) { let k = CN[x]; if (c[i + 1] === '\u093c') { k = NK[x] || k; i++; } if (MT[c[i + 1]]) u.push([k, MT[c[++i]], 0]); else if (c[i + 1] === '\u094d') { u.push([k, '', 0]); i++; } else u.push([k, 'a', 1]); }
      else if (VW[x]) u.push(['', VW[x], 0]);
      else if (x === 'ं' || x === 'ँ') u.push(['n', '', 0]); else if (/[a-z0-9]/.test(x)) u.push([x, '', 0]);
    }
    for (let i = u.length - 1; i > 0; i--) if (u[i][2] && (i === u.length - 1 || (u[i - 1][1] && u[i + 1][0] && u[i + 1][1] && !(u[i + 1][2] && i + 1 === u.length - 1 && false)))) u[i][1] = '';
    return u.map(q => q[0] + q[1]).join('');
  }).join('');
}
const norm = s => s.replace(/aa/g, 'a').replace(/ee|y$/g, 'i').replace(/oo/g, 'u').replace(/w/g, 'v').replace(/z/g, 'j').replace(/ph/g, 'f').replace(/([kgcjtdbsr])h+/g, '$1').replace(/(.)\1+/g, '$1');
const skel = s => norm(s).replace(/([^\s])[aeiou]+/g, '$1');
const T9 = s => s.replace(/[a-z]/g, c => '22233344455566677778889999'[c.charCodeAt(0) - 97]);
/** खोज के लिए तैयार रूप; एक बार बनता है */
export function prep(name) {
  const l = latin(name), a = l.replace(/aa/g, 'a'), b = a.replace(/ee/g, 'i').replace(/oo/g, 'u');
  return { h: String(name).toLowerCase().normalize('NFC'), n: norm(l), k: skel(l), t: [...new Set([...a.split(/\s+/), ...b.split(/\s+/), T9(b).replace(/\s+/g, ' ')].map(T9))] };
}
export function finder(q) {
  q = q.trim().toLowerCase().normalize('NFC'); const d = dig(q), l = latin(q), N = norm(l), K = skel(l);
  return p => p.s.h.includes(q) || (d.length > 2 && p.nums.some(x => key(x).includes(d))) || (N && !/^\d+$/.test(N) && (p.s.n.includes(N) || (K.length > 2 && (' ' + p.s.k).includes(' ' + K))));
}
export const t9hit = (p, d) => p.nums.some(x => key(x).includes(d)) || (/^[2-9]+$/.test(d) && p.s.t.some(w => w.startsWith(d)));

// ---------- रंग: Ui.java वाला ही हिसाब ----------
const hx = s => [1, 3, 5].map(i => parseInt(s.slice(i, i + 2), 16));
export const mix = (a, p, b) => { const x = hx(a), y = hx(b); return '#' + x.map((v, i) => Math.round((v * p + y[i] * (100 - p)) / 100).toString(16).padStart(2, '0')).join(''); };
export const TH = [['ऑरोरा', 'Aurora', '#5b2bd9', '#b9a2ff', '#00d0b4'], ['नियॉन', 'Neon', '#0063b0', '#4fd8ff', '#ff5fa8'], ['सूर्य', 'Sun', '#a83600', '#ffa366', '#ffcb1f'], ['पन्ना', 'Emerald', '#00604f', '#3fe3ba', '#c4ee4b'], ['गुलाब', 'Rose', '#a81059', '#ff8fc0', '#a594ff'], ['ALFA', 'ALFA', '#7a1f5c', '#f2a5d8', '#eeb31b']];
export function theme(th, d, sz) {
  const [, , l, k, h] = TH[th], z = [.92, 1, 1.12][sz], m = mix;
  const v = d ? { ac: k, aci: '#0b0d14', pg: m(k, 5, '#090b12'), sf: m(k, 7, '#171a24'), sh: m(k, 5, '#10131c'), sf2: m(k, 13, '#20242f'), bn: m(k, 9, '#262a37'), ln: m(k, 14, '#262a36'), ink: '#f3f4fa', mut: m(k, 22, '#b9bdcb'), full: m(l, 30, '#05060a'), nt: '#3d3208', nti: '#ffe99b', ok: '#0d3a25', oki: '#6ce8a4', bad: '#46151a', badi: '#ff9d97', hl: 'rgba(255,255,255,.1)', dim: 'rgba(2,3,8,.68)' }
    : { ac: l, aci: '#ffffff', pg: m(l, 7, '#f6f7fb'), sf: '#ffffff', sh: m(l, 4, '#f9fafd'), sf2: m(l, 9, '#ffffff'), bn: '#ffffff', ln: m(l, 12, '#f0f1f6'), ink: '#12131c', mut: '#555866', full: m(l, 72, '#05060a'), nt: '#fff1c2', nti: '#3f2e00', ok: '#def5e7', oki: '#0a6332', bad: '#fde6e4', badi: '#a01b14', hl: 'rgba(255,255,255,.9)', dim: 'rgba(22,14,44,.5)' };
  // गहराई: s = तख़्ती की छाया, v = बटन की मोटाई (v0 दबा हुआ), gr = थीम का ढाल, gl = ऊपर की रोशनी
  v.gr = d ? `linear-gradient(160deg,${m(k, 82, '#ffffff')},${m(k, 88, '#1a1c28')})` : `linear-gradient(160deg,${m(l, 87, '#ffffff')},${m(l, 92, '#05060a')})`;
  v.gl = `radial-gradient(120% 100% at 15% 0,${d ? l + '66' : k + '70'},transparent 70%)`;
  Object.assign(v, d ? { s1: 'inset 0 1px 0 rgba(255,255,255,.07),0 10px 22px -14px #000', s2: 'inset 0 1px 0 rgba(255,255,255,.1),0 14px 30px -12px #000', v0: 'inset 0 2px 5px rgba(0,0,0,.45)', v1: 'inset 0 1px 0 rgba(255,255,255,.13),0 2px 0 #0a0c12,0 6px 12px -6px #000', v2: 'inset 0 1px 0 rgba(255,255,255,.35),0 2px 0 rgba(0,0,0,.55),0 8px 16px -8px #000', v3: 'inset 0 12px 16px -10px rgba(255,255,255,.5),inset 0 -10px 14px -8px rgba(0,0,0,.4),0 3px 0 rgba(0,0,0,.5),0 10px 18px -8px #000' }
    : { s1: `0 1px 2px ${l}1f,0 10px 22px -14px ${l}66`, s2: `0 1px 3px ${l}2e,0 16px 30px -12px ${l}80`, v0: 'inset 0 2px 5px rgba(20,10,40,.28)', v1: `inset 0 1px 0 #fff,0 0 0 1px ${l}1c,0 2px 0 ${m(l, 24, '#ffffff')},0 7px 12px -7px ${l}70`, v2: `inset 0 1px 0 rgba(255,255,255,.4),0 2px 0 rgba(10,8,26,.4),0 9px 16px -8px ${l}a6`, v3: `inset 0 12px 16px -10px rgba(255,255,255,.6),inset 0 -10px 14px -8px rgba(0,0,0,.28),0 3px 0 rgba(10,8,26,.3),0 12px 18px -9px rgba(20,10,50,.6)` });
  v.bt = d ? `linear-gradient(180deg,${m(k, 27, '#262a37')},${m(k, 17, '#1b1f2a')})` : `linear-gradient(180deg,${m(l, 10, '#ffffff')},${m(l, 23, '#ffffff')})`; v.bi = d ? m(k, 45, '#ffffff') : m(l, 74, '#12131c'); v.fc = l;
  return Object.assign(v, { cs: d ? 'dark' : 'light', hi: h, hii: '#0b0d14', z, hh: 'calc(100vh / ' + z + ')' });
}
