#!/usr/bin/env python3
"""ALFA ऐप-डाउनलोड पन्ना बनाता है। python3 build.py preview|site
preview → out/preview/index.html (नमूना, सब फ़ाइलें पास में) ; site → out/site/oprep.html + css/apps.css + data/apps.json
संस्करण/आकार/हैश केवल apps.json से। site रूप के लिए img_urls.json (नाम → wixstatic URL) चाहिए।"""
import json, re, shutil, sys
from pathlib import Path
H = Path(__file__).resolve().parent
MODE = sys.argv[1] if len(sys.argv) > 1 else 'preview'
PV = MODE == 'preview'
A = next(a for a in json.loads((H/'apps.json').read_text())['apps'] if a['id'] == 'oprep')
MB = round(A['bytes']/1e6)
OUT = H/'out'/MODE
shutil.rmtree(OUT, ignore_errors=True); OUT.mkdir(parents=True)
URLS = {} if PV else json.loads((H/'img_urls.json').read_text())
img = lambda n: f'img/{n}' if PV else URLS[n]

def ic(p): return f'<svg class="i" viewBox="0 0 24 24" aria-hidden="true">{p}</svg>'
DOWN = ic('<path d="M12 4v11M7 11l5 5 5-5M5 20h14"/>')
SHOTS = [
 ('aaj', 'रोज़ क्या पढ़ना है, तय', 'आज का मिशन: करंट अफ़ेयर्स, किट, नोट्स, वन-लाइनर, MCQ और मॉक'),
 ('notes', 'परीक्षा की नज़र से नोट्स', 'नोट्स, जिनमें लिखा है कि कौन-सा तथ्य किस साल पूछा गया'),
 ('oneliner', 'वन-लाइनर, एक लगातार सूची', 'वन-लाइनर की सूची'),
 ('paper', 'पूरे पेपर का मॉक टेस्ट', '100 प्रश्नों का मॉक टेस्ट'),
 ('ai', 'AI टीचर से डाउट पूछें', 'AI टीचर ब्लैकबोर्ड पर हल समझाते हुए'),
 ('run', 'दौड़ का समय और अंक लाइव', 'GPS रनिंग घड़ी, अनुमानित अंक के साथ'),
 ('ca', 'हर हफ़्ते के करंट अफ़ेयर्स', 'PRAHAR अंक के करंट अफ़ेयर्स'),
 ('game', 'खेल-खेल में अभ्यास', 'योद्धा बनाम राक्षस खेल'),
]
FEAT = [
 ('<path d="M6 21V4M6 5h11l-2.5 4L17 13H6"/>', 'रोज़ का मिशन', 'ऐप खोलते ही आज के 6 काम सामने। पूरे करने पर सिक्के और लेवल।'),
 ('<path d="M5 5a2 2 0 0 1 2-2h12v15H7a2 2 0 0 0-2 2zM5 20a2 2 0 0 0 2 1h12"/>', 'परीक्षा की नज़र से नोट्स', 'कौन-सा तथ्य किस साल पूछा गया, नोट्स में ही लिखा है।'),
 ('<path d="M13 3 5 14h6l-1 7 8-11h-6z"/>', 'वन-लाइनर और एसेंशियल किट', 'छोटे तथ्य और फ़्लैश कार्ड, रोज़ दोहराने के लिए।'),
 ('<circle cx="12" cy="12" r="9"/><path d="M8 12.5l3 3 5-6"/>', 'MCQ और पिछले सालों के प्रश्न', 'हर उत्तर के साथ व्याख्या। ग़लत प्रश्न आपकी डायरी में जमा।'),
 ('<rect x="5" y="3" width="14" height="18" rx="2"/><path d="M9 8h6M9 12h6M9 16h3"/>', 'पूरे पेपर का मॉक', 'असली परीक्षा जैसा समय, फिर विषय-वार नतीजा।'),
 ('<path d="M4 5h16v11H9l-5 4z"/><path d="M9 9.500h6M9 12.500h3"/>', 'AI टीचर', 'डाउट लिखिए, हल कदम-दर-कदम। रोज़ 5 डाउट तक फ़्री।'),
 ('<circle cx="14" cy="4.500" r="1.800"/><path d="M8 21l3-6-3-3 2-5 4 2 3 1M11 15l4 1 1 5M5 10l3-3"/>', 'फ़िज़िकल की तैयारी', 'GPS से दूरी और समय, साथ में अनुमानित अंक। BMI और कसरत भी।'),
 ('<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M7 8h10M7 12h10M7 16h6"/>', 'करंट अफ़ेयर्स और नौकरी सूचना', 'हर हफ़्ते PRAHAR का नया अंक, और आपकी योग्यता वाली भर्तियाँ।'),
]
EXAMS = ['बिहार पुलिस सिपाही','बिहार दरोगा (SI)','BSSC LDC और सचिवालय सहायक','BPSC संयुक्त परीक्षा','BPSC LDC, ASO और अंकेक्षक','BPSC AEDO','बिहार सिविल कोर्ट','SSC GD','SSC CHSL','SSC CGL','SSC MTS और हवलदार','SSC CPO','UPSC CAPF (AC)','RRB NTPC','RRB NTPC CBT-2','RRB Group-D','RRB ALP','RPF','अग्निवीर GD']
assert len(EXAMS) == 19
FAQ = [
 ('इंस्टॉल नहीं हो रहा, क्या करें?', f'पहले देखें कि फ़ाइल पूरी ({MB} MB) उतरी है, फ़ोन में 1 GB के आसपास जगह ख़ाली है, और फ़ोन Android {A["minAndroid"]} या उससे नया है। फिर फ़ाइल दोबारा उतारें। तब भी न हो तो स्क्रीनशॉट WhatsApp पर भेजें।'),
 ('क्या नया फ़ोन लेने पर मेरी पढ़ाई चली जाएगी?', 'नहीं। उसी Google खाते से login करें, प्रगति वापस आ जाती है। केवल दौड़, PET अभ्यास और अभ्यास की फ़ोटो फ़ोन में रहती हैं, वे नए फ़ोन में नहीं आतीं।'),
 ('क्या iPhone पर चलेगा?', 'अभी नहीं। OPrep केवल Android के लिए है।'),
 ('उम्र कितनी होनी चाहिए?', '13 साल या ज़्यादा। 13 से 18 साल के विद्यार्थी अभिभावक की सहमति से खाता बना सकते हैं।'),
 ('क्या यह सरकारी ऐप है?', 'नहीं। OPrep, ALFA ACADEMY, किशनगंज का अपना ऐप है। किसी आयोग, बोर्ड या सरकारी विभाग से इसका संबंध नहीं है।'),
]
WA = 'https://wa.me/919955150786?text=' + __import__('urllib.parse').parse.quote('OPrep इंस्टॉल करने में मदद चाहिए।')
SH = 'https://wa.me/?text=' + __import__('urllib.parse').parse.quote('सरकारी परीक्षा की तैयारी के लिए OPrep ऐप, सीधे ALFA ACADEMY से: https://www.alfaacademy.in/oprep')
def btn(label, cls='ap-dl'):
    if A['mode'] == 'soon': label = 'जल्द' if label == 'डाउनलोड' else 'डाउनलोड जल्द चालू होगा'
    return (f'<a class="{cls}" data-dl href="{A["url"]}" rel="noopener">{label}</a>' if A['mode'] == 'live'
            else f'<button class="{cls}" type="button" data-dl>{label}</button>')

shots = ''.join(f'<li><button type="button" data-z="{i}"><img src="{img(n+".webp")}" width="540" height="960" alt="{alt}"{"" if i < 3 else " loading=lazy"}><b>{t}</b></button></li>' for i, (n, t, alt) in enumerate(SHOTS))
feat = ''.join(f'<li><span>{ic(p)}</span><div><b>{t}</b><p>{d}</p></div></li>' for p, t, d in FEAT)
MAIN = f'''<main class="ap">
<div class="ap-hero"><div class="w">
  <div class="ap-id"><img src="{img('icon.webp')}" width="104" height="104" alt="OPrep का चिह्न">
    <div><h1>OPrep</h1><p>सरकारी परीक्षा की तैयारी, खेल जैसी</p><p><a href="/index.html">ALFA ACADEMY</a></p></div></div>
  <div class="ap-act">
    <ul class="ap-facts"><li><b>19</b>परीक्षाएँ</li><li><b>{MB} MB</b>डाउनलोड</li><li><b>{A['minAndroid']}+</b>Android</li><li><b>13+</b>उम्र</li></ul>
    {btn(DOWN + 'फ़्री डाउनलोड करें')}
    <p class="ap-sub"><b>संस्करण {A['version']}</b> · {A['date']}</p>
    <p class="ap-sub">पहले 30 दिन सब कुछ फ़्री · विज्ञापन नहीं</p>
    <div class="ap-msg" id="msg" role="status" hidden></div>
  </div>
</div></div>
<section class="ap-shots" aria-label="ऐप की तस्वीरें"><ul class="ap-row" id="row" tabindex="0">{shots}</ul>
  <div class="ap-nav"><button type="button" data-go="-1" aria-label="पिछली तस्वीरें">‹</button><button type="button" data-go="1" aria-label="अगली तस्वीरें">›</button></div></section>
<div class="w ap-main">
<section class="ap-sec"><h2>OPrep में क्या मिलेगा</h2><ul class="ap-feat">{feat}</ul></section>
<section class="ap-sec"><h2>इन 19 परीक्षाओं के लिए</h2><ul class="ap-ex">{''.join(f'<li>{e}</li>' for e in EXAMS)}</ul>
<p style="margin-top:.6rem">ऐप हिंदी और English दोनों में चलता है। कुछ सामग्री अभी केवल हिंदी में है।</p></section>

<section class="ap-sec" id="install"><h2>इंस्टॉल कैसे करें</h2>
<ol class="ap-steps">
  <li><b class="t">ऊपर वाला डाउनलोड बटन दबाएँ</b><p>Chrome पूछे तो “फिर भी डाउनलोड करें” चुनें। वेबसाइट से आने वाली हर APK फ़ाइल पर Chrome यह पूछ सकता है।</p>
    <div class="ap-ui">{A['file']}<small>इस तरह की फ़ाइल आपके डिवाइस को नुक़सान पहुँचा सकती है</small><span><i>रद्द करें</i><i class="y">फिर भी डाउनलोड करें</i></span></div></li>
  <li><b class="t">डाउनलोड पूरा होने पर फ़ाइल खोलें</b><p>नीचे आए “खोलें / Open” को छुएँ। वह न दिखे तो Files ऐप में Downloads खोलकर {A['file']} छुएँ।</p></li>
  <li><b class="t">Chrome को अनुमति दें (केवल पहली बार)</b><p>फ़ोन “सेटिंग / Settings” पर ले जाएगा। यह स्विच चालू करके वापस आएँ।</p>
    <div class="ap-ui sw"><div>इस स्रोत से अनुमति दें<small>Allow from this source</small></div><u></u></div></li>
  <li><b class="t">“इंस्टॉल करें / Install” दबाएँ</b><p>Google Play Protect पूछे तो “ऐप स्कैन करें / Scan app” चुनें। जाँच पूरी होने के बाद इंस्टॉल करें।</p>
    <div class="ap-ui">Google Play Protect<small>इस ऐप की जाँच पहले नहीं हुई है</small><span><i class="y">ऐप स्कैन करें</i></span></div></li>
  <li><b class="t">OPrep खोलें और Google खाते से login करें</b><p>अपनी परीक्षा चुनिए, आज का मिशन तैयार मिलेगा। Chrome वाली अनुमति अब बंद कर सकते हैं।</p></li>
</ol>
<p class="ap-sub" style="text-align:left;color:#5a5a5a">बटन के शब्द और क्रम फ़ोन की कंपनी के हिसाब से थोड़े अलग हो सकते हैं।</p>
<a class="ap-wa" href="{WA}" rel="noopener">{ic('<path d="M4 5h16v11H9l-5 4z"/>')}अटक गए? WhatsApp पर पूछें</a></section>

<section class="ap-sec"><h2>फ़ोन चेतावनी क्यों दिखाता है?</h2>
<p>आप OPrep को Play Store से नहीं, सीधे ALFA ACADEMY की वेबसाइट से ले रहे हैं। ऐसे हर ऐप पर Android सावधान करता है, और यह अच्छी बात है। इसलिए ये बातें ख़ुद जाँच लें:</p>
<ul class="ap-list" style="margin-top:.6rem">
  <li>ऐप केवल इसी पते से लें: <b>alfaacademy.in</b>। WhatsApp या Telegram पर किसी की भेजी APK फ़ाइल न खोलें।</li>
  <li>OPrep आपके SMS, contacts या कॉल की अनुमति माँगता ही नहीं।</li>
  <li>Location केवल दौड़ नापते समय, और कैमरा-माइक केवल तब जब आप उन्हें चलाएँ।</li>
  <li>आपकी जानकारी किसी को बेची नहीं जाती। <a href="/oprep-privacy.html">निजता नीति पढ़ें</a></li>
</ul>
<p class="ap-warn"><b>Play Protect बंद न करें।</b> अगर वह ऐप को नुक़सानदेह बताकर रोक दे, तो ज़बरदस्ती इंस्टॉल न करें। स्क्रीनशॉट 9955150786 पर WhatsApp करें, हम देखकर बताएँगे।</p></section>

<section class="ap-sec"><h2>कितना ख़र्च आएगा</h2><div class="ap-price">
<div><b>पहले 30 दिन: सब फ़्री</b><p>ऐप का डाउनलोड भी फ़्री। AI टीचर से रोज़ 5 डाउट तक। यह महीना एक खाते और एक फ़ोन पर एक ही बार मिलता है।</p></div>
<div><b>उसके बाद PRO, अगर आप चाहें</b><p>₹50 में 1 माह, ₹250 में 6 माह, ₹400 में 1 साल। भुगतान ऐप के अंदर Razorpay से। पैसा अपने-आप दोबारा नहीं कटता।</p></div></div>
<p style="margin-top:.7rem">PRO न लें, तब भी हर विषय के पहले 2 टॉपिक, रोज़ के 50 वन-लाइनर, रोज़ एक पूरा पेपर, करंट अफ़ेयर्स और फ़िज़िकल फ़्री रहते हैं। AI टीचर के फ़्री डाउट सब छात्रों में बँटते हैं, इसलिए ज़्यादा भीड़ वाले दिन जल्दी ख़त्म हो सकते हैं। <a href="/refund-policy">रिफ़ंड के नियम</a></p></section>

<section class="ap-sec"><h2>संस्करण {A['version']} में नया</h2><p style="color:#5a5a5a;margin-bottom:.4rem">{A['date']}</p>
<ul class="ap-list"><li>“आज का मिशन” अब 6 साफ़ काम, और हफ़्ते के 3 काम</li><li>वन-लाइनर एक लगातार सूची में, अगली बार वहीं से शुरू</li><li>MCQ का रुका हुआ संगीत ठीक हुआ</li><li>नोट्स और MCQ में ऊपर के बटन छोटे, पढ़ने की जगह ज़्यादा</li></ul></section>

<section class="ap-sec"><h2>नया संस्करण कैसे मिलेगा</h2><ul class="ap-list">
<li>हमारे <a href="https://t.me/alfaacademykne" rel="noopener">Telegram चैनल</a> से जुड़ें। नया संस्करण आने पर इसी पन्ने का लिंक वहाँ आएगा।</li>
<li>ऐप में मेनू › सेटिंग खोलकर संस्करण देखें। यहाँ {A['version']} से बड़ा नंबर दिखे तो नया उतार लें।</li>
<li>पुराना ऐप हटाए बिना, उसी के ऊपर इंस्टॉल करें। आपकी प्रगति बनी रहती है।</li></ul></section>

<section class="ap-sec"><h2>अक्सर पूछे जाने वाले सवाल</h2>
{''.join(f'<details><summary>{q}</summary><p>{a}</p></details>' for q, a in FAQ)}
<details><summary>असली फ़ाइल की पहचान</summary><p>नाम: {A['file']}<br>आकार: {A['bytes']:,} bytes<br>Package: <code>{A['package']}</code><br>SHA-256: <code>{A['sha256']}</code></p></details></section>
<a class="ap-wa sh" href="{SH}" rel="noopener">{ic('<path d="M4 5h16v11H9l-5 4z"/>')}यह पन्ना दोस्त को भेजें</a>
<p class="ap-end">तस्वीरें डेमो खाते की हैं। <a href="/oprep-privacy.html">निजता नीति</a> · <a href="/oprep-terms.html">शर्तें</a> · <a href="/refund-policy">रिफ़ंड</a> · <a href="/oprep-delete-account.html">खाता मिटाएँ</a> · <a href="/contact-us">संपर्क</a></p>
</div>
<div class="ap-bar" id="bar"><b>OPrep<small>संस्करण {A['version']} · {MB} MB</small></b>{btn('डाउनलोड')}</div>
<dialog class="ap-zoom" id="zoom" aria-label="ऐप की तस्वीर"><img alt="" width="540" height="960"><p></p><div><button type="button" data-s="-1">पिछली</button><button type="button" data-x>बंद करें</button><button type="button" data-s="1">अगली</button></div></dialog>
</main>'''
JS = '''<script>
(function () {
  var $ = function (s) { return document.querySelector(s); };
  var msg = $("#msg"), ua = navigator.userAgent, live = MODE_LIVE;
  var android = /Android/i.test(ua), ios = /iPhone|iPad|iPod/i.test(ua);
  var inApp = android && /; wv\\)|FBAN|FBAV|Instagram|Telegram/i.test(ua);
  function say(html) { msg.innerHTML = html; msg.hidden = false; }
  if (inApp) {
    say('डाउनलोड के लिए यह पन्ना Chrome में खोलें। <a href="intent://' + location.host + location.pathname + '#Intent;scheme=https;package=com.android.chrome;end">Chrome में खोलें</a>');
  } else if (ios) {
    say("OPrep अभी केवल Android फ़ोन पर चलता है।");
  }
  document.querySelectorAll("[data-dl]").forEach(function (b) {
    b.addEventListener("click", function () {
      if (ios || inApp) { if (!live) msg.scrollIntoView({ block: "center" }); return; }
      say((live ? "डाउनलोड शुरू हो रहा है।" : NOT_LIVE) +
        (android || !live ? ' <a href="#install">इंस्टॉल के 5 कदम देखें</a>' : " फ़ाइल को अपने Android फ़ोन पर खोलें।"));
      msg.scrollIntoView({ block: "center" });
    });
  });
  var bar = $("#bar"), main = $(".ap-act .ap-dl");
  if ("IntersectionObserver" in window) {
    var io = new IntersectionObserver(function (e) { bar.classList.toggle("on", !e[0].isIntersecting && e[0].boundingClientRect.top < 0); });
    io.observe(main);
  }
  var row = $("#row");
  function go(d) { row.scrollBy({ left: d * row.clientWidth * 0.7, behavior: "smooth" }); }
  document.querySelectorAll("[data-go]").forEach(function (b) { b.addEventListener("click", function () { go(+b.dataset.go); }); });
  var z = $("#zoom"), all = [].slice.call(row.querySelectorAll("button")), at = 0;
  function show(i) {
    at = (i + all.length) % all.length;
    var im = all[at].querySelector("img"), zi = z.querySelector("img");
    zi.src = im.src; zi.alt = im.alt; z.querySelector("p").textContent = all[at].querySelector("b").textContent;
  }
  all.forEach(function (b, i) { b.addEventListener("click", function () { show(i); z.showModal(); }); });
  z.addEventListener("click", function (e) {
    var t = e.target;
    if (t === z || t.hasAttribute("data-x")) { z.close(); } else if (t.dataset.s) { show(at + +t.dataset.s); }
  });
  z.addEventListener("keydown", function (e) { if (e.key === "ArrowRight") show(at + 1); if (e.key === "ArrowLeft") show(at - 1); });
})();
</script>'''.replace('MODE_LIVE', 'true' if A['mode'] == 'live' else 'false').replace('NOT_LIVE', '"डाउनलोड बहुत जल्द यहीं से चालू होगा।"' if A['mode'] == 'soon' else '"यह नमूना है, फ़ाइल अभी नहीं उतरेगी। चालू होने पर डाउनलोड यहीं से शुरू होगा।"')

s = (H/'shell_refund-policy.html').read_text()
TITLE = 'OPrep ऐप डाउनलोड करें | सरकारी परीक्षा की तैयारी | ALFA ACADEMY'
DESC = 'OPrep Android ऐप सीधे ALFA ACADEMY से डाउनलोड करें: 19 परीक्षाओं के नोट्स, वन-लाइनर, MCQ, मॉक टेस्ट, AI टीचर और फ़िज़िकल। पहले 30 दिन सब फ़्री।'
s = re.sub(r'<title>.*?</title>', f'<title>{TITLE}</title>', s)
s = re.sub(r'(<meta name="description" content=")[^"]*', lambda m: m[1]+DESC, s)
s = re.sub(r'(<meta property="og:title" content=")[^"]*', lambda m: m[1]+TITLE, s)
s = s.replace('https://www.alfaacademy.in/refund-policy"', 'https://www.alfaacademy.in/oprep"')
s = s.replace('family=Hind:wght@400;500;600;700&', 'family=Hind:wght@400;500;600;700&family=Space+Grotesk:wght@700&')
s = s.replace('/css/legal.css', '/css/apps.css')
LD = {"@context": "https://schema.org", "@type": "MobileApplication", "name": "OPrep", "operatingSystem": f"Android {A['minAndroid']}+", "applicationCategory": "EducationalApplication", "softwareVersion": A['version'], "datePublished": A['dateISO'], "fileSize": f"{MB}MB", "offers": {"@type": "Offer", "price": "0", "priceCurrency": "INR"}, "author": {"@type": "Organization", "name": "ALFA ACADEMY", "url": "https://www.alfaacademy.in"}}
s = s.replace('</head>', f'<script type="application/ld+json">{json.dumps(LD, ensure_ascii=False)}</script>\n</head>')
s = re.sub(r'<main.*?</main>', lambda m: MAIN, s, flags=re.S)
s = s.replace('</body>', JS + '\n</body>')
# इस पन्ने पर "App" बटन पुराने ऐप पर न जाए
OLD = 'https://play.google.com/store/apps/details?id=com.ikiglq.fksbxw'
s = s.replace(f'<a class="pill" href="{OLD}" rel="noopener">', '<a class="pill" href="#install">').replace('<use href="#s-down"/></svg>App</a>', '<use href="#s-down"/></svg>इंस्टॉल</a>')
s = s.replace(OLD, '/oprep')
# मेनू में इस पन्ने का नाम (पूरी साइट जैसा)
AD = '<a href="/oprep" aria-current="page">'
s = re.sub(r'(<nav class="topnav".*?)(\s*</nav>)', lambda m: m[1] + '\n      ' + AD + 'ऐप डाउनलोड</a>' + m[2], s, count=1, flags=re.S)
s = re.sub(r'\s*<a href="/oprep" rel="noopener">📱 Android App</a>', '', s)
s = s.replace('<span class="ttl">और देखें</span>', '<span class="ttl">और देखें</span>\n        ' + AD + '📱 ऐप डाउनलोड</a>')
s = re.sub(r'(<nav class="ft3-n".*?)(\s*</nav>)', lambda m: m[1] + AD + 'ऐप डाउनलोड</a>' + m[2], s, count=1, flags=re.S)
assert s.count('ऐप डाउनलोड</a>') == 3
# बिना .html वाले ये पते साइट पर 404 देते थे
for u in ('refund-policy', 'contact-us'): s = s.replace(f'href="/{u}"', f'href="/{u}.html"')
assert 'fksbxw' not in s and 'refund-policy" aria-current' not in s
if PV:
    s = s.replace('<script type="module" src="/js/v2.js"></script>', '')
    s = re.sub(r'https://static\.wixstatic\.com/media/0d8e50_22fb[^"]*', 'img/alfa.png', s)
    s = s.replace('href="/css/', 'href="css/').replace('href="/oprep"', 'href="#"')
    s = re.sub(r'href="/(?!/)', 'href="https://www.alfaacademy.in/', s)
    s = s.replace('</title>', '</title>\n<meta name="claude:search" content="OPrep Android ऐप के डाउनलोड पन्ने का नमूना: ऐप की तस्वीरें, डाउनलोड बटन, इंस्टॉल के कदम, फ़ीचर, परीक्षाएँ और दाम। Play Store के ऐप पन्ने जैसा।">', 1)
    for d in ('css', 'img'): (OUT/d).mkdir()
    for f in ('v2', 'nav', 'footer3'): shutil.copy(H/'site_css'/f'{f}.css', OUT/'css')
    shutil.copy(H/'css/apps.css', OUT/'css')
    for f in (H/'img').iterdir(): shutil.copy(f, OUT/'img')
    (OUT/'index.html').write_text(s)
else:
    (OUT/'css').mkdir(); (OUT/'data').mkdir()
    (OUT/'oprep.html').write_text(s);  # छोटा पता /oprep Wix redirect से (seo-redirects-service)
    shutil.copy(H/'css/apps.css', OUT/'css')
    pub = {k: v for k, v in A.items() if k in ('id','mode','name','package','version','versionCode','date','bytes','sha256','minAndroid')} | ({'url': A['url']} if A['mode'] == 'live' else {})
    (OUT/'data/apps.json').write_text(json.dumps({"apps": [pub]}, ensure_ascii=False, indent=1))
print('बना:', OUT, len(s))
