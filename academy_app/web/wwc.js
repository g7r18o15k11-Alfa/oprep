/* "Work with Claude" पन्ना: डायरी का मॉड्यूल (diary.js, डायरी थ्रेड का) यहीं टँगता है। डेटा निदेशक के निजी Drive की एक फ़ाइल, पता केवल निजी config में (diaryId)।
 * ऐप हर बदलाव पर पूरा पर्दा दोबारा बनाता है, इसलिए डायरी अपने डिब्बे में रहती है और वही डिब्बा नई जगह रख दिया जाता है। कोच रूप में न दिखता है, न पढ़ा जाता है */
'use strict';
const WWC = (() => {
  const G = { on: () => !!CFG.diaryId && OWNER() && typeof WORKDIARY === 'object' }; let box = null, en = 0;
  const get = async ask => { await gTok(ask, true); const r = await gReq('https://www.googleapis.com/drive/v3/files/' + encodeURIComponent(CFG.diaryId) + '?alt=media', {}, true); if (!r || !r.ok) throw Object.assign(new Error(), { code: 'HTTP' + (r ? r.status : 0) }); const j = await r.json(); if (!j || j.v !== 1 || !j.entries || !G.on()) throw new Error('diary'); N.put('wwc', j); return j; };
  G.get = get;
  /** फ़ोन की प्रति हो तो तुरंत वही, नई पीछे से; न हो तो नेट से */
  const load = () => { const c = N.get('wwc', null); if (!c) return get(true); get(true).then(j => { if (box) WORKDIARY.update(j); }).catch(() => { }); return c; };
  G.show = () => { const h = $('#wwc'); if (!h || !G.on()) return G.off(); if (box && en !== S.en) G.off(); if (!box) { box = document.createElement('div'); en = S.en; h.replaceChildren(box); WORKDIARY.mount(box, { load, head: false, en: !!S.en, open: u => { if (!/^https:\/\//.test(u)) return; if (!AN) { if (window.TESTURL) TESTURL(u); return; } if (N.run('openUrl', u, '') === false) say(L('लिंक नहीं खुला', 'The link did not open')); } }); } else if (box.parentNode !== h) h.replaceChildren(box); };
  G.off = () => { if (box) { WORKDIARY.unmount(); box = null; } };
  G.wipe = () => { G.off(); N.put('wwc', null); };
  return G;
})();
SH.wwc = () => page(`<h2 lang="en">Work with Claude</h2>`, '<div id="wwc"></div>');
A.wwc = () => { if (WWC.on()) open('wwc', {}); };
const after1 = after; after = async top => { if (top && top.t === 'wwc') WWC.show(); else if (!S.stack.some(o => o.t === 'wwc')) WWC.off(); return after1(top); };
