/* साझा "ALFA छात्र" शीट से मिलान (डायलर वाला जाँचा हुआ कोड; केवल ऐप का नाम o.app से)। नियम: common_data/ALFA-साझा-छात्र-सूची_नियम.md
 * यह फ़ाइल DOM नहीं छूती; पर्दा app.js में है। टेस्ट: qa/sync/*.js (नकली Sheets/Drive)।
 *   const Y = ALFASync({ sheetId, http(url,opt)→{status,json}, load(k,d), save(k,v), photo:{get(key),put(key,rec),keys()}, now?, rnd? })
 * छात्र: { key, roll, old_roll, status, …17 खाने, mother, school_batch, dob_check, source, lead_key, form_at, updated_at, updated_by, photo, _d:{खाना:{o:पुराना,t:कब}}, _new, _nr }
 *   _d = भेजना बाकी · _new = शीट में पंक्ति नहीं बनी · _nr = रोल चाहिए
 */
(function (G) {
  'use strict';
  const COLS = ['key', 'roll', 'old_roll', 'status', 'name', 'father', 'dob', 'gender', 'cat', 'mobile', 'pmobile', 'wa', 'gmail', 'addr', 'dist', 'pin', 'qual', 'target', 'batch', 'hostel', 'date',
    'mother', 'school_batch', 'dob_check', 'source', 'lead_key', 'form_at', 'updated_at', 'updated_by', 'photo', 'pmobile2', 'panchayat', 'state'], LATE = ['pmobile2', 'panchayat', 'state'];     // LATE = बाद में जुड़े शीर्षक: न हों तो यही ऐप जोड़ता है
  const FIXED = new Set(['key', 'roll', 'old_roll']), META = new Set(['updated_at', 'updated_by']);
  const TEL = ['mobile', 'wa', 'pmobile', 'pmobile2'], APPS = ['जनरेटर', 'डायलर', 'अकादमी'], GONE = 'छूटा', DIR = 'ALFA छात्र फ़ोटो';
  const API = 'https://sheets.googleapis.com/v4/spreadsheets/', DRV = 'https://www.googleapis.com/drive/v3/files', UPL = 'https://www.googleapis.com/upload/drive/v3/files';
  const rollOf = n => 'ALFA-' + String(n).padStart(3, '0');
  const rollN = r => { const m = /^ALFA-(\d{3,})$/.exec(r || ''); return m ? +m[1] : 0; };
  const MTEL = TEL.concat('_t');                                       // _t = Excel का वह नंबर जिसका मालिक पक्का नहीं: केवल मिलान में
  const TXT = ['panchayat', 'state', 'name', 'father', 'mother', 'addr', 'dist', 'pin', 'qual', 'target', 'batch', 'hostel', 'school_batch', 'old_roll', 'dob_check'];
  const digits = v => String(v === undefined || v === null ? '' : v).replace(/[\u200b-\u200d\ufeff]/g, '').replace(/[०-९]/g, c => c.charCodeAt(0) - 0x966);
  const VD = '0123456789123406789523401789563401289567401239567859876043216598710432765982104387659321049876543210', VP = '01234567891576283094580379614289160435279453126870428657390127938064157046913258';
  const vh = d => [...d].reverse().reduce((c, x, i) => +VD[c * 10 + +VP[(i % 8) * 10 + +x]], 0) === 0;      // आधार की अपनी जाँच-संख्या
  /** एक फ़ोन नंबर (10 अंक), नहीं तो ''। 12 अंक तभी जब 91 वाला फ़ोन साफ़ हो; आधार के आख़िरी 10 अंक कभी फ़ोन नहीं बनते */
  function tel(v) {
    const s = digits(v).replace(/\.0+$/, '').trim(); if (/\d[eE][+-]?\d/.test(s)) return '';
    for (const q of s.split(/[\/,;|&\n]/)) {
      const d = q.replace(/\D/g, ''), t = d.slice(-10); if (!/^[6-9]/.test(t)) continue;
      if (d.length === 10 || (d.length === 11 && d[0] === '0')) return t;
      if (d.length === 12 && d.slice(0, 2) === '91' && (/\+\s*91/.test(q) || (!/\d{4}\D+\d{4}\D+\d{4}/.test(q) && !vh(d)))) return t;
      if (d.length === 20) { const m = q.match(/(?<!\d)[6-9]\d{9}(?!\d)/g); if (m && m.length === 2) return m[0]; }
    }
    return '';
  }
  /** लिखे हुए से 12 अंक का नंबर (आधार) हटाना: साथ-साथ हो या बीच में जगह, बिंदु, "-", "/" हो। बाकी लिखा रहता है */
  function no12(v) {
    const s = String(v || ''), a = digits(s); if ((a.match(/\d/g) || []).length < 12) return s;
    const L = '(?:(?:\\buid(?:ai)?|\\baadha?a?r|आधार)[^\\d]{0,14}|\\+\\s*)?', P = '[\\s.\\-\u2010-\u2015_/:|()*+]*', yr = m => /^\D*(?:19|20)\d\d\D+(?:19|20)\d\d\D+(?:19|20)\d\d(?:\D+(?:19|20)\d\d)?$/.test(m);
    const cut = m => tel(m) || yr(m) ? m : ' ', cut2 = m => { const d = m.replace(/\D/g, ''); return !tel(m) && (/uid|aadh|आधार/i.test(m) || (/^[2-9]/.test(d) && vh(d))) ? ' ' : m; };   // 12 साथ-साथ या 4-4-4: हटे; और तरह से बँटे अंक (दो पिन, खाता-खेसरा) तभी जब आधार की जाँच-संख्या मिले
    const o = a.replace(new RegExp(L + '(?<!\\d)\\d{4}[^\\d\\p{L},]+\\d{4}[^\\d\\p{L},]+\\d{4}(?!\\d)(?:[^\\d\\p{L},]+\\d{4}(?!\\d))?', 'giu'), cut).replace(new RegExp(L + '\\d{12,}', 'gi'), cut).replace(new RegExp(L + '(?<!\\d)\\d(?:' + P + '\\d){11}(?!' + P + '\\d)', 'gi'), cut2);
    return o === a ? s : o.replace(/\s+/g, ' ').replace(/^[\s,;:\/.\-]+|[\s,;:\/\-]+$/g, '').replace(/\s+,/g, ',').trim();
  }
  /** शीट में जाने से पहले आख़िरी छलनी */
  const safe = (c, v) => { v = String(v || ''); return TEL.includes(c) ? (digits(v).replace(/\D/g, '').length > 10 ? tel(v) : v) : TXT.includes(c) ? no12(v) : v; };
  const ist = t => new Date(t + 19800000).toISOString().slice(0, 19) + '+05:30';
  const colA = i => { let s = ''; for (i++; i > 0; i = Math.floor((i - 1) / 26)) s = String.fromCharCode(65 + (i - 1) % 26) + s; return s; };
  const nameKey = s => String(s || '').toLowerCase().normalize('NFC').replace(/[.,]/g, ' ').replace(/^\s*(mr|mrs|miss|md|mohd|श्री|सुश्री)\s+/, m => /md|mohd/.test(m) ? 'md ' : '').split(/\s+/).filter(Boolean).join(' ');
  const newKey = () => { const a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789', r = (G.crypto || require('crypto').webcrypto).getRandomValues(new Uint8Array(10)); return Array.from(r, x => a[x % a.length]).join(''); };
  const E = (code, msg) => { const e = new Error(msg || code); e.code = code; return e; };

  /** वही छात्र है या नया (§5)। लौटाता है { same } · { ask:[…] } · {} (नया) */
  function match(x, list) {
    if (x.key) { const k = list.find(y => y.key === x.key); if (k) return { same: k }; }
    const nums = new Set(MTEL.map(f => tel(x[f])).filter(Boolean)); if (!nums.size) return {};
    const hit = list.filter(y => MTEL.some(f => { const t = tel(y[f]); return t && nums.has(t); }));
    if (!hit.length) return {};
    if (hit.length === 1 && nameKey(hit[0].name) && nameKey(hit[0].name) === nameKey(x.name)) return { same: hit[0] };
    return { ask: hit };
  }

  function make(o) {
    const APP = o.app || 'जनरेटर';                                      // इस ऐप का नाम; बाकी कोड तीनों ऐप में एक ही है
    const now = o.now || Date.now, wait = o.wait || (ms => new Promise(r => setTimeout(r, ms)));
    const Y = { sheet: !!o.sheetId, st: o.load('sync', { email: '', linked: 0, at: 0, err: '', next: 0, dir: '' }), list: null, busy: null, last: null };
    let plog = [];                                                      // "बदलाव" बही की वे पंक्तियाँ जो अभी पहुँची नहीं
    const saveSt = () => o.save('sync', Y.st);
    const put = () => o.save('adms', Y.list);

    /* ---------- अनुरोध ---------- */
    async function http(url, opt) {
      for (let k = 0; ; k++) {
        const r = await o.http(url, opt || {});
        if (r.status >= 200 && r.status < 300) return r.json;
        if ((r.status === 429 || (r.status >= 500 && !(opt && opt.once))) && k < 4) { await wait(1500 * Math.pow(2, k)); continue; }
        const m = r.json && r.json.error && r.json.error.message || '';
        const e = E(r.status === 0 ? 'OFFLINE' : 'HTTP' + r.status, m); if (r.status >= 500 && opt && opt.once) e.once = 1; throw e;   // नई पंक्ति जोड़ना: शायद जुड़ चुकी हो, पहले शीट पढ़कर देखना है
      }
    }
    const S = p => API + encodeURIComponent(o.sheetId) + p, enc = encodeURIComponent;
    const J = (method, body, once) => ({ once, method, headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) });
    const read = async ranges => ((await http(S('/values:batchGet?majorDimension=ROWS&valueRenderOption=UNFORMATTED_VALUE&' + ranges.map(r => 'ranges=' + enc(r)).join('&')))).valueRanges || []).map(v => (v.values || []).map(r => r.map(c => c === null || c === undefined ? '' : String(c))));
    const write = data => http(S('/values:batchUpdate'), J('POST', { valueInputOption: 'RAW', data }));
    /** append का जवाब → { from, to } (1 से गिनी पंक्तियाँ) */
    async function append(tab, rows, w) {
      const r = await http(S('/values/' + enc(`'${tab}'!A1:${colA(w - 1)}1`) + ':append?valueInputOption=RAW&insertDataOption=INSERT_ROWS'), J('POST', { majorDimension: 'ROWS', values: rows }, 1));
      const m = /![A-Z]+(\d+)(?::[A-Z]+(\d+))?$/.exec(r && r.updates && r.updates.updatedRange || ''); if (!m) throw E('APPEND', 'शीट ने पंक्ति नहीं बताई');
      return { from: +m[1], to: +(m[2] || m[1]) };
    }

    /* ---------- शीट पढ़ना ---------- */
    const again = async f => { for (let k = 0; ; k++) try { return await f(); } catch (e) { if (!e.once || k > 2) throw e; await wait(1500 * Math.pow(2, k)); } };
    const note = async () => { if (!plog.length) return; const g = plog; await append('बदलाव', g, 6); plog = plog.filter(l => !g.includes(l)); };
    async function pull() {
      const [a, led] = await read(["'छात्र'!A1:AZ", "'रोल'!A1:D"]);
      const head = a[0] || [], ix = {}; head.forEach((h, i) => { h = h.trim(); if (h && !(h in ix)) ix[h] = i; });
      const late = LATE.filter(c => !(c in ix)), miss = COLS.filter(c => !(c in ix) && !LATE.includes(c)); if (miss.length) throw E('HEAD', 'शीट के शीर्षक बदले हुए हैं: ' + miss.slice(0, 4).join(', '));
      if ((led[0] || [])[0] !== 'key') throw E('HEAD', '"रोल" टैब की पहली पंक्ति बदली हुई है');
      if (late.length) {                                           // बाद में जुड़ा शीर्षक: सबसे अंत में, पहले जगह बनाकर
        const g = ((await http(S('?fields=sheets.properties'))).sheets || []).map(x => x.properties).find(p => p.title === 'छात्र'), w = head.length + late.length;
        if (g && g.gridProperties.columnCount < w) await http(S(':batchUpdate'), J('POST', { requests: [{ appendDimension: { sheetId: g.sheetId, dimension: 'COLUMNS', length: w - g.gridProperties.columnCount } }] }));
        await write([{ range: `'छात्र'!${colA(head.length)}1`, values: [late] }]); late.forEach(c => { ix[c] = head.length; head.push(c); });
      }
      const rows = new Map(), dup = [];
      for (let i = 1; i < a.length; i++) { const k = (a[i][ix.key] || '').trim(); if (!k) continue; if (rows.has(k)) { dup.push(k); continue; } const v = {}; for (const c of COLS) v[c] = (a[i][ix[c]] || '').trim(); rows.set(k, { n: i + 1, v }); }
      return { ix, width: head.length, rows, dup, led: led.slice(1).map((r, i) => ({ n: i + 2, key: (r[0] || '').trim(), app: r[2] || '', roll: (r[3] || '').trim() })) };
    }
    /** बही सही क्रम में है? नहीं तो कारण (नया रोल रुकता है) */
    function ledgerBad(R) {
      for (const l of R.led) {
        if (!l.key) return `"रोल" टैब की पंक्ति ${l.n} ख़ाली है`;
        if (l.roll && l.roll !== rollOf(l.n - 1)) return `"रोल" टैब की पंक्ति ${l.n} में ${l.roll} है, वहाँ ${rollOf(l.n - 1)} होना चाहिए`;
      }
      let mx = 0, who = ''; for (const r of R.rows.values()) if (rollN(r.v.roll) > mx) { mx = rollN(r.v.roll); who = r.v.roll; }
      for (const x of Y.list) if (!x._nr && !x._loc && rollN(x.roll) > mx) { mx = rollN(x.roll); who = x.roll; }
      if (mx > R.led.length) return `${who} किसी छात्र के पास है, पर "रोल" टैब में उसकी पंक्ति नहीं है`;
      const byKey = new Map(); for (const l of R.led) if (l.key !== GONE && !byKey.has(l.key)) byKey.set(l.key, l);
      for (const r of R.rows.values()) if (r.v.roll) { const l = byKey.get(r.v.key); if (!l || (l.roll && l.roll !== r.v.roll)) return `${r.v.roll} (${r.v.name}) "रोल" टैब से नहीं मिलता`; }
      return '';
    }

    /** दो फ़ोन ने एक साथ शुरू किया और हारे फ़ोन का काम बीच में कटा: उसकी पंक्तियों में ऊपर वालों के ही रोल हैं। उन्हें "छूटा" करना (कोई भी फ़ोन कर सकता है)।
     *  छँटी, मिटी या हाथ से जोड़ी पंक्तियों वाली बही यहाँ नहीं छुई जाती (वह ledgerBad में रुकती है)। */
    async function heal(R) {
      const fix = [];
      for (const l of R.led) {
        const n = rollN(l.roll), at = l.n - 1; if (!l.key) return 0; if (!l.roll || l.roll === rollOf(at)) continue;
        const r = R.rows.get(l.key); if (!n || n > at || l.key === GONE || !APPS.includes(l.app) || (r && r.v.roll)) return 0; fix.push(l);
      }
      if (!fix.length) return 0;
      await write(fix.flatMap(l => [{ range: `'रोल'!A${l.n}`, values: [[GONE]] }, { range: `'रोल'!D${l.n}`, values: [[rollOf(l.n - 1)]] }]));
      for (const l of fix) { l.key = GONE; l.roll = rollOf(l.n - 1); } return fix.length;
    }
    /** x का रोल बही की उसकी अपनी पंक्ति से मेल खाता है? */
    const rollOk = (R, x) => { const l = R.led.find(q => q.key === x.key); return !!l && rollOf(l.n - 1) === x.roll && (!l.roll || l.roll === x.roll); };
    const addOld = (y, v) => { for (const q of String(v || '').split(', ')) if (q && q !== y.roll && !String(y.old_roll || '').split(', ').includes(q)) { const o0 = y.old_roll || ''; y.old_roll = o0 ? o0 + ', ' + q : q; if (!y._new) { y._d = y._d || {}; y._d.old_roll = { o: y._d.old_roll ? y._d.old_roll.o : o0, t: ist(now()) }; } } };
    const grew = (c, v, old) => c === 'old_roll' && !!old && v.startsWith(old + ', ');      // पुराने रोल में केवल जुड़ता है

    /* ---------- फ़ोन ← शीट ---------- */
    function merge(R) {
      const log = [], by = new Map(Y.list.map(x => [x.key, x]));
      for (const { v } of R.rows.values()) {
        let x = by.get(v.key);
        if (!x) { x = Object.assign({}, v, { at: Date.parse(v.form_at || v.updated_at) || 0 }); Y.list.push(x); by.set(v.key, x); continue; }
        const d = x._d || {};
        if (x._new) { delete x._new; if (!x._res) for (const c of COLS) if (!FIXED.has(c) && !META.has(c) && x[c] && x[c] !== v[c]) d[c] = { o: v[c], t: ist(now()) }; }   // भेजा जा चुका था, जवाब खो गया (बैकअप से आया हो तो शीट वाला मान्य)
        delete x._res; if (!v.roll && x.roll && !x._nr && !x._loc) d.roll = { o: '', t: ist(now()) };
        for (const c of COLS) {
          if (c === 'key') continue;
          const r = v[c], mine = d[c];
          if (FIXED.has(c)) { if (r && mine && grew(c, x[c], r)) continue; if (r) { x[c] = r; delete d[c]; if (c === 'roll') { delete x._nr; delete x._loc; } } continue; }
          if (!mine) { if (r) x[c] = r; continue; }
          if (r === x[c]) { delete d[c]; continue; }
          if (r && r !== mine.o && !META.has(c) && v.updated_at > mine.t) { log.push([ist(now()), APP, v.key, c, x[c], r]); x[c] = r; delete d[c]; }   // दूसरे ऐप का बदलाव बाद का है
        }
        x._d = d; if (!Object.keys(d).length) delete x._d;
      }
      return log;
    }

    /* ---------- फ़ोन → शीट ---------- */
    async function pushNew(R) {
      const nw = Y.list.filter(x => x._new && !x._hold && !x._loc).sort((a, b) => (a.at || 0) - (b.at || 0) || rollN(a.roll) - rollN(b.roll)); if (!nw.length) return 0;
      const known = [...R.rows.values()].map(r => r.v), go = [];
      for (const x of nw) {                                        // भरते समय फ़ोन के पास पुरानी सूची रही हो सकती है: भेजने से पहले फिर मिलान
        if (!x._sib) { const m = match(Object.assign({}, x, { key: '' }), known.filter(y => !(x._not || []).includes(y.key))); if (m.same && !x.roll && Y.list.some(y => y.key === m.same.key)) { Y.answer(x, m.same.key); continue; } if (m.same || m.ask) { x._hold = (m.same ? [m.same] : m.ask).map(y => y.key); continue; } }
        go.push(x); known.push(x);
      }
      for (let i = 0; i < go.length; i += 200) {
        const part = go.slice(i, i + 200), t = ist(now()), snap = part.map(x => { const q = Object.assign({}, x); for (const c of COLS) q[c] = safe(c, x[c]); return q; });
        await append('छात्र', part.map(x => { const r = Array(R.width).fill(''); for (const c of COLS) if (c !== 'roll') { x[c] = safe(c, x[c]); r[R.ix[c]] = String(x[c] || ''); } r[R.ix.updated_at] = x.updated_at || t; r[R.ix.updated_by] = APP; return r; }), R.width);
        part.forEach((x, k) => { delete x._new; delete x._res; delete x._sib; delete x._not; x._d = {}; if (x.roll && !x._nr && !x._loc) x._d.roll = { o: '', t }; for (const c of COLS) if (!FIXED.has(c) && !META.has(c) && x[c] !== snap[k][c]) x._d[c] = { o: snap[k][c] || '', t: ist(now()) }; if (!Object.keys(x._d).length) delete x._d; });
        put();
      }
      return go.length;
    }
    async function pushCells() {
      const ch = Y.list.filter(x => x._d && !x._new && Object.keys(x._d).length);
      if (!ch.length) { await note(); return 0; }
      let clash = ''; const R = await pull(), data = [], done = [];                // लिखने से ठीक पहले पंक्ति key से खोजना
      for (const x of ch) {
        const r = R.rows.get(x.key); if (!r) continue; let any = 0;
        for (const c of Object.keys(x._d)) {
          const v = safe(c, x[c]), old = r.v[c]; if (v !== String(x[c] || '')) x[c] = v;
          if (v === old || !v || (FIXED.has(c) && old && !grew(c, v, old))) { done.push([x, c]); continue; }
          if (c === 'roll') {                                       // रोल लिखने से ठीक पहले: बही में मेरी पंक्ति यही है, और यह रोल किसी और के पास नहीं
            if (!rollOk(R, x)) { x._loc = 1; done.push([x, c]); continue; }
            const w = [...R.rows.values()].find(q => q.v.roll === v && q.v.key !== x.key); if (w) { clash = `${v} शीट में ${w.v.name} के पास भी लिखा है`; continue; }
          }
          if (old && !META.has(c)) plog.push([ist(now()), APP, x.key, c, old, v]);
          data.push({ range: `'छात्र'!${colA(R.ix[c])}${r.n}`, values: [[v]] }); done.push([x, c, v]); any = 1;
        }
        if (any) { const t = ist(now()); x.updated_at = t; x.updated_by = APP; data.push({ range: `'छात्र'!${colA(R.ix.updated_at)}${r.n}`, values: [[t]] }, { range: `'छात्र'!${colA(R.ix.updated_by)}${r.n}`, values: [[APP]] }); }
      }
      await note();                                                // पहले पुराना मान बही में, तब बदलाव
      for (let i = 0; i < data.length; i += 400) await write(data.slice(i, i + 400));
      if (data.length) {                                           // दोबारा पढ़कर पक्का
        const Q = await pull();
        for (const [x, c, v] of done) { const r = Q.rows.get(x.key); if (v !== undefined && (!r || r.v[c] !== v)) continue; if (x._d && (v === undefined || String(x[c] || '') === v)) delete x._d[c]; }
      } else for (const [x, c] of done) if (x._d) delete x._d[c];
      for (const x of ch) if (x._d && !Object.keys(x._d).length) delete x._d;
      put(); if (clash) throw E('LEDGER', clash); return data.length;
    }

    /* ---------- रोल नंबर (§4) ---------- */
    async function rolls(R) {
      const need = Y.list.filter(x => x._nr && !x._hold && !x._loc && !x._new).sort((a, b) => (a._nr - b._nr)); if (!need.length) return 0;
      if (!R.led.length && !Y.st.init) throw E('NOINIT', 'पहले पुराने फ़ॉर्म शीट में डालने हैं');
      const bad = ledgerBad(R); if (bad) throw E('LEDGER', bad);
      const first = new Map(), gone = []; for (const l of R.led) if (l.key !== GONE) { if (first.has(l.key)) gone.push(l); else first.set(l.key, l); }
      if (gone.length) await write(gone.map(l => ({ range: `'रोल'!A${l.n}`, values: [[GONE]] })));
      const give = [], fresh = [];
      for (const x of need) { const l = first.get(x.key); if (l) give.push([x, l.n]); else fresh.push(x); }
      for (let i = 0; i < fresh.length; i += 200) {
        const part = fresh.slice(i, i + 200), g = await append('रोल', part.map(x => [x.key, ist(now()), APP, '']), 4);
        if (g.to - g.from + 1 !== part.length) throw E('APPEND', 'शीट ने पंक्तियाँ अलग बताईं');
        part.forEach((x, k) => give.push([x, g.from + k]));
      }
      const chk = (await read(["'रोल'!A1:D"]))[0], ok = give.filter(([x, n]) => (chk[n - 1] || [])[0] === x.key);
      R.led = chk.slice(1).map((r, i) => ({ n: i + 2, key: (r[0] || '').trim(), roll: (r[3] || '').trim() }));
      const b2 = ledgerBad(R); if (b2) throw E('LEDGER', b2);
      const seen = new Map(); R.led.forEach(l => { if (l.key !== GONE && !seen.has(l.key)) seen.set(l.key, l.n); });
      const fin = ok.filter(([x, n]) => seen.get(x.key) === n);     // एक key दो बार: ऊपर वाली मान्य (नीचे वाली अगली बार "छूटा")
      if (fin.length) {
        await write(fin.map(([, n]) => ({ range: `'रोल'!D${n}`, values: [[rollOf(n - 1)]] })));
        const c2 = (await read(["'रोल'!A1:D"]))[0];
        for (const [x, n] of fin) { const q = c2[n - 1] || []; if (q[0] !== x.key || q[3] !== rollOf(n - 1)) continue; x.roll = q[3]; delete x._nr; (x._d = x._d || {}).roll = { o: '', t: ist(now()) }; }
        put();
      }
      if (fin.length < need.length) Y.again = 1;
      return fin.length;
    }

    /* ---------- फ़ोटो (निजी Drive, केवल यही ऐप-समूह) ---------- */
    async function folder() {
      if (Y.st.dir) return Y.st.dir;
      const q = `name='${DIR}' and mimeType='application/vnd.google-apps.folder' and trashed=false`;
      const f = ((await http(DRV + '?spaces=drive&orderBy=createdTime&fields=files(id)&q=' + enc(q))).files || [])[0] || await http(DRV + '?fields=id', J('POST', { name: DIR, mimeType: 'application/vnd.google-apps.folder' }, 1));
      Y.st.dir = f.id; saveSt(); return f.id;
    }
    const mp = (meta, b64) => ({ headers: { 'Content-Type': 'multipart/related; boundary=alfa_ph' }, body: `--alfa_ph\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n${JSON.stringify(meta)}\r\n--alfa_ph\r\nContent-Type: image/jpeg\r\nContent-Transfer-Encoding: base64\r\n\r\n${b64}\r\n--alfa_ph--` });
    async function photos() {
      let n = 0; const by = new Map(Y.list.map(x => [x.key, x]));
      for (const k of await o.photo.keys()) {
        const p = await o.photo.get(k), x = by.get(k); if (!p || !p.up || !x || x._hold || x._loc || x._new) continue;
        const b64 = p.src.split(',')[1]; let id = x.photo || '', f;
        if (id) { try { f = await http(UPL + '/' + enc(id) + '?uploadType=multipart&fields=id,modifiedTime', Object.assign({ method: 'PATCH' }, mp({}, b64))); } catch (e) { if (e.code !== 'HTTP404') throw e; id = ''; } }
        if (!id) {
          const dir = await folder(), q = `name='${k}.jpg' and '${dir}' in parents and trashed=false`; let old;
          try { old = ((await http(DRV + '?spaces=drive&fields=files(id)&q=' + enc(q))).files || [])[0]; } catch (e) { if (e.code === 'HTTP404') { Y.st.dir = ''; saveSt(); } throw e; }
          f = old ? await http(UPL + '/' + enc(old.id) + '?uploadType=multipart&fields=id,modifiedTime', Object.assign({ method: 'PATCH' }, mp({}, b64)))
            : await http(UPL + '?uploadType=multipart&fields=id,modifiedTime', Object.assign({ method: 'POST', once: 1 }, mp({ name: k + '.jpg', parents: [dir] }, b64)));
          id = old ? old.id : f.id;
          if (x.photo !== id) { (x._d = x._d || {}).photo = { o: x.photo || '', t: ist(now()) }; x.photo = id; }
        }
        const cur = await o.photo.get(k); if (cur && cur.at === p.at) await o.photo.put(k, Object.assign({}, cur, { up: 0, mt: (f && f.modifiedTime) || '', fid: id }));
        n++; put();
      }
      return n;
    }
    Y.photoTimes = async () => {                                       // Drive की हर फ़ोटो कब बदली: { id: समय }। फ़ोल्डर न हो तो बनाता नहीं
      const out = {}, dirs = (await http(DRV + '?spaces=drive&orderBy=createdTime&fields=files(id)&q=' + enc(`name='${DIR}' and mimeType='application/vnd.google-apps.folder' and trashed=false`))).files || [];
      for (const d of dirs) { let pg = ''; do { const r = await http(DRV + '?spaces=drive&pageSize=1000&fields=nextPageToken,files(id,modifiedTime)&q=' + enc(`'${d.id}' in parents and trashed=false`) + (pg && '&pageToken=' + enc(pg))); (r.files || []).forEach(f => { out[f.id] = f.modifiedTime; }); pg = r.nextPageToken || ''; } while (pg); }
      return out;
    };

    /* ---------- पूरा चक्र ---------- */
    async function cycle() {
      if (!o.sheetId) throw E('NOSHEET', 'इस ऐप में शीट का पता नहीं है');
      let R = await pull(); if (await heal(R)) R = await pull(); plog = plog.concat(merge(R)); put();
      const out = { pulled: R.rows.size, sent: 0, rolls: 0, photos: 0, warn: R.dup.length ? 'शीट में एक ही key दो पंक्तियों में है: ' + R.dup.slice(0, 3).join(', ') : '' };
      if (!Y.st.init && !R.led.length) { out.init = 1; await note(); return out; }      // पहली बार जोड़ना बाकी: कुछ न लिखें
      if (!Y.st.init) { Y.st.init = now(); saveSt(); }
      for (const x of Y.list) if (x.roll && !x._nr && !((R.rows.get(x.key) || { v: {} }).v.roll) && !rollOk(R, x)) { x._loc = 1; if (x._d) { delete x._d.roll; if (!Object.keys(x._d).length) delete x._d; } } else if (x._loc && x.roll && rollOk(R, x)) delete x._loc;   // इस फ़ोन के अपने गिने रोल: साझा क्रम में नहीं
      out.gone = Y.list.filter(x => !x._new && !x._loc && !R.rows.has(x.key)).map(x => x.key); Y.st.gone = out.gone;   // पहले शीट में थे, अब वहाँ पंक्ति नहीं
      Y.st.dup = R.dup.length ? out.warn : '';
      const mine = Y.list.filter(x => x._loc); if (mine.length) out.loc = mine.length;
      out.sent += await pushNew(R);
      let rollErr = null;
      try { for (let k = 0; k < 3; k++) { Y.again = 0; out.rolls += await rolls(k ? await pull() : R); if (!Y.again) break; } } catch (e) { if (e.code !== 'LEDGER') throw e; rollErr = e; }
      let phErr = null; try { out.photos = await photos(); } catch (e) { phErr = e; }
      out.sent += await pushCells();
      out.hold = Y.list.filter(x => x._hold).length; Y.st.next = (await read(["'रोल'!A1:A"]))[0].length; saveSt();
      if (rollErr) throw rollErr; if (phErr) throw Object.assign(phErr, { photo: 1 });
      return out;
    }
    Y.run = () => Y.busy || (Y.busy = again(cycle).then(r => { Y.st.at = now(); Y.st.err = ''; Y.st.code = ''; saveSt(); put(); Y.last = r; return r; }, e => { Y.st.err = e.message || e.code; Y.st.code = e.code || ''; if (e.photo) Y.st.code = 'PHOTO:' + e.code; saveSt(); put(); throw e; }).finally(() => { Y.busy = null; }));

    /* ---------- पहली बार: फ़ोन के पुराने फ़ॉर्म अपने रोल के साथ बही में ---------- */
    Y.initPlan = (list, next) => {
      const by = new Map(), clash = []; let mx = 0;
      for (const x of list) { const n = rollN(x.roll); if (!n) continue; if (by.has(n)) clash.push(x); else by.set(n, x); mx = Math.max(mx, n); }
      const N = Math.max(mx, next - 1), rows = []; for (let i = 1; i <= N; i++) rows.push(by.get(i) || null);
      return { rows, n: by.size, gaps: rows.filter(x => !x).length, from: N ? rollOf(1) : '', to: N ? rollOf(N) : '', clash };
    };
    Y.init = plan => again(() => init(plan));
    async function init(plan) {
      const R = await pull(); if (R.led.length) {                  // पिछली कोशिश का जवाब खो गया था?
        const same = plan.rows.length === R.led.length && plan.rows.every((x, i) => R.led[i].key === (x ? x.key : GONE) && R.led[i].roll === rollOf(i + 1));
        if (!same) throw E('LEDGER_USED', 'शीट में रोल पहले से शुरू हो चुके हैं');
      } else if (plan.rows.length) {
        const g = await append('रोल', plan.rows.map((x, i) => [x ? x.key : GONE, ist(now()), APP, rollOf(i + 1)]), 4);
        if (g.from !== 2) {                                         // किसी और फ़ोन ने इसी समय शुरू किया: अपनी पंक्तियाँ "छूटा"
          const d = []; for (let n = g.from; n <= g.to; n++) d.push({ range: `'रोल'!A${n}`, values: [[GONE]] }, { range: `'रोल'!D${n}`, values: [[rollOf(n - 1)]] });
          await write(d); throw E('LEDGER_USED', 'किसी और फ़ोन ने इसी समय रोल शुरू कर दिए');
        }
      }
      for (const x of plan.rows) if (x) { delete x._loc; delete x._nr; }
      for (const x of plan.clash) { x.old_roll = x.old_roll || 'फ़ोन ' + x.roll; x.roll = ''; x._nr = now(); }
      Y.st.init = now(); saveSt(); put();
    }
    /** इस फ़ोन के अपने गिने रोल वाले फ़ॉर्म शीट में नए रोल के साथ */
    Y.adopt = () => { let t = now(); for (const x of Y.list.filter(x => x._loc).sort((a, b) => rollN(a.roll) - rollN(b.roll))) { x.old_roll = x.old_roll || 'फ़ोन ' + x.roll; x.roll = ''; delete x._loc; x._new = 1; x._nr = t++; } put(); };

    /* ---------- सवाल का जवाब (भाई/बहन या वही) ---------- */
    Y.answer = (x, key) => {
      if (!key) { x._not = (x._not || []).concat(x._hold || []); delete x._hold; put(); return x; }
      const y = Y.list.find(z => z.key === key); if (!y) return x;
      Y.fill(y, x, true); addOld(y, x.old_roll); addOld(y, x.roll); if (!y.roll && !y._nr) y._nr = x._nr || now(); Y.list = Y.list.filter(z => z !== x); o.moved && o.moved(x.key, y.key); put(); return y;
    };
    /** खाने लिखना; over=false → केवल ख़ाली खाने। ख़ाली मान कभी नहीं मिटाता। बदले खानों की गिनती */
    Y.fill = (x, v, over) => {
      let n = 0; const t = ist(now());
      for (const c of COLS) {
        if (FIXED.has(c) || META.has(c) || c === 'photo' || !(c in v)) continue;
        const nv = safe(c, String(v[c] || '').trim()), ov = String(x[c] || ''); if (!nv || nv === ov || (ov && !over)) continue;
        if (!x._new) { x._d = x._d || {}; if (!x._d[c]) x._d[c] = { o: ov, t }; else x._d[c].t = t; }
        x[c] = nv; n++;
      }
      if (n) { x.updated_at = t; x.updated_by = APP; } return n;
    };
    Y.add = v => { const t = now(), x = Object.assign({}, v, { key: newKey(), roll: '', status: v.status || 'सक्रिय', source: v.source || APP, form_at: ist(t), updated_at: ist(t), updated_by: APP, at: t, _new: 1, _nr: t }); for (const c of COLS) if (x[c]) x[c] = safe(c, x[c]); Y.list.unshift(x); return x; };
    /** शीट से मिटी पंक्ति फिर डालना: वही key, वही रोल */
    Y.back = () => { const g = new Set(Y.st.gone || []); let n = 0; for (const x of Y.list) if (g.has(x.key) && !x._new) { x._new = 1; x._sib = 1; delete x._d; n++; } Y.st.gone = []; saveSt(); put(); return n; };
    Y.addOld = addOld; Y.pull = pull; Y.read = read; Y.append = append; Y.save = put; Y.saveSt = saveSt; Y.http = http;
    Y.photoUrl = id => DRV + '/' + enc(id) + '?alt=media';
    return Y;
  }
  G.ALFASync = Object.assign(make, { COLS, TEL, MTEL, match, tel, no12, vh, rollOf, rollN, nameKey, newKey, ist, GONE });
  if (typeof module !== 'undefined') module.exports = G.ALFASync;
})(typeof window !== 'undefined' ? window : globalThis);
