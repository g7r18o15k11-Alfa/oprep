/* ऐप से बाहर जाने वाले सारे काग़ज़ एक ही रूप-ढाँचे में। हर काग़ज़ = "खंडों" की सूची (blocks); doc() उन्हें सजाता है।
 * तस्वीर: 1080 px चौड़ी एक लंबी पट्टी (फ़ोन पर बिना बड़ा किए पढ़ने लायक)। PDF: A4 के पन्ने, SVG में, ताकि पाठ असली रहे और छपाई साफ़ हो।
 * दोनों एक ही कोड से बनते हैं: Svg नीचे canvas जैसा बर्ताव करता है। हर पन्ने पर लोगो, पता, फ़ोन और ALFA ACADEMY वॉटरमार्क */
window.CARDS = (() => {
  const N = '#0b2149', G = '#c8951f', INK = '#141a2a', MUT = '#545b6c', LN = '#dde1ea', SOFT = '#f2f4f9', OK = '#0a6332', BAD = '#a01b14', TEL = '99551 50786';
  const F = (w, s, f) => `${w} ${s}px ${f || '"Anek Devanagari","Noto Sans Devanagari",sans-serif'}`, RJ = 'Rajdhani,"Anek Devanagari",sans-serif', AD = L => L('इंसान स्कूल कैंपस, किशनगंज 855107', 'Insan School Campus, Kishanganj 855107');
  const img = src => new Promise(k => { const i = new Image(); i.onload = () => k(i); i.onerror = () => k(null); i.src = src; }), pic = async d => { const p = d.photo && await img(d.photo); if (!p) return null; const w = p.naturalWidth, h = p.naturalHeight, s = Math.min(w, h); if (w === h) return p; const c = document.createElement('canvas'); c.width = c.height = s; c.getContext('2d').drawImage(p, (w - s) / 2, (h - s) * .2, s, s, 0, 0, s, s); return img(c.toDataURL('image/jpeg', .9)); };   // चौकोर, खिंचे नहीं
  const ready = () => Promise.all([500, 600, 700].map(w => document.fonts.load(F(w, 40), 'अ')).concat(document.fonts.load('700 40px Rajdhani', 'A1'))).catch(() => { });
  const nap = document.createElement('canvas').getContext('2d'), E = s => String(s).replace(/[&<>"]/g, c => '&#' + c.charCodeAt(0) + ';'); let uid = 0, logo;

  /** canvas जैसा दिखने वाला SVG लेखक; केवल वही काम जो नीचे इस्तेमाल होते हैं */
  class Svg {
    constructor(w, h) { Object.assign(this, { w, h, o: [], st: [], d: '', tf: '', cp: '', fillStyle: '#000', strokeStyle: '#000', lineWidth: 1, font: '', textAlign: 'left', globalAlpha: 1, dash: '', lineJoin: '' }); }
    save() { const { st, o, w, h, d, ...r } = this; st.push(r); } restore() { Object.assign(this, this.st.pop()); }
    translate(x, y) { this.tf += `translate(${x} ${y})`; } rotate(a) { this.tf += `rotate(${a * 180 / Math.PI})`; }
    beginPath() { this.d = ''; } moveTo(x, y) { this.d += `M${x} ${y}`; } lineTo(x, y) { this.d += `L${x} ${y}`; } closePath() { this.d += 'Z'; }
    arc(x, y, r) { this.d += `M${x - r} ${y}a${r} ${r} 0 1 0 ${2 * r} 0a${r} ${r} 0 1 0 ${-2 * r} 0`; }
    put(s) { const a = (this.tf ? ` transform="${this.tf}"` : '') + (this.globalAlpha < 1 ? ` opacity="${this.globalAlpha}"` : ''), t = s.replace('@', a); this.o.push(this.cp ? `<g clip-path="url(#${this.cp})">${t}</g>` : t); }
    fill() { this.put(`<path@ d="${this.d}" fill="${this.fillStyle}"/>`); } stroke() { this.put(`<path@ d="${this.d}" fill="none" stroke="${this.strokeStyle}" stroke-width="${this.lineWidth}" stroke-linejoin="round"${this.dash ? ` stroke-dasharray="${this.dash}"` : ''}/>`); }
    fillRect(x, y, w, h) { this.put(`<rect@ x="${x}" y="${y}" width="${w}" height="${h}" fill="${this.fillStyle}"/>`); } strokeRect(x, y, w, h) { this.put(`<rect@ x="${x}" y="${y}" width="${w}" height="${h}" fill="none" stroke="${this.strokeStyle}" stroke-width="${this.lineWidth}"/>`); }
    clip() { const id = 'cp' + ++uid; this.o.push(`<clipPath id="${id}"><path d="${this.d}"/></clipPath>`); this.cp = id; } setLineDash(a) { this.dash = a.join(' '); }
    measureText(s) { nap.font = this.font; return nap.measureText(s); }
    fillText(s, x, y) { this.put(`<text@ x="${x}" y="${y}" fill="${this.fillStyle}" text-anchor="${{ left: 'start', center: 'middle', right: 'end' }[this.textAlign]}" style="font:${this.font.replace(/"/g, "'")}">${E(s)}</text>`); }
    drawImage(i, x, y, w, h) { this.put(`<image@ href="${E(i.src)}" x="${x}" y="${y}" width="${w}" height="${h}"/>`); }
    node() { const e = document.createElement('div'); e.className = 'pg'; e.innerHTML = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${this.w} ${this.h}" style="display:block;width:100%;height:auto">${this.o.join('')}</svg>`; return e; }
  }
  const surf = (w, h, pdf) => { if (pdf) return new Svg(w, h); const c = document.createElement('canvas'); c.width = w; c.height = h; const g = c.getContext('2d'); g.node = () => c; return g; };
  const t = (g, s, x, y, f, c, al) => { g.font = f; g.fillStyle = c; g.textAlign = al || 'left'; g.fillText(s, x, y); };
  function fit(g, s, x, y, max, w, sz, c, al, fam) { do { g.font = F(w, sz, fam); sz -= 1; } while (g.measureText(s).width > max && sz > 18); g.fillStyle = c; g.textAlign = al || 'left'; g.fillText(s, x, y); }
  /** चौड़ाई के हिसाब से पंक्तियाँ; लिखने वाले की अपनी पंक्तियाँ (Enter) बनी रहती हैं */
  const lines = (s, f, max) => { const P = String(s).split('\n'); return P.length < 2 ? line1(s, f, max) : P.flatMap(p => { const l = line1(p, f, max); return l.length && l[0] ? l : ['']; }); };
  const line1 = (s, f, max) => { nap.font = f; const o = []; let l = ''; for (const w of String(s).split(/\s+/)) { if (l && nap.measureText(l + ' ' + w).width > max) { o.push(l); l = w; } else l = l ? l + ' ' + w : w; } return l ? o.concat(l) : o; };
  const box = (g, x, y, w, h, c) => { g.fillStyle = c; g.fillRect(x, y, w, h); };
  function mark(g, W, y, a) { g.save(); g.translate(W / 2, y); g.rotate(-.5); g.globalAlpha = a; t(g, 'ALFA ACADEMY', 0, 40, `700 ${Math.round(W * .15)}px Rajdhani`, N, 'center'); g.restore(); }
  function cut(g, x, y, w, h, k, c) { g.fillStyle = c; g.beginPath(); g.moveTo(x, y); g.lineTo(x + w - k, y); g.lineTo(x + w, y + k); g.lineTo(x + w, y + h); g.lineTo(x + k, y + h); g.lineTo(x, y + h - k); g.closePath(); g.fill(); }
  const hex = (g, x, y, s) => { g.beginPath();[[.25, .03], [.75, .03], [1, .5], [.75, .97], [.25, .97], [0, .5]].forEach(([a, b], i) => g[i ? 'lineTo' : 'moveTo'](x + a * s, y + b * s)); g.closePath(); };
  const photo = (g, p, x, y, s) => { hex(g, x - 9, y - 9, s + 18); g.fillStyle = G; g.fill(); g.save(); hex(g, x, y, s); g.clip(); box(g, x, y, s, s, SOFT); if (p) g.drawImage(p, x, y, s, s); g.restore(); };
  function qr(g, text, x, y, s) { const q = qrcode(0, 'M'); q.addData(text); q.make(); const n = q.getModuleCount(), c = s / n; box(g, x - 18, y - 18, s + 36, s + 36, '#fff'); g.fillStyle = '#0b0d14'; for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) if (q.isDark(i, j)) g.fillRect(x + j * c, y + i * c, c + .6, c + .6); }

  /* ---------- पत्र का सिरा और पैर ---------- */
  const TOP = 330;
  function head(g, W, M, d, L) {
    box(g, 0, 0, W, 14, N); box(g, 0, 14, W, 5, G); if (logo) g.drawImage(logo, M, 52, 122, 110);
    t(g, 'ALFA ACADEMY', M + 148, 114, F(700, 68, RJ), N); fit(g, AD(L), M + 150, 156, W - 2 * M - 420, 500, 29, MUT);
    t(g, TEL, W - M, 112, F(700, 44, RJ), INK, 'right'); t(g, 'alfaacademy.in', W - M, 156, F(500, 29), MUT, 'right'); box(g, M, 190, W - 2 * M, 2, LN);
    fit(g, d.title, M, 262, W - 2 * M - (d.no ? 330 : 280), 700, 50, N); box(g, M, 284, 84, 7, G); if (d.no) t(g, d.no, W - M, 256, F(700, 50, RJ), N, 'right'); t(g, d.date, W - M, d.no ? 296 : 260, F(500, 30), MUT, 'right');
  }
  function small(g, W, M, d) { box(g, 0, 0, W, 14, N); box(g, 0, 14, W, 5, G); if (logo) g.drawImage(logo, M, 40, 62, 56); t(g, 'ALFA ACADEMY', M + 78, 84, F(700, 40, RJ), N); fit(g, d.title + (d.who ? ', ' + d.who : ''), W - M, 82, W / 2, 600, 30, MUT, 'right'); box(g, M, 116, W - 2 * M, 2, LN); }
  function foot(g, W, H, M, p, n, L) { box(g, M, H - 84, W - 2 * M, 2, LN); t(g, L('ALFA ACADEMY, किशनगंज', 'ALFA ACADEMY, Kishanganj'), M, H - 36, F(600, 28), N); t(g, n > 1 ? L('पन्ना ', 'Page ') + p + ' / ' + n : 'help@alfaacademy.in', W - M, H - 36, F(500, 28), MUT, 'right'); }

  /* ---------- खंड: हर एक [{h, d(g,x,y,w), stick?}] लौटाता है; stick = अगले के साथ ही रहे ---------- */
  const B = {
    who: (b, W) => { const s = b.pic ? W > 1100 ? 158 : 210 : 0, x0 = s ? s + 36 : 0, h = s ? s + 26 : 100 + b.sub.length * 42; return [{ h, d: (g, x, y, w) => { if (s) photo(g, b.pic, x + 8, y + 8, s); fit(g, b.name, x + x0, y + (s ? s * .31 : 48), w - x0 - 210, 700, 58, INK); t(g, b.roll, x + w, y + (s ? s * .3 : 46), F(700, 46, RJ), N, 'right'); b.sub.forEach((q, i) => fit(g, q, x + x0, y + (s ? s * .31 + 50 : 94) + i * 44, w - x0, 500, 33, MUT)); } }]; },
    tiles: (b, W) => [{ h: W > 1100 ? 138 : 150, d: (g, x, y, w) => { const n = b.l.length, k = (w - (n - 1) * 16) / n; b.l.forEach(([a, v, c], i) => { const q = x + i * (k + 16); box(g, q, y, k, 126, SOFT); fit(g, a, q + 20, y + 42, k - 36, 500, 30, MUT); fit(g, v, q + 20, y + 102, k - 36, 700, 56, c || N, 'left', RJ); }); } }],
    h: (b, W) => [{ h: W > 1100 ? 64 : 72, stick: 1, d: (g, x, y, w) => { t(g, b.t, x, y + 46, F(700, 36), N); if (b.r) fit(g, b.r, x + w, y + 45, w * .6, 500, 28, MUT, 'right'); } }],
    /** cols: [लिखा, चौड़ाई का हिस्सा, 'r'?, 'n'(अंक वाला फ़ॉन्ट)?] ; rows: [{c:[..], sub?, col?, off?}] */
    tab: (b, W, w0) => { const sum = b.cols.reduce((a, c) => a + c[1], 0), at = w => { let q = 0; return b.cols.map(c => { const r = [q, c[1] / sum * w]; q += r[1]; return r; }); }, hd = { h: 56, stick: 1, d: (g, x, y, w) => { box(g, x, y, w, 56, N); at(w).forEach(([q, k], i) => { const r = b.cols[i][2] === 'r'; fit(g, b.cols[i][0], x + q + (r ? k - 18 : 18), y + 38, k - 26, 600, 28, '#fff', r ? 'right' : 'left'); }); } };
      /* wrap: मुख्य खाने का पूरा लिखा, जितनी पंक्तियाँ चाहिए उतनी (रोजनामचा); बहुत लंबा हो तो अगली पट्टी में, ताकि पन्ने से बाहर न जाए */
      if (b.wrap) return [hd].concat(b.rows.flatMap((r, n) => { const k0 = at(w0)[b.main][1] - 26, L = lines(r.c[b.main], F(600, 31), k0).map(s => [s, 0]).concat(r.sub ? lines(r.sub, F(500, 27), k0).map(s => [s, 1]) : []), P = []; for (let i = 0; i < L.length; i += 8) P.push(L.slice(i, i + 8)); return P.map((l, pi) => { const end = pi === P.length - 1, h = (pi ? 0 : 13) + (end ? 13 : 0) + l.reduce((a, x) => a + (x[1] ? 35 : 40), 0); return { h, hd, d: (g, x, y, w) => { if (n % 2) box(g, x, y, w, h, SOFT); at(w).forEach(([q, k], i) => { const [, , al, num] = b.cols[i], R = al === 'r', last = i === b.cols.length - 1; if (i === b.main) { let z = y + (pi ? -10 : 3); l.forEach(([s, u]) => { z += u ? 35 : 40; t(g, s, x + q + 18, z, u ? F(500, 27) : F(600, 31), u ? MUT : r.off ? '#7d8392' : INK); }); } else if (!pi) fit(g, String(r.c[i] == null ? '' : r.c[i]), x + q + (R ? k - 18 : 18), y + 43, k - 26, num ? 700 : 500, num ? 36 : 31, r.off ? '#7d8392' : last && r.col ? r.col : INK, R ? 'right' : 'left', num ? RJ : 0); }); if (end) box(g, x, y + h - 1, w, 1, LN); } }; }); }));
      return [hd].concat(b.rows.map((r, n) => ({ h: r.sub ? 96 : 66, hd, d: (g, x, y, w) => { const h = r.sub ? 96 : 66; if (n % 2) box(g, x, y, w, h, SOFT); at(w).forEach(([q, k], i) => { const [, , al, num] = b.cols[i], R = al === 'r', last = i === b.cols.length - 1; fit(g, String(r.c[i] == null ? '' : r.c[i]), x + q + (R ? k - 18 : 18), y + 43, k - 26, num ? 700 : i === b.main ? 600 : 500, num ? 36 : 31, r.off ? '#7d8392' : last && r.col ? r.col : INK, R ? 'right' : 'left', num ? RJ : 0); if (i === b.main && r.sub) fit(g, r.sub, x + q + 18, y + 80, k - 26, 500, 27, MUT); }); box(g, x, y + h - 1, w, 1, LN); } }))); },
    /** भरे हुए फ़ॉर्म के खाने, दो-दो; [लिखा, मान, पूरी चौड़ाई?] */
    form: b => { const o = []; let p = null; for (const r of b.rows) { if (r[2]) { p = null; o.push([r]); } else if (p) { p.push(r); p = null; } else o.push(p = [r]); } const z = o.length > 7 ? 88 : 112, q0 = z < 112 ? [27, 66, 78] : [32, 80, 96];      // खाने ज़्यादा हों तो पट्टियाँ पतली, ताकि हस्ताक्षर उसी पन्ने पर रहें
      return o.map(l => ({ h: z, d: (g, x, y, w) => { const k = l[0][2] ? w : (w - 40) / 2; l.forEach(([a, v], i) => { const q = x + i * (k + 40); t(g, a, q, y + q0[0], F(500, 28), MUT); fit(g, v || '', q, y + q0[1], k, 600, 37, INK); box(g, q, y + q0[2], k, 2, LN); }); } })); },
    /** रसीद के अंत का जोड़, दाईं ओर: [[लिखा, रक़म, 'big' | 'gn' | 'r']] */
    sums: b => [{ h: 26 + b.l.reduce((a, r) => a + (r[2] === 'big' ? 104 : 62), 0), d: (g, x, y, w) => { let q = y + 16; for (const [a, v, c] of b.l) { const big = c === 'big', h = big ? 104 : 62; if (big) cut(g, x + w * .2, q + 6, w * .8, 88, 20, N); t(g, a, x + w - w * .34, q + (big ? 63 : 43), F(big ? 700 : 600, big ? 38 : 32), big ? '#fff' : MUT, 'right'); fit(g, v, x + w - (big ? 30 : 18), q + (big ? 66 : 44), w * .3, 700, big ? 56 : 38, big ? '#fff' : c === 'gn' ? OK : c === 'r' ? BAD : INK, 'right', RJ); q += h; } } }],
    total: b => [{ h: 176, d: (g, x, y, w) => { cut(g, x, y + 8, w, 140, 32, N); t(g, b.t, x + 42, y + 96, F(700, 46), '#fff'); fit(g, b.v, x + w - 42, y + 108, w * .55, 700, 88, '#fff', 'right', RJ); } }],
    pair: b => [{ h: 62, d: (g, x, y, w) => { fit(g, b.a, x, y + 42, w * .62, 500, 32, MUT); fit(g, b.b, x + w, y + 43, w * .4, 700, 38, b.c || INK, 'right'); } }],
    note: (b, W, w) => { const l = lines(b.t, F(500, 28), w); return [{ h: l.length * 40 + 16, d: (g, x, y) => l.forEach((s, i) => t(g, s, x, y + 32 + i * 40, F(500, 28), MUT)) }]; },
    leg: (b, W) => [{ h: 52, stick: 1, d: (g, x, y) => { let q = x; b.l.forEach(([s, c, k, ds]) => { if (!c) return t(g, s, x + W - 2 * (x || 0), y + 30, F(600, 29), MUT, 'right'); g.strokeStyle = c; g.lineWidth = k; g.setLineDash(ds || []); g.beginPath(); g.moveTo(q, y + 20); g.lineTo(q + 52, y + 20); g.stroke(); g.setLineDash([]); t(g, s, q + 66, y + 30, F(500, 29), INK); q += 66 + g.measureText(s).width + 44; }); } }],
    quote: (b, W, w) => { const l = lines(b.x, F(600, 35), w - 64), h = l.length * 48 + 98; return [{ h: h + 24, d: (g, x, y) => { box(g, x, y + 12, w, h, SOFT); t(g, b.t, x + 32, y + 58, F(600, 28), '#7a5608'); l.forEach((s, i) => t(g, s, x + 32, y + 106 + i * 48, F(600, 35), INK)); } }]; },
    sign: b => [{ h: 170, d: (g, x, y, w) => b.l.forEach((s, i) => { const k = 330, q = i ? x + w - k : x; box(g, q, y + 116, k, 2, INK); t(g, s, q + k / 2, y + 156, F(500, 28), MUT, 'center'); }) }],
    bars: b => b.l.map(([a, f, v, c]) => ({ h: 78, d: (g, x, y, w) => { fit(g, a, x, y + 36, w * .68, 600, 32, INK); t(g, v, x + w, y + 37, F(700, 36, RJ), c || N, 'right'); box(g, x, y + 50, w, 12, '#e6e9f1'); box(g, x, y + 50, Math.max(2, w * f), 12, c || N); } })),
    cal: b => [{ h: 60 + Math.ceil(b.l.length / 7) * 84, d: (g, x, y, w) => { const k = w / 7; b.w.forEach((s, i) => t(g, s, x + k * i + k / 2, y + 36, F(600, 28), MUT, 'center')); b.l.forEach((c, i) => { if (!c) return; const q = x + k * (i % 7) + 4, r = y + 54 + Math.floor(i / 7) * 84, col = { p: OK, a: BAD }[c[1]]; box(g, q, r, k - 8, 76, { p: '#dff3e7', a: '#fbe4e2', h: '#fff1cf', o: '#d9dde8' }[c[1]] || SOFT); t(g, c[0], q + 14, r + 50, F(700, 38, RJ), col || MUT); if (c[1] === 'p' || c[1] === 'a') t(g, c[1] === 'p' ? '✓' : '✕', q + k - 22, r + 48, F(700, 30), col, 'right'); }); } }],
    /** हर स्पर्धा का चार्ट-कार्ड; PDF में दो-दो, तस्वीर में एक-एक */
    ch: (b, W, w, pdf) => { const n = pdf ? 2 : 1, k = (w - (n - 1) * 40) / n, o = [], ch = pdf ? 158 : 226, inQ = b.q && n === 2 && b.l.length % 2; for (let i = 0; i < b.l.length; i += n) { const l = b.l.slice(i, i + n), h = l.some(e => e.se.pts.length > 1) ? 166 + ch : 130, q = inQ && l.length === 1; o.push({ h: h + 8, d: (g, x, y) => { l.forEach((e, j) => card(g, e, x + j * (k + 40), y, k, b, ch)); if (q) say(g, b.q, x + k + 40, y, k, h - 14); } }); } if (b.q && !inQ) o.push(...B.quote(b.q, W, w)); return o; },
  };
  function say(g, q, x, y, w, h) { box(g, x, y, w, h, SOFT); t(g, q.t, x + 26, y + 46, F(600, 28), '#7a5608'); let z = 34, l; do { l = lines(q.x, F(600, z), w - 52); z -= 2; } while (l.length * z * 1.45 > h - 80 && z > 20); l.forEach((s, i) => t(g, s, x + 26, y + 92 + i * (z + 2) * 1.4, F(600, z + 2), INK)); }
  function card(g, e, x, y, w, b, h) {
    box(g, x, y, w, 2, LN); fit(g, e.t, x, y + 50, w - 170, 700, 36, INK); fit(g, e.v, x + w, y + 60, 200, 700, 62, N, 'right', RJ);
    let q = x; const put = (s, c) => { g.font = F(600, 28); if (q + g.measureText(s).width > x + w) return; t(g, s, q, y + 96, F(600, 28), c); q += g.measureText(s).width + 22; };
    if (e.f) put((e.f.same ? '' : e.f.up ? '▲ ' : '▼ ') + e.f.txt, e.f.same ? MUT : e.f.up ? OK : BAD); if (e.std) put(e.ok ? b.ok : b.no, e.ok ? OK : BAD); put(e.sub, MUT);
    if (e.se.pts.length < 2) return; const o = y + 108, p = b.geo(e.se, w, h, 34, 34, 40, 46), ln = (a, c, k, ds) => { g.strokeStyle = c; g.lineWidth = k; g.setLineDash(ds || []); g.lineJoin = 'round'; g.beginPath(); a.forEach((r, i) => g[i ? 'lineTo' : 'moveTo'](x + r[0], o + r[1])); g.stroke(); g.setLineDash([]); };
    ln([[0, h], [w, h]], LN, 2); if (p.std != null) ln([[0, p.std], [w, p.std]], G, 4, [14, 9]); if (p.av.length > 1) ln(p.av, '#959baa', 4); ln(p.me, N, 6); const m = p.me.length;
    p.me.forEach((r, i) => { g.beginPath(); g.arc(x + r[0], o + r[1], 13, 0, 7); g.fillStyle = '#fff'; g.fill(); g.beginPath(); g.arc(x + r[0], o + r[1], 9, 0, 7); g.fillStyle = N; g.fill(); if (m > 5 && i && i < m - 1) return; const al = i ? i === m - 1 ? 'right' : 'center' : 'left', dx = i ? i === m - 1 ? 22 : 0 : -22; t(g, e.vs[i], x + r[0] + dx, o + (r[1] > 44 && !(p.std != null && r[1] - p.std > 6 && r[1] - p.std < 56) || r[1] > h - 34 ? r[1] - 22 : r[1] + 42), F(700, 33, RJ), INK, al); t(g, e.ds[i], x + r[0] + (i ? i === m - 1 ? 34 : 0 : -34), o + h + 36, F(500, 26), MUT, al); });
  }

  /** d: {title,no?,date,who?,blocks:[{k,...}],void?} → [पन्ने] */
  async function doc(d, pdf, L) {
    await ready(); logo = logo || await img('logo.png'); const W = pdf ? 1240 : 1080, M = pdf ? 80 : 54, w = W - 2 * M, PH = pdf ? 1754 : 5200, pages = [[]]; let y = TOP; const its = d.blocks.filter(Boolean).flatMap(b => B[b.k](b, W, w, pdf));
    its.forEach((it, i) => { let need = it.h; for (let j = i; its[j].stick && its[j + 1]; j++) need += its[j + 1].h; if (y + need > PH - 92 && pages[pages.length - 1].length) { pages.push([]); y = 150; if (it.hd) { pages[pages.length - 1].push([it.hd, y]); y += it.hd.h; } } pages[pages.length - 1].push([it, y]); y += it.h; });
    return pages.map((l, i) => { const last = l[l.length - 1], H = pdf ? PH : last[1] + last[0].h + 110, g = surf(W, H, pdf); box(g, 0, 0, W, H, '#fff'); i ? small(g, W, M, d) : head(g, W, M, d, L); l.forEach(([it, q]) => it.d(g, M, q, w)); foot(g, W, H, M, i + 1, pages.length, L); const n = pdf ? 1 : Math.max(1, Math.round((H - TOP) / 1000)); for (let k = 0; k < n; k++) mark(g, W, pdf ? H / 2 + 60 : TOP + (H - TOP - 90) * (k + .5) / n, .05);
      if (d.void) { g.save(); g.translate(W / 2, Math.min(H / 2, 760)); g.rotate(-.35); g.strokeStyle = '#c5281f'; g.lineWidth = 10; g.strokeRect(-250, -90, 500, 180); t(g, L('रद्द', 'VOID'), 0, 46, F(700, 130), '#c5281f', 'center'); g.restore(); } return g.node(); });
  }

  /* ---------- काग़ज़ ---------- */
  const K = {
    /** r: {no,date,name,roll,father,rows:[[लिखा,रक़म,छूट?]],amt,mode,utr,bal,next,void} */
    receipt: (r, L) => ({ title: L('फ़ीस की रसीद', 'Fee receipt'), no: r.no, date: r.date, void: r.void, blocks: [{ k: 'who', name: r.name, roll: r.roll, sub: [L('पिता: ', 'Father: ') + r.father] }, ...(r.inv ? [{ k: 'tab', main: 0, cols: [[L('किस बात की फ़ीस', 'Particulars'), 4.4], [L('दाम', 'Price'), 1.4, 'r', 1], [L('दिया', 'Paid'), 1.4, 'r', 1], [L('छूट', 'Discount'), 1.4, 'r', 1], [L('बाकी', 'Due'), 1.4, 'r', 1]], rows: r.rows.map(([a, b, , pr, d, l]) => ({ sub: a.split(', ').slice(1).join(', '), c: [a.split(', ')[0], pr, b, d || '—', l || '₹0'], col: l ? BAD : OK })) }, { k: 'sums', l: r.tot }] : [r.rows.some(x => x[4]) ? { k: 'tab', main: 0, cols: [[L('किस बात की फ़ीस', 'Particulars'), 4.6], [L('मूल दाम', 'Price'), 1.9, 'r'], [L('छूट', 'Discount'), 1.7, 'r'], [L('दिया', 'Paid'), 1.8, 'r', 1]], rows: r.rows.map(([a, b, , g, d]) => ({ c: [a, g || '', d || '', b] })) } : { k: 'tab', main: 0, cols: [[L('किस बात की फ़ीस', 'Particulars'), 7], [L('रक़म', 'Amount'), 3, 'r', 1]], rows: r.rows.map(([a, b, m]) => ({ c: [a, b], col: m ? OK : 0 })) }, { k: 'note', t: ' ' }, { k: 'total', t: L('मिला', 'Received'), v: r.amt }]), { k: 'pair', a: L('कैसे मिला', 'Paid by'), b: r.mode }, r.utr && { k: 'pair', a: 'UTR', b: r.utr }, !r.inv && { k: 'pair', a: L('बाकी', 'Balance due'), b: r.bal || L('कुछ नहीं', 'Nil'), c: r.bal ? BAD : OK }, r.next && { k: 'note', t: r.next }] }),
    /** d: {name,roll,father,date,sum,pays:[{date,no,what,amt,void}],due,note} */
    statement: (d, L) => ({ title: L('भुगतान-विवरण', 'Payment statement'), date: d.date, who: d.name, blocks: [{ k: 'who', name: d.name, roll: d.roll, sub: [L('पिता: ', 'Father: ') + d.father] }, { k: 'tiles', l: d.sum }, { k: 'h', t: L('जमा', 'Payments') }, d.pays.length ? { k: 'tab', main: 0, cols: [[L('किस बात की', 'Particulars'), 5], [L('रसीद', 'Receipt'), 2, '', 1], [L('रक़म', 'Amount'), 2.2, 'r', 1]], rows: d.pays.map(p => ({ c: [p.what, p.no, p.amt], sub: p.date, col: OK, off: p.void })) } : { k: 'note', t: L('अभी कोई रसीद नहीं।', 'No receipts yet.') }, d.due.length && { k: 'h', t: L('बाकी', 'Due') }, d.due.length && { k: 'tab', main: 0, cols: [[L('किस बात की', 'Particulars'), 7], [L('रक़म', 'Amount'), 3, 'r', 1]], rows: d.due.map(c => ({ c, col: BAD })) }, d.note && { k: 'note', t: d.note }] }),
    /** d: {day,sum,rows:[{n,time,t,s,amt,out,old}]} */
    daybook: (d, L) => ({ title: L('रोजनामचा', 'Daily log'), date: d.day, blocks: [{ k: 'tiles', l: d.sum.slice(0, 2) }, { k: 'tiles', l: d.sum.slice(2) }, { k: 'h', t: L('दिन भर का काम', "The day's record") }, { k: 'tab', wrap: 1, main: 2, cols: [['#', .7, '', 1], [L('समय', 'Time'), 1.3, '', 1], [L('क्या हुआ', 'What happened'), 6.4], [L('रक़म', 'Amount'), 1.9, 'r', 1]], rows: d.rows.map(r => ({ c: [r.n, r.time, r.t, r.amt], sub: r.s, col: r.out ? BAD : OK, off: r.old })) }] }),
    /** d: {name,roll,sub,date,face|photo,tiles,ev,cm,geo} */
    progress: async (d, L) => ({ title: L('प्रगति-रिपोर्ट', 'Progress report'), date: d.date, who: d.name, blocks: [{ k: 'who', name: d.name, roll: d.roll, sub: d.sub, pic: await pic(d) }, { k: 'tiles', l: d.tiles }, { k: 'h', t: L('टेस्ट में प्रदर्शन', 'Test performance') }, { k: 'leg', l: [[L('छात्र', 'Student'), N, 6], [L('साथियों का औसत', 'Peer average'), '#959baa', 4], [L('पास सीमा', 'Pass mark'), G, 4, [14, 9]], [L('↑ ऊपर = बेहतर', '↑ higher = better')]] }, { k: 'ch', l: d.ev, q: d.cm && { t: L('कोच की टिप्पणी', 'Coach’s remark'), x: d.cm }, geo: d.geo, ok: L('✓ पास', '✓ Pass'), no: L('पास से पीछे', 'Below pass') },] }),
    /** भरा हुआ एडमिशन फ़ॉर्म। d: {name,roll,date,face|photo,sub,rows:[[लिखा,मान,पूरी चौड़ाई?]]} */
    form: async (d, L) => ({ title: d.title || L('एडमिशन फ़ॉर्म', 'Admission form'), date: d.date, who: d.name, blocks: [{ k: 'who', name: d.name, roll: d.roll, sub: d.sub, pic: await pic(d) }, { k: 'form', rows: d.rows }, { k: 'sign', l: [d.sig || L('छात्र के हस्ताक्षर', 'Student’s signature'), L('निदेशक के हस्ताक्षर', 'Director’s signature')] }] }),
    /** अभिभावक को महीने की हाज़िरी */
    month: async (d, L) => ({ title: L('हाज़िरी, ', 'Attendance, ') + d.month, date: d.date, who: d.name, blocks: [{ k: 'who', name: d.name, roll: d.roll, sub: d.sub, pic: await pic(d) }, { k: 'tiles', l: d.tiles }, { k: 'cal', w: d.w, l: d.cal }, { k: 'note', t: d.note }] }),
    /** महीने का हिसाब और बैच की हाज़िरी: सीधे खंडों की सूची */
    plain: d => d,
  };
  /** पहचान-पत्र: खड़ा कार्ड, अपना आकार */
  async function idcard(d, pdf, L) {
    await ready(); logo = logo || await img('logo.png'); const W = 1080, H = 1680, g = surf(W, H, pdf); box(g, 0, 0, W, H, '#fff'); mark(g, W, 1130, .055);
    g.fillStyle = N; g.beginPath(); g.moveTo(0, 0); g.lineTo(W, 0); g.lineTo(W, 440); g.lineTo(0, 610); g.closePath(); g.fill(); g.strokeStyle = G; g.lineWidth = 10; g.beginPath(); g.moveTo(0, 612); g.lineTo(W, 442); g.stroke();
    cut(g, 54, 46, 168, 154, 26, '#fff'); if (logo) g.drawImage(logo, 77, 66, 122, 110); t(g, 'ALFA ACADEMY', 254, 126, F(700, 84, RJ), '#fff'); fit(g, AD(L), 256, 180, 770, 500, 33, '#d5dcec'); t(g, L('छात्र पहचान-पत्र', 'Student ID card'), W - 54, 268, F(600, 36), '#f0cf7a', 'right');
    const p = await pic(d), s = 420; photo(g, p, (W - s) / 2, 300, s); if (!p) t(g, L('फ़ोटो बाकी', 'Photo due'), W / 2, 525, F(600, 44), MUT, 'center');
    fit(g, d.name, W / 2, 830, 960, 700, 84, INK, 'center'); cut(g, W / 2 - 200, 868, 400, 92, 22, N); t(g, d.roll, W / 2, 938, F(700, 70, RJ), '#fff', 'center');
    let y = 1056; for (const [a, b] of d.rows) { t(g, a, 60, y, F(500, 34), MUT); fit(g, b, 60, y + 52, 560, 700, 45, INK); y += 128; }
    qr(g, d.qr, 690, 1040, 310); t(g, L('हाज़िरी का QR', 'Attendance QR'), 845, 1416, F(600, 34), MUT, 'center');
    box(g, 0, H - 132, W, 132, N); box(g, 0, H - 140, W, 8, G); t(g, 'alfaacademy.in', 60, H - 52, F(600, 38), '#fff'); t(g, TEL, W - 60, H - 50, F(700, 50, RJ), '#fff', 'right'); return [g.node()];
  }
  /** एक ही दरवाज़ा: make('receipt', डेटा, pdf?, L) → [पन्ने] */
  const make = async (k, d, pdf, L) => k === 'idcard' ? idcard(d, pdf, L) : doc(await K[k](d, L), pdf, L);
  return { make, qr };
})();
