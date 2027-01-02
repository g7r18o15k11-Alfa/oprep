/* Work with Claude · काम की डायरी
   mount(डिब्बा, {load, open, head, en}) : load() → JSON या Promise(JSON), open(url) → लिंक खोलना, head:false → ऊपर की पट्टी नहीं, en:true → English बटन
   AI (वैकल्पिक, न दें तो पन्ने पर AI का नाम भी नहीं): ask({q, rows, en}) → Promise({found, say, ids, rs, cost}), cost() → Promise(ख़र्च), voice() → Promise(बोला हुआ पाठ)
     रिले से जोड़ना: var ai = WORKDIARY.relay({url: () → रिले का पता (…/ait/v1), token: () → Boss के Google खाते का token}); फिर mount में ask: ai.ask, cost: ai.cost
   update(JSON) : नई प्रति, पन्ना जहाँ खुला है वहीं रहता है;  unmount() : बंद
   नाम केवल यहीं बदलें ↓ */
var WORKDIARY = (function () {
  'use strict';
  var NAME = 'Work with Claude', SUB = 'काम की डायरी';

  var CAT = {
    class: 'क्लास सामग्री', exam: 'परीक्षा सामग्री', video: 'वीडियो', app: 'ऐप', web: 'वेबसाइट',
    ad: 'विज्ञापन', acad: 'अकादमी', bank: 'प्रश्न-बैंक', system: 'व्यवस्था और फ़ैसले'
  };
  var MOE = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  var DYE = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
  var MON = ['जनवरी', 'फ़रवरी', 'मार्च', 'अप्रैल', 'मई', 'जून', 'जुलाई', 'अगस्त', 'सितंबर', 'अक्टूबर', 'नवंबर', 'दिसंबर'];
  var DAY = ['रविवार', 'सोमवार', 'मंगलवार', 'बुधवार', 'गुरुवार', 'शुक्रवार', 'शनिवार'];
  // खोज में अंग्रेज़ी या दूसरे रूप में लिखा शब्द भी मिले
  var SAME = [['biology', 'bio', 'जीव'], ['physics', 'भौतिक'], ['chemistry', 'रसायन'], ['history', 'इतिहास'], ['geography', 'भूगोल'],
    ['polity', 'राजव्यवस्था'], ['economy', 'economics', 'अर्थव्यवस्था'], ['math', 'maths', 'गणित'], ['hindi', 'हिंदी'], ['english', 'अंग्रेज़ी'],
    ['video', 'reel', 'वीडियो', 'रील'], ['app', 'apk', 'ऐप', 'एप'], ['sipahi', 'सिपाही'], ['daroga', 'दरोगा'], ['homework', 'होमवर्क'],
    ['hostel', 'हॉस्टल'], ['website', 'वेबसाइट'], ['generator', 'जनरेटर'], ['academy', 'अकादमी'], ['leads', 'लीड्स'],
    ['gurukul', 'गुरुकुल'], ['studio', 'स्टूडियो'], ['mind', 'माइंड'], ['oprep', 'ओप्रेप', 'ओपरेप'], ['prahar', 'प्रहार'], ['mindmap', 'माइंड मैप'], ['omr', 'ओएमआर'], ['key', 'कुंजी'], ['ppt', 'पीपीटी'], ['pdf', 'पीडीएफ']];

  // English रूप: ऐप की भाषा English हो तो बटन और शीर्षक (काम के नाम जैसे लिखे हैं वैसे ही)
  var EN = {
    'क्लास सामग्री': 'Class material', 'परीक्षा सामग्री': 'Exam material', 'वीडियो': 'Videos', 'ऐप': 'Apps', 'वेबसाइट': 'Website', 'विज्ञापन': 'Promotion',
    'अकादमी': 'Academy', 'प्रश्न-बैंक': 'Question bank', 'व्यवस्था और फ़ैसले': 'Systems and decisions', 'सार': 'Summary', 'रोज़नामचा': 'Diary', 'श्रेणी': 'Categories',
    'सब': 'All', 'सब प्रकार': 'All types', 'काम': 'items', 'विषय': 'subjects', 'टॉपिक': 'topics', 'स्लाइड': 'slides', 'छात्र PDF': 'Student PDF', 'आज': 'Today', 'और': 'and',
    'क्लास PPT': 'Class PPT', 'ऐप के संस्करण': 'app versions', 'पिछला महीना': 'Previous month', 'अगला महीना': 'Next month', 'छाँटें': 'Filter', 'प्रकार': 'Type',
    'किस दिन कितने काम': 'Work done each day', 'खंभा छूने पर वह तारीख़ खुलती है।': 'Tap a bar to open that date.', 'महीने की और बड़ी उपलब्धियाँ': 'More achievements this month',
    'विषय और टॉपिक': 'Subjects and topics', 'हर टॉपिक की ताज़ा PPT, छात्र-PDF, होमवर्क और कुंजी।': 'Latest PPT, student PDF, homework and key for every topic.',
    'क्लास सामग्री के सब काम': 'All class work', 'सब श्रेणियाँ': 'All categories', 'हर ऐप के सब संस्करण देखें': 'See every version of each app', 'ताज़ा APK': 'Latest APK',
    'सब फ़ाइलें, नोट सहित': 'All files and notes', 'नाम छूने पर उसके सब संस्करण खुलते हैं। बिना APK बटन वाले संस्करण पुराने हैं, उनकी जगह नया आ चुका है।': 'Tap a name to see all its versions. Versions without an APK button have been replaced.',
    'पूरे रिकॉर्ड में खोजें': 'Search the whole record', 'खोजें: जीव 2.5, जनरेटर, रील…': 'Search: bio 2.5, generator, reel…', 'खोज मिटाएँ': 'Clear search', 'डायरी के हिस्से': 'Diary sections',
    'डायरी खुल रही है…': 'Opening the diary…', 'डायरी अभी नहीं खुली। इंटरनेट देखकर दोबारा कोशिश कीजिए।': 'The diary did not open. Check the internet and try again.', 'दोबारा कोशिश करें': 'Try again',
    'और दिखाएँ': 'Show more', 'जगह मिला': 'found', 'रिकॉर्ड में नहीं मिला। छोटा शब्द लिखकर देखिए, जैसे जीव 2.5, जनरेटर या हॉस्टल।': 'was not found in the record. Try a shorter word, such as bio 2.5, generator or hostel.', 'ताज़ा': 'Updated', 'AI से पूछें': 'Ask AI', 'AI रिकॉर्ड पढ़ रहा है…': 'AI is reading the record…', 'बोलकर पूछें': 'Ask by voice', 'खोजें या पूछें: जीव 2.5 कब बना?': 'Search or ask: when was bio 2.5 made?',
    'रिकॉर्ड में नहीं मिला': 'Not found in the record', 'यह बात डायरी में लिखी नहीं है। कुछ और शब्दों में पूछकर देखिए।': 'The diary does not say this. Try asking in other words.', 'AI का जवाब': 'AI answer',
    'जवाब इन कामों से बना': 'Based on these items', 'इस सवाल पर': 'This question', 'इस महीने': 'This month', 'AI का ख़र्च': 'AI cost', 'अनुमान': 'estimate', 'सवाल': 'questions',
    'AI इस समय जवाब नहीं दे पाया। थोड़ी देर बाद दोबारा पूछिए।': 'AI could not answer just now. Please try again shortly.', 'यह सुविधा केवल निदेशक के Google खाते से चलती है।': "This works only from the director's Google account.",
    'ये सब शब्द एक साथ किसी एक काम में नहीं मिले। पूरा सवाल हो तो AI से पूछिए।': 'No single item has all these words. If this is a question, ask AI.',
    'आवाज़ समझ नहीं आई। दोबारा बोलिए या लिख दीजिए।': 'Could not hear that. Speak again or type it.', 'ख़र्च अभी नहीं दिख पाया।': 'The cost could not be loaded.', 'पूरे AI सर्वर का इस महीने का ख़र्च, बच्चों के AI टीचर सहित': "Whole AI server this month, including the students' AI teacher",
    'Google के गिने टोकन और दाम से निकाला, ₹96 प्रति डॉलर पर। असली बिल थोड़ा अलग हो सकता है।': 'Worked out from Google token counts and prices, at ₹96 per dollar. The real bill may differ slightly.', 'सीमा': 'limit', 'पैसे': 'paise',
    'बड़े काम': 'main items', 'दिन': 'days'
  };
  function T(s) { return opt && opt.en && EN[s] || s; }

  var box, opt, D, idx, sums, st, timer, ans = {}, busy = '', cost = null, costBad = false;
  var $ = function (s) { return box.querySelector(s); };
  function esc(s) { return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]; }); }
  function num(n) { return Number(n).toLocaleString('en-IN'); }
  function url(r) {
    return r.slice(0, 2) === 'f/' ? 'https://drive.google.com/file/d/' + r.slice(2) + '/view'
      : r.slice(0, 2) === 'd/' ? 'https://drive.google.com/drive/folders/' + r.slice(2) : r;
  }
  function parts(d) { var a = d.split('-').map(Number); return { y: a[0], m: a[1], d: a[2], w: new Date(a[0], a[1] - 1, a[2]).getDay() }; }
  function dateHi(d) { var p = parts(d); return p.d + ' ' + mn(p.m); }
  function mn(m) { return (opt.en ? MOE : MON)[m - 1]; }
  function monHi(m) { var a = m.split('-'); return mn(a[1]) + ' ' + a[0]; }
  function today() { var t = new Date(); return t.getFullYear() + '-' + ('0' + (t.getMonth() + 1)).slice(-2) + '-' + ('0' + t.getDate()).slice(-2); }
  function fold(s) {
    return String(s).normalize('NFD').replace(/\u093c/g, '').normalize('NFC').toLowerCase()
      .replace(/ँ/g, 'ं').replace(/ऍ|ॅ|ै/g, 'े').replace(/ॉ/g, 'ा').replace(/ौ/g, 'ो').replace(/ी/g, 'ि').replace(/ू/g, 'ु').replace(/[-–"'“”,;:()]/g, ' ').replace(/\s+/g, ' ').trim();
  }

  /* ---------- टुकड़े ---------- */
  function a(name, ref, cls) { return '<a class="wd-a ' + (cls || '') + '" href="' + esc(url(ref)) + '" target="_blank" rel="noopener">' + esc(name) + '</a>'; }
  function links(l) { return l && l.length ? '<div class="wd-links">' + l.map(function (x) { return a(x[0], x[1]); }).join('') + '</div>' : ''; }
  var KIND = { PPT: 'ppt', PDF: 'pdf', 'वीडियो': 'vid', 'पोस्टर': 'vid', 'ऐप': 'app', 'नमूना': 'app', 'सेवा': 'app', 'फ़ैसला': 'dec', 'योजना': 'dec', 'वेबसाइट': 'web' };
  function badge(t) { return '<span class="wd-b wd-b-' + (KIND[t] || 'oth') + '">' + esc(t) + '</span>'; }
  function row(e, date) {
    return '<article class="wd-row' + (e.s ? ' wd-star' : '') + '">' + badge(e.t) + '<div class="wd-rb"><h4>' + esc(e.n) + '</h4>' +
      (e.g ? '<p>' + esc(e.g) + '</p>' : '') + (date ? '<p class="wd-when">' + dateHi(e.d) + ' · ' + esc(T(CAT[e.c])) + '</p>' : '') + links(e.l) + '</div></article>';
  }
  function fold2(id, head, body, open) {
    return '<details class="wd-d" data-k="' + esc(id) + '"' + (open ? ' open' : '') + '><summary>' + head + '<i class="wd-ar" aria-hidden="true"></i></summary><div class="wd-in">' + body + '</div></details>';
  }
  function empty(t) { return '<p class="wd-none">' + esc(t) + '</p>'; }

  /* ---------- 1. सार ---------- */
  function vSum() {
    var ms = Object.keys(D.months).sort(), m = st.mon, x = D.months[m], i = ms.indexOf(m), best = x.ach[0];
    var h = '<div class="wd-mon"><button type="button" data-mon="' + (ms[i - 1] || '') + '"' + (i > 0 ? '' : ' disabled') + ' aria-label="' + T('पिछला महीना') + '">‹</button><h2>' + monHi(m) +
      '</h2><button type="button" data-mon="' + (ms[i + 1] || '') + '"' + (i < ms.length - 1 ? '' : ' disabled') + ' aria-label="' + T('अगला महीना') + '">›</button></div>';
    if (best) h += '<section class="wd-hero"><span class="wd-eye" lang="en">Achievement of the Month</span><h3>' + esc(best.n) + '</h3><p>' + esc(best.g) + '</p>' + links(best.l) + '</section>';
    var t = [[x.ppt, T('क्लास PPT')], [x.pdf, 'PDF'], [x.video, T('वीडियो')], [x.ver, x.app + ' ' + T('ऐप के संस्करण')]];
    h += '<div class="wd-tiles">' + t.map(function (q) { return '<div class="wd-tile"><b>' + num(q[0]) + '</b><span>' + esc(q[1]) + '</span></div>'; }).join('') + '</div>' +
      '<p class="wd-note">' + (opt.en ? 'Counted from the files in Drive, up to ' + dateHi(D.cnt) + '.' : 'Drive की फ़ाइलों से गिना, ' + dateHi(D.cnt) + ' तक।') + (x.note ? ' ' + esc(x.note) : '') + '</p>';
    var by = {}, max = 1, p = m.split('-'), n = new Date(p[0], p[1], 0).getDate();
    D.entries.forEach(function (e) { if (e.d.slice(0, 7) === m) { by[e.d] = (by[e.d] || 0) + 1; max = Math.max(max, by[e.d]); } });
    h += '<section class="wd-card"><h3 class="wd-h">' + T('किस दिन कितने काम') + '</h3><p class="wd-note">' + (opt.en ? x.work + ' main items in ' + x.days + ' days. ' : x.days + ' दिन में ' + x.work + ' बड़े काम। ') + T('खंभा छूने पर वह तारीख़ खुलती है।') + '</p><div class="wd-bars">';
    for (var d = 1; d <= n; d++) {
      var k = m + '-' + ('0' + d).slice(-2), c = by[k] || 0;
      h += '<button type="button"' + (c ? ' data-day="' + k + '"' : ' disabled') + ' aria-label="' + dateHi(k) + ', ' + c + ' ' + T('काम') + '"><span style="height:' + (c ? Math.max(6, Math.round(c / max * 100)) : 0) + '%"></span>' +
        '<em>' + (d === 1 || d % 5 === 0 && d < 31 ? d : '') + '</em></button>';
    }
    h += '</div></section>';
    if (x.ach.length > 1) h += '<section class="wd-card"><h3 class="wd-h">' + T('महीने की और बड़ी उपलब्धियाँ') + '</h3>' + x.ach.slice(1).map(function (q) {
      return '<div class="wd-ach"><h4>' + esc(q.n) + '</h4><p>' + esc(q.g) + '</p>' + links(q.l) + '</div>';
    }).join('') + '</section>';
    return h + costBox();
  }

  /* ---------- 2. रोज़नामचा ---------- */
  function chips(cur, attr) {
    var c = {};
    D.entries.forEach(function (e) { c[e.c] = (c[e.c] || 0) + 1; });
    return '<div class="wd-chips" role="group" aria-label="' + T('छाँटें') + '">' + [['', 'सब']].concat(Object.keys(CAT).filter(function (k) { return c[k]; }).map(function (k) { return [k, CAT[k]]; })).map(function (q) {
      return '<button type="button" ' + attr + '="' + q[0] + '" aria-pressed="' + (cur === q[0]) + '">' + esc(T(q[1])) + '</button>';
    }).join('') + '</div>';
  }
  function vLog() {
    var g = {}, order = [], t = today(), h = chips(st.cat, 'data-cat');
    D.entries.forEach(function (e) { if (st.cat && e.c !== st.cat) return; if (!g[e.d]) { g[e.d] = []; order.push(e.d); } g[e.d].push(e); });
    var mon = '';
    order.forEach(function (d, i) {
      var p = parts(d), m = d.slice(0, 7);
      if (m !== mon) { mon = m; h += '<h2 class="wd-mh">' + monHi(m) + '</h2>'; }
      var kinds = {};
      g[d].forEach(function (e) { kinds[e.t] = (kinds[e.t] || 0) + 1; });
      var sum = Object.keys(kinds).map(function (k) { return kinds[k] + ' ' + k; }).slice(0, 4).join(', ');
      h += fold2(d, '<span class="wd-date"><b>' + p.d + '</b><small>' + mn(p.m) + '</small></span><span class="wd-dt"><strong>' + (d === t ? T('आज') + ', ' : '') + (opt.en ? DYE : DAY)[p.w] + '</strong><small>' + esc(sum) + '</small></span><span class="wd-n">' + g[d].length + '</span>',
        g[d].map(function (e) { return row(e); }).join(''), st.day ? d === st.day : i === 0);
    });
    return h;
  }

  /* ---------- 3. श्रेणी ---------- */
  function topicRow(t) {
    var l = [];
    if (t[2]) l.push(['PPT' + (t[3] ? ', ' + t[3] + ' ' + T('स्लाइड') : ''), 'f/' + t[2]]);
    if (t[1]) l.push([T('छात्र PDF'), 'f/' + t[1]]);
    return '<div class="wd-top"><h4>' + esc(t[0]) + '</h4>' + links(l.concat(t[4])) + '</div>';
  }
  function vCat() {
    if (!st.sec) {
      var c = {};
      D.entries.forEach(function (e) { c[e.c] = (c[e.c] || 0) + 1; });
      var nt = D.topics.reduce(function (s, x) { return s + x.t.length; }, 0);
      return '<div class="wd-cats">' + Object.keys(CAT).filter(function (k) { return c[k]; }).map(function (k) {
        var s = k === 'class' ? D.topics.length + ' ' + T('विषय') + ', ' + nt + ' ' + T('टॉपिक') : k === 'app' ? D.apps.length + ' ' + T('ऐप') + ', ' + c[k] + ' ' + T('काम') : c[k] + ' ' + T('काम');
        return '<button type="button" data-sec="' + k + '"><b>' + esc(T(CAT[k])) + '</b><span>' + s + '</span></button>';
      }).join('') + '</div>';
    }
    var h = '<div class="wd-back"><button type="button" data-sec="">‹ ' + T('सब श्रेणियाँ') + '</button><h2>' + esc(T(CAT[st.sec])) + '</h2></div>';
    if (st.sec === 'class') {
      h += '<h3 class="wd-mh">' + T('विषय और टॉपिक') + '</h3><p class="wd-note">' + T('हर टॉपिक की ताज़ा PPT, छात्र-PDF, होमवर्क और कुंजी।') + '</p>' + D.topics.map(function (s) {
        return fold2('t:' + s.s, '<span class="wd-dt"><strong>' + esc(s.s) + '</strong></span><span class="wd-n">' + s.t.length + '</span>', s.t.map(topicRow).join(''));
      }).join('') + '<h3 class="wd-mh">' + T('क्लास सामग्री के सब काम') + '</h3>';
    }
    if (st.sec === 'app') h += '<button type="button" class="wd-go" data-tab="apps">' + T('हर ऐप के सब संस्करण देखें') + '</button>';
    var es = D.entries.filter(function (e) { return e.c === st.sec; }), kinds = [];
    es.forEach(function (e) { if (kinds.indexOf(e.t) < 0) kinds.push(e.t); });
    if (kinds.length > 1) h += '<div class="wd-chips" role="group" aria-label="' + T('प्रकार') + '">' + [''].concat(kinds).map(function (k) {
      return '<button type="button" data-kind="' + esc(k) + '" aria-pressed="' + (st.kind === k) + '">' + esc(k || T('सब प्रकार')) + '</button>';
    }).join('') + '</div>';
    return h + '<section class="wd-card wd-list">' + es.filter(function (e) { return !st.kind || e.t === st.kind; }).map(function (e) { return row(e, 1); }).join('') + '</section>';
  }

  /* ---------- 4. ऐप ---------- */
  function appCard(x, open) {
    var v = x.v[0], last = x.v.filter(function (q) { return q[3]; })[0];
    var head = '<span class="wd-dt"><strong>' + esc(x.n) + '</strong><small>' + esc(x.g) + '</small><span class="wd-meta"><b class="wd-ver">' + esc(v[0]) + '</b>' + dateHi(v[1]) + ' · ' + esc(x.st) + '</span></span><span class="wd-n">' + x.v.length + '</span>';
    var l = [];
    if (last) l.push([T('ताज़ा APK') + ', ' + last[0], last[3]]);
    if (x.f) l.push([T('सब फ़ाइलें, नोट सहित'), x.f]);
    return fold2('a:' + x.k, head, '<div class="wd-links wd-main">' + l.concat(x.l).map(function (q, i) { return a(q[0], q[1], i === 0 && last ? 'wd-gold' : ''); }).join('') + '</div><ol class="wd-vs">' + x.v.map(function (q) {
      return '<li><div class="wd-vh"><b>' + esc(q[0]) + '</b><span>' + dateHi(q[1]) + '</span>' + (q[4] ? '<em>' + esc(q[4]) + '</em>' : '') + (q[3] ? a('APK', q[3]) : '') + '</div><p>' + esc(q[2]) + '</p></li>';
    }).join('') + '</ol>', open);
  }
  function vApps() {
    return '<p class="wd-note">' + T('नाम छूने पर उसके सब संस्करण खुलते हैं। बिना APK बटन वाले संस्करण पुराने हैं, उनकी जगह नया आ चुका है।') + '</p>' + D.apps.map(function (x) { return appCard(x); }).join('');
  }

  /* ---------- खोज ---------- */
  function makeIdx() {
    idx = []; sums = [];
    // id और x: AI को जाने वाली पंक्ति (लिंक कभी नहीं जाता, जवाब के साथ लिंक यहीं से id पर लगता है)
    var add = function (s, f, w, name, id, x) { idx.push({ s: fold(s), f: f, w: w, n: fold(name), id: id, x: x }); };
    var day = function (d) { var p = parts(d); return p.d + ' ' + MON[p.m - 1] + ' ' + MOE[p.m - 1] + ' ' + p.y; };
    D.apps.forEach(function (x) {
      add(x.n + ' ऐप ' + x.g + ' ' + x.st, function () { return appCard(x, false); }, 3, x.n + ' ऐप', 'a-' + x.k, x.v[0][1] + ' | ऐप | ऐप | ' + x.n + ' | ' + x.g + '; ताज़ा संस्करण ' + x.v[0][0] + '; कुल ' + x.v.length + ' संस्करण; स्थिति: ' + x.st);
      x.v.forEach(function (q, i) { add(x.n + ' ऐप ' + q[0] + ' ' + q[2] + ' ' + day(q[1]), function () { return row({ t: 'ऐप', n: x.n + ' ' + q[0], g: q[2], d: q[1], c: 'app', l: q[3] ? [['APK', q[3]]] : [] }, 1); }, 1, x.n + ' ' + q[0], 'v-' + x.k + (x.v.length - i), q[1] + ' | ऐप | संस्करण | ' + x.n + ' ' + q[0] + ' | ' + q[2]); });
    });
    D.topics.forEach(function (s, i) {
      s.t.forEach(function (t, k) {
        var has = [t[2] ? 'PPT' + (t[3] ? ' (' + t[3] + ' स्लाइड)' : '') : '', t[1] ? 'छात्र PDF' : ''].concat(t[4].map(function (q) { return q[0]; })).filter(Boolean).join(', ');
        add(s.s + ' ' + t[0] + ' ppt pdf ' + t[4].map(function (q) { return q[0]; }).join(' '), function () { return '<div class="wd-top wd-tf"><p class="wd-when">' + esc(s.s) + '</p>' + topicRow(t) + '</div>'; }, 2, s.s + ' ' + t[0], 't' + i + '-' + k, 'टॉपिक | क्लास सामग्री | ' + s.s + ' | ' + t[0] + ' | मौजूद: ' + has);
      });
    });
    D.entries.forEach(function (e, i) {
      add([e.n, e.g, e.t, CAT[e.c], day(e.d), e.l.map(function (q) { return q[0]; }).join(' ')].join(' '), function () { return row(e, 1); }, 2, e.n + ' ' + e.t, 'e' + (D.entries.length - i), e.d + ' | ' + CAT[e.c] + ' | ' + e.t + ' | ' + e.n + ' | ' + (e.s ? '★ बड़ा काम। ' : '') + e.g);
    });
    Object.keys(D.months).forEach(function (m) {
      var x = D.months[m];
      sums.push(['s' + m, 'सार | ' + monHi2(m) + ' (' + m + ') में इस पूरे महीने कुल कितना बना | वीडियो: कुल ' + x.video + ' बने; क्लास PPT: कुल ' + x.ppt + ' बनीं; PDF: कुल ' + x.pdf + ' बनीं; ऐप: ' + x.app + '; ऐप के संस्करण: कुल ' + x.ver + '; डायरी में बड़े काम: ' + x.work + '; काम के दिन: ' + x.days +
        ' | बड़ी उपलब्धियाँ: ' + x.ach.map(function (q) { return q.n; }).join('; ')]);
      if (x.ach[0]) idx.push({ s: '', n: '', w: 0, id: 'b' + m, x: 'सार | Achievement of the Month: ' + monHi2(m) + ' की सबसे बड़ी उपलब्धि | ' + x.ach[0].n + ' | ' + x.ach[0].g, f: function () { return '<article class="wd-row wd-star"><div class="wd-rb"><h4>' + esc(x.ach[0].n) + '</h4><p>' + esc(x.ach[0].g) + '</p>' + links(x.ach[0].l) + '</div></article>'; } });
    });
    sums.push(['sT', 'सार | क्लास सामग्री के टॉपिक | ' + D.topics.map(function (s) { return s.s + ' ' + s.t.length; }).join(', ') + ' | कुल ' + D.topics.reduce(function (n, s) { return n + s.t.length; }, 0)]);
    sums.push(['sA', 'सार | हमारे ऐप, कुल ' + D.apps.length + ' | ' + D.apps.map(function (x) { return x.n + ' (' + x.v[0][0] + ')'; }).join(', ')]);
  }
  function monHi2(m) { var a = m.split('-'); return MON[a[1] - 1] + ' ' + a[0]; }
  function split(q) {
    return fold(q).split(' ').filter(Boolean).map(function (w) {
      for (var i = 0; i < SAME.length; i++) { var s = SAME[i].map(fold); if (s.indexOf(w) >= 0) return s; }
      return [w];
    });
  }
  function hit(s, w) { return (/^[\d.]+$/.test(w) ? new RegExp('(^|[^\\d.])' + w.replace(/\./g, '\\.') + '($|[^\\d])').test(s) : s.indexOf(w) >= 0); }
  function search(q) {
    var words = split(q);
    var all = function (s) { return words.every(function (alt) { return alt.some(function (w) { return hit(s, w); }); }); };
    // पहले वे जिनके नाम में ही शब्द हैं, फिर वे जिनके सार या लिंक में हैं
    return idx.filter(function (x) { return all(x.s); }).map(function (x) { return { f: x.f, w: x.w + (all(x.n) ? 10 : 0) }; })
      .sort(function (p, r) { return r.w - p.w; });
  }

  /* ---------- AI से पूछना ---------- */
  var STOP = 'का की के को ने से में मे पर है हैं था थी थे हो हुआ हुई हुए और या यह वह ये वो क्या कब कौन कौनसा कौनसे कौनसी सा से सी कहाँ कैसे कितने कितनी कितना बताओ बताइए दिखाओ दिखाइए सब सभी हमने हमारे हमारी मैंने आपने किया की गया गई गए बना बनी बने बनाया बनाई बनाए तक भी ही तो जो कर कुछ the a of is was when what which how many did we our in on'
    .split(' ').map(fold);
  // सबसे मेल खाती पंक्तियाँ पहले, फिर सबसे ताज़ा काम; कुल 150 तक
  function pick(q) {
    var words = split(q.replace(/[?।!]/g, ' ')).filter(function (a) { return STOP.indexOf(a[0]) < 0; });
    var w = words.map(function (alt) {
      var m = idx.map(function (x) { return alt.some(function (z) { return hit(x.s, z); }) ? 1 : 0; });
      var n = m.reduce(function (s, z) { return s + z; }, 0);
      return { m: m, v: n ? Math.log(1 + idx.length / n) : 0, alt: alt };
    });
    var best = idx.filter(function (x) { return x.id.charAt(0) === 'b'; });
    var sc = idx.map(function (x, i) {
      return { x: x, s: w.reduce(function (s, z) { return s + (z.m[i] ? z.v * (z.alt.some(function (y) { return hit(x.n, y); }) ? 1.5 : 1) : 0); }, 0) };
    });
    var top = sc.filter(function (z) { return z.s > 0; }).sort(function (p, r) { return r.s - p.s; }).slice(0, 90).map(function (z) { return z.x; });
    idx.forEach(function (x) { if (top.length < 150 && /^[eab]/.test(x.id) && top.indexOf(x) < 0) top.push(x); });
    return sums.concat(best.concat(top.filter(function (x) { return x.id.charAt(0) !== 'b'; })).map(function (x) { return [x.id, x.x.slice(0, 400)]; }));
  }
  function rs(n) { return n > 0 && n < 0.01 ? (opt.en ? 'less than 1 paisa' : '1 पैसे से कम') : n < 1 && n > 0 ? Math.round(n * 100) + ' ' + T('पैसे') : '₹' + (Math.round(n * 100) / 100).toLocaleString('en-IN'); }
  function askBox() {
    if (!opt.ask) return '';
    var q = st.q, r = ans[q];
    if (busy === q) return '<section class="wd-ai" role="status"><h3>' + T('AI का जवाब') + '</h3><p class="wd-wait">' + T('AI रिकॉर्ड पढ़ रहा है…') + '</p></section>';
    if (!r) return q.length < 3 ? '' : '<button type="button" class="wd-go wd-ask" data-ask="1"' + (busy ? ' disabled' : '') + '>' + T('AI से पूछें') + '</button>';
    if (r.err) return '<section class="wd-ai" role="alert"><p>' + esc(T(r.err)) + '</p><button type="button" class="wd-go" data-ask="1">' + T('दोबारा कोशिश करें') + '</button></section>';
    var rows = (r.ids || []).map(function (id) { return idx.filter(function (x) { return x.id === id; })[0]; }).filter(Boolean);
    return '<section class="wd-ai"><h3>' + T('AI का जवाब') + '</h3>' + (r.found ? '<p class="wd-say">' + esc(r.say) + '</p>' : '<p class="wd-say"><b>' + T('रिकॉर्ड में नहीं मिला') + '</b></p><p>' + T('यह बात डायरी में लिखी नहीं है। कुछ और शब्दों में पूछकर देखिए।') + '</p>') +
      (rows.length ? '<h4 class="wd-src">' + T('जवाब इन कामों से बना') + '</h4><div class="wd-list">' + rows.map(function (x) { return x.f(); }).join('') + '</div>' : '') +
      (r.rs != null ? '<p class="wd-rs">' + T('इस सवाल पर') + ' ' + rs(r.rs) + (cost ? ' · ' + T('आज') + ' ' + rs(cost.today.rs) + ' · ' + T('इस महीने') + ' ' + rs(cost.month.rs) : '') + ' (' + T('अनुमान') + ')</p>' : '') + '</section>';
  }
  function ask() {
    var q = st.q, here = box;
    if (busy || !opt.ask || !q) return;
    busy = q; delete ans[q]; draw();
    var end = function (r) { if (box !== here) return; busy = ''; ans[q] = r; if (st.q || st.tab === 'sum') draw(); };
    Promise.resolve().then(function () { return opt.ask({ q: q, rows: pick(q), en: !!opt.en }); }).then(function (r) {
      if (!r || typeof r.found !== 'boolean') throw new Error('ai');
      if (r.cost) { cost = r.cost; costBad = false; }
      end(r);
    }).catch(function (e) {
      end({ err: e && e.message === 'owner' ? 'यह सुविधा केवल निदेशक के Google खाते से चलती है।' : 'AI इस समय जवाब नहीं दे पाया। थोड़ी देर बाद दोबारा पूछिए।' });
    });
  }
  function voice() {
    var here = box, b = $('.wd-mic');
    b.disabled = true;
    Promise.resolve().then(opt.voice).then(function (t) {
      if (box !== here) return;
      b.disabled = false; t = String(t || '').trim();
      if (!t) return;
      $('#wd-q').value = t; st.q = t; st.max = 40;
      if (ans[t] && !ans[t].err || busy) draw(); else ask();
    }).catch(function () {
      if (box !== here) return;
      b.disabled = false; $('.wd-view').innerHTML = empty(T('आवाज़ समझ नहीं आई। दोबारा बोलिए या लिख दीजिए।'));
    });
  }
  function getCost() {
    var here = box;
    if (!opt.cost) return;
    Promise.resolve().then(opt.cost).then(function (c) { if (!c || !c.today || !c.month) throw new Error('cost'); cost = c; costBad = false; }).catch(function () { costBad = true; })
      .then(function () { if (box === here && D && !st.q && st.tab === 'sum') draw(); });
  }
  function costBox() {
    if (!opt.cost && !cost || !cost && !costBad) return '';
    var h = '<section class="wd-card wd-cost"><h3 class="wd-h">' + T('AI का ख़र्च') + ' <small>(' + T('अनुमान') + ')</small></h3>';
    if (!cost) return h + '<p class="wd-note">' + T('ख़र्च अभी नहीं दिख पाया।') + '</p></section>';
    h += '<div class="wd-tiles">' + [['आज', cost.today], ['इस महीने', cost.month]].map(function (q) {
      return '<div class="wd-tile"><b>' + rs(q[1].rs) + '</b><span>' + T(q[0]) + ', ' + num(q[1].n) + ' ' + T('सवाल') + '</span></div>';
    }).join('') + '</div>';
    if (cost.all_month && cost.cap_rs) h += '<p class="wd-cap">' + T('पूरे AI सर्वर का इस महीने का ख़र्च, बच्चों के AI टीचर सहित') + ': <b>' + rs(cost.all_month.rs) + '</b> (' + T('सीमा') + ' ₹' + num(cost.cap_rs) + ')</p><div class="wd-meter" aria-hidden="true"><span style="width:' + Math.min(100, cost.all_month.rs / cost.cap_rs * 100) + '%"></span></div>';
    return h + '<p class="wd-note">' + T('Google के गिने टोकन और दाम से निकाला, ₹96 प्रति डॉलर पर। असली बिल थोड़ा अलग हो सकता है।') + '</p></section>';
  }
  // AI टीचर वाले रिले से जोड़: url() और token() ऐप देता है; token कहीं सहेजा नहीं जाता
  function relay(o) {
    var go = function (path, body) {
      return Promise.all([Promise.resolve().then(o.url), Promise.resolve().then(o.token)]).then(function (v) {
        var c = new AbortController(), t = setTimeout(function () { c.abort(); }, 60000);
        return fetch(v[0] + path, { method: body ? 'POST' : 'GET', signal: c.signal, headers: Object.assign({ Authorization: 'Bearer ' + v[1] }, body ? { 'Content-Type': 'application/json' } : {}), body: body && JSON.stringify(body) })
          .then(function (r) { return r.json().then(function (j) { if (r.ok) return j; throw new Error(r.status === 403 ? 'owner' : 'ai'); }); })
          .finally(function () { clearTimeout(t); });
      });
    };
    return { ask: function (b) { return go('/diary', b); }, cost: function () { return go('/diary/cost'); } };
  }
  function vFind() {
    var r = search(st.q), ai = askBox();
    if (!r.length && ai) return ai + (ans[st.q] || busy === st.q ? '' : '<p class="wd-note">' + T('ये सब शब्द एक साथ किसी एक काम में नहीं मिले। पूरा सवाल हो तो AI से पूछिए।') + '</p>');
    if (!r.length) return empty('"' + st.q + '" ' + T('रिकॉर्ड में नहीं मिला। छोटा शब्द लिखकर देखिए, जैसे जीव 2.5, जनरेटर या हॉस्टल।'));
    return ai + '<p class="wd-note" role="status">' + r.length + ' ' + T('जगह मिला') + (r.length > st.max ? ' (' + st.max + ')' : '') + '</p><section class="wd-card wd-list">' +
      r.slice(0, st.max).map(function (x) { return x.f(); }).join('') + '</section>' + (r.length > st.max ? '<button type="button" class="wd-go" data-more="1">' + T('और दिखाएँ') + '</button>' : '');
  }

  /* ---------- चलाना ---------- */
  var TABS = [['sum', 'सार'], ['log', 'रोज़नामचा'], ['cat', 'श्रेणी'], ['apps', 'ऐप']];
  function draw(top) {
    var f = !!st.q;
    $('.wd-view').innerHTML = f ? vFind() : { sum: vSum, log: vLog, cat: vCat, apps: vApps }[st.tab]();
    box.querySelectorAll('.wd-tabs button').forEach(function (b) { b.setAttribute('aria-pressed', String(!f && b.dataset.tab === st.tab)); });
    $('.wd-x').hidden = !f;
    if (top) { var y = $('.wd-view'); if (y.getBoundingClientRect().top < 0) box.firstChild.scrollIntoView({ block: 'start' }); }
  }
  function click(ev) {
    var l = ev.target.closest('a.wd-a');
    if (l) { if (opt.open) { ev.preventDefault(); opt.open(l.href); } return; }
    var b = ev.target.closest('button');
    if (!b || b.disabled) return;
    var s = b.dataset;
    if (!D && !('again' in s)) return;      // डेटा आने से पहले बटन कुछ नहीं करते
    if ('tab' in s) { clear(); st.tab = s.tab; st.sec = ''; st.kind = ''; st.day = ''; }
    else if ('mon' in s) st.mon = s.mon;
    else if ('day' in s) { st.tab = 'log'; st.cat = ''; st.day = s.day; draw(); var e = $('[data-k="' + s.day + '"]'); if (e) e.scrollIntoView({ block: 'start' }); return; }
    else if ('cat' in s) { st.cat = s.cat; st.day = ''; var x = b.parentNode.scrollLeft; draw(); $('.wd-chips').scrollLeft = x; return; }
    else if ('sec' in s) { st.sec = s.sec; st.kind = ''; }
    else if ('kind' in s) { st.kind = s.kind; draw(); return; }
    else if ('more' in s) { st.max += 60; draw(); return; }
    else if ('clear' in s) { clear(); draw(); $('#wd-q').focus(); return; }
    else if ('again' in s) { start(); return; }
    else if ('ask' in s) { ask(); return; }
    else if ('voice' in s) { voice(); return; }
    else return;
    draw(true);
  }
  function clear() { st.q = ''; st.max = 40; var q = $('#wd-q'); if (q) q.value = ''; }
  function input(ev) {
    if (ev.target.id !== 'wd-q') return;
    clearTimeout(timer);
    timer = setTimeout(function () { if (!box || !D) return; st.q = ev.target.value.trim(); st.max = 40; draw(); }, 120);
  }
  function start() {
    var here = box;
    $('.wd-view').innerHTML = empty(T('डायरी खुल रही है…'));
    return Promise.resolve().then(opt.load).then(function (d) {
      if (box !== here) return;
      if (!d || d.v !== 1 || !d.entries) throw new Error('data');
      st = { tab: 'sum', cat: '', sec: '', kind: '', day: '', q: $('#wd-q').value.trim(), max: 40 };
      take(d);
      draw();
      getCost();
    }).catch(function () {
      if (box === here) $('.wd-view').innerHTML = empty(T('डायरी अभी नहीं खुली। इंटरनेट देखकर दोबारा कोशिश कीजिए।')) + '<button type="button" class="wd-go" data-again="1">' + T('दोबारा कोशिश करें') + '</button>';
    });
  }
  function take(d) {
    D = d; ans = {}; makeIdx();
    if (!D.months[st.mon]) st.mon = Object.keys(D.months).sort().pop();
    $('.wd-at').textContent = T('ताज़ा') + ': ' + dateHi(D.at.slice(0, 10)) + ', ' + D.at.slice(11, 16) + (opt.en ? '' : ' बजे');
  }
  // नई प्रति आने पर: खुला हिस्सा और खोज वैसे ही रहते हैं
  function update(d) { if (box && D && d && d.v === 1 && d.entries && d.at !== D.at) { take(d); draw(); } }
  function mount(el, o) {
    unmount();
    box = el; opt = o || {}; st = { q: '', max: 40 };
    el.innerHTML = '<div class="wd">' + (opt.head === false ? '' : '<header class="wd-hd"><h1><span lang="en">' + esc(NAME) + '</span><small>' + esc(SUB) + '</small></h1><span class="wd-brand" lang="en">ALFA ACADEMY</span></header>') +
      '<div class="wd-bar"><div class="wd-s' + (opt.ask && opt.voice ? ' wd-hasmic' : '') + '"><label class="wd-sr" for="wd-q">' + T('पूरे रिकॉर्ड में खोजें') + '</label><input id="wd-q" type="search" placeholder="' + T(opt.ask ? 'खोजें या पूछें: जीव 2.5 कब बना?' : 'खोजें: जीव 2.5, जनरेटर, रील…') + '" autocomplete="off" enterkeyhint="search"><button type="button" class="wd-x" data-clear="1" aria-label="' + T('खोज मिटाएँ') + '" hidden>×</button>' + (opt.ask && opt.voice ? '<button type="button" class="wd-mic" data-voice="1" aria-label="' + T('बोलकर पूछें') + '"><svg viewBox="0 0 24 24" width="22" height="22" aria-hidden="true"><path fill="currentColor" d="M12 15a3.5 3.5 0 0 0 3.5-3.5v-6a3.5 3.5 0 0 0-7 0v6A3.5 3.5 0 0 0 12 15zm6.5-3.5a6.5 6.5 0 0 1-13 0h-2a8.5 8.5 0 0 0 7.5 8.4V23h2v-3.100a8.500 8.500 0 0 0 7.500-8.400z"/></svg></button>' : '') + '</div>' +
      '<nav class="wd-tabs" aria-label="' + T('डायरी के हिस्से') + '">' + TABS.map(function (t) { return '<button type="button" data-tab="' + t[0] + '" aria-pressed="false">' + T(t[1]) + '</button>'; }).join('') + '</nav></div>' +
      '<main class="wd-view"></main><footer class="wd-ft"><b lang="en">ALFA ACADEMY</b><span class="wd-at"></span></footer></div>';
    el.addEventListener('click', click);
    el.addEventListener('input', input);
    return start();
  }
  function unmount() {
    clearTimeout(timer);
    if (box) { box.removeEventListener('click', click); box.removeEventListener('input', input); box.innerHTML = ''; }
    box = D = idx = cost = null; ans = {}; busy = ''; costBad = false;
  }
  return { mount: mount, update: update, unmount: unmount, relay: relay, NAME: NAME, SUB: SUB };
})();
