#!/usr/bin/env python3
"""ALFA गुरुकुल का डाउनलोड पन्ना: python3 gurukul.py → out/gurukul/gurukul.html
ढाँचा out/site/oprep.html से (पहले build.py site)। संस्करण/आकार/हैश apps.json के id=gurukul से।
तस्वीरें gurukul_img.json (नाम → [URL, शीर्षक, alt]); ख़ाली हो तो पट्टी नहीं बनती।"""
import json, re
from pathlib import Path
from urllib.parse import quote
H = Path(__file__).resolve().parent
A = next(a for a in json.loads((H/'apps.json').read_text())['apps'] if a['id'] == 'gurukul')
IMG = json.loads((H/'gurukul_img.json').read_text()) if (H/'gurukul_img.json').exists() else []
s = (H/'out/site/oprep.html').read_text()
MB = round(A['bytes']/1e6)
LIVE = A['mode'] == 'live'
icon = A['icon']
ic = lambda p: f'<svg class="i" viewBox="0 0 24 24" aria-hidden="true">{p}</svg>'
DOWN = ic('<path d="M12 4v11M7 11l5 5 5-5M5 20h14"/>')
CHAT = ic('<path d="M4 5h16v11H9l-5 4z"/>')
def btn(label):
    if LIVE: return f'<a class="ap-dl" data-dl href="{A["url"]}" rel="noopener">{label}</a>'
    return '<button class="ap-dl" type="button" data-dl>' + ('जल्द' if label == 'डाउनलोड' else 'डाउनलोड जल्द चालू होगा') + '</button>'
FEAT = [
 ('<rect x="5" y="3" width="14" height="18" rx="2"/><path d="M9 8h6M9 12h6M9 16h3"/>', 'क्लास का होमवर्क', 'जो टॉपिक क्लास में पढ़ा, उसी का होमवर्क, आपकी परीक्षा के हिसाब से।'),
 ('<path d="M13 3 5 14h6l-1 7 8-11h-6z"/>', 'वन-लाइनर', 'जहाँ पढ़ना छोड़ा था, अगली बार वहीं से शुरू।'),
 ('<circle cx="12" cy="12" r="9"/><path d="M8 12.5l3 3 5-6"/>', 'MCQ और तुरंत नतीजा', 'जमा करते ही अंक और सही उत्तर सामने।'),
 ('<path d="M4 20V10M10 20V4M16 20v-7M21 20H3"/>', 'साप्ताहिक टेस्ट का नतीजा', 'OMR टेस्ट के अंक, रैंक और ग़लत प्रश्न, सब एक जगह।'),
 ('<path d="M5 5a2 2 0 0 1 2-2h12v15H7a2 2 0 0 0-2 2zM5 20a2 2 0 0 0 2 1h12"/>', 'आपके नाम वाली PDF', 'होमवर्क की PDF, जिस पर आपका अपना नाम छपा होता है।'),
 ('<path d="M6 16V11a6 6 0 0 1 12 0v5l2 2H4zM10 21h4"/>', 'फ़ोन की घंटी', 'नया होमवर्क, टेस्ट का नतीजा और शाम को बाकी काम की याद।'),
 ('<path d="M4 9a12 12 0 0 1 16 0M7 12.500a7.500 7.500 0 0 1 10 0M4 4l16 16"/>', 'बिना इंटरनेट भी', 'नेट न हो तब भी पढ़िए और हल कीजिए। काम बाद में अपने-आप जमा होता है।'),
]
FAQ = [
 ('मैं ALFA का छात्र नहीं हूँ, क्या यह ऐप चलेगी?', 'नहीं। गुरुकुल केवल अकादमी में नाम लिखे छात्रों के लिए है। आपके लिए हमारी <a href="/oprep">OPrep ऐप</a> है: नोट्स, MCQ और मॉक टेस्ट, पहले 30 दिन फ़्री।'),
 ('मेरा कोड कहाँ मिलेगा?', '6 अक्षर का कोड एडमिशन के समय मिलता है। न मिला हो तो अकादमी के ऑफ़िस से लें। हर छात्र का कोड अलग है, अपना कोड किसी को न दें।'),
 ('इंस्टॉल नहीं हो रहा, क्या करें?', f'देखें कि फ़ाइल पूरी ({MB} MB) उतरी है, फ़ोन में जगह ख़ाली है और फ़ोन Android {A["minAndroid"]} या उससे नया है। फिर फ़ाइल दोबारा उतारें। तब भी न हो तो स्क्रीनशॉट WhatsApp पर भेजें।'),
 ('क्या इसका पैसा लगता है?', 'नहीं। ALFA ACADEMY के छात्रों के लिए ऐप मुफ़्त है।'),
 ('क्या iPhone पर चलेगी?', 'नहीं, अभी केवल Android फ़ोन पर।'),
 ('ऐप कौन-सी अनुमति माँगती है?', 'दो चीज़ों की: सूचना (notification), और बैटरी की रोक हटाने की, ताकि होमवर्क की घंटी समय पर बजे। लोकेशन, कैमरा, माइक या स्क्रीन रिकॉर्डिंग की अनुमति इस ऐप में है ही नहीं।'),
 ('मेरा काम कौन देख सकता है?', 'आपका नाम, परीक्षा, होमवर्क और टेस्ट का नतीजा अकादमी के निदेशक और उनके चुने हुए शिक्षक देखते हैं, ताकि कमी पर आपकी मदद कर सकें।'),
]
WA = 'https://wa.me/919955150786?text=' + quote('गुरुकुल ऐप में मदद चाहिए।')
shots = ''
if IMG:
    li = ''.join(f'<li><button type="button" data-z="{i}"><img src="{u}" width="540" height="1200" alt="{alt}"{"" if i < 3 else " loading=lazy"}><b>{t}</b></button></li>' for i, (u, t, alt) in enumerate(IMG))
    shots = f'<section class="ap-shots" aria-label="ऐप की तस्वीरें"><ul class="ap-row gk" id="row" tabindex="0">{li}</ul>\n  <div class="ap-nav"><button type="button" data-go="-1" aria-label="पिछली तस्वीरें">‹</button><button type="button" data-go="1" aria-label="अगली तस्वीरें">›</button></div></section>'
MAIN = f'''<main class="ap">
<div class="ap-hero"><div class="w">
  <div class="ap-id"><img src="{icon}" width="104" height="104" alt="ALFA गुरुकुल का चिह्न">
    <div><h1 class="hi">ALFA गुरुकुल</h1><p>क्लास का होमवर्क, अब फ़ोन पर</p><p><a href="/index.html">ALFA ACADEMY</a></p></div></div>
  <div class="ap-act">
    <ul class="ap-facts"><li><b>₹0</b>मुफ़्त</li><li><b>{MB} MB</b>डाउनलोड</li><li><b>{A['minAndroid']}+</b>Android</li><li><b>कोड</b>ज़रूरी</li></ul>
    {btn(DOWN + 'डाउनलोड करें')}
    <p class="ap-sub"><b>संस्करण {A['version']}</b> · {A['date']}</p>
    <p class="ap-sub">केवल ALFA ACADEMY के छात्रों के लिए</p>
    <div class="ap-msg" id="msg" role="status" hidden></div>
  </div>
</div></div>
{shots}
<div class="w ap-main">
<p class="ap-warn" style="margin-top:1.3rem"><b>यह ऐप अकादमी से मिले कोड के बिना नहीं चलती।</b> आप ALFA के छात्र नहीं हैं, तो आपके लिए <a href="/oprep" style="color:#a31d1d;font-weight:700">OPrep ऐप</a> है।</p>
<section class="ap-sec"><h2>गुरुकुल में क्या मिलेगा</h2><ul class="ap-feat">{''.join(f'<li><span>{ic(p)}</span><div><b>{t}</b><p>{d}</p></div></li>' for p, t, d in FEAT)}</ul></section>

<section class="ap-sec" id="install"><h2>इंस्टॉल कैसे करें</h2>
<ol class="ap-steps">
  <li><b class="t">ऊपर वाला डाउनलोड बटन दबाएँ</b><p>Chrome पूछे तो “फिर भी डाउनलोड करें” चुनें। वेबसाइट से आने वाली हर APK फ़ाइल पर Chrome यह पूछ सकता है।</p></li>
  <li><b class="t">फ़ाइल खोलकर इंस्टॉल करें</b><p>नीचे आए “खोलें / Open” को छुएँ, या Files ऐप › Downloads में {A['file']} छुएँ। पहली बार फ़ोन अनुमति माँगे तो यह स्विच चालू करके वापस आएँ।</p>
    <div class="ap-ui sw"><div>इस स्रोत से अनुमति दें<small>Allow from this source</small></div><u></u></div></li>
  <li><b class="t">Play Protect पूछे तो जाँच होने दें</b><p>“ऐप स्कैन करें / Scan app” चुनें, जाँच पूरी होने पर इंस्टॉल करें।</p></li>
  <li><b class="t">“Google से लॉगिन” दबाकर अपना Gmail चुनें</b><p>हमेशा वही Gmail रखें, आपका सारा काम उसी से जुड़ा रहता है।</p></li>
  <li><b class="t">अकादमी से मिला कोड डालें</b><p>एडमिशन के समय मिला 6 अक्षर का कोड लिखें। इसके बाद “आज” का होमवर्क खुल जाता है।</p></li>
  <li><b class="t">फ़ोन की सेटिंग चालू कर दें</b><p>ऐप सूचना, बैकग्राउंड, बैटरी और autostart की सेटिंग दिखाए, तो हर एक का बटन दबाकर चालू करें। तभी होमवर्क की घंटी समय पर बजेगी।</p></li>
</ol>
<a class="ap-wa" href="{WA}" rel="noopener">{CHAT}अटक गए? WhatsApp पर पूछें</a>
<p class="ap-warn"><b>Play Protect बंद न करें।</b> वह ऐप को नुक़सानदेह बताकर रोक दे, तो ज़बरदस्ती इंस्टॉल न करें। स्क्रीनशॉट 9955150786 पर WhatsApp करें। ऐप केवल <b>alfaacademy.in</b> से लें, किसी की भेजी APK फ़ाइल न खोलें।</p></section>

<section class="ap-sec"><h2>संस्करण {A['version']} में नया</h2><p style="color:#5a5a5a;margin-bottom:.4rem">{A['date']}</p>
<ul class="ap-list"><li>फ़ोन की सेटिंग वाला पन्ना: सूचना, बैकग्राउंड, बैटरी और autostart एक-एक बटन से चालू करें, ताकि होमवर्क की घंटी समय पर बजे</li><li>पहली बार की छोटी गाइड: ऐप कैसे चलाएँ</li></ul>
<p style="margin-top:.7rem">नया संस्करण भी इसी पन्ने पर आएगा। पुराने के ऊपर ही इंस्टॉल करें, हटाना नहीं है।</p></section>

<section class="ap-sec"><h2>अक्सर पूछे जाने वाले सवाल</h2>
{''.join(f'<details><summary>{q}</summary><p>{a}</p></details>' for q, a in FAQ)}
<details><summary>असली फ़ाइल की पहचान</summary><p>नाम: {A['file']}<br>आकार: {A['bytes']:,} bytes<br>Package: <code>{A['package']}</code><br>SHA-256: <code>{A['sha256']}</code></p></details></section>
<p class="ap-end">{'तस्वीरें नमूना खाते की हैं। ' if IMG else ''}<a href="/privacy.html">निजता</a> · <a href="/contact-us.html">संपर्क</a></p>
</div>
<div class="ap-bar" id="bar"><b>ALFA गुरुकुल<small>संस्करण {A['version']} · {MB} MB</small></b>{btn('डाउनलोड')}</div>
<dialog class="ap-zoom" id="zoom" aria-label="ऐप की तस्वीर"><img alt="" width="540" height="1200"><p></p><div><button type="button" data-s="-1">पिछली</button><button type="button" data-x>बंद करें</button><button type="button" data-s="1">अगली</button></div></dialog>
</main>'''
TITLE = 'ALFA गुरुकुल ऐप | अकादमी के छात्रों के लिए | ALFA ACADEMY'
DESC = 'ALFA गुरुकुल: ALFA ACADEMY के छात्रों की होमवर्क ऐप। वन-लाइनर, MCQ, तुरंत नतीजा और साप्ताहिक टेस्ट के अंक। मुफ़्त, अकादमी से मिले कोड से चलती है।'
s = re.sub(r'<title>.*?</title>', f'<title>{TITLE}</title>', s)
s = re.sub(r'(<meta name="description" content=")[^"]*', lambda m: m[1]+DESC, s)
s = re.sub(r'(<meta property="og:title" content=")[^"]*', lambda m: m[1]+TITLE, s)
s = re.sub(r'(<meta property="og:description" content=")[^"]*', lambda m: m[1]+DESC, s)
s = s.replace('https://www.alfaacademy.in/oprep"', 'https://www.alfaacademy.in/gurukul"')
LD = {"@context": "https://schema.org", "@type": "MobileApplication", "name": "ALFA Gurukul", "operatingSystem": f"Android {A['minAndroid']}+", "applicationCategory": "EducationalApplication", "softwareVersion": A['version'], "datePublished": A['dateISO'], "fileSize": f"{MB}MB", "offers": {"@type": "Offer", "price": "0", "priceCurrency": "INR"}, "author": {"@type": "Organization", "name": "ALFA ACADEMY", "url": "https://www.alfaacademy.in"}}
s = re.sub(r'<script type="application/ld\+json">.*?</script>', lambda m: f'<script type="application/ld+json">{json.dumps(LD, ensure_ascii=False)}</script>', s, count=1, flags=re.S)
s = re.sub(r'<main.*?</main>', lambda m: MAIN, s, flags=re.S)
# पन्ने की स्क्रिप्ट: नाम, कदम, और तस्वीरें न हों तो उनका हिस्सा नहीं
i = s.rindex('<script>\n(function () {'); js = s[i:]
js = js.replace('live = true', f'live = {"true" if LIVE else "false"}').replace('live = false', f'live = {"true" if LIVE else "false"}')
js = js.replace('इंस्टॉल के 5 कदम देखें', 'इंस्टॉल के 6 कदम देखें')
js = js.replace('OPrep अभी केवल', 'गुरुकुल अभी केवल').replace('"यह नमूना है, फ़ाइल अभी नहीं उतरेगी। चालू होने पर डाउनलोड यहीं से शुरू होगा।"', '"डाउनलोड बहुत जल्द यहीं से चालू होगा।"')
if not IMG: js = js.replace('  var row = $("#row");', '  var row = $("#row"); if (!row) return;')
s = s[:i] + js
# मेनू: OPrep वाला लिंक सादा, गुरुकुल वाला चालू पन्ना
s = s.replace('<a href="/oprep" aria-current="page">', '<a href="/oprep">')
G = '<a href="/gurukul" aria-current="page">'
s, n1 = re.subn(r'(<nav class="topnav".*?<a href="/oprep">ऐप डाउनलोड</a>)', lambda m: m[1] + G + 'गुरुकुल</a>', s, count=1, flags=re.S)
s, n2 = re.subn(r'(<a href="/oprep">📱 ऐप डाउनलोड</a>)', lambda m: m[1] + G + '🎓 ALFA गुरुकुल</a>', s)
s, n3 = re.subn(r'(<nav class="ft3-n".*?<a href="/oprep">ऐप डाउनलोड</a>)', lambda m: m[1] + G + 'ALFA गुरुकुल</a>', s, count=1, flags=re.S)
for x in ('🎓 ALFA गुरुकुल</a>', '>ALFA गुरुकुल</a>'):
    s = s.replace(x, x + '<a href="/physical">' + ('🏃 ' if '🎓' in x else '') + 'ALFA Physical</a>')
assert (n1, n2, n3) == (1, 1, 1), (n1, n2, n3)
assert 'OPrep इंस्टॉल' not in s and 'direct-v' not in s and '@gmail' not in s
O = H/'out/gurukul'; O.mkdir(parents=True, exist_ok=True)
(O/'gurukul.html').write_text(s); print(len(s), A['mode'], len(IMG))
