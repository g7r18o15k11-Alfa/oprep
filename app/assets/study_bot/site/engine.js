/* OPrep Study Bot · engine.js (Web Worker)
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
      id++;
    }
    var P = PYQ[S] || [];
    for (var i = 0; i < P.length; i++) {
      var q = P[i];
      if (q[1] >= 0) (PYQ_BY_FACT[S + ':' + q[1]] = PYQ_BY_FACT[S + ':' + q[1]] || []).push(i);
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
  [/^(ok|okay|ठीक है|अच्छा|ओके|हम्म|hmm|बढ़िया|बढ़िया|wow|great|nice)[!. ]*$/i, 'ok']
];
function smallTalk(text) {
  var t = String(text).trim();
  for (var i = 0; i < GREET.length; i++) if (GREET[i][0].test(t) && t.length <= 40) return GREET[i][1];
  return null;
}
function parseCommand(text) {
  var t = String(text).trim(), n = t.toLowerCase();
  var m;
  if ((m = n.match(/^(mcq|एमसीक्यू|अभ्यास|quiz|क्विज़|क्विज|प्रैक्टिस|practice)\s*(.*)$/i))) return { cmd: 'mcq', rest: t.slice(m[1].length).trim() };
  if ((m = n.match(/^(pyq|पीवाईक्यू|पुराने प्रश्न)\s*(.*)$/i))) return { cmd: 'pyq', rest: t.slice(m[1].length).trim() };
  if ((m = n.match(/^(वन-लाइनर|वन लाइनर|वनलाइनर|one-liners?|one liners?|oneliners?)\s*(.*)$/i))) return { cmd: 'one', rest: t.slice(m[1].length).trim() };
  if ((m = n.match(/^(.*?)\s*(mcq|pyq|वन-लाइनर|वन लाइनर)$/i)) && m[1]) {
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
  var wantYear = /(कब|किस वर्ष|किस साल|किस सन|\bwhen\b|which year|what year)/i.test(text);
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
    if (wantYear && /(^|[^0-9])\d{3,4}([^0-9]|$)/.test(txt)) m *= 1.12;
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

function factOut(S, r, lang) {
  var row = FACTS[S][r], s = META.subs[row[0]];
  return {
    key: S + ':' + r, S: S, sub: row[0], text: row[1], en: row[5] || '', asked: row[2], exams: row[3], status: row[4], book: row[6] || '',
    subj: META.subjects[s[1]], topic: s[2], subtopic: s[3],
    pyqCount: (PYQ_BY_FACT[S + ':' + r] || []).length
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
  if (r.type === 'notFound') r.notLive = notLive(text);
  return r;
}
function askIn(text, exam, lang) {
  var R = rank(text, lang);
  var why = gate(R);
  // answer-type check: "कब" needs a year/number in the fact; "किसने" prefers a fact naming the doer
  if (!why) {
    var wantYear = /(कब|किस वर्ष|किस साल|किस सन|\bwhen\b|which year|what year)/i.test(text);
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
        if (sugg.length < 3 && !seen[x.sub] && x.cov >= 0.34) { seen[x.sub] = 1; sugg.push(subOut(x.sub, exam)); }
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
  return { key: S + ':' + i, sub: q[0], q: q[2], opts: q[3], ans: q[4], label: label, dar: !!q[7], en: q[8] || null, fact: f ? f[1] : '', factEn: f && f[5] ? f[5] : '' };
}
var EXAM_WORDS = { DAR: null, SIP: ['सिपाही', 'कांस्टेबल'], GD: ['GD'], CGL1: ['CGL'], NT1: ['NTPC'], CH: ['CHSL', 'MTS'], MTS: ['MTS'], CPO: ['CPO'], GRD: ['Group'], BSSC: ['BSSC'] };
function examMatch(S, i, exam) {
  var q = PYQ[S][i];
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
  pool = pool.filter(function (x) { return !SEEN_MCQ[x[0] + ':' + x[1]]; });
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
  ['भौतिक विज्ञान', 'Physics', /(भौतिक|फिजिक्स|न्यूटन|गति के नियम|गुरुत्वाकर्षण|त्वरण|वेग|घर्षण|विद्युत धारा|प्रकाश का अपवर्तन|physics|newton|gravity|velocity)/i],
  ['रसायन विज्ञान', 'Chemistry', /(रसायन|केमिस्ट्री|अम्ल और क्षार|आवर्त सारणी|परमाणु क्रमांक|chemistry|periodic table)/i],
  ['भूगोल', 'Geography', /(भूगोल|geography|ज्वालामुखी|महासागर|अक्षांश|देशांतर|मानसून)/i],
  ['गणित', 'Maths', /(गणित|मैथ्स|maths?\b|mathematics|प्रतिशत|लाभ और हानि|ब्याज|क्षेत्रफल)/i],
  ['अर्थशास्त्र', 'Economics', /(अर्थशास्त्र|अर्थव्यवस्था|economics|economy|जीडीपी|gdp)/i],
  ['रीज़निंग', 'Reasoning', /(रीजनिंग|reasoning|तर्कशक्ति)/i],
  ['कंप्यूटर', 'Computer', /(कंप्यूटर|computer)/i]
];
function notLive(text) { for (var i = 0; i < NOTLIVE.length; i++) if (NOTLIVE[i][2].test(text)) return { hi: NOTLIVE[i][0], en: NOTLIVE[i][1] }; return null; }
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
var STUDY_RX = /(तैयारी|पढ़|पढा|पढ़ा|सिखा|समझा|करवा|कराओ|कराइए|करा दो|करना है|करनी है|शुरू|रिवाइज|रिवीजन|revise|revision|prepar|study|teach|learn|बताओ|बताइए|बताइये|बता दो|बताएं|बताएँ|जानना|क्या[- ]क्या|कौन[- ]कौन|किस[- ]किस|टॉपिक|topics?|\babout\b|explain)/i;
var CATALOG_RX = /(क्या[- ]क्या|कौन[- ]कौन|किस[- ]किस|कौन से विषय|कौन-से विषय|किन विषयों|what (all )?can you|which subjects|what subjects|what do you teach)/i;
var QWORD_RX = /(किसने|कब|कहाँ|कहां|कौन|कितन|क्या है|क्या था|क्या थी|क्यों|कैसे|किस|किसे|किसको|किसका|किसकी|किसके|\bwho\b|\bwhen\b|\bwhere\b|\bwhat\b|\bwhich\b|\bhow\b|\bwhy\b|\?)/i;
var FILLER = /(मुझे|मैं|हमें|हम|आप|तुम|मेरी|मेरा|अपनी|कृपया|प्लीज|please|i want to|i want|i need to|i would like to|let'?s|want|to|can you|me|the|a|an|on|of|for|है|हैं|हो|था|की|का|के|को|में|से|पर|और|भी|अभी|जी|सर|सकते|सकता|सकती|चाहता|चाहती|चाहिए|दीजिए|दो|करें|करे|करना|करनी|इसकी|इसके|बारे|विषय|अध्याय|टॉपिक|topic|chapter|subject|civili[sz]ation|सभ्यता)(?=$|\s)/gi;
function strip(text) { return String(text).replace(STUDY_RX, ' ').replace(/[?!.,।:;'"-]/g, ' ').replace(FILLER, ' ').replace(/\s+/g, ' ').trim(); }
function matchName(text) {
  var qt = nn(text).split(' '), qs = {}; qt.forEach(function (t) { qs[t] = 1; });
  var best = null, RANK = { sub: 1, chapter: 2, topic: 3 };
  NAMES.forEach(function (n) {
    var hit = n.toks.filter(function (t) { return qs[t]; }).length;
    if (!hit) return;
    var ratio = hit / n.toks.length;
    if (!(ratio === 1 || (hit >= 2 && ratio >= 0.6))) return;
    var sc = hit * 10 + (ratio === 1 ? 5 : 0) + RANK[n.level];
    if (!best || sc > best.sc) best = { n: n, sc: sc, hit: hit };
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
  var m = matchName(t), subjHit = null;
  for (var S in SUBJ_EN_RX) if (SUBJ.indexOf(S) >= 0 && SUBJ_EN_RX[S].test(t)) { subjHit = S; break; }
  var rest = strip(t);
  if (!study) {
    // a bare name typed alone: whole input is the name
    if (qw || !m && !subjHit) return null;
    if (m) { var left = nn(rest).split(' ').filter(function (x) { return x && m.n.toks.indexOf(x) < 0 && !NAME_STOP[x]; }); if (left.length) return null; }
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
