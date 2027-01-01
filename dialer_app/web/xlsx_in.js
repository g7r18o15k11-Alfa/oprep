/* Appx की "Students" Excel → फ़ॉर्म के खाने (v2.4)। फ़ाइल फ़ोन पर ही खुलती है। आधार का कॉलम कभी नहीं पढ़ा जाता।
 *   ALFAXL.read(ArrayBuffer) → [{ शीर्षक: मान }]   ·   ALFAXL.active(rows, {bc, hg}) → { list, info } */
(function (G) {
  'use strict';
  const SKIP = /aadha?ar|आधार/i;
  async function inflate(u8) {
    const s = new Blob([u8]).stream().pipeThrough(new DecompressionStream('deflate-raw')); return new Uint8Array(await new Response(s).arrayBuffer());
  }
  async function unzip(buf, want) {
    const u = new Uint8Array(buf), d = new DataView(buf); let e = u.length - 22; while (e >= 0 && d.getUint32(e, true) !== 0x06054b50) e--;
    if (e < 0) throw new Error('यह Excel (.xlsx) फ़ाइल नहीं है');
    const n = d.getUint16(e + 10, true); let p = d.getUint32(e + 16, true); const out = {}, T = new TextDecoder();
    for (let i = 0; i < n; i++) {
      const m = d.getUint16(p + 10, true), cs = d.getUint32(p + 20, true), nl = d.getUint16(p + 28, true), xl = d.getUint16(p + 30, true), cl = d.getUint16(p + 32, true), lo = d.getUint32(p + 42, true), nm = T.decode(u.subarray(p + 46, p + 46 + nl));
      if (want(nm)) { const st = lo + 30 + d.getUint16(lo + 26, true) + d.getUint16(lo + 28, true), raw = u.subarray(st, st + cs); out[nm] = T.decode(m === 8 ? await inflate(raw) : raw); }
      p += 46 + nl + xl + cl;
    }
    return out;
  }
  const un = s => s.replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&#x([0-9a-f]+);/gi, (_, h) => String.fromCodePoint(parseInt(h, 16))).replace(/&#(\d+);/g, (_, h) => String.fromCodePoint(+h)).replace(/_x000D_/g, '').replace(/&amp;/g, '&');
  const txt = x => { let s = ''; const r = /<t(?:\s[^>]*)?>([\s\S]*?)<\/t>/g; let m; x = x.replace(/<rPh[\s\S]*?<\/rPh>/g, ''); while ((m = r.exec(x))) s += m[1]; return un(s); };
  async function read(buf) {
    const z = await unzip(buf, n => /^xl\/(sharedStrings|worksheets\/sheet\d+)\.xml$/.test(n));
    const sh = Object.keys(z).filter(n => /worksheets/.test(n)).sort((a, b) => a.length - b.length || (a < b ? -1 : 1))[0]; if (!sh) throw new Error('Excel में कोई पन्ना नहीं मिला');
    const ss = []; { const r = /<si>([\s\S]*?)<\/si>|<si\/>/g; let m; while ((m = r.exec(z['xl/sharedStrings.xml'] || ''))) ss.push(m[1] || ''); }
    const rows = []; let head = null; const rr = /<row\b[^>]*?(?:\/>|>([\s\S]*?)<\/row>)/g; let m;
    while ((m = rr.exec(z[sh]))) {
      const c = {}, cr = /<c\b([^>]*?)(?:\/>|>([\s\S]*?)<\/c>)/g; let q, auto = 0;
      while ((q = cr.exec(m[1] || ''))) {
        const ref = (/\br="([A-Z]+)\d+"/.exec(q[1]) || [])[1] || String.fromCharCode(65 + auto); auto++;
        if (head && !head[ref]) continue;                          // बिना शीर्षक या आधार का कॉलम: पढ़ा ही नहीं
        const t = (/\bt="(\w+)"/.exec(q[1]) || [])[1], v = (/<v>([\s\S]*?)<\/v>/.exec(q[2] || '') || [])[1];
        c[ref] = (t === 's' ? txt(ss[+v] || '') : t === 'inlineStr' ? txt(q[2] || '') : v === undefined ? '' : un(v)).trim();
      }
      if (!head) { if (!Object.values(c).some(Boolean)) continue; head = {}; for (const k in c) if (c[k] && !SKIP.test(c[k])) head[k] = c[k]; continue; }
      const o = {}; for (const k in head) o[head[k]] = c[k] || ''; if (Object.values(o).some(Boolean)) rows.push(o);
    }
    return rows;
  }
  const CAT = { gen: 'Gen', general: 'Gen', ur: 'Gen', obc: 'OBC', ebc: 'EBC', sc: 'SC', st: 'ST' };
  const DIST = { kishanganj: 'किशनगंज', purnia: 'पूर्णिया', purnea: 'पूर्णिया', araria: 'अररिया', katihar: 'कटिहार' };
  const clean = s => String(s || '').replace(/\s+/g, ' ').trim();
  function dob(v, today) {
    const m = /^(\d{1,2})[\/.\-](\d{1,2})[\/.\-](\d{4})$/.exec(clean(v)); let iso = '';
    if (m) { const d = new Date(Date.UTC(+m[3], m[2] - 1, +m[1])); if (d.getUTCMonth() === m[2] - 1 && d.getUTCDate() === +m[1]) iso = d.toISOString().slice(0, 10); }
    const y = iso ? (today - Date.parse(iso)) / 31557600000 : -1; return y >= 14 && y <= 50 ? iso : '';
  }
  /** केवल वही भरता है जो Excel में साफ़ लिखा है। opt.bc: "BC" को OBC मानना · opt.tn: Text Number किसका ('s' छात्र, 'g' अभिभावक, '' पता नहीं: तब केवल मिलान में) · opt.hg: Standard "Homeguard" → लक्ष्य बिहार होमगार्ड */
  function active(rows, opt) {
    opt = opt || {}; const { tel, no12 } = G.ALFASync, info = { tn: 0, total: rows.length, close: 0, bc: 0, hg: 0, dob: [], cat: 0, mother: 0, cut: [] }, list = [];
    if (rows.length && !('Student Name' in rows[0] && 'status' in rows[0])) throw new Error('यह Appx की छात्रों वाली Excel नहीं लगती (Student Name और status कॉलम नहीं मिले)');
    rows.forEach((r, i) => {
      if (!/^active$/i.test(clean(r.status))) { info.close++; return; }
      let ct = ['WhatsApp Number', 'Text Number'].some(k => String(r[k] || '').replace(/\D/g, '').length >= 12 && !tel(r[k]));
      const T = k => { const a = clean(r[k]), b = clean(no12(a)); if (a !== b) ct = true; return b; }, v = { name: T('Student Name'), father: T('Father Name'), addr: T('Address'), source: 'Excel', old_roll: T('Roll Number') };   // 12 अंक का नंबर (आधार) हर खाने से पहले ही बाहर
      if (!v.name) return;
      v.dob = dob(r['Date Of Birth'], opt.now || Date.now()); if (!v.dob) { v.dob_check = 'हाँ'; info.dob.push(v.name); }
      v.gender = { male: 'पुरुष', female: 'महिला' }[clean(r.Gender).toLowerCase()] || '';
      const c = clean(r.Caste).toLowerCase(); v.cat = CAT[c] || ''; if (c === 'bc') { info.bc++; if (opt.bc) v.cat = 'OBC'; } if (!v.cat) info.cat++;
      const w = tel(r['WhatsApp Number']), t = tel(r['Text Number']), mn = T('Mother Name'), g = tel(r['Mother Name']);
      v.wa = w; v.mobile = !t || t === w ? w : opt.tn === 's' ? t : opt.tn === 'g' ? w : ''; if (t && t !== w) { info.tn++; v._t = t; }
      if (g) { v.pmobile = g; info.mother++; } else if (t && t !== w && opt.tn === 'g') v.pmobile = t;
      if (!g && mn && !/[\d()]/.test(mn)) v.mother = mn;
      const a = v.addr.toLowerCase(), ds = [...new Set(Object.keys(DIST).filter(k => new RegExp('\\b' + k + '\\b').test(a)).map(k => DIST[k]))]; if (ds.length === 1) v.dist = ds[0];
      const pn = v.addr.match(/\b[1-9]\d{5}\b/g); if (pn && new Set(pn).size === 1) v.pin = pn[0];
      const sd = T('Standard'), sn = T('School Name'); v.school_batch = [sd, sn].filter(Boolean).join(' · ');
      if (/^home\s*guard$/i.test(sd)) { info.hg++; if (opt.hg) v.target = 'बिहार होमगार्ड'; }
      if (ct) info.cut.push(v.name); v._row = i; list.push(v);
    });
    info.active = list.length; return { list, info };
  }
  /** वही Excel दोबारा: कई मिलान में से ठीक एक का नाम और पिता (या जन्मतिथि) भी वही हो तो वही छात्र, फिर न पूछें */
  function again(m, v) {
    if (!m.ask) return m; const k = G.ALFASync.nameKey, h = m.ask.filter(y => k(y.name) === k(v.name) && ((v.father && k(y.father) === k(v.father)) || (v.dob && y.dob === v.dob)));
    return h.length === 1 ? { same: h[0] } : m;
  }
  G.ALFAXL = { read, active, again, dob }; if (typeof module !== 'undefined') module.exports = G.ALFAXL;
})(typeof window !== 'undefined' ? window : globalThis);
