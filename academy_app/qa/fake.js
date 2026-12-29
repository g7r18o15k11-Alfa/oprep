// नकली Google Sheets + Drive (याद में)। जनरेटर के qa/sync/fake.js पर आधारित + नए टैब। lose: अगले n लिखने वाले अनुरोधों का जवाब खोता है (काम हो जाता है)
module.exports = COLS => {
  const G = { 'छात्र': [COLS.slice()], 'रोल': [['key', 'समय', 'ऐप', 'रोल']], 'बदलाव': [['समय', 'ऐप', 'key', 'खाना', 'पहले', 'अब']] }, D = {}; let id = 0;
  const CC = {}; const X = { x0: { name: 'ALFA पहचान (निजी)', G: { 'पहचान': [['नाम', 'पहचान पत्र', 'पूरा नंबर', 'कब लिखा', 'key']] } } }; let C = G; const F = { G, D, X, CC, lose: 0, online: true, calls: 0, lag: 3, fail: 0, status: 0, writes: 0 };
  const ci = s => [...s].reduce((a, c) => a * 26 + c.charCodeAt(0) - 64, 0) - 1, ca = i => i > 25 ? ca(Math.floor(i / 26) - 1) + String.fromCharCode(65 + i % 26) : String.fromCharCode(65 + i);
  const parse = r => { const m = /^'?([^'!]+)'?!([A-Z]+)(\d+)(?::([A-Z]+)(\d*))?$/.exec(r); if (!m) throw new Error('range ' + r); return { t: C[m[1]], n: m[1], c: ci(m[2]), r: +m[3] - 1, c2: m[4] ? ci(m[4]) : ci(m[2]), r2: m[4] ? (m[5] ? +m[5] - 1 : Infinity) : +m[3] - 1 }; };
  const trim = a => { a = a.map(x => x === undefined ? '' : x); while (a.length && a[a.length - 1] === '') a.pop(); return a; };
  const w = (r, vals) => { const p = parse(r); if (C === G && CC[p.n] && vals.some(v => p.c + v.length > CC[p.n])) throw new Error('grid ' + r); vals.forEach((row, i) => { while (p.t.length <= p.r + i) p.t.push([]); const q = p.t[p.r + i]; row.forEach((v, j) => { q[p.c + j] = v; }); }); };
  F.http = async (url, opt = {}) => {
    F.calls++; await new Promise(r => setTimeout(r, Math.random() * F.lag)); if (!F.online) return { status: 0 }; if (F.status) return { status: F.status, json: { error: { message: 'x' } } }; if (F.xs && /spreadsheets\/x\d/.test(url)) return { status: F.xs, json: { error: { message: 'no' } } }; if (F.fail > 0) { F.fail--; return { status: 429, json: {} }; }
    { const m = /spreadsheets\/([^/:?]+)/.exec(decodeURIComponent(url)); C = m && X[m[1]] ? X[m[1]].G : G; }
    const u = new URL(url), P = decodeURIComponent(u.pathname), M = opt.method || 'GET', B = opt.body && /json/.test(opt.headers['Content-Type'] || opt.headers['content-type']) ? JSON.parse(opt.body) : opt.body; let out; if (M !== 'GET') F.writes++;
    if (/values:batchGet/.test(P)) { const rs = u.searchParams.getAll('ranges'); const gone = rs.find(r => !parse(r).t); if (gone) return { status: 400, json: { error: { message: 'Unable to parse range: ' + gone } } }; out = { valueRanges: rs.map(r => { const p = parse(r), v = []; for (let i = p.r; i <= Math.min(p.r2, p.t.length - 1); i++) v.push(trim((p.t[i] || []).slice(p.c, p.c2 + 1))); while (v.length && !v[v.length - 1].length) v.pop(); return v.length ? { values: v } : {}; }) }; }
    else if (M === 'GET' && /\/values\/[^:]+![A-Z]+\d+(:[A-Z]+\d*)?$/.test(P)) { const p = parse(/values\/(.+)$/.exec(P)[1]); if (!p.t) return { status: 400, json: { error: { message: 'Unable to parse range' } } }; out = { values: p.t.slice(p.r, p.r2 + 1).map(r => trim((r || []).slice(p.c, p.c2 + 1))) }; }
    else if (/:append$/.test(P)) { const r = /values\/(.+):append$/.exec(P)[1], p = parse(r); let e = p.t.length; while (e > 1 && !trim((p.t[e - 1] || []).slice()).length) e--; p.t.splice(e, 0, ...B.values.map(x => x.slice())); const L = ca(p.c2); out = { updates: { updatedRange: `'${p.n}'!A${e + 1}:${L}${e + B.values.length}` } }; }
    else if (/v4\/spreadsheets$/.test(P) && M === 'POST') { const k = 'x' + (++id); X[k] = { name: B.properties.title, G: Object.fromEntries(B.sheets.map(s => [s.properties.title, []])) }; out = { spreadsheetId: k }; }
    else if (/values:batchUpdate/.test(P)) { B.data.forEach(d => w(d.range, d.values)); out = {}; }
    else if (/spreadsheets\/[^/]+:batchUpdate$/.test(P)) { for (const q of B.requests) { if (!q.addSheet) continue; const t = q.addSheet.properties.title; if (G[t]) return { status: 400, json: { error: { message: 'already exists' } } }; G[t] = []; CC[t] = (q.addSheet.properties.gridProperties || {}).columnCount || 26; } for (const q of B.requests) if (q.appendDimension) CC[Object.keys(G)[q.appendDimension.sheetId]] += q.appendDimension.length; out = {}; }
    else if (/spreadsheets\/[^/]+$/.test(P)) out = { sheets: Object.keys(G).map((title, i) => ({ properties: { title, sheetId: i, gridProperties: { columnCount: CC[title] || 60, rowCount: 1000 } } })) };
    else if (/\/upload\/drive/.test(P) && !/base64\r\n\r\n/.test(opt.body)) { const m = /files\/([^/]+)$/.exec(P), k = m ? m[1] : 'b' + (++id), n = /"name":"([^"]+)"/.exec(opt.body); D[k] = { name: n ? n[1] : (D[k] || {}).name, txt: opt.body, b: '', at: new Date().toISOString() }; out = { id: k }; }
    else if (/\/upload\/drive/.test(P)) { const m = /files\/([^/]+)$/.exec(P), meta = JSON.parse(/charset=UTF-8\r\n\r\n([\s\S]*?)\r\n--/.exec(opt.body)[1]), b = /base64\r\n\r\n([\s\S]*?)\r\n--/.exec(opt.body)[1]; if (m) { if (!D[m[1]]) return { status: 404, json: {} }; D[m[1]].b = b; D[m[1]].at = new Date().toISOString(); out = { id: m[1], modifiedTime: D[m[1]].at }; } else { const k = 'f' + (++id); D[k] = { name: meta.name, parents: meta.parents, b, at: new Date().toISOString() }; out = { id: k, modifiedTime: D[k].at }; } }
    else if (/drive\/v3\/files$/.test(P) && M === 'POST') { const k = 'd' + (++id); D[k] = { name: B.name, dir: 1 }; out = { id: k }; }
    else if (/drive\/v3\/files$/.test(P)) { const q = u.searchParams.get('q'), n = /name='([^']+)'/.exec(q), d = /'([^']+)' in parents/.exec(q); out = { files: Object.keys(D).filter(k => (n ? D[k].name === n[1] : 1) && (d ? (D[k].parents || []).includes(d[1]) : 1)).map(k => ({ id: k, name: D[k].name, modifiedTime: D[k].at, createdTime: D[k].at, mimeType: 'image/jpeg' })) }; }
    else if (/drive\/v3\/files\/([^/]+)$/.test(P)) { const k = /files\/([^/]+)$/.exec(P)[1]; if (!D[k]) return { status: 404, json: {} }; return { status: 200, bin: Buffer.from(D[k].b, 'base64') }; }
    else throw new Error('अनजान ' + url);
    await new Promise(r => setTimeout(r, Math.random() * F.lag));
    if (M !== 'GET' && F.lose > 0) { F.lose--; return { status: 0 }; }
    return { status: 200, json: out };
  };
  return F;
};
