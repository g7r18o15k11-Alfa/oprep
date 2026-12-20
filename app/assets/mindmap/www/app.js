/* ALFA ACADEMY · माइंड मैप v3 — ऐप-तर्क (बिना किसी बाहरी लाइब्रेरी के) */
(function () {
  "use strict";
  const $ = (s, r) => (r || document).querySelector(s);
  const $$ = (s, r) => [...(r || document).querySelectorAll(s)];
  const el = (tag, cls, html) => { const e = document.createElement(tag); if (cls) e.className = cls; if (html != null) e.innerHTML = html; return e; };
  const esc = s => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
  const md = s => esc(s).replace(/\*\*(.+?)\*\*/g, "<b>$1</b>");
  const plain = s => String(s).replace(/\*\*/g, "");
  const store = {
    get(k, d) { try { const v = localStorage.getItem("alfa_" + k); return v == null ? d : JSON.parse(v); } catch (e) { return d; } },
    set(k, v) { try { localStorage.setItem("alfa_" + k, JSON.stringify(v)); } catch (e) {} }
  };

  /* ───────── परीक्षा और नोट-प्रकार ───────── */
  // sp = इस परीक्षा के "स्पेशल नोट्स" ऐप में हैं (अभी केवल सिपाही); बाकी परीक्षाओं में अभी NCERT नोट्स
  const EXAM_LIST = [
    { id: "sipahi", hi: "बिहार पुलिस सिपाही", en: "Bihar Police Constable", ic: "🚔", sp: true, short: "सिपाही", short_en: "Constable" },
    { id: "daroga", hi: "बिहार पुलिस दरोगा (SI)", en: "Bihar Police SI (Daroga)", ic: "👮" },
    { id: "gd", hi: "SSC GD कांस्टेबल", en: "SSC GD Constable", ic: "🪖" },
    { id: "ntpc", hi: "RRB NTPC", en: "RRB NTPC", ic: "🚆" },
    { id: "chsl", hi: "SSC CHSL", en: "SSC CHSL", ic: "🗂️" },
    { id: "mts", hi: "SSC MTS", en: "SSC MTS", ic: "📋" },
    { id: "cgl", hi: "SSC CGL", en: "SSC CGL", ic: "📊" },
    { id: "bssc", hi: "BSSC (बिहार SSC)", en: "BSSC (Bihar SSC)", ic: "🏛️" },
    { id: "psc", hi: "UPSC · BPSC", en: "UPSC · BPSC", ic: "🎓" },
    { id: "gen", hi: "सामान्य तैयारी / अन्य", en: "General / other", ic: "📚" }
  ];
  const EXAM = store.get("exam", null) || "sipahi";   // v4.2: कोई बीच का पेज नहीं; पहली बार सिपाही, होम पर बदल सकते हैं
  const EXO = EXAM_LIST.find(x => x.id === EXAM) || null;
  const HAS_SP = !!(EXO && EXO.sp && window.ALFA_SIP);
  const TRACK = HAS_SP && store.get("track", "sip") === "sip" ? "sip" : "ncert";
  const D = TRACK === "sip" ? window.ALFA_SIP : window.ALFA_DATA;
  const SK = k => TRACK === "sip" ? k + "_sip" : k;   // निशान और स्कोर हर नोट-प्रकार के अलग रहते हैं
  const SL = s => s.lbl || s.n;                          // उप-टॉपिक का दिखने वाला क्रमांक (🎯 / ⚡ / 1.2.3)
  const spName = () => EXO ? (lang === "en" ? EXO.short_en || EXO.en : EXO.short || EXO.hi) : "";

  /* ───────── स्थिर बातें (लिंक यहीं बदलें) ───────── */
  const APP_NAME = "NCERT बेस्ड माइंड मैप नोट्स", APP_VER = "v4.5";
  const LINKS = {
    phone: "9955150786",
    wa: "919955150786",
    tg: "https://t.me/alfaacademykne",
    email: "help@alfaacademy.in",
    web: "https://www.alfaacademy.in",
    form: "https://form.jotform.com/263491494974069",
    fb: "", insta: "", yt: "", oprep: ""          // लिंक मिलते ही भरें; ख़ाली हो तो बटन नहीं दिखता
  };
  const FORM_FIELDS = null;  // Jotform prefill-नाम पक्के होने पर { app, subject, topic, fact }
  const FREE_N = 2;          // हर विषय के पहले 2 टॉपिक मुफ़्त
  // प्रीमियम: सीधा UPI (Razorpay नहीं) → छात्र स्क्रीनशॉट + ऐप-ID WhatsApp पर → निदेशक "ALFA अनलॉकर" से कोड भेजते हैं
  const UPI = { pa: "8899582096@axl", pn: "ALFA Academy" };
  const PLANS = [
    { k: "1M", hi: "1 महीना", en: "1 month", rs: 50 },
    { k: "6M", hi: "6 महीने", en: "6 months", rs: 250 },
    { k: "1Y", hi: "1 साल", en: "1 year", rs: 500, tag: "लोकप्रिय" },
    { k: "LT", hi: "लाइफ़टाइम", en: "Lifetime", rs: 1000, tag: "सबसे बचत" }
  ];
  const SUBJECTS = [
    { hi: "जीव विज्ञान", en: "Biology", ic: "🧬", on: true },
    { hi: "भौतिकी", en: "Physics", ic: "⚛️" },
    { hi: "रसायन विज्ञान", en: "Chemistry", ic: "⚗️" },
    { hi: "इतिहास", en: "History", ic: "🏛️" },
    { hi: "भूगोल", en: "Geography", ic: "🌍" },
    { hi: "राजव्यवस्था", en: "Polity", ic: "⚖️" },
    { hi: "अर्थशास्त्र", en: "Economics", ic: "💰" },
    { hi: "पर्यावरण और पारिस्थितिकी", en: "Environment & Ecology", ic: "🌳" },
    { hi: "विज्ञान और प्रौद्योगिकी", en: "Science & Technology", ic: "🛰️" },
    { hi: "बिहार GK", en: "Bihar GK", ic: "🗺️" },
    { hi: "करंट अफेयर्स", en: "Current Affairs", ic: "📰" }
  ];
  const EXAMS = ["UPSC", "BPSC", "SSC CGL", "SSC CHSL", "SSC MTS", "RRB NTPC", "बिहार पुलिस सिपाही", "बिहार दरोगा", "BSSC", "NDA · CDS"];

  /* ───────── भाषा ───────── */
  let lang = store.get("lang", "hi");
  const T = (hi, en) => lang === "en" ? en : hi;
  const tTitle = t => lang === "en" ? (t.note_title_en || t.title) : t.title;
  const sTitle = s => lang === "en" ? (s.h_en || s.h) : s.h;
  // English चुनने पर पूरा English (जहाँ अनुवाद है); हिंदी में पूरा हिंदी
  const EN = () => lang === "en";
  const TX = it => EN() && it.text_en || it.text;
  const COLS = b => EN() && b.cols_en || b.cols;
  const CELLS = r => EN() && r.cells_en || r.cells;
  const ITEMS = b => EN() && b.items_en || b.items;
  const BTITLE = b => EN() && b.title_en || b.title;
  const LK = lf => EN() && lf.k_en || lf.k;
  const INTRO = x => EN() && x.intro_en || x.intro;
  const HAS_EN = !!(D.topics[0] && D.topics[0].intro_en);   // इस नोट-प्रकार का अंग्रेज़ी अनुवाद है?
  const EXEN = [["SSC सेक्शन ऑफिसर (कमर्शियल ऑडिट)", "SSC Section Officer (Commercial Audit)"], ["SSC सेक्शन ऑफिसर (ऑडिट)", "SSC Section Officer (Audit)"], ["SSC SAS (लेखा सेवा प्रशिक्षु)", "SSC SAS"], ["SSC सांख्यिकीय अन्वेषक ग्रेड-IV", "SSC Statistical Investigator Gr-IV"], ["SSC साइंटिफिक असिस्टेंट (IMD)", "SSC Scientific Assistant (IMD)"], ["SSC CPO (दिल्ली पुलिस SI/CAPF SI)", "SSC CPO (Delhi Police SI/CAPF SI)"], ["BSSC स्नातक स्तरीय (द्वितीय)", "BSSC Graduate Level (2nd)"], ["बिहार सिपाही", "Bihar Constable"], ["बिहार दरोगा", "Bihar SI"], ["SSC मैट्रिक", "SSC Matric"], ["SSC स्टेनोग्राफर", "SSC Stenographer"], ["SSC टैक्स असिस्टेंट", "SSC Tax Assistant"], ["SSC FCI असिस्टेंट", "SSC FCI Assistant"]];
  const EXN = e => { if (!EN()) return e; for (const [h, en] of EXEN) if (e.startsWith(h)) return en + e.slice(h.length); return e; };
  const MAINH = (hi, en) => EN() && HAS_EN ? (en || hi) : hi;   // मुख्य शीर्षक: भाषा के अनुसार
  const SUBH = en => EN() && !HAS_EN ? (en || "") : "";          // छोटा अंग्रेज़ी उप-शीर्षक केवल तब, जब English चुना पर अनुवाद नहीं

  const totalSecs = D.topics.reduce((a, t) => a + t.sections.length, 0);
  const totalMcq = D.topics.reduce((a, t) => a + t.mcq.length, 0);
  const totalLeaves = D.topics.reduce((a, t) => a + t.sections.reduce((b, s) => b + s.leaves.length, 0), 0);

  /* ───────── सामान्य ───────── */
  let toastT;
  function copyTxt(v, msg) { try { navigator.clipboard.writeText(v).then(() => toast("📋 " + msg), () => toast(v)); } catch (e) { toast(v); } }
  function toast(msg) { const t = $("#toast"); t.textContent = msg; t.classList.add("on"); clearTimeout(toastT); toastT = setTimeout(() => t.classList.remove("on"), 2300); }
  function openExt(url, label) {
    if (!url) return;
    toast((label || T("लिंक", "Link")) + T(" खुल रहा है…", " is opening…"));
    setTimeout(() => {
      if (window.Android && Android.openUrl) Android.openUrl(url); else window.open(url, "_blank");
    }, 250);
  }
  const waUrl = msg => `https://wa.me/${LINKS.wa}?text=${encodeURIComponent(msg)}`;
  function setTheme(light) {
    document.body.classList.toggle("light", light);
    store.set("light", light);
    $$('[data-act="theme"]').forEach(b => { const i = b.querySelector("i"); if (i) i.textContent = light ? "☀️" : "🌙"; else b.textContent = light ? "☀️" : "🌙"; });
    $$("img[data-light]").forEach(i => {
      if (!i.dataset.dark) i.dataset.dark = i.getAttribute("src");
      i.src = light ? i.dataset.light : i.dataset.dark;
    });
    if (window.Android && Android.setBars) Android.setBars(light ? "#FFFDF6" : "#040A1C", light);
    if (map.ready) drawLinks();
  }

  /* ───────── पढ़ाई का हिसाब (कुछ भी मिटता नहीं) ───────── */
  // SS = हर उप-टॉपिक का निशान {r:1 पढ़ लिया | 2 दोबारा पढ़ना, f:1 पसंदीदा} — नोट के अंत वाले बटनों से
  // LS = हर बिंदु का निशान, केवल फ़्लैशकार्ड से (याद है = 1, फिर दिखाओ = 2)। कोई निशान मिटता नहीं।
  const SS = store.get(SK("ss"), {});
  const LS = store.get(SK("lf"), {});
  const OLS = store.get(SK("ol"), {});   // वन-लाइनर कार्ड: 1 = याद है, 2 = फिर दिखाओ
  const LEAF = {};   // id → {t, ti, s, si, lf}
  const SEC = {};    // s.n → {t, ti, s, si}
  const leafId = (s, lf) => `${s.n}|${lf.b}|${lf.i}`;
  D.topics.forEach((t, ti) => t.sections.forEach((s, si) => { SEC[s.n] = { t, ti, s, si }; s.leaves.forEach(lf => { LEAF[leafId(s, lf)] = { t, ti, s, si, lf }; }); }));
  const lst = id => LS[id] || {};
  const sst = n => SS[n] || {};
  function leafCount(s) { return s.leaves.filter(lf => lst(leafId(s, lf)).r === 1).length; }
  function secDone(s) { return sst(s.n).r === 1 || (s.leaves.length > 0 && leafCount(s) === s.leaves.length); }
  function topicRead(t) { return t.sections.filter(secDone).length; }
  function setLeafState(id, patch) {
    LS[id] = Object.assign({}, lst(id), patch); store.set(SK("lf"), LS);
    refreshLeaf(id); refreshProgress();
  }
  function setSecState(n, patch) {
    SS[n] = Object.assign({}, sst(n), patch); store.set(SK("ss"), SS);
    refreshProgress(); refreshMarks(n);
    if (map.ready && $("#map").classList.contains("on")) { map.nodes.forEach(x => { if (x.type === "sec" && x.s.n === n) x.w = 0; }); layout(); }
  }
  const leafList = k => Object.keys(LS).filter(id => LEAF[id] && !isLocked(LEAF[id].ti) && (k === "fav" ? LS[id].f : LS[id].r === (k === "read" ? 1 : 2)));
  const secList = k => Object.keys(SS).filter(n => SEC[n] && !isLocked(SEC[n].ti) && (k === "fav" ? SS[n].f : SS[n].r === (k === "read" ? 1 : 2)));
  const isOl = id => id.startsWith("ol|");
  const olOf = id => { const p = id.split("|"), ti = +p[1], t = D.topics[ti]; return t && t.ol ? { t, ti, o: t.ol[+p[2]] } : null; };
  const topicDeck = (t, ti) => t.ol && t.ol.length ? t.ol.map((o, i) => `ol|${ti}|${i}`) : t.sections.reduce((a, s) => a.concat(s.leaves.map(lf => leafId(s, lf))), []);
  function deckIds(k) { // फ़्लैशकार्ड-डेक: "rev" = दोबारा वाले उप-टॉपिक + फिर-दिखाओ वाले बिंदु/वन-लाइनर; "fav" = पसंदीदा उप-टॉपिक
    const out = new Set();
    secList(k).forEach(n => SEC[n].s.leaves.forEach(lf => out.add(leafId(SEC[n].s, lf))));
    leafList(k).forEach(id => out.add(id));
    if (k === "rev") Object.keys(OLS).forEach(id => { const x = olOf(id); if (x && x.o && OLS[id] === 2 && !isLocked(x.ti)) out.add(id); });
    return [...out];
  }

  /* ───────── फ़्री / प्रीमियम ───────── */
  const B32 = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  const SECRET = "fca183cd9c6ce8fd02b50b7ab18edaee";
  // ऐप-ID: फ़ोन में ANDROID_ID से पक्का (दोबारा इंस्टॉल/डेटा मिटाने पर भी वही); ब्राउज़र-जाँच में localStorage वाला
  let appId = "";
  try { const dv = window.Android && Android.deviceId ? String(Android.deviceId() || "") : ""; if (dv) appId = idFrom(dv); } catch (e) {}
  if (!appId) appId = store.get("appid", "");
  if (!appId) appId = Array.from({ length: 8 }, () => B32[Math.floor(Math.random() * 32)]).join("");
  store.set("appid", appId);
  function idFrom(dv) { const hx = sha256("alfa-mindmap|" + dv).slice(0, 10); let n = BigInt("0x" + hx), r = ""; for (let i = 0; i < 8; i++) { r = B32[Number(n & 31n)] + r; n >>= 5n; } return r; }
  const appIdFmt = () => appId.slice(0, 4) + "-" + appId.slice(4);
  function sha256(str) {
    const rr = (v, a) => (v >>> a) | (v << (32 - a));
    const by = new TextEncoder().encode(str), K = [], H = [];
    for (let c = 2, p = 0; p < 64; c++) {
      let pr = true; for (let d = 2; d * d <= c; d++) if (c % d === 0) { pr = false; break; }
      if (pr) { if (p < 8) H[p] = (Math.pow(c, 1 / 2) * 4294967296) | 0; K[p++] = (Math.pow(c, 1 / 3) * 4294967296) | 0; }
    }
    const l = by.length, bl = ((l + 9 + 63) >> 6) << 6, m = new Uint8Array(bl); m.set(by); m[l] = 0x80;
    const dv = new DataView(m.buffer), bits = l * 8; dv.setUint32(bl - 4, bits >>> 0); dv.setUint32(bl - 8, Math.floor(bits / 4294967296));
    const w = new Array(64);
    for (let i = 0; i < bl; i += 64) {
      let [a, b, c, d, e, f, g, h] = H;
      for (let j = 0; j < 64; j++) {
        if (j < 16) w[j] = dv.getUint32(i + j * 4);
        else { const x = w[j - 15], y = w[j - 2]; w[j] = (w[j - 16] + (rr(x, 7) ^ rr(x, 18) ^ (x >>> 3)) + w[j - 7] + (rr(y, 17) ^ rr(y, 19) ^ (y >>> 10))) | 0; }
        const t1 = (h + (rr(e, 6) ^ rr(e, 11) ^ rr(e, 25)) + ((e & f) ^ (~e & g)) + K[j] + w[j]) | 0;
        const t2 = ((rr(a, 2) ^ rr(a, 13) ^ rr(a, 22)) + ((a & b) ^ (a & c) ^ (b & c))) | 0;
        h = g; g = f; f = e; e = (d + t1) | 0; d = c; c = b; b = a; a = (t1 + t2) | 0;
      }
      H[0] = (H[0] + a) | 0; H[1] = (H[1] + b) | 0; H[2] = (H[2] + c) | 0; H[3] = (H[3] + d) | 0;
      H[4] = (H[4] + e) | 0; H[5] = (H[5] + f) | 0; H[6] = (H[6] + g) | 0; H[7] = (H[7] + h) | 0;
    }
    return H.map(x => (x >>> 0).toString(16).padStart(8, "0")).join("");
  }
  function codeHash(id, exp) { // पहले 40 bit → 8 अक्षर
    const hx = sha256(`${SECRET}|${id}|${exp}`).slice(0, 10);
    let n = BigInt("0x" + hx), s = "";
    for (let i = 0; i < 8; i++) { s = B32[Number(n & 31n)] + s; n >>= 5n; }
    return s;
  }
  const todayNum = () => { const d = new Date(); return (d.getFullYear() % 100) * 10000 + (d.getMonth() + 1) * 100 + d.getDate(); };
  function checkCode(raw) { // कोड = YYMMDD + 8 अक्षर
    const c = String(raw).toUpperCase().replace(/[^A-Z0-9]/g, "");
    if (!/^\d{6}[A-Z0-9]{8}$/.test(c)) return null;
    const exp = c.slice(0, 6), h = c.slice(6);
    if (+exp < todayNum()) return { expired: true, exp };
    if (h === codeHash(appId, exp) || h === codeHash("ALL", exp)) return { exp };
    return null;
  }
  const expTxt = e => e === "991231" ? T("लाइफ़टाइम", "Lifetime") : `${e.slice(4, 6)}-${e.slice(2, 4)}-20${e.slice(0, 2)}`;
  let premCache = null;
  function premium() { const _q = new URLSearchParams(location.search).get("pro"); if (_q === "1") return true; if (_q === "0") return false; if (premCache === null) { const p = store.get("prem", null); premCache = !!(p && p.exp && +p.exp >= todayNum() && checkCode(p.code)); } return premCache; }
  function isLocked(ti) { return ti >= FREE_N && !premium(); }

  /* ───────── स्वागत पॉपअप (v4.1: छोटा; बटन हमेशा दिखे) ───────── */
  function buildWelcome() {
    $("#welcome").innerHTML = `<div class="wl-card"><div class="wl-body">
      <div class="wl-top"><img src="img/alfa-white.png" alt=""><div><b>${T("स्वागत है!", "Welcome!")}</b><span>${APP_NAME} · ALFA ACADEMY</span></div></div>
      <p class="wl-lead">${T("हर विषय <b>माइंड मैप विधि</b> से पढ़ें: नोट्स, ऑडियो, PDF, MCQ और फ़्लैशकार्ड, सब एक जगह।",
        "Study every subject the <b>mind-map way</b>: notes, audio, PDF, MCQ and flashcards in one place.")}${HAS_SP ? `<span class="wl-ex">🎯 ${T("आपकी परीक्षा", "Your exam")}: <b>${esc(T(EXO.hi, EXO.en))}</b></span>` : ""}</p>
      <div class="wl-steps">
        <div><i>1</i><p><b>📚 ${T("टॉपिक चुनें", "Pick a topic")}</b>${HAS_SP ? T("टॉपिक छुएँ, फिर 🎯 सिपाही स्पेशल या 📘 NCERT नोट्स चुनें।", "Tap a topic, then pick 🎯 Constable special or 📘 NCERT notes.") : T("होम पर टॉपिक छुएँ। ☰ से विषय बदलें।", "Tap a topic on Home. Change subject from ☰.")}</p></div>
        <div><i>2</i><p><b>👆 ${T("शाखा छुएँ", "Tap a branch")}</b>${T("आख़िरी छोटी शाखा पर पूरा पाठ दिखेगा।", "The last small branch shows the full text.")}</p></div>
        <div><i>3</i><p><b>✅ ${T("कार्ड छूकर पूरा नोट पढ़ें", "Tap the card for the full note")}</b>${T("☐ पढ़ा · 🔁 दोबारा · ☆ पसंद · 🎧 ऑडियो", "☐ read · 🔁 revise · ☆ fav · 🎧 audio")}</p></div>
        <div><i>4</i><p><b>📝 ${T("ख़ुद को परखें", "Test yourself")}</b>${T("नोट के अंत में MCQ टेस्ट और 🃏 फ़्लैशकार्ड।", "MCQ test and 🃏 flashcards at the end of each note.")}</p></div>
      </div>
    </div><div class="wl-foot">
      <button class="cta" data-act="closeWelcome">${T("समझ गया, शुरू करें", "Got it, let's start")} <span>➜</span></button>
      <div class="wl-row"><label class="wl-no" data-keep="1"><input type="checkbox" id="wlNo"${store.get("noWelcome", false) ? " checked" : ""}> ${T("अगली बार न दिखाएँ", "Don't show again")}</label><small class="wl-tap">${T("❓ से फिर देखें", "See again with ❓")}</small></div>
    </div>`;
  }
  function openWelcome() { buildWelcome(); $("#welcome").classList.add("on"); }
  function closeWelcome() { const c = $("#wlNo"); if (c) store.set("noWelcome", c.checked); $("#welcome").classList.remove("on"); }
  /* ───────── पहली बार का छोटा गाइड (2 कदम) ───────── */
  let coachStep = 0;
  function startCoach() {
    if (coachStep || store.get("coached", false) || !$("#home").classList.contains("on")) return;
    coachStep = 1; openDrawer(); setTimeout(() => showCoach(1), 380);
  }
  function showCoach(k) {
    const c = $("#coach"), tgt = k === 1 ? $("#drawer .dr-i.on") : $('#home .topbar [data-act="menu"]');
    if (!tgt) return endCoach();
    const r = tgt.getBoundingClientRect(), pad = k === 1 ? 4 : 6;
    const ring = `left:${r.left - pad}px;top:${r.top - pad}px;width:${r.width + pad * 2}px;height:${r.height + pad * 2}px`;
    const top = r.bottom + pad + 14, ax = Math.min(Math.max(r.left + r.width / 2, 30), innerWidth - 30);
    const txt = k === 1
      ? `<b>📚 ${T("यहाँ से विषय चुनें", "Choose your subject here")}</b>${T("अभी जीव विज्ञान चालू है। इतिहास, भूगोल, राजव्यवस्था… जल्द आएँगे।", "Biology is live now. History, Geography, Polity… coming soon.")}`
      : `<b>☰ ${T("यह पैनल कभी भी यहीं से खोलें", "Open this panel any time from here")}</b>${T("विषय, पसंदीदा, फ़्लैशकार्ड, भाषा और About, सब यहीं।", "Subjects, favourites, flashcards, language and About.")}`;
    c.innerHTML = `<div class="co-ring${k === 2 ? " round" : ""}" style="${ring}"></div>
      <div class="co-bub" style="top:${top}px"><i class="co-ar" style="left:${ax - 16 - 9}px"></i>${txt}
      <div class="co-ft"><span>${k}/2</span><button data-act="coachNext">${k === 1 ? T("आगे", "Next") + " ➜" : T("समझ गया", "Got it") + " ✓"}</button></div></div>`;
    c.classList.add("on");
  }
  function coachNext() {
    if (coachStep === 1) { coachStep = 2; $("#coach").classList.remove("on"); closeDrawer(); setTimeout(() => showCoach(2), 360); }
    else endCoach();
  }
  function endCoach() { coachStep = 0; store.set("coached", true); $("#coach").classList.remove("on"); }

  /* ───────── होम ───────── */
  function buildHome() {
    const h = $("#homeScroll"), prem = premium(), lastT = (v => v == null || v >= D.topics.length ? null : v)(store.get(SK("lastT"), null));
    const cnt = k => secList(k).length + leafList(k).length, doneN = cnt("read"), revN = cnt("rev"), favN = cnt("fav");
    const allPct = Math.round(D.topics.reduce((a, t) => a + topicRead(t), 0) / totalSecs * 100);
    const exBar = `<button class="exbar" data-act="exam"><i>${EXO ? EXO.ic : "🎯"}</i><div><small>${T("मेरी परीक्षा", "My exam")}</small><b>${EXO ? esc(T(EXO.hi, EXO.en)) : T("परीक्षा चुनें", "Choose exam")}</b></div><u>${T("बदलें", "Change")}</u></button>`;
    const trkSeg = HAS_SP ? `<div class="trkseg"><button class="${TRACK === "sip" ? "on" : ""}" data-act="setTrack" data-v="sip">🎯 ${T("सिपाही स्पेशल नोट्स", "Constable special")}</button><button class="${TRACK === "ncert" ? "on" : ""}" data-act="setTrack" data-v="ncert">📘 ${T("NCERT नोट्स", "NCERT notes")}</button></div>` : "";
    let s = "";
    s += `
${lang === "en" && !HAS_EN ? `<div class="en-note">🌐 Constable special notes are in Hindi for now. Choose 📘 NCERT notes for English.</div>` : lang === "en" ? `<div class="en-note">🌐 Notes are in English. MCQs are in Hindi for now.</div>` : ""}
    <div class="pick">
      <div class="pk-h">🧭 ${T("पढ़ाई शुरू करें", "Start studying")}<small>${T("3 आसान क़दम", "3 easy steps")}</small></div>
      <div class="pk-s"><span class="pk-n">1</span><b>${T("अपनी परीक्षा चुनें", "Choose your exam")}</b></div>
      ${exBar}
      <div class="pk-s"><span class="pk-n">2</span><b>${T("किस तरह के नोट्स चाहिए?", "Which notes do you want?")}</b></div>
      ${HAS_SP ? trkSeg : `<div class="trkseg one"><button class="on" data-act="setTrack" data-v="ncert">📘 ${T("NCERT आधारित नोट्स", "NCERT notes")}</button></div>${EXO ? `<div class="ex-soon">⏳ ${T("इस परीक्षा के स्पेशल नोट्स जल्द आएँगे", "Special notes for this exam coming soon")}</div>` : ""}`}
      <div class="pk-s"><span class="pk-n">3</span><b>${T("टॉपिक चुनें", "Choose a topic")}</b></div>
      <label class="pk-sel"><select id="tSel" aria-label="${T("टॉपिक चुनें", "Choose a topic")}">
        <option value="" disabled${lastT == null ? " selected" : ""}>📚 ${T("यहाँ छूकर टॉपिक चुनें", "Tap to choose a topic")}</option>
        <optgroup label="${esc(D.subject)} · ${T("अध्याय", "Chapter")} ${esc(D.num)}: ${esc(lang === "en" ? D.title_en : D.title)}">
        ${D.topics.map((t, i) => `<option value="${i}"${lastT === i ? " selected" : ""}>${t.num} · ${esc(tTitle(t))}${isLocked(i) ? " 🔒" : ""}</option>`).join("")}
        </optgroup></select><i>▾</i></label>
      <button class="cta" data-act="pickOpen">🗺️ ${T("माइंड मैप खोलें", "Open mind map")} <span>➜</span></button>
    </div>
    <div class="about-mm">
      <h3>🗺️ ${T("इस माइंड मैप में", "In this mind map")}</h3>
      <ul>
        <li>👆 ${T("शाखा छुएँ, आख़िरी शाखा पर पूरा पाठ", "Tap branches; the last one shows full text")}</li>
        <li>📖 ${TRACK === "sip" ? T("पूरे नोट्स: तालिका, चित्र, ट्रिक, भ्रम से बचें", "Full notes: tables, figures, tricks") : T("पूरे नोट्स: NCERT 6–12 के तथ्य, तालिका, चित्र", "Full notes: NCERT 6–12 facts, tables, figures")}</li>
        <li>🎧 ${TRACK === "sip" ? T("वन-लाइनर ऑडियो और सिपाही PDF", "One-liner audio and Constable PDF") : T("ऑडियो और PDF", "Audio and PDF")}</li>
        <li>📝 ${T(`${totalMcq} MCQ टेस्ट${TRACK === "sip" ? " (वर्ष सहित)" : ""}`, `${totalMcq} MCQ tests${TRACK === "sip" ? " (with year)" : ""}`)}</li>
        <li>🃏 ${TRACK === "sip" ? T(`${D.topics.reduce((a, t) => a + t.ol.length, 0)} वन-लाइनर फ़्लैशकार्ड`, `${D.topics.reduce((a, t) => a + t.ol.length, 0)} one-liner flashcards`) : T("फ़्लैशकार्ड से दोहराना", "Revise with flashcards")}</li>
        <li>✅ ${T("पढ़ा · दोबारा · पसंदीदा निशान, प्रगति", "Read · revise · favourite marks, progress")} <b class="pk-pct">${allPct}%</b></li>
      </ul>
    </div>
`;
    if (!prem) s += `<button class="prem-bn" data-act="unlock"><span>👑</span><div><b>${T("सभी टॉपिक खोलें", "Unlock all topics")}</b>${T(`पहले ${FREE_N} टॉपिक मुफ़्त · बाकी प्रीमियम में`, `First ${FREE_N} topics free · rest in Premium`)}</div><i>➜</i></button>`;
    else s += `<div class="prem-ok">👑 ${T("प्रीमियम चालू", "Premium active")} · ${store.get("prem") ? expTxt(store.get("prem").exp) + " " + T("तक", "till") : "OPrep प्रो"}</div>`;
    s += `<div class="hsec">📈 ${T("मेरी पढ़ाई", "My study")}</div>
    <div class="mine">
      <button data-act="list" data-k="read"><b>${doneN}</b><span>✅ ${T("पढ़ लिया", "Read")}</span></button>
      <button data-act="list" data-k="rev"><b>${revN}</b><span>🔁 ${T("दोबारा पढ़ना", "Revise")}</span></button>
      <button data-act="list" data-k="fav"><b>${favN}</b><span>⭐ ${T("पसंदीदा", "Favourites")}</span></button>
      <button data-act="fcPick"><b>🃏</b><span>${T("फ़्लैशकार्ड", "Flashcards")}</span></button>
    </div>
    <button class="howto" data-act="welcome">❓ ${T("ऐप कैसे इस्तेमाल करें? यहाँ छुएँ", "How to use this app? Tap here")}</button>
    <div class="join">
      <h3>🎯 ${T("ALFA Academy से जुड़ें", "Join ALFA Academy")}</h3>
      <p>${T("<b>PRAHAR सिपाही बैच</b>: फ़िज़िकल + कोचिंग, अनुभवी शिक्षक, नियमित टेस्ट।", "<b>PRAHAR Sipahi batch</b>: physical + coaching, experienced teachers, regular tests.")}</p>
      <div class="fee"><div><b>₹1200</b>${T("फ़िज़िकल + कोचिंग / माह", "physical + coaching / month")}</div><div><b>₹1000</b>${T("केवल कोचिंग / माह", "coaching only / month")}</div></div>
      <p>📍 ${T("इंसान स्कूल कैंपस, किशनगंज", "Insan School Campus, Kishanganj")}</p>
      <div class="cta3">
        <button class="wa" data-act="wa"><i>💬</i>WhatsApp</button>
        <button class="cl" data-act="call"><i>📞</i>${T("कॉल करें", "Call")}</button>
        <button class="tg" data-act="tg"><i>✈️</i>Telegram<small>${T("मुफ़्त चैनल", "Free channel")}</small></button>
      </div>
    </div>
    <div class="links">${linkChips()}</div>
    <p class="n-brand">© ALFA Academy · ${APP_NAME} ${APP_VER}<br>${T("यह सामग्री केवल ALFA के छात्रों के अध्ययन हेतु है।", "For study by ALFA students only.")}</p>`;
    h.innerHTML = s;
    refreshProgress();
  }
  function linkChips() {
    let s = `<button data-act="mail">✉️ ${T("ईमेल", "Email")}</button><button data-act="feedback">🚩 ${T("फ़ीडबैक", "Feedback")}</button><button data-act="web">🌐 ${T("वेबसाइट", "Website")}</button>`;
    if (LINKS.yt) s += `<button data-act="lnk" data-u="${LINKS.yt}">▶️ YouTube</button>`;
    if (LINKS.fb) s += `<button data-act="lnk" data-u="${LINKS.fb}">📘 Facebook</button>`;
    if (LINKS.insta) s += `<button data-act="lnk" data-u="${LINKS.insta}">📸 Instagram</button>`;
    if (LINKS.oprep) s += `<button data-act="lnk" data-u="${LINKS.oprep}">📲 OPrep ऐप</button>`;
    return s + `<button data-act="about">ℹ️ ${T("हमारे बारे में", "About")}</button>`;
  }
  function refreshProgress() {
    $$("[data-prog]").forEach(e => {
      const t = D.topics[+e.dataset.prog], r = topicRead(t), best = store.get(SK("best") + "_" + t.num, null);
      e.textContent = (r ? `✓ ${r}/${t.sections.length}` : "") + (best ? `  🏆${best}` : "");
    });
    if (map.ready) map.nodes.forEach(n => { if (n.type === "topic") updateTopicNode(n); if (n.type === "sec") updateSecNode(n); });
  }

  /* ───────── बायाँ पैनल ───────── */
  function buildDrawer() {
    const prem = premium();
    $("#drawer").innerHTML = `<div class="dr-in">
      <div class="dr-top"><img src="img/alfa-white.png" alt=""><div><b>ALFA ACADEMY</b><span>${APP_NAME} · ${APP_VER}</span></div></div>
      <div class="dr-h">🎯 ${T("मेरी परीक्षा", "My exam")}</div>
      <button class="dr-i on" data-act="exam"><i>${EXO ? EXO.ic : "🎯"}</i><div><b>${EXO ? esc(T(EXO.hi, EXO.en)) : T("परीक्षा चुनें", "Choose exam")}</b><span>${HAS_SP ? (TRACK === "sip" ? T("अभी: 🎯 सिपाही स्पेशल नोट्स", "Now: 🎯 Constable special notes") : T("अभी: 📘 NCERT आधारित नोट्स", "Now: 📘 NCERT notes")) : T("अभी: 📘 NCERT आधारित नोट्स", "Now: 📘 NCERT notes")}</span></div><u>${T("बदलें", "Change")}</u></button>
      ${HAS_SP ? `<button class="dr-i" data-act="setTrack" data-v="${TRACK === "sip" ? "ncert" : "sip"}"><i>${TRACK === "sip" ? "📘" : "🎯"}</i><div><b>${TRACK === "sip" ? T("NCERT आधारित नोट्स खोलें", "Open NCERT notes") : T("सिपाही स्पेशल नोट्स खोलें", "Open Constable special notes")}</b></div></button>` : ""}
      <div class="dr-h">📚 ${T("विषय चुनें", "Subjects")}</div>
      ${SUBJECTS.map((x, i) => `<button class="dr-i${x.on ? " on" : ""}" data-act="subj" data-i="${i}"><i>${x.ic}</i><div><b>${T(x.hi, x.en)}</b><span>${x.on ? T(`अध्याय ${D.num} · ${D.title}`, `Chapter ${D.num} · ${D.title_en}`) : T("जल्द आ रहा है", "Coming soon")}</span></div>${x.on ? "<em>✓</em>" : `<u>${T("जल्द", "Soon")}</u>`}</button>`).join("")}
      <div class="dr-h">📈 ${T("मेरी पढ़ाई", "My study")}</div>
      <button class="dr-i" data-act="list" data-k="fav"><i>⭐</i><div><b>${T("पसंदीदा", "Favourites")}</b></div></button>
      <button class="dr-i" data-act="list" data-k="rev"><i>🔁</i><div><b>${T("दोबारा पढ़ना है", "To revise")}</b></div></button>
      <button class="dr-i" data-act="fcPick"><i>🃏</i><div><b>${T("फ़्लैशकार्ड", "Flashcards")}</b></div></button>
      <div class="dr-h">⚙️ ${T("ऐप", "App")}</div>
      <button class="dr-i" data-act="lang"><i>🌐</i><div><b>${T("भाषा: हिंदी", "Language: English")}</b><span>${T("English के लिए छुएँ", "हिंदी के लिए छुएँ")}</span></div></button>
      <button class="dr-i" data-act="theme"><i>${document.body.classList.contains("light") ? "☀️" : "🌙"}</i><div><b>${T("थीम: दिन / रात", "Theme: day / night")}</b></div></button>
      <button class="dr-i" data-act="unlock"><i>👑</i><div><b>${prem ? T("प्रीमियम चालू", "Premium active") : T("प्रीमियम लें", "Get Premium")}</b>${prem ? `<span>${store.get("prem") ? expTxt(store.get("prem").exp) + " " + T("तक", "till") : "OPrep प्रो"}</span>` : ""}</div></button>
      <button class="dr-i" data-act="welcome"><i>❓</i><div><b>${T("कैसे इस्तेमाल करें", "How to use")}</b></div></button>
      <button class="dr-i" data-act="feedback"><i>🚩</i><div><b>${T("फ़ीडबैक / गलती बताएँ", "Feedback / report")}</b></div></button>
      <button class="dr-i" data-act="about"><i>ℹ️</i><div><b>${T("हमारे बारे में", "About us")}</b></div></button>
      <div class="dr-cta"><button class="wa" data-act="wa">💬</button><button class="cl" data-act="call">📞</button><button class="tg" data-act="tg">✈️</button></div>
    </div>`;
  }
  function openDrawer() { buildDrawer(); $("#drawer").classList.add("on"); $("#drShade").classList.add("on"); }
  function closeDrawer() { $("#drawer").classList.remove("on"); $("#drShade").classList.remove("on"); }

  /* ───────── About ───────── */
  function openAbout() {
    const row = (act, ic, b, sp, u) => `<button class="ab-r" data-act="${act}"${u ? ` data-u="${u}"` : ""}><i>${ic}</i><div><b>${b}</b><span>${sp}</span></div><em>›</em></button>`;
    let links = row("wa", "💬", "WhatsApp", LINKS.phone) + row("call", "📞", T("कॉल करें", "Call"), LINKS.phone) +
      row("tg", "✈️", T("Telegram (मुफ़्त चैनल)", "Telegram (free channel)"), "t.me/alfaacademykne") +
      row("mail", "✉️", T("ईमेल", "Email"), LINKS.email) + row("web", "🌐", T("वेबसाइट", "Website"), "alfaacademy.in") +
      row("feedback", "🚩", T("फ़ीडबैक / गलती बताएँ", "Feedback / report a mistake"), T("आपकी राय से ऐप बेहतर बनता है", "Your feedback improves the app"));
    if (LINKS.yt) links += row("lnk", "▶️", "YouTube", "ALFA Academy", LINKS.yt);
    if (LINKS.fb) links += row("lnk", "📘", "Facebook", "ALFA Academy", LINKS.fb);
    if (LINKS.insta) links += row("lnk", "📸", "Instagram", "ALFA Academy", LINKS.insta);
    $("#aboutBody").innerHTML = `<div class="ab-hero"><img src="img/alfa-white.png" data-light="img/alfa-navy.png" alt=""><b>ALFA ACADEMY</b><span>${T("इंसान स्कूल कैंपस, किशनगंज (बिहार)", "Insan School Campus, Kishanganj (Bihar)")}</span></div>
      <div class="ab-card"><h4>🏫 ${T("हमारे बारे में", "About us")}</h4><p>${T("ALFA Academy किशनगंज का प्रतियोगी-परीक्षा तैयारी संस्थान है। यहाँ <b>PRAHAR सिपाही बैच</b> (फ़िज़िकल + कोचिंग) चलता है, और हम NCERT-आधारित नोट्स, Telegram पर मुफ़्त क्विज़ और करंट अफ़ेयर्स से छात्रों की तैयारी कराते हैं।",
        "ALFA Academy is a competitive-exam institute in Kishanganj. We run the <b>PRAHAR Sipahi batch</b> (physical + coaching) and help students with NCERT-based notes, free Telegram quizzes and current affairs.")}</p></div>
      <div class="ab-card"><h4>📱 ${T("यह ऐप", "This app")}</h4><p><b>${APP_NAME} ${APP_VER}</b> · ${T(`${D.subject} अध्याय ${D.num} (${D.title})`, `${D.subject_en} chapter ${D.num} (${D.title_en})`)}<br>${T("आधार: कक्षा 6–12 की NCERT + पिछली प्रतियोगी परीक्षाओं के प्रश्न।", "Based on NCERT classes 6–12 + previous competitive-exam questions.")}</p></div>
      <div class="ab-h">🤝 ${T("हमसे जुड़ें", "Connect with us")}</div><div class="ab-list">${links}</div>
      <div class="ab-h">📲 ${T("हमारे ऐप", "Our apps")}</div><div class="ab-list">
        <div class="ab-r"><i>🗺️</i><div><b>${APP_NAME}</b><span>${T("आप यही ऐप इस्तेमाल कर रहे हैं", "You are using this app")}</span></div><em>✓</em></div>
        ${LINKS.oprep ? row("lnk", "📲", "OPrep", T("परीक्षा तैयारी ऐप", "Exam prep app"), LINKS.oprep) : `<div class="ab-r dim"><i>📲</i><div><b>OPrep</b><span>${T("परीक्षा तैयारी ऐप · जल्द आ रहा है", "Exam prep app · coming soon")}</span></div><em>⏳</em></div>`}
      </div>
      <p class="n-brand">© 2026 ALFA Academy · ${T("सर्वाधिकार सुरक्षित", "All rights reserved")}<br>📞 ${LINKS.phone} · ${LINKS.email}</p>`;
    setTheme(document.body.classList.contains("light"));
    $("#about").classList.add("on"); $("#aboutBody").scrollTop = 0;
  }

  /* ───────── अनलॉक स्क्रीन ───────── */
  let planSel = 2, unlT = null;
  function openUnlock(t) {
    if (t !== undefined) unlT = t; else t = unlT;
    const prem = premium(), p = store.get("prem", null);
    $("#unlBody").innerHTML = prem ? `<div class="un-big">👑</div><h2>${T("प्रीमियम चालू है", "Premium is active")}</h2>
      <p class="un-p">${T("सभी टॉपिक खुले हैं।", "All topics are unlocked.")} ${p ? expTxt(p.exp) + " " + T("तक मान्य।", "valid till.") : T("OPrep प्रो से खुले हैं।", "Unlocked with OPrep Pro.")}</p>
      <div class="un-id">${T("आपका ऐप-ID", "Your app ID")}: <b>${appIdFmt()}</b></div>
      <button class="cta" data-act="closeUnlock">${T("ठीक है", "OK")}</button>` :
      `<div class="un-hd"><span>🔒</span><div><b>${t ? `${t.icon} ${esc(tTitle(t))}` : T("प्रीमियम", "Premium")}</b><small>${T(`पहले ${FREE_N} टॉपिक मुफ़्त · प्रीमियम में सब टॉपिक, नोट्स, ऑडियो, MCQ`, `First ${FREE_N} topics free · Premium opens all topics, notes, audio, MCQ`)}</small></div></div>
      <div class="un-st"><i>1</i>${T("प्लान चुनें", "Choose a plan")}</div>
      <div class="un-plans">${PLANS.map((pl, i) => `<button class="un-pl${i === planSel ? " on" : ""}" data-act="plan" data-i="${i}">${pl.tag ? `<em>${T(pl.tag, pl.k === "LT" ? "Best value" : "Popular")}</em>` : ""}<b>₹${pl.rs}</b><span>${T(pl.hi, pl.en)}</span></button>`).join("")}</div>
      <div class="un-st"><i>2</i>${T("UPI से भुगतान करें", "Pay by UPI")}</div>
      <button class="cta" data-act="upiPay">💳 ${T(`UPI से ₹${PLANS[planSel].rs} भरें`, `Pay ₹${PLANS[planSel].rs} by UPI`)} <span>➜</span></button>
      <div class="un-upi">${T("UPI ID", "UPI ID")}: <b>${UPI.pa}</b><button data-act="copyUpi">📋 ${T("कॉपी", "Copy")}</button></div>
      <div class="un-st"><i>3</i>${T("स्क्रीनशॉट + ऐप-ID WhatsApp पर भेजें", "Send screenshot + app ID on WhatsApp")}</div>
      <div class="un-id2"><span>${T("आपका ऐप-ID", "Your app ID")}</span><b>${appIdFmt()}</b><button data-act="copyId">📋</button></div>
      <button class="cta wa" data-act="waPrem">💬 ${T("WhatsApp पर भेजें", "Send on WhatsApp")}</button>
      <div class="un-st"><i>4</i>${T("मिला हुआ कोड डालें", "Enter the code you get")}</div>
      <div class="un-code"><div><input id="ucode" type="text" inputmode="text" autocomplete="off" placeholder="${T("जैसे 270131-ABCD-EFGH", "e.g. 270131-ABCD-EFGH")}"><button data-act="ucheck">${T("खोलें", "Unlock")}</button></div>
        <small id="umsg"></small></div>
      <p class="un-note">${T("कोड केवल इसी फ़ोन पर चलेगा। मदद", "The code works only on this phone. Help")}: 📞 ${LINKS.phone}</p>`;
    $("#unl").classList.add("on"); $("#unlBody").scrollTop = 0;
  }
  function tryUnlock() {
    const v = $("#ucode").value, r = checkCode(v), m = $("#umsg");
    if (!r) { m.textContent = T("❌ कोड सही नहीं है। ऐप-ID के साथ WhatsApp करें।", "❌ Invalid code. WhatsApp us with your app ID."); m.className = "bad"; return; }
    if (r.expired) { m.textContent = T("⌛ यह कोड पुराना हो चुका है।", "⌛ This code has expired."); m.className = "bad"; return; }
    store.set("prem", { code: v, exp: r.exp }); premCache = null;
    toast(T("👑 प्रीमियम चालू! सभी टॉपिक खुल गए।", "👑 Premium active! All topics unlocked."));
    $("#unl").classList.remove("on");
    rebuildAll();
  }

  /* ───────── माइंड मैप: नोड-ढाँचा ───────── */
  const map = { ready: false, nodes: [], root: null, cam: { x: 0, y: 0, s: 1 }, W: 0, H: 0 };
  const world = $("#world"), svg = $("#links"), stage = $("#stage");
  const SVGNS = "http://www.w3.org/2000/svg";

  function mkNode(type, parent, html, cls, data) {
    const wrap = el("div", "node hide");
    const box = el("div", cls, html);
    wrap.appendChild(box);
    world.appendChild(wrap);
    const n = Object.assign({ type, parent, wrap, box, children: [], open: false, x: 0, y: 0, cx: 0, cy: 0, op: 0, w: 0, h: 0, vis: false }, data || {});
    wrap._n = n;
    if (parent) {
      parent.children.push(n);
      n.path = document.createElementNS(SVGNS, "path");
      n.path.setAttribute("fill", type === "topic" ? "url(#g" + n.ti + ")" : "none");
      svg.appendChild(n.path);
    }
    map.nodes.push(n);
    return n;
  }

  function resButtons(t, i) {
    const L = t.links || {};
    let rb = `<button class="rb" style="--rc:#E8B64C" data-act="note" data-t="${i}"><i>📖</i>${T("पूरा नोट", "Full note")}</button>`;
    rb += `<button class="rb" style="--rc:#3DDC97" data-act="quiz" data-t="${i}"><i>📝</i>${T("MCQ टेस्ट", "MCQ test")}</button>`;
    rb += `<button class="rb" style="--rc:#FF9EC7" data-act="fc" data-t="${i}"><i>🃏</i>${T("फ़्लैशकार्ड", "Flashcards")}</button>`;
    if (L.audio) rb += `<button class="rb" style="--rc:#4FC3F7" data-act="ext" data-u="${L.audio}" data-l="${T("ऑडियो", "Audio")}"><i>🎧</i>${TRACK === "sip" ? T("वन-लाइनर ऑडियो", "One-liner audio") : T("ऑडियो", "Audio")}</button>`;
    if (L.pdf) rb += `<button class="rb" style="--rc:#B39DFF" data-act="ext" data-u="${L.pdf}" data-l="PDF"><i>📄</i>${TRACK === "sip" ? T("सिपाही PDF", "Constable PDF") : "PDF"}</button>`;
    if (L.mcq_audio) rb += `<button class="rb" style="--rc:#FFB74D" data-act="ext" data-u="${L.mcq_audio}" data-l="${T("MCQ ऑडियो", "MCQ audio")}"><i>🎙️</i>${T("MCQ ऑडियो", "MCQ audio")}</button>`;
    return rb;
  }

  function buildMap() {
    world.querySelectorAll(".node").forEach(e => e.remove());
    svg.innerHTML = "";
    map.nodes = []; map.ready = false;
    const defs = document.createElementNS(SVGNS, "defs");
    D.topics.forEach((t, i) => {
      defs.innerHTML += `<linearGradient id="g${i}" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="${i < 4 ? 260 : -260}" y2="0">
        <stop offset="0" stop-color="#E8B64C"/><stop offset="1" stop-color="${t.color}"/></linearGradient>`;
    });
    svg.appendChild(defs);
    $("#mapTitle").textContent = T(`${D.subject} · अध्याय ${D.num}`, `${D.subject_en} · Chapter ${D.num}`);
    $("#mapSub").textContent = `${lang === "en" ? D.title_en : D.title} · ${TRACK === "sip" ? "🎯 " + T("सिपाही स्पेशल", "Constable special") : "📘 NCERT"}`;
    const tc = $("#trkChip"); if (tc) { tc.style.display = HAS_SP ? "" : "none"; tc.innerHTML = TRACK === "sip" ? `🎯<b>${T("सिपाही", "Const.")}</b>` : `📘<b>NCERT</b>`; }

    const root = mkNode("root", null, `<img src="img/alfa-white.png" alt=""><b>${esc(lang === "en" ? D.title_en : D.title)}</b><span>${T("अध्याय", "Chapter")} ${esc(D.num)}${TRACK === "sip" ? " · 🎯 " + T("सिपाही", "Const.") : ""}</span>`, "root");
    root.open = true; map.root = root;
    D.topics.forEach((t, i) => {
      const side = i < 4 ? 1 : -1, lk = isLocked(i);
      const tn = mkNode("topic", root, "", "topic" + (lk ? " locked" : ""), { t, ti: i, side });
      tn.box.style.setProperty("--c", t.color);
      tn.box.innerHTML = `<div class="ic">${t.icon}<svg viewBox="0 0 50 50"><circle cx="25" cy="25" r="23" fill="none" stroke="rgba(255,255,255,.12)" stroke-width="2.5"/><circle class="pr" cx="25" cy="25" r="23" fill="none" stroke="${t.color}" stroke-width="2.5" stroke-linecap="round" stroke-dasharray="0 999"/></svg></div>
        <div class="tx"><small>${T("टॉपिक", "Topic")} ${t.num}${!lk && i < FREE_N && !premium() ? ` · <u>${T("मुफ़्त", "FREE")}</u>` : ""}</small><b>${esc(tTitle(t))}</b><em></em></div><span class="tog">${lk ? "🔒" : "+"}</span>`;
      if (side < 0) tn.box.style.flexDirection = "row-reverse", tn.box.style.textAlign = "right", tn.box.style.padding = "9px 9px 9px 12px";
      tn.box.dataset.act = "toggle";
      updateTopicNode(tn);
      if (lk) return; // ताले वाले टॉपिक की शाखाएँ नहीं बनतीं
      const rn = mkNode("res", tn, resButtons(t, i), "res", { t, ti: i, side });
      rn.box.style.setProperty("--c", t.color);
      t.sections.forEach((s, si) => {
        const sn = mkNode("sec", tn, "", "sec", { t, ti: i, s, si, side });
        sn.box.style.setProperty("--c", t.color);
        const cnt = s.leaves.length;
        sn.box.innerHTML = `<span class="sn">${SL(s)}</span><span class="st">${esc(sTitle(s))}</span>` +
          (cnt ? `<span class="cnt"></span>` : "") + `<button class="bk" data-act="secnote">📖</button>`;
        if (side < 0) { sn.box.style.flexDirection = "row-reverse"; sn.box.style.textAlign = "right"; sn.box.style.padding = "7px 0 7px 8px"; }
        sn.box.dataset.act = cnt ? "toggle" : "secnote";
        updateSecNode(sn);
        s.leaves.forEach(lf => {
          const id = leafId(s, lf);
          const ln = mkNode("leaf", sn, "", "leaf", { t, ti: i, s, lf, side, id });
          ln.box.style.setProperty("--c", t.color);
          ln.box.dataset.act = "toggle";
          ln.box.innerHTML = `<b class="lm"></b><span>${esc(LK(lf))}</span><i class="lt">›</i>`;
          updateLeafNode(ln);
          const en = mkNode("exp", ln, expHtml(s, lf, true), "exp", { t, ti: i, s, lf, side, id });
          en.box.style.setProperty("--c", t.color);
          en.box.dataset.act = "leafnote";
          updateExpBar(en);
        });
      });
    });
    map.ready = true;
  }
  function leafBody(s, lf) { // बिंदु का पूरा पाठ (मैप-कार्ड और फ़्लैशकार्ड दोनों में)
    const b = s.blocks[lf.b]; let h = "";
    if (b.t === "bullets") { const it = b.items[lf.i]; h = `<p>${md(TX(it))}</p>` + (it.exams && it.exams.length ? `<span class="ex">📝 ${T("परीक्षा में", "Asked in")}: ${it.exams.slice(0, 3).map(e => esc(EXN(e))).join(" · ")}${it.exams.length > 3 ? " +" + (it.exams.length - 3) : ""}</span>` : ""); }
    else if (b.t === "table") h = `<table><tr>${COLS(b).map(c => `<th>${md(c)}</th>`).join("")}</tr>${b.rows.map(r => `<tr>${CELLS(r).map(c => `<td>${md(c)}</td>`).join("")}</tr>`).join("")}</table>`;
    else if (b.t === "box") h = `<b class="bt">${esc(BTITLE(b) || "")}</b><ul>${(lf.i >= 0 ? [ITEMS(b)[lf.i]] : ITEMS(b)).map(x => `<li>${md(x)}</li>`).join("")}</ul>`;
    else if (b.t === "p") h = `<p>${md(b.text)}</p>`;
    return h;
  }
  function leafPlain(s, lf) {
    const b = s.blocks[lf.b];
    if (b.t === "bullets") return plain(TX(b.items[lf.i]));
    if (b.t === "table") return COLS(b).map(plain).join(" | ") + " … ";
    if (b.t === "p") return plain(b.text);
    return plain(BTITLE(b) || "") + ": " + (lf.i >= 0 ? [ITEMS(b)[lf.i]] : ITEMS(b)).map(plain).join("; ");
  }
  function expHtml(s, lf) {
    return leafBody(s, lf) + `<div class="ebar"><button class="go" data-act="leafnote">📖 ${T("पूरा नोट देखें", "Full note")}</button>
      <button class="ei e1" data-act="lRead"><i>☐</i><small>${T("पढ़ा", "Read")}</small></button>
      <button class="ei e2" data-act="lRev"><i>🔁</i><small>${T("दोबारा", "Revise")}</small></button>
      <button class="ei e3" data-act="lFav"><i>☆</i><small>${T("पसंद", "Fav")}</small></button></div>`;
  }
  function updateExpBar(n) {
    const st = lst(n.id), q = c => n.box.querySelector(c); if (!q(".e1")) return;
    q(".e1").classList.toggle("on", st.r === 1); q(".e1 i").textContent = st.r === 1 ? "✅" : "☐";
    q(".e2").classList.toggle("on", st.r === 2);
    q(".e3").classList.toggle("on", !!st.f); q(".e3 i").textContent = st.f ? "⭐" : "☆";
  }
  function updateTopicNode(n) {
    const t = n.t, r = topicRead(t), best = store.get(SK("best") + "_" + t.num, null);
    const c = 2 * Math.PI * 23, f = r / t.sections.length;
    const pr = n.box.querySelector(".pr"); if (pr) pr.setAttribute("stroke-dasharray", `${(c * f).toFixed(1)} 999`);
    const em = n.box.querySelector("em");
    if (em) em.textContent = isLocked(n.ti) ? T("🔒 प्रीमियम · खोलने के लिए छुएँ", "🔒 Premium · tap to unlock")
      : `${t.sections.length} ${T("उप-टॉपिक", "sub-topics")} · ${t.mcq.length} MCQ` + (best ? ` · 🏆 ${best}` : "");
  }
  function updateSecNode(n) {
    const s = n.s, c = leafCount(s), cnt = n.box.querySelector(".cnt"), st = sst(s.n);
    if (cnt) cnt.textContent = c ? `${c}/${s.leaves.length}` : s.leaves.length;
    n.box.classList.toggle("read", secDone(s)); n.box.classList.toggle("srev", st.r === 2); n.box.classList.toggle("sfav", !!st.f);
  }
  function updateLeafNode(n) {
    const st = lst(n.id), m = n.box.querySelector(".lm");
    m.textContent = (st.r === 1 ? "✓" : st.r === 2 ? "🔁" : "") + (st.f ? "⭐" : "");
    m.style.display = m.textContent ? "" : "none";
    n.box.classList.toggle("done", st.r === 1); n.box.classList.toggle("rev", st.r === 2);
  }
  function refreshLeaf(id) {
    if (map.ready) map.nodes.forEach(n => { if (n.id !== id) return; if (n.type === "leaf") { updateLeafNode(n); n.w = 0; } if (n.type === "exp") updateExpBar(n); });
    $$(`[data-lid="${CSS.escape(id)}"]`).forEach(e => applyLidClass(e, id));
    if (map.ready && $("#map").classList.contains("on")) layout();
  }
  function applyLidClass(e, id) { const st = lst(id); e.classList.toggle("l-r", st.r === 1); e.classList.toggle("l-v", st.r === 2); e.classList.toggle("l-f", !!st.f); }

  /* ───────── लेआउट ───────── */
  const GAP = { topic: 26, res: 14, sec: 12, leaf: 7, exp: 0 };
  const HG = { root: 74, topic: 58, sec: 40, leaf: 26 };
  function visibleChildren(n) { return n.open ? n.children : []; }
  function measure(n) { if (!n.w) { n.w = n.box.offsetWidth; n.h = n.box.offsetHeight; } }
  function subH(n) {
    const ch = visibleChildren(n);
    if (!ch.length) return n.h;
    let s = 0; ch.forEach((c, i) => { s += subH(c) + (i ? GAP[c.type] : 0); });
    return Math.max(n.h, s);
  }
  function place(n, xEdge, yc) {
    n.tx = n.side > 0 ? xEdge : xEdge - n.w;
    n.ty = yc - n.h / 2;
    const ch = visibleChildren(n);
    if (!ch.length) return;
    let tot = 0; ch.forEach((c, i) => { tot += subH(c) + (i ? GAP[c.type] : 0); });
    let y = yc - tot / 2;
    const cx = n.side > 0 ? n.tx + n.w + HG[n.type] : n.tx - HG[n.type];
    ch.forEach((c, i) => { if (i) y += GAP[c.type]; const h = subH(c); place(c, cx, y + h / 2); y += h; });
  }
  function layout() {
    map.nodes.forEach(n => n.want = false);
    (function mark(n) { n.want = true; visibleChildren(n).forEach(mark); })(map.root);
    map.nodes.forEach(n => { if (n.want) { n.wrap.classList.remove("hide"); measure(n); } });
    const r = map.root; r.tx = -r.w / 2; r.ty = -r.h / 2;
    [1, -1].forEach(side => {
      const ts = r.children.filter(c => c.side === side);
      let tot = 0; ts.forEach((c, i) => { tot += subH(c) + (i ? GAP.topic : 0); });
      let y = -tot / 2;
      ts.forEach((c, i) => { if (i) y += GAP.topic; const h = subH(c); place(c, side * (r.w / 2 + HG.root), y + h / 2); y += h; });
    });
    map.nodes.forEach(n => {
      if (n.want && !n.vis) {
        const p = n.parent; n.vis = true; n.op = 0;
        if (p) { n.x = n.side > 0 ? p.x + p.w * 0.6 : p.x + p.w * 0.4 - n.w; n.y = p.y + p.h / 2 - n.h / 2; }
        else { n.x = n.tx; n.y = n.ty; n.op = 1; }
      }
      if (!n.want && n.vis) { const p = n.parent; n.tx = n.side > 0 ? p.tx + p.w - n.w * 0.4 : p.tx - n.w * 0.6; n.ty = p.ty + p.h / 2 - n.h / 2; }
      n.fx = n.x; n.fy = n.y; n.fop = n.op;
    });
    animate();
  }

  let animRaf = 0, animT0 = 0; const DUR = 380;
  const ease = t => 1 - Math.pow(1 - t, 3);
  function animate() { animT0 = performance.now(); if (!animRaf) animRaf = requestAnimationFrame(step); }
  function step(now) {
    const k = Math.min(1, (now - animT0) / DUR), e = ease(k);
    map.nodes.forEach(n => {
      if (!n.vis) return;
      const top = n.want ? 1 : 0;
      n.x = n.fx + (n.tx - n.fx) * e; n.y = n.fy + (n.ty - n.fy) * e; n.op = n.fop + (top - n.fop) * e;
      const sc = 0.6 + 0.4 * n.op;
      n.wrap.style.transform = `translate(${n.x.toFixed(1)}px,${n.y.toFixed(1)}px) scale(${sc.toFixed(3)})`;
      n.wrap.style.transformOrigin = n.side < 0 ? "100% 50%" : "0 50%";
      n.wrap.style.opacity = n.op.toFixed(3);
      if (k === 1 && !n.want) { n.vis = false; n.wrap.classList.add("hide"); }
    });
    drawLinks();
    if (k < 1) animRaf = requestAnimationFrame(step); else animRaf = 0;
  }
  function anchorOut(p, side) {
    if (p.type === "root") return [p.x + p.w / 2 + side * (p.w / 2 - 6), p.y + p.h / 2];
    return [side > 0 ? p.x + p.w : p.x, p.y + p.h / 2];
  }
  function drawLinks() {
    map.nodes.forEach(n => {
      if (!n.path) return;
      if (!n.vis) { n.path.setAttribute("d", ""); return; }
      const p = n.parent, s = n.side;
      const [x1, y1] = anchorOut(p, s);
      const x2 = s > 0 ? n.x : n.x + n.w, y2 = n.y + n.h / 2;
      const mx = (x1 + x2) / 2;
      if (n.type === "topic") {
        const a = 7, b = 2.2;
        n.path.setAttribute("d", `M${x1},${y1 - a} C${mx},${y1 - a} ${mx},${y2 - b} ${x2},${y2 - b} L${x2},${y2 + b} C${mx},${y2 + b} ${mx},${y1 + a} ${x1},${y1 + a} Z`);
        n.path.setAttribute("opacity", (n.op * (isLocked(n.ti) ? 0.45 : 1)).toFixed(2));
      } else {
        n.path.setAttribute("d", `M${x1},${y1} C${mx},${y1} ${mx},${y2} ${x2},${y2}`);
        n.path.setAttribute("stroke", n.t.color);
        n.path.setAttribute("stroke-width", n.type === "leaf" ? 1.6 : n.type === "res" ? 2 : 2.8);
        n.path.setAttribute("stroke-linecap", "round");
        if (n.type === "res") n.path.setAttribute("stroke-dasharray", "4 5");
        n.path.setAttribute("opacity", (n.op * (n.type === "leaf" ? 0.65 : 0.9)).toFixed(2));
      }
    });
  }

  /* ───────── कैमरा ───────── */
  function applyCam() { const c = map.cam; world.style.transform = `translate(${c.x}px,${c.y}px) scale(${c.s})`; }
  let camRaf = 0;
  function camTo(x, y, s, dur) {
    cancelAnimationFrame(camRaf);
    const c = map.cam, f = { x: c.x, y: c.y, s: c.s }, t0 = performance.now(); dur = dur || 450;
    const st = now => {
      const k = Math.min(1, (now - t0) / dur), e = ease(k);
      c.x = f.x + (x - f.x) * e; c.y = f.y + (y - f.y) * e; c.s = f.s + (s - f.s) * e; applyCam();
      if (k < 1) camRaf = requestAnimationFrame(st);
    };
    camRaf = requestAnimationFrame(st);
  }
  function bbox(list) {
    let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
    list.forEach(n => { x0 = Math.min(x0, n.tx); y0 = Math.min(y0, n.ty); x1 = Math.max(x1, n.tx + n.w); y1 = Math.max(y1, n.ty + n.h); });
    return { x0, y0, x1, y1 };
  }
  function fitBox(b, maxS, pad) {
    pad = pad || 26;
    const W = stage.clientWidth, H = stage.clientHeight - 70;
    let s = Math.min((W - pad * 2) / (b.x1 - b.x0), (H - pad * 2) / (b.y1 - b.y0));
    s = Math.max(0.28, Math.min(maxS || 1.25, s));
    camTo(W / 2 - s * (b.x0 + b.x1) / 2, (H) / 2 + 4 - s * (b.y0 + b.y1) / 2, s);
  }
  function fitAll() { fitBox(bbox(map.nodes.filter(n => n.want)), 1.1); }
  function focusNode(n, withKids) {
    const list = [n].concat(withKids ? visibleChildren(n) : []);
    const b = bbox(list);
    const W = stage.clientWidth, H = stage.clientHeight - 70;
    const sc = Math.min(1.1, Math.max(0.6, (W - 24) / (b.x1 - b.x0)));
    const x = W / 2 - sc * (b.x0 + b.x1) / 2;
    const h = (b.y1 - b.y0) * sc;
    let y;
    if (h <= H - 30) y = H / 2 + 4 - sc * (b.y0 + b.y1) / 2;
    else y = 14 - sc * b.y0; // लंबी सूची: ऊपर से दिखाओ ताकि संसाधन-बटन कटें नहीं
    camTo(x, y, sc);
  }
  function zoomAt(f, px, py) {
    const c = map.cam, ns = Math.max(0.25, Math.min(2.6, c.s * f));
    if (px == null) { px = stage.clientWidth / 2; py = stage.clientHeight / 2; }
    camTo(px - (px - c.x) * ns / c.s, py - (py - c.y) * ns / c.s, ns, 260);
  }

  /* ───────── छूना: पैन, पिंच, टैप ───────── */
  // मैप पर टैप से खुली परत को उसी टैप का बाद वाला "click" तुरंत बंद न कर दे
  let mapTapAt = -1e9;
  document.addEventListener("click", e => { if (performance.now() - mapTapAt < 700) { e.stopPropagation(); e.preventDefault(); } }, true);
  const ptrs = new Map(); let drag = null, pinch = null, vel = { x: 0, y: 0 }, lastMove = 0, inertRaf = 0, lastTap = 0;
  stage.addEventListener("pointerdown", e => {
    if (e.target.closest(".toolbar")) return;
    cancelAnimationFrame(inertRaf); cancelAnimationFrame(camRaf);
    ptrs.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (ptrs.size === 1) drag = { sx: e.clientX, sy: e.clientY, cx: map.cam.x, cy: map.cam.y, moved: false, target: e.target, t: performance.now() };
    if (ptrs.size === 2) {
      const [a, b] = [...ptrs.values()];
      pinch = { d: Math.hypot(a.x - b.x, a.y - b.y), s: map.cam.s, mx: (a.x + b.x) / 2, my: (a.y + b.y) / 2, cx: map.cam.x, cy: map.cam.y };
      if (drag) drag.moved = true;
    }
    $("#hint").style.opacity = 0;
  });
  stage.addEventListener("pointermove", e => {
    if (!ptrs.has(e.pointerId)) return;
    const prev = ptrs.get(e.pointerId);
    ptrs.set(e.pointerId, { x: e.clientX, y: e.clientY });
    const r = stage.getBoundingClientRect();
    if (pinch && ptrs.size >= 2) {
      const [a, b] = [...ptrs.values()];
      const d = Math.hypot(a.x - b.x, a.y - b.y), mx = (a.x + b.x) / 2, my = (a.y + b.y) / 2;
      const ns = Math.max(0.25, Math.min(2.6, pinch.s * d / pinch.d));
      const px = pinch.mx - r.left, py = pinch.my - r.top;
      map.cam.s = ns;
      map.cam.x = px - (px - pinch.cx) * ns / pinch.s + (mx - pinch.mx);
      map.cam.y = py - (py - pinch.cy) * ns / pinch.s + (my - pinch.my);
      applyCam();
    } else if (drag) {
      const dx = e.clientX - drag.sx, dy = e.clientY - drag.sy;
      if (!drag.moved && Math.hypot(dx, dy) > 8) drag.moved = true;
      if (drag.moved) {
        map.cam.x = drag.cx + dx; map.cam.y = drag.cy + dy; applyCam();
        const now = performance.now(), dt = Math.max(1, now - lastMove);
        vel = { x: (e.clientX - prev.x) / dt * 16, y: (e.clientY - prev.y) / dt * 16 }; lastMove = now;
      }
    }
  });
  function endPtr(e) {
    if (!ptrs.has(e.pointerId)) return;
    ptrs.delete(e.pointerId);
    if (ptrs.size < 2 && pinch) { pinch = null; drag = null; return; }
    if (ptrs.size === 0 && drag) {
      if (!drag.moved && e.type === "pointerup") {
        const act = drag.target.closest("[data-act]");
        if (act && world.contains(act)) { mapTapAt = performance.now(); handleMapAct(act); }
        else {
          const now = performance.now(), r = stage.getBoundingClientRect();
          if (now - lastTap < 320) zoomAt(1.6, e.clientX - r.left, e.clientY - r.top);
          lastTap = now;
        }
      } else if (drag.moved && performance.now() - lastMove < 80) {
        const go = () => { vel.x *= 0.92; vel.y *= 0.92; map.cam.x += vel.x; map.cam.y += vel.y; applyCam(); if (Math.abs(vel.x) + Math.abs(vel.y) > 0.4) inertRaf = requestAnimationFrame(go); };
        inertRaf = requestAnimationFrame(go);
      }
      drag = null;
    }
  }
  stage.addEventListener("pointerup", endPtr);
  stage.addEventListener("pointercancel", endPtr);
  stage.addEventListener("wheel", e => { e.preventDefault(); const r = stage.getBoundingClientRect(); zoomAt(e.deltaY < 0 ? 1.15 : 1 / 1.15, e.clientX - r.left, e.clientY - r.top); }, { passive: false });

  function nodeOf(elm) { const w = elm.closest(".node"); return w && w._n; }
  function handleMapAct(a) {
    const act = a.dataset.act, n = nodeOf(a);
    if (act === "toggle") { if (n.type === "topic" && isLocked(n.ti)) openUnlock(n.t); else toggle(n); }
    else if (act === "secnote") openSection(n.t, n.s);
    else if (act === "leafnote") openSection(n.t, n.s, n.lf);
    else if (act === "lRead") { if (lst(n.id).r === 1) toast(T("✅ यह पहले से पढ़ा हुआ है · दोबारा के लिए 🔁", "✅ Already read · use 🔁 to revise")); else { setLeafState(n.id, { r: 1 }); toast(T("✅ पढ़ लिया", "✅ Marked read")); } }
    else if (act === "lRev") { setLeafState(n.id, { r: 2 }); toast(T("🔁 दोबारा पढ़ने की सूची में जोड़ा", "🔁 Added to revision list")); }
    else if (act === "lFav") { const f = !lst(n.id).f; setLeafState(n.id, { f: f ? 1 : 0 }); toast(f ? T("⭐ पसंदीदा में जोड़ा", "⭐ Added to favourites") : T("☆ पसंदीदा से हटाया", "☆ Removed from favourites")); }
    if (/^l(Read|Rev|Fav)$/.test(act)) setTimeout(() => focusNode(n.parent, true), 60); // निशान से शाखा चौड़ी हो तो कार्ड कटे नहीं
    else if (act === "note") openFull(D.topics[+a.dataset.t]);
    else if (act === "quiz") openQuiz(D.topics[+a.dataset.t]);
    else if (act === "fc") startFc("topic", +a.dataset.t);
    else if (act === "ext") openExt(a.dataset.u, a.dataset.l);
  }
  function toggle(n, force) {
    n.open = force == null ? !n.open : force;
    if (n.type === "topic") {
      n.box.querySelector(".tog").textContent = n.open ? "−" : "+";
      if (!n.open) n.children.forEach(c => { if (c.type === "sec") setSec(c, false); });
    }
    if (n.type === "sec") setSec(n, n.open);
    if (n.type === "leaf") setLeaf(n, n.open);
    layout();
    if (n.open) setTimeout(() => focusNode(n, true), 30);
    updateAllBtn();
  }
  function setSec(n, v) { n.open = v; n.box.classList.toggle("open", v); if (!v) n.children.forEach(c => setLeaf(c, false)); }
  function setLeaf(n, v) { n.open = v; n.box.classList.toggle("open", v); }
  function updateAllBtn() {
    const anyOpen = map.root.children.some(t => t.open);
    $("#allBtn span").textContent = anyOpen ? T("सब समेटें", "Collapse") : T("सब खोलें", "Expand");
  }
  function toggleAll() {
    const anyOpen = map.root.children.some(t => t.open);
    map.root.children.forEach(t => {
      if (isLocked(t.ti)) return;
      t.open = !anyOpen; t.box.querySelector(".tog").textContent = t.open ? "−" : "+"; t.children.forEach(c => c.type === "sec" && setSec(c, false));
    });
    layout(); setTimeout(fitAll, 40); updateAllBtn();
  }
  function revealSection(ti, si, lf, openLeaf) {
    const tn = map.root.children[ti];
    if (!tn.open) { tn.open = true; tn.box.querySelector(".tog").textContent = "−"; }
    const sn = tn.children.find(c => c.type === "sec" && c.si === si);
    if (lf && sn.children.length && !sn.open) setSec(sn, true);
    let target = lf ? sn.children.find(c => c.lf === lf) || sn : sn;
    if (openLeaf && target.type === "leaf") setLeaf(target, true);
    layout(); updateAllBtn();
    setTimeout(() => {
      focusNode(target, !!(openLeaf && target.type === "leaf"));
      target.box.classList.remove("pulse"); void target.box.offsetWidth; target.box.classList.add("pulse");
    }, 60);
  }

  /* ───────── नोट के अंत में निशान-पट्टी (पढ़ लिया / दोबारा / पसंदीदा / गलती / सुनें) ───────── */
  function markPanel(t, s, big) {
    const st = sst(s.n), ti = D.topics.indexOf(t), L = t.links || {};
    const stTxt = secDone(s) ? `<em class="ok">✅ ${T("पढ़ लिया", "Read")}</em>` : st.r === 2 ? `<em class="rv">🔁 ${T("दोबारा पढ़ना है", "To revise")}</em>` : `<em>${T("अभी निशान नहीं", "Not marked yet")}</em>`;
    return `<div class="mk${big ? " big" : ""}" data-mk="${s.n}" style="--c:${t.color}">
      <div class="mk-h"><span>📌 ${SL(s)} ${esc(sTitle(s))}</span>${stTxt}${st.f ? " ⭐" : ""}</div>
      <div class="mk-g">
        <button class="m1${st.r === 1 ? " on" : ""}" data-act="mRead" data-n="${s.n}"><i>✅</i>${T("पढ़ लिया", "Read")}</button>
        <button class="m2${st.r === 2 ? " on" : ""}" data-act="mRev" data-n="${s.n}"><i>🔁</i>${T("दोबारा पढ़ना", "Revise")}</button>
        <button class="m3${st.f ? " on" : ""}" data-act="mFav" data-n="${s.n}"><i>${st.f ? "⭐" : "☆"}</i>${T("पसंदीदा", "Favourite")}</button>
        <button class="m4" data-act="mFlag" data-n="${s.n}"><i>🚩</i>${T("गलती बताएँ", "Report")}</button>
      </div>
      ${big ? `<div class="mk-r">${L.audio ? `<button data-act="ext" data-u="${L.audio}" data-l="${T("ऑडियो", "Audio")}"><i>🎧</i>${TRACK === "sip" ? T("वन-लाइनर सुनें", "One-liner audio") : T("ऑडियो सुनें", "Listen")}</button>` : ""}<button data-act="fcTopic" data-t="${ti}"><i>🃏</i>${T("फ़्लैशकार्ड", "Flashcards")}</button><button data-act="quiz" data-t="${ti}"><i>📝</i>${T("MCQ टेस्ट", "MCQ test")}</button></div>` : ""}
    </div>`;
  }
  function refreshMarks(n) {
    $$(`[data-mk="${CSS.escape(n)}"]`).forEach(e => { const { t, s } = SEC[n]; const w = el("div", null, markPanel(t, s, e.classList.contains("big"))); e.replaceWith(w.firstElementChild); });
  }
  function feedbackUrl(n) {
    if (!n || !FORM_FIELDS) return LINKS.form;
    const { t, s } = SEC[n], q = new URLSearchParams();
    q.set(FORM_FIELDS.app, APP_NAME); q.set(FORM_FIELDS.subject, D.subject);
    q.set(FORM_FIELDS.topic, `${TRACK === "sip" ? "[सिपाही स्पेशल] " : ""}${t.num} ${t.title} › ${SL(s)} ${s.h}`);
    return LINKS.form + "?" + q.toString();
  }
  function flagSec(n) {
    const S = n && SEC[n], go = () => openExt(feedbackUrl(n), T("फ़ीडबैक फ़ॉर्म", "Feedback form"));
    if (S && !FORM_FIELDS && navigator.clipboard && navigator.clipboard.writeText) { // फ़ॉर्म अपने-आप न भरे तो उप-टॉपिक का नाम कॉपी हो जाए
      navigator.clipboard.writeText(`${APP_NAME} · ${TRACK === "sip" ? "सिपाही स्पेशल · " : ""}${D.subject} · ${S.t.num} ${S.t.title} › ${SL(S.s)} ${S.s.h}`)
        .then(() => { toast(T("📋 उप-टॉपिक का नाम कॉपी हुआ · फ़ॉर्म में चिपकाएँ", "📋 Sub-topic copied · paste it in the form")); setTimeout(go, 1200); })
        .catch(go);
    } else go();
  }

  /* ───────── मेरी सूचियाँ ───────── */
  function openList(k) {
    const ns = secList(k), ids = leafList(k), N = ns.length + ids.length;
    const ttl = { read: `✅ ${T("पढ़ लिया", "Read")}`, rev: `🔁 ${T("दोबारा पढ़ना है", "To revise")}`, fav: `⭐ ${T("पसंदीदा", "Favourites")}` }[k];
    $("#lstTitle").textContent = `${ttl} (${N})`;
    let h = N && k !== "read" ? `<button class="cta" data-act="fcList" data-k="${k}">🃏 ${T("इनके फ़्लैशकार्ड चलाएँ", "Practise these as flashcards")}</button>` : "";
    if (ns.length) h += `<div class="lst-h">📖 ${T("उप-टॉपिक (पूरा नोट)", "Sub-topics (full note)")}</div>` + ns.map(n => { const { t, s } = SEC[n]; return `<button class="sr" style="--c:${t.color}" data-act="lstGo" data-n="${esc(n)}"><span class="d"></span><div><b>${SL(s)} ${esc(sTitle(s))}</b><span>${t.icon} ${t.num} ${esc(tTitle(t))} · ${s.leaves.length} ${T("बिंदु", "points")}</span></div></button>`; }).join("");
    if (ids.length) h += `<div class="lst-h">🔹 ${T("बिंदु (कार्ड)", "Points (cards)")}</div>` + ids.map(id => { const { t, s, lf } = LEAF[id]; return `<button class="sr" style="--c:${t.color}" data-act="lstLeaf" data-lid="${esc(id)}"><span class="d"></span><div><b>${esc(LK(lf))}</b><span>${t.num} › ${SL(s)} ${esc(sTitle(s))}</span></div></button>`; }).join("");
    $("#lstBody").innerHTML = N ? h : `<div class="sempty">${k === "fav" ? T("अभी कोई पसंदीदा नहीं।<br>कार्ड पर या नोट के अंत में ⭐ दबाएँ।", "No favourites yet.<br>Press ⭐ on a card or at the end of a note.")
        : k === "rev" ? T("दोबारा पढ़ने की सूची ख़ाली है।<br>कार्ड पर या नोट के अंत में 🔁 दबाएँ।", "Revision list is empty.<br>Press 🔁 on a card or at the end of a note.")
        : T("अभी कुछ “पढ़ लिया” नहीं।<br>कार्ड पर ☐ या नोट के अंत में ✅ दबाएँ।", "Nothing marked read yet.<br>Press ☐ on a card or ✅ at the end of a note.")}</div>`;
    $("#lst").classList.add("on");
  }

  /* ───────── फ़्लैशकार्ड ───────── */
  const FC = { deck: [], i: 0, flip: false, know: 0, again: 0, src: null };
  function shuffle(a) { a = a.slice(); for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; }
  function fcPick() {
    let s = `<div class="qstart"><div class="big">🃏</div><h2>${T("फ़्लैशकार्ड", "Flashcards")}</h2><p>${TRACK === "sip" ? T("आगे सिपाही-PDF का वन-लाइनर प्रश्न, पीछे उत्तर। याद है तो ✅, नहीं तो 🔁; 🔁 वाले कार्ड फिर आएँगे।", "Constable one-liner question in front, answer behind. ✅ if you know it, 🔁 if not.") : T("आगे शब्द, पीछे उसका पूरा पाठ। याद है तो ✅, नहीं तो 🔁; 🔁 वाले कार्ड फिर आएँगे।", "Keyword in front, full text behind. ✅ if you know it, 🔁 if not; 🔁 cards come back.")}</p></div><div class="fc-pick">`;
    const rev = deckIds("rev").length, fav = deckIds("fav").length;
    s += `<button data-act="fcList" data-k="rev"${rev ? "" : " disabled"}><i>🔁</i><div><b>${T("दोबारा पढ़ने वाले", "To revise")}</b><span>${rev} ${T("कार्ड", "cards")}</span></div></button>`;
    s += `<button data-act="fcList" data-k="fav"${fav ? "" : " disabled"}><i>⭐</i><div><b>${T("पसंदीदा", "Favourites")}</b><span>${fav} ${T("कार्ड", "cards")}</span></div></button>`;
    D.topics.forEach((t, i) => {
      const n = topicDeck(t, i).length;
      s += `<button style="--c:${t.color}" data-act="${isLocked(i) ? "unlockT" : "fcTopic"}" data-t="${i}"><i>${t.icon}</i><div><b>${t.num} ${esc(tTitle(t))}</b><span>${isLocked(i) ? "🔒 " + T("प्रीमियम", "Premium") : `${n} ${T("कार्ड", "cards")}`}</span></div></button>`;
    });
    $("#fcTitle").textContent = T("फ़्लैशकार्ड चुनें", "Choose flashcards");
    $("#fcBody").innerHTML = s + `</div>`; $("#fcBar").style.width = "0";
    $("#fc").style.setProperty("--c", "#E8B64C"); $("#fc").classList.add("on");
  }
  function startFc(kind, arg) {
    let ids, title, color = "#E8B64C";
    if (kind === "topic") {
      const t = D.topics[arg]; if (isLocked(arg)) return openUnlock(t);
      ids = shuffle(topicDeck(t, arg)).slice(0, 20); title = `${t.icon} ${t.num} ${tTitle(t)}`; color = t.color;
    } else {
      ids = shuffle(deckIds(arg));
      title = arg === "fav" ? `⭐ ${T("पसंदीदा", "Favourites")}` : `🔁 ${T("दोबारा पढ़ना", "To revise")}`;
    }
    if (!ids.length) { toast(T("इस सूची में अभी कोई कार्ड नहीं", "No cards in this list yet")); return; }
    Object.assign(FC, { deck: ids, i: 0, flip: false, know: 0, again: 0, total: ids.length, src: [kind, arg] });
    $("#fcTitle").textContent = title; $("#fc").style.setProperty("--c", color);
    closeSheet(); $("#lst").classList.remove("on");
    $("#fc").classList.add("on"); fcShow();
  }
  const OLV = { 1: ["🔴", "अति आवश्यक", "Must know"], 2: ["🔵", "महत्वपूर्ण", "Important"], 3: ["⚪", "यह भी पढ़ लें", "Also read"] };
  function fcShow() {
    if (FC.i >= FC.deck.length) return fcEnd();
    const done = FC.know;
    $("#fcBar").style.width = (done / FC.total * 100) + "%";
    if (isOl(FC.deck[FC.i])) {
      const { t, o } = olOf(FC.deck[FC.i]), v = OLV[o.lvl] || OLV[3];
      $("#fcBody").innerHTML = `<div class="qmeta"><span>${T("कार्ड", "Card")} ${Math.min(FC.i + 1, FC.deck.length)} / ${FC.deck.length}</span><span class="qscore">✅ ${FC.know} · 🔁 ${FC.again}</span></div>
      <div class="card3d ol" data-act="fcFlip" style="--c:${t.color}"><div class="cf front"><small>${t.icon} ${t.num} · ⚡ ${T("वन-लाइनर", "One-liner")} · ${v[0]} ${T(v[1], v[2])}</small><b class="olq">${md(o.q)}</b><span>👆 ${T("उत्तर सोचें, फिर छूकर पलटें", "Think of the answer, then tap to flip")}</span></div>
      <div class="cf back"><small>${md(o.q)}</small><div class="fbody"><p class="ola">${o.a ? md(o.a) : ""}</p>${o.star ? `<span class="olt">★ ${T("पहले पूछा गया", "Asked before")}${o.tag ? ": " + esc(o.tag) : ""}</span>` : ""}</div></div></div>
      <div class="fc-btns" id="fcBtns"><button class="btn2" data-act="fcFlip">🔄 ${T("पलटें", "Flip")}</button></div>`;
      FC.flip = false; return;
    }
    const { t, s, lf } = LEAF[FC.deck[FC.i]];
    $("#fcBody").innerHTML = `<div class="qmeta"><span>${T("कार्ड", "Card")} ${Math.min(FC.i + 1, FC.deck.length)} / ${FC.deck.length}</span><span class="qscore">✅ ${FC.know} · 🔁 ${FC.again}</span></div>
      <div class="card3d" data-act="fcFlip" style="--c:${t.color}"><div class="cf front"><small>${t.icon} ${t.num} › ${SL(s)} ${esc(sTitle(s))}</small><b>${esc(LK(lf))}</b><em>💭 ${T("इसके बारे में क्या याद है? सोचें, फिर पलटें", "What do you remember about it? Think, then flip")}</em><span>👆 ${T("पलटने के लिए छुएँ", "Tap to flip")}</span></div>
      <div class="cf back"><small>${esc(LK(lf))}</small><div class="fbody">${leafBody(s, lf)}</div></div></div>
      <div class="fc-btns" id="fcBtns"><button class="btn2" data-act="fcFlip">🔄 ${T("पलटें", "Flip")}</button></div>`;
    FC.flip = false;
  }
  function fcFlip() {
    FC.flip = !FC.flip; const c = $(".card3d"); if (!c) return;
    c.classList.toggle("on", FC.flip);
    if (FC.flip) $("#fcBtns").innerHTML = `<button class="fa" data-act="fcAgain">🔁 ${T("फिर दिखाओ", "Show again")}</button><button class="fk" data-act="fcKnow">✅ ${T("याद है", "I know it")}</button>`;
  }
  function fcAnswer(know) {
    const id = FC.deck[FC.i];
    if (isOl(id)) {
      if (know) { FC.know++; OLS[id] = 1; } else { FC.again++; FC.deck.push(id); OLS[id] = 2; }
      store.set(SK("ol"), OLS); FC.i++; return fcShow();
    }
    if (know) { FC.know++; setLeafState(id, { r: 1 }); }
    else { FC.again++; FC.deck.push(id); if (lst(id).r !== 1) setLeafState(id, { r: 2 }); else setLeafState(id, { r: 2 }); }
    FC.i++; fcShow();
  }
  function fcEnd() {
    $("#fcBar").style.width = "100%";
    const [kind, arg] = FC.src;
    $("#fcBody").innerHTML = `<div class="qstart"><div class="big">🎉</div><h2>${T("शाबाश! डेक पूरा", "Well done! Deck complete")}</h2>
      <p>✅ ${T("याद", "Known")}: <b>${FC.know}</b> &nbsp; 🔁 ${T("दोहराए", "Repeated")}: <b>${FC.again}</b></p>
      <div class="qbtns"><button class="cta" data-act="fcRe">🔄 ${T("फिर से (नए कार्ड)", "Again (new cards)")}</button>
      ${kind === "topic" ? `<button class="btn2" data-act="quizFc" data-t="${arg}">📝 ${T("अब MCQ टेस्ट दें", "Now take the MCQ test")}</button>` : ""}
      <button class="btn2" data-act="closeFc">${T("बंद करें", "Close")}</button></div></div>`;
  }

  /* ───────── नोट शीट ───────── */
  const BOX = { trick: ["💡", "ट्रिक", "#FFB74D"], remember: ["⭐", "याद रखें", "#3DDC97"], confusion: ["⚖️", "भ्रम से बचें", "#FF7A8A"], note: ["📌", "ध्यान दें", "#4FC3F7"], exam: ["🎯", "परीक्षा की नज़र से", "#E8B64C"], warning: ["⚠️", "सावधान", "#FF7A8A"] };
  function exChip(ex) {
    if (!ex || !ex.length) return "";
    const shown = ex.slice(0, 3).map(e => esc(EXN(e))).join(" · ");
    return `<br><span class="ex">📝 ${T("परीक्षा में", "Asked in")}: ${shown}${ex.length > 3 ? ` +${ex.length - 3}` : ""}</span>`;
  }
  function lidAttr(s, bi, ii) { const id = `${s.n}|${bi}|${ii}`; return LEAF[id] ? ` data-lid="${esc(id)}"` : ""; }
  function renderSection(t, s) {
    let h = `<div class="n-sec" id="sec-${s.n.replace(/\./g, "-")}">`;
    h += `<div class="n-h"><small>${SL(s)}</small><span>${esc(MAINH(s.h, s.h_en))}</span></div>`;
    if (SUBH(s.h_en)) h += `<div class="n-hen">${esc(s.h_en)}</div>`;
    if (INTRO(s)) h += `<p class="n-p">${md(INTRO(s))}</p>`;
    s.img.forEach(im => { h += `<figure class="n-fig" data-act="img" data-src="img/${im}.webp"><img src="img/${im}.webp" alt="" loading="lazy"><figcaption>🔍 ${T("बड़ा देखने के लिए छुएँ", "Tap to enlarge")}</figcaption></figure>`; });
    s.blocks.forEach((b, bi) => {
      const id = `b-${s.n.replace(/\./g, "-")}-${bi}`;
      if (b.t === "bullets") {
        h += `<ul class="n-ul" id="${id}">` + b.items.map((it, ii) => `<li id="${id}-${ii}"${lidAttr(s, bi, ii)}>${md(TX(it))}${exChip(it.exams)}</li>`).join("") + `</ul>`;
      } else if (b.t === "table") {
        h += `<div class="n-tbl" id="${id}"${lidAttr(s, bi, -1)}><table><thead><tr>${COLS(b).map(c => `<th>${md(c)}</th>`).join("")}</tr></thead><tbody>` +
          b.rows.map(r => `<tr>${CELLS(r).map((c, ci) => `<td>${md(c)}${ci === r.cells.length - 1 ? exChip(r.exams) : ""}</td>`).join("")}</tr>`).join("") + `</tbody></table></div>`;
      } else if (b.t === "box") {
        const k = BOX[b.kind] || BOX.note;
        h += `<div class="n-box${b.kind === "exam" ? " exm" : ""}" id="${id}" style="--bc:${k[2]}"${lidAttr(s, bi, -1)}><h4>${k[0]} ${esc(BTITLE(b) || (EN() && HAS_EN ? ({ trick: "Trick", remember: "Remember", confusion: "Avoid confusion", note: "Note", exam: "Exam view", warning: "Caution" }[b.kind] || "Note") : k[1]))}</h4><ul>${ITEMS(b).map((x, ii) => `<li id="${id}-${ii}"${lidAttr(s, bi, ii)}>${md(x)}</li>`).join("")}</ul></div>`;
      } else if (b.t === "p") {
        h += `<p class="n-p${b.big ? " big" : ""}" id="${id}"${lidAttr(s, bi, -1)}>${md(b.text)}</p>`;
      } else if (b.t === "h") {
        h += `<h5 class="n-h3" id="${id}">${md(b.text)}</h5>`;
      } else if (b.t === "img") {
        h += `<figure class="n-fig" data-act="img" data-src="img/${b.src}.webp"><img src="img/${b.src}.webp" alt="" loading="lazy"${b.w ? ` width="${b.w}" height="${b.h}"` : ""}><figcaption>🔍 ${T("बड़ा देखने के लिए छुएँ", "Tap to enlarge")}</figcaption></figure>`;
      }
    });
    return h + `</div>`;
  }
  function sheetHead(t, num, title, en) {
    const sh = $("#sheet"); sh.style.setProperty("--c", t.color);
    $("#shIc").textContent = t.icon; $("#shNum").textContent = num; $("#shTitle").textContent = title; $("#shEn").textContent = en || "";
  }
  const sheetTip = () => (lang === "en" && !HAS_EN ? `<div class="en-note">🌐 Constable special notes are in Hindi for now. Choose 📘 NCERT notes for English.</div>` : "");
  function endCard(t) {
    const ti = D.topics.indexOf(t);
    return `<div class="n-end"><b>${T("इस टॉपिक को परखें", "Test this topic")}</b><div style="font-size:13px;color:var(--muted)">${t.mcq.length} ${T("परीक्षा-प्रश्न", "exam questions")} · ${topicDeck(t, ti).length} ${t.ol ? T("वन-लाइनर कार्ड", "one-liner cards") : T("फ़्लैशकार्ड", "flashcards")}</div>
      <div class="end2"><button class="cta" data-act="quiz" data-t="${ti}">📝 ${T("MCQ टेस्ट", "MCQ test")}</button><button class="cta pink" data-act="fcTopic" data-t="${ti}">🃏 ${T("फ़्लैशकार्ड", "Flashcards")}</button></div></div>
      <p class="n-brand">ALFA Academy · ${T("इंसान स्कूल कैंपस, किशनगंज", "Insan School Campus, Kishanganj")} · 📞 ${LINKS.phone}</p>`;
  }
  function decorateSheet() { $$("#shBody [data-lid]").forEach(e => applyLidClass(e, e.dataset.lid)); }
  function openSheet() { $("#sheet").classList.add("on"); $("#shade").classList.add("on"); }
  function closeSheet() { $("#sheet").classList.remove("on"); $("#shade").classList.remove("on"); }
  function openSection(t, s, lf) {
    sheetHead(t, `${TRACK === "sip" ? "🎯 " : ""}${T("टॉपिक", "Topic")} ${t.num} › ${T("उप-टॉपिक", "Sub-topic")} ${SL(s)}`, MAINH(s.h, s.h_en), SUBH(s.h_en));
    const i = t.sections.indexOf(s);
    const prev = t.sections[i - 1], next = t.sections[i + 1];
    $("#shToc").innerHTML = (prev ? `<button data-act="goSec" data-n="${i - 1}">‹ ${SL(prev)}</button>` : "") +
      `<button data-act="fullFrom" data-n="${i}">📖 ${T("पूरा नोट", "Full note")}</button>` + (next ? `<button data-act="goSec" data-n="${i + 1}">${SL(next)} ›</button>` : "");
    $("#shToc").dataset.t = D.topics.indexOf(t);
    const body = $("#shBody");
    body.innerHTML = sheetTip() + renderSection(t, s) + markPanel(t, s, true) + (next ? `<div class="n-end"><button class="btn2" style="width:100%" data-act="goSec" data-n="${i + 1}">${T("अगला", "Next")}: ${SL(next)} ${esc(next.h)} ›</button></div>` : "") + endCard(t);
    decorateSheet();
    body.scrollTop = 0;
    openSheet();
    if (lf) setTimeout(() => {
      const id = `b-${s.n.replace(/\./g, "-")}-${lf.b}` + (lf.i >= 0 ? `-${lf.i}` : "");
      const e = document.getElementById(id);
      if (e) { body.scrollTo({ top: relTop(e) - 14, behavior: "smooth" }); e.classList.add("flash"); }
    }, 420);
  }
  function openFull(t, fromIdx) {
    sheetHead(t, `${TRACK === "sip" ? "🎯 " + T("सिपाही स्पेशल", "Constable special") + " · " : ""}${T("टॉपिक", "Topic")} ${t.num} · ${T("पूरा नोट", "Full note")}`, MAINH(t.note_title, t.note_title_en), SUBH(t.note_title_en));
    $("#shToc").innerHTML = t.sections.map(s => `<button data-act="jump" data-n="${s.n}">${SL(s)}</button>`).join("");
    $("#shToc").dataset.t = D.topics.indexOf(t);
    const body = $("#shBody");
    body.innerHTML = sheetTip() + `<div class="n-intro">${INTRO(t).split(/\n\n+/).map(md).join("<br><br>")}</div>` + t.sections.map(s => renderSection(t, s) + markPanel(t, s, false)).join("") + endCard(t);
    decorateSheet();
    body.scrollTop = 0; openSheet();
    if (fromIdx != null) setTimeout(() => jumpTo(t.sections[fromIdx].n), 380);
  }
  function relTop(e) { const b = $("#shBody"); return b.scrollTop + e.getBoundingClientRect().top - b.getBoundingClientRect().top; }
  function jumpTo(n) { const e = document.getElementById("sec-" + n.replace(/\./g, "-")); if (e) $("#shBody").scrollTo({ top: relTop(e) - 6, behavior: "smooth" }); }

  /* ───────── खोज ───────── */
  let index = [];
  function buildIndex() {
    index = [];
    D.topics.forEach((t, ti) => t.sections.forEach((s, si) => {
      index.push({ k: sTitle(s), sub: `${T("टॉपिक", "Topic")} ${t.num} · ${tTitle(t)}`, ti, si, t });
      s.leaves.forEach(lf => index.push({ k: LK(lf).replace(/^[^\p{L}\p{N}]+/u, ""), sub: `${SL(s)} ${sTitle(s)}`, ti, si, lf, t }));
    }));
  }
  function runSearch(q) {
    q = q.trim().toLowerCase();
    const box = $("#sres");
    if (!q) { box.innerHTML = `<div class="sempty">🔍 ${T("कोई शब्द लिखें: जैसे <b>हीमोग्लोबिन</b>, <b>नेफ्रॉन</b>, <b>इंसुलिन</b><br>मैप में वही शाखा खुलकर चमकेगी।", "Type a word, e.g. <b>हीमोग्लोबिन</b>, <b>नेफ्रॉन</b><br>The branch will open and glow on the map.")}</div>`; return; }
    const res = index.filter(x => x.k.toLowerCase().includes(q)).slice(0, 60);
    if (res.length < 8) D.topics.forEach((t, ti) => t.sections.forEach((s, si) => {
      if (res.find(r => r.ti === ti && r.si === si)) return;
      const txt = JSON.stringify(s.blocks).toLowerCase();
      if (txt.includes(q)) res.push({ k: sTitle(s), sub: `${T("नोट में मिला", "Found in note")} · ${SL(s)}`, ti, si, t });
    }));
    box.innerHTML = res.length ? res.map((r, i) => `<button class="sr" style="--c:${r.t.color}" data-act="sres" data-i="${i}"><span class="d"></span><div><b>${esc(r.k)}</b><span>${isLocked(r.ti) ? "🔒 " : ""}${esc(r.sub)}</span></div></button>`).join("")
      : `<div class="sempty">“${esc(q)}” ${T("नहीं मिला। दूसरा शब्द आज़माएँ।", "not found. Try another word.")}</div>`;
    box._res = res;
  }

  /* ───────── टेस्ट ───────── */
  const Q = { t: null, list: [], i: 0, score: 0, ans: [], n: 10 };
  function openQuiz(t) {
    if (isLocked(D.topics.indexOf(t))) return openUnlock(t);
    Q.t = t; $("#quiz").style.setProperty("--c", t.color);
    $("#qzTitle").textContent = `${t.icon} ${t.num} ${tTitle(t)}`;
    $("#qbar").style.width = "0";
    const N = t.mcq.length, opts = [10, 20, N].filter((v, i, a) => v <= N && a.indexOf(v) === i);
    Q.n = Math.min(10, N);
    const best = store.get(SK("best") + "_" + t.num, null);
    $("#qzBody").innerHTML = `<div class="qstart"><div class="big">📝</div><h2>${esc(tTitle(t))}</h2>
      <p>${TRACK === "sip" ? T(`सिपाही-PDF के <b>${N}</b> प्रश्न (आयोग के पिछले प्रश्न वर्ष सहित + अभ्यास), हर बार नए क्रम में।<br>हर उत्तर के बाद सही उत्तर तुरंत दिखेगा।`, `<b>${N}</b> questions from the Constable PDF (past papers with year + practice), in a new order every time.`) : T(`पिछली प्रतियोगी परीक्षाओं के <b>${N}</b> प्रश्नों में से हर बार नए क्रम में प्रश्न।<br>हर उत्तर के बाद तुरंत व्याख्या मिलेगी।`, `Questions from <b>${N}</b> previous competitive-exam questions, in a new order every time.<br>Explanation right after each answer.`)}${best ? `<br>🏆 ${T("आपका सबसे अच्छा", "Your best")}: <b>${best}</b>` : ""}</p>
      ${lang === "en" ? `<div class="en-note">🌐 English MCQs coming soon. Questions are in Hindi for now.</div>` : ""}
      <div class="qcount">${opts.map(v => `<button data-act="qn" data-v="${v}" class="${v === Q.n ? "on" : ""}">${v === N ? `${T("सभी", "All")} ${v}` : v + T(" प्रश्न", " Qs")}</button>`).join("")}</div>
      <button class="cta" data-act="qgo">${T("शुरू करें", "Start")} ➜</button></div>`;
    $("#quiz").classList.add("on");
  }
  function qStart() { Q.list = shuffle(Q.t.mcq).slice(0, Q.n); Q.i = 0; Q.score = 0; Q.ans = []; qShow(); }
  function qExtra(q) { // कथन-सूची और सुमेलन-तालिका
    let h = "";
    if (q.st && q.st.length) h += `<ol class="qst">${q.st.map(x => `<li><b>${esc(x.match(/^\d+/) ? x.match(/^\d+/)[0] : "")}.</b> ${esc(x.replace(/^\d+\.\s*/, ""))}</li>`).join("")}</ol>`;
    if (q.mt) h += `<div class="n-tbl qmt"><table><thead><tr>${q.mt.cols.map(c => `<th>${esc(c)}</th>`).join("")}</tr></thead><tbody>${q.mt.rows.map(r => `<tr>${r.map(c => `<td>${esc(c)}</td>`).join("")}</tr>`).join("")}</tbody></table></div>`;
    return h;
  }
  function qShow() {
    const q = Q.list[Q.i], L = ["a", "b", "c", "d"];
    $("#qbar").style.width = (Q.i / Q.list.length * 100) + "%";
    $("#qzBody").innerHTML = `<div class="qmeta"><span>${T("प्रश्न", "Q")} ${Q.i + 1} / ${Q.list.length}</span><span class="qscore">✓ ${Q.score}</span></div>
      ${q.src ? `<span class="qtag">📌 ${esc(q.src)}</span>` : ""}<p class="qq">${esc(q.q)}</p>${qExtra(q)}` + q.o.map((o, i) => `<button class="opt" data-act="qa" data-i="${i}"><span class="l">${L[i]}</span><span>${esc(o)}</span></button>`).join("") + `<div id="qx"></div>`;
    $("#qzBody").scrollTop = 0;
  }
  function qAnswer(i) {
    if (Q.ans.length > Q.i) return;
    const q = Q.list[Q.i]; Q.ans.push(i); if (i === q.a) Q.score++;
    $$(".opt").forEach((b, j) => { b.classList.add(j === q.a ? "ok" : j === i ? "bad" : "dim"); });
    const last = Q.i === Q.list.length - 1;
    $("#qx").innerHTML = `<div class="xp"><h5>${i === q.a ? "✅ " + T("सही उत्तर!", "Correct!") : "❌ " + T("सही उत्तर", "Answer") + ": (" + "abcd"[q.a] + ") " + esc(q.o[q.a])}</h5>${q.x ? esc(q.x) : ""}${q.src ? `${q.x ? "<br>" : ""}<span class="src">📌 ${T("पूछा गया", "Asked in")}: ${esc(q.src)}</span>` : ""}</div>
      <button class="cta qnext" data-act="${last ? "qend" : "qnext"}">${last ? T("परिणाम देखें 🏁", "See result 🏁") : T("अगला प्रश्न ➜", "Next question ➜")}</button>`;
    $(".qscore").textContent = "✓ " + Q.score;
    setTimeout(() => { const qx = $("#qx"); if (qx) qx.scrollIntoView({ behavior: "smooth", block: "nearest" }); }, 60);
  }
  function qEnd() {
    const n = Q.list.length, p = Math.round(Q.score / n * 100);
    $("#qbar").style.width = "100%";
    const key = SK("best") + "_" + Q.t.num, prev = store.get(key, null), cur = `${Q.score}/${n}`;
    if (!prev || Q.score / n > (+prev.split("/")[0]) / (+prev.split("/")[1])) store.set(key, cur);
    refreshProgress();
    const msg = p >= 80 ? T("🌟 शानदार! आप परीक्षा के लिए तैयार हो रहे हैं।", "🌟 Excellent! You are getting exam-ready.") : p >= 60 ? T("👍 अच्छा! थोड़ा और दोहराएँ।", "👍 Good! Revise a little more.") : p >= 40 ? T("📖 नोट एक बार फिर पढ़ें, फिर टेस्ट दें।", "📖 Read the note once more, then retry.") : T("💪 हिम्मत रखें! पहले पूरा नोट पढ़ें।", "💪 Keep going! Read the full note first.");
    const C = 2 * Math.PI * 70, col = p >= 60 ? "var(--ok)" : p >= 40 ? "var(--gold)" : "var(--bad)";
    const ti = D.topics.indexOf(Q.t);
    $("#qzBody").innerHTML = `<div class="qstart"><h2>${T("परिणाम", "Result")}</h2>
      <div class="ring"><svg viewBox="0 0 160 160"><circle cx="80" cy="80" r="70" fill="none" stroke="var(--card2)" stroke-width="12"/>
      <circle cx="80" cy="80" r="70" fill="none" stroke="${col}" stroke-width="12" stroke-linecap="round" stroke-dasharray="${C * p / 100} ${C}"/></svg>
      <div><b>${Q.score}/${n}</b><span>${p}%</span></div></div>
      <p style="font-size:16px;color:var(--ink)">${msg}</p>
      <div class="qbtns">${Q.score < n ? `<button class="btn2" data-act="qrev">🔍 ${T("गलत उत्तर देखें", "Review wrong answers")} (${n - Q.score})</button>` : ""}
      <button class="cta" data-act="qgo">🔄 ${T("नया टेस्ट (नए प्रश्न)", "New test (new questions)")}</button>
      <button class="btn2" data-act="quizToFc" data-t="${ti}">🃏 ${T("फ़्लैशकार्ड से दोहराएँ", "Revise with flashcards")}</button>
      <button class="btn2" data-act="note" data-t="${ti}">📖 ${T("पूरा नोट पढ़ें", "Read full note")}</button>
      <button class="btn2" data-act="closeQuiz">${T("माइंड मैप पर लौटें", "Back to mind map")}</button></div></div>`;
  }
  function qReview() {
    const L = "abcd";
    let h = `<div class="qmeta"><span>${T("गलत उत्तर", "Wrong answers")}</span><span class="qscore">✓ ${Q.score}/${Q.list.length}</span></div>`;
    Q.list.forEach((q, i) => {
      if (Q.ans[i] === q.a) return;
      h += `<div class="rv"><b>${esc(q.q)}</b>${qExtra(q)}<br><span class="y">${T("आपका", "Yours")}: (${L[Q.ans[i]]}) ${esc(q.o[Q.ans[i]])}</span><br><span class="a">${T("सही", "Correct")}: (${L[q.a]}) ${esc(q.o[q.a])}</span><br>${esc(q.x)}${q.src ? `<br><span class="ex">📌 ${esc(q.src)}</span>` : ""}</div>`;
    });
    h += `<button class="cta" data-act="qgo">🔄 ${T("नया टेस्ट", "New test")}</button>`;
    $("#qzBody").innerHTML = h; $("#qzBody").scrollTop = 0;
  }

  /* ───────── परीक्षा चुनें (पहली बार अपने-आप) ───────── */
  function openExam() {
    const first = !EXAM;
    $("#examBody").innerHTML = `<div class="ex-top"><div class="big">🎯</div><h2>${T("अपनी परीक्षा चुनें", "Choose your exam")}</h2>
      <p>${T("आप जिस परीक्षा की तैयारी कर रहे हैं, उसे चुनें। ऐप उसी परीक्षा के हिसाब से नोट्स, वन-लाइनर और MCQ दिखाएगा। बाद में ☰ पैनल से कभी भी बदल सकते हैं।", "Pick the exam you are preparing for. The app shows notes, one-liners and MCQs for it. Change any time from ☰.")}</p></div>
      <div class="ex-list">${EXAM_LIST.map(x => `<button class="ex-i${x.id === EXAM ? " on" : ""}${x.sp ? " sp" : ""}" data-act="pickExam" data-v="${x.id}"><i>${x.ic}</i><div><b>${esc(T(x.hi, x.en))}</b><span>${x.sp ? `✨ ${T("स्पेशल नोट्स तैयार + NCERT नोट्स", "Special notes ready + NCERT notes")}` : T("अभी NCERT आधारित नोट्स · स्पेशल नोट्स जल्द", "NCERT notes now · special notes soon")}</span></div>${x.id === EXAM ? "<em>✓</em>" : x.sp ? `<u>${T("नया", "NEW")}</u>` : ""}</button>`).join("")}</div>
      <p class="n-brand">ALFA Academy · ${T("परीक्षा-विश्लेषण पर आधारित तैयारी", "Exam-analysis based preparation")}</p>`;
    $("#exam").classList.toggle("first", first);
    $("#exam").classList.add("on"); $("#examBody").scrollTop = 0;
  }
  function pickExam(v) {
    if (v === EXAM) { $("#exam").classList.remove("on"); return; }
    store.set("exam", v);
    const x = EXAM_LIST.find(e => e.id === v);
    if (x && x.sp) store.set("track", "sip");
    toast(`${x.ic} ${T(x.hi, x.en)} ${T("चुनी गई", "selected")}`);
    setTimeout(() => location.reload(), 450);
  }
  /* ───────── नोट-प्रकार चुनें: सिपाही स्पेशल या NCERT ───────── */
  function openTrk(ti) {
    const S = window.ALFA_SIP, N = window.ALFA_DATA, ts = ti != null ? S.topics[ti] : null, tn = ti != null ? N.topics[ti] : null;
    const cnt = (d, t) => t ? `${t.sections.length} ${T("उप-टॉपिक", "sub-topics")} · ${t.mcq.length} MCQ` : `${d.topics.length} ${T("टॉपिक", "topics")} · ${d.topics.reduce((a, x) => a + x.mcq.length, 0)} MCQ`;
    const t0 = ts || tn;
    $("#trk").innerHTML = `<div class="trk-card" style="--c:${t0 ? t0.color : "#E8B64C"}">
      <div class="trk-h">${t0 ? `<span class="ic">${t0.icon}</span><div><small>${T("टॉपिक", "Topic")} ${t0.num}</small><b>${esc(tTitle(tn || ts))}</b></div>` : `<span class="ic">🗺️</span><div><small>${esc(D.subject)}</small><b>${T("कौन-से नोट्स खोलें?", "Which notes to open?")}</b></div>`}</div>
      <p class="trk-q">📖 ${T("कौन-से नोट्स पढ़ना चाहेंगे?", "Which notes would you like to read?")}</p>
      <button class="trk-o sp${TRACK === "sip" ? " cur" : ""}" data-act="goTrack" data-v="sip" data-t="${ti == null ? "" : ti}"><i>🎯</i><div><b>${T("सिपाही स्पेशल नोट्स", "Constable special notes")}</b><span>${T("बिहार पुलिस सिपाही के पिछले प्रश्नों के विश्लेषण पर · भ्रम से बचें, ट्रिक, वन-लाइनर", "From Constable past-paper analysis · tricks, one-liners")}</span><em>${cnt(S, ts)}${ts ? ` · ${ts.ol.length} ${T("वन-लाइनर", "one-liners")}` : ""}</em></div>${TRACK === "sip" ? `<u>${T("अभी खुला", "Open now")}</u>` : ""}</button>
      <button class="trk-o nc${TRACK === "ncert" ? " cur" : ""}" data-act="goTrack" data-v="ncert" data-t="${ti == null ? "" : ti}"><i>📘</i><div><b>${T("NCERT आधारित नोट्स", "NCERT based notes")}</b><span>${T("कक्षा 6–12 की NCERT का पूरा सार + सभी परीक्षाओं के तथ्य", "Full NCERT 6–12 summary + facts for all exams")}</span><em>${cnt(N, tn)}</em></div>${TRACK === "ncert" ? `<u>${T("अभी खुला", "Open now")}</u>` : ""}</button>
      <button class="trk-x" data-act="closeTrk">${T("रद्द करें", "Cancel")}</button></div>`;
    $("#trk").classList.add("on");
  }
  function closeTrk() { $("#trk").classList.remove("on"); }
  function goTrack(v, ti) {
    closeTrk();
    if (v === TRACK) { if (ti != null) openMap(ti); else if (!$("#map").classList.contains("on")) openMap(); return; }
    store.set("track", v);
    try { sessionStorage.setItem("alfa_goto", JSON.stringify({ ti, map: ti != null || $("#map").classList.contains("on") })); } catch (e) {}
    toast(v === "sip" ? T("🎯 सिपाही स्पेशल नोट्स खुल रहे हैं…", "🎯 Opening Constable special notes…") : T("📘 NCERT नोट्स खुल रहे हैं…", "📘 Opening NCERT notes…"));
    setTimeout(() => location.reload(), 350);
  }

  /* ───────── स्क्रीन ───────── */
  let firstMap = true;
  function show(id) { $$(".screen").forEach(s => s.classList.toggle("on", s.id === id)); }
  function openMap(ti) {
    if (ti != null && isLocked(ti)) return openUnlock(D.topics[ti]);
    show("map");
    const was = firstMap;
    if (firstMap) { firstMap = false; layout(); map.root.wrap.style.opacity = 1; map.cam = { x: stage.clientWidth / 2, y: stage.clientHeight / 2, s: 0.5 }; applyCam(); setTimeout(fitAll, 30); $("#hint").style.opacity = 1; setTimeout(() => $("#hint").style.opacity = 0, 5000); }
    if (ti != null) setTimeout(() => { const tn = map.root.children[ti]; if (!tn.open) toggle(tn); else focusNode(tn, true); }, was ? 500 : 80);
  }
  function applyStaticText() {
    document.documentElement.lang = lang === "en" ? "en" : "hi";
    $$("[data-hi]").forEach(e => { e.textContent = lang === "en" ? e.dataset.en : e.dataset.hi; });
    $("#sq").placeholder = T("खोजें: जैसे हीमोग्लोबिन, नेफ्रॉन, इंसुलिन…", "Search: e.g. हीमोग्लोबिन, नेफ्रॉन…");
    $("#hint").textContent = T("👆 शाखा छुएँ · ✌️ दो उँगलियों से ज़ूम", "👆 Tap a branch · ✌️ pinch to zoom");
    $$('[data-act="lang"].ibtn').forEach(b => b.innerHTML = lang === "en" ? "<b>हिं</b>" : "<b>EN</b>");
  }
  function rebuildAll() { // भाषा या प्रीमियम बदलने पर
    const onMap = $("#map").classList.contains("on");
    applyStaticText(); buildIndex(); buildHome(); buildMap(); firstMap = true;
    if (onMap) openMap(); updateAllBtn();
    if ($("#drawer").classList.contains("on")) buildDrawer();
    setTheme(document.body.classList.contains("light"));
  }

  /* ───────── एक जगह से सभी बटन ───────── */
  document.addEventListener("click", e => {
    if ($("#coach").classList.contains("on")) { coachNext(); return; } // गाइड: कहीं भी छूने पर अगला कदम
    if ($("#trk").classList.contains("on") && !e.target.closest(".trk-card")) { closeTrk(); return; } // बाहर छूने पर बंद
    if ($("#welcome").classList.contains("on")) { // स्वागत-पॉपअप: कहीं भी छूने पर बंद (चेकबॉक्स छोड़कर)
      if (e.target.closest("[data-keep]")) return;
      closeWelcome(); return;
    }
    const a = e.target.closest("[data-act]");
    if (!a || world.contains(a)) return; // मैप के बटन pointer से चलते हैं
    if (a.disabled) return;
    const act = a.dataset.act;
    switch (act) {
      case "theme": setTheme(!document.body.classList.contains("light")); if ($("#drawer").classList.contains("on")) buildDrawer(); break;
      case "lang": lang = lang === "en" ? "hi" : "en"; store.set("lang", lang); rebuildAll(); toast(lang === "en" ? "🌐 English selected · notes in Hindi for now" : "🌐 हिंदी चुनी गई"); break;
      case "welcome": closeDrawer(); openWelcome(); break;
      case "closeWelcome": closeWelcome(); break;
      case "menu": openDrawer(); break;
      case "closeDrawer": closeDrawer(); break;
      case "subj": { const x = SUBJECTS[+a.dataset.i]; if (x.on) { closeDrawer(); show("home"); } else toast(T(`${x.hi} जल्द आ रहा है · Telegram से जुड़े रहें`, `${x.en} coming soon · stay tuned on Telegram`)); break; }
      case "about": closeDrawer(); openAbout(); break;
      case "closeAbout": $("#about").classList.remove("on"); break;
      case "unlock": closeDrawer(); openUnlock(null); break;
      case "unlockT": openUnlock(D.topics[+a.dataset.t]); break;
      case "closeUnlock": $("#unl").classList.remove("on"); break;
      case "ucheck": tryUnlock(); break;
      case "waPrem": { const pl = PLANS[planSel]; openExt(waUrl(`नमस्ते ALFA Academy 🙏\nमैंने ${APP_NAME} का प्रीमियम लिया है।\nप्लान: ${pl.hi} (₹${pl.rs})\nमेरा ऐप-ID: ${appIdFmt()}\nभुगतान का स्क्रीनशॉट साथ में भेज रहा/रही हूँ।`), "WhatsApp"); break; }
      case "plan": { planSel = +a.dataset.i; const y = $("#unlBody").scrollTop; openUnlock(); $("#unlBody").scrollTop = y; break; }
      case "upiPay": { const pl = PLANS[planSel]; const q = new URLSearchParams({ pa: UPI.pa, pn: UPI.pn, am: String(pl.rs), cu: "INR", tn: `MindMap ${pl.k} ${appId}` }); openExt("upi://pay?" + q.toString().replace(/\+/g, "%20").replace(/%40/g, "@"), "UPI"); break; }
      case "copyUpi": copyTxt(UPI.pa, T("UPI ID कॉपी हो गई", "UPI ID copied")); break;
      case "copyId": copyTxt(appIdFmt(), T("ऐप-ID कॉपी हो गया", "App ID copied")); break;
      case "openMap": openMap(); break;
      case "openTopic": { const i = +a.dataset.i; if (isLocked(i)) { openUnlock(D.topics[i]); break; } store.set(SK("lastT"), i); openMap(i); break; }
      case "pickOpen": { const v = $("#tSel") && $("#tSel").value; if (v === "" || v == null) openMap(); else { const i = +v; if (isLocked(i)) { $("#tSel").value = ""; openUnlock(D.topics[i]); break; } openMap(i); } break; }
      case "exam": closeDrawer(); openExam(); break;
      case "pickExam": pickExam(a.dataset.v); break;
      case "closeExam": if (EXAM) $("#exam").classList.remove("on"); break;
      case "setTrack": closeDrawer(); goTrack(a.dataset.v, null); break;
      case "trkMap": openTrk(null); break;
      case "goTrack": goTrack(a.dataset.v, a.dataset.t === "" ? null : +a.dataset.t); break;
      case "closeTrk": closeTrk(); break;
      case "home": closeSheet(); show("home"); buildHome(); break;
      case "zin": zoomAt(1.3); break;
      case "zout": zoomAt(1 / 1.3); break;
      case "fit": fitAll(); break;
      case "all": toggleAll(); break;
      case "search": $("#search").classList.add("on"); runSearch($("#sq").value); setTimeout(() => $("#sq").focus(), 100); break;
      case "closeSearch": $("#search").classList.remove("on"); $("#sq").blur(); break;
      case "sres": { const r = $("#sres")._res[+a.dataset.i]; $("#search").classList.remove("on"); $("#sq").blur(); if (isLocked(r.ti)) { openUnlock(r.t); break; } if (!$("#map").classList.contains("on")) openMap(); revealSection(r.ti, r.si, r.lf); setTimeout(() => openSection(r.t, r.t.sections[r.si], r.lf), 700); break; }
      case "closeSheet": closeSheet(); break;
      case "ext": openExt(a.dataset.u, a.dataset.l); break;
      case "goSec": { const t = D.topics[+$("#shToc").dataset.t]; openSection(t, t.sections[+a.dataset.n]); break; }
      case "fullFrom": openFull(D.topics[+$("#shToc").dataset.t], +a.dataset.n); break;
      case "jump": jumpTo(a.dataset.n); break;
      case "img": $("#imgvImg").src = a.dataset.src; $("#imgv").classList.remove("z"); $("#imgv").classList.add("on"); break;
      case "closeImg": $("#imgv").classList.remove("on"); break;
      case "quiz": closeSheet(); openQuiz(D.topics[+a.dataset.t]); break;
      case "note": $("#quiz").classList.remove("on"); openFull(D.topics[+a.dataset.t]); break;
      case "closeQuiz": $("#quiz").classList.remove("on"); break;
      case "qn": Q.n = +a.dataset.v; $$(".qcount button").forEach(b => b.classList.toggle("on", b === a)); break;
      case "qgo": qStart(); break;
      case "qa": qAnswer(+a.dataset.i); break;
      case "qnext": Q.i++; qShow(); break;
      case "qend": qEnd(); break;
      case "qrev": qReview(); break;
      case "quizToFc": $("#quiz").classList.remove("on"); startFc("topic", +a.dataset.t); break;
      // नोट के अंत वाले निशान
      case "mRead": setSecState(a.dataset.n, { r: 1 }); toast(T("✅ पढ़ लिया · प्रगति में जुड़ा", "✅ Marked read")); break;
      case "mRev": setSecState(a.dataset.n, { r: 2 }); toast(T("🔁 दोबारा पढ़ने की सूची में जोड़ा", "🔁 Added to revision list")); break;
      case "mFav": { const f = !sst(a.dataset.n).f; setSecState(a.dataset.n, { f: f ? 1 : 0 }); toast(f ? T("⭐ पसंदीदा में जोड़ा", "⭐ Added to favourites") : T("☆ पसंदीदा से हटाया", "☆ Removed from favourites")); break; }
      case "mFlag": flagSec(a.dataset.n); break;
      // सूचियाँ और फ़्लैशकार्ड
      case "list": closeDrawer(); openList(a.dataset.k); break;
      case "closeList": $("#lst").classList.remove("on"); break;
      case "lstLeaf": { const L = LEAF[a.dataset.lid]; $("#lst").classList.remove("on"); if (!$("#map").classList.contains("on")) openMap(); setTimeout(() => revealSection(L.ti, L.si, L.lf, true), firstMap ? 500 : 60); break; }
      case "lstGo": { const S = SEC[a.dataset.n]; $("#lst").classList.remove("on"); if (!$("#map").classList.contains("on")) openMap(); setTimeout(() => { revealSection(S.ti, S.si); setTimeout(() => openSection(S.t, S.s), 500); }, firstMap ? 500 : 60); break; }
      case "fcPick": closeDrawer(); fcPick(); break;
      case "fcTopic": startFc("topic", +a.dataset.t); break;
      case "fcList": startFc("list", a.dataset.k); break;
      case "fcFlip": fcFlip(); break;
      case "fcKnow": fcAnswer(true); break;
      case "fcAgain": fcAnswer(false); break;
      case "fcRe": startFc(FC.src[0], FC.src[1]); break;
      case "quizFc": $("#fc").classList.remove("on"); openQuiz(D.topics[+a.dataset.t]); break;
      case "closeFc": $("#fc").classList.remove("on"); if ($("#home").classList.contains("on")) buildHome(); break;
      // संपर्क
      case "call": openExt("tel:" + LINKS.phone, T("कॉल", "Call")); break;
      case "wa": openExt(waUrl(`नमस्ते ALFA Academy, मैं ${APP_NAME} से लिख रहा/रही हूँ।`), "WhatsApp"); break;
      case "tg": openExt(LINKS.tg, "Telegram"); break;
      case "mail": openExt(`mailto:${LINKS.email}?subject=${encodeURIComponent(APP_NAME + " " + APP_VER)}`, T("ईमेल", "Email")); break;
      case "web": openExt(LINKS.web, T("वेबसाइट", "Website")); break;
      case "feedback": closeDrawer(); openExt(LINKS.form, T("फ़ीडबैक फ़ॉर्म", "Feedback form")); break;
      case "lnk": openExt(a.dataset.u); break;
    }
  });
  $("#imgvImg").addEventListener("click", () => $("#imgv").classList.toggle("z"));
  $("#sq").addEventListener("input", e => runSearch(e.target.value));
  document.addEventListener("change", e => { // टॉपिक ड्रॉपडाउन: चुनते ही माइंड मैप उसी टॉपिक पर
    if (e.target.id !== "tSel" || e.target.value === "") return;
    const i = +e.target.value;
    if (isLocked(i)) { // ताला: ड्रॉपडाउन वापस पिछले खुले टॉपिक पर, ताकि बार-बार भुगतान-पेज में न फँसें
      const prev = store.get(SK("lastT"), null); e.target.value = prev != null && !isLocked(prev) ? String(prev) : "";
      openUnlock(D.topics[i]); return;
    }
    store.set(SK("lastT"), i); openMap(i);
  });
  document.addEventListener("keydown", e => { if (e.key === "Enter" && e.target.id === "ucode") tryUnlock(); });
  window.addEventListener("resize", () => { if ($("#map").classList.contains("on")) fitAll(); });

  /* Android का "वापस" बटन: सबसे ऊपर वाली परत बंद करो; होम पर हो तो ऐप बंद */
  window.alfaBack = function () {
    const close = (id, fn) => { if ($(id).classList.contains("on")) { fn ? fn() : $(id).classList.remove("on"); return true; } return false; };
    if ($("#coach").classList.contains("on")) { endCoach(); closeDrawer(); return true; }
    if ($("#exam").classList.contains("on")) { if (EXAM) $("#exam").classList.remove("on"); return true; }
    if (close("#trk", closeTrk)) return true;
    if (close("#welcome", closeWelcome)) return true;
    if (close("#imgv")) return true;
    if (close("#unl")) return true;
    if (close("#fc", () => { $("#fc").classList.remove("on"); if ($("#home").classList.contains("on")) buildHome(); })) return true;
    if (close("#quiz")) return true;
    if (close("#sheet", closeSheet)) return true;
    if (close("#lst")) return true;
    if (close("#about")) return true;
    if (close("#search")) return true;
    if (close("#drawer", closeDrawer)) return true;
    if ($("#map").classList.contains("on")) { show("home"); buildHome(); return true; }
    return false;
  };
  // ब्राउज़र में जाँच के लिए (ऐप में नहीं चाहिए)
  window.__alfa = { map, openMap, toggle, openSection, openFull, openQuiz, qStart, qAnswer, qEnd, revealSection, fitAll, focusNode, setTheme, D, sha256, codeHash, checkCode, appId: () => appId, LS, SS, OLS, startFc, openUnlock, openExam, openTrk, TRACK, EXAM };

  applyStaticText();
  buildIndex();
  buildHome();
  (document.fonts && document.fonts.ready ? document.fonts.ready : Promise.resolve()).then(() => { buildMap(); updateAllBtn(); });
  setTheme(!!store.get("light", false));
  let go = null; try { go = JSON.parse(sessionStorage.getItem("alfa_goto") || "null"); sessionStorage.removeItem("alfa_goto"); } catch (e) {}
  if (go && go.map) (document.fonts && document.fonts.ready ? document.fonts.ready : Promise.resolve()).then(() => setTimeout(() => openMap(go.ti == null ? undefined : go.ti), 60));
  // v4.2 (निदेशक): कोई अपने-आप खुलने वाला पॉपअप/गाइड नहीं; सीधे होम। मदद ❓ बटन से।
})();
