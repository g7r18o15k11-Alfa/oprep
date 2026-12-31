/* ALFA Study Bot · guide.js (v5)
   The guided flow on the app's own checked, bilingual content packs (pack.js worker):
   subject › chapter › topic › "what do you need?" (notes / one-liners / MCQ / previous-year questions),
   typed or spoken topics and questions, the bottom "essentials" sheet, language and exam that follow the app.
   Loaded after app.js; the last line starts the bot. Without window.OPREP (old web trial) app.js runs as before. */
'use strict';

var CFG = window.OPREP && typeof window.OPREP === 'object' ? window.OPREP : null;
var PK = { on: false, exam: '', tree: null, top: {}, chap: {}, subj: {}, W: null, pend: {}, seq: 0, lock: false, free: 2, ready: null };
var EXAM_PACKS = {
  daroga: ['बिहार दरोगा', 'Bihar Daroga (SI)', 'बिहार दरोगा'], sipahi: ['बिहार सिपाही', 'Bihar Constable', 'बिहार सिपाही'],
  ntpc: ['RRB NTPC', 'RRB NTPC', 'RRB NTPC'], sscgd: ['SSC GD', 'SSC GD', 'SSC GD'], agniveer: ['अग्निवीर', 'Agniveer', 'अन्य'],
  bssc: ['BSSC LDC', 'BSSC LDC', 'BSSC'],
  ssc_chsl: ['SSC CHSL', 'SSC CHSL', 'SSC CHSL/MTS'], ssc_cgl: ['SSC CGL', 'SSC CGL', 'SSC CGL'], capf: ['CAPF', 'CAPF', 'अन्य'], rpf: ['RPF', 'RPF', 'अन्य'], alp: ['RRB ALP', 'RRB ALP', 'अन्य'],
  rrb_groupd: ['RRB Group-D', 'RRB Group D', 'अन्य'], ntpc_cbt2: ['RRB NTPC CBT-2', 'RRB NTPC CBT-2', 'RRB NTPC'], ssc_mts: ['SSC MTS', 'SSC MTS', 'SSC CHSL/MTS'],
  ssc_cpo: ['SSC CPO', 'SSC CPO', 'अन्य'], bpsc: ['BPSC', 'BPSC', 'अन्य'], bpsc_ldc: ['BPSC LDC', 'BPSC LDC', 'अन्य'],
  bpsc_aedo: ['BPSC AEDO', 'BPSC AEDO', 'अन्य'], bihar_civil_court: ['बिहार सिविल कोर्ट', 'Bihar Civil Court', 'अन्य'],
  nda: ['NDA', 'NDA', 'अन्य'], cds: ['CDS', 'CDS', 'अन्य'], upsc_prelims: ['UPSC', 'UPSC', 'अन्य'], vidhan_parishad: ['विधान परिषद', 'Vidhan Parishad', 'अन्य'], patna_high_court: ['पटना हाई कोर्ट', 'Patna High Court', 'अन्य'], bihar_fireman_homeguard: ['फ़ायरमैन, होमगार्ड', 'Fireman, Home Guard', 'अन्य'], bssc_office_attendant: ['BSSC परिचारी', 'BSSC Attendant', 'अन्य'], bssc_field_assistant: ['क्षेत्र सहायक', 'Field Assistant', 'अन्य'], bssc_ldc_welfare: ['BSSC कल्याण, LDC', 'BSSC Welfare, LDC', 'अन्य'], ssc_matric: ['SSC मैट्रिक', 'SSC Matric', 'अन्य'], ssc_steno: ['SSC स्टेनो', 'SSC Steno', 'अन्य']
};
// A new exam needs no change here: every id the app sends in OPREP.exams is offered. Its name comes from OPREP.examNames ({id: [hi, en]}) when the app sends it,
// else from the table above, else the id itself in capitals ("ssc_je" -> "SSC JE").
function pExamOk(id) { return !!id && /^[a-z0-9_]+$/.test(id) && (!!EXAM_PACKS[id] || (CFG && (CFG.exams || []).indexOf(id) >= 0)); }
function pExamTag(id) { return (EXAM_PACKS[id] || [])[2] || 'अन्य'; }
var SUBJ_ICONS = { history: '📜', geography: '🌍', polity: '⚖️', economy: '💰', physics: '⚛️', chemistry: '🧪', bio: '🧬', general_science: '🔬', bihar_gk: '🏛️',
  current_affairs: '📰', maths: '➗', reasoning: '🧩', hindi: 'अ', english: 'A', misc: '🗂️', general_awareness: '🌐', art_culture: '🎭', environment: '🌳' };

/* ---------------- pack worker ---------------- */
function pcall(fn) {
  var args = Array.prototype.slice.call(arguments, 1);
  return new Promise(function (res, rej) { var id = ++PK.seq; PK.pend[id] = { res: res, rej: rej }; PK.W.postMessage({ id: id, fn: fn, args: args }); });
}
function pOpen(exam) {
  return pcall('open', CFG.content || '__content/', exam).then(function (tree) {
    PK.tree = tree; PK.exam = exam; PK.top = {}; PK.chap = {}; PK.subj = {};
    tree.subjects.forEach(function (S) { PK.subj[S.id] = S; S.chapters.forEach(function (C) { PK.chap[C.id] = { C: C, S: S }; C.topics.forEach(function (T) { PK.top[T.id] = { T: T, C: C, S: S }; }); }); });
    return tree;
  });
}
function pPost(o) { try { if (window.OPrepStudyBot && window.OPrepStudyBot.postMessage) { window.OPrepStudyBot.postMessage(JSON.stringify(o)); return true; } } catch (e) { } return false; }

/* ---------------- names ---------------- */
function nm(x) { return x ? (ST.lang === 'en' ? x.en : x.hi) : ''; }
function nmL(x, m) { return x ? (m && m.L === 'en' ? x.en : x.hi) : ''; }
function shortName(s) { return String(s).replace(/\s*\([^)]*\)/g, '').trim(); }
function pExamName(id) {
  id = id || PK.exam; var n = CFG && CFG.examNames && CFG.examNames[id], e = (Array.isArray(n) && n[0] ? n : null) || EXAM_PACKS[id];
  return e ? T(e[0], e[1] || e[0]) : String(id).replace(/_/g, ' ').toUpperCase();
}
// topic name without a "Subject: " prefix that only repeats the subject ("Biology: Blood" under Biology -> "Blood")
function tn(x, m) {
  var en = m ? m.L === 'en' : ST.lang === 'en', t = en ? x.T.en : x.T.hi, s = shortName(en ? x.S.en : x.S.hi);
  return t.indexOf(s + ': ') === 0 && t.length > s.length + 2 ? t.slice(s.length + 2) : t;
}
function pCrumbSC(x) { var s = shortName(nm(x.S)), c = nm(x.C); return c && c !== s ? s + ' › ' + c : s; }
function pCrumb(o) { return pCrumbSC(o) + ' › ' + tn(o); }
function pLocked(o) { return PK.lock && o.T.rank >= PK.free; }
function pCtx() { return ST.px && ST.px.exam === PK.exam ? ST.px : {}; }
function pSetCtx(o) { ST.px = { exam: PK.exam, s: o.S.id, c: o.C ? o.C.id : '', t: o.T ? o.T.id : '' }; saveState(); pPaintCtx(); }
function pPaintCtx() {
  if (!PK.on) return;
  $('ctx').style.display = 'flex';
  $('ctxExamTxt').textContent = pExamName();
  var c = pCtx(), o = c.t && PK.top[c.t], S = c.s && PK.subj[c.s];
  $('ctxTopicTxt').textContent = o ? shortName(nm(o.S)) + ' › ' + tn(o) : S ? shortName(nm(S)) : T('विषय चुनिए', 'Choose a subject');
  $('langTxt').textContent = ST.lang === 'en' ? 'English' : 'हिंदी';
}

/* ---------------- home: subjects first ---------------- */
function pSubjects() { return PK.tree.subjects.filter(function (S) { return S.topics > 0 && (S.ol > 0 || S.q > 0); }); }
function pSubjChips(want) {
  return pSubjects().map(function (S) { return { label: (SUBJ_ICONS[S.id] || '📘') + ' ' + shortName(nm(S)), act: 'pS', arg: { s: S.id, want: want || '' } }; });
}
function pHome(first) {
  var nmu = uname(), items = pSubjChips();
  if (ST.wrong.length) items.push({ label: T('🔁 मेरी ग़लतियाँ (' + ST.wrong.length + ')', '🔁 My mistakes (' + ST.wrong.length + ')'), act: 'retry', cls: 'gold' });
  var head = first ? T('नमस्ते' + (nmu ? ' ' + nmu : '') + '! 🙏 मैं ALFA Study Bot हूँ। मेरा हर जवाब ALFA की जाँची हुई सामग्री से आता है, अंदाज़े से नहीं।\n\n', 'Hello' + (nmu ? ' ' + nmu : '') + '! 🙏 I am ALFA Study Bot. Every answer comes from ALFA\'s checked content, never from a guess.\n\n') : '';
  return say({ k: 'chips', d: { crumb: '🎯 ' + pExamName(), text: head + T('कौन-सा विषय पढ़ना है? नीचे से चुनिए।\nया कोई टॉपिक या सवाल लिखिए या बोलिए, जैसे “महात्मा बुद्ध”।', 'Which subject would you like to study? Choose below.\nOr type or speak a topic or a question, e.g. “Mahatma Buddha”.'), items: items } });
}
function pWantWord(w) { return w === 'mcq' ? T('MCQ अभ्यास', 'MCQ practice') : w === 'pyq' ? T('पिछले वर्षों के प्रश्न', 'previous-year questions') : w === 'one' ? T('वन-लाइनर', 'one-liners') : w === 'notes' ? T('स्टडी नोट्स', 'study notes') : ''; }
function pAskSubject(want) {
  return say({ k: 'chips', d: { crumb: '🎯 ' + pExamName(), text: T('किस विषय के ' + pWantWord(want) + '? विषय चुनिए:', pWantWord(want).replace(/^./, function (c) { return c.toUpperCase(); }) + ' of which subject? Choose:'), items: pSubjChips(want).concat([MENU_CHIP()]) } });
}
function pSubject(a) {
  var S = PK.subj[a.s]; if (!S) return pHome();
  ST.px = { exam: PK.exam, s: S.id, c: '', t: '' }; saveState(); pPaintCtx();
  var ch = S.chapters.filter(function (C) { return C.topics.length; });
  if (ch.length === 1) return pChapter({ s: S.id, c: ch[0].id, want: a.want });
  var items = ch.map(function (C) { return { label: nm(C) + ' · ' + C.topics.length, act: 'pC', arg: { s: S.id, c: C.id, want: a.want || '' } }; });
  items.push({ label: T('🔥 सबसे ज़्यादा पूछे गए टॉपिक', '🔥 Most-asked topics'), act: 'pTop', arg: { s: S.id, want: a.want || '' }, cls: 'gold' });
  items.push({ label: T('↩ दूसरा विषय', '↩ Another subject'), act: 'menu', cls: 'ghost' });
  return say({ k: 'chips', d: { crumb: shortName(nm(S)), text: T((SUBJ_ICONS[S.id] || '📘') + ' ' + shortName(nm(S)) + ': ' + ch.length + ' भाग। कौन-सा भाग? (अंक = टॉपिक)', (SUBJ_ICONS[S.id] || '📘') + ' ' + shortName(nm(S)) + ': ' + ch.length + ' parts. Which part? (number = topics)'), items: items } });
}
function pTopicChip(o, want) { return { label: tn(o) + (pLocked(o) ? ' 🔒' : ''), act: 'pT', arg: { t: o.T.id, want: want || '' } }; }
function pChapter(a) {
  var x = PK.chap[a.c]; if (!x) return pSubject(a);
  ST.px = { exam: PK.exam, s: x.S.id, c: x.C.id, t: '' }; saveState(); pPaintCtx();
  var off = a.off || 0, list = x.C.topics, N = 12;
  var items = list.slice(off, off + N).map(function (T2) { return pTopicChip(PK.top[T2.id], a.want); });
  if (list.length > off + N) items.push({ label: T('और टॉपिक ▾', 'More topics ▾'), act: 'pC', arg: { s: a.s, c: a.c, want: a.want || '', off: off + N }, cls: 'ghost' });
  items.push({ label: T('↩ ' + shortName(nm(x.S)) + ' के भाग', '↩ Parts of ' + shortName(nm(x.S))), act: 'pS', arg: { s: x.S.id, want: a.want || '' }, cls: 'ghost' });
  return say({ k: 'chips', d: { crumb: pCrumbSC(x), text: off ? T('और टॉपिक (' + (off + 1) + '–' + Math.min(list.length, off + N) + ' / ' + list.length + '):', 'More topics (' + (off + 1) + '–' + Math.min(list.length, off + N) + ' of ' + list.length + '):')
    : T('कौन-सा टॉपिक?' + (PK.lock ? ' (🔒 = Pro में)' : ''), 'Which topic?' + (PK.lock ? ' (🔒 = in Pro)' : '')), items: items } });
}
function pTopTopics(a) {
  var S = PK.subj[a.s]; if (!S) return pHome();
  return pcall('topTopics', PK.exam, a.s, 8).then(function (l) {
    l = l.filter(function (o) { return o.pyq > 0; });
    if (!l.length) return say({ k: 'chips', d: { text: T('इस विषय में पिछले वर्षों के प्रश्नों की गिनती अभी नहीं है।', 'There is no previous-year count for this subject yet.'), items: [MENU_CHIP()] } });
    var items = l.map(function (o) { var x = PK.top[o.t]; return { label: tn(x) + ' · ' + o.pyq + ' PYQ' + (pLocked(x) ? ' 🔒' : ''), act: 'pT', arg: { t: o.t, want: a.want || '' } }; });
    items.push(MENU_CHIP());
    return say({ k: 'chips', d: { crumb: shortName(nm(S)), text: T('🔥 ' + pExamName() + ' के पिछले पेपरों में ' + shortName(nm(S)) + ' के सबसे ज़्यादा पूछे गए टॉपिक:', '🔥 Most-asked ' + shortName(nm(S)) + ' topics in past ' + pExamName() + ' papers:'), items: items } });
  });
}

/* ---------------- "what do you need on this topic?" ---------------- */
function pTopic(a) {
  var x = PK.top[a.t]; if (!x) return pHome();
  pSetCtx(x);
  if (a.want) return pNeed({ what: a.want, s: x.S.id, t: a.t, term: a.term || '' });
  return pcall('topicNeed', PK.exam, a.t, { lang: ST.lang, term: a.term || '' }).then(function (o) {
    if (!o) return pHome();
    return say({ k: 'need', d: { o: o, term: (o.olTerm || o.qTerm) ? a.term : '' } });
  });
}
R.need = function (m) {
  var o = m.d.o, en = m.L === 'en', x = bubbleRow(m, 'wide need'), xx = PK.top[o.t], lock = !!(xx && pLocked(xx));
  var sN = shortName(en ? o.sen : o.shi), cN = en ? o.cen : o.chi, tN = en ? o.en : o.hi;
  if (tN.indexOf(sN + ': ') === 0 && tN.length > sN.length + 2) tN = tN.slice(sN.length + 2);
  x.b.appendChild(el('div', 'crumb', cN && cN !== sN ? sN + ' › ' + cN : sN));
  x.b.appendChild(el('div', 'main', (m.d.term ? '“' + m.d.term + '” · ' : '') + tN + (lock ? ' 🔒' : '')));
  x.b.appendChild(el('div', 'note', en ? 'What do you need on this topic?' : 'इस टॉपिक पर आपको क्या चाहिए?'));
  var ys = Object.keys(o.years || {}).sort(), yr = ys.length ? (ys.length > 1 ? ys[0] + '–' + ys[ys.length - 1] : ys[0]) : '';
  var cells = [
    ['notes', '📖', en ? 'Study notes' : 'स्टडी नोट्स', o.notes ? (en ? 'whole topic, opens in the app' : 'पूरा टॉपिक, ऐप में खुलेगा') : (en ? 'not ready yet' : 'अभी तैयार नहीं'), !!o.notes],
    ['one', '📝', en ? 'One-liners' : 'वन-लाइनर', o.nOl ? o.nOl + (en ? ' points to remember' : ' याद रखने वाले बिंदु') : (en ? 'none in English yet' : 'अभी नहीं'), o.nOl > 0],
    ['mcq', '🎯', en ? 'MCQ practice' : 'MCQ अभ्यास', o.nQ ? o.nQ + (en ? ' questions' : ' प्रश्न') : (en ? 'none in English yet' : 'अभी नहीं'), o.nQ > 0],
    ['pyq', '🗂️', en ? 'Previous-year questions' : 'पिछले वर्षों के प्रश्न', o.nPyq ? o.nPyq + (en ? ' questions' : ' प्रश्न') + (yr ? ' · ' + yr : '') : (en ? 'none in this topic' : 'इस टॉपिक में नहीं'), o.nPyq > 0]];
  var g = el('div', 'ngrid');
  cells.forEach(function (c) {
    var b = el('button', 'ncell' + (c[4] ? '' : ' off') + (m.d.last === c[0] ? ' sel' : ''));
    b.appendChild(el('i', '', c[1])); var s = el('span'); s.appendChild(el('b', '', c[2])); s.appendChild(el('small', '', c[3])); b.appendChild(s);
    if (!c[4]) b.disabled = true;
    b.onclick = function () { if (RO || !c[4]) return; m.d.last = c[0]; saveChat(); rerender(m); act('pNeed', { what: c[0], s: o.s, t: o.t, term: m.d.term || '' }, c[1] + ' ' + c[2]); };
    g.appendChild(b);
  });
  x.b.appendChild(g);
  if (en && (o.olMissing || o.qMissing)) x.b.appendChild(el('div', 'note', 'English is not ready yet for ' + [o.olMissing ? o.olMissing + ' one-liners' : '', o.qMissing ? o.qMissing + ' questions' : ''].filter(Boolean).join(' and ') + ' of this topic, so they are left out here. They are available in Hindi (tap the language button on top).'));
  if (lock) x.b.appendChild(el('div', 'note', en ? '🔒 This topic is in Pro. The first ' + PK.free + ' topics of every subject are free.' : '🔒 यह टॉपिक Pro में है। हर विषय के पहले ' + PK.free + ' टॉपिक मुफ़्त हैं।'));
  x.b.appendChild(metaLine(m)); return x.row;
};
function pLockMsg(x) {
  var free = []; x.S.chapters.forEach(function (C) { C.topics.forEach(function (T2) { if (T2.rank < PK.free) free.push(PK.top[T2.id]); }); });
  var items = [{ label: T('🔓 Pro देखें', '🔓 See Pro'), act: 'pPro', arg: { t: x.T.id }, cls: 'gold', once: false }];
  free.forEach(function (f) { items.push({ label: '🆓 ' + tn(f), act: 'pT', arg: { t: f.T.id } }); });
  items.push(MENU_CHIP());
  return say({ k: 'chips', d: { crumb: pCrumb(x), text: T('🔒 “' + tn(x) + '” Pro में है। ' + shortName(nm(x.S)) + ' के पहले ' + PK.free + ' टॉपिक मुफ़्त हैं, वे नीचे हैं।', '🔒 “' + tn(x) + '” is in Pro. The first ' + PK.free + ' topics of ' + shortName(nm(x.S)) + ' are free; they are below.'), items: items } });
}
function pNeed(a) {
  var x = PK.top[a.t]; if (!x) return pHome();
  pSetCtx(x);
  if (pLocked(x)) return pLockMsg(x);
  if (a.what === 'notes') return pNotes(x);
  if (a.what === 'one') return pOne(a);
  if (a.what === 'mcq') return pMcq(a);
  return pPyq(a);
}
function pNotes(x) {
  if (!x.T.notes) return say({ k: 'chips', d: { crumb: pCrumb(x), text: T('“' + tn(x) + '” के स्टडी नोट्स अभी तैयार नहीं हैं। तब तक वन-लाइनर और MCQ से पढ़िए:', 'Study notes of “' + tn(x) + '” are not ready yet. Until then, use the one-liners and MCQs:'), items: pFollow(x, 'notes') } });
  var sent = pPost({ t: 'open', k: 'notes', exam: PK.exam, topic: x.T.id });
  return say({ k: 'chips', d: { crumb: pCrumb(x), text: sent ? T('📖 “' + tn(x) + '” के नोट्स खोल रहा हूँ। पढ़कर वापस आइए, फिर MCQ से जाँच लीजिए।', '📖 Opening the notes of “' + tn(x) + '”. Come back after reading and check yourself with MCQs.')
    : T('📖 “' + tn(x) + '” के नोट्स OPrep ऐप के पढ़ाई टैब में हैं।', '📖 The notes of “' + tn(x) + '” are in the Study tab of the OPrep app.'), items: pFollow(x, 'notes') } });
}
// what a student usually wants next on the same topic
function pFollow(x, done, extra) {
  var base = { s: x.S.id, t: x.T.id }, items = (extra || []).slice();
  if (done !== 'mcq') items.push({ label: T('🎯 इसी टॉपिक के MCQ', '🎯 MCQs of this topic'), act: 'pNeed', arg: Object.assign({ what: 'mcq' }, base), cls: items.length ? '' : 'gold' });
  if (done !== 'one') items.push({ label: T('📝 वन-लाइनर', '📝 One-liners'), act: 'pNeed', arg: Object.assign({ what: 'one' }, base) });
  if (done !== 'pyq' && x.T.pyq > 0) items.push({ label: T('🗂️ पिछले वर्षों के प्रश्न', '🗂️ Previous-year questions'), act: 'pNeed', arg: Object.assign({ what: 'pyq' }, base) });
  if (done !== 'notes' && x.T.notes) items.push({ label: T('📖 नोट्स', '📖 Notes'), act: 'pNeed', arg: Object.assign({ what: 'notes' }, base) });
  var nx = pNextTopic(x); if (nx && done === 'mcq') items.push({ label: T('▶ अगला टॉपिक: ', '▶ Next topic: ') + tn(nx), act: 'pT', arg: { t: nx.T.id } });
  items.push(MENU_CHIP());
  return items;
}
function pNextTopic(x) {
  var all = []; x.S.chapters.forEach(function (C) { C.topics.forEach(function (T2) { all.push(T2); }); });
  for (var i = 0; i < all.length - 1; i++) if (all[i].id === x.T.id) return PK.top[all[i + 1].id];
  return null;
}
function pOne(a) {
  var x = PK.top[a.t], off = a.off || 0, L = ST.lang;
  return pcall('olList', PK.exam, { s: a.s, t: a.t }, { lang: L, off: off, n: 8, term: a.term || '' }).then(function (r) {
    if (!r.list.length) {
      var none = off ? T('इस टॉपिक के वन-लाइनर पूरे हो गए। 👍', 'That was the last one-liner of this topic. 👍')
        : (L === 'en' && r.missing ? 'The ' + r.missing + ' one-liners of this topic do not have English yet, so I am not showing them. They are available in Hindi.' : T('इस टॉपिक के वन-लाइनर अभी नहीं हैं।', 'There are no one-liners for this topic yet.'));
      return say({ k: 'chips', d: { crumb: pCrumb(x), text: none, items: pFollow(x, 'one') } });
    }
    say({ k: 'list', d: { crumb: pCrumb(x), off: off, title: (r.term && a.term ? '“' + a.term + '” · ' : '') + T('वन-लाइनर ' + (off + 1) + '–' + (off + r.list.length) + ' / ' + r.total, 'One-liners ' + (off + 1) + '–' + (off + r.list.length) + ' of ' + r.total),
      note: L === 'en' && r.missing ? r.missing + ' more one-liners of this topic have no English yet; they are left out here.' : '', items: r.list.map(function (v) { return { text: v.text }; }) } });
    goalTick();
    var more = r.total > off + r.list.length ? [{ label: T('और वन-लाइनर ▾', 'More one-liners ▾'), act: 'pMore', arg: { s: a.s, t: a.t, term: a.term || '', off: off + 8 }, cls: 'gold' }] : [];
    return say({ k: 'chips', d: { items: pFollow(x, 'one', more) } });
  });
}
var PSEEN = {};
function pRef(a) { var r = { s: a.s }; if (a.t) r.t = a.t; return r; }
function pMcq(a) {
  var x = a.t ? PK.top[a.t] : null, key = 'M|' + PK.exam + '|' + a.s + '|' + (a.t || '') + '|' + (a.term || '') + '|' + ST.lang, seen = PSEEN[key] = PSEEN[key] || [], L = ST.lang;
  return pcall('qList', PK.exam, pRef(a), { lang: L, n: 5, exclude: seen, term: a.term || '' }).then(function (r) {
    if (!r.list.length && seen.length) { PSEEN[key] = []; return say({ k: 'chips', d: { text: T('इस टॉपिक के सारे ' + r.total + ' प्रश्न इस बैठक में हो गए। 👏 दोबारा शुरू से करें?', 'All ' + r.total + ' questions of this topic are done in this sitting. 👏 Start again from the top?'), items: [{ label: T('🔁 हाँ, दोबारा', '🔁 Yes, again'), act: 'pNeed', arg: { what: 'mcq', s: a.s, t: a.t, term: a.term || '' }, cls: 'gold' }].concat(x ? pFollow(x, 'mcq') : [MENU_CHIP()]) } }); }
    if (!r.list.length) return say({ k: 'chips', d: { text: L === 'en' && r.missing ? 'The ' + r.missing + ' questions here do not have English yet, so I am not showing them. They are available in Hindi.' : T('इस टॉपिक के MCQ अभी नहीं हैं।', 'There are no MCQs for this topic yet.'), items: x ? pFollow(x, 'mcq') : [MENU_CHIP()] } });
    r.list.forEach(function (q) { seen.push(q.key); });
    runRound(r.list, { p: { s: a.s, t: a.t || '', term: a.term || '' }, crumb: x ? pCrumb(x) : shortName(nm(PK.subj[a.s])) });
  });
}
function pPyq(a) {
  var x = PK.top[a.t], key = 'Y|' + PK.exam + '|' + a.t + '|' + ST.lang, seen = PSEEN[key] = PSEEN[key] || [], L = ST.lang;
  return pcall('qList', PK.exam, { s: a.s, t: a.t }, { lang: L, n: 4, pyq: true, order: 'recent', exclude: seen }).then(function (r) {
    if (!r.list.length) return say({ k: 'chips', d: { crumb: pCrumb(x), text: seen.length ? T('इस टॉपिक के सारे ' + r.total + ' पिछले प्रश्न आप देख चुके हैं। 👍', 'You have seen all ' + r.total + ' previous-year questions of this topic. 👍')
      : (L === 'en' && r.missing ? 'The ' + r.missing + ' previous-year questions of this topic do not have English yet, so I am not showing them. They are available in Hindi.' : T('इस टॉपिक से ' + pExamName() + ' के पिछले पेपरों का प्रश्न हमारी सामग्री में नहीं है।', 'Our content has no question from past ' + pExamName() + ' papers on this topic.')), items: pFollow(x, 'pyq') } });
    var from = seen.length; r.list.forEach(function (q) { seen.push(q.key); });
    var ys = Object.keys(r.years).sort().reverse().slice(0, 6).map(function (y) { return y + ' ×' + r.years[y]; }).join(' · ');
    say({ k: 'pyqs', d: { crumb: pCrumb(x), title: T('🗂️ पिछले वर्षों के प्रश्न ' + (from + 1) + '–' + seen.length + ' / ' + r.total + ' (नए पहले)', '🗂️ Previous-year questions ' + (from + 1) + '–' + seen.length + ' of ' + r.total + ' (latest first)'),
      note: (ys ? T('किस वर्ष कितने: ', 'By year: ') + ys : '') + (L === 'en' && r.missing ? (ys ? '\n' : '') + r.missing + ' more have no English yet; they are left out here.' : ''), list: r.list } });
    goalTick();
    var more = r.left > r.list.length ? [{ label: T('और पिछले प्रश्न ▾', 'More previous questions ▾'), act: 'pNeed', arg: { what: 'pyq', s: a.s, t: a.t }, cls: 'gold' }] : [];
    return say({ k: 'chips', d: { items: pFollow(x, 'pyq', more) } });
  });
}
// wrong-question keys of both kinds: "P:…" from the packs, the rest from the big bank
function pRoundByKeys(keys) {
  var pk = keys.filter(function (k) { return String(k).indexOf('P:') === 0; }), old = keys.filter(function (k) { return String(k).indexOf('P:') !== 0; });
  if (pk.length) return pcall('qByKeys', pk.slice(0, 5), ST.lang).then(function (qs) { runRound(qs, { p: null, keys: true }); });
  if (old.length && ST.lang !== 'en') return call('mcqByKeys', old.slice(0, 5)).then(function (qs) { runRound(qs, { exam: examCode() }); });
  return runRound([], {});
}

/* ---------------- typed / spoken text ---------------- */
var P_FILL = {};
('के का की को में से पर दो दीजिए दिखाओ दिखाइए बताओ बताइए चाहिए मुझे हमें कुछ कराओ कराइए करना है हैं लो और भी इस इसके इसका इसी टॉपिक विषय वाले वाला ' +
 'of on for from in the a an some me my i we want need give show please do tell about and this that topic subject its with ' +
 'ke ka ki ko me mein se par do dijiye dikhao batao bataiye chahiye mujhe hume kuch karao karna hai lo aur bhi is iske iska isi wale wala').split(' ').forEach(function (w) { P_FILL[w] = 1; });
var P_NEED = [
  ['pyq', /(pyqs?|previous[- ]?years?( questions?| papers?)?|past (questions?|papers?)|asked questions?|पिछले (साल|वर्ष|वर्षों)( के)?( प्रश्न| पेपर| सवाल)?|पुराने (प्रश्न|सवाल)|पूछे गए (प्रश्न|सवाल)|पीवाईक्यू|pichhle saal( ke)?( prashn| sawal| paper)?|purane (prashn|sawal))/i],
  ['mcq', /(mcqs?|एमसीक्यू|quiz|क्विज़|क्विज|objective|practice( questions?)?|अभ्यास( प्रश्न)?|प्रश्न अभ्यास|tests?|टेस्ट|abhyas|सवाल हल|प्रश्न हल)/i],
  ['one', /(one[- ]?liners?|oneliners?|वन[- ]?लाइनर|वनलाइनर|one lines?|important points?|मुख्य बिंदु|महत्वपूर्ण बिंदु)/i],
  ['notes', /(study notes?|notes?|स्टडी नोट्स|नोट्स|नोट|theory|थ्योरी)/i]];
function pNeedWord(text) {
  var low = ' ' + String(text).toLowerCase() + ' ';
  for (var i = 0; i < P_NEED.length; i++) {
    var m = new RegExp('(^|[^a-z\\u0900-\\u097F])' + P_NEED[i][1].source + '(?![a-z\\u0900-\\u097F])', 'i').exec(low);
    if (m) return { what: P_NEED[i][0], rest: pStrip(low.replace(m[0], ' ')) };
  }
  return null;
}
function pStrip(s) { return String(s).toLowerCase().replace(/[?？!।.,:;"'“”‘’()]+/g, ' ').split(/\s+/).filter(function (w) { return w && !P_FILL[w]; }).join(' ').trim(); }
function pIsQuestion(t) {
  return /[?？]/.test(t) || /(^|\s)(कौन|क्या|कब|कहाँ|कहां|किस|किसे|किसने|किसको|किन|कितने|कितनी|कितना|कैसे|क्यों|who|whom|whose|what|when|where|which|how|why|kaun|kya|kab|kahan|kaha|kis|kisne|kise|kitne|kitni|kitna|kaise|kyon|kyu|kyun)(\s|$)/i.test(t);
}
var P_CHG = /(change|switch|badlo|badal|badle|badalna|बदलो|बदल|बदलें|बदलना|बदलिए|दूसरा|दूसरी|dusra|dusri|another|other|select|choose|चुनो|चुनना|chuno)/i;
function pCommand(text) {
  var t = ' ' + text.toLowerCase().replace(/[?？!।.,]+/g, ' ') + ' ', chg = P_CHG.test(t);
  if (/^\s*(menu|मेन्यू|मेनू|home|होम|main menu|शुरू|start)\s*$/i.test(t)) return function () { return pHome(); };
  if (/(^|\s)(language|भाषा|bhasha|lang)(\s|$)/i.test(t) && (chg || t.trim().split(/\s+/).length <= 3)) {
    var to = /(english|eng|अंग्रेज़ी|अंग्रेजी|इंग्लिश|angrezi)/i.test(t) ? 'en' : /(hindi|हिंदी|हिन्दी|hindee)/i.test(t) ? 'hi' : (ST.lang === 'en' ? 'hi' : 'en');
    return function () { return pSetLang(to); };
  }
  if (/^\s*(in |into )?(english|eng|अंग्रेज़ी|अंग्रेजी|इंग्लिश|angrezi|hindi|हिंदी|हिन्दी|hindee)(\s+(me|mein|में|mai|language|भाषा))?(\s+(batao|bataiye|बताओ|बताइए|bolo|बोलो|karo|करो|kariye|करिए|kar do|कर दो|likho|लिखो|chalo|चलो|please|chahiye|चाहिए|dikhao|दिखाओ))*\s*$/i.test(t)) {
    var to2 = /(hindi|हिंदी|हिन्दी|hindee)/i.test(t) ? 'hi' : 'en';
    return function () { return pSetLang(to2); };
  }
  if (chg && /(^|\s)(exam|परीक्षा|pariksha|एग्जाम)(\s|$)/i.test(t)) return function () { openDrawer('exam'); return say({ k: 'text', d: { text: T('🎯 नीचे से परीक्षा चुनिए।', '🎯 Choose the exam from the sheet below.') } }, true); };
  var subjW = /(^|\s)(subjects?|विषय|vishay|सब्जेक्ट)(\s|$)/i.test(t), topW = /(^|\s)(topics?|टॉपिक|chapters?|अध्याय|चैप्टर|adhyay)(\s|$)/i.test(t);
  if (chg && (subjW || topW)) {
    var rest = pStrip(t.replace(P_CHG, ' ').replace(/(subjects?|विषय|vishay|सब्जेक्ट|topics?|टॉपिक|chapters?|अध्याय|चैप्टर|adhyay)/gi, ' ').replace(/(^|\s)(to|into|ko|को|karo|करो|kar|कर|dijiye|दीजिए|hai|है|karna|करना)(?=\s|$)/gi, ' '));
    if (rest) return function () { return pFindTopic(rest, '', text); };
    var c = pCtx();
    if (topW && !subjW && c.s) return function () { return c.c ? pChapter({ s: c.s, c: c.c }) : pSubject({ s: c.s }); };
    return function () { return pHome(); };
  }
  var mo = t.trim().match(/^(open|show|start|go to|खोलो|खोलिए|दिखाओ|दिखाइए|kholo|dikhao)\s+(.+)$/i) || t.trim().match(/^(.+?)\s+(open|खोलो|खोलिए|दिखाओ|दिखाइए|kholo|dikhao|khol do|खोल दो)$/i);
  if (mo) { var body = pStrip(/^(open|show|start|go to|खोलो|खोलिए|दिखाओ|दिखाइए|kholo|dikhao)$/i.test(mo[1]) ? mo[2] : mo[1]); if (body && !pIsQuestion(body) && !pNeedWord(text)) return function () { return pFindTopic(body, '', text, false, true); }; }
  return null;
}
var P_SMALL = [
  [/^\s*(hi+|hello+|hey|namaste|namaskar|नमस्ते|नमस्कार|हाय|हेलो|हैलो|good (morning|evening|afternoon|night)|प्रणाम|pranam)\s*[!.]*\s*$/i, function () { return T('नमस्ते' + (uname() ? ' ' + uname() : '') + '! 🙏 कोई विषय चुनिए, या टॉपिक या सवाल लिखिए।', 'Hello' + (uname() ? ' ' + uname() : '') + '! 🙏 Choose a subject, or type a topic or a question.'); }],
  [/^\s*(thanks?|thank you|thank u|thx|धन्यवाद|शुक्रिया|थैंक्स|थैंक यू|dhanyavad|shukriya)\s*[!.]*\s*$/i, function () { return T('आपका स्वागत है! पढ़ते रहिए, आज का लक्ष्य पूरा कीजिए। 🔥', 'You are welcome! Keep studying and finish today\'s goal. 🔥'); }],
  [/^\s*(ok+|okay|k|ठीक|ठीक है|theek|thik|theek hai|accha|achha|अच्छा|हाँ|हां|haan|yes|no|नहीं|nahi|hmm+|हम्म)\s*[!.]*\s*$/i, function () { return T('👍 अगला टॉपिक या सवाल लिखिए, या 🧭 से मेन्यू खोलिए।', '👍 Type the next topic or question, or open the menu with 🧭.'); }],
  [/(who are you|what are you|tum kaun|aap kaun|आप कौन|तुम कौन|your name|tumhara naam|aapka naam|आपका नाम)/i, function () { return T('मैं ALFA Study Bot हूँ, ALFA Academy का अध्ययन-साथी। मैं केवल ALFA की जाँची हुई सामग्री से जवाब देता हूँ; जो उसमें नहीं है, उस पर साफ़ मना कर देता हूँ।', 'I am ALFA Study Bot, ALFA Academy\'s study companion. I answer only from ALFA\'s checked content; when something is not in it, I say so plainly.'); }]];
function pRoute(text) {
  for (var i = 0; i < P_SMALL.length; i++) if (P_SMALL[i][0].test(text)) return say({ k: 'text', d: { text: P_SMALL[i][1]() } });
  var cmd = pCommand(text); if (cmd) return cmd();
  var need = pNeedWord(text);
  if (need) {
    if (!need.rest) { var c = pCtx(); return c.t && PK.top[c.t] ? pNeed({ what: need.what, s: c.s, t: c.t }) : pAskSubject(need.what); }
    return pFindTopic(need.rest, need.what, text);
  }
  if (pIsQuestion(text)) return pAnswer(text).then(function (ok) { return ok ? null : pFindTopic(text, '', text, true); });
  return pFindTopic(text, '', text);
}
// which subject / part / topic does the text name?
// words that sit in many topic names: when they are the only thing a topic's name shares with what was typed, the topic is offered, not opened
var P_GEN = {}; 'first second third last world war wars general india indian modern ancient medieval history system national new old great basic introduction part'.split(' ').forEach(function (w) { P_GEN[w] = 1; });
function pOnlyGeneric(body, x) {
  var name = ' ' + String(x.T.en || '').toLowerCase().replace(/[^a-z0-9]+/g, ' ') + ' ', ws = String(body).toLowerCase().split(/[^a-z0-9]+/).filter(function (w) { return w.length > 2; });
  var hit = ws.filter(function (w) { return name.indexOf(' ' + w + ' ') >= 0; }), other = ws.filter(function (w) { return !P_GEN[w] && name.indexOf(' ' + w + ' ') < 0; });
  return hit.length > 0 && hit.every(function (w) { return P_GEN[w]; }) && other.length > 0;
}
// a subject typed by its name ("maths", "open maths", "गणित", "bio"): the subject itself, in every exam, whatever its full name is there ("Elementary Mathematics")
var P_SUBJ_ALIAS = { maths: 'mathematics', math: 'mathematics', ganit: 'गणित', bio: 'biology', gk: 'general', gs: 'general', itihas: 'इतिहास', bhugol: 'भूगोल', vigyan: 'विज्ञान', angrezi: 'english', 'अंग्रेजी': 'अंग्रेज़ी', 'हिन्दी': 'हिंदी' };
function pSubjByName(body) {
  var ws = String(body).toLowerCase().split(/\s+/).filter(Boolean).map(function (w) { return P_SUBJ_ALIAS[w] || w; });
  if (!ws.length || ws.length > 3) return null;
  var found = [];
  Object.keys(PK.subj).forEach(function (id) {
    var S = PK.subj[id], names = (' ' + S.en + ' ' + S.hi + ' ').toLowerCase().replace(/[&(),/-]+/g, ' ');
    if (ws.every(function (w) { return names.indexOf(' ' + w + ' ') >= 0; })) found.push(id);
  });
  return found.length === 1 ? found[0] : null;
}
function pFindTopic(body, want, orig, noAnswer, subjFirst) {
  var sid = !pIsQuestion(orig || body) && pSubjByName(body); if (sid) return pSubject({ s: sid, want: want });
  // "… of India" is in half the topic names: the country alone must not choose the topic
  var sb = body.split(/\s+/).filter(function (w) { return !/^(india|indian|india's|indias|bharat|भारत|भारतीय|भारत के|of|the|in)$/i.test(w); }).join(' ') || body;
  return pcall('search', PK.exam, sb, ST.lang).then(function (r) {
    var tp = (r.topics || []).filter(function (o) { return o.nameScore >= 0.2 || o.hits >= 5; }), top = tp[0];   // a topic that only mentions a word once or twice is not a suggestion
    if (r.subject && (subjFirst || (r.q.length === 1 && r.subject.score >= 0.95))) return pSubject({ s: r.subject.s, want: want });   // "open maths": the subject, not a topic that has the word in its name
    if (r.subject && r.q.length <= 2 && (!top || top.nameScore <= r.subject.score + 0.05)) return pSubject({ s: r.subject.s, want: want });
    if (r.chapter && (!top || top.nameScore < r.chapter.score)) return pChapter({ s: r.chapter.s, c: r.chapter.c, want: want });
    // one clear topic: the only one, a strong name match, or the only one whose NAME matches at all (the others only mention the words)
    var autoOk = (!pIsQuestion(orig || body) || (top && top.nameScore >= 0.6)) && !(top && PK.top[top.t] && pOnlyGeneric(sb, PK.top[top.t]));   // a question opens a topic by itself only when the topic's NAME is what was asked
    if (top && autoOk && ((tp.length === 1 && top.nameScore >= 0.2) || (top.nameScore >= 0.95 && tp.length > 1 && tp[1].nameScore < top.nameScore) || (top.nameScore >= 0.6 && tp.length > 1 && tp[1].nameScore < top.nameScore - 0.1) || (top.nameScore >= 0.2 && tp.slice(1).every(function (o) { return o.nameScore < 0.1; })))) return pTopic({ t: top.t, want: want, term: top.nameScore < 0.2 ? body : '' });
    if (tp.length) {
      var items = tp.map(function (o) { var x = PK.top[o.t]; return { label: tn(x) + ' · ' + shortName(nm(x.S)) + (pLocked(x) ? ' 🔒' : ''), act: 'pT', arg: { t: o.t, want: want || '', term: o.nameScore < 0.2 ? body : '' } }; });
      items.push(MENU_CHIP());
      return say({ k: 'chips', d: { text: (noAnswer ? T('इसका सीधा जवाब हमारी जाँची हुई सामग्री में नहीं मिला, और मैं अंदाज़े से जवाब नहीं देता। ', 'I could not find a direct answer in our checked content, and I do not answer by guessing. ') : '') + T('“' + body + '” इन टॉपिक में मिला। कौन-सा खोलूँ?', '“' + body + '” appears in these topics. Which one shall I open?'), items: items } });
    }
    if (noAnswer) return pNotFound(orig);
    return pAnswer(orig).then(function (ok) { return ok ? null : pNotFound(orig); });
  });
}
function pNotFound(text) {
  QUEUE.push({ text: String(text).slice(0, 200), time: Date.now(), lang: ST.lang, status: 'pending' }); if (QUEUE.length > 100) QUEUE = QUEUE.slice(-100); LS.set('sb_extra_queue', QUEUE);
  return say({ k: 'chips', d: { text: T('यह अभी ' + pExamName() + ' की हमारी जाँची हुई सामग्री में नहीं मिला। मैं अंदाज़े से जवाब नहीं देता।\nवर्तनी बदलकर या टॉपिक का नाम लिखकर देखिए, या विषय चुनिए:', 'I could not find this in our checked ' + pExamName() + ' content, and I do not answer by guessing.\nTry another spelling or the topic name, or choose a subject:'), items: pSubjChips().slice(0, 8).concat([MENU_CHIP()]) } });
}
// roman Hindi ("bihar ki rajdhani kya hai") is Hindi: it is searched in the Hindi lines, never in the English ones
var P_ROMAN_HI = /(^|[^a-z])(ka|ki|ke|ko|mein|hai|hain|tha|thi|kya|kaun|kab|kahan|kaha|kis|kisne|kise|kisko|kitne|kitni|kitna|kaise|kyon|kyu|kyun|hua|hui|hue|aur|nahi|nahin|wala|wale|wali|batao|bataiye|kisliye|konsa|kaunsa)(?![a-z])/i;
// A typed question. The index searched is the language the student TYPED in (Devanagari, roman Hindi or English);
// the answer is always shown in the language they CHOSE, and only when that row has clean text in it.
var P_OFFICE = /(president|army chief|navy chief|air chief|chief of|head of|\bchief\b|\bhead\b|सेना प्रमुख|सेनाध्यक्ष|प्रमुख|गवर्नर|sena pramukh|pramukh|prime minister|chief minister|governor|chief justice|speaker|chairman|chairperson|chief of|cji|\bcm\b|\bpm\b|minister|commissioner|secretary general|director general|captain|राष्ट्रपति|प्रधानमंत्री|प्रधान मंत्री|मुख्यमंत्री|मुख्य मंत्री|राज्यपाल|न्यायाधीश|अध्यक्ष|सभापति|मंत्री|आयुक्त|महासचिव|कप्तान|rashtrapati|pradhan ?mantri|mukhya ?mantri|rajyapal|adhyaksh|mantri)/i;
var P_NOW = /(\bwho is\b|\bwho's\b|\bwho are\b|कौन है|कौन हैं|kaun hai|\bcurrent(ly)?\b|\bpresent(ly)?\b|\bat present\b|\bnow\b|\btoday\b|वर्तमान|मौजूदा|अभी|आजकल|vartaman|abhi)/i;
var P_PAST = /(\bfirst\b|\bwas\b|\bwere\b|प्रथम|पहले|पहला|पहली|(^|\s)(थे|था|थी)(?=\s|$|[?।])|pratham|pehle|pahle|(kaun|kon)\s+(the|tha|thi)\b)/i;
// "who is the Chief Minister of Bihar": the holder of an office changes, and old papers carry old names. Without a dated list of holders the bot does not answer.
function pIsHolderNow(text) { return P_NOW.test(text) && (/(\bcurrent(ly)?\b|\bpresent(ly)?\b|\bat present\b|वर्तमान|मौजूदा|vartaman)/i.test(text) || (P_OFFICE.test(text) && !P_PAST.test(text))); }
function pAnswer(text) {
  if (pIsHolderNow(text)) {
    say({ k: 'chips', d: { text: T('पद पर बैठे व्यक्ति बदलते रहते हैं, और पुराने पेपरों में पुराने नाम हैं। ग़लत नाम न जाए, इसलिए “अभी कौन है” वाले सवाल का जवाब मैं नहीं देता।\nताज़ा नाम के लिए ऐप का समसामयिकी (Current Affairs) भाग देखिए।', 'People in office change, and old papers carry old names. So that a wrong name never reaches you, I do not answer “who is … now” questions.\nFor the latest name, see Current Affairs in the app.'), items: [MENU_CHIP()] } });
    return Promise.resolve(true);
  }
  var L = ST.lang, dev = /[\u0900-\u097F]/.test(text), idx = [dev || P_ROMAN_HI.test(text) ? 'hi' : 'en'];
  function tryIdx(k) {
    if (k >= idx.length) return Promise.resolve(null);
    return pcall('findQ', PK.exam, text, idx[k], L).then(function (g) {
      if (g) return { q: g.q, text: g.ans, fact: g.fact, label: g.pyq ? (g.label || (g.year ? T('पिछला पेपर ', 'Previous-year paper ') + g.year : '')) : '', key: g.key, topic: g.topic, sup: [] };
      return pcall('find', PK.exam, text, idx[k], L).then(function (f) {
        if (f) return { q: '', text: f.text, fact: '', label: '', key: 'P:' + PK.exam + ':ol:' + f.id, topic: f.topic, sup: f.sup || [], sname: f.topic ? '' : (L === 'en' ? f.sen : f.shi) };
        return tryIdx(k + 1);
      });
    });
  }
  return tryIdx(0).then(function (a) {
    if (a) return pShowAns(a);
    if (L === 'en' || !dev) return false;          // the big Hindi bank is asked only Hindi questions written in Devanagari
    return pBank(text);
  }).catch(function () { return false; });
}
function pShowAns(a) {
  var o = a.topic, x = o && PK.top[o.t], en = ST.lang === 'en';
  var crumb = x ? pCrumb(x) : (a.sname || '');
  var res = { lang: en ? 'en' : 'hi', q: a.q, fact: a.fact, label: a.label, main: { key: a.key, text: a.text, en: a.text, subj: crumb, topic: '', subtopic: '', status: 0 }, support: (a.sup || []).slice(0, 3).map(function (s) { return { text: s, en: s }; }) };
  ST.nAns++; saveState();
  say({ k: 'pans', d: { res: res, crumb: crumb, bm: BMS.some(function (b) { return b.key === a.key; }) } });
  goalTick(); addPts(2, 'ask');
  if (x) { pSetCtx(x); say({ k: 'chips', d: { text: T('“' + tn(x) + '” पर और क्या चाहिए?', 'What else do you need on “' + tn(x) + '”?'), items: pFollow(x, '') } }); }
  return true;
}
R.pans = function (m) {
  var a = m.d.res, mf = a.main, en = m.L === 'en', x = bubbleRow(m, 'answer wide');
  if (m.d.crumb) x.b.appendChild(el('div', 'crumb', m.d.crumb));
  if (a.q) x.b.appendChild(el('div', 'note qline', (en ? 'Q. ' : 'प्र. ') + a.q));
  x.b.appendChild(el('div', 'main', (a.q ? '✅ ' : '') + mf.text));
  if (a.fact) x.b.appendChild(el('div', 'expl', '💡 ' + a.fact));
  if (a.support && a.support.length) {
    var al = el('div', 'also'); al.appendChild(el('h5', '', en ? 'Also remember' : 'साथ में याद रखें'));
    a.support.forEach(function (s) { al.appendChild(el('p', '', s.text)); }); x.b.appendChild(al);
  }
  var tg = el('div', 'tags'); tg.appendChild(el('span', 'tag', en ? '✓ From ALFA-checked content' : '✓ ALFA की जाँची सामग्री से'));
  if (a.label) tg.appendChild(el('span', 'tag o', '📝 ' + a.label));
  x.b.appendChild(tg);
  var bm = el('button', 'bm' + (m.d.bm ? ' on' : ''), m.d.bm ? '★' : '☆'); bm.setAttribute('aria-label', en ? 'Bookmark' : 'बुकमार्क');
  bm.onclick = function () { if (!RO) toggleBm(m); };
  x.b.appendChild(bm); x.b.appendChild(metaLine(m)); return x.row;
};
// Hindi only: the big v4 bank (History, Polity, Biology; exam, date and shift tags). Opens on first use.
var P_BANK_TOLD = false;
function pBank(text) {
  if (!P_BANK_TOLD) { P_BANK_TOLD = true; if (!READY) say({ k: 'text', d: { text: 'ALFA का बड़ा अध्ययन-बैंक खोल रहा हूँ (एक बार, कुछ पल)…' } }, true); }
  return call('ask', text, examCode()).then(function (r) {
    if (!r || r.type !== 'answer' || !r.main || !pBankFits(text, r)) return false;
    r.lang = 'hi'; showAnswer(r); goalTick(); addPts(2, 'ask'); return true;
  }).catch(function () { return false; });
}
// second look at a big-bank answer: every content word of the question (by its first letters) must be in the answer shown; otherwise it is not an answer
var P_STOPQ = {};
('का की के को में से पर ने और या है हैं था थे थी हो हुआ हुई हुए होता होती होते गया गई गए किया कि यह वह इस उस एक भी तो ही तक लिए साथ द्वारा कौन क्या कब कहाँ कहां किस किसे किसने किसको किन कितने कितना कितनी कैसे क्यों सा सी से बताओ बताइए नाम थीं').split(' ').forEach(function (w) { P_STOPQ[w] = 1; });
function pBankFits(text, r) {
  var ans = ' ' + [r.main.text].concat((r.support || []).map(function (s) { return s.text; })).join(' ').replace(/\u093C/g, '') + ' ';
  var words = String(text).replace(/\u093C/g, '').replace(/[^\u0900-\u097F0-9A-Za-z]+/g, ' ').trim().split(' ').filter(function (w) { return w.length > 1 && !P_STOPQ[w]; });
  if (!words.length) return false;
  var miss = 0;
  for (var i = 0; i < words.length; i++) { var w = words[i], stem = /^[0-9]+$/.test(w) ? w : w.slice(0, Math.max(3, w.length - 2)); if (ans.indexOf(stem) < 0) miss++; }
  return miss === 0;
}
var P_EXAM_RX = /(दरोगा|दारोगा|सिपाही|कांस्टेबल|ssc|एसएससी|cgl|chsl|mts|ntpc|एनटीपीसी|group ?d|ग्रुप ?डी|cpo|upsc|uppsc|bpsc|bssc|बीएसएससी|ldc|एलडीसी|सचिवालय सहायक|rpf|up ?si|यूपी पुलिस|रेलवे|railway|rrb|daroga|sipahi)/i;

/* ---------------- language and exam ---------------- */
function pSetLang(l) {
  l = l === 'en' ? 'en' : 'hi';
  if (ST.lang === l) return say({ k: 'text', d: { text: T('भाषा पहले से हिंदी है।', 'The language is already English.') } }, true);
  ST.lang = l; saveState(); paintStatic(); pPaintCtx(); if ($('app').classList.contains('dopen')) paintDrawer();
  say({ k: 'text', d: { text: T('भाषा: हिंदी। अब विषय, वन-लाइनर, प्रश्न और विकल्प सब हिंदी में आएँगे।', 'Language: English. Subjects, one-liners, questions and options now all come in English.') } }, true);
  var r = ST.round;
  if (r && r.src && r.src.p !== undefined && r.i < r.qs.length) {
    var keys = r.qs.slice(r.i).map(function (q) { return q.key; });
    return pcall('qByKeys', keys, l).then(function (qs) { r.qs = r.qs.slice(0, r.i).concat(qs); saveState(); nextQ(); });
  }
  var c = pCtx();
  return c.t && PK.top[c.t] ? pTopic({ t: c.t }) : pHome();
}
function pSetExam(id) {
  if (id === PK.exam) { closeDrawer(); return; }
  closeDrawer();
  return pOpen(id).then(function () {
    ST.pexam = id; ST.px = {}; ST.round = null; ST.profile.exam = pExamTag(id); saveState(); paintStatic(); pPaintCtx();
    say({ k: 'text', d: { text: T('🎯 परीक्षा: ' + pExamName() + '। अब विषय, प्रश्न और पिछले वर्षों के पेपर इसी परीक्षा के हैं। (यह बदलाव केवल Study Bot में है।)', '🎯 Exam: ' + pExamName() + '. Subjects, questions and previous-year papers now follow this exam. (This change applies inside Study Bot only.)') } }, true);
    return pHome();
  }).catch(function () { say({ k: 'text', d: { text: T('इस परीक्षा की सामग्री नहीं खुल पाई।', 'The content of this exam could not be opened.') } }); });
}

/* ---------------- bottom sheet: essentials ---------------- */
var SH = { s: '', c: '' };
function pRow(b, icon, label, val, fn, cls) {
  var btn = el('button', 'prow' + (cls ? ' ' + cls : '')); btn.appendChild(el('i', '', icon)); btn.appendChild(el('span', '', label));
  if (val) btn.appendChild(el('em', '', val));
  btn.onclick = fn; b.appendChild(btn); return btn;
}
function pCell(g, icon, label, val, fn, cls) {
  var btn = el('button', 'pcell' + (cls ? ' ' + cls : '')); btn.appendChild(el('i', '', icon)); btn.appendChild(el('span', '', label));
  if (val) btn.appendChild(el('em', '', val));
  btn.onclick = fn; g.appendChild(btn); return btn;
}
function pSheet(b) {
  if (TAB !== 'home' && TAB !== 'subj' && TAB !== 'exam') return false;
  if (TAB === 'home') {
    $('dTitle').textContent = T('ज़रूरी विकल्प', 'Essentials');
    var c = pCtx(), x = c.t && PK.top[c.t];
    if (x) {
      var hd = el('div', 'phead'); hd.appendChild(el('small', '', pCrumbSC(x))); hd.appendChild(el('b', '', tn(x) + (pLocked(x) ? ' 🔒' : '')));
      var q = el('div', 'pquick');
      [['notes', '📖', T('नोट्स', 'Notes')], ['one', '📝', T('वन-लाइनर', 'One-liners')], ['mcq', '🎯', 'MCQ'], ['pyq', '🗂️', 'PYQ']].forEach(function (k) {
        var bq = el('button', '', k[1] + ' ' + k[2]); bq.onclick = function () { closeDrawer(); if (RO) return; act('pNeed', { what: k[0], s: x.S.id, t: x.T.id }, k[1] + ' ' + k[2]); }; q.appendChild(bq);
      });
      hd.appendChild(q); b.appendChild(hd);
    }
    pRow(b, '📚', T('विषय / टॉपिक बदलें', 'Change subject / topic'), c.s && PK.subj[c.s] ? shortName(nm(PK.subj[c.s])) : '', function () { SH = { s: '', c: '' }; TAB = 'subj'; paintDrawer(); }, 'hot');
    var lr = el('div', 'prow seg'); lr.appendChild(el('i', '', 'अ/A')); lr.appendChild(el('span', '', T('भाषा', 'Language')));
    [['hi', 'हिंदी'], ['en', 'English']].forEach(function (p) { var sb = el('button', 'segb' + (ST.lang === p[0] ? ' sel' : ''), p[1]); sb.onclick = function () { if (RO || ST.lang === p[0]) return; closeDrawer(); pSetLang(p[0]); }; lr.appendChild(sb); });
    b.appendChild(lr);
    pRow(b, '🎯', T('परीक्षा', 'Exam'), pExamName(), function () { TAB = 'exam'; paintDrawer(); });
    var g = el('div', 'pgrid');
    pCell(g, '🔁', T('मेरी ग़लतियाँ', 'My mistakes'), String(ST.wrong.length), function () { closeDrawer(); if (RO) return; if (!ST.wrong.length) return say({ k: 'text', d: { text: T('अभी कोई ग़लत प्रश्न जमा नहीं है। 👍', 'No wrong questions saved yet. 👍') } }, true); act('retry', null, T('🔁 मेरी ग़लतियाँ', '🔁 My mistakes')); });
    pCell(g, '🎲', T('झटपट MCQ', 'Quick MCQ'), '', function () { closeDrawer(); if (RO) return; act('pQuick', null, T('🎲 झटपट MCQ', '🎲 Quick MCQ')); });
    pCell(g, '☆', T('बुकमार्क', 'Bookmarks'), String(BMS.length), function () { TAB = 'bm'; paintDrawer(); });
    pCell(g, '💾', T('चैट-फ़ाइलें', 'Chat files'), String(FILES.length), function () { TAB = 'files'; paintDrawer(); });
    pCell(g, '⭐', T('पॉइंट्स', 'Points'), fmt(ST.points), function () { TAB = 'pts'; paintDrawer(); });
    pCell(g, '🔥', T('स्ट्रीक', 'Streak'), Math.min(5, ST.dayCount) + '/5', function () { TAB = 'streak'; paintDrawer(); });
    pCell(g, '❓', T('मदद', 'Help'), '', function () { TAB = 'help'; paintDrawer(); });
    pCell(g, ST.sound ? '🔔' : '🔕', T('आवाज़', 'Sound'), ST.sound ? T('चालू', 'On') : T('बंद', 'Off'), function () { ST.sound = !ST.sound; saveState(); paintDrawer(); });
    b.appendChild(g);
    pRow(b, '➕', T('नई चैट', 'New chat'), '', function () { sheetConfirm(T('मौजूदा चैट साफ़ करके नई चैट शुरू करें? (सहेजी फ़ाइलें और बुकमार्क रहेंगे)', 'Clear this chat and start a new one? (Saved files and bookmarks stay.)'), T('नई चैट', 'New chat'), newChat); }, 'red');
    return true;
  }
  var bk = el('button', 'sbtn back', T('‹ वापस', '‹ Back'));
  if (TAB === 'exam') {
    $('dTitle').textContent = '🎯 ' + T('परीक्षा चुनिए', 'Choose the exam');
    bk.onclick = function () { TAB = 'home'; paintDrawer(); }; b.appendChild(bk);
    (CFG.exams || Object.keys(EXAM_PACKS)).filter(pExamOk).forEach(function (id) {
      pRow(b, id === PK.exam ? '✓' : '🎯', pExamName(id), '', function () { if (!RO) pSetExam(id); }, id === PK.exam ? 'sel' : '');
    });
    b.appendChild(el('div', 'note', T('परीक्षा बदलने पर विषय, प्रश्न और पिछले वर्षों के पेपर उसी परीक्षा के हो जाते हैं।', 'Subjects, questions and previous-year papers follow the exam you choose.')));
    return true;
  }
  // subject › part › topic, all inside the sheet
  var S = SH.s && PK.subj[SH.s], Cx = SH.c && PK.chap[SH.c], cur = pCtx();
  $('dTitle').textContent = Cx ? nm(Cx.C) : S ? shortName(nm(S)) : '📚 ' + T('विषय चुनिए', 'Choose a subject');
  bk.onclick = function () { if (SH.c) SH.c = ''; else if (SH.s) SH.s = ''; else TAB = 'home'; paintDrawer(); }; b.appendChild(bk);
  if (!S) { pSubjects().forEach(function (S2) { pRow(b, SUBJ_ICONS[S2.id] || '📘', shortName(nm(S2)), S2.topics + T(' टॉपिक', ' topics'), function () { var ch = S2.chapters.filter(function (C) { return C.topics.length; }); SH = { s: S2.id, c: ch.length === 1 ? ch[0].id : '' }; paintDrawer(); $('dbody').scrollTop = 0; }, cur.s === S2.id ? 'sel' : ''); }); return true; }
  if (!Cx) { S.chapters.filter(function (C) { return C.topics.length; }).forEach(function (C) { pRow(b, '📂', nm(C), C.topics.length + T(' टॉपिक', ' topics'), function () { SH.c = C.id; paintDrawer(); $('dbody').scrollTop = 0; }, cur.c === C.id ? 'sel' : ''); }); return true; }
  Cx.C.topics.forEach(function (T2) {
    var x2 = PK.top[T2.id];
    pRow(b, pLocked(x2) ? '🔒' : '📄', tn(x2), (T2.pyq ? T2.pyq + ' PYQ' : T2.q ? T2.q + ' Q' : ''), function () { closeDrawer(); if (RO) return; act('pT', { t: T2.id }, tn(x2)); }, cur.t === T2.id ? 'sel' : '');
  });
  return true;
}

/* ---------------- actions ---------------- */
var PA = {
  pS: function (a, l) { me(l); return pSubject(a); },
  pC: function (a, l) { me(l); return pChapter(a); },
  pT: function (a, l) { me(l); return pTopic(a); },
  pTop: function (a, l) { me(l); return pTopTopics(a); },
  pNeed: function (a, l) { me(l); return pNeed(a); },
  pMore: function (a, l) { me(l); return pOne(a); },
  pPro: function (a, l) { me(l); if (!pPost({ t: 'open', k: 'pro', exam: PK.exam, topic: a && a.t || '' })) say({ k: 'text', d: { text: T('Pro की जानकारी OPrep ऐप में मिलेगी।', 'Pro details are in the OPrep app.') } }, true); },
  pQuick: function (a, l) {
    me(l); var c = pCtx(), x = c.t && PK.top[c.t];
    if (x && !pLocked(x)) return pMcq({ s: x.S.id, t: x.T.id });
    var S = c.s && PK.subj[c.s] ? PK.subj[c.s] : pSubjects()[Math.floor(Math.random() * pSubjects().length)];
    if (!PK.lock) return pMcq({ s: S.id });
    var free = []; S.chapters.forEach(function (C) { C.topics.forEach(function (T2) { if (T2.rank < PK.free && T2.q > 0) free.push(T2); }); });
    if (!free.length) return pSubject({ s: S.id });
    var f = free[Math.floor(Math.random() * free.length)]; pSetCtx(PK.top[f.id]); return pMcq({ s: S.id, t: f.id });
  }
};

/* ---------------- start ---------------- */
function pBoot() {
  PK.lock = CFG.pro === false; PK.free = typeof CFG.free === 'number' ? CFG.free : 2;
  var appLang = CFG.lang === 'en' ? 'en' : 'hi', appExam = pExamOk(CFG.exam) ? CFG.exam : 'daroga';
  // the bot follows the app's language and exam; a change made inside the bot lasts until the app's own setting changes
  var langMoved = !ST.lang || ST.appLang !== appLang, examMoved = !ST.pexam || ST.appExam !== appExam, fresh = ST.v !== 5;
  if (langMoved) ST.lang = appLang;
  if (examMoved) { ST.pexam = appExam; ST.px = {}; ST.round = null; }
  if (fresh) { CHAT = []; saveChat(); ST.round = null; ST.wrong = ST.wrong.filter(function (w) { return String(w.k).indexOf('P:') === 0; }); }
  ST.appLang = appLang; ST.appExam = appExam; ST.v = 5; if (ST.onb !== 'done') ST.onb = 'later';
  if (!pExamOk(ST.pexam)) ST.pexam = appExam;
  ST.profile.exam = pExamTag(ST.pexam); saveState();
  $('app').classList.add('pk');
  paintHeader(); paintWatermark(); initVoice(); paintStatic();
  try {
    PK.W = new Worker('pack.js');
    PK.W.onmessage = function (e) { var m = e.data || {}, p = PK.pend[m.id]; if (!p) return; delete PK.pend[m.id]; if (m.error) p.rej(new Error(m.error)); else p.res(m.result); };
  } catch (e) { return pFail(); }
  $('loadTxt').textContent = T('सामग्री खुल रही है…', 'Opening the content…');
  return pOpen(ST.pexam).catch(function () { if (ST.pexam !== appExam) { ST.pexam = appExam; return pOpen(appExam); } throw new Error('pack'); }).then(function () {
    PK.on = true; $('load').classList.add('done'); paintStatic(); pPaintCtx();
    if (!CHAT.length) return pHome(true);
    CHAT.forEach(append); scrollEnd();
    if (langMoved || examMoved) { say({ k: 'text', d: { text: T('ऐप के अनुसार: ' + pExamName() + ' · हिंदी।', 'Following the app: ' + pExamName() + ' · English.') } }, true); return pHome(); }
    if (ST.wrong.length && ST.wrongDay && ST.wrongDay < today()) {
      var w = ST.wrong[ST.wrong.length - 1]; ST.wrongDay = today(); saveState();
      say({ k: 'chips', d: { text: T('पिछली बार आप यहाँ अटके थे: “' + w.q + '” आज फिर कोशिश?', 'Last time you got stuck here: “' + w.q + '” Try again today?'), items: [{ label: T('🎯 हाँ, फिर से', '🎯 Yes, again'), act: 'retry', cls: 'gold' }, { label: T('बाद में', 'Later'), act: 'stop', cls: 'ghost' }] } });
    }
  }).catch(pFail);
}
function pFail() { $('loadTxt').textContent = T('सामग्री नहीं खुल पाई, पन्ना दोबारा खोलिए', 'The content could not open; please reopen this page'); }

// the app tells the bot when Pro opens (or was open all along), so the 🔒 marks go away without a reload
window.__oprepPro = function (v) { var was = PK.lock; PK.lock = !v; if (was !== PK.lock && PK.on && $('app').classList.contains('dopen')) paintDrawer(); };

$('ctxExam').onclick = function () { if (PK.on) openDrawer('exam'); };
$('ctxTopic').onclick = function () { if (!PK.on) return; var c = pCtx(); SH = { s: c.s || '', c: c.c || '' }; openDrawer('subj'); };

boot();
