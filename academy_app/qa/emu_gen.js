// emulator की जाँच के लिए पन्ने में डलने वाली फ़ाइल: नकली Google (fake.js) + नकली छात्र (t2.js के mk, seed)। चलाना: node emu_gen.js > emu_page.js
const fs = require('fs'), path = require('path'), rd = f => fs.readFileSync(path.join(__dirname, f), 'utf8'), l = rd('t2.js').split('\n'), a = l.findIndex(x => x.startsWith('const mk =')), b = l.findIndex(x => x.startsWith('if (require.main'));
console.log(`window.emuStart = async full => {
  const Buffer = { from: b => ({ b64: b }) }, module = {}, exports = {};
${rd('fake.js')}
  const Q = { COLS: ALFASync.COLS };
${l.slice(a, b).join('\n')}
  const F = window.F = module.exports(ALFASync.COLS); if (window.EMUG) { Object.assign(F.G, EMUG.G); Object.assign(F.D, EMUG.D); } else mk(F); const S0 = window.fetch.bind(window), ask0 = N.ask;
  window.fetch = async (u, o = {}) => { if (!String(u).startsWith('https://') || String(u).startsWith(location.origin)) return S0(u, o); const r = await F.http(String(u), o); if (!r.status) throw new Error('net'); return r.bin ? new Response(Uint8Array.from(atob(r.bin.b64), c => c.charCodeAt(0)), { status: 200 }) : new Response(JSON.stringify(r.json || {}), { status: r.status }); };
  N.ask = (m, ...x) => m === 'getToken' ? Promise.resolve({ ok: true, token: 'T' }) : m === 'pickAccount' ? Promise.resolve({ ok: true, email: 'test@example.com' }) : ask0(m, ...x);
  const ph = { ev: async f => f(), a: async (n, v) => { await A[n](v); commit(); } };
  window.syn = async () => { for (let i = 0; i < 400 && SY.busy; i++) await new Promise(r => setTimeout(r, 25)); await syncNow(); return SY.err + '|' + SY.bad.join(';') + '|' + syncN(); };
  if (full) { await A.signin(); await syn(); await seed(ph); PEND.length = 0; N.put('b_pend', []); fold(); }
  return syn();
};`);
