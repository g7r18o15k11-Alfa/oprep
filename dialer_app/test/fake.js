// नकली Google Sheets + Drive (याद में)। lose: अगले n लिखने वाले अनुरोधों का जवाब खो जाता है (काम हो जाता है)
module.exports = COLS => {
  const G = { 'छात्र': [COLS.slice()], 'रोल': [['key', 'समय', 'ऐप', 'रोल']], 'बदलाव': [['समय', 'ऐप', 'key', 'खाना', 'पहले', 'अब']] }, D = {}; let id = 0;
  const F = { G, D, lose: 0, online: true, calls: 0, lag: 3, fail: 0, status: 0 };
  const ci = s => [...s].reduce((a, c) => a * 26 + c.charCodeAt(0) - 64, 0) - 1;
  const parse = r => { const m = /^'?([^'!]+)'?!([A-Z]+)(\d+)(?::([A-Z]+)(\d*))?$/.exec(r); return { t: G[m[1]], n: m[1], c: ci(m[2]), r: +m[3] - 1, c2: m[4] ? ci(m[4]) : ci(m[2]), r2: m[4] ? (m[5] ? +m[5] - 1 : Infinity) : +m[3] - 1 }; };
  const trim = a => { a = a.map(x => x === undefined ? '' : x); while (a.length && a[a.length - 1] === '') a.pop(); return a; };
  const w = (r, vals) => { const p = parse(r); vals.forEach((row, i) => { const q = p.t[p.r + i] = p.t[p.r + i] || []; row.forEach((v, j) => { q[p.c + j] = String(v); }); }); };
  F.http = async (url, opt = {}) => {
    F.calls++; await new Promise(r => setTimeout(r, Math.random() * F.lag)); if (!F.online) return { status: 0 }; if (F.status) return { status: F.status, json: { error: { message: 'x' } } }; if (F.fail > 0) { F.fail--; return { status: 429, json: {} }; }
    const u = new URL(url), P = decodeURIComponent(u.pathname), M = opt.method || 'GET', B = opt.body && /json/.test(opt.headers['Content-Type']) ? JSON.parse(opt.body) : opt.body; let out;
    if (/values:batchGet/.test(P)) out = { valueRanges: u.searchParams.getAll('ranges').map(r => { const p = parse(r), v = []; for (let i = p.r; i <= Math.min(p.r2, p.t.length - 1); i++) v.push(trim((p.t[i] || []).slice(p.c, p.c2 + 1))); while (v.length && !v[v.length - 1].length) v.pop(); return v.length ? { values: v } : {}; }) };
    else if (/:append$/.test(P)) { const r = /values\/(.+):append$/.exec(P)[1], p = parse(r); let e = p.t.length; while (e > 1 && !trim((p.t[e - 1] || []).slice()).length) e--; p.t.splice(e, 0, ...B.values.map(x => x.map(String))); out = { updates: { updatedRange: `'${p.n}'!A${e + 1}:${'D'}${e + B.values.length}` } }; if (B.values.length === 1) out.updates.updatedRange = `'${p.n}'!A${e + 1}:D${e + 1}`; }
    else if (/values:batchUpdate/.test(P)) { B.data.forEach(d => w(d.range, d.values)); out = {}; }
    else if (/\/upload\/drive/.test(P)) { const m = /files\/([^/]+)$/.exec(P), meta = JSON.parse(/charset=UTF-8\r\n\r\n([\s\S]*?)\r\n--/.exec(opt.body)[1]), b = /base64\r\n\r\n([\s\S]*?)\r\n--/.exec(opt.body)[1]; if (m) { if (!D[m[1]]) return { status: 404, json: {} }; D[m[1]].b = b; out = { id: m[1] }; } else { const k = 'f' + (++id); D[k] = { name: meta.name, parents: meta.parents, b }; out = { id: k }; } }
    else if (/drive\/v3\/files$/.test(P) && M === 'POST') { const k = 'd' + (++id); D[k] = { name: B.name, dir: 1 }; out = { id: k }; }
    else if (/drive\/v3\/files$/.test(P)) { const q = u.searchParams.get('q'), n = /name='([^']+)'/.exec(q)[1]; out = { files: Object.keys(D).filter(k => D[k].name === n).map(k => ({ id: k })) }; }
    else throw new Error('अनजान ' + url);
    await new Promise(r => setTimeout(r, Math.random() * F.lag));
    if (M !== 'GET' && F.lose > 0) { F.lose--; return { status: 0 }; }
    return { status: 200, json: out };
  };
  return F;
};
