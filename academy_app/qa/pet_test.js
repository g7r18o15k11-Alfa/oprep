const P = require('../www/pet.js'), A = require('assert'); let n = 0; const t = (x, a, b) => { A.deepStrictEqual(a, b, x); n++; };
const run = { u: 'time' }, hj = { u: 'ftin' }, ft = { u: 'ft' };
t('5:48', P.petParse(run, '5:48'), 348); t('548', P.petParse(run, '548'), 348); t('12:05', P.petParse(run, '1205'), 725); t('5.48', P.petParse(run, '5.48'), 348); t('ग़लत सेकंड', P.petParse(run, '5:75'), NaN); t('अकेला 5', P.petParse(run, '5'), NaN); t('ख़ाली', P.petParse(run, ' '), null);
t("4.8", P.petParse(hj, '4.8'), 56); t("4'10", P.petParse(hj, "4'10"), 58); t('4', P.petParse(hj, '4'), 48); t('4.13', P.petParse(hj, '4.13'), NaN); t('16.5', P.petParse(ft, '16.5'), 16.5); t('अक्षर', P.petParse(ft, 'abc'), NaN);
const S = P.petEvents('बिहार पुलिस सिपाही', 'पुरुष'); t('सिपाही स्पर्धाएँ', S.map(e => e.k), ['run', 'hj', 'shot']); t('5:00 ठीक पूरे अंक नहीं', P.scoreEvent(S[0], 300).marks, 40); t('6:00 पास', P.scoreEvent(S[0], 360).pass, true); t('6:01 फ़ेल', P.scoreEvent(S[0], 361).pass, false); t('सीमा', P.petPass(S[1]), 48);
const H = P.petEvents('बिहार होमगार्ड', 'महिला'); t('होमगार्ड में मानक नहीं', H.map(P.petPass), [null, null, null, null]); t('महिला अग्निवीर में मानक नहीं', P.petPass(P.petEvents('अग्निवीर', 'महिला')[0]), null);
console.log('PASS', n);
