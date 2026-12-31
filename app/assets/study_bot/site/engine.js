/* ALFA Study Bot · engine.js (Web Worker)
 * Loads the ALFA study bank (data/*.json), builds a BM25 index and answers ONLY from it.
 * Most important rule: if the bank does not clearly contain the fact, return notFound.
 * Also loadable in Node (module.exports) for testing.
 */
'use strict';

var SUBJ = ['HIS', 'POL', 'BIO'];
var META = null, FACTS = {}, PYQ = {};
var DOCS = [];              // global doc id -> [S, row]
var HI = null, EN = null;   // indexes
var SUBIDX = null;          // subtopic name index
var PYQ_BY_FACT = {};       // "S:row" -> [pyq idx]
var PYQ_BY_SUB = {};        // subIdx -> [[S, pyq idx]]
var FACTS_BY_SUB = {};      // subIdx -> [[S,row]] sorted by askedCount desc
var SEEN_MCQ = {};          // "S:i" -> true (no repeats in a session)

/* ---------------- normalisation ---------------- */
var HI_STOP = ('है हैं था थी थे की का के को में से पर और या क्या कौन कौनसा किस किसे किसने किसको किसका किसकी किसके कब कहां कैसे क्यों ' +
  'कितने कितना कितनी बताओ बताइए बताएं बताये बताइये बारे समझाओ समझाइए कहते कहा कहे जाता जाती जाते होता होती होते हो होगा ' +
  'गया गई गए गयी हुआ हुई हुए हुये ने भी तो ही यह ये वह वे इस उस इन उन एक कोई कुछ सा सी से लिए लिये द्वारा करता करती करते ' +
  'किया किये किए कर करें करे रहा रही रहे था जो जिस जिसे जिसने मुझे मैं हम आप तुम हमें प्रश्न सवाल उत्तर जवाब नाम कौनसी कौनसे ' +
  'अपने अपना अपनी बीच साथ तक वाला वाली वाले थीं हुईं जी दी दिया दिए दिये').split(/\s+/);
var EN_STOP = ('a an the is are was were be been of in on at to for by with from and or what which who whom whose when where why how ' +
  'did do does tell me about please name called known as it its this that these those there their has have had into than ' +
  'can could would should will shall i you we they he she his her our your explain define meaning').split(/\s+/);
var STOP_H = {}, STOP_E = {};
HI_STOP.forEach(function (w) { STOP_H[w] = 1; });
EN_STOP.forEach(function (w) { STOP_E[w] = 1; });
var LETTER_ALIAS = { 'ए': 'a', 'बी': 'b', 'सी': 'c', 'डी': 'd', 'ई': 'e', 'के': 'k', 'एच': 'h' };

function norm(s) {
  s = String(s || '').normalize('NFC').toLowerCase();
  s = s.replace(/\u093C/g, '').replace(/\u0901/g, '\u0902');
  s = s.replace(/[^\u0900-\u097Fa-z0-9]+/g, ' ').replace(/[\u0964\u0965]/g, ' ');
  return s.trim();
}
var HI_SUF = ['ियों', 'ियां', 'ाओं', 'ाएं', 'ों', 'ें', 'ओं', 'एं', 'ां'];
function stemHi(t) {
  if (/[a-z0-9]/.test(t)) return t;
  for (var i = 0; i < HI_SUF.length; i++) {
    var s = HI_SUF[i];
    if (t.length - s.length >= 2 && t.slice(-s.length) === s) return t.slice(0, -s.length);
  }
  return t;
}
var EN_IRR = { wrote: 'write', written: 'write', writes: 'write', gave: 'give', given: 'give', built: 'build', began: 'begin', begun: 'begin', fought: 'fight', made: 'make' };
function stemEn(t) {
  if (EN_IRR[t]) return EN_IRR[t];
  if (t.length > 5 && /ies$/.test(t)) return t.slice(0, -3) + 'y';
  if (t.length > 5 && /ing$/.test(t)) return t.slice(0, -3);
  if (t.length > 4 && /ed$/.test(t)) return t.slice(0, -2);
  if (t.length > 4 && /es$/.test(t) && /(s|x|ch|sh)es$/.test(t)) return t.slice(0, -2);
  if (t.length > 3 && /s$/.test(t) && !/ss$/.test(t)) return t.slice(0, -1);
  return t;
}
// tokens for indexing (no stopword removal beyond the list)
function tokHi(s) {
  var raw = norm(s).split(' '), out = [];
  for (var i = 0; i < raw.length; i++) {
    var t = raw[i]; if (!t) continue;
    if (STOP_H[t]) continue;
    if (/^[a-z]+$/.test(t)) { out.push(t); continue; }
    out.push(stemHi(t));
  }
  return out;
}
function tokEn(s) {
  var raw = norm(s).split(' '), out = [];
  for (var i = 0; i < raw.length; i++) {
    var t = raw[i]; if (!t || STOP_E[t] || /[\u0900-\u097F]/.test(t)) continue;
    out.push(stemEn(t));
  }
  return out;
}
// query tokens in Hindi: single-letter aliases after "विटामिन" etc.
function qTokHi(s) {
  var raw = norm(s).split(' '), out = [];
  for (var i = 0; i < raw.length; i++) {
    var t = raw[i]; if (!t) continue;
    if (LETTER_ALIAS[t] && i > 0 && /विटामिन|vitamin/.test(raw[i - 1])) { out.push(LETTER_ALIAS[t]); continue; }
    if (STOP_H[t]) continue;
    if (/^[a-z]+$/.test(t)) { out.push(t); continue; }
    out.push(stemHi(t));
  }
  return uniq(out);
}
function uniq(a) { var s = {}, o = []; a.forEach(function (x) { if (!s[x]) { s[x] = 1; o.push(x); } }); return o; }
function isLatinQuery(s) {
  var lat = (String(s).match(/[A-Za-z]/g) || []).length;
  var dev = (String(s).match(/[\u0900-\u097F]/g) || []).length;
  return lat + dev > 0 && lat / (lat + dev) > 0.6;
}

/* ---------------- index ---------------- */
function Index() { this.post = new Map(); this.len = []; this.toks = []; this.N = 0; this.avg = 1; this.sorted = null; }
Index.prototype.add = function (id, toks) {
  this.len[id] = toks.length; this.toks[id] = toks;
  var tf = {};
  for (var i = 0; i < toks.length; i++) tf[toks[i]] = (tf[toks[i]] || 0) + 1;
  for (var t in tf) { var p = this.post.get(t); if (!p) { p = []; this.post.set(t, p); } p.push(id, tf[t]); }
};
Index.prototype.finish = function () {
  var n = 0, sum = 0;
  for (var i = 0; i < this.len.length; i++) if (this.len[i] !== undefined) { n++; sum += this.len[i]; }
  this.N = n; this.avg = sum / Math.max(1, n);
  this.sorted = Array.from(this.post.keys()).sort();
};
Index.prototype.df = function (t) { var p = this.post.get(t); return p ? p.length / 2 : 0; };
Index.prototype.idf = function (df) { return Math.log(1 + (this.N - df + 0.5) / (df + 0.5)); };
// variants of a query token present in the vocabulary: exact + short prefix forms (>=4 chars)
// + Hindi inflection siblings (दिलाता/दिलाते/दिलाती) + trimmed-prefix fallback
Index.prototype.variants = function (t) {
  var self = this, out = [];
  function add(v) { if (self.post.has(v) && out.indexOf(v) < 0) out.push(v); }
  function byPrefix(p, cap, maxExtra) {
    var arr = self.sorted, lo = 0, hi = arr.length;
    while (lo < hi) { var m = (lo + hi) >> 1; if (arr[m] < p) lo = m + 1; else hi = m; }
    var r = [];
    for (var i = lo; i < arr.length && arr[i].slice(0, p.length) === p; i++) { if (arr[i].length <= p.length + maxExtra) r.push(arr[i]); if (r.length > 300) break; }
    r.sort(function (a, b) { return a.length - b.length || self.df(b) - self.df(a); });
    return r.slice(0, cap);
  }
  add(t);
  var latin = /^[a-z0-9]+$/.test(t);
  if (!latin && /[\u093E\u0940\u0947]$/.test(t) && t.length >= 4) {
    var b = t.slice(0, -1);
    ['\u093E', '\u0940', '\u0947', '\u0947\u0902', '\u0940\u0902'].forEach(function (e) { add(b + e); });
  }
  if (t.length >= 4 && !/^[0-9]+$/.test(t)) byPrefix(t, 8, latin ? 4 : 3).forEach(add);
  if (!out.length && t.length >= 5 && !latin) {
    var base = t.replace(/[\u093E-\u094C\u0902]+$/, '');
    if (base === t) base = t.slice(0, -1);
    if (base.length >= 4) byPrefix(base, 8, 3).forEach(add);
  }
  if (!out.length && /^[a-z]{5,}$/.test(t)) byPrefix(t.slice(0, -1), 6, 3).forEach(add);
  return out;
};

function bm25(idx, qterms, k1, b) {
  // qterms: [{t, vars, idf}]
  var sc = new Map();
  qterms.forEach(function (q) {
    var seen = new Set();
    q.vars.forEach(function (v, vi) {
      var p = idx.post.get(v); if (!p) return;
      var w = vi === 0 && v === q.t ? 1 : 0.85;
      for (var i = 0; i < p.length; i += 2) {
        var id = p[i]; if (seen.has(id)) continue; seen.add(id);
        var tf = p[i + 1], dl = idx.len[id];
        var s = q.idf * w * tf * (k1 + 1) / (tf + k1 * (1 - b + b * dl / idx.avg));
        sc.set(id, (sc.get(id) || 0) + s);
      }
    });
  });
  return sc;
}

function build() {
  HI = new Index(); EN = new Index(); SUBIDX = new Index();
  var id = 0;
  SUBJ.forEach(function (S) {
    var F = FACTS[S] || [];
    for (var r = 0; r < F.length; r++) {
      var row = F[r];
      DOCS[id] = [S, r];
      HI.add(id, tokHi(row[1]));
      if (row[5]) EN.add(id, tokEn(row[5]));
      (FACTS_BY_SUB[row[0]] = FACTS_BY_SUB[row[0]] || []).push([S, r]);
      if (Array.isArray(row[7]) && row[7].length) PYQ_BY_FACT[S + ':' + r] = row[7].filter(function (k) { var p = (PYQ[S] || [])[k]; return p && !p[11]; });
      id++;
    }
    var P = PYQ[S] || [];
    for (var i = 0; i < P.length; i++) {
      var q = P[i];
      if (q[11]) continue;                          // key under review (bank team): never shown to the student
      if (q[1] >= 0 && !Array.isArray(F[q[1]] && F[q[1]][7])) (PYQ_BY_FACT[S + ':' + q[1]] = PYQ_BY_FACT[S + ':' + q[1]] || []).push(i);
      (PYQ_BY_SUB[q[0]] = PYQ_BY_SUB[q[0]] || []).push([S, i]);
    }
  });
  HI.finish(); EN.finish();
  META.subs.forEach(function (s, i) { SUBIDX.add(i, tokHi(s[2] + ' ' + s[3])); });
  SUBIDX.finish();
  for (var k in FACTS_BY_SUB) FACTS_BY_SUB[k].sort(function (a, b) { return FACTS[b[0]][b[1]][2] - FACTS[a[0]][a[1]][2]; });
}

/* ---------------- search ---------------- */
var GREET = [
  [/^(hi+|hello|hey|namaste|namaskar|नमस्ते|नमस्कार|प्रणाम|हेलो|हाय|राम राम|जय हिंद|गुड मॉर्निंग|good morning)(?=$|[\s!.,?।🙏])/i, 'greet'],
  [/^(धन्यवाद|शुक्रिया|थैंक्स|thanks|thank you|thank u|ok thanks)/i, 'thanks'],
  [/(तुम कौन हो|आप कौन हो|तुम्हारा नाम|आपका नाम|who are you|what are you)/i, 'who'],
  [/(मौसम|weather|कैसे हो|कैसी हो|कैसे हैं|how are you|क्या कर रहे|खाना खाया|joke|चुटकुला|मज़ाक|मजाक|गाना|song|movie|फ़िल्म|फिल्म|i love you|शादी|girlfriend|boyfriend|बोर हो|bored|mausam|kaise ho|kya kar rahe)/i, 'offtopic'],
  [/^((yah|ye|yeh|यह|ये|abhi|अभी|बस|bas)\s+)?(ok|okay|ok ?(thik|theek) ?(hai)?|(thik|theek) ?(hai)?|ठीक है|ठीक|अच्छा|acha|achha|accha|achcha|ओके|हम्म|hmm|बढ़िया|badhiya|badiya|wow|great|nice|haan|han|हाँ|हां|ji|जी|samajh gaya|samjh gaya|समझ गया|got it|nahi chahiye|नहीं चाहिए|rehne do|रहने दो|no|nahi|नहीं)[!. ]*$/i, 'ok']
];
function smallTalk(text) {
  var t = String(text).trim();
  for (var i = 0; i < GREET.length; i++) if (GREET[i][0].test(t) && (t.length <= 40 || GREET[i][1] === 'offtopic')) return GREET[i][1];
  return null;
}
function parseCommand(text) { if (notLive(text) && !/(इतिहास|history|itihas|राजव्यवस्था|polity|जीव|biology)/i.test(text)) return null; var c = parseCommand0(text); if (c) { c.rest = strip(c.rest).replace(/(^|\s)(do|de|dijiye|deejiye|karwao|karvao|karao|karo|dikhao|dikhaiye|chahiye|chahie|please|plz|ke|ki|ka|se|par|of|on|for|me|give|show)(?=\s|$)/gi, ' ').replace(/^(के|की|का|से|पर)\s+|\s+(के|की|का|से|पर)$/g, '').replace(/\s+/g, ' ').trim(); if (!/[\u0900-\u097Fa-z0-9]{2}/i.test(c.rest)) c.rest = ''; } return c; }
function parseCommand0(text) {
  var t = String(text).trim(), n = t.toLowerCase();
  var m;
  if ((m = n.match(/^(?:.*\b)?notes? (?:of|on|for|about) (.+)$/i))) return { cmd: 'one', rest: m[1] };
  if ((m = n.match(/^(mcq|एमसीक्यू|अभ्यास|quiz|क्विज़|क्विज|प्रैक्टिस|practice)\s*(.*)$/i))) return { cmd: 'mcq', rest: t.slice(m[1].length).trim() };
  if ((m = n.match(/^(pyq|पीवाईक्यू|पुराने प्रश्न)\s*(.*)$/i))) return { cmd: 'pyq', rest: t.slice(m[1].length).trim() };
  if ((m = n.match(/^(वन-लाइनर|वन लाइनर|वनलाइनर|one-liners?|one liners?|oneliners?|नोट्स|notes?)\s*(.*)$/i))) return { cmd: 'one', rest: t.slice(m[1].length).trim() };
  if ((m = n.match(/^(.*?)\s*(mcq|pyq|वन-लाइनर|वन लाइनर|नोट्स|notes?)(\s+(दीजिए|दीजिये|दो|दें|चाहिए|पढ़ने हैं|पढ़ना है|पढने हैं|पढना है|do|chahiye))?\s*$/i)) && m[1]) {
    var c = /mcq/i.test(m[2]) ? 'mcq' : /pyq/i.test(m[2]) ? 'pyq' : 'one';
    return { cmd: c, rest: t.slice(0, m[1].length).trim() };
  }
  return null;
}

function qterms(idx, toks) {
  var maxIdf = idx.idf(0);
  return toks.map(function (t) {
    var vars = idx.variants(t);
    var df = 0; vars.forEach(function (v) { df = Math.max(df, idx.df(v)); });
    // sub-topic names can also carry the token
    var sv = idx === HI ? SUBIDX.variants(t) : [];
    return { t: t, vars: vars, sv: sv, absent: !vars.length, idf: vars.length ? idx.idf(df) : maxIdf };
  });
}
function hasVar(toks, vars) {
  for (var i = 0; i < vars.length; i++) if (toks.indexOf(vars[i]) >= 0) return true;
  return false;
}

var MIN_COVER = 0.6;
// postposition roles in the query: "राष्ट्रपति को शपथ" -> राष्ट्रपति must also carry को in the fact
function roles(text) {
  var raw = norm(text).split(' '), r = [];
  for (var i = 0; i + 1 < raw.length; i++) {
    if ((raw[i + 1] === 'को' || raw[i + 1] === 'ने') && !STOP_H[raw[i]]) r.push({ t: stemHi(raw[i]), pp: raw[i + 1] });
  }
  return r;
}
function rawToks(s) { return norm(s).split(' ').map(function (t) { return /^[a-z0-9]+$/.test(t) ? t : stemHi(t); }); }

function rank(text, lang) {
  var idx = lang === 'en' ? EN : HI;
  var toks = lang === 'en' ? uniq(tokEn(text)) : qTokHi(text);
  if (!toks.length) return { toks: toks, list: [], qt: [] };
  var qt = qterms(idx, toks);
  var sc = bm25(idx, qt, 1.2, 0.6);
  var subSc = new Map();
  if (lang !== 'en') {
    var sq = qt.map(function (q) { return { t: q.t, vars: q.sv, idf: q.idf }; }).filter(function (q) { return q.vars.length; });
    subSc = bm25(SUBIDX, sq, 1.2, 0.5);
  }
  var wantYear = /((^|\s)कब(?![\u0900-\u097F])|किस वर्ष|किस साल|किस सन|\bwhen\b|which year|what year)/i.test(text);
  var wantAgent = /(किसने|किसके द्वारा|\bwho\b|\bby whom\b)/i.test(text);
  var rl = lang === 'en' ? [] : roles(text);
  var presentQ = / (है|हैं)\s*[?？]?\s*$/.test(' ' + norm(text)) ;
  var totIdf = qt.reduce(function (a, q) { return a + q.idf; }, 0);
  var list = [];
  sc.forEach(function (s, id) {
    var d = DOCS[id], row = FACTS[d[0]][d[1]];
    var ft = idx.toks[id], subT = SUBIDX.toks[row[0]] || [];
    var cov = 0, covR = 0, miss = [];
    qt.forEach(function (q) {
      if (!q.absent && hasVar(ft, q.vars)) { cov += q.idf; covR += q.idf; }
      else if (q.sv.length && hasVar(subT, q.sv)) { cov += q.idf * 0.5; covR += q.idf * 0.8; }
      else miss.push(q);
    });
    var total = s + 0.4 * (subSc.get(row[0]) || 0);
    list.push({ id: id, S: d[0], r: d[1], sub: row[0], score: total * (0.5 + covR / totIdf), base: total, cov: cov / totIdf, covR: covR / totIdf, miss: miss });
  });
  list.sort(function (a, b) { return b.score - a.score; });
  list = list.slice(0, 120);
  list.forEach(function (x) {
    var row = FACTS[x.S][x.r], txt = lang === 'en' ? row[5] : row[1];
    var ft = idx.toks[x.id], rt = lang === 'en' ? ft : rawToks(txt);
    var m = 1;
    // role mismatch: query "X को" but fact has X without को while another word carries को
    rl.forEach(function (r) {
      var q = null; qt.forEach(function (z) { if (z.t === r.t) q = z; }); if (!q) return;
      var hasX = false, hasRole = false;
      for (var i = 0; i < rt.length; i++) if (q.vars.indexOf(rt[i]) >= 0) { hasX = true; if (rt[i + 1] === r.pp || rt[i + 2] === r.pp) hasRole = true; }
      if (hasX && !hasRole) { x.roleBad = true; x.cov -= q.idf / totIdf; x.covR -= q.idf / totIdf; m *= 0.6; }
    });
    // adjacent query bigram found in fact
    // word order / adjacency: consecutive query words should stay together in the fact
    // ("संविधान सभा के अध्यक्ष" must not match "संविधान सभा की प्रारूप समिति के अध्यक्ष")
    var adj = 0, gaps = 0;
    for (var i = 0; i + 1 < qt.length; i++) {
      var pa = [], pb = [];
      for (var j = 0; j < ft.length; j++) { if (qt[i].vars.indexOf(ft[j]) >= 0) pa.push(j); if (qt[i + 1].vars.indexOf(ft[j]) >= 0) pb.push(j); }
      if (!pa.length || !pb.length) continue;
      var dmin = 99;
      pa.forEach(function (u) { pb.forEach(function (v) { if (u !== v) dmin = Math.min(dmin, v - u > 0 ? v - u : (u - v) + 0.5); }); });
      if (dmin === 1) adj++; else if (dmin >= 3) gaps++;
    }
    if (qt.length > 1) m *= (1 + 0.3 * adj / (qt.length - 1)) * Math.pow(0.75, gaps);
    // subject-first (definition style): fact starts with the first query word
    if (ft.length && qt[0].vars.indexOf(ft[0]) >= 0) m *= 1.08;
    if (row[2] > 0) m *= 1 + 0.06 * Math.log(1 + row[2]);
    if (presentQ && /(था|थी|थे)[।.]?\s*$/.test(txt)) m *= 0.85;
    if (wantYear && /(^|[^0-9])(1[0-9]|20)\d{2}([^0-9]|$)/.test(txt)) m *= 1.3; else if (wantYear && /(^|[^0-9])\d{3,4}([^0-9]|$)/.test(txt)) m *= 1.1;
    if (wantAgent && (lang === 'en' ? /\b(by|founded|discovered|wrote|established)\b/i.test(txt) : / ने /.test(txt))) m *= 1.25;
    x.score = x.base * (0.5 + x.covR) * m;
  });
  list.sort(function (a, b) { return b.score - a.score; });
  return { toks: toks, list: list.slice(0, 60), qt: qt };
}

function gate(R, best) {
  if (!R.toks.length) return 'noContent';
  if (!R.list.length) return 'noMatch';
  best = best || R.list[0];
  var maxIdf = -1, rarest = null, tot = 0;
  R.qt.forEach(function (q) { tot += q.idf; if (q.idf > maxIdf) { maxIdf = q.idf; rarest = q; } });
  // rarest / most specific content token absent from the vocabulary -> refuse
  if (rarest && rarest.absent) return 'absent';
  if (best.roleBad) return 'role';
  if (best.cov < MIN_COVER) return 'lowCover';
  // missing words: none allowed for short questions; for >=4 words one low-weight word may be missing
  var miss = best.miss;
  if (miss.length) {
    if (R.qt.length <= 3) return 'missing';
    if (miss.length > 1) return 'missing';
    if (miss[0].idf / tot > 0.25) return 'missing';
  }
  return null;
}

// students never see book citations ("पाठ्यपुस्तक के अनुसार", "NCERT में") — director's rule
function cleanBook(t) { var o = String(t).replace(/(पाठ्यपुस्तक|पुस्तक|किताब|NCERT)\s*(के अनुसार|में बताया गया है कि|में लिखा है कि|में)\s*[,:]?\s*/g, ''); o = o.charAt(0) === ' ' ? o.trim() : o; return o || t; }
function factOut(S, r, lang) {
  var row = FACTS[S][r], s = META.subs[row[0]];
  return {
    key: S + ':' + r, S: S, sub: row[0], text: cleanBook(row[1]), en: row[5] || '', asked: row[2], exams: row[3], status: row[4], book: row[6] || '',
    subj: META.subjects[s[1]], topic: s[2], subtopic: s[3],
    pyqCount: (PYQ_BY_FACT[S + ':' + r] || []).length, tags: tagsOut(row[8])
  };
}
function trendOut(sub, exam) {
  var t = META.trend[String(sub)]; if (!t || !exam || !t[exam]) return null;
  var e = t[exam]; var w = { A: 'बहुत ज़रूरी', B: 'ज़रूरी', C: 'कभी-कभी' }[e[0]];
  if (!w) return null;
  return { word: w, q: e[1], trend: e[2], asked: e[3], exam: META.exams[exam] || exam };
}

function ask(text, exam) {
  var st = smallTalk(text); if (st) return { type: 'small', kind: st };
  var lang = isLatinQuery(text) ? 'en' : 'hi';
  var r = askIn(text, exam, lang);
  // English index first; if nothing there, try the Hindi bank with the query as is
  if (r.type === 'notFound' && lang === 'en' && r.why !== 'current' && r.why !== 'numeric') {
    var r2 = askIn(text, exam, 'hi');
    if (r2.type === 'answer') { r2.fromEn = true; return r2; }
  }
  if (r.type === 'notFound') { r.notLive = notLive0(text); if (r.notLive && !lockOnly(text)) { try { if (!NAMES) buildNames(); var tx0 = isLatinQuery(text) ? (hinglish(gloss(text)) || gloss(text)) : text; var nm0 = matchName(tx0); if (nm0 && nm0.hit >= 1 || inBank(tx0)) r.notLive = null; } catch (e) { } } }
  return r;
}
function askIn(text, exam, lang) {
  var R = rank(text, lang);
  var why = gate(R);
  // answer-type check: "कब" needs a year/number in the fact; "किसने" prefers a fact naming the doer
  if (!why) {
    var wantYear = /((^|\s)कब(?![\u0900-\u097F])|किस वर्ष|किस साल|किस सन|\bwhen\b|which year|what year)/i.test(text);
    var wantAgent = /(किसने|किसके द्वारा|\bwho\b|\bby whom\b)/i.test(text);
    var okType = function (x) {
      var row = FACTS[x.S][x.r], txt = lang === 'en' ? row[5] : row[1];
      if (wantYear) { var qn = String(text).match(/\d+/g) || []; return (txt.match(/\d+/g) || []).some(function (n) { return qn.indexOf(n) < 0; }); }
      if (wantAgent) return lang === 'en' ? /\b(by|founded|founder|discovered|wrote|written|established|was|were)\b/i.test(txt) : /( ने |द्वारा|संस्थापक)/.test(txt);
      return true;
    };
    if ((wantYear || wantAgent) && !okType(R.list[0])) {
      var alt = null;
      for (var a = 1; a < Math.min(12, R.list.length); a++) if (okType(R.list[a]) && !gate(R, R.list[a]) && R.list[a].score >= 0.5 * R.list[0].score) { alt = R.list[a]; break; }
      if (alt) { R.list.splice(R.list.indexOf(alt), 1); R.list.unshift(alt); }
      else if (wantYear) why = 'type';
    }
  }
  // maths / numbers-only questions are not in this bank
  if (!why && (/\d\s*[-+*\/=×÷x]\s*\d/.test(text) || R.toks.every(function (t) { return /^[0-9]+$/.test(t) || t.length < 2; }))) why = 'numeric';
  // current office-holders change over time; the bank is not a current-affairs source
  if (!why && /(कौन (है|हैं)|who is|who are)\s*[?]?\s*$/i.test(String(text).trim()) &&
      /(प्रधानमंत्री|राष्ट्रपति|मुख्यमंत्री|राज्यपाल|न्यायाधीश|अध्यक्ष|सभापति|गवर्नर|कप्तान|मंत्री|सचिव|prime minister|president|chief minister|governor|captain|minister)/i.test(text) &&
      !/(पहल|प्रथम|first|\d{4})/i.test(text)) why = 'current';
  var sugg = [];
  if (why) {
    // decent partial matches -> suggest sub-topics (never an answer)
    if (R.list.length && R.list[0].cov >= 0.34 && why !== 'absent') {
      var seen = {};
      R.list.forEach(function (x) {
        if (sugg.length < 3 && !seen[x.sub] && x.cov >= 0.6 && R.toks.length >= 2) { seen[x.sub] = 1; sugg.push(subOut(x.sub, exam)); }
      });
    }
    return { type: 'notFound', lang: lang, why: why, sugg: sugg, looksReal: R.toks.length >= 2 };
  }
  var best = R.list[0];
  var main = factOut(best.S, best.r, lang);
  var support = [];
  var seenT = {}; seenT[main.text] = 1;
  for (var i = 1; i < R.list.length && support.length < 2; i++) {
    var x = R.list[i];
    if (x.sub !== best.sub || x.score < 0.55 * best.score || x.cov < 0.5) continue;
    var f = factOut(x.S, x.r, lang);
    if (lang === 'en' && !f.en) continue;
    if (seenT[f.text]) continue; seenT[f.text] = 1;
    support.push(f);
  }
  // curiosity: another high-asked fact of the same sub-topic (not already shown)
  var cur = null, list = FACTS_BY_SUB[best.sub] || [];
  for (var k = 0; k < list.length && k < 12; k++) {
    var c = factOut(list[k][0], list[k][1]);
    if (!seenT[c.text] && c.asked > 0) { cur = c; break; }
  }
  return {
    type: 'answer', lang: lang, main: main, support: support, curiosity: cur,
    subInfo: subOut(best.sub, exam), cov: Math.round(best.cov * 100) / 100
  };
}

function one(sub) { return Array.isArray(sub) ? sub[0] : sub; }
function many(sub) { return Array.isArray(sub) ? sub : [sub]; }
function subOut(sub, exam) {
  sub = one(sub);
  var s = META.subs[sub];
  return { sub: sub, subj: META.subjects[s[1]], topic: s[2], subtopic: s[3], trend: trendOut(sub, exam), nFacts: (FACTS_BY_SUB[sub] || []).length, nPyq: (PYQ_BY_SUB[sub] || []).length };
}
function pyqOut(S, i) {
  var q = PYQ[S][i];
  var label = q[7] ? q[7] : [q[5] ? q[5].split(' | ')[0] : '', q[6] || ''].filter(Boolean).join(' · ');
  var f = q[1] >= 0 ? FACTS[S][q[1]] : null;
  var ex = tagsOut(q[10]); if (ex.length) label = ex[0].full;
  return { key: S + ':' + i, sub: q[0], q: q[2], opts: q[3], ans: q[4], ol: !(q[3] && q[3].length), exams: ex, label: label, dar: !!q[7], en: q[8] || null, fact: q[9] || (f ? f[1] : ''), factEn: f && f[5] && !q[9] ? f[5] : '' };  // the PYQ's own fact sentence first: never another fact's explanation
}
var EXAM_WORDS = { DAR: null, SIP: ['सिपाही', 'कांस्टेबल'], GD: ['GD'], CGL1: ['CGL'], NT1: ['NTPC'], CH: ['CHSL', 'MTS'], MTS: ['MTS'], CPO: ['CPO'], GRD: ['Group'], BSSC: ['BSSC'] };
function examMatch(S, i, exam) {
  var q = PYQ[S][i];
  if (Array.isArray(q[10]) && q[10].length && EXG[exam]) return q[10].some(function (e) { return famIs(e[0], exam); });
  if (exam === 'DAR') return !!q[7];
  var w = EXAM_WORDS[exam]; if (!w) return false;
  return w.some(function (x) { return (q[5] || '').indexOf(x) >= 0; });
}
function pyqForFact(key, n) {
  var p = key.split(':'), S = p[0], r = +p[1];
  return (PYQ_BY_FACT[key] || []).slice(0, n || 3).map(function (i) { return pyqOut(S, i); });
}
function pyqForTopic(S, topic, opt) {
  var subs = []; META.subs.forEach(function (s, i) { if (s[1] === S && s[2] === topic) subs.push(i); });
  return pyqForSub(subs, opt);
}
function pyqForSub(sub, opt) {
  opt = opt || {};
  var all = [];
  many(sub).forEach(function (s) { (PYQ_BY_SUB[s] || []).forEach(function (x) { all.push(x); }); });
  var out = all, filtered = false;
  if (opt.exam) {
    var f = all.filter(function (x) { return examMatch(x[0], x[1], opt.exam); });
    if (f.length) { out = f; filtered = true; }
    else if (opt.strict) {
      // honest: no question of this exam in this sub-topic; count them in the whole topic instead
      var s0 = META.subs[one(sub)], td = 0;
      META.subs.forEach(function (s, i) { if (s[1] === s0[1] && s[2] === s0[2]) (PYQ_BY_SUB[i] || []).forEach(function (x) { if (examMatch(x[0], x[1], opt.exam)) td++; }); });
      return { filtered: false, none: true, list: [], others: all.length, topicExam: td, S: s0[1], topic: s0[2] };
    }
  }
  var ex = opt.exclude || [];
  out = out.filter(function (x) { return ex.indexOf(x[0] + ':' + x[1]) < 0; });
  return { filtered: filtered, list: out.slice(0, opt.n || 3).map(function (x) { return pyqOut(x[0], x[1]); }) };
}
function shuffle(a) { for (var i = a.length - 1; i > 0; i--) { var j = Math.floor(Math.random() * (i + 1)); var t = a[i]; a[i] = a[j]; a[j] = t; } return a; }
function mcqRound(opt) {
  opt = opt || {}; var n = opt.n || 5, pool = [];
  var subs = opt.sub != null ? many(opt.sub) : topSubs(opt.exam || 'DAR', 12).map(function (x) { return x.sub; });
  subs.forEach(function (s) { (PYQ_BY_SUB[s] || []).forEach(function (x) { pool.push(x); }); });
  pool = pool.filter(function (x) { var q = PYQ[x[0]][x[1]]; return !SEEN_MCQ[x[0] + ':' + x[1]] && q[3] && q[3].length === 4; });
  if (opt.exam && opt.sub != null) {
    var pref = pool.filter(function (x) { return examMatch(x[0], x[1], opt.exam); });
    if (pref.length >= n) pool = pref.concat([]);
  }
  shuffle(pool);
  var out = pool.slice(0, n);
  out.forEach(function (x) { SEEN_MCQ[x[0] + ':' + x[1]] = 1; });
  return out.map(function (x) { return pyqOut(x[0], x[1]); });
}
function mcqByKeys(keys) { return keys.map(function (k) { var p = k.split(':'); return PYQ[p[0]] && PYQ[p[0]][+p[1]] ? pyqOut(p[0], +p[1]) : null; }).filter(Boolean); }
function oneLiners(sub, n, off) {
  var l = [];
  many(sub).forEach(function (s) { (FACTS_BY_SUB[s] || []).forEach(function (x) { l.push(x); }); });
  if (Array.isArray(sub) && sub.length > 1) l.sort(function (a, b) { return FACTS[b[0]][b[1]][2] - FACTS[a[0]][a[1]][2]; });
  off = off || 0;
  return { total: l.length, list: l.slice(off, off + (n || 5)).map(function (x) { return factOut(x[0], x[1]); }) };
}
/* ---- guided flow (data only) ---- */
function hasData(k) { return !!((FACTS_BY_SUB[k] && FACTS_BY_SUB[k].length) || (PYQ_BY_SUB[k] && PYQ_BY_SUB[k].length)); }
function allAsked(k) { var t = META.trend[String(k)] || {}, n = 0; for (var e in t) n += +t[e][3] || 0; return n; }
function examQ(k, exam) { var t = META.trend[String(k)]; var e = t && t[exam]; return e && typeof e[1] === 'number' ? e[1] : 0; }
function subjectAnalysis(exam, S) {
  var rows = [], A = 0, B = 0, sum = 0;
  META.subs.forEach(function (s, i) {
    if (s[1] !== S || !hasData(i)) return;
    var t = META.trend[String(i)], e = t && t[exam];
    if (!e || !(e[0] in { A: 1, B: 1, C: 1 })) return;
    if (e[0] === 'A') A++; else if (e[0] === 'B') B++;
    sum += e[1]; rows.push({ sub: i, q: e[1], o: trendOut(i, exam) });
  });
  var fallback = !rows.length, top;
  if (fallback) {
    top = META.subs.map(function (s, i) { return s[1] === S && hasData(i) ? { sub: i, asked: allAsked(i) } : null; })
      .filter(function (x) { return x && x.asked > 0; }).sort(function (a, b) { return b.asked - a.asked; }).slice(0, 6)
      .map(function (x) { var s = META.subs[x.sub]; return { sub: x.sub, topic: s[2], subtopic: s[3], asked: x.asked }; });
  } else {
    rows.sort(function (a, b) { return b.q - a.q; });
    top = rows.slice(0, 6).map(function (x) { var s = META.subs[x.sub]; return { sub: x.sub, topic: s[2], subtopic: s[3], q: x.q, word: x.o.word, trend: x.o.trend }; });
  }
  return { S: S, subj: META.subjects[S], exam: META.exams[exam] || exam, A: A, B: B, sumQ: Math.round(sum * 10) / 10, top: top, fallback: fallback };
}
function topicsOf(S, exam) {
  var m = {}, order = [];
  META.subs.forEach(function (s, i) {
    if (s[1] !== S || !hasData(i)) return;
    if (!m[s[2]]) { m[s[2]] = { topic: s[2], q: 0, asked: 0, n: 0 }; order.push(m[s[2]]); }
    var t = m[s[2]]; t.q += examQ(i, exam); t.asked += allAsked(i); t.n++;
  });
  order.sort(function (a, b) { return b.q - a.q || b.asked - a.asked; });
  return order.map(function (t) { return { topic: t.topic, q: Math.round(t.q * 100) / 100, asked: t.asked, n: t.n }; });
}
function subsOfTopic(S, topic, exam) {
  var out = [];
  META.subs.forEach(function (s, i) { if (s[1] === S && s[2] === topic && hasData(i)) out.push({ sub: i, subtopic: s[3], q: examQ(i, exam), asked: allAsked(i) }); });
  out.sort(function (a, b) { return b.q - a.q || b.asked - a.asked; });
  return out;
}
function topSubs(exam, n) {
  var out = [];
  for (var k in META.trend) {
    var e = META.trend[k][exam]; var s = META.subs[+k];
    if (!e || !s || SUBJ.indexOf(s[1]) < 0 || !FACTS_BY_SUB[k]) continue;
    out.push({ sub: +k, q: e[1] });
  }
  out.sort(function (a, b) { return b.q - a.q; });
  return out.slice(0, n || 3).map(function (x) { return subOut(x.sub, exam); });
}
// find a sub-topic for a command like "mcq पाचन तंत्र"
function findSub(text) {
  var toks = qTokHi(text); if (!toks.length) return null;
  var qt = toks.map(function (t) { var v = SUBIDX.variants(t); var df = 0; v.forEach(function (x) { df = Math.max(df, SUBIDX.df(x)); }); return { t: t, vars: v, idf: v.length ? SUBIDX.idf(df) : 0 }; });
  var sc = bm25(SUBIDX, qt.filter(function (q) { return q.vars.length; }), 1.2, 0.5);
  var best = null; sc.forEach(function (s, id) { if (!best || s > best.s) best = { id: id, s: s }; });
  var covered = qt.filter(function (q) { return q.vars.length; }).length / qt.length;
  if (best && covered >= 0.5) return best.id;
  var R = rank(text, isLatinQuery(text) ? 'en' : 'hi');
  if (R.list.length && R.list[0].cov >= 0.6) return R.list[0].sub;
  return null;
}
function factByKey(key) { var p = key.split(':'); return FACTS[p[0]] && FACTS[p[0]][+p[1]] ? factOut(p[0], +p[1]) : null; }

/* ---- intent layer: "X की तैयारी", bare topic names, "क्या-क्या पढ़ा सकते हो" ---- */
function nn(s) { return norm(s).replace(/[\u0900-\u097F]+/g, function (w) { return stemHi(w); }); }
var NAME_STOP = { 'और': 1, 'का': 1, 'के': 1, 'की': 1, 'में': 1, 'एवं': 1, 'तथा': 1, 'अनु': 1, 'the': 1, 'of': 1, 'and': 1 };
function nameToks(s) { return uniq(nn(String(s).replace(/\([^)]*\)/g, ' ')).split(' ').filter(function (t) { return t && !NAME_STOP[t] && !/^[0-9]+$/.test(t); })); }
var NAMES = null;
var SUBJ_EN_RX = { HIS: /(इतिहास|history)/i, POL: /(राजव्यवस्था|राज्यव्यवस्था|राजनीति|संविधान|polity|constitution)/i, BIO: /(जीव ?विज्ञान|biology)/i };
var NOTLIVE = [
  ['भौतिक विज्ञान', 'Physics', /(भौतिक|फिजिक्स|फ़िजिक्स|bhautiki|bhautik|न्यूटन|गति के नियम|गुरुत्वाकर्षण|त्वरण|वेग|घर्षण|विद्युत धारा|प्रकाश का अपवर्तन|physics|newton|gravity|velocity)/i],
  ['रसायन विज्ञान', 'Chemistry', /(रसायन|केमिस्ट्री|rasayan|rasayana|अम्ल और क्षार|आवर्त सारणी|परमाणु क्रमांक|chemistry|periodic table)/i],
  ['भूगोल', 'Geography', /(भूगोल|bhugol|bhoogol|bhugoal|geography|ज्वालामुखी|महासागर|अक्षांश|देशांतर|मानसून)/i],
  ['गणित', 'Maths', /(गणित|मैथ्स|ganit|maths?\b|mathematics|प्रतिशत|लाभ और हानि|ब्याज|क्षेत्रफल)/i],
  ['अर्थशास्त्र', 'Economics', /(अर्थशास्त्र|अर्थव्यवस्था|arthshastra|arthashastra|arthvyavastha|economics|economy|जीडीपी|gdp)/i],
  ['रीज़निंग', 'Reasoning', /(रीजनिंग|रीज़निंग|reasoning|तर्कशक्ति|tarkshakti)/i],
  ['समसामयिकी (करंट अफेयर्स)', 'Current affairs', /(करंट अफेयर्स|करेंट अफेयर्स|समसामयिकी|current affairs?|samsamayiki|\bca\b)/i],
  ['कंप्यूटर', 'Computer', /(कंप्यूटर|computer)/i],
  ['हिंदी / अंग्रेज़ी भाषा', 'Hindi / English language', /(grammar|व्याकरण|अंग्रेज़ी भाषा|अंग्रेजी भाषा|हिंदी भाषा|हिंदी \/ अंग्रेज़ी भाषा|vyakaran|vocab|synonyms?|antonyms?|पर्यायवाची|विलोम|मुहावरे|muhavare|idioms?)/i]
];
// a lock applies only when, besides the locked subject's name, the text holds just intent words ("bhugol ke notes do").
// any other content word (kautilya, vitamin, koshika, lekhak) -> search the open bank first; notFound then shows the lock.
var LOCK_INTENT = {}; ('notes note नोट्स नोटस padhna padhni padhne padhao padhaiye padhai पढ़ना पढ़नी पढ़ने पढ़ाओ पढ़ाइए पढ़ाई पढना पढाओ mcq mcqs pyq one liner liners oneliner वन लाइनर वन-लाइनर batao bataiye बताओ बताइए बताएँ do dijiye deejiye दो दीजिए दीजिये दें karao karwao karvao karo kariye कराओ कराइए करवाओ करो करिए sikhao sikhaiye सिखाओ सिखाइए chahiye chahie चाहिए ke ka ki के का की me mein में se से par पर chapter chapters अध्याय kholo खोलो start शुरू shuru karna karni करना करनी hai hain है हैं mujhe मुझे hame hamein हमें taiyari tayari तैयारी sawal sawaal सवाल prashn प्रश्न question questions practice अभ्यास abhyas test टेस्ट wala wali वाला वाली topic topics टॉपिक vishay विषय subject subjects dono दोनों aur और and or ya या kya क्या kaise कैसे please plz give show me of the for subject syllabus सिलेबस pura पूरा poora sab सब sare सारे all full complete bhi भी abhi अभी kab कब milega मिलेगा aayega आएगा vigyan vigyaan विज्ञान science shastra शास्त्र gyan ज्ञान samanya सामान्य general bharat bharatiya bhartiya भारत भारतीय india indian desh देश english hindi angrezi अंग्रेज़ी अंग्रेजी हिंदी language bhasha भाषा').split(' ').forEach(function (w) { LOCK_INTENT[w] = 1; });
var GEN_W = { 'नियम': 1, 'सिद्धांत': 1, 'प्रकार': 1, 'परिचय': 1, 'प्रमुख': 1, 'अन्य': 1, 'महत्व': 1, 'कार्य': 1, 'संरचना': 1, 'विशेषताएँ': 1, 'तथ्य': 1, 'सूची': 1, 'भारत': 1, 'भारतीय': 1, 'दूसरा': 1, 'पहला': 1, 'तीसरा': 1, 'मूल': 1, 'आधार': 1, 'विकास': 1, 'शक्ति': 1, 'गति': 1, 'ऊर्जा': 1 };
function inBank(text) { // a real content word of the open bank (हड़प्पा, अशोक) is in the text
  return norm(text).split(' ').some(function (w) { return w.length > 2 && /[\u0900-\u097F]/.test(w) && !LOCK_INTENT[w] && !FILLER_SET[w] && !notLive0(w) && !STOP_H[w] && !GEN_W[w] && SUBIDX.variants(stemHi(w)).length > 0; }); // a word of the open bank's topic/sub-topic names
}
function lockOnly(text) {
  var t = String(text).toLowerCase();
  NOTLIVE.forEach(function (n) { t = t.replace(new RegExp(n[2].source, 'gi'), ' '); });
  var left = t.replace(/[?？।.,!]/g, ' ').split(/\s+/).filter(function (w) { return w.length > 2 && !LOCK_INTENT[w] && !FILLER_SET[w] && !/^[0-9]+$/.test(w); });
  return !left.length;
}
function notLive(text) { if (!notLive0(text)) return null; if (!lockOnly(text)) return null; if (/[\u0900-\u097F]/.test(text)) { try { if (!NAMES) buildNames(); var lm = matchName(text); if (lm && lm.hit >= 2 && (lm.hit === lm.n.toks.length || notLive0(lm.n.name))) return null; var qk = {}; nn(text).split(' ').forEach(function (w) { if (w.length > 2 && !notLive0(w)) qk[w] = 1; }); for (var ni = 0; ni < NAMES.length; ni++) { var nm = NAMES[ni]; if (nm.toks.length > 1 && notLive0(nm.name) && nm.toks.some(function (x) { return qk[x] && !NAME_STOP[x] && !FILLER_SET[x]; })) return null; } } catch (e) { } } return notLive0(text); }
function notLive0(text) { var hi = [], en = []; for (var i = 0; i < NOTLIVE.length; i++) if (NOTLIVE[i][2].test(text)) { hi.push(NOTLIVE[i][0]); en.push(NOTLIVE[i][1]); } return hi.length ? { hi: hi.join(' और '), en: en.join(' and '), many: hi.length > 1 } : null; }
function buildNames() {
  NAMES = []; var seen = {};
  function add(level, S, name, extra) {
    var k = level + '|' + S + '|' + name; if (seen[k]) return; seen[k] = 1;
    var tk = nameToks(name); if (tk.length) NAMES.push(Object.assign({ level: level, S: S, name: name, toks: tk }, extra || {}));
  }
  META.subs.forEach(function (s, i) {
    if (SUBJ.indexOf(s[1]) < 0 || !hasData(i)) return;
    add('chapter', s[1], META.chap[i]);
    add('topic', s[1], s[2], { chap: META.chap[i] });
    add('sub', s[1], s[3], { chap: META.chap[i], topic: s[2], sub: i });
  });
}
var STUDY_RX = /(खोलो|खोलिए|खोलें|start|open|स्टार्ट|नोट्स|नोट्‍स|नोट|notes?|चाहिए|चाहिये|दीजिए|दीजिये|दे दो|दो ना|तैयारी|पढ़|पढा|पढ़ा|सिखा|समझा|करवा|कराओ|कराइए|करा दो|करना है|करनी है|शुरू|रिवाइज|रिवीजन|revise|revision|prepar|study|teach|learn|बताओ|बताइए|बताइये|बता दो|बताएं|बताएँ|जानना|क्या[- ]क्या|कौन[- ]कौन|किस[- ]किस|टॉपिक|topics?|\babout\b|explain)/i;
var CATALOG_RX = /(क्या[- ]क्या|कौन[- ]कौन|किस[- ]किस|कौन से विषय|कौन-से विषय|किन विषयों|what (all )?can you|which subjects|what subjects|what do you teach)/i;
var QWORD_RX = /(किसने|कब|कहाँ|कहां|कौन|कितन|क्या है|क्या था|क्या थी|क्यों|कैसे|किस|किसे|किसको|किसका|किसकी|किसके|\bwho\b|\bwhen\b|\bwhere\b|\bwhat\b|\bwhich\b|\bhow\b|\bwhy\b|\?)/i;
var FILLER = /(वाला|वाली|वाले|wala|wali|chapter|अध्याय|start|स्टार्ट|open|खोलो|खोलिए|करो|कराइए|नोट्स|नोट|notes?|शुरू|शुरुआत|तरफ|ओर|एक|क्रम|पूरा|पूरे|पूरी|सारे|सारा|सब|दीजिए|दीजिये|दें|दे|चाहिए|चाहिये|पढ़ने|पढने|पढ़ना|पढना|पढ़नी|पढनी|पढ़ाई|पढाई|ना|भाई|सर|मैडम|जरा|ज़रा|थोड़ा|थोडा|अच्छे|अच्छी|से|ढंग|तरीके|mujhe|मुझे|मैं|हमें|हम|आप|तुम|मेरी|मेरा|अपनी|कृपया|प्लीज|please|i want to|i want|i need to|i would like to|let'?s|want|to|can you|me|the|a|an|on|of|for|है|हैं|हो|था|की|का|के|को|में|से|पर|और|भी|अभी|जी|सर|सकते|सकता|सकती|चाहता|चाहती|चाहिए|दीजिए|दो|करें|करे|करना|करनी|इसकी|इसके|बारे|विषय|अध्याय|टॉपिक|topic|chapter|subject|civili[sz]ation|सभ्यता)(?=$|\s)/gi;
var FILLER_SET = {};
'नोट्स नोट notes शुरू तरफ एक दीजिए दें दे चाहिए पढ़ने पढने पढ़ना पढना पढ़ाई पढाई तैयारी करनी करना है हैं के की का को से में पर और ना भाई'.split(' ').forEach(function (w) { FILLER_SET[w] = 1; FILLER_SET[nn(w)] = 1; });
var STUDY_RX_G = new RegExp(STUDY_RX.source, 'gi');
var FILLER_B = new RegExp('(^|\\s)(?:' + FILLER.source + ')', 'gi');   // whole words only ("व्यवस्था" must keep its "था")
function strip(text) { return String(text).replace(STUDY_RX_G, ' ').replace(/[?!.,।:;'"-]/g, ' ').replace(FILLER_B, ' ').replace(FILLER_B, ' ').replace(/(^|\s)[\u093E-\u094D\u0902\u0901][^\s]*/g, ' ').replace(/\s+/g, ' ').trim(); }
function vskel(t) { return t.replace(/[ीि]/g, 'ि').replace(/[ूु]/g, 'ु').replace(/्/g, '').replace(/ं/g, 'न').replace(/[ऍॅ]/g, 'े').replace(/[शष]/g, 'स').replace(/व/g, 'ब').replace(/ण/g, 'न'); }
var NAME_TOK = null;   // every name token -> its loose spelling key
function fuzzyTok(t) {
  if (t.length < 3 || /^[a-z0-9]+$/.test(t)) return null;
  if (!NAME_TOK) { NAME_TOK = {}; NAMES.forEach(function (n) { n.toks.forEach(function (x) { NAME_TOK[x] = vskel(x); }); }); }
  var k = vskel(t), best = null, bd = 9;
  for (var x in NAME_TOK) {
    if (Math.abs(x.length - t.length) > 2 || x[0] !== t[0]) continue;
    var d = NAME_TOK[x] === k ? 0 : lev(NAME_TOK[x], k);
    var lim = t.length >= 7 ? 2 : 1;
    if (d <= lim && d < bd) { bd = d; best = x; }
  }
  return best;
}
function fuzzyAll(t) {   // every other name token within the loose-spelling limit (बुद्ध -> बौद्ध too)
  if (t.length < 4 || /^[a-z0-9]+$/.test(t)) return [];
  fuzzyTok(t); var k = vskel(t), out = [], lim = t.length >= 7 ? 2 : 1;
  for (var x in NAME_TOK) { if (x === t || Math.abs(x.length - t.length) > 2 || x[0] !== t[0]) continue; if ((NAME_TOK[x] === k ? 0 : lev(NAME_TOK[x], k)) <= lim) out.push(x); }
  return out;
}
var NAME_SYN = { 'क्रांति': 'विद्रोह', 'संग्राम': 'विद्रोह', 'kranti': 'विद्रोह', 'दिल': 'हृदय' };
function matchName(text) {
  var qt = nn(text).split(' '), qs = {};
  qt.forEach(function (t) { if (NAME_SYN[t]) qt.push(NAME_SYN[t]); });
  var ex = {};
  qt.forEach(function (t) { if (!t) return; qs[t] = 1; ex[t] = 1; if (t.length >= 4 && !NAME_STOP[t] && !FILLER_SET[t]) { var f = fuzzyTok(t); if (f) qs[f] = 1; fuzzyAll(t).forEach(function (y) { qs[y] = 1; }); } });
  var best = null, RANK = { sub: 1, chapter: 2, topic: 3 };
  NAMES.forEach(function (n) {
    var hit = n.toks.filter(function (t) { return qs[t]; }).length;
    if (!hit) return;
    var ratio = hit / n.toks.length;
    var head = hit === 1 && n.level === 'topic' && qs[n.toks[0]] && n.toks[0].length >= 4;
    if (!(ratio === 1 || (hit >= 2 && (ratio >= 0.6 || n.level === 'topic' && ratio >= 0.5)) || head)) return;
    var sc = hit * 10 + (ratio === 1 ? 5 : 0) + RANK[n.level] - (head && ratio < 1 ? 6 : 0);
    if (!best || sc > best.sc) best = { n: n, sc: sc, hit: hit, exact: n.toks.filter(function (t) { return ex[t]; }).length };
  });
  return best;
}
function chapsOf(S, exam) {
  var m = {}, order = [];
  META.subs.forEach(function (s, i) {
    if (s[1] !== S || !hasData(i)) return; var c = META.chap[i];
    if (!m[c]) { m[c] = { chap: c, q: 0, asked: 0, topics: {} }; order.push(m[c]); }
    m[c].q += examQ(i, exam); m[c].asked += allAsked(i); m[c].topics[s[2]] = 1;
  });
  order.sort(function (a, b) { return b.q - a.q || b.asked - a.asked; });
  return order.map(function (c) { return { chap: c.chap, q: Math.round(c.q * 100) / 100, nTopics: Object.keys(c.topics).length }; });
}
function topicsOfChap(S, chap, exam) {
  var keep = {}; META.subs.forEach(function (s, i) { if (s[1] === S && META.chap[i] === chap) keep[s[2]] = 1; });
  return topicsOf(S, exam).filter(function (t) { return keep[t.topic]; });
}
function topicInfo(S, topic, exam, focus) {
  var subs = subsOfTopic(S, topic, exam), nF = 0, q = 0, chap = '';
  subs.forEach(function (x) { nF += (FACTS_BY_SUB[x.sub] || []).length; q += x.q; chap = META.chap[x.sub]; });
  return { kind: 'topic', S: S, sn: META.subjects[S], chap: chap, topic: topic, subs: subs, nFacts: nF, q: Math.round(q * 100) / 100, focus: focus == null ? null : focus, exam: META.exams[exam] || exam };
}
function intent(text, exam) {
  if (!NAMES) buildNames();
  var t = String(text).trim(); if (!t || t.length > 160) return null;
  var study = STUDY_RX.test(t), qw = QWORD_RX.test(t.replace(CATALOG_RX, ' '));
  var nl0 = notLive(t); if (nl0 && !/(इतिहास|history|itihas|राजव्यवस्था|polity|जीव ?विज्ञान|biology)/i.test(t)) return { kind: 'notLive', subj: nl0 };
  var m = matchName(t), subjHit = null;
  for (var S in SUBJ_EN_RX) if (SUBJ.indexOf(S) >= 0 && SUBJ_EN_RX[S].test(t)) { subjHit = S; break; }
  var rest = strip(t).split(' ').filter(function (w) { return w.length > 2 || /^[0-9]+$/.test(w); }).join(' ');
  if (/\s\+\s/.test(t) || /\s(और|aur|and|तथा|एवं|,)\s/i.test(t)) {
    var parts = /\s\+\s/.test(t) ? t.split(/\s\+\s/) : t.split(/\s(?:और|aur|and|तथा|एवं|,)\s/i), tops = [], seenT = {}, labs = [];
    parts.forEach(function (pp) { pp = strip(pp).replace(/(^|\s)(ke|ki|ka|notes?|नोट्स|के|की|का)(?=\s|$)/gi, ' ').replace(/\s+/g, ' ').trim() || pp; var mm = matchName(/[a-z]/i.test(pp) ? (hinglish(gloss(pp), true) || gloss(pp)) : pp); if (mm && mm.n.level !== 'chapter' && (mm.hit === mm.n.toks.length || mm.n.level === 'topic' && mm.hit >= 1 && nn(pp).split(' ').length <= 2)) { var tp = mm.n.level === 'topic' ? mm.n.name : mm.n.topic;
      if (mm.n.level === 'topic' && mm.hit < mm.n.toks.length) { // bare head word ("संविधान"): every topic of that subject starting with it
        var hw = mm.n.toks[0], lab = [];
        NAMES.forEach(function (x) { if (x.level === 'topic' && x.S === mm.n.S && x.toks[0] === hw && !seenT[x.name]) { seenT[x.name] = 1; tops.push({ S: x.S, topic: x.name, lab: hw }); lab.push(x.name); } });
        if (lab.length > 1) { labs.push(hw); return; }
        if (lab.length) { labs.push(lab[0]); return; }
      }
      if (!seenT[tp]) { seenT[tp] = 1; tops.push({ S: mm.n.S, topic: tp }); labs.push(tp); } } });
    if (labs.length >= 2 && tops.every(function (x) { return x.S === tops[0].S; })) {
      var keepT = {}; tops.forEach(function (x) { keepT[x.topic] = 1; });
      return { kind: 'chapter', S: tops[0].S, sn: META.subjects[tops[0].S], chap: labs.join(' + '), topics: topicsOf(tops[0].S, exam).filter(function (x) { return keepT[x.topic]; }) };
    }
  }
  if (subjHit && m && m.hit < m.n.toks.length) m = null;
  if (CATALOG_RX.test(t) && (!m || !m.exact) && !subjHit) return { kind: 'catalog', list: SUBJ.map(function (S) { return { S: S, sn: META.subjects[S], chaps: chapsOf(S, exam) }; }) };
  if (!study) {
    // a bare name typed alone: whole input is the name
    if (qw || !m && !subjHit) return null;
    if (m && /(^|\s)[a-z][0-9]{0,2}(?=\s|$)/i.test(t.replace(/^\s*(dna|rna)\b/i, ''))) return null; // 'विटामिन C का …' is a fact question, not a name
    if (m) { var left = nn(rest).split(' ').filter(function (x) { return x && m.n.toks.indexOf(x) < 0 && m.n.toks.indexOf(fuzzyTok(x)) < 0 && !NAME_STOP[x] && !FILLER_SET[x]; }); if (left.length) return null; }
    else if (rest.replace(SUBJ_EN_RX[subjHit], '').trim()) return null;
  } else if (qw && !CATALOG_RX.test(t) && !/(बारे|about|explain|समझा)/i.test(t)) {
    // "X क्या है, समझाओ"-type still a study ask; plain factual questions with a stray study word go to facts
    if (!m) return null;
  }
  if (m && (m.n.level !== 'chapter' || m.hit >= 1)) {
    var n = m.n;
    if (n.level === 'topic') return topicInfo(n.S, n.name, exam);
    if (n.level === 'sub') return topicInfo(n.S, n.topic, exam, n.sub);
    return { kind: 'chapter', S: n.S, sn: META.subjects[n.S], chap: n.name, topics: topicsOfChap(n.S, n.name, exam) };
  }
  if (subjHit) return { kind: 'subject', S: subjHit, sn: META.subjects[subjHit], chaps: chapsOf(subjHit, exam) };
  var nl = notLive(t); if (nl) return { kind: 'notLive', subj: nl };
  if (CATALOG_RX.test(t) || !rest) return { kind: 'catalog', list: SUBJ.map(function (S) { return { S: S, sn: META.subjects[S], chaps: chapsOf(S, exam) }; }) };
  // "हड़प्पा की तैयारी" -> find the sub-topic through the fact vocabulary
  var sub = findSub(rest);
  if (sub != null) return topicInfo(META.subs[sub][1], META.subs[sub][2], exam);
  return null;
}

var API = {
  intent: intent, pyqForTopic: pyqForTopic, chapsOf: chapsOf, topicsOfChap: topicsOfChap, topicInfo: topicInfo,
  ask: ask, pyqForFact: pyqForFact, pyqForSub: pyqForSub, mcqRound: mcqRound, mcqByKeys: mcqByKeys, oneLiners: oneLiners,
  topSubs: topSubs, subjectAnalysis: subjectAnalysis, topicsOf: topicsOf, subsOfTopic: subsOfTopic, findSub: findSub, subOut: subOut, factByKey: factByKey, parseCommand: parseCommand,
  _rank: rank, _gate: gate, _norm: norm, _qtok: qTokHi
};

/* ---------------- v4: PYQ exam tags (exam / stage / date / shift) + exam-wise topic mode ---------------- */
var EXG = {
  UPSI: { l: 'UP SI', u: /((up|यूपी|उत्तर प्रदेश)\s*(si|एसआई|दरोगा|दारोगा|सब.?इंस्पेक्टर))/i, f: /UPPRPB.*SI/ },
  UPC: { l: 'UP पुलिस कांस्टेबल', u: /((up|यूपी|उत्तर प्रदेश)\s*(पुलिस|police|कांस्टेबल|constable|सिपाही))/i, f: /UPPRPB.*कांस्टेबल/ },
  DAR: { l: 'बिहार दरोगा', u: /(दरोगा|दारोगा|daroga|darogha|sub.?inspector|सब.?इंस्पेक्टर|अवर निरीक्षक|bpssc)/i, f: /बिहार पुलिस दरोगा/ },
  GD: { l: 'SSC GD', u: /((^|\s)gd(\s|$)|जीडी)/i, f: /SSC GD/ },
  CPO: { l: 'SSC CPO', u: /((^|\s)cpo(\s|$)|सीपीओ)/i, f: /SSC CPO/ },
  CGL1: { l: 'SSC CGL', u: /(cgl|सीजीएल)/i, f: /SSC CGL/ },
  CHSL: { l: 'SSC CHSL', u: /(chsl|सीएचएसएल)/i, f: /SSC CHSL/ },
  MTS: { l: 'SSC MTS', u: /((^|\s)mts(\s|$)|एमटीएस)/i, f: /SSC MTS/ },
  CH: { l: 'SSC CHSL/MTS', u: null, f: /SSC (CHSL|MTS)/ },
  NT1: { l: 'RRB NTPC', u: /(ntpc|एनटीपीसी)/i, f: /RRB NTPC/ },
  GRD: { l: 'RRB Group-D', u: /(group.?d(\s|$)|ग्रुप.?डी|ग्रुप.?d)/i, f: /RRB Group-D/ },
  RPF: { l: 'RPF', u: /((^|\s)rpf(\s|$)|आरपीएफ)/i, f: /RPF/ },
  UPSC: { l: 'UPSC', u: /((^|\s)upsc|यूपीएससी|सिविल सेवा|(^|\s)ias(\s|$)|आईएएस)/i, f: /^UPSC/ },
  UPPSC: { l: 'UPPSC', u: /(uppsc|uppcs|यूपीपीएससी|यूपीपीसीएस)/i, f: /^UPPSC/ },
  BPSC: { l: 'BPSC', u: /(bpsc|बीपीएससी)/i, f: /^BPSC (विविध|प्राथमिक)/ },
  BSSC: { l: 'BSSC', u: /(bssc|बीएसएससी|\bldc\b|एलडीसी|सचिवालय सहायक)/i, f: /^BSSC/ },
  SIP: { l: 'बिहार सिपाही', u: /(सिपाही|sipahi|siphai|sipai|csbc|बिहार पुलिस|bihar police|constable|कांस्टेबल)/i, f: /बिहार पुलिस सिपाही/ }
};
var EXG_ORDER = ['UPSI', 'UPC', 'DAR', 'GD', 'CPO', 'CGL1', 'CHSL', 'MTS', 'NT1', 'GRD', 'RPF', 'UPSC', 'UPPSC', 'BPSC', 'BSSC', 'SIP'];
var FAMC = {};
var TRC = { CHSL: 'CH' };  // trend-file code for an exam code
function famIs(fi, code) {
  var g = EXG[code]; if (!g || !META.fam || !META.fam[fi]) return false;
  var k = code + ':' + fi; if (FAMC[k] === undefined) FAMC[k] = g.f.test(META.fam[fi][0]); return FAMC[k];
}
function parseExam(t) {
  t = String(t || '');
  for (var i = 0; i < EXG_ORDER.length; i++) { var g = EXG[EXG_ORDER[i]]; if (g.u && g.u.test(t)) return EXG_ORDER[i]; }
  return null;
}
function tagsOut(arr, exam) {
  if (!Array.isArray(arr) || !META.fam) return [];
  var out = arr.map(function (e) {
    var f = META.fam[e[0]] || ['', ''], n = f[1];
    var full = n + (e[1] ? ' (' + e[1] + ')' : '') + (e[2] ? ' · ' + e[2] : (e[4] ? ' · ' + e[4] : '')) + (e[3] ? ' · पाली ' + e[3] : '');
    return { fi: e[0], n: n, y: e[4] || '', st: e[1] || '', d: e[2] || '', sh: e[3] || '', full: full, chip: n + (e[4] ? ' ' + e[4] : '') };
  });
  return exam ? sortMine(out, exam) : out;
}
function sortMine(tags, exam) {
  var a = [], b = [];
  tags.forEach(function (t) { (famIs(t.fi, exam) ? a : b).push(t); });
  return a.concat(b);
}
function pyqSortKey(S, i) {
  var q = PYQ[S][i], e = (q[10] || [])[0]; if (!e) return (q[6] || '0000') + '0000';
  var d = (e[2] || '').split('.'); return (e[4] || '0000') + (d.length === 3 ? d[1] + d[0] : '0000');
}
function isMine(S, i, exam) { var q = PYQ[S][i]; return !!exam && Array.isArray(q[10]) && q[10].some(function (e) { return famIs(e[0], exam); }); }
function pyqsForFacts(keys, exam, n) {
  var seen = {}, all = [];
  keys.forEach(function (key) {
    var S = key.split(':')[0];
    (PYQ_BY_FACT[key] || []).forEach(function (i) { var k = S + ':' + i; if (!seen[k]) { seen[k] = 1; all.push([S, i]); } });
  });
  all.sort(function (a, b) {
    var ma = isMine(a[0], a[1], exam) ? 1 : 0, mb = isMine(b[0], b[1], exam) ? 1 : 0;
    if (ma !== mb) return mb - ma;
    var oa = PYQ[a[0]][a[1]][3].length ? 1 : 0, ob = PYQ[b[0]][b[1]][3].length ? 1 : 0;
    if (oa !== ob) return ob - oa;
    return pyqSortKey(b[0], b[1]) < pyqSortKey(a[0], a[1]) ? -1 : 1;
  });
  return { total: all.length, list: all.slice(0, n || 12).map(function (x) { var o = pyqOut(x[0], x[1]); o.exams = sortMine(o.exams, exam); o.mine = isMine(x[0], x[1], exam); return o; }) };
}
var EXAM_FILL = /(^|\s)(परीक्षा|परिक्षा|exam|पेपर|paper|में|me|mein|mai|से|se|पर|par|के|ke|की|ki|का|ka|को|ko|क्या|kya|kia|पूछा|पूछे|पूछी|पूछे गए|puchha|pucha|puche|puchhe|गया|गए|गई|gaya|gaye|gye|प्रश्न|प्रश्नों|सवाल|सवालों|sawal|swal|question|questions|prashn|prashna|prasn|prashno|pyq|पीवाईक्यू|पिछले|पिछली|pichhle|सारे|सभी|सब|sab|sare|दिखाओ|दिखाइए|दिखाएँ|दिखा|बताओ|बताइए|बताएँ|batao|bataiye|dikhao|dikhaiye|आया|आए|आये|आयी|aaya|aaye|aya|aye|कौन|कौन-कौन|kaun|वाले|wale|बिहार|bihar|पुलिस|police|ssc|rrb|एसएससी|आरआरबी|कितने|kitne|कितनी|अब|तक|tak|hai|है|हैं|थे|था|और|aur|चाहिए|chahiye|मुझे|mujhe|विषय|टॉपिक|topic|से संबंधित|संबंधित|related|ने|ne|बार|bar)(?=\s|$)/gi;
function examTopic(text, myExam) {
  var ex = parseExam(text);
  if (!ex && /(railway|रेलवे|(^|\s)rrb(\s|$)|आरआरबी)/i.test(text) && /(प्रश्न|सवाल|पूछ|pyq|question|sawal|prashn|तैयारी|taiyari|tayari)/i.test(text))
    return { kind: 'choose', text: text, options: [['RRB NTPC', 'NTPC'], ['RRB Group-D', 'Group D']] };
  if (!ex) return null;
  var ASKW = /(प्रश्न|सवाल|पूछ|pyq|question|sawal|swal|puch|prashn|prasn|पेपर|paper|mcq|एमसीक्यू)/i;
  var STUDYW = /(तैयारी|तयारी|त्यारी|नोट्स|पढ़|पढा|पढ़ा|padh|notes|taiyari|tayari|taiyaari|tyari|teyari|tayyari|taiyyari|tiyari|शुरू|shuru|start)/i;
  if (!ASKW.test(text) && STUDYW.test(text)) {
    // "दरोगा की तैयारी": the exam alone, no topic -> this exam's most-asked topics (not a random topic)
    var r0 = String(text).replace(EXG[ex].u, ' ').replace(new RegExp(STUDYW.source, 'gi'), ' ').replace(/[?!.,।:;'"()\-]/g, ' ');
    for (var k0 = 0; k0 < 3; k0++) r0 = r0.replace(EXAM_FILL, ' ');
    r0 = r0.replace(/(^|\s)(करनी|करना|karni|karna|kar|करो|karo|कराओ|karao|लिए|liye|lie|wali|वाली|hai|है|हैं|chahiye|चाहिए|do|दो|dijiye|दीजिए|कैसे|kaise|kese|kaisa|kaise|kayse|करूँ|करूं|करू|karu|karun|karoon|kru|krun|kre|kren|krna|krni|karne|करें|करे|kare|karen|कहाँ|कहां|kahan|kaha|से|se|शुरू|shuru|suru|start|बताओ|बताइए|batao|bataiye|अपनी|अपना|apni|apna|मैं|main|mai|कौन|kaun|सा|sa|सी|si|किस|kis|तरह|tarah|अच्छी|achhi|acchi|best)(?=\s|$)/gi, ' ').replace(/\s+/g, ' ').trim();
    if (!r0) {
      var tc = TRC[ex] || ex, tops = [];
      SUBJ.forEach(function (S) { topicsOf(S, tc).forEach(function (t) { if (t.q > 0) tops.push({ S: S, sn: META.subjects[S], topic: t.topic, q: t.q }); }); });
      tops.sort(function (a, b) { return b.q - a.q; });
      return { kind: 'examPrep', code: ex, exam: EXG[ex].l, topics: tops.slice(0, 8) };
    }
  }
  if (!ASKW.test(text) && /(कहाँ|कहां|कब(?![\u0900-\u097F])|किसने|कौन|क्या है|क्या था|कितन|किस |किसक|kahan|kahaan|(^|\s)kab(\s|$)|kisne|kaun|kitne|\?|तैयारी|नोट्स|पढ़|पढा|padh|notes|taiyari|tayari|वन-लाइनर|oneliner|one-liner|भर्ती|vacancy|सिलेबस|syllabus|फॉर्म|form)/i.test(text)) return null;
  var rest = String(text).replace(EXG[ex].u, ' ').replace(/[?!.,।:;'"()\-]/g, ' ');
  for (var k = 0; k < 3; k++) rest = rest.replace(EXAM_FILL, ' ');
  rest = rest.replace(/\s+/g, ' ').trim();
  if (!rest) return ASKW.test(text) ? { kind: 'examOnly', code: ex, exam: EXG[ex].l } : null;
  var tx = rest;
  if (isLatinQuery(rest)) {
    var g = gloss(rest);
    tx = hinglish(g, true) || hinglish(g) || g;
    // still roman? read word by word (known words first), never show a raw roman word as the topic
    if (/[a-z]{3,}/i.test(tx)) tx = tx.split(' ').map(function (w) { return /^[a-z]+$/i.test(w) ? (HG_FN[w.toLowerCase()] || hinglish(w) || hinglish(w, true) || w) : w; }).join(' ');
  }
  if (!NAMES) buildNames();
  tx = tx.replace(/(^|\s)([a-z]{2,4})(?=\s|$)/g, function (m0, a, w) { return KEEP_LATIN.test(w) ? a + w.toUpperCase() : m0; });
  var mm = matchName(tx), subs = [], label = '';
  var lk = notLive0(isLatinQuery(rest) ? rest : tx) || notLive0(tx);
  if (lk && !(mm && mm.hit >= 2)) return { kind: 'locked', code: ex, exam: EXG[ex].l, subj: lk };
  if (mm && (mm.hit >= 2 || mm.hit === mm.n.toks.length)) {
    var n = mm.n; label = n.name;
    META.subs.forEach(function (s, i) {
      if (s[1] !== n.S) return;
      if (n.level === 'sub' ? i === n.sub : n.level === 'topic' ? s[2] === n.name : META.chap[i] === n.name) subs.push(i);
    });
  }
  var pool = [];
  if (subs.length) subs.forEach(function (s) { (PYQ_BY_SUB[s] || []).forEach(function (x) { pool.push(x); }); });
  else {
    // free term (e.g. "बुद्ध"): every question of the bank whose text or fact sentence holds all the words
    var qt = tokHi(tx).filter(function (t) { return t.length > 1; }); if (!qt.length) return { kind: 'examOnly', code: ex, exam: EXG[ex].l };
    label = tx;
    SUBJ.forEach(function (S) {
      (PYQ[S] || []).forEach(function (q, i) {
        if (q[11]) return;
        var hay = ' ' + tokHi(q[2] + ' ' + q[9] + ' ' + (q[3] || []).join(' ') + ' ' + (typeof q[4] === 'string' ? q[4] : '')).join(' ') + ' ';
        if (qt.every(function (t) { return hay.indexOf(' ' + t) >= 0; })) pool.push([S, i]);
      });
    });
    var cnt = {}; pool.forEach(function (x) { var s = PYQ[x[0]][x[1]][0]; cnt[s] = (cnt[s] || 0) + 1; });
    subs = Object.keys(cnt).sort(function (a, b) { return cnt[b] - cnt[a]; }).slice(0, 3).map(Number);
  }
  var mine = pool.filter(function (x) { return isMine(x[0], x[1], ex); });
  mine.sort(function (a, b) { return pyqSortKey(b[0], b[1]) < pyqSortKey(a[0], a[1]) ? -1 : 1; });
  var years = {};
  mine.forEach(function (x) { PYQ[x[0]][x[1]][10].forEach(function (e) { if (famIs(e[0], ex) && e[4]) years[e[4]] = (years[e[4]] || 0) + 1; }); });
  return {
    kind: 'examTopic', code: ex, exam: EXG[ex].l, topic: label, subs: subs, total: mine.length, others: pool.length - mine.length, years: years,
    trend: subs.length ? trendOut(subs[0], ex) : null,
    list: mine.slice(0, 40).map(function (x) { var o = pyqOut(x[0], x[1]); o.exams = sortMine(o.exams, ex); return o; })
  };
}
// "आगामी परीक्षा के संभावित प्रश्न": analysis of the bank, not a guess by AI —
// facts of these sub-topics asked again and again in other exams but not yet in this one, then the ones this exam repeats
function likely(subs, ex, n) {
  var cand = [];
  many(subs).forEach(function (s) {
    (FACTS_BY_SUB[s] || []).forEach(function (x) {
      var row = FACTS[x[0]][x[1]], tg = row[8] || []; if (!tg.length) return;
      var inEx = tg.filter(function (e) { return famIs(e[0], ex); }).length, other = tg.length - inEx;
      var score = inEx ? 1 + inEx * 0.5 + other * 0.2 : other >= 2 ? 3 + other : 0;
      if (score) cand.push({ S: x[0], r: x[1], score: score, inEx: inEx, other: other });
    });
  });
  cand.sort(function (a, b) { return b.score - a.score; });
  var sig = {}, kept = [];
  cand = cand.filter(function (c) {
    var t = FACTS[c.S][c.r][8].map(function (e) { return e.join(','); }).join('|'); if (sig[t]) return false;
    var tk = {}; tokHi(FACTS[c.S][c.r][1]).forEach(function (w) { tk[w] = 1; });
    var dup = kept.some(function (o) { var a = 0, n = 0; for (var w in tk) { n++; if (o[w]) a++; } var u = n + Object.keys(o).length - a; return u && a / u >= 0.5; });
    if (dup) return false; sig[t] = 1; kept.push(tk); return true;
  });
  var ol = cand.slice(0, n || 8).map(function (c) { var f = factOut(c.S, c.r); f.tags = sortMine(f.tags, ex); f.inEx = c.inEx; f.other = c.other; return f; });
  var mcq = [], seen = {};
  cand.forEach(function (c) {
    if (mcq.length >= 5) return;
    (PYQ_BY_FACT[c.S + ':' + c.r] || []).some(function (i) {
      var q = PYQ[c.S][i]; if (!q[3] || q[3].length !== 4 || seen[c.S + ':' + i]) return false;
      seen[c.S + ':' + i] = 1; mcq.push(pyqOut(c.S, i)); return true;
    });
  });
  return { exam: EXG[ex] ? EXG[ex].l : ex, oneliners: ol, mcq: mcq, nCand: cand.length };
}

/* ---------------- loading ---------------- */
function setData(meta, facts, pyq) { META = meta; FACTS = facts; PYQ = pyq; build(); }

function loadAll(base, onProgress) {
  var files = ['meta.json'];
  SUBJ.forEach(function (S) { files.push('facts_' + S + '.json', 'pyq_' + S + '.json'); });
  var sizes = {}, got = {}, done = 0;
  function report() {
    var tot = 0, have = 0, known = 0;
    files.forEach(function (f) { if (sizes[f]) { known++; tot += sizes[f]; have += got[f] || 0; } });
    var pct = known === files.length && tot ? have / tot : done / files.length;
    onProgress(Math.min(99, Math.round(pct * 100)));
  }
  return Promise.all(files.map(function (f) {
    return fetch(base + f).then(function (res) {
      if (!res.ok) throw new Error('HTTP ' + res.status + ' ' + f);
      sizes[f] = +res.headers.get('content-length') || 0;
      if (!res.body || !res.body.getReader) return res.text();
      var reader = res.body.getReader(), chunks = [], dec = new TextDecoder();
      var parts = [];
      function pump() {
        return reader.read().then(function (r) {
          if (r.done) { parts.push(dec.decode()); return parts.join(''); }
          got[f] = (got[f] || 0) + r.value.length; parts.push(dec.decode(r.value, { stream: true })); report();
          return pump();
        });
      }
      return pump();
    }).then(function (txt) { done++; report(); return [f, JSON.parse(txt)]; });
  })).then(function (pairs) {
    var m = {}; pairs.forEach(function (p) { m[p[0]] = p[1]; });
    var facts = {}, pyq = {};
    SUBJ.forEach(function (S) { facts[S] = m['facts_' + S + '.json']; pyq[S] = m['pyq_' + S + '.json']; });
    setData(m['meta.json'], facts, pyq);
  });
}



var GLOSS = [
  [/\bindus valley( civili[sz]ation)?\b/g, 'सिंधु घाटी सभ्यता'], [/\bharappan?( civili[sz]ation)?\b/g, 'हड़प्पा सभ्यता'], [/\bmughal empire\b/g, 'मुगल साम्राज्य'], [/\bmaurya(n)? empire\b/g, 'मौर्य साम्राज्य'], [/\bgupta (empire|period|age)\b/g, 'गुप्त साम्राज्य'],
  [/\bfundamental rights?\b/g, 'मौलिक अधिकार'], [/\bfundamental duties\b/g, 'मौलिक कर्तव्य'], [/\bdirective principles?\b/g, 'नीति-निदेशक तत्व'], [/\bpreamble\b/g, 'प्रस्तावना'], [/\bconstitution\b/g, 'संविधान'], [/\bparliament\b/g, 'संसद'], [/\bpresident\b/g, 'राष्ट्रपति'], [/\bprime minister\b/g, 'प्रधानमंत्री'], [/\bgovernor\b/g, 'राज्यपाल'], [/\bsupreme court\b/g, 'सर्वोच्च न्यायालय'], [/\bhigh court\b/g, 'उच्च न्यायालय'], [/\bpanchayat(i raj)?\b/g, 'पंचायती राज'], [/\bemergency\b/g, 'आपातकाल'],
  [/\bfingerprinting\b/g, 'फिंगरप्रिंटिंग'], [/\bblood groups?\b/g, 'रक्त समूह'], [/\bblood\b/g, 'रक्त'], [/\bheart\b/g, 'हृदय'], [/\btaj ?mahal\b/g, 'ताजमहल'], [/\bakbar-?nama\b/g, 'अकबरनामा'], [/\bdin-?[ei]-?ilahi\b/g, 'दीन-ए-इलाही'], [/\bain-?[ei]-?akbari\b/g, 'आइन-ए-अकबरी'], [/\bbabur-?nama\b/g, 'बाबरनामा'], [/\bhumayun-?nama\b/g, 'हुमायूँनामा'], [/\barticles?\b/g, 'अनुच्छेद'], [/\bparts?\b/g, 'भाग'], [/\bschedules?\b/g, 'अनुसूची'], [/\banuchhed\b/g, 'अनुच्छेद'], [/\banuched\b/g, 'अनुच्छेद'], [/ताज महल/g, 'ताजमहल'], [/\bcells?\b/g, 'कोशिका'], [/\bphotosynthesis\b/g, 'प्रकाश संश्लेषण'], [/\bdigestive system\b/g, 'पाचन तंत्र'], [/\bdigestion\b/g, 'पाचन'], [/\bvitamins?\b/g, 'विटामिन'], [/\bproteins?\b/g, 'प्रोटीन'], [/\bkidneys?\b/g, 'वृक्क'], [/\bbrain\b/g, 'मस्तिष्क'], [/\bhormones?\b/g, 'हार्मोन'], [/\bdiseases?\b/g, 'रोग'], [/\bgenetics\b/g, 'आनुवंशिकी'], [/\bhuman body\b/g, 'मानव शरीर'], [/\bnervous system\b/g, 'तंत्रिका तंत्र'], [/\brespiration\b/g, 'श्वसन'],
  [/\bancient india\b/g, 'प्राचीन भारत'], [/\bmedieval india\b/g, 'मध्यकालीन भारत'], [/\bmodern india\b/g, 'आधुनिक भारत'], [/\bfreedom (struggle|movement)\b/g, 'राष्ट्रीय आंदोलन'], [/\bnational movement\b/g, 'राष्ट्रीय आंदोलन'], [/\bworld history\b/g, 'विश्व इतिहास'], [/\bbuddhism\b/g, 'बौद्ध धर्म'], [/\bjainism\b/g, 'जैन धर्म'], [/\brevolt of 1857\b/g, '1857 का विद्रोह'],
  [/\bhistory\b/g, 'इतिहास'], [/\bpolity\b/g, 'राजव्यवस्था'], [/\bbiology\b/g, 'जीव विज्ञान'], [/\bgeography\b/g, 'भूगोल'], [/\bphysics\b/g, 'भौतिक'], [/\bchemistry\b/g, 'रसायन'], [/\bmaths?\b/g, 'गणित'], [/\beconomics\b/g, 'अर्थशास्त्र'],
  [/\b(give me|i want|i need|please|teach me|explain|tell me about|study|prepare|learn)\b/g, ' तैयारी ']
];
function gloss(t) { var o = String(t).toLowerCase(); GLOSS.forEach(function (g) { o = o.replace(g[0], g[1]); }); return o.replace(/\s+/g, ' ').trim(); }
var KEEP_LATIN = /^(dna|rna|atp|rbc|wbc|aids|hiv|bcg|ipc|crpc|cag|upsc|ssc|mcq|pyq|rh|ph|abo)$/i;
/* ---------------- Hinglish (roman Hindi) → Devanagari ----------------
   "mujhe sindhu ghati ki taiyari karni hai" → "मुझे सिंधु घाटी की तैयारी करनी है"
   Each roman word is matched to a real word of our own bank vocabulary by its consonant skeleton,
   ties broken by vowel-aware edit distance and frequency. No outside service. */
var HG_FN = { nahi:'नहीं', nahin:'नहीं', nhi:'नहीं', acha:'अच्छा', achha:'अच्छा', accha:'अच्छा', thik:'ठीक', theek:'ठीक', haan:'हाँ', yah:'यह', ye:'यह', yeh:'यह', start:'शुरू', open:'खोलो', kholo:'खोलो', kholiye:'खोलिए', khol:'खोलो', karo:'करो', wala:'वाला', wali:'वाली', wale:'वाले', khoji:'खोजी', khoja:'खोजा', khoj:'खोज', aur:'और', notes:'नोट्स', note:'नोट्स', nots:'नोट्स', padhne:'पढ़ने', padhni:'पढ़नी', padhenge:'पढ़ेंगे', parhne:'पढ़ने', deejiye:'दीजिए', dijiye:'दीजिए', dijie:'दीजिए', dijie:'दीजिए', dena:'देना', de:'दे', den:'दें', chahie:'चाहिए', chaiye:'चाहिए', chahiye:'चाहिए', shuru:'शुरू', suru:'शुरू', taraf:'तरफ', ek:'एक', sab:'सब', saare:'सारे', sare:'सारे', pura:'पूरा', poora:'पूरा', topic:'टॉपिक', topics:'टॉपिक', chapter:'अध्याय', subject:'विषय', vishay:'विषय', adhyay:'अध्याय', bhai:'भाई', sir:'सर', please:'कृपया', plz:'कृपया', pls:'कृपया', na:'ना', bhi:'भी', abhi:'अभी', aaj:'आज', kal:'कल', mughal:'मुगल', mugal:'मुगल', sabhyta:'सभ्यता', sabhyata:'सभ्यता', sabhayata:'सभ्यता', hai:'है', hain:'हैं', he:'है', h:'है', tha:'था', thi:'थी', the:'थे', ka:'का', ki:'की', ke:'के', ko:'को', se:'से', me:'में', mein:'में', mai:'में', main:'में', mei:'में', par:'पर', pe:'पर', aur:'और', ya:'या', kya:'क्या', kia:'क्या', kaun:'कौन', kon:'कौन', koun:'कौन', kisne:'किसने', kisane:'किसने', kab:'कब', kahan:'कहाँ', kaha:'कहाँ', kaise:'कैसे', kese:'कैसे', kyon:'क्यों', kyu:'क्यों', kyun:'क्यों', kitne:'कितने', kitna:'कितना', kitni:'कितनी', kis:'किस', kise:'किसे', kisko:'किसको', kiska:'किसका', kiski:'किसकी', kiske:'किसके', mujhe:'मुझे', muje:'मुझे', mujhko:'मुझे', hume:'हमें', hamein:'हमें', mera:'मेरा', meri:'मेरी', aap:'आप', ap:'आप', tum:'तुम', taiyari:'तैयारी', tayari:'तैयारी', taiyaari:'तैयारी', tayyari:'तैयारी', karni:'करनी', karna:'करना', karo:'करो', karwao:'करवाओ', karvao:'करवाओ', karao:'कराओ', karaiye:'कराइए', padhna:'पढ़ना', padhao:'पढ़ाओ', padhaiye:'पढ़ाइए', padhai:'पढ़ाई', parhna:'पढ़ना', samjhao:'समझाओ', samjhaiye:'समझाइए', samjhana:'समझाना', sikhao:'सिखाओ', batao:'बताओ', bataiye:'बताइए', bataye:'बताएँ', bata:'बता', do:'दो', dijiye:'दीजिए', hota:'होता', hoti:'होती', hote:'होते', hua:'हुआ', hui:'हुई', huye:'हुए', hue:'हुए', gaya:'गया', gayi:'गई', gaye:'गए', kiya:'किया', kiye:'किए', ki_:'की', bare:'बारे', baare:'बारे', sakte:'सकते', sakta:'सकता', chahiye:'चाहिए', chahta:'चाहता', wala:'वाला', wali:'वाली', vala:'वाला', yudh:'युद्ध', yuddh:'युद्ध', itihas:'इतिहास', itihaas:'इतिहास', rajvyavastha:'राजव्यवस्था', rajniti:'राजनीति', jeev:'जीव', jiv:'जीव', vigyan:'विज्ञान', vigyaan:'विज्ञान', prachin:'प्राचीन', pracheen:'प्राचीन', madhyakalin:'मध्यकालीन', adhunik:'आधुनिक', bharat:'भारत', sabse:'सबसे', pehla:'पहला', pahla:'पहला', pahle:'पहले', pehle:'पहले', naam:'नाम', nam:'नाम', mcq:'mcq', pyq:'pyq', oneliner:'वन-लाइनर', 'one-liner':'वन-लाइनर' };
var HG_MARK = /(^|\s)(notes?|deejiye|dijiye|chahiye|chahie|shuru|ek taraf|hai|hain|ka|ki|ke|ko|se|mein|kya|kaun|kon|kisne|kab|kahan|kaise|kyon|kyu|kitne|kitna|mujhe|muje|taiyari|tayari|karni|karna|padh\w*|samjha\w*|sikha\w*|bata\w*|hota|hoti|hua|tha|thi|kiya|chahiye|sakte|wala|wali|aur)(?=\s|$)/;
var HG_VOC = null; // skeleton -> [[word, full, freq]]
var HG_CONS = { 'क':'k','ख':'k','ग':'g','घ':'g','च':'c','छ':'c','ज':'j','झ':'j','ञ':'n','ट':'t','ठ':'t','ड':'d','ढ':'d','ण':'n','त':'t','थ':'t','द':'d','ध':'d','न':'n','प':'p','फ':'p','ब':'b','भ':'b','म':'m','य':'y','र':'r','ल':'l','व':'v','श':'s','ष':'s','स':'s','ह':'h','ळ':'l' };
var HG_CONS_F = { 'ख':'kh','घ':'gh','छ':'ch','झ':'jh','ठ':'th','ढ':'dh','थ':'th','ध':'dh','फ':'ph','भ':'bh','श':'sh','ष':'sh','च':'ch' };
var HG_VOW = { 'ा':'a','ि':'i','ी':'i','ु':'u','ू':'u','ृ':'ri','े':'e','ै':'ai','ो':'o','ौ':'au','ं':'n','ः':'h','अ':'a','आ':'a','इ':'i','ई':'i','उ':'u','ऊ':'u','ऋ':'ri','ए':'e','ऐ':'ai','ओ':'o','औ':'au' };
function hgDev(w) { // -> [skeleton, fuller roman]
  var sk = '', fu = '';
  w = w.replace(/\u093C/g, '');
  for (var i = 0; i < w.length; i++) {
    var c = w[i], nx = w[i + 1];
    if (HG_CONS[c]) {
      var r = HG_CONS[c];
      if ((c === 'ड' || c === 'ढ') && i > 0 && /[\u093E-\u094C]/.test(w[i - 1])) r = 'r'; // ड़/ढ़ in the middle sound like r
      sk += r; fu += HG_CONS_F[c] || r;
      if (nx !== '\u094D' && !(nx && /[\u093E-\u094C]/.test(nx)) && (i < w.length - 1 || w[i - 1] === '\u094D')) fu += 'a';
    } else if (c === 'ं' || c === 'ँ') { sk += 'n'; fu += 'n'; }
    else if (HG_VOW[c]) fu += HG_VOW[c];
  }
  return [sk.replace(/(.)\1+/g, '$1'), fu];
}
function hgRom(w) {
  var f = w.toLowerCase().replace(/aa/g, 'a').replace(/ee/g, 'i').replace(/oo/g, 'u').replace(/w/g, 'v').replace(/z/g, 'j').replace(/q/g, 'k').replace(/x/g, 'ks').replace(/f/g, 'ph').replace(/yy/g, 'y').replace(/c(?=[iey])/g, 's').replace(/c(?!h)/g, 'k');
  var s = f.replace(/sh/g, 's').replace(/ch/g, 'c').replace(/([kgjtdpb])h/g, '$1').replace(/c/g, 'c').replace(/[aeiou]/g, '').replace(/(.)\1+/g, '$1');
  return [s, f];
}
function lev(a, b) {
  var m = a.length, n = b.length, d = []; for (var i = 0; i <= m; i++) { d[i] = [i]; }
  for (var j = 1; j <= n; j++) d[0][j] = j;
  for (i = 1; i <= m; i++) for (j = 1; j <= n; j++) d[i][j] = Math.min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
  return d[m][n];
}
function hgBuild() {
  var freq = {};
  function addText(t, w8) { norm(t).split(' ').forEach(function (w) { if (w && /[\u0900-\u097F]/.test(w) && w.length > 1) freq[w] = (freq[w] || 0) + w8; }); }
  SUBJ.forEach(function (S) { (FACTS[S] || []).forEach(function (r) { addText(r[1], 1); }); });
  META.subs.forEach(function (s, i) { addText(s[2] + ' ' + s[3] + ' ' + ((META.chap || [])[i] || ''), 30); });
  HG_VOC = {};
  for (var w in freq) {
    var vs = [w];
    if (/[डढ]/.test(w)) vs.push(w.replace(/[डढ]/g, 'र'));        // ड़/ढ़ (nukta stripped by norm) are typed as r
    if (/ं/.test(w)) vs.push(w.replace(/ं(?=[पफबभमव])/g, 'म'));   // संविधान → samvidhan
    var seen = {};
    vs.forEach(function (v) { var k = hgDev(v); if (!k[0] || seen[k[0]]) return; seen[k[0]] = 1; (HG_VOC[k[0]] = HG_VOC[k[0]] || []).push([w, k[1], freq[w]]); });
  }
}
function hinglish(text, force) {
  if (!/[a-z]{2}/i.test(text)) return null;
  var t = String(text).toLowerCase().replace(/[^a-z0-9\u0900-\u097F\s-]/g, ' ').replace(/\s+/g, ' ').trim();
  if (!force && !HG_MARK.test(t)) return null;          // looks like English, leave it to the English path
  if (!HG_VOC) hgBuild();
  var out = [], hit = 0, n = 0;
  t.split(' ').forEach(function (w) {
    if (!w) return;
    if (/[\u0900-\u097F]/.test(w)) { out.push(w); return; }
    if (KEEP_LATIN.test(w)) { out.push(w.toUpperCase()); return; }
    if (HG_FN[w]) { out.push(HG_FN[w]); return; }
    if (/^[0-9]+$/.test(w) || w.length < 2) { out.push(w); return; }
    n++;
    var r = hgRom(w), C = HG_VOC[r[0]] || [], best = null, bs = 1e9;
    C.forEach(function (c) { var s = lev(c[1], r[1]) - Math.min(2, Math.log(1 + c[2]) / 4); if (s < bs) { bs = s; best = c[0]; } });
    if (best && bs <= (force ? Math.max(1.2, r[1].length * 0.25) : Math.max(2, r[1].length * 0.45))) { out.push(best); hit++; } else out.push(w);
  });
  if (force) return n && hit === n ? out.join(' ') : null;
  return n && hit / n >= 0.5 ? out.join(' ') : (n === 0 ? out.join(' ') : null);
}
function hgWrap(fn, useGloss) { return function () { var a = Array.prototype.slice.call(arguments); if (useGloss && typeof a[0] === 'string' && /[a-z]/i.test(a[0])) { var g = gloss(a[0]); if (g !== a[0].toLowerCase()) a[0] = g; } if (!useGloss && typeof a[0] === 'string' && HG_MARK.test(a[0].toLowerCase())) { var g2 = gloss(a[0]); if (g2 !== a[0].toLowerCase()) a[0] = g2; } var h = typeof a[0] === 'string' ? hinglish(a[0]) : null; if (h) a[0] = h; var r = fn.apply(null, a); if (h && r && typeof r === 'object') r.hinglish = h; return r; }; }
['ask', 'intent', 'parseCommand', 'findSub'].forEach(function (k) { if (API[k]) API[k] = hgWrap(API[k], k !== 'ask'); });
(function () { var it = API.intent;
  var LIVE = [['इतिहास', /(इतिहास|history|itihas|itihaas)/gi], ['राजव्यवस्था', /(राजव्यवस्था|polity|rajvyavastha|rajvyavasta)/gi], ['जीव विज्ञान', /(जीव ?विज्ञान|biology|jeev ?vigyan|jiv ?vigyan)/gi]];
  API.intent = function (t, ex) {
    // "sab kuch padhna hai", "kuch bhi padha do", "shuru karo", "kahan se shuru karu" -> all open subjects
    if (typeof t === 'string' && /^\s*((mujhe|muje|मुझे|hame|hamein|हमें)\s+)?((sab\s*kuch|sabkuch|sab|saara|sara|सब\s*कुछ|सब|सारा|kuch\s*bhi|कुछ\s*भी|shuru\s*se|शुरू\s*से|starting\s*se)\s+)?(padhna|padhni|padhao|padhaiye|padha\s*do|padhai|पढ़ना|पढ़नी|पढ़ाओ|पढ़ाइए|पढ़ा\s*दो|पढ़ाई|shuru|शुरू|start)(\s+(hai|karo|kariye|karna|karni|है|करो|करिए|करना|करनी|kare|karein|karen|करें|do|दो|kijiye|कीजिए))*\s*[?!.।]*\s*$|^\s*(kahan|kaha|कहाँ|कहां)\s+se\s+(shuru|start|शुरू)|^\s*कहाँ\s+से\s+शुरू/i.test(t)) {
      if (!NAMES) buildNames();
      return { kind: 'catalog', list: SUBJ.map(function (S) { return { S: S, sn: META.subjects[S], chaps: chapsOf(S, ex) }; }) };
    }
    if (typeof t === 'string') { var ng = /^(.*?)(?:^|\s)(nahi|nahin|nhi|नहीं|नही)\s*[,،]?\s+(.+)$/i.exec(t); if (ng && /(padh|पढ़|पढ|taiyari|tayari|तैयारी|notes?|नोट्स|mcq|samjha|समझा|sikha|सिखा)/i.test(ng[3])) return API.intent(ng[3], ex); }
    if (typeof t === 'string' && /(^|\s)(kisne|kisane|kab|kaun|kon|किसने|कब|कौन|किसके)(\s|$)/i.test(t) && !/(notes?|नोट्स|padh|पढ़|taiyari|tayari|तैयारी|samjha|समझा|mcq|pyq)/i.test(t)) return null;
    // one locked + one open subject ("bharat ka bhugol aur itihas"): open subject's menu, with the lock line
    if (typeof t === 'string' && notLive0(t)) {
      var live = null, rest = t; LIVE.forEach(function (L) { L[1].lastIndex = 0; if (L[1].test(t)) { live = live || L[0]; } L[1].lastIndex = 0; rest = rest.replace(L[1], ' '); });
      if (live && lockOnly(rest)) { var I0 = it(live + ' की तैयारी', ex); if (I0 && I0.kind === 'subject') { I0.locked = notLive0(rest); return I0; } }
    }
    return it0.apply(null, arguments);
  };
  var it0 = function (t) { if (typeof t === 'string' && !/[\u0900-\u097F]/.test(t)) { var nl = notLive(t); if (nl && !/(history|itihas|polity|biology|jeev|jiv)/i.test(t)) return { kind: 'notLive', subj: nl }; } return it.apply(null, arguments); }; var pc = API.parseCommand; API.parseCommand = function (t) { if (typeof t === 'string' && notLive(t) && !/(इतिहास|history|itihas|राजव्यवस्था|polity|जीव|biology)/i.test(t)) return null; return pc.apply(null, arguments); }; })();
(function () { // roman words with no Hindi marker ("pachan tantra"): try English first, then the roman-Hindi reading
  var fs = API.findSub, ak = API.ask, it = API.intent;
  API.intent = function (t, ex) { var r = it.apply(null, arguments); if (!r && isLatinQuery(t) && !/\b(who|when|what|which|where|why|how)\b/i.test(t)) { var h = hinglish(t, true); if (h) { r = it(h, ex); if (r) r.hinglish = h; } } return r; };
  API.findSub = function (t) { var mm0 = null; try { if (!NAMES) buildNames(); var hh = isLatinQuery(t) ? (hinglish(t, true) || t) : t; mm0 = matchName(hh); } catch (e) { }
    if (mm0 && mm0.hit === mm0.n.toks.length) { if (mm0.n.level === 'sub') return mm0.n.sub; if (mm0.n.level === 'topic') { var ss = subsOfTopic(mm0.n.S, mm0.n.name, 'DAR'); if (ss.length) return ss[0].sub; } }
    if (isLatinQuery(t)) { var h = hinglish(t, true); if (h) { var r0 = fs(h); if (r0 != null) return r0; } } return fs.apply(null, arguments); };
  API.ask = function (t, ex) { var r = ak.apply(null, arguments); if (r && r.type === 'notFound' && !r.hinglish && isLatinQuery(t)) { var h = hinglish(t, true); if (h) { var r2 = ak(h, ex); if (r2 && r2.type === 'answer') { r2.hinglish = h; return r2; } } } return r; };
})();

// "किसने लिखा / बनवाया / स्थापना की / खोज की" — the shown fact must carry the same kind of act.
// Bank wording differs (लिखी ↔ रचना/लेखक, खोज ↔ विकसित), so try each wording once; accept only a fact that states it; else honest notFound.
(function () {
  var ak2 = API.ask, NB = '(?![\\u0900-\\u097F])';
  var WHO = /(किसने|किसके द्वारा|कौन था|कौन थे|कौन थी|कौन है|कौन हैं)/;
  var FAM = [
    { q: new RegExp('(किसने|किसके द्वारा)?\\s*(लिखा|लिखी|लिखे|लिखित|रचा|रची|रचे|रचना|लेखक|लेखिका|रचयिता)' + NB + '(\\s+(की|किया|था|थी|गया|गई|गयी)' + NB + ')*', 'g'),
      a: /(लेखक|लेखिका|रचना|रचयिता|रचित|लिख|रची|रचा)/, alt: ['की रचना किसने की', 'के लेखक कौन', 'किसने लिखी', 'किसने लिखा'] },
    { q: new RegExp('(किसने|किसके द्वारा)?\\s*(बनवाया|बनवायी|बनवाई|बनवाए|बनवाये|बनाया|बनाई|बनवाया गया|निर्माण)' + NB + '(\\s+(की|किया|करवाया|कराया|था|थी|गया|गई)' + NB + ')*', 'g'),
      a: /(बनवा|निर्माण|निर्मित|बनाया|बनाई)/, alt: ['का निर्माण किसने करवाया', 'किसने बनवाया', 'का निर्माण किसने किया'] },
    { q: new RegExp('(किसने|किसके द्वारा)?\\s*(स्थापना|स्थापित|संस्थापक|नींव)' + NB + '(\\s+(की|किया|रखी|डाली|था|थी|गई|कौन|थे)' + NB + ')*', 'g'),
      a: /(स्थाप|संस्थापक|नींव)/, alt: ['की स्थापना किसने की', 'के संस्थापक कौन', 'की नींव किसने रखी'] },
    { q: new RegExp('(किसने|किसके द्वारा)?\\s*(चलाया|चलाई|चलाए|शुरू|शुरुआत|प्रारंभ|आरंभ|प्रवर्तन|प्रवर्तित)' + NB + '(\\s+(की|किया|करवाया|था|थी|गया|गई)' + NB + ')*', 'g'),
      a: /(शुरुआत|शुरू|चलाया|चलाई|प्रारंभ|आरंभ|प्रवर्तन|प्रवर्तक|प्रवर्तित|स्थापना|संस्थापक)/, alt: ['की शुरुआत किसने की', 'किसने चलाया', 'का प्रवर्तन किसने किया'] },
    { q: new RegExp('(की\\s+)?(खोजी|खोजा|खोजे|खोज|आविष्कार|अविष्कार)' + NB + '(\\s+(की|किया|किये|किए|थी|था)' + NB + ')*', 'g'),
      a: /(खोज|आविष्कार|विकसित|प्रतिपादित)/, alt: ['विकसित', 'प्रतिपादित', 'आविष्कार', 'खोज'], needNe: true }
  ];
  var QSTOP = { 'का': 1, 'की': 1, 'के': 1, 'ने': 1, 'को': 1, 'में': 1, 'से': 1, 'पर': 1, 'है': 1, 'हैं': 1, 'था': 1, 'थी': 1, 'थे': 1, 'हुआ': 1, 'हुई': 1, 'कब': 1, 'कौन': 1, 'किसने': 1, 'किसके': 1, 'द्वारा': 1, 'किया': 1, 'करवाया': 1, 'कराया': 1, 'गया': 1, 'गई': 1, 'और': 1, 'भारत': 1 };
  var GENERIC = /(^|\s)(विश्वविद्यालय|साम्राज्य|वंश|मंदिर|शहर|नगर|संस्था|संगठन|पुस्तक|ग्रंथ|किला|मस्जिद|मठ|सभ्यता|काल|युग)(?=\s|$)/g;
  function nouns(h, fam) { fam.q.lastIndex = 0; return norm(h.replace(fam.q, ' ').replace(WHO, ' ')).split(' ').filter(function (w) { return w && w.length >= 2 && !QSTOP[w]; }); }
  function hasNoun(txt, w) { if (txt.indexOf(w) >= 0) return true; if (w.length > 3 && txt.indexOf(w.slice(0, -1)) >= 0) return true; return false; }
  // the fact must state the same act, name an agent, and carry every key noun of the question (generic nouns like विश्वविद्यालय may be absent)
  function okFact(r, fam, nn0) {
    if (!(r && r.type === 'answer' && r.main)) return false;
    var AG = /( ने |लेखक|लेखिका|संस्थापक|रचयिता|द्वारा|की रचना है|की रचना थी)/;
    if (!r.main.text.split(/[;।]|,\s| और | जबकि | तथा /).some(function (c) { return fam.a.test(c) && AG.test(' ' + c + ' '); })) return false; // act and agent in the same clause
    var txt = norm(r.main.text); return nn0.every(function (w) { return hasNoun(txt, w) || /^(विश्वविद्यालय|साम्राज्य|वंश|मंदिर|शहर|नगर|संस्था|संगठन|पुस्तक|ग्रंथ|किला|मस्जिद|मठ|सभ्यता|काल|युग)$/.test(w); });
  }
  API.ask = function (t, ex) {
    var r = ak2.apply(null, arguments);
    if (!r || (r.type !== 'answer' && r.type !== 'notFound')) return r;
    var h = String(r.hinglish || (isLatinQuery(t) ? (hinglish(gloss(t), true) || hinglish(t, true) || t) : t)).replace(/ताज महल/g, 'ताजमहल');
    if (!WHO.test(h)) return r;
    var fam = null; for (var k = 0; k < FAM.length; k++) { FAM[k].q.lastIndex = 0; if (FAM[k].q.test(h)) { fam = FAM[k]; break; } }
    if (!fam) return r;
    if (/लाल किल/.test(h) && !/आगरा/.test(h)) { // exams mean Delhi's Red Fort unless Agra is named
      fam.q.lastIndex = 0; var rD = ak2(h.replace(/(दिल्ली\s+(का|के)\s+)?लाल किल[ाे]/, 'दिल्ली के लाल किले').replace(fam.q, ' का निर्माण किसने करवाया ').replace(/\s+/g, ' ').trim(), ex);
      if (rD && rD.type === 'answer' && /दिल्ली/.test(rD.main.text) && fam.a.test(rD.main.text)) { rD.hinglish = rD.hinglish || (h !== t ? h : undefined); return rD; }
    }
    var nn0 = nouns(h, fam);
    if (/[a-z]{3}/i.test(nn0.join(' ')) && !/^(dna|rna|atp)$/i.test(nn0.join(' '))) { if (r.type === 'answer' && okFact(r, fam, nn0.filter(function (w) { return !/[a-z]/i.test(w); }))) return r; }
    var cands = []; if (okFact(r, fam, nn0)) cands.push(r);
    // several facts may fit ("वज्रयान बौद्ध धर्म की स्थापना पद्मसंभव ने" vs "बौद्ध धर्म के संस्थापक गौतम बुद्ध"): prefer the one that is ABOUT the asked thing (it comes first), then the shorter
    function pick() { var p0 = nn0[0] || ''; cands.sort(function (a, b) { var ia = norm(a.main.text).indexOf(p0), ib = norm(b.main.text).indexOf(p0); ia = ia < 0 ? 999 : ia; ib = ib < 0 ? 999 : ib; return ia - ib || a.main.text.length - b.main.text.length; }); var w = cands[0]; w.hinglish = w.hinglish || (h !== t ? h : undefined); return w; }
    var hs = [h]; GENERIC.lastIndex = 0; if (GENERIC.test(h)) { GENERIC.lastIndex = 0; hs.push(h.replace(GENERIC, ' ')); }
    for (var i = 0; i < fam.alt.length * hs.length; i++) {
      var hh = hs[Math.floor(i / fam.alt.length)]; fam.q.lastIndex = 0;
      var t2 = hh.replace(fam.q, ' ' + fam.alt[i % fam.alt.length] + ' ').replace(/\s+/g, ' ').trim();
      var r2 = ak2(t2, ex);
      if (okFact(r2, fam, nn0) && !cands.some(function (c) { return c.main.key === r2.main.key; })) cands.push(r2);
    }
    if (cands.length) return pick();
    // last try: scan the facts that carry the key nouns for one that states the act with its agent
    if (nn0.length && !/[a-z]/i.test(nn0.join(''))) {
      var R = rank(nn0.join(' '), 'hi'), L = R.list.slice().sort(function (a, b) { return b.score - a.score; }).slice(0, 60);
      for (var q = 0; q < L.length; q++) {
        var ftxt = FACTS[L[q].S][L[q].r][1], fake = { type: 'answer', main: { text: ftxt } };
        if (!okFact(fake, fam, nn0)) continue;
        var r5 = ak2(ftxt, ex);
        if (okFact(r5, fam, nn0)) { r5.hinglish = r5.hinglish || (h !== t ? h : undefined); return r5; }
      }
    }
    if (r.type === 'answer') return { type: 'notFound', lang: r.lang, why: 'form', sugg: [], looksReal: true };
    return r;
  };
})();
// the question's form must be met by the fact: कब -> a year/date, किस भाग/अनुच्छेद/अनुसूची -> that word, कितने -> a number.
// Otherwise try the best fact that does meet it; none -> honest notFound (with the topic as a suggestion).
(function () { var ak5 = API.ask;
  var FORMS = [
    { q: /(^|\s)कब(?![\u0900-\u097F])|किस (वर्ष|साल|सन|तिथि|तारीख)/, a: /[0-9०-९]{3,4}|ई\.?\s?पू|शताब्दी|सदी/ },
    { q: /किस (भाग|अनुच्छेद|अनुसूची)/, a: /(भाग|अनुच्छेद|अनुसूची)\s*[0-9IVXLC०-९]/ },
    { q: /(कितने|कितनी|कितना)(?![\u0900-\u097F])/, a: /[0-9०-९]|एक|दो|तीन|चार|पाँच|पांच|छह|सात|आठ|नौ|दस|बारह|सौ|हज़ार|हजार/ }
  ];
  var QW = { 'का': 1, 'की': 1, 'के': 1, 'में': 1, 'से': 1, 'है': 1, 'हैं': 1, 'था': 1, 'थी': 1, 'थे': 1, 'हुआ': 1, 'हुई': 1, 'कब': 1, 'किस': 1, 'कितने': 1, 'कितनी': 1, 'कितना': 1, 'भाग': 1, 'अनुच्छेद': 1, 'अनुसूची': 1, 'वर्ष': 1, 'साल': 1, 'सन': 1, 'को': 1, 'ने': 1, 'और': 1, 'होते': 1, 'होती': 1, 'होता': 1, 'गया': 1, 'गई': 1, 'संविधान': 0 };
  function keyNouns(h) { return norm(h).split(' ').filter(function (w) { return w.length >= 2 && !QW[w] && !/^[a-z]+$/.test(w) || /^[0-9]+$/.test(w); }); }
  function fits(r, f, nn0) { if (!(r && r.type === 'answer' && r.main)) return false; var tx = norm(r.main.text); if (!f.a.test(r.main.text)) return false;
    // the year / part / number must sit in a clause that is about the asked thing
    var need = Math.ceil(nn0.length / 2); if (nn0.length && !r.main.text.split(/[:;।]|,\s/).some(function (c) { var cn = norm(c); return f.a.test(c) && nn0.filter(function (w) { return cn.indexOf(w) >= 0 || (w.length > 3 && cn.indexOf(w.slice(0, -1)) >= 0); }).length >= need; })) return false; return nn0.every(function (w) { return tx.indexOf(w) >= 0 || (w.length > 3 && tx.indexOf(w.slice(0, -1)) >= 0); }); }
  API.ask = function (t, ex) {
    var r = ak5.apply(null, arguments);
    if (!r || r.type !== 'answer') return r;
    var h = String(r.hinglish || (isLatinQuery(t) ? (hinglish(gloss(t), true) || gloss(t)) : t));
    var f = null; for (var i = 0; i < FORMS.length; i++) if (FORMS[i].q.test(h)) { f = FORMS[i]; break; }
    if (!f) return r;
    var nn0 = keyNouns(h);
    if (fits(r, f, nn0)) return r;
    if (nn0.length) {
      var R = rank(nn0.join(' '), 'hi'), L = R.list.slice().sort(function (a, b) { return b.score - a.score; }).slice(0, 60);
      for (var q = 0; q < L.length; q++) {
        var ftxt = FACTS[L[q].S][L[q].r][1];
        if (!fits({ type: 'answer', main: { text: ftxt } }, f, nn0)) continue;
        var r5 = ak5(ftxt, ex); if (fits(r5, f, nn0)) { r5.hinglish = r5.hinglish || r.hinglish; return r5; }
      }
    }
    return { type: 'notFound', lang: r.lang, why: 'form', sugg: r.subInfo ? [r.subInfo] : [], looksReal: true };
  };
})();
// "संविधान किसने लिखा": the bank's literal answer is the calligrapher; students usually mean the drafting committee -> show both
(function () { var ak4 = API.ask;
  API.ask = function (t, ex) {
    var r = ak4.apply(null, arguments);
    var h = String((r && r.hinglish) || (isLatinQuery(t) ? (hinglish(gloss(t), true) || gloss(t)) : t));
    if (r && r.type === 'answer' && /संविधान/.test(h) && /(किसने|किसके द्वारा)\s*(लिखा|लिखी|लिखे|बनाया|तैयार)|(लिखा|बनाया)\s+किसने/.test(h) && !/प्रारूप/.test(r.main.text)) {
      var x = ak4('संविधान सभा की प्रारूप समिति के अध्यक्ष कौन थे', ex);
      if (x && x.type === 'answer' && /अंबेडकर/.test(x.main.text)) { x.support = [r.main].concat((x.support || []).filter(function (s) { return s.key !== r.main.key; })).slice(0, 4); x.hinglish = r.hinglish; return x; }
    }
    return r;
  };
})();
// small talk is judged on the text as typed, before any roman→Hindi reading ("ok thik hai", "nahi chahiye")
(function () { var ak3 = API.ask, it3 = API.intent;
  // everyday words -> the bank's textbook words
  var SYN = [[/(पैदा|paida|peda|paidaa)\s*(हुए|हुआ|हुई|हुये|hue|hua|hui|huye)/gi, 'जन्म हुआ'], [/(^|\s)(पैदा|paida)(?=\s|$)/gi, '$1जन्म'], [/लड़ाई|लडाई/g, 'युद्ध'], [/(^|\s)खून(?=\s|$)/g, '$1रक्त'], [/(^|\s)दिल(?=\s|$)/g, '$1हृदय'], [/(^|\s)ladai(?=\s|$)/gi, '$1yudh'], [/(^|\s)khoon(?=\s|$)/gi, '$1रक्त']];
  function syn(t) { if (typeof t !== 'string') return t; SYN.forEach(function (x) { t = t.replace(x[0], x[1]); }); return t; }
  API.ask = function (t, ex) { var st = typeof t === 'string' && smallTalk(t); if (st) return { type: 'small', kind: st }; return ak3(syn(t), ex); };
  API.intent = function (t, ex) { if (typeof t === 'string' && smallTalk(t)) return null; return it3(syn(t), ex); };
})();
  API.examTopic = examTopic; API.likely = likely; API.pyqsForFacts = pyqsForFacts; API.parseExam = parseExam;
  (function () { var ak4 = API.ask; API.ask = function (t, ex) {
    var r = ak4.apply(null, arguments);
    // "दरोगा में प्लासी का युद्ध कब हुआ": the exam name is not part of the question; drop it, keep it for tag order
    var pe = typeof t === 'string' && parseExam(t);
    if (r && r.type === 'notFound' && pe) {
      var t2 = t.replace(EXG[pe].u, ' ').replace(/(^|\s)(परीक्षा|परिक्षा|exam|में|me|mein|के लिए|ke liye|पूछा गया|पूछा जाता है)(?=\s|$)/gi, ' ').replace(/\s+/g, ' ').trim();
      if (t2 && t2 !== t) { var r2 = ak4(t2, pe); if (r2 && r2.type === 'answer') { r = r2; ex = pe; } }
    }
    if (pe) ex = pe;
    if (r && r.type === 'answer') {
      var keys = [r.main.key].concat((r.support || []).map(function (f) { return f.key; }));
      var p = pyqsForFacts(keys, ex, 12); r.pyqs = p.list; r.pyqTotal = p.total;
      r.main.tags = sortMine(r.main.tags || [], ex); (r.support || []).forEach(function (f) { f.tags = sortMine(f.tags || [], ex); });
    }
    return r; }; })();
if (typeof module !== 'undefined' && module.exports) {
  module.exports = { API: API, setData: setData, isLatinQuery: isLatinQuery };
} else if (typeof self !== 'undefined') {
  var READY = false;
  loadAll('data/', function (p) { self.postMessage({ type: 'progress', pct: p }); }).then(function () {
    READY = true;
    self.postMessage({ type: 'ready', total: META.total, counts: META.counts, subjects: META.subjects, exams: META.exams });
  }).catch(function (e) { self.postMessage({ type: 'error', msg: String(e && e.message || e) }); });
  self.onmessage = function (ev) {
    var m = ev.data || {};
    if (!READY) { self.postMessage({ id: m.id, error: 'not ready' }); return; }
    try { self.postMessage({ id: m.id, result: API[m.fn].apply(null, m.args || []) }); }
    catch (e) { self.postMessage({ id: m.id, error: String(e && e.message || e) }); }
  };
}
