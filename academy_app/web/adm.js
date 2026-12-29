/* दाख़िला: जनरेटर वाला साफ़ फ़ॉर्म (फ़ोटो, छात्र, संपर्क, एडमिशन) और उसी पन्ने पर फ़ीस, ताकि एक ही बार में दाख़िला और रसीद हो।
 * page.js के बाद लोड होता है। फ़ीस का हिसाब वही takeCalc है जो "फ़ीस लेना" पन्ने पर; यहाँ छात्र अभी बना नहीं, इसलिए draft() उसकी जगह लेता है */
'use strict';
Object.assign(EN, { 'नहीं चाहिए': 'Not needed' });

/* ---------- ज़िला: अंग्रेज़ी में लिखा भी हिंदी वाले नाम में गिने ---------- */
const DIST = Object.fromEntries('Araria अररिया|Arwal अरवल|Aurangabad औरंगाबाद|Banka बाँका|Begusarai बेगूसराय|Bhagalpur भागलपुर|Bhojpur भोजपुर|Buxar बक्सर|Darbhanga दरभंगा|Gaya गया|Gopalganj गोपालगंज|Jamui जमुई|Jehanabad जहानाबाद|Kaimur कैमूर|Katihar कटिहार|Khagaria खगड़िया|Kishanganj किशनगंज|Kishangunj किशनगंज|Lakhisarai लखीसराय|Madhepura मधेपुरा|Madhubani मधुबनी|Munger मुंगेर|Muzaffarpur मुज़फ़्फ़रपुर|Nalanda नालंदा|Nawada नवादा|Patna पटना|Purnia पूर्णिया|Purnea पूर्णिया|Rohtas रोहतास|Saharsa सहरसा|Samastipur समस्तीपुर|Saran सारण|Sheikhpura शेख़पुरा|Sheohar शिवहर|Sitamarhi सीतामढ़ी|Siwan सीवान|Supaul सुपौल|Vaishali वैशाली'.split('|').map(x => { const [e, h] = x.split(' '); return [e.toLowerCase(), h]; }));
const distN = v => { const t = String(v || '').replace(/\s+/g, ' ').trim(); return DIST[t.toLowerCase().replace(/\s*(district|dist\.?)$/, '')] || t; };
/** राज्य: पड़ोस के दो सबसे ऊपर। शीट में हिंदी नाम जाता है; अंग्रेज़ी में लिखा मिले तो भी वही माना जाता है। ख़ाली = किसी ने भरा नहीं (पुराने छात्र), सूचियों में बिहार जैसा ही चलता है */
const STATE = Object.fromEntries('बिहार=Bihar|पश्चिम बंगाल=West Bengal|झारखंड=Jharkhand|उत्तर प्रदेश=Uttar Pradesh|असम=Assam|सिक्किम=Sikkim|दिल्ली=Delhi|अरुणाचल प्रदेश=Arunachal Pradesh|आंध्र प्रदेश=Andhra Pradesh|उत्तराखंड=Uttarakhand|ओडिशा=Odisha|कर्नाटक=Karnataka|केरल=Kerala|गुजरात=Gujarat|गोवा=Goa|छत्तीसगढ़=Chhattisgarh|तमिलनाडु=Tamil Nadu|तेलंगाना=Telangana|त्रिपुरा=Tripura|नागालैंड=Nagaland|पंजाब=Punjab|मणिपुर=Manipur|मध्य प्रदेश=Madhya Pradesh|महाराष्ट्र=Maharashtra|मिज़ोरम=Mizoram|मेघालय=Meghalaya|राजस्थान=Rajasthan|हरियाणा=Haryana|हिमाचल प्रदेश=Himachal Pradesh|अंडमान और निकोबार=Andaman and Nicobar|चंडीगढ़=Chandigarh|जम्मू और कश्मीर=Jammu and Kashmir|दादरा नगर हवेली और दमन दीव=Dadra Nagar Haveli and Daman Diu|पुदुच्चेरी=Puducherry|लक्षद्वीप=Lakshadweep|लद्दाख=Ladakh'.split('|').map(x => x.split('='))), STATES = Object.keys(STATE);
const STEN = Object.fromEntries(STATES.map(h => [STATE[h].toLowerCase(), h])), stN = v => { const t = String(v || '').replace(/\s+/g, ' ').trim(); return STEN[t.toLowerCase()] || t; }, inB = s => !s.state || stN(s.state) === 'बिहार';
Object.assign(EN, STATE);
/** किशनगंज से सटे बंगाल के ज़िले: राज्य हाथ से न चुना हो तो अपने-आप पश्चिम बंगाल */
const WBD = /^(उत्तर दिनाजपुर|दक्षिण दिनाजपुर|दार्जिलिंग|मालदा|जलपाईगुड़ी|कूच ?बिहार|(uttar|north|dakshin|south) dinajpur|darjee?ling|malda|jalpaiguri|cooch ?behar)$/i, stAuto = d => WBD.test(String(d || '').trim()) ? 'पश्चिम बंगाल' : 'बिहार';
COL.find(c => c[0] === 'dist')[3] = s => distN(s.dist);

/* ---------- फ़ीस का मसौदा ---------- */
const NEW = '~new', admT = () => S.f._t || (S.f._t = { amt: '', auto: '', mode: 'UPI', date: T, ln: {}, off: {}, nw: [] });
/** जो छात्र अभी बन रहा है: by('~new') यही देता है */
const draft = () => { const f = S.f; return { key: NEW, name: f.name || '', gender: f.gender, batch: f.batch, target: f.target, hostel: f.hostel, status: 'सक्रिय', fee: { from: feeD(f), plans: admPlans(f), ...(f.af === 'old' ? { noAdm: 1 } : {}) } }; };
/** दाम किस दाख़िले का: पुराने छात्र पर पुराना दाम */
const admR = f => ({ from: f.date || T, ...(f.af === 'old' ? { noAdm: 1 } : {}) });
/** दाख़िले की कोई बात बदली (बैच, तारीख़): हाथ से लिखी पुरानी रक़म नए हिसाब पर न चिपके */
const admRe = () => { const t = S.f._t; if (t) Object.assign(t, { amt: '', auto: '', ty: 0, keep: '', off: S.f.af === 'later' ? { adm: 1 } : {}, mn: null, am: 0, ln: Object.fromEntries(Object.entries(t.ln).filter(([k]) => k.startsWith('x:'))) }); if (S.f.af === 'later' && S.f.batch && (tops() || {}).t === 'adm') afMon(); };

/* ---------- पन्ना ---------- */
/** तारे वाले खाने: पूरे फ़ॉर्म में वही जो जनरेटर के फ़ॉर्म में; छोटे फ़ॉर्म में केवल दाख़िले भर के */
const admFull = [admNeed[0], ['father', 'पिता का नाम', "Father's name"], ['dob', 'जन्मतिथि', 'Date of birth'], ['gender', 'लिंग', 'Gender'], ['cat', 'श्रेणी', 'Category'], ['qual', 'योग्यता', 'Qualification'], admNeed[1], ['pmobile', 'अभिभावक का मोबाइल', "Parent's mobile"], ['addr', 'पूरा पता', 'Address'], ['dist', 'ज़िला', 'District'], ['pin', 'पिन कोड', 'PIN code'], ['target', 'लक्ष्य-परीक्षा', 'Target exam'], admNeed[2], admNeed[3]];
const admReq = () => !S.f.key && pref.admS ? admNeed : admFull, admStar = k => k === 'hostel' ? !pref.admS || S.f.key : admReq().some(x => x[0] === k);
const admLb = (k, l, c, w) => `<div class="f ${S.bad && admReq().some(x => x[0] === k) && !String(S.f[k] || '').trim() ? 'er' : ''}"${w ? ' style="grid-column:1/-1"' : ''}><span>${l}${admStar(k) ? ' <b class="r">*</b>' : ''}</span>${c}</div>`;
const admDd = (k, l, t, w) => admLb(k, l, dd(t || (S.f[k] ? esc(X(S.f[k])) : L('चुनें', 'Choose')), '', 'admDd', k, t || S.f[k] ? '' : 'none', `aria-label="${esc(l)}"`), w);
const admIn = (k, l, x, w) => admLb(k, l, `<input class="fi" id="f_${k}" data-i="${k}" aria-label="${esc(l)}" value="${esc(S.f[k] || '')}" ${x || ''}>`, w);
const TEL = 'inputmode="numeric" maxlength="14"', admNo = (n, t, r) => h24(`<i class="no1">${n}</i>${t}`, r);
/** पहले से लिखे नाम सुझाव में, ताकि एक ही जगह दो तरह न लिखी जाए */
const admSg = k => `<datalist id="dl_${k}">${[...new Set(optsOf(k, S.f.state).map(x => x[0]))].sort().map(v => `<option value="${esc(v)}">`).join('')}</datalist>`;
const btAmt = b => rs(b.amt != null ? b.amt : RT(b.pl, admR(S.f)));
const OPT = { gender: ['पुरुष', 'महिला', 'अन्य'], cat: ['Gen', 'OBC', 'EBC', 'SC', 'ST'], qual: ['10वीं', '12वीं', 'स्नातक'], hostel: ['हाँ', 'ना'] };

const ADS = f => { const nx = feeNx(f); return { now: dt(feeD(f)) + L(' से', ' on'), next: dt(nx) + L(' से', ' on'), wait: L('आने पर शुरू', 'On arrival') }; };
function admFee(o) {
  const f = S.f, pl = admPlan(f), hg = pl === 'hg', cu = !hg && custom(f), one = f.target === 'बिहार होमगार्ड' && f.hostel !== 'हाँ', st = stOf(f), full = cu ? cu.amt : RT(pl, admR(f));
  if (!f.batch) return `<p class="pad mut">${L('पहले बैच चुनिए, फिर फ़ीस यहाँ अपने-आप आएगी।', 'Choose the batch first and the fee fills itself here.')}</p>`;
  const q = takeCalc(o), t = admT(), has = q.all.some(l => l.k === 'mon') && !q.auto, nx = !hg && FEE.nextDue(q.fee, [], T, S.R), can = !has && st !== 'wait' && FEE.ahead(q.fee, [], T, S.R, 3).length;
  return `${one ? `<div class="pad g2">${btn('admPl', FEE.suggest(f), PL[FEE.suggest(f)](RT(FEE.suggest(f), admR(f))) + L(' हर महीने', ' a month'), hg ? '' : 'on')}${btn('admPl', 'hg', L('एकमुश्त ', 'One-time ') + rs(S.R.hg), hg ? 'on' : '')}</div>` : ''}${hg ? '' : `<div class="pad g2">${dd(whenT(f.when), L('फ़ीस', 'Fee'), 'admWn')}${dd(ADS(f)[st], L('कब से', 'From'), 'admSt')}</div>`}
${hg ? '' : admPick(f.af || '')}${invoice(q, hg || has ? '' : ivMon(q, thin(L('महीने की फ़ीस ', 'Monthly fee ') + rs(full), st === 'wait' ? L('आने पर बैच पन्ने से शुरू कीजिए', 'Start it from the batch page on arrival') : nx ? L('पहली फ़ीस ', 'First due by ') + dt(nx.due) + L(' तक', '') : '', can ? btn('tkMon', '', L('अभी लें', 'Take now')) : '')))}
${payHow(q)}<p class="nt" id="left">${takeNote(q)}</p>`;
}
SH.adm = o => {
  o.k = S.f.key || NEW; const f = S.f, ed = f.key, neu = !ed && !f.old, sh = !ed && pref.admS, ph = f._ph || (ed && PH.has(ed) && PH.url(ed)), g = (...l) => `<div class="g2">${l.join('')}</div>`, same = !f.waOff, bt = S.bt.find(b => b.n === f.batch);
  if (neu && f.state === undefined) { f.state = stAuto(f.dist); f._st = 1; }
  const nl = need({ ...f, roll: 'x', key: ed || NEW }), photo = `<button ${act1('admPh')} class="phb" aria-label="${L('फ़ोटो लगाएँ', 'Add photo')}">${ph ? `<img src="${ph}" alt="">` : ic('cam', 26) + `<span>${L('फ़ोटो', 'Photo')}</span>`}</button>`;
  const bh = g(admDd('batch', L('बैच', 'Batch'), bt ? esc(X(bt.n)) : ''), admDd('hostel', L('हॉस्टल', 'Hostel'), f.hostel === 'हाँ' ? L('हाँ', 'Yes') : f.hostel ? L('नहीं', 'No') : L('अभी तय नहीं', 'Not decided')));
  const dts = admIn('date', L('एडमिशन की तारीख़', 'Admission date'), `type="date" data-r max="${T}"`), tg = admDd('target', L('लक्ष्य-परीक्षा', 'Target exam'));
  const own = f.tOwn ? admIn('target', L('परीक्षा का नाम लिखें', 'Write the exam name'), 'maxlength="40"', 1) : '';
  /* नीचे के खाने, उनका क्रम और नाम ठीक वही हैं जो स्टडी मटेरियल जनरेटर के एडमिशन फ़ॉर्म में (निदेशक, 27 दिसंबर 2026)।
     पते में गाँव, पंचायत, प्रखंड और राज्य निदेशक ने उसी शाम जुड़वाए; और नया खाना उनके कहे बिना न जोड़ें */
  const full = `${admNo(1, L('छात्र', 'Student'), ed ? rollT(by(ed)) : L('रोल अपने-आप', 'Roll is automatic'))}<div class="pad frm"><div class="admph">${photo}<div>${admIn('name', L('छात्र का नाम', 'Student name'))}${admIn('father', L('पिता का नाम', "Father's name"))}</div></div>${g(admIn('dob', L('जन्मतिथि', 'Date of birth'), 'type="date"'), admDd('gender', L('लिंग', 'Gender')))}${g(admDd('cat', L('श्रेणी', 'Category')), admDd('qual', L('योग्यता', 'Qualification')))}</div>
${admNo(2, L('संपर्क और पता', 'Contact and address'))}<div class="pad frm">${g(admIn('mobile', L('मोबाइल', 'Mobile'), TEL), admIn('pmobile', L('अभिभावक का मोबाइल', "Parent's mobile"), TEL))}<button class="tkr" aria-pressed="${same}" ${act1('admWa')}>${kbox(same)}${L('WhatsApp इसी मोबाइल नंबर पर है', 'WhatsApp is on this same number')}</button>${g(admLb('wa', L('WhatsApp नंबर', 'WhatsApp number'), `<input class="fi" id="f_wa" data-i="wa" ${TEL} ${same ? 'disabled' : ''} value="${esc(same ? f.mobile || '' : f.wa || '')}">`), admLb('gmail', L('ईमेल (Gmail)', 'Email (Gmail)'), `<input class="fi" id="f_gmail" data-i="gmail" type="email" autocapitalize="off" value="${esc(f.gmail || '')}">`))}${admLb('addr', L('पूरा पता (गाँव/मोहल्ला, डाकघर, थाना)', 'Full address (village, post office, police station)'), `<textarea class="fi" id="f_addr" data-i="addr" rows="2">${esc(f.addr || '')}</textarea>`)}${g(admIn('vil', L('गाँव', 'Village'), 'list="dl_vil" maxlength="40"'), admIn('panchayat', L('पंचायत', 'Panchayat'), 'list="dl_panchayat" maxlength="40"'))}${g(admIn('blk', L('प्रखंड (Block)', 'Block'), 'list="dl_blk" maxlength="40"'), admIn('dist', L('ज़िला', 'District'), 'list="dl_dist"'))}${g(admDd('state', L('राज्य', 'State')), admIn('pin', L('पिन कोड', 'PIN code'), 'inputmode="numeric" maxlength="6"'))}${PLF.map(admSg).join('')}</div>
${admNo(3, L('एडमिशन', 'Admission'))}<div class="pad frm">${tg}${own}${bh}${dts}</div>`;
  const short = `${admNo(1, L('छात्र', 'Student'), L('बाकी खाने बाद में छात्र के पन्ने पर', 'Fill the rest later on the student page'))}<div class="pad frm"><div class="admph">${photo}<div>${admIn('name', L('छात्र का नाम', 'Student name'))}${admIn('mobile', L('मोबाइल', 'Mobile'), TEL)}</div></div>${g(tg, dts)}${own}${bh}</div>`;
  const q = neu && f.batch && takeCalc(o);
  return page(`<h2 class="cen"><small>ALFA ACADEMY</small>${ed ? L('फ़ॉर्म बदलें', 'Edit form') : L('एडमिशन फ़ॉर्म', 'Admission form')}</h2>${ed ? '' : `<button class="hb" ${act1('admS', sh ? '' : '1')}>${sh ? L('पूरा फ़ॉर्म', 'Full form') : L('छोटा फ़ॉर्म', 'Short form')}</button>`}`, DR.strip(o) + (sh ? short : full) + (neu ? admNo(sh ? 2 : 4, L('फ़ीस', 'Fee'), bt && f.hostel !== 'हाँ' ? esc(X(bt.n)) + ' ' + btAmt(bt) : f.hostel === 'हाँ' ? L('हॉस्टल पैकेज ', 'Hostel package ') + rs(RT('hostel', admR(f))) : '') + admFee(o) : ''),
    neu ? `<div style="display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1.7fr);gap:6px">${btn('admLater', '', L('फ़ीस बाद में', 'Fee later'))}${btn('admPay', '', `<span id="tk">${q ? takeT(q) : L('दाख़िला और रसीद', 'Admit and receipt')}</span>`, 'go')}</div>` : btn('admOk', '', L('सहेजें', 'Save') + (nl ? `<small style="font-weight:500;margin-left:6px">${nl}</small>` : ''), 'pri', 'style="width:100%"'),
    ed ? '' : `<div class="tb"><button class="on">${L('नया फ़ॉर्म', 'New form')}</button><button ${act1('admLs')}>${L('छात्र ', 'Students ')}${act().length}</button></div>`);
};
document.querySelector('#ph').addEventListener('input', e => { if (e.target.id === 'f_mobile' && !S.f.waOff && $('#f_wa')) $('#f_wa').value = e.target.value; });
document.querySelector('#ph').addEventListener('input', e => { if (e.target.id === 'f_vil') S.f._vg = 0; if (e.target.id === 'f_blk') S.f._bg = 0; });
document.querySelector('#ph').addEventListener('change', e => {
  const i = e.target.id, f = S.f, o = tops(); if (!o || (o.t !== 'adm' && o.t !== 'lodF')) return;
  if (i === 'f_dist') { e.target.value = f.dist = distN(e.target.value); const s = stAuto(f.dist); if (f._st && s !== f.state) { f.state = s; setTimeout(() => { if (tops() === o) draw(); }, 250); } }
  /* पता लिखते ही गाँव और प्रखंड अपने-आप, ताकि दोबारा न लिखना पड़े; हाथ से लिखा हुआ कभी नहीं बदलता */
  if (i === 'f_addr') { const p = PLACE.of(f.addr), put = (k, g, v) => { if (v && (!f[k] || f[g])) { f[k] = v; f[g] = 1; const x = $('#f_' + k); if (x) x.value = v; } }; put('vil', '_vg', p.vil); if (inB(f)) put('blk', '_bg', p.blk); }
});
Object.assign(A, {
  adm: () => { S.bad = 0; S.f = { date: T, hostel: 'ना', ...(S.oldS ? { af: 'old' } : {}) }; open('adm'); },
  admPh: () => CAM.open(src => { S.f._ph = src; draw(); }), admPl: v => { S.f.plan = v; admRe(); draw(); },
  admLs: () => { S.stack = []; S.tab = 'stu'; draw(2); },
  admS: v => { pref.admS = v ? 1 : 0; draw(); },
  admWa: () => { S.f.waOff = S.f.waOff ? 0 : 1; if (S.f.waOff && ALFASync.tel(S.f.wa) === ALFASync.tel(S.f.mobile)) S.f.wa = ''; draw(); },
  admBt: v => { const h = v === 'हॉस्टल'; S.f.batch = h ? 'दोनों' : v; S.f.hostel = h ? 'हाँ' : S.f.hostel === 'हाँ' ? 'ना' : S.f.hostel; { const b = S.bt.find(x => x.n === S.f.batch); S.f.when = !h && b && b.after ? 'after' : ''; } admRe(); draw(); },
  admSt: () => { const t = ADS(S.f); menu(['now', 'next', 'wait'].map(k => [k, k === 'wait' ? L('अभी आया नहीं, आने पर', 'Not arrived, start later') : t[k], '', stOf(S.f) === k ? 'on' : '']), v => { S.f.st = v; admRe(); }, { w: 80 }); }, admWn: () => whenM(S.f.when, v => { S.f.when = v ? 'after' : ''; admRe(); }),
  admDd: k => {
    const f = S.f, on = v => f[k] === v ? 'on' : ''; if (f.key && (k === 'batch' || k === 'hostel')) return say(L('बैच या हॉस्टल छात्र के पन्ने पर "बैच" छूकर बदलिए, ताकि फ़ीस भी साथ बदले', 'Change this from "Batch" on the student page, so the fee changes too'));
    if (k === 'batch') return menu(S.bt.filter(b => b.on).map(b => [b.n, esc(X(b.n)), btAmt(b), on(b.n)]), v => A.admBt(v), { w: 60 });
    if (k === 'hostel') return menu([['ना', L('नहीं', 'No'), '', on('ना')], ['', L('अभी तय नहीं', 'Not decided yet'), L('बाद में बताएँगे', 'Later'), f.hostel ? '' : 'on'], ['हाँ', L('हाँ', 'Yes'), f.gender === 'महिला' ? L('केवल लड़कों के लिए', 'Boys only') : rs(RT('hostel', admR(f))) + L(', पढ़ाई और फ़िज़िकल साथ', ', classes included'), f.gender === 'महिला' ? 'off' : on('हाँ')]], v => { if (v === 'हाँ') return A.admBt('हॉस्टल'); f.hostel = v; admRe(); }, { w: 80 });
    if (k === 'target') return menu(exams().map(x => [x, esc(X(x)), '', !f.tOwn && x === f.target ? 'on' : '']).concat([['*', L('और कोई, ख़ुद लिखें', 'Another, write it')]]), v => { f.tOwn = v === '*' ? 1 : 0; f.target = v === '*' ? '' : v; admRe(); });
    if (k === 'state') return menu(STATES.map(v => [v, X(v), '', on(v)]), v => { f.state = v; f._st = 0; });
    menu([...new Set((k === 'qual' ? LT.get(k) : OPT[k]).concat(f[k] || []))].map(v => [v, esc(X(v)), '', on(v)]), v => { f[k] = v; if (k === 'gender' && v === 'महिला' && f.hostel === 'हाँ') { f.hostel = 'ना'; admRe(); say(L('हॉस्टल केवल लड़कों के लिए है, इसलिए हटा दिया', 'The hostel is for boys only, so it was removed')); } });
  },
  admPay: () => { const o = tops(), f = S.f, l = admMiss(); if (l) return l; const q = takeCalc(o), e = takeBad(q); if (!q.amt && !q.disc) return A.admLater(); if (e) return say(e); f._pay = 1; return A.admOk(); },
  admLater: () => { S.f._pay = 0; return A.admOk(); },
  editS: k => { S.bad = 0; const s = by(k); S.f = { ...s, dist: distN(s.dist), state: stN(s.state), vil: s.vil, blk: s.blk, _vg: s.vg, waOff: s.wa && s.wa !== s.mobile ? 1 : 0 }; open('adm'); },
  admOk: dup => {
    const f = S.f; if (admMiss()) return; const bad = telBad(f); if (bad) return say(bad); f.dist = distN(f.dist); if (!f.waOff) f.wa = f.mobile;
    if (f.key) { const s = by(f.key); Y.fill(s, f, true); Object.assign(s, { vil: f.vil || '', blk: f.blk || '', vg: f._vg ? 1 : 0 }); if (f._ph) PH.add(s.key, f._ph); close(); return say(L('बदलाव सहेजा, तीनों ऐप में दिखेगा', 'Saved, visible in all three apps')); }
    const t = f._t, ud = f._pay === 1 && t.mode !== 'नकद' && utrDup(t.utr); if (ud && f._ud !== t.utr) { f._ud = t.utr; return say(L('यह UTR पहले से ' + ud.no + ' (' + nm(ud.key) + ') में है। एक ही भुगतान दो छात्रों का हो, तभी दोबारा दबाइए', 'This UTR is already in ' + ud.no + ' (' + nm(ud.key) + '). Press again only if one payment covers two students')); }
    const m = ALFASync.match(f, D.S), d = m.same ? [m.same] : m.ask; if (dup !== 'ok' && d) return open('dup', { l: d.map(x => x.key) });
    const v = {}; for (const c of ALFASync.COLS) if (f[c]) v[c] = f[c]; delete v.photo; if (f._st && pref.admS && !f.old) delete v.state; if (!v.wa) v.wa = v.mobile; const s = Y.add(v); if (dup === 'ok') { s._sib = 1; s._not = (d || []).map(x => x.key); }
    dress(s); Object.assign(s, { vil: f.vil || s.vil, blk: f.blk || s.blk, vg: !f.vil || f._vg ? s.vg : 0 }); if (f._ph) PH.add(s.key, f._ph);
    if (f.old) { s.fee.noAdm = 1; s.chk = 1; S.stack = S.stack.filter(x => x.t === 'dueIn'); if (tops()) dueMake(tops()); draw(1); say(L('छात्र जुड़ गया। अब बकाया चढ़ाइए', 'Student added. Now add the dues')); syncNow(); return; }
    Object.assign(s, { chk: 0, fee: { from: feeD(f), plans: admPlans(f), ...(f.af === 'old' ? { noAdm: 2 } : {}) } }); LD.join(f.mobile, f.pmobile, f.wa, ...(f.lead && ldBy(f.lead) ? [ldBy(f.lead).num] : []));
    S.stack = []; if (f._pay === 0 && f.af === 'old') { A.adm(); say(L(s.name + ' जुड़ गया। अगला छात्र लिखिए', s.name + ' added. Enter the next student')); return syncNow(); }
    if (f._pay === 0) A.welcome(s.key); else { newTake(s.key); if (f._pay) S.f = { ...t, uw: undefined }; open('take', { k: s.key, neu: 1, uw: f._pay ? t.utr : '' }); if (f._pay) A.takeOk(); }
    say(f._pay ? L('दाख़िला हुआ, रसीद कट गई। रोल नंबर अभी आ रहा है', 'Admitted and receipt made. The roll number is on its way') : L('दाख़िला हो गया। रोल नंबर अभी आ रहा है', 'Admitted. The roll number is on its way')); syncNow();
  },
});
/** ज़रूरी खाने ख़ाली हों तो लाल करके बताता है */
const admMiss = () => { const l = (S.f.key || S.f.old ? admNeed : admReq()).filter(x => !String(S.f[x[0]] || '').trim()); if (!l.length) return ''; S.bad = 1; draw(); say(L('बाकी: ', 'Missing: ') + l.slice(0, 4).map(x => L(x[1], x[2])).join(', ') + (l.length > 4 ? L(' और ' + (l.length - 4), ' and ' + (l.length - 4) + ' more') : '') + (l.some(x => !admNeed.includes(x)) ? L('। जल्दी हो तो "छोटा फ़ॉर्म" लीजिए', '. In a hurry, use the short form') : '')); return 1; };
