/* अधूरी एंट्री का ड्राफ़्ट: दाख़िला, फ़ीस और ख़र्च लिखते-लिखते कॉल आ जाए, ऐप बंद हो या ग़लती से पीछे चले जाएँ, तो लिखा हुआ बचे।
 * केवल इसी फ़ोन में, 7 दिन; शीट में नहीं जाता। सहेजते ही अपने-आप हटता है। सुधार वाले पन्ने (रसीद बदलना, फ़ॉर्म बदलना) इसमें नहीं आते */
'use strict';
const DR = (() => {
  let d = N.get('drafts', {}), cur = null, tm0 = 0; const G = {}, DAY = 864e5, put = () => N.put('drafts', d), has = v => String(v == null ? '' : v).trim() !== '';
  /** खुला पन्ना किस ड्राफ़्ट का है; नहीं तो '' */
  const keyOf = o => !o || S.coach ? '' : o.t === 'take' ? o.edit || o.neu || o.done ? '' : 'take:' + o.k : o.t === 'spend' ? o.fix || o.rec ? '' : o.inc ? 'inc' : 'spend' : o.t === 'adm' ? S.f.key || S.f.old ? '' : 'adm' : '';
  G.key = keyOf;
  const fee = f => !!(f.ty || has(f.utr) || has(f.cash) || has(f.disc) || (f.nw || []).length || Object.keys(f.ln || {}).length || Object.keys(f.off || {}).length || f.mn != null || f.old), dirty = (k, f) => k === 'adm' ? ['name', 'father', 'mobile', 'pmobile', 'dob', 'addr', 'gmail', '_ph'].some(x => has(f[x])) && !(f.lead && !['father', 'pmobile', 'dob', 'addr', 'gmail', '_ph', 'batch'].some(x => has(f[x]))) : k.startsWith('take') ? fee(f) : has(f.amt) || has(f.to) || has(f.note) || has(f._pic);
  const cntOf = (k, f) => k === 'adm' ? D.S.filter(s => s.name === String(f.name || '').trim() && ALFASync.tel(s.mobile) === ALFASync.tel(f.mobile)).length : k.startsWith('take') ? D.pays.filter(p => p.key === k.slice(5)).length : D.cash.filter(e => !e.fix && e.amt === num(f.amt) && e.head === f.head && e.date === f.date).length;
  const save = () => { clearTimeout(tm0); tm0 = 0; if (!cur || !cur.hot) return; const f = { ...cur.f }; for (const x of ['_pay', '_ud', 'uw']) delete f[x]; if (String(f._ph || '').length > 6e5) delete f._ph; if (String(f._pic || '').length > 12e5) delete f._pic; d[cur.k] = { f, at: Date.now(), n: cur.n }; put(); };
  /** हर बार पर्दा बनने पर: पन्ना खुला है तो याद रखो; बंद हुआ और एंट्री बन गई तो ड्राफ़्ट हटाओ */
  G.tick = () => { const o = S.stack.filter(x => ['take', 'adm', 'spend'].includes(x.t)).pop(), top = S.stack[S.stack.length - 1], k = o === top || S.mn ? keyOf(o) : cur && S.stack.includes(cur.o) ? cur.k : '';
    if (cur && (k !== cur.k || o !== cur.o)) { if (cur.hot) { if (cntOf(cur.k, cur.f) > cur.n0) G.drop(cur.k); else save(); } cur = null; }
    if (!k || o !== top) return; const f = S.f; if (!cur) cur = { k, o, f, n0: cntOf(k, f), n: k.startsWith('take') ? cntOf(k, f) : 0 }; cur.f = f; const y = dirty(k, f); if (!cur.hot && !y) { if (k !== 'take') cur.n0 = cntOf(k, f); return; } if (!y) { cur.hot = 0; G.drop(k); return; } if (!cur.hot) { cur.hot = 1; cur.n0 = k.startsWith('take') ? cur.n0 : cntOf(k, f); } save(); };
  G.drop = k => { if (d[k]) { delete d[k]; put(); } };
  G.reset = () => { clearTimeout(tm0); cur = null; d = {}; put(); };
  /** अब भी काम के ड्राफ़्ट: 7 दिन के भीतर; छात्र हो, और फ़ीस के ड्राफ़्ट के बाद उसकी कोई रसीद न बनी हो */
  G.list = () => { let ch = 0; for (const k in d) { const x = d[k], s = k.startsWith('take:') && by(k.slice(5)); if (Date.now() - x.at > 7 * DAY || (k.startsWith('take:') && D.S.length && (!s || cntOf(k, x.f) !== x.n))) { delete d[k]; ch = 1; } } if (ch) put(); return S.coach ? [] : Object.keys(d).sort((a, b) => d[b].at - d[a].at); };
  const when = t => { const x = new Date(t), p = n => String(n).padStart(2, '0'), day = x.getFullYear() + '-' + p(x.getMonth() + 1) + '-' + p(x.getDate()); return (day === T ? L('आज ', 'Today ') : dt(day) + ', ') + tm(p(x.getHours()) + ':' + p(x.getMinutes())); };
  const what = k => { const f = d[k].f, a = num(k === 'adm' ? 0 : f.amt); return [k === 'adm' ? esc(f.name || f.mobile || '') : k.startsWith('take:') ? esc(nm(k.slice(5))) : esc(f.to || (f.head ? X(f.head) : '')), a ? rs(a) : ''].filter(Boolean).join(', '); }, name = k => k === 'adm' ? L('अधूरा दाख़िला', 'Unfinished admission') : k.startsWith('take') ? L('अधूरी फ़ीस-एंट्री', 'Unfinished fee entry') : k === 'inc' ? L('अधूरी आमदनी', 'Unfinished income') : L('अधूरा ख़र्च', 'Unfinished expense');
  const x = k => `<button class="ivx" aria-label="${L('ड्राफ़्ट हटाएँ', 'Discard draft')}" ${act1('drDel', k)}>${ic('x')}</button>`;
  G.rows = () => G.list().map(k => `<div class="fl1 drr"><span class="ac">${ic('edit')}</span><button class="tx" ${act1('drGo', k)}><span class="nm">${name(k)}</span><span class="sub">${[what(k), when(d[k].at)].filter(Boolean).join(', ')}</span></button>${x(k)}</div>`).join('');
  /** नया पन्ना खोलते ही ऊपर: पिछली बार का अधूरा लिखा वापस लाएँ? लिखना शुरू होते ही हट जाती है */
  G.strip = o => { const k = keyOf(o); if (!k || dirty(k, S.f) || !G.list().includes(k)) return ''; return `<div class="nt drs"><span>${name(k)}: ${[what(k), when(d[k].at)].filter(Boolean).join(', ')}</span><button class="ac2" ${act1('drBack', k)}>${L('वापस लाएँ', 'Restore')}</button>${x(k)}</div>`; };
  G.back = k => { const y = d[k]; if (!y) return; cur = null; const f = clone(y.f), o = tops(); S.bad = 0; if (o && keyOf(o) === k) { S.f = f; if (o.t === 'take') o.f = f; draw(); } else { S.stack = []; S.f = f; k === 'adm' ? open('adm') : k.startsWith('take:') ? open('take', { k: k.slice(5), f }) : open('spend', k === 'inc' ? { inc: 1 } : {}); } };
  document.querySelector('#ph').addEventListener('input', () => { if (!cur) return; cur.f = tops() === cur.o ? S.f : cur.f; if (!dirty(cur.k, cur.f)) return; if (!cur.hot) { cur.hot = 1; if (!cur.k.startsWith('take')) cur.n0 = cntOf(cur.k, cur.f); document.querySelectorAll('.drs').forEach(e => e.remove()); } clearTimeout(tm0); tm0 = setTimeout(save, 400); });
  document.addEventListener('visibilitychange', () => { if (document.hidden && tm0) save(); }); window.addEventListener('pagehide', () => { if (tm0) save(); });
  return G;
})();
Object.assign(A, { drGo: k => DR.back(k), drBack: k => DR.back(k), drDel: k => { DR.drop(k); draw(); say(L('ड्राफ़्ट हटा', 'Draft discarded')); } });
