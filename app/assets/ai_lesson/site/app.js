/* ALFA AI टीचर v2 — "समझ आने तक" पाठ
   एक कॉन्सेप्ट → स्तर के हिसाब से समझाइश → "समझ आया?" → (फिर से = और गहरा, नया उदाहरण) → अभ्यास (लगातार 3 सही) → आगे।
   हर हिस्सा = beats; हर beat = एक आवाज़-क्लिप + बोर्ड पर लिखावट। लिखावट की घड़ी केवल तब चलती है जब आवाज़ सच में बज रही हो। */
{
const NS = 'http://www.w3.org/2000/svg';
const $ = id => document.getElementById(id);
const DATA = JSON.parse($('FLOW').textContent);
const FLOW = DATA.flow, DUR = DATA.durs;
const PYQ = JSON.parse($('PYQ').textContent);
const SVG = $('board'), DEFS = SVG.querySelector('defs');
const L1 = $('L1'), L2 = $('L2'), M2 = $('M2'), PEN = $('pen'), PENT = $('pent');
const PENC = {ink: '#1E4FD6', red: '#E0393E', green: '#13A35B', pur: '#6D3BE8'};
const PRC = {ink: '#0B0E14', mute: '#6B7280', red: '#E0393E', green: '#13A35B', lime: '#C9F24D', white: '#fff'};
const FILL = {lime: '#C9F24D', soft: '#F3F5EF', ink: '#0B0E14', mute: '#D9DEE7', red: '#F6A3A5'};
const PEN_T = new Set(['w', 'frac', 'ul', 'circ', 'box', 'cut', 'arrow', 'tick', 'star', 'hl', 'line']);
const QMAX = 35;   // डेमो: मुफ़्त + रिचार्ज मिलाकर 35 डाउट (असली संख्या ऐप से आएगी)
let uid = 0, refs = {}, lastEnd = 0;

const el = (tag, at, par) => { const e = document.createElementNS(NS, tag); for (const k in at) e.setAttribute(k, at[k]); if (par) par.appendChild(e); return e; };
const clamp = v => v < 0 ? 0 : v > 1 ? 1 : v;
const jit = a => (Math.random() - .5) * a;
const ease = p => 1 - Math.pow(1 - p, 2.2);
const rx = x => typeof x === 'string' && x[0] === '+' ? lastEnd + Number(x.slice(1)) : Number(x);

/* ---------- अवधि ---------- */
function durOf(a) {
  switch (a.t) {
    case 'w': return Math.min(2.6, Math.max(.55, .075 * [...a.text].length + .25));
    case 'frac': return 1.4; case 'p': return .45; case 'card': return .5; case 'chip': return .4;
    case 'grid': return 1.8; case 'pie': return 1.1; case 'bars': return 1.5; case 'hbar': return 1.1;
    case 'ul': return .5; case 'circ': return .75; case 'box': return .85; case 'hl': return .6;
    case 'cut': return .3; case 'line': return .45; case 'arrow': return .6; case 'tick': return .4; case 'star': return .7;
    default: return .4;
  }
}
function plan(list, A, lead = .12) {
  const acts = list.map(a => ({a, dur: durOf(a)}));
  const GAP = .15, D = acts.reduce((s, x) => s + x.dur, 0) + GAP * Math.max(0, acts.length - 1);
  const avail = Math.max(D, A * .88 - lead);
  const extra = acts.length > 1 ? (avail - D) / (acts.length - 1) : 0;
  let t = lead;
  for (const x of acts) { x.st = t; t += x.dur + GAP + extra; }
  const last = acts.length ? acts[acts.length - 1].st + acts[acts.length - 1].dur : 0;
  return {acts, end: Math.max(A, last) + .12};
}

/* ---------- बोर्ड के तत्व ---------- */
function bb(id, sub) {
  const e = refs[id]; if (!e) return null;
  const b = e.getBBox();
  if (sub != null && e.tagName === 'text') {
    const s = e.textContent; let i, n;
    if (typeof sub === 'string') { i = s.indexOf(sub); n = sub.length; } else [i, n] = sub;
    if (i >= 0) try {
      const x0 = e.getStartPositionOfChar(i).x, w = e.getSubStringLength(i, n);
      return {x: x0, y: b.y, width: w, height: b.height};
    } catch (_) {}
  }
  return b;
}
function stroke(d, color, w, par) {
  const p = el('path', {d, fill: 'none', stroke: color, 'stroke-width': w, 'stroke-linecap': 'round', 'stroke-linejoin': 'round', opacity: 0}, par);
  const L = p.getTotalLength() || 1;
  p.style.strokeDasharray = L; p.style.strokeDashoffset = L;
  return p0 => { const t = clamp(p0); p.setAttribute('opacity', t > 0 ? 1 : 0); p.style.strokeDashoffset = L * (1 - t); const q = p.getPointAtLength(L * t); return {x: q.x, y: q.y}; };
}
function writeText(par, text, x, y, s, color, weight, anchor) {
  const t = el('text', {x, y, 'font-family': 'Kalam', 'font-size': s, 'font-weight': weight || 400, fill: color, 'text-anchor': anchor || 'start'}, par);
  t.textContent = text;
  const w = t.getComputedTextLength();
  const x0 = anchor === 'middle' ? x - w / 2 : x;
  const cid = 'c' + (++uid), cp = el('clipPath', {id: cid}, DEFS);
  const r = el('rect', {x: x0 - 6, y: y - s * 1.3, width: 0, height: s * 1.9}, cp);
  t.setAttribute('clip-path', `url(#${cid})`);
  const u = p => {
    r.setAttribute('width', p > 0 ? w * p + 8 : 0);
    if (p >= 1 && cp.isConnected) { t.removeAttribute('clip-path'); cp.remove(); }
    return {x: x0 + w * p, y: y - s * .28 + Math.sin(p * w / 7) * s * .16};
  };
  return {t, w, x0, u};
}
function fitText(t, max) { const w = t.getComputedTextLength(); if (w > max) t.setAttribute('font-size', Number(t.getAttribute('font-size')) * max / w); }

function mk(a, par, pc) {  // pc = पेन रंग ज़बरदस्ती (डाउट के लिए)
  const P = pc || null;
  switch (a.t) {
    case 'w': {
      const x = rx(a.x), s = a.s || 36;
      const o = writeText(par, a.text, x, a.y, s, P || PENC[a.c] || PENC.ink, 400, a.a);
      if (a.id) refs[a.id] = o.t; lastEnd = o.x0 + o.w;
      return o.u;
    }
    case 'frac': {
      const x = rx(a.x), s = a.s || 40, fs = s * .82, yb = a.y - s * .3, col = P || PENC[a.c] || PENC.ink;
      const g = el('g', {}, par);
      const tmp = el('text', {'font-family': 'Kalam', 'font-size': fs}, g); tmp.textContent = a.n;
      const wn = tmp.getComputedTextLength(); tmp.textContent = a.d; const wd = tmp.getComputedTextLength(); tmp.remove();
      const W = Math.max(wn, wd) + 18, cx = x + W / 2;
      const n = writeText(g, a.n, cx, yb - 10, fs, col, 400, 'middle');
      const d = writeText(g, a.d, cx, yb + fs * .95, fs, col, 400, 'middle');
      const bar = stroke(`M${x} ${yb + jit(2)} L${x + W} ${yb + jit(2)}`, col, 3.2, g);
      refs[a.id] = g; refs[a.id + 'n'] = n.t; refs[a.id + 'd'] = d.t; lastEnd = x + W;
      return p => p < .42 ? n.u(p / .42) : p < .58 ? (n.u(1), bar((p - .42) / .16)) : (n.u(1), bar(1), d.u((p - .58) / .42));
    }
    case 'p': {
      const t = el('text', {x: rx(a.x), y: a.y, 'font-family': 'Mukta', 'font-weight': a.b || 600, 'font-size': a.s || 34, fill: PRC[a.c] || PRC.ink, 'text-anchor': a.a || 'start', opacity: 0}, par);
      t.textContent = a.text; fitText(t, 720 - 2 * 36);
      refs[a.id] = t; lastEnd = rx(a.x) + t.getComputedTextLength();
      return p => { const e = ease(p); t.setAttribute('opacity', e); t.setAttribute('transform', p < 1 ? `translate(0 ${10 * (1 - e)})` : ''); };
    }
    case 'card': {
      const g = el('g', {opacity: 0}, par);
      const r = el('rect', {x: a.x, y: a.y, width: a.w, height: a.h, rx: 16, fill: FILL[a.fill] || FILL.soft}, g);
      if (a.fill === 'soft') { r.setAttribute('stroke', '#E1E6DA'); r.setAttribute('stroke-width', 2); }
      else r.setAttribute('filter', 'url(#sh)');
      refs[a.id] = r;
      if (a.text) {
        const t = el('text', {x: a.x + a.w / 2, y: a.y + a.h / 2 + (a.s || 34) * .36, 'text-anchor': 'middle', 'font-family': 'Mukta', 'font-weight': a.b || 700, 'font-size': a.s || 34, fill: a.tc === 'lime' ? PRC.lime : PRC.ink}, g);
        t.textContent = a.text; fitText(t, a.w - 40); refs[a.id + 't'] = t;
      }
      return p => { const e = ease(p); g.setAttribute('opacity', e); g.setAttribute('transform', p < 1 ? `translate(0 ${14 * (1 - e)})` : ''); };
    }
    case 'chip': {
      const g = el('g', {opacity: 0}, par);
      const t = el('text', {x: a.x + 14, y: a.y, 'font-family': 'Mukta', 'font-weight': 700, 'font-size': 21, fill: a.c === 'ink' ? PRC.lime : '#fff'});
      t.textContent = a.text; g.appendChild(t);
      const w = t.getComputedTextLength();
      g.insertBefore(el('rect', {x: a.x, y: a.y - 25, width: w + 28, height: 34, rx: 17, fill: a.c === 'ink' ? PRC.ink : PRC.red}), t);
      refs[a.id] = t;
      return p => g.setAttribute('opacity', ease(p));
    }
    case 'grid': {
      const g = el('g', {}, par), c = a.size / 10, cells = [];
      for (let i = 0; i < 100; i++) cells.push(el('rect', {x: a.x + (i % 10) * c, y: a.y + Math.floor(i / 10) * c, width: c - 4, height: c - 4, rx: 3, fill: '#EDF0F4', opacity: 0}, g));
      const lab = el('text', {x: a.x + a.size / 2, y: a.y + a.size + 34, 'text-anchor': 'middle', 'font-family': 'Mukta', 'font-weight': 700, 'font-size': 26, fill: PRC.ink, opacity: 0}, g);
      lab.textContent = `100 में से ${a.n}  =  ${a.n}%`;
      refs[a.id] = g;
      return p => {
        const show = clamp(p / .3), k = Math.round(a.n * clamp((p - .3) / .6));
        cells.forEach((r, i) => { r.setAttribute('opacity', show); r.setAttribute('fill', i < k ? '#C9F24D' : '#EDF0F4'); r.setAttribute('stroke', i < k ? '#0B0E14' : 'none'); });
        lab.setAttribute('opacity', clamp((p - .85) / .15));
      };
    }
    case 'pie': {
      const g = el('g', {}, par);
      el('circle', {cx: a.cx, cy: a.cy, r: a.r, fill: '#EDF0F4', stroke: PRC.ink, 'stroke-width': 3}, g);
      const w = el('path', {fill: '#C9F24D', stroke: PRC.ink, 'stroke-width': 3}, g);
      for (let i = 0; i < a.n; i++) { const an = -Math.PI / 2 + i * 2 * Math.PI / a.n; el('line', {x1: a.cx, y1: a.cy, x2: a.cx + a.r * Math.cos(an), y2: a.cy + a.r * Math.sin(an), stroke: '#9aa3b2', 'stroke-width': 2}, g); }
      const lab = el('text', {x: a.cx, y: a.cy + a.r + 32, 'text-anchor': 'middle', 'font-family': 'Mukta', 'font-weight': 700, 'font-size': 26, fill: PRC.ink, opacity: 0}, g);
      lab.textContent = `${a.n} में से ${a.k} भाग`;
      refs[a.id] = g;
      return p => {
        const ang = 2 * Math.PI * a.k / a.n * ease(p), s0 = -Math.PI / 2, e0 = s0 + Math.max(.001, ang);
        w.setAttribute('d', `M${a.cx} ${a.cy} L${a.cx} ${a.cy - a.r} A${a.r} ${a.r} 0 ${ang > Math.PI ? 1 : 0} 1 ${a.cx + a.r * Math.cos(e0)} ${a.cy + a.r * Math.sin(e0)} Z`);
        lab.setAttribute('opacity', clamp((p - .7) / .3));
      };
    }
    case 'bars': {
      const g = el('g', {}, par), n = a.vals.length, bars = [];
      el('line', {x1: a.x - 14, y1: a.y, x2: a.x + n * a.w + (n - 1) * a.gap + 14, y2: a.y, stroke: PRC.ink, 'stroke-width': 3}, g);
      a.vals.forEach((v, i) => {
        const x = a.x + i * (a.w + a.gap), H = a.h * v / a.max;
        const r = el('rect', {x, y: a.y, width: a.w, height: 0, rx: 6, fill: FILL[a.cols[i]] || FILL.mute, stroke: PRC.ink, 'stroke-width': 2.5}, g);
        const t = el('text', {x: x + a.w / 2, y: a.y + 36, 'text-anchor': 'middle', 'font-family': 'Mukta', 'font-weight': 800, 'font-size': 28, fill: PRC.ink, opacity: 0}, g);
        t.textContent = a.labels[i]; bars.push({r, t, H});
      });
      refs[a.id] = g;
      return p => bars.forEach((b, i) => { const q = ease(clamp(p * 1.7 - i * .35)); b.r.setAttribute('y', a.y - b.H * q); b.r.setAttribute('height', b.H * q); b.t.setAttribute('opacity', q); });
    }
    case 'hbar': {
      const g = el('g', {}, par), tot = a.parts.reduce((s, x) => s + x.v, 0); let x = a.x; const segs = [];
      for (const pt of a.parts) {
        const w = a.w * pt.v / tot;
        const r = el('rect', {x, y: a.y, width: 0, height: a.h, fill: FILL[pt.c] || FILL.mute, stroke: PRC.ink, 'stroke-width': 2.5}, g);
        const t = el('text', {x: x + w / 2, y: a.y + a.h / 2 + 9, 'text-anchor': 'middle', 'font-family': 'Mukta', 'font-weight': 800, 'font-size': 24, fill: PRC.ink, opacity: 0}, g);
        t.textContent = pt.label; segs.push({r, t, x, w}); x += w;
      }
      for (const s of segs) if (s.t.getComputedTextLength() > s.w - 12) s.t.setAttribute('y', a.y - 12);
      refs[a.id] = g;
      return p => { let acc = 0; const total = a.w * clamp(p / .85);
        for (const s of segs) { const ww = Math.max(0, Math.min(s.w, total - acc)); s.r.setAttribute('width', ww); s.t.setAttribute('opacity', ww >= s.w - .5 ? 1 : 0); acc += s.w; } };
    }
    case 'ul': {
      const b = bb(a.ref, a.sub); if (!b) return () => {};
      const e = refs[a.ref], fsz = Number(e.getAttribute('font-size')) || 0;
      const y = e.tagName === 'text' && e.getAttribute('y') ? Number(e.getAttribute('y')) + fsz * .2 + 4 : b.y + b.height + 2;
      return stroke(`M${b.x - 6} ${y + jit(3)} Q${b.x + b.width / 2} ${y + 5 + jit(4)} ${b.x + b.width + 8} ${y - 1 + jit(3)}`, P || PENC[a.c] || PENC.red, 5, par);
    }
    case 'circ': {
      const b = bb(a.ref, a.sub); if (!b) return () => {};
      const cx = b.x + b.width / 2, cy = b.y + b.height / 2, Rx = b.width / 2 + 16, Ry = b.height / 2 + 10, ph = Math.random() * 6;
      let d = ''; const N = 56, a0 = -2.4;
      for (let i = 0; i <= N; i++) { const th = a0 + i / N * Math.PI * 2 * 1.1, k = 1 + .05 * Math.sin(3 * th + ph) + i / N * .06;
        d += (i ? 'L' : 'M') + (cx + Rx * k * Math.cos(th)).toFixed(1) + ' ' + (cy + Ry * k * Math.sin(th)).toFixed(1); }
      return stroke(d, P || PENC[a.c] || PENC.red, 4, par);
    }
    case 'box': {
      const b = bb(a.ref, a.sub); if (!b) return () => {};
      const p = 10, x0 = b.x - p, y0 = b.y - p + 2, x1 = b.x + b.width + p, y1 = b.y + b.height + p - 2;
      return stroke(`M${x0 + jit(4)} ${y0 + jit(4)} L${x1 + jit(4)} ${y0 + jit(4)} L${x1 + jit(4)} ${y1 + jit(4)} L${x0 + jit(4)} ${y1 + jit(4)} L${x0 + 4} ${y0 - 6}`, P || PENC[a.c] || PENC.green, 4, par);
    }
    case 'hl': {
      const b = bb(a.ref, a.sub), e = refs[a.ref]; if (!b) return () => {};
      const r = el('rect', {x: b.x - 6, y: b.y + b.height * .18, width: 0, height: b.height * .78, rx: 4, fill: '#C9F24D', opacity: .65});
      e.parentNode.insertBefore(r, e);
      return p => { r.setAttribute('width', (b.width + 12) * ease(p)); return {x: b.x - 6 + (b.width + 12) * ease(p), y: b.y + b.height * .6}; };
    }
    case 'cut': {
      const b = bb(a.ref, a.sub); if (!b) return () => {};
      return stroke(`M${b.x - 3} ${b.y + b.height - 8} L${b.x + b.width + 4} ${b.y + 10}`, P || PENC[a.c] || PENC.red, 4, par);
    }
    case 'arrow': {
      const {x1, y1, x2, y2} = a, mx = (x1 + x2) / 2, my = (y1 + y2) / 2, dx = x2 - x1, dy = y2 - y1, L = Math.hypot(dx, dy) || 1;
      const cx = mx - dy / L * 12, cy = my + dx / L * 12, an = Math.atan2(y2 - cy, x2 - cx), h = 16;
      const d = `M${x1} ${y1} Q${cx} ${cy} ${x2} ${y2} M${x2 - h * Math.cos(an - .5)} ${y2 - h * Math.sin(an - .5)} L${x2} ${y2} L${x2 - h * Math.cos(an + .5)} ${y2 - h * Math.sin(an + .5)}`;
      return stroke(d, P || PENC[a.c] || PENC.red, 4, par);
    }
    case 'line': return stroke(`M${a.x1} ${a.y1 + jit(2)} L${a.x2} ${a.y2 + jit(2)}`, P || PENC[a.c] || PENC.ink, 3.5, par);
    case 'tick': return stroke(`M${a.x - 18} ${a.y} L${a.x - 4} ${a.y + 16} L${a.x + 24} ${a.y - 22}`, P || PENC[a.c] || PENC.green, 6, par);
    case 'star': {
      let d = ''; for (let i = 0; i <= 10; i++) { const r = i % 2 ? 11 : 26, an = -Math.PI / 2 + i * Math.PI / 5; d += (i ? 'L' : 'M') + (a.x + r * Math.cos(an)).toFixed(1) + ' ' + (a.y + r * Math.sin(an)).toFixed(1); }
      return stroke(d, P || PENC[a.c] || PENC.red, 4, par);
    }
    case 'clear': {
      const old = [...par.childNodes]; refs = {}; lastEnd = 0;
      return p => { for (const n of old) { n.setAttribute && n.setAttribute('opacity', 1 - p); if (p >= 1) n.remove(); } };
    }
  }
  return () => {};
}

/* ---------- पेन ---------- */
const pen = {x: 600, y: 900, tx: 600, ty: 900, vis: 0, idle: 9};
function penTo(pt, col) { if (!pt) return; pen.tx = pt.x; pen.ty = pt.y; pen.idle = 0; PENT.setAttribute('fill', col); }
function penFrame(dt) {
  pen.idle += dt;
  const k = Math.min(1, dt * 22);
  pen.x += (pen.tx - pen.x) * k; pen.y += (pen.ty - pen.y) * k;
  const want = pen.idle < .7 ? 1 : 0; pen.vis += (want - pen.vis) * Math.min(1, dt * 8);
  PEN.setAttribute('transform', `translate(${pen.x.toFixed(1)} ${pen.y.toFixed(1)})`);
  PEN.setAttribute('opacity', pen.vis.toFixed(2));
}
function run(sch, t, par, pc) {
  for (const x of sch.acts) {
    if (t < x.st) break;
    if (!x.u) x.u = mk(x.a, par, pc);
    const p = clamp((t - x.st) / x.dur);
    if (p !== x.lp) { const pt = x.u(p); x.lp = p; if (PEN_T.has(x.a.t) && p < 1 && pt) penTo(pt, pc || PENC[x.a.c] || (x.a.t === 'box' || x.a.t === 'tick' ? PENC.green : x.a.t === 'w' || x.a.t === 'frac' || x.a.t === 'line' ? PENC.ink : PENC.red)); }
  }
}
const finish = (acts, par) => run(plan(acts, 0), 1e9, par);   // बिना एनिमेशन सीधे पूरा लिख दो

/* ---------- आवाज़ ----------
   घड़ी का नियम: au 'playing' आने पर ही घड़ी audio.currentTime से चलती है।
   play माँगा पर 2.5 s तक नहीं बजा, या error → बिना आवाज़ वाला मोड (dt से घड़ी)। रुका (pause) हो तो घड़ी भी रुकी। */
const BLOB = {};
const au = new Audio(); au.preload = 'auto';
const A = {st: 'idle', wait: 0};      // idle | wait | play | dead
let rate = 1;
au.addEventListener('playing', () => { if (A.st !== 'dead') { A.st = 'play'; S.blk = 0; } });
au.addEventListener('error', () => { if (A.st !== 'idle') blocked(); });
// आवाज़ नहीं बज पाई (फ़ोन ने रोकी / फ़ाइल नहीं): चुपचाप आगे न बढ़ो — रुककर "▶ दबाइए" कहो। एक ही हिस्से पर 3 बार फेल हो तभी बिना-आवाज़ चलाओ
function blocked() {
  S.blk = (S.blk || 0) + 1;
  if (S.blk > 3 || S.phase !== 'scene') { A.st = 'dead'; return; }
  A.st = 'wait'; A.wait = 0; S.playing = false; au.pause();
  $('ppi').innerHTML = '<path d="M7 4l13 8-13 8z"/>'; $('pp').classList.add('pulse');
  cap('🔊 आवाज़ नहीं बज रही — ▶ दबाइए। टीचर बोलकर ही समझाएँगे।', 1);
}
function setSrc(k) { A.st = 'wait'; A.wait = 0; au.src = BLOB[k] || ('audio/' + k + '.mp3'); au.playbackRate = rate; try { au.preservesPitch = true; } catch (_) {} }
function auPlay() { if (A.st === 'dead') return; A.wait = 0; if (A.st === 'play') A.st = 'wait'; au.playbackRate = rate; const pr = au.play(); if (pr) pr.catch(() => { blocked(); }); }
async function loadAudio() {
  const keys = Object.keys(DUR);
  let done = 0, bytes = 0;
  await Promise.all(keys.map(async k => {
    try { const r = await fetch('audio/' + k + '.mp3'); const b = await r.blob(); BLOB[k] = URL.createObjectURL(b); bytes += b.size; }
    catch (_) { BLOB[k] = 'audio/' + k + '.mp3'; }
    done++; $('ld').textContent = `आवाज़ लोड हो रही है: ${done}/${keys.length} (${(bytes / 1048576).toFixed(1)} MB)`;
  }));
}

/* ---------- दृश्य-इंजन ---------- */
const LV = {1: '🏃 तेज़', 2: '🚶 सामान्य', 3: '🐢 बिल्कुल शुरू से'};
const S = {phase: 'idle', playing: false, scene: null, bi: 0, t: 0, sch: null, done: null, last: 0, dq: null, prev: null,
  depth: 2, used: {}, unit: null, pi: 0, streak: 0, wrongs: 0, nq: 0, rounds: 0, qLeft: QMAX};
const beat = () => S.scene.beats[S.bi];
function cap(s, alert) { const c = $('cap'); c.firstElementChild.textContent = alert ? s : ''; c.classList.toggle('show', !!alert); }   // आवाज़ का पाठ नीचे नहीं; केवल ज़रूरी सूचना
function head(top, title) { $('hn').textContent = top; $('ht').textContent = title; }
function clearBoard() { L1.replaceChildren(); M2.replaceChildren(); L2.replaceChildren(); refs = {}; lastEnd = 0; }
function steps(k) { [...$('steps').children].forEach((e, i) => e.className = i < k ? 'done' : i === k ? 'on' : ''); }
function dots() { $('dots').innerHTML = [0, 1].map(i => `<i class="${i < S.streak ? 'on' : ''}"></i>`).join(''); }

// scene = {beats:[{key, say, acts}], clear, top, title}
function play(scene, done) {
  hideDock(); S.scene = scene; S.bi = 0; S.done = done; S.phase = 'scene';
  if (scene.clear) clearBoard();
  if (scene.title) head(scene.top || '', scene.title);
  startBeat(); setPlaying(true);
}
function startBeat() {
  const b = beat(); S.sch = plan(b.acts || [], DUR[b.key] || 2); S.t = 0; cap(b.say || '');
  setSrc(b.key); if (S.playing) auPlay();
}
function nextBeat() {
  S.bi++;
  if (S.bi >= S.scene.beats.length) { S.phase = 'idle'; au.pause(); A.st = 'idle'; const d = S.done; S.done = null; d && d(); return; }
  startBeat();
}
function replay() {
  if (S.phase !== 'scene' || !S.scene) return;
  // इस हिस्से को शुरू से: बोर्ड को उस हिस्से से पहले की हालत में नहीं ला सकते, इसलिए हिस्से के अपने tत्व हटाकर फिर से
  const sc = S.scene, d = S.done;
  if (sc.clear) { play(sc, d); return; }
  S.bi = Math.max(0, S.bi - 1); startBeat(); setPlaying(true);
}
function setPlaying(v) {
  S.playing = v;
  $('ppi').innerHTML = v ? '<path d="M7 5v14M17 5v14"/>' : '<path d="M7 4l13 8-13 8z"/>';
  $('pp').classList.remove('pulse');
  if (S.phase === 'scene') { if (v) { if (!au.ended) auPlay(); } else au.pause(); }
}
function toggle() {
  if (S.phase === 'doubt' || S.phase === 'doubtDone') { endDoubt(); return; }
  if (S.phase !== 'scene') return;
  setPlaying(!S.playing);
}

/* ---------- पाठ का क्रम ---------- */
const beatsOf = u => u.beats.map(b => ({key: b.key, say: b.say, acts: b.acts}));
const say = k => ({key: k, say: DATA.says[k], acts: []});
function pickUnit(depth) {            // उस गहराई का अगला नया उदाहरण (a फिर b फिर a…)
  const n = (S.used[depth] || 0); S.used[depth] = n + 1;
  return 'd' + depth + (n % 2 ? 'b' : 'a');
}
function explain(opener, doneCb) {
  S.ctx = opener === 'more' ? 'more' : 'explain';
  const id = pickUnit(S.depth), u = FLOW.units[id]; S.unit = id; S.rounds++;
  steps(0);
  const beats = (opener ? [say(opener)] : []).concat(beatsOf(u));
  play({beats, clear: true, top: `स्तर: ${LV[S.depth]}`, title: u.title}, doneCb || gateCheck);
}
function gateCheck() {   // तीन बटन नीचे हमेशा रहते हैं; यहाँ बस "समझ आया?" पूछकर रुकता है
  S.phase = 'gate'; S.ctx = 'gate';
  play1('check', () => { S.phase = 'gate'; S.ctx = 'gate'; cap('समझ आया? नीचे के बटनों में से चुनिए।', 1); });
}
// समझ आ गया: छात्र से पूछने से पहले टीचर इसी गहराई का एक और उदाहरण ख़ुद हल करके दिखाए (सवाल कम, समझाना ज़्यादा)
// Level up: बात आसानी से समझ आ रही है → एक स्तर तेज़ (🐢→🚶→🏃), नए उदाहरण से; सबसे तेज़ पर हों तो सीधे अभ्यास
// Level down: और आसान, अंक-दर-अंक (⚡→🚶→🐢)। सबसे आसान पर हों तो उसी स्तर का अगला उदाहरण
function levelDown() {
  if (S.depth >= 3) { reExplain(); return; }
  S.depth++; explain('again');
}
function levelUp() {
  if (S.depth <= 1) { practiceIntro(); return; }
  S.depth--; explain('up');
}
function afterUnderstood() {
  S.moreDone = S.moreDone || {};
  if ((S.used[S.depth] || 0) === 1 && !S.moreDone[S.depth]) { S.moreDone[S.depth] = 1; explain('more', practiceIntro); }
  else practiceIntro();
}
function play1(k, done) { // एक क्लिप, बोर्ड वही रहे
  hideDock(); S.scene = {beats: [say(k)]}; S.bi = 0; S.done = done; S.phase = 'scene'; startBeat(); setPlaying(true);
}
function practiceIntro() { S.ctx = 'practice'; S.wrongs = 0; steps(1); play1('pintro', ask1); }
function ask1() {
  const P = FLOW.practice, q = P[S.pi % P.length]; S.cur = q; S.nq++;
  const acts = [
    {t: 'chip', id: 'ch', text: q.chip || `अभ्यास ${S.nq}  ·  अब आपकी बारी`, x: 40, y: 150, c: q.chip ? 'red' : 'ink'},
    {t: 'card', id: 'qq', x: 40, y: 178, w: 640, h: 100, fill: 'soft', text: q.card || (q.q + '  =  ?'), s: 44, tc: 'ink', b: 700}];
  play({beats: [{key: 'q_' + q.id, say: q.say, acts}], clear: true, top: `अभ्यास · लगातार 2 सही = पक्का`, title: 'अब आप हल करो'}, showPad);
}
function showPad() {
  S.phase = 'pad'; $('pd').textContent = ''; $('pd').classList.remove('bad');
  cap('उत्तर लिखो, फिर ✓ दबाओ। कॉपी पर हल कर लो — कोई जल्दी नहीं।', 1);
  showDock('pad');
}
function feedback(ok) {
  const fx = $('fx'); fx.className = ''; fx.replaceChildren(); void fx.offsetWidth; fx.className = ok ? 'ok' : 'bad';
  const st = document.createElement('div'); st.className = 'st'; st.textContent = ok ? (S.streak >= 2 ? 'पक्का! 🎉' : 'सही ✓') : 'ग़लत — कोई बात नहीं'; fx.appendChild(st);
  if (ok) for (let i = 0; i < 26; i++) {
    const c = document.createElement('i'); c.className = 'cf'; const a = Math.random() * Math.PI * 2, d = 90 + Math.random() * 190;
    c.style.cssText = `--x:${Math.cos(a) * d}px;--y:${Math.sin(a) * d * .8 + 60}px;--r:${Math.random() * 720 - 360}deg;--c:${['#FFD84A','#2ECC71','#22C1E8','#FF7A59','#B28DFF'][i % 5]};animation-delay:${Math.random() * .12}s`;
    fx.appendChild(c);
  } else { const w = $('wrap'); w.classList.remove('shake'); void w.offsetWidth; w.classList.add('shake'); }
  try { navigator.vibrate && navigator.vibrate(ok ? [25, 40, 25] : [90]); } catch (_) {}
  setTimeout(() => { fx.className = ''; fx.replaceChildren(); }, 1400);
}
function check(ans) {
  const q = S.cur, ok = Math.abs(parseFloat(ans) - parseFloat(q.ans)) < 1e-9;
  hideDock(); S.pi++;
  const y = 340, mine = [{t: 'w', id: 'my', text: `आपका उत्तर: ${ans}`, x: 60, y, s: 40, c: ok ? 'green' : 'red'}];
  if (ok) {
    S.streak++; S.wrongs = 0; dots(); feedback(true);
    mine.push({t: 'tick', x: lastEndAfter(mine) + 40, y: y - 14});
    if (S.streak >= 2) { play({beats: [{key: 'master', say: DATA.says.master, acts: mine}]}, gateMaster); return; }
    play({beats: [{key: S.streak === 1 ? 'right1' : 'right2', say: DATA.says[S.streak === 1 ? 'right1' : 'right2'], acts: mine}]}, ask1);
  } else {
    S.streak = 0; S.wrongs++; dots(); feedback(false);
    mine.push({t: 'w', text: `✗   सही: ${q.ans}`, x: 420, y, s: 40, c: 'red'});
    const sol = {key: 's_' + q.id, say: q.sol, acts: q.solacts};
    play({beats: [{key: 'wrong', say: DATA.says.wrong, acts: mine}, sol]}, () => {
      if (S.wrongs >= 2) { S.wrongs = 0; reExplain(); } else ask1();
    });
  }
}
// अभ्यास न बने तो ग़लत लिखने की मजबूरी नहीं: छोड़ो, या वही सवाल टीचर से हल करवाओ। दोनों में न ग़लती गिनी जाती है, न "लगातार सही" टूटता है।
function padLeave(explainIt) {
  if (S.phase !== 'pad') return;
  const q = S.cur; hideDock(); S.pi++; S.nq--;
  if (explainIt) play({beats: [{key: 's_' + q.id, say: q.sol, acts: q.solacts}]}, ask1); else ask1();
}
function lastEndAfter(acts) { // tick की जगह: उत्तर-पाठ की अनुमानित चौड़ाई
  const t = el('text', {'font-family': 'Kalam', 'font-size': 40}, L1); t.textContent = acts[0].text; const w = t.getComputedTextLength(); t.remove(); return 60 + w;
}
function reExplain() {            // दो बार चूक: उसी गहराई का नया उदाहरण, न बचा हो तो और गहरा
  const n = S.used[S.depth] || 0;
  if (n >= 2) S.depth = Math.min(3, S.depth + 1);
  explain('again');
}
function gateMaster() {
  steps(2);
  showGate('🎉 लगातार 2 सही!', [
    ['➜ आगे बढ़ो', () => play1('next', finishAll)],
    ['🔁 एक बार और अभ्यास', () => { S.streak = 0; dots(); ask1(); }]
  ]);
}
function finishAll() { S.ctx = 'end'; S.phase = 'end'; steps(3); $('endsum').textContent = `${S.nq} सवाल हल किए · ${S.rounds} बार समझाया गया`; $('end').hidden = false; }

/* ---------- नीचे की पट्टी: गेट / नंबर-पैड ---------- */
// ---- नीचे के तीन बटन: पाठ खुलते ही, हर समय (समझाइश के बीच में भी)
function triOn() { return S.phase === 'scene' || S.phase === 'gate' || S.phase === 'pad'; }
function triGo(kind) {
  if (S.phase === 'pad' && (kind === 'ok' || kind === 'no')) { if (!S.triT || Date.now() - S.triT > 500) { S.triT = Date.now(); padLeave(kind === 'no'); triUI(); } return; }
  if (!triOn() || S.ctx === 'end' || (S.triT && Date.now() - S.triT < 500)) return;
  if (kind === 'ok' && (S.ctx === 'practice' || !S.ctx)) return;
  S.triT = Date.now(); hideDock(); $('sheet').classList.remove('on');
  if (kind === 'ok') { if (S.ctx === 'intro') explain(null); else if (S.ctx === 'more') practiceIntro(); else afterUnderstood(); }
  else if (kind === 'no') reExplain();                       // इसी स्तर पर नया उदाहरण (दोनों बीत चुके हों तो एक पायदान आसान)
  else if (kind === 'down') levelDown();
  else levelUp();
}
function triUI() {
  document.body.classList.toggle('padmode', S.phase === 'pad');
  const on = triOn() && S.ctx && S.ctx !== 'end';
  // उत्तर लिखते समय बाएँ के दोनों बटन "स्किप करें" / "आप समझाइए" बन जाते हैं (नई पट्टी नहीं, ताकि सवाल वाला बोर्ड छोटा न हो)
  const pad = S.phase === 'pad';
  if (pad !== S.padUI) {
    S.padUI = pad;
    $('bOk').innerHTML = pad ? '<span>➜ स्किप<br>करें</span>' : '<i>✓</i><span>समझ गया</span>';
    $('bNo').innerHTML = pad ? '<span>✋ आप<br>समझाइए</span>' : '<i>✗</i><span>नहीं समझा</span>';
    $('bOk').classList.toggle('stack', pad); $('bNo').classList.toggle('stack', pad);
  }
  $('bOk').disabled = !on || (S.ctx === 'practice' && !pad); $('bNo').disabled = !on; $('bUp').disabled = !on; $('bDn').disabled = !on;
  $('lvlnow').innerHTML = `आपका समझने का स्तर: <b>${LV[S.depth]}</b>`;
}
$('bOk').onclick = () => triGo('ok'); $('bNo').onclick = () => triGo('no'); $('bUp').onclick = () => triGo('up'); $('bDn').onclick = () => triGo('down');
setInterval(triUI, 250); triUI();
function showGate(title, opts) {
  S.phase = 'gate'; $('gt').textContent = title; const box = $('gb'); box.replaceChildren();
  box.className = opts.length === 3 ? 'g3' : '';
  opts.forEach(([lab, fn, cls], i) => { const b = document.createElement('button'); b.className = 'btn' + (cls ? ' ' + cls : i ? ' sec' : ''); b.textContent = lab; b.onclick = () => { if (S.phase === 'gate') fn(); }; box.appendChild(b); });
  S.gate = {title, opts}; showDock('gate');
}
function showDock(w) { $('dock').className = 'on ' + w; $('cap').classList.toggle('sm', true); }
function hideDock() { $('dock').className = ''; $('cap').classList.remove('sm'); }
$('pad').onclick = e => {
  const k = e.target.closest('button'); if (!k || S.phase !== 'pad') return;
  const d = $('pd'); let v = d.textContent; d.classList.remove('bad');
  if (k.dataset.k === 'del') v = v.slice(0, -1);
  else if (k.dataset.k === 'ok') { if (!v || v === '.') { d.classList.add('bad'); return; } check(v); return; }
  else if (k.dataset.k === '.') { if (!v.includes('.') && v.length < 7) v += v ? '.' : '0.'; }
  else if (v.length < 7) v = (v === '0' ? '' : v) + k.dataset.k;
  d.textContent = v;
};

/* ---------- मुख्य लूप ---------- */
function frame(ts) {
  const dt = Math.min(.1, (ts - (S.last || ts)) / 1000); S.last = ts;
  if (S.playing && S.phase === 'scene' && S.sch) {
    if (A.st === 'play') { S.t = au.ended ? S.t + dt : au.currentTime; }
    else if (A.st === 'wait') { A.wait += dt; if (A.wait > 2.5) blocked(); }
    else if (A.st === 'dead') S.t += dt * rate;
    run(S.sch, S.t, L1);
    const audioDone = A.st === 'dead' || au.ended;
    if (S.t >= S.sch.end && audioDone) nextBeat();
  }
  if (S.dq) { S.dq.t += dt; run(S.dq, S.dq.t, S.dq.par || L2, PENC.pur); if (S.dq.marks) run(S.dq.marks, S.dq.t, M2, PENC.pur); }
  penFrame(dt);
  requestAnimationFrame(frame);
}

/* ---------- डाउट (एक सत्र में 20 सवाल) ---------- */
function limUI() {
  const lim = $('lim'), n = S.qLeft;
  lim.className = 'lim' + (n ? '' : ' no');
  lim.textContent = n ? `इस सत्र में ${QMAX} में से ${n} सवाल बाकी।` : `इस सत्र के ${QMAX} सवाल पूरे हो गए। पाठ दोबारा खोलने पर फिर मिलेंगे।`;
  $('send').disabled = !n; $('askn').textContent = `${n}/${QMAX}`;
  trkUI();
}
let _lastLeft = null;
function trkUI() {
  const n = S.qLeft, used = QMAX - n, pct = n / QMAX * 100, t = $('trk');
  const col = pct >= 60 ? '#2ECC71' : pct >= 35 ? '#F5D000' : pct >= 15 ? '#FF9A1F' : '#F0403C';   // हरा → पीला → नारंगी → लाल (बैटरी जैसा)
  t.style.setProperty('--tc', col); $('trkfill').style.width = pct + '%'; t.classList.toggle('low', pct < 15);
  $('trkn').innerHTML = `${n}<small>/${QMAX} बचे · ${used} पूछे</small>`;
  t.title = `${QMAX} डाउट उपलब्ध · ${used} पूछे · ${n} बचे`;
  if (_lastLeft !== null && _lastLeft !== n) { t.classList.remove('hit'); void t.offsetWidth; t.classList.add('hit'); }
  _lastLeft = n;
}
let sample = null, tts = null, dict = null;
function slideContext() {
  const items = [];
  for (const [id, e] of Object.entries(refs)) if (e.tagName === 'text' && e.textContent.trim()) items.push(`${id}: ${e.textContent.trim()}`);
  const said = S.scene ? S.scene.beats.slice(0, S.bi + 1).map(b => b.say).join(' ') : '';
  return {items, said};
}
function prompt(q) {
  const {items, said} = slideContext();
  const pyq = PYQ.map(p => `- ${p.exam} ${p.year}: ${p.q} | विकल्प: ${p.opts.join(' / ')} | उत्तर: ${p.ans}`).join('\n');
  const lv = S.depth === 3 ? 'यह छात्र गणित में कमज़ोर है: हर गुणा/भाग/घटाना अंक-दर-अंक, हासिल के साथ समझाओ।' : S.depth === 2 ? 'छात्र सामान्य स्तर का है: हर कदम अलग-अलग बताओ।' : 'छात्र तेज़ है: छोटा और सीधा।';
  return `तुम "ALFA AI टीचर" हो — बिहार पुलिस सिपाही, SSC GD और रेलवे की तैयारी करने वाले छात्रों को गणित पढ़ाने वाले दोस्ताना, धैर्यवान शिक्षक। अभी "किसी संख्या का x% निकालना" का पाठ चल रहा था, छात्र ने उसे रोककर सवाल पूछा है। ${lv}

नियम:
1. भाषा सरल बोलचाल की हिंदी, देवनागरी में। उर्दू-फ़ारसी भारी शब्द नहीं। सामने बैठे बच्चे से बात करने जैसा लहजा।
2. जवाब प्रतिशत और इस पाठ से जुड़ा रखो। सवाल किसी दूसरे विषय का हो तो प्यार से कहो कि यह पाठ प्रतिशत का है, और offtopic true रखो।
3. हर गणना पहले मन में दोबारा जाँचो; ग़लत अंक बिल्कुल नहीं।
4. "board": 1 से 4 छोटी पंक्तियाँ, हर पंक्ति 24 अक्षर से कम — बोर्ड पर हाथ से लिखने लायक steps (अंक, %, ×, ÷, =, → चलेंगे; पूरा वाक्य नहीं)।
5. "speak": 2 से 5 छोटे वाक्य, 380 अक्षर से कम — धीरे-धीरे बोलकर समझाने के लिए; % चिह्न या अंक मत लिखो, संख्या शब्दों में लिखो (जैसे "साढ़े बारह प्रतिशत")।
6. "mark": बोर्ड पर पहले से लिखी चीज़ों में से 0 से 2 के id, जिन पर घेरा लगाने से जवाब समझ में आए। केवल नीचे दी सूची के id।

बोर्ड पर अभी लिखा है (id: पाठ):
${items.join('\n') || '(अभी कुछ नहीं)'}

टीचर ने अभी तक बोला: ${said}

मुख्य बातें: x% = x/100; "का" = गुणा; ÷100 = आख़िरी दो शून्य हटाना; 10% = आख़िरी शून्य हटाना; 25% = ÷4; 50% = आधा; 5% = 10% का आधा।

परीक्षाओं में पूछे गए असली प्रश्न (ज़रूरत हो तो इन्हीं से उदाहरण दो):
${pyq}

छात्र का सवाल: "${q}"

केवल यह JSON लौटाओ, और कुछ नहीं:
{"speak": "…", "board": ["…", "…"], "mark": ["id"], "offtopic": false}`;
}
// डाउट की आवाज़: पहले फ़ोन/कंप्यूटर की अपनी हिंदी आवाज़ (मुफ़्त); वह न हो तो Claude की आवाज़।
let VOICE = null, voiceTried = false;
function hiVoice() {
  return new Promise(res => {
    if (!('speechSynthesis' in window)) return res(null);
    const pick = () => { const vs = speechSynthesis.getVoices(); return vs.find(v => /^hi([-_]IN)?$/i.test(v.lang)) || vs.find(v => /^hi/i.test(v.lang)) || null; };
    const v = pick(); if (v || voiceTried) return res(v);
    let done = false; const fin = () => { if (done) return; done = true; voiceTried = true; res(pick()); };
    speechSynthesis.addEventListener('voiceschanged', fin, {once: true}); setTimeout(fin, 1200);
  });
}
async function speakOut(text) {
  VOICE = await hiVoice();
  if (VOICE) { $('vsrc').textContent = '🔊 फ़ोन की आवाज़'; return phoneSpeak(text); }
  if (tts) { $('vsrc').textContent = '🔊 Claude की आवाज़ (फ़ोन में हिंदी आवाज़ नहीं मिली)'; return tts.speak(text, {language: 'hi'}).catch(() => {}); }
  $('vsrc').textContent = '🔇 इस डिवाइस में हिंदी आवाज़ नहीं है'; return new Promise(r => setTimeout(r, Math.max(3000, text.length * 90)));
}
function phoneSpeak(text) {
  // लंबा वाक्य एक साथ देने पर कुछ ब्राउज़र बीच में आवाज़ काट देते हैं → वाक्य-वाक्य बोलो, बीच में छोटा ठहराव
  const parts = text.split(/(?<=[।?!.])\s+/).map(s => s.trim()).filter(Boolean);
  return new Promise(res => {
    let i = 0, stop = false; speechSynthesis.cancel();
    S.spk = {cancel() { stop = true; speechSynthesis.cancel(); res(); }};
    const next = () => {
      if (stop) return; if (i >= parts.length) { S.spk = null; return res(); }
      const u = new SpeechSynthesisUtterance(parts[i++]); u.lang = VOICE.lang; try { u.voice = VOICE; } catch (_) {} u.rate = .9 * rate; u.pitch = 1;
      let ended = false; const go = () => { if (ended) return; ended = true; setTimeout(next, 350); };
      u.onend = go; u.onerror = go; setTimeout(go, Math.max(4000, u.text.length * 150));
      speechSynthesis.speak(u);
    };
    next();
  });
}
function stopSpeak() { try { S.spk && S.spk.cancel(); } catch (_) {} try { tts && tts.stop(); } catch (_) {} try { speechSynthesis.cancel(); } catch (_) {} $('vsrc').textContent = ''; }
function sticky(q) {
  L2.replaceChildren(); M2.replaceChildren();
  const g = el('g', {transform: 'rotate(-1.2 360 760)', opacity: 0}, L2);
  el('rect', {x: 26, y: 588, width: 668, height: 350, rx: 6, fill: '#FFF3A3', filter: 'url(#sh)'}, g);
  el('rect', {x: 300, y: 574, width: 120, height: 30, rx: 3, fill: '#ffffff', opacity: .6}, g);
  const h = el('text', {x: 52, y: 636, 'font-family': 'Mukta', 'font-weight': 800, 'font-size': 22, fill: PRC.red}, g);
  h.textContent = '✋ आपका सवाल:';
  const qq = el('text', {x: 52 + h.getComputedTextLength() + 12, y: 636, 'font-family': 'Mukta', 'font-weight': 600, 'font-size': 22, fill: PRC.ink}, g);
  qq.textContent = q.length > 42 ? q.slice(0, 41) + '…' : q; fitText(qq, 470);
  let o = 0; const fade = () => { o = Math.min(1, o + .12); g.setAttribute('opacity', o); if (o < 1) requestAnimationFrame(fade); }; fade();
  return g;
}
async function ask(q) {
  if (S.phase === 'scene') { au.pause(); }
  S.prev = {phase: S.phase === 'doubt' || S.phase === 'doubtDone' ? (S.prev || {}).phase : S.phase, dock: $('dock').className};
  hideDock(); S.phase = 'doubt';
  const g = sticky(q);
  S.dq = {acts: plan([{t: 'w', text: 'सोच रहा हूँ…', x: 60, y: 700, s: 38}], 1.5, .3).acts, t: 0, par: g}; cap('टीचर आपका सवाल देख रहे हैं…');
  let r = null, fail = '';
  try {
    r = await sample.json(prompt(q), {modelTier: 'quick', cache: false});
    if (!r || typeof r.speak !== 'string' || !Array.isArray(r.board)) throw {code: 'invalid_json'};
  } catch (e) {
    fail = e && e.code === 'not_granted' ? 'AI को अनुमति नहीं मिली।' : e && e.code === 'rate_limited' ? 'अभी बहुत सवाल हो गए, थोड़ी देर बाद।' : 'अभी जवाब नहीं मिल पाया।';
    S.qLeft = Math.min(QMAX, S.qLeft + 1); limUI();
  }
  if (S.phase !== 'doubt') return;
  g.querySelectorAll('text[font-family="Kalam"]').forEach(n => n.remove());
  if (fail) {
    S.dq = {acts: plan([{t: 'w', text: 'माफ़ करना — ' + fail, x: 60, y: 710, s: 34}], 2).acts, t: 0, par: g};
    cap(fail + ' ▶ दबाकर पाठ आगे बढ़ाएँ।', 1); S.phase = 'doubtDone'; $('pp').classList.add('pulse'); return;
  }
  const lines = r.board.slice(0, 4).map(s => String(s).slice(0, 40));
  const acts = lines.map((s, i) => ({t: 'w', text: s, x: 60, y: 702 + i * 60, s: lines.length > 3 ? 34 : 38}));
  const speakTxt = String(r.speak).slice(0, 700);
  const estDur = Math.max(4, speakTxt.length * .08);
  const markIds = (Array.isArray(r.mark) ? r.mark : []).map(String).filter(id => refs[id]).slice(0, 2);
  const low = markIds.some(id => { const b = bb(id); return b && b.y + b.height / 2 > 560; });
  if (low) g.setAttribute('transform', 'translate(0 -462) rotate(-1.2 360 760)');
  S.dq = {acts: plan(acts, estDur, .2).acts, t: 0, marks: markIds.length ? plan(markIds.map(id => ({t: 'circ', ref: id})), estDur * .5, .8) : null, par: g};
  setTimeout(() => L2.querySelectorAll('text[font-family="Kalam"]').forEach(t => { if (t.getComputedTextLength() > 610) t.setAttribute('font-size', Number(t.getAttribute('font-size')) * 610 / t.getComputedTextLength()); }), 50);
  cap(speakTxt);
  await speakOut(speakTxt);
  if (S.phase !== 'doubt') return;
  S.phase = 'doubtDone'; cap('समझ आया? ▶ दबाओ — पाठ वहीं से आगे चलेगा।', 1); $('pp').classList.add('pulse');
}
function endDoubt() {
  if (!(S.phase === 'doubt' || S.phase === 'doubtDone')) return;
  stopSpeak(); S.dq = null;
  const kill = [...L2.childNodes, ...M2.childNodes]; let o = 1;
  const f = () => { o -= .15; kill.forEach(n => n.setAttribute && n.setAttribute('opacity', Math.max(0, o))); if (o > 0) requestAnimationFrame(f); else kill.forEach(n => n.remove()); }; f();
  const pv = S.prev || {phase: 'scene'};
  S.phase = pv.phase || 'scene';
  if (S.phase === 'gate' || S.phase === 'pad') { $('dock').className = pv.dock; $('cap').classList.add('sm'); cap(S.phase === 'pad' ? 'उत्तर लिखो, फिर ✓ दबाओ।' : 'नीचे चुनो 👇', 1); }
  else if (S.phase === 'end') $('end').hidden = false;
  else if (S.phase === 'scene') {
    // आवाज़ को जहाँ रुकी थी वहीं से चलाओ; घड़ी 'playing' आने तक रुकी रहेगी — लिखावट आगे नहीं भागेगी
    cap(beat().say || ''); setTimeout(() => setPlaying(true), 250);
  }
}

/* ---------- सवाल-शीट ---------- */
const SUG = ['% को ÷100 क्यों लिखते हैं?', '"का" का मतलब गुणा क्यों?', 'हासिल कैसे लगाते हैं?'];
function openSheet() {
  if (S.phase === 'doubt' || S.phase === 'idle' && !S.scene) return;
  S.wasPlaying = S.playing; if (S.phase === 'scene') { S.playing = false; au.pause(); $('ppi').innerHTML = '<path d="M7 4l13 8-13 8z"/>'; }
  $('err').textContent = ''; limUI(); $('sheet').classList.add('on');
}
function closeSheet(resume) {
  $('sheet').classList.remove('on'); if (dict) dict.stop().catch(() => {});
  if (resume && S.phase === 'scene' && S.wasPlaying) setPlaying(true);
}
function send() {
  const q = $('qt').value.trim();
  if (!q) { $('err').textContent = 'पहले अपना सवाल लिखो या बोलो।'; return; }
  if (!S.qLeft) { limUI(); return; }
  if (!sample) { $('err').textContent = 'AI जवाब इस पन्ने को claude.ai में खोलने पर ही चलता है।'; return; }
  S.qLeft--; limUI();
  $('qt').value = ''; closeSheet(false); $('end').hidden = true;
  ask(q);
}

/* ---------- शुरुआत ---------- */
function fit() {
  const st = $('stage'), W = st.clientWidth, H = st.clientHeight;
  const w = Math.max(160, Math.min(W, H * .75)); $('wrap').style.width = w + 'px'; $('wrap').style.height = w / .75 + 'px';
}
new ResizeObserver(fit).observe($('stage')); fit();
$('pp').onclick = toggle;
$('rep').onclick = replay;
const RATES = [.75, .9, 1, 1.15, 1.3, 1.5];
function setRate(i) { i = Math.max(0, Math.min(RATES.length - 1, i)); rate = RATES[i]; au.playbackRate = rate; $('spv').textContent = rate + '×'; $('slow').disabled = i === 0; $('fast').disabled = i === RATES.length - 1; }
$('slow').onclick = () => setRate(RATES.indexOf(rate) - 1);
$('fast').onclick = () => setRate(RATES.indexOf(rate) + 1);
setRate(4);
$('ask').onclick = openSheet;
$('endq').onclick = () => { $('end').hidden = true; S.phase = 'end'; openSheet(); };
$('again').onclick = () => { location.reload(); };
$('cancel').onclick = () => closeSheet(true);
$('send').onclick = send;
$('sug').innerHTML = SUG.map(s => `<button type="button">${s}</button>`).join('');
$('sug').onclick = e => { if (e.target.tagName === 'BUTTON') { $('qt').value = e.target.textContent; $('qt').focus(); } };
addEventListener('keydown', e => {
  if (e.target.tagName === 'TEXTAREA') return;
  if (S.phase === 'pad') { const k = e.key === 'Enter' ? 'ok' : e.key === 'Backspace' ? 'del' : /^[0-9.]$/.test(e.key) ? e.key : null; if (k) { e.preventDefault(); const b = $('pad').querySelector(`[data-k="${k}"]`); b && b.click(); } return; }
  if (e.key === ' ') { e.preventDefault(); toggle(); }
});
document.querySelectorAll('#lvl button').forEach(b => b.onclick = () => {
  S.depth = Number(b.dataset.d); $('start').hidden = true; dots(); limUI();
  try { speechSynthesis.getVoices(); } catch (_) {}
  const intro = FLOW.intro;
  S.ctx = 'intro'; play({beats: beatsOf(intro), clear: true, top: `स्तर: ${LV[S.depth]}`, title: intro.title}, () => explain(null));
});
limUI(); dots();
(async () => {
  try { await Promise.all([document.fonts.load('400 36px Kalam', 'प्रतिशत 20%'), document.fonts.load('700 36px Mukta', 'प्रतिशत 20%'), document.fonts.load('800 36px Mukta', 'प्रतिशत')]); } catch (_) {}
  await loadAudio();
  document.querySelectorAll('#lvl button').forEach(b => b.disabled = false);
  $('ld').textContent = 'हेडफ़ोन लगाएँ तो और मज़ा आएगा 🎧';
})();
requestAnimationFrame(frame);
// जाँच के लिए
window.__S = S; window.__T = {afterUnderstood, ask1, check, gateCheck, explain, triGo, trkUI, limUI};
window.__show = (id) => { const u = id === 'intro' ? FLOW.intro : FLOW.units[id]; clearBoard(); head('', u.title); u.beats.forEach(b => finish(b.acts, L1)); S.phase = 'idle'; };
window.__sol = (i) => { const q = FLOW.practice[i]; clearBoard(); finish([{t: 'card', id: 'qq', x: 40, y: 178, w: 640, h: 100, fill: 'soft', text: q.card || (q.q + '  =  ?'), s: 44}], L1); finish(q.solacts, L1); };
window.__ask = (q, r) => { sample = {json: async () => r}; tts = {speak: () => new Promise(res => setTimeout(res, 3000)), stop() {}}; ask(q); };
(async () => {
  if (!window.claude) return;
  try { sample = await claude.use('sample'); } catch (_) {}
  try { tts = await claude.use('tts'); } catch (_) {}
  try { dict = await claude.use('dictation'); } catch (_) {}
  if (dict) {
    const mic = $('mic'); mic.hidden = false; let base = '';
    dict.onPartial(({text}) => { $('qt').value = (base + ' ' + text).trim(); });
    dict.onFinal(({text}) => { base = (base + ' ' + text).trim(); $('qt').value = base; });
    dict.onState(({state}) => mic.classList.toggle('on', state === 'listening'));
    mic.onclick = () => {
      if (mic.classList.contains('on')) { dict.stop().catch(() => {}); return; }
      base = $('qt').value.trim();
      dict.start().catch(e => { if (e && e.code === 'not_granted') mic.hidden = true; });
    };
  }
})();
}
