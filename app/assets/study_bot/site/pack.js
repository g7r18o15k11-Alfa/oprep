/* ALFA Study Bot · pack.js (Web Worker)
   Reads the app's own checked content packs (assets/content/<exam>/…): every subject of the student's exam,
   Hindi + English names, one-liners, questions (with paper + date for real PYQs) and explanations.
   The shell serves them at <base><exam>/<path>.json. Nothing here is generated: every line comes from the pack. */
'use strict';

var BASE = '__content/';
var EX = {};          // exam -> { man, subj:{id->S}, top:{id->T}, names:[], ol:{subject->Promise<rows>}, q:{'subject/part'->Promise<rows>}, idx:{lang->Index} }

/* ---------------- text ---------------- */
function norm(s) {
  return String(s == null ? '' : s).toLowerCase().normalize('NFC').replace(/\u093C/g, '').replace(/[\u0901]/g, '\u0902')
    .replace(/[^\u0900-\u097Fa-z0-9]+/g, ' ').trim();
}
var HI_SUF = ['ियों', 'ियाँ', 'ियां', 'ाओं', 'ओं', 'ों', 'ें', 'ाँ', 'ां'];
function stemHi(t) {
  if (t.length < 4) return t;
  for (var i = 0; i < HI_SUF.length; i++) { var s = HI_SUF[i]; if (t.length - s.length >= 2 && t.slice(-s.length) === s) return t.slice(0, -s.length); }
  return t;
}
function stemEn(t) {
  // crude on purpose (retrieval only): founded/founder -> found, mauryan/maurya -> maur, buddhism/buddha -> buddh
  var m, s = t;
  if (s.length > 4 && /ies$/.test(s)) s = s.slice(0, -3) + 'y';
  if ((m = /(ing|ism|ist|ed|er|es|s)$/.exec(s)) && s.length - m[1].length >= 4 && !/(ss|us|is)$/.test(s)) s = s.slice(0, -m[1].length);
  if ((m = /(ian|an)$/.exec(s)) && s.length - m[1].length >= 4) s = s.slice(0, -m[1].length);
  while (s.length > 4 && /[aiy]$/.test(s)) s = s.slice(0, -1);
  return s;
}
function stem(t) { return /[\u0900-\u097F]/.test(t) ? stemHi(t) : stemEn(t); }
var STOP = {};
('का की के को में से पर ने और या है हैं था थे थी हो हुआ हुई हुए होता होती होते गया गई गए किया कि यह वह इस उस ये वे एक भी तो ही तक लिए साथ द्वारा कौन क्या कब कहाँ कहां किस किसे किसने किसको कितने कितना कितनी कैसे क्यों बारे बताओ बताइए बताएं बताना दो दीजिए दे चाहिए मुझे मुझको हमें मेरा मेरे अपना कुछ सब सभी कोई वाला वाले वाली नाम निम्नलिखित निम्न निम्नांकित सा सी ' +
 'the a an of in on at to for from by with and or is are was were be been it this that these those what which who whom whose when where why how many much does do did has have had about tell me please give show i we you my our your can could would will shall following ' +
 'ka ki ke ko me mein se par ne aur ya hai hain tha the thi hua hui hue kya kaun kab kahan kis kisne kitne kaise kyon kyu batao bataiye do dijiye chahiye mujhe hume mera').split(' ').forEach(function (w) { STOP[w] = 1; });
function toks(s) { return norm(s).split(' ').filter(Boolean).map(stem); }
function ctoks(s) { return toks(s).filter(function (t) { return !STOP[t] && t.length > 1; }); }
function rawToks(s) { return norm(s).split(' ').filter(function (w) { var t = stem(w); return w && !STOP[t] && !STOP[w] && t.length > 1; }); }

/* loose matching of names typed another way:
   - same script: consonant skeleton ("बुद्ध" ~ "बौद्ध")
   - roman vs Devanagari: an a-less roman form ("maurya" ~ "मौर्य", "chandragupta" ~ "चंद्रगुप्त", "kal" ~ "काल" but not "खेल") */
var DEV = { 'क': 'k', 'ख': 'k', 'ग': 'g', 'घ': 'g', 'ङ': 'n', 'च': 'c', 'छ': 'c', 'ज': 'j', 'झ': 'j', 'ञ': 'n', 'ट': 't', 'ठ': 't', 'ड': 'd', 'ढ': 'd', 'ण': 'n',
  'त': 't', 'थ': 't', 'द': 'd', 'ध': 'd', 'न': 'n', 'प': 'p', 'फ': 'f', 'ब': 'b', 'भ': 'b', 'म': 'm', 'य': 'y', 'र': 'r', 'ल': 'l', 'व': 'v', 'श': 's', 'ष': 's', 'स': 's', 'ह': '', 'ं': 'n', 'ृ': 'r', 'ऋ': 'r' };
var DEVV = { 'ि': 'i', 'ी': 'i', 'ु': 'u', 'ू': 'u', 'े': 'e', 'ै': 'e', 'ो': 'o', 'ौ': 'o', 'इ': 'i', 'ई': 'i', 'उ': 'u', 'ऊ': 'u', 'ए': 'e', 'ऐ': 'e', 'ओ': 'o', 'औ': 'o' };
function skelDev(w) { var o = ''; for (var i = 0; i < w.length; i++) { var c = DEV[w[i]]; if (c) o += c; } return o.replace(/(.)\1+/g, '$1'); }
function romDev(w) { var o = ''; for (var i = 0; i < w.length; i++) { var ch = w[i], c = DEV[ch]; if (c != null) o += c; else if (DEVV[ch]) o += DEVV[ch]; } return o.replace(/m/g, 'n').replace(/(.)\1+/g, '$1'); }
function romLat(w) {
  return w.replace(/ph/g, 'f').replace(/ch+/g, 'c').replace(/sh/g, 's').replace(/[wv]/g, 'v').replace(/z/g, 'j').replace(/q/g, 'k').replace(/x/g, 'ks')
    .replace(/aa/g, 'a').replace(/ee/g, 'i').replace(/oo/g, 'u').replace(/ai/g, 'e').replace(/au/g, 'o').replace(/ou/g, 'o')
    .replace(/a/g, '').replace(/h/g, '').replace(/m/g, 'n').replace(/(.)\1+/g, '$1');
}
function rom(w) { return /[\u0900-\u097F]/.test(w) ? romDev(w) : romLat(w); }

/* ---------------- loading ---------------- */
function getJson(path) {
  return fetch(BASE + path).then(function (r) { if (!r.ok) throw new Error('http ' + r.status + ' ' + path); return r.json(); });
}
function open(base, exam) {
  if (base) BASE = base;
  if (EX[exam] && EX[exam].tree) return Promise.resolve(EX[exam].tree);
  return getJson(exam + '/manifest.json').then(function (man) {
    var E = EX[exam] = { man: man, subj: {}, chap: {}, top: {}, names: [], ol: {}, q: {}, idx: {} };
    var tree = { exam: exam, counts: man.counts || {}, free: man.free_chapters, recentFrom: man.pyq_recent_from || 0, subjects: [] };
    (man.subjects || []).forEach(function (s) {
      var S = { id: s.id, hi: s.hi, en: s.en || s.hi, q: s.q || 0, ol: s.ol || 0, bp: s.bp || 0, parts: s.parts || 1, chapters: [] };
      E.subj[s.id] = S; var rank = 0;
      E.names.push(nameRow('s', S, S, null, null));
      (s.chapters || []).forEach(function (c) {
        var C = { id: c.id, hi: c.hi, en: c.en || c.hi, q: c.q || 0, pyq: c.pyq || 0, topics: [] };
        E.chap[c.id] = { C: C, S: S };
        E.names.push(nameRow('c', C, S, C, null));
        (c.topics || []).forEach(function (t) {
          var T = { id: t.id, hi: t.hi, en: t.en || t.hi, ol: t.ol || 0, q: t.q || 0, pyq: t.pyq || 0, pyq5: t.pyq5 || 0, rec: t.rec || 0,
            notes: !!(t.notes || (t.nk && t.nk.length)), mt: t.mt || '', rank: rank++, parts: t.parts || [] };
          E.top[t.id] = { T: T, C: C, S: S };
          E.names.push(nameRow('t', T, S, C, T));
          C.topics.push(T);
        });
        S.chapters.push(C);
      });
      S.topics = rank;
      tree.subjects.push(S);
    });
    E.tree = tree;
    return tree;
  });
}
function nameRow(kind, x, S, C, T) {
  var rh = rawToks(String(x.hi).replace(/\([^)]*\)/g, ' ')), re = rawToks(String(x.en).replace(/\([^)]*\)/g, ' ')), hi = rh.map(stem), en = re.map(stem);
  return { kind: kind, s: S.id, c: C ? C.id : null, t: T ? T.id : null, hi: hi, en: en, sk: hi.map(skelDev), rm: rh.map(rom).concat(re.map(rom)) };
}
function olOf(exam, s) {
  var E = EX[exam];
  if (!E.ol[s]) E.ol[s] = getJson(exam + '/ol/' + s + '.json').catch(function () { return []; });
  return E.ol[s];
}
function qPart(exam, s, p) {
  var E = EX[exam], k = s + '/' + p;
  if (!E.q[k]) E.q[k] = getJson(exam + '/q/' + s + '/' + p + '.json').catch(function () { return []; });
  return E.q[k];
}
function allOl(exam) {
  var E = EX[exam];
  if (!E.allOl) E.allOl = Promise.all(E.tree.subjects.map(function (S) { return S.ol ? olOf(exam, S.id) : Promise.resolve([]); })).then(function (parts) {
    var all = []; parts.forEach(function (rows) { for (var i = 0; i < rows.length; i++) all.push(rows[i]); }); return all;
  });
  return E.allOl;
}

/* ---------------- language views (never mix: a row is shown in English only when its English is complete) ---------------- */
var NEUTRAL = /^[\s0-9A-Za-z.,:;%()+\-–—/×÷=<>°₹$'"&*\[\]{}^|!?_~√π∞≤≥≠²³½¼¾]*$/;
function hasDev(s) { return /[\u0900-\u097F]/.test(String(s)); }
function olView(r, lang) {
  if (lang === 'en') { if (!r.xe || hasDev(r.xe)) return null; return { id: r.id, text: r.xe, tier: r.tier || 0, sup: (r.fe || []).filter(function (x) { return x && !hasDev(x); }) }; }
  return { id: r.id, text: r.x, tier: r.tier || 0, sup: r.f || [] };
}
var LBL = [['सहायक उत्पाद अवर निरीक्षक', 'Assistant Excise SI'], ['बिहार अवर निरीक्षक उत्पाद', 'Bihar Excise SI'], ['उत्पाद दारोगा (उत्पाद अवर निरीक्षक)', 'Excise SI'],
  ['प्रवर्त्तन दारोगा (प्रवर्त्तन अवर निरीक्षक)', 'Enforcement SI'], ['बिहार दारोगा (पुलिस अवर निरीक्षक)', 'Bihar Police SI'], ['बिहार दारोगा (प्रवर्तन अवर निरीक्षक)', 'Bihar Enforcement SI'],
  ['बिहार पुलिस (प्रवर्त्तन अवर निरीक्षक)', 'Bihar Enforcement SI'], ['बिहार दारोगा (वन पदाधिकारी)', 'Bihar Forest Officer'], ['बिहार दारोगा (मद्य निषेध उत्पाद)', 'Bihar Excise SI'],
  ['प्रवर्तन अवर निरीक्षक', 'Enforcement SI'], ['मद्य निषेध सिपाही', 'Excise Constable'], ['अग्निशमन सिपाही', 'Fire Service Constable'], ['होमगार्ड सिपाही', 'Home Guard Constable'],
  ['मद्य निषेध', 'Excise'], ['(प्रथम पाली)', '(Shift 1)'], ['(द्वितीय पाली)', '(Shift 2)'], ['(प्रा.) परीक्षा', 'Prelims'], ['प्रारंभिक परीक्षा', 'Prelims'], ['मुख्य परीक्षा', 'Mains'],
  ['स्नातक-पूर्व (UG)', 'Undergraduate'], ['स्नातक', 'Graduate'], ['कांस्टेबल', 'Constable'], ['सिपाही', 'Constable'], ['दरोगा', 'SI'], ['दारोगा', 'SI'], ['परीक्षा', 'Exam'], ['प्रश्न', 'question'], ['पाली', 'Shift']];
function labelEn(l) { var o = String(l); LBL.forEach(function (p) { o = o.split(p[0]).join(p[1]); }); return hasDev(o) ? null : o; }
var APPT_L = ['नियुक्त|appoint', 'nominat|मनोनीत|नामित', 'त्यागपत्र|इस्तीफ|resign', 'शपथ|oath', 'महाभियोग|impeach', 'वेतन|salary|salaries', 'निर्वाच|चुनाव|elect'].map(function (x) { return new RegExp('(' + x + ')', 'i'); });
// a line about what an office-holder DOES (appoints, resigns to, is elected by) does not answer "who is …" unless that act was asked
function actOk(text, line) { for (var i = 0; i < APPT_L.length; i++) if (APPT_L[i].test(line) && !APPT_L[i].test(text)) return false; return true; }
var STALE = /(वर्तमान|मौजूदा|\bcurrent(ly)?\b|\bpresent(ly)?\b|\bat present\b|\bincumbent\b)/i;
function qView(exam, r, lang) {
  if (r.img || !r.o || r.o.length < 2 || typeof r.a !== 'number' || r.a < 0 || r.a >= r.o.length) return null;
  var out = { key: 'P:' + exam + ':' + r.s + ':' + r.id, id: r.id, ans: r.a, pyq: r.or === 'pyq', year: r.y || 0, t: r.t || '', s: r.s };
  if (lang === 'en') {
    if (!r.qe || hasDev(r.qe)) return null;
    var oe = r.oe;
    if (!oe || oe.length !== r.o.length) { if (r.o.every(function (x) { return NEUTRAL.test(String(x)); })) oe = r.o; else return null; }
    if (oe.some(hasDev)) return null;
    out.q = r.qe; out.opts = oe; out.fact = r.xe && !hasDev(r.xe) ? r.xe : '';
    out.label = r.pl ? (labelEn(r.pl) || (r.y ? 'Previous-year paper ' + r.y : 'Previous-year paper')) : '';
  } else {
    if (!r.q) return null;
    out.q = r.q; out.opts = r.o; out.fact = r.x || ''; out.label = r.pl || '';
  }
  // "who is the present Governor" asked in an old paper: the key is the holder on the exam day, and the student is told so
  if (STALE.test(out.q) && out.label) { out.stale = true; out.label += lang === 'en' ? ' · ⚠ answer as on the exam date' : ' · ⚠ उत्तर परीक्षा की तारीख़ के अनुसार'; }
  return out;
}

/* ---------------- references ---------------- */
// ref = { s, c?, t? }  (topic, whole part/chapter, or whole subject)
function refRows(rows, ref) {
  if (ref.t) return rows.filter(function (r) { return r.t === ref.t; });
  if (ref.c) return rows.filter(function (r) { return r.c === ref.c; });
  return rows;
}
function refParts(exam, ref) {
  var E = EX[exam], S = E.subj[ref.s], all = [];
  for (var i = 0; i < (S ? S.parts : 0); i++) all.push(i);
  if (ref.t && E.top[ref.t] && E.top[ref.t].T.parts.length) return E.top[ref.t].T.parts;
  return all;
}
function refQ(exam, ref) {
  return Promise.all(refParts(exam, ref).map(function (p) { return qPart(exam, ref.s, p); })).then(function (parts) {
    var all = []; parts.forEach(function (rows) { refRows(rows, ref).forEach(function (r) { all.push(r); }); }); return all;
  });
}
function termHit(text, terms) { if (!terms || !terms.length) return true; var tk = {}; toks(text).forEach(function (t) { tk[t] = 1; }); return terms.every(function (t) { return tk[t]; }); }

/* ---------------- one-liners ---------------- */
function olList(exam, ref, opt) {
  opt = opt || {}; var lang = opt.lang === 'en' ? 'en' : 'hi', terms = opt.term ? ctoks(opt.term) : null;
  return open(null, exam).then(function () { return olOf(exam, ref.s); }).then(function (rows) {
    var mine = refRows(rows, ref);
    if (terms && terms.length) { var f = mine.filter(function (r) { return termHit(r.x + ' ' + (r.xe || ''), terms); }); if (f.length) mine = f; else terms = null; }
    var views = [], missing = 0;
    mine.forEach(function (r) { var v = olView(r, lang); if (v) views.push(v); else missing++; });
    views.sort(function (a, b) { return b.tier - a.tier; });
    var off = opt.off || 0, n = opt.n || 8;
    return { total: views.length, all: mine.length, missing: missing, list: views.slice(off, off + n), term: !!terms };
  });
}

/* ---------------- questions ---------------- */
function shuffle(a) { for (var i = a.length - 1; i > 0; i--) { var j = Math.floor(Math.random() * (i + 1)), t = a[i]; a[i] = a[j]; a[j] = t; } return a; }
function qList(exam, ref, opt) {
  opt = opt || {}; var lang = opt.lang === 'en' ? 'en' : 'hi', terms = opt.term ? ctoks(opt.term) : null, ex = {};
  (opt.exclude || []).forEach(function (k) { ex[k] = 1; });
  return open(null, exam).then(function () { return refQ(exam, ref); }).then(function (rows) {
    if (opt.pyq) rows = rows.filter(function (r) { return r.or === 'pyq'; });
    if (terms && terms.length) { var f = rows.filter(function (r) { return termHit(r.q + ' ' + (r.qe || '') + ' ' + (r.x || ''), terms); }); if (f.length) rows = f; else terms = null; }
    var views = [], missing = 0, years = {};
    rows.forEach(function (r) { var v = qView(exam, r, lang); if (!v) { missing++; return; } views.push(v); if (v.pyq && v.year) years[v.year] = (years[v.year] || 0) + 1; });
    var total = views.length, fresh = views.filter(function (v) { return !ex[v.key]; });
    if (opt.order === 'recent') fresh.sort(function (a, b) { return b.year - a.year; });
    else { shuffle(fresh); fresh.sort(function (a, b) { return (b.pyq ? 1 : 0) - (a.pyq ? 1 : 0); }); if (!opt.pyq) { var p = fresh.filter(function (v) { return v.pyq; }), o = fresh.filter(function (v) { return !v.pyq; }), mix = []; while (p.length || o.length) { if (p.length) mix.push(p.shift()); if (o.length) mix.push(o.shift()); } fresh = mix; } }
    return { total: total, left: fresh.length, all: rows.length, missing: missing, years: years, list: fresh.slice(0, opt.n || 5), term: !!terms };
  });
}
function qByKeys(keys, lang) {
  var jobs = (keys || []).map(function (k) {
    var p = String(k).split(':'); if (p[0] !== 'P' || p.length < 4) return Promise.resolve(null);
    var exam = p[1], s = p[2], id = p.slice(3).join(':');
    return open(null, exam).then(function () { return refQ(exam, { s: s }); }).then(function (rows) {
      for (var i = 0; i < rows.length; i++) if (rows[i].id === id) return qView(exam, rows[i], lang);
      return null;
    }).catch(function () { return null; });
  });
  return Promise.all(jobs).then(function (l) { return l.filter(Boolean); });
}

/* ---------------- topic info (the "what do you need" card) ---------------- */
function topicOut(exam, id) {
  var E = EX[exam], x = E.top[id]; if (!x) return null;
  return { s: x.S.id, c: x.C.id, t: x.T.id, hi: x.T.hi, en: x.T.en, shi: x.S.hi, sen: x.S.en, chi: x.C.hi, cen: x.C.en, ol: x.T.ol, q: x.T.q, pyq: x.T.pyq, pyq5: x.T.pyq5, notes: x.T.notes, rank: x.T.rank, mt: x.T.mt };
}
function topicNeed(exam, id, opt) {
  opt = opt || {}; var lang = opt.lang === 'en' ? 'en' : 'hi';
  return open(null, exam).then(function () {
    var o = topicOut(exam, id); if (!o) return null;
    var ref = { s: o.s, t: o.t };
    return Promise.all([olList(exam, ref, { lang: lang, n: 0, term: opt.term }), qList(exam, ref, { lang: lang, n: 0, term: opt.term }), qList(exam, ref, { lang: lang, n: 0, pyq: true })]).then(function (v) {
      o.nOl = v[0].total; o.olMissing = v[0].missing; o.olTerm = v[0].term;
      o.nQ = v[1].total; o.qMissing = v[1].missing; o.qTerm = v[1].term;
      o.nPyq = v[2].total; o.years = v[2].years;
      return o;
    });
  });
}

/* ---------------- search: which topic does the student mean? ---------------- */
// how well one typed word matches one word of a name (0..1)
function wordSim(t, tsk, trm, row, j) {
  var isHi = j < row.hi.length, p = isHi ? row.hi[j] : row.en[j - row.hi.length], tHi = hasDev(t);
  if (p === t) return 1;
  if (tHi === isHi) {
    if (t.length >= 4 && p.length >= 4 && (p.indexOf(t) === 0 || t.indexOf(p) === 0)) return 0.8;
    if (tHi && t.length >= 3 && p.length >= 3 && tsk.length >= 2 && p[0] === t[0] && row.sk[j] === tsk) return 0.5;
    return 0;
  }
  return trm.length >= 2 && t.length >= 3 && row.rm[j] === trm ? 0.8 : 0;
}
function nameScore(row, q, qsk, qrm) {
  var n = row.hi.length + row.en.length, hit = 0, used = {}, top = 0;
  q.forEach(function (t, i) {
    var best = 0, bi = -1;
    for (var j = 0; j < n; j++) { var s = wordSim(t, qsk[i], qrm[i], row, j); if (s > best) { best = s; bi = j; } }
    if (bi >= 0) { hit += best; used[bi] = Math.max(used[bi] || 0, best); if (best > top) top = best; }
  });
  if (!hit) return 0;
  var covHi = 0, covEn = 0;
  Object.keys(used).forEach(function (j) { if (+j < row.hi.length) covHi += used[j]; else covEn += used[j]; });
  var cov = Math.max(row.hi.length ? covHi / row.hi.length : 0, row.en.length ? covEn / row.en.length : 0);
  return (hit / q.length) * 0.65 + Math.min(1, cov) * 0.35;
}
function olTokens(r) { var tk = r._tk; if (!tk) { tk = r._tk = {}; toks(r.x + ' ' + (r.xe || '')).forEach(function (t) { tk[t] = 1; }); } return tk; }
function search(exam, text, lang) {
  return open(null, exam).then(function () { return allOl(exam); }).then(function (ol) {
    var E = EX[exam], raw = rawToks(text), q = raw.map(stem);
    if (!q.length) return { q: [], topics: [], subject: null, chapter: null, nHit: 0 };
    var qsk = q.map(function (t) { return hasDev(t) ? skelDev(t) : ''; }), qrm = raw.map(rom), sc = {}, subj = null, chap = null;
    E.names.forEach(function (row) {
      var s = nameScore(row, q, qsk, qrm); if (s < 0.2) return;
      if (row.kind === 't') sc[row.t] = { name: s, hits: 0, part: 0 };
      else if (row.kind === 's') { if (!subj || s > subj.score) subj = { s: row.s, score: s }; }
      else if (!chap || s > chap.score) chap = { s: row.s, c: row.c, score: s };
    });
    // content: one-liners that hold every content word asked; if none does, the words one by one (rarer words count more)
    var all = {}, per = q.map(function () { return {}; }), df = q.map(function () { return 0; }), nHit = 0, i, k, qc = hingl(exam, text, ol);
    for (i = 0; i < ol.length; i++) {
      var r = ol[i]; if (!r.t) continue;
      var tk = olTokens(r), ok = true;
      for (k = 0; k < qc.length; k++) { if (tk[qc[k]]) { df[k]++; per[k][r.t] = (per[k][r.t] || 0) + 1; } else ok = false; }
      if (ok) { all[r.t] = (all[r.t] || 0) + 1; nHit++; }
    }
    var strict = nHit > 0;
    if (strict) Object.keys(all).forEach(function (t) { if (E.top[t]) (sc[t] = sc[t] || { name: 0, hits: 0, part: 0 }).hits = all[t]; });
    else {
      // a word the pack has never seen weighs as the rarest word: when most of what was typed is unknown, the content says nothing (no guessing)
      var maxIdf = Math.log(1 + ol.length), idf = df.map(function (d) { return d ? Math.log(1 + ol.length / d) : maxIdf; }), sum = idf.reduce(function (a, b) { return a + b; }, 0) || 1;
      var knownShare = idf.reduce(function (a, b, k3) { return a + (df[k3] ? b : 0); }, 0) / sum;
      if (knownShare >= 0.6) q.forEach(function (t, k2) { if (!df[k2]) return; Object.keys(per[k2]).forEach(function (tp) { if (!E.top[tp]) return; var x = sc[tp] = sc[tp] || { name: 0, hits: 0, part: 0 }; x.part += idf[k2] / sum * Math.log(1 + per[k2][tp]); x.hits = Math.max(x.hits, per[k2][tp]); }); });
    }
    var list = Object.keys(sc).map(function (t) {
      var x = sc[t], o = topicOut(exam, t);
      o.nameScore = x.name; o.hits = x.hits; o.strict = strict; o.score = x.name * 3 + (strict ? Math.log(1 + x.hits) : x.part * 0.8);
      return o;
    }).filter(function (o) { return o.nameScore >= 0.3 || (strict ? (o.hits >= 2 || nHit <= 3) : o.score >= 1.2); });
    list.sort(function (a, b) { return b.score - a.score || b.pyq - a.pyq; });
    if (list.length > 1) { var top = list[0]; list = list.filter(function (o, n) { return n === 0 || (o.score >= top.score * 0.6 && (o.hits > 0 || o.nameScore >= top.nameScore * 0.75)); }); }
    return { q: q, topics: list.slice(0, 5), nHit: nHit, strict: strict,
      subject: subj && subj.score >= 0.8 ? { s: subj.s, score: subj.score } : null,
      chapter: chap && chap.score >= 0.8 ? { s: chap.s, c: chap.c, score: chap.score } : null };
  });
}

/* ---------------- honesty guards for typed questions ---------------- */
var MUST = {}, SUPER = {};
('first second third fourth fifth sixth seventh eighth ninth tenth last only not प्रथम पहला पहली पहले दूसरा दूसरी द्वितीय तीसरा तीसरी तृतीय चौथा चौथी चतुर्थ पाँचवाँ पाँचवीं पंचम अंतिम आखिरी नहीं एकमात्र केवल')
  .split(' ').forEach(function (w) { MUST[stem(norm(w))] = 1; });
('largest smallest biggest longest shortest highest lowest tallest deepest oldest newest youngest fastest slowest hardest lightest heaviest most least first last सबसे प्रथम पहला पहली अंतिम')
  .split(' ').forEach(function (w) { SUPER[stem(norm(w))] = 1; });
// words that change which thing a line is about: when the line has one and the question does not, it is a different fact
// ("who administers the oath to the President" must not be answered by a line about the Vice-President; "president of India" not by "first president")
var QUAL = {};
('first second third fourth fifth sixth seventh eighth ninth tenth last largest smallest biggest longest shortest highest lowest tallest deepest oldest youngest fastest slowest vice deputy acting former interim original woman female current currently presently ' +
 'प्रथम द्वितीय तृतीय चतुर्थ पंचम दूसरा दूसरी तीसरा तीसरी चौथा चौथी अंतिम सबसे उप कार्यवाहक अंतरिम पूर्व अस्थायी मूल महिला वर्तमान')
  .split(' ').forEach(function (w) { QUAL[stem(norm(w))] = 1; });
function qualOk(q, doc) { var qs = {}; q.forEach(function (t) { qs[t] = 1; }); for (var i = 0; i < doc.length; i++) if (QUAL[doc[i]] && !qs[doc[i]]) return false; return true; }
// "vitamin C" must not be answered by a line about vitamin B1: single letters and digits typed in the question are mandatory
function singlesOk(text, docText) {
  var a = norm(text).split(' ').filter(function (w) { return /^[b-hj-z0-9]$/.test(w); });
  if (!a.length) return true;
  var d = ' ' + norm(docText) + ' ';
  for (var i = 0; i < a.length; i++) if (d.indexOf(' ' + a[i] + ' ') < 0) return false;
  return true;
}
var SUPER_HI = stem(norm('सबसे'));
// a place named in the question must be in the answer line: "president of India" is not answered by a line about Namibia
var PLACE = {}; 'india indian bihar भारत भारतीय बिहार'.split(' ').forEach(function (w) { PLACE[stem(norm(w))] = 1; });
function mustHave(q, has) { for (var i = 0; i < q.length; i++) if ((MUST[q[i]] || PLACE[q[i]] || /^[0-9]+$/.test(q[i])) && !has[q[i]]) return false; return true; }
// "largest gland" must not be answered by a line about the "largest endocrine gland"
function superOk(q, doc) {
  for (var i = 0; i < q.length - 1; i++) {
    if (!SUPER[q[i]]) continue;
    var three = q[i] === SUPER_HI && i + 2 < q.length;                       // "सबसे बड़ी ग्रंथि": the noun must follow too, not "सबसे बड़ी अंतःस्रावी ग्रंथि"
    var ok = false; for (var j = 0; j < doc.length - 1; j++) if (doc[j] === q[i] && doc[j + 1] === q[i + 1] && (!three || doc[j + 2] === q[i + 2])) { ok = true; break; }
    if (!ok) return false;
  }
  return true;
}
// how tightly the asked words sit together in a line: asked words found / shortest run of the line that holds them all.
// "संविधान सभा … अध्यक्ष" inside "संविधान सभा की प्रारूप समिति के अध्यक्ष" is a different thing (0.6)
function density(q, dt) {
  var need = {}, k = 0, i; q.forEach(function (t) { need[t] = 0; });
  var pos = []; for (i = 0; i < dt.length; i++) if (need[dt[i]] !== undefined) pos.push(i);
  var seen = {}; pos.forEach(function (p) { if (!seen[dt[p]]) { seen[dt[p]] = 1; k++; } });
  density.start = 0; if (k < 2) return 1;
  var cnt = {}, have = 0, best = Infinity, l = 0;
  for (var r = 0; r < pos.length; r++) {
    var t = dt[pos[r]]; cnt[t] = (cnt[t] || 0) + 1; if (cnt[t] === 1) have++;
    while (have === k) { if (pos[r] - pos[l] + 1 < best) { best = pos[r] - pos[l] + 1; density.start = pos[l]; } var tl = dt[pos[l]]; cnt[tl]--; if (!cnt[tl]) have--; l++; }
  }
  return k / best;
}
// a "when / how many" question needs a number in the line that answers it
function formOk(text, line) {
  var t = ' ' + norm(text) + ' ';
  if (/ (कब|when|kab|किस वर्ष|किस सन|which year|what year|kis varsh|kis saal|kis san) /.test(t)) return /[0-9]{3,4}/.test(line);
  if (/ (कितने|कितनी|कितना|how many|how much|kitne|kitni|kitna) /.test(t)) return /[0-9]/.test(line) || /(एक|दो|तीन|चार|पाँच|छह|सात|आठ|नौ|दस|one|two|three|four|five|six|seven|eight|nine|ten)/i.test(line);
  return true;
}
// roman-typed Hindi ("samvidhan", "yuddh") -> the pack's own Devanagari word, when the roman word is not an English word of the pack
function hingl(exam, text, ol) {
  var E = EX[exam], raw = rawToks(text);
  if (!raw.some(function (t) { return /^[a-z]+$/.test(t); })) return raw.map(stem);
  if (!E.rmap) {
    // from the HINDI lines only: every Devanagari word by its roman form, and the Latin words Hindi lines really use (DNA, RBC…)
    var cnt = {}, lat = {};
    for (var i = 0; i < ol.length; i++) toks(ol[i].x).forEach(function (w) { if (hasDev(w)) cnt[w] = (cnt[w] || 0) + 1; else lat[w] = 1; });
    var best = {};
    Object.keys(cnt).forEach(function (w) { var r = romDev(w); if (r.length < 2) return; if (!best[r] || cnt[w] > cnt[best[r]]) best[r] = w; });
    E.rmap = best; E.latHi = lat;
  }
  return raw.map(function (w) { var t = stem(w); if (!/^[a-z]+$/.test(w) || E.latHi[t] || w.length < 3) return t; return E.rmap[romLat(w)] || t; });
}
function whClass(text) {
  var t = ' ' + norm(text) + ' ';
  if (/ (कब|when|kab|किस वर्ष|किस सन|which year|what year|kis varsh|kis saal) /.test(t)) return 'when';
  if (/ (कहाँ|कहां|where|kahan|kaha|किस स्थान|किस जगह|किस नगर|किस शहर) /.test(t)) return 'where';
  if (/ (कितने|कितनी|कितना|how many|how much|kitne|kitni|kitna) /.test(t)) return 'many';
  if (/ (कौन|किसने|किसे|किसको|who|whom|whose|kaun|kisne|kise) /.test(t)) return 'who';
  return '';
}

/* ---------------- find: one clear line from the pack that answers a typed question ---------------- */
function buildIdx(exam, lang, ol) {
  var post = new Map(), len = [], docs = [];
  for (var i = 0; i < ol.length; i++) {
    var r = ol[i], text = lang === 'en' ? r.xe : r.x; if (!text || (lang === 'en' && hasDev(text))) continue;
    var tk = ctoks(text), d = docs.length; docs.push(r); len.push(tk.length || 1);
    var seen = {};
    tk.forEach(function (t) { seen[t] = (seen[t] || 0) + 1; });
    Object.keys(seen).forEach(function (t) { var a = post.get(t); if (!a) post.set(t, a = []); a.push(d, seen[t]); });
  }
  var avg = len.reduce(function (s, x) { return s + x; }, 0) / (len.length || 1);
  return { post: post, len: len, docs: docs, avg: avg, N: docs.length };
}
// lang = the language whose index is searched (the language the student typed in); out = the language the answer is shown in
function find(exam, text, lang, out) {
  lang = lang === 'en' ? 'en' : 'hi'; out = out === 'en' ? 'en' : out === 'hi' ? 'hi' : lang;
  return open(null, exam).then(function () { return allOl(exam); }).then(function (ol) {
    var E = EX[exam], I = E.idx[lang] || (E.idx[lang] = buildIdx(exam, lang, ol));
    var q = lang === 'hi' ? hingl(exam, text, ol) : ctoks(text);
    if (q.length < 2 || !I.N) return null;
    var idf = {}, sum = 0, known = 0;
    q.forEach(function (t) { var a = I.post.get(t), df = a ? a.length / 2 : 0; idf[t] = Math.log(1 + (I.N - df + 0.5) / (df + 0.5)); sum += idf[t]; if (df) known += idf[t]; });
    if (known / sum < 0.7) return null;                       // too much of the question is unknown to the pack: do not guess
    var score = {}, cover = {};
    q.forEach(function (t) {
      var a = I.post.get(t); if (!a) return;
      for (var i = 0; i < a.length; i += 2) {
        var d = a[i], tf = a[i + 1];
        score[d] = (score[d] || 0) + idf[t] * (tf * 2.2) / (tf + 1.2 * (0.25 + 0.75 * I.len[d] / I.avg));
        cover[d] = (cover[d] || 0) + idf[t];
      }
    });
    // the best lines that hold (almost) every content word asked; the first one that passes every honesty guard answers.
    // A long line that merely contains the words (a different fact about the same things) is not an answer: it must be about as short as the question allows.
    var cand = [];
    Object.keys(score).forEach(function (d) { if (cover[d] / sum >= 0.8) cand.push([score[d] * (cover[d] / sum), +d]); });
    cand.sort(function (x, y) { return y[0] - x[0]; });
    var r = null, v = null, hasSuper = q.some(function (t) { return SUPER[t] && !MUST[t]; });
    for (var ci = 0; ci < cand.length && ci < 8; ci++) {
      var r2 = I.docs[cand[ci][1]], v2 = olView(r2, lang); if (!v2) continue;
      var dt = ctoks(v2.text), has = {}; dt.forEach(function (t) { has[t] = 1; });
      var dn = density(q, dt); if (dt.length > q.length * 3 + 2 || dn < 0.66) continue;
      // a superlative is only true of exactly the thing named: "India's longest river" is not "peninsular India's longest river"
      if (hasSuper && (dn < 1 || density.start > 0)) continue;
      if (!mustHave(q, has) || !superOk(q, dt) || !qualOk(q, dt) || !formOk(text, v2.text) || !singlesOk(text, v2.text)) continue;
      if (whClass(text) === 'who' && !actOk(text, v2.text)) continue;               // "who is the Chairman" is not answered by a line on whom the Chairman appoints
      r = r2; v = v2; break;
    }
    if (!r) return null;
    if (out !== lang) { v = olView(r, out); if (!v) return null; }      // typed in one language, shown in the chosen one; no clean text there = no answer
    var res = { text: v.text, sup: v.sup, id: r.id, s: r.s, c: r.c || '', t: r.t || '', topic: r.t ? topicOut(exam, r.t) : null };
    if (!res.topic) { var S = E.subj[r.s]; res.shi = S ? S.hi : ''; res.sen = S ? S.en : ''; }
    return res;
  });
}

var ANS_VAGUE = /(उपर्युक्त|उपरोक्त|इनमें से|सभी|दोनों|कोई नहीं|none of|all of|both|above|neither|either|only [ivx0-9]|केवल [ivx0-9]|[0-9] और [0-9]|[a-d] (and|और) [a-d])/i;
/* a typed question that matches a question of the pack: answer = its keyed option + explanation + paper label */
function allQ(exam) {
  var E = EX[exam];
  if (!E.allQ) {
    var jobs = [];
    E.tree.subjects.forEach(function (S) { for (var p = 0; p < S.parts; p++) jobs.push(qPart(exam, S.id, p)); });
    E.allQ = Promise.all(jobs).then(function (parts) { var all = []; parts.forEach(function (rows) { for (var i = 0; i < rows.length; i++) all.push(rows[i]); }); return all; });
  }
  return E.allQ;
}
function findQ(exam, text, lang, out) {
  lang = lang === 'en' ? 'en' : 'hi'; out = out === 'en' ? 'en' : out === 'hi' ? 'hi' : lang;
  return open(null, exam).then(function () { return allQ(exam); }).then(function (rows) {
    var E = EX[exam], key = 'q' + lang, I = E.idx[key];
    if (!I) {
      var post = new Map(), docs = [], len = [], raw = [];
      rows.forEach(function (r) {
        if (r.qt || r.ty || r.img) return;                    // statement / match / picture questions do not read as a one-line answer
        var v = qView(exam, r, lang); if (!v) return;
        var tk = ctoks(v.q), d = docs.length, seen = {}; docs.push(v); raw.push(r); len.push(tk.length || 1);
        tk.forEach(function (t) { seen[t] = 1; });
        Object.keys(seen).forEach(function (t) { var a = post.get(t); if (!a) post.set(t, a = []); a.push(d); });
      });
      I = E.idx[key] = { post: post, docs: docs, raw: raw, len: len, N: docs.length };
    }
    var q = ctoks(text); if (q.length < 2 || !I.N) return null;
    var wh = whClass(text), idf = {}, sum = 0, cover = {};
    q.forEach(function (t) { var a = I.post.get(t), df = a ? a.length : 0; idf[t] = Math.log(1 + (I.N - df + 0.5) / (df + 0.5)); sum += idf[t]; if (a) for (var i = 0; i < a.length; i++) cover[a[i]] = (cover[a[i]] || 0) + idf[t]; });
    // every question that holds what was typed, best first; the first one that passes every honesty guard answers
    var cand = [];
    Object.keys(cover).forEach(function (d) {
      var c = cover[d] / sum; if (c < 0.85) return;
      cand.push([c * 2 - Math.abs(I.len[d] - q.length) / (I.len[d] + q.length) + (I.docs[d].pyq ? 0.15 : 0), +d]);   // every word asked is there, and the question is about as long
    });
    cand.sort(function (x, y) { return y[0] - x[0]; });
    var qs = {}; q.forEach(function (t) { qs[t] = 1; });
    var best = -1, v = null, qSuper = q.some(function (t) { return SUPER[t] && !MUST[t]; });
    for (var ci = 0; ci < cand.length && ci < 8; ci++) {
      var d2 = cand[ci][1], v2 = I.docs[d2];
      if (Math.abs(I.len[d2] - q.length) > Math.max(3, q.length)) continue;
      var qt = ctoks(v2.q), has = {}, extra = 0, bad = false; qt.forEach(function (t) { has[t] = 1; });
      if (!mustHave(q, has) || !superOk(q, qt) || !qualOk(q, qt) || !singlesOk(text, v2.q)) continue;
      qt.forEach(function (t) { if (!qs[t]) { extra++; if (MUST[t] || SUPER[t] || /^[0-9]+$/.test(t)) bad = true; } });
      if (bad) continue;                                                       // "first / second / largest / not / 1857" in the pack question but not in what was typed: a different question
      if (extra > (qSuper ? 0 : Math.max(1, Math.floor(q.length / 2)))) continue;             // the pack question asks about more than the student typed
      var wd = whClass(v2.q); if (wh && wd && wh !== wd) continue;             // "when" must not be answered by a "who won" question
      if (ANS_VAGUE.test(String(v2.opts[v2.ans])) || v2.stale || STALE.test(v2.q)) continue;   // a holder of an office on some past exam day is not today's answer                   // "all of the above" is not an answer outside its options
      best = d2; v = v2; break;
    }
    if (best < 0) return null;
    if (out !== lang) { v = qView(exam, I.raw[best], out); if (!v) return null; }   // typed in one language, shown in the chosen one
    return { q: v.q, ans: v.opts[v.ans], fact: v.fact, label: v.label, pyq: v.pyq, year: v.year, key: v.key, s: v.s, t: v.t, topic: v.t ? topicOut(exam, v.t) : null };
  });
}

/* ---------------- most-asked topics of a subject (from the pack's own PYQ counts) ---------------- */
function topTopics(exam, s, n) {
  return open(null, exam).then(function () {
    var E = EX[exam], S = E.subj[s], out = []; if (!S) return [];
    S.chapters.forEach(function (C) { C.topics.forEach(function (T) { out.push(topicOut(exam, T.id)); }); });
    out.sort(function (a, b) { return b.pyq - a.pyq || b.q - a.q; });
    return out.slice(0, n || 8);
  });
}

var API = { open: open, olList: olList, qList: qList, qByKeys: qByKeys, topicNeed: topicNeed, search: search, find: find, findQ: findQ, topTopics: topTopics };
if (typeof self !== 'undefined' && typeof self.postMessage === 'function' && typeof window === 'undefined') {
  self.onmessage = function (e) {
    var m = e.data || {}, fn = API[m.fn];
    if (!fn) { self.postMessage({ id: m.id, error: 'no fn ' + m.fn }); return; }
    Promise.resolve().then(function () { return fn.apply(null, m.args || []); })
      .then(function (r) { self.postMessage({ id: m.id, result: r }); })
      .catch(function (err) { self.postMessage({ id: m.id, error: String(err && err.message || err) }); });
  };
}
if (typeof module !== 'undefined') module.exports = { API: API, norm: norm, ctoks: ctoks, rom: rom, labelEn: labelEn, setFetch: function (f) { fetch = f; } };
