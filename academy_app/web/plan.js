/* बैच, "फ़ीस कब" और हर मद की छूट। क्रम हमेशा यही: पहले बैच, फिर दाख़िला फ़ीस (एक बार), फिर महीने की फ़ीस, अंत में सामान।
 * page.js के बाद और adm.js से पहले लोड होता है। "फ़ीस कब": plan.after = 1 यानी महीना पूरा होने पर, नहीं तो महीने से पहले */
'use strict';
Object.assign(EN, { 'अभी आया नहीं': 'Not arrived yet', 'अगले महीने से': 'From next month' });
/* "January fee", "Physical fee" जैसे नाम भी महीने की फ़ीस ही हैं */
const MONF = /^(jan(uary)?|feb(ruary)?|mar(ch)?|apr(il)?|may|june?|july?|aug(ust)?|sept?(ember)?|oct(ober)?|nov(ember)?|dec(ember)?|जनवरी|फ़?फ?रवरी|मार्च|अप्रैल|मई|जून|जुलाई|अगस्त|सितंबर|अक्टूबर|नवंबर|दिसंबर|physical|written|combo|hostel|batch|coaching|फ़िज़िकल|फिजिकल|लिखित|कॉम्बो|हॉस्टल|बैच|कोचिंग)( +20\d\d)?( +की)? +(fees?|फ़ीस|फीस)$/i;
const isAdmN = n => /admission|दाख़?िला|एडमिशन/i.test(n || ''), isMonN = n => (/month|महीने की|मासिक/i.test(n || '') || MONF.test(String(n || '').trim())), isWait = p => !!(p.wait || (p.pk && p.name === 'अभी आया नहीं'));
/** ऐसी अपनी श्रेणी जो ऐप की अपनी फ़ीस को दोहरा दे */
const dblCat = c => isAdmN(c.n) || (c.every === 'month' && isMonN(c.n));
const by5 = () => S.R.last, WHN = () => [['', L('महीने से पहले', 'Before the month'), L(`हर महीने की ${by5()} तक`, `by the ${by5()}th of each month`)], ['1', L('महीना पूरा होने पर', 'After the month'), L(`अगले महीने की ${by5()} तक`, `by the ${by5()}th of the next month`)]];
const whenT = a => WHN()[a ? 1 : 0][1], whenM = (a, go) => menu(WHN().map(([v, t, u]) => [v, t, u, !!v === !!a ? 'on' : '']), go, { w: 92 });
const planAmt = p => p.amt != null ? p.amt : S.R[p.type];
/** इस महीने की फ़ीस पर अभी कुछ जमा नहीं तो बदलाव इसी महीने से, नहीं तो अगले महीने से */
const planFrom = s => { const c = led(s), k = c.ch.find(x => x.k === CUR); return (k && k.got) || c.hold[CUR] ? FEE.addM(CUR, 1) + '-01' : [CUR + '-01', s.fee.from, planNow(s).from].sort().pop(); };
/** केवल "फ़ीस कब" बदलना */
function setWhen(s, a) {
  const cur = planNow(s), from = planFrom(s), on = p => { const q = { ...p }; if (a) q.after = 1; else delete q.after; return q; };
  s.fee.plans = s.fee.plans.filter(p => p.from < from || p.from > from).concat(cur.type === 'hg' ? [] : [{ ...on(FEE.planAt(s.fee, from)), from }]).sort((x, y) => x.from < y.from ? -1 : 1).map(p => p.from >= from && p.type !== 'hg' ? on(p) : p); if (cur.type === 'hg' && !s.fee.plans.length) s.fee.plans = [cur];
  jot(s, L('फ़ीस कब: ', 'fee when: ') + whenT(a) + ', ' + dt(from) + L(' से', ' on')); return from;
}
/** "अभी" किस बैच की फ़ीस लग रही है */
const planKey = s => { const p = planNow(s), n = isWait(p) && planNext(s); const q = n || p; return q.type === 'hostel' ? 'hostel' : q.type === 'hg' && !q.pk ? 'hg' : q.pk && !isWait(q) ? '' : s.batch; };
const btOpt = s => S.bt.filter(b => b.on).map(b => [b.n, X(b.n), b.amt != null ? b.amt : S.R[b.pl]]).concat(s.gender === 'महिला' ? [] : [['hostel', L('हॉस्टल पैकेज', 'Hostel package'), S.R.hostel]], s.target === 'बिहार होमगार्ड' ? [['hg', L('होमगार्ड एकमुश्त', 'Home Guard one-time'), S.R.hg]] : []);
const NWT = s => { const f = S.f, w = isWait(planNow(s)) || s.fee.ask, ym = (f.bd || T).slice(0, 7); return { now: w ? dt(s.fee.ask ? s.fee.from : f.bd) + L(' से', ' on') : L('इसी महीने से', 'This month'), next: dt(FEE.addM(s.fee.ask ? s.fee.from.slice(0, 7) : ym, 1) + '-01') + L(' से', ' on'), wait: L('अभी आया नहीं, आने पर', 'Not arrived, start later') }; };
SH.planCh = o => {
  const s = by(o.k), f = S.f, cur = planNow(s), opt = btOpt(s), off = planOff(s), was = off ? '' : planKey(s), w = opt.find(x => x[0] === f.nb), ch = w && (f.nb !== was || isWait(cur) !== (f.nw === 'wait') || (s.fee.ask && 1)), wh = !!f.aft !== !!(planNext(s) || cur).after, hg = f.nb === 'hg';
  const b = led(s), ad = b.ch.find(x => secOf(x) === 'a'), own = (s.fee.extra || []).filter(x => !isAdmN(x.name) && !x.bt && !x.h && (x.every === 'month' ? !(x.end && x.end <= T) : 1)).concat(extraB(s)), wd = f.nw === 'wait' && ch;
  return wrap(L('बैच और फ़ीस', 'Batch and fee'), `<div class="row">${av(s)}<span class="tx"><span class="nm">${esc(s.name)}</span><span class="sub">${L('अभी ', 'Now ')}${esc(X(s.batch)) || L('बैच तय नहीं', 'no batch')}, ${planT(cur)}</span></span></div>${s.fee.ask ? `<p class="nt">${L('यह छात्र दूसरे ऐप से जुड़ा है। बैच, फ़ीस कब से और कब लेनी है, एक बार पक्का कर दीजिए।', 'This student came from another app. Confirm the batch, the start and when the fee is taken.')}</p>` : off ? `<p class="nt">${L('बैच किसी दूसरे ऐप या फ़ॉर्म से बदला है। फ़ीस अभी पुराने बैच की लग रही है, नई पक्की कीजिए।', 'The batch was changed in another app or in the form. The old fee still applies, please confirm the new one.')}</p>` : ''}
${h24(L('बैच', 'Batch'))}<div class="pad" style="display:grid;gap:6px">${dd(w ? esc(w[1]) : L('चुनें', 'Choose'), L('बैच', 'Batch'), 'nbM', '', w ? '' : 'none')}</div>
${h24(L('दाख़िला फ़ीस', 'Admission fee'), L('एक ही बार', 'Only once'))}${ad && ad.left ? thin(rs(ad.amt), ad.got ? rs(ad.got) + L(' जमा', ' paid') : '', `<b class="r">${rs(ad.left)}${L(' बाकी', ' due')}</b>`) : admLine(s, b, 'plAdm')}
${h24(L('महीने की फ़ीस', 'Monthly fee'), w ? hg ? L('एकमुश्त ', 'One-time ') + rs(w[2]) : rs(w[2]) + L(' महीना', ' a month') : '')}<div class="pad" style="display:grid;gap:6px">${w && !hg ? dd(whenT(f.aft), L('फ़ीस कब', 'Fee taken'), 'aftM') : ''}${w && (ch || f.nb !== was || isWait(cur)) && !hg ? dd(NWT(s)[f.nw], L('कब से', 'From'), 'nwM') : w && !isWait(cur) && cur.type !== 'hg' ? dd(L('लग रही है', 'Running'), L('कब से', 'From'), 'nwM') : ''}${ch && !s.fee.ask && f.nw !== 'wait' ? `<label class="dd nod" style="padding-right:2px"><small>${isWait(cur) ? L('किस दिन आया', 'Arrived on') : L('किस तारीख़ से बदला', 'Changed from')}</small><input type="date" class="fi" style="height:24px;border:0;flex:1" data-i="bd" data-r value="${f.bd}"></label>` : ''}</div>${wd || ch ? `<p class="nt">${wd ? L('आने तक महीने की फ़ीस नहीं लगेगी। आने पर यहीं से बैच चुनते ही शुरू होगी।', 'No monthly fee until they arrive. Choose the batch here when they do.') : L('पुराने महीनों का हिसाब और रसीदें वैसी ही रहेंगी।', 'Earlier months and receipts stay as they are.')}</p>` : ''}
${h24(L('अपनी फ़ीस या सामान', 'Your own fee or goods'))}${own.map(x => exRow(s, x)).join('')}<button class="ivadd" ${act1('ownH')}>+ ${L('अपनी फ़ीस या सामान जोड़ें', 'Add your own fee or goods')}</button>
<div class="pad">${dd(L('चुनें', 'Choose'), L('फ़ीस माफ़ करें', 'Waive fees'), 'wvM', s.key, 'none')}</div>`, btn('planOk', s.key, L('बैच और महीने की फ़ीस पक्की करें', 'Confirm batch and monthly fee'), 'pri big', `style="width:100%" ${w && (ch || wh) ? '' : 'disabled'}`));
};
/** अपनी मद की एक पंक्ति: एक बार वाली, या हर महीने वाली ("बंद करें" के साथ) */
const exRow = (s, x) => thin(`${esc(X(x.name))} ${rs(x.amt)}`, x.every === 'month' ? L('हर महीने, ', 'Every month, ') + dt(x.from) + L(' से', ' on') + (x.end ? ', ' + dt(x.end) + L(' तक', ' last') : '') : L('एक बार, ', 'Once, ') + dt(x.from), x.every === 'month' ? btn('btEnd', s.key + '~' + (x.id || esc(x.name)), L('बंद करें', 'Stop'), 'bad') : '');
Object.assign(A, {
  planCh: k => { const s = by(k), nb = planOff(s), c = planNow(s), n = planNext(s), w = isWait(c); S.f = { nb: nb === '~' ? '' : nb || planKey(s), bd: T, aft: (n || c).after ? 1 : 0, nw: s.fee.ask ? w ? n ? 'next' : 'wait' : 'now' : w ? n ? 'next' : 'wait' : nb === 'hostel' ? 'now' : 'next' }; open('planCh', { k }); },
  nb: v => { const b = S.bt.find(x => x.n === v), s = by(tops().k); S.f.nb = v; if (b) S.f.aft = b.after ? 1 : 0; if (!s.fee.ask) S.f.nw = v === 'hostel' || v === 'hg' || isWait(planNow(s)) ? 'now' : 'next'; draw(); }, nw: v => { S.f.nw = v; draw(); },
  nbM: () => { const s = by(tops().k); menu(btOpt(s).map(([k, n, a]) => [k, esc(n), rs(a), k === S.f.nb ? 'on' : '']), v => A.nb(v), { w: 90 }); },
  nwM: () => { const s = by(tops().k), t = NWT(s); menu(['now', 'next', 'wait'].map(k => [k, t[k], '', k === S.f.nw ? 'on' : '']), v => { S.f.nw = v; }, { w: 90 }); }, aftM: () => whenM(S.f.aft, v => { S.f.aft = v ? 1 : 0; }),
  planOk: k => {
    const f = S.f, s = by(k), b = S.bt.find(x => x.n === f.nb), was = planOff(s) ? '' : planKey(s), cur = planNow(s), old = plan(s) === 'hostel' ? 'हॉस्टल' : s.batch, ym = f.bd.slice(0, 7), done = m => { close(); say(m); }, bset = () => { if (b) s.batch = b.n; if (f.nb === 'hostel') { s.hostel = 'हाँ'; if (s.batch !== 'दोनों') s.batch = 'दोनों'; } else if (s.hostel === 'हाँ') { s.hostel = 'ना'; s.bed = ''; } }, nn = b ? b.n : f.nb === 'hostel' ? 'हॉस्टल' : L('होमगार्ड एकमुश्त', 'Home Guard one-time');
    if (s.fee.ask) { bset(); s.fee.plans = admPlans({ batch: s.batch, hostel: s.hostel, target: s.target, date: s.fee.from, st: f.nw, when: f.aft ? 'after' : '', plan: f.nb === 'hg' ? 'hg' : '' }); delete s.fee.ask; s.chk = 0; jot(s, L('बैच और फ़ीस पक्की: ', 'batch and fee confirmed: ') + X(nn)); return done(L('बैच और फ़ीस पक्की हुई', 'Batch and fee confirmed')); }
    if (f.nw === 'wait' && (f.nb !== was || !isWait(cur))) { if (f.nb !== was) bset(); const from = planFrom(s); s.fee.plans = s.fee.plans.filter(p => p.from < from).concat({ ...WAIT, from, name: 'अभी आया नहीं' }); jot(s, L('महीने की फ़ीस रोकी, अभी आया नहीं', 'monthly fee held, not arrived')); return done(L('महीने की फ़ीस आने पर शुरू होगी', 'The monthly fee starts when they arrive')); }
    if (f.nb === was && !isWait(cur)) { const fr = setWhen(s, f.aft); return done(L('फ़ीस अब ', 'Fee is now taken ') + whenT(f.aft) + ', ' + dt(fr) + L(' से', ' on')); }
    const w = isWait(cur), from = f.nw === 'next' ? FEE.addM(ym, 1) + '-01' : f.nb === 'hg' ? f.bd : w ? f.bd < s.fee.from ? s.fee.from : f.bd : ym + '-01' < s.fee.from ? s.fee.from : ym + '-01', p = { from, type: b ? b.pl : f.nb, ...(f.aft && f.nb !== 'hg' ? { after: 1 } : {}) }; if (b && b.amt != null) Object.assign(p, { amt: b.amt, name: b.n });
    const ex = f.nw === 'now' && !w ? openMonth(s, p, ym) : 0, fr = addPlan(s, p.type, from, p); bset(); (s.hist = s.hist || []).push({ d: f.bd, a: old, b: nn });
    done((w ? L('महीने की फ़ीस ', 'Monthly fee from ') : L('बैच बदला। नई फ़ीस ', 'Batch changed. New fee from ')) + dt(fr) + L(' से', '') + (ex ? L(', और इस महीने के ' + rs(ex) + ' जुड़े', ', and ' + rs(ex) + ' added for this month') : ''));
  },
});

/* ---------- फ़ीस का साझा हिस्सा: "फ़ीस लेना" और दाख़िला, दोनों पन्नों पर यही ---------- */
/** किस हिस्से का मद: पुराना बकाया, दाख़िला, महीने की फ़ीस, सामान */
const secOf = c => c.k === 'open' ? 'o' : c.k === 'adm' || (c.k === 'x' && (c.id === 'adm' || isAdmN(c.name))) ? 'a' : c.type || c.k === 'hg' || c.bt || c.h ? 'm' : 'x';
const thin = (t, u, b) => `<div class="fl1"><span class="tx"><span class="nm">${t}</span>${u ? `<span class="sub">${u}</span>` : ''}</span>${b || ''}</div>`;
/** दाख़िला फ़ीस कहाँ तक: ऊपर सूची में न हो तो एक पतली पंक्ति */
function admLine(s, b, a) {
  const c = b.ch.find(x => secOf(x) === 'a'), ok = t => thin(`<span class="gn">✓ ${t}</span>`, '');
  if (c && !c.left) return ok(L('दाख़िला फ़ीस जमा है, ', 'Admission fee paid, ') + rs(c.amt)); if (c) return '';
  if (planNow(s).type === 'hg' && !isWait(planNow(s))) return ok(L('दाख़िला फ़ीस पैकेज में शामिल', 'Admission fee is in the package'));
  return thin(L('दाख़िला फ़ीस', 'Admission fee'), L('पुराने छात्र, इसलिए नहीं लगी', 'Not charged, an existing student'), btn(a || 'tkAdm', '', L('लगाएँ', 'Charge') + ' ' + rs(S.R.adm)));
}
/** दाख़िला फ़ीस लग चुकी है (has), पैकेज में है (pk), या अभी लगी ही नहीं (none) */
const admSt = (s, b) => b.ch.some(c => secOf(c) === 'a') ? 'has' : planNow(s).type === 'hg' && !isWait(planNow(s)) ? 'pk' : 'none';
const dcAmt = (d, full) => d ? d.u === '%' ? Math.round(full * num(d.n) / 100) : num(d.n) : 0;
const plus1 = (s, x) => { (s.fee.extra = s.fee.extra || []).push({ id: uid('x'), from: T, every: 'once', ...x }); jot(s, L('फ़ीस में जोड़ा: ', 'added to fees: ') + X(x.name) + ' ' + rs(x.amt) + (x.every === 'month' ? L(' हर महीने', ' a month') : '')); };
/** अपनी फ़ीस या सामान: रसीद में ("+ मद जोड़ें") भी यही, "बैच और फ़ीस" में भी यही। एक बार, या हर महीने (कब से, कब तक) */
SH.ownH = o => { const m = o.ev === 'month'; return wrap(L('अपनी फ़ीस या सामान', 'Your own fee or goods'), `<div class="pad g2"><label class="f" style="grid-column:1/-1">${L('किस चीज़ की', 'What for')}<input class="fi" data-o="n" id="own" maxlength="40" placeholder="${L('जैसे ट्रैक सूट, लाइब्रेरी', 'e.g. track suit, library')}" value="${esc(o.n || '')}"></label><label class="f">${L('रक़म', 'Amount')}<input class="fi" data-o="a" id="owa" inputmode="numeric" maxlength="6" value="${esc(o.a || '')}"></label><label class="f">${L('छूट (हो तो)', 'Discount (if any)')}<input class="fi" data-o="d" id="owd" inputmode="numeric" maxlength="6" value="${esc(o.d || '')}"></label><div style="grid-column:1/-1">${dd(m ? L('हर महीने', 'Every month') : L('एक बार', 'Once'), L('कितनी बार', 'How often'), 'owEv')}</div>${m ? `<label class="f">${L('कब से', 'From')}<input class="fi" type="date" data-o="fr" value="${o.fr || T}"></label><div class="f">${L('कब तक', 'Until')}${dd(o.en ? o.en + L(' महीने', ' months') : L('बंद करने तक', 'Until stopped'), '', 'owEn')}</div>` : ''}</div>${m ? `<p class="nt">${L('हर महीने अपनी अलग पंक्ति में बाकी में जुड़ेगी। "बैच और फ़ीस" से कभी भी बंद कर सकते हैं।', 'Added to the dues each month on its own line. Stop it any time from "Batch and fee".')}</p>` : ''}`, btn('ownOk', '', L('जोड़ें', 'Add'), 'pri big')); };
document.querySelector('#ph').addEventListener('input', e => { const k = e.target.dataset.o; if (k && tops()) tops()[k] = e.target.value; });
Object.assign(A, {
  ownH: () => { const t = tops(); open('ownH', t.t === 'planCh' ? { k: t.k } : {}); }, owEv: () => { const o = tops(); menu([['', L('एक बार', 'Once'), '', o.ev ? '' : 'on'], ['month', L('हर महीने', 'Every month'), '', o.ev ? 'on' : '']], v => { o.ev = v; }); }, owEn: () => { const o = tops(); menu([['', L('बंद करने तक', 'Until stopped'), '', o.en ? '' : 'on']].concat([2, 3, 4, 6, 9, 12].map(n => [n, n + L(' महीने', ' months'), '', +o.en === n ? 'on' : ''])), v => { o.en = v; }); },
  ownOk: () => {
    const o = tops(), n = (o.n || '').replace(/\s+/g, ' ').trim(), a = num(o.a), d = num(o.d), m = o.ev === 'month', fr = m && /^\d{4}-\d\d-\d\d$/.test(o.fr || '') ? o.fr : T; if (!n || !a) return say(L('नाम और रक़म लिखिए', 'Enter name and amount')); if (d > a) return say(L('छूट रक़म से ज़्यादा नहीं हो सकती', 'The discount cannot be more than the amount'));
    const u = S.stack[S.stack.length - 2], q = o.k ? null : takeCalc(u), s = o.k ? by(o.k) : q.s; let x = { name: n, amt: a, ...(m ? { every: 'month', from: fr, ...(+o.en ? { end: FEE.onDay(FEE.addM(fr.slice(0, 7), +o.en - 1), 31) } : {}) } : {}) };
    if (isAdmN(n)) { if (admSt(s, o.k ? led(s) : q.b) !== 'none') return say(L('दाख़िला फ़ीस पहले से लगी है, एक छात्र से एक ही बार लगती है', 'The admission fee is already charged. It applies once per student')); x = { id: 'adm', name: 'दाख़िला फ़ीस', amt: a }; }
    else if (isMonN(n)) return say(L('महीने की फ़ीस बैच से अपने-आप लगती है। यहाँ जोड़ने से दो बार लगेगी', 'The monthly fee comes from the batch. Adding it here would charge it twice'));
    S.stack.pop(); if (!o.k) return nwAdd(x, d); if (d) x.amt = a - d; plus1(s, x); if (d) jot(s, X(x.name) + L(': छूट ', ': discount ') + rs(d)); draw(); say(X(x.name) + ' ' + rs(x.amt) + L(' जुड़ गया', ' added'));
  },
  plAdm: () => { plus1(by(tops().k), { id: 'adm', name: 'दाख़िला फ़ीस', amt: S.R.adm }); draw(); }, wvM: k => menu([['1', L('यह महीना', 'This month')], ['12', L('1 साल', '1 year')]], v => A.waive(k + '~' + v)),
  tkMon: () => { lnFix(); const f = TF(); delete f.off.mon; f.mn = 1; draw(); },
  tkBt: () => { const o = tops(), s = by(o.k); menu([['ch', s.fee.ask || !s.batch ? L('बैच और फ़ीस पक्की करें', 'Confirm batch and fee') : L('बैच या "फ़ीस कब" बदलें', 'Change batch or when')], ['bt', L('एक और बैच जोड़ें', 'Add another batch')], ['pk', L('पैकेज या लाइफ़टाइम', 'Package or lifetime')]], v => v === 'ch' ? A.planCh(o.k) : v === 'bt' ? A.addBt(o.k) : A.pack(o.k), { w: 80 }); },
  tkAdm: () => nwAdd({ id: 'adm', name: 'दाख़िला फ़ीस', amt: S.R.adm }),
});
