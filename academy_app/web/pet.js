/* फ़िज़िकल के अंक-नियम: हाज़िरी v1.0 से ज्यों के त्यों (OPrep के जाँचे नियम, अधिसूचना-लिंक सहित)। नियम ख़ाली हो तो मानक नहीं दिखता */
'use strict';
const DEF_PET = {
  sipahi: { merit: true, src: 'https://csbc.bihar.gov.in/Advt/Advt-01-2025-Constables.pdf', note: 'तीनों स्पर्धाओं में अलग-अलग पास होना ज़रूरी। गोला और ऊँची कूद में 3 मौके। कुल अंक = मेरिट।',
    m: [{ k: 'run', l: 'दौड़ 1 मील (1.6 km)', u: 'time', lower: 1, b: [[300, 50, 1], [320, 40], [340, 30], [360, 20]] },
        { k: 'hj', l: 'ऊँची कूद', u: 'ftin', b: [[60, 25], [56, 21], [52, 17], [48, 13]] },
        { k: 'shot', l: 'गोला फेंक (16 पाउंड)', u: 'ft', b: [[21, 25], [20, 21], [19, 17], [18, 13], [16, 9]] }],
    f: [{ k: 'run', l: 'दौड़ 1 km', u: 'time', lower: 1, b: [[240, 50, 1], [260, 40], [280, 30], [300, 20]] },
        { k: 'hj', l: 'ऊँची कूद', u: 'ftin', b: [[48, 25], [44, 21], [40, 17], [36, 13]] },
        { k: 'shot', l: 'गोला फेंक (12 पाउंड)', u: 'ft', b: [[17, 25], [16, 21], [15, 17], [14, 13], [12, 9]] }] },
  daroga: { src: 'https://bpssc.bihar.gov.in/Notices/Advt.%2005-2025.pdf', note: 'केवल पास/फ़ेल, अंक नहीं। हर स्पर्धा में अलग-अलग पास होना ज़रूरी।',
    m: [{ k: 'run', l: 'दौड़ 1 मील (1.6 km)', u: 'time', lower: 1, q: 1, b: [[390, 0]] }, { k: 'hj', l: 'ऊँची कूद', u: 'ftin', q: 1, b: [[48, 0]] }, { k: 'lj', l: 'लंबी कूद', u: 'ftin', q: 1, b: [[144, 0]] }, { k: 'shot', l: 'गोला फेंक (16 पाउंड)', u: 'ft', q: 1, b: [[16, 0]] }],
    f: [{ k: 'run', l: 'दौड़ 1 km', u: 'time', lower: 1, q: 1, b: [[360, 0]] }, { k: 'hj', l: 'ऊँची कूद', u: 'ftin', q: 1, b: [[36, 0]] }, { k: 'lj', l: 'लंबी कूद', u: 'ftin', q: 1, b: [[108, 0]] }, { k: 'shot', l: 'गोला फेंक (12 पाउंड)', u: 'ft', q: 1, b: [[10, 0]] }] },
  agniveer: { src: 'https://www.telangana.gov.in/wp-content/uploads/2026/02/Recruitment-Notification-for-AGNIVEER-2027.pdf', note: 'दक्षिणी मैदान ARO की अग्निवीर 2027 अधिसूचना से; सेना रैली से पहले बदल सकती है। 6:15 से ज़्यादा समय / 6 से कम पुल-अप = असफल।',
    m: [{ k: 'run', l: 'दौड़ 1.6 km', u: 'time', lower: 1, b: [[330, 60], [345, 48], [360, 36], [375, 24]] }, { k: 'pull', l: 'पुल-अप', u: 'cnt', b: [[10, 40], [9, 33], [8, 27], [7, 21], [6, 16]] }, { k: 'ditch', l: '9 फ़ीट गड्ढा', u: 'bool', q: 1, b: [[1, 0]] }, { k: 'zz', l: 'ज़िग-ज़ैग बैलेंस', u: 'bool', q: 1, b: [[1, 0]] }],
    f: [] },
  sscgd: { src: 'https://cdn.s3waas.gov.in/s3e5841df2166dd424a57127423d276bbe/uploads/2025/12/17646730408096.pdf', note: 'केवल दौड़, केवल पास/फ़ेल। लद्दाख के लिए अलग मानक (पुरुष 1.6 km/7 मिनट, महिला 800 m/5 मिनट)।',
    m: [{ k: 'run', l: 'दौड़ 5 km', u: 'time', lower: 1, q: 1, b: [[1440, 0]] }], f: [{ k: 'run', l: 'दौड़ 1.6 km', u: 'time', lower: 1, q: 1, b: [[510, 0]] }] },
  homeguard: { src: '', note: 'होमगार्ड के आधिकारिक मानक अभी ऐप में नहीं भरे — सेटिंग › फ़िज़िकल के नियम में जोड़ें।', m: [], f: [] },
  other: { src: '', note: 'अपनी स्पर्धाएँ सेटिंग में जोड़ें।', m: [], f: [] },
};
function scoreEvent(e, v) {   // → {marks, pass} या null (मान नहीं)
  if (v == null || v === '' || Number.isNaN(v)) return null;
  if (e.u === 'bool') return { marks: 0, pass: !!v };
  const x = e.u === 'ft' ? Math.floor(v) : v;
  for (const [lim, mk, ex] of e.b) { if (e.lower ? (ex ? x < lim : x <= lim) : (ex ? x > lim : x >= lim)) return { marks: mk, pass: true }; }
  return { marks: 0, pass: false };
}
const petPad = n => String(n).padStart(2, '0'), petKey = t => ({ 'बिहार पुलिस सिपाही': 'sipahi', 'बिहार पुलिस दरोगा': 'daroga', 'अग्निवीर': 'agniveer', 'SSC GD': 'sscgd', 'बिहार होमगार्ड': 'homeguard' })[t] || 'other';
/** छात्र की स्पर्धाएँ। नियम न हों तो बिना मानक के चार आम स्पर्धाएँ */
function petEvents(target, gender) {
  const g = gender === 'महिला' ? 'f' : 'm', ev = (DEF_PET[petKey(target)][g] || []).filter(e => e.u !== 'bool');
  return ev.length ? ev : [{ k: 'run', l: g === 'f' ? 'दौड़ 1 km' : 'दौड़ 1.6 km', u: 'time', lower: 1, b: [] }, { k: 'hj', l: 'ऊँची कूद', u: 'ftin', b: [] }, { k: 'lj', l: 'लंबी कूद', u: 'ftin', b: [] }, { k: 'shot', l: 'गोला फेंक', u: 'ft', b: [] }];
}
/** पास होने की सीमा (नहीं पता तो null) */
const petPass = e => e.b.length ? e.b[e.b.length - 1][0] : null;
/** लिखा हुआ → संख्या। दौड़ 5:48 या 548; कूद 4.8 = 4 फ़ीट 8 इंच। समझ न आए तो NaN, ख़ाली तो null */
function petParse(e, raw) {
  const t = String(raw == null ? '' : raw).trim(); if (!t) return null; let m;
  if (e.u === 'time') { m = /^(\d{1,2})\s*[:. ]\s*(\d{2})$/.exec(t) || /^(\d{1,2})(\d{2})$/.exec(t); return m && +m[2] < 60 ? +m[1] * 60 + +m[2] : NaN; }
  if (e.u === 'ftin') { m = /^(\d{1,2})(?:\s*['.: ]\s*(\d{1,2}))?$/.exec(t); return m && +(m[2] || 0) < 12 ? +m[1] * 12 + +(m[2] || 0) : NaN; }
  return /^\d+(\.\d+)?$/.test(t) ? +t : NaN;
}
if (typeof module !== 'undefined') module.exports = { DEF_PET, petEvents, petPass, petParse, scoreEvent };
