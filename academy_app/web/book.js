/* शीट के नीचे-जुड़ने-वाले टैब (फ़ीस, कैश, रोजनामचा, हाज़िरी...)। DOM नहीं छूता; जाँच: ../qa/book_test.js
 *   const B = ALFABook({ sheetId, http (sync.js वाला, गड़बड़ पर throw), load(k,d), save(k,v), day() → 'YYYY-MM-DD', on(tab, rows, reset), have(tab) → फ़ोन की पंक्तियाँ })
 * नियम: पंक्ति का पहला खाना id है। कुछ नहीं मिटता, कुछ नहीं बदलता। हर बार पहले पढ़ना, फिर भेजना, फिर पढ़कर पक्का करना;
 * पैसे वाले टैब (STRICT) में फ़ोन की एक भी पंक्ति शीट में न मिले या उसकी रक़म बदली हो तो फ़ोन की प्रति वही रहती है और B.lost() बताता है; B.back() उसे शीट में लौटाता है।
 * पंक्ति "भेजनी बाकी" से तभी हटती है जब वह शीट से वापस पढ़ ली जाए, इसलिए जवाब खोने पर न छूटती है, न दो बार जुड़ती है। */
(function (G) {
  'use strict';
  const TABS = {
    'रोजनामचा': ['id', 'समय', 'ऐप', 'प्रकार', 'key', 'नंबर', 'नाम', 'विवरण', 'रकम', 'अवधि', 'नोट', 'बदला'],
    'फ़ीस': ['id', 'रसीद', 'समय', 'key', 'रकम', 'छूट', 'कारण', 'तरीका', 'utr', 'ऐप', 'बदला'],
    'कैश': ['id', 'तारीख़', 'समय', 'आया/गया', 'रकम', 'खाता', 'मद', 'किसे', 'नोट', 'utr', 'रसीद_file', 'स्रोत', 'बदला', 'स्टाफ़_key', 'किस्म', 'महीना', 'लिखा_कब'],
    'स्टाफ़': ['id', 'key', 'नाम', 'काम', 'सैलरी', 'शुरू', 'स्थिति', 'लिखा_कब'],
    'रसीद_सुझाव': ['id', 'file_id', 'तारीख़', 'रकम', 'किसे', 'utr', 'फ़ैसला', 'cash_id', 'लिखा_कब'],
    'हाज़िरी': ['id', 'तारीख़', 'सत्र', 'key', 'रोल', 'नाम', 'समय', 'कैसे', 'ऐप', 'लिखा_कब'],
    'ऐप_डेटा': ['id', 'समय', 'ऐप', 'प्रकार', 'key', 'डेटा'],
  };
  /** पैसे वाले टैब: कौन-से खाने हाथ से बदलें तो बताना है, और कौन-से खाने संख्या हैं */
  const STRICT = { 'फ़ीस': [1, 3, 4, 5, 7, 10], 'कैश': [1, 3, 4, 5, 12], 'स्टाफ़': [1, 4, 6] }, NUM = { 'फ़ीस': [4, 5], 'कैश': [4], 'स्टाफ़': [4] };
  const SUM = 'फ़ीस_सार', SUMC = ['key', 'बाकी', 'अगली तारीख़', 'हिसाब_कब'], SUMX = ['महीने की फ़ीस', 'कुल जमा', 'आख़िरी जमा', 'आख़िरी तारीख़', 'योजना', 'key_2'], API = 'https://sheets.googleapis.com/v4/spreadsheets/';
  const colA = n => { let s = ''; for (; n > 0; n = Math.floor((n - 1) / 26)) s = String.fromCharCode(65 + (n - 1) % 26) + s; return s; };
  const E = (code, msg) => { const e = new Error(msg || code); e.code = code; return e; };

  function make(o) {
    const B = { st: o.load('book', { tabs: {}, out: {}, made: '' }), busy: null }, enc = encodeURIComponent, U = p => API + enc(o.sheetId) + p;
    const J = (body, once) => ({ once, method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) });
    const save = () => o.save('book', B.st), out = t => B.st.out[t] = B.st.out[t] || [], cur = t => B.st.tabs[t] = B.st.tabs[t] || { n: 0, last: '', day: '' };
    B.add = (t, row) => { if (!TABS[t]) throw E('TAB', t); out(t).push(row.map(v => v == null ? '' : v)); save(); };
    B.addAll = l => { for (const [t, row] of l) out(t).push(row.map(v => v == null ? '' : v)); if (l.length) save(); };
    B.pending = () => Object.values(B.st.out).reduce((a, l) => a + l.length, 0);
    const str = rows => rows.map(r => r.map(c => c === null || c === undefined ? '' : String(c)));

    /** टैब न हों तो बनाना, शीर्षक जाँचना */
    async function ensure() {
      if (B.st.made === '1') return;
      const have = async () => ((await o.http(U('?fields=sheets.properties(title)'))).sheets || []).map(s => s.properties.title), all = Object.keys(TABS).concat(SUM);
      let l = await have(); const miss = all.filter(t => !l.includes(t));
      for (const t of miss) {                                              // एक-एक करके: दूसरा फ़ोन बीच में बना दे तो केवल वही छूटे
        try { await o.http(U(':batchUpdate'), J({ requests: [{ addSheet: { properties: { title: t, gridProperties: { rowCount: 2000, columnCount: (TABS[t] || SUMC).length, frozenRowCount: 1 } } } }] })); } catch (e) { if (e.code !== 'HTTP400') throw e; }
      }
      if (miss.length) { l = await have(); if (all.some(t => !l.includes(t))) throw E('TAB', 'शीट में नए टैब नहीं बन पाए'); }
      const h = await read(all.map(t => `'${t}'!A1:${colA((TABS[t] || SUMC).length)}1`)), put = [];
      all.forEach((t, i) => { const w = TABS[t] || SUMC, g = h[i][0] || []; if (!g.length) put.push({ range: `'${t}'!A1`, values: [w] }); else if (w.some((c, j) => g[j] !== c)) throw E('HEAD', `"${t}" टैब के शीर्षक बदले हुए हैं`); });
      if (put.length) await o.http(U('/values:batchUpdate'), J({ valueInputOption: 'RAW', data: put }));
      B.st.made = '1'; save();
    }
    const read = async ranges => {
      let r; try { r = await o.http(U('/values:batchGet?majorDimension=ROWS&valueRenderOption=UNFORMATTED_VALUE&' + ranges.map(r => 'ranges=' + enc(r)).join('&'))); }
      catch (e) { const m = e.code === 'HTTP400' && /parse range: '?([^'!]+)/i.exec(e.message || ''); throw m || /parse range/i.test(e.message || '') ? E('GONE', m ? m[1] : 'हिसाब वाले') : e; }      // टैब किसी ने हटाया या उसका नाम बदला: नया ख़ाली टैब नहीं बनाना
      return (r.valueRanges || []).map(v => str(v.values || []));
    };

    /** नई पंक्तियाँ पढ़ना। आख़िरी पढ़ी पंक्ति अपनी जगह न मिले (किसी ने छाँटा या मिटाया) या नया दिन हो तो पूरा टैब दोबारा */
    async function pull(full) {
      const ts = Object.keys(TABS), today = o.day(), rg = t => { const c = cur(t), all = full || !c.n || c.day !== today; return `'${t}'!A${all ? 1 : c.n}:${colA(TABS[t].length)}`; };
      const got = await read(ts.map(rg)), redo = [];
      ts.forEach((t, i) => { const c = cur(t), all = full || !c.n || c.day !== today, rows = got[i]; if (all) return take(t, rows, true); if (!rows.length || (rows[0][0] || '') !== c.last) return redo.push(t); take(t, rows, false); });
      if (redo.length) { const g2 = await read(redo.map(t => `'${t}'!A1:${colA(TABS[t].length)}`)); redo.forEach((t, i) => take(t, g2[i], true)); }
      save();
    }
    function take(t, rows, all) {
      const c = cur(t), w = TABS[t]; if (all) { if (!rows.length && c.m) throw E('GONE', t); if (!rows.length || rows[0][0] !== w[0] || w.some((x, j) => (rows[0][j] || '') !== x)) { B.st.made = ''; throw E('HEAD', `"${t}" टैब का शीर्षक नहीं मिला`); } }
      const nw = rows.slice(1).filter(r => r[0]), ids = new Set(nw.map(r => r[0]));
      if (STRICT[t]) check(t, rows, all, ids);
      else if (all && c.m && (!nw.length || c.m - nw.length > 5)) throw E('GONE', t);      // शीट से बहुत पंक्तियाँ ग़ायब: फ़ोन वाली प्रति बची रहे
      c.m = all ? nw.length : (c.m || 0) + nw.length;
      if (ids.size) B.st.out[t] = out(t).filter(r => !ids.has(String(r[0])));
      if (all || nw.length) { o.on(t, nw.map(r => w.map((_, i) => r[i] === undefined ? '' : r[i])), all && !bad(t)); if (out(t).length) o.on(t, out(t).map(r => r.map(String)), false); }
      const base = all ? 1 : c.n; c.n = base + rows.length - 1; c.last = rows[rows.length - 1][0] || ''; c.day = o.day();
      if (!c.last && rows.length > 1) c.n = 0;                             // बीच में ख़ाली id: अगली बार पूरा पढ़ो
    }
    /** पैसे वाला टैब: फ़ोन की कौन-सी पंक्ति शीट में नहीं, किसकी रक़म बदली हुई है */
    const bad = t => { const g = (B.st.lost || {})[t]; return !!g && !!(g.miss.length || g.chg.length); };
    function check(t, rows, all, ids) {
      const L = B.st.lost = B.st.lost || {}; if (!all) { if (L[t]) L[t].miss = L[t].miss.filter(i => !ids.has(i)); return; }
      const mine = new Set(out(t).map(r => String(r[0]))), at = new Map(); rows.forEach((r, i) => { if (i && r[0] && !at.has(r[0])) at.set(r[0], i); });
      const g = L[t] = { miss: [], chg: [] }; for (const r of o.have ? o.have(t) : []) { const id = String(r[0]); if (mine.has(id)) continue; const i = at.get(id); if (i == null) g.miss.push(id); else if (STRICT[t].some(j => String(rows[i][j] == null ? '' : rows[i][j]) !== String(r[j] == null ? '' : r[j]))) g.chg.push({ id, n: i + 1, now: rows[i][NUM[t][0]] || '' }); }
    }
    /** [{ t, id, now? }]: now = शीट में हाथ से लिखी रक़म; न हो तो पंक्ति ही ग़ायब */
    B.lost = () => Object.entries(B.st.lost || {}).flatMap(([t, g]) => g.miss.map(id => ({ t, id })).concat(g.chg.map(c => ({ t, id: c.id, now: c.now }))));
    /** फ़ोन वाली सही पंक्तियाँ शीट में लौटाना: ग़ायब वाली उसी id से जुड़ती हैं, बदली हुई अपनी जगह ठीक होती है। अगले मिलान में होता है */
    B.back = () => { const l = B.lost(); for (const { t, id, now } of l) if (now === undefined && !out(t).some(r => String(r[0]) === id)) out(t).push(numb(t, o.have(t).find(r => r[0] === id))); for (const { t } of l) cur(t).n = 0; if (l.some(x => x.now !== undefined)) B.st.fix = 1; save(); return l.length; };
    const numb = (t, r) => r.map((v, i) => NUM[t].includes(i) && /^\d+$/.test(v) ? +v : v);
    /** अभी-अभी पढ़ी जगह पर ही लिखना: ठीक पहले pull पूरा टैब पढ़ चुका होता है */
    async function mend() {
      const put = []; for (const [t, g] of Object.entries(B.st.lost || {})) for (const c of g.chg) { const r = o.have(t).find(x => x[0] === c.id); if (r) put.push({ range: `'${t}'!A${c.n}`, values: [numb(t, r)] }); cur(t).n = 0; }
      if (put.length) await o.http(U('/values:batchUpdate'), J({ valueInputOption: 'RAW', data: put })); delete B.st.fix; save();
    }
    async function push() {
      let n = 0;
      for (const t of Object.keys(TABS)) { const l = out(t).slice(); for (let i = 0; i < l.length; i += 400) { const g = l.slice(i, i + 400); await o.http(U('/values/' + enc(`'${t}'!A1:${colA(TABS[t].length)}1`) + ':append?valueInputOption=RAW&insertDataOption=INSERT_ROWS'), J({ majorDimension: 'ROWS', values: g }, 1)); n += g.length; } }
      return n;
    }
    /** फ़ीस_सार: यही एक टैब दोबारा लिखा जाता है। rows = [[key, बाकी या '', अगली तारीख़, महीने की फ़ीस, कुल जमा, आख़िरी जमा, आख़िरी तारीख़, योजना]]।
     *  पहले 4 खाने 1.0.5 वाले ही; दाएँ के 1.0.6 से। key_2 = key दोबारा: कोई पुराना ऐप केवल पहले 4 खाने लिख दे तो पढ़ने वाला पहचान ले कि दाएँ का हिस्सा किसी और छात्र का है */
    B.summary = async (rows, at) => {
      const h = JSON.stringify(rows); if (h === B.st.sum) return 0; const n = Math.max(rows.length, B.st.sumN || 0), v = [...Array(n)].map((_, i) => rows[i] ? rows[i].slice(0, 3).concat(at, SUMX.slice(0, 5).map((_, j) => rows[i][3 + j] == null ? '' : rows[i][3 + j]), rows[i][0]) : Array(10).fill(''));
      if (!B.st.sumW) { const p = ((await o.http(U('?fields=sheets.properties'))).sheets || []).map(s => s.properties).find(p => p.title === SUM); if (!p) throw E('GONE', SUM); const c = (p.gridProperties || {}).columnCount || 0; if (c < 10) await o.http(U(':batchUpdate'), J({ requests: [{ appendDimension: { sheetId: p.sheetId, dimension: 'COLUMNS', length: 10 - c } }] })); await o.http(U('/values:batchUpdate'), J({ valueInputOption: 'RAW', data: [{ range: `'${SUM}'!E1:J1`, values: [SUMX] }] })); B.st.sumW = 1; save(); }
      if (n) await o.http(U('/values:batchUpdate'), J({ valueInputOption: 'RAW', data: [{ range: `'${SUM}'!A2:J${n + 1}`, values: v }] })); B.st.sum = h; B.st.sumN = rows.length; save(); return rows.length;
    };
    async function cycle(full) { await ensure(); await pull(full); let n = 0; if (B.st.fix) { await mend(); await pull(); } if (B.pending()) { n = await push(); await pull(); } return { sent: n, left: B.pending() }; }
    /** जवाब खोया (5xx या नेट) तो शुरू से: पहले पढ़ना */
    B.run = full => B.busy || (B.busy = (async () => { for (let k = 0; ; k++) try { return await cycle(full); } catch (e) { if (!e.once || k > 2) throw e; } })().finally(() => { B.busy = null; }));
    B.reset = () => { B.st.tabs = {}; B.st.made = ''; save(); };
    return B;
  }
  G.ALFABook = Object.assign(make, { TABS, SUM, SUMC, SUMX, STRICT });
  if (typeof module !== 'undefined') module.exports = G.ALFABook;
})(typeof window !== 'undefined' ? window : globalThis);
