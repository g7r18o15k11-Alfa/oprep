/* OPrep Study Bot · app.js (UI + state). In the app (window.OPREP set) the guided flow runs on the app's checked content packs
   (guide.js + pack.js); the big Hindi bank (engine.js, Web Worker) opens only when a Hindi question needs it. */
'use strict';

// Fixed AI Awaaz intro audio will replace speechSynthesis later: set the file URL here (relative path) to play it instead.
var INTRO_AUDIO_URL = '';

var $ = function (id) { return document.getElementById(id); };
var chatEl = $('chat');

/* ---------------- storage (everything in try/catch) ---------------- */
var LS = {
  get: function (k, d) { try { var v = localStorage.getItem(k); return v == null ? d : JSON.parse(v); } catch (e) { return d; } },
  set: function (k, v) { try { localStorage.setItem(k, JSON.stringify(v)); } catch (e) { } }
};
function today(off) { var d = new Date(Date.now() + (off || 0) * 864e5); return d.getFullYear() + '-' + ('0' + (d.getMonth() + 1)).slice(-2) + '-' + ('0' + d.getDate()).slice(-2); }
function genId() { var c = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789', s = 'OP-'; for (var i = 0; i < 4; i++) s += c[Math.floor(Math.random() * c.length)]; return s; }
var DEF = { points: 0, streak: 0, lastGoal: '', day: '', dayCount: 0, askPts: 0, profile: {}, onb: 'todo', onbStep: 0, profilePts: false,
  wrong: [], wrongDay: '', nAns: 0, firstBm: false, firstFile: false, sound: true, uid: '', round: null, lang: '' };
var ST = Object.assign({}, DEF, LS.get('sb_state', {}));
if (!ST.uid) ST.uid = genId();
var CHAT = LS.get('sb_chat', []);
if (!Array.isArray(CHAT)) CHAT = [];
var BMS = LS.get('sb_bookmarks', []), FILES = LS.get('sb_files', []), QUEUE = LS.get('sb_extra_queue', []);
if (!Array.isArray(BMS)) BMS = []; if (!Array.isArray(FILES)) FILES = []; if (!Array.isArray(QUEUE)) QUEUE = [];
function saveState() { LS.set('sb_state', ST); }
function saveChat() { if (CHAT.length > 220) CHAT = CHAT.slice(-220); LS.set('sb_chat', CHAT); }
/* language: ST.lang 'hi'|'en'. T() picks the string for new messages; TM() uses the language a message was made in. */
function T(h, e) { return ST.lang === 'en' ? e : h; }
function TM(m, h, e) { return m && m.L === 'en' ? e : h; }
var SUBJ_EN = { 'इतिहास': 'History', 'राजव्यवस्था': 'Polity', 'जीव विज्ञान': 'Biology' };
var SUBJ_CODE = [['HIS', 'इतिहास'], ['POL', 'राजव्यवस्था'], ['BIO', 'जीव विज्ञान']];
function subjLabel(n) { return ST.lang === 'en' && SUBJ_EN[n] ? n + ' (' + SUBJ_EN[n] + ')' : n; }
var WORD_EN = { 'बहुत ज़रूरी': 'very important', 'ज़रूरी': 'important', 'कभी-कभी': 'occasional' };
var TREND_EN = { 'स्थिर': 'steady', 'बढ़ता': 'rising', 'उभरता': 'emerging', 'घटता': 'falling', 'अपर्याप्त': 'too little data', 'नया/बढ़ता': 'new/rising' };
function wEn(w) { return ST.lang === 'en' ? (WORD_EN[w] || TREND_EN[w] || w) : w; }
function rollDay() { var t = today(); if (ST.day !== t) { ST.day = t; ST.dayCount = 0; ST.askPts = 0; } }
rollDay();

/* ---------------- worker ---------------- */
var W = null, READY = false, pend = {}, seq = 0, readyRes, readyP = new Promise(function (r) { readyRes = r; });
var ENG_ON = false;
function startEngine() {
 if (ENG_ON) return; ENG_ON = true; $('load').classList.remove('done');
 try {
  W = new Worker('engine.js');
  W.onmessage = function (e) {
    var m = e.data || {};
    if (m.type === 'progress') { $('loadTxt').textContent = T('बैंक खुल रहा है… ', 'Opening the bank… ') + m.pct + '%'; $('loadBar').style.width = m.pct + '%'; return; }
    if (m.type === 'ready') { READY = true; $('loadBar').style.width = '100%'; $('loadTxt').textContent = T('बैंक तैयार ✓', 'Bank ready ✓'); setTimeout(function () { $('load').classList.add('done'); }, 500); readyRes(); return; }
    if (m.type === 'error') { $('loadTxt').textContent = 'बैंक नहीं खुल पाया, पेज दोबारा खोलें'; return; }
    var p = pend[m.id]; if (!p) return; delete pend[m.id];
    if (m.error) p.rej(new Error(m.error)); else p.res(m.result);
  };
  W.onerror = function () { $('loadTxt').textContent = 'बैंक नहीं खुल पाया, पेज दोबारा खोलें'; };
} catch (e) { $('loadTxt').textContent = 'बैंक नहीं खुल पाया'; }
}
function call(fn) {
  var args = Array.prototype.slice.call(arguments, 1);
  startEngine();
  return readyP.then(function () {
    return new Promise(function (res, rej) { var id = ++seq; pend[id] = { res: res, rej: rej }; W.postMessage({ id: id, fn: fn, args: args }); });
  });
}

/* ---------------- helpers ---------------- */
function el(tag, cls, txt) { var e = document.createElement(tag); if (cls) e.className = cls; if (txt != null) e.textContent = txt; return e; }
function fmt(n) { try { return Number(n).toLocaleString('en-IN'); } catch (e) { return String(n); } }
function hhmm(t) { var d = new Date(t); return ('0' + d.getHours()).slice(-2) + ':' + ('0' + d.getMinutes()).slice(-2); }
var MONTHS = ['जन', 'फ़र', 'मार्च', 'अप्रै', 'मई', 'जून', 'जुला', 'अग', 'सितं', 'अक्टू', 'नवं', 'दिसं'];
function dLabel(t) { var d = new Date(t); return d.getDate() + ' ' + MONTHS[d.getMonth()]; }
function sleep(ms) { return new Promise(function (r) { setTimeout(r, ms); }); }
var REDUCED = window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches;
function scrollEnd() { requestAnimationFrame(function () { chatEl.scrollTop = chatEl.scrollHeight; }); }

var EXAMS = ['बिहार दरोगा', 'बिहार सिपाही', 'SSC GD', 'SSC CGL', 'RRB NTPC', 'SSC CHSL/MTS', 'अन्य'];
var EXAM_CODE = { 'बिहार दरोगा': 'DAR', 'बिहार सिपाही': 'SIP', 'SSC GD': 'GD', 'SSC CGL': 'CGL1', 'RRB NTPC': 'NT1', 'SSC CHSL/MTS': 'CH', 'अन्य': 'DAR' };
var EXAM_EN = { 'बिहार दरोगा': 'Bihar Daroga (SI)', 'बिहार सिपाही': 'Bihar Constable', 'अन्य': 'Other' };
function examCode() { return EXAM_CODE[ST.profile.exam] || 'DAR'; }
function examName() { var e = ST.profile.exam; return e && e !== 'अन्य' ? T(e, EXAM_EN[e] || e) : ''; }
function uname() { return ST.profile.name || ''; }
var LEVELS = [[0, 'रंगरूट'], [100, 'सिपाही'], [300, 'हवलदार'], [700, 'दरोगा'], [1500, 'इंस्पेक्टर'], [3000, 'कप्तान']];
var LEVELS_EN = ['Recruit', 'Constable', 'Havildar', 'Daroga', 'Inspector', 'Captain'];
function lvName(i) { return T(LEVELS[i][1], LEVELS_EN[i]); }
function level(p) { var i = 0; for (var k = 0; k < LEVELS.length; k++) if (p >= LEVELS[k][0]) i = k; return i; }
var STATUS_HI = ['पक्का · परीक्षा-कुंजी से', 'NCERT-आधारित', 'आधिकारिक स्रोत से सुधारा'];
var STATUS_EN = ['Verified · exam key', 'NCERT-based', 'Corrected from official source'];
var STATUS_CLS = ['tag', 'tag n', 'tag o'];

/* ---------------- points, streak, goal ---------------- */
var actx = null;
function beep(up) {
  if (!ST.sound) return;
  try {
    actx = actx || new (window.AudioContext || window.webkitAudioContext)();
    var o = actx.createOscillator(), g = actx.createGain(), t = actx.currentTime;
    o.type = 'sine'; o.frequency.setValueAtTime(up ? 880 : 660, t); o.frequency.exponentialRampToValueAtTime(up ? 1320 : 990, t + 0.09);
    g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(0.12, t + 0.02); g.gain.exponentialRampToValueAtTime(0.0001, t + 0.18);
    o.connect(g); g.connect(actx.destination); o.start(t); o.stop(t + 0.2);
  } catch (e) { }
}
function floatPts(n) {
  var f = el('div', 'float', '+' + n + ' ⭐'), r = $('hPts').getBoundingClientRect(), a = $('app').getBoundingClientRect();
  f.style.left = Math.max(4, r.left - a.left - 18) + 'px'; f.style.top = (r.bottom - a.top + 2) + 'px';
  $('app').appendChild(f); setTimeout(function () { f.remove(); }, 1200);
}
function addPts(n, kind) {
  if (!n) return 0;
  if (kind === 'ask') { rollDay(); var room = Math.max(0, 30 - ST.askPts); n = Math.min(n, room); if (!n) return 0; ST.askPts += n; }
  var before = level(ST.points);
  ST.points += n; saveState(); paintHeader(); floatPts(n); beep(true);
  var after = level(ST.points);
  if (after > before) say({ k: 'text', d: { text: T('🎉 बधाई' + (uname() ? ', ' + uname() : '') + '! आपका नया स्तर: ' + lvName(after) + '। ऐसे ही पढ़ते रहिए।', '🎉 Congratulations' + (uname() ? ', ' + uname() : '') + '! Your new level: ' + lvName(after) + '. Keep studying.') } });
  return n;
}
function goalTick() {
  rollDay(); ST.dayCount++;
  if (ST.dayCount === 5) {
    ST.streak = ST.lastGoal === today(-1) ? ST.streak + 1 : (ST.lastGoal === today() ? ST.streak : 1);
    ST.lastGoal = today();
    say({ k: 'text', d: { text: T('✅ आज का लक्ष्य पूरा! 🔥 स्ट्रीक: ' + ST.streak + ' दिन। कल फिर मिलते हैं, या अभी और पढ़िए।', '✅ Today\'s goal done! 🔥 Streak: ' + ST.streak + ' day(s). See you tomorrow, or keep studying now.') } });
  }
  saveState(); paintHeader();
}
function streakNow() { return (ST.lastGoal === today() || ST.lastGoal === today(-1)) ? ST.streak : 0; }
function paintHeader() {
  $('vPts').textContent = fmt(ST.points); $('vStreak').textContent = streakNow();
  var c = Math.min(5, ST.dayCount), r = c / 5;
  $('goalTxt').textContent = T('आज ', 'Today ') + c + '/5' + (c >= 5 ? ' ✓' : '');
  var b = $('goalBar'); b.style.width = (r * 100) + '%';
  b.style.background = r >= 1 ? '#22C1E8' : r >= 0.8 ? '#2ECC71' : r >= 0.4 ? '#FFB300' : '#E0393E';
}

/* ---------------- watermark ---------------- */
function xml(s) { return String(s).replace(/[<>&"']/g, function (c) { return { '<': '&lt;', '>': '&gt;', '&': '&amp;', '"': '&quot;', "'": '&apos;' }[c]; }); }
function paintWatermark() {
  var l2 = uname() ? xml(uname() + ' · ' + ST.uid) : '';
  var svg = '<svg xmlns="http://www.w3.org/2000/svg" width="240" height="170"><g transform="rotate(-28 120 85)" fill="#0B2A36" fill-opacity="0.075" font-family="Mukta,sans-serif" font-weight="800">' +
    '<text x="10" y="80" font-size="22" letter-spacing="3">ALFA ACADEMY</text>' + (l2 ? '<text x="24" y="104" font-size="13" fill-opacity="0.07">' + l2 + '</text>' : '') + '</g></svg>';
  // our own faint hexagon-dot pattern (not a doodle wallpaper)
  var pat = '<svg xmlns="http://www.w3.org/2000/svg" width="44" height="38"><g fill="none" stroke="#8C7A55" stroke-opacity="0.16" stroke-width="1"><path d="M11 3l8 4.6v9.2L11 21.4 3 16.8V7.6z"/></g><circle cx="33" cy="30" r="1.3" fill="#8C7A55" fill-opacity="0.2"/></svg>';
  chatEl.style.backgroundImage = 'url("data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg) + '"),url("data:image/svg+xml;charset=utf-8,' + encodeURIComponent(pat) + '")';
}

/* ---------------- message rendering ---------------- */
var RO = false; // read-only replay
function bubbleRow(m, cls) {
  var row = el('div', 'row ' + (m.from === 'me' ? 'me' : 'bot'));
  var b = el('div', 'bub' + (cls ? ' ' + cls : '')); row.appendChild(b);
  return { row: row, b: b };
}
function metaLine(m) {
  var d = el('div', 'meta');
  if (m.from === 'me') { d.appendChild(document.createTextNode(hhmm(m.t))); d.appendChild(el('span', 'tick', '✓✓')); }
  else d.textContent = hhmm(m.t);
  return d;
}
function chipRow(items, m) {
  var w = el('div', 'chips');
  items.forEach(function (it, i) {
    var c = el('button', 'chip' + (it.cls ? ' ' + it.cls : '') + (m.d.used != null ? (m.d.used === i ? ' sel used' : ' used') : ''), it.label);
    c.onclick = function () { if (RO) return; if (it.once !== false) { m.d.used = i; saveChat(); rerender(m); } act(it.act, it.arg, it.label); };
    w.appendChild(c);
  });
  return w;
}
function addLines(b, text) { String(text).split('\n').forEach(function (ln, i) { if (i) b.appendChild(el('br')); b.appendChild(document.createTextNode(ln)); }); }

var R = {}; // renderers by kind
R.text = function (m) { var x = bubbleRow(m); addLines(x.b, m.d.text); x.b.appendChild(metaLine(m)); return x.row; };
R.trust = function (m) {
  var T = m.d.total, x = bubbleRow(m, 'wide'), en = m.L === 'en';
  if (en) addLines(x.b, 'Hello! I am OPrep Study Bot. I do not guess from the internet. Every answer comes from ALFA\'s study bank, built on NCERT classes 6 to 12: ' + fmt(T.bank_facts) +
    ' verified facts, plus an analysis of ' + fmt(T.pyq_all) + ' previous-year questions from about ' + fmt(T.papers) + ' question papers of ' + T.bodies +
    ' recruitment bodies. If something is not in the bank, I will say so clearly: this is not in our bank.');
  else addLines(x.b, 'नमस्ते! मैं OPrep Study Bot हूँ। मैं इंटरनेट से अंदाज़ा नहीं लगाता। मेरा हर जवाब ALFA के अध्ययन-बैंक से आता है, जो NCERT कक्षा 6 से 12 पर बना है: ' + fmt(T.bank_facts) +
    ' जाँचे हुए तथ्य। साथ में ' + T.bodies + ' भर्ती-संस्थाओं के लगभग ' + fmt(T.papers) + ' प्रश्न-पत्रों के ' + fmt(T.pyq_all) +
    ' पुराने प्रश्नों का विश्लेषण। जो बात बैंक में नहीं होगी, उस पर मैं साफ़ कह दूँगा: यह हमारे बैंक में नहीं है।');
  var s = el('div', 'stats');
  [[fmt(T.bank_facts), en ? 'facts' : 'तथ्य'], [fmt(T.papers), en ? 'papers' : 'पेपर'], [fmt(T.pyq_all), 'PYQ']].forEach(function (p) { var d = el('div'); d.appendChild(el('b', '', p[0])); d.appendChild(el('small', '', p[1])); s.appendChild(d); });
  x.b.appendChild(s);
  if (INTRO_AUDIO_URL || 'speechSynthesis' in window) {
    var btn = el('button', 'sbtn', en ? '▶ Listen' : '▶ सुनिए'); btn.style.height = '32px';
    btn.onclick = function () { speakIntro(T, btn, en); };
    x.b.appendChild(btn);
  }
  x.b.appendChild(el('div', 'note', en ? 'In this trial 3 subjects are open: History, Polity, Biology (' + fmt(T.facts) + ' facts, ' + fmt(T.pyq) + ' real PYQs). About 3,600 facts have English text so far; the rest are answered in Hindi.'
    : 'ट्रायल में अभी 3 विषय खुले हैं: इतिहास, राजव्यवस्था, जीव विज्ञान (' + fmt(T.facts) + ' तथ्य, ' + fmt(T.pyq) + ' असली PYQ)।'));
  x.b.appendChild(metaLine(m)); return x.row;
};
function speakIntro(T, btn, en) {
  try {
    var L0 = en ? '▶ Listen' : '▶ सुनिए';
    if (INTRO_AUDIO_URL && !en) { new Audio(INTRO_AUDIO_URL).play(); return; }
    var ss = window.speechSynthesis; if (ss.speaking) { ss.cancel(); btn.textContent = L0; return; }
    var u = new SpeechSynthesisUtterance(en ? 'Hello! I am OPrep Study Bot. I do not guess from the internet. Every answer comes from ALFA study bank, built on NCERT classes 6 to 12. If something is not in the bank, I will say so clearly.' : 'नमस्ते! मैं ओप्रेप स्टडी बॉट हूँ। मैं इंटरनेट से अंदाज़ा नहीं लगाता। मेरा हर जवाब अल्फा के अध्ययन-बैंक से आता है, जो एनसीईआरटी कक्षा 6 से 12 पर बना है। जो बात बैंक में नहीं होगी, उस पर मैं साफ़ कह दूँगा: यह हमारे बैंक में नहीं है।');
    u.lang = en ? 'en-IN' : 'hi-IN'; var v = ss.getVoices().filter(function (x) { return (en ? /en/i : /hi/i).test(x.lang); })[0]; if (v) u.voice = v;
    u.onend = function () { btn.textContent = L0; }; btn.textContent = en ? '■ Stop' : '■ रोकें'; ss.speak(u);
  } catch (e) { }
}
R.onbq = function (m) {
  var x = bubbleRow(m, 'onbq');
  x.b.appendChild(el('div', 'cnt', m.d.n + '/' + m.d.total));
  addLines(x.b, m.d.q); x.b.appendChild(metaLine(m));
  var frag = document.createDocumentFragment(); frag.appendChild(x.row);
  var items = (m.d.opts || []).map(function (o, i) { return { label: String(m.d.lbl ? m.d.lbl[i] : o), act: 'onb', arg: { f: m.d.f, v: String(o) } }; });
  items.push({ label: TM(m, 'छोड़ें', 'Skip'), act: 'onb', arg: { f: m.d.f, v: null }, cls: 'ghost' });
  items.push({ label: TM(m, 'बाद में', 'Later'), act: 'onbLater', cls: 'ghost' });
  frag.appendChild(chipRow(items, m)); return frag;
};
R.chips = function (m) {
  var frag = document.createDocumentFragment();
  if (m.d.text) {
    var x = bubbleRow(m); if (m.d.crumb) x.b.appendChild(el('div', 'crumb fl', m.d.crumb));
    addLines(x.b, m.d.text); if (m.d.note) x.b.appendChild(el('div', 'note', m.d.note));
    x.b.appendChild(metaLine(m)); frag.appendChild(x.row);
  }
  frag.appendChild(chipRow(m.d.items, m)); return frag;
};
R.answer = function (m) {
  var a = m.d.res, en = a.lang === 'en', ui = en || m.L === 'en', x = bubbleRow(m, 'answer wide'), mf = a.main;
  var frag = document.createDocumentFragment();
  x.b.appendChild(el('div', 'crumb', (ui && SUBJ_EN[mf.subj] ? mf.subj + ' (' + SUBJ_EN[mf.subj] + ')' : mf.subj) + ' › ' + mf.topic + ' › ' + mf.subtopic));
  x.b.appendChild(el('div', 'main', en ? mf.en : mf.text));
  if (!en && m.L === 'en') x.b.appendChild(el('div', 'note', mf.en ? 'English: ' + mf.en : 'English version of this fact is not ready yet.'));
  if (a.support && a.support.length) {
    var al = el('div', 'also'); al.appendChild(el('h5', '', ui ? 'Also remember' : 'साथ में याद रखें'));
    a.support.forEach(function (s) { al.appendChild(el('p', '', en ? s.en : s.text)); });
    x.b.appendChild(al);
  }
  var tg = el('div', 'tags'); tg.appendChild(el('span', STATUS_CLS[mf.status] || 'tag', (ui ? STATUS_EN : STATUS_HI)[mf.status] || STATUS_HI[0]));
  if (mf.book) tg.insertBefore(el('span', 'tag bk', '📘 ' + mf.book), tg.firstChild);
  if (mf.tags && mf.tags.length) { x.b.appendChild(tg); tg = examTags(mf.tags, m, 'main', ui); }
  else if (mf.asked > 0 && mf.exams) {
    var exl = mf.exams.split('|').map(function (t) { return t.trim().replace(/^(BPSSC|BPSC|CSBC) बिहार/, 'बिहार').replace(/\s*\((\d+)\)$/, ' ×$1'); }).filter(Boolean);
    exl.sort(function (p, q) { return (/दरोगा|सिपाही/.test(q) ? 1 : 0) - (/दरोगा|सिपाही/.test(p) ? 1 : 0); });
    exl.slice(0, 2).forEach(function (t) { tg.appendChild(el('span', 'tag o', '📝 ' + t)); });
    if (exl.length > 2) tg.appendChild(el('span', 'tag o', '+' + (exl.length - 2) + (ui ? ' more' : ' और')));
  } else if (mf.asked > 0) tg.appendChild(el('span', 'tag o', ui ? 'Asked ' + mf.asked + '×' : mf.asked + ' बार पूछा गया'));
  x.b.appendChild(tg);
  var tr = a.subInfo && a.subInfo.trend;
  var exn = m.d.ex != null ? m.d.ex : examName();
  if (tr && exn) x.b.appendChild(el('div', 'trend', ui ? '📈 ' + exn + ': ' + (WORD_EN[tr.word] || tr.word) + ', avg ' + tr.q + ' questions per paper, trend ' + (TREND_EN[tr.trend] || tr.trend)
    : '📈 ' + exn + ': ' + tr.word + ', औसत ' + tr.q + ' प्रश्न हर पेपर, रुझान ' + tr.trend));
  var bm = el('button', 'bm' + (m.d.bm ? ' on' : ''), m.d.bm ? '★' : '☆'); bm.setAttribute('aria-label', ui ? 'Bookmark' : 'बुकमार्क');
  bm.onclick = function () { if (!RO) toggleBm(m); };
  x.b.appendChild(bm); x.b.appendChild(metaLine(m)); frag.appendChild(x.row);
  if (a.pyqs) {
    var pb = bubbleRow(m, 'wide pyqb'), PL = a.pyqs, all = !!m.d.allPyq;
    if (PL.length) {
      pb.b.appendChild(el('div', 'main', (ui ? '📝 Same point in previous exams: ' : '📝 पिछली परीक्षाओं में यही बिंदु: ') + a.pyqTotal + (ui ? ' questions' : ' प्रश्न')));
      pb.b.appendChild(el('div', 'note', ui ? 'Your exam first, then the latest. Tap +N to see every exam, date and shift.' : 'आपकी परीक्षा पहले, फिर नई से पुरानी। +N छूकर हर परीक्षा, तारीख़ और पाली देखिए।'));
      PL.slice(0, all ? PL.length : 3).forEach(function (q, i) { pb.b.appendChild(renderPq(q, m, 'a' + i, ui)); });
      if (!all && PL.length > 3) { var mb = el('button', 'reveal wide', (ui ? 'Show ' : 'और ') + (PL.length - 3) + (ui ? ' more ▾' : ' प्रश्न दिखाएँ ▾')); mb.onclick = function () { if (RO) return; m.d.allPyq = true; saveChat(); rerender(m); }; pb.b.appendChild(mb); }
      if (all && a.pyqTotal > PL.length) pb.b.appendChild(el('div', 'note', (ui ? 'More in MCQ practice: ' : 'बाकी ') + (a.pyqTotal - PL.length) + (ui ? '' : ' प्रश्न MCQ अभ्यास में मिलेंगे।')));
    } else {
      pb.b.appendChild(el('div', 'note', ui ? 'This point has not been asked directly in previous exams in our bank (it comes from NCERT).' : 'यह बिंदु हमारे बैंक के अनुसार पिछली परीक्षाओं में सीधे नहीं पूछा गया (यह NCERT से है)।'));
    }
    pb.b.appendChild(metaLine(m)); frag.appendChild(pb.row);
    return frag;
  }
  // hint strip (not a modal): how is it asked
  var h = el('div', 'hint');
  var hb = el('button', 'hintBtn', (m.d.howOpen ? '▾ ' : '🎯 ') + (ui ? 'Want to see how this is asked in exams?' : 'जानना है कि यह परीक्षाओं में कैसे पूछा जाता है?'));
  hb.onclick = function () { if (!RO) openHow(m); };
  h.appendChild(hb);
  if (m.d.howOpen && m.d.how) h.appendChild(renderHow(m));
  frag.appendChild(h);
  return frag;
};
function renderHow(m) {
  var a = m.d.res, mf = a.main, H = m.d.how, en = a.lang === 'en' || m.L === 'en', box = el('div', 'how');
  box.appendChild(el('h6', '', en ? 'How many times asked' : 'कितनी बार पूछा गया'));
  if (mf.asked > 0) {
    var et = el('div', 'etags');
    String(mf.exams || '').split(' | ').filter(Boolean).forEach(function (s) {
      var mm = s.match(/^(.*)\s\((\d+)\)$/); et.appendChild(el('span', '', mm ? mm[1] + ' × ' + mm[2] : s));
    });
    box.appendChild(el('div', 'note', (en ? 'Asked ' : 'हमारे विश्लेषण में ') + mf.asked + (en ? ' times in our analysis' : ' बार पूछा गया')));
    box.appendChild(et);
  }
  if (H.list.length) {
    box.appendChild(el('h6', '', H.linked ? (en ? 'Real previous-year questions' : 'असली पुराने प्रश्न (PYQ)') : (en ? 'Questions asked from this subtopic' : 'इसी उप-टॉपिक से पूछे गए प्रश्न')));
    H.list.forEach(function (q, i) { box.appendChild(renderPq(q, m, 'h' + i, en)); });
  } else if (!(mf.asked > 0)) {
    box.appendChild(el('div', 'note', en ? 'This fact is from NCERT; it has not been asked directly in our analysis yet.' : 'यह तथ्य NCERT से है; हमारे विश्लेषण में अभी तक सीधे नहीं पूछा गया।'));
  }
  return box;
}
var EXAM_WORD = { DAR: 'दरोगा', SIP: 'सिपाही', GD: 'SSC GD', CGL1: 'CGL', NT1: 'NTPC', CH: 'CHSL', MTS: 'MTS' };
// exam tags: first 2 as chips, then "+N ▾" opens every exam with stage, date and shift
function examTags(tags, m, key, ui) {
  var w = el('div', 'xt');
  if (!tags || !tags.length) return w;
  m.d.xo = m.d.xo || {};
  var open = !!m.d.xo[key], mineFi = {};
  // the first two always show exam + stage + date + shift; the rest open from "+N ▾"
  tags.slice(0, 2).forEach(function (t) { w.appendChild(el('span', 'tag o', '📝 ' + t.full)); });
  if (tags.length > 2) {
    var more = tags.length - 2;
    var b = el('button', 'xmore', open ? (ui ? '▴ less' : '▴ कम') : '+' + more + ' ▾');
    b.setAttribute('aria-expanded', open ? 'true' : 'false');
    b.onclick = function () { if (RO) return; m.d.xo[key] = !open; saveChat(); rerender(m); };
    w.appendChild(b);
  }
  if (open) {
    var l = el('ul', 'xlist');
    tags.slice(2).forEach(function (t) { l.appendChild(el('li', '', t.full)); });
    w.appendChild(l);
  }
  return w;
}
function renderPq(q, m, rk, en) {
  m.d.revealed = m.d.revealed || {};
  var shown = !!m.d.revealed[rk], useEn = en && q.en && !q.ol;
  var d = el('div', 'pq' + (q.mine ? ' mine' : ''));
  d.appendChild(el('div', 'q', useEn ? q.en[0] : q.q));
  if (q.ol) { if (shown) d.appendChild(el('div', 'olans', (en ? 'Answer: ' : 'उत्तर: ') + q.ans + '  ✓')); }
  else {
    var ol = el('ol');
    (useEn ? q.en[1] : q.opts).forEach(function (o, i) { ol.appendChild(el('li', shown && i === q.ans ? 'ok' : '', 'ABCD'[i] + ') ' + o + (shown && i === q.ans ? '  ✓' : ''))); });
    d.appendChild(ol);
  }
  if (q.exams && q.exams.length) d.appendChild(examTags(q.exams, m, 'q' + rk, en)); else if (q.label || q.year) d.appendChild(el('div', 'lbl', '📝 ' + (q.label || q.year)));
  if (shown && q.fact && !q.exams) d.appendChild(el('div', 'expl', '💡 ' + q.fact));
  if (!shown) {
    var b = el('button', 'reveal', en ? 'Show answer' : 'उत्तर देखें');
    b.onclick = function () { if (RO) return; m.d.revealed[rk] = true; saveChat(); rerender(m); };
    d.appendChild(b);
  }
  return d;
}
R.pyqs = function (m) {
  var x = bubbleRow(m, 'wide');
  x.b.appendChild(el('div', 'crumb', m.d.crumb || ''));
  x.b.appendChild(el('div', 'main', m.d.title));
  if (m.d.note) x.b.appendChild(el('div', 'note', m.d.note));
  m.d.list.forEach(function (q, i) { x.b.appendChild(renderPq(q, m, 'p' + i, m.L === 'en')); });
  x.b.appendChild(metaLine(m)); return x.row;
};
R.list = function (m) {
  var x = bubbleRow(m, 'wide list');
  x.b.appendChild(el('div', 'crumb', m.d.crumb));
  x.b.appendChild(el('div', 'main', m.d.title));
  var en = m.L === 'en';
  if (m.d.note) x.b.appendChild(el('div', 'note', m.d.note));
  m.d.items.forEach(function (f, i) {
    var p = el('p'); p.appendChild(el('b', '', ((m.d.off || 0) + i + 1) + '.')); p.appendChild(document.createTextNode((en && f.en ? f.en : f.text) + ' '));
    if (f.asked > 0) p.appendChild(el('em', '', en ? '(asked ' + f.asked + '×)' : '(' + f.asked + ' बार पूछा गया)'));
    if (f.book || f.ex) { var tg = el('span', 'mtags'); if (f.book) tg.appendChild(el('span', 'tag bk', '📘 ' + f.book)); if (f.ex) tg.appendChild(el('span', 'tag o', '📝 ' + f.ex)); p.appendChild(tg); }
    x.b.appendChild(p);
  });
  if (m.d.trend) x.b.appendChild(el('div', 'trend', m.d.trend));
  x.b.appendChild(metaLine(m)); return x.row;
};
R.cur = function (m) {
  var frag = document.createDocumentFragment(), x = bubbleRow(m);
  x.b.appendChild(el('div', 'cur', TM(m, '🤔 इसी टॉपिक से यह भी पूछा गया है…', '🤔 This was also asked from the same topic…')));
  x.b.appendChild(metaLine(m)); frag.appendChild(x.row);
  frag.appendChild(chipRow([{ label: TM(m, 'बताओ', 'Tell me'), act: 'fact', arg: m.d.key, cls: 'gold' }], m));
  return frag;
};
R.mcq = function (m) {
  var q = m.d.q, x = bubbleRow(m, 'mcq wide'), ch = m.d.chosen, en = m.L === 'en', ue = en && q.en, opts = ue ? q.en[1] : q.opts;
  if (m.d.crumb) x.b.appendChild(el('div', 'crumb fl', m.d.crumb));
  x.b.appendChild(el('div', 'tagx', (en ? 'Question ' : 'प्रश्न ') + m.d.i + '/' + m.d.n + (q.label ? ' · 📝 ' + q.label : q.pyq === false ? (en ? ' · ALFA practice' : ' · ALFA अभ्यास') : q.year ? ' · 📝 ' + q.year : '')));
  x.b.appendChild(el('div', 'q', ue ? q.en[0] : q.q));
  opts.forEach(function (o, i) {
    var cls = 'opt';
    if (ch != null) { if (i === q.ans) cls += ' right'; else if (i === ch) cls += ' wrong'; }
    var b = el('button', cls); b.appendChild(el('b', '', 'ABCD'[i])); b.appendChild(el('span', '', o));
    if (ch != null) b.disabled = true;
    b.onclick = function () { if (!RO && m.d.chosen == null) answerMcq(m, i); };
    x.b.appendChild(b);
  });
  if (ch != null) {
    var ok = ch === q.ans;
    x.b.appendChild(el('div', 'res ' + (ok ? 'g' : 'r'), ok ? (en ? '✓ Correct! +10 ⭐' : '✓ सही! +10 ⭐') : (en ? '✗ Wrong. Correct answer: ' : '✗ ग़लत। सही उत्तर: ') + 'ABCD'[q.ans] + ') ' + opts[q.ans] + (en ? ' · for trying +2 ⭐' : ' · कोशिश +2 ⭐')));
    var fx = en && q.factEn ? q.factEn : q.fact;
    if (fx) x.b.appendChild(el('div', 'expl', '💡 ' + fx));
  }
  x.b.appendChild(metaLine(m)); return x.row;
};
R.summary = function (m) {
  var frag = document.createDocumentFragment(), x = bubbleRow(m);
  var en = m.L === 'en';
  x.b.appendChild(el('div', 'big', en ? m.d.c + ' of ' + m.d.n + ' correct · +' + m.d.pts + ' ⭐' : m.d.n + ' में ' + m.d.c + ' सही · +' + m.d.pts + ' ⭐'));
  x.b.appendChild(el('div', 'note', m.d.c === m.d.n ? TM(m, 'शानदार! पूरा दौर सही।', 'Excellent! The whole round correct.') : m.d.c >= m.d.n / 2 ? TM(m, 'बढ़िया! ग़लत वाले एक बार और देख लीजिए।', 'Good! Look at the wrong ones once more.') : TM(m, 'कोई बात नहीं, दोबारा अभ्यास से पक्का होगा।', 'No problem, practice again and it will stick.')));
  x.b.appendChild(metaLine(m)); frag.appendChild(x.row);
  var src = m.d.src || {}, items = src.keys ? [] : [{ label: TM(m, 'एक और दौर', 'One more round'), act: 'mcq', arg: m.d.src, cls: 'gold' }];
  if (m.d.wrong && m.d.wrong.length) items.push({ label: TM(m, 'ग़लत वाले फिर से', 'Wrong ones again'), act: 'mcqKeys', arg: m.d.wrong });
  if (src.p && src.p.t) { items.push({ label: TM(m, '🗂️ इसी टॉपिक के पिछले प्रश्न', '🗂️ Previous-year questions of this topic'), act: 'pNeed', arg: { what: 'pyq', s: src.p.s, t: src.p.t } }); items.push({ label: TM(m, '📝 वन-लाइनर', '📝 One-liners'), act: 'pNeed', arg: { what: 'one', s: src.p.s, t: src.p.t } }); }
  if (src.p && src.p.t && PK.top[src.p.t]) { var nx = pNextTopic(PK.top[src.p.t]); if (nx) items.push({ label: TM(m, '▶ अगला टॉपिक: ', '▶ Next topic: ') + tn(nx, m) + (pLocked(nx) ? ' 🔒' : ''), act: 'pT', arg: { t: nx.T.id } }); }
  items.push(MENU_CHIP(m));
  items.push({ label: TM(m, 'बस', 'Stop'), act: 'stop', cls: 'ghost' });
  frag.appendChild(chipRow(items, m)); return frag;
};
R.nf = function (m) {
  var frag = document.createDocumentFragment(), x = bubbleRow(m);
  if (m.d.en) addLines(x.b, m.L === 'en' ? 'This is not in our bank. I do not answer by guessing. Your question has been added to the \'extra study bank\' list; an answer will be added after checking. (English text covers only part of the bank; you can also ask in Hindi.)' : 'This is not in our bank in English yet. Try asking in Hindi.');
  else addLines(x.b, 'यह हमारे बैंक में नहीं है। मैं अंदाज़े से जवाब नहीं देता। आपका सवाल \'अतिरिक्त अध्ययन-बैंक\' की सूची में भेज दिया है; जाँच के बाद जवाब जुड़ेगा।');
  var tg = el('div', 'tags'); tg.appendChild(el('span', 'tag n', m.L === 'en' ? '📮 sent for checking' : '📮 जाँच के लिए भेजा')); x.b.appendChild(tg);
  x.b.appendChild(metaLine(m)); frag.appendChild(x.row);
  if (m.d.sugg && m.d.sugg.length) {
    var y = bubbleRow(m); y.b.appendChild(document.createTextNode(m.d.en || m.L === 'en' ? 'Maybe you meant:' : 'शायद आप यह पूछ रहे थे:')); y.b.appendChild(metaLine(m));
    frag.appendChild(y.row);
    frag.appendChild(chipRow(m.d.sugg.map(function (s) { return { label: s.subtopic, act: 'sub', arg: s.sub }; }), m));
  }
  return frag;
};

R.lang = function (m) {
  var frag = document.createDocumentFragment(), x = bubbleRow(m);
  addLines(x.b, 'आप किस भाषा में बात करना चाहेंगे?\nWhich language would you like to chat in?');
  x.b.appendChild(metaLine(m)); frag.appendChild(x.row);
  frag.appendChild(chipRow([{ label: 'हिंदी', act: 'lang', arg: 'hi', cls: 'gold' }, { label: 'English', act: 'lang', arg: 'en', cls: 'gold' }], m));
  return frag;
};
R.anl = function (m) {
  var A = m.d.a, en = m.L === 'en', x = bubbleRow(m, 'wide list anl');
  x.b.appendChild(el('div', 'crumb fl', m.d.crumb));
  x.b.appendChild(el('div', 'main', m.d.title));
  if (A.fallback) x.b.appendChild(el('div', 'note', en ? 'Our trend analysis has no rows for ' + m.d.ex + ' in this subject. Below are the most-asked subtopics across all exams:' : m.d.ex + ' के लिए इस विषय का रुझान-विश्लेषण हमारे पास नहीं है। नीचे सभी परीक्षाओं में सबसे ज़्यादा पूछे गए उप-टॉपिक हैं:'));
  else {
    var s = el('div', 'stats');
    [[A.A, en ? 'very important' : 'बहुत ज़रूरी'], [A.B, en ? 'important' : 'ज़रूरी'], ['≈' + A.sumQ, en ? 'Qs per paper' : 'प्रश्न/पेपर']].forEach(function (p) { var d = el('div'); d.appendChild(el('b', '', String(p[0]))); d.appendChild(el('small', '', p[1])); s.appendChild(d); });
    x.b.appendChild(s);
    x.b.appendChild(el('div', 'note', en ? 'On average about ' + A.sumQ + ' questions per paper come from this subject.' : 'औसत लगभग ' + A.sumQ + ' प्रश्न हर पेपर इस विषय से आते हैं।'));
  }
  A.top.forEach(function (t, i) {
    var p = el('p'); p.appendChild(el('b', '', (i + 1) + '.')); p.appendChild(document.createTextNode(t.subtopic + ' '));
    p.appendChild(el('em', '', A.fallback ? (en ? '· asked ' + t.asked + '×' : '· ' + t.asked + ' बार पूछा गया')
      : (en ? '· avg ' + t.q + ' Q/paper · ' + (TREND_EN[t.trend] || t.trend) : '· औसत ' + t.q + ' प्रश्न/पेपर · ' + t.trend)));
    x.b.appendChild(p);
  });
  x.b.appendChild(metaLine(m)); return x.row;
};
R.extopic = function (m) {
  var E = m.d.E, ui = m.L === 'en', x = bubbleRow(m, 'wide extopic'), all = !!m.d.all;
  x.b.appendChild(el('div', 'crumb fl', '🗂️ ' + E.exam + ' › ' + E.topic));
  x.b.appendChild(el('div', 'main', E.total ? (ui ? E.exam + ' has asked ' + E.total + ' questions on ' + E.topic + ' so far' : E.exam + ' ने “' + E.topic + '” पर अब तक ' + E.total + ' प्रश्न पूछे हैं')
    : (ui ? 'No question tagged ' + E.exam + ' on ' + E.topic + ' was found in this trial bank (History, Polity, Biology).' : 'इस ट्रायल-बैंक (इतिहास, राजव्यवस्था, जीव विज्ञान) में “' + E.topic + '” पर ' + E.exam + ' के टैग वाला प्रश्न नहीं मिला।')));
  var ys = Object.keys(E.years).sort().reverse();
  if (ys.length) { var yw = el('div', 'years'); ys.forEach(function (y) { var c = el('span', 'yr'); c.appendChild(el('b', '', y)); c.appendChild(el('small', '', '× ' + E.years[y])); yw.appendChild(c); }); x.b.appendChild(yw);  var ysum = ys.reduce(function (s, y) { return s + E.years[y]; }, 0); if (ysum > E.total) x.b.appendChild(el('div', 'note', ui ? 'Year counts are appearances: one question repeated in several shifts is counted each time (' + ysum + ' appearances).' : 'वर्ष-गिनती = कितनी बार आया: एक प्रश्न कई पालियों में दोहराया गया हो तो हर बार गिना (कुल ' + ysum + ' बार)।')); }
  if (E.trend) x.b.appendChild(el('div', 'trend', '📈 ' + E.exam + ': ' + E.trend.word + ', ' + (ui ? 'avg ' + E.trend.q + ' Q/paper, trend ' + E.trend.trend : 'औसत ' + E.trend.q + ' प्रश्न हर पेपर, रुझान ' + E.trend.trend)));
  E.list.slice(0, all ? E.list.length : 5).forEach(function (q, i) { x.b.appendChild(renderPq(q, m, 'e' + i, ui)); });
  if (!all && E.list.length > 5) { var mb = el('button', 'reveal wide', (ui ? 'Show ' : 'बाकी ') + (E.list.length - 5) + (ui ? ' more ▾' : ' प्रश्न दिखाएँ ▾')); mb.onclick = function () { if (RO) return; m.d.all = true; saveChat(); rerender(m); }; x.b.appendChild(mb); }
  if (E.total > E.list.length && all) x.b.appendChild(el('div', 'note', (ui ? 'Showing the latest ' : 'सबसे नए ') + E.list.length + (ui ? ' of ' : ' दिखाए, कुल ') + E.total));
  if (E.others) x.b.appendChild(el('div', 'note', ui ? 'Other exams have ' + E.others + ' more questions on the same topic.' : 'इसी टॉपिक पर दूसरी परीक्षाओं के ' + E.others + ' प्रश्न और हैं।'));
  x.b.appendChild(metaLine(m)); return x.row;
};
R.likely = function (m) {
  var L = m.d.L, ui = m.L === 'en', x = bubbleRow(m, 'wide list likely');
  x.b.appendChild(el('div', 'main', (ui ? '🔮 Likely in the next ' : '🔮 आगामी ') + L.exam + (ui ? ' exam' : ' परीक्षा के संभावित बिंदु') + (m.d.topic ? ' · ' + m.d.topic : '')));
  x.b.appendChild(el('div', 'note', ui ? 'From our analysis of previous papers, not a guess: points asked again and again in other exams but not yet in this one come first, then points this exam keeps repeating.' : 'यह अंदाज़ा नहीं, पिछले पेपरों का विश्लेषण है: पहले वे बिंदु जो दूसरी परीक्षाओं में बार-बार पूछे गए पर इस परीक्षा में अभी तक नहीं, फिर वे जिन्हें यही परीक्षा दोहराती है।'));
  if (!L.oneliners.length) x.b.appendChild(el('div', 'note', ui ? 'Not enough data for this topic.' : 'इस टॉपिक पर विश्लेषण के लिए पर्याप्त डेटा नहीं है।'));
  L.oneliners.forEach(function (f, i) {
    var p = el('p'); p.appendChild(el('b', '', (i + 1) + '.')); p.appendChild(document.createTextNode(f.text + ' '));
    p.appendChild(el('em', '', f.inEx ? (ui ? '(asked in this exam ' + f.inEx + '×)' : '(इसी परीक्षा में ' + f.inEx + ' बार)') : (ui ? '(other exams ' + f.other + '×, not yet here)' : '(दूसरी परीक्षाओं में ' + f.other + ' बार, यहाँ अभी नहीं)')));
    x.b.appendChild(p); x.b.appendChild(examTags(f.tags, m, 'l' + i, ui));
  });
  x.b.appendChild(metaLine(m)); return x.row;
};
function showExamTopic(E) {
  if (E.subs && E.subs.length) AI.ctx = E.exam + ' › ' + E.topic;
  say({ k: 'extopic', d: { E: E } });
  var items = [];
  if (E.subs && E.subs.length) items.push({ label: T('🔮 आगामी परीक्षा के संभावित प्रश्न बताऊँ?', '🔮 Show likely questions for the next exam?'), act: 'likely', arg: { subs: E.subs, code: E.code, topic: E.topic }, cls: 'gold' });
  if (E.subs && E.subs.length) items.push({ label: T('🎯 इस टॉपिक के MCQ', '🎯 MCQs of this topic'), act: 'mcq', arg: { sub: E.subs } });
  items.push(MENU_CHIP());
  return say({ k: 'chips', d: { items: items } });
}
function renderMsg(m) {
  var f = (R[m.k] || R.text)(m);
  var wrap = el('div'); wrap.dataset.id = m.id; wrap.appendChild(f);
  return wrap;
}
var lastDay = '';
function append(m) {
  var dk = new Date(m.t).toDateString();
  if (dk !== lastDay) { lastDay = dk; var s = el('div', 'daysep'); s.appendChild(el('span', '', dk === new Date().toDateString() ? T('आज', 'Today') : dLabel(m.t))); chatEl.appendChild(s); }
  chatEl.appendChild(renderMsg(m)); scrollEnd();
}
function rerender(m) {
  var old = chatEl.querySelector('[data-id="' + m.id + '"]'); if (!old) return;
  old.replaceWith(renderMsg(m));
}
function push(m) { m.id = m.id || ('m' + Date.now().toString(36) + Math.random().toString(36).slice(2, 6)); m.t = m.t || Date.now(); m.from = m.from || 'bot'; if (m.from === 'bot' && !m.L) m.L = ST.lang === 'en' ? 'en' : 'hi'; CHAT.push(m); saveChat(); if (!RO) append(m); return m; }
function me(text) { // a chip worded in the bot's voice is echoed in the student's voice
  text = String(text).replace(/दिखाऊँ\?/g, 'दिखाइए').replace(/कराऊँ\?/g, 'कराइए').replace(/बताऊँ\?/g, 'बताइए').replace(/देखूँ\?/g, 'दिखाइए').replace(/^(Shall I show|Show) (.*)\?$/, 'Show $2').replace(/^Shall I (.*)\?$/, '$1');
  return push({ from: 'me', k: 'text', d: { text: text } });
}

// bot messages go through a queue with a short typing indicator (350–600 ms)
var sayQ = Promise.resolve();
function say(m, fast) {
  sayQ = sayQ.then(function () {
    if (RO) return push(m);
    var t = el('div', 'row bot typing'), b = el('div', 'bub'), d = el('div', 'dots');
    d.appendChild(el('i')); d.appendChild(el('i')); d.appendChild(el('i')); b.appendChild(d); t.appendChild(b);
    chatEl.appendChild(t); scrollEnd();
    return sleep(fast ? 250 : (REDUCED ? 300 : 350 + Math.random() * 250)).then(function () { t.remove(); return push(m); });
  });
  return sayQ;
}

/* ---------------- onboarding ---------------- */
var YEARS = ['पहले']; for (var y = 2000; y <= 2010; y++) YEARS.push(String(y)); YEARS.push('बाद');
var STEPS = [
  { f: 'name', q: 'शुरू करने से पहले आपको थोड़ा जान लूँ। आपका नाम क्या है? नीचे लिखकर भेजिए।', qe: 'Before we start, let me know you a little. What is your name? Type it below.' },
  { f: 'exam', q: 'आप किस परीक्षा की तैयारी कर रहे हैं?', qe: 'Which exam are you preparing for?', opts: EXAMS, en: ['Bihar Daroga (SI)', 'Bihar Constable', 'SSC GD', 'SSC CGL', 'RRB NTPC', 'SSC CHSL/MTS', 'Other'] },
  { f: 'birth', q: 'आपका जन्म-वर्ष?', qe: 'Your birth year?', opts: YEARS, en: ['Before'].concat(YEARS.slice(1, -1), ['After']) },
  { f: 'gender', q: 'लिंग?', qe: 'Gender?', opts: ['पुरुष', 'महिला', 'अन्य'], en: ['Male', 'Female', 'Other'] },
  { f: 'cat', q: 'आपकी श्रेणी?', qe: 'Your category?', opts: ['सामान्य', 'EWS', 'BC', 'EBC', 'SC', 'ST'], en: ['General', 'EWS', 'BC', 'EBC', 'SC', 'ST'] },
  { f: 'state', q: 'आप किस राज्य से हैं?', qe: 'Which state are you from?', opts: ['बिहार', 'उत्तर प्रदेश', 'झारखंड', 'पश्चिम बंगाल', 'अन्य'], en: ['Bihar', 'Uttar Pradesh', 'Jharkhand', 'West Bengal', 'Other'] },
  { f: 'edu', q: 'आपकी शिक्षा?', qe: 'Your education?', opts: ['10वीं', '12वीं', 'स्नातक', 'स्नातकोत्तर'], en: ['10th', '12th', 'Graduate', 'Post-graduate'] },
  { f: 'height', q: 'आपकी लंबाई (सेमी में)?', qe: 'Your height (in cm)?', opts: ['150 से कम', '150–155', '155–160', '160–165', '165–170', '170 से ज़्यादा'], en: ['Under 150', '150–155', '155–160', '160–165', '165–170', 'Over 170'], phys: true },
  { f: 'when', q: 'आपकी परीक्षा कब है?', qe: 'When is your exam?', opts: ['3 माह में', '6 माह में', '1 साल में', 'तारीख़ नहीं आई'], en: ['In 3 months', 'In 6 months', 'In 1 year', 'No date yet'] },
  { f: 'daily', q: 'रोज़ पढ़ाई के लिए कितना समय दे सकते हैं?', qe: 'How much time can you study daily?', opts: ['15 मिनट', '30 मिनट', '60 मिनट', '2 घंटे+'], en: ['15 min', '30 min', '60 min', '2 hours+'] }
];
function physical() { var e = ST.profile.exam; return !e || /दरोगा|सिपाही|GD/.test(e); }
function stepList() { return STEPS.filter(function (s) { return !s.phys || physical(); }); }
function askStep() {
  var list = stepList(), i = ST.onbStep;
  if (i >= list.length) return finishOnb();
  var s = list[i];
  var en = ST.lang === 'en';
  say({ k: 'onbq', d: { f: s.f, q: en ? s.qe : s.q, opts: s.opts || null, lbl: en && s.en ? s.en : null, n: i + 1, total: list.length } });
  if (s.f === 'name') setTimeout(function () { $('inp').placeholder = T('अपना नाम लिखिए…', 'Type your name…'); }, 400);
}
function curStep() { return ST.onb === 'active' ? stepList()[ST.onbStep] : null; }
function onbAnswer(f, v, typed, label) {
  var s = curStep(); if (!s || s.f !== f) return;
  if (v != null) { ST.profile[f] = v; if (typed) { /* user bubble already shown */ } else me(label || v); }
  else me(label || T('छोड़ें', 'Skip'));
  if (f === 'name') { $('inp').placeholder = T('कुछ भी पूछिए…', 'Ask anything…'); if (v) paintWatermark(); }
  ST.onbStep++; saveState(); askStep();
}
function finishOnb() {
  ST.onb = 'done'; saveState(); paintWatermark();
  var first = !ST.profilePts; ST.profilePts = true; saveState();
  say({ k: 'text', d: { text: T('बहुत बढ़िया' + (uname() ? ', ' + uname() : '') + '! प्रोफ़ाइल पूरी हुई। ' + (first ? '+50 ⭐' : '✓') + '\nआगे यही प्रोफ़ाइल आपके लिए सही भर्ती-सूचनाएँ (vacancy alerts) चुनने में भी काम आएगी।',
    'Great' + (uname() ? ', ' + uname() : '') + '! Profile complete. ' + (first ? '+50 ⭐' : '✓') + '\nThis profile will also help pick the right vacancy alerts for you.') } })
    .then(function () { if (first) addPts(50); personalStart(); });
}
function personalStart() { menu(); }
/* ---------------- guided flow (mind-map style) ---------------- */
function MENU_CHIP(m) { return { label: m ? TM(m, '🧭 मेन्यू', '🧭 Menu') : T('🧭 मेन्यू', '🧭 Menu'), act: 'menu', cls: 'ghost', once: false }; }
function WHAT(w) { return w === 'mcq' ? T('MCQ अभ्यास', 'MCQ practice') : w === 'pyq' ? T('पुराने प्रश्न (PYQ)', 'Previous questions (PYQ)') : T('वन-लाइनर', 'One-liners'); }
function crumbOf(parts) { return parts.filter(Boolean).join(' › '); }
function menu() {
  if (PK.on) return pHome();
  var nm = uname(), ex = examName();
  say({ k: 'chips', d: { text: T((nm ? nm + ', ' : '') + 'पहले क्या करना चाहेंगे?', (nm ? nm + ', w' : 'W') + 'hat would you like to do first?'), items: [
    { label: T('📊 ' + (ex ? ex + ' का' : 'परीक्षा का') + ' विश्लेषण देखूँ', '📊 See ' + (ex ? ex : 'exam') + ' analysis'), act: 'fAnalysis', cls: 'gold' },
    { label: T('📖 सीधे पढ़ूँ', '📖 Study directly'), act: 'fStudy', cls: 'gold' },
    { label: T('❓ कुछ भी पूछूँ', '❓ Ask anything'), act: 'free', once: false }] } });
}
function subjChips(act, base) {
  return SUBJ_CODE.map(function (c) { return { label: subjLabel(c[1]), act: act, arg: Object.assign({}, base, { S: c[0], sn: c[1] }) }; });
}
function askAnalysisSubject() {
  say({ k: 'chips', d: { crumb: T('विश्लेषण', 'Analysis'), text: T('किस विषय का विश्लेषण?', 'Analysis of which subject?'),
    note: T('बाकी विषय जल्द खुलेंगे।', 'Other subjects open later.'), items: subjChips('fAnSubj', {}).concat([MENU_CHIP()]) } });
}
function showAnalysis(a) {
  var code = examCode(), ex = examName() || T('बिहार दरोगा', 'Bihar Daroga (SI)');
  call('subjectAnalysis', code, a.S).then(function (A) {
    var cr = crumbOf([T('विश्लेषण', 'Analysis'), subjLabel(a.sn)]);
    say({ k: 'anl', d: { a: A, ex: ex, crumb: cr, title: T(ex + ': ' + a.sn + ' का विश्लेषण', ex + ': ' + subjLabel(a.sn) + ' analysis') } });
    var items = A.top.map(function (t) { return { label: t.subtopic, act: 'fAnSub', arg: { S: a.S, sn: a.sn, subs: [t.sub], name: t.subtopic, topic: t.topic } }; });
    items.push({ label: T('↩ दूसरा विषय', '↩ Another subject'), act: 'fAnalysis', cls: 'ghost' });
    items.push(MENU_CHIP());
    say({ k: 'chips', d: { crumb: cr, text: T('किस टॉपिक पर काम करें? छूकर चुनिए:', 'Which topic to work on? Tap to choose:'), items: items } });
  });
}
function askWhatForSub(a) {
  var ex = examName();
  var base = { S: a.S, sn: a.sn, subs: a.subs, crumb: crumbOf([subjLabel(a.sn), a.topic, a.name]) };
  var study = a.root === 'study';
  say({ k: 'chips', d: { crumb: study ? base.crumb : crumbOf([T('विश्लेषण', 'Analysis'), subjLabel(a.sn), a.name]), text: T('इस टॉपिक में क्या करें?', 'What to do in this topic?'), items: [
    { label: WHAT('one'), act: 'deliver', arg: Object.assign({ what: 'one' }, base), cls: 'gold' },
    { label: WHAT('mcq'), act: 'deliver', arg: Object.assign({ what: 'mcq' }, base), cls: 'gold' },
    { label: ex ? T(ex + ' के पुराने प्रश्न', 'Previous ' + ex + ' questions') : WHAT('pyq'), act: 'deliver', arg: Object.assign({ what: 'pyq' }, base) },
    study ? MENU_CHIP() : { label: T('↩ दूसरा विषय', '↩ Another subject'), act: 'fAnalysis', cls: 'ghost' }] } });
}
function askWhat() {
  say({ k: 'chips', d: { crumb: T('पढ़ाई', 'Study'), text: T('क्या पढ़ना है?', 'What would you like to study?'), items: [
    { label: WHAT('one'), act: 'fWhat', arg: { what: 'one' }, cls: 'gold' }, { label: WHAT('mcq'), act: 'fWhat', arg: { what: 'mcq' }, cls: 'gold' },
    { label: WHAT('pyq'), act: 'fWhat', arg: { what: 'pyq' }, cls: 'gold' }, MENU_CHIP()] } });
}
function askSubject(a) {
  say({ k: 'chips', d: { crumb: crumbOf([T('पढ़ाई', 'Study'), WHAT(a.what)]), text: T('कौन-सा विषय?', 'Which subject?'),
    note: T('बाकी विषय जल्द खुलेंगे।', 'Other subjects open later.'), items: subjChips('fSubj', { what: a.what }).concat([MENU_CHIP()]) } });
}
function askTopic(a) {
  var off = a.off || 0;
  if (!a.chap) return call('chapsOf', a.S, examCode()).then(function (ch) {
    var items = ch.map(function (c) { return { label: c.chap, act: 'fSubj', arg: Object.assign({}, a, { chap: c.chap, off: 0 }) }; });
    items.push(MENU_CHIP());
    say({ k: 'chips', d: { crumb: crumbOf([T('पढ़ाई', 'Study'), WHAT(a.what), subjLabel(a.sn)]), text: T('कौन-सा अध्याय?', 'Which chapter?'), items: items } });
  });
  call('topicsOfChap', a.S, a.chap, examCode()).then(function (list) {
    var items = list.slice(off, off + 8).map(function (t) { return { label: t.topic, act: 'fTopic', arg: { what: a.what, S: a.S, sn: a.sn, topic: t.topic } }; });
    if (list.length > off + 8) items.push({ label: T('और टॉपिक ▾', 'More topics ▾'), act: 'fSubj', arg: Object.assign({}, a, { off: off + 8 }), cls: 'ghost' });
    items.push(MENU_CHIP());
    say({ k: 'chips', d: { crumb: crumbOf([T('पढ़ाई', 'Study'), WHAT(a.what), subjLabel(a.sn), a.chap]),
      text: off ? T('और टॉपिक (' + (off + 1) + '–' + Math.min(list.length, off + 8) + ' / ' + list.length + '):', 'More topics (' + (off + 1) + '–' + Math.min(list.length, off + 8) + ' of ' + list.length + '):')
        : T('कौन-सा टॉपिक? (परीक्षा में ज़्यादा पूछे जाने वाले पहले)', 'Which topic? (most-asked in your exam first)'), items: items } });
  });
}
function askPart(a) {
  call('subsOfTopic', a.S, a.topic, examCode()).then(function (subs) {
    var crumb = crumbOf([subjLabel(a.sn), a.topic]);
    if (!subs.length) return say({ k: 'text', d: { text: T('इस टॉपिक में अभी सामग्री नहीं है।', 'No material in this topic yet.') } });
    if (subs.length === 1) return deliver({ what: a.what, S: a.S, sn: a.sn, subs: [subs[0].sub], crumb: crumbOf([crumb, subs[0].subtopic]) });
    var items = subs.map(function (x) { return { label: x.subtopic, act: 'deliver', arg: { what: a.what, S: a.S, sn: a.sn, subs: [x.sub], crumb: crumbOf([crumb, x.subtopic]) } }; });
    items.push({ label: T('पूरा टॉपिक', 'Whole topic'), act: 'deliver', arg: { what: a.what, S: a.S, sn: a.sn, subs: subs.map(function (x) { return x.sub; }), crumb: crumb }, cls: 'gold' });
    items.push(MENU_CHIP());
    say({ k: 'chips', d: { crumb: crumbOf([T('पढ़ाई', 'Study'), WHAT(a.what), subjLabel(a.sn), a.topic]), text: T('कौन-सा हिस्सा?', 'Which part?'), items: items } });
  });
}
function compactExam(ex) {
  if (!ex) return '';
  var l = String(ex).split('|').map(function (t) { return t.trim().replace(/^(BPSSC|BPSC|CSBC) बिहार/, 'बिहार').replace(/\s*\((\d+)\)$/, ' ×$1'); }).filter(Boolean);
  l.sort(function (p, q) { return (/दरोगा|सिपाही/.test(q) ? 1 : 0) - (/दरोगा|सिपाही/.test(p) ? 1 : 0); });
  return l.length ? l[0] + (l.length > 1 ? ' +' + (l.length - 1) : '') : '';
}
function deliver(a) {
  if (a.what === 'mcq') return startRound({ sub: a.subs, crumb: a.crumb });
  if (a.what === 'pyq') return showPyqs(a.subs, true, a.crumb);
  var off = a.off || 0;
  call('oneLiners', a.subs, 8, off).then(function (r) {
    if (!r.list.length) return say({ k: 'chips', d: { text: T('इस हिस्से के और वन-लाइनर अभी बैंक में नहीं हैं।', 'No more one-liners for this part in the bank yet.'), items: [MENU_CHIP()] } });
    say({ k: 'list', d: { crumb: a.crumb, off: off, title: T('वन-लाइनर ' + (off + 1) + '–' + (off + r.list.length) + ' / ' + r.total + ' (सबसे ज़्यादा पूछे गए पहले)', 'One-liners ' + (off + 1) + '–' + (off + r.list.length) + ' of ' + r.total + ' (most-asked first)'),
      note: ST.lang === 'en' && r.list.some(function (f) { return !f.en; }) ? 'English version of some facts is not ready yet; those are shown in Hindi.' : '',
      items: r.list.map(function (f) { return { text: f.text, en: f.en, asked: f.asked, book: f.book, ex: compactExam(f.exams) }; }) } });
    goalTick();
    var items = [MENU_CHIP()];
    if (r.total > off + 8) items.push({ label: T('और दिखाओ', 'Show more'), act: 'deliver', arg: Object.assign({}, a, { off: off + 8 }), cls: 'gold' });
    items.push({ label: T('🎯 इसका MCQ', '🎯 MCQ on this'), act: 'deliver', arg: Object.assign({}, a, { what: 'mcq', off: 0 }) });
    items.push({ label: T('पुराने प्रश्न', 'Previous questions'), act: 'deliver', arg: Object.assign({}, a, { what: 'pyq', off: 0 }) });
    say({ k: 'chips', d: { items: items } });
  });
}
var SUBJ_RX = [['HIS', 'इतिहास', /(इतिहास|history)/i], ['POL', 'राजव्यवस्था', /(राजव्यवस्था|राज्यव्यवस्था|राजनीति|संविधान|polity|constitution)/i], ['BIO', 'जीव विज्ञान', /(जीव ?विज्ञान|biology|bio)/i]];
function subjOnly(rest) {
  for (var i = 0; i < SUBJ_RX.length; i++) {
    var m = rest.match(SUBJ_RX[i][2]); if (!m) continue;
    var left = rest.replace(m[0], '').replace(/[\s,.?!:-]+/g, ' ').replace(/(^| )(के|का|की|में|से|पर|of|on|in|for|the)(?= |$)/gi, ' ').trim();
    if (!left) return { S: SUBJ_RX[i][0], sn: SUBJ_RX[i][1] };
  }
  return null;
}

/* ---------------- actions ---------------- */
var SHOWN_PYQ = {};
function act(a, arg, label) {
  if (PK.on && PA[a]) return PA[a](arg, label);
  switch (a) {
    case 'lang': return chooseLang(arg, label);
    case 'onb': return onbAnswer(arg.f, arg.v, false, label);
    case 'onbLater':
      me(label); ST.onb = 'later'; saveState(); $('inp').placeholder = T('कुछ भी पूछिए…', 'Ask anything…');
      say({ k: 'text', d: { text: T('ठीक है! प्रोफ़ाइल कभी भी ☰ › मेरी प्रोफ़ाइल से भर सकते हैं।', 'OK! You can fill the profile any time from ☰ › My profile.') } }); personalStart(); return;
    case 'menu': me(label); return menu();
    case 'fAnalysis': me(label); return askAnalysisSubject();
    case 'fAnSubj': me(label); return showAnalysis(arg);
    case 'fAnSub': me(label); return askWhatForSub(arg);
    case 'fStudy': me(label); return askWhat();
    case 'fWhat': me(label); return askSubject(arg);
    case 'fSubj': me(label); return askTopic(arg);
    case 'fTopic': me(label); return askPart(arg);
    case 'deliver': me(label); return deliver(arg);
    case 'fChap': me(label); return call('topicsOfChap', arg.S, arg.chap, examCode()).then(function (t) { chapEntry(Object.assign({}, arg, { topics: t })); });
    case 'fTopicE': me(label); return call('topicInfo', arg.S, arg.topic, examCode()).then(topicEntry);
    case 'fSubjE': me(label); return call('chapsOf', arg.S, examCode()).then(function (c) { subjEntry({ S: arg.S, sn: arg.sn, chaps: c }); });
    case 'fCatalog': me(label); return catalogFetch();
    case 'topicPyq': me(label); return call('subsOfTopic', arg.S, arg.topic, examCode()).then(function (l) { showPyqs(l.map(function (x) { return x.sub; }), true, arg.crumb); });
    case 'sub': me(label); return showSub(arg);
    case 'one': me(label); return showSub(arg);
    case 'mcq': me(label); if (PK.on && arg && arg.p) return pMcq(arg.p); if (PK.on && !arg) return PA.pQuick(null, ''); return startRound(arg || { exam: examCode() });
    case 'mcqKeys': me(label); if (PK.on) return pRoundByKeys(arg); return call('mcqByKeys', arg.slice(0, 5)).then(function (qs) { runRound(qs, { exam: examCode() }); });
    case 'stop': me(label); return say({ k: 'chips', d: { text: T('ठीक है! जब मन हो, कुछ भी पूछिए या MCQ अभ्यास कीजिए। 👍', 'OK! Whenever you like, ask anything or practise MCQs. 👍'), items: [MENU_CHIP()] } });
    case 'free': $('inp').focus(); return;
    case 'fact': me(label); return call('factByKey', arg).then(function (f) {
      if (!f) return;
      Promise.all([call('subOut', f.sub, examCode()), call('pyqsForFacts', [f.key], examCode(), 12)]).then(function (v) { showAnswer({ type: 'answer', lang: 'hi', main: f, support: [], subInfo: v[0], curiosity: null, pyqs: v[1].list, pyqTotal: v[1].total }, true); });
    });
    case 'examPyq': me(label); return showPyqs(arg, true);
    case 'retype': me(label); return routeText(arg, null);
    case 'examTopicSub': me(label); return call('examTopic', (arg.word || EXAM_WORD[arg.code] || 'दरोगा') + ' में ' + arg.sub + ' के प्रश्न', examCode()).then(function (E) { if (E && E.kind === 'examTopic') showExamTopic(E); });
    case 'likely': me(label); return call('likely', arg.subs, arg.code, 8).then(function (L) { say({ k: 'likely', d: { L: L, topic: arg.topic } }); var keys = L.mcq.map(function (q) { return q.key; }); say({ k: 'chips', d: { items: (keys.length ? [{ label: T('🎯 इन बिंदुओं पर ' + keys.length + ' MCQ अभ्यास', '🎯 Practise ' + keys.length + ' MCQs on these'), act: 'mcqKeys', arg: keys, cls: 'gold' }] : []).concat([MENU_CHIP()]) } }); });
    case 'simPyq': me(label); return showPyqs(arg, false);
    case 'morePyq': me(label); return showPyqs(arg.subs, !!arg.ex, arg.crumb);
    case 'retry': me(label); if (PK.on) return pRoundByKeys(ST.wrong.map(function (w) { return w.k; }).reverse()); return call('mcqByKeys', ST.wrong.map(function (w) { return w.k; }).slice(0, 5)).then(function (qs) { runRound(qs, { exam: examCode() }); });
  }
}
function showSub(sub) {
  Promise.all([call('oneLiners', sub, 5), call('subOut', sub, examCode())]).then(function (r) {
    var items = r[0], si = r[1], ex = examName();
    items = items.list;
    var tr = si.trend && ex ? T('📈 ' + ex + ': ' + si.trend.word + ', औसत ' + si.trend.q + ' प्रश्न हर पेपर, रुझान ' + si.trend.trend, '📈 ' + ex + ': ' + wEn(si.trend.word) + ', avg ' + si.trend.q + ' questions per paper, trend ' + wEn(si.trend.trend)) : '';
    say({ k: 'list', d: { crumb: subjLabel(si.subj) + ' › ' + si.topic + ' › ' + si.subtopic, title: si.subtopic + T(': सबसे ज़्यादा पूछे गए वन-लाइनर', ': most-asked one-liners'),
      items: items.map(function (f) { return { text: f.text, en: f.en, asked: f.asked, book: f.book, ex: compactExam(f.exams) }; }), trend: tr } });
    goalTick();
    say({ k: 'chips', d: { items: [
      { label: T('🎯 इस टॉपिक का MCQ', '🎯 MCQ on this topic'), act: 'mcq', arg: { sub: sub }, cls: 'gold' },
      { label: (ex ? T(ex + ' में पूछे गए प्रश्न', 'Asked in ' + ex) : T('पूछे गए प्रश्न', 'Asked questions')), act: 'examPyq', arg: sub },
      MENU_CHIP()] } });
  });
}
function showPyqs(sub, byExam, crumb) {
  var ex = examName(), code = examCode(), key = String(sub), arr = Array.isArray(sub) && sub.length > 1;
  var strictEx = !!(byExam && ex), unit = arr ? T('टॉपिक', 'topic') : T('उप-टॉपिक', 'subtopic');
  var exclude = Object.keys(SHOWN_PYQ[key] || {});
  call('pyqForSub', sub, { exam: strictEx ? code : null, strict: true, n: 3, exclude: exclude }).then(function (r) {
    return call('subOut', sub, code).then(function (si) {
      var cr = crumb || (subjLabel(si.subj) + ' › ' + si.topic + ' › ' + si.subtopic);
      if (r.none) {
        var it = [];
        if (r.others) it.push({ label: T('इसी ' + unit + ' के दूसरी परीक्षाओं के प्रश्न', 'Same ' + unit + ', other exams'), act: 'morePyq', arg: { subs: sub, ex: false, crumb: cr }, cls: 'gold' });
        if (!arr && r.topicExam) it.push({ label: T('पूरे टॉपिक “' + r.topic + '” के ' + ex + ' प्रश्न (' + r.topicExam + ')', ex + ' questions of the whole topic “' + r.topic + '” (' + r.topicExam + ')'), act: 'topicPyq', arg: { S: r.S, topic: r.topic, crumb: crumbOf([subjLabel(si.subj), r.topic]) } });
        it.push(MENU_CHIP());
        return say({ k: 'chips', d: { crumb: cr, text: T('इस ' + unit + ' से ' + ex + ' में अभी तक सीधा प्रश्न नहीं मिला।', 'No direct ' + ex + ' question from this ' + unit + ' so far.'), items: it } });
      }
      if (!r.list.length) return say({ k: 'chips', d: { crumb: cr, text: T('इस ' + unit + ' के और प्रश्न अभी बैंक में नहीं हैं।', 'No more questions from this ' + unit + ' in the bank yet.'),
        items: (strictEx ? [{ label: T('दूसरी परीक्षाओं के प्रश्न', 'Other exams'), act: 'morePyq', arg: { subs: sub, ex: false, crumb: cr }, cls: 'gold' }] : []).concat([{ label: T('MCQ अभ्यास', 'MCQ practice'), act: 'mcq', arg: { sub: sub, crumb: cr } }, MENU_CHIP()]) } });
      SHOWN_PYQ[key] = SHOWN_PYQ[key] || {}; r.list.forEach(function (q) { SHOWN_PYQ[key][q.key] = 1; });
      var title = strictEx ? T(ex + ' में पूछे गए प्रश्न', 'Asked in ' + ex) : T('इस ' + unit + ' से पूछे गए प्रश्न', 'Questions asked from this ' + unit);
      say({ k: 'pyqs', d: { crumb: cr, title: title, note: '', list: r.list } });
      var it2 = [MENU_CHIP(), { label: strictEx ? T('और ' + ex + ' प्रश्न', 'More ' + ex + ' questions') : T('और प्रश्न', 'More questions'), act: 'morePyq', arg: { subs: sub, ex: strictEx, crumb: cr }, cls: 'gold' }];
      if (strictEx) it2.push({ label: T('मिलते-जुलते PYQ (दूसरी परीक्षाएँ)', 'Similar PYQs (other exams)'), act: 'morePyq', arg: { subs: sub, ex: false, crumb: cr } });
      it2.push({ label: T('MCQ अभ्यास कराऊँ?', 'Practise MCQs?'), act: 'mcq', arg: { sub: sub, crumb: cr } });
      say({ k: 'chips', d: { items: it2 } });
    });
  });
}

/* ---------------- ask ---------------- */
var SMALL = {
  offtopic: function () { return T('😊 मैं केवल पढ़ाई की बात करता हूँ: इतिहास, राजव्यवस्था और जीव विज्ञान। कोई टॉपिक बताइए, या 🧭 मेन्यू से चुनिए।', '😊 I only talk about studies: History, Polity and Biology. Name a topic, or pick from the 🧭 menu.'); },
  greet: function () { return T('नमस्ते' + (uname() ? ' ' + uname() : '') + '! 🙏 इतिहास, राजव्यवस्था या जीव विज्ञान से कोई भी प्रश्न पूछिए, या MCQ अभ्यास कीजिए।', 'Hello' + (uname() ? ' ' + uname() : '') + '! 🙏 Ask any question from History, Polity or Biology, or practise MCQs.'); },
  thanks: function () { return T('आपका स्वागत है! पढ़ते रहिए, आज का लक्ष्य पूरा कीजिए। 🔥', 'You are welcome! Keep studying and finish today\'s goal. 🔥'); },
  who: function () { return T('मैं OPrep Study Bot हूँ, ALFA Academy का अध्ययन-साथी। मैं केवल ALFA के जाँचे हुए अध्ययन-बैंक से जवाब देता हूँ, इंटरनेट से नहीं।', 'I am OPrep Study Bot, ALFA Academy\'s study companion. I answer only from ALFA\'s verified study bank, not from the internet.'); },
  ok: function () { return T('👍 अगला प्रश्न पूछिए।', '👍 Ask the next question.'); }
};
/* ---- AI इरादा-परत ----
   Claude (in this trial; Gemini flash-lite through the VM relay in the app) only reads what the student means and
   rewrites it as ONE plain command the bank engine already understands. It never answers: every fact still comes from the bank.
   No AI (not granted, offline, slow) -> the old rule engine handles the raw text. */
var AI = { ns: undefined, cat: null, off: false, hist: [], ctx: '' };
function aiReady() {
  if (AI.ns === undefined) { AI.ns = null; try { if (window.claude && window.claude.use) window.claude.use('sample').then(function (x) { AI.ns = x; }).catch(function () { }); } catch (e) { } }
  return AI.off ? null : AI.ns;
}
aiReady();
function aiCatalog() {
  if (AI.cat) return Promise.resolve(AI.cat);
  return fetch('data/meta.json').then(function (r) { return r.json(); }).then(function (m) {
    var o = {}, order = [];
    m.subs.forEach(function (x, i) { var S = m.subjects[x[1]], c = (m.chap || [])[i] || ''; if (!o[S]) { o[S] = {}; order.push(S); } (o[S][c] = o[S][c] || []).indexOf(x[2]) < 0 && o[S][c].push(x[2]); });
    AI.cat = order.map(function (S) { return S + ':\n' + Object.keys(o[S]).map(function (c) { return '  ' + c + ': ' + o[S][c].join(' | '); }).join('\n'); }).join('\n');
    return AI.cat;
  });
}
var AI_RULES = [
  'You read ONE chat message a student typed to an exam-prep study bot (Bihar police / SSC level). It may be Hindi, English, Hinglish in roman script, or have voice-typing mistakes.',
  'Do NOT answer it. Rewrite it as ONE canonical command that the bot\'s search engine understands, and return only JSON: {"kind": "study|mcq|pyq|oneliner|question|catalog|locked|small", "cmd": "...", "small": "greet|thanks|ok|who|offtopic|null"}.',
  'The bank is open only for these subjects, chapters and topics (use these exact names, Devanagari):',
  '{CAT}',
  'Locked (not in this trial): भूगोल, भौतिक विज्ञान, रसायन विज्ञान, गणित, अर्थशास्त्र, रीज़निंग, समसामयिकी (करंट अफेयर्स), कंप्यूटर, हिंदी / अंग्रेज़ी भाषा.',
  'cmd formats:',
  '- wants to study / read / prepare / notes of a topic: "<topic> की तैयारी"; of a chapter: "<chapter> की तैयारी"; of a whole open subject: "<subject> की तैयारी"; two or more topics: "<topic A> + <topic B> की तैयारी" (join with " + ", because some topic names contain और). If the asked thing is a sub-part of a topic (e.g. Ashoka -> मौर्य साम्राज्य, Akbar -> मुगल साम्राज्य: शासक), use that topic. kind=study.',
  '- MCQ / quiz / practice questions: "<topic> के MCQ" (no topic named: "MCQ"). Always one exact topic name, never a chapter name; if the student named something that several topics share (e.g. संसद), write that shared word as it appears in the topic names: "संसद के MCQ". kind=mcq. Previous-year questions: "<topic> के PYQ" (or "PYQ"). kind=pyq. One-liners: "<topic> के वन-लाइनर" (or "वन-लाइनर"). kind=oneliner.',
  '- names an EXAM (दरोगा, सिपाही, SSC GD, CGL, CHSL, MTS, NTPC, Group D, CPO, UPSC, UPPSC, BPSC, BSSC, RPF, UP SI, UP पुलिस) and wants that exam\'s questions on a topic or thing ("daroga me buddh se kya pucha gaya", "CGL ke polity questions", "सिपाही में मौर्य के प्रश्न"): "<exam> में <topic or thing> के प्रश्न", keeping the exam word as the student wrote it in Devanagari or Latin (e.g. "दरोगा में बौद्ध धर्म के प्रश्न", "CGL में मौलिक अधिकार के प्रश्न"). kind=pyq. A factual question that only mentions an exam is still a factual question.',
  '- wants everything / does not know where to start: "सब कुछ पढ़ना है". kind=catalog.\n- wants notes / to study but names no subject or topic ("ek taraf se notes deejiye", "notes do", "shuru se padhao"): "नोट्स". kind=study.',
  '- only a locked subject: "<locked subject> के नोट्स". kind=locked; write the locked subject\'s name exactly as listed. A locked and an open subject together: "<locked subject> और <open subject> पढ़ना है". kind=locked.',
  '- a factual question: rewrite as one clear, complete Hindi question in the words a Hindi textbook would use, e.g. "मौलिक अधिकार संविधान के किस भाग में हैं", "इंडिका की रचना किसने की", "प्लासी का युद्ध कब हुआ" (युद्ध, not लड़ाई; रक्त, not खून; हृदय, not दिल; सर्वदाता, not सार्वभौमिक रक्तदाता). Use the short Hindi term competitive-exam books use; never add English words or brackets. Keep every name, number, year and article number exactly; do not add facts. Write it even if it belongs to a locked subject. kind=question.',
  '- greeting, thanks, ok / yes / no / not needed, who are you, or chit-chat not about studies: kind=small with small=greet|thanks|ok|who|offtopic and cmd = the message as typed.',
  '- "X nahi, Y padhna hai" (not X, Y): use only Y.',
  '- unsure: kind=question, cmd = faithful Hindi translation of the message.',
  '- Follow-ups: use the conversation below to resolve words like iske / iska / uska / is topic / aur batao / aur / next / dusra / same / pichhla, or a bare question that continues the open topic (e.g. after मौर्य साम्राज्य, "iske MCQ do" -> "मौर्य साम्राज्य के MCQ", "sansthapak kaun tha" -> "मौर्य साम्राज्य के संस्थापक कौन थे"). When the bot\'s last answer named a person or thing, write that name instead of a pronoun or role (answer "मौर्य साम्राज्य के संस्थापक चंद्रगुप्त मौर्य थे", then "uske guru kaun the" -> "चंद्रगुप्त मौर्य के गुरु कौन थे"). If the new message stands on its own, ignore the conversation.',
  'Conversation so far (oldest first):',
  '{HIST}',
  'Topic open on the screen now: {CTX}',
  'New message: {MSG}'
].join('\n');
function thinking() {
  var t = el('div', 'row bot typing'), b = el('div', 'bub'), d = el('div', 'dots');
  d.appendChild(el('i')); d.appendChild(el('i')); d.appendChild(el('i')); b.appendChild(d); t.appendChild(b);
  chatEl.appendChild(t); scrollEnd(); return t;
}
function aiRewrite(text) {
  var smp = aiReady(); if (!smp || text.length > 300) return Promise.resolve(null);
  return aiCatalog().then(function (cat) {
    var hist = AI.hist.slice(-6).map(function (h) { return '- student: ' + h.u + (h.c ? '  -> understood: ' + h.c : '') + (h.a ? '  -> bot answered: ' + h.a : ''); }).join('\n') || '(none)';
    var job = smp.json(AI_RULES.replace('{CAT}', cat).replace('{HIST}', hist).replace('{CTX}', AI.ctx || '(none)').replace('{MSG}', text), { modelTier: 'default' });
    var late = new Promise(function (res) { setTimeout(function () { res(null); }, 9000); });
    return Promise.race([job, late]);
  }).then(function (v) {
    if (!v || typeof v !== 'object') return null;
    var cmd = typeof v.cmd === 'string' ? v.cmd.replace(/[<>{}]/g, '').trim().slice(0, 200) : '';
    if (!cmd && v.kind !== 'small') return null;
    AI.hist.push({ u: text.slice(0, 160), c: v.kind === 'small' ? '' : cmd }); if (AI.hist.length > 12) AI.hist.shift();
    return { kind: String(v.kind || ''), cmd: cmd, small: v.small && v.small !== 'null' ? String(v.small) : null };
  }).catch(function (e) { if (e && (e.code === 'not_granted')) AI.off = true; return null; });
}
function handleText(text) {
  text = text.trim(); if (!text) return;
  if (PK.on) {
    me(text);
    if (ST.lang === 'hi' && P_EXAM_RX.test(text) && /(प्रश्न|सवाल|पूछ|pyq|prashn|sawal|question)/i.test(text))
      return call('examTopic', text, examCode()).then(function (E) { if (E && E.kind === 'examTopic' && E.total) return showExamTopic(E); return pRoute(text.replace(new RegExp(P_EXAM_RX.source, 'gi'), ' ')); }).catch(function () { return pRoute(text); });
    return pRoute(text);
  }
  if (!ST.lang) {
    var lc = /(hindi|हिंदी|हिन्दी|hindee)/i.test(text) ? 'hi' : /(english|eng|अंग्रेज़ी|अंग्रेजी|इंग्लिश|angrezi)/i.test(text) ? 'en' : '';
    if (lc) { var lq = null; for (var j = CHAT.length - 1; j >= 0; j--) if (CHAT[j].k === 'lang') { lq = CHAT[j]; break; } if (lq && lq.d.used == null) { lq.d.used = lc === 'hi' ? 0 : 1; saveChat(); rerender(lq); } return chooseLang(lc, text); }
    me(text); return say({ k: 'text', d: { text: 'कृपया भाषा चुनिए: हिंदी या English।\nPlease choose a language: हिंदी or English.' } });
  }
  var lw = /^(english|eng|अंग्रेज़ी|अंग्रेजी|इंग्लिश|angrezi|hindi|हिंदी|हिन्दी|hindee)(\s+(me|mein|में|mai))?(\s+(batao|bataiye|बताओ|बताइए|bolo|बोलो|karo|करो|kariye|करिए|likho|लिखो|chalo|चलो|please))?\s*[.!।]?$/i.exec(text);
  if (lw) { var want = /^(hindi|हिंदी|हिन्दी|hindee)/i.test(lw[1]) ? 'hi' : 'en'; me(text); if (ST.lang !== want) toggleLang(); else say({ k: 'text', d: { text: T('भाषा पहले से हिंदी है।', 'The language is already English.') } }, true); return; }
  var s = curStep();
  if (s && s.f === 'name') { var nm = text.replace(/[<>{}\[\]]/g, '').slice(0, 30).trim(); me(nm); return onbAnswer('name', nm, true); }
  me(text);
  if (!READY) say({ k: 'text', d: { text: T('बैंक खुल रहा है, एक पल…', 'Opening the bank, one moment…') } }, true);
  var dots = aiReady() ? thinking() : null;
  aiRewrite(text).then(function (res) {
    if (dots) dots.remove();
    if (!res) return routeText(text, null);
    if (res.kind === 'small' && SMALL[res.small]) return say({ k: 'text', d: { text: SMALL[res.small]() } });
    if (res.cmd && res.cmd !== text) say({ k: 'text', d: { text: '🧭 ' + T('समझा: ', 'Understood: ') + res.cmd } }, true);
    return routeText(res.cmd || text, res.cmd && res.cmd !== text ? text : null);
  });
}
function routeText(text, orig) {
  call('examTopic', text, examCode()).then(function (E) {
    if (!E && orig) return call('examTopic', orig, examCode());
    return E;
  }).then(function (E) {
    if (E && E.kind === 'examTopic') return showExamTopic(E);
    if (E && E.kind === 'locked') return notLiveMsg(E.subj);
    if (E && E.kind === 'choose') return say({ k: 'chips', d: { text: T('🚆 रेलवे की कौन-सी परीक्षा?', '🚆 Which railway exam?'), items: E.options.map(function (o) { return { label: o[0], act: 'retype', arg: E.text.replace(/(railway|रेलवे|rrb|आरआरबी)/i, o[1]), cls: 'gold' }; }).concat([MENU_CHIP()]) } });
    if (E && E.kind === 'examPrep') {
      if (!E.topics.length) return say({ k: 'chips', d: { text: T('🗂️ ' + E.exam + ' का टॉपिक-वार रुझान-विश्लेषण इस ट्रायल में नहीं है। किसी टॉपिक के ' + E.exam + ' प्रश्न देखने के लिए लिखिए, जैसे “' + E.exam + ' में गुप्त साम्राज्य के प्रश्न”।', '🗂️ Topic-wise trend analysis for ' + E.exam + ' is not in this trial. Type a topic, e.g. “' + E.exam + ' Gupta empire questions”.'), items: [{ label: T('📖 विषय और टॉपिक', '📖 Subjects & topics'), act: 'fCatalog', cls: 'gold' }, MENU_CHIP()] } });
      return say({ k: 'chips', d: { crumb: '🗂️ ' + E.exam, text: T('🗂️ ' + E.exam + ' की तैयारी: पिछले पेपरों के विश्लेषण से सबसे ज़्यादा पूछे जाने वाले टॉपिक (इतिहास, राजव्यवस्था, जीव विज्ञान)। छूकर उस टॉपिक के ' + E.exam + ' प्रश्न देखिए:', '🗂️ ' + E.exam + ' preparation: most-asked topics from past papers. Tap one to see its ' + E.exam + ' questions:'),
        items: E.topics.map(function (t) { return { label: t.topic + ' · ' + t.q + T(' प्रश्न/पेपर', ' Q/paper'), act: 'examTopicSub', arg: { sub: t.topic, code: E.code, word: E.exam } }; }).concat([MENU_CHIP()]) } });
    }
    if (E && E.kind === 'examOnly') return say({ k: 'chips', d: { text: T('🗂️ ' + E.exam + ' के किस टॉपिक के पिछले प्रश्न देखने हैं? टॉपिक लिखिए, जैसे “' + E.exam + ' में बौद्ध धर्म के प्रश्न” या “' + E.exam + ' में मौलिक अधिकार”।', '🗂️ Which topic\'s previous ' + E.exam + ' questions? Type a topic, e.g. “' + E.exam + ' Buddhism questions”.'), items: [MENU_CHIP()] } });
    return routeText0(text, orig);
  });
}
function routeText0(text, orig) {
  call('parseCommand', text).then(function (c) {
    if (!c) return askBank(text, orig);
    // no topic -> ask step by step; subject only -> its topic list; clear topic -> deliver directly
    if (!c.rest) return askSubject({ what: c.cmd });
    var so = subjOnly(c.rest);
    if (so) return askTopic({ what: c.cmd, S: so.S, sn: so.sn });
    var viaTopic = c.cmd === 'one' ? call('intent', 'तैयारी ' + c.rest, examCode()) : Promise.resolve(null);
    return viaTopic.then(function (I) {
    if (I && (I.kind === 'topic' || I.kind === 'chapter' || I.kind === 'subject')) return showIntent(I);
    return call('findSub', c.rest).then(function (sub) {
      if (sub == null) { return say({ k: 'chips', d: { text: T('“' + c.rest + '” टॉपिक हमारे ट्रायल-बैंक में नहीं मिला। ट्रायल में इतिहास, राजव्यवस्था और जीव विज्ञान खुले हैं।', 'Topic “' + c.rest + '” was not found in our trial bank. History, Polity and Biology are open in the trial.'), items: [{ label: T('कौन-सा विषय? चुनिए', 'Choose a subject'), act: 'fWhat', arg: { what: c.cmd }, cls: 'gold' }, MENU_CHIP()] } }); }
      if (c.cmd === 'mcq') return startRound({ sub: sub });
      if (c.cmd === 'pyq') return showPyqs(sub, true);
      return showSub(sub);
    });
    });
  });
}
function askBank(text, orig) {
  return call('intent', text, examCode()).then(function (I) {
    if (I) return showIntent(I);
    return call('ask', text, examCode()).then(function (r) {
      // the AI's rewrite found nothing: try the student's own words once
      if (r && r.type === 'notFound' && orig) return call('ask', orig, examCode()).then(function (r2) { return r2 && r2.type === 'answer' ? r2 : r; });
      return r;
    }).then(function (r) {
      if (r && r.lang === 'en' && ST.lang === 'hi') r.lang = 'hi'; // reply language = the student's choice, never the script of the query
      if (r.type === 'small') return say({ k: 'text', d: { text: SMALL[r.kind]() } });
      if (r.type === 'notFound') {
        if (r.notLive) return notLiveMsg(r.notLive);
        QUEUE.push({ text: text, time: Date.now(), lang: r.lang, status: 'pending' }); LS.set('sb_extra_queue', QUEUE);
        return say({ k: 'nf', d: { en: ST.lang === 'en', sugg: r.sugg } });
      }
      showAnswer(r);
      goalTick(); addPts(2, 'ask');
    });
  }).catch(function () { say({ k: 'text', d: { text: T('कुछ गड़बड़ हुई, दोबारा पूछिए।', 'Something went wrong, please ask again.') } }); });
}
/* ---- intent replies: topic / chapter / subject / catalog ---- */
function showIntent(I) {
  if (I.kind === 'topic') return topicEntry(I);
  if (I.kind === 'chapter') return chapEntry(I);
  if (I.kind === 'subject') { if (I.locked) say({ k: 'text', d: { text: T('🔒 ' + I.locked.hi + (I.locked.many ? ' अभी ट्रायल में नहीं खुले।' : ' अभी ट्रायल में नहीं खुला।') + ' ' + I.sn + ' खुला है, यहाँ से शुरू कीजिए:', '🔒 ' + I.locked.en + (I.locked.many ? ' are' : ' is') + ' not open in the trial yet. ' + subjLabel(I.sn) + ' is open; start here:') } }, true); return subjEntry(I); }
  if (I.kind === 'notLive') return notLiveMsg(I.subj);
  return catalog(I.list);
}
function notLiveMsg(n) {
  return say({ k: 'chips', d: { text: T('🔒 ' + n.hi + (n.many ? ' अभी ट्रायल में नहीं खुले, जल्द आएँगे।' : ' अभी ट्रायल में नहीं खुला, जल्द आएगा।') + '\nअभी इतिहास, राजव्यवस्था और जीव विज्ञान खुले हैं, इनसे कुछ भी पूछिए।', '🔒 ' + n.en + (n.many ? ' are not open in the trial yet; coming soon.' : ' is not open in the trial yet; coming soon.') + '\nHistory, Polity and Biology are open now; ask anything from them.'),
    items: [{ label: T('📖 विषय और टॉपिक', '📖 Subjects & topics'), act: 'fCatalog', cls: 'gold' }, MENU_CHIP()] } });
}
function topicEntry(I) {
  AI.ctx = I.sn + ' › ' + I.topic;
  var ex = examName() || I.exam, crumb = crumbOf([subjLabel(I.sn), I.chap, I.topic]);
  var line = T('📘 ' + I.topic + ': ' + I.subs.length + ' उप-टॉपिक, ' + fmt(I.nFacts) + ' तथ्य' + (I.q ? ', ' + ex + ' में औसत ' + I.q + ' प्रश्न/पेपर' : ''),
    '📘 ' + I.topic + ': ' + I.subs.length + ' subtopics, ' + fmt(I.nFacts) + ' facts' + (I.q ? ', avg ' + I.q + ' questions per paper in ' + ex : ''));
  var subs = I.subs.slice();
  if (I.focus != null) subs.sort(function (a, b) { return (b.sub === I.focus) - (a.sub === I.focus); });
  var items = subs.map(function (x) { return { label: x.subtopic, act: 'fAnSub', arg: { S: I.S, sn: I.sn, subs: [x.sub], name: x.subtopic, topic: I.topic, root: 'study' }, cls: x.sub === I.focus ? 'gold' : '' }; });
  say({ k: 'chips', d: { crumb: crumb, text: line + '\n' + T('किस उप-टॉपिक से शुरू करें? (ज़्यादा पूछे जाने वाले पहले)', 'Which subtopic first? (most-asked first)'), items: items } });
  var base = { S: I.S, sn: I.sn, subs: I.subs.map(function (x) { return x.sub; }), crumb: crumb };
  return say({ k: 'chips', d: { text: T('या पूरे टॉपिक से:', 'Or from the whole topic:'), items: [
    { label: '📝 ' + WHAT('one'), act: 'deliver', arg: Object.assign({ what: 'one' }, base), cls: 'gold' },
    { label: '🎯 MCQ', act: 'deliver', arg: Object.assign({ what: 'mcq' }, base), cls: 'gold' },
    { label: ex ? T('🗂️ ' + ex + ' के पुराने प्रश्न', '🗂️ Previous ' + ex + ' questions') : WHAT('pyq'), act: 'deliver', arg: Object.assign({ what: 'pyq' }, base) }, MENU_CHIP()] } });
}
function chapEntry(I) {
  AI.ctx = I.sn + ' › ' + I.chap;
  var ex = examName();
  var items = I.topics.map(function (t) { return { label: t.topic, act: 'fTopicE', arg: { S: I.S, sn: I.sn, topic: t.topic } }; });
  items.push({ label: T('↩ ' + I.sn + ' के सभी अध्याय', '↩ All chapters of ' + subjLabel(I.sn)), act: 'fSubjE', arg: { S: I.S, sn: I.sn }, cls: 'ghost' });
  items.push(MENU_CHIP());
  return say({ k: 'chips', d: { crumb: crumbOf([subjLabel(I.sn), I.chap]), text: T('📚 ' + I.chap + ': ' + I.topics.length + ' टॉपिक। ' + (ex ? ex + ' में' : 'परीक्षा में') + ' ज़्यादा पूछे जाने वाले पहले, छूकर चुनिए:',
    '📚 ' + I.chap + ': ' + I.topics.length + ' topics, most-asked ' + (ex ? 'in ' + ex + ' ' : '') + 'first. Tap one:'), items: items } });
}
function subjEntry(I) {
  var items = I.chaps.map(function (c) { return { label: c.chap, act: 'fChap', arg: { S: I.S, sn: I.sn, chap: c.chap } }; });
  items.push(MENU_CHIP());
  return say({ k: 'chips', d: { crumb: subjLabel(I.sn), text: T('📖 ' + I.sn + ': ' + I.chaps.length + ' अध्याय। किस अध्याय से शुरू करें?', '📖 ' + subjLabel(I.sn) + ': ' + I.chaps.length + ' chapters. Which chapter first?'), items: items } });
}
var SUBJ_ICON = { HIS: '📜', POL: '⚖️', BIO: '🧬' };
function catalog(list) {
  say({ k: 'text', d: { text: T('ट्रायल में अभी ये 3 विषय खुले हैं: इतिहास, राजव्यवस्था और जीव विज्ञान। किसी भी अध्याय को छूकर शुरू कीजिए।\nभूगोल, भौतिकी, रसायन, गणित, अर्थशास्त्र आदि अगले चरण में आएँगे।',
    'Three subjects are open in the trial: History, Polity and Biology. Tap any chapter to begin.\nGeography, Physics, Chemistry, Maths, Economics etc. come in the next phase.') } });
  list.forEach(function (x) {
    say({ k: 'chips', d: { text: (SUBJ_ICON[x.S] || '📖') + ' ' + subjLabel(x.sn), items: x.chaps.map(function (c) { return { label: c.chap, act: 'fChap', arg: { S: x.S, sn: x.sn, chap: c.chap } }; }) } });
  });
}
function catalogFetch() {
  return Promise.all(SUBJ_CODE.map(function (c) { return call('chapsOf', c[0], examCode()).then(function (ch) { return { S: c[0], sn: c[1], chaps: ch }; }); })).then(catalog);
}
function showAnswer(r, noCur) {
  if (r && r.main) { AI.ctx = r.main.subj + ' › ' + r.main.topic + ' › ' + r.main.subtopic; var lh = AI.hist[AI.hist.length - 1]; if (lh && !lh.a) lh.a = String(r.main.text).slice(0, 160); }
  ST.nAns++; saveState();
  var ex = examName(), sub = r.main.sub, en = r.lang === 'en';
  say({ k: 'answer', d: { res: r, ex: ex, bm: BMS.some(function (b) { return b.key === r.main.key; }), howOpen: false } });
  var items = [
    { label: T('🗂️ ' + (ex || 'बिहार दरोगा') + ' में इस उप-टॉपिक के सारे प्रश्न', '🗂️ All ' + (ex || 'Bihar Daroga') + ' questions of this subtopic'), act: 'examTopicSub', arg: { sub: r.main.subtopic, code: examCode() } },
    { label: T('MCQ अभ्यास कराऊँ?', 'Practise MCQs?'), act: 'mcq', arg: { sub: sub }, cls: 'gold' },
    { label: T('इस टॉपिक के वन-लाइनर', 'One-liners of this topic'), act: 'one', arg: sub }];
  say({ k: 'chips', d: { items: items } });
  if (!noCur && !en && ST.lang !== 'en' && r.curiosity && ST.nAns % 3 === 0) say({ k: 'cur', d: { key: r.curiosity.key } });
}
function openHow(m) {
  if (m.d.howOpen) { m.d.howOpen = false; saveChat(); rerender(m); return; }
  var mf = m.d.res.main;
  var p = m.d.how ? Promise.resolve(m.d.how) : call('pyqForFact', mf.key, 3).then(function (l) {
    if (l.length) return { linked: true, list: l };
    return call('pyqForSub', mf.sub, { n: 3 }).then(function (r) { return { linked: false, list: r.list }; });
  });
  p.then(function (h) {
    m.d.how = h; m.d.howOpen = true;
    var first = !m.d.howPts; m.d.howPts = true; saveChat(); rerender(m);
    if (first) addPts(5);
    var node = chatEl.querySelector('[data-id="' + m.id + '"] .how');
    if (node) setTimeout(function () { node.scrollIntoView({ block: 'nearest', behavior: REDUCED ? 'auto' : 'smooth' }); }, 50);
  });
}

/* ---------------- MCQ ---------------- */
function startRound(src) { call('mcqRound', { sub: src.sub, exam: examCode(), n: 5 }).then(function (qs) { runRound(qs, src); }); }
function runRound(qs, src) {
  if (!qs || !qs.length) return say({ k: 'chips', d: { text: T('इस टॉपिक के सारे प्रश्न इस सत्र में हो चुके हैं (या अभी बैंक में नहीं हैं)। कोई और टॉपिक चुनिए।', 'All questions of this topic are done in this session (or not in the bank yet). Choose another topic.'), items: [MENU_CHIP()] } });
  ST.round = { qs: qs, i: 0, c: 0, row: 0, pts: 0, wrong: [], src: src }; saveState();
  say({ k: 'text', d: { text: src && src.p !== undefined ? T('🎯 ' + qs.length + ' प्रश्नों का दौर शुरू! हर सही पर +10 ⭐।', '🎯 A round of ' + qs.length + ' questions begins! +10 ⭐ for each correct answer.')
    : T('🎯 ' + qs.length + ' असली PYQ का दौर शुरू! हर सही पर +10 ⭐।', '🎯 A round of ' + qs.length + ' real PYQs begins! +10 ⭐ for each correct answer.') } }, true);
  nextQ();
}
function nextQ() {
  var r = ST.round; if (!r) return;
  if (r.i >= r.qs.length) {
    var sm = { n: r.qs.length, c: r.c, pts: r.pts, wrong: r.wrong.slice(), src: r.src };
    ST.round = null; saveState();
    return say({ k: 'summary', d: sm });
  }
  say({ k: 'mcq', d: { q: r.qs[r.i], i: r.i + 1, n: r.qs.length, rk: r.qs[r.i].key, crumb: r.i === 0 && r.src && r.src.crumb ? r.src.crumb : '' } });
}
function answerMcq(m, i) {
  m.d.chosen = i; saveChat(); rerender(m); scrollEnd();
  var q = m.d.q, ok = i === q.ans, r = ST.round;
  var inRound = r && r.qs[r.i] && r.qs[r.i].key === q.key;
  var got = addPts(ok ? 10 : 2);
  goalTick();
  if (!ok) { ST.wrong = ST.wrong.filter(function (w) { return w.k !== q.key; }); ST.wrong.push({ k: q.key, q: q.q }); ST.wrong = ST.wrong.slice(-20); ST.wrongDay = today(); }
  else { ST.wrong = ST.wrong.filter(function (w) { return w.k !== q.key; }); }
  if (!inRound) { saveState(); return; }
  r.pts += got; r.i++;
  if (ok) { r.c++; r.row++; } else { r.row = 0; r.wrong.push(q.key); }
  saveState();
  if (ok && r.row === 3) { say({ k: 'text', d: { text: T('🔥 लगातार 3 सही! +5 बोनस ⭐', '🔥 3 correct in a row! +5 bonus ⭐') } }, true).then(function () { r.pts += addPts(5); saveState(); }); }
  setTimeout(nextQ, 700);
}

/* ---------------- bookmarks ---------------- */
function toggleBm(m) {
  var a = m.d.res, key = a.main.key, en = a.lang === 'en';
  var idx = BMS.findIndex(function (b) { return b.key === key; });
  if (idx >= 0) { BMS.splice(idx, 1); m.d.bm = false; }
  else {
    BMS.unshift({ key: key, t: Date.now(), text: (a.q ? a.q + '\n✅ ' : '') + (en ? a.main.en : a.main.text), crumb: [a.main.subj, a.main.topic, a.main.subtopic].filter(Boolean).join(' › '),
      support: (a.fact ? ['💡 ' + a.fact] : []).concat((a.support || []).map(function (s) { return en ? s.en : s.text; }), a.label ? ['📝 ' + a.label] : []), status: a.main.status });
    m.d.bm = true;
    if (!ST.firstBm) { ST.firstBm = true; saveState(); addPts(5); }
  }
  LS.set('sb_bookmarks', BMS); saveChat(); rerender(m);
}

/* ---------------- drawer ---------------- */
var TAB = 'home';
function openDrawer(tab) { TAB = tab || 'home'; $('app').classList.add('dopen'); paintDrawer(); }
function closeDrawer() { $('app').classList.remove('dopen'); }
function goChat(a, label) { closeDrawer(); if (RO || !ST.lang) return; act(a, null, label); }
var PANEL = [
  ['👤', 'मेरी प्रोफ़ाइल', 'My profile', 'prof'],
  ['अ/A', 'भाषा', 'Language', 'lang'],
  ['🎯', 'परीक्षा बदलें', 'Change exam', 'exam'],
  ['📊', 'मेरी परीक्षा का विश्लेषण', 'My exam analysis', 'anl'],
  ['📖', 'विषय और टॉपिक', 'Subjects & topics', 'study'],
  ['☆', 'बुकमार्क', 'Bookmarks', 'bm'],
  ['💾', 'मेरी चैट-फ़ाइलें', 'My chat files', 'files'],
  ['⭐', 'पॉइंट्स और लेवल', 'Points & level', 'pts'],
  ['🔥', 'स्ट्रीक और आज का लक्ष्य', 'Streak & today\'s goal', 'streak'],
  ['📮', 'अतिरिक्त-बैंक में भेजे सवाल', 'Questions sent to extra bank', 'queue'],
  ['🔔', 'वैकेंसी-सूचना', 'Vacancy alerts', 'vac'],
  ['🛡️', 'भरोसे का संदेश', 'Trust message', 'trust'],
  ['❓', 'मदद', 'Help', 'help'],
  ['🔕', 'आवाज़', 'Sound', 'sound'],
  ['➕', 'नई चैट', 'New chat', 'new']
];
function kv(b, k, v) { var r = el('div', 'k'); r.appendChild(el('span', '', k)); r.appendChild(el('b', '', v)); b.appendChild(r); }
function profVal(f) { var v = ST.profile[f]; if (v == null || v === '') return '—'; if (ST.lang !== 'en') return String(v); var st = STEPS.filter(function (x) { return x.f === f; })[0]; var i = st && st.opts ? st.opts.indexOf(v) : -1; return i >= 0 && st.en ? st.en[i] : String(v); }
function paintDrawer() {
  var b = $('dbody'); b.textContent = '';
  if (PK.on && pSheet(b)) return;
  var row = PANEL.filter(function (r) { return r[3] === TAB; })[0];
  $('dTitle').textContent = TAB === 'home' ? 'OPrep · ' + T('मेन्यू', 'Menu') : (row ? row[0] + ' ' + T(row[1], row[2]) : '');
  if (TAB !== 'home') { var bk = el('button', 'sbtn back', T('‹ वापस', '‹ Back')); bk.onclick = function () { TAB = 'home'; paintDrawer(); }; b.appendChild(bk); }
  if (TAB === 'home') {
    var lv = level(ST.points);
    var hd = el('div', 'phead'); hd.appendChild(el('b', '', uname() || T('विद्यार्थी', 'Student'))); hd.appendChild(el('small', '', ST.uid + ' · ⭐ ' + fmt(ST.points) + ' · ' + lvName(lv) + ' · 🔥 ' + streakNow())); b.appendChild(hd);
    PANEL.forEach(function (r) {
      var val = r[3] === 'lang' ? (ST.lang === 'en' ? 'English' : 'हिंदी') : r[3] === 'exam' ? (examName() || '—') : r[3] === 'sound' ? (ST.sound ? T('चालू', 'On') : T('बंद', 'Off'))
        : r[3] === 'bm' ? String(BMS.length) : r[3] === 'files' ? String(FILES.length) : r[3] === 'queue' ? String(QUEUE.length) : r[3] === 'pts' ? '⭐ ' + fmt(ST.points) : r[3] === 'streak' ? Math.min(5, ST.dayCount) + '/5' : '';
      var btn = el('button', 'prow' + (r[3] === 'new' ? ' red' : ''));
      btn.appendChild(el('i', '', r[3] === 'sound' ? (ST.sound ? '🔔' : '🔕') : r[0])); btn.appendChild(el('span', '', T(r[1], r[2])));
      if (val) btn.appendChild(el('em', '', val));
      btn.onclick = function () { panelTap(r); };
      b.appendChild(btn);
    });
    return;
  }
  if (TAB === 'bm') {
    if (!BMS.length) b.appendChild(el('div', 'empty', T('अभी कोई बुकमार्क नहीं।\nजवाब पर ☆ दबाकर सहेजिए।', 'No bookmarks yet.\nTap ☆ on an answer to save it.')));
    BMS.forEach(function (x, i) {
      var c = el('div', 'card'); c.appendChild(el('div', 's', x.crumb));
      var t = el('div', 't', x.text); c.appendChild(t);
      var full = el('div'); full.style.display = 'none';
      (x.support || []).forEach(function (s) { full.appendChild(el('div', 's', (/^(💡|📝)/.test(s) ? '' : '• ') + s)); });
      full.appendChild(el('div', 's', [T(STATUS_HI[x.status], STATUS_EN[x.status]), dLabel(x.t)].filter(Boolean).join(' · ')));
      c.appendChild(full);
      var ac = el('div', 'acts'), op = el('button', 'sbtn', T('पूरा देखें', 'Show full')), rm = el('button', 'sbtn red', T('हटाएँ', 'Remove'));
      op.onclick = function () { var o = full.style.display === 'none'; full.style.display = o ? 'block' : 'none'; op.textContent = o ? T('छोटा करें', 'Collapse') : T('पूरा देखें', 'Show full'); };
      rm.onclick = function () {
        BMS.splice(i, 1); LS.set('sb_bookmarks', BMS);
        CHAT.forEach(function (m) { if ((m.k === 'answer' || m.k === 'pans') && m.d.res.main.key === x.key) { m.d.bm = false; rerender(m); } }); saveChat(); paintDrawer();
      };
      ac.appendChild(op); ac.appendChild(rm); c.appendChild(ac); b.appendChild(c);
    });
  } else if (TAB === 'files') {
    var sv = el('button', 'sbtn gold', T('💾 यह चैट सहेजें', '💾 Save this chat')); sv.style.width = '100%'; sv.style.height = '42px'; sv.style.margin = '6px 0';
    sv.onclick = saveFileSheet; b.appendChild(sv);
    if (!FILES.length) b.appendChild(el('div', 'empty', T('अभी कोई फ़ाइल नहीं। अपनी चैट सहेजिए, बाद में दोबारा पढ़ सकेंगे।', 'No files yet. Save your chat to read it again later.')));
    FILES.forEach(function (f, i) {
      var c = el('div', 'card'); c.appendChild(el('div', 't', '📄 ' + f.name)); c.appendChild(el('div', 's', f.msgs.length + T(' संदेश · ', ' messages · ') + dLabel(f.t) + ' ' + hhmm(f.t)));
      var ac = el('div', 'acts'), op = el('button', 'sbtn gold', T('खोलें', 'Open')), rm = el('button', 'sbtn red', T('हटाएँ', 'Delete'));
      op.onclick = function () { openReplay(f); };
      rm.onclick = function () { sheetConfirm(T('“' + f.name + '” फ़ाइल हटाएँ?', 'Delete file “' + f.name + '”?'), T('हटाएँ', 'Delete'), function () { FILES.splice(i, 1); LS.set('sb_files', FILES); paintDrawer(); }); };
      ac.appendChild(op); ac.appendChild(rm); c.appendChild(ac); b.appendChild(c);
    });
  } else if (TAB === 'prof') {
    var acc = el('div', 'acc');
    kv(acc, T('नाम', 'Name'), uname() || '—'); kv(acc, 'ID', ST.uid);
    stepList().forEach(function (st) { if (st.f !== 'name') kv(acc, T(st.q, st.qe).replace(/[?？]$/, ''), profVal(st.f)); });
    var pr = el('button', 'sbtn gold wide', T('प्रोफ़ाइल दोबारा भरें', 'Fill profile again'));
    pr.onclick = function () { closeDrawer(); if (!ST.lang) return; ST.onb = 'active'; ST.onbStep = 0; saveState(); askStep(); };
    acc.appendChild(pr); b.appendChild(acc);
  } else if (TAB === 'exam') {
    b.appendChild(el('div', 'note', T('आपकी परीक्षा के हिसाब से विश्लेषण, क्रम और पुराने प्रश्न बदल जाएँगे।', 'Analysis, ordering and previous questions follow your exam.')));
    var st = STEPS.filter(function (x) { return x.f === 'exam'; })[0];
    st.opts.forEach(function (o, i) {
      var c = el('button', 'prow' + (ST.profile.exam === o ? ' sel' : '')); c.appendChild(el('i', '', ST.profile.exam === o ? '✓' : '🎯')); c.appendChild(el('span', '', ST.lang === 'en' && st.en ? st.en[i] : o));
      c.onclick = function () { ST.profile.exam = o; saveState(); paintHeader(); closeDrawer(); if (ST.lang && !RO) say({ k: 'chips', d: { text: T('🎯 परीक्षा बदली: ' + examName() + '। अब विश्लेषण और पुराने प्रश्न इसी परीक्षा के हिसाब से।', '🎯 Exam changed: ' + examName() + '. Analysis and previous questions now follow this exam.'), items: [MENU_CHIP()] } }); };
      b.appendChild(c);
    });
  } else if (TAB === 'pts') {
    var lv2 = level(ST.points), nx = LEVELS[lv2 + 1];
    var L = el('div', 'lvl'); L.appendChild(el('div', 's', T('आपका स्तर', 'Your level'))); L.appendChild(el('div', 'nm big', lvName(lv2) + ' · ⭐ ' + fmt(ST.points)));
    var bar = el('div', 'bar'), bi = el('i'); bi.style.width = (nx ? Math.round((ST.points - LEVELS[lv2][0]) / (nx[0] - LEVELS[lv2][0]) * 100) : 100) + '%'; bar.appendChild(bi); L.appendChild(bar);
    L.appendChild(el('div', 's', nx ? T('अगला स्तर “' + nx[1] + '”: ' + fmt(nx[0] - ST.points) + ' अंक और', 'Next level “' + lvName(lv2 + 1) + '”: ' + fmt(nx[0] - ST.points) + ' more points') : T('सबसे ऊँचा स्तर!', 'Highest level!')));
    b.appendChild(L);
    var lad = el('div', 'ladder');
    LEVELS.forEach(function (l, i) { var r = el('div', 'lrow' + (i === lv2 ? ' cur' : i < lv2 ? ' done' : '')); r.appendChild(el('span', '', (i < lv2 ? '✓ ' : i === lv2 ? '▶ ' : '○ ') + lvName(i))); r.appendChild(el('b', '', fmt(l[0]) + ' ⭐')); lad.appendChild(r); });
    b.appendChild(lad);
    b.appendChild(el('div', 'note', T('अंक कैसे मिलते हैं: सही MCQ +10, गलत MCQ +2, प्रश्न का जवाब +2 (रोज़ 30 तक), “कैसे पूछा गया” +5, पहला बुकमार्क/फ़ाइल +5, प्रोफ़ाइल +50।', 'How to earn: correct MCQ +10, wrong MCQ +2, answered question +2 (up to 30/day), “how it was asked” +5, first bookmark/file +5, profile +50.')));
  } else if (TAB === 'streak') {
    var a2 = el('div', 'acc'); rollDay();
    kv(a2, T('स्ट्रीक', 'Streak'), '🔥 ' + streakNow() + T(' दिन', ' days')); kv(a2, T('आज का लक्ष्य', 'Today\'s goal'), Math.min(5, ST.dayCount) + '/5' + (ST.dayCount >= 5 ? ' ✓' : ''));
    var bar2 = el('div', 'bar'), bi2 = el('i'); bi2.style.width = Math.min(100, ST.dayCount * 20) + '%'; bar2.appendChild(bi2); a2.appendChild(bar2);
    a2.appendChild(el('div', 'note', T('रोज़ 5 काम पूरे कीजिए: जवाब मिला प्रश्न, देखा गया वन-लाइनर सेट या हल किया MCQ। लगातार दिनों से स्ट्रीक बढ़ती है। अभिवादन, मेन्यू और “बैंक में नहीं” वाले प्रश्न नहीं गिने जाते।', 'Finish 5 things a day: an answered question, a one-liner set viewed or an MCQ solved. Consecutive days grow the streak. Greetings, menu taps and “not in bank” questions do not count.')));
    b.appendChild(a2);
  } else if (TAB === 'queue') {
    b.appendChild(el('div', 'note', T('जो सवाल बैंक में नहीं मिले, वे ALFA टीम की जाँच के लिए यहाँ जमा हैं।', 'Questions not found in the bank are queued here for the ALFA team to check.')));
    if (!QUEUE.length) b.appendChild(el('div', 'empty', T('अभी कोई सवाल नहीं भेजा गया।', 'No questions sent yet.')));
    QUEUE.slice().reverse().forEach(function (q) { var c = el('div', 'card'); c.appendChild(el('div', 't', q.text)); c.appendChild(el('div', 's', '⏳ ' + T('जाँच बाकी', 'Check pending') + ' · ' + dLabel(q.time) + ' ' + hhmm(q.time))); b.appendChild(c); });
  } else if (TAB === 'vac') {
    var c2 = el('div', 'card');
    c2.appendChild(el('div', 't', T('🔔 जल्द आएगा: आपकी उम्र, शिक्षा और लंबाई से मेल खाती भर्तियाँ यहीं आएँगी।', '🔔 Coming soon: vacancies matching your age, education and height will appear here.')));
    c2.appendChild(el('div', 's', T('आपकी प्रोफ़ाइल: ', 'Your profile: ') + [T('जन्म ', 'born ') + profVal('birth'), profVal('edu'), profVal('height') + (ST.profile.height ? T(' सेमी', ' cm') : ''), profVal('state'), profVal('cat')].join(' · ')));
    b.appendChild(c2);
    b.appendChild(el('div', 'note', T('यह ट्रायल है: अभी कोई सूचना नहीं भेजी जाती। प्रोफ़ाइल सही रखें, ताकि सूचना शुरू होते ही मेल खाती भर्तियाँ दिखें।', 'This is a trial: no alerts are sent yet. Keep your profile correct so matching vacancies show once alerts start.')));
  } else if (TAB === 'help') {
    [T('✍️ कुछ भी पूछिए: “प्लासी का युद्ध कब हुआ”, या “सिंधु घाटी सभ्यता की तैयारी करनी है”।', '✍️ Ask anything: “When was the Battle of Plassey”, or “I want to prepare Indus Valley civilisation”.'),
     T('👆 चिप छूकर आगे बढ़िए: विषय › अध्याय › टॉपिक › उप-टॉपिक › वन-लाइनर / MCQ / पुराने प्रश्न।', '👆 Tap chips to go on: subject › chapter › topic › subtopic › one-liners / MCQ / previous questions.'),
     T('🎤 माइक दबाकर बोलकर पूछिए; 🧭 बटन से कभी भी मेन्यू खोलिए।', '🎤 Press the mic to ask by voice; 🧭 opens the menu any time.'),
     T('🛡️ जवाब केवल ALFA के जाँचे बैंक से आते हैं; जो बैंक में नहीं, वह साफ़ बताया जाता है।', '🛡️ Answers come only from ALFA\'s checked bank; anything not in it is said plainly.')].forEach(function (t) { b.appendChild(el('div', 'card', t)); });
  }
}
function panelTap(r) {
  var k = r[3], label = r[0] + ' ' + T(r[1], r[2]);
  if (k === 'lang') { toggleLang(); paintDrawer(); return; }
  if (k === 'sound') { ST.sound = !ST.sound; saveState(); paintDrawer(); return; }
  if (k === 'anl') return goChat('fAnalysis', label);
  if (k === 'study') return goChat('fStudy', label);
  if (k === 'trust') { closeDrawer(); if (RO || !ST.lang) return; return getTotal().then(function (t) { say({ k: 'trust', d: { total: t } }, true); }); }
  if (k === 'new') return sheetConfirm(T('मौजूदा चैट साफ़ करके नई चैट शुरू करें? (सहेजी फ़ाइलें और बुकमार्क रहेंगे)', 'Clear this chat and start a new one? (Saved files and bookmarks stay.)'), T('नई चैट', 'New chat'), newChat);
  TAB = k; paintDrawer();
}
function newChat() {
  CHAT = []; saveChat(); chatEl.textContent = ''; lastDay = ''; closeDrawer();
  if (ST.onb === 'active') { ST.onb = uname() ? 'done' : 'later'; saveState(); }
  say({ k: 'text', d: { text: T('नई चैट शुरू! ' + (uname() ? uname() + ', ' : '') + 'कुछ भी पूछिए।', 'New chat started! ' + (uname() ? uname() + ', ' : '') + 'ask anything.') } }); personalStart();
}

/* ---------------- sheet (save name / confirm) ---------------- */
function sheet(build) { var s = $('sheetBox'); s.textContent = ''; build(s); $('sheet').classList.add('on'); }
function closeSheet() { $('sheet').classList.remove('on'); }
function saveFileSheet() {
  var last = null; for (var i = CHAT.length - 1; i >= 0; i--) if (CHAT[i].k === 'answer') { last = CHAT[i].d.res.main.subj; break; }
  var sugg = (last || T('चैट', 'Chat')) + ' · ' + dLabel(Date.now());
  sheet(function (s) {
    s.appendChild(el('h4', '', T('💾 चैट सहेजें', '💾 Save chat')));
    var inp = el('input'); inp.value = sugg; inp.maxLength = 40; s.appendChild(inp);
    var ac = el('div', 'acts'), ok = el('button', 'sbtn gold', T('सहेजें', 'Save')), no = el('button', 'sbtn', T('रद्द करें', 'Cancel'));
    ok.onclick = function () {
      var nm = (inp.value || sugg).trim().slice(0, 40) || sugg;
      FILES.unshift({ id: 'f' + Date.now(), name: nm, t: Date.now(), msgs: JSON.parse(JSON.stringify(CHAT)) });
      LS.set('sb_files', FILES); closeSheet(); paintDrawer();
      if (!ST.firstFile) { ST.firstFile = true; saveState(); addPts(5); }
    };
    no.onclick = closeSheet; ac.appendChild(no); ac.appendChild(ok); s.appendChild(ac);
    setTimeout(function () { inp.focus(); inp.select(); }, 50);
  });
}
function sheetConfirm(text, okLabel, fn) {
  sheet(function (s) {
    s.appendChild(el('h4', '', T('पक्का?', 'Sure?'))); s.appendChild(el('p', '', text));
    var ac = el('div', 'acts'), ok = el('button', 'sbtn red', okLabel), no = el('button', 'sbtn', T('रद्द करें', 'Cancel'));
    ok.onclick = function () { closeSheet(); fn(); }; no.onclick = closeSheet;
    ac.appendChild(no); ac.appendChild(ok); s.appendChild(ac);
  });
}

/* ---------------- replay of a saved file (read-only) ---------------- */
function openReplay(f) {
  closeDrawer(); RO = true; $('app').classList.add('replay'); chatEl.classList.add('ro');
  $('replayName').textContent = '📄 ' + f.name + T(' (केवल पढ़ने के लिए)', ' (read only)');
  chatEl.textContent = ''; lastDay = '';
  f.msgs.forEach(function (m) { append(m); });
  chatEl.scrollTop = 0;
}
function closeReplay() {
  RO = false; $('app').classList.remove('replay'); chatEl.classList.remove('ro');
  chatEl.textContent = ''; lastDay = ''; CHAT.forEach(append); scrollEnd();
}

/* ---------------- voice ---------------- */
var dict = null, rec = null, micLive = false;
function setMic(on) { micLive = on; $('mic').classList.toggle('live', on); }
function initVoice() {
  var mic = $('mic');
  if (window.OPrepSTT && typeof window.OPrepSTT.start === 'function') {
    mic.onclick = function () {
      if (micLive) { try { window.OPrepSTT.stop && window.OPrepSTT.stop(); } catch (e) { } setMic(false); return; }
      setMic(true);
      window.OPrepSTT.start({ lang: ST.lang === 'en' ? 'en-IN' : 'hi-IN', onPartial: function (t) { $('inp').value = t; }, onFinal: function (t) { $('inp').value = t; setMic(false); }, onEnd: function () { setMic(false); } });
    };
    return;
  }
  var wsr = window.SpeechRecognition || window.webkitSpeechRecognition;
  function webFallback() {
    if (!wsr) { mic.style.display = 'none'; return; }
    mic.style.display = '';
    mic.onclick = function () {
      if (micLive && rec) { try { rec.stop(); } catch (e) { } return; }
      try {
        rec = new wsr(); rec.lang = ST.lang === 'en' ? 'en-IN' : 'hi-IN'; rec.interimResults = true;
        rec.onresult = function (e) { var t = ''; for (var i = 0; i < e.results.length; i++) t += e.results[i][0].transcript; $('inp').value = t; };
        rec.onend = function () { setMic(false); }; rec.onerror = function () { setMic(false); };
        rec.start(); setMic(true);
      } catch (e) { setMic(false); }
    };
  }
  if (window.claude && typeof window.claude.use === 'function') {
    mic.style.display = 'none';
    Promise.resolve().then(function () { return window.claude.use('dictation'); }).then(function (d) {
      if (!d) { return webFallback(); }
      dict = d; mic.style.display = '';
      d.onPartial = function (t) { $('inp').value = t; };
      d.onFinal = function (t) { $('inp').value = t; };
      d.onState = function (s) { setMic(s === 'listening' || s === 'recording' || s === 'active' || s === true); };
      mic.onclick = function () { try { if (micLive && d.stop) d.stop(); else d.start(); } catch (e) { } };
    }).catch(webFallback);
    return;
  }
  webFallback();
}

/* ---------------- composer ---------------- */
function sendInput() {
  var v = $('inp').value; if (!v.trim()) return;
  $('inp').value = ''; autoGrow();
  if (micLive) { try { if (rec) rec.stop(); if (dict && dict.stop) dict.stop(); } catch (e) { } }
  handleText(v);
}
function autoGrow() { var i = $('inp'); i.style.height = 'auto'; i.style.height = Math.min(110, i.scrollHeight + 2) + 'px'; }
$('send').onclick = sendInput;
$('inp').addEventListener('keydown', function (e) { if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); sendInput(); } });
$('inp').addEventListener('input', autoGrow);
$('menuBtn').onclick = function () { openDrawer(); };
$('drawerClose').onclick = closeDrawer; $('scrim').onclick = closeDrawer;
document.querySelectorAll('.tab').forEach(function (t) { t.onclick = function () { TAB = t.dataset.tab; paintDrawer(); }; });
$('replayBack').onclick = closeReplay;
$('sheet').addEventListener('click', function (e) { if (e.target === $('sheet')) closeSheet(); });
if (window.visualViewport) visualViewport.addEventListener('resize', scrollEnd);
$('app').addEventListener('scroll', function () { $('app').scrollTop = 0; $('app').scrollLeft = 0; });

/* ---------------- copy protection ---------------- */
['copy', 'cut', 'contextmenu', 'dragstart', 'selectstart'].forEach(function (ev) {
  document.addEventListener(ev, function (e) { var t = e.target; if (t && (t.tagName === 'TEXTAREA' || t.tagName === 'INPUT') && ev !== 'contextmenu') return; e.preventDefault(); });
});
document.addEventListener('keydown', function (e) {
  var k = (e.key || '').toLowerCase();
  if ((e.ctrlKey || e.metaKey) && ['c', 'a', 's', 'p', 'x'].indexOf(k) >= 0) {
    var t = e.target; if (t && (t.tagName === 'TEXTAREA' || t.tagName === 'INPUT') && k !== 's' && k !== 'p') return;
    e.preventDefault();
  }
});
addEventListener('claude:export', function (e) { e.detail.setRows('#chat', []); });

/* ---------------- language ---------------- */
function paintStatic() {
  var en = ST.lang === 'en';
  document.documentElement.lang = en ? 'en' : 'hi';
  $('ttlSub').textContent = CFG ? (en ? 'ALFA-checked content' : 'ALFA की जाँची सामग्री') : en ? 'Only from ALFA bank' : 'केवल ALFA बैंक से';
  if (!curStep() || curStep().f !== 'name') $('inp').placeholder = CFG ? (en ? 'Type a topic or a question…' : 'टॉपिक या सवाल लिखिए…') : en ? 'Ask anything…' : 'कुछ भी पूछिए…';
  $('send').setAttribute('aria-label', en ? 'Send' : 'भेजें'); $('mic').setAttribute('aria-label', en ? 'Ask by voice' : 'बोलकर पूछें');
  $('navBtn').setAttribute('aria-label', en ? 'Menu' : 'मेन्यू'); $('navBtn').title = en ? 'Menu' : 'मेन्यू';
  $('langBtn').setAttribute('aria-label', en ? 'Change language (now English)' : 'भाषा बदलें (अभी हिंदी)');
  $('dTitle').textContent = en ? 'My record' : 'मेरा रिकॉर्ड';
  $('drawerClose').setAttribute('aria-label', en ? 'Close' : 'बंद करें'); $('menuBtn').setAttribute('aria-label', en ? 'Menu' : 'मेन्यू');
  $('hStreak').title = en ? 'Streak' : 'स्ट्रीक'; $('hPts').title = en ? 'Points' : 'अंक';
  var tl = { bm: ['बुकमार्क', 'Bookmarks'], files: ['मेरी फ़ाइलें', 'My files'], acc: ['मेरा खाता', 'My account'] };
  document.querySelectorAll('.tab').forEach(function (t) { t.textContent = tl[t.dataset.tab][en ? 1 : 0]; });
  $('replayBack').textContent = en ? '← Back' : '← वापस';
  if (READY) $('loadTxt').textContent = en ? 'Bank ready ✓' : 'बैंक तैयार ✓';
  paintHeader();
}
var META_TOTAL = null;
function getTotal() { return META_TOTAL ? Promise.resolve(META_TOTAL) : fetch('data/meta.json').then(function (r) { return r.json(); }).then(function (m) { META_TOTAL = m.total; return META_TOTAL; }); }
function chooseLang(l, label) {
  if (ST.lang) return;
  ST.lang = l === 'en' ? 'en' : 'hi'; saveState(); paintStatic();
  me(label || (l === 'en' ? 'English' : 'हिंदी'));
  afterLang();
}
function afterLang() {
  if (!CHAT.some(function (m) { return m.k === 'trust'; })) {
    return getTotal().then(function (t) {
      say({ k: 'trust', d: { total: t } }, true);
      if (ST.onb !== 'done' && ST.onb !== 'later') { ST.onb = 'active'; ST.onbStep = 0; saveState(); askStep(); }
      else menu();
    }).catch(function () { say({ k: 'text', d: { text: T('बैंक नहीं खुल पाया। पेज दोबारा खोलें।', 'The bank could not open. Please reload the page.') } }); });
  }
  if (ST.onb === 'active') return askStep();
  menu();
}
function toggleLang() {
  if (!ST.lang) return;
  if (PK.on) return pSetLang(ST.lang === 'en' ? 'hi' : 'en');
  ST.lang = ST.lang === 'en' ? 'hi' : 'en'; saveState(); paintStatic();
  say({ k: 'text', d: { text: T('भाषा: हिंदी। आगे के संदेश हिंदी में आएँगे।', 'Language: English. New messages will be in English.') } }, true);
}
$('langBtn').onclick = function () { if (!RO) toggleLang(); };
$('navBtn').onclick = function () { if (RO) return; if (!ST.lang) return; if (PK.on) return openDrawer(); if (ST.onb === 'active') { askStep(); return; } me(T('🧭 मेन्यू', '🧭 Menu')); menu(); };

/* ---------------- boot ---------------- */
function boot() {
  if (CFG) return pBoot();
  startEngine();
  paintHeader(); paintWatermark(); initVoice(); if (ST.lang) paintStatic();
  if (CHAT.length) {
    CHAT.forEach(append); scrollEnd();
    if (!ST.lang) {
      var lastM = CHAT[CHAT.length - 1];
      if (!(lastM.k === 'lang' && lastM.d.used == null)) say({ k: 'lang', d: {} }, true);
      return;
    }
    if (ST.onb === 'active') { var s = curStep(); if (s && s.f === 'name') $('inp').placeholder = T('अपना नाम लिखिए…', 'Type your name…'); }
    if (ST.wrong.length && ST.wrongDay && ST.wrongDay < today()) {
      var w = ST.wrong[ST.wrong.length - 1]; ST.wrongDay = today(); saveState();
      say({ k: 'chips', d: { text: T('कल आप यहाँ अटके थे: “' + w.q + '” आज फिर कोशिश?', 'Yesterday you got stuck here: “' + w.q + '” Try again today?'), items: [{ label: T('🎯 हाँ, फिर से', '🎯 Yes, again'), act: 'retry', cls: 'gold' }, { label: T('बाद में', 'Later'), act: 'stop', cls: 'ghost' }] } });
    }
    return;
  }
  if (!ST.lang) { say({ k: 'lang', d: {} }, true); getTotal().catch(function () { }); return; }
  afterLang();
}
